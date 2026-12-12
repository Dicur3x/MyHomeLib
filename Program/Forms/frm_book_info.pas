(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Authors Oleksiy Penkov   oleksiy.penkov@gmail.com
  *         Nick Rymanov     nrymanov@gmail.com
  * Created
  * Description
  *
  * $Id: frm_book_info.pas 1164 2014-05-03 08:47:22Z koreec $
  *
  * History
  * NickR 02.03.2010    Код переформатирован
  *                     Отдельная закладка для свойств файла
  *
  ****************************************************************************** *)

unit frm_book_info;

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
  xmldom,
  XMLIntf,
  msxmldom,
  XMLDoc,
  ExtCtrls,
  StdCtrls,
  ComCtrls,
  unit_Globals,
  Menus,
  ActnList, System.Actions, frm_AuthorInformation, unit_ReviewParser, unit_ContextToolGuide;

type
  TReviewDownloadThread = class;
  TBookTextSource = (btsReviews, btsSiteAnnotation, btsFileAnnotation);
  TDescriptionOrigin = (doSaved, doFile, doSite, doEdited, doEmpty);

  TfrmBookDetails = class(TForm)
    pcBookInfo: TPageControl;
    tsInfo: TTabSheet;
    tsReview: TTabSheet;
    mmShort: TMemo;
    imgCover: TImage;
    pnButtons: TPanel;
    btnClose: TButton;
    btnLoadReview: TButton;
    mmReview: TMemo;
    btnClearReview: TButton;
    pnTitle: TPanel;
    lblAuthors: TLabel;
    lvInfo: TListView;
    lblTitle: TLabel;
    pnReviewButtons: TPanel;
    tsFileInfo: TTabSheet;
    lvFileInfo: TListView;
    pmBookInfo: TPopupMenu;
    alBookInfo: TActionList;
    acCopyValue: TAction;
    miCopyValue: TMenuItem;
    tsAnnotation: TTabSheet;
    mmoAnnotation: TMemo;
    pnAnnotationHeader: TPanel;
    pnAnnotationSources: TPanel;
    lblAnnotationState: TLabel;
    btnAnnotationFile: TButton;
    btnAnnotationSite: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure mmReviewChange(Sender: TObject);
    procedure btnLoadReviewClick(Sender: TObject);
    procedure btnClearReviewClick(Sender: TObject);
    procedure btnAnnotationFileClick(Sender: TObject);
    procedure btnAnnotationSiteClick(Sender: TObject);
    procedure acCopyValueExecute(Sender: TObject);
    procedure acCopyValueUpdate(Sender: TObject);

  private
    FUrl: string;
    FReviewChanged: Boolean;
    FWorker: TReviewDownloadThread;
    FReviewStatus: TLabel;
    FReviewTimer: TTimer;
    FAuthorTab: TTabSheet;
    FAuthorInformation: TAuthorInformationPanel;
    FReviewReadOnly, FAnnotationReadOnly, FHasFileSource, FLocalFileAvailable: Boolean;
    FAnnotationBook: TBookRecord;
    FFileAnnotation: string;
    FFileAnnotationRead, FAutomaticDescription, FPendingReview: Boolean;
    FInitialAnnotation: string;
    FDescriptionOrigin, FInitialDescriptionOrigin: TDescriptionOrigin;
    FDescriptionSelected, FUseFileDescription: Boolean;
    FSaveDescription, FRestoreDescription: TButton;
    FDescriptionGuide: TContextToolGuide;
    FRelinkButton: TButton;
    FRelinkAction: TProc;
    FInfoNotify, FFileNotify: TWndMethod;
    FAttachmentsTab: TTabSheet;
    FAttachmentList: TListBox;
    FOpenAttachment, FShowAttachment: TButton;
    FAttachmentFolder, FAttachmentReader: string;
    procedure LoadCalibreAttachments(const Book: TBookRecord);
    function SelectedAttachment: string;
    procedure SelectAttachment(Sender: TObject);
    procedure OpenAttachment(Sender: TObject);
    procedure ShowAttachmentFolder(Sender: TObject);
    procedure DescriptionTabShown(Sender: TObject);
    procedure DescriptionTabHidden(Sender: TObject);
    procedure RelinkClick(Sender: TObject);
    procedure StartBookTextRequest(Source: TBookTextSource);
    function RequestStatus: TLabel;
    procedure RefreshAnnotationButtons;
    procedure LayoutButtons(Sender: TObject);
    procedure RefreshDescriptionState;
    procedure DescriptionChanged(Sender: TObject);
    procedure RestoreDescription(Sender: TObject);
    procedure SelectFileDescription;
    function GetAnnotationForSave: string;
    function GetAnnotationChanged: Boolean;
    procedure FinishDownload(Sender: TObject);
    procedure ReviewProgress(Sender: TObject);
    procedure PageChanged(Sender: TObject);
    procedure InfoNotify(var Message: TMessage);
    procedure FileNotify(var Message: TMessage);
    function DrawInfoGroup(var Message: TMessage; List: TListView): Boolean;
    function GetReview: string;
    procedure SetReview(const Value: string);
    function GetAnnotation: string;
    procedure SetAnnotation(const Value: string);

  protected
    procedure DoCreate; override;
    procedure DoHide; override;

  public
    destructor Destroy; override;
    property AuthorInformation: TAuthorInformationPanel read FAuthorInformation;
    property AuthorTab: TTabSheet read FAuthorTab;
    property ReviewStatus: TLabel read FReviewStatus;
    property Downloading: TReviewDownloadThread read FWorker;
    procedure AllowOnlineReview(const URL: string);
    procedure Download;
    procedure ConfigureDescription(const Book: TBookRecord; Editable, HasLocalSource: Boolean);
    procedure LoadDescription(const SavedText: string);
    procedure FocusDescription;
    procedure ConfigureRelink(const Action: TProc);

    procedure FillBookInfo(bookInfo: TBookRecord; bookStream: TStream;
      const FileProblem: string = '');

    property Review: string read GetReview write SetReview;
    property Annotation: string read GetAnnotation write SetAnnotation;
    property AnnotationChanged: Boolean read GetAnnotationChanged;
    property AnnotationForSave: string read GetAnnotationForSave;
    property ReviewChanged: Boolean read FReviewChanged write FReviewChanged;
    property URL: string read FUrl write FUrl;
  end;

  TReviewDownloadThread = class(TThread)
  private
    FUrl: string;
    FParser: TReviewParser;
    FBook: TBookRecord;
    FSource: TBookTextSource;
    procedure ReadFileAnnotation;
  protected
    procedure Execute; override;
  public
    Review, Annotation: TStringList;
    ErrorText: string;
    constructor Create(const URL: string; Source: TBookTextSource = btsReviews);
    constructor CreateFromFile(const Book: TBookRecord);
    destructor Destroy; override;
    procedure Cancel;
    property Parser: TReviewParser read FParser;
    property Source: TBookTextSource read FSource;
    function Cancelled: Boolean;
  end;

procedure DownloadReview(Form: TfrmBookDetails; const URL: string);

var
  frmBookDetails: TfrmBookDetails;

implementation

uses
  System.Math,
  Clipbrd,
  FictionBook_21,
  unit_Helpers,
  StrUtils,
  unit_MHLHelpers,
  unit_FB2Utils,
  unit_Localization, Winapi.CommCtrl, unit_MHLTheme, Winapi.ActiveX, System.Win.ComObj,
  unit_PublisherSeriesSource, unit_PackageBookMetadata, unit_FB2PublisherMetadataReader, dm_user,
  System.IOUtils, unit_CalibreLibrary, unit_ReaderFormats, unit_ReaderOffice, unit_ReaderCache,
  unit_ProgramUpdateInstaller, unit_ZipMemberDeletion, unit_Errors;


{$R *.dfm}

procedure TfrmBookDetails.DoCreate;
begin
  inherited;
  Localize(Self);
end;

procedure TfrmBookDetails.FormCreate(Sender: TObject);
begin
  Font.Name := 'Segoe UI'; Font.Size := 9; DoubleBuffered := True;
  BorderStyle := bsSizeable; ClientWidth := 720; ClientHeight := 520;
  Constraints.MinWidth := 640; Constraints.MinHeight := 440;
  FAuthorTab := TTabSheet.Create(Self); FAuthorTab.PageControl := pcBookInfo;
  FAuthorTab.Caption := 'Об авторе';
  FAuthorInformation := TAuthorInformationPanel.Create(Self);
  FAuthorInformation.Parent := FAuthorTab; FAuthorInformation.Align := alClient;
  pcBookInfo.OnChange := PageChanged;
  FReviewStatus := TLabel.Create(Self); FReviewStatus.Parent := tsReview;
  FReviewStatus.AutoSize := False; FReviewStatus.Align := alTop;
  FReviewStatus.WordWrap := True; FReviewStatus.Height := 38;
  FReviewStatus.AlignWithMargins := True; FReviewStatus.Margins.Left := 8;
  FReviewStatus.Caption := 'Сохранённые отзывы. Загрузка с сайта выполняется по кнопке.';
  FReviewTimer := TTimer.Create(Self); FReviewTimer.Enabled := False;
  FReviewTimer.Interval := 200; FReviewTimer.OnTimer := ReviewProgress;
  tsReview.Caption := 'Отзывы';
  lvFileInfo.ShowColumnHeaders := False;
  lvInfo.ShowColumnHeaders := False;
  lvInfo.StyleElements := [seBorder]; lvFileInfo.StyleElements := [seBorder];
  if MHLThemeDark then
  begin ApplyMHLControlTheme(lvInfo); ApplyMHLControlTheme(lvFileInfo); end;
  FInfoNotify := tsInfo.WindowProc; tsInfo.WindowProc := InfoNotify;
  FFileNotify := tsFileInfo.WindowProc; tsFileInfo.WindowProc := FileNotify;
  FReviewChanged := False;
  pnButtons.OnResize:=LayoutButtons;
  mmoAnnotation.OnChange:=DescriptionChanged;
  lblAnnotationState.Caption:='Описание в HomeLibre. Файл книги не меняется.';
  FDescriptionGuide:=TContextToolGuide.CreateForTool(Self,pnAnnotationHeader,'book-description',
    'Где сохраняется описание книги',
    'Правка сохраняется в карточке HomeLibre. Над полем видно, откуда взят текст. Сам файл книги сохраняется без изменений.',
    'Введите своё описание и нажмите «Сохранить». Чтобы снова использовать аннотацию из книги, нажмите «Вернуть описание из файла» и сохраните.'+sLineBreak+sLineBreak+
    '«Отменить правки» возвращает текст, с которым вы открыли карточку. «Отмена» закрывает окно и отбрасывает несохранённые правки описания и отзывов.',
    117,'description');
  FDescriptionGuide.Name:='BookDescriptionContextGuide';
  FDescriptionGuide.HelpButton.SetBounds(pnAnnotationHeader.ClientWidth-ScaleValue(40),
    ScaleValue(8),ScaleValue(28),ScaleValue(28));
  FDescriptionGuide.HelpButton.Hint:='Где сохраняется описание и как отменить правку';
  tsAnnotation.OnShow:=DescriptionTabShown;
  tsAnnotation.OnHide:=DescriptionTabHidden;
end;

procedure TfrmBookDetails.DescriptionTabShown(Sender: TObject);
begin
  FDescriptionGuide.FirstUse;
end;

procedure TfrmBookDetails.DescriptionTabHidden(Sender: TObject);
begin
  FDescriptionGuide.Hide;
end;

procedure TfrmBookDetails.acCopyValueExecute(Sender: TObject);
begin
  if pcBookInfo.ActivePage = tsFileInfo then
  begin
    Assert(Assigned(lvFileInfo.Selected));
    Clipboard.AsText := lvFileInfo.Selected.SubItems[0];
  end
  else if pcBookInfo.ActivePage = tsInfo then
  begin
    Assert(Assigned(lvInfo.Selected));
    Clipboard.AsText := lvInfo.Selected.SubItems[0];
  end;
end;

procedure TfrmBookDetails.acCopyValueUpdate(Sender: TObject);
begin
  if pcBookInfo.ActivePage = tsFileInfo then
  begin
    acCopyValue.Enabled := Assigned(lvFileInfo.Selected);
  end
  else if pcBookInfo.ActivePage = tsInfo then
  begin
    acCopyValue.Enabled := Assigned(lvInfo.Selected);
  end
  else
    acCopyValue.Enabled := False;
end;

procedure TfrmBookDetails.PageChanged(Sender: TObject);
begin
  if pcBookInfo.ActivePage = FAuthorTab then FAuthorInformation.Activate;
end;

destructor TfrmBookDetails.Destroy;
begin
  if Assigned(tsAnnotation) then
  begin
    tsAnnotation.OnShow:=nil;
    tsAnnotation.OnHide:=nil;
  end;
  if Assigned(FReviewTimer) then FReviewTimer.Enabled := False;
  if Assigned(FInfoNotify) then tsInfo.WindowProc := FInfoNotify;
  if Assigned(FFileNotify) then tsFileInfo.WindowProc := FFileNotify;
  // The worker owns its lists and HTTP client; it never retains the form.
  // Detaching the callback makes closing during a request immediate and safe.
  if Assigned(FWorker) then
  begin FWorker.Cancel; FWorker.OnTerminate := nil; FWorker := nil; end;
  inherited;
end;

procedure TfrmBookDetails.AllowOnlineReview(const URL: string);
begin
  FUrl := URL;
  pnReviewButtons.Visible := True;
  btnLoadReview.Enabled := IsLibraryReviewURL(URL);
  RefreshAnnotationButtons;
  if not btnLoadReview.Enabled then
    FReviewStatus.Caption := 'Для этой книги нет адреса отзывов на сайте источника.';
end;

procedure TfrmBookDetails.ConfigureDescription(const Book: TBookRecord; Editable, HasLocalSource: Boolean);
begin
  FAnnotationBook := Book;
  FLocalFileAvailable := HasLocalSource;
  FHasFileSource := HasLocalSource and
    ((Book.GetBookFormat in [bfFb2, bfFb2Archive, bfFbd]) or
      IsMetadataPackage(Book.FileExt) or IsMetadataContainer(Book.FileExt));
  mmoAnnotation.ReadOnly := not Editable;
  if Editable and not Assigned(FSaveDescription) then
  begin
    FSaveDescription := TButton.Create(Self); FSaveDescription.Name := 'btnSaveDescription';
    FSaveDescription.Parent := btnClose.Parent;
    FSaveDescription.SetBounds(btnClose.Left-btnClose.Width-MulDiv(8,PixelsPerInch,96),
      btnClose.Top,btnClose.Width,btnClose.Height);
    FSaveDescription.Anchors := btnClose.Anchors; FSaveDescription.Caption := 'Сохранить';
    FSaveDescription.ModalResult := mrOk; FSaveDescription.Default := True;
    ApplyMHLControlTheme(FSaveDescription);
    FRestoreDescription := TButton.Create(Self); FRestoreDescription.Name := 'btnRestoreDescription';
    FRestoreDescription.Parent := pnAnnotationSources;
    FRestoreDescription.SetBounds(MulDiv(248,PixelsPerInch,96),btnAnnotationFile.Top,
      MulDiv(152,PixelsPerInch,96),btnAnnotationFile.Height);
    FRestoreDescription.Caption := 'Отменить правки'; FRestoreDescription.OnClick := RestoreDescription;
    FRestoreDescription.ShowHint := True;
    FRestoreDescription.Hint := 'Вернуть описание, с которым открыли это окно. Отзывы не меняются.';
    ApplyMHLControlTheme(FRestoreDescription);
  end;
  if Assigned(FSaveDescription) then FSaveDescription.Visible := Editable;
  if Assigned(FRestoreDescription) then FRestoreDescription.Visible := Editable;
  if Editable then btnClose.Caption := 'Отмена' else btnClose.Caption := 'Закрыть';
  RefreshDescriptionState;
  RefreshAnnotationButtons;
end;

procedure TfrmBookDetails.LoadDescription(const SavedText: string);
begin
  FDescriptionSelected := False;
  FUseFileDescription := False;
  if Trim(SavedText)<>'' then
  begin Annotation:=SavedText; FDescriptionOrigin:=doSaved; end
  else
  begin
    Annotation:=FFileAnnotation;
    if Trim(FFileAnnotation)<>'' then FDescriptionOrigin:=doFile else FDescriptionOrigin:=doEmpty;
  end;
  FInitialAnnotation:=Annotation; FInitialDescriptionOrigin:=FDescriptionOrigin;
  RefreshDescriptionState; RefreshAnnotationButtons;
  if (Trim(SavedText)='') and FHasFileSource and not FFileAnnotationRead then
  begin
    FAutomaticDescription:=True;
    StartBookTextRequest(btsFileAnnotation);
  end;
end;

function TfrmBookDetails.GetAnnotationChanged: Boolean;
begin Result:=FDescriptionSelected or (Annotation<>FInitialAnnotation); end;

procedure TfrmBookDetails.DescriptionChanged(Sender: TObject);
begin
  FReviewChanged := True; FDescriptionOrigin := doEdited;
  FUseFileDescription := False;
  RefreshDescriptionState; RefreshAnnotationButtons;
end;

procedure TfrmBookDetails.RefreshDescriptionState;
var Source: string;
begin
  case FDescriptionOrigin of
    doSaved: Source:='Описание, сохранённое в HomeLibre.';
    doFile: Source:='Описание из файла книги.';
    doSite: Source:='Описание с сайта коллекции.';
    doEdited: Source:='Ваш текст описания.';
    else Source := 'У этой книги пока нет описания.';
  end;
  if mmoAnnotation.ReadOnly then
    lblAnnotationState.Caption := Source + ' Только для чтения.'
  else if FUseFileDescription or (AnnotationChanged and (Annotation.Trim = '')) then
  begin
    if FHasFileSource then
      lblAnnotationState.Caption := 'После сохранения карточка будет показывать описание из файла, если оно есть.'
    else
      lblAnnotationState.Caption := 'После сохранения собственное описание будет удалено.';
  end
  else lblAnnotationState.Caption := Source + ' Файл книги не меняется.';
end;

procedure TfrmBookDetails.RestoreDescription(Sender: TObject);
begin
  if mmoAnnotation.ReadOnly or Assigned(FWorker) then Exit;
  Annotation:=FInitialAnnotation; FDescriptionOrigin:=FInitialDescriptionOrigin;
  FDescriptionSelected:=False; FUseFileDescription:=False;
  RefreshDescriptionState; RefreshAnnotationButtons;
end;

procedure TfrmBookDetails.SelectFileDescription;
begin
  Annotation := FFileAnnotation;
  FDescriptionOrigin := doFile;
  if FFileAnnotation.Trim = '' then FDescriptionOrigin := doEmpty;
  FDescriptionSelected := True;
  FUseFileDescription := True;
  FReviewChanged := True;
end;

function TfrmBookDetails.GetAnnotationForSave: string;
begin
  Result := Annotation;
  if FUseFileDescription or (Result.Trim = '') then Result := '';
end;

procedure TfrmBookDetails.FocusDescription;
begin
  pcBookInfo.ActivePage := tsAnnotation;
  ActiveControl := mmoAnnotation;
end;

procedure TfrmBookDetails.RefreshAnnotationButtons;
var NextLeft, Gap: Integer; Editable: Boolean;
begin
  Editable := not mmoAnnotation.ReadOnly;
  if Assigned(FWorker) then Editable := not FAnnotationReadOnly;
  btnAnnotationFile.Visible := Editable and FHasFileSource;
  btnAnnotationSite.Visible := Editable and IsLibraryReviewURL(FUrl);
  btnAnnotationFile.Enabled := btnAnnotationFile.Visible;
  btnAnnotationSite.Enabled := btnAnnotationSite.Visible;
  btnAnnotationFile.Caption := 'Вернуть описание из файла';
  btnAnnotationSite.Caption := 'С сайта';
  if Assigned(FSaveDescription) then FSaveDescription.Enabled:=not mmoAnnotation.ReadOnly and not Assigned(FWorker);
  if Assigned(FRestoreDescription) then
    FRestoreDescription.Enabled:=not mmoAnnotation.ReadOnly and not Assigned(FWorker) and AnnotationChanged;
  if Assigned(FWorker) then
  begin
    btnAnnotationFile.Enabled := False; btnAnnotationSite.Enabled := False;
    if (FWorker.Source = btsFileAnnotation) and btnAnnotationFile.Visible then
    begin btnAnnotationFile.Enabled := True; btnAnnotationFile.Caption := 'Отменить'; end
    else if (FWorker.Source = btsSiteAnnotation) and btnAnnotationSite.Visible then
    begin btnAnnotationSite.Enabled := True; btnAnnotationSite.Caption := 'Отменить'; end;
  end;
  Gap := MulDiv(8, CurrentPPI, 96);
  NextLeft := Gap;
  btnAnnotationFile.Left := NextLeft;
  if btnAnnotationFile.Visible then Inc(NextLeft, btnAnnotationFile.Width + Gap);
  btnAnnotationSite.Left := NextLeft;
  if btnAnnotationSite.Visible then Inc(NextLeft, btnAnnotationSite.Width + Gap);
  if Assigned(FRestoreDescription) then FRestoreDescription.Left := NextLeft;
end;

function TfrmBookDetails.RequestStatus: TLabel;
begin
  if Assigned(FWorker) and (FWorker.Source <> btsReviews) then Result := lblAnnotationState
  else Result := FReviewStatus;
end;

procedure TfrmBookDetails.Download;
begin
  StartBookTextRequest(btsReviews);
end;

procedure TfrmBookDetails.StartBookTextRequest(Source: TBookTextSource);
begin
  if Assigned(FWorker) then
  begin
    if FAutomaticDescription and (Source=btsReviews) then FPendingReview:=True;
    Exit;
  end;
  if Source = btsFileAnnotation then
  begin
    if (mmoAnnotation.ReadOnly and not FAutomaticDescription) or not FHasFileSource then Exit;
    if FFileAnnotationRead then
    begin
      SelectFileDescription;
      RefreshDescriptionState; RefreshAnnotationButtons;
      Exit;
    end;
    FWorker := TReviewDownloadThread.CreateFromFile(FAnnotationBook);
  end
  else
  begin
    if not IsLibraryReviewURL(FUrl) or ((Source=btsSiteAnnotation) and mmoAnnotation.ReadOnly) then Exit;
    FWorker := TReviewDownloadThread.Create(FUrl, Source);
  end;
  FReviewReadOnly := mmReview.ReadOnly; FAnnotationReadOnly := mmoAnnotation.ReadOnly;
  mmReview.ReadOnly := True; mmoAnnotation.ReadOnly := True;
  btnLoadReview.Caption := 'Отменить'; btnClearReview.Enabled := False;
  case Source of
    btsReviews: FReviewStatus.Caption := 'Загрузка отзывов с сайта коллекции…';
    btsSiteAnnotation: lblAnnotationState.Caption := 'Загрузка описания с сайта…';
    btsFileAnnotation: lblAnnotationState.Caption := 'Чтение описания из файла…';
  end;
  RefreshAnnotationButtons;
  FReviewTimer.Enabled := True;
  FWorker.OnTerminate := FinishDownload; FWorker.Start;
end;

procedure TfrmBookDetails.ReviewProgress(Sender: TObject);
begin
  if not Assigned(FWorker) or not Assigned(FWorker.Parser) then Exit;
  FWorker.Parser.CheckDeadline;
  if FWorker.Parser.Cancelled then Exit;
  case FWorker.Parser.Phase of
    2: RequestStatus.Caption := 'Повторный запрос к сайту (2 из 2). Сохранённый текст пока не меняется.';
    3: RequestStatus.Caption := 'Сайт временно не ответил. Через секунду повторим запрос один раз.';
  end;
end;

procedure TfrmBookDetails.FinishDownload(Sender: TObject);
var Worker: TReviewDownloadThread; Status: TLabel; Automatic: Boolean;
begin
  FReviewTimer.Enabled := False;
  Status := RequestStatus;
  Worker := FWorker; FWorker := nil;
  Automatic:=FAutomaticDescription; FAutomaticDescription:=False;
  if Worker.Cancelled then
  begin
    if Assigned(Worker.Parser) and (Worker.Parser.Expired <> 0) then
      Status.Caption := 'Сайт не ответил вовремя. Сохранённый текст оставлен. Попробуйте позже.'
    else Status.Caption := 'Загрузка отменена. Сохранённый текст оставлен.';
  end
  else if Worker.ErrorText <> '' then
  begin
    if Worker.Source = btsReviews then Status.Caption := 'Не удалось загрузить отзывы. '
    else Status.Caption := 'Не удалось получить описание. ';
    Status.Caption := Status.Caption + Worker.ErrorText + ' Сохранённый текст оставлен.';
  end
  else if Worker.Source = btsReviews then
  begin
    if Worker.Review.Count > 0 then
      if FReviewReadOnly then Review := Worker.Review.Text
      else mmReview.Lines := Worker.Review;
    if not FAnnotationReadOnly and (Annotation.Trim = '') and (Worker.Annotation.Count > 0) then
    begin mmoAnnotation.Lines := Worker.Annotation; FDescriptionOrigin:=doSite; end;
    if Worker.Review.Count = 0 then
      Status.Caption := 'На странице книги нет отзывов. Сохранённый текст оставлен.'
    else Status.Caption := 'Отзывы загружены с сайта коллекции.';
  end
  else if Worker.Source = btsFileAnnotation then
  begin
    FFileAnnotation := Worker.Annotation.Text;
    FFileAnnotationRead := True;
    if Automatic then
    begin
      Annotation := FFileAnnotation;
      FInitialAnnotation := Annotation;
      if FFileAnnotation.Trim <> '' then
      begin FDescriptionOrigin := doFile; FInitialDescriptionOrigin := doFile; end
      else Status.Caption := 'В файле нет описания.';
    end
    else SelectFileDescription;
  end
  else if Worker.Annotation.Count = 0 then Status.Caption := 'На сайте нет описания этой книги.'
  else
  begin
    mmoAnnotation.Lines := Worker.Annotation;
    FDescriptionSelected := True;
    FDescriptionOrigin := doSite;
  end;
  mmReview.ReadOnly := FReviewReadOnly; mmoAnnotation.ReadOnly := FAnnotationReadOnly;
  btnLoadReview.Enabled := IsLibraryReviewURL(FUrl); btnClearReview.Enabled := True;
  btnLoadReview.Caption := 'Повторить';
  if not Worker.Cancelled and (Worker.ErrorText = '') and
    ((Worker.Annotation.Count > 0) or ((Worker.Source = btsFileAnnotation) and not Automatic)) then
    RefreshDescriptionState;
  RefreshAnnotationButtons;
  if FPendingReview then
  begin FPendingReview:=False; Download; end;
end;

function TfrmBookDetails.DrawInfoGroup(var Message: TMessage; List: TListView): Boolean;
var Draw: PNMLVCustomDraw; Bounds: TRect; Group: TListGroup; I, Saved: Integer;
  Background: HBRUSH;
begin
  Result := False;
  if not MHLThemeDark or (Message.Msg <> WM_NOTIFY) then Exit;
  Draw := PNMLVCustomDraw(Message.LParam);
  if (Draw = nil) or (Draw.nmcd.hdr.code <> NM_CUSTOMDRAW) or
    (Draw.nmcd.hdr.hwndFrom <> List.Handle) or
    (Draw.nmcd.dwDrawStage <> CDDS_PREPAINT) or (Draw.dwItemType <> LVCDI_GROUP) then Exit;
  Group := nil;
  for I := 0 to List.Groups.Count - 1 do
    if List.Groups[I].GroupID = Integer(Draw.nmcd.dwItemSpec) then begin Group := List.Groups[I]; Break; end;
  if Group = nil then Exit;
  // Group captions retain native light-theme blue under a VCL dark style.
  // Draw just the header; native item rendering and accessibility stay intact.
  Bounds := Rect(0,LVGGR_HEADER,0,0);
  if SendMessage(List.Handle,LVM_GETGROUPRECT,Group.GroupID,LPARAM(@Bounds))=0 then Exit;
  Saved := SaveDC(Draw.nmcd.hdc);
  Background := CreateSolidBrush(ColorToRGB(List.Color));
  try
    FillRect(Draw.nmcd.hdc, Bounds, Background);
    SelectObject(Draw.nmcd.hdc, List.Font.Handle);
    SetTextColor(Draw.nmcd.hdc, ColorToRGB(MHLThemeLink)); SetBkMode(Draw.nmcd.hdc, TRANSPARENT);
    InflateRect(Bounds, -MulDiv(6,List.CurrentPPI,96), 0);
    DrawText(Draw.nmcd.hdc, PChar(Group.Header), Length(Group.Header), Bounds,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  finally DeleteObject(Background); RestoreDC(Draw.nmcd.hdc, Saved); end;
  Message.Result := CDRF_SKIPDEFAULT; Result := True;
end;

procedure TfrmBookDetails.InfoNotify(var Message: TMessage);
begin
  if DrawInfoGroup(Message,lvInfo) then Exit;
  FInfoNotify(Message);
  if MHLThemeDark and (Message.Msg=WM_NOTIFY) and
    (PNMHdr(Message.LParam)^.code=NM_CUSTOMDRAW) and
    (PNMLVCustomDraw(Message.LParam)^.nmcd.dwDrawStage=CDDS_PREPAINT) then
    Message.Result := Message.Result or CDRF_NOTIFYITEMDRAW;
end;

procedure TfrmBookDetails.FileNotify(var Message: TMessage);
begin
  if DrawInfoGroup(Message,lvFileInfo) then Exit;
  FFileNotify(Message);
  if MHLThemeDark and (Message.Msg=WM_NOTIFY) and
    (PNMHdr(Message.LParam)^.code=NM_CUSTOMDRAW) and
    (PNMLVCustomDraw(Message.LParam)^.nmcd.dwDrawStage=CDDS_PREPAINT) then
    Message.Result := Message.Result or CDRF_NOTIFYITEMDRAW;
end;

procedure TfrmBookDetails.FormShow(Sender: TObject);
begin
  if pcBookInfo.ActivePage=tsAnnotation then FDescriptionGuide.FirstUse;
  LayoutButtons(nil);
  lvFileInfo.AutosizeColumn(0);
  lvFileInfo.AutosizeColumn(1);
  lvInfo.AutosizeColumn(0);
  lvInfo.AutosizeColumn(1);
end;

procedure TfrmBookDetails.DoHide;
begin
  if Assigned(FDescriptionGuide) then FDescriptionGuide.Hide;
  inherited;
end;

procedure TfrmBookDetails.LayoutButtons(Sender: TObject);
begin
  btnClose.Left:=Max(0,pnButtons.ClientWidth-btnClose.Width-MulDiv(12,PixelsPerInch,96));
  btnClose.Top:=Max(0,(pnButtons.ClientHeight-btnClose.Height) div 2);
  if Assigned(FSaveDescription) then
  begin
    FSaveDescription.Left:=btnClose.Left-FSaveDescription.Width-MulDiv(8,PixelsPerInch,96);
    FSaveDescription.Top:=btnClose.Top;
  end;
end;

function TfrmBookDetails.GetAnnotation: string;
begin
  Result := mmoAnnotation.Lines.Text;
end;

function TfrmBookDetails.GetReview: string;
begin
  Result := mmReview.Lines.Text;
end;

procedure TfrmBookDetails.mmReviewChange(Sender: TObject);
begin
  FReviewChanged := True;
end;

procedure TfrmBookDetails.btnClearReviewClick(Sender: TObject);
begin
  mmReview.Clear;
  FReviewChanged := True;
end;

procedure TfrmBookDetails.btnLoadReviewClick(Sender: TObject);
begin
  if Assigned(FWorker) then
  begin
    FWorker.Cancel;
    btnLoadReview.Enabled := False;
    RequestStatus.Caption := 'Отмена запроса… Сохранённый текст не меняется.';
  end
  else Download;
end;

procedure TfrmBookDetails.btnAnnotationFileClick(Sender: TObject);
begin
  if Assigned(FWorker) then
  begin btnAnnotationFile.Enabled := False; btnLoadReviewClick(Sender); end
  else StartBookTextRequest(btsFileAnnotation);
end;

procedure TfrmBookDetails.btnAnnotationSiteClick(Sender: TObject);
begin
  if Assigned(FWorker) then
  begin btnAnnotationSite.Enabled := False; btnLoadReviewClick(Sender); end
  else StartBookTextRequest(btsSiteAnnotation);
end;

procedure TfrmBookDetails.SetAnnotation(const Value: string);
begin
  mmoAnnotation.OnChange := nil;
  try mmoAnnotation.Lines.Text := Value;
  finally mmoAnnotation.OnChange := DescriptionChanged; end;
end;

procedure TfrmBookDetails.SetReview(const Value: string);
begin
  // Showing a saved review is not an edit.
  mmReview.OnChange := nil;
  try mmReview.Lines.Text := Value;
  finally mmReview.OnChange := mmReviewChange; end;
end;

procedure TfrmBookDetails.ConfigureRelink(const Action: TProc);
begin
  FRelinkAction:=Action;
  if not Assigned(FRelinkButton) and Assigned(Action) then
  begin
    FRelinkButton:=TButton.Create(Self);
    FRelinkButton.Name:='RelinkBookSource';
    FRelinkButton.Parent:=tsFileInfo;
    FRelinkButton.AlignWithMargins:=True;
    FRelinkButton.Margins.SetBounds(8,4,8,8);
    FRelinkButton.Align:=alBottom;
    FRelinkButton.Height:=MulDiv(30,CurrentPPI,96);
    FRelinkButton.Caption:='Указать новый путь…';
    FRelinkButton.OnClick:=RelinkClick;
    ApplyMHLControlTheme(FRelinkButton);
  end;
  if Assigned(FRelinkButton) then FRelinkButton.Visible:=Assigned(Action);
end;

procedure TfrmBookDetails.RelinkClick(Sender: TObject);
var Action: TProc;
begin
  Action:=FRelinkAction;
  if Assigned(Action) then Action();
end;

procedure TfrmBookDetails.LoadCalibreAttachments(const Book: TBookRecord);
var Files: TArray<string>; Buttons: TPanel; ScrollWidth: Integer;
begin
  if Book.IsLinkedSource then Files := CalibreBookAttachments(Book.GetBookFileName,FAttachmentFolder)
  else Files := nil;
  if Length(Files)=0 then
  begin
    if Assigned(FAttachmentsTab) then FAttachmentsTab.TabVisible := False;
    Exit;
  end;

  if not Assigned(FAttachmentsTab) then
  begin
    FAttachmentsTab := TTabSheet.Create(Self);
    FAttachmentsTab.Name := 'BookAttachments';
    FAttachmentsTab.PageControl := pcBookInfo;
    FAttachmentsTab.Caption := 'Приложения';

    Buttons := TPanel.Create(FAttachmentsTab);
    Buttons.Parent := FAttachmentsTab;
    Buttons.AlignWithMargins := True;
    Buttons.Align := alBottom;
    Buttons.Height := MulDiv(27,CurrentPPI,96);
    Buttons.BevelOuter := bvNone;
    Buttons.ShowCaption := False;

    FOpenAttachment := TButton.Create(Buttons);
    FOpenAttachment.Parent := Buttons;
    FOpenAttachment.Align := alLeft;
    FOpenAttachment.Width := MulDiv(144,CurrentPPI,96);
    FOpenAttachment.Caption := 'Открыть в читалке';
    FOpenAttachment.OnClick := OpenAttachment;

    FShowAttachment := TButton.Create(Buttons);
    FShowAttachment.Parent := Buttons;
    FShowAttachment.Left := FOpenAttachment.Width;
    FShowAttachment.Align := alLeft;
    FShowAttachment.AlignWithMargins := True;
    FShowAttachment.Margins.SetBounds(MulDiv(6,CurrentPPI,96),0,0,0);
    FShowAttachment.Width := MulDiv(144,CurrentPPI,96);
    FShowAttachment.Caption := 'Показать в папке';
    FShowAttachment.OnClick := ShowAttachmentFolder;

    FAttachmentList := TListBox.Create(FAttachmentsTab);
    FAttachmentList.Name := 'BookAttachmentFiles';
    FAttachmentList.Parent := FAttachmentsTab;
    FAttachmentList.AlignWithMargins := True;
    FAttachmentList.Align := alClient;
    FAttachmentList.OnClick := SelectAttachment;
    FAttachmentList.OnDblClick := OpenAttachment;
    ApplyMHLControlTheme(FAttachmentsTab);
  end;

  FAttachmentReader := TPath.Combine(Settings.AppPath,InstalledComponentFileName(Settings.AppPath,'HomeLibReader'));
  FAttachmentList.Items.BeginUpdate;
  try
    FAttachmentList.Clear;
    ScrollWidth := 0;
    for var FileName in Files do
    begin
      FAttachmentList.Items.Add(FileName);
      ScrollWidth := Max(ScrollWidth,FAttachmentList.Canvas.TextWidth(FileName)+MulDiv(16,CurrentPPI,96));
    end;
    FAttachmentList.ScrollWidth := ScrollWidth;
  finally FAttachmentList.Items.EndUpdate; end;
  FAttachmentList.ItemIndex := 0;
  FAttachmentsTab.TabVisible := True;
  SelectAttachment(nil);
end;

function TfrmBookDetails.SelectedAttachment: string;
begin
  Result := '';
  if FAttachmentList.ItemIndex>=0 then
    Result := FAttachmentFolder+FAttachmentList.Items[FAttachmentList.ItemIndex];
end;

procedure TfrmBookDetails.SelectAttachment(Sender: TObject);
var Path, Extension: string;
begin
  Path := SelectedAttachment;
  Extension := ExtractFileExt(Path).ToLowerInvariant;
  FShowAttachment.Enabled := Path<>'';
  FOpenAttachment.Enabled := (Path<>'') and FileExists(FAttachmentReader) and
    (IsBuiltinReaderFormat(Extension) or IsOfficeReaderFormat(Extension) or IsReaderArchive(Path) or
    MatchText(Extension,['.azw','.azw3','.mobi','.prc']));
end;

procedure TfrmBookDetails.OpenAttachment(Sender: TObject);
var Path, Profile: string;
begin
  if not FOpenAttachment.Enabled then Exit;
  Path := SelectedAttachment;
  if (Path='') or not FileExists(DeletionNativePath(Path)) then
  begin
    MHLShowInfo('Файл приложения недоступен.');
    Exit;
  end;
  Profile := TPath.Combine(Settings.DataDir,'ReaderProfile');
  if SimpleShellExecute(Handle,FAttachmentReader,'"--profile='+Profile+'" "--open='+Path+'"')<=32 then
    MHLShowInfo('Не удалось открыть приложение в читалке.');
end;

procedure TfrmBookDetails.ShowAttachmentFolder(Sender: TObject);
var Path: string;
begin
  Path := SelectedAttachment;
  if (Path<>'') and (SimpleShellExecute(Handle,ExtractFileDir(Path),'','explore')<=32) then
    MHLShowInfo('Не удалось открыть папку приложения.');
end;

procedure TfrmBookDetails.FillBookInfo(bookInfo: TBookRecord; bookStream: TStream;
  const FileProblem: string);
var
  book: IXMLFictionBook;
  i: integer;
  imgBookCover: TGraphic;
  tmpStr: string;

  procedure AddItem(listView: TListView; const Field: string; const Value: string; GroupID: integer = -1);
  var
    item: TListItem;
  begin
    if Trim(Value) <> '' then
    begin
      item := listView.Items.Add;
      item.Caption := Field;
      item.SubItems.Add(Value);
      item.GroupID := GroupID;
    end;
  end;

begin
  lblTitle.Caption := bookInfo.Title;
  lblAuthors.Caption := bookInfo.Authors[0].GetFullName;
  LoadCalibreAttachments(bookInfo);
  lvFileInfo.Items.Clear; lvFileInfo.Groups.Clear;

  with lvFileInfo.Groups.Add do
  begin
    Header := rstrFileInfo;
    if FileProblem <> '' then AddItem(lvFileInfo, 'Доступность', FileProblem, GroupID)
    else if FLocalFileAvailable then
    begin
      if bookInfo.GetBookFormat in [bfFb2Archive, bfRawArchive] then
        AddItem(lvFileInfo, 'Доступность', 'Архив найден', GroupID)
      else AddItem(lvFileInfo, 'Доступность', 'Файл доступен', GroupID);
    end
    else if bpIsLocal in bookInfo.BookProps then
      AddItem(lvFileInfo, 'Доступность', 'Файл недоступен', GroupID)
    else AddItem(lvFileInfo, 'Доступность', 'Локальный файл недоступен', GroupID);
    if bpIsLocal in bookInfo.BookProps then
      AddItem(lvFileInfo, 'Путь', bookInfo.GetBookFileName, GroupID);
    AddItem(lvFileInfo, rstrFolder, bookInfo.Folder, GroupID);
    AddItem(lvFileInfo, rstrFile, bookInfo.FileName, GroupID);
    AddItem(lvFileInfo, rstrSize, GetFormattedSize(bookInfo.Size, True), GroupID);
    AddItem(lvFileInfo, rstrAdded, BookAddedText(bookInfo.Date), GroupID);
  end;

  if Trim(bookInfo.KeyWords) <> '' then
    with lvFileInfo.Groups.Add do
    begin
      Header := 'Каталог';
      AddItem(lvFileInfo, rstrKeywords, bookInfo.KeyWords, GroupID);
    end;

  // Метаданные из каталога metabib показываем только при их наличии, чтобы книги
  // из INPX/FB2 не получали пустую группу.
  if (bookInfo.Translators <> '') or (bookInfo.Publisher <> '') or
    (bookInfo.City <> '') or (bookInfo.PubYear <> 0) or (bookInfo.ISBN <> '') then
  begin
    with lvFileInfo.Groups.Add do
    begin
      Header := rstrPublisherInfo;
      AddItem(lvFileInfo, rstrTranslators, bookInfo.Translators, GroupID);
      AddItem(lvFileInfo, rstrPublisher, bookInfo.Publisher, GroupID);
      AddItem(lvFileInfo, rstrCity, bookInfo.City, GroupID);
      if bookInfo.PubYear <> 0 then
        AddItem(lvFileInfo, rstrYear, IntToStr(bookInfo.PubYear), GroupID);
      AddItem(lvFileInfo, rstrISBN, bookInfo.ISBN, GroupID);
    end;
  end;


  if not Assigned(bookStream) or (bookStream.Size = 0) then
  begin
    tsInfo.TabVisible := False;
    Exit;
  end;

  try
    book := LoadFB2Description(bookStream);
    FFileAnnotation := GetBookAnnotation(book);
    FFileAnnotationRead := True;

    try
      imgBookCover := GetBookCover(book, Settings.TempDir);
    except
      on E: Exception do imgBookCover := nil;
    end;
    if Assigned(imgBookCover) then
    begin
      try
        imgCover.Picture.Assign(imgBookCover);
        imgCover.Visible := True;
      finally
        imgBookCover.Free;
      end;
    end
    else
      imgCover.Visible := False;

    with book.Description.Titleinfo, lvInfo.Groups.Add do
    begin
      Header := rstrGeneralInfo;

      AddItem(lvInfo, rstrTitle, Booktitle.Text, GroupID);

      for i := 0 to Author.Count - 1 do
      begin
        with Author[i] do
          tmpStr := TAuthorData.FormatName(Lastname.Text, Firstname.Text, Middlename.Text, NickName.Text);
        AddItem(lvInfo, IfThen(i = 0, rstrAuthors), tmpStr, GroupID);
      end;

      for i := 0 to Sequence.Count - 1 do
      begin
        AddItem(lvInfo, IfThen(i = 0, rstrSingleSeries), Sequence[i].Name, GroupID);
      end;

      for i := 0 to Genre.Count - 1 do
      begin
        AddItem(lvInfo, IfThen(i = 0, rstrGenre), Genre[i], GroupID);
      end;

      AddItem(lvInfo, rstrKeywords, Keywords.Text, GroupID);
      AddItem(lvInfo, rstrDate, Date.Text, GroupID);
      AddItem(lvInfo, rstrBookLanguage, Lang, GroupID);
      AddItem(lvInfo, rstrSourceLanguage, Srclang, GroupID);

      for i := 0 to Translator.Count - 1 do
      begin
        with Translator[i] do
          tmpStr := TAuthorData.FormatName(Lastname.Text, Firstname.Text, Middlename.Text, NickName.Text);
        AddItem(lvInfo, IfThen(i = 0, rstrTranslators), tmpStr, GroupID);
      end;
    end;

    with book.Description.Publishinfo, lvInfo.Groups.Add do
    begin
      Header := rstrPublisherInfo;

      AddItem(lvInfo, rstrTitle, Bookname.Text, GroupID);

      AddItem(lvInfo, rstrPublisher, Publisher.Text, GroupID);
      AddItem(lvInfo, rstrCity, City.Text, GroupID);
      AddItem(lvInfo, rstrYear, Year, GroupID);
      AddItem(lvInfo, rstrISBN, Isbn.Text, GroupID);

      for i := 0 to Sequence.Count - 1 do
      begin
        AddItem(lvInfo, IfThen(i = 0, rstrSingleSeries), Sequence[i].Name, GroupID);
      end;
    end;

    with book.Description.Documentinfo, lvInfo.Groups.Add do
    begin
      Header := rstrOCRInfo;
      for i := 0 to Author.Count - 1 do
      begin
        with Author[i] do
          tmpStr := TAuthorData.FormatName(Lastname.Text, Firstname.Text, Middlename.Text, NickName.Text);
        AddItem(lvInfo, IfThen(i = 0, rstrAuthors), tmpStr, GroupID);
      end;

      AddItem(lvInfo, rstrProgram, Programused.Text, GroupID);
      AddItem(lvInfo, rstrDate, Date.Text, GroupID);
      AddItem(lvInfo, rstrID, book.Description.Documentinfo.Id, GroupID);
      AddItem(lvInfo, rstrVersion, Version, GroupID);

      for i := 0 to Srcurl.Count - 1 do
      begin
        AddItem(lvInfo, IfThen(i = 0, rstrSource), Srcurl[i], GroupID);
      end;
      AddItem(lvInfo, rstrSourceAuthor, Srcocr.Text, GroupID);

      for i := 0 to History.p.Count - 1 do
        AddItem(lvInfo, IfThen(i = 0, rstrHistory), History.p[i].OnlyText, GroupID);
    end;

    with book.Description.Titleinfo do
    begin
      for i := 0 to Annotation.p.Count - 1 do
        mmShort.Lines.Add(Annotation.p[i].OnlyText);
    end;
    mmShort.Visible := (mmShort.Lines.Text <> '');
  except
    Assert(False);
  end;
end;

constructor TReviewDownloadThread.Create(const URL: string; Source: TBookTextSource);
begin
  inherited Create(True); FreeOnTerminate := True; FUrl := URL; FSource := Source;
  FParser := TReviewParser.Create;
  Review := TStringList.Create; Annotation := TStringList.Create;
end;

constructor TReviewDownloadThread.CreateFromFile(const Book: TBookRecord);
begin
  inherited Create(True); FreeOnTerminate := True;
  FBook := Book; FSource := btsFileAnnotation;
  Annotation := TStringList.Create;
end;

destructor TReviewDownloadThread.Destroy;
begin
  FParser.Free; Review.Free; Annotation.Free; inherited;
end;

procedure TReviewDownloadThread.Cancel;
begin
  Terminate;
  if Assigned(FParser) then FParser.Cancel;
end;

function TReviewDownloadThread.Cancelled: Boolean;
begin
  Result := Terminated or (Assigned(FParser) and FParser.Cancelled);
end;

procedure TReviewDownloadThread.ReadFileAnnotation;
var Source: TPublisherSeriesSource; Reader: TFB2PublisherMetadataReader;
  Stream: TStream; Extension, Details: string; Metadata: TFB2CatalogMetadata;
  Status: TFB2MetadataStatus; HR: HRESULT; Stop: TFunc<Boolean>;
begin
  HR := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  OleCheck(HR);
  try
    Stop := function: Boolean begin Result := Terminated; end;
    Source := TPublisherSeriesSource.Create(Stop);
    try
      Stream := Source.OpenCatalogMetadata(FBook, Extension);
      if not Assigned(Stream) then Exit;
      try
        if IsMetadataPackage(Extension) then
          Status := ReadPackageMetadata(Stream, Extension, Metadata, Details, True, Stop)
        else
        begin
          Reader := TFB2PublisherMetadataReader.Create;
          try Status := Reader.ReadCatalogMetadata(Stream, Metadata, Details, True, Stop);
          finally Reader.Free; end;
        end;
        if Status = fmsComplete then Annotation.Text := Metadata.Annotation
        else if Status <> fmsCanceled then raise EReadError.Create(Details);
      finally Stream.Free; end;
    finally Source.Free; end;
  finally CoUninitialize; end;
end;

procedure TReviewDownloadThread.Execute;
begin
  try
    if FSource = btsFileAnnotation then ReadFileAnnotation
    else FParser.Parse(FUrl, Review, Annotation);
  except on E: Exception do ErrorText := E.Message; end;
end;

procedure DownloadReview(Form: TfrmBookDetails; const URL: string);
begin
  Form.AllowOnlineReview(URL); Form.Download;
end;

end.
