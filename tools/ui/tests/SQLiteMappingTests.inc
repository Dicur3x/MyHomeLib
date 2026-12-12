// Recover snapshots using the stock VFS, including a simulated interruption
// after the final page was written but before its frame header was published.
procedure TestSQLiteWALBoundary;
const PayloadBytes=4*1024*1024;
var FileName, Snapshot, Expected:string;
    DB, CheckDB:TSQLiteDatabase;
    Data, Base:TBytes;
    HeaderPos, PageSize:Integer;

  function ReadIdleFixture(const Path:string):TBytes;
  var Source:TFileStream;
  begin
    Result:=nil;
    Source:=TFileStream.Create(Path,fmOpenRead or fmShareDenyNone);
    try
      SetLength(Result,Source.Size);
      if Length(Result)>0 then Source.ReadBuffer(Result[0],Length(Result));
    finally Source.Free; end;
  end;

begin
  RequireIsolatedRegression;
  FileName:=TPath.Combine(Settings.AppPath,'wal-append.db');
  DB:=TSQLiteDatabase.Create(FileName);
  try
    PageSize:=DB.QuerySingleInt('PRAGMA page_size');
    DB.QuerySingleInt('PRAGMA wal_autocheckpoint=0');
    DB.ExecSQL('CREATE TABLE Witness(ID INTEGER PRIMARY KEY, Payload BLOB)');
    DB.ExecSQL('INSERT INTO Witness VALUES(1,randomblob(2048))');
    Require(DB.QuerySingleInt('PRAGMA wal_checkpoint(TRUNCATE)')=0,'WAL boundary checkpoint failed');
    DB.ExecSQL('INSERT INTO Witness VALUES(2,randomblob(1024))');
    Expected:=DB.QuerySingleString('SELECT hex(Payload) FROM Witness WHERE ID=2');
    DB.ExecSQL('INSERT INTO Witness VALUES(3,randomblob(4194304))');
    Base:=ReadIdleFixture(FileName);
    Data:=ReadIdleFixture(FileName+'-wal');
    HeaderPos:=Length(Data)-PageSize-24;
    Require((HeaderPos>32) and (((HeaderPos-32) mod (PageSize+24))=0),
      'Unexpected WAL frame alignment');
    for var Interrupted:=0 to 1 do
    begin
      Snapshot:=FileName+IntToStr(Interrupted);
      TFile.WriteAllBytes(Snapshot,Base);
      if Interrupted=1 then FillChar(Data[HeaderPos],24,0);
      TFile.WriteAllBytes(Snapshot+'-wal',Data);
      CheckDB:=TSQLiteDatabase.Create(Snapshot,False);
      try
        Require((CheckDB.QuerySingleInt('SELECT COUNT(*) FROM Witness')=3-Interrupted) and
          (CheckDB.QuerySingleString('SELECT hex(Payload) FROM Witness WHERE ID=2')=Expected),
          'WAL recovery lost an earlier commit or exposed an incomplete one');
        if Interrupted=0 then
          Require((CheckDB.QuerySingleInt('SELECT length(Payload) FROM Witness WHERE ID=3')=PayloadBytes) and
            (CheckDB.QuerySingleString('SELECT hex(substr(Payload,-256)) FROM Witness WHERE ID=3')=
              DB.QuerySingleString('SELECT hex(substr(Payload,-256)) FROM Witness WHERE ID=3')),
            'Last WAL page differs after a full commit');
        Require(CheckDB.QuerySingleString('PRAGMA integrity_check')='ok','Recovered WAL integrity failure');
      finally CheckDB.Free; end;
    end;
    Writeln('PASS stock SQLite recovers complete and interrupted WAL frames without exposing a partial commit');
  finally DB.Free; end;
end;

procedure TestSQLiteMapping;
const Count = 260; LabelText = 'Книга Ёжик — 日本語';
var LastDone: Integer; Retried: Boolean;
  DB, Writer: TSQLiteDatabase; Query: TSQLiteQuery;
  FileName, BackupFile: string; Seen: Integer; LargeSize: Int64; Started: UInt64;
begin
  RequireIsolatedRegression;
  TestSQLiteWALBoundary;
  FileName:=TPath.Combine(Settings.AppPath,'mapped-fixture.db');
  BackupFile:=TPath.Combine(Settings.AppPath,'mapped-backup.db');
  DB:=TSQLiteDatabase.Create(FileName); Writer:=nil; Query:=nil;
  try
{$IFDEF WIN64}
    Require(DB.QuerySingleInt('PRAGMA mmap_size')=2147418112,'Win64 read map limit was not applied');
{$ELSE}
    Require(DB.QuerySingleInt('PRAGMA mmap_size')=67108864,'Win32 map exceeded its address-space limit');
{$ENDIF}
    DB.ExecSQL('CREATE TABLE MappingProbe(ID INTEGER PRIMARY KEY,Label TEXT,Payload BLOB)');
    DB.Start;
    try
      for var I:=1 to Count do
        DB.ExecSQL('INSERT INTO MappingProbe VALUES(?,?,zeroblob(1048576))',[I,LabelText]);
      DB.Commit;
    except DB.Rollback; raise; end;
    Require(DB.QuerySingleInt('PRAGMA wal_checkpoint(TRUNCATE)')=0,'Large map fixture checkpoint failed');
    LargeSize:=TFile.GetSize(FileName);
    Require(LargeSize>268435456,'Regression did not exercise pages past the former Win64 map limit');
    Query:=DB.NewQuery('SELECT ID,Label,hex(substr(Payload,1048576,1)) FROM MappingProbe ORDER BY ID');
    Query.Open; Seen:=0;
    Writer:=TSQLiteDatabase.Create(FileName);
    // The streaming reader must keep its old snapshot while a separate
    // connection commits to a row whose original page is beyond 256 MB.
    Writer.ExecSQL('UPDATE MappingProbe SET Label=? WHERE ID=?',['Обновлённая книга',Count]);
    while not Query.Eof do
    begin
      Inc(Seen);
      Require((Query.FieldAsInt(0)=Seen) and (Query.FieldAsString(1)=LabelText) and
        (Query.FieldAsString(2)='00'),'Mapped snapshot changed, lost Unicode or read the wrong overflow page');
      Query.Next;
    end;
    FreeAndNil(Query);
    Require(Seen=Count,'Mapped scan lost rows');
    Require(DB.QuerySingleString('SELECT Label FROM MappingProbe WHERE ID=260')='Обновлённая книга',
      'New mapped query did not observe a committed write');
    Writer.Start;
    Writer.ExecSQL('UPDATE MappingProbe SET Label=''rollback'' WHERE ID=260');
    Writer.Rollback;
    Require(DB.QuerySingleString('SELECT Label FROM MappingProbe WHERE ID=260')='Обновлённая книга',
      'Mapped connection ignored transaction rollback');
    FreeAndNil(Writer);
    Started:=GetTickCount64;
    DB.BackupTo(BackupFile);
    Writeln('PROFILE SQLite backup ms=',GetTickCount64-Started); Flush(Output);
    DB.ExecSQL('DELETE FROM MappingProbe WHERE ID>1');
    var OriginalMap:=DB.QuerySingleInt('PRAGMA mmap_size');
    var Cancelled:=False;
    try
      DB.RestoreFrom(BackupFile,procedure(Done,Total:Integer)
        begin if (Done>0) and (Done<Total) then Abort; end);
    except on E:EAbort do Cancelled:=True; end;
    Require(Cancelled and not DB.InTransaction and (DB.QuerySingleInt('PRAGMA mmap_size')=OriginalMap) and
      (DB.QuerySingleInt('SELECT COUNT(*) FROM MappingProbe')=1) and
      SameText(DB.QuerySingleString('PRAGMA journal_mode'),'wal'),
      'Interrupted restore changed rows, locked the database or lost WAL');
    Writeln('PASS interrupted large restore preserves the original rows and WAL'); Flush(Output);
    Started:=GetTickCount64;
    Writeln('TRACE restoring the large SQLite fixture'); Flush(Output);
    DB.RestoreFrom(BackupFile);
    Writeln('PROFILE SQLite restore ms=',GetTickCount64-Started); Flush(Output);
    Require(DB.QuerySingleInt('PRAGMA mmap_size')=OriginalMap,'Restore changed read mapping');
    Require(SameText(DB.QuerySingleString('PRAGMA journal_mode'),'wal'),
      'Successful restore did not preserve WAL');
    Require((DB.QuerySingleInt('SELECT COUNT(*) FROM MappingProbe')=Count) and
      (DB.QuerySingleString('SELECT Label FROM MappingProbe WHERE ID=260')='Обновлённая книга'),
      'Backup/restore changed mapped catalogue records');
    Require(DB.QuerySingleString('PRAGMA integrity_check')='ok','Mapped restore failed integrity check');
    DB.ExecSQL('DELETE FROM MappingProbe WHERE ID>1');
{$IFDEF MHL_SQL_PROFILE}
    LastDone:=0;
    Retried:=False;
    Cancelled:=False;
    SQLiteTestSlowRestore:=True;
    try
      try
        DB.RestoreFrom(BackupFile,procedure(Done,Total:Integer)
          begin
            if Done<LastDone then begin Retried:=True; Abort; end;
            LastDone:=Done;
          end);
      except on E:EAbort do Cancelled:=True; end;
    finally SQLiteTestSlowRestore:=False; end;
    Require(Cancelled and Retried and not DB.InTransaction and (DB.QuerySingleInt('PRAGMA mmap_size')=OriginalMap) and
      (DB.QuerySingleInt('SELECT COUNT(*) FROM MappingProbe')=1) and
      SameText(DB.QuerySingleString('PRAGMA journal_mode'),'wal'),
      'Cancelled slow WAL retry changed data or the journal mode');
    Writeln('PASS cancelled slow WAL retry keeps the original catalogue');
{$ENDIF}
    DB.CompactDatabase;
    Require(DB.QuerySingleInt('PRAGMA wal_checkpoint(TRUNCATE)')=0,'Mapped compaction checkpoint failed');
    Require((TFile.GetSize(FileName)<LargeSize div 4) and
      (DB.QuerySingleInt('SELECT COUNT(*) FROM MappingProbe')=1),
      'Mapped database did not shrink after its readers closed');
    Require(DB.QuerySingleString('PRAGMA integrity_check')='ok','Mapped compaction damaged the database');
    Writeln('PASS SQLite mapped reads beyond 256 MB preserve concurrent snapshots Unicode rollback backup restore and compaction');
  finally Query.Free; Writer.Free; DB.Free; end;
end;
