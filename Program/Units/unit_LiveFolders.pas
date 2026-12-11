{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_LiveFolders;

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections, SQLiteWrap, unit_Globals,
  unit_LiveFolderScan, unit_ImportFB2Thread, unit_BookImportScan;

type
  TLiveFolderWatch = record
    ID, CollectionID: Integer;
    CatalogPath, Root, RootIdentity: string;
  end;

  TLiveFolderStore = class
  private
    FDB: TSQLiteDatabase;
  public
    constructor Create(const FileName: string);
    destructor Destroy; override;
    function Watches: TArray<TLiveFolderWatch>;
    procedure Add(const Collection: TCollectionInfo; const Root: string);
    procedure Remove(ID: Integer);
    function Tracked(ID: Integer): TArray<TLiveFolderFile>;
    procedure PinRoot(ID: Integer; const Identity: string);
    function CanRetry(ID: Integer; const Item: TLiveFolderFile): Boolean;
    procedure RetryLater(ID: Integer; const Item: TLiveFolderFile);
    procedure SaveFile(ID: Integer; const Source: TLiveFolderFile; const PreviousPath: string);
  end;

  TLiveFolderCheck = class(TThread)
  private
    FRoot: string;
  protected
    procedure Execute; override;
  public
    Snapshot: TLiveFolderSnapshot;
    ErrorMessage: string;
    constructor Create(const Root: string);
    destructor Destroy; override;
  end;

  TLiveFolderApply = class(TImportLocalBookThread)
  private
    FStorePath: string;
    FWatch: TLiveFolderWatch;
    FPrevious, FCurrent: TLiveFolderSnapshot;
    FChangedFiles, FSkippedArchiveBooks: Integer;
    FErrorMessage: string;
    FRetryDelay: UInt64;
    function RefreshCalibreCard(const Source, OpfFile: string; Key: TBookKey): Boolean;
  protected
    procedure WorkFunction; override;
  public
    constructor Create(const StorePath: string; const Watch: TLiveFolderWatch;
      const Previous, Current: TLiveFolderSnapshot);
    destructor Destroy; override;
    property ChangedFiles: Integer read FChangedFiles;
    property SkippedArchiveBooks: Integer read FSkippedArchiveBooks;
    property ErrorMessage: string read FErrorMessage;
    property RetryDelay: UInt64 read FRetryDelay;
  end;

  TLiveFolderMonitor = class
  private type
    TFolderState = class
      Watch: TLiveFolderWatch;
      Previous: TLiveFolderSnapshot;
      DueAt, RetryAt: UInt64;
      Changed: Boolean;
      Status: string;
    end;
  private
    FPath: string;
    FStore: TLiveFolderStore;
    FStates: TObjectList<TFolderState>;
    FCheck: TLiveFolderCheck;
    FApply: TLiveFolderApply;
    FCheckID, FApplyID: Integer;
    function StateFor(ID: Integer): TFolderState;
    function GetMutating: Boolean;
  public
    constructor Create(const FileName: string);
    destructor Destroy; override;
    procedure Reload;
    procedure Tick(const CanChange: TFunc<TLiveFolderWatch,Boolean>;
      out ChangedCollection, ChangedFiles: Integer);
    procedure Cancel;
    function Status(ID: Integer): string;
    property Store: TLiveFolderStore read FStore;
    property Mutating: Boolean read GetMutating;
  end;

function LiveFolderStorePath(const ProfileDir: string): string;
function LiveFolderMatches(const Watch: TLiveFolderWatch; const Collection: TCollectionInfo): Boolean;

implementation

uses
  Winapi.Windows, System.IOUtils, System.JSON, unit_CollectionPacking, unit_Consts, unit_MHLArchiveHelpers,
  unit_ZipMemberDeletion, unit_CalibreLibrary, unit_FB2PublisherMetadataReader;

const
  CalibreMetadataName = 'metadata.opf';
  CalibreDatabaseRevision = 'calibre-db';

function LiveFolderStorePath(const ProfileDir: string): string;
begin
  Result := TPath.Combine(ProfileDir, 'LiveFolders.sqlite');
end;

function LiveFolderMatches(const Watch: TLiveFolderWatch; const Collection: TCollectionInfo): Boolean;
begin
  Result := (Watch.CollectionID=Collection.ID) and
    SameText(Watch.CatalogPath, Collection.DBFileName);
end;

function PathKey(const Path: string): string;
begin
  Result := Path.ToUpperInvariant;
end;

constructor TLiveFolderStore.Create(const FileName: string);
begin
  inherited Create;
  FDB := TSQLiteDatabase.Create(FileName);
  FDB.ExecSQL('PRAGMA foreign_keys=ON');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS Watches (ID INTEGER PRIMARY KEY AUTOINCREMENT,'+
    'CollectionID INTEGER NOT NULL, CatalogPath TEXT NOT NULL, Root TEXT NOT NULL,'+
    'RootIdentity TEXT NOT NULL DEFAULT '''')');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS WatchedFiles (WatchID INTEGER NOT NULL REFERENCES Watches(ID) '+
    'ON DELETE CASCADE, PathKey TEXT NOT NULL, Path TEXT NOT NULL, Identity TEXT NOT NULL,'+
    'Revision TEXT NOT NULL, MetadataRevision TEXT NOT NULL DEFAULT '''', '+
    'PendingArchiveMembers TEXT NOT NULL DEFAULT '''', PRIMARY KEY(WatchID,PathKey))');
  if FDB.QuerySingleInt('SELECT COUNT(*) FROM pragma_table_info(''WatchedFiles'') WHERE name=''MetadataRevision''')=0 then
    FDB.ExecSQL('ALTER TABLE WatchedFiles ADD COLUMN MetadataRevision TEXT NOT NULL DEFAULT ''''');
  if FDB.QuerySingleInt('SELECT COUNT(*) FROM pragma_table_info(''WatchedFiles'') WHERE name=''PendingArchiveMembers''')=0 then
    FDB.ExecSQL('ALTER TABLE WatchedFiles ADD COLUMN PendingArchiveMembers TEXT NOT NULL DEFAULT ''''');
  FDB.ExecSQL('CREATE TABLE IF NOT EXISTS RetryFiles (WatchID INTEGER NOT NULL REFERENCES Watches(ID) '+
    'ON DELETE CASCADE, PathKey TEXT NOT NULL, Identity TEXT NOT NULL, Revision TEXT NOT NULL,'+
    'RetryAfter INTEGER NOT NULL, PRIMARY KEY(WatchID,PathKey))');
end;

destructor TLiveFolderStore.Destroy;
begin
  FDB.Free;
  inherited;
end;

function TLiveFolderStore.Watches: TArray<TLiveFolderWatch>;
var Query: TSQLiteQuery; Items: TList<TLiveFolderWatch>; Watch: TLiveFolderWatch;
begin
  Items := TList<TLiveFolderWatch>.Create;
  try
    Query := FDB.NewQuery('SELECT ID,CollectionID,CatalogPath,Root,RootIdentity FROM Watches ORDER BY ID');
    try
      Query.Open;
      while not Query.Eof do
      begin
        Watch.ID := Query.FieldAsInt(0);
        Watch.CollectionID := Query.FieldAsInt(1);
        Watch.CatalogPath := Query.FieldAsString(2);
        Watch.Root := Query.FieldAsString(3);
        Watch.RootIdentity := Query.FieldAsString(4);
        Items.Add(Watch);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
    Result := Items.ToArray;
  finally
    Items.Free;
  end;
end;

procedure TLiveFolderStore.Add(const Collection: TCollectionInfo; const Root: string);
var FullRoot, CompareRoot, Other, Identity: string;
begin
  FullRoot := IncludeTrailingPathDelimiter(TPath.GetFullPath(Root));
  Identity := LiveFolderRootIdentity(FullRoot);
  if Identity='' then raise EInOutError.Create('Папка недоступна для наблюдения.');
  CompareRoot := PathKey(FullRoot);
  FDB.Start('', 'IMMEDIATE');
  try
    for var Watch in Watches do
      if LiveFolderMatches(Watch, Collection) then
      begin
        Other := PathKey(IncludeTrailingPathDelimiter(Watch.Root));
        if CompareRoot.StartsWith(Other) or Other.StartsWith(CompareRoot) then
          raise EArgumentException.Create('Эта папка уже входит в наблюдаемую папку или содержит её.');
      end;
    FDB.ExecSQL('INSERT INTO Watches(CollectionID,CatalogPath,Root,RootIdentity) VALUES(?,?,?,?)',
      [Collection.ID,Collection.DBFileName,FullRoot,Identity]);
    FDB.Commit;
  except
    if FDB.InTransaction then FDB.Rollback;
    raise;
  end;
end;

procedure TLiveFolderStore.Remove(ID: Integer);
begin
  FDB.ExecSQL('DELETE FROM Watches WHERE ID=?', [ID]);
end;

function TLiveFolderStore.Tracked(ID: Integer): TArray<TLiveFolderFile>;
var Query: TSQLiteQuery; Items: TList<TLiveFolderFile>; Item: TLiveFolderFile;

  function ReadMembers(const Text: string): TArray<string>;
  begin
    Result := nil;
    if Text='' then Exit;
    var Value := TJSONObject.ParseJSONValue(Text);
    try
      if Value is TJSONArray then
      begin
        var Members := TJSONArray(Value);
        SetLength(Result,Members.Count);
        for var I:=0 to Members.Count-1 do Result[I] := Members.Items[I].Value;
      end;
    finally Value.Free; end;
  end;

begin
  Items := TList<TLiveFolderFile>.Create;
  try
    Query := FDB.NewQuery('SELECT Path,Identity,Revision,MetadataRevision,PendingArchiveMembers FROM WatchedFiles WHERE WatchID=?', [ID]);
    try
      Query.Open;
      while not Query.Eof do
      begin
        Item.Path := Query.FieldAsString(0);
        Item.Identity := Query.FieldAsString(1);
        Item.Revision := Query.FieldAsString(2);
        Item.MetadataRevision := Query.FieldAsString(3);
        Item.PendingArchiveMembers := ReadMembers(Query.FieldAsString(4));
        Item.Ready := True;
        Items.Add(Item);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
    Result := Items.ToArray;
  finally
    Items.Free;
  end;
end;

procedure TLiveFolderStore.PinRoot(ID: Integer; const Identity: string);
begin
  FDB.ExecSQL('UPDATE Watches SET RootIdentity=? WHERE ID=? AND RootIdentity=''''', [Identity,ID]);
end;

function TLiveFolderStore.CanRetry(ID: Integer; const Item: TLiveFolderFile): Boolean;
begin
  Result := FDB.QuerySingleInt('SELECT COUNT(*) FROM RetryFiles WHERE WatchID=? AND PathKey=? '+
    'AND Identity=? AND Revision=? AND RetryAfter > unixepoch()',
    [ID, PathKey(Item.Path), Item.Identity, Item.Revision+'|'+Item.MetadataRevision])=0;
end;

procedure TLiveFolderStore.RetryLater(ID: Integer; const Item: TLiveFolderFile);
begin
  FDB.ExecSQL('INSERT OR REPLACE INTO RetryFiles VALUES(?,?,?,?,unixepoch()+120)',
    [ID, PathKey(Item.Path), Item.Identity, Item.Revision+'|'+Item.MetadataRevision]);
end;

procedure TLiveFolderStore.SaveFile(ID: Integer; const Source: TLiveFolderFile; const PreviousPath: string);
var Pending: string; Members: TJSONArray;
begin
  Pending := '';
  if Length(Source.PendingArchiveMembers)>0 then
  begin
    Members := TJSONArray.Create;
    try
      for var Member in Source.PendingArchiveMembers do Members.Add(Member);
      Pending := Members.ToJSON;
    finally Members.Free; end;
  end;
  FDB.Start('', 'IMMEDIATE');
  try
    FDB.ExecSQL('INSERT OR REPLACE INTO WatchedFiles(WatchID,PathKey,Path,Identity,Revision,MetadataRevision,PendingArchiveMembers) '+
      'VALUES(?,?,?,?,?,?,?)',[ID,PathKey(Source.Path),Source.Path,Source.Identity,Source.Revision,Source.MetadataRevision,Pending]);
    if PreviousPath<>'' then
      FDB.ExecSQL('DELETE FROM WatchedFiles WHERE WatchID=? AND PathKey=?', [ID,PathKey(PreviousPath)]);
    FDB.ExecSQL('DELETE FROM RetryFiles WHERE WatchID=? AND PathKey=?', [ID,PathKey(Source.Path)]);
    FDB.Commit;
  except
    if FDB.InTransaction then FDB.Rollback;
    raise;
  end;
end;

function RegisteredArchiveMembers(DB: TSQLiteDatabase; const Collection: TCollectionInfo;
  const Path: string): TArray<string>;
var Query: TSQLiteQuery; Members: TList<string>;
begin
  Members := TList<string>.Create;
  try
    Query := DB.NewQuery('SELECT FileName,Ext FROM Books WHERE Folder=? OR Folder=?',
      [Path,ExtractRelativePath(IncludeTrailingPathDelimiter(Collection.GetRootPath),Path)]);
    try
      Query.Open;
      while not Query.Eof do
      begin
        Members.Add(Query.FieldAsString(0)+Query.FieldAsString(1).ToLowerInvariant);
        Query.Next;
      end;
    finally Query.Free; end;
    Result := Members.ToArray;
  finally Members.Free; end;
end;

constructor TLiveFolderCheck.Create(const Root: string);
begin
  inherited Create(False);
  FRoot := Root;
end;

destructor TLiveFolderCheck.Destroy;
begin
  ShutdownThread;
  inherited;
end;

procedure TLiveFolderCheck.Execute;
var MetadataName: string;
begin
  try
    if FileExists(DeletionNativePath(TPath.Combine(FRoot,CalibreDatabaseName))) then MetadataName := CalibreMetadataName;
    Snapshot := ScanLiveFolder(FRoot,
      function(Path: string): Boolean
      begin
        // calibre stores this cover beside the book, with its own metadata.opf.
        if (MetadataName<>'') and SameText(ExtractFileName(Path), CalibreCoverName) and
          ((CalibreBookID(Path)>0) or FileExists(DeletionNativePath(TPath.Combine(ExtractFilePath(Path), MetadataName)))) then
          Exit(False);
        Result := IsLocalImportFormat(ExtractFileExt(Path).ToLowerInvariant);
      end,
      function: Boolean begin Result := Terminated; end, MetadataName,
      function(Path: string): Boolean
      var Name: string;
      begin
        Path := ExcludeTrailingPathDelimiter(Path);
        Name := ExtractFileName(Path);
        if SameText(Name,CalibreTrashName) or SameText(Name,CalibreNotesName) then Exit(False);
        Result := (MetadataName='') or not SameText(Name,CalibreDataName) or
          not IsCalibreBookFolder(FRoot,ExtractFileDir(Path));
      end);
    if Snapshot.Complete and (MetadataName<>'') then
      for var I:=0 to High(Snapshot.Files) do
        if (Snapshot.Files[I].MetadataRevision='') and (CalibreBookID(Snapshot.Files[I].Path)>0) then
          Snapshot.Files[I].MetadataRevision := CalibreDatabaseRevision;
  except
    on E: Exception do
      if not Terminated then ErrorMessage := E.Message;
  end;
end;

function FindBookAtPath(DB: TSQLiteDatabase; const Collection: TCollectionInfo;
  const Path: string; LinkedOnly: Boolean; out Book: TBookRecord): Boolean;
const BookFields = 'SELECT BookID,LibID,Folder,FileName,Ext,InsideNo,BookSize FROM Books ';
var Query: TSQLiteQuery; Folder, Name, Ext, RelativeDir, RelativePath, Base: string;
begin
  Book.Clear;
  Folder := ExtractFilePath(Path);
  Name := ChangeFileExt(ExtractFileName(Path),'');
  Ext := ExtractFileExt(Path);
  Base := IncludeTrailingPathDelimiter(Collection.GetRootPath);
  RelativeDir := ExtractRelativePath(Base,Folder);
  RelativePath := ExtractRelativePath(Base,Path);
  Query := DB.NewQuery(BookFields+'WHERE ((Folder=? OR Folder=?) AND FileName=? AND Ext=?) '+
    'OR Folder=? OR Folder=? ORDER BY BookID',
    [Folder,RelativeDir,Name,Ext,Path,RelativePath]);
  try
    Query.Open;
    while not Query.Eof do
    begin
      Book.BookKey := CreateBookKey(Query.FieldAsInt(0), Collection.ID);
      Book.LibID := Query.FieldAsString(1);
      Book.Folder := Query.FieldAsString(2);
      Book.FileName := Query.FieldAsString(3);
      Book.FileExt := Query.FieldAsString(4);
      Book.InsideNo := Query.FieldAsInt(5);
      Book.Size := Query.FieldAsInt(6);
      Book.CollectionRoot := Collection.GetRootPath;
      if (not LinkedOnly or Book.IsLinkedSource) and SameText(Book.GetBookFileName,Path) then Exit(True);
      Query.Next;
    end;
    Result := False;
  finally
    Query.Free;
  end;
end;

constructor TLiveFolderApply.Create(const StorePath: string; const Watch: TLiveFolderWatch;
  const Previous, Current: TLiveFolderSnapshot);
begin
  inherited Create(Watch.CollectionID, nil, True);
  FStorePath := StorePath;
  FWatch := Watch;
  FPrevious := Previous;
  FCurrent := Current;
end;

destructor TLiveFolderApply.Destroy;
begin
  Cancel;
  ShutdownThread;
  inherited;
end;

function TLiveFolderApply.RefreshCalibreCard(const Source, OpfFile: string; Key: TBookKey): Boolean;
var Before, Updated: TBookRecord; Cycles: TBookSeries; CyclesChanged: Boolean;
  Metadata: TFB2CatalogMetadata;
begin
  Result := ReadCompanionMetadata(Source,OpfFile,FWatch.Root,Metadata);
  if not Result then Exit;
  FCollection.GetBookRecord(Key,Before,True);
  Updated := Before;
  ApplyCompanionMetadata(Metadata,Updated);
  CyclesChanged := (Before.Series<>Updated.Series) or (Before.SeqNumber<>Updated.SeqNumber);
  if CyclesChanged then
  begin
    TSeriesHelper.Add(Cycles,0,Updated.Series,Updated.SeqNumber,True);
    for var Cycle in FCollection.GetBookSeries(Key) do
      if not Cycle.IsPrimary and not SameText(Cycle.SeriesTitle,Updated.Series) then
        TSeriesHelper.Add(Cycles,Cycle.SeriesID,Cycle.SeriesTitle,Cycle.SeqNumber,False);
  end;
  Updated.PublisherSeriesKnown := False;
  FCollection.SaveCatalogMetadata(Before,Updated,Cycles,CyclesChanged);
  CollectionCommitted(FWatch.CollectionID);
end;

procedure TLiveFolderApply.WorkFunction;
var
  Catalog: TSQLiteDatabase;
  Store: TLiveFolderStore;
  Info: TCollectionInfo;
  Original, Existing: TBookRecord;
  SourceHandle: THandle;
  Attempts: Integer;
  OpfFile, CalibreRoot: string;
  Source: TLiveFolderFile;
  SkippedMembers: TArray<string>;
begin
  Info := FSystemData.GetCollectionInfo(FWatch.CollectionID);
  if not LiveFolderMatches(FWatch,Info) or not isLocalCollection(Info.CollectionType) or
    IsPackedCollectionCatalog(Info.DBFileName) then Exit;
  if LiveFolderRootIdentity(FWatch.Root)<>FCurrent.RootIdentity then Exit;
  Store := TLiveFolderStore.Create(FStorePath);
  Catalog := nil;
  try
    Store.PinRoot(FWatch.ID,FCurrent.RootIdentity);
    Catalog := TSQLiteDatabase.CreateReadOnly(Info.DBFileName);
    Attempts := 0;
    for var Change in PlanLiveFolderChanges(FPrevious,FCurrent,Store.Tracked(FWatch.ID)) do
    begin
      if Canceled then Exit;
      if not Store.CanRetry(FWatch.ID,Change.Source) then
      begin
        FRetryDelay := 120000;
        Continue;
      end;
      SourceHandle := HoldLiveFolderFile(Change.Source);
      if SourceHandle=INVALID_HANDLE_VALUE then
      begin
        if FRetryDelay=0 then FRetryDelay := 12000;
        Continue;
      end;
      Inc(Attempts);
      try
        try
          Source := Change.Source;
          OpfFile := '';
          CalibreRoot := '';
          if Change.Source.MetadataRevision<>'' then
          begin
            CalibreRoot := FWatch.Root;
            if Change.Source.MetadataRevision<>CalibreDatabaseRevision then
              OpfFile := TPath.Combine(ExtractFilePath(Change.Source.Path),CalibreMetadataName);
          end;
          if not Change.AlreadyTracked and
            not FindBookAtPath(Catalog,Info,Change.Source.Path,False,Existing) then
          begin
            if Change.PreviousPath='' then
            begin
              if ImportSource(Source.Path,OpfFile,CalibreRoot,nil,nil,Source.PendingArchiveMembers)>0 then Inc(FChangedFiles);
            end
            else if FindBookAtPath(Catalog,Info,Change.PreviousPath,True,Original) then
            begin
              FSystemData.RelinkLocalBookSource(Original,Change.Source.Path);
              CollectionCommitted(FWatch.CollectionID);
              if (CalibreRoot<>'') and not IsArchiveExt(Change.Source.Path) then
                RefreshCalibreCard(Change.Source.Path,OpfFile,Original.BookKey);
              Inc(FChangedFiles);
            end
            else
              Continue; // A manually removed entry is not automatically restored by a rename.
          end
          else if Change.MetadataChanged and not IsArchiveExt(Change.Source.Path) and
            FindBookAtPath(Catalog,Info,Change.Source.Path,True,Existing) then
          begin
            if RefreshCalibreCard(Change.Source.Path,OpfFile,Existing.BookKey) then Inc(FChangedFiles);
          end;
          if Change.ArchiveChanged and (Length(Source.PendingArchiveMembers)>0) then
          begin
            if ImportSource(Source.Path,OpfFile,CalibreRoot,Source.PendingArchiveMembers,
              RegisteredArchiveMembers(Catalog,Info,Source.Path),SkippedMembers)>0 then Inc(FChangedFiles);
            Source.PendingArchiveMembers := SkippedMembers;
          end;
          Inc(FSkippedArchiveBooks,Length(Source.PendingArchiveMembers));
          Store.SaveFile(FWatch.ID,Source,Change.PreviousPath);
        except
          on E: Exception do
          begin
            if Canceled then Exit;
            Store.RetryLater(FWatch.ID,Change.Source);
            FRetryDelay := 120000;
            FErrorMessage := ExtractFileName(Change.Source.Path) + ' — ' + E.Message;
            FreeAndNil(FImportCache);
            FImportCache := TImportCache.Create;
          end;
        end;
      finally
        CloseHandle(SourceHandle);
      end;
      if Attempts=64 then
      begin
        FRetryDelay := 2000;
        Exit;
      end;
    end;
  finally
    Catalog.Free;
    Store.Free;
  end;
end;

constructor TLiveFolderMonitor.Create(const FileName: string);
begin
  inherited Create;
  FPath := FileName;
  FStore := TLiveFolderStore.Create(FileName);
  FStates := TObjectList<TFolderState>.Create;
  Reload;
end;

destructor TLiveFolderMonitor.Destroy;
begin
  Cancel;
  FApply.Free;
  FCheck.Free;
  FStates.Free;
  FStore.Free;
  inherited;
end;

procedure TLiveFolderMonitor.Cancel;
begin
  if Assigned(FApply) then FApply.Cancel;
  if Assigned(FCheck) then FCheck.Terminate;
end;

function TLiveFolderMonitor.GetMutating: Boolean;
begin
  Result := Assigned(FApply);
end;

function TLiveFolderMonitor.StateFor(ID: Integer): TFolderState;
begin
  for var State in FStates do
    if State.Watch.ID=ID then Exit(State);
  Result := nil;
end;

procedure TLiveFolderMonitor.Reload;
var Watches: TArray<TLiveFolderWatch>; State: TFolderState;
begin
  Watches := FStore.Watches;
  for var I := FStates.Count-1 downto 0 do
  begin
    var Found := False;
    for var Watch in Watches do
      if FStates[I].Watch.ID=Watch.ID then
      begin
        Found := True;
        Break;
      end;
    if not Found then FStates.Delete(I);
  end;
  for var Watch in Watches do
  begin
    State := StateFor(Watch.ID);
    if not Assigned(State) then
    begin
      State := TFolderState.Create;
      State.Status := 'Ожидает проверки';
      FStates.Add(State);
    end;
    State.Watch := Watch;
  end;
end;

function TLiveFolderMonitor.Status(ID: Integer): string;
var State: TFolderState;
begin
  State := StateFor(ID);
  if Assigned(State) then Result := State.Status else Result := '';
end;

function SameSnapshot(const A,B: TLiveFolderSnapshot): Boolean;
begin
  if not A.Complete or not B.Complete or (A.RootIdentity<>B.RootIdentity) or
    (Length(A.Files)<>Length(B.Files)) then Exit(False);
  for var I := 0 to High(A.Files) do
    if (A.Files[I].Path<>B.Files[I].Path) or (A.Files[I].Revision<>B.Files[I].Revision) or
      (A.Files[I].MetadataRevision<>B.Files[I].MetadataRevision) or
      (A.Files[I].Identity<>B.Files[I].Identity) or (A.Files[I].Ready<>B.Files[I].Ready) then Exit(False);
  Result := True;
end;

procedure TLiveFolderMonitor.Tick(const CanChange: TFunc<TLiveFolderWatch,Boolean>;
  out ChangedCollection, ChangedFiles: Integer);
var State, Next: TFolderState; Snapshot: TLiveFolderSnapshot; NowTick: UInt64;
begin
  ChangedCollection := 0;
  ChangedFiles := 0;
  NowTick := GetTickCount64;
  if Assigned(FApply) then
  begin
    if not FApply.Finished then Exit;
    FApply.WaitFor;
    State := StateFor(FApplyID);
    if Assigned(State) then
    begin
      if FApply.FatalException is Exception then
      begin
        State.Status := Exception(FApply.FatalException).Message;
        State.RetryAt := NowTick+120000;
      end
      else if FApply.ErrorMessage<>'' then
        State.Status := 'Повторим импорт: ' + FApply.ErrorMessage
      else if (FApply.ChangedFiles>0) or (FApply.SkippedArchiveBooks>0) then
        State.Status := Format('Добавлено или обновлено файлов: %d',[FApply.ChangedFiles]);
      if FApply.SkippedArchiveBooks>0 then
        State.Status := State.Status + Format(' · Пропущено книг в архивах: %d',[FApply.SkippedArchiveBooks]);
      if FApply.RetryDelay>0 then
      begin
        State.RetryAt := NowTick+FApply.RetryDelay;
        if State.DueAt>State.RetryAt then State.DueAt := State.RetryAt;
      end;
      if FApply.CommittedChanges then
      begin
        ChangedCollection := State.Watch.CollectionID;
        ChangedFiles := FApply.ChangedFiles;
      end;
    end;
    FreeAndNil(FApply);
    Exit;
  end;
  if Assigned(FCheck) then
  begin
    if not FCheck.Finished then Exit;
    State := StateFor(FCheckID);
    if Assigned(State) then
    begin
      Snapshot := FCheck.Snapshot;
      State.DueAt := NowTick+12000;
      if FCheck.ErrorMessage<>'' then State.Status := FCheck.ErrorMessage
      else if not Snapshot.Complete then State.Status := 'Папка недоступна. Ждём подключения.'
      else if (State.Watch.RootIdentity<>'') and (Snapshot.RootIdentity<>State.Watch.RootIdentity) then
      begin
        State.Status := 'По этому пути сейчас другая папка или диск. Ждём исходную папку.';
        Snapshot.Complete := False;
      end
      else
      begin
        State.Changed := State.Changed or not SameSnapshot(State.Previous,Snapshot) or
          ((State.RetryAt<>0) and (State.RetryAt<=NowTick));
        if not State.Previous.Complete then
        begin
          State.DueAt := NowTick+2000;
          State.Status := 'Папка подключена';
        end
        else if State.Changed and Assigned(CanChange) and CanChange(State.Watch) then
        begin
          // Directory enumeration continues independently of catalogue writes.
          FApply := TLiveFolderApply.Create(FPath,State.Watch,State.Previous,Snapshot);
          FApplyID := State.Watch.ID;
          FApply.Start;
          // A changing file still needs one more agreeing scan.
          State.Changed := not SameSnapshot(State.Previous,Snapshot);
          if State.Changed then State.DueAt := NowTick+2000;
          State.RetryAt := 0;
        end;
      end;
      State.Previous := Snapshot;
    end;
    FreeAndNil(FCheck);
    Exit;
  end;
  Next := nil;
  for State in FStates do
    if (State.DueAt<=NowTick) and (not Assigned(Next) or (State.DueAt<Next.DueAt)) then Next := State;
  if Assigned(Next) then
  begin
    FCheckID := Next.Watch.ID;
    FCheck := TLiveFolderCheck.Create(Next.Watch.Root);
  end;
end;

end.
