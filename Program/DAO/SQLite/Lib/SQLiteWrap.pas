(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Nick Rymanov    nrymanov@gmail.com
  *                     eg
  * Created             04.09.2010
  * Description         Simple SQLite wrapper.
  *                     Based on work by
  *                     Lukбљ Gebauer at http://www.ararat.cz/doku.php/en:sqlitewrap and
  *                     Tim Anderson (tim@itwriting.com)
  *
  * $Id: SQLiteWrap.pas 1126 2013-03-29 03:42:19Z koreec $
  *
  * History
  *
  ****************************************************************************** *)

unit SQLiteWrap;

interface

uses
  Winapi.Windows,
  SQLite3,
  SQLiteTempVFS,
  Classes,
  System.Generics.Collections,
  SysUtils;

type
  TSQLiteBackupProgress = reference to procedure(CopiedPages, TotalPages: Integer);
  TSQLiteCancelCallback = function: Boolean of object;
  {: @abstract(Exception Class for SQLite based errors)}
  ESQLiteException = class(Exception);

  TSQLiteQuery = class;
  TSQLiteTextCache = record
    Bytes: UTF8String;
    Value: string;
  end;

  {: @abstract(Class for handling SQLite database)}
  TSQLiteDatabase = class(TObject)
  private
    FDB: TSQLite3DB;
    FTemporaryVFS:TSQLiteTemporaryVFS;
    FProfileName: string;
    FBusyTimeout: Integer;
    FBusyStarted: UInt64;
    FQueryBatchDepth: Integer;
    FStatementGeneration: Integer;
    FIdleStatements: TDictionary<string, TSQLiteStmt>;
    procedure ClearIdleStatements;
    function GetTemporaryFileCount:Integer;
    function GetTemporaryDirectory:string;
    function TakeStatement(const SQL: string; out Generation: Integer): TSQLiteStmt;
    procedure ReturnStatement(const SQL: string; Statement: TSQLiteStmt; Generation: Integer);

  protected
    procedure SetParams(query: TSQLiteQuery; const Params: array of const);
    procedure RegisterSystemCollateAndFunc;
    procedure RaiseError(const s, SQL: string);

  public
    {: Class constructor. Pass filename of database. If databas not exists, then new one is created.
    If you pass empty string as filename, then temporary database is created.
    If you pass ':memory:' as filename, then temporary database in memory is created.

    Warning:
      Pass FileName as AnsiString (if you are not using Unicode Delphi version)
      or as UnicodeString (on Delphi 2009 and higher)!
    }
    constructor Create(const FileName: string; EnableWAL: Boolean = True; EnableURI:Boolean=False; const TempDirectory:string='');
    // OPDS opens its own connection without creating or changing a database.
    constructor CreateReadOnly(const FileName: string; const TempDirectory:string='');

    {: Class descructor. Call Free instead.}
    destructor Destroy; override;

    { Run SQL command with result. }
    function NewQuery(const SQL: string): TSQLiteQuery; overload; inline;
    function NewQuery(const SQL: string; const Params: array of const): TSQLiteQuery; overload;

    { Run SQL command without result. }
    procedure ExecSQL(const SQL : string); overload; inline;
    procedure ExecSQL(const SQL : string; const Params: array of const); overload;

    procedure BackupTo(const FileName: string; const Progress: TSQLiteBackupProgress = nil);
    // Caller exclusively reserved and owns this empty destination. This permits
    // recording its file identity before the first backup page is written.
    procedure BackupToEmpty(Target:TSQLiteDatabase; const Progress:TSQLiteBackupProgress=nil);
    procedure RestoreFrom(const FileName: string; const Progress: TSQLiteBackupProgress = nil);
    // Reuse a bounded set of statements only while an import/iterator is active.
    // Live queries keep exclusive ownership; released parameters are cleared.
    procedure BeginQueryBatch;
    procedure EndQueryBatch;

    procedure CompactDatabase; inline;
    procedure ReindexDatabase; inline;

    { Run SQL command and number from first field in first row is returned. }
    function QuerySingleInt(const SQL: string): Int64; overload; inline;
    function QuerySingleInt(const SQL: string; const Params: array of const): Int64; overload;

    function QuerySingleString(const SQL: string): string; overload; inline;
    function QuerySingleString(const SQL: string; const Params: array of const): string; overload;

    { Return @True if database is in transaction state.}
    function InTransaction: Boolean; inline;
    procedure Start(const name: string = ''; const param: string = '');
    procedure Commit(const name: string = '');
    procedure Rollback(const name: string = '');

    { Get ROWID of last inserted row.}
    function LastInsertRowID: Int64; inline;

    { Return number of modified rows by last query.}
    function LastChangedRows: Int64; inline;

    { Set wait timeout. if database is locked, then it wait this timeout.
       If database is not released within this timeout, then error is returned.}
    procedure SetTimeout(Value: Integer);

    { Return SQLite engine version.}
    function Version: string; inline;

    { Add custom sorting procedure as new Collate.}
    procedure AddCustomCollate(
      const CollateName: string;
      xCompare: TCollateXCompare;
      PrefferedEncoding: Integer = SQLITE_UTF16_ALIGNED
    );

    procedure AddFunction(
      const FunctionName: string;
      const nArg: Integer;
      xFunc: TxFunc;
      PrefferedEncoding: Integer = SQLITE_ANY;
      pUserDate: Pointer = nil
    );

    { SQLite database handler.}
    property DB: TSQLite3DB read FDB;
    property TemporaryFilesCreated:Integer read GetTemporaryFileCount;
    property TemporaryDirectory:string read GetTemporaryDirectory;
  end;

  {: @abstract(Class for handling SQLite query result)}
  TSQLiteQuery = class(TObject)
  private
    FDatabase: TSQLiteDatabase;
    FStmt: TSQLiteStmt;
    FStatementGeneration: Integer;
    FColCount: Longint;
    FCols: TStringList;
    FRow: Cardinal;
    FEof: Boolean;
    FSQL: string;

    function GetParamIndex(const ParamName: string): Integer; inline;
    function GetColumns(const I: Integer): string; inline;
    function GetFields(const I: Integer): string; inline;
    function GetFieldIndex(const FieldName: string): Integer;
    function GetFieldByName(const FieldName: string): string;

    procedure LoadBlob(I: Integer; Stream: TStream);
    function ProfiledStep: Integer; inline;

  public
    {: Class constructor. Called internally by @link(TSqliteDatabase)}
    constructor Create(const DB: TSQLiteDatabase; const SQL: string);

    {: Class descructor. Call Free instead.}
    destructor Destroy; override;

    //
    // Установка параметров
    //
    procedure ParamsClear; inline;

    procedure SetParam(const ParamIndex: Integer; const Value: Int64); overload; inline;
    procedure SetParam(const ParamIndex: Integer; const Value: Double); overload; inline;
    procedure SetParam(const ParamIndex: Integer; const Value: string); overload; inline;
    procedure SetParam(const ParamIndex: Integer; const Value: Boolean); overload; inline;
    procedure SetParam(const ParamIndex: Integer; const Value: TDateTime); overload;

    procedure SetBlobParam(const ParamIndex: Integer; const Value: TStream); overload;
    procedure SetBlobParam(const ParamIndex: Integer; const Value: string); overload;

    procedure SetNullParam(const ParamIndex: Integer); overload; inline;

    procedure SetParam(const ParamName: string; const Value: Int64); overload; inline;
    procedure SetParam(const ParamName: string; const Value: Double); overload; inline;
    procedure SetParam(const ParamName: string; const Value: string); overload; inline;
    procedure SetParam(const ParamName: string; const Value: Boolean); overload; inline;
    procedure SetParam(const ParamName: string; const Value: TDateTime); overload; inline;

    procedure SetBlobParam(const ParamName: string; const Value: TStream); overload; inline;
    procedure SetBlobParam(const ParamName: string; const Value: string); overload; inline;

    procedure SetNullParam(const ParamName: string); overload; inline;

    //
    // Fields access
    //
    function FieldIsNull(I: Integer): Boolean; inline;
    function FieldAsString(I: Integer): string;
    function FieldAsSharedString(I: Integer; var Cache: TSQLiteTextCache): string;
    function FieldAsInt(I: Integer): Int64; inline;
    function FieldAsBoolean(I: Integer): Boolean;
    class function ParseDateTime(const StringVal: string): TDateTime; static;
    function FieldAsDateTime(I: Integer): TDateTime;
    function FieldAsDouble(I: Integer): Double; inline;
    function FieldAsBlob(I: Integer): TStream;
    function FieldAsBlobPtr(I: Integer; out iNumBytes: Integer): Pointer; inline; deprecated;
    function FieldAsBlobString(I: Integer): string;

    //
    // Навигация и выплнение запросов
    //
    procedure ExecSQL; inline;
    procedure Open; inline;
    function Next: Boolean;
    procedure Reset; inline;

    //
    // Свойства, для упрощения текста. В большинстве своем бесполезные.
    //
    {: Return value of some field in current row.}
    property Fields[const I: Integer]: string read GetFields;

    {: Return value of named field in current row.}
    property FieldByName[const FieldName: string]: string read GetFieldByName;

    {: Return index of some named field.}
    property FieldIndex[const FieldName: string]: Integer read GetFieldIndex;

    {: Return field type of some field.}
    property Columns[const I: Integer]: string read GetColumns;

    {: Indicate last row in result set.}
    property Eof: Boolean read FEof;

    {: Return number of fields in row.}
    property ColCount: longint read FColCount;

    {: Number of current row.}
    property Row: Cardinal read FRow;
  end;

resourcestring
  c_unknown = 'Unknown error';
  c_failopen = 'Failed to open database "%s" : %s';
  c_error = '.' + sLineBreak + 'Error [%d]: %s.' + sLineBreak + '"%s": %s';
  c_nomessage = 'No message';
  c_errorsql = 'Error executing SQL';
  c_errorprepare = 'Could not prepare SQL statement';
  c_errorexec = 'Error executing SQL statement';
  c_errorempty = 'Field %s not found. Empty dataset';
  c_errorfield = 'Field not found in dataset: %s';
  c_errordata = 'Could not retrieve data';
  c_errorparam = 'SQL must include a ? parameter';
  c_errormemoryblob = 'Error getting memory to save blob';
  c_errorbindingblob = 'Error binding blob to database';
  c_errorbindingparam = 'Error binding param';

threadvar
  // The UI installs this only while preparing a cancellable book list.
  SQLiteCancelCallback: TSQLiteCancelCallback;
{$IFDEF MHL_SQL_PROFILE}
  SQLiteTestSlowRestore: Boolean;
{$ENDIF}

implementation

uses
{$IFDEF USELOGGER}
  unit_Logger,
  unit_Interfaces,
{$ENDIF}
  Math,
  SQLite3UDF, SQLiteProfile;

const
  DATE_FORMAT = 'yyyy-mm-dd';
  TIME_FORMAT = 'hh:nn:ss.zzz';
  DATE_TIME_FORMAT = DATE_FORMAT + ' ' + TIME_FORMAT;

var
  SQLite_FormatSettings: TFormatSettings;

function CancelProgress(UserData: Pointer): Integer; cdecl;
begin
  Result := 0;
  try
    if Assigned(SQLiteCancelCallback) and SQLiteCancelCallback() then Result := 1;
  except
    Result := 1;
  end;
end;

function CancelBusy(UserData: Pointer; Attempts: Integer): Integer; cdecl;
var Database: TSQLiteDatabase; Elapsed: UInt64;
begin
  Result := 0;
  try
    Database := TSQLiteDatabase(UserData);
    if Attempts = 0 then Database.FBusyStarted := GetTickCount64;
    if Assigned(SQLiteCancelCallback) and SQLiteCancelCallback() then Exit;
    Elapsed := GetTickCount64 - Database.FBusyStarted;
    if Elapsed >= UInt64(Database.FBusyTimeout) then Exit;
    Sleep(Min(25, Database.FBusyTimeout - Integer(Elapsed)));
    Result := 1;
  except
    // Exceptions must never cross SQLite's C callback boundary.
    Result := 0;
  end;
end;

{ TSQLiteDatabase }

// False means a deliberately interrupted slow WAL copy, never an SQLite error.
// backup_finish rolls back an unfinished copy before the caller can retry.
function CopyDatabase(Source, Target: TSQLiteDatabase; const Progress: TSQLiteBackupProgress = nil;
  WatchWAL: Boolean = False): Boolean;
var Backup: Pointer; Code, Finished, SlowSteps: Integer; Started, StepStarted: UInt64;
begin
  Result := True;
  SlowSteps := 0;
  StepStarted := 0;
  Backup := SQLite3_Backup_Init(Target.DB, 'main', Source.DB, 'main');
  if not Assigned(Backup) then Target.RaiseError('Не удалось начать копирование каталога.', 'backup_init');
  Started := Winapi.Windows.GetTickCount64;
  try
    repeat
      if WatchWAL then StepStarted := Winapi.Windows.GetTickCount64;
      Code := SQLite3_Backup_Step(Backup, 512);
      // Time only the write itself. Exclude UI callbacks and lock waits.
      if WatchWAL and (Code = SQLITE_OK) then
      begin
        if {$IFDEF MHL_SQL_PROFILE}SQLiteTestSlowRestore or {$ENDIF}
          (Winapi.Windows.GetTickCount64 - StepStarted >= 250) then Inc(SlowSteps)
        else SlowSteps := 0;
      end;
      if Assigned(Progress) and (Code in [SQLITE_OK, SQLITE_DONE]) then
        Progress(SQLite3_Backup_PageCount(Backup) - SQLite3_Backup_Remaining(Backup),
          SQLite3_Backup_PageCount(Backup));
      if (Code = SQLITE_OK) and (SlowSteps >= 3) then
      begin
        Result := False;
        Break;
      end;
      if Code in [SQLITE_BUSY, SQLITE_LOCKED] then
      begin
        SlowSteps := 0;
        if Winapi.Windows.GetTickCount64 - Started > 30000 then Break;
        TThread.Sleep(10);
      end;
    until not (Code in [SQLITE_OK, SQLITE_BUSY, SQLITE_LOCKED]);
  finally
    Finished := SQLite3_Backup_Finish(Backup);
  end;
  if (Result and (Code <> SQLITE_DONE)) or (Finished <> SQLITE_OK) then
    Target.RaiseError('Не удалось завершить копирование каталога.', 'backup_step');
end;

procedure TSQLiteDatabase.BackupTo(const FileName: string; const Progress: TSQLiteBackupProgress);
var Target: TSQLiteDatabase;
begin
  if FileExists(FileName) then raise ESQLiteException.Create('Файл резервной копии уже существует.');
  Target := TSQLiteDatabase.Create(FileName);
  try
    // Backup may change page size; a destination in WAL mode cannot do that.
    Target.QuerySingleString('PRAGMA journal_mode = DELETE');
    CopyDatabase(Self, Target, Progress);
  finally Target.Free; end;
end;

procedure TSQLiteDatabase.BackupToEmpty(Target:TSQLiteDatabase; const Progress:TSQLiteBackupProgress);
begin
  if (Target=nil) or (Target=Self) or Target.InTransaction then
    raise ESQLiteException.Create('Нужна отдельная пустая база для резервной копии.');
  if (Target.QuerySingleInt('SELECT count(*) FROM sqlite_master')<>0) or
    (Target.QuerySingleInt('PRAGMA page_count')>1) or
    (Target.QuerySingleInt('PRAGMA user_version')<>0) or
    (Target.QuerySingleInt('PRAGMA application_id')<>0) then
    raise ESQLiteException.Create('База назначения уже содержит данные.');
  Target.QuerySingleString('PRAGMA journal_mode=DELETE');
  Target.ExecSQL('PRAGMA synchronous=FULL');
  CopyDatabase(Self,Target,Progress);
end;

procedure TSQLiteDatabase.RestoreFrom(const FileName: string; const Progress: TSQLiteBackupProgress);
var Source: TSQLiteDatabase; WatchWAL: Boolean;
begin
  if InTransaction then raise ESQLiteException.Create('Перед восстановлением завершите транзакцию.');
  Source := TSQLiteDatabase.CreateReadOnly(FileName);
  try
    // On Windows with 3.55.0, reusing an existing WAL after a large
    // checkpoint can take minutes. Have SQLite reopen the log BEFORE
    // copying. Copying in DELETE mode instead would journal the whole
    // old database and write it again. Other versions keep their log.
    var Pages := Source.QuerySingleInt('PRAGMA page_count');
    var PageSize := Source.QuerySingleInt('PRAGMA page_size');
    WatchWAL := (Pages * PageSize >= 32*1024*1024) and
      SameText(QuerySingleString('PRAGMA main.journal_mode'),'wal');
    if WatchWAL and (UTF8String(SQLite3_Version)='3.55.0') then
    begin
      if not SameText(QuerySingleString('PRAGMA main.journal_mode=DELETE'),'delete') then
        raise ESQLiteException.Create('Не удалось подготовить каталог к восстановлению. Закройте другие подключения к нему.');
      if not SameText(QuerySingleString('PRAGMA main.journal_mode=WAL'),'wal') then
        raise ESQLiteException.Create('Не удалось вернуть режим WAL. Откройте каталог заново.');
    end;
    // Keep one bounded fallback on any release for genuinely slow writes.
    // Exceptions (including cancellation) never initiate another attempt.
    if CopyDatabase(Source, Self, Progress, WatchWAL) then Exit;
    if InTransaction or not SameText(QuerySingleString('PRAGMA main.journal_mode=DELETE'),'delete') then
      raise ESQLiteException.Create('Не удалось подготовить каталог к восстановлению. Закройте другие подключения к нему.');
    try
      CopyDatabase(Source, Self, Progress);
    finally
      if not SameText(QuerySingleString('PRAGMA main.journal_mode=WAL'),'wal') then
        raise ESQLiteException.Create('Не удалось вернуть режим WAL. Откройте каталог заново.');
    end;
  finally Source.Free; end;
end;

constructor TSQLiteDatabase.Create(const FileName: string; EnableWAL: Boolean; EnableURI:Boolean; const TempDirectory:string);
var
  s: string;
  Code:Integer;
{$IFDEF MHL_SQL_PROFILE}
  ProfileMmap: Int64;
{$ENDIF}
begin
  inherited Create;
  FDB := nil;
  FProfileName := ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(FileName))) +
    '/' + ExtractFileName(FileName);
  try
    var AppendWAL:=EnableWAL and (FileName<>':memory:') and
      (UTF8String(SQLite3_Version)='3.55.0');
    if (TempDirectory<>'') or AppendWAL then
      FTemporaryVFS:=TSQLiteTemporaryVFS.Create(TempDirectory,AppendWAL);
    if EnableURI or (FTemporaryVFS<>nil) then
    begin
      var Flags:=SQLITE_OPEN_READWRITE or SQLITE_OPEN_CREATE;
      if EnableURI then Flags:=Flags or SQLITE_OPEN_URI or SQLITE_OPEN_PRIVATECACHE;
      var VFS:PUTF8Char:=nil; if FTemporaryVFS<>nil then VFS:=FTemporaryVFS.Name;
      Code:=SQLite3_Open_v2(PUTF8Char(UTF8String(FileName)),FDB,Flags,VFS);
    end
    else Code:=SQLite3_Open(PUTF8Char(UTF8String(FileName)), FDB);
    if Code <> SQLITE_OK then
    begin
      if Assigned(FDB) then
        s := string(UTF8String(SQLite3_ErrMsg(FDB)))
      else
        s := c_unknown;
      raise ESQLiteException.CreateFmt(c_failopen, [FileName, s]);
    end;

    // Imports and background updates can briefly overlap on different cached
    // connections. Wait for the writer instead of failing immediately.
    SetTimeout(10000);
    if EnableWAL then QuerySingleString('PRAGMA journal_mode = WAL');
    ExecSQL('PRAGMA synchronous = NORMAL');
    ExecSQL('PRAGMA temp_store = MEMORY');
{$IFDEF WIN64}
    ExecSQL('PRAGMA cache_size = -65536');
    // A 64-bit process can map the large read window without reserving a
    // second heap copy. Win32 retains its small address-space limit below.
    QuerySingleInt('PRAGMA mmap_size = 2147418112');
{$ELSE}
    // Several open collections otherwise reserve too much of the 2-GiB Win32
    // address space. This keeps the locality win without destabilising imports.
    ExecSQL('PRAGMA cache_size = -32768');
    QuerySingleInt('PRAGMA mmap_size = 67108864');
{$ENDIF}

{$IFDEF MHL_SQL_PROFILE}
    // Controlled diagnostic only; ordinary release binaries ignore this variable.
    if TryStrToInt64(GetEnvironmentVariable('HLRU_SQL_MMAP_BYTES'),ProfileMmap) and
      (ProfileMmap>=0) and (ProfileMmap<=2147418112) then
    begin
      ProfileMmap:=QuerySingleInt('PRAGMA mmap_size = '+IntToStr(ProfileMmap));
      Writeln('PROFILE mmap_bytes=',ProfileMmap);
    end;
{$ENDIF}

    RegisterSystemCollateAndFunc;
    SQLite3_ProgressHandler(FDB, 50000, CancelProgress, nil);
  except
    if Assigned(FDB) then
    begin
      SQLite3_Close(FDB);
      FDB := nil;
    end;
    raise;
  end;
end;

constructor TSQLiteDatabase.CreateReadOnly(const FileName: string; const TempDirectory:string);
var
  s: string;
begin
  inherited Create;
  FDB := nil;
  FProfileName := ExtractFileName(ExcludeTrailingPathDelimiter(ExtractFilePath(FileName))) +
    '/' + ExtractFileName(FileName);
  try
    if TempDirectory<>'' then FTemporaryVFS:=TSQLiteTemporaryVFS.Create(TempDirectory);
    var VFS:PUTF8Char:=nil; if FTemporaryVFS<>nil then VFS:=FTemporaryVFS.Name;
    if SQLite3_Open_v2(PUTF8Char(UTF8String(FileName)), FDB,
      SQLITE_OPEN_READONLY or SQLITE_OPEN_PRIVATECACHE, VFS) <> SQLITE_OK then
    begin
      if Assigned(FDB) then
        s := string(UTF8String(SQLite3_ErrMsg(FDB)))
      else
        s := c_unknown;
      raise ESQLiteException.CreateFmt(c_failopen, [FileName, s]);
    end;
    SetTimeout(2000);
    ExecSQL('PRAGMA query_only = ON');
    ExecSQL('PRAGMA cache_size = -4096');
    RegisterSystemCollateAndFunc;
    SQLite3_ProgressHandler(FDB, 50000, CancelProgress, nil);
  except
    if Assigned(FDB) then
    begin
      SQLite3_Close(FDB);
      FDB := nil;
    end;
    raise;
  end;
end;

destructor TSQLiteDatabase.Destroy;
begin
  ClearIdleStatements;
  FreeAndNil(FIdleStatements);
  if Assigned(FDB) then
  begin
    // A caller leaving a statement open already violates this class's lifetime
    // contract. A busy native handle must still retain its registered VFS.
    if SQLite3_Close(FDB)<>SQLITE_OK then FTemporaryVFS:=nil;
  end;
  FTemporaryVFS.Free;

  inherited Destroy;
end;

function TSQLiteDatabase.GetTemporaryFileCount:Integer;
begin
  Result:=0; if FTemporaryVFS<>nil then Result:=FTemporaryVFS.FilesCreated;
end;

function TSQLiteDatabase.GetTemporaryDirectory:string;
begin
  Result:=''; if FTemporaryVFS<>nil then Result:=FTemporaryVFS.Directory;
end;

procedure TSQLiteDatabase.ClearIdleStatements;
var Statement: TSQLiteStmt;
begin
  TMonitor.Enter(Self);
  try
    if Assigned(FIdleStatements) then
    begin
      for Statement in FIdleStatements.Values do SQLite3_Finalize(Statement);
      FIdleStatements.Clear;
    end;
  finally TMonitor.Exit(Self); end;
end;

procedure TSQLiteDatabase.BeginQueryBatch;
begin
  TMonitor.Enter(Self);
  try
    if not Assigned(FIdleStatements) then
      FIdleStatements := TDictionary<string, TSQLiteStmt>.Create;
    if FQueryBatchDepth = 0 then Inc(FStatementGeneration);
    Inc(FQueryBatchDepth);
  finally TMonitor.Exit(Self); end;
end;

procedure TSQLiteDatabase.EndQueryBatch;
begin
  TMonitor.Enter(Self);
  try
    if FQueryBatchDepth = 0 then Exit;
    Dec(FQueryBatchDepth);
    if FQueryBatchDepth = 0 then ClearIdleStatements;
  finally TMonitor.Exit(Self); end;
end;

function BatchStatement(const SQL: string): Boolean;
var Verb: string;
begin
  Verb := UpperCase(Copy(TrimLeft(SQL), 1, 7));
  Result := (Length(SQL) < 8192) and
    ((Copy(Verb, 1, 6) = 'SELECT') or (Copy(Verb, 1, 6) = 'INSERT') or
     (Copy(Verb, 1, 6) = 'UPDATE') or (Copy(Verb, 1, 6) = 'DELETE') or
     (Verb = 'REPLACE'));
end;

function TSQLiteDatabase.TakeStatement(const SQL: string; out Generation: Integer): TSQLiteStmt;
begin
  Result := nil;
  TMonitor.Enter(Self);
  try
    Generation := FStatementGeneration;
    if FQueryBatchDepth = 0 then Exit;
    if not BatchStatement(SQL) then
    begin
      // Schema operations must not leave cached SELECT * column metadata behind.
      ClearIdleStatements;
      Inc(FStatementGeneration);
      Generation := FStatementGeneration;
      Exit;
    end;
    if FIdleStatements.TryGetValue(SQL, Result) then FIdleStatements.Remove(SQL);
  finally TMonitor.Exit(Self); end;
end;

procedure TSQLiteDatabase.ReturnStatement(const SQL: string; Statement: TSQLiteStmt; Generation: Integer);
begin
  TMonitor.Enter(Self);
  try
    if (FQueryBatchDepth > 0) and (Generation = FStatementGeneration) and BatchStatement(SQL) and
      (FIdleStatements.Count < 128) and not FIdleStatements.ContainsKey(SQL) and
      (SQLite3_Reset(Statement) = SQLITE_OK) and
      (SQLite3_Clear_Bindings(Statement) = SQLITE_OK) then
      FIdleStatements.Add(SQL, Statement)
    else SQLite3_Finalize(Statement);
  finally TMonitor.Exit(Self); end;
end;

procedure TSQLiteDatabase.RaiseError(const s, SQL: string);
var
  Msg: PAnsiChar;
  ret: Integer;
begin
  Msg := nil;
  ret := SQLite3_ErrCode(FDB);
  if ret <> SQLITE_OK then
    Msg := SQLite3_ErrMsg(FDB);

  if Assigned(Msg) then
    raise ESQLiteException.CreateFmt(s + c_error, [ret, SQLiteErrorStr(ret), SQL, Msg])
  else
    raise ESQLiteException.CreateFmt(s, [SQL, c_nomessage]);
end;

procedure TSQLiteDatabase.SetParams(query: TSQLiteQuery; const Params: array of const);
var
  i: Integer;
begin
  Assert(Assigned(query));

  for i := 0 to High(Params) do
  case Params[i].VType of
    vtInteger:       query.SetParam(i, Params[i].VInteger);
    vtBoolean:       query.SetParam(i, Params[i].VBoolean);
    //vtChar:          query.SetParam(i, Params[i].VChar);
    //vtExtended:      query.SetParam(i, Params[i].VExtended^);
    //vtString:        query.SetParam(i, Params[i].VString^);
    //vtPChar:         query.SetParam(i, Params[i].VPChar);
    //vtObject:        query.SetParam(i, Params[i].VObject.ClassName);
    //vtClass:         query.SetParam(i, Params[i].VClass.ClassName);
    //vtWideChar:;
    //vtPWideChar:;
    vtAnsiString:    query.SetParam(i, string(Params[i].VAnsiString));
    //vtCurrency:      query.SetParam(i, Params[i].VCurrency^);
    //vtVariant:       query.SetParam(i, Params[i].VVariant^);
    vtInt64:         query.SetParam(i, Params[i].VInt64^);
    vtUnicodeString: query.SetParam(i, string(Params[i].VUnicodeString));
  else
    raise ESQLiteException.Create('Unsupported param type');
  end;
end;

function TSQLiteDatabase.NewQuery(const SQL: string): TSQLiteQuery;
begin
  Result := TSQLiteQuery.Create(Self, SQL);
end;

function TSQLiteDatabase.NewQuery(const SQL: string; const Params: array of const): TSQLiteQuery;
begin
  Result := TSQLiteQuery.Create(Self, SQL);
  SetParams(Result, Params);
end;

procedure TSQLiteDatabase.ExecSQL(const SQL: string);
begin
  ExecSQL(SQL, []);
end;

procedure TSQLiteDatabase.ExecSQL(const SQL : string; const Params: array of const);
var
  query: TSQLiteQuery;
begin
  query := NewQuery(SQL, Params);
  try
    query.ExecSQL;
  finally
    query.Free;
  end;
end;

procedure TSQLiteDatabase.CompactDatabase;
const
  SQL = 'VACUUM';
begin
  ExecSQL(SQL);
end;

procedure TSQLiteDatabase.ReindexDatabase;
const
  SQL = 'ANALYZE';
begin
  ExecSQL(SQL);
end;

function TSQLiteDatabase.QuerySingleInt(const SQL: string): Int64;
begin
  Result := QuerySingleInt(SQL, []);
end;

function TSQLiteDatabase.QuerySingleInt(const SQL: string; const Params: array of const): Int64;
var
  query: TSQLiteQuery;
begin
  Result := 0;
  query := NewQuery(SQL, Params);
  try
    query.Open;
    if not query.EOF then
      Result := query.FieldAsInt(0);
  finally
    query.Free;
  end;
end;

function TSQLiteDatabase.QuerySingleString(const SQL: string): string;
begin
  Result := QuerySingleString(SQL, []);
end;

function TSQLiteDatabase.QuerySingleString(const SQL: string; const Params: array of const): string;
var
  query: TSQLiteQuery;
begin
  Result := '';
  query := NewQuery(SQL, Params);
  try
    query.Open;
    if not query.EOF then
      Result := query.FieldAsString(0);
  finally
    query.Free;
  end;
end;

function TSQLiteDatabase.InTransaction: Boolean;
begin
  Result := SQLite3_Get_Autocommit(FDB) = 0;
end;

procedure TSQLiteDatabase.Start(const name: string = ''; const param: string = '');
var
  s: string;
begin
  if name = '' then
  begin
    s := 'BEGIN';
    if param <> '' then
      s := s + ' ' + param;
    ExecSQL(s);
  end
  else
    ExecSQL('SAVEPOINT ' + name);
end;

procedure TSQLiteDatabase.Commit(const name: string = '');
begin
  if name = '' then
    ExecSQL('COMMIT')
  else
    ExecSQL('RELEASE ' + name);
end;

procedure TSQLiteDatabase.Rollback(const name: string = '');
begin
  if name = '' then
    ExecSQL('ROLLBACK')
  else
    ExecSQL('ROLLBACK TO ' + name);
end;

function TSQLiteDatabase.LastInsertRowID: int64;
begin
  Result := SQLite3_LastInsertRowID(FDB);
end;

function TSQLiteDatabase.LastChangedRows: int64;
begin
  Result := SQLite3_Changes(FDB);
end;

procedure TSQLiteDatabase.SetTimeout(Value: Integer);
begin
  FBusyTimeout := Max(0, Value);
  // A startup worker must also cancel while another connection holds a lock.
  // The progress handler alone is not called inside SQLite's busy wait.
  if Assigned(SQLiteCancelCallback) then
    SQLite3_BusyHandler(FDB, CancelBusy, Self)
  else
    SQLite3_BusyTimeout(FDB, FBusyTimeout);
end;

function TSQLiteDatabase.Version: string;
begin
  Result := string(UTF8String(SQLite3_Version));
end;

procedure TSQLiteDatabase.AddCustomCollate(const CollateName: string; xCompare: TCollateXCompare; PrefferedEncoding: Integer = SQLITE_UTF16_ALIGNED);
var
  nRc: Integer;
begin
  nRc := SQLite3_Create_Collation(FDB, PUTF8Char(UTF8String(CollateName)), PrefferedEncoding, nil, xCompare);
  if SQLITE_OK <> nRc then
    RaiseError('', 'CollateName');
end;

procedure TSQLiteDatabase.AddFunction(const FunctionName: string; const nArg: Integer; xFunc: TxFunc; PrefferedEncoding: Integer = SQLITE_ANY; pUserDate: Pointer = nil);
var
  nRc: Integer;
begin
  nRc := SQLite3_Create_Function(FDB, PUTF8Char(UTF8String(FunctionName)), nArg, PrefferedEncoding, pUserDate, @xFunc, nil, nil);
  if SQLITE_OK <> nRc then
    RaiseError('', FunctionName);
end;

procedure TSQLiteDatabase.RegisterSystemCollateAndFunc;
begin
  AddCustomCollate('MHL_SYSTEM',        SystemCollate);
  AddCustomCollate('MHL_SYSTEM_NOCASE', SystemCollateNoCase);

  AddFunction('MHL_UPPER', 1, SystemUpperString);
  AddFunction('MHL_LOWER', 1, SystemLowerString);
end;

{ TSQLiteQuery }

constructor TSQLiteQuery.Create(const DB: TSQLiteDatabase; const SQL: string);
var
  NextSQLStatement: PUTF8Char;
  i: Integer;
  ProfileStarted: Int64;
begin
  inherited Create;

  FDatabase := db;
  FEof := False;
  FRow := 0;
  FColCount := 0;
  FSQL := SQL;
  ProfileStarted := SQLiteProfileClock;

  FStmt := FDatabase.TakeStatement(FSQL, FStatementGeneration);
  if not Assigned(FStmt) and
    (SQLITE_OK <> Sqlite3_Prepare_v2(FDatabase.FDB, PUTF8Char(UTF8String(FSQL)), -1, FStmt, NextSQLStatement)) then
    DB.RaiseError(c_errorsql, FSQL);

  if not Assigned(FStmt) then
    DB.RaiseError(c_errorprepare, FSQL);

  //get data types
  FCols := TStringList.Create;
  FColCount := SQLite3_ColumnCount(FStmt);
  for i := 0 to FColCount - 1 do
    FCols.Add(string(UTF8String(SQLite3_ColumnName(FStmt, i))));
  RecordSQLiteProfile(FDatabase.FProfileName,'prepare',FSQL,ProfileStarted);
end;

destructor TSQLiteQuery.Destroy;
begin
  if Assigned(FStmt) then
  begin
    FDatabase.ReturnStatement(FSQL, FStmt, FStatementGeneration);
    FStmt := nil;
  end;

  if Assigned(FCols) then
    FreeAndNil(FCols);

  inherited;
end;

function TSQLiteQuery.GetColumns(const I: Integer): string;
begin
  Assert(Assigned(FCols));
  Result := FCols[I];
end;

procedure TSQLiteQuery.ParamsClear;
begin
  SQLite3_clear_bindings(FStmt);
end;

function TSQLiteQuery.GetParamIndex(const ParamName: string): Integer;
var
  i: Integer;
begin
  Result := -1;
  i := SQLite3_bind_parameter_index(FStmt, PUTF8Char(UTF8String(ParamName)));
  if i > 0 then
    Result := i - 1
  else
    FDatabase.RaiseError(c_errorbindingparam, FSQL);
end;

procedure TSQLiteQuery.SetParam(const ParamIndex: Integer; const Value: Int64);
begin
  if SQLITE_OK <> SQLite3_bind_int64(FStmt, ParamIndex + 1, Value) then
    FDatabase.RaiseError(c_errorbindingparam, FSQL);
end;

procedure TSQLiteQuery.SetParam(const ParamIndex: Integer; const Value: Double);
begin
  if SQLITE_OK <> SQLite3_bind_double(FStmt, ParamIndex + 1, Value) then
    FDatabase.RaiseError(c_errorbindingparam, FSQL);
end;

procedure TSQLiteQuery.SetParam(const ParamIndex: Integer; const Value: string);
var
  valueUTF8: UTF8String;
begin
  valueUTF8 := UTF8String(Value);
  if SQLITE_OK <> SQLite3_bind_text(FStmt, ParamIndex + 1, PUTF8Char(valueUTF8), Length(valueUTF8), SQLITE_TRANSIENT) then
    FDatabase.RaiseError(c_errorbindingparam, FSQL);
end;

procedure TSQLiteQuery.SetParam(const ParamIndex: Integer; const Value: Boolean);
begin
  if Value then
    SetParam(ParamIndex, 1)
  else
    SetParam(ParamIndex, 0);
end;

procedure TSQLiteQuery.SetParam(const ParamIndex: Integer; const Value: TDateTime);
begin
  SetParam(ParamIndex, DateTimeToStr(Value, SQLite_FormatSettings));
end;

procedure TSQLiteQuery.SetBlobParam(const ParamIndex: Integer; const Value: TStream);
var
  iSize: Integer;
  ptrBuff: Pointer;
begin
  Value.Position := 0;
  iSize := Value.Size;

  if iSize <> 0 then
  begin
    ptrBuff := SQlite3_Malloc(iSize);
    if not Assigned(ptrBuff) then
      FDatabase.RaiseError(c_errormemoryblob, '');

    Value.Read(ptrBuff^, iSize);
    if SQLITE_OK <> SQLite3_Bind_Blob(FStmt, ParamIndex + 1, ptrBuff, iSize, SQLite3_Free) then
      FDatabase.RaiseError(c_errorbindingparam, FSQL);
  end
  else
    SetNullParam(ParamIndex);
end;

procedure TSQLiteQuery.SetBlobParam(const ParamIndex: Integer; const Value: string);
var
  strStream: TStringStream;
begin
  if Value = '' then
    SetNullParam(ParamIndex)
  else
  begin
    strStream := TStringStream.Create(Value, TEncoding.UTF8, False);
    try
      SetBlobParam(ParamIndex, strStream);
    finally
      strStream.Free;
    end;
  end;
end;

procedure TSQLiteQuery.SetNullParam(const ParamIndex: Integer);
begin
  if SQLITE_OK <> SQLite3_bind_null(FStmt, ParamIndex + 1) then
    FDatabase.RaiseError(c_errorbindingparam, FSQL);
end;

procedure TSQLiteQuery.SetParam(const ParamName: string; const Value: Int64);
begin
  SetParam(GetParamIndex(ParamName), Value);
end;

procedure TSQLiteQuery.SetParam(const ParamName: string; const Value: Double);
begin
  SetParam(GetParamIndex(ParamName), Value);
end;

procedure TSQLiteQuery.SetParam(const ParamName: string; const Value: string);
begin
  SetParam(GetParamIndex(ParamName), Value);
end;

procedure TSQLiteQuery.SetParam(const ParamName: string; const Value: Boolean);
begin
  SetParam(GetParamIndex(ParamName), Value);
end;

procedure TSQLiteQuery.SetParam(const ParamName: string; const Value: TDateTime);
begin
  SetParam(GetParamIndex(ParamName), Value);
end;

procedure TSQLiteQuery.SetBlobParam(const ParamName: string; const Value: TStream);
begin
  SetBlobParam(GetParamIndex(ParamName), Value);
end;

procedure TSQLiteQuery.SetBlobParam(const ParamName: string; const Value: string);
begin
  SetBlobParam(GetParamIndex(ParamName), Value);
end;

procedure TSQLiteQuery.SetNullParam(const ParamName: string);
begin
  SetNullParam(GetParamIndex(ParamName));
end;

function TSQLiteQuery.GetFields(const I: Integer): string;
begin
  // Decode directly from SQLite's owned UTF-8 buffer; an intermediate
  // UTF8String otherwise allocates and copies every text field in the list.
  Result := UTF8ToString(Sqlite3_ColumnText(FStmt, i));
end;

function TSQLiteQuery.GetFieldIndex(const FieldName: string): Integer;
begin
  if not Assigned(FCols) or (FCols.Count = 0) then
    raise ESQLiteException.Create(Format(c_errorempty, [FieldName]));

  Result := FCols.IndexOf(AnsiUpperCase(FieldName));

  if (Result < 0) then
    raise ESQLiteException.Create(Format(c_errorfield, [FieldName]))
end;

function TSQLiteQuery.GetFieldByName(const FieldName: string): string;
begin
  Result := GetFields(GetFieldIndex(FieldName));
end;

function TSQLiteQuery.FieldIsNull(I: Integer): Boolean;
begin
  // A NULL test must not allocate a decimal string for integer columns.
  Result := SQLite3_ColumnType(FStmt, i) = SQLITE_NULL;
end;

function TSQLiteQuery.FieldAsString(I: Integer): string;
begin
  Result := GetFields(I);
end;

function TSQLiteQuery.FieldAsSharedString(I: Integer; var Cache: TSQLiteTextCache): string;
var Buffer: PAnsiChar; Count: Integer;
begin
  Buffer := SQLite3_ColumnText(FStmt, I);
  // NULL and empty values need no length lookup. Keep the last nonempty
  // value for sparse columns. UTF8ToString also stops at the first NUL.
  if (Buffer = nil) or (Buffer^ = #0) then Exit('');
  Count := SQLite3_ColumnBytes(FStmt, I);
  // A previous-value cache is useful for folders, language, publisher and
  // series repeated over adjacent books. Keep exceptional large values uncached.
  if Count > 65536 then Exit(GetFields(I));
  if (Count <> Length(Cache.Bytes)) or
    not CompareMem(Buffer, PAnsiChar(Cache.Bytes), Count) then
  begin
    SetString(Cache.Bytes, Buffer, Count);
    Cache.Value := UTF8ToString(Buffer);
  end;
  Result := Cache.Value;
end;

function TSQLiteQuery.FieldAsInt(I: Integer): Int64;
begin
  Result := SQLite3_ColumnInt64(FStmt, i);
end;

function TSQLiteQuery.FieldAsBoolean(I: Integer): Boolean;
var
  IntVal: Integer;
begin
  IntVal := FieldAsInt(I);
  Result := (IntVal = 1);
end;

function TSQLiteQuery.FieldAsDateTime(I: Integer): TDateTime;
begin
  Result := ParseDateTime(FieldAsString(I));
end;

class function TSQLiteQuery.ParseDateTime(const StringVal: string): TDateTime;
var
  Position, Year, Month, Day: Integer;
  Digits: Boolean;
begin
  // INPX normally stores an ISO date without time. Decode its fixed digits
  // directly instead of invoking the general locale/time parser for each row.
  // Keep that parser for all other forms and for its original error handling.
  if (Length(StringVal) = 10) and (StringVal[5] = '-') and (StringVal[8] = '-') then
  begin
    Digits := True;
    for Position := 1 to 10 do
      if (Position <> 5) and (Position <> 8) then
        if (StringVal[Position] < '0') or (StringVal[Position] > '9') then
        begin Digits := False; Break; end;
    if Digits then
    begin
      Year := (Ord(StringVal[1])-48)*1000 + (Ord(StringVal[2])-48)*100 +
        (Ord(StringVal[3])-48)*10 + Ord(StringVal[4])-48;
      Month := (Ord(StringVal[6])-48)*10 + Ord(StringVal[7])-48;
      Day := (Ord(StringVal[9])-48)*10 + Ord(StringVal[10])-48;
      if (Year >= 1000) and TryEncodeDate(Year, Month, Day, Result) then Exit;
    end;
  end;
  Result := StrToDateTime(StringVal, SQLite_FormatSettings);
end;

function TSQLiteQuery.FieldAsDouble(I: Integer): Double;
begin
  Result := SQLite3_ColumnDouble(FStmt, i);
end;

procedure TSQLiteQuery.LoadBlob(I: Integer; Stream: TStream);
var
  iNumBytes: Integer;
  ptr: Pointer;
begin
  Assert(Assigned(Stream));
  iNumBytes := SQLite3_ColumnBytes(FStmt, i);
  if iNumBytes > 0 then
  begin
    ptr := Sqlite3_ColumnBlob(FStmt, i);
    Stream.WriteBuffer(ptr^, iNumBytes);
    Stream.Position := 0;
  end;
end;

function TSQLiteQuery.FieldAsBlob(I: Integer): TStream;
begin
  Result := TMemoryStream.Create;
  LoadBlob(i, Result);
end;

function TSQLiteQuery.FieldAsBlobPtr(I: Integer; out iNumBytes: Integer): Pointer;
begin
  iNumBytes := SQLite3_ColumnBytes(FStmt, i);
  Result := SQLite3_ColumnBlob(FStmt, i);
end;

function TSQLiteQuery.FieldAsBlobString(I: Integer): string;
var
  strStream: TStringStream;
begin
  strStream := TStringStream.Create('', TEncoding.UTF8, False);
  try
    LoadBlob(i, strStream);
    Result := strStream.DataString;
  finally
    strStream.Free;
  end;
end;

function TSQLiteQuery.ProfiledStep: Integer;
var Started: Int64;
begin
  Started := SQLiteStepProfileClock;
  Result := SQLite3_Step(FStmt);
  RecordSQLiteProfile(FDatabase.FProfileName,'step',FSQL,Started);
end;

procedure TSQLiteQuery.ExecSQL;
{$IFDEF USELOGGER}
var
  Logger: IIntervalLogger;
begin
  Logger := GetIntervalLogger('TSQLiteQuery.ExecSQL', FSQL);
{$ELSE}
begin
{$ENDIF}
  try
    if SQLITE_DONE <> ProfiledStep then
      FDatabase.RaiseError(c_errorexec, FSQL);
  finally
    Reset;
  end;
end;

procedure TSQLiteQuery.Open;
{$IFDEF USELOGGER}
var
  Logger: IIntervalLogger;
begin
  Logger := GetIntervalLogger('TSQLiteQuery.Open', FSQL);
{$ELSE}
begin
{$ENDIF}
  Next;
end;

function TSQLiteQuery.Next: Boolean;
begin
  FEof := True;
  case ProfiledStep of
    SQLITE_ROW:
      begin
        FEof := False;
        Inc(fRow);
      end;

    SQLITE_DONE:
      // we are on the end of dataset
      // return EOF=true only
      ;

    else
      begin
        Reset;
        FDatabase.RaiseError(c_errordata, FSQL);
      end;
  end;
  Result := not FEof;
end;

procedure TSQLiteQuery.Reset;
begin
  SQLite3_Reset(FStmt);
end;

initialization
  SQLite3_Initialize;
  // $0800 = LOCALE_SYSTEM_DEFAULT; Winapi.Windows не включён в секцию uses для Win64
  {$WARN SYMBOL_PLATFORM OFF}
  SQLite_FormatSettings := TFormatSettings.Create($0800);
  {$WARN SYMBOL_PLATFORM DEFAULT}

  SQLite_FormatSettings.ShortDateFormat := DATE_FORMAT;
  SQLite_FormatSettings.LongDateFormat := DATE_FORMAT;
  SQLite_FormatSettings.DateSeparator := '-';
  SQLite_FormatSettings.ShortTimeFormat := TIME_FORMAT;
  SQLite_FormatSettings.LongTimeFormat := TIME_FORMAT;
  SQLite_FormatSettings.TimeSeparator := ':';

finalization
  SQLite3_Shutdown;
end.

