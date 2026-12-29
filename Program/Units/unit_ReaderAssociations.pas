unit unit_ReaderAssociations;

interface

uses System.SysUtils;

type TReaderAssociationGroup = (ragBooks,ragDocuments,ragImages,ragArchives);
  TReaderAssociationGroups = set of TReaderAssociationGroup;
  TReaderAssociationRemoval = (rarNone,rarRemoved,rarDefaultKept);

function ReaderAssociationExtensions(Groups:TReaderAssociationGroups):TArray<string>;
function RegisteredReaderAssociationGroups(const SoftwareRoot:string = 'Software'):TReaderAssociationGroups;
procedure RegisterReaderAssociations(const ExeFile:string; Groups:TReaderAssociationGroups;
  const SoftwareRoot:string = 'Software');
function UnregisterReaderAssociations(const ExeFile:string;
  const SoftwareRoot:string = 'Software'):TReaderAssociationRemoval;
function ReaderAssociationsRegistered(const ExeFile:string;
  const SoftwareRoot:string = 'Software'):Boolean;
function ReaderDefaultAppsURI:string;
function ReaderContextMenuRegistered(const ExeFile:string; const SoftwareRoot:string = 'Software'):Boolean;
procedure ConfigureReaderContextMenu(const ExeFile:string; Enabled:Boolean; const SoftwareRoot:string = 'Software');

implementation

uses Winapi.Windows, System.Win.Registry, System.IOUtils, System.Classes, Winapi.ShlObj;

const ReaderApp = 'HomeLibre.Reader';
  ReaderProgID = 'HomeLibre.Reader.Document';
  ReaderKey = '\HomeLibre\ReaderAssociations';
  ComicContextKeys: array[0..1] of string = (
    '\Classes\Directory\shell\HomeLibre.Reader.OpenComic',
    '\Classes\SystemFileAssociations\.zip\shell\HomeLibre.Reader.OpenComic');

function ReaderAssociationExtensions(Groups:TReaderAssociationGroups):TArray<string>;
var Text:string;
begin
  Text:='';
  if ragBooks in Groups then Text:=Text+'fb2|fb3|epub|pdf|djvu|djv|dju|djm|djvm|mobi|azw|azw3|prc|kfx|azw8|cbz|cbr|cb7|sm|'+
    'chm|lit|lrf|pdb|ibk|rgo|jutoh|pages|cr3|b1|tcr|rb|abw|sxw|ha|';
  if ragDocuments in Groups then Text:=Text+'txt|faq|wri|rtf|md|markdown|html|htm|shtml|xhtml|mht|mhtml|'+
    'docx|odt|doc|dot|docm|dotx|dotm|ott|wps|wpd|ppt|pptx|pptm|pps|ppsx|ppsm|pot|potx|potm|odp|otp|'+
    'xls|xlt|xlsx|xlsm|xltx|xltm|ods|ots|xps|oxps|';
  if ragImages in Groups then Text:=Text+'jpg|jpeg|png|gif|bmp|webp|tif|tiff|';
  if ragArchives in Groups then Text:=Text+'zip|fbz|7z|7zip|rar|tar|gz|gzip|tgz|bz2|xz|cab|apk|';
  if Text='' then Exit(nil);
  Result:=Text.TrimRight(['|']).Split(['|']);
  for var I:=0 to High(Result) do Result[I]:='.'+Result[I];
end;

function ReaderDefaultAppsURI:string;
begin Result:='ms-settings:defaultapps?registeredAppUser=HomeLibre.Reader'; end;

function RegistrationPath(const Root:string):string;
begin
  if (Root='') or Root.StartsWith('\') or Root.Contains('..') then
    raise EArgumentException.Create('Некорректный раздел регистрации читалки.');
  Result:=Root+ReaderKey;
end;

function ReadValue(Registry:TRegistry; const Key,Name:string):string;
var Access: LongWord;
begin
  Result:='';
  Access:=Registry.Access;
  try
    if Registry.OpenKeyReadOnly(Key) then
    try
      if Registry.ValueExists(Name) and (Registry.GetDataType(Name) in [rdString,rdExpandString]) then
        Result:=Registry.ReadString(Name);
    finally Registry.CloseKey; end;
  finally Registry.Access:=Access; end;
end;

procedure WriteValue(Registry:TRegistry; const Key,Name,Value:string);
begin
  if not Registry.OpenKey(Key,True) then raise ERegistryException.Create('Не удалось зарегистрировать читалку для этого пользователя Windows.');
  try Registry.WriteString(Name,Value); finally Registry.CloseKey; end;
end;

function OwnPath(Registry:TRegistry; const Key,ExeFile:string):Boolean;
begin Result:=SameText(ReadValue(Registry,Key,'ReaderPath'),TPath.GetFullPath(ExeFile)); end;

function ReadableCommand(const Path:string):string;
begin Result:='"'+Path+'" "%1"'; end;

function RegisteredReaderAssociationGroups(const SoftwareRoot:string):TReaderAssociationGroups;
var Registry:TRegistry; Key:string;
begin
  Result:=[];
  Key:=RegistrationPath(SoftwareRoot)+'\Capabilities\FileAssociations';
  Registry:=TRegistry.Create(KEY_READ or KEY_WOW64_64KEY);
  try
    Registry.RootKey:=HKEY_CURRENT_USER;
    if Registry.OpenKeyReadOnly(Key) then
    try
      for var Group:=Low(TReaderAssociationGroup) to High(TReaderAssociationGroup) do
        for var Ext in ReaderAssociationExtensions([Group]) do
          if Registry.ValueExists(Ext) and (Registry.GetDataType(Ext) in [rdString,rdExpandString]) and
            SameText(Registry.ReadString(Ext),ReaderProgID) then
          begin
            Include(Result,Group);
            Break;
          end;
    finally Registry.CloseKey; end;
  finally Registry.Free; end;
end;

function ReaderAssociationsRegistered(const ExeFile,SoftwareRoot:string):Boolean;
var Registry:TRegistry;
begin
  Registry:=TRegistry.Create(KEY_READ or KEY_WOW64_64KEY);
  try
    Registry.RootKey:=HKEY_CURRENT_USER;
    Result:=OwnPath(Registry,RegistrationPath(SoftwareRoot),ExeFile);
  finally Registry.Free; end;
end;

procedure DeleteOwnedTree(Registry:TRegistry; const Key:string);
var Children:TStringList;
begin
  Children:=TStringList.Create;
  try
    if Registry.OpenKey(Key,False) then
    begin
      try Registry.GetKeyNames(Children); finally Registry.CloseKey; end;
      for var Child in Children do DeleteOwnedTree(Registry,Key+'\'+Child);
    end;
    if Registry.KeyExists(Key) and not Registry.DeleteKey(Key) then
      raise ERegistryException.Create('Не удалось удалить регистрацию читалки.');
  finally Children.Free; end;
end;

function UnregisterReaderAssociations(const ExeFile,SoftwareRoot:string):TReaderAssociationRemoval;
var Registry:TRegistry; Root,ProgramKey,ClassRoot,Applications,Path,Command,Choice:string;
begin
  Root:=RegistrationPath(SoftwareRoot);
  Registry:=TRegistry.Create(KEY_READ or KEY_WRITE or KEY_WOW64_64KEY);
  try
    Registry.RootKey:=HKEY_CURRENT_USER;
    if not OwnPath(Registry,Root,ExeFile) then Exit(rarNone);
    ClassRoot:=SoftwareRoot+'\Classes\'; ProgramKey:=ClassRoot+ReaderProgID;
    Path:=TPath.GetFullPath(ExeFile);
    Command:=ReadValue(Registry,ProgramKey+'\shell\open\command','');
    if (Command<>'') and (Command<>ReadableCommand(Path)) then
      raise ERegistryException.Create('Команда открытия была изменена. Регистрация сохранена.');
    Result:=rarRemoved;
    for var Ext in ReaderAssociationExtensions([ragBooks,ragDocuments,ragImages,ragArchives]) do
    begin
      Choice:=ReadValue(Registry,SoftwareRoot+'\Microsoft\Windows\CurrentVersion\Explorer\FileExts\'+Ext+'\UserChoice','ProgId');
      if (Choice='') then Choice:=ReadValue(Registry,ClassRoot+Ext,'');
      if SameText(Choice,ReaderProgID) then Result:=rarDefaultKept;
      if Registry.OpenKey(ClassRoot+Ext+'\OpenWithProgids',False) then
      try Registry.DeleteValue(ReaderProgID); finally Registry.CloseKey; end;
    end;
    // Keep serving the existing Windows default until the user chooses another.
    if Result=rarDefaultKept then
    begin
      if Command='' then WriteValue(Registry,ProgramKey+'\shell\open\command','',ReadableCommand(Path));
    end
    else DeleteOwnedTree(Registry,ProgramKey);
    Applications:=SoftwareRoot+'\RegisteredApplications';
    if SameText(ReadValue(Registry,Applications,ReaderApp),Root+'\Capabilities') and
      Registry.OpenKey(Applications,False) then
    try Registry.DeleteValue(ReaderApp); finally Registry.CloseKey; end;
    DeleteOwnedTree(Registry,Root);
  finally Registry.Free; end;
  if SoftwareRoot='Software' then SHChangeNotify(SHCNE_ASSOCCHANGED,SHCNF_IDLIST,nil,nil);
end;

function ReaderContextCommand(const Path:string):string;
begin Result:='"'+Path+'" --open="%1"'; end;

function ReaderContextMenuRegistered(const ExeFile,SoftwareRoot:string):Boolean;
var Registry:TRegistry; Path,Key:string;
begin
  RegistrationPath(SoftwareRoot);
  Path:=TPath.GetFullPath(ExeFile);
  Registry:=TRegistry.Create(KEY_READ or KEY_WOW64_64KEY);
  try
    Registry.RootKey:=HKEY_CURRENT_USER;
    for var Suffix in ComicContextKeys do
    begin
      Key:=SoftwareRoot+Suffix;
      if not OwnPath(Registry,Key,Path) or
        (ReadValue(Registry,Key+'\command','')<>ReaderContextCommand(Path)) or
        not Registry.OpenKeyReadOnly(Key) then Exit(False);
      try
        if not Registry.ValueExists('NeverDefault') then Exit(False);
      finally Registry.CloseKey; end;
    end;
    Result:=True;
  finally Registry.Free; end;
end;

procedure ConfigureReaderContextMenu(const ExeFile:string; Enabled:Boolean; const SoftwareRoot:string);
var Registry:TRegistry; Key,OldPath,Path,Command:string;
begin
  RegistrationPath(SoftwareRoot);
  Path:=TPath.GetFullPath(ExeFile);
  if Enabled and (not FileExists(Path) or not SameText(ExtractFileExt(Path),'.exe')) then
    raise EArgumentException.Create('Не найден исполняемый файл читалки.');
  Registry:=TRegistry.Create(KEY_READ or KEY_WRITE or KEY_WOW64_64KEY);
  try
    Registry.RootKey:=HKEY_CURRENT_USER;
    for var Suffix in ComicContextKeys do
    begin
      Key:=SoftwareRoot+Suffix;
      if not Registry.KeyExists(Key) then Continue;
      OldPath:=ReadValue(Registry,Key,'ReaderPath');
      Command:=ReadValue(Registry,Key+'\command','');
      if (OldPath='') or ((Command<>'') and (Command<>ReaderContextCommand(OldPath))) then
        raise ERegistryException.Create('Команда Проводника была изменена. Проверьте её перед настройкой.');
    end;
    for var Suffix in ComicContextKeys do
    begin
      Key:=SoftwareRoot+Suffix;
      if Enabled then
      begin
        WriteValue(Registry,Key,'ReaderPath',Path);
        WriteValue(Registry,Key+'\command','',ReaderContextCommand(Path));
        WriteValue(Registry,Key,'MUIVerb','Открыть в HomeLibre Reader');
        WriteValue(Registry,Key,'Icon','"'+Path+'",0');
        WriteValue(Registry,Key,'MultiSelectModel','Single');
        WriteValue(Registry,Key,'NeverDefault','');
      end
      else if OwnPath(Registry,Key,Path) then DeleteOwnedTree(Registry,Key);
    end;
  finally Registry.Free; end;
  if SoftwareRoot='Software' then SHChangeNotify(SHCNE_ASSOCCHANGED,SHCNF_IDLIST,nil,nil);
end;

procedure RegisterReaderAssociations(const ExeFile:string; Groups:TReaderAssociationGroups; const SoftwareRoot:string);
var Registry:TRegistry; Root,Path,ClassRoot,ProgramKey,Command,OldPath,Application:string; Extensions:TArray<string>;
begin
  Root:=RegistrationPath(SoftwareRoot); Path:=TPath.GetFullPath(ExeFile);
  Extensions:=ReaderAssociationExtensions(Groups);
  if Length(Extensions)=0 then raise EArgumentException.Create('Выберите хотя бы одну группу форматов.');
  if not FileExists(Path) or not SameText(ExtractFileExt(Path),'.exe') then
    raise EArgumentException.Create('Не найден исполняемый файл читалки.');
  Registry:=TRegistry.Create(KEY_READ or KEY_WRITE or KEY_WOW64_64KEY);
  try
    Registry.RootKey:=HKEY_CURRENT_USER;
    ClassRoot:=SoftwareRoot+'\Classes\';
    ProgramKey:=ClassRoot+ReaderProgID;
    OldPath:=ReadValue(Registry,ProgramKey,'ReaderPath');
    if OldPath='' then OldPath:=ReadValue(Registry,Root,'ReaderPath');
    Command:=ReadValue(Registry,ProgramKey+'\shell\open\command','');
    if (Command<>'') and ((OldPath='') or (Command<>ReadableCommand(OldPath))) then
      raise ERegistryException.Create('Команда открытия была изменена. Проверьте её перед настройкой.');
    Application:=ReadValue(Registry,SoftwareRoot+'\RegisteredApplications',ReaderApp);
    if (Application<>'') and not SameText(Application,Root+'\Capabilities') then
      raise ERegistryException.Create('Имя HomeLibre Reader уже занято другой регистрацией Windows.');
    // A portable move repairs these paths; it never claims the extensions'
    // default values. Publish RegisteredApplications only after all mappings.
    WriteValue(Registry,ProgramKey,'ReaderPath',Path);
    WriteValue(Registry,ProgramKey+'\shell\open\command','',ReadableCommand(Path));
    WriteValue(Registry,ProgramKey,'','Книга HomeLibre Reader');
    WriteValue(Registry,ProgramKey+'\DefaultIcon','','"'+Path+'",0');
    WriteValue(Registry,Root,'ReaderPath',Path);
    WriteValue(Registry,Root+'\Capabilities','ApplicationName','HomeLibre Reader');
    WriteValue(Registry,Root+'\Capabilities','ApplicationDescription','Чтение книг и документов. Некоторые форматы требуют модулей по запросу.');
    WriteValue(Registry,Root+'\Capabilities','ApplicationIcon','"'+Path+'",0');
    DeleteOwnedTree(Registry,Root+'\Capabilities\FileAssociations');
    for var Ext in ReaderAssociationExtensions([ragBooks,ragDocuments,ragImages,ragArchives]) do
      if Registry.OpenKey(ClassRoot+Ext+'\OpenWithProgids',False) then
      try Registry.DeleteValue(ReaderProgID); finally Registry.CloseKey; end;
    for var Ext in Extensions do
    begin
      WriteValue(Registry,Root+'\Capabilities\FileAssociations',Ext,ReaderProgID);
      WriteValue(Registry,ClassRoot+Ext+'\OpenWithProgids',ReaderProgID,'');
    end;
    WriteValue(Registry,SoftwareRoot+'\RegisteredApplications',ReaderApp,Root+'\Capabilities');
  finally Registry.Free; end;
  if SoftwareRoot='Software' then SHChangeNotify(SHCNE_ASSOCCHANGED,SHCNF_IDLIST,nil,nil);
end;

end.
