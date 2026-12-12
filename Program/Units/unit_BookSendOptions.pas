unit unit_BookSendOptions;

interface

uses System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus,
  ShlObj, unit_Globals, unit_BookSavePolicy, unit_BookSendEstimates, unit_BookOutput,
  unit_ContextToolGuide, unit_ExternalBookConverters;

type
  TBookSendOptions = record
    TemplateContext: TBookTemplateContext;
    Folder: string;
    ShellItem: IShellItem;
    UseMTP, ExplicitFormat, KeepSourceFormat, KeepFB2EPUB, ZipEachBook, Grayscale, StopOnDamage: Boolean;
    FillCatalogueMetadata: Boolean;
    NameCollision: TBookNameCollision;
    Mode: TExportMode;
    ImageQuality, FileNameTemplate, FolderTemplate, RequiredComponent: string;
    SourceFileTitle, ProtectedSourceFile: string;
    RequiredComponents: TArray<string>;
    ScriptIndex: Integer;
    ExternalConverter: TExternalBookConverter;
  end;
  PBookSendOptions = ^TBookSendOptions;

  TBookSendOptionsForm = class(TForm)
  private
    FTemplateContext: TBookTemplateContext;
    FShellItem: IShellItem;
    FDestination, FNameMask, FFolderMask, FExcept: TEdit;
    FFormat, FImages, FScans, FCollision: TComboBox;
    FSubfolders, FMoreFormats, FGrayscale, FRestoreDamaged, FFillCatalogueMetadata: TCheckBox;
    FContent: TScrollBox;
    FSourceInfo, FIntro, FFormatLabel, FImagesLabel, FSummary, FNote, FScanLabel,
      FExceptLabel, FMaskLabel, FMaskHelp, FFolderHelp, FCollisionLabel, FPreview, FStatus: TLabel;
    FCalculate, FSend, FReport, FMaskHelpToggle: TButton;
    FView, FNamesToggle, FConfigureConverters: TButton;
    FFooter: TPanel;
    FCancel: TButton;
    FViewMenu: TPopupMenu;
    FTabs: TTabControl;
    FLayout: Integer;
    FNamesExpanded: Boolean;
    FList: TListView;
    FTimer: TTimer;
    FToolGuide: TContextToolGuide;
    FBooks: TArray<TBookRecord>;
    FChoices, FFormatChoices: TArray<TBookSaveChoice>;
    FExternalConverters: TExternalBookConverters;
    FItems, FInitialItems: TBookSaveEstimateItems;
    FEstimate: TBookSendEstimateThread;
    FRevision, FPreviewIndex, FPrimaryChoiceCount: Integer;
    FPreviewRevision: Cardinal;
    FRequiredComponent, FEstimateTime, FSingleBookTitle: string;
    FClosing, FReflowing, FInitializing, FHasEstimateAttempt, FShowMaskHelp, FHasCatalogue: Boolean;
    procedure Browse(Sender: TObject);
    procedure DestinationChanged(Sender: TObject);
    procedure ToggleMaskHelp(Sender: TObject);
    procedure ShowViewMenu(Sender: TObject);
    procedure ChangeView(Sender: TObject);
    procedure ToggleNames(Sender: TObject);
    procedure ChangeTab(Sender: TObject);
    procedure Changed(Sender: TObject);
    procedure Send(Sender: TObject);
    procedure Calculate(Sender: TObject);
    procedure ConfigureConverters(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure QueryClose(Sender: TObject; var CanClose: Boolean);
    procedure LayoutFooter;
    procedure Reflow(Sender: TObject);
    procedure MonitorDpiChanged(Sender: TObject; OldDPI, NewDPI: Integer);
    function DisplayTitle(BookIndex: Integer): string;
    procedure ListData(Sender: TObject; Item: TListItem);
    procedure ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
    procedure SelectPreviewBook(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ShowEstimateReport(Sender: TObject);
    procedure UpdateSummary;
    procedure UpdatePreview;
    procedure SetBooks(const Books: TArray<TBookRecord>);
    procedure ResetEstimates;
    procedure RefreshFormats(Sender: TObject);
    function ShellDestination: Boolean;
    function Choice: TBookSaveChoice;
    procedure EstimateSize(const Item: TBookSaveEstimateItem; Quality: Integer; out Bytes, Margin: Int64);
    function HasScanConversion: Boolean;
    function CanFillCatalogueMetadata: Boolean;
    function CheckOutputRuntime: Boolean;
  protected
    procedure DoShow; override;
    procedure DoHide; override;
  public
    procedure ScaleForPPI(NewPPI: Integer); override;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

function ChooseBookSendOptions(BookCount: Integer; const InitialFolder: string;
  DefaultMode: TExportMode; out Options: TBookSendOptions;
  AllowScripts: Boolean = True; const Books: TArray<TBookRecord> = nil;
  InitialOptions: PBookSendOptions = nil; const SingleBookTitle: string = '';
  const SourceDisplayName: string = ''; HasCatalogue: Boolean = False;
  TemplateContext: PBookTemplateContext = nil): Boolean;

implementation

uses System.SysUtils, System.StrUtils, System.IOUtils, System.Math, System.Types, Winapi.Windows, Winapi.Messages, Winapi.ActiveX, Winapi.CommCtrl,
  Vcl.Controls, Vcl.Dialogs, Vcl.Graphics, unit_Helpers, unit_MHLTheme, dm_user,
  unit_Templater, unit_BookConversion, unit_BookEstimateReport, unit_EpubPdfRuntime,
  unit_BookConversionRequirements, unit_ReaderCache, unit_HelpTopics, frm_ExternalBookConverters;

resourcestring
  rstrSaveNameMaskHint = 'Проверьте параметры и скобки в маске имени. Например, %t подставляет название книги.';
  rstrSaveFolderMaskHint = 'Укажите имя подпапки без буквы диска или снимите «Создавать подпапки по маске».';

const
  SaveLayoutCaptions: array[0..2] of string = ('Список и настройки','Большой список','Два раздела');
  ExternalConvertersFileName = 'ExternalConverters.json';

type
  TSaveBookListView = class(TListView)
  private
    procedure WMMouseWheel(var Message: TWMMouseWheel); message WM_MOUSEWHEEL;
  end;

  TSaveScrollBox = class(TScrollBox)
  private
    FForwardingWheel: Boolean;
    procedure WMNotify(var Message: TWMNotify); message WM_NOTIFY;
    procedure WMCommand(var Message: TWMCommand); message WM_COMMAND;
  protected
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  end;

procedure TSaveBookListView.WMMouseWheel(var Message: TWMMouseWheel);
begin
  // Let the native list retain fractional deltas and the system's line/page
  // preference. VCL otherwise bubbles the event to the surrounding scrollbox.
  DefaultHandler(Message);
end;

procedure TSaveScrollBox.WMCommand(var Message: TWMCommand);
begin
  if (Message.NotifyCode<>EN_CHANGE) or (Message.Ctl=0) or not (Owner is TBookSendOptionsForm) or
    (csDestroying in ComponentState) then
  begin inherited; Exit; end;
  var Form:=TBookSendOptionsForm(Owner);
  var Before:=Form.FPreviewRevision;
  inherited;
  // Some styles consume the reflected command. Do not refresh twice if
  // OnChange already updated the example for this edit.
  if Form.FInitializing or Form.FClosing or (Form.FPreviewRevision<>Before) then Exit;
  for var Edit in TArray<TEdit>.Create(Form.FDestination,Form.FNameMask,Form.FFolderMask) do
    if Assigned(Edit) and Edit.HandleAllocated and (Edit.Handle=Message.Ctl) then
    begin
      if Edit=Form.FDestination then Form.DestinationChanged(Edit) else Form.Changed(Edit);
      Exit;
    end;
end;

procedure TSaveScrollBox.WMNotify(var Message: TWMNotify);
begin
  inherited;
  // Some VCL styles do not reflect virtual list selections to OnSelectItem.
  // Read the native row before another OnData call reuses the list item.
  if (csDestroying in ComponentState) or not (Owner is TBookSendOptionsForm) or
    not Assigned(Message.NMHdr) or (Message.NMHdr.code<>LVN_ITEMCHANGED) then Exit;
  var Form:=TBookSendOptionsForm(Owner);
  if Form.FInitializing or Form.FClosing or not Assigned(Form.FList) or
    not Form.FList.HandleAllocated or (Message.NMHdr.hwndFrom<>Form.FList.Handle) then Exit;
  with PNMListView(Message.NMHdr)^ do
    if ((uChanged and LVIF_STATE)<>0) and ((uNewState and LVIS_SELECTED)<>0) and
      ((uOldState and LVIS_SELECTED)=0) and (iItem>=0) and (iItem<Form.FList.Items.Count) and
      (Form.FPreviewIndex<>iItem) then
      Form.SelectPreviewBook(Form.FList,Form.FList.Items[iItem],True);
end;

function TSaveScrollBox.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var Target: TControl; Keys: Word;
begin
  if FForwardingWheel then Exit(True);
  Target:=ControlAtPos(ScreenToClient(MousePos),False,True);
  if Target is TSaveBookListView then
  begin
    Keys:=0;
    if ssShift in Shift then Keys:=Keys or MK_SHIFT;
    if ssCtrl in Shift then Keys:=Keys or MK_CONTROL;
    FForwardingWheel:=True;
    try
      TSaveBookListView(Target).Perform(WM_MOUSEWHEEL,
        MakeWParam(Keys,Word(WheelDelta)),MakeLParam(MousePos.X,MousePos.Y));
    finally FForwardingWheel:=False; end;
    Exit(True);
  end;
  if VertScrollBar.Range>ClientHeight then
  begin VertScrollBar.Position:=VertScrollBar.Position-WheelDelta div WHEEL_DELTA*MulDiv(48,CurrentPPI,96); Result:=True; end
  else Result:=inherited;
end;

function IsBookSaveDestination(const Folder: string): Boolean;
begin
  Result:=False;
  if Trim(Folder)='' then Exit;
  if not TPath.HasValidPathChars(Folder,False) then Exit;
  if not TPath.IsPathRooted(Folder) then Exit;
  // Reject drive-relative C: and root-relative \Books, which otherwise resolve
  // against a process-specific current directory rather than the chosen folder.
  Result:=Length(TPath.GetPathRoot(Folder))>2;
end;

function TBookSendOptionsForm.ShellDestination: Boolean;
begin
  // A typed relative path is not a device. The legacy IsShellPath helper is
  // intentionally broad for picker results, so use explicit parsing names here.
  Result:=string(FDestination.Text).StartsWith('::{') or string(FDestination.Text).StartsWith('shell:',True);
  if not Result and string(FDestination.Text).StartsWith('\\?\') then
    Result:=IsShellPath(FDestination.Text);
end;

constructor TBookSendOptionsForm.Create(AOwner: TComponent);
var Button: TButton;
  function S(Value: Integer): Integer;
  begin Result:=MulDiv(Value,PixelsPerInch,96); end;
  function LabelControl(const Name, Text: string): TLabel;
  begin
    Result:=TLabel.Create(Self); Result.Parent:=FContent; Result.Name:=Name;
    Result.Caption:=Text; Result.AutoSize:=False; Result.WordWrap:=True;
    Result.ShowAccelChar:=False;
  end;
  function Combo(const Name: string): TComboBox;
  begin
    Result:=TComboBox.Create(Self); Result.Parent:=FContent; Result.Name:=Name;
    Result.Style:=csDropDownList; Result.OnChange:=Changed;
  end;
begin
  inherited CreateNew(AOwner); FInitializing:=True;
  Name:='BookSendOptions'; Caption:='Сохранить как';
  Position:=poMainFormCenter; BorderStyle:=bsSizeable;
  if AOwner is TCustomForm then ScaleForPPI(TCustomForm(AOwner).PixelsPerInch)
  else ScaleForPPI(Screen.PixelsPerInch);
  Font.Name:='Segoe UI'; Font.Size:=9;
  ClientWidth:=S(780); ClientHeight:=S(560);
  FLayout:=EnsureRange(Settings.SaveAsLayout,0,2);
  Constraints.MinWidth:=S(640)+Width-ClientWidth; Constraints.MinHeight:=S(430)+Height-ClientHeight;
  FFooter:=TPanel.Create(Self); FFooter.Parent:=Self; FFooter.Align:=alBottom;
  FFooter.BevelOuter:=bvNone; FFooter.Height:=S(56);
  FContent:=TSaveScrollBox.Create(Self); FContent.Parent:=Self; FContent.Align:=alClient;
  FContent.BorderStyle:=bsNone; FContent.HorzScrollBar.Visible:=False;
  FTabs:=TTabControl.Create(Self); FTabs.Parent:=FContent; FTabs.Name:='SaveSections';
  FTabs.Tabs.Add('Книги'); FTabs.Tabs.Add('Параметры'); FTabs.TabIndex:=0; FTabs.OnChange:=ChangeTab;
  FSourceInfo:=LabelControl('SaveSourceInfo',''); FSourceInfo.Visible:=False;
  FIntro:=LabelControl('SaveIntro','Папка для сохранения:');
  FDestination:=TEdit.Create(Self); FDestination.Parent:=FContent; FDestination.Name:='SendDestination';
  FDestination.ShowHint:=True; FDestination.TextHint:='Введите путь или выберите папку';
  FDestination.OnChange:=DestinationChanged;
  Button:=TButton.Create(Self); Button.Parent:=FContent; Button.Name:='BrowseDestination';
  Button.Caption:='Выбрать…'; Button.OnClick:=Browse;
  FFormatLabel:=LabelControl('FormatLabel','Формат книг:'); FFormat:=Combo('SendFormat');
  FMoreFormats:=TCheckBox.Create(Self); FMoreFormats.Parent:=FContent; FMoreFormats.Name:='SaveMoreFormats';
  FMoreFormats.Caption:='Ещё форматы'; FMoreFormats.OnClick:=RefreshFormats;
  FFillCatalogueMetadata:=TCheckBox.Create(Self); FFillCatalogueMetadata.Parent:=FContent;
  FFillCatalogueMetadata.Name:='SaveFillCatalogueMetadata';
  FFillCatalogueMetadata.Caption:='Дополнять данными из каталога';
  FFillCatalogueMetadata.Hint:='Заполняет пустые поля сведениями из карточки книги, если выбранный формат их поддерживает.';
  FFillCatalogueMetadata.ShowHint:=True; FFillCatalogueMetadata.Checked:=True;
  FFillCatalogueMetadata.OnClick:=Changed;
  FImagesLabel:=LabelControl('ImagesLabel','Изображения:'); FImages:=Combo('SendImages');
  for var Text in BOOK_IMAGE_PROFILE_CAPTIONS do FImages.Items.Add(Text);
  FGrayscale:=TCheckBox.Create(Self); FGrayscale.Name:='SendGrayscale';
  FGrayscale.Parent:=FContent; FGrayscale.Caption:='Оттенки серого';
  FGrayscale.Hint:='Убрать цвет из растровых изображений. Размер может измениться.';
  FGrayscale.ShowHint:=True; FGrayscale.OnClick:=Changed;
  FRestoreDamaged:=TCheckBox.Create(Self); FRestoreDamaged.Parent:=FContent;
  FRestoreDamaged.Name:='SaveRestoreDamaged';
  FRestoreDamaged.Caption:='Восстанавливать повреждённые книги';
  FRestoreDamaged.Checked:=True;
  FRestoreDamaged.WordWrap:=True;
  FRestoreDamaged.Hint:='Если часть книги не читается, HomeLibre предложит сохранить доступное и пометить пропуски.';
  FRestoreDamaged.ShowHint:=True; FRestoreDamaged.OnClick:=Changed;
  FImages.ItemIndex:=0;
  FCalculate:=TButton.Create(Self); FCalculate.Parent:=FContent; FCalculate.Name:='EstimateSaveSize';
  FCalculate.Caption:='Оценить размер'; FCalculate.OnClick:=Calculate;
  FSummary:=LabelControl('SaveSizeSummary','');
  FStatus:=LabelControl('SaveEstimateStatus','');
  FReport:=TButton.Create(Self); FReport.Parent:=FContent; FReport.Name:='ShowSaveEstimateReport';
  FReport.Caption:='Результаты оценки…'; FReport.Visible:=False; FReport.OnClick:=ShowEstimateReport;
  FList:=TSaveBookListView.Create(Self); FList.Parent:=FContent; FList.Name:='SaveBookSizes';
  FList.ViewStyle:=vsReport; FList.ReadOnly:=True; FList.RowSelect:=True; FList.HideSelection:=False;
  FList.OwnerData:=True; FList.OnData:=ListData; FList.ShowHint:=True; FList.OnInfoTip:=ListInfoTip;
  FList.OnSelectItem:=SelectPreviewBook;
  FList.Columns.Add.Caption:='Книга'; FList.Columns.Add.Caption:='Формат копии'; FList.Columns.Add.Caption:='Размер';
  FList.Columns.Add.Caption:='Оценка / причина'; FList.OnDblClick:=ShowEstimateReport;
  FScanLabel:=LabelControl('ScanLabel','Разделение сканов-разворотов:');
  FScans:=Combo('SaveScanLayout'); FScans.Items.Add('Не разделять — оставить как есть');
  FScans.Items.Add('Автоматически по сгибу или свободному промежутку');
  FScans.Items.Add('По центру горизонтального скана'); FScans.ItemIndex:=0;
  FExceptLabel:=LabelControl('ScanExceptionsLabel','Не разделять сканы № (например, 1, 98-100):');
  FExcept:=TEdit.Create(Self); FExcept.Parent:=FContent; FExcept.Name:='SaveScanExceptions';
  FExcept.MaxLength:=256; FExcept.OnChange:=Changed;
  FNote:=LabelControl('SaveImagesNote','');
  FMaskLabel:=LabelControl('NameMaskLabel','Маска имени файла:');
  FMaskLabel.Layout:=tlCenter;
  FNameMask:=TEdit.Create(Self); FNameMask.Parent:=FContent; FNameMask.Name:='SaveNameTemplate';
  FNameMask.Text:=Settings.FileNameTemplate; if FNameMask.Text='' then FNameMask.Text:='%t';
  FNameMask.OnChange:=Changed;
  FMaskHelp:=LabelControl('NameMaskHelp','%t — название; %f — автор; %s — серия; %n — номер. [%n — ]%t пропускает отсутствующий номер. Расширение добавится автоматически.');
  FMaskHelpToggle:=TButton.Create(Self); FMaskHelpToggle.Parent:=FContent;
  FMaskHelpToggle.Name:='ToggleSaveMaskHelp'; FMaskHelpToggle.Caption:='О маске ▾';
  FMaskHelpToggle.Hint:='Показать параметры маски имени и подпапок'; FMaskHelpToggle.ShowHint:=True;
  FMaskHelpToggle.OnClick:=ToggleMaskHelp;
  FSubfolders:=TCheckBox.Create(Self); FSubfolders.Parent:=FContent; FSubfolders.Name:='SaveSubfolders';
  FSubfolders.Caption:='Создавать подпапки по маске'; FSubfolders.Checked:=Settings.SaveAsUseSubfolders;
  FSubfolders.OnClick:=Changed;
  FFolderMask:=TEdit.Create(Self); FFolderMask.Parent:=FContent; FFolderMask.Name:='SaveFolderTemplate';
  FFolderMask.Text:=Settings.SaveAsFolderTemplate; if FFolderMask.Text='' then FFolderMask.Text:='%f';
  FFolderMask.OnChange:=Changed;
  FFolderHelp:=LabelControl('FolderMaskHelp','Подпапки: %f — автор; %f\%s — автор и серия. Без галочки книги сохраняются в выбранную папку.');
  FPreview:=LabelControl('SaveNamePreview','');
  FPreview.Font.Style:=[fsBold]; FPreview.ShowHint:=True;
  FCollisionLabel:=LabelControl('NameCollisionLabel','Если файл уже есть:'); FCollisionLabel.Layout:=tlCenter;
  FCollision:=Combo('SaveNameCollision');
  FCollision.Items.Add('Спросить'); FCollision.Items.Add('Заменить файл');
  FCollision.Items.Add('Сохранить оба — добавить номер');
  FCollision.ItemIndex:=Ord(Settings.SaveAsNameCollision);
  FNamesToggle:=TButton.Create(Self); FNamesToggle.Parent:=FContent;
  FNamesToggle.Name:='ToggleSaveNaming'; FNamesToggle.Caption:='Имена и папки ▾'; FNamesToggle.OnClick:=ToggleNames;
  FView:=TButton.Create(Self); FView.Parent:=FFooter; FView.Name:='SaveView'; FView.Caption:='Вид ▾';
  FView.OnClick:=ShowViewMenu;
  FConfigureConverters:=TButton.Create(Self); FConfigureConverters.Parent:=FFooter;
  FConfigureConverters.Name:='ConfigureExternalConverters'; FConfigureConverters.Caption:='Внешние конвертеры…';
  FConfigureConverters.OnClick:=ConfigureConverters;
  FView.Hint:='Расположение элементов окна'; FView.ShowHint:=True;
  FViewMenu:=TPopupMenu.Create(Self); FViewMenu.Name:='SaveViewMenu'; FViewMenu.AutoHotkeys:=maManual;
  for var I:=0 to High(SaveLayoutCaptions) do
  begin
    var Item:=TMenuItem.Create(Self); Item.Name:='SaveLayout'+IntToStr(I); Item.Tag:=I;
    Item.Caption:=SaveLayoutCaptions[I]; Item.RadioItem:=True; Item.GroupIndex:=1;
    Item.Checked:=I=FLayout; Item.OnClick:=ChangeView; FViewMenu.Items.Add(Item);
  end;
  FSend:=TButton.Create(Self); FSend.Parent:=FFooter; FSend.Name:='SendBooks'; FSend.Caption:='Сохранить';
  FSend.Default:=True; FSend.OnClick:=Send;
  FCancel:=TButton.Create(Self); FCancel.Parent:=FFooter; FCancel.Name:='CancelSending'; FCancel.Caption:='Отмена';
  FCancel.Cancel:=True; FCancel.ModalResult:=mrCancel;
  FTimer:=TTimer.Create(Self); FTimer.Enabled:=False; FTimer.Interval:=150; FTimer.OnTimer:=Tick;
  FToolGuide:=TContextToolGuide.CreateForTool(Self,FContent,'book-export','Как сохранить копии книг',
    'Выберите папку и формат копий.',
    '1. Выберите формат для читалки. Исходные книги останутся на месте.'+sLineBreak+
    '2. «Оценить размер» проверит параметры без записи. Итоговый размер может отличаться от оценки.'+sLineBreak+
    '3. В «Имена и папки» проверьте имя будущего файла и выберите, что делать, если оно уже занято.',
    HELP_BOOK_EXPORT,'');
  FToolGuide.Name:='BookExportContextGuide';
  OnResize:=Reflow; OnAfterMonitorDpiChanged:=MonitorDpiChanged; OnCloseQuery:=QueryClose;
  FInitializing:=False; SetBooks(nil); ApplyMHLControlTheme(Self); Changed(FFormat);
end;

procedure TBookSendOptionsForm.DoShow;
begin
  inherited;
  FToolGuide.FirstUse;
end;

procedure TBookSendOptionsForm.DoHide;
begin
  if Assigned(FToolGuide) then FToolGuide.Hide;
  inherited;
end;

destructor TBookSendOptionsForm.Destroy;
begin
  FTimer.Enabled:=False;
  if Assigned(FEstimate) then begin FEstimate.Terminate; FEstimate.Free; end;
  inherited;
end;

procedure TBookSendOptionsForm.ScaleForPPI(NewPPI: Integer);
begin
  inherited;
  Reflow(nil);
end;

procedure TBookSendOptionsForm.MonitorDpiChanged(Sender: TObject; OldDPI, NewDPI: Integer);
begin
  Reflow(Sender);
end;

procedure TBookSendOptionsForm.LayoutFooter;
var Margin, Gap, Top, ActionTop, ButtonHeight, ViewWidth, ConfigureWidth, SendWidth,
  CancelWidth, SendLeft, CancelLeft: Integer;
  function S(Value: Integer): Integer;
  begin Result:=MulDiv(Value,PixelsPerInch,96); end;
  function MeasureButton(Button: TButton; MinWidth: Integer): Integer;
  begin
    Canvas.Font.Assign(Button.Font);
    ButtonHeight:=Max(ButtonHeight,Canvas.TextHeight('Mg')+S(12));
    Result:=Max(S(MinWidth),Canvas.TextWidth(Button.Caption)+S(24));
  end;
begin
  Margin:=S(20); Gap:=S(10); Top:=S(13); ActionTop:=Top;
  ButtonHeight:=S(30);
  ViewWidth:=MeasureButton(FView,70);
  ConfigureWidth:=MeasureButton(FConfigureConverters,164);
  SendWidth:=MeasureButton(FSend,120);
  CancelWidth:=MeasureButton(FCancel,120);
  CancelLeft:=FFooter.ClientWidth-Margin-CancelWidth;
  SendLeft:=CancelLeft-Gap-SendWidth;
  if Margin+ViewWidth+Gap+ConfigureWidth+Gap>SendLeft then
    Inc(ActionTop,ButtonHeight+Gap);
  FFooter.Height:=ActionTop+ButtonHeight+Top;
  FView.SetBounds(Margin,Top,ViewWidth,ButtonHeight);
  FConfigureConverters.SetBounds(Margin+ViewWidth+Gap,Top,ConfigureWidth,ButtonHeight);
  FSend.SetBounds(SendLeft,ActionTop,SendWidth,ButtonHeight);
  FCancel.SetBounds(CancelLeft,ActionTop,CancelWidth,ButtonHeight);
end;

procedure TBookSendOptionsForm.SetBooks(const Books: TArray<TBookRecord>);
var Extensions: TArray<string>; PendingSources: TArray<Boolean>;
begin
  FBooks:=Copy(Books); FPreviewIndex:=0; SetLength(Extensions,Length(Books));
  var Seconds:=Int64(Length(Books))*10;
  if Seconds<60 then FEstimateTime:=Format('до %d с',[Seconds])
  else if Seconds mod 60=0 then FEstimateTime:=Format('до %d мин',[Seconds div 60])
  else FEstimateTime:=Format('до %d мин %d с',[Seconds div 60,Seconds mod 60]);
  FCalculate.Hint:='Оценка может занять '+FEstimateTime;
  if Length(Books)>1 then FCalculate.Hint:=FCalculate.Hint+' · до 10 с на книгу';
  FCalculate.ShowHint:=Length(Books)>0;
  SetLength(PendingSources,Length(Books));
  for var I:=0 to High(Books) do
  begin
    try
      Extensions[I]:=BookSaveKnownExtension(Books[I]);
      if (Books[I].FileName<>'') and not IsBasicConversionSource(Extensions[I]) then
        PendingSources[I]:=(Books[I].GetBookFormat in [bfFb2Archive,bfRawArchive,bfFbd]) or
          IsReaderContainer('book'+Extensions[I]);
    except Extensions[I]:=LowerCase(Books[I].FileExt); end;
  end;
  FFormat.ItemIndex:=-1;
  FChoices:=BookSaveChoices(Extensions,True,PendingSources);
  FPrimaryChoiceCount:=0;
  for var Item in FChoices do
    if not (Item.Mode in BOOK_SAVE_ADVANCED_MODES) then Inc(FPrimaryChoiceCount);
  FList.Items.Count:=Length(FBooks); RefreshFormats(nil);
end;

procedure TBookSendOptionsForm.ResetEstimates;
begin
  if Choice.ExternalConverter.ID='' then
    FInitialItems:=KnownBookSaveEstimates(FBooks,Choice,FGrayscale.Checked)
  else
  begin
    FInitialItems:=nil;
    SetLength(FInitialItems,Length(FBooks));
    for var I:=0 to High(FInitialItems) do
      FInitialItems[I].TargetExtension:=Choice.ExternalConverter.OutputExtension;
  end;
  FItems:=FInitialItems;
end;

procedure TBookSendOptionsForm.RefreshFormats(Sender: TObject);
var Previous, Option: TBookSaveChoice; Selected: Integer; WasInitializing, SameChoice: Boolean;
begin
  if FInitializing and Assigned(Sender) then Exit;
  Previous:=Choice; Selected:=-1;
  WasInitializing:=FInitializing; FInitializing:=True;
  FFormat.Items.BeginUpdate;
  try
    FFormat.Items.Clear;
    FFormatChoices:=nil;
    for var Item in FChoices do
    begin
      SameChoice:=(Item.Mode=Previous.Mode) and (Item.KeepOriginal=Previous.KeepOriginal) and
        (Item.KeepFB2EPUB=Previous.KeepFB2EPUB) and (Previous.Caption<>'') and (Previous.ExternalConverter.ID='');
      if (Item.Mode in BOOK_SAVE_ADVANCED_MODES) and not (FMoreFormats.Checked or SameChoice) then Continue;
      if SameChoice then Selected:=Length(FFormatChoices);
      FFormatChoices:=FFormatChoices+[Item];
      FFormat.Items.Add(Item.Caption);
    end;
    for var Profile in FExternalConverters do
    begin
      Option:=Default(TBookSaveChoice); Option.ExternalConverter:=Profile;
      Option.Caption:='Через '+Profile.Name+' · '+UpperCase(Profile.OutputExtension.TrimLeft(['.']));
      if Profile.ID=Previous.ExternalConverter.ID then Selected:=Length(FFormatChoices);
      FFormatChoices:=FFormatChoices+[Option]; FFormat.Items.Add(Option.Caption);
    end;
    FFormat.ItemIndex:=Max(0,Selected);
  finally FFormat.Items.EndUpdate; FInitializing:=WasInitializing; end;
  if Selected<0 then Changed(FFormat) else if not FInitializing then Reflow(nil);
end;

procedure TBookSendOptionsForm.ConfigureConverters(Sender: TObject);
var SelectedID: string;
begin
  if Assigned(FEstimate) then Exit;
  SelectedID:=Choice.ExternalConverter.ID;
  try
    if not EditExternalBookConverters(Self,Settings.DataPath+ExternalConvertersFileName,FExternalConverters,SelectedID) then Exit;
    RefreshFormats(nil);
    for var I:=0 to High(FFormatChoices) do
      if (SelectedID<>'') and (FFormatChoices[I].ExternalConverter.ID=SelectedID) then
      begin FFormat.ItemIndex:=I; Break; end;
    Changed(FFormat);
  except on E: Exception do MessageDlg(E.Message,mtError,[mbOK],0); end;
end;

function TBookSendOptionsForm.Choice: TBookSaveChoice;
begin
  if (FFormat.ItemIndex>=0) and (FFormat.ItemIndex<Length(FFormatChoices)) then Result:=FFormatChoices[FFormat.ItemIndex]
  else Result:=Default(TBookSaveChoice);
end;

procedure TBookSendOptionsForm.Browse(Sender: TObject);
var Folder: string; Item: IShellItem;
begin
  Folder:=FDestination.Text;
  if not GetFolderShellItem(Handle,'Куда сохранить книги',Folder,Item) then Exit;
  FDestination.Text:=Folder; FShellItem:=Item; FDestination.Hint:=Folder; Changed(FDestination);
end;

procedure TBookSendOptionsForm.DestinationChanged(Sender: TObject);
begin
  // A manually edited path must not retain the Shell item of a previously
  // selected device. Send resolves a new device path after validation.
  FDestination.Hint:=FDestination.Text;
  if FInitializing then Exit;
  FShellItem:=nil; UpdatePreview; Reflow(nil);
end;

procedure TBookSendOptionsForm.ToggleMaskHelp(Sender: TObject);
begin
  FShowMaskHelp:=not FShowMaskHelp;
  if FShowMaskHelp then FMaskHelpToggle.Caption:='О маске ▴'
  else FMaskHelpToggle.Caption:='О маске ▾';
  Changed(Sender);
end;

procedure TBookSendOptionsForm.ShowViewMenu(Sender: TObject);
begin
  var Point:=FView.ClientToScreen(System.Types.Point(0,FView.Height));
  FViewMenu.Popup(Point.X,Point.Y);
end;

procedure TBookSendOptionsForm.ChangeView(Sender: TObject);
begin
  if not (Sender is TMenuItem) then Exit;
  FLayout:=EnsureRange(TMenuItem(Sender).Tag,0,2);
  for var Item in FViewMenu.Items do Item.Checked:=Item.Tag=FLayout;
  Settings.SaveAsLayout:=FLayout; Settings.SaveSettings;
  Reflow(nil);
end;

procedure TBookSendOptionsForm.ToggleNames(Sender: TObject);
begin
  FNamesExpanded:=not FNamesExpanded;
  if FNamesExpanded then FNamesToggle.Caption:='Имена и папки ▴'
  else FNamesToggle.Caption:='Имена и папки ▾';
  Reflow(nil);
end;

procedure TBookSendOptionsForm.ChangeTab(Sender: TObject);
begin
  Reflow(nil);
end;

function TBookSendOptionsForm.HasScanConversion: Boolean;
begin
  Result:=False;
  for var Item in FItems do
    if BookSaveIsScanSource(Item.SourceExtension) and not SameText(Item.SourceExtension,Item.TargetExtension) and
      ((Item.TargetExtension='.fb2') or (Item.TargetExtension='.epub') or
       (Item.TargetExtension='.mobi') or (Item.TargetExtension='.azw3') or
       (Choice.Mode in BOOK_SAVE_ADVANCED_MODES)) then Exit(True);
end;

procedure TBookSendOptionsForm.EstimateSize(const Item: TBookSaveEstimateItem; Quality: Integer; out Bytes, Margin: Int64);
var Layout: Integer;
begin
  Layout:=0;
  if Item.Options.ScanPages and FScans.Enabled then
    case FScans.ItemIndex of 1: Layout:=2; 2: Layout:=1; end;
  if BookSaveZipsTarget(Item.TargetExtension,Choice.Mode) then
  begin Bytes:=Item.Options.ZipOutputBytes[Layout,Quality]; Margin:=Item.Options.ZipMarginBytes[Layout,Quality]; end
  else begin Bytes:=Item.Options.OutputBytes[Layout,Quality]; Margin:=Item.Options.MarginBytes[Layout,Quality]; end;
end;

procedure TBookSendOptionsForm.UpdateSummary;
var Text, Selected: string; Total, TotalMargin, Bytes, Margin: Int64; Unknown, Large: Integer;
  HasRange: Boolean;
begin
  if Choice.ExternalConverter.ID<>'' then
  begin
    FSummary.Caption:='Размер станет известен после преобразования.';
    FSummary.Hint:=''; FSummary.ShowHint:=False;
    FList.Invalidate;
    Exit;
  end;
  Text:=''; Selected:=''; HasRange:=False;
  for var Q:=0 to High(BOOK_IMAGE_PROFILES) do
  begin
    if (Q=BOOK_QUALITY_NONE) and not BookSaveSupportsNoImages(Choice.Mode) then Continue;
    Total:=0; TotalMargin:=0; Unknown:=0; Large:=0;
    for var Item in FItems do
    begin
      EstimateSize(Item,Q,Bytes,Margin);
      if Bytes>0 then
      begin Inc(Total,Bytes); Inc(TotalMargin,Margin); if Bytes>20*1024*1024 then Inc(Large); end
      else Inc(Unknown);
    end;
    var Start:=Length(Text)+1;
    if Q>0 then begin Text:=Text+sLineBreak; Start:=Length(Text)+1; end;
    Text:=Text+BOOK_IMAGE_PROFILE_CAPTIONS[Q]+': ';
    if Length(FItems)=0 then Text:=Text+'нет оценки'
    else if Unknown=Length(FItems) then Text:=Text+'не рассчитано'
    else
    begin
      Text:=Text+BookEstimateValueText(Total,TotalMargin,True);
      if Unknown>0 then Text:=Text+Format(' + ещё %d без оценки',[Unknown]);
      HasRange:=HasRange or (TotalMargin>0);
    end;
    if Large>0 then Text:=Text+Format(' · крупнее 20 МБ: %d',[Large]);
    if Q=Max(0,FImages.ItemIndex) then Selected:=Copy(Text,Start,MaxInt);
  end;
  if HasRange then
    Text:=Text+sLineBreak+'Проценты показывают расчётный разброс по выборке сканов. Итоговый размер может выйти за диапазон.';
  // Show all modes after estimation and the selected mode before it.
  FSummary.Hint:=Text; FSummary.ShowHint:=True;
  if FHasEstimateAttempt then FSummary.Caption:=Text else FSummary.Caption:=Selected;
  FStatus.Visible:=Trim(FStatus.Caption)<>'';
  FReport.Visible:=FHasEstimateAttempt;
  FList.Invalidate;
end;

procedure TBookSendOptionsForm.UpdatePreview;
var Templater: TTemplater; Book: TBookRecord; Ext, FileName, RelativeFolder, RelativeName, Prefix: string;
begin
  Inc(FPreviewRevision);
  FPreview.Hint:='';
  Templater:=TTemplater.Create;
  try
    Templater.Context:=FTemplateContext;
    if (Trim(FNameMask.Text)='') or (Templater.SetTemplate(FNameMask.Text,TpFile)<>ErFine) then
    begin FPreview.Caption:=rstrSaveNameMaskHint; Exit; end;
    Book:=Default(TBookRecord); Book.Title:='Название книги';
    if Length(FBooks)>0 then Book:=FBooks[FPreviewIndex];
    FileName:=Trim(Templater.ParseString(Book,TpFile));
    RelativeFolder:='';
    if FSubfolders.Checked then
    begin
      if (Trim(FFolderMask.Text)='') or not IsValidBookSaveFolderTemplate(FFolderMask.Text) or
        (Templater.SetTemplate(FFolderMask.Text,TpPath)<>ErFine) then
      begin FPreview.Caption:=rstrSaveFolderMaskHint; Exit; end;
      RelativeFolder:=BookSaveRelativeFolder(Templater.ParseString(Book,TpPath));
    end;
    // Typing a path/mask reuses the resolved snapshot rather than opening the
    // source book again on every keystroke (possibly on a network share).
    Ext:='';
    if FPreviewIndex<Length(FItems) then Ext:=FItems[FPreviewIndex].TargetExtension;
    if Choice.ExternalConverter.ID<>'' then Ext:=Choice.ExternalConverter.OutputExtension
    else if Ext='' then Ext:=BookSaveTargetExtension(Book.FileExt,Choice.Mode,Choice.KeepOriginal,Choice.KeepFB2EPUB);
    if (Choice.ExternalConverter.ID='') and BookSaveZipsTarget(Ext,Choice.Mode) then Ext:=Ext+'.zip';
    FileName:=BookOutputName(FileName,Ext,Book.BookKey.BookID);
    if FileName='' then FPreview.Caption:='Маска даёт пустое имя для этой книги. Добавьте %t или %id.'
    else
    begin
      Prefix:='Сохранить как: ';
      if Length(FBooks)>1 then Prefix:=Format('Сохранить как (%d из %d): ',[FPreviewIndex+1,Length(FBooks)]);
      RelativeName:=TPath.Combine(RelativeFolder,FileName+Ext);
      FPreview.Caption:=Prefix+RelativeName;
      if ShellDestination or IsBookSaveDestination(FDestination.Text) then
        FPreview.Hint:=IncludeTrailingPathDelimiter(FDestination.Text)+RelativeName
      else FPreview.Hint:='Выберите папку или введите полный путь к ней.';
    end;
  finally Templater.Free; end;
end;

procedure TBookSendOptionsForm.Changed(Sender: TObject);
var CanProcess, Opaque, External: Boolean; Bytes, Margin: Int64;
begin
  if FInitializing then Exit;
  // When an extra format is selected, collapsing the list keeps it visible
  // until the user explicitly selects another format.
  External:=Choice.ExternalConverter.ID<>'';
  if (Sender=FFormat) and not External and not FMoreFormats.Checked and
    (Length(FFormatChoices)>FPrimaryChoiceCount+Length(FExternalConverters)) and
    not (Choice.Mode in BOOK_SAVE_ADVANCED_MODES) then RefreshFormats(nil);
  if (Sender=FFormat) or (Sender=FGrayscale) or (Sender=FRestoreDamaged) or
    (Sender=FFillCatalogueMetadata) then
  begin
    ResetEstimates; FRequiredComponent:='';
    FCalculate.Caption:='Оценить размер'; FHasEstimateAttempt:=False;
    FStatus.Caption:='';
  end;
  if BookSaveSupportsNoImages(Choice.Mode) then
  begin
    if FImages.Items.Count=BOOK_QUALITY_NONE then FImages.Items.Add(BOOK_IMAGE_PROFILE_CAPTIONS[BOOK_QUALITY_NONE]);
  end
  else if FImages.Items.Count=Length(BOOK_IMAGE_PROFILES) then
  begin
    if FImages.ItemIndex=BOOK_QUALITY_NONE then FImages.ItemIndex:=0;
    FImages.Items.Delete(BOOK_QUALITY_NONE);
  end;
  CanProcess:=Length(FBooks)=0; Opaque:=False;
  for var Item in FItems do
    if Item.ImagesUnchanged then Opaque:=True else CanProcess:=True;
  CanProcess:=CanProcess and not External;
  FImages.Enabled:=CanProcess;
  if not CanProcess then FImages.ItemIndex:=0;
  FGrayscale.Enabled:=CanProcess and (FImages.ItemIndex<>BOOK_QUALITY_NONE) and not Assigned(FEstimate);
  FFillCatalogueMetadata.Enabled:=CanFillCatalogueMetadata and not Assigned(FEstimate);
  FRestoreDamaged.Enabled:=not Assigned(FEstimate);
  FScans.Enabled:=not External and HasScanConversion;
  FScanLabel.Visible:=FScans.Enabled; FScans.Visible:=FScans.Enabled;
  FExcept.Enabled:=FScans.Enabled and (FScans.ItemIndex>0);
  FExceptLabel.Visible:=FExcept.Enabled; FExcept.Visible:=FExcept.Enabled;
  FNote.Caption:='Сохраняются копии. Исходные книги не меняются.';
  if (FImages.ItemIndex=0) and not Choice.KeepOriginal and (Choice.Mode<>emTxt) then
    FNote.Caption:=FNote.Caption+' При преобразовании формат и метаданные изображений могут измениться.';
  case Choice.Mode of
    emEpub, emEpub2, emEpub3:
      FNote.Caption:=FNote.Caption+' Для отправки EPUB используйте Send to Kindle, если сервис доступен на вашем Kindle.';
    emAZW3:
      FNote.Caption:=FNote.Caption+' Для переноса AZW3 по USB Kindle должен поддерживать формат KF8.';
    emMobi:
      FNote.Caption:=FNote.Caption+' Выбирайте MOBI для Kindle, которые не поддерживают AZW3.';
    emKfx:
      FNote.Caption:=FNote.Caption+' Для KFX нужна обложка. Совместимость зависит от модели и прошивки Kindle.';
  end;
  if (Choice.Mode=emTxt) and not Choice.KeepOriginal then
    FNote.Caption:=FNote.Caption+' TXT сохраняет текст без иллюстраций и оформления.';
  if Opaque and ((FImages.ItemIndex>0) or FGrayscale.Checked) then
    FNote.Caption:=FNote.Caption+' Исходные форматы без преобразования сохранят свои изображения.';
  if FImages.ItemIndex=BOOK_QUALITY_NONE then FNote.Caption:=FNote.Caption+' Вместо иллюстраций — подпись. Для сканов режим недоступен.';
  if FExcept.Enabled and (Trim(FExcept.Text)<>'') then
    FNote.Caption:=FNote.Caption+' Оценка размера не учитывает исключения разворотов.';
  var Large:=0;
  for var Item in FItems do
  begin
    EstimateSize(Item,Max(0,FImages.ItemIndex),Bytes,Margin);
    if Bytes>20*1024*1024 then Inc(Large);
  end;
  if Large>0 then FNote.Caption:=FNote.Caption+' Крупные файлы можно уменьшить выбором другого режима изображений.';
  if External then FNote.Caption:='Настройки изображений, восстановление и перенос сведений зависят от внешнего конвертера.';
  FFolderMask.Enabled:=FSubfolders.Checked;
  FFolderMask.Visible:=FSubfolders.Checked;
  FMaskHelp.Visible:=FShowMaskHelp;
  FFolderHelp.Visible:=FShowMaskHelp and FSubfolders.Checked;
  UpdateSummary; UpdatePreview; Reflow(nil);
end;

function TBookSendOptionsForm.DisplayTitle(BookIndex: Integer): string;
begin
  if FSingleBookTitle<>'' then Result:=FSingleBookTitle
  else Result:=FBooks[BookIndex].Title;
end;

function TBookSendOptionsForm.CanFillCatalogueMetadata: Boolean;
begin
  Result:=False;
  if not FHasCatalogue or (Choice.ExternalConverter.ID<>'') then Exit;
  var Selected:=Choice;
  for var Item in FInitialItems do
    if BookSaveCanFillCatalogueMetadata(Item.SourceExtension,Selected) then Exit(True);
end;

procedure TBookSendOptionsForm.ListData(Sender: TObject; Item: TListItem);
var Bytes, Margin: Int64;
begin
  if (Item.Index<0) or (Item.Index>=Length(FItems)) then Exit;
  var Entry:=FItems[Item.Index]; Item.Caption:=DisplayTitle(Item.Index); Item.SubItems.Clear;
  var Ext:=BookSaveTargetLabel(Entry.TargetExtension,Choice.Mode);
  Item.SubItems.Add(Ext);
  EstimateSize(Entry,Max(0,FImages.ItemIndex),Bytes,Margin);
  if Bytes>0 then Item.SubItems.Add(BookEstimateValueText(Bytes,Margin))
  else if Entry.ErrorText<>'' then Item.SubItems.Add('Нет оценки')
  else Item.SubItems.Add('Не рассчитано');
  Item.SubItems.Add(BookEstimateResultText(Entry,Bytes).Replace(#13,' ').Replace(#10,' '));
end;

procedure TBookSendOptionsForm.ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
var Bytes, Margin: Int64;
begin
  if (Item.Index<0) or (Item.Index>=Length(FItems)) then Exit;
  var Entry:=FItems[Item.Index];
  InfoTip:=DisplayTitle(Item.Index);
  EstimateSize(Entry,Max(0,FImages.ItemIndex),Bytes,Margin);
  if (Bytes>0) and (Margin>0) then
    InfoTip:=InfoTip+sLineBreak+BookEstimateValueText(Bytes,Margin,True);
  if Entry.ErrorText<>'' then InfoTip:=InfoTip+sLineBreak+Entry.ErrorText;
  if Entry.PartialExportDetails<>'' then InfoTip:=InfoTip+sLineBreak+Entry.PartialExportDetails;
end;

procedure TBookSendOptionsForm.SelectPreviewBook(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FInitializing or not Selected or not Assigned(Item) then Exit;
  if (Item.Index<0) or (Item.Index>=Length(FBooks)) then Exit;
  FPreviewIndex:=Item.Index; UpdatePreview; Reflow(nil);
end;

procedure TBookSendOptionsForm.ShowEstimateReport(Sender: TObject);
var Dialog: TBookEstimateReportForm; Layout: Integer;
begin
  if not FHasEstimateAttempt then Exit;
  Layout:=0;
  if FScans.Enabled then case FScans.ItemIndex of 1: Layout:=2; 2: Layout:=1; end;
  Dialog:=TBookEstimateReportForm.CreateReport(Self,
    BookEstimateReport(FBooks,FItems,Choice,FImages.ItemIndex,Layout,FStatus.Caption));
  try Dialog.ShowModal; finally Dialog.Free; end;
end;

procedure TBookSendOptionsForm.Calculate(Sender: TObject);
begin
  if Choice.ExternalConverter.ID<>'' then Exit;
  if FRequiredComponent<>'' then begin ModalResult:=mrRetry; Exit; end;
  if Assigned(FEstimate) then
  begin FEstimate.Terminate; FStatus.Caption:='Останавливаем оценку…'; Exit; end;
  if Length(FBooks)=0 then
  begin FStatus.Caption:='Список книг для оценки не передан.'; FStatus.Visible:=True; Reflow(nil); Exit; end;
  if not CheckOutputRuntime then Exit;
  FRevision:=-1;
  FEstimate:=TBookSendEstimateThread.Create(FBooks,Choice,Settings.AppPath,Settings.TempPath,
    FGrayscale.Checked,9500,FInitialItems,not FRestoreDamaged.Checked,
    FFillCatalogueMetadata.Enabled and FFillCatalogueMetadata.Checked);
  FHasEstimateAttempt:=True;
  FFormat.Enabled:=False; FMoreFormats.Enabled:=False; FConfigureConverters.Enabled:=False;
  FGrayscale.Enabled:=False; FSend.Enabled:=False; FCalculate.Caption:='Остановить';
  FRestoreDamaged.Enabled:=False;
  FFillCatalogueMetadata.Enabled:=False;
  FStatus.Caption:='Рассчитываем размер · '+FEstimateTime;
  FTimer.Enabled:=True; FEstimate.Start; UpdateSummary; Reflow(nil);
end;

procedure TBookSendOptionsForm.Tick(Sender: TObject);
var Items: TBookSaveEstimateItems; Status: string; Complete: Boolean; ChangedSnapshot: Boolean;
begin
  if not Assigned(FEstimate) then Exit;
  ChangedSnapshot:=FEstimate.Poll(FRevision,Items,Status,Complete);
  if ChangedSnapshot then
  begin
    FItems:=Items; FStatus.Caption:=Status;
    if not Complete then FStatus.Caption:=Status+' · '+FEstimateTime+' на весь расчёт';
    UpdateSummary; Reflow(nil);
  end;
  if not Complete then Exit;
  FTimer.Enabled:=False;
  if FEstimate.FatalException is Exception then FStatus.Caption:='Оценка остановлена: '+Exception(FEstimate.FatalException).Message
  else if Status.StartsWith('Оценка остановлена') then FStatus.Caption:=Status
  else
  begin
    var Errors:=0; var Incomplete:=0; var Limited:=False; var MeasuredScans:=False; var Distributed:=False;
    for var Item in FItems do
    begin
      if Item.ErrorText<>'' then Inc(Errors);
      if not Item.Completed and (Item.ErrorText='') then Inc(Incomplete);
      if (FRequiredComponent='') and (Item.RequiredComponent<>'') then FRequiredComponent:=Item.RequiredComponent;
      Limited:=Limited or Item.Options.FirstSamples;
      MeasuredScans:=MeasuredScans or Item.Options.AllScanPages;
      Distributed:=Distributed or Item.Options.DistributedSamples;
    end;
    if Errors>0 then FStatus.Caption:=Format('Ошибки оценки: %d из %d книг. Причины указаны в таблице и в результатах оценки.',[Errors,Length(FBooks)])
    else if Incomplete>0 then
    begin
      if Incomplete=Length(FBooks) then FStatus.Caption:='Оценка размера не завершена. Причины указаны в таблице.'
      else FStatus.Caption:=Format('Оценка размера не завершена для %d из %d книг.',[Incomplete,Length(FBooks)]);
    end
    else if Limited then FStatus.Caption:='Для длинных сканов проверены первые страницы. Предел погрешности неизвестен.'
    else if Choice.Mode in BOOK_SAVE_ADVANCED_MODES then
      FStatus.Caption:='Пробные копии проверены. Итоговый размер может немного отличаться.'
    else if Distributed then FStatus.Caption:='Размер сканов оценён по выборке страниц.'
    else if MeasuredScans then FStatus.Caption:='Размер сканов оценён по всем страницам. Итоговый размер может немного отличаться.'
    else FStatus.Caption:='Оценка размера готова. Итоговый размер может отличаться.';
  end;
  FreeAndNil(FEstimate); FFormat.Enabled:=True; FMoreFormats.Enabled:=True; FConfigureConverters.Enabled:=True;
  FSend.Enabled:=True; FCalculate.Caption:='Оценить размер';
  if FRequiredComponent<>'' then
    if Length(BookSaveMissingComponents(FItems))>1 then FCalculate.Caption:='Установить модули…'
    else FCalculate.Caption:='Установить модуль…';
  if FClosing then ModalResult:=mrCancel else Changed(FImages);
end;

procedure TBookSendOptionsForm.QueryClose(Sender: TObject; var CanClose: Boolean);
begin
  CanClose:=not Assigned(FEstimate);
  if not CanClose then begin FClosing:=True; FEstimate.Terminate; FStatus.Caption:='Останавливаем оценку и удаляем временные данные…'; end;
end;

procedure TBookSendOptionsForm.Reflow(Sender: TObject);
var X, Y, W, TotalWidth, StartY, LeftBottom, RightX, RightWidth,
  Margin, Gap, SavedScroll, RowHeight, CheckWidth: Integer;
  ShowReasons, ShowSettings, ShowResults, ShowNames, Columns, External: Boolean;
  function S(Value: Integer): Integer;
  begin Result:=MulDiv(Value,PixelsPerInch,96); end;
  procedure Place(Control: TControl; Height: Integer);
  begin
    if not Control.Visible then Exit;
    Control.SetBounds(X,Y,W,Height); Inc(Y,Height+Gap);
  end;
  procedure Text(Control: TLabel);
  var Bounds: TRect;
  begin
    if not Control.Visible then Exit;
    Canvas.Font.Assign(Control.Font); Bounds:=Rect(0,0,W,0);
    DrawText(Canvas.Handle,PChar(Control.Caption),Length(Control.Caption),Bounds,DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Place(Control,Max(S(18),Bounds.Height+S(2)));
  end;
  procedure Dropdown(Control: TComboBox);
  var FullWidth: Integer;
  begin
    Canvas.Font.Assign(Control.Font); FullWidth:=Control.Width;
    for var Caption in Control.Items do FullWidth:=Max(FullWidth,Canvas.TextWidth(Caption)+S(36));
    Control.Perform(CB_SETDROPPEDWIDTH,Min(FullWidth,Monitor.WorkareaRect.Width-S(24)),0);
    if Control.ItemIndex>=0 then Control.Hint:=Control.Items[Control.ItemIndex];
    Control.ShowHint:=True;
  end;
  procedure Names;
  begin
    if FNamesToggle.Visible then
    begin FNamesToggle.SetBounds(X,Y,Min(W,S(180)),S(26)); Inc(Y,S(26)+Gap); end;
    if ShowNames then
    begin
      FMaskLabel.SetBounds(X,Y,W-S(100),RowHeight);
      FMaskHelpToggle.SetBounds(X+W-S(96),Y,S(96),RowHeight); Inc(Y,RowHeight+S(4));
      Place(FNameMask,RowHeight); Text(FMaskHelp);
      Place(FSubfolders,S(24)); Place(FFolderMask,RowHeight); Text(FFolderHelp);
      Text(FCollisionLabel); Place(FCollision,RowHeight);
      Dropdown(FCollision);
    end;
    Text(FPreview);
  end;
  procedure Results(Height: Integer);
  begin
    Text(FSummary); Text(FStatus);
    if FReport.Visible then Place(FReport,RowHeight);
    if FList.Visible then
    begin
      Place(FList,Max(S(72),Height-Y));
      FList.Columns[1].Width:=S(76); FList.Columns[2].Width:=S(86);
      if ShowReasons then
      begin
        FList.Columns[0].Width:=Max(S(140),W div 3);
        FList.Columns[3].Width:=Max(S(170),W-FList.Columns[0].Width-S(186));
      end
      else begin FList.Columns[0].Width:=Max(S(140),W-S(186)); FList.Columns[3].Width:=0; end;
    end;
  end;
begin
  if FInitializing or FReflowing or not Assigned(FContent) or not Assigned(FPreview) then Exit;
  FReflowing:=True; SavedScroll:=FContent.VertScrollBar.Position;
  try
    LayoutFooter;
    External:=Choice.ExternalConverter.ID<>'';
    ShowReasons:=FHasEstimateAttempt;
    for var Item in FItems do if Item.ErrorText<>'' then ShowReasons:=True;
    FContent.VertScrollBar.Position:=0; Margin:=S(20); Gap:=S(7);
    Canvas.Font.Assign(Font); RowHeight:=Max(S(28),Canvas.TextHeight('Mg')+S(10));
    for var Pass:=1 to 2 do
    begin
      X:=Margin; Y:=S(16); TotalWidth:=Max(S(300),FContent.ClientWidth-2*Margin); W:=TotalWidth;
      FToolGuide.HelpButton.SetBounds(X+W-RowHeight,Y,RowHeight,RowHeight);
      var IntroTop:=Y;
      Dec(W,RowHeight+Gap); Text(FSourceInfo); Text(FIntro);
      W:=TotalWidth; Y:=Max(Y,IntroTop+RowHeight+Gap);
      FDestination.SetBounds(Margin,Y,W-S(130),RowHeight);
      TControl(FindComponent('BrowseDestination')).SetBounds(Margin+W-S(120),Y,S(120),RowHeight); Inc(Y,RowHeight+S(16));
      FTabs.Visible:=FLayout=2;
      if FTabs.Visible then Place(FTabs,S(32));
      ShowSettings:=(FLayout<>2) or (FTabs.TabIndex=1);
      ShowResults:=(FLayout<>2) or (FTabs.TabIndex=0);
      ShowNames:=ShowSettings and (FNamesExpanded or (FLayout=2));
      Columns:=(FLayout=1) and (TotalWidth>=S(560));
      FFormatLabel.Visible:=ShowSettings; FFormat.Visible:=ShowSettings;
      FMoreFormats.Visible:=ShowSettings and (FPrimaryChoiceCount<Length(FChoices));
      FFillCatalogueMetadata.Visible:=ShowSettings and CanFillCatalogueMetadata;
      FImagesLabel.Visible:=ShowSettings and not External; FImages.Visible:=FImagesLabel.Visible;
      FGrayscale.Visible:=FImagesLabel.Visible; FRestoreDamaged.Visible:=FImagesLabel.Visible;
      FNamesToggle.Visible:=ShowSettings and (FLayout<>2);
      FMaskLabel.Visible:=ShowNames; FMaskHelpToggle.Visible:=ShowNames; FNameMask.Visible:=ShowNames;
      FSubfolders.Visible:=ShowNames;
      FFolderMask.Visible:=ShowNames and FSubfolders.Checked;
      FMaskHelp.Visible:=ShowNames and FShowMaskHelp;
      FFolderHelp.Visible:=ShowNames and FShowMaskHelp and FSubfolders.Checked;
      FCollisionLabel.Visible:=ShowNames; FCollision.Visible:=ShowNames;
      FNote.Visible:=ShowSettings;
      FScanLabel.Visible:=ShowSettings and FScans.Enabled; FScans.Visible:=FScanLabel.Visible;
      FExceptLabel.Visible:=FScanLabel.Visible and FExcept.Enabled; FExcept.Visible:=FExceptLabel.Visible;
      FSummary.Visible:=ShowResults; FStatus.Visible:=Trim(FStatus.Caption)<>'';
      FReport.Visible:=FHasEstimateAttempt;
      FList.Visible:=ShowResults and (Length(FBooks)>0);
      FCalculate.Visible:=not External; FPreview.Visible:=True;
      StartY:=Y; RightX:=0; RightWidth:=0;
      if Columns then
      begin
        W:=Max(S(260),(TotalWidth-S(18))*42 div 100);
        RightX:=X+W+S(18); RightWidth:=TotalWidth-W-S(18);
      end;
      if ShowSettings then
      begin
        if FMoreFormats.Visible then
        begin
          Canvas.Font.Assign(FMoreFormats.Font);
          CheckWidth:=Max(S(118),Canvas.TextWidth(FMoreFormats.Caption)+S(24));
          FFormatLabel.SetBounds(X,Y,W-CheckWidth-Gap,RowHeight);
          FFormatLabel.Layout:=tlCenter;
          FMoreFormats.SetBounds(X+W-CheckWidth,Y,CheckWidth,RowHeight); Inc(Y,RowHeight+Gap);
        end
        else Text(FFormatLabel);
        Place(FFormat,RowHeight);
        Place(FFillCatalogueMetadata,S(24));
        if FRestoreDamaged.Visible then
        begin
          Canvas.Font.Assign(FRestoreDamaged.Font);
          var Bounds:=Rect(0,0,W-S(24),0);
          DrawText(Canvas.Handle,PChar(FRestoreDamaged.Caption),Length(FRestoreDamaged.Caption),
            Bounds,DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
          Place(FRestoreDamaged,Max(S(24),Bounds.Height+S(6)));
        end;
        if FImages.Visible then
        begin
          Canvas.Font.Assign(FGrayscale.Font);
          CheckWidth:=Max(S(125),Canvas.TextWidth(FGrayscale.Caption)+S(24));
          FImagesLabel.SetBounds(X,Y,W-CheckWidth-Gap,RowHeight);
          FImagesLabel.Layout:=tlCenter;
          FGrayscale.SetBounds(X+W-CheckWidth,Y,CheckWidth,RowHeight); Inc(Y,RowHeight+Gap);
          if Columns then Place(FImages,RowHeight)
          else
          begin
            FImages.SetBounds(X,Y,W-S(160),RowHeight);
            FCalculate.SetBounds(X+W-S(150),Y,S(150),RowHeight); Inc(Y,RowHeight+Gap);
          end;
        end;
        Dropdown(FFormat); Dropdown(FImages); Dropdown(FScans);
        Text(FScanLabel); Place(FScans,RowHeight); Text(FExceptLabel); Place(FExcept,RowHeight);
        if Columns or not ShowResults then
        begin Names; Text(FNote); end;
      end;
      if Columns then
      begin
        LeftBottom:=Y; X:=RightX; W:=RightWidth; Y:=StartY;
        Place(FCalculate,RowHeight);
        // The result area shares the sidebar's bottom, including expanded
        // naming fields. Resizing can give it still more useful height.
        Results(Max(LeftBottom,FContent.ClientHeight-S(24)));
        Y:=Max(Y,LeftBottom);
      end
      else if ShowResults then
      begin
        if not ShowSettings then Place(FCalculate,RowHeight);
        if FLayout=2 then Results(Max(Y+S(240),FContent.ClientHeight-S(70)))
        else Results(Y+S(72+26*Min(Length(FBooks),6))+FSummary.Height+FStatus.Height);
        if ShowSettings then begin Names; Text(FNote); end else Text(FPreview);
      end;
      if not ShowResults then
      begin
        Text(FStatus); if FReport.Visible then Place(FReport,RowHeight);
        Dropdown(FCollision);
      end;
      FContent.VertScrollBar.Range:=Y+S(12);
    end;
  finally FContent.VertScrollBar.Position:=SavedScroll; FReflowing:=False; end;
end;

function TBookSendOptionsForm.CheckOutputRuntime: Boolean;
begin
  if Choice.ExternalConverter.ID<>'' then Exit(True);
  if Choice.Mode=emAdvancedPDF then
    for var Book in FBooks do
      if AdvancedWriterComponent(BookSaveKnownExtension(Book),'pdf')='EpubPdfExport' then
        Exit(EnsureEpubPdfRuntime(Self,Settings.TempPath));
  Result:=True;
end;

procedure TBookSendOptionsForm.Send(Sender: TObject);
var Templater: TTemplater;
  procedure FocusOption(Control: TWinControl; Naming: Boolean);
  begin
    if FLayout=2 then FTabs.TabIndex:=1;
    if Naming then
    begin FNamesExpanded:=True; FNamesToggle.Caption:='Имена и папки ▴'; end;
    Reflow(nil); Control.SetFocus;
  end;
begin
  if Assigned(FEstimate) then Exit;
  if (Choice.ExternalConverter.ID<>'') and not FileExists(Choice.ExternalConverter.Executable) then
  begin
    MessageDlg('Программа не найдена. Укажите её новый путь в «Внешние конвертеры…».',mtInformation,[mbOK],0);
    Exit;
  end;
  if Trim(FDestination.Text)='' then begin Browse(nil); if Trim(FDestination.Text)='' then Exit; end;
  if ShellDestination then
  begin
    if not Assigned(FShellItem) and Failed(SHCreateItemFromParsingName(PChar(FDestination.Text),nil,IShellItem,FShellItem)) then
    begin MessageDlg('Устройство недоступно. Подключите его и выберите папку снова.',mtInformation,[mbOK],0); Exit; end;
  end
  else if not IsBookSaveDestination(FDestination.Text) then
  begin MessageDlg('Укажите полный путь к папке или нажмите «Выбрать…».',mtInformation,[mbOK],0); FDestination.SetFocus; Exit; end;
  Templater:=TTemplater.Create;
  try
    Templater.Context:=FTemplateContext;
    if (Trim(FNameMask.Text)='') or (Templater.SetTemplate(FNameMask.Text,TpFile)<>ErFine) then
    begin MessageDlg(rstrSaveNameMaskHint,mtInformation,[mbOK],0); FocusOption(FNameMask,True); Exit; end;
    if FSubfolders.Checked and ((Trim(FFolderMask.Text)='') or
      not IsValidBookSaveFolderTemplate(FFolderMask.Text)) then
    begin MessageDlg(rstrSaveFolderMaskHint,mtInformation,[mbOK],0); FocusOption(FFolderMask,True); Exit; end;
    for var Book in FBooks do
      if (Book.FileName<>'') and (Trim(Templater.ParseString(Book,TpFile))='') then
      begin MessageDlg('Маска даёт пустое имя для книги «'+Book.Title+'». Добавьте %t или %id.',mtInformation,[mbOK],0); Exit; end;
  finally Templater.Free; end;
  if FExcept.Enabled and not IsValidScanPageExclusions(FExcept.Text) then
  begin MessageDlg('Укажите номера сканов, например 1, 98-100.',mtInformation,[mbOK],0); FocusOption(FExcept,False); Exit; end;
  if not CheckOutputRuntime then Exit;
  ModalResult:=mrOk;
end;

function ChooseBookSendOptions(BookCount: Integer; const InitialFolder: string;
  DefaultMode: TExportMode; out Options: TBookSendOptions; AllowScripts: Boolean;
  const Books: TArray<TBookRecord>; InitialOptions: PBookSendOptions;
  const SingleBookTitle, SourceDisplayName: string; HasCatalogue: Boolean;
  TemplateContext: PBookTemplateContext): Boolean;
var Dialog: TBookSendOptionsForm; Selected: TBookSaveChoice; Revision: string;
begin
  Result:=False; Options:=Default(TBookSendOptions);
  // In the standalone reader the main launcher is hidden while the book is
  // modal. Own and center this dialog on the visible book, not that launcher.
  var ParentForm:=Screen.ActiveForm;
  if not Assigned(ParentForm) then ParentForm:=Application.MainForm;
  Dialog:=TBookSendOptionsForm.Create(ParentForm);
  try
    if Assigned(ParentForm) then
    begin
      Dialog.PopupMode:=pmExplicit; Dialog.PopupParent:=ParentForm;
      Dialog.Position:=poOwnerFormCenter;
    end;
    if Length(Books)=1 then
    begin
      Dialog.FSingleBookTitle:=SingleBookTitle;
      if SourceDisplayName<>'' then
      begin
        Dialog.FSourceInfo.Caption:='Исходный файл — '+SourceDisplayName;
        Dialog.FSourceInfo.Visible:=True;
      end;
    end;
    Dialog.FHasCatalogue:=HasCatalogue;
    if Assigned(InitialOptions) then Dialog.FTemplateContext:=InitialOptions.TemplateContext
    else if Assigned(TemplateContext) then Dialog.FTemplateContext:=TemplateContext^;
    try
      Dialog.FExternalConverters:=LoadExternalBookConverters(Settings.DataPath+ExternalConvertersFileName,Revision);
    except
      // The settings button reports malformed profiles without blocking regular Save As.
      Dialog.FExternalConverters:=nil;
    end;
    Dialog.SetBooks(Books); Dialog.Caption:=Format('Сохранить как · книг: %d',[BookCount]);
    if not Assigned(InitialOptions) then
    begin
      Dialog.FFormat.ItemIndex:=BookSaveDefaultChoiceIndex(Dialog.FFormatChoices,
        DefaultMode,Settings.SaveAsKeepSourceFormat);
      Dialog.ResetEstimates;
    end;
    var Folder:=Settings.SyncExportDir; if Folder='' then Folder:=InitialFolder;
    Dialog.FDestination.Text:=Folder; Dialog.FDestination.Hint:=Folder;
    if Assigned(InitialOptions) then
    begin
      // Restoring a scan exclusion or folder edit fires Changed. Until the
      // final format/estimate snapshot is in place it still describes an
      // unchanged PDF/DjVu, which would reset the restored image quality.
      Dialog.FInitializing:=True;
      try
      Dialog.FDestination.Text:=InitialOptions.Folder;
      Dialog.FShellItem:=InitialOptions.ShellItem;
      Dialog.FNameMask.Text:=InitialOptions.FileNameTemplate;
      Dialog.FCollision.ItemIndex:=Ord(InitialOptions.NameCollision);
      Dialog.FSubfolders.Checked:=InitialOptions.FolderTemplate<>'';
      if Dialog.FSubfolders.Checked then Dialog.FFolderMask.Text:=InitialOptions.FolderTemplate;
      var InitialMode:=InitialOptions.Mode;
      // A save resumed after module installation can still reference the old KFX alias.
      if InitialMode=emAzw8 then InitialMode:=emKfx
      else if InitialMode=emEpubZip then InitialMode:=emEpub
      else if InitialOptions.ZipEachBook and (InitialMode=emFB2) then InitialMode:=emFB2Zip;
      if InitialMode in BOOK_SAVE_ADVANCED_MODES then
      begin Dialog.FMoreFormats.Checked:=True; Dialog.RefreshFormats(nil); end;
      var Matched:=False;
      for var I:=0 to High(Dialog.FFormatChoices) do
        if ((InitialOptions.ExternalConverter.ID<>'') and
          (Dialog.FFormatChoices[I].ExternalConverter.ID=InitialOptions.ExternalConverter.ID)) or
          ((InitialOptions.ExternalConverter.ID='') and (Dialog.FFormatChoices[I].ExternalConverter.ID='') and
          (Dialog.FFormatChoices[I].KeepOriginal=InitialOptions.KeepSourceFormat) and
          (Dialog.FFormatChoices[I].KeepFB2EPUB=InitialOptions.KeepFB2EPUB) and
          (Dialog.FFormatChoices[I].Mode=InitialMode)) then
        begin Dialog.FFormat.ItemIndex:=I; Matched:=True; Break; end;
      if (InitialOptions.ExternalConverter.ID<>'') and not Matched then
        MessageDlg('Профиль внешнего конвертера больше недоступен. Выберите способ сохранения.',mtInformation,[mbOK],0);
      if (InitialMode in BOOK_SAVE_ADVANCED_MODES) and not Matched then
      begin
        MessageDlg('Выбранный формат доступен не для всех книг. Выберите другой формат или сохраните книги в исходных форматах.',mtInformation,[mbOK],0);
        Exit;
      end;
      Dialog.FGrayscale.Checked:=InitialOptions.Grayscale;
      Dialog.FRestoreDamaged.Checked:=not InitialOptions.StopOnDamage;
      Dialog.FFillCatalogueMetadata.Checked:=InitialOptions.FillCatalogueMetadata;
      var Parts:=InitialOptions.ImageQuality.Split(['|']);
      if Length(Parts)>0 then for var I:=0 to High(BOOK_IMAGE_PROFILES) do
        if Parts[0]=BOOK_IMAGE_PROFILES[I] then Dialog.FImages.ItemIndex:=I;
      if Length(Parts)>1 then
        if Parts[1]='auto' then Dialog.FScans.ItemIndex:=1
        else if Parts[1]='split' then Dialog.FScans.ItemIndex:=2;
      if (Length(Parts)>2) and Parts[2].StartsWith('except=') then Dialog.FExcept.Text:=Parts[2].Substring(7);
      Dialog.ResetEstimates;
      finally Dialog.FInitializing:=False; end;
    end;
    Dialog.Changed(nil);
    var Answer:=Dialog.ShowModal;
    if not (Answer in [mrOk,mrRetry]) then Exit;
    Options.TemplateContext:=Dialog.FTemplateContext;
    Options.Folder:=Dialog.FDestination.Text; Options.ShellItem:=Dialog.FShellItem;
    Options.UseMTP:=Dialog.ShellDestination; Selected:=Dialog.Choice;
    Options.KeepSourceFormat:=Selected.KeepOriginal; Options.KeepFB2EPUB:=Selected.KeepFB2EPUB;
    Options.ExplicitFormat:=not Selected.KeepOriginal; Options.ScriptIndex:=-1;
    Options.Mode:=Selected.Mode; Options.ZipEachBook:=False;
    Options.ExternalConverter:=Selected.ExternalConverter;
    Options.NameCollision:=TBookNameCollision(Dialog.FCollision.ItemIndex);
    Options.FileNameTemplate:=Dialog.FNameMask.Text;
    if Dialog.FSubfolders.Checked then Options.FolderTemplate:=Dialog.FFolderMask.Text;
    if Answer=mrRetry then
    begin
      Options.RequiredComponent:=Dialog.FRequiredComponent;
      Options.RequiredComponents:=BookSaveMissingComponents(Dialog.FItems);
    end;
    Options.ImageQuality:='original';
    if Dialog.FImages.Enabled then Options.ImageQuality:=BOOK_IMAGE_PROFILES[Dialog.FImages.ItemIndex];
    Options.Grayscale:=Dialog.FGrayscale.Enabled and Dialog.FGrayscale.Checked;
    Options.StopOnDamage:=not Dialog.FRestoreDamaged.Checked;
    Options.FillCatalogueMetadata:=Dialog.CanFillCatalogueMetadata and Dialog.FFillCatalogueMetadata.Checked;
    if Dialog.FScans.Enabled and (Dialog.FScans.ItemIndex>0) and (Dialog.FImages.ItemIndex<>BOOK_QUALITY_NONE) then
    begin
      if Dialog.FScans.ItemIndex=1 then Options.ImageQuality:=Options.ImageQuality+'|auto'
      else Options.ImageQuality:=Options.ImageQuality+'|split';
      if Trim(Dialog.FExcept.Text)<>'' then Options.ImageQuality:=Options.ImageQuality+'|except='+Trim(Dialog.FExcept.Text);
    end;
    Settings.SyncExportDir:=Options.Folder; Settings.FileNameTemplate:=Options.FileNameTemplate;
    Settings.SaveAsUseSubfolders:=Dialog.FSubfolders.Checked;
    Settings.SaveAsNameCollision:=Options.NameCollision;
    Settings.SaveAsFolderTemplate:=Dialog.FFolderMask.Text;
    Settings.FolderTemplate:=Options.FolderTemplate;
    Settings.SaveSettings;
    Result:=Answer=mrOk;
  finally Dialog.Free; end;
end;

end.
