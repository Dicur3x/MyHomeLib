unit unit_CalibreLibrary;

interface

uses System.SysUtils, Vcl.Graphics, SQLiteWrap, unit_FB2PublisherMetadataReader;

const
  CalibreDatabaseName = 'metadata.db';
  CalibreMetadataName = 'metadata.opf';
  CalibreCoverName = 'cover.jpg';
  CalibreDataName = 'data';
  CalibreTrashName = '.caltrash';
  CalibreNotesName = '.calnotes';

type
  // Per scan, never shared between workers. A selected directory may be
  // above a library, inside it, or contain several independent libraries.
  TCalibreScanScope = record
  private
    FLastRoot: string;
  public
    function LibraryForFolder(const Directory: string): string;
    function SkipDirectory(const Directory: string; CheckParents: Boolean = False): Boolean;
    function IsCompanionCover(const Path: string): Boolean;
  end;

  TCalibreLibrary = class
  private
    FRoot: string;
    FDatabase: TSQLiteDatabase;
    function MatchesFile(const BookFile, RelativeFolder, FormatName: string): Boolean;
  public
    constructor Create(const Root: string);
    destructor Destroy; override;
    function ContainsBookFile(const BookFile: string): Boolean;
    function ReadMetadata(const BookFile: string; out Metadata: TFB2CatalogMetadata): Boolean;
  end;

function CalibreLibraryForBook(const BookFile: string): string;
function CalibreBookID(const BookFile: string): Int64;
function IsCalibreBookFolder(const LibraryRoot, Folder: string): Boolean;
function LoadCalibreBookCover(const BookFile: string): TGraphic;
function CalibreBookAttachments(const BookFile: string; out DataFolder: string): TArray<string>;

implementation

uses System.Classes, System.IOUtils, System.Generics.Collections, Winapi.Windows,
  unit_FB2Utils, unit_LiveFolderScan, unit_ZipMemberDeletion;

function CalibreBookID(const BookFile: string): Int64;
var Name: string; Start: Integer;
begin
  Result := 0;
  Name := ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(BookFile)));
  Start := Name.LastIndexOf(' (');
  if (Start<0) or not Name.EndsWith(')') then Exit;
  if not TryStrToInt64(Name.Substring(Start+2,Name.Length-Start-3),Result) or (Result<0) then Result:=0;
end;

function IsCalibreBookFolder(const LibraryRoot, Folder: string): Boolean;
var BookFolder: string;
begin
  BookFolder := ExcludeTrailingPathDelimiter(Folder);
  Result := SameFileName(ExcludeTrailingPathDelimiter(ExtractFileDir(ExtractFileDir(BookFolder))),
    ExcludeTrailingPathDelimiter(LibraryRoot)) and
    (CalibreBookID(IncludeTrailingPathDelimiter(BookFolder))>0);
end;

function FindCalibreRoot(const Directory: string): string;
var Folder, Parent: string;
begin
  Result := '';
  if Directory='' then Exit;
  Folder := IncludeTrailingPathDelimiter(Directory);
  repeat
    if FileExists(DeletionNativePath(TPath.Combine(Folder,CalibreDatabaseName))) then Exit(Folder);
    Parent := ExtractFilePath(ExcludeTrailingPathDelimiter(Folder));
    if (Parent='') or SameText(Folder,Parent) then Exit;
    Folder := Parent;
  until False;
end;

function CalibreLibraryForBook(const BookFile: string): string;
begin
  if CalibreBookID(BookFile)=0 then Exit('');
  Result := FindCalibreRoot(ExtractFilePath(BookFile));
end;

function TCalibreScanScope.LibraryForFolder(const Directory: string): string;
begin
  if (FLastRoot='') or not IncludeTrailingPathDelimiter(Directory).StartsWith(FLastRoot,True) then
    FLastRoot := FindCalibreRoot(Directory);
  Result := FLastRoot;
end;

function TCalibreScanScope.SkipDirectory(const Directory: string; CheckParents: Boolean): Boolean;
var Folder, Parent, Name: string;
begin
  Result := False;
  Folder := ExcludeTrailingPathDelimiter(Directory);
  while Folder<>'' do
  begin
    Name := ExtractFileName(Folder);
    if SameText(Name,CalibreTrashName) or SameText(Name,CalibreNotesName) then Exit(True);
    Parent := ExtractFileDir(Folder);
    if SameText(Name,CalibreDataName) and (CalibreBookID(Folder)>0) and
      (LibraryForFolder(Parent)<>'') then Exit(True);
    if not CheckParents or SameFileName(Folder,Parent) then Break;
    Folder := Parent;
  end;
end;

function TCalibreScanScope.IsCompanionCover(const Path: string): Boolean;
begin
  Result := SameText(ExtractFileName(Path),CalibreCoverName) and
    ((CalibreBookID(Path)>0) or FileExists(DeletionNativePath(ExtractFilePath(Path)+CalibreMetadataName))) and
    (LibraryForFolder(ExtractFilePath(Path))<>'');
end;

constructor TCalibreLibrary.Create(const Root: string);
var Path: string; Attributes: DWORD; ApplicationID: Integer;
begin
  inherited Create;
  FRoot := IncludeTrailingPathDelimiter(TPath.GetFullPath(Root));
  Path := DeletionNativePath(TPath.Combine(FRoot,CalibreDatabaseName));
  Attributes := GetFileAttributes(PChar(Path));
  if (Attributes=INVALID_FILE_ATTRIBUTES) or
    ((Attributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT))<>0) then Exit;
  FDatabase := TSQLiteDatabase.CreateReadOnly(Path);
  FDatabase.SetTimeout(250);
  // Older calibre versions leave application_id unset. The book and format
  // records still have to match the actual file before metadata is accepted.
  ApplicationID := FDatabase.QuerySingleInt('PRAGMA application_id');
  if (ApplicationID<>0) and (ApplicationID<>$63616C69) then FreeAndNil(FDatabase);
end;

destructor TCalibreLibrary.Destroy;
begin
  FDatabase.Free;
  inherited;
end;

function TCalibreLibrary.MatchesFile(const BookFile, RelativeFolder, FormatName: string): Boolean;
var Folder: string;
begin
  Folder := ExtractFilePath(BookFile);
  Result := (Length(Folder)>Length(FRoot)) and Folder.StartsWith(FRoot,True) and
    SameFileName(Folder.Substring(FRoot.Length),IncludeTrailingPathDelimiter(RelativeFolder.Replace('/','\'))) and
    SameFileName(FormatName+ExtractFileExt(BookFile),ExtractFileName(BookFile));
end;

function TCalibreLibrary.ContainsBookFile(const BookFile: string): Boolean;
var ID: Int64; Extension: string; Query: TSQLiteQuery;
begin
  Result := False;
  ID := CalibreBookID(BookFile);
  Extension := ExtractFileExt(BookFile);
  if not Assigned(FDatabase) or (ID=0) or (Extension='') then Exit;
  Query := FDatabase.NewQuery('SELECT b.path,d.name FROM books b JOIN data d ON d.book=b.id '+
    'WHERE b.id=? AND d.format=?', [ID,Extension.Substring(1)]);
  try
    Query.Open;
    if Query.Eof or not MatchesFile(BookFile,Query.FieldAsString(0),Query.FieldAsString(1)) then Exit;
    Query.Next;
    Result := Query.Eof;
  finally Query.Free; end;
end;

function TCalibreLibrary.ReadMetadata(const BookFile: string;
  out Metadata: TFB2CatalogMetadata): Boolean;
var ID: Int64; Extension, Date: string; Number: Double; Query: TSQLiteQuery;
begin
  Result := False;
  Metadata := Default(TFB2CatalogMetadata);
  if not Assigned(FDatabase) then Exit;
  if not BookFile.StartsWith(FRoot,True) then Exit;
  ID := CalibreBookID(BookFile);
  Extension := ExtractFileExt(BookFile);
  if (ID=0) or (Extension='') then Exit;
  Query := FDatabase.NewQuery('SELECT b.path,d.name,b.title,b.pubdate,b.series_index,'+
    '(SELECT p.name FROM books_publishers_link l JOIN publishers p ON p.id=l.publisher WHERE l.book=b.id),'+
    '(SELECT s.name FROM books_series_link l JOIN series s ON s.id=l.series WHERE l.book=b.id),'+
    '(SELECT lang.lang_code FROM books_languages_link l JOIN languages lang ON lang.id=l.lang_code '+
      'WHERE l.book=b.id ORDER BY l.item_order LIMIT 1),'+
    '(SELECT val FROM identifiers WHERE book=b.id AND type=''isbn''),'+
    '(SELECT substr(text,1,262144) FROM comments WHERE book=b.id),'+
    '(SELECT group_concat(name,''; '') FROM (SELECT t.name FROM books_tags_link l JOIN tags t ON t.id=l.tag '+
      'WHERE l.book=b.id ORDER BY l.id LIMIT 1000)) '+
    'FROM books b JOIN data d ON d.book=b.id WHERE b.id=? AND d.format=?', [ID,Extension.Substring(1)]);
  try
    Query.Open;
    if Query.Eof or not MatchesFile(BookFile,Query.FieldAsString(0),Query.FieldAsString(1)) then Exit;
    Metadata.Title := Query.FieldAsString(2).Trim;
    Date := Query.FieldAsString(3);
    if not Date.StartsWith('0101-01-01') then Metadata.PubYear:=StrToIntDef(Copy(Date,1,4),0);
    if TryStrToFloat(Query.FieldAsString(4),Number,TFormatSettings.Invariant) and
      (Number>=0) and (Number<=5000) and (Frac(Number)=0) then Metadata.SeriesNumber:=Trunc(Number);
    Metadata.Publisher := Query.FieldAsString(5).Trim;
    Metadata.SeriesTitle := Query.FieldAsString(6).Trim;
    Metadata.Language := Query.FieldAsString(7);
    Metadata.ISBN := Query.FieldAsString(8).Trim;
    Metadata.Annotation := Query.FieldAsString(9);
    Metadata.Keywords := Query.FieldAsString(10);
    Query.Next;
    if not Query.Eof then Exit;
  finally Query.Free; end;
  Query := FDatabase.NewQuery('SELECT a.name,a.sort FROM books_authors_link l JOIN authors a ON a.id=l.author '+
    'WHERE l.book=? ORDER BY l.id LIMIT 256',[ID]);
  try
    Query.Open;
    while not Query.Eof do
    begin
      var Name:=Query.FieldAsString(0).Trim;
      if Name<>'' then
      begin
        Metadata.Authors := Metadata.Authors+[Name];
        Metadata.AuthorSortNames := Metadata.AuthorSortNames+[Query.FieldAsString(1)];
      end;
      Query.Next;
    end;
  finally Query.Free; end;
  Result := True;
end;

function CalibreBookAssetsFolder(const BookFile, AssetName: string): string;
var Folder, Root: string; Attr: DWORD; LibraryDB: TCalibreLibrary;
begin
  Result := '';
  if CalibreBookID(BookFile)=0 then Exit;
  Folder := ExtractFilePath(BookFile);
  Attr := GetFileAttributes(PChar(DeletionNativePath(Folder+AssetName)));
  if (Attr=INVALID_FILE_ATTRIBUTES) or ((Attr and FILE_ATTRIBUTE_REPARSE_POINT)<>0) then Exit;
  Root := CalibreLibraryForBook(BookFile);
  if (Root='') or not IsCalibreBookFolder(Root,Folder) then Exit;
  try
    LibraryDB := TCalibreLibrary.Create(Root);
    try
      if LibraryDB.ContainsBookFile(BookFile) then Result := Folder;
    finally LibraryDB.Free; end;
  except
    // The catalogue can still use the embedded cover when calibre is busy.
    on E: ESQLiteException do Result := '';
  end;
end;

function LoadCalibreBookCover(const BookFile: string): TGraphic;
const MaxCoverBytes = 32*1024*1024;
var Folder: string; Handle: THandle; Info: TByHandleFileInformation; Stream: THandleStream;
begin
  Result := nil;
  Folder := CalibreBookAssetsFolder(BookFile,CalibreCoverName);
  if Folder='' then Exit;
  Handle := CreateFile(PChar(DeletionNativePath(Folder+CalibreCoverName)),GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_DELETE,nil,OPEN_EXISTING,FILE_FLAG_OPEN_REPARSE_POINT,0);
  if Handle=INVALID_HANDLE_VALUE then Exit;
  try
    if not GetFileInformationByHandle(Handle,Info) or
      ((Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT))<>0) or
      (Info.nFileSizeHigh<>0) or (Info.nFileSizeLow>MaxCoverBytes) then Exit;
    Stream := THandleStream.Create(Handle);
    try Result := CreateGraphicFromStream(Stream,64*1024*1024); finally Stream.Free; end;
  finally CloseHandle(Handle); end;
end;

function CalibreBookAttachments(const BookFile: string; out DataFolder: string): TArray<string>;
var Folder: string; Snapshot: TLiveFolderSnapshot;
begin
  Result := nil;
  DataFolder := '';
  Folder := CalibreBookAssetsFolder(BookFile,CalibreDataName);
  if Folder='' then Exit;
  DataFolder := IncludeTrailingPathDelimiter(Folder+CalibreDataName);
  Snapshot := ScanLiveFolder(DataFolder,function(Path: string): Boolean begin Result := True; end);
  if not Snapshot.Complete then Exit;
  SetLength(Result,Length(Snapshot.Files));
  for var I:=0 to High(Result) do Result[I] := Snapshot.Files[I].Path.Substring(DataFolder.Length);
  TArray.Sort<string>(Result);
end;

end.
