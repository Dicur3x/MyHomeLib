unit unit_ExternalBookConverters;

interface

uses System.Classes, System.SysUtils;

type
  TExternalBookConverter = record
    ID, Name, Executable, Arguments, InputExtensions, OutputExtension: string;
  end;
  PExternalBookConverter = ^TExternalBookConverter;
  TExternalBookConverters = TArray<TExternalBookConverter>;

const EXTERNAL_BOOK_DEFAULT_ARGUMENTS = '{input} {output}';
  EXTERNAL_BOOK_CONVERTER_LIMIT = 128;

function LoadExternalBookConverters(const FileName: string; out Revision: string): TExternalBookConverters;
procedure SaveExternalBookConverters(const FileName, Revision: string; const Profiles: TExternalBookConverters);
procedure NormalizeExternalBookConverter(var Profile: TExternalBookConverter);
function ExternalBookArguments(const Template, Source, Target: string): TArray<string>;
procedure RemoveExternalBookWorkspace(const Folder: string);
procedure RunExternalBookConversion(const Profile: TExternalBookConverter; Input: TStream;
  const SourceExtension, BookName, WorkFolder, TargetFile, ProtectedSource: string;
  OverwriteExisting: Boolean; const IsCanceled: TFunc<Boolean>);

implementation

uses System.IOUtils, System.JSON, System.RegularExpressions, System.StrUtils, System.Math,
  Winapi.Windows, Winapi.ShellAPI, unit_AtomicIniFile, unit_FileMutex, unit_BookOutput,
  unit_BookConversion, unit_ReaderFormats, unit_MHLExternalTools;

type
  TArgumentPointers = array[0..4096] of PWideChar;
  PArgumentPointers = ^TArgumentPointers;

  TConverterLog = class(TMemoryStream)
    function Write(const Buffer; Count: Longint): Longint; override;
    function Details: string;
  end;

function TConverterLog.Write(const Buffer; Count: Longint): Longint;
var Kept: Longint;
begin
  Kept:=Min(Count,4096-Integer(Size));
  if Kept>0 then inherited Write(Buffer,Kept);
  Result:=Count;
end;

function TConverterLog.Details: string;
var Data: TBytes;
begin
  SetLength(Data,Size);
  Position:=0;
  if Size>0 then ReadBuffer(Data[0],Length(Data));
  Result:=Trim(TEncoding.UTF8.GetString(Data).Replace(#0,''));
end;

function ExternalBookArguments(const Template, Source, Target: string): TArray<string>;
var Count, Index, Start: Integer; HasSource, HasTarget: Boolean; Args: PPWideChar;
  Argument, Expanded: string; Placeholders: TRegEx;
begin
  if (Length(Template)>4096) or TRegEx.IsMatch(Template,'[\x00-\x1F]') then
    raise EArgumentException.Create('Параметры должны быть записаны в одну строку.');
  // Parse the template before substituting file names. CreateProcess receives
  // an argv array quoted by the shared runner and never interprets shell syntax.
  Args:=CommandLineToArgvW(PChar('converter '+Template),Count);
  if Args=nil then RaiseLastOSError;
  try
    HasSource:=False; HasTarget:=False;
    Placeholders:=TRegEx.Create('\{(input|output)\}');
    SetLength(Result,Count-1);
    for Index:=1 to Count-1 do
    begin
      Argument:=PArgumentPointers(Args)^[Index]; Expanded:=''; Start:=1;
      for var Match in Placeholders.Matches(Argument) do
      begin
        Expanded:=Expanded+Copy(Argument,Start,Match.Index-Start);
        if Match.Value='{input}' then begin HasSource:=True; Expanded:=Expanded+Source; end
        else begin HasTarget:=True; Expanded:=Expanded+Target; end;
        Start:=Match.Index+Match.Length;
      end;
      Result[Index-1]:=Expanded+Copy(Argument,Start,MaxInt);
    end;
    if not (HasSource and HasTarget) then
      raise EArgumentException.Create('В параметрах нужны {input} для исходника и {output} для результата.');
  finally LocalFree(HLOCAL(Args)); end;
end;

function BookExtension(const Value: string): string;
begin
  Result:=LowerCase(Trim(Value)).TrimLeft(['.']);
  if not TRegEx.IsMatch(Result,'^[a-z0-9]{1,16}(?:\.[a-z0-9]{1,16})?$') then
    raise EArgumentException.Create('Укажите расширение файла, например epub или kepub.epub.');
  Result:='.'+Result;
end;

procedure NormalizeExternalBookConverter(var Profile: TExternalBookConverter);
var Extensions: TArray<string>;
begin
  Profile.Name:=Trim(Profile.Name);
  if (Profile.Name='') or (Length(Profile.Name)>100) or TRegEx.IsMatch(Profile.Name,'[\x00-\x1F]') then
    raise EArgumentException.Create('Укажите короткое название конвертера.');
  Profile.Executable:=Trim(Profile.Executable);
  if not TPath.HasValidPathChars(Profile.Executable,False) or
    not TPath.IsPathRooted(Profile.Executable) or (Length(TPath.GetPathRoot(Profile.Executable))<=2) or
    not SameText(ExtractFileExt(Profile.Executable),'.exe') then
    raise EArgumentException.Create('Укажите полный путь к программе (.exe).');
  Profile.Executable:=TPath.GetFullPath(Profile.Executable);
  Profile.Arguments:=Trim(Profile.Arguments);
  ExternalBookArguments(Profile.Arguments,'input','output');
  Profile.OutputExtension:=BookExtension(Profile.OutputExtension);
  Extensions:=nil;
  for var Value in Profile.InputExtensions.Split([',',';',' '],TStringSplitOptions.ExcludeEmpty) do
  begin
    var Extension:=BookExtension(Value);
    if IndexText(Extension,Extensions)<0 then Extensions:=Extensions+[Extension];
  end;
  Profile.InputExtensions:=string.Join(',',Extensions);
end;

function ReadConverterConfig(const FileName: string): string;
var Path: string;
begin
  Result:='';
  Path:=BookOutputPath(FileName);
  if not FileExists(Path) then Exit;
  if TFile.GetSize(Path)>1024*1024 then raise EReadError.Create('Список конвертеров слишком велик.');
  Result:=TFile.ReadAllText(Path,TEncoding.UTF8);
end;

function LoadExternalBookConverters(const FileName: string; out Revision: string): TExternalBookConverters;
var Root: TJSONValue; Profile: TExternalBookConverter;
begin
  Result:=nil; Revision:=ReadConverterConfig(FileName);
  if Revision='' then Exit;
  Root:=TJSONObject.ParseJSONValue(Revision);
  try
    if not (Root is TJSONArray) or (TJSONArray(Root).Count>EXTERNAL_BOOK_CONVERTER_LIMIT) then
      raise EReadError.Create('Не удалось прочитать список внешних конвертеров.');
    for var Item in TJSONArray(Root) do
    begin
      if not (Item is TJSONObject) then raise EReadError.Create('Не удалось прочитать профиль конвертера.');
      Profile.ID:=Item.GetValue<string>('id');
      if not TRegEx.IsMatch(Profile.ID,'^\{[0-9A-Fa-f-]{36}\}$') then
        raise EReadError.Create('В списке есть профиль с неверным идентификатором.');
      for var Existing in Result do
        if SameText(Existing.ID,Profile.ID) then raise EReadError.Create('В списке повторяется профиль конвертера.');
      Profile.Name:=Item.GetValue<string>('name');
      Profile.Executable:=Item.GetValue<string>('exe');
      Profile.Arguments:=Item.GetValue<string>('arguments');
      Profile.InputExtensions:=Item.GetValue<string>('inputs','');
      Profile.OutputExtension:=Item.GetValue<string>('output');
      NormalizeExternalBookConverter(Profile);
      Result:=Result+[Profile];
    end;
  finally Root.Free; end;
end;

procedure SaveExternalBookConverters(const FileName, Revision: string; const Profiles: TExternalBookConverters);
var Lock: TFileMutex; Data: TJSONArray;
begin
  if not ForceDirectories(BookOutputPath(ExtractFilePath(FileName))) then RaiseLastOSError;
  Lock:=TFileMutex.Create(FileName);
  try
    if not Lock.TryAcquire or (Revision<>ReadConverterConfig(FileName)) then
      raise EWriteError.Create('Список конвертеров изменён в другом окне. Откройте настройки заново.');
    Data:=TJSONArray.Create;
    try
      for var Profile in Profiles do
      begin
        var Item:=TJSONObject.Create; Data.AddElement(Item);
        Item.AddPair('id',Profile.ID); Item.AddPair('name',Profile.Name);
        Item.AddPair('exe',Profile.Executable); Item.AddPair('arguments',Profile.Arguments);
        Item.AddPair('inputs',Profile.InputExtensions); Item.AddPair('output',Profile.OutputExtension);
      end;
      SaveGeneratedTextAtomically(FileName,procedure(Writer: TStreamWriter) begin Writer.Write(Data.ToJSON); end);
    finally Data.Free; end;
  finally Lock.Free; end;
end;

procedure RemoveExternalBookWorkspace(const Folder: string);
var Path: string; Attributes: DWORD;
begin
  Path:=BookOutputPath(Folder);
  Attributes:=GetFileAttributes(PChar(Path));
  if Attributes=INVALID_FILE_ATTRIBUTES then Exit;
  if (Attributes and FILE_ATTRIBUTE_DIRECTORY)=0 then
    Winapi.Windows.DeleteFile(PChar(Path))
  else
  begin
    // A converter may create side files. Delete directory links themselves,
    // without traversing anything outside the allocated export workspace.
    if (Attributes and FILE_ATTRIBUTE_REPARSE_POINT)=0 then
      for var Entry in TDirectory.GetFileSystemEntries(Path) do RemoveExternalBookWorkspace(Entry);
    Winapi.Windows.RemoveDirectory(PChar(Path));
  end;
end;

procedure RunExternalBookConversion(const Profile: TExternalBookConverter; Input: TStream;
  const SourceExtension, BookName, WorkFolder, TargetFile, ProtectedSource: string;
  OverwriteExisting: Boolean; const IsCanceled: TFunc<Boolean>);
var Source, SourceFolder, OutputFile, Stage, Actual, Extension, Name: string;
  Log: TConverterLog; Output: TFileStream; SavedPosition: Int64;

  procedure CheckCanceled;
  begin if Assigned(IsCanceled) and IsCanceled() then Abort; end;

  procedure CopyBookBytes(FromStream: TStream; const Destination: string);
  var FileStream: TFileStream; Buffer: TBytes; Count: Integer;
  begin
    FileStream:=TFileStream.Create(BookOutputPath(Destination),fmCreate or fmShareExclusive);
    try
      SetLength(Buffer,256*1024);
      repeat
        CheckCanceled;
        Count:=FromStream.Read(Buffer[0],Length(Buffer));
        if Count=0 then Break;
        FileStream.WriteBuffer(Buffer[0],Count);
      until False;
      if FileStream.Size=0 then raise EReadError.Create('Файл книги пуст.');
      if not FlushFileBuffers(FileStream.Handle) then RaiseLastOSError;
    finally FileStream.Free; end;
  end;

begin
  CheckCanceled;
  Extension:=BookExtension(SourceExtension);
  if (Profile.InputExtensions<>'') and (IndexText(Extension,Profile.InputExtensions.Split([',']))<0) then
    raise EArgumentException.CreateFmt('Конвертер «%s» не настроен для файлов %s.',[Profile.Name,UpperCase(Extension.TrimLeft(['.']))]);
  if not FileExists(Profile.Executable) then
    raise EFileNotFoundException.CreateFmt('Конвертер «%s» не найден. Проверьте путь в «Внешние конвертеры…».',[Profile.Name]);
  SourceFolder:=TPath.Combine(WorkFolder,'source');
  if not ForceDirectories(BookOutputPath(SourceFolder)) then RaiseLastOSError;
  Name:=Trim(TRegEx.Replace(BookName,'[<>:"/\\|?*\x00-\x1F]','_')).TrimRight(['.',' ']);
  if Name='' then Name:='book';
  if TRegEx.IsMatch(Name,'^(con|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³])(?:\.|$)',[roIgnoreCase]) then Name:='_'+Name;
  Source:=TPath.Combine(SourceFolder,BookOutputName(Name,Extension,0)+Extension);
  OutputFile:=TPath.Combine(WorkFolder,'result'+Profile.OutputExtension);
  SavedPosition:=Input.Position;
  try
    Input.Position:=0;
    CopyBookBytes(Input,Source);
  finally Input.Position:=SavedPosition; end;
  Log:=TConverterLog.Create;
  try
    try
      RunExternalToolToStream(Profile.Executable,ExternalBookArguments(Profile.Arguments,Source,OutputFile),
        Log,IsCanceled,0,True,0,True,WorkFolder);
    except
      on E: EMHLExternalToolError do
      begin
        var Details:=Log.Details;
        if Details<>'' then raise EMHLExternalToolError.Create(E.Message+sLineBreak+Details);
        raise;
      end;
    end;
  finally Log.Free; end;
  CheckCanceled;
  for var Folder in [WorkFolder,ExtractFileDir(WorkFolder)] do
    if (GetFileAttributes(PChar(BookOutputPath(Folder))) and
      (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT))<>FILE_ATTRIBUTE_DIRECTORY then
      raise EReadError.Create('Конвертер изменил временную папку сохранения.');
  var Attributes:=GetFileAttributes(PChar(BookOutputPath(OutputFile)));
  if (Attributes=INVALID_FILE_ATTRIBUTES) or
    ((Attributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT))<>0) then
    raise EReadError.Create('Конвертер не создал выходной файл.');
  Output:=TFileStream.Create(BookOutputPath(OutputFile),fmOpenRead or fmShareDenyWrite);
  Stage:='';
  try
    if Output.Size=0 then raise EReadError.Create('Конвертер создал пустой файл.');
    Extension:=LowerCase(ExtractFileExt(OutputFile));
    if (Extension='.epub') or (Extension='.fb2') then
    begin
      if (DetectReaderExtension(OutputFile)<>Extension) or BookCopyNeedsRecovery(Extension,Output,IsCanceled) then
        raise EReadError.CreateFmt('Полученный файл %s повреждён или имеет другой формат.',[UpperCase(Extension)]);
    end
    else if IndexText(Extension,['.pdf','.docx','.odt','.rtf','.mobi','.azw3'])>=0 then
    begin
      Actual:=DetectReaderExtension(OutputFile);
      if (Actual<>Extension) and not ((Extension='.azw3') and (Actual='.mobi')) then
        raise EReadError.CreateFmt('Конвертер не создал файл в формате %s.',[UpperCase(Extension)]);
    end;
    Output.Position:=0;
    Stage:=CreateBookOutputStage(TargetFile);
    CopyBookBytes(Output,Stage);
    CheckCanceled;
    PublishBookOutput(Stage,TargetFile,OverwriteExisting,ProtectedSource);
    Stage:='';
  finally
    Output.Free;
    DeleteBookOutputStage(Stage);
  end;
end;

end.
