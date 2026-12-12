unit unit_BookImportScan;

interface

uses System.Classes, System.SysUtils, System.Generics.Collections, unit_Globals;

type
  TImportFormatFilter = (iffAll, iffInclude, iffExclude);
  TImportDuplicateMode = (idmPathAndContent, idmPathOnly, idmAddAll);

  TImportFileNamePattern = record
  private
    FSeparator: string;
    FAuthorFirst: Boolean;
  public
    class function Parse(const Text: string): TImportFileNamePattern; static;
    function TryMatch(const Stem: string; out Author, Title: string): Boolean;
  end;

  TBookImportOptions = record
    Sources, Extensions: TArray<string>;
    Filter: TImportFormatFilter;
    DuplicateMode: TImportDuplicateMode;
    Recursive: Boolean;
  end;

  TImportIssue = record
    Path, Reason: string;
  end;

  TBookImportFile = record
    Path: string;
    Size: Int64;
    Duplicate, KnownPath: Boolean;
  end;

  TBookImportScan = class(TThread)
  private
    FCollection: TCollectionInfo;
    FOptions: TBookImportOptions;
    FExamined: Integer;
    FFound: Integer;
    FCompared: Integer;
    FCatalogRows: Integer;
    FChecking: Integer;
    FDuplicates: Integer;
    FFiles: TArray<TBookImportFile>;
    FWarnings: TList<TImportIssue>;
    FWarningCount: Integer;
    FError: string;
    function GetExamined: Integer;
    function GetFound: Integer;
    function GetCompared: Integer;
    function GetCatalogRows: Integer;
    function GetChecking: Boolean;
    procedure CheckCanceled;
    procedure Warn(const Path, Reason: string);
    procedure FindFiles;
    procedure FindDuplicates;
    function Sample(const Path: string; Size: Int64): string;
    function SameFileContents(const Left, Right: string; Size: Int64): Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const Collection: TCollectionInfo; const Options: TBookImportOptions);
    destructor Destroy; override;
    property Examined: Integer read GetExamined;
    property Found: Integer read GetFound;
    property Compared: Integer read GetCompared;
    property CatalogRows: Integer read GetCatalogRows;
    property Checking: Boolean read GetChecking;
    property Files: TArray<TBookImportFile> read FFiles;
    property Duplicates: Integer read FDuplicates;
    property Warnings: TList<TImportIssue> read FWarnings;
    property WarningCount: Integer read FWarningCount;
    property ErrorMessage: string read FError;
  end;

function IsLocalImportFormat(const Extension: string): Boolean;
function ParseImportExtensions(const Text: string): TArray<string>;

const ImportedBookFolder = 'HomeLibre-local-books\';

implementation

uses Winapi.Windows, System.IOUtils, System.Hash, System.SyncObjs, SQLiteWrap,
  unit_CalibreLibrary, unit_LiveFolderScan, unit_ReaderFormats, unit_ReaderOffice,
  unit_ReaderCache, unit_MHLArchiveHelpers, unit_ZipMemberDeletion, unit_BookCache;

class function TImportFileNamePattern.Parse(const Text: string): TImportFileNamePattern;
const AuthorField = '{author}'; TitleField = '{title}';
var Mask, FirstField, LastField: string;
begin
  Result := Default(TImportFileNamePattern);
  Mask := Text.Trim;
  if Mask = '' then Exit;

  Result.FAuthorFirst := Mask.StartsWith(AuthorField);
  if Result.FAuthorFirst then
  begin
    FirstField := AuthorField;
    LastField := TitleField;
  end
  else
  begin
    FirstField := TitleField;
    LastField := AuthorField;
  end;
  if Mask.StartsWith(FirstField) and Mask.EndsWith(LastField) then
  begin
    Result.FSeparator := Copy(Mask, Length(FirstField)+1,
      Length(Mask)-Length(FirstField)-Length(LastField));
    if (Result.FSeparator.Trim <> '') and not Result.FSeparator.Contains('{') and
      not Result.FSeparator.Contains('}') then Exit;
  end;
  raise EArgumentException.Create('Укажите {author} и {title} через разделитель. Пример: {author} — {title}.');
end;

function TImportFileNamePattern.TryMatch(const Stem: string; out Author, Title: string): Boolean;
var Divider: Integer; First, Last: string;
begin
  Author := '';
  Title := '';
  if FSeparator = '' then Exit(False);
  if FAuthorFirst then Divider := Pos(FSeparator, Stem)
  else Divider := Stem.LastIndexOf(FSeparator)+1;
  if Divider <= 1 then Exit(False);

  First := Copy(Stem, 1, Divider-1).Trim;
  Last := Copy(Stem, Divider+Length(FSeparator), MaxInt).Trim;
  if (First = '') or (Last = '') then Exit(False);
  if FAuthorFirst then
  begin
    Author := First;
    Title := Last;
  end
  else
  begin
    Author := Last;
    Title := First;
  end;
  Result := True;
end;

function IsLocalImportFormat(const Extension: string): Boolean;
begin
  Result := IsBuiltinReaderFormat(Extension) or IsOfficeReaderFormat(Extension) or
    (Extension='.mobi') or (Extension='.azw') or (Extension='.azw3') or
    (Extension='.prc') or (Extension='.mp3') or (Extension='.ogg') or
    (Extension='.wav') or (Extension='.m4b') or IsReaderArchive('book'+Extension);
end;

function ParseImportExtensions(const Text: string): TArray<string>;
var Extensions: TList<string>;
begin
  Extensions := TList<string>.Create;
  try
    for var Token in Text.Split([',',';',' ',#9], TStringSplitOptions.ExcludeEmpty) do
    begin
      var Extension := '.'+Token.TrimLeft(['*','.']).ToLowerInvariant;
      if (Extension<>'.fb2.zip') and not IsLocalImportFormat(Extension) then
        raise EArgumentException.CreateFmt('Формат «%s» не поддерживается.',[Token]);
      if not Extensions.Contains(Extension) then Extensions.Add(Extension);
    end;
    if Extensions.Count=0 then
      raise EArgumentException.Create('Укажите хотя бы один формат, например epub, fb2.zip.');
    Result := Extensions.ToArray;
  finally
    Extensions.Free;
  end;
end;

function ImportFileKey(const Path: string): string;
begin
  Result := Path.Replace('/','\').ToUpperInvariant;
end;

constructor TBookImportScan.Create(const Collection: TCollectionInfo; const Options: TBookImportOptions);
begin
  inherited Create(True);
  FCollection := Collection;
  FOptions := Options;
  FWarnings := TList<TImportIssue>.Create;
end;

destructor TBookImportScan.Destroy;
begin
  inherited;
  FWarnings.Free;
end;

function TBookImportScan.GetExamined: Integer;
begin
  Result := TInterlocked.CompareExchange(FExamined,0,0);
end;

function TBookImportScan.GetFound: Integer;
begin
  Result := TInterlocked.CompareExchange(FFound,0,0);
end;

function TBookImportScan.GetCompared: Integer;
begin
  Result := TInterlocked.CompareExchange(FCompared,0,0);
end;

function TBookImportScan.GetCatalogRows: Integer;
begin
  Result := TInterlocked.CompareExchange(FCatalogRows,0,0);
end;

function TBookImportScan.GetChecking: Boolean;
begin
  Result := TInterlocked.CompareExchange(FChecking,0,0)<>0;
end;

procedure TBookImportScan.CheckCanceled;
begin
  if Terminated then Abort;
end;

procedure TBookImportScan.Warn(const Path, Reason: string);
begin
  var Issue: TImportIssue;
  Issue.Path := Path;
  Issue.Reason := Reason;
  FWarnings.Add(Issue);
  FWarningCount := FWarnings.Count;
end;

function ImportAccessProblem(Code: DWORD): string;
begin
  case Code of
    ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND: Result := 'файл или папка не найдены';
    ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION:
      Result := 'файл занят. Закройте его в другой программе и повторите сканирование';
    ERROR_ACCESS_DENIED: Result := 'нет доступа. Проверьте права на чтение';
    ERROR_NOT_READY, ERROR_BAD_NETPATH, ERROR_BAD_NET_NAME:
      Result := 'диск или сетевая папка недоступны. Проверьте подключение';
    ERROR_FILENAME_EXCED_RANGE: Result := 'слишком длинный путь к файлу или папке';
    ERROR_SUCCESS: Result := 'не удалось прочитать файл. Повторите сканирование';
  else
    Result := SysErrorMessage(Code);
  end;
end;

procedure TBookImportScan.FindFiles;
var
  Files: TList<TBookImportFile>;
  Visited: TDictionary<string,Boolean>;
  Folder: string;
  Calibre: TCalibreScanScope;
  Data: WIN32_FILE_ATTRIBUTE_DATA;
  IncludeDirectory: TFunc<string,Boolean>;
  AddFile: TProc<string,Int64,Boolean>;
begin
  IncludeDirectory := function(Path: string): Boolean
  begin
    Result := (FOptions.Recursive or SameText(ExcludeTrailingPathDelimiter(Path),
      ExcludeTrailingPathDelimiter(Folder))) and
      not Calibre.SkipDirectory(Path) and
      Visited.TryAdd(ImportFileKey(ExcludeTrailingPathDelimiter(Path)),True);
  end;

  AddFile := procedure(Path: string; Size: Int64; ExplicitFile: Boolean)
  begin
    CheckCanceled;
    TInterlocked.Increment(FExamined);
    var Extension := ExtractFileExt(Path).ToLowerInvariant;
    if not IsLocalImportFormat(Extension) then
    begin
      if not ExplicitFile or (FOptions.Filter<>iffAll) then Exit;
      // Only a manually selected file with an unfamiliar suffix needs a
      // signature probe. It can disappear or be locked after enumeration.
      try
        if not IsLocalImportFormat(DetectReaderExtension(DeletionNativePath(Path))) then
        begin
          Warn(Path,'не удалось распознать формат книги');
          Exit;
        end;
      except
        on E: EFOpenError do
        begin
          Warn(Path,ImportAccessProblem(ProbeBookReadError(Path,FILE_SHARE_READ or FILE_SHARE_WRITE)));
          Exit;
        end;
        on E: Exception do
        begin
          if not ((E is EStreamError) or (E is EInOutError) or (E is EOSError)) then raise;
          Warn(Path,'не удалось прочитать файл. Проверьте доступ и повторите сканирование');
          Exit;
        end;
      end;
    end;
    if Calibre.IsCompanionCover(Path) then Exit;
    if Path.EndsWith('.fb2.zip',True) then Extension := '.fb2.zip';
    if FOptions.Filter<>iffAll then
    begin
      var Matches := False;
      for var Wanted in FOptions.Extensions do
        if Wanted=Extension then
        begin
          Matches := True;
          Break;
        end;
      if Matches<>(FOptions.Filter=iffInclude) then Exit;
    end;
    if not Visited.TryAdd(ImportFileKey(Path),True) then Exit;
    if Size<=0 then
    begin
      Warn(Path,'файл пуст');
      Exit;
    end;
    var Item := Default(TBookImportFile);
    Item.Path := Path;
    Item.Size := Size;
    Files.Add(Item);
    TInterlocked.Increment(FFound);
  end;
  Files := TList<TBookImportFile>.Create;
  Visited := nil;
  try
    Visited := TDictionary<string,Boolean>.Create;
    for var Source in FOptions.Sources do
    begin
      CheckCanceled;
      var Path := TPath.GetFullPath(Source);
      if not GetFileAttributesEx(PChar(DeletionNativePath(Path)),GetFileExInfoStandard,@Data) then
      begin
        Warn(Path,ImportAccessProblem(GetLastError));
        Continue;
      end;
      if (Data.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT)<>0 then
      begin
        Warn(Path,'ссылка или перенаправленная папка. Выберите исходный путь');
        Continue;
      end;
      if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY)<>0 then
        Folder := Path
      else
        Folder := ExtractFileDir(Path);
      if Calibre.SkipDirectory(Folder,True) then Continue;
      if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY)=0 then
        AddFile(Path,(Int64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow,True)
      else if not ScanLiveFolder(Path,nil,
        function: Boolean begin Result := Terminated; end,'',
        IncludeDirectory,
        procedure(FileName: string; Size: Int64) begin AddFile(FileName,Size,False); end,
        procedure(Directory: string) begin Warn(Directory,'не удалось просмотреть папку'); end).Complete then
        Warn(Path,'папка недоступна или изменилась во время сканирования');
    end;
    FFiles := Files.ToArray;
  finally
    AddFile := nil;
    IncludeDirectory := nil;
    Visited.Free;
    Files.Free;
  end;
end;

function TBookImportScan.Sample(const Path: string; Size: Int64): string;
const SampleSize = 4096;
begin
  Result := '';
  try
    var Input := TFileStream.Create(DeletionNativePath(Path),fmOpenRead or fmShareDenyWrite);
    try
      if Input.Size<>Size then Exit;
      var Bytes: TBytes;
      if Size<=SampleSize*2 then
      begin
        SetLength(Bytes,Integer(Size));
        Input.ReadBuffer(Bytes[0],Length(Bytes));
      end
      else
      begin
        SetLength(Bytes,SampleSize*2);
        Input.ReadBuffer(Bytes[0],SampleSize);
        Input.Position := Size-SampleSize;
        Input.ReadBuffer(Bytes[SampleSize],SampleSize);
      end;
      var Digest := THashSHA2.Create;
      Digest.Update(Bytes);
      Result := IntToStr(Size)+':'+Digest.HashAsString;
    finally
      Input.Free;
    end;
  except
    on E: EStreamError do Exit;
    on E: EInOutError do Exit;
  end;
end;

function TBookImportScan.SameFileContents(const Left, Right: string; Size: Int64): Boolean;
var
  First, Second: TFileStream;
  A, B: TBytes;
  Count: Integer;
begin
  Result := False;
  try
    First := TFileStream.Create(DeletionNativePath(Left),fmOpenRead or fmShareDenyWrite);
    try
      Second := TFileStream.Create(DeletionNativePath(Right),fmOpenRead or fmShareDenyWrite);
      try
        if (First.Size<>Size) or (Second.Size<>Size) then Exit;
        SetLength(A,64*1024);
        SetLength(B,Length(A));
        while Size>0 do
        begin
          CheckCanceled;
          Count := Length(A);
          if Size<Count then Count := Integer(Size);
          First.ReadBuffer(A[0],Count);
          Second.ReadBuffer(B[0],Count);
          if not CompareMem(@A[0],@B[0],Count) then Exit;
          Dec(Size,Count);
        end;
        Result := True;
      finally
        Second.Free;
      end;
    finally
      First.Free;
    end;
  except
    on E: EStreamError do Exit;
    on E: EInOutError do Exit;
  end;
end;

procedure TBookImportScan.FindDuplicates;
var
  Paths: TDictionary<string,Integer>;
  Sizes: TDictionary<Int64,Integer>;
  Copies: TDictionary<string,Boolean>;
  Samples: TObjectDictionary<string,TList<string>>;
  Root, ManagedFolder: string;
  DB: TSQLiteDatabase;
  Query: TSQLiteQuery;
  Data: WIN32_FILE_ATTRIBUTE_DATA;

  function SamplePaths(const Path: string; Size: Int64): TList<string>;
  begin
    var Key := Sample(Path,Size);
    if Key='' then Exit(nil);
    if not Samples.TryGetValue(Key,Result) then
    begin
      Result := TList<string>.Create;
      Samples.Add(Key,Result);
    end;
  end;

begin
  if (Length(FFiles)=0) or (FOptions.DuplicateMode=idmAddAll) then Exit;
  var CompareBytes := FOptions.DuplicateMode=idmPathAndContent;
  TInterlocked.Exchange(FChecking,1);
  Paths := nil;
  Sizes := nil;
  Copies := nil;
  Samples := nil;
  try
    Paths := TDictionary<string,Integer>.Create;
    Sizes := TDictionary<Int64,Integer>.Create;
    Copies := TDictionary<string,Boolean>.Create;
    Samples := TObjectDictionary<string,TList<string>>.Create([doOwnsValues]);
    for var I := 0 to High(FFiles) do
    begin
      CheckCanceled;
      Paths.Add(ImportFileKey(FFiles[I].Path),I);
      if not CompareBytes then Continue;
      var Count: Integer;
      Sizes.TryGetValue(FFiles[I].Size,Count);
      Sizes.AddOrSetValue(FFiles[I].Size,Count+1);
    end;
    Root := FCollection.GetRootPath;
    ManagedFolder := IncludeTrailingPathDelimiter(TPath.Combine(Root,ImportedBookFolder));
    DB := TSQLiteDatabase.CreateReadOnly(FCollection.DBFileName);
    try
      Query := DB.NewQuery('SELECT Folder,FileName,Ext FROM Books WHERE IsDeleted=0');
      try
        Query.Open;
        while not Query.Eof do
        begin
          CheckCanceled;
          var Container := TPath.Combine(Root,Query.FieldAsString(0));
          var Path := Container;
          if not IsArchiveExt(Container) then
            Path := TPath.Combine(Container,Query.FieldAsString(1))+Query.FieldAsString(2);
          var Key := ImportFileKey(Path);
          var Index: Integer;
          if Paths.TryGetValue(Key,Index) then
          begin
            FFiles[Index].Duplicate := True;
            FFiles[Index].KnownPath := True;
          end;
          if CompareBytes and Path.StartsWith(ManagedFolder,True) and Copies.TryAdd(Key,True) and
            GetFileAttributesEx(PChar(DeletionNativePath(Path)),GetFileExInfoStandard,@Data) then
          begin
            var Size := (Int64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow;
            if Sizes.ContainsKey(Size) then
            begin
              var Matches := SamplePaths(Path,Size);
              if Assigned(Matches) then Matches.Add(Path);
              Sizes.AddOrSetValue(Size,2);
            end;
          end;
          TInterlocked.Increment(FCatalogRows);
          Query.Next;
        end;
      finally
        Query.Free;
      end;
    finally
      DB.Free;
    end;
    if not CompareBytes then
    begin
      for var Item in FFiles do
        if Item.KnownPath then Inc(FDuplicates);
      TInterlocked.Exchange(FCompared,Length(FFiles));
      Exit;
    end;
    // Keep a file already in the catalogue ahead of any identical new source.
    for var Item in FFiles do
      if Item.Duplicate and (Sizes[Item.Size]>1) then
      begin
        CheckCanceled;
        var Matches := SamplePaths(Item.Path,Item.Size);
        if Assigned(Matches) then Matches.Add(Item.Path);
      end;
    for var I := 0 to High(FFiles) do
    begin
      CheckCanceled;
      if not FFiles[I].Duplicate and (Sizes[FFiles[I].Size]>1) then
      begin
        var Matches := SamplePaths(FFiles[I].Path,FFiles[I].Size);
        if Assigned(Matches) then
        begin
          for var Other in Matches do
            if SameFileContents(FFiles[I].Path,Other,FFiles[I].Size) then
            begin
              FFiles[I].Duplicate := True;
              Break;
            end;
          if not FFiles[I].Duplicate then Matches.Add(FFiles[I].Path);
        end;
      end;
      if FFiles[I].Duplicate then Inc(FDuplicates);
      TInterlocked.Increment(FCompared);
    end;
  finally
    Samples.Free;
    Copies.Free;
    Sizes.Free;
    Paths.Free;
  end;
end;

procedure TBookImportScan.Execute;
begin
  try
    FindFiles;
    FindDuplicates;
  except
    on E: Exception do
      if not Terminated then FError := E.Message;
  end;
end;

end.
