unit unit_CollectionExactFiles;

interface

uses System.SysUtils, System.Classes, System.Generics.Collections, unit_Globals,
  unit_MHLArchiveHelpers;

type
  TCollectionFileCandidate = record
    Path, Stamp, PhysicalKey, SHA: string;
    Index, Size, BookID, Next: Integer;
    CRC: Cardinal;
    CheckSidecars, CannotRead: Boolean;
  end;

  TCollectionExactFiles = class
  private type
    TOpenedArchive = class
      Archive: TMHLZip;
      Stamp: string;
      IsPacked, SeparateImages: Boolean;
      destructor Destroy; override;
    end;
  private
    FCanceled: TFunc<Boolean>;
    FArchives: TObjectDictionary<string, TOpenedArchive>;
    FHeads: TDictionary<UInt64, Integer>;
    FFiles: TList<TCollectionFileCandidate>;
    FMatchStamps: TDictionary<string, string>;
    FCheckSidecars: TDictionary<string, Byte>;
    FUnavailable: Integer;
    function ArchiveAt(const Path: string): TOpenedArchive;
    function ReadDigest(var Candidate: TCollectionFileCandidate; HasCRC: Boolean): Boolean;
  public
    constructor Create(const Canceled: TFunc<Boolean>);
    destructor Destroy; override;
    function Prepare(const Book: TBookRecord; const Container, PhysicalKey: string;
      out Candidate: TCollectionFileCandidate): Boolean;
    procedure Add(const Candidate: TCollectionFileCandidate; BookID: Integer);
    function FindMatch(var Candidate: TCollectionFileCandidate; out PreferredKey: string): Integer;
    procedure ReleaseIndex;
    procedure CheckMatchStamps(const Canceled: TFunc<Boolean>);
    property Unavailable: Integer read FUnavailable;
  end;

implementation

uses Winapi.Windows, System.IOUtils, System.Hash, System.ZLib, unit_FLibraryCompat;

type
  TFileDigestStream = class(TStream)
  private
    FHash: THashSHA2;
    FWritten, FLimit: Int64;
    FCRC: Cardinal;
  protected
    function GetSize: Int64; override;
    procedure SetSize(const NewSize: Int64); override;
  public
    constructor Create(Limit: Int64);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TFileDigestStream.Create(Limit: Int64);
begin
  inherited Create;
  FLimit:=Limit;
  FHash:=THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
end;

function TFileDigestStream.GetSize: Int64;
begin Result:=FWritten; end;

procedure TFileDigestStream.SetSize(const NewSize: Int64);
begin
  if NewSize<>0 then raise EStreamError.Create('Недопустимый размер файла.');
  FHash:=THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  FWritten:=0;
  FCRC:=0;
end;

function TFileDigestStream.Read(var Buffer; Count: Longint): Longint;
begin raise EStreamError.Create('Поток контрольной суммы доступен только для записи.'); end;

function TFileDigestStream.Write(const Buffer; Count: Longint): Longint;
begin
  if (Count<0) or (FWritten+Count>FLimit) then
    raise EReadError.Create('Размер книги отличается от указанного в архиве.');
  if Count>0 then
  begin
    FHash.Update(Buffer,Count);
    FCRC:=crc32(FCRC,@Buffer,Count);
    Inc(FWritten,Count);
  end;
  Result:=Count;
end;

function TFileDigestStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  if Offset<>0 then raise EStreamError.Create('Недопустимая позиция потока контрольной суммы.');
  if Origin=soBeginning then Exit(0);
  Result:=FWritten;
end;

function ReadStamp(const Path: string; out Stamp: string; out Size: Int64): Boolean;
var Data: TWin32FileAttributeData;
begin
  Stamp:=''; Size:=0;
  Result:=GetFileAttributesEx(PChar(Path),GetFileExInfoStandard,@Data) and
    ((Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY)=0);
  if not Result then Exit;
  Size:=(Int64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow;
  Stamp:=IntToStr(Size)+':'+IntToStr(Data.ftLastWriteTime.dwHighDateTime)+':'+
    IntToStr(Data.ftLastWriteTime.dwLowDateTime)+':'+IntToStr(Data.ftCreationTime.dwHighDateTime)+':'+
    IntToStr(Data.ftCreationTime.dwLowDateTime);
end;

function Fingerprint(const Candidate: TCollectionFileCandidate): UInt64;
begin Result:=(UInt64(Candidate.Size) shl 32) or Candidate.CRC; end;

function HasSeparateImages(const Container: string): Boolean;
begin
  for var Name in FLibraryImageSourceFiles(Container) do
    if Name<>'' then Exit(True);
  Result:=False;
end;

destructor TCollectionExactFiles.TOpenedArchive.Destroy;
begin Archive.Free; inherited; end;

constructor TCollectionExactFiles.Create(const Canceled: TFunc<Boolean>);
begin
  inherited Create;
  FCanceled:=Canceled;
  FArchives:=TObjectDictionary<string, TOpenedArchive>.Create([doOwnsValues]);
  FHeads:=TDictionary<UInt64, Integer>.Create;
  FFiles:=TList<TCollectionFileCandidate>.Create;
  FMatchStamps:=TDictionary<string, string>.Create;
  FCheckSidecars:=TDictionary<string, Byte>.Create;
end;

destructor TCollectionExactFiles.Destroy;
begin
  FCheckSidecars.Free; FMatchStamps.Free; FFiles.Free; FHeads.Free; FArchives.Free;
  inherited;
end;

function TCollectionExactFiles.ArchiveAt(const Path: string): TOpenedArchive;
var Size: Int64;
begin
  if FArchives.TryGetValue(Path,Result) then Exit;
  if FArchives.Count>=8 then FArchives.Clear;
  Result:=TOpenedArchive.Create;
  try
    try
      if ReadStamp(Path,Result.Stamp,Size) then
      begin
        Result.Archive:=TMHLZip.Create(Path,True,False,FCanceled);
        Result.IsPacked:=IsSevenZipArchive(Path);
        Result.SeparateImages:=Result.IsPacked and HasSeparateImages(Path);
      end;
    except
      on E: EAbort do raise;
      on E: EOutOfMemory do raise;
      on E: Exception do FreeAndNil(Result.Archive);
    end;
    FArchives.Add(Path,Result);
  except
    Result.Free;
    raise;
  end;
end;

function TCollectionExactFiles.ReadDigest(var Candidate: TCollectionFileCandidate; HasCRC: Boolean): Boolean;
var Digest: TFileDigestStream; Input: TFileStream; Bytes: TBytes;
  Count: Integer; Current: string; Size: Int64; Zip: TOpenedArchive;
begin
  Result:=False;
  if not ReadStamp(Candidate.Path,Current,Size) or (Current<>Candidate.Stamp) then Exit;
  Digest:=TFileDigestStream.Create(Candidate.Size);
  try
    try
      if Candidate.Index>=0 then
      begin
        Zip:=ArchiveAt(Candidate.Path);
        if (Zip.Stamp<>Candidate.Stamp) or not Assigned(Zip.Archive) then Exit;
        Zip.Archive.ExtractToStream(Candidate.Index,Digest);
      end
      else
      begin
        Input:=TFileStream.Create(Candidate.Path,fmOpenRead or fmShareDenyWrite);
        try
          SetLength(Bytes,256*1024);
          repeat
            if Assigned(FCanceled) and FCanceled() then Abort;
            Count:=Input.Read(Bytes[0],Length(Bytes));
            if Count=0 then Break;
            Digest.WriteBuffer(Bytes[0],Count);
          until False;
        finally Input.Free; end;
      end;
      if (Digest.Size<>Candidate.Size) or (HasCRC and (Digest.FCRC<>Candidate.CRC)) then Exit;
      if not ReadStamp(Candidate.Path,Current,Size) or (Current<>Candidate.Stamp) then Exit;
      Candidate.CRC:=Digest.FCRC;
      Candidate.SHA:=Digest.FHash.HashAsString;
      Result:=True;
    except
      on E: EAbort do raise;
      on E: EOutOfMemory do raise;
      on E: Exception do Result:=False;
    end;
  finally Digest.Free; end;
end;

function TCollectionExactFiles.Prepare(const Book: TBookRecord; const Container, PhysicalKey: string;
  out Candidate: TCollectionFileCandidate): Boolean;
var Kind: TBookFormat; Name: string; Zip: TOpenedArchive; Size: Int64; HasCRC: Boolean;
begin
  Candidate:=Default(TCollectionFileCandidate);
  Result:=False;
  if bpIsDeleted in Book.BookProps then Exit;
  Candidate.PhysicalKey:=PhysicalKey;
  Candidate.Index:=-1;
  try
    Kind:=Book.GetBookFormat(Container);
    case Kind of
      bfFb2Archive, bfRawArchive, bfFbd:
        begin
          Candidate.Path:=Book.GetBookFileName(Container);
          Zip:=ArchiveAt(Candidate.Path);
          Name:=Book.FileName;
          if not SameText(TPath.GetExtension(Name),Book.FileExt) then Name:=Name+Book.FileExt;
          Candidate.Stamp:=Zip.Stamp;
          Candidate.CheckSidecars:=Zip.IsPacked and (SameText(Book.FileExt,'.fb2') or SameText(Book.FileExt,'.epub'));
          if Assigned(Zip.Archive) and not (Candidate.CheckSidecars and Zip.SeparateImages) and
            Zip.Archive.TryNamedEntryMetadata(Name,Candidate.Index,Candidate.Size,Candidate.CRC,HasCRC) and
            (Candidate.Size>0) then
            Result:=HasCRC or ReadDigest(Candidate,False);
        end;
      else
        begin
          Candidate.Path:=TPath.GetFullPath(Book.GetBookFileName(Container));
          if ReadStamp(Candidate.Path,Candidate.Stamp,Size) and (Size>0) and (Size<=High(Integer)) then
          begin
            Candidate.Size:=Integer(Size);
            Result:=ReadDigest(Candidate,False);
          end;
        end;
    end;
  except
    on E: EAbort do raise;
    on E: EOutOfMemory do raise;
    on E: Exception do Result:=False;
  end;
  if not Result then Inc(FUnavailable);
end;

procedure TCollectionExactFiles.Add(const Candidate: TCollectionFileCandidate; BookID: Integer);
var Item: TCollectionFileCandidate; Key: UInt64;
begin
  if Candidate.CannotRead then Exit;
  Item:=Candidate;
  Key:=Fingerprint(Item);
  Item.BookID:=BookID;
  Item.Next:=-1;
  if FHeads.ContainsKey(Key) then Item.Next:=FHeads[Key];
  FHeads.AddOrSetValue(Key,FFiles.Add(Item));
end;

function TCollectionExactFiles.FindMatch(var Candidate: TCollectionFileCandidate; out PreferredKey: string): Integer;
var Index: Integer; Item: TCollectionFileCandidate;
begin
  Result:=0;
  PreferredKey:='';
  if not FHeads.TryGetValue(Fingerprint(Candidate),Index) then Exit;
  if (Candidate.SHA='') and not ReadDigest(Candidate,True) then
  begin Inc(FUnavailable); Candidate.CannotRead:=True; Exit; end;
  while Index>=0 do
  begin
    Item:=FFiles[Index];
    if (Item.SHA='') and not Item.CannotRead then
    begin
      Item.CannotRead:=not ReadDigest(Item,True);
      if Item.CannotRead then Inc(FUnavailable);
      FFiles[Index]:=Item;
    end;
    if Item.SHA=Candidate.SHA then
    begin
      FMatchStamps.AddOrSetValue(Candidate.Path,Candidate.Stamp);
      FMatchStamps.AddOrSetValue(Item.Path,Item.Stamp);
      if Candidate.CheckSidecars then FCheckSidecars.AddOrSetValue(Candidate.Path,0);
      if Item.CheckSidecars then FCheckSidecars.AddOrSetValue(Item.Path,0);
      PreferredKey:=Item.PhysicalKey;
      Exit(Item.BookID);
    end;
    Index:=Item.Next;
  end;
end;

procedure TCollectionExactFiles.ReleaseIndex;
begin
  FreeAndNil(FArchives);
  FreeAndNil(FFiles);
  FreeAndNil(FHeads);
  FCanceled:=nil;
end;

procedure TCollectionExactFiles.CheckMatchStamps(const Canceled: TFunc<Boolean>);
var Current: string; Size: Int64;
begin
  for var Match in FMatchStamps do
  begin
    if Assigned(Canceled) and Canceled() then Abort;
    if not ReadStamp(Match.Key,Current,Size) or (Current<>Match.Value) then
      raise EReadError.Create('Файл или архив изменился после проверки. Проверьте источники ещё раз.');
  end;
  for var Path in FCheckSidecars.Keys do
    if HasSeparateImages(Path) then
      raise EReadError.Create('После проверки появился отдельный архив с изображениями. Проверьте источники ещё раз.');
end;

end.
