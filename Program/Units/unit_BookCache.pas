unit unit_BookCache;

interface

uses System.Classes, System.SysUtils;

const
  BOOK_CACHE_FILE_PREFIX = 'homelibre-';
  BOOK_CACHE_FOLDER = 'HomeLibre-BookCache';

type
  TBookCacheWrite = class
  private
    FSource: string;
    FValid: Boolean;
    FPending: TArray<string>;
  public
    constructor Create(const Source: string);
    destructor Destroy; override;
    function TemporaryName(const Destination: string; KeepExtension: Boolean = False): string;
    procedure Publish(const Temporary: string; var Destination: string; const TemporaryStamp: string = '');
  end;

function BookCachePath: string;
function IsBookCacheName(const Name: string): Boolean;
function CanonicalBookCacheName(const Name: string): string;
function CurrentBookCacheFile(const FileName: string): string;
function ExistingBookCacheFile(const FileName: string): string;
function BookCacheMigrationBusy: Boolean;
function BookCacheMigrationError: string;
function BookCacheMigrationPending: Boolean;
procedure RetryBookCacheMigration;
procedure StopBookCacheMigration;
procedure ChangeBookCacheDirectory(const Directory: string);
procedure RefreshBookCache(const Wait: Boolean = False);
procedure ScheduleBookCacheMaintenance;
function BookCacheIndexReady: Boolean;
function BookCacheUsage: Int64;
function BookCacheSizeText(Bytes: Int64): string;
function ProbeBookReadError(const FileName: string; ShareMode: Cardinal): Cardinal;
function OpenLocalBookFile(const FileName: string): TFileStream;
function OpenCachedBookFile(const FileName: string): TStream;
function BookCacheSource(const FileName: string): string;
// Input identity for chained preparation. LRU Touch is not a content change.
// Call while retaining the input stream; raw originals keep their timestamps.
function BookCacheInputStamp(const FileName, OriginalSource: string; MaxPayload: Int64 = 64*1024*1024): string;
procedure RegisterBookCacheFile(const FileName, Source: string);
procedure PinReaderCacheFile(const FileName: string);
procedure TrimBookCache(const KeepFile: string = '');
procedure ClearBookCache;
procedure FinishBookCacheSession;
procedure RemoveBookCacheSource(const Root: string; const RetainedRoots: TArray<string>);

implementation

uses Winapi.Windows, System.IOUtils, System.Generics.Collections,
  System.Generics.Defaults, System.SyncObjs, System.JSON, System.Hash,
  unit_Settings, unit_Consts, unit_BookOutput, unit_Errors, dm_user;

const
  LEGACY_CACHE_PREFIX = 'homelib-';
  LEGACY_CACHE_FOLDER = 'HomeLibRu-BookCache';
  CACHE_SIDECARS: array[0..2] of string = ('.origin','.source','.retire');

type
  TCacheEntry = record
    Name, Mirror, Source: string;
    Size: Int64;
    Used, WriteRevision: UInt64;
    Temporary, Retired: Boolean;
  end;
  TCacheInputDigest = record
    Readers: Integer;
    Size: Int64;
    Hash: string;
  end;
  TCacheReadStream = class(TFileStream)
  private FIdentityName: string; FIdentityRegistered: Boolean;
  public destructor Destroy; override;
  end;
  TCacheMigration = class(TThread)
  protected procedure Execute; override;
  public OldRoots: TArray<string>; NewRoot: string; Error: string;
  end;
  TCacheMaintenance = class(TThread)
  protected procedure Execute; override;
  end;

var CacheGuard: TObject; SessionCachePath, LegacyRoot: string;
  PendingRoots: TList<string>; RootHistory: TDictionary<string,string>;
  Migration: TCacheMigration; Maintenance: TCacheMaintenance;
  CacheEpoch, CacheRevision, LastRefresh: UInt64; LastMigrationError: string;
  IndexReady, Closing, CacheRetired: Boolean; IndexBytes: Int64; MaintenanceWaiters: Integer;
  CacheIndex: TDictionary<string,TCacheEntry>;
  ReaderPins: TDictionary<string,UInt64>; Writers: TList<TBookCacheWrite>;
  InputDigests: TDictionary<string,TCacheInputDigest>;
  NextAgeSweep: UInt64; LastAgePolicy: TBookCachePolicy; LastAgeDays: Integer;
procedure StartCacheMigration; forward;
procedure StartMaintenance; forward;

function IsBookCacheName(const Name: string): Boolean;
begin
  Result:=Name.StartsWith(BOOK_CACHE_FILE_PREFIX,True) or Name.StartsWith(LEGACY_CACHE_PREFIX,True);
end;

function CanonicalBookCacheName(const Name: string): string;
begin
  Result:=Name;
  if Name.StartsWith(LEGACY_CACHE_PREFIX,True) then
    Result:=BOOK_CACHE_FILE_PREFIX+Copy(Name,Length(LEGACY_CACHE_PREFIX)+1,MaxInt);
end;

function OtherCacheFileName(const Path: string): string;
var Name: string;
begin
  Name:=ExtractFileName(Path);
  if Name.StartsWith(BOOK_CACHE_FILE_PREFIX,True) then
    Name:=LEGACY_CACHE_PREFIX+Copy(Name,Length(BOOK_CACHE_FILE_PREFIX)+1,MaxInt)
  else Name:=CanonicalBookCacheName(Name);
  Result:=ExtractFilePath(Path)+Name;
end;

function CachePathKey(const Path: string): string;
begin
  // The extended spelling is used for Windows I/O. Cache identities and
  // migration paths use the same spelling regardless of their length.
  if Path='' then Exit('');
  if Path.StartsWith('\\?\UNC\',True) then
    Result:=TPath.GetFullPath('\\'+Path.Substring(8))
  else if Path.StartsWith('\\?\') and (Length(Path)>=7) and (Path[6]=':') then
    Result:=TPath.GetFullPath(Path.Substring(4))
  else
    Result:=TPath.GetFullPath(Path);
end;

function CacheFileExists(const Path: string): Boolean;
begin
  Result:=(Path<>'') and FileExists(BookOutputPath(Path));
end;

function WithinRoot(const Source, Root: string): Boolean;
begin
  Result:=(Root<>'') and CachePathKey(Source).StartsWith(
    IncludeTrailingPathDelimiter(CachePathKey(Root)),True);
end;

function SafeFolder(const Folder: string): Boolean;
var Attributes: DWORD;
begin
  Attributes:=GetFileAttributes(PChar(BookOutputPath(Folder)));
  Result:=(Attributes<>INVALID_FILE_ATTRIBUTES) and
    (Attributes and FILE_ATTRIBUTE_DIRECTORY<>0) and (Attributes and FILE_ATTRIBUTE_REPARSE_POINT=0);
end;

function PrivateRoot(const Root: string): Boolean;
begin
  Result:=SameFileName(Root,CachePathKey(TPath.Combine(Settings.DataPath,'BookCache'))) or
    SameText(ExtractFileName(ExcludeTrailingPathDelimiter(Root)),BOOK_CACHE_FOLDER) or
    SameText(ExtractFileName(ExcludeTrailingPathDelimiter(Root)),LEGACY_CACHE_FOLDER) or
    ((LegacyRoot<>'') and SameFileName(Root,LegacyRoot));
end;

procedure SavePendingRoots;
var ArrayValue: TJSONArray; Root: string;
begin
  if PendingRoots.Count=0 then Settings.BookCachePreviousPath:=''
  else if PendingRoots.Count=1 then Settings.BookCachePreviousPath:=PendingRoots[0]
  else
  begin
    ArrayValue:=TJSONArray.Create;
    try for Root in PendingRoots do ArrayValue.Add(Root);
      Settings.BookCachePreviousPath:=ArrayValue.ToJSON;
    finally ArrayValue.Free; end;
  end;
  Settings.SaveSettings;
end;

procedure AddPendingRoot(const Root: string);
var Existing, Normalized: string;
begin
  if Root='' then Exit;
  Normalized:=ExcludeTrailingPathDelimiter(CachePathKey(Root));
  if SameFileName(Normalized,SessionCachePath) or not PrivateRoot(Normalized) then Exit;
  for Existing in PendingRoots do if SameFileName(Existing,Normalized) then Exit;
  PendingRoots.Add(Normalized); RootHistory.AddOrSetValue(Normalized,SessionCachePath);
end;

function BookCachePath: string;
var Value: TJSONValue; Item: TJSONValue; Root: string;
begin
  TMonitor.Enter(CacheGuard);
  try
    if SessionCachePath='' then
    begin
      if Settings.BookCacheDirectory='' then SessionCachePath:=CachePathKey(TPath.Combine(Settings.DataPath,'BookCache'))
      else SessionCachePath:=TPath.Combine(CachePathKey(Settings.BookCacheDirectory),BOOK_CACHE_FOLDER);
      if Settings.ReadDir<>'' then LegacyRoot:=ExcludeTrailingPathDelimiter(CachePathKey(Settings.ReadPath));
      Root:=Settings.BookCachePreviousPath;
      if Root.StartsWith('[') then
      begin
        Value:=TJSONObject.ParseJSONValue(Root);
        try if Value is TJSONArray then
          for Item in TJSONArray(Value) do if Item is TJSONString then AddPendingRoot(Item.Value);
        finally Value.Free; end;
      end else AddPendingRoot(Root);
      if Settings.BookCacheDirectory<>'' then
      begin
        Root:=TPath.Combine(CachePathKey(Settings.BookCacheDirectory),LEGACY_CACHE_FOLDER);
        if SafeFolder(Root) then AddPendingRoot(Root);
      end;
      // Only owned, stamped cache files in the legacy reading directory move.
      if (LegacyRoot<>'') and SafeFolder(LegacyRoot) then AddPendingRoot(LegacyRoot);
      if PendingRoots.Count>0 then begin SavePendingRoots; StartCacheMigration; end;
      StartMaintenance;
    end;
    Result:=BookOutputPath(SessionCachePath);
  finally TMonitor.Exit(CacheGuard); end;
end;

function ManagedFile(const FileName: string): Boolean;
var Parent, Name, Root, Base: string; Attributes: DWORD; IsLegacy: Boolean;
begin
  Result:=False;
  if FileName='' then Exit;
  Parent:=TPath.GetDirectoryName(CachePathKey(FileName));
  Name:=ExtractFileName(FileName); if not IsBookCacheName(Name) then Exit;
  Root:=''; TMonitor.Enter(CacheGuard);
  try
    BookCachePath;
    if SameFileName(Parent,SessionCachePath) or
      SameFileName(Parent,TPath.Combine(SessionCachePath,WEBP_READER_CACHE_FOLDER)) then Root:=SessionCachePath
    else for Base in PendingRoots do
      if SameFileName(Parent,Base) or SameFileName(Parent,TPath.Combine(Base,WEBP_READER_CACHE_FOLDER)) then
      begin Root:=Base; Break; end;
    IsLegacy:=(Root<>'') and (LegacyRoot<>'') and SameFileName(Root,LegacyRoot);
  finally TMonitor.Exit(CacheGuard); end;
  if (Root='') or not SafeFolder(Root) or not SafeFolder(Parent) then Exit;
  if IsLegacy then
  begin
    Base:=FileName;
    if Base.EndsWith('.origin',True) then Delete(Base,Length(Base)-6,7)
    else if Base.EndsWith('.source',True) then Delete(Base,Length(Base)-6,7)
    else if Base.EndsWith('.retire',True) then Delete(Base,Length(Base)-6,7);
    if not CacheFileExists(Base+'.source') and not CacheFileExists(Base+'.origin') then Exit;
  end;
  Attributes:=GetFileAttributes(PChar(BookOutputPath(FileName)));
  Result:=(Attributes=INVALID_FILE_ATTRIBUTES) or
    (Attributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)=0);
end;

function PendingOwnerActive(const Name: string): Boolean;
var Text: string; P, I: Integer; PID: Cardinal; Handle: THandle;
begin
  Result:=True; Text:=ExtractFileName(Name); P:=Pos('.pending-',Text);
  if P=0 then Exit; Text:=Copy(Text,P+9,MaxInt);
  if Text.StartsWith('transfer-') then Delete(Text,1,9);
  I:=1; while (I<=Length(Text)) and CharInSet(Text[I],['0'..'9']) do Inc(I);
  if not TryStrToUInt(Copy(Text,1,I-1),PID) or (PID=0) then Exit;
  Handle:=OpenProcess(SYNCHRONIZE,False,PID);
  if Handle=0 then Exit(GetLastError<>ERROR_INVALID_PARAMETER);
  try Result:=WaitForSingleObject(Handle,0)<>WAIT_OBJECT_0; finally CloseHandle(Handle); end;
end;

function DeleteStalePending(const Name: string): Boolean;
var Handle: THandle;
begin
  Result:=False; if PendingOwnerActive(Name) or not ManagedFile(Name) then Exit;
  Handle:=CreateFile(PChar(BookOutputPath(Name)),$00010000,0,nil,OPEN_EXISTING,
    FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_DELETE_ON_CLOSE,0);
  if Handle=INVALID_HANDLE_VALUE then Exit;
  CloseHandle(Handle); Result:=True;
end;

function ReadEntry(const Name: string; out Entry: TCacheEntry): Boolean;
var Attributes: TWin32FileAttributeData;
begin
  Entry:=Default(TCacheEntry); Result:=False;
  if not GetFileAttributesEx(PChar(BookOutputPath(Name)),GetFileExInfoStandard,@Attributes) then Exit;
  if Attributes.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)<>0 then Exit;
  Entry.Name:=CachePathKey(Name);
  Entry.Size:=Int64(Attributes.nFileSizeHigh) shl 32 or Attributes.nFileSizeLow;
  Entry.Used:=UInt64(Attributes.ftLastWriteTime.dwHighDateTime) shl 32 or Attributes.ftLastWriteTime.dwLowDateTime;
  Entry.Temporary:=LowerCase(ExtractFileName(Name)).Contains('.pending');
  if not Entry.Temporary then
  begin
    if CacheFileExists(Name+'.origin') then
    begin
      Inc(Entry.Size,TFile.GetSize(BookOutputPath(Name+'.origin')));
      try Entry.Source:=TFile.ReadAllText(BookOutputPath(Name+'.origin'),TEncoding.UTF8); except end;
    end;
    if CacheFileExists(Name+'.source') then Inc(Entry.Size,TFile.GetSize(BookOutputPath(Name+'.source')));
    Entry.Retired:=CacheFileExists(Name+'.retire');
  end;
  Result:=True;
end;

function Entries(const Root: string): TList<TCacheEntry>;
var Folder, Name: string; Search: TSearchRec; Entry: TCacheEntry;
begin
  Result:=TList<TCacheEntry>.Create; if not SafeFolder(Root) then Exit;
  for Folder in [Root,TPath.Combine(Root,WEBP_READER_CACHE_FOLDER)] do
    if SafeFolder(Folder) and (FindFirst(TPath.Combine(BookOutputPath(Folder),'homelib*'),faAnyFile,Search)=0) then
    try
      repeat
        Name:=TPath.Combine(Folder,Search.Name);
        if (Search.Attr and faDirectory<>0) or not ManagedFile(Name) then Continue;
        if Name.Contains('.pending') and DeleteStalePending(Name) then Continue;
        if Name.EndsWith('.origin',True) or Name.EndsWith('.source',True) or Name.EndsWith('.retire',True) then Continue;
        if ReadEntry(Name,Entry) then Result.Add(Entry);
      until FindNext(Search)<>0;
    finally System.SysUtils.FindClose(Search); end;
end;

procedure RemoveIndex(const Name: string);
var Entry: TCacheEntry; Key: string;
begin
  Key:=CachePathKey(Name);
  if CacheIndex.TryGetValue(Key,Entry) then
  begin TInterlocked.Add(IndexBytes,-Entry.Size); CacheIndex.Remove(Key); Inc(CacheRevision); end;
  ReaderPins.Remove(Key);
end;

procedure UpdateIndex(const Name: string; const Written: Boolean = False);
var Entry, Old: TCacheEntry;
begin
  if not ReadEntry(Name,Entry) then begin RemoveIndex(Name); Exit; end;
  if CacheIndex.TryGetValue(Entry.Name,Old) then
  begin TInterlocked.Add(IndexBytes,-Old.Size); Entry.WriteRevision:=Old.WriteRevision; end;
  Inc(CacheRevision); if Written then Entry.WriteRevision:=CacheRevision;
  if Entry.Retired then CacheRetired:=True;
  CacheIndex.AddOrSetValue(Entry.Name,Entry); TInterlocked.Add(IndexBytes,Entry.Size);
end;

procedure RenameLegacyCacheFiles(const Root: string);
  function OwnedLegacyEntry(const Name: string): Boolean;
  var Tail, Stamp: string;
  begin
    Result:=False;
    if not CacheFileExists(Name+'.origin') or not ManagedFile(Name+'.origin') then Exit;
    Tail:=Copy(ExtractFileName(Name),Length(LEGACY_CACHE_PREFIX)+1,MaxInt);
    if (Tail<>'') and CharInSet(Tail[1],['0'..'9']) then Exit(True);
    for var Prefix in ['archive-','b1-','comic-','detected-','djvu-','doc-','epub-recovered-',
      'kfx-view-','kindle-','legacy-','metadata-','office-','pdf-encoding-','unrestored-'] do
      if Tail.StartsWith(Prefix,True) then Exit(True);
    if not CacheFileExists(Name+'.source') or not ManagedFile(Name+'.source') then Exit;
    try
      if TFile.GetSize(BookOutputPath(Name+'.source'))>1024*1024 then Exit;
      Stamp:=TFile.ReadAllText(BookOutputPath(Name+'.source'),TEncoding.UTF8);
      Result:=Stamp.StartsWith('external-reader-display-v1|');
    except
      // A stamp we cannot read is not evidence of ownership.
    end;
  end;
  procedure RenameEntry(const Name: string);
  var Destination, Suffix: string; Members: TArray<string>; Moved: Integer; PinUntil: UInt64;
  begin
    if not ManagedFile(Name) or not OwnedLegacyEntry(Name) or
      (ReaderPins.TryGetValue(CachePathKey(Name),PinUntil) and (PinUntil>GetTickCount64)) then Exit;
    Destination:=OtherCacheFileName(Name);
    if GetFileAttributes(PChar(BookOutputPath(Destination)))<>INVALID_FILE_ATTRIBUTES then
      Destination:=TPath.Combine(ExtractFileDir(Destination),BOOK_CACHE_FILE_PREFIX+'previous-'+
        TGUID.NewGuid.ToString+ExtractFileExt(Destination));
    Members:=[];
    for Suffix in CACHE_SIDECARS do
    begin
      if GetFileAttributes(PChar(BookOutputPath(Destination+Suffix)))<>INVALID_FILE_ATTRIBUTES then Exit;
      if CacheFileExists(Name+Suffix) then
      begin
        if not ManagedFile(Name+Suffix) then Exit;
        Members:=Members+[Suffix];
      end;
    end;
    // Publish the book after its metadata. If Windows has the book open or
    // another instance creates the destination, keep the old entry readable.
    Members:=Members+['']; Moved:=0;
    for Suffix in Members do
    begin
      if not MoveFileEx(PChar(BookOutputPath(Name+Suffix)),PChar(BookOutputPath(Destination+Suffix)),
        MOVEFILE_WRITE_THROUGH) then
      begin
        for var I:=Moved-1 downto 0 do
          MoveFileEx(PChar(BookOutputPath(Destination+Members[I])),PChar(BookOutputPath(Name+Members[I])),
            MOVEFILE_WRITE_THROUGH);
        Exit;
      end;
      Inc(Moved);
    end;
    RemoveIndex(Name);
  end;
begin
  if not SafeFolder(Root) then Exit;
  for var Folder in [Root,TPath.Combine(Root,WEBP_READER_CACHE_FOLDER)] do
    if SafeFolder(Folder) then
      for var Name in TDirectory.GetFiles(BookOutputPath(Folder),LEGACY_CACHE_PREFIX+'*') do
      begin
        TMonitor.Enter(CacheGuard);
        try RenameEntry(Name);
        finally TMonitor.Exit(CacheGuard); end;
      end;
end;

procedure TCacheMaintenance.Execute;
var Roots: TArray<string>; List, Part: TList<TCacheEntry>; Entry, Old: TCacheEntry;
  Root: string; Revision: UInt64; Total: Int64; Attempt: Integer;
  Replacement, RetiredIndex: TDictionary<string,TCacheEntry>;
begin
  try
    for Attempt:=1 to 3 do
    begin
      TMonitor.Enter(CacheGuard);
      try Roots:=PendingRoots.ToArray; Roots:=Roots+[SessionCachePath]; Revision:=CacheRevision;
      finally TMonitor.Exit(CacheGuard); end;
      // Keep the cache path stable while renewing names in its private roots.
      for Root in Roots do
      begin
        if Terminated then Exit;
        if not SameFileName(Root,LegacyRoot) then RenameLegacyCacheFiles(Root);
      end;
      List:=TList<TCacheEntry>.Create;
      try
        for Root in Roots do
        begin
          if Terminated then Exit;
          Part:=Entries(Root); try List.AddRange(Part); finally Part.Free; end;
        end;
        Replacement:=TDictionary<string,TCacheEntry>.Create(TIStringComparer.Ordinal);
        RetiredIndex:=nil;
        try
          Total:=0;
          for Entry in List do begin Replacement.AddOrSetValue(Entry.Name,Entry); Inc(Total,Entry.Size); end;
          TMonitor.Enter(CacheGuard);
          try
            if Revision<>CacheRevision then Continue;
            for Root in Replacement.Keys.ToArray do
              if CacheIndex.TryGetValue(Root,Old) then
              begin Entry:=Replacement[Root]; Entry.WriteRevision:=Old.WriteRevision; Replacement[Root]:=Entry; end;
            RetiredIndex:=CacheIndex; CacheIndex:=Replacement; Replacement:=nil;
            TInterlocked.Exchange(IndexBytes,Total); IndexReady:=True; LastRefresh:=GetTickCount64;
            CacheRetired:=False; for Entry in CacheIndex.Values do if Entry.Retired then begin CacheRetired:=True; Break; end;
            NextAgeSweep:=0;
          finally TMonitor.Exit(CacheGuard); end;
        finally Replacement.Free; RetiredIndex.Free; end;
        TrimBookCache; Exit;
      finally List.Free; end;
    end;
  except
    // An unavailable cache directory must never take down the main application.
  end;
end;

procedure StartMaintenance;
begin
  if Closing then Exit;
  if Assigned(Maintenance) and Maintenance.Finished and (MaintenanceWaiters=0) then FreeAndNil(Maintenance);
  if Assigned(Maintenance) then Exit;
  Maintenance:=TCacheMaintenance.Create(True); Maintenance.FreeOnTerminate:=False; Maintenance.Start;
end;

procedure RefreshBookCache(const Wait: Boolean);
var Worker: TCacheMaintenance;
begin
  BookCachePath; TMonitor.Enter(CacheGuard);
  try
    StartMaintenance; Worker:=Maintenance;
    if Wait and Assigned(Worker) then Inc(MaintenanceWaiters);
  finally TMonitor.Exit(CacheGuard); end;
  if Wait and Assigned(Worker) then
  try Worker.WaitFor;
  finally TMonitor.Enter(CacheGuard); try Dec(MaintenanceWaiters); finally TMonitor.Exit(CacheGuard); end; end;
end;

procedure ScheduleBookCacheMaintenance;
begin
  BookCachePath; TMonitor.Enter(CacheGuard);
  try if not IndexReady or (GetTickCount64-LastRefresh>=60000) then StartMaintenance;
  finally TMonitor.Exit(CacheGuard); end;
end;

function BookCacheIndexReady: Boolean;
begin TMonitor.Enter(CacheGuard); try Result:=IndexReady; finally TMonitor.Exit(CacheGuard); end; end;

function AllEntries: TList<TCacheEntry>;
begin Result:=TList<TCacheEntry>.Create(CacheIndex.Values); end;

function LogicalEntries: TList<TCacheEntry>;
var Seen: TDictionary<string,Integer>; Entry, Combined: TCacheEntry; Key: string; Index: Integer;
begin
  Result:=TList<TCacheEntry>.Create; Seen:=TDictionary<string,Integer>.Create(TIStringComparer.Ordinal);
  try
    for Entry in CacheIndex.Values do
    begin
      Key:=CurrentBookCacheFile(Entry.Name);
      if Seen.TryGetValue(Key,Index) then
      begin
        Combined:=Result[Index]; Combined.Mirror:=Entry.Name;
        if Entry.Size>Combined.Size then Combined.Size:=Entry.Size;
        if Entry.Used>Combined.Used then Combined.Used:=Entry.Used;
        Combined.Retired:=Combined.Retired or Entry.Retired; Result[Index]:=Combined;
      end else begin Seen.Add(Key,Result.Count); Result.Add(Entry); end;
    end;
  finally Seen.Free; end;
end;

function DeleteEntry(const Name: string): Boolean;
var Suffix: string;
begin
  Result:=ManagedFile(Name) and (not CacheFileExists(Name) or System.SysUtils.DeleteFile(BookOutputPath(Name)));
  if Result then
  begin
    for Suffix in CACHE_SIDECARS do
      if ManagedFile(Name+Suffix) then System.SysUtils.DeleteFile(BookOutputPath(Name+Suffix));
    RemoveIndex(Name);
  end;
end;

procedure RetireEntry(const Name: string);
var Entry: TCacheEntry;
begin
  if not ManagedFile(Name) then Exit;
  TFile.WriteAllText(BookOutputPath(Name+'.retire'),'',TEncoding.UTF8); CacheRetired:=True;
  if CacheIndex.TryGetValue(Name,Entry) then begin Entry.Retired:=True; CacheIndex[Name]:=Entry; end;
end;

procedure TrimBookCache(const KeepFile: string);
var List: TList<TCacheEntry>; Entry: TCacheEntry; KeepKey: string; Total, Limit: Int64; PinUntil, NowStamp, Cutoff, AgeSpan: UInt64;
  Removed, MirrorRemoved, BySize, ByAge, SweepAge: Boolean; Time: TFileTime;
begin
  if Closing then Exit;
  TMonitor.Enter(CacheGuard);
  try
    if not IndexReady then Exit;
    BySize:=Settings.BookCachePolicy in [bcpSize,bcpSizeAndAge];
    ByAge:=Settings.BookCachePolicy in [bcpAge,bcpSizeAndAge];
    SweepAge:=ByAge and ((NextAgeSweep=0) or (GetTickCount64>=NextAgeSweep) or
      (LastAgePolicy<>Settings.BookCachePolicy) or (LastAgeDays<>Settings.BookCacheKeepDays));
    Limit:=Int64(Settings.BookCacheLimitMB)*1024*1024;
    if (not BySize or (IndexBytes<=Limit)) and not CacheRetired and not SweepAge then Exit;
    Cutoff:=0;
    if ByAge then
    begin
      GetSystemTimeAsFileTime(Time); NowStamp:=UInt64(Time.dwHighDateTime) shl 32 or Time.dwLowDateTime;
      AgeSpan:=UInt64(Settings.BookCacheKeepDays)*86400*10000000;
      if NowStamp>AgeSpan then Cutoff:=NowStamp-AgeSpan;
      NextAgeSweep:=GetTickCount64+60000; LastAgePolicy:=Settings.BookCachePolicy; LastAgeDays:=Settings.BookCacheKeepDays;
    end;
    List:=LogicalEntries;
    try
      Total:=0; CacheRetired:=False; for Entry in List do
      begin Inc(Total,Entry.Size); if Entry.Retired then CacheRetired:=True; end;
      Limit:=Int64(Settings.BookCacheLimitMB)*1024*1024;
      if (not BySize or (Total<=Limit)) and not ByAge then
      begin
        Removed:=False; for Entry in List do if Entry.Retired then begin Removed:=True; Break; end;
        if not Removed then Exit;
      end;
      List.Sort(TComparer<TCacheEntry>.Construct(
        function(const A,B: TCacheEntry): Integer
        begin if A.Used<B.Used then Result:=-1 else if A.Used>B.Used then Result:=1 else Result:=0; end));
      KeepKey:=CachePathKey(KeepFile);
      for Entry in List do
        if not Entry.Temporary and not SameFileName(Entry.Name,KeepKey) and
          ((Entry.Mirror='') or not SameFileName(Entry.Mirror,KeepKey)) and
          ((BySize and (Total>Limit)) or (ByAge and (Entry.Used<Cutoff)) or Entry.Retired) then
          if (Entry.Retired or not ReaderPins.TryGetValue(Entry.Name,PinUntil) or (GetTickCount64>=PinUntil)) and
            ((Entry.Mirror='') or Entry.Retired or not ReaderPins.TryGetValue(Entry.Mirror,PinUntil) or (GetTickCount64>=PinUntil)) then
          begin
            Removed:=DeleteEntry(Entry.Name); MirrorRemoved:=True;
            if Entry.Mirror<>'' then
            begin
              MirrorRemoved:=DeleteEntry(Entry.Mirror);
              if not MirrorRemoved then RetireEntry(Entry.Mirror);
              if not Removed then RetireEntry(Entry.Name);
            end;
            if Removed and MirrorRemoved then Dec(Total,Entry.Size);
          end;
    finally List.Free; end;
  finally TMonitor.Exit(CacheGuard); end;
end;

function BookCacheUsage: Int64;
begin ScheduleBookCacheMaintenance; Result:=TInterlocked.CompareExchange(IndexBytes,0,0); end;

function BookCacheSizeText(Bytes: Int64): string;
begin
  if Bytes>=Int64(1024)*1024*1024 then Result:=FormatFloat('0.00',Bytes/(Int64(1024)*1024*1024))+' ГБ'
  else Result:=FormatFloat('0.00',Bytes/(1024*1024))+' МБ';
end;

procedure Touch(const Name: string);
var Handle: THandle; Used: TFileTime;
begin
  Handle:=CreateFile(PChar(BookOutputPath(Name)),FILE_WRITE_ATTRIBUTES,FILE_SHARE_READ or FILE_SHARE_WRITE,
    nil,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0);
  if Handle=INVALID_HANDLE_VALUE then Exit;
  try GetSystemTimeAsFileTime(Used); SetFileTime(Handle,nil,nil,@Used); finally CloseHandle(Handle); end;
end;

function ProbeBookReadError(const FileName: string; ShareMode: Cardinal): Cardinal;
begin
  // EFOpenError contains localized text but no Win32 code. Only probe
  // after failure, with the original reader's access and sharing flags.
  var Probe:=CreateFile(PChar(BookOutputPath(FileName)),GENERIC_READ,ShareMode,nil,
    OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0);
  if Probe=INVALID_HANDLE_VALUE then Exit(GetLastError);
  CloseHandle(Probe);
  Result:=ERROR_SUCCESS;
end;

function OpenLocalBookFile(const FileName: string): TFileStream;
var Path: string;
begin
  Path:=BookOutputPath(FileName);
  try
    Result:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  except
    on E: EFOpenError do
    begin
      case ProbeBookReadError(Path,FILE_SHARE_READ) of
        ERROR_SUCCESS: Exit(TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite));
        ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND:
          raise EBookNotFound.CreateFmt(rstrFileNotFound,[FileName]);
        ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION:
          raise EFOpenError.CreateFmt('Файл «%s» занят. Закройте его в другой программе и повторите попытку.',[FileName]);
        ERROR_ACCESS_DENIED:
          raise EFOpenError.CreateFmt('Нет доступа к файлу «%s». Проверьте права на чтение.',[FileName]);
      else
        raise;
      end;
    end;
  end;
end;

function OpenCachedBookFile(const FileName: string): TStream;
var Name, Key: string; Input: TCacheReadStream; Digest: TCacheInputDigest;
begin
  BookCachePath; if not BookCacheIndexReady then RefreshBookCache(True);
  TMonitor.Enter(CacheGuard);
  try
    Name:=ExistingBookCacheFile(FileName);
    if ManagedFile(Name) then
    begin
      Input:=TCacheReadStream.Create(Name,fmOpenRead or fmShareDenyWrite);
      try
        // Track only handles which actually deny writes/deletion. An entry's
        // lifetime is exactly the overlapping lifetime of these read locks.
        Key:=CachePathKey(Name);
        Input.FIdentityName:=Key;
        if not InputDigests.TryGetValue(Key,Digest) then Digest:=Default(TCacheInputDigest);
        Inc(Digest.Readers); InputDigests.AddOrSetValue(Key,Digest);
        Input.FIdentityRegistered:=True;
        Result:=Input;
      except Input.Free; raise; end;
      Touch(Name); UpdateIndex(Name); TrimBookCache(Name);
    end else Result:=OpenLocalBookFile(Name);
  finally TMonitor.Exit(CacheGuard); end;
end;

destructor TCacheReadStream.Destroy;
var Digest: TCacheInputDigest;
begin
  TMonitor.Enter(CacheGuard);
  try
    if FIdentityRegistered and InputDigests.TryGetValue(FIdentityName,Digest) then
      if Digest.Readers=1 then InputDigests.Remove(FIdentityName)
      else begin Dec(Digest.Readers); InputDigests.AddOrSetValue(FIdentityName,Digest); end;
  finally TMonitor.Exit(CacheGuard); end;
  inherited;
  TrimBookCache;
end;

function BookCacheSource(const FileName: string): string;
var Entry: TCacheEntry; Name: string;
begin
  Result:=FileName; BookCachePath;
  TMonitor.Enter(CacheGuard);
  try
    Name:=CachePathKey(ExistingBookCacheFile(FileName));
    if CacheIndex.TryGetValue(Name,Entry) and (Entry.Source<>'') then Result:=Entry.Source;
  finally TMonitor.Exit(CacheGuard); end;
end;

function BookCacheInputStamp(const FileName, OriginalSource: string; MaxPayload: Int64): string;
const MaxSidecar = 1024*1024;
var Name, Original, Origin: string; Data: TWin32FileAttributeData;
  Dependency, OriginBytes, Buffer: TBytes; Stream: TFileStream;
  Hash, DependencyHash: THashSHA2; ReadCount: Integer;
  Digest: TCacheInputDigest; PayloadHash: string;
  function Sidecar(const Suffix: string; out Bytes: TBytes): Boolean;
  var Input: TFileStream;
  begin
    Result:=False; Bytes:=nil;
    if not ManagedFile(Name+Suffix) or not CacheFileExists(Name+Suffix) then Exit;
    Input:=TFileStream.Create(BookOutputPath(Name+Suffix),fmOpenRead or fmShareDenyWrite);
    try
      if (Input.Size<=0) or (Input.Size>MaxSidecar) then Exit;
      SetLength(Bytes,Input.Size); Input.ReadBuffer(Bytes[0],Length(Bytes)); Result:=True;
    finally Input.Free; end;
  end;
begin
  Name:=CachePathKey(FileName).Replace('/','\');
  if not GetFileAttributesEx(PChar(BookOutputPath(Name)),GetFileExInfoStandard,@Data) then RaiseLastOSError;
  Result:=LowerCase(Name)+'|'+IntToStr(Data.nFileSizeHigh)+':'+IntToStr(Data.nFileSizeLow)+'|'+
    IntToStr(Data.ftLastWriteTime.dwHighDateTime)+':'+IntToStr(Data.ftLastWriteTime.dwLowDateTime);
  if not ManagedFile(Name) then Exit;
  Original:=CachePathKey(OriginalSource).Replace('/','\');
  if SameText(Name,Original) then Exit;
  // Never accept an old/unproved cache payload solely by mutable timestamps.
  // This bounded fallback deliberately regenerates the derived result.
  Result:=Result+'|unproved:'+TGUID.NewGuid.ToString;
  try
    if not Sidecar('.origin',OriginBytes) or not Sidecar('.source',Dependency) then Exit;
    if MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,PAnsiChar(@OriginBytes[0]),
      Length(OriginBytes),nil,0)=0 then Exit;
    Origin:=TEncoding.UTF8.GetString(OriginBytes).TrimStart([#$FEFF]);
    if not SameText(CachePathKey(Origin).Replace('/','\'),Original) then Exit;
    Stream:=TFileStream.Create(BookOutputPath(Name),fmOpenRead or fmShareDenyWrite);
    try
      if (Stream.Size<0) or (Stream.Size>MaxPayload) then Exit;
      if (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
      // Origin/dependency sidecars were re-read above. Reuse only payload
      // bytes protected continuously by the tracked readers and this local
      // deny-write handle, including a concurrent last-reader release.
      PayloadHash:='';
      TMonitor.Enter(CacheGuard);
      try
        if InputDigests.TryGetValue(Name,Digest) and (Digest.Readers>0) and
          (Digest.Size=Stream.Size) then PayloadHash:=Digest.Hash;
      finally TMonitor.Exit(CacheGuard); end;
      if PayloadHash='' then
      begin
        Hash:=THashSHA2.Create(THashSHA2.TSHA2Version.SHA256); SetLength(Buffer,65536);
        repeat
          if (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
          ReadCount:=Stream.Read(Buffer[0],Length(Buffer));
          if ReadCount>0 then begin SetLength(Buffer,ReadCount); Hash.Update(Buffer); end;
        until ReadCount=0;
        PayloadHash:=Hash.HashAsString;
        TMonitor.Enter(CacheGuard);
        try
          if InputDigests.TryGetValue(Name,Digest) and (Digest.Readers>0) then
          begin
            Digest.Size:=Stream.Size; Digest.Hash:=PayloadHash;
            InputDigests.AddOrSetValue(Name,Digest);
          end;
        finally TMonitor.Exit(CacheGuard); end;
      end;
      // Dependency metadata proves origin; the payload hash also catches a
      // same-size replacement which left its old dependency sidecar intact.
      DependencyHash:=THashSHA2.Create(THashSHA2.TSHA2Version.SHA256); DependencyHash.Update(Dependency);
      Result:='prepared-input-v1|'+LowerCase(Name)+'|'+LowerCase(Original)+'|'+
        IntToStr(Stream.Size)+'|'+DependencyHash.HashAsString+'|'+PayloadHash;
    finally Stream.Free; end;
  except
    on E: EAbort do raise;
    on E: Exception do begin end; // Incomplete old metadata remains a miss.
  end;
end;

procedure RegisterBookCacheFile(const FileName, Source: string);
begin
  BookCachePath;
  TMonitor.Enter(CacheGuard);
  try
    if not ManagedFile(FileName) or not CacheFileExists(FileName) then Exit;
    TFile.WriteAllText(BookOutputPath(FileName+'.origin'),CachePathKey(Source),TEncoding.UTF8);
    System.SysUtils.DeleteFile(BookOutputPath(FileName+'.retire')); Touch(FileName); UpdateIndex(FileName,True);
    TrimBookCache(FileName);
  finally TMonitor.Exit(CacheGuard); end;
end;

procedure PinReaderCacheFile(const FileName: string);
begin
  TMonitor.Enter(CacheGuard);
  try if ManagedFile(FileName) then ReaderPins.AddOrSetValue(CachePathKey(FileName),GetTickCount64+30000);
  finally TMonitor.Exit(CacheGuard); end;
end;

constructor TBookCacheWrite.Create(const Source: string);
begin
  inherited Create; BookCachePath; FSource:=CachePathKey(Source);
  TMonitor.Enter(CacheGuard); try FValid:=not Closing; Writers.Add(Self); finally TMonitor.Exit(CacheGuard); end;
end;

destructor TBookCacheWrite.Destroy;
var Name: string;
begin
  TMonitor.Enter(CacheGuard);
  try
    Writers.Remove(Self);
    for Name in FPending do
    begin if ManagedFile(Name) then System.SysUtils.DeleteFile(BookOutputPath(Name)); RemoveIndex(Name); end;
  finally TMonitor.Exit(CacheGuard); end;
  inherited;
end;

function TBookCacheWrite.TemporaryName(const Destination: string; KeepExtension: Boolean): string;
begin
  // A short sibling keeps atomic publication on the same volume without
  // repeating the (possibly long) cache destination and stamp suffix.
  Result:=TPath.Combine(ExtractFileDir(Destination),BOOK_CACHE_FILE_PREFIX+'.pending-'+
    IntToStr(GetCurrentProcessId)+'-'+TGUID.NewGuid.ToString);
  if KeepExtension then Result:=Result+ExtractFileExt(Destination);
  Result:=BookOutputPath(Result);
  TMonitor.Enter(CacheGuard); try FPending:=FPending+[Result]; finally TMonitor.Exit(CacheGuard); end;
end;

procedure TBookCacheWrite.Publish(const Temporary: string; var Destination: string; const TemporaryStamp: string);
begin
  // The first scan must not be waited for while holding the publish lock.
  if not BookCacheIndexReady then RefreshBookCache(True);
  TMonitor.Enter(CacheGuard);
  try
    if not FValid or Closing then raise EAbort.Create('Подготовка отменена: кэш очищен или источник отключён.');
    Destination:=BookOutputPath(CurrentBookCacheFile(Destination)); ForceDirectories(ExtractFileDir(Destination));
    if not ManagedFile(Destination) then raise Exception.Create('Папка кэша недоступна.');
    if not MoveFileEx(PChar(BookOutputPath(Temporary)),PChar(Destination),MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
    if TemporaryStamp<>'' then
      if not MoveFileEx(PChar(BookOutputPath(TemporaryStamp)),PChar(BookOutputPath(Destination+'.source')),
        MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      begin System.SysUtils.DeleteFile(BookOutputPath(Destination+'.source')); RaiseLastOSError; end;
    RemoveIndex(Temporary); if TemporaryStamp<>'' then RemoveIndex(TemporaryStamp);
    RegisterBookCacheFile(Destination,FSource);
  finally TMonitor.Exit(CacheGuard); end;
end;

procedure ClearBookCache;
var List: TList<TCacheEntry>; Entry: TCacheEntry; Writer: TBookCacheWrite;
begin
  RefreshBookCache(True); TMonitor.Enter(CacheGuard);
  try
    Inc(CacheEpoch); Inc(CacheRevision); for Writer in Writers do Writer.FValid:=False;
    List:=AllEntries;
    try for Entry in List do
      if Entry.Temporary then begin if DeleteStalePending(Entry.Name) then RemoveIndex(Entry.Name); end
      else if not DeleteEntry(Entry.Name) then RetireEntry(Entry.Name);
    finally List.Free; end;
  finally TMonitor.Exit(CacheGuard); end;
end;

procedure RemoveBookCacheSource(const Root: string; const RetainedRoots: TArray<string>);
var List: TList<TCacheEntry>; Entry: TCacheEntry; Writer: TBookCacheWrite;
  function Needed(const Source: string): Boolean;
  var Retained: string;
  begin
    Result:=not WithinRoot(Source,Root);
    if not Result then for Retained in RetainedRoots do if WithinRoot(Source,Retained) then Exit(True);
  end;
begin
  if Root='' then Exit;
  RefreshBookCache(True); TMonitor.Enter(CacheGuard);
  try
    Inc(CacheEpoch); Inc(CacheRevision);
    for Writer in Writers do if not Needed(Writer.FSource) then Writer.FValid:=False;
    List:=AllEntries;
    try for Entry in List do
      if (Entry.Source<>'') and not Needed(Entry.Source) then
        if not DeleteEntry(Entry.Name) then RetireEntry(Entry.Name);
    finally List.Free; end;
  finally TMonitor.Exit(CacheGuard); end;
end;

function CurrentBookCacheFile(const FileName: string): string;
var OldRoot, BestRoot, Relative, Name: string;
begin
  Result:=FileName; Name:=CachePathKey(FileName);
  if not IsBookCacheName(ExtractFileName(Name)) then Exit;
  Result:=Name;
  TMonitor.Enter(CacheGuard);
  try
    BookCachePath; if WithinRoot(Name,SessionCachePath) then Exit;
    BestRoot:=''; for OldRoot in RootHistory.Keys do
      if WithinRoot(Name,OldRoot) and (Length(OldRoot)>Length(BestRoot)) then BestRoot:=OldRoot;
    if BestRoot<>'' then
    begin Relative:=Copy(Name,Length(IncludeTrailingPathDelimiter(BestRoot))+1,MaxInt);
      Result:=TPath.Combine(SessionCachePath,Relative); end;
  finally TMonitor.Exit(CacheGuard); end;
end;

function ExistingBookCacheFile(const FileName: string): string;
var Candidate, Relative, Root, Directory, Name: string;
  function Available(const Path: string; out Existing: string): Boolean;
  var Other: string;
  begin
    Existing:=Path; Result:=ManagedFile(Path) and CacheFileExists(Path);
    if Result then Exit;
    Other:=OtherCacheFileName(Path);
    if not SameFileName(Other,Path) and ManagedFile(Other) and CacheFileExists(Other) then
    begin
      Existing:=Other;
      if ExtractFileName(Other).StartsWith(LEGACY_CACHE_PREFIX,True) then
        ReaderPins.AddOrSetValue(CachePathKey(Other),GetTickCount64+30000);
      Result:=True;
    end;
  end;
begin
  TMonitor.Enter(CacheGuard);
  try
    Result:=CurrentBookCacheFile(FileName);
    if Result='' then Exit;
    BookCachePath;
    if not ManagedFile(Result) then Exit(BookOutputPath(Result));
    Directory:=ExtractFileDir(Result); Name:=CanonicalBookCacheName(ExtractFileName(Result));
    Result:=TPath.Combine(Directory,Name);
    if Available(Result,Candidate) then Exit(BookOutputPath(Candidate));
    if not SameFileName(FileName,Result) and Available(FileName,Candidate) then Exit(BookOutputPath(Candidate));
    if not WithinRoot(Result,SessionCachePath) then Exit(BookOutputPath(Result));
    Relative:=Copy(Result,Length(IncludeTrailingPathDelimiter(SessionCachePath))+1,MaxInt);
    for Root in PendingRoots do
      if Available(TPath.Combine(Root,Relative),Candidate) then Exit(BookOutputPath(Candidate));
    Result:=BookOutputPath(Result);
  finally TMonitor.Exit(CacheGuard); end;
end;

procedure TCacheMigration.Execute;
var List: TList<TCacheEntry>; Entry, TargetEntry: TCacheEntry; Root, Destination, Suffix: string;
  Pending: TArray<string>; Started, PinUntil, Epoch, Revision: UInt64;
  Remaining, PublishAllowed, PreferDestination: Boolean; I: Integer;
begin
  Started:=GetTickCount64;
  try
    RefreshBookCache(True); TMonitor.Enter(CacheGuard);
    try Revision:=CacheRevision; finally TMonitor.Exit(CacheGuard); end;
    repeat
      Remaining:=False; TMonitor.Enter(CacheGuard);
      try List:=AllEntries; Epoch:=CacheEpoch; finally TMonitor.Exit(CacheGuard); end;
      // Newest source data wins if recovery retained several previous roots.
      List.Sort(TComparer<TCacheEntry>.Construct(
        function(const A,B: TCacheEntry): Integer
        begin if A.Used>B.Used then Result:=-1 else if A.Used<B.Used then Result:=1 else Result:=0; end));
      try
        for Entry in List do
        begin
          if Terminated then Exit;
          PublishAllowed:=False; for Root in OldRoots do
            if WithinRoot(Entry.Name,Root) then begin PublishAllowed:=True; Break; end;
          if not PublishAllowed or Entry.Temporary then Continue;
          if Entry.Retired then
          begin TMonitor.Enter(CacheGuard); try if not DeleteEntry(Entry.Name) then Remaining:=True;
            finally TMonitor.Exit(CacheGuard); end; Continue; end;
          Destination:=TPath.Combine(NewRoot,Copy(Entry.Name,Length(IncludeTrailingPathDelimiter(Root))+1,MaxInt));
          TMonitor.Enter(CacheGuard);
          try PreferDestination:=CacheIndex.TryGetValue(Destination,TargetEntry) and
            (TargetEntry.WriteRevision>Revision);
          finally TMonitor.Exit(CacheGuard); end;
          if not PreferDestination then
          begin
            ForceDirectories(BookOutputPath(ExtractFileDir(Destination)));
            if not SafeFolder(NewRoot) or not SafeFolder(ExtractFileDir(Destination)) then
              raise Exception.Create('Папка кэша не должна быть ссылкой на другую папку.');
            Pending:=nil;
            try
              // Stage the whole entry before replacing an existing destination.
              for Suffix in ['','.origin','.source'] do
              begin
                if not CacheFileExists(Entry.Name+Suffix) then Continue;
                Pending:=Pending+[Destination+Suffix+'.pending-transfer-'+IntToStr(GetCurrentProcessId)];
                if not CopyFile(PChar(BookOutputPath(Entry.Name+Suffix)),
                  PChar(BookOutputPath(Pending[High(Pending)])),False) then RaiseLastOSError;
              end;
              TMonitor.Enter(CacheGuard);
              try
                PublishAllowed:=(Epoch=CacheEpoch) and CacheFileExists(Entry.Name) and not Entry.Retired;
                if CacheIndex.TryGetValue(Destination,TargetEntry) and (TargetEntry.WriteRevision>Revision) then PublishAllowed:=False;
                if PublishAllowed and not Terminated then
                begin
                  for I:=0 to High(Pending) do
                  begin
                    Suffix:=Copy(Pending[I],Length(Destination)+1,MaxInt);
                    Suffix:=Copy(Suffix,1,Pos('.pending-transfer-',Suffix)-1);
                    if not MoveFileEx(PChar(BookOutputPath(Pending[I])),PChar(BookOutputPath(Destination+Suffix)),
                      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
                    begin System.SysUtils.DeleteFile(BookOutputPath(Destination+'.source')); RaiseLastOSError; end;
                  end;
                  if not CacheFileExists(Entry.Name+'.source') then System.SysUtils.DeleteFile(BookOutputPath(Destination+'.source'));
                  if not CacheFileExists(Entry.Name+'.origin') then System.SysUtils.DeleteFile(BookOutputPath(Destination+'.origin'));
                  UpdateIndex(Destination,True);
                end;
              finally TMonitor.Exit(CacheGuard); end;
            finally for Suffix in Pending do System.SysUtils.DeleteFile(BookOutputPath(Suffix)); end;
          end;
          TMonitor.Enter(CacheGuard);
          try
            if (Epoch<>CacheEpoch) or not CacheFileExists(Destination) or
              (GetTickCount64-Started<30000) or
              (ReaderPins.TryGetValue(Entry.Name,PinUntil) and (GetTickCount64<PinUntil)) or
              not DeleteEntry(Entry.Name) then Remaining:=True;
          finally TMonitor.Exit(CacheGuard); end;
        end;
      finally List.Free; end;
      if not Remaining then Exit;
      Sleep(250);
    until Terminated;
  except on E: Exception do Error:=E.Message; end;
end;

procedure StartCacheMigration;
begin
  if Assigned(Migration) or (PendingRoots.Count=0) or Closing then Exit;
  Migration:=TCacheMigration.Create(True); Migration.OldRoots:=PendingRoots.ToArray;
  Migration.NewRoot:=SessionCachePath; Migration.FreeOnTerminate:=False; Migration.Start;
end;

function BookCacheMigrationBusy: Boolean;
begin
  BookCachePath; TMonitor.Enter(CacheGuard);
  try
    if Assigned(Migration) and Migration.Finished then
    begin
      Migration.WaitFor; LastMigrationError:=Migration.Error;
      if Migration.Terminated and (LastMigrationError='') then LastMigrationError:='Перенос остановлен. Можно продолжить или выбрать другую папку.';
      if (Migration.Error='') and not Migration.Terminated then
      begin
        for var Root in PendingRoots do
          if SameText(ExtractFileName(Root),LEGACY_CACHE_FOLDER) and SafeFolder(Root) then
          begin
            RemoveDir(BookOutputPath(TPath.Combine(Root,WEBP_READER_CACHE_FOLDER)));
            RemoveDir(BookOutputPath(Root));
          end;
        PendingRoots.Clear;
        if LegacyRoot<>'' then Settings.ReadDir:='';
        SavePendingRoots; Inc(CacheRevision);
      end;
      FreeAndNil(Migration);
    end;
    Result:=Assigned(Migration);
  finally TMonitor.Exit(CacheGuard); end;
end;

function BookCacheMigrationError: string;
begin TMonitor.Enter(CacheGuard); try Result:=LastMigrationError; finally TMonitor.Exit(CacheGuard); end; end;

function BookCacheMigrationPending: Boolean;
begin BookCacheMigrationBusy; TMonitor.Enter(CacheGuard);
  try Result:=PendingRoots.Count>0; finally TMonitor.Exit(CacheGuard); end; end;

procedure RetryBookCacheMigration;
begin
  if BookCacheMigrationBusy then Exit;
  TMonitor.Enter(CacheGuard); try LastMigrationError:=''; StartCacheMigration; finally TMonitor.Exit(CacheGuard); end;
end;

procedure StopBookCacheMigration;
begin TMonitor.Enter(CacheGuard); try if Assigned(Migration) then Migration.Terminate; finally TMonitor.Exit(CacheGuard); end; end;

procedure ChangeBookCacheDirectory(const Directory: string);
var OldRoot, NewRoot, Root: string; Handle: THandle; Probe: string;
begin
  OldRoot:=CachePathKey(BookCachePath);
  if Directory='' then NewRoot:=CachePathKey(TPath.Combine(Settings.DataPath,'BookCache'))
  else if SameFileName(CachePathKey(Directory),OldRoot) then NewRoot:=OldRoot
  else NewRoot:=TPath.Combine(CachePathKey(Directory),BOOK_CACHE_FOLDER);
  if SameFileName(OldRoot,NewRoot) then begin if not BookCacheMigrationBusy then RetryBookCacheMigration; Exit; end;
  if BookCacheMigrationBusy then raise Exception.Create('Дождитесь завершения переноса кэша или остановите его.');
  for Root in PendingRoots.ToArray+[OldRoot] do
    if WithinRoot(NewRoot,Root) or WithinRoot(Root,NewRoot) then
      raise Exception.Create('Новая папка кэша не должна быть вложена в прежнюю папку или содержать её.');
  ForceDirectories(BookOutputPath(NewRoot)); if not SafeFolder(NewRoot) then raise Exception.Create('Выберите обычную папку для кэша.');
  Probe:=TPath.Combine(NewRoot,BOOK_CACHE_FILE_PREFIX+'write-probe-'+TGUID.NewGuid.ToString);
  Handle:=CreateFile(PChar(BookOutputPath(Probe)),GENERIC_WRITE,0,nil,CREATE_NEW,
    FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_DELETE_ON_CLOSE,0);
  if Handle=INVALID_HANDLE_VALUE then RaiseLastOSError; CloseHandle(Handle);
  TMonitor.Enter(CacheGuard);
  try
    LastMigrationError:=''; SessionCachePath:=NewRoot; AddPendingRoot(OldRoot);
    RootHistory.Remove(NewRoot);
    for Root in PendingRoots do RootHistory.AddOrSetValue(Root,SessionCachePath);
    // Returning to a former root is safe; it is the destination, not a source.
    for Probe in PendingRoots.ToArray do if SameFileName(Probe,NewRoot) then PendingRoots.Remove(Probe);
    Settings.BookCacheDirectory:=Directory; SavePendingRoots; Inc(CacheRevision);
    StartCacheMigration; StartMaintenance;
  finally TMonitor.Exit(CacheGuard); end;
end;

procedure FinishBookCacheSession;
begin
  if Assigned(Migration) then begin Migration.Terminate; Migration.WaitFor; FreeAndNil(Migration); end;
  if Settings.ClearBookCacheOnExit then ClearBookCache else TrimBookCache;
end;

initialization
  CacheGuard:=TObject.Create; PendingRoots:=TList<string>.Create;
  RootHistory:=TDictionary<string,string>.Create(TIStringComparer.Ordinal);
  CacheIndex:=TDictionary<string,TCacheEntry>.Create(TIStringComparer.Ordinal);
  ReaderPins:=TDictionary<string,UInt64>.Create(TIStringComparer.Ordinal);
  Writers:=TList<TBookCacheWrite>.Create;
  InputDigests:=TDictionary<string,TCacheInputDigest>.Create(TIStringComparer.Ordinal);
finalization
  Closing:=True;
  if Assigned(Migration) then begin Migration.Terminate; Migration.WaitFor; Migration.Free; end;
  if Assigned(Maintenance) then begin Maintenance.Terminate; Maintenance.WaitFor; Maintenance.Free; end;
  InputDigests.Free; Writers.Free; CacheIndex.Free; PendingRoots.Free; RootHistory.Free; ReaderPins.Free; CacheGuard.Free;
end.
