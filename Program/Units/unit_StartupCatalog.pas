unit unit_StartupCatalog;

interface

uses Winapi.Windows, System.Classes, System.SysUtils, System.Generics.Collections,
  unit_Globals, unit_Interfaces;

type
  TRecordArrayIterator<T: record> = class(TInterfacedObject, IIterator<T>)
  private
    FRows: TArray<T>;
    FIndex: Integer;
  public
    constructor Create(const Rows: TArray<T>);
    function Next(out Value: T): Boolean;
    function RecordCount: Integer;
  end;

  TStartupCatalogData = class
  public
    Collection: IBookCollection;
    Authors: IAuthorIterator;
    Series, PublisherSeries: ISeriesIterator;
    AuthorCount, BookCount, SeriesCount: Integer;
  end;

  TStartupCatalogLoader = class(TThread)
  private
    FFileName: string;
    FCollectionID: Integer;
    FHideDeleted, FLocalOnly, FLoadPublisher: Boolean;
    FLoadAuthors, FLoadSeries: Boolean;
    FData: TStartupCatalogData;
    FError: string;
    function Cancelled: Boolean;
  protected
    procedure Execute; override;
  public
    {$IFDEF MHL_SQL_PROFILE}
    class var BeforeReadForProfile: TProc;
    {$ENDIF}
    constructor Create(const FileName: string; CollectionID: Integer;
      HideDeleted, LocalOnly, LoadPublisher: Boolean;
      LoadAuthors: Boolean = True; LoadSeries: Boolean = True);
    destructor Destroy; override;
    function TakeData: TStartupCatalogData;
    property Error: string read FError;
  end;

  TAlphabetLoader = class(TThread)
  private
    FFileName, FTempDirectory: string;
    FHideDeleted, FLocalOnly: Boolean;
    function Cancelled: Boolean;
  protected
    procedure Execute; override;
  public
    AuthorLetters, SeriesLetters: string;
    constructor Create(const FileName, TempDirectory: string; HideDeleted, LocalOnly: Boolean);
  end;

  TGenreCountsLoader = class(TThread)
  private
    FFileName, FTempDirectory: string;
    FHideDeleted, FLocalOnly, FIncludeNested, FDirectOnly: Boolean;
    FCounts: TDictionary<string, Int64>;
    function Cancelled: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const FileName, TempDirectory: string;
      HideDeleted, LocalOnly, IncludeNested: Boolean; DirectOnly: Boolean = False);
    destructor Destroy; override;
    function FindCount(const GenreCode: string): Int64;
    property IncludeNested: Boolean read FIncludeNested;
  end;

  // Single producer, single consumer. Only the producer enters the source.
  // Bounded slots transfer ownership of managed records to the VCL thread.
  TStreamedRows<T: record> = class(TThread)
  private const
    Slots = 4;
  private
    FFactory: TFunc<IIterator<T>>;
    FBuffers: array[0..Slots-1] of TArray<T>;
    FAvailable, FSpace: THandle;
    FWrite, FRead, FPos: Integer;
    FCurrent: TArray<T>;
    FError: string;
    function Cancelled: Boolean;
    function ReadBatch(const Pump: TFunc<Boolean>): Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const Factory: TFunc<IIterator<T>>);
    destructor Destroy; override;
    function Next(out Value: T; const Pump: TFunc<Boolean>): Boolean;
    function RemainingInBatch: Integer;
    property Error: string read FError;
  end;

  TBookListLoader = TStreamedRows<TBookRecord>;

implementation

uses System.Character, System.Variants, SQLiteWrap,
  unit_Consts, unit_SystemDatabase_SQLite;

constructor TAlphabetLoader.Create(const FileName, TempDirectory: string; HideDeleted, LocalOnly: Boolean);
begin
  inherited Create(True);
  FFileName := FileName;
  FTempDirectory := TempDirectory;
  FHideDeleted := HideDeleted;
  FLocalOnly := LocalOnly;
end;

function TAlphabetLoader.Cancelled: Boolean;
begin
  Result := Terminated;
end;

procedure TAlphabetLoader.Execute;
var DB: TSQLiteDatabase;
  function Initials(const Source, SearchField, LinkTable, Key: string; RequireLink: Boolean): string;
  var SQL, Link, Prefix: string;
  begin
    // Match the catalogue selectors. One bounded index seek per letter, no
    // GROUP BY substr() over the full name index. Missing indices fail open.
    Link := '';
    if RequireLink or FHideDeleted or FLocalOnly then
    begin
      Link := ' AND EXISTS (SELECT 1 FROM ' + LinkTable + ' l';
      if FHideDeleted or FLocalOnly then
        Link := Link + ' CROSS JOIN Books b ON b.BookID = l.BookID';
      Link := Link + ' WHERE l.' + Key + ' = s.' + Key;
      if FHideDeleted then Link := Link + ' AND b.IsDeleted = 0';
      if FLocalOnly then Link := Link + ' AND b.IsLocal = 1';
      Link := Link + ')';
    end;
    SQL := 'SELECT EXISTS (SELECT 1 FROM ' + Source + ' s INDEXED BY IX' + Source + '_' +
      SearchField + ' WHERE s.' + SearchField + ' LIKE ?' + Link + ')';
    Result := '';
    for var Letter in CYRILLIC_ALPHABET + LATIN_ALPHABET do
    begin
      if Terminated then Exit;
      Prefix := Letter + '%';
      if DB.QuerySingleInt(SQL, [Prefix]) <> 0 then Result := Result + Letter;
    end;
  end;
begin
  SQLiteCancelCallback := Cancelled;
  try
    if Terminated then Exit;
    DB := TSQLiteDatabase.CreateReadOnly(FFileName, FTempDirectory);
    try
      AuthorLetters := Initials('Authors', 'SearchName', 'Author_List', 'AuthorID', True);
      SeriesLetters := Initials('Series', 'SearchSeriesTitle', 'Series_List', 'SeriesID', False);
    finally DB.Free; end;
  finally SQLiteCancelCallback := nil; end;
end;

constructor TGenreCountsLoader.Create(const FileName, TempDirectory: string;
  HideDeleted, LocalOnly, IncludeNested, DirectOnly: Boolean);
begin
  inherited Create(True);
  FFileName := FileName;
  FTempDirectory := TempDirectory;
  FHideDeleted := HideDeleted;
  FLocalOnly := LocalOnly;
  FIncludeNested := IncludeNested;
  FDirectOnly := DirectOnly;
  FCounts := TDictionary<string, Int64>.Create;
end;

destructor TGenreCountsLoader.Destroy;
begin
  Terminate;
  inherited;
  FCounts.Free;
end;

function TGenreCountsLoader.Cancelled: Boolean;
begin
  Result := Terminated;
end;

function TGenreCountsLoader.FindCount(const GenreCode: string): Int64;
begin
  if not FCounts.TryGetValue(GenreCode, Result) then Result := 0;
end;

procedure TGenreCountsLoader.Execute;
var Database: TSQLiteDatabase; Query: TSQLiteQuery;
  ExpandCondition, Visibility, BookFilter: string;
begin
  ExpandCondition := '';
  if not FIncludeNested then ExpandCondition := ' WHERE root.ParentCode = ''0''';
  Visibility := '';
  if FLocalOnly then
  begin
    BookFilter := ' AND b.IsLocal = 1';
    if FHideDeleted then BookFilter := BookFilter + ' AND b.IsDeleted = 0';
    Visibility := ' AND EXISTS (SELECT 1 FROM Books b WHERE b.BookID = gl.BookID' + BookFilter + ')';
  end
  else if FHideDeleted then
    // Build the small set of excluded IDs once, avoiding a book lookup for every tag.
    Visibility := ' AND gl.BookID NOT IN (SELECT BookID FROM Books WHERE IsDeleted <> 0)';
  SQLiteCancelCallback := Cancelled;
  try
    if Cancelled then Exit;
    Database := TSQLiteDatabase.CreateReadOnly(FFileName, FTempDirectory);
    try
      // Count distinct book rows once per branch, even when they have several tags.
      if FDirectOnly then
        Query := Database.NewQuery('SELECT gl.GenreCode, COUNT(*) FROM Genre_List gl WHERE 1=1' +
          Visibility + ' GROUP BY gl.GenreCode')
      else Query := Database.NewQuery(
        'SELECT root.GenreCode, (SELECT COUNT(DISTINCT gl.BookID) FROM Genre_List gl' +
        ' WHERE gl.GenreCode IN (WITH RECURSIVE descendants(GenreCode) AS (' +
        'SELECT root.GenreCode UNION ' +
        'SELECT g.GenreCode FROM Genres g JOIN descendants d ON g.ParentCode = d.GenreCode' +
        ExpandCondition + ') SELECT GenreCode FROM descendants)' +
        Visibility + ') FROM Genres root');
      try
        Query.Open;
        while not Query.Eof and not Cancelled do
        begin
          FCounts.Add(Query.FieldAsString(0), Query.FieldAsInt(1));
          Query.Next;
        end;
      finally
        Query.Free;
      end;
    finally
      Database.Free;
    end;
  finally
    SQLiteCancelCallback := nil;
  end;
end;

constructor TRecordArrayIterator<T>.Create(const Rows: TArray<T>);
begin inherited Create; FRows := Rows; end;

function TRecordArrayIterator<T>.Next(out Value: T): Boolean;
begin
  Result := FIndex < Length(FRows);
  if Result then begin Value := FRows[FIndex]; Inc(FIndex); end;
end;

function TRecordArrayIterator<T>.RecordCount: Integer;
begin Result := Length(FRows); end;

constructor TStartupCatalogLoader.Create(const FileName: string; CollectionID: Integer;
  HideDeleted, LocalOnly, LoadPublisher, LoadAuthors, LoadSeries: Boolean);
begin
  inherited Create(True);
  FFileName := FileName; FCollectionID := CollectionID;
  FHideDeleted := HideDeleted; FLocalOnly := LocalOnly; FLoadPublisher := LoadPublisher;
  FLoadAuthors := LoadAuthors; FLoadSeries := LoadSeries;
end;

destructor TStartupCatalogLoader.Destroy;
begin
  Terminate;
  inherited;
  FData.Free;
end;

function TStartupCatalogLoader.Cancelled: Boolean;
begin Result := Terminated; end;

function TStartupCatalogLoader.TakeData: TStartupCatalogData;
begin Result := FData; FData := nil; end;

procedure TStartupCatalogLoader.Execute;
var SystemData: ISystemData; AuthorFilter, SeriesFilter:string; Counts:TSQLiteDatabase;
  function LetterFilter(const Saved: string): string;
  begin
    Result := Char.ToUpper(Copy(Saved,1,1));
    if Pos(Result, LATIN_ALPHABET + CYRILLIC_ALPHABET) = 0 then
      Result := ALPHA_FILTER_ALL;
  end;
begin
  SQLiteCancelCallback := Cancelled;
  try
    try
      {$IFDEF MHL_SQL_PROFILE}
      if Assigned(BeforeReadForProfile) then BeforeReadForProfile();
      {$ENDIF}
      if Cancelled then Abort;
      SystemData := TSystemData_SQLite.Create(FFileName);
      FData := TStartupCatalogData.Create;
      if not SystemData.HasCollections then Exit;
      FCollectionID := SystemData.FindFirstExistingCollectionID(FCollectionID);
      if FCollectionID < 0 then Exit;
      FData.Collection := SystemData.GetCollection(FCollectionID);
      FData.Collection.SetHideDeleted(FHideDeleted);
      FData.Collection.SetShowLocalOnly(FLocalOnly and isOnlineCollection(FData.Collection.CollectionCode));
      if FLoadAuthors or FLoadSeries or FLoadPublisher then
        FData.Collection.GetStatistics(FData.AuthorCount,FData.BookCount,FData.SeriesCount)
      else
      begin
        // Empty Search needs only the small/large threshold used to restore
        // inactive letter filters, never exact counts over the whole library.
        Counts:=TSQLiteDatabase.CreateReadOnly(SystemData.GetCollectionInfo(FCollectionID).DBFileName);
        try
          FData.AuthorCount:=Counts.QuerySingleInt('SELECT count(*) FROM (SELECT 1 FROM Authors LIMIT 501)');
          FData.BookCount:=Counts.QuerySingleInt('SELECT count(*) FROM (SELECT 1 FROM Books LIMIT 501)');
          FData.SeriesCount:=Counts.QuerySingleInt('SELECT count(*) FROM (SELECT 1 FROM Series LIMIT 501)');
        finally Counts.Free; end;
      end;
      AuthorFilter := VarToStr(FData.Collection.GetProperty(PROP_LAST_AUTHOR));
      if AuthorFilter = '' then
        if FData.AuthorCount > 500 then AuthorFilter := 'А' else AuthorFilter := ALPHA_FILTER_ALL;
      SeriesFilter := VarToStr(FData.Collection.GetProperty(PROP_LAST_SERIES));
      if SeriesFilter = '' then
        if FData.BookCount > 500 then SeriesFilter := 'А' else SeriesFilter := ALPHA_FILTER_ALL;
      FData.Collection.SetAuthorFilterType(LetterFilter(AuthorFilter));
      FData.Collection.SetSeriesFilterType(LetterFilter(SeriesFilter));
      // Keep the prepared selectors, not a second in-memory catalogue.
      // The visible tree owns iteration and can paint the very first batch.
      if FLoadAuthors then FData.Authors := FData.Collection.GetAuthorIterator(amFullFilter);
      if FLoadSeries then FData.Series := FData.Collection.GetSeriesIterator(smFullFilter);
      if FLoadPublisher then FData.PublisherSeries := FData.Collection.GetPublisherSeriesIterator('');
    except on E: Exception do FError := E.Message; end;
  finally
    SQLiteCancelCallback := nil;
    if Assigned(SystemData) then SystemData.ClearCollectionCache;
    SystemData := nil;
  end;
end;

constructor TStreamedRows<T>.Create(const Factory: TFunc<IIterator<T>>);
begin
  inherited Create(True);
  FFactory := Factory;
  FAvailable := CreateSemaphore(nil, 0, Slots, nil);
  if FAvailable = 0 then RaiseLastOSError;
  FSpace := CreateSemaphore(nil, Slots, Slots, nil);
  if FSpace = 0 then RaiseLastOSError;
end;

destructor TStreamedRows<T>.Destroy;
begin
  Terminate;
  // Destroying a suspended thread must never invoke its factory. The timed
  // wait in Execute also releases a producer blocked behind a cancelled view.
  inherited;
  if FAvailable <> 0 then CloseHandle(FAvailable);
  if FSpace <> 0 then CloseHandle(FSpace);
end;

function TStreamedRows<T>.Cancelled: Boolean;
begin Result := Terminated; end;

procedure TStreamedRows<T>.Execute;
var
  Source: IIterator<T>;
  Count, Limit: Integer;
  Started: UInt64;
  Last: Boolean;
begin
  if Terminated then Exit;
  SQLiteCancelCallback := Cancelled;
  try
    try
      Source := FFactory();
      Limit := 128;
      Last := False;
      while not Terminated and not Last do
      begin
        case WaitForSingleObject(FSpace, 16) of
          WAIT_TIMEOUT: Continue;
          WAIT_OBJECT_0: ;
        else RaiseLastOSError; end;
        SetLength(FBuffers[FWrite], Limit);
        Count := 0;
        Started := GetTickCount64;
        while (Count < Limit) and not Terminated do
        begin
          if not Source.Next(FBuffers[FWrite][Count]) then
          begin Last := True; Break; end;
          Inc(Count);
          // Slow individual rows should not hold the first screen hostage.
          if ((Count and 7) = 0) and (GetTickCount64 - Started >= 40) then Break;
        end;
        if Terminated or (Count = 0) then Break;
        SetLength(FBuffers[FWrite], Count);
        FWrite := (FWrite + 1) mod Slots;
        if not ReleaseSemaphore(FAvailable, 1, nil) then RaiseLastOSError;
        Limit := 1024;
      end;
    except
      on E: Exception do if not Terminated then
      begin
        FError := E.Message;
        if FError = '' then FError := E.ClassName;
      end;
    end;
  finally
    SQLiteCancelCallback := nil;
    Source := nil;
    FFactory := nil;
  end;
end;

function TStreamedRows<T>.ReadBatch(const Pump: TFunc<Boolean>): Boolean;
var Handles: array[0..1] of THandle;
begin
  // Drain published rows before observing the signalled thread handle.
  Handles[0] := FAvailable;
  Handles[1] := Handle;
  repeat
    if Assigned(Pump) and Pump() then
    begin Terminate; Abort; end;
    case WaitForMultipleObjects(2, @Handles[0], False, 12) of
      WAIT_OBJECT_0:
        begin
          FCurrent := FBuffers[FRead];
          FBuffers[FRead] := nil;
          FRead := (FRead + 1) mod Slots;
          FPos := 0;
          if not ReleaseSemaphore(FSpace, 1, nil) then RaiseLastOSError;
          Exit(True);
        end;
      WAIT_OBJECT_0 + 1:
        begin
          if FError <> '' then raise Exception.Create(FError);
          if FatalException <> nil then raise Exception.Create(Exception(FatalException).Message);
          Exit(False);
        end;
      WAIT_TIMEOUT: ;
    else RaiseLastOSError; end;
  until False;
end;

function TStreamedRows<T>.RemainingInBatch: Integer;
begin
  Result := Length(FCurrent) - FPos;
end;

function TStreamedRows<T>.Next(out Value: T; const Pump: TFunc<Boolean>): Boolean;
begin
  if (FPos = Length(FCurrent)) and not ReadBatch(Pump) then Exit(False);
  // Move, rather than duplicate, strings/arrays. The output record is owned
  // by the consumer and the emptied slot can safely be finalized.
  System.Move(FCurrent[FPos], Value, SizeOf(T));
  FillChar(FCurrent[FPos], SizeOf(T), 0);
  Inc(FPos);
  Result := True;
end;

end.
