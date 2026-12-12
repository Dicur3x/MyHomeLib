unit frm_ProgramUpdate;

interface

uses System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.Controls, Vcl.ExtCtrls,
  Winapi.Windows, Winapi.Messages, unit_ProgramUpdates, unit_ComponentUpdates, unit_UpdateNotes, unit_MHLTheme, unit_ContextToolGuide,
  unit_ControlNotifications;

type
{$IFDEF MHL_RELEASE_PERFORMANCE}
  TProgramUpdateProfile = record
    Selections, SelectionMS, NotesMS, RowsMS, LayoutMS, ChangesMS, ReleaseMS: UInt64;
  end;
{$ENDIF}
  TComponentVersionSnapshot = array[Low(UPDATE_COMPONENTS)..High(UPDATE_COMPONENTS)] of string;

  TPreparedUpdateView = record
    Job, FileName, Tag, Digest, Component, Version, URL, Notes: string;
    Size: Int64;
    Recovery: Boolean;
    Versions: TArray<string>;
  end;

  TfrmProgramUpdate = class(TNotificationForm)
  private
    FStatus, FVersion, FBytes: TLabel;
    FNotes: TUpdateNotesView;
    FNotesSplitter: TPaintBox;
    FPreferredNotesHeight, FMinNotesHeight, FMaxNotesHeight: Integer;
    FNotesDragStartY, FNotesDragStartHeight: Integer;
    FDraggingNotes: Boolean;
    FToolGuide:TContextToolGuide;
    FProgress: TProgressBar;
    FPrimary, FDownloadWithModules, FLater, FPage: TButton;
    FZoomOut, FZoomReset, FZoomIn: TButton;
    FUIUpdateCount, FNormalWidth, FNormalHeight, FSelectionDepth: Integer;
    FUIRedraw, FPresentPending: Boolean;
    FThread: TProgramDownloadThread;
    FComponentThread: TComponentUpdateThread;
    FMessageWindow: HWND;
    procedure EnsureMessageWindow;
    procedure MessageWindowProc(var Message: TMessage);
  private
    FComponents: TComponentReleases;
    FComponentWaiting: array[Low(UPDATE_COMPONENTS)..High(UPDATE_COMPONENTS)] of Boolean;
    procedure ComponentProgress(var Message: TMessage);
  private
    FComponentsView: TListView;
    FTabs: TTabControl;
    FHistorySelector: TComboBox;
    FSelectedRow: Integer;
    FRefreshingComponents: Boolean;
    FComponentCheck, FManageComponents: TButton;
    FNotifyOptional: TCheckBox;
    FChangingNotification: Boolean;
    FRequestedComponent, FRequestReason: string;
    FRequestedComponents: TArray<string>;
    FComponentRestartArgument: TFunc<string>;
    FComponentRestartAborted:TProc;
    FRequestedCheckPending: Boolean;
    FReaderOnly, FInventoryAutomatic, FInventoryCheckComponents: Boolean;
    FInventoryReady, FHistoryLoaded, FShowReadyAfterInventory: Boolean;
    FContinueApplicationCheck: TProc<Boolean>;
    FInventoryWorker: TThread;
    FInventoryRetryID: string;
    FOperationComponent: string;
    FCompactForm: TForm;
    FCompactStatus: TMemo;
    FCompactHeader, FCompactBytes: TLabel;
    FCompactProgress: TProgressBar;
    FCompactPrimary, FCompactLater: TButton;
    FRowIDs: TArray<Integer>;
    constructor CreateWindow(AOwner: TComponent; ReaderInventory: Boolean);
    procedure StartInventory(CheckReady: Boolean);
    procedure ShowPreparedUpdate(const PreparedView: TPreparedUpdateView);
    procedure InventoryCompleted(var Message: TMessage);
    procedure RunComponentCheck(Automatic: Boolean; const RetryID: string);
    procedure ManageComponentsClick(Sender: TObject);
    function RequestedReleases: TArray<TProgramRelease>;
    procedure ShowRequestedComponents;
    procedure CreateCompactPrompt;
    procedure SyncCompactPrompt;
    procedure CompactLater(Sender: TObject);
    procedure CompactClose(Sender: TObject; var Action: TCloseAction);
    function ComponentAllowed(Index: Integer): Boolean;
    function RowVisible(Value: Integer): Boolean;
    function ViewIndex(Value: Integer): Integer;
  private
    FComponentAutomatic: Boolean;
    FComponentExplicit: Boolean;
    FComponentError, FComponentErrorDetails: string;
    FComponentNotified: array[Low(UPDATE_COMPONENTS)..High(UPDATE_COMPONENTS)] of string;
    FApplicationRelease: TProgramRelease;
    FInstalledVersions: TComponentVersionSnapshot;
    FReadyVersions: TArray<string>;
    FRepairComponents: string;
    FApplicationStatus, FApplicationHistory: string;
    FApplicationVerified, FApplicationFailed: Boolean;
    FCheckingCycle, FAppPending, FComponentsPending, FCycleAutomatic, FCycleWasShown: Boolean;
    FQueue: TArray<TProgramRelease>;
    FQueueJobs: TArray<string>;
    FQueueIndex: Integer;
    FRetryQueue: Boolean;
    FQueueBytes, FQueueTotal: Int64;
    FRelease: TProgramRelease;
    FJob, FCache, FLegacyCache, FReadyFile: string;
    FInstallerProcess: THandle;
    FLaunchingInstaller: Boolean;
    FReady, FPendingInstall, FNeedsCheck, FRecovery: Boolean;
    FRestart, FCheck, FComponentCancelled: TNotifyEvent;
    procedure NotificationChanged(Sender: TObject);
    function MayNotifyComponent(Index: Integer): Boolean;
    procedure AppThemeChanged(var Message: TMessage); message WM_MHL_APP_THEME;
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure PrimaryClick(Sender: TObject);
    procedure LaterClick(Sender: TObject);
    procedure PageClick(Sender: TObject);
    procedure UpdateReleasePage;
    procedure DownloadCompleted(var Message: TMessage); message WM_PROGRAM_UPDATE_DOWNLOADED;
    procedure DownloadProgress(var Message: TMessage); message WM_PROGRAM_UPDATE_PROGRESS;
    procedure SaveReady;

    function ReadCachedHistory(const Name: string; MaxBytes: Int64 = 1400000): string;
    procedure DiscardJob;
    procedure DisplayNotes(const Notes: string);
    procedure ComponentSelected(Sender: TObject);
    procedure ComponentRowSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ViewTabChanged(Sender: TObject);
    procedure OpenChanges(Sender: TObject);
    procedure HistoryComponentSelected(Sender: TObject);
    procedure SelectRow(Value: Integer);
    procedure ComponentKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CopyComponents(Sender: TObject);
    procedure ComponentMenuPopup(Sender: TObject);
    procedure ComponentCheckClick(Sender: TObject);
    procedure ComponentsChecked(var Message: TMessage); message WM_COMPONENT_UPDATE_CHECKED;
    procedure UpdateComponentList;
    function ReleaseTitle: string;
    procedure BeginUIUpdate;
    procedure EndUIUpdate;
    procedure Present;
    function UpdateWindowVisible: Boolean;
    procedure LayoutWindow;
    procedure PaintNotesSplitter(Sender: TObject);
    procedure NotesSplitterMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure NotesSplitterMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure NotesSplitterMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure LayoutShown(Sender: TObject);
    procedure ZoomClick(Sender: TObject);
    procedure ZoomChanged(Sender: TObject);
    procedure LoadViewPreferences;
    procedure SaveViewPreferences;
    function HasApplicationDownload: Boolean;
    function SelectedSeparateComponent: Boolean;
    function AvailableUpdates: TArray<TProgramRelease>;
    function ApplicationAndModules: TArray<TProgramRelease>;
    function AvailableSummary: string;
    function ComponentCheckSummary: string;
    procedure UpdateSummary;
    procedure FinishCheckCycle;
    procedure RefreshInstalledComponents;
    function InstalledVersion(const ID: string): string;
    procedure StartQueuedDownload;
    procedure ClearQueueJobs;
  protected
    procedure InitializeLogicalFont; virtual;
    procedure DoHide; override;
    function InstallationHelperSource: string;
    function StartInstallationHelper(const Helper, Parameters, Directory: string): THandle; virtual;
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    function CreateComponentWorker(Window: HWND): TComponentUpdateThread; virtual;
    function CreateDownloadWorker(Window: HWND; const ReleaseInfo: TProgramRelease;
      const Job: string): TProgramDownloadThread; virtual;
    procedure OpenReleasePage(const URL: string); virtual;
    procedure CopyUpdateText(const Text: string); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    constructor CreateForReader(AOwner: TComponent);
    destructor Destroy; override;
    procedure SetRelease(const ReleaseInfo: TProgramRelease);
    procedure BeginCheck;
    procedure SetCurrent(const ReleaseInfo: TProgramRelease);
    procedure CheckFailed(const Error: string);
    procedure RememberHistory(const ReleaseInfo: TProgramRelease);
    procedure CheckComponents(Automatic: Boolean; const RetryID: string='');
    procedure UseReaderComponents;
    procedure RequestComponent(const ID, Reason: string; Compact: Boolean = False);
    procedure RequestComponents(const IDs: TArray<string>; const Reason: string; Compact: Boolean = True;
      const RestartArgument: TFunc<string> = nil; const RestartAborted:TProc=nil);
    function InstallComponentForOperation(const ID, Reason: string): Boolean;
    procedure UseFullWindow;
    procedure ShowFullWindow;
    procedure PrepareApplicationCheck(Automatic: Boolean; const ContinueCheck: TProc<Boolean>);
    procedure RestoreReadyInBackground;
    function StartCheckCycle(Automatic: Boolean): Boolean;
    procedure ApplicationChecked(const ReleaseInfo: TProgramRelease; Successful: Boolean; const Error: string);
    procedure ComponentsReceived(const Releases: TComponentReleases; Successful: Boolean; const Error: string;
      const CheckedIDs: TArray<string> = nil);
    function RestoreReady: Boolean;
    function LaunchInstallation: Boolean;
    function WillInstallComponent(const ID: string): Boolean;
    procedure CancelInstallation;
    property PendingInstall: Boolean read FPendingInstall;
    property OnCheck: TNotifyEvent read FCheck write FCheck;
    property OnRestart: TNotifyEvent read FRestart write FRestart;
    property OnComponentCancelled: TNotifyEvent read FComponentCancelled write FComponentCancelled;
  end;

{$IFDEF MHL_RELEASE_PERFORMANCE}
var ProgramUpdateProfile: TProgramUpdateProfile;
{$ENDIF}

implementation

uses System.StrUtils, System.IOUtils, System.JSON, System.RegularExpressions, System.Math,
  System.Types, Winapi.ShellAPI,
  Vcl.Graphics, Vcl.Menus, Vcl.Clipbrd, dm_user, unit_Settings, unit_Globals,
  unit_ProgramUpdateInstaller, unit_ProgramUpdatePaths, unit_MHLHttpClient, unit_UpdateTextCache, unit_BookSaveContinuation,
  unit_MHLExternalTools, unit_Diagnostics, frm_ComponentMaintenance, unit_HelpTopics,
  unit_OperationErrorDialog, unit_FormatComponents, Vcl.Themes;

type
  TUpdateTabs = class(TTabControl);
  TUpdateTabsStyleHook = class(TTabControlStyleHook)
  strict protected
    procedure PaintBackground(Canvas: TCanvas); override;
  end;
  TUpdateNotifyCheckBox = class(TCheckBox);
  TUpdateNotifyStyleHook = class(TCheckBoxStyleHook)
  strict protected
    procedure PaintBackground(Canvas: TCanvas); override;
  end;

procedure TUpdateNotifyStyleHook.PaintBackground(Canvas: TCanvas);
begin
  Canvas.Brush.Color := MHLThemeBackground;
  Canvas.FillRect(Control.ClientRect);
end;

procedure TUpdateTabsStyleHook.PaintBackground(Canvas: TCanvas);
begin
  // Drawing the parent's native background ignores its explicit dark palette.
  // Paint the unused tab strip from the same palette as the update window.
  Canvas.Brush.Color := MHLThemeBackground;
  Canvas.FillRect(Control.ClientRect);
end;


function ComponentDownloadSize(Bytes: Int64): string;
begin
  if Bytes>=1048576 then Result:=Format('%.1f МБ',[Bytes/1048576])
  else if Bytes>=1024 then Result:=Format('%.1f КБ',[Bytes/1024])
  else Result:=IntToStr(Bytes)+' Б';
end;

type
  TOperationComponentPrompt = class(TNotificationForm)
  private
    FStandaloneReader: Boolean;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  public
    constructor CreatePrompt(AOwner: TComponent; StandaloneReader: Boolean);
  end;

  TUpdateComponentsView = class(TListView)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

constructor TOperationComponentPrompt.CreatePrompt(AOwner: TComponent; StandaloneReader: Boolean);
begin
  FStandaloneReader:=StandaloneReader;
  inherited CreateNew(AOwner);
  if FStandaloneReader then
  begin
    PopupMode:=pmNone;
  end;
end;

procedure TOperationComponentPrompt.CreateParams(var Params: TCreateParams);
begin
  inherited;
  // Direct book opening keeps the Reader launcher hidden. Its required-module
  // prompt must remain an independent, discoverable taskbar window.
  if FStandaloneReader then
  begin
    Params.WndParent:=0;
    Params.ExStyle:=(Params.ExStyle or WS_EX_APPWINDOW) and not WS_EX_TOOLWINDOW;
  end;
end;

procedure TUpdateComponentsView.WndProc(var Message: TMessage);
var Locked, BlockInput: Boolean;
begin
  Locked:=(Owner is TfrmProgramUpdate) and
    (Assigned(TfrmProgramUpdate(Owner).FThread) or TfrmProgramUpdate(Owner).FReady);
  // Keep theme painting, scrolling and Copy available while the chosen job is
  // fixed. Do not start native mouse tracking: its final deselection can occur
  // after both an OnSelectItem callback and a posted restoration message.
  BlockInput:=False;
  if Locked then
    case Message.Msg of
      WM_LBUTTONDOWN,WM_LBUTTONDBLCLK,WM_RBUTTONDOWN,WM_RBUTTONDBLCLK,WM_CHAR:
        BlockInput:=True;
      WM_KEYDOWN: BlockInput:=Message.WParam in
        [VK_LEFT,VK_RIGHT,VK_UP,VK_DOWN,VK_HOME,VK_END,VK_PRIOR,VK_NEXT,VK_SPACE];
    end;
  if BlockInput then
  begin
    if CanFocus then SetFocus;
    Message.Result:=0;
    Exit;
  end;
  inherited;
end;

const WM_PROGRAM_UPDATE_INVENTORY = WM_APP + $0506;

type
  TProgramUpdateInventory = class(TThread)
  private
    FPath, FCache, FLegacyCache, FComponentHistoryFile, FChangesFile: string;
    FWindow: HWND;
    FReaderOnly, FCheckReady, FLoadHistory: Boolean;
  protected
    procedure Execute; override;
  public
    Versions: TComponentVersionSnapshot;
    Repair, History: string;
    Components: TComponentReleases;
    Ready: TPreparedUpdateView;
    constructor Create(const AppPath, Cache, LegacyCache, ComponentHistoryFile, ChangesFile: string;
      Window: HWND; ReaderOnly, CheckReady, LoadHistory: Boolean);
  end;

function ReaderComponentAllowed(const ID: string): Boolean;
begin
  Result:=IndexText(ID,['SQLite','AlReader','SumatraPDF','MHLMcpServer',
    'Zstandard',JPEG_XL_ENCODER_COMPONENT])<0;
end;

procedure ReadInstalledComponents(const AppPath: string; ReaderOnly: Boolean;
  out Versions: TComponentVersionSnapshot; out Repair: string; Worker: TThread = nil);
begin
  Repair:='';
  for var I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
  begin
    if Assigned(Worker) and TThread.CheckTerminated then Exit;
    var ID:=UPDATE_COMPONENTS[I].ID;
    if ReaderOnly and not ReaderComponentAllowed(ID) then Continue;
    Versions[I]:=UsableComponentVersion(AppPath,ID);
    if (Versions[I]='') and not IsOptionalComponent(ID) then Repair:=ID;
  end;
  if not ReaderOnly and (UpdateFileVersion(AppPath+InstalledUpdateHelperName(AppPath))='') then
  begin
    if Repair<>'' then Repair:=Repair+', ';
    Repair:=Repair+'механизм обновления';
  end;
end;

function ReadPreparedUpdate(const Cache, AppPath: string; ReaderOnly: Boolean;
  const Versions: TComponentVersionSnapshot; const Repair: string; out Update: TPreparedUpdateView): Boolean; forward;

constructor TProgramUpdateInventory.Create(const AppPath, Cache, LegacyCache, ComponentHistoryFile, ChangesFile: string;
  Window: HWND; ReaderOnly, CheckReady, LoadHistory: Boolean);
begin
  inherited Create(True);
  FPath:=AppPath; FWindow:=Window; FReaderOnly:=ReaderOnly; FCheckReady:=CheckReady;
  FCache:=Cache; FLegacyCache:=LegacyCache; FLoadHistory:=LoadHistory;
  FComponentHistoryFile:=ComponentHistoryFile; FChangesFile:=ChangesFile;
end;

procedure TProgramUpdateInventory.Execute;
begin
  try
    ReadInstalledComponents(FPath,FReaderOnly,Versions,Repair,Self);
    if Terminated then Exit;
    if FCheckReady then
      if not ReadPreparedUpdate(FLegacyCache,FPath,FReaderOnly,Versions,Repair,Ready) and
        not SameText(FCache,FLegacyCache) then
        ReadPreparedUpdate(FCache,FPath,FReaderOnly,Versions,Repair,Ready);
    if Terminated then Exit;
    if FLoadHistory then
    begin
      var CachedFeed:=ReadUpdateHistory(FComponentHistoryFile,8388608);
      if CachedFeed<>'' then
        ParseComponentFeed(CachedFeed,PROGRAM_RELEASE_VERSION,'[]',Components,False);
      LoadComponentHistory(FLegacyCache,Components);
      if not SameText(FCache,FLegacyCache) then LoadComponentHistory(FCache,Components);
      History:=ReadUpdateHistory(TPath.Combine(FCache,'notes.txt'));
      if (History.Trim='') and not SameText(FCache,FLegacyCache) then
        History:=ReadUpdateHistory(TPath.Combine(FLegacyCache,'notes.txt'));
      if History.Trim='' then History:=ReadUpdateHistory(FChangesFile);
    end;
  except on E:Exception do LogDiagnosticError('program-update-inventory',E); end;
  if not Terminated then PostMessage(FWindow,WM_PROGRAM_UPDATE_INVENTORY,WPARAM(Self),0);
end;

constructor TfrmProgramUpdate.Create(AOwner: TComponent);
begin
  CreateWindow(AOwner,False);
end;

constructor TfrmProgramUpdate.CreateForReader(AOwner: TComponent);
begin
  CreateWindow(AOwner,True);
end;

constructor TfrmProgramUpdate.CreateWindow(AOwner: TComponent; ReaderInventory: Boolean);
var Menu: TPopupMenu; Entry: TMenuItem;
begin
  inherited CreateNew(AOwner);
  FReaderOnly:=ReaderInventory;
  LogDiagnosticTrace('program-update-window','initializing controls');
  if FReaderOnly then Caption:='Компоненты HomeLibre Reader' else Caption:='Обновление HomeLibre';
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMinimize, biMaximize];
  Position := poMainFormCenter; ClientWidth := 960; ClientHeight := 760;
  Constraints.MinWidth := 760; Constraints.MinHeight := 560;
  DoubleBuffered := True;
  OnShow:=LayoutShown;
  InitializeLogicalFont;
  FVersion := TLabel.Create(Self); FVersion.Parent := Self; FVersion.Name:='UpdateVersion';
  FVersion.AutoSize:=False; FVersion.EllipsisPosition:=epEndEllipsis; FVersion.ShowHint:=True;
  FVersion.SetBounds(20, 16, 700, 20); FVersion.Font.Style := [fsBold];
  FVersion.Caption := 'Текущая версия: ' + ReleaseDisplayVersion(PROGRAM_RELEASE_VERSION);
  FStatus := TLabel.Create(Self); FStatus.Parent := Self; FStatus.Name := 'UpdateStatus';
  FTabs:=TUpdateTabs.Create(Self); FTabs.Parent:=Self; FTabs.Name:='UpdateTabs';
  FTabs.Tabs.Add('Обновления'); FTabs.Tabs.Add('Список изменений'); FTabs.TabIndex:=0;
  FTabs.OnChange:=ViewTabChanged;
  FHistorySelector:=TComboBox.Create(Self); FHistorySelector.Parent:=Self;
  FHistorySelector.Name:='UpdateHistoryComponent'; FHistorySelector.Style:=csDropDownList;
  FHistorySelector.Items.Add('HomeLibre');
  for var ComponentIndex:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
    FHistorySelector.Items.Add(ComponentTitle(ComponentIndex));
  FHistorySelector.ItemIndex:=0; FHistorySelector.Visible:=False;
  FHistorySelector.OnChange:=HistoryComponentSelected;
  FComponentsView:=TUpdateComponentsView.Create(Self); FComponentsView.Parent:=Self;
  FComponentsView.Name:='UpdateComponents'; FComponentsView.ViewStyle:=vsReport;
  FComponentsView.ReadOnly:=True; FComponentsView.RowSelect:=True;
  FComponentsView.HideSelection:=False; FComponentsView.MultiSelect:=False;
  FComponentsView.DoubleBuffered:=True;
  FComponentsView.Columns.Add.Caption:='Компонент';
  FComponentsView.Columns.Add.Caption:='Установлено';
  FComponentsView.Columns.Add.Caption:='Доступно';
  FComponentsView.Columns.Add.Caption:='Состояние';
  FComponentsView.OnSelectItem:=ComponentRowSelected;
  FComponentsView.OnKeyDown:=ComponentKeyDown;
  FComponentsView.OnDblClick:=OpenChanges;
  Menu:=TPopupMenu.Create(Self); FComponentsView.PopupMenu:=Menu; Menu.OnPopup:=ComponentMenuPopup;
  Entry:=TMenuItem.Create(Menu); Entry.Caption:='Копировать строку'; Entry.OnClick:=CopyComponents; Menu.Items.Add(Entry);
  Entry:=TMenuItem.Create(Menu); Entry.Caption:='Копировать список'; Entry.Tag:=1; Entry.OnClick:=CopyComponents; Menu.Items.Add(Entry);
  Entry:=TMenuItem.Create(Menu); Entry.Caption:='Копировать сведения об ошибке'; Entry.Tag:=2; Entry.OnClick:=CopyComponents; Menu.Items.Add(Entry);
  Entry:=TMenuItem.Create(Menu); Entry.Caption:='Удалить модуль…'; Entry.Tag:=3; Entry.OnClick:=ManageComponentsClick; Menu.Items.Add(Entry);
  FComponentCheck := TButton.Create(Self); FComponentCheck.Parent := Self; FComponentCheck.Name:='UpdateCheckComponents';
  FComponentCheck.SetBounds(500, 47, 220, 27); FComponentCheck.Caption := 'Проверить всё';
  FComponentCheck.OnClick := ComponentCheckClick;
  FManageComponents:=TButton.Create(Self); FManageComponents.Parent:=Self; FManageComponents.Name:='ManageOptionalComponents';
  FManageComponents.Caption:='Модули…'; FManageComponents.OnClick:=ManageComponentsClick;
  FNotifyOptional:=TUpdateNotifyCheckBox.Create(Self); FNotifyOptional.Parent:=Self;
  FNotifyOptional.Name:='NotifyOptionalComponent';
  FNotifyOptional.Caption:='Сообщать об обновлениях этого компонента'; FNotifyOptional.OnClick:=NotificationChanged;
  FStatus.SetBounds(20, 88, 700, 60); FStatus.AutoSize := False; FStatus.WordWrap := True;
  FNotes := TUpdateNotesView.Create(Self); FNotes.Parent := Self;
  FNotes.SetBounds(20, 155, 700, 238);
  FNotesSplitter:=TPaintBox.Create(Self);
  FNotesSplitter.Name:='UpdateNotesSplitter';
  FNotesSplitter.Parent:=Self;
  FNotesSplitter.Cursor:=crVSplit;
  FNotesSplitter.Hint:='Потяните, чтобы изменить высоту списка изменений';
  FNotesSplitter.ShowHint:=True;
  FNotesSplitter.OnPaint:=PaintNotesSplitter;
  FNotesSplitter.OnMouseDown:=NotesSplitterMouseDown;
  FNotesSplitter.OnMouseMove:=NotesSplitterMouseMove;
  FNotesSplitter.OnMouseUp:=NotesSplitterMouseUp;
  FBytes := TLabel.Create(Self); FBytes.Parent := Self;
  FBytes.Name:='UpdateBytes';
  FBytes.Caption:=''; FBytes.AutoSize:=False; FBytes.ShowHint:=True;
  FBytes.SetBounds(20, 430, 700, 18);
  FProgress := TProgressBar.Create(Self); FProgress.Parent := Self; FProgress.Name := 'UpdateProgress';
  FProgress.SetBounds(20, 404, 700, 18); FProgress.Max := 100;
  FPrimary := TButton.Create(Self); FPrimary.Parent := Self; FPrimary.Name:='UpdatePrimary';
  FPrimary.SetBounds(20, 473, 420, 30); FPrimary.OnClick := PrimaryClick; FPrimary.Default := True;
  FDownloadWithModules := TButton.Create(Self);
  FDownloadWithModules.Parent := Self; FDownloadWithModules.Name := 'UpdateWithModules';
  FDownloadWithModules.Caption := 'Скачать с модулями'; FDownloadWithModules.OnClick := PrimaryClick;
  FDownloadWithModules.ShowHint := True;
  FDownloadWithModules.Hint := 'Скачать HomeLibre и обновления установленных модулей. SQLite входит в пакет HomeLibre.';
  FDownloadWithModules.Visible := False;
  FPage := TButton.Create(Self); FPage.Parent := Self; FPage.Name := 'UpdateReleasePage';
  FPage.SetBounds(460, 473, 125, 30); FPage.Caption := 'Открыть GitHub'; FPage.OnClick := PageClick;
  FLater := TButton.Create(Self); FLater.Parent := Self; FLater.Name := 'UpdateLater';
  FLater.SetBounds(605, 473, 115, 30); FLater.Caption := 'Позже'; FLater.OnClick := LaterClick;
  FCache := ProgramUpdateCache(Settings.AppPath);
  FLegacyCache := ProgramUpdateCache(Settings.AppPath, True);
  FZoomOut := TButton.Create(Self); FZoomOut.Parent := Self;
  FZoomOut.Caption := 'A−'; FZoomOut.Tag := -10; FZoomOut.OnClick := ZoomClick;
  FZoomOut.Hint := 'Уменьшить текст (Ctrl + колёсико)'; FZoomOut.ShowHint := True;
  FZoomReset := TButton.Create(Self); FZoomReset.Parent := Self;
  FZoomReset.Caption := '100%'; FZoomReset.OnClick := ZoomClick;
  FZoomReset.Hint := 'Обычный размер текста'; FZoomReset.ShowHint := True;
  FToolGuide:=TContextToolGuide.CreateForTool(Self,Self,'program-updates','Как обновить HomeLibre и модули',
    'Нажмите «Проверить всё», чтобы получить доступные версии. Выберите строку программы или модуля, чтобы увидеть, что можно обновить.',
    '«Скачать HomeLibre» обновляет программу. Кнопка «Скачать с модулями» добавляет доступные обновления установленных модулей. '+
    'Чтобы обновить один модуль, выберите его в списке. Установка начинается после подтверждения.'+sLineBreak+sLineBreak+
    'В «Модули…» можно посмотреть дополнительные установленные компоненты и убрать те, которыми вы не пользуетесь.',
    HELP_MODULE_MAINTENANCE,'');
  FToolGuide.Name:='UpdatesContextGuide';
  FToolGuide.HelpButton.Anchors:=[akLeft,akTop];
  FZoomIn := TButton.Create(Self); FZoomIn.Parent := Self;
  FZoomIn.Caption := 'A+'; FZoomIn.Tag := 10; FZoomIn.OnClick := ZoomClick;
  FZoomIn.Hint := 'Увеличить текст (Ctrl + колёсико)'; FZoomIn.ShowHint := True;
  FNotes.OnZoomChanged := ZoomChanged;
  FNeedsCheck := True;
  FStatus.Caption := 'История последних выпусков';
  FApplicationStatus := FStatus.Caption;
  UpdateComponentList; SelectRow(0);
  LoadViewPreferences;
  ScaleForPPI(Screen.PixelsPerInch);
  ApplyMHLControlTheme(Self); FNotes.ApplyTheme;
  FComponentsView.StyleElements:=FComponentsView.StyleElements-[seFont,seClient];
  if MHLThemeDark then FComponentsView.Color:=RGB(30,31,34) else FComponentsView.Color:=clWindow;
  LayoutWindow;
  LogDiagnosticTrace('program-update-window','initialized');
end;

procedure TfrmProgramUpdate.InitializeLogicalFont;
begin
  // The form starts at logical DPI, while the system font may already carry
  // high-DPI pixels. Normalize before the form scales its child controls.
  Font.PixelsPerInch:=CurrentPPI;
  Font.Assign(Screen.MessageFont);
end;

destructor TfrmProgramUpdate.Destroy;
var Message: TMsg;
begin
  Inc(FUIUpdateCount); // Child destruction must not run layout on released controls.
  // The installer is allowed to outlive this form and wait for normal shutdown.
  if FInstallerProcess<>0 then CloseHandle(FInstallerProcess);
  if Assigned(FComponentsView) then FComponentsView.OnSelectItem:=nil;
  if Assigned(FTabs) then FTabs.OnChange:=nil;
  if Assigned(FHistorySelector) then FHistorySelector.OnChange:=nil;
  SaveViewPreferences;
  if Assigned(FInventoryWorker) then
  begin FInventoryWorker.Terminate; FreeAndNil(FInventoryWorker); end;
  if Assigned(FComponentThread) then
  // TThread.Destroy joins and also resumes a canceled Create(True) thread
  // after a pre-Start UI failure; an explicit WaitFor would deadlock there.
  begin FComponentThread.Terminate; FreeAndNil(FComponentThread); end;
  if Assigned(FThread) then
  begin FThread.Terminate; FreeAndNil(FThread); end;
  // Producers finish before their stable delivery window or UI state disappears.
  if FMessageWindow <> 0 then
  begin
    while PeekMessage(Message, FMessageWindow, WM_PROGRAM_UPDATE_DOWNLOADED,
      WM_PROGRAM_UPDATE_INVENTORY, PM_REMOVE) do ;
    DeallocateHWnd(FMessageWindow); FMessageWindow := 0;
  end;
  // Keep a verified ready update when installation is postponed or the app exits.
  if not FReady then DiscardJob;
  ClearQueueJobs;
  inherited;
end;

procedure TfrmProgramUpdate.AppThemeChanged(var Message: TMessage);
begin
  if csDestroying in ComponentState then Exit;
  if Assigned(FCompactForm) then ApplyMHLControlTheme(FCompactForm);
  if Assigned(FNotes) then FNotes.ApplyTheme;
  if Assigned(FComponentsView) then
  begin
    FComponentsView.StyleElements:=FComponentsView.StyleElements-[seFont,seClient];
    FComponentsView.Font.Color:=MHLThemeText;
    if MHLThemeDark then FComponentsView.Color:=RGB(30,31,34) else FComponentsView.Color:=clWindow;
  end;
end;

procedure TfrmProgramUpdate.BeginUIUpdate;
begin
  if FUIUpdateCount = 0 then
  begin
    DisableAlign;
    FUIRedraw := HandleAllocated and IsWindowVisible(Handle);
    if FUIRedraw then SendMessage(Handle, WM_SETREDRAW, 0, 0);
  end;
  Inc(FUIUpdateCount);
end;

procedure TfrmProgramUpdate.EndUIUpdate;
begin
  Dec(FUIUpdateCount);
  if FUIUpdateCount <> 0 then Exit;
  EnableAlign; LayoutWindow;
  if FUIRedraw then
  begin
    SendMessage(Handle, WM_SETREDRAW, 1, 0);
    RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN);
  end;
  FUIRedraw := False;
  if FPresentPending then begin FPresentPending := False; Present; end;
end;

function TfrmProgramUpdate.UpdateWindowVisible: Boolean;
begin
  Result:=Visible or (Assigned(FCompactForm) and FCompactForm.Visible);
end;

procedure TfrmProgramUpdate.Present;
begin
  // Row selection already belongs to this window. Repeated activation can
  // wait on foreground restrictions and disrupt a newly focused child.
  if FSelectionDepth>0 then Exit;
  if FUIUpdateCount > 0 then begin FPresentPending := True; Exit; end;
  if FCheckingCycle then FCycleWasShown:=True;
  if Assigned(FCompactForm) then
  begin
    SyncCompactPrompt;
    if not FCompactForm.Visible then FCompactForm.Show;
    FCompactForm.BringToFront; Exit;
  end;
  if not Visible then Show;
  BringToFront;
end;

procedure TfrmProgramUpdate.Resize;
begin
  inherited;
  if Assigned(FZoomIn) and (FUIUpdateCount = 0) then LayoutWindow;
end;

procedure TfrmProgramUpdate.LayoutShown(Sender: TObject);
begin
  LayoutWindow;
  if not Assigned(FCompactForm) then FToolGuide.FirstUse;
end;

procedure TfrmProgramUpdate.DoHide;
begin
  if Assigned(FToolGuide) then FToolGuide.Hide;
  inherited;
end;

procedure TfrmProgramUpdate.CMFontChanged(var Message: TMessage);
begin
  inherited;
  if Assigned(FZoomIn) and (FUIUpdateCount=0) then LayoutWindow;
end;

procedure TfrmProgramUpdate.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  if Assigned(FZoomIn) and (FUIUpdateCount=0) then LayoutWindow;
end;

procedure TfrmProgramUpdate.LayoutWindow;
var Margin, Gap, Width, ButtonTop, NotesTop, NotesBottom, StatusHeight, TableHeight: Integer;
  BodyHeight, DividerHeight, DesiredNotesHeight: Integer;
  TextHeight, ButtonHeight, TopHeight, TabsTop, TableTop, PageWidth, LaterWidth, ModulesWidth, FooterHeight,
  BytesHeight, TransferHeight, OptionalHeight: Integer;
  Bounds: TRect;
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted: UInt64;{$ENDIF}
  function S(Value: Integer): Integer;
  begin Result := MulDiv(Value, CurrentPPI, 96); end;
begin
  if not Assigned(FZoomIn) then Exit;
  if Assigned(FCompactForm) then begin SyncCompactPrompt; Exit; end;
  // The full window already has a check button. Keep the footer for the
  // selected action, including a retry limited to one failed component.
  FPrimary.Visible := FReady or Assigned(FThread) or not FNeedsCheck or
    (FRequestedComponent <> '') or ((FSelectedRow > 0) and
    (FComponents[FSelectedRow - 1].ComponentError <> ''));
  FPrimary.Default := FPrimary.Visible and not FReady;
  FComponentCheck.Default := not FPrimary.Visible;
  if FReady and (ActiveControl=FPrimary) and FLater.CanFocus then ActiveControl:=FLater;
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted:=GetTickCount64;{$ENDIF}
  DisableAlign;
  try
    Margin := S(12); Gap := S(8); Width := ClientWidth - 2 * Margin;
    Canvas.Font.Assign(Font); TextHeight:=Canvas.TextHeight('Mg');
    ButtonHeight:=Max(S(30),TextHeight+S(12)); TopHeight:=Max(S(26),TextHeight+S(8));
    TabsTop:=S(8)+TopHeight+Gap; TableTop:=TabsTop+ButtonHeight+Gap;
    OptionalHeight:=0;
    if Assigned(FNotifyOptional) then
    begin
      FNotifyOptional.Visible:=(FSelectedRow>0) and IsOptionalComponent(UPDATE_COMPONENTS[FSelectedRow-1].ID);
      if FNotifyOptional.Visible then
      begin
        OptionalHeight:=Max(S(24),TextHeight+S(4))+Gap;
        FChangingNotification:=True;
        try FNotifyOptional.Checked:=ComponentNotificationEnabled(UPDATE_COMPONENTS[FSelectedRow-1].ID,Settings.OptionalComponentUpdates);
        finally FChangingNotification:=False; end;
      end;
      FNotifyOptional.Enabled:=not Assigned(FThread) and not FReady;
    end;
    FVersion.Hint:=FVersion.Caption;
    FVersion.SetBounds(Margin,S(10),Max(S(80),Width-S(194)),TopHeight);
    FToolGuide.HelpButton.SetBounds(ClientWidth-Margin-S(188),S(8),S(30),TopHeight);
    FZoomOut.SetBounds(ClientWidth-Margin-S(150),S(8),S(40),TopHeight);
    FZoomReset.SetBounds(ClientWidth-Margin-S(105),S(8),S(60),TopHeight);
    FZoomIn.SetBounds(ClientWidth-Margin-S(40),S(8),S(40),TopHeight);
    FComponentCheck.SetBounds(ClientWidth-Margin-S(220),TabsTop,S(130),ButtonHeight);
    FManageComponents.SetBounds(ClientWidth-Margin-S(82),TabsTop,S(82),ButtonHeight);
    FManageComponents.Enabled:=not Assigned(FThread) and not FReady and not Assigned(FComponentThread) and not FCheckingCycle;
    FTabs.SetBounds(Margin,TabsTop,Width-S(220)-Gap,ButtonHeight);
    FComponentsView.Visible:=FTabs.TabIndex=0;
    FHistorySelector.Visible:=FTabs.TabIndex=1;
    FHistorySelector.SetBounds(Margin,TableTop,Width,ButtonHeight);
    FHistorySelector.Enabled:=not (Assigned(FThread) or FReady);
    Canvas.Font.Assign(Font); Bounds := Rect(0, 0, Width, 0);
    DrawText(Canvas.Handle, PChar(FStatus.Caption), Length(FStatus.Caption), Bounds,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    StatusHeight := Max(TextHeight+S(4),Min(Bounds.Height+S(4),3*TextHeight+S(4)));
    FStatus.ShowHint:=True; FStatus.Hint:=FStatus.Caption;
    PageWidth:=Max(S(125),Canvas.TextWidth(FPage.Caption)+S(24));
    LaterWidth:=Max(S(115),Canvas.TextWidth(FLater.Caption)+S(24));
    FDownloadWithModules.Visible:=(FSelectedRow=0) and not FReaderOnly and
      FPrimary.Enabled and not FNeedsCheck and not FReady and not FRetryQueue and
      not Assigned(FThread) and (FRepairComponents='') and (Length(ApplicationAndModules)>1);
    ModulesWidth:=0;
    if FDownloadWithModules.Visible then ModulesWidth:=Canvas.TextWidth(FDownloadWithModules.Caption)+S(24)+Gap;
    FooterHeight:=ButtonHeight;
    if FPrimary.Visible and
      (Width-PageWidth-LaterWidth-ModulesWidth-2*Gap<Max(S(160),Canvas.TextWidth(FPrimary.Caption)+S(24))) then
      FooterHeight:=2*ButtonHeight+Gap;
    ButtonTop := ClientHeight - Margin - FooterHeight;
    BytesHeight:=Max(S(20),TextHeight+S(4));
    TransferHeight:=S(18)+2*Gap+BytesHeight;
    FProgress.Visible := Assigned(FThread) or FReady or (FBytes.Caption <> '');
    NotesBottom:=ButtonTop-Gap;
    if FProgress.Visible then Dec(NotesBottom,TransferHeight);
    TableHeight:=S(204);
    if FComponentsView.HandleAllocated and (FComponentsView.Items.Count>0) then
    begin
      Bounds:=FComponentsView.Items[0].DisplayRect(drBounds);
      TableHeight:=Max(TableHeight,Bounds.Top+Bounds.Height*Min(FComponentsView.Items.Count,Length(UPDATE_COMPONENTS)+1)+S(8));
    end;
    DividerHeight:=S(10);
    if FTabs.TabIndex=0 then
    begin
      BodyHeight:=Max(0,NotesBottom-TableTop-2*Gap-StatusHeight-OptionalHeight-DividerHeight);
      FMinNotesHeight:=Min(S(112),BodyHeight div 2);
      FMaxNotesHeight:=BodyHeight-Min(S(120),BodyHeight div 2);
      if FPreferredNotesHeight>0 then DesiredNotesHeight:=S(FPreferredNotesHeight)
      else DesiredNotesHeight:=Max(BodyHeight-TableHeight,BodyHeight*2 div 5);
      TableHeight:=BodyHeight-EnsureRange(DesiredNotesHeight,FMinNotesHeight,FMaxNotesHeight);
    end;
    FComponentsView.SetBounds(Margin,TableTop,Width,TableHeight);
    FComponentsView.Columns[0].Width:=Width*42 div 100;
    FComponentsView.Columns[1].Width:=Width*16 div 100;
    FComponentsView.Columns[2].Width:=Width*16 div 100;
    FComponentsView.Columns[3].Width:=Width-FComponentsView.Columns[0].Width-
      FComponentsView.Columns[1].Width-FComponentsView.Columns[2].Width-S(22);
    FStatus.SetBounds(Margin, FComponentsView.Top+FComponentsView.Height+Gap, Width, StatusHeight);
    if FTabs.TabIndex=1 then
      FStatus.SetBounds(Margin,FHistorySelector.Top+FHistorySelector.Height+Gap,Width,StatusHeight);
    if FooterHeight=ButtonHeight then
    begin
      FPrimary.SetBounds(Margin,ButtonTop,Width-PageWidth-LaterWidth-ModulesWidth-2*Gap,ButtonHeight);
      FPage.SetBounds(ClientWidth-Margin-PageWidth-LaterWidth-Gap,ButtonTop,PageWidth,ButtonHeight);
      FLater.SetBounds(ClientWidth-Margin-LaterWidth,ButtonTop,LaterWidth,ButtonHeight);
    end
    else
    begin
      FPrimary.SetBounds(Margin,ButtonTop,Width-ModulesWidth,ButtonHeight);
      FPage.SetBounds(Margin,ButtonTop+ButtonHeight+Gap,Max(PageWidth,(Width-Gap) div 2),ButtonHeight);
      FLater.SetBounds(FPage.Left+FPage.Width+Gap,FPage.Top,Width-FPage.Width-Gap,ButtonHeight);
    end;
    if FDownloadWithModules.Visible then
      FDownloadWithModules.SetBounds(FPrimary.Left+FPrimary.Width+Gap,ButtonTop,ModulesWidth-Gap,ButtonHeight);
    FBytes.Visible := FProgress.Visible;
    FProgress.SetBounds(Margin, ButtonTop - TransferHeight, Width, S(18));
    FBytes.SetBounds(Margin, ButtonTop - Gap - BytesHeight, Width, BytesHeight);
    FBytes.Hint:=FBytes.Caption;
    NotesTop := FStatus.Top + StatusHeight + Gap;
    if OptionalHeight>0 then FNotifyOptional.SetBounds(Margin,NotesTop,Width,OptionalHeight-Gap);
    Inc(NotesTop,OptionalHeight);
    FNotesSplitter.Visible:=FTabs.TabIndex=0;
    if FNotesSplitter.Visible then
    begin
      FNotesSplitter.SetBounds(Margin,NotesTop,Width,DividerHeight);
      Inc(NotesTop,DividerHeight);
    end
    else FDraggingNotes:=False;
    NotesBottom := ButtonTop - Gap;
    if FProgress.Visible then NotesBottom := FProgress.Top - Gap;
    FNotes.SetBounds(Margin, NotesTop, Width, Max(0, NotesBottom - NotesTop));
    if WindowState = wsNormal then
    begin
      FNormalWidth := MulDiv(ClientWidth, 96, CurrentPPI);
      FNormalHeight := MulDiv(ClientHeight, 96, CurrentPPI);
    end;
  finally
    EnableAlign;
    {$IFDEF MHL_RELEASE_PERFORMANCE}Inc(ProgramUpdateProfile.LayoutMS,GetTickCount64-ProfileStarted);{$ENDIF}
  end;
end;

procedure TfrmProgramUpdate.PaintNotesSplitter(Sender: TObject);
var Y, GripHalfWidth: Integer;
begin
  Y:=FNotesSplitter.Height div 2;
  GripHalfWidth:=MulDiv(16,CurrentPPI,96);
  with FNotesSplitter.Canvas do
  begin
    if MHLThemeDark then Pen.Color:=RGB(65,67,71) else Pen.Color:=RGB(208,211,216);
    MoveTo(0,Y);
    LineTo(FNotesSplitter.Width,Y);
    if MHLThemeDark then Pen.Color:=RGB(127,130,137) else Pen.Color:=RGB(127,132,142);
    MoveTo(FNotesSplitter.Width div 2-GripHalfWidth,Y);
    LineTo(FNotesSplitter.Width div 2+GripHalfWidth,Y);
  end;
end;

procedure TfrmProgramUpdate.NotesSplitterMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button<>mbLeft) or not FNotesSplitter.Visible then Exit;
  FNotesDragStartY:=FNotesSplitter.ClientToScreen(Point(X,Y)).Y;
  FNotesDragStartHeight:=FNotes.Height;
  FDraggingNotes:=True;
end;

procedure TfrmProgramUpdate.NotesSplitterMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var DesiredHeight: Integer;
begin
  if not FDraggingNotes or not (ssLeft in Shift) then Exit;
  DesiredHeight:=EnsureRange(FNotesDragStartHeight+FNotesDragStartY-
    FNotesSplitter.ClientToScreen(Point(X,Y)).Y,FMinNotesHeight,FMaxNotesHeight);
  if DesiredHeight=FNotes.Height then Exit;
  FPreferredNotesHeight:=MulDiv(DesiredHeight,96,CurrentPPI);
  LayoutWindow;
end;

procedure TfrmProgramUpdate.NotesSplitterMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button<>mbLeft) or not FDraggingNotes then Exit;
  try NotesSplitterMouseMove(Sender,Shift+[ssLeft],X,Y);
  finally FDraggingNotes:=False; end;
end;

procedure TfrmProgramUpdate.ViewTabChanged(Sender: TObject);
begin
  LayoutWindow;
end;

procedure TfrmProgramUpdate.OpenChanges(Sender: TObject);
begin
  FTabs.TabIndex:=1; ViewTabChanged(nil);
end;

procedure TfrmProgramUpdate.HistoryComponentSelected(Sender: TObject);
begin
  if FRefreshingComponents or (FHistorySelector.ItemIndex<0) then Exit;
  FRequestedComponent:=''; FRequestedComponents:=nil; FRequestReason:='';
  FComponentRestartArgument:=nil; FComponentRestartAborted:=nil;
  SelectRow(FRowIDs[FHistorySelector.ItemIndex]); ComponentSelected(nil);
end;

procedure TfrmProgramUpdate.ZoomClick(Sender: TObject);
begin
  if Sender = FZoomReset then FNotes.ZoomPercent := 100
  else FNotes.ZoomPercent := FNotes.ZoomPercent + TButton(Sender).Tag;
end;

procedure TfrmProgramUpdate.ZoomChanged(Sender: TObject);
begin
  FZoomReset.Caption := IntToStr(FNotes.ZoomPercent) + '%';
end;

function TfrmProgramUpdate.ReadCachedHistory(const Name: string; MaxBytes: Int64): string;
begin
  Result := ReadUpdateHistory(TPath.Combine(FCache, Name), MaxBytes);
  if Result = '' then Result := ReadUpdateHistory(TPath.Combine(FLegacyCache, Name), MaxBytes);
end;

procedure TfrmProgramUpdate.LoadViewPreferences;
var Root: TJSONValue; Width, Height, Zoom, Tab, NotesHeight: Integer; Maximized: Boolean;
begin
  Root := TJSONObject.ParseJSONValue(ReadCachedHistory('view.json', 4096));
  try
    if not (Root is TJSONObject) then Exit;
    if TJSONObject(Root).TryGetValue<Integer>('width', Width) then
      ClientWidth := EnsureRange(Width, 760, Max(760, MulDiv(Screen.WorkAreaWidth - 40, 96, Screen.PixelsPerInch)));
    if TJSONObject(Root).TryGetValue<Integer>('height', Height) then
      ClientHeight := EnsureRange(Height, 560, Max(560, MulDiv(Screen.WorkAreaHeight - 70, 96, Screen.PixelsPerInch)));
    if TJSONObject(Root).TryGetValue<Integer>('zoom', Zoom) then FNotes.ZoomPercent := Zoom;
    if TJSONObject(Root).TryGetValue<Integer>('notesHeight',NotesHeight) then
      FPreferredNotesHeight:=EnsureRange(NotesHeight,0,8192);
    if TJSONObject(Root).TryGetValue<Integer>('tab',Tab) then FTabs.TabIndex:=EnsureRange(Tab,0,1);
    if TJSONObject(Root).TryGetValue<Boolean>('maximized', Maximized) and Maximized then WindowState := wsMaximized;
  finally Root.Free; end;
end;

procedure TfrmProgramUpdate.SaveViewPreferences;
var Root: TJSONObject;
begin
  if not Assigned(FNotes) or (FNormalWidth = 0) then Exit;
  Root := TJSONObject.Create;
  try
    Root.AddPair('width', TJSONNumber.Create(FNormalWidth));
    Root.AddPair('height', TJSONNumber.Create(FNormalHeight));
    Root.AddPair('zoom', TJSONNumber.Create(FNotes.ZoomPercent));
    Root.AddPair('tab',TJSONNumber.Create(FTabs.TabIndex));
    if FPreferredNotesHeight>0 then Root.AddPair('notesHeight',TJSONNumber.Create(FPreferredNotesHeight));
    Root.AddPair('maximized', TJSONBool.Create(WindowState = wsMaximized));
    WriteUpdateHistory(IncludeTrailingPathDelimiter(FCache) + 'view.json', Root.ToJSON);
  finally Root.Free; end;
end;

procedure TfrmProgramUpdate.DiscardJob;
begin
  FReadyVersions:=nil;
  if FJob = '' then Exit;
  try CleanProgramUpdate(FJob); except end;
  FJob := '';
end;

procedure TfrmProgramUpdate.SetRelease(const ReleaseInfo: TProgramRelease);
{$IFDEF MHL_RELEASE_PERFORMANCE}var ProfileStarted: UInt64;{$ENDIF}
begin
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted:=GetTickCount64;{$ENDIF}
  BeginUIUpdate;
  try
  if ReleaseInfo.ComponentID = '' then
  begin FApplicationRelease:=ReleaseInfo; FApplicationVerified:=True; FApplicationFailed:=False; end;
  if FRecovery or Assigned(FThread) or FReady then
  begin Present; Exit; end;
  if FRetryQueue then ClearQueueJobs;
  if ReleaseInfo.ComponentID = '' then
  begin SelectRow(0); FVersion.Caption := 'Текущая версия: ' + ReleaseDisplayVersion(PROGRAM_RELEASE_VERSION); end;
  FReady := False; FNeedsCheck := False; FRecovery := False; DiscardJob; FRelease := ReleaseInfo;
  UpdateReleasePage;
  FLater.Caption := 'Позже'; FLater.Enabled := True;
  if FRelease.History.Trim <> '' then DisplayNotes(FRelease.History)
  else DisplayNotes(FRelease.Changelog);
  FStatus.Caption := 'Доступно обновление ' + ReleaseTitle + '.' + sLineBreak +
    'Настройки, коллекции и история чтения сохранятся.';
  FProgress.Position := 0; FBytes.Caption := '';
  FPrimary.Caption := 'Скачать обновление'; FPrimary.Enabled := True;
  if FRelease.DownloadURL = '' then FPrimary.Caption := 'Скачать со страницы выпуска';
  if FRelease.CheckOnly then
  begin
    FPrimary.Caption:='Проверить у автора';
    if FRelease.ComponentID='DocSharp' then FStatus.Caption:=FRelease.ComponentWarning
    else FStatus.Caption:='У автора доступна версия '+ComponentDisplayVersion(FRelease.ComponentID,FRelease.ComponentVersion)+'. Официальный Windows-архив пока не удалось подтвердить.';
  end;
  // A cached row selection updates its summary once in ComponentSelected.
  if FSelectionDepth=0 then UpdateSummary;
  Present;
  finally
    EndUIUpdate;
    {$IFDEF MHL_RELEASE_PERFORMANCE}Inc(ProgramUpdateProfile.ReleaseMS,GetTickCount64-ProfileStarted);{$ENDIF}
  end;
end;

function TfrmProgramUpdate.ReleaseTitle: string;
var Index: Integer; Title: string;
begin
  if FRelease.ComponentID = 'batch' then Exit('компонентов HomeLibre');
  if FRelease.ComponentID = '' then Result := ReleaseNotesHeading('HomeLibre ' + ReleaseDisplayVersion(FRelease.Tag), FRelease.PublishedAt)
  else
  begin
    Title:=FRelease.ComponentID; Index:=IndexText(FRelease.ComponentID,ComponentIDs);
    if Index>=0 then Title:=ComponentTitle(Index);
    Result:=ReleaseNotesHeading(Title+' '+ComponentDisplayVersion(FRelease.ComponentID,FRelease.ComponentVersion),FRelease.PublishedAt);
  end;
end;

procedure TfrmProgramUpdate.NotificationChanged(Sender: TObject);
var Previous: string;
begin
  if FChangingNotification or (FSelectedRow<1) then Exit;
  Previous:=Settings.OptionalComponentUpdates;
  Settings.OptionalComponentUpdates:=SetComponentNotification(UPDATE_COMPONENTS[FSelectedRow-1].ID,
    Previous,FNotifyOptional.Checked);
  try Settings.SaveSettings;
  except Settings.OptionalComponentUpdates:=Previous; LayoutWindow; raise; end;
end;

function TfrmProgramUpdate.MayNotifyComponent(Index: Integer): Boolean;
begin
  Result:=ComponentAllowed(Index) and (not IsOptionalComponent(UPDATE_COMPONENTS[Index].ID) or
    ((InstalledVersion(UPDATE_COMPONENTS[Index].ID)<>'') and
     ComponentNotificationEnabled(UPDATE_COMPONENTS[Index].ID,Settings.OptionalComponentUpdates)));
end;

procedure TfrmProgramUpdate.RefreshInstalledComponents;
begin
  ReadInstalledComponents(Settings.AppPath,FReaderOnly,FInstalledVersions,FRepairComponents);
end;

function TfrmProgramUpdate.InstalledVersion(const ID: string): string;
begin
  Result:='';
  for var I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
    if UPDATE_COMPONENTS[I].ID=ID then Exit(FInstalledVersions[I]);
end;

function TfrmProgramUpdate.ComponentAllowed(Index: Integer): Boolean;
begin
  Result:=(Index>=Low(UPDATE_COMPONENTS)) and (Index<=High(UPDATE_COMPONENTS));
  if Result and FReaderOnly then Result:=ReaderComponentAllowed(UPDATE_COMPONENTS[Index].ID);
end;

function TfrmProgramUpdate.RowVisible(Value: Integer): Boolean;
begin
  if Value=0 then Exit(not FReaderOnly);
  if not ComponentAllowed(Value-1) then Exit(False);
  // External readers are user-selectable applications, not hidden decoders.
  if not FReaderOnly and ((UPDATE_COMPONENTS[Value-1].ID='AlReader') or
    (UPDATE_COMPONENTS[Value-1].ID='SumatraPDF')) then Exit(True);
  if FReaderOnly and (UPDATE_COMPONENTS[Value-1].ID='HomeLibReader') then Exit(True);
  Result:=True;
  // Format modules appear after installation or an explicit first-use
  // request, regardless of whether the optional reader itself is installed.
  if FReaderOnly or IsOptionalComponent(UPDATE_COMPONENTS[Value-1].ID) then
    Result:=(InstalledVersion(UPDATE_COMPONENTS[Value-1].ID)<>'') or
      (IndexText(UPDATE_COMPONENTS[Value-1].ID,FRequestedComponents)>=0) or
      (FReady and (Value<=Length(FReadyVersions)) and (FReadyVersions[Value-1]<>''));
end;

function TfrmProgramUpdate.ViewIndex(Value: Integer): Integer;
begin
  Result:=-1;
  for var I:=0 to High(FRowIDs) do if FRowIDs[I]=Value then Exit(I);
end;

procedure TfrmProgramUpdate.UseReaderComponents;
begin
  if Assigned(FComponentThread) or Assigned(FThread) then
    raise Exception.Create('Нельзя менять список компонентов во время загрузки.');
  FReaderOnly:=True; Caption:='Компоненты HomeLibre Reader';
  RefreshInstalledComponents; UpdateComponentList; ComponentSelected(nil);
end;

procedure TfrmProgramUpdate.UpdateComponentList;
var I, Comparison: Integer; Rows: TArray<Integer>; Changed: Boolean;
  Version, Available, State: string; Item: TListItem; Updating: Boolean;
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted: UInt64;{$ENDIF}
  procedure BeginRows;
  begin
    if not Updating then begin FComponentsView.Items.BeginUpdate; Updating:=True; end;
  end;
  procedure Cell(Index: Integer; const Text: string);
  begin
    if Item.SubItems[Index]<>Text then begin BeginRows; Item.SubItems[Index]:=Text; end;
  end;
  procedure Row(Index: Integer; const Caption, Installed, Latest, Status: string);
  begin
    var VisibleIndex:=ViewIndex(Index); if VisibleIndex<0 then Exit;
    Item:=FComponentsView.Items[VisibleIndex];
    if Item.Caption<>Caption then begin BeginRows; Item.Caption:=Caption; end;
    while Item.SubItems.Count<3 do begin BeginRows; Item.SubItems.Add(''); end;
    Cell(0,Installed); Cell(1,Latest); Cell(2,Status);
  end;
begin
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted:=GetTickCount64;{$ENDIF}
  FRefreshingComponents:=True; Updating:=False;
  try
    // Keep row objects alive while their native selection notification is
    // being handled. Refreshing versions must not recreate the selected item.
    Rows:=nil;
    if RowVisible(0) then Rows:=Rows+[0];
    // Logical IDs stay unchanged; only catalogue presentation order changes.
    if not FReaderOnly then
      for I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
        if (UPDATE_COMPONENTS[I].ID='AlReader') or (UPDATE_COMPONENTS[I].ID='SumatraPDF') then
          if RowVisible(I+1) then Rows:=Rows+[I+1];
    for I:=1 to Length(UPDATE_COMPONENTS) do
      if RowVisible(I) and (FReaderOnly or
        ((UPDATE_COMPONENTS[I-1].ID<>'AlReader') and (UPDATE_COMPONENTS[I-1].ID<>'SumatraPDF'))) then Rows:=Rows+[I];
    Changed:=Length(Rows)<>Length(FRowIDs);
    if not Changed then for I:=0 to High(Rows) do if Rows[I]<>FRowIDs[I] then Changed:=True;
    if Changed then
    begin
      BeginRows; FComponentsView.Items.Clear; FHistorySelector.Items.Clear; FRowIDs:=Rows;
      for var Logical in FRowIDs do
      begin
        FComponentsView.Items.Add;
        if Logical=0 then FHistorySelector.Items.Add('HomeLibre')
        else FHistorySelector.Items.Add(ComponentTitle(Logical-1));
      end;
    end;
    Available:=FApplicationRelease.Tag; State:='Не проверено';
    if Available<>'' then
      if not HasApplicationDownload then State:='Нет проверенного архива'
      else if FRepairComponents<>'' then State:='Восстановление компонентов' else State:='Есть обновление'
    else if FApplicationVerified then
    begin Available:=PROGRAM_RELEASE_VERSION; State:='Актуально'; end
    else if FApplicationFailed then State:='Не удалось проверить';
    if FAppPending then State:='Проверяется…';
    if Available='' then Available:='—';
    Row(0,'HomeLibre',ReleaseDisplayVersion(PROGRAM_RELEASE_VERSION),ReleaseDisplayVersion(Available),State);
    for I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
    begin
      Version := InstalledVersion(UPDATE_COMPONENTS[I].ID);
      State:='Не проверено'; Available:='—';
      if (FComponents[I].ComponentError<>'') or (FComponentError<>'') then State:='Не удалось проверить'
      else if (FComponents[I].ComponentID='DocSharp') and FComponents[I].CheckOnly then State:='Нет проверенного комплекта'
      else if (FComponents[I].ComponentWarning<>'') and (FComponents[I].DownloadURL='') then State:='Версия не подтверждена'
      else if FComponents[I].DownloadURL<>'' then
      begin
        Available:=FComponents[I].ComponentVersion;
        if FComponents[I].ComponentWarning<>'' then State:='Запасная копия'
        else if ComponentNewer(FComponents[I],Version) then
          if FComponents[I].CheckOnly then State:='Нет Windows-архива'
          else if (Version='') and IsOptionalComponent(UPDATE_COMPONENTS[I].ID) then State:='Можно установить'
          else State:='Есть обновление'
        else State:='Актуально';
      end;
      if FComponents[I].AuthorVersion<>'' then
      begin
        Available:=FComponents[I].AuthorVersion;
        if (State='Актуально') and CompareComponentVersions(Available,Version,Comparison) and
          (Comparison>0) then State:='Нет Windows-архива';
      end;
      if FComponentWaiting[I] then
        State:='Проверяется…';
      if FReady and (I<Length(FReadyVersions)) and (FReadyVersions[I]<>'') then
      begin Available:=FReadyVersions[I]; State:='Готово к установке'; end;
      Row(I+1,ComponentTitle(I),IfThen(Version = '', 'не установлен',
        ComponentDisplayVersion(UPDATE_COMPONENTS[I].ID,Version)),
        ComponentDisplayVersion(UPDATE_COMPONENTS[I].ID,Available),State);
    end;
    SelectRow(FSelectedRow);
  finally
    if Updating then FComponentsView.Items.EndUpdate;
    FRefreshingComponents:=False;
    {$IFDEF MHL_RELEASE_PERFORMANCE}Inc(ProgramUpdateProfile.RowsMS,GetTickCount64-ProfileStarted);{$ENDIF}
  end;
end;

procedure TfrmProgramUpdate.SelectRow(Value: Integer);
var Refreshing: Boolean; Position: Integer;
begin
  if Length(FRowIDs)=0 then begin FSelectedRow:=0; Exit; end;
  Position:=ViewIndex(Value); if Position<0 then Position:=0;
  FSelectedRow:=FRowIDs[Position];
  if FHistorySelector.ItemIndex<>Position then FHistorySelector.ItemIndex:=Position;
  Refreshing:=FRefreshingComponents; FRefreshingComponents:=True;
  try
    if not FComponentsView.Items[Position].Selected then FComponentsView.Items[Position].Selected:=True;
    if not FComponentsView.Items[Position].Focused then FComponentsView.Items[Position].Focused:=True;
  finally FRefreshingComponents:=Refreshing; end;
end;

procedure TfrmProgramUpdate.ComponentRowSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if not Selected or FRefreshingComponents then Exit;
  // Keep the native list enabled so VCL does not replace its theme colours.
  // Restore the existing selection while downloading/ready, without changing
  // the release, notes or install action. Copying the list remains available.
  if Assigned(FThread) or FReady then
  begin
    SelectRow(FSelectedRow);
    Exit;
  end;
  if (Item.Index<0) or (Item.Index>High(FRowIDs)) then Exit;
  if FSelectedRow=FRowIDs[Item.Index] then Exit;
  if FRetryQueue then ClearQueueJobs;
  FRequestedComponent:=''; FRequestedComponents:=nil; FRequestReason:='';
  FComponentRestartArgument:=nil; FComponentRestartAborted:=nil;
  FSelectedRow:=FRowIDs[Item.Index]; ComponentSelected(nil);
end;

procedure TfrmProgramUpdate.ComponentKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key=Ord('C')) and (ssCtrl in Shift) then
  begin CopyComponents(nil); Key:=0; end;
end;

procedure TfrmProgramUpdate.ComponentMenuPopup(Sender: TObject);
begin
  for var Entry in FComponentsView.PopupMenu.Items do
    if Entry.Tag=2 then
      Entry.Enabled:=(FSelectedRow>0) and
        ((FComponents[FSelectedRow-1].ComponentError<>'') or (FComponentError<>''));
  for var Entry in FComponentsView.PopupMenu.Items do if Entry.Tag=3 then
    Entry.Enabled:=FManageComponents.Enabled and (FSelectedRow>0) and
      IsOptionalComponent(UPDATE_COMPONENTS[FSelectedRow-1].ID) and
      FileExists(CheckedUpdateChildPath(Settings.AppPath,InstalledComponentFileName(Settings.AppPath,UPDATE_COMPONENTS[FSelectedRow-1].ID)));
end;

procedure TfrmProgramUpdate.ManageComponentsClick(Sender: TObject);
var Dialog: TfrmComponentMaintenance; Initial: TArray<string>;
begin
  if not FManageComponents.Enabled then Exit;
  Initial:=nil;
  if (Sender is TMenuItem) and (FSelectedRow>0) then
    Initial:=TArray<string>.Create(UPDATE_COMPONENTS[FSelectedRow-1].ID);
  Dialog:=TfrmComponentMaintenance.CreateManager(Self,Settings.AppPath,FReaderOnly,False,Initial,FComponents,
    function(const Info: TProgramRelease; const Job: string): TProgramDownloadThread
    begin Result:=CreateDownloadWorker(0,Info,Job); end);
  try Dialog.ShowModal;
  finally Dialog.Free; end;
  RefreshInstalledComponents; UpdateComponentList; ComponentSelected(nil);
end;

procedure TfrmProgramUpdate.CopyComponents(Sender: TObject);
var Text: string; I, First, Last: Integer;
begin
  Text:=''; First:=ViewIndex(FSelectedRow); Last:=First;
  if (Sender is TMenuItem) and (TMenuItem(Sender).Tag=2) then
  begin
    if FSelectedRow<=0 then Exit;
    Text:=ComponentTitle(FSelectedRow-1)+sLineBreak;
    if FComponents[FSelectedRow-1].ComponentError<>'' then
      Text:=Text+FComponents[FSelectedRow-1].ComponentError+sLineBreak+
        Copy(FComponents[FSelectedRow-1].ComponentErrorDetails,1,4096)
    else if FComponentError<>'' then
      Text:=Text+FComponentError+sLineBreak+Copy(FComponentErrorDetails,1,4096)
    else Exit;
    Last:=First-1;
  end
  else if (Sender is TMenuItem) and (TMenuItem(Sender).Tag=1) then
  begin
    First:=0; Last:=FComponentsView.Items.Count-1;
    for I:=0 to FComponentsView.Columns.Count-1 do
    begin if I>0 then Text:=Text+#9; Text:=Text+FComponentsView.Columns[I].Caption; end;
    Text:=Text+sLineBreak;
  end;
  for I:=First to Last do
  begin
    if I>First then Text:=Text+sLineBreak;
    Text:=Text+FComponentsView.Items[I].Caption+#9+
      FComponentsView.Items[I].SubItems[0]+#9+FComponentsView.Items[I].SubItems[1]+#9+
      FComponentsView.Items[I].SubItems[2];
  end;
  CopyUpdateText(Text);
end;

procedure TfrmProgramUpdate.CopyUpdateText(const Text: string);
begin
  // Clipboard managers sometimes hold the Windows clipboard briefly. A copy
  // command must not leave the form through an unhandled access-denied error.
  for var Attempt:=0 to 9 do
    try Clipboard.AsText:=Text; Exit;
    except
      on E: EClipboardException do
        if Attempt=9 then
        begin FStatus.Caption:='Буфер обмена занят. Повторите копирование.'; LayoutWindow; end
        else Sleep(10);
    end;
end;

procedure TfrmProgramUpdate.ComponentSelected(Sender: TObject);
var I: Integer; Version: string;
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted, ChangesStarted: UInt64;{$ENDIF}
begin
  if Assigned(FThread) or FReady then Exit;
  if Length(FRequestedComponents)>1 then begin ShowRequestedComponents; Exit; end;
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted:=GetTickCount64;{$ENDIF}
  Inc(FSelectionDepth); BeginUIUpdate;
  try
  I := FSelectedRow - 1;
  if I < 0 then
  begin
    FPage.Caption := 'Открыть GitHub';
    FVersion.Caption := 'Текущая версия: ' + ReleaseDisplayVersion(PROGRAM_RELEASE_VERSION);
    if FApplicationRelease.Tag <> '' then SetRelease(FApplicationRelease)
    else
    begin
      FRelease := Default(TProgramRelease); FNeedsCheck := True;
      FStatus.Caption := FApplicationStatus; DisplayNotes(FApplicationHistory);
    end;
    UpdateSummary;
    Exit;
  end;
  Version := InstalledVersion(UPDATE_COMPONENTS[I].ID);
  FPage.Caption:=UpdateReleasePageCaption(UPDATE_COMPONENTS[I].ID,FComponents[I].URL);
  FVersion.Caption := ComponentTitle(I) + ': ' + ComponentDisplayVersion(UPDATE_COMPONENTS[I].ID,Version);
  if Version = '' then FVersion.Caption := ComponentTitle(I) + ': не установлен';
  var SuitablePackage:=(FRequestedComponent<>'BookProcessing') or
    (UPDATE_COMPONENTS[I].ID<>'BookProcessing') or BookProcessingExtendedExportVersion(FComponents[I].ComponentVersion);
  if SuitablePackage and ComponentNewer(FComponents[I], Version) then
  begin
    {$IFDEF MHL_RELEASE_PERFORMANCE}ChangesStarted:=GetTickCount64;{$ENDIF}
    FComponents[I].Changelog := ComponentChanges(FComponents[I], Version);
    {$IFDEF MHL_RELEASE_PERFORMANCE}Inc(ProgramUpdateProfile.ChangesMS,GetTickCount64-ChangesStarted);{$ENDIF}
    SetRelease(FComponents[I]);
    if (Version='') and IsOptionalComponent(UPDATE_COMPONENTS[I].ID) and not FComponents[I].CheckOnly then
    begin
      FPrimary.Caption:='Скачать компонент';
      FStatus.Caption:=Format('Для установки «%s» нужно скачать %s.',
        [ComponentTitle(I),ComponentDownloadSize(FComponents[I].Size)]);
      if FRequestedComponent=UPDATE_COMPONENTS[I].ID then
        FStatus.Caption:=FRequestReason+sLineBreak+sLineBreak+FStatus.Caption+sLineBreak+
          IfThen(FOperationComponent<>'','После установки продолжится выбранная операция.',
            IfThen(FReaderOnly,'После установки читалка перезапустится и откроет эту книгу.',
              'После установки программа перезапустится.'));
    end;
  end
  else
  begin
    FRelease := Default(TProgramRelease); FNeedsCheck := True;
    FProgress.Position := 0; FBytes.Caption := ''; FPrimary.Enabled := not FComponentWaiting[I];
    DisplayNotes(FComponents[I].History);
    if (UPDATE_COMPONENTS[I].CheckKind=ccPublished) or
      FComponents[I].URL.StartsWith(
      'https://github.com/Dicur3x/MyHomeLib/releases/tag/') then
      FStatus.Caption:='Источник: проверенный пакет HomeLibre на GitHub.'+sLineBreak
    else FStatus.Caption := 'Источник: официальный сайт автора компонента.' + sLineBreak;
    if FComponents[I].ComponentError <> '' then FStatus.Caption := FStatus.Caption + FComponents[I].ComponentError
    else if FComponentError <> '' then FStatus.Caption := FStatus.Caption + FComponentError
    else if FComponents[I].ComponentWarning<>'' then FStatus.Caption:=FStatus.Caption+FComponents[I].ComponentWarning
    else if FRequestedComponent=UPDATE_COMPONENTS[I].ID then
      FStatus.Caption:=FStatus.Caption+'Подходящий пакет для этой операции пока недоступен. Можно повторить проверку позже.'
    else if FComponents[I].DownloadURL <> '' then
      FStatus.Caption := FStatus.Caption + 'Обновлений нет. Установлена актуальная версия.'
    else FStatus.Caption := FStatus.Caption + 'Нажмите «Проверить всё», чтобы узнать о новой версии.';
    if FRequestedComponent=UPDATE_COMPONENTS[I].ID then
      FStatus.Caption:=FRequestReason+sLineBreak+sLineBreak+FStatus.Caption;
    if (FRequestedComponent <> '') or (FComponents[I].ComponentError <> '') then
      FPrimary.Caption := 'Повторить проверку';
    if FComponents[I].CheckOnly and (FComponents[I].ComponentID<>'DocSharp') then
      FStatus.Caption:=FStatus.Caption+sLineBreak+'Проверяется официальный Windows-выпуск автора.';
  end;
  if (FComponents[I].ComponentWarning<>'') and not string(FStatus.Caption).Contains(FComponents[I].ComponentWarning) then
    FStatus.Caption:=FStatus.Caption+sLineBreak+FComponents[I].ComponentWarning;
  if FComponentWaiting[I] then
  begin FPrimary.Enabled:=False; FStatus.Caption:='Проверяем модуль «'+UPDATE_COMPONENTS[I].Title+'»…'; end;
  UpdateSummary;
  finally
    try EndUIUpdate; finally Dec(FSelectionDepth); end;
    {$IFDEF MHL_RELEASE_PERFORMANCE}
    Inc(ProgramUpdateProfile.Selections); Inc(ProgramUpdateProfile.SelectionMS,GetTickCount64-ProfileStarted);
    {$ENDIF}
  end;
end;

function TfrmProgramUpdate.HasApplicationDownload: Boolean;
begin
  Result:=(FApplicationRelease.Tag<>'') and (FApplicationRelease.DownloadURL<>'') and
    IsUpdateSHA256(FApplicationRelease.SHA256) and
    (FApplicationRelease.Size>0) and (FApplicationRelease.Size<=UPDATE_MAX_ARCHIVE);
end;

function TfrmProgramUpdate.SelectedSeparateComponent: Boolean;
begin
  Result:=(FSelectedRow>0) and (FRelease.ComponentID=UPDATE_COMPONENTS[FSelectedRow-1].ID) and
    (FRelease.DownloadURL<>'') and not FRelease.CheckOnly and
    (IsOptionalComponent(FRelease.ComponentID) or (not FReaderOnly and HasApplicationDownload));
end;

function TfrmProgramUpdate.AvailableUpdates: TArray<TProgramRelease>;
var I, Count: Integer;
begin
  Result := nil;
  // An unavailable application archive must not cancel independent packages.
  if not FReaderOnly and HasApplicationDownload then
  begin SetLength(Result, 1); Result[0] := FApplicationRelease; end;
  for I in CheckedComponentIndices do
    if ComponentAllowed(I) and RowVisible(I+1) and not FComponents[I].CheckOnly and
      (not IsOptionalComponent(ComponentIDs[I]) or
       ((InstalledVersion(ComponentIDs[I])<>'') and (not FCycleAutomatic or MayNotifyComponent(I)))) and
      ComponentNewer(FComponents[I], InstalledVersion(ComponentIDs[I])) then
    begin
      Count := Length(Result); SetLength(Result, Count + 1); Result[Count] := FComponents[I];
    end;
end;

function TfrmProgramUpdate.ApplicationAndModules: TArray<TProgramRelease>;
begin
  Result:=nil;
  if FReaderOnly or not HasApplicationDownload then Exit;
  for var ReleaseInfo in AvailableUpdates do
    // Keep the SQLite version tested with the application. A supported newer
    // version remains available as an independent update.
    if ReleaseInfo.ComponentID<>'SQLite' then Result:=Result+[ReleaseInfo];
end;

function TfrmProgramUpdate.AvailableSummary: string;
var Releases: TArray<TProgramRelease>; I: Integer; Name: string;
begin
  Releases := AvailableUpdates; Result := '';
  for I := 0 to High(Releases) do
  begin
    Name := Releases[I].ComponentID; if Name = '' then Name := 'HomeLibre';
    if I > 0 then
      if I = High(Releases) then Result := Result + ' и ' else Result := Result + ', ';
    Result := Result + Name;
  end;
  if Result <> '' then Result := 'Есть обновления для ' + Result;
  if HasApplicationDownload and (FRepairComponents<>'') then
    Result:='Будут восстановлены отсутствующие файлы: '+FRepairComponents+'.';
end;

function TfrmProgramUpdate.ComponentCheckSummary: string;
var Failed, Unverified: string;
begin
  Failed:=''; Unverified:=''; Result:='';
  for var I in CheckedComponentIndices do
  begin
    if FComponents[I].ComponentError<>'' then
    begin
      if Failed<>'' then Failed:=Failed+', ';
      Failed:=Failed+ComponentIDs[I];
    end
    else if FComponents[I].ComponentWarning<>'' then
    begin
      if Unverified<>'' then Unverified:=Unverified+', ';
      Unverified:=Unverified+ComponentIDs[I];
    end;
  end;
  if FComponentError<>'' then Result:=FComponentError
  else if Failed<>'' then Result:='Не удалось проверить: '+Failed+'.';
  if Unverified<>'' then
  begin
    if Result<>'' then Result:=Result+' ';
    Result:=Result+'Версия не подтверждена: '+Unverified+'.';
  end;
  if Result<>'' then Result:=Result+' Выберите строку для подробностей или повторите проверку.';
end;

procedure TfrmProgramUpdate.UpdateSummary;
var Summary: string;
begin
  // Selecting a cached row changes no installed/available versions or states.
  // Check/download callbacks still refresh the inventory outside this scope.
  if FSelectionDepth=0 then UpdateComponentList;
  if FReady or Assigned(FThread) or ((FSelectedRow > 0) and FRelease.CheckOnly) then Exit;
  // A healthy installed component keeps its failed-source Retry action.
  // Missing local files can instead be restored from a verified app package;
  // the source failure remains visible in the summary and component table.
  if (FSelectedRow>0) and ((FComponents[FSelectedRow-1].ComponentError<>'') or
    (FComponents[FSelectedRow-1].ComponentWarning<>'') or (FComponentError<>'')) and
    not (HasApplicationDownload and
      (InstalledVersion(UPDATE_COMPONENTS[FSelectedRow-1].ID)='')) then Exit;
  if SelectedSeparateComponent or
    ((FSelectedRow>0) and IsOptionalComponent(UPDATE_COMPONENTS[FSelectedRow-1].ID)) then Exit;
  Summary := AvailableSummary;
  if Summary <> '' then
  begin
    FStatus.Caption := Summary;
    if ComponentCheckSummary<>'' then FStatus.Caption:=FStatus.Caption+sLineBreak+ComponentCheckSummary;
    if FApplicationFailed then FStatus.Caption:=FStatus.Caption+sLineBreak+'HomeLibre не удалось проверить. Повторите проверку.';
    FNeedsCheck := False;
    if not FReaderOnly and HasApplicationDownload then FPrimary.Caption := 'Скачать HomeLibre'
    else if Length(AvailableUpdates) > 1 then FPrimary.Caption := 'Скачать все обновления'
    else FPrimary.Caption := 'Скачать обновление';
    if HasApplicationDownload and (FRepairComponents<>'') then FPrimary.Caption:='Скачать и восстановить';
    FPrimary.Enabled := not FCheckingCycle;
  end;
end;

procedure TfrmProgramUpdate.PrepareApplicationCheck(Automatic: Boolean; const ContinueCheck: TProc<Boolean>);
begin
  if FCheckingCycle or Assigned(FThread) or Assigned(FComponentThread) or FReady or FInventoryCheckComponents then Exit;
  if Automatic and Assigned(FContinueApplicationCheck) then Exit;
  FContinueApplicationCheck:=ContinueCheck;
  FInventoryAutomatic:=Automatic;
  StartInventory((FRequestedComponent='') and (FOperationComponent=''));
end;

procedure TfrmProgramUpdate.RestoreReadyInBackground;
begin
  FShowReadyAfterInventory:=True;
  StartInventory(True);
end;

function TfrmProgramUpdate.StartCheckCycle(Automatic: Boolean): Boolean;
var I: Integer;
begin
  Result := False;
  if FCheckingCycle or Assigned(FThread) or Assigned(FComponentThread) then
  begin
    if not Automatic then ShowFullWindow;
    Exit;
  end;
  if not FInventoryReady then
  begin
    if not FReady and (FRequestedComponent='') and (FOperationComponent='') then RestoreReady
    else if not FReady then RefreshInstalledComponents;
  end;
  if FReady then begin if not Automatic then Present; Exit; end;
  FRequestedComponent:=''; FRequestedComponents:=nil; FRequestReason:='';
  FComponentRestartArgument:=nil; FComponentRestartAborted:=nil;
  FCycleAutomatic := Automatic; FCycleWasShown:=UpdateWindowVisible;
  FCheckingCycle := True; FAppPending := True; FComponentsPending := True;
  FApplicationRelease := Default(TProgramRelease);
  FApplicationVerified:=False; FApplicationFailed:=False;
  for I in CheckedComponentIndices do FComponents[I].DownloadURL := '';
  if not Automatic and (not FInventoryReady or UpdateWindowVisible) then BeginCheck;
  UpdateComponentList; FComponentCheck.Enabled:=False;
  Result := True;
end;

procedure TfrmProgramUpdate.ApplicationChecked(const ReleaseInfo: TProgramRelease;
  Successful: Boolean; const Error: string);
var Comparison: Integer;
begin
  if not FCheckingCycle then Exit;
  FAppPending := False;
  FApplicationVerified:=Successful; FApplicationFailed:=not Successful;
  if Successful then
  begin
    RememberHistory(ReleaseInfo);
    FApplicationStatus := 'HomeLibre актуальна.';
    if CompareReleaseTags(ReleaseInfo.Tag, PROGRAM_RELEASE_VERSION, Comparison) and
      ((Comparison>0) or ((Comparison=0) and (FRepairComponents<>'') and
      (ReleaseInfo.DownloadURL<>'') and IsUpdateSHA256(ReleaseInfo.SHA256) and (ReleaseInfo.Size>0))) then
      FApplicationRelease := ReleaseInfo;
  end
  else FApplicationStatus := Error;
  UpdateComponentList;
  FinishCheckCycle;
end;

procedure TfrmProgramUpdate.FinishCheckCycle;
var J: Integer; HasComponentUpdate, ShowResult: Boolean;
begin
  if not FCheckingCycle or FAppPending or FComponentsPending then Exit;
  FCheckingCycle := False;
  FComponentCheck.Enabled:=True;
  if FRequestedCheckPending then
  begin FRequestedCheckPending:=False; CheckComponents(False); Exit; end;
  if Assigned(FThread) or FReady then begin UpdateComponentList; Exit; end;
  UpdateComponentList;
  ShowResult:=UpdateWindowVisible or (FCycleAutomatic and not FCycleWasShown);
  HasComponentUpdate := False;
  for J in CheckedComponentIndices do
    if (not FCycleAutomatic or MayNotifyComponent(J)) and
      (not IsOptionalComponent(ComponentIDs[J]) or (InstalledVersion(ComponentIDs[J])<>'')) and
      ComponentNewer(FComponents[J], InstalledVersion(ComponentIDs[J])) then HasComponentUpdate := True;
  if (FApplicationRelease.Tag <> '') or (Length(AvailableUpdates) > 0) or HasComponentUpdate then
  begin
    SelectRow(0);
    if FApplicationRelease.Tag = '' then
      for J := 0 to High(CheckedComponentIndices) do
        if (not FCycleAutomatic or MayNotifyComponent(CheckedComponentIndices[J])) and
          (not IsOptionalComponent(ComponentIDs[CheckedComponentIndices[J]]) or
            (InstalledVersion(ComponentIDs[CheckedComponentIndices[J]])<>'')) and
          ComponentNewer(FComponents[CheckedComponentIndices[J]],
          InstalledVersion(ComponentIDs[CheckedComponentIndices[J]])) then
        begin SelectRow(CheckedComponentIndices[J] + 1); Break; end;
    ComponentSelected(nil); UpdateSummary;
    if ShowResult then Present;
  end
  else
  begin
    if not FCycleAutomatic then SelectRow(0);
    ComponentSelected(nil);
    if FSelectedRow=0 then
    begin
      FStatus.Caption := FApplicationStatus;
      if ComponentCheckSummary<>'' then FStatus.Caption:=FStatus.Caption+sLineBreak+ComponentCheckSummary;
    end;
    LayoutWindow;
    if not FCycleAutomatic and ShowResult then Present;
  end;
end;

procedure TfrmProgramUpdate.ComponentCheckClick(Sender: TObject);
begin
  if Assigned(FThread) or FReady or FCheckingCycle then Exit;
  if FRetryQueue then ClearQueueJobs;
  if Sender<>nil then
  begin
    FRequestedComponent:=''; FRequestedComponents:=nil; FRequestReason:='';
    FComponentRestartArgument:=nil; FComponentRestartAborted:=nil;
  end;
  if FRequestedComponent<>'' then begin FComponentExplicit:=True; CheckComponents(False); Exit; end;
  if Assigned(FCheck) then FCheck(Self)
  else begin FComponentExplicit:=True; CheckComponents(False); end;
end;

procedure TfrmProgramUpdate.EnsureMessageWindow;
begin
  // VCL style/DPI changes can recreate this form's visible HWND while a
  // worker runs. Its notifier stays owned and stable until both workers join.
  if FMessageWindow = 0 then FMessageWindow := AllocateHWnd(MessageWindowProc);
end;

procedure TfrmProgramUpdate.MessageWindowProc(var Message: TMessage);
begin
  case Message.Msg of
    WM_PROGRAM_UPDATE_INVENTORY: InventoryCompleted(Message);
    WM_COMPONENT_UPDATE_CHECKED: ComponentsChecked(Message);
    WM_COMPONENT_UPDATE_PROGRESS: ComponentProgress(Message);
    WM_PROGRAM_UPDATE_DOWNLOADED: DownloadCompleted(Message);
    WM_PROGRAM_UPDATE_PROGRESS: DownloadProgress(Message);
  else Message.Result := DefWindowProc(FMessageWindow, Message.Msg, Message.WParam, Message.LParam);
  end;
end;

function TfrmProgramUpdate.CreateComponentWorker(Window: HWND): TComponentUpdateThread;
begin
  Result := TComponentUpdateThread.Create(Window, CreateHTTPClientGlobal, PROGRAM_RELEASES_API, FCache);
  Result.PreferReadyDjvu:=(IndexText('DjVuLibre',FRequestedComponents)>=0) and
    (InstalledVersion('DjVuLibre')='') and (FindFullSevenZip(Settings.AppPath)='');
end;

function TfrmProgramUpdate.CreateDownloadWorker(Window: HWND; const ReleaseInfo: TProgramRelease;
  const Job: string): TProgramDownloadThread;
begin
  Result := TProgramDownloadThread.Create(Window, CreateHTTPClientGlobal, ReleaseInfo, Job);
end;

procedure TfrmProgramUpdate.CreateCompactPrompt;
begin
  if Assigned(FCompactForm) then Exit;
  Hide;
  FCompactForm:=TOperationComponentPrompt.CreatePrompt(Self,FReaderOnly);
  FCompactForm.Name:='OptionalComponentPrompt';
  FCompactForm.Caption:='Установка компонента'; FCompactForm.Position:=poMainFormCenter;
  FCompactForm.Font.Name:='Segoe UI'; FCompactForm.Font.Size:=9;
  FCompactForm.ClientWidth:=560; FCompactForm.ClientHeight:=306;
  FCompactForm.BorderStyle:=bsSizeable;
  FCompactForm.Constraints.MinWidth:=480+FCompactForm.Width-FCompactForm.ClientWidth;
  FCompactForm.Constraints.MinHeight:=280+FCompactForm.Height-FCompactForm.ClientHeight;
  FCompactForm.OnClose:=CompactClose;
  FCompactHeader:=TLabel.Create(FCompactForm); FCompactHeader.Parent:=FCompactForm;
  FCompactHeader.Name:='ComponentPromptTitle'; FCompactHeader.AutoSize:=False;
  FCompactHeader.WordWrap:=True; FCompactHeader.ShowAccelChar:=False;
  FCompactHeader.SetBounds(16,12,528,38); FCompactHeader.Anchors:=[akLeft,akTop,akRight];
  FCompactStatus:=TMemo.Create(FCompactForm); FCompactStatus.Parent:=FCompactForm;
  FCompactStatus.Name:='ComponentPromptReason'; FCompactStatus.ReadOnly:=True;
  FCompactStatus.BorderStyle:=bsNone; FCompactStatus.ScrollBars:=ssVertical;
  FCompactStatus.SetBounds(16,56,528,146); FCompactStatus.Anchors:=[akLeft,akTop,akRight,akBottom];
  FCompactProgress:=TProgressBar.Create(FCompactForm); FCompactProgress.Parent:=FCompactForm;
  FCompactProgress.Name:='ComponentPromptProgress';
  FCompactProgress.SetBounds(16,212,528,18); FCompactProgress.Anchors:=[akLeft,akRight,akBottom];
  FCompactBytes:=TLabel.Create(FCompactForm); FCompactBytes.Parent:=FCompactForm;
  FCompactBytes.Name:='ComponentPromptBytes';
  FCompactBytes.AutoSize:=False; FCompactBytes.ShowAccelChar:=False;
  FCompactBytes.SetBounds(16,234,528,18); FCompactBytes.Anchors:=[akLeft,akRight,akBottom];
  FCompactPrimary:=TButton.Create(FCompactForm); FCompactPrimary.Parent:=FCompactForm;
  FCompactPrimary.Name:='ComponentPromptDownload'; FCompactPrimary.Default:=True;
  FCompactPrimary.SetBounds(16,266,386,28); FCompactPrimary.Anchors:=[akLeft,akRight,akBottom];
  FCompactPrimary.OnClick:=PrimaryClick;
  FCompactLater:=TButton.Create(FCompactForm); FCompactLater.Parent:=FCompactForm;
  FCompactLater.Name:='ComponentPromptCancel'; FCompactLater.Cancel:=True;
  FCompactLater.SetBounds(416,266,128,28); FCompactLater.Anchors:=[akRight,akBottom];
  FCompactLater.OnClick:=CompactLater;
  FCompactForm.ScaleForPPI(CurrentPPI); ApplyMHLControlTheme(FCompactForm);
end;

procedure TfrmProgramUpdate.SyncCompactPrompt;
var Text: string;
begin
  if not Assigned(FCompactForm) then Exit;
  FCompactHeader.Caption:=FVersion.Caption;
  Text:=FStatus.Caption;
  if (FRequestReason<>'') and (Pos(FRequestReason,Text)=0) then Text:=FRequestReason+sLineBreak+Text;
  if Trim(FCompactStatus.Text)<>Trim(Text) then FCompactStatus.Text:=Text;
  FCompactBytes.Caption:=FBytes.Caption;
  if FCompactBytes.Caption='' then
    if (FRelease.Size>0) and (FRelease.DownloadURL<>'') then
    begin
      FCompactBytes.Caption:='Нужно скачать: '+ComponentDownloadSize(FRelease.Size);
    end
    else FCompactBytes.Caption:='Размер загрузки пока неизвестен.';
  FCompactProgress.Visible:=Assigned(FThread) or FReady or (FBytes.Caption<>'');
  FCompactProgress.Position:=FProgress.Position;
  FCompactPrimary.Caption:=FPrimary.Caption; FCompactPrimary.Enabled:=FPrimary.Enabled;
  FCompactLater.Caption:='Отмена'; FCompactLater.Enabled:=FLater.Enabled;
  FCompactPrimary.Default:=not FReady;
  if FReady and (FCompactForm.ActiveControl=FCompactPrimary) and FCompactLater.CanFocus then
    FCompactForm.ActiveControl:=FCompactLater;
end;

procedure TfrmProgramUpdate.CompactLater(Sender: TObject);
begin
  if FOperationComponent<>'' then
  begin
    if Assigned(FThread) then FThread.Terminate;
    FCompactForm.ModalResult:=mrCancel; Exit;
  end;
  LaterClick(Sender);
  if Assigned(FThread) then SyncCompactPrompt else FCompactForm.Hide;
end;

procedure TfrmProgramUpdate.CompactClose(Sender: TObject; var Action: TCloseAction);
begin
  if FOperationComponent<>'' then
  begin
    if FCompactForm.ModalResult<>mrOk then CompactLater(Sender);
    Action:=caHide; Exit;
  end;
  LaterClick(Sender); Action:=caHide;
end;

function TfrmProgramUpdate.InstallComponentForOperation(const ID, Reason: string): Boolean;
begin
  // Only the catalogue decoder is installed in a running process. Executables
  // and already loaded libraries keep the normal restart transaction.
  if (ID<>'Zstandard') or (GetModuleHandle(PChar(Settings.AppPath+'libzstd.dll'))<>0) then
    raise Exception.Create('Для установки этого компонента требуется перезапуск программы.');
  if Assigned(FThread) or Assigned(FComponentThread) or FReady then
    raise Exception.Create('Дождитесь завершения предыдущей операции обновления.');
  Result:=False; FOperationComponent:=ID;
  try
    RequestComponent(ID,Reason,True);
    FCompactForm.Hide;
    Result:=FCompactForm.ShowModal=mrOk;
  finally
    if Assigned(FThread) then begin FThread.Terminate; FreeAndNil(FThread); end;
    // This operation never writes the ordinary updater's ready.json and cannot
    // replace or discard a separately prepared application update.
    FReady:=False; DiscardJob; ClearQueueJobs; FOperationComponent:='';
  end;
end;

procedure TfrmProgramUpdate.UseFullWindow;
begin
  FreeAndNil(FCompactForm);
  FCompactStatus:=nil; FCompactHeader:=nil; FCompactBytes:=nil;
  FCompactProgress:=nil; FCompactPrimary:=nil; FCompactLater:=nil;
  LayoutWindow;
end;

procedure TfrmProgramUpdate.ShowFullWindow;
begin
  UseFullWindow;
  Present;
  LogDiagnosticTrace('program-update-window',Format(
    'present requested; visible=%s; native-visible=%s; selection-depth=%d; update-depth=%d',
    [BoolToStr(Visible,True),BoolToStr(HandleAllocated and IsWindowVisible(Handle),True),
    FSelectionDepth,FUIUpdateCount]));
end;

function TfrmProgramUpdate.RequestedReleases: TArray<TProgramRelease>;
begin
  Result:=nil;
  for var ID in FRequestedComponents do
    for var I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
      if UPDATE_COMPONENTS[I].ID=ID then
      begin
        if FComponentWaiting[I] or (FComponents[I].ComponentError<>'') or
          (FComponents[I].DownloadURL='') or FComponents[I].CheckOnly or
          (FComponents[I].Size<=0) then Exit(nil);
        if (ID='BookProcessing') and not BookProcessingExtendedExportVersion(FComponents[I].ComponentVersion) then Exit(nil);
        Result:=Result+TArray<TProgramRelease>.Create(FComponents[I]);
        Break;
      end;
end;

procedure TfrmProgramUpdate.ShowRequestedComponents;
var Releases: TArray<TProgramRelease>; Total: Int64; Text: string;
begin
  FVersion.Caption:=Format('Компоненты для выбранной операции: %d',[Length(FRequestedComponents)]);
  Text:=''; Total:=0;
  for var ID in FRequestedComponents do
    for var I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
      if UPDATE_COMPONENTS[I].ID=ID then
      begin
        if Text<>'' then Text:=Text+sLineBreak;
        Text:=Text+'  •  '+UPDATE_COMPONENTS[I].Title+' — ';
        if FComponentWaiting[I] then Text:=Text+'проверяется…'
        else if FComponents[I].ComponentError<>'' then Text:=Text+FComponents[I].ComponentError
        else if FComponents[I].DownloadURL='' then Text:=Text+'пакет пока недоступен'
        else if (ID='BookProcessing') and not BookProcessingExtendedExportVersion(FComponents[I].ComponentVersion) then
          Text:=Text+'совместимый пакет пока недоступен'
        else Text:=Text+ComponentDownloadSize(FComponents[I].Size);
        Inc(Total,FComponents[I].Size); Break;
      end;
  Releases:=RequestedReleases; FNeedsCheck:=Length(Releases)<>Length(FRequestedComponents);
  FRelease:=Default(TProgramRelease); FBytes.Caption:='';
  FPrimary.Caption:='Повторить проверку'; FPrimary.Enabled:=not Assigned(FComponentThread);
  if not FNeedsCheck then
  begin
    FRelease:=Releases[0]; FBytes.Caption:='Нужно скачать: '+ComponentDownloadSize(Total);
    FPrimary.Caption:='Скачать компоненты'; FPrimary.Enabled:=True;
    Text:=Text+sLineBreak+sLineBreak+'Компоненты установятся вместе. Потребуется один перезапуск.';
  end;
  FStatus.Caption:=FRequestReason+sLineBreak+sLineBreak+Text;
  LayoutWindow;
end;

procedure TfrmProgramUpdate.RequestComponent(const ID, Reason: string; Compact: Boolean);
begin RequestComponents(TArray<string>.Create(ID),Reason,Compact); end;

procedure TfrmProgramUpdate.RequestComponents(const IDs: TArray<string>; const Reason: string; Compact: Boolean;
  const RestartArgument: TFunc<string>; const RestartAborted:TProc);
var Index: Integer; Purpose, ID: string; Requested: TArray<string>;
begin
  Requested:=nil; Index:=-1;
  for var Value in IDs do
  begin
    ID:=Value; if ID='BookConverter' then ID:='BookProcessing';
    for var I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
      if (UPDATE_COMPONENTS[I].ID=ID) and ComponentAllowed(I) and IsOptionalComponent(ID) and
        (IndexText(ID,Requested)<0) then
      begin Requested:=Requested+TArray<string>.Create(ID); if Index<0 then Index:=I; Break; end;
  end;
  if Length(Requested)=0 then Exit;
  if Compact then CreateCompactPrompt else UseFullWindow;
  if Assigned(FThread) or FReady then begin Present; Exit; end;
  FRequestedComponents:=Requested; FRequestedComponent:=Requested[0]; FRequestReason:=Trim(Reason);
  FComponentRestartArgument:=RestartArgument;
  FComponentRestartAborted:=RestartAborted;
  for ID in Requested do
  begin
    Purpose:=ComponentPurpose(ID);
    if (Purpose<>'') and not FRequestReason.Replace(#13,'').Contains(Purpose.Replace(#13,'')) then
    begin
      if FRequestReason<>'' then FRequestReason:=FRequestReason+sLineBreak+sLineBreak+Purpose
      else FRequestReason:=Purpose;
    end;
  end;
  UpdateComponentList;
  if FCheckingCycle or Assigned(FComponentThread) or Assigned(FInventoryWorker) then
  begin
    FRequestedCheckPending:=True; SelectRow(Index+1); ComponentSelected(nil); Present; Exit;
  end;
  FCycleAutomatic:=False; FApplicationRelease:=Default(TProgramRelease);
  FNeedsCheck:=True; FComponentExplicit:=True;
  SelectRow(Index+1); ComponentSelected(nil); CheckComponents(False);
  FStatus.Caption:=FRequestReason+sLineBreak+'Проверяем доступность и размер загрузки…'; LayoutWindow; Present;
end;

procedure TfrmProgramUpdate.CheckComponents(Automatic: Boolean; const RetryID: string);
begin
  if Assigned(FComponentThread) then Exit;
  if FCheckingCycle or FInventoryReady or FReady then
  begin
    RunComponentCheck(Automatic,RetryID);
    Exit;
  end;
  if Assigned(FInventoryWorker) and Assigned(FContinueApplicationCheck) then
  begin
    FRequestedCheckPending:=True;
    Exit;
  end;
  FInventoryCheckComponents:=True;
  FInventoryAutomatic:=Automatic; FInventoryRetryID:=RetryID;
  StartInventory((FRequestedComponent='') and (FOperationComponent=''));
end;

procedure TfrmProgramUpdate.StartInventory(CheckReady: Boolean);
begin
  if Assigned(FInventoryWorker) then Exit;
  EnsureMessageWindow;
  FComponentCheck.Enabled:=False; FPrimary.Enabled:=False;
  FStatus.Caption:='Проверяем установленные компоненты…';
  LayoutWindow;
  FInventoryWorker:=TProgramUpdateInventory.Create(Settings.AppPath,FCache,FLegacyCache,
    Settings.SystemFileName[sfComponentHistory],Settings.SystemFileName[sfProgramChanges],
    FMessageWindow,FReaderOnly,CheckReady,not FHistoryLoaded);
  FInventoryWorker.Start;
end;

procedure TfrmProgramUpdate.InventoryCompleted(var Message: TMessage);
var Worker: TProgramUpdateInventory; Ready: TPreparedUpdateView; ContinueCheck: TProc<Boolean>;
  CheckModules, Automatic, ShowReady: Boolean; RetryID: string;
begin
  Message.Result:=0;
  if not Assigned(FInventoryWorker) or (Message.WParam<>WPARAM(FInventoryWorker)) then Exit;
  Worker:=TProgramUpdateInventory(FInventoryWorker);
  Worker.WaitFor;
  BeginUIUpdate;
  try
    FInstalledVersions:=Worker.Versions; FRepairComponents:=Worker.Repair;
    if not FHistoryLoaded then
    begin
      for var I:=Low(FComponents) to High(FComponents) do
        if FComponents[I].ComponentID='' then FComponents[I]:=Worker.Components[I]
        else if FComponents[I].History='' then FComponents[I].History:=Worker.Components[I].History;
      if FApplicationHistory='' then FApplicationHistory:=Copy(Worker.History,1,324000);
      FHistoryLoaded:=True;
    end;
    Ready:=Worker.Ready;
    FreeAndNil(FInventoryWorker);
    ContinueCheck:=FContinueApplicationCheck; FContinueApplicationCheck:=nil;
    CheckModules:=FInventoryCheckComponents or (FRequestedCheckPending and not Assigned(ContinueCheck));
    FInventoryCheckComponents:=False;
    if CheckModules then FRequestedCheckPending:=False;
    Automatic:=FInventoryAutomatic; RetryID:=FInventoryRetryID;
    ShowReady:=FShowReadyAfterInventory; FShowReadyAfterInventory:=False;
    FComponentCheck.Enabled:=True;
    UpdateComponentList;
    ComponentSelected(nil);
    if (Ready.Job<>'') and (FRequestedComponent='') and (FOperationComponent='') then
    begin
      ShowPreparedUpdate(Ready);
      if ShowReady or (not Automatic and UpdateWindowVisible) then Present;
    end
    else if Assigned(ContinueCheck) then
    begin
      FInventoryReady:=True;
      try ContinueCheck(Automatic); finally FInventoryReady:=False; end;
    end
    else if CheckModules then RunComponentCheck(Automatic,RetryID);
  finally EndUIUpdate; end;
end;

procedure TfrmProgramUpdate.RunComponentCheck(Automatic: Boolean; const RetryID: string);
var IDs: TArray<string>;
begin
  if Assigned(FComponentThread) then Exit;
  if FReady then begin if not Automatic then Present; Exit; end;
  FComponentAutomatic := Automatic; FComponentError := ''; FComponentErrorDetails:='';
  EnsureMessageWindow;
  FComponentThread := CreateComponentWorker(FMessageWindow);
  if FRequestedComponent<>'' then FComponentThread.OnlyIDs:=Copy(FRequestedComponents)
  else if RetryID<>'' then FComponentThread.OnlyIDs:=TArray<string>.Create(RetryID)
  else
  begin
    IDs:=nil;
    for var I in CheckedComponentIndices do
      if ComponentAllowed(I) and RowVisible(I+1) and (not Automatic or MayNotifyComponent(I)) then
        IDs:=IDs+TArray<string>.Create(UPDATE_COMPONENTS[I].ID);
    if Length(IDs)=0 then IDs:=TArray<string>.Create('#none');
    FComponentThread.OnlyIDs:=IDs;
  end;
  for var I:=Low(FComponentWaiting) to High(FComponentWaiting) do
    FComponentWaiting[I]:=(Length(FComponentThread.OnlyIDs)=0) or
      (System.StrUtils.IndexText(UPDATE_COMPONENTS[I].ID,FComponentThread.OnlyIDs)>=0);
  FComponentCheck.Enabled := False;
  UpdateComponentList;
  if (FSelectedRow > 0) and not Assigned(FThread) and not FReady then
  begin
    FStatus.Caption := 'Проверка обновлений компонентов у авторов…'; FPrimary.Enabled := False;
  end;
  FComponentThread.Start;
end;

procedure TfrmProgramUpdate.ComponentProgress(var Message: TMessage);
var I: Integer; Updated: TComponentReleases; Info: TProgramRelease;
begin
  Message.Result:=0;
  if not Assigned(FComponentThread) or (Message.WParam<>WPARAM(FComponentThread)) then Exit;
  I:=Message.LParam;
  if not FComponentThread.TryGetRelease(I,Info) then Exit;
  Updated:=FComponents; Updated[I]:=Info;
  PreserveComponentHistory(Updated,FComponents); FComponents[I]:=Updated[I];
  FComponentWaiting[I]:=False;
  BeginUIUpdate;
  try
    UpdateComponentList;
    if (FSelectedRow=I+1) or (Length(FRequestedComponents)>1) then ComponentSelected(nil);
  finally EndUIUpdate; end;
end;

procedure TfrmProgramUpdate.ComponentsChecked(var Message: TMessage);
var Successful: Boolean; Releases: TComponentReleases; Error: string; Info: TProgramRelease;
  CheckedIDs: TArray<string>;
begin
  Message.Result:=0;
  if not Assigned(FComponentThread) or (Message.WParam<>WPARAM(FComponentThread)) then Exit;
  FComponentThread.WaitFor; Successful:=FComponentThread.Successful;
  Releases:=FComponents;
  for var I:=Low(Releases) to High(Releases) do
  begin
    if FComponentThread.TryGetRelease(I,Info) then Releases[I]:=Info;
    FComponentWaiting[I]:=False;
  end;
  Error:=FComponentThread.ErrorText;
  CheckedIDs:=FComponentThread.OnlyIDs;
  FreeAndNil(FComponentThread);
  ComponentsReceived(Releases,Successful,Error,CheckedIDs);
end;

procedure TfrmProgramUpdate.ComponentsReceived(const Releases: TComponentReleases;
  Successful: Boolean; const Error: string; const CheckedIDs: TArray<string>);
const FailureText = 'Проверка компонентов не завершена. Повторите проверку.';
var I, J, Errors: Integer; Updated: TComponentReleases; ShowManualResult: Boolean;
begin
  // Keep the result for the next visit if the user closed the window.
  ShowManualResult:=UpdateWindowVisible;
  BeginUIUpdate;
  try
  if Successful then
  begin
    FComponentError:='';
    Updated := Releases;
    PreserveComponentHistory(Updated, FComponents);
    SaveComponentHistory(FCache, Updated, FComponents);
    FComponents := Updated;
  end
  else
  begin
    if Length(CheckedIDs)=0 then
    begin
      FComponentError:=FailureText;
      FComponentErrorDetails:=Copy(Error,1,4096);
    end;
    for I in CheckedComponentIndices do
      if (Length(CheckedIDs)=0) or (IndexText(UPDATE_COMPONENTS[I].ID,CheckedIDs)>=0) then
      begin
        FComponents[I].DownloadURL:=''; FComponents[I].ComponentWarning:='';
        FComponents[I].ComponentError:=FailureText;
        FComponents[I].ComponentErrorDetails:=Copy(Error,1,4096);
      end;
  end;
  FComponentCheck.Enabled := True; UpdateComponentList;
  if FRequestedCheckPending and not FCheckingCycle then
  begin FRequestedCheckPending:=False; CheckComponents(False); Exit; end;
  if FCheckingCycle then
  begin FComponentsPending := False; FinishCheckCycle; Exit; end;
  if Assigned(FThread) or FReady then
  begin FComponentExplicit := False; Exit; end;
  if FRequestedComponent<>'' then
  begin
    for I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do
      if UPDATE_COMPONENTS[I].ID=FRequestedComponent then begin SelectRow(I+1); Break; end;
    ComponentSelected(nil);
    if ShowManualResult then Present;
    FComponentExplicit:=False; Exit;
  end;
  if FComponentExplicit and not FComponentAutomatic and (FSelectedRow = 0) then
  begin
    Errors := 0; for I := 0 to High(FComponents) do
      if (FComponents[I].ComponentError <> '') or (FComponents[I].ComponentWarning<>'') then Inc(Errors);
    if Successful and (Errors > 0) then
      FStatus.Caption := ComponentCheckSummary
    else if Successful then FStatus.Caption := 'Компоненты проверены. Выберите компонент в списке, чтобы увидеть версию и изменения.'
    else FStatus.Caption:=FailureText;
    if ShowManualResult then Present;
  end;
  FComponentExplicit := False;
  if (FSelectedRow > 0) and not FComponentAutomatic then
  begin ComponentSelected(nil); if ShowManualResult then Present; end
  else if Successful and FComponentAutomatic and (FApplicationRelease.Tag = '') then
    for J := 0 to High(CheckedComponentIndices) do
    begin
      I := CheckedComponentIndices[J];
      if MayNotifyComponent(I) and ComponentNewer(FComponents[I], InstalledVersion(ComponentIDs[I])) and
         (FComponentNotified[I] <> FComponents[I].ComponentVersion) then
      begin
        FComponentNotified[I] := FComponents[I].ComponentVersion;
        SelectRow(I + 1); ComponentSelected(nil); Present; Break;
      end;
    end;
  UpdateSummary;
  finally EndUIUpdate; end;
end;

procedure TfrmProgramUpdate.DisplayNotes(const Notes: string);
var Text: string;
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted: UInt64;{$ENDIF}
begin
  Text := Notes;
  if FSelectedRow = 0 then
  begin
    if Text.Trim = '' then Text := FApplicationHistory;
    if Text.Trim <> '' then FApplicationHistory := Text;
  end;
  {$IFDEF MHL_RELEASE_PERFORMANCE}ProfileStarted:=GetTickCount64;{$ENDIF}
  FNotes.Load(Text);
  {$IFDEF MHL_RELEASE_PERFORMANCE}Inc(ProgramUpdateProfile.NotesMS,GetTickCount64-ProfileStarted);{$ENDIF}
end;

procedure TfrmProgramUpdate.RememberHistory(const ReleaseInfo: TProgramRelease);
begin
  if (ReleaseInfo.History=FApplicationHistory) or (ReleaseInfo.History.Trim='') then Exit;
  FApplicationHistory := ReleaseInfo.History;
  try
    AssertUpdatePath(FCache);
    WriteUpdateHistory(IncludeTrailingPathDelimiter(FCache) + 'notes.txt', Copy(ReleaseInfo.History, 1, 324000));
  except end;
end;

procedure TfrmProgramUpdate.BeginCheck;
begin
  BeginUIUpdate;
  try
  if (FSelectedRow > 0) and not FReady and not Assigned(FThread) then
  begin SelectRow(0); ComponentSelected(nil); end;
  if FSelectedRow > 0 then Exit;
  FStatus.Caption := 'Проверка обновлений на GitHub…';
  if not FReady then FNeedsCheck := True;
  if not Assigned(FThread) and not FReady then FPrimary.Enabled := False;
  Present;
  finally EndUIUpdate; end;
end;

procedure TfrmProgramUpdate.SetCurrent(const ReleaseInfo: TProgramRelease);
begin
  BeginUIUpdate;
  try
  FApplicationRelease := Default(TProgramRelease);
  if ReleaseInfo.History.Trim <> '' then FApplicationHistory := ReleaseInfo.History;
  FApplicationStatus := 'HomeLibre актуальна.';
  FApplicationVerified:=True; FApplicationFailed:=False;
  UpdateComponentList;
  if FSelectedRow > 0 then Exit;
  if Assigned(FThread) or FReady then Exit;
  FRelease := Default(TProgramRelease);
  FNeedsCheck := True;
  DisplayNotes(ReleaseInfo.History);
  FStatus.Caption := FApplicationStatus;
  FLater.Caption := 'Закрыть';
  Present;
  finally EndUIUpdate; end;
end;

procedure TfrmProgramUpdate.CheckFailed(const Error: string);
begin
  FApplicationStatus := Error;
  FApplicationVerified:=False; FApplicationFailed:=True;
  UpdateComponentList;
  if FSelectedRow > 0 then Exit;
  FStatus.Caption := Error;
  if not Assigned(FThread) and not FReady then
    FNeedsCheck := True;
  LayoutWindow; Present;
end;

procedure TfrmProgramUpdate.PrimaryClick(Sender: TObject);
var ReleaseInfo: TProgramRelease; PreviousRepair: string;
begin
  if FPendingInstall or Assigned(FInventoryWorker) then Exit;
  if FReady then
  begin
    if FOperationComponent<>'' then
    begin
      try
        if (FRelease.ComponentID<>FOperationComponent) or FRecovery then
          raise Exception.Create('Подготовлен другой компонент. Повторите загрузку.');
        VerifyPreparedProgramUpdate(FJob,FRelease.Tag,ProgramUpdatePlatform);
        InstallProgramUpdate(FJob,Settings.AppPath);
        if ComponentNeedsRepair(Settings.AppPath,FOperationComponent) then
          raise Exception.Create('Не удалось подтвердить установленную библиотеку.');
        FReady:=False; DiscardJob; RefreshInstalledComponents;
        FCompactForm.ModalResult:=mrOk;
      except on E: Exception do
      begin FStatus.Caption:='Не удалось установить библиотеку: '+E.Message; LayoutWindow; end; end;
      Exit;
    end;
    if not FRecovery and (FRelease.ComponentID <> '') and
      (UpdateFileVersion(Settings.AppPath+InstalledUpdateHelperName(Settings.AppPath)) = '') then
    begin
      // The helper can disappear after a component was downloaded, or before
      // reopening its ready cache. Recheck for the verified application bundle
      // while the main process is still running; no installation has started.
      FReady := False; FNeedsCheck := True; FPendingInstall := False;
      DiscardJob; ClearQueueJobs; FRelease := Default(TProgramRelease);
      if FReadyFile <> '' then
        try TFile.Delete(FReadyFile); except end;
      FReadyFile := '';
      FComponentCheck.Enabled := True; FBytes.Caption := '';
      ComponentCheckClick(nil);
      Exit;
    end;
    LogDiagnosticTrace('program-update-install','Подтверждена установка '+FRelease.Tag);
    FPendingInstall := True;
    try
      if Assigned(FRestart) then FRestart(Self);
    except
      FPendingInstall:=False;
      raise;
    end;
    Exit;
  end;
  if Assigned(FThread) then Exit;
  if FCheckingCycle and ((FSelectedRow=0) or FNeedsCheck or
    FComponentWaiting[FSelectedRow-1]) then Exit;
  if FNeedsCheck then
  begin
    if (FRequestedComponent='') and (FSelectedRow>0) and
      (FComponents[FSelectedRow-1].ComponentError<>'') then
    begin
      FComponentExplicit:=True;
      CheckComponents(False,UPDATE_COMPONENTS[FSelectedRow-1].ID);
    end
    else ComponentCheckClick(nil);
    Exit;
  end;
  if FRelease.CheckOnly and not FNeedsCheck then begin ComponentCheckClick(nil); Exit; end;
  if FRetryQueue then
  begin
    FRetryQueue:=False;
    StartQueuedDownload;
    Exit;
  end;
  PreviousRepair:=FRepairComponents;
  if not FReaderOnly then
  begin
    FRepairComponents:='';
    if UsableComponentVersion(Settings.AppPath,'SQLite')='' then FRepairComponents:='SQLite';
    if UpdateFileVersion(Settings.AppPath+InstalledUpdateHelperName(Settings.AppPath))='' then
    begin
      if FRepairComponents<>'' then FRepairComponents:=FRepairComponents+', ';
      FRepairComponents:=FRepairComponents+'механизм обновления';
    end;
  end;
  if (FRepairComponents<>'') and (FRepairComponents<>PreviousRepair) and
    (FApplicationRelease.Tag='') then
  begin FNeedsCheck:=True; ComponentCheckClick(nil); Exit; end;
  if Length(FRequestedComponents)>1 then FQueue:=RequestedReleases
  else if Sender=FDownloadWithModules then FQueue:=ApplicationAndModules
  else if SelectedSeparateComponent then FQueue:=TArray<TProgramRelease>.Create(FRelease)
  // An application update must be able to install its tested runtime even
  // when an independent module is unavailable or ships a different SQLite.
  else if not FReaderOnly and HasApplicationDownload then
    FQueue:=TArray<TProgramRelease>.Create(FApplicationRelease)
  else FQueue:=AvailableUpdates;
  if (Length(FQueue) = 0) and not FNeedsCheck and (FRelease.Tag <> '') then
  begin SetLength(FQueue, 1); FQueue[0] := FRelease; end;
  if Length(FQueue) = 0 then
  begin
    ComponentCheckClick(nil);
    Exit;
  end;
  for ReleaseInfo in FQueue do
    if ReleaseInfo.DownloadURL = '' then begin PageClick(nil); Exit; end;
  FRequestedCheckPending:=False; // The requested component is already verified and chosen.
  DiscardJob; ClearQueueJobs; FQueueIndex := 0; FQueueBytes := 0; FQueueTotal := 0;
  for ReleaseInfo in FQueue do Inc(FQueueTotal, ReleaseInfo.Size);
  StartQueuedDownload;
end;

procedure TfrmProgramUpdate.StartQueuedDownload;
var ID: TGUID; Name: string;
begin
  CreateGUID(ID);
  FJob := IncludeTrailingPathDelimiter(FCache) + UPDATE_JOB_PREFIX +
    StringReplace(StringReplace(GUIDToString(ID), '{', '', []), '}', '', []);
  EnsureMessageWindow;
  FThread := CreateDownloadWorker(FMessageWindow, FQueue[FQueueIndex], FJob);
  // A verified application payload supplies missing unpackers, wrappers and
  // licences before any files in the installed application are changed.
  if (FQueueIndex>0) and (Length(FQueueJobs)>0) and (FQueue[0].ComponentID='') then
    FThread.RuntimePath:=IncludeTrailingPathDelimiter(FQueueJobs[0])+'payload';
  FComponentCheck.Enabled:=False;
  FPrimary.Enabled := False; FPrimary.Caption := 'Загрузка…';
  Name := FQueue[FQueueIndex].ComponentID; if Name = '' then Name := 'HomeLibre';
  FLater.Caption := 'Отменить'; FStatus.Caption := 'Загрузка ' + Name + '…';
  if FQueueTotal > 0 then FProgress.Position := Integer(FQueueBytes * 100 div FQueueTotal);
  FBytes.Caption := Format('Скачано: %s / %s', [ComponentDownloadSize(FQueueBytes),ComponentDownloadSize(FQueueTotal)]);
  LayoutWindow;
  FThread.Start;
end;

procedure TfrmProgramUpdate.ClearQueueJobs;
var Job: string;
begin
  for Job in FQueueJobs do try CleanProgramUpdate(Job); except end;
  FQueueJobs := nil;
  FRetryQueue := False;
end;

procedure TfrmProgramUpdate.LaterClick(Sender: TObject);
begin
  FComponentRestartArgument:=nil;
  FComponentRestartAborted:=nil;
  if Assigned(FThread) then
  begin
    FThread.Terminate; FLater.Enabled := False;
    FStatus.Caption := 'Отмена подготовки обновления…';
  end
  else
  begin
    if FRetryQueue then ClearQueueJobs;
    Hide;
  end;
  if FReaderOnly and (FRequestedComponent<>'') and Assigned(FComponentCancelled) then
    FComponentCancelled(Self);
end;

procedure TfrmProgramUpdate.UpdateReleasePage;
begin
  FRelease.URL := UpdateReleasePageURL(FRelease.ComponentID, FRelease.Tag, FRelease.URL);
  FPage.Caption := UpdateReleasePageCaption(FRelease.ComponentID, FRelease.URL);
end;

procedure TfrmProgramUpdate.OpenReleasePage(const URL: string);
begin
  ShellExecute(Handle, 'open', PChar(URL), nil, nil, SW_SHOWNORMAL);
end;

procedure TfrmProgramUpdate.PageClick(Sender: TObject);
var Component, URL: string;
begin
  Component := FRelease.ComponentID; URL := FRelease.URL;
  // The selected component still has an author page when it has no update.
  if (FSelectedRow > 0) and (Component <> 'batch') then
  begin
    Component := UPDATE_COMPONENTS[FSelectedRow - 1].ID;
    if FRelease.ComponentID <> Component then URL := '';
  end;
  OpenReleasePage(UpdateReleasePageURL(Component, FRelease.Tag, URL));
end;

procedure TfrmProgramUpdate.DownloadProgress(var Message: TMessage);
var Name: string; Downloaded: Int64;
begin
  Message.Result := 0;
  if not Assigned(FThread) or (FQueueIndex>=Length(FQueue)) then Exit;
  Downloaded := FQueueBytes + Message.LParam;
  if FQueueTotal > 0 then FProgress.Position := Min(99, Integer(Downloaded * 100 div FQueueTotal));
  if Message.WParam >= 95 then FStatus.Caption := 'Проверка и подготовка обновления…'
  else
  begin
    Name := FQueue[FQueueIndex].ComponentID; if Name = '' then Name := 'HomeLibre';
    FStatus.Caption := 'Загрузка ' + Name + '…';
  end;
  FBytes.Caption := Format('Скачано: %s / %s', [ComponentDownloadSize(Downloaded),ComponentDownloadSize(FQueueTotal)]);
  SyncCompactPrompt;
end;

procedure TfrmProgramUpdate.DownloadCompleted(var Message: TMessage);
var Error, BundleError, AppJob: string; WorkerRelease: TProgramRelease;
  PreparingBundle, Canceled: Boolean;
begin
  Message.Result := 0;
  if not Assigned(FThread) then Exit;
  PreparingBundle:=FQueueIndex>=Length(FQueue);
  FThread.WaitFor;
  Canceled:=not FLater.Enabled;
  FReady:=FThread.Successful and not Canceled;
  Error:=FThread.ErrorText;
  if Canceled then Error:='Подготовка обновления отменена.';
  WorkerRelease:=FThread.ReleaseInfo;
  FreeAndNil(FThread);
  if FReady and PreparingBundle then
  begin
    FRelease:=WorkerRelease;
    ClearQueueJobs;
  end
  else if FReady then
  begin
    FQueue[FQueueIndex]:=WorkerRelease;
    Inc(FQueueBytes,WorkerRelease.Size);
    FQueueJobs:=FQueueJobs+[FJob];
    FJob:='';
    Inc(FQueueIndex);
    if FQueueIndex<Length(FQueue) then
    begin
      FReady:=False;
      StartQueuedDownload;
      Exit;
    end;
    FRelease:=FQueue[0];
    FRelease.Size:=FQueueBytes;
    if Length(FQueueJobs)=1 then
    begin
      FJob:=FQueueJobs[0];
      FQueueJobs:=nil;
    end
    else
    begin
      FReady:=False;
      try
        FJob:=TPath.Combine(FCache,UPDATE_JOB_PREFIX+TGUID.NewGuid.ToString.Replace('{','').Replace('}',''));
        FThread:=TProgramDownloadThread.CreateBundle(FMessageWindow,FRelease,FQueueJobs,FJob);
        FBytes.Caption:=Format('Скачано: %s / %s',[ComponentDownloadSize(FQueueBytes),ComponentDownloadSize(FQueueBytes)]);
        FProgress.Position:=99;
        FStatus.Caption:='Подготовка общего пакета обновлений…';
        FPrimary.Caption:='Подготовка…';
        LayoutWindow;
        FThread.Start;
        Exit;
      except
        on E: Exception do
        begin
          if Assigned(FThread) then
          begin
            FThread.Terminate;
            FreeAndNil(FThread);
          end;
          Error:=E.Message;
        end;
      end;
    end;
  end;
  if not FReady and not Canceled and (Length(FQueueJobs)>0) and
    (FQueue[0].ComponentID='') then
  begin
    BundleError:=Error;
    if not PreparingBundle and (FQueueIndex<Length(FQueue)) then
      BundleError:=FQueue[FQueueIndex].ComponentID+'. '+BundleError;
    if BundleError='' then BundleError:='Не удалось подготовить общий пакет.';
    LogDiagnosticTrace('program-update-bundle','Не удалось подготовить модули: '+BundleError);
    DiscardJob;
    AppJob:=FQueueJobs[0]; FQueueJobs[0]:='';
    ClearQueueJobs;
    FJob:=AppJob; FRelease:=FQueue[0]; FReady:=True;
  end;
  FLater.Enabled:=True;
  FLater.Caption:='Позже';
  FComponentCheck.Enabled:=not FReady;
  FPrimary.Enabled:=True;
  if FReady and (FOperationComponent='') then
  begin
    try SaveReady;
    except on E: Exception do begin FReady := False; Error := E.Message; end; end;
  end;
  if FReady then
  begin
    UpdateReleasePage;
    FProgress.Position := 100; FPrimary.Caption := 'Установить и перезапустить';
    FBytes.Caption := Format('Скачано: %s / %s', [ComponentDownloadSize(FRelease.Size),ComponentDownloadSize(FRelease.Size)]);
    FStatus.Caption := 'Обновление скачано и проверено.' + sLineBreak +
      'Для установки HomeLibre закроется и запустится снова.';
    if BundleError<>'' then
      FStatus.Caption:='HomeLibre готов к установке. Остальные обновления можно повторить после перезапуска.'+
        sLineBreak+BundleError;
    if FOperationComponent<>'' then
    begin
      FPrimary.Caption:='Установить библиотеку';
      FStatus.Caption:='Библиотека скачана и проверена. После установки выбранная операция продолжится без перезапуска.';
    end;
  end
  else
  begin
    FComponentCheck.Enabled:=True;
    FPrimary.Caption := 'Повторить загрузку'; FStatus.Caption := Error;
    DiscardJob;
    // Earlier jobs in this exact queue already passed package validation.
    FRetryQueue:=not Canceled and not PreparingBundle and (FQueueIndex<Length(FQueue)) and
      (FQueueIndex>0) and (FQueueIndex=Length(FQueueJobs));
    if not FRetryQueue then ClearQueueJobs;
  end;
  LayoutWindow;
  if FReady then Present;
end;

procedure TfrmProgramUpdate.SaveReady;
var Root: TJSONObject;
begin
  ForceDirectories(FCache); Root := TJSONObject.Create;
  try
    Root.AddPair('job', FJob); Root.AddPair('tag', FRelease.Tag);
    Root.AddPair('sha256', FRelease.SHA256); Root.AddPair('url', FRelease.URL);
    if FRelease.History.Trim <> '' then Root.AddPair('notes', FRelease.History)
    else Root.AddPair('notes', FRelease.Changelog);
    Root.AddPair('component', FRelease.ComponentID); Root.AddPair('version', FRelease.ComponentVersion);
    Root.AddPair('size', TJSONNumber.Create(FRelease.Size));
    var ReadyFile := TPath.Combine(FCache, 'ready.json');
    TFile.WriteAllText(ReadyFile, Root.ToJSON, TEncoding.UTF8);
    FReadyFile := ReadyFile;
  finally Root.Free; end;
end;

function TfrmProgramUpdate.RestoreReady: Boolean;
var Ready: TPreparedUpdateView;
begin
  RefreshInstalledComponents;
  // Keep old jobs in place: a prepared updater and its recovery journal can
  // still refer to their original paths.
  Result:=ReadPreparedUpdate(FLegacyCache,Settings.AppPath,FReaderOnly,FInstalledVersions,FRepairComponents,Ready);
  if not Result and not SameText(FCache,FLegacyCache) then
    Result:=ReadPreparedUpdate(FCache,Settings.AppPath,FReaderOnly,FInstalledVersions,FRepairComponents,Ready);
  if Result then ShowPreparedUpdate(Ready) else FRecovery:=False;
end;

function ReadPreparedUpdate(const Cache, AppPath: string; ReaderOnly: Boolean;
  const Versions: TComponentVersionSnapshot; const Repair: string; out Update: TPreparedUpdateView): Boolean;
var Root, Journal, Prepared: TJSONValue;
  FileName, Job, Tag, Digest, State, Notes, Component, Version, SavedURL, PreparedComponent: string;
  Comparison: Integer; Bundle: TJSONArray; ReadyVersions: TArray<string>;
  PreparedTag, Installed: string; Recovery: Boolean; Official, CorrectedIdentity: Boolean;
  procedure RememberReadyComponent(const ID, ReadyVersion: string);
  var Index, VersionComparison: Integer;
  begin
    Index:=IndexText(ID,ComponentIDs);
    if (Index<0) or (ReaderOnly and not ReaderComponentAllowed(ID)) or
      not CompareComponentVersions(ReadyVersion,ReadyVersion,VersionComparison) then
      raise Exception.Create('Подготовленный компонент не подходит этому приложению.');
    ReadyVersions[Index]:=ReadyVersion;
  end;
begin
  Result := False; Update:=Default(TPreparedUpdateView); Recovery:=False; FileName := TPath.Combine(Cache, 'ready.json');
  CorrectedIdentity:=False;
  if not FileExists(FileName) then Exit;
  Root := nil; Journal := nil; Prepared:=nil;
  try
  try
    Root := TJSONObject.ParseJSONValue(ReadUpdateHistory(FileName));
    if not (Root is TJSONObject) or
       not TJSONObject(Root).TryGetValue<string>('job', Job) or
       not TPath.GetFullPath(Job).StartsWith(IncludeTrailingPathDelimiter(Cache), True) or
       not IsUpdateJobName(ExtractFileName(Job)) or
       not TJSONObject(Root).TryGetValue<string>('tag', Tag) or
       not TJSONObject(Root).TryGetValue<string>('sha256', Digest) or not IsUpdateSHA256(Digest) then Exit;
    Component := ''; TJSONObject(Root).TryGetValue<string>('component', Component);
    Version := ''; TJSONObject(Root).TryGetValue<string>('version', Version);
    // Catalogue and Reader can share an installation and download cache.
    if ReaderOnly and (Component='') then Exit;
    AssertUpdatePath(Job);
    SetLength(ReadyVersions,Length(UPDATE_COMPONENTS));
    if Component='batch' then
    begin
      Prepared:=TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Job,'manifest.json'),TEncoding.UTF8));
      if not (Prepared is TJSONObject) then Exit;
      PreparedComponent:=''; TJSONObject(Prepared).TryGetValue<string>('component',PreparedComponent);
      if ReaderOnly and (PreparedComponent<>'batch') then Exit;
      if not TJSONObject(Prepared).TryGetValue<TJSONArray>('bundle',Bundle) then Exit;
      for var Part in Bundle do
        RememberReadyComponent(TJSONObject(Part).GetValue<string>('component'),
          TJSONObject(Part).GetValue<string>('version'));
    end
    else if Component<>'' then RememberReadyComponent(Component,Version);
    // Reject another host's package before pruning an old or completed job.
    if Component = 'batch' then
    begin
      if not TRegEx.IsMatch(Tag, '^[A-Za-z0-9._-]{1,80}$') then Exit;
      Comparison := 0; if PreparedComponentsNewer(Job, AppPath) then Comparison := 1;
    end
    else if Component = '' then
    begin
      if not CompareReleaseTags(Tag, PROGRAM_RELEASE_VERSION, Comparison) then Exit;
      if (Comparison=0) and (Repair<>'') then Comparison:=1;
    end
    else
    begin
      if (ComponentFileName(Component) = '') or not CompareComponentVersions(Version, Version, Comparison) or
         not TRegEx.IsMatch(Tag, '^[A-Za-z0-9._-]{1,80}$') then Exit;
      Installed:=Versions[IndexText(Component,ComponentIDs)];
      if Installed='' then Comparison:=1
      else if not CompareComponentVersions(Version,Installed,Comparison) then Exit;
    end;
    // A bundle for the current release may still supply newer modules.
    // Modules in an older bundle must not turn a catalogue downgrade into an update.
    if (Component = '') and (Comparison = 0) and PreparedComponentsNewer(Job, AppPath) then
      Comparison := 1;
    // Preserve interrupted transactions and offer to restore them explicitly.
    if FileExists(IncludeTrailingPathDelimiter(Job) + 'journal.json') then
    begin
      Journal := TJSONObject.ParseJSONValue(TFile.ReadAllText(IncludeTrailingPathDelimiter(Job) + 'journal.json', TEncoding.UTF8));
      if not (Journal is TJSONObject) or not TJSONObject(Journal).TryGetValue<string>('state', State) then Exit;
      if (State = 'installed') or (State = 'rolled-back') then
      begin CleanProgramUpdate(Job); TFile.Delete(FileName); Exit; end;
      Recovery := True;
    end;
    if (Comparison <= 0) and not Recovery then
    begin CleanProgramUpdate(Job); TFile.Delete(FileName); Exit; end;
    if not Recovery and (not FileExists(IncludeTrailingPathDelimiter(Job) + 'manifest.json') or
       not SameText(UpdateSHA256(IncludeTrailingPathDelimiter(Job) + 'release.zip'), Digest)) then Exit;
    if not Recovery then
    begin
      if not Assigned(Prepared) then
        Prepared:=TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Job,'manifest.json'),TEncoding.UTF8));
      if not (Prepared is TJSONObject) then Exit;
      PreparedTag:=''; Official:=False;
      TJSONObject(Prepared).TryGetValue<string>('release',PreparedTag);
      TJSONObject(Prepared).TryGetValue<Boolean>('official',Official);
      // Earlier clients persisted the author's v-prefixed JPEG XL label even
      // though official preparation records the numeric component version.
      // Repair only this exact known mismatch, after checking the downloaded
      // archive hash. Other wrong versions/platforms must still be rejected.
      if Official and ((Component='JPEG XL') or (Component=JPEG_XL_ENCODER_COMPONENT)) and
        (Tag='v'+Version) and (PreparedTag=Version) and
        (TJSONObject(Prepared).GetValue<string>('component','')=Component) and
        (TJSONObject(Prepared).GetValue<string>('version','')=Version) then
      begin Tag:=PreparedTag; CorrectedIdentity:=True; end;
      VerifyPreparedProgramUpdate(Job,Tag,ProgramUpdatePlatform);
      if CorrectedIdentity then
      begin
        TJSONObject(Root).RemovePair('tag').Free;
        TJSONObject(Root).AddPair('tag',Tag);
        TFile.WriteAllText(FileName,Root.ToJSON,TEncoding.UTF8);
      end;
    end;
    TJSONObject(Root).TryGetValue<Int64>('size',Update.Size);
    TJSONObject(Root).TryGetValue<string>('notes',Notes);
    TJSONObject(Root).TryGetValue<string>('url',SavedURL);
    Update.Job:=Job; Update.FileName:=FileName; Update.Tag:=Tag; Update.Digest:=Digest;
    Update.Component:=Component; Update.Version:=Version; Update.Recovery:=Recovery;
    Update.Notes:=Notes; Update.URL:=UpdateReleasePageURL(Component,Tag,SavedURL);
    Update.Versions:=ReadyVersions; Result:=True;
  except
    // Automatic startup remains quiet if a cached download was removed.
  end;
  finally Prepared.Free; Journal.Free; Root.Free; end;
end;

procedure TfrmProgramUpdate.ShowPreparedUpdate(const PreparedView: TPreparedUpdateView);
var I: Integer;
begin
  FJob:=PreparedView.Job; FReadyFile:=PreparedView.FileName; FRecovery:=PreparedView.Recovery;
  FRelease.Tag:=PreparedView.Tag; FRelease.SHA256:=PreparedView.Digest;
  FRelease.ComponentID:=PreparedView.Component; FRelease.ComponentVersion:=PreparedView.Version;
  FRelease.URL:=PreparedView.URL; FRelease.Size:=PreparedView.Size;
  if PreparedView.Component='batch' then FVersion.Caption:='Обновления компонентов HomeLibre'
  else if PreparedView.Component<>'' then
  begin
    FPage.Caption:='Сайт автора';
    FVersion.Caption:=ComponentTitle(IndexText(PreparedView.Component,ComponentIDs))+': '+
      IfThen(InstalledVersion(PreparedView.Component)='','не установлен',
        ComponentDisplayVersion(PreparedView.Component,InstalledVersion(PreparedView.Component)));
  end;
  FComponentCheck.Enabled:=False;
  if PreparedView.Size>0 then
    FBytes.Caption:=Format('Скачано: %s / %s',[ComponentDownloadSize(PreparedView.Size),ComponentDownloadSize(PreparedView.Size)]);
  UpdateReleasePage;
  FReadyVersions:=PreparedView.Versions; FReady:=True; FNeedsCheck:=False; FProgress.Position:=100;
  UpdateComponentList; SelectRow(0);
  I:=IndexText(PreparedView.Component,ComponentIDs); if I>=0 then SelectRow(I+1);
  if PreparedView.Notes<>'' then DisplayNotes(PreparedView.Notes);
  FStatus.Caption:='Обновление '+ReleaseTitle+' готово к установке.'+sLineBreak+
    'Можно установить сейчас или продолжить работу.';
  FPrimary.Caption:='Установить и перезапустить'; FPrimary.Enabled:=True;
  if FRecovery then
  begin
    FStatus.Caption:='Установка была прервана. Можно восстановить предыдущую версию и перезапустить HomeLibre.';
    FPrimary.Caption:='Восстановить и перезапустить';
  end;
  LayoutWindow;
end;

function TfrmProgramUpdate.InstallationHelperSource: string;
begin
  // Application packages carry the matching installer implementation. An older
  // installed helper must not retain the bug that this application fixes.
  if FRelease.ComponentID = '' then
    Exit(PreparedProgramUpdateHelper(FJob,FRelease.Tag,ProgramUpdatePlatform,FRelease.SHA256));
  Result := Settings.AppPath+InstalledUpdateHelperName(Settings.AppPath);
  if UpdateFileVersion(Result) = '' then
    raise Exception.Create('Не найден механизм обновления. Выполните проверку и восстановление HomeLibre.');
end;

function TfrmProgramUpdate.StartInstallationHelper(const Helper, Parameters, Directory: string): THandle;
var Info: TShellExecuteInfo;
begin
  Info:=Default(TShellExecuteInfo); Info.cbSize:=SizeOf(Info);
  Info.fMask:=SEE_MASK_NOCLOSEPROCESS or SEE_MASK_FLAG_NO_UI;
  Info.Wnd:=Handle; Info.lpVerb:='open'; Info.lpFile:=PChar(Helper);
  Info.lpParameters:=PChar(Parameters); Info.lpDirectory:=PChar(Directory); Info.nShow:=SW_HIDE;
  if not ShellExecuteEx(@Info) then RaiseLastOSError;
  if Info.hProcess=0 then raise Exception.Create('Не удалось получить состояние механизма обновления.');
  Result:=Info.hProcess;
end;

function TfrmProgramUpdate.LaunchInstallation: Boolean;
var Root: TJSONObject; Helper, Parameters, SourceHelper, Argument, CommandLine: string; State: DWORD;
  I: Integer; Args: TJSONArray; ResumeOperation: Boolean;
  Stage, Guidance, Details: string;
  DialogOwner: HWND;
begin
  Result := False;
  if FLaunchingInstaller then Exit;
  Stage := 'Подготовка запуска установки';
  Guidance := '';
  try
    if FInstallerProcess<>0 then
    begin
      State:=WaitForSingleObject(FInstallerProcess,0);
      if State=WAIT_FAILED then RaiseLastOSError;
      // Closing can be deferred by a startup worker after this helper has
      // already started. Reentering CloseQuery must not copy over its running
      // EXE, rewrite its request, or start a second installer.
      if State=WAIT_TIMEOUT then Exit(True);
      CloseHandle(FInstallerProcess); FInstallerProcess:=0;
    end;
    if not IsProgramUpdateApplicationName(ExtractFileName(ParamStr(0))) then
    begin
      Guidance := 'Для встроенного обновления верните файлу программы имя HomeLibre.exe или HomeLibreReader.exe.';
      raise Exception.Create('Файл программы переименован: ' + ExtractFileName(ParamStr(0)));
    end;
    AssertUpdatePath(FJob); AssertUpdatePath(Settings.AppPath);
    Helper:=IncludeTrailingPathDelimiter(FJob)+UPDATE_HELPER_NAME;
    if FRecovery then Helper:=IncludeTrailingPathDelimiter(FJob)+InstalledUpdateHelperName(FJob);
    if not FRecovery or not FileExists(Helper) then
    begin
      Stage := 'Подготовка механизма обновления';
      SourceHelper := InstallationHelperSource;
      // A previous attempt may have just exited while Windows still holds its
      // image mapping. Reuse only byte-identical verified helper contents.
      if not FileExists(Helper) or not SameText(UpdateSHA256(Helper),UpdateSHA256(SourceHelper)) then
        if not Winapi.Windows.CopyFile(PChar(SourceHelper),PChar(Helper),False) then RaiseLastOSError;
    end;
    CommandLine:=string(GetCommandLine); Argument:='';
    ResumeOperation:=Assigned(FComponentRestartArgument) and not FRecovery and
      (FRelease.ComponentID<>'') and (Length(FRequestedComponents)>0);
    if ResumeOperation then
      for var Component in FRequestedComponents do
        if not PreparedIncludesComponent(FJob,Component) then begin ResumeOperation:=False; Break; end;
    if ResumeOperation then
    begin
      Argument:=FComponentRestartArgument();
      if Argument<>'' then CommandLine:=CommandLine+' "'+Argument+'"';
    end;
    Stage := 'Запись параметров обновления';
    Root := TJSONObject.Create;
    try
      Root.AddPair('target', ExcludeTrailingPathDelimiter(Settings.AppPath));
      Root.AddPair('application', ExtractFileName(ParamStr(0)));
      Root.AddPair('pid', TJSONNumber.Create(GetCurrentProcessId));
      Root.AddPair('tag', FRelease.Tag); Root.AddPair('sha256', FRelease.SHA256);
      Root.AddPair('commandLine', CommandLine);
      Root.AddPair('recover', TJSONBool.Create(FRecovery));
      Args := TJSONArray.Create;
      for I := 1 to ParamCount do Args.Add(ParamStr(I));
      if Argument<>'' then Args.Add(Argument);
      Root.AddPair('args', Args);
      TFile.WriteAllText(IncludeTrailingPathDelimiter(FJob) + 'request.json', Root.ToJSON, TEncoding.UTF8);
    finally Root.Free; end;
    Parameters := '--job "' + FJob + '"';
    ArmBookSaveContinuation(Settings.SettingsFileName,FRequestedComponent);
    Stage := 'Запуск механизма обновления';
    // ShellExecuteEx can dispatch messages before it returns a process handle.
    FLaunchingInstaller:=True;
    try FInstallerProcess:=StartInstallationHelper(Helper,Parameters,FJob);
    finally FLaunchingInstaller:=False; end;
    Result := True;
  except
    on E: Exception do
    begin
      if (Argument<>'') and Assigned(FComponentRestartAborted) then FComponentRestartAborted();
      LogDiagnosticError('update-launch', E);
      if Guidance = '' then Guidance := WindowsFileErrorGuidance(E);
      if (E is EOSError) and (EOSError(E).ErrorCode in [ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION]) then
        Guidance := 'Файл обновления занят. Закройте другие окна HomeLibre и HomeLibre Reader, затем снова нажмите «' +
          FPrimary.Caption + '».';
      if Guidance = '' then
        Guidance := 'Повторите проверку обновлений. Если ошибка повторится, приложите скопированные сведения к сообщению в поддержку.';
      Details := OperationErrorDetails(Stage, E) + sLineBreak + 'Разрядность: ' + ProgramUpdatePlatform;
      if FRelease.Tag <> '' then Details := Details + sLineBreak + 'Версия пакета: ' + FRelease.Tag;
      if FRelease.ComponentID <> '' then Details := Details + sLineBreak + 'Компонент: ' + FRelease.ComponentID;
      Details := Details + sLineBreak + SanitizeDiagnosticText(E.Message);
      FStatus.Caption := 'Не удалось начать установку. ' + Guidance;
      DisarmBookSaveContinuation(Settings.SettingsFileName);
      FPendingInstall := False;
      LayoutWindow;
      Present;
      DialogOwner := Handle;
      if Assigned(FCompactForm) and FCompactForm.Visible then DialogOwner := FCompactForm.Handle;
      ShowOperationError(DialogOwner, 'Не удалось начать установку', Guidance, Details, DiagnosticLogDirectory);
    end;
  end;
end;

function TfrmProgramUpdate.WillInstallComponent(const ID: string): Boolean;
begin
  Result:=FPendingInstall and FReady and not FRecovery and
    (PreparedIncludesComponent(FJob,ID) or ((ID='BookConverter') and PreparedIncludesComponent(FJob,'BookProcessing')));
end;

procedure TfrmProgramUpdate.CancelInstallation;
begin FPendingInstall := False; end;

initialization
  TCustomStyleEngine.RegisterStyleHook(TUpdateTabs, TUpdateTabsStyleHook);
  TCustomStyleEngine.RegisterStyleHook(TUpdateNotifyCheckBox, TUpdateNotifyStyleHook);

finalization
  TCustomStyleEngine.UnRegisterStyleHook(TUpdateTabs, TUpdateTabsStyleHook);
  TCustomStyleEngine.UnRegisterStyleHook(TUpdateNotifyCheckBox, TUpdateNotifyStyleHook);

end.
