(* ****************************************************************************
  MyHomeLib external runtime tool helper.

  The helper deliberately uses CreateProcess instead of a command shell.  This
  keeps archive and book names as data and avoids cmd.exe interpretation.
****************************************************************************** *)

unit unit_MHLExternalTools;

interface

uses
  System.Classes,
  System.SysUtils;

type
  EMHLExternalToolError = class(Exception);
  EMHLComponentRequired = class(EMHLExternalToolError)
  private
    FComponentID: string;
    FComponentIDs: TArray<string>;
  public
    constructor Create(const ID, Reason: string); overload;
    constructor Create(const IDs: TArray<string>; const Reason: string); overload;
    property ComponentID: string read FComponentID;
    property ComponentIDs: TArray<string> read FComponentIDs;
  end;

function FindExternalTool(const ToolName, ToolSubFolder: string): string;
function CanonicalRuntimeName(const Name: string): string;
function LegacyRuntimeName(const Name: string): string;
function RuntimeFilePath(const Path: string): string;
// Full 7-Zip supports the author installers as well as ordinary 7z books.
function FindFullSevenZip(const AppPath: string): string;
function QuoteCommandLineArgument(const Value: string): string;
procedure RunExternalToolToStream(const ToolPath: string;
  const Arguments: array of string; const Output: TStream;
  const IsCanceled: TFunc<Boolean> = nil; const PrefixBytes: Integer = 0;
  const ContainProcessTree: Boolean = False; const MemoryLimitBytes: NativeUInt = 0;
  const MergeErrorOutput: Boolean = False; const WorkingDirectory: string = '');

// Optional UI heartbeat, scoped to the thread that initiated the decoder.
threadvar MHLExternalToolHeartbeat: TProc;

implementation

uses
  Winapi.Windows,
  System.IOUtils, unit_ComponentUsage;

constructor EMHLComponentRequired.Create(const ID, Reason: string);
begin inherited Create(Reason); FComponentID:=ID; FComponentIDs:=TArray<string>.Create(ID); end;

constructor EMHLComponentRequired.Create(const IDs: TArray<string>; const Reason: string);
begin
  inherited Create(Reason); FComponentIDs:=Copy(IDs);
  if Length(IDs)>0 then FComponentID:=IDs[0];
end;

function QuoteCommandLineArgument(const Value: string): string;
var
  Ch: Char;
  I: Integer;
  BackslashCount: Integer;
begin
  Result := '"';
  BackslashCount := 0;
  for I := 1 to Length(Value) do
  begin
    Ch := Value[I];
    if Ch = '\' then
      Inc(BackslashCount)
    else
    begin
      if Ch = '"' then
      begin
        Result := Result + StringOfChar('\', BackslashCount * 2 + 1) + '"';
        BackslashCount := 0;
      end
      else
      begin
        if BackslashCount > 0 then
        begin
          Result := Result + StringOfChar('\', BackslashCount);
          BackslashCount := 0;
        end;
        Result := Result + Ch;
      end;
    end;
  end;

  // Backslashes immediately before the closing quote must be doubled.
  if BackslashCount > 0 then
    Result := Result + StringOfChar('\', BackslashCount * 2);
  Result := Result + '"';
end;

function FindOnPath(const ToolName: string): string;
var
  Buffer: array [0 .. 32767] of Char;
  FilePart: PChar;
  Required: DWORD;
begin
  Result := '';
  FilePart := nil;
  Required := SearchPath(nil, PChar(ToolName), nil, Length(Buffer), Buffer,
    FilePart);
  if (Required > 0) and (Required < DWORD(Length(Buffer))) then
    SetString(Result, Buffer, Required);
end;

function RenameRuntimePath(const Path: string; ToCanonical: Boolean): string;
const LegacyNames: array[0..18] of string = (
  'HomeLibLegacyDoc.exe', 'HomeLibLegacyDoc.exe.config', 'HomeLibLegacyDocRich.exe', 'HomeLibLegacy.dll',
  'HomeLibDjvu.exe', 'HomeLibDjvu-source', 'HomeLibDjvu.dpr', 'HomeLibDjvu.dproj',
  'HomeLibDoc.exe', 'HomeLibDoc-MIT.txt', 'HomeLibEpubPdf.exe',
  'HomeLibImages.exe', 'HomeLibImages.exe.config', 'HomeLibImages-MIT.txt', 'HomeLibPDF.exe',
  'HomeLibPDF-LICENSE.txt', 'HomeLibXps.exe', 'HomeLibXps.exe.config', 'HomeLibXps-MIT.txt');
  function RenamePart(const Value: string): string;
    function Convert(const Legacy: string): string;
    var Canonical: string;
    begin
      Canonical:='HomeLibre'+Copy(Legacy,8,MaxInt);
      if ToCanonical and SameText(Value,Legacy) then Exit(Canonical);
      if not ToCanonical and SameText(Value,Canonical) then Exit(Legacy);
      Result:='';
    end;
  begin
    if not Value.StartsWith('HomeLib',True) then Exit(Value);
    for var Legacy in LegacyNames do
    begin
      Result:=Convert(Legacy);
      if Result<>'' then Exit;
    end;
    Result:=Value;
  end;
var Start: Integer;
begin
  Result:=''; Start:=1;
  for var I:=1 to Length(Path) do
    if CharInSet(Path[I],['/','\']) then
    begin
      Result:=Result+RenamePart(Copy(Path,Start,I-Start))+Path[I];
      Start:=I+1;
    end;
  Result:=Result+RenamePart(Copy(Path,Start,MaxInt));
end;

function CanonicalRuntimeName(const Name: string): string;
begin Result:=RenameRuntimePath(Name,True); end;

function LegacyRuntimeName(const Name: string): string;
begin Result:=RenameRuntimePath(Name,False); end;

function RuntimeFilePath(const Path: string): string;
var Legacy: string;
begin
  Result:=CanonicalRuntimeName(Path);
  Legacy:=LegacyRuntimeName(Result);
  if (Legacy<>Result) and not FileExists(Result) and FileExists(Legacy) then Result:=Legacy;
end;

function FindExternalTool(const ToolName, ToolSubFolder: string): string;
var
  AppFolder: string;
  Candidate: string;
  ProgramFilesFolder, VariableName: string;
begin
  AppFolder := ExtractFilePath(ParamStr(0));

  Candidate := RuntimeFilePath(TPath.Combine(AppFolder,
    TPath.Combine('tools', TPath.Combine(ToolSubFolder, ToolName))));
  if FileExists(Candidate) then
    Exit(Candidate);

  Candidate := RuntimeFilePath(TPath.Combine(AppFolder, ToolName));
  if FileExists(Candidate) then
    Exit(Candidate);

  // Reuse an existing Windows installation even when it is absent from PATH.
  // ProgramW6432 also finds 64-bit 7-Zip from the 32-bit application.
  if SameText(ToolSubFolder, '7zip') then
  begin
    for VariableName in TArray<string>.Create('ProgramFiles','ProgramFiles(x86)','ProgramW6432') do
    begin
      ProgramFilesFolder:=GetEnvironmentVariable(VariableName);
      if ProgramFilesFolder='' then Continue;
      Candidate := TPath.Combine(ProgramFilesFolder,
        TPath.Combine('7-Zip', ToolName));
      if FileExists(Candidate) then
        Exit(Candidate);
    end;
  end;

  Result := FindOnPath(ToolName);
end;

function FindFullSevenZip(const AppPath: string): string;
var Folder, ToolFolder, Candidate: string;
begin
  Result:='';
  for Folder in TArray<string>.Create(
    TPath.Combine(AppPath,'tools\7zip'),AppPath,
    GetEnvironmentVariable('ProgramFiles'),GetEnvironmentVariable('ProgramFiles(x86)'),GetEnvironmentVariable('ProgramW6432')) do
  begin
    if Folder='' then Continue;
    ToolFolder:=Folder;
    if (Folder=GetEnvironmentVariable('ProgramFiles')) or
      (Folder=GetEnvironmentVariable('ProgramFiles(x86)')) or
      (Folder=GetEnvironmentVariable('ProgramW6432')) then ToolFolder:=TPath.Combine(Folder,'7-Zip');
    Candidate:=TPath.Combine(ToolFolder,'7zz.exe');
    if FileExists(Candidate) then Exit(Candidate);
    Candidate:=TPath.Combine(ToolFolder,'7z.exe');
    if FileExists(Candidate) and FileExists(TPath.Combine(ToolFolder,'7z.dll')) then Exit(Candidate);
  end;
  Candidate:=FindOnPath('7zz.exe'); if Candidate<>'' then Exit(Candidate);
  Candidate:=FindOnPath('7z.exe');
  if (Candidate<>'') and FileExists(TPath.Combine(ExtractFilePath(Candidate),'7z.dll')) then Result:=Candidate;
end;

procedure RunExternalToolToStream(const ToolPath: string;
  const Arguments: array of string; const Output: TStream;
  const IsCanceled: TFunc<Boolean>; const PrefixBytes: Integer;
  const ContainProcessTree: Boolean; const MemoryLimitBytes: NativeUInt;
  const MergeErrorOutput: Boolean; const WorkingDirectory: string);
const
  BUFFER_SIZE = 64 * 1024;
var
  Buffer: array [0 .. BUFFER_SIZE - 1] of Byte;
  BytesRead: DWORD; ReadCount: DWORD;
  BytesAvailable: DWORD;
  ProcessFinished: Boolean;
  ProcessExited: Boolean;
  CommandLine, Directory: string;
  ExitCode: Cardinal;
  I: Integer;
  NullInput: THandle;
  NullError: THandle;
  PipeRead: THandle;
  PipeWrite: THandle;
  ProcessInfo: TProcessInformation;
  Security: TSecurityAttributes;
  StartInfo: TStartupInfo;
  Job: THandle;
  JobLimits: JOBOBJECT_EXTENDED_LIMIT_INFORMATION;
  CreationFlags: DWORD;
begin
  if not FileExists(ToolPath) then
    raise EMHLExternalToolError.CreateFmt(
      'Не найден вспомогательный файл "%s".', [ToolPath]);
  if not Assigned(Output) then
    raise EArgumentNilException.Create('Output');
  if (MemoryLimitBytes<>0) and not ContainProcessTree then
    raise EArgumentException.Create('A memory limit requires a contained process.');

  FillChar(Security, SizeOf(Security), 0);
  Security.nLength := SizeOf(Security);
  Security.bInheritHandle := True;
  // A small default pipe repeatedly blocks the decoder while the caller waits
  // for the next poll. Match the read buffer so full-book extraction can stream.
  if not CreatePipe(PipeRead, PipeWrite, @Security, BUFFER_SIZE) then
    RaiseLastOSError;
  try
    if not SetHandleInformation(PipeRead, HANDLE_FLAG_INHERIT, 0) then
      RaiseLastOSError;

    NullInput := CreateFile('NUL', GENERIC_READ,
      FILE_SHARE_READ or FILE_SHARE_WRITE, @Security, OPEN_EXISTING, 0, 0);
    if NullInput = INVALID_HANDLE_VALUE then
      RaiseLastOSError;
    try
      NullError := CreateFile('NUL', GENERIC_WRITE,
        FILE_SHARE_READ or FILE_SHARE_WRITE, @Security, OPEN_EXISTING, 0, 0);
      if NullError = INVALID_HANDLE_VALUE then
        RaiseLastOSError;
      try
        FillChar(StartInfo, SizeOf(StartInfo), 0);
        StartInfo.cb := SizeOf(StartInfo);
        StartInfo.dwFlags := STARTF_USESHOWWINDOW or STARTF_USESTDHANDLES;
        StartInfo.wShowWindow := SW_HIDE;
        StartInfo.hStdInput := NullInput;
        StartInfo.hStdOutput := PipeWrite;
        StartInfo.hStdError := NullError;
        if MergeErrorOutput then StartInfo.hStdError := PipeWrite;

        CommandLine := QuoteCommandLineArgument(ToolPath);
        for I := Low(Arguments) to High(Arguments) do
          CommandLine := CommandLine + ' ' +
            QuoteCommandLineArgument(Arguments[I]);
        UniqueString(CommandLine);
        Directory:=WorkingDirectory;
        if Directory='' then Directory:=ExtractFilePath(ToolPath);

        Job := 0;
        CreationFlags := CREATE_NO_WINDOW or NORMAL_PRIORITY_CLASS;
        if ContainProcessTree then
        begin
          Job := CreateJobObject(nil,nil);
          if Job = 0 then RaiseLastOSError;
          FillChar(JobLimits,SizeOf(JobLimits),0);
          JobLimits.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
          if MemoryLimitBytes<>0 then
          begin
            JobLimits.BasicLimitInformation.LimitFlags:=JobLimits.BasicLimitInformation.LimitFlags or JOB_OBJECT_LIMIT_PROCESS_MEMORY;
            JobLimits.ProcessMemoryLimit:=MemoryLimitBytes;
          end;
          if not SetInformationJobObject(Job,JobObjectExtendedLimitInformation,@JobLimits,SizeOf(JobLimits)) then
          begin CloseHandle(Job); RaiseLastOSError; end;
          CreationFlags := CreationFlags or CREATE_SUSPENDED;
        end;
        try
        FillChar(ProcessInfo, SizeOf(ProcessInfo), 0);
        if not CreateProcess(PChar(ToolPath), PChar(CommandLine), nil, nil,
          True, CreationFlags, nil,
          PChar(Directory), StartInfo, ProcessInfo) then
          RaiseLastOSError;

        CloseHandle(PipeWrite);
        PipeWrite := 0;
        ProcessFinished := False;
        ProcessExited := False;
        try
          if ContainProcessTree then
          begin
            if not AssignProcessToJobObject(Job,ProcessInfo.hProcess) then RaiseLastOSError;
            if ResumeThread(ProcessInfo.hThread) = DWORD(-1) then RaiseLastOSError;
          end;
          RecordComponentToolUse(ToolPath,Arguments);
          Output.Position := 0;
          Output.Size := 0;
          while True do
          begin
            if Assigned(MHLExternalToolHeartbeat) then MHLExternalToolHeartbeat();
            if Assigned(IsCanceled) and IsCanceled() then
              raise EAbort.Create('Operation canceled');
            if not PeekNamedPipe(PipeRead, nil, 0, nil, @BytesAvailable, nil) then
            begin
              if GetLastError = ERROR_BROKEN_PIPE then
                Break;
              RaiseLastOSError;
            end;
            if BytesAvailable > 0 then
            begin
              ReadCount := SizeOf(Buffer);
              if (PrefixBytes > 0) and (PrefixBytes - Output.Size < ReadCount) then
                ReadCount := PrefixBytes - Output.Size;
              if not ReadFile(PipeRead, Buffer[0], ReadCount, BytesRead, nil) then
                RaiseLastOSError;
              if BytesRead > 0 then
                Output.WriteBuffer(Buffer[0], BytesRead);
              if (PrefixBytes > 0) and (Output.Size >= PrefixBytes) then
              begin
                // Intentionally bounded metadata preview, never a complete
                // extraction or a CRC-verified book used by the reader/editor.
                Output.Position := 0; Exit;
              end;
            end
            else if ProcessExited then
              Break;
            if BytesAvailable = 0 then
              ProcessExited := WaitForSingleObject(ProcessInfo.hProcess, 1) = WAIT_OBJECT_0;
          end;

          while not ProcessExited do
          begin
            case WaitForSingleObject(ProcessInfo.hProcess,25) of
              WAIT_OBJECT_0: ProcessExited:=True;
              WAIT_FAILED: RaiseLastOSError;
            end;
            if Assigned(MHLExternalToolHeartbeat) then MHLExternalToolHeartbeat();
            if Assigned(IsCanceled) and IsCanceled() then Abort;
          end;
          ProcessFinished := True;
          if not GetExitCodeProcess(ProcessInfo.hProcess, ExitCode) then
            RaiseLastOSError;
          if ExitCode <> 0 then
            raise EMHLExternalToolError.CreateFmt(
              'Вспомогательная программа "%s" завершилась с ошибкой %d.',
              [ExtractFileName(ToolPath), ExitCode]);
          Output.Position := 0;
        finally
          if not ProcessFinished then
          begin
            TerminateProcess(ProcessInfo.hProcess, ERROR_CANCELLED);
            WaitForSingleObject(ProcessInfo.hProcess, INFINITE);
          end;
          CloseHandle(ProcessInfo.hThread);
          CloseHandle(ProcessInfo.hProcess);
        end;
        finally
          if Job <> 0 then CloseHandle(Job);
        end;
      finally
        CloseHandle(NullError);
      end;
    finally
      CloseHandle(NullInput);
    end;
  finally
    if PipeWrite <> 0 then
      CloseHandle(PipeWrite);
    CloseHandle(PipeRead);
  end;
end;

end.
