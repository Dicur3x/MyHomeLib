{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_CollectionTextWorker;

interface

uses
  System.Classes, System.SysUtils, unit_Globals, unit_CollectionTextIndex;

const
  IndexDiskReserve = Int64(1024)*1024*1024;

type
  TCollectionTextProgress = record
    Total, Examined, Indexed, Unavailable, ArchiveBatches: Integer;
    FreeBytes, IndexBytes: Int64;
    Running, Paused: Boolean;
    ErrorMessage, SampleWarning: string;
  end;

  TCollectionTextWorker = class(TThread)
  private
    FCollection: TCollectionInfo;
    FIndexFile: string;
    FLayout: TCollectionTextLayout;
    FLock: TObject;
    FProgress: TCollectionTextProgress;
    procedure Publish(const Snapshot: TCollectionTextProgress);
  protected
    procedure Execute; override;
  public
    constructor Create(const Collection: TCollectionInfo; const IndexFile: string;
      Layout: TCollectionTextLayout = ctlTerms);
    destructor Destroy; override;
    function Progress: TCollectionTextProgress;
  end;

function CollectionTextIndexPath(const ProfileDir: string; const Collection: TCollectionInfo): string;
function CountCollectionTextBooks(const Collection: TCollectionInfo): Int64;
function CollectionTextIndexBytes(const FileName: string): Int64;
function IndexHasSpace(FreeBytes: Int64; AdditionalBytes: Int64 = 0): Boolean;
function TryCollectionTextRevision(const Book: TBookRecord; out Revision: string): Boolean;
function CollectionTextRevisionMatches(const Book: TBookRecord; const Stored, Current: string): Boolean;
function ExistingCollectionTextIndexMatches(const Collection: TCollectionInfo;
  const FileName: string): Boolean;
function TryReadCollectionTextBook(const Collection: TCollectionInfo; BookID: Integer;
  out Book: TBookRecord): Boolean;

implementation

uses
  System.Hash, System.IOUtils, System.Generics.Collections, Winapi.Windows, SQLiteWrap, unit_Consts, unit_CollectionTextSource,
  unit_MHLArchiveHelpers, unit_ZipMemberDeletion, unit_CollectionSpace;

const
  BatchSize = 64;
  RevisionStampLength = 48;
  RevisionCreationTimeLength = 16;
  BookFields = 'BookID,Title,Folder,FileName,Ext,InsideNo,LibID';
  TextBooks = 'IsDeleted=0 AND Ext COLLATE NOCASE IN (''.fb2'',''.epub'',''.txt'')';
  CountTextBooks = 'SELECT COUNT(*) FROM Books WHERE ' + TextBooks;

function CollectionTextIndexPath(const ProfileDir: string; const Collection: TCollectionInfo): string;
begin
  Result := TPath.Combine(TPath.Combine(ProfileDir, 'TextIndex'), IntToStr(Collection.ID) + '-' +
    THashSHA2.GetHashString(ExpandFileName(Collection.DBFileName).ToLower) + '.sqlite');
end;

function CountCollectionTextBooks(const Collection: TCollectionInfo): Int64;
var Catalog: TSQLiteDatabase;
begin
  Catalog := TSQLiteDatabase.CreateReadOnly(Collection.DBFileName);
  try
    Result := Catalog.QuerySingleInt(CountTextBooks);
  finally
    Catalog.Free;
  end;
end;

function CollectionTextIndexBytes(const FileName: string): Int64;
begin
  Result := 0;
  for var Suffix in TArray<string>.Create('', '-wal', '-shm') do
    if TFile.Exists(FileName+Suffix) then
      try
        Inc(Result,TFile.GetSize(FileName+Suffix));
      except
        on E: EInOutError do ; // SQLite can close a sidecar between the two calls.
        on E: EOSError do ;
      end;
end;

function IndexHasSpace(FreeBytes, AdditionalBytes: Int64): Boolean;
begin
  Result := (FreeBytes<0) or ((FreeBytes>=IndexDiskReserve) and
    (AdditionalBytes<=FreeBytes-IndexDiskReserve));
end;

function FileRevision(const FileName: string; out Revision: string): Boolean;
var Attributes: TWin32FileAttributeData;
begin
  Revision := '';
  if not GetFileAttributesEx(PChar(DeletionNativePath(FileName)), GetFileExInfoStandard, @Attributes) then
    Exit(False);
  Result := Attributes.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0;
  if Result then
    Revision := IntToHex(Attributes.ftCreationTime.dwHighDateTime,8) +
      IntToHex(Attributes.ftCreationTime.dwLowDateTime,8) +
      IntToHex(Attributes.ftLastWriteTime.dwHighDateTime,8) +
      IntToHex(Attributes.ftLastWriteTime.dwLowDateTime,8) +
      IntToHex(Attributes.nFileSizeHigh,8) + IntToHex(Attributes.nFileSizeLow,8);
end;

function CollectionTextLocator(const Book: TBookRecord; const FileName: string): string;
begin
  Result := FileName + '|' + Book.FileName + '|' + Book.FileExt + '|' +
    IntToStr(Book.InsideNo);
end;

function TryCollectionTextRevision(const Book: TBookRecord; out Revision: string): Boolean;
var FileName: string;
begin
  FileName := Book.GetBookFileName;
  Result := FileRevision(FileName,Revision);
  if Result then Revision := Revision + '|' + CollectionTextLocator(Book,FileName);
end;

function CollectionTextLocatorMatches(const Stored, Current, CollectionRoot: string): Boolean;
var OldPath, NewPath, OldDrive, NewDrive, Root: string; OldSeparator, NewSeparator: Integer;
begin
  OldSeparator := Pos('|',Stored);
  NewSeparator := Pos('|',Current);
  if (OldSeparator<=1) or (NewSeparator<=1) or
    (Copy(Stored,OldSeparator,MaxInt)<>Copy(Current,NewSeparator,MaxInt)) then Exit(False);
  OldPath := StringReplace(Copy(Stored,1,OldSeparator-1),'/','\',[rfReplaceAll]);
  NewPath := StringReplace(Copy(Current,1,NewSeparator-1),'/','\',[rfReplaceAll]);
  if SameFileName(OldPath,NewPath) then Exit(True);
  // A standalone book may be linked from outside the collection's root.
  OldDrive := ExtractFileDrive(OldPath);
  NewDrive := ExtractFileDrive(NewPath);
  if (OldDrive<>'') and (NewDrive<>'') and
    SameFileName(Copy(OldPath,Length(OldDrive)+1,MaxInt),
      Copy(NewPath,Length(NewDrive)+1,MaxInt)) then Exit(True);
  Root := IncludeTrailingPathDelimiter(StringReplace(CollectionRoot,'/','\',[rfReplaceAll]));
  Result := (CollectionRoot<>'') and NewPath.StartsWith(Root,True) and
    OldPath.EndsWith(Copy(NewPath,Length(Root),MaxInt),True);
end;

function CollectionTextRevisionMatches(const Book: TBookRecord; const Stored, Current: string): Boolean;
const Modification = RevisionStampLength-RevisionCreationTimeLength;
begin
  if (Stored='') or (Current='') then Exit(False);
  if Stored=Current then Exit(True);
  // Files copied to another drive can get a new creation timestamp. Keep
  // the modification time, size and member identity checks.
  Result := (Pos('|',Stored)=RevisionStampLength+1) and (Pos('|',Current)=RevisionStampLength+1) and
    (Copy(Stored,RevisionCreationTimeLength+1,Modification)=
      Copy(Current,RevisionCreationTimeLength+1,Modification)) and
    CollectionTextLocatorMatches(Copy(Stored,RevisionStampLength+2,MaxInt),
      Copy(Current,RevisionStampLength+2,MaxInt),Book.CollectionRoot);
end;

function BookFromRow(Query: TSQLiteQuery; const Collection: TCollectionInfo): TBookRecord;
begin
  Result.Clear;
  Result.BookKey.BookID := Query.FieldAsInt(0);
  Result.BookKey.DatabaseID := Collection.ID;
  Result.Title := Query.FieldAsString(1);
  Result.Folder := Query.FieldAsString(2);
  Result.FileName := Query.FieldAsString(3);
  Result.FileExt := Query.FieldAsString(4);
  Result.InsideNo := Query.FieldAsInt(5);
  Result.LibID := Query.FieldAsString(6);
  Result.CollectionRoot := Collection.GetRootPath;
end;

function ReadCollectionTextBook(const Catalog: TSQLiteDatabase; const Collection: TCollectionInfo;
  BookID: Integer; out Book: TBookRecord): Boolean;
var Query: TSQLiteQuery;
begin
  Book.Clear;
  Query := Catalog.NewQuery('SELECT ' + BookFields + ' FROM Books WHERE BookID=? AND ' +
    TextBooks, [BookID]);
  try
    Query.Open;
    Result := not Query.Eof;
    if Result then Book := BookFromRow(Query, Collection);
  finally Query.Free; end;
end;

function TryReadCollectionTextBook(const Collection: TCollectionInfo; BookID: Integer;
  out Book: TBookRecord): Boolean;
var Catalog: TSQLiteDatabase;
begin
  Catalog := TSQLiteDatabase.CreateReadOnly(Collection.DBFileName);
  try
    Result := ReadCollectionTextBook(Catalog,Collection,BookID,Book);
  finally Catalog.Free; end;
end;

function ExistingCollectionTextIndexMatches(const Collection: TCollectionInfo;
  const FileName: string): Boolean;
var Index: TCollectionTextIndex; Catalog: TSQLiteDatabase; Book: TBookRecord;
  Samples: TArray<TCollectionTextHit>; Matched: Integer; Current: string;
begin
  Result := False;
  if not TFile.Exists(FileName) then Exit;
  Index := TCollectionTextIndex.Create(FileName,True);
  try
    Samples := Index.SampleSources;
  finally
    Index.Free;
  end;
  if Length(Samples)=0 then Exit;
  Catalog := TSQLiteDatabase.CreateReadOnly(Collection.DBFileName);
  try
    Matched := 0;
    for var Sample in Samples do
    begin
      if not ReadCollectionTextBook(Catalog,Collection,Sample.BookID,Book) then Continue;
      if not CollectionTextLocatorMatches(Copy(Sample.SourceRevision,RevisionStampLength+2,MaxInt),
        CollectionTextLocator(Book,Book.GetBookFileName),Book.CollectionRoot) then Exit;
      if TryCollectionTextRevision(Book,Current) and
        CollectionTextRevisionMatches(Book,Sample.SourceRevision,Current) then Inc(Matched);
    end;
    // Older indexes contain no catalogue identifier. Match several book IDs
    // and source revisions whenever the file contains more than one book.
    Result := (Matched>=2) or ((Length(Samples)=1) and (Matched=1));
  finally
    Catalog.Free;
  end;
end;

constructor TCollectionTextWorker.Create(const Collection: TCollectionInfo; const IndexFile: string;
  Layout: TCollectionTextLayout);
begin
  inherited Create(False);
  FLock := TObject.Create;
  FCollection := Collection;
  FIndexFile := IndexFile;
  FLayout := Layout;
  FProgress.Running := True;
end;

destructor TCollectionTextWorker.Destroy;
begin
  ShutdownThread;
  FLock.Free;
  inherited;
end;

procedure TCollectionTextWorker.Publish(const Snapshot: TCollectionTextProgress);
begin
  TMonitor.Enter(FLock);
  try
    FProgress := Snapshot;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TCollectionTextWorker.Progress: TCollectionTextProgress;
begin
  TMonitor.Enter(FLock);
  try
    Result := FProgress;
    if Finished and Result.Running then
    begin
      Result.Running := False;
      Result.Paused := Terminated;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TCollectionTextWorker.Execute;
type
  TExtractedBook = record
    Revision: string;
    Bytes: TBytes;
  end;
var
  Catalog: TSQLiteDatabase;
  Index: TCollectionTextIndex;
  Archive: TMHLZip;
  ArchivePath, ArchiveStamp: string;
  Data: TCollectionTextProgress;
  Batch: TArray<TBookRecord>;
  AfterID: Integer;
  CancelCheck: TFunc<Boolean>;
  Extracted: TDictionary<Integer,TExtractedBook>;

  procedure CheckDiskSpace;
  begin
    Data.FreeBytes := CollectionDiskFree(ExtractFileDir(FIndexFile));
    Data.IndexBytes := CollectionTextIndexBytes(FIndexFile);
    if not IndexHasSpace(Data.FreeBytes) then
    begin
      Data.Paused := True;
      raise EAbort.Create('Индексация на паузе. На диске осталось меньше 1 ГиБ.');
    end;
  end;

  function ReadBatch: TArray<TBookRecord>;
  var Query: TSQLiteQuery; Count: Integer;
  begin
    Query := Catalog.NewQuery('SELECT ' + BookFields + ' FROM Books WHERE BookID>? AND ' +
      TextBooks + ' ORDER BY BookID LIMIT ?', [AfterID, BatchSize]);
    try
      Query.Open;
      SetLength(Result, BatchSize);
      Count := 0;
      while not Query.Eof do
      begin
        Result[Count] := BookFromRow(Query, FCollection);
        Inc(Count);
        Query.Next;
      end;
      SetLength(Result, Count);
    finally
      Query.Free;
    end;
  end;

  procedure OpenArchive(const Container, Stamp: string);
  begin
    if Assigned(Archive) and SameText(Container, ArchivePath) and (Stamp=ArchiveStamp) then Exit;
    FreeAndNil(Archive);
    Archive := TMHLZip.Create(Container, True, False, CancelCheck);
    ArchivePath := Container;
    ArchiveStamp := Stamp;
  end;

  procedure PrepareArchiveBooks;
  var
    Groups: TObjectDictionary<string,TList<TBookRecord>>;
    Books: TList<TBookRecord>;
    Entries: TArray<TArchiveBookEntry>;
    Contents: TArray<TBytes>;
    Saved: TExtractedBook;
    Container, Stamp, Expected, Observed: string;
    Budget: Integer;
  begin
    Extracted.Clear;
    Budget := 32*1024*1024;
    Groups := TObjectDictionary<string,TList<TBookRecord>>.Create([doOwnsValues]);
    try
      for var Book in Batch do
      begin
        if Terminated then Abort;
        Container := Book.GetBookContainer;
        if not (Book.GetBookFormat(Container) in [bfFB2Archive, bfRawArchive]) or
          not TryCollectionTextRevision(Book,Expected) or
          (Expected=Index.SourceRevision(Book.BookKey.BookID)) then Continue;
        if not Groups.TryGetValue(Container,Books) then
        begin
          Books := TList<TBookRecord>.Create;
          Groups.Add(Container,Books);
        end;
        Books.Add(Book);
      end;
      for var Group in Groups do
      begin
        if Budget=0 then Break;
        Books := Group.Value;
        if (Books.Count<2) or not FileRevision(Group.Key,Stamp) then Continue;
        try
          OpenArchive(Group.Key,Stamp);
          SetLength(Entries,Books.Count);
          for var I := 0 to Books.Count-1 do
          begin
            Entries[I].Name := Books[I].FileName+Books[I].FileExt;
            Entries[I].LegacyIndex := Books[I].InsideNo;
          end;
          if not Archive.TryReadExternalBooks(Entries,Contents) or
            not FileRevision(Group.Key,Observed) or (Stamp<>Observed) then Continue;
          Inc(Data.ArchiveBatches);
          for var I := 0 to High(Contents) do
          begin
            if (Length(Contents[I])=0) or (Length(Contents[I])>Budget) then Continue;
            var Book := Books[I];
            if not TryCollectionTextRevision(Book,Saved.Revision) or
              not Saved.Revision.StartsWith(Stamp+'|') then Continue;
            Saved.Bytes := Contents[I];
            Extracted.Add(Book.BookKey.BookID,Saved);
            Dec(Budget,Length(Saved.Bytes));
          end;
        except
          on E: EAbort do raise;
          on E: EOutOfMemory do raise;
          on E: EAccessViolation do raise;
          // Retry separately so a broken member cannot hide its neighbours.
          on E: Exception do Continue;
        end;
      end;
    finally
      Groups.Free;
    end;
  end;

  function RawBook(const Book: TBookRecord; const Revision: string): TStream;
  var Container, Stamp: string; Kind: TBookFormat; Saved: TExtractedBook;
  begin
    if Extracted.TryGetValue(Book.BookKey.BookID,Saved) and (Saved.Revision=Revision) then
      Exit(TBytesStream.Create(Saved.Bytes));
    Container := Book.GetBookContainer;
    Kind := Book.GetBookFormat(Container);
    Container := Book.GetBookFileName(Container);
    if Kind = bfFbd then Exit(Book.GetBookStream(True, False, CancelCheck));
    if not (Kind in [bfFB2Archive, bfRawArchive]) then
      Exit(TFileStream.Create(DeletionNativePath(Container), fmOpenRead or fmShareDenyWrite));
    if not FileRevision(Container, Stamp) then Exit(nil);
    OpenArchive(Container,Stamp);
    Result := TMemoryStream.Create;
    try
      Archive.ExtractBookToStream(Book.FileName + Book.FileExt, Book.InsideNo, Result);
    except
      Result.Free;
      raise;
    end;
  end;

  procedure IndexBook(const Book: TBookRecord);
  var
    Revision, AfterRead, Text: string;
    Source: TStream;
    BookID: Integer;
    Available, Changed: Boolean;
  begin
    if Terminated then Abort;
    BookID := Book.BookKey.BookID;
    Index.RecordSeen(BookID);
    Available := TryCollectionTextRevision(Book, Revision);
    Changed := Available and (Revision <> Index.SourceRevision(BookID));
    if Changed then
    begin
      Available := False;
      try
        Source := RawBook(Book, Revision);
        if Assigned(Source) then
        try
          Text := ExtractCollectionText(Source, Book.FileExt, CancelCheck);
          Available := TryCollectionTextRevision(Book, AfterRead) and (Revision = AfterRead);
        finally
          Source.Free;
        end;
      except
        on E: EAbort do raise;
        on E: EOutOfMemory do raise;
        on E: EAccessViolation do raise;
        on E: Exception do
          if Data.SampleWarning = '' then Data.SampleWarning := E.Message;
      end;
      if Available then
      begin
        Index.ReplaceBook(BookID, Revision, Text);
        Inc(Data.Indexed);
      end;
    end;
    Index.SetAvailable(BookID, Available);
    Inc(Data.Examined);
    if not Available then Inc(Data.Unavailable);
  end;

begin
  Data := Default(TCollectionTextProgress);
  Data.Running := True;
  CancelCheck := function: Boolean begin Result := Terminated; end;
  Catalog := nil;
  Index := nil;
  Archive := nil;
  Extracted := TDictionary<Integer,TExtractedBook>.Create;
  AfterID := 0;
  try
    try
      if isOnlineCollection(FCollection.CollectionType) then
        raise EArgumentException.Create('Полнотекстовый индекс доступен для локальных коллекций.');
      Catalog := TSQLiteDatabase.CreateReadOnly(FCollection.DBFileName);
      Data.Total := Catalog.QuerySingleInt(CountTextBooks);
      Publish(Data);
      CheckDiskSpace;
      TDirectory.CreateDirectory(ExtractFileDir(FIndexFile));
      Index := TCollectionTextIndex.Create(FIndexFile,False,FLayout);
      Index.BeginInventory;
      repeat
        if Terminated then Abort;
        CheckDiskSpace;
        Batch := ReadBatch;
        if Length(Batch) = 0 then Break;
        PrepareArchiveBooks;
        Index.BeginBatch;
        try
          try
            for var Book in Batch do
            begin
              IndexBook(Book);
              AfterID := Book.BookKey.BookID;
            end;
          except
            on E: EAbort do
              if not Terminated then raise;
          end;
          Index.CommitBatch;
        except
          Index.CancelBatch;
          raise;
        end;
        Publish(Data);
      until Terminated;
      if not Terminated then Index.PruneUnlisted;
    except
      on E: EAbort do
        if not Terminated then Data.ErrorMessage := E.Message;
      on E: ESQLiteException do
        if not IndexHasSpace(CollectionDiskFree(ExtractFileDir(FIndexFile))) then
        begin
          Data.Paused := True;
          Data.ErrorMessage := 'Индексация на паузе. Освободите место или перенесите индекс.';
        end
        else Data.ErrorMessage := E.Message;
      on E: Exception do Data.ErrorMessage := E.Message;
    end;
  finally
    Extracted.Free;
    Archive.Free;
    Index.Free;
    Catalog.Free;
    Data.Paused := Data.Paused or Terminated;
    Data.Running := False;
    Publish(Data);
  end;
end;

end.
