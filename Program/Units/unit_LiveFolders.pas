{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_LiveFolders;

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections, SQLiteWrap, unit_Globals,
  unit_LiveFolderScan, unit_ImportFB2Thread;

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
    FChangedFiles: Integer;
    FErrorMessage: string;
    FRetryDelay: UInt64;
  protected
    procedure WorkFunction; override;
  public
    constructor Create(const StorePath: string; const Watch: TLiveFolderWatch;
      const Previous, Current: TLiveFolderSnapshot);
    destructor Destroy; override;
    property ChangedFiles: Integer read FChangedFiles;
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
  Winapi.Windows, System.IOUtils, unit_CollectionPacking, unit_Consts;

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
    'Revision TEXT NOT NULL, PRIMARY KEY(WatchID,PathKey))');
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
begin
  Items := TList<TLiveFolderFile>.Create;
  try
    Query := FDB.NewQuery('SELECT Path,Identity,Revision FROM WatchedFiles WHERE WatchID=?', [ID]);
    try
      Query.Open;
      while not Query.Eof do
      begin
        Item.Path := Query.FieldAsString(0);
        Item.Identity := Query.FieldAsString(1);
        Item.Revision := Query.FieldAsString(2);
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
    [ID, PathKey(Item.Path), Item.Identity, Item.Revision])=0;
end;

procedure TLiveFolderStore.RetryLater(ID: Integer; const Item: TLiveFolderFile);
begin
  FDB.ExecSQL('INSERT OR REPLACE INTO RetryFiles VALUES(?,?,?,?,unixepoch()+120)',
    [ID, PathKey(Item.Path), Item.Identity, Item.Revision]);
end;

procedure TLiveFolderStore.SaveFile(ID: Integer; const Source: TLiveFolderFile; const PreviousPath: string);
begin
  FDB.Start('', 'IMMEDIATE');
  try
    FDB.ExecSQL('INSERT OR REPLACE INTO WatchedFiles VALUES(?,?,?,?,?)',
      [ID, PathKey(Source.Path), Source.Path, Source.Identity, Source.Revision]);
    if PreviousPath<>'' then
      FDB.ExecSQL('DELETE FROM WatchedFiles WHERE WatchID=? AND PathKey=?', [ID,PathKey(PreviousPath)]);
    FDB.ExecSQL('DELETE FROM RetryFiles WHERE WatchID=? AND PathKey=?', [ID,PathKey(Source.Path)]);
    FDB.Commit;
  except
    if FDB.InTransaction then FDB.Rollback;
    raise;
  end;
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
begin
  try
    Snapshot := ScanLiveFolder(FRoot,
      function(Path: string): Boolean
      begin
        Result := IsLocalImportFormat(ExtractFileExt(Path).ToLowerInvariant);
      end,
      function: Boolean begin Result := Terminated; end);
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

procedure TLiveFolderApply.WorkFunction;
var
  Catalog: TSQLiteDatabase;
  Store: TLiveFolderStore;
  Info: TCollectionInfo;
  Original, Existing: TBookRecord;
  SourceHandle: THandle;
  Attempts: Integer;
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
          if not Change.AlreadyTracked and
            not FindBookAtPath(Catalog,Info,Change.Source.Path,False,Existing) then
          begin
            if Change.PreviousPath='' then
            begin
              if ImportSource(Change.Source.Path)>0 then Inc(FChangedFiles);
            end
            else if FindBookAtPath(Catalog,Info,Change.PreviousPath,True,Original) then
            begin
              FSystemData.RelinkLocalBookSource(Original,Change.Source.Path);
              CollectionCommitted(FWatch.CollectionID);
              Inc(FChangedFiles);
            end
            else
              Continue; // A manually removed entry is not automatically restored by a rename.
          end;
          Store.SaveFile(FWatch.ID,Change.Source,Change.PreviousPath);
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
      else if FApply.ChangedFiles>0 then
        State.Status := Format('Добавлено или обновлено файлов: %d',[FApply.ChangedFiles]);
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
