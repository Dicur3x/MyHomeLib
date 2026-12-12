(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Authors Oleksiy Penkov   oleksiy.penkov@gmail.com
  *         Nick Rymanov     nrymanov@gmail.com
  *         Matvienko Sergei matv84@mail.ru
  * Created                  20.08.2008
  * Description
  *
  * $Id: frm_settings.pas 1166 2014-05-22 03:09:17Z koreec $
  *
  * History
  *
  ****************************************************************************** *)

unit frm_settings;

interface

uses
  Windows,
  Messages,
  SysUtils,
  Variants,
  Classes,
  Graphics,
  Controls,
  Forms,
  Dialogs,
  StdCtrls,
  Mask,
  ExtCtrls,
  ComCtrls,
  ImgList,
  Vcl.Menus,
  unit_AutoCompleteEdit, unit_MHLThemePalette, unit_Scripts;

type
  TfrmSettings = class(TForm)
    pcSetPages: TPageControl;
    tsDevices: TTabSheet;
    tsReaders: TTabSheet;
    tsInterface: TTabSheet;
    dlgColors: TColorDialog;
    tsInternet: TTabSheet;
    lblBookWebSearch: TLabel;
    cbBookWebSearch: TComboBox;
    btnWebSearchSites: TButton;
    lvReaders: TListView;
    btnDeleteExt: TButton;
    btnChangeExt: TButton;
    btnAddExt: TButton;
    pnCT: TPanel;
    pnBS: TPanel;
    pnCS: TPanel;
    pnCA: TPanel;
    edShortFontSize: TEdit;
    Label9: TLabel;
    Label7: TLabel;
    edFontSize: TEdit;
    Button1: TButton;
    cbCheckColUpdate: TCheckBox;
    cbUpdates: TCheckBox;
    cbProgramInterval: TComboBox;
    edProgramInterval: TEdit;
    udProgramInterval: TUpDown;
    cbProgramIntervalUnit: TComboBox;
    lblProgramInterval: TLabel;
    tvSections: TTreeView;
    tsScripts: TTabSheet;
    lvScripts: TListView;
    cbDefaultAction: TComboBox;
    tsBehavour: TTabSheet;
    cbShowSubGenreBooks: TCheckBox;
    cbShowGenreCodes: TCheckBox;
    cbMinimizeToTray: TCheckBox;
    cbAutoStartDwnld: TCheckBox;
    cbAllowMixedCollections: TCheckBox;
    pnDownloadedFontColor: TPanel;
    pnDeletedFontColor: TPanel;
    edTimeOut: TEdit;
    RzLabel7: TLabel;
    edReadTimeOut: TEdit;
    RzLabel8: TLabel;
    edDwnldInterval: TEdit;
    RzLabel9: TLabel;
    cbAutoRunUpdate: TCheckBox;
    cbDeleteDeleted: TCheckBox;
    cbAutoLoadReview: TCheckBox;
    tsFileSort: TTabSheet;
    Label2: TLabel;
    Label3: TLabel;
    edFBDFolderTemplate: TEdit;
    edFBDFileTemplate: TEdit;
    Label4: TLabel;
    Label8: TLabel;
    edFB2FolderTemplate: TEdit;
    edFB2FileTemplate: TEdit;
    cbEnableFileSort: TCheckBox;
    edImportFolder: TMHLAutoCompleteEdit;
    cbDeleteFiles: TCheckBox;
    Label10: TLabel;
    cbOverwriteFB2Info: TCheckBox;
    edTitleTemplate: TEdit;
    pnButtons: TPanel;
    btnOk: TButton;
    btnCancel: TButton;
    btnHelp: TButton;
    btnReset: TButton;
    Panel1: TPanel;
    Label11: TLabel;
    Panel2: TPanel;
    btnAddScript: TButton;
    btnEditScript: TButton;
    btnDeleteScript: TButton;
    Label12: TLabel;
    Label13: TLabel;
    Label14: TLabel;
    pnDeviceOptions: TPanel;
    edDeviceDir: TMHLAutoCompleteEdit;
    btnDeviceDir: TButton;
    pnReadDir: TPanel;
    Label15: TLabel;
    edReadDir: TMHLAutoCompleteEdit;
    btnSelectReadDir: TButton;
    cbPromptPath: TCheckBox;
    Label16: TLabel;
    pnDeviceDir: TPanel;
    pnFileFormat: TPanel;
    Label17: TLabel;
    rgDeviceFormat: TComboBox;
    pnNameFormat: TPanel;
    Label18: TLabel;
    Label19: TLabel;
    Label20: TLabel;
    btnFolderTemplate: TButton;
    btnFileNameTemplate: TButton;
    edFolderTemplate: TEdit;
    edFileNameTemplate: TEdit;
    cbSaveAsSubfolders: TCheckBox;
    pnOtherOpt: TPanel;
    Label5: TLabel;
    cbSquareFilter: TCheckBox;
    cbTXTEncoding: TComboBox;
    Label1: TLabel;
    Panel3: TPanel;
    Label6: TLabel;
    btnTitleTemplate: TButton;
    Panel4: TPanel;
    Label21: TLabel;
    btnImportFolder: TButton;
    Label22: TLabel;
    Label23: TLabel;
    Label24: TLabel;
    btnFB2FolderTemplate: TButton;
    btnFB2FileTemplate: TButton;
    btnFBDFileTemplate: TButton;
    btnFBDFolderTemplate: TButton;
    Panel7: TPanel;
    Label27: TLabel;
    Label26: TLabel;
    edUpdateDir: TMHLAutoCompleteEdit;
    btnUpdateDir: TButton;
    Label28: TLabel;
    edINPXUrl: TMHLAutoCompleteEdit;
    Label29: TLabel;
    edUpdates: TMHLAutoCompleteEdit;
    Panel6: TPanel;
    Label30: TLabel;
    udTimeOut: TUpDown;
    udReadTimeOut: TUpDown;
    udDwnldInterval: TUpDown;
    Panel8: TPanel;
    Label31: TLabel;
    udFontSize: TUpDown;
    udShortFontSize: TUpDown;
    pnDefaultFontColor: TPanel;
    btnDownloadedFontColor: TButton;
    btnDeletedFontColor: TButton;
    Panel10: TPanel;
    Label32: TLabel;
    btnCA: TButton;
    btnCS: TButton;
    btnCT: TButton;
    btnBS: TButton;
    pnASG: TPanel;
    btnASG: TButton;
    cbSelectedIsChecked: TCheckBox;
    Panel9: TPanel;
    tsProxy: TTabSheet;
    cbUseIESettings: TCheckBox;
    lblProxyServer: TLabel;
    edProxyServer: TEdit;
    lblProxyPort: TLabel;
    edProxyPort: TEdit;
    edProxyPassword: TEdit;
    lblProxyPassword: TLabel;
    edProxyUsername: TEdit;
    lblProxyUser: TLabel;
    Label33: TLabel;
    rbDNotUseProxyForUpdate: TRadioButton;
    rbUseProxyForUpdate: TRadioButton;
    lblProxyServerUpdate: TLabel;
    edProxyServerUpdate: TEdit;
    lblProxyPortUpdate: TLabel;
    edProxyPortUpdate: TEdit;
    edProxyPasswordUpdate: TEdit;
    lblProxyPasswordUpdate: TLabel;
    edProxyUsernameUpdate: TEdit;
    lblProxyUserUpdate: TLabel;
    lbProxyType: TLabel;
    cbProxyType: TComboBox;
    cbIgnoreArchives: TCheckBox;
    cbConvertWebPToPNG: TCheckBox;
    Label25: TLabel;

    procedure SaveSettingsClick(Sender: TObject);
    procedure ProgramIntervalChanged(Sender: TObject);
    procedure ShowHelpClick(Sender: TObject);

    procedure tvSectionsChange(Sender: TObject; Node: TTreeNode);

    procedure SetBackgroundColor(Sender: TObject);
    procedure SetDefaultFontColor(Sender: TObject);
    procedure SetCustomFontColor(Sender: TObject);

    procedure btnAddExtClick(Sender: TObject);
    procedure btnChangeExtClick(Sender: TObject);
    procedure btnDeleteExtClick(Sender: TObject);

    procedure btnAddScriptClick(Sender: TObject);
    procedure btnEditScriptClick(Sender: TObject);
    procedure btnDeleteScriptClick(Sender: TObject);

    procedure FormShow(Sender: TObject);
    procedure cbUseIESettingsClick(Sender: TObject);
    procedure cbOverwriteFB2InfoClick(Sender: TObject);
    procedure EditFolderTemplate(Sender: TObject);
    procedure EditFileNameTemplate(Sender: TObject);
    procedure SelectFolder(Sender: TObject);
    procedure EditTextTemplate(Sender: TObject);
    procedure cbEnableFileSortClick(Sender: TObject);
    procedure cbPromptPathClick(Sender: TObject);
    procedure SaveAsFoldersClick(Sender: TObject);
    procedure edTimeOutChange(Sender: TObject);
    procedure CheckNumValue(Sender: TObject);
    procedure rbUseProxyForUpdateClick(Sender: TObject);
    procedure cbIgnoreArchivesClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure WebSearchSitesClick(Sender: TObject);

  private
    FDefaultSectionNames: TArray<string>;
    FInterfaceColors: TMHLThemePalettes;
    FRestoreBookViews: TComboBox;
    FUseBuiltinReader: TCheckBox;
    FCachePage: TTabSheet;
    FCacheLimit, FCacheDirectory, FCacheResolved: TEdit;
    FCacheFolderButton: TButton;
    FCacheFolderMenu: TPopupMenu;
    FCacheLocationInfo, FCacheDirectoryLabel, FCacheResolvedLabel: TLabel;
    FCacheLayoutLocked: Boolean;
    FCacheLayoutPPI: Integer;
    FCacheUnit, FCachePolicy: TComboBox;
    FCacheDays: TEdit;
    FCacheDaysLabel: TLabel;
    FCacheExit, FCacheCoverThumbnails: TCheckBox;
    FCacheUsage: TLabel;
    FCacheTimer: TTimer;
    procedure InterfaceColorsClick(Sender: TObject);
    procedure RenameSectionClick(Sender: TObject);
    procedure ReaderModeChanged(Sender: TObject);
    procedure ChooseCacheDirectory(Sender: TObject);
    procedure BrowseCacheDirectory;
    procedure CacheFolderPresetClick(Sender: TObject);
    procedure CacheDirectoryChanged(Sender: TObject);
    procedure LayoutCacheControls(TargetPPI: Integer = 0);
    procedure CacheUsageUpdate(Sender: TObject);
    procedure LoadCacheSettings;
    procedure ClearCacheClick(Sender: TObject);
    procedure CacheTransferClick(Sender: TObject);
    function CacheLimitMB(out Value: Integer): Boolean;
    procedure CachePolicyChanged(Sender: TObject);
    procedure SetPanelFontColor(Value: Graphics.TColor);

    procedure ResetDevicesTab;
    procedure ResetInterfaceTab;

    procedure EditReader(AItem: TListItem);
    procedure EditScript(AItem: TListItem);
    procedure ScriptGuideHelp(Sender: TObject);

    procedure SaveReaders;
    function CollectScripts: TScripts;
    procedure ApplySettings;

  protected
    procedure DoCreate; override;
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; IsDpiChange: Boolean); override;

  public
    procedure ScaleForPPI(NewPPI: Integer); override;
    procedure LoadSetting;
    procedure SaveSettings;
  end;

implementation

uses
  StrUtils,
  Character,
  unit_BookCache, System.Math, System.IOUtils, System.Types, unit_MHLTheme,
  unit_HelpTopics,
  unit_Globals,
  unit_Readers,
  frm_edit_reader,
  frm_edit_script,
  unit_Settings,
  dm_user,
  unit_Helpers,
  frm_create_mask,
  unit_Templater,
  unit_Localization, Vcl.FileCtrl, unit_BookSavePolicy, frm_InterfaceColors, unit_FirstUseGuide, unit_ProgramUpdates,
  frm_WebSearchSites, unit_WebSearchSites;

type
  TCachePageControlAccess = class(TPageControl);

resourcestring
  rstrStandart = 'Стандартное';
  rstrNeedTemplate = 'Необходимо установить шаблон для заголовка книги в разделе "Разное"';
  rstrChangeFileType = 'Изменение типа файлов';
  rstrAddFileType = 'Добавление типа файлов';
  rstrTypeAlreadyInTheList = 'Тип "%s" уже есть в списке!';
  rstrChangeScriptParams = 'Изменение параметров скрипта';
  rstrAddScript = 'Добавление скрипта';
  rstrProvideFolder = 'Укажите папку';
  rstrConfirmReset = 'Сбросить конфигурацию раздела в значения по умолчанию?';
  rstrSectionDevices = 'Папки/Устройства';
  rstrSectionFileTypes = 'Типы файлов';
  rstrSectionInterface = 'Интерфейс';
  rstrSectionInternet = 'Интернет';
  rstrSectionProxy = 'Прокси';
  rstrSectionScripts = 'Скрипты';
  rstrSectionOther = 'Разное';
  rstrSectionFileSorting = 'Импорт: папки';

{$R *.dfm}

procedure TfrmSettings.DoCreate;
var CaptionLabel: TLabel; ClearButton: TButton; ReaderPanel: TPanel; FolderItem: TMenuItem; CacheControl: TControl; I, CachePPI: Integer; InterfaceScroll: TScrollBox; ColorsButton: TButton; Guide: TFirstUseGuide;
begin
  inherited;

  InterfaceScroll:=TScrollBox.Create(Self); InterfaceScroll.Parent:=tsInterface;
  InterfaceScroll.Align:=alClient; InterfaceScroll.BorderStyle:=bsNone;
  InterfaceScroll.HorzScrollBar.Visible:=False; InterfaceScroll.VertScrollBar.Tracking:=True;
  Panel8.Parent:=InterfaceScroll; Panel10.Parent:=InterfaceScroll; Panel10.Align:=alTop;
  ColorsButton:=TButton.Create(Self); ColorsButton.Parent:=Panel8;
  ColorsButton.Name:='btnInterfaceColors'; ColorsButton.Caption:='Цвета оформления…';
  ColorsButton.SetBounds(9,202,289,28); ColorsButton.OnClick:=InterfaceColorsClick;
  with lvScripts.Columns.Add do begin Caption := 'Режим'; Width := 130; end;
  Label12.Visible := False;
  lvScripts.GridLines := False;
  Guide := TFirstUseGuide.CreateGuide(Self, tsScripts, 'external-scripts',
    PROGRAM_RELEASE_VERSION, Settings.SettingsFileName,
    'Здесь можно добавить свою программу в меню «Внешние инструменты». Пустой список означает, что команды ещё не настроены.',
    'Нажмите «Добавить» и укажите название и путь к программе. Параметры нужны, если их ожидает ваша программа.'+
    sLineBreak+sLineBreak+
    'Чтобы запустить добавленную команду, выберите её по имени. Удаление команды уберёт её из меню. Сама программа останется на диске.');
  Guide.Name := 'ScriptsFirstUseGuide'; Guide.OnMore := ScriptGuideHelp;

  // Do not persist this list as TTreeView.Items.NodeData in the DFM. That
  // opaque binary format is VCL-version-dependent and Delphi 13 cannot read
  // the stream written by the older IDE. The order is load-bearing:
  // tvSectionsChange maps a node index directly to a settings page index.
  tvSections.Items.BeginUpdate;
  try
    tvSections.Items.Clear;
    tvSections.Items.Add(nil, rstrSectionDevices);
    tvSections.Items.Add(nil, rstrSectionFileTypes);
    tvSections.Items.Add(nil, rstrSectionInterface);
    tvSections.Items.Add(nil, rstrSectionInternet);
    tvSections.Items.Add(nil, rstrSectionProxy);
    tvSections.Items.Add(nil, rstrSectionScripts);
    tvSections.Items.Add(nil, rstrSectionOther);
    tvSections.Items.Add(nil, rstrSectionFileSorting);
    tvSections.Items.Add(nil, 'Кэш книг');
  finally
    tvSections.Items.EndUpdate;
  end;

  ReaderPanel:=TPanel.Create(Self); ReaderPanel.Parent:=tsReaders;
  ReaderPanel.BevelOuter:=bvNone; ReaderPanel.ShowCaption:=False;
  ReaderPanel.SetBounds(0,Label11.Top+Label11.Height+6,tsReaders.ClientWidth,76);
  ReaderPanel.Align:=alTop;
  FUseBuiltinReader:=TCheckBox.Create(Self); FUseBuiltinReader.Parent:=ReaderPanel;
  FUseBuiltinReader.Name:='cbUseBuiltinReaderByDefault'; FUseBuiltinReader.SetBounds(6,2,420,24);
  FUseBuiltinReader.Caption:='Открывать в HomeLibre Reader';
  FUseBuiltinReader.Checked:=Settings.UseBuiltinReaderByDefault;
  FUseBuiltinReader.OnClick:=ReaderModeChanged;
  CaptionLabel:=TLabel.Create(Self); CaptionLabel.Parent:=ReaderPanel; CaptionLabel.AutoSize:=False;
  CaptionLabel.SetBounds(6,28,tsReaders.ClientWidth-12,44); CaptionLabel.WordWrap:=True;
  CaptionLabel.Anchors:=[akLeft,akTop,akRight];
  CaptionLabel.Caption:='Если формат поддерживается. Остальные файлы — во внешней программе. Пути ниже сохраняются. Правой кнопкой можно выбрать другую читалку.';
  ReaderModeChanged(nil);

  FCachePage:=TTabSheet.Create(Self); FCachePage.Name:='tsBookCache';
  FCachePage.PageControl:=pcSetPages; FCachePage.TabVisible:=False;
  FCachePage.Caption:='Кэш книг';
  FCachePage.HelpContext:=HELP_BOOK_CACHE;
  CaptionLabel:=TLabel.Create(Self); CaptionLabel.Parent:=FCachePage;
  CaptionLabel.SetBounds(12,14,410,44); CaptionLabel.AutoSize:=False; CaptionLabel.WordWrap:=True;
  CaptionLabel.Caption:='Кэш ускоряет повторное открытие книг. Можно ограничить его объём, срок хранения или оба параметра.';
  FCacheUsage:=TLabel.Create(Self); FCacheUsage.Parent:=FCachePage;
  FCacheUsage.Name:='lblBookCacheUsage'; FCacheUsage.SetBounds(12,65,410,36);
  FCacheUsage.AutoSize:=False; FCacheUsage.WordWrap:=True; FCacheUsage.Anchors:=[akLeft,akTop,akRight];
  CaptionLabel:=TLabel.Create(Self); CaptionLabel.Parent:=FCachePage;
  CaptionLabel.SetBounds(12,112,130,20); CaptionLabel.Caption:='Ограничение:';
  FCachePolicy:=TComboBox.Create(Self); FCachePolicy.Parent:=FCachePage;
  FCachePolicy.Name:='cbBookCachePolicy'; FCachePolicy.Style:=csDropDownList;
  FCachePolicy.SetBounds(154,106,268,24);
  FCachePolicy.Items.Add('По объёму'); FCachePolicy.Items.Add('По сроку хранения');
  FCachePolicy.Items.Add('По объёму и сроку'); FCachePolicy.OnChange:=CachePolicyChanged;
  FCacheLimit:=TEdit.Create(Self); FCacheLimit.Parent:=FCachePage; FCacheLimit.Name:='edBookCacheLimit';
  FCacheLimit.SetBounds(12,140,130,24);
  FCacheUnit:=TComboBox.Create(Self); FCacheUnit.Parent:=FCachePage; FCacheUnit.Name:='cbBookCacheUnit';
  FCacheUnit.Style:=csDropDownList; FCacheUnit.SetBounds(154,140,80,24);
  FCacheUnit.Items.Add('МБ'); FCacheUnit.Items.Add('ГБ'); FCacheUnit.ItemIndex:=1;
  FCacheDays:=TEdit.Create(Self); FCacheDays.Parent:=FCachePage; FCacheDays.Name:='edBookCacheDays';
  FCacheDays.SetBounds(250,140,72,24); FCacheDays.Text:='7';
  FCacheDaysLabel:=TLabel.Create(Self); FCacheDaysLabel.Parent:=FCachePage;
  FCacheDaysLabel.SetBounds(330,143,80,20); FCacheDaysLabel.Caption:='дней';
  CaptionLabel:=TLabel.Create(Self); CaptionLabel.Parent:=FCachePage;
  CaptionLabel.SetBounds(12,166,410,16); CaptionLabel.Caption:='Срок считается после последнего открытия книги.';
  FCacheExit:=TCheckBox.Create(Self); FCacheExit.Parent:=FCachePage;
  FCacheExit.Name:='cbClearBookCacheOnExit'; FCacheExit.SetBounds(12,185,410,24);
  FCacheExit.Caption:='Очищать кэш при каждом выходе из программы';
  FCacheCoverThumbnails:=TCheckBox.Create(Self); FCacheCoverThumbnails.Parent:=FCachePage;
  FCacheCoverThumbnails.Name:='cbCacheCoverThumbnails'; FCacheCoverThumbnails.SetBounds(12,209,410,22);
  FCacheCoverThumbnails.Caption:='Сохранять миниатюры обложек на диске';
  FCacheCoverThumbnails.Hint:='Миниатюры хранятся в общем кэше книг. Если для выбранного размера миниатюра мала, обложка загружается из источника.';
  FCacheCoverThumbnails.ShowHint:=True;
  ClearButton:=TButton.Create(Self); ClearButton.Parent:=FCachePage; ClearButton.SetBounds(12,234,190,30);
  ClearButton.Name:='btnClearBookCache'; ClearButton.Caption:='Очистить кэш сейчас'; ClearButton.OnClick:=ClearCacheClick;
  ClearButton:=TButton.Create(Self); ClearButton.Parent:=FCachePage;
  ClearButton.Name:='btnCacheTransfer'; ClearButton.SetBounds(212,234,210,30);
  ClearButton.Caption:='Продолжить перенос'; ClearButton.Visible:=False;
  ClearButton.OnClick:=CacheTransferClick;
  CaptionLabel:=TLabel.Create(Self); CaptionLabel.Parent:=FCachePage;
  FCacheDirectoryLabel:=CaptionLabel; CaptionLabel.AutoSize:=False; CaptionLabel.WordWrap:=True;
  CaptionLabel.SetBounds(12,282,410,18); CaptionLabel.Caption:='Папка для кэша (перенос автоматически):';
  FCacheDirectory:=TEdit.Create(Self); FCacheDirectory.Parent:=FCachePage;
  FCacheDirectory.Name:='edBookCacheDirectory'; FCacheDirectory.SetBounds(12,306,262,24);
  FCacheDirectory.Anchors:=[akLeft,akTop,akRight];
  FCacheDirectory.TextHint:='Рядом с данными программы'; FCacheDirectory.OnChange:=CacheDirectoryChanged;
  FCacheFolderButton:=TButton.Create(Self); FCacheFolderButton.Parent:=FCachePage;
  FCacheFolderButton.Name:='btnChooseBookCacheDirectory'; FCacheFolderButton.SetBounds(282,304,140,28);
  FCacheFolderButton.Anchors:=[akTop,akRight]; FCacheFolderButton.Caption:='Выбрать папку';
  FCacheFolderButton.OnClick:=ChooseCacheDirectory;
  FCacheFolderMenu:=TPopupMenu.Create(Self); FCacheFolderMenu.Name:='pmBookCacheDirectory';
  for I:=0 to 3 do
  begin
    FolderItem:=TMenuItem.Create(Self); FolderItem.Tag:=I; FolderItem.RadioItem:=True;
    case I of
      0: begin FolderItem.Name:='miCacheFolderData'; FolderItem.Caption:='Рядом с данными программы'; end;
      1: begin FolderItem.Name:='miCacheFolderTemp'; FolderItem.Caption:='Временная папка Windows'; end;
      2: begin FolderItem.Name:='miCacheFolderLocal'; FolderItem.Caption:='Локальные данные Windows'; end;
      3: begin FolderItem.Name:='miCacheFolderOther'; FolderItem.Caption:='Другая папка…'; end;
    end;
    FolderItem.OnClick:=CacheFolderPresetClick; FCacheFolderMenu.Items.Add(FolderItem);
  end;
  CaptionLabel:=TLabel.Create(Self); CaptionLabel.Parent:=FCachePage;
  FCacheResolvedLabel:=CaptionLabel; CaptionLabel.AutoSize:=False; CaptionLabel.WordWrap:=True;
  CaptionLabel.SetBounds(12,342,410,18); CaptionLabel.Caption:='Текущая папка кэша:';
  FCacheResolved:=TEdit.Create(Self); FCacheResolved.Parent:=FCachePage;
  FCacheResolved.Name:='edBookCacheResolved'; FCacheResolved.SetBounds(12,364,410,24);
  FCacheResolved.ReadOnly:=True; FCacheResolved.Anchors:=[akLeft,akTop,akRight];
  FCacheResolved.Hint:='Полный путь. Его можно выделить и скопировать.'; FCacheResolved.ShowHint:=True;
  FCacheLocationInfo:=TLabel.Create(Self); FCacheLocationInfo.Parent:=FCachePage;
  FCacheLocationInfo.Name:='lblBookCacheLocationInfo'; FCacheLocationInfo.SetBounds(12,398,410,52);
  FCacheLocationInfo.AutoSize:=False; FCacheLocationInfo.WordWrap:=True;
  FCacheLocationInfo.Anchors:=[akLeft,akTop,akRight];
  // This page is created after DFM scaling. Its design coordinates are 96-DPI;
  // inherited fonts already match the form, so scale only the new bounds.
  CachePPI:=FCacheLayoutPPI; if CachePPI<=0 then CachePPI:=CurrentPPI;
  if CachePPI<>96 then
    for I:=0 to FCachePage.ControlCount-1 do
    begin
      CacheControl:=FCachePage.Controls[I];
      CacheControl.SetBounds(MulDiv(CacheControl.Left,CachePPI,96),MulDiv(CacheControl.Top,CachePPI,96),
        MulDiv(CacheControl.Width,CachePPI,96),MulDiv(CacheControl.Height,CachePPI,96));
    end;
  FCacheTimer:=TTimer.Create(Self); FCacheTimer.Interval:=1000; FCacheTimer.OnTimer:=CacheUsageUpdate;
  LoadCacheSettings;
  Localize(Self);
  ClientHeight:=Max(ClientHeight,MulDiv(540,CachePPI,96));
  LayoutCacheControls;
  Label21.Caption := 'Размещение импортированных книг';
  cbEnableFileSort.Caption := 'Раскладывать новые книги по папкам и переименовывать';
  Label22.Caption := 'Куда:';
  Label23.Caption := 'FB2: шаблоны папки и имени файла';
  Label24.Caption := 'FBD: шаблоны для других форматов книг';
  CaptionLabel := TLabel.Create(Self); CaptionLabel.Parent := tsFileSort;
  CaptionLabel.Align := alTop; CaptionLabel.AutoSize := False; CaptionLabel.Height := MulDiv(104,CurrentPPI,96);
  CaptionLabel.Margins.SetBounds(12,8,12,8); CaptionLabel.AlignWithMargins := True;
  CaptionLabel.WordWrap := True;
  CaptionLabel.Caption := 'Эти правила действуют при импорте отдельных FB2 и FBD. ' +
    'Они задают папки и имена новых файлов, а не порядок книг в таблице.' + #13#10#13#10 +
    'Кнопки «Изменить» открывают редактор шаблона: например, папка по автору и имя по названию. ' +
    'Подключённые INPX и существующие книги здесь не перемещаются.';
  CaptionLabel.Top := MaxInt;
  Label27.Caption := 'Обновления каталогов (свой сервер)';
  Label29.Caption := 'Каталоги:';
  edINPXUrl.TextHint := 'Необязательно: адрес сервера INPX';
  edUpdates.TextHint := 'Необязательно: адрес обновлений коллекций';
  CaptionLabel := TLabel.Create(Self); CaptionLabel.Parent := tsInternet;
  CaptionLabel.Align := alBottom; CaptionLabel.AutoSize := False; CaptionLabel.Height := MulDiv(70,CurrentPPI,96);
  CaptionLabel.AlignWithMargins := True; CaptionLabel.WordWrap := True;
  CaptionLabel.Caption := 'Обновления HomeLibre и компонентов проверяются на GitHub. ' +
    'Поля сервера относятся только к каталогам книг. Старый сервер закрыт; ' +
    'оставьте поля пустыми или укажите свой совместимый сервер. INPX можно подключать из файла.';

  var SessionPage := TTabSheet.Create(Self);
  SessionPage.Name := 'tsBookViewSessions';
  SessionPage.PageControl := pcSetPages; SessionPage.TabVisible := False;
  SessionPage.HelpContext := HELP_BOOK_LISTS;
  tvSections.Items.Add(nil, 'Списки книг');
  SetLength(FDefaultSectionNames,tvSections.Items.Count);
  for I:=0 to High(FDefaultSectionNames) do FDefaultSectionNames[I]:=tvSections.Items[I].Text;
  tvSections.PopupMenu:=TPopupMenu.Create(Self);
  FolderItem:=TMenuItem.Create(tvSections.PopupMenu);
  FolderItem.Caption:='Переименовать раздел…';
  FolderItem.OnClick:=RenameSectionClick;
  tvSections.PopupMenu.Items.Add(FolderItem);
  CaptionLabel := TLabel.Create(Self); CaptionLabel.Parent := SessionPage;
  CaptionLabel.Align := alTop; CaptionLabel.AutoSize := False;
  CaptionLabel.AlignWithMargins := True; CaptionLabel.Margins.SetBounds(12,12,12,8);
  CaptionLabel.Height := MulDiv(24,CurrentPPI,96);
  CaptionLabel.Caption := 'Восстановление при запуске';
  FRestoreBookViews := TComboBox.Create(Self); FRestoreBookViews.Parent := SessionPage;
  FRestoreBookViews.Name := 'cbRestoreBookViews'; FRestoreBookViews.Style := csDropDownList;
  FRestoreBookViews.Top := MaxInt; FRestoreBookViews.Align := alTop;
  FRestoreBookViews.AlignWithMargins := True; FRestoreBookViews.Margins.SetBounds(12,0,12,12);
  FRestoreBookViews.Items.Add('Восстанавливать автоматически');
  FRestoreBookViews.Items.Add('Спрашивать при запуске');
  FRestoreBookViews.Items.Add('Не восстанавливать');
  FRestoreBookViews.ItemIndex := Ord(Settings.RestoreBookViews);
  CaptionLabel := TLabel.Create(Self); CaptionLabel.Parent := SessionPage;
  CaptionLabel.Top := MaxInt; CaptionLabel.Align := alTop; CaptionLabel.AutoSize := False;
  CaptionLabel.AlignWithMargins := True; CaptionLabel.Margins.SetBounds(12,0,12,8);
  CaptionLabel.Height := MulDiv(140,CurrentPPI,96); CaptionLabel.WordWrap := True;
  CaptionLabel.Caption := 'Порядок сортировки и фильтры столбцов запоминаются отдельно ' +
    'для каждой вкладки и коллекции.' + sLineBreak + sLineBreak +
    'Выбранный режим применяется со следующего запуска. Восстановленные фильтры ' +
    'можно отключить кнопкой «Сбросить фильтры столбцов» над списком книг.';
  // Finish style/handle changes before VCL enters its OnShow transition.
  if MHLThemeDark or MHLThemeCustomized then ApplyMHLControlTheme(Self);
end;

procedure TfrmSettings.LayoutCacheControls(TargetPPI: Integer);
var LayoutPPI, Margin, Gap, Available, ButtonWidth, RowHeight, Y, RequiredHeight: Integer;
  Area: TRect;
  function Pixels(Value: Integer): Integer;
  begin Result:=MulDiv(Value,LayoutPPI,96); end;
  function LabelHeight(LabelControl: TLabel; Minimum: Integer): Integer;
  var Bounds: TRect;
  begin
    Canvas.Font.Assign(LabelControl.Font); Bounds:=Rect(0,0,Max(1,Available),0);
    DrawText(Canvas.Handle,PChar(LabelControl.Caption),Length(LabelControl.Caption),
      Bounds,DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Result:=Max(Pixels(Minimum),Bounds.Height+Pixels(2));
  end;
  procedure FitPage;
  begin
    Realign; pcSetPages.Realign;
    // The dynamically created inactive sheet must follow the page-control
    // client area too; it may not receive active-sheet resize notifications.
    Area:=TCachePageControlAccess(pcSetPages).DisplayRect;
    FCachePage.SetBounds(Area.Left,Area.Top,Area.Width,Area.Height);
  end;
begin
  if FCacheLayoutLocked or not Assigned(FCacheDirectoryLabel) or
    not Assigned(FCacheResolvedLabel) or not Assigned(FCacheLocationInfo) then Exit;
  FCacheLayoutLocked:=True;
  try
    if TargetPPI>0 then FCacheLayoutPPI:=TargetPPI;
    LayoutPPI:=FCacheLayoutPPI; if LayoutPPI<=0 then LayoutPPI:=CurrentPPI;
    Margin:=Pixels(12); Gap:=Pixels(8); FitPage;
    Available:=Max(1,FCachePage.ClientWidth-2*Margin);
    Canvas.Font.Assign(FCacheFolderButton.Font);
    ButtonWidth:=Max(Pixels(140),Canvas.TextWidth(FCacheFolderButton.Caption)+Pixels(24));
    RowHeight:=Max(Pixels(28),Canvas.TextHeight('ЙдAg')+Pixels(8));
    Y:=Pixels(282);
    FCacheDirectoryLabel.SetBounds(Margin,Y,Available,LabelHeight(FCacheDirectoryLabel,18));
    Inc(Y,FCacheDirectoryLabel.Height+Pixels(6));
    FCacheDirectory.SetBounds(Margin,Y,Max(1,Available-ButtonWidth-Gap),RowHeight);
    FCacheFolderButton.SetBounds(Margin+Available-ButtonWidth,Y,ButtonWidth,RowHeight);
    Inc(Y,RowHeight+Pixels(10));
    FCacheResolvedLabel.SetBounds(Margin,Y,Available,LabelHeight(FCacheResolvedLabel,18));
    Inc(Y,FCacheResolvedLabel.Height+Pixels(4));
    Canvas.Font.Assign(FCacheResolved.Font);
    RowHeight:=Max(Pixels(24),Canvas.TextHeight('ЙдAg')+Pixels(8));
    FCacheResolved.SetBounds(Margin,Y,Available,RowHeight); Inc(Y,RowHeight+Pixels(10));
    FCacheLocationInfo.SetBounds(Margin,Y,Available,LabelHeight(FCacheLocationInfo,52));
    RequiredHeight:=FCacheLocationInfo.Top+FCacheLocationInfo.Height+Margin;
    if FCachePage.ClientHeight<RequiredHeight then
    begin
      ClientHeight:=ClientHeight+RequiredHeight-FCachePage.ClientHeight; FitPage;
    end;
  finally FCacheLayoutLocked:=False; end;
end;

procedure TfrmSettings.Resize;
begin
  inherited; LayoutCacheControls;
end;

procedure TfrmSettings.ChangeScale(M,D: Integer; IsDpiChange: Boolean);
var WasLocked: Boolean;
begin
  WasLocked:=FCacheLayoutLocked; FCacheLayoutLocked:=True;
  try
    inherited ChangeScale(M,D,IsDpiChange);
    if IsDpiChange then FCacheLayoutPPI:=M;
  finally FCacheLayoutLocked:=WasLocked; end;
  if not WasLocked then
    if IsDpiChange then LayoutCacheControls(M) else LayoutCacheControls;
end;

procedure TfrmSettings.ScaleForPPI(NewPPI: Integer);
var WasLocked: Boolean;
begin
  WasLocked:=FCacheLayoutLocked; FCacheLayoutLocked:=True;
  try
    inherited ScaleForPPI(NewPPI); FCacheLayoutPPI:=NewPPI;
  finally FCacheLayoutLocked:=WasLocked; end;
  if not WasLocked then LayoutCacheControls(NewPPI);
end;

procedure TfrmSettings.ReaderModeChanged(Sender: TObject);
begin
  lvReaders.Enabled:=not FUseBuiltinReader.Checked;
  btnAddExt.Enabled:=lvReaders.Enabled; btnChangeExt.Enabled:=lvReaders.Enabled;
  btnDeleteExt.Enabled:=lvReaders.Enabled;
end;

procedure TfrmSettings.LoadCacheSettings;
begin
  FCacheCoverThumbnails.Checked:=Settings.CacheCoverThumbnails;
  FCachePolicy.ItemIndex:=Ord(Settings.BookCachePolicy);
  FCacheDays.Text:=IntToStr(Settings.BookCacheKeepDays); CachePolicyChanged(nil);
  if Settings.BookCacheLimitMB mod 1024=0 then
  begin FCacheUnit.ItemIndex:=1; FCacheLimit.Text:=IntToStr(Settings.BookCacheLimitMB div 1024); end
  else begin FCacheUnit.ItemIndex:=0; FCacheLimit.Text:=IntToStr(Settings.BookCacheLimitMB); end;
  FCacheDirectory.Text:=Settings.BookCacheDirectory;
  CacheDirectoryChanged(nil);
  FCacheExit.Checked:=Settings.ClearBookCacheOnExit; CacheUsageUpdate(nil);
end;

procedure TfrmSettings.ChooseCacheDirectory(Sender: TObject);
var Point: TPoint; Item: TMenuItem; Directory, TempDirectory, LocalDirectory: string; I: Integer;
begin
  Directory:=Trim(FCacheDirectory.Text); TempDirectory:=GetEnvironmentVariable('TEMP');
  LocalDirectory:=GetEnvironmentVariable('LOCALAPPDATA');
  for I:=0 to FCacheFolderMenu.Items.Count-1 do
  begin
    Item:=FCacheFolderMenu.Items[I]; Item.Checked:=False;
    case Item.Tag of
      0: Item.Checked:=Directory='';
      1: begin Item.Enabled:=TempDirectory<>''; Item.Checked:=Item.Enabled and SameFileName(Directory,TempDirectory); end;
      2: begin Item.Enabled:=LocalDirectory<>''; Item.Checked:=Item.Enabled and (SameFileName(Directory,TPath.Combine(LocalDirectory,'HomeLibre')) or
        SameFileName(Directory,TPath.Combine(LocalDirectory,'HomeLibRu'))); end;
    end;
  end;
  FCacheFolderMenu.Items[3].Checked:=not (FCacheFolderMenu.Items[0].Checked or
    FCacheFolderMenu.Items[1].Checked or FCacheFolderMenu.Items[2].Checked);
  Point:=FCacheFolderButton.ClientToScreen(System.Types.Point(0,FCacheFolderButton.Height));
  FCacheFolderMenu.Popup(Point.X,Point.Y);
end;

procedure TfrmSettings.CacheFolderPresetClick(Sender: TObject);
var Directory: string;
begin
  case TMenuItem(Sender).Tag of
    0: FCacheDirectory.Text:='';
    1: begin Directory:=GetEnvironmentVariable('TEMP'); if Directory<>'' then FCacheDirectory.Text:=Directory; end;
    2: begin Directory:=GetEnvironmentVariable('LOCALAPPDATA'); if Directory<>'' then FCacheDirectory.Text:=TPath.Combine(Directory,'HomeLibre'); end;
    3: BrowseCacheDirectory;
  end;
  CacheDirectoryChanged(nil);
end;

procedure TfrmSettings.BrowseCacheDirectory;
var Folder: string;
begin
  Folder:=FCacheDirectory.Text;
  if SelectDirectory('Папка для кэша книг', '', Folder, [sdNewUI,sdShowEdit]) then FCacheDirectory.Text:=Folder;
end;

procedure TfrmSettings.CacheDirectoryChanged(Sender: TObject);
var Directory, Resolved, CurrentRoot, TempDirectory: string; IsTemporary: Boolean;
begin
  if not Assigned(FCacheResolved) or not Assigned(FCacheLocationInfo) then Exit;
  Directory:=Trim(FCacheDirectory.Text);
  try
    // Preview is path arithmetic only: never start cache work for a draft.
    if Settings.BookCacheDirectory='' then CurrentRoot:=TPath.Combine(Settings.DataPath,'BookCache')
    else CurrentRoot:=TPath.Combine(TPath.GetFullPath(Settings.BookCacheDirectory),BOOK_CACHE_FOLDER);
    if Directory='' then Resolved:=TPath.Combine(Settings.DataPath,'BookCache')
    else
    begin
      Directory:=TPath.GetFullPath(Directory);
      if SameFileName(Directory,CurrentRoot) then Resolved:=Directory
      else Resolved:=TPath.Combine(Directory,BOOK_CACHE_FOLDER);
    end;
    FCacheResolved.Text:=Resolved;
    TempDirectory:=GetEnvironmentVariable('TEMP'); IsTemporary:=False;
    if TempDirectory<>'' then
      IsTemporary:=SameFileName(Directory,TPath.GetFullPath(TempDirectory)) or
        Directory.StartsWith(IncludeTrailingPathDelimiter(TPath.GetFullPath(TempDirectory)),True);
    if IsTemporary then FCacheLocationInfo.Caption:='Временная папка: Windows может очистить кэш. Исходные книги сохраняются.'
    else FCacheLocationInfo.Caption:='Сохраняемая папка. Очистка при выходе задаётся галочкой выше.';
    if SameFileName(Resolved,CurrentRoot) then FCacheResolvedLabel.Caption:='Текущая папка кэша:'
    else
    begin
      FCacheResolvedLabel.Caption:='Будущая папка кэша:';
      FCacheLocationInfo.Caption:=FCacheLocationInfo.Caption+sLineBreak+
        'Перенос начнётся после нажатия «Сохранить».';
    end;
  except
    FCacheResolvedLabel.Caption:='Будущая папка кэша:';
    FCacheResolved.Text:='Проверьте путь к папке';
    FCacheLocationInfo.Caption:='Укажите папку или выберите один из готовых вариантов.';
  end;
  LayoutCacheControls;
end;

procedure TfrmSettings.CacheUsageUpdate(Sender: TObject);
begin
  FCacheUsage.Caption:='Занято: '+BookCacheSizeText(BookCacheUsage);
  if Settings.BookCachePolicy<>bcpAge then FCacheUsage.Caption:=FCacheUsage.Caption+' · до '+BookCacheSizeText(Int64(Settings.BookCacheLimitMB)*1024*1024);
  if Settings.BookCachePolicy<>bcpSize then FCacheUsage.Caption:=FCacheUsage.Caption+' · '+IntToStr(Settings.BookCacheKeepDays)+' дн.';
  if BookCacheMigrationBusy then FCacheUsage.Caption:=FCacheUsage.Caption+' · перенос…';
  if Assigned(FindComponent('btnCacheTransfer')) then
  begin
    TButton(FindComponent('btnCacheTransfer')).Visible:=BookCacheMigrationPending;
    if BookCacheMigrationBusy then TButton(FindComponent('btnCacheTransfer')).Caption:='Остановить перенос'
    else TButton(FindComponent('btnCacheTransfer')).Caption:='Продолжить перенос';
  end;
  FCacheUsage.Hint:=BookCacheMigrationError; FCacheUsage.ShowHint:=FCacheUsage.Hint<>'';
  if FCacheUsage.Hint<>'' then FCacheUsage.Caption:=FCacheUsage.Caption+' · перенос приостановлен';
end;

procedure TfrmSettings.CacheTransferClick(Sender: TObject);
begin
  if BookCacheMigrationBusy then StopBookCacheMigration else RetryBookCacheMigration;
  CacheUsageUpdate(nil);
end;

procedure TfrmSettings.ClearCacheClick(Sender: TObject);
begin ClearBookCache; CacheUsageUpdate(nil); end;

procedure TfrmSettings.CachePolicyChanged(Sender: TObject);
begin
  FCacheLimit.Enabled:=FCachePolicy.ItemIndex<>1; FCacheUnit.Enabled:=FCacheLimit.Enabled;
  FCacheDays.Enabled:=FCachePolicy.ItemIndex<>0; FCacheDaysLabel.Enabled:=FCacheDays.Enabled;
end;

function TfrmSettings.CacheLimitMB(out Value: Integer): Boolean;
var Number: Double; Text: string;
begin
  Text:=Trim(FCacheLimit.Text); Text:=StringReplace(Text,',','.',[rfReplaceAll]);
  Result:=TryStrToFloat(Text,Number,TFormatSettings.Invariant);
  if not Result then Exit;
  if FCacheUnit.ItemIndex=1 then Number:=Number*1024;
  Result:=not IsNan(Number) and not IsInfinite(Number) and (Number>=1) and (Number<=1048576);
  if Result then Value:=Ceil(Number);
end;

procedure TfrmSettings.LoadSetting;
var
  i: integer;
begin
  for I:=0 to High(FDefaultSectionNames) do
  begin
    var CustomName:=Settings.SettingsPageNames.Values[pcSetPages.Pages[I].Name];
    if CustomName='' then CustomName:=FDefaultSectionNames[I];
    tvSections.Items[I].Text:=CustomName;
  end;
  LoadCacheSettings;
  cbPromptPath.Checked := Settings.PromptDevicePath;
  edDeviceDir.Text := Settings.DeviceDir;

  edReadDir.Text := Settings.ReadDir;

  rgDeviceFormat.ItemIndex:=0;
  if not Settings.SaveAsKeepSourceFormat then
    for i:=Low(BOOK_SAVE_DEVICE_MODES) to High(BOOK_SAVE_DEVICE_MODES) do
      if BOOK_SAVE_DEVICE_MODES[i]=Settings.ExportMode then rgDeviceFormat.ItemIndex:=i+1;
  edFolderTemplate.Text := Settings.SaveAsFolderTemplate;
  cbSaveAsSubfolders.Checked:=Settings.SaveAsUseSubfolders;
  SaveAsFoldersClick(nil);
  edFileNameTemplate.Text := Settings.FileNameTemplate;
  cbSquareFilter.Checked := Settings.RemoveSquarebrackets;
  cbTXTEncoding.ItemIndex := Ord(Settings.TXTEncoding);

  FUseBuiltinReader.Checked:=Settings.UseBuiltinReaderByDefault; ReaderModeChanged(nil);
  lvReaders.Items.Clear;
  for i := 0 to Settings.Readers.Count - 1 do
  begin
    with lvReaders.Items.Add do
    begin
      Caption := Settings.Readers[i].Extension;
      SubItems.Add(Settings.Readers[i].Path);
    end;
  end;

  udFontSize.Position := Settings.TreeFontSize;
  udShortFontSize.Position := Settings.ShortFontSize;
  FInterfaceColors:=MHLThemePalettes;
  SetPanelFontColor(Settings.FontColor);
  pnDownloadedFontColor.Font.Color := Settings.LocalColor;
  pnDeletedFontColor.Font.Color := Settings.DeletedColor;

  pnCA.Color := Settings.AuthorColor;
  pnCS.Color := Settings.SeriesColor;
  pnASG.Color := Settings.BGColor;
  pnCT.Color := Settings.BookColor;
  pnBS.Color := Settings.SeriesBookColor;

  cbUseIESettings.Checked := Settings.UseIESettings;
  edProxyServer.Text := Settings.ProxyServer;
  edProxyPort.Text := IntToStr(Settings.ProxyPort);
  edProxyUsername.Text := Settings.ProxyUsername;
  edProxyPassword.Text := Settings.ProxyPassword;

  rbUseProxyForUpdate.Checked := Settings.UseProxyForUpdate;
  edProxyServerUpdate.Text := Settings.ProxyServerUpdate;
  edProxyPortUpdate.Text := IntToStr(Settings.ProxyPortUpdate);
  edProxyUsernameUpdate.Text := Settings.ProxyUsernameUpdate;
  edProxyPasswordUpdate.Text := Settings.ProxyPasswordUpdate;
  cbProxyType.ItemIndex := Settings.ProxyType;
  cbBookWebSearch.ItemIndex := Ord(Settings.BookWebSearchYandex);

  edUpdateDir.Text := Settings.UpdateDir;
  edINPXUrl.Text := Settings.InpxURL;
  edUpdates.Text := Settings.UpdateURL;

  cbCheckColUpdate.Checked := Settings.CheckExternalLibUpdate;
  cbUpdates.Checked := Settings.CheckUpdate;
  case Settings.ProgramUpdateMinutes of
    15: cbProgramInterval.ItemIndex := 1;
    60: cbProgramInterval.ItemIndex := 2;
    360: cbProgramInterval.ItemIndex := 3;
    720: cbProgramInterval.ItemIndex := 4;
    1440: cbProgramInterval.ItemIndex := 5;
    4320: cbProgramInterval.ItemIndex := 6;
    10080: cbProgramInterval.ItemIndex := 7;
    else cbProgramInterval.ItemIndex := 8;
  end;
  if not Settings.CheckUpdate then cbProgramInterval.ItemIndex := 0;
  cbProgramIntervalUnit.ItemIndex := 0;
  udProgramInterval.Position := Settings.ProgramUpdateMinutes;
  ProgramIntervalChanged(nil);
  cbAutoRunUpdate.Checked := Settings.AutoRunUpdate;

  udTimeOut.Position := Settings.TimeOut;
  udReadTimeOut.Position := Settings.ReadTimeOut;
  udDwnldInterval.Position := Settings.DwnldInterval;

  lvScripts.Items.Clear;
  cbDefaultAction.Items.Clear;
  cbDefaultAction.Items.Add(rstrStandart);

  for i := 0 to Settings.Scripts.Count - 1 do
  begin
    with lvScripts.Items.Add do
    begin
      Caption := Settings.Scripts[i].Title;
      SubItems.Add(Settings.Scripts[i].Path);
      SubItems.Add(Settings.Scripts[i].Params);
      Data := Pointer(NativeInt(Ord(Settings.Scripts[i].Standalone)));
      if Settings.Scripts[i].Standalone then SubItems.Add('Инструмент') else SubItems.Add('После экспорта');
    end;

    cbDefaultAction.Items.Add(Settings.Scripts[i].Title);
  end;
  cbDefaultAction.ItemIndex := Settings.DefaultScript;

  cbShowSubGenreBooks.Checked := Settings.ShowSubGenreBooks;
  cbShowGenreCodes.Checked := Settings.ShowGenreCodes;
  cbMinimizeToTray.Checked := Settings.MinimizeToTray;
  FRestoreBookViews.ItemIndex := Ord(Settings.RestoreBookViews);
  cbAutoStartDwnld.Checked := Settings.AutoStartDwnld;
  cbAllowMixedCollections.Checked := Settings.AllowMixed;
  cbDeleteDeleted.Checked := Settings.DeleteDeleted;
  cbAutoLoadReview.Checked := Settings.AutoLoadReview;
  cbDeleteFiles.Checked := Settings.DeleteFiles;

  cbOverwriteFB2Info.Checked := Settings.OverwriteFB2Info;
  edTitleTemplate.Text := Settings.BookHeaderTemplate;
  cbSelectedIsChecked.Checked := Settings.SelectedIsChecked;
  cbIgnoreArchives.Checked := Settings.IgnoreAbsentArchives;
  cbConvertWebPToPNG.Checked := Settings.ConvertWebPToPNG;

  cbEnableFileSort.Checked := Settings.EnableSort;
  edImportFolder.Text := Settings.ImportDir;
  edFB2FolderTemplate.Text := Settings.FB2FolderTemplate;
  edFB2FileTemplate.Text := Settings.FB2FileTemplate;
  edFBDFolderTemplate.Text := Settings.FBDFolderTemplate;
  edFBDFileTemplate.Text := Settings.FBDFileTemplate;

  cbPromptPathClick(nil);
  cbUseIESettingsClick(nil);
  cbOverwriteFB2InfoClick(nil);
  cbEnableFileSortClick(nil);
  rbUseProxyForUpdateClick(nil);

  tvSections.Select(tvSections.Items[0]);
end;

procedure TfrmSettings.rbUseProxyForUpdateClick(Sender: TObject);
begin
  edProxyServerUpdate.Enabled := rbUseProxyForUpdate.Checked;
  edProxyPortUpdate.Enabled := rbUseProxyForUpdate.Checked;
  edProxyUsernameUpdate.Enabled := rbUseProxyForUpdate.Checked;
  edProxyPasswordUpdate.Enabled := rbUseProxyForUpdate.Checked;
end;

procedure TfrmSettings.SaveSettings;
begin
  var Scripts := CollectScripts;
  try
    ApplySettings;
    Settings.SaveSettingsWithScripts(Scripts, cbDefaultAction.ItemIndex);
    RefreshMHLTheme;
  finally
    Scripts.Free;
  end;
end;

procedure TfrmSettings.ApplySettings;
var Limit: Integer;
begin
  ChangeBookCacheDirectory(Trim(FCacheDirectory.Text));
  if CacheLimitMB(Limit) then Settings.BookCacheLimitMB:=Limit;
  if FCachePolicy.ItemIndex in [0,1,2] then Settings.BookCachePolicy:=TBookCachePolicy(FCachePolicy.ItemIndex);
  if TryStrToInt(Trim(FCacheDays.Text),Limit) and (Limit>=1) and (Limit<=3650) then Settings.BookCacheKeepDays:=Limit;
  Settings.ClearBookCacheOnExit:=FCacheExit.Checked;
  Settings.CacheCoverThumbnails:=FCacheCoverThumbnails.Checked; TrimBookCache;
  Settings.PromptDevicePath := cbPromptPath.Checked;
  Settings.DeviceDir := edDeviceDir.Text;

  Settings.ReadDir := edReadDir.Text;

  Settings.SaveAsKeepSourceFormat:=rgDeviceFormat.ItemIndex=0;
  if (rgDeviceFormat.ItemIndex>0) and
    (rgDeviceFormat.ItemIndex<=Length(BOOK_SAVE_DEVICE_MODES)) then
    Settings.ExportMode:=BOOK_SAVE_DEVICE_MODES[rgDeviceFormat.ItemIndex-1];

  Settings.SaveAsFolderTemplate:=edFolderTemplate.Text;
  Settings.SaveAsUseSubfolders:=cbSaveAsSubfolders.Checked;
  if cbSaveAsSubfolders.Checked then Settings.FolderTemplate:=edFolderTemplate.Text
  else Settings.FolderTemplate:='';
  Settings.FileNameTemplate := edFileNameTemplate.Text;

  case cbTXTEncoding.ItemIndex of
    0: Settings.TXTEncoding := enUTF8;
    1: Settings.TXTEncoding := en1251;
    2: Settings.TXTEncoding := enUnicode;
  end;

  Settings.RemoveSquarebrackets := cbSquareFilter.Checked;

  Settings.UseBuiltinReaderByDefault:=FUseBuiltinReader.Checked;
  SaveReaders;


  Settings.TreeFontSize := udFontSize.Position;
  Settings.ShortFontSize := udShortFontSize.Position;
  Settings.FontColor := pnDefaultFontColor.Font.Color;
  Settings.LocalColor := pnDownloadedFontColor.Font.Color;
  Settings.DeletedColor := pnDeletedFontColor.Font.Color;

  Settings.AuthorColor := pnCA.Color;
  Settings.SeriesColor := pnCS.Color;
  Settings.BGColor := pnASG.Color;
  Settings.BookColor := pnCT.Color;
  Settings.SeriesBookColor := pnBS.Color;
  SetMHLThemePalettes(FInterfaceColors);

  Settings.UseIESettings := cbUseIESettings.Checked;
  Settings.ProxyServer := edProxyServer.Text;
  Settings.ProxyPort := StrToIntDef(edProxyPort.Text, 0);
  Settings.ProxyUsername := edProxyUsername.Text;
  Settings.ProxyPassword := edProxyPassword.Text;
  Settings.UpdateURL := edUpdates.Text;
  Settings.CheckExternalLibUpdate := cbCheckColUpdate.Checked;
  Settings.CheckUpdate := cbProgramInterval.ItemIndex <> 0;
  case cbProgramInterval.ItemIndex of
    1: Settings.ProgramUpdateMinutes := 15;
    2: Settings.ProgramUpdateMinutes := 60;
    3: Settings.ProgramUpdateMinutes := 360;
    4: Settings.ProgramUpdateMinutes := 720;
    5: Settings.ProgramUpdateMinutes := 1440;
    6: Settings.ProgramUpdateMinutes := 4320;
    7: Settings.ProgramUpdateMinutes := 10080;
    8: begin
      Settings.ProgramUpdateMinutes := StrToIntDef(edProgramInterval.Text, 1440);
      if cbProgramIntervalUnit.ItemIndex = 1 then Settings.ProgramUpdateMinutes := Settings.ProgramUpdateMinutes * 60;
      if cbProgramIntervalUnit.ItemIndex = 2 then Settings.ProgramUpdateMinutes := Settings.ProgramUpdateMinutes * 1440;
      if (Settings.ProgramUpdateMinutes < 1) or (Settings.ProgramUpdateMinutes > 525600) then
        Settings.ProgramUpdateMinutes := 1440;
    end;
  end;
  Settings.TimeOut := udTimeOut.Position;
  Settings.ReadTimeOut := udReadTimeOut.Position;
  Settings.DwnldInterval := udDwnldInterval.Position;
  Settings.AutoRunUpdate := cbAutoRunUpdate.Checked;
  Settings.InpxURL := IncludeUrlSlash(edINPXUrl.Text);
  Settings.UseProxyForUpdate := rbUseProxyForUpdate.Checked;
  Settings.ProxyServerUpdate := edProxyServerUpdate.Text;
  Settings.ProxyPortUpdate := StrToIntDef(edProxyPortUpdate.Text, 0);
  Settings.ProxyUsernameUpdate := edProxyUsernameUpdate.Text;
  Settings.ProxyPasswordUpdate := edProxyPasswordUpdate.Text;

  Settings.ProxyType := cbProxyType.ItemIndex;
  Settings.BookWebSearchYandex := cbBookWebSearch.ItemIndex = 1;

  Settings.UpdateDir := edUpdateDir.Text;

  Settings.ShowSubGenreBooks := cbShowSubGenreBooks.Checked;
  Settings.ShowGenreCodes := cbShowGenreCodes.Checked;
  Settings.MinimizeToTray := cbMinimizeToTray.Checked;
  if FRestoreBookViews.ItemIndex in [0..2] then
    Settings.RestoreBookViews := TRestoreBookViews(FRestoreBookViews.ItemIndex);
  Settings.AutoStartDwnld := cbAutoStartDwnld.Checked;
  Settings.AllowMixed := cbAllowMixedCollections.Checked;
  Settings.DeleteDeleted := cbDeleteDeleted.Checked;
  Settings.AutoLoadReview := cbAutoLoadReview.Checked;
  Settings.DeleteFiles := cbDeleteFiles.Checked;
  Settings.OverwriteFB2Info := cbOverwriteFB2Info.Checked;
  Settings.BookHeaderTemplate := edTitleTemplate.Text;
  Settings.AutoStartDwnld := cbAutoStartDwnld.Checked;
  Settings.SelectedIsChecked := cbSelectedIsChecked.Checked;
  Settings.IgnoreAbsentArchives := cbIgnoreArchives.Checked;
  Settings.ConvertWebPToPNG := cbConvertWebPToPNG.Checked;


  Settings.EnableSort := cbEnableFileSort.Checked;
  Settings.ImportDir := edImportFolder.Text;
  Settings.FB2FolderTemplate := edFB2FolderTemplate.Text;
  Settings.FB2FileTemplate := edFB2FileTemplate.Text;
  Settings.FBDFolderTemplate := edFBDFolderTemplate.Text;
  Settings.FBDFileTemplate := edFBDFileTemplate.Text;
  for var I:=0 to High(FDefaultSectionNames) do
  begin
    var CustomName:=tvSections.Items[I].Text;
    if CustomName=FDefaultSectionNames[I] then CustomName:='';
    Settings.SettingsPageNames.Values[pcSetPages.Pages[I].Name]:=CustomName;
  end;
end;

procedure TfrmSettings.SaveReaders;
var
  i: integer;
  Readers: TReaders;
begin
  Readers := Settings.Readers;
  Readers.Clear;
  for i := 0 to lvReaders.Items.Count - 1 do
  begin
    Readers.Add(lvReaders.Items[i].Caption, lvReaders.Items[i].SubItems[0]);
  end;
end;

function TfrmSettings.CollectScripts: TScripts;
begin
  Result := TScripts.Create;
  try
    for var I := 0 to lvScripts.Items.Count - 1 do
    begin
      var Item := lvScripts.Items[I];
      if (Trim(Item.Caption) = '') or (Item.SubItems.Count < 2) or (Trim(Item.SubItems[0]) = '') then
      begin
        tvSections.Select(tvSections.Items[tsScripts.PageIndex]);
        lvScripts.Selected := Item;
        Item.MakeVisible(False);
        FocusControl(lvScripts);
        raise EArgumentException.CreateFmt('Укажите название и путь для команды в строке %d.', [I + 1]);
      end;
      Result.Add(Item.Caption, Item.SubItems[0], Item.SubItems[1], NativeInt(Item.Data) <> 0);
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmSettings.ShowHelpClick(Sender: TObject);
begin
  ShowHelpTopic(pcSetPages.ActivePage.HelpContext);
end;

procedure TfrmSettings.WebSearchSitesClick(Sender: TObject);
var Dialog: TfrmWebSearchSites;
begin
  try
    Dialog := TfrmWebSearchSites.CreateForProfile(Self,LoadWebSearchSites(Settings.DataDir));
    try
      if Dialog.ShowModal=mrOk then SaveWebSearchSites(Settings.DataDir,Dialog.Configuration);
    finally Dialog.Free; end;
  except on E: Exception do MessageDlg(E.Message,mtError,[mbOK],0); end;
end;

procedure TfrmSettings.SaveSettingsClick(Sender: TObject);
var IntervalValue, Multiplier, CacheValue: Integer;
begin
  if (FCachePolicy.ItemIndex<>1) and not CacheLimitMB(CacheValue) then
  begin
    ShowMessage('Укажите объём кэша от 1 МБ до 1024 ГБ.');
    tvSections.Select(tvSections.Items[FCachePage.PageIndex]); FocusControl(FCacheLimit); Exit;
  end;
  if (FCachePolicy.ItemIndex<>0) and
    (not TryStrToInt(Trim(FCacheDays.Text),CacheValue) or (CacheValue<1) or (CacheValue>3650)) then
  begin
    ShowMessage('Укажите срок хранения кэша от 1 до 3650 дней.');
    tvSections.Select(tvSections.Items[FCachePage.PageIndex]); FocusControl(FCacheDays); Exit;
  end;
  if (Trim(FCacheDirectory.Text)<>'') and not TPath.IsPathRooted(Trim(FCacheDirectory.Text)) then
  begin
    ShowMessage('Укажите полный путь к папке кэша.');
    tvSections.Select(tvSections.Items[FCachePage.PageIndex]); FocusControl(FCacheDirectory); Exit;
  end;
  if cbProgramInterval.ItemIndex = 8 then
  begin
    Multiplier := 1;
    if cbProgramIntervalUnit.ItemIndex = 1 then Multiplier := 60;
    if cbProgramIntervalUnit.ItemIndex = 2 then Multiplier := 1440;
    if not TryStrToInt(edProgramInterval.Text, IntervalValue) or (IntervalValue < 1) or
       (IntervalValue > 525600 div Multiplier) then
    begin
      ShowMessage('Укажите интервал от 1 минуты до 365 дней.');
      tvSections.Select(tvSections.Items[tsInternet.PageIndex]);
      FocusControl(edProgramInterval);
      Exit;
    end;
  end;
  if cbOverwriteFB2Info.Checked and (edTitleTemplate.Text = '') then
  begin
    ShowMessage(rstrNeedTemplate);
    // узлы дерева идут в том же порядке, что и вкладки, поэтому берём индекс
    // от самой вкладки — иначе при изменении порядка снова сдвинется на соседнюю
    tvSections.Select(tvSections.Items[tsBehavour.PageIndex]);
    Exit;
  end;

  try
    SaveSettings;
    ModalResult := mrOk;
  except
    on E: Exception do ShowMessage(E.Message);
  end;
end;


procedure TfrmSettings.EditReader(AItem: TListItem);
var
  frmEditReader: TfrmEditReader;
begin
  if FUseBuiltinReader.Checked then Exit;
  frmEditReader := TfrmEditReader.Create(Self);
  try
    frmEditReader.Caption := IfThen(Assigned(AItem), rstrChangeFileType, rstrAddFileType);
    if Assigned(AItem) then
    begin
      frmEditReader.Extension := AItem.Caption;
      frmEditReader.Path := AItem.SubItems[0];
    end;

    if frmEditReader.ShowModal = mrOk then
    begin
      if Assigned(AItem) and (AnsiCompareText(AItem.Caption,
          frmEditReader.Extension) = 0) then
      begin
        AItem.SubItems[0] := frmEditReader.Path;
        Exit;
      end;

      if lvReaders.FindCaption(0, frmEditReader.Extension, False, True, False) <> nil then
      begin
        MessageDlg(Format(rstrTypeAlreadyInTheList, [frmEditReader.Extension]), mtError, [mbOk], 0);
        Exit;
      end;

      if Assigned(AItem) then
        AItem.SubItems[0] := frmEditReader.Path
      else
      begin
        AItem := lvReaders.Items.Add;
        AItem.SubItems.Add(frmEditReader.Path);
      end;

      AItem.Caption := frmEditReader.Extension;
    end;
  finally
    frmEditReader.Free;
  end;
end;

procedure TfrmSettings.btnAddExtClick(Sender: TObject);
begin
  EditReader(nil);
end;

procedure TfrmSettings.btnChangeExtClick(Sender: TObject);
var
  AItem: TListItem;
begin
  AItem := lvReaders.Selected;
  if not Assigned(AItem) then
    Exit;
  EditReader(AItem);
end;

procedure TfrmSettings.btnDeleteExtClick(Sender: TObject);
begin
  if FUseBuiltinReader.Checked then Exit;
  lvReaders.DeleteSelected;
end;


procedure TfrmSettings.EditScript(AItem: TListItem);
var
  frmEditScript: TfrmEditScript;
  nIndex, ItemIndex: Integer;
begin
  ItemIndex := -1;
  if Assigned(AItem) then ItemIndex := AItem.Index;
  frmEditScript := TfrmEditScript.Create(Self);
  try
    frmEditScript.Caption := IfThen(ItemIndex >= 0, rstrChangeScriptParams, rstrAddScript);
    if ItemIndex >= 0 then
    begin
      if ItemIndex >= lvScripts.Items.Count then
        raise Exception.Create('Список скриптов изменился. Повторите редактирование.');
      AItem := lvScripts.Items[ItemIndex];
      frmEditScript.Title := AItem.Caption;
      frmEditScript.Path := AItem.SubItems[0];
      frmEditScript.Params := AItem.SubItems[1];
      frmEditScript.Standalone := NativeInt(AItem.Data) <> 0;
    end;

    if frmEditScript.ShowModal = mrOk then
    begin
      // A DPI/style change may recreate the native list and its TListItems
      // while the editor is modal. The disabled list keeps its row order.
      if ItemIndex >= 0 then
      begin
        if (ItemIndex >= lvScripts.Items.Count) or
          (ItemIndex + 1 >= cbDefaultAction.Items.Count) then
          raise Exception.Create('Список скриптов изменился. Повторите редактирование.');
        nIndex := cbDefaultAction.ItemIndex;
        cbDefaultAction.Items[ItemIndex + 1] := frmEditScript.Title;
        cbDefaultAction.ItemIndex := nIndex;
      end
      else
        cbDefaultAction.Items.Add(frmEditScript.Title);

      if ItemIndex >= 0 then
      begin
        AItem := lvScripts.Items[ItemIndex];
        AItem.SubItems[0] := frmEditScript.Path;
        AItem.SubItems[1] := frmEditScript.Params;
      end
      else
      begin
        AItem := lvScripts.Items.Add;
        AItem.SubItems.Add(frmEditScript.Path);
        AItem.SubItems.Add(frmEditScript.Params);
      end;

      AItem.Caption := frmEditScript.Title;
      AItem.Data := Pointer(NativeInt(Ord(frmEditScript.Standalone)));
      if AItem.SubItems.Count < 3 then AItem.SubItems.Add('');
      if frmEditScript.Standalone then AItem.SubItems[2] := 'Инструмент'
      else AItem.SubItems[2] := 'После экспорта';
    end;

  finally
    frmEditScript.Free;
  end;
end;

procedure TfrmSettings.ProgramIntervalChanged(Sender: TObject);
begin
  edProgramInterval.Visible := cbProgramInterval.ItemIndex = 8;
  udProgramInterval.Visible := edProgramInterval.Visible;
  cbProgramIntervalUnit.Visible := edProgramInterval.Visible;
end;

procedure TfrmSettings.FormShow(Sender: TObject);
begin
  // Callers may have selected Scripts (or another page) before ShowModal.
  if not Assigned(tvSections.Selected) and (tvSections.Items.Count > 0) then
    tvSections.Select(tvSections.Items[0], [ssLeft]);
end;

procedure TfrmSettings.ScriptGuideHelp(Sender: TObject);
begin
  ShowHelpTopic(140);
end;

procedure TfrmSettings.btnAddScriptClick(Sender: TObject);
begin
  EditScript(nil);
end;

procedure TfrmSettings.btnEditScriptClick(Sender: TObject);
var
  Script: TListItem;
begin
  Script := lvScripts.Selected;
  if not Assigned(Script) then
    Exit;
  EditScript(Script);
end;

procedure TfrmSettings.btnDeleteScriptClick(Sender: TObject);
var RemovedIndex, DefaultIndex: Integer;
begin
  if lvScripts.Selected = nil then
    Exit;

  RemovedIndex := lvScripts.Selected.Index + 1;
  DefaultIndex := cbDefaultAction.ItemIndex;
  if RemovedIndex < cbDefaultAction.Items.Count then
  begin
    cbDefaultAction.Items.Delete(RemovedIndex);
    if DefaultIndex = RemovedIndex then DefaultIndex := 0
    else if DefaultIndex > RemovedIndex then Dec(DefaultIndex);
    cbDefaultAction.ItemIndex := DefaultIndex;
  end;
  lvScripts.DeleteSelected;
end;

procedure TfrmSettings.SetBackgroundColor(Sender: TObject);
var
  PanelControl: TPanel;
begin
  if Sender = btnCA then
    PanelControl := pnCA
  else if Sender = btnCS then
    PanelControl := pnCS
  else if Sender = btnASG then
    PanelControl := pnASG
  else if Sender = btnCT then
    PanelControl := pnCT
  else if Sender = btnBS then
    PanelControl := pnBS
  else
  begin
    Assert(False);
    Exit;
  end;

  dlgColors.Color := PanelControl.Color;
  if dlgColors.Execute then
    PanelControl.Color := dlgColors.Color;
end;

procedure TfrmSettings.SetPanelFontColor(Value: Graphics.TColor);
begin
  pnDefaultFontColor.Font.Color := Value;
  pnCA.Font.Color := Value;
  pnCS.Font.Color := Value;
  pnASG.Font.Color := Value;
  pnCT.Font.Color := Value;
  pnBS.Font.Color := Value;
end;

procedure TfrmSettings.InterfaceColorsClick(Sender: TObject);
begin EditInterfaceColors(Self,FInterfaceColors); end;

procedure TfrmSettings.SetDefaultFontColor(Sender: TObject);
begin
  dlgColors.Color := pnDefaultFontColor.Font.Color;
  if dlgColors.Execute then
    SetPanelFontColor(dlgColors.Color);
end;

procedure TfrmSettings.SetCustomFontColor(Sender: TObject);
var
  PanelControl: TPanel;
begin
  if Sender = btnDownloadedFontColor then
    PanelControl := pnDownloadedFontColor
  else if Sender = btnDeletedFontColor then
    PanelControl := pnDeletedFontColor
  else
  begin
    Assert(False);
    Exit;
  end;

  dlgColors.Color := PanelControl.Font.Color;
  if dlgColors.Execute then
    PanelControl.Font.Color := dlgColors.Color;
end;

procedure TfrmSettings.tvSectionsChange(Sender: TObject; Node: TTreeNode);
begin
  if not Assigned(Node) then Exit;
  pcSetPages.ActivePageIndex := Node.Index;
  // F1 on the section tree or footer reaches the form's context.
  if Assigned(pcSetPages.ActivePage) then HelpContext := pcSetPages.ActivePage.HelpContext;

  // Сброс реализован только для этих двух разделов
  btnReset.Enabled := (pcSetPages.ActivePage = tsDevices) or
                      (pcSetPages.ActivePage = tsInterface);
end;

procedure TfrmSettings.RenameSectionClick(Sender: TObject);
var Node: TTreeNode; NewName: string;
begin
  Node:=tvSections.Selected;
  if not Assigned(Node) then Exit;
  NewName:=Node.Text;
  if not InputQuery('Переименовать раздел', 'Название (пустое поле вернёт исходное)', NewName) then Exit;
  NewName:=Copy(Trim(NewName),1,60);
  if NewName='' then NewName:=FDefaultSectionNames[Node.Index];
  Node.Text:=NewName;
end;

// Сброс раздела настроек к типовым значениям.
// Изменяем только элементы управления формы, а не Settings - иначе «Отмена» перестанет
// отменять сброс. Сохранение далее происходит через обычный SaveSettings.
procedure TfrmSettings.ResetDevicesTab;
begin
  cbPromptPath.Checked := DEF_PROMPT_DEVICE_PATH;
  edDeviceDir.Text := DEF_DEVICE_DIR;
  edReadDir.Text := DEF_READ_DIR;

  rgDeviceFormat.ItemIndex := 0;
  edFolderTemplate.Text := DEF_FOLDER_TEMPLATE;
  cbSaveAsSubfolders.Checked:=DEF_FOLDER_TEMPLATE<>'';
  SaveAsFoldersClick(nil);
  edFileNameTemplate.Text := DEF_FILE_NAME_TEMPLATE;
  cbSquareFilter.Checked := DEF_REMOVE_SQUARE_BRACKETS;
  cbTXTEncoding.ItemIndex := DEF_TXT_ENCODING;

  // перечитаем состояние доступности полей пути к устройству
  cbPromptPathClick(nil);
end;

procedure TfrmSettings.ResetInterfaceTab;
begin
  FInterfaceColors[False]:=EmptyMHLThemePalette;
  FInterfaceColors[True]:=EmptyMHLThemePalette;
  udFontSize.Position := DEF_TREE_FONT_SIZE;
  udShortFontSize.Position := DEF_SHORT_FONT_SIZE;

  SetPanelFontColor(DEF_FONT_COLOR);
  pnDownloadedFontColor.Font.Color := DEF_LOCAL_COLOR;
  pnDeletedFontColor.Font.Color := DEF_DELETED_COLOR;

  pnCA.Color := DEF_AUTHOR_COLOR;
  pnCS.Color := DEF_SERIES_COLOR;
  pnASG.Color := DEF_BG_COLOR;
  pnCT.Color := DEF_BOOK_COLOR;
  pnBS.Color := DEF_SERIES_BOOK_COLOR;
end;

procedure TfrmSettings.btnResetClick(Sender: TObject);
begin
  if MessageDlg(rstrConfirmReset, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  if pcSetPages.ActivePage = tsDevices then
    ResetDevicesTab
  else if pcSetPages.ActivePage = tsInterface then
    ResetInterfaceTab;
end;

procedure TfrmSettings.cbEnableFileSortClick(Sender: TObject);
begin
  edImportFolder.Enabled := cbEnableFileSort.Checked;
  edFB2FolderTemplate.Enabled := cbEnableFileSort.Checked;
  edFB2FileTemplate.Enabled := cbEnableFileSort.Checked;
  edFBDFolderTemplate.Enabled := cbEnableFileSort.Checked;
  edFBDFileTemplate.Enabled := cbEnableFileSort.Checked;
  btnImportFolder.Enabled := cbEnableFileSort.Checked;
  btnFB2FolderTemplate.Enabled := cbEnableFileSort.Checked;
  btnFB2FileTemplate.Enabled := cbEnableFileSort.Checked;
  btnFBDFolderTemplate.Enabled := cbEnableFileSort.Checked;
  btnFBDFileTemplate.Enabled := cbEnableFileSort.Checked;
end;

procedure TfrmSettings.cbOverwriteFB2InfoClick(Sender: TObject);
begin
  edTitleTemplate.Enabled := cbOverwriteFB2Info.Checked;
  btnTitleTemplate.Enabled := cbOverwriteFB2Info.Checked;
end;

procedure TfrmSettings.cbPromptPathClick(Sender: TObject);
begin
  // Save As always shows its destination. This legacy preference controls
  // only the additional folder picker before an external export tool.
  edDeviceDir.Enabled:=True;
  btnDeviceDir.Enabled:=True;
end;

procedure TfrmSettings.SaveAsFoldersClick(Sender: TObject);
begin
  edFolderTemplate.Enabled:=cbSaveAsSubfolders.Checked;
  btnFolderTemplate.Enabled:=cbSaveAsSubfolders.Checked;
end;

procedure TfrmSettings.cbUseIESettingsClick(Sender: TObject);
begin
  edProxyServer.Enabled := not cbUseIESettings.Checked;
  edProxyPort.Enabled := not cbUseIESettings.Checked;
  edProxyUsername.Enabled := not cbUseIESettings.Checked;
  edProxyPassword.Enabled := not cbUseIESettings.Checked;
end;

procedure TfrmSettings.CheckNumValue(Sender: TObject);
var
  EditControl: TEdit;
  UpDownControl: TUpDown;
  strValue: string;
  ch: Char;
  nValue: Integer;
  nMinValue: Integer;
  nMaxValue: Integer;
begin
  EditControl := Sender as TEdit;
  if (EditControl = edProxyPort) or (EditControl = edProxyPortUpdate) then
    UpDownControl := nil
  else if EditControl = edTimeOut then
    UpDownControl := udTimeOut
  else if EditControl = edDwnldInterval then
    UpDownControl := udDwnldInterval
  else if EditControl = edReadTimeOut then
    UpDownControl := udReadTimeOut
  else if EditControl = edFontSize then
    UpDownControl := udFontSize
  else if EditControl = edShortFontSize then
    UpDownControl := udShortFontSize
  else
  begin
    Assert(False);
    Exit;
  end;

  if (EditControl = edProxyPort) or (EditControl = edProxyPortUpdate) then
  begin
    nMinValue := 0;
    nMaxValue := 65535;
  end
  else
  begin
    Assert(Assigned(UpDownControl));
    nMinValue := UpDownControl.Min;
    nMaxValue := UpDownControl.Max;
  end;

  for ch in EditControl.Text do
  begin
    if ch.IsNumber then
      strValue := strValue + ch;
  end;
  nValue := StrToIntDef(strValue, 0);

  if (nMinValue <= nValue) and (nValue <= nMaxValue) then
    Exit;

  if nValue < nMinValue then
    nValue := nMinValue
  else if nValue > nMaxValue then
    nValue := nMaxValue;

  EditControl.Text := IntToStr(nValue);
end;

procedure TfrmSettings.cbIgnoreArchivesClick(Sender: TObject);
begin

end;


procedure TfrmSettings.SelectFolder(Sender: TObject);
var
  EditControl: TEdit;
  AFolder: string;
begin
  if Sender = btnImportFolder then
    EditControl := edImportFolder
  else if Sender = btnSelectReadDir then
    EditControl := edReadDir
  else if Sender = btnDeviceDir then
    EditControl := edDeviceDir
  else if Sender = btnUpdateDir then
    EditControl := edUpdateDir
  else
  begin
    Assert(False);
    Exit;
  end;

  AFolder := EditControl.Text;
  if GetFolderName(Handle, rstrProvideFolder, AFolder) then
    EditControl.Text := AFolder;
end;

procedure TfrmSettings.EditFolderTemplate(Sender: TObject);
var
  EditControl: TEdit;
  s: string;
begin
  if Sender = btnFolderTemplate then
    EditControl := edFolderTemplate
  else if Sender = btnFB2FolderTemplate then
    EditControl := edFB2FolderTemplate
  else if Sender = btnFBDFolderTemplate then
    EditControl := edFBDFolderTemplate
  else
  begin
    Assert(False);
    Exit;
  end;

  s := EditControl.Text;
  if EditTemplate(TpPath, s) then
    EditControl.Text := s;
end;

procedure TfrmSettings.EditFileNameTemplate(Sender: TObject);
var
  EditControl: TEdit;
  s: string;
begin
  if Sender = btnFileNameTemplate then
    EditControl := edFileNameTemplate
  else if Sender = btnFB2FileTemplate then
    EditControl := edFB2FileTemplate
  else if Sender = btnFBDFileTemplate then
    EditControl := edFBDFileTemplate
  else
  begin
    Assert(False);
    Exit;
  end;

  s := EditControl.Text;
  if EditTemplate(TpFile, s) then
    EditControl.Text := s;
end;

procedure TfrmSettings.EditTextTemplate(Sender: TObject);
var
  s: string;
begin
  s := edTitleTemplate.Text;
  if EditTemplate(TpText, s) then
    edTitleTemplate.Text := s;
end;

procedure TfrmSettings.edTimeOutChange(Sender: TObject);
begin
end;

end.
