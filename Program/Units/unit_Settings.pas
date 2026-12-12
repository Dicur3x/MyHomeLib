
{
TODO -oNickR -cBug: если поменять путь на устройство и указан относительный путь к читалке, то она перестает запускаться. после перезапуска проги все нормально
}

unit unit_Settings;

interface

uses
  Classes,
  SysUtils,
  Math,
  Forms,
  Graphics,
  IniFiles,
  unit_Scripts,
  unit_Readers,
  unit_Globals,
  unit_Lib_Updates, unit_BookOutput;

const
  // Стандартные значения настроек. Используются также в качестве запасных значений при
  // чтении ini-файла и кнопкой «Сбросить» в окне настроек, так что держим
  // их в одном месте - иначе свежая установка и сброс разойдутся.

  // Папки/Устройства
  DEF_DEVICE_DIR = '';
  DEF_READ_DIR = '';
  DEF_PROMPT_DEVICE_PATH = True;
  DEF_EXPORT_FORMAT = 0;                // emFB2
  DEF_FOLDER_TEMPLATE = '%fc\%s';
  DEF_FILE_NAME_TEMPLATE = '[%n - ]%t';
  DEF_REMOVE_SQUARE_BRACKETS = True;
  DEF_TXT_ENCODING = 0;                 // enUTF8

  // Интерфейс
  DEF_TREE_FONT_SIZE = 9;
  DEF_SHORT_FONT_SIZE = 9;
  DEF_FONT_COLOR = clBlack;
  DEF_LOCAL_COLOR = clBlack;
  DEF_DELETED_COLOR = clGray;
  DEF_BOOK_COLOR = clWhite;
  DEF_SERIES_COLOR = clWhite;
  DEF_AUTHOR_COLOR = clWhite;
  DEF_SERIES_BOOK_COLOR = clWhite;
  DEF_BG_COLOR = clWhite;

type
  TBookCachePolicy = (bcpSize, bcpAge, bcpSizeAndAge);
  TMHLSystemFile = (
    sfSystemDB,
    sfGenresFB2,
    sfGenresNonFB2,
    sfServerErrorLog,
    sfAppHelp,
    sfAppVerInfo,
    sfColumnsStore,
    sfDownloadsStore,
    sfDownloadErrorLog,
    sfExportErrorLog,
    sfCollectionsStore,
    sfPresets,
    sfUpdateLog,
    sfComponentHistory,
    sfProgramChanges
  );

  TSplitters = array of Integer;
  TTreeModes = array of TTreeMode;

  TMHLPathInfo = record
    AppPath: string;      // exe directory, WITH trailing path delimiter
    WorkDir: string;      // work directory, WITHOUT trailing path delimiter
    IniFileName: string;  // file name only, no path
    DbsFileName: string;  // file name only, no path
    UseLocalTemp: Boolean;
  end;

function ResolveMHLPaths: TMHLPathInfo;
// A standalone host chooses its profile before constructing DMUser. The
// catalogue keeps its existing path resolution unless this is explicitly set.
procedure ConfigureMHLHostProfile(const WorkDir, IniFileName, DbsFileName: string);

const
  DEFAULT_LOCALE = 'ru';
  BASE_LOCALE_NAME = 'Русский';

type
  TRestoreBookViews = (rbvAutomatic, rbvAsk, rbvNever);

  TMHLSettings = class
  private
    FAppPath: string;
    FDataDir: string;
    FTempDir: string;
    FWorkDir: string;
    FReadDir: string;
    FUpdateDir: string;


    FDeviceDir: string;
    FGroupExportDir: string;

    FActiveCollection: Integer;
    FRestoreBookViews: TRestoreBookViews;
    FDoCheckUpdate: Boolean;
    FBookCacheLimitMB: Integer;
    FCacheCoverThumbnails: Boolean;
    FCoverGridSize: Integer;
    FBookCachePolicy: TBookCachePolicy;
    FBookCacheKeepDays: Integer;
    FBookCacheDirectory, FBookCachePreviousPath: string;
    FClearBookCacheOnExit: Boolean;
    FProgramUpdateMinutes: Integer;
    FOptionalComponentUpdates: string;
    FProgramUpdateLastCheckUTC: TDateTime;
    FCheckExternalLibUpdate: Boolean;
    FPromptDevicePath: Boolean;
    FFolderTemplate: string;
    FSaveAsFolderTemplate: string;
    FSaveAsUseSubfolders: Boolean;
    FSaveAsKeepSourceFormat: Boolean;
    FSaveAsLayout: Integer;
    FSaveAsNameCollision: TBookNameCollision;
    FFileNameTemplate: string;
    FExportMode: TExportMode;
    FRemoveSquareBrackets: Boolean;
    FTXTEncoding: TTXTEncoding;

    FTreeFontSize: Integer;
    FShortFontSize: Integer;
    FAuthorInitials: Boolean;
    FLocale: string;
    FActivePage: Integer;
    FSplitters: TSplitters;
    FTreeModes: TTreeModes;
    FWindowState: Integer;
    FFormWidth: Integer;
    FFormHeight: Integer;
    FExportImageQualityWidth, FExportImageQualityHeight: Integer;
    FInfoPanelHeight: Integer;
    FManualInfoPanelHeight: Integer;

    FBookSRCollapsed: Boolean;
    FFileSRCollapsed: Boolean;
    FOtherSRCollapsed: Boolean;
    FSearchMoreExpanded: Boolean;
    FEditToolBarVisible: Boolean;

    FProxyServer: string;
    FProxyUsername: string;
    FProxyPassword: string;
    FProxyPort: Integer;
    FUpdateURL: string;
    FInpxURL: string;
    FErrorLog: Boolean;
    FTimeOut: Integer;
    FReadTimeOut: Integer;
    FDwnldInterval: Integer;

    FLibUsername: string;
    FLibPassword: string;

    FUseIESettings: Boolean;
    FIEProxyServer: string;
    FIEProxyPort: Integer;

    FUseProxyForUpdate: Boolean;
    FProxyServerUpdate: string;
    FProxyUsernameUpdate: string;
    FProxyPasswordUpdate: string;
    FProxyPortUpdate: Integer;

    FProxyType: Integer;
    FBookWebSearchYandex: Boolean;

    FBookColor: TColor;
    FSeriesColor: TColor;
    FAuthorColor: TColor;
    FSeriesBookColor: TColor;
    FBGColor: TColor;
    FFontColor: TColor;

    FDeletedColor: TColor;
    FLocalColor: TColor;

    FFullTextSearch: Boolean;

    FReaders: TReaders;
    FUseBuiltinReaderByDefault: Boolean;
    FDarkTheme: Boolean;
    FWindowsDarkThemeOfferDismissed: Boolean;

    FUpdateList: TUpdateInfoList;

    FScripts: TScripts;
    FDefaultScript: Integer;


    FInitialDirs: TStringList;
    FSettingsPageNames: TStringList;

    FMinimizeToTray: Boolean;
    FAutoStartDwnld: Boolean;
    FShowSubGenreBooks: Boolean;
    FShowGenreCodes: Boolean;
    FCollapseMultiSeriesSearchResults: Boolean;
    FAllowMixed: Boolean;

    FAutoRunUpdate: Boolean;

    FShowToolbar: Boolean;
    FShowRusBar: Boolean;
    FShowEngBar: Boolean;
    FCompactAlphabet: Boolean;
    FShowStatusBar: Boolean;

    FDoNotShowDeleted: Boolean;
    FShowLocalOnly: Boolean;
    FDeleteDeleted: Boolean;
    FAutoLoadReview: Boolean;
    FShowInfoPanel: Boolean;
    FShowBookCover: Boolean;
    FShowBookAnnotation: Boolean;
    FFb2InfoPriority: Boolean;

    FForceConvertToFBD: Boolean;
    FOverwriteFB2Info: Boolean;
    FSelectedIsChecked: Boolean;
    FIgnoreAbsentArchives: Boolean;
    FConvertWebPToPNG: Boolean;

    FEnableSort: Boolean;
    FImportDir: string;

    FFB2FolderTemplate: string;
    FFB2FileTemplate: string;

    FFBDFolderTemplate: string;
    FFBDFileTemplate: string;
    FDbsFileName: string;
    FIniFileName: string;

    FFBDBookHeaderTemplate: string;
    FFormTop: Integer;
    FFormLeft: Integer;

  private
    FDeleteFiles: Boolean;
    function GetSettingsFileName: string;

    function GetSystemFileName(fileType: TMHLSystemFile): string;
    function LocalisedSystemFile(const BaseName: string): string;
    function DistributionFile(const RelativeName, LegacyName: string): string;
    function LocalisedHelpIndex: string;

    function GetDataPath: string;
    function MHLGetTempPath: string;
    function GetWorkPath: string;

    function GetDevicePath: string;
    procedure SetDeviceDir(const Value: string);

    function GetReadPath: string;
    procedure SetReadDir(const Value: string);

    procedure LoadReaders(iniFile: TMemIniFile);
    procedure SaveReaders(iniFile: TMemIniFile);

    procedure LoadUpdates;

    procedure LoadScripts(iniFile: TMemIniFile);
    procedure SaveScripts(iniFile: TMemIniFile; ScriptsToWrite: TScripts);
    procedure WriteSettings(ScriptsToWrite: TScripts; DefaultScriptIndex: Integer);

    procedure SaveSplitters(iniFile: TMemIniFile);
    procedure LoadSplitters(iniFile: TMemIniFile);

    procedure LoadInitialDirs(iniFile: TMemIniFile);
    procedure SaveInitialDirs(iniFile: TMemIniFile);

    function GetInitialDir(const key: string): string;
    procedure SetInitialDir(const key, Value: string);

    procedure SetUpdateDir(const Value: string);
    function GetUpdatePath: string;
    function GetLibraryUpdateWorkPath: string;

    procedure SetImportDir(const Value: string);
    function GetImportPath: string;

  public
    constructor Create;
    destructor Destroy; override;

    procedure LoadSettings;
    procedure SaveSettings;
    procedure SaveProgramUpdateCheckTime;
    procedure SaveSettingsWithScripts(var EditedScripts: TScripts; DefaultScriptIndex: Integer);

    function ExpandCollectionRoot(const rootFolder: string): string;
    function ExpandCollectionFileName(const FileName: string): string;

  public
    property AppPath: string read FAppPath;

    property DataDir: string read FDataDir;
    property DataPath: string read GetDataPath;

    property TempDir: string read FTempDir write FTempDir;
    property TempPath: string read MHLGetTempPath;
    property BookCacheLimitMB: Integer read FBookCacheLimitMB write FBookCacheLimitMB;
    property CacheCoverThumbnails: Boolean read FCacheCoverThumbnails write FCacheCoverThumbnails;
    property CoverGridSize: Integer read FCoverGridSize write FCoverGridSize;
    property BookCachePolicy: TBookCachePolicy read FBookCachePolicy write FBookCachePolicy;
    property BookCacheKeepDays: Integer read FBookCacheKeepDays write FBookCacheKeepDays;
    property BookCachePreviousPath: string read FBookCachePreviousPath write FBookCachePreviousPath;
    property BookCacheDirectory: string read FBookCacheDirectory write FBookCacheDirectory;
    property ClearBookCacheOnExit: Boolean read FClearBookCacheOnExit write FClearBookCacheOnExit;

    property WorkDir: string read FWorkDir;
    property WorkPath: string read GetWorkPath;

    property UpdateDir: string read FUpdateDir write SetUpdateDir;
    property UpdatePath: string read GetUpdatePath;
    property LibraryUpdateWorkPath: string read GetLibraryUpdateWorkPath;
    property SystemFileName[fileType: TMHLSystemFile]: string read GetSystemFileName;

    property SettingsFileName: string read GetSettingsFileName;
    property SettingsPageNames: TStringList read FSettingsPageNames;
    property RestoreBookViews: TRestoreBookViews read FRestoreBookViews write FRestoreBookViews;

    property DeviceDir: string read FDeviceDir write SetDeviceDir;
    property DevicePath: string read GetDevicePath;
    property GroupExportDir: string read FGroupExportDir write FGroupExportDir;
    // Compatibility name for the same remembered destination.
    property SyncExportDir: string read FDeviceDir write SetDeviceDir;

    property ReadDir: string read FReadDir write SetReadDir;
    property ReadPath: string read GetReadPath;

    property ActiveCollection: Integer read FActiveCollection write FActiveCollection;
    property CheckUpdate: Boolean read FDoCheckUpdate write FDoCheckUpdate;
    property OptionalComponentUpdates: string read FOptionalComponentUpdates write FOptionalComponentUpdates;
    property ProgramUpdateMinutes: Integer read FProgramUpdateMinutes write FProgramUpdateMinutes;
    property ProgramUpdateLastCheckUTC: TDateTime read FProgramUpdateLastCheckUTC write FProgramUpdateLastCheckUTC;
    property CheckExternalLibUpdate: Boolean read FCheckExternalLibUpdate write FCheckExternalLibUpdate;
    property PromptDevicePath: Boolean read FPromptDevicePath write FPromptDevicePath;
    property FolderTemplate: string read FFolderTemplate write FFolderTemplate;
    property SaveAsFolderTemplate: string read FSaveAsFolderTemplate write FSaveAsFolderTemplate;
    property SaveAsUseSubfolders: Boolean read FSaveAsUseSubfolders write FSaveAsUseSubfolders;
    property SaveAsKeepSourceFormat: Boolean read FSaveAsKeepSourceFormat write FSaveAsKeepSourceFormat;
    property SaveAsLayout: Integer read FSaveAsLayout write FSaveAsLayout;
    property SaveAsNameCollision: TBookNameCollision read FSaveAsNameCollision write FSaveAsNameCollision;
    property FileNameTemplate: string read FFileNameTemplate write FFileNameTemplate;

    property BookHeaderTemplate: string read FFBDBookHeaderTemplate write FFBDBookHeaderTemplate;

    property ExportMode: TExportMode read FExportMode write FExportMode;
    property TXTEncoding: TTXTEncoding read FTXTEncoding write FTXTEncoding;

    property ShowToolbar: Boolean read FShowToolbar write FShowToolbar;
    property ShowRusBar: Boolean read FShowRusBar write FShowRusBar;
    property ShowEngBar: Boolean read FShowEngBar write FShowEngBar;
    property CompactAlphabet: Boolean read FCompactAlphabet write FCompactAlphabet;
    property EditToolBarVisible: Boolean read FEditToolBarVisible write FEditToolBarVisible;
    property ShowStatusBar: Boolean read FShowStatusBar write FShowStatusBar;

    property TreeFontSize: Integer read FTreeFontSize write FTreeFontSize;
    property ShortFontSize: Integer read FShortFontSize write FShortFontSize;
    property AuthorInitials: Boolean read FAuthorInitials write FAuthorInitials;
    property ShowInfoPanel: Boolean read FShowInfoPanel write FShowInfoPanel;
    property ShowBookCover: Boolean read FShowBookCover write FShowBookCover;
    property ShowBookAnnotation: Boolean read FShowBookAnnotation write FShowBookAnnotation;
    property Fb2InfoPriority: Boolean read FFb2InfoPriority write FFb2InfoPriority;

    property Locale: string read FLocale write FLocale;
    property HideDeletedBooks: Boolean read FDoNotShowDeleted write FDoNotShowDeleted;
    property ShowLocalOnly: Boolean read FShowLocalOnly write FShowLocalOnly;
    property ShowSubGenreBooks: Boolean read FShowSubGenreBooks write FShowSubGenreBooks;
    property ShowGenreCodes: Boolean read FShowGenreCodes write FShowGenreCodes;
    property CollapseMultiSeriesSearchResults: Boolean
      read FCollapseMultiSeriesSearchResults write FCollapseMultiSeriesSearchResults;

    property AutoRunUpdate: Boolean read FAutoRunUpdate write FAutoRunUpdate;

    property MinimizeToTray: Boolean read FMinimizeToTray write FMinimizeToTray;
    property AutoStartDwnld: Boolean read FAutoStartDwnld write FAutoStartDwnld;

    property RemoveSquarebrackets: Boolean read FRemoveSquareBrackets write FRemoveSquareBrackets;

    property ActivePage: Integer read FActivePage write FActivePage;

    property Splitters: TSplitters read FSplitters write FSplitters;
    property TreeModes: TTreeModes read FTreeModes write FTreeModes;

    property ProxyServer: string read FProxyServer write FProxyServer;
    property ProxyUsername: string read FProxyUsername write FProxyUsername;
    property ProxyPassword: string read FProxyPassword write FProxyPassword;
    property ProxyPort: Integer read FProxyPort write FProxyPort;

    property UseProxyForUpdate: Boolean read FUseProxyForUpdate write FUseProxyForUpdate;
    property ProxyServerUpdate: string read FProxyServerUpdate write FProxyServerUpdate;
    property ProxyUsernameUpdate: string read FProxyUsernameUpdate write FProxyUsernameUpdate;
    property ProxyPasswordUpdate: string read FProxyPasswordUpdate write FProxyPasswordUpdate;
    property ProxyPortUpdate: Integer read FProxyPortUpdate write FProxyPortUpdate;
    property ProxyType: Integer read FProxyType write FProxyType;
    property BookWebSearchYandex: Boolean read FBookWebSearchYandex write FBookWebSearchYandex;

    property UpdateURL: string read FUpdateURL write FUpdateURL;
    property InpxURL: string read FInpxURL write FInpxURL;
    property ErrorLog: Boolean read FErrorLog write FErrorLog;
    property TimeOut: Integer read FTimeOut write FTimeOut;
    property ReadTimeOut: Integer read FReadTimeOut write FReadTimeOut;
    property DwnldInterval: Integer read FDwnldInterval write FDwnldInterval;

    property LibUsername: string read FLibUsername write FLibUsername;
    property LibPassword: string read FLibPassword write FLibPassword;

    property UseIESettings: Boolean read FUseIESettings write FUseIESettings;
    property IEProxyServer: string read FIEProxyServer write FIEProxyServer;
    property IEProxyPort: Integer read FIEProxyPort write FIEProxyPort;

    property BookColor: TColor read FBookColor write FBookColor;
    property SeriesColor: TColor read FSeriesColor write FSeriesColor;
    property AuthorColor: TColor read FAuthorColor write FAuthorColor;
    property SeriesBookColor: TColor read FSeriesBookColor write FSeriesBookColor;
    property BGColor: TColor read FBGColor write FBGColor;
    property FontColor: TColor read FFontColor write FFontColor;
    property DeletedColor: TColor read FDeletedColor write FDeletedColor;
    property LocalColor: TColor read FLocalColor write FLocalColor;

    property WindowState: Integer read FWindowState write FWindowState;
    property FormWidth: Integer read FFormWidth write FFormWidth;
    property FormHeight: Integer read FFormHeight write FFormHeight;
    property ExportImageQualityWidth: Integer read FExportImageQualityWidth write FExportImageQualityWidth;
    property ExportImageQualityHeight: Integer read FExportImageQualityHeight write FExportImageQualityHeight;
    property FormTop: Integer read FFormTop write FFormTop;
    property FormLeft: Integer read FFormLeft write FFormLeft;

    property InfoPanelHeight: Integer read FInfoPanelHeight write FInfoPanelHeight;
    property ManualInfoPanelHeight: Integer read FManualInfoPanelHeight write FManualInfoPanelHeight;

    property BookSRCollapsed: Boolean read FBookSRCollapsed write FBookSRCollapsed;
    property FileSRCollapsed: Boolean read FFileSRCollapsed write FFileSRCollapsed;
    property OtherSRCollapsed: Boolean read FOtherSRCollapsed write FOtherSRCollapsed;
    property SearchMoreExpanded: Boolean read FSearchMoreExpanded write FSearchMoreExpanded;
    property ForceConvertToFBD: Boolean read FForceConvertToFBD write FForceConvertToFBD;
    property OverwriteFB2Info: Boolean read FOverwriteFB2Info write FOverwriteFB2Info;
    property IgnoreAbsentArchives: Boolean read FIgnoreAbsentArchives write FIgnoreAbsentArchives;
    property ConvertWebPToPNG: Boolean read FConvertWebPToPNG write FConvertWebPToPNG;

    property FullTextSearch: Boolean read FFullTextSearch write FFullTextSearch;

    property Readers: TReaders read FReaders;
    property UseBuiltinReaderByDefault: Boolean read FUseBuiltinReaderByDefault write FUseBuiltinReaderByDefault;
    property DarkTheme: Boolean read FDarkTheme write FDarkTheme;
    property WindowsDarkThemeOfferDismissed: Boolean read FWindowsDarkThemeOfferDismissed write FWindowsDarkThemeOfferDismissed;

    property Updates: TUpdateInfoList read FUpdateList;

    property Scripts: TScripts read FScripts;
    property DefaultScript: Integer read FDefaultScript write FDefaultScript;


    property InitialDir[const key: string]: string read GetInitialDir write SetInitialDir;

    property AllowMixed: Boolean read FAllowMixed write FAllowMixed;
    property AutoLoadReview: Boolean read FAutoLoadReview write FAutoLoadReview;

    property DeleteDeleted: Boolean read FDeleteDeleted write FDeleteDeleted;
    property DeleteFiles: Boolean read FDeleteFiles write FDeleteFiles;
    property SelectedIsChecked: Boolean read FSelectedIsChecked write FSelectedIsChecked;

    property EnableSort: Boolean read FEnableSort write FEnableSort;
    property ImportDir: string read FImportDir write SetImportDir;
    property ImportPath: string read GetImportPath;

    property FB2FolderTemplate: string read FFB2FolderTemplate write FFB2FolderTemplate;
    property FB2FileTemplate: string read FFB2FileTemplate write FFB2FileTemplate;

    property FBDFolderTemplate: string read FFBDFolderTemplate write FFBDFolderTemplate;
    property FBDFileTemplate: string read FFBDFileTemplate write FFBDFileTemplate;
  end;

implementation

uses
  StrUtils,
  unit_Consts,
  ShlObj,
  ShellAPI,
  Windows,
  IOUtils,
  WinInet,
  unit_Helpers,
  unit_AtomicIniFile, unit_MHLThemePalette, unit_ProfileIni;

const
  TOOLS_DIR_NAME = 'Tools';
  TEMP_DIR_NAME = '$tmp';

  PATH_SECTION = 'PATH';
  SYSTEM_SECTION = 'SYSTEM';
  INTERFACE_SECTION = 'INTERFACE';
  NETWORK_SECTION = 'NETWORK';
  COLORS_SECTION = 'COLORS';
  CONVERTER_SECTION = 'CONVERTER';
  SEARCH_SECTION = 'SEARCH';
  READERS_SECTION = 'READERS';
  SCRIPTS_SECTION = 'SCRIPTS';
  IMPORT_SECTION = 'IMPORT';
  BEHAVIOR_SECTION = 'BEHAVIOR';
  FILE_SORT_SECTION = 'FILE_SORT';

  UPDATES_SECTION = 'UPDATES';

  READER_KEY_PREFIX = 'Reader';
  SCRIPT_KEY_PREFIX = 'Script';
  UPDATE_KEY_PREFIX = 'Update';

  INITIAL_DIRS_SECTION = 'InitialDirs';


var
  HostProfileDirectory, HostIniName, HostDbsName: string;

procedure ConfigureMHLHostProfile(const WorkDir, IniFileName, DbsFileName: string);
begin
  if not TPath.IsPathRooted(WorkDir) or (IniFileName='') or (DbsFileName='') or
    (ExtractFileName(IniFileName)<>IniFileName) or (ExtractFileName(DbsFileName)<>DbsFileName) or
    (ExtractFileExt(IniFileName)<>'.ini') or (ExtractFileExt(DbsFileName)<>'.dbs2') then
    raise EArgumentException.Create('Некорректная папка или имя профиля приложения.');
  HostProfileDirectory:=TPath.GetFullPath(WorkDir);
  HostIniName:=IniFileName; HostDbsName:=DbsFileName;
end;

function ResolveMHLPaths: TMHLPathInfo;
const
  STR_USELOCALTEMP = 'uselocaltemp';
  STR_USERDBS = 'user';
var
  UserDatabase: Boolean;
  I: Integer;
  DBFileName: string;
begin
  Result.AppPath := ExtractFilePath(Application.ExeName);
  if HostProfileDirectory<>'' then
  begin
    Result.WorkDir:=HostProfileDirectory;
    Result.IniFileName:=HostIniName; Result.DbsFileName:=HostDbsName;
    Result.UseLocalTemp:=False;
    Exit;
  end;

  Result.DbsFileName := SYSTEM_DATABASE_FILENAME;
  Result.IniFileName := SETTINGS_FILE_NAME;
  Result.UseLocalTemp := False;

  UserDatabase := False;
  DBFileName := '';

  for I := 1 to ParamCount do
  begin
    if not Result.UseLocalTemp then
      Result.UseLocalTemp := (LowerCase(ParamStr(I)) = STR_USELOCALTEMP);

    if (LowerCase(ParamStr(I)) = STR_USERDBS) and (ParamStr(I + 1) <> '') then
    begin
      DBFileName := ParamStr(I + 1);
      UserDatabase := True;
    end;
  end;

  Result.UseLocalTemp := Result.UseLocalTemp
    or FileExists(Result.AppPath + STR_USELOCALTEMP);

  // Archive distributions are portable by default. An unrelated old AppData
  // directory must not change their profile when the marker is absent.
  Result.WorkDir := ExcludeTrailingPathDelimiter(Result.AppPath);

  if UserDatabase then
  begin
    Result.DbsFileName := DBFileName + '.dbs';
    Result.IniFileName := DBFileName + '.ini';
  end;
end;

constructor TMHLSettings.Create;
var
  Paths: TMHLPathInfo;
begin
  inherited Create;
  FConvertWebPToPNG := True;
  FUseBuiltinReaderByDefault := True;

  Paths := ResolveMHLPaths;

  FAppPath := Paths.AppPath;
  FWorkDir := Paths.WorkDir;
  FDbsFileName := Paths.DbsFileName;
  FIniFileName := Paths.IniFileName;
  FDataDir := WorkPath + DATA_DIR_NAME;

  FIniFileName := ExtractFileName(MigrateProfileIniFile(WorkPath + FIniFileName));

  if (HostProfileDirectory='') and (Paths.IniFileName <> SETTINGS_FILE_NAME) then
  begin
    var BaseIni := ReadableProfileIniFile(WorkPath + SETTINGS_FILE_NAME);
    if (not SameFileName(BaseIni, WorkPath + FIniFileName)) and
      FileExists(BaseIni) and not FileExists(WorkPath + FIniFileName) then
      unit_globals.CopyFile(BaseIni, WorkPath + FIniFileName);
  end;

  if HostProfileDirectory<>'' then
    FTempDir:=TPath.Combine(HostProfileDirectory,'Temp')
  else if Paths.UseLocalTemp then
    FTempDir := FAppPath + TEMP_DIR_NAME
  else
    FTempDir := c_GetTempPath + TEMP_FOLDER_NAME;

  FReaders := TReaders.Create;
  FScripts := TScripts.Create;
  FUpdateList := TUpdateInfoList.Create;

  FInitialDirs := TStringList.Create;
  FSettingsPageNames := TStringList.Create;
end;

destructor TMHLSettings.Destroy;
begin
  FreeAndNil(FInitialDirs);
  FreeAndNil(FSettingsPageNames);
  FreeAndNil(FUpdateList);
  FreeAndNil(FScripts);
  FreeAndNil(FReaders);

  inherited Destroy;
end;

function TMHLSettings.GetSettingsFileName: string;
begin
  Result := WorkPath + FIniFileName;
end;

function GetIEProxySettings(out ProxyServer: string; out ProxyPort: Integer): Boolean;
var
  proxyInfo: PInternetProxyInfo;
  dwBufLen: Cardinal;
  strProxy: string;
  i: Integer;
  slHelper: TStringList;
begin
  Result := False;

  ProxyServer := '';
  ProxyPort := INTERNET_DEFAULT_HTTP_PORT;

  dwBufLen := 0;
  proxyInfo := nil;

  InternetQueryOption(nil, INTERNET_OPTION_PROXY, proxyInfo, dwBufLen);
  if (dwBufLen = 0) or (GetLastError <> ERROR_INSUFFICIENT_BUFFER) then
  begin
    Exit;
  end;

  GetMem(proxyInfo, dwBufLen);

  if InternetQueryOption(nil, INTERNET_OPTION_PROXY, proxyInfo, dwBufLen) then
  begin
    if proxyInfo^.dwAccessType = INTERNET_OPEN_TYPE_PROXY then
    begin
      strProxy := string(proxyInfo^.lpszProxy);
      if strProxy <> '' then
      begin
        if Pos('=', strProxy) <> 0 then
        begin
          slHelper := TStringList.Create;
          try
            slHelper.Delimiter := ';';
            slHelper.DelimitedText := strProxy;
            strProxy := slHelper.Values['http'];
          finally
            slHelper.Free;
          end;
        end;

        if strProxy <> '' then
        begin
          i := Pos(':', strProxy);
          if i = 0 then
          begin
            ProxyServer := strProxy;
            ProxyPort := INTERNET_DEFAULT_HTTP_PORT;
          end
          else
          begin
            ProxyServer := Copy(strProxy, 1, i - 1);
            ProxyPort := StrToIntDef(Copy(strProxy, i + 1, Length(strProxy) - i), INTERNET_DEFAULT_HTTP_PORT);
          end;

          Result := True;
        end;
      end;
    end;
  end;

  FreeMem(proxyInfo);
end;

function SafeGetDirName(const Value: string): string;
begin
  if (Value = '') or (TPath.GetPathRoot(Value) = Value) then
    Result := Value
  else
    Result := ExcludeTrailingPathDelimiter(Value);
end;

function SafeGetPath(const Value: string): string;
begin
  if Value = '' then
    Result := Value
  else
    Result := IncludeTrailingPathDelimiter(Value);
end;

procedure TMHLSettings.LoadSettings;
var
  iniFile: TMemIniFile;
begin
  iniFile := TMemIniFile.Create(GetSettingsFileName, TEncoding.UTF8);
  try
    FSettingsPageNames.Clear;
    iniFile.ReadSectionValues('SettingsPageNames', FSettingsPageNames);
    DeviceDir := iniFile.ReadString(PATH_SECTION, 'Device', DEF_DEVICE_DIR);
    ReadDir := iniFile.ReadString(PATH_SECTION, 'Read', DEF_READ_DIR);
    UpdateDir := iniFile.ReadString(PATH_SECTION, 'Update', '');
    FGroupExportDir := iniFile.ReadString(PATH_SECTION, 'GroupExport', '');
    // The unified dialog remembered a newer destination under SyncExport.
    // Migrate it once, then write both compatibility keys from one value.
    var SavedDestination:=iniFile.ReadString(PATH_SECTION, 'SyncExport', '');
    if SavedDestination<>'' then DeviceDir:=SavedDestination;

    FActiveCollection := iniFile.ReadInteger(SYSTEM_SECTION, 'ActiveCollection', 1);
    case iniFile.ReadInteger(INTERFACE_SECTION, 'RestoreBookViews', 1) of
      0: FRestoreBookViews := rbvAutomatic;
      2: FRestoreBookViews := rbvNever;
    else FRestoreBookViews := rbvAsk;
    end;
    FDoCheckUpdate := iniFile.ReadBool(SYSTEM_SECTION, 'CheckUpdates', True);
    FBookCachePreviousPath := iniFile.ReadString(SYSTEM_SECTION, 'BookCachePreviousPath', '');
    FBookCacheDirectory := iniFile.ReadString(SYSTEM_SECTION, 'BookCacheDirectory', '');
    FCacheCoverThumbnails := iniFile.ReadBool(SYSTEM_SECTION, 'CacheCoverThumbnails', False);
    FCoverGridSize := EnsureRange(iniFile.ReadInteger(BEHAVIOR_SECTION, 'CoverGridSize', 1),0,3);
    FBookCacheLimitMB := iniFile.ReadInteger(SYSTEM_SECTION, 'BookCacheLimitMB', 5120);
    if (FBookCacheLimitMB<1) or (FBookCacheLimitMB>1048576) then FBookCacheLimitMB:=5120;
    FBookCachePolicy:=TBookCachePolicy(EnsureRange(iniFile.ReadInteger(SYSTEM_SECTION,'BookCachePolicy',0),0,2));
    FBookCacheKeepDays:=EnsureRange(iniFile.ReadInteger(SYSTEM_SECTION,'BookCacheKeepDays',7),1,3650);
    FClearBookCacheOnExit := iniFile.ReadBool(SYSTEM_SECTION, 'ClearBookCacheOnExit', True);
    FOptionalComponentUpdates := iniFile.ReadString(SYSTEM_SECTION, 'OptionalComponentUpdates', '');
    FProgramUpdateMinutes := iniFile.ReadInteger(SYSTEM_SECTION, 'ProgramUpdateMinutes', 4320);
    if (FProgramUpdateMinutes < 1) or (FProgramUpdateMinutes > 525600) then FProgramUpdateMinutes := 4320;
    FProgramUpdateLastCheckUTC := iniFile.ReadDateTime(SYSTEM_SECTION, 'ProgramUpdateLastCheckUTC', 0);
    FCheckExternalLibUpdate := iniFile.ReadBool(SYSTEM_SECTION, 'CheckLibrusecUpdates', True);
    FPromptDevicePath := iniFile.ReadBool(SYSTEM_SECTION, 'PromptDevicePath', DEF_PROMPT_DEVICE_PATH);
    // %fc (выбранный автор), а не %f (первый автор книги) - иначе книги
    // в соавторстве раскладываются по чужим папкам (#59)
    FFolderTemplate := iniFile.ReadString(SYSTEM_SECTION, 'FolderTemplate', DEF_FOLDER_TEMPLATE);
    FSaveAsFolderTemplate := iniFile.ReadString(SYSTEM_SECTION, 'SaveAsFolderTemplate', FFolderTemplate);
    FSaveAsUseSubfolders := iniFile.ReadBool(SYSTEM_SECTION, 'SaveAsUseSubfolders', FFolderTemplate<>'');
    if FSaveAsUseSubfolders then FFolderTemplate:=FSaveAsFolderTemplate
    else FFolderTemplate:='';
    FSaveAsLayout := EnsureRange(iniFile.ReadInteger(SYSTEM_SECTION, 'SaveAsLayout', 1), 0, 2);
    FSaveAsNameCollision := TBookNameCollision(EnsureRange(
      iniFile.ReadInteger(SYSTEM_SECTION, 'SaveAsNameCollision', Ord(bncAsk)),
      Ord(Low(TBookNameCollision)), Ord(High(TBookNameCollision))));
    FFileNameTemplate := iniFile.ReadString(SYSTEM_SECTION, 'FileNameTemplate', DEF_FILE_NAME_TEMPLATE);
    FRemoveSquareBrackets := iniFile.ReadBool(SYSTEM_SECTION, 'RemoveSquareBrackets', DEF_REMOVE_SQUARE_BRACKETS);

    case iniFile.ReadInteger(SYSTEM_SECTION, 'ExpFormat', DEF_EXPORT_FORMAT) of
      0: FExportMode := emFB2;
      1: FExportMode := emFB2Zip;
      2: FExportMode := emLrf;
      3: FExportMode := emTxt;
      4: FExportMode := emEpub;
      5: FExportMode := emPDF;
      6: FExportMode := emMobi;
      8: FExportMode := emAZW3;
    else FExportMode:=emFB2;
    end;
    // Preserve the old unified dialog's initial choice on upgrade. Explicit
    // defaults selected in Settings now apply to every supported target.
    FSaveAsKeepSourceFormat:=iniFile.ReadBool(SYSTEM_SECTION,
      'SaveAsKeepSourceFormat',not (FExportMode in [emTxt,emMobi,emAZW3]));

    case iniFile.ReadInteger(SYSTEM_SECTION, 'TXTEncoding', DEF_TXT_ENCODING) of
      0: FTXTEncoding := enUTF8;
      1: FTXTEncoding := en1251;
      2: FTXTEncoding := enUnicode;
    end;

    FTreeFontSize := iniFile.ReadInteger(INTERFACE_SECTION, 'FontSize', DEF_TREE_FONT_SIZE);
    FShortFontSize := iniFile.ReadInteger(INTERFACE_SECTION, 'ShortFontSize', DEF_SHORT_FONT_SIZE);
    FAuthorInitials := iniFile.ReadBool(INTERFACE_SECTION, 'AuthorInitials', False);
    FActivePage := iniFile.ReadInteger(INTERFACE_SECTION, 'ActivePage', 0);

    FFormHeight := iniFile.ReadInteger(INTERFACE_SECTION, 'FormHeight', 850);
    FFormWidth := iniFile.ReadInteger(INTERFACE_SECTION, 'FormWidth', 1000);
    FExportImageQualityWidth:=iniFile.ReadInteger(INTERFACE_SECTION,'ExportImageQualityWidth',0);
    FExportImageQualityHeight:=iniFile.ReadInteger(INTERFACE_SECTION,'ExportImageQualityHeight',0);
    FFormTop := iniFile.ReadInteger(INTERFACE_SECTION, 'FormTop', 0);
    FFormLeft := iniFile.ReadInteger(INTERFACE_SECTION, 'FormLeft', 0);

    FInfoPanelHeight := iniFile.ReadInteger(INTERFACE_SECTION, 'InfoPanelHeight', 250);
    FManualInfoPanelHeight := iniFile.ReadInteger(INTERFACE_SECTION, 'ManualInfoPanelHeight', 0);

    FBookSRCollapsed := iniFile.ReadBool(INTERFACE_SECTION, 'BookSR', False);
    FFileSRCollapsed := iniFile.ReadBool(INTERFACE_SECTION, 'FileSR', False);
    FOtherSRCollapsed := iniFile.ReadBool(INTERFACE_SECTION, 'OtherSR', False);
    FSearchMoreExpanded := iniFile.ReadBool(INTERFACE_SECTION, 'SearchMoreExpanded', False);
    FEditToolBarVisible := iniFile.ReadBool(INTERFACE_SECTION, 'ShowEditToolBar', False);
    FDarkTheme := iniFile.ReadBool(INTERFACE_SECTION, 'DarkTheme', False);
    LoadMHLThemePalettes(iniFile);
    FWindowsDarkThemeOfferDismissed := iniFile.ReadBool(INTERFACE_SECTION, 'WindowsDarkThemeOfferDismissed', False);

    // The legacy integer 'Lang' key is deliberately ignored, not migrated:
    // it was written but never read, so it encodes no real user preference.
    // Deliberately NOT detected from the OS UI language. An existing install
    // must never change language because of an update; the user picks it.
    FLocale := LowerCase(Trim(iniFile.ReadString(INTERFACE_SECTION, 'Locale', '')));
    if FLocale = '' then
      FLocale := DEFAULT_LOCALE;

    LoadSplitters(iniFile);

    FWindowState := iniFile.ReadInteger(INTERFACE_SECTION, 'WindowState', 2);

    FProxyServer := iniFile.ReadString(NETWORK_SECTION, 'proxy', '');
    FProxyUsername := iniFile.ReadString(NETWORK_SECTION, 'proxy-user', '');
    FProxyPassword := DecodePassString(iniFile.ReadString(NETWORK_SECTION, 'proxy-pass', ''));
    FProxyPort := iniFile.ReadInteger(NETWORK_SECTION, 'proxy-port', 0);
    // Legacy setting retained for collection updates only, not app releases.
    FUpdateURL := iniFile.ReadString(NETWORK_SECTION, 'update_server', '');
    FInpxURL := iniFile.ReadString(NETWORK_SECTION, 'inpx-url', '');
    // Retire only the shipped endpoints. Custom library servers stay intact.
    if SameText(FUpdateURL.TrimRight(['/']), 'https://oleksiypenkov.github.io/update') or
      SameText(FUpdateURL.TrimRight(['/']), 'http://oleksiypenkov.github.io/update') then FUpdateURL := '';
    if SameText(FInpxURL.TrimRight(['/']), 'https://oleksiypenkov.github.io/inpx') or
      SameText(FInpxURL.TrimRight(['/']), 'http://oleksiypenkov.github.io/inpx') then FInpxURL := '';
    FErrorLog := iniFile.ReadBool(NETWORK_SECTION, 'use_error_log', False);
    FTimeOut := iniFile.ReadInteger(NETWORK_SECTION, 'time-out', 9000);
    FReadTimeOut := iniFile.ReadInteger(NETWORK_SECTION, 'read_time-out', 90000);
    FDwnldInterval := iniFile.ReadInteger(NETWORK_SECTION, 'dwnld_interval', 0);

    FLibUsername := iniFile.ReadString(NETWORK_SECTION, 'lib-user', '');
    FLibPassword := DecodePassString(iniFile.ReadString(NETWORK_SECTION, 'lib-pass', ''));

    FUseIESettings := iniFile.ReadBool(NETWORK_SECTION, 'use_ie_settings', True);
    if FUseIESettings then
      GetIEProxySettings(FIEProxyServer, FIEProxyPort);

    FProxyServerUpdate := iniFile.ReadString(NETWORK_SECTION, 'proxyupdate', '');
    FProxyUsernameUpdate := iniFile.ReadString(NETWORK_SECTION, 'proxy-userupdate', '');
    FProxyPasswordUpdate := DecodePassString(iniFile.ReadString(NETWORK_SECTION, 'proxy-passupdate', ''));
    FProxyPortUpdate := iniFile.ReadInteger(NETWORK_SECTION, 'proxy-portupdate', 0);
    FUseProxyForUpdate := iniFile.ReadBool(NETWORK_SECTION, 'use_proxy_update', False);
    FProxyType := iniFile.ReadInteger(NETWORK_SECTION, 'proxy-type', 0);
    FBookWebSearchYandex := iniFile.ReadBool(NETWORK_SECTION, 'BookWebSearchYandex', False);

    FBookColor := iniFile.ReadInteger(COLORS_SECTION, 'Book', DEF_BOOK_COLOR);
    FSeriesColor := iniFile.ReadInteger(COLORS_SECTION, 'Series', DEF_SERIES_COLOR);
    FAuthorColor := iniFile.ReadInteger(COLORS_SECTION, 'Author', DEF_AUTHOR_COLOR);
    FSeriesBookColor := iniFile.ReadInteger(COLORS_SECTION, 'SeriesBook', DEF_SERIES_BOOK_COLOR);
    FBGColor := iniFile.ReadInteger(COLORS_SECTION, 'ASG Tree', DEF_BG_COLOR);
    FFontColor := iniFile.ReadInteger(COLORS_SECTION, 'Font', DEF_FONT_COLOR);

    FLocalColor := iniFile.ReadInteger(COLORS_SECTION, 'Downloaded', DEF_LOCAL_COLOR);
    FDeletedColor := iniFile.ReadInteger(COLORS_SECTION, 'Deleted', DEF_DELETED_COLOR);

    FFullTextSearch := iniFile.ReadBool(SEARCH_SECTION, 'FullText', False);

    LoadReaders(iniFile);

    LoadScripts(iniFile);
    FDefaultScript := iniFile.ReadInteger(SCRIPTS_SECTION, 'Default', 0);


    FShowToolbar := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowToolbar', True);
    FShowRusBar := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowRusABC', True);
    FShowEngBar := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowEngABC', True);
    FCompactAlphabet := iniFile.ReadBool(BEHAVIOR_SECTION, 'CompactAlphabet', True);
    FShowStatusBar := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowStatusBar', True);

    FShowInfoPanel := iniFile.ReadBool(BEHAVIOR_SECTION, 'CoverPanel', True);
    FShowBookCover := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowCover', True);
    FShowBookAnnotation := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowAnnotation', True);
    FFb2InfoPriority := iniFile.ReadBool(BEHAVIOR_SECTION, 'Fb2InfoPriority', False);

    FDoNotShowDeleted := iniFile.ReadBool(BEHAVIOR_SECTION, 'DoNotShowDeleted', True);
    FShowLocalOnly := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowLocalOnly', False);

    FShowSubGenreBooks := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowSubGenreBooks', True);
    FShowGenreCodes := iniFile.ReadBool(BEHAVIOR_SECTION, 'ShowGenreCodes', False);
    FCollapseMultiSeriesSearchResults := iniFile.ReadBool(
      BEHAVIOR_SECTION, 'CollapseMultiSeriesSearchResults', False);
    FMinimizeToTray := iniFile.ReadBool(BEHAVIOR_SECTION, 'MinimizeToTray', False);
    FAutoStartDwnld := iniFile.ReadBool(BEHAVIOR_SECTION, 'AutoStartDwnld', False);
    FAllowMixed := iniFile.ReadBool(BEHAVIOR_SECTION, 'AllowMixed', False);
    FAutoRunUpdate := iniFile.ReadBool(BEHAVIOR_SECTION, 'AutoRunUpdate', False);

    FDeleteDeleted := iniFile.ReadBool(BEHAVIOR_SECTION, 'DeleteDeleted', False);
    FDeleteFiles := iniFile.ReadBool(BEHAVIOR_SECTION, 'DeleteFiles', False);
    FAutoLoadReview := iniFile.ReadBool(BEHAVIOR_SECTION, 'AutoLoadReview', True);
    FForceConvertToFBD := iniFile.ReadBool(BEHAVIOR_SECTION, 'ForceConvertToFBD', True);
    FOverwriteFB2Info := iniFile.ReadBool(BEHAVIOR_SECTION, 'OverwriteFB2Info', False);
    FFBDBookHeaderTemplate := iniFile.ReadString(BEHAVIOR_SECTION, 'BookHeaderTemplate', '%t');
    FSelectedIsChecked := iniFile.ReadBool(BEHAVIOR_SECTION, 'SelectedIsChecked', True);
    FIgnoreAbsentArchives := iniFile.ReadBool(BEHAVIOR_SECTION, 'IgnoreAbsentArchives', True);
    FConvertWebPToPNG := iniFile.ReadBool(BEHAVIOR_SECTION, 'ConvertWebPToPNG', True);
    FUseBuiltinReaderByDefault := iniFile.ReadBool(BEHAVIOR_SECTION, 'UseBuiltinReaderByDefault', True);



    FEnableSort := iniFile.ReadBool(FILE_SORT_SECTION, 'EnableFileSort', False);
    FImportDir := iniFile.ReadString(FILE_SORT_SECTION, 'InputFolder', '');

    FFB2FolderTemplate := iniFile.ReadString(FILE_SORT_SECTION, 'Fb2FolderTemplate', '');
    FFB2FileTemplate := iniFile.ReadString(FILE_SORT_SECTION, 'Fb2FileTemplate', '');

    FFBDFolderTemplate := iniFile.ReadString(FILE_SORT_SECTION, 'FBDFolderTemplate', '');
    FFBDFileTemplate := iniFile.ReadString(FILE_SORT_SECTION, 'FBDFileTemplate', '');

    LoadInitialDirs(iniFile);

    LoadUpdates;
  finally
    iniFile.Free;
  end;
end;

procedure TMHLSettings.SaveSettings;
begin
  WriteSettings(FScripts, FDefaultScript);
end;

procedure TMHLSettings.SaveProgramUpdateCheckTime;
var Ini: TMemIniFile;
begin
  Ini:=TMemIniFile.Create(GetSettingsFileName,TEncoding.UTF8);
  try
    Ini.WriteDateTime(SYSTEM_SECTION,'ProgramUpdateLastCheckUTC',FProgramUpdateLastCheckUTC);
    SaveMemIniFileAtomically(Ini);
  finally Ini.Free; end;
end;

procedure TMHLSettings.SaveSettingsWithScripts(var EditedScripts: TScripts;
  DefaultScriptIndex: Integer);
begin
  WriteSettings(EditedScripts, DefaultScriptIndex);
  var PreviousScripts := FScripts;
  FScripts := EditedScripts;
  EditedScripts := PreviousScripts;
  FDefaultScript := DefaultScriptIndex;
end;

procedure TMHLSettings.WriteSettings(ScriptsToWrite: TScripts; DefaultScriptIndex: Integer);
var
  iniFile: TMemIniFile;
begin
  iniFile := TMemIniFile.Create(GetSettingsFileName, TEncoding.UTF8);
  try
    iniFile.EraseSection('SettingsPageNames');
    for var I := 0 to FSettingsPageNames.Count - 1 do
      iniFile.WriteString('SettingsPageNames', FSettingsPageNames.Names[I], FSettingsPageNames.ValueFromIndex[I]);
    iniFile.WriteString(PATH_SECTION, 'Device', FDeviceDir);
    iniFile.WriteString(PATH_SECTION, 'Read', FReadDir);
    iniFile.WriteString(PATH_SECTION, 'Update', FUpdateDir);
    iniFile.WriteString(PATH_SECTION, 'GroupExport', FGroupExportDir);
    iniFile.WriteString(PATH_SECTION, 'SyncExport', FDeviceDir);

    iniFile.WriteInteger(SYSTEM_SECTION, 'ActiveCollection', FActiveCollection);
    iniFile.WriteInteger(INTERFACE_SECTION, 'RestoreBookViews', Ord(FRestoreBookViews));
    iniFile.WriteBool(SYSTEM_SECTION, 'CheckUpdates', FDoCheckUpdate);
    iniFile.WriteString(SYSTEM_SECTION, 'BookCachePreviousPath', FBookCachePreviousPath);
    iniFile.WriteString(SYSTEM_SECTION, 'BookCacheDirectory', FBookCacheDirectory);
    iniFile.WriteBool(SYSTEM_SECTION, 'CacheCoverThumbnails', FCacheCoverThumbnails);
    iniFile.WriteInteger(BEHAVIOR_SECTION, 'CoverGridSize', EnsureRange(FCoverGridSize,0,3));
    iniFile.WriteInteger(SYSTEM_SECTION, 'BookCacheLimitMB', FBookCacheLimitMB);
    iniFile.WriteInteger(SYSTEM_SECTION, 'BookCachePolicy', Ord(FBookCachePolicy));
    iniFile.WriteInteger(SYSTEM_SECTION, 'BookCacheKeepDays', FBookCacheKeepDays);
    iniFile.WriteBool(SYSTEM_SECTION, 'ClearBookCacheOnExit', FClearBookCacheOnExit);
    iniFile.WriteString(SYSTEM_SECTION, 'OptionalComponentUpdates', FOptionalComponentUpdates);
    iniFile.WriteInteger(SYSTEM_SECTION, 'ProgramUpdateMinutes', FProgramUpdateMinutes);
    iniFile.WriteDateTime(SYSTEM_SECTION, 'ProgramUpdateLastCheckUTC', FProgramUpdateLastCheckUTC);
    iniFile.WriteBool(SYSTEM_SECTION, 'CheckLibrusecUpdates', FCheckExternalLibUpdate);
    iniFile.WriteBool(SYSTEM_SECTION, 'PromptDevicePath', FPromptDevicePath);
    iniFile.WriteString(SYSTEM_SECTION, 'FolderTemplate', FFolderTemplate);
    iniFile.WriteString(SYSTEM_SECTION, 'SaveAsFolderTemplate', FSaveAsFolderTemplate);
    iniFile.WriteBool(SYSTEM_SECTION, 'SaveAsUseSubfolders', FSaveAsUseSubfolders);
    iniFile.WriteBool(SYSTEM_SECTION, 'SaveAsKeepSourceFormat', FSaveAsKeepSourceFormat);
    iniFile.WriteInteger(SYSTEM_SECTION, 'SaveAsLayout', EnsureRange(FSaveAsLayout, 0, 2));
    iniFile.WriteInteger(SYSTEM_SECTION, 'SaveAsNameCollision', Ord(FSaveAsNameCollision));
    iniFile.WriteString(SYSTEM_SECTION, 'FileNameTemplate', FFileNameTemplate);
    iniFile.WriteInteger(SYSTEM_SECTION, 'ExpFormat', Ord(FExportMode));
    iniFile.WriteBool(SYSTEM_SECTION, 'RemoveSquareBrackets', FRemoveSquareBrackets);
    iniFile.WriteInteger(SYSTEM_SECTION, 'TXTEncoding', Ord(FTXTEncoding));
    iniFile.WriteInteger(INTERFACE_SECTION, 'FontSize', FTreeFontSize);
    iniFile.WriteInteger(INTERFACE_SECTION, 'ShortFontSize', FShortFontSize);
    iniFile.WriteBool(INTERFACE_SECTION, 'AuthorInitials', FAuthorInitials);
    iniFile.WriteString(INTERFACE_SECTION, 'Locale', FLocale);
    iniFile.WriteInteger(INTERFACE_SECTION, 'ActivePage', FActivePage);

    iniFile.WriteInteger(INTERFACE_SECTION, 'WindowState', WindowState);

    iniFile.WriteInteger(INTERFACE_SECTION, 'FormHeight', FFormHeight);
    iniFile.WriteInteger(INTERFACE_SECTION, 'FormWidth', FFormWidth);
    iniFile.WriteInteger(INTERFACE_SECTION,'ExportImageQualityWidth',FExportImageQualityWidth);
    iniFile.WriteInteger(INTERFACE_SECTION,'ExportImageQualityHeight',FExportImageQualityHeight);
    iniFile.WriteInteger(INTERFACE_SECTION, 'FormTop', FFormTop);
    iniFile.WriteInteger(INTERFACE_SECTION, 'FormLeft', FFormLeft);

    iniFile.WriteInteger(INTERFACE_SECTION, 'InfoPanelHeight', FInfoPanelHeight);
    iniFile.WriteInteger(INTERFACE_SECTION, 'ManualInfoPanelHeight', FManualInfoPanelHeight);

    iniFile.WriteBool(INTERFACE_SECTION, 'BookSR', FBookSRCollapsed);
    iniFile.WriteBool(INTERFACE_SECTION, 'FileSR', FFileSRCollapsed);
    iniFile.WriteBool(INTERFACE_SECTION, 'OtherSR', FOtherSRCollapsed);
    iniFile.WriteBool(INTERFACE_SECTION, 'SearchMoreExpanded', FSearchMoreExpanded);
    iniFile.WriteBool(INTERFACE_SECTION, 'ShowEditToolBar', FEditToolBarVisible);
    iniFile.WriteBool(INTERFACE_SECTION, 'DarkTheme', FDarkTheme);
    SaveMHLThemePalettes(iniFile);
    iniFile.WriteBool(INTERFACE_SECTION, 'WindowsDarkThemeOfferDismissed', FWindowsDarkThemeOfferDismissed);

    SaveSplitters(iniFile);

    iniFile.WriteString(NETWORK_SECTION, 'proxy', FProxyServer);
    iniFile.WriteString(NETWORK_SECTION, 'proxy-user', FProxyUsername);
    iniFile.WriteString(NETWORK_SECTION, 'proxy-pass', EncodePassString(FProxyPassword));
    iniFile.WriteInteger(NETWORK_SECTION, 'proxy-port', FProxyPort);
    iniFile.WriteString(NETWORK_SECTION, 'update_server', FUpdateURL);
    iniFile.WriteString(NETWORK_SECTION, 'inpx-url', FInpxURL);

    iniFile.WriteBool(NETWORK_SECTION, 'use_error_log', FErrorLog);
    iniFile.WriteInteger(NETWORK_SECTION, 'time-out', FTimeOut);
    iniFile.WriteInteger(NETWORK_SECTION, 'read_time-out', FReadTimeOut);
    iniFile.WriteBool(NETWORK_SECTION, 'use_ie_settings', FUseIESettings);
    iniFile.WriteInteger(NETWORK_SECTION, 'dwnld_interval', FDwnldInterval);

    iniFile.WriteString(NETWORK_SECTION, 'lib-user', FLibUsername);
    iniFile.WriteString(NETWORK_SECTION, 'lib-pass', EncodePassString(FLibPassword));

    iniFile.WriteBool(NETWORK_SECTION, 'use_proxy_update', FUseProxyForUpdate);
    iniFile.WriteString(NETWORK_SECTION, 'proxyupdate', FProxyServerUpdate);
    iniFile.WriteString(NETWORK_SECTION, 'proxy-userupdate', FProxyUsernameUpdate);
    iniFile.WriteString(NETWORK_SECTION, 'proxy-passupdate', EncodePassString(FProxyPasswordUpdate));
    iniFile.WriteInteger(NETWORK_SECTION, 'proxy-portupdate', FProxyPortUpdate);
    iniFile.WriteInteger(NETWORK_SECTION, 'proxy-type', FProxyType);
    iniFile.WriteBool(NETWORK_SECTION, 'BookWebSearchYandex', FBookWebSearchYandex);


    iniFile.WriteInteger(COLORS_SECTION, 'Book', FBookColor);
    iniFile.WriteInteger(COLORS_SECTION, 'Series', FSeriesColor);
    iniFile.WriteInteger(COLORS_SECTION, 'Author', FAuthorColor);
    iniFile.WriteInteger(COLORS_SECTION, 'SeriesBook', FSeriesBookColor);
    iniFile.WriteInteger(COLORS_SECTION, 'ASG Tree', FBGColor);
    iniFile.WriteInteger(COLORS_SECTION, 'Font', FFontColor);

    iniFile.WriteInteger(COLORS_SECTION, 'Downloaded', FLocalColor);
    iniFile.WriteInteger(COLORS_SECTION, 'Deleted', FDeletedColor);

    iniFile.WriteBool(SEARCH_SECTION, 'FullText', FFullTextSearch);

    SaveReaders(iniFile);

    SaveScripts(iniFile, ScriptsToWrite);
    iniFile.WriteInteger(SCRIPTS_SECTION, 'Default', DefaultScriptIndex);


    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowToolbar', FShowToolbar);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowRusABC', FShowRusBar);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowEngABC', FShowEngBar);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'CompactAlphabet', FCompactAlphabet);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowStatusBar', FShowStatusBar);

    iniFile.WriteBool(BEHAVIOR_SECTION, 'DoNotShowDeleted', FDoNotShowDeleted);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowLocalOnly', FShowLocalOnly);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'CoverPanel', FShowInfoPanel);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowCover', FShowBookCover);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowAnnotation', FShowBookAnnotation);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'Fb2InfoPriority', FFb2InfoPriority);

    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowSubGenreBooks', FShowSubGenreBooks);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ShowGenreCodes', FShowGenreCodes);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'CollapseMultiSeriesSearchResults',
      FCollapseMultiSeriesSearchResults);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'MinimizeToTray', FMinimizeToTray);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'AutoStartDwnld', FAutoStartDwnld);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'AllowMixed', FAllowMixed);

    iniFile.WriteBool(BEHAVIOR_SECTION, 'AutoRunUpdate', FAutoRunUpdate);

    iniFile.WriteBool(BEHAVIOR_SECTION, 'DeleteDeleted', FDeleteDeleted);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'DeleteFiles', FDeleteFiles);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'AutoLoadReview', FAutoLoadReview);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ForceConvertToFBD', FForceConvertToFBD);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'OverwriteFB2Info', FOverwriteFB2Info);
    iniFile.WriteString(BEHAVIOR_SECTION, 'BookHeaderTemplate', FFBDBookHeaderTemplate);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'SelectedIsChecked', FSelectedIsChecked);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'IgnoreAbsentArchives', FIgnoreAbsentArchives);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'ConvertWebPToPNG', FConvertWebPToPNG);
    iniFile.WriteBool(BEHAVIOR_SECTION, 'UseBuiltinReaderByDefault', FUseBuiltinReaderByDefault);

    iniFile.WriteBool(FILE_SORT_SECTION, 'EnableFileSort', FEnableSort);
    iniFile.WriteString(FILE_SORT_SECTION, 'InputFolder', FImportDir);

    iniFile.WriteString(FILE_SORT_SECTION, 'Fb2FolderTemplate', FFB2FolderTemplate);
    iniFile.WriteString(FILE_SORT_SECTION, 'Fb2FileTemplate', FFB2FileTemplate);

    iniFile.WriteString(FILE_SORT_SECTION, 'FBDFolderTemplate', FFBDFolderTemplate);
    iniFile.WriteString(FILE_SORT_SECTION, 'FBDFileTemplate', FFBDFileTemplate);

    SaveInitialDirs(iniFile);
    SaveMemIniFileAtomically(iniFile);
  finally
    iniFile.Free;
  end;
end;

procedure TMHLSettings.LoadSplitters(iniFile: TMemIniFile);
var
  i: Integer;
  slHelper: TStringList;
begin
  slHelper := TIniStringList.Create;
  try
    slHelper.DelimitedText := iniFile.ReadString(INTERFACE_SECTION, 'Splitters', '250;250;250;250;250');
    SetLength(FSplitters, 7);
    for i := 0 to High(FSplitters) do FSplitters[i] := 250;
    for i := 0 to Min(slHelper.Count, Length(FSplitters)) - 1 do
      FSplitters[i] := StrToIntDef(slHelper[i], 250);

    slHelper.DelimitedText := iniFile.ReadString(INTERFACE_SECTION, 'TreeModes', '0;1;0;1;0;1');
    SetLength(FTreeModes, PAGE_PUBLISHERS + 1);
    FTreeModes[PAGE_PUBLISHERS] := tmFlat;
    FTreeModes[6] := tmFlat;
    for i := 0 to Min(slHelper.Count, Length(FTreeModes)) - 1 do
      case StrToIntDef(slHelper[i], 0) of
        0: FTreeModes[i] := tmTree;
        1: FTreeModes[i] := tmFlat;
      end;
  finally
    slHelper.Free;
  end;
end;

procedure TMHLSettings.LoadUpdates;
var
  I: Integer;
  sl: TStringList;
  slHelper: TStringList;
  INIFile: TMemIniFile;
begin
  FUpdateList.Clear;

  FUpdateList.URL := FUpdateURL;

  INIFile := TMemIniFile.Create(SystemFileName[sfCollectionsStore]);
  try
    INIFile.Encoding := TEncoding.UTF8;
    sl := TStringList.Create;
    try
      iniFile.ReadSection(UPDATES_SECTION, sl);
      if sl.Count > 0 then
      begin
        slHelper := TIniStringList.Create;
        try
          for I := 0 to sl.Count - 1 do
          begin
            if Pos(UPDATE_KEY_PREFIX, sl[I]) = 1 then
            begin
              slHelper.DelimitedText := iniFile.ReadString(UPDATES_SECTION, sl[I], '');
              if slHelper.Count > 5 then
                FUpdateList.Add(slHelper[0], slHelper[1], slHelper[2], slHelper[3], StrToBool(slHelper[4]), StrToInt(slHelper[5]));
            end;
          end;
        finally
          slHelper.Free;
        end;
      end
      else
      begin
        FUpdateList.Add('Lib.rus.ec [FB2]',        '', 'last_librusec.info',       'librusec_update.zip',       True,  CT_EXTERNAL_LOCAL_FB);
        FUpdateList.Add('Lib.rus.ec [FB2]',        '', '',                         'daily_update.zip',          False, CT_EXTERNAL_LOCAL_FB);
        FUpdateList.Add('Lib.rus.ec OnLine [FB2]', '', 'last_librusec.info',       'librusec_update.zip',       True,  CT_EXTERNAL_ONLINE_FB);
        FUpdateList.Add('Lib.rus.ec OnLine [FB2]', '', 'last_extra.info',          'extra_update.zip',          False, CT_EXTERNAL_ONLINE_FB);
        FUpdateList.Add('Lib.rus.ec [USR]',        '', 'last_usr.info',            'usr_update.zip',            True,  CT_EXTERNAL_LOCAL_NONFB);
        FUpdateList.Add('Flibusta OnLine [FB2]',   '', 'last_flibusta.info',       'flubusta_update.zip',       True,  CT_EXTERNAL_ONLINE_FB);
        FUpdateList.Add('Flibusta OnLine [FB2]',   '', 'last_flibusta_extra.info', 'flibusta_extra_update.zip', False, CT_EXTERNAL_ONLINE_FB);
      end;
    finally
      sl.Free;
    end;
  finally
    iniFile.Free;
  end;
end;

procedure TMHLSettings.SaveSplitters(iniFile: TMemIniFile);
var
  Splitter: Integer;
  Mode: TTreeMode;
  sl: TStringList;
begin
  sl := TIniStringList.Create;
  try
    for Splitter in FSplitters do
      sl.Add(IntToStr(Splitter));
    iniFile.WriteString(INTERFACE_SECTION, 'Splitters', sl.DelimitedText);

    sl.Clear;

    for Mode in FTreeModes do
      sl.Add(IntToStr(Ord(Mode)));
    iniFile.WriteString(INTERFACE_SECTION, 'TreeModes', sl.DelimitedText);
  finally
    sl.Free;
  end;
end;

procedure TMHLSettings.LoadReaders(iniFile: TMemIniFile);
const
  LEGACY_ALREADER_PATH = 'AlReader\AlReader2.exe';
  BUNDLED_ALREADER_PATH = 'Readers\AlReader\AlReader2.exe';
  BUNDLED_SUMATRA_PATH = 'Readers\SumatraPDF\SumatraPDF.exe';
  ALREADER_EXTENSIONS: array [0 .. 7] of string =
    ('fb2', 'fbd', 'doc', 'docx', 'rtf', 'txt', 'htm', 'html');
  SUMATRA_EXTENSIONS: array [0 .. 20] of string =
    ('pdf', 'epub', 'mobi', 'azw', 'azw3', 'prc', 'pdb',
     'cbz', 'cbr', 'djvu', 'djv', 'chm', 'xps',
     'jpg', 'jpeg', 'png', 'gif', 'tif', 'tiff', 'webp', 'xml');
var
  I: Integer;
  sl: TStringList;
  slHelper: TStringList;
  Reader: TReaderDesc;

  function BundledReaderExists(const RelativePath: string): Boolean;
  begin
    Result := FileExists(FAppPath + RelativePath);
  end;

  procedure EnsureBundledReader(const Extension, RelativePath: string);
  begin
    Reader := FReaders.Find(Extension);
    if Reader = nil then
      FReaders.Add(Extension, RelativePath)
    else if Reader.Path = '' then
      Reader.Path := RelativePath;
  end;

  function IsDefaultSumatraExtension(const Extension: string): Boolean;
  var
    ExtensionIndex: Integer;
  begin
    Result := False;
    for ExtensionIndex := Low(SUMATRA_EXTENSIONS) to High(SUMATRA_EXTENSIONS) do
      if SameText(Extension, SUMATRA_EXTENSIONS[ExtensionIndex]) then
        Exit(True);
  end;
begin
  FReaders.Clear;

  sl := TStringList.Create;
  try
    iniFile.ReadSection(READERS_SECTION, sl);
    if sl.Count > 0 then
    begin
      slHelper := TIniStringList.Create;
      try
        for I := 0 to sl.Count - 1 do
        begin
          if Pos(READER_KEY_PREFIX, sl[I]) = 1 then
          begin
            slHelper.DelimitedText := iniFile.ReadString(READERS_SECTION, sl[I], '');
            if slHelper.Count = 2 then
              FReaders.Add(slHelper[0], slHelper[1]);
          end;
        end;
      finally
        slHelper.Free;
      end;
    end
    else
    begin
      // Добавим штатные читалки по умолчанию. Пути сохраняются и тогда, когда
      // папка Readers случайно удалена: при открытии пользователь увидит
      // точное имя отсутствующей программы, а не неясную ошибку ассоциации
      // Windows.
      for I := Low(ALREADER_EXTENSIONS) to High(ALREADER_EXTENSIONS) do
        FReaders.Add(ALREADER_EXTENSIONS[I], BUNDLED_ALREADER_PATH);
      for I := Low(SUMATRA_EXTENSIONS) to High(SUMATRA_EXTENSIONS) do
        FReaders.Add(SUMATRA_EXTENSIONS[I], BUNDLED_SUMATRA_PATH);
    end;

    // В старых переносимых поставках AlReader лежал непосредственно в папке
    // программы. Переходим на новое расположение Readers, не меняя явно
    // выбранные пользователем относительные и абсолютные пути.
    if BundledReaderExists(BUNDLED_ALREADER_PATH) then
    begin
      for I := 0 to FReaders.Count - 1 do
        if SameText(FReaders[I].Path, LEGACY_ALREADER_PATH) then
          FReaders[I].Path := BUNDLED_ALREADER_PATH;
      for I := Low(ALREADER_EXTENSIONS) to High(ALREADER_EXTENSIONS) do
        EnsureBundledReader(ALREADER_EXTENSIONS[I], BUNDLED_ALREADER_PATH);
    end;

    // SumatraPDF покрывает проверенные документы, электронные книги, комиксы и
    // графические форматы. Обычные архивы ZIP/RAR/7z/TAR намеренно оставляем
    // файловым ассоциациям Windows: в библиотеке они не обязательно содержат
    // изображения, которые умеет показывать SumatraPDF. В существующих
    // настройках добавляем только отсутствующие строки и заменяем старые
    // пустые заглушки; явный выбор пользователя остаётся нетронутым.
    if BundledReaderExists(BUNDLED_SUMATRA_PATH) then
    begin
      // В одной из тестовых сборок SumatraPDF была назначена слишком широко,
      // включая обычные архивы. Удаляем только автоматически созданные строки
      // с нашим точным комплектным путём; любой другой путь пользователя не
      // затрагивается.
      for I := FReaders.Count - 1 downto 0 do
        if SameText(FReaders[I].Path, BUNDLED_SUMATRA_PATH) and
          (not IsDefaultSumatraExtension(FReaders[I].Extension)) then
          FReaders[I].Free;

      for I := Low(SUMATRA_EXTENSIONS) to High(SUMATRA_EXTENSIONS) do
        EnsureBundledReader(SUMATRA_EXTENSIONS[I], BUNDLED_SUMATRA_PATH);
    end;
  finally
    sl.Free;
  end;
end;

procedure TMHLSettings.SaveReaders(iniFile: TMemIniFile);
var
  I: Integer;
  sl: TStringList;
begin
  iniFile.EraseSection(READERS_SECTION);

  if FReaders.Count > 0 then
  begin
    sl := TIniStringList.Create;
    try
      for I := 0 to FReaders.Count - 1 do
      begin
        sl.Clear;
        sl.Add(FReaders[I].Extension);
        sl.Add(FReaders[I].Path);

        iniFile.WriteString(READERS_SECTION, Format('%s%u', [READER_KEY_PREFIX, I]), sl.DelimitedText);
      end;
    finally
      sl.Free;
    end;
  end;
end;

procedure TMHLSettings.LoadScripts(iniFile: TMemIniFile);
var
  I: Integer;
  sl: TStringList;
  slHelper: TStringList;
  S: string;
begin
  FScripts.Clear;

  sl := TStringList.Create;
  try
    iniFile.ReadSection(SCRIPTS_SECTION, sl);
    if sl.Count > 0 then
    begin
      slHelper := TIniStringList.Create;
      try
        for I := 0 to sl.Count - 1 do
        begin
          if Pos(SCRIPT_KEY_PREFIX, sl[I]) = 1 then
          begin
            S := iniFile.ReadString(SCRIPTS_SECTION, sl[I], '');
            slHelper.DelimitedText := S;
            if slHelper.Count = 3 then
              FScripts.Add(slHelper[0], slHelper[1], slHelper[2],
                iniFile.ReadBool('SCRIPT_OPTIONS', 'Standalone.' + sl[I], False));
          end;
        end;
      finally
        slHelper.Free;
      end;
    end;
  finally
    sl.Free;
  end;
end;

procedure TMHLSettings.SaveScripts(iniFile: TMemIniFile; ScriptsToWrite: TScripts);
var
  I: Integer;
  sl: TStringList;
begin
  iniFile.EraseSection(SCRIPTS_SECTION);
  iniFile.EraseSection('SCRIPT_OPTIONS');

  if ScriptsToWrite.Count > 0 then
  begin
    sl := TIniStringList.Create;
    try
      for I := 0 to ScriptsToWrite.Count - 1 do
      begin
        sl.Clear;
        sl.Add(ScriptsToWrite[I].Title);
        sl.Add(ScriptsToWrite[I].Path);
        sl.Add(ScriptsToWrite[I].Params);

        iniFile.WriteString(SCRIPTS_SECTION, Format('%s%u', [SCRIPT_KEY_PREFIX, I]), sl.DelimitedText);
        if ScriptsToWrite[I].Standalone then
          iniFile.WriteBool('SCRIPT_OPTIONS', 'Standalone.' + Format('%s%u', [SCRIPT_KEY_PREFIX, I]), True);
      end;
    finally
      sl.Free;
    end;
  end;
end;

function TMHLSettings.GetDataPath: string;
begin
  Assert(FDataDir <> '');
  Result := IncludeTrailingPathDelimiter(FDataDir);
end;

function TMHLSettings.MHLGetTempPath: string;
begin
  Assert(FTempDir <> '');
  Result := IncludeTrailingPathDelimiter(FTempDir);
end;

procedure TMHLSettings.SetUpdateDir(const Value: string);
begin
  FUpdateDir := SafeGetDirName(Value);
end;

function TMHLSettings.GetUpdatePath: string;
begin
  if (FUpdateDir = '') or not TDirectory.Exists(FUpdateDir) then
    Result := WorkPath
  else
    Result := IncludeTrailingPathDelimiter(FUpdateDir);
end;

function TMHLSettings.GetLibraryUpdateWorkPath:string;
begin
  if FUpdateDir='' then Result:=WorkPath
  else Result:=IncludeTrailingPathDelimiter(FUpdateDir);
  if not TDirectory.Exists(Result) then
    raise EDirectoryNotFoundException.Create('Недоступна рабочая папка проверки индекса: '+Result+sLineBreak+
      'Подключите диск или выберите «Папку с обновлениями» в настройках «Папки/Устройства», затем повторите проверку.');
end;

procedure TMHLSettings.SetImportDir(const Value: string);
begin
  FImportDir := SafeGetDirName(Value);
end;

function TMHLSettings.GetImportPath: string;
begin
  Assert(FImportDir <> '');
  Result := SafeGetPath(FImportDir);
end;

function TMHLSettings.GetWorkPath: string;
begin
  Assert(FWorkDir <> '');
  Result := IncludeTrailingPathDelimiter(FWorkDir);
end;

function TMHLSettings.GetDevicePath: string;
begin
  Assert(FDeviceDir <> '');
  Result := IncludeTrailingPathDelimiter(FDeviceDir);
end;

procedure TMHLSettings.SetDeviceDir(const Value: string);
begin
  // Preserve device parsing names as returned by the Shell picker. They are
  // not ordinary filesystem paths and must survive a settings round trip.
  if Value.StartsWith('::{') or Value.StartsWith('shell:',True) or
    Value.StartsWith('\\?\') then FDeviceDir:=Value
  else FDeviceDir := SafeGetDirName(Value);
end;

function TMHLSettings.DistributionFile(const RelativeName, LegacyName: string): string;
begin
  Result := AppPath + RelativeName;
  if not FileExists(Result) and FileExists(AppPath + LegacyName) then
    Result := AppPath + LegacyName;
end;

function TMHLSettings.LocalisedSystemFile(const BaseName: string): string;
var
  Candidate: string;
begin
  Result := DistributionFile(GENRELIST_DIR_NAME + BaseName, BaseName);

  if FLocale = '' then
    Exit;

  Candidate := ChangeFileExt(BaseName, '')
    + '_' + FLocale
    + ExtractFileExt(BaseName);
  Candidate := DistributionFile(GENRELIST_DIR_NAME + Candidate, Candidate);

  if FileExists(Candidate) then
    Result := Candidate;
end;

// Russian Help\index.html. Callers derive the whole help directory from this
function TMHLSettings.LocalisedHelpIndex: string;
var
  Candidate: string;
begin
  Result := AppPath + APP_HELP_FILENAME;

  if FLocale = '' then
    Exit;

  Candidate := AppPath + APP_HELP_DIR_NAME + PathDelim + FLocale + PathDelim
    + APP_HELP_INDEX;

  if FileExists(Candidate) then
    Result := Candidate;
end;

function TMHLSettings.GetSystemFileName(fileType: TMHLSystemFile): string;
begin
  case fileType of
    sfSystemDB: Result := DataPath + FDbsFileName;
    sfGenresFB2: Result := LocalisedSystemFile(GENRES_FB2_FILENAME);
    sfGenresNonFB2: Result := LocalisedSystemFile(GENRES_NONFB2_FILENAME);
    sfServerErrorLog: Result := WorkPath + SERVER_ERRORLOG_FILENAME;
    sfAppHelp: Result := LocalisedHelpIndex;
    sfAppVerInfo: Result := WorkPath + PROGRAM_VERINFO_FILENAME;
    sfColumnsStore: Result := WorkPath + COLUMNS_STORE_FILENAME;
    sfDownloadsStore: Result := WorkPath + DOWNLOADS_STORE_FILENAME;
    sfDownloadErrorLog: Result := WorkPath + DOWNLOAD_ERRORLOG_FILENAME;
    sfExportErrorLog: Result := WorkPath + EXPORT_ERRORLOG_FILENAME;
    sfCollectionsStore: Result := WorkPath + COLLECTIONS_FILENAME;
    sfPresets: Result := WorkPath + PRESETS_FILENAME;
    sfUpdateLog: Result := WorkPath + UPDATE_LOGFILE;
    sfComponentHistory: Result := DistributionFile('tools\updates\COMPONENTS.json', 'COMPONENTS.json');
    sfProgramChanges: Result := DistributionFile('Help\CHANGES.txt', 'CHANGES.txt');
  else
    Assert(False);
  end;
end;

procedure TMHLSettings.LoadInitialDirs(iniFile: TMemIniFile);
var
  I: Integer;
  sl: TStringList;
begin
  FInitialDirs.Clear;

  sl := TStringList.Create;
  try
    iniFile.ReadSection(INITIAL_DIRS_SECTION, sl);
    for I := 0 to sl.Count - 1 do
      FInitialDirs.Values[sl[I]] := iniFile.ReadString(INITIAL_DIRS_SECTION, sl[I], '');
  finally
    sl.Free;
  end;
end;

procedure TMHLSettings.SaveInitialDirs(iniFile: TMemIniFile);
var
  I: Integer;
begin
  iniFile.EraseSection(INITIAL_DIRS_SECTION);

  for I := 0 to FInitialDirs.Count - 1 do
    iniFile.WriteString(INITIAL_DIRS_SECTION, FInitialDirs.Names[I], FInitialDirs.ValueFromIndex[I]);
end;

function TMHLSettings.GetInitialDir(const key: string): string;
begin
  Result := FInitialDirs.Values[key];
end;

procedure TMHLSettings.SetInitialDir(const key, Value: string);
begin
  FInitialDirs.Values[key] := Value;
end;

function TMHLSettings.GetReadPath: string;
begin
  if (FReadDir = '') or not TDirectory.Exists(FReadDir) then
    Result := TempPath
  else
    Result := SafeGetPath(FReadDir);
end;

procedure TMHLSettings.SetReadDir(const Value: string);
begin
  FReadDir := SafeGetDirName(Value);
end;

function TMHLSettings.ExpandCollectionRoot(const rootFolder: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ExpandFileNameEx(WorkPath, rootFolder));
end;

function TMHLSettings.ExpandCollectionFileName(const FileName: string): string;
begin
  Result := FileName;
  if '' = ExtractFileExt(Result) then
    Result := ChangeFileExt(Result, COLLECTION_EXTENSION);
  Result := ExpandFileNameEx(DataPath, Result);
end;

end.
