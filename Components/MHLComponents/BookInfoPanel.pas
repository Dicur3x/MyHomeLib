(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Nick Rymanov (nrymanov@gmail.com)
  * Created             14.04.2010
  * Description         Панель информации о книге
  *
  * $Id: BookInfoPanel.pas 1166 2014-05-22 03:09:17Z koreec $
  *
  * History
  *
  ****************************************************************************** *)

unit BookInfoPanel;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.CommCtrl,
  System.Types,
  System.Generics.Collections,
  Controls,
  Forms,
  Graphics,
  Classes,
  StdCtrls,
  ComCtrls,
  ExtCtrls,
  SysUtils,
  Math,
  Clipbrd,
  Menus,
  FictionBook_21,
  StrUtils,
  unit_MHLHelpers,
  unit_FB2Utils,
  MHLLinkLabel,
  unit_BookGallery;

type
  TInfoPanelLayoutStage = (ipsSuspendRedraw, ipsFlushTexts, ipsRestoreAlign,
    ipsFlushVisibility, ipsLayout, ipsFooter, ipsLayoutPass, ipsLinkBounds,
    ipsDetailBounds, ipsPassAlign, ipsRestoreRedraw);
  TInfoPanelLayoutProfileEvent = procedure(Sender: TObject;
    Stage: TInfoPanelLayoutStage; Starting: Boolean) of object;
  TLoadSavedBookReview = reference to function: string;

  TInfoLinkMetrics = record
    Valid, Dark, VisualStyle: Boolean;
    Caption: string;
    Font: TFont;
    Window: HWND;
    PPI, RowHeight, NextSlot, NaturalWidth: Integer;
    Widths, Heights: array[0..1] of Integer;
  end;

  TInfoTextMetrics = record
    Valid: Boolean;
    Text: string;
    Font: TFont;
    Width: Integer;
    Size: TSize;
  end;

  TInfoPanel = class(TPanel)
  private
    FCover: TImage;
    FInfoViewport: TScrollBox;
    FInfoPanel: TPanel;
    FTitle: TLabel;
    FAuthors: TMHLLinkLabel;
    FSerieLabel: TLabel;
    FSeries: TMHLLinkLabel;
    FPublisherSerieLabel: TLabel;
    FPublisherSeries: TLabel;
    FPublisherSeriesLinks: TMHLLinkLabel;
    FGenreLabel: TLabel;
    FGenres: TMHLLinkLabel;
    FAnnotation: TMemo;
    FKeywords: TLabel;
    FFb2Info: TListView;
    FGallery: TBookGallery;
    FGalleryToggle: TButton;
    FPreferredHeight: Integer;
    FContentSizePending: Boolean;
    FOnContentSizeChanged: TNotifyEvent;
    FDetailsButton: TButton;
    FReadingProgress: TPaintBox;
    FReadingPercent: Integer;
    FReviewsButton: TButton;
    FReviews: TMemo;
    FReviewDownload: TButton;
    FReviewStatus: TLabel;
    FReviewHasText, FReviewDownloading: Boolean;
    FRequestReview, FCancelReview: TProc;
    FLoadSavedReview: TLoadSavedBookReview;
    FPreviewStatus, FReadingSupport: TLabel;
    FPreviewActionButton: TButton;
    FPreviewAction: TProc;
    FCoverSourceButton: TButton;
    FCoverSourceMenu: TPopupMenu;
    FCalibreCoverItem, FFileCoverItem, FCoverActionsSeparator,
      FCoverPageItem, FCoverImageItem, FCoverResetItem: TMenuItem;
    FChooseCoverSource: TProc<Boolean>;
    FChooseCoverPage, FChooseCoverImage, FResetCover: TProc;
    FCoverSourceCaption: string;

    FOnAuthorLinkClicked: TSysLinkEvent;
    FOnGenreLinkClicked: TSysLinkEvent;
    FOnSeriesLinkClicked: TSysLinkEvent;
    FOnPublisherSeriesLinkClicked: TSysLinkEvent;
    FMenu: TPopupMenu;

    FInfoPriority, FShowAnnotation: Boolean;
    FUpdatingLayout: Boolean;
    FUpdateCount: Integer;
    FRedrawSuspended: Boolean;
    FRedrawWindow: HWND;
    FRedrawMemoWindow: HWND;
    FLinkMetrics: array[0..3] of TInfoLinkMetrics;
    FTextMetrics: array[0..10] of TInfoTextMetrics;
    FLayoutProfile: TInfoPanelLayoutProfileEvent;
    FPendingTexts: TDictionary<TControl, string>;

    procedure GalleryToggleClick(Sender: TObject);
    procedure PaintReadingProgress(Sender: TObject);
    procedure ReviewsToggleClick(Sender: TObject);
    procedure ReviewDownloadClick(Sender: TObject);
    procedure PreviewActionClick(Sender: TObject);
    procedure CoverSourceClick(Sender: TObject);
    procedure CoverSourceSelected(Sender: TObject);
    procedure CoverActionSelected(Sender: TObject);
    function GetReviewsVisible: Boolean;
    function GetShowCover: boolean;
    procedure SetShowCover(const Value: boolean);

    function GetShowAnnotation: Boolean;
    procedure SetShowAnnotation(const Value: Boolean);

    procedure UpdateLinkTexts;

    procedure OnLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
    procedure UpdateDetailVisibility;
    procedure SetInfoPriority(const Value: Boolean);
    procedure CopyToClipboard(Sender: TObject);
    procedure ApplyInfoText(Control: TControl; const Value: string);
    procedure SetInfoText(Control: TControl; const Value: string);
    function InfoText(Control: TControl): string;
    procedure FlushInfoTexts(MemosOnly: Boolean);
    procedure SuspendInfoRedraw;
    procedure RestoreInfoRedraw;
    procedure ProfileLayout(Stage: TInfoPanelLayoutStage; Starting: Boolean); inline;
    function MeasureInfoText(Index: Integer; const Value: string; TextFont: TFont;
      AvailableWidth: Integer = 0): TSize;
    procedure PrepareViewportLayout(out FooterH, FooterW: Integer);
    procedure LayoutControls;
    procedure InfoPanelResize(Sender: TObject);
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure CMShowingChanged(var Message: TMessage); message CM_SHOWINGCHANGED;

  protected
    procedure CreateWnd; override;
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    // Optional bounded instrumentation used by the native regression fixture.
    // No callback or timing work is performed by ordinary application panels.
    property LayoutProfile: TInfoPanelLayoutProfileEvent read FLayoutProfile write FLayoutProfile;

  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure SetBookInfo(
      const BookTitle: string;
      const Autors: string;
      const Series: string;
      const Genres: string
    );

    procedure SetBookCover(
      BookCover: TGraphic
      );

    procedure SetPublisherSeries(const Value: string);
    procedure SetPublisherSeriesLinks(const Value: string);

    procedure SetFb2Info(
      book: IXMLFictionBook;
      const Folder: string = '';
      const FileName: string = ''
      );


    procedure SetBookAnnotationText(const Value: string);
    procedure SetBookKeywords(const Value: string);
    procedure ConfigureReviews(const LoadSavedReview: TLoadSavedBookReview;
      const RequestReview: TProc = nil; const CancelReview: TProc = nil);
    procedure SetReviewDownloadState(const Status: string; Downloading: Boolean);
    procedure SetSavedReview(const Value: string);
    procedure SetPreviewStatus(const Value: string);
    procedure SetPreviewAction(const Caption: string; const Action: TProc = nil);
    procedure SetCoverSource(const Caption: string; PreferFile: Boolean = False;
      const ChooseSource: TProc<Boolean> = nil;
      const ChoosePage: TProc = nil; const ChooseImage: TProc = nil; const ResetCover: TProc = nil);
    procedure SetReadingSupport(const Value: string);
    procedure SetReadingProgress(Value: Integer);
    function PreviewStatusText: string;

    procedure SetBookAnnotation(
      book: IXMLFictionBook
      );

    procedure BeginUpdate;
    procedure EndUpdate;
    procedure Clear;
    property Gallery: TBookGallery read FGallery;
    property GalleryButton: TButton read FGalleryToggle;
    property PreferredHeight: Integer read FPreferredHeight;
    property OnContentSizeChanged: TNotifyEvent read FOnContentSizeChanged write FOnContentSizeChanged;
    property DetailsButton: TButton read FDetailsButton;
    property ReviewsVisible: Boolean read GetReviewsVisible;

  published
    property ShowCover: Boolean read GetShowCover write SetShowCover default True;
    property ShowAnnotation: Boolean read GetShowAnnotation write SetShowAnnotation default True;
    property InfoPriority: Boolean read FInfoPriority write SetInfoPriority default False;

    property OnAuthorLinkClicked: TSysLinkEvent read FOnAuthorLinkClicked write FOnAuthorLinkClicked;
    property OnSeriesLinkClicked: TSysLinkEvent read FOnSeriesLinkClicked write FOnSeriesLinkClicked;
    property OnPublisherSeriesLinkClicked: TSysLinkEvent read FOnPublisherSeriesLinkClicked write FOnPublisherSeriesLinkClicked;
    property OnGenreLinkClicked: TSysLinkEvent read FOnGenreLinkClicked write FOnGenreLinkClicked;
  end;

implementation

uses unit_MHLTheme;

type
  TCoverSurface = class(TGraphicControl);
  TInfoCoverImage = class(TImage)
  private
    FReduced: Graphics.TBitmap;
  protected
    procedure Paint; override;
  public
    destructor Destroy; override;
    procedure SetCover(Image: TGraphic);
  end;

  TInfoPreviewContent = class(TPanel)
  protected
    procedure AlignControls(AControl: TControl; var Rect: TRect); override;
  end;

  TInfoPreviewViewport = class(TScrollBox)
  private
    FWheelRemainder: Integer;
  protected
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
    procedure WndProc(var Message: TMessage); override;
  end;

  TInfoPreviewMemo = class(TMemo)
  private
    FPreviewText: string;
    FPreviewTextKnown: Boolean;
  protected
    procedure WndProc(var Message: TMessage); override;
  public
    procedure SetPreviewText(const Value: string);
  end;

  TInfoDetailsButton = class(TButton)
  private
    FVisibilityPending, FFlushingVisibility: Boolean;
    procedure CMVisibleChanged(var Message: TMessage); message CM_VISIBLECHANGED;
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
  public
    procedure FlushVisibility;
  end;

  TPublisherSeriesLinkLabel = class(TMHLLinkLabel)
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  end;

resourcestring
  rstrSerieLabel = 'Серия:';
  rstrPublisherSeriesLabel = 'Книжные серии:';
  rstrGenreLabel = 'Жанр(ы):';
  rstrNoAnnotationHint = 'Аннотация отсутствует';
  rsrtCopyLabel = 'Копировать';
  rsrtFiledLabel = 'Поле';
  rsrtValueLabel = 'Значение';

const
  PanelPadding = 10;
  CoverGap = 12;
  RowSpacing = 5;
  AnnotationGap = 8;
  ReviewsButtonWidth = 104;
  LabelColumn = 70;   // width of the "Серия:"/"Жанр(ы):" caption column

function GetCoverWidth(Height: Integer): Integer;
begin
  Result := Height * 2 div 3;
end;

function InfoFontsEqual(Left, Right: TFont): Boolean;
begin
  Result := (Left.Name = Right.Name) and (Left.Height = Right.Height) and
    (Left.Style = Right.Style) and (Left.Charset = Right.Charset) and
    (Left.Pitch = Right.Pitch) and (Left.Quality = Right.Quality) and
    (Left.Orientation = Right.Orientation) and (Left.Color = Right.Color) and
    (Left.PixelsPerInch = Right.PixelsPerInch);
end;

function DeferInfoPreviewPaint(Control: TWinControl; var Message: TMessage): Boolean;
var Ancestor: TWinControl;
begin
  Result := False;
  if not (Message.Msg in [WM_PAINT, WM_ERASEBKGND, WM_NCPAINT]) or
    not MHLThemeDark or (csDestroying in Control.ComponentState) then Exit;
  Ancestor := Control.Parent;
  while Assigned(Ancestor) and not (Ancestor is TInfoPanel) do Ancestor := Ancestor.Parent;
  if not Assigned(Ancestor) or (csDestroying in Ancestor.ComponentState) or
    not TInfoPanel(Ancestor).FRedrawSuspended then Exit;
  // The custom VCL style eagerly paints scroll-box backgrounds (including
  // native memo text) during synchronous text/size/scroll changes. Suppress
  // only those transient paint messages inside the existing outer book batch.
  // Text, scrolling, style/font, range and visibility messages remain normal.
  if (Message.Msg = WM_PAINT) and (Message.WParam = 0) and Control.HandleAllocated then
    ValidateRect(Control.Handle, nil);
  if Message.Msg = WM_ERASEBKGND then Message.Result := 1 else Message.Result := 0;
  Result := True;
  // RestoreInfoRedraw clears the flag before its coalesced native invalidation
  // (including frame/children), so the actual final style is painted normally.
end;

destructor TInfoCoverImage.Destroy;
begin
  FReduced.Free;
  inherited;
end;

procedure TInfoCoverImage.SetCover(Image: TGraphic);
begin
  FreeAndNil(FReduced);
  Picture.Assign(Image);
end;

procedure TInfoCoverImage.Paint;
begin
  if (csDesigning in ComponentState) or not Assigned(Picture.Graphic) or Picture.Graphic.Empty then
  begin
    inherited;
    Exit;
  end;
  // TImage.Canvas can create a bitmap in Picture. Always paint onto the
  // control's own surface, keeping the full-size graphic for later resizes.
  var R := DestRect;
  if R.IsEmpty then Exit;
  var Surface := TCoverSurface(Self).Canvas;
  var Source := Picture.Graphic;
  if Source.Transparent or (R.Width >= Source.Width) or (R.Height >= Source.Height) then
  begin
    DrawSmoothBookImage(Surface, R, Source);
    Exit;
  end;
  // Repaint the same card without decoding or scaling the original again.
  if not Assigned(FReduced) or (FReduced.Width <> R.Width) or (FReduced.Height <> R.Height) then
  begin
    FreeAndNil(FReduced);
    FReduced := Graphics.TBitmap.Create;
    try
      FReduced.PixelFormat := pf24bit;
      FReduced.SetSize(R.Width, R.Height);
      DrawSmoothBookImage(FReduced.Canvas, Rect(0,0,R.Width,R.Height), Source);
    except
      FreeAndNil(FReduced);
      raise;
    end;
  end;
  Surface.Draw(R.Left, R.Top, FReduced);
end;

procedure TInfoPreviewContent.AlignControls(AControl: TControl; var Rect: TRect);
begin
  // All direct children use explicit bounds from LayoutControls, including
  // wrapping links and the current detail view. Reapplying automatic anchors
  // to those same siblings on each native size/text change is redundant.
end;

function TInfoPreviewViewport.DoMouseWheel(Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint): Boolean;
var Lines: Cardinal; Step, Delta: Integer;
begin
  if (ssCtrl in Shift) or (ssShift in Shift) or
    (VertScrollBar.Range <= ClientHeight) then
    Exit(inherited DoMouseWheel(Shift, WheelDelta, MousePos));
  // AutoScroll is deliberately disabled: the panel supplies its own range.
  // TScrollBox's automatic wheel handling does not cover that arrangement.
  Lines := 3;
  SystemParametersInfo(SPI_GETWHEELSCROLLLINES, 0, @Lines, 0);
  if Lines = WHEEL_PAGESCROLL then Step := ClientHeight
  else Step := Integer(Min(Lines,100)) * Max(1, Abs(Font.Height));
  Inc(FWheelRemainder, WheelDelta * Step);
  Delta := FWheelRemainder div WHEEL_DELTA;
  FWheelRemainder := FWheelRemainder mod WHEEL_DELTA;
  VertScrollBar.Position := VertScrollBar.Position - Delta;
  Result := True;
end;

procedure TInfoPreviewViewport.WndProc(var Message: TMessage);
begin
  if not DeferInfoPreviewPaint(Self, Message) then inherited;
end;

procedure TInfoPreviewMemo.WndProc(var Message: TMessage);
var Scroll: TScrollInfo; Delta: SmallInt; BeforeLine: LRESULT;
begin
  if (Message.Msg = WM_MOUSEWHEEL) and
    (Message.WParam and (MK_CONTROL or MK_SHIFT) = 0) then
  begin
    Scroll := Default(TScrollInfo);
    Scroll.cbSize := SizeOf(Scroll);
    Scroll.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
    Delta := SmallInt(HiWord(Message.WParam));
    if GetScrollInfo(Handle, SB_VERT, Scroll) and
      (((Delta > 0) and (Scroll.nPos > Scroll.nMin)) or
       ((Delta < 0) and (Scroll.nPos < Scroll.nMax - Integer(Scroll.nPage) + 1))) then
    begin
      // Scroll the native edit under the pointer without moving keyboard
      // focus away from the book list. At its edge, bubble to the viewport.
      BeforeLine := Perform(EM_GETFIRSTVISIBLELINE,0,0);
      DefaultHandler(Message);
      if (Perform(EM_GETFIRSTVISIBLELINE,0,0) <> BeforeLine) or
        (Abs(Integer(Delta)) < WHEEL_DELTA) then
      begin
        Message.Result := 1;
        Exit;
      end;
    end;
    if Assigned(Parent) and (Parent.Parent is TInfoPreviewViewport) then
    begin
      Message.Result := Parent.Parent.Perform(WM_MOUSEWHEEL,Message.WParam,Message.LParam);
      Exit;
    end;
  end;
  if (Message.Msg=WM_SETTEXT) or (Message.Msg=CM_TEXTCHANGED) then FPreviewTextKnown:=False;
  if not DeferInfoPreviewPaint(Self, Message) then inherited;
end;

procedure TInfoPreviewMemo.SetPreviewText(const Value: string);
begin
  // Avoid querying the native edit for every book; external text changes and
  // handle restoration invalidate the last value through the normal messages.
  if FPreviewTextKnown and (FPreviewText=Value) then Exit;
  if FPreviewTextKnown or (Text<>Value) then Text:=Value;
  FPreviewText:=Value;
  FPreviewTextKnown:=True;
end;

procedure TInfoDetailsButton.CMVisibleChanged(var Message: TMessage);
begin
  if (Owner is TInfoPanel) and not (csDestroying in Owner.ComponentState) and
    (TInfoPanel(Owner).FUpdateCount > 0) and not FFlushingVisibility then
  begin
    // Visible already contains the final requested logical value. Defer only
    // the native show/hide while the panel is applying a book-selection batch.
    FVisibilityPending := True;
    Exit;
  end;
  inherited;
  if (Owner is TInfoPanel) and not (csDestroying in Owner.ComponentState) then
    TInfoPanel(Owner).LayoutControls;
end;

procedure TInfoDetailsButton.FlushVisibility;
begin
  if not FVisibilityPending then Exit;
  FVisibilityPending := False; FFlushingVisibility := True;
  try Perform(CM_VISIBLECHANGED, 0, 0);
  finally FFlushingVisibility := False; end;
end;

procedure TInfoDetailsButton.CMFontChanged(var Message: TMessage);
begin
  inherited;
  if (Owner is TInfoPanel) and not (csDestroying in Owner.ComponentState) then
    TInfoPanel(Owner).LayoutControls;
end;

procedure TInfoDetailsButton.CMTextChanged(var Message: TMessage);
begin
  inherited;
  if (Owner is TInfoPanel) and not (csDestroying in Owner.ComponentState) then
    TInfoPanel(Owner).LayoutControls;
end;

procedure TPublisherSeriesLinkLabel.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or $00000004; // LWS_NOPREFIX: literal ampersands in titles.
end;

procedure TInfoPanel.CopyToClipboard(Sender: TObject);
var Item: TListItem;
begin
  Item := FFb2Info.Selected;
  // The context menu and its shortcut can also be invoked over empty space.
  if not Assigned(Item) then Exit;
  if Item.SubItems.Count = 0 then Exit;
  Clipboard.AsText := Item.SubItems[0];
end;

constructor TInfoPanel.Create(AOwner: TComponent);
var
  Item: TMenuItem;
  I: Integer;
begin
  inherited Create(AOwner);
  FPendingTexts := TDictionary<TControl, string>.Create;
  for I := Low(FLinkMetrics) to High(FLinkMetrics) do
    FLinkMetrics[I].Font := TFont.Create;
  for I := Low(FTextMetrics) to High(FTextMetrics) do
    FTextMetrics[I].Font := TFont.Create;

  FMenu := TPopupMenu.Create(Self);
  Item := TMenuItem.Create(Self);
  Item.Caption := rsrtCopyLabel;
  Item.ShortCut := TextToShortCut('Ctrl+C');
  Item.OnClick :=  CopyToClipboard;
  FMenu.Items.Add(Item);

  SetBounds(0, 0, 500, 200);

  BevelOuter := bvNone;

  // The outer cover and viewport share one explicit layout. Changing an
  // alLeft cover from inside an alClient resize can otherwise leave the
  // viewport at the old cover edge until another realignment occurs.
  FCover := TInfoCoverImage.Create(Self);
  FCover.Parent := Self;
  FCover.SetBounds(0, 0, GetCoverWidth(200), 200);
  FCover.Align := alNone;
  FCover.AlignWithMargins := True;
  FCover.Margins.SetBounds(PanelPadding, PanelPadding, 0, PanelPadding);
  FCover.Center := True;
  FCover.Proportional := True;
  FCover.Stretch := True;

  FInfoViewport := TInfoPreviewViewport.Create(Self);
  FInfoViewport.Parent := Self;
  FInfoViewport.Align := alNone;
  // This private viewport has one explicitly laid-out content panel and no
  // horizontal scrolling. Set its final logical extent in LayoutControls;
  // automatic range scans otherwise repaint styled scrollbars twice even
  // when scrolling the same unchanged content through AlignControls.
  FInfoViewport.AutoScroll := False;
  FInfoViewport.AlignWithMargins := True;
  FInfoViewport.Margins.SetBounds(CoverGap, PanelPadding, PanelPadding, PanelPadding);
  FInfoViewport.BorderStyle := bsNone;
  FInfoViewport.ParentColor := True;
  FInfoViewport.HorzScrollBar.Visible := False;
  FInfoViewport.VertScrollBar.Tracking := True;
  FInfoViewport.VertScrollBar.Smooth := True;
  FInfoPanel := TInfoPreviewContent.Create(Self);
  FInfoPanel.Parent := FInfoViewport;
  FInfoPanel.Align := alTop;
  FInfoPanel.Height := 200;
  FInfoPanel.BevelOuter := bvNone;
  FInfoPanel.ParentColor := True;
  // This solid content surface already paints its complete client area. Do not
  // ask the styled scroll box to paint behind it again for every child repaint
  // and scroll step; normal themed panel/child painting remains unchanged.
  FInfoPanel.ParentBackground := False;

  FTitle := TLabel.Create(FInfoPanel);
  FTitle.Parent := FInfoPanel;
  FTitle.Anchors := [akLeft, akTop, akRight];
  FTitle.AutoSize := False;
  FTitle.Font.Style := [fsBold];

  FAuthors := TMHLLinkLabel.Create(FInfoPanel);
  FAuthors.AutoSize := False;
  FAuthors.Parent := FInfoPanel;
  // SysLink's visual-style flag ignores the chosen font and always draws at theme size.
  FAuthors.UseVisualStyle := False;
  FAuthors.OnLinkClick := OnLinkClicked;

  FSerieLabel := TLabel.Create(FInfoPanel);
  FSerieLabel.Parent := FInfoPanel;
  FSerieLabel.Caption := rstrSerieLabel;
  FSerieLabel.AutoSize := False;
  FSerieLabel.Font.Style := [fsBold];

  FSeries := TMHLLinkLabel.Create(FInfoPanel);
  FSeries.AutoSize := False;
  FSeries.Parent := FInfoPanel;
  FSeries.UseVisualStyle := False;
  FSeries.OnLinkClick := OnLinkClicked;

  FPublisherSerieLabel := TLabel.Create(FInfoPanel);
  FPublisherSerieLabel.Parent := FInfoPanel;
  FPublisherSerieLabel.Caption := rstrPublisherSeriesLabel;
  FPublisherSerieLabel.AutoSize := False;
  FPublisherSerieLabel.Font.Style := [fsBold];
  FPublisherSerieLabel.Visible := False;

  FPublisherSeries := TLabel.Create(FInfoPanel);
  FPublisherSeries.Parent := FInfoPanel;
  FPublisherSeries.AutoSize := False;
  FPublisherSeries.WordWrap := True;
  FPublisherSeries.ShowAccelChar := False;
  FPublisherSeries.Visible := False;
  FPublisherSeriesLinks := TPublisherSeriesLinkLabel.Create(FInfoPanel);
  FPublisherSeriesLinks.Parent := FInfoPanel;
  FPublisherSeriesLinks.AutoSize := False;
  FPublisherSeriesLinks.UseVisualStyle := False;
  FPublisherSeriesLinks.Visible := False;
  FPublisherSeriesLinks.OnLinkClick := OnLinkClicked;

  FGenreLabel := TLabel.Create(FInfoPanel);
  FGenreLabel.Parent := FInfoPanel;
  FGenreLabel.Caption := rstrGenreLabel;
  FGenreLabel.AutoSize := False;
  FGenreLabel.Font.Style := [fsBold];

  FGenres := TMHLLinkLabel.Create(FInfoPanel);
  FGenres.AutoSize := False;
  FGenres.Parent := FInfoPanel;
  FGenres.UseVisualStyle := False;
  FGenres.OnLinkClick := OnLinkClicked;

  FGallery := TBookGallery.Create(Self);
  FGallery.Parent := FInfoPanel;
  FGallery.InlinePreview:=True;
  FGallery.OnLayout := InfoPanelResize;
  FGalleryToggle:=TButton.Create(Self); FGalleryToggle.Parent:=FInfoPanel;
  FGalleryToggle.Name:='BookGalleryToggle'; FGalleryToggle.Caption:='Иллюстрации ▸';
  FGalleryToggle.OnClick:=GalleryToggleClick; FGalleryToggle.Visible:=False;
  FGalleryToggle.Hint:='Показать миниатюры; щёлкните по изображению, чтобы открыть его крупно';
  FGalleryToggle.ShowHint:=True;

  FReadingSupport:=TLabel.Create(FInfoPanel); FReadingSupport.Parent:=FInfoPanel;
  FReadingSupport.AutoSize:=False; FReadingSupport.WordWrap:=True; FReadingSupport.ShowAccelChar:=False;
  FReadingSupport.Visible:=False;
  FPreviewStatus:=TLabel.Create(FInfoPanel); FPreviewStatus.Parent:=FInfoPanel;
  FPreviewStatus.AutoSize:=False; FPreviewStatus.WordWrap:=True;
  FPreviewStatus.ShowAccelChar:=False; FPreviewStatus.Font.Color:=clGrayText;
  FPreviewStatus.Visible:=False;

  FAnnotation := TInfoPreviewMemo.Create(FInfoPanel);
  FAnnotation.Parent := FInfoPanel;
  FAnnotation.Anchors := [akLeft, akTop];
  FAnnotation.BorderStyle := bsNone;
  FAnnotation.ParentColor := True;
  FAnnotation.ReadOnly := True;
  FAnnotation.TextHint := rstrNoAnnotationHint;
  FAnnotation.ScrollBars := ssVertical;
  FShowAnnotation := True;

  FKeywords := TLabel.Create(FInfoPanel);
  FKeywords.Parent := FInfoPanel;
  FKeywords.Name := 'BookPreviewKeywords';
  FKeywords.AutoSize := False;
  FKeywords.ShowAccelChar := False;
  FKeywords.EllipsisPosition := epEndEllipsis;
  FKeywords.ShowHint := True;
  FKeywords.Visible := False;

  FFb2Info := TListView.Create(FInfoPanel);

  with FFb2Info do
  begin
    Parent := FInfoPanel;
    BorderStyle := bsNone;
    ParentColor := True;
    with Columns.Add do begin
      Caption := rsrtFiledLabel;
      Width := 175;
    end;
    with Columns.Add do begin
      Caption := rsrtValueLabel;
      AutoSize := True;
    end;
    ColumnClick := False;
    GroupView := True;
    ReadOnly := True;
    RowSelect := True;
    TabOrder := 0;
    ViewStyle := vsReport;
    Anchors := [akLeft, akTop];
    Visible := False;
    PopupMenu := FMenu;
  end;


  FDetailsButton := TInfoDetailsButton.Create(Self);
  // The action stays outside the scrolling metadata and annotation content.
  FDetailsButton.Parent := Self;
  FDetailsButton.Caption := 'Информация о книге';
  FDetailsButton.Visible := False;

  FReadingProgress := TPaintBox.Create(Self);
  FReadingProgress.Name := 'BookReadingProgress';
  FReadingProgress.Visible := False;
  FReadingProgress.Parent := Self;
  FReadingProgress.ShowHint := True;
  FReadingProgress.OnPaint := PaintReadingProgress;

  FReviewsButton := TInfoDetailsButton.Create(Self);
  FReviewsButton.Visible := False;
  FReviewsButton.Parent := Self;
  FReviewsButton.Name := 'BookReviewsToggle';
  FReviewsButton.Caption := 'Отзывы';
  FReviewsButton.OnClick := ReviewsToggleClick;
  FReviews := TInfoPreviewMemo.Create(Self);
  FReviews.Visible := False;
  FReviews.Parent := Self;
  FReviews.Name := 'BookSavedReviews';
  FReviews.BorderStyle := bsNone;
  FReviews.ParentColor := True;
  FReviews.ReadOnly := True;
  FReviews.ScrollBars := ssVertical;
  FReviewDownload := TButton.Create(Self);
  FReviewDownload.Visible := False;
  FReviewDownload.Parent := Self;
  FReviewDownload.Name := 'BookReviewDownload';
  FReviewDownload.Caption := 'Загрузить';
  FReviewDownload.OnClick := ReviewDownloadClick;
  FReviewStatus := TLabel.Create(Self);
  FReviewStatus.Visible := False;
  FReviewStatus.Parent := Self;
  FReviewStatus.Name := 'BookReviewStatus';
  FReviewStatus.AutoSize := False;
  FReviewStatus.Layout := tlCenter;
  FReviewStatus.EllipsisPosition := epEndEllipsis;
  FReviewStatus.ShowHint := True;

  if csDesigning in ComponentState then
  begin
    FTitle.Caption := 'Название книги';
    FAuthors.Caption := '<a>Автор книги</a> <a>Автор книги</a>';
    FSeries.Caption := '<a>Название серии</a>';
    FGenres.Caption := '<a>Название жанра</a> <a>Название жанра</a> <a>Название жанра</a>';
  end;

  FTitle.SetBounds(0, 0, 300, 20);
  FAuthors.SetBounds(0, 20, 300, 20);
  FSerieLabel.SetBounds(0, 40, 70, 20);  FSeries.SetBounds(70, 40, 140, 20);
  FGenreLabel.SetBounds(0, 60, 70, 20);  FGenres.SetBounds(70, 60, 140, 20);
  FAnnotation.SetBounds(0, 80, 300, 120);
  FFb2Info.SetBounds(0, 80, 300, 120);

  Constraints.MinHeight := 150;
  FInfoPanel.OnResize := InfoPanelResize;
  FInfoViewport.OnResize := InfoPanelResize;
  LayoutControls;
end;

destructor TInfoPanel.Destroy;
var I: Integer;
begin
  ConfigureReviews(nil);
  inherited;
  FPendingTexts.Free;
  for I := Low(FLinkMetrics) to High(FLinkMetrics) do FLinkMetrics[I].Font.Free;
  for I := Low(FTextMetrics) to High(FTextMetrics) do FTextMetrics[I].Font.Free;
end;

procedure TInfoPanel.ApplyInfoText(Control: TControl; const Value: string);
begin
  // Use each public setter so its own text cache/notifications stay intact.
  if Control is TInfoPreviewMemo then TInfoPreviewMemo(Control).SetPreviewText(Value)
  else if Control is TMemo then
  begin
    if TMemo(Control).Text <> Value then TMemo(Control).Text := Value;
  end
  else if Control is TMHLLinkLabel then
  begin
    if TMHLLinkLabel(Control).Caption <> Value then TMHLLinkLabel(Control).Caption := Value;
  end
  else if Control is TLabel then
  begin
    if TLabel(Control).Caption <> Value then TLabel(Control).Caption := Value;
  end
  else raise EArgumentException.Create('Unsupported book-preview text control');
  if Control = FAnnotation then
    if FAnnotation.HandleAllocated then
      // SelStart=0 temporarily selects the entire old range before SelLength
      // clears it. Reset both ends together, without a second selection pass.
      SendMessage(FAnnotation.Handle, EM_SETSEL, 0, 0);
end;

procedure TInfoPanel.SetInfoText(Control: TControl; const Value: string);
begin
  if FUpdateCount > 0 then FPendingTexts.AddOrSetValue(Control, Value)
  else ApplyInfoText(Control, Value);
end;

function TInfoPanel.InfoText(Control: TControl): string;
begin
  if FPendingTexts.TryGetValue(Control, Result) then Exit;
  if Control is TMemo then Result := TMemo(Control).Text
  else if Control is TMHLLinkLabel then Result := TMHLLinkLabel(Control).Caption
  else if Control is TLabel then Result := TLabel(Control).Caption
  else raise EArgumentException.Create('Unsupported book-preview text control');
end;

procedure TInfoPanel.FlushInfoTexts(MemosOnly: Boolean);
var Item: TPair<TControl, string>;
begin
  for Item in FPendingTexts do
    if (Item.Key is TMemo) = MemosOnly then ApplyInfoText(Item.Key, Item.Value);
  if MemosOnly then FPendingTexts.Clear;
end;

procedure TInfoPanel.ProfileLayout(Stage: TInfoPanelLayoutStage; Starting: Boolean);
begin
  if Assigned(FLayoutProfile) then FLayoutProfile(Self, Stage, Starting);
end;

procedure TInfoPanel.SuspendInfoRedraw;
begin
  FRedrawSuspended := HandleAllocated and IsWindowVisible(Handle);
  if not FRedrawSuspended then Exit;
  FRedrawWindow := Handle;
  FRedrawMemoWindow := 0;
  if FAnnotation.HandleAllocated and IsWindowVisible(FAnnotation.Handle) then
  begin
    FRedrawMemoWindow := FAnnotation.Handle;
    SendMessage(FRedrawMemoWindow, WM_SETREDRAW, 0, 0);
  end;
  // The native memo needs its own redraw lock; leave the other descendants
  // under the single outer-panel lock.
  SendMessage(FRedrawWindow, WM_SETREDRAW, 0, 0);
end;

procedure TInfoPanel.RestoreInfoRedraw;
var RequestedVisible: Boolean;
begin
  if not FRedrawSuspended then Exit;
  if (FRedrawMemoWindow <> 0) and FAnnotation.HandleAllocated and
    (FAnnotation.Handle = FRedrawMemoWindow) then
  begin
    SendMessage(FRedrawMemoWindow, WM_SETREDRAW, 1, 0);
    if not FAnnotation.Showing then ShowWindow(FRedrawMemoWindow, SW_HIDE);
  end;
  FRedrawMemoWindow := 0;
  FRedrawSuspended := False;
  if HandleAllocated and (Handle = FRedrawWindow) then
  begin
    RequestedVisible := Showing;
    SendMessage(FRedrawWindow, WM_SETREDRAW, 1, 0);
    if not RequestedVisible then ShowWindow(FRedrawWindow, SW_HIDE)
    else RedrawWindow(FRedrawWindow, nil, 0,
      RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_ALLCHILDREN);
  end;
  FRedrawWindow := 0;
end;

procedure TInfoPanel.SetBookAnnotationText(const Value: string);
begin
  FContentSizePending:=True;
  SetInfoText(FAnnotation,Value);
  UpdateDetailVisibility;
  LayoutControls;
end;

procedure TInfoPanel.SetBookKeywords(const Value: string);
var Keywords: string;
begin
  Keywords := Trim(Value.Replace(#13#10, ' ').Replace(#13, ' ').Replace(#10, ' '));
  if Keywords <> '' then Keywords := rstrKeywords + ': ' + Keywords;
  FKeywords.Visible := Keywords <> '';
  FKeywords.Hint := Keywords;
  SetInfoText(FKeywords, Keywords);
  FContentSizePending := True;
  LayoutControls;
end;

procedure TInfoPanel.ConfigureReviews(const LoadSavedReview: TLoadSavedBookReview;
  const RequestReview, CancelReview: TProc);
begin
  if Assigned(FCancelReview) then FCancelReview();
  FLoadSavedReview := LoadSavedReview;
  FRequestReview := RequestReview;
  FCancelReview := CancelReview;
  FReviewsButton.Visible := Assigned(FLoadSavedReview);
  FReviewDownload.Enabled := Assigned(FRequestReview);
  FReviewHasText := False;
  SetReviewDownloadState('', False);
end;

procedure TInfoPanel.SetReviewDownloadState(const Status: string; Downloading: Boolean);
begin
  FReviewDownloading := Downloading;
  FReviewStatus.Caption := Status;
  FReviewStatus.Hint := Status;
  if Downloading then FReviewDownload.Caption := 'Отменить'
  else if FReviewHasText then FReviewDownload.Caption := 'Обновить'
  else FReviewDownload.Caption := 'Загрузить';
end;

procedure TInfoPanel.ReviewDownloadClick(Sender: TObject);
begin
  if Assigned(FRequestReview) then FRequestReview();
end;

function TInfoPanel.GetReviewsVisible: Boolean;
begin
  Result := FReviews.Visible;
end;

procedure TInfoPanel.SetSavedReview(const Value: string);
begin
  FReviewHasText := Trim(Value) <> '';
  SetReviewDownloadState(FReviewStatus.Caption, FReviewDownloading);
  if not ReviewsVisible then Exit;
  if not FReviewHasText then
    FReviews.Text := 'Сохранённых отзывов нет.'
  else if StartsText('Источник: http', Value) then FReviews.Text := Value
  else
    FReviews.Text := 'Сохранённые отзывы · источник не записан' +
      sLineBreak + sLineBreak + Value;
  FReviews.SelLength := 0;
  FReviews.SelStart := 0;
end;

procedure TInfoPanel.ReviewsToggleClick(Sender: TObject);
begin
  if not Assigned(FLoadSavedReview) then Exit;
  BeginUpdate;
  try
    FReviews.Visible := not FReviews.Visible;
    FInfoViewport.Visible := not FReviews.Visible;
    FReviewDownload.Visible := FReviews.Visible;
    FReviewStatus.Visible := FReviews.Visible;
    if FReviews.Visible then
    begin
      FReviewsButton.Caption := 'Сведения';
      SetSavedReview(FLoadSavedReview());
    end
    else
      FReviewsButton.Caption := 'Отзывы';
  finally EndUpdate; end;
end;

procedure TInfoPanel.SetReadingSupport(const Value: string);
begin SetInfoText(FReadingSupport,Value); FReadingSupport.Visible:=Value<>''; LayoutControls; end;

procedure TInfoPanel.SetReadingProgress(Value: Integer);
var VisibilityChanged: Boolean;
begin
  Value := EnsureRange(Value, 0, 100);
  if FReadingPercent = Value then Exit;
  VisibilityChanged := (FReadingPercent = 0) <> (Value = 0);
  FReadingPercent := Value;
  FReadingProgress.Hint := Format('Прочитано %d%%', [Value]);
  if VisibilityChanged then LayoutControls;
  FReadingProgress.Invalidate;
end;

procedure TInfoPanel.PaintReadingProgress(Sender: TObject);
var Bounds, Fill: TRect;
  Percent: string;
  BoxCanvas: TCanvas;
begin
  BoxCanvas := FReadingProgress.Canvas;
  Bounds := FReadingProgress.ClientRect;
  Fill := Bounds;
  Fill.Right := MulDiv(Fill.Width, FReadingPercent, 100);
  BoxCanvas.Brush.Style := bsSolid;
  if MHLThemeDark then BoxCanvas.Brush.Color := RGB(51,57,64)
  else BoxCanvas.Brush.Color := RGB(230,234,240);
  BoxCanvas.FillRect(Bounds);
  if MHLThemeDark then BoxCanvas.Brush.Color := RGB(57,79,103)
  else BoxCanvas.Brush.Color := RGB(199,220,242);
  BoxCanvas.FillRect(Fill);
  BoxCanvas.Font.Assign(FReadingProgress.Font);
  BoxCanvas.Font.Color := MHLThemeText;
  BoxCanvas.Brush.Style := bsClear;
  Percent := IntToStr(FReadingPercent) + '%';
  DrawText(BoxCanvas.Handle, PChar(Percent), Length(Percent), Bounds,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TInfoPanel.SetPreviewStatus(const Value: string);
begin
  SetInfoText(FPreviewStatus,Value); FPreviewStatus.Visible:=Value<>'';
  LayoutControls;
end;

procedure TInfoPanel.SetPreviewAction(const Caption: string; const Action: TProc);
begin
  FPreviewAction:=Action;
  if not Assigned(FPreviewActionButton) then
  begin
    if not Assigned(Action) then Exit;
    FPreviewActionButton:=TButton.Create(Self);
    FPreviewActionButton.Name:='BookPreviewAction';
    FPreviewActionButton.Visible:=False;
    FPreviewActionButton.Parent:=FInfoPanel;
    FPreviewActionButton.OnClick:=PreviewActionClick;
  end;
  FPreviewActionButton.Caption:=Caption;
  FPreviewActionButton.Visible:=Assigned(Action);
  LayoutControls;
end;

procedure TInfoPanel.PreviewActionClick(Sender: TObject);
var Action: TProc;
begin
  Action:=FPreviewAction;
  if Assigned(Action) then Action();
end;

procedure TInfoPanel.SetCoverSource(const Caption: string; PreferFile: Boolean;
  const ChooseSource: TProc<Boolean>; const ChoosePage, ChooseImage, ResetCover: TProc);
var Available: Boolean;
  function AddAction(const Name, Text: string): TMenuItem;
  begin
    Result := TMenuItem.Create(FCoverSourceMenu);
    Result.Name := Name;
    Result.Caption := Text;
    Result.OnClick := CoverActionSelected;
    FCoverSourceMenu.Items.Add(Result);
  end;
begin
  FChooseCoverSource := ChooseSource;
  FChooseCoverPage := ChoosePage;
  FChooseCoverImage := ChooseImage;
  FResetCover := ResetCover;
  Available := Assigned(ChooseSource) or Assigned(ChoosePage) or Assigned(ChooseImage) or Assigned(ResetCover);
  if not Assigned(FCoverSourceButton) then
  begin
    if not Available then Exit;
    FCoverSourceButton := TButton.Create(Self);
    FCoverSourceButton.Name := 'BookCoverSource';
    FCoverSourceButton.Visible := False;
    FCoverSourceButton.Parent := Self;
    FCoverSourceButton.OnClick := CoverSourceClick;
    FCoverSourceButton.ShowHint := True;

    FCoverSourceMenu := TPopupMenu.Create(Self);
    FCoverSourceMenu.Name := 'BookCoverSourceMenu';
    FCalibreCoverItem := TMenuItem.Create(FCoverSourceMenu);
    FCalibreCoverItem.Caption := 'Из Calibre';
    FCalibreCoverItem.RadioItem := True;
    FCalibreCoverItem.OnClick := CoverSourceSelected;
    FCoverSourceMenu.Items.Add(FCalibreCoverItem);
    FFileCoverItem := TMenuItem.Create(FCoverSourceMenu);
    FFileCoverItem.Caption := 'Из файла книги';
    FFileCoverItem.RadioItem := True;
    FFileCoverItem.OnClick := CoverSourceSelected;
    FCoverSourceMenu.Items.Add(FFileCoverItem);
    FCoverActionsSeparator := AddAction('BookCoverActionsSeparator', '-');
    FCoverPageItem := AddAction('BookScanCoverPage', 'Выбрать страницу…');
    FCoverImageItem := AddAction('BookScanCoverImage', 'Выбрать изображение…');
    FCoverResetItem := AddAction('BookScanCoverReset', 'Выбирать автоматически');
    ApplyMHLControlTheme(FCoverSourceButton);
  end;
  if Available then FCover.PopupMenu := FCoverSourceMenu else FCover.PopupMenu := nil;
  if not Available and not FCoverSourceButton.Visible then Exit;
  FCalibreCoverItem.Visible := Assigned(ChooseSource);
  FFileCoverItem.Visible := Assigned(ChooseSource);
  FCoverPageItem.Visible := Assigned(ChoosePage);
  FCoverImageItem.Visible := Assigned(ChooseImage);
  FCoverResetItem.Visible := Assigned(ResetCover);
  FCoverActionsSeparator.Visible := Assigned(ChooseSource) and
    (FCoverPageItem.Visible or FCoverImageItem.Visible or FCoverResetItem.Visible);
  FCoverSourceCaption := Caption;
  FCoverSourceButton.Caption := Caption;
  FCoverSourceButton.Hint := Caption.TrimRight([' ','▾'])+sLineBreak+'Выбрать обложку для карточки книги';
  FFileCoverItem.Checked := PreferFile;
  FCalibreCoverItem.Checked := not PreferFile;
  FCoverSourceButton.Visible := Available;
  if FUpdateCount=0 then LayoutControls;
end;

procedure TInfoPanel.CoverSourceClick(Sender: TObject);
var Position: TPoint;
begin
  Position := FCoverSourceButton.ClientToScreen(Point(0,FCoverSourceButton.Height));
  FCoverSourceMenu.Popup(Position.X,Position.Y);
end;

procedure TInfoPanel.CoverSourceSelected(Sender: TObject);
var ChooseSource: TProc<Boolean>;
begin
  ChooseSource := FChooseCoverSource;
  if Assigned(ChooseSource) and not TMenuItem(Sender).Checked then
    ChooseSource(Sender=FFileCoverItem);
end;

procedure TInfoPanel.CoverActionSelected(Sender: TObject);
var Action: TProc;
begin
  if Sender = FCoverPageItem then Action := FChooseCoverPage
  else if Sender = FCoverImageItem then Action := FChooseCoverImage
  else Action := FResetCover;
  if Assigned(Action) then Action();
end;

function TInfoPanel.PreviewStatusText: string;
begin Result:=InfoText(FPreviewStatus); end;

procedure TInfoPanel.SetBookAnnotation;
var Text: string;
begin
  Text:='';
  if book<>nil then
    try
      Text:=GetBookAnnotation(book);
    except
      // An unreadable optional description must not block the rest of the preview.
    end;
  SetBookAnnotationText(Text);
end;

procedure TInfoPanel.Resize;
begin
  inherited;
  // OnResize may clamp the shared splitter height. Read the resulting client
  // size, never the cover height left over from the previous alignment pass.
  LayoutControls;
end;

procedure TInfoPanel.CreateWnd;
begin
  inherited;
  LayoutControls;
end;

procedure TInfoPanel.GalleryToggleClick(Sender: TObject);
begin
  FGallery.Expanded:=not FGallery.Expanded;
end;

procedure TInfoPanel.InfoPanelResize(Sender: TObject);
begin
  LayoutControls;
end;

procedure TInfoPanel.CMFontChanged(var Message: TMessage);
begin
  for var I:=Low(FTextMetrics) to High(FTextMetrics) do FTextMetrics[I].Valid:=False;
  inherited;
  LayoutControls;
end;

procedure TInfoPanel.CMShowingChanged(var Message: TMessage);
begin
  inherited;
  if Showing then LayoutControls;
end;

function TInfoPanel.MeasureInfoText(Index: Integer; const Value: string; TextFont: TFont;
  AvailableWidth: Integer = 0): TSize;
var Bounds: TRect;
begin
  with FTextMetrics[Index] do
  begin
    if Valid and (Width=AvailableWidth) and (Text=Value) and
      InfoFontsEqual(Font,TextFont) then Exit(Size);
    Valid:=False;
    Canvas.Font.Assign(TextFont);
    if AvailableWidth=0 then Result:=Canvas.TextExtent(Value)
    else
    begin
      Bounds:=Rect(0,0,Max(1,AvailableWidth),0);
      DrawText(Canvas.Handle,PChar(Value),Length(Value),Bounds,DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
      Result:=TSize.Create(Bounds.Width,Bounds.Height);
    end;
    Width:=AvailableWidth; Text:=Value;
    Font.Assign(TextFont); Size:=Result; Valid:=True;
  end;
end;

procedure TInfoPanel.PrepareViewportLayout(out FooterH, FooterW: Integer);
var LayoutPPI, Padding, Gap, ViewportBottom, CoverW, CoverH, InfoLeft, SourceH, SourceW: Integer;
  Caption: string;
  ShowSource: Boolean;
begin
  FooterH:=0; FooterW:=0;
  if not Assigned(Parent) or
    (not Showing and not (csDesigning in ComponentState)) then Exit;
  // Font.PixelsPerInch also follows ScaleForPPI when VCL CurrentPPI has not
  // caught up during a resize notification. Measure the actual button font.
  LayoutPPI := Max(1, Font.PixelsPerInch);
  Padding := MulDiv(PanelPadding, LayoutPPI, 96);
  Gap := MulDiv(AnnotationGap, LayoutPPI, 96);
  ViewportBottom := Padding;
  if FDetailsButton.Visible then
  begin
    FooterH := Max(MulDiv(32, LayoutPPI, 96),
      MeasureInfoText(0,'Wg',FDetailsButton.Font).cy + MulDiv(12, LayoutPPI, 96));
    FooterW := Max(MulDiv(180, LayoutPPI, 96),
      MeasureInfoText(1,FDetailsButton.Caption,FDetailsButton.Font).cx + MulDiv(24, LayoutPPI, 96));
    if Assigned(FReviewsButton) and FReviewsButton.Visible then
      Inc(FooterW, MulDiv(ReviewsButtonWidth, LayoutPPI, 96) + Gap);
    Inc(ViewportBottom, FooterH + Gap);
  end
  else
  begin
    FooterH := 0;
    FooterW := 0;
  end;
  // A tall, narrow preview must leave enough horizontal room for the full
  // action caption. The image remains proportional inside its original-height
  // container; only its available width is reduced when space is scarce.
  CoverH := Max(0, ClientHeight - FCover.Margins.Top - FCover.Margins.Bottom);
  CoverW := GetCoverWidth(CoverH);
  if FDetailsButton.Visible and FCover.Visible then
    CoverW := Min(CoverW, Max(0, ClientWidth - FCover.Margins.Left - FCover.Margins.Right -
      FInfoViewport.Margins.Left - FInfoViewport.Margins.Right - FooterW));
  if Assigned(FCoverSourceButton) then
  begin
    SourceH := MulDiv(24,LayoutPPI,96);
    ShowSource := Assigned(FChooseCoverSource) and FCover.Visible and
      (CoverH>=2*SourceH) and (CoverW>=MulDiv(24,LayoutPPI,96));
    if ShowSource then
    begin
      SourceW := Min(CoverW,MulDiv(160,LayoutPPI,96));
      Caption := FCoverSourceCaption;
      if SourceW<MulDiv(67,LayoutPPI,96) then Caption := '▾'
      else if SourceW<MulDiv(115,LayoutPPI,96) then
      begin
        if FCalibreCoverItem.Checked then Caption := 'Calibre ▾' else Caption := 'Из файла ▾';
      end;
      if FCoverSourceButton.Caption<>Caption then FCoverSourceButton.Caption := Caption;
      FCoverSourceButton.SetBounds(FCover.Margins.Left+(CoverW-SourceW) div 2,
        FCover.Margins.Top+CoverH-SourceH,SourceW,SourceH);
      Dec(CoverH,SourceH+MulDiv(4,LayoutPPI,96));
    end;
    FCoverSourceButton.Visible := ShowSource;
  end;
  FCover.SetBounds(FCover.Margins.Left, FCover.Margins.Top, CoverW,CoverH);
  InfoLeft := FInfoViewport.Margins.Left;
  if FCover.Visible then Inc(InfoLeft, FCover.BoundsRect.Right + FCover.Margins.Right);
  FInfoViewport.Margins.Bottom := ViewportBottom;
  FInfoViewport.SetBounds(InfoLeft, FInfoViewport.Margins.Top,
    Max(0, ClientWidth - InfoLeft - FInfoViewport.Margins.Right),
    Max(0, ClientHeight - FInfoViewport.Margins.Top - ViewportBottom));
end;

procedure TInfoPanel.LayoutControls;
var
  RowH, LinkH, LinkW, Gap, LblW, W, H, Y, DetailH, Pass: Integer;
  LayoutPPI, FooterH, FooterW, Padding, MetaW, BaseY, DetailY, ButtonH, DesiredDetailH,
    ReviewW, ButtonY, ProgressLeft, ProgressW, ProgressH: Integer;
  ProgressText: TSize;
  ShowProgress, GallerySide: Boolean;
  function LinkHeight(Link: TMHLLinkLabel; AvailableWidth: Integer; out LinkWidth: Integer): Integer;
  var
    IdealSize: TSize;
    Index, Slot: Integer;
    NativeWindow: HWND;
    CurrentCaption: string;
  begin
    Result := RowH; LinkWidth:=Max(0,AvailableWidth);
    if not HandleAllocated or (AvailableWidth <= 0) then Exit;
    CurrentCaption := Link.Caption;
    if CurrentCaption = '' then Exit;
    if Link = FAuthors then Index := 0
    else if Link = FSeries then Index := 1
    else if Link = FGenres then Index := 2
    else Index := 3;
    NativeWindow := Link.Handle;
    // A cached measurement never authorizes a stale actual native font.
    if HFONT(SendMessage(NativeWindow, WM_GETFONT, 0, 0)) <> Link.Font.Handle then
    begin
      SendMessage(NativeWindow, WM_SETFONT, WPARAM(Link.Font.Handle), 0);
      FLinkMetrics[Index].Valid := False;
    end;
    with FLinkMetrics[Index] do
    begin
      // Four fixed link controls, two recent wrapping widths each. Text/font/
      // DPI/handle/theme changes invalidate both slots; no per-book cache grows.
      if not Valid or (Caption <> CurrentCaption) or
        (Window <> NativeWindow) or
        (PPI <> LayoutPPI) or (RowHeight <> RowH) or (Dark <> MHLThemeDark) or
        (VisualStyle <> Link.UseVisualStyle) or not InfoFontsEqual(Font, Link.Font) then
      begin
        Valid := False;
        Caption := CurrentCaption;
        Window := NativeWindow;
        PPI := LayoutPPI; RowHeight := RowH; Dark := MHLThemeDark;
        VisualStyle := Link.UseVisualStyle; Font.Assign(Link.Font);
        Widths[0] := -1; Widths[1] := -1; NextSlot := 0;
        NaturalWidth:=0;
        IdealSize:=Default(TSize);
        // SysLink measures entities, bidirectional text and fallback fonts.
        // Its returned cx is the actual space needed under this wide limit.
        SendMessage(NativeWindow,LM_GETIDEALSIZE,32767,LPARAM(@IdealSize));
        if IdealSize.cx>0 then NaturalWidth:=IdealSize.cx+MulDiv(2,LayoutPPI,96);
        Valid := True;
      end;
      // Short links need only their text width. Keeping that native window
      // stable avoids a full SysLink reflow when the cover/scrollbar changes.
      // Long links still receive every available pixel and wrap normally.
      if NaturalWidth>0 then AvailableWidth:=Min(AvailableWidth,NaturalWidth);
      LinkWidth:=AvailableWidth;
      for Slot := 0 to 1 do
        if Widths[Slot] = AvailableWidth then Exit(Heights[Slot]);
      IdealSize.cx := 0; IdealSize.cy := 0;
      SendMessage(NativeWindow, LM_GETIDEALSIZE, AvailableWidth, LPARAM(@IdealSize));
      Result := Max(RowH, IdealSize.cy + MulDiv(RowSpacing, LayoutPPI, 96));
      Widths[NextSlot] := AvailableWidth; Heights[NextSlot] := Result;
      NextSlot := 1 - NextSlot;
    end;
  end;

  procedure UseMeasuredFont(LabelControl: TLabel);
  begin
    if not InfoFontsEqual(LabelControl.Font, Canvas.Font) then
      LabelControl.Font.Assign(Canvas.Font);
  end;

begin
  if (csDestroying in ComponentState) or (FUpdateCount > 0) or FUpdatingLayout or not Assigned(FFb2Info) or
    not Assigned(FDetailsButton) or not Assigned(FReadingProgress) or not Assigned(Parent) then
    Exit;
  // Hidden tabs retain their book/font state; measure their final viewport
  // when VCL shows them, instead of laying out all six tabs on every DPI pass.
  if not Showing and not (csDesigning in ComponentState) then Exit;

  // Reading client bounds may create child windows and trigger OnResize.
  // Keep the guard set through those reads and scrollbar-related realignment.
  FUpdatingLayout := True;
  ProfileLayout(ipsLayout, True);
  try
    ProfileLayout(ipsFooter, True);
    try
    PrepareViewportLayout(FooterH, FooterW);
    LayoutPPI := Max(1, Font.PixelsPerInch);
    Padding := MulDiv(PanelPadding, LayoutPPI, 96);
    if FDetailsButton.Visible then
    begin
      FooterW := Min(FInfoViewport.Width, FooterW);
      ButtonY := Max(0, ClientHeight - Padding - FooterH);
      if Assigned(FReviewsButton) and FReviewsButton.Visible then
      begin
        Gap := MulDiv(AnnotationGap, LayoutPPI, 96);
        ReviewW := Min(MulDiv(ReviewsButtonWidth, LayoutPPI, 96), FooterW div 3);
        Gap := Min(Gap, FooterW - ReviewW);
        Dec(FooterW, ReviewW + Gap);
        FReviewsButton.SetBounds(FInfoViewport.Left + FooterW + Gap, ButtonY, ReviewW, FooterH);
      end;
      FDetailsButton.SetBounds(FInfoViewport.Left, ButtonY, FooterW, FooterH);
    end;
    ShowProgress := False;
    if FDetailsButton.Visible and (FReadingPercent > 0) then
    begin
      ProgressLeft := FDetailsButton.BoundsRect.Right;
      if FReviewsButton.Visible then ProgressLeft := FReviewsButton.BoundsRect.Right;
      Inc(ProgressLeft, MulDiv(AnnotationGap, LayoutPPI, 96));
      ProgressText := MeasureInfoText(10, '100%', FReadingProgress.Font);
      ProgressW := Max(MulDiv(60, LayoutPPI, 96), ProgressText.cx + MulDiv(12, LayoutPPI, 96));
      ProgressH := Min(FooterH, Max(MulDiv(20, LayoutPPI, 96), ProgressText.cy + MulDiv(4, LayoutPPI, 96)));
      if ProgressLeft + ProgressW <= FInfoViewport.BoundsRect.Right then
      begin
        FReadingProgress.SetBounds(ProgressLeft, ButtonY + (FooterH - ProgressH) div 2, ProgressW, ProgressH);
        ShowProgress := True;
      end;
    end;
    FReadingProgress.Visible := ShowProgress;
    if Assigned(FReviews) and FReviews.Visible then
    begin
      Gap := MulDiv(AnnotationGap, LayoutPPI, 96);
      ButtonH := Min(FInfoViewport.Height, MulDiv(30, LayoutPPI, 96));
      ReviewW := Min(FInfoViewport.Width, MulDiv(112, LayoutPPI, 96));
      FReviewDownload.SetBounds(FInfoViewport.Left, FInfoViewport.Top, ReviewW, ButtonH);
      FReviewStatus.SetBounds(FInfoViewport.Left + ReviewW + Gap, FInfoViewport.Top,
        Max(0, FInfoViewport.Width - ReviewW - Gap), ButtonH);
      FReviews.SetBounds(FInfoViewport.Left, FInfoViewport.Top + ButtonH + Gap,
        FInfoViewport.Width, Max(0, FInfoViewport.Height - ButtonH - Gap));
    end;
    finally ProfileLayout(ipsFooter, False); end;

    for Pass := 1 to 3 do
    begin
      ProfileLayout(ipsLayoutPass, True);
      FInfoPanel.DisableAlign;
      FInfoViewport.DisableAlign;
      try
      W := FInfoPanel.ClientWidth;
      H := FInfoViewport.ClientHeight;
      if (W <= 0) or (H <= 0) then
        Exit;

      // Bold captions do not inherit the parent font after Font.Style is set.
      // Build the desired font once without toggling each control to regular
      // and back to bold on every resize/selection.
      Canvas.Font.Assign(FInfoPanel.Font);
      Canvas.Font.Style := [fsBold];
      UseMeasuredFont(FTitle);
      UseMeasuredFont(FSerieLabel);
      UseMeasuredFont(FGenreLabel);
      UseMeasuredFont(FPublisherSerieLabel);
      RowH := MeasureInfoText(2,'Wg',FTitle.Font).cy + MulDiv(RowSpacing, LayoutPPI, 96);
      Gap := MulDiv(AnnotationGap, LayoutPPI, 96);
      LblW := Max(MulDiv(LabelColumn, LayoutPPI, 96),
        Max(MeasureInfoText(3,FSerieLabel.Caption,FSerieLabel.Font).cx,
          MeasureInfoText(4,FGenreLabel.Caption,FGenreLabel.Font).cx) + Gap);
      if FPublisherSerieLabel.Visible then
        LblW := Max(LblW, MeasureInfoText(5,FPublisherSerieLabel.Caption,FPublisherSerieLabel.Font).cx + Gap);
      LblW := Min(LblW, W);

      GallerySide:=FGallery.Visible and FGallery.Expanded and (W>=MulDiv(600,LayoutPPI,96));
      MetaW:=W;
      if GallerySide then
        MetaW:=Min(MulDiv(420,LayoutPPI,96),(W-Gap) div 2);
      FGalleryToggle.Visible:=FGallery.Visible;
      if FGallery.Expanded then FGalleryToggle.Caption:=FGallery.Title+' ▾'
      else FGalleryToggle.Caption:=FGallery.Title+' ▸';
      ProfileLayout(ipsLinkBounds, True);
      try
      Y := 0;
      FTitle.SetBounds(0, Y, W, RowH);
      Inc(Y, RowH);
      LinkH := LinkHeight(FAuthors, W, LinkW);
      FAuthors.SetBounds(0, Y, LinkW, LinkH);
      Inc(Y, LinkH);
      LinkH := LinkHeight(FSeries, Max(0,W - LblW), LinkW);
      FSerieLabel.SetBounds(0, Y, LblW, RowH);
      FSeries.SetBounds(LblW, Y, LinkW, LinkH);
      Inc(Y, LinkH);
      if FPublisherSeriesLinks.Visible then
      begin
        LinkH := LinkHeight(FPublisherSeriesLinks, Max(0,W - LblW), LinkW);
        FPublisherSerieLabel.SetBounds(0, Y, LblW, RowH);
        FPublisherSeriesLinks.SetBounds(LblW, Y, LinkW, LinkH);
        Inc(Y, LinkH);
      end
      else if FPublisherSeries.Visible then
      begin
        LinkH := Max(RowH, MeasureInfoText(6,FPublisherSeries.Caption,FPublisherSeries.Font,
          Max(1,W-LblW)).cy + MulDiv(RowSpacing, LayoutPPI, 96));
        FPublisherSerieLabel.SetBounds(0, Y, LblW, RowH);
        FPublisherSeries.SetBounds(LblW, Y, Max(0,W - LblW), LinkH);
        Inc(Y, LinkH);
      end;
      LinkH := LinkHeight(FGenres, Max(0,W - LblW), LinkW);
      FGenreLabel.SetBounds(0, Y, LblW, RowH);
      FGenres.SetBounds(LblW, Y, LinkW, LinkH);
      Inc(Y, LinkH + Gap);
      if Assigned(FPreviewActionButton) and FPreviewActionButton.Visible then
      begin
        ButtonH:=Max(MulDiv(28,LayoutPPI,96),RowH+MulDiv(12,LayoutPPI,96));
        FPreviewActionButton.SetBounds(0,Y,Min(MetaW,MulDiv(164,LayoutPPI,96)),ButtonH);
        Inc(Y,ButtonH+Gap);
      end;
      DetailY:=Y;
      BaseY:=Y;
      if FReadingSupport.Visible then
      begin
        Canvas.Font.Assign(FInfoPanel.Font);
        if MHLThemeDark then Canvas.Font.Color:=RGB(146,180,153) else Canvas.Font.Color:=$0063482E;
        UseMeasuredFont(FReadingSupport);
        LinkH:=Max(RowH,MeasureInfoText(7,FReadingSupport.Caption,FReadingSupport.Font,MetaW).cy);
        FReadingSupport.SetBounds(0,Y,MetaW,LinkH); Inc(Y,LinkH+Gap);
        Inc(BaseY,Max(RowH,MeasureInfoText(7,FReadingSupport.Caption,FReadingSupport.Font,W).cy)+Gap);
      end;
      if FPreviewStatus.Visible then
      begin
        Canvas.Font.Assign(FInfoPanel.Font);
        if MHLThemeDark then Canvas.Font.Color:=RGB(150,152,156) else Canvas.Font.Color:=clGrayText;
        UseMeasuredFont(FPreviewStatus);
        LinkH:=Max(RowH,MeasureInfoText(8,FPreviewStatus.Caption,FPreviewStatus.Font,MetaW).cy);
        FPreviewStatus.SetBounds(0,Y,MetaW,LinkH); Inc(Y,LinkH+Gap);
        Inc(BaseY,Max(RowH,MeasureInfoText(8,FPreviewStatus.Caption,FPreviewStatus.Font,W).cy)+Gap);
      end;
      if FGallery.Visible then
      begin
        ButtonH:=Max(MulDiv(28,LayoutPPI,96),
          MeasureInfoText(0,'Wg',FGalleryToggle.Font).cy+MulDiv(12,LayoutPPI,96));
        FGalleryToggle.SetBounds(0,Y,Min(MetaW,MulDiv(220,LayoutPPI,96)),ButtonH);
        Inc(Y,ButtonH+Gap);
        Inc(BaseY,ButtonH+Gap);
      end;
      if GallerySide then
        FGallery.SetBounds(MetaW+Gap,DetailY,W-MetaW-Gap,Max(MulDiv(176,LayoutPPI,96),H-DetailY))
      else if FGallery.Visible and FGallery.Expanded then
      begin
        // Keep the taller thumbnails within the existing scroll viewport.
        // Expansion is excluded from automatic outer panel sizing.
        FGallery.SetBounds(0,Y,W,MulDiv(176,LayoutPPI,96));
        Inc(Y,FGallery.Height+Gap);
      end
      else FGallery.SetBounds(0,0,0,0);
      finally ProfileLayout(ipsLinkBounds, False); end;
      ProfileLayout(ipsDetailBounds, True);
      try
      if FKeywords.Visible then
      begin
        Inc(Y, RowH + Gap);
        Inc(BaseY, RowH + Gap);
      end;
      // Even a very short panel must not leave the old annotation over the links.
      DesiredDetailH:=0;
      if FAnnotation.Visible or FFb2Info.Visible then
      begin
        DesiredDetailH:=MulDiv(80,LayoutPPI,96);
        if FAnnotation.Visible and (InfoText(FAnnotation)<>'') then
          DesiredDetailH:=EnsureRange(MeasureInfoText(9,Copy(InfoText(FAnnotation),1,16384),
            FAnnotation.Font,W).cy+Gap,DesiredDetailH,MulDiv(180,LayoutPPI,96));
      end;
      FPreferredHeight:=FInfoViewport.Margins.Top+BaseY+DesiredDetailH+
        FInfoViewport.Margins.Bottom;
      DetailH := 0;
      if FAnnotation.Visible or FFb2Info.Visible then
        DetailH := Max(MulDiv(80, LayoutPPI, 96), H - Y);
      FInfoPanel.Height := Max(Y + DetailH, FGallery.BoundsRect.Bottom);
      if FInfoViewport.VertScrollBar.Range <> FInfoPanel.Height then
        FInfoViewport.VertScrollBar.Range := FInfoPanel.Height;
      if FAnnotation.Visible then FAnnotation.SetBounds(0, DetailY, MetaW, DetailH);
      if FFb2Info.Visible then FFb2Info.SetBounds(0, DetailY, MetaW, DetailH);
      if FKeywords.Visible then
      begin
        FKeywords.SetBounds(0, DetailY + DetailH, MetaW, RowH);
        Inc(DetailH, RowH + Gap);
      end;
      if FReadingSupport.Visible then FReadingSupport.Top:=FReadingSupport.Top+DetailH;
      if FPreviewStatus.Visible then FPreviewStatus.Top:=FPreviewStatus.Top+DetailH;
      if FGalleryToggle.Visible then FGalleryToggle.Top:=FGalleryToggle.Top+DetailH;
      if FGallery.Visible and FGallery.Expanded and not GallerySide then
        FGallery.Top:=FGallery.Top+DetailH;
      finally ProfileLayout(ipsDetailBounds, False); end;
      finally
        // Manual SetBounds must not realign/scan all siblings for every child.
        // Restore VCL alignment once, including scroll range/anchor callbacks,
        // before checking whether a new scrollbar width requires another pass.
        ProfileLayout(ipsPassAlign, True);
        try
          try FInfoViewport.EnableAlign;
          finally FInfoPanel.EnableAlign; end;
        finally
          ProfileLayout(ipsPassAlign, False);
          ProfileLayout(ipsLayoutPass, False);
        end;
      end;
      // A scrollbar changes wrapping width. Preserve the bounded retry.
      if FInfoPanel.ClientWidth = W then Break;
    end;
  finally
    FUpdatingLayout := False;
    ProfileLayout(ipsLayout, False);
  end;
  if FContentSizePending and Assigned(FOnContentSizeChanged) then
  begin FContentSizePending:=False; FOnContentSizeChanged(Self); end;
end;

procedure TInfoPanel.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  // Child fonts, scrollbars and anchors must all reach their final DPI before
  // measuring SysLink wrapping. Nested batches share the same final layout.
  BeginUpdate;
  try inherited;
  finally EndUpdate; end;
end;

procedure TInfoPanel.UpdateDetailVisibility;
begin
  FFb2Info.Visible := FInfoPriority and (FFb2Info.Items.Count > 0) and
    (not FShowAnnotation or (Trim(InfoText(FAnnotation)) = ''));
  FAnnotation.Visible := FShowAnnotation and not FFb2Info.Visible;
end;

procedure TInfoPanel.OnLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
begin
  if Sender = FAuthors then
  begin
    if Assigned(FOnAuthorLinkClicked) then
      FOnAuthorLinkClicked(Self, Link, LinkType);
  end
  else if Sender = FSeries then
  begin
    if Assigned(FOnSeriesLinkClicked) then
      FOnSeriesLinkClicked(Self, Link, LinkType);
  end
  else if Sender = FGenres then
  begin
    if Assigned(FOnGenreLinkClicked) then
      FOnGenreLinkClicked(Self, Link, LinkType);
  end
  else if Sender = FPublisherSeriesLinks then
  begin
    if Assigned(FOnPublisherSeriesLinkClicked) then
      FOnPublisherSeriesLinkClicked(Self, Link, LinkType);
  end
  else
    Assert(False);
end;

procedure TInfoPanel.SetBookInfo(
  const BookTitle: string;
  const Autors: string;
  const Series: string;
  const Genres: string
);
begin
  FContentSizePending:=True;
  FInfoViewport.VertScrollBar.Position := 0;
  SetInfoText(FTitle, BookTitle);
  SetInfoText(FAuthors, Autors);
  // SysLink supports anchor tags; explicit line breaks must be plain CRLF.
  SetInfoText(FSeries, StringReplace(Series, '<br>', sLineBreak, [rfReplaceAll, rfIgnoreCase]));
  SetInfoText(FGenres, Genres);
  SetPublisherSeries('');
end;

procedure TInfoPanel.SetPublisherSeries(const Value: string);
begin
  SetInfoText(FPublisherSeriesLinks, '');
  FPublisherSeriesLinks.Visible := False;
  SetInfoText(FPublisherSeries, Trim(Value));
  FPublisherSeries.Visible := Trim(Value) <> '';
  FPublisherSerieLabel.Visible := FPublisherSeries.Visible;
  LayoutControls;
end;

procedure TInfoPanel.SetPublisherSeriesLinks(const Value: string);
begin
  SetInfoText(FPublisherSeries, '');
  FPublisherSeries.Visible := False;
  SetInfoText(FPublisherSeriesLinks, StringReplace(Trim(Value), '<br>', sLineBreak, [rfReplaceAll, rfIgnoreCase]));
  FPublisherSeriesLinks.Visible := Trim(Value) <> '';
  FPublisherSerieLabel.Visible := FPublisherSeriesLinks.Visible;
  LayoutControls;
end;


procedure TInfoPanel.SetFb2Info(book: IXMLFictionBook; const Folder, FileName: string);
var
  i: integer;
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

  ffb2info.Clear;

  with ffb2Info.Groups.Add do
  begin
    Header := rstrFileInfo;
    AddItem(ffb2Info, rstrFolder, Folder, GroupID);
    AddItem(ffb2Info, rstrFile, FileName, GroupID);
  end;

  UpdateDetailVisibility;
  if book = nil then Exit;

  try
    with book.Description.Titleinfo, ffb2info.Groups.Add do
    begin
      Header := rstrGeneralInfo;

      AddItem(ffb2info, rstrTitle, Booktitle.Text, GroupID);

      for i := 0 to Author.Count - 1 do
      begin
        with Author[i] do
          tmpStr := FormatName(Lastname.Text, Firstname.Text, Middlename.Text, NickName.Text);
        AddItem(ffb2info, IfThen(i = 0, rstrAuthors), tmpStr, GroupID);
      end;

      for i := 0 to Sequence.Count - 1 do
      begin
        AddItem(ffb2info, IfThen(i = 0, rstrSingleSeries), Sequence[i].Name + ' ' + IntToStr(Sequence[i].Number), GroupID);
      end;

      for i := 0 to Genre.Count - 1 do
      begin
        AddItem(ffb2info, IfThen(i = 0, rstrGenre), Genre[i], GroupID);
      end;

      AddItem(ffb2info, rstrKeywords, Keywords.Text, GroupID);
      AddItem(ffb2info, rstrDate, Date.Text, GroupID);
      AddItem(ffb2info, rstrBookLanguage, Lang, GroupID);
      AddItem(ffb2info, rstrSourceLanguage, Srclang, GroupID);

      for i := 0 to Translator.Count - 1 do
      begin
        with Translator[i] do
          tmpStr := FormatName(Lastname.Text, Firstname.Text, Middlename.Text, NickName.Text);
        AddItem(ffb2info, IfThen(i = 0, rstrTranslators), tmpStr, GroupID);
      end;
    end;
  except
  end;

  try
    with book.Description.Srctitleinfo, ffb2info.Groups.Add do
    begin
      Header := rstrSrclInfo;

      AddItem(ffb2info, rstrTitle, Booktitle.Text, GroupID);

      for i := 0 to Author.Count - 1 do
      begin
        with Author[i] do
          tmpStr := FormatName(Lastname.Text, Firstname.Text, Middlename.Text, NickName.Text);
        AddItem(ffb2info, IfThen(i = 0, rstrAuthors), tmpStr, GroupID);
      end;

      for i := 0 to Sequence.Count - 1 do
      begin
        AddItem(ffb2info, IfThen(i = 0, rstrSingleSeries), Sequence[i].Name + ' ' + IntToStr(Sequence[i].Number), GroupID);
      end;

      AddItem(ffb2info, rstrKeywords, Keywords.Text, GroupID);
      AddItem(ffb2info, rstrDate, Date.Text, GroupID);
      AddItem(ffb2info, rstrBookLanguage, Lang, GroupID);
      AddItem(ffb2info, rstrSourceLanguage, Srclang, GroupID);
    end;
  except
  end;

  try
    with book.Description.Publishinfo, ffb2info.Groups.Add do
    begin
      Header := rstrPublisherInfo;

      AddItem(ffb2info, rstrTitle, Bookname.Text, GroupID);

      AddItem(ffb2info, rstrPublisher, Publisher.Text, GroupID);
      AddItem(ffb2info, rstrCity, City.Text, GroupID);
      AddItem(ffb2info, rstrYear, Year, GroupID);
      AddItem(ffb2info, rstrISBN, Isbn.Text, GroupID);

      for i := 0 to Sequence.Count - 1 do
        AddItem(ffb2info, IfThen(i = 0, rstrSingleSeries), Sequence[i].Name + ' ' + IntToStr(Sequence[i].Number), GroupID);
    end;
  except
  end;

  try
    with book.Description.Documentinfo, ffb2info.Groups.Add do
    begin
      Header := rstrOCRInfo;
      for i := 0 to Author.Count - 1 do
      begin
        with Author[i] do
          tmpStr := FormatName(Lastname.Text, Firstname.Text, Middlename.Text, NickName.Text);
        AddItem(ffb2info, IfThen(i = 0, rstrAuthors), tmpStr, GroupID);
      end;

      AddItem(ffb2info, rstrProgram, Programused.Text, GroupID);
      AddItem(ffb2info, rstrDate, Date.Text, GroupID);
      AddItem(ffb2info, rstrID, book.Description.Documentinfo.Id, GroupID);
      AddItem(ffb2info, rstrVersion, Version, GroupID);

      for i := 0 to Srcurl.Count - 1 do
        AddItem(ffb2info, IfThen(i = 0, rstrSource), Srcurl[i], GroupID);

      AddItem(ffb2info, rstrSourceAuthor, Srcocr.Text, GroupID);

      for i := 0 to History.p.Count - 1 do
        AddItem(ffb2info, IfThen(i = 0, rstrHistory), History.p[i].OnlyText, GroupID);
    end;
  except
  end;

end;

procedure TInfoPanel.SetInfoPriority(const Value: Boolean);
begin
  BeginUpdate;
  try
    FInfoPriority := Value;
    UpdateDetailVisibility;
  finally EndUpdate; end;
end;

procedure TInfoPanel.SetBookCover(
  BookCover: TGraphic
  );
begin
  TInfoCoverImage(FCover).SetCover(BookCover);
end;


procedure TInfoPanel.BeginUpdate;
begin
  Inc(FUpdateCount);
  if FUpdateCount <> 1 then Exit;
  DisableAlign;
  FInfoViewport.DisableAlign;
  FInfoPanel.DisableAlign;
  ProfileLayout(ipsSuspendRedraw, True);
  try SuspendInfoRedraw;
  finally ProfileLayout(ipsSuspendRedraw, False); end;
end;

procedure TInfoPanel.EndUpdate;
var FooterH, FooterW: Integer;
begin
  Assert(FUpdateCount > 0);
  if FUpdateCount > 1 then
  begin
    Dec(FUpdateCount);
    Exit;
  end;
  try
    // Alignment can send several child resize notifications. Keep the batch
    // active through both realignments and lay out the final bounds once.
    try
      // Apply the final text once: Clear followed by SetBookInfo must not
      // rebuild three identical native SysLinks through an intermediate blank.
      try
        ProfileLayout(ipsFlushTexts, True);
        try FlushInfoTexts(False);
        finally ProfileLayout(ipsFlushTexts, False); end;
        // Resolve cover width and the footer reservation while alignment is
        // still suspended. A new action must not first squeeze the viewport
        // to the old cover width and then widen it again for its final caption.
        PrepareViewportLayout(FooterH, FooterW);
      finally
        ProfileLayout(ipsRestoreAlign, True);
        try
          // Resolve the final outer viewport before its content and anchors.
          // Otherwise a cover/visibility change lays out the scroll range once
          // at the previous width and again after the outer panel realigns.
          try EnableAlign;
          finally
            try FInfoViewport.EnableAlign;
            finally FInfoPanel.EnableAlign; end;
          end;
        finally ProfileLayout(ipsRestoreAlign, False); end;
        ProfileLayout(ipsFlushVisibility, True);
        try
          TInfoDetailsButton(FDetailsButton).FlushVisibility;
          TInfoDetailsButton(FReviewsButton).FlushVisibility;
        finally ProfileLayout(ipsFlushVisibility, False); end;
      end;
    finally Dec(FUpdateCount); end;
    LayoutControls;
    // Reflow the final annotation once at its final width, rather than at the
    // previous book's bounds and again while resizing the memo.
    ProfileLayout(ipsFlushTexts, True);
    try FlushInfoTexts(True);
    finally ProfileLayout(ipsFlushTexts, False); end;
  finally
    ProfileLayout(ipsRestoreRedraw, True);
    try RestoreInfoRedraw;
    finally ProfileLayout(ipsRestoreRedraw, False); end;
  end;
end;

procedure TInfoPanel.Clear;
begin
  SetPreviewAction('');
  SetCoverSource('');
  SetPreviewStatus(''); SetReadingSupport('');
  FGallery.Clear;
  FDetailsButton.Visible := False;
  SetReadingProgress(0);
  ConfigureReviews(nil);
  if FReviews.Visible then
  begin
    FReviews.Visible := False;
    FReviewDownload.Visible := False;
    FReviewStatus.Visible := False;
    FReviewsButton.Caption := 'Отзывы';
    FInfoViewport.Visible := True;
  end;
  if FReviews.HandleAllocated then SetInfoText(FReviews, '');
  FInfoViewport.VertScrollBar.Position := 0;
  SetInfoText(FTitle, '');
  SetInfoText(FAuthors, '');
  SetInfoText(FSeries, '');
  SetInfoText(FGenres, '');
  SetInfoText(FAnnotation, '');
  SetBookKeywords('');
  if FFb2Info.Items.Count > 0 then FFb2Info.Items.Clear;
  UpdateDetailVisibility;
  TInfoCoverImage(FCover).SetCover(nil);
  FContentSizePending:=False;
  SetPublisherSeries('');
end;


function TInfoPanel.GetShowAnnotation: Boolean;
begin
  Result := FShowAnnotation;
end;

procedure TInfoPanel.SetShowAnnotation(const Value: Boolean);
begin
  if GetShowAnnotation <> Value then
  begin
    FShowAnnotation := Value;
    UpdateDetailVisibility;
    if Value then
      Constraints.MinHeight := MulDiv(150, Max(1, Font.PixelsPerInch), 96)
    else
      Constraints.MinHeight := MulDiv(80, Max(1, Font.PixelsPerInch), 96);
    LayoutControls;
  end;
end;

function TInfoPanel.GetShowCover: boolean;
begin
  Result := FCover.Visible;
end;

procedure TInfoPanel.SetShowCover(const Value: boolean);
begin
  if GetShowCover <> Value then
  begin
    FCover.Visible := Value;
    UpdateLinkTexts;
  end;
end;

procedure TInfoPanel.UpdateLinkTexts;
begin
end;

end.
