unit frm_BuiltinReader;

interface

uses Winapi.Windows, Winapi.Messages, Winapi.RichEdit, System.SysUtils, System.Classes, System.Types, System.UITypes,
  System.Generics.Collections, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Graphics, Vcl.Menus, unit_MHLOperationStatus, unit_ReaderProgressMarks, unit_ReaderDocument, unit_ReaderPDF,
  unit_ReaderBookSkin, unit_ReaderRaster, unit_ReaderPDFAsync, unit_ReaderFonts, unit_ReaderFontDownloads, unit_ReaderFontFallback, unit_ReaderAnnotations, unit_ReaderPageSelection, unit_ContextToolGuide;

const
  ReaderFirstNightThemeIndex = 4;
  ReaderCustomThemeIndex = 6;
  WM_READER_RETRY_RTF = WM_APP + $0543;
  ReaderMinFontSize = 8;
  ReaderMaxFontSize = 48;

type
  TReaderSavedOpenNote = reference to function(const Note: TReaderAnnotation): string;
  TReaderFindMissingNotes = reference to function(const Notes: TArray<TReaderAnnotation>;
    out Unchecked: Integer): TArray<TReaderNoteCleanupEntry>;
  TReaderInitialsMode = (rimNone, rimChapter, rimParagraph);
  TReaderPageLayout = (rplSingle, rplDouble, rplAutomatic, rplContinuous);
  TReaderPageFootnotes = array[0..1] of string;
  TReaderPageTurn = (rptSpread, rptSliding);
  TReaderPageAppearance = (rpaFlat, rpaBook);
  TReaderThemeColorField = (rtcBackground, rtcText, rtcProgress);
  TReaderInitialRasterScale = (rirFitWidth, rirOriginal, rirPrevious);
  TReaderNavigation = (rnPrevious, rnNext, rnNextAlternate, rnScrollUp, rnScrollDown,
    rnScreenUp, rnScreenDown, rnFirst, rnLast);
  TReaderNavigationKeys = array[TReaderNavigation] of Word;
  TReaderPDFPageView = record
    Page: Integer;
    Size: TPoint;
    Bounds: TRect;
    Unreadable: Boolean;
  end;
  TReaderProgress = class(TPaintBox)
  public property MouseCapture; end;
  TReaderVisibleAnnotation = record
    Note: TReaderAnnotation;
    Rectangles: TArray<TRect>;
  end;
  TfrmBuiltinReader = class;
  TReaderSurface = class(TCustomControl)
  private FReader: TfrmBuiltinReader;
    FReleasingMouse: Boolean;
  protected
    procedure Paint; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X,Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X,Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X,Y: Integer); override;
    procedure WMLButtonUp(var Message: TWMLButtonUp); message WM_LBUTTONUP;
    procedure WMCaptureChanged(var Message: TMessage); message WM_CAPTURECHANGED;
    procedure WMGetDlgCode(var Message: TMessage); message WM_GETDLGCODE;
    procedure CMHintShow(var Message: TCMHintShow); message CM_HINTSHOW;
  end;

  TReaderLoadThread = class(TThread)
  private FFileName: string; FRasterEdge: Integer; FTextEncoding: TReaderTextEncoding;
    FRecoverRtf: Boolean;
  protected procedure Execute; override;
  public
    {$IFDEF MHL_SQL_PROFILE}
    class var BeforeLoadForProfile: TProc;
    {$ENDIF}
    Document: TReaderDocument;
    Pages: TReaderPDF;
    Error, RequiredComponent: string;
    RecoveredEpub: Boolean;
    constructor Create(const FileName: string; RasterEdge: Integer; TextEncoding: TReaderTextEncoding;
      RecoverRtf: Boolean=False);
    destructor Destroy; override;
  end;

  TReaderPageThread = class(TThread)
  private FReader: TReaderPDF; FRasterEdge, FTargetWidth: Integer;
  protected procedure Execute; override;
  public
    {$IFDEF MHL_SQL_PROFILE}
    class var BeforePageForProfile: TProc;
    {$ENDIF}
    Index: Integer;
    Navigated, Prefetch: Boolean;
    Error: string;
    constructor Create(Reader: TReaderPDF; Page: Integer; RasterEdge: Integer = 4000; TargetWidth: Integer = 0);
  end;

  TfrmBuiltinReader = class(TForm)
  private
    FSurface: TReaderSurface;
    FTop, FButtons, FBottom, FSearchPanel: TPanel;
    FToolbarItems: TList<TControl>;
    FArrangingToolbar: Boolean;
    FStatus, FPercentLabel, FChapterPath: TLabel;
    FSearch: TEdit;
    FThemes: TComboBox;
    FFitButton, FOriginalRasterButton: TButton;
    FInterfaceReturn: TButton;
    FEdgeTimer: TTimer;
    FShowInterfaceItem: TMenuItem;
    FOriginalRasterItem, FNavigationKeysItem, FFullScreenItem: TMenuItem;
    FNavigationKeys: TReaderNavigationKeys;
    FOriginalRasterScale: Boolean;
    FInitialRasterScale: TReaderInitialRasterScale;
    FInitialRasterScaleChanged, FStoredRasterScale: Boolean;
    FInterfaceMenu: TMainMenu;
    FStartPage: TPanel;
    FInterfaceSearch: Boolean;
    FOnInterfaceModeChanged: TNotifyEvent;
    FPDFSelecting, FPDFPageHasText: Boolean;
    FPDFSelectionAnchor, FPDFSelectionEnd: Integer;
    FPDFSelectionPage: Integer;
    FPDFPageViews: TArray<TReaderPDFPageView>;
    FPDFSelectionRects: TArray<TRectF>;
    FCopyMenu, FAnnotationMenu: TPopupMenu;
    FCopyDeleteNoteItem: TMenuItem;
    FAnnotationIndex: TReaderAnnotationIndex;
    FVisibleAnnotations: TArray<TReaderVisibleAnnotation>;
    FAnnotationMenuNotes: TArray<TReaderAnnotation>;
    FAnnotationLoadError: string;
    FAnnotationClick: Integer;
    FTextLinkClick: Integer;
    FPictureClick: Integer;
    FOpeningCoverBounds: TRect;
    FPictureOverlay: TPanel;
    FAnnotationMouseDown: TPoint;
    FBookmarkPositions: TArray<Integer>;
    FPageHasBookmark, FBookmarkClick: Boolean;
    FCopyItem, FCopyPageItem, FCopyAllItem, FCopyViewItem, FEncodingMenu: TMenuItem;
    FDictionaryItem, FWebLookupItem, FGoogleItem, FYandexItem: TMenuItem;
    FDictionaryExecutable: string;
    FSearchCase, FSearchWord, FSearchAll: TCheckBox;
    FTheme: Integer;
    FHighlightColor: TColor;
    FHighlighted: TList<TPoint>;
    FStyledIntervals: TList<TPoint>;
    FTextMatch, FTextMatchLength: Integer;
    FSearchBackward, FUpdatingSearch: Boolean;
    FChapters: TComboBox;
    FContentsButton,FHideInterface: TButton;
    FContentsRow, FPageJumpPanel: TPanel;
    FPageJumpEdit: TEdit;
    FPageJumpTotal: TLabel;
    FPageIndicator: TButton;
    FPageJumpError, FPageJumpPreviousStatus: string;
    FContentsDialog: TForm;
    FChapterOutline, FChapterSourceTitles: TStringList;
    FChapterDepths: TList<Integer>;
    FChapterPageBreaks: TArray<TPoint>; // destination and end of preceding visible text
    FChapterNewPage, FSubchapterNewPage: Boolean;
    FChapterNewPageChanged, FSubchapterNewPageChanged: Boolean;
    FEnlargeOpeningCover, FEnlargeOpeningCoverChanged: Boolean;
    FOpeningCoverImageLoaded: Boolean;
    FOpeningCoverImage: TGraphic;
    FNumberChapters: Boolean;
    FChapterNumbers: array[0..15] of Integer;
    FChapterParents: array[0..15] of string;
    FProgressLine: TPaintBox;
    FShowChapterTicks, FShowFullScreenProgress: Boolean;
    FProgressDragging, FGlobalPagesDone, FGlobalPagesFailed: Boolean;
    FProgressTarget: Double;
    FSeekTimer, FPaginationTimer: TTimer;
    FGlobalPages: TList<Integer>;
    FRequestedTextPage: Integer;
    FMeasureBitmap: TBitmap;
    FLastPageInteraction: UInt64;
    FRichEdit: TRichEdit;
    FPageSelection: TReaderPageSelection;
    FSecondPageSelection: TReaderPageSelection;
    FPageLayout: TReaderPageLayout;
    FScrollTimer: TTimer;
    FScrollOffset, FScrollTarget, FScrollTileHeight, FScrollVelocity: Integer;
    FScrollByScreen: Boolean;
    FRasterStripSize: TPoint;
    FScrollBackOffset, FScrollRestore: Integer;
    FPageTurn: TReaderPageTurn;
    FPageAppearance: TReaderPageAppearance;
    FSpreadLoading: Boolean;
    FSpreadBreaks: TArray<Integer>;
    FTextSelecting, FInspectionHold, FSelectionEnabled: Boolean;
    FTextSelectionStart, FTextSelectionEnd: Integer;
    FTextSelectionRects: TArray<TRect>;
    FSelectionTint: TBitmap;
    FBookSkin: TReaderBookSkin;
    FFormattingHost: TForm;
    FOleCallback: IInterface;
    FBitmap: TBitmap;
    FDocument: TReaderDocument;
    FLoadedPictures: TArray<Integer>;
    FLoadedPictureBackground: TColor;
    FPicturePositions: TArray<Integer>;
    FPresentationLoads: Integer;
    FRequiredComponent: string;
    FStyleRanges: TArray<TReaderStyledRange>;
    FPDF: TReaderPDF;
    FLoadStatus: TMHLOperationStatus;
    FLoader: TReaderLoadThread;
    FTextEncoding: TReaderTextEncoding;
    FChangingEncoding, FRecoverRtf: Boolean;
    FPageWorker: TReaderPageThread;
    FUnreadablePages: TDictionary<Integer,Byte>;
    FLastReadableRasterPage: Integer;
    FRequestedPage: Integer;
    FRequestedMoved: Boolean;
    FRasterNavigationDirection: Integer;
    FPrefetchedForPage: Integer;
    FQualityAttemptPage, FQualityAttemptEdge, FQualityAttemptWidth: Integer;
    FPageTimer: TTimer;
    FPageStatus: TMHLOperationStatus;
    FDeferredCloseResult: TModalResult;
    FPages: TList<Integer>;
    FPage, FNext, FLength, FFontSize, FZoom, FWheel: Integer;
    FNight, FFullScreen, FInterfaceHidden, FReady, FClosing, FLoadFinished, FReadingMoved, FWheelControl: Boolean;
    FPrinting: Boolean;
    FBookFormatting, FShowFootnotes, FDecorativeInitials, FTypographyDirty: Boolean;
    FShowFootnotesChanged: Boolean;
    FInitialsMode: TReaderInitialsMode;
    FHeadingColors: array[0..ReaderCustomThemeIndex,0..1] of TColor;
    FChangedHeadingColors: array[0..ReaderCustomThemeIndex] of set of 0..1;
    FThemeBackgrounds, FThemeTexts, FThemeProgress: array[0..ReaderCustomThemeIndex] of TColor;
    FChangedThemeColors: array[0..ReaderCustomThemeIndex] of set of TReaderThemeColorField;
    FFootnotesPanel: TPanel;
    FFootnoteColumns: array[0..1] of TPanel;
    FFootnoteLabels: array[0..1] of TLabel;
    FFootnoteMemos: array[0..1] of TMemo;
    FIdentity, FSettingsFile, FFileName, FBookTitle, FSourceWarning: string;
    FNormalBounds, FRestoredBounds: TRect;
    FManagedWindowPlacement: Boolean;
    FFullScreenPlacement: TWindowPlacement;
    FFullScreenBorder: TFormBorderStyle;
    FOnFullScreenModeChanged: TNotifyEvent;
    FFullScreenButton: TButton;
    FPan, FDrag: TPoint;
    FRasterPanBar, FRasterHorizontalPanBar: TScrollBar;
    FInspect: Boolean;
    FInspectZoom: Integer;
    FInspectionPercent: Integer;
    FInspectPan, FInspectSize: TPoint;
    FResizeTimer, FSearchTimer: TTimer;
    FFontName, FSearchQuery, FPDFQuery, FSearchStatus: string;
    FFontWindowCookie: Cardinal;
    FMissingFonts: TStringList;
    FFontOffer: TPanel;
    FFontOfferText: TLabel;
    FFontDownload: TButton;
    FFontOfferDeclined, FFontsDownloading: Boolean;
    FLinePercent, FMargin, FMaxTextWidth, FSearchPage, FSearchStart, FSearchVisited: Integer;
    FPDFMatchPage, FPDFMatchIndex: Integer;
    FPDFRects: TArray<TRectF>;
    FImageWidth, FImageHeight, FIllustrationHeightPercent: Integer;
    FTableBackground, FTableForeground: TColor;
    FStyledTableCells: Boolean;
    FOnProgress: TProc<Integer>;
    FOnOpenNote: TProc<TReaderAnnotation>;
    FOnReadPastEnd: TProc;
    FPastEndNotified: Boolean;
    FRequestedNote: TReaderAnnotation;
    FStartPosition: Integer;
    FInitialSearch: string;
    FBookmarks: TPopupMenu;
    procedure NotifyReadPastEnd;
    procedure ReloadBookmarkMarkers;
    function BookmarkMarkerBounds: TRect;
    procedure PaintBookmarkMarker(Canvas: TCanvas);
    procedure MissingReaderFont(const Family: string);
    procedure DownloadFontsClick(Sender: TObject);
    procedure DismissFontsClick(Sender: TObject);
    procedure WMReaderFontOffer(var Message: TMessage); message WM_APP + $0542;
    procedure WMRetryRtf(var Message: TMessage); message WM_READER_RETRY_RTF;
    procedure MakeButton(const Caption: string; Action: TNotifyEvent; Width: Integer);
    procedure LoaderFinished(Sender: TObject);
    procedure RequestPage(Index: Integer; Moved: Boolean = True);
    procedure PrefetchNextPage;
    function DesiredRasterEdge: Integer;
    function NavigationRasterEdge: Integer;
    function DesiredRasterWidth: Integer;
    function RasterFitsScrollWidth: Boolean;
    procedure ApplyInitialRasterScale;
    procedure PageLoaded(Sender: TObject);
    function UnreadablePageStatus(Index: Integer): string;
    procedure PaintUnreadablePage(Canvas: TCanvas; Bounds: TRect; Index: Integer);
    procedure ResetInspection;
    function CreateFormattingBuffer: TRichEdit;
    procedure LoadPresentation(Document: TReaderDocument);
    procedure StartTextLoad(TextEncoding: TReaderTextEncoding);
    procedure EncodingMenuOpened(Sender: TObject);
    procedure TextEncodingClick(Sender: TObject);
    procedure SaveTextEncoding;
    procedure ResizePicturePresentation;
    procedure PrepareVisiblePictures(Start, Finish: Integer);
    function TextCharacterAt(X,Y: Integer): Integer;
    function TextLinkTargetAt(X,Y: Integer): Integer;
    function PictureAt(X,Y: Integer): Integer;
    procedure ShowPicture(Index: Integer);
    procedure ClosePicture(Sender: TObject);
    function FootnoteHintAt(const Cursor: TPoint; out Bounds: TRect): string;
    procedure UpdateTextSelection(X,Y: Integer);
    procedure SelectWordAt(X,Y: Integer);
    procedure PaintSelection(Canvas: TCanvas; const Boxes: TArray<TRect>);
    procedure PreparePageSelection;
    function TextSelectionRectangles(Start, Finish: Integer): TArray<TRect>;
    procedure RebuildAnnotationMarkers;
    procedure PaintAnnotations(Canvas: TCanvas);
    procedure PaintMarginRules;
    procedure PaintParagraphShades(Target: TBitmap; var Range: TFormatRange;
      Start, Finish, DPI, Width, Height, Left, Top: Integer);
    function AnnotationRectangle(const Box: TRect): TRect;
    procedure AnnotationHover(X,Y: Integer);
    procedure AnnotationClick(X,Y: Integer);
    procedure AnnotationMenuClick(Sender: TObject);
    procedure DeleteAnnotationMenuClick(Sender: TObject);
    function AnnotationsAtPoint(X,Y: Integer): TArray<TReaderAnnotation>;
    procedure RenderPage(KnownFirstBreak: Integer = -1);
    procedure RenderPDFPages;
    function PDFViewRectangles(Page: Integer; const Rectangles: TArray<TRectF>): TArray<TRect>;
    procedure PaintPage(Canvas: TCanvas);
    procedure ArrangeToolbar(Sender: TObject);
    procedure PaintPageDecoration(Canvas: TCanvas);
    procedure ResizePage(Sender: TObject);
    procedure ScheduleResize(Sender: TObject);
    procedure KeyReader(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PictureShortcut(var Message: TWMKey; var Handled: Boolean);
    procedure NextClick(Sender: TObject);
    procedure PreviousClick(Sender: TObject);
    procedure BiggerClick(Sender: TObject);
    procedure FitPageClick(Sender: TObject);
    procedure OriginalRasterClick(Sender: TObject);
    procedure CopyReaderText(const Text, SuccessStatus: string);
    procedure CopyTextClick(Sender: TObject);
    procedure CopyPageClick(Sender: TObject);
    procedure CopyAllClick(Sender: TObject);
    procedure CopyViewClick(Sender: TObject);
    function HeadingColor(Subtitle: Boolean = False): TColor;
    function UpdateHeadingColor(Value: TColor; Subtitle: Boolean): Boolean;
    function ThemeUsesNightColors: Boolean;
    procedure CopyMenuPopup(Sender: TObject);
    procedure SurfaceContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure DictionaryLookupClick(Sender: TObject);
    procedure WebLookupClick(Sender: TObject);
    procedure ConfigureDictionaryClick(Sender: TObject);
    function ChooseDictionaryExecutable: Boolean;
    function PDFCharacterAt(X,Y: Integer): Integer;
    procedure SelectPDFCharacter(Index: Integer);
    procedure SmallerClick(Sender: TObject);
    procedure NightClick(Sender: TObject);
    procedure FullScreenClick(Sender: TObject);
    procedure InterfaceClick(Sender: TObject);
    procedure BookmarkClick(Sender: TObject);
    procedure BookmarkSaveClick(Sender: TObject);
    procedure BookmarkOpenClick(Sender: TObject);
    procedure SearchClick(Sender: TObject);
    procedure SearchKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SearchTick(Sender: TObject);
    procedure ShowSearchStatus(const Text: string);
    procedure SearchPreviousClick(Sender: TObject);
    procedure SearchNextClick(Sender: TObject);
    procedure SearchResultsClick(Sender: TObject);
    procedure SearchOptionsClick(Sender: TObject);
    procedure SearchColorClick(Sender: TObject);
    procedure SearchCloseClick(Sender: TObject);
    procedure ThemeClick(Sender: TObject);
    procedure ThemeColorsClick(Sender: TObject);
    function HasCustomThemeColors: Boolean;
    function ThemeBackground: TColor;
    function ThemeText: TColor;
    function VisibleHighlightCount: Integer;
    function FindTextRange(const Query: string; Start, Finish: Integer; Backward: Boolean): Integer;
    function TextMatchPagePosition(Position: Integer): Integer;
    procedure ShowTextMatch(Position, Count: Integer);
    procedure ClearTextHighlights;
    procedure HighlightTextPage;
    procedure ClampPan;
    procedure SyncRasterPanBar;
    procedure RasterPanScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
    function WheelPanRaster(Pixels: Integer): Boolean;
    procedure StyleClick(Sender: TObject);
    procedure LayoutChoiceChanged(Sender: TObject);
    procedure ChapterClick(Sender: TObject);
    procedure ContentsClick(Sender: TObject);
    procedure BeginPageJump(Sender: TObject);
    procedure EndPageJump(Sender: TObject);
    procedure PageJumpClick(Sender: TObject);
    procedure PageJumpKeyPress(Sender: TObject; var Key: Char);
    procedure UpdatePageJump;
    function PageJumpCount: Integer;
    function ChapterPageLabel(Index: Integer): string;
    procedure RememberShowFootnotes(Value: Boolean);
    procedure GoToTextPage(PageNumber: Integer);
    procedure CancelTextPageJump;
    procedure DrawChapterItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure AddChapter(const Title: string; Position, Depth: Integer);
    procedure RebuildChapterPageBreaks;
    function NextChapterPageBreak(Position: Integer): Integer;
    procedure ApplyChapterPageBreaks(Chapters, Subchapters: Boolean);
    function StandaloneCoverForPage(Start, Finish: Integer): Boolean;
    procedure PaintOpeningCover(Target: TBitmap; const PageBounds: TRect);
    procedure PaintProgress(Sender: TObject);
    procedure UpdateReadingPercent;
    procedure UpdateProgressVisibility;
    procedure UpdateHiddenChrome;
    procedure RevealScreenEdges(Sender: TObject);
    procedure ProgressMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure ProgressMouseMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
    procedure ProgressMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure SeekTick(Sender: TObject);
    procedure PaginationTick(Sender: TObject);
    procedure ResetPagination;
    function MeasureGlobalPage(Start: Integer; out FirstBreak: Integer): Integer;
    procedure RebuildChapterTitles;
    procedure UpdateChapterPath;
    procedure UpdateCurrentChapter(Index: Integer);
    function ChapterIndexAt(Position: Integer): Integer;
    procedure NotesClick(Sender: TObject);
    procedure NotesManageClick(Sender: TObject);
    procedure ExportNotesClick(Sender: TObject);
    procedure ExportFormatChanged(Sender: TObject);
    procedure QuoteNoteClick(Sender: TObject);
    procedure AddNote(const Quote: string);
    function ReaderWorkersRunning: Boolean;
    procedure FinishClose(Sender: TObject);
    procedure CloseReader(Sender: TObject; var Action: TCloseAction);
    procedure RestoreSettings;
    procedure SaveSettings;
    procedure InvalidateLayout;
    function TextAreaWidth: Integer;
    function TextPageCount: Integer;
    function TextPageWidth(LayoutWidth: Integer = 0): Integer;
    function TextPageGap: Integer;
    function PageTurnStep: Integer;
    function NextTextPosition: Integer;
    function MeasurePreviousText(Start, Finish: Integer): Integer;
    function FullTextHeight: Integer;
    function IllustrationHeight: Integer;
    procedure UpdateFootnotesPanel;
    procedure LayoutFootnotes(const Notes: TReaderPageFootnotes; Height: Integer);
    function MeasureTextFootnotes(Start, Height: Integer; Target: TBitmap;
      out Notes: TReaderPageFootnotes; out NotesHeight, FirstBreak: Integer;
      Finish: Integer = -1; FirstLimit: Integer = -1): Integer;
    procedure ApplyBookStyles(ColorsOnly: Boolean = False; Start: Integer = 0;
      Finish: Integer = MaxInt; FixedPitchRanges: TList<TPoint> = nil);
    procedure EnsureBookStyles(Start, Finish: Integer);
    function FormatText(Start, Finish: Integer; Draw: Boolean; Target: TBitmap = nil;
      LayoutWidth: Integer = 0; LayoutHeight: Integer = 0; LookAhead: Boolean = False;
      FirstBreak: PInteger = nil; KnownFirstBreak: Integer = -1): Integer;
    function FormatTextColumn(Start, Finish: Integer; Draw: Boolean; Target: TBitmap;
      LayoutWidth, LayoutHeight, Left: Integer; Top: Integer = 0): Integer;
    function CurrentPosition: Integer;
    function VisibleReadingPosition: Integer;
    function VisibleTextEnd: Integer;
    function ContinuousReading: Boolean;
    function RasterPageCount: Integer;
    function RasterScrollLimit: Integer;
    function RasterOrigin: TPoint;
    procedure ApplyPageLayout(Value: TReaderPageLayout);
    procedure ScrollPixels(Pixels: Integer; ByScreen: Boolean = False);
    procedure ScrollFrame(Sender: TObject);
    procedure RestorePendingBackwardScroll;
    procedure ResetScroll;
    procedure NavigateTo(Position: Integer);
  protected
    function OpenLookupTarget(const Target, Parameters, WorkingDirectory: string): Boolean; virtual;
    procedure WMReaderFontsReady(var Message: TMessage); message WM_READER_FONTS_READY;
    procedure AlignControls(AControl: TControl; var Rect: TRect); override;
    procedure MouseWheelHandler(var Message: TMessage); override;
    procedure DoAfterMonitorDpiChanged(OldDPI, NewDPI: Integer); override;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure WMAppTheme(var Message: TMessage); message WM_APP + $42;
    procedure WMWindowPosChanged(var Message: TWMWindowPosChanged); message WM_WINDOWPOSCHANGED;
  public
    procedure ScaleForPPI(NewPPI: Integer); override;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure OpenBook(const FileName, BookTitle, Identity, SettingsFile, PDFLibrary: string;
      const OnProgress: TProc<Integer> = nil; StartPosition: Integer = -1;
      const InitialSearch: string = '');
    procedure NextPage;
    procedure PreviousPage;
    procedure ChangeSize(Delta: Integer);
    procedure ToggleNight;
    procedure SetTypography(const FontName: string; LinePercent, Margin: Integer);
    procedure SetMaxTextWidth(Value: Integer);
    procedure SetPageLayout(Value: TReaderPageLayout);
    procedure SetPageTurn(Value: TReaderPageTurn);
    procedure SetPageAppearance(Value: TReaderPageAppearance);
    procedure RefreshWindowTheme;
    function CreateStartPage(const SettingsFile: string): TPanel;
    procedure RemoveStartPage;
    procedure RecentBookDetails(var Title, Author, Cover: string);
    procedure ToggleInterface;
    property InterfaceHidden: Boolean read FInterfaceHidden;
    procedure ToggleFullScreen;
    function WindowedPlacement: TWindowPlacement;
    property ManagedWindowPlacement: Boolean read FManagedWindowPlacement write FManagedWindowPlacement;
    property FullScreenMode: Boolean read FFullScreen;
    property OnFullScreenModeChanged: TNotifyEvent read FOnFullScreenModeChanged write FOnFullScreenModeChanged;
    property OnInterfaceModeChanged: TNotifyEvent read FOnInterfaceModeChanged write FOnInterfaceModeChanged;
    procedure ApplyWindowPalette(Form: TCustomForm);
    procedure SetShowFootnotes(Value: Boolean);
    procedure SetBookFormatting(Value: Boolean);
    procedure SetIllustrationHeightPercent(Value: Integer);
    procedure SetDecorativeInitials(Value: Boolean);
    procedure SetInitialsMode(Value: TReaderInitialsMode);
    procedure SetHeadingColor(Value: TColor; Subtitle: Boolean = False);
    function PageText: string;
    function AllBookText: string;
    procedure FindText(const Query: string; Backward: Boolean = False);
    procedure ShowSearchResults(const Query: string);
    procedure SetSearchOptions(MatchCase, WholeWord, AllMatches: Boolean);
    procedure SetHighlightColor(Value: TColor);
    procedure SetTheme(Index: Integer);
    procedure SetThemeColors(Background, Foreground: TColor);
    procedure StopSearch;
    procedure SetInspectionPercent(Value: Integer);
    procedure SetInspectionHold(Value: Boolean);
    procedure SetSelectionEnabled(Value: Boolean);
    procedure ToggleInspection(X,Y: Integer);
    procedure MoveInspection(X,Y: Integer);
    procedure EndInspection;
    function PageLoading: Boolean;
    function SearchRunning: Boolean;
    function AddTextEncodingMenu(Parent: TMenuItem): TMenuItem;
    procedure GoToChapter(Index: Integer);
    procedure GoToPosition(Position: Integer);
    function ReadingProgress: Double;
    procedure SeekProgress(Value: Double);
    procedure RequestGlobalPages;
    function GlobalPageAt(Position: Integer): Integer;
    function GlobalPaginationReady: Boolean;
    procedure SetNumberChapters(Value: Boolean);
    procedure ReloadAnnotations;
    function VisibleAnnotationCount: Integer;
    property PageHasBookmark: Boolean read FPageHasBookmark;
    function AnnotationAtPoint(X,Y: Integer): Integer;
    function AnnotationDraft(const Quote: string): TReaderAnnotation;
    function CurrentChapterPath: string;
    function BookmarkContext(Index: Integer): string;
    function AnnotationItems(AllBooks: Boolean): TArray<TReaderAnnotation>;
    function ExportAnnotations(AllBooks, HTML: Boolean): string;
    property NumberChapters: Boolean read FNumberChapters;
    function ChapterTitle(Index: Integer): string;
    function ChapterCount: Integer;
    procedure ConfigureNavigationKeys(Sender: TObject);
    function CanPrint: Boolean;
    procedure PrintBook;
    procedure AddBookmark(const CustomTitle: string = '');
    procedure GoToBookmark(Index: Integer);
    function BookText: string;
    function PictureCount: Integer;
    function DecodedPictureCount: Integer;
    property PresentationLoads: Integer read FPresentationLoads;
    function PageRasterSize: TPoint;
    function PageBackground: TColor;
    property Ready: Boolean read FReady;
    property BookTitle: string read FBookTitle write FBookTitle;
    property RequiredComponent: string read FRequiredComponent;
    property RequestedNote: TReaderAnnotation read FRequestedNote;
    property OnOpenNote: TProc<TReaderAnnotation> read FOnOpenNote write FOnOpenNote;
    property OnReadPastEnd: TProc read FOnReadPastEnd write FOnReadPastEnd;
    property LoadFinished: Boolean read FLoadFinished;
    property ReaderStatus: TLabel read FStatus;
    property ReadingSurface: TReaderSurface read FSurface;
    property TextPosition: Integer read VisibleReadingPosition;
    property TextLength: Integer read FLength;
    property ReaderFontSize: Integer read FFontSize;
    property ReaderFontName: string read FFontName;
    property ReaderLinePercent: Integer read FLinePercent;
    property ReaderMargin: Integer read FMargin;
    property PDFZoom: Integer read FZoom;
    property ThemeIndex: Integer read FTheme;
    property HighlightColor: TColor read FHighlightColor;
    property MatchPosition: Integer read FTextMatch;
    property HighlightCount: Integer read VisibleHighlightCount;
    property PDFPan: TPoint read RasterOrigin;
    property Inspecting: Boolean read FInspect;
    property InspectionPercent: Integer read FInspectionPercent;
    function VisibleFootnotes: string;
    property ShowFootnotes: Boolean read FShowFootnotes;
    property BookFormatting: Boolean read FBookFormatting;
    property DecorativeInitials: Boolean read FDecorativeInitials;
    property InitialsMode: TReaderInitialsMode read FInitialsMode;
    property MaxTextWidth: Integer read FMaxTextWidth;
    property PageLayout: TReaderPageLayout read FPageLayout;
    property PageTurn: TReaderPageTurn read FPageTurn;
    property PageAppearance: TReaderPageAppearance read FPageAppearance;
    property VisiblePageCount: Integer read TextPageCount;
    property InspectionHold: Boolean read FInspectionHold;
    property SelectionEnabled: Boolean read FSelectionEnabled;
    function SelectedText: string;
    function PDFSelectedText: string;
    procedure SelectPDFText(Start, Count: Integer);
    procedure SelectText(Start, Count: Integer);
    property PDFPageHasText: Boolean read FPDFPageHasText;
  end;

  TReaderSavedDialog = class(TForm)
  private
    FReader: TfrmBuiltinReader;
    FSettingsFile, FCurrentIdentity, FCurrentTitle: string;
    FStore: TReaderAnnotations;
    FNotes, FBookmarkRows: TArray<TReaderAnnotation>;
    FVisibleRows: TArray<Integer>;
    FShowNotes, FShowBookmarks: TCheckBox;
    FList: TListView;
    FContext: TMemo;
    FBooks: TComboBox;
    FSearch: TEdit;
    FSearchTimer: TTimer;
    FResultStatus: TLabel;
    FBookIDs: TStringList;
    FAdd, FExport, FDeleteVisible: TButton;
    FToolGuide:TContextToolGuide;
    FExports: TPopupMenu;
    FRequestedNote: TReaderAnnotation;
    FUpdatingBooks: Boolean;
    FOpenNote: TReaderSavedOpenNote;
    FFindMissingNotes: TReaderFindMissingNotes;
    procedure BuildUI;
    function SelectedBookID: string;
    function RowValue(Item: TListItem): Integer;
    function ScopeDescription: string;
    procedure RebuildBooks;
    procedure BooksChanged(Sender: TObject);
    procedure KindChanged(Sender: TObject);
    procedure SearchChanged(Sender: TObject);
    procedure SearchTick(Sender: TObject);
    procedure ClearSearch(Sender: TObject);
    procedure RefreshClick(Sender: TObject);
    procedure FlushSearch;
    procedure ApplyFilter;
    procedure ItemData(Sender: TObject; Item: TListItem);
    procedure Reload;
    procedure SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure OpenSelected(Sender: TObject);
    procedure EditSelected(Sender: TObject);
    procedure DeleteSelected(Sender: TObject);
    procedure DeleteAll(Sender: TObject);
    procedure DeleteMissingNotes(Sender: TObject);
    procedure AddSelected(Sender: TObject);
    procedure ExportMenu(Sender: TObject);
    procedure ExportSelected(Sender: TObject);
  protected
    procedure DoShow; override;
    procedure DoHide; override;
  public
    constructor CreateFor(Reader: TfrmBuiltinReader);
    constructor CreateProfile(AOwner: TComponent; const SettingsFile: string;
      const OpenNote: TReaderSavedOpenNote = nil; const FindMissing: TReaderFindMissingNotes = nil);
    destructor Destroy; override;
    function VisibleItems: TArray<TReaderAnnotation>;
    procedure ShowNotice(const Text: string);
  end;

function ReaderColorContrast(Foreground, Background: TColor): Double;
function ReadableReaderColor(Color, Background: TColor): TColor;
function ResolveReaderSettingsFile(const DataDir: string): string;


procedure OpenBuiltinReader(Owner: TComponent; const FileName, BookTitle, Identity,
  SettingsFile, PDFLibrary: string; const OnProgress: TProc<Integer> = nil;
  const OnOpenNote: TProc<TReaderAnnotation> = nil; const OnMissingComponent: TProc<string> = nil);
function BrowseReaderNotes(Owner: TComponent; const SettingsFile: string; out OpenNote: TReaderAnnotation): Boolean;
function CreateReaderNotesDialog(Owner: TComponent; const SettingsFile: string): TCustomForm;
function EditAndSaveReaderNote(Owner: TCustomForm; Store: TReaderAnnotations;
  var Note: TReaderAnnotation): Boolean;

implementation

{$R '..\Resources\reader-icon.res'}

uses unit_ReaderDOC, unit_ReaderTextPhrase, Winapi.ActiveX, Winapi.CommDlg, Winapi.CommCtrl, Winapi.ShellAPI, System.Math, System.DateUtils, System.IOUtils, System.RegularExpressions, System.Character,
  System.IniFiles, System.Hash, System.NetEncoding, System.StrUtils, Vcl.Dialogs, Vcl.Clipbrd, Vcl.Printers, unit_ReaderRichEdit, unit_ReaderLookup, unit_MHLTheme, unit_AtomicIniFile, Vcl.Themes, unit_MHLExternalTools, unit_ReaderPalette, frm_ReaderFontManager, unit_Diagnostics, unit_ReaderFormats, unit_BookCache, unit_ReaderLegacy, unit_FB2Utils;

const
  DefaultReaderNavigationKeys: TReaderNavigationKeys =
    (VK_LEFT,VK_RIGHT,VK_SPACE,VK_UP,VK_DOWN,VK_PRIOR,VK_NEXT,VK_HOME,VK_END);
  ReaderNavigationNames: array[TReaderNavigation] of string =
    ('Назад', 'Вперёд', 'Вперёд (доп. клавиша)', 'Прокрутить вверх', 'Прокрутить вниз',
     'На экран вверх', 'На экран вниз', 'К началу книги', 'К концу книги');
  ReaderNavigationFields: array[TReaderNavigation] of string =
    ('Previous','Next','NextAlternate','ScrollUp','ScrollDown','ScreenUp','ScreenDown','First','Last');
  ReaderKeyNames: array[TReaderNavigation] of string =
    ('←','→','Пробел','↑','↓','Page Up','Page Down','Home','End');
  ReaderKeysSection = 'ReadingKeys';

type
  TReaderNavigationDialog = class(TForm)
  private
    FChoices: array[TReaderNavigation] of TComboBox;
    FStatus: TLabel;
    procedure SetKeys(const Keys: TReaderNavigationKeys);
    procedure ResetClick(Sender: TObject);
    procedure ApplyClick(Sender: TObject);
  public
    Keys: TReaderNavigationKeys;
    constructor CreateFor(Reader: TfrmBuiltinReader);
  end;

function ValidReaderNavigationKeys(const Keys: TReaderNavigationKeys): Boolean;
var Action, Earlier: TReaderNavigation; Key: Word;
begin
  for Action:=Low(Action) to High(Action) do
  begin
    Key:=Keys[Action];
    if Key=0 then Continue;
    if not (Key in [VK_LEFT,VK_RIGHT,VK_SPACE,VK_UP,VK_DOWN,VK_PRIOR,VK_NEXT,VK_HOME,VK_END,
      Ord('0')..Ord('9'),Ord('A')..Ord('Z')]) then Exit(False);
    for Earlier:=Low(Earlier) to High(Earlier) do
    begin
      if Earlier=Action then Break;
      if Keys[Earlier]=Key then Exit(False);
    end;
  end;
  Result:=True;
end;

constructor TReaderNavigationDialog.CreateFor(Reader: TfrmBuiltinReader);
var Action, Option: TReaderNavigation; LabelControl: TLabel; Combo: TComboBox;
    Button: TButton; Y, Key: Integer;

  function AddButton(const Text: string; Left, Width: Integer): TButton;
  begin
    Result:=TReaderPaletteButton.Create(Self);
    Result.Parent:=Self;
    Result.SetBounds(Left,362,Width,28);
    Result.Caption:=Text;
  end;

begin
  inherited CreateNew(Reader);
  Name:='ReaderNavigationDialog';
  Caption:='Клавиши чтения';
  PopupMode:=pmExplicit;
  PopupParent:=Reader;
  Position:=poOwnerFormCenter;
  BorderStyle:=bsDialog;
  Font.Assign(Reader.Font);
  ClientWidth:=436;
  ClientHeight:=404;

  LabelControl:=TLabel.Create(Self);
  LabelControl.Parent:=Self;
  LabelControl.AutoSize:=False;
  LabelControl.WordWrap:=True;
  LabelControl.SetBounds(16,12,404,40);
  LabelControl.Caption:='В режиме перелистывания команды прокрутки тоже листают страницы.';

  for Action:=Low(Action) to High(Action) do
  begin
    Y:=54+30*Ord(Action);
    Combo:=TReaderPaletteCombo.Create(Self);
    Combo.Name:='ReaderKey'+ReaderNavigationFields[Action];
    Combo.Parent:=Self;
    Combo.SetBounds(242,Y,178,26);
    Combo.Items.AddObject('Без клавиши',nil);
    for Option:=Low(Option) to High(Option) do
      Combo.Items.AddObject(ReaderKeyNames[Option],TObject(NativeInt(DefaultReaderNavigationKeys[Option])));
    for Key:=Ord('0') to Ord('9') do Combo.Items.AddObject(Char(Key),TObject(NativeInt(Key)));
    for Key:=Ord('A') to Ord('Z') do Combo.Items.AddObject(Char(Key),TObject(NativeInt(Key)));
    FChoices[Action]:=Combo;

    LabelControl:=TLabel.Create(Self);
    LabelControl.Parent:=Self;
    LabelControl.SetBounds(16,Y+4,218,20);
    LabelControl.Caption:=ReaderNavigationNames[Action];
    LabelControl.FocusControl:=Combo;
  end;

  FStatus:=TLabel.Create(Self);
  FStatus.Parent:=Self;
  FStatus.SetBounds(16,330,404,22);
  Button:=AddButton('По умолчанию',16,136);
  Button.Name:='ReaderKeysReset';
  Button.OnClick:=ResetClick;
  Button:=AddButton('Сохранить',220,96);
  Button.Name:='ReaderKeysSave';
  Button.Default:=True;
  Button.OnClick:=ApplyClick;
  Button:=AddButton('Отмена',324,96);
  Button.Name:='ReaderKeysCancel';
  Button.Cancel:=True;
  Button.ModalResult:=mrCancel;

  SetKeys(Reader.FNavigationKeys);
  Reader.ApplyWindowPalette(Self);
end;

procedure TReaderNavigationDialog.SetKeys(const Keys: TReaderNavigationKeys);
var Action: TReaderNavigation;
begin
  for Action:=Low(Action) to High(Action) do
    FChoices[Action].ItemIndex:=FChoices[Action].Items.IndexOfObject(TObject(NativeInt(Keys[Action])));
  FStatus.Caption:='';
end;

procedure TReaderNavigationDialog.ResetClick(Sender: TObject);
begin
  SetKeys(DefaultReaderNavigationKeys);
end;

procedure TReaderNavigationDialog.ApplyClick(Sender: TObject);
var Action: TReaderNavigation;
begin
  for Action:=Low(Action) to High(Action) do
    Keys[Action]:=Word(NativeInt(FChoices[Action].Items.Objects[FChoices[Action].ItemIndex]));
  if ValidReaderNavigationKeys(Keys) then ModalResult:=mrOk
  else FStatus.Caption:='Назначьте разные клавиши для разных команд.';
end;

type
  TReaderChapterSelector = class(TReaderPaletteCombo)
  private
    FOpenContents: TNotifyEvent;
  protected
    procedure WndProc(var Message: TMessage); override;
  public
    property OpenContents: TNotifyEvent read FOpenContents write FOpenContents;
  end;

procedure TReaderChapterSelector.WndProc(var Message: TMessage);
begin
  if Enabled and Assigned(FOpenContents) and
    ((Message.Msg=WM_LBUTTONDOWN) or (Message.Msg=WM_LBUTTONDBLCLK) or
     ((Message.Msg=CB_SHOWDROPDOWN) and (Message.WParam<>0)) or
     ((Message.Msg=WM_KEYDOWN) and (Message.WParam=VK_F4)) or
     ((Message.Msg=WM_SYSKEYDOWN) and (Message.WParam=VK_DOWN))) then
  begin
    // Every way of opening contents uses the same searchable hierarchy.
    // Keep native arrows for quickly moving between neighboring chapters.
    if CanFocus then SetFocus;
    FOpenContents(Self); Message.Result:=0; Exit;
  end;
  inherited;
end;

function ReaderColorContrast(Foreground, Background: TColor): Double;
  function Luminance(Value: TColor): Double;
    function Linear(Channel: Byte): Double;
    var Level: Double;
    begin
      Level:=Channel/255;
      if Level<=0.04045 then Result:=Level/12.92 else Result:=Power((Level+0.055)/1.055,2.4);
    end;
  var RGBValue: Cardinal;
  begin
    RGBValue:=ColorToRGB(Value);
    Result:=0.2126*Linear(GetRValue(RGBValue))+0.7152*Linear(GetGValue(RGBValue))+0.0722*Linear(GetBValue(RGBValue));
  end;
var A,B: Double;
begin
  A:=Luminance(Foreground); B:=Luminance(Background);
  Result:=(Max(A,B)+0.05)/(Min(A,B)+0.05);
end;

function ReadableReaderColor(Color, Background: TColor): TColor;
var Target: TColor; Percent: Integer;
begin
  Result:=ColorToRGB(Color);
  if ReaderColorContrast(Result,Background)>=4.5 then Exit;
  if ReaderColorContrast(clWhite,Background)>=ReaderColorContrast(clBlack,Background) then
    Target:=clWhite
  else Target:=clBlack;
  // Preserve as much of the chosen hue as possible on this page.
  for Percent:=1 to 100 do
  begin
    Result:=ReaderBlendColor(Color,Target,MulDiv(Percent,255,100));
    if ReaderColorContrast(Result,Background)>=4.5 then Exit;
  end;
end;

function NormalizeReaderThemeColor(Value: TColor): TColor;
begin
  Result:=Value;
  if Value<>clDefault then Result:=ColorToRGB(Value) and $00FFFFFF;
end;

function ResolveReaderSettingsFile(const DataDir: string): string;
var Legacy, Temporary: string;
begin
  Result:=TPath.Combine(DataDir,'reader.ini');
  // Older releases omitted the path separator. Keep the original profile,
  // including reading positions and bookmarks, until the copied one exists.
  Legacy:=ExcludeTrailingPathDelimiter(DataDir)+'reader.ini';
  if not TFile.Exists(Result) and TFile.Exists(Legacy) then
  begin
    Temporary:=Result+'.migrating-'+TGUID.NewGuid.ToString;
    try
      try
        ForceDirectories(DataDir);
        TFile.Copy(Legacy,Temporary,False);
        // Publish only the complete copy; never treat a partial migration as a profile.
        if not MoveFile(PChar(Temporary),PChar(Result)) then RaiseLastOSError;
      except
        // A read-only installation must still be able to reopen its old profile.
        if not TFile.Exists(Result) then Result:=Legacy;
      end;
    finally
      if TFile.Exists(Temporary) then
        try TFile.Delete(Temporary); except end;
    end;
  end;
end;

procedure TReaderSurface.Paint;
begin if Assigned(FReader) then FReader.PaintPage(Canvas); end;

procedure TReaderSurface.WMGetDlgCode(var Message: TMessage);
begin
  inherited;
  Message.Result:=Message.Result or DLGC_WANTARROWS;
end;

procedure TReaderSurface.CMHintShow(var Message: TCMHintShow);
var Note: string; Bounds: TRect;
begin
  inherited;
  if (Message.Result<>0) or not Assigned(FReader) or
    (Message.HintInfo.HintStr<>'') or MouseCapture then Exit;
  Note:=FReader.FootnoteHintAt(Message.HintInfo.CursorPos,Bounds);
  if Note='' then Exit;
  Message.HintInfo.HintStr:=Note;
  Message.HintInfo.CursorRect:=Bounds;
  Message.HintInfo.HintMaxWidth:=Min(Message.HintInfo.HintMaxWidth,MulDiv(430,FReader.CurrentPPI,96));
  Message.HintInfo.HideTimeout:=Max(Message.HintInfo.HideTimeout,12000);
end;

function TReaderSurface.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var Steps: Integer;
begin
  Result:=True;
  if not Assigned(FReader) then Exit;
  if not FReader.FReady then begin FReader.FWheel:=0; Exit; end;
  if WheelDelta=0 then Exit;
  if FReader.FWheelControl<>(ssCtrl in Shift) then
  begin FReader.FWheel:=0; FReader.FWheelControl:=ssCtrl in Shift; end;
  Inc(FReader.FWheel,WheelDelta);
  if ssCtrl in Shift then
  begin
    Steps:=FReader.FWheel div WHEEL_DELTA;
    FReader.FWheel:=FReader.FWheel mod WHEEL_DELTA;
    if Steps<>0 then FReader.ChangeSize(Steps);
    Exit;
  end;
  if FReader.ContinuousReading and not FReader.FInspect then
  begin
    FReader.FWheel:=0;
    FReader.ScrollPixels(-MulDiv(WheelDelta,MulDiv(84,FReader.CurrentPPI,96),WHEEL_DELTA));
    Exit;
  end;
  if FReader.WheelPanRaster(MulDiv(WheelDelta,MulDiv(84,FReader.CurrentPPI,96),WHEEL_DELTA)) then
  begin
    FReader.FWheel:=0;
    Exit;
  end;
  while FReader.FWheel>=WHEEL_DELTA do begin Dec(FReader.FWheel,WHEEL_DELTA); FReader.PreviousPage; end;
  while FReader.FWheel<=-WHEEL_DELTA do begin Inc(FReader.FWheel,WHEEL_DELTA); FReader.NextPage; end;
end;

procedure TfrmBuiltinReader.MouseWheelHandler(var Message: TMessage);
begin
  // A toolbar or search field may retain keyboard focus after a menu.
  // Use the event position so only the book under the pointer scrolls.
  if (Message.Result=0) and not FClosing and Assigned(FSurface) and FSurface.HandleAllocated and
    (WindowFromPoint(SmallPointToPoint(TCMMouseWheel(Message).Pos))=FSurface.Handle) then
  begin
    Message.Result:=FSurface.Perform(CM_MOUSEWHEEL,Message.WParam,Message.LParam);
    Exit;
  end;
  inherited;
end;

procedure TReaderSurface.MouseDown(Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  inherited; SetFocus;
  if Assigned(FReader) and FReader.FReady and FReader.FSelectionEnabled and
    (Button=mbLeft) and (ssDouble in Shift) and not (ssCtrl in Shift) and
    (not Assigned(FReader.FPDF) or FReader.FPDFPageHasText) then
  begin
    FReader.FTextSelecting:=False; FReader.FPDFSelecting:=False; MouseCapture:=False;
    FReader.FAnnotationClick:=-1; FReader.FTextLinkClick:=-1; FReader.FPictureClick:=-1;
    FReader.FBookmarkClick:=False;
    FReader.SelectWordAt(X,Y); Exit;
  end;
  if Assigned(FReader) and (Button=mbLeft) then
  begin
    FReader.FAnnotationMouseDown:=Point(X,Y);
    FReader.FAnnotationClick:=FReader.AnnotationAtPoint(X,Y);
    FReader.FTextLinkClick:=FReader.TextLinkTargetAt(X,Y);
    FReader.FBookmarkClick:=FReader.FPageHasBookmark and PtInRect(FReader.BookmarkMarkerBounds,Point(X,Y));
    if FReader.FBookmarkClick then begin MouseCapture:=True; Exit; end;
    FReader.FPictureClick:=-1;
    if (FReader.FTextLinkClick<0) and (FReader.FAnnotationClick<0) and not (ssCtrl in Shift) then
      FReader.FPictureClick:=FReader.PictureAt(X,Y);
    if FReader.FPictureClick>=0 then begin MouseCapture:=True; Exit; end;
  end;
  if Assigned(FReader) and (Button=mbLeft) and not (ssCtrl in Shift) and Assigned(FReader.FPDF) then
  begin
    if FReader.FPDFPageHasText and FReader.FSelectionEnabled then
    begin
      FReader.FPDFSelecting:=False; FReader.FPDFSelectionAnchor:=-1;
      FReader.FPDFSelectionAnchor:=FReader.PDFCharacterAt(X,Y);
      FReader.FPDFSelecting:=FReader.FPDFSelectionAnchor>=0;
      FReader.FPDFSelectionEnd:=FReader.FPDFSelectionAnchor;
      FReader.FPDFSelectionRects:=nil; MouseCapture:=True; Invalidate;
    end
    else begin FReader.ToggleInspection(X,Y); MouseCapture:=FReader.FInspectionHold and FReader.FInspect; end;
    Exit;
  end;
  if Assigned(FReader) and FReader.FSelectionEnabled and (Button=mbLeft) and not Assigned(FReader.FPDF) then
  begin
    FReader.FTextSelectionStart:=FReader.TextCharacterAt(X,Y);
    FReader.FTextSelectionEnd:=FReader.FTextSelectionStart;
    FReader.FTextSelectionRects:=nil; FReader.FTextSelecting:=FReader.FTextSelectionStart>=0;
    MouseCapture:=FReader.FTextSelecting; Invalidate; Exit;
  end;
  if Assigned(FReader) then FReader.FDrag:=Point(X-FReader.FPan.X,Y-FReader.FPan.Y);
end;

procedure TReaderSurface.MouseMove(Shift: TShiftState; X,Y: Integer);
begin
  inherited;
  if Assigned(FReader) and not (ssLeft in Shift) then FReader.AnnotationHover(X,Y);
  if Assigned(FReader) and FReader.FTextSelecting and (ssLeft in Shift) then
  begin FReader.UpdateTextSelection(X,Y); Exit; end;
  if Assigned(FReader) and FReader.FPDFSelecting and (ssLeft in Shift) then
  begin FReader.SelectPDFCharacter(FReader.PDFCharacterAt(X,Y)); Exit; end;
  if Assigned(FReader) and FReader.FInspect then
  begin FReader.MoveInspection(X,Y); Exit; end;
  if (ssLeft in Shift) and (ssCtrl in Shift) and Assigned(FReader) and Assigned(FReader.FPDF) then
  begin
    FReader.FPan:=Point(X-FReader.FDrag.X,Y-FReader.FDrag.Y);
    FReader.ClampPan;
    Invalidate;
  end;
end;

procedure TReaderSurface.MouseUp(Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
var Picture: Integer;
begin
  inherited;
  if Assigned(FReader) and (Button=mbLeft) then
  begin
    Picture:=FReader.FPictureClick; FReader.FPictureClick:=-1;
    if FReader.FTextSelecting then FReader.UpdateTextSelection(X,Y);
    FReader.FTextSelecting:=False; FReader.FPDFSelecting:=False; MouseCapture:=False;
    if FReader.FInspectionHold and FReader.FInspect then FReader.EndInspection;
    if (FReader.FAnnotationClick>=0) and not (ssCtrl in Shift) and
      (Abs(X-FReader.FAnnotationMouseDown.X)<=3) and (Abs(Y-FReader.FAnnotationMouseDown.Y)<=3) then
      FReader.AnnotationClick(X,Y);
    if FReader.FBookmarkClick and (Abs(X-FReader.FAnnotationMouseDown.X)<=3) and
      (Abs(Y-FReader.FAnnotationMouseDown.Y)<=3) then FReader.BookmarkClick(nil);
    if (FReader.FTextLinkClick>=0) and (FReader.FAnnotationClick<0) and not FReader.FBookmarkClick and
      not (ssCtrl in Shift) and (Abs(X-FReader.FAnnotationMouseDown.X)<=3) and
      (Abs(Y-FReader.FAnnotationMouseDown.Y)<=3) and
      (FReader.TextLinkTargetAt(X,Y)=FReader.FTextLinkClick) then
      FReader.NavigateTo(FReader.FTextLinkClick);
    FReader.FTextLinkClick:=-1;
    FReader.FAnnotationClick:=-1; FReader.FBookmarkClick:=False;
    if (Picture>=0) and not (ssCtrl in Shift) and
      (Abs(X-FReader.FAnnotationMouseDown.X)<=3) and (Abs(Y-FReader.FAnnotationMouseDown.Y)<=3) and
      (FReader.PictureAt(X,Y)=Picture) then FReader.ShowPicture(Picture);
  end;
end;

procedure TReaderSurface.WMCaptureChanged(var Message: TMessage);
begin
  inherited;
  if not Assigned(FReader) then Exit;
  FReader.FTextSelecting:=False; FReader.FPDFSelecting:=False;
  if not FReleasingMouse then FReader.FPictureClick:=-1;
  if FReader.FInspectionHold and FReader.FInspect then FReader.EndInspection;
end;

procedure TReaderSurface.WMLButtonUp(var Message: TWMLButtonUp);
begin
  // VCL releases its capture before calling MouseUp on this control.
  FReleasingMouse:=True;
  try inherited; finally FReleasingMouse:=False; end;
end;

constructor TReaderLoadThread.Create(const FileName: string; RasterEdge: Integer; TextEncoding: TReaderTextEncoding;
  RecoverRtf: Boolean);
begin
  inherited Create(True);
  FreeOnTerminate:=False; FFileName:=FileName; FRasterEdge:=RasterEdge; FTextEncoding:=TextEncoding;
  FRecoverRtf:=RecoverRtf;
end;

destructor TReaderLoadThread.Destroy;
begin inherited; Pages.Free; Document.Free; end;

procedure TReaderLoadThread.Execute;
var HR: HRESULT; Canceled: TFunc<Boolean>; Input: string;
begin
  HR:=CoInitializeEx(nil,COINIT_APARTMENTTHREADED);
  try
    try
      {$IFDEF MHL_SQL_PROFILE}
      if Assigned(BeforeLoadForProfile) then BeforeLoadForProfile();
      {$ENDIF}
      if Terminated then Exit;
      if DirectoryExists(FFileName) or IsRasterReaderFormat(ExtractFileExt(FFileName)) then
        Pages:=TReaderRaster.Create(FFileName,FRasterEdge,False,True)
      else
      begin
        Canceled:=function: Boolean begin Result:=Terminated; end;
        Input:=FFileName;
        if FRecoverRtf then Input:=RecoverRtfReaderFile(FFileName,Canceled);
        if Terminated then Exit;
        Document:=TReaderDocument.Create;
        try Document.Load(Input,Canceled,FTextEncoding);
        except
          on E: EReaderInvalidEpub do
          begin
            if not SameText(ExtractFileExt(FFileName),'.epub') or
              CanonicalBookCacheName(ExtractFileName(FFileName)).StartsWith(BOOK_CACHE_FILE_PREFIX+'epub-recovered-',True) then raise;
            FreeAndNil(Document);
            var Recovered:=RecoverEpubReaderFile(FFileName,Canceled);
            if Terminated then Exit;
            Document:=TReaderDocument.Create;
            Document.Load(Recovered,Canceled,FTextEncoding);
            RecoveredEpub:=True;
          end;
        end;
      end;
    except
      on E: EMHLComponentRequired do begin Error:=E.Message; RequiredComponent:=E.ComponentID; end;
      on E: Exception do Error:=E.Message;
    end;
  finally if Succeeded(HR) then CoUninitialize; end;
end;

constructor TReaderPageThread.Create(Reader: TReaderPDF; Page, RasterEdge, TargetWidth: Integer);
begin
  inherited Create(True);
  FreeOnTerminate:=False; FReader:=Reader; Index:=Page; FRasterEdge:=RasterEdge; FTargetWidth:=TargetWidth;
end;

procedure TReaderPageThread.Execute;
var HR: HRESULT;
begin
  HR:=CoInitializeEx(nil,COINIT_APARTMENTTHREADED);
  try
    try
      {$IFDEF MHL_SQL_PROFILE}
      if Assigned(BeforePageForProfile) then BeforePageForProfile();
      {$ENDIF}
      if not Terminated then FReader.PreparePage(Index,Prefetch,FRasterEdge,FTargetWidth);
    except on E: Exception do Error:=E.Message; end;
  finally if Succeeded(HR) then CoUninitialize; end;
end;

type
  TReaderContentsDialog = class(TForm)
  private
    FReader: TfrmBuiltinReader;
    FSearch: TEdit;
    FTree: TTreeView;
    FEmpty: TLabel;
    FGo: TButton;
    FNumbers: TCheckBox;
    FToolGuide: TContextToolGuide;
    FLastPageRedraw: UInt64;
    procedure NumbersChanged(Sender: TObject);
    procedure Filter(Sender: TObject);
    procedure OpenSelected(Sender: TObject);
    procedure TreeKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TreeResize(Sender: TObject);
    procedure DrawNode(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
      Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
  protected
    procedure DoShow; override;
  public
    constructor CreateFor(Reader: TfrmBuiltinReader);
    function SelectedChapter: Integer;
    procedure RefreshPageNumbers;
  end;

constructor TReaderContentsDialog.CreateFor(Reader: TfrmBuiltinReader);
var Row, Footer: TPanel; Close: TButton;
begin
  inherited CreateNew(Reader); FReader:=Reader;
  Caption:='Оглавление'; Position:=poOwnerFormCenter; BorderStyle:=bsSizeable;
  PixelsPerInch:=96; Font.PixelsPerInch:=96;
  ClientWidth:=624; ClientHeight:=640; Constraints.MinWidth:=460; Constraints.MinHeight:=360;
  Font.Name:='Segoe UI'; Font.Size:=10;
  Row:=TPanel.Create(Self); Row.Parent:=Self; Row.Align:=alTop; Row.Height:=44;
  Row.BevelOuter:=bvNone; Row.Padding.SetBounds(10,8,10,8);
  FSearch:=TEdit.Create(Self); FSearch.Parent:=Row; FSearch.Align:=alClient;
  FSearch.TextHint:='Найти главу…'; FSearch.OnChange:=Filter;
  FNumbers:=TReaderPaletteCheckBox.Create(Self); FNumbers.Parent:=Self; FNumbers.Align:=alTop; FNumbers.Top:=44;
  FNumbers.Height:=28; FNumbers.Caption:='Добавлять номера ненумерованным главам';
  FNumbers.Checked:=Reader.FNumberChapters; FNumbers.OnClick:=NumbersChanged;
  Footer:=TPanel.Create(Self); Footer.Parent:=Self; Footer.Align:=alBottom;
  Footer.Height:=44; Footer.BevelOuter:=bvNone;
  FGo:=TReaderPaletteButton.Create(Self); FGo.Parent:=Footer; FGo.SetBounds(380,8,110,28);
  FGo.Anchors:=[akRight,akBottom]; FGo.Caption:='Перейти'; FGo.Default:=True; FGo.ModalResult:=mrOk;
  Close:=TReaderPaletteButton.Create(Self); Close.Parent:=Footer; Close.SetBounds(500,8,112,28);
  Close.Anchors:=[akRight,akBottom]; Close.Caption:='Закрыть'; Close.Cancel:=True; Close.ModalResult:=mrCancel;
  FToolGuide:=TContextToolGuide.CreateForTool(Self,Footer,'reader-contents','Как пользоваться оглавлением',
    'Введите часть названия, чтобы найти главу. Раскройте стрелку рядом с главой, чтобы увидеть её подразделы.',
    'Выберите строку и нажмите «Перейти» или дважды щёлкните по заголовку. Флажок над списком добавляет номера главам, у которых нет номера в книге.',
    0,'',Reader.FSettingsFile);
  FToolGuide.HelpButton.Anchors:=[akLeft,akTop];
  FToolGuide.HelpButton.SetBounds(12,8,28,28);
  FTree:=TReaderPaletteTree.Create(Self); FTree.Parent:=Self; FTree.Align:=alClient;
  FTree.ReadOnly:=True; FTree.RowSelect:=True; FTree.HideSelection:=False;
  FTree.ShowLines:=False; FTree.ShowRoot:=True; FTree.ShowButtons:=True; FTree.BorderStyle:=bsNone;
  FTree.Font.Size:=11; FTree.Indent:=22; OnResize:=TreeResize;
  FTree.Name:='ReaderContentsOutline';
  FTree.OnAdvancedCustomDrawItem:=DrawNode; FTree.OnDblClick:=OpenSelected; FTree.OnKeyDown:=TreeKey;
  FEmpty:=TLabel.Create(Self); FEmpty.Parent:=Self;
  FEmpty.Caption:='Главы не найдены';
  FEmpty.AutoSize:=False; FEmpty.WordWrap:=True; FEmpty.AlignWithMargins:=True;
  FEmpty.Margins.SetBounds(12,8,12,8); FEmpty.Align:=alClient;
  Filter(nil); Reader.ApplyWindowPalette(Self);
  ScaleForPPI(Screen.PixelsPerInch);
  ClientWidth:=MulDiv(624,CurrentPPI,96);
  ClientHeight:=Min(MulDiv(640,CurrentPPI,96),Max(MulDiv(320,CurrentPPI,96),Monitor.WorkareaRect.Height-80));
  TreeResize(nil); ActiveControl:=FSearch;
end;

procedure TReaderContentsDialog.DoShow;
begin
  inherited;
  FReader.RequestGlobalPages;
  FToolGuide.FirstUse;
end;

procedure TReaderContentsDialog.TreeResize(Sender: TObject);
begin
  if Assigned(FTree) and not (csDestroying in ComponentState) and not (csDestroying in FTree.ComponentState) then
    SendMessage(FTree.Handle,TVM_SETITEMHEIGHT,MulDiv(28,CurrentPPI,96),0);
end;

procedure DrawReaderChapterLabel(Canvas: TCanvas; Bounds: TRect; const Title, Page: string;
  PPI: Integer; Bold: Boolean; Background, Foreground: TColor);
var PageBounds: TRect;
begin
  Dec(Bounds.Right,MulDiv(8,PPI,96));
  Canvas.Font.Style:=[];
  if Page<>'' then
  begin
    PageBounds:=Bounds;
    PageBounds.Left:=Max(Bounds.Left,Bounds.Right-Max(MulDiv(44,PPI,96),Canvas.TextWidth(Page)));
    Canvas.Font.Color:=ReaderBlendColor(Background,Foreground,171);
    DrawText(Canvas.Handle,PChar(Page),Length(Page),PageBounds,DT_RIGHT or DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
    Bounds.Right:=PageBounds.Left-MulDiv(8,PPI,96);
  end;
  Canvas.Font.Color:=Foreground;
  if Bold then Canvas.Font.Style:=[fsBold];
  if Bounds.Right>Bounds.Left then
    DrawText(Canvas.Handle,PChar(Title),Length(Title),Bounds,DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TReaderContentsDialog.DrawNode(Sender: TCustomTreeView; Node: TTreeNode; State: TCustomDrawState;
  Stage: TCustomDrawStage; var PaintImages, DefaultDraw: Boolean);
var Chapter: Integer; Bounds, TextBounds: TRect; Selected, Bold: Boolean; Background: TColor;
begin
  Chapter:=NativeInt(Node.Data);
  if (Chapter<0) or (Chapter>=FReader.ChapterCount) then Exit;
  Selected:=(cdsSelected in State) or Node.Selected;
  Bold:=FReader.FChapterDepths[Chapter]<=0;
  Background:=FTree.Color;
  if Selected then Background:=ReaderBlendColor(Background,FTree.Font.Color,36);
  if Stage=cdPrePaint then
  begin
    FTree.Canvas.Brush.Color:=Background;
    FTree.Canvas.Font.Color:=FTree.Font.Color;
    Exit;
  end;
  if Stage<>cdPostPaint then Exit;
  // Keep the native expander and hierarchy to the left of the text.
  Bounds:=Node.DisplayRect(False); TextBounds:=Node.DisplayRect(True);
  Bounds.Left:=Max(TextBounds.Left,0); Bounds.Right:=FTree.ClientWidth;
  if Bounds.IsEmpty then Exit;
  FTree.Canvas.Brush.Color:=Background;
  FTree.Canvas.FillRect(Bounds);
  DrawReaderChapterLabel(FTree.Canvas,Bounds,Node.Text,FReader.ChapterPageLabel(Chapter),CurrentPPI,
    Bold,Background,FTree.Font.Color);
end;

procedure TReaderContentsDialog.RefreshPageNumbers;
begin
  if not (FReader.GlobalPaginationReady or FReader.FGlobalPagesFailed) and
    (GetTickCount64-FLastPageRedraw<120) then Exit;
  FLastPageRedraw:=GetTickCount64;
  FTree.Invalidate;
end;

procedure TfrmBuiltinReader.DrawChapterItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
var Title, Page: string; Depth: Integer; Background, Foreground: TColor;
begin
  if (Index<0) or (Index>=FChapters.Items.Count) then Exit;
  FChapters.Canvas.Font.Assign(FChapters.Font);
  if odComboBoxEdit in State then
  begin
    if Index<FChapterOutline.Count then Title:=FChapterOutline[Index].Trim else Title:=FChapters.Items[Index];
    Depth:=0;
  end
  else begin Title:=FChapterOutline[Index].Trim; Depth:=FChapterDepths[Index]; Page:=ChapterPageLabel(Index); end;
  Background:=ThemeBackground; Foreground:=ThemeText;
  if (odSelected in State) and not (odComboBoxEdit in State) then
  begin Background:=RGB(51,102,168); Foreground:=clWhite; end;
  FChapters.Canvas.Brush.Color:=Background;
  FChapters.Canvas.FillRect(Rect);
  Inc(Rect.Left,MulDiv(10+Max(0,Depth)*18,CurrentPPI,96));
  DrawReaderChapterLabel(FChapters.Canvas,Rect,Title,Page,CurrentPPI,Depth=0,Background,Foreground);
end;

procedure TReaderContentsDialog.NumbersChanged(Sender: TObject);
begin FReader.SetNumberChapters(FNumbers.Checked); Filter(nil); end;

procedure TReaderContentsDialog.Filter(Sender: TObject);
var I, Selected, Depth, Parent, FirstMatch: Integer; Pattern: string;
  Parents: TArray<Integer>; Included, Matches: TArray<Boolean>; Nodes: TArray<TTreeNode>;
  Stack: array[0..16] of Integer;
begin
  Pattern:=Trim(FSearch.Text); Pattern:=Pattern.ToLower.Replace('ё','е'); Selected:=FReader.FChapters.ItemIndex;
  if Assigned(FTree.Selected) then Selected:=SelectedChapter;
  SetLength(Parents,FReader.FChapters.Items.Count); SetLength(Included,Length(Parents));
  SetLength(Matches,Length(Parents)); SetLength(Nodes,Length(Parents));
  for I:=0 to High(Stack) do Stack[I]:=-1;
  FirstMatch:=-1;
  for I:=0 to High(Parents) do
  begin
    Depth:=EnsureRange(FReader.FChapterDepths[I]+1,0,High(Stack)); Parent:=Depth-1;
    while (Parent>=0) and (Stack[Parent]<0) do Dec(Parent);
    if Parent>=0 then Parents[I]:=Stack[Parent] else Parents[I]:=-1;
    Stack[Depth]:=I; for var D:=Depth+1 to High(Stack) do Stack[D]:=-1;
    Matches[I]:=(Pattern='') or FReader.FChapters.Items[I].ToLower.Replace('ё','е').Contains(Pattern);
    if Matches[I] then
    begin
      if FirstMatch<0 then FirstMatch:=I;
      Included[I]:=True; Parent:=Parents[I];
      while Parent>=0 do begin Included[Parent]:=True; Parent:=Parents[Parent]; end;
    end;
  end;
  if (Selected<0) or (Selected>=Length(Matches)) or not Matches[Selected] then Selected:=FirstMatch;
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    for I:=0 to High(Parents) do
      if Included[I] then
      begin
        Parent:=Parents[I];
        if Parent>=0 then Nodes[I]:=FTree.Items.AddChild(Nodes[Parent],FReader.FChapterOutline[I].Trim)
        else Nodes[I]:=FTree.Items.Add(nil,FReader.FChapterOutline[I].Trim);
        Nodes[I].Data:=Pointer(NativeInt(I));
      end;
    for I:=0 to High(Nodes) do
      if Assigned(Nodes[I]) then Nodes[I].Expanded:=(Pattern<>'') or (Nodes[I].Level=0);
    if Selected>=0 then begin FTree.Selected:=Nodes[Selected]; Nodes[Selected].MakeVisible; end;
    FGo.Enabled:=Assigned(FTree.Selected);
  finally FTree.Items.EndUpdate; end;
  FTree.Visible:=FirstMatch>=0;
  FEmpty.Visible:=not FTree.Visible;
end;

function TReaderContentsDialog.SelectedChapter: Integer;
begin
  Result:=-1;
  if Assigned(FTree.Selected) then Result:=NativeInt(FTree.Selected.Data);
end;

procedure TReaderContentsDialog.OpenSelected(Sender: TObject);
begin if SelectedChapter>=0 then ModalResult:=mrOk; end;

procedure TReaderContentsDialog.TreeKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin if Key=VK_RETURN then begin OpenSelected(nil); Key:=0; end; end;

type
  TReaderSearchHit = record Page, Position, Count: Integer; end;
  TReaderSearchResults = class(TForm)
  private
    FReader: TfrmBuiltinReader;
    FQuery: string;
    FHits: TList<TReaderSearchHit>;
    FList: TListView;
    FStatus: TLabel;
    FTimer: TTimer;
    FStop: TButton;
    FPage, FPosition, FTotal, FLastPageCount: Integer;
    procedure Tick(Sender: TObject);
    procedure StopClick(Sender: TObject);
    procedure OpenSelected(Sender: TObject);
    procedure ItemData(Sender: TObject; Item: TListItem);
    procedure ListKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure UpdateStatus(const Stage: string);
  public
    constructor CreateFor(Reader: TfrmBuiltinReader; const Query: string);
    destructor Destroy; override;
    function SelectedHit(out Hit: TReaderSearchHit): Boolean;
  end;

constructor TReaderSearchResults.CreateFor(Reader: TfrmBuiltinReader; const Query: string);
var Row: TPanel; LabelText: TLabel; Button: TButton;
begin
  inherited CreateNew(Reader); FReader:=Reader; FQuery:=Query; FHits:=TList<TReaderSearchHit>.Create;
  Caption:='Результаты поиска'; Position:=poOwnerFormCenter; PopupMode:=pmExplicit; PopupParent:=Reader;
  ClientWidth:=740; ClientHeight:=460; Constraints.MinWidth:=520; Constraints.MinHeight:=300;
  Font.Name:='Segoe UI'; Font.Size:=10; BorderStyle:=bsSizeable;
  LabelText:=TLabel.Create(Self); LabelText.Parent:=Self; LabelText.Align:=alTop; LabelText.Height:=48;
  LabelText.WordWrap:=True; LabelText.Caption:='Поиск: «'+Query+'»'+sLineBreak+
    'Дважды нажмите на результат, чтобы перейти к тексту.';
  Row:=TPanel.Create(Self); Row.Parent:=Self; Row.Align:=alBottom; Row.Height:=76; Row.BevelOuter:=bvNone;
  FStatus:=TLabel.Create(Self); FStatus.Parent:=Row; FStatus.SetBounds(10,2,720,30);
  FStatus.AutoSize:=False; FStatus.WordWrap:=True; FStatus.Anchors:=[akLeft,akRight,akTop];
  FStop:=TReaderPaletteButton.Create(Self); FStop.Parent:=Row; FStop.SetBounds(10,38,152,30);
  FStop.Caption:='Остановить поиск'; FStop.OnClick:=StopClick;
  Button:=TReaderPaletteButton.Create(Self); Button.Parent:=Row; Button.SetBounds(462,38,158,30);
  Button.Anchors:=[akRight,akBottom]; Button.Caption:='Перейти к результату'; Button.OnClick:=OpenSelected; Button.Default:=True;
  Button:=TReaderPaletteButton.Create(Self); Button.Parent:=Row; Button.SetBounds(630,38,100,30);
  Button.Anchors:=[akRight,akBottom]; Button.Caption:='Закрыть'; Button.ModalResult:=mrCancel; Button.Cancel:=True;
  FList:=TListView.Create(Self); FList.Parent:=Self; FList.Align:=alClient; FList.ViewStyle:=vsReport;
  FList.OwnerData:=True; FList.ReadOnly:=True; FList.RowSelect:=True; FList.HideSelection:=False;
  with FList.Columns.Add do begin Caption:='№'; Width:=46; end;
  with FList.Columns.Add do begin Caption:='Страница книги'; Width:=110; end;
  with FList.Columns.Add do begin Caption:='Глава'; Width:=240; end;
  with FList.Columns.Add do begin Caption:='Текст вокруг совпадения'; Width:=480; end;
  FList.OnData:=ItemData; FList.OnDblClick:=OpenSelected; FList.OnKeyDown:=ListKey;
  FTimer:=TTimer.Create(Self); FTimer.Interval:=15; FTimer.OnTimer:=Tick;
  UpdateStatus('Поиск…'); Reader.ApplyWindowPalette(Self); ActiveControl:=FList;
end;

destructor TReaderSearchResults.Destroy;
begin if Assigned(FTimer) then FTimer.Enabled:=False; FHits.Free; inherited; end;

procedure TReaderSearchResults.UpdateStatus(const Stage: string);
begin
  FStatus.Caption:=Stage+' · Совпадений: '+IntToStr(FTotal);
  if (FTotal>0) and not Assigned(FReader.FPDF) and not FReader.FGlobalPagesDone then
    if FReader.FGlobalPagesFailed then FStatus.Caption:=FStatus.Caption+' · Позиции показаны в процентах'
    else FStatus.Caption:=FStatus.Caption+' · Рассчитываются страницы книги…';
  if FTotal>FHits.Count then FStatus.Caption:=FStatus.Caption+'; в списке первые '+IntToStr(FHits.Count)+'. Уточните запрос.';
end;

procedure TReaderSearchResults.StopClick(Sender: TObject);
begin FTimer.Enabled:=False; FStop.Enabled:=False; UpdateStatus('Поиск остановлен'); end;

procedure TReaderSearchResults.Tick(Sender: TObject);
var Started: UInt64; P, Finish: Integer; Match: TPDFMatch; Hit: TReaderSearchHit; Done: Boolean;
begin
  FTimer.Enabled:=False; Started:=GetTickCount64; Done:=FPosition<0;
  if FLastPageCount<>FReader.FGlobalPages.Count then begin FLastPageCount:=FReader.FGlobalPages.Count; FList.Invalidate; end;
  try
    if not Done then repeat
      if Assigned(FReader.FPDF) then
      begin
        if FPage>=FReader.FPDF.PageCount then begin Done:=True; Break; end;
        if not FReader.FPDF.FindOnPage(FPage,FQuery,FPosition,Match,FReader.FSearchCase.Checked,FReader.FSearchWord.Checked) then
        begin Inc(FPage); FPosition:=0; Continue; end;
        Hit.Page:=FPage; Hit.Position:=Match.Index; Hit.Count:=Match.Count;
        FPosition:=Match.Index+Max(1,Match.Count);
      end
      else
      begin
        if FPosition>=FReader.FLength then begin Done:=True; Break; end;
        Finish:=Min(FReader.FLength,FPosition+32768+Length(FQuery)-1);
        P:=FReader.FindTextRange(FQuery,FPosition,Finish,False);
        if P<0 then
        begin
          if Finish=FReader.FLength then begin Done:=True; Break; end;
          FPosition:=Finish-Length(FQuery)+1; Continue;
        end;
        Hit.Page:=-1; Hit.Position:=P; Hit.Count:=Length(FQuery); FPosition:=P+Max(1,Hit.Count);
      end;
      Inc(FTotal);
      // Keep list memory bounded. Continue counting the entire document and
      // create context only for visible rows, without formatting any page.
      if FHits.Count<10000 then FHits.Add(Hit);
    until GetTickCount64-Started>=12;
    FList.Items.Count:=FHits.Count; if FHits.Count>0 then FReader.RequestGlobalPages;
    if Done then
    begin
      FPosition:=-1; FStop.Enabled:=False; UpdateStatus('Поиск завершён');
      if not Assigned(FReader.FPDF) and not FReader.FGlobalPagesDone and not FReader.FGlobalPagesFailed and (FTotal>0) then FTimer.Enabled:=True;
    end
    else begin UpdateStatus('Поиск…'); FTimer.Enabled:=True; end;
  except
    on E: Exception do begin FStop.Enabled:=False; UpdateStatus('Не удалось завершить поиск: '+E.Message); end;
  end;
end;

procedure TReaderSearchResults.ItemData(Sender: TObject; Item: TListItem);
var Hit: TReaderSearchHit; Context, Title, Page: string; I, Number, PagePosition: Integer;
begin
  if (Item.Index<0) or (Item.Index>=FHits.Count) then Exit;
  Hit:=FHits[Item.Index]; Title:='';
  if Hit.Page>=0 then
  begin
    Page:=IntToStr(Hit.Page+1);
    I:=FReader.ChapterIndexAt(Hit.Page); if I>=0 then Title:=FReader.ChapterTitle(I);
    Context:=FReader.FPDF.TextRange(Hit.Page,Max(0,Hit.Position-55),Hit.Count+140);
  end
  else
  begin
    PagePosition:=FReader.TextMatchPagePosition(Hit.Position);
    Number:=FReader.GlobalPageAt(PagePosition);
    if Number>0 then Page:=IntToStr(Number) else Page:='… ('+IntToStr(Round(PagePosition*100/Max(1,FReader.FLength)))+'%)';
    I:=FReader.ChapterIndexAt(PagePosition); if I>=0 then Title:=FReader.ChapterTitle(I);
    Context:=ReaderTextRange(FReader.FRichEdit,Max(0,Hit.Position-55),Hit.Count+140);
  end;
  Item.Caption:=IntToStr(Item.Index+1);
  Item.SubItems.Clear; Item.SubItems.Add(Page); Item.SubItems.Add(Title);
  Item.SubItems.Add(TRegEx.Replace(Context,'\s+',' ').Trim);
end;

function TReaderSearchResults.SelectedHit(out Hit: TReaderSearchHit): Boolean;
begin
  Result:=Assigned(FList.Selected) and (FList.Selected.Index>=0) and (FList.Selected.Index<FHits.Count);
  if Result then Hit:=FHits[FList.Selected.Index];
end;

procedure TReaderSearchResults.OpenSelected(Sender: TObject);
var Hit: TReaderSearchHit;
begin if SelectedHit(Hit) then ModalResult:=mrOk; end;

procedure TReaderSearchResults.ListKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin if Key=VK_RETURN then begin OpenSelected(nil); Key:=0; end; end;

procedure TfrmBuiltinReader.ShowSearchResults(const Query: string);
var Dialog: TReaderSearchResults; Hit: TReaderSearchHit; Match: TPDFMatch;
begin
  StopSearch;
  if not FReady or (Query='') then Exit;
  if Assigned(FPDF) and not FPDF.HasTextSearch then
  begin ShowSearchStatus('В этом формате нет текстового слоя. Поиск недоступен.'); Exit; end;
  FSearchQuery:=Copy(Query,1,1024); FSearch.Text:=FSearchQuery;
  Dialog:=TReaderSearchResults.CreateFor(Self,FSearchQuery);
  try
    if (Dialog.ShowModal=mrOk) and Dialog.SelectedHit(Hit) then
    begin
      if Hit.Page<0 then ShowTextMatch(Hit.Position,Hit.Count)
      else if FPDF.FindOnPage(Hit.Page,FSearchQuery,Hit.Position,Match,FSearchCase.Checked,FSearchWord.Checked) then
      begin
        FPDFQuery:=FSearchQuery; FPDFMatchPage:=Hit.Page; FPDFMatchIndex:=Match.Index; FPDFRects:=Match.Rects;
        if Hit.Page=FPage then RenderPage else NavigateTo(Hit.Page);
      end;
      ShowSearchStatus('Выбран результат · F3 — следующий · Shift+F3 — предыдущий');
    end;
  finally Dialog.Free; end;
end;

procedure TfrmBuiltinReader.SearchResultsClick(Sender: TObject);
begin ShowSearchResults(FSearch.Text); end;

constructor TfrmBuiltinReader.Create(AOwner: TComponent);
var SearchRow, NavigationRow, OptionsRow: TPanel; Button: TButton; MenuItem: TMenuItem; I,J: Integer;
  procedure SearchButton(const Text: string; Width: Integer; Handler: TNotifyEvent);
  begin
    Button:=TReaderPaletteButton.Create(Self); Button.Parent:=SearchRow; Button.Align:=alRight;
    Button.Width:=Width; Button.Caption:=Text; Button.OnClick:=Handler; Button.TabStop:=False;
  end;
  function SearchCheck(const Text: string; Width: Integer): TCheckBox;
  begin
    Result:=TReaderPaletteCheckBox.Create(Self); Result.Parent:=OptionsRow; Result.Align:=alLeft;
    Result.Left:=MaxInt; Result.Width:=Width; Result.Caption:=Text; Result.OnClick:=SearchOptionsClick;
  end;
begin
  inherited CreateNew(AOwner);
  StyleName:='Windows'; StyleElements:=[];
  if AOwner is TCustomForm then
  begin PopupMode:=pmExplicit; PopupParent:=TCustomForm(AOwner); end;
  FNavigationKeys:=DefaultReaderNavigationKeys;
  Caption:='HomeLibre — Читалка';
  Icon.LoadFromResourceName(HInstance,'ZZ_HOME_LIBRE_READER_ICON');
  Position:=poScreenCenter; SetBounds(0,0,820,680); FRestoredBounds:=BoundsRect;
  Constraints.MinWidth:=640; Constraints.MinHeight:=360;
  Font.Name:='Segoe UI'; Font.Size:=9; KeyPreview:=True; DoubleBuffered:=True;
  PrepareReaderFonts;
  FFontSize:=14; FFontName:=AvailableReaderFont('PT Serif'); FLinePercent:=110; FMargin:=32; FMaxTextWidth:=960; FBookFormatting:=True; FShowFootnotes:=True; FInspectionPercent:=150;
  for I:=Low(FHeadingColors) to High(FHeadingColors) do for J:=0 to 1 do FHeadingColors[I,J]:=clDefault;
  for I:=Low(FThemeBackgrounds) to High(FThemeBackgrounds) do
  begin
    FThemeBackgrounds[I]:=clDefault;
    FThemeTexts[I]:=clDefault;
    FThemeProgress[I]:=clDefault;
  end;
  FPDFMatchPage:=-1; FPDFMatchIndex:=-1;
  FTextMatch:=-1; FHighlightColor:=$0080E5FF; FHighlighted:=TList<TPoint>.Create;
  FTypographyDirty:=True; FStyledIntervals:=TList<TPoint>.Create; FChapterOutline:=TStringList.Create;
  FChapterSourceTitles:=TStringList.Create; FChapterDepths:=TList<Integer>.Create; FNumberChapters:=True;
  FGlobalPages:=TList<Integer>.Create; FMeasureBitmap:=TBitmap.Create; FMeasureBitmap.SetSize(1,1);
  FZoom:=100; FPrefetchedForPage:=-1; FPages:=TList<Integer>.Create; FPages.Add(0);
  FBitmap:=TBitmap.Create; FBitmap.PixelFormat:=pf32bit;
  FToolbarItems:=TList<TControl>.Create;
  FTop:=TPanel.Create(Self); FTop.Parent:=Self; FTop.Align:=alTop; FTop.Height:=92; FTop.BevelOuter:=bvNone;
  FTop.Name:='ReaderToolbar'; FTop.Caption:='';
  FButtons:=TPanel.Create(Self); FButtons.Parent:=FTop; FButtons.Align:=alTop; FButtons.Height:=38; FButtons.BevelOuter:=bvNone;
  MakeButton('‹',PreviousClick,30); MakeButton('›',NextClick,30);
  MakeButton('−',SmallerClick,30); MakeButton('+',BiggerClick,30);
  FThemes:=TReaderPaletteCombo.Create(Self); FThemes.Parent:=FButtons; FThemes.Tag:=108; FToolbarItems.Add(FThemes);
  FThemes.Name:='ReaderThemeSelector';
  FThemes.Width:=108;
  FThemes.Items.Text:='Светлая'+#13+'Бумага'+#13+'Сепия'+#13+'Серая'+#13+'Тёмная'+#13+'Ночь'+#13+'Моя тема';
  FThemes.ItemIndex:=0; FThemes.OnChange:=ThemeClick; FThemes.ShowHint:=True;
  FThemes.Hint:='Цветовая тема; для PDF тёмные темы включают инверсию страниц';
  FFitButton:=TReaderPaletteButton.Create(Self); FFitButton.Parent:=FButtons; FFitButton.Tag:=80; FToolbarItems.Add(FFitButton);
  TReaderPaletteButton(FFitButton).Toolbar:=True; FFitButton.Name:='ReaderFitPage';
  FFitButton.Left:=MaxInt; FFitButton.Width:=72; FFitButton.Caption:='Вписать';
  FFitButton.OnClick:=FitPageClick; FFitButton.Visible:=False;
  FFitButton.Hint:='Вписать страницу в окно'; FFitButton.ShowHint:=True;
  FOriginalRasterButton:=TReaderPaletteButton.Create(Self);
  FOriginalRasterButton.Parent:=FButtons;
  FOriginalRasterButton.Name:='ReaderOriginalRasterButton';
  FOriginalRasterButton.Caption:='100%'; FOriginalRasterButton.Tag:=52;
  FOriginalRasterButton.TabStop:=False; FOriginalRasterButton.Visible:=False;
  FOriginalRasterButton.Hint:='Исходный масштаб изображения'; FOriginalRasterButton.ShowHint:=True;
  FOriginalRasterButton.OnClick:=OriginalRasterClick;
  TReaderPaletteButton(FOriginalRasterButton).Toolbar:=True;
  FToolbarItems.Add(FOriginalRasterButton);
  MakeButton('🔖︎',BookmarkSaveClick,34);
  MakeButton('✎',NotesClick,34);
  MakeButton('Закладки и заметки',NotesManageClick,154);
  MakeButton('Вид',StyleClick,50);
  MakeButton('Поиск',SearchClick,92);
  FChapterPath:=TLabel.Create(Self); FChapterPath.Name:='ReaderChapterPath';
  FChapterPath.Caption:='';
  FChapterPath.Visible:=False;
  FChapterPath.Parent:=FTop; FChapterPath.AutoSize:=False;
  FChapterPath.Layout:=tlCenter; FChapterPath.EllipsisPosition:=epEndEllipsis;
  FChapterPath.Font.Name:='Segoe UI'; FChapterPath.Font.Size:=9; FChapterPath.ShowHint:=True;
  FChapterPath.Hint:='Текущая глава и её разделы';
  FContentsRow:=TPanel.Create(Self); FContentsRow.Name:='ReaderContentsRow'; FContentsRow.Caption:='';
  FContentsRow.Parent:=FTop; FContentsRow.BevelOuter:=bvNone;
  FHideInterface:=TReaderPaletteButton.Create(Self); FHideInterface.Parent:=FContentsRow;
  FHideInterface.Name:='ReaderHideInterface'; FHideInterface.Caption:='Скрыть интерфейс';
  TReaderPaletteButton(FHideInterface).Toolbar:=True;
  FHideInterface.OnClick:=InterfaceClick; FHideInterface.TabStop:=False;
  FHideInterface.Hint:='Скрыть меню и панели, сохранив размер окна'; FHideInterface.ShowHint:=True;
  FFullScreenButton:=TReaderPaletteButton.Create(Self); FFullScreenButton.Parent:=FContentsRow;
  FFullScreenButton.Name:='ReaderFullScreen';
  FFullScreenButton.Caption:='На весь экран';
  TReaderPaletteButton(FFullScreenButton).Toolbar:=True;
  TReaderPaletteButton(FFullScreenButton).Icon:=rciFullScreen; TReaderPaletteButton(FFullScreenButton).IconOnly:=True;
  FFullScreenButton.OnClick:=FullScreenClick; FFullScreenButton.TabStop:=False;
  FFullScreenButton.Hint:='На весь экран / В окне (F11)'; FFullScreenButton.ShowHint:=True;
  FContentsButton:=TReaderPaletteButton.Create(Self); FContentsButton.Parent:=FContentsRow;
  FContentsButton.Name:='ReaderContents'; FContentsButton.Caption:='Оглавление';
  TReaderPaletteButton(FContentsButton).Toolbar:=True;
  TReaderPaletteButton(FContentsButton).Icon:=rciContents; TReaderPaletteButton(FContentsButton).IconOnly:=True; FContentsButton.Hint:='Оглавление (Ctrl+T)';
  FContentsButton.ShowHint:=True; FContentsButton.Visible:=False; FContentsButton.OnClick:=ContentsClick;
  FChapters:=TReaderChapterSelector.Create(Self); FChapters.Name:='ReaderChapterSelector';
  TReaderChapterSelector(FChapters).OpenContents:=ContentsClick; FChapters.Parent:=FContentsRow; FChapters.DropDownCount:=20;
  FChapters.Visible:=False;
  FChapters.TextHint:='Содержание книги'; FChapters.Style:=csOwnerDrawFixed; FChapters.ItemHeight:=24; FChapters.OnDrawItem:=DrawChapterItem; FChapters.OnChange:=ChapterClick; FChapters.Hint:='Содержание книги'; FChapters.ShowHint:=True;
  FBottom:=TPanel.Create(Self); FBottom.Parent:=Self; FBottom.Align:=alBottom; FBottom.Height:=40; FBottom.BevelOuter:=bvNone;
  FBottom.Name:='ReaderFooter'; FBottom.Caption:='';
  FStatus:=TLabel.Create(Self); FStatus.Parent:=FBottom; FStatus.Align:=alClient; FStatus.Layout:=tlCenter; FStatus.Alignment:=taCenter;
  FStatus.Caption:='Колесо — страницы · Ctrl+колесо — размер · F11 — полный экран · Ctrl+F — поиск';
  FPercentLabel:=TLabel.Create(Self); FPercentLabel.Name:='ReaderReadingPercent';
  FPercentLabel.Parent:=FBottom; FPercentLabel.AlignWithMargins:=True;
  FPercentLabel.Margins.SetBounds(8,0,4,0); FPercentLabel.AutoSize:=True;
  FPercentLabel.Align:=alLeft; FPercentLabel.Layout:=tlCenter;
  FPercentLabel.Hint:='Прочитано';
  FPercentLabel.ShowHint:=True; FPercentLabel.Visible:=False;
  FPageJumpPanel:=TPanel.Create(Self); FPageJumpPanel.Parent:=FBottom;
  FPageJumpPanel.Name:='ReaderPageJumpPanel'; FPageJumpPanel.Caption:='';
  FPageJumpPanel.BevelOuter:=bvNone; FPageJumpPanel.Width:=106;
  FPageJumpPanel.Left:=MaxInt; FPageJumpPanel.Align:=alLeft; FPageJumpPanel.Visible:=False;
  FPageIndicator:=TReaderPaletteButton.Create(Self); FPageIndicator.Parent:=FPageJumpPanel;
  FPageIndicator.Name:='ReaderPageIndicator'; FPageIndicator.Align:=alClient;
  TReaderPaletteButton(FPageIndicator).Toolbar:=True;
  FPageIndicator.Caption:='Страница…'; FPageIndicator.Cursor:=crHandPoint;
  FPageIndicator.Hint:='Перейти к странице (Ctrl+G)'; FPageIndicator.ShowHint:=True;
  FPageIndicator.OnClick:=BeginPageJump;
  FPageJumpEdit:=TEdit.Create(Self); FPageJumpEdit.Parent:=FPageJumpPanel;
  FPageJumpEdit.Name:='ReaderPageNumber'; FPageJumpEdit.NumbersOnly:=True; FPageJumpEdit.MaxLength:=10;
  FPageJumpEdit.Align:=alLeft; FPageJumpEdit.Width:=49; FPageJumpEdit.Alignment:=taRightJustify;
  FPageJumpEdit.AlignWithMargins:=True; FPageJumpEdit.Margins.SetBounds(2,2,2,2);
  FPageJumpEdit.TextHint:='Страница'; FPageJumpEdit.Hint:='Номер страницы · Enter — перейти · Esc — закрыть';
  FPageJumpEdit.ShowHint:=True; FPageJumpEdit.Visible:=False; FPageJumpEdit.OnExit:=EndPageJump;
  FPageJumpEdit.OnKeyPress:=PageJumpKeyPress;
  FPageJumpTotal:=TLabel.Create(Self); FPageJumpTotal.Parent:=FPageJumpPanel;
  FPageJumpTotal.Name:='ReaderPageTotal'; FPageJumpTotal.Caption:=' / …'; FPageJumpTotal.AutoSize:=False;
  FPageJumpTotal.Align:=alClient; FPageJumpTotal.Layout:=tlCenter; FPageJumpTotal.Visible:=False;
  FProgressLine:=TReaderProgress.Create(Self); FProgressLine.Parent:=FBottom; FProgressLine.Align:=alBottom;
  FProgressLine.Name:='ReaderProgressLine';
  FProgressLine.Height:=14; FProgressLine.OnPaint:=PaintProgress; FProgressLine.Cursor:=crHandPoint;
  FShowChapterTicks:=True; FShowFullScreenProgress:=True;
  FProgressLine.Hint:='Щёлкните или перетащите, чтобы перейти к нужному месту книги'; FProgressLine.ShowHint:=True;
  FProgressLine.OnMouseDown:=ProgressMouseDown; FProgressLine.OnMouseMove:=ProgressMouseMove; FProgressLine.OnMouseUp:=ProgressMouseUp;
  FFootnotesPanel:=TPanel.Create(Self); FFootnotesPanel.Parent:=Self;
  FFootnotesPanel.Align:=alBottom; FFootnotesPanel.Top:=0; FFootnotesPanel.Height:=110;
  FFootnotesPanel.BevelOuter:=bvNone; FFootnotesPanel.Caption:=''; FFootnotesPanel.Visible:=False;
  for I:=Low(FFootnoteColumns) to High(FFootnoteColumns) do
  begin
    FFootnoteColumns[I]:=TPanel.Create(Self); FFootnoteColumns[I].Parent:=FFootnotesPanel;
    FFootnoteColumns[I].BevelOuter:=bvNone; FFootnoteColumns[I].Caption:='';
    FFootnoteColumns[I].ParentColor:=True; FFootnoteColumns[I].StyleElements:=[];
    FFootnoteColumns[I].Padding.SetBounds(16,8,16,8);
    with TBevel.Create(Self) do begin Parent:=FFootnoteColumns[I]; Align:=alTop; Height:=6; Shape:=bsTopLine; end;
    FFootnoteLabels[I]:=TLabel.Create(Self); FFootnoteLabels[I].Parent:=FFootnoteColumns[I];
    FFootnoteLabels[I].Align:=alTop; FFootnoteLabels[I].AutoSize:=False; FFootnoteLabels[I].Height:=24;
    FFootnoteLabels[I].Font.Style:=[fsBold]; FFootnoteLabels[I].Caption:='Сноски на этой странице';
    FFootnoteMemos[I]:=TMemo.Create(Self); FFootnoteMemos[I].Parent:=FFootnoteColumns[I];
    FFootnoteMemos[I].Name:='ReaderPageFootnotes'+IntToStr(I+1);
    FFootnoteMemos[I].Align:=alClient; FFootnoteMemos[I].ReadOnly:=True; FFootnoteMemos[I].WordWrap:=True;
    FFootnoteMemos[I].ScrollBars:=ssVertical; FFootnoteMemos[I].BorderStyle:=bsNone;
    FFootnoteMemos[I].Font.Name:='Segoe UI'; FFootnoteMemos[I].Font.Size:=10;
    FFootnoteMemos[I].Font.Quality:=fqClearTypeNatural;
    FFootnoteMemos[I].StyleElements:=FFootnoteMemos[I].StyleElements-[seClient,seFont];
  end;
  FSearchPanel:=TPanel.Create(Self); FSearchPanel.Name:='ReaderSearchPanel'; FSearchPanel.Caption:='';
  FSearchPanel.Parent:=Self; FSearchPanel.Align:=alTop; FSearchPanel.Height:=98; FSearchPanel.Visible:=False;
  SearchRow:=TPanel.Create(Self); SearchRow.Parent:=FSearchPanel; SearchRow.Align:=alTop; SearchRow.Height:=32; SearchRow.BevelOuter:=bvNone;
  SearchButton('×',28,SearchCloseClick);
  FSearch:=TEdit.Create(Self); FSearch.Parent:=SearchRow; FSearch.Align:=alClient; FSearch.TextHint:='Найти… Enter / Shift+Enter'; FSearch.OnKeyDown:=SearchKey;
  NavigationRow:=TPanel.Create(Self); NavigationRow.Parent:=FSearchPanel; NavigationRow.Align:=alTop;
  NavigationRow.Top:=32; NavigationRow.Height:=32; NavigationRow.BevelOuter:=bvNone;
  for I:=0 to 2 do
  begin
    Button:=TReaderPaletteButton.Create(Self); Button.Parent:=NavigationRow; Button.Align:=alLeft; Button.Left:=MaxInt;
    case I of
      0: begin Button.Caption:='Предыдущий результат'; Button.Width:=172; Button.OnClick:=SearchPreviousClick; end;
      1: begin Button.Caption:='Следующий результат'; Button.Width:=162; Button.OnClick:=SearchNextClick; end;
      2: begin Button.Caption:='Найти все…'; Button.Width:=110; Button.OnClick:=SearchResultsClick; end;
    end;
    Button.TabStop:=False;
  end;
  OptionsRow:=TPanel.Create(Self); OptionsRow.Parent:=FSearchPanel; OptionsRow.Align:=alClient; OptionsRow.BevelOuter:=bvNone;
  FSearchCase:=SearchCheck('Регистр',78); FSearchWord:=SearchCheck('Слово целиком',118);
  FSearchAll:=SearchCheck('Подсветить все',122);
  Button:=TReaderPaletteButton.Create(Self); Button.Parent:=OptionsRow; Button.Align:=alLeft; Button.Left:=MaxInt;
  Button.Width:=64; Button.Caption:='Цвет…'; Button.OnClick:=SearchColorClick;
  FSurface:=TReaderSurface.Create(Self); FSurface.Parent:=Self; FSurface.Align:=alClient; FSurface.FReader:=Self;
  FSurface.DoubleBuffered:=True; FSurface.TabStop:=True;
  FRasterPanBar:=TScrollBar.Create(Self); FRasterPanBar.Name:='ReaderRasterVerticalScroll';
  FRasterPanBar.Parent:=Self; FRasterPanBar.Align:=alRight; FRasterPanBar.Kind:=sbVertical;
  FRasterPanBar.Width:=GetSystemMetrics(SM_CXVSCROLL); FRasterPanBar.Visible:=False; FRasterPanBar.TabStop:=False;
  FRasterPanBar.Hint:='Прокрутить увеличенную страницу'; FRasterPanBar.ShowHint:=True;
  FRasterPanBar.OnScroll:=RasterPanScroll;
  FRasterHorizontalPanBar:=TScrollBar.Create(Self);
  FRasterHorizontalPanBar.Name:='ReaderRasterHorizontalScroll';
  FRasterHorizontalPanBar.Kind:=sbHorizontal; FRasterHorizontalPanBar.Height:=GetSystemMetrics(SM_CYHSCROLL);
  FRasterHorizontalPanBar.Visible:=False; FRasterHorizontalPanBar.TabStop:=False;
  FRasterHorizontalPanBar.Parent:=Self; FRasterHorizontalPanBar.Top:=0; FRasterHorizontalPanBar.Align:=alBottom;
  FRasterHorizontalPanBar.Hint:='Прокрутить страницу влево или вправо'; FRasterHorizontalPanBar.ShowHint:=True;
  FRasterHorizontalPanBar.OnScroll:=RasterPanScroll;
  FPDFSelectionAnchor:=-1; FPDFSelectionEnd:=-1; FTextSelectionStart:=-1; FTextSelectionEnd:=-1; FInspectionHold:=True; FSelectionEnabled:=True;
  FCopyMenu:=TPopupMenu.Create(Self); FCopyMenu.Name:='ReaderSelectionMenu'; FCopyMenu.OnPopup:=CopyMenuPopup;
  FAnnotationMenu:=TPopupMenu.Create(Self); FAnnotationMenu.Name:='ReaderAnnotationMenu'; FAnnotationClick:=-1;
  FPictureClick:=-1; FSurface.ShowHint:=True;
  FCopyItem:=TMenuItem.Create(FCopyMenu); FCopyItem.Caption:='Копировать выделенный текст';
  FCopyItem.OnClick:=CopyTextClick; FCopyItem.ShortCut:=ShortCut(Ord('C'),[ssCtrl]);
  FCopyMenu.Items.Add(FCopyItem);
  FCopyPageItem:=TMenuItem.Create(FCopyMenu); FCopyPageItem.Caption:='Копировать текст страницы';
  FCopyPageItem.OnClick:=CopyPageClick; FCopyMenu.Items.Add(FCopyPageItem);
  FCopyAllItem:=TMenuItem.Create(FCopyMenu); FCopyAllItem.Caption:='Копировать весь текст книги';
  FCopyAllItem.ShortCut:=ShortCut(Ord('C'),[ssCtrl,ssShift]); FCopyAllItem.OnClick:=CopyAllClick; FCopyMenu.Items.Add(FCopyAllItem);
  FCopyViewItem:=TMenuItem.Create(FCopyMenu); FCopyViewItem.Caption:='Текст страницы…';
  FCopyViewItem.OnClick:=CopyViewClick; FCopyViewItem.Visible:=False; FCopyMenu.Items.Add(FCopyViewItem); FSurface.PopupMenu:=FCopyMenu;
  MenuItem:=TMenuItem.Create(FCopyMenu); MenuItem.Caption:='-'; FCopyMenu.Items.Add(MenuItem);
  FDictionaryItem:=TMenuItem.Create(Self); FDictionaryItem.Name:='ReaderDictionaryLookup';
  FDictionaryItem.Caption:='Найти в словаре'; FDictionaryItem.OnClick:=DictionaryLookupClick;
  FCopyMenu.Items.Add(FDictionaryItem);
  FWebLookupItem:=TMenuItem.Create(Self); FWebLookupItem.Name:='ReaderWebLookup';
  FWebLookupItem.Caption:='Поиск в интернете'; FCopyMenu.Items.Add(FWebLookupItem);
  FGoogleItem:=TMenuItem.Create(Self); FGoogleItem.Name:='ReaderGoogleLookup';
  FGoogleItem.Caption:='Google'; FGoogleItem.Tag:=Ord(rltGoogle); FGoogleItem.OnClick:=WebLookupClick;
  FWebLookupItem.Add(FGoogleItem);
  FYandexItem:=TMenuItem.Create(Self); FYandexItem.Name:='ReaderYandexLookup';
  FYandexItem.Caption:='Яндекс'; FYandexItem.Tag:=Ord(rltYandex); FYandexItem.OnClick:=WebLookupClick;
  FWebLookupItem.Add(FYandexItem);
  MenuItem:=TMenuItem.Create(Self); MenuItem.Name:='ReaderDictionarySettings';
  MenuItem.Caption:='Выбрать словарь (GoldenDict)…'; MenuItem.OnClick:=ConfigureDictionaryClick;
  FCopyMenu.Items.Add(MenuItem);
  MenuItem:=TMenuItem.Create(FCopyMenu); MenuItem.Caption:='-'; FCopyMenu.Items.Add(MenuItem);
  MenuItem:=TMenuItem.Create(FCopyMenu); MenuItem.Caption:='Добавить заметку…';
  MenuItem.OnClick:=NotesClick; FCopyMenu.Items.Add(MenuItem);
  FCopyDeleteNoteItem:=TMenuItem.Create(FCopyMenu);
  FCopyDeleteNoteItem.Name:='ReaderDeleteAnnotation';
  FCopyDeleteNoteItem.Visible:=False; FCopyMenu.Items.Add(FCopyDeleteNoteItem);
  FSurface.OnContextPopup:=SurfaceContextPopup;
  FEncodingMenu:=AddTextEncodingMenu(FCopyMenu.Items);
  FNavigationKeysItem:=TMenuItem.Create(FCopyMenu);
  FNavigationKeysItem.Name:='ReaderNavigationKeysContext';
  FNavigationKeysItem.Caption:='Клавиши чтения…';
  FNavigationKeysItem.OnClick:=ConfigureNavigationKeys;
  FCopyMenu.Items.Add(FNavigationKeysItem);
  FShowInterfaceItem:=TMenuItem.Create(FCopyMenu);
  FShowInterfaceItem.Name:='ReaderRestoreInterfaceMenu';
  FShowInterfaceItem.Caption:='Показать интерфейс'; FShowInterfaceItem.OnClick:=InterfaceClick;
  FShowInterfaceItem.Visible:=False; FCopyMenu.Items.Insert(0,FShowInterfaceItem);
  FOriginalRasterItem:=TMenuItem.Create(FCopyMenu);
  FOriginalRasterItem.Name:='ReaderOriginalRasterScale';
  FOriginalRasterItem.Caption:='Исходный масштаб изображения (100%)';
  FOriginalRasterItem.OnClick:=OriginalRasterClick; FOriginalRasterItem.Visible:=False;
  FCopyMenu.Items.Insert(1,FOriginalRasterItem);
  FFullScreenItem:=TMenuItem.Create(FCopyMenu);
  FFullScreenItem.Name:='ReaderFullScreenMenu';
  FFullScreenItem.OnClick:=FullScreenClick;
  FCopyMenu.Items.Insert(2,FFullScreenItem);
  // Start with page keys ready; the contents selector keeps its own keys after a click.
  ActiveControl:=FSurface;
  // This hidden formatting buffer must survive showing, scaling and restyling
  // the reader form: recreating a VCL child would discard its OLE pictures.
  FFormattingHost:=TForm.CreateNew(Self); FFormattingHost.Scaled:=False;
  FFormattingHost.Name:='ReaderFormattingHost'; FFormattingHost.StyleElements:=[];
  FRichEdit:=CreateFormattingBuffer;
  FOleCallback:=AttachReaderPictures(FRichEdit);
  FPageSelection:=TReaderPageSelection.Create(Self,FFormattingHost);
  FBookSkin:=TReaderBookSkin.Create;
  FSelectionTint:=TBitmap.Create; FSelectionTint.PixelFormat:=pf32bit; FSelectionTint.SetSize(1,1);
  FResizeTimer:=TTimer.Create(Self); FResizeTimer.Enabled:=False; FResizeTimer.Interval:=140; FResizeTimer.OnTimer:=ResizePage;
  FScrollTimer:=TTimer.Create(Self); FScrollTimer.Enabled:=False;
  FScrollTimer.Interval:=15; FScrollTimer.OnTimer:=ScrollFrame;
  FEdgeTimer:=TTimer.Create(Self); FEdgeTimer.Enabled:=False;
  FEdgeTimer.Interval:=45; FEdgeTimer.OnTimer:=RevealScreenEdges;
  FPageTimer:=TTimer.Create(Self); FPageTimer.Enabled:=False; FPageTimer.Interval:=30; FPageTimer.OnTimer:=PageLoaded;
  FUnreadablePages:=TDictionary<Integer,Byte>.Create;
  FSearchTimer:=TTimer.Create(Self); FSearchTimer.Enabled:=False; FSearchTimer.Interval:=1; FSearchTimer.OnTimer:=SearchTick;
  FSeekTimer:=TTimer.Create(Self); FSeekTimer.Enabled:=False; FSeekTimer.Interval:=90; FSeekTimer.OnTimer:=SeekTick;
  FPaginationTimer:=TTimer.Create(Self); FPaginationTimer.Enabled:=False; FPaginationTimer.Interval:=35; FPaginationTimer.OnTimer:=PaginationTick;
  FBookmarks:=TPopupMenu.Create(Self);
  FMissingFonts:=TStringList.Create;
  FFontOffer:=TPanel.Create(Self); FFontOffer.Name:='ReaderLanguageFonts'; FFontOffer.Parent:=Self; FFontOffer.Align:=alTop;
  FFontOffer.Caption:='';
  FFontOffer.Height:=68; FFontOffer.BevelOuter:=bvNone; FFontOffer.Visible:=False;
  FFontOfferText:=TLabel.Create(Self); FFontOfferText.Parent:=FFontOffer;
  FFontOfferText.Align:=alClient; FFontOfferText.WordWrap:=True; FFontOfferText.Layout:=tlCenter;
  FFontOfferText.Margins.SetBounds(12,4,12,4); FFontOfferText.AlignWithMargins:=True;
  FFontDownload:=TReaderPaletteButton.Create(Self); FFontDownload.Parent:=FFontOffer; FFontDownload.Align:=alRight;
  FFontDownload.Width:=100; FFontDownload.Caption:='Скачать'; FFontDownload.OnClick:=DownloadFontsClick;
  var LaterFont:=TReaderPaletteButton.Create(Self); LaterFont.Parent:=FFontOffer; LaterFont.Align:=alRight;
  LaterFont.Width:=80; LaterFont.Caption:='Позже'; LaterFont.OnClick:=DismissFontsClick;
  FInterfaceReturn:=TReaderPaletteButton.Create(Self); FInterfaceReturn.Parent:=Self;
  FInterfaceReturn.Name:='ReaderShowInterface'; FInterfaceReturn.Align:=alTop;
  FInterfaceReturn.Height:=20; FInterfaceReturn.Caption:='Показать интерфейс';
  FInterfaceReturn.Font.Size:=8; FInterfaceReturn.TabStop:=False;
  FInterfaceReturn.Visible:=False; FInterfaceReturn.OnClick:=InterfaceClick;
  FInterfaceReturn.Hint:='Вернуть меню и панели читалки'; FInterfaceReturn.ShowHint:=True;
  OnKeyDown:=KeyReader; OnShortCut:=PictureShortcut; OnResize:=ScheduleResize; OnClose:=CloseReader;
  FButtons.OnResize:=ArrangeToolbar; ArrangeToolbar(nil);
  RefreshWindowTheme;
end;

procedure TfrmBuiltinReader.MakeButton(const Caption: string; Action: TNotifyEvent; Width: Integer);
var Button: TButton;
begin
  Button:=TReaderPaletteButton.Create(Self); Button.Parent:=FButtons;
  Button.Tag:=Width; FToolbarItems.Add(Button); TReaderPaletteButton(Button).Toolbar:=True;
  Button.Width:=Width; Button.Caption:=Caption; Button.OnClick:=Action;
  Button.TabStop:=False;
  if Caption='‹' then begin Button.Name:='ReaderPrevious'; Button.Hint:='Предыдущая страница (←)'; TReaderPaletteButton(Button).Icon:=rciPrevious; end;
  if Caption='›' then begin Button.Name:='ReaderNext'; Button.Hint:='Следующая страница (→)'; TReaderPaletteButton(Button).Icon:=rciNext; end;
  if Caption='−' then begin Button.Name:='ReaderSmaller'; Button.Hint:='Уменьшить текст / масштаб'; TReaderPaletteButton(Button).Icon:=rciSmaller; end;
  if Caption='+' then begin Button.Name:='ReaderLarger'; Button.Hint:='Увеличить текст / масштаб'; TReaderPaletteButton(Button).Icon:=rciLarger; end;
  if Caption='Поиск' then begin Button.Name:='ReaderSearch'; TReaderPaletteButton(Button).Icon:=rciSearch; end;
  if Caption='Вид' then begin Button.Name:='ReaderAppearance'; Button.Hint:='Шрифт, страницы и оформление книги'; end;
  if Caption='Ночь' then begin Button.Hint:='Ночной фон текста / инверсия страниц PDF'; Button.ShowHint:=True; end;
  if Caption='✎' then begin TReaderPaletteButton(Button).Icon:=rciNote; Button.Name:='ReaderAddNote'; Button.Hint:='Добавить заметку с выделенной цитатой (Ctrl+M)'; Button.ShowHint:=True; end;
  if Caption='🔖︎' then
  begin TReaderPaletteButton(Button).Icon:=rciBookmark; Button.Name:='ReaderAddBookmark'; Button.Font.Name:='Segoe UI Symbol'; Button.Font.Size:=13;
    Button.Hint:='Добавить закладку (Ctrl+B)'; Button.ShowHint:=True; end;
  if Caption='Закладки и заметки' then Button.Name:='ReaderSavedItems';
  TReaderPaletteButton(Button).IconOnly:=(Caption<>'Поиск') and (TReaderPaletteButton(Button).Icon<>rciNone);
  Button.ShowHint:=True; if Button.Hint='' then Button.Hint:=Caption;
end;

procedure TfrmBuiltinReader.ArrangeToolbar(Sender: TObject);
var X,Y,W,H,Gap,Padding,RowHeight,Extra,PreviousHeight,DPI,ContentsHeight,PathHeight,
  NavigationWidth,ContentsWidth,HideWidth,ScreenWidth,ContentsY,ContentsRight,RequiredWidth: Integer;
begin
  if FArrangingToolbar or not Assigned(FPageIndicator) or not Assigned(FToolbarItems) then Exit;
  FArrangingToolbar:=True; PreviousHeight:=FTop.Height;
  // CurrentPPI reports the physical monitor even during explicit VCL scaling.
  // Match the controls/font scale, as the note editor does for its layout.
  DPI:=Font.PixelsPerInch;
  try
    Gap:=Max(1,MulDiv(4,DPI,96)); Padding:=MulDiv(8,DPI,96);
    RowHeight:=MulDiv(34,DPI,96); X:=Padding; Y:=Gap;
    FButtons.DisableAlign;
    try
      for var Item in FToolbarItems do
      begin
        if not Item.Visible then Continue;
        W:=MulDiv(Integer(Item.Tag),DPI,96); Extra:=0;
        if (Item.Name='ReaderSmaller') or (Item=FThemes) or (Item.Name='ReaderAddBookmark') or
          (Item.Name='ReaderAppearance') then Extra:=Padding;
        if (X>Padding) and (X+Extra+W>ClientWidth-Padding) then
        begin X:=Padding; Inc(Y,RowHeight+Gap); Extra:=0; end;
        Inc(X,Extra); H:=RowHeight;
        if Item=FThemes then H:=FThemes.Height;
        Item.SetBounds(X,Y+(RowHeight-H) div 2,W,H); Inc(X,W+Gap);
      end;
      FButtons.Height:=Y+RowHeight+Gap;
      // Give navigation its own bounds. When the chapter label appears, VCL
      // can place the client-aligned row inside the old (shorter) toolbar.
      NavigationWidth:=FTop.ClientWidth;
      HideWidth:=MulDiv(132,DPI,96);
      ScreenWidth:=MulDiv(36,DPI,96);
      ContentsWidth:=MulDiv(36,DPI,96);
      ContentsRight:=Max(0,NavigationWidth-HideWidth-ScreenWidth);
      ContentsY:=0;
      ContentsHeight:=Max(RowHeight,FChapters.Height);
      RequiredWidth:=ContentsWidth+MulDiv(84,DPI,96)*Ord(FChapters.Visible);
      if FContentsButton.Visible and (ContentsRight<RequiredWidth) then
      begin
        ContentsY:=RowHeight;
        ContentsRight:=NavigationWidth;
      end;
      FHideInterface.SetBounds(Max(0,NavigationWidth-HideWidth),0,HideWidth,RowHeight);
      FFullScreenButton.SetBounds(Max(0,NavigationWidth-HideWidth-ScreenWidth),0,ScreenWidth,RowHeight);
      FContentsButton.SetBounds(0,ContentsY,ContentsWidth,RowHeight);
      FChapters.SetBounds(ContentsWidth,ContentsY+(ContentsHeight-FChapters.Height) div 2,
        Max(0,ContentsRight-ContentsWidth),FChapters.Height);
      Inc(ContentsHeight,ContentsY);
      PathHeight:=MulDiv(22,DPI,96)*Ord(FChapterPath.Visible);
      FTop.Height:=FButtons.Height+ContentsHeight+PathHeight;
      FContentsRow.SetBounds(0,FButtons.Height,NavigationWidth,ContentsHeight);
      FChapterPath.SetBounds(Padding,FContentsRow.Top+ContentsHeight,
        Max(0,NavigationWidth-2*Padding),PathHeight);
    finally FButtons.EnableAlign; end;
  finally FArrangingToolbar:=False; end;
  if (FTop.Height<>PreviousHeight) and Assigned(FResizeTimer) and FReady then
    FResizeTimer.Enabled:=True;
end;

procedure TfrmBuiltinReader.MissingReaderFont(const Family: string);
begin
  if FMissingFonts.IndexOf(Family)>=0 then Exit;
  FMissingFonts.Add(Family);
  if not FFontOfferDeclined then PostMessage(Handle,WM_APP+$0542,FFontWindowCookie,0);
end;

procedure TfrmBuiltinReader.WMReaderFontOffer(var Message: TMessage);
var Languages, Prefixes: TStringList; Bytes, FamilyBytes: Int64; Size, Prefix: string; Known: Boolean;
begin
  Message.Result:=0;
  if FClosing or FFontOfferDeclined or (Cardinal(Message.WParam)<>FFontWindowCookie) then Exit;
  Languages:=TStringList.Create; Prefixes:=TStringList.Create; Bytes:=0; Known:=True;
  try
    for var Family in FMissingFonts do
    begin
      var Name:=ReaderFontLanguage(Family); if Languages.IndexOf(Name)<0 then Languages.Add(Name);
      // Chinese, Japanese and Korean families share the same CJK collection.
      Prefix:=ReaderFontPrefix(Family); if Prefixes.IndexOf(Prefix)>=0 then Continue;
      Prefixes.Add(Prefix); FamilyBytes:=ReaderFontDownloadBytes(Family);
      if FamilyBytes<=0 then Known:=False else Inc(Bytes,FamilyBytes);
    end;
    FFontDownload.Enabled:=Known and (Bytes>0);
    if FFontDownload.Enabled then
    begin
      if Bytes>=1048576 then Size:=Format('%.1f МБ',[Bytes/1048576]) else Size:=Format('%d КБ',[(Bytes+1023) div 1024]);
      FFontOfferText.Caption:='Скачать шрифты для '+Languages.CommaText+' текста (до '+Size+')? '+
        'Они сохранятся для следующих книг. Сейчас используется доступный шрифт Windows.';
    end
    else FFontOfferText.Caption:='Не удалось получить сведения о дополнительных шрифтах. '+
      'Можно продолжать читать с доступным шрифтом Windows.';
  finally Prefixes.Free; Languages.Free; end;
  FFontOffer.Color:=ThemeBackground; FFontOfferText.Font.Color:=ThemeText;
  FFontOffer.Visible:=(FMissingFonts.Count>0) and not FInterfaceHidden;
end;

procedure TfrmBuiltinReader.DownloadFontsClick(Sender: TObject);
begin
  if not FFontDownload.Enabled then Exit;
  FFontsDownloading:=True;
  for var Family in FMissingFonts do RequestReaderFont(Family);
  FFontOfferText.Caption:='Шрифты загружаются. Можно продолжать читать.';
end;

procedure TfrmBuiltinReader.DismissFontsClick(Sender: TObject);
begin FFontOfferDeclined:=True; FFontOffer.Visible:=False; end;

procedure TfrmBuiltinReader.AlignControls(AControl: TControl; var Rect: TRect);
begin
  // Reserve wrapped rows before the form positions the reading surface.
  // Resizing a child bar after that alignment leaves the old surface top.
  ArrangeToolbar(nil); inherited;
end;

procedure TfrmBuiltinReader.ScaleForPPI(NewPPI: Integer);
var WasArranging: Boolean;
begin
  WasArranging:=FArrangingToolbar; FArrangingToolbar:=True;
  try inherited ScaleForPPI(NewPPI); finally FArrangingToolbar:=WasArranging; end;
  if not WasArranging then begin ArrangeToolbar(nil); Realign; end;
end;

procedure TfrmBuiltinReader.DoAfterMonitorDpiChanged(OldDPI, NewDPI: Integer);
begin
  ArrangeToolbar(nil); Realign; inherited;
end;

procedure TfrmBuiltinReader.CreateWnd;
begin
  inherited; FFontWindowCookie:=RegisterReaderFontWindow(Handle);
  if Assigned(FSurface) then RefreshWindowTheme;
end;

procedure TfrmBuiltinReader.DestroyWnd;
begin UnregisterReaderFontWindow(Handle); FFontWindowCookie:=0; inherited; end;

procedure TfrmBuiltinReader.WMReaderFontsReady(var Message: TMessage);
begin
  Message.Result:=0;
  if FClosing or not FReady or Assigned(FPDF) or (Cardinal(Message.WParam)<>FFontWindowCookie) or
    (FMissingFonts.Count=0) then Exit;
  // InvalidateLayout retains the exact text position; no book reload or history write.
  if Message.LParam=0 then
  begin
    if not FFontsDownloading then Exit;
    FFontOfferText.Caption:='Не удалось скачать шрифты. Проверьте соединение и нажмите «Скачать» ещё раз.'; Exit; end;
  FStyledIntervals.Clear; InvalidateLayout;
  for var I:=FMissingFonts.Count-1 downto 0 do
    if EnsureReaderFont(FMissingFonts[I]) then FMissingFonts.Delete(I);
  if FMissingFonts.Count=0 then begin FFontsDownloading:=False; FFontOffer.Visible:=False; end;
end;

destructor TfrmBuiltinReader.Destroy;
begin
  FClosing:=True; FEdgeTimer.Enabled:=False; FScrollTimer.Enabled:=False; FSeekTimer.Enabled:=False; FPaginationTimer.Enabled:=False; FreeAndNil(FLoadStatus);
  FPictureOverlay.Free;
  FPageTimer.Enabled:=False;
  if Assigned(FPageWorker) then begin FPageWorker.Terminate; FPageWorker.WaitFor; FreeAndNil(FPageWorker); end;
  FreeAndNil(FUnreadablePages);
  FreeAndNil(FPageStatus);
  FSearchTimer.Enabled:=False;
  if Assigned(FLoader) then begin FLoader.OnTerminate:=nil; FLoader.Terminate; FLoader.WaitFor; FreeAndNil(FLoader); end;
  FreeAndNil(FMissingFonts);
  FOpeningCoverImage.Free;
  FSurface.FReader:=nil; FreeAndNil(FAnnotationIndex); FreeAndNil(FPageSelection); FreeAndNil(FSecondPageSelection); FreeAndNil(FSelectionTint); FreeAndNil(FBookSkin); FreeAndNil(FToolbarItems);
  FPDF.Free; FDocument.Free; FBitmap.Free; FPages.Free; FHighlighted.Free; FStyledIntervals.Free; FChapterOutline.Free; FChapterSourceTitles.Free; FChapterDepths.Free; FGlobalPages.Free; FMeasureBitmap.Free; inherited;
end;

procedure TfrmBuiltinReader.OpenBook(const FileName, BookTitle, Identity, SettingsFile, PDFLibrary: string;
  const OnProgress: TProc<Integer>; StartPosition: Integer; const InitialSearch: string);
var Chapter: TPDFChapter;
begin
  ClosePicture(nil);
  EndPageJump(nil);
  FPageJumpPanel.Visible:=False;
  FRequiredComponent := '';
  FRecoverRtf:=False;
  FreeAndNil(FOpeningCoverImage); FOpeningCoverImageLoaded:=False;
  FPastEndNotified:=False;
  FUnreadablePages.Clear; FLastReadableRasterPage:=-1;
  FRasterNavigationDirection:=1;
  FMissingFonts.Clear; FFontOfferDeclined:=False; FFontsDownloading:=False; FFontOffer.Visible:=False;
  FSourceWarning:=PreparedDOCWarning(FileName);
  if CanonicalBookCacheName(ExtractFileName(FileName)).StartsWith(BOOK_CACHE_FILE_PREFIX+'epub-recovered-',True) then
    FSourceWarning:='EPUB повреждён. Показана доступная часть книги';
  FFileName:=FileName; FIdentity:=Copy(THashSHA2.GetHashString(Identity),1,40);
  FSettingsFile:=SettingsFile; FOnProgress:=OnProgress; FBookTitle:=BookTitle;
  FStartPosition:=StartPosition;
  FInitialSearch:=InitialSearch;
  FTextEncoding:=rteAutomatic;
  FEncodingMenu.Visible:=not DirectoryExists(FFileName) and ReaderSupportsTextEncoding(FFileName);
  Caption:='HomeLibre — '+BookTitle+' — Читалка';
  RestoreSettings;
  RefreshWindowTheme;
  ReloadAnnotations;
  if SameText(ExtractFileExt(FileName),'.pdf') and not DirectoryExists(FileName) then
  begin
    FPDF:=TReaderPDFAsync.Create(PDFLibrary,FileName); FLength:=FPDF.PageCount;
    for Chapter in FPDF.Chapters do
      AddChapter(Chapter.Title,Chapter.Page,Chapter.Depth);
    RebuildChapterTitles; FReady:=True; RestoreSettings; FRequestedPage:=FPage; RenderPage;
  end
  else
  begin
    FStatus.Caption:='Открытие книги…';
    FLoadStatus:=TMHLOperationStatus.Create('Подготовка текста и изображений книги…',False,Self);
    StartTextLoad(FTextEncoding);
  end;
end;

procedure TfrmBuiltinReader.StartTextLoad(TextEncoding: TReaderTextEncoding);
begin
  FreeAndNil(FLoader);
  FLoader:=TReaderLoadThread.Create(FFileName,DesiredRasterEdge,TextEncoding,FRecoverRtf);
  FLoadFinished:=False;
  FLoader.OnTerminate:=LoaderFinished;
  FLoader.Start;
end;

procedure TfrmBuiltinReader.WMRetryRtf(var Message: TMessage);
begin
  if FClosing or not FRecoverRtf then Exit;
  FLoadStatus:=TMHLOperationStatus.Create('Подготовка текста и изображений книги…',False,Self);
  StartTextLoad(FTextEncoding);
end;

procedure TfrmBuiltinReader.LoaderFinished(Sender: TObject);
var C: TReaderChapter; Chapter: TPDFChapter; SavedPage, PreviousPosition, PreviousLength: Integer;
  ChangingEncoding: Boolean;
  RequestedSearch, Words: string;
  MatchExpression: TRegEx;
  SearchHit: TMatch;
begin
  if FClosing then Exit;
  ChangingEncoding:=FChangingEncoding; FChangingEncoding:=False;
  FLoadFinished:=True; FreeAndNil(FLoadStatus);
  if ChangingEncoding and (FLoader.Error<>'') then
  begin
    LogDiagnosticMessage('reader-text-encoding',FLoader.Error);
    FStatus.Caption:='Не удалось применить кодировку. '+FLoader.Error;
    Exit;
  end;
  if FLoader.RequiredComponent<>'' then
  begin
    FRequiredComponent:=FLoader.RequiredComponent; FStatus.Caption:=FLoader.Error;
    ModalResult:=mrCancel; Close; Exit;
  end;
  if FLoader.Error<>'' then
  begin
    LogDiagnosticMessage('reader-open',FLoader.Error);
    if MatchText(ExtractFileExt(FFileName),['.jpg','.jpeg','.png','.gif','.bmp','.webp']) then
      FStatus.Caption:='Изображение не читается.'
    else FStatus.Caption:=FLoader.Error;
    FSurface.Invalidate; Exit;
  end;
  try
  if Assigned(FLoader.Pages) then
  begin
    FPDF:=FLoader.Pages; FLoader.Pages:=nil; FLength:=FPDF.PageCount;
    var FirstPageError:=TReaderRaster(FPDF).FirstPageError;
    if FirstPageError<>'' then
    begin
      FUnreadablePages.Add(0,0);
      LogDiagnosticMessage('reader-page',Format('Страница 1 из %d. %s',[FLength,FirstPageError]));
    end;
    ApplyInitialRasterScale;
    for Chapter in FPDF.Chapters do AddChapter(Chapter.Title,Chapter.Page,Chapter.Depth);
    RebuildChapterTitles;
    FReady:=True; RestoreSettings; SavedPage:=FPage; FPage:=0; FRequestedPage:=0;
    RenderPage;
    if SavedPage<>0 then RequestPage(SavedPage,False);
    Exit;
  end;
  PreviousPosition:=VisibleReadingPosition; PreviousLength:=FLength;
  RequestedSearch:=FInitialSearch;
  FInitialSearch:='';
  // RichEdit builds its own text buffer. Release the parsing copy first.
  FLoader.Document.ReleasePlainText;
  LoadPresentation(FLoader.Document);
  FDocument.Free; FDocument:=FLoader.Document; FLoader.Document:=nil;
  if FLoader.RecoveredEpub then FSourceWarning:='Исправлена разметка EPUB. Показано доступное содержимое.';
  if FRecoverRtf then FSourceWarning:='Для чтения подготовлена совместимая копия RTF.';
  var IsEpub:=SameText(ExtractFileExt(FFileName),'.epub');
  for var Warning in FDocument.Warnings do
    if Warning.StartsWith(ReaderWordPageOverlayWarning) or
      (IsEpub and (Warning.StartsWith(ReaderEpubTruncatedChapterWarning) or
        Warning.StartsWith(ReaderEpubDanglingTagWarning) or Warning.StartsWith(ReaderEpubMissingBodyWarning) or
        Warning.StartsWith(ReaderEpubUnreadableStyleWarning))) then
    begin FSourceWarning:=Warning; Break; end;
  UpdateFootnotesPanel;
  FLength:=ReaderTextLength(FRichEdit);
  if ChangingEncoding then
  begin
    StopSearch; FSearchStatus:=''; FSearchQuery:=''; FTextMatch:=-1; FTextMatchLength:=0;
    FSeekTimer.Enabled:=False;
    FChapters.Items.Clear; FChapterSourceTitles.Clear; FChapterDepths.Clear;
    if PreviousLength>0 then
    begin
      SavedPage:=EnsureRange(Round(PreviousPosition/PreviousLength*FLength),0,Max(0,FLength-1));
      FPages.Clear; FPages.Add(ReaderCharacterStart(FRichEdit,SavedPage)); FPage:=0;
    end;
  end;
  for C in FDocument.Chapters do AddChapter(C.Title,C.Position,C.Depth);
  RebuildChapterTitles;
  RebuildChapterPageBreaks;
  FStyleRanges:=FDocument.Styles; FDocument.ReleaseUnusedBuffers;
  FReady:=True; ReloadAnnotations;
  if ChangingEncoding then
  begin
    if PreviousLength=0 then RestoreSettings;
    InvalidateLayout;
    FTextEncoding:=FLoader.FTextEncoding;
    try SaveTextEncoding;
    except
      on E: Exception do
      begin
        LogDiagnosticError('reader-text-encoding-settings',E);
        FStatus.Caption:='Кодировка применена. Не удалось сохранить настройку.';
      end;
    end;
  end
  else
  begin
    InvalidateLayout;
    RestoreSettings;
    RenderPage;
    if RequestedSearch<>'' then
    begin
      if BuildReaderTextPhrase(RequestedSearch,Words,MatchExpression) then
        SearchHit:=MatchExpression.Match(BookText);
      if SearchHit.Success then
      begin
        FSearchQuery:=Copy(RequestedSearch,1,1024);
        FSearch.Text:=FSearchQuery;
        // The regular expression uses one-based indexes. Pagination and
        // highlighting both use zero-based offsets in the RichEdit buffer.
        ShowTextMatch(SearchHit.Index-1,SearchHit.Length);
      end
      else FindText(RequestedSearch);
    end;
  end;
  except
    on E: Exception do
    begin
      LogDiagnosticError('reader-presentation',E,LowerCase(ExtractFileExt(FFileName)));
      if (E is EStreamError) and not ChangingEncoding and not FRecoverRtf and
        SameText(ExtractFileExt(FFileName),'.rtf') and PostMessage(Handle,WM_READER_RETRY_RTF,0,0) then
      begin
        // Retry after this thread's termination handler has returned.
        FRecoverRtf:=True; FLoadFinished:=False; FInitialSearch:=RequestedSearch;
        FStatus.Caption:='Подготовка совместимой копии RTF…';
        Exit;
      end;
      if ChangingEncoding and Assigned(FLoader.Document) then
        FStatus.Caption:='Не удалось применить кодировку. '+E.Message
      else
      begin
        FReady:=False; FStatus.Caption:='Не удалось открыть книгу: '+E.Message; FSurface.Invalidate;
      end;
    end;
  end;
end;

function TfrmBuiltinReader.PageLoading: Boolean;
begin
  Result:=FSpreadLoading or (Assigned(FPageWorker) and ((not FPageWorker.Prefetch) or (FRequestedPage<>FPage)));
end;

function TfrmBuiltinReader.DesiredRasterEdge: Integer;
var Zoom: Integer;
begin
  Zoom:=FZoom;
  if FInspect then Zoom:=FInspectZoom;
  // Reserve enough detail for click magnification, without decoding a 4000px
  // image for a small reading window. Larger windows/zoom upgrade in background.
  Result:=EnsureRange(Ceil(Max(FSurface.ClientWidth,FSurface.ClientHeight)*
    Max(100,Zoom)/100*Max(100,FInspectionPercent)/100*1.1),1200,4000);
  if TextPageCount=2 then Result:=Min(Result,3200);
end;

function TfrmBuiltinReader.NavigationRasterEdge: Integer;
begin
  Result:=DesiredRasterEdge;
  if (TextPageCount<>1) or ContinuousReading or FInspect or (FZoom>100) then Exit;
  // Show a quick preview while moving through fixed pages, then refine the visible page.
  if (FPDF is TReaderRaster) and (TReaderRaster(FPDF).NativeDjvu or (FPDF.PageCount>1)) then
    Result:=600
  else if (FPDF is TReaderPDFAsync) and (FPDF.PageCount>1) then
    Result:=850;
end;

function TfrmBuiltinReader.RasterFitsScrollWidth: Boolean;
begin
  Result:=(FPDF is TReaderRaster) and TReaderRaster(FPDF).FitsContinuousWidth;
end;

procedure TfrmBuiltinReader.ApplyInitialRasterScale;
var Ini: TMemIniFile;
begin
  // Detect the decoded document, not a manga title, genre or archive suffix.
  // Existing books retain their own scale, including profiles from older readers.
  if FStoredRasterScale or not RasterFitsScrollWidth then Exit;
  FZoom:=100; FOriginalRasterScale:=FInitialRasterScale=rirOriginal;
  if (FInitialRasterScale<>rirPrevious) or (FSettingsFile='') then Exit;
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    FZoom:=EnsureRange(Ini.ReadInteger('Reader','LastRasterZoom',100),50,300);
    FOriginalRasterScale:=Ini.ReadBool('Reader','LastRasterOriginalScale',False);
  finally Ini.Free; end;
end;

function TfrmBuiltinReader.DesiredRasterWidth: Integer;
begin
  Result:=0;
  if ContinuousReading and RasterFitsScrollWidth then
    if FOriginalRasterScale then Result:=-1
    else Result:=EnsureRange(MulDiv(FSurface.ClientWidth-MulDiv(24,CurrentPPI,96),FZoom,100),1,6000);
end;

procedure TfrmBuiltinReader.PrefetchNextPage;
const
  RasterDetailDelay = 250;
  RasterLookAhead = 4;
var Edge, PreviewEdge, TargetWidth: Integer;
  function PrefetchPreview(Index: Integer): Boolean;
  begin
    Result:=(Index>=0) and (Index<FPDF.PageCount) and
      not FUnreadablePages.ContainsKey(Index) and not FPDF.IsPageCached(Index,PreviewEdge,TargetWidth);
    if not Result then Exit;
    FPageWorker:=TReaderPageThread.Create(FPDF,Index,PreviewEdge,TargetWidth);
    FPageWorker.Prefetch:=True; FPageTimer.Enabled:=True; FPageWorker.Start;
  end;
begin
  if FClosing or not FReady or (not Assigned(FPDF) or not FPDF.AsyncPages) or Assigned(FPageWorker) or
    (FRequestedPage<>FPage) then Exit;
  Edge:=DesiredRasterEdge; TargetWidth:=DesiredRasterWidth;
  if TextPageCount=2 then
  begin
    for var I:=FPage to Min(FPDF.PageCount-1,FPage+1) do
      if not FUnreadablePages.ContainsKey(I) and not FPDF.IsPageCached(I,Edge) and
        ((FQualityAttemptPage<>I) or (FQualityAttemptEdge<>Edge)) then
      begin
        FQualityAttemptPage:=I; FQualityAttemptEdge:=Edge; FQualityAttemptWidth:=0;
        FPageWorker:=TReaderPageThread.Create(FPDF,I,Edge);
        FPageWorker.Prefetch:=True; FPageTimer.Enabled:=True; FPageWorker.Start; Exit;
      end;
    Exit;
  end;
  PreviewEdge:=NavigationRasterEdge;
  if PreviewEdge<Edge then
  begin
    // Keep the nearest pages ready before sharpening the current one.
    for var Step:=1 to 2 do
      if PrefetchPreview(FPage+Step*FRasterNavigationDirection) then Exit;
  end;
  if not FUnreadablePages.ContainsKey(FPage) and not FPDF.IsPageCached(FPage,Edge,TargetWidth) and
    ((FQualityAttemptPage<>FPage) or (FQualityAttemptEdge<>Edge) or (FQualityAttemptWidth<>TargetWidth)) then
  begin
    if (PreviewEdge<Edge) and (GetTickCount64-FLastPageInteraction<RasterDetailDelay) then
    begin
      FPageTimer.Enabled:=True;
      Exit;
    end;
    FQualityAttemptPage:=FPage; FQualityAttemptEdge:=Edge; FQualityAttemptWidth:=TargetWidth;
    FPageWorker:=TReaderPageThread.Create(FPDF,FPage,Edge,TargetWidth);
    FPageWorker.Prefetch:=True; FPageTimer.Enabled:=True; FPageWorker.Start; Exit;
  end;
  if PreviewEdge<Edge then
  begin
    // Retain a quick way back before filling the rest of the reading direction.
    if PrefetchPreview(FPage-FRasterNavigationDirection) then Exit;
    for var Step:=3 to RasterLookAhead do
      if PrefetchPreview(FPage+Step*FRasterNavigationDirection) then Exit;
    Exit;
  end;
  if (FPage+1>=FPDF.PageCount) or (FPrefetchedForPage=FPage) then Exit;
  FPrefetchedForPage:=FPage;
  if FUnreadablePages.ContainsKey(FPage+1) or FPDF.IsPageCached(FPage+1,Edge,TargetWidth) then Exit;
  FPageWorker:=TReaderPageThread.Create(FPDF,FPage+1,Edge,TargetWidth);
  FPageWorker.Prefetch:=True; FPageTimer.Enabled:=True; FPageWorker.Start;
end;

procedure TfrmBuiltinReader.RequestPage(Index: Integer; Moved: Boolean);
begin
  if not FReady or FClosing or (not Assigned(FPDF) or not FPDF.AsyncPages) then Exit;
  Index:=EnsureRange(Index,0,FPDF.PageCount-1);
  if Index<>FRequestedPage then FRasterNavigationDirection:=Sign(Index-FRequestedPage);
  FRequestedPage:=Index; FRequestedMoved:=Moved;
  FPDF.SetVisibleRange(FRequestedPage,Min(RasterPageCount,FPDF.PageCount-FRequestedPage));
  if FRequestedPage=FPage then
  begin
    // Returning to the visible page cancels navigation, although the decoder
    // may still finish its private buffer. Restore the visible page's status.
    FreeAndNil(FPageStatus); RenderPage;
    Exit;
  end;
  ResetInspection; FSearchStatus:=''; FSurface.Invalidate;
  // A foreground decode owns the pending navigation until it completes.
  if Assigned(FPageWorker) and not FPageWorker.Prefetch then Exit;
  if FUnreadablePages.ContainsKey(FRequestedPage) or FPDF.IsPageCached(FRequestedPage) then
  begin
    ResetInspection; FSearchStatus:=''; FPage:=FRequestedPage;
    FReadingMoved:=FReadingMoved or (Moved and not FUnreadablePages.ContainsKey(FPage));
    RenderPage; RestorePendingBackwardScroll; PrefetchNextPage; Exit;
  end;
  FStatus.Caption:=Format('Открытие страницы %d из %d…',[FRequestedPage+1,FPDF.PageCount]);
  if not Assigned(FPageStatus) then FPageStatus:=TMHLOperationStatus.Create('Открытие страницы книги…',False,Self);
  if Assigned(FPageWorker) then Exit;
  ResetInspection; FSearchStatus:='';
  FPageWorker:=TReaderPageThread.Create(FPDF,FRequestedPage,NavigationRasterEdge,DesiredRasterWidth);
  FPageWorker.Navigated:=Moved; FPageTimer.Enabled:=True; FPageWorker.Start;
end;

procedure TfrmBuiltinReader.RestorePendingBackwardScroll;
begin
  if FScrollBackOffset>=0 then Exit;
  FScrollOffset:=Min(FScrollTileHeight,RasterScrollLimit);
  FScrollTarget:=FScrollOffset+FScrollBackOffset;
  FScrollBackOffset:=0;
  FScrollTimer.Enabled:=FScrollTarget<>FScrollOffset;
end;

function TfrmBuiltinReader.UnreadablePageStatus(Index: Integer): string;
begin
  Result:=Format('Страница %d не читается.',[Index+1]);
  if Index+1<FPDF.PageCount then Result:=Result+' Можно перелистнуть дальше.';
end;

procedure TfrmBuiltinReader.PageLoaded(Sender: TObject);
var Index: Integer; Error: string; Moved, Preloaded: Boolean; SavedPan: TPoint;
begin
  if not Assigned(FPageWorker) then
  begin
    FPageTimer.Enabled:=False;
    PrefetchNextPage;
    Exit;
  end;
  if WaitForSingleObject(FPageWorker.Handle,0)<>WAIT_OBJECT_0 then Exit;
  Index:=FPageWorker.Index; Error:=FPageWorker.Error; Moved:=FPageWorker.Navigated;
  Preloaded:=FPageWorker.Prefetch;
  FreeAndNil(FPageWorker); FPageTimer.Enabled:=False; FreeAndNil(FPageStatus);
  if Error<>'' then
  begin
    LogDiagnosticMessage('reader-page',Format('Страница %d из %d. %s',[Index+1,FPDF.PageCount,Error]));
    if not FPDF.IsPageCached(Index) then FUnreadablePages.TryAdd(Index,0);
  end;
  if not Preloaded and (Index=FRequestedPage) then
  begin
    FPage:=Index;
    FReadingMoved:=FReadingMoved or (Moved and not FUnreadablePages.ContainsKey(FPage));
    try
      RenderPage;
      RestorePendingBackwardScroll;
    except on E: Exception do begin FSpreadLoading:=False; FStatus.Caption:=E.Message; end; end;
  end;
  if Preloaded and (Index>=FPage) and (Index<FPage+RasterPageCount) and (FRequestedPage=FPage) then
  begin
    SavedPan:=FPan;
    try
      RenderPage; FPan:=SavedPan; ClampPan; FSurface.Invalidate;
      if ContinuousReading and (Length(FPDFPageViews)>1) then
        FScrollTimer.Enabled:=FScrollTarget<>FScrollOffset;
    except on E: Exception do begin FSpreadLoading:=False; FStatus.Caption:=E.Message; end; end;
  end;
  if (FRequestedPage<>FPage) and (Preloaded or (FRequestedPage<>Index)) then
    RequestPage(FRequestedPage,FRequestedMoved)
  else PrefetchNextPage;
end;

function TfrmBuiltinReader.IllustrationHeight: Integer;
begin
  Result:=Max(16,FullTextHeight-80);
  // Zero keeps the ordinary book layout. Interactive scenes reserve space
  // for their prose instead of spending the first page on background art.
  if FIllustrationHeightPercent>0 then
    Result:=Max(16,MulDiv(Result,FIllustrationHeightPercent,100));
end;

procedure TfrmBuiltinReader.SetIllustrationHeightPercent(Value: Integer);
begin
  if (Value<0) or (Value>100) then raise EArgumentOutOfRangeException.Create('Неверная высота иллюстрации.');
  if FIllustrationHeightPercent=Value then Exit;
  FIllustrationHeightPercent:=Value;
  InvalidateLayout;
end;

function TfrmBuiltinReader.CreateFormattingBuffer: TRichEdit;
begin
  Result:=TRichEdit.Create(Self);
  try
    Result.Parent:=FFormattingHost; Result.Visible:=False; Result.StyleElements:=[];
    Result.Font.Quality:=fqClearTypeNatural;
    Result.ReadOnly:=True; Result.PlainText:=False; Result.MaxLength:=MAXINT;
    // Only EM_FORMATRANGE wraps this buffer. Formatting needs no undo history.
    Result.WordWrap:=False;
    SendMessage(Result.Handle,EM_SETUNDOLIMIT,0,0);
  except Result.Free; raise; end;
end;

procedure TfrmBuiltinReader.LoadPresentation(Document: TReaderDocument);
var Stream: TReaderRTFStream; Edit: TRichEdit; Callback: IInterface;
  Width, Height, ExpectedPictures: Integer; Positions: TArray<Integer>;
  Background, Foreground: TColor; UseBookFormatting: Boolean;
begin
  Width:=Max(16,TextAreaWidth-16); Height:=IllustrationHeight;
  // Keep the current page if decoding succeeds but native layout rejects the new text.
  ExpectedPictures:=Document.ImageCount;
  Edit:=nil;
  Background:=ThemeBackground; Foreground:=ThemeText; UseBookFormatting:=FBookFormatting;
  Stream:=TReaderRTFStream.Create(Document.RTF(Width,Height,True,Background,
    function(Color: TColor): TColor
    begin
      if UseBookFormatting then Result:=ReadableReaderColor(Color,Foreground)
      else Result:=Background;
    end));
  try
    if FReady then Edit:=CreateFormattingBuffer else Edit:=FRichEdit;
    for var Attempt:=1 to 2 do
    begin
      // A failed native import can leave some of its picture objects in the edit.
      // Retry on a clean control with the same RTF and validate before replacing the page.
      Stream.Position:=0;
      Callback:=AttachReaderPictures(Edit);
      try
        ReaderLoadRTF(Edit,Stream);
        Positions:=ReaderPicturePositions(Edit);
        if Document.NativeRTFFallback then Positions:=nil
        else if Length(Positions)<>ExpectedPictures then
          raise EStreamError.CreateFmt('Разметка читалки загрузила %d из %d иллюстраций.',
            [Length(Positions),ExpectedPictures]);
        Break;
      except
        on Error: EStreamError do
        begin
          if (Attempt=2) or (ExpectedPictures=0) or Document.NativeRTFFallback then raise;
          LogDiagnosticTrace('reader-layout','Повторная загрузка разметки: '+Error.Message,Document.FormatName);
          if Edit=FRichEdit then Edit.Clear else FreeAndNil(Edit);
          Callback:=nil;
          Edit:=CreateFormattingBuffer;
        end;
      end;
    end;
    if Edit<>FRichEdit then
    begin FRichEdit.Free; FRichEdit:=Edit; end;
    FOleCallback:=Callback;
    FImageWidth:=Width; FImageHeight:=Height;
    FTableBackground:=Background; FTableForeground:=Foreground; FStyledTableCells:=UseBookFormatting;
    FTypographyDirty:=True; FLoadedPictures:=nil; FPicturePositions:=Positions;
    Inc(FPresentationLoads);
  finally
    Stream.Free;
    if Edit<>FRichEdit then Edit.Free;
  end;
end;

procedure TfrmBuiltinReader.ResizePicturePresentation;
var Width, Height, Index: Integer; Extent: TPoint; Stream: TReaderRTFStream;
  Present: TList<Integer>;
begin
  Width:=Max(16,TextAreaWidth-16); Height:=IllustrationHeight;
  if (FImageWidth=Width) and (FImageHeight=Height) then Exit;
  if FDocument.HasTables and (FImageWidth<>Width) then
  begin
    LoadPresentation(FDocument);
    Exit;
  end;
  Present:=TList<Integer>.Create;
  try
    Present.AddRange(FLoadedPictures);
    FRichEdit.Lines.BeginUpdate;
    try
      for Index:=0 to High(FPicturePositions) do
      begin
        Extent:=FDocument.PictureExtent(Index,Width,Height);
        if ReaderResizePicture(FRichEdit,Index,Extent.X,Extent.Y) then Continue;
        // A static picture that refuses SetExtent is replaced locally.
        // Never parse the complete novel again just to resize its pictures.
        Stream:=TReaderRTFStream.Create(UTF8String('{\rtf1\ansi ')+
          FDocument.PictureRTF(Index,Width,Height,True,ThemeBackground)+UTF8String('}'));
        try ReaderReplaceRTFRange(FRichEdit,Stream,FPicturePositions[Index],1);
        finally Stream.Free; end;
        Present.Remove(Index);
      end;
      FImageWidth:=Width; FImageHeight:=Height;
    finally FRichEdit.Lines.EndUpdate; end;
  finally FLoadedPictures:=Present.ToArray; Present.Free; end;
end;

procedure TfrmBuiltinReader.PrepareVisiblePictures(Start, Finish: Integer);
var Wanted: TArray<Integer>; Present, Visible: TList<Integer>; Index: Integer; Background: TColor;
  procedure ReplacePicture(Index: Integer; LayoutOnly: Boolean);
  var Stream: TReaderRTFStream;
  begin
    Stream:=TReaderRTFStream.Create(UTF8String('{\rtf1\ansi ')+
      FDocument.PictureRTF(Index,FImageWidth,FImageHeight,LayoutOnly,Background)+UTF8String('}'));
    try ReaderReplaceRTFRange(FRichEdit,Stream,FPicturePositions[Index],1);
    finally Stream.Free; end;
  end;
begin
  if not Assigned(FDocument) or (FDocument.ImageCount=0) then Exit;
  Background:=ThemeBackground;
  Visible:=TList<Integer>.Create;
  try
    for Index:=0 to Length(FPicturePositions)-1 do
    begin
      if FPicturePositions[Index]>=Finish then Break;
      if FPicturePositions[Index]>=Start then Visible.Add(Index);
    end;
    Wanted:=Visible.ToArray;
  finally Visible.Free; end;
  Present:=TList<Integer>.Create;
  try
    Present.AddRange(FLoadedPictures);
    for Index in FLoadedPictures do
      if TArray.IndexOf<Integer>(Wanted,Index)<0 then
      begin ReplacePicture(Index,True); Present.Remove(Index); end;
    for Index in Wanted do
      if not Present.Contains(Index) then
      begin ReplacePicture(Index,False); Present.Add(Index); end
      else if (Background<>FLoadedPictureBackground) and FDocument.PictureUsesBackground(Index) then
        ReplacePicture(Index,False);
    FLoadedPictureBackground:=Background;
  finally
    FLoadedPictures:=Present.ToArray; Present.Free;
  end;
end;

function TfrmBuiltinReader.CurrentPosition: Integer;
begin
  if Assigned(FPDF) then Result:=FPage
  else if (FPage>=0) and (FPage<FPages.Count) then Result:=FPages[FPage] else Result:=0;
end;

function TfrmBuiltinReader.ContinuousReading: Boolean;
begin Result:=FPageLayout=rplContinuous; end;

function TfrmBuiltinReader.RasterPageCount: Integer;
begin
  if ContinuousReading then Result:=2 else Result:=TextPageCount;
end;

function TfrmBuiltinReader.RasterScrollLimit: Integer;
begin Result:=Max(0,PageRasterSize.Y-FSurface.ClientHeight); end;

function TfrmBuiltinReader.RasterOrigin: TPoint;
begin
  Result:=FPan;
  Dec(Result.Y,FScrollOffset);
end;

function TfrmBuiltinReader.VisibleReadingPosition: Integer;
begin
  Result:=CurrentPosition;
  if ContinuousReading and (FScrollOffset>0) and not Assigned(FPDF) then
    Result:=Max(Result,TextCharacterAt(0,0));
end;

function TfrmBuiltinReader.VisibleTextEnd: Integer;
begin
  Result:=FNext;
  if not ContinuousReading or Assigned(FPDF) then Exit;
  Result:=NextTextPosition;
  if FScrollOffset>0 then
  begin
    var Last:=TextCharacterAt(FSurface.ClientWidth-1,FSurface.ClientHeight-1);
    if Last>=Result then Result:=Min(FNext,Last+1);
  end;
end;

procedure TfrmBuiltinReader.ResetScroll;
begin
  FScrollTimer.Enabled:=False;
  FScrollOffset:=0;
  FScrollTarget:=0;
  FScrollVelocity:=0;
  FScrollByScreen:=False;
  FScrollBackOffset:=0; FScrollRestore:=0;
end;

procedure TfrmBuiltinReader.ScrollPixels(Pixels: Integer; ByScreen: Boolean);
begin
  if (Pixels=0) or (FScrollTileHeight<=0) or FTextSelecting or FPDFSelecting then Exit;
  CancelTextPageJump;
  if (Pixels>0) and Assigned(FOnReadPastEnd) and not PageLoading then
    if (Assigned(FPDF) and (FPage=FPDF.PageCount-1) and
      (FScrollOffset>=Min(FScrollTileHeight,RasterScrollLimit))) or
      (not Assigned(FPDF) and (NextTextPosition>=FLength)) then
    begin NotifyReadPastEnd; Exit; end;
  if ByScreen and not FScrollByScreen then FScrollTarget:=FScrollOffset;
  FScrollByScreen:=ByScreen;
  if (Pixels<0) and (FPage>0) and Assigned(FPDF) and FPDF.AsyncPages and
    not Assigned(FPageWorker) and (FRequestedPage=FPage) and not FPDF.IsPageCached(FPage-1) then
  begin
    FPageWorker:=TReaderPageThread.Create(FPDF,FPage-1,DesiredRasterEdge,DesiredRasterWidth);
    FPageWorker.Prefetch:=True;
    FPageTimer.Enabled:=True;
    FPageWorker.Start;
  end;
  if FScrollBackOffset<0 then
  begin
    FScrollBackOffset:=Max(-2*FScrollTileHeight,FScrollBackOffset+Pixels);
    if FScrollBackOffset<0 then Exit;
    FScrollTarget:=FScrollBackOffset;
    FScrollBackOffset:=0;
    RequestPage(FPage);
  end
  else FScrollTarget:=EnsureRange(FScrollTarget+Pixels,-2*FScrollTileHeight,3*FScrollTileHeight);
  FScrollTimer.Enabled:=FScrollTarget<>FScrollOffset;
  if ByScreen and FScrollTimer.Enabled then ScrollFrame(nil);
end;

procedure TfrmBuiltinReader.ScrollFrame(Sender: TObject);
var Difference, Step, Remainder, Overshoot, PreviousPosition, Limit, Direction: Integer;
  HasNext, CanAdvance, ByScreen: Boolean;
begin
  if not FReady or FClosing or not ContinuousReading then
  begin ResetScroll; Exit; end;
  if FTextSelecting or FPDFSelecting then
  begin FScrollTarget:=FScrollOffset; FScrollVelocity:=0; FScrollByScreen:=False; FScrollTimer.Enabled:=False; Exit; end;
  ByScreen:=FScrollByScreen;
  PreviousPosition:=CurrentPosition;
  if Assigned(FPDF) then
  begin
    HasNext:=FPage+1<FPDF.PageCount;
    CanAdvance:=Length(FPDFPageViews)>1;
    if CanAdvance then Limit:=FScrollTileHeight
    else Limit:=Min(FScrollTileHeight,RasterScrollLimit);
  end
  else
  begin
    HasNext:=(NextTextPosition>PreviousPosition) and (NextTextPosition<FLength);
    CanAdvance:=HasNext;
    Limit:=FScrollTileHeight*Ord(HasNext);
  end;
  if not HasNext then FScrollTarget:=Min(FScrollTarget,Limit);
  if PreviousPosition=0 then FScrollTarget:=Max(0,FScrollTarget);
  // A loaded next tile is not a destination. Easing towards its edge would
  // slow down to one pixel per frame even when the wheel keeps moving down.
  if CanAdvance then Difference:=FScrollTarget-FScrollOffset
  else Difference:=Min(FScrollTarget,Limit)-FScrollOffset;
  Direction:=Sign(Difference);
  if Sign(FScrollVelocity)<>Direction then FScrollVelocity:=0;
  if ByScreen then Step:=Abs(Difference)
  else Step:=Min(EnsureRange(Abs(Difference) div 4,1,Max(1,MulDiv(90,CurrentPPI,96))),
    Abs(FScrollVelocity)+Max(1,MulDiv(6,CurrentPPI,96)));
  if Difference>0 then
  begin
    if CanAdvance and (FScrollOffset+Step>=FScrollTileHeight) then
    begin
      Remainder:=FScrollTarget-FScrollTileHeight;
      Overshoot:=FScrollOffset+Step-FScrollTileHeight;
      NextPage;
      if PreviousPosition<>CurrentPosition then
      begin
        FScrollTarget:=Remainder;
        if Assigned(FPDF) then FScrollOffset:=Min(Overshoot,RasterScrollLimit)
        else if (NextTextPosition>CurrentPosition) and (NextTextPosition<FLength) then
          FScrollOffset:=Overshoot;
      end;
    end
    else Inc(FScrollOffset,Step);
  end
  else if Difference<0 then
  begin
    if (FScrollOffset-Step<=0) and (FScrollTarget<0) then
    begin
      Remainder:=FScrollTarget;
      Overshoot:=Step-FScrollOffset;
      if Assigned(FPDF) and FPDF.AsyncPages then
      begin
        // Keep the current viewport at the seam while the previous page loads.
        FScrollOffset:=0; FScrollTarget:=0;
        RequestPage(FPage-1);
        if FRequestedPage<>FPage then FScrollBackOffset:=Remainder;
      end
      else PreviousPage;
      if PreviousPosition<>CurrentPosition then
      begin
        if Assigned(FPDF) then Limit:=Min(FScrollTileHeight,RasterScrollLimit)
        else Limit:=FScrollTileHeight;
        FScrollOffset:=Max(0,Limit-Overshoot);
        FScrollTarget:=Limit+Remainder;
      end;
    end
    else Dec(FScrollOffset,Step);
  end;
  FReadingMoved:=FReadingMoved or (PreviousPosition<>CurrentPosition) or (FScrollOffset<>0);
  FScrollTimer.Enabled:=FScrollOffset<>Min(FScrollTarget,Limit);
  FScrollByScreen:=ByScreen and ((FScrollOffset<>FScrollTarget) or (FScrollBackOffset<0));
  if FScrollTimer.Enabled and not ByScreen then FScrollVelocity:=Direction*Step else FScrollVelocity:=0;
  if not FScrollTimer.Enabled and not Assigned(FPDF) then
  begin
    var Chapter:=ChapterIndexAt(VisibleReadingPosition);
    if Chapter<>FChapters.ItemIndex then
    begin
      FChapters.ItemIndex:=Chapter;
      if Chapter>=0 then FChapters.Hint:=ChapterTitle(Chapter);
      UpdateChapterPath;
    end;
  end;
  if not FScrollTimer.Enabled then UpdateReadingPercent;
  FProgressLine.Invalidate;
  FSurface.Invalidate;
end;

function TfrmBuiltinReader.BookText: string;
begin Result:=ReaderTextRange(FRichEdit,0,FLength); end;

function TfrmBuiltinReader.PictureCount: Integer;
begin Result:=ReaderPictureCount(FRichEdit); end;

function TfrmBuiltinReader.DecodedPictureCount: Integer;
begin Result:=Length(FLoadedPictures); end;

function TfrmBuiltinReader.PageRasterSize: TPoint;
begin
  if FRasterStripSize.X>0 then Exit(FRasterStripSize);
  Result:=Point(FBitmap.Width,FBitmap.Height);
end;

function TfrmBuiltinReader.PageBackground: TColor;
begin Result:=FBitmap.Canvas.Pixels[10,10]; end;

function TfrmBuiltinReader.TextPageGap: Integer;
begin Result:=MulDiv(24,CurrentPPI,96); end;

function TfrmBuiltinReader.TextPageCount: Integer;
var Minimum: Integer;
begin
  Result:=1;
  if FPageLayout in [rplSingle,rplContinuous] then Exit;
  Minimum:=2*(MulDiv(200,CurrentPPI,96)+2*MulDiv(FMargin,CurrentPPI,96))+TextPageGap;
  if FPageLayout=rplAutomatic then Minimum:=Max(Minimum,MulDiv(1100,CurrentPPI,96));
  if FSurface.ClientWidth>=Minimum then Result:=2;
end;

function TfrmBuiltinReader.TextPageWidth(LayoutWidth: Integer): Integer;
begin
  if LayoutWidth<=0 then LayoutWidth:=FSurface.ClientWidth;
  Result:=(LayoutWidth-(TextPageCount-1)*TextPageGap) div TextPageCount;
end;

function TfrmBuiltinReader.PageTurnStep: Integer;
begin
  Result:=1; if (TextPageCount=2) and (FPageTurn=rptSpread) then Result:=2;
end;

function TfrmBuiltinReader.NextTextPosition: Integer;
begin
  Result:=FNext;
  if (ContinuousReading or ((TextPageCount=2) and (FPageTurn=rptSliding))) and
    (Length(FSpreadBreaks)>2) then Result:=FSpreadBreaks[1];
end;

function TfrmBuiltinReader.MeasurePreviousText(Start, Finish: Integer): Integer;
begin
  if ContinuousReading then
    Result:=FormatTextColumn(Start,Finish,False,FBitmap,TextPageWidth,FScrollTileHeight,0)
  else if (TextPageCount=2) and (FPageTurn=rptSliding) then
    Result:=FormatTextColumn(Start,Finish,False,FBitmap,TextPageWidth,FBitmap.Height,0)
  else Result:=FormatText(Start,Finish,False);
end;

procedure TfrmBuiltinReader.SetPageTurn(Value: TReaderPageTurn);
begin
  if FPageTurn=Value then Exit;
  FPageTurn:=Value; InvalidateLayout;
end;

procedure TfrmBuiltinReader.SetPageAppearance(Value: TReaderPageAppearance);
begin
  if FPageAppearance=Value then Exit;
  FPageAppearance:=Value; FSurface.Invalidate;
end;

procedure TfrmBuiltinReader.ApplyPageLayout(Value: TReaderPageLayout);
begin
  if FPageLayout=Value then Exit;
  ResetInspection;
  if ContinuousReading and not Assigned(FPDF) then
  begin
    var Position:=VisibleReadingPosition;
    FPages.Clear; FPages.Add(Position); FPage:=0;
  end;
  ResetScroll;
  FPageLayout:=Value;
  if TextPageCount=1 then FFootnoteColumns[1].Visible:=False;
end;

procedure TfrmBuiltinReader.SetPageLayout(Value: TReaderPageLayout);
begin
  if FPageLayout=Value then Exit;
  ApplyPageLayout(Value);
  InvalidateLayout;
end;

function TfrmBuiltinReader.TextAreaWidth: Integer;
begin
  Result:=Max(16,TextPageWidth-FMargin*2);
  if FMaxTextWidth>0 then Result:=Min(Result,MulDiv(FMaxTextWidth,CurrentPPI,96));
end;

function TfrmBuiltinReader.FullTextHeight: Integer;
begin
  Result:=FSurface.ClientHeight;
  if FFootnotesPanel.Visible then Inc(Result,FFootnotesPanel.Height);
end;

function TfrmBuiltinReader.FormatText(Start, Finish: Integer; Draw: Boolean; Target: TBitmap;
  LayoutWidth, LayoutHeight: Integer; LookAhead: Boolean; FirstBreak: PInteger;
  KnownFirstBreak: Integer): Integer;
var I, Count, Width, Left, Top, TileEnd: Integer;
begin
  if not Assigned(Target) then Target:=FBitmap;
  if LayoutWidth<=0 then LayoutWidth:=Target.Width;
  if LayoutHeight<=0 then LayoutHeight:=Target.Height;
  Count:=TextPageCount; Width:=TextPageWidth(LayoutWidth); Result:=Start;
  if LookAhead then Count:=2;
  if Draw then SetLength(FSpreadBreaks,Count+1);
  for I:=0 to Count-1 do
  begin
    if Draw then FSpreadBreaks[I]:=Result;
    Left:=I*(Width+TextPageGap); Top:=0; TileEnd:=Finish;
    if (I=0) and (Count=2) and (KnownFirstBreak>=Start) then TileEnd:=KnownFirstBreak;
    if LookAhead then
    begin
      Left:=0; Top:=I*LayoutHeight;
      // Keep the same seam when returning to a previously displayed section.
      if (I=0) and (FPage+1<FPages.Count) then
        if (TileEnd<0) or (FPages[FPage+1]<TileEnd) then TileEnd:=FPages[FPage+1];
    end;
    if (Result<FLength) and ((TileEnd<0) or (Result<TileEnd)) then
      Result:=FormatTextColumn(Result,TileEnd,Draw,Target,Width,LayoutHeight,Left,Top);
    // Draw both columns from the same measured seam, including when native
    // RichEdit returns a different range after painting a table cell.
    if (I=0) and (Count=2) and (KnownFirstBreak>=Start) then Result:=KnownFirstBreak;
    if (I=0) and Assigned(FirstBreak) then FirstBreak^:=Result;
    if Draw then FSpreadBreaks[I+1]:=Result;
  end;
end;

function TfrmBuiltinReader.FormatTextColumn(Start, Finish: Integer; Draw: Boolean; Target: TBitmap;
  LayoutWidth, LayoutHeight, Left, Top: Integer): Integer;
var Range: TFormatRange; DPI, Width, Limit, EndOfRange: Integer;
begin
  if not Assigned(Target) then Target:=FBitmap;
  if LayoutWidth<=0 then LayoutWidth:=Target.Width;
  if LayoutHeight<=0 then LayoutHeight:=Target.Height;
  if StandaloneCoverForPage(Start,Finish) then
  begin
    if Draw then
      PaintOpeningCover(Target,Rect(Left,Top,Left+LayoutWidth,Top+LayoutHeight));
    Exit(FDocument.OpeningCoverEnd);
  end;
  if not ContinuousReading and Assigned(FDocument) and (Start<FDocument.OpeningCoverEnd) and
    ((Finish<0) or (Finish>FDocument.OpeningCoverEnd)) then Finish:=FDocument.OpeningCoverEnd;
  if not ContinuousReading and (Length(FChapterPageBreaks)>0) then
  begin
    var ChapterBreak:=NextChapterPageBreak(Start);
    if (ChapterBreak>=0) and ((Finish<0) or (ChapterBreak<Finish)) then Finish:=ChapterBreak;
  end;
  EndOfRange:=FLength;
  if Finish>=0 then EndOfRange:=Min(EndOfRange,Finish);
  Limit:=Min(EndOfRange,Start+4096);
  repeat
    EnsureBookStyles(Start,Limit);
    // Preparing styles can allocate other VCL drawing contexts. Acquire and
    // protect this bitmap's DC afterwards, keeping it live for native layout.
    Target.Canvas.Lock;
    try
      FillChar(Range,SizeOf(Range),0); DPI:=GetDeviceCaps(Target.Canvas.Handle,LOGPIXELSY);
      Range.hdc:=Target.Canvas.Handle; Range.hdcTarget:=Range.hdc;
      Range.rcPage:=Rect(MulDiv(Left,1440,DPI),MulDiv(Top,1440,DPI),
        MulDiv(Left+LayoutWidth,1440,DPI),MulDiv(Top+LayoutHeight,1440,DPI));
      Range.rc:=Range.rcPage;
      InflateRect(Range.rc,-MulDiv(FMargin,1440,96),-MulDiv(20*Ord(not ContinuousReading),1440,96));
      Width:=Min(Range.rc.Width,MulDiv(TextAreaWidth,1440,DPI));
      Inc(Range.rc.Left,(Range.rc.Width-Width) div 2); Range.rc.Right:=Range.rc.Left+Width;
      Range.chrg.cpMin:=Start; Range.chrg.cpMax:=Finish;
      try Result:=SendMessage(FRichEdit.Handle,EM_FORMATRANGE,Ord(Draw),LPARAM(@Range));
      finally SendMessage(FRichEdit.Handle,EM_FORMATRANGE,0,0); end;
    finally Target.Canvas.Unlock; end;
    // RichEdit can include the implicit final paragraph mark in its end index.
    // Clamp that valid sentinel; a negative native result is a layout error.
    if (Result<Start) or (Result>FLength+1) then
      raise Exception.Create('Не удалось разметить страницу книги.');
    Result:=Min(Result,EndOfRange);
    if (Result<Limit) or (Limit>=EndOfRange) then Break;
    // Start with a typical visible page, not several off-screen pages.
    // Very wide pages and small fonts extend this interval until all visible
    // text is styled, retaining exact layout without costly distant work.
    Limit:=Min(EndOfRange,Limit+4096);
  until False;
  if Draw and FBookFormatting and Assigned(FDocument) then
    PaintParagraphShades(Target,Range,Start,Result,DPI,LayoutWidth,LayoutHeight,Left,Top);
end;

procedure TfrmBuiltinReader.PaintParagraphShades(Target: TBitmap; var Range: TFormatRange;
  Start, Finish, DPI, Width, Height, Left, Top: Integer);
var Shades: TArray<TReaderParagraphShade>; PageLayout: TReaderPageSelection;
  Bands: TObjectDictionary<TColor,TList<TRect>>; Rectangles: TList<TRect>;
  Content, Band: TRect; Color: TColor; Clip, Part: HRGN; Brush: HBRUSH; SavedDC: Integer;
begin
  Shades:=FDocument.ParagraphShades(Start,Finish);
  if Length(Shades)=0 then Exit;
  Content:=Rect(MulDiv(Range.rc.Left, DPI, 1440)-Left,MulDiv(Range.rc.Top, DPI, 1440)-Top,
    MulDiv(Range.rc.Right, DPI, 1440)-Left,MulDiv(Range.rc.Bottom, DPI, 1440)-Top);
  PageLayout:=TReaderPageSelection.Create(Self,FFormattingHost);
  Bands:=TObjectDictionary<TColor,TList<TRect>>.Create([doOwnsValues]);
  try
    PageLayout.Prepare(FRichEdit,Start,Finish-Start,Width,Height,DPI,Content,Left,Top);
    for var Shade in Shades do
    begin
      Color:=ReadableReaderColor(TColor(Shade.Color),ThemeText);
      if not Bands.TryGetValue(Color,Rectangles) then
      begin
        Rectangles:=TList<TRect>.Create;
        Bands.Add(Color,Rectangles);
      end;
      for Band in PageLayout.Rectangles(Shade.Start,Shade.Finish,True) do Rectangles.Add(Band);
    end;
    Target.Canvas.Lock;
    try
      Range.hdc:=Target.Canvas.Handle; Range.hdcTarget:=Range.hdc;
      Range.chrg.cpMax:=Finish;
      // RichEdit paints an opaque line background. Redraw through a clip
      // with the source color so text and images retain their rasterization.
      for var Entry in Bands do
      begin
        if Entry.Value.Count=0 then Continue;
        Clip:=CreateRectRgn(0,0,0,0);
        SavedDC:=SaveDC(Range.hdc);
        try
          if (Clip=0) or (SavedDC=0) then Continue;
          for Band in Entry.Value do
          begin
            Part:=CreateRectRgnIndirect(Band);
            if Part=0 then Continue;
            try CombineRgn(Clip,Clip,Part,RGN_OR);
            finally DeleteObject(Part); end;
          end;
          if ExtSelectClipRgn(Range.hdc,Clip,RGN_AND)<=NULLREGION then Continue;
          Brush:=CreateSolidBrush(ColorToRGB(Entry.Key));
          if Brush=0 then Continue;
          try FillRgn(Range.hdc,Clip,Brush);
          finally DeleteObject(Brush); end;
          SendMessage(FRichEdit.Handle,EM_SETBKGNDCOLOR,0,ColorToRGB(Entry.Key));
          try
            SendMessage(FRichEdit.Handle,EM_FORMATRANGE,1,LPARAM(@Range));
          finally
            SendMessage(FRichEdit.Handle,EM_FORMATRANGE,0,0);
            SendMessage(FRichEdit.Handle,EM_SETBKGNDCOLOR,0,ColorToRGB(ThemeBackground));
          end;
        finally
          if SavedDC<>0 then RestoreDC(Range.hdc,SavedDC);
          if Clip<>0 then DeleteObject(Clip);
        end;
      end;
    finally Target.Canvas.Unlock; end;
  finally
    Bands.Free; PageLayout.Free;
  end;
end;

procedure TfrmBuiltinReader.ResetInspection;
begin
  FPDFSelecting:=False; FPDFSelectionAnchor:=-1; FPDFSelectionEnd:=-1; FPDFSelectionRects:=nil;
  if not FInspect then Exit;
  FInspect:=False; FZoom:=FInspectZoom; FSurface.Cursor:=crDefault;
end;

procedure TfrmBuiltinReader.SetSelectionEnabled(Value: Boolean);
begin
  if FSelectionEnabled=Value then Exit;
  if FInspect then EndInspection;
  FSelectionEnabled:=Value; FTextSelecting:=False; FPDFSelecting:=False;
  FTextSelectionStart:=-1; FTextSelectionEnd:=-1; FTextSelectionRects:=nil;
  FPDFSelectionAnchor:=-1; FPDFSelectionEnd:=-1; FPDFSelectionRects:=nil;
  if Assigned(FPDF) and FPDFPageHasText and Value then FSurface.Cursor:=crIBeam
  else if not Assigned(FPDF) and Value then FSurface.Cursor:=crIBeam else FSurface.Cursor:=crDefault;
  FSurface.Invalidate;
end;

procedure TfrmBuiltinReader.SetInspectionHold(Value: Boolean);
begin
  if FInspectionHold=Value then Exit;
  if FInspect then EndInspection;
  FInspectionHold:=Value;
end;

procedure TfrmBuiltinReader.SetInspectionPercent(Value: Integer);
begin
  if FInspect then EndInspection;
  FInspectionPercent:=EnsureRange(Value,120,300);
end;

procedure TfrmBuiltinReader.ToggleInspection(X,Y: Integer);
begin
  if FInspect then begin EndInspection; Exit; end;
  if not FReady or not Assigned(FPDF) or ContinuousReading or PageLoading or (FBitmap.Width=0) or
    not PtInRect(Rect(FPan.X,FPan.Y,FPan.X+FBitmap.Width,FPan.Y+FBitmap.Height),Point(X,Y)) then Exit;
  FInspectZoom:=FZoom; FInspectPan:=FPan; FInspectSize:=Point(FBitmap.Width,FBitmap.Height);
  FZoom:=Min(900,Max(FZoom+1,MulDiv(FZoom,FInspectionPercent,100)));
  try RenderPage; except FZoom:=FInspectZoom; raise; end;
  FInspect:=True; FSurface.Cursor:=crSizeAll;
  MoveInspection(X,Y);
end;

procedure TfrmBuiltinReader.MoveInspection(X,Y: Integer);
var PX,PY: Double;
begin
  if not FInspect or PageLoading then Exit;
  PX:=EnsureRange((X-FInspectPan.X)/Max(1,FInspectSize.X),0.0,1.0);
  PY:=EnsureRange((Y-FInspectPan.Y)/Max(1,FInspectSize.Y),0.0,1.0);
  FPan:=Point(X-Round(PX*FBitmap.Width),Y-Round(PY*FBitmap.Height));
  ClampPan; FSurface.Invalidate;
end;

procedure TfrmBuiltinReader.EndInspection;
begin
  if not FInspect then Exit;
  ResetInspection; RenderPage; FPan:=FInspectPan; ClampPan; FSurface.Invalidate;
end;

function TfrmBuiltinReader.PDFViewRectangles(Page: Integer; const Rectangles: TArray<TRectF>): TArray<TRect>;
var Boxes: TList<TRect>; Box: TRect;
begin
  Boxes:=TList<TRect>.Create;
  try
    for var View in FPDFPageViews do
      if (View.Page=Page) and not View.Unreadable then
        for var R in Rectangles do
        begin
          Box:=Rect(View.Bounds.Left+Round(R.Left*View.Bounds.Width/Max(1,View.Size.X)),
            View.Bounds.Top+Round((View.Size.Y-R.Bottom)*View.Bounds.Height/Max(1,View.Size.Y)),
            View.Bounds.Left+Round(R.Right*View.Bounds.Width/Max(1,View.Size.X)),
            View.Bounds.Top+Round((View.Size.Y-R.Top)*View.Bounds.Height/Max(1,View.Size.Y)));
          if not IsRectEmpty(Box) then Boxes.Add(Box);
        end;
    Result:=Boxes.ToArray;
  finally Boxes.Free; end;
end;

procedure TfrmBuiltinReader.RenderPDFPages;
var Views: TArray<TReaderPDFPageView>; Raster, Spread: TBitmap;
  Count, Gap, TotalWidth, MaximumHeight, Width, Height, Left, PageWidth, PageHeight, TileHeight,
    Edge, TargetWidth: Integer;
  Scale: Double;
  procedure Mark(Raster: TBitmap; const Size: TPoint; const Rectangles: TArray<TRectF>);
  var Box: TRect; Pixel: PRGBQuad; Color: Cardinal;
  begin
    Color:=ColorToRGB(FHighlightColor); GdiFlush;
    for var R in Rectangles do
    begin
      Box:=Rect(Max(0,Round(R.Left*Raster.Width/Size.X)-2),Max(0,Round((Size.Y-R.Bottom)*Raster.Height/Size.Y)-2),
        Min(Raster.Width,Round(R.Right*Raster.Width/Size.X)+2),Min(Raster.Height,Round((Size.Y-R.Top)*Raster.Height/Size.Y)+2));
      for var Y:=Box.Top to Box.Bottom-1 do
      begin
        // PDF rasters are top-down DIBs. ScanLine already follows their
        // stored row order; reversing Y mirrors the highlight vertically.
        Pixel:=Raster.ScanLine[Y]; Inc(Pixel,Box.Left);
        for var X:=Box.Left to Box.Right-1 do
        begin
          Pixel.rgbRed:=(Integer(Pixel.rgbRed)*2+GetRValue(Color)) div 3;
          Pixel.rgbGreen:=(Integer(Pixel.rgbGreen)*2+GetGValue(Color)) div 3;
          Pixel.rgbBlue:=(Integer(Pixel.rgbBlue)*2+GetBValue(Color)) div 3; Inc(Pixel);
        end;
      end;
    end;
  end;
begin
  FPage:=EnsureRange(FPage,0,FPDF.PageCount-1);
  TargetWidth:=DesiredRasterWidth;
  if TargetWidth<>0 then FFitButton.Hint:='Вписать страницу по ширине'
  else FFitButton.Hint:='Вписать страницу в окно';
  FOriginalRasterButton.Enabled:=not FOriginalRasterScale;
  if not FFitButton.Visible or (FOriginalRasterButton.Visible<>(TargetWidth<>0)) then
  begin
    FFitButton.Visible:=True;
    FOriginalRasterButton.Visible:=TargetWidth<>0;
    ArrangeToolbar(nil);
  end;
  Count:=Min(RasterPageCount,FPDF.PageCount-FPage);
  if ContinuousReading and (Count=2) and FPDF.AsyncPages and
    not FUnreadablePages.ContainsKey(FPage+1) and not FPDF.IsPageCached(FPage+1) then Count:=1;
  SetLength(Views,Count);
  TotalWidth:=0; MaximumHeight:=0;
  for var I:=0 to Count-1 do
  begin
    Views[I].Page:=FPage+I;
    Views[I].Unreadable:=FUnreadablePages.ContainsKey(Views[I].Page);
    if Views[I].Unreadable then Views[I].Size:=Point(600,900)
    else if TargetWidth<>0 then Views[I].Size:=TReaderRaster(FPDF).SourcePageSize(FPage+I)
    else Views[I].Size:=FPDF.PageSize(FPage+I);
    Inc(TotalWidth,Views[I].Size.X); MaximumHeight:=Max(MaximumHeight,Views[I].Size.Y);
  end;
  Width:=0; Height:=0;
  if ContinuousReading then
  begin
    Gap:=MulDiv(12,CurrentPPI,96);
    // Fit each page independently so its scale is unchanged when it moves
    // from the look-ahead slot to the top of the viewport.
    Edge:=Min(3200,11500000 div Max(3200+Gap,FSurface.ClientHeight));
    for var I:=0 to Count-1 do
    begin
      if TargetWidth<0 then
      begin
        if not Views[I].Unreadable then Views[I].Size:=FPDF.PageSize(FPage+I);
        PageWidth:=Views[I].Size.X; PageHeight:=Views[I].Size.Y;
      end
      else if TargetWidth>0 then
      begin
        PageWidth:=TargetWidth;
        PageHeight:=Max(1,MulDiv(Views[I].Size.Y,PageWidth,Views[I].Size.X));
      end
      else
      begin
        Scale:=Min((FSurface.ClientWidth-24)/Max(1,Views[I].Size.X),
          (FSurface.ClientHeight-24)/Max(1,Views[I].Size.Y))*FZoom/100;
        Scale:=Min(Scale,Edge/Max(1,Max(Views[I].Size.X,Views[I].Size.Y)));
        PageWidth:=Max(1,Round(Views[I].Size.X*Scale)); PageHeight:=Max(1,Round(Views[I].Size.Y*Scale));
      end;
      TileHeight:=Max(FSurface.ClientHeight,PageHeight+Gap);
      Views[I].Bounds:=Rect(0,Height+(TileHeight-PageHeight) div 2,PageWidth,
        Height+(TileHeight-PageHeight) div 2+PageHeight);
      if I=0 then FScrollTileHeight:=TileHeight;
      Width:=Max(Width,PageWidth); Inc(Height,TileHeight);
    end;
    for var I:=0 to Count-1 do OffsetRect(Views[I].Bounds,(Width-Views[I].Bounds.Width) div 2,0);
  end
  else
  begin
    Gap:=(Count-1)*TextPageGap;
    Scale:=Min((FSurface.ClientWidth-24-Gap)/Max(1,TotalWidth),(FSurface.ClientHeight-24)/Max(1,MaximumHeight))*FZoom/100;
    Scale:=Min(Scale,Sqrt(23000000.0/(Double(TotalWidth)*Max(1,MaximumHeight))));
    Width:=Gap;
    for var I:=0 to Count-1 do
    begin
      Inc(Width,Max(1,Round(Views[I].Size.X*Scale)));
      Height:=Max(Height,Max(1,Round(Views[I].Size.Y*Scale)));
    end;
  end;
  // Keep the fast bitmap path for small strips. Large strips are drawn
  // directly in the viewport to avoid allocating a full scaled page.
  if (TargetWidth<0) or ((TargetWidth>0) and (Int64(Width)*Height>11500000)) then
  begin
    FRasterStripSize:=Point(Width,Height);
    FBitmap.SetSize(0,0);
    FPDFPageViews:=Views;
    FPDFPageHasText:=False;
  end
  else
  begin
    FRasterStripSize:=Point(0,0);
    Spread:=TBitmap.Create;
    try
      Spread.PixelFormat:=pf32bit; Spread.SetSize(Width,Height);
      Spread.Canvas.Brush.Color:=ThemeBackground; Spread.Canvas.FillRect(Rect(0,0,Width,Height));
      Left:=0; FPDFPageHasText:=False;
      for var I:=0 to Count-1 do
      begin
        if not ContinuousReading then
        begin
          Views[I].Bounds:=Rect(Left,0,Left+Max(1,Round(Views[I].Size.X*Scale)),Max(1,Round(Views[I].Size.Y*Scale)));
          OffsetRect(Views[I].Bounds,0,(Height-Views[I].Bounds.Height) div 2);
        end;
        if not Views[I].Unreadable then
        begin
          Raster:=FPDF.Render(Views[I].Page,Views[I].Bounds.Width,Views[I].Bounds.Height,FNight);
          try
            if FSearchAll.Checked and (FPDFQuery<>'') then
              for var Match in FPDF.FindAllOnPage(Views[I].Page,FPDFQuery,FSearchCase.Checked,FSearchWord.Checked) do Mark(Raster,Views[I].Size,Match.Rects)
            else if FPDFMatchPage=Views[I].Page then Mark(Raster,Views[I].Size,FPDFRects);
            Spread.Canvas.Draw(Views[I].Bounds.Left,Views[I].Bounds.Top,Raster);
          finally Raster.Free; end;
          FPDFPageHasText:=FPDFPageHasText or FPDF.PageHasText(Views[I].Page);
        end;
        Left:=Views[I].Bounds.Right+TextPageGap;
      end;
      FBitmap.Free; FBitmap:=Spread; Spread:=nil; FPDFPageViews:=Views;
    finally Spread.Free; end;
  end;
  FLoadFinished:=True; FSpreadLoading:=False;
  for var View in Views do
    if not View.Unreadable then
    begin FLastReadableRasterPage:=View.Page; Break; end;
  FPan.Y:=Max(0,(FSurface.ClientHeight-Height) div 2);
  ClampPan;
  if ContinuousReading then
  begin
    if (FScrollRestore>0) and ((Count=2) or (FPage+1>=FPDF.PageCount)) then
    begin
      FScrollOffset:=MulDiv(FScrollRestore,FScrollTileHeight,10000);
      FScrollTarget:=FScrollOffset; FScrollRestore:=0;
    end;
    FScrollOffset:=EnsureRange(FScrollOffset,0,RasterScrollLimit);
  end;
  if FPDFPageHasText and FSelectionEnabled then FSurface.Cursor:=crIBeam else FSurface.Cursor:=crDefault;
  if Count=1 then FStatus.Caption:=Format('%s · Страница %d из %d · Масштаб %d%%',[FPDF.DisplayName,FPage+1,FPDF.PageCount,FZoom])
  else FStatus.Caption:=Format('%s · Страницы %d–%d из %d · Масштаб %d%%',[FPDF.DisplayName,FPage+1,FPage+Count,FPDF.PageCount,FZoom]);
  if FPDFPageHasText and FSelectionEnabled then FStatus.Caption:=FStatus.Caption+' · Выделение мышью · Ctrl+C — копировать'
  else if FInspectionHold then FStatus.Caption:=FStatus.Caption+' · Держите кнопку — приблизить; отпустите — вернуть'
  else FStatus.Caption:=FStatus.Caption+' · Щелчок — приблизить; Esc — вернуть';
  if ContinuousReading then
    FStatus.Caption:=Format('%s · Страница %d из %d · Прокрутка · Ctrl+колесо — масштаб',
      [FPDF.DisplayName,FPage+1,FPDF.PageCount]);
  if TargetWidth<0 then
  begin
    if Views[0].Unreadable or (FPDF.PageSize(FPage)=TReaderRaster(FPDF).SourcePageSize(FPage)) then
      FStatus.Caption:=FStatus.Caption+' · Исходный масштаб'
    else FStatus.Caption:=FStatus.Caption+' · Масштаб ограничен размером изображения';
    if Width>FSurface.ClientWidth then FStatus.Caption:=FStatus.Caption+' · Ctrl+перетаскивание — сдвиг';
  end;
  for var View in Views do
    if View.Unreadable then
    begin FStatus.Caption:=UnreadablePageStatus(View.Page); Break; end;
end;

procedure TfrmBuiltinReader.RenderPage(KnownFirstBreak: Integer);
var I, FullHeight, NotesHeight, FirstBreak, Finish, FirstLimit: Integer; Notes: TReaderPageFootnotes;
begin
  FVisibleAnnotations:=nil; FSurface.Hint:=''; FAnnotationClick:=-1;
  if not Assigned(FPDF) then SyncRasterPanBar;
  FFontOffer.Color:=ThemeBackground; FFontOfferText.Font.Color:=ThemeText;
  if not FReady or FClosing or (Assigned(FPageWorker) and not FPageWorker.Prefetch) or (FSurface.ClientWidth<100) or (FSurface.ClientHeight<100) then Exit;
  if Assigned(FPDF) then
  begin
    UpdateFootnotesPanel;
    FPDF.SetVisibleRange(FPage,Min(RasterPageCount,FPDF.PageCount-FPage));
    if FPDF.AsyncPages then
      for I:=FPage to Min(FPDF.PageCount-1,FPage+TextPageCount-1) do
        if not FUnreadablePages.ContainsKey(I) and not FPDF.IsPageCached(I) then
        begin
          FSpreadLoading:=True;
          if not Assigned(FPageWorker) then
          begin
            FRequestedPage:=FPage;
            FStatus.Caption:=Format('Открытие страницы %d из %d…',[I+1,FPDF.PageCount]);
            FPageWorker:=TReaderPageThread.Create(FPDF,I,NavigationRasterEdge); FPageWorker.Prefetch:=True;
            FPageTimer.Enabled:=True; FPageWorker.Start;
          end;
          Exit;
        end;
    UpdateCurrentChapter(ChapterIndexAt(VisibleReadingPosition));
    RenderPDFPages;
  end
  else
  begin
    FOpeningCoverBounds:=TRect.Empty;
    FPageSelection.Clear; if Assigned(FSecondPageSelection) then FSecondPageSelection.Clear; FTextSelecting:=False; FTextSelectionStart:=-1; FTextSelectionEnd:=-1; FTextSelectionRects:=nil;
    if FSelectionEnabled then FSurface.Cursor:=crIBeam else FSurface.Cursor:=crDefault;
    FullHeight:=FullTextHeight;
    ClearTextHighlights;
    Notes:=Default(TReaderPageFootnotes); NotesHeight:=0;
    if not ContinuousReading then
    begin
      FBitmap.SetSize(FSurface.ClientWidth,FullHeight);
      Finish:=-1; FirstLimit:=-1;
      // When turning back from a search or other jump, the visited start is
      // the page boundary. In sliding spreads it starts the right-hand page.
      if FPage+1<FPages.Count then
        if (TextPageCount=2) and (FPageTurn=rptSliding) then FirstLimit:=FPages[FPage+1]
        else Finish:=FPages[FPage+1];
      FNext:=MeasureTextFootnotes(CurrentPosition,FullHeight,FBitmap,Notes,NotesHeight,FirstBreak,
        Finish,FirstLimit);
      if NotesHeight>0 then FBitmap.SetSize(FSurface.ClientWidth,FullHeight-NotesHeight);
    end;
    LayoutFootnotes(Notes,NotesHeight);
    if ContinuousReading then
    begin
      FScrollTileHeight:=FSurface.ClientHeight;
      FBitmap.SetSize(FSurface.ClientWidth,2*FScrollTileHeight);
      if KnownFirstBreak>CurrentPosition then
      begin
        FNext:=KnownFirstBreak;
        if FPage+1<FPages.Count then FNext:=Min(FNext,FPages[FPage+1]);
        if FNext<FLength then
          FNext:=FormatTextColumn(FNext,-1,False,FBitmap,FSurface.ClientWidth,FScrollTileHeight,0,FScrollTileHeight);
      end
      else FNext:=FormatText(CurrentPosition,-1,False,FBitmap,FSurface.ClientWidth,FScrollTileHeight,True);
    end;
    FBitmap.Canvas.Brush.Color:=ThemeBackground;
    FBitmap.Canvas.FillRect(Rect(0,0,FBitmap.Width,FBitmap.Height));
    if FSearchQuery<>'' then HighlightTextPage;
    PrepareVisiblePictures(CurrentPosition,FNext);
    if ContinuousReading then
      FNext:=FormatText(CurrentPosition,FNext,True,FBitmap,FSurface.ClientWidth,FScrollTileHeight,True)
    else FNext:=FormatText(CurrentPosition,FNext,True,nil,0,0,False,nil,FirstBreak);
    if TextPageCount=2 then
    begin
      FBitmap.Canvas.Pen.Color:=$00D8D8D8; if FNight then FBitmap.Canvas.Pen.Color:=$00404040;
      FBitmap.Canvas.MoveTo(FBitmap.Width div 2,20);
      FBitmap.Canvas.LineTo(FBitmap.Width div 2,FBitmap.Height-20);
    end;
    PaintMarginRules;
    if ContinuousReading then
      FStatus.Caption:=Format('Плавная прокрутка · Шрифт %d · Ctrl+колесо — размер',[FFontSize])
    else FStatus.Caption:=Format('Шрифт %d · Колесо — страницы · Ctrl+колесо — размер',[FFontSize]);
    if TextPageCount=2 then FStatus.Caption:=FStatus.Caption+' · Две страницы';
    if Assigned(FDocument) and (FDocument.SkippedImages>0) then
      FStatus.Caption:=FStatus.Caption+' · Не удалось показать изображений: '+IntToStr(FDocument.SkippedImages);
    if Assigned(FDocument) and (FDocument.PartialDrawingGroups>0) then
      FStatus.Caption:=FStatus.Caption+' · Схем без исходного оформления: '+IntToStr(FDocument.PartialDrawingGroups);
    if ContinuousReading then UpdateCurrentChapter(ChapterIndexAt(VisibleReadingPosition))
    else UpdateCurrentChapter(ChapterIndexAt(Max(CurrentPosition,FNext-1)));
  end;
  RebuildAnnotationMarkers;
  FPageHasBookmark:=False;
  for var Position in FBookmarkPositions do
    if Assigned(FPDF) then begin if (Position>=FPage) and (Position<FPage+Length(FPDFPageViews)) then FPageHasBookmark:=True; end
    else if (Position>=CurrentPosition) and (Position<FNext) then FPageHasBookmark:=True;
  if FAnnotationLoadError<>'' then FStatus.Caption:=FStatus.Caption+' · Заметки недоступны: '+FAnnotationLoadError;
  FLastPageInteraction:=GetTickCount64;
  if FSearchStatus<>'' then FStatus.Caption:=FSearchStatus
  else if FSourceWarning<>'' then FStatus.Caption:=FSourceWarning+' · '+FStatus.Caption;
  UpdatePageJump;
  UpdateReadingPercent;
  FProgressLine.Invalidate; FSurface.Invalidate; PrefetchNextPage;
end;

procedure TfrmBuiltinReader.PaintPageDecoration(Canvas: TCanvas);
var Pages: TArray<TRect>; Count, Width, Inset, Middle: Integer; Reflow: Boolean;
  function Px(Value: Integer): Integer;
  begin Result:=Max(1,MulDiv(Value,CurrentPPI,96)); end;
begin
  if ContinuousReading or (FPageAppearance<>rpaBook) or FBitmap.Empty then Exit;
  Reflow:=not Assigned(FPDF); Width:=TextPageWidth;
  if Reflow then Count:=TextPageCount else Count:=Min(2,Length(FPDFPageViews));
  if Count=0 then Exit;
  SetLength(Pages,Count);
  Inset:=Max(Px(3),Min(Px(22),MulDiv(FMargin,CurrentPPI,96)-Px(6)));
  Middle:=(FSurface.Width-1) div 2;
  for var I:=0 to Count-1 do
    if Reflow then
    begin
      Pages[I]:=Rect(I*(Width+TextPageGap),Px(5),I*(Width+TextPageGap)+Width,FBitmap.Height-Px(18));
      if I=0 then Inc(Pages[I].Left,Inset);
      if I=Count-1 then Dec(Pages[I].Right,Inset);
      if Count=2 then
        if I=0 then Pages[I].Right:=Middle else Pages[I].Left:=Middle;
    end
    else
    begin Pages[I]:=FPDFPageViews[I].Bounds; OffsetRect(Pages[I],FPan.X,FPan.Y); end;
  FBookSkin.Paint(Canvas,FSurface.ClientRect,Pages,ThemeBackground,FNight,
    Reflow,CurrentPPI,ReadingProgress);
end;

procedure TfrmBuiltinReader.PaintUnreadablePage(Canvas: TCanvas; Bounds: TRect; Index: Integer);
const Flags = DT_CENTER or DT_WORDBREAK or DT_NOPREFIX;
var Caption: string; TextBounds: TRect;
begin
  Canvas.Font.Assign(Font);
  Canvas.Font.Color:=ThemeText;
  Canvas.Brush.Style:=bsClear;
  Caption:=UnreadablePageStatus(Index);
  InflateRect(Bounds,-Min(Bounds.Width div 4,MulDiv(24,CurrentPPI,96)),0);
  TextBounds:=Bounds;
  DrawText(Canvas.Handle,PChar(Caption),Length(Caption),TextBounds,Flags or DT_CALCRECT);
  Inc(Bounds.Top,Max(0,(Bounds.Height-TextBounds.Height) div 2));
  DrawText(Canvas.Handle,PChar(Caption),Length(Caption),Bounds,Flags);
  Canvas.Brush.Style:=bsSolid;
end;

procedure TfrmBuiltinReader.PaintPage(Canvas: TCanvas);
var Box, Visible: TRect; Boxes: TList<TRect>;
begin
  Canvas.Brush.Color:=ThemeBackground;
  Canvas.FillRect(FSurface.ClientRect);
  if FReady then
    begin
      if Assigned(FPDF) then
      begin
        var Origin:=RasterOrigin;
        if FRasterStripSize.X>0 then
        begin
          for var View in FPDFPageViews do
          begin
            if View.Unreadable then Continue;
            Box:=View.Bounds; OffsetRect(Box,Origin.X,Origin.Y);
            TReaderRaster(FPDF).DrawVisiblePage(View.Page,Canvas,Box,FSurface.ClientRect);
          end;
        end
        else Canvas.Draw(Origin.X,Origin.Y,FBitmap);
        PaintPageDecoration(Canvas); PaintAnnotations(Canvas);
        for var View in FPDFPageViews do
          if View.Unreadable then
          begin
            Box:=View.Bounds; OffsetRect(Box,Origin.X,Origin.Y);
            if IntersectRect(Visible,Box,FSurface.ClientRect) then PaintUnreadablePage(Canvas,Box,View.Page);
          end;
        if Length(FPDFSelectionRects)>0 then
        begin
          Boxes:=TList<TRect>.Create;
          try
            Boxes.AddRange(PDFViewRectangles(FPDFSelectionPage,FPDFSelectionRects));
            var ScreenBoxes:=Boxes.ToArray;
            for var J:=0 to High(ScreenBoxes) do OffsetRect(ScreenBoxes[J],Origin.X,Origin.Y);
            PaintSelection(Canvas,ScreenBoxes);
          finally Boxes.Free; end;
        end;
      end else begin Canvas.Draw(0,-FScrollOffset,FBitmap); PaintPageDecoration(Canvas); PaintAnnotations(Canvas); PaintSelection(Canvas,FTextSelectionRects); end;
      PaintBookmarkMarker(Canvas);
    end
  else
    begin Canvas.Font.Assign(Font); Canvas.Font.Color:=ThemeText; Canvas.TextOut(24,24,FStatus.Caption); end;
end;

procedure TfrmBuiltinReader.ApplyBookStyles(ColorsOnly: Boolean; Start, Finish: Integer; FixedPitchRanges: TList<TPoint>);
var Range: TReaderStyledRange; Characters: TCharFormat2; Selection: TCharRange;
  Paragraph: TParaFormat2; Color, TitleColor, SubtitleColor: TColor;
begin
  if not Assigned(FDocument) then Exit;
  // Semantic ranges survive reflow, font changes and search highlighting.
  // Nested ranges are stored after their enclosing block, so headings keep
  // their own appearance even inside a quote or poem.
  TitleColor:=HeadingColor; SubtitleColor:=HeadingColor(True);
  for Range in FStyleRanges do
  begin
    if (Range.Count<=0) or (Range.Start>=Finish) or (Range.Start+Range.Count<=Start) then Continue;
    if not FBookFormatting and not (Range.Kind in [rbInitial,rbParagraphInitial,rbTextFrame,rbWordSpacer]) then Continue;
    Color:=ThemeText;
    if Range.Kind in [rbTitle,rbSubtitle] then
      begin if Range.Kind=rbSubtitle then Color:=SubtitleColor else Color:=TitleColor; end
    else if Range.Kind in [rbInitial,rbParagraphInitial] then
    begin
      if (FInitialsMode=rimNone) or ((Range.Kind=rbParagraphInitial) and (FInitialsMode<>rimParagraph)) then Continue;
      Color:=TitleColor;
    end
    else if Range.Kind in [rbFootnote,rbLink] then
      if FNight then Color:=RGB(132,180,242) else Color:=RGB(34,94,164)
    else if Range.Kind in [rbEpigraph,rbCite,rbAuthor] then
      if FNight then Color:=RGB(178,193,184) else Color:=RGB(65,94,82);
    if HasCustomThemeColors and (Range.Kind in [rbFootnote,rbLink,rbEpigraph,rbCite,rbAuthor]) then
      Color:=ReadableReaderColor(Color,ThemeBackground);
    if (Range.Kind in [rbRelativeSize,rbWordSpacer]) and ColorsOnly then Continue;
    FillChar(Characters,SizeOf(Characters),0); Characters.cbSize:=SizeOf(Characters);
    if Range.Kind=rbRelativeSize then
    begin
      Characters.dwMask:=CFM_SIZE;
      Characters.yHeight:=Max(160,MulDiv(FFontSize*20,Range.ScalePercent,100));
    end
    else begin Characters.dwMask:=CFM_COLOR; Characters.crTextColor:=ColorToRGB(Color); end;
    if not ColorsOnly then
    begin
      if Range.Kind in [rbTitle,rbSubtitle] then
      begin
        Characters.dwMask:=Characters.dwMask or CFM_SIZE;
        if Range.Kind=rbTitle then Characters.yHeight:=FFontSize*25 else Characters.yHeight:=FFontSize*22;
      end;
      if Range.Kind in [rbInitial,rbParagraphInitial] then
      begin Characters.dwMask:=Characters.dwMask or CFM_SIZE; Characters.yHeight:=FFontSize*32; end;
      if Range.Kind=rbWordSpacer then
      begin
        Characters.dwMask:=CFM_SIZE or CFM_FACE or CFM_CHARSET or CFM_OFFSET;
        Characters.bCharSet:=DEFAULT_CHARSET;
        Characters.yHeight:=Range.SpacerFontTwips;
        Characters.yOffset:=Range.SpacerRiseTwips;
        StrPLCopy(PChar(@Characters.szFaceName[0]),'Courier New',LF_FACESIZE-1);
      end;
      if Range.Kind in [rbCode,rbTextFrame] then
      begin
        Characters.dwMask:=Characters.dwMask or CFM_FACE;
        StrPLCopy(PChar(@Characters.szFaceName[0]),ReaderFixedPitchFont,LF_FACESIZE-1);
        if Range.Kind=rbTextFrame then
        begin
          Characters.dwMask:=Characters.dwMask or CFM_CHARSET;
          Characters.bCharSet:=DEFAULT_CHARSET;
        end;
      end;
    end;
    // VCL SelLength obtains the length of the entire book on every run.
    // Native UTF-16 ranges avoid rescanning a million-character novel.
    Selection.cpMin:=Max(Start,Range.Start); Selection.cpMax:=Min(Finish,Range.Start+Range.Count);
    SendMessage(FRichEdit.Handle,EM_EXSETSEL,0,LPARAM(@Selection));
    SendMessage(FRichEdit.Handle,EM_SETCHARFORMAT,SCF_SELECTION,LPARAM(@Characters));
    if not ColorsOnly and (Range.Kind=rbTextFrame) then
    begin
      if Assigned(FixedPitchRanges) then FixedPitchRanges.Add(Point(Selection.cpMin,Selection.cpMax));
      Paragraph:=Default(TParaFormat2); Paragraph.cbSize:=SizeOf(Paragraph);
      Paragraph.dwMask:=PFM_ALIGNMENT or PFM_STARTINDENT or PFM_OFFSET or
        PFM_SPACEBEFORE or PFM_SPACEAFTER or PFM_LINESPACING;
      Paragraph.wAlignment:=PFA_LEFT;
      SendMessage(FRichEdit.Handle,EM_SETPARAFORMAT,0,LPARAM(@Paragraph));
    end;
  end;
  Selection.cpMin:=0; Selection.cpMax:=0;
  SendMessage(FRichEdit.Handle,EM_EXSETSEL,0,LPARAM(@Selection));
end;

procedure TfrmBuiltinReader.EnsureBookStyles(Start, Finish: Integer);
var Interval: TPoint; I, First, Last, Previous: Integer; Language: string;
  FixedPitchRanges: TList<TPoint>;
  Selection: TCharRange; Characters: TCharFormat2; Para: TParaFormat2;
begin
  if Finish<=Start then Exit;
  First:=Max(0,Start); Last:=Min(FLength,Finish);
  repeat
    Previous:=First;
    for Interval in FStyledIntervals do
      if (Interval.X<=First) and (Interval.Y>First) then First:=Min(Last,Interval.Y);
  until First=Previous;
  if First>=Last then Exit;
  for Interval in FStyledIntervals do
    if (Interval.X<Last) and (Interval.Y>=Last) then Last:=Max(First,Interval.X);
  if First>=Last then Exit;
  // A page formats a small UTF-16 interval instead of every paragraph of a
  // long novel. Existing neighbouring intervals merge into one cache entry.
  Selection.cpMin:=First; Selection.cpMax:=Last;
  SendMessage(FRichEdit.Handle,EM_EXSETSEL,0,LPARAM(@Selection));
  FillChar(Characters,SizeOf(Characters),0); Characters.cbSize:=SizeOf(Characters);
  Characters.dwMask:=CFM_SIZE or CFM_FACE or CFM_COLOR or CFM_BACKCOLOR;
  Characters.dwEffects:=CFE_AUTOBACKCOLOR; Characters.yHeight:=FFontSize*20;
  StrPLCopy(PChar(@Characters.szFaceName[0]),FFontName,LF_FACESIZE-1);
  Characters.crTextColor:=ThemeText;
  SendMessage(FRichEdit.Handle,EM_SETCHARFORMAT,SCF_SELECTION,LPARAM(@Characters));
  FillChar(Para,SizeOf(Para),0); Para.cbSize:=SizeOf(Para);
  Para.dwMask:=$00000100; Para.bLineSpacingRule:=5; Para.dyLineSpacing:=FLinePercent div 5;
  SendMessage(FRichEdit.Handle,EM_SETPARAFORMAT,0,LPARAM(@Para));
  FixedPitchRanges:=TList<TPoint>.Create;
  try
    ApplyBookStyles(False,First,Last,FixedPitchRanges);
    Language:=''; if Assigned(FDocument) then Language:=FDocument.Language;
    // Use the applied fixed-pitch face when checking glyph coverage in diagrams.
    ApplyReaderFallbackFonts(FRichEdit,ReaderTextRange(FRichEdit,First,Last-First),FFontName,Language,First,
      procedure(Family: string) begin MissingReaderFont(Family); end,FixedPitchRanges.ToArray);
  finally FixedPitchRanges.Free; end;
  I:=FStyledIntervals.Count-1;
  while I>=0 do
  begin
    Interval:=FStyledIntervals[I];
    if (Interval.X<=Last) and (Interval.Y>=First) then
    begin First:=Min(First,Interval.X); Last:=Max(Last,Interval.Y); FStyledIntervals.Delete(I); end;
    Dec(I);
  end;
  FStyledIntervals.Add(Point(First,Last));
end;

procedure TfrmBuiltinReader.UpdateFootnotesPanel;
begin
  if not FShowFootnotes or not Assigned(FDocument) or Assigned(FPDF) then
    FFootnotesPanel.Visible:=False;
end;

procedure TfrmBuiltinReader.LayoutFootnotes(const Notes: TReaderPageFootnotes; Height: Integer);
var I, Width, Columns: Integer;
begin
  DisableAlign;
  try
    FFootnotesPanel.Visible:=Height>0;
    if Height>0 then FFootnotesPanel.Height:=Height;
    FFootnotesPanel.Color:=ThemeBackground;
    Width:=TextPageWidth; Columns:=TextPageCount;
    for I:=Low(Notes) to High(Notes) do
    begin
      FFootnoteColumns[I].Visible:=(Height>0) and (I<Columns) and (Notes[I]<>'');
      if not FFootnoteColumns[I].Visible then Continue;
      FFootnoteColumns[I].SetBounds(I*(Width+TextPageGap),0,Width,Height);
      FFootnoteLabels[I].Font.Color:=HeadingColor;
      FFootnoteMemos[I].Color:=ThemeBackground; FFootnoteMemos[I].Font.Color:=ThemeText;
      FFootnoteMemos[I].Text:=Notes[I];
    end;
  finally EnableAlign; end;
end;

function TfrmBuiltinReader.MeasureTextFootnotes(Start, Height: Integer; Target: TBitmap;
  out Notes: TReaderPageFootnotes; out NotesHeight, FirstBreak: Integer;
  Finish, FirstLimit: Integer): Integer;
var Required, Minimum, Maximum, Width, ClientWidth: Integer; Box: TRect; Note: string;
begin
  Notes:=Default(TReaderPageFootnotes); NotesHeight:=0;
  ClientWidth:=FSurface.ClientWidth;
  Minimum:=MulDiv(70,CurrentPPI,96);
  Maximum:=Min(Max(0,Height-100),Max(Minimum,Min(MulDiv(200,CurrentPPI,96),Height div 3)));
  repeat
    Result:=FormatText(Start,Finish,False,Target,ClientWidth,Height-NotesHeight,False,@FirstBreak,FirstLimit);
    if not FShowFootnotes or not Assigned(FDocument) or not FDocument.HasFootnotes then Exit;
    Notes[0]:=FDocument.FootnotesForRange(Start,FirstBreak);
    if FirstBreak<Result then Notes[1]:=FDocument.FootnotesForRange(FirstBreak,Result)
    else Notes[1]:='';
    if (Notes[0]='') and (Notes[1]='') then
    begin
      // Keep this break if a reference moved to the next spread.
      NotesHeight:=0;
      Exit;
    end;
    Width:=Max(40,TextPageWidth(ClientWidth)-MulDiv(56,CurrentPPI,96));
    Target.Canvas.Font.Assign(FFootnoteMemos[0].Font);
    Required:=Minimum;
    for Note in Notes do
      if Note<>'' then
      begin
        Box:=Rect(0,0,Width,0);
        DrawText(Target.Canvas.Handle,PChar(Note),Length(Note),Box,DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
        Required:=Max(Required,Box.Height+MulDiv(54,CurrentPPI,96));
      end;
    Required:=Min(Required,Maximum);
    if Required<=NotesHeight then Exit;
    NotesHeight:=Required;
  until False;
end;

procedure TfrmBuiltinReader.SetShowFootnotes(Value: Boolean);
begin
  if FShowFootnotes=Value then Exit;
  RememberShowFootnotes(Value);
  UpdateFootnotesPanel; InvalidateLayout;
end;

procedure TfrmBuiltinReader.RememberShowFootnotes(Value: Boolean);
var Ini: TMemIniFile;
begin
  if FShowFootnotes=Value then Exit;
  FShowFootnotes:=Value;
  FShowFootnotesChanged:=True;
  if FSettingsFile='' then Exit;
  try
    Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
    try
      Ini.WriteBool('Reader','ShowFootnotes',Value);
      SaveMemIniFileAtomically(Ini);
      FShowFootnotesChanged:=False;
    finally Ini.Free; end;
  except
    // The normal close can retry if Windows was replacing the profile.
    on E: Exception do LogDiagnosticError('reader-footnotes-settings',E);
  end;
end;

function TfrmBuiltinReader.VisibleFootnotes: string;
begin
  Result:='';
  if FFootnotesPanel.Visible and Assigned(FDocument) then
    Result:=FDocument.FootnotesForRange(CurrentPosition,FNext);
end;

procedure TfrmBuiltinReader.SetBookFormatting(Value: Boolean);
begin
  if FBookFormatting=Value then Exit;
  FBookFormatting:=Value; FTypographyDirty:=True; InvalidateLayout;
end;

function TfrmBuiltinReader.HeadingColor(Subtitle: Boolean): TColor;
begin
  Result:=FHeadingColors[FTheme,Ord(Subtitle)];
  if Result=clDefault then
    if FNight then Result:=RGB(164,190,225) else Result:=RGB(53,83,121);
  if FNight or HasCustomThemeColors then Result:=ReadableReaderColor(Result,ThemeBackground);
end;

function TfrmBuiltinReader.UpdateHeadingColor(Value: TColor; Subtitle: Boolean): Boolean;
var Field: Integer;
begin
  Field := Ord(Subtitle);
  Value := NormalizeReaderThemeColor(Value);
  Result := FHeadingColors[FTheme,Field] <> Value;
  if not Result then Exit;
  FHeadingColors[FTheme,Field] := Value;
  Include(FChangedHeadingColors[FTheme],Field);
  FTypographyDirty := True;
end;

procedure TfrmBuiltinReader.SetHeadingColor(Value: TColor; Subtitle: Boolean);
begin
  if UpdateHeadingColor(Value, Subtitle) then InvalidateLayout;
end;

procedure TfrmBuiltinReader.SetDecorativeInitials(Value: Boolean);
begin
  if Value then SetInitialsMode(rimChapter) else SetInitialsMode(rimNone);
end;

procedure TfrmBuiltinReader.SetInitialsMode(Value: TReaderInitialsMode);
begin
  if FInitialsMode=Value then Exit;
  FInitialsMode:=Value; FDecorativeInitials:=Value<>rimNone; FTypographyDirty:=True; InvalidateLayout;
end;

procedure TfrmBuiltinReader.InvalidateLayout;
var Position, RasterOffset: Integer;
begin
  if not FReady then Exit;
  FResizeTimer.Enabled:=False; Position:=VisibleReadingPosition; RasterOffset:=FScrollRestore;
  if (RasterOffset=0) and ContinuousReading and Assigned(FPDF) and (FScrollTileHeight>0) then
    RasterOffset:=MulDiv(FScrollOffset,10000,FScrollTileHeight);
  ResetScroll; FScrollRestore:=RasterOffset; ResetPagination;
  FPrefetchedForPage:=-1;
  if not Assigned(FPDF) then
  begin
    if Assigned(FDocument) and FDocument.HasCellBackgrounds and
      ((FStyledTableCells<>FBookFormatting) or (FTableForeground<>ThemeText) or
       ((not FBookFormatting) and (FTableBackground<>ThemeBackground))) then
      LoadPresentation(FDocument)
    else if Assigned(FDocument) and ((FDocument.ImageCount>0) or FDocument.HasTables) and
      ((FImageWidth<>Max(16,TextAreaWidth-16)) or
       (FImageHeight<>IllustrationHeight)) then ResizePicturePresentation;
    if FTypographyDirty then
    begin
    FStyledIntervals.Clear; FHighlighted.Clear;
    FRichEdit.Color:=ThemeBackground;
    FTypographyDirty:=False;
    end;
    FPages.Clear; FPages.Add(Position); FPage:=0;
  end;
  RenderPage;
  if FRequestedTextPage>0 then GoToTextPage(FRequestedTextPage);
end;

procedure TfrmBuiltinReader.NotifyReadPastEnd;
begin
  if FPastEndNotified or FClosing or not FReady or PageLoading or
    not Assigned(FOnReadPastEnd) then Exit;
  if Assigned(FPDF) and FUnreadablePages.ContainsKey(FPDF.PageCount-1) then Exit;
  FPastEndNotified:=True;
  FReadingMoved:=True;
  FOnReadPastEnd();
end;

procedure TfrmBuiltinReader.NextPage;
var KnownFirstBreak, NextPosition: Integer;
begin
  if not FReady then Exit;
  ClosePicture(nil);
  CancelTextPageJump;
  KnownFirstBreak:=-1;
  if Assigned(FPDF) and FPDF.AsyncPages then
  begin
    if FRequestedPage+PageTurnStep<FPDF.PageCount then
    begin ResetScroll; RequestPage(FRequestedPage+PageTurnStep); end
    else NotifyReadPastEnd;
    Exit;
  end;
  ResetInspection;
  if Assigned(FPDF) then
  begin
    if FPage+PageTurnStep>=FPDF.PageCount then begin NotifyReadPastEnd; Exit; end;
    Inc(FPage,PageTurnStep);
  end
  else
  begin
    NextPosition:=NextTextPosition;
    // Returning from a fitted previous page must honor its already visited
    // successor, even when the final short tail also fits on this page.
    if FPage+1<FPages.Count then NextPosition:=FPages[FPage+1];
    if NextPosition>=FLength then begin NotifyReadPastEnd; Exit; end;
    if NextPosition<=CurrentPosition then Exit;
    // The second visible tile was already laid out with the current width,
    // height and typography. Measure only the new look-ahead tile.
    if ContinuousReading and (FSearchQuery='') and (Length(FSpreadBreaks)=3) and
      (FSpreadBreaks[1]=NextPosition) and (FBitmap.Width=FSurface.ClientWidth) and
      (FScrollTileHeight=FSurface.ClientHeight) and not FResizeTimer.Enabled then
      KnownFirstBreak:=FSpreadBreaks[2];
    Inc(FPage);
    if FPage>=FPages.Count then FPages.Add(NextPosition);
  end;
  ResetScroll;
  FSearchStatus:=''; FReadingMoved:=True; RenderPage(KnownFirstBreak);
end;

procedure TfrmBuiltinReader.PreviousPage;
var L,H,M,Target,Start,Index: Integer; S: string;
begin
  if not FReady then Exit;
  ClosePicture(nil);
  CancelTextPageJump;
  ResetScroll;
  if Assigned(FPDF) and FPDF.AsyncPages then
  begin
    RequestPage(FRequestedPage-PageTurnStep);
    Exit;
  end;
  ResetInspection;
  if Assigned(FPDF) then begin if FPage<=0 then Exit; FPage:=Max(0,FPage-PageTurnStep); end
  else if FPage>0 then Dec(FPage)
  else
  begin
    Target:=CurrentPosition;
    if Target=0 then begin FSurface.Invalidate; Exit; end;
    L:=Max(0,Target-100000); H:=Target;
    while L<H do
    begin M:=L+(H-L) div 2; if MeasurePreviousText(M,Target)>=Target then H:=M else L:=M+1; end;
    Start:=L; Index:=1;
    S:=ReaderTextRange(FRichEdit,Max(0,Start-1),Min(4096,Target-Start+1));
    while (Start<Target) and (Start>0) and (Index<=Length(S)) and not CharInSet(S[Index],[#13,' ']) do
    begin Inc(Start); Inc(Index); end;
    // A paragraph may have no word boundary (CJK, a long URL or one word).
    // Keep the fitted page start instead of moving all the way to Target.
    if (Start>=Target) or (Index>Length(S)) then Start:=Min(L,Target-1);
    Start:=ReaderCharacterStart(FRichEdit,Start);
    FPages.Insert(0,Start);
  end;
  FSearchStatus:=''; FReadingMoved:=True; RenderPage;
end;

procedure TfrmBuiltinReader.NavigateTo(Position: Integer);
begin
  if not FReady then Exit;
  ClosePicture(nil);
  CancelTextPageJump;
  if Assigned(FPDF) and FPDF.AsyncPages then
  begin ResetScroll; RequestPage(Position); Exit; end;
  ResetInspection;
  if Assigned(FPDF) then Position:=EnsureRange(Position,0,FPDF.PageCount-1)
  else Position:=EnsureRange(Position,0,Max(0,FLength-1));
  if (Position=CurrentPosition) and (FScrollOffset=0) then Exit;
  ResetScroll;
  if Assigned(FPDF) then FPage:=Position
  else begin FPages.Clear; FPages.Add(Position); FPage:=0; end;
  FSearchStatus:=''; FReadingMoved:=True; RenderPage;
end;

procedure TfrmBuiltinReader.ChangeSize(Delta: Integer);
var NewSize: Integer;
begin
  ResetInspection;
  if Assigned(FPDF) then
  begin
    NewSize:=EnsureRange(FZoom+Delta*10,50,300);
    if (NewSize=FZoom) and not FOriginalRasterScale then Exit;
    FOriginalRasterScale:=False;
    FZoom:=NewSize;
  end
  else
  begin NewSize:=EnsureRange(FFontSize+Delta,ReaderMinFontSize,ReaderMaxFontSize); if NewSize=FFontSize then Exit; FFontSize:=NewSize; FTypographyDirty:=True; end;
  InvalidateLayout;
end;

procedure TfrmBuiltinReader.ResizePage(Sender: TObject);
begin FResizeTimer.Enabled:=False; ResetInspection; InvalidateLayout; end;
procedure TfrmBuiltinReader.ScheduleResize(Sender: TObject);
begin
  if FClosing then Exit;
  ArrangeToolbar(nil);
  if Assigned(FResizeTimer) then
  begin
    FResizeTimer.Enabled:=False;
    if Assigned(FPDF) then FResizeTimer.Interval:=75 else FResizeTimer.Interval:=140;
    FResizeTimer.Enabled:=True;
    if Assigned(FPDF) then begin ClampPan; FSurface.Invalidate; end;
  end;
end;
procedure TfrmBuiltinReader.FitPageClick(Sender: TObject);
begin
  if not FReady or not Assigned(FPDF) then Exit;
  ResetInspection; FZoom:=100; FOriginalRasterScale:=False;
  if ContinuousReading then InvalidateLayout else RenderPage;
end;

procedure TfrmBuiltinReader.OriginalRasterClick(Sender: TObject);
begin
  if not FReady or (DesiredRasterWidth=0) then Exit;
  if FOriginalRasterScale and (Sender=FOriginalRasterButton) then Exit;
  FOriginalRasterScale:=not FOriginalRasterScale;
  InvalidateLayout;
end;

procedure TfrmBuiltinReader.PreparePageSelection;
var Content: TRect; DPI, Width, Margin, PageWidth, PageHeight, TopMargin, FirstEnd: Integer;
begin
  if not FReady or Assigned(FPDF) or (FNext<=CurrentPosition) then Exit;
  if not FPageSelection.Ready then
  begin
    DPI:=GetDeviceCaps(FBitmap.Canvas.Handle,LOGPIXELSX); Margin:=MulDiv(FMargin,DPI,96);
    PageWidth:=TextPageWidth; Width:=Min(PageWidth-2*Margin,TextAreaWidth);
    PageHeight:=FBitmap.Height; TopMargin:=MulDiv(20,DPI,96);
    if ContinuousReading then begin PageHeight:=FScrollTileHeight; TopMargin:=0; end;
    Content:=Rect((PageWidth-Width) div 2,TopMargin,
      (PageWidth+Width) div 2,PageHeight-TopMargin);
    FirstEnd:=FNext;
    if Length(FSpreadBreaks)>2 then FirstEnd:=FSpreadBreaks[1];
    FPageSelection.Prepare(FRichEdit,CurrentPosition,FirstEnd-CurrentPosition,PageWidth,PageHeight,DPI,Content);
    if (Length(FSpreadBreaks)>2) and (FNext>FirstEnd) then
    begin
      if not Assigned(FSecondPageSelection) then FSecondPageSelection:=TReaderPageSelection.Create(Self,FFormattingHost);
      if ContinuousReading then
        FSecondPageSelection.Prepare(FRichEdit,FirstEnd,FNext-FirstEnd,PageWidth,PageHeight,DPI,Content,0,PageHeight)
      else FSecondPageSelection.Prepare(FRichEdit,FirstEnd,FNext-FirstEnd,PageWidth,PageHeight,DPI,Content,PageWidth+TextPageGap);
    end;
  end;
end;

procedure TfrmBuiltinReader.PaintMarginRules;
var Rules: TArray<TReaderMarginRule>; Position: TPoint; Page, Content, Margin, Stroke: TRect;
  DPI, Thickness, Padding, X: Integer; Color: TColor;
begin
  if not Assigned(FDocument) or not FDocument.HasMarginRules then Exit;
  Rules:=FDocument.MarginRules(CurrentPosition,FNext);
  if Length(Rules)=0 then Exit;
  PreparePageSelection;
  DPI:=GetDeviceCaps(FBitmap.Canvas.Handle,LOGPIXELSX);
  Color:=FBitmap.Canvas.Brush.Color; FBitmap.Canvas.Brush.Color:=ThemeText;
  try
    for var Rule in Rules do
    begin
      if not FPageSelection.LocateCharacter(Rule.Position,Position,Page,Content) then
        if not Assigned(FSecondPageSelection) or
          not FSecondPageSelection.LocateCharacter(Rule.Position,Position,Page,Content) then Continue;
      Margin:=Page;
      if Rule.Leading then Margin.Right:=Content.Left
      else Margin.Left:=Content.Right;
      InflateRect(Margin,-1,-1);
      if Margin.Width<=0 then Continue;
      Thickness:=EnsureRange(MulDiv(Rule.WidthTwips,DPI,1440),1,Margin.Width);
      Padding:=MulDiv(Rule.OffsetTwips,Margin.Width-Thickness,Rule.BandTwips);
      if Rule.Leading then X:=Margin.Right-Thickness-Padding else X:=Margin.Left+Padding;
      Stroke:=Rect(X,Position.Y+MulDiv(Rule.TopTwips,DPI,1440),X+Thickness,
        Position.Y+MulDiv(Rule.TopTwips+Rule.HeightTwips,DPI,1440));
      if IntersectRect(Stroke,Stroke,Margin) then FBitmap.Canvas.FillRect(Stroke);
    end;
  finally FBitmap.Canvas.Brush.Color:=Color; end;
end;

function TfrmBuiltinReader.TextSelectionRectangles(Start, Finish: Integer): TArray<TRect>;
var Boxes: TList<TRect>;
begin
  Boxes:=TList<TRect>.Create;
  try
    Boxes.AddRange(FPageSelection.Rectangles(Start,Finish));
    if Assigned(FSecondPageSelection) and FSecondPageSelection.Ready then
      Boxes.AddRange(FSecondPageSelection.Rectangles(Start,Finish));
    Result:=Boxes.ToArray;
  finally Boxes.Free; end;
end;

function TfrmBuiltinReader.TextCharacterAt(X,Y: Integer): Integer;
begin
  Result:=-1; if not FReady or Assigned(FPDF) or (FNext<=CurrentPosition) then Exit;
  PreparePageSelection;
  Inc(Y,FScrollOffset);
  if (ContinuousReading and (Y>=FScrollTileHeight)) or
    ((TextPageCount=2) and (X>=TextPageWidth+TextPageGap div 2)) then
  begin
    if Assigned(FSecondPageSelection) then Result:=FSecondPageSelection.CharacterAt(X,Y);
  end
  else Result:=FPageSelection.CharacterAt(X,Y);
end;

function TfrmBuiltinReader.PictureAt(X,Y: Integer): Integer;
var Position: TPoint; Content, Page, Bounds: TRect; DPI: Integer;
begin
  Result:=-1;
  if not FReady or FClosing or not Assigned(FDocument) or Assigned(FPDF) or
    FInspect or (Length(FLoadedPictures)=0) or
    not PtInRect(FSurface.ClientRect,Point(X,Y)) then Exit;
  Inc(Y,FScrollOffset);
  if PtInRect(FOpeningCoverBounds,Point(X,Y)) then Exit(0);
  PreparePageSelection;
  DPI:=GetDeviceCaps(FBitmap.Canvas.Handle,LOGPIXELSY);
  for var Index in FLoadedPictures do
  begin
    if (Index=0) and not FOpeningCoverBounds.IsEmpty then Continue;
    var Offset:=FPicturePositions[Index];
    if not FPageSelection.LocateCharacter(Offset,Position,Page,Content) then
      if not Assigned(FSecondPageSelection) or
        not FSecondPageSelection.LocateCharacter(Offset,Position,Page,Content) then Continue;
    var Extent:=FDocument.PictureExtent(Index,FImageWidth,FImageHeight);
    Bounds:=Rect(Position.X,Position.Y,Position.X+Max(1,MulDiv(Extent.X,DPI,1440)),
      Position.Y+Max(1,MulDiv(Extent.Y,DPI,1440)));
    if PtInRect(Page,Point(X,Y)) and PtInRect(Bounds,Point(X,Y)) then Exit(Index);
  end;
end;

type
  TReaderPictureSurface = class(TCustomControl)
  private
    FOnPaint: TNotifyEvent;
  protected
    procedure Paint; override;
  public
    property Canvas;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnPaint: TNotifyEvent read FOnPaint write FOnPaint;
  end;

  TReaderPictureOverlay = class(TPanel)
  private
    FGraphic: TGraphic;
    FViewport: TPanel;
    FPicture: TReaderPictureSurface;
    FHorzScroll, FVertScroll: TScrollBar;
    FSmaller, FLarger, FReset: TButton;
    FScaleLabel: TLabel;
    FScale, FMaximum: Integer;
    FFitting, FResizing, FOwnsGraphic, FDragging: Boolean;
    FScaledSize, FDragPosition, FDragScroll: TPoint;
    function PictureBounds: TRect;
    procedure SetZoom(Percent: Integer);
    procedure ViewportResize(Sender: TObject);
    procedure PaintPicture(Sender: TObject);
    procedure ScrollPicture(Sender: TObject);
    procedure ChangeZoom(Sender: TObject);
    procedure PanStart(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure PanMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
    procedure PanEnd(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(Reader: TfrmBuiltinReader; Graphic: TGraphic); reintroduce;
    destructor Destroy; override;
    function ZoomKey(Key: Word): Boolean;
    procedure PictureKey(var Key: Word);
  end;

procedure TReaderPictureSurface.Paint;
begin
  if Assigned(FOnPaint) then FOnPaint(Self);
end;

constructor TReaderPictureOverlay.Create(Reader: TfrmBuiltinReader; Graphic: TGraphic);
var Footer: TPanel; CloseButton: TButton;
  function AddButton(const ControlName, Text, HintText: string; Width, Action: Integer): TButton;
  begin
    Result:=TReaderPaletteButton.Create(Self);
    Result.Name:=ControlName; Result.Parent:=Footer; Result.Align:=alLeft; Result.Left:=MaxInt;
    Result.StyleElements:=[];
    Result.Width:=MulDiv(Width,CurrentPPI,96); Result.Caption:=Text; Result.Hint:=HintText;
    Result.ShowHint:=True; Result.Tag:=Action; Result.OnClick:=ChangeZoom;
  end;
  function AddScroll(const ControlName: string; Kind: TScrollBarKind): TScrollBar;
  begin
    Result:=TScrollBar.Create(Self); Result.Name:=ControlName; Result.Parent:=FViewport;
    Result.Kind:=Kind; Result.Visible:=False; Result.TabStop:=False; Result.SmallChange:=32;
    if Kind=sbHorizontal then
    begin Result.Height:=GetSystemMetrics(SM_CYHSCROLL); Result.Align:=alBottom; end
    else
    begin Result.Width:=GetSystemMetrics(SM_CXVSCROLL); Result.Align:=alRight; end;
    Result.OnChange:=ScrollPicture;
  end;
begin
  inherited Create(Reader);
  Name:='ReaderPictureViewer'; Caption:=''; BevelOuter:=bvNone;
  Parent:=Reader.FSurface; Align:=alClient; TabStop:=True;
  ParentBackground:=False; StyleElements:=[];
  Color:=Reader.ThemeBackground; Font.Assign(Reader.Font); Font.Color:=Reader.ThemeText;
  FGraphic:=Graphic;
  // Keep the Win32 scrollbar range and resized control within a bounded size.
  FMaximum:=Min(800,Max(1,MulDiv(28000,100,Max(Graphic.Width,Graphic.Height))));
  Footer:=TPanel.Create(Self); Footer.Parent:=Self; Footer.Align:=alBottom;
  Footer.BevelOuter:=bvNone; Footer.Height:=MulDiv(42,CurrentPPI,96); Footer.ParentColor:=True;
  Footer.Padding.SetBounds(8,5,8,5);
  FSmaller:=AddButton('ReaderPictureSmaller','−','Уменьшить (Ctrl+−)',46,-1);
  FLarger:=AddButton('ReaderPictureLarger','+','Увеличить (Ctrl++)',46,1);
  FReset:=AddButton('ReaderPictureReset','Сброс','Вписать в окно (0)',78,0);
  FScaleLabel:=TLabel.Create(Self); FScaleLabel.Name:='ReaderPictureScale'; FScaleLabel.Parent:=Footer;
  FScaleLabel.Align:=alLeft; FScaleLabel.Left:=MaxInt; FScaleLabel.Alignment:=taCenter;
  FScaleLabel.Layout:=tlCenter; FScaleLabel.AutoSize:=False; FScaleLabel.Width:=MulDiv(72,CurrentPPI,96);
  CloseButton:=AddButton('ReaderPictureClose','×','Закрыть иллюстрацию (Esc)',46,0);
  CloseButton.Align:=alRight; CloseButton.OnClick:=Reader.ClosePicture;
  FViewport:=TPanel.Create(Self); FViewport.Parent:=Self; FViewport.Align:=alClient;
  FViewport.Name:='ReaderPictureViewport'; FViewport.Caption:='';
  FViewport.BevelOuter:=bvNone; FViewport.ParentColor:=True; FViewport.StyleElements:=[];
  FHorzScroll:=AddScroll('ReaderPictureHorizontalScroll',sbHorizontal);
  FVertScroll:=AddScroll('ReaderPictureVerticalScroll',sbVertical);
  FPicture:=TReaderPictureSurface.Create(Self); FPicture.Name:='ReaderPictureSurface';
  FPicture.Parent:=FViewport; FPicture.Align:=alClient; FPicture.DoubleBuffered:=True;
  FPicture.ParentColor:=True; FPicture.OnPaint:=PaintPicture;
  FPicture.ControlStyle:=FPicture.ControlStyle+[csCaptureMouse,csOpaque];
  FPicture.OnMouseDown:=PanStart; FPicture.OnMouseMove:=PanMove; FPicture.OnMouseUp:=PanEnd;
  HandleNeeded;
  FFitting:=True; ViewportResize(FViewport);
  FViewport.OnResize:=ViewportResize;
  FOwnsGraphic:=True;
end;

destructor TReaderPictureOverlay.Destroy;
begin
  if FOwnsGraphic then FGraphic.Free;
  inherited;
end;

procedure TReaderPictureOverlay.SetZoom(Percent: Integer);
var Width, Height, CenterX, CenterY: Integer;
  Bounds: TRect;
  ShowHorizontal, ShowVertical: Boolean;
begin
  if FResizing then Exit;
  FResizing:=True;
  try
    FScale:=EnsureRange(Percent,1,FMaximum);
    Width:=Max(1,MulDiv(FGraphic.Width,FScale,100));
    Height:=Max(1,MulDiv(FGraphic.Height,FScale,100));
    Bounds:=PictureBounds;
    CenterX:=0; CenterY:=0;
    if not FFitting and (FScaledSize.X>0) then
    begin
      CenterX:=MulDiv(FPicture.ClientWidth div 2-Bounds.Left,Width,FScaledSize.X);
      CenterY:=MulDiv(FPicture.ClientHeight div 2-Bounds.Top,Height,FScaledSize.Y);
    end;
    ShowHorizontal:=Width>FViewport.ClientWidth;
    ShowVertical:=Height>FViewport.ClientHeight-Ord(ShowHorizontal)*FHorzScroll.Height;
    ShowHorizontal:=Width>FViewport.ClientWidth-Ord(ShowVertical)*FVertScroll.Width;
    FViewport.DisableAlign;
    try
      FHorzScroll.Visible:=ShowHorizontal; FVertScroll.Visible:=ShowVertical;
    finally FViewport.EnableAlign; end;
    FScaledSize:=Point(Width,Height);
    FHorzScroll.LargeChange:=EnsureRange(FPicture.ClientWidth,1,High(SmallInt));
    FVertScroll.LargeChange:=EnsureRange(FPicture.ClientHeight,1,High(SmallInt));
    FHorzScroll.SetParams(CenterX-FPicture.ClientWidth div 2,0,Max(0,Width-FPicture.ClientWidth));
    FVertScroll.SetParams(CenterY-FPicture.ClientHeight div 2,0,Max(0,Height-FPicture.ClientHeight));
    FScaleLabel.Caption:=IntToStr(FScale)+'%';
    FSmaller.Enabled:=FScale>1; FLarger.Enabled:=FScale<FMaximum;
    if ShowHorizontal or ShowVertical then FPicture.Cursor:=crSizeAll
    else FPicture.Cursor:=crDefault;
    FPicture.Invalidate;
  finally FResizing:=False; end;
end;

procedure TReaderPictureOverlay.ViewportResize(Sender: TObject);
begin
  if FFitting then
    SetZoom(Min(100,Min((FViewport.Width-16)*100 div FGraphic.Width,
      (FViewport.Height-16)*100 div FGraphic.Height)))
  else SetZoom(FScale);
end;

function TReaderPictureOverlay.PictureBounds: TRect;
var X,Y: Integer;
begin
  X:=Max(0,(FPicture.ClientWidth-FScaledSize.X) div 2)-FHorzScroll.Position;
  Y:=Max(0,(FPicture.ClientHeight-FScaledSize.Y) div 2)-FVertScroll.Position;
  Result:=Rect(X,Y,X+FScaledSize.X,Y+FScaledSize.Y);
end;

procedure TReaderPictureOverlay.ScrollPicture(Sender: TObject);
begin
  // Scroll coordinates change while the paint surface stays in place.
  // Repaint from the original so Windows cannot scroll an earlier frame.
  if not FResizing then FPicture.Invalidate;
end;

procedure TReaderPictureOverlay.PaintPicture(Sender: TObject);
var Bounds: TRect;
begin
  FPicture.Canvas.Brush.Color:=Color;
  FPicture.Canvas.FillRect(FPicture.ClientRect);
  Bounds:=PictureBounds;
  if Bounds.IsEmpty then Exit;
  FPicture.Canvas.Brush.Color:=clWhite;
  FPicture.Canvas.FillRect(Bounds);
  DrawSmoothBookImage(FPicture.Canvas,Bounds,FGraphic);
end;

procedure TReaderPictureOverlay.ChangeZoom(Sender: TObject);
begin
  FFitting:=TButton(Sender).Tag=0;
  if FFitting then ViewportResize(FViewport)
  else if Sender=FLarger then SetZoom(Max(FScale+1,MulDiv(FScale,5,4)))
  else SetZoom(Min(FScale-1,MulDiv(FScale,4,5)));
end;

function TReaderPictureOverlay.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if (ssShift in Shift) or not FVertScroll.Visible then
    FHorzScroll.Position:=FHorzScroll.Position-MulDiv(WheelDelta,54,WHEEL_DELTA)
  else FVertScroll.Position:=FVertScroll.Position-MulDiv(WheelDelta,54,WHEEL_DELTA);
  Result:=True;
end;

procedure TReaderPictureOverlay.PanStart(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  if (Button<>mbLeft) or (FPicture.Cursor<>crSizeAll) then Exit;
  FDragging:=True; FDragPosition:=Point(X,Y);
  FDragScroll:=Point(FHorzScroll.Position,FVertScroll.Position);
end;

procedure TReaderPictureOverlay.PanMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
begin
  if not FDragging then Exit;
  if not (ssLeft in Shift) then begin FDragging:=False; Exit; end;
  FHorzScroll.Position:=FDragScroll.X+FDragPosition.X-X;
  FVertScroll.Position:=FDragScroll.Y+FDragPosition.Y-Y;
end;

procedure TReaderPictureOverlay.PanEnd(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  if Button=mbLeft then FDragging:=False;
end;

function TReaderPictureOverlay.ZoomKey(Key: Word): Boolean;
begin
  Result:=True;
  case Key of
    VK_ADD,VK_OEM_PLUS: if FLarger.Enabled then ChangeZoom(FLarger);
    VK_SUBTRACT,VK_OEM_MINUS: if FSmaller.Enabled then ChangeZoom(FSmaller);
  else Result:=False;
  end;
end;

procedure TReaderPictureOverlay.PictureKey(var Key: Word);
begin
  if ZoomKey(Key) then begin Key:=0; Exit; end;
  case Key of
    Ord('0'),VK_NUMPAD0: ChangeZoom(FReset);
    VK_UP: FVertScroll.Position:=FVertScroll.Position-32;
    VK_DOWN: FVertScroll.Position:=FVertScroll.Position+32;
    VK_LEFT: FHorzScroll.Position:=FHorzScroll.Position-32;
    VK_RIGHT: FHorzScroll.Position:=FHorzScroll.Position+32;
  else Exit;
  end;
  Key:=0;
end;

procedure TfrmBuiltinReader.ShowPicture(Index: Integer);
var Graphic: TGraphic;
begin
  if FClosing or not Assigned(FDocument) then Exit;
  Graphic:=nil;
  try
    try
      Graphic:=FDocument.OpenPictureGraphic(Index);
      if not Assigned(Graphic) or (Graphic.Width<=0) or (Graphic.Height<=0) then
        raise EInvalidGraphic.Create('Изображение недоступно.');
      ClosePicture(nil);
      Application.CancelHint;
      FPictureOverlay:=TReaderPictureOverlay.Create(Self,Graphic);
      Graphic:=nil;
      FPictureOverlay.BringToFront;
      FPictureOverlay.SetFocus;
    except
      on E: Exception do
      begin
        FStatus.Caption:='Не удалось открыть иллюстрацию. '+E.Message;
        LogDiagnosticError('reader-picture',E,ExtractFileExt(FFileName));
      end;
    end;
  finally Graphic.Free; end;
end;

procedure TfrmBuiltinReader.ClosePicture(Sender: TObject);
begin
  if not Assigned(FPictureOverlay) then Exit;
  FreeAndNil(FPictureOverlay);
  if not FClosing and FSurface.CanFocus then FSurface.SetFocus;
end;

function TfrmBuiltinReader.TextLinkTargetAt(X,Y: Integer): Integer;
var Index, Candidate, Target: Integer;
begin
  Result:=-1;
  if not FReady or not Assigned(FDocument) or Assigned(FPDF) or FInspect then Exit;
  if not FDocument.HasLinks then Exit;
  Index:=PictureAt(X,Y);
  if (Index>=0) and FDocument.LinkTargetAt(FPicturePositions[Index],Target) then Exit(Target);
  Index:=TextCharacterAt(X,Y);
  if Index<0 then Exit;
  // RichEdit returns the nearest character even in a margin or a blank line.
  // Its nearest insertion position may be after the glyph under the pointer.
  // Check both sides, but require the point to be on actual painted link text.
  for var Offset in [0,1] do
  begin
    if Index<Offset then Continue;
    Candidate:=ReaderCharacterStart(FRichEdit,Index-Offset);
    if not FDocument.LinkTargetAt(Candidate,Target) then Continue;
    for var Box in TextSelectionRectangles(Candidate,Candidate+1) do
      if PtInRect(AnnotationRectangle(Box),Point(X,Y)) then Exit(Target);
  end;
end;

function TfrmBuiltinReader.FootnoteHintAt(const Cursor: TPoint; out Bounds: TRect): string;
const MaxHintCharacters = 800;
var Index, Candidate, Start, Count: Integer; Note: string;
begin
  Result:='';
  if not Assigned(FDocument) or not FDocument.HasFootnotes or FInspect then Exit;
  Index:=TextCharacterAt(Cursor.X,Cursor.Y);
  for var Offset in [0,1] do
  begin
    if Index<Offset then Exit;
    Candidate:=ReaderCharacterStart(FRichEdit,Index-Offset);
    Note:=FDocument.FootnoteAt(Candidate,Start,Count);
    if Note='' then Continue;
    for var Box in TextSelectionRectangles(Start,Start+Count) do
    begin
      Bounds:=AnnotationRectangle(Box);
      if not PtInRect(Bounds,Cursor) then Continue;
      Result:=Note.Trim;
      if Length(Result)>MaxHintCharacters then
      begin
        SetLength(Result,MaxHintCharacters);
        if (Result[MaxHintCharacters]>=#$D800) and (Result[MaxHintCharacters]<=#$DBFF) then
          SetLength(Result,MaxHintCharacters-1);
        Result:=Result+'…';
      end;
      Exit;
    end;
  end;
end;

procedure TfrmBuiltinReader.SelectWordAt(X,Y: Integer);
var Index, Candidate, Next, Start, Count: Integer;
begin
  if not FReady or not FSelectionEnabled then Exit;
  if Assigned(FPDF) then
  begin
    FPDFSelectionAnchor:=-1; FPDFSelectionEnd:=-1; FPDFSelectionRects:=nil;
    Index:=PDFCharacterAt(X,Y);
    if (Index>=0) and FPDF.TextWordRange(FPDFSelectionPage,Index,Start,Count) then
    begin FPDFSelectionAnchor:=Start; SelectPDFCharacter(Start+Count-1); end;
    FSurface.Invalidate; Exit;
  end;
  FTextSelectionStart:=-1; FTextSelectionEnd:=-1; FTextSelectionRects:=nil;
  Index:=TextCharacterAt(X,Y); if Index<0 then begin FSurface.Invalidate; Exit; end;
  // Hit testing returns a nearest caret even in a margin. Only select when
  // the pointer is on painted text, checking both sides of that caret.
  for var Offset in [0,1] do
  begin
    if Index<Offset then Continue;
    Candidate:=ReaderCharacterStart(FRichEdit,Index-Offset); if Candidate>=FNext then Continue;
    Next:=ReaderCharacterStart(FRichEdit,Candidate+1); if Next<=Candidate then Next:=Candidate+2;
    for var Box in TextSelectionRectangles(Candidate,Next) do
      if PtInRect(AnnotationRectangle(Box),Point(X,Y)) then
      begin
        if ReaderWordRange(FRichEdit,Candidate,Start,Count) then
          SelectText(Max(CurrentPosition,Start),Min(FNext,Start+Count)-Max(CurrentPosition,Start));
        FSurface.Invalidate; Exit;
      end;
  end;
  FSurface.Invalidate;
end;

procedure TfrmBuiltinReader.UpdateTextSelection(X,Y: Integer);
var Index: Integer;
begin
  Index:=TextCharacterAt(X,Y); if (Index<0) or (FTextSelectionStart<0) then Exit;
  FTextSelectionEnd:=Index; FTextSelectionRects:=TextSelectionRectangles(FTextSelectionStart,FTextSelectionEnd);
  FSurface.Invalidate;
end;

function TfrmBuiltinReader.SelectedText: string;
begin
  if Assigned(FPDF) then Exit(PDFSelectedText);
  Result:='';
  if (FTextSelectionStart<CurrentPosition) or (FTextSelectionStart>FNext) or (FTextSelectionEnd<0) then Exit;
  Result:=ReaderTextRange(FRichEdit,Min(FTextSelectionStart,FTextSelectionEnd),Abs(FTextSelectionEnd-FTextSelectionStart));
  Result:=Result.Replace(#$FFFC,'').Replace(#13#10,#10).Replace(#13,#10).Replace(#10,#13#10);
end;

procedure TfrmBuiltinReader.PaintSelection(Canvas: TCanvas; const Boxes: TArray<TRect>);
var Box, Clip: TRect; Blend: TBlendFunction;
begin
  if Length(Boxes)=0 then Exit;
  FSelectionTint.Canvas.Brush.Color:=RGB(75,135,210); FSelectionTint.Canvas.FillRect(Rect(0,0,1,1));
  FillChar(Blend,SizeOf(Blend),0); Blend.BlendOp:=AC_SRC_OVER; Blend.SourceConstantAlpha:=72;
  if FNight then Blend.SourceConstantAlpha:=56;
  for Box in Boxes do
  begin
    var Positioned:=Box;
    if not Assigned(FPDF) then OffsetRect(Positioned,0,-FScrollOffset);
    if IntersectRect(Clip,Positioned,FSurface.ClientRect) and not IsRectEmpty(Clip) then
      Winapi.Windows.AlphaBlend(Canvas.Handle,Clip.Left,Clip.Top,Clip.Width,Clip.Height,
        FSelectionTint.Canvas.Handle,0,0,1,1,Blend);
  end;
end;

function TfrmBuiltinReader.PDFCharacterAt(X,Y: Integer): Integer;
var Point: TPoint;
begin
  Result:=-1;
  if not FPDFPageHasText or PageLoading or not Assigned(FPDF) then Exit;
  var Origin:=RasterOrigin;
  Point:=System.Types.Point(X-Origin.X,Y-Origin.Y);
  for var View in FPDFPageViews do
    if not View.Unreadable and PtInRect(View.Bounds,Point) then
    begin
      if FPDFSelecting and (FPDFSelectionAnchor>=0) and (FPDFSelectionPage<>View.Page) then Exit;
      FPDFSelectionPage:=View.Page;
      Result:=FPDF.TextCharacterAt(View.Page,(Point.X-View.Bounds.Left)*View.Size.X/View.Bounds.Width,
        View.Size.Y-(Point.Y-View.Bounds.Top)*View.Size.Y/View.Bounds.Height,
        4*View.Size.X/View.Bounds.Width,4*View.Size.Y/View.Bounds.Height);
      Exit;
    end;
end;

procedure TfrmBuiltinReader.SelectPDFCharacter(Index: Integer);
var Start,Count: Integer;
begin
  if (Index<0) or (FPDFSelectionAnchor<0) then Exit;
  FPDFSelectionEnd:=Index; Start:=Min(Index,FPDFSelectionAnchor); Count:=Abs(Index-FPDFSelectionAnchor)+1;
  FPDFSelectionRects:=FPDF.TextRectangles(FPDFSelectionPage,Start,Count); FSurface.Invalidate;
end;

procedure TfrmBuiltinReader.SelectText(Start, Count: Integer);
begin
  if Assigned(FPDF) then begin SelectPDFText(Start,Count); Exit; end;
  if not FReady or not FSelectionEnabled then Exit;
  FTextSelectionStart:=EnsureRange(Start,CurrentPosition,FNext);
  FTextSelectionEnd:=Min(FNext,FTextSelectionStart+Min(Max(0,Count),FNext-FTextSelectionStart));
  PreparePageSelection; FTextSelectionRects:=TextSelectionRectangles(FTextSelectionStart,FTextSelectionEnd);
  FSurface.Invalidate;
end;

procedure TfrmBuiltinReader.SelectPDFText(Start, Count: Integer);
begin
  if not FPDFPageHasText or FUnreadablePages.ContainsKey(FPage) or (Start<0) or (Count<=0) then Exit;
  FPDFSelectionPage:=FPage; FPDFSelectionAnchor:=Start; SelectPDFCharacter(Start+Count-1);
end;

function TfrmBuiltinReader.PDFSelectedText: string;
begin
  Result:='';
  if not FPDFPageHasText or (FPDFSelectionAnchor<0) or (FPDFSelectionEnd<0) then Exit;
  Result:=FPDF.TextRange(FPDFSelectionPage,Min(FPDFSelectionAnchor,FPDFSelectionEnd),Abs(FPDFSelectionAnchor-FPDFSelectionEnd)+1);
end;

function TfrmBuiltinReader.PageText: string;
var Clip: TRect;
begin
  Result:=''; if not FReady then Exit;
  if Assigned(FPDF) then
  begin
    if FPDFPageHasText and not PageLoading then
      for var View in FPDFPageViews do
      begin
        if View.Unreadable then Continue;
        if ContinuousReading and
          not IntersectRect(Clip,AnnotationRectangle(View.Bounds),FSurface.ClientRect) then Continue;
        if Result<>'' then Result:=Result+#13#10+#13#10;
        Result:=Result+FPDF.TextRange(View.Page,0,MaxInt);
      end;
  end
  else
  begin
    var Start:=VisibleReadingPosition;
    Result:=ReaderTextRange(FRichEdit,Start,Max(0,VisibleTextEnd-Start));
    if VisibleFootnotes<>'' then Result:=Result+#13#10+#13#10+VisibleFootnotes;
  end;
  Result:=Result.Replace(#$FFFC,'').Replace(#13#10,#10).Replace(#13,#10).Replace(#10,#13#10).Trim;
end;

function TfrmBuiltinReader.AllBookText: string;
begin
  Result:=''; if not FReady then Exit;
  if Assigned(FPDF) then Exit(PageText);
  Result:=BookText.Replace(#$FFFC,'').Replace(#13#10,#10).Replace(#13,#10).Replace(#10,#13#10).Trim;
  if Assigned(FDocument) then
  begin
    var Notes:=FDocument.FootnotesForRange(0,FLength,0,True);
    if Notes<>'' then Result:=Result+#13#10+#13#10+Notes;
  end;
end;

function TfrmBuiltinReader.AddTextEncodingMenu(Parent: TMenuItem): TMenuItem;
const Captions: array[TReaderTextEncoding] of string = ('Автоматически','UTF-8',
  'Windows-1251 (кириллица)','CP866 (DOS)','KOI8-R','UTF-16 LE','UTF-16 BE','Windows-1252 (западноевропейская)');
var Encoding: TReaderTextEncoding; Item: TMenuItem;
begin
  Result:=TMenuItem.Create(Parent);
  Result.Caption:='Кодировка текста';
  Result.Visible:=ReaderSupportsTextEncoding(FFileName);
  Result.OnClick:=EncodingMenuOpened;
  Parent.Add(Result);
  for Encoding:=Low(TReaderTextEncoding) to High(TReaderTextEncoding) do
  begin
    Item:=TMenuItem.Create(Result); Item.Caption:=Captions[Encoding]; Item.Tag:=Ord(Encoding);
    Item.RadioItem:=True; Item.GroupIndex:=1; Item.OnClick:=TextEncodingClick;
    Result.Add(Item);
  end;
  EncodingMenuOpened(Result);
end;

procedure TfrmBuiltinReader.EncodingMenuOpened(Sender: TObject);
var Menu: TMenuItem; I: Integer;
begin
  Menu:=TMenuItem(Sender);
  for I:=0 to Menu.Count-1 do
  begin
    Menu.Items[I].Checked:=Menu.Items[I].Tag=Ord(FTextEncoding);
    Menu.Items[I].Enabled:=FLoadFinished;
  end;
end;

procedure TfrmBuiltinReader.TextEncodingClick(Sender: TObject);
var Encoding: TReaderTextEncoding;
begin
  if FClosing or not FLoadFinished or not ReaderSupportsTextEncoding(FFileName) then Exit;
  Encoding:=TReaderTextEncoding(TMenuItem(Sender).Tag);
  if (Encoding=FTextEncoding) and FReady then Exit;
  FChangingEncoding:=True;
  FStatus.Caption:='Применяется кодировка текста…';
  StartTextLoad(Encoding);
end;

procedure TfrmBuiltinReader.SaveTextEncoding;
var Ini: TMemIniFile; Section: string;
begin
  if FSettingsFile='' then Exit;
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Section:='Book.'+FIdentity;
    if FTextEncoding=rteAutomatic then Ini.DeleteKey(Section,'TextEncoding')
    else Ini.WriteInteger(Section,'TextEncoding',Ord(FTextEncoding));
    Ini.WriteInteger(Section,'Position',CurrentPosition);
    SaveMemIniFileAtomically(Ini);
  finally Ini.Free; end;
end;

function ReaderAnnotationMenuTitle(const Note: TReaderAnnotation): string;
begin
  Result:=ReaderAnnotationDisplayTitle(Note);
  if Result='—' then Result:=Copy(Note.Text.Replace(#13,' ').Replace(#10,' '),1,72);
  if Result='' then Result:='Заметка к странице';
  Result:=Result.Replace('&','&&');
end;

procedure TfrmBuiltinReader.SurfaceContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var Item: TMenuItem;
begin
  FCopyDeleteNoteItem.Clear;
  FAnnotationMenuNotes:=AnnotationsAtPoint(MousePos.X,MousePos.Y);
  FCopyDeleteNoteItem.Visible:=Length(FAnnotationMenuNotes)>0;
  FCopyDeleteNoteItem.Caption:='Удалить заметку…';
  FCopyDeleteNoteItem.OnClick:=DeleteAnnotationMenuClick;
  if Length(FAnnotationMenuNotes)>1 then
  begin
    FCopyDeleteNoteItem.Caption:='Удалить заметку';
    FCopyDeleteNoteItem.OnClick:=nil;
    for var I:=0 to High(FAnnotationMenuNotes) do
    begin
      Item:=TMenuItem.Create(FCopyMenu); Item.Caption:=ReaderAnnotationMenuTitle(FAnnotationMenuNotes[I]);
      Item.Tag:=I; Item.OnClick:=DeleteAnnotationMenuClick; FCopyDeleteNoteItem.Add(Item);
    end;
  end;
end;

procedure TfrmBuiltinReader.CopyMenuPopup(Sender: TObject);
begin
  FShowInterfaceItem.Visible:=FInterfaceHidden;
  FNavigationKeysItem.Visible:=not Assigned(Menu) and not Assigned(FInterfaceMenu);
  FOriginalRasterItem.Visible:=DesiredRasterWidth<>0;
  FOriginalRasterItem.Checked:=FOriginalRasterScale;
  if FFullScreen then FFullScreenItem.Caption:='Выйти из полноэкранного режима'
  else FFullScreenItem.Caption:='На весь экран';
  if FEncodingMenu.Visible then EncodingMenuOpened(FEncodingMenu);
  FCopyItem.Visible:=True; FCopyItem.Enabled:=SelectedText<>'';
  FDictionaryItem.Enabled:=ReaderLookupText(SelectedText)<>'';
  FWebLookupItem.Enabled:=FDictionaryItem.Enabled;
  FGoogleItem.Enabled:=FWebLookupItem.Enabled; FYandexItem.Enabled:=FWebLookupItem.Enabled;
  FDictionaryItem.Hint:='Выделите слово или короткую фразу — до 512 знаков.';
  FWebLookupItem.Hint:=FDictionaryItem.Hint;
  FCopyPageItem.Enabled:=PageText<>'';
  FCopyAllItem.Visible:=not Assigned(FPDF); FCopyAllItem.Enabled:=FReady and (FLength>0);
  FCopyViewItem.Enabled:=FCopyPageItem.Enabled;
end;

function TfrmBuiltinReader.OpenLookupTarget(const Target, Parameters, WorkingDirectory: string): Boolean;
begin
  Result:=NativeInt(ShellExecute(Handle,'open',PChar(Target),PChar(Parameters),PChar(WorkingDirectory),SW_SHOWNORMAL))>32;
  if not Result then FStatus.Caption:='Не удалось открыть программу или браузер. Проверьте настройки.';
end;

function TfrmBuiltinReader.ChooseDictionaryExecutable: Boolean;
var Dialog: TFileOpenDialog;
begin
  Result:=False; Dialog:=TFileOpenDialog.Create(Self);
  try
    Dialog.Title:='Выберите программу GoldenDict или GoldenDict-ng';
    Dialog.Options:=Dialog.Options+[fdoFileMustExist,fdoPathMustExist];
    with Dialog.FileTypes.Add do begin DisplayName:='Программа словаря'; FileMask:='*.exe'; end;
    Dialog.FileName:=FDictionaryExecutable;
    if not Dialog.Execute(Handle) then Exit;
    if not FileExists(Dialog.FileName) then Exit;
    FDictionaryExecutable:=TPath.GetFullPath(Dialog.FileName); SaveSettings; Result:=True;
  finally Dialog.Free; end;
end;

procedure TfrmBuiltinReader.ConfigureDictionaryClick(Sender: TObject);
begin
  if ChooseDictionaryExecutable then FStatus.Caption:='Словарь выбран: '+ExtractFileName(FDictionaryExecutable);
end;

procedure TfrmBuiltinReader.DictionaryLookupClick(Sender: TObject);
var App, URL: string;
begin
  URL:=ReaderLookupURL(SelectedText,rltDictionary); if URL='' then Exit;
  App:=FindReaderDictionary(FDictionaryExecutable);
  if App='' then
  begin
    if not ChooseDictionaryExecutable then Exit;
    App:=FDictionaryExecutable;
  end;
  OpenLookupTarget(App,QuoteCommandLineArgument(URL),ExtractFileDir(App));
end;

procedure TfrmBuiltinReader.WebLookupClick(Sender: TObject);
var URL: string;
begin
  if (Sender<>FGoogleItem) and (Sender<>FYandexItem) then Exit;
  URL:=ReaderLookupURL(SelectedText,TReaderLookupTarget(TMenuItem(Sender).Tag));
  if URL<>'' then OpenLookupTarget(URL,'','');
end;

procedure TfrmBuiltinReader.CopyReaderText(const Text, SuccessStatus: string);
var Attempt: Integer;
begin
  // Other applications can briefly hold the shared Windows clipboard open.
  // Bound the retry and report contention without raising a UI exception.
  for Attempt:=0 to 9 do
  begin
    try
      Clipboard.AsText:=Text; FStatus.Caption:=SuccessStatus; Exit;
    except
      on E: EClipboardException do
        if Attempt<9 then Sleep(20);
    end;
  end;
  FStatus.Caption:='Буфер обмена занят. Повторите копирование.';
end;

procedure TfrmBuiltinReader.CopyTextClick(Sender: TObject);
var Text: string;
begin
  Text:=SelectedText; if Text='' then Text:=PageText;
  if Text='' then Exit;
  CopyReaderText(Text,'Текст скопирован');
end;

procedure TfrmBuiltinReader.CopyPageClick(Sender: TObject);
var Text: string;
begin
  Text:=PageText; if Text='' then Exit;
  CopyReaderText(Text,'Текст страницы скопирован');
end;

procedure TfrmBuiltinReader.CopyAllClick(Sender: TObject);
var Text: string;
begin
  if not FReady then Exit; Text:=AllBookText; if Text='' then Exit;
  CopyReaderText(Text,'Текст книги скопирован');
end;

procedure TfrmBuiltinReader.CopyViewClick(Sender: TObject);
var Dialog: TForm; Memo: TRichEdit; Tip: TLabel; CloseButton, NoteButton: TButton; Footer: TPanel; Text, Quote: string;
begin
  Text:=PageText; if Text='' then Exit;
  Dialog:=TForm.CreateNew(Self);
  try
    Dialog.Caption:='Текст страницы — выделение и копирование'; Dialog.Position:=poOwnerFormCenter;
    Dialog.SetBounds(0,0,720,540); Dialog.Constraints.MinWidth:=400; Dialog.Constraints.MinHeight:=300;
    Tip:=TLabel.Create(Dialog); Tip.Parent:=Dialog; Tip.Align:=alTop; Tip.Height:=30;
    Tip.Caption:='Выделите фрагмент мышью и нажмите Ctrl+C. Ctrl+A — выделить всю страницу.';
    Memo:=TRichEdit.Create(Dialog); Memo.PlainText:=True; Memo.Parent:=Dialog; Memo.Align:=alClient; Memo.ReadOnly:=True;
    Memo.ScrollBars:=ssVertical; Memo.WordWrap:=True; Memo.Font.Name:=FFontName; Memo.Font.Size:=FFontSize;
    Memo.Color:=ThemeBackground; Memo.Font.Color:=ThemeText; Memo.Text:=Text;
    Footer:=TPanel.Create(Dialog); Footer.Parent:=Dialog; Footer.Align:=alBottom; Footer.Height:=36; Footer.BevelOuter:=bvNone;
    NoteButton:=TReaderPaletteButton.Create(Dialog); NoteButton.Parent:=Footer; NoteButton.Align:=alLeft; NoteButton.Width:=250;
    NoteButton.Caption:='Заметка с выделенной цитатой…'; NoteButton.OnClick:=QuoteNoteClick;
    CloseButton:=TReaderPaletteButton.Create(Dialog); CloseButton.Parent:=Footer; CloseButton.Align:=alRight; CloseButton.Width:=120;
    CloseButton.Height:=32; CloseButton.Caption:='Закрыть'; CloseButton.ModalResult:=mrOk; CloseButton.Cancel:=True;
    Dialog.ActiveControl:=Memo; ApplyWindowPalette(Dialog);
    Memo.Color:=ThemeBackground; Memo.Font.Color:=ThemeText;
    ApplyReaderFallbackFonts(Memo,Memo.Text,FFontName);
    if Dialog.ShowModal=mrYes then begin Quote:=Memo.SelText; AddNote(Quote); end;
  finally Dialog.Free; end;
end;

function TfrmBuiltinReader.CanPrint: Boolean;
begin
  Result:=FReady and not FClosing and not FPrinting and Assigned(FPDF) and (FPDF.PageCount>0);
end;

procedure TfrmBuiltinReader.PrintBook;
var Dialog: TPrintDialog; Document, CopyForPrint: TReaderPDF; First, Last, Page: Integer;
  Area: TRect; SavedCursor: TCursor; COMStatus: HResult; ReleaseCOM, WasEnabled: Boolean;
begin
  if not CanPrint then Exit;
  if Printer.Printers.Count=0 then raise EPrinter.Create('В Windows нет установленных принтеров.');
  First:=0; Last:=FPDF.PageCount-1;
  Dialog:=TPrintDialog.Create(Self);
  try
    Dialog.Options:=[poPageNums,poDisablePrintToFile];
    Dialog.MinPage:=1; Dialog.MaxPage:=Min(FPDF.PageCount,High(Word));
    Dialog.FromPage:=Min(FPage+1,Dialog.MaxPage); Dialog.ToPage:=Dialog.FromPage;
    if not Dialog.Execute(Handle) then Exit;
    if Dialog.PrintRange=prPageNums then
    begin
      First:=Dialog.FromPage-1; Last:=Dialog.ToPage-1;
      if (First<0) or (Last<First) or (Last>=FPDF.PageCount) then
        raise ERangeError.Create('Укажите допустимый диапазон страниц.');
    end;
  finally Dialog.Free; end;

  Document:=FPDF; CopyForPrint:=nil; SavedCursor:=Screen.Cursor; ReleaseCOM:=False;
  WasEnabled:=Enabled; FPrinting:=True;
  Screen.Cursor:=crHourGlass;
  try
    // The VCL printer's abort callback pumps messages during spooling.
    Enabled:=False;
    // The background page loader can keep using the open book's raster decoder.
    if FPDF is TReaderRaster then
    begin
      COMStatus:=CoInitializeEx(nil,COINIT_APARTMENTTHREADED);
      if Failed(COMStatus) and (COMStatus<>RPC_E_CHANGED_MODE) then
        raise EInvalidOperation.Create('Не удалось подготовить декодер изображений для печати.');
      ReleaseCOM:=Succeeded(COMStatus);
      CopyForPrint:=TReaderRaster.Create(FFileName,600,False,True);
      Document:=CopyForPrint;
    end;
    Printer.Title:=FBookTitle;
    Printer.BeginDoc;
    try
      Area:=Rect(0,0,Printer.PageWidth,Printer.PageHeight);
      for Page:=First to Last do
      begin
        if Page>First then Printer.NewPage;
        Document.PrintPage(Page,Printer.Canvas.Handle,Area);
      end;
      Printer.EndDoc;
    except
      if Printer.Printing then Printer.Abort;
      raise;
    end;
  finally
    CopyForPrint.Free;
    if ReleaseCOM then CoUninitialize;
    Screen.Cursor:=SavedCursor;
    FPrinting:=False;
    Enabled:=WasEnabled;
  end;
end;

procedure TfrmBuiltinReader.NextClick(Sender: TObject); begin NextPage; end;
procedure TfrmBuiltinReader.PreviousClick(Sender: TObject); begin PreviousPage; end;
procedure TfrmBuiltinReader.BiggerClick(Sender: TObject); begin ChangeSize(1); end;
procedure TfrmBuiltinReader.SmallerClick(Sender: TObject); begin ChangeSize(-1); end;
procedure TfrmBuiltinReader.ToggleNight;
begin if FNight then SetTheme(0) else SetTheme(5); end;
procedure TfrmBuiltinReader.NightClick(Sender: TObject); begin ToggleNight; end;

function TfrmBuiltinReader.ThemeBackground: TColor;
begin
  Result:=FThemeBackgrounds[FTheme];
  if Result=clDefault then Result:=ReaderThemeBackground(IfThen(FTheme=ReaderCustomThemeIndex,0,FTheme));
end;

function TfrmBuiltinReader.ThemeText: TColor;
begin
  Result:=FThemeTexts[FTheme];
  if Result=clDefault then
  begin
    Result:=ReaderThemeText(IfThen(FTheme=ReaderCustomThemeIndex,0,FTheme));
    if FThemeBackgrounds[FTheme]<>clDefault then
      Result:=ReadableReaderColor(Result,ThemeBackground);
  end;
end;

function TfrmBuiltinReader.HasCustomThemeColors: Boolean;
begin Result:=(FThemeBackgrounds[FTheme]<>clDefault) or (FThemeTexts[FTheme]<>clDefault); end;

function TfrmBuiltinReader.ThemeUsesNightColors: Boolean;
begin
  if FTheme=ReaderCustomThemeIndex then
    Exit(ReaderColorContrast(clWhite,ThemeBackground)>=ReaderColorContrast(clBlack,ThemeBackground));
  Result:=FTheme>=ReaderFirstNightThemeIndex;
end;

procedure TfrmBuiltinReader.SetThemeColors(Background, Foreground: TColor);
begin
  Background:=NormalizeReaderThemeColor(Background);
  Foreground:=NormalizeReaderThemeColor(Foreground);
  if (FThemeBackgrounds[FTheme]=Background) and (FThemeTexts[FTheme]=Foreground) then Exit;
  if FThemeBackgrounds[FTheme]<>Background then
  begin
    FThemeBackgrounds[FTheme]:=Background;
    Include(FChangedThemeColors[FTheme],rtcBackground);
  end;
  if FThemeTexts[FTheme]<>Foreground then
  begin
    FThemeTexts[FTheme]:=Foreground;
    Include(FChangedThemeColors[FTheme],rtcText);
  end;
  FNight:=ThemeUsesNightColors;
  RefreshWindowTheme;
  FTypographyDirty:=True;
  InvalidateLayout;
end;

procedure TfrmBuiltinReader.SetTheme(Index: Integer);
begin
  Index:=EnsureRange(Index,0,ReaderCustomThemeIndex);
  if Index=FTheme then begin RefreshWindowTheme; Exit; end;
  FTheme:=Index; FThemes.ItemIndex:=Index; FNight:=ThemeUsesNightColors;
  RefreshWindowTheme; FTypographyDirty:=True; InvalidateLayout;
end;

function TfrmBuiltinReader.CreateStartPage(const SettingsFile: string): TPanel;
begin
  FSettingsFile:=SettingsFile;
  RestoreSettings;
  DisableAlign;
  try
    FTop.Hide; FBottom.Hide; FSurface.Hide;
    FStartPage:=TPanel.Create(Self);
    FStartPage.Name:='ReaderStartPage';
    FStartPage.Parent:=Self;
    FStartPage.BevelOuter:=bvNone;
    FStartPage.Align:=alClient;
    Result:=FStartPage;
  finally EnableAlign; end;
end;

procedure TfrmBuiltinReader.RemoveStartPage;
begin
  DisableAlign;
  try
    FreeAndNil(FStartPage);
    FSurface.Show; FTop.Show;
    UpdateHiddenChrome;
  finally EnableAlign; end;
end;

procedure TfrmBuiltinReader.RecentBookDetails(var Title, Author, Cover: string);
begin
  if not Assigned(FDocument) then Exit;
  if (Trim(FDocument.Title)<>'') and not SameText(FDocument.Title,ExtractFileName(FFileName)) then
    Title:=FDocument.Title;
  if FDocument.Author<>'' then Author:=FDocument.Author;
  Cover:=FDocument.RecentCover;
end;

procedure TfrmBuiltinReader.RefreshWindowTheme;
begin
  ApplyWindowPalette(Self);
end;

procedure TfrmBuiltinReader.ApplyWindowPalette(Form: TCustomForm);
begin
  ApplyReaderPalette(Form,ThemeBackground,ThemeText,
    ReaderColorContrast(clWhite,ThemeBackground)>=ReaderColorContrast(clBlack,ThemeBackground));
end;

procedure TfrmBuiltinReader.ThemeClick(Sender: TObject);
begin SetTheme(FThemes.ItemIndex); FSurface.SetFocus; end;

procedure TfrmBuiltinReader.ClampPan;
var Size: TPoint;
begin
  SyncRasterPanBar;
  Size:=PageRasterSize;
  if Size.X<=FSurface.ClientWidth then FPan.X:=(FSurface.ClientWidth-Size.X) div 2
  else FPan.X:=EnsureRange(FPan.X,FSurface.ClientWidth-Size.X,0);
  if ContinuousReading then FPan.Y:=0
  else if Size.Y<=FSurface.ClientHeight then FPan.Y:=(FSurface.ClientHeight-Size.Y) div 2
  else FPan.Y:=EnsureRange(FPan.Y,-RasterScrollLimit,0);
end;

procedure TfrmBuiltinReader.SyncRasterPanBar;
var ShowVertical, ShowHorizontal: Boolean; AvailableWidth, AvailableHeight: Integer; Size: TPoint;

  procedure SetScrollRange(Bar: TScrollBar; Viewport, Extent, Position: Integer);
  var MaxValue: Integer;
  begin
    MaxValue:=Max(0,Extent-1);
    Viewport:=EnsureRange(Viewport,0,MaxValue);
    // VCL rejects a new range smaller than the previous page size.
    if Bar.PageSize>Viewport then Bar.PageSize:=Viewport;
    Bar.SetParams(EnsureRange(Position,0,MaxValue+1-Viewport),0,MaxValue);
    Bar.PageSize:=Viewport;
    Bar.SmallChange:=EnsureRange(MulDiv(30,CurrentPPI,96),1,High(SmallInt));
    Bar.LargeChange:=EnsureRange(Viewport-Bar.SmallChange,1,High(SmallInt));
  end;

begin
  if not Assigned(FRasterHorizontalPanBar) then Exit;
  ShowVertical:=False; ShowHorizontal:=False;
  Size:=PageRasterSize;
  if FReady and Assigned(FPDF) and not FInspect then
  begin
    AvailableWidth:=FSurface.ClientWidth;
    AvailableHeight:=FSurface.ClientHeight;
    if FRasterPanBar.Visible then Inc(AvailableWidth,FRasterPanBar.Width);
    if FRasterHorizontalPanBar.Visible then Inc(AvailableHeight,FRasterHorizontalPanBar.Height);
    ShowHorizontal:=Size.X>AvailableWidth;
    if ShowHorizontal then Dec(AvailableHeight,FRasterHorizontalPanBar.Height);
    ShowVertical:=not ContinuousReading and (Size.Y>AvailableHeight);
    if ShowVertical then ShowHorizontal:=Size.X>AvailableWidth-FRasterPanBar.Width;
  end;
  if (FRasterPanBar.Visible<>ShowVertical) or (FRasterHorizontalPanBar.Visible<>ShowHorizontal) then
  begin
    DisableAlign;
    try
      FRasterPanBar.Visible:=ShowVertical;
      FRasterHorizontalPanBar.Visible:=ShowHorizontal;
    finally EnableAlign; end;
  end;
  if ShowVertical then SetScrollRange(FRasterPanBar,FSurface.ClientHeight,Size.Y,-FPan.Y);
  if ShowHorizontal then SetScrollRange(FRasterHorizontalPanBar,FSurface.ClientWidth,Size.X,-FPan.X);
end;

procedure TfrmBuiltinReader.RasterPanScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
begin
  if not TScrollBar(Sender).Visible then Exit;
  if Sender=FRasterHorizontalPanBar then
  begin
    ScrollPos:=EnsureRange(ScrollPos,0,Max(0,PageRasterSize.X-FSurface.ClientWidth));
    FPan.X:=-ScrollPos;
  end
  else
  begin
    ScrollPos:=EnsureRange(ScrollPos,0,RasterScrollLimit);
    FPan.Y:=-ScrollPos;
  end;
  FSurface.Invalidate;
end;

function TfrmBuiltinReader.WheelPanRaster(Pixels: Integer): Boolean;
var NextY: Integer;
begin
  Result:=False;
  if not Assigned(FPDF) or ContinuousReading or FInspect or (Pixels=0) or
    FPDFSelecting or (RasterScrollLimit=0) then Exit;
  NextY:=EnsureRange(FPan.Y+Pixels,-RasterScrollLimit,0);
  if FPan.Y=NextY then Exit;
  FPan.Y:=NextY;
  SyncRasterPanBar;
  FSurface.Invalidate;
  Result:=True;
end;

function TfrmBuiltinReader.VisibleHighlightCount: Integer;
begin Result:=FHighlighted.Count; end;

procedure TfrmBuiltinReader.ClearTextHighlights;
var Range: TPoint; Style: TCharFormat2;
begin
  FillChar(Style,SizeOf(Style),0); Style.cbSize:=SizeOf(Style);
  Style.dwMask:=CFM_BACKCOLOR or CFM_COLOR; Style.dwEffects:=CFE_AUTOBACKCOLOR;
  Style.crTextColor:=ThemeText;
  for Range in FHighlighted do
  begin
    FRichEdit.SelStart:=Range.X; FRichEdit.SelLength:=Range.Y;
    SendMessage(FRichEdit.Handle,EM_SETCHARFORMAT,SCF_SELECTION,LPARAM(@Style));
  end;
  for Range in FHighlighted do ApplyBookStyles(True,Range.X,Range.X+Range.Y);
  FRichEdit.SelLength:=0; FHighlighted.Clear;
end;

procedure TfrmBuiltinReader.HighlightTextPage;
var At, P: Integer; Style: TCharFormat2;
  procedure Mark(Start, Count: Integer);
  begin
    FRichEdit.SelStart:=Start; FRichEdit.SelLength:=Count;
    SendMessage(FRichEdit.Handle,EM_SETCHARFORMAT,SCF_SELECTION,LPARAM(@Style));
    FHighlighted.Add(Point(Start,Count));
  end;
begin
  FillChar(Style,SizeOf(Style),0); Style.cbSize:=SizeOf(Style);
  Style.dwMask:=CFM_BACKCOLOR or CFM_COLOR; Style.crBackColor:=ColorToRGB(FHighlightColor);
  Style.crTextColor:=clBlack;
  if FSearchAll.Checked then
  begin
    At:=CurrentPosition;
    while (At<FNext) and (FHighlighted.Count<1000) do
    begin
      P:=FindTextRange(FSearchQuery,At,FNext,False); if P<0 then Break;
      Mark(P,Length(FSearchQuery)); At:=P+Max(1,Length(FSearchQuery));
    end;
  end
  else if (FTextMatch>=CurrentPosition) and (FTextMatch<FNext) and (FTextMatchLength>0) then Mark(FTextMatch,FTextMatchLength);
  FRichEdit.SelLength:=0;
end;

function TfrmBuiltinReader.FindTextRange(const Query: string; Start, Finish: Integer; Backward: Boolean): Integer;
type TUnicodeFind = record Range: TCharRange; Text: PWideChar; Found: TCharRange; end;
var Search: TUnicodeFind; Flags: Cardinal;
begin
  FillChar(Search,SizeOf(Search),0); Search.Range.cpMin:=Start; Search.Range.cpMax:=Finish;
  Search.Text:=PWideChar(Query); Flags:=0;
  if not Backward then Flags:=Flags or FR_DOWN;
  if FSearchCase.Checked then Flags:=Flags or FR_MATCHCASE;
  if FSearchWord.Checked then Flags:=Flags or FR_WHOLEWORD;
  Result:=SendMessage(FRichEdit.Handle,EM_FINDTEXTEXW,Flags,LPARAM(@Search));
end;

function TfrmBuiltinReader.TextMatchPagePosition(Position: Integer): Integer;
var Index: Integer;
begin
  Result:=Position;
  if not Assigned(FDocument) or (Length(FPicturePositions)=0) then Exit;
  if TArray.BinarySearch<Integer>(FPicturePositions,Position,Index) or (Index=0) then Exit;
  Dec(Index);
  // The caption follows the native picture object in the text stream.
  if Position-FPicturePositions[Index]<=FDocument.PictureCaptionLength(Index) then
    Result:=FPicturePositions[Index];
end;

procedure TfrmBuiltinReader.ShowTextMatch(Position, Count: Integer);
var PagePosition, PageNumber, PreviousNumber, Start, Next, FirstBreak, ParagraphBreak: Integer;
  BeforeMatch: string;
begin
  FTextMatch:=Position; FTextMatchLength:=Count;
  PagePosition:=TextMatchPagePosition(Position);
  if not ContinuousReading and (PagePosition>=CurrentPosition) and (PagePosition<FNext) then
  begin RenderPage; Exit; end;
  if ContinuousReading then begin NavigateTo(PagePosition); Exit; end;

  PageNumber:=GlobalPageAt(PagePosition);
  if (PageNumber>0) and (PageNumber<=FGlobalPages.Count) then
  begin
    if PageTurnStep=2 then PageNumber:=PageNumber-Ord(not Odd(PageNumber));
    NavigateTo(FGlobalPages[PageNumber-1]);
    PreviousNumber:=PageNumber-PageTurnStep;
    if (PreviousNumber>0) and (FPage=0) and (FPages.Count=1) then
    begin FPages.Insert(0,FGlobalPages[PreviousNumber-1]); Inc(FPage); end;
    Exit;
  end;

  // The count may still be running for a long book. Start in the paragraph
  // containing the match so a backward turn cannot paint its line twice.
  if PagePosition=Position then
  begin
    Start:=Max(0,PagePosition-65536);
    BeforeMatch:=ReaderTextRange(FRichEdit,Start,PagePosition-Start);
    ParagraphBreak:=LastDelimiter(#13#10,BeforeMatch);
    if (ParagraphBreak>0) or (Start=0) then
    begin
      Inc(Start,ParagraphBreak);
      while Start<PagePosition do
      begin
        Next:=MeasureGlobalPage(Start,FirstBreak);
        if (Next<=Start) or (Next>PagePosition) then Break;
        Start:=Next;
      end;
      PagePosition:=Start;
    end;
  end;
  NavigateTo(PagePosition);
end;

function ReaderForDialog(Owner: TCustomForm): TfrmBuiltinReader;
begin
  Result:=nil;
  if Owner is TfrmBuiltinReader then Result:=TfrmBuiltinReader(Owner)
  else if Owner is TReaderSavedDialog then Result:=TReaderSavedDialog(Owner).FReader
  else if Assigned(Owner) and (Owner.Owner is TCustomForm) then
    Result:=ReaderForDialog(TCustomForm(Owner.Owner));
end;

function ReaderPrompt(Owner: TCustomForm; const DialogName, Caption, Prompt, AcceptCaption: string;
  Value: PString = nil): Boolean;
var Dialog: TForm; LabelText: TLabel; Edit: TEdit; Button: TButton; Reader: TfrmBuiltinReader;
  procedure AddButton(const Caption: string; Left, Modal: Integer);
  begin
    Button:=TReaderPaletteButton.Create(Dialog); Button.Parent:=Dialog;
    Button.SetBounds(Left,Dialog.ClientHeight-42,106,28); Button.Caption:=Caption;
    Button.ModalResult:=Modal;
  end;
begin
  Dialog:=TForm.CreateNew(Owner);
  try
    Dialog.Name:=DialogName; Dialog.Caption:=Caption; Dialog.BorderStyle:=bsDialog;
    Dialog.Position:=poOwnerFormCenter; Dialog.PopupMode:=pmExplicit; Dialog.PopupParent:=Owner;
    Dialog.Font.Name:='Segoe UI'; Dialog.Font.Size:=10;
    Dialog.ClientWidth:=480; Dialog.ClientHeight:=122;
    LabelText:=TLabel.Create(Dialog); LabelText.Parent:=Dialog;
    LabelText.AutoSize:=False; LabelText.WordWrap:=True; LabelText.ShowAccelChar:=False;
    LabelText.SetBounds(14,13,452,58); LabelText.Caption:=Prompt;
    Edit:=nil;
    if Assigned(Value) then
    begin
      LabelText.Height:=20;
      Edit:=TEdit.Create(Dialog); Edit.Name:='ReaderPromptValue'; Edit.Parent:=Dialog;
      Edit.SetBounds(14,41,452,28); Edit.MaxLength:=256;
      Edit.Text:=Value^; LabelText.FocusControl:=Edit;
    end;
    AddButton(AcceptCaption,246,mrOk); Button.Default:=Assigned(Edit);
    AddButton('Отмена',360,mrCancel); Button.Cancel:=True; Button.Default:=not Assigned(Edit);
    if Assigned(Edit) then Dialog.ActiveControl:=Edit else Dialog.ActiveControl:=Button;
    ApplyMHLControlTheme(Dialog);
    Reader:=ReaderForDialog(Owner);
    if Assigned(Reader) then Reader.ApplyWindowPalette(Dialog);
    Result:=Dialog.ShowModal=mrOk;
    if Result and Assigned(Edit) then Value^:=Edit.Text;
  finally Dialog.Free; end;
end;

function ConfirmReaderNoteRemoval(Owner: TCustomForm; const Note: TReaderAnnotation): Boolean;
var Title, Prompt: string;
begin
  Title:=ReaderAnnotationDisplayTitle(Note);
  if Title='—' then Prompt:='Удалить эту заметку?'
  else Prompt:='Удалить заметку «'+Copy(Title,1,72)+'»?';
  Result:=ReaderPrompt(Owner,'ReaderDeleteNotePrompt','Удаление заметки',Prompt,'Удалить');
end;

type
  TReaderNoteEditor = class(TForm)
  private
    FStore: TReaderAnnotations;
    FNote, FOriginal: TReaderAnnotation;
    FTitle: TEdit;
    FText, FLatest, FQuote: TMemo;
    FRecovery: TPanel;
    FMessage, FDraftLabel: TLabel;
    FSave, FReload, FCopy, FDelete: TButton;
    FCopyAfterConflict, FSaved, FLayoutUpdating: Boolean;
    function Draft: TReaderAnnotation;
    procedure ShowRecovery(const Text: string);
    procedure UpdateDraftLayout;
    procedure SaveClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure ReloadClick(Sender: TObject);
    procedure ConfirmClose(Sender: TObject; var CanClose: Boolean);
  protected
    procedure Resize; override;
    procedure ChangeScale(M,D: Integer; IsDpiChange: Boolean); override;
  public
    procedure ScaleForPPI(NewPPI: Integer); override;
    constructor CreateFor(Reader: TCustomForm; Store: TReaderAnnotations; const Note: TReaderAnnotation);
  end;

constructor TReaderNoteEditor.CreateFor(Reader: TCustomForm; Store: TReaderAnnotations; const Note: TReaderAnnotation);
var Header, Footer, Body: TPanel; Button: TButton; LabelText: TLabel; ReaderForm: TfrmBuiltinReader;
begin
  inherited CreateNew(Reader); FStore:=Store; FNote:=Note; FOriginal:=Note; Name:='ReaderNoteEditor';
  OnCloseQuery:=ConfirmClose;
  Caption:='Заметка к книге'; Position:=poOwnerFormCenter; BorderStyle:=bsSizeable; PopupMode:=pmExplicit;
  if Assigned(Screen.ActiveCustomForm) then PopupParent:=Screen.ActiveCustomForm else PopupParent:=Reader;
  ClientWidth:=650; ClientHeight:=520; Constraints.MinWidth:=470; Constraints.MinHeight:=430;
  Font.Name:='Segoe UI'; Font.Size:=10;
  Header:=TPanel.Create(Self); Header.Parent:=Self; Header.Align:=alTop; Header.Height:=108; Header.BevelOuter:=bvNone;
  LabelText:=TLabel.Create(Self); LabelText.Parent:=Header; LabelText.AutoSize:=False; LabelText.SetBounds(12,8,626,36);
  LabelText.WordWrap:=True; LabelText.Anchors:=[akLeft,akTop,akRight]; LabelText.Caption:=Note.BookTitle+' · '+Note.Place;
  LabelText:=TLabel.Create(Self); LabelText.Parent:=Header; LabelText.Caption:='Название (необязательно)'; LabelText.SetBounds(12,48,626,20);
  FTitle:=TEdit.Create(Self); FTitle.Name:='NoteEditorTitle'; FTitle.Parent:=Header; FTitle.SetBounds(12,72,626,26);
  FTitle.Anchors:=[akLeft,akTop,akRight]; FTitle.TextHint:='Название заметки'; FTitle.MaxLength:=256; FTitle.Text:=Note.Title;
  Footer:=TPanel.Create(Self); Footer.Parent:=Self; Footer.Align:=alBottom; Footer.Height:=48; Footer.BevelOuter:=bvNone;
  FDelete:=TReaderPaletteButton.Create(Self); FDelete.Name:='NoteEditorDelete'; FDelete.Parent:=Footer;
  FDelete.SetBounds(12,8,110,30); FDelete.Anchors:=[akLeft,akBottom];
  FDelete.Caption:='Удалить…'; FDelete.OnClick:=DeleteClick; FDelete.Visible:=Note.ID<>'';
  FSave:=TReaderPaletteButton.Create(Self); FSave.Name:='NoteEditorSave'; FSave.Parent:=Footer; FSave.SetBounds(320,8,200,30);
  FSave.Anchors:=[akRight,akBottom]; FSave.Caption:='Сохранить'; FSave.OnClick:=SaveClick; FSave.Default:=True;
  Button:=TReaderPaletteButton.Create(Self); Button.Name:='NoteEditorCancel'; Button.Parent:=Footer; Button.SetBounds(528,8,110,30);
  Button.Anchors:=[akRight,akBottom]; Button.Caption:='Отмена'; Button.ModalResult:=mrCancel; Button.Cancel:=True;
  Body:=TPanel.Create(Self); Body.Parent:=Self; Body.Align:=alClient; Body.BevelOuter:=bvNone;
  FRecovery:=TPanel.Create(Self); FRecovery.Name:='NoteConflictActions'; FRecovery.Caption:=''; FRecovery.Parent:=Body;
  FRecovery.Align:=alTop; FRecovery.Height:=114; FRecovery.BevelOuter:=bvNone; FRecovery.Visible:=False;
  FMessage:=TLabel.Create(Self); FMessage.Name:='NoteConflictMessage'; FMessage.Parent:=FRecovery;
  FMessage.SetBounds(12,8,626,68); FMessage.AutoSize:=False; FMessage.WordWrap:=True;
  FMessage.Caption:=''; FMessage.ShowAccelChar:=False; FMessage.ShowHint:=True; FMessage.Anchors:=[akLeft,akTop];
  FCopy:=TReaderPaletteButton.Create(Self); FCopy.Name:='NoteDraftCopy'; FCopy.Parent:=FRecovery;
  FCopy.SetBounds(12,76,238,30); FCopy.Caption:='Сохранить копию текста…'; FCopy.OnClick:=CopyClick;
  FReload:=TReaderPaletteButton.Create(Self); FReload.Name:='NoteReload'; FReload.Parent:=FRecovery;
  FReload.SetBounds(258,76,182,30); FReload.Caption:='Перечитать записи'; FReload.OnClick:=ReloadClick;
  FDraftLabel:=TLabel.Create(Self); FDraftLabel.Name:='NoteDraftLabel'; FDraftLabel.Parent:=Body;
  FDraftLabel.AutoSize:=False; FDraftLabel.Align:=alTop; FDraftLabel.AlignWithMargins:=True;
  FDraftLabel.Margins.SetBounds(12,4,12,4); FDraftLabel.ShowAccelChar:=False;
  FDraftLabel.Height:=24; FDraftLabel.Caption:='Ваши мысли — черновик остаётся здесь';
  FLatest:=TReaderPaletteMemo.Create(Self); FLatest.Name:='NoteLatest'; FLatest.Parent:=Body; FLatest.Align:=alBottom;
  FLatest.Height:=120; FLatest.ReadOnly:=True; FLatest.ScrollBars:=ssVertical; FLatest.Visible:=False;
  FQuote:=TReaderPaletteMemo.Create(Self); FQuote.Name:='NoteEditorQuote'; FQuote.Parent:=Body;
  FQuote.Align:=alBottom; FQuote.Height:=80;
  FQuote.Text:='Цитата: '+Note.Quote; FQuote.ReadOnly:=True; FQuote.ScrollBars:=ssVertical; FQuote.Visible:=Note.Quote<>'';
  FText:=TReaderPaletteMemo.Create(Self); FText.Name:='NoteEditorText'; FText.Parent:=Body; FText.Align:=alClient; FText.ScrollBars:=ssVertical;
  FText.TextHint:='Ваши мысли об этом месте книги…'; FText.MaxLength:=16384; FText.Text:=Note.Text;
  ApplyMHLControlTheme(Self);
  ReaderForm:=ReaderForDialog(Reader);
  if Assigned(ReaderForm) then ReaderForm.ApplyWindowPalette(Self);
  UpdateDraftLayout; ActiveControl:=FText;
end;

function TReaderNoteEditor.Draft: TReaderAnnotation;
begin Result:=FNote; Result.Title:=Trim(FTitle.Text); Result.Text:=FText.Text; end;

procedure TReaderNoteEditor.UpdateDraftLayout;
var Available, TextWidth, MessageHeight, ButtonHeight, ButtonTop: Integer; Bounds: TRect; Body: TWinControl;
  function S(Value: Integer): Integer;
  begin
    // The fixed-height draft label follows actual VCL scaling, including
    // explicit ScaleForPPI while CurrentPPI still describes the monitor.
    Result:=MulDiv(Value,FDraftLabel.Height,24);
  end;
begin
  if (csDestroying in ComponentState) or FLayoutUpdating then Exit;
  if not Assigned(FText) or not Assigned(FLatest) or not Assigned(FDraftLabel) then Exit;
  if not Assigned(FText.Parent) then Exit;
  FLayoutUpdating:=True; Body:=FText.Parent; Body.DisableAlign; FRecovery.DisableAlign;
  try
    FDraftLabel.Margins.SetBounds(S(12),S(4),S(12),S(4));
    if FRecovery.Visible then
    begin
      // Hidden panels can have a different anchor base. Derive every width
      // from the current client area rather than stretching an old label.
      FRecovery.Width:=Body.ClientWidth; FRecovery.Top:=0;
      TextWidth:=Max(S(80),FRecovery.ClientWidth-2*S(12));
      Canvas.Font.Assign(FMessage.Font); Bounds:=Rect(0,0,TextWidth,0);
      DrawText(Canvas.Handle,PChar(FMessage.Caption),Length(FMessage.Caption),Bounds,
        DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
      MessageHeight:=Max(Canvas.TextHeight('Mg'),Bounds.Height);
      FMessage.SetBounds(S(12),S(8),TextWidth,MessageHeight); FMessage.Hint:=FMessage.Caption;
      ButtonHeight:=Max(S(30),Canvas.TextHeight('Mg')+S(12));
      ButtonTop:=FMessage.Top+FMessage.Height+S(8);
      FCopy.SetBounds(S(12),ButtonTop,S(238),ButtonHeight);
      FReload.SetBounds(FCopy.Left+FCopy.Width+S(8),ButtonTop,S(182),ButtonHeight);
      if FReload.Left+FReload.Width>FRecovery.ClientWidth-S(12) then
        FReload.SetBounds(S(12),ButtonTop+ButtonHeight+S(8),S(182),ButtonHeight);
      FRecovery.Height:=FReload.Top+FReload.Height+S(8);
    end;
    if FRecovery.Visible then FDraftLabel.Top:=FRecovery.Height+FDraftLabel.Margins.Top;
    if FLatest.Visible then
    begin
      Available:=Body.ClientHeight-FDraftLabel.Height-FDraftLabel.Margins.Top-FDraftLabel.Margins.Bottom;
      if FRecovery.Visible then Dec(Available,FRecovery.Height);
      if FQuote.Visible then Dec(Available,FQuote.Height);
      // Saved text can scroll; keep the live draft editable at minimum size.
      FLatest.Height:=Max(S(24),Min(S(120),Available-S(64)));
    end;
  finally
    FRecovery.EnableAlign; Body.EnableAlign; FLayoutUpdating:=False;
  end;
end;

procedure TReaderNoteEditor.Resize;
begin inherited; UpdateDraftLayout; end;

procedure TReaderNoteEditor.ChangeScale(M,D: Integer; IsDpiChange: Boolean);
begin inherited; UpdateDraftLayout; end;

procedure TReaderNoteEditor.ScaleForPPI(NewPPI: Integer);
begin inherited; UpdateDraftLayout; end;

procedure TReaderNoteEditor.ShowRecovery(const Text: string);
var Work: TRect;
begin
  FMessage.Caption:=Text; FRecovery.Visible:=True;
  // The quote remains in FNote and its text copy. Give the live draft and
  // read-only saved revision room on short/high-DPI monitors.
  FQuote.Visible:=False; Work:=Monitor.WorkareaRect;
  Height:=Min(Max(Height,MulDiv(720,FDraftLabel.Height,24)),Work.Height-20);
  SetBounds(EnsureRange(Left,Work.Left,Max(Work.Left,Work.Right-Width)),
    EnsureRange(Top,Work.Top,Max(Work.Top,Work.Bottom-Height)),Width,Height);
  UpdateDraftLayout;
end;

procedure TReaderNoteEditor.SaveClick(Sender: TObject);
begin
  FNote:=Draft;
  try
    FNote.ID:=FStore.Put(FNote); FSaved:=True; ModalResult:=mrOk;
  except
    on E: EReaderAnnotationConflict do
    begin FSave.Enabled:=False; ShowRecovery(E.Message+sLineBreak+'Черновик не закрыт. Перечитайте записи перед следующим сохранением.'); end;
    on E: Exception do ShowRecovery('Не удалось сохранить. Черновик остаётся в полях.'+sLineBreak+E.Message);
  end;
end;

procedure TReaderNoteEditor.ConfirmClose(Sender: TObject; var CanClose: Boolean);
begin
  if (ModalResult=mrOk) and not FSaved then
  begin SaveClick(nil); CanClose:=FSaved; if not CanClose then ModalResult:=mrNone; end;
end;

procedure TReaderNoteEditor.DeleteClick(Sender: TObject);
var Current: TReaderAnnotation;
begin
  if (FOriginal.ID='') or not ConfirmReaderNoteRemoval(Self,FOriginal) then Exit;
  try
    if not FStore.Find(FOriginal.ID,Current) or not ReaderAnnotationsEqual(Current,FOriginal) then
      raise EReaderAnnotationConflict.Create('Заметка изменилась в другом окне.');
    FStore.Remove(FOriginal.ID);
    ModalResult:=mrAbort;
  except on E: Exception do
    begin
      FDelete.Enabled:=False;
      ShowRecovery('Не удалось удалить заметку. Перечитайте записи.'+sLineBreak+E.Message);
    end;
  end;
end;

procedure TReaderNoteEditor.CopyClick(Sender: TObject);
var Dialog: TFileSaveDialog;
begin
  Dialog:=TFileSaveDialog.Create(Self);
  try
    Dialog.Title:='Сохранить копию черновика заметки'; Dialog.DefaultExtension:='txt';
    with Dialog.FileTypes.Add do begin DisplayName:='Текст UTF-8 (*.txt)'; FileMask:='*.txt'; end;
    Dialog.FileName:='Черновик заметки.txt'; Dialog.Options:=Dialog.Options+[fdoOverWritePrompt,fdoPathMustExist,fdoStrictFileTypes];
    if Dialog.Execute(Handle) then
      try
        SaveReaderAnnotationDraft(Draft,Dialog.FileName);
        ShowRecovery('Копия черновика сохранена: '+Dialog.FileName);
      except on E: Exception do ShowRecovery('Копия не сохранена. Черновик остаётся в полях.'+sLineBreak+E.Message); end;
  finally Dialog.Free; end;
end;

procedure TReaderNoteEditor.ReloadClick(Sender: TObject);
var Current, SavedDraft: TReaderAnnotation; Exists: Boolean;
begin
  SavedDraft:=Draft; Current:=Default(TReaderAnnotation);
  try
    FStore.Reload; Exists:=(FOriginal.ID<>'') and FStore.Find(FOriginal.ID,Current);
    if FOriginal.ID<>'' then
    begin
      FLatest.Visible:=True;
      if Exists then FLatest.Text:='Сохранённая версия (только чтение):'+sLineBreak+ReaderAnnotationsText(TArray<TReaderAnnotation>.Create(Current),False)
      else FLatest.Text:='Прежняя заметка удалена в другом окне. Ваш черновик остаётся выше.';
      FCopyAfterConflict:=FCopyAfterConflict or not Exists or not ReaderAnnotationsEqual(Current,FOriginal);
    end;
    FNote:=SavedDraft;
    if FCopyAfterConflict then
    begin
      FNote.ID:=''; FNote.Created:=''; FSave.Caption:='Сохранить новой заметкой';
      ShowRecovery('Записи перечитаны. Черновик остаётся выше, сохранённая версия — ниже. Кнопка «Сохранить новой заметкой» создаст отдельную запись; прежняя не изменится.');
    end
    else ShowRecovery('Записи перечитаны. Эта заметка не менялась в другом окне; ваш черновик можно сохранить.');
    FSave.Enabled:=True; FDelete.Enabled:=not FCopyAfterConflict;
  except on E: Exception do ShowRecovery('Не удалось перечитать записи. Черновик и прежний список сохранены.'+sLineBreak+E.Message); end;
end;

function EditAndSaveReaderNote(Owner: TCustomForm; Store: TReaderAnnotations; var Note: TReaderAnnotation): Boolean;
var Dialog: TReaderNoteEditor;
begin
  Dialog:=TReaderNoteEditor.CreateFor(Owner,Store,Note);
  try Result:=(Dialog.ShowModal=mrOk) and Dialog.FSaved; if Result then Note:=Dialog.FNote;
  finally Dialog.Free; end;
end;

procedure ExportReaderAnnotationItems(Owner: TCustomForm; const Items: TArray<TReaderAnnotation>; const Scope: string); forward;

function SavedReaderBookmarks(const SettingsFile, Identity: string; IncludeQuotes: Boolean = True): TArray<TReaderAnnotation>;
var Ini: TMemIniFile; Sections: TStringList; List: TList<TReaderAnnotation>; Note: TReaderAnnotation;
  BookID, Encoded: string;
begin
  Ini:=TMemIniFile.Create(SettingsFile,TEncoding.UTF8); Sections:=TStringList.Create; List:=TList<TReaderAnnotation>.Create;
  try
    if Identity<>'' then Sections.Add('Bookmarks.'+Identity) else Ini.ReadSections(Sections);
    for var Section in Sections do
    begin
      if not Section.StartsWith('Bookmarks.') then Continue;
      BookID:=Section.Substring(Length('Bookmarks.'));
      for var I:=0 to EnsureRange(Ini.ReadInteger(Section,'Count',0),0,100)-1 do
      begin
        Note:=Default(TReaderAnnotation); Note.ID:=IntToStr(I); Note.BookID:=BookID;
        Note.BookTitle:=Ini.ReadString('Book.'+BookID,'Title','Книга '+Copy(BookID,1,8));
        Note.Title:=Ini.ReadString(Section,'Title'+IntToStr(I),'Закладка '+IntToStr(I+1)).Replace('&&','&');
        Note.Position:=Ini.ReadInteger(Section,'Position'+IntToStr(I),0);
        Note.Created:=Ini.ReadString(Section,'Created'+IntToStr(I),'');
        Note.Place:=Ini.ReadString(Section,'Place'+IntToStr(I),'Сохранённое место в книге');
        Note.RangeIsPageText:=Ini.ReadBool(Section,'PageText'+IntToStr(I),False);
        if IncludeQuotes then
        begin
          Encoded:=Ini.ReadString(Section,'PageQuote'+IntToStr(I),'');
          if Length(Encoded)<=1024*1024 then
            try Note.Quote:=TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(Encoded));
            except Note.Quote:=''; end;
        end;
        List.Add(Note);
      end;
    end;
    Result:=List.ToArray;
  finally List.Free; Sections.Free; Ini.Free; end;
end;

function ReaderBookmarkMatches(Ini: TMemIniFile; const Note: TReaderAnnotation;
  ExpectedCount: Integer = -1): Boolean;
var Section: string; Count, Index: Integer;
begin
  Result:=False; Section:='Bookmarks.'+Note.BookID;
  Count:=EnsureRange(Ini.ReadInteger(Section,'Count',0),0,100);
  if (ExpectedCount>=0) and (Count<>ExpectedCount) then Exit;
  if not TryStrToInt(Note.ID,Index) then Exit;
  if (Index<0) or (Index>=Count) then Exit;
  Result:=(Ini.ReadInteger(Section,'Position'+Note.ID,-1)=Note.Position) and
    (Ini.ReadString(Section,'Title'+Note.ID,'Закладка '+IntToStr(Index+1)).Replace('&&','&')=Note.Title) and
    (Ini.ReadString(Section,'Created'+Note.ID,'')=Note.Created);
end;

function ReaderBookmarkRemoval(const SettingsFile: string;
  const Notes: TArray<TReaderAnnotation>): TMemIniFile;
var Selected, Books: TDictionary<string,Boolean>; Section, Key: string; Count, Index, Kept: Integer;
begin
  Result:=nil; if Length(Notes)=0 then Exit;
  Selected:=TDictionary<string,Boolean>.Create; Books:=TDictionary<string,Boolean>.Create;
  try
    Result:=TMemIniFile.Create(SettingsFile,TEncoding.UTF8); Result.AutoSave:=False;
    try
      for var Note in Notes do
      begin
        if not ReaderBookmarkMatches(Result,Note) then
          raise EReaderAnnotationConflict.Create('Закладки изменились в другом окне. Перечитайте список перед удалением.');
        Selected.TryAdd(Note.BookID+#9+Note.ID,True); Books.TryAdd(Note.BookID,True);
      end;
      for var BookID in Books.Keys do
      begin
        Section:='Bookmarks.'+BookID; Count:=EnsureRange(Result.ReadInteger(Section,'Count',0),0,100); Kept:=0;
        for Index:=0 to Count-1 do
        begin
          if Selected.ContainsKey(BookID+#9+IntToStr(Index)) then Continue;
          if Kept<>Index then
            for Key in TArray<string>.Create('Title','Position','EndPosition','PageQuote','Created','Place','PageText') do
              if Result.ValueExists(Section,Key+IntToStr(Index)) then
                Result.WriteString(Section,Key+IntToStr(Kept),Result.ReadString(Section,Key+IntToStr(Index),''))
              else Result.DeleteKey(Section,Key+IntToStr(Kept));
          Inc(Kept);
        end;
        for Index:=Kept to Count-1 do
          for Key in TArray<string>.Create('Title','Position','EndPosition','PageQuote','Created','Place','PageText') do
            Result.DeleteKey(Section,Key+IntToStr(Index));
        if Kept=0 then Result.EraseSection(Section) else Result.WriteInteger(Section,'Count',Kept);
      end;
    except FreeAndNil(Result); raise; end;
  finally Books.Free; Selected.Free; end;
end;

constructor TReaderSavedDialog.CreateFor(Reader: TfrmBuiltinReader);
begin
  inherited CreateNew(Reader); FReader:=Reader; FSettingsFile:=Reader.FSettingsFile;
  FCurrentIdentity:=Reader.FIdentity; FCurrentTitle:=Reader.FBookTitle; BuildUI;
end;

constructor TReaderSavedDialog.CreateProfile(AOwner: TComponent; const SettingsFile: string;
  const OpenNote: TReaderSavedOpenNote; const FindMissing: TReaderFindMissingNotes);
begin
  inherited CreateNew(AOwner);
  FSettingsFile:=SettingsFile; FOpenNote:=OpenNote; FFindMissingNotes:=FindMissing; BuildUI;
end;

procedure TReaderSavedDialog.BuildUI;
var Row, Footer, Body, Scope, SearchRow: TPanel; Button: TButton; Item: TMenuItem; ActionTop: Integer;
  procedure AddButton(const Name, Text: string; Width: Integer; Handler: TNotifyEvent);
  begin
    Button:=TReaderPaletteButton.Create(Self); Button.Name:=Name; Button.Parent:=Row; Button.Align:=alLeft; Button.Left:=MaxInt;
    Button.Width:=Width; Button.Caption:=Text; Button.OnClick:=Handler;
  end;
begin
  FStore:=TReaderAnnotations.Create(FSettingsFile); FBookIDs:=TStringList.Create;
  Caption:='Закладки и заметки'; Position:=poOwnerFormCenter; BorderStyle:=bsSizeable;
  PopupMode:=pmExplicit;
  if Assigned(FReader) then PopupParent:=FReader else if Owner is TCustomForm then PopupParent:=TCustomForm(Owner);
  ClientWidth:=1100; ClientHeight:=560; Constraints.MinWidth:=730; Constraints.MinHeight:=380;
  Font.Name:='Segoe UI'; Font.Size:=10;
  Row:=TPanel.Create(Self); Row.Parent:=Self; Row.Align:=alTop; Row.Height:=38; Row.BevelOuter:=bvNone;
  AddButton('NotesAdd','Добавить заметку…',140,AddSelected); FAdd:=Button;
  AddButton('NotesEdit','Изменить…',94,EditSelected);
  AddButton('NotesDelete','Удалить',74,DeleteSelected);
  AddButton('NotesDeleteAll','Удалить показанные…',164,DeleteAll); FDeleteVisible:=Button;
  AddButton('NotesExport','Экспорт…',104,ExportMenu); FExport:=Button;
  AddButton('NotesRefresh','Перечитать',106,RefreshClick);
  FExports:=TPopupMenu.Create(Self); FExports.Name:='NotesExportMenu';
  Item:=TMenuItem.Create(Self); Item.Name:='ExportVisibleNotes';
  Item.Caption:='Экспорт показанных записей…'; Item.Tag:=2; Item.OnClick:=ExportSelected; FExports.Items.Add(Item);
  Item:=TMenuItem.Create(Self); Item.Name:='ExportBookNotes';
  Item.Caption:='Экспорт закладок и заметок выбранной книги…'; Item.Tag:=0; Item.OnClick:=ExportSelected; FExports.Items.Add(Item);
  Item:=TMenuItem.Create(Self); Item.Name:='ExportAllNotes';
  Item.Caption:='Экспорт закладок и заметок всех книг…'; Item.Tag:=1; Item.OnClick:=ExportSelected; FExports.Items.Add(Item);
  Scope:=TPanel.Create(Self); Scope.Parent:=Self; Scope.Align:=alTop; Scope.Top:=Row.Height; Scope.Height:=36; Scope.BevelOuter:=bvNone;
  FBooks:=TReaderPaletteCombo.Create(Self); FBooks.Name:='NotesBooks'; FBooks.Parent:=Scope; FBooks.SetBounds(8,4,ClientWidth-310,26);
  FBooks.Anchors:=[akLeft,akTop,akRight]; FBooks.OnChange:=BooksChanged;
  FBooks.ShowHint:=True; FBooks.Hint:='Выберите книгу или «Все книги».';
  FShowNotes:=TReaderPaletteCheckBox.Create(Self); FShowNotes.Name:='NotesShowNotes'; FShowNotes.Parent:=Scope;
  FShowNotes.SetBounds(ClientWidth-290,4,112,26); FShowNotes.Anchors:=[akTop,akRight];
  FShowNotes.Caption:='Заметки'; FShowNotes.Checked:=True; FShowNotes.OnClick:=KindChanged;
  FShowBookmarks:=TReaderPaletteCheckBox.Create(Self); FShowBookmarks.Name:='NotesShowBookmarks'; FShowBookmarks.Parent:=Scope;
  FShowBookmarks.SetBounds(ClientWidth-170,4,122,26); FShowBookmarks.Anchors:=[akTop,akRight];
  FShowBookmarks.Caption:='Закладки'; FShowBookmarks.Checked:=True; FShowBookmarks.OnClick:=KindChanged;
  FToolGuide:=TContextToolGuide.CreateForTool(Self,Scope,'reader-saved-items','Как работать с закладками и заметками',
    'Выберите книгу или «Все книги». Флажки и строка поиска определяют, какие записи показаны. Двойной щелчок открывает место в книге.',
    'В меню «Экспорт…» выберите, какие записи сохранить в файл. Команда «Удалить показанные…» относится ко всему отфильтрованному списку. Перед подтверждением проверьте выбранную книгу и условия поиска.',
    0,'',FSettingsFile);
  FToolGuide.Name:='ReaderSavedContextGuide';
  FToolGuide.HelpButton.Top:=4;
  SearchRow:=TPanel.Create(Self); SearchRow.Parent:=Self; SearchRow.Align:=alTop; SearchRow.Top:=Row.Height+Scope.Height;
  SearchRow.Height:=38; SearchRow.BevelOuter:=bvNone;
  FSearch:=TEdit.Create(Self); FSearch.Name:='NotesSearch'; FSearch.Parent:=SearchRow;
  FSearch.Text:=''; // Named VCL edits otherwise inherit their component name as text.
  FSearch.SetBounds(8,4,ClientWidth-120,28); FSearch.Anchors:=[akLeft,akTop,akRight];
  FSearch.TextHint:='Поиск по книге и тексту, цитате, названию и месту'; FSearch.ShowHint:=True;
  FSearch.Hint:='Фрагмент без учёта регистра. Буквы е и ё различаются. Идентификаторы записей не меняются.';
  FSearch.OnChange:=SearchChanged;
  Button:=TReaderPaletteButton.Create(Self); Button.Name:='NotesClearSearch'; Button.Parent:=SearchRow;
  Button.SetBounds(ClientWidth-104,4,96,28); Button.Anchors:=[akTop,akRight]; Button.Caption:='Очистить'; Button.OnClick:=ClearSearch;
  FSearchTimer:=TTimer.Create(Self); FSearchTimer.Enabled:=False; FSearchTimer.Interval:=150; FSearchTimer.OnTimer:=SearchTick;
  Footer:=TPanel.Create(Self); Footer.Parent:=Self; Footer.Align:=alBottom; Footer.Height:=62; Footer.BevelOuter:=bvNone;
  FResultStatus:=TLabel.Create(Self); FResultStatus.Name:='NotesResultStatus'; FResultStatus.Parent:=Footer;
  FResultStatus.SetBounds(8,4,ClientWidth-272,54); FResultStatus.AutoSize:=False; FResultStatus.WordWrap:=True;
  FResultStatus.Anchors:=[akLeft,akTop,akRight];
  ActionTop:=6;
  if Assigned(FFindMissingNotes) then
  begin
    Footer.Height:=88; ActionTop:=50;
    FResultStatus.SetBounds(8,4,ClientWidth-16,44);
    Button:=TReaderPaletteButton.Create(Self); Button.Name:='NotesDeleteMissing';
    Button.Parent:=Footer; Button.SetBounds(8,ActionTop,218,30); Button.Anchors:=[akLeft,akBottom];
    Button.Caption:='Удалить заметки без книг…'; Button.OnClick:=DeleteMissingNotes;
    Button.ShowHint:=True; Button.Hint:='Проверить заметки во всех подключённых коллекциях';
  end;
  Button:=TReaderPaletteButton.Create(Self); Button.Parent:=Footer; Button.SetBounds(ClientWidth-248,ActionTop,132,30);
  Button.Anchors:=[akRight,akBottom]; Button.Caption:='К месту в книге'; Button.OnClick:=OpenSelected;
  Button:=TReaderPaletteButton.Create(Self); Button.Parent:=Footer; Button.SetBounds(ClientWidth-108,ActionTop,100,30);
  Button.Anchors:=[akRight,akBottom]; Button.Caption:='Закрыть'; Button.ModalResult:=mrCancel; Button.Cancel:=True;
  Body:=TPanel.Create(Self); Body.Parent:=Self; Body.Align:=alClient; Body.BevelOuter:=bvNone;
  if Assigned(FReader) then FContext:=TReaderPaletteMemo.Create(Self) else FContext:=TMemo.Create(Self);
  FContext.Name:='NotesPreview'; FContext.Parent:=Body; FContext.Align:=alBottom; FContext.Height:=155;
  FContext.ReadOnly:=True; FContext.ScrollBars:=ssVertical;
  if Assigned(FReader) then FList:=TReaderPaletteListView.Create(Self) else FList:=TListView.Create(Self);
  FList.Name:='NotesList'; FList.Parent:=Body; FList.Align:=alClient; FList.ViewStyle:=vsReport;
  FList.ReadOnly:=True; FList.RowSelect:=True; FList.HideSelection:=False; FList.OwnerData:=True; FList.OnData:=ItemData;
  with FList.Columns.Add do begin Caption:='Вид'; Width:=80; end;
  with FList.Columns.Add do begin Caption:='Название'; Width:=235; end;
  with FList.Columns.Add do begin Caption:='Место в книге'; Width:=175; end;
  with FList.Columns.Add do begin Caption:='Книга'; Width:=250; end;
  with FList.Columns.Add do begin Caption:='Добавлено'; Width:=280; end;
  FList.OnSelectItem:=SelectItem; FList.OnDblClick:=OpenSelected;
  RebuildBooks;
  if FCurrentIdentity<>'' then FBooks.ItemIndex:=FBookIDs.IndexOf(FCurrentIdentity);
  Reload; ApplyMHLControlTheme(Self);
  if Assigned(FReader) then FReader.ApplyWindowPalette(Self);
  ActiveControl:=FList;
end;

procedure TReaderSavedDialog.DoShow;
var Work: TRect;
begin
  inherited;
  Work:=Monitor.WorkareaRect;
  if Assigned(PopupParent) then Work:=PopupParent.Monitor.WorkareaRect;
  // A dialog wider than a reader near the screen edge still stays reachable.
  Width:=Min(Width,Work.Width); Height:=Min(Height,Work.Height);
  SetBounds(EnsureRange(Left,Work.Left,Max(Work.Left,Work.Right-Width)),
    EnsureRange(Top,Work.Top,Max(Work.Top,Work.Bottom-Height)),Width,Height);
  FToolGuide.FirstUse;
end;

procedure TReaderSavedDialog.DoHide;
begin
  if Assigned(FToolGuide) then FToolGuide.Hide;
  inherited;
end;

destructor TReaderSavedDialog.Destroy;
begin if Assigned(FSearchTimer) then FSearchTimer.Enabled:=False; FBookIDs.Free; FStore.Free; inherited; end;

function TReaderSavedDialog.SelectedBookID: string;
begin
  Result:='';
  if (FBooks.ItemIndex>=0) and (FBooks.ItemIndex<FBookIDs.Count) then Result:=FBookIDs[FBooks.ItemIndex];
end;

procedure TReaderSavedDialog.RebuildBooks;
var Titles: TStringList; Seen: TDictionary<string,Boolean>; Selected: string;
begin
  Selected:=SelectedBookID; FUpdatingBooks:=True;
  Titles:=TStringList.Create; Seen:=TDictionary<string,Boolean>.Create;
  try
    Titles.NameValueSeparator:=#9; Titles.Sorted:=True;
    if FCurrentIdentity<>'' then
    begin Seen.Add(FCurrentIdentity,True); Titles.Add(FCurrentTitle.Replace(#9,' ') + #9 + FCurrentIdentity); end;
    for var Note in FStore.Items do
      if Seen.TryAdd(Note.BookID,True) then Titles.Add(Note.BookTitle.Replace(#9,' ')+#9+Note.BookID);
    for var Note in SavedReaderBookmarks(FSettingsFile,'',False) do
      if Seen.TryAdd(Note.BookID,True) then Titles.Add(Note.BookTitle.Replace(#9,' ')+#9+Note.BookID);
    FBooks.Items.BeginUpdate;
    try
      FBooks.Clear; FBookIDs.Clear; FBooks.Items.Add('Все книги'); FBookIDs.Add('');
      for var I:=0 to Titles.Count-1 do
      begin FBooks.Items.Add(Titles.Names[I]); FBookIDs.Add(Titles.ValueFromIndex[I]); end;
      FBooks.ItemIndex:=Max(0,FBookIDs.IndexOf(Selected));
    finally FBooks.Items.EndUpdate; end;
  finally Seen.Free; Titles.Free; FUpdatingBooks:=False; end;
end;

procedure TReaderSavedDialog.BooksChanged(Sender: TObject);
begin if not FUpdatingBooks then Reload; end;

procedure TReaderSavedDialog.KindChanged(Sender: TObject);
begin FSearchTimer.Enabled:=False; ApplyFilter; end;

procedure TReaderSavedDialog.SearchChanged(Sender: TObject);
begin
  FSearchTimer.Enabled:=False; FSearchTimer.Enabled:=True;
  FResultStatus.Caption:='Поиск… Действия будут учитывать новый текст поиска.';
end;

procedure TReaderSavedDialog.SearchTick(Sender: TObject);
begin FlushSearch; end;

procedure TReaderSavedDialog.ClearSearch(Sender: TObject);
begin FSearch.Text:=''; FlushSearch; FSearch.SetFocus; end;

procedure TReaderSavedDialog.RefreshClick(Sender: TObject);
begin
  try FStore.Reload; RebuildBooks; Reload;
  except on E: Exception do MessageDlg('Не удалось перечитать записи. Прежний список сохранён.'+sLineBreak+E.Message,mtError,[mbOK],0); end;
end;

procedure TReaderSavedDialog.FlushSearch;
begin
  // Reading/exporting an unchanged snapshot must keep the selected row and
  // scroll position. Rebuild only when a new text query is pending.
  if not FSearchTimer.Enabled then Exit;
  FSearchTimer.Enabled:=False; ApplyFilter;
end;

function TReaderSavedDialog.RowValue(Item: TListItem): Integer;
begin
  Result:=0;
  if Assigned(Item) and (Item.Index>=0) and (Item.Index<Length(FVisibleRows)) then Result:=FVisibleRows[Item.Index];
end;

function TReaderSavedDialog.ScopeDescription: string;
begin
  if SelectedBookID='' then Result:='все книги' else Result:='книга «'+FBooks.Text+'»';
  if Trim(FSearch.Text)<>'' then Result:=Result+'; поиск «'+Trim(FSearch.Text)+'»';
  if not FShowNotes.Checked then Result:=Result+'; только закладки';
  if not FShowBookmarks.Checked then Result:=Result+'; только заметки';
end;

procedure TReaderSavedDialog.ApplyFilter;
var Rows: TList<Integer>; Available: Integer;
begin
  Rows:=TList<Integer>.Create; Available:=0;
  try
    if FShowNotes.Checked then
    begin
      Inc(Available,Length(FNotes));
      for var I:=0 to High(FNotes) do if ReaderAnnotationMatches(FNotes[I],FSearch.Text) then Rows.Add(I+1);
    end;
    if FShowBookmarks.Checked then
    begin
      Inc(Available,Length(FBookmarkRows));
      for var I:=0 to High(FBookmarkRows) do if ReaderAnnotationMatches(FBookmarkRows[I],FSearch.Text) then Rows.Add(-I-1);
    end;
    FList.Items.BeginUpdate;
    try
      FList.Items.Count:=0; FVisibleRows:=Rows.ToArray; FContext.Clear;
      FList.Items.Count:=Length(FVisibleRows);
      if FList.Items.Count>0 then begin FList.Items[0].Selected:=True; FList.Items[0].Focused:=True; end;
    finally FList.Items.EndUpdate; end;
    FDeleteVisible.Enabled:=Length(FVisibleRows)>0;
    FResultStatus.Caption:=Format('Показано %d из %d. Удаление показанных и их экспорт учитывают книгу, поиск и галочки.',[Length(FVisibleRows),Available]);
  finally Rows.Free; end;
end;

procedure TReaderSavedDialog.ItemData(Sender: TObject; Item: TListItem);
var Value: Integer; Note: TReaderAnnotation;
begin
  Value:=RowValue(Item); Item.Data:=Pointer(NativeInt(Value)); if Value=0 then Exit;
  if Value>0 then begin Note:=FNotes[Value-1]; Item.Caption:='Заметка'; end
  else begin Note:=FBookmarkRows[-Value-1]; Item.Caption:='Закладка'; end;
  Item.SubItems.Clear;
  if Value>0 then Item.SubItems.Add(ReaderAnnotationDisplayTitle(Note)) else Item.SubItems.Add(Note.Title);
  Item.SubItems.Add(Note.Place); Item.SubItems.Add(Note.BookTitle);
  if Note.Created='' then Item.SubItems.Add('Не сохранено в старой версии')
  else Item.SubItems.Add(ReaderAnnotationLocalTime(Note.Created));
end;

procedure TReaderSavedDialog.Reload;
var Identity: string; Note: TReaderAnnotation;
begin
  FSearchTimer.Enabled:=False; Identity:=SelectedBookID; FNotes:=FStore.Items(Identity);
  if Identity='' then Caption:='Закладки и заметки — все книги'
  else Caption:='Закладки и заметки — '+FBooks.Text;
  FAdd.Enabled:=Assigned(FReader) and (Identity=FCurrentIdentity);
  FBookmarkRows:=SavedReaderBookmarks(FSettingsFile,Identity);
  for var I:=0 to High(FBookmarkRows) do
    if Assigned(FReader) and (FBookmarkRows[I].BookID=FCurrentIdentity) then
    begin
      Note:=FBookmarkRows[I]; Note.BookTitle:=FCurrentTitle;
      if Assigned(FReader.FPDF) then Note.Place:='Страница '+IntToStr(Note.Position+1)+' · '+Note.Place
      else Note.Place:=IntToStr(Round(Note.Position*100/Max(1,FReader.FLength)))+'% · '+Note.Place;
      if Note.Quote='' then Note.Quote:=FReader.BookmarkContext(StrToIntDef(Note.ID,-1));
      FBookmarkRows[I]:=Note;
    end;
  ApplyFilter;
end;

function TReaderSavedDialog.VisibleItems: TArray<TReaderAnnotation>;
var Note: TReaderAnnotation; I, Value: Integer;
begin
  FlushSearch; SetLength(Result,Length(FVisibleRows));
  for I:=0 to High(FVisibleRows) do
  begin
    Value:=FVisibleRows[I];
    if Value>0 then Note:=FNotes[Value-1]
    else begin Note:=FBookmarkRows[-Value-1]; Note.Title:='Закладка: '+Note.Title; end;
    Result[I]:=Note;
  end;
end;

procedure TReaderSavedDialog.SelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var Index: Integer;
begin
  if not Selected then Exit; Index:=RowValue(Item)-1; FContext.Clear;
  if (Index>=0) and (Index<Length(FNotes)) then
  begin
    FContext.Text:=FNotes[Index].Text+sLineBreak+sLineBreak+ReaderAnnotationLocalTime(FNotes[Index].Created);
    if FNotes[Index].Quote<>'' then FContext.Text:=FContext.Text+sLineBreak+sLineBreak+'Цитата: '+FNotes[Index].Quote;
  end
  else if RowValue(Item)<0 then
  begin
    var Note:=FBookmarkRows[-RowValue(Item)-1];
    FContext.Text:=Note.Title+sLineBreak+sLineBreak+ReaderAnnotationLocalTime(Note.Created)+sLineBreak+sLineBreak+Note.Quote;
  end;
end;

procedure TReaderSavedDialog.ShowNotice(const Text: string);
begin FResultStatus.Caption:=Text; end;

procedure TReaderSavedDialog.OpenSelected(Sender: TObject);
var Index: Integer; Note: TReaderAnnotation; Error: string;
begin
  if FSearchTimer.Enabled then begin FlushSearch; Exit; end;
  if not Assigned(FList.Selected) then Exit; Index:=RowValue(FList.Selected); if Index=0 then Exit;
  if Index>0 then Note:=FNotes[Index-1]
  else
  begin
    Note:=FBookmarkRows[-Index-1]; Note.ID:='bookmark-'+Note.BookID+'-'+Note.ID;
  end;
  if Assigned(FReader) and (Note.BookID=FCurrentIdentity) then
  begin
    FReader.GoToPosition(Note.Position);
    ShowNotice('Место открыто. Закройте список, чтобы вернуться к книге.');
  end
  else if Assigned(FOpenNote) then
  begin
    Error:=FOpenNote(Note);
    if Error<>'' then ShowNotice(Error)
    else ShowNotice('Книга открывается в читалке.');
  end
  else
  begin
    FRequestedNote:=Note;
    ModalResult:=mrOk;
  end;
end;

procedure TReaderSavedDialog.EditSelected(Sender: TObject);
var Index, BookmarkCount: Integer; Note: TReaderAnnotation; Ini: TMemIniFile; Title: string;
begin
  if FSearchTimer.Enabled then begin FlushSearch; Exit; end;
  if not Assigned(FList.Selected) then Exit; Index:=RowValue(FList.Selected); if Index=0 then Exit;
  if Index>0 then
  begin
    Note:=FNotes[Index-1];
    EditAndSaveReaderNote(Self,FStore,Note);
    if Assigned(FReader) then FReader.ReloadAnnotations; RebuildBooks; Reload;
  end
  else
  begin
    // Bookmark IDs are positional. Capture the displayed binding before the
    // modal editor, then validate it against the same fresh INI we will save.
    Note:=FBookmarkRows[-Index-1]; Title:=Note.Title; BookmarkCount:=0;
    for var Saved in FBookmarkRows do if Saved.BookID=Note.BookID then Inc(BookmarkCount);
    if not ReaderPrompt(Self,'ReaderBookmarkTitlePrompt','Название закладки','Название','Сохранить',@Title) or
      (Title.Trim='') then Exit;
    try
      Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
      try
        if not ReaderBookmarkMatches(Ini,Note,BookmarkCount) then
          raise EReaderAnnotationConflict.Create('Закладки изменились в другом окне. Перечитайте список перед переименованием.');
        Ini.WriteString('Bookmarks.'+Note.BookID,'Title'+Note.ID,Copy(Title.Trim,1,256).Replace('&','&&'));
        SaveMemIniFileAtomically(Ini);
      finally Ini.Free; end;
    except
      on E: EReaderAnnotationConflict do
      begin MessageDlg(E.Message,mtWarning,[mbOK],0); Exit; end;
      on E: Exception do
      begin MessageDlg('Не удалось переименовать закладку.'+sLineBreak+E.Message,mtError,[mbOK],0); Exit; end;
    end;
    Reload;
  end;
end;

procedure TReaderSavedDialog.DeleteSelected(Sender: TObject);
var Index: Integer; Ini: TMemIniFile; Note: TReaderAnnotation;
begin
  if FSearchTimer.Enabled then begin FlushSearch; Exit; end;
  if not Assigned(FList.Selected) then Exit;
  Index:=RowValue(FList.Selected); if Index=0 then Exit;
  if Index>0 then Note:=FNotes[Index-1] else Note:=FBookmarkRows[-Index-1];
  if MessageDlg('Удалить выбранную запись «'+ReaderAnnotationDisplayTitle(Note)+'»?',mtConfirmation,[mbYes,mbNo],0)<>mrYes then Exit;
  try
    if Index>0 then FStore.Remove(Note.ID)
    else
    begin
      Ini:=ReaderBookmarkRemoval(FSettingsFile,TArray<TReaderAnnotation>.Create(Note));
      try SaveMemIniFileAtomically(Ini); finally Ini.Free; end;
    end;
  except on E: Exception do
    begin MessageDlg('Не удалось удалить запись. Перечитайте список перед повтором.'+sLineBreak+E.Message,mtError,[mbOK],0); Exit; end;
  end;
  if Assigned(FReader) then begin FReader.ReloadAnnotations; FReader.RenderPage; end;
  RebuildBooks; Reload;
end;

procedure TReaderSavedDialog.AddSelected(Sender: TObject);
begin
  if not Assigned(FReader) then Exit;
  FReader.NotesClick(Sender); FreeAndNil(FStore); FStore:=TReaderAnnotations.Create(FSettingsFile); RebuildBooks; Reload;
end;

procedure TReaderSavedDialog.DeleteAll(Sender: TObject);
var IDs: TList<string>; Bookmarks: TList<TReaderAnnotation>; Ini: TMemIniFile; Scope: string;
  Count: Integer;
begin
  FlushSearch; Count:=Length(FVisibleRows); if Count=0 then Exit;
  Scope:=ScopeDescription;
  IDs:=TList<string>.Create; Bookmarks:=TList<TReaderAnnotation>.Create; Ini:=nil;
  try
    // Capture exact IDs before the confirmation. Hidden rows and a previous
    // selection never become part of this destructive operation.
    for var Value in FVisibleRows do
      if Value>0 then IDs.Add(FNotes[Value-1].ID) else Bookmarks.Add(FBookmarkRows[-Value-1]);
    if MessageDlg(Format('Удалить только показанные записи? Записей: %d.'+sLineBreak+'Область: %s.'+sLineBreak+
      'Скрытые поиском и другими фильтрами записи останутся.',[Count,Scope]),mtConfirmation,[mbYes,mbNo],0)<>mrYes then Exit;
    try
      // Check positional bookmark bindings before changing either store.
      Ini:=ReaderBookmarkRemoval(FSettingsFile,Bookmarks.ToArray);
      FStore.RemoveMany(IDs.ToArray);
      if Assigned(Ini) then SaveMemIniFileAtomically(Ini);
    except on E: Exception do
      begin
        MessageDlg('Удаление не завершено. Часть подтверждённых записей могла быть удалена; скрытые записи не затрагивались.'+
          sLineBreak+'Перечитайте список перед повтором.'+sLineBreak+E.Message,mtError,[mbOK],0);
        RebuildBooks; Reload; Exit;
      end;
    end;
    if Assigned(FReader) then FReader.ReloadAnnotations;
    RebuildBooks; Reload;
  finally Ini.Free; Bookmarks.Free; IDs.Free; end;
end;

type
  TReaderNoteCleanupDialog = class(TForm)
  private
    FList: TListView;
    FDelete: TButton;
    FEntries: TArray<TReaderNoteCleanupEntry>;
    procedure CheckItem(Sender: TObject; Item: TListItem);
    procedure DeleteAllClick(Sender: TObject);
  public
    constructor CreateReview(Owner: TCustomForm; const Entries: TArray<TReaderNoteCleanupEntry>);
    function EntriesToDelete: TArray<TReaderNoteCleanupEntry>;
  end;

constructor TReaderNoteCleanupDialog.CreateReview(Owner: TCustomForm; const Entries: TArray<TReaderNoteCleanupEntry>);
var Hint: TLabel; Footer: TPanel; DeleteAllButton, CancelButton: TButton; Row: TListItem;
begin
  inherited CreateNew(Owner);
  FEntries:=Entries;
  Name:='ReaderDeleteMissingNotesPrompt'; Caption:='Заметки без книг';
  Position:=poOwnerFormCenter; PopupMode:=pmExplicit; PopupParent:=Owner;
  Font.Name:='Segoe UI'; Font.Size:=10;
  ClientWidth:=780; ClientHeight:=330; Constraints.MinWidth:=645; Constraints.MinHeight:=245;
  Hint:=TLabel.Create(Self); Hint.Parent:=Self; Hint.Align:=alTop;
  Hint.AlignWithMargins:=True; Hint.Margins.SetBounds(12,10,12,6);
  Hint.AutoSize:=False; Hint.WordWrap:=True; Hint.Height:=42;
  Hint.Caption:='Отметьте заметки, которые хотите удалить. У старых заметок без привязки к каталогу галочки сняты.';
  Footer:=TPanel.Create(Self); Footer.Parent:=Self; Footer.Align:=alBottom;
  Footer.Height:=48; Footer.BevelOuter:=bvNone;
  DeleteAllButton:=TReaderPaletteButton.Create(Self); DeleteAllButton.Name:='ConfirmAllNotesCleanup';
  DeleteAllButton.Parent:=Footer; DeleteAllButton.SetBounds(ClientWidth-510,8,200,30);
  DeleteAllButton.Anchors:=[akTop,akRight]; DeleteAllButton.Caption:='Удалить все в списке…';
  DeleteAllButton.Enabled:=Length(FEntries)>0; DeleteAllButton.OnClick:=DeleteAllClick;
  FDelete:=TReaderPaletteButton.Create(Self); FDelete.Name:='ConfirmNotesCleanup'; FDelete.Parent:=Footer;
  FDelete.SetBounds(ClientWidth-302,8,182,30); FDelete.Anchors:=[akTop,akRight];
  FDelete.Caption:='Удалить выбранные'; FDelete.ModalResult:=mrOk;
  CancelButton:=TReaderPaletteButton.Create(Self); CancelButton.Parent:=Footer;
  CancelButton.SetBounds(ClientWidth-112,8,100,30); CancelButton.Anchors:=[akTop,akRight];
  CancelButton.Caption:='Отмена'; CancelButton.ModalResult:=mrCancel; CancelButton.Cancel:=True;
  FList:=TReaderPaletteListView.Create(Self); FList.Name:='NotesCleanupList';
  FList.Parent:=Self; FList.Align:=alClient; FList.ViewStyle:=vsReport;
  FList.RowSelect:=True; FList.ReadOnly:=True; FList.Checkboxes:=True; FList.HideSelection:=False;
  with FList.Columns.Add do begin Caption:='Заметка'; Width:=178; end;
  with FList.Columns.Add do begin Caption:='Книга'; Width:=325; end;
  with FList.Columns.Add do begin Caption:='Результат проверки'; Width:=245; end;
  FList.Items.BeginUpdate;
  try
    for var Entry in FEntries do
    begin
      Row:=FList.Items.Add; Row.Caption:=ReaderAnnotationDisplayTitle(Entry.Note);
      Row.SubItems.Add(Entry.Note.BookTitle);
      if Entry.ConfirmedMissing then Row.SubItems.Add('Книга отсутствует в каталогах')
      else Row.SubItems.Add('Старая заметка без привязки');
      Row.Checked:=Entry.ConfirmedMissing;
    end;
  finally FList.Items.EndUpdate; end;
  FList.OnItemChecked:=CheckItem;
  CheckItem(nil,nil);
  ApplyMHLControlTheme(Self);
  ActiveControl:=FList;
end;

procedure TReaderNoteCleanupDialog.CheckItem(Sender: TObject; Item: TListItem);
begin
  for var Row in FList.Items do
    if Row.Checked then begin FDelete.Enabled:=True; Exit; end;
  FDelete.Enabled:=False;
end;

procedure TReaderNoteCleanupDialog.DeleteAllClick(Sender: TObject);
begin
  if Length(FEntries)=0 then Exit;
  if ReaderPrompt(Self,'ReaderDeleteAllListedNotesPrompt','Удаление заметок',
    Format('Удалить все заметки из этого списка (%d)? Закладки сохранятся.',[Length(FEntries)]),'Удалить все') then
    ModalResult:=mrYes;
end;

function TReaderNoteCleanupDialog.EntriesToDelete: TArray<TReaderNoteCleanupEntry>;
var Count: Integer;
begin
  if ModalResult=mrYes then Exit(FEntries);
  SetLength(Result,FList.Items.Count); Count:=0;
  for var I:=0 to FList.Items.Count-1 do
    if FList.Items[I].Checked then
    begin Result[Count]:=FEntries[I]; Inc(Count); end;
  SetLength(Result,Count);
end;

procedure TReaderSavedDialog.DeleteMissingNotes(Sender: TObject);
var Notes: TArray<TReaderAnnotation>; Entries, Checked: TArray<TReaderNoteCleanupEntry>;
  Dialog: TReaderNoteCleanupDialog; Confirmed: TList<string>;
  Selected: TDictionary<string,Boolean>; Unchecked: Integer; WasConfirmed: Boolean;
begin
  FlushSearch;
  try
    FStore.Reload; RebuildBooks; Reload;
    Notes:=FStore.Items;
    Entries:=FFindMissingNotes(Notes,Unchecked);
    if Length(Entries)=0 then
    begin
      if Unchecked>0 then ShowNotice(Format('Заметок с подтверждённым отсутствием книги нет. Записей, которые не удалось проверить: %d.',[Unchecked]))
      else ShowNotice('Заметок без книг в подключённых коллекциях нет.');
      Exit;
    end;
    Dialog:=TReaderNoteCleanupDialog.CreateReview(Self,Entries);
    try
      if not (Dialog.ShowModal in [mrOk,mrYes]) then Exit;
      Checked:=Dialog.EntriesToDelete;
    finally Dialog.Free; end;
    if Length(Checked)=0 then Exit;
    Selected:=nil; Confirmed:=nil;
    try
      Selected:=TDictionary<string,Boolean>.Create;
      Confirmed:=TList<string>.Create;
      for var Entry in Checked do Selected.Add(Entry.Note.ID,Entry.ConfirmedMissing);
      for var Entry in FFindMissingNotes(Notes,Unchecked) do
        if Selected.TryGetValue(Entry.Note.ID,WasConfirmed) and (WasConfirmed=Entry.ConfirmedMissing) then
          Confirmed.Add(Entry.Note.ID);
      if Confirmed.Count<>Length(Checked) then
      begin ShowNotice('За время подтверждения результаты изменились. Запустите проверку ещё раз.'); Exit; end;
      FStore.RemoveMany(Confirmed.ToArray);
      RebuildBooks; Reload; ShowNotice(Format('Удалено заметок: %d.',[Confirmed.Count]));
    finally Confirmed.Free; Selected.Free; end;
  except on E: Exception do
    begin
      LogDiagnosticError('reader-delete-missing-notes',E);
      ShowNotice('Не удалось завершить очистку. Перечитайте список перед повтором.');
    end;
  end;
end;

procedure TReaderSavedDialog.ExportMenu(Sender: TObject);
var Point: TPoint; Item: TMenuItem;
begin
  FlushSearch;
  Item:=FindComponent('ExportVisibleNotes') as TMenuItem; Item.Enabled:=Length(FVisibleRows)>0;
  Item.Caption:=Format('Экспорт показанных записей (%d)…',[Length(FVisibleRows)]);
  Item:=FindComponent('ExportBookNotes') as TMenuItem; Item.Enabled:=SelectedBookID<>'';
  Item.Caption:='Экспорт выбранной книги без поиска…';
  Item:=FindComponent('ExportAllNotes') as TMenuItem; Item.Caption:='Экспорт всех книг без поиска…';
  Point:=FExport.ClientToScreen(System.Types.Point(0,FExport.Height)); FExports.Popup(Point.X,Point.Y);
end;

procedure TReaderSavedDialog.ExportSelected(Sender: TObject);
var Identity, Scope: string; AllBooks: Boolean; Items: TList<TReaderAnnotation>;
begin
  FlushSearch;
  if TComponent(Sender).Tag=2 then
  begin ExportReaderAnnotationItems(Self,VisibleItems,'Показанные записи: '+ScopeDescription); Exit; end;
  AllBooks:=TComponent(Sender).Tag=1; Identity:=SelectedBookID;
  if AllBooks then Identity:='';
  if FShowNotes.Checked and FShowBookmarks.Checked then Scope:='Закладки и заметки'
  else if FShowBookmarks.Checked then Scope:='Закладки' else Scope:='Заметки';
  if AllBooks then Scope:=Scope+' всех книг без текстового поиска'
  else Scope:=Scope+' книги «'+FBooks.Text+'» без текстового поиска';
  Items:=TList<TReaderAnnotation>.Create;
  try
    if FShowNotes.Checked then for var Note in FStore.Items(Identity) do Items.Add(Note);
    if FShowBookmarks.Checked then for var Saved in SavedReaderBookmarks(FSettingsFile,Identity) do
    begin var Note:=Saved; Note.Title:='Закладка: '+Note.Title; Items.Add(Note); end;
    ExportReaderAnnotationItems(Self,Items.ToArray,Scope);
  finally Items.Free; end;
end;

function BrowseReaderNotes(Owner: TComponent; const SettingsFile: string; out OpenNote: TReaderAnnotation): Boolean;
var Dialog: TReaderSavedDialog;
begin
  OpenNote:=Default(TReaderAnnotation); Dialog:=TReaderSavedDialog.CreateProfile(Owner,SettingsFile);
  try
    Result:=(Dialog.ShowModal=mrOk) and (Dialog.FRequestedNote.ID<>'');
    if Result then OpenNote:=Dialog.FRequestedNote;
  finally Dialog.Free; end;
end;

function CreateReaderNotesDialog(Owner: TComponent; const SettingsFile: string): TCustomForm;
begin Result:=TReaderSavedDialog.CreateProfile(Owner,SettingsFile); end;

procedure TfrmBuiltinReader.NotesClick(Sender: TObject);
begin
  if SelectedText<>'' then AddNote(SelectedText)
  else AddNote(PageText);
end;

procedure TfrmBuiltinReader.ReloadAnnotations;
var Store: TReaderAnnotations; Notes: TArray<TReaderAnnotation>; Needle, Context: string;
  First, Found: Integer;
begin
  FreeAndNil(FAnnotationIndex); FVisibleAnnotations:=nil; FAnnotationLoadError:='';
  ReloadBookmarkMarkers;
  if FSettingsFile='' then Exit;
  try
    Store:=TReaderAnnotations.Create(FSettingsFile);
    try Notes:=Store.Items(FIdentity); finally Store.Free; end;
    // Old profiles have a page position and quote, without a character range.
    // Resolve only an unambiguous nearby quote in memory; never rewrite it.
    if FReady and not Assigned(FPDF) then
      for var I:=0 to High(Notes) do
        if not ReaderAnnotationHasRange(Notes[I]) and (Notes[I].Quote<>'') then
        begin
          First:=EnsureRange(Notes[I].Position-4096,0,FLength);
          Context:=ReaderTextRange(FRichEdit,First,Min(24576,FLength-First));
          Needle:=Notes[I].Quote.Replace(#13#10,#13).Replace(#10,#13);
          Found:=Pos(Needle,Context);
          if (Found>0) and (Pos(Needle,Context,Found+1)=0) then
          begin Notes[I].RangeStart:=First+Found-1; Notes[I].RangeEnd:=Notes[I].RangeStart+Length(Needle); end;
        end;
    FAnnotationIndex:=TReaderAnnotationIndex.Create(Notes);
  except on E: Exception do FAnnotationLoadError:=E.Message; end;
  if FReady then begin RebuildAnnotationMarkers; FSurface.Invalidate; end;
end;

function TfrmBuiltinReader.VisibleAnnotationCount: Integer;
begin Result:=Length(FVisibleAnnotations); end;

procedure TfrmBuiltinReader.RebuildAnnotationMarkers;
var Notes: TArray<TReaderAnnotation>; Size: TPoint; Rectangles: TArray<TRectF>; Boxes: TList<TRect>;
  PageMarker, First, Last: Integer; R: TRectF; Box: TRect;
begin
  FVisibleAnnotations:=nil;
  if not FReady or not Assigned(FAnnotationIndex) or PageLoading then Exit;
  if Assigned(FPDF) then
  begin
    Notes:=nil;
    for var View in FPDFPageViews do Notes:=Concat(Notes,FAnnotationIndex.QueryPage(View.Page));
  end
  else Notes:=FAnnotationIndex.Query(CurrentPosition,FNext);
  if Length(Notes)=0 then Exit;
  SetLength(FVisibleAnnotations,Length(Notes)); PageMarker:=0;
  for var I:=0 to High(Notes) do
  begin
    FVisibleAnnotations[I].Note:=Notes[I];
    if ReaderAnnotationHasRange(Notes[I]) then
    begin
      if Assigned(FPDF) then
      begin
        if not FPDFPageHasText or not Notes[I].RangeIsPageText then Continue;
        Rectangles:=FPDF.TextRectangles(Notes[I].Position,Notes[I].RangeStart,Notes[I].RangeEnd-Notes[I].RangeStart);
        FVisibleAnnotations[I].Rectangles:=PDFViewRectangles(Notes[I].Position,Rectangles);
      end
      else if not Notes[I].RangeIsPageText then
      begin
        PreparePageSelection; First:=Max(CurrentPosition,Notes[I].RangeStart); Last:=Min(FNext,Notes[I].RangeEnd);
        FVisibleAnnotations[I].Rectangles:=TextSelectionRectangles(First,Last);
      end;
    end
    else
    begin
      // Notes without a quote mark the saved page rather than arbitrary text.
      Box:=Rect(5,24+PageMarker*24,22,43+PageMarker*24); Inc(PageMarker);
      FVisibleAnnotations[I].Rectangles:=TArray<TRect>.Create(Box);
    end;
  end;
end;

function TfrmBuiltinReader.AnnotationRectangle(const Box: TRect): TRect;
begin
  Result:=Box;
  if Assigned(FPDF) then
  begin
    var Origin:=RasterOrigin;
    OffsetRect(Result,Origin.X,Origin.Y);
  end
  else OffsetRect(Result,0,-FScrollOffset);
end;

function TfrmBuiltinReader.AnnotationAtPoint(X,Y: Integer): Integer;
begin
  Result:=-1;
  if not FReady or PageLoading or FInspect then Exit;
  for var I:=0 to High(FVisibleAnnotations) do
    for var Box in FVisibleAnnotations[I].Rectangles do
      if PtInRect(AnnotationRectangle(Box),Point(X,Y)) then Exit(I);
end;

procedure TfrmBuiltinReader.PaintAnnotations(Canvas: TCanvas);
var Box, Clip: TRect; Blend: TBlendFunction; Color: TColor;
begin
  Color:=RGB(192,137,35); if FNight then Color:=RGB(232,190,87);
  FSelectionTint.Canvas.Brush.Color:=Color; FSelectionTint.Canvas.FillRect(Rect(0,0,1,1));
  FillChar(Blend,SizeOf(Blend),0); Blend.BlendOp:=AC_SRC_OVER; Blend.SourceConstantAlpha:=34;
  Canvas.Pen.Color:=Color; Canvas.Pen.Width:=Max(1,MulDiv(1,CurrentPPI,96));
  for var Mark in FVisibleAnnotations do
    for var R in Mark.Rectangles do
    begin
      Box:=AnnotationRectangle(R);
      if not IntersectRect(Clip,Box,FSurface.ClientRect) or IsRectEmpty(Clip) then Continue;
      Winapi.Windows.AlphaBlend(Canvas.Handle,Clip.Left,Clip.Top,Clip.Width,Clip.Height,
        FSelectionTint.Canvas.Handle,0,0,1,1,Blend);
      Canvas.MoveTo(Clip.Left,Clip.Bottom-2); Canvas.LineTo(Clip.Right,Clip.Bottom-2);
      if not ReaderAnnotationHasRange(Mark.Note) then
      begin
        Canvas.Brush.Style:=bsClear; Canvas.Rectangle(Clip); Canvas.Brush.Style:=bsSolid;
        Canvas.Font.Name:='Segoe UI'; Canvas.Font.Size:=9; Canvas.Font.Color:=Color;
        Canvas.TextOut(Clip.Left+4,Clip.Top,'✎');
      end;
    end;
end;

procedure TfrmBuiltinReader.AnnotationHover(X,Y: Integer);
var Index: Integer; Hint: string;
begin
  Index:=AnnotationAtPoint(X,Y); Hint:='';
  if Index>=0 then
  begin
    if FVisibleAnnotations[Index].Note.Title.Trim<>'' then Hint:=FVisibleAnnotations[Index].Note.Title+sLineBreak;
    Hint:=Hint+FVisibleAnnotations[Index].Note.Text;
    if Hint.Trim='' then Hint:=FVisibleAnnotations[Index].Note.Quote;
    if Length(Hint)>1200 then
    begin
      Hint:=Copy(Hint,1,1200);
      // Keep a shortened preview valid UTF-16 when its last character is emoji.
      if (Hint[Length(Hint)]>=#$D800) and (Hint[Length(Hint)]<=#$DBFF) then
        SetLength(Hint,Length(Hint)-1);
      Hint:=Hint+'…';
    end;
    Hint:=Hint+sLineBreak+'Щёлкните, чтобы открыть заметку целиком.';
  end;
  if FPageHasBookmark and PtInRect(BookmarkMarkerBounds,Point(X,Y)) then Hint:='На этой странице есть закладка. Щёлкните, чтобы открыть меню закладок.';
  if not Assigned(FPDF) then
  begin
    if TextLinkTargetAt(X,Y)>=0 then
    begin
      FSurface.Cursor:=crHandPoint;
      if Hint='' then Hint:='Перейти по ссылке в книге. Текст ссылки можно выделить перетаскиванием.';
    end
    else if PictureAt(X,Y)>=0 then
    begin
      FSurface.Cursor:=crHandPoint;
      if Hint='' then Hint:='Открыть иллюстрацию в увеличенном виде.';
    end
    else if FSelectionEnabled then FSurface.Cursor:=crIBeam else FSurface.Cursor:=crDefault;
  end;
  if FSurface.Hint<>Hint then begin Application.CancelHint; FSurface.Hint:=Hint; end;
end;

function TfrmBuiltinReader.AnnotationsAtPoint(X,Y: Integer): TArray<TReaderAnnotation>;
begin
  Result:=nil;
  if AnnotationAtPoint(X,Y)<0 then Exit;
  for var Mark in FVisibleAnnotations do
    for var Box in Mark.Rectangles do
      if PtInRect(AnnotationRectangle(Box),Point(X,Y)) then
      begin
        Result:=Result+[Mark.Note];
        Break;
      end;
end;

procedure TfrmBuiltinReader.AnnotationClick(X,Y: Integer);
var Item: TMenuItem; P: TPoint;
begin
  FAnnotationMenu.Items.Clear;
  FAnnotationMenuNotes:=AnnotationsAtPoint(X,Y);
  if Length(FAnnotationMenuNotes)=0 then Exit;
  for var I:=0 to High(FAnnotationMenuNotes) do
  begin
    Item:=TMenuItem.Create(FAnnotationMenu);
    Item.Caption:=ReaderAnnotationMenuTitle(FAnnotationMenuNotes[I]); Item.Tag:=I;
    Item.OnClick:=AnnotationMenuClick; FAnnotationMenu.Items.Add(Item);
  end;
  P:=FSurface.ClientToScreen(Point(X,Y)); FAnnotationMenu.Popup(P.X,P.Y);
end;

procedure TfrmBuiltinReader.DeleteAnnotationMenuClick(Sender: TObject);
var Index: Integer; Store: TReaderAnnotations; Note: TReaderAnnotation;
begin
  Index:=TMenuItem(Sender).Tag;
  if (Index<0) or (Index>=Length(FAnnotationMenuNotes)) then Exit;
  try
    Store:=TReaderAnnotations.Create(FSettingsFile);
    try
      if not Store.Find(FAnnotationMenuNotes[Index].ID,Note) or (Note.BookID<>FIdentity) then
      begin
        ReloadAnnotations;
        FStatus.Caption:='Эта заметка уже удалена.';
        Exit;
      end;
      if not ConfirmReaderNoteRemoval(Self,Note) then Exit;
      Store.Remove(Note.ID);
    finally Store.Free; end;
    ReloadAnnotations;
    FStatus.Caption:='Заметка удалена.';
  except on E: Exception do
    begin MessageDlg('Не удалось удалить заметку.'+sLineBreak+E.Message,mtError,[mbOK],0); end;
  end;
end;

procedure TfrmBuiltinReader.AnnotationMenuClick(Sender: TObject);
var Note, Current: TReaderAnnotation; Store: TReaderAnnotations;
  Index: Integer; Found: Boolean;
begin
  Index:=TMenuItem(Sender).Tag;
  if (Index<0) or (Index>=Length(FAnnotationMenuNotes)) then Exit;
  Note:=FAnnotationMenuNotes[Index];
  try Store:=TReaderAnnotations.Create(FSettingsFile);
  except on E: Exception do
    begin MessageDlg('Не удалось прочитать заметки.'+sLineBreak+E.Message,mtError,[mbOK],0); Exit; end;
  end;
  try
    Found:=False;
    for Current in Store.Items(FIdentity) do
      if Current.ID=Note.ID then begin Note:=Current; Found:=True; Break; end;
    if not Found then
    begin
      ReloadAnnotations;
      MessageDlg('Эта заметка уже удалена. Список обновлён.',mtInformation,[mbOK],0);
      Exit;
    end;
    EditAndSaveReaderNote(Self,Store,Note); ReloadAnnotations;
  finally Store.Free; end;
end;

function TfrmBuiltinReader.CurrentChapterPath: string;
begin
  Result:=ChapterTitle(FChapters.ItemIndex);
  if Result='' then Result:=FBookTitle;
end;

procedure TfrmBuiltinReader.UpdateChapterPath;
var Foreground, Background: Cardinal; ShowPath: Boolean;
begin
  FChapterPath.Caption:=ChapterTitle(FChapters.ItemIndex); FChapterPath.Hint:=FChapterPath.Caption;
  ShowPath:=(Trim(FChapterPath.Caption)<>'') and not SameText(Trim(FChapterPath.Caption),Trim(FBookTitle));
  if FChapterPath.Visible<>ShowPath then
  begin
    FChapterPath.Visible:=ShowPath;
    ArrangeToolbar(nil);
  end;
  FChapterPath.Transparent:=False; FChapterPath.Color:=ThemeBackground;
  Foreground:=ColorToRGB(ThemeText); Background:=ColorToRGB(ThemeBackground);
  FChapterPath.Font.Color:=RGB((GetRValue(Foreground)*4+GetRValue(Background)) div 5,
    (GetGValue(Foreground)*4+GetGValue(Background)) div 5,
    (GetBValue(Foreground)*4+GetBValue(Background)) div 5);
end;

procedure TfrmBuiltinReader.UpdateCurrentChapter(Index: Integer);
begin
  FChapters.ItemIndex:=Index;
  if Index>=0 then FChapters.Hint:=ChapterTitle(Index) else FChapters.Hint:='Оглавление (Ctrl+T)';
  UpdateChapterPath;
end;

function TfrmBuiltinReader.AnnotationDraft(const Quote: string): TReaderAnnotation;
var Page, First, Last: Integer;
begin
  Result:=Default(TReaderAnnotation); Result.BookID:=FIdentity; Result.BookTitle:=FBookTitle;
  Result.Position:=VisibleReadingPosition; Result.Quote:=Quote;
  if (Quote<>'') and (SelectedText=Quote) then
  begin
    if Assigned(FPDF) then
    begin
      First:=Min(FPDFSelectionAnchor,FPDFSelectionEnd); Last:=Max(FPDFSelectionAnchor,FPDFSelectionEnd)+1;
      Result.RangeIsPageText:=True; Result.Position:=FPDFSelectionPage;
    end
    else begin First:=Min(FTextSelectionStart,FTextSelectionEnd); Last:=Max(FTextSelectionStart,FTextSelectionEnd); end;
    if (First>=0) and (Last>First) then
    begin
      Result.RangeStart:=First; Result.RangeEnd:=Last;
      if not Assigned(FPDF) then Result.Position:=First;
    end;
  end
  else if (Quote<>'') and (Quote=PageText) then
  begin
    if Assigned(FPDF) then
    begin if Length(FPDFPageViews)=1 then begin Result.RangeIsPageText:=True; Result.RangeStart:=0; Result.RangeEnd:=Length(Quote); end; end
    else begin Result.RangeStart:=VisibleReadingPosition; Result.RangeEnd:=VisibleTextEnd; end;
  end;
  Page:=GlobalPageAt(Result.Position);
  Result.Place:=IntToStr(Round(ReadingProgress*100))+'%';
  if Page>0 then Result.Place:='Страница '+IntToStr(Page)+' · '+Result.Place;
  if FChapters.ItemIndex>=0 then Result.Place:=Result.Place+' · '+CurrentChapterPath;
end;

procedure TfrmBuiltinReader.AddNote(const Quote: string);
var Note: TReaderAnnotation; Store: TReaderAnnotations;
begin
  if not FReady or (FSettingsFile='') then Exit;
  Note:=AnnotationDraft(Quote);
  Store:=TReaderAnnotations.Create(FSettingsFile);
  try
    if not EditAndSaveReaderNote(Self,Store,Note) then Exit;
    ReloadAnnotations;
  finally Store.Free; end;
  FStatus.Caption:='Заметка сохранена. Открыть и экспортировать: «Закладки и заметки».';
end;

procedure TfrmBuiltinReader.NotesManageClick(Sender: TObject);
var Dialog: TReaderSavedDialog;
begin
  if not FReady or (FSettingsFile='') then Exit;
  Dialog:=TReaderSavedDialog.CreateFor(Self);
  try
    Dialog.ShowModal; FRequestedNote:=Dialog.FRequestedNote;
  finally Dialog.Free; end;
  if FRequestedNote.ID='' then Exit;
  if Assigned(FOnOpenNote) then
  begin
    var Note:=FRequestedNote;
    FRequestedNote:=Default(TReaderAnnotation);
    FOnOpenNote(Note);
  end
  else ModalResult:=mrOk;
end;

function TfrmBuiltinReader.AnnotationItems(AllBooks: Boolean): TArray<TReaderAnnotation>;
var Store: TReaderAnnotations; List: TList<TReaderAnnotation>; Identity: string;
begin
  Store:=TReaderAnnotations.Create(FSettingsFile); List:=TList<TReaderAnnotation>.Create;
  try
    if AllBooks then Identity:='' else Identity:=FIdentity;
    for var Note in Store.Items(Identity) do List.Add(Note);
    for var Saved in SavedReaderBookmarks(FSettingsFile,Identity) do
    begin
      var Note:=Saved;
      Note.Title:='Закладка: '+Note.Title;
      if Note.BookID=FIdentity then
      begin
        Note.BookTitle:=FBookTitle;
        if Note.Quote='' then Note.Quote:=BookmarkContext(StrToIntDef(Note.ID,-1));
      end;
      List.Add(Note);
    end;
    Result:=List.ToArray;
  finally List.Free; Store.Free; end;
end;

function TfrmBuiltinReader.ExportAnnotations(AllBooks, HTML: Boolean): string;
begin Result:=ReaderAnnotationsText(AnnotationItems(AllBooks),HTML); end;

procedure TfrmBuiltinReader.ExportFormatChanged(Sender: TObject);
var Styles: TComponent;
begin
  Styles:=TComboBox(Sender).Owner.FindComponent('ExportStyle');
  if Styles is TComboBox then TComboBox(Styles).Enabled:=TComboBox(Sender).ItemIndex<>2;
end;

type TReaderExportOptionsDialog = class(TForm)
  procedure FormatChanged(Sender: TObject);
end;

procedure TReaderExportOptionsDialog.FormatChanged(Sender: TObject);
var Styles: TComponent;
begin
  Styles:=FindComponent('ExportStyle');
  if Styles is TComboBox then TComboBox(Styles).Enabled:=TComboBox(Sender).ItemIndex<>2;
end;

procedure ExportReaderAnnotationItems(Owner: TCustomForm; const Items: TArray<TReaderAnnotation>; const Scope: string);
var Dialog: TFileSaveDialog; StyleDialog: TForm; Styles, Formats: TComboBox; Tip: TLabel; Button: TButton;
  Text, Temporary, Extension, FilterName: string; Style, FormatIndex: Integer;
begin
  if Length(Items)=0 then begin MessageDlg('Нет записей для экспорта.',mtInformation,[mbOK],0); Exit; end;
  StyleDialog:=TReaderExportOptionsDialog.CreateNew(Owner); Dialog:=TFileSaveDialog.Create(Owner);
  try
    StyleDialog.Caption:='Экспорт заметок — оформление'; StyleDialog.Position:=poOwnerFormCenter;
    StyleDialog.PopupMode:=pmExplicit;
    if Assigned(Screen.ActiveCustomForm) then StyleDialog.PopupParent:=Screen.ActiveCustomForm else StyleDialog.PopupParent:=Owner;
    StyleDialog.BorderStyle:=bsDialog; StyleDialog.ClientWidth:=410; StyleDialog.ClientHeight:=244;
    StyleDialog.Font.Name:='Segoe UI'; StyleDialog.Font.Size:=10;
    Tip:=TLabel.Create(StyleDialog); Tip.Parent:=StyleDialog; Tip.AutoSize:=False; Tip.SetBounds(12,12,386,74); Tip.WordWrap:=True;
    Tip.Caption:=Scope+'. Оформление для HTML и DOCX сохраняет закладки, цитаты и ваши мысли.';
    Formats:=TReaderPaletteCombo.Create(StyleDialog); Formats.Parent:=StyleDialog; Formats.SetBounds(12,92,386,26);
    Formats.Items.Add('Документ Word (DOCX)'); Formats.Items.Add('Документ HTML');
    Formats.Items.Add('Обычный текст (UTF-8)'); Formats.ItemIndex:=0;
    Styles:=TReaderPaletteCombo.Create(StyleDialog); Styles.Name:='ExportStyle'; Styles.Parent:=StyleDialog; Styles.SetBounds(12,130,386,26);
    Styles.Items.Add('Строгий — компактный отчёт с разделителями');
    Styles.Items.Add('Классический — книжные заголовки и цитаты'); Styles.Items.Add('Современный — карточки с полями');
    Styles.Items.Add('Бумага — дневник с полями для размышлений'); Styles.ItemIndex:=1; Formats.OnChange:=TReaderExportOptionsDialog(StyleDialog).FormatChanged;
    Button:=TReaderPaletteButton.Create(StyleDialog); Button.Parent:=StyleDialog; Button.SetBounds(166,198,112,30);
    Button.Caption:='Продолжить'; Button.ModalResult:=mrOk; Button.Default:=True;
    Button:=TReaderPaletteButton.Create(StyleDialog); Button.Parent:=StyleDialog; Button.SetBounds(286,198,112,30);
    Button.Caption:='Отмена'; Button.ModalResult:=mrCancel; Button.Cancel:=True;
    ApplyMHLControlTheme(StyleDialog);
    if StyleDialog.ShowModal<>mrOk then Exit; Style:=Styles.ItemIndex; FormatIndex:=Formats.ItemIndex;
    Dialog.Title:='Экспорт — '+Scope;
    case FormatIndex of
      0: begin FilterName:='Документ Word (DOCX)'; Extension:='docx'; end;
      1: begin FilterName:='Документ HTML'; Extension:='html'; end;
    else begin FilterName:='Обычный текст UTF-8'; Extension:='txt'; end; end;
    Dialog.DefaultExtension:=Extension; Dialog.Options:=Dialog.Options+[fdoOverWritePrompt,fdoPathMustExist,fdoStrictFileTypes];
    with Dialog.FileTypes.Add do begin DisplayName:=FilterName; FileMask:='*.'+Extension; end;
    Dialog.FileName:='Закладки и заметки';
    // The Shell owns its file list. Do not apply a partial VCL skin to it.
    // A modern native picker follows Windows and restores our hooks on cancel.
    var SavedHooks:=TStyleManager.SystemHooks;
    TStyleManager.SystemHooks:=SavedHooks-[shDialogs];
    try
      if not Dialog.Execute(Owner.Handle) then Exit;
    finally TStyleManager.SystemHooks:=SavedHooks; end;
    Temporary:=Dialog.FileName+'.new-'+TGUID.NewGuid.ToString;
    try
      if FormatIndex=0 then TFile.WriteAllBytes(Temporary,ReaderAnnotationsDocx(Items,Style))
      else
      begin Text:=ReaderAnnotationsText(Items,FormatIndex=1,Style); TFile.WriteAllText(Temporary,Text,TEncoding.UTF8); end;
      if not MoveFileEx(PChar(Temporary),PChar(Dialog.FileName),MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
    finally if TFile.Exists(Temporary) then TFile.Delete(Temporary); end;
    MessageDlg('Экспорт завершён. Записей: '+IntToStr(Length(Items))+sLineBreak+Dialog.FileName,mtInformation,[mbOK],0);
  finally Dialog.Free; StyleDialog.Free; end;
end;

procedure TfrmBuiltinReader.ExportNotesClick(Sender: TObject);
var AllBooks: Boolean; Scope: string;
begin
  AllBooks:=(Sender is TComponent) and (TComponent(Sender).Tag=1);
  if AllBooks then Scope:='Закладки и заметки всех книг'
  else Scope:='Закладки и заметки этой книги: '+FBookTitle;
  ExportReaderAnnotationItems(Self,AnnotationItems(AllBooks),Scope);
end;

procedure TfrmBuiltinReader.QuoteNoteClick(Sender: TObject);
begin TForm(TButton(Sender).Owner).ModalResult:=mrYes; end;

procedure TfrmBuiltinReader.BookmarkClick(Sender: TObject);
var Ini: TMemIniFile; Item: TMenuItem; I, Count: Integer; Point: TPoint;
begin
  if not FReady or (FSettingsFile='') then Exit;
  FBookmarks.Items.Clear;
  Item:=TMenuItem.Create(FBookmarks); Item.Caption:='Добавить закладку здесь'; Item.OnClick:=BookmarkSaveClick;
  FBookmarks.Items.Add(Item);
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Count:=EnsureRange(Ini.ReadInteger('Bookmarks.'+FIdentity,'Count',0),0,100);
    if Count>0 then
    begin Item:=TMenuItem.Create(FBookmarks); Item.Caption:='-'; FBookmarks.Items.Add(Item); end;
    for I:=0 to Count-1 do
    begin
      Item:=TMenuItem.Create(FBookmarks); Item.Tag:=I;
      Item.Caption:=Ini.ReadString('Bookmarks.'+FIdentity,'Title'+IntToStr(I),'Закладка '+IntToStr(I+1));
      Item.OnClick:=BookmarkOpenClick; FBookmarks.Items.Add(Item);
    end;
  finally Ini.Free; end;
  Point:=Mouse.CursorPos; FBookmarks.Popup(Point.X,Point.Y);
end;

procedure TfrmBuiltinReader.BookmarkSaveClick(Sender: TObject);
var Title: string;
begin
  if not FReady then Exit;
  Title:=CurrentChapterPath;
  if ReaderPrompt(Self,'ReaderBookmarkTitlePrompt','Добавить закладку','Название (необязательно)',
    'Добавить',@Title) then AddBookmark(Title);
end;
procedure TfrmBuiltinReader.BookmarkOpenClick(Sender: TObject); begin GoToBookmark(TMenuItem(Sender).Tag); end;

procedure TfrmBuiltinReader.AddBookmark(const CustomTitle: string);
var Ini: TMemIniFile; Section, Title, Text: string; I, Count: Integer;
begin
  if not FReady or (FSettingsFile='') then Exit;
  Section:='Bookmarks.'+FIdentity;
  var Position:=VisibleReadingPosition;
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Count:=EnsureRange(Ini.ReadInteger(Section,'Count',0),0,100);
    for I:=0 to Count-1 do
      if Ini.ReadInteger(Section,'Position'+IntToStr(I),-1)=Position then
      begin FStatus.Caption:='На этой странице уже есть закладка.'; Exit; end;
    if Count>=100 then begin FStatus.Caption:='В этой книге уже сохранено 100 закладок.'; Exit; end;
    if Assigned(FPDF) then Title:='Страница '+IntToStr(FPage+1)
    else
    begin
      Text:=ReaderTextRange(FRichEdit,Position,65);
      Title:=IntToStr(Round(Position*100/Max(1,FLength)))+'% · '+Text.Replace(#13,' ').Trim;
    end;
    if CustomTitle.Trim<>'' then Title:=Copy(CustomTitle.Trim,1,256);
    Ini.WriteInteger(Section,'Position'+IntToStr(Count),Position);
    if not Assigned(FPDF) then Ini.WriteInteger(Section,'EndPosition'+IntToStr(Count),VisibleTextEnd);
    // INI values remain single-line; preserve the whole rendered page verbatim.
    Ini.WriteString(Section,'PageQuote'+IntToStr(Count),TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(PageText)).Replace(#13,'').Replace(#10,''));
    Ini.WriteString(Section,'Title'+IntToStr(Count),Title.Replace('&','&&'));
    Ini.WriteString(Section,'Created'+IntToStr(Count),DateToISO8601(TTimeZone.Local.ToUniversalTime(Now),True));
    Ini.WriteString(Section,'Place'+IntToStr(Count),CurrentChapterPath);
    Ini.WriteBool(Section,'PageText'+IntToStr(Count),Assigned(FPDF));
    Ini.WriteString('Book.'+FIdentity,'Title',FBookTitle);
    Ini.WriteInteger(Section,'Count',Count+1); SaveMemIniFileAtomically(Ini);
  finally Ini.Free; end;
  ReloadBookmarkMarkers; FPageHasBookmark:=True; FSurface.Invalidate;
  FStatus.Caption:='Закладка сохранена. Она доступна в «Закладки и заметки».';
end;

procedure TfrmBuiltinReader.ReloadBookmarkMarkers;
var Ini: TMemIniFile; Section: string; Count: Integer;
begin
  FBookmarkPositions:=nil; FPageHasBookmark:=False; if FSettingsFile='' then Exit;
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Section:='Bookmarks.'+FIdentity; Count:=EnsureRange(Ini.ReadInteger(Section,'Count',0),0,100);
    SetLength(FBookmarkPositions,Count);
    for var I:=0 to Count-1 do
    begin
      FBookmarkPositions[I]:=Ini.ReadInteger(Section,'Position'+IntToStr(I),-1);
      if FReady then
        if Assigned(FPDF) then
        begin if FBookmarkPositions[I]=FPage then FPageHasBookmark:=True; end
        else if (FBookmarkPositions[I]>=CurrentPosition) and (FBookmarkPositions[I]<FNext) then FPageHasBookmark:=True;
    end;
  finally Ini.Free; end;
end;

function TfrmBuiltinReader.BookmarkMarkerBounds: TRect;
var Width, Height, Gap: Integer;
begin
  Width:=MulDiv(15,CurrentPPI,96); Height:=MulDiv(23,CurrentPPI,96); Gap:=MulDiv(8,CurrentPPI,96);
  Result:=Rect(FSurface.ClientWidth-Gap-Width,Gap,FSurface.ClientWidth-Gap,Gap+Height);
end;

procedure TfrmBuiltinReader.PaintBookmarkMarker(Canvas: TCanvas);
var R: TRect; Color: TColor;
begin
  if not FPageHasBookmark then Exit; R:=BookmarkMarkerBounds;
  Color:=RGB(113,130,145); if FNight then Color:=RGB(154,173,190);
  Canvas.Brush.Color:=Color; Canvas.Pen.Color:=Color; Canvas.Pen.Width:=1;
  Canvas.Polygon([Point(R.Left,R.Top),Point(R.Right,R.Top),Point(R.Right,R.Bottom),
    Point((R.Left+R.Right) div 2,R.Bottom-R.Width div 2),Point(R.Left,R.Bottom)]);
end;

function TfrmBuiltinReader.BookmarkContext(Index: Integer): string;
var Ini: TMemIniFile; Section, Encoded: string; Position, Finish: Integer;
begin
  Result:=''; if FSettingsFile='' then Exit;
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Section:='Bookmarks.'+FIdentity;
    if (Index<0) or (Index>=EnsureRange(Ini.ReadInteger(Section,'Count',0),0,100)) then Exit;
    Encoded:=Ini.ReadString(Section,'PageQuote'+IntToStr(Index),'');
    if Encoded<>'' then Exit(TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(Encoded)));
    Position:=Ini.ReadInteger(Section,'Position'+IntToStr(Index),-1);
    if not FReady or (Position<0) or (Position>=FLength) then Exit;
    if Assigned(FPDF) then begin if FPDF.IsPageCached(Position) then Result:=FPDF.TextRange(Position,0,MaxInt); Exit; end;
    Finish:=Ini.ReadInteger(Section,'EndPosition'+IntToStr(Index),0);
    if (Finish<=Position) or (Finish>FLength) then
    begin
      var FirstBreak: Integer;
      Finish:=MeasureGlobalPage(Position,FirstBreak);
    end;
    Result:=ReaderTextRange(FRichEdit,Position,Max(0,Finish-Position));
  finally Ini.Free; end;
end;

procedure TfrmBuiltinReader.GoToBookmark(Index: Integer);
var Ini: TMemIniFile; Position, Count: Integer; Section: string;
begin
  if not FReady or (FSettingsFile='') then Exit;
  Section:='Bookmarks.'+FIdentity; Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Count:=EnsureRange(Ini.ReadInteger(Section,'Count',0),0,100);
    if (Index<0) or (Index>=Count) then Exit;
    Position:=Ini.ReadInteger(Section,'Position'+IntToStr(Index),0);
    NavigateTo(Position);
  finally Ini.Free; end;
end;

procedure TfrmBuiltinReader.SearchClick(Sender: TObject);
begin
  if FInterfaceHidden then InterfaceClick(nil)
  else if FSearchPanel.Visible then
  begin SearchCloseClick(Sender); Exit; end;
  FSearchPanel.Visible:=True;
  FSearch.SetFocus;
end;

procedure TfrmBuiltinReader.SearchKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key=VK_ESCAPE then begin SearchCloseClick(Sender); Key:=0; Exit; end;
  if (Key<>VK_RETURN) or (FSearch.Text='') then Exit;
  FindText(FSearch.Text,ssShift in Shift);
  Key:=0;
end;

procedure TfrmBuiltinReader.FindText(const Query: string; Backward: Boolean);
var P, Start, MatchPage: Integer; RepeatQuery: Boolean;
begin
  StopSearch;
  if not FReady or (Query='') then Exit;
  if Assigned(FPDF) and not FPDF.HasTextSearch then
  begin ShowSearchStatus('В этом формате нет текстового слоя. Поиск недоступен.'); Exit; end;
  FSearchStatus:='';
  RepeatQuery:=FSearchQuery=Query;
  FSearchQuery:=Copy(Query,1,1024); FSearch.Text:=FSearchQuery;
  FSearchBackward:=Backward;
  if Assigned(FPDF) then
  begin
    FSearchPage:=FPage; FSearchStart:=0; FSearchVisited:=0;
    if Backward then FSearchStart:=-1;
    if RepeatQuery and (FPDFQuery=FSearchQuery) and (FPDFMatchPage>=FPage) and (FPDFMatchPage<FPage+Length(FPDFPageViews)) then
    begin
      FSearchPage:=FPDFMatchPage;
      if Backward then
      begin
        FSearchStart:=FPDFMatchIndex-1;
        if FPDFMatchIndex=0 then
        begin FSearchPage:=(FPDFMatchPage+FPDF.PageCount-1) mod FPDF.PageCount; FSearchStart:=-1; end;
      end
      else FSearchStart:=FPDFMatchIndex+1;
    end;
    ShowSearchStatus('Поиск в PDF… Esc — отменить'); FSearchTimer.Enabled:=True;
  end
  else
  begin
    Start:=CurrentPosition;
    MatchPage:=TextMatchPagePosition(FTextMatch);
    if RepeatQuery and (MatchPage>=CurrentPosition) and (MatchPage<FNext) then
      if Backward then Start:=FTextMatch else Start:=FTextMatch+Max(1,FTextMatchLength);
    if Backward then
    begin
      P:=FindTextRange(FSearchQuery,Start,0,True);
      if P<0 then P:=FindTextRange(FSearchQuery,FLength,0,True);
    end
    else
    begin
      P:=FindTextRange(FSearchQuery,Start,FLength,False);
      if P<0 then P:=FindTextRange(FSearchQuery,0,FLength,False);
    end;
    if P>=0 then
    begin
      ShowTextMatch(P,Length(FSearchQuery));
      ShowSearchStatus('Найдено · Enter / F3 — следующий результат · Shift+F3 — предыдущий');
    end
    else
    begin
      FTextMatch:=-1; FTextMatchLength:=0;
      RenderPage; ShowSearchStatus('Текст не найден.');
    end;
  end;
end;

procedure TfrmBuiltinReader.SearchPreviousClick(Sender: TObject);
begin FindText(FSearch.Text,True); end;
procedure TfrmBuiltinReader.SearchNextClick(Sender: TObject);
begin FindText(FSearch.Text); end;
procedure TfrmBuiltinReader.SearchCloseClick(Sender: TObject);
var Repaint: Boolean;
begin
  Repaint:=(FSearchQuery<>'') or (FSearchStatus<>'') or SearchRunning;
  StopSearch;
  FSearchQuery:=''; FSearchStatus:='';
  FTextMatch:=-1; FTextMatchLength:=0;
  FPDFQuery:=''; FPDFMatchPage:=-1; FPDFMatchIndex:=0; FPDFRects:=nil;
  FInterfaceSearch:=False;
  FSearchPanel.Visible:=False;
  if Repaint then RenderPage;
  if FSurface.CanFocus then FSurface.SetFocus;
end;

procedure TfrmBuiltinReader.SetSearchOptions(MatchCase, WholeWord, AllMatches: Boolean);
begin
  StopSearch; FSearchStatus:='';
  FUpdatingSearch:=True;
  try FSearchCase.Checked:=MatchCase; FSearchWord.Checked:=WholeWord; FSearchAll.Checked:=AllMatches;
  finally FUpdatingSearch:=False; end;
  FTextMatch:=-1; FTextMatchLength:=0; FPDFMatchPage:=-1; FPDFQuery:='';
  RenderPage;
end;

procedure TfrmBuiltinReader.SearchOptionsClick(Sender: TObject);
begin
  if FUpdatingSearch then Exit;
  if Sender=FSearchAll then begin RenderPage; Exit; end;
  StopSearch; FSearchStatus:=''; FTextMatch:=-1; FTextMatchLength:=0; FPDFMatchPage:=-1; FPDFQuery:='';
  FSearchQuery:=''; if FSearch.Text<>'' then FindText(FSearch.Text) else RenderPage;
end;

procedure TfrmBuiltinReader.SetHighlightColor(Value: TColor);
begin FHighlightColor:=ColorToRGB(Value); RenderPage; end;
procedure TfrmBuiltinReader.SearchColorClick(Sender: TObject);
var Dialog: TColorDialog;
begin
  Dialog:=TColorDialog.Create(Self);
  try Dialog.Color:=FHighlightColor; if Dialog.Execute then SetHighlightColor(Dialog.Color);
  finally Dialog.Free; end;
end;

procedure TfrmBuiltinReader.StopSearch;
begin
  if FSearchTimer.Enabled then FSearchStatus:='';
  FSearchTimer.Enabled:=False;
end;
procedure TfrmBuiltinReader.ShowSearchStatus(const Text: string);
begin FSearchStatus:=Text; FStatus.Caption:=Text; end;
function TfrmBuiltinReader.SearchRunning: Boolean;
begin Result:=FSearchTimer.Enabled; end;

procedure TfrmBuiltinReader.SearchTick(Sender: TObject);
var Match: TPDFMatch;
begin
  if FClosing or not Assigned(FPDF) then begin StopSearch; Exit; end;
  try
    if FPDF.FindOnPage(FSearchPage,FSearchQuery,FSearchStart,Match,
      FSearchCase.Checked,FSearchWord.Checked,FSearchBackward) then
    begin
      StopSearch; FPDFQuery:=FSearchQuery; FPDFMatchPage:=FSearchPage;
      FPDFMatchIndex:=Match.Index; FPDFRects:=Match.Rects;
      // A new match on the current page must repaint without counting a page move.
      if not ContinuousReading and (FSearchPage>=FPage) and
        (FSearchPage<FPage+Length(FPDFPageViews)) then RenderPage else NavigateTo(FSearchPage);
      ShowSearchStatus('Найдено на странице '+IntToStr(FSearchPage+1)+' · Enter — следующее');
      Exit;
    end;
    Inc(FSearchVisited);
    if FSearchVisited>FPDF.PageCount then
    begin StopSearch; ShowSearchStatus('Текст не найден. В PDF из сканов поиск требует текстового слоя.'); Exit; end;
    if FSearchBackward then
    begin FSearchPage:=(FSearchPage+FPDF.PageCount-1) mod FPDF.PageCount; FSearchStart:=-1; end
    else begin FSearchPage:=(FSearchPage+1) mod FPDF.PageCount; FSearchStart:=0; end;
    ShowSearchStatus(Format('Поиск в PDF · %d из %d страниц · Esc — отменить',[FSearchVisited,FPDF.PageCount]));
  except on E: Exception do begin StopSearch; ShowSearchStatus('Не удалось выполнить поиск: '+E.Message); end; end;
end;

function TfrmBuiltinReader.ChapterCount: Integer;
begin Result:=FChapters.Items.Count; end;
procedure TfrmBuiltinReader.GoToChapter(Index: Integer);
begin
  if (Index<0) or (Index>=FChapters.Items.Count) then Exit;
  FChapters.ItemIndex:=Index; ChapterClick(nil);
end;

procedure TfrmBuiltinReader.SetTypography(const FontName: string; LinePercent, Margin: Integer);
var SelectedFont: string; Ini: TMemIniFile;
begin
  if FontName.Trim<>'' then
  begin
    SelectedFont:=AvailableReaderFont(Copy(FontName.Trim,1,100));
    if (SelectedFont<>FFontName) and (FSettingsFile<>'') then
    begin
      Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
      try
        Ini.WriteString('Reader','FontName',SelectedFont);
        SaveMemIniFileAtomically(Ini);
      finally Ini.Free; end;
    end;
    FFontName:=SelectedFont;
  end;
  FLinePercent:=EnsureRange(LinePercent,100,180); FMargin:=EnsureRange(Margin,12,80);
  FTypographyDirty:=True; InvalidateLayout;
end;

procedure TfrmBuiltinReader.SetMaxTextWidth(Value: Integer);
begin
  if Value=0 then FMaxTextWidth:=0 else FMaxTextWidth:=EnsureRange(Value,320,1600);
  InvalidateLayout;
end;

procedure TfrmBuiltinReader.ThemeColorsClick(Sender: TObject);
var Dialog: TForm; ParentDialog: TCustomForm;
  BackgroundBox, TextBox, ProgressBox, TitleBox, SubtitleBox: TReaderPaletteColorBox;
  Info: TLabel; ProgressColor: TColor;
  HeadingsChanged, ThemeChanged: Boolean;
  function ColorChoice(const Caption: string; Top: Integer; Selected: TColor): TReaderPaletteColorBox;
  var LabelText: TLabel;
  begin
    LabelText:=TLabel.Create(Dialog); LabelText.Parent:=Dialog;
    LabelText.SetBounds(16,Top+4,98,22); LabelText.Caption:=Caption;
    Result:=TReaderPaletteColorBox.Create(Dialog); Result.Parent:=Dialog;
    Result.SetBounds(116,Top,218,26);
    Result.Configure(Selected);
    LabelText.FocusControl:=Result;
  end;
  procedure AddButton(const Caption: string; Left, ModalResult: Integer);
  var Button: TButton;
  begin
    Button:=TReaderPaletteButton.Create(Dialog); Button.Parent:=Dialog;
    Button.SetBounds(Left,250,86,26); Button.Caption:=Caption; Button.ModalResult:=ModalResult;
    Button.Default:=ModalResult=mrOk; Button.Cancel:=ModalResult=mrCancel;
  end;
begin
  ParentDialog:=GetParentForm(TControl(Sender));
  Dialog:=TForm.CreateNew(ParentDialog);
  try
    Dialog.Name:='ReaderThemeColorsDialog';
    Dialog.PopupMode:=pmExplicit; Dialog.PopupParent:=ParentDialog;
    Dialog.Caption:='Цвета темы «'+FThemes.Text+'»';
    Dialog.BorderStyle:=bsDialog; Dialog.Position:=poOwnerFormCenter;
    Dialog.ClientWidth:=350; Dialog.ClientHeight:=291; Dialog.Font.Assign(Font);
    BackgroundBox:=ColorChoice('&Фон',16,FThemeBackgrounds[FTheme]);
    BackgroundBox.Name:='ReaderThemeBackgroundColor';
    TextBox:=ColorChoice('&Текст',50,FThemeTexts[FTheme]);
    TextBox.Name:='ReaderThemeTextColor';
    TitleBox:=ColorChoice('Заголовки',84,FHeadingColors[FTheme,0]);
    TitleBox.Name:='ReaderThemeHeadingColor';
    SubtitleBox:=ColorChoice('Подзаголовки',118,FHeadingColors[FTheme,1]);
    SubtitleBox.Name:='ReaderThemeSubheadingColor';
    ProgressBox:=ColorChoice('&Полоса чтения',152,FThemeProgress[FTheme]);
    ProgressBox.Name:='ReaderThemeProgressColor';
    Info:=TLabel.Create(Dialog); Info.Parent:=Dialog; Info.AutoSize:=False; Info.WordWrap:=True;
    Info.SetBounds(16,189,318,55);
    Info.Caption:='Все цвета сохраняются для выбранной темы. Для произвольного оттенка выберите «Другой цвет…».';
    AddButton('Применить',156,mrOk); AddButton('Отмена',248,mrCancel);
    ApplyWindowPalette(Dialog);
    if Dialog.ShowModal=mrOk then
    begin
      ProgressColor:=NormalizeReaderThemeColor(ProgressBox.Selected);
      if FThemeProgress[FTheme]<>ProgressColor then
      begin
        FThemeProgress[FTheme]:=ProgressColor;
        Include(FChangedThemeColors[FTheme],rtcProgress);
        FProgressLine.Invalidate;
      end;
      HeadingsChanged:=UpdateHeadingColor(TitleBox.Selected,False);
      if UpdateHeadingColor(SubtitleBox.Selected,True) then HeadingsChanged:=True;
      ThemeChanged:=(FThemeBackgrounds[FTheme]<>NormalizeReaderThemeColor(BackgroundBox.Selected)) or
        (FThemeTexts[FTheme]<>NormalizeReaderThemeColor(TextBox.Selected));
      if ThemeChanged then SetThemeColors(BackgroundBox.Selected,TextBox.Selected)
      else if HeadingsChanged then InvalidateLayout;
      ApplyWindowPalette(ParentDialog);
    end;
  finally Dialog.Free; end;
end;

procedure TfrmBuiltinReader.LayoutChoiceChanged(Sender: TObject);
var Choice: TComboBox; Item: TComponent; Pages: Boolean;
begin
  Choice:=TComboBox(Sender);
  Pages:=Choice.ItemIndex<>Ord(rplContinuous);
  for var Name in TArray<string>.Create('cbReaderPageTurn','cbReaderPageAppearance','ReaderShowFootnotes',
    'ReaderInspectionPercent','ReaderInspectionHold','ReaderChapterNewPage','ReaderSubchapterNewPage',
    'ReaderEnlargeOpeningCover') do
  begin
    Item:=Choice.Owner.FindComponent(Name);
    if Item is TControl then TControl(Item).Enabled:=Pages;
  end;
  Item:=Choice.Owner.FindComponent('ReaderRasterScale');
  if Item is TControl then TControl(Item).Enabled:=not Pages;
end;

type
  TReaderTextAppearanceDialog = class(TForm)
  public
    SettingsFile: string;
    FontBox: TComboBox;
    FontNames: TStrings;
    procedure RefreshFontChoices(const Selected: string);
    procedure ManageFontsClick(Sender: TObject);
  end;

procedure TReaderTextAppearanceDialog.RefreshFontChoices(const Selected: string);
begin
  FontBox.Items.BeginUpdate;
  try
    ReaderFontChoices(FontNames,FontBox.Items,Selected,SettingsFile);
    FontBox.ItemIndex:=FontNames.IndexOf(Selected);
    if (FontBox.ItemIndex<0) and (FontNames.Count>0) then FontBox.ItemIndex:=0;
  finally FontBox.Items.EndUpdate; end;
  SendMessage(FontBox.Handle,CB_SETDROPPEDWIDTH,MulDiv(320,CurrentPPI,96),0);
end;

procedure TReaderTextAppearanceDialog.ManageFontsClick(Sender: TObject);
var Selected: string;
begin
  Selected:='';
  if FontBox.ItemIndex>=0 then Selected:=FontNames[FontBox.ItemIndex];
  ManageReaderFonts(Self,SettingsFile,Selected);
  RefreshFontChoices(Selected);
end;

procedure TfrmBuiltinReader.StyleClick(Sender: TObject);
var Dialog: TForm; TextDialog: TReaderTextAppearanceDialog;
  FontBox, SizeBox, SpacingBox, MarginBox, WidthBox, ZoomBox, InitialBox, LayoutBox, TurnBox, AppearanceBox,
    RasterScaleBox, InitialRasterScaleBox: TReaderPaletteCombo;
  FontNames: TStringList; LabelText: TLabel; Button: TButton; WidthText: string;
  FormattingBox, NotesBox, InitialCheck, HoldCheck, SelectionCheck: TCheckBox;
  ChapterTicksBox, FullScreenProgressBox: TCheckBox;
  ChapterPageBox, SubchapterPageBox, CoverBox: TCheckBox;
  Content: TWinControl;
  ExtraRow, ReadingZoom, DialogPPI: Integer;
  function Px(Value: Integer): Integer;
  begin Result:=MulDiv(Value,DialogPPI,96); end;
  procedure InitAppearance(Height: Integer);
  var Scroll: TScrollBox; WorkHeight: Integer;
  begin
    DialogPPI:=PixelsPerInch;
    Dialog.ScaleForPPI(DialogPPI);
    Dialog.Font.Assign(Font);
    Dialog.ClientWidth:=Px(390);
    WorkHeight:=Max(Px(150),Monitor.WorkareaRect.Height-Px(64));
    Dialog.ClientHeight:=Min(Px(Height),WorkHeight);
    Content:=Dialog;
    if Px(Height)>WorkHeight then
    begin
      Dialog.ClientWidth:=Dialog.ClientWidth+Px(20);
      Scroll:=TScrollBox.Create(Dialog);
      Scroll.Parent:=Dialog;
      Scroll.Align:=alClient;
      Scroll.BorderStyle:=bsNone;
      Scroll.HorzScrollBar.Visible:=False;
      Scroll.VertScrollBar.Tracking:=True;
      Content:=Scroll;
    end;
  end;
  procedure Place(Control: TControl; Left, Top, Width, Height: Integer);
  begin Control.SetBounds(Px(Left),Px(Top),Px(Width),Px(Height)); end;
  function NumericChoices(First, Last, Step: Integer): string;
  var Value: Integer;
  begin
    Result:='';
    Value:=First;
    while Value<=Last do
    begin
      Result:=Result+IntToStr(Value)+#13;
      Inc(Value,Step);
    end;
  end;
  procedure AddLabel(const Text: string; Top: Integer);
  begin LabelText:=TLabel.Create(Dialog); LabelText.Parent:=Content; Place(LabelText,16,Top,126,22); LabelText.Caption:=Text; end;
  function Choice(Top: Integer): TReaderPaletteCombo;
  begin Result:=TReaderPaletteCombo.Create(Dialog); Result.Parent:=Content; Place(Result,146,Top,228,26); Result.Style:=csOwnerDrawFixed; end;
  procedure AddProgressChecks(Top: Integer);
  begin
    ChapterTicksBox:=TReaderPaletteCheckBox.Create(Dialog);
    ChapterTicksBox.Name:='ReaderShowChapterTicks';
    ChapterTicksBox.Parent:=Content;
    Place(ChapterTicksBox,16,Top,136,22);
    ChapterTicksBox.Caption:='Засечки глав';
    ChapterTicksBox.Hint:='Отмечать начало глав на полосе чтения';
    ChapterTicksBox.ShowHint:=True;
    ChapterTicksBox.Checked:=FShowChapterTicks;

    FullScreenProgressBox:=TReaderPaletteCheckBox.Create(Dialog);
    FullScreenProgressBox.Name:='ReaderShowFullScreenProgress';
    FullScreenProgressBox.Parent:=Content;
    Place(FullScreenProgressBox,154,Top,180,22);
    FullScreenProgressBox.Caption:='Полоса в полном экране';
    FullScreenProgressBox.Checked:=FShowFullScreenProgress;
  end;
  procedure AddThemeColorsButton(Top: Integer);
  var Colors: TButton;
  begin
    Colors:=TReaderPaletteButton.Create(Dialog); Colors.Parent:=Content;
    Colors.Name:='ReaderThemeColors';
    Place(Colors,16,Top,126,26); Colors.Caption:='Цвета темы…';
    Colors.OnClick:=ThemeColorsClick;
  end;
  procedure ApplyProgressChecks;
  begin
    if FShowFullScreenProgress<>FullScreenProgressBox.Checked then
    begin
      FShowFullScreenProgress:=FullScreenProgressBox.Checked;
      UpdateProgressVisibility;
    end;
    if FShowChapterTicks<>ChapterTicksBox.Checked then
    begin
      FShowChapterTicks:=ChapterTicksBox.Checked;
      FProgressLine.Invalidate;
    end;
  end;
begin
  if Assigned(FPDF) then
  begin
    Dialog:=TForm.CreateNew(Self);
    try
      Dialog.Name:='ReaderAppearanceDialog';
      Dialog.PopupMode:=pmExplicit; Dialog.PopupParent:=Self;
      Dialog.Caption:='Вид страниц'; Dialog.BorderStyle:=bsDialog; Dialog.Position:=poOwnerFormCenter;
      ExtraRow:=0; RasterScaleBox:=nil; InitialRasterScaleBox:=nil;
      if RasterFitsScrollWidth then ExtraRow:=88;
      InitAppearance(348+ExtraRow);
      AddLabel('Режим чтения',20); LayoutBox:=Choice(16); LayoutBox.Name:='cbReaderPageLayout';
      LayoutBox.Items.Text:='Одна страница'+#13+'Две страницы'+#13+'Автоматически по ширине'+#13+'Плавная прокрутка';
      LayoutBox.ItemIndex:=Ord(FPageLayout);
      if ExtraRow>0 then
      begin
        AddLabel('Масштаб изображений',54);
        LabelText.AutoSize:=False; LabelText.WordWrap:=True; Place(LabelText,16,54,122,34);
        RasterScaleBox:=Choice(54); RasterScaleBox.Name:='ReaderRasterScale';
        RasterScaleBox.Items.Text:='По ширине окна'+#13+'Исходный (100%)';
        ReadingZoom:=FZoom; if FInspect then ReadingZoom:=FInspectZoom;
        if ReadingZoom<>100 then RasterScaleBox.Items.Add(Format('%d%% ширины окна',[ReadingZoom]));
        if FOriginalRasterScale then RasterScaleBox.ItemIndex:=1
        else if ReadingZoom<>100 then RasterScaleBox.ItemIndex:=2 else RasterScaleBox.ItemIndex:=0;
        AddLabel('Новые изображения',92);
        LabelText.AutoSize:=False; LabelText.WordWrap:=True; Place(LabelText,16,92,122,34);
        InitialRasterScaleBox:=Choice(92); InitialRasterScaleBox.Name:='ReaderInitialRasterScale';
        InitialRasterScaleBox.Items.Text:='По ширине окна'+#13+'Исходный (100%)'+#13+'Как в предыдущей книге';
        InitialRasterScaleBox.ItemIndex:=Ord(FInitialRasterScale);
        InitialRasterScaleBox.ShowHint:=True;
        InitialRasterScaleBox.Hint:='Начальный масштаб новых комиксов и отдельных изображений в плавной прокрутке. Уже открывавшиеся книги сохраняют свой масштаб.';
      end;
      AddLabel('Временный зум',58+ExtraRow); ZoomBox:=Choice(54+ExtraRow);
      ZoomBox.Name:='ReaderInspectionPercent'; ZoomBox.ShowHint:=True;
      ZoomBox.Hint:='Приближение изображения мышью в постраничном режиме, в процентах от текущего масштаба.';
      ZoomBox.SetDeferredChoices(NumericChoices(120,300,10),IntToStr(FInspectionPercent));
      AddLabel('Перелистывать',96+ExtraRow); TurnBox:=Choice(92+ExtraRow); TurnBox.Name:='cbReaderPageTurn';
      TurnBox.Items.Text:='Парами страниц'+#13+'Со сдвигом на одну'; TurnBox.ItemIndex:=Ord(FPageTurn);
      AddLabel('Стиль страниц',134+ExtraRow); AppearanceBox:=Choice(130+ExtraRow); AppearanceBox.Name:='cbReaderPageAppearance';
      AppearanceBox.Items.Text:='Плоские страницы'+#13+'Объёмная книга'; AppearanceBox.ItemIndex:=Ord(FPageAppearance);
      LabelText:=TLabel.Create(Dialog); LabelText.Parent:=Content; LabelText.AutoSize:=False;
      Place(LabelText,16,166+ExtraRow,358,54); LabelText.WordWrap:=True;
      if Assigned(RasterScaleBox) then
        LabelText.Caption:='Масштаб изображений — для плавной прокрутки. У уже открывавшейся книги остаётся её масштаб. Временный зум — для чтения по страницам.'
      else LabelText.Caption:='Временный зум доступен при чтении по страницам. На странице с текстом мышь выделяет текст для копирования.';
      HoldCheck:=TReaderPaletteCheckBox.Create(Dialog); HoldCheck.Parent:=Content;
      HoldCheck.Name:='ReaderInspectionHold'; Place(HoldCheck,16,224+ExtraRow,320,28);
      HoldCheck.Caption:='Приближение при удержании'; HoldCheck.Checked:=FInspectionHold;
      HoldCheck.ShowHint:=True; HoldCheck.Hint:='Отпускание кнопки возвращает прежний масштаб. Без галочки возвращает повторный щелчок.';
      SelectionCheck:=TReaderPaletteCheckBox.Create(Dialog); SelectionCheck.Parent:=Content; Place(SelectionCheck,16,254+ExtraRow,320,28);
      SelectionCheck.Caption:='Выделять текст мышью'; SelectionCheck.Checked:=FSelectionEnabled;
      AddProgressChecks(283+ExtraRow); AddThemeColorsButton(310+ExtraRow);
      Button:=TReaderPaletteButton.Create(Dialog); Button.Parent:=Content; Place(Button,172,310+ExtraRow,98,26); Button.Caption:='Применить'; Button.Default:=True; Button.ModalResult:=mrOk;
      Button:=TReaderPaletteButton.Create(Dialog); Button.Parent:=Content; Place(Button,276,310+ExtraRow,98,26); Button.Caption:='Отмена'; Button.Cancel:=True; Button.ModalResult:=mrCancel;
      LayoutBox.OnChange:=LayoutChoiceChanged; LayoutChoiceChanged(LayoutBox);
      ApplyWindowPalette(Dialog);
      if Dialog.ShowModal=mrOk then
      begin
        ApplyProgressChecks;
        if Assigned(InitialRasterScaleBox) and (InitialRasterScaleBox.ItemIndex>=0) then
        begin
          FInitialRasterScaleChanged:=FInitialRasterScaleChanged or
            (Ord(FInitialRasterScale)<>InitialRasterScaleBox.ItemIndex);
          FInitialRasterScale:=TReaderInitialRasterScale(InitialRasterScaleBox.ItemIndex);
        end;
        if ZoomBox.Enabled then
        begin
          SetInspectionPercent(StrToIntDef(ZoomBox.Text,150));
          SetInspectionHold(HoldCheck.Checked);
        end;
        SetSelectionEnabled(SelectionCheck.Checked);
        SetPageAppearance(TReaderPageAppearance(EnsureRange(AppearanceBox.ItemIndex,0,1)));
        var Layout:=TReaderPageLayout(EnsureRange(LayoutBox.ItemIndex,0,Ord(High(TReaderPageLayout))));
        var Turn:=TReaderPageTurn(EnsureRange(TurnBox.ItemIndex,0,1));
        var LayoutChanged:=(FPageLayout<>Layout) or (FPageTurn<>Turn);
        ApplyPageLayout(Layout);
        FPageTurn:=Turn;
        if Assigned(RasterScaleBox) and ContinuousReading then
        begin
          var OriginalScale:=RasterScaleBox.ItemIndex=1;
          LayoutChanged:=LayoutChanged or (FOriginalRasterScale<>OriginalScale);
          FOriginalRasterScale:=OriginalScale;
          if (RasterScaleBox.ItemIndex=0) and (FZoom<>100) then
          begin FZoom:=100; LayoutChanged:=True; end;
        end;
        if LayoutChanged then InvalidateLayout;
      end;
    finally Dialog.Free; end;
    if FSurface.CanFocus then FSurface.SetFocus;
    Exit;
  end;
  TextDialog:=TReaderTextAppearanceDialog.CreateNew(Self); Dialog:=TextDialog; FontNames:=TStringList.Create;
  try
    Dialog.DisableAlign;
    Dialog.Name:='ReaderAppearanceDialog';
    Dialog.PopupMode:=pmExplicit; Dialog.PopupParent:=Self;
    Dialog.Caption:='Текст и оформление'; Dialog.BorderStyle:=bsDialog; Dialog.Position:=poOwnerFormCenter;
    ExtraRow:=34;
    InitAppearance(521+ExtraRow);
    AddLabel('Шрифт / размер',20); FontBox:=Choice(16); FontBox.Width:=Px(172);
    FontBox.Name:='ReaderFontFamily'; FontBox.DropDownCount:=12;
    TextDialog.SettingsFile:=FSettingsFile; TextDialog.FontNames:=FontNames; TextDialog.FontBox:=FontBox;
    SizeBox:=TReaderPaletteCombo.Create(Dialog); SizeBox.Parent:=Content; Place(SizeBox,326,16,48,26); SizeBox.Style:=csOwnerDrawFixed;
    SizeBox.Hint:='Размер шрифта'; SizeBox.ShowHint:=True;
    SizeBox.SetDeferredChoices(NumericChoices(ReaderMinFontSize,ReaderMaxFontSize,1),IntToStr(FFontSize));
    Button:=TReaderPaletteButton.Create(Dialog); Button.Parent:=Content;
    Button.Name:='ReaderManageFonts'; Place(Button,16,48,358,26);
    Button.Caption:='Добавить или убрать шрифты…'; Button.Enabled:=FSettingsFile<>'';
    Button.OnClick:=TextDialog.ManageFontsClick;
    TextDialog.RefreshFontChoices(FFontName);
    AddLabel('Интервал, %',58+ExtraRow); SpacingBox:=Choice(54+ExtraRow);
    SpacingBox.SetDeferredChoices(NumericChoices(100,180,10),IntToStr(FLinePercent));
    AddLabel('Поля, пикс.',96+ExtraRow); MarginBox:=Choice(92+ExtraRow);
    MarginBox.SetDeferredChoices('12'+#13+'20'+#13+'24'+#13+'32'+#13+'40'+#13+'48'+#13+'64'+#13+'80',IntToStr(FMargin));
    AddLabel('Ширина, пикс.',134+ExtraRow); WidthBox:=Choice(130+ExtraRow);
    if FMaxTextWidth=0 then WidthText:='Вся ширина' else WidthText:=IntToStr(FMaxTextWidth);
    WidthBox.SetDeferredChoices('Вся ширина'+#13+'320'+#13+'640'+#13+'800'+#13+'960'+#13+'1120'+#13+'1280'+#13+'1600',WidthText);
    AddLabel('Режим чтения',172+ExtraRow); LayoutBox:=Choice(168+ExtraRow); LayoutBox.Name:='cbReaderPageLayout';
    LayoutBox.Items.Text:='Одна страница'+#13+'Две страницы'+#13+'Автоматически по ширине'+#13+'Плавная прокрутка';
    LayoutBox.ItemIndex:=Ord(FPageLayout);
    LayoutBox.ShowHint:=True; LayoutBox.Hint:='Одна или две страницы. В узком окне остаётся одна страница; ширина выше задаёт предел для каждой страницы.';
    AddLabel('Перелистывать',210+ExtraRow); TurnBox:=Choice(206+ExtraRow); TurnBox.Name:='cbReaderPageTurn';
    TurnBox.Items.Text:='Парами страниц'+#13+'Со сдвигом на одну'; TurnBox.ItemIndex:=Ord(FPageTurn);
    AddLabel('С новой страницы',242+ExtraRow);
    ChapterPageBox:=TReaderPaletteCheckBox.Create(Dialog); ChapterPageBox.Parent:=Content;
    ChapterPageBox.Name:='ReaderChapterNewPage'; Place(ChapterPageBox,146,238+ExtraRow,75,26);
    ChapterPageBox.Caption:='Главы'; ChapterPageBox.Checked:=FChapterNewPage;
    SubchapterPageBox:=TReaderPaletteCheckBox.Create(Dialog); SubchapterPageBox.Parent:=Content;
    SubchapterPageBox.Name:='ReaderSubchapterNewPage'; Place(SubchapterPageBox,226,238+ExtraRow,108,26);
    SubchapterPageBox.Caption:='Подглавы'; SubchapterPageBox.Checked:=FSubchapterNewPage;
    Inc(ExtraRow,30);
    FormattingBox:=TReaderPaletteCheckBox.Create(Dialog); FormattingBox.Parent:=Content; Place(FormattingBox,16,242+ExtraRow,358,26);
    FormattingBox.Caption:='Оформление книги: заголовки, стихи, цитаты'; FormattingBox.Checked:=FBookFormatting;
    NotesBox:=TReaderPaletteCheckBox.Create(Dialog); NotesBox.Parent:=Content; Place(NotesBox,16,272+ExtraRow,320,26);
    NotesBox.Name:='ReaderShowFootnotes';
    NotesBox.Caption:='Сноски внизу при перелистывании'; NotesBox.Checked:=FShowFootnotes;
    NotesBox.Hint:='Всплывающие подсказки на номерах сносок работают и без нижней панели.';
    NotesBox.ShowHint:=True;
    InitialCheck:=TReaderPaletteCheckBox.Create(Dialog); InitialCheck.Parent:=Content; Place(InitialCheck,16,302+ExtraRow,320,26);
    InitialCheck.Caption:='Выделять первые буквы абзацев'; InitialCheck.Checked:=FInitialsMode<>rimNone;
    AddLabel('Где выделять',336+ExtraRow); InitialBox:=Choice(332+ExtraRow);
    InitialBox.Items.Text:='В начале главы'+#13+'В каждом абзаце';
    InitialBox.ItemIndex:=Max(0,Ord(FInitialsMode)-1);
    AddLabel('Стиль страниц',408+ExtraRow); AppearanceBox:=Choice(404+ExtraRow); AppearanceBox.Name:='cbReaderPageAppearance';
    AppearanceBox.Items.Text:='Плоские страницы'+#13+'Объёмная книга'; AppearanceBox.ItemIndex:=Ord(FPageAppearance);
    SelectionCheck:=TReaderPaletteCheckBox.Create(Dialog); SelectionCheck.Parent:=Content; Place(SelectionCheck,16,368+ExtraRow,194,28);
    SelectionCheck.Caption:='Выделять текст мышью'; SelectionCheck.Checked:=FSelectionEnabled;
    CoverBox:=TReaderPaletteCheckBox.Create(Dialog); CoverBox.Parent:=Content;
    CoverBox.Name:='ReaderEnlargeOpeningCover'; Place(CoverBox,216,368+ExtraRow,158,28);
    CoverBox.Caption:='Крупная обложка'; CoverBox.Checked:=FEnlargeOpeningCover;
    CoverBox.Hint:='Вписывать обложку в первую страницу при перелистывании с сохранением пропорций.';
    CoverBox.ShowHint:=True;
    AddProgressChecks(432+ExtraRow); AddThemeColorsButton(459+ExtraRow);
    Button:=TReaderPaletteButton.Create(Dialog); Button.Parent:=Content; Place(Button,172,459+ExtraRow,98,26); Button.Caption:='Применить'; Button.Default:=True; Button.ModalResult:=mrOk;
    Button:=TReaderPaletteButton.Create(Dialog); Button.Parent:=Content; Place(Button,276,459+ExtraRow,98,26); Button.Caption:='Отмена'; Button.Cancel:=True; Button.ModalResult:=mrCancel;
    LayoutBox.OnChange:=LayoutChoiceChanged; LayoutChoiceChanged(LayoutBox);
    Dialog.EnableAlign;
    ApplyWindowPalette(Dialog);
    if Dialog.ShowModal=mrOk then
    begin
      ApplyProgressChecks;
      SetPageAppearance(TReaderPageAppearance(EnsureRange(AppearanceBox.ItemIndex,0,1)));
      SetSelectionEnabled(SelectionCheck.Checked);
      var Layout:=TReaderPageLayout(EnsureRange(LayoutBox.ItemIndex,0,Ord(High(TReaderPageLayout))));
      var Turn:=TReaderPageTurn(EnsureRange(TurnBox.ItemIndex,0,1));
      var Initials:=rimNone;
      if InitialCheck.Checked then Initials:=TReaderInitialsMode(EnsureRange(InitialBox.ItemIndex+1,1,2));
      var TextWidth:=StrToIntDef(WidthBox.Text,0);
      if TextWidth<>0 then TextWidth:=EnsureRange(TextWidth,320,1600);
      var FontSize:=EnsureRange(StrToIntDef(SizeBox.Text,FFontSize),ReaderMinFontSize,ReaderMaxFontSize);
      var FontName:=FFontName;
      if FontBox.ItemIndex>=0 then FontName:=FontNames[FontBox.ItemIndex];
      var LinePercent:=StrToIntDef(SpacingBox.Text,110);
      var Margin:=StrToIntDef(MarginBox.Text,32);
      if (FPageLayout=Layout) and (FPageTurn=Turn) and (FInitialsMode=Initials) and
         (FBookFormatting=FormattingBox.Checked) and (FShowFootnotes=NotesBox.Checked) and
         (FChapterNewPage=ChapterPageBox.Checked) and (FSubchapterNewPage=SubchapterPageBox.Checked) and
         (FEnlargeOpeningCover=CoverBox.Checked) and
         (FMaxTextWidth=TextWidth) and
         (FFontSize=FontSize) and (FFontName=FontName) and (FLinePercent=LinePercent) and (FMargin=Margin) then Exit;

      ApplyPageLayout(Layout);
      FPageTurn:=Turn;
      ApplyChapterPageBreaks(ChapterPageBox.Checked,SubchapterPageBox.Checked);
      FEnlargeOpeningCoverChanged:=FEnlargeOpeningCoverChanged or (FEnlargeOpeningCover<>CoverBox.Checked);
      FEnlargeOpeningCover:=CoverBox.Checked;
      FInitialsMode:=Initials;
      FDecorativeInitials:=Initials<>rimNone;
      FBookFormatting:=FormattingBox.Checked;
      RememberShowFootnotes(NotesBox.Checked);
      FMaxTextWidth:=TextWidth;
      FFontSize:=FontSize;
      UpdateFootnotesPanel;
      SetTypography(FontName,LinePercent,Margin);
    end;
  finally
    FontNames.Free; Dialog.Free;
    if not ReaderFontIsListed(FSettingsFile,FFontName) then
      SetTypography(AvailableReaderFont(DefaultReaderFont(FSettingsFile)),FLinePercent,FMargin);
    if FSurface.CanFocus then FSurface.SetFocus;
  end;
end;

procedure TfrmBuiltinReader.AddChapter(const Title: string; Position, Depth: Integer);
begin
  FChapterSourceTitles.AddObject(Title.Trim,TObject(NativeInt(Position))); FChapterDepths.Add(EnsureRange(Depth,-1,15));
  FChapters.Items.AddObject(Title.Trim,TObject(NativeInt(Position)));
end;

procedure TfrmBuiltinReader.RebuildChapterPageBreaks;
var Positions: TList<Integer>; Depth, Position: Integer;
  function PrecedingTextEnd(BreakPosition: Integer): Integer;
  var Start, Finish: Integer; Text: string;
  begin
    Finish:=BreakPosition;
    while Finish>0 do
    begin
      Start:=Max(0,Finish-256);
      Text:=ReaderTextRange(FRichEdit,Start,Finish-Start);
      for var I:=Length(Text) downto 1 do
        if not TCharacter.IsWhiteSpace(Text[I]) then Exit(Start+I);
      Finish:=Start;
    end;
    Result:=0;
  end;
begin
  FChapterPageBreaks:=nil;
  if not (FChapterNewPage or FSubchapterNewPage) then Exit;
  Positions:=TList<Integer>.Create;
  try
    for var I:=0 to FChapterDepths.Count-1 do
    begin
      Depth:=FChapterDepths[I];
      if not ((FChapterNewPage and (Depth=0)) or (FSubchapterNewPage and (Depth>0))) then Continue;
      Position:=NativeInt(FChapterSourceTitles.Objects[I]);
      if (Position>0) and (Position<FLength) then
        Positions.Add(ReaderCharacterStart(FRichEdit,Position));
    end;
    // An EPUB may list landmarks out of reading order or reuse a destination.
    Positions.Sort;
    SetLength(FChapterPageBreaks,Positions.Count);
    for var I:=0 to Positions.Count-1 do
    begin
      Position:=Positions[I];
      if (I>0) and (Position=Positions[I-1]) then FChapterPageBreaks[I]:=FChapterPageBreaks[I-1]
      else FChapterPageBreaks[I]:=Point(Position,PrecedingTextEnd(Position));
    end;
  finally Positions.Free; end;
end;

function TfrmBuiltinReader.NextChapterPageBreak(Position: Integer): Integer;
var L, H, M: Integer;
begin
  // A chapter at the current page start must never produce an empty page.
  L:=0; H:=Length(FChapterPageBreaks);
  while L<H do
  begin
    M:=L+(H-L) div 2;
    if FChapterPageBreaks[M].X<=Position then L:=M+1 else H:=M;
  end;
  // Leading blank paragraphs stay with their chapter, including after a cover.
  while (L<Length(FChapterPageBreaks)) and (FChapterPageBreaks[L].Y<=Position) do Inc(L);
  if L<Length(FChapterPageBreaks) then Result:=FChapterPageBreaks[L].X else Result:=-1;
end;

procedure TfrmBuiltinReader.ApplyChapterPageBreaks(Chapters, Subchapters: Boolean);
begin
  if (Chapters=FChapterNewPage) and (Subchapters=FSubchapterNewPage) then Exit;
  FChapterNewPageChanged:=FChapterNewPageChanged or (Chapters<>FChapterNewPage);
  FSubchapterNewPageChanged:=FSubchapterNewPageChanged or (Subchapters<>FSubchapterNewPage);
  FChapterNewPage:=Chapters;
  FSubchapterNewPage:=Subchapters;
  RebuildChapterPageBreaks;
end;

function TfrmBuiltinReader.StandaloneCoverForPage(Start, Finish: Integer): Boolean;
var CoverEnd: Integer;
begin
  Result:=False;
  if ContinuousReading or not Assigned(FDocument) then Exit;
  CoverEnd:=FDocument.OpeningCoverEnd;
  if (CoverEnd<=0) or (CoverEnd>FLength) or ((Finish>=0) and (Finish<CoverEnd)) or
    (Length(FPicturePositions)=0) or (Start>FPicturePositions[0]) or (FPicturePositions[0]>=CoverEnd) then Exit;
  if not FOpeningCoverImageLoaded then
  begin
    FOpeningCoverImageLoaded:=True;
    // Keep captions, repair notices and multiple authored illustrations in the ordinary layout.
    if ((Length(FPicturePositions)>1) and (FPicturePositions[1]<CoverEnd)) or
      (ReaderTextRange(FRichEdit,0,CoverEnd).Replace(#$FFFC,'').Trim<>'') then Exit;
    try
      FOpeningCoverImage:=FDocument.OpenPictureGraphic(0);
      if Assigned(FOpeningCoverImage) and ((FOpeningCoverImage.Width<=0) or (FOpeningCoverImage.Height<=0)) then
        FreeAndNil(FOpeningCoverImage);
    except
      on E: Exception do LogDiagnosticError('reader-opening-cover',E,ExtractFileExt(FFileName));
    end;
  end;
  Result:=Assigned(FOpeningCoverImage);
end;

procedure TfrmBuiltinReader.PaintOpeningCover(Target: TBitmap; const PageBounds: TRect);
var Bounds: TRect; Margin, Width, Height: Integer; Scale: Double; Natural: TPoint;
begin
  Bounds:=PageBounds;
  Margin:=Min(MulDiv(12,CurrentPPI,96),Min(Bounds.Width,Bounds.Height) div 4);
  InflateRect(Bounds,-Margin,-Margin);
  Scale:=Min(Bounds.Width/FOpeningCoverImage.Width,Bounds.Height/FOpeningCoverImage.Height);
  if not FEnlargeOpeningCover then
  begin
    Natural:=FDocument.PictureExtent(0,FImageWidth,FImageHeight);
    Scale:=Min(Scale,Min(Natural.X*CurrentPPI/1440/FOpeningCoverImage.Width,
                         Natural.Y*CurrentPPI/1440/FOpeningCoverImage.Height));
  end;
  Width:=Max(1,Round(FOpeningCoverImage.Width*Scale));
  Height:=Max(1,Round(FOpeningCoverImage.Height*Scale));
  Inc(Bounds.Left,(Bounds.Width-Width) div 2);
  Inc(Bounds.Top,(Bounds.Height-Height) div 2);
  Bounds.Right:=Bounds.Left+Width; Bounds.Bottom:=Bounds.Top+Height;
  if Target=FBitmap then FOpeningCoverBounds:=Bounds;
  Target.Canvas.Lock;
  try
    DrawSmoothBookImage(Target.Canvas,Bounds,FOpeningCoverImage);
  finally Target.Canvas.Unlock; end;
end;

procedure TfrmBuiltinReader.RebuildChapterTitles;
var Numbered: array[0..15] of Boolean; I, J, Depth, Selected: Integer; Title, Path: string;
  Matcher: TRegEx; Rebuilt: TStringList;
const NumberPattern = '^(\d+([.\-]\d+)*([.)]|\s|$)|[IVXLCDM]+([.)]|\s|$)|Глава\s+\d+|Chapter\s+\d+)';
begin
  Matcher:=TRegEx.Create(NumberPattern,[roIgnoreCase]);
  Rebuilt:=TStringList.Create;
  try
    Rebuilt.Capacity:=FChapterSourceTitles.Count;
    FillChar(Numbered,SizeOf(Numbered),0); FillChar(FChapterNumbers,SizeOf(FChapterNumbers),0);
    for I:=0 to 15 do FChapterParents[I]:='';
    for I:=0 to FChapterSourceTitles.Count-1 do
    begin
      Depth:=FChapterDepths[I];
      if (Depth>=0) and Matcher.IsMatch(FChapterSourceTitles[I]) then Numbered[Depth]:=True;
    end;
    Selected:=FChapters.ItemIndex; FChapters.Items.BeginUpdate; FChapterOutline.Clear;
    try
      for I:=0 to FChapterSourceTitles.Count-1 do
      begin
        Depth:=FChapterDepths[I]; Title:=FChapterSourceTitles[I];
        if Depth>=0 then
        begin
          Inc(FChapterNumbers[Depth]);
          for J:=Depth+1 to 15 do begin FChapterNumbers[J]:=0; FChapterParents[J]:=''; end;
          if FNumberChapters and not Numbered[Depth] then Title:=IntToStr(FChapterNumbers[Depth])+'. '+Title;
          FChapterParents[Depth]:=Title;
        end;
        Path:='';
        for J:=0 to Depth-1 do if FChapterParents[J]<>'' then Path:=Path+FChapterParents[J]+' › ';
        Rebuilt.AddObject(Path+Title,FChapterSourceTitles.Objects[I]);
        FChapterOutline.Add(StringOfChar(' ',Max(0,Depth)*3)+Title);
      end;
      // Publish the identical labels/positions once, after the outline is complete.
      FChapters.Items.Assign(Rebuilt);
      FChapters.ItemIndex:=Selected;
    finally FChapters.Items.EndUpdate; end;
  finally Rebuilt.Free; end;
  FChapters.Visible := FChapters.Items.Count > 0;
  FContentsButton.Visible := FChapters.Visible;
  ArrangeToolbar(nil);
end;

procedure TfrmBuiltinReader.SetNumberChapters(Value: Boolean);
begin FNumberChapters:=Value; RebuildChapterTitles; UpdateChapterPath; end;

function TfrmBuiltinReader.ChapterIndexAt(Position: Integer): Integer;
var BestPosition, ChapterPosition: Integer;
begin
  Result:=-1;
  BestPosition:=-1;
  for var I:=FChapterSourceTitles.Count-1 downto 0 do
  begin
    ChapterPosition:=NativeInt(FChapterSourceTitles.Objects[I]);
    if ChapterPosition=Position then Exit(I);
    if (ChapterPosition<Position) and (ChapterPosition>BestPosition) then
    begin
      BestPosition:=ChapterPosition;
      Result:=I;
    end;
  end;
end;

procedure TfrmBuiltinReader.ContentsClick(Sender: TObject);
var Dialog: TReaderContentsDialog;
begin
  if not FReady then Exit;
  if ChapterCount=0 then begin BeginPageJump(Sender); Exit; end;
  Dialog:=TReaderContentsDialog.CreateFor(Self);
  FContentsDialog:=Dialog;
  try if (Dialog.ShowModal=mrOk) and (Dialog.SelectedChapter>=0) then GoToChapter(Dialog.SelectedChapter);
  finally FContentsDialog:=nil; Dialog.Free; end;
  FSurface.SetFocus;
end;

procedure TfrmBuiltinReader.BeginPageJump(Sender: TObject);
var Position: Integer;
begin
  if not FReady or (FLength<=0) then Exit;
  if FInterfaceHidden then InterfaceClick(nil);
  if not FPageJumpPanel.Visible then Exit;
  if not FPageJumpEdit.Visible then
  begin
    FPageJumpPreviousStatus:=FStatus.Caption;
    Position:=GlobalPageAt(VisibleReadingPosition);
    if Position>0 then FPageJumpEdit.Text:=IntToStr(Position) else FPageJumpEdit.Clear;
    FPageJumpTotal.Visible:=True;
    FPageJumpEdit.Visible:=True;
    UpdatePageJump;
  end;
  if FPageJumpEdit.CanFocus then FPageJumpEdit.SetFocus;
  FPageIndicator.Visible:=False;
  FPageJumpEdit.SelectAll;
  RequestGlobalPages;
end;

procedure TfrmBuiltinReader.EndPageJump(Sender: TObject);
begin
  if not Assigned(FPageJumpEdit) or not FPageJumpEdit.Visible or FClosing or
    (csDestroying in ComponentState) then Exit;
  FPageJumpEdit.Visible:=False;
  FPageJumpTotal.Visible:=False;
  FPageIndicator.Visible:=True;
  if (FPageJumpError<>'') and (FStatus.Caption=FPageJumpError) then FStatus.Caption:=FPageJumpPreviousStatus;
  FPageJumpError:=''; FPageJumpPreviousStatus:='';
end;

function TfrmBuiltinReader.PageJumpCount: Integer;
begin
  if Assigned(FPDF) then Exit(FPDF.PageCount);
  if FGlobalPagesDone then Exit(FGlobalPages.Count);
  Result:=0;
end;

function TfrmBuiltinReader.ChapterPageLabel(Index: Integer): string;
var Page: Integer;
begin
  Page:=GlobalPageAt(NativeInt(FChapters.Items.Objects[Index]));
  if Page>0 then Exit(IntToStr(Page));
  if FGlobalPagesFailed then Result:='—' else Result:='…';
end;

procedure TfrmBuiltinReader.UpdatePageJump;
var Count, Page: Integer; TotalText: string;
begin
  if not FPageJumpPanel.Visible then Exit;
  Count:=PageJumpCount;
  if Count>0 then TotalText:=IntToStr(Count)
  else if FGlobalPagesFailed then TotalText:='—' else TotalText:='…';
  FPageJumpTotal.Caption:=' / '+TotalText;
  Page:=GlobalPageAt(VisibleReadingPosition);
  if Page>0 then FPageIndicator.Caption:=IntToStr(Page)+' / '+TotalText
  else FPageIndicator.Caption:='Страница…';
  FPageJumpPanel.Width:=MulDiv(100+Max(0,Length(TotalText)-4)*14,Font.PixelsPerInch,96);
  FPageJumpEdit.Width:=MulDiv(44+Max(0,Length(TotalText)-4)*7,Font.PixelsPerInch,96);
end;

procedure TfrmBuiltinReader.PageJumpClick(Sender: TObject);
var Number, Count: Integer;
begin
  Count:=PageJumpCount;
  if not TryStrToInt(FPageJumpEdit.Text,Number) or (Number<1) or ((Count>0) and (Number>Count)) then
  begin
    if Count>0 then FPageJumpError:=Format('Введите номер от 1 до %d.',[Count])
    else FPageJumpError:='Введите номер страницы от 1.';
    FStatus.Caption:=FPageJumpError;
    if FPageJumpEdit.CanFocus then
    begin FPageJumpEdit.SetFocus; FPageJumpEdit.SelectAll; end;
    Exit;
  end;
  CancelTextPageJump;
  EndPageJump(nil);
  if Assigned(FPDF) then NavigateTo(Number-1) else GoToTextPage(Number);
  if FSurface.CanFocus then FSurface.SetFocus;
  UpdatePageJump;
  RequestGlobalPages;
end;

procedure TfrmBuiltinReader.PageJumpKeyPress(Sender: TObject; var Key: Char);
begin
  // The key-down handler performs the action. Consume the translated control
  // character too, so Windows does not pass it to the numeric edit and beep.
  if CharInSet(Key,[#7,#13,#27]) then Key:=#0;
end;

procedure TfrmBuiltinReader.GoToTextPage(PageNumber: Integer);
begin
  if PageNumber <= FGlobalPages.Count then
    NavigateTo(FGlobalPages[PageNumber - 1])
  else if FGlobalPagesDone then
    FStatus.Caption := Format('В текущем оформлении страниц: %d.', [FGlobalPages.Count])
  else if FGlobalPagesFailed then
    FStatus.Caption := 'Не удалось рассчитать номер страницы. Можно перейти по полосе чтения.'
  else
  begin
    StopSearch;
    FRequestedTextPage := PageNumber;
    FStatus.Caption := Format('Считаем страницы до %d-й… · Esc — отмена', [PageNumber]);
    RequestGlobalPages;
  end;
end;

procedure TfrmBuiltinReader.CancelTextPageJump;
begin
  if FRequestedTextPage = 0 then Exit;
  FRequestedTextPage := 0;
  FPaginationTimer.Enabled := False;
  FStatus.Caption := 'Переход к странице отменён.';
end;

function TfrmBuiltinReader.ChapterTitle(Index: Integer): string;
begin
  Result:=''; if (Index>=0) and (Index<ChapterCount) then Result:=FChapters.Items[Index];
end;

procedure TfrmBuiltinReader.GoToPosition(Position: Integer);
begin NavigateTo(Position); end;

function TfrmBuiltinReader.ReadingProgress: Double;
begin
  Result:=0; if not FReady or (FLength=0) then Exit;
  if Assigned(FPDF) then
  begin
    if FUnreadablePages.ContainsKey(FPage) then Result:=(FLastReadableRasterPage+1)/FLength
    else Result:=(CurrentPosition+1)/FLength;
  end
  else if (ContinuousReading and (NextTextPosition>=FLength)) or
    (not ContinuousReading and (FNext>=FLength)) then Result:=1
  else Result:=VisibleReadingPosition/FLength;
end;

procedure TfrmBuiltinReader.SeekProgress(Value: Double);
begin
  if not FReady then Exit; StopSearch;
  Value:=EnsureRange(Value,0.0,1.0);
  if Assigned(FPDF) then NavigateTo(Round(Value*Max(0,FLength-1)))
  else NavigateTo(ReaderCharacterStart(FRichEdit,Round(Value*Max(0,FLength-1))));
end;

procedure TfrmBuiltinReader.ProgressMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  if (Button<>mbLeft) or not FReady then Exit;
  FProgressDragging:=True; TReaderProgress(FProgressLine).MouseCapture:=True;
  FProgressTarget:=EnsureRange(X/Max(1,FProgressLine.Width-1),0.0,1.0);
  SeekProgress(FProgressTarget); FProgressLine.Invalidate;
end;

procedure TfrmBuiltinReader.ProgressMouseMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
begin
  if not FProgressDragging then Exit;
  if not (ssLeft in Shift) then begin ProgressMouseUp(Sender,mbLeft,Shift,X,Y); Exit; end;
  FProgressTarget:=EnsureRange(X/Max(1,FProgressLine.Width-1),0.0,1.0);
  FSeekTimer.Enabled:=True; FProgressLine.Invalidate;
end;

procedure TfrmBuiltinReader.ProgressMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  if not FProgressDragging or (Button<>mbLeft) then Exit;
  FProgressDragging:=False; TReaderProgress(FProgressLine).MouseCapture:=False; FSeekTimer.Enabled:=False;
  FProgressTarget:=EnsureRange(X/Max(1,FProgressLine.Width-1),0.0,1.0);
  SeekProgress(FProgressTarget); FSurface.SetFocus; FProgressLine.Invalidate;
end;

procedure TfrmBuiltinReader.SeekTick(Sender: TObject);
begin FSeekTimer.Enabled:=False; if FProgressDragging then SeekProgress(FProgressTarget); end;

procedure TfrmBuiltinReader.ResetPagination;
begin
  FGlobalPages.Clear; FGlobalPages.Add(0); FGlobalPagesDone:=False; FGlobalPagesFailed:=False;
  FLastPageInteraction:=GetTickCount64;
  if FPageJumpEdit.Visible then
  begin UpdatePageJump; RequestGlobalPages; end;
end;

procedure TfrmBuiltinReader.RequestGlobalPages;
begin
  if FReady and not Assigned(FPDF) and not FGlobalPagesDone and not FGlobalPagesFailed then FPaginationTimer.Enabled:=True;
end;

function TfrmBuiltinReader.MeasureGlobalPage(Start: Integer; out FirstBreak: Integer): Integer;
var NotesHeight: Integer; Notes: TReaderPageFootnotes;
begin
  if ContinuousReading then
  begin
    Result:=FormatText(Start,-1,False,FMeasureBitmap,FSurface.ClientWidth,FullTextHeight);
    FirstBreak:=Result;
  end
  else Result:=MeasureTextFootnotes(Start,FullTextHeight,FMeasureBitmap,Notes,NotesHeight,FirstBreak);
end;

procedure TfrmBuiltinReader.PaginationTick(Sender: TObject);
var Started: UInt64; Start, Next, Requested, FirstBreak: Integer;
begin
  if FClosing or not FReady or Assigned(FPDF) or FGlobalPagesDone then begin FPaginationTimer.Enabled:=False; Exit; end;
  if FProgressDragging or FResizeTimer.Enabled or SearchRunning or (GetTickCount64-FLastPageInteraction<180) then Exit;
  FPaginationTimer.Enabled:=False; Started:=GetTickCount64; Requested:=FRequestedTextPage;
  try
    repeat
      Start:=FGlobalPages.Last;
      Next:=MeasureGlobalPage(Start,FirstBreak);
      if (FirstBreak>Start) and (FirstBreak<Min(Next,FLength)) then FGlobalPages.Add(FirstBreak);
      if (Next<=Start) or (Next>=FLength) then begin FGlobalPagesDone:=True; Break; end;
      FGlobalPages.Add(Next);
    until (GetTickCount64-Started>=8) or ((Requested>0) and (FGlobalPages.Count>=Requested));
  except
    // Optional page numbering must never interrupt reading or lose a position.
    FGlobalPagesFailed:=True;
  end;
  if Assigned(FContentsDialog) then TReaderContentsDialog(FContentsDialog).RefreshPageNumbers;
  if (Requested>0) and (FGlobalPagesDone or FGlobalPagesFailed or (FGlobalPages.Count>=Requested)) then
  begin
    FRequestedTextPage:=0;
    GoToTextPage(Requested);
    UpdatePageJump;
    if (FBottom.Visible and FPercentLabel.Visible) or Assigned(FContentsDialog) then RequestGlobalPages;
    Exit;
  end;
  if FGlobalPagesDone or FGlobalPagesFailed then
  begin
    UpdateReadingPercent;
  end;
  FPaginationTimer.Enabled:=not (FGlobalPagesDone or FGlobalPagesFailed);
end;

function TfrmBuiltinReader.GlobalPageAt(Position: Integer): Integer;
var L,H,M: Integer;
begin
  Result:=0;
  if Assigned(FPDF) then Exit(EnsureRange(Position,0,Max(0,FLength-1))+1);
  if Position=0 then Exit(1);
  if (FGlobalPages.Count=0) or ((Position>=FGlobalPages.Last) and not FGlobalPagesDone) then Exit;
  L:=0; H:=FGlobalPages.Count-1;
  while L<H do begin M:=(L+H+1) div 2; if FGlobalPages[M]<=Position then L:=M else H:=M-1; end;
  Result:=L+1;
end;

function TfrmBuiltinReader.GlobalPaginationReady: Boolean;
begin Result:=Assigned(FPDF) or FGlobalPagesDone; end;

procedure TfrmBuiltinReader.PaintProgress(Sender: TObject);
var
  DC: HDC;
  Brush: HBRUSH;
  OldBrushColor: COLORREF;
  TrackColor, FillColor, TrackTick, FillTick: TColor;
  Filled, X, TickWidth, TickHeight, Slot, PreviousTick, NextTick, DenseGap: Integer;
  Ticks: TReaderProgressTicks;
  procedure FillArea(const Area: TRect; Color: TColor);
  begin
    SetDCBrushColor(DC,ColorToRGB(Color));
    Winapi.Windows.FillRect(DC,Area,Brush);
  end;
  function TickColor(Background: TColor): TColor;
  begin
    if ReaderColorContrast(clWhite,Background)>=ReaderColorContrast(clBlack,Background) then
      Result:=clWhite
    else Result:=clBlack;
  end;

begin
  // Keep every layer on the same device context, including off-screen paints.
  DC:=FProgressLine.Canvas.Handle;
  Brush:=GetStockObject(DC_BRUSH);
  OldBrushColor:=GetDCBrushColor(DC);
  try
    TrackColor:=ReaderBlendColor(ThemeBackground,ThemeText,28);
    FillColor:=FThemeProgress[FTheme];
    if FillColor=clDefault then
      if FNight then FillColor:=RGB(114,159,213) else FillColor:=RGB(67,117,174);
    Filled:=Round(FProgressLine.Width*IfThen(FProgressDragging,FProgressTarget,ReadingProgress));
    FillArea(FProgressLine.ClientRect,TrackColor);
    FillArea(Rect(0,0,Filled,FProgressLine.Height),FillColor);

    if not FReady or not FShowChapterTicks or (FLength<=0) or (FProgressLine.Width<2) then Exit;
    // Keep every distinguishable chapter. Dense minor marks become shorter;
    // dropping one chapter in a fixed 1/32-width bucket loses real navigation.
    SetLength(Ticks,FProgressLine.Width);
    for var I:=0 to Min(FChapters.Items.Count,FChapterDepths.Count)-1 do
      IncludeReaderProgressTick(Ticks,NativeInt(FChapters.Items.Objects[I]),FLength,FChapterDepths[I]);
    TrackTick:=TickColor(TrackColor); FillTick:=TickColor(FillColor);
    DenseGap:=Max(3,MulDiv(6,CurrentPPI,96)); PreviousTick:=-DenseGap;
    for Slot:=0 to High(Ticks) do
    begin
      if Ticks[Slot]=0 then Continue;
      X:=Slot; NextTick:=Slot+1;
      while (NextTick<=High(Ticks)) and (Ticks[NextTick]=0) do Inc(NextTick);
      TickWidth:=Max(1,MulDiv(1+Ord(Ticks[Slot]<0),CurrentPPI,96));
      if NextTick<=High(Ticks) then TickWidth:=Min(TickWidth,NextTick-Slot);
      TickHeight:=MulDiv(FProgressLine.Height,1+Ord(Ticks[Slot]<0),3);
      if (Slot-PreviousTick<DenseGap) or
        ((NextTick<=High(Ticks)) and (NextTick-Slot<DenseGap)) then
      begin
        TickWidth:=Max(1,TickWidth div 2);
        TickHeight:=Max(1,TickHeight div 2);
      end;
      PreviousTick:=Slot;
      var Area:=Rect(X,0,Min(X+TickWidth,FProgressLine.Width),Max(1,TickHeight));
      if X<Filled then FillArea(Area,ReaderBlendColor(FillColor,FillTick,165))
      else FillArea(Area,ReaderBlendColor(TrackColor,TrackTick,165));
    end;
  finally
    SetDCBrushColor(DC,OldBrushColor);
  end;
end;

procedure TfrmBuiltinReader.UpdateReadingPercent;
begin
  FPercentLabel.Visible:=FReady and FStatus.Visible;
  FPageJumpPanel.Visible:=FPercentLabel.Visible and (FLength>0);
  if not FPercentLabel.Visible then Exit;
  FPercentLabel.Caption:=IntToStr(EnsureRange(Round(ReadingProgress*100),0,100))+'%';
  UpdatePageJump;
  if FBottom.Visible and not FPaginationTimer.Enabled then RequestGlobalPages;
end;

procedure TfrmBuiltinReader.UpdateProgressVisibility;
var ShowLine: Boolean;
begin
  ShowLine:=not FFullScreen or FShowFullScreenProgress;
  if not ShowLine and FProgressDragging then
  begin
    FProgressDragging:=False;
    TReaderProgress(FProgressLine).MouseCapture:=False;
    FSeekTimer.Enabled:=False;
  end;
  FProgressLine.Visible:=ShowLine;
  UpdateHiddenChrome;
end;

procedure TfrmBuiltinReader.UpdateHiddenChrome;
var EdgeMode: Boolean;
begin
  EdgeMode:=FFullScreen and FInterfaceHidden;
  DisableAlign;
  try
    FInterfaceReturn.Visible:=False;
    FBottom.Visible:=False;
    if EdgeMode then
    begin
      FInterfaceReturn.Align:=alNone;
      FBottom.Align:=alNone;
      FStatus.Visible:=False; FPercentLabel.Visible:=False; FPageJumpPanel.Visible:=False;
    end
    else
    begin
      FInterfaceReturn.Align:=alTop;
      FInterfaceReturn.Visible:=FInterfaceHidden;
      FBottom.Align:=alBottom;
      FStatus.Visible:=True; FPercentLabel.Visible:=FReady;
      FBottom.Height:=MulDiv(26,CurrentPPI,96)+Ord(FProgressLine.Visible)*FProgressLine.Height;
      FBottom.Visible:=not FInterfaceHidden;
    end;
  finally EnableAlign; end;
  FEdgeTimer.Enabled:=EdgeMode;
  if EdgeMode then RevealScreenEdges(nil) else UpdateReadingPercent;
end;

procedure TfrmBuiltinReader.RevealScreenEdges(Sender: TObject);
var CursorPoint: TPoint; InReader, ShowReturn, ShowProgress: Boolean; Edge, ButtonWidth: Integer;
begin
  if not (FFullScreen and FInterfaceHidden) or not HandleAllocated then Exit;
  CursorPoint:=ScreenToClient(Mouse.CursorPos);
  InReader:=Showing and (GetAncestor(Handle,GA_ROOT)=GetForegroundWindow) and PtInRect(ClientRect,CursorPoint);
  Edge:=MulDiv(5,CurrentPPI,96);
  ButtonWidth:=Min(ClientWidth,MulDiv(170,CurrentPPI,96));
  FInterfaceReturn.SetBounds((ClientWidth-ButtonWidth) div 2,0,ButtonWidth,MulDiv(28,CurrentPPI,96));
  FBottom.SetBounds(0,Max(0,ClientHeight-FProgressLine.Height),ClientWidth,FProgressLine.Height);
  ShowReturn:=InReader and ((CursorPoint.Y<Edge) or
    (FInterfaceReturn.Visible and PtInRect(FInterfaceReturn.BoundsRect,CursorPoint)));
  ShowProgress:=FShowFullScreenProgress and (FProgressDragging or (InReader and
    ((CursorPoint.Y>=ClientHeight-Edge) or (FBottom.Visible and PtInRect(FBottom.BoundsRect,CursorPoint)))));
  if ShowReturn and not FInterfaceReturn.Visible then FInterfaceReturn.BringToFront;
  if ShowProgress and not FBottom.Visible then FBottom.BringToFront;
  FInterfaceReturn.Visible:=ShowReturn;
  FBottom.Visible:=ShowProgress;
end;

procedure TfrmBuiltinReader.ChapterClick(Sender: TObject);
begin
  if FChapters.ItemIndex>=0 then NavigateTo(NativeInt(FChapters.Items.Objects[FChapters.ItemIndex]));
  // OnChange also fires while the native combo is open and arrows select
  // a chapter. Moving focus would close it before the user confirms.
  if Sender<>FChapters then FSurface.SetFocus;
end;

procedure TfrmBuiltinReader.InterfaceClick(Sender: TObject);
begin
  DisableAlign;
  try
    if not FInterfaceHidden then
    begin
      FInterfaceHidden:=True;
      FInterfaceMenu:=Menu; Menu:=nil;
      FInterfaceSearch:=FSearchPanel.Visible;
      FTop.Visible:=False;
      FSearchPanel.Visible:=False; FFontOffer.Visible:=False;
    end
    else
    begin
      Menu:=FInterfaceMenu; FInterfaceMenu:=nil;
      FTop.Visible:=True;
      FSearchPanel.Visible:=FInterfaceSearch;
      FFontOffer.Visible:=(FMissingFonts.Count>0) and not FFontOfferDeclined;
      FInterfaceHidden:=False;
    end;
    UpdateHiddenChrome;
  finally EnableAlign; end;
  if Assigned(FOnInterfaceModeChanged) then FOnInterfaceModeChanged(Self);
  RefreshWindowTheme; FSurface.SetFocus;
end;

procedure TfrmBuiltinReader.FullScreenClick(Sender: TObject);
begin
  if not FFullScreen then
  begin
    if not Assigned(FOnFullScreenModeChanged) then
    begin
      FFullScreenPlacement:=Default(TWindowPlacement);
      FFullScreenPlacement.length:=SizeOf(FFullScreenPlacement);
      if not GetWindowPlacement(Handle,@FFullScreenPlacement) then RaiseLastOSError;
      FFullScreenBorder:=BorderStyle;
      if WindowState=wsNormal then FNormalBounds:=BoundsRect else FNormalBounds:=FRestoredBounds;
    end;
    FFullScreen:=True;
    if not Assigned(FOnFullScreenModeChanged) then
    begin
      var FullBounds:=Monitor.BoundsRect;
      // Windows can keep the maximized work-area rectangle across a style change.
      WindowState:=wsNormal; BorderStyle:=bsNone; BoundsRect:=FullBounds;
    end;
    FFullScreenButton.Hint:='Вернуться к обычному окну (F11)';
  end
  else
  begin
    if not Assigned(FOnFullScreenModeChanged) then
    begin
      WindowState:=wsNormal; BorderStyle:=FFullScreenBorder;
      if not SetWindowPlacement(Handle,@FFullScreenPlacement) then RaiseLastOSError;
    end;
    FFullScreen:=False; FFullScreenButton.Hint:='На весь экран (F11)';
  end;
  UpdateProgressVisibility;
  if Assigned(FOnFullScreenModeChanged) then FOnFullScreenModeChanged(Self);
  RefreshWindowTheme;
  if FSurface.CanFocus then FSurface.SetFocus;
end;

procedure TfrmBuiltinReader.ToggleInterface;
begin InterfaceClick(nil); end;

procedure TfrmBuiltinReader.ToggleFullScreen;
begin FullScreenClick(nil); end;

function TfrmBuiltinReader.WindowedPlacement: TWindowPlacement;
begin
  if FFullScreen and not Assigned(FOnFullScreenModeChanged) then Exit(FFullScreenPlacement);
  Result:=Default(TWindowPlacement);
  Result.length:=SizeOf(Result);
  if not GetWindowPlacement(Handle,@Result) then RaiseLastOSError;
end;

procedure TfrmBuiltinReader.ConfigureNavigationKeys(Sender: TObject);
var Dialog: TReaderNavigationDialog; Ini: TMemIniFile; Action: TReaderNavigation;
begin
  Dialog:=TReaderNavigationDialog.CreateFor(Self);
  try
    if Dialog.ShowModal<>mrOk then Exit;
    if FSettingsFile<>'' then
    begin
      Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
      try
        for Action:=Low(Action) to High(Action) do
          Ini.WriteInteger(ReaderKeysSection,ReaderNavigationFields[Action],Dialog.Keys[Action]);
        SaveMemIniFileAtomically(Ini);
      finally Ini.Free; end;
    end;
    FNavigationKeys:=Dialog.Keys;
  finally Dialog.Free; end;
end;

procedure TfrmBuiltinReader.PictureShortcut(var Message: TWMKey; var Handled: Boolean);
begin
  if not Assigned(FPictureOverlay) or (GetKeyState(VK_CONTROL)>=0) or
    (ssAlt in KeyDataToShiftState(Message.KeyData)) then Exit;
  Handled:=TReaderPictureOverlay(FPictureOverlay).ZoomKey(Message.CharCode);
end;

procedure TfrmBuiltinReader.KeyReader(Sender: TObject; var Key: Word; Shift: TShiftState);
var Action: TReaderNavigation; Keys: TReaderNavigationKeys;
begin
  if Assigned(FPictureOverlay) then
  begin
    if Key=VK_ESCAPE then begin ClosePicture(nil); Key:=0; end
    else TReaderPictureOverlay(FPictureOverlay).PictureKey(Key);
    Exit;
  end;
  if FPageJumpEdit.Focused then
  begin
    if Key=VK_ESCAPE then
    begin
      CancelTextPageJump;
      EndPageJump(nil);
      if FSurface.CanFocus then FSurface.SetFocus;
      Key:=0;
    end;
    if Key=VK_RETURN then begin PageJumpClick(nil); Key:=0; end;
    Exit;
  end;
  if (Key=VK_F11) and (Shift=[]) then
  begin FullScreenClick(nil); Key:=0; Exit; end;
  if (ssCtrl in Shift) and (Key=Ord('C')) and (ActiveControl=FSurface) then
  begin
    if ssShift in Shift then CopyAllClick(nil) else CopyTextClick(nil); Key:=0; Exit;
  end;
  if (Key=VK_F3) and (FSearch.Text<>'') then
  begin FindText(FSearch.Text,ssShift in Shift); Key:=0; Exit; end;
  if (Key=Ord('G')) and (Shift=[ssCtrl]) then begin BeginPageJump(nil); Key:=0; Exit; end;
  if FSearch.Focused then Exit;
  if (Key=Ord('T')) and (Shift=[ssCtrl]) then begin ContentsClick(nil); Key:=0; Exit; end;
  if (Key=Ord('M')) and (Shift=[ssCtrl]) then begin NotesClick(nil); Key:=0; Exit; end;
  if (Key=Ord('B')) and (Shift=[ssCtrl]) then begin BookmarkSaveClick(nil); Key:=0; Exit; end;
  if (FChapters.Focused or FThemes.Focused) and ((Key in [VK_UP,VK_DOWN,VK_LEFT,VK_RIGHT,VK_HOME,VK_END,VK_PRIOR,VK_NEXT,VK_SPACE,VK_RETURN]) or
    ((Key=VK_ESCAPE) and (FChapters.DroppedDown or FThemes.DroppedDown))) then Exit;
  if (Key=VK_ESCAPE) and (FRequestedTextPage>0) then
  begin CancelTextPageJump; Key:=0; Exit; end;
  if (Key=VK_ESCAPE) and (FSearchPanel.Visible or SearchRunning) then
  begin SearchCloseClick(Sender); Key:=0; Exit; end;
  if (Key=VK_ESCAPE) and FInspect then begin EndInspection; Key:=0; Exit; end;
  if (ssCtrl in Shift) and (Key=Ord('F')) then begin SearchClick(nil); Key:=0; Exit; end;
  if (ActiveControl is TCustomComboBox) and (Key in [Ord('0')..Ord('9'),Ord('A')..Ord('Z')]) then Exit;
  if Shift=[] then Keys:=FNavigationKeys else Keys:=DefaultReaderNavigationKeys;
  for Action:=Low(Action) to High(Action) do
  begin
    if (Key=0) or (Key<>Keys[Action]) then Continue;
    if ContinuousReading and (Shift=[]) and (Action in [rnScreenUp,rnScreenDown]) then
      ScrollPixels(FSurface.ClientHeight*(2*Ord(Action=rnScreenDown)-1),True)
    else if ContinuousReading and (Shift=[]) and (Action in [rnScrollUp,rnScrollDown]) then
      ScrollPixels(MulDiv(30,CurrentPPI,96)*(2*Ord(Action=rnScrollDown)-1))
    else
      case Action of
        rnPrevious,rnScrollUp,rnScreenUp: PreviousPage;
        rnNext,rnNextAlternate,rnScrollDown,rnScreenDown: NextPage;
        rnFirst: NavigateTo(0);
        rnLast: NavigateTo(Max(0,FLength-1));
      end;
    Key:=0;
    Exit;
  end;
  case Key of
    VK_ADD,VK_OEM_PLUS: ChangeSize(1);
    VK_SUBTRACT,VK_OEM_MINUS: ChangeSize(-1);
    VK_ESCAPE: if FInterfaceHidden then InterfaceClick(nil)
      else if FFullScreen then FullScreenClick(nil) else Close;
  else Exit;
  end;
  Key:=0;
end;

procedure TfrmBuiltinReader.WMWindowPosChanged(var Message: TWMWindowPosChanged);
begin
  inherited;
  // Preserve screen coordinates, including moves that do not resize the window.
  if not FFullScreen and not IsZoomed(Handle) and not IsIconic(Handle) then
    FRestoredBounds:=BoundsRect;
end;

procedure TfrmBuiltinReader.RestoreSettings;
var Ini: TMemIniFile; Bounds,Work: TRect; Position,StoredEncoding,I,J,StoredKey,LegacySlot: Integer;
    Action: TReaderNavigation;
begin
  if FSettingsFile='' then Exit;
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    // Loading can finish after the user has already adjusted the reader controls.
    if not FReady then
    begin
      if FEncodingMenu.Visible then
      begin
        StoredEncoding:=Ini.ReadInteger('Book.'+FIdentity,'TextEncoding',Ord(rteAutomatic));
        if (StoredEncoding>=Ord(Low(TReaderTextEncoding))) and (StoredEncoding<=Ord(High(TReaderTextEncoding))) then
          FTextEncoding:=TReaderTextEncoding(StoredEncoding);
      end;
      for Action:=Low(Action) to High(Action) do
      begin
        StoredKey:=Ini.ReadInteger(ReaderKeysSection,ReaderNavigationFields[Action],DefaultReaderNavigationKeys[Action]);
        if (StoredKey<0) or (StoredKey>High(Word)) then StoredKey:=High(Word);
        FNavigationKeys[Action]:=Word(StoredKey);
      end;
      if not ValidReaderNavigationKeys(FNavigationKeys) then FNavigationKeys:=DefaultReaderNavigationKeys;
      LoadReaderProfileFonts(FSettingsFile);
      FFontSize:=EnsureRange(Ini.ReadInteger('Reader','FontSize',14),ReaderMinFontSize,ReaderMaxFontSize);
      FFontName:=AvailableReaderFont(Ini.ReadString('Reader','FontName','PT Serif'));
      if not ReaderFontIsListed(FSettingsFile,FFontName) then
        FFontName:=AvailableReaderFont(DefaultReaderFont(FSettingsFile));
      FDictionaryExecutable:=Ini.ReadString('Reader','DictionaryExecutable','');
      FLinePercent:=EnsureRange(Ini.ReadInteger('Reader','LinePercent',110),100,180);
      FMargin:=EnsureRange(Ini.ReadInteger('Reader','Margin',32),12,80);
      FPageLayout:=TReaderPageLayout(EnsureRange(Ini.ReadInteger('Reader','PageLayout',0),0,Ord(High(TReaderPageLayout))));
      FPageTurn:=TReaderPageTurn(EnsureRange(Ini.ReadInteger('Reader','PageTurn',0),0,1));
      FPageAppearance:=TReaderPageAppearance(EnsureRange(Ini.ReadInteger('Reader','PageAppearance',0),0,1));
      FMaxTextWidth:=Ini.ReadInteger('Reader','MaxTextWidth',960);
      if FMaxTextWidth<>0 then FMaxTextWidth:=EnsureRange(FMaxTextWidth,320,1600);
      FBookFormatting:=Ini.ReadBool('Reader','BookFormatting',True);
      FChapterNewPage:=Ini.ReadBool('Reader','ChapterNewPage',False);
      FSubchapterNewPage:=Ini.ReadBool('Reader','SubchapterNewPage',False);
      FEnlargeOpeningCover:=Ini.ReadBool('Reader','EnlargeOpeningCover',False);
      FShowFootnotes:=Ini.ReadBool('Reader','ShowFootnotes',True); FNumberChapters:=Ini.ReadBool('Reader','NumberChapters',True);
      FShowChapterTicks:=Ini.ReadBool('Reader','ShowChapterTicks',True);
      FShowFullScreenProgress:=Ini.ReadBool('Reader','ShowFullScreenProgress',True);
      UpdateProgressVisibility;
      FDecorativeInitials:=Ini.ReadBool('Reader','DecorativeInitials',False);
      FInitialsMode:=TReaderInitialsMode(EnsureRange(Ini.ReadInteger('Reader','InitialsMode',Ord(FDecorativeInitials)),0,2));
      FDecorativeInitials:=FInitialsMode<>rimNone;
      for I:=Low(FHeadingColors) to High(FHeadingColors) do
      begin
        // Beta 14 grouped these colors by day, night, or the custom theme.
        if I=ReaderCustomThemeIndex then LegacySlot:=2
        else LegacySlot:=Ord(I>=ReaderFirstNightThemeIndex);
        for J:=0 to 1 do
        begin
          FHeadingColors[I,J]:=Ini.ReadInteger('Reader',Format('ThemeHeadingColor%d_%d',[I,J]),
            Ini.ReadInteger('Reader',Format('HeadingColor%d_%d',[LegacySlot,J]),clDefault));
          if FHeadingColors[I,J]<>clDefault then FHeadingColors[I,J]:=FHeadingColors[I,J] and $00FFFFFF;
        end;
      end;
      for I:=Low(FThemeBackgrounds) to High(FThemeBackgrounds) do
      begin
        FThemeBackgrounds[I]:=NormalizeReaderThemeColor(Ini.ReadInteger('Reader','ThemeBackground'+IntToStr(I),clDefault));
        FThemeTexts[I]:=NormalizeReaderThemeColor(Ini.ReadInteger('Reader','ThemeText'+IntToStr(I),clDefault));
        FThemeProgress[I]:=NormalizeReaderThemeColor(Ini.ReadInteger('Reader','ThemeProgress'+IntToStr(I),clDefault));
      end;
      FInspectionPercent:=EnsureRange(Ini.ReadInteger('Reader','InspectionPercent',150),120,300);
      FInspectionHold:=Ini.ReadBool('Reader','InspectionHold',True);
      FSelectionEnabled:=Ini.ReadBool('Reader','SelectionEnabled',True);
      FInitialRasterScale:=TReaderInitialRasterScale(EnsureRange(
        Ini.ReadInteger('Reader','InitialRasterScale',Ord(rirFitWidth)),0,Ord(High(TReaderInitialRasterScale))));
      FStoredRasterScale:=Ini.ValueExists('Book.'+FIdentity,'Zoom') or
        Ini.ValueExists('Book.'+FIdentity,'OriginalRasterScale');
      // A stored book scale takes precedence over the initial scale of new images.
      FZoom:=EnsureRange(Ini.ReadInteger('Book.'+FIdentity,'Zoom',100),50,300); FNight:=Ini.ReadBool('Reader','Night',False);
      FOriginalRasterScale:=Ini.ReadBool('Book.'+FIdentity,'OriginalRasterScale',False);
      FTheme:=EnsureRange(Ini.ReadInteger('Reader','Theme',IfThen(FNight,5,0)),0,ReaderCustomThemeIndex);
      // Reading has its own palette, including when launched by the catalogue.
      FThemes.ItemIndex:=FTheme; FNight:=ThemeUsesNightColors;
      FHighlightColor:=Ini.ReadInteger('Reader','HighlightColor',$0080E5FF) and $00FFFFFF;
      FUpdatingSearch:=True;
      try
        FSearchCase.Checked:=Ini.ReadBool('Reader','SearchCase',False);
        FSearchWord.Checked:=Ini.ReadBool('Reader','SearchWord',False);
        FSearchAll.Checked:=Ini.ReadBool('Reader','SearchAll',False);
      finally FUpdatingSearch:=False; end;
      if not FManagedWindowPlacement then
      begin
        Work:=Screen.WorkAreaRect;
        Bounds:=Rect(Ini.ReadInteger('Reader','Left',Work.Left+80),Ini.ReadInteger('Reader','Top',Work.Top+50),0,0);
        Bounds.Width:=EnsureRange(Ini.ReadInteger('Reader','Width',820),520,Max(520,Work.Width));
        Bounds.Height:=EnsureRange(Ini.ReadInteger('Reader','Height',680),360,Max(360,Work.Height));
        Bounds.Offset(EnsureRange(Bounds.Left,Work.Left,Max(Work.Left,Work.Right-Bounds.Width))-Bounds.Left,
          EnsureRange(Bounds.Top,Work.Top,Max(Work.Top,Work.Bottom-Bounds.Height))-Bounds.Top);
        Self.Position:=poDesigned;
        BoundsRect:=Bounds; FRestoredBounds:=Bounds;
      end;
    end
    else
    begin
      if FStartPosition>=0 then Position:=FStartPosition
      else Position:=Ini.ReadInteger('Book.'+FIdentity,'Position',0);
      if Assigned(FPDF) then
      begin
        FPage:=EnsureRange(Position,0,FPDF.PageCount-1);
        if ContinuousReading then
          if FStartPosition>=0 then FScrollRestore:=0
          else FScrollRestore:=EnsureRange(Ini.ReadInteger('Book.'+FIdentity,'ScrollFraction',0),0,10000);
      end
      else begin FPages.Clear; FPages.Add(EnsureRange(Position,0,Max(0,FLength-1))); FPage:=0; end;
      FStartPosition:=-1;
    end;
  finally Ini.Free; end;
end;

procedure TfrmBuiltinReader.WMAppTheme(var Message: TMessage);
begin
  RefreshWindowTheme; Message.Result:=0;
end;

procedure TfrmBuiltinReader.SaveSettings;
var Ini: TMemIniFile; Bounds: TRect; I,J,Position: Integer; Unreadable: Boolean;
begin
  if FSettingsFile='' then Exit;
  Ini:=TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    if not FManagedWindowPlacement then
    begin
      if FFullScreen then Bounds:=FNormalBounds
      else if WindowState<>wsNormal then Bounds:=FRestoredBounds else Bounds:=BoundsRect;
      Ini.WriteInteger('Reader','Left',Bounds.Left); Ini.WriteInteger('Reader','Top',Bounds.Top);
      Ini.WriteInteger('Reader','Width',Bounds.Width); Ini.WriteInteger('Reader','Height',Bounds.Height);
    end;
    Ini.WriteInteger('Reader','FontSize',FFontSize);
    Ini.WriteString('Reader','DictionaryExecutable',FDictionaryExecutable);
    Ini.WriteBool('Reader','BookFormatting',FBookFormatting);
    if FChapterNewPageChanged then Ini.WriteBool('Reader','ChapterNewPage',FChapterNewPage);
    if FSubchapterNewPageChanged then Ini.WriteBool('Reader','SubchapterNewPage',FSubchapterNewPage);
    if FEnlargeOpeningCoverChanged then Ini.WriteBool('Reader','EnlargeOpeningCover',FEnlargeOpeningCover);
    if FShowFootnotesChanged then Ini.WriteBool('Reader','ShowFootnotes',FShowFootnotes);
    Ini.WriteBool('Reader','NumberChapters',FNumberChapters);
    Ini.WriteBool('Reader','ShowChapterTicks',FShowChapterTicks);
    Ini.WriteBool('Reader','ShowFullScreenProgress',FShowFullScreenProgress);
    Ini.WriteBool('Reader','DecorativeInitials',FDecorativeInitials);
    Ini.WriteInteger('Reader','InitialsMode',Ord(FInitialsMode));
    // Another open book may have edited another color in this profile.
    for I:=Low(FChangedHeadingColors) to High(FChangedHeadingColors) do
      for J in FChangedHeadingColors[I] do
        Ini.WriteInteger('Reader',Format('ThemeHeadingColor%d_%d',[I,J]),FHeadingColors[I,J]);
    // Another open book may have changed a different color of the same theme.
    for I:=Low(FChangedThemeColors) to High(FChangedThemeColors) do
    begin
      if rtcBackground in FChangedThemeColors[I] then
        Ini.WriteInteger('Reader','ThemeBackground'+IntToStr(I),FThemeBackgrounds[I]);
      if rtcText in FChangedThemeColors[I] then
        Ini.WriteInteger('Reader','ThemeText'+IntToStr(I),FThemeTexts[I]);
      if rtcProgress in FChangedThemeColors[I] then
        Ini.WriteInteger('Reader','ThemeProgress'+IntToStr(I),FThemeProgress[I]);
    end;
    Ini.WriteInteger('Reader','PageLayout',Ord(FPageLayout));
    Ini.WriteInteger('Reader','PageTurn',Ord(FPageTurn));
    Ini.WriteInteger('Reader','PageAppearance',Ord(FPageAppearance));
    Ini.WriteInteger('Reader','MaxTextWidth',FMaxTextWidth);
    Ini.WriteInteger('Reader','InspectionPercent',FInspectionPercent);
    Ini.WriteBool('Reader','InspectionHold',FInspectionHold);
    Ini.WriteBool('Reader','SelectionEnabled',FSelectionEnabled);
    if FInitialRasterScaleChanged then
      Ini.WriteInteger('Reader','InitialRasterScale',Ord(FInitialRasterScale));
    if FInspect then Ini.WriteInteger('Reader','PDFZoom',FInspectZoom) else Ini.WriteInteger('Reader','PDFZoom',FZoom);
    Ini.WriteBool('Reader','Night',FNight);
    Ini.WriteInteger('Reader','Theme',FTheme);
    Ini.WriteInteger('Reader','HighlightColor',FHighlightColor);
    Ini.WriteBool('Reader','SearchCase',FSearchCase.Checked); Ini.WriteBool('Reader','SearchWord',FSearchWord.Checked);
    Ini.WriteBool('Reader','SearchAll',FSearchAll.Checked);
    // A book opened before the last font choice must not restore its old face
    // when saving its reading position.
    Ini.WriteInteger('Reader','LinePercent',FLinePercent); Ini.WriteInteger('Reader','Margin',FMargin);
    if FReady then
    begin
      Ini.WriteString('Book.'+FIdentity,'Title',FBookTitle);
      Position:=VisibleReadingPosition;
      Unreadable:=Assigned(FPDF) and FUnreadablePages.ContainsKey(Position);
      if Unreadable then Position:=Max(0,FLastReadableRasterPage);
      Ini.WriteInteger('Book.'+FIdentity,'Position',Position);
      if not Unreadable and Assigned(FPDF) and ContinuousReading and (FScrollRestore>0) then
        Ini.WriteInteger('Book.'+FIdentity,'ScrollFraction',FScrollRestore)
      else if not Unreadable and Assigned(FPDF) and ContinuousReading and (FScrollTileHeight>0) then
        Ini.WriteInteger('Book.'+FIdentity,'ScrollFraction',MulDiv(FScrollOffset,10000,FScrollTileHeight))
      else Ini.DeleteKey('Book.'+FIdentity,'ScrollFraction');
      if FInspect then Ini.WriteInteger('Book.'+FIdentity,'Zoom',FInspectZoom) else Ini.WriteInteger('Book.'+FIdentity,'Zoom',FZoom);
      Ini.WriteBool('Book.'+FIdentity,'OriginalRasterScale',FOriginalRasterScale);
      if RasterFitsScrollWidth and ContinuousReading then
      begin
        if FInspect then Ini.WriteInteger('Reader','LastRasterZoom',FInspectZoom)
        else Ini.WriteInteger('Reader','LastRasterZoom',FZoom);
        Ini.WriteBool('Reader','LastRasterOriginalScale',FOriginalRasterScale);
      end;
    end;
    SaveMemIniFileAtomically(Ini);
    for I:=Low(FChangedThemeColors) to High(FChangedThemeColors) do FChangedThemeColors[I]:=[];
    for I:=Low(FChangedHeadingColors) to High(FChangedHeadingColors) do FChangedHeadingColors[I]:=[];
    FInitialRasterScaleChanged:=False;
    FChapterNewPageChanged:=False;
    FSubchapterNewPageChanged:=False;
    FEnlargeOpeningCoverChanged:=False;
    FShowFootnotesChanged:=False;
  finally Ini.Free; end;
  if FReady and FReadingMoved and Assigned(FOnProgress) then
    FOnProgress(EnsureRange(Round(ReadingProgress*100),0,100));
end;

function TfrmBuiltinReader.ReaderWorkersRunning: Boolean;
begin
  Result:=(Assigned(FLoader) and (WaitForSingleObject(FLoader.Handle,0)=WAIT_TIMEOUT)) or
    (Assigned(FPageWorker) and (WaitForSingleObject(FPageWorker.Handle,0)=WAIT_TIMEOUT));
end;

procedure TfrmBuiltinReader.FinishClose(Sender: TObject);
begin
  if ReaderWorkersRunning then Exit;
  FPageTimer.Enabled:=False;
  if fsModal in FormState then ModalResult:=FDeferredCloseResult else Close;
end;

procedure TfrmBuiltinReader.CloseReader(Sender: TObject; var Action: TCloseAction);
begin
  if FPrinting then begin Action:=caNone; Exit; end;
  if ReaderWorkersRunning then
  begin
    Action:=caNone;
    if FClosing then Exit;
    FClosing:=True;
    FDeferredCloseResult:=ModalResult;
    FResizeTimer.Enabled:=False;
    FEdgeTimer.Enabled:=False;
    FScrollTimer.Enabled:=False;
    FSeekTimer.Enabled:=False;
    FPaginationTimer.Enabled:=False;
    StopSearch;
    if Assigned(FLoader) then FLoader.Terminate;
    if Assigned(FPageWorker) then FPageWorker.Terminate;
    FreeAndNil(FLoadStatus);
    FreeAndNil(FPageStatus);
    FStatus.Caption:='Закрытие книги…';
    Enabled:=False;
    FPageTimer.OnTimer:=FinishClose;
    FPageTimer.Enabled:=True;
    Exit;
  end;
  StopSearch;
  SaveSettings;
end;

procedure OpenBuiltinReader(Owner: TComponent; const FileName, BookTitle, Identity,
  SettingsFile, PDFLibrary: string; const OnProgress: TProc<Integer>; const OnOpenNote: TProc<TReaderAnnotation>;
  const OnMissingComponent: TProc<string>);
var Form: TfrmBuiltinReader; Requested: TReaderAnnotation; Required: string;
begin
  Requested:=Default(TReaderAnnotation); Form:=TfrmBuiltinReader.Create(Owner);
  try
    Form.OpenBook(FileName,BookTitle,Identity,SettingsFile,PDFLibrary,OnProgress); Form.ShowModal;
    Requested:=Form.FRequestedNote; Required:=Form.RequiredComponent;
  finally Form.Free; end;
  // Release the reader, its worker and the loaded document before opening an
  // optional-component dialog. No modal prompt originates from a worker.
  if Required<>'' then
  begin
    if Assigned(OnMissingComponent) then OnMissingComponent(Required)
    else raise EMHLComponentRequired.Create(Required,'Для иллюстраций этой книги нужен компонент '+Required+'.');
    Exit;
  end;
  if (Requested.ID<>'') and Assigned(OnOpenNote) then OnOpenNote(Requested);
end;

end.
