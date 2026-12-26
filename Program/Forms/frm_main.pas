(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Authors             Oleksiy Penkov (oleksiy.penkov@gmail.com)
  *                     Nick Rymanov   (nrymanov@gmail.com)
  * Created             20.08.2008
  * Description
  *
  * $Id: frm_main.pas 1183 2015-04-01 04:32:39Z koreec $
  *
  * History
  * NickR 06.05.2010    Для уменьшения размера dfm и единообразия интерфейса некоторые компоненты
  *                     заменены своими версиями с заранее настроенными свойствами.
  *
  ****************************************************************************** *)

unit frm_main;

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
  VirtualTrees,
  VirtualTrees.Types,
  StdCtrls,
  ComCtrls,
  Mask,
  ExtCtrls,
  ToolWin,
  ImgList,
  Clipbrd,
  Menus,
  ShellAPI,
  unit_Globals, unit_Consts,
  unit_ProgramUpdates,
  frm_ProgramUpdate,
  frm_MCPSetup,
  frm_OPDS,
  frm_CollectionTextSearch, unit_CollectionTextIndex, unit_CollectionTextWorker,
  frm_LiveFolders, unit_LiveFolders,
  unit_Interfaces, unit_StartupCatalog, unit_BookViewSessions,
  unit_BookDeletionOperation, unit_BookDeletionDialog, unit_BookDeletionSelection,
  unit_LibrarySourceID, unit_BookDeletionReferences,
  XMLIntf,
  XMLDoc,
  pngimage,
  jpeg,
  DB,
  unit_DownloadManagerThread,
  unit_DownloadView,
  unit_Messages,
  files_list,
  ActiveX,
  Buttons,
  MHLSplitter,
  ActnList,
  BookInfoPanel,
  ActnMan,
  MHLSimplePanel,
  BookTreeView,
  unit_SearchPresets,
  unit_SearchQueryModeControl, unit_BookSearchPanel, unit_ContextToolGuide,
  MHLButtonedEdit,
  unit_UserData,
  unit_treeController,
  unit_ColorTabs,
  unit_PublisherSeriesView,
  System.Actions,
  System.ImageList,
  dm_Images, VirtualTrees.BaseAncestorVCL, VirtualTrees.BaseTree,
  VirtualTrees.AncestorVCL,
  unit_Localization, unit_BookInfoPreview, unit_BookCoverGrid, unit_MHLTheme, System.Generics.Collections,
  unit_AuthorFavorites, unit_AuthorFavoriteRefresh, unit_ReaderAnnotations, unit_ReaderSession,
  unit_BookSaveContinuation, unit_BookReviewPreview, unit_CollectionPacking, unit_BookCompressionContinuation,
  unit_BookCompressionOperation, frm_BookCompression, unit_CollectionTransferCleanup, unit_LibraryUpdateContinuation;

const
  WM_RESUME_SQL_CATALOGUE = $8000+372;

type
  TfrmMain = class(TForm, IDownloadView)
    MainMenu: TMainMenu;
    miBook: TMenuItem;
    miQuitApp: TMenuItem;
    pmMain: TPopupMenu;
    pmiReadBook: TMenuItem;
    pmiSendToDevice: TMenuItem;
    N19: TMenuItem;
    miAddFavorites: TMenuItem;
    miDelFavorites: TMenuItem;
    miRate: TMenuItem;
    miSetRate1: TMenuItem;
    miSetRate2: TMenuItem;
    miSetRate3: TMenuItem;
    miSetRate4: TMenuItem;
    miSetRate5: TMenuItem;
    N11: TMenuItem;
    miClearRate: TMenuItem;
    N20: TMenuItem;
    pmiCheckAll: TMenuItem;
    pmiDeselectAll: TMenuItem;
    N23: TMenuItem;
    miCopyClBrd: TMenuItem;
    miContextDeleteBook: TMenuItem;
    pmiBookInfo: TMenuItem;
    miBookDetails: TMenuItem;
    N2: TMenuItem;
    miTools: TMenuItem;
    miSettings: TMenuItem;
    N5: TMenuItem;
    miCollSelect: TMenuItem;
    miDeleteCol: TMenuItem;
    N18: TMenuItem;
    miStat: TMenuItem;
    miRead: TMenuItem;
    miDevice: TMenuItem;
    N7: TMenuItem;
    miCollsettings: TMenuItem;
    miCopyToCollection: TMenuItem;
    miImportSelectedBook: TMenuItem;
    miExplorerImportShortcut: TMenuItem;
    miImportSqlCatalogue: TMenuItem;
    miFb2Import: TMenuItem;
    miAbout: TMenuItem;
    miCheckUpdates: TMenuItem;
    N30: TMenuItem;
    miShowHelp: TMenuItem;
    N17: TMenuItem;
    pmAuthor: TPopupMenu;
    miCopyAuthor: TMenuItem;
    miPdfdjvu: TMenuItem;
    miBookEdit: TMenuItem;
    pmiEditBookMetadata: TMenuItem;
    miRefreshGenres: TMenuItem;
    miDownloadBooks: TMenuItem;
    pmiDownloadBooks: TMenuItem;
    pmCollection: TPopupMenu;
    miUpdate: TMenuItem;
    miUpdateFromFile: TMenuItem;
    miGoToAuthor: TMenuItem;
    tlbrMain: TToolBar;
    tbtnSearchSeparator: TToolButton;
    tbtnCollectionTextSearch: TToolButton;
    tbtnCatalogSearch: TToolButton;
    tbtnRead: TToolButton;
    tbSendToDevice: TToolButton;
    tbtnRus: TToolButton;
    tbtnEng: TToolButton;
    tbSelectAll: TToolButton;
    tbCollapse: TToolButton;
    tbtnShowCover: TToolButton;
    tbtnShowDeleted: TToolButton;
    RzSep1: TToolButton;
    RzSep2: TToolButton;
    RzSep3: TToolButton;
    RzSep4: TToolButton;
    RzSep5: TToolButton;
    RzSep6: TToolButton;
    BtnFav_add: TToolButton;
    tbtnSettings: TToolButton;
    pmScripts: TPopupMenu;
    pmiScripts: TMenuItem;
    mmiScripts: TMenuItem;
    miSyncOnline: TMenuItem;
    btnSwitchTreeMode: TToolButton;
    tbtnWizard: TToolButton;
    tbtnShowLocalOnly: TToolButton;
    tbtnDownloadList_Add: TToolButton;
    N1: TMenuItem;
    miGoSite: TMenuItem;
    pgControl: TPageControl;
    tsSearch: TTabSheet;
    tsByGroup: TTabSheet;
    ilFileTypes: TImageList;
    tsByAuthor: TTabSheet;
    tvAuthors: TVirtualStringTree;
    pnAuthorSearch: TMHLSimplePanel;
    lblAuthorsSearch: TLabel;
    tbClearEdAuthor: TSpeedButton;
    edLocateAuthor: TEdit;
    pnAuthorBooksTitle: TMHLSimplePanel;
    lblBooksTotalA: TLabel;
    ipnlAuthors: TInfoPanel;
    pmHeaders: TPopupMenu;
    N3: TMenuItem;
    N4: TMenuItem;
    N8: TMenuItem;
    N10: TMenuItem;
    N12: TMenuItem;
    N13: TMenuItem;
    N15: TMenuItem;
    N21: TMenuItem;
    N22: TMenuItem;
    N25: TMenuItem;
    N27: TMenuItem;
    tsBySerie: TTabSheet;
    pnSeriesView: TMHLSimplePanel;
    tvSeries: TVirtualStringTree;
    pnSerieSearch: TMHLSimplePanel;
    lblSerieSearch: TLabel;
    btnClearEdSeries: TSpeedButton;
    edLocateSeries: TEdit;
    pnSerieBooksView: TMHLSimplePanel;
    pnSerieBooksTitle: TMHLSimplePanel;
    lblBooksTotalS: TLabel;
    ipnlSeries: TInfoPanel;
    tsByGenre: TTabSheet;
    pnGenresView: TMHLSimplePanel;
    tvGenres: TVirtualStringTree;
    pnGenreBooksView: TMHLSimplePanel;
    pnGenreBooksTitle: TMHLSimplePanel;
    lblBooksTotalG: TLabel;
    lblGenreTitle: TLabel;
    btnShowGenreBooks: TButton;
    ipnlGenres: TInfoPanel;
    TrayIcon: TTrayIcon;
    pmTray: TPopupMenu;
    N29: TMenuItem;
    N32: TMenuItem;
    N33: TMenuItem;
    tsDownload: TTabSheet;
    pmDownloadList: TPopupMenu;
    mi_dwnl_LocateAuthor: TMenuItem;
    N35: TMenuItem;
    mi_dwnl_Delete: TMenuItem;
    N34: TMenuItem;
    tlbrDownloadList: TToolBar;
    BtnDwnldUp: TToolButton;
    BtnDwnldDown: TToolButton;
    BtnDelete: TToolButton;
    BtnFirstRecord: TToolButton;
    BtnLastRecord: TToolButton;
    DlSep1: TToolButton;
    DlSep2: TToolButton;
    lblAuthor: TLabel;
    lblSeries: TLabel;
    btnStartDownload: TToolButton;
    btnPauseDownload: TToolButton;
    Panel1: TMHLSimplePanel;
    RzPanel2: TMHLSimplePanel;
    lblDownloadState: TLabel;
    lblDnldAuthor: TLabel;
    lblDnldTitle: TLabel;
    lblDownloadCount: TLabel;
    BtnSave: TToolButton;
    N28: TMenuItem;
    N37: TMenuItem;
    miAddToSearch: TMenuItem;
    miINPXCollectionExport: TMenuItem;
    N38: TMenuItem;
    pnGroupsView: TMHLSimplePanel;
    tvGroups: TVirtualStringTree;
    RzPanel8: TMHLSimplePanel;
    pnGroupBooksView: TMHLSimplePanel;
    ipnlFavorites: TInfoPanel;
    lblTotalBooksF: TLabel;
    pmGroups: TPopupMenu;
    GroupMenuItem: TMenuItem;
    btnAddGroup: TButton;
    btnDeleteGroup: TButton;
    btnClearGroup: TButton;
    pmiGroups: TMenuItem;
    pnGroupBooksTitle: TMHLSimplePanel;
    lblBooksTotalF: TLabel;
    lblGroups: TLabel;
    N39: TMenuItem;
    N40: TMenuItem;
    N41: TMenuItem;
    N14: TMenuItem;
    miImportUserData: TMenuItem;
    miExportUserData: TMenuItem;
    miReaded: TMenuItem;
    N44: TMenuItem;
    N42: TMenuItem;
    N45: TMenuItem;
    SearchParams: TCategoryPanelGroup;
    ctpOther: TCategoryPanel;
    Label30: TLabel;
    Label2: TLabel;
    Label4: TLabel;
    cbDate: TComboBox;
    cbLang: TComboBox;
    cbDownloaded: TComboBox;
    cbDeleted: TCheckBox;
    cbCollapseMultiSeriesResults: TCheckBox;
    ctpFile: TCategoryPanel;
    Label27: TLabel;
    Label29: TLabel;
    Label28: TLabel;
    edFFile: TMHLButtonedEdit;
    edFFolder: TMHLButtonedEdit;
    edFExt: TMHLButtonedEdit;
    pnSearchBooksView: TMHLSimplePanel;
    ipnlSearch: TInfoPanel;
    pnlFullSearch: TMHLSimplePanel;
    lblTotalBooksFL: TLabel;
    Label1: TLabel;
    cbPresetName: TComboBox;
    btnDeletePreset: TButton;
    btnSavePreset: TButton;
    btnClearFilterEdits: TButton;
    btnApplyFilter: TButton;
    BalloonHint1: TBalloonHint;
    miRepairDataBase: TMenuItem;
    N6: TMenuItem;
    miCompactDataBase: TMenuItem;
    ctpBook: TCategoryPanel;
    Label5: TLabel;
    pnSearchAuthor: TPanel;
    edFFullName: TMHLButtonedEdit;
    Label24: TLabel;
    edFTitle: TMHLButtonedEdit;
    Label26: TLabel;
    edFSeries: TMHLButtonedEdit;
    edFGenre: TMHLButtonedEdit;
    Label6: TLabel;
    N31: TMenuItem;
    miFastBookSearch: TMenuItem;
    pmiSelectAll: TMenuItem;
    pbDownloadProgress: TProgressBar;
    miFBDImport: TMenuItem;
    miShowEditToolbar: TMenuItem;
    tlbrEdit: TToolBar;
    tbtnEditAuthor: TToolButton;
    tbtnEditSeries: TToolButton;
    tbtnEditGenre: TToolButton;
    tbtnEditBook: TToolButton;
    tbtnSplitter1: TToolButton;
    tbtnFBD: TToolButton;
    tbtnSplitter2: TToolButton;
    tbtnDeleteBook: TToolButton;
    tbtnAutoFBD: TToolButton;
    tbtnHelp: TToolButton;
    N46: TMenuItem;
    miExportToHTML: TMenuItem;
    txt1: TMenuItem;
    RTF1: TMenuItem;
    edFAnnotation: TMHLButtonedEdit;
    Label7: TLabel;
    pnAuthorsView: TMHLSimplePanel;
    pnAuthorBooksView: TMHLSimplePanel;
    AuthorsViewSplitter: TMHLSplitter;
    AuthorBookInfoSplitter: TMHLSplitter;
    Actions: TActionList;
    acShowRusAlphabet: TAction;
    acShowEngAlphabet: TAction;
    miShowRusAlphabet: TMenuItem;
    miShowEngAlphabet: TMenuItem;
    acShowEditToolbar: TAction;
    N49: TMenuItem;
    acShowMainToolbar: TAction;
    acShowStatusbar: TAction;
    miShowMainToolbar: TMenuItem;
    miShowStatusbar: TMenuItem;
    miView: TMenuItem;
    acShowBookInfoPanel: TAction;
    miShowBookInfo: TMenuItem;
    SeriesViewSplitter: TMHLSplitter;
    SerieBookInfoSplitter: TMHLSplitter;
    GenresViewSplitter: TMHLSplitter;
    GenreBookInfoSplitter: TMHLSplitter;
    SearchViewSplitter: TMHLSplitter;
    SearchBookInfoSplitter: TMHLSplitter;
    pnSearchView: TMHLSimplePanel;
    pnSearchControl: TMHLSimplePanel;
    GroupsViewSplitter: TMHLSplitter;
    GroupBookInfoSplitter: TMHLSplitter;
    tbtnClear: TToolButton;
    tvBooksA: TBookTree;
    tvBooksS: TBookTree;
    tvBooksG: TBookTree;
    tvBooksSR: TBookTree;
    tvBooksF: TBookTree;
    tvDownloadList: TBookTree;
    acShowBookCover: TAction;
    acShowBookAnnotation: TAction;
    miViewExtra: TMenuItem;
    miShowBookCover: TMenuItem;
    miShowBookAnnotation: TMenuItem;
    acBookSetRate1: TAction;
    acBookSetRate2: TAction;
    acBookSetRate3: TAction;
    acBookSetRate4: TAction;
    acBookSetRate5: TAction;
    acBookSetRateClear: TAction;
    acGroupCreate: TAction;
    acGroupDelete: TAction;
    acGroupClear: TAction;
    acGroupExportMetabib: TAction;
    acGroupExportDestination: TAction;
    miGroupExportMetabib: TMenuItem;
    miGroupExportDestination: TMenuItem;
    miPopupGroupExportMetabib: TMenuItem;
    miPopupGroupExportDestination: TMenuItem;
    StatusBar: TPanel;
    spStatus: TLabel;
    spHint: TLabel;
    spInfo: TLabel;
    acSavePreset: TAction;
    acDeletePreset: TAction;
    acApplyPreset: TAction;
    acClearPreset: TAction;
    acEditAuthor: TAction;
    acEditSerie: TAction;
    acEditGenre: TAction;
    acEditBook: TAction;
    acEditBookMetadata: TAction;
    acEditConvert2FBD: TAction;
    acEditAutoConvert2FBD: TAction;
    N36: TMenuItem;
    N47: TMenuItem;
    N48: TMenuItem;
    N50: TMenuItem;
    N51: TMenuItem;
    miEditBookMetadata: TMenuItem;
    N52: TMenuItem;
    FBD1: TMenuItem;
    FBD2: TMenuItem;
    acGroupEdit: TAction;
    pmGroupActions: TPopupMenu;
    N9: TMenuItem;
    N26: TMenuItem;
    N58: TMenuItem;
    N59: TMenuItem;
    tbarAuthorsRus: TToolBar;
    tbarAuthorsEng: TToolBar;
    tbarSeriesEng: TToolBar;
    tbarSeriesRus: TToolBar;
    acBookRead: TAction;
    pmiBookWebSearch: TMenuItem;
    pmiSearchBookOnline: TMenuItem;
    pmiSearchAuthorOnline: TMenuItem;
    acBookDetails: TAction;
    acBookSend2Device: TAction;
    acBookAdd2DownloadList: TAction;
    acBookMarkAsRead: TAction;
    acBookAdd2Favorites: TAction;
    acBookRemoveFromGroup: TAction;
    acBookShowInfo: TAction;
    acBookCopy2Collection: TAction;
    acBookDelete: TAction;
    acApplicationExit: TAction;
    acCollectionNew: TAction;
    acCollectionSelect: TAction;
    acCollectionProperties: TAction;
    acCollectionStatistics: TAction;
    acCollectionDelete: TAction;
    acViewTreeView: TAction;
    acViewTableView: TAction;
    acViewHideDeletedBooks: TAction;
    acViewShowLocalOnly: TAction;
    acToolsQuickSearch: TAction;
    acCatalogSearch: TAction;
    acCollectionTextSearch: TAction;
    acToolsUpdateOnlineCollections: TAction;
    acCollectionUpdateFromFile: TAction;
    N83: TMenuItem;
    acToolsClearReadFolder: TAction;
    acToolsRunScript: TAction;
    acToolsSettings: TAction;
    acHelpHelp: TAction;
    acHelpCheckUpdates: TAction;
    acHelpProgramSite: TAction;
    acHelpAbout: TAction;
    N60: TMenuItem;
    N61: TMenuItem;
    N62: TMenuItem;
    N63: TMenuItem;
    N64: TMenuItem;
    N65: TMenuItem;
    N66: TMenuItem;
    N67: TMenuItem;
    N68: TMenuItem;
    N69: TMenuItem;
    miAdd2Favorites: TMenuItem;
    miAddToGroup: TMenuItem;
    miRemoveFromGroup: TMenuItem;
    N73: TMenuItem;
    N74: TMenuItem;
    N75: TMenuItem;
    N76: TMenuItem;
    acViewTreeView1: TMenuItem;
    acViewTableView1: TMenuItem;
    acViewSelectColumns: TAction;
    N77: TMenuItem;
    N78: TMenuItem;
    N79: TMenuItem;
    N16: TMenuItem;
    acImportFb2Zip: TAction;
    acImportFb2: TAction;
    acImportSelectedBook: TAction;
    acImportNonFB2: TAction;
    acImportFBD: TAction;
    acImportUserData: TAction;
    acExport2HTML: TAction;
    acExport2Txt: TAction;
    acExport2RTF: TAction;
    acExport2INPX: TAction;
    acExportUserData: TAction;
    acCollectionUpdateGenres: TAction;
    acCollectionSyncFiles: TAction;
    acCollectionRepair: TAction;
    acCollectionCompact: TAction;
    N24: TMenuItem;
    N43: TMenuItem;
    N80: TMenuItem;
    N81: TMenuItem;
    N82: TMenuItem;
    Label8: TLabel;
    cbLibRate: TComboBox;
    edFKeyWords: TMHLButtonedEdit;
    Label3: TLabel;
    tmrCheckUpdates: TTimer;
    BookID1: TMenuItem;
    miBookInfoPriority: TMenuItem;
    acViewSetInfoPriority: TAction;
    tmrSearchA: TTimer;
    tmrSearchS: TTimer;
    cbLangSelectA: TComboBox;
    cbReaded: TCheckBox;
    cbLangSelectS: TComboBox;
    cbLangSelectG: TComboBox;
    cbLangSelectF: TComboBox;
    lblLang: TLabel;
    lbl1: TLabel;
    lbl2: TLabel;
    lbl3: TLabel;
    pmMarkSelected: TMenuItem;
    ToolButton4: TToolButton;
    ToolButton6: TToolButton;

    procedure FormCreate(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormDestroy(Sender: TObject);
    procedure FormAfterMonitorDpiChanged(Sender: TObject; OldDPI, NewDPI: Integer);
    procedure FormShortCut(var Msg: TWMKey; var Handled: Boolean);

    procedure tvAuthorsChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
    procedure tvAuthorsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);

    procedure tvSeriesChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
    procedure tvSeriesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);

    procedure tvGenresChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
    procedure tvGenresKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnShowGenreBooksClick(Sender: TObject);

    procedure tvGroupsChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
    procedure tvGroupsDragDrop(Sender: TBaseVirtualTree; Source: TObject; DataObject: IDataObject; Formats: TFormatArray; Shift: TShiftState; Pt: TPoint; var Effect: Integer; Mode: TDropMode);
    procedure tvGroupsDragOver(Sender: TBaseVirtualTree; Source: TObject; Shift: TShiftState; State: TDragState; Pt: TPoint; Mode: TDropMode; var Effect: Integer; var Accept: Boolean);
    procedure tvGroupsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);

    procedure tvBooksTreeHeaderClick(Sender: TVTHeader; HitInfo: TVTHeaderHitInfo);
    procedure SelectorHeaderClick(Sender: TVTHeader; HitInfo: TVTHeaderHitInfo);
    procedure ConfigureSelectorHeader(Tree: TVirtualStringTree; const NameCaption: string);
    procedure SelectorHeaderQueryElements(Sender: TVTHeader; var PaintInfo: THeaderPaintInfo;
      var Elements: THeaderPaintElements);
    procedure SelectorHeaderDraw(Sender: TVTHeader; var PaintInfo: THeaderPaintInfo;
      const Elements: THeaderPaintElements);
    procedure tvBooksTreeMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure tvBooksTreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure tvBooksTreeChange(Sender: TBaseVirtualTree; Node: PVirtualNode);

    procedure ReadBookExecute(Sender: TObject);
    procedure SendToDeviceExecute(Sender: TObject);
    procedure Add2DownloadListExecute(Sender: TObject);
    procedure MarkAsReadedExecute(Sender: TObject);
    procedure BookSetRateExecute(Sender: TObject);
    procedure DeleteBookExecute(Sender: TObject);
    procedure QuitAppExecute(Sender: TObject);

    procedure ShowNewCollectionWizard(Sender: TObject);
    procedure ShowCollectionSettingsExecute(Sender: TObject);
    procedure ShowCollectionStatisticsExecute(Sender: TObject);
    procedure ImportSelectedBookExecute(Sender: TObject);
    procedure ImportSelectedBookUpdate(Sender: TObject);
    procedure ExplorerImportShortcutClick(Sender: TObject);
    procedure ImportSqlCatalogueClick(Sender: TObject);
    procedure ImportFb2Execute(Sender: TObject);
    procedure ImportFb2Update(Sender: TObject);
    procedure ImportNonFB2Execute(Sender: TObject);
    procedure ImportFBDExecute(Sender: TObject);
    procedure ImportNonFB2Update(Sender: TObject);
    procedure ImportUserDataExecute(Sender: TObject);
    procedure Export2HTMLExecute(Sender: TObject);
    procedure Export2INPXExecute(Sender: TObject);
    procedure ExportUserDataExecute(Sender: TObject);
    procedure UpdateGenresExecute(Sender: TObject);
    procedure SyncFilesExecute(Sender: TObject);
    procedure ReviewMissingBooksExecute(Sender: TObject);
    procedure UpdateMissingBooksCommand(Sender: TObject);
    procedure RepairDataBaseExecute(Sender: TObject);
    procedure CompactDataBaseExecute(Sender: TObject);
    procedure DeleteCollectionExecute(Sender: TObject);
    procedure AddGroupExecute(Sender: TObject);
    procedure AddGroupUpdate(Sender: TObject);
    procedure RenameGroupExecute(Sender: TObject);
    procedure EditGroupUpdate(Sender: TObject);
    procedure ClearGroupExecute(Sender: TObject);
    procedure ClearGroupUpdate(Sender: TObject);
    procedure DeleteGroupExecute(Sender: TObject);
    procedure ExportGroupMetabibExecute(Sender: TObject);
    procedure GroupExportDestinationExecute(Sender: TObject);
    procedure GroupExportMetabibUpdate(Sender: TObject);

    procedure EditBookExecute(Sender: TObject);
    procedure Conver2FBDExecute(Sender: TObject);
    procedure EditAuthorExecute(Sender: TObject);
    procedure EditAuthorUpdate(Sender: TObject);
    procedure EditSeriesExecute(Sender: TObject);
    procedure EditSerieUpdate(Sender: TObject);
    procedure EditGenresExecute(Sender: TObject);
    procedure EditGenreUpdate(Sender: TObject);

    procedure ShowMainToolbarExecute(Sender: TObject);
    procedure ShowMainToolbarUpdate(Sender: TObject);
    procedure ShowEditToolbarExecute(Sender: TObject);
    procedure ShowEditToolbarUpdate(Sender: TObject);
    procedure ShowRusAlphabetExecute(Sender: TObject);
    procedure ShowRusAlphabetUpdate(Sender: TObject);
    procedure ShowEngAlphabetExecute(Sender: TObject);
    procedure ShowEngAlphabetUpdate(Sender: TObject);
    procedure ShowStatusbarExecute(Sender: TObject);
    procedure ShowStatusbarUpdate(Sender: TObject);
    procedure ShowBookInfoPanelExecute(Sender: TObject);
    procedure ShowBookInfoPanelUpdate(Sender: TObject);
    procedure ShowBookCoverExecute(Sender: TObject);
    procedure ShowBookCoverUpdate(Sender: TObject);
    procedure ShowBookAnnotationExecute(Sender: TObject);
    procedure ShowBookAnnotationUpdate(Sender: TObject);
    procedure HideDeletedBooksExecute(Sender: TObject);
    procedure HideDeletedBooksUpdate(Sender: TObject);
    procedure ShowLocalOnlyExecute(Sender: TObject);
    procedure ShowLocalOnlyUpdate(Sender: TObject);

    procedure QuickSearchExecute(Sender: TObject);
    procedure ShowCollectionTextSearch(Sender: TObject);
    procedure CatalogSearchExecute(Sender: TObject);
    procedure CatalogSearchUpdate(Sender: TObject);
    procedure UpdateOnlineCollectionExecute(Sender: TObject);
    procedure UpdateCollectionFromFileExecute(Sender: TObject);
    procedure LibraryUpdateSourcesExecute(Sender: TObject);
    procedure LibraryUpdateSourcesBeginApply(Sender: TObject);
    procedure ShowLibraryUpdateRecoveryReport(Sender: TObject);
    procedure LibraryUpdateActionUpdate(Sender: TObject);
    procedure UpdateCollectionFromFileUpdate(Sender: TObject);
    procedure ClearReadFolderExecute(Sender: TObject);
    procedure BookCacheActionUpdate(Sender: TObject);
    procedure ChangeSettingsExecute(Sender: TObject);

    procedure ShowHelpExecute(Sender: TObject);
    procedure CheckUpdatesExecute(Sender: TObject);
    procedure GoSiteExecute(Sender: TObject);
    procedure ShowAboutExecute(Sender: TObject);
    procedure ShowDiagnosticsExecute(Sender: TObject);

    procedure tbSelectAllClick(Sender: TObject);
    procedure pmiCheckAllClick(Sender: TObject);
    procedure pmiDeselectAllClick(Sender: TObject);
    procedure miCopyClBrdClick(Sender: TObject);

    procedure AddBookToGroup(Sender: TObject);
    procedure DeleteBookFromGroup(Sender: TObject);

    procedure cbPresetNameSelect(Sender: TObject);
    procedure DoClearFilter(KeepPreset: boolean);
    procedure ShowUpdatedBooks(CollectionID: Integer);
    procedure DoApplyFilter(Sender: TObject);
    procedure PresetFieldKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ShowGenreEditor(Sender: TObject);
    procedure edFGenreKeyPress(Sender: TObject; var Key: Char);
    procedure ShowExpressionEditor(Sender: TObject);
    procedure SaveSearchPreset(Sender: TObject);
    procedure DeleteSearchPreset(Sender: TObject);
    procedure SavePresetUpdate(Sender: TObject);
    procedure DeletePresetUpdate(Sender: TObject);

    procedure tbCollapseClick(Sender: TObject);
    procedure edLocateAuthorChange(Sender: TObject);
    procedure miActiveCollectionClick(Sender: TObject);
    procedure CopyToCollectionClick(Sender: TObject);
    procedure miGoToAuthorClick(Sender: TObject);
    procedure ShowBookInfo(Sender: TObject);
    procedure ShowBookInfoPage(Sender: TObject; EditDescription: PBookRecord);
    procedure BookDetailsUpdate(Sender: TObject);
    procedure BookWebSearchClick(Sender: TObject);
    procedure miCopyAuthorClick(Sender: TObject);
    procedure pgControlChange(Sender: TObject);

    procedure btnSwitchTreeModeClick(Sender: TObject);
    procedure tbClearEdAuthorClick(Sender: TObject);
    procedure btnClearEdSeriesClick(Sender: TObject);
    procedure HeaderPopupItemClick(Sender: TObject);
    procedure SelectColumnsExecute(Sender: TObject);
    procedure SelectColumnsUpdate(Sender: TObject);
    procedure N27Click(Sender: TObject);
    procedure InfoPanelResize(Sender: TObject);
    procedure TrayIconDblClick(Sender: TObject);
    procedure N33Click(Sender: TObject);
    procedure btnStartDownloadClick(Sender: TObject);
    procedure btnPauseDownloadClick(Sender: TObject);
    procedure btnDeleteDownloadClick(Sender: TObject);
    procedure mi_dwnl_LocateAuthorClick(Sender: TObject);
    procedure btnClearDownloadClick(Sender: TObject);
    procedure MoveDwnldListNodes(Sender: TObject);
    procedure BtnSaveClick(Sender: TObject);
    procedure edLocateAuthorKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure miAddToSearchClick(Sender: TObject);
    procedure pmAuthorPopup(Sender: TObject);
    procedure GroupMenuItemClick(Sender: TObject);
    procedure miDeleteFilesClick(Sender: TObject);
    procedure pmiSelectAllClick(Sender: TObject);
    procedure tbtnAutoFBDClick(Sender: TObject);
    procedure AuthorLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
    procedure GenreLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
    procedure SeriesLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
    procedure UpdateBookAction(Sender: TObject);
    procedure tmrCheckUpdatesTimer(Sender: TObject);
    procedure acBookAdd2FavoritesExecute(Sender: TObject);
    procedure acBookRemoveFromGroupExecute(Sender: TObject);
    procedure acViewSetInfoPriorityExecute(Sender: TObject);
    procedure tmrSearchSTimer(Sender: TObject);
    procedure tmrSearchATimer(Sender: TObject);
    procedure edLocateSeriesChange(Sender: TObject);
    procedure cbLangSelectAChange(Sender: TObject);
    procedure btnClearFilterEditsClick(Sender: TObject);
    procedure pmMarkSelectedClick(Sender: TObject);
    procedure tvAuthorsMeasureTextHeight(Sender: TBaseVirtualTree;
      TargetCanvas: TCanvas; Node: PVirtualNode; Column: TColumnIndex;
      const Text: string; var Extent: Integer);

  published
    procedure DrawNavigationTab(Control: TCustomTabControl; TabIndex: Integer;
      const Rect: TRect; Active: Boolean);
    procedure OnSetAuthorFilter(Sender: TObject);
    procedure OnSetSerieFilter(Sender: TObject);

  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure DoCreate; override;
    procedure DoShow; override;
    procedure DoHide; override;
    procedure WMDropFiles(var Message: TWMDropFiles); message WM_DROPFILES;
    procedure WMGetSysCommand(var Message: TMessage); message WM_SYSCOMMAND;
    procedure OnChangeLocalStatus(var Message: TLocalStatusChangedMessage); message WM_MHL_CHANGELOCALSTATUS;

  private type
    TView = (AuthorsView, SeriesView, GenresView, SearchView, FavoritesView, DownloadView, PublisherSeriesView, PublishersView);

    TSortSetting = record
      Column: TColumnIndex;
      Direction: TSortDirection;
    end;

  private
    FDMThread: TDownloadManagerThread;

    // Узел очереди, который сейчас загружается. Курсор принадлежит форме, а не
    // потоку: только форма знает, когда узел исчезает из дерева.
    FDownloadNode: PVirtualNode;

    FCurrentBookOnly: Boolean;
    FPendingReaderSession: TReaderSessionRequest;
    FPendingReaderSaved: Boolean;
    FCloseAfterReaderPreparation: Boolean;
    FSaveContinuation: TBookSaveContinuation;
    FResumingSave: Boolean;
    FReadBuiltinAction, FReadExternalAction, FOpenArchiveAction, FLocationAction, FChooseReaderAction: TAction;
    FMetadataFillAction: TAction;
    FStartupLoading, FStartupWindowPainted, FStartupCloseRequested: Boolean;
    FSqlCatalogueResumed: Boolean;
    FStartupStep: Integer;
    FStartupTimer: TTimer;
    FStartupCatalog: TStartupCatalogLoader;
    FStartupData: TStartupCatalogData;
    FStartupMenuEnabled: TArray<Boolean>;
    FStartupMainButtons, FStartupEditButtons: TArray<Boolean>;
    procedure StartupPaint(var Message: TWMPaint); message WM_PAINT;
    procedure ResumeBookSave(var Message: TMessage); message WM_RESUME_BOOK_SAVE;
    procedure OpenCatalogueReader(const Resolved, Snapshot: TBookRecord;
      const LibraryNamespace: string; RequirePersonal: Boolean; const InitialSearch: string = '';
      const HistoryOverride: string = '');
    procedure RunCatalogueReader(const Request: TReaderSessionRequest; const Snapshot: TBookRecord;
      const LibraryNamespace: string);
    procedure SavePendingCatalogueReader(Persist: Boolean);
    procedure ResumePendingCatalogueReader;
    procedure StartupTick(Sender: TObject);
    procedure FinishInitialLoading(Failed: Boolean = False);
    procedure UpdateBookToolbarForView;
    procedure UpdateMarkAllHint(Sender: TObject);
    function NextDisplayedBookNode(Tree: TBookTree; Previous: PVirtualNode): PVirtualNode;
    function NextVisibleBookMark(Tree: TBookTree; out Mark: Boolean): Boolean;
    function ConfirmGroupChange(const Group: TGroupData; Remove: Boolean): Boolean;
    function SearchCompletionMessage: string;
    procedure UpdateSearchEmptyMessage(Cancelled: Boolean);
    function StartupWorkersRunning: Boolean;
    procedure StopInitialLoading;
    procedure StartInitialCatalogRead(View: TView);
  private
    FInvisible: Boolean;
    FThemeToolbar: TToolBar;
    FThemeButton: TToolButton;
    FWindowsThemeOffer, FWindowsThemeOfferContent: TPanel;
    FWindowsThemeOfferText: TLabel;
    FWindowsThemeOfferApply, FWindowsThemeOfferDismiss: TButton;
    FUpdatingWindowsThemeOfferLayout: Boolean;
    FLoadedBookViews: set of TView;
    FPendingLangFilters: array[TView] of Integer;
    FPendingAuthorBookID: Integer;
    FPendingSeriesBookID: Integer;
    FPublisher, FPublishers: TPublisherSeriesView;
    FSelectedPublisherName: string;
    FSelectedPublisherBook: TBookKey;
    FPublisherListLoaded: Boolean;
    FBookInfoUpdateCount: Integer;
    FBookPreviews: array[0..PAGE_PUBLISHERS] of TBookInfoPreview;
    FCoverGrid: TBookCoverGrid;
    FBookModeBar: TPanel;
    FListModeButton, FCoverModeButton: TRadioButton;
    FGroupBooksButton: TButton;
    FCoverSize, FCoverSort: TComboBox;
    FCoverDirection: TButton;
    FCoverOrders: array[0..PAGE_PUBLISHERS] of TBookSortKey;
    FBookModeMenu: TMenuItem;
    FCoverMode: Boolean;
    FSearchPreviewBook: TBookKey;
    FBookReviews: array[0..PAGE_PUBLISHERS] of TBookReviewPreview;
    FBookListCancel: TButton;
    FBookListLoading, FBookListCancelled, FBookListClose, FBookListInput: Boolean;
    FStreamingTree: TBookTree;
    FListAcceptInput: Boolean;
    FBookListLastPump, FCacheMenuUpdated: UInt64;
    FStaleSelectors: set of TView;
    FGenreCountsWorker: TGenreCountsLoader;
    FGenreCountsTimer: TTimer;
    FGenreCountsReady, FGenreCountsIncludeNested: Boolean;
    FLastPublisherSeriesID: Integer;
    FLastPublisherBookID: TBookKey;
    FPendingPublisherBookID: Integer;
    FTimerDone: Boolean;
    FIgnoreAuthorChange: Boolean;
    FViewLanguageSelected: array[TView] of Boolean;
    FLocales: TArray<TLocaleInfo>;
    FOPDSForm: TfrmOPDS;
    procedure UpdateThemeToolbar;
    procedure UpdateWindowsThemeOfferLayout;
    procedure WindowsThemeOfferResize(Sender: TObject);
    procedure WindowsThemeOfferAccept(Sender: TObject);
    procedure WindowsThemeOfferDismiss(Sender: TObject);
    procedure WMSettingChange(var Message: TMessage); message WM_SETTINGCHANGE;
    procedure WMApplicationTheme(var Message: TMessage); message WM_MHL_APP_THEME;
    procedure ShowOPDS(Sender: TObject);
    procedure ShowLiveFolders(Sender: TObject);
    procedure LiveFolderTick(Sender: TObject);
    procedure StartLiveFolders;
    function LiveFolderCanChange(const Watch: TLiveFolderWatch): Boolean;
    procedure OpenCollectionTextHit(const Collection: TCollectionInfo;
      const Hit: TCollectionTextHit; const Phrase: string);

    function IsSelectedBookNode(Node: PVirtualNode; Data: PBookRecord): Boolean;
    procedure RemoveSelectedBooks(const OnlyFiles: Boolean);
    procedure RemoveGroupedBooks(const OnlyFiles: Boolean);
    procedure DeleteSelectorBooksClick(Sender:TObject);
    procedure MergeSelectorNamesClick(Sender: TObject);
    function SelectedDeletionSelectors(out Mode:TBookIteratorMode):TArray<TBookDeletionSelector>;
    function BookDeletionJournalRoot: string;
    procedure StartBookDeletion(Operation: TBookDeletionOperation; ShowProgress: Boolean; ReviewArchives: Boolean = True);
    procedure BookDeletionTick(Sender: TObject);
    procedure ExplorerImportTick(Sender: TObject);
    procedure ExplorerFilesDragOver(Sender: TBaseVirtualTree; Source: TObject; Shift: TShiftState;
      State: TDragState; Pt: TPoint; Mode: TDropMode; var Effect: Integer; var Accept: Boolean);
    procedure ExplorerFilesDragDrop(Sender: TBaseVirtualTree; Source: TObject; DataObject: TVTDragDataObject;
      Formats: TFormatArray; Shift: TShiftState; Pt: TPoint; var Effect: Integer; Mode: TDropMode);
    procedure SelectFilesForCollectionImport(CollectionID: Integer);
    procedure ImportBooksFromFiles(const FileNames: TArray<string>; CollectionID: Integer);
    procedure StopBookDeletion(Sender: TObject);
    procedure ConfirmArchiveDeletion(AllRemaining: Boolean);
    procedure RefreshAfterBookDeletion(const CollectionID: Integer; RemoveRecords: Boolean;
      GroupsOnly: Boolean = False);



    procedure ReadINIData;

    function GetViewTree(view: TView): TBookTree;
    procedure GetActiveTree(var Tree: TBookTree);
    procedure Selection(SelState: Boolean);
    function LocateAuthor(const Text: string; TargetID: Integer = 0): Boolean;
    function LocateSeries(const Text: string; TargetID: Integer = 0): Boolean;
    procedure CreateSelectorNavigation;
    procedure CreateBookModeBar;
    procedure UpdateBookModeBar;
    procedure BookModeClick(Sender: TObject);
    procedure BookCoverSizeChanged(Sender: TObject);
    procedure CoverSortChanged(Sender: TObject);
    procedure SyncCoverSort(Tree: TBookTree);
    procedure AlignBookCoverSize(Sender: TWinControl; Control: TControl;
      var NewLeft, NewTop, NewWidth, NewHeight: Integer; var AlignRect: TRect;
      AlignInfo: TAlignInfo);
    procedure BookGridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GroupBooksClick(Sender: TObject);
    procedure GroupBookMarksClick(Sender: TObject);
    procedure PrepareFbdCopiesClick(Sender: TObject);
    function ActiveNavigationSelector: TVirtualStringTree;
    function AdjacentSelectorNode(Tree: TVirtualStringTree; Backward: Boolean): PVirtualNode;
    procedure MoveSelector(Backward: Boolean);
    procedure SelectorNavigationExecute(Sender: TObject);
    procedure SelectorNavigationUpdate(Sender: TObject);
    function HandleSelectorNavigationKey(var Key: Word; Shift: TShiftState): Boolean;
    procedure CreatePublisherSeriesView;
    procedure CreatePublishersView;
    procedure PublisherNameSelected(Sender: TObject);
    procedure PublisherBooksTimer(Sender: TObject);
    procedure ClearPublisherFilter(Sender: TObject);
    procedure FillPublisherBooks;
    procedure InvalidatePublishers;
    procedure ReloadPublisherSeries;
    procedure PublisherSeriesChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
    procedure PublisherSeriesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure PublisherSearchChanged(Sender: TObject);
    procedure PublisherSearchTimer(Sender: TObject);
    procedure PublisherSearchClear(Sender: TObject);
    procedure IndexPublisherSeries(Sender: TObject);
    procedure RefreshBookMetadataViews(const CollectionID: Integer);
    procedure FillBookMetadataExecute(Sender: TObject);
    procedure FillBookMetadataUpdate(Sender: TObject);
    procedure PublisherSeriesLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
    procedure ActivateView(View: TView);

    procedure CloseCollection;
    procedure InitCollection;
    procedure SyncGenreLanguage;
    procedure SyncSystemGroupNames;

    procedure CreateCollectionMenu;
    procedure CreateScriptMenu;
    procedure CreateExternalToolsMenu;
    procedure ExternalToolClick(Sender: TObject);
    procedure UpdateConversionMenu(Sender: TObject);
    procedure SetColors;
    procedure EnsureBookHeadersFit;
    procedure ToggleApplicationTheme(Sender: TObject);

    procedure CreateLanguageMenu;
    procedure LanguageItemClick(Sender: TObject);

    procedure RefreshBookInfo(const Tree: TBookTree);
    procedure RefreshActiveBookInfo;
    procedure EnsureActiveBookViewLoaded(KeepSearchPreview: Boolean = False);
    procedure SetHideDeletedMode(Value: Boolean; RefreshCurrent: Boolean = True);
    procedure SearchDeletedClick(Sender: TObject);
    procedure ReloadAppliedSearch;
    function FrameControl(AControl: TWinControl): Boolean;
    procedure FrameTree(ATree: TVirtualStringTree); overload;
    procedure FrameTree(ATree: TBookTree); overload;
    procedure FrameTrees;

    procedure OnReadBookHandler(const BookRecord: TBookRecord);
    function BookLastOpened(Book: PBookRecord): TDateTime;
    function TryResolveCatalogueRecent(const Item: TReaderCatalogueRecent;
      out Book: TBookRecord; out CollectionName: string): Boolean;
    function CatalogueRecentBooks(const Current: TBookKey): TArray<TReaderCatalogueRecent>;
    procedure OpenCatalogueRecent(const Item: TReaderCatalogueRecent);
    procedure OpenCatalogueNextVolume(const Current: TBookRecord; const Volume: TReaderCatalogueVolume);
    procedure RememberBookOpened(const Book: TBookRecord);
    procedure ReadBuiltinExecute(Sender: TObject);
    procedure ReadExternalExecute(Sender: TObject);
    function SelectedBookForFileAction: PBookRecord;
    procedure OpenArchiveExecute(Sender: TObject);
    procedure OpenArchiveUpdate(Sender: TObject);
    procedure BookLocationUpdate(Sender: TObject);
    procedure EditBookMetadataUpdate(Sender: TObject);
    procedure BookLocationExecute(Sender: TObject);
    procedure ChooseReaderExecute(Sender: TObject);
    function CanRelinkMissingBook(const Book: TBookRecord; const Collection: IBookCollection): Boolean;
    function PickRelinkedBook(Owner: TWinControl; const Collection: IBookCollection; var Book: TBookRecord): Boolean;
    function ConfirmMissingBookRelink(const FileName: string): Boolean;
    procedure RefreshRelinkedBook(const Before, After: TBookRecord);
    procedure ReadPreparedBook(const BookRecord: TBookRecord; UseBuiltin: Boolean; ChooseReader: Boolean = False; ForceChoice: Boolean = False;
      const ReaderPathOverride: string = ''; KeepKindlePreparation: Boolean = False; FromNotes: Boolean = False;
      const InitialSearch: string = '');
    procedure OnSelectBookHandler(MoveForward: Boolean);
    procedure OnSelectMetadataBookHandler(MoveForward: Boolean);
    procedure SelectAdjacentBook(MoveForward, ForMetadataEdit: Boolean);
    procedure OnGetBookHandler(var BookRecord: TBookRecord);
    procedure OnUpdateBookHandler(const Original, Edited: TBookRecord;
      const Cycles: TBookSeries; CyclesChanged: Boolean);
    procedure OnUpdateBookFileHandler(const Original, Edited: TBookRecord;
      const Cycles: TBookSeries; CyclesChanged: Boolean);
    procedure OnChangeBook2ZipHandler(const BookRecord: TBookRecord);
    function OnHelpHandler(Command: Word; Data: NativeInt; var CallHelp: Boolean): Boolean;
    procedure OnImportUserDataHandler(const UserDataSource: TUserData);

  private type
    TNodeProcessProc = reference to procedure(Tree: TBookTree; Node: PVirtualNode);
    TNodeUpdateProc = reference to procedure(Data: PBookRecord);

  strict private
    procedure ProgramUpdateChecked(var Message: TMessage); message WM_PROGRAM_UPDATE_CHECKED;
    procedure UpdateDownloadToolbarSize;
    function IsLibRusecEdit(const BookKey: TBookKey): Boolean;

    // Note: После применения ноды автоматически не обновляются!!!
    procedure ProcessNodes(ProcessProc: TNodeProcessProc);

    // Обновления не должны менять положение ноды в дереве.
    function ReadSavedBookText(const Saved: TBookRecord; const BookCollection: IBookCollection;
      PersonalOnly: Boolean): TBookRecord;
    function StorePreviewReview(const Saved: TBookRecord; PersonalOnly: Boolean;
      const Namespace, URL, Previous, Review: string; out Failure: string): Boolean;
    procedure UpdateNodes(const BookKey: TBookKey; UpdateProc: TNodeUpdateProc);

    procedure SetBookLocalStatus(const BookKey: TBookKey; IsLocal: Boolean);

    procedure ChangeToolbarVisability(ToolBars: array of TWinControl; ToolBar: TWinControl; ShowToolbar: Boolean);

    function UpdateEditAction(Action: TAction): Boolean;

    function InternalUpdateGroupAction(Action: TAction): Boolean;

    function GetFilterButton(ToolBars: array of TWinControl; const Filter: string): TToolButton;

    function InternalSetAuthorFilter(Button: TToolButton): string;

    function InternalSetSeriesFilter(Button: TToolButton): string;

  protected
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; IsDpiChange: Boolean); override;
  public
    procedure ScaleForPPI(NewPPI: Integer); override;
    procedure UpdateWindowsThemeOffer(WindowsDark: Boolean);
    // Notify only after a durable catalog commit, including partial updates.
    procedure NotifyFavoriteCatalogChanged(const CollectionIDs: TArray<Integer>);
    function ImportSearchPresetsFromFile(const FileName: string): Integer;
    procedure ExportSearchPresetsToFile(const FileName: string; AllPresets: Boolean);
    procedure FillBooksTree(
      const Tree: TBookTree;
      const LangSelector: TComboBox;
      const BookIterator: IBookIterator;
      ShowAuth: Boolean;
      ShowSer: Boolean;
      SelectedID: PBookKey
    ); overload;
    procedure FillBooksTree(const Tree: TBookTree; const LangSelector: TComboBox;
      const Factory: TFunc<IBookIterator>; ShowAuth, ShowSer: Boolean;
      SelectedID: PBookKey); overload;
    property BookListCancelled: Boolean read FBookListCancelled;
    procedure OnSetControlsStateHandler(State: Boolean);
    procedure ShowBookColumnFilters(Sender: TObject);
    procedure ShowCatalogSources(Sender: TObject);
    procedure RestoreCollectionSnapshot(Sender: TObject);
    procedure PackCurrentCollection(Sender: TObject);
    procedure CreateCompressedCollectionCopy(Sender: TObject);
    procedure CompressNewBooks(Sender: TObject);
    procedure StartCollectionCompression(OnlyNew: Boolean; Resume: PBookCompressionContinuation = nil);
    procedure QueueCollectionCompressionOffer(CollectionID: Integer);
    procedure RefreshCollectionCompressionOffer;
    procedure LayoutCollectionCompressionOffer(Sender: TObject);
    procedure AcceptCollectionCompressionOffer(Sender: TObject);
    procedure DismissCollectionCompressionOffer(Sender: TObject);
    procedure CollectionCompressionOfferUpdate(Sender: TObject);
    procedure PackCollection(UpdateFromInpx: Boolean; Resume: PCollectionPackingRequest = nil);
    procedure CompressSelectedBooks(Sender: TObject);
    procedure StartSelectedCompression(Resume: PBookCompressionContinuation = nil);
    procedure CompressionActionUpdate(Sender: TObject);
    procedure StartBookCompression(Operation: TBookCompressionOperation);
    procedure BookCompressionTick(Sender: TObject);
    procedure StopBookCompression(Sender: TObject);
    procedure ReviewBookCompression(Decision: TCompressionReview; const BackupFolder: string);
    procedure CheckCompressionRecovery;
    function CompressionBlocksCatalogChange(IgnoreTransfer:Boolean=False): Boolean;
    procedure ShowCollectionTransfer(Sender:TObject);
    procedure LoadCollectionTransferState;
    procedure CollectionTransferNotice(Sender:TObject);
    procedure CollectionTransferCleanupTick(Sender:TObject);
    function TransferApplicationReady:Boolean;
    function CollectionTransferPending:Boolean;
    procedure ResumePacking(var Message: TMessage); message WM_RESUME_COLLECTION_PACKING;
    procedure ResumeLibraryUpdate(var Message:TMessage); message WM_RESUME_LIBRARY_UPDATE;
    procedure OpenLibraryUpdateSources(const Restart:ILibraryUpdateRestart);
    procedure ResumeBookCompression(var Message: TMessage); message WM_RESUME_BOOK_COMPRESSION;
    procedure ResumeSqlCatalogue(var Message: TMessage); message WM_RESUME_SQL_CATALOGUE;
    procedure ShowBookDuplicates(Sender: TObject);
    procedure OpenDuplicateBookCopy(const Book: TBookRecord);
    procedure CheckBookDuplicateApply(Sender: TObject);
    procedure BookDuplicateCopyDeleted(const State: TBookDeletionOperationStatus);
    procedure ApplyBookColumnFilters(Tree: TBookTree);
    procedure ResetColumnFiltersClick(Sender: TObject);
    procedure ClearBookSorting(Sender: TObject);
    procedure SortLoadedBooks(Tree: TBookTree);
    procedure SortVisibleTree(Tree: TBaseVirtualTree; Column: TColumnIndex;
      Direction: VirtualTrees.Types.TSortDirection);
    procedure SetBookListTotals(Tree: TBookTree; VisibleCount, TotalCount: Integer);

    function LocateBook(const Text: string; MoveForward: Boolean): Boolean;
    procedure LocateAuthorAndBook(const FullAuthorName: string; const BookKey: TBookKey; AuthorID: Integer = 0);

    procedure SetFormState;

  private
    FController: TTreeController;
    FOpenedBooks: TDictionary<string, string>;
    FCollection: IBookCollection;


    FAutoCheck: Boolean;
    FProgramUpdateThread: TProgramUpdateThread;
    FProgramUpdateForm: TfrmProgramUpdate;
    FBookActionTree: TBookTree;
    FBookActionVersion: UInt64;
    FBookActionCached, FBookActionAvailable: Boolean;
    FProgramUpdateTimer: TTimer;
    FNextCleanupCheck: UInt64;
    procedure EnsureProgramUpdateForm;
    procedure RequestOptionalComponent(const ID: string; const ReasonOverride: string = '');
    procedure InstallOPDSTls(Sender: TObject);
    procedure MCPSetupExecute(Sender: TObject);
    procedure ProgramUpdateSchedule(Sender: TObject);
    procedure RestartForProgramUpdate(Sender: TObject);
  private
    FLastNotifiedRelease: string;
    FFormBusy: Boolean;
    FTransferActive:Boolean;
    FTransferPending:TArray<Integer>;
    FTransferRegistryError:string;
    FTransferResumeID:Integer;
    FTransferCleanup:TTransferCleanupWorker;
    FTransferCleanupTimer:TTimer;
    FBookDeletionOperation: TBookDeletionOperation;
    FBookDeletionProgress: TBookDeletionProgress;
    FBookDeletionTimer: TTimer;
    FBookCompressionOperation: TBookCompressionOperation;
    FBookCompressionProgress: TfrmBookCompressionProgress;
    FBookCompressionTimer: TTimer;
    FBookCompressionAction: TAction;
    FCloseAfterCompression, FCompressionNeedsRecovery: Boolean;
    FCompressionRecoveryAttempted: TArray<string>;
    FCompressionOffers: TDictionary<Integer,string>;
    FCompressionOffer: TPanel;
    FCompressionOfferText: TLabel;
    FCompressionOfferApply, FCompressionOfferLater: TButton;
    FCompressionOfferAction: TAction;
    FCompressionOfferLayout: Boolean;
    FExplorerImportTimer: TTimer;
    FLiveFolderTimer: TTimer;
    FLiveFolders: TLiveFolderMonitor;
    FCloseAfterLiveFolders: Boolean;
    FLiveFolderRefreshID, FLiveFolderChangedFiles: Integer;
    FExplorerImportFiles: TArray<string>;
    FCloseAfterBookDeletion, FBookDeletionNeedsRecovery: Boolean;
    FBookDeleteCaption, FBookDeleteHint: string;
    FSelectorDeleteMenu, FSelectorDeleteSeparator: TMenuItem;
    FSelectorMergeMenu: TMenuItem;
    FGenreCodesMenu: TMenuItem;
    FGenreEditMenus: array[TCatalogGenreAction] of TMenuItem;

    FFileOpMode: (fmFb2Zip, fmFb2);

    FMainBars: array [0 .. 1] of TWinControl;
    FAuthorBars: array [0 .. 1] of TWinControl;
    FSerieBars: array [0 .. 1] of TWinControl;

    FLastLetterA: TToolButton;
    FLastLetterS: TToolButton;
    FCompactAuthors, FCompactSeries: TToolBar;
    FCompactAlphabetItem: TMenuItem;
    FAlphabetWorker: TAlphabetLoader;
    FAlphabetTimer: TTimer;
    FAlphabetPending, FAlphabetReady: Boolean;
    FAuthorLetters, FSeriesLetters: string;

    FColumnReset: array[0..PAGE_PUBLISHERS] of TButton;
    FSortSettings: array [0 .. PAGE_PUBLISHERS] of TSortSetting;
    FBookViewSessions: TBookViewSessions;
    FBookViewSessionCollection: Integer;
    FBookViewsRestoreAsked, FBookViewsRestoreAccepted: Boolean;
    FBookViewRestoreMode: Integer;

    FLastDeviceDir: string;

    // автор и серия, которым _реально_ принадлежат книги, показываемые сейчас в списке
    // т. к. обновление списка происходит с задержкой, значения могут не совпадать в ID выбранных элементов
    FLastAuthorID: Integer;
    FLastAuthorStr: String;
    FLastAuthorBookID: TBookKey;
    FLastSeriesID: Integer;
    FLastSeriesStr: string;
    FLastSeriesBookID: TBookKey;
    FLastGenreCode: string;
    FLastGenreIsContainer: Boolean;
    FLastGenreIsTopLevelContainer: Boolean;
    FRootGenreBooksRequested: Boolean;
    FLastGenreBookID: TBookKey;
    FGenreBookLinkActive: Boolean;
    FGenreBookLinkLanguage: string;
    FLastGroupID: Integer;
    FLastGroupBookID: TBookKey;

    FStatusProgressBar: TProgressBar;

    FDownloadsReady, FDownloadsLoadFailed: Boolean;
    FPresets: TSearchPresets;
    FSearchMode: TSearchQueryModeControl;
    FSearchGuide: TContextToolGuide;
    FSearchGuideActive: Boolean;
    FSearchFields: TBookSearchControls;
    FPresetTransferMenu: TPopupMenu;
    FPresetTransferButton: TButton;
    FPresetImportItem, FPresetExportItem, FPresetExportAllItem: TMenuItem;

    FSearchCriteria: TBookSearchCriteria;
    FHasAppliedSearch: Boolean;
    FSearchDeletionJustRefreshed: Boolean;
    FUpdatingDeletedControls: Boolean;
    FPublisherSearchEdit: TMHLButtonedEdit;
    FPublisherSearchExact: Boolean;
    FPublisherSearchLabel: TLabel;
    FTranslatorSearchEdit, FCitySearchEdit, FPubYearSearchEdit, FISBNSearchEdit: TMHLButtonedEdit;
    FUpdatingSearchLayout: Boolean;
    FSearchMoreButton: TButton;
    FSearchWheelRemainder: Integer;
    FSearchAdvancedControls: TArray<TControl>;
    FNotesOnlySearchCheck: TCheckBox;
    FReaderNotesAction: TAction;

    FSystemData: ISystemData;
    FInSetInfoPanelHeight: Boolean;
    FFavoriteStore: TAuthorFavorites;
    FFavoriteWorker: TAuthorFavoriteRefreshThread;
    FBackgroundMessageWindow: HWND;
    FFavoriteQueue: TQueue<TAuthorFavoriteCollection>;
    FExternalToolsMenu: TPopupMenu;
    FExternalToolsItem: TMenuItem;
    FExternalToolsButton: TToolButton;
    FUpdateLibraryButton: TToolButton;
    FUpdateLibraryAction: TAction;
    FUpdateLibraryMenu: TPopupMenu;
    FFavoriteDescriptor: TAuthorFavoriteCollection;
    FFavoriteGeneration: Cardinal;
    FFavoriteDirtyCollections: TDictionary<Integer, Cardinal>;
    FFavoriteSearchPending: Boolean;
    FFavoritePendingCID: Integer;
    FFavoritePendingCriteria: TBookSearchCriteria;
    FSearchFavoriteCheck, FFavoriteListCheck: TCheckBox;
    FFavoriteAuthorHeart, FFavoriteNewButton, FFavoriteMenuButton: TButton;
    FFavoriteMenu: TPopupMenu;
    FBookSearchURLs: TArray<string>;
    FAuthorSearchURLs: TArray<TArray<string>>;
    FFavoriteToggleMenu, FFavoriteNewMenu, FFavoriteViewedMenu, FFavoriteStopMenu, FFavoriteContextMenu: TMenuItem;
    FFavoriteBookMenu: TMenuItem;
    FFavoriteBookAuthors: TBookAuthors;
    FFavoriteOriginalGetText: TVSTGetTextEvent;
    FFavoriteOriginalBeforeCellPaint: TVTBeforeCellPaintEvent;
    FFavoriteOriginalAfterCellPaint: TVTAfterCellPaintEvent;
    FPersonalMenu, FPersonalMinimumMenu, FPersonalUnratedMenu, FPersonalShowHiddenMenu: TMenuItem;
    FPersonalRatingMenu, FPersonalHideMenu: TMenuItem;
    FPersonalMinimumRating: Integer;
    FPersonalIncludeUnrated, FPersonalShowHidden: Boolean;
    FOnlyNewFavoriteBooks: Boolean;

    procedure CreatePersonalAuthorControls;
    procedure PersonalAuthorClick(Sender: TObject);
    procedure PersonalFilterClick(Sender: TObject);
    procedure PublishPersonalAuthorPreferences(const BeforeCommit: TProc = nil; Cancellable: Boolean = False);
    function FavoriteProfileFile: string;
    function FavoriteStore: TAuthorFavorites;
    function FavoriteDescriptor(const Collection: IBookCollection): TAuthorFavoriteCollection;
    function FavoriteBindingsReady(const Descriptor: TAuthorFavoriteCollection): Boolean;
    procedure QueueFavoriteRefresh(const Descriptor: TAuthorFavoriteCollection; ForceRefresh: Boolean = False);
    procedure StartFavoriteRefresh;
    procedure EnsureBackgroundMessageWindow;
    procedure BackgroundMessageWindowProc(var Message: TMessage);
    procedure StopFavoriteRefresh(ClearQueue: Boolean);
    procedure CheckFavoriteCollection;
    function PrepareFavoriteSearch(var Criteria: TBookSearchCriteria): Boolean;
    procedure WMFavoriteReady(var Message: TMessage); message WM_AUTHOR_FAVORITES_READY;
    procedure WMFavoriteProgress(var Message: TMessage); message WM_AUTHOR_FAVORITES_PROGRESS;
    function SelectedFavoriteAuthor(out Author: TAuthorData; out Key: string): Boolean;
    procedure UpdateFavoriteControls;
    procedure FavoriteSelectedAuthorClick(Sender: TObject);
    procedure FavoriteBookAuthorClick(Sender: TObject);
    procedure BookMenuPopup(Sender: TObject);
    procedure ToggleFavoriteAuthor(const Author: TAuthorData);
    procedure FavoriteListClick(Sender: TObject);
    procedure FavoriteNewClick(Sender: TObject);
    procedure FavoriteViewedClick(Sender: TObject);
    procedure FavoriteStopClick(Sender: TObject);
    procedure FavoriteMenuClick(Sender: TObject);
    procedure FavoriteTransferClick(Sender: TObject);
    procedure FavoriteManageClick(Sender: TObject);
    procedure FavoriteMembershipChanged;
    procedure AuthorNameStyleClick(Sender: TObject);
    function AuthorSelectorIterator: IAuthorIterator;
    procedure FillCurrentAuthorBooks;
    procedure FavoriteAuthorGetText(Sender: TBaseVirtualTree; Node: PVirtualNode;
      Column: TColumnIndex; TextType: TVSTTextType; var CellText: string);
    function IsFavoriteAuthorNode(Sender: TBaseVirtualTree; Node: PVirtualNode): Boolean;
    procedure FavoriteAuthorBeforeCellPaint(Sender: TBaseVirtualTree; TargetCanvas: TCanvas;
      Node: PVirtualNode; Column: TColumnIndex; CellPaintMode: TVTCellPaintMode;
      CellRect: TRect; var ContentRect: TRect);
    procedure FavoriteAuthorAfterCellPaint(Sender: TBaseVirtualTree; TargetCanvas: TCanvas;
      Node: PVirtualNode; Column: TColumnIndex; CellRect: TRect);
    procedure SearchFavoriteClick(Sender: TObject);
    procedure UpdateBookFilterIndicators(Tree: TBookTree);
    procedure CreateFavoriteAuthorControls;
    procedure ApplySearchCriteria(const Criteria: TBookSearchCriteria; SelectedID: PBookKey = nil);
    procedure PublishFavoriteFilterKeys;
    function CatalogBookAvailable(const Book: TBookRecord; Notify: Boolean = True): Boolean;
    function CatalogBookMatchesSaved(const Book: TBookRecord; Notify: Boolean = True): Boolean;
    function SearchPresetIndex(const Name: string): Integer;
    procedure CreatePublisherSearchField;
    procedure CreateSearchPanelAdapter;
    procedure UpdateSearchGuide(Active: Boolean);
    procedure BrowseAllReaderNotes(Sender: TObject);
    procedure ShowCatalogueReaderNotes(const Notice: string);
    function TryOpenReaderNote(const Note: TReaderAnnotation): string;
    procedure OpenReaderNote(const Note: TReaderAnnotation);
    procedure RefreshNotesSearch;
    procedure UpdateSearchBookLayout;
    procedure ShowAdvancedSearchFields(Value: Boolean);
    procedure SearchMoreClick(Sender: TObject);
    procedure SearchFiltersMouseWheel(Sender: TObject; Shift: TShiftState;
      WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure SearchAdvancedChange(Sender: TObject);
    procedure SetPublisherSearchExact(Value: Boolean);
    procedure SearchBookExpanded(Sender: TObject);

    function AuthorBookFilter: TFilterValue;
    function SeriesBookFilter: TFilterValue;
    function IncludeNestedGenreBooks: Boolean;
    function SelectedGenreNode: PVirtualNode;
    procedure ToggleGenreCodes(Sender: TObject);
    procedure CreateGenreCommands;
    procedure EditCatalogGenresClick(Sender: TObject);
    procedure RefreshGenrePresentation;
    procedure ReloadGenreSelector;
    procedure CreateCompactAlphabets;
    procedure UpdateAlphabets;
    procedure ToggleCompactAlphabet(Sender: TObject);
    procedure QueueAlphabetRefresh;
    procedure StopAlphabetRefresh;
    procedure AlphabetTimer(Sender: TObject);
    procedure StartGenreCounts;
    procedure StopGenreCounts;
    procedure GenreCountsTimer(Sender: TObject);
    procedure FillCurrentGenreBooks;
    function ChooseGroupExportDestination(ForcePrompt: Boolean): Boolean;

    function GetBookNode(const Tree: TBookTree; const BookKey: TBookKey): PVirtualNode; overload;

    procedure FillBookIdList(const Tree: TBookTree; var BookIDList: TBookIdList; const Uncheck: Boolean = True);
    procedure ClearLabels(Tag: Integer; Full: Boolean);
    procedure FillAllBooksTree;
    function CheckLibUpdates(Auto: Boolean): Boolean;
    procedure SetInfoPanelHeight(Height: Integer);
    procedure InfoPanelContentChanged(Sender: TObject);
    procedure InfoPanelResizeFinished(Sender: TObject);
    procedure AutoFitInfoPanel(Sender: TObject);
    procedure BookViewResize(Sender: TObject);
    procedure BatchInfoPanels(Beginning: Boolean);
    procedure SetInfoPanelVisible(State: Boolean);
    procedure SetShowBookCover(State: Boolean);
    procedure SetShowBookAnnotation(State: Boolean);
    procedure SetColumns;
    procedure SaveColumns;
    procedure SaveBookViewSession;
    procedure RestoreBookViewSession;
    procedure SyncBookViewSort(Tree: TBookTree);
    procedure BookViewRestoreDialogShow(Sender: TObject);
    procedure ClearFilteredBookFocus(Tree: TBookTree);
    procedure SetHeaderPopUp;
    procedure DownloadBooks(CurrentBookOnly: boolean = False);
    function CheckActiveDownloads: Boolean;
    function DownloadManagerBusy: Boolean;
    procedure PurgeDownloadsForCollection(const DatabaseID: Integer);
    procedure UpdateDownloadCount;

    // IDownloadView - единственный путь, которым поток загрузки касается интерфейса.
    // Все методы выполняются в главном потоке (поток вызывает их через Synchronize).
    function SelectNextDownload(out Item: TDownloadItem): Boolean;
    procedure CompleteCurrentDownload(Success: Boolean);
    procedure CancelCurrentDownload;
    function IsMainFormVisible: Boolean;
    procedure ShowDownloadInfo(const Author, Title: string);
    procedure ShowDownloadState(const State: string);
    procedure ShowDownloadProgress(Position: Integer);
    procedure ResetDownloadState;
    procedure SetTrayHint(const Hint: string);
    procedure SetDownloadRunning(Running: Boolean);
    procedure SetQueueControlsEnabled(Enabled: Boolean);
    function AskIgnoreDownloadErrors: Integer;

    function GetActiveView: TView;
    procedure StartLibUpdate;
    procedure CreateGroupsMenu;
    procedure SaveMainFormSettings;

    procedure UpdatePositions;

    function ShowNCWizard(const PreparedIndex: string = ''): Boolean;
    function LoadLastCollection: boolean;
    procedure SetShowStatusProgress(const Value: Boolean);
    procedure CancelBookList(Sender: TObject);
    function PollBookListCancel: Boolean;
    procedure FillBooksTreeCore(const Tree: TBookTree; const LangSelector: TComboBox;
      const BookIterator: TBookListLoader; ShowAuth, ShowSer: Boolean; SelectedID: PBookKey);
    procedure SetStatusProgress(const Value: Integer);
    function GetShowStatusProgress: Boolean;
    function GetStatusProgress: Integer;
    function GetStatusMessage: string;
    procedure SetStatusMessage(const Value: string);
    procedure UpdateAllEditActions;
    procedure AddCurrentToList(const Tree: TBookTree; var BookIDList: TBookIdList);
    procedure SavePositions;
    procedure SetBookInfoPriority(State: Boolean);
    procedure ShowBookDelete(Sender: TObject);
    procedure LoadPresets;
    procedure CreatePresetTransferMenu;
    procedure PresetTransferMenuClick(Sender: TObject);
    procedure PresetTransferMenuPopup(Sender: TObject);
    procedure ImportSearchPresetsClick(Sender: TObject);
    procedure ExportSearchPresetsClick(Sender: TObject);
    function CreatePresetExportSnapshot(AllPresets: Boolean): TSearchPresets;
    procedure SavePresetExportSnapshot(const FileName: string; Snapshot: TSearchPresets);
    procedure ConnectTreeControllers;
    procedure InitFormFileds;
    procedure UpdateSplashScreen(const AStatus: string);
    procedure LoadDownloadsList;
    procedure SaveDownloadsList;
    procedure ClearDataFolder;
    property ActiveView: TView read GetActiveView;

    // The executable defers catalogue work; embedded callers may initialize synchronously.
  public
    class var DeferInitialCollection: Boolean;
    {$IFDEF MHL_SQL_PROFILE}class var UseLegacyStartupForProfile: Boolean;{$ENDIF}
    {$IFDEF MHL_SQL_PROFILE}
    // Same-binary reference path for the owned-catalogue diagnostic only.
    class var CopyBookRecordsForProfile: Boolean;
    {$ENDIF}
    procedure StartInitialCollectionLoad;
    function QueueExplorerImport(const FileNames: TArray<string>): Boolean;
    function ReceiveExplorerImport(var Message: TMessage): Boolean;
    property StartupLoading: Boolean read FStartupLoading;
    property ShowStatusProgress: Boolean read GetShowStatusProgress write SetShowStatusProgress;
    property StatusMessage: string read GetStatusMessage write SetStatusMessage;
    property StatusProgress: Integer read GetStatusProgress write SetStatusProgress;
  end;

var
  frmMain: TfrmMain;

const
  CHECK_FILE = 'TheFirstRun.check';

implementation

uses
  SQLiteWrap, SQLiteProfile, unit_BookCompressionPlan, unit_BookCompressionRuntime, unit_BookCompressionReceipt,
  unit_BookCompressionJob,
  StrUtils,
  DateUtils,
  IOUtils,
  System.Generics.Defaults,
  System.Hash,
  unit_AtomicIniFile, unit_FileMutex, System.IniFiles,
  Character,
  unit_HelpTopics,
  unit_MHLHttpClient,
  Math,
  fictionbook_21,
  unit_FB2Utils,
  unit_BookMetadataFile,
  unit_Columns,
  frm_statistic,
  frm_splash,
  frm_settings,
  frm_genre_tree,
  frm_edit_book_info,
  frm_edit_author,
  frm_book_info,
  frm_bases,
  frm_add_nonfb2,
  frm_BookImport,
  frm_about,
  unit_MHLHelpers,
  unit_MHLGenerics,
  unit_TreeUtils,
  unit_MHL_strings,
  unit_Settings,
  unit_BookDeletionBinding, unit_Readers, unit_ReaderCache, unit_ReaderSessionRunner, unit_ProgramUpdatePaths, unit_ReaderFormats, unit_ReaderOffice, unit_ReaderLaunch, unit_BookMetadataCache,
  unit_ReaderDocument, unit_ReaderNoteBooks, unit_BookConversion, unit_ReaderLookup, unit_WebSearchSites,
  frm_BuiltinReader, frm_StoryReader, frm_AuthorFavorites,
  dm_user,
  unit_Import,
  unit_ExplorerImport,
  unit_IndexPublisherSeriesThread, frm_BookMetadataFill,
  frm_ImportProgressFormEx,
  unit_Export,
  unit_ExportMetabibThread,
  unit_Utils,
  ShlObj,
  unit_ExportToDevice,
  unit_BookExportResults, unit_BookExportSelection, unit_BookExportPlan, unit_BookSendOptions, unit_BookOutput, unit_BookSavePolicy,
  unit_Helpers,
  unit_Errors,
  unit_Logger,
  frm_NewCollectionWizard,
  frm_editor,
  unit_SearchUtils,
  frm_LegacyUserDataPreview,
  unit_WriteFb2Info,
  frm_ConverToFBD, frm_BookFbdCopies,
  unit_Lib_Updates,
  frm_EditGroup,
  unit_SystemDatabase_Abstract,
  unit_MHLArchiveHelpers, unit_MHLExternalTools, unit_FormatComponents,
  unit_BookCache, unit_MHLOperationStatus, frm_DeleteCollection, unit_ImportOldUserData, unit_BookColumnFilters, frm_CatalogSources, frm_CatalogNameMerge, unit_SeriesAliases, frm_CollectionTransfer, unit_CollectionTransferRegistry, frm_ReaderHost, frm_CollectionBackup, frm_BookDuplicates, unit_ComponentUpdates, unit_ProgramUpdateInstaller, unit_Diagnostics, unit_ComponentUsage, unit_ComponentRemoval, frm_ComponentMaintenance,
  frm_CollectionPackingProgress, frm_LibraryUpdateSources, unit_LibraryUpdateJournal;

type
  TBookTreeAccess = class(TBookTree);
  TFavoriteAuthorCheckBox = class(TCheckBox)
  private
    FIconOnly: Boolean;
    procedure PaintHeart(Canvas: TCanvas);
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

resourcestring
rstrFileNotFoundMsg = 'Файл %s не найден!' + CRLF + 'Проверьте настройки коллекции!';
   rstrCreatingFilter = 'Подготовка фильтра...';
   rstrApplyingFilter = 'Применяем фильтр...';
   rstrNoUpdatesAvailable = 'Нет обновлений';
   rstrUpdateConnectionError = 'Невозможно подключиться к серверу обновлений:' + CRLF + '%s';
   rstrVersionInfo = '%s' + CRLF + 'Сервер: %d, локальный: %d';
   rstrNotFromDownloadsError = 'Операция недоступна из списка загрузок.';
   rstrAutoFBDConfirmation = 'Создать FBD для всех книг в списке?' + CRLF +
                             'Книги, файлы которых заняты, будут пропущены.';
   rstrDownloadDone = 'Готово';
   rstrIgnoreDownloadErrors = 'Игнорировать ошибки загрузки?';
   rstrNotForExtension = 'Операция недоступна для файлов с расширением %s';
   rstrUnableDeleteBuiltinGroupError = 'Нельзя удалить встроенную группу!';
   rstrCheckingUpdates = 'Проверка обновлений...';
   rstrProgramLatestVersion = 'У вас установлена актуальная версия HomeLibre.';
   rstrProgramUpdateCheckFailed = 'Не удалось проверить наличие обновлений. Попробуйте позже.';
   rstrProgramReleaseAvailable = 'Доступна новая версия HomeLibre: %s.' + CRLF + CRLF +
     'Открыть страницу релиза, чтобы скачать обновление?';
   rstrGroupAlreadyExists = 'Группа с таким именем уже существует!';
   rstrAdding2GroupMessage = 'Добавляем книги в группу...';
   rstrRemovingFromGroupMessage = 'Удаляем книги из группы...';
   rstrBuildingListMessage = 'Построение списка...';

   rstrHintTable = 'Переключиться в режим "Таблица"';
   rstrHintTree = 'Переключиться в режим "Дерево"';
   rstrShuttingDown = 'отключаемся';
   rstrNeedDBUpgrade = 'Вы успешно обновили приложение. Для нормальной работы необходимо обновить структуру таблиц БД. Сделать это прямо сейчас?';
   rstrFirstRun = 'HomeLibre - первый запуск';
// rstrToConvertChangeTab = 'Для конвертации книги перейдите на другую страницу.';
   rstrCollectionFileNotFound = 'Файл коллекции не найден.' + CRLF + 'Невозможно запустить программу.';
   // rstrStartCollectionUpdate = 'Доступно обновление коллекций.' + CRLF + 'Начать обновление?';
   rstrStarting = 'Старт...';
   rstrUnfinishedDownloads = 'В списке есть незавершённые загрузки!' + CRLF + 'Вы всё ещё хотите выйти из приложения?';
   rstrSingleSeries = 'Серия:';
   rstrDownloadStateWaiting = 'Ожидание';
   rstrDownloadStateDownloading = 'Загрузка';
   rstrDownloadStateDone = 'Готово';
   rstrDownloadStateError = 'Ошибка';
   rstrNoBookSelected = 'Ни одна книга не выбрана!';
   rstrProvideThePath = 'Укажите путь';
   rstrCheckUsage = 'Проверить использование, возможна ошибка';
   rstrBuildingTheList = 'Построение списка...';
   rstrChangeCollectionToRemoveABook = 'Для удаления книги перейдите в соответствующую коллекцию';
   rstrRemoveSelectedBooks = 'Удалить выбранные книги из базы?';
   rstrRemoveSelectedBooksFiles = 'Удалить выбранные книги из базы вместе с файлами?';
   rstrRemoveSelectedBooksOnLine = 'Удалить загруженные файлы?';
   rstrRemoveCollection = 'Удалить коллекцию';
   rstrGoToLibrarySite = 'Изменение информации о книгах в онлайн-коллекциях возможно только на сайте.' + CRLF + 'Перейти на сайт электронной библиотеки "%s"?';
   rstrUnableToEditBooksFromFavourites = 'Редактировать книги из избранного невозможно.';
   rstrCreateMoveSeries = 'Создание серии / Перенос в серию';
   rstrTitle = 'Название:';
   rstrEditSeries = 'Редактирование серии';
   rstrAddingBookToGroup = 'Добавляем книги в группу...';
   rstrRemovingBookFromGroup = 'Удаляем книги из группы...';
   rstrBookNotFoundInArchive = 'В архиве %s не найдено описания книги!';
   rstrCollectionNotRegistered = 'Коллекция не зарегистрирована!';
   rstrRemoveFromGroup = 'Удалить из группы';
   rstrRemoveFromDownloadList = 'Удалить из списка загрузок';
   rstrAddToFavorites = 'Добавить в избранное. Стрелка открывает список групп.';
   rstrAddToDownloads = 'Добавить в список загрузок';
   rstrCollectionUpdateAvailable = 'Доступно обновление для коллекций.' + CRLF + 'Начать обновление?';
   rsrtNewCollectin = 'Новая коллекция...';
   rstrSelectFolder = 'Выбор папки...';
   rstrSpecifyPath = 'Укажите путь';
   // Deliberately NOT 'Язык': that is already a catalog source whose English
   // target was shortened to "Lang" so it would fit the search panel, and the
   // runtime looks translations up by source text. Reusing it would put
   // "Lang" in the menu bar.
   rstrInterfaceLanguage = 'Язык интерфейса';
   rstrLanguageChangeOnRestart = 'Язык изменится при следующем запуске программы.';
{$R *.dfm}


var
  IsPrivate: Boolean;
  IsOnline: Boolean;
  IsLocal: Boolean;
  IsFB2: Boolean;
  IsNonFB2: Boolean;

const
  TreeIcons: array [0 .. 1] of Integer = (10, 11);
  TreeHints: array [0 .. 1] of string = (rstrHintTable, rstrHintTree);

function TfrmMain.CheckActiveDownloads: Boolean;
var
  Data: PDownloadData;
  Node: PVirtualNode;
begin
  Result := False;
  Node := tvDownloadList.GetFirst;
  while Assigned(Node) do
  begin
    Data := tvDownloadList.GetNodeData(Node);
    if Data.State = dsRun then
    begin
      Result := True;
      Break;
    end;
    Node := tvDownloadList.GetNext(Node);
  end;
end;

procedure TFavoriteAuthorCheckBox.PaintHeart(Canvas: TCanvas);
var
  Bounds, IconRect: TRect;
  Glyph: string;
begin
  Bounds := ClientRect;
  Canvas.Brush.Color := MHLThemeBackground;
  Canvas.FillRect(Bounds);
  Canvas.Brush.Style := bsClear;

  IconRect := Bounds;
  if not FIconOnly then IconRect.Right := Min(Bounds.Right, MulDiv(22, CurrentPPI, 96));
  Canvas.Font.Name := 'Segoe UI Symbol';
  Canvas.Font.Height := -MulDiv(16, CurrentPPI, 96);
  Canvas.Font.Quality := fqAntialiased;
  Canvas.Font.Color := MHLThemeText;
  Glyph := '♡';
  if Checked then
  begin
    Glyph := '♥';
    if MHLThemeDark then Canvas.Font.Color := RGB(255, 109, 123)
    else Canvas.Font.Color := RGB(185, 28, 52);
  end;
  if not Enabled then Canvas.Font.Color := clGrayText;
  DrawText(Canvas.Handle, PChar(Glyph), Length(Glyph), IconRect,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE);

  if not FIconOnly then
  begin
    Bounds.Left := IconRect.Right + MulDiv(3, CurrentPPI, 96);
    Canvas.Font.Assign(Font);
    Canvas.Font.Color := MHLThemeText;
    if not Enabled then Canvas.Font.Color := clGrayText;
    DrawText(Canvas.Handle, PChar(Caption), Length(Caption), Bounds,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS);
    Bounds.Right := Min(Bounds.Right, Bounds.Left + Canvas.TextWidth(Caption) + 2);
    Bounds.Left := 0;
  end;
  if Focused and (Perform(WM_QUERYUISTATE, 0, 0) and UISF_HIDEFOCUS = 0) then
  begin
    InflateRect(Bounds, -1, -1);
    Canvas.DrawFocusRect(Bounds);
  end;
end;

procedure TFavoriteAuthorCheckBox.WndProc(var Message: TMessage);
var
  Canvas: TCanvas;
  DC: HDC;
  Paint: TPaintStruct;
  OwnDC: Boolean;
begin
  if Message.Msg = WM_ERASEBKGND then
  begin
    Message.Result := 1;
    Exit;
  end;
  if (Message.Msg <> WM_PAINT) and (Message.Msg <> WM_PRINTCLIENT) then
  begin
    inherited;
    case Message.Msg of
      BM_SETCHECK, WM_SETFOCUS, WM_KILLFOCUS, WM_UPDATEUISTATE, WM_ENABLE:
        Invalidate;
    end;
    Exit;
  end;
  // Share the same drawing in the Windows and custom VCL styles.
  // The native checkbox still handles the state, mouse and keyboard.
  DC := HDC(Message.WParam);
  OwnDC := (Message.Msg = WM_PAINT) and (DC = 0);
  if OwnDC then DC := BeginPaint(Handle, Paint);
  if DC = 0 then Exit;
  Canvas := TCanvas.Create;
  try
    Canvas.Handle := DC;
    PaintHeart(Canvas);
    Message.Result := 0;
  finally
    Canvas.Handle := 0;
    Canvas.Free;
    if OwnDC then EndPaint(Handle, Paint);
  end;
end;

procedure TfrmMain.PurgeDownloadsForCollection(const DatabaseID: Integer);
var
  Node, Next: PVirtualNode;
  Data: PDownloadData;
  HasActive: Boolean;
begin
  HasActive := False;
  Node := tvDownloadList.GetFirst;
  while Assigned(Node) do
  begin
    Data := tvDownloadList.GetNodeData(Node);
    if Assigned(Data) and (Data^.BookKey.DatabaseID = DatabaseID) and (Data^.State = dsRun) then
    begin
      HasActive := True;
      Break;
    end;
    Node := tvDownloadList.GetNext(Node);
  end;

  if HasActive then
    btnPauseDownloadClick(Self);

  Node := tvDownloadList.GetFirst;
  while Assigned(Node) do
  begin
    Next := tvDownloadList.GetNext(Node);
    Data := tvDownloadList.GetNodeData(Node);
    if Assigned(Data) and (Data^.BookKey.DatabaseID = DatabaseID) then
    begin
      if Node = FDownloadNode then
        FDownloadNode := nil;
      tvDownloadList.DeleteNode(Node);
    end;
    Node := Next;
  end;

  UpdateDownloadCount;
end;

procedure TfrmMain.DoCreate;
{$IFDEF MHL_SQL_PROFILE}var PhaseStarted: Int64;{$ENDIF}
begin
  inherited;
  {$IFDEF MHL_SQL_PROFILE}PhaseStarted := SQLiteProfileClock;{$ENDIF}
  Localize(Self);
  {$IFDEF MHL_SQL_PROFILE}
  RecordSQLiteProfile('startup-main','phase','localization after FormCreate',PhaseStarted);
  PhaseStarted := SQLiteProfileClock;
  {$ENDIF}
  // After Localize: the container's caption comes from a resourcestring, which
  // the LoadResStringFunc hook translates when it is read, so the menu needs
  // no second pass and Localize has nothing to do to it.
  CreateLanguageMenu;
  pgControl.TabHeight := MulDiv(28, Screen.PixelsPerInch, 96);
  {$IFDEF MHL_SQL_PROFILE}RecordSQLiteProfile('startup-main','phase','language menu + navigation tabs',PhaseStarted);{$ENDIF}
end;

procedure TfrmMain.DrawNavigationTab(Control: TCustomTabControl; TabIndex: Integer;
  const Rect: TRect; Active: Boolean);
var Area: TRect; Canvas: TCanvas; Text: string;
begin
  Canvas := Control.Canvas; Canvas.Font.Assign(pgControl.Font);
  Canvas.Font.Color := MHLThemeText; Canvas.Brush.Color := MHLThemeBackground;
  if Active then
  begin
    if MHLThemeDark then Canvas.Brush.Color:=RGB(49,51,55) else Canvas.Brush.Color:=clWindow;
    Canvas.Font.Style := Canvas.Font.Style + [fsBold];
  end;
  Canvas.FillRect(Rect); Area := Rect;
  if Active then
  begin
    if MHLThemeDark then Canvas.Brush.Color:=MHLThemeLink else Canvas.Brush.Color:=clHighlight;
    Area.Top := Area.Bottom - MulDiv(3, Screen.PixelsPerInch, 96); Canvas.FillRect(Area);
    Canvas.Brush.Style:=bsClear;
  end;
  Area := Rect; InflateRect(Area, -3, -3);
  Text := pgControl.Pages[TabIndex].Caption;
  DrawText(Canvas.Handle, PChar(Text), Length(Text), Area,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
  Canvas.Brush.Style:=bsSolid;
end;

procedure TfrmMain.WMGetSysCommand(var Message: TMessage);
begin
  if Message.Msg = WM_Destroy then
  begin
    ShowMessage(rstrShuttingDown);
    inherited;
  end;

  if (Message.wParam = SC_MINIMIZE) and Settings.MinimizeToTray then
  begin
    TrayIcon.Visible := True;
    Hide;
  end
  else
    inherited;
end;

procedure TfrmMain.SetColumns;
var
  Columns: TColumns;
  Tree: TBookTree;
begin
  Columns := TColumns.Create(Settings.SystemFileName[sfColumnsStore], CurrentPPI);
  try

    if Settings.TreeModes[PAGE_AUTHORS] = tmTree then
      Columns.Load(SECTION_A_TREE, tmTree)
    else
      Columns.Load(SECTION_A_FLAT, tmFlat);
    Columns.SetColumns(tvBooksA.Header.Columns);

    if Settings.TreeModes[PAGE_SERIES] = tmTree then
      Columns.Load(SECTION_S_TREE, tmTree)
    else
      Columns.Load(SECTION_S_FLAT, tmFlat);
    Columns.SetColumns(tvBooksS.Header.Columns);
    Columns.Load(SECTION_PUBLISHER_S_FLAT, tmFlat);
    Columns.SetColumns(FPublisher.Books.Header.Columns);
    FPublisher.Books.Header.MainColumn := 1;
    Columns.Load(SECTION_PUBLISHERS_FLAT, tmFlat);
    Columns.SetColumns(FPublishers.Books.Header.Columns);
    FPublishers.Books.Header.MainColumn := 1;

    if Settings.TreeModes[PAGE_GENRES] = tmTree then
      Columns.Load(SECTION_G_TREE, tmTree)
    else
      Columns.Load(SECTION_G_FLAT, tmFlat);
    Columns.SetColumns(tvBooksG.Header.Columns);

    if Settings.TreeModes[PAGE_FAVORITES] = tmTree then
      Columns.Load(SECTION_F_TREE, tmTree)
    else
      Columns.Load(SECTION_F_FLAT, tmFlat);
    Columns.SetColumns(tvBooksF.Header.Columns);

    if Settings.TreeModes[PAGE_SEARCH] = tmTree then
      Columns.Load(SECTION_SR_TREE, tmTree)
    else
      Columns.Load(SECTION_SR_FLAT, tmFlat);
    Columns.SetColumns(tvBooksSR.Header.Columns);
    for Tree in TArray<TBookTree>.Create(tvBooksA, tvBooksS, tvBooksG, tvBooksF, tvBooksSR, FPublisher.Books, FPublishers.Books) do
    begin
      Tree.HeaderFilterTags := TArray<Integer>.Create(COL_AUTHOR, COL_TITLE, COL_SERIES, COL_PUBLISHER_SERIES, COL_PUBLISHER,
        COL_TRANSLATORS, COL_CITY, COL_PUBYEAR, COL_ISBN,
        COL_NO, COL_GENRE, COL_SIZE, COL_RATE, COL_DATE, COL_TYPE, COL_COLLECTION, COL_LANG,
        COL_LIBRATE, COL_LIBID);
      Tree.Header.Height := Max(Tree.Header.Height, MulDiv(24, Tree.CurrentPPI, 96));
      SyncBookViewSort(Tree);
    end;


    tvBooksA.Header.MainColumn := 1;
    tvBooksS.Header.MainColumn := 1;
    tvBooksG.Header.MainColumn := 1;
    tvBooksF.Header.MainColumn := 1;
    tvBooksSR.Header.MainColumn := 1;

  finally
    Columns.Free;
  end;
end;

procedure TfrmMain.SaveColumns;
var
  Columns: TColumns;
begin
  Columns := TColumns.Create(Settings.SystemFileName[sfColumnsStore]);
  try
    Columns.GetColumns(tvBooksA.Header.Columns);
    if Settings.TreeModes[PAGE_AUTHORS] = tmTree then
      Columns.Save(SECTION_A_TREE)
    else
      Columns.Save(SECTION_A_FLAT);

    Columns.GetColumns(tvBooksS.Header.Columns);
    if Settings.TreeModes[PAGE_SERIES] = tmTree then
      Columns.Save(SECTION_S_TREE)
    else
      Columns.Save(SECTION_S_FLAT);

    Columns.GetColumns(FPublisher.Books.Header.Columns);
    Columns.Save(SECTION_PUBLISHER_S_FLAT);
    Columns.GetColumns(FPublishers.Books.Header.Columns);
    Columns.Save(SECTION_PUBLISHERS_FLAT);
    Columns.GetColumns(tvBooksG.Header.Columns);
    if Settings.TreeModes[PAGE_GENRES] = tmTree then
      Columns.Save(SECTION_G_TREE)
    else
      Columns.Save(SECTION_G_FLAT);

    Columns.GetColumns(tvBooksF.Header.Columns);
    if Settings.TreeModes[PAGE_FAVORITES] = tmTree then
      Columns.Save(SECTION_F_TREE)
    else
      Columns.Save(SECTION_F_FLAT);


    Columns.GetColumns(tvBooksSR.Header.Columns);
    if Settings.TreeModes[PAGE_SEARCH] = tmTree then
      Columns.Save(SECTION_SR_TREE)
    else
      Columns.Save(SECTION_SR_FLAT);
  finally
    Columns.Free;
  end;
end;

// The trees only know how to draw a square border, so the border is turned off
// and the hosting panel paints a rounded frame in the gap left by the tree's
// margins. Nothing is reparented: the control tree in frm_main.dfm, splitters
// included, stays exactly as designed.
function TfrmMain.FrameControl(AControl: TWinControl): Boolean;
begin
  Result := AControl.Parent is TMHLSimplePanel;
  if Result then
    TMHLSimplePanel(AControl.Parent).FramedControl := AControl;
end;

procedure TfrmMain.FrameTree(ATree: TVirtualStringTree);
begin
  if FrameControl(ATree) then
    ATree.BorderStyle := bsNone;
end;

procedure TfrmMain.FrameTree(ATree: TBookTree);
begin
  if FrameControl(ATree) then
    ATree.BorderStyle := bsNone;
end;

procedure TfrmMain.FrameTrees;
begin
  FrameTree(tvAuthors);
  FrameTree(tvSeries);
  FrameTree(FPublisher.SeriesTree);
  FrameTree(FPublisher.Books);
  FrameTree(FPublishers.Books);
  FrameTree(FPublishers.PublisherList.List);
  FrameTree(tvGenres);
  FrameTree(tvGroups);

  FrameTree(tvBooksA);
  FrameTree(tvBooksS);
  FrameTree(tvBooksG);
  FrameTree(tvBooksSR);
  FrameTree(tvBooksF);
  FrameTree(tvDownloadList);
end;

procedure TfrmMain.EnsureBookHeadersFit;
var Measure: TBitmap;
  procedure Fit(Tree: TBookTree);
  var Required: Integer;
  begin
    if not Assigned(Tree) then Exit;
    Measure.Canvas.Font.Assign(Tree.Header.Font);
    Required := Measure.Canvas.TextHeight('Щ') + MulDiv(4,CurrentPPI,96);
    if Tree.Header.Height < Required then Tree.Header.Height := Required;
  end;
begin
  // A style/font change can shrink the native header while moving between
  // monitors. Keep enough room for its actual font without opening hidden tabs.
  Measure := TBitmap.Create;
  try
    for var Tree in TArray<TBookTree>.Create(tvBooksA,tvBooksS,tvBooksG,
      tvBooksSR,tvBooksF,tvDownloadList) do Fit(Tree);
    if Assigned(FPublisher) then Fit(FPublisher.Books);
    if Assigned(FPublishers) then Fit(FPublishers.Books);
  finally Measure.Free; end;
end;

procedure TfrmMain.SetColors;
var
  BGColor: TColor;
  TreeFontSize: Integer;
  FontColor: TColor;
  ShortFontSize : Integer;
  FontMeasure: TBitmap;

  function TreeTextHeight(Font: TFont): Cardinal;
  begin
    // A control canvas would create the tree and its parent windows even
    // on hidden tabs. The assigned pixel font has the same GDI metrics here.
    FontMeasure.Canvas.Font.Assign(Font);
    Result := FontMeasure.Canvas.TextHeight('Щ');
  end;

  procedure SetTreeViewColor(AControl: TBookTree);
  var
    Height, NodeHeight: Cardinal;
    MetricsChanged: Boolean;
  begin
    MetricsChanged := not SameText(AControl.Font.Name, 'Segoe UI') or
      (AControl.Font.Size <> TreeFontSize) or (AControl.Font.Quality <> fqClearTypeNatural);
    AControl.Color := BGColor;
    AControl.Font.Name := 'Segoe UI';
    AControl.Font.Quality := fqClearTypeNatural;
    AControl.Header.Font.Name := 'Segoe UI';
    AControl.Header.Font.Quality := fqClearTypeNatural;
    AControl.Header.Font.Size := TreeFontSize;
    AControl.Font.Size := TreeFontSize;
    if MetricsChanged then
    begin
      // Drawing callbacks can leave a different font in the cached canvas.
      // Measure the actual chosen font only when its metrics have changed.
      {$IFDEF MHL_SQL_PROFILE}
      if UseLegacyStartupForProfile then
      begin
        AControl.Canvas.Font.Assign(AControl.Font);
        Height := AControl.Canvas.TextHeight('Щ');
      end
      else
      {$ENDIF}
      Height := TreeTextHeight(AControl.Font);
      NodeHeight := Round(Height + Height div 4);
      AControl.DefaultNodeHeight := NodeHeight;
      AControl.Header.Height := Round(Height * 1.5);
    end;
    SetMHLControlFontColor(AControl, FontColor);
    // Color-only changes neither resize nor reinitialize the loaded rows.
    if MetricsChanged then AControl.ReinitNode(AControl.GetFirst, True);
  end;

  procedure SetTreeViewColor2(AControl: TVirtualStringTree);
  var
    Height, NodeHeight: Cardinal;
    MetricsChanged: Boolean;
  begin
    MetricsChanged := not SameText(AControl.Font.Name, 'Segoe UI') or
      (AControl.Font.Size <> TreeFontSize) or (AControl.Font.Quality <> fqClearTypeNatural);
    AControl.Color := BGColor;
    AControl.Font.Name := 'Segoe UI';
    AControl.Font.Quality := fqClearTypeNatural;
    AControl.Font.Size := TreeFontSize;
    if MetricsChanged then
    begin
      {$IFDEF MHL_SQL_PROFILE}
      if UseLegacyStartupForProfile then
      begin
        AControl.Canvas.Font.Assign(AControl.Font);
        Height := AControl.Canvas.TextHeight('Щ');
      end
      else
      {$ENDIF}
      Height := TreeTextHeight(AControl.Font);
      NodeHeight := Round(Height + Height div 4);
      AControl.DefaultNodeHeight := NodeHeight;
    end;
    SetMHLControlFontColor(AControl, FontColor);
    if MetricsChanged then AControl.ReinitNode(AControl.GetFirst, True);
  end;

  procedure SetPnlColor(AControl: TInfoPanel);
  begin
    AControl.Color := BGColor;
    AControl.Font.Name := 'Segoe UI';
    AControl.Font.Quality := fqClearTypeNatural;
    AControl.Font.Size := ShortFontSize;
    AControl.Font.Color := FontColor;
  end;

begin
  FontMeasure := TBitmap.Create;
  try
  BGColor := Settings.BGColor;
  TreeFontSize := Settings.TreeFontSize;
  FontColor := Settings.FontColor;
  ShortFontSize := Settings.ShortFontSize;

  SetTreeViewColor2(tvAuthors);
  SetTreeViewColor(tvBooksA);
  SetTreeViewColor2(tvSeries);
  SetTreeViewColor(tvBooksS);
  SetTreeViewColor2(FPublisher.SeriesTree);
  SetTreeViewColor(FPublisher.Books);
  SetPnlColor(FPublisher.Info);
  FPublisher.Search.Color := BGColor;
  FPublisher.Tab.Color := clMenuBar;
  SetTreeViewColor(FPublishers.Books);
  SetPnlColor(FPublishers.Info);
  FPublishers.Search.Color := BGColor;
  FPublishers.Tab.Color := clMenuBar;
  SetTreeViewColor2(FPublishers.PublisherList.List);
  SetTreeViewColor2(tvGenres);
  SetTreeViewColor(tvBooksG);
  SetTreeViewColor(tvBooksSR);
  SetTreeViewColor2(tvGroups);
  SetTreeViewColor(tvBooksF);
  SetTreeViewColor(tvDownloadList);

  edFFullName.Color := BGColor;
  edFTitle.Color := BGColor;
  edFSeries.Color := BGColor;
  edFGenre.Color := BGColor;
  edFFile.Color := BGColor;
  edFFolder.Color := BGColor;
  edFExt.Color := BGColor;
  edFKeyWords.Color := BGColor;
  edFAnnotation.Color := BGColor;
  if Assigned(FPublisherSearchEdit) then FPublisherSearchEdit.Color := BGColor;
  if Assigned(FTranslatorSearchEdit) then FTranslatorSearchEdit.Color := BGColor;
  if Assigned(FCitySearchEdit) then FCitySearchEdit.Color := BGColor;
  if Assigned(FPubYearSearchEdit) then FPubYearSearchEdit.Color := BGColor;
  if Assigned(FISBNSearchEdit) then FISBNSearchEdit.Color := BGColor;

  cbDate.Color := BGColor;
  cbLang.Color := BGColor;
  cbLibrate.Color := BGColor;

  tsByAuthor.Color := clMenuBar;
  tsBySerie.Color := clMenuBar;
  tsByGenre.Color := clMenuBar;
  tsByGroup.Color := clMenuBar;
  tsSearch.Color := clMenuBar;
  tsDownload.Color := clMenuBar;

  edLocateAuthor.Color := BGColor;
  edLocateSeries.Color := BGColor;
  cbPresetName.Color := BGColor;

  SetPnlColor(ipnlAuthors);
  SetPnlColor(ipnlSeries);
  SetPnlColor(ipnlGenres);
  SetPnlColor(ipnlFavorites);
  SetPnlColor(ipnlSearch);
  if MHLThemeDark or MHLThemeCustomized then ApplyMHLControlTheme(Self);
  finally
    FontMeasure.Free;
  end;
end;

procedure TfrmMain.ReadINIData;
begin
  tlbrMain.Visible := Settings.ShowToolbar;
  UpdateThemeToolbar;
  tlbrEdit.Visible := Settings.EditToolBarVisible;
  UpdateAlphabets;
  StatusBar.Visible := Settings.ShowStatusBar;
  if Settings.ManualInfoPanelHeight > 0 then
    SetInfoPanelHeight(MulDiv(Settings.ManualInfoPanelHeight, ipnlAuthors.Font.PixelsPerInch, 96))
  else SetInfoPanelHeight(Settings.InfoPanelHeight);
  SetInfoPanelVisible(Settings.ShowInfoPanel);
  SetShowBookCover(Settings.ShowBookCover);
  SetShowBookAnnotation(Settings.ShowBookAnnotation);
  SetBookInfoPriority(Settings.Fb2InfoPriority);
  miBookInfoPriority.Checked := Settings.Fb2InfoPriority;
  if SameText(Settings.Locale, DEFAULT_LOCALE) then
    miBookInfoPriority.Caption := 'Сведения FB2, если описание скрыто или отсутствует';

  // Built-in sending always opens the combined destination/format dialog.
  // Personal scripts remain available by their names in the scripts submenu.
  tbSendToDevice.Tag := 0; pmiSendToDevice.Tag := 0; miDevice.Tag := 0;
  tbSendToDevice.Hint := 'Сохранить как: папка, формат и изображения';
  acBookRead.Hint := 'Читать в читалке по умолчанию';
  pmiSendToDevice.Caption := 'Сохранить как…';
  miDevice.Caption := pmiSendToDevice.Caption;
  acBookSend2Device.Caption := pmiSendToDevice.Caption;

  ipnlAuthors.Font.Size := Settings.ShortFontSize;
  ipnlSeries.Font.Size := Settings.ShortFontSize;
  ipnlGenres.Font.Size := Settings.ShortFontSize;
  ipnlFavorites.Font.Size := Settings.ShortFontSize;
  ipnlSearch.Font.Size := Settings.ShortFontSize;

  pnAuthorsView.Width := Settings.Splitters[0];
  pnSeriesView.Width := Settings.Splitters[1];
  pnGenresView.Width := Settings.Splitters[2];
  pnSearchView.Width := Settings.Splitters[3];
  pnGroupsView.Width := Settings.Splitters[4];
  FPublisher.Sidebar.Width := Settings.Splitters[5];
  FPublishers.Sidebar.Width := Settings.Splitters[6];

  ctpBook.Collapsed := Settings.BookSRCollapsed;
  ctpFile.Collapsed := Settings.FileSRCollapsed;
  ctpOther.Collapsed := Settings.OtherSRCollapsed;
  cbCollapseMultiSeriesResults.Checked :=
    Settings.CollapseMultiSeriesSearchResults;

  if (Settings.ActivePage >= Ord(Low(TView))) and
     (Settings.ActivePage <= Ord(High(TView))) then
    ActivateView(TView(Settings.ActivePage))
  else
    ActivateView(AuthorsView);
  pgControlChange(nil);

  SetColors;
  // Headers remain keyboard-accessible, but a fresh Search window starts in
  // Author. Ordinary view refreshes never reset deliberate focus or scrolling.
  if not Visible and (pgControl.ActivePage=tsSearch) and not ctpBook.Collapsed then
    ActiveControl:=edFFullName;
end;

procedure TfrmMain.DoApplyFilter(Sender: TObject);
var
  SavedCursor: TCursor;
  Criteria: TBookSearchCriteria;
begin
  if not Assigned(FCollection) or FInvisible or FBookListLoading then Exit;
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crSQLWait;
  try
    StatusMessage := rstrCreatingFilter;
    try
      try
        Criteria := ReadBookSearchPanel(FSearchFields, FSearchMode.Mode,
          Settings.HideDeletedBooks);
        Criteria.PublisherExact := FPublisherSearchExact;
        if Criteria.NotesOnly then Criteria.NoteBookIDs:=ReaderNoteBookIDs(FSystemData,
          ResolveReaderSettingsFile(Settings.DataDir),FCollection.CollectionID);

        Assert(Assigned(FCollection));


        FFavoriteSearchPending := False;
        if not PrepareFavoriteSearch(Criteria) then
        begin
          FFavoritePendingCriteria := Criteria;
          FFavoritePendingCID := FCollection.CollectionID;
          FFavoriteSearchPending := True;
          UpdateSearchEmptyMessage(False);
          Exit;
        end;
        StatusMessage := rstrApplyingFilter;
        // The deletion checkbox already refreshes the applied search. Consume
        // only that immediate duplicate Apply; later Apply still refreshes it.
        if FSearchDeletionJustRefreshed then
        begin
          FSearchDeletionJustRefreshed := False;
          if FHasAppliedSearch and (SearchView in FLoadedBookViews) and
            not FBookListCancelled and SameBookSearchCriteria(Criteria, FSearchCriteria) then Exit;
        end;
        ApplySearchCriteria(Criteria);
      except
        on E: Exception do
          MHLShowError(rstrFilterParamError);
      end;
    finally
      if FFavoriteSearchPending then StatusMessage := 'Подготовка любимых авторов...'
      else StatusMessage := SearchCompletionMessage;
    end;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.DoClearFilter(KeepPreset: boolean);
begin
  FSearchDeletionJustRefreshed := False;
  if Assigned(FSearchMode) then FSearchMode.Reset;
  FFavoriteSearchPending := False;
  if Assigned(FSearchFavoriteCheck) then FSearchFavoriteCheck.Checked := False;
  FHasAppliedSearch := False;
  FSearchCriteria := Default(TBookSearchCriteria);
  FSearchCriteria.Deleted := Settings.HideDeletedBooks;
  Exclude(FLoadedBookViews, SearchView);
  if not KeepPreset then   cbPresetName.ItemIndex := -1;

  edFFullName.Text := '';
  edFTitle.Text := '';
  edFSeries.Text := '';
  if Assigned(FPublisherSearchEdit) then
  begin
    FPublisherSearchEdit.Text := '';
    SetPublisherSearchExact(False);
  end;
  if Assigned(FTranslatorSearchEdit) then FTranslatorSearchEdit.Text := '';
  if Assigned(FCitySearchEdit) then FCitySearchEdit.Text := '';
  if Assigned(FPubYearSearchEdit) then FPubYearSearchEdit.Text := '';
  if Assigned(FISBNSearchEdit) then FISBNSearchEdit.Text := '';
  if Assigned(FNotesOnlySearchCheck) then FNotesOnlySearchCheck.Checked:=False;
  edFGenre.Text := '';
  edFGenre.Hint := '';
  edFAnnotation.Text := '';

  edFFile.Text := '';
  edFFolder.Text := '';
  edFExt.Text := '';

  cbDownloaded.ItemIndex := 0;
  edFKeyWords.Text := '';
  SetHideDeletedMode(Settings.HideDeletedBooks, False);
  cbDate.ItemIndex := -1;
  cbDate.Text := '';
  cbLang.ItemIndex := -1;
  cbLang.Text := '';
  cbLibRate.ItemIndex := -1;
  cbLibRate.Text := '';
  cbReaded.Checked := False;

  tvBooksSR.Clear;
  ClearLabels(PAGE_SEARCH, True);
  UpdateSearchEmptyMessage(False);
end;

procedure TfrmMain.ShowUpdatedBooks(CollectionID: Integer);
begin
  if not Assigned(FCollection) or (FCollection.CollectionID<>CollectionID) or
    not FCollection.HasLastCatalogUpdate then Exit;
  DoClearFilter(False);
  cbDate.ItemIndex:=SEARCH_DATE_LAST_CATALOG_UPDATE;
  ctpOther.Collapsed:=False;
  ActivateView(SearchView);
  pgControlChange(nil);
  DoApplyFilter(nil);
end;

function TfrmMain.GetActiveView: TView;
begin
  if pgControl.ActivePage = tsBySerie then Result := SeriesView
  else if pgControl.ActivePage = tsByGenre then Result := GenresView
  else if pgControl.ActivePage = tsSearch then Result := SearchView
  else if pgControl.ActivePage = tsByGroup then Result := FavoritesView
  else if pgControl.ActivePage = tsDownload then Result := DownloadView
  else if Assigned(FPublisher) and (pgControl.ActivePage = FPublisher.Tab) then Result := PublisherSeriesView
  else if Assigned(FPublishers) and (pgControl.ActivePage = FPublishers.Tab) then Result := PublishersView
  else Result := AuthorsView;
end;

procedure TfrmMain.CreateSelectorNavigation;
var PreviousAction, NextAction: TAction;

  function NewAction(const Caption: string; Direction: Integer): TAction;
  begin
    Result := TAction.Create(Self);
    Result.ActionList := Actions;
    Result.Caption := Caption;
    Result.Tag := Direction;
    Result.Enabled := False;
    Result.OnExecute := SelectorNavigationExecute;
    Result.OnUpdate := SelectorNavigationUpdate;
  end;

  procedure AddButtons(Title: TLabel; const NameSuffix, PreviousHint, NextHint: string);

    procedure AddButton(Action: TAction; const NamePrefix, HintText: string; Left: Integer);
    var Button: TSpeedButton;
    begin
      Button := TSpeedButton.Create(Self);
      Button.Name := NamePrefix+NameSuffix;
      Button.Parent := Title.Parent;
      Button.Left := MulDiv(Left, CurrentPPI, 96);
      Button.Width := MulDiv(23, CurrentPPI, 96);
      Button.AlignWithMargins := True;
      Button.Margins.SetBounds(0, MulDiv(2, CurrentPPI, 96), MulDiv(3, CurrentPPI, 96), MulDiv(2, CurrentPPI, 96));
      Button.Align := alLeft;
      Button.Action := Action;
      Button.Hint := HintText;
      Button.ShowHint := True;
    end;

  begin
    Title.AutoSize := False;
    Title.ShowAccelChar := False;
    Title.EllipsisPosition := epEndEllipsis;
    Title.Align := alClient;
    AddButton(PreviousAction, 'btnPrevious', PreviousHint+' (Ctrl+←)', 0);
    AddButton(NextAction, 'btnNext', NextHint+' (Ctrl+→)', 26);
  end;

begin
  PreviousAction := NewAction('‹', -1);
  NextAction := NewAction('›', 1);
  AddButtons(lblAuthor, 'Author', 'Предыдущий автор', 'Следующий автор');
  AddButtons(lblSeries, 'Series', 'Предыдущая серия', 'Следующая серия');
  AddButtons(FPublisher.Title, 'PublisherSeries', 'Предыдущая книжная серия', 'Следующая книжная серия');
end;

function TfrmMain.ActiveNavigationSelector: TVirtualStringTree;
begin
  case ActiveView of
    AuthorsView: Result := tvAuthors;
    SeriesView: Result := tvSeries;
    PublisherSeriesView: Result := FPublisher.SeriesTree;
  else
    Result := nil;
  end;
end;

function TfrmMain.AdjacentSelectorNode(Tree: TVirtualStringTree; Backward: Boolean): PVirtualNode;
var Current: PVirtualNode;
begin
  Result := nil;
  if not Assigned(Tree) or not Assigned(FCollection) or FStartupLoading or FInvisible or
    FFormBusy or FBookListLoading then Exit;

  Current := Tree.FocusedNode;
  if Assigned(Current) and Tree.IsVisible[Current] and not Tree.IsEffectivelyFiltered[Current] then
  begin
    if Backward then Result := Tree.GetPreviousVisibleSiblingNoInit(Current)
    else Result := Tree.GetNextVisibleSiblingNoInit(Current);
  end
  else if Backward then Result := Tree.GetLastVisibleNoInit
  else Result := Tree.GetFirstVisibleNoInit;
end;

procedure TfrmMain.MoveSelector(Backward: Boolean);
var Tree: TVirtualStringTree; Node: PVirtualNode;
begin
  Tree := ActiveNavigationSelector;
  Node := AdjacentSelectorNode(Tree, Backward);
  if not Assigned(Node) then Exit;
  Tree.ClearSelection;
  Tree.Selected[Node] := True;
end;

procedure TfrmMain.SelectorNavigationExecute(Sender: TObject);
begin
  MoveSelector((Sender as TAction).Tag < 0);
end;

procedure TfrmMain.SelectorNavigationUpdate(Sender: TObject);
var Action: TAction;
begin
  Action := Sender as TAction;
  Action.Enabled := AdjacentSelectorNode(ActiveNavigationSelector, Action.Tag < 0) <> nil;
end;

function TfrmMain.HandleSelectorNavigationKey(var Key: Word; Shift: TShiftState): Boolean;
begin
  Result := (Shift = [ssCtrl]) and (Key in [VK_LEFT, VK_RIGHT]) and (ActiveNavigationSelector <> nil);
  if not Result then Exit;
  MoveSelector(Key = VK_LEFT);
  Key := 0;
end;

const CoverSizePickerWidth = 122;

procedure TfrmMain.CreateBookModeBar;
var Item: TMenuItem; GroupMenu: TPopupMenu;

  procedure AddSort(Field: Integer; const Caption: string);
  begin
    FCoverSort.Items.AddObject(Caption, TObject(NativeInt(Field)));
  end;

  function ModeButton(const ControlName, Text: string; Left, Width: Integer): TRadioButton;
  begin
    Result := TRadioButton.Create(Self);
    Result.Name := ControlName;
    Result.Parent := FBookModeBar;
    Result.Caption := Text;
    Result.Left := MulDiv(Left, CurrentPPI, 96);
    Result.Width := MulDiv(Width, CurrentPPI, 96);
    Result.Align := alLeft;
    Result.AlignWithMargins := True;
    Result.Margins.SetBounds(MulDiv(5, CurrentPPI, 96), 0, 0, 0);
  end;

  procedure AddGroupItem(const Name, Text: string; Tag: Integer; Handler: TNotifyEvent);
  begin
    Item := TMenuItem.Create(Self);
    Item.Name := Name;
    Item.Caption := Text;
    Item.Tag := Tag;
    Item.OnClick := Handler;
    GroupMenu.Items.Add(Item);
  end;
begin
  FBookModeBar := TPanel.Create(Self);
  FBookModeBar.Name := 'BookViewModeBar';
  FBookModeBar.Visible := False;
  FBookModeBar.Caption := '';
  FBookModeBar.ShowCaption := False;
  FBookModeBar.Parent := tvBooksA.Parent;
  FBookModeBar.Top := tvBooksA.Top;
  FBookModeBar.Align := alTop;
  FBookModeBar.BevelOuter := bvNone;
  FBookModeBar.Height := MulDiv(28, CurrentPPI, 96);
  FBookModeBar.OnAlignPosition := AlignBookCoverSize;
  FListModeButton := ModeButton('BookListModeButton', 'Список', 0, 70);
  FCoverModeButton := ModeButton('BookCoverModeButton', 'Обложки', 75, 88);
  FListModeButton.Checked := True;
  FListModeButton.OnClick := BookModeClick;
  FCoverModeButton.OnClick := BookModeClick;
  FCoverSize := TComboBox.Create(Self);
  FCoverSize.Name := 'BookCoverSize';
  FCoverSize.Visible := False;
  FCoverSize.Parent := FBookModeBar;
  FCoverSize.Style := csDropDownList;
  FCoverSize.Width := MulDiv(CoverSizePickerWidth, CurrentPPI, 96);
  FCoverSize.Align := alCustom;
  FCoverSize.Items.Add('Мелкие');
  FCoverSize.Items.Add('Средние');
  FCoverSize.Items.Add('Крупные');
  FCoverSize.Items.Add('Очень крупные');
  FCoverSize.ItemIndex := Settings.CoverGridSize;
  FCoverSize.OnChange := BookCoverSizeChanged;
  FCoverSize.Hint := 'Размер обложек';
  FCoverSize.ShowHint := True;
  FCoverSort := TComboBox.Create(Self);
  FCoverSort.Name := 'BookCoverSort';
  FCoverSort.Visible := False;
  FCoverSort.Parent := FBookModeBar;
  FCoverSort.Style := csDropDownList;
  FCoverSort.Align := alCustom;
  FCoverSort.DropDownCount := 12;
  FCoverSort.Hint := 'Сортировка обложек';
  FCoverSort.ShowHint := True;
  AddSort(0, 'Исходный порядок');
  AddSort(COL_TITLE, 'По названию');
  AddSort(COL_AUTHOR, 'По автору');
  AddSort(COL_SERIES, 'По серии');
  AddSort(COL_NO, 'По номеру в серии');
  AddSort(COL_DATE, 'Сначала новые');
  AddSort(-COL_DATE, 'Сначала старые');
  AddSort(COL_LAST_OPENED, 'По дате открытия');
  AddSort(COL_PUBYEAR, 'По году издания');
  AddSort(COL_RATE, 'По моей оценке');
  AddSort(COL_LIBRATE, 'По рейтингу');
  AddSort(COL_PROGRESS, 'По прогрессу чтения');
  AddSort(COL_SIZE, 'По размеру файла');
  AddSort(COL_TYPE, 'По формату');
  AddSort(COL_LANG, 'По языку');
  AddSort(COL_GENRE, 'По жанру');
  AddSort(COL_PUBLISHER, 'По издательству');
  AddSort(COL_PUBLISHER_SERIES, 'По издательской серии');
  AddSort(COL_TRANSLATORS, 'По переводчикам');
  AddSort(COL_CITY, 'По городу издания');
  AddSort(COL_ISBN, 'По ISBN');
  AddSort(COL_COLLECTION, 'По коллекции');
  AddSort(COL_LIBID, 'По номеру книги');
  FCoverSort.ItemIndex := 0;
  FCoverSort.OnChange := CoverSortChanged;
  FCoverDirection := TButton.Create(Self);
  FCoverDirection.Name := 'BookCoverDirection';
  FCoverDirection.Visible := False;
  FCoverDirection.Parent := FBookModeBar;
  FCoverDirection.Align := alCustom;
  FCoverDirection.ShowHint := True;
  FCoverDirection.OnClick := CoverSortChanged;
  FGroupBooksButton := TButton.Create(Self);
  FGroupBooksButton.Name := 'GroupBooksButton';
  FGroupBooksButton.Parent := FBookModeBar;
  FGroupBooksButton.Align := alRight;
  FGroupBooksButton.AlignWithMargins := True;
  FGroupBooksButton.Margins.SetBounds(1,1,1,1);
  FGroupBooksButton.Width := MulDiv(122, CurrentPPI, 96);
  FGroupBooksButton.OnClick := GroupBooksClick;
  GroupMenu := TPopupMenu.Create(Self);
  FGroupBooksButton.PopupMenu := GroupMenu;
  AddGroupItem('miMarkVisibleGroupBooks', 'Отметить видимые книги', 1, GroupBookMarksClick);
  AddGroupItem('miClearVisibleGroupBooks', 'Снять отметки с видимых книг', 0, GroupBookMarksClick);
  AddGroupItem('miGroupBooksSeparator', '-', 0, nil);
  AddGroupItem('miSaveVisibleGroupBooks', 'Сохранить как…', 0, SendToDeviceExecute);
  AddGroupItem('miFbdVisibleGroupBooks', 'Подготовить FBD…', 0, PrepareFbdCopiesClick);
  FCoverGrid := TBookCoverGrid.Create(Self);
  FCoverGrid.Name := 'BookCoverGrid';
  FCoverGrid.Parent := tvBooksA.Parent;
  BookCoverSizeChanged(FCoverSize);
  FCoverGrid.PopupMenu := pmMain;
  FCoverGrid.OnKeyDown := BookGridKeyDown;
  FCoverGrid.OnRead := ReadBuiltinExecute;
  FCoverGrid.OnDelete := acBookDelete.OnExecute;
  Item := TMenuItem.Create(Self);
  Item.Name := 'miPrepareFbdCopies';
  Item.Caption := 'Подготовить FBD…';
  Item.OnClick := PrepareFbdCopiesClick;
  FBD2.Parent.Insert(FBD2.MenuIndex + 1, Item);
  FBookModeMenu := TMenuItem.Create(Self);
  FBookModeMenu.Name := 'miBookCoverMode';
  FBookModeMenu.Caption := 'Обложки книг';
  FBookModeMenu.OnClick := BookModeClick;
  miView.Add(FBookModeMenu);
end;

procedure TfrmMain.AlignBookCoverSize(Sender: TWinControl; Control: TControl;
  var NewLeft, NewTop, NewWidth, NewHeight: Integer; var AlignRect: TRect;
  AlignInfo: TAlignInfo);
begin
  var Gap := MulDiv(4, Sender.CurrentPPI, 96);
  var Arrow := MulDiv(30, Sender.CurrentPPI, 96);
  var Room := Max(0, AlignRect.Width - 4 * Gap - Arrow);
  var SizeWidth := Min(MulDiv(CoverSizePickerWidth, Sender.CurrentPPI, 96), Room * 2 div 5);
  var SortWidth := Min(MulDiv(180, Sender.CurrentPPI, 96), Room - SizeWidth);
  NewLeft := AlignRect.Left + Gap;
  if Control = FCoverSize then NewWidth := SizeWidth
  else
  begin
    Inc(NewLeft, SizeWidth + Gap);
    if Control = FCoverSort then NewWidth := SortWidth
    else
    begin
      Inc(NewLeft, SortWidth + Gap);
      NewWidth := Arrow;
      NewHeight := Min(AlignRect.Height, FCoverSize.Height + 2);
    end;
  end;
  NewTop := AlignRect.Top + Max(0, (AlignRect.Height - NewHeight) div 2);
end;

procedure TfrmMain.UpdateBookModeBar;
var Tree: TBookTree;
begin
  if not Assigned(FBookModeBar) then Exit;
  if ActiveView = DownloadView then
  begin
    FCoverGrid.Attach(nil);
    FBookModeBar.Visible := False;
    FBookModeMenu.Enabled := False;
    Exit;
  end;
  Tree := GetViewTree(ActiveView);
  if FBookModeBar.Parent <> Tree.Parent then
  begin
    FCoverGrid.Attach(nil);
    FBookModeBar.Align := alNone;
    FBookModeBar.Parent := Tree.Parent;
    FBookModeBar.Top := Tree.Top;
    FBookModeBar.Align := alTop;
  end;
  FBookModeBar.Visible := True;
  FBookModeMenu.Enabled := True;
  FBookModeMenu.Checked := FCoverMode;
  FCoverSize.Visible := FCoverMode;
  FCoverSort.Visible := FCoverMode;
  FCoverDirection.Visible := FCoverMode;
  FGroupBooksButton.Visible := ActiveNavigationSelector <> nil;
  if ActiveView = AuthorsView then FGroupBooksButton.Caption := 'Книги автора ▾'
  else FGroupBooksButton.Caption := 'Книги серии ▾';
  if FCoverMode then
  begin
    FCoverGrid.Attach(Tree);
    SyncCoverSort(Tree);
  end
  else FCoverGrid.Attach(nil);
end;

procedure TfrmMain.BookModeClick(Sender: TObject);
var Tree: TBookTree;
begin
  if Sender = FBookModeMenu then
  begin
    if FCoverMode then FListModeButton.Checked := True else FCoverModeButton.Checked := True;
    Exit;
  end;
  FCoverMode := Sender = FCoverModeButton;
  UpdateBookModeBar;
  if FCoverMode then
  begin
    if FCoverGrid.CanFocus then FCoverGrid.SetFocus;
  end
  else
  begin
    Tree := GetViewTree(ActiveView);
    if Tree.CanFocus then Tree.SetFocus;
  end;
end;

procedure TfrmMain.BookCoverSizeChanged(Sender: TObject);
const Sizes: array[0..3] of Integer = (100, 132, 174, 262);
begin
  if (FCoverSize.ItemIndex < 0) or (FCoverSize.ItemIndex > High(Sizes)) then Exit;
  Settings.CoverGridSize := FCoverSize.ItemIndex;
  FCoverGrid.SetCoverSize(Sizes[FCoverSize.ItemIndex]);
end;

procedure TfrmMain.SyncCoverSort(Tree: TBookTree);
var Key: TBookSortKey;
begin
  if not Assigned(FCoverGrid) or (FCoverGrid.Tree <> Tree) then Exit;
  Key := FCoverOrders[Tree.Tag];
  FCoverGrid.SetGridOrder(Key, FController.CompareBookField);
  if (Key.Tag = 0) and (Tree.Header.SortColumn >= 0) and
     (Length(Tree.SortKeys) > 0) then Key := Tree.SortKeys[0];
  if (Key.Tag = COL_DATE) and (Key.Direction = sdAscending) then Key.Tag := -COL_DATE;
  FCoverSort.ItemIndex := Max(0, FCoverSort.Items.IndexOfObject(TObject(NativeInt(Key.Tag))));
  FCoverSort.Enabled := not FBookListLoading;
  FCoverDirection.Enabled := FCoverSort.Enabled and (FCoverSort.ItemIndex > 0);
  if Key.Direction = sdDescending then
  begin
    FCoverDirection.Caption := '↓';
    FCoverDirection.Hint := 'По убыванию. Нажмите для сортировки по возрастанию';
  end
  else
  begin
    FCoverDirection.Caption := '↑';
    FCoverDirection.Hint := 'По возрастанию. Нажмите для сортировки по убыванию';
  end;
end;

procedure TfrmMain.CoverSortChanged(Sender: TObject);
var Tree: TBookTree; Key: TBookSortKey; UseList: Boolean;
begin
  Tree := FCoverGrid.Tree;
  if not Assigned(Tree) or (FCoverSort.ItemIndex < 0) then Exit;
  if FFormBusy or FBookListLoading then
  begin
    SyncCoverSort(Tree);
    Exit;
  end;
  Key.Tag := Integer(NativeInt(FCoverSort.Items.Objects[FCoverSort.ItemIndex]));
  Key.Direction := sdAscending;
  if Abs(Key.Tag) = COL_DATE then
  begin
    if (Key.Tag > 0) <> (Sender = FCoverDirection) then Key.Direction := sdDescending;
    Key.Tag := COL_DATE;
  end
  else if (Sender = FCoverDirection) and (FCoverOrders[Tree.Tag].Direction = sdAscending) then
    Key.Direction := sdDescending;
  UseList := False;
  if Settings.TreeModes[Tree.Tag] = tmFlat then
  begin
    UseList := Key.Tag = 0;
    for var I := 0 to Tree.Header.Columns.Count - 1 do
      if Tree.Header.Columns[I].Tag = Key.Tag then UseList := True;
  end;
  // Share the table's sort keys when possible. A grouped table or a hidden
  // column needs a grid-only order; don't change the user's column layout.
  if UseList then
  begin
    if Key.Tag = 0 then Tree.SortKeys := nil
    else
    begin
      if (Sender = FCoverDirection) or (Length(Tree.SortKeys) = 0) or
         (Tree.SortKeys[0].Tag <> Key.Tag) then Tree.UpdateSortKey(Key.Tag, False);
      if (Key.Tag = COL_DATE) and (Tree.SortKeys[0].Direction <> Key.Direction) then
        Tree.UpdateSortKey(Key.Tag, False);
    end;
    SortLoadedBooks(Tree);
  end
  else
  begin
    FCoverOrders[Tree.Tag] := Key;
    SyncCoverSort(Tree);
  end;
  if (Key.Tag = COL_DATE) and not (UseList and FBookListCancelled) then FCoverGrid.ShowFirstRow;
end;

procedure TfrmMain.GroupBooksClick(Sender: TObject);
var P: TPoint; Tree: TBookTree; Mark: Boolean;
begin
  if not Assigned(FCollection) or FFormBusy or FBookListLoading or (ActiveNavigationSelector = nil) then Exit;
  Tree := GetViewTree(ActiveView);
  if not NextVisibleBookMark(Tree, Mark) then Exit;
  P := FGroupBooksButton.ClientToScreen(Point(0, FGroupBooksButton.Height));
  FGroupBooksButton.PopupMenu.Popup(P.X, P.Y);
end;

procedure TfrmMain.GroupBookMarksClick(Sender: TObject);
var Tree: TBookTree; Node: PVirtualNode; Data: PBookRecord; State: TCheckState;
begin
  Tree := GetViewTree(ActiveView);
  if (Sender as TMenuItem).Tag = 1 then State := csCheckedNormal else State := csUncheckedNormal;
  Tree.BeginUpdate;
  try
    Node := NextDisplayedBookNode(Tree, nil);
    while Assigned(Node) do
    begin
      Data := Tree.GetNodeData(Node);
      if Assigned(Data) and (Data^.NodeType = ntBookInfo) then Node^.CheckState := State;
      Node := NextDisplayedBookNode(Tree, Node);
    end;
  finally
    Tree.EndUpdate;
  end;
  Tree.Invalidate;
  if Assigned(FCoverGrid) and (FCoverGrid.Tree = Tree) then FCoverGrid.Invalidate;
end;

procedure TfrmMain.BookGridKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  HandleSelectorNavigationKey(Key, Shift);
end;

procedure TfrmMain.PrepareFbdCopiesClick(Sender: TObject);
var Tree: TBookTree; Books: TList<TBookRecord>; Node: PVirtualNode; Data: PBookRecord;
begin
  if not Assigned(FCollection) or FFormBusy or FStartupLoading or FBookListLoading or
    (ActiveView = DownloadView) then Exit;
  Tree := GetViewTree(ActiveView);
  Books := TList<TBookRecord>.Create;
  try
    Node := NextDisplayedBookNode(Tree, nil);
    while Assigned(Node) do
    begin
      Data := Tree.GetNodeData(Node);
      if IsSelectedBookNode(Node, Data) and
        ((Tree <> tvBooksF) or CatalogBookMatchesSaved(Data^, False)) then Books.Add(Data^);
      Node := NextDisplayedBookNode(Tree, Node);
    end;
    if Books.Count = 0 then
    begin
      Data := SelectedBookForFileAction;
      if Assigned(Data) and ((Tree <> tvBooksF) or CatalogBookMatchesSaved(Data^, False)) then Books.Add(Data^);
    end;
    if Books.Count > 0 then ShowFbdCopies(Self, Books.ToArray)
    else MHLShowInfo('Выберите книги в списке.');
  finally
    Books.Free;
  end;
end;

procedure TfrmMain.CreatePublisherSeriesView;
begin
  FPublisher := TPublisherSeriesView.CreateView(Self, pgControl, tvSeries, tvBooksS, PAGE_PUBLISHER_SERIES);
  FPublisher.Tab.PageIndex := tsBySerie.PageIndex + 1;
  FPublisher.SeriesTree.OnChange := PublisherSeriesChange;
  FPublisher.SeriesTree.OnKeyDown := PublisherSeriesKeyDown;
  FPublisher.SeriesTree.PopupMenu := pmAuthor;
  FPublisher.Books.Header.PopupMenu := pmHeaders;
  FPublisher.Search.OnChange := PublisherSearchChanged;
  FPublisher.Search.OnKeyDown := PublisherSeriesKeyDown;
  FPublisher.ClearSearch.OnClick := PublisherSearchClear;
  FPublisher.SearchTimer.OnTimer := PublisherSearchTimer;
  FPublisher.IndexButton.OnClick := IndexPublisherSeries;
  FPublisher.Language.OnChange := cbLangSelectAChange;
  FPublisher.Info.OnResize := InfoPanelResize;
  FPublisher.Info.OnContentSizeChanged:=InfoPanelContentChanged;
  ipnlAuthors.OnContentSizeChanged:=InfoPanelContentChanged;
  ipnlSeries.OnContentSizeChanged:=InfoPanelContentChanged;
  ipnlGenres.OnContentSizeChanged:=InfoPanelContentChanged;
  ipnlSearch.OnContentSizeChanged:=InfoPanelContentChanged;
  ipnlFavorites.OnContentSizeChanged:=InfoPanelContentChanged;
  for var Splitter in TArray<TMHLSplitter>.Create(AuthorBookInfoSplitter,
    SerieBookInfoSplitter, FPublisher.InfoSplitter, GenreBookInfoSplitter,
    SearchBookInfoSplitter, GroupBookInfoSplitter) do
    Splitter.OnResizeFinished := InfoPanelResizeFinished;
  FPublisher.Info.OnAuthorLinkClicked := AuthorLinkClicked;
  FPublisher.Info.OnSeriesLinkClicked := SeriesLinkClicked;
  FPublisher.Info.OnGenreLinkClicked := GenreLinkClicked;
  FPublisher.Info.OnPublisherSeriesLinkClicked := PublisherSeriesLinkClicked;
  ipnlAuthors.OnPublisherSeriesLinkClicked := PublisherSeriesLinkClicked;
  ipnlSeries.OnPublisherSeriesLinkClicked := PublisherSeriesLinkClicked;
  ipnlGenres.OnPublisherSeriesLinkClicked := PublisherSeriesLinkClicked;
  ipnlSearch.OnPublisherSeriesLinkClicked := PublisherSeriesLinkClicked;
  ipnlFavorites.OnPublisherSeriesLinkClicked := PublisherSeriesLinkClicked;
  FLastPublisherSeriesID := MHL_INVALID_ID;
  Settings.TreeModes[PAGE_PUBLISHER_SERIES] := tmFlat;
  FSortSettings[PAGE_PUBLISHER_SERIES].Column := NoColumn;
end;

procedure TfrmMain.CreatePublishersView;
begin
  FPublishers := TPublisherSeriesView.CreateView(Self, pgControl, tvSeries, tvBooksS, PAGE_PUBLISHERS, True);
  FPublishers.Tab.PageIndex := FPublisher.Tab.PageIndex + 1;
  FPublishers.PublisherList.OnSelectionChanged := PublisherNameSelected;
  FPublishers.PublisherList.List.PopupMenu := pmAuthor;
  FPublishers.PublisherList.List.OnHeaderDrawQueryElements := SelectorHeaderQueryElements;
  FPublishers.PublisherList.List.OnAdvancedHeaderDraw := SelectorHeaderDraw;
  FPublishers.Books.Header.PopupMenu := pmHeaders;
  FPublishers.ClearSearch.OnClick := ClearPublisherFilter;
  FPublishers.SearchTimer.Interval := 100;
  FPublishers.SearchTimer.OnTimer := PublisherBooksTimer;
  FPublishers.Language.OnChange := cbLangSelectAChange;
  FPublishers.Info.OnResize := InfoPanelResize;
  FPublishers.Info.OnContentSizeChanged := InfoPanelContentChanged;
  FPublishers.InfoSplitter.OnResizeFinished := InfoPanelResizeFinished;
  FPublishers.Info.OnAuthorLinkClicked := AuthorLinkClicked;
  FPublishers.Info.OnSeriesLinkClicked := SeriesLinkClicked;
  FPublishers.Info.OnGenreLinkClicked := GenreLinkClicked;
  FPublishers.Info.OnPublisherSeriesLinkClicked := PublisherSeriesLinkClicked;
  FSortSettings[PAGE_PUBLISHERS].Column := NoColumn;
end;

procedure TfrmMain.InvalidatePublishers;
begin
  QueueAlphabetRefresh;
  Exclude(FLoadedBookViews, PublishersView);
  FPublishers.SearchTimer.Enabled := False;
  FPublishers.PublisherList.Invalidate;
end;

procedure TfrmMain.ClearPublisherFilter(Sender: TObject);
begin
  FPublishers.Search.Clear;
  ActiveControl := FPublishers.Search;
end;

procedure TfrmMain.PublisherNameSelected(Sender: TObject);
begin
  if (PublishersView in FLoadedBookViews) and
    (FPublishers.PublisherList.SelectedName = FSelectedPublisherName) then Exit;
  Exclude(FLoadedBookViews, PublishersView);
  FPublishers.SearchTimer.Enabled := False;
  FPublishers.SearchTimer.Enabled := not FInvisible and (ActiveView = PublishersView);
end;

procedure TfrmMain.PublisherBooksTimer(Sender: TObject);
begin
  if FBookListLoading or FFormBusy then Exit;
  FPublishers.SearchTimer.Enabled := False;
  if ActiveView = PublishersView then FillPublisherBooks;
end;

procedure TfrmMain.FillPublisherBooks;
var Criteria: TBookSearchCriteria; PublisherName: string; WasLangSelected: Boolean;
begin
  if FInvisible or FBookListLoading or not Assigned(FCollection) or
    not FPublishers.PublisherList.Ready then Exit;
  PublisherName := FPublishers.PublisherList.SelectedName;
  if PublisherName <> FSelectedPublisherName then
  begin
    FSelectedPublisherName := PublisherName;
    FSelectedPublisherBook.Clear;
    FPublishers.Language.Items.Clear;
    FPublishers.Language.Items.Add('-');
    FPublishers.Language.ItemIndex := 0;
  end;
  ClearLabels(PAGE_PUBLISHERS, True);
  FPublishers.Title.Caption := PublisherName;
  if PublisherName = '' then
  begin
    FPublishers.Books.Clear;
    SetBookListTotals(FPublishers.Books, 0, 0);
    Include(FLoadedBookViews, PublishersView);
    Exit;
  end;
  Criteria := Default(TBookSearchCriteria);
  Criteria.QueryMode := sqmText;
  Criteria.DateIdx := -1;
  Criteria.Publisher := PublisherName;
  Criteria.PublisherExact := True;
  Criteria.Deleted := FCollection.GetHideDeleted;
  Criteria.CollapseMultiSeriesResults := True;
  if FCollection.GetShowLocalOnly then Criteria.DownloadedIdx := 1;
  WasLangSelected := FViewLanguageSelected[PublishersView];
  FViewLanguageSelected[PublishersView] := True;
  try
    FillBooksTree(FPublishers.Books, FPublishers.Language,
      function: IBookIterator begin Result := FCollection.Search(Criteria, False); end,
      True, True, @FSelectedPublisherBook);
  finally
    FViewLanguageSelected[PublishersView] := WasLangSelected;
  end;
end;

procedure TfrmMain.ReloadPublisherSeries;
var
  WasInvisible: Boolean;
begin
  if not Assigned(FCollection) then Exit;
  WasInvisible := FInvisible;
  FInvisible := True;
  try
    if Assigned(FStartupData) and Assigned(FStartupData.PublisherSeries) then
    begin
      FillSeriesTree(FPublisher.SeriesTree, FStartupData.PublisherSeries, FLastPublisherSeriesID);
      FStartupData.PublisherSeries := nil;
    end
    else FillSeriesTree(FPublisher.SeriesTree,
      FCollection.GetPublisherSeriesIterator(Trim(FPublisher.Search.Text)), FLastPublisherSeriesID);
    FPublisherListLoaded := True;
    Exclude(FLoadedBookViews, PublisherSeriesView);
  finally
    FInvisible := WasInvisible;
  end;
  if not FInvisible and (ActiveView = PublisherSeriesView) then
    PublisherSeriesChange(FPublisher.SeriesTree, FPublisher.SeriesTree.GetFirstSelected);
end;

procedure TfrmMain.PublisherSeriesChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
var
  Data: PSeriesData;
  Filter: TFilterValue;
  WasLangSelected: Boolean;
begin
  if FInvisible or not Assigned(FCollection) then Exit;
  if ActiveView <> PublisherSeriesView then
  begin
    Exclude(FLoadedBookViews, PublisherSeriesView);
    Exit;
  end;
  Data := nil;
  if Assigned(Node) then Data := FPublisher.SeriesTree.GetNodeData(Node);
  if not Assigned(Data) then
  begin
    ClearLabels(PAGE_PUBLISHER_SERIES, True);
    FPublisher.Books.Clear;
    FLastPublisherSeriesID := MHL_INVALID_ID;
    FLastPublisherBookID.Clear;
    Include(FLoadedBookViews, PublisherSeriesView);
    Exit;
  end;
  if FLastPublisherSeriesID <> Data^.SeriesID then
  begin
    FLastPublisherBookID.Clear;
    FPendingPublisherBookID := 0;
    FPublisher.Language.Items.Clear;
    FPublisher.Language.Items.Add('-');
    FPublisher.Language.ItemIndex := 0;
  end;
  FLastPublisherSeriesID := Data^.SeriesID;
  FPublisher.Title.Caption := Data^.SeriesTitle;
  Filter := Default(TFilterValue);
  Filter.ValueInt := FLastPublisherSeriesID;
  WasLangSelected := FViewLanguageSelected[PublisherSeriesView];
  FViewLanguageSelected[PublisherSeriesView] := True;
  try
    FillBooksTree(FPublisher.Books, FPublisher.Language,
        function: IBookIterator begin Result := FCollection.GetBookIterator(bmByPublisherSeries, False, @Filter); end, False, False, @FLastPublisherBookID);
  finally
    FViewLanguageSelected[PublisherSeriesView] := WasLangSelected;
  end;
end;

procedure TfrmMain.PublisherSeriesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Sender = FPublisher.SeriesTree) and HandleSelectorNavigationKey(Key, Shift) then Exit;
  if (Sender = FPublisher.Search) and (Key in [VK_UP, VK_DOWN]) then
  begin
    FPublisher.SeriesTree.Perform(WM_KEYDOWN, Key, 0);
    Key := 0;
  end;
  if Key = VK_RETURN then
  begin
    if Sender = FPublisher.Search then PublisherSearchTimer(nil);
    ActiveControl := FPublisher.Books;
    Key := 0;
  end;
end;

procedure TfrmMain.PublisherSearchChanged(Sender: TObject);
begin
  FPublisher.SearchTimer.Enabled := False;
  FPublisher.SearchTimer.Enabled := Assigned(FCollection) and not FInvisible;
end;

procedure TfrmMain.PublisherSearchTimer(Sender: TObject);
begin
  FPublisher.SearchTimer.Enabled := False;
  ReloadPublisherSeries;
end;

procedure TfrmMain.PublisherSearchClear(Sender: TObject);
begin
  SetTextNoChange(FPublisher.Search, '');
  PublisherSearchTimer(nil);
  ActiveControl := FPublisher.Search;
end;

procedure TfrmMain.IndexPublisherSeries(Sender: TObject);
var
  Worker: TIndexPublisherSeriesThread;
  ProgressForm: TImportProgressFormEx;
  IndexedCID: Integer;
  ChangesCommitted: Boolean;
  Required: string;
begin
  if CompressionBlocksCatalogChange then Exit;
  Required:='';
  if not Assigned(FCollection) or FFormBusy then Exit;
  IndexedCID := FCollection.CollectionID;
  ChangesCommitted := False;
  UpdatePositions;
  Worker := TIndexPublisherSeriesThread.Create(IndexedCID,
    FPublisher.FullScan.Checked);
  FFormBusy := True;
  FPublisher.SearchTimer.Enabled := False;
  try
    ProgressForm := TImportProgressFormEx.Create(Application);
    try
      ProgressForm.Caption := 'Заполнение издательств и книжных серий';
      ProgressForm.WorkerThread := Worker;
      ProgressForm.FullErrorLogFileName := Worker.ErrorLogFileName;
      ProgressForm.ShowModal;
    finally
      ProgressForm.Free;
    end;
    Worker.WaitFor;
    ChangesCommitted := Worker.CommittedChanges;
    if Worker.FatalException is EMHLComponentRequired then
      Required:=EMHLComponentRequired(Worker.FatalException).ComponentID
    else if Assigned(Worker.FatalException) then
      MHLShowError(Exception(Worker.FatalException).Message);
  finally
    if Worker.Finished then
    begin
      Worker.WaitFor;
      ChangesCommitted := Worker.CommittedChanges;
    end;
    Worker.Free;
    FFormBusy := False;
    if ChangesCommitted and Assigned(FCollection) and
       (FCollection.CollectionID = IndexedCID) then
    begin
      RefreshBookMetadataViews(IndexedCID);
    end;
  end;
  if Required<>'' then RequestOptionalComponent(Required);
end;

procedure TfrmMain.RefreshBookMetadataViews(const CollectionID: Integer);
begin
  if not Assigned(FCollection) or (FCollection.CollectionID<>CollectionID) then Exit;
  // Only the visible list is rebuilt, from its applied search snapshot.
  // Inactive lists consume the new row metadata when next opened.
  FLoadedBookViews:=[]; FPublisherListLoaded:=False;
  InvalidatePublishers;
  Include(FStaleSelectors, GenresView);
  EnsureActiveBookViewLoaded; RefreshActiveBookInfo;
end;

procedure TfrmMain.FillBookMetadataExecute(Sender: TObject);
var CollectionID: Integer; Changed: Boolean; Required: string;
begin
  if CompressionBlocksCatalogChange then Exit;
  Required:='';
  if not Assigned(FCollection) or FFormBusy then Exit;
  CollectionID:=FCollection.CollectionID; Changed:=False; UpdatePositions;
  FFormBusy:=True;
  try Changed:=FillMissingBookMetadata(Self,CollectionID,Required);
  finally
    FFormBusy:=False;
    if Changed then RefreshBookMetadataViews(CollectionID);
  end;
  if Required<>'' then RequestOptionalComponent(Required);
end;

procedure TfrmMain.FillBookMetadataUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled:=False;
  if Assigned(FCollection) then TAction(Sender).Enabled:=not FFormBusy and
    not isOnlineCollection(FCollection.CollectionCode);
end;

procedure TfrmMain.PublisherSeriesLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
var
  Tree: TBookTree;
  Data: PBookRecord;
  BookKey: TBookKey;
  SeriesID: Integer;
  WasInvisible: Boolean;
begin
  SeriesID := StrToIntDef(Link, MHL_INVALID_ID);
  if (SeriesID <= 0) or not Assigned(FCollection) then Exit;
  GetActiveTree(Tree);
  Data := Tree.GetNodeData(Tree.GetFirstSelected);
  if not Assigned(Data) or (Data^.nodeType <> ntBookInfo) then Exit;
  BookKey := Data^.BookKey;
  if BookKey.DatabaseID <> FCollection.CollectionID then
  begin
    Settings.ActiveCollection := BookKey.DatabaseID;
    InitCollection;
  end;
  // The current book is already visible in this series: keep its card and scroll.
  if (ActiveView = PublisherSeriesView) and
     (BookKey.DatabaseID = FCollection.CollectionID) and
     (FLastPublisherSeriesID = SeriesID) then Exit;
  WasInvisible := FInvisible;
  FInvisible := True;
  try
  FLastPublisherSeriesID := SeriesID;
  FLastPublisherBookID := BookKey;
  FPublisher.SearchTimer.Enabled := False;
  SetTextNoChange(FPublisher.Search, '');
  FPublisher.Language.ItemIndex := 0;
  FPendingLangFilters[PublisherSeriesView] := -1;
  ReloadPublisherSeries;
  ActivateView(PublisherSeriesView);
  finally
    FInvisible := WasInvisible;
  end;
  pgControlChange(nil);
end;

procedure TfrmMain.ActivateView(View: TView);
begin
  case View of
    AuthorsView: pgControl.ActivePage := tsByAuthor;
    SeriesView: pgControl.ActivePage := tsBySerie;
    GenresView: pgControl.ActivePage := tsByGenre;
    SearchView: pgControl.ActivePage := tsSearch;
    FavoritesView: pgControl.ActivePage := tsByGroup;
    DownloadView: pgControl.ActivePage := tsDownload;
    PublisherSeriesView: pgControl.ActivePage := FPublisher.Tab;
    PublishersView: pgControl.ActivePage := FPublishers.Tab;
  end;
end;

procedure TfrmMain.OnSetControlsStateHandler(State: Boolean);
begin
  frmMain.Enabled := State;
end;

procedure TfrmMain.SavePositions;
begin
  if FCollection <> nil then
  begin
    FCollection.SetProperty(PROP_LAST_AUTHOR, FLastAuthorStr);
    if FPendingAuthorBookID <> 0 then
      FCollection.SetProperty(PROP_LAST_AUTHOR_BOOK, FPendingAuthorBookID)
    else
      FCollection.SetProperty(PROP_LAST_AUTHOR_BOOK, FLastAuthorBookID.BookID);
    FCollection.SetProperty(PROP_LAST_SERIES, FLastSeriesStr);
    FCollection.SetProperty(PROP_LAST_PUBLISHER_SERIES, FLastPublisherSeriesID);
    FCollection.SetProperty(PROP_LAST_PUBLISHER_NAME, FPublishers.PublisherList.PreferredKey);
    if FPendingPublisherBookID <> 0 then
      FCollection.SetProperty(PROP_LAST_PUBLISHER_BOOK, FPendingPublisherBookID)
    else
      FCollection.SetProperty(PROP_LAST_PUBLISHER_BOOK, FLastPublisherBookID.BookID);
    if FPendingLangFilters[PublisherSeriesView] >= 0 then
      FCollection.SetProperty(PROP_PUBLISHER_LANG_FILTER, FPendingLangFilters[PublisherSeriesView])
    else
      FCollection.SetProperty(PROP_PUBLISHER_LANG_FILTER, FPublisher.Language.ItemIndex);
    if FPendingSeriesBookID <> 0 then
      FCollection.SetProperty(PROP_LAST_SERIES_BOOK, FPendingSeriesBookID)
    else
      FCollection.SetProperty(PROP_LAST_SERIES_BOOK, FLastSeriesBookID.BookID);

    if FPendingLangFilters[AuthorsView] >= 0 then
      FCollection.SetProperty(PROP_BOOKS_LANG_FILTER, FPendingLangFilters[AuthorsView])
    else
      FCollection.SetProperty(PROP_BOOKS_LANG_FILTER, cbLangSelectA.ItemIndex);
    if FPendingLangFilters[SeriesView] >= 0 then
      FCollection.SetProperty(PROP_SERIES_LANG_FILTER, FPendingLangFilters[SeriesView])
    else
      FCollection.SetProperty(PROP_SERIES_LANG_FILTER, cbLangSelectS.ItemIndex);
    if FPendingLangFilters[GenresView] >= 0 then
      FCollection.SetProperty(PROP_GENRES_LANG_FILTER, FPendingLangFilters[GenresView])
    else
      FCollection.SetProperty(PROP_GENRES_LANG_FILTER, cbLangSelectG.ItemIndex);
    if FPendingLangFilters[FavoritesView] >= 0 then
      FCollection.SetProperty(PROP_GROUPS_LANG_FILTER, FPendingLangFilters[FavoritesView])
    else
      FCollection.SetProperty(PROP_GROUPS_LANG_FILTER, cbLangSelectF.ItemIndex);
  end;
end;

procedure TfrmMain.CloseCollection;
var
  FCursor: TCursor; I: Integer;
begin
  if Assigned(FCompressionOffer) then FCompressionOffer.Visible:=False;
  SaveBookViewSession;
  FBookViewSessionCollection := 0;
  FSearchPreviewBook.Clear;
  for I:=Low(FBookPreviews) to High(FBookPreviews) do
    if Assigned(FBookPreviews[I]) then FBookPreviews[I].Cancel;
  for I:=Low(FBookReviews) to High(FBookReviews) do
    if Assigned(FBookReviews[I]) then FBookReviews[I].Cancel;
  FStaleSelectors := [];
  StopAlphabetRefresh;
  StopGenreCounts;
  FGenreCountsReady := False;
  FBookListCancelled := False;
  if Assigned(FOPDSForm) then FOPDSForm.StopServer;
  FCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    SavePositions;

    tvAuthors.Clear;
    tvSeries.Clear;
    FPublisher.SearchTimer.Enabled := False;
    FPublisher.SeriesTree.Clear;
    FPublisher.Books.Clear;
    SetTextNoChange(FPublisher.Search, '');
    FPublishers.SearchTimer.Enabled := False;
    FPublishers.PublisherList.Reset;
    FPublishers.Books.Clear;
    FSelectedPublisherName := '';
    FSelectedPublisherBook.Clear;
    FPublisherListLoaded := False;
    FLastPublisherSeriesID := MHL_INVALID_ID;
    FLastPublisherBookID.Clear;
    FPendingPublisherBookID := 0;
    tvGenres.Clear;
    tvBooksA.Clear;
    tvBooksS.Clear;
    tvBooksG.Clear;
    tvBooksSR.Clear;
    tvBooksF.Clear;
    ClearLabels(PAGE_ALL, True);

    FLoadedBookViews := [];
    FHasAppliedSearch := False;
    FSearchDeletionJustRefreshed := False;
    FFavoriteSearchPending := False;
    UpdateSearchEmptyMessage(False);
    FOnlyNewFavoriteBooks := False;
    FFavoriteDescriptor := Default(TAuthorFavoriteCollection);
    FSearchCriteria := Default(TBookSearchCriteria);
    FSearchCriteria.Deleted := Settings.HideDeletedBooks;
    FPendingAuthorBookID := 0;
    FPendingSeriesBookID := 0;

    tmrSearchA.Enabled := False;
    tmrSearchS.Enabled := False;
    SetTextNoChange(edLocateAuthor, '');
    SetTextNoChange(edLocateSeries, '');

    FLastAuthorID := MHL_INVALID_ID;
    FLastAuthorBookID.Clear;

    FLastSeriesID := MHL_INVALID_ID;
    FLastSeriesBookID.Clear;

    FLastGenreCode := '';
    FLastGenreIsContainer := False;
    FLastGenreIsTopLevelContainer := False;
    FRootGenreBooksRequested := False;
    FLastGenreBookID.Clear;
    btnShowGenreBooks.Visible := False;

    FLastGroupID := MHL_INVALID_ID;
    FLastGroupBookID.Clear;

    FCollection := nil;
  finally
    Screen.Cursor := FCursor;
  end;
end;

// Keeps the two seeded group names in step with the interface language.
// AddGroup writes rstrFavoritesGroupName and rstrToReadGroupName into
// user.dbs2 when the system database is created, so like genre names they
// keep the language that created them.
// Renames only a group still carrying a name this build shipped, in any of
// its languages. CanDelete = False marks the two seeded groups, but it does
// not stop the user renaming them -- so a group whose name matches none of
// the shipped spellings was named by the user and is left alone permanently.
// That test also identifies which of the two a group is, without depending on
// GroupID ordering.
procedure TfrmMain.SyncSystemGroupNames;

  procedure SyncOne(const AKey, AWanted: string; const ALegacy: array of string);
  var
    Renderings: TArray<string>;
    Iterator: IGroupIterator;
    GroupData: TGroupData;
    Legacy: string;
  begin
    if AWanted = '' then
      Exit;

    // Shipped spellings alone are not enough. A profile created before the
    // interface was translated holds a name no current catalog contains --
    // Russian is no longer shipped -- and would be mistaken for the user's
    // own choice and left in Russian for good.
    Renderings := ShippedRenderings(AKey);
    for Legacy in ALegacy do
      if not MatchStr(Legacy, Renderings) then
      begin
        SetLength(Renderings, Length(Renderings) + 1);
        Renderings[High(Renderings)] := Legacy;
      end;

    if Length(Renderings) = 0 then
      Exit;

    Iterator := FSystemData.GetGroupIterator;
    while Iterator.Next(GroupData) do
    begin
      if GroupData.CanDelete then
        Continue;
      if GroupData.Text = AWanted then
        Continue;
      if MatchStr(GroupData.Text, Renderings) then
      begin
        FSystemData.RenameGroup(GroupData.GroupID, AWanted);
        Break;
      end;
    end;
  end;

begin
  Assert(Assigned(FSystemData));

  SyncOne('unit_SystemDatabase_Abstract_rstrFavoritesGroupName',
    rstrFavoritesGroupName, LegacyFavoritesGroupNames);
  SyncOne('unit_SystemDatabase_Abstract_rstrToReadGroupName',
    rstrToReadGroupName, LegacyToReadGroupNames);
end;

// Keeps a collection's genre names in step with the interface language.
// Genre names are collection data: they are written into the Genres table
// when the collection is created and never revisited, so switching the
// interface language used to leave the genre tree in the old language until
// the user found the Update genres command.
// Safe to run unconditionally for the lists we ship. tools/lang/glst_translate.js
// rebuilds every translated list from the original and substitutes only the
// name, so GenreCode and FB2Code are identical across locales -- which matters
// because ReloadGenres drops Genre_List rows whose GenreCode disappeared. A
// locale swap therefore cannot orphan a book's genre links.
procedure TfrmMain.SyncGenreLanguage;
var
  Wanted: string;
  Current: string;
  SourceGenres: Variant;
begin
  Assert(Assigned(FCollection));

  // Only FB2 collections get a list chosen for them. A non-FB2 collection's
  // list is picked by hand, so second-guessing it would discard the user's
  // own choice.
  if not isFB2Collection(FCollection.CollectionCode) then
    Exit;

  SourceGenres := FCollection.GetProperty(PROP_SOURCE_GENRES);
  if not VarIsEmpty(SourceGenres) and not VarIsNull(SourceGenres) then
    if Boolean(SourceGenres) then Exit;

  Wanted := ExtractFileName(Settings.SystemFileName[sfGenresFB2]);
  Current := VarToStr(FCollection.GetProperty(PROP_GENRE_FILE));

  if SameText(Current, Wanted) then
    Exit;

  // Collections predating PROP_GENRE_FILE record nothing. When the wanted
  // list is the untranslated original there is nothing to gain from rewriting
  // Russian names with the same Russian names, so only record where they came
  // from and leave the data alone.
  if (Current = '') and SameText(Wanted, GENRES_FB2_FILENAME) then
  begin
    FCollection.SetProperty(PROP_GENRE_FILE, Wanted);
    Exit;
  end;

  FCollection.ReloadGenres(Settings.SystemFileName[sfGenresFB2]);
end;

procedure TfrmMain.InitCollection;
var
  SavedCursor: TCursor;
  CollectionType: Integer;
  EmptySearchCriteria: TBookSearchCriteria;
  Acount, Scount, GCount: integer;
  Button: TToolButton;
  FSA, FSS: string;
  SelectedNode: PVirtualNode;
  AuthorData: PAuthorData;
  SeriesData: PSeriesData;
  View: TView;

  procedure ResetLangFilter(LangComboBox: TComboBox);
  begin
    LangComboBox.Items.Clear;
    LangComboBox.Items.Add('-');
    LangComboBox.ItemIndex := 0;
  end;


begin
  FIgnoreAuthorChange := True;
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  FInvisible := True;
  try
    FSearchCriteria := EmptySearchCriteria;
    FSearchCriteria.Deleted := Settings.HideDeletedBooks;
    FHasAppliedSearch := False;
    FSearchDeletionJustRefreshed := False;

    CloseCollection;

    FLoadedBookViews := [];
    FPendingLangFilters[AuthorsView] := -1;
    FPendingLangFilters[SeriesView] := -1;
    FPendingLangFilters[GenresView] := -1;
    FPendingLangFilters[SearchView] := -1;
    FPendingLangFilters[FavoritesView] := -1;
    FPendingLangFilters[DownloadView] := -1;
    FPendingLangFilters[PublisherSeriesView] := -1;
    FPendingLangFilters[PublishersView] := -1;
    ResetLangFilter(FPublisher.Language);
    ResetLangFilter(FPublishers.Language);
    ResetLangFilter(cbLangSelectA);
    ResetLangFilter(cbLangSelectS);
    ResetLangFilter(cbLangSelectG);
    ResetLangFilter(cbLangSelectF);
    for View := Low(TView) to High(TView) do
      FViewLanguageSelected[View] := False;


    if (not LoadLastCollection)or (not FSystemData.HasCollections) then
    begin
      frmMain.Caption := 'HomeLibre';
      Screen.Cursor := SavedCursor;

      if not ShowNCWizard then
        Application.Terminate;

      DeleteFile(Settings.WorkPath + CHECK_FILE);
      Exit;
    end;

    if Assigned(FStartupData) then FCollection := FStartupData.Collection
    else FCollection := FSystemData.GetCollection(Settings.ActiveCollection);

    Assert(Assigned(FCollection));

    // Genre and seeded group names live in the databases, so they do not
    // follow a change of interface language on their own. Bring them into
    // line here, before the trees are built from them below.
    RestoreBookViewSession;
    SyncGenreLanguage;
    SyncSystemGroupNames;

    frmMain.Caption := 'HomeLibre - ' + FCollection.CollectionDisplayName;

    CollectionType := FCollection.CollectionCode;
    IsPrivate := isPrivateCollection(CollectionType);
    IsOnline := isOnlineCollection(CollectionType);
    IsLocal := isLocalCollection(CollectionType);
    if IsOnline then
    begin
      tvAuthors.TreeOptions.SelectionOptions:=tvAuthors.TreeOptions.SelectionOptions-[toMultiSelect];
      tvSeries.TreeOptions.SelectionOptions:=tvSeries.TreeOptions.SelectionOptions-[toMultiSelect];
      FPublisher.SeriesTree.TreeOptions.SelectionOptions:=FPublisher.SeriesTree.TreeOptions.SelectionOptions-[toMultiSelect];
      FPublishers.PublisherList.List.TreeOptions.SelectionOptions:=
        FPublishers.PublisherList.List.TreeOptions.SelectionOptions-[toMultiSelect];
    end
    else
    begin
      tvAuthors.TreeOptions.SelectionOptions:=tvAuthors.TreeOptions.SelectionOptions+[toMultiSelect];
      tvSeries.TreeOptions.SelectionOptions:=tvSeries.TreeOptions.SelectionOptions+[toMultiSelect];
      FPublisher.SeriesTree.TreeOptions.SelectionOptions:=FPublisher.SeriesTree.TreeOptions.SelectionOptions+[toMultiSelect];
      FPublishers.PublisherList.List.TreeOptions.SelectionOptions:=
        FPublishers.PublisherList.List.TreeOptions.SelectionOptions+[toMultiSelect];
    end;
    IsFB2 := isFB2Collection(CollectionType);
    IsNonFB2 := isNonFB2Collection(CollectionType);

    acEditConvert2FBD.Enabled := IsPrivate and not IsFB2;


    edFAnnotation.Enabled := True;
    edFAnnotation.ShowHint := True;
    edFAnnotation.Hint := 'Поиск по аннотациям, сохранённым в каталоге. INPX обычно не содержит аннотаций; текст внутри файлов здесь не просматривается.';


    tsDownload.TabVisible := IsOnline;
    acBookAdd2DownloadList.Visible := IsOnline;

    if not IsOnline and (ActiveView = DownloadView) then
      ActivateView(AuthorsView);

    CreateCollectionMenu;
    CreateScriptMenu;
    // Действия, видимость которых зависит от типа коллекции и которые доступны через тулбар, необходимо обновить вручную
    HideDeletedBooksUpdate(nil);
    ShowLocalOnlyUpdate(nil);
    ShowBookDelete(nil);

    FCollection.SetShowLocalOnly(IsOnline and Settings.ShowLocalOnly);
    SetHideDeletedMode(Settings.HideDeletedBooks, False);

    if Assigned(FStartupData) then
    begin
      Acount := FStartupData.AuthorCount;
      Scount := FStartupData.BookCount;
      GCount := FStartupData.SeriesCount;
    end
    else FCollection.GetStatistics(Acount, Scount, GCount);

    FSA := FCollection.GetProperty(PROP_LAST_AUTHOR);
    if FSA = '' then
      if Acount > 500 then FSA := 'А' else FSA := '*';

    FSS := FCollection.GetProperty(PROP_LAST_SERIES);
    if FSS = '' then
      if Scount > 500 then FSS := 'А' else FSS := '*';

    Button := GetFilterButton(FAuthorBars, Copy(FSA, 1, 1));
    if Assigned(FStartupData) and (ActiveView <> AuthorsView) then
    begin
      if Assigned(FLastLetterA) then FLastLetterA.Down := False;
      FLastLetterA := Button; Button.Down := True;
      FCollection.SetAuthorFilterType(Char.ToUpper(Button.Caption));
      FLastAuthorStr := FSA;
      Include(FStaleSelectors, AuthorsView);
    end
    else
    begin
    InternalSetAuthorFilter(Button);

    FIgnoreAuthorChange := False;
    LocateAuthor(FSA);
    SelectedNode := tvAuthors.GetFirstSelected;
    if not Assigned(SelectedNode) then
    begin
      SelectedNode := tvAuthors.FocusedNode;
      if Assigned(SelectedNode) then tvAuthors.Selected[SelectedNode] := True;
    end;
    AuthorData := nil;
    if Assigned(SelectedNode) then
      AuthorData := tvAuthors.GetNodeData(SelectedNode);
    if Assigned(AuthorData) then
    begin
      FLastAuthorID := AuthorData^.AuthorID;
      FLastAuthorStr := AuthorData^.GetFullName;
      lblAuthor.Caption := FLastAuthorStr;
    end;
    end;

    Button := GetFilterButton(FSerieBars, Copy(FSS, 1, 1));
    if Assigned(FStartupData) and (ActiveView <> SeriesView) then
    begin
      if Assigned(FLastLetterS) then FLastLetterS.Down := False;
      FLastLetterS := Button; Button.Down := True;
      FCollection.SetSeriesFilterType(Char.ToUpper(Button.Caption));
      FLastSeriesStr := FSS;
      Include(FStaleSelectors, SeriesView);
    end
    else
    begin
    InternalSetSeriesFilter(Button);
    LocateSeries(FSS);
    SelectedNode := tvSeries.GetFirstSelected;
    if not Assigned(SelectedNode) then
    begin
      SelectedNode := tvSeries.FocusedNode;
      if Assigned(SelectedNode) then tvSeries.Selected[SelectedNode] := True;
    end;
    SeriesData := nil;
    if Assigned(SelectedNode) then
      SeriesData := tvSeries.GetNodeData(SelectedNode);
    if Assigned(SeriesData) then
    begin
      FLastSeriesID := SeriesData^.SeriesID;
      FLastSeriesStr := SeriesData^.SeriesTitle;
      lblSeries.Caption := FLastSeriesStr;
    end;
    end;

    // поскольку убрали обязательный FillBooksTree, нужно принудительно чистить список книг в случе пустого списка авторов
    // в противном случае FillBooksTree вызывалъся повторно

    if tvAuthors.GetFirst = nil then tvAuthorsChange(tvAuthors, nil);
     if tvSeries.GetFirst = nil then tvAuthorsChange(tvSeries, nil);


    ReloadGenreSelector;
    FillGroupsList(tvGroups, FSystemData.GetGroupIterator, FLastGroupID);
    CreateGroupsMenu;

    if ActiveView = AuthorsView then
      miGoToAuthor.Visible := False;

    UpdateActions;
    UpdateAllEditActions;

    // Restore each language filter when its book list is first built. Building
    // all four lists here makes startup depend on the size of hidden views.
    FPendingLangFilters[AuthorsView] := FCollection.GetProperty(PROP_BOOKS_LANG_FILTER);
    FPendingLangFilters[SeriesView] := FCollection.GetProperty(PROP_SERIES_LANG_FILTER);
    FPendingLangFilters[GenresView] := FCollection.GetProperty(PROP_GENRES_LANG_FILTER);
    FPendingLangFilters[FavoritesView] := FCollection.GetProperty(PROP_GROUPS_LANG_FILTER);
    FPendingAuthorBookID := FCollection.GetProperty(PROP_LAST_AUTHOR_BOOK);
    FPendingSeriesBookID := FCollection.GetProperty(PROP_LAST_SERIES_BOOK);
    FLastPublisherSeriesID := FCollection.GetProperty(PROP_LAST_PUBLISHER_SERIES);
    FPublishers.PublisherList.PreferredKey := FCollection.GetProperty(PROP_LAST_PUBLISHER_NAME);
    FPendingPublisherBookID := FCollection.GetProperty(PROP_LAST_PUBLISHER_BOOK);
    FPendingLangFilters[PublisherSeriesView] := FCollection.GetProperty(PROP_PUBLISHER_LANG_FILTER);
    FInvisible := False;
    CheckFavoriteCollection;
  EnsureActiveBookViewLoaded;

  finally
    FInvisible := False;
    FIgnoreAuthorChange := False;
    Screen.Cursor := SavedCursor;
  end;
  UpdateAlphabets;
  QueueAlphabetRefresh;
  RefreshCollectionCompressionOffer;
end;

procedure TfrmMain.SeriesLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
var
  savedCursor: TCursor;
  WasInvisible: Boolean;
  seriesID: Integer;
  seriesTitle: string;
  node: PVirtualNode;
  bookTree: TBookTree;
  bookData: PBookRecord;
  bookKey: TBookKey;
  Button : TToolButton;
  BookCollection: IBookCollection;
  BookSeries: TBookSeries;
  SeriesItem: TBookSeriesData;
begin
  Assert(Assigned(FCollection));

  GetActiveTree(bookTree);
  node := bookTree.GetFirstSelected;
  bookData := bookTree.GetNodeData(node);
  if not Assigned(bookData) or (bookData^.nodeType <> ntBookInfo) then
    Exit;
  bookKey := bookData^.BookKey;

  seriesID := StrToIntDef(Link, NO_SERIES_ID);
  if seriesID = NO_SERIES_ID then
    Exit;

  if (ActiveView = SeriesView) and (FLastSeriesID = seriesID) and
     (bookKey.DatabaseID = FCollection.CollectionID) then Exit;
  seriesTitle := '';
  if bookData.SeriesID = seriesID then
    seriesTitle := bookData^.Series;
  if seriesTitle = '' then
  begin
    BookCollection := FSystemData.GetCollection(bookKey.DatabaseID);
    BookSeries := BookCollection.GetBookSeries(bookKey);
    for SeriesItem in BookSeries do
      if SeriesItem.SeriesID = seriesID then
      begin
        seriesTitle := SeriesItem.SeriesTitle;
        Break;
      end;
  end;
  if seriesTitle = '' then
    Exit;

  savedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    if bookKey.DatabaseID <> FCollection.CollectionID then
    begin
      Settings.ActiveCollection := bookKey.DatabaseID;
      InitCollection;
    end;

    WasInvisible := FInvisible;
    FInvisible := True;
    try
      tmrSearchS.Enabled := False;
      Button := GetFilterButton(FSerieBars, seriesTitle);
      if Assigned(Button) and ((Button <> FLastLetterS) or (SeriesView in FStaleSelectors)) then
      begin
        InternalSetSeriesFilter(Button);
        Exclude(FStaleSelectors, SeriesView);
      end;
      if not LocateSeries(seriesTitle, seriesID) then Exit;
      FLastSeriesID := seriesID;
      FLastSeriesStr := seriesTitle;
      SetTextNoChange(edLocateSeries, seriesTitle);
      FLastSeriesBookID := bookKey;
      Exclude(FLoadedBookViews, SeriesView);
      ActivateView(SeriesView);
    finally
      FInvisible := WasInvisible;
    end;
    pgControlChange(nil);

  finally
    Screen.Cursor := savedCursor;
  end;
end;

procedure TfrmMain.GenreLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
var
  savedCursor: TCursor;
  WasInvisible: Boolean;
  BookLanguage: string;
  node: PVirtualNode;
  genreData: PGenreData;
  bookTree: TBookTree;
  bookData: PBookRecord;
  bookKey: TBookKey;
begin
  Assert(Assigned(FCollection));

  GetActiveTree(bookTree);
  if not Assigned(bookTree) then Exit;
  node := bookTree.FocusedNode;
  if not Assigned(node) then node := bookTree.GetFirstSelected;
  bookData := bookTree.GetNodeData(node);
  if not Assigned(bookData) or (bookData^.nodeType <> ntBookInfo) then
    Exit;
  bookKey := bookData^.BookKey;
  BookLanguage := bookData^.Lang;

  if (ActiveView = GenresView) and (FLastGenreCode = Link) and
     (bookKey.DatabaseID = FCollection.CollectionID) then Exit;
  savedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    if bookKey.DatabaseID <> FCollection.CollectionID then
    begin
      Settings.ActiveCollection := bookKey.DatabaseID;
      InitCollection;
    end;

    WasInvisible := FInvisible;
    FInvisible := True;
    try
      if GenresView in FStaleSelectors then
      begin
        ReloadGenreSelector;
        Exclude(FStaleSelectors, GenresView);
      end;
      node := tvGenres.GetFirst;
      while Assigned(node) and (PGenreData(tvGenres.GetNodeData(node))^.GenreCode <> Link) do
        node := tvGenres.GetNext(node);
      if not Assigned(node) then Exit;

      genreData := tvGenres.GetNodeData(node);
      tvGenres.BeginSynch;
      try
        tvGenres.ClearSelection;
        tvGenres.FullyVisible[node] := True;
        tvGenres.Selected[node] := True;
        tvGenres.ScrollIntoView(node, True);
      finally
        tvGenres.EndSynch;
      end;
      lblGenreTitle.Caption := genreData^.GenreAlias;
      FLastGenreCode := Link;
      FLastGenreIsContainer := genreData^.HasSubgenres or (node^.ChildCount > 0);
      FLastGenreIsTopLevelContainer := (genreData^.ParentCode = '0') and FLastGenreIsContainer;
      // A link from a book explicitly opens the list, including a root genre.
      FRootGenreBooksRequested := FLastGenreIsTopLevelContainer;

      if (cbLangSelectG.ItemIndex > 0) and not SameText(cbLangSelectG.Text, BookLanguage) then
        cbLangSelectG.ItemIndex := 0;
      FLastGenreBookID := bookKey;
      Exclude(FLoadedBookViews, GenresView);
      ActivateView(GenresView);
    finally
      FInvisible := WasInvisible;
    end;
    FGenreBookLinkLanguage := BookLanguage;
    FGenreBookLinkActive := True;
    try
      pgControlChange(nil);
    finally
      FGenreBookLinkActive := False;
      FGenreBookLinkLanguage := '';
    end;
  finally
    Screen.Cursor := savedCursor;
  end;
end;

procedure TfrmMain.AuthorLinkClicked(Sender: TObject; const Link: string; LinkType: TSysLinkType);
var
  node: PVirtualNode;
  bookTree: TBookTree;
  bookData: PBookRecord;
  bookKey: TBookKey;
  authorData: TAuthorData;
  authorID: Integer;
  authorFullName: string;
begin
  GetActiveTree(bookTree);
  node := bookTree.GetFirstSelected;
  bookData := bookTree.GetNodeData(node);
  if not Assigned(bookData) or (bookData^.nodeType <> ntBookInfo) then
    Exit;
  bookKey := bookData^.BookKey;

  authorID := StrToInt(Link);
  authorFullName := '';
  for authorData in bookData.Authors do
  begin
    if authorData.AuthorID = authorID then
      authorFullName := authorData.GetFullName;
  end;

  if authorFullName <> '' then
    LocateAuthorAndBook(authorFullName, bookKey, authorID);
end;

procedure TfrmMain.CreateCollectionMenu;
var
  SubItem: TMenuItem;
  ActiveCollectionID: Integer;
  CollectionInfoIterator: ICollectionInfoIterator;
  CollectionInfo: TCollectionInfo;

  function GetCollectionTypeImageIndex(const CollectionType: COLLECTION_TYPE): Integer;
  begin
    case CollectionType of
      CT_PRIVATE_FB: Result := 18;
      CT_PRIVATE_NONFB: Result := 8;
      CT_EXTERNAL_LOCAL_FB: Result := 14;
      CT_EXTERNAL_LOCAL_NONFB: Result := 8;
      CT_EXTERNAL_ONLINE_FB: Result := 4;
      CT_EXTERNAL_ONLINE_NONFB: Result := 8;
    else
      Result := 8;
    end;
  end;

begin
  Assert(Assigned(FCollection));
  ActiveCollectionID := FCollection.CollectionID;

  miCollSelect.Clear;
  miCopyToCollection.Clear;
  pmCollection.Items.Clear;

  CollectionInfoIterator := FSystemData.GetCollectionInfoIterator;
  while CollectionInfoIterator.Next(CollectionInfo) do
  begin
    if ActiveCollectionID <> CollectionInfo.ID then
    begin
      SubItem := TMenuItem.Create(miCollSelect);
      SubItem.Caption := CollectionInfo.DisplayName;
      SubItem.Tag := CollectionInfo.ID;
      SubItem.OnClick := miActiveCollectionClick;
      SubItem.ImageIndex := GetCollectionTypeImageIndex(CollectionInfo.CollectionType);
      miCollSelect.Add(SubItem);

      SubItem := TMenuItem.Create(pmCollection);
      SubItem.Caption := CollectionInfo.DisplayName;
      SubItem.Tag := CollectionInfo.ID;
      SubItem.OnClick := miActiveCollectionClick;
      SubItem.ImageIndex := GetCollectionTypeImageIndex(CollectionInfo.CollectionType);
      pmCollection.Items.Add(SubItem);

      if
        isPrivateCollection(CollectionInfo.CollectionType) and
        isFB2Collection(CollectionInfo.CollectionType) and
        IsFB2
      then
      begin
        SubItem := TMenuItem.Create(miCopyToCollection);
        SubItem.Caption := CollectionInfo.DisplayName;
        SubItem.Tag := CollectionInfo.ID;
        SubItem.OnClick := CopyToCollectionClick;
        SubItem.ImageIndex := GetCollectionTypeImageIndex(CollectionInfo.CollectionType);

        miCopyToCollection.Add(SubItem);
      end;
    end;
  end;

  if pmCollection.Items.Count > 0 then
  begin
    SubItem := TMenuItem.Create(pmCollection);
    SubItem.Caption := '-';
    pmCollection.Items.Add(SubItem);
  end;

  SubItem := TMenuItem.Create(pmCollection);
  SubItem.Caption := rsrtNewCollectin;
  SubItem.Action := acCollectionNew;
  SubItem.ImageIndex := 1;
  pmCollection.Items.Add(SubItem);

  miCopyToCollection.Visible := miCopyToCollection.Count > 0;
  miCollSelect.Visible := miCollSelect.Count > 0;
end;

procedure TfrmMain.CreateLanguageMenu;
const
  LANGUAGE_GROUP_INDEX = 9;
var
  Separator, Container, Item: TMenuItem;
  I: Integer;
begin
  FLocales := AvailableLocales;

  // One locale is not a choice: with only Ukrainian available the submenu
  // would offer nothing but the language already in use, so build nothing at
  // all -- no separator, no container, no trace in the View menu.
  if Length(FLocales) < 2 then
    Exit;

  Separator := TMenuItem.Create(miView);
  Separator.Caption := '-';
  miView.Add(Separator);

  Container := TMenuItem.Create(miView);
  Container.Caption := rstrInterfaceLanguage;
  miView.Add(Container);

  for I := 0 to High(FLocales) do
  begin
    Item := TMenuItem.Create(Container);
    // The language's own name, never translated: these are not catalog
    // sources, so the walker misses them and each stays in its own script.
    Item.Caption := FLocales[I].Name;
    Item.RadioItem := True;
    Item.GroupIndex := LANGUAGE_GROUP_INDEX;
    Item.Tag := I;
    Item.OnClick := LanguageItemClick;
    Item.Checked := SameText(FLocales[I].Code, Settings.Locale);
    Container.Add(Item);
  end;
end;

procedure TfrmMain.LanguageItemClick(Sender: TObject);
var
  Index: Integer;
  Code: string;
begin
  Index := TMenuItem(Sender).Tag;
  if (Index < 0) or (Index > High(FLocales)) then
    Exit;

  Code := FLocales[Index].Code;
  if SameText(Code, Settings.Locale) then
    Exit; // clicking the ticked item is not a change

  Settings.Locale := Code;
  // Written now rather than at shutdown: the property is a plain field, and
  // the choice should survive even if the process never exits cleanly.
  Settings.SaveSettings;

  TMenuItem(Sender).Checked := True;
  MHLShowInfo(rstrLanguageChangeOnRestart);
end;

procedure TfrmMain.CreateGroupsMenu;
var
  Item, ItemP: TMenuItem;
  GroupIterator: IGroupIterator;
  Group: TGroupData;
begin
  pmGroups.Items.Clear;
  miAddToGroup.Clear;
  pmiGroups.Clear;

  GroupIterator := FSystemData.GetGroupIterator;
  while GroupIterator.Next(Group) do
  begin
    if Group.GroupID <> FAVORITES_GROUP_ID then
    begin
      Item := TMenuItem.Create(pmGroups);
      Item.Caption := Group.Text;
      Item.Tag := Group.GroupID;
      Item.OnClick := GroupMenuItemClick;
      pmGroups.Items.Add(Item);

      ItemP := TMenuItem.Create(pmMain);
      ItemP.Caption := Group.Text;
      ItemP.Tag := Group.GroupID;
      ItemP.OnClick := GroupMenuItemClick;
      pmiGroups.Add(ItemP);

      ItemP := TMenuItem.Create(pmMain);
      ItemP.Caption := Group.Text;
      ItemP.Tag := Group.GroupID;
      ItemP.OnClick := GroupMenuItemClick;
      miAddToGroup.Add(ItemP);
    end;
  end;
  pmiGroups.Visible:=(ActiveView<>FavoritesView) and (pmiGroups.Count>0);
  miAddToGroup.Visible:=pmiGroups.Visible;
  if pmiGroups.Visible then BtnFav_add.DropdownMenu:=pmGroups
  else BtnFav_add.DropdownMenu:=nil;
end;

procedure TfrmMain.CreateScriptMenu;
var Item, ItemP, ItemM: TMenuItem;
begin
  CreateExternalToolsMenu;
  pmScripts.Items.Clear; pmiScripts.Clear; mmiScripts.Clear;
  pmMain.OnPopup:=BookMenuPopup; pmScripts.OnPopup:=UpdateConversionMenu;
  miBook.OnClick:=UpdateConversionMenu;
  acBookDelete.OnUpdate:=ShowBookDelete;
  pmiScripts.Caption:='Свои сценарии'; mmiScripts.Caption:=pmiScripts.Caption;
  Item:=TMenuItem.Create(pmScripts); Item.Caption:='Сохранить как…';
  Item.Tag:=0; Item.OnClick:=SendToDeviceExecute; pmScripts.Items.Add(Item);
  Item:=TMenuItem.Create(pmScripts); Item.Caption:='В папку синхронизации…';
  Item.Tag:=795; Item.OnClick:=SendToDeviceExecute; pmScripts.Items.Add(Item);
  for var I:=0 to Settings.Scripts.Count-1 do
  begin
    if Settings.Scripts[I].Standalone then Continue;
    Item:=TMenuItem.Create(pmScripts); Item.Caption:=Settings.Scripts[I].Title;
    Item.Tag:=901+I; Item.OnClick:=SendToDeviceExecute; Item.ImageIndex:=7; pmScripts.Items.Add(Item);
    ItemP:=TMenuItem.Create(pmiScripts); ItemP.Caption:=Item.Caption;
    ItemP.Tag:=Item.Tag; ItemP.OnClick:=SendToDeviceExecute; pmiScripts.Add(ItemP);
    ItemM:=TMenuItem.Create(MainMenu); ItemM.Caption:=Item.Caption;
    ItemM.Tag:=Item.Tag; ItemM.OnClick:=SendToDeviceExecute; mmiScripts.Add(ItemM);
  end;
  pmiScripts.Visible:=pmiScripts.Count>0; mmiScripts.Visible:=mmiScripts.Count>0;
end;

procedure TfrmMain.CreateExternalToolsMenu;
var Item: TMenuItem; Count: Integer;
begin
  if not Assigned(FExternalToolsMenu) then
  begin
    FExternalToolsMenu := TPopupMenu.Create(Self); FExternalToolsMenu.Name := 'pmExternalTools';
    FExternalToolsItem := TMenuItem.Create(Self); FExternalToolsItem.Name := 'miExternalTools';
    FExternalToolsItem.Caption := 'Внешние инструменты'; miTools.Add(FExternalToolsItem);
    FExternalToolsButton := TToolButton.Create(Self); FExternalToolsButton.Name := 'btnExternalTools';
    FExternalToolsButton.Parent := tlbrMain; FExternalToolsButton.Style := tbsDropDown;
    FExternalToolsButton.ImageIndex := tbtnSettings.ImageIndex;
    FExternalToolsButton.Caption := 'Скрипты'; FExternalToolsButton.ShowHint := True;
    FExternalToolsButton.Hint := 'Внешние инструменты: свои скрипты и программы';
    FExternalToolsButton.DropdownMenu := FExternalToolsMenu; FExternalToolsButton.OnClick := ExternalToolClick;
  end;
  FExternalToolsMenu.Items.Clear; FExternalToolsItem.Clear; Count := 0;
  for var I := 0 to Settings.Scripts.Count - 1 do
    if Settings.Scripts[I].Standalone then
    begin
      Inc(Count);
      Item := TMenuItem.Create(FExternalToolsMenu); Item.Caption := Settings.Scripts[I].Title;
      Item.Tag := I; Item.OnClick := ExternalToolClick; FExternalToolsMenu.Items.Add(Item);
      Item := TMenuItem.Create(FExternalToolsItem); Item.Caption := Settings.Scripts[I].Title;
      Item.Tag := I; Item.OnClick := ExternalToolClick; FExternalToolsItem.Add(Item);
    end;
  Item := TMenuItem.Create(FExternalToolsItem); Item.Name := 'miExternalToolsSetup';
  Item.Caption := 'Настроить скрипты…'; Item.OnClick := ChangeSettingsExecute; FExternalToolsItem.Add(Item);
  FExternalToolsButton.Visible := Count > 0;
end;

procedure TfrmMain.ExternalToolClick(Sender: TObject);
var Point: TPoint; Index: Integer;
begin
  if Sender = FExternalToolsButton then
  begin
    Point.X := 0; Point.Y := FExternalToolsButton.Height;
    Point := FExternalToolsButton.ClientToScreen(Point);
    FExternalToolsMenu.Popup(Point.X, Point.Y); Exit;
  end;
  Index := (Sender as TComponent).Tag;
  if (Index < 0) or (Index >= Settings.Scripts.Count) or not Settings.Scripts[Index].Standalone then Exit;
  Settings.Scripts[Index].Run;
end;

procedure TfrmMain.UpdateConversionMenu(Sender: TObject);
var Tree: TBookTree; Book: PBookRecord; SourceType: string; HasBook: Boolean;
  procedure UpdateItems(Parent: TMenuItem; HideEmptyParent: Boolean);
  var Item:TMenuItem; Visible: TArray<Boolean>; HasVisibleItem:Boolean; Separator:Integer;
  begin
    SetLength(Visible,Parent.Count);
    HasVisibleItem:=False; Separator:=-1;
    for var I:=0 to Parent.Count-1 do
    begin
      Item:=Parent.Items[I];
      if Item.Caption='-' then
      begin
        if HasVisibleItem and (Separator<0) then Separator:=I;
        Continue;
      end;
      if (Item.Tag>=850) and (Item.Tag<=856) then
      begin
        case Item.Tag of
          850,854: Visible[I]:=HasBook;
        else Visible[I]:=SourceType='fb2'; end;
      end
      else Visible[I]:=Item.Visible;
      if not Visible[I] then Continue;
      if Separator>=0 then Visible[Separator]:=True;
      Separator:=-1;
      HasVisibleItem:=True;
    end;
    // Do not toggle a trailing separator or rebuild a stable native menu.
    for var I:=0 to High(Visible) do
      if Parent.Items[I].Visible<>Visible[I] then Parent.Items[I].Visible:=Visible[I];
    if HideEmptyParent and (Parent.Visible<>HasVisibleItem) then Parent.Visible:=HasVisibleItem;
  end;
begin
  SourceType:=''; HasBook:=False;
  if Assigned(FCollection) and (ActiveView in [AuthorsView,SeriesView,PublisherSeriesView,PublishersView,GenresView,SearchView,FavoritesView]) then
  begin
    GetActiveTree(Tree);
    if Assigned(Tree) then
    begin
      // Inspect the selected row only: opening a menu never scans the library
      // or starts extraction. The export worker validates every queued input.
      Book:=Tree.GetNodeData(Tree.GetFirstSelected);
      if Assigned(Book) and (Book^.NodeType=ntBookInfo) then
      begin
        HasBook:=True;
        // The original suffix controls the optional FB2-only scripts, while
        // built-in conversion validates actual content in its background job.
        SourceType:=LowerCase(Book^.FileExt).TrimLeft(['.']);
      end;
    end;
  end;
  UpdateItems(pmiScripts,True); UpdateItems(mmiScripts,True); UpdateItems(pmScripts.Items,False);
end;

function TfrmMain.ShowNCWizard(const PreparedIndex: string): Boolean;
var
  frmNCWizard: TNewCollectionWizard;
  WizardResult, CreatedCollectionID: Integer;
  MetadataRequested, MetadataChanged, WasBusy: Boolean;
  CreatedCollectionInfo: TCollectionInfo;
  Required: string;
begin
  Result := False;
  frmNCWizard := TNewCollectionWizard.Create(Application);
  try
    if (PreparedIndex<>'') and not frmNCWizard.UsePreparedIndex(PreparedIndex) then Exit;
    WizardResult := frmNCWizard.ShowModal;
    CreatedCollectionID := frmNCWizard.NewCollectionID;
    MetadataRequested := frmNCWizard.RequestedMetadataFill;
    if frmNCWizard.CommittedChanges and (CreatedCollectionID > 0) and
      (FSystemData.FindFirstExistingCollectionID(CreatedCollectionID) = CreatedCollectionID) then
      NotifyFavoriteCatalogChanged(TArray<Integer>.Create(CreatedCollectionID));
    if (WizardResult = mrOk) and frmNCWizard.OperationSucceeded and
      (CreatedCollectionID > 0) and
      (FSystemData.FindFirstExistingCollectionID(CreatedCollectionID) = CreatedCollectionID) then
    begin
      Settings.ActiveCollection := CreatedCollectionID;
      InitCollection;
      Result := True;
      if frmNCWizard.RequestedFileImport then
        SelectFilesForCollectionImport(CreatedCollectionID);

      // Finish actions use the same commands as the active collection.
      if MetadataRequested and frmNCWizard.CommittedChanges and
        (FSystemData.FindFirstExistingCollectionID(CreatedCollectionID) = CreatedCollectionID) then
      begin
        CreatedCollectionInfo := FSystemData.GetCollectionInfo(CreatedCollectionID);
        if (CreatedCollectionInfo.ID = CreatedCollectionID) and
          not isOnlineCollection(CreatedCollectionInfo.CollectionType) and
          (Trim(CreatedCollectionInfo.RootFolder) <> '') and DirectoryExists(CreatedCollectionInfo.RootFolder) then
        begin
          MetadataChanged := False; WasBusy := FFormBusy; FFormBusy := True;
          Required:='';
          try MetadataChanged := FillMissingBookMetadata(Self, CreatedCollectionID,Required);
          finally
            FFormBusy := WasBusy;
            if MetadataChanged then RefreshBookMetadataViews(CreatedCollectionID);
          end;
          if Required<>'' then RequestOptionalComponent(Required);
        end;
      end;
    end
    else
      Result := False;
  finally
    frmNCWizard.Free;
  end;
end;

procedure TfrmMain.ShowNewCollectionWizard(Sender: TObject);
begin
  ShowNCWizard;
end;

procedure TfrmMain.ImportSqlCatalogueClick(Sender: TObject);
const
  DownloadAction = 100;
  LocalAction = 101;
  FlibustaSource = 110;
  LibrusecSource = 111;
  SqlCatalogueNote = 'Онлайн-каталог из SQL-дампов';
var
  Choice: TTaskDialog; Button: TTaskDialogButtonItem; Radio: TTaskDialogRadioButtonItem;
  Picker: TFileOpenDialog; FromDisk, UpdateExisting, Updated, Committed, OpenUpdatedBooks: Boolean;
  Source, URL, Folder, Version, WorkDir, IndexFile: string;
  ActiveID: Integer; Id: TGUID;
begin
  if CompressionBlocksCatalogChange then Exit;
  if FFormBusy or FStartupLoading or FBookListLoading then Exit;
  if not FileExists(TPath.Combine(Settings.AppPath,FormatComponentFile('BookProcessing'))) or
     not FileExists(TPath.Combine(Settings.AppPath,SQL_CATALOGUE_WORKER)) or
     not FileExists(TPath.Combine(Settings.AppPath,SQL_DUMP_PARSER)) then
  begin
    EnsureProgramUpdateForm;
    FProgramUpdateForm.RequestComponents(TArray<string>.Create('BookProcessing'),
      'Для создания онлайн-каталога из SQL-дампов нужен модуль подготовки книг.'+sLineBreak+
      'После установки снова откроется выбор источника каталога.',True,
      function: string begin Result:=SQL_CATALOGUE_RESUME_SWITCH; end);
    Exit;
  end;

  Choice:=TTaskDialog.Create(Self);
  try
    Choice.Caption:='Импорт SQL-дампов';
    Choice.Title:='Откуда взять онлайн-каталог?';
    Choice.Text:='Из дампов импортируются сведения о книгах. Сами книги скачиваются при открытии.'+
      sLineBreak+'Доступ к скачиванию зависит от сайта. Либрусек может потребовать вход.';
    Choice.CommonButtons:=[tcbCancel];
    Choice.Flags:=[tfUseCommandLinks,tfAllowDialogCancellation];
    Radio:=TTaskDialogRadioButtonItem(Choice.RadioButtons.Add);
    Radio.Caption:='Флибуста'; Radio.ModalResult:=FlibustaSource; Radio.Default:=True;
    Radio:=TTaskDialogRadioButtonItem(Choice.RadioButtons.Add);
    Radio.Caption:='Либрусек'; Radio.ModalResult:=LibrusecSource;
    Button:=TTaskDialogButtonItem(Choice.Buttons.Add);
    Button.Caption:='Скачать дампы с сайта'; Button.ModalResult:=DownloadAction; Button.Default:=True;
    Button:=TTaskDialogButtonItem(Choice.Buttons.Add);
    Button.Caption:='Выбрать папку с дампами'; Button.ModalResult:=LocalAction;
    if not Choice.Execute(Handle) or not Assigned(Choice.RadioButton) or
      not (Choice.ModalResult in [DownloadAction,LocalAction]) then Exit;
    FromDisk:=Choice.ModalResult=LocalAction;
    if Choice.RadioButton.ModalResult=FlibustaSource then
    begin Source:='flibusta'; URL:='https://flibusta.is/'; end
    else
    begin Source:='librusec'; URL:='https://lib.rus.ec/'; end;
  finally Choice.Free; end;

  Folder:=''; Version:='';
  if FromDisk then
  begin
    Picker:=TFileOpenDialog.Create(Self);
    try
      Picker.Title:='Папка с полным комплектом SQL-дампов';
      Picker.Options:=[fdoPickFolders,fdoForceFileSystem,fdoPathMustExist];
      if not Picker.Execute(Handle) then Exit;
      Folder:=Picker.FileName;
    finally Picker.Free; end;
    Version:=FormatDateTime('yyyymmdd',Date);
    if not InputQuery('Дата SQL-дампов','Дата комплекта (ГГГГММДД)',Version) then Exit;
  end;

  ActiveID:=0;
  UpdateExisting:=Assigned(FCollection) and isOnlineCollection(FCollection.CollectionCode) and
    SameText(VarToStr(FCollection.GetProperty(PROP_URL)),URL) and
    SameText(VarToStr(FCollection.GetProperty(PROP_NOTES)),SqlCatalogueNote);
  if UpdateExisting then
  begin
    ActiveID:=FCollection.CollectionID;
    if MessageDlg('Обновить текущий онлайн-каталог «'+
      VarToStr(FCollection.GetProperty(PROP_DISPLAYNAME))+'» из дампов?',
      mtConfirmation,[mbYes,mbNo],0)<>mrYes then Exit;
  end;

  FFormBusy:=True;
  WorkDir:='';
  try
    try
      CreateGUID(Id);
      WorkDir:=TPath.Combine(Settings.TempPath,'homelibre-sql-'+GUIDToString(Id));
      if not CreateDirectory(PChar(WorkDir),nil) then
      begin
        WorkDir:='';
        RaiseLastOSError;
      end;
      IndexFile:=TPath.Combine(WorkDir,Source+'.inpx');
      if not PrepareSqlCatalogue(Source,Folder,Version.Trim,IndexFile) then Exit;
      if not UpdateExisting then ShowNCWizard(IndexFile)
      else
      begin
        if Assigned(FOPDSForm) then FOPDSForm.StopServer;
        UpdatePositions;
        Updated:=ApplyPreparedCollectionUpdate(ActiveID,IndexFile,Settings.SystemFileName[sfUpdateLog],
          True,Committed,OpenUpdatedBooks);
        if Committed then NotifyFavoriteCatalogChanged(TArray<Integer>.Create(ActiveID));
        if Updated or Committed then InitCollection;
        if OpenUpdatedBooks then ShowUpdatedBooks(ActiveID);
      end;
    except
      on E:Exception do
      begin
        LogDiagnosticError('sql-catalogue',E);
        MessageDlg('Не удалось импортировать SQL-дампы.'+sLineBreak+E.Message,mtError,[mbOK],0);
      end;
    end;
  finally
    FFormBusy:=False;
    if WorkDir<>'' then
      try TDirectory.Delete(WorkDir,True);
      except on E:Exception do LogDiagnosticError('sql-catalogue-cleanup',E); end;
  end;
end;

procedure TfrmMain.SetFormState;
var WasUpdating, WasSettingHeight: Boolean;
begin
  // Restoring bounds and showing the form can each resize the whole window.
  // Measure our dependent layouts once, after VCL has settled the final size.
  WasUpdating := FUpdatingSearchLayout;
  WasSettingHeight := FInSetInfoPanelHeight;
  FUpdatingSearchLayout := True;
  FInSetInfoPanelHeight := True;
  try
    WindowState := TWindowState(Settings.WindowState);
    if WindowState = wsNormal then
      SetBounds(Settings.FormLeft,Settings.FormTop,Settings.FormWidth,Settings.FormHeight);
    Visible := True;
    if WindowState = wsMinimized then WindowState := wsNormal;
  finally
    FInSetInfoPanelHeight := WasSettingHeight;
    FUpdatingSearchLayout := WasUpdating;
  end;
  if not WasUpdating then
  begin
    UpdateThemeToolbar;
    UpdateSearchBookLayout;
    UpdateWindowsThemeOfferLayout;
    LayoutCollectionCompressionOffer(nil);
    BookViewResize(nil);
  end;
  tmrCheckUpdates.Enabled := True;
end;

procedure TfrmMain.btnSwitchTreeModeClick(Sender: TObject);
var
  SavedCursor: TCursor;
  Page: Integer;
  FilterValue: TFilterValue;
begin
  if ActiveView in [PublisherSeriesView, PublishersView, DownloadView] then Exit;
  Assert(Assigned(FCollection));
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    SaveColumns;

    Page := Ord(ActiveView);

    if Settings.TreeModes[Page] = tmFlat then
      Settings.TreeModes[Page] := tmTree
    else
      Settings.TreeModes[Page] := tmFlat;

    btnSwitchTreeMode.ImageIndex := TreeIcons[Ord(Settings.TreeModes[Page])];
    btnSwitchTreeMode.Hint := TreeHints[Ord(Settings.TreeModes[Page])];

    SetColumns;

    case Page of
      0:
      begin
        FillCurrentAuthorBooks; // авторы
      end;

      1:
      begin
        FilterValue := SeriesBookFilter;
        FillBooksTree(tvBooksS, cbLangSelectS,
        function: IBookIterator begin Result := FCollection.GetBookIterator(bmBySeries, False, @FilterValue); end, False, False, @FLastSeriesBookID); // серии
      end;

      2:
      begin
        FillCurrentGenreBooks; // жанры
      end;

      3: ReloadAppliedSearch; // поиск только по последнему применённому условию

      4: FillBooksTree(tvBooksF, cbLangSelectF,
        function: IBookIterator begin Result := FSystemData.GetBookIterator(FLastGroupID); end, True, True, @FLastGroupBookID);  // избранное
    end;

    SetHeaderPopUp;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.ClearLabels(Tag: Integer; Full: Boolean);
begin
  case Tag of
    PAGE_AUTHORS:
      begin
        ipnlAuthors.Clear;
        if Full then
        begin
          lblAuthor.Caption := '...';
          lblBooksTotalA.Caption := '(0)';
        end;
      end;

    PAGE_SERIES:
      begin
        ipnlSeries.Clear;
        if Full then
        begin
          lblSeries.Caption := '...';
          lblBooksTotalS.Caption := '(0)';
        end;
      end;

    PAGE_GENRES:
      begin
        ipnlGenres.Clear;
        if Full then
        begin
          lblGenreTitle.Caption := '...';
          lblBooksTotalG.Caption := '(0)';
        end;
      end;

    PAGE_FAVORITES:
      begin
        ipnlFavorites.Clear;
        if Full then
        begin
          lblGroups.Caption := '...';
          lblBooksTotalF.Caption := '(0)';
        end;
      end;

    PAGE_SEARCH:
      begin
        ipnlSearch.Clear;
        if Full then
          lblTotalBooksFL.Caption := '(0)';
      end;

    PAGE_PUBLISHER_SERIES:
      begin
        FPublisher.Info.Clear;
        FPublisher.Total.Caption := '';
        if Full then FPublisher.Title.Caption := '';
      end;
    PAGE_PUBLISHERS:
      begin
        FPublishers.Info.Clear;
        FPublishers.Total.Caption := '';
        if Full then FPublishers.Title.Caption := '';
      end;
    PAGE_ALL:
      begin
        ClearLabels(PAGE_PUBLISHERS, Full);
        ClearLabels(PAGE_AUTHORS, Full);
        ClearLabels(PAGE_SERIES, Full);
        ClearLabels(PAGE_PUBLISHER_SERIES, Full);
        ClearLabels(PAGE_GENRES, Full);
        ClearLabels(PAGE_FAVORITES, Full);
        ClearLabels(PAGE_SEARCH, Full);
      end;
  end;
end;

procedure TfrmMain.FillAllBooksTree;
begin
  Assert(Assigned(FCollection));
  FLoadedBookViews := FLoadedBookViews -
    [AuthorsView, SeriesView, GenresView, FavoritesView, PublisherSeriesView];
  FPublisherListLoaded := False;
  InvalidatePublishers;
  EnsureActiveBookViewLoaded;
end;

function TfrmMain.CheckLibUpdates(Auto: Boolean): Boolean;
var
  i: Integer;
  UpdatesInfo: TUpdateInfoList;
  CollectionInfoIterator: ICollectionInfoIterator;
  CollectionInfo: TCollectionInfo;
  VersionDetails: string;
begin
  if not Auto then
    ShowPopup(rstrCheckingUpdates);

  Result := False;
  VersionDetails := '';

  UpdatesInfo := Settings.Updates;
  UpdatesInfo.URL := Settings.UpdateURL;

  // Local update packages can still be checked without a network server.
  UpdatesInfo.UpdateExternalVersions;

  CollectionInfoIterator := FSystemData.GetCollectionInfoIterator;
  while CollectionInfoIterator.Next(CollectionInfo) do
  begin
    for i := 0 to UpdatesInfo.Count - 1 do
      if (UpdatesInfo[i].Code=CollectionInfo.CollectionType) and
        (UpdatesInfo[i].Name=CollectionInfo.DisplayName) then
      begin
        if IsPackedCollectionCatalog(CollectionInfo.DBFileName) then Break;
        UpdatesInfo[i].CheckCodes(CollectionInfo.DisplayName,CollectionInfo.CollectionType,CollectionInfo.ID);
        if UpdatesInfo[i].ExternalVersion > 0 then
          VersionDetails := VersionDetails +
            Format(rstrVersionInfo, [CollectionInfo.DisplayName,
              UpdatesInfo[i].ExternalVersion, CollectionInfo.DataVersion]) + CRLF;

        if UpdatesInfo[i].CheckVersion(Settings.UpdatePath, CollectionInfo.DataVersion) then
        begin
          Result := True;
          Break;
        end;
      end;
  end;

  if not Auto then
  begin
    HidePopup;
    if not Result then
    begin
      if UpdatesInfo.ConnectionError then
        MHLShowWarning(Format(rstrUpdateConnectionError, [UpdatesInfo.URL]))
      else if VersionDetails <> '' then
        MHLShowInfo(rstrNoUpdatesAvailable + CRLF + CRLF + VersionDetails)
      else
        MHLShowInfo(rstrNoUpdatesAvailable);
    end;
  end;
end;

procedure TfrmMain.EnsureProgramUpdateForm;
begin
  if Assigned(FProgramUpdateForm) then Exit;
  LogDiagnosticTrace('program-update-window','creating');
  FProgramUpdateForm := TfrmProgramUpdate.Create(Self);
  FProgramUpdateForm.OnRestart := RestartForProgramUpdate;
  FProgramUpdateForm.OnCheck := CheckUpdatesExecute;
  LogDiagnosticTrace('program-update-window','created');
end;

procedure TfrmMain.RequestOptionalComponent(const ID, ReasonOverride: string);
var Reason: string;
begin
  if (csDestroying in ComponentState) or Application.Terminated then Exit;
  if ReasonOverride<>'' then Reason:=ReasonOverride
  else if ID='HomeLibReader' then Reason:='HomeLibre Reader — отдельная лёгкая читалка с темами, разворотами, закладками и заметками. '+
    'FB2, EPUB и текст доступны сразу; модули для других форматов предлагаются при открытии книги. После установки выбранная книга откроется автоматически.'
  else if ID='BookConverter' then Reason:='Для подготовки и конвертации этой книги нужен модуль обработки форматов.'
  else if (ID='BookProcessing') or (ID='ImageProcessing') or (ID='Kindle') or
    (ID='LegacyBooks') or (ID='LegacyOffice') or (ID='XPS') then Reason:=ComponentPurpose(ID)
  else if ID='PDFium' then Reason:='Для чтения PDF нужен модуль PDFium.'
  else if ID='JPEG XL' then Reason:='Для восстановления иллюстраций этой книги нужен декодер JPEG XL.'
  else if ID='WebP' then Reason:='Для иллюстраций этой книги нужен декодер WebP.'
  else if ID='DjVuLibre' then Reason:='Для чтения DjVu нужна библиотека DjVuLibre.'
  else if ID='DocSharp' then Reason:='Для чтения старого офисного формата нужна библиотека DocSharp.'
  else if ID='7-Zip' then Reason:='Для чтения этого сжатого архива нужен 7-Zip. Обычные ZIP и FB2 работают без него.'
  else if ID='MHLMcpServer' then Reason:='Установить модуль подключения AI-ассистента? После установки откройте «Инструменты → Подключить AI-ассистента…», чтобы скопировать настройки.'
  else if ID='OPDSTls' then Reason:='После установки снова откройте каталог OPDS и выберите «HTTPS с сертификатом».'
  else Reason:='Внешнюю читалку '+ID+' можно установить отдельно.';
  EnsureProgramUpdateForm; FProgramUpdateForm.RequestComponent(ID,Reason,True);
end;

procedure TfrmMain.MCPSetupExecute(Sender: TObject);
var Dialog: TfrmMCPSetup;
begin
  if ComponentNeedsRepair(Settings.AppPath,'MHLMcpServer') then
  begin RequestOptionalComponent('MHLMcpServer'); Exit; end;
  Dialog:=TfrmMCPSetup.CreateForProfile(Self,Settings.AppPath+'MHLMcpServer.exe',Settings.SystemFileName[sfSystemDB]);
  try Dialog.ShowModal; finally Dialog.Free; end;
end;

procedure TfrmMain.CheckUpdatesExecute(Sender: TObject);
begin
  LogDiagnosticTrace('program-update-request',Format('manual=%s; check-active=%s',
    [BoolToStr(Assigned(Sender),True),BoolToStr(Assigned(FProgramUpdateThread),True)]));
  EnsureProgramUpdateForm;
  if Assigned(Sender) then
  begin
    FAutoCheck := False;
    FProgramUpdateForm.ShowFullWindow;
    LogDiagnosticTrace('program-update-window','presented');
  end;
  if Assigned(FProgramUpdateThread) then
    Exit;
  FProgramUpdateForm.PrepareApplicationCheck(FAutoCheck,
    procedure(Automatic: Boolean)
    begin
      if not FProgramUpdateForm.StartCheckCycle(Automatic) then Exit;
      FProgramUpdateForm.CheckComponents(Automatic);
      Settings.ProgramUpdateLastCheckUTC:=TTimeZone.Local.ToUniversalTime(Now);
      try Settings.SaveProgramUpdateCheckTime;
      except on E:Exception do LogDiagnosticError('program-update-time',E); end;
      EnsureBackgroundMessageWindow;
      FProgramUpdateThread:=TProgramUpdateThread.Create(FBackgroundMessageWindow,CreateHTTPClientGlobal,
        PROGRAM_RELEASES_API,ProgramUpdateCache(Settings.AppPath));
      acHelpCheckUpdates.Enabled:=False;
      FProgramUpdateThread.Start;
    end);
end;

procedure TfrmMain.ProgramUpdateChecked(var Message: TMessage);
var
  ReleaseInfo: TProgramRelease;
  Successful: Boolean;
  Comparison: Integer;
begin
  Message.Result := 0;
  if not Assigned(FProgramUpdateThread) then
    Exit;
  FProgramUpdateThread.WaitFor;
  Successful := FProgramUpdateThread.Successful;
  ReleaseInfo := FProgramUpdateThread.ReleaseInfo;
  FreeAndNil(FProgramUpdateThread);
  acHelpCheckUpdates.Enabled := True;
  FProgramUpdateForm.ApplicationChecked(ReleaseInfo, Successful, rstrProgramUpdateCheckFailed);
  FAutoCheck := False;
end;

procedure TfrmMain.tmrCheckUpdatesTimer(Sender: TObject);
begin
  if FStartupLoading then Exit;
  if not frmMain.Active then
    Exit;

  tmrCheckUpdates.Enabled := False;
  StatusMessage := rstrCheckingUpdates;

  if Settings.CheckUpdate and not Assigned(FProgramUpdateThread) and
     ProgramUpdateDue(Settings.ProgramUpdateLastCheckUTC, TTimeZone.Local.ToUniversalTime(Now),
       Settings.ProgramUpdateMinutes) then
  begin
    FAutoCheck := True;
    CheckUpdatesExecute(nil);
  end;

  if Settings.CheckExternalLibUpdate then
    if CheckLibUpdates(True) then
      if Settings.AutoRunUpdate then
        StartLibUpdate
      else if MHLShowInfo(rstrCollectionUpdateAvailable, mbYesNo) = mrYes then
        StartLibUpdate;

  StatusMessage := rstrDownloadStateDone;
end;

procedure TfrmMain.ProgramUpdateSchedule(Sender: TObject);
begin
  if FStartupLoading or FFormBusy then Exit;
  if (GetTickCount64>=FNextCleanupCheck) and not Assigned(FProgramUpdateThread) and
    not ReaderPreparationsPending(Self) and
    (not Assigned(FProgramUpdateForm) or not FProgramUpdateForm.Visible) and
    ComponentCleanupWindowReady(Self,False) then
  begin
    FNextCleanupCheck:=GetTickCount64+24*60*60*UInt64(1000); FFormBusy:=True;
    try OfferUnusedComponents(Self,Settings.AppPath,False);
    finally FFormBusy:=False; end;
  end;
  if Settings.CheckUpdate and not Assigned(FProgramUpdateThread) and
     ProgramUpdateDue(Settings.ProgramUpdateLastCheckUTC, TTimeZone.Local.ToUniversalTime(Now),
       Settings.ProgramUpdateMinutes) then
  begin
    FLastNotifiedRelease := '';
    FAutoCheck := True;
    CheckUpdatesExecute(nil);
  end;
end;

procedure TfrmMain.RestartForProgramUpdate(Sender: TObject);
begin
  if Assigned(FBookDeletionOperation) then
  begin
    FProgramUpdateForm.CancelInstallation;
    MHLShowWarning('Дождитесь завершения удаления книг, затем снова нажмите «Установить и перезапустить».');
    Exit;
  end;
  Close;
  if Assigned(FProgramUpdateForm) then FProgramUpdateForm.CancelInstallation;
end;

procedure TfrmMain.tmrSearchATimer(Sender: TObject);
var
  Button: TToolButton;
begin
  tmrSearchA.Enabled := False;
  FTimerDone := True;


  if FTimerDone then
  begin
    FTimerDone := False;

    Assert(Assigned(FLastLetterA));
    Button := GetFilterButton(FAuthorBars, edLocateAuthor.Text);

    if Assigned(Button) and (Button <> FLastLetterA) then
    begin
      InternalSetAuthorFilter(Button);
    end;
    LocateAuthor(edLocateAuthor.Text);
  end;
end;

procedure TfrmMain.edLocateAuthorChange(Sender: TObject);
begin
  if not tmrSearchA.Enabled then
  begin
    tmrSearchA.Enabled := True;
    FTimerDone := False;
  end;
end;


procedure TfrmMain.tmrSearchSTimer(Sender: TObject);
var
  Button: TToolButton;
begin
  tmrSearchS.Enabled := False;
  FTimerDone := True;


  if FTimerDone then
  begin
    Assert(Assigned(FLastLetterS));
    Button := GetFilterButton(FSerieBars, edLocateSeries.Text);
    if Assigned(Button) and (Button <> FLastLetterS) then
    begin
      InternalSetSeriesFilter(Button);
    end;

    LocateSeries(edLocateSeries.Text);
  end;
end;


procedure TfrmMain.tbtnAutoFBDClick(Sender: TObject);
var
  Tree: TBookTree;
  Node: PVirtualNode;
  Data: PBookRecord;
  frmConvert: TfrmConvertToFBD;
begin
  if (ActiveView = DownloadView) then
  begin
    MHLShowWarning(rstrNotFromDownloadsError);
    Exit;
  end;

  // Пакетный режим запускается с текущей книги и обходит всё дерево по кругу.
  GetActiveTree(Tree);
  Node := Tree.GetFirstSelected;
  Data := Tree.GetNodeData(Node);
  if not Assigned(Data) or (Data^.nodeType <> ntBookInfo) then
    Exit;

  if MHLShowWarning(rstrAutoFBDConfirmation, mbYesNo) <> mrYes then
    Exit;

  OnSetControlsStateHandler(False);
  try
    frmConvert := TfrmConvertToFBD.Create(Application);
    try
      frmConvert.OnGetBook := OnGetBookHandler;
      frmConvert.OnReadBook := OnReadBookHandler;
      frmConvert.OnSelectBook := OnSelectBookHandler;
      frmConvert.OnChangeBook2Zip := OnChangeBook2ZipHandler;

      frmConvert.AutoMode;
    finally
      frmConvert.Free;
    end;
  finally
    OnSetControlsStateHandler(True);
  end;
end;

procedure TfrmMain.StartLibUpdate;
var ChangedCollections: TArray<Integer>;
begin
  if CompressionBlocksCatalogChange then Exit;
  if Assigned(FOPDSForm) then FOPDSForm.StopServer;
  unit_Utils.LibrusecUpdate(Settings.SystemFileName[sfUpdateLog], ChangedCollections);
  NotifyFavoriteCatalogChanged(ChangedCollections);
  for var CollectionID in ChangedCollections do QueueCollectionCompressionOffer(CollectionID);
end;

function TfrmMain.GetShowStatusProgress: Boolean;
begin
  Result := FStatusProgressBar.Visible;
end;

procedure TfrmMain.SetShowStatusProgress(const Value: Boolean);
begin
  FStatusProgressBar.Visible := Value;
end;

function TfrmMain.GetStatusMessage: string;
begin
  Result := spStatus.Caption;
end;

procedure TfrmMain.SetStatusMessage(const Value: string);
begin
  spStatus.Caption := Value;
  if StatusBar.Visible then
    StatusBar.Repaint;
end;

function TfrmMain.GetStatusProgress: Integer;
begin
  Result := FStatusProgressBar.Position;
end;

procedure TfrmMain.SetStatusProgress(const Value: Integer);
begin
  if FStatusProgressBar.Position <> Value then
  begin
    FStatusProgressBar.Position := Value;
    if StatusBar.Visible and ShowStatusProgress then
      StatusBar.Invalidate;
  end;
end;


function TfrmMain.LoadLastCollection: boolean;
var
  CollectionID: Integer;
begin
  Result := False;
  if FSystemData.HasCollections then
  begin
    CollectionID := FSystemData.FindFirstExistingCollectionID(Settings.ActiveCollection);
    if CollectionID < 0 then
    begin
      MHLShowError(rstrCollectionFileNotFound);
      Exit;
    end;
    // небольшой хак. Будет правильнее передавать ID коллекции в InitCollection
    Settings.ActiveCollection := CollectionID;
    Result := True;
  end;
end;

procedure TfrmMain.LoadPresets;
var
  PresetFile: string;
  preset: TSearchPreset;
begin
  FPresets := TSearchPresets.Create;
  PresetFile := Settings.SystemFileName[sfPresets];
  if TFile.Exists(PresetFile) then
  begin
    try
      FPresets.Load(PresetFile);

      for preset in FPresets do
        cbPresetName.Items.Add(preset.DisplayName);
    except
      on e: Exception do
        Application.ShowException(e);
    end;
  end;
end;

procedure TfrmMain.CreatePresetTransferMenu;
var PPI, ButtonWidth, Gap: Integer;
begin
  if Assigned(FPresetTransferMenu) then Exit;
  FPresetTransferMenu:=TPopupMenu.Create(Self); FPresetTransferMenu.Name:='SearchPresetTransferMenu';
  FPresetTransferMenu.OnPopup:=PresetTransferMenuPopup;
  FPresetImportItem:=TMenuItem.Create(Self); FPresetImportItem.Name:='miSearchPresetImport';
  FPresetImportItem.Caption:='Импорт пресетов…'; FPresetImportItem.OnClick:=ImportSearchPresetsClick;
  FPresetTransferMenu.Items.Add(FPresetImportItem);
  FPresetExportItem:=TMenuItem.Create(Self); FPresetExportItem.Name:='miSearchPresetExport';
  FPresetExportItem.Caption:='Экспорт выбранного пресета…'; FPresetExportItem.OnClick:=ExportSearchPresetsClick;
  FPresetTransferMenu.Items.Add(FPresetExportItem);
  FPresetExportAllItem:=TMenuItem.Create(Self); FPresetExportAllItem.Name:='miSearchPresetExportAll';
  FPresetExportAllItem.Caption:='Экспорт всех пресетов…'; FPresetExportAllItem.Tag:=1;
  FPresetExportAllItem.OnClick:=ExportSearchPresetsClick; FPresetTransferMenu.Items.Add(FPresetExportAllItem);
  PPI:=Max(96,cbPresetName.Font.PixelsPerInch); ButtonWidth:=MulDiv(24,PPI,96); Gap:=MulDiv(2,PPI,96);
  cbPresetName.Width:=Max(MulDiv(60,PPI,96),cbPresetName.Width-ButtonWidth-Gap);
  FPresetTransferButton:=TButton.Create(Self); FPresetTransferButton.Name:='btnSearchPresetTransfer';
  FPresetTransferButton.Parent:=cbPresetName.Parent; FPresetTransferButton.Caption:='⋮';
  FPresetTransferButton.SetBounds(cbPresetName.Left+cbPresetName.Width+Gap,btnSavePreset.Top,
    ButtonWidth,btnSavePreset.Height);
  FPresetTransferButton.Hint:='Импорт и экспорт пресетов поиска'; FPresetTransferButton.ShowHint:=True;
  FPresetTransferButton.OnClick:=PresetTransferMenuClick; cbPresetName.PopupMenu:=FPresetTransferMenu;
  PresetTransferMenuPopup(nil);
end;

procedure TfrmMain.PresetTransferMenuClick(Sender: TObject);
var At: TPoint;
begin
  At:=FPresetTransferButton.ClientToScreen(Point(0,FPresetTransferButton.Height));
  FPresetTransferMenu.Popup(At.X,At.Y);
end;

procedure TfrmMain.PresetTransferMenuPopup(Sender: TObject);
begin
  FPresetImportItem.Enabled:=not FFormBusy;
  FPresetExportItem.Enabled:=not FFormBusy and Assigned(FPresets) and (SearchPresetIndex(cbPresetName.Text)>=0);
  FPresetExportAllItem.Enabled:=not FFormBusy and Assigned(FPresets) and (FPresets.Count>0);
end;

function TfrmMain.ImportSearchPresetsFromFile(const FileName: string): Integer;
var Imported, Candidate, Previous: TSearchPresets; Source, Target: TSearchPreset;
  Names: TStringList; Field: TPair<string,string>; InternalFile, BeforeName, Name, BaseName, SourceStamp, TargetStamp: string;
  Suffix: Integer;

  function DiskStamp(const Path: string): string;
  begin
    if TFile.Exists(Path) then Result:=THashSHA2.GetHashStringFromFile(Path) else Result:='missing';
  end;

  function NameExists(const Value: string): Boolean;
  begin
    Result:=False;
    for var Existing in Candidate do
      if AnsiSameText(Trim(Existing.DisplayName),Trim(Value)) then Exit(True);
  end;

begin
  Result:=0; if not Assigned(FPresets) then Exit;
  InternalFile:=Settings.SystemFileName[sfPresets];
  if SameFileName(TPath.GetFullPath(FileName),TPath.GetFullPath(InternalFile)) then
    raise EArgumentException.Create('Это текущий файл пресетов. Для импорта выберите другой файл.');
  Imported:=TSearchPresets.Create; Candidate:=nil; Names:=TStringList.Create;
  try
    try
      SourceStamp:=DiskStamp(FileName); Imported.Load(FileName);
      if Imported.Count=0 then raise EArgumentException.Create('В файле нет пресетов поиска.');
      if DiskStamp(FileName)<>SourceStamp then raise EInOutError.Create('Файл импорта изменился. Повторите импорт.');
      TargetStamp:=DiskStamp(InternalFile);
      // Merge the latest complete disk snapshot, not a stale in-memory list.
      // A detected intervening file change aborts before publication.
      if TargetStamp='missing' then Candidate:=FPresets.Clone
      else begin Candidate:=TSearchPresets.Create; Candidate.Load(InternalFile); end;
      for Source in Imported do
      begin
        BaseName:=Trim(Source.DisplayName); Name:=BaseName; Suffix:=2;
        while NameExists(Name) do
        begin Name:=BaseName+' ('+IntToStr(Suffix)+')'; Inc(Suffix); end;
        Target:=Candidate.GetPreset(Name);
        for Field in Source do Target.AddOrSetValue(Field.Key,Field.Value);
        Inc(Result);
      end;
      for Source in Candidate do Names.Add(Source.DisplayName);
      if DiskStamp(InternalFile)<>TargetStamp then
        raise EInOutError.Create('Список пресетов изменился. Повторите импорт.');
      BeforeName:=cbPresetName.Text;
      Candidate.Save(InternalFile);
    except
      on E: Exception do raise EInOutError.Create('Не удалось импортировать пресеты. Прежние пресеты сохранены. '+E.Message);
    end;
    Previous:=FPresets; FPresets:=Candidate; Candidate:=nil; Previous.Free;
    cbPresetName.Items.BeginUpdate;
    try
      cbPresetName.Items.Assign(Names); cbPresetName.ItemIndex:=SearchPresetIndex(BeforeName); cbPresetName.Text:=BeforeName;
    finally cbPresetName.Items.EndUpdate; end;
    PresetTransferMenuPopup(nil);
  finally Names.Free; Candidate.Free; Imported.Free; end;
end;

function TfrmMain.CreatePresetExportSnapshot(AllPresets: Boolean): TSearchPresets;
var Index: Integer; Source, Target: TSearchPreset; Field: TPair<string,string>;
begin
  if not Assigned(FPresets) or (FPresets.Count=0) then raise EArgumentException.Create('Нет сохранённых пресетов.');
  if AllPresets then Exit(FPresets.Clone);
  Index:=SearchPresetIndex(cbPresetName.Text);
  if Index<0 then raise EArgumentException.Create('Выберите сохранённый пресет.');
  Source:=FPresets.GetPreset(cbPresetName.Items[Index]); Result:=TSearchPresets.Create;
  try
    Target:=Result.GetPreset(Source.DisplayName);
    for Field in Source do Target.AddOrSetValue(Field.Key,Field.Value);
  except Result.Free; raise; end;
end;

procedure TfrmMain.SavePresetExportSnapshot(const FileName: string; Snapshot: TSearchPresets);
begin
  if SameFileName(TPath.GetFullPath(FileName),TPath.GetFullPath(Settings.SystemFileName[sfPresets])) then
    raise EArgumentException.Create('Экспорт не заменяет текущий файл пресетов. Выберите другое имя файла.');
  try Snapshot.Save(FileName);
  except on E: Exception do raise EInOutError.Create('Не удалось экспортировать пресеты. '+E.Message); end;
end;

procedure TfrmMain.ExportSearchPresetsToFile(const FileName: string; AllPresets: Boolean);
var Snapshot: TSearchPresets;
begin
  Snapshot:=CreatePresetExportSnapshot(AllPresets);
  try SavePresetExportSnapshot(FileName,Snapshot); finally Snapshot.Free; end;
end;

procedure TfrmMain.ImportSearchPresetsClick(Sender: TObject);
var Dialog: TOpenDialog; Count: Integer;
begin
  Dialog:=TOpenDialog.Create(Self);
  try
    Dialog.Title:='Импорт пресетов поиска'; Dialog.DefaultExt:='xml'; Dialog.InitialDir:=Settings.WorkPath;
    Dialog.Filter:='Пресеты поиска XML (*.xml)|*.xml|Пресеты прежних версий (*.cxml2;*.cxml)|*.cxml2;*.cxml';
    Dialog.Options:=[ofFileMustExist,ofPathMustExist,ofHideReadOnly,ofEnableSizing];
    if not Dialog.Execute then Exit;
    Count:=ImportSearchPresetsFromFile(Dialog.FileName);
    StatusMessage:=Format('Добавлено пресетов: %d. Выберите пресет в списке и нажмите «Применить».',[Count]);
  finally Dialog.Free; end;
end;

procedure TfrmMain.ExportSearchPresetsClick(Sender: TObject);
var Dialog: TSaveDialog; Snapshot: TSearchPresets;
begin
  // Snapshot before opening the file picker: later selection changes must not
  // export another preset or unsaved search fields under the chosen filename.
  Snapshot:=CreatePresetExportSnapshot(TMenuItem(Sender).Tag=1);
  try
    Dialog:=TSaveDialog.Create(Self);
    try
      Dialog.Title:='Экспорт пресетов поиска'; Dialog.DefaultExt:='xml'; Dialog.InitialDir:=Settings.WorkPath;
      Dialog.Filter:='Пресеты поиска XML (*.xml)|*.xml'; Dialog.FileName:='Пресеты поиска.xml';
      Dialog.Options:=[ofOverwritePrompt,ofPathMustExist,ofHideReadOnly,ofEnableSizing];
      if not Dialog.Execute then Exit;
      SavePresetExportSnapshot(Dialog.FileName,Snapshot); StatusMessage:='Пресеты экспортированы.';
    finally Dialog.Free; end;
  finally Snapshot.Free; end;
end;

procedure TfrmMain.ConnectTreeControllers;
begin
  FController := TTreeController.Create(FSystemData);
  FController.LastOpened := function(Book: PBookRecord): TDateTime
    begin Result := BookLastOpened(Book); end;

  FController.ConnectAuthorsTree(tvAuthors);
  FController.ConnectSeriesTree(tvSeries);
  ConfigureSelectorHeader(tvAuthors, 'Автор');
  ConfigureSelectorHeader(tvSeries, 'Серия');
  FController.ConnectGenresTree(tvGenres);
  ConfigureSelectorHeader(tvGenres, 'Жанр');
  tvGenres.TreeOptions.AutoOptions := tvGenres.TreeOptions.AutoOptions - [toAutoSort];
  FController.ConnectGroupsTree(tvGroups);

  FController.ConnectBooksTree(tvBooksA);
  FController.ConnectBooksTree(tvBooksS);
  FController.ConnectSeriesTree(FPublisher.SeriesTree);
  ConfigureSelectorHeader(FPublisher.SeriesTree, 'Книжная серия');
  FController.ConnectBooksTree(FPublisher.Books);
  FController.ConnectBooksTree(FPublishers.Books);
  FController.ConnectBooksTree(tvBooksG);
  FController.ConnectBooksTree(tvBooksSR);
  FController.ConnectBooksTree(tvBooksF);

  FController.ConnectDownloadTree(tvDownloadList);

end;

procedure TfrmMain.CreatePublisherSearchField;
var
  Body: TWinControl;
  Control: TControl;
  TranslatorsLabel, CityLabel, YearLabel, ISBNLabel: TLabel;
  procedure AddField(const Name, Caption, Hint: string; out Edit: TMHLButtonedEdit; out LabelControl: TLabel);
  begin
    LabelControl:=TLabel.Create(Self); LabelControl.Name:='lblSearch'+Name;
    LabelControl.Parent:=Body; LabelControl.Caption:=Caption; LabelControl.Font.Assign(Label6.Font);
    LabelControl.AutoSize:=True; LabelControl.Margins.Assign(Label6.Margins);
    LabelControl.AlignWithMargins:=True; LabelControl.Align:=alTop;
    Edit:=TMHLButtonedEdit.Create(Self); Edit.Name:='edF'+Name; Edit.Parent:=Body; Edit.Text:='';
    Edit.Font.Assign(edFSeries.Font); Edit.Height:=edFSeries.Height; Edit.Margins.Assign(edFSeries.Margins);
    Edit.AlignWithMargins:=True; Edit.Align:=alTop; Edit.ShowHint:=True; Edit.Hint:=Hint;
    Edit.OnKeyDown:=PresetFieldKeyDown; Edit.OnRightButtonClick:=ShowExpressionEditor;
    LabelControl.FocusControl:=Edit;
  end;
begin
  Body:=edFSeries.Parent; Body.DisableAlign;
  try
    AddField('Publisher','Издательство',
      'Поиск по издательству в каталоге. Список названий: «Коллекция» → «Издательства…». ' +
      'Если в INPX нет издательства, поле можно заполнить в карточке книги.',
      FPublisherSearchEdit,FPublisherSearchLabel);
    AddField('Translators','Переводчики','Имя переводчика из сведений каталога.',FTranslatorSearchEdit,TranslatorsLabel);
    AddField('City','Город издания','Город издания из сведений каталога.',FCitySearchEdit,CityLabel);
    AddField('PubYear','Год издания','Например: 2020 или >= 2010 AND <= 2025. Это год издания, а не дата добавления.',FPubYearSearchEdit,YearLabel);
    AddField('ISBN','ISBN','Полный ISBN или его часть. Пробелы и дефисы можно не вводить.',FISBNSearchEdit,ISBNLabel);
    FNotesOnlySearchCheck:=TCheckBox.Create(Self); FNotesOnlySearchCheck.Name:='cbSearchWithNotes';
    FNotesOnlySearchCheck.Parent:=Body; FNotesOnlySearchCheck.Caption:='Книги с заметками';
    FNotesOnlySearchCheck.Font.Assign(cbCollapseMultiSeriesResults.Font);
    FNotesOnlySearchCheck.Height:=cbCollapseMultiSeriesResults.Height;
    FNotesOnlySearchCheck.AlignWithMargins:=True; FNotesOnlySearchCheck.Margins.Assign(cbCollapseMultiSeriesResults.Margins);
    FNotesOnlySearchCheck.Align:=alTop;
  finally Body.EnableAlign; end;
  FSearchMoreButton:=TButton.Create(Self); FSearchMoreButton.Parent:=Body;
  FSearchMoreButton.Name:='SearchMoreFiltersButton'; FSearchMoreButton.OnClick:=SearchMoreClick;
  FSearchMoreButton.ShowHint:=True;
  FSearchAdvancedControls:=TArray<TControl>.Create(FPublisherSearchLabel,FPublisherSearchEdit,
    TranslatorsLabel,FTranslatorSearchEdit,CityLabel,FCitySearchEdit,YearLabel,FPubYearSearchEdit,
    ISBNLabel,FISBNSearchEdit,Label3,edFKeyWords,Label7,edFAnnotation);
  for Control in FSearchAdvancedControls do
    if Control is TMHLButtonedEdit then TMHLButtonedEdit(Control).OnChange:=SearchAdvancedChange;
  pnSearchAuthor.TabOrder:=0; edFTitle.TabOrder:=1;
  cbCollapseMultiSeriesResults.TabOrder:=2; FNotesOnlySearchCheck.TabOrder:=3;
  edFSeries.TabOrder:=4; edFGenre.TabOrder:=5; FSearchMoreButton.TabOrder:=6;
  FPublisherSearchEdit.TabOrder:=7; FTranslatorSearchEdit.TabOrder:=8; FCitySearchEdit.TabOrder:=9;
  FPubYearSearchEdit.TabOrder:=10; FISBNSearchEdit.TabOrder:=11; edFKeyWords.TabOrder:=12;
  edFAnnotation.TabOrder:=13;
  ctpBook.OnExpand:=SearchBookExpanded; ctpOther.OnExpand:=SearchBookExpanded;
  ctpFile.OnExpand:=SearchBookExpanded;
  ShowAdvancedSearchFields(Settings.SearchMoreExpanded);
end;

procedure TfrmMain.DoShow;
begin
  inherited;
  UpdateSearchGuide(pgControl.ActivePage=tsSearch);
end;

procedure TfrmMain.DoHide;
begin
  UpdateSearchGuide(False);
  inherited;
end;

procedure TfrmMain.UpdateSearchGuide(Active: Boolean);
begin
  if not Assigned(FSearchGuide) or (FSearchGuideActive=Active) then Exit;
  FSearchGuideActive:=Active;
  if Active then FSearchGuide.FirstUse else FSearchGuide.Hide;
end;

procedure TfrmMain.CreateSearchPanelAdapter;
begin
  FSearchMode := TSearchQueryModeControl.CreateFor(Self, pnSearchView);
  FSearchGuide:=TContextToolGuide.CreateForTool(Self,FSearchMode.ModeRow,'catalog-search',
    'Как искать книги в коллекции',
    'Введите автора, название или другие условия и нажмите «Применить». Поиск охватывает открытую коллекцию.',
    'Для поиска по нескольким полям заполните их вместе. Для точных совпадений или нескольких вариантов в одном поле выберите «Условия поиска».'+#13#10+#13#10+
    'Чтобы повторять поиск, введите имя пресета и нажмите «Сохранить». «Очистить» сбрасывает текущие поля и фильтры столбцов. Сохранённые пресеты остаются в списке.',
    tsSearch.HelpContext,'');
  FSearchGuide.Name:='SearchContextGuide';
  with FSearchMode.ModeRow do
    FSearchGuide.HelpButton.SetBounds(ClientWidth-MulDiv(28,CurrentPPI,96),MulDiv(2,CurrentPPI,96),
      MulDiv(26,CurrentPPI,96),Height-MulDiv(4,CurrentPPI,96));
  UpdateSearchEmptyMessage(False);
  btnClearFilterEdits.Hint := 'Сбросить поля, фильтры столбцов, режим поиска и выбор пресета. Сохранённые пресеты останутся.';
  SearchParams.OnMouseWheel:=SearchFiltersMouseWheel;
  SearchParams.OnResize:=SearchBookExpanded;
  // Keep fresh keyboard input in Author; the mode remains in the Tab sequence.
  SearchParams.TabOrder := 0;
  FSearchMode.TabOrder := 1;
  pnSearchControl.TabOrder := 2;
  FSearchFields := Default(TBookSearchControls);
  FSearchFields.Author := edFFullName;
  FSearchFields.Series := edFSeries;
  FSearchFields.Publisher := FPublisherSearchEdit;
  FSearchFields.Translators := FTranslatorSearchEdit;
  FSearchFields.City := FCitySearchEdit;
  FSearchFields.PubYear := FPubYearSearchEdit;
  FSearchFields.ISBN := FISBNSearchEdit;
  FSearchFields.Annotation := edFAnnotation;
  FSearchFields.Genre := edFGenre;
  FSearchFields.Title := edFTitle;
  FSearchFields.FileName := edFFile;
  FSearchFields.Folder := edFFolder;
  FSearchFields.FileExt := edFExt;
  FSearchFields.Keyword := edFKeyWords;
  FSearchFields.Language := cbLang;
  FSearchFields.Downloaded := cbDownloaded;
  FSearchFields.LibRate := cbLibRate;
  FSearchFields.AddedDate := cbDate;
  Assert(cbDate.Items.Count=SEARCH_DATE_LAST_CATALOG_UPDATE);
  cbDate.Items.Add('Последнее обновление коллекции');
  cbDate.Hint:='Периоды используют даты из источника. «Последнее обновление коллекции» показывает новые книги после обновления из INPX или metabib.';
  cbDate.ShowHint:=True;
  FSearchFields.FavoriteAuthors := FSearchFavoriteCheck;
  FSearchFields.NotesOnly := FNotesOnlySearchCheck;
  FSearchFields.Readed := cbReaded;
  FSearchFields.CollapseSeries := cbCollapseMultiSeriesResults;
end;

procedure TfrmMain.SetPublisherSearchExact(Value: Boolean);
begin
  FPublisherSearchExact := Value;
  if Value then FPublisherSearchLabel.Caption := 'Издательство (точно)'
  else FPublisherSearchLabel.Caption := 'Издательство';
end;

procedure TfrmMain.SearchAdvancedChange(Sender: TObject);
var Count: Integer; Names: string;
begin
  if (csDestroying in ComponentState) or not Assigned(FSearchMoreButton) then Exit;
  if Sender = FPublisherSearchEdit then SetPublisherSearchExact(False);
  Count:=0; Names:='';
  for var I:=0 to (Length(FSearchAdvancedControls) div 2)-1 do
    if Trim(TMHLButtonedEdit(FSearchAdvancedControls[2*I+1]).Text)<>'' then
    begin
      Inc(Count);
      if Names<>'' then Names:=Names+', ';
      Names:=Names+TLabel(FSearchAdvancedControls[2*I]).Caption;
    end;
  FSearchMoreButton.Caption:='Ещё параметры';
  if Count>0 then FSearchMoreButton.Caption:=FSearchMoreButton.Caption+' ('+Count.ToString+')';
  if Settings.SearchMoreExpanded then FSearchMoreButton.Caption:=FSearchMoreButton.Caption+' ▾'
  else FSearchMoreButton.Caption:=FSearchMoreButton.Caption+' ▸';
  FSearchMoreButton.Hint:='Издательство, переводчики, город, год издания, ISBN, ключевые слова и аннотация.';
  if Count>0 then FSearchMoreButton.Hint:=FSearchMoreButton.Hint+sLineBreak+'Заполнены: '+Names+
    '. Скрытие полей сохраняет условия. Поиск запускается кнопкой «Применить».';
end;

procedure TfrmMain.ShowAdvancedSearchFields(Value: Boolean);
begin
  Settings.SearchMoreExpanded:=Value;
  for var Control in FSearchAdvancedControls do Control.Visible:=Value;
  SearchAdvancedChange(nil);
  UpdateSearchBookLayout;
end;

procedure TfrmMain.SearchMoreClick(Sender: TObject);
begin
  ShowAdvancedSearchFields(not Settings.SearchMoreExpanded);
end;

procedure TfrmMain.SearchFiltersMouseWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
var Steps: Integer;
begin
  if (ssCtrl in Shift) or (SearchParams.VertScrollBar.Range<=SearchParams.ClientHeight) then Exit;
  Inc(FSearchWheelRemainder,WheelDelta);
  Steps:=FSearchWheelRemainder div WHEEL_DELTA;
  FSearchWheelRemainder:=FSearchWheelRemainder mod WHEEL_DELTA;
  SearchParams.VertScrollBar.Position:=SearchParams.VertScrollBar.Position-
    Steps*MulDiv(36,Max(1,edFTitle.Font.PixelsPerInch),96);
  Handled:=True;
end;

procedure TfrmMain.UpdateSearchBookLayout;
var PPI, Pad, Gap, Y, W, LabelW: Integer; Body: TWinControl;
  function TextSize(LabelControl: TLabel): TSize;
  begin
    Canvas.Font.Assign(LabelControl.Font);
    Result:=Canvas.TextExtent(LabelControl.Caption);
  end;
  procedure Place(Control: TControl; Left, Top, Width, Height: Integer);
  begin
    Control.Align:=alNone; Control.AlignWithMargins:=False;
    Control.SetBounds(Left,Top,Max(0,Width),Max(0,Height));
  end;
  procedure Field(LabelControl: TLabel; EditControl: TWinControl; Compact: Boolean);
  var Size: TSize; RowH: Integer;
  begin
    Size:=TextSize(LabelControl);
    LabelControl.AutoSize:=False; LabelControl.Alignment:=taLeftJustify;
    LabelControl.FocusControl:=EditControl;
    RowH:=Max(EditControl.Height,Size.cy+Gap);
    if Compact and (W-LabelW-Gap>=MulDiv(85,PPI,96)) then
    begin
      Place(LabelControl,Pad,Y+(RowH-Size.cy) div 2,LabelW,Size.cy);
      Place(EditControl,Pad+LabelW+Gap,Y,W-LabelW-Gap,RowH);
    end
    else
    begin
      Place(LabelControl,Pad,Y,W,Size.cy); Inc(Y,Size.cy+Gap);
      Place(EditControl,Pad,Y,W,RowH);
    end;
    Inc(Y,RowH+Gap);
  end;
  procedure Check(Control: TCheckBox);
  var RowH: Integer;
  begin
    Canvas.Font.Assign(Control.Font);
    RowH:=Max(MulDiv(20,PPI,96),Canvas.TextHeight('Wg')+Gap);
    Place(Control,Pad,Y,W,RowH); Inc(Y,RowH+Gap);
  end;
  procedure StartCategory(Category: TCategoryPanel; ABody: TWinControl);
  begin
    Body:=ABody; Body.DisableAlign;
    Pad:=MulDiv(5,PPI,96); Gap:=MulDiv(4,PPI,96);
    Y:=Body.Padding.Top+Gap; W:=Max(1,Body.ClientWidth-2*Pad);
  end;
  procedure FinishCategory(Category: TCategoryPanel);
  var NeededHeight: Integer;
  begin
    try
      NeededHeight:=Y+Body.Padding.Bottom+Max(0,Category.Height-Body.ClientHeight);
      if Category.Height<>NeededHeight then Category.Height:=NeededHeight;
    finally Body.EnableAlign; end;
  end;
begin
  if (csDestroying in ComponentState) or FUpdatingSearchLayout or
    not Assigned(FSearchMoreButton) then Exit;
  FUpdatingSearchLayout:=True;
  try
    PPI:=Max(1,edFTitle.Font.PixelsPerInch);
    // A scrollbar can change the content width after the first realignment.
    // Settle that native width before returning to the caller.
    for var Pass:=1 to 2 do
    begin
    SearchParams.DisableAlign;
    try
      if not ctpBook.Collapsed then
      begin
        StartCategory(ctpBook,edFTitle.Parent);
        LabelW:=0;
        for var L in TArray<TLabel>.Create(Label5,Label24,Label6,Label26) do
          LabelW:=Max(LabelW,TextSize(L).cx);
        Field(Label5,pnSearchAuthor,True);
        Label5.FocusControl:=edFFullName;
        Field(Label24,edFTitle,True);
        Check(cbCollapseMultiSeriesResults); Check(FNotesOnlySearchCheck);
        Field(Label6,edFSeries,True); Field(Label26,edFGenre,True);
        Place(FSearchMoreButton,Pad,Y,W,Max(MulDiv(28,PPI,96),edFTitle.Height+Gap));
        Inc(Y,FSearchMoreButton.Height+Gap);
        if Settings.SearchMoreExpanded then
          for var I:=0 to (Length(FSearchAdvancedControls) div 2)-1 do
            Field(TLabel(FSearchAdvancedControls[2*I]),
              TWinControl(FSearchAdvancedControls[2*I+1]),False);
        FinishCategory(ctpBook);
      end;
      if not ctpOther.Collapsed then
      begin
        StartCategory(ctpOther,cbDate.Parent);
        Field(Label4,cbDownloaded,False); Check(cbDeleted); Check(cbReaded);
        LabelW:=Max(TextSize(Label30).cx,Max(TextSize(Label2).cx,TextSize(Label8).cx));
        Field(Label30,cbDate,True); Field(Label2,cbLang,True); Field(Label8,cbLibRate,True);
        FinishCategory(ctpOther);
      end;
      if not ctpFile.Collapsed then
      begin
        StartCategory(ctpFile,edFFile.Parent);
        LabelW:=Max(TextSize(Label27).cx,Max(TextSize(Label28).cx,TextSize(Label29).cx));
        Field(Label27,edFFile,True); Field(Label28,edFFolder,True); Field(Label29,edFExt,True);
        FinishCategory(ctpFile);
      end;
    finally SearchParams.EnableAlign; end;
    SearchParams.Realign;
    end;
    // Keep Apply and Clear outside the scrolling fields at every scale.
    Gap:=MulDiv(6,PPI,96); Pad:=MulDiv(3,PPI,96);
    Y:=Max(MulDiv(28,PPI,96),btnApplyFilter.Height);
    pnSearchControl.Height:=Y+2*Pad;
    W:=Max(1,(pnSearchControl.ClientWidth-Gap) div 2);
    btnApplyFilter.SetBounds(0,Pad,W,Y);
    btnClearFilterEdits.SetBounds(W+Gap,Pad,Max(1,pnSearchControl.ClientWidth-W-Gap),Y);
  finally FUpdatingSearchLayout:=False; end;
end;

procedure TfrmMain.SearchBookExpanded(Sender: TObject);
begin
  UpdateSearchBookLayout;
end;

procedure TfrmMain.InitFormFileds;
begin
  Application.OnHelp := OnHelpHandler;
  UseLatestCommonDialogs := True;
  tbSelectAll.OnMouseEnter := UpdateMarkAllHint;

  // Follow the visual order when VCL selects the first Search control.
  // The inherited reverse tab order focused Date and scrolled Author offscreen.
  ctpBook.TabOrder := 0;
  ctpOther.TabOrder := 1;
  ctpFile.TabOrder := 2;
  ctpBook.TabStop:=True; ctpOther.TabStop:=True; ctpFile.TabStop:=True;

  FAutoCheck := False;
  FFormBusy := False;

  FFileOpMode := fmFb2Zip;

  FMainBars[0] := tlbrMain;
  FMainBars[1] := tlbrEdit;

  FAuthorBars[0] := tbarAuthorsRus;
  FAuthorBars[1] := tbarAuthorsEng;

  FSerieBars[0] := tbarSeriesRus;
  FSerieBars[1] := tbarSeriesEng;


  FLastLetterA := tbarAuthorsRus.Buttons[0];
  FLastLetterS := tbarSeriesRus.Buttons[0];
  CreateCompactAlphabets;

  FLastAuthorID := MHL_INVALID_ID;
  FLastAuthorBookID.Clear;

  FLastSeriesID := MHL_INVALID_ID;
  FLastSeriesBookID.Clear;

  FLastGenreCode := '';
  FLastGenreIsContainer := False;
  FLastGenreIsTopLevelContainer := False;
  FRootGenreBooksRequested := False;
  FLastGenreBookID.Clear;

  FLastGroupID := MHL_INVALID_ID;
  FLastGroupBookID.Clear;

  FStatusProgressBar := TProgressBar.Create(Self);
  FStatusProgressBar.Parent := StatusBar;
  FStatusProgressBar.Visible := False;
  FStatusProgressBar.SetBounds(0, 0, 150, StatusBar.Height);
  FBookListCancel := TButton.Create(Self);
  FBookListCancel.Name := 'BookListCancel';
  FBookListCancel.Parent := StatusBar;
  FBookListCancel.SetBounds(152, 0, 26, StatusBar.Height);
  FBookListCancel.Caption := '×';
  FBookListCancel.Hint := 'Остановить загрузку списка';
  FBookListCancel.ShowHint := True;
  FBookListCancel.Visible := False;
  FBookListCancel.OnClick := CancelBookList;
  StatusMessage := '';
  ShowStatusProgress := False;
  StatusProgress := 0;

  spInfo.Caption := ReleaseDisplayVersion(PROGRAM_RELEASE_VERSION);
end;

procedure TfrmMain.UpdateSplashScreen(const AStatus: string);
begin
  frmSplash.SetStatus(AStatus);
end;

procedure TfrmMain.LoadDownloadsList;
var
  FileName: string; Attributes, Code: DWORD; Node: PVirtualNode; Data: PDownloadData;
begin
  FDownloadsReady := False;
  FileName := Settings.SystemFileName[sfDownloadsStore];
  try
    Attributes := GetFileAttributes(PChar(FileName));
    if Attributes = INVALID_FILE_ATTRIBUTES then
    begin
      Code := GetLastError;
      if (Code <> ERROR_FILE_NOT_FOUND) and (Code <> ERROR_PATH_NOT_FOUND) then RaiseLastOSError(Code);
    end
    else
    begin
      tvDownloadList.LoadFromFile(FileName);
      // A zero UserChunk skips VT's load callback. Reject uninitialized nodes
      // after the entire tree loads, while retaining stale negative book keys.
      Node := tvDownloadList.GetFirst;
      while Assigned(Node) do
      begin
        Data := tvDownloadList.GetNodeData(Node);
        if not Assigned(Data) or (Data^.BookKey.DatabaseID <= 0) or (Data^.BookKey.BookID = 0) then
          raise EReadError.Create('В очереди загрузок найдена неполная запись книги.');
        Node := tvDownloadList.GetNext(Node);
      end;
    end;
    UpdateDownloadCount;
    FDownloadsLoadFailed := False;
    FDownloadsReady := True;
  except
    on E: Exception do
    begin
      // Failed startup or partial VT loads never replace the source queue file.
      FDownloadsLoadFailed := True;
      FDownloadNode := nil;
      tvDownloadList.Clear;
      UpdateDownloadCount;
      BtnSave.Enabled := False;
      SetDownloadRunning(False);
      MHLShowError('Не удалось восстановить очередь загрузок. Файл сохранён без изменений: ' +
        FileName + sLineBreak + 'Автозапуск и сохранение очереди отключены на этот сеанс.' +
        sLineBreak + E.Message);
      Exit;
    end;
  end;

  // This is a session guard, not a change to the user's persistent preference.
  if Settings.AutoStartDwnld then
    btnStartDownloadClick(frmMain);
end;

procedure TfrmMain.SaveDownloadsList;
var Stream: TMemoryStream;
begin
  if not FDownloadsReady or FDownloadsLoadFailed then Exit;
  Stream := TMemoryStream.Create;
  try
    // The serializer completes before any adjacent temporary or target exists.
    // Errors retain both the old disk file and this session's queue for retry.
    tvDownloadList.SaveToStream(Stream);
    SaveStreamAtomically(Stream, Settings.SystemFileName[sfDownloadsStore]);
  finally Stream.Free; end;
end;

procedure TfrmMain.ClearDataFolder;
begin
  if (ParamCount > 0) and (ParamStr(1) = '/clear') then
    ClearDir(Settings.DataDir);
end;

procedure TfrmMain.ShowOPDS(Sender: TObject);
begin
  if not Assigned(FCollection) then
  begin
    MessageDlg('Сначала выберите коллекцию для каталога читалки.', mtInformation, [mbOK], 0);
    Exit;
  end;
  if not Assigned(FOPDSForm) then
  begin
    FOPDSForm := TfrmOPDS.Create(Self);
    FOPDSForm.OnNeedTlsComponent := InstallOPDSTls;
  end;
  FOPDSForm.SetCollection(FSystemData.GetCollectionInfo(FCollection.CollectionID));
  FOPDSForm.Show;
  FOPDSForm.BringToFront;
end;

procedure TfrmMain.ShowCollectionTextSearch(Sender: TObject);
var
  Collection: TCollectionInfo;
  Form: TfrmCollectionTextSearch;
begin
  CatalogSearchUpdate(acCollectionTextSearch);
  if not acCollectionTextSearch.Enabled then Exit;
  Collection := FSystemData.GetCollectionInfo(FCollection.CollectionID);
  if isOnlineCollection(Collection.CollectionType) then
  begin
    MHLShowInfo('Полнотекстовый поиск доступен для локальных коллекций.');
    Exit;
  end;
  for var I := 0 to ComponentCount-1 do
    if (Components[I] is TfrmCollectionTextSearch) and
      (TfrmCollectionTextSearch(Components[I]).Collection.ID=Collection.ID) then
    begin
      Form := TfrmCollectionTextSearch(Components[I]);
      Form.Show;
      Form.BringToFront;
      Exit;
    end;
  Form := TfrmCollectionTextSearch.CreateForCollection(Self,Collection,
    Settings.DataDir,OpenCollectionTextHit);
  Form.Show;
end;

procedure TfrmMain.StartLiveFolders;
begin
  if Assigned(FLiveFolders) then Exit;
  FLiveFolders := TLiveFolderMonitor.Create(LiveFolderStorePath(Settings.DataDir));
  FLiveFolderTimer := TTimer.Create(Self);
  FLiveFolderTimer.Interval := 600;
  FLiveFolderTimer.OnTimer := LiveFolderTick;
end;

procedure TfrmMain.ShowLiveFolders(Sender: TObject);
var Collection: TCollectionInfo; Dialog: TfrmLiveFolders;
begin
  if FStartupLoading or FFormBusy or not Assigned(FCollection) then Exit;
  Collection := FSystemData.GetCollectionInfo(FCollection.CollectionID);
  if not isLocalCollection(Collection.CollectionType) or IsPackedCollectionCatalog(Collection.DBFileName) then
  begin
    MHLShowInfo('Живые папки доступны для обычных локальных коллекций.');
    Exit;
  end;
  if CompressionBlocksCatalogChange then Exit;
  try
    StartLiveFolders;
    Dialog := TfrmLiveFolders.CreateForCollection(Self,Collection,FLiveFolders);
    try
      Dialog.ShowModal;
    finally
      Dialog.Free;
    end;
  except
    on E: Exception do MHLShowWarning(E.Message);
  end;
end;

function TfrmMain.LiveFolderCanChange(const Watch: TLiveFolderWatch): Boolean;
var Collection: TCollectionInfo;
begin
  if FCloseAfterLiveFolders or FStartupLoading or FFormBusy or FBookListLoading or
    FTransferActive or Assigned(FBookCompressionOperation) or FCompressionNeedsRecovery or
    Assigned(FBookDeletionOperation) or FBookDeletionNeedsRecovery or
    (Application.ModalLevel>0) or not Enabled then Exit(False);
  try
    Collection := FSystemData.GetCollectionInfo(Watch.CollectionID);
    Result := LiveFolderMatches(Watch,Collection) and isLocalCollection(Collection.CollectionType) and
      not CollectionTransferPending and not TLibraryUpdateJournal.HasPendingForCollection(
        TPath.Combine(Settings.DataPath,'LibraryUpdateRecovery'), Watch.CollectionID);
  except
    on E: Exception do Result := False;
  end;
end;

procedure TfrmMain.LiveFolderTick(Sender: TObject);
var ChangedID, ChangedFiles: Integer; Check: TFunc<TLiveFolderWatch,Boolean>;
begin
  FLiveFolderTimer.Enabled := False;
  try
    Check := function(Watch: TLiveFolderWatch): Boolean begin Result := LiveFolderCanChange(Watch); end;
    FLiveFolders.Tick(Check,ChangedID,ChangedFiles);
    if FCloseAfterLiveFolders and not FLiveFolders.Mutating then
    begin
      PostMessage(Handle,WM_CLOSE,0,0);
      Exit;
    end;
    if ChangedID>0 then
    begin
      NotifyFavoriteCatalogChanged([ChangedID]);
      if Assigned(FCollection) and (FCollection.CollectionID=ChangedID) then
      begin
        FLiveFolderRefreshID := ChangedID;
        Inc(FLiveFolderChangedFiles,ChangedFiles);
      end;
    end;
    if (FLiveFolderRefreshID<>0) and not FFormBusy and not FStartupLoading and
      not FBookListLoading and (Application.ModalLevel=0) then
    begin
      FStaleSelectors := FStaleSelectors+[AuthorsView,SeriesView];
      RefreshBookMetadataViews(FLiveFolderRefreshID);
      if FLiveFolderChangedFiles>0 then
        StatusMessage := Format('Живые папки — добавлено или обновлено файлов: %d',[FLiveFolderChangedFiles]);
      FLiveFolderRefreshID := 0;
      FLiveFolderChangedFiles := 0;
    end;
  except
    on E: Exception do LogDiagnosticError('live-folders',E);
  end;
  FLiveFolderTimer.Enabled := True;
end;

procedure TfrmMain.OpenCollectionTextHit(const Collection: TCollectionInfo;
  const Hit: TCollectionTextHit; const Phrase: string);
var Book: TBookRecord; Revision, SearchText: string; Catalog: IBookCollection; Key: TBookKey;
begin
  if not TryReadCollectionTextBook(Collection,Hit.BookID,Book) or
    not TryCollectionTextRevision(Book,Revision) or (Revision<>Hit.SourceRevision) then
  begin
    MHLShowInfo('Файл книги изменился или недоступен. Обновите индекс и повторите поиск.');
    Exit;
  end;
  Catalog := FSystemData.GetCollection(Collection.ID);
  if not Assigned(Catalog) then Exit;
  Key := Book.BookKey;
  Catalog.GetBookRecord(Key,Book,False);
  if not CatalogBookAvailable(Book) then Exit;
  SearchText := Hit.MatchText;
  if SearchText='' then SearchText:=Phrase;
  ReadPreparedBook(Book,True,False,False,'',False,True,SearchText);
end;

procedure TfrmMain.InstallOPDSTls(Sender: TObject);
begin
  RequestOptionalComponent('OPDSTls');
end;

procedure TfrmMain.CheckBookDuplicateApply(Sender: TObject);
begin
  if Assigned(FBookCompressionOperation) or FCompressionNeedsRecovery then
  begin
    MessageDlg('Сначала завершите сжатие книг.',mtInformation,[mbOK],0); Abort;
  end;
  if Assigned(FBookDeletionOperation) or FBookDeletionNeedsRecovery then
  begin
    MessageDlg('Сначала завершите текущее удаление книг.',mtInformation,[mbOK],0); Abort;
  end;
  if DownloadManagerBusy or ReaderPreparationsPending(Self) then
  begin
    MessageDlg('Дождитесь завершения загрузки и подготовки книг перед объединением.',mtInformation,[mbOK],0); Abort;
  end;
  for var I:=0 to Screen.FormCount-1 do
    if Screen.Forms[I] is TfrmBuiltinReader then
    begin
      MessageDlg('Закройте встроенную читалку перед объединением записей книг.',mtInformation,[mbOK],0); Abort;
    end;
end;

procedure TfrmMain.BookDuplicateCopyDeleted(const State: TBookDeletionOperationStatus);
begin
  FBookDeletionNeedsRecovery:=State.PendingJournal<>'';
  if State.Error<>'' then LogDiagnosticMessage('book-delete',State.Error);
  if State.CleanupWarning<>'' then LogDiagnosticMessage('book-delete-cleanup',State.CleanupWarning);
end;

procedure TfrmMain.ShowBookDuplicates(Sender: TObject);
var Dialog: TfrmBookDuplicates; Changed: Boolean; Operation: TBookDeletionOperation;
begin
  if not Assigned(FCollection) or FFormBusy or FBookListLoading then Exit;
  if isOnlineCollection(FCollection.CollectionCode) then
  begin
    MessageDlg('Поиск повторов доступен для локальной коллекции.',mtInformation,[mbOK],0); Exit;
  end;
  FFormBusy:=True; Changed:=False; Operation:=nil;
  try
    Dialog:=TfrmBookDuplicates.CreateForCollection(Self,FCollection);
    try
      Dialog.OnBeforeApply:=CheckBookDuplicateApply;
      Dialog.OnOpenCopy:=OpenDuplicateBookCopy;
      Dialog.OnCopyDeleted:=BookDuplicateCopyDeleted;
      Dialog.ShowModal; Changed:=Dialog.CatalogChanged;
      try
        Operation:=Dialog.TakeDeletionOperation(Settings.SystemFileName[sfSystemDB],BookDeletionJournalRoot);
      except
        on E:Exception do begin LogDiagnosticError('book-delete-duplicates',E); MHLShowWarning(E.Message); end;
      end;
    finally Dialog.Free; end;
  finally FFormBusy:=False; end;
  if Assigned(Operation) then
  begin
    try
      StartBookDeletion(Operation,True,False);
    except
      on E:Exception do begin LogDiagnosticError('book-delete-duplicates',E); MHLShowWarning(E.Message); end;
    end;
    Exit;
  end;
  if Changed then
  begin
    NotifyFavoriteCatalogChanged(TArray<Integer>.Create(FCollection.CollectionID));
    FCollection:=FSystemData.GetCollection(Settings.ActiveCollection,True); InitCollection;
  end;
end;

procedure TfrmMain.OpenDuplicateBookCopy(const Book: TBookRecord);
var Preview: TBookRecord; Physical: string;
begin
  Physical:=ReaderBookPhysicalIdentity(Book);
  if Physical='' then raise EReadError.Create('Не удалось определить путь выбранной копии.');
  Preview:=Book;
  Preview.BookKey:=CreateBookKey(0,0);
  OpenCatalogueReader(Preview,Preview,'',False,'','duplicate-copy-'+THashSHA2.GetHashString(Physical));
end;

procedure TfrmMain.RestoreCollectionSnapshot(Sender: TObject);
var Dialog: TfrmCollectionBackup; RestoredID: Integer; WasBusy: Boolean;
begin
  if FFormBusy then Exit;
  WasBusy:=FFormBusy; FFormBusy:=True; RestoredID:=INVALID_COLLECTION_ID;
  try
    Dialog:=TfrmCollectionBackup.Create(Self);
    try
      if Dialog.ShowModal=mrOk then RestoredID:=Dialog.NewCollectionID;
    finally Dialog.Free; end;
  finally FFormBusy:=WasBusy; end;
  if RestoredID>0 then
  begin
    Settings.ActiveCollection:=RestoredID;
    NotifyFavoriteCatalogChanged(TArray<Integer>.Create(RestoredID));
    InitCollection;
  end;
end;

procedure TfrmMain.QueueCollectionCompressionOffer(CollectionID: Integer);
var Collection:IBookCollection; Options:TBookCompressionOperationOptions; Key:string;
begin
  if (csDestroying in ComponentState) or FFormBusy then Exit;
  if Assigned(FCollection) and (FCollection.CollectionID=CollectionID) and FCollection.InBulkOperation then Exit;
  if Assigned(FCompressionOffers) then FCompressionOffers.Remove(CollectionID);
  RefreshCollectionCompressionOffer;
  try
    Collection:=FSystemData.GetCollection(CollectionID,True);
    if not Assigned(Collection) or Collection.InBulkOperation or
      not (isPrivateCollection(Collection.CollectionCode) or isLocalCollection(Collection.CollectionCode)) then Exit;
    // Offer only for a collection whose user already chose compression.
    // Fresh collections never inherit another collection's lossy choice.
    if VarToStr(Collection.GetProperty(PROP_COMPRESSION_PREFERENCES))='' then Exit;
    Options:=Default(TBookCompressionOperationOptions);
    if LoadCollectionCompressionPreferences(TPath.Combine(Settings.DataPath,'compression-work.ini'),'',Collection,Options)<>'' then Exit;
    Key:=CompressionFileKey(VarToStr(Collection.GetProperty(PROP_DATAFILE)));
    if not Assigned(FCompressionOffers) then FCompressionOffers:=TDictionary<Integer,string>.Create;
    FCompressionOffers.AddOrSetValue(CollectionID,Key);
  except on E:Exception do LogDiagnosticError('compression-arrival-offer',E); end;
  RefreshCollectionCompressionOffer;
end;

procedure TfrmMain.RefreshCollectionCompressionOffer;
var Expected:string;
begin
  if Assigned(FCompressionOffer) then FCompressionOffer.Visible:=False;
  if (csDestroying in ComponentState) or not Assigned(FCollection) or
    not Assigned(FCompressionOffers) then Exit;
  if not FCompressionOffers.TryGetValue(FCollection.CollectionID,Expected) then Exit;
  try
    if not SameText(Expected,CompressionFileKey(VarToStr(FCollection.GetProperty(PROP_DATAFILE)))) then
    begin FCompressionOffers.Remove(FCollection.CollectionID); Exit; end;
  except on E:Exception do
    begin FCompressionOffers.Remove(FCollection.CollectionID); LogDiagnosticError('compression-arrival-binding',E); Exit; end;
  end;
  if not Assigned(FCompressionOffer) then
  begin
    FCompressionOffer:=TPanel.Create(Self); FCompressionOffer.Name:='pnCompressionOffer';
    FCompressionOffer.Parent:=Self; FCompressionOffer.BevelOuter:=bvNone; FCompressionOffer.Caption:='';
    FCompressionOffer.Top:=tlbrMain.BoundsRect.Bottom+1; FCompressionOffer.Align:=alTop;
    FCompressionOffer.OnResize:=LayoutCollectionCompressionOffer;
    FCompressionOfferText:=TLabel.Create(Self); FCompressionOfferText.Parent:=FCompressionOffer;
    FCompressionOfferText.Name:='lblCompressionOffer'; FCompressionOfferText.AutoSize:=False;
    FCompressionOfferText.WordWrap:=True; FCompressionOfferText.Layout:=tlCenter;
    FCompressionOfferText.ShowAccelChar:=False;
    FCompressionOfferText.Caption:='Коллекция обновлена. Можно досжать новые и изменившиеся книги.';
    FCompressionOfferAction:=TAction.Create(Self); FCompressionOfferAction.ActionList:=Actions;
    FCompressionOfferAction.Name:='acCompressArrivals'; FCompressionOfferAction.Category:='Коллекция';
    FCompressionOfferAction.Caption:='Сжать новые…';
    FCompressionOfferAction.Hint:='Перед запуском откроются сохранённые настройки сжатия этой коллекции.';
    FCompressionOfferAction.OnExecute:=AcceptCollectionCompressionOffer;
    FCompressionOfferAction.OnUpdate:=CollectionCompressionOfferUpdate;
    FCompressionOfferApply:=TButton.Create(Self); FCompressionOfferApply.Parent:=FCompressionOffer;
    FCompressionOfferApply.Name:='btnCompressArrivals'; FCompressionOfferApply.Action:=FCompressionOfferAction;
    FCompressionOfferApply.ShowHint:=True;
    FCompressionOfferLater:=TButton.Create(Self); FCompressionOfferLater.Parent:=FCompressionOffer;
    FCompressionOfferLater.Name:='btnCompressArrivalsLater'; FCompressionOfferLater.Caption:='Позже';
    FCompressionOfferLater.Hint:='Команда «Сжать новые книги» останется в меню «Коллекция».';
    FCompressionOfferLater.ShowHint:=True; FCompressionOfferLater.OnClick:=DismissCollectionCompressionOffer;
    ApplyMHLControlTheme(FCompressionOffer);
  end;
  LayoutCollectionCompressionOffer(nil);
  CollectionCompressionOfferUpdate(FCompressionOfferAction);
  FCompressionOffer.Visible:=True;
end;

procedure TfrmMain.LayoutCollectionCompressionOffer(Sender:TObject);
var Padding,Gap,RowHeight,ApplyWidth,LaterWidth,TextWidth:Integer; TextRect:TRect;
begin
  if FUpdatingSearchLayout or FCompressionOfferLayout or not Assigned(FCompressionOfferLater) then Exit;
  FCompressionOfferLayout:=True;
  try
    Padding:=MulDiv(10,CurrentPPI,96); Gap:=MulDiv(6,CurrentPPI,96);
    FCompressionOfferText.Canvas.Font.Assign(FCompressionOfferText.Font);
    ApplyWidth:=Max(MulDiv(112,CurrentPPI,96),FCompressionOfferText.Canvas.TextWidth(FCompressionOfferApply.Caption)+2*Padding);
    LaterWidth:=Max(MulDiv(62,CurrentPPI,96),FCompressionOfferText.Canvas.TextWidth(FCompressionOfferLater.Caption)+2*Padding);
    TextWidth:=Max(1,FCompressionOffer.ClientWidth-2*Padding-2*Gap-ApplyWidth-LaterWidth);
    TextRect:=Rect(0,0,TextWidth,0);
    DrawText(FCompressionOfferText.Canvas.Handle,PChar(FCompressionOfferText.Caption),-1,TextRect,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    RowHeight:=Max(MulDiv(30,CurrentPPI,96),TextRect.Height);
    FCompressionOffer.Height:=RowHeight+2*Gap;
    FCompressionOfferText.SetBounds(Padding,Gap,TextWidth,RowHeight);
    FCompressionOfferApply.SetBounds(Padding+TextWidth+Gap,(FCompressionOffer.Height-MulDiv(30,CurrentPPI,96)) div 2,
      ApplyWidth,MulDiv(30,CurrentPPI,96));
    FCompressionOfferLater.SetBounds(FCompressionOfferApply.BoundsRect.Right+Gap,FCompressionOfferApply.Top,
      LaterWidth,FCompressionOfferApply.Height);
  finally FCompressionOfferLayout:=False; end;
end;

procedure TfrmMain.CollectionCompressionOfferUpdate(Sender:TObject);
begin
  TAction(Sender).Enabled:=Assigned(FCollection) and not FCollection.InBulkOperation and
    not (FFormBusy or FStartupLoading or FBookListLoading) and not Assigned(FBookCompressionOperation) and not Assigned(FBookDeletionOperation) and
    not (FCompressionNeedsRecovery or FBookDeletionNeedsRecovery);
end;

procedure TfrmMain.AcceptCollectionCompressionOffer(Sender:TObject);
begin
  RefreshCollectionCompressionOffer;
  if not Assigned(FCompressionOffer) or not FCompressionOffer.Visible then Exit;
  CollectionCompressionOfferUpdate(FCompressionOfferAction);
  if FCompressionOfferAction.Enabled then StartCollectionCompression(True);
end;

procedure TfrmMain.DismissCollectionCompressionOffer(Sender:TObject);
begin
  if Assigned(FCompressionOffers) and Assigned(FCollection) then FCompressionOffers.Remove(FCollection.CollectionID);
  RefreshCollectionCompressionOffer;
end;

procedure TfrmMain.PackCurrentCollection(Sender: TObject);
begin StartCollectionCompression(False); end;

procedure TfrmMain.CreateCompressedCollectionCopy(Sender: TObject);
begin
  if CompressionBlocksCatalogChange then Exit;
  PackCollection(False);
end;

procedure TfrmMain.CompressNewBooks(Sender: TObject);
begin StartCollectionCompression(True); end;

function CompressionContinuationFor(const Collection: IBookCollection; const Info: TCollectionInfo;
  Scope: TCompressionResumeScope; const Options: TBookCompressionOperationOptions;
  const Books: TArray<TBookRecord>): TBookCompressionContinuation;
var Identity: TCollectionPackingRequest;
begin
  Identity:=Default(TCollectionPackingRequest); Identity.SourceID:=Info.ID;
  Identity.CatalogFile:=Settings.ExpandCollectionFileName(VarToStr(Collection.GetProperty(PROP_DATAFILE)));
  Identity.SourceRoot:=Info.GetRootPath;
  Result:=CaptureCompressionContinuation(Identity,Scope,Options,Books);
end;

procedure TfrmMain.StartCollectionCompression(OnlyNew: Boolean; Resume: PBookCompressionContinuation);
var Info:TCollectionInfo; Options:TBookCompressionOperationOptions;
    Personal,Registry,WorkRoot,Warning:string; Required:TArray<string>;
    Operation:TBookCompressionOperation;
    CollectionID:Integer; Request:TBookCompressionContinuation;
begin
  if Assigned(FBookCompressionOperation) then
  begin FBookCompressionProgress.Show; Exit; end;
  if not Assigned(FCollection) or FFormBusy or FStartupLoading or FBookListLoading then Exit;
  if Assigned(FBookDeletionOperation) or FBookDeletionNeedsRecovery or FCompressionNeedsRecovery then
  begin MHLShowInfo('Сначала завершите текущую операцию с файлами книг.'); Exit; end;
  if CheckActiveDownloads then
  begin MHLShowInfo('Дождитесь завершения скачивания книг, затем повторите сжатие.'); Exit; end;
  try
    CollectionID:=FCollection.CollectionID;
    Info:=FSystemData.GetCollectionInfo(CollectionID);
    Personal:=Settings.SystemFileName[sfSystemDB];
    Registry:=TPath.Combine(Settings.DataPath,'compression-work.ini');
    Options:=Default(TBookCompressionOperationOptions);
    Warning:=LoadCollectionCompressionPreferences(Registry,
      TPath.Combine(Info.GetRootPath,'HomeLibre-compression-work'),FCollection,Options);
    if Warning<>'' then MHLShowWarning(Warning);
    if Resume<>nil then
    begin
      Resume^.Identity.CheckIdentity(Settings.ExpandCollectionFileName(
        VarToStr(FCollection.GetProperty(PROP_DATAFILE))),Info.GetRootPath,Info.ID);
      Options:=Resume^.Options;
    end;
    Options.OnlyNew:=OnlyNew;
    if not ChooseSelectedCompressionOptions(Self,0,Options,Resume<>nil) then Exit;
    RememberCollectionCompressionWork(Registry,FCollection,Options);
    Required:=ResolveSelectedCompressionTools(Settings.AppPath,Options);
    if Length(Required)>0 then
    begin
      EnsureProgramUpdateForm;
      var Scope:=crsCollection; if OnlyNew then Scope:=crsNew;
      Request:=CompressionContinuationFor(FCollection,Info,Scope,Options,nil);
      FProgramUpdateForm.RequestComponents(Required,
        'Для сжатия текущей коллекции нужны эти компоненты. После установки вернёмся к выбранным настройкам.',True,
        function:string begin Result:=StoreCompressionContinuation(Settings.SettingsFileName,Request); end);
      Exit;
    end;
    WorkRoot:=Options.WorkRoot;
    Operation:=TBookCompressionOperation.Create(Options,
      function(const Cancelled:TFunc<Boolean>; const Progress:TProc<Int64>):TBookCompressionPlan
      begin Result:=BuildCollectionCompressionPlan(Info,Personal,WorkRoot,Cancelled,Progress); end);
    StartBookCompression(Operation);
    if Assigned(FCompressionOffers) then FCompressionOffers.Remove(CollectionID);
    RefreshCollectionCompressionOffer;
    RecordComponentUse('BookProcessing'); RecordComponentUse('7-Zip');
    if Options.Grayscale or (Options.Profile<>'original') then RecordComponentUse('ImageProcessing');
  except on E:Exception do
    begin LogDiagnosticError('collection-compression-start',E); MHLShowWarning(E.Message); end;
  end;
end;

procedure TfrmMain.CompressionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled:=Assigned(FBookCompressionOperation) or
    (not FFormBusy and not FCompressionNeedsRecovery and not Assigned(FBookDeletionOperation) and
    (SelectedBookForFileAction<>nil));
end;

procedure TfrmMain.CompressSelectedBooks(Sender: TObject);
begin StartSelectedCompression; end;

procedure TfrmMain.StartSelectedCompression(Resume: PBookCompressionContinuation);
var Tree: TBookTree; IDs: TBookIdList; Books: TArray<TBookRecord>;
  Info: TCollectionInfo; Options: TBookCompressionOperationOptions;
  Personal, Registry, Warning: string; Required: TArray<string>; Operation: TBookCompressionOperation;
  Request:TBookCompressionContinuation;
begin
  if Assigned(FBookCompressionOperation) then
  begin FBookCompressionProgress.Show; Exit; end;
  if not Assigned(FCollection) or FFormBusy or FStartupLoading or FBookListLoading then Exit;
  if Assigned(FBookDeletionOperation) or FBookDeletionNeedsRecovery or FCompressionNeedsRecovery then
  begin MHLShowInfo('Сначала завершите текущую операцию с файлами книг.'); Exit; end;
  if CheckActiveDownloads then
  begin MHLShowInfo('Дождитесь завершения скачивания книг, затем повторите сжатие.'); Exit; end;
  if Resume=nil then
  begin
    GetActiveTree(Tree); if not Assigned(Tree) then Exit;
    FillBookIdList(Tree,IDs,False); if Length(IDs)=0 then Exit;
  end;
  try
    Info:=FSystemData.GetCollectionInfo(FCollection.CollectionID);
    if Resume<>nil then
    begin
      Resume^.Identity.CheckIdentity(Settings.ExpandCollectionFileName(
        VarToStr(FCollection.GetProperty(PROP_DATAFILE))),Info.GetRootPath,Info.ID);
      Books:=ResolveCompressionContinuationBooks(Resume^,FCollection);
    end
    else
    begin
      SetLength(Books,Length(IDs));
      for var I:=0 to High(IDs) do
      begin
        if IDs[I].BookKey.DatabaseID<>Info.ID then
          raise EReadError.Create('Для этого сжатия выберите книги одной коллекции.');
        FCollection.GetBookRecord(IDs[I].BookKey,Books[I],False);
        if IDs[I].HasExpectedIdentity and not ReaderBookMatchesExpectedIdentity(
          IDs[I].ExpectedLibID,IDs[I].ExpectedPhysicalIdentity,Books[I],
          VarToStr(FCollection.GetProperty(PROP_SOURCE_LIBRARY))) then
          raise EReadError.Create('Выбранная книга изменилась. Повторите выбор перед сжатием.');
      end;
    end;
    Personal:=Settings.SystemFileName[sfSystemDB];
    Registry:=TPath.Combine(Settings.DataPath,'compression-work.ini');
    Options:=Default(TBookCompressionOperationOptions);
    Warning:=LoadCollectionCompressionPreferences(Registry,
      TPath.Combine(ExtractFileDir(Books[0].GetBookFileName),'HomeLibre-compression-work'),FCollection,Options);
    if Warning<>'' then MHLShowWarning(Warning);
    if Resume<>nil then Options:=Resume^.Options;
    if not ChooseSelectedCompressionOptions(Self,Length(Books),Options,Resume<>nil) then Exit;
    // Remember recovery locations and the collection's explicit choices even
    // when the next step needs to install a missing processing component.
    RememberCollectionCompressionWork(Registry,FCollection,Options);
    Required:=ResolveSelectedCompressionTools(Settings.AppPath,Options);
    if Length(Required)>0 then
    begin
      EnsureProgramUpdateForm;
      Request:=CompressionContinuationFor(FCollection,Info,crsSelected,Options,Books);
      FProgramUpdateForm.RequestComponents(Required,
        'Для сжатия выбранных книг нужны эти компоненты. После установки вернёмся к этим книгам и настройкам.',True,
        function:string begin Result:=StoreCompressionContinuation(Settings.SettingsFileName,Request); end);
      Exit;
    end;
    Operation:=TBookCompressionOperation.Create(Options,
      function(const Cancelled: TFunc<Boolean>; const Progress: TProc<Int64>): TBookCompressionPlan
      begin Result:=BuildSelectedCompressionPlan(Info,Personal,Books,Cancelled,Progress); end);
    StartBookCompression(Operation);
    RecordComponentUse('BookProcessing'); RecordComponentUse('7-Zip');
    if Options.Grayscale or (Options.Profile<>'original') then RecordComponentUse('ImageProcessing');
  except on E:Exception do
    begin LogDiagnosticError('book-compression-start',E); MHLShowWarning(E.Message); end;
  end;
end;

procedure TfrmMain.StartBookCompression(Operation: TBookCompressionOperation);
begin
  FBookCompressionOperation:=Operation;
  try
    FreeAndNil(FBookCompressionProgress);
    FBookCompressionProgress:=TfrmBookCompressionProgress.CreateProgress(Self,StopBookCompression,ReviewBookCompression);
    if not Assigned(FBookCompressionTimer) then
    begin
      FBookCompressionTimer:=TTimer.Create(Self); FBookCompressionTimer.Enabled:=False;
      FBookCompressionTimer.Interval:=120; FBookCompressionTimer.OnTimer:=BookCompressionTick;
    end;
    FBookCompressionProgress.Show;
    Operation.Start; FBookCompressionTimer.Enabled:=True;
  except
    FreeAndNil(FBookCompressionProgress); FreeAndNil(FBookCompressionOperation); raise;
  end;
end;

procedure TfrmMain.StopBookCompression(Sender: TObject);
begin
  if not Assigned(FBookCompressionOperation) then Exit;
  FBookCompressionOperation.RequestStop;
  FBookCompressionProgress.UpdateProgress(FBookCompressionOperation.Status);
end;

procedure TfrmMain.ReviewBookCompression(Decision: TCompressionReview; const BackupFolder: string);
begin
  if Assigned(FBookCompressionOperation) then FBookCompressionOperation.Approve(Decision, BackupFolder);
end;

function TfrmMain.CompressionBlocksCatalogChange(IgnoreTransfer:Boolean): Boolean;
begin
  if Assigned(FLiveFolders) and FLiveFolders.Mutating then
  begin
    StatusMessage := 'Живые папки добавляют книги. Повторите действие после сохранения записей.';
    Exit(True);
  end;
  if not IgnoreTransfer and (FTransferActive or CollectionTransferPending) then
  begin
    Result:=True;
    StatusMessage:='Сначала завершите перенос файлов. Коллекция → Собрать файлы в одну папку…';
    Exit;
  end;
  if Assigned(FCollection) and TLibraryUpdateJournal.HasPendingForCollection(
    TPath.Combine(Settings.DataPath,'LibraryUpdateRecovery'),FCollection.CollectionID) then
  begin
    Result:=True; StatusMessage:='Сначала завершите восстановление обновления. Перезапустите программу и проверьте отчёт.';
    Exit;
  end;
  Result:=Assigned(FBookCompressionOperation) or FCompressionNeedsRecovery;
  if not Result then Exit;
  StatusMessage:='Сначала завершите сжатие книг. Просматривать каталог и читать книги можно.';
  if Assigned(FBookCompressionProgress) then
  begin FBookCompressionProgress.Show; FBookCompressionProgress.BringToFront; end;
end;

procedure TfrmMain.CheckCompressionRecovery;
var Options: TBookCompressionOperationOptions; Seen: Boolean;
begin
  if Assigned(FBookCompressionOperation) or Assigned(FBookDeletionOperation) then Exit;
  try
    Options:=Default(TBookCompressionOperationOptions);
    LoadCompressionPreferences(TPath.Combine(Settings.DataPath,'compression-work.ini'),'',Options);
    for var Root in CompressionWorkRoots(TPath.Combine(Settings.DataPath,'compression-work.ini')) do
    begin
      Options.WorkRoot:=Root;
      Seen:=False;
      for var Attempt in FCompressionRecoveryAttempted do if Attempt=Root then Seen:=True;
      if Seen or ((Length(TBookCompressionJob.Pending(CompressionQueueRoot(Options)))=0) and
        not CompressionHasAbandonedPreparation(Options)) then Continue;
      FCompressionRecoveryAttempted:=FCompressionRecoveryAttempted+[Root];
      StartBookCompression(TBookCompressionOperation.Recover(Options)); Exit;
    end;
  except on E:Exception do
    begin FCompressionNeedsRecovery:=True; LogDiagnosticError('book-compression-recovery',E); end;
  end;
end;

procedure TfrmMain.BookCompressionTick(Sender: TObject);
var State: TBookCompressionOperationStatus; RefreshError: string;
begin
  if not Assigned(FBookCompressionOperation) then Exit;
  State:=FBookCompressionOperation.Status;
  FBookCompressionProgress.UpdateProgress(State);
  if not (State.Finished or State.AwaitingRefresh) then Exit;
  if FStartupLoading or FBookListLoading or FFormBusy then Exit;
  FBookCompressionTimer.Enabled:=False;
  if State.Finished then FBookCompressionOperation.WaitFor;
  RefreshError:='';
  try
    if State.ChangedFiles>0 then
    begin
      FSystemData.ClearCollectionCache;
      if Assigned(FCollection) then
      begin
        FCollection:=FSystemData.GetCollection(FCollection.CollectionID,True);
        FBookListCancelled:=False;
        RefreshBookMetadataViews(FCollection.CollectionID);
        if FBookListCancelled then
          raise EAbort.Create('Обновление списка книг отменено.');
      end;
    end;
    if State.Finished then FBookCompressionOperation.AcknowledgeCompletedJobs;
  except on E:Exception do
    begin
      RefreshError:='Файлы обработаны, но обновление окна не завершено. Журнал сохранён для следующего запуска. '+E.Message;
      LogDiagnosticError('book-compression-refresh',E);
    end;
  end;
  if State.AwaitingRefresh then
  begin
    FBookCompressionOperation.ConfirmRefresh(RefreshError);
    FBookCompressionTimer.Enabled:=True;
    Exit;
  end;
  State:=FBookCompressionOperation.Status;
  FCompressionNeedsRecovery:=(Length(TBookCompressionJob.Pending(FBookCompressionOperation.QueueRoot))>0) or
    (State.PendingJob<>'') or (RefreshError<>'');
  if State.Error<>'' then LogDiagnosticMessage('book-compression',State.Error);
  if State.Warning<>'' then LogDiagnosticMessage('book-compression-warning',State.Warning);
  FreeAndNil(FBookCompressionOperation);
  FBookCompressionProgress.ShowResult(State,RefreshError);
  StatusMessage:=State.Stage;
  if not State.EstimateOnly and State.SavingsKnown then
    if State.SavedBytes >= State.BackupBytes then
      StatusMessage:=StatusMessage+' Освобождено: '+BookCacheSizeText(State.SavedBytes-State.BackupBytes)
    else StatusMessage:=StatusMessage+' Занято дополнительно: '+BookCacheSizeText(State.BackupBytes-State.SavedBytes);
  if FCloseAfterCompression then
  begin FCloseAfterCompression:=False; PostMessage(Handle,WM_CLOSE,0,0); end
  else if (State.Error='') and (RefreshError='') then CheckCompressionRecovery;
end;

function ChoosePackingImageProfile(Owner: TForm; out Profile: TPackingImageProfile; out Grayscale: Boolean): Boolean;
const ChoiceBase = 100;
var Dialog: TTaskDialog; Button: TTaskDialogButtonItem;
begin
  Result:=False;
  Profile:=pipOriginal;
  Grayscale:=False;
  Dialog:=TTaskDialog.Create(Owner);
  try
    Dialog.Caption:='Сжатие коллекции';
    Dialog.Title:='Как сжать отдельную копию коллекции?';
    Dialog.Text:='Исходные книги и каталог сохранятся. Сжатие иллюстраций доступно в FB2, EPUB, ODT, DOCX и CBZ. '+
      '«Максимальная экономия» также упрощает фон подходящих сканов DjVu. Неподдерживаемые ресурсы сохраняются.';
    Dialog.Flags:=[tfUseCommandLinks,tfAllowDialogCancellation];
    Dialog.CommonButtons:=[tcbCancel];
    Dialog.VerificationText:='Переводить поддерживаемые иллюстрации в оттенки серого';
    for var Choice:=Low(TPackingImageProfile) to High(TPackingImageProfile) do
    begin
      Button:=TTaskDialogButtonItem(Dialog.Buttons.Add);
      Button.Caption:=PackingImageProfileCaption(Choice);
      Button.ModalResult:=ChoiceBase+Ord(Choice);
      Button.Default:=Choice=pipOriginal;
      case Choice of
        pipOriginal: Button.CommandLinkHint:='Сохранить содержимое книг и качество изображений. Попробовать уплотнить общие архивы.';
        pipBalanced: Button.CommandLinkHint:='Уменьшить размер крупных иллюстраций с умеренным сжатием.';
        pipEconomy: Button.CommandLinkHint:='Сжать иллюстрации сильнее. Размер и детализация могут уменьшиться.';
        pipMaximum: Button.CommandLinkHint:='Сильнее уменьшить крупные иллюстрации и детализацию фона '+
          'подходящих сканов DjVu. Мелкие детали могут стать хуже видны.';
        pipJpegXL: Button.CommandLinkHint:='Сжать подходящие JPEG в FB2, EPUB и PDF с побайтовым восстановлением. '+
          'Упаковка может занять больше времени.';
      end;
    end;
    if Dialog.Execute(Owner.Handle) and
      InRange(Dialog.ModalResult,ChoiceBase,ChoiceBase+Ord(High(TPackingImageProfile))) then
    begin
      Profile:=TPackingImageProfile(Dialog.ModalResult-ChoiceBase);
      Grayscale:=PackingReducesImageQuality(Profile) and (tfVerificationFlagChecked in Dialog.Flags);
      Result:=True;
    end;
  finally Dialog.Free; end;
end;

procedure TfrmMain.PackCollection(UpdateFromInpx: Boolean; Resume: PCollectionPackingRequest);
var Options: TCollectionPackingOptions; Required: TArray<string>;
  Picker: TFileOpenDialog; Progress: TfrmCollectionPackingProgress;
  Snapshot: TCollectionPackingSnapshot; Status: TCollectionPackingStatus;
  BaseName, Summary, Inpx, UpdateRoot: string; NewID, Suffix: Integer;
  Source: IBookCollection; Request: TCollectionPackingRequest;
  SavedProfile: TPackingImageProfile; SavedGrayscale, OpenUpdatedBooks: Boolean;
begin
  if Assigned(FBookCompressionOperation) or FCompressionNeedsRecovery then
  begin MHLShowInfo('Сначала завершите сжатие выбранных книг.'); Exit; end;
  if ((Resume=nil) and not Assigned(FCollection)) or FFormBusy or FStartupLoading or FBookListLoading then Exit;
  if CheckActiveDownloads then
  begin
    MessageDlg('Дождитесь завершения скачивания книг и снова откройте сжатие коллекции.',mtInformation,[mbOK],0);
    Exit;
  end;

  Options:=Default(TCollectionPackingOptions);
  FFormBusy:=True; NewID:=INVALID_COLLECTION_ID; OpenUpdatedBooks:=False;
  try
    try
      Source:=FCollection;
      if Resume<>nil then Source:=FSystemData.GetCollection(Resume^.SourceID);
      if not Assigned(Source) then raise Exception.Create('Исходная коллекция больше недоступна.');
      Options.CatalogFile:=Source.GetProperty(PROP_DATAFILE);
      Options.PersonalFile:=Settings.SystemFileName[sfSystemDB];
      Options.SourceRoot:=Source.CollectionRoot;
      Options.SourceID:=Source.CollectionID;
      if UpdateFromInpx then BaseName:=Source.CollectionDisplayName+' (обновление INPX)'
      else BaseName:=Source.CollectionDisplayName+' (сжатая копия)';
      if Resume<>nil then
      begin
        Resume^.CheckIdentity(Options.CatalogFile,Options.SourceRoot,Options.SourceID);
        Options.OutputRoot:=Resume^.OutputRoot;
        Options.ImageProfile:=Resume^.ImageProfile;
        Options.ImageGrayscale:=Resume^.ImageGrayscale;
        Inpx:=Resume^.Inpx; UpdateRoot:=Resume^.UpdateRoot;
        if TryReadPackingImageProfile(Options.OutputRoot,SavedProfile,SavedGrayscale) then
        begin
          if (SavedProfile<>Options.ImageProfile) or (SavedGrayscale<>Options.ImageGrayscale) then
            raise Exception.Create('Профиль в выбранной папке изменился. Начните сжатие заново.');
        end
        else if UpdateFromInpx then
          raise Exception.Create('В папке коллекции отсутствует описание сжатой копии.');
      end
      else
      begin
        if UpdateFromInpx then
        begin
          Picker:=TFileOpenDialog.Create(Self);
          try
            Picker.Title:='Выберите INPX для обновления сжатой коллекции';
            Picker.Options:=[fdoForceFileSystem,fdoFileMustExist,fdoPathMustExist];
            with Picker.FileTypes.Add do begin DisplayName:='Каталог книг (*.inpx)'; FileMask:='*.inpx'; end;
            if not Picker.Execute(Handle) then Exit;
            Inpx:=Picker.FileName;
          finally Picker.Free; end;
          Options.OutputRoot:=Options.SourceRoot;
        end;
        Picker:=TFileOpenDialog.Create(Self);
        try
          Picker.Options:=[fdoPickFolders,fdoForceFileSystem,fdoPathMustExist];
          if UpdateFromInpx then
          begin
            Picker.Title:='Выберите папку с книгами и архивами обновления';
            Picker.DefaultFolder:=ExtractFileDir(Inpx);
          end
          else Picker.Title:='Выберите пустую папку или папку ранее начатой сжатой копии';
          if not Picker.Execute(Handle) then Exit;
          if UpdateFromInpx then UpdateRoot:=Picker.FileName
          else Options.OutputRoot:=Picker.FileName;
        finally Picker.Free; end;
        if not TryReadPackingImageProfile(Options.OutputRoot,Options.ImageProfile,Options.ImageGrayscale) then
        begin
          if UpdateFromInpx then raise Exception.Create('В папке коллекции отсутствует описание сжатой копии.');
          if not ChoosePackingImageProfile(Self,Options.ImageProfile,Options.ImageGrayscale) then Exit;
        end;
      end;
      Required:=ResolvePackingTools(Settings.AppPath,Options);
      if Length(Required)>0 then
      begin
        if Resume<>nil then
          raise Exception.Create('После перезапуска недоступны компоненты: '+string.Join(', ',Required)+'. Повторите установку и сжатие.');
        Request:=Default(TCollectionPackingRequest);
        Request.SourceID:=Options.SourceID;
        Request.CatalogFile:=Options.CatalogFile;
        Request.SourceRoot:=Options.SourceRoot;
        Request.OutputRoot:=Options.OutputRoot;
        Request.Inpx:=Inpx; Request.UpdateRoot:=UpdateRoot;
        Request.ImageProfile:=Options.ImageProfile;
        Request.ImageGrayscale:=Options.ImageGrayscale;
        Request.CaptureIdentity;
        EnsureProgramUpdateForm;
        FProgramUpdateForm.RequestComponents(Required,
          'Сжатие коллекции. '+PackingImageProfileCaption(Options.ImageProfile,Options.ImageGrayscale)+
          '. После установки вернёмся к проверке перед сжатием.',True,
          function: string
          begin Result:=StorePackingContinuation(Settings.SettingsFileName,Request); end);
        Exit;
      end;
      UpdatePositions;
      Options.DisplayName:=BaseName; Suffix:=1;
      while FSystemData.HasCollectionWithProp(PROP_DISPLAYNAME,Options.DisplayName) do
      begin
        Inc(Suffix);
        Options.DisplayName:=BaseName+' '+IntToStr(Suffix);
      end;
      Progress:=TfrmCollectionPackingProgress.Create(Self);
      try Snapshot:=Progress.Execute(Options,True,Inpx,UpdateRoot);
      finally Progress.Free; end;
      try
        Status:=Snapshot.Status;
        Summary:=PackingImageProfileCaption(Options.ImageProfile,Options.ImageGrayscale)+'.'+sLineBreak+
          Format('Записей с файлами: %d. Без файла: %d.'+sLineBreak+
          'Архивы и файлы: %s → %s.'+sLineBreak+
          'Повторно использовано архивов и файлов: %d.',
          [Status.BooksDone,Status.Unavailable,PackingSize(Status.InputBytes),
           PackingSize(Status.OutputBytes),Status.Reused]);
        Summary:=Summary+sLineBreak+'Счётчики записей включают личные карточки и дополнительные копии книг.';
        RecordComponentUse('BookProcessing');
        RecordComponentUse('7-Zip');
        if Options.ImageProfile=pipJpegXL then
        begin
          RecordComponentUse(JPEG_XL_ENCODER_COMPONENT);
          RecordComponentUse('JPEG XL');
          Summary:=Summary+sLineBreak+Format('Записей со сжатыми JPEG: %d.',[Status.ImageBooksOptimized]);
        end
        else if PackingReducesImageQuality(Options.ImageProfile) then
        begin
          RecordComponentUse('ImageProcessing');
          Summary:=Summary+sLineBreak+Format('Записей со сжатыми иллюстрациями: %d.',[Status.ImageBooksOptimized]);
          if Status.ImageBooksSkipped>0 then
            Summary:=Summary+sLineBreak+Format('Не удалось обработать иллюстрации в %d записях. В копии сохранены исходные файлы.',
              [Status.ImageBooksSkipped]);
          if Options.ImageGrayscale then
            Summary:=Summary+sLineBreak+'Преобразование применяется к поддерживаемым изображениям, когда копия книги или архива становится меньше.';
        end;
        if UpdateFromInpx then
        begin
          var Choice:=TTaskDialog.Create(Self);
          try
            Choice.Caption:='Обновление коллекции';
            Choice.Title:='Готова отдельная коллекция «'+Options.DisplayName+'»';
            Choice.Text:=Summary;
            Choice.CommonButtons:=[tcbCancel];
            Choice.Flags:=[tfUseCommandLinks,tfAllowDialogCancellation];
            var Button:=TTaskDialogButtonItem(Choice.Buttons.Add);
            Button.Caption:='Добавить и открыть коллекцию'; Button.ModalResult:=mrYes; Button.Default:=True;
            Button:=TTaskDialogButtonItem(Choice.Buttons.Add);
            Button.Caption:='Добавить коллекцию и показать новые книги'; Button.ModalResult:=mrRetry;
            if Choice.Execute(Handle) and (Choice.ModalResult in [mrYes,mrRetry]) then
            begin
              NewID:=Snapshot.RegisterNew(FSystemData);
              OpenUpdatedBooks:=Choice.ModalResult=mrRetry;
            end;
          finally Choice.Free; end;
        end
        else if MessageDlg(Summary+sLineBreak+sLineBreak+
          'Добавить и открыть отдельную коллекцию «'+Options.DisplayName+'»?',mtConfirmation,[mbYes,mbNo],0)=mrYes then
          NewID:=Snapshot.RegisterNew(FSystemData);
      finally Snapshot.Free; end;
    except
      on E:EAbort do Exit;
      on E:Exception do
        MessageDlg('Сжатую копию не удалось открыть.'+sLineBreak+E.Message,mtError,[mbOK],0);
    end;
  finally FFormBusy:=False; end;
  if NewID>0 then
  begin
    Settings.ActiveCollection:=NewID;
    NotifyFavoriteCatalogChanged(TArray<Integer>.Create(NewID));
    InitCollection;
    if OpenUpdatedBooks then ShowUpdatedBooks(NewID);
  end;
end;

procedure TfrmMain.ResumePacking(var Message: TMessage);
var Request: TCollectionPackingRequest; Argument: string;
begin
  if Application.Terminated or (csDestroying in ComponentState) then Exit;
  try
    for var I:=ParamCount downto 1 do
    begin
      Argument:=ParamStr(I);
      if not Argument.StartsWith(PACKING_RESUME_SWITCH) then Continue;
      if TakePackingContinuation(Settings.SettingsFileName,Argument,Request) then
        PackCollection(Request.Inpx<>'',@Request);
      Break;
    end;
  except
    on E: Exception do
    begin LogDiagnosticError('packing-resume',E); MHLShowError(E.Message); end;
  end;
end;

procedure TfrmMain.ResumeBookCompression(var Message: TMessage);
var Request:TBookCompressionContinuation;
begin
  if Application.Terminated or (csDestroying in ComponentState) then Exit;
  try
    for var I:=ParamCount downto 1 do
      if ParamStr(I).StartsWith(BOOK_COMPRESSION_RESUME_SWITCH) then
      begin
        if TakeCompressionContinuation(Settings.SettingsFileName,ParamStr(I),Request) then
          case Request.Scope of
            crsCollection:StartCollectionCompression(False,@Request);
            crsNew:StartCollectionCompression(True,@Request);
            crsSelected:StartSelectedCompression(@Request);
          end;
        Break;
      end;
  except on E:Exception do
    begin LogDiagnosticError('book-compression-resume',E); MHLShowError(E.Message); end;
  end;
end;

procedure TfrmMain.ResumeLibraryUpdate(var Message:TMessage);
var Restart:ILibraryUpdateRestart;
begin
  if Application.Terminated or (csDestroying in ComponentState) then Exit;
  try
    for var I:=ParamCount downto 1 do
      if ParamStr(I).StartsWith(LIBRARY_UPDATE_RESUME_SWITCH) then
      begin
        Restart:=TakeLibraryUpdateRestart(Settings.LibraryUpdateWorkPath,ParamStr(I));
        if Assigned(Restart) then OpenLibraryUpdateSources(Restart);
        Break;
      end;
  except on E:Exception do
    begin LogDiagnosticError('library-update-resume',E); MHLShowError(E.Message); end;
  end;
end;

procedure TfrmMain.ResumeSqlCatalogue(var Message: TMessage);
begin
  if FSqlCatalogueResumed or Application.Terminated or (csDestroying in ComponentState) then Exit;
  FSqlCatalogueResumed:=True;
  ImportSqlCatalogueClick(nil);
end;

function TfrmMain.CollectionTransferPending:Boolean;
begin
  Result:=FTransferRegistryError<>''; if Result or not Assigned(FCollection) then Exit;
  for var CID in FTransferPending do if CID=FCollection.CollectionID then Exit(True);
end;

procedure TfrmMain.LoadCollectionTransferState;
begin
  FTransferPending:=nil; FTransferRegistryError:='';
  try
    for var Item in RegisteredCollectionTransfers(Settings.SystemFileName[sfSystemDB]) do
    begin
      var N:=Length(FTransferPending); SetLength(FTransferPending,N+1); FTransferPending[N]:=Item.CollectionID;
    end;
  except on E:Exception do FTransferRegistryError:=E.Message; end;
end;

function TfrmMain.DownloadManagerBusy:Boolean;
begin
  // The queue manager stays allocated for restart after Execute completes.
  // Keep blocking through its actual thread cleanup, not through object retention.
  Result:=Assigned(FDMThread) and (WaitForSingleObject(FDMThread.Handle,0)<>WAIT_OBJECT_0);
end;

function TfrmMain.TransferApplicationReady:Boolean;
begin
  Result:=Assigned(FCollection) and not FFormBusy and not FStartupLoading and not FBookListLoading and
    not Assigned(FBookCompressionOperation) and not Assigned(FBookDeletionOperation) and
    not FBookDeletionNeedsRecovery and not FCompressionNeedsRecovery and not DownloadManagerBusy and
    not FPendingReaderSaved and not ReaderPreparationsPending(Self) and not ReaderSessionRunnersPending(Self);
  if Result then
    for var I:=0 to Screen.FormCount-1 do if Screen.Forms[I] is TfrmReaderHost then Exit(False);
end;

procedure TfrmMain.CollectionTransferCleanupTick(Sender:TObject);
begin
  // No review hashing or work-directory enumeration on the startup/UI thread.
  if FTransferCleanup=nil then
  begin
    FTransferCleanupTimer.Interval:=1000;
    if FTransferActive or FFormBusy or FStartupLoading or (Application.ModalLevel>0) then Exit;
    if Assigned(FCollection) and not TransferApplicationReady then Exit;
    FTransferCleanup:=TTransferCleanupWorker.Create(Settings.SystemFileName[sfSystemDB]);
    FTransferCleanup.Start;
  end
  else if FTransferCleanup.Done then
  begin
    var Outcome:=FTransferCleanup.Outcome;
    FreeAndNil(FTransferCleanup); FreeAndNil(FTransferCleanupTimer);
    if Outcome.FilesRemoved>0 then
      StatusMessage:=Format('Удалено временных рабочих файлов переноса: %d.',[Outcome.FilesRemoved])
    else if Outcome.Warning<>'' then
      StatusMessage:='Уборка рабочих снимков переноса отложена: '+Outcome.Warning;
  end;
end;

procedure TfrmMain.ShowCollectionTransfer(Sender:TObject);
begin
  if FTransferActive or CompressionBlocksCatalogChange(True) or not Assigned(FCollection) then Exit;
  if isOnlineCollection(FCollection.CollectionCode) then
  begin StatusMessage:='Перенос доступен для локальной коллекции.'; Exit; end;
  if not TransferApplicationReady then
  begin
    Application.MessageBox('Дождитесь загрузки каталога и завершения заданий. Закройте читалки, открытые из HomeLibre, затем повторите перенос.',
      'Перенос файлов коллекции',MB_OK or MB_ICONINFORMATION); Exit;
  end;
  LoadCollectionTransferState;
  if FTransferRegistryError<>'' then
  begin Application.MessageBox(PChar('Не удалось прочитать состояние переноса: '+FTransferRegistryError),'HomeLibre',MB_OK or MB_ICONERROR); Exit; end;
  var Info:=FSystemData.GetCollectionInfo(FCollection.CollectionID);
  var Pending:=Default(TRegisteredCollectionTransfer);
  for var Item in RegisteredCollectionTransfers(Settings.SystemFileName[sfSystemDB]) do
    if Item.CollectionID=Info.ID then begin Pending:=Item; Break; end;
  FTransferActive:=True;
  try
    frm_CollectionTransfer.ShowCollectionTransfer(Self,Info,Settings.SystemFileName[sfSystemDB],Pending,
      procedure begin CloseCollection; FSystemData.ClearCollectionCache; end,
      procedure
      begin
        FSystemData.ClearCollectionCache; Settings.ActiveCollection:=Info.ID; InitCollection;
        NotifyFavoriteCatalogChanged(TArray<Integer>.Create(Info.ID)); LoadCollectionTransferState;
      end,
      function:Boolean begin Result:=TransferApplicationReady; end);
  finally FTransferActive:=False; LoadCollectionTransferState; end;
end;

procedure TfrmMain.CollectionTransferNotice(Sender:TObject);
begin
  if (FTransferResumeID<0) or not TransferApplicationReady or FTransferActive then Exit;
  if FTransferResumeID>0 then
  begin
    TTimer(Sender).Enabled:=False; FTransferResumeID:=0; TTimer(Sender).Free;
    ShowCollectionTransfer(nil); Exit;
  end;
  if FTransferRegistryError<>'' then
  begin
    TTimer(Sender).Enabled:=False; TTimer(Sender).Free;
    Application.MessageBox(PChar('Не удалось проверить незавершённые переносы: '+FTransferRegistryError),
      'HomeLibre',MB_OK or MB_ICONWARNING); Exit;
  end;
  var Pending:TArray<TRegisteredCollectionTransfer>;
  try Pending:=RegisteredCollectionTransfers(Settings.SystemFileName[sfSystemDB]);
  except
    on E:Exception do
    begin
      TTimer(Sender).Enabled:=False; TTimer(Sender).Free; LoadCollectionTransferState;
      Application.MessageBox(PChar('Не удалось прочитать незавершённый перенос: '+E.Message),'HomeLibre',MB_OK or MB_ICONWARNING); Exit;
    end;
  end;
  if Length(Pending)=0 then begin TTimer(Sender).Free; Exit; end;
  TTimer(Sender).Enabled:=False;
  var Question:=CreateMessageDialog('Есть незавершённый перенос файлов.'+sLineBreak+
    'Назначение: '+Pending[0].Destination+sLineBreak+sLineBreak+'Продолжить сейчас?',
    mtConfirmation,[mbYes,mbNo],mbNo,['Продолжить','Позже']);
  var Answer:Integer;
  FTransferResumeID:=-1;
  try
    Question.Name:='CollectionTransferResumeQuestion'; Question.Caption:='HomeLibre — незавершённый перенос';
    ApplyMHLControlTheme(Question); Answer:=Question.ShowModal;
  finally FTransferResumeID:=0; Question.Free; end;
  if Answer<>mrYes then
  begin TTimer(Sender).Free; Exit; end;
  FTransferResumeID:=Pending[0].CollectionID;
  if Settings.ActiveCollection<>FTransferResumeID then
  begin Settings.ActiveCollection:=FTransferResumeID; InitCollection; end;
  TTimer(Sender).Enabled:=True;
end;

procedure TfrmMain.ShowCatalogSources(Sender: TObject);
var Dialog: TfrmCatalogSources; Changed, MetadataChanged, TransferRequested: Boolean; CollectionID: Integer;
  Required: string;
begin
  if CollectionTransferPending then begin ShowCollectionTransfer(Sender); Exit; end;
  if CompressionBlocksCatalogChange then Exit;
  if not Assigned(FCollection) then Exit;
  if isOnlineCollection(FCollection.CollectionCode) then
  begin
    Application.MessageBox('Источники и объединение доступны для локальных коллекций.', 'HomeLibre', MB_OK or MB_ICONINFORMATION);
    Exit;
  end;
  CollectionID:=FCollection.CollectionID;
  Dialog := TfrmCatalogSources.CreateForCollection(Self,FCollection);
  try Dialog.ShowModal; Changed := Dialog.CatalogChanged; MetadataChanged:=Dialog.MetadataChanged;
    Required:=Dialog.RequiredComponent; TransferRequested:=Dialog.TransferRequested;
  finally Dialog.Free; end;
  if Changed then
  begin
    NotifyFavoriteCatalogChanged(TArray<Integer>.Create(FCollection.CollectionID));
    FCollection := FSystemData.GetCollection(Settings.ActiveCollection,True);
    InitCollection;
  end
  else if MetadataChanged then RefreshBookMetadataViews(CollectionID);
  if Required<>'' then RequestOptionalComponent(Required);
  if TransferRequested then ShowCollectionTransfer(Sender);
end;

procedure TfrmMain.UpdateThemeToolbar;
var I, ButtonBottom, DesiredHeight: Integer;
begin
  // Measure native buttons only after their complete scaling pass.
  if FUpdatingSearchLayout then Exit;
  if Assigned(tlbrMain) and tlbrMain.HandleAllocated then
  begin
    // Native image/style scaling can make a button taller than the scaled
    // designed row. Preserve the base row while fitting its actual buttons.
    ButtonBottom := 0;
    for I := 0 to tlbrMain.ButtonCount - 1 do
      if tlbrMain.Buttons[I].Visible then
        ButtonBottom := Max(ButtonBottom, tlbrMain.Buttons[I].BoundsRect.Bottom);
    DesiredHeight := Max(MulDiv(44, tlbrMain.CurrentPPI, 96),
      ButtonBottom + tlbrMain.Height - tlbrMain.ClientHeight);
    if tlbrMain.Height <> DesiredHeight then tlbrMain.Height := DesiredHeight;
  end;
  if not Assigned(FThemeToolbar) then Exit;
  FThemeToolbar.SetBounds(ClientWidth-FThemeToolbar.Width-MulDiv(3,CurrentPPI,96),
    tlbrMain.Top,FThemeToolbar.Width,tlbrMain.Height);
  FThemeToolbar.Visible:=tlbrMain.Visible;
  FThemeToolbar.BringToFront;
end;

procedure TfrmMain.Resize;
begin
  inherited;
  UpdateThemeToolbar;
  UpdateSearchBookLayout;
  BookViewResize(nil);
end;

procedure ResumeMainScaleAlignment(var Controls: TList<TWinControl>);
  procedure Resume(Index: Integer);
  begin
    if Index>=Controls.Count then Exit;
    // Parents settle their final bounds before deferred child alignment.
    try Controls[Index].EnableAlign;
    finally Resume(Index+1); end;
  end;
begin
  if not Assigned(Controls) then Exit;
  try Resume(0);
  finally
    try
      // Keep descendants locked until every final alignment has completed.
      for var I:=Controls.Count-1 downto 0 do Controls[I].UnlockDrawing;
    finally FreeAndNil(Controls); end;
  end;
end;

function SuspendMainScaleAlignment(Root: TWinControl): TList<TWinControl>;
  procedure Suspend(Control: TWinControl);
  begin
    Result.Add(Control);
    Control.DisableAlign;
    // VCL retains this lock across native handle recreation during DPI changes.
    Control.LockDrawing;
    for var I:=0 to Control.ControlCount-1 do
      if Control.Controls[I] is TWinControl then Suspend(TWinControl(Control.Controls[I]));
  end;
begin
  Result:=TList<TWinControl>.Create;
  try Suspend(Root);
  except ResumeMainScaleAlignment(Result); raise; end;
end;

procedure TfrmMain.ChangeScale(M, D: Integer; IsDpiChange: Boolean);
var WasUpdating, WasSettingHeight: Boolean; ScaleControls: TList<TWinControl>;
begin
  // Resize can run before VCL has scaled the child labels and edits. Keep
  // their category height intact until this complete scaling pass finishes.
  ScaleControls:=nil;
  WasUpdating := FUpdatingSearchLayout;
  FUpdatingSearchLayout := True;
  WasSettingHeight := FInSetInfoPanelHeight;
  FInSetInfoPanelHeight := True;
  if not WasUpdating then
  begin
    BatchInfoPanels(True);
  end;
  try
    if not WasUpdating then ScaleControls:=SuspendMainScaleAlignment(Self);
    inherited ChangeScale(M, D, IsDpiChange);
  finally
    try
      if not WasUpdating then
        try ResumeMainScaleAlignment(ScaleControls);
        finally BatchInfoPanels(False); end;
    finally
      FInSetInfoPanelHeight := WasSettingHeight;
      FUpdatingSearchLayout := WasUpdating;
    end;
  end;
  if not WasUpdating then
  begin
    UpdateThemeToolbar;
    UpdateSearchBookLayout;
    UpdateWindowsThemeOfferLayout;
    LayoutCollectionCompressionOffer(nil);
    BookViewResize(nil);
  end;
end;

procedure TfrmMain.ScaleForPPI(NewPPI: Integer);
var WasUpdating, WasSettingHeight: Boolean; ScaleControls: TList<TWinControl>;
begin
  // Defer nested alignment until VCL has scaled all child bounds and fonts.
  // Explicit ScaleForPPI also restores anchors/fonts after ChangeScale.
  // Measure the final controls once, as with a monitor DPI transition.
  ScaleControls:=nil;
  WasUpdating := FUpdatingSearchLayout;
  FUpdatingSearchLayout := True;
  WasSettingHeight := FInSetInfoPanelHeight;
  FInSetInfoPanelHeight := True;
  if not WasUpdating then
  begin
    BatchInfoPanels(True);
  end;
  try
    if not WasUpdating then ScaleControls:=SuspendMainScaleAlignment(Self);
    inherited ScaleForPPI(NewPPI);
  finally
    try
      if not WasUpdating then
        try ResumeMainScaleAlignment(ScaleControls);
        finally BatchInfoPanels(False); end;
    finally
      FInSetInfoPanelHeight := WasSettingHeight;
      FUpdatingSearchLayout := WasUpdating;
    end;
  end;
  if not WasUpdating then
  begin
    UpdateThemeToolbar;
    UpdateSearchBookLayout;
    UpdateWindowsThemeOfferLayout;
    LayoutCollectionCompressionOffer(nil);
    BookViewResize(nil);
  end;
end;

procedure TfrmMain.UpdateWindowsThemeOfferLayout;
var PPI, Padding, Gap, AvailableWidth, TextWidth, ApplyWidth, DismissWidth,
  ButtonHeight, RowHeight, ContentWidth: Integer; TextBounds: TRect;
begin
  if FUpdatingSearchLayout or FUpdatingWindowsThemeOfferLayout or
    not Assigned(FWindowsThemeOfferText) then Exit;
  FUpdatingWindowsThemeOfferLayout:=True;
  try
    // Explicit VCL scaling updates the final child font before the monitor PPI.
    PPI:=FWindowsThemeOfferText.Font.PixelsPerInch;
    Padding:=MulDiv(12,PPI,96); Gap:=MulDiv(8,PPI,96);
    AvailableWidth:=Max(1,FWindowsThemeOffer.ClientWidth-2*Padding);
    FWindowsThemeOfferText.Canvas.Font.Assign(FWindowsThemeOfferText.Font);
    ApplyWidth:=Max(MulDiv(144,PPI,96),
      FWindowsThemeOfferText.Canvas.TextWidth(FWindowsThemeOfferApply.Caption)+2*Padding);
    DismissWidth:=MulDiv(32,PPI,96);
    ButtonHeight:=Max(MulDiv(30,PPI,96),
      FWindowsThemeOfferText.Canvas.TextHeight('Mg')+MulDiv(12,PPI,96));
    TextWidth:=Min(FWindowsThemeOfferText.Canvas.TextWidth(FWindowsThemeOfferText.Caption),
      Max(1,AvailableWidth-ApplyWidth-DismissWidth-2*Gap));
    TextBounds:=Rect(0,0,TextWidth,0);
    DrawText(FWindowsThemeOfferText.Canvas.Handle,PChar(FWindowsThemeOfferText.Caption),-1,
      TextBounds,DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    RowHeight:=Max(ButtonHeight,TextBounds.Height);
    ContentWidth:=TextWidth+ApplyWidth+DismissWidth+2*Gap;
    FWindowsThemeOffer.Height:=Max(MulDiv(42,PPI,96),RowHeight+2*Gap);
    FWindowsThemeOfferContent.SetBounds(FWindowsThemeOffer.ClientWidth-Padding-ContentWidth,
      (FWindowsThemeOffer.ClientHeight-RowHeight) div 2,ContentWidth,RowHeight);
    FWindowsThemeOfferText.SetBounds(0,0,TextWidth,RowHeight);
    FWindowsThemeOfferApply.SetBounds(TextWidth+Gap,(RowHeight-ButtonHeight) div 2,ApplyWidth,ButtonHeight);
    FWindowsThemeOfferDismiss.SetBounds(TextWidth+Gap+ApplyWidth+Gap,
      (RowHeight-ButtonHeight) div 2,DismissWidth,ButtonHeight);
  finally FUpdatingWindowsThemeOfferLayout:=False; end;
end;

procedure TfrmMain.WindowsThemeOfferResize(Sender: TObject);
begin
  UpdateWindowsThemeOfferLayout;
end;

procedure TfrmMain.UpdateWindowsThemeOffer(WindowsDark: Boolean);
begin
  if not WindowsDark then Settings.WindowsDarkThemeOfferDismissed:=False;
  if not MHLShouldOfferWindowsDarkTheme(WindowsDark,Settings.DarkTheme,Settings.WindowsDarkThemeOfferDismissed) then
  begin
    if Assigned(FWindowsThemeOffer) then FWindowsThemeOffer.Visible:=False;
    Exit;
  end;
  if not Assigned(FWindowsThemeOffer) then
  begin
    FWindowsThemeOffer:=TPanel.Create(Self); FWindowsThemeOffer.Name:='pnWindowsThemeOffer';
    FWindowsThemeOffer.Parent:=Self; FWindowsThemeOffer.BevelOuter:=bvNone; FWindowsThemeOffer.Caption:='';
    FWindowsThemeOffer.Height:=MulDiv(42,CurrentPPI,96);
    FWindowsThemeOffer.Top:=tlbrMain.BoundsRect.Bottom+1; FWindowsThemeOffer.Align:=alTop;
    FWindowsThemeOffer.OnResize:=WindowsThemeOfferResize;
    FWindowsThemeOfferContent:=TPanel.Create(Self);
    FWindowsThemeOfferContent.Name:='pnWindowsThemeOfferContent';
    FWindowsThemeOfferContent.Parent:=FWindowsThemeOffer;
    FWindowsThemeOfferContent.BevelOuter:=bvNone; FWindowsThemeOfferContent.Caption:='';
    FWindowsThemeOfferDismiss:=TButton.Create(Self);
    FWindowsThemeOfferDismiss.Parent:=FWindowsThemeOfferContent;
    FWindowsThemeOfferDismiss.Name:='btnDismissWindowsTheme'; FWindowsThemeOfferDismiss.Caption:='×';
    FWindowsThemeOfferDismiss.Hint:='Больше не предлагать для текущей темы Windows';
    FWindowsThemeOfferDismiss.ShowHint:=True; FWindowsThemeOfferDismiss.OnClick:=WindowsThemeOfferDismiss;
    FWindowsThemeOfferApply:=TButton.Create(Self); FWindowsThemeOfferApply.Parent:=FWindowsThemeOfferContent;
    FWindowsThemeOfferApply.Name:='btnApplyWindowsTheme'; FWindowsThemeOfferApply.Caption:='Включить тёмную тему';
    FWindowsThemeOfferApply.OnClick:=WindowsThemeOfferAccept;
    FWindowsThemeOfferText:=TLabel.Create(Self); FWindowsThemeOfferText.Parent:=FWindowsThemeOfferContent;
    FWindowsThemeOfferText.Name:='lblWindowsThemeOffer'; FWindowsThemeOfferText.AutoSize:=False;
    FWindowsThemeOfferText.Layout:=tlCenter; FWindowsThemeOfferText.WordWrap:=True;
    FWindowsThemeOfferText.ShowAccelChar:=False;
    FWindowsThemeOfferText.Caption:='В Windows выбрана тёмная тема. Включить её и в HomeLibre?';
  end;
  UpdateWindowsThemeOfferLayout;
  FWindowsThemeOffer.Visible:=True;
end;

procedure TfrmMain.WindowsThemeOfferAccept(Sender: TObject);
begin
  if not Settings.DarkTheme then ToggleApplicationTheme(Sender);
end;

procedure TfrmMain.WindowsThemeOfferDismiss(Sender: TObject);
begin
  Settings.WindowsDarkThemeOfferDismissed:=True;
  if Assigned(FWindowsThemeOffer) then FWindowsThemeOffer.Visible:=False;
  Settings.SaveSettings;
end;

procedure TfrmMain.WMSettingChange(var Message: TMessage);
var WindowsDark: Boolean;
begin
  inherited;
  if Assigned(FThemeButton) and TryMHLWindowsDarkTheme(WindowsDark) then
    UpdateWindowsThemeOffer(WindowsDark);
end;

procedure TfrmMain.WMApplicationTheme(var Message: TMessage);
begin
  // Both application theme entry points and a recreated Main use the same
  // image lists as the toolbar and menus.
  if Assigned(dmImages) then dmImages.ApplyThemeIcons;
  if Assigned(tlbrMain) then tlbrMain.Invalidate;
  if Assigned(FThemeToolbar) then FThemeToolbar.Invalidate;
end;

procedure TfrmMain.ToggleApplicationTheme(Sender: TObject);
var WindowsDark: Boolean;
begin
  SetMHLTheme(not Settings.DarkTheme);
  Settings.DarkTheme:=MHLThemeDark;
  if TryMHLWindowsDarkTheme(WindowsDark) and WindowsDark then
    Settings.WindowsDarkThemeOfferDismissed:=True;
  if Assigned(FWindowsThemeOffer) then FWindowsThemeOffer.Visible:=False;
  if Settings.DarkTheme then FThemeButton.Hint:='Переключить на светлую тему'
  else FThemeButton.Hint:='Переключить на тёмную тему';
  UpdateThemeToolbar;
  if not Settings.DarkTheme then SetColors;
  EnsureBookHeadersFit;
  Settings.SaveSettings;
end;

procedure TfrmMain.FormCreate(Sender: TObject);
var
  OPDSMenu, FilterMenu, Section: TMenuItem;
  WindowsDark: Boolean;
  I: Integer;
  {$IFDEF MHL_SQL_PROFILE}
  ProfileStarted: Int64;
  {$ENDIF}

  procedure MoveMenuItem(Item, NewParent: TMenuItem);
  begin
    Item.Parent.Remove(Item);
    NewParent.Add(Item);
  end;

  procedure AddMenuAction(Parent: TMenuItem; Action: TAction; Index: Integer = -1);
  var Item: TMenuItem;
  begin
    Item := TMenuItem.Create(Self);
    Item.Action := Action;
    if Index < 0 then Parent.Add(Item) else Parent.Insert(Index,Item);
  end;

  function AddMenuSection(Parent: TMenuItem; const Caption: string; Index: Integer): TMenuItem;
  begin
    Result := TMenuItem.Create(Self);
    Result.Caption := Caption;
    Parent.Insert(Index,Result);
  end;

  {$IFDEF MHL_SQL_PROFILE}
  procedure ProfileMark(const Name: string);
  begin
    RecordSQLiteProfile('startup-main','phase',Name,ProfileStarted);
    ProfileStarted := SQLiteProfileClock;
  end;
  {$ENDIF}
begin
  ConfigureComponentUsage(Settings.AppPath);
  try for var MessageText in RecoverComponentRemovals(Settings.AppPath) do LogDiagnosticMessage('module-recovery',MessageText);
  except on E: Exception do LogDiagnosticError('module-recovery',E); end;
  ObserveInstalledOptionalComponents(Settings.AppPath,False);
  {$IFDEF MHL_SQL_PROFILE}ProfileStarted := SQLiteProfileClock;{$ENDIF}
  FStartupLoading := DeferInitialCollection;
  OnShortCut := FormShortCut;
  FSystemData := SystemDB;
  // Read with the existing isolated worker while the window is configured.
  // Results are still applied by StartupTick only after the first paint.
  if FStartupLoading
    {$IFDEF MHL_SQL_PROFILE}and not UseLegacyStartupForProfile{$ENDIF} then
  begin
    if (Settings.ActivePage >= Ord(Low(TView))) and
       (Settings.ActivePage <= Ord(High(TView))) then
      StartInitialCatalogRead(TView(Settings.ActivePage))
    else StartInitialCatalogRead(AuthorsView);
  end;
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miDiagnostics';
  FilterMenu.Caption:='Журнал ошибок…'; FilterMenu.OnClick:=ShowDiagnosticsExecute;
  miAbout.Parent.Insert(miAbout.MenuIndex,FilterMenu);
  Section:=AddMenuSection(miTools,'Подключения',N49.MenuIndex);
  Section.Name:='miConnections';
  OPDSMenu:=TMenuItem.Create(Self); OPDSMenu.Name:='miOPDS';
  OPDSMenu.Caption:='Каталог для читалки (OPDS)…';
  OPDSMenu.OnClick:=ShowOPDS; Section.Add(OPDSMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miCollectionTextSearch';
  FilterMenu.Action:=acCollectionTextSearch;
  miTools.Insert(Section.MenuIndex,FilterMenu);
  try
    if FileExists(LiveFolderStorePath(Settings.DataDir)) then StartLiveFolders;
  except
    on E: Exception do LogDiagnosticError('live-folders',E);
  end;
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miMCPSetup';
  FilterMenu.Caption:='Подключить ИИ-ассистента…'; FilterMenu.OnClick:=MCPSetupExecute;
  Section.Add(FilterMenu);

  Section:=AddMenuSection(N36,'Метаданные FBD',N36.Count);
  MoveMenuItem(FBD1,Section);
  MoveMenuItem(FBD2,Section);
  miViewExtra.Caption:='Настроить сведения о книге';
  FReadBuiltinAction := TAction.Create(Self);
  FReadBuiltinAction.Name := 'acReadBuiltin';
  FReadBuiltinAction.ActionList := Actions;
  FReadBuiltinAction.Caption := 'Читать в HomeLibre Reader';
  FReadBuiltinAction.ShortCut := ShortCut(Ord('R'), [ssCtrl, ssAlt]);
  FReadBuiltinAction.ImageIndex := 12;
  FReadBuiltinAction.OnExecute := ReadBuiltinExecute;
  FReadBuiltinAction.OnUpdate := BookLocationUpdate;
  acToolsClearReadFolder.OnUpdate := BookCacheActionUpdate;
  AddMenuAction(miBook,FReadBuiltinAction,0);
  AddMenuAction(pmMain.Items,FReadBuiltinAction,0);
  pmiReadBook.Visible := False;
  miRead.Visible := False;

  FReadExternalAction:=TAction.Create(Self); FReadExternalAction.Name:='acReadExternal';
  FReadExternalAction.ActionList:=Actions; FReadExternalAction.Caption:='Читать во внешней программе';
  FReadExternalAction.OnExecute:=ReadExternalExecute; FReadExternalAction.OnUpdate:=BookLocationUpdate;
  AddMenuAction(miBook,FReadExternalAction,1);
  AddMenuAction(pmMain.Items,FReadExternalAction,1);

  FOpenArchiveAction := TAction.Create(Self);
  FOpenArchiveAction.Name := 'acOpenBookArchive'; FOpenArchiveAction.ActionList := Actions;
  FOpenArchiveAction.Caption := 'Посмотреть содержимое архива'; FOpenArchiveAction.ImageIndex := 19;
  FOpenArchiveAction.OnExecute := OpenArchiveExecute; FOpenArchiveAction.OnUpdate := OpenArchiveUpdate;
  FLocationAction:=TAction.Create(Self); FLocationAction.Name:='acBookLocation'; FLocationAction.ActionList:=Actions;
  FLocationAction.Caption:='Где хранится книга…'; FLocationAction.OnExecute:=BookLocationExecute; FLocationAction.OnUpdate:=BookLocationUpdate;
  FChooseReaderAction:=TAction.Create(Self); FChooseReaderAction.Name:='acChooseReader'; FChooseReaderAction.ActionList:=Actions;
  FChooseReaderAction.Caption:='Выбрать читалку…'; FChooseReaderAction.OnExecute:=ChooseReaderExecute; FChooseReaderAction.OnUpdate:=BookLocationUpdate;

  for var Parent in TArray<TMenuItem>.Create(miBook,pmMain.Items) do
  begin
    Section:=AddMenuSection(Parent,'Файл книги',4);
    AddMenuAction(Section,FLocationAction);
    AddMenuAction(Section,FOpenArchiveAction);
    AddMenuAction(Section,FChooseReaderAction);
  end;

  Section:=AddMenuSection(pmMain.Items,'Отметки и выделение',pmiCheckAll.MenuIndex);
  for var Item in TArray<TMenuItem>.Create(pmiCheckAll,pmMarkSelected,pmiDeselectAll,pmiSelectAll) do
    MoveMenuItem(Item,Section);
  for I := 0 to 1 do
  begin
    FilterMenu := TMenuItem.Create(Self);
    FilterMenu.Caption := 'Фильтры столбцов...';
    FilterMenu.OnClick := ShowBookColumnFilters;
    if I = 0 then pmHeaders.Items.Add(FilterMenu) else miView.Add(FilterMenu);
    FilterMenu := TMenuItem.Create(Self);
    FilterMenu.Caption := 'Сбросить фильтры столбцов';
    FilterMenu.Tag := 1;
    FilterMenu.OnClick := ShowBookColumnFilters;
    if I = 0 then pmHeaders.Items.Add(FilterMenu) else miView.Add(FilterMenu);
  end;

  FilterMenu := TMenuItem.Create(Self); FilterMenu.Caption := 'Сбросить сортировку';
  FilterMenu.OnClick := ClearBookSorting; pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self); FilterMenu.Caption := 'Shift + щелчок: добавить 2-й или 3-й столбец';
  FilterMenu.Enabled := False; pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self); FilterMenu.Caption := 'Книжная серия';
  FilterMenu.Tag := COL_PUBLISHER_SERIES; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miColumnPublisher'; FilterMenu.Caption := 'Издательство';
  FilterMenu.Tag := COL_PUBLISHER; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miColumnTranslators'; FilterMenu.Caption := 'Переводчики';
  FilterMenu.Tag := COL_TRANSLATORS; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miColumnCity'; FilterMenu.Caption := 'Город издания';
  FilterMenu.Tag := COL_CITY; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miColumnPubYear'; FilterMenu.Caption := 'Год издания';
  FilterMenu.Tag := COL_PUBYEAR; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miColumnISBN'; FilterMenu.Caption := 'ISBN';
  FilterMenu.Tag := COL_ISBN; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);
  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miColumnProgress'; FilterMenu.Caption := 'Прочитано';
  FilterMenu.Tag := COL_PROGRESS; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);

  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miColumnLastOpened'; FilterMenu.Caption := 'Последнее открытие';
  FilterMenu.Tag := COL_LAST_OPENED; FilterMenu.OnClick := HeaderPopupItemClick;
  pmHeaders.Items.Add(FilterMenu);

  Section:=AddMenuSection(N2,'Обновить коллекцию',miUpdateFromFile.MenuIndex);
  MoveMenuItem(miUpdateFromFile,Section);
  MoveMenuItem(miUpdate,Section);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miLibraryUpdateSources';
  FilterMenu.Caption:='Настроить источники обновлений…'; FilterMenu.OnClick:=LibraryUpdateSourcesExecute;
  Section.Add(FilterMenu);
  FUpdateLibraryMenu:=TPopupMenu.Create(Self); FUpdateLibraryMenu.Name:='pmUpdateLibrary';
  FUpdateLibraryMenu.Items.Add(NewItem('Настроить источники обновлений…',0,False,True,LibraryUpdateSourcesExecute,0,'miToolbarUpdateSources'));
  FUpdateLibraryMenu.Items.Add(NewItem('Из файла INPX или Metabib…',0,False,True,UpdateCollectionFromFileExecute,0,'miToolbarUpdateFile'));
  if DMUser.LibraryUpdateRecoveryWarnings.Count>0 then
    Section.Add(NewItem('Отчёт восстановления обновлений…',0,False,True,ShowLibraryUpdateRecoveryReport,0,'miLibraryUpdateRecoveryReport'));
  FUpdateLibraryAction:=TAction.Create(Self); FUpdateLibraryAction.ActionList:=Actions;
  FUpdateLibraryAction.Name:='acUpdateLibrary'; FUpdateLibraryAction.Category:='Коллекция';
  FUpdateLibraryAction.Caption:='Обновить библиотеку';
  FUpdateLibraryAction.Hint:='Проверка и применение обновления коллекции. Источники и обновление из файла — в меню кнопки.';
  FUpdateLibraryAction.OnExecute:=LibraryUpdateSourcesExecute;
  FUpdateLibraryAction.OnUpdate:=LibraryUpdateActionUpdate;
  FUpdateLibraryButton:=TToolButton.Create(Self); FUpdateLibraryButton.Name:='btnUpdateLibrary';
  FUpdateLibraryButton.Parent:=tlbrMain; FUpdateLibraryButton.Style:=tbsDropDown;
  FUpdateLibraryButton.Action:=FUpdateLibraryAction; FUpdateLibraryButton.DropdownMenu:=FUpdateLibraryMenu;
  // Actions use the menu image list, whose index/name mapping is different.
  // Bind this glyph directly to the toolbar list, as the designed buttons do.
  FUpdateLibraryButton.ImageIndex:=24;
  FUpdateLibraryButton.ShowHint:=True;
  FUpdateLibraryButton.SetBounds(tbtnWizard.BoundsRect.Right+1,tbtnWizard.Top,
    FUpdateLibraryButton.Width,FUpdateLibraryButton.Height);

  Section:=AddMenuSection(N39,'Специальный импорт',miFb2Import.MenuIndex);
  Section.Name:='miSpecialImport';
  MoveMenuItem(miFb2Import,Section);
  MoveMenuItem(miPdfdjvu,Section);
  MoveMenuItem(miFBDImport,Section);
  MoveMenuItem(miExplorerImportShortcut,Section);
  acImportSelectedBook.Caption:='Добавить книги…';
  miFb2Import.Caption:='Упаковать FB2 из папки коллекции…';
  miPdfdjvu.Caption:='Подготовить книги с описаниями FBD…';
  miFBDImport.Caption:='Из папки: архивы с описаниями FBD…';
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miLiveFolders';
  FilterMenu.Caption:='Живые папки…'; FilterMenu.OnClick:=ShowLiveFolders;
  N39.Insert(miImportSelectedBook.MenuIndex+1,FilterMenu);
  N6.Caption:='Обслуживание каталога';
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miMissingBookRecords';
  FilterMenu.Caption:='Найти записи без файлов…'; FilterMenu.OnClick:=ReviewMissingBooksExecute;
  N6.Add(FilterMenu); N6.OnClick:=UpdateMissingBooksCommand;

  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miCatalogSources';
  FilterMenu.Caption:='Источники коллекции…';
  FilterMenu.OnClick:=ShowCatalogSources; N2.Insert(miStat.MenuIndex+1,FilterMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miTransferCollection';
  FilterMenu.Caption:='Собрать файлы в одну папку…'; FilterMenu.OnClick:=ShowCollectionTransfer;
  N2.Insert(miStat.MenuIndex+2,FilterMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miBookDuplicates';
  FilterMenu.Caption:='Найти дубли книг…';
  FilterMenu.OnClick:=ShowBookDuplicates; N2.Insert(N6.MenuIndex,FilterMenu);

  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miPackCollection';
  FilterMenu.Caption:='Сжать текущую коллекцию…';
  FilterMenu.OnClick:=PackCurrentCollection; N2.Insert(N6.MenuIndex,FilterMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miCreateCompressedCopy';
  FilterMenu.Caption:='Создать сжатую копию…';
  FilterMenu.Hint:='Отдельная коллекция в выбранной папке; исходные книги и каталог сохраняются.';
  FilterMenu.OnClick:=CreateCompressedCollectionCopy; N2.Insert(N6.MenuIndex,FilterMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miCompressNewBooks';
  FilterMenu.Caption:='Сжать новые книги…';
  FilterMenu.Hint:='Проверить ещё не обработанные и изменившиеся файлы текущей коллекции и её источников.';
  FilterMenu.OnClick:=CompressNewBooks; N2.Insert(N6.MenuIndex,FilterMenu);
  FBookCompressionAction:=TAction.Create(Self); FBookCompressionAction.Name:='acCompressSelectedBooks';
  FBookCompressionAction.ActionList:=Actions; FBookCompressionAction.Category:='Книга';
  FBookCompressionAction.Caption:='Сжать выбранные книги…';
  FBookCompressionAction.Hint:='Уменьшить выбранные файлы на прежних местах. Соседние книги в архивах сохраняются.';
  FBookCompressionAction.OnExecute:=CompressSelectedBooks;
  FBookCompressionAction.OnUpdate:=CompressionActionUpdate;
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miCompressSelectedBooks';
  FilterMenu.Action:=FBookCompressionAction; miBook.Insert(miDevice.MenuIndex+1,FilterMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='pmiCompressSelectedBooks';
  FilterMenu.Action:=FBookCompressionAction; pmMain.Items.Insert(pmiSendToDevice.MenuIndex+1,FilterMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miRestoreCollectionSnapshot';
  FilterMenu.Caption:='Восстановить из резервной копии…';
  FilterMenu.OnClick:=RestoreCollectionSnapshot; N6.Add(FilterMenu);


  FMetadataFillAction:=TAction.Create(Self); FMetadataFillAction.Name:='acFillBookMetadata';
  FMetadataFillAction.ActionList:=Actions; FMetadataFillAction.Category:='Коллекция';
  FMetadataFillAction.Caption:='Заполнить сведения из книг…';
  FMetadataFillAction.Hint:='Из метаданных местных книг, только пустые поля каталога. Проверка запускается только по вашей команде.';
  FMetadataFillAction.OnExecute:=FillBookMetadataExecute; FMetadataFillAction.OnUpdate:=FillBookMetadataUpdate;
  FReaderNotesAction:=TAction.Create(Self); FReaderNotesAction.Name:='acAllReaderNotes';
  FReaderNotesAction.ActionList:=Actions; FReaderNotesAction.Caption:='Заметки всех книг…';
  FReaderNotesAction.OnExecute:=BrowseAllReaderNotes;
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Action:=FReaderNotesAction; miTools.Add(FilterMenu);
  FilterMenu:=TMenuItem.Create(Self); FilterMenu.Name:='miFillBookMetadata'; FilterMenu.Action:=FMetadataFillAction;
  N6.Insert(0,FilterMenu);

  CreatePublisherSeriesView;
  CreatePublishersView;
  CreateSelectorNavigation;
  CreateBookModeBar;
  for var Tree in TArray<TBookTree>.Create(tvBooksA, tvBooksS, tvBooksG, tvBooksF, tvBooksSR, FPublisher.Books, FPublishers.Books) do
  begin
    Tree.TreeOptions.MiscOptions := Tree.TreeOptions.MiscOptions + [toAcceptOLEDrop];
    Tree.OnDragOver := ExplorerFilesDragOver;
    Tree.OnDragDrop := ExplorerFilesDragDrop;
  end;
  FilterMenu := TMenuItem.Create(Self);
  FilterMenu.Name := 'miAutoFitInfoPanel';
  FilterMenu.Caption := 'Подбирать высоту сведений о книге автоматически';
  FilterMenu.OnClick := AutoFitInfoPanel;
  miViewExtra.Add(FilterMenu);
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('menus + publisher view');{$ENDIF}
  pnAuthorBooksView.OnResize:=BookViewResize;
  pnSerieBooksView.OnResize:=BookViewResize;
  pnGenreBooksView.OnResize:=BookViewResize;
  pnSearchBooksView.OnResize:=BookViewResize;
  pnGroupBooksView.OnResize:=BookViewResize;
  TPanel(FPublisher.Info.Parent).OnResize:=BookViewResize;
  TPanel(FPublishers.Info.Parent).OnResize:=BookViewResize;

  FrameTrees;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('tree frames');{$ENDIF}

  dmImages.ScaleForDPI(Self.CurrentPPI);
  // VCL uses the existing AlignWithMargins gap above this toolbar.
  // Keep that gap at each monitor DPI while holding the designed row height.
  tlbrMain.AutoSize := False;
  tlbrMain.Margins.Top := MulDiv(4, CurrentPPI, 96);
  tlbrMain.Margins.Right := MulDiv(45, CurrentPPI, 96);
  UpdateDownloadToolbarSize;

  ConnectTreeControllers;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('image scale + tree controllers');{$ENDIF}
  acBookRead.OnUpdate := BookLocationUpdate;
  acEditBook.OnUpdate := BookLocationUpdate;
  acEditBookMetadata.OnUpdate := EditBookMetadataUpdate;

  InitFormFileds;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('alphabet + initial controls');{$ENDIF}
  CreatePublisherSearchField;
  CreateFavoriteAuthorControls;
  FSelectorMergeMenu:=TMenuItem.Create(Self); FSelectorMergeMenu.Name:='miMergeCatalogNames';
  FSelectorMergeMenu.Visible:=False; FSelectorMergeMenu.OnClick:=MergeSelectorNamesClick;
  pmAuthor.Items.Add(FSelectorMergeMenu);
  FGenreCodesMenu:=TMenuItem.Create(Self);
  FGenreCodesMenu.Name:='miShowGenreCodes';
  FGenreCodesMenu.Caption:='Жанры одним списком с исходными кодами';
  FGenreCodesMenu.Visible:=False;
  FGenreCodesMenu.OnClick:=ToggleGenreCodes;
  pmAuthor.Items.Add(FGenreCodesMenu);
  CreateGenreCommands;
  FSelectorDeleteSeparator:=TMenuItem.Create(Self); FSelectorDeleteSeparator.Caption:='-';
  pmAuthor.Items.Add(FSelectorDeleteSeparator);
  FSelectorDeleteMenu:=TMenuItem.Create(Self); FSelectorDeleteMenu.Name:='miDeleteSelectorBooks';
  FSelectorDeleteMenu.Visible:=False; FSelectorDeleteMenu.OnClick:=DeleteSelectorBooksClick;
  pmAuthor.Items.Add(FSelectorDeleteMenu);
  CreateSearchPanelAdapter;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('search controls');{$ENDIF}
  cbDeleted.OnClick := SearchDeletedClick;
  cbDeleted.ShowHint := True;
  cbDeleted.Hint := 'Общий режим с кнопкой «Скрыть удалённые книги». Обновляет применённый поиск, не применяя изменения в других полях.';

  ReadINIData;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('saved view + colors');{$ENDIF}

  ClearDataFolder;

  LoadPresets;
  CreatePresetTransferMenu;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('presets');{$ENDIF}

  SetColumns;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('book columns');{$ENDIF}

  SetHeaderPopUp;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('header menus');{$ENDIF}

  UpdateSplashScreen(rstrMainLoadingCollection);

  if not FStartupLoading then
  begin
    InitCollection;
    LoadDownloadsList;
  end;


  UpdateSplashScreen(rstrStarting);
  // A small toolbar aligned to the right keeps the theme switch at the edge,
  // regardless of the number of regular toolbar buttons or window width.
  FThemeToolbar:=TToolBar.Create(Self); FThemeToolbar.Parent:=Self;
  FThemeToolbar.Align:=alNone; FThemeToolbar.Anchors:=[akTop,akRight]; FThemeToolbar.Width:=MulDiv(42,CurrentPPI,96);
  FThemeToolbar.Flat:=True; FThemeToolbar.Wrapable:=False; FThemeToolbar.AutoSize:=False;
  FThemeToolbar.Transparent:=True;
  FThemeToolbar.Images:=dmImages.vilToolbar; FThemeToolbar.ButtonWidth:=MulDiv(36,CurrentPPI,96);
  FThemeToolbar.ButtonHeight:=tlbrMain.ButtonHeight; FThemeToolbar.ShowHint:=True;
  FThemeButton:=TToolButton.Create(Self); FThemeButton.Parent:=FThemeToolbar;
  FThemeButton.ImageIndex:=25; FThemeButton.OnClick:=ToggleApplicationTheme;
  UpdateThemeToolbar;
  if Settings.DarkTheme or MHLThemeCustomized then
  begin
    if Settings.DarkTheme and not MHLThemeDark then SetMHLTheme(True)
    else ApplyMHLControlTheme(Self);
  end;
  dmImages.ApplyThemeIcons;
  if Settings.DarkTheme then FThemeButton.Hint:='Переключить на светлую тему'
  else FThemeButton.Hint:='Переключить на тёмную тему';
  if TryMHLWindowsDarkTheme(WindowsDark) then UpdateWindowsThemeOffer(WindowsDark);
  EnsureBookHeadersFit;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('theme toolbar');{$ENDIF}
  SetFormState;
  {$IFDEF MHL_SQL_PROFILE}ProfileMark('final window state');{$ENDIF}
  FProgramUpdateTimer := TTimer.Create(Self);
  FProgramUpdateTimer.Interval := 30000;
  FProgramUpdateTimer.OnTimer := ProgramUpdateSchedule;
  FProgramUpdateTimer.Enabled := True;
  // Keep the ordinary startup free of hidden release-note rendering and
  // component executable scans. Pending updates and recovery retain priority.
  if FileExists(TPath.Combine(ProgramUpdateCache(Settings.AppPath), 'ready.json')) or
    FileExists(TPath.Combine(ProgramUpdateCache(Settings.AppPath, True), 'ready.json')) then
  begin
    EnsureProgramUpdateForm;
    FProgramUpdateForm.RestoreReadyInBackground;
  end;

  {$IFDEF MHL_SQL_PROFILE}ProfileMark('update schedule');{$ENDIF}
  // Only a previous archive operation can leave this directory. Detect
  // recovery without opening archives or journals on the startup UI thread.
  if HasArchiveDeletionJournals(BookDeletionJournalRoot) then
    StartBookDeletion(TBookDeletionOperation.Recover(Settings.SystemFileName[sfSystemDB],
      BookDeletionJournalRoot),False);
  CheckCompressionRecovery;
  LoadCollectionTransferState;
  FTransferCleanupTimer:=TTimer.Create(Self); FTransferCleanupTimer.Name:='CollectionTransferCleanupTimer';
  FTransferCleanupTimer.Interval:=30000; FTransferCleanupTimer.OnTimer:=CollectionTransferCleanupTick;
  FTransferCleanupTimer.Enabled:=True;
  if (Length(FTransferPending)>0) or (FTransferRegistryError<>'') then
  begin
    var TransferNotice:=TTimer.Create(Self); TransferNotice.Name:='CollectionTransferNoticeTimer';
    TransferNotice.Interval:=200; TransferNotice.OnTimer:=CollectionTransferNotice; TransferNotice.Enabled:=True;
  end;
  if DMUser.LibraryUpdateRecoveryWarnings.Count>0 then
  begin
    StatusMessage:='Восстановление обновления требует внимания. Откройте отчёт восстановления.';
    var Notice:=TTimer.Create(Self); Notice.Name:='LibraryUpdateRecoveryNoticeTimer';
    Notice.Interval:=100; Notice.OnTimer:=ShowLibraryUpdateRecoveryReport; Notice.Enabled:=True;
  end;
end;

procedure TfrmMain.StartInitialCatalogRead(View: TView);
begin
  if Assigned(FStartupCatalog) then Exit;
  FStartupCatalog := TStartupCatalogLoader.Create(Settings.SystemFileName[sfSystemDB],
    Settings.ActiveCollection, Settings.HideDeletedBooks, Settings.ShowLocalOnly,
    View = PublisherSeriesView, View = AuthorsView, View = SeriesView);
  FStartupCatalog.Start;
end;

procedure TfrmMain.StartupPaint(var Message: TWMPaint);
begin
  inherited;
  if not FStartupWindowPainted and DeferInitialCollection and Visible and not IsIconic(Handle) then
  begin
    FStartupWindowPainted := True;
    LogCatalogueStartupPhase('first-window-paint');
  end;
end;

procedure TfrmMain.StartInitialCollectionLoad;
  procedure RememberButtons(Bar: TToolBar; out States: TArray<Boolean>);
  begin
    SetLength(States, Bar.ButtonCount);
    for var I := 0 to Bar.ButtonCount - 1 do States[I] := Bar.Buttons[I].Enabled;
  end;
begin
  if not FStartupLoading or Assigned(FStartupTimer) then Exit;
  SetLength(FStartupMenuEnabled, MainMenu.Items.Count);
  for var I := 0 to MainMenu.Items.Count-1 do
  begin
    FStartupMenuEnabled[I] := MainMenu.Items[I].Enabled;
    MainMenu.Items[I].Enabled := False;
  end;
  RememberButtons(tlbrMain, FStartupMainButtons);
  RememberButtons(tlbrEdit, FStartupEditButtons);
  pgControl.Enabled := False; tlbrMain.Enabled := False; tlbrEdit.Enabled := False;
  StatusMessage := 'Открытие коллекции…';
  FStatusProgressBar.Style := pbstMarquee;
  ShowStatusProgress := True;
  FStartupTimer := TTimer.Create(Self);
  FStartupTimer.Interval := 20;
  FStartupTimer.OnTimer := StartupTick;
end;

procedure TfrmMain.FinishInitialLoading(Failed: Boolean);
  procedure RestoreButtons(Bar: TToolBar; var States: TArray<Boolean>);
  begin
    // Handle recreation while the bar is disabled also disables its commands.
    // Restore action state, including commands whose actions never update Enabled.
    for var I := 0 to Bar.ButtonCount - 1 do
      if Bar.Buttons[I].Action is TCustomAction then
        Bar.Buttons[I].Enabled := TCustomAction(Bar.Buttons[I].Action).Enabled
      else if I < Length(States) then Bar.Buttons[I].Enabled := States[I];
    States := nil;
  end;
begin
  FStartupLoading := False;
  if Assigned(FStartupTimer) then FStartupTimer.Enabled := False;
  pgControl.Enabled := True; tlbrMain.Enabled := True; tlbrEdit.Enabled := True;
  RestoreButtons(tlbrMain, FStartupMainButtons);
  RestoreButtons(tlbrEdit, FStartupEditButtons);
  UpdateBookToolbarForView;
  for var I := 0 to Min(High(FStartupMenuEnabled), MainMenu.Items.Count-1) do
    MainMenu.Items[I].Enabled := FStartupMenuEnabled[I];
  FStartupMenuEnabled := nil;
  FStatusProgressBar.Style := pbstNormal; ShowStatusProgress := False;
  StatusMessage := rstrReadyMessage;
  for var Tree in TArray<TBookTree>.Create(tvBooksA, tvBooksS, tvBooksG,
    tvBooksSR, tvBooksF, FPublisher.Books, FPublishers.Books) do ClearFilteredBookFocus(Tree);
  if Assigned(FCollection) then CheckFavoriteCollection;
  ResumePendingCatalogueReader;
  try
    if TakeBookSaveContinuation(Settings.SettingsFileName,FSaveContinuation) then
      PostMessage(Handle,WM_RESUME_BOOK_SAVE,0,0);
  except
    on E: Exception do begin LogDiagnosticError('save-resume-load',E); MHLShowError(E.Message); end;
  end;
  for var I:=1 to ParamCount do
    if ParamStr(I).StartsWith(PACKING_RESUME_SWITCH) then
    begin PostMessage(Handle,WM_RESUME_COLLECTION_PACKING,0,0); Break; end;
  for var I:=1 to ParamCount do
    if ParamStr(I).StartsWith(LIBRARY_UPDATE_RESUME_SWITCH) then
    begin PostMessage(Handle,WM_RESUME_LIBRARY_UPDATE,0,0); Break; end;
  for var I:=1 to ParamCount do
    if ParamStr(I).StartsWith(BOOK_COMPRESSION_RESUME_SWITCH) then
    begin PostMessage(Handle,WM_RESUME_BOOK_COMPRESSION,0,0); Break; end;
  if not FSqlCatalogueResumed then
    for var I:=1 to ParamCount do
      if SameText(ParamStr(I),SQL_CATALOGUE_RESUME_SWITCH) then
      begin PostMessage(Handle,WM_RESUME_SQL_CATALOGUE,0,0); Break; end;
  if Failed then LogCatalogueStartupPhase('collection-failed')
  else if Assigned(FCollection) then LogCatalogueStartupPhase('collection-ready')
  else LogCatalogueStartupPhase('no-collection');
end;

function TfrmMain.StartupWorkersRunning: Boolean;
begin
  Result := Assigned(FStartupCatalog) and
    (WaitForSingleObject(FStartupCatalog.Handle, 0) = WAIT_TIMEOUT);
end;

procedure TfrmMain.StopInitialLoading;
begin
  FreeAndNil(FStartupTimer);
  if Assigned(FStartupCatalog) then
  begin FStartupCatalog.Terminate; FreeAndNil(FStartupCatalog); end;
  FreeAndNil(FStartupData);
end;

procedure TfrmMain.StartupTick(Sender: TObject);
var Failure: string;
begin
  // The worker may already have read data during window setup. Apply its
  // results only here, after the first window paint.
  FStartupTimer.Enabled := False;
  if FStartupCloseRequested then
  begin
    if StartupWorkersRunning then FStartupTimer.Enabled := True
    else PostMessage(Handle, WM_CLOSE, 0, 0);
    Exit;
  end;
  try
    try
      if FStartupStep = 0 then
      begin
        if not Assigned(frmGenreTree) then
          Application.CreateForm(TfrmGenreTree, frmGenreTree);
        StartInitialCatalogRead(ActiveView);
        FStartupStep := 1;
      end
      else if FStartupStep = 1 then
      begin
        if not FStartupCatalog.Finished then Exit;
        FStartupCatalog.WaitFor;
        Failure := FStartupCatalog.Error;
        FStartupData := FStartupCatalog.TakeData;
        FreeAndNil(FStartupCatalog);
        if Failure <> '' then raise Exception.Create(Failure);
        if not Assigned(FStartupData.Collection) then
        begin
          FreeAndNil(FStartupData); FinishInitialLoading;
          InitCollection; LoadDownloadsList; Exit;
        end;
        try InitCollection; finally FreeAndNil(FStartupData); end;
        LoadDownloadsList;
        FStartupStep := 2;
        FinishInitialLoading;
      end;
    except
      on E: Exception do
      begin
        StopInitialLoading;
        FinishInitialLoading(True);
        StatusMessage := 'Не удалось открыть коллекцию: ' + E.Message;
        MHLShowError(StatusMessage);
      end;
    end;
  finally
    if Assigned(FStartupTimer) and FStartupLoading then FStartupTimer.Enabled := True;
  end;
end;

procedure TfrmMain.FormShortCut(var Msg: TWMKey; var Handled: Boolean);
begin
  if FStartupLoading then
  begin
    // Prevent actions from changing the view or collection underneath a loader.
    // Alt+F4 remains available to close the window during startup.
    Handled := not ((Msg.CharCode = VK_F4) and (GetKeyState(VK_MENU) < 0));
    Exit;
  end;
  // Ctrl+A is also the global "mark all books" shortcut. Text editing takes
  // precedence while an edit control has focus, matching standard Windows
  // behaviour without removing the existing shortcut from the book list.
  if (Msg.CharCode = Ord('A'))
    and (GetKeyState(VK_CONTROL) < 0)
    and (GetKeyState(VK_MENU) >= 0)
    and (ActiveControl is TCustomEdit) then
  begin
    TCustomEdit(ActiveControl).SelectAll;
    Handled := True;
  end;
end;

procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FBookListLoading and (FStreamingTree <> nil) then
  begin
    FBookListClose := True;
    CanClose := False;
    CancelBookList(nil);
    Exit;
  end;
  if Assigned(FLiveFolders) and FLiveFolders.Mutating then
  begin
    FCloseAfterLiveFolders := True;
    FLiveFolders.Cancel;
    CanClose := False;
    Exit;
  end;
  FCloseAfterLiveFolders := False;
  if Assigned(FLiveFolderTimer) then FLiveFolderTimer.Enabled := True;
  if FTransferActive then
  begin CanClose:=False; StatusMessage:='Остановите перенос и закройте его окно перед выходом.'; Exit; end;
  if Assigned(FBookCompressionOperation) then
  begin
    CanClose:=False; FCloseAfterCompression:=True; StopBookCompression(nil); Exit;
  end;
  if FStartupCloseRequested then
  begin
    CanClose := not StartupWorkersRunning;
    Exit;
  end;
  if Assigned(FBookDeletionOperation) then
  begin
    CanClose:=False; FCloseAfterBookDeletion:=True;
    StopBookDeletion(nil);
    Exit;
  end;
  CanClose := True;
  if not FCloseAfterReaderPreparation and CheckActiveDownloads then
    if MHLShowWarning(rstrUnfinishedDownloads, mbYesNo) = mrYes then
    begin
      if Assigned(FDMThread) then
        FDMThread.TerminateNow;
    end
    else
      CanClose := False;
  if CanClose and DeferCloseForReaderPreparation(Self) then
  begin
    FCloseAfterReaderPreparation:=True;
    StatusMessage:='Отмена подготовки книги…';
    CanClose:=False;
    Exit;
  end;
  FCloseAfterReaderPreparation:=False;
  if CanClose and Assigned(FProgramUpdateForm) and FProgramUpdateForm.PendingInstall then
  begin
    if (FPendingReaderSession.ID<>'') and FProgramUpdateForm.WillInstallComponent('HomeLibReader') then
      SavePendingCatalogueReader(True);
    CanClose := FProgramUpdateForm.LaunchInstallation;
    if not CanClose and FPendingReaderSaved then SavePendingCatalogueReader(False);
  end;
  if CanClose and Assigned(FStartupTimer) and FStartupLoading and StartupWorkersRunning then
  begin
    // The startup timer can finish the close once the workers release their data.
    // Destroying the form here would join them on the window thread.
    FStartupCloseRequested := True;
    CanClose := False;
    if Assigned(FStartupCatalog) then FStartupCatalog.Terminate;
    StatusMessage := 'Отмена загрузки коллекции…';
  end;
end;

procedure TfrmMain.FormAfterMonitorDpiChanged(Sender: TObject; OldDPI, NewDPI: Integer);
begin
  dmImages.ScaleForDPI(NewDPI);
  if Assigned(FThemeToolbar) then
  begin
    FThemeToolbar.Width:=MulDiv(42,NewDPI,96);
    FThemeToolbar.ButtonWidth:=MulDiv(36,NewDPI,96);
  end;
  tlbrMain.Margins.Top := MulDiv(4, NewDPI, 96);
  tlbrMain.Margins.Right := MulDiv(45, NewDPI, 96);
  UpdateDownloadToolbarSize;
  UpdateThemeToolbar;
  UpdateSearchBookLayout;
  LayoutCollectionCompressionOffer(nil);
  EnsureBookHeadersFit;
end;

procedure TfrmMain.UpdateDownloadToolbarSize;
begin
  // Recompute native button padding after image-list scaling.
  tlbrDownloadList.ButtonHeight := dmImages.vilDownload.Height + MulDiv(8, CurrentPPI, 96);
  tlbrDownloadList.ButtonWidth := dmImages.vilDownload.Width + MulDiv(8, CurrentPPI, 96);
  tlbrDownloadList.Height := tlbrDownloadList.ButtonHeight + MulDiv(4, CurrentPPI, 96);
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
var I: Integer; Message: TMsg;
begin
  FreeAndNil(FCoverGrid);
  StopAlphabetRefresh;
  FreeAndNil(FAlphabetTimer);
  StopGenreCounts;
  FreeAndNil(FGenreCountsTimer);
  FreeAndNil(FLiveFolderTimer);
  FreeAndNil(FLiveFolders);
  FreeAndNil(FTransferCleanupTimer);
  FreeAndNil(FTransferCleanup);
  FreeAndNil(FCompressionOffers);
  FreeAndNil(FBookCompressionTimer);
  FreeAndNil(FBookCompressionOperation);
  FreeAndNil(FBookCompressionProgress);
  FreeAndNil(FBookDeletionTimer);
  Application.UnhookMainWindow(ReceiveExplorerImport);
  FreeAndNil(FExplorerImportTimer);
  FreeAndNil(FBookDeletionOperation);
  FreeAndNil(FBookDeletionProgress);
  CancelReaderSessionRunners(Self);
  if not FPendingReaderSaved then RemoveReaderSessionFiles(FPendingReaderSession);
  StopInitialLoading;
  StopFavoriteRefresh(True);
  if Assigned(FProgramUpdateThread) then
  begin
    FProgramUpdateThread.Terminate;
    // Destroy also resumes an unstarted canceled thread before joining it.
    FreeAndNil(FProgramUpdateThread);
  end;
  // Both producers finish before their notifier or callback state is destroyed.
  if FBackgroundMessageWindow <> 0 then
  begin
    while PeekMessage(Message, FBackgroundMessageWindow, WM_PROGRAM_UPDATE_CHECKED,
      WM_PROGRAM_UPDATE_CHECKED, PM_REMOVE) do ;
    DeallocateHWnd(FBackgroundMessageWindow);
    FBackgroundMessageWindow := 0;
  end;
  FreeAndNil(FFavoriteQueue);
  FreeAndNil(FFavoriteDirtyCollections);
  FreeAndNil(FFavoriteStore);
  CancelReaderPreparations(Self);
  for I:=Low(FBookReviews) to High(FBookReviews) do FreeAndNil(FBookReviews[I]);
  for I:=Low(FBookPreviews) to High(FBookPreviews) do FreeAndNil(FBookPreviews[I]);
  FreeAndNil(FOPDSForm);
  FreeAndNil(FProgramUpdateTimer);
  FreeAndNil(FProgramUpdateForm);
  FreeAndNil(FPresets);

  try SaveDownloadsList;
  except
    on E: Exception do MHLShowError('Не удалось сохранить очередь загрузок. Предыдущий файл сохранён.' +
      sLineBreak + E.Message);
  end;

  SavePositions;
  SaveMainFormSettings;
  Settings.SaveSettings;
  FreeAndNil(FBookViewSessions);

  FreeAndNil(FController);
  FreeAndNil(FOpenedBooks);
  FreeAndNil(FDMThread);

  // Persistent custom reading folders keep their files across sessions.
  if DirectoryExists(Settings.TempDir) then
    ClearReadFolder(Settings.TempDir);
  FinishBookCacheSession;
end;

procedure TfrmMain.UpdatePositions;
var
  AuthorData: PAuthorData;
  SerieData: PSeriesData;
  GenreData: PGenreData;
  GenreNode: PVirtualNode;
  GroupData: PGroupData;
begin
  AuthorData := tvAuthors.GetNodeData(tvAuthors.GetFirstSelected);
  if not Assigned(AuthorData) or (FLastAuthorID <> AuthorData^.AuthorID) then
  begin
    if Assigned(AuthorData) then
      FLastAuthorID := AuthorData^.AuthorID
    else
      FLastAuthorID := MHL_INVALID_ID;
    FLastAuthorBookID.Clear;
  end;
  if Assigned(AuthorData) then FLastAuthorStr := AuthorData^.GetFullName;

  SerieData := tvSeries.GetNodeData(tvSeries.GetFirstSelected);
  if not Assigned(SerieData) or (FLastSeriesID <> SerieData^.SeriesID) then
  begin
    if Assigned(SerieData) then
      FLastSeriesID := SerieData^.SeriesID
    else
      FLastSeriesID := MHL_INVALID_ID;
    FLastSeriesBookID.Clear;
  end;
  if Assigned(SerieData) then FLastSeriesStr := SerieData^.SeriesTitle;

  GenreNode := SelectedGenreNode;
  GenreData := tvGenres.GetNodeData(GenreNode);
  if not Assigned(GenreData) or (FLastGenreCode <> GenreData^.GenreCode) then
  begin
    Exclude(FLoadedBookViews, GenresView);
    if Assigned(GenreData) then
    begin
      FLastGenreCode := GenreData^.GenreCode;
      FLastGenreIsContainer := GenreData^.HasSubgenres or (GenreNode^.ChildCount > 0);
      FLastGenreIsTopLevelContainer :=
        (GenreData^.ParentCode = '0') and FLastGenreIsContainer;
      FRootGenreBooksRequested := False;
    end
    else
    begin
      FLastGenreCode := '';
      FLastGenreIsContainer := False;
      FLastGenreIsTopLevelContainer := False;
      FRootGenreBooksRequested := False;
    end;
    FLastGenreBookID.Clear;
  end;

  GroupData := tvGroups.GetNodeData(tvGroups.GetFirstSelected);
  if not Assigned(GroupData) or (FLastGroupID <> GroupData^.GroupID) then
  begin
    if Assigned(GroupData) then
      FLastGroupID := GroupData^.GroupID
    else
      FLastGroupID := MHL_INVALID_ID;
    FLastGroupBookID.Clear;
  end;
end;

procedure TfrmMain.SaveMainFormSettings;
begin
  SaveColumns;
  SaveBookViewSession;

  UpdatePositions;

  Settings.Splitters[0] := pnAuthorsView.Width;
  Settings.Splitters[1] := pnSeriesView.Width;
  Settings.Splitters[5] := FPublisher.Sidebar.Width;
  Settings.Splitters[6] := FPublishers.Sidebar.Width;
  Settings.Splitters[2] := pnGenresView.Width;
  Settings.Splitters[3] := pnSearchView.Width;
  Settings.Splitters[4] := pnGroupsView.Width;

  Settings.BookSRCollapsed := ctpBook.Collapsed;
  Settings.FileSRCollapsed := ctpFile.Collapsed;
  Settings.OtherSRCollapsed := ctpOther.Collapsed;
  Settings.CollapseMultiSeriesSearchResults :=
    cbCollapseMultiSeriesResults.Checked;

  Settings.InfoPanelHeight := ipnlAuthors.Height;

  Settings.WindowState := Ord(Self.WindowState);
  if WindowState = wsNormal then
  begin
    Settings.FormWidth := Width;
    Settings.FormHeight := Height;

    Settings.FormTop := Top;
    Settings.FormLeft := Left;
  end;

end;

procedure TfrmMain.ClearFilteredBookFocus(Tree: TBookTree);
begin
  // Returning focus from a modal/cancel button can make VCL focus the first
  // row even when filters hide every book. Never offer actions on that row.
  if Assigned(Tree.FocusedNode) and Tree.IsEffectivelyFiltered[Tree.FocusedNode] then
  begin
    Tree.ClearSelection; Tree.FocusedNode := nil;
    RefreshBookInfo(Tree);
  end;
end;

procedure TfrmMain.SyncBookViewSort(Tree: TBookTree);
begin
  FCoverOrders[Tree.Tag] := Default(TBookSortKey);
  UpdateBookViewSortHeader(Tree, Settings.TreeModes[Tree.Tag] = tmFlat);
  SyncCoverSort(Tree);
  FSortSettings[Tree.Tag].Column := Tree.Header.SortColumn;
  FSortSettings[Tree.Tag].Direction := Tree.Header.SortDirection;
end;

procedure TfrmMain.SaveBookViewSession;
begin
  if not Assigned(FBookViewSessions) or (FBookViewSessionCollection <= 0) then Exit;
  try
    for var Tree in TArray<TBookTree>.Create(tvBooksA, tvBooksS, tvBooksG,
      tvBooksSR, tvBooksF, FPublisher.Books, FPublishers.Books) do
      FBookViewSessions.Capture(FBookViewSessionCollection, Tree);
    FBookViewSessions.Save;
  except
    on E: Exception do MHLShowError('Не удалось сохранить сортировки и фильтры.' + sLineBreak + E.Message);
  end;
end;

procedure TfrmMain.BookViewRestoreDialogShow(Sender: TObject);
var Dialog: TForm; Bounds: TRect;
begin
  Dialog := TForm(Sender);
  Bounds := Monitor.WorkareaRect;
  // Center after VCL has applied the monitor DPI and sized the message.
  Dialog.SetBounds(Bounds.Left + (Bounds.Width - Dialog.Width) div 2,
    Bounds.Top + (Bounds.Height - Dialog.Height) div 2, Dialog.Width, Dialog.Height);
end;

procedure TfrmMain.RestoreBookViewSession;
var Restore: Boolean; Dialog: TForm; Remember: TCheckBox;
  ButtonTop, ExtraHeight, Choice: Integer;
begin
  // InitCollection runs after the first paint in the production startup.
  // Reading this small configuration never requests rows from any tab.
  if not Assigned(FBookViewSessions) then
  begin
    FBookViewSessions := TBookViewSessions.Create(Settings.WorkPath + 'book-views.ini');
    FBookViewRestoreMode := Ord(Settings.RestoreBookViews);
  end;
  Restore := FBookViewRestoreMode = Ord(rbvAutomatic);
  if (FBookViewRestoreMode = Ord(rbvAsk)) and
    FBookViewSessions.HasSettings(FCollection.CollectionID) then
  begin
    if not FBookViewsRestoreAsked then
    begin
      Dialog := CreateMessageDialog('Восстановить сортировки и фильтры из прошлой сессии?',
        mtConfirmation, [mbYes, mbNo]);
      try
        Dialog.Caption := 'Сортировки и фильтры';
        Dialog.Position := poDesigned;
        for var Component in Dialog do
          if Component is TButton then
            case TButton(Component).ModalResult of
              mrYes: TButton(Component).Caption := 'Да';
              mrNo: TButton(Component).Caption := 'Нет';
            end;
        ButtonTop := Dialog.ClientHeight;
        for var Component in Dialog do
          if Component is TButton then ButtonTop := Min(ButtonTop, TButton(Component).Top);
        ExtraHeight := MulDiv(28, Dialog.CurrentPPI, 96);
        Remember := TCheckBox.Create(Dialog); Remember.Parent := Dialog;
        Remember.Name := 'cbRememberBookViews'; Remember.Caption := 'Больше не спрашивать';
        Remember.Hint := 'Запомнить выбранный ответ для следующих запусков'; Remember.ShowHint := True;
        Remember.SetBounds(MulDiv(12, Dialog.CurrentPPI, 96), ButtonTop,
          Dialog.ClientWidth - MulDiv(24, Dialog.CurrentPPI, 96), MulDiv(21, Dialog.CurrentPPI, 96));
        Remember.Anchors := [akLeft, akTop, akRight];
        for var Component in Dialog do
          if Component is TButton then
          begin
            TButton(Component).Anchors := [akLeft, akTop];
            TButton(Component).Top := TButton(Component).Top + ExtraHeight;
          end;
        Dialog.ClientHeight := Dialog.ClientHeight + ExtraHeight;
        if MHLThemeDark then ApplyMHLControlTheme(Dialog);
        Dialog.OnShow := BookViewRestoreDialogShow;
        Choice := Dialog.ShowModal;
        FBookViewsRestoreAccepted := Choice = mrYes;
        FBookViewsRestoreAsked := True;
        if Remember.Checked and (Choice in [mrYes, mrNo]) then
        begin
          if FBookViewsRestoreAccepted then Settings.RestoreBookViews := rbvAutomatic
          else Settings.RestoreBookViews := rbvNever;
          Settings.SaveSettings;
        end;
      finally Dialog.Free; end;
    end;
    Restore := FBookViewsRestoreAccepted;
  end;
  for var Tree in TArray<TBookTree>.Create(tvBooksA, tvBooksS, tvBooksG,
    tvBooksSR, tvBooksF, FPublisher.Books, FPublishers.Books) do
  begin
    if Restore then FBookViewSessions.Restore(FCollection.CollectionID, Tree)
    else
    begin Tree.SortKeys := nil; TBookColumnFilters.ForTree(Tree).Clear; end;
    SyncBookViewSort(Tree);
    SetBookListTotals(Tree, 0, 0);
  end;
  FBookViewSessionCollection := FCollection.CollectionID;
end;

procedure TfrmMain.ClearBookSorting(Sender: TObject);
var Tree: TBookTree;
begin
  if FBookListLoading or (ActiveView = DownloadView) then Exit;
  GetActiveTree(Tree); Tree.SortKeys := nil;
  SortLoadedBooks(Tree);
end;

procedure TfrmMain.SortLoadedBooks(Tree: TBookTree);
var I, Primary: Integer;
begin
  if FBookListLoading then Exit;
  Primary := NoColumn;
  if Length(Tree.SortKeys) > 0 then
    for I := 0 to Tree.Header.Columns.Count-1 do
      if Tree.Header.Columns[I].Tag = Tree.SortKeys[0].Tag then Primary := I;
  Tree.Header.SortColumn := Primary;
  if Primary >= 0 then Tree.Header.SortDirection := Tree.SortKeys[0].Direction
  else begin Tree.Header.SortDirection := sdAscending; Tree.SortKeys := nil; end;
  FSortSettings[Tree.Tag].Column := Primary; FSortSettings[Tree.Tag].Direction := Tree.Header.SortDirection;
  FCoverOrders[Tree.Tag] := Default(TBookSortKey);
  SortVisibleTree(Tree, Primary, Tree.Header.SortDirection);
  if Assigned(FCoverGrid) then FCoverGrid.RefreshOrder(Tree);
  if FBookListCancelled then
  begin
    Tree.SortKeys := nil;
    Tree.Header.SortColumn := NoColumn;
    FSortSettings[Tree.Tag].Column := NoColumn;
  end;
  SyncCoverSort(Tree);
end;

procedure TfrmMain.SortVisibleTree(Tree: TBaseVirtualTree; Column: TColumnIndex;
      Direction: VirtualTrees.Types.TSortDirection);
var SavedCursor: TCursor;
begin
  if FBookListLoading then Exit;
  FBookListLoading := True;
  FBookListCancelled := False;
  FBookListLastPump := 0;
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crDefault;
  Inc(FBookInfoUpdateCount);
  FBookListCancel.Visible := True;
  FBookListCancel.BringToFront;
  FBookListCancel.Update;
  FController.CancelCheck := function: Boolean begin Result := PollBookListCancel; end;
  try
    Tree.SortTree(Column, Direction);
  finally
    FController.CancelCheck := nil;
    FBookListCancel.Visible := False;
    FBookListLoading := False;
    Dec(FBookInfoUpdateCount);
    Screen.Cursor := SavedCursor;
  end;
  if FBookListCancelled then StatusMessage := 'Сортировка отменена';
  Tree.Invalidate;
end;

procedure TfrmMain.ConfigureSelectorHeader(Tree: TVirtualStringTree; const NameCaption: string);
var Column: TVirtualTreeColumn;
begin
  Column := Tree.Header.Columns.Add;
  Column.Text := NameCaption;
  Column.Width := MulDiv(156, Tree.CurrentPPI, 96);
  Column := Tree.Header.Columns.Add;
  Column.Text := 'Книг';
  Column.Width := MulDiv(64, Tree.CurrentPPI, 96);
  Column.Alignment := taRightJustify;
  Tree.Header.MainColumn := 0;
  Tree.Header.AutoSizeIndex := 0;
  Tree.Header.SortColumn := NoColumn;
  Tree.Header.Options := Tree.Header.Options +
    [hoAutoResize, hoVisible, hoHotTrack, hoShowSortGlyphs, hoOwnerDraw] - [hoDrag];
  Tree.OnHeaderDrawQueryElements := SelectorHeaderQueryElements;
  Tree.OnAdvancedHeaderDraw := SelectorHeaderDraw;
  Tree.OnHeaderClick := SelectorHeaderClick;
end;

procedure TfrmMain.SelectorHeaderQueryElements(Sender: TVTHeader;
  var PaintInfo: THeaderPaintInfo; var Elements: THeaderPaintElements);
begin
  if not Assigned(PaintInfo.Column) and (MHLThemeDark or MHLThemeCustomized) then
    Include(Elements, hpeBackground);
end;

procedure TfrmMain.SelectorHeaderDraw(Sender: TVTHeader;
  var PaintInfo: THeaderPaintInfo; const Elements: THeaderPaintElements);
begin
  if hpeBackground in Elements then
  begin
    PaintInfo.TargetCanvas.Brush.Color := MHLThemeBackground;
    PaintInfo.TargetCanvas.Brush.Style := bsSolid;
    PaintInfo.TargetCanvas.FillRect(PaintInfo.PaintRectangle);
  end;
end;

procedure TfrmMain.SelectorHeaderClick(Sender: TVTHeader; HitInfo: TVTHeaderHitInfo);
var Tree: TVirtualStringTree;
begin
  if FBookListLoading or (HitInfo.Button <> mbLeft) or (HitInfo.Column < 0) then Exit;
  Tree := Sender.Treeview as TVirtualStringTree;
  if Sender.SortColumn = HitInfo.Column then
  begin
    if Sender.SortDirection = sdAscending then Sender.SortDirection := sdDescending
    else Sender.SortDirection := sdAscending;
  end
  else
  begin
    Sender.SortColumn := HitInfo.Column;
    if HitInfo.Column = 1 then Sender.SortDirection := sdDescending
    else Sender.SortDirection := sdAscending;
  end;
  if (Tree = tvGenres) and (Sender.SortColumn = 1) and not FGenreCountsReady then
  begin
    StartGenreCounts;
    Exit;
  end;
  SortVisibleTree(Tree, Sender.SortColumn, Sender.SortDirection);
  if FBookListCancelled then Sender.SortColumn := NoColumn;
  if Assigned(Tree.FocusedNode) then Tree.ScrollIntoView(Tree.FocusedNode, True);
end;

procedure TfrmMain.tvBooksTreeHeaderClick(Sender: TVTHeader; HitInfo: TVTHeaderHitInfo);
var
  Tree: TBookTree;
  LeftEdge, RightEdge: TDimension;
  ColumnTag: Integer;
begin
  Tree := Sender.Treeview as TBookTree;
  if HitInfo.Column < 0 then Exit;
  ColumnTag := Tree.Header.Columns[HitInfo.Column].Tag;
  Tree.Header.Columns.GetColumnBounds(HitInfo.Column, LeftEdge, RightEdge);
  if not (coFixed in Tree.Header.Columns[HitInfo.Column].Options) then
    Dec(RightEdge, TBookTreeAccess(Tree).EffectiveOffsetX);
  if (TArray.IndexOf<Integer>(Tree.HeaderFilterTags, ColumnTag) >= 0) and
    ((HitInfo.Button = mbLeft) and
     (HitInfo.X >= RightEdge - MulDiv(28, Tree.CurrentPPI, 96)) and
     (HitInfo.X < RightEdge - MulDiv(8, Tree.CurrentPPI, 96))) then
  begin
    if EditBookColumnFilter(Tree, ColumnTag) then ApplyBookColumnFilters(Tree);
    Exit;
  end;
  if HitInfo.Button = mbLeft then
  begin
    if Settings.TreeModes[Tree.Tag] = tmTree then Exit;
    Tree.UpdateSortKey(ColumnTag, (GetKeyState(VK_SHIFT) and $8000) <> 0);
    SortLoadedBooks(Tree);
  end;
end;

procedure TfrmMain.tvAuthorsChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
var
  SavedCursor: TCursor;
  Data: PAuthorData;
  FilterValue: TFilterValue;
{$IFDEF USELOGGER}
  logger: IScopeLogger;
{$ENDIF}

  procedure ClearScreen;
  begin
    lblAuthor.Caption := '...';
    lblBooksTotalA.Caption := '(0)';
    ipnlAuthors.Clear;
    tvBooksA.Clear;
  end;

begin
{$IFDEF USELOGGER}
{$ENDIF}

  if FInvisible then Exit;
  if ActiveView <> AuthorsView then
  begin
    Exclude(FLoadedBookViews, AuthorsView);
    Exit;
  end;
  if tvAuthors.RootNodeCount = 0 then
  begin
    ClearScreen; FLastAuthorID := MHL_INVALID_ID; FLastAuthorBookID.Clear;
    FOnlyNewFavoriteBooks := False; UpdateFavoriteControls;
  end;
  if (FIgnoreAuthorChange) or (Node = nil) then Exit;

  // finally восстанавливает курсор даже на пути Exit ниже, так что сохраняем до try
  SavedCursor := Screen.Cursor;
  try
    Data := tvAuthors.GetNodeData(Node);
    if not Assigned(Data) then
    begin
      ClearScreen;
      Exit;
    end;

    Screen.Cursor := crHourGlass;

    if FOnlyNewFavoriteBooks then
      try
        if not Assigned(FFavoriteStore) or not FFavoriteStore.IsFavorite(Data^) then FOnlyNewFavoriteBooks := False;
      except on E: EAuthorFavorites do FOnlyNewFavoriteBooks := False; end;
    if FLastAuthorID <> Data^.AuthorID then FLastAuthorBookID.Clear;
    FLastAuthorID := Data^.AuthorID;
    FLastAuthorStr := Data^.GetFullName;
    lblAuthor.Caption := FLastAuthorStr;

    if Assigned(FCollection) then FillCurrentAuthorBooks;
    UpdateFavoriteControls;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.tvAuthorsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if HandleSelectorNavigationKey(Key, Shift) then Exit;
  if Key = VK_RETURN then
  begin
    frmMain.ActiveControl := tvBooksA;
  end;
end;

procedure TfrmMain.tvAuthorsMeasureTextHeight(Sender: TBaseVirtualTree;
  TargetCanvas: TCanvas; Node: PVirtualNode; Column: TColumnIndex;
  const Text: string; var Extent: Integer);
begin
end;

procedure TfrmMain.tvSeriesChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
var
  SavedCursor: TCursor;
  Data: PSeriesData;
  FilterValue: TFilterValue;
{$IFDEF USELOGGER}
  logger: IScopeLogger;
{$ENDIF}

  procedure ClearScreen;
  begin
    lblSeries.Caption := '...';
    lblBooksTotalS.Caption := '(0)';
    ipnlSeries.Clear;
    tvBooksS.Clear;
  end;

begin
{$IFDEF USELOGGER}
  logger := GetScopeLogger('TfrmMain.tvSeriesChange');
{$ENDIF}

  if FInvisible then Exit;
  if ActiveView <> SeriesView then
  begin
    Exclude(FLoadedBookViews, SeriesView);
    Exit;
  end;
  if tvSeries.RootNodeCount = 0 then ClearScreen;
  if (Node = nil) then Exit;

  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    Data := tvSeries.GetNodeData(Node);
    if not Assigned(Data) then
    begin
      ClearScreen;
      Exit;
    end;

    if FLastSeriesID <> Data^.SeriesID then FLastSeriesBookID.Clear;
    FLastSeriesID := Data^.SeriesID;
    FLastSeriesStr := Data^.SeriesTitle;
    lblSeries.Caption := FLastSeriesStr;

    FilterValue := SeriesBookFilter;
    if Assigned(FCollection) then
      FillBooksTree(tvBooksS, cbLangSelectS,
        function: IBookIterator begin Result := FCollection.GetBookIterator(bmBySeries, False, @FilterValue); end, False, False, @FLastSeriesBookID); // авторы
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.tvSeriesKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if HandleSelectorNavigationKey(Key, Shift) then Exit;
  if Key = VK_RETURN then
  begin
    frmMain.ActiveControl := tvBooksS;
  end;
end;

function TfrmMain.SelectedGenreNode: PVirtualNode;
begin
  Result := tvGenres.FocusedNode;
  if not Assigned(Result) or not tvGenres.Selected[Result] then
    Result := tvGenres.GetFirstSelected;
end;

procedure TfrmMain.tvGenresChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
var
  SavedCursor: TCursor;
  Data: PGenreData;
{$IFDEF USELOGGER}
  logger: IScopeLogger;
{$ENDIF}
begin
{$IFDEF USELOGGER}
  logger := GetScopeLogger('TfrmMain.tvGenresChange');
{$ENDIF}

  if FInvisible then Exit;
  if ActiveView <> GenresView then
  begin
    Exclude(FLoadedBookViews, GenresView);
    Exit;
  end;

  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    // Virtual Treeview reports nil for a batched change and can report a
    // deselected node. The current selection determines the displayed genre.
    Node := SelectedGenreNode;
    Data := tvGenres.GetNodeData(Node);
    if not Assigned(Data) then
    begin
      Exclude(FLoadedBookViews, GenresView);
      FLastGenreCode := '';
      FLastGenreIsContainer := False;
      FLastGenreIsTopLevelContainer := False;
      FRootGenreBooksRequested := False;
      FLastGenreBookID.Clear;
      btnShowGenreBooks.Visible := False;
      lblGenreTitle.Caption := '...';
      lblBooksTotalG.Caption := '(0)';
      ipnlGenres.Clear;
      tvBooksG.Clear;
      Exit;
    end;

    if FLastGenreCode <> Data^.GenreCode then
    begin
      FLastGenreCode := Data^.GenreCode;
      FRootGenreBooksRequested := False;
      Exclude(FLoadedBookViews, GenresView);
      FLastGenreBookID.Clear;
    end
    else if GenresView in FLoadedBookViews then
      Exit;
    lblGenreTitle.Caption := Data^.GenreAlias;
    FLastGenreIsContainer := Data^.HasSubgenres or (Node^.ChildCount > 0);
    FLastGenreIsTopLevelContainer := (Data^.ParentCode = '0') and FLastGenreIsContainer;

    // A root genre can represent hundreds of thousands of books. Selecting it
    // is therefore navigation-only: do not expand it and do not build the
    // combined result until the user presses the explicit button.
    FillCurrentGenreBooks;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.btnShowGenreBooksClick(Sender: TObject);
begin
  if not FLastGenreIsTopLevelContainer or not Assigned(FCollection) then
    Exit;

  FRootGenreBooksRequested := True;
  btnShowGenreBooks.Enabled := False;
  try
    try
      // First actual load also restores the language deferred by root navigation.
      Exclude(FLoadedBookViews, GenresView);
      EnsureActiveBookViewLoaded;
    except
      FRootGenreBooksRequested := False;
      Exclude(FLoadedBookViews, GenresView);
      raise;
    end;
  finally
    btnShowGenreBooks.Enabled := True;
  end;
end;

procedure TfrmMain.tvGenresKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    frmMain.ActiveControl := tvBooksG;
  end;
end;


procedure TfrmMain.tvGroupsChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
var
  SavedCursor: TCursor;
  Data: PGroupData;
{$IFDEF USELOGGER}
  logger: IScopeLogger;
{$ENDIF}
begin
{$IFDEF USELOGGER}
  logger := GetScopeLogger('TfrmMain.tvGroupsChange');
{$ENDIF}

  if FInvisible then Exit;
  if ActiveView <> FavoritesView then
  begin
    Exclude(FLoadedBookViews, FavoritesView);
    Exit;
  end;

  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    Data := tvGroups.GetNodeData(Node);
    if not Assigned(Data) then
    begin
      lblGroups.Caption := '...';
      lblBooksTotalF.Caption := '(0)';
      ipnlFavorites.Clear;
      tvBooksF.Clear;
      Exit;
    end;

    lblGroups.Caption := Data^.Text;
    if FLastGroupID <> Data^.GroupID then
    begin
      FLastGroupID := Data^.GroupID;
      FLastGroupBookID.Clear;
    end;

    FillBooksTree(tvBooksF, cbLangSelectF,
        function: IBookIterator begin Result := FSystemData.GetBookIterator(FLastGroupID); end, True, True, @FLastGroupBookID);
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.tvGroupsDragDrop(
  Sender: TBaseVirtualTree;
  Source: TObject;
  DataObject: IDataObject;
  Formats: TFormatArray;
  Shift: TShiftState;
  Pt: TPoint;
  var Effect: Integer;
  Mode: TDropMode
  );
var
  Nodes: TNodeArray;
  i: Integer;
  GroupData: PGroupData;
  SourceGroupID: Integer;
  TargetGroupID: Integer;
  BookData: PBookRecord;

  procedure SelectChildNodes(ParentNode: PVirtualNode);
  var
    Node: PVirtualNode;
  begin
    if ParentNode.ChildCount = 0 then
      Exit;
    Node := ParentNode.FirstChild;
    while Assigned(Node) do
    begin
      SelectChildNodes(Node);
      tvBooksF.Selected[Node] := True;
      Node := tvBooksF.GetNextSibling(Node);
    end;
  end;

begin
  if Source <> tvBooksF then
  begin
    ExplorerFilesDragDrop(Sender, Source, DataObject, Formats, Shift, Pt, Effect, Mode);
    Exit;
  end;
  SourceGroupID := FLastGroupID;

  GroupData := tvGroups.GetNodeData(tvGroups.DropTargetNode);
  Assert(Assigned(GroupData));
  TargetGroupID := GroupData^.GroupID;

  Nodes := tvBooksF.GetSortedSelection(False);

  for i := 0 to High(Nodes) do
    SelectChildNodes(Nodes[i]);

  Nodes := tvBooksF.GetSortedSelection(False);

  for i := 0 to High(Nodes) do
  begin
    BookData := tvBooksF.GetNodeData(Nodes[i]);
    if BookData^.nodeType = ntBookInfo then
    begin
      FSystemData.CopyBookToGroup(BookData^.BookKey, SourceGroupID, TargetGroupID, ssShift in Shift);
    end;
  end;
  Exclude(FLoadedBookViews, FavoritesView);
  if ActiveView = FavoritesView then EnsureActiveBookViewLoaded;
end;

procedure TfrmMain.tvGroupsDragOver(Sender: TBaseVirtualTree; Source: TObject; Shift: TShiftState; State: TDragState; Pt: TPoint; Mode: TDropMode; var Effect: Integer; var Accept: Boolean);
var
 Data: PGroupData;
begin
  if Source <> tvBooksF then
  begin
    ExplorerFilesDragOver(Sender, Source, Shift, State, Pt, Mode, Effect, Accept);
    Exit;
  end;
  Data := tvGroups.GetNodeData(tvGroups.DropTargetNode);
  if Assigned(Data) then
    if Data^.GroupID <> FLastGroupID then
      Accept := True;
end;

procedure TfrmMain.tvGroupsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    frmMain.ActiveControl := tvBooksF;
  end;
end;

procedure TfrmMain.tvBooksTreeChange(Sender: TBaseVirtualTree; Node: PVirtualNode);
var
  Data: PBookRecord;
  Tree: TBookTree;
  InfoPanel: TInfoPanel;
  isFBDDocument, LocalReadable: Boolean;
  StoredBookKey: PBookKey;
  BookCollection: IBookCollection;
  BookSeries: TBookSeries;
  SeriesLinks, ReviewURL, ReviewNamespace: string;
  GalleryBook, ReviewBook: TBookRecord;
  ReviewPersonalOnly: Boolean;

begin
  if FInvisible or (FBookInfoUpdateCount > 0) then Exit;

  Tree := Sender as TBookTree;

  StoredBookKey := nil;

  if Tree = tvBooksA then
  begin
    InfoPanel := ipnlAuthors;
    StoredBookKey := @FLastAuthorBookID;
  end
  else if Tree = tvBooksS then
  begin
    InfoPanel := ipnlSeries;
    StoredBookKey := @FLastSeriesBookID;
  end
  else if Tree = FPublisher.Books then
  begin
    InfoPanel := FPublisher.Info;
    StoredBookKey := @FLastPublisherBookID;
  end
  else if Tree = FPublishers.Books then
  begin
    InfoPanel := FPublishers.Info;
    StoredBookKey := @FSelectedPublisherBook;
  end
  else if Tree = tvBooksG then
  begin
    InfoPanel := ipnlGenres;
    StoredBookKey := @FLastGenreBookID;
  end
  else if Tree = tvBooksSR then
    InfoPanel := ipnlSearch
  else if Tree = tvBooksF then
  begin
    InfoPanel := ipnlFavorites;
    StoredBookKey := @FLastGroupBookID;
  end
  else
  begin
    Assert(False);
    Exit;
  end;


  if not Assigned(FBookPreviews[Tree.Tag]) then
  begin
    FBookPreviews[Tree.Tag]:=TBookInfoPreview.CreateFor(Self,InfoPanel);
    FBookPreviews[Tree.Tag].OnCoverChanged:=
      procedure(Sender: TObject)
      begin
        if Assigned(FCoverGrid) then FCoverGrid.RefreshCover(Tree,Tree.FocusedNode);
      end;
    FBookPreviews[Tree.Tag].OnRequestComponent:=
      procedure(ID: string)
      begin
        RequestOptionalComponent(ID,'Для предпросмотра этой обложки нужен декодер JPEG XL.');
      end;
  end;
  if Tree=tvBooksSR then FSearchPreviewBook.Clear;
  FBookPreviews[Tree.Tag].Cancel;
  InfoPanel.BeginUpdate;
  try
  InfoPanel.Clear;
  if not Assigned(Node) then
  begin
    if Assigned(StoredBookKey) then StoredBookKey^.Clear;
    Exit;
  end;
  Data := Tree.GetNodeData(Node);

  if not Assigned(Data) or (Data^.nodeType <> ntBookInfo) then
  begin
    if Assigned(StoredBookKey) then
      StoredBookKey^.Clear;
    Exit;
  end;

  if Assigned(StoredBookKey) then
    StoredBookKey^ := Data^.BookKey;

  if Settings.ShowInfoPanel then
  begin
    SeriesLinks := TSeriesHelper.GetLink(Data^.SeriesID, Data^.Series);
    try
      BookCollection := FSystemData.GetCollection(Data^.BookKey.DatabaseID);
      BookSeries := BookCollection.GetBookSeries(Data^.BookKey);
      if Length(BookSeries) > 0 then
        SeriesLinks := TSeriesHelper.GetLinkList(BookSeries);
    except
      // The information panel must remain usable when a removable or network
      // collection is temporarily unavailable; the primary series is already
      // present in the tree record and is a safe fallback.
    end;

    InfoPanel.SetBookInfo(
      Data^.Title,
      TAuthorsHelper.GetLinkList(Data^.Authors),
      SeriesLinks,
      TGenresHelper.GetLinkList(Data^.Genres)
    );
    InfoPanel.SetReadingSupport(ReaderAvailability(Data^.FileExt));
    InfoPanel.DetailsButton.OnClick := ShowBookInfo;
    InfoPanel.DetailsButton.Visible := True;
    ReviewBook := Data^;
    ReviewPersonalOnly := (Tree = tvBooksF) or (ReviewBook.BookKey.BookID <= 0);
    ReviewURL := ''; ReviewNamespace := '';
    if Assigned(BookCollection) then
    begin
      try
        ReviewNamespace := VarToStr(BookCollection.GetProperty(PROP_SOURCE_LIBRARY));
        if not isPrivateCollection(BookCollection.CollectionCode) then
          ReviewURL := BookCollection.GetViewURL(ReviewBook.LibID);
      except end;
    end;
    if not Assigned(FBookReviews[Tree.Tag]) then
      FBookReviews[Tree.Tag] := TBookReviewPreview.CreateFor(Self, InfoPanel);
    FBookReviews[Tree.Tag].Configure(ReviewURL,
      function: string
      var ReviewCollection: IBookCollection;
        StoredReview: TBookRecord;
      begin
        ReviewCollection := nil;
        try ReviewCollection := FSystemData.GetCollection(ReviewBook.BookKey.DatabaseID); except end;
        StoredReview := ReadSavedBookText(ReviewBook, ReviewCollection, ReviewPersonalOnly);
        Result := StoredReview.Review;
      end,
      function(const Previous, Review: string; out Failure: string): Boolean
      begin
        Result := StorePreviewReview(ReviewBook, ReviewPersonalOnly, ReviewNamespace,
          ReviewURL, Previous, Review, Failure);
      end);
    if (bpIsLocal in Data^.BookProps) and CatalogBookAvailable(Data^, False) then
    begin
      GalleryBook := Data^;
      InfoPanel.Gallery.PreviewSettingsFile := Settings.DataPath + 'gallery-window.ini';
      InfoPanel.Gallery.SetBook(IntToStr(GalleryBook.BookKey.DatabaseID) + ':' +
        IntToStr(GalleryBook.BookKey.BookID),
        IfThen(IsArchiveExt(GalleryBook.FileName+GalleryBook.FileExt),FB2_EXTENSION,GalleryBook.FileExt),
        function: TStream
        begin
          Result := OpenBookImageSource(GalleryBook);
        end);
    end;
    try
      if Assigned(BookCollection) then
        InfoPanel.SetPublisherSeriesLinks(TSeriesHelper.GetLinkList(
          BookCollection.GetBookPublisherSeries(Data^.BookKey), True));
    except
      // Keep the rest of the panel usable for temporarily unavailable collections.
    end;

    LocalReadable:=(bpIsLocal in Data^.BookProps) and CatalogBookAvailable(Data^,False);
    FBookPreviews[Tree.Tag].Load(Data^, LocalReadable and Settings.ShowBookCover,
      Settings.ShowBookAnnotation, LocalReadable and Settings.Fb2InfoPriority,LocalReadable);
    if Tree=tvBooksSR then FSearchPreviewBook:=Data^.BookKey;

  end;

  finally
    InfoPanel.EndUpdate;
  end;

  if IsPrivate and IsNonFB2 then
  begin
    isFBDDocument := Data^.GetBookFormat = bfFbd;
    tbtnFBD.Caption := IfThen(isFBDDocument, rstrEditFBD, rstrConvert2FBD);
    tbtnAutoFBD.Visible := isFBDDocument;
  end;
end;

procedure TfrmMain.tvBooksTreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
const
  CheckState: array [Boolean] of TCheckState = (csCheckedNormal, csUncheckedNormal);
var
  Tree: TBookTree;
  Left: TVirtualStringTree;
  Node: PVirtualNode;
  Data: PBookRecord;
begin
  if HandleSelectorNavigationKey(Key, Shift) then Exit;
  if Key = VK_INSERT then
  begin
    Tree := (Sender as TBookTree);
    Node := Tree.FocusedNode;
    if Assigned(Node) then
    begin
      Data := Tree.GetNodeData(Node);
      if Data^.nodeType = ntBookInfo then
        Tree.CheckState[Node] := CheckState[Tree.CheckState[Node] = csCheckedNormal];
      Tree.Selected[Node] := False;
      Node := Tree.GetNext(Node);

      if Assigned(Node) then
      begin
        Tree.Selected[Node] := True;
        Tree.FocusedNode := Node;
      end;
    end;
  end
  else if (Key in [VK_RIGHT, VK_LEFT]) and (ssCtrl in Shift) then
  begin
    case ActiveView of
      GenresView:
        Left := tvGenres;
      FavoritesView:
        Left := tvGroups;
    else
      // SearchView и DownloadView не имеют левого дерева
      Exit;
    end;

    Node := Left.FocusedNode;
    Left.Selected[Node] := False;

    if (Key = VK_RIGHT) then
      Node := Left.GetNext(Node)
    else
      Node := Left.GetPrevious(Node);

    if Assigned(Node) then
    begin
      Left.Selected[Node] := True;
      Left.FocusedNode := Node;
    end;

    Tree := (Sender as TBookTree);
    Node := Tree.GetFirst;
    if Assigned(Node) then
      Tree.Selected[Node] := True;
  end;
end;

procedure TfrmMain.tvBooksTreeMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Node: PVirtualNode;
  Data: PBookRecord;
  Tree: TBookTree;
  Selected: PVirtualNode;
begin
  // Ctrl+Shift extends the current row selection in Virtual Treeview.
  if (Button = mbLeft) and (ssShift in Shift) and not (ssCtrl in Shift) then
  begin
    Tree := Sender as TBookTree;
    Selected := nil;
    try
      ClearLabels(Tree.Tag, True);
      Node := Tree.GetFirstSelected;
      Selected := Node;
      while Assigned(Node) do
      begin
        Data := Tree.GetNodeData(Node);
        if Data^.nodeType = ntBookInfo then
        begin
          if Tree.CheckState[Node] = csCheckedNormal then
            Tree.CheckState[Node] := csUncheckedNormal
          else
            Tree.CheckState[Node] := csCheckedNormal;
          Tree.Selected[Node] := False;
        end;
        Node := Tree.GetNextSelected(Node);
      end;
    finally
      if Assigned(Selected) then
        Tree.Selected[Selected] := True;
    end;
  end;
end;

procedure TfrmMain.btnClearDownloadClick(Sender: TObject);
begin
  btnPauseDownloadClick(Sender);
  FDownloadNode := nil;
  tvDownloadList.Clear;
  UpdateDownloadCount;
end;

procedure TfrmMain.btnClearEdSeriesClick(Sender: TObject);
begin
  edLocateSeries.Clear;
  frmMain.ActiveControl := edLocateSeries;
end;

procedure TfrmMain.btnClearFilterEditsClick(Sender: TObject);
begin
  TBookColumnFilters.ForTree(tvBooksSR).Clear;
  DoClearFilter(False);
  SetBookListTotals(tvBooksSR,0,0);
end;

procedure TfrmMain.MoveDwnldListNodes(Sender: TObject);
var
  i: Integer;
  List: TSelectionList;
begin
  GetSelections(tvDownloadList, List);
  for i := 0 to tvDownloadList.SelectedCount - 1 do
    case (Sender as TToolButton).Tag of
      20: tvDownloadList.MoveTo(List[tvDownloadList.SelectedCount - i - 1], tvDownloadList.GetFirst, amInsertBefore, False);
      21: tvDownloadList.MoveTo(List[i], tvDownloadList.GetPrevious(List[i]), amInsertBefore, False);
      22: tvDownloadList.MoveTo(List[tvDownloadList.SelectedCount - i - 1], tvDownloadList.GetNext(List[tvDownloadList.SelectedCount - i - 1]), amInsertAfter, False);
      23: tvDownloadList.MoveTo(List[i], tvDownloadList.GetLast, amInsertAfter, False);
    end;
end;

procedure TfrmMain.CopyToCollectionClick(Sender: TObject);
var
  R: TBookRecord;
  ID: Integer;
  Tree: TBookTree;
  Node: PVirtualNode;
  Data: PBookRecord;
  SavedCursor: TCursor;
  targetCollection: IBookCollection;
  bookIDList: TBookIdList;
  bookIDStruct: TBookIdStruct;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    if ActiveView = FavoritesView then
    begin
      MHLShowWarning(rstrMainUnableToCopy);
      Exit;
    end;

    GetActiveTree(Tree);
    ID := (Sender as TMenuItem).Tag;
    targetCollection := FSystemData.GetCollection(ID);

    FillBookIdList(Tree, bookIDList, False);

    Node := Tree.GetFirst;
    while Assigned(Node) do
    begin
      Data := Tree.GetNodeData(Node);
      for bookIDStruct in bookIDList do
      begin
        if bookIDStruct.BookKey.IsSameAs(Data^.BookKey) then
          break;
      end;
      if bookIDStruct.BookKey.IsSameAs(Data^.BookKey) then
      begin
        FCollection.GetBookRecord(Data^.BookKey, R, True);
        targetCollection.InsertBook(R, True, True);
      end;

      Node := Tree.GetNext(Node);
    end;

    SetLength(BookIDList, 0);
    FillBookIdList(Tree, bookIDList, True);
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.InfoPanelResize(Sender: TObject);
begin
  SetInfoPanelHeight((Sender as TWinControl).Height);
end;

procedure TfrmMain.InfoPanelResizeFinished(Sender: TObject);
var Panel: TInfoPanel;
begin
  Panel := TInfoPanel(TMHLSplitter(Sender).ResizeControl);
  Settings.ManualInfoPanelHeight := MulDiv(Panel.Height, 96, Panel.Font.PixelsPerInch);
end;

procedure TfrmMain.AutoFitInfoPanel(Sender: TObject);
begin
  Settings.ManualInfoPanelHeight := 0;
  for var Panel in TArray<TInfoPanel>.Create(ipnlAuthors, ipnlSeries,
    FPublisher.Info, FPublishers.Info, ipnlGenres, ipnlSearch, ipnlFavorites) do
    if Panel.Showing then InfoPanelContentChanged(Panel);
end;

procedure TfrmMain.AddCurrentToList(const Tree: TBookTree; var BookIDList: TBookIdList);
var
  Data: PBookRecord;
begin
  SetLength(BookIDList, 0);
  Data := Tree.GetNodeData(Tree.FocusedNode);
  if not Assigned(Data) or (Data^.NodeType <> ntBookInfo) then Exit;
  if (Tree = tvBooksF) and not CatalogBookMatchesSaved(Data^) then Exit;
  SetLength(BookIDList, 1); BookIDList[0] := Default(TBookIdStruct);
  BookIDList[0].BookKey := Data^.BookKey;
  // Every queued export/download keeps the selected row's identity, even
  // when an ordinary catalog refresh replaces its key before worker lookup.
  BookIDList[0].HasExpectedIdentity := True;
  BookIDList[0].ExpectedLibID := Data^.LibID;
  BookIDList[0].ExpectedPhysicalIdentity := ReaderBookPhysicalIdentity(Data^);
end;

procedure TfrmMain.FillBookIdList(const Tree: TBookTree; var BookIDList: TBookIdList; const Uncheck: Boolean);
var Skipped: Integer;
begin
  BookIDList := BuildBookSelectionSnapshot(Tree,
    function(Node: PVirtualNode; Book: PBookRecord): Boolean
    begin Result := IsSelectedBookNode(Node, Book); end,
    function(const Book: TBookRecord): Boolean
    begin Result := (Tree <> tvBooksF) or CatalogBookMatchesSaved(Book, False); end,
    Uncheck, Skipped);
  if Skipped > 0 then MHLShowInfo(Format('Пропущено книг из группы: %d. ' +
    'Они больше не совпадают с каталогом. Записи и заметки сохранены; ' +
    'экспорт и скачивание для них не выполняются.', [Skipped]));
end;

procedure TfrmMain.SendToDeviceExecute(Sender: TObject);
var
  AFolder: string;
  SaveFolderTemplate: string;
  ScriptID: Integer;
  BookIDList: TBookIdList;
  Results: TBookExportResults;
  Plan: TBookExportScriptPlan;
  Files: string;
  Tree: TBookTree;
  ExportMode: TExportMode;
  ExplicitFormat, ExternalScript, KeepSourceFormat, KeepFB2EPUB, ZipEachBook: Boolean;
  NameCollision: TBookNameCollision;
  SendOptions: TBookSendOptions;
  SaveBooks: TArray<TBookRecord>;
  ImageQuality, Required: string;
  RequiredIDs: TArray<string>;
  UnifiedSave: Boolean;
  UseMTP: Boolean;
  DeviceShellItem: IShellItem;
  GroupData: PGroupData;
  AuthorData: PAuthorData;
  TemplateContext: TBookTemplateContext;
begin
  ScriptID := (Sender as TComponent).Tag - 901;
  if (ScriptID >= 0) and (ScriptID < Settings.Scripts.Count) and Settings.Scripts[ScriptID].Standalone then
  begin
    Settings.Scripts[ScriptID].Run; Exit;
  end;
  if ScriptID >= Settings.Scripts.Count then
    raise EArgumentException.Create('Команда экспорта больше не существует. Откройте меню повторно.');
  if not Assigned(FCollection) then Exit;
  GetActiveTree(Tree);
  if not Assigned(Tree) then Exit;
  // Keep the selection while the destination dialog can still be canceled.
  FillBookIdList(Tree, BookIDList, False);
  if FResumingSave then BookIDList:=Copy(FSaveContinuation.Books);

  UseMTP := False;

  TemplateContext := Default(TBookTemplateContext);
  if FResumingSave then
    TemplateContext := FSaveContinuation.Options.TemplateContext
  else if ActiveView = AuthorsView then
  begin
    AuthorData := tvAuthors.GetNodeData(tvAuthors.GetFirstSelected);
    if Assigned(AuthorData) then
    begin
      TemplateContext.CollectionID := FCollection.CollectionID;
      TemplateContext.AuthorID := AuthorData^.AuthorID;
    end;
  end
  else if ActiveView = FavoritesView then
  begin
    GroupData := tvGroups.GetNodeData(tvGroups.GetFirstSelected);
    if Assigned(GroupData) then TemplateContext.GroupName := GroupData^.Text;
  end;

  if Length(BookIDList) = 0 then
  begin
    MHLShowError(rstrNoBookSelected);
    Exit;
  end;

  AFolder := Settings.DeviceDir;
  SaveFolderTemplate := Settings.FolderTemplate;
  ScriptID := (Sender as TComponent).Tag;
  UnifiedSave:=(ScriptID=0) or (ScriptID=795) or (ScriptID=799);
  Required:='';
  ExplicitFormat := (ScriptID = 850) or (ScriptID = 854);
  ImageQuality:='ask'; KeepSourceFormat:=False; KeepFB2EPUB:=False; ZipEachBook:=False; NameCollision:=bncKeepBoth; SendOptions:=Default(TBookSendOptions);

  ExportMode := ResolveBookExportMode(ScriptID, Settings.ExportMode,
    isFB2Collection(FCollection.CollectionCode) or Settings.AllowMixed);

  if UnifiedSave then
  begin
    SetLength(SaveBooks,Length(BookIDList));
    for var I:=0 to High(BookIDList) do
    begin
      SaveBooks[I]:=Default(TBookRecord); SaveBooks[I].BookKey:=BookIDList[I].BookKey;
      SaveBooks[I].Title:='Недоступная книга';
      if BookIDList[I].BookKey.BookID<=0 then Continue;
      try
        var BookCollection:=FSystemData.GetCollection(BookIDList[I].BookKey.DatabaseID);
        var Snapshot:=Default(TBookRecord);
        if not Assigned(BookCollection) then Continue;
        BookCollection.GetBookRecord(BookIDList[I].BookKey,Snapshot,False);
        if BookIDList[I].HasExpectedIdentity and not ReaderBookMatchesExpectedIdentity(
          BookIDList[I].ExpectedLibID,BookIDList[I].ExpectedPhysicalIdentity,Snapshot,
          VarToStr(BookCollection.GetProperty(PROP_SOURCE_LIBRARY))) then Continue;
        SaveBooks[I]:=Snapshot;
        BookIDList[I].HasExpectedIdentity:=True;
        BookIDList[I].ExpectedLibID:=Snapshot.LibID;
        BookIDList[I].ExpectedPhysicalIdentity:=ReaderBookPhysicalIdentity(Snapshot);
      except
        // The worker reports each unavailable/stale row and preserves its
        // selection. Never estimate a different book that reused the ID.
      end;
    end;
    var Initial: PBookSendOptions:=nil;
    if FResumingSave then Initial:=@FSaveContinuation.Options;
    if not ChooseBookSendOptions(Length(BookIDList),AFolder,Settings.ExportMode,SendOptions,True,SaveBooks,Initial,'','',True,@TemplateContext) then
    begin
      if SendOptions.RequiredComponent<>'' then
      begin
        var Remaining: TBookIdList; SetLength(Remaining,Length(BookIDList)); var Count:=0;
        for var Entry in BookIDList do if Entry.HasExpectedIdentity then
        begin Remaining[Count]:=Entry; Inc(Count); end;
        SetLength(Remaining,Count);
        if Count>0 then StoreBookSaveContinuation(Settings.SettingsFileName,SendOptions.RequiredComponent,SendOptions,Remaining);
        EnsureProgramUpdateForm; FProgramUpdateForm.RequestComponents(SendOptions.RequiredComponents,
          'Для оценки выбранных книг нужны дополнительные компоненты. После установки вернёмся к сохранению.',True);
      end;
      Exit;
    end;
    // The accepted dialog updates the shared preferences; restore this new
    // folder policy after the worker, not the value from before the dialog.
    SaveFolderTemplate:=Settings.FolderTemplate;
    AFolder:=SendOptions.Folder; DeviceShellItem:=SendOptions.ShellItem;
    UseMTP:=SendOptions.UseMTP; ExplicitFormat:=SendOptions.ExplicitFormat;
    KeepSourceFormat:=SendOptions.KeepSourceFormat;
    KeepFB2EPUB:=SendOptions.KeepFB2EPUB; ZipEachBook:=SendOptions.ZipEachBook;
    NameCollision:=SendOptions.NameCollision;
    ExportMode:=SendOptions.Mode; ImageQuality:=SendOptions.ImageQuality;
    if (ScriptID=795) and not UseMTP then Settings.SyncExportDir:=AFolder;
    FLastDeviceDir:=AFolder; ScriptID:=SendOptions.ScriptIndex;
    if ScriptID>=0 then ExportMode:=ResolveBookExportMode(901+ScriptID,Settings.ExportMode,
      isFB2Collection(FCollection.CollectionCode) or Settings.AllowMixed);
  end
  else
  begin
    Dec(ScriptID, 901);

    if Settings.PromptDevicePath then
    begin
      if FLastDeviceDir = '' then
        FLastDeviceDir := Settings.DeviceDir;
      if not GetFolderShellItem(Handle, rstrProvideThePath, FLastDeviceDir, DeviceShellItem) then
        Exit
      else
      begin
        AFolder := FLastDeviceDir;
        UseMTP := IsShellPath(AFolder);
      end;
    end;
  end;

  Results := nil;
  ExternalScript := (ScriptID >= 0) and (Settings.Scripts[ScriptID].Path <> '%COPY%');
  try
    if ScriptID >= 0 then
    begin
      Plan := PrepareBookExportScript(Settings.Scripts[ScriptID].Path,
        Settings.Scripts[ScriptID].Params, AFolder, Settings.TempPath, SaveFolderTemplate);
      AFolder := Plan.Destination;
      Settings.FolderTemplate := Plan.FolderTemplate;
    end;

    if isOnlineCollection(FCollection.CollectionCode) and
      not unit_ExportToDevice.DownloadBooksForExport(BookIDList) then
    begin
      StatusMessage := 'Подготовка экспорта отменена. Отметки книг сохранены.';
      Exit;
    end;

    if ExternalScript then
    begin
      unit_ExportToDevice.ExportToDevice(AFolder, BookIDList, ExportMode, True,
        Files, Results, DeviceShellItem, UseMTP,False,
        procedure(ID: string) begin RequestOptionalComponent(ID); end,
        'ask',False,False,False,nil,bncKeepBoth,False,False,False,nil,@TemplateContext);
      if not AllBooksPreparedForScript(Results) then
      begin
        StatusMessage := 'Инструмент не запущен: подготовлены не все книги. Отметки сохранены.';
        Exit;
      end;
      Settings.Scripts[ScriptID].TMPParams := StringReplace(Plan.Parameters,
        '%FILENAME%', Files, [rfReplaceAll]);
      Settings.Scripts[ScriptID].Run;
      StatusMessage := 'Внешний инструмент запущен. Отметки сохранены; итог работы проверьте в инструменте.';
    end
    else
    begin
      if UnifiedSave then Settings.FolderTemplate:=SendOptions.FolderTemplate;
      unit_ExportToDevice.ExportToDevice(AFolder, BookIDList, ExportMode, False,
        Files, Results, DeviceShellItem, UseMTP, ExplicitFormat,
        procedure(ID: string) begin Required:=ID; end, ImageQuality,
        KeepSourceFormat, KeepFB2EPUB, ZipEachBook,
        procedure(IDs:TArray<string>) begin RequiredIDs:=IDs; if Length(IDs)>0 then Required:=IDs[0]; end,
        NameCollision,SendOptions.Grayscale,SendOptions.StopOnDamage,SendOptions.FillCatalogueMetadata,
        @SendOptions.ExternalConverter,@TemplateContext);
      StatusMessage := Format('Экспортировано книг: %d из %d. Остальные отметки сохранены.',
        [SuccessfulBookExportCount(Results), Length(BookIDList)]);
    end;
  finally
    if not ExternalScript then ApplySuccessfulExportMarks(Tree, Results);
    Settings.FolderTemplate := SaveFolderTemplate;
    if (ScriptID >= 0) and (ScriptID < Settings.Scripts.Count) then
      Settings.Scripts[ScriptID].TMPParams := '';
  end;
  if Required<>'' then
  begin
    if UnifiedSave then
    begin
      var Remaining: TBookIdList; SetLength(Remaining,Length(Results)); var Count:=0;
      for var Item in Results do
        if (Item.State<>besSucceeded) and Item.Book.HasExpectedIdentity then
        begin Remaining[Count]:=Item.Book; Inc(Count); end;
      SetLength(Remaining,Count);
      if Count>0 then StoreBookSaveContinuation(Settings.SettingsFileName,Required,SendOptions,Remaining);
    end;
    if Length(RequiredIDs)>0 then
    begin EnsureProgramUpdateForm; FProgramUpdateForm.RequestComponents(RequiredIDs,
      'Для сохранения выбранных книг нужны дополнительные компоненты.',True); end
    else RequestOptionalComponent(Required);
  end;
end;

procedure TfrmMain.ResumeBookSave(var Message: TMessage);
var Command: TComponent; Token: string;
begin
  if (FSaveContinuation.Token='') or Application.Terminated or (csDestroying in ComponentState) then Exit;
  Token:=FSaveContinuation.Token;
  Command:=TComponent.Create(nil); FResumingSave:=True;
  try
    try
      if FSaveContinuation.SourceFile<>'' then
        raise Exception.Create('Этот план относится к отдельному файлу. Откройте его в читалке и повторите сохранение.');
      Command.Tag:=795; SendToDeviceExecute(Command);
    except on E: Exception do begin LogDiagnosticError('save-resume',E); MHLShowError(E.Message); end; end;
  finally
    Command.Free; FResumingSave:=False; FSaveContinuation:=Default(TBookSaveContinuation);
    ClearBookSaveContinuation(Settings.SettingsFileName,Token);
  end;
end;

procedure TfrmMain.DownloadBooks;
var
  BookIDList: TBookIdList;
  Tree: TBookTree;
begin
  GetActiveTree(Tree);

  if CurrentBookOnly then
    AddCurrentToList(Tree, BookIDList)
  else
    FillBookIdList(Tree, BookIDList);
  unit_ExportToDevice.DownloadBooks(BookIDList);
end;

procedure TfrmMain.ReadBookExecute(Sender: TObject);
var
  Data: PBookRecord;
begin
  Data := SelectedBookForFileAction;
  if Assigned(Data) then
  begin
    FCurrentBookOnly := True;
    try
      OnReadBookHandler(Data^);
    finally
      FCurrentBookOnly := False;
    end;
  end;
end;

procedure TfrmMain.OnReadBookHandler;
begin
  ReadPreparedBook(BookRecord, False, True);
end;

function TfrmMain.SelectedBookForFileAction: PBookRecord;
var Tree: TBookTree; Node: PVirtualNode;
begin
  Result := nil;
  if not Assigned(FCollection) or FStartupLoading or FBookListLoading or (ActiveView = DownloadView) then Exit;
  GetActiveTree(Tree);
  if not Assigned(Tree) then Exit;
  Node := Tree.GetFirstSelected;
  if not Assigned(Node) or Tree.IsEffectivelyFiltered[Node] then Exit;
  Result := Tree.GetNodeData(Node);
  if Assigned(Result) and (Result^.NodeType <> ntBookInfo) then Result := nil;
end;

procedure TfrmMain.ReadBuiltinExecute(Sender: TObject);
var Data: PBookRecord; Book: TBookRecord;
begin
  Data := SelectedBookForFileAction;
  if not Assigned(Data) then Exit;
  Book := Data^;
  FCurrentBookOnly := True;
  try ReadPreparedBook(Book, True); finally FCurrentBookOnly := False; end;
end;

procedure TfrmMain.ReadExternalExecute(Sender: TObject);
var Data: PBookRecord;
begin
  Data:=SelectedBookForFileAction;
  if Assigned(Data) then ReadPreparedBook(Data^,False);
end;

procedure TfrmMain.OpenArchiveUpdate(Sender: TObject);
var Tree: TBookTree; Book: PBookRecord;
begin
  TAction(Sender).Enabled := False; GetActiveTree(Tree);
  if not Assigned(Tree) then Exit;
  Book := Tree.GetNodeData(Tree.GetFirstSelected);
  if Assigned(Book) and (Book^.NodeType = ntBookInfo) and CatalogBookAvailable(Book^, False) then
    TAction(Sender).Enabled := IsReaderArchive(Book^.FileName+Book^.FileExt);
end;

procedure TfrmMain.OpenArchiveExecute(Sender: TObject);
var Tree: TBookTree; Data: PBookRecord; Book: TBookRecord;
begin
  GetActiveTree(Tree); if not Assigned(Tree) then Exit;
  Data := Tree.GetNodeData(Tree.GetFirstSelected);
  if not Assigned(Data) or (Data^.NodeType <> ntBookInfo) then Exit;
  if not CatalogBookAvailable(Data^) then Exit;
  Book := ResolveReaderBook(FSystemData.GetCollection(Data^.BookKey.DatabaseID),Data^);
  PrepareReaderFileInBackground(Self,Book,True,
    procedure(WorkFile: string)
    begin
      WorkFile := ExistingBookCacheFile(WorkFile); PinReaderCacheFile(WorkFile);
      OpenInArchiveManager(WorkFile);
    end,True);
end;

procedure TfrmMain.BookLocationUpdate(Sender: TObject);
var Data: PBookRecord;
begin
  Data:=SelectedBookForFileAction;
  TAction(Sender).Enabled:=Assigned(Data) and CatalogBookAvailable(Data^, False);
end;

procedure TfrmMain.EditBookMetadataUpdate(Sender: TObject);
var Data: PBookRecord;
begin
  Data:=SelectedBookForFileAction;
  acEditBookMetadata.Enabled:=Assigned(Data) and (Data^.BookKey.BookID>0) and
    (Data^.BookKey.DatabaseID>0);
end;

procedure TfrmMain.BookLocationExecute(Sender: TObject);
var Tree: TBookTree; Data: PBookRecord;
begin
  GetActiveTree(Tree); if not Assigned(Tree) then Exit; Data:=Tree.GetNodeData(Tree.GetFirstSelected);
  if Assigned(Data) and (Data^.NodeType=ntBookInfo) and CatalogBookAvailable(Data^) then ShowBookLocation(Self,Data^);
end;

procedure TfrmMain.ChooseReaderExecute(Sender: TObject);
var Tree: TBookTree; Data: PBookRecord;
begin
  GetActiveTree(Tree); if not Assigned(Tree) then Exit; Data:=Tree.GetNodeData(Tree.GetFirstSelected);
  if Assigned(Data) and (Data^.NodeType=ntBookInfo) then ReadPreparedBook(Data^,False,True,True);
end;

procedure TfrmMain.BrowseAllReaderNotes(Sender: TObject);
begin ShowCatalogueReaderNotes(''); end;

procedure TfrmMain.ShowCatalogueReaderNotes(const Notice: string);
var Dialog: TReaderSavedDialog; SettingsFile: string;
begin
  SettingsFile:=ResolveReaderSettingsFile(Settings.DataDir);
  Dialog:=TReaderSavedDialog.CreateProfile(Self,SettingsFile,TryOpenReaderNote,
    function(const Notes: TArray<TReaderAnnotation>; out Unchecked: Integer): TArray<TReaderNoteCleanupEntry>
    begin Result:=ReviewMissingCatalogueNotes(FSystemData,SettingsFile,Notes,Unchecked); end);
  try
    if Notice<>'' then Dialog.ShowNotice(Notice);
    Dialog.ShowModal;
  finally Dialog.Free; RefreshNotesSearch; end;
end;

procedure TfrmMain.RefreshNotesSearch;
var Criteria: TBookSearchCriteria;
begin
  if not Assigned(FCollection) or not FHasAppliedSearch or not FSearchCriteria.NotesOnly then Exit;
  Criteria:=FSearchCriteria;
  Criteria.NoteBookIDs:=ReaderNoteBookIDs(FSystemData,ResolveReaderSettingsFile(Settings.DataDir),FCollection.CollectionID);
  FSearchCriteria:=Criteria; Exclude(FLoadedBookViews,SearchView);
  if ActiveView=SearchView then ApplySearchCriteria(Criteria);
end;

procedure TfrmMain.OpenReaderNote(const Note: TReaderAnnotation);
var Notice: string;
begin
  Notice:=TryOpenReaderNote(Note);
  if Notice<>'' then ShowCatalogueReaderNotes(Notice);
end;

function TfrmMain.TryOpenReaderNote(const Note: TReaderAnnotation): string;
var Book: TBookRecord; Ini: TMemIniFile; SettingsFile: string; Preferred: Integer;
begin
  Result:='';
  try
    Preferred:=-1; if Assigned(FCollection) then Preferred:=FCollection.CollectionID;
    SettingsFile:=ResolveReaderSettingsFile(Settings.DataDir);
    if not FindReaderNoteBook(FSystemData,SettingsFile,Note,Preferred,Book) then
      Exit('Книга этой записи не найдена в подключённых коллекциях. Запись сохранена.');
    if not Assigned(FCollection) or not CatalogBookAvailable(Book,False) then
      Exit('Откройте коллекцию, чтобы перейти к книге. Запись сохранена.');
    Ini:=TMemIniFile.Create(SettingsFile,TEncoding.UTF8);
    try
      Ini.WriteInteger('Book.'+Note.BookID,'Position',Note.Position); SaveMemIniFileAtomically(Ini);
    finally Ini.Free; end;
    ReadPreparedBook(Book,True,False,False,'',False,True);
  except on E: Exception do
    begin
      LogDiagnosticError('open-catalogue-reader-note',E);
      Result:='Не удалось открыть книгу. Запись сохранена.';
    end;
  end;
end;

procedure TfrmMain.SavePendingCatalogueReader(Persist: Boolean);
var Ini: TMemIniFile;
begin
  Ini:=TMemIniFile.Create(Settings.SettingsFileName,TEncoding.UTF8);
  try
    if Persist then Ini.WriteString('ReaderSession','PendingCatalogueRequest',FPendingReaderSession.RequestFile)
    else Ini.DeleteKey('ReaderSession','PendingCatalogueRequest');
    SaveMemIniFileAtomically(Ini); FPendingReaderSaved:=Persist;
  finally Ini.Free; end;
end;

procedure TfrmMain.OpenCatalogueReader(const Resolved, Snapshot: TBookRecord;
  const LibraryNamespace: string; RequirePersonal: Boolean; const InitialSearch, HistoryOverride: string);
var Request: TReaderSessionRequest; Next, ReaderBook: TBookRecord; Volume: TReaderCatalogueVolume;
  History: string; Recent: TArray<TReaderCatalogueRecent>;
begin
  Volume:=Default(TReaderCatalogueVolume);
  if (Snapshot.BookKey.BookID>0) and (Snapshot.SeriesID>0) and (Snapshot.SeqNumber>0) then
    try
      if FSystemData.GetCollection(Snapshot.BookKey.DatabaseID).FindNextSeriesBook(
        Snapshot.BookKey,Snapshot.SeriesID,Next) then
      begin
        Volume.Book.Key:=Next.BookKey;
        Volume.Book.Identity:=ReaderNoteIdentity(ReaderHistoryName(Next,''));
        Volume.Book.Caption:=Copy(IntToStr(Next.SeqNumber)+'. '+Next.Title,1,240);
        Volume.SeriesID:=Next.SeriesID;
        Volume.Sequence:=Next.SeqNumber;
      end;
    except on E: Exception do LogDiagnosticError('catalogue-next-volume',E); end;
  RegisterReaderNoteBook(ResolveReaderSettingsFile(Settings.DataDir),Snapshot,LibraryNamespace);
  ReaderBook:=Resolved;
  if Snapshot.BookKey.BookID>0 then
    try
      ReaderBook.ExportCatalogueMetadata:=BookSaveCatalogueData(Snapshot,
        FSystemData.GetCollection(Snapshot.BookKey.DatabaseID));
    except on E: Exception do LogDiagnosticError('catalogue-reader-export-metadata',E); end;
  History:=HistoryOverride;
  if History='' then History:=ReaderHistoryName(Snapshot,LibraryNamespace);
  if Snapshot.BookKey.BookID>0 then Recent:=CatalogueRecentBooks(Snapshot.BookKey);
  Request:=CreateReaderSession(TPath.Combine(Settings.DataDir,'ReaderSessions'),ReaderBook,
    History,ResolveReaderSettingsFile(Settings.DataDir),RequirePersonal,'','',Recent,@Volume,InitialSearch);
  try
    if ComponentNeedsRepair(Settings.AppPath,'HomeLibReader') then
    begin
      if FPendingReaderSaved then SavePendingCatalogueReader(False);
      RemoveReaderSessionFiles(FPendingReaderSession);
      FPendingReaderSession:=Request; RequestOptionalComponent('HomeLibReader');
    end
    else RunCatalogueReader(Request,Snapshot,LibraryNamespace);
  except
    if FPendingReaderSession.ID=Request.ID then
      FPendingReaderSession:=Default(TReaderSessionRequest);
    RemoveReaderSessionFiles(Request); raise;
  end;
end;

procedure TfrmMain.ResumePendingCatalogueReader;
var Ini: TMemIniFile; FileName, Namespace: string; Request: TReaderSessionRequest;
  Snapshot: TBookRecord; Note: TReaderAnnotation; Collection: IBookCollection;
begin
  if FStartupLoading or (csDestroying in ComponentState) or Application.Terminated then Exit;
  Ini:=TMemIniFile.Create(Settings.SettingsFileName,TEncoding.UTF8);
  try
    FileName:=Ini.ReadString('ReaderSession','PendingCatalogueRequest','');
    if FileName='' then Exit;
    Ini.DeleteKey('ReaderSession','PendingCatalogueRequest'); SaveMemIniFileAtomically(Ini);
  finally Ini.Free; end;
  Request:=Default(TReaderSessionRequest);
  try
    Request:=LoadReaderSession(FileName);
    if (TFile.GetLastWriteTimeUtc(UpdateIOPath(FileName))<TTimeZone.Local.ToUniversalTime(Now)-7) or
      ComponentNeedsRepair(Settings.AppPath,'HomeLibReader') then
    begin RemoveReaderSessionFiles(Request); Exit; end;
    Snapshot:=Default(TBookRecord); Namespace:=''; Note:=Default(TReaderAnnotation);
    Note.BookID:=ReaderNoteIdentity(Request.HistoryIdentity); Note.BookTitle:=Request.Book.Title;
    if FindReaderNoteBook(FSystemData,Request.SettingsFile,Note,Request.Book.BookKey.DatabaseID,Snapshot) then
    begin
      Collection:=FSystemData.GetCollection(Snapshot.BookKey.DatabaseID);
      Namespace:=VarToStr(Collection.GetProperty(PROP_SOURCE_LIBRARY));
    end;
    RunCatalogueReader(Request,Snapshot,Namespace);
  except
    on E: Exception do
    begin
      RemoveReaderSessionFiles(Request); LogDiagnosticError('catalogue-reader-resume',E);
      StatusMessage:='Не удалось открыть отложенную книгу: '+E.Message;
    end;
  end;
end;

function TfrmMain.BookLastOpened(Book: PBookRecord): TDateTime;
var Ini: TMemIniFile; Lines: TStringList; Value, Key: string; Sep: Integer;
begin
  Result:=0;
  if not Assigned(Book) or (Book^.BookKey.BookID<=0) then Exit;
  if not Assigned(FOpenedBooks) then
  begin
    FOpenedBooks:=TDictionary<string, string>.Create;
    try
      Ini:=TMemIniFile.Create(Settings.DataPath+'last-opened.ini',TEncoding.UTF8);
      try
        Lines:=TStringList.Create;
        try
          Ini.ReadSectionValues('Books',Lines);
          for var I:=0 to Lines.Count-1 do
            FOpenedBooks.AddOrSetValue(Lines.Names[I],Lines.ValueFromIndex[I]);
        finally Lines.Free; end;
      finally Ini.Free; end;
    except on E: Exception do LogDiagnosticError('catalogue-open-history-read',E); end;
  end;
  Key:=IntToStr(Book^.BookKey.DatabaseID)+':'+IntToStr(Book^.BookKey.BookID);
  if not FOpenedBooks.TryGetValue(Key,Value) then Exit;
  Sep:=Pos('|',Value);
  if (Sep>0) and (Copy(Value,Sep+1)=ReaderNoteIdentity(ReaderHistoryName(Book^,''))) then
    if not TryISO8601ToDate(Copy(Value,1,Sep-1),Result,False) then Result:=0;
end;

procedure TfrmMain.RememberBookOpened(const Book: TBookRecord);
var Ini: TMemIniFile; Lock: TFileMutex; FileName, Key, Value: string; Tree: TBookTree;
begin
  if Application.Terminated or (csDestroying in ComponentState) or (Book.BookKey.BookID<=0) then Exit;
  Key:=IntToStr(Book.BookKey.DatabaseID)+':'+IntToStr(Book.BookKey.BookID);
  Value:=DateToISO8601(Now,False)+'|'+ReaderNoteIdentity(ReaderHistoryName(Book,''));
  FileName:=Settings.DataPath+'last-opened.ini';
  try
    Lock:=TFileMutex.Create(FileName);
    try
      for var Attempt:=1 to 10 do
      begin
        if Lock.TryAcquire then Break;
        Sleep(10);
      end;
      if not Lock.Acquired then raise Exception.Create('Файл истории открытия книг занят.');
      Ini:=TMemIniFile.Create(FileName,TEncoding.UTF8);
      try
        Ini.WriteString('Books',Key,Value);
        SaveMemIniFileAtomically(Ini);
      finally Ini.Free; end;
    finally Lock.Free; end;
    if Assigned(FOpenedBooks) then FOpenedBooks.AddOrSetValue(Key,Value);
    GetActiveTree(Tree);
    if Assigned(Tree) then Tree.Invalidate;
  except on E: Exception do LogDiagnosticError('catalogue-open-history-write',E); end;
end;

function TfrmMain.TryResolveCatalogueRecent(const Item: TReaderCatalogueRecent;
  out Book: TBookRecord; out CollectionName: string): Boolean;
var Info: TCollectionInfo; Collection: IBookCollection;
begin
  Result:=False; Book:=Default(TBookRecord); CollectionName:='';
  try
    Info:=FSystemData.GetCollectionInfo(Item.Key.DatabaseID);
    if not FileExists(UpdateIOPath(Info.DBFileName)) then Exit;
    Collection:=FSystemData.GetCollection(Item.Key.DatabaseID);
    Collection.GetBookRecord(Item.Key,Book,False);
    Result:=Book.BookKey.IsSameAs(Item.Key) and
      (ReaderNoteIdentity(ReaderHistoryName(Book,''))=Item.Identity);
    if Result then CollectionName:=Info.DisplayName;
  except
    on E: EOutOfMemory do raise;
    on E: EAccessViolation do raise;
    on E: Exception do Result:=False; // Detached catalogue or a removed row.
  end;
end;

function TfrmMain.CatalogueRecentBooks(const Current: TBookKey): TArray<TReaderCatalogueRecent>;
type TOpening = TPair<TDateTime,TReaderCatalogueRecent>;
var Ini: TMemIniFile; Lines: TStringList; Openings: TList<TOpening>; Item: TReaderCatalogueRecent;
  Key, Value, CollectionName, Title: string; Separator, Count: Integer;
  Titles, CollectionNames: array[0..READER_CATALOGUE_RECENT_LIMIT-1] of string;
  Opened: TDateTime; Book: TBookRecord;
begin
  Result:=nil;
  try
    Ini:=TMemIniFile.Create(Settings.DataPath+'last-opened.ini',TEncoding.UTF8);
    try
      Lines:=TStringList.Create;
      try
        Ini.ReadSectionValues('Books',Lines);
        Openings:=TList<TOpening>.Create;
        try
          for var I:=0 to Lines.Count-1 do
          begin
            Key:=Lines.Names[I]; Separator:=Pos(':',Key);
            if (Separator=0) or not TryStrToInt(Copy(Key,1,Separator-1),Item.Key.DatabaseID) or
              not TryStrToInt(Copy(Key,Separator+1),Item.Key.BookID) or (Item.Key.DatabaseID<0) or
              (Item.Key.BookID<=0) or Item.Key.IsSameAs(Current) then Continue;
            Value:=Lines.ValueFromIndex[I]; Separator:=Pos('|',Value);
            if (Separator=0) or (Length(Value)-Separator<>40) or
              not TryISO8601ToDate(Copy(Value,1,Separator-1),Opened,True) then Continue;
            Item.Identity:=Copy(Value,Separator+1);
            Openings.Add(TOpening.Create(Opened,Item));
          end;
          Openings.Sort(TComparer<TOpening>.Construct(
            function(const Left, Right: TOpening): Integer
            begin
              Result:=CompareDateTime(Right.Key,Left.Key);
              if Result=0 then Result:=CompareStr(Left.Value.Identity,Right.Value.Identity);
            end));
          SetLength(Result,READER_CATALOGUE_RECENT_LIMIT); Count:=0;
          for var Opening in Openings do
          begin
            Item:=Opening.Value;
            if not TryResolveCatalogueRecent(Item,Book,CollectionName) then Continue;
            Title:=Book.Title.Trim;
            if Title='' then Title:=Book.FileName;
            if Title='' then Continue;
            Item.Caption:=Copy(Title,1,175);
            Titles[Count]:=Item.Caption;
            CollectionNames[Count]:=Copy(CollectionName,1,62);
            Result[Count]:=Item; Inc(Count);
            if Count=Length(Result) then Break;
          end;
          SetLength(Result,Count);
          for var I:=0 to Count-1 do
            for var J:=0 to Count-1 do
              if (I<>J) and SameText(Titles[I],Titles[J]) then
              begin
                if CollectionNames[I]<>'' then
                  Result[I].Caption:=Titles[I]+' — '+CollectionNames[I];
                Break;
              end;
        finally Openings.Free; end;
      finally Lines.Free; end;
    finally Ini.Free; end;
  except
    on E: Exception do
    begin Result:=nil; LogDiagnosticError('catalogue-recent-books',E); end;
  end;
end;

procedure TfrmMain.OpenCatalogueRecent(const Item: TReaderCatalogueRecent);
var Book: TBookRecord; CollectionName: string;
begin
  if not Assigned(FCollection) or not TryResolveCatalogueRecent(Item,Book,CollectionName) then
  begin MHLShowInfo('Книга больше не найдена в подключённых коллекциях.'); Exit; end;
  ReadPreparedBook(Book,True,False,False,'',False,True);
end;

procedure TfrmMain.OpenCatalogueNextVolume(const Current: TBookRecord; const Volume: TReaderCatalogueVolume);
var Next: TBookRecord;
begin
  try
    if Assigned(FCollection) and (Current.BookKey.BookID>0) and
      FSystemData.GetCollection(Current.BookKey.DatabaseID).FindNextSeriesBook(Current.BookKey,Volume.SeriesID,Next) and
      Next.BookKey.IsSameAs(Volume.Book.Key) and (Next.SeqNumber=Volume.Sequence) and
      (ReaderNoteIdentity(ReaderHistoryName(Next,''))=Volume.Book.Identity) then
    begin
      ReadPreparedBook(Next,True,False,False,'',False,True);
      Exit;
    end;
    MHLShowInfo('Состав серии изменился. Откройте нужный том в каталоге.');
  except
    on E: Exception do
    begin
      LogDiagnosticError('catalogue-next-volume-open',E);
      MHLShowInfo('Не удалось открыть следующий том: '+E.Message);
    end;
  end;
end;

procedure TfrmMain.RunCatalogueReader(const Request: TReaderSessionRequest; const Snapshot: TBookRecord;
  const LibraryNamespace: string);
var Expected: TBookRecord; ReaderCollection: IBookCollection; Namespace: string;
  ReaderKey: TBookKey; Personal, Remembered: Boolean;
begin
  Expected:=Snapshot; Namespace:=LibraryNamespace; ReaderKey:=Expected.BookKey;
  Personal:=Request.RequirePersonalProgress; ReaderCollection:=nil; Remembered:=False;
  if Expected.BookKey.BookID>0 then
    try ReaderCollection:=FSystemData.GetCollection(Expected.BookKey.DatabaseID); except end;
  LaunchReaderSession(Self,TPath.Combine(Settings.AppPath,InstalledComponentFileName(Settings.AppPath,'HomeLibReader')),
    TPath.Combine(Settings.DataDir,'ReaderProfile'),Request,
    procedure(Reply: TReaderSessionReply)
    var Changed: TBookRecord; Outcome: TReaderPersonalWriteResult;
      GroupNode: PVirtualNode; GroupData: PBookRecord;
    begin
      if Application.Terminated or (csDestroying in ComponentState) then Exit;
      if Remembered and (ReaderKey.BookID>0) then
      begin
        FController.SetBookOpen(ReaderKey,False);
        UpdateNodes(ReaderKey,nil);
      end;
      if Reply.HasProgress and (Expected.BookKey.BookID>0) then
      begin
        if not Remembered then RememberBookOpened(Expected);
        Changed:=Expected; Changed.Progress:=Reply.Progress;
        Outcome:=TryStoreReaderBookPersonal(ReaderCollection,FSystemData,Changed,[bpfProgress],Personal);
        if Outcome=rpwCatalog then
          UpdateNodes(ReaderKey,
            procedure(BookData: PBookRecord)
            begin
              if Assigned(BookData) and ReaderBookMatchesExpectedIdentity(Expected.LibID,
                ReaderBookPhysicalIdentity(Expected),BookData^,Namespace) then BookData^.Progress:=Reply.Progress;
            end)
        else if Outcome=rpwPersonal then
        begin
          GroupNode:=tvBooksF.GetFirst;
          while Assigned(GroupNode) do
          begin
            GroupData:=tvBooksF.GetNodeData(GroupNode);
            if Assigned(GroupData) and GroupData^.BookKey.IsSameAs(ReaderKey) and
              ReaderBookMatchesExpectedIdentity(Expected.LibID,ReaderBookPhysicalIdentity(Expected),GroupData^,Namespace) then
            begin
              GroupData^.Progress:=Reply.Progress; tvBooksF.InvalidateNode(GroupNode);
              if Assigned(FBookPreviews[tvBooksF.Tag]) then
                FBookPreviews[tvBooksF.Tag].UpdateReadingProgress(GroupData^);
            end;
            GroupNode:=tvBooksF.GetNext(GroupNode);
          end;
          StatusMessage:='Позиция и личный прогресс сохранены. Каталог книги не обновлён.';
        end
        else StatusMessage:='Позиция сохранена в читалке. Карточка книги недоступна; прогресс каталога не обновлён.';
      end;
      if Reply.State='failed' then
      begin StatusMessage:='Читалка: '+Reply.ErrorText; Exit; end;
      if Reply.RequestedCatalogueRecent>0 then
        OpenCatalogueRecent(Request.CatalogueRecent[Reply.RequestedCatalogueRecent-1])
      else if Reply.RequestedNextVolume then OpenCatalogueNextVolume(Expected,Request.NextVolume)
      else if Reply.RequestedNote.ID<>'' then OpenReaderNote(Reply.RequestedNote)
      else RefreshNotesSearch;
    end,
    procedure
    begin
      if Application.Terminated or (csDestroying in ComponentState) then Exit;
      RememberBookOpened(Expected);
      Remembered:=True;
      if ReaderKey.BookID>0 then
      begin
        FController.SetBookOpen(ReaderKey,True);
        UpdateNodes(ReaderKey,nil);
      end;
    end);
end;

function TfrmMain.CanRelinkMissingBook(const Book: TBookRecord; const Collection: IBookCollection): Boolean;
begin
  Result := Assigned(Collection) and (Book.BookKey.BookID > 0) and Book.IsLinkedSource and
    IsLocalBookID(Book.LibID) and isLocalCollection(Collection.CollectionCode) and
    not FileExists(Book.GetBookFileName) and not IsPackedCollectionCatalog(Collection.GetProperty(PROP_DATAFILE));
end;

function TfrmMain.PickRelinkedBook(Owner: TWinControl; const Collection: IBookCollection;
  var Book: TBookRecord): Boolean;
var Dialog: TFileOpenDialog; LastFolder, OldFileName: string; Updated: TBookRecord;
begin
  Result := False;
  if CompressionBlocksCatalogChange then Exit;
  OldFileName := Book.GetBookFileName;
  LastFolder := ExtractFilePath(OldFileName);
  Dialog := TFileOpenDialog.Create(Owner);
  try
    Dialog.Title := 'Укажите новое расположение исходного файла';
    if DirectoryExists(LastFolder) then Dialog.DefaultFolder := LastFolder;
    Dialog.FileName := ExtractFileName(OldFileName);
    Dialog.Options := [fdoFileMustExist, fdoPathMustExist, fdoNoChangeDir, fdoForceFileSystem];
    if not Dialog.Execute(Owner.Handle) then Exit;
    try
      FSystemData.RelinkLocalBookSource(Book, Dialog.FileName);
      Collection.GetBookRecord(Book.BookKey, Updated, False);
      Book := Updated;
      Result := True;
      StatusMessage := 'Путь к исходному файлу обновлён.';
    except
      on E: Exception do MHLShowWarning(E.Message);
    end;
  finally
    Dialog.Free;
  end;
end;

function TfrmMain.ConfirmMissingBookRelink(const FileName: string): Boolean;
var Dialog: TTaskDialog; Button: TTaskDialogButtonItem;
begin
  Dialog := TTaskDialog.Create(Self);
  try
    Dialog.Caption := Application.Title;
    Dialog.Title := 'Файл книги не найден';
    Dialog.Text := FileName + sLineBreak + sLineBreak +
      'Если файл переименовали или переместили, выберите его по новому пути.';
    Dialog.MainIcon := tdiWarning;
    Dialog.Flags := [tfAllowDialogCancellation];
    Dialog.CommonButtons := [];
    Button := TTaskDialogButtonItem(Dialog.Buttons.Add);
    Button.Caption := 'Указать новый путь…'; Button.ModalResult := mrOk;
    Button := TTaskDialogButtonItem(Dialog.Buttons.Add);
    Button.Caption := 'Отмена'; Button.ModalResult := mrCancel; Button.Default := True;
    Result := Dialog.Execute(Handle) and (Dialog.ModalResult = mrOk);
  finally
    Dialog.Free;
  end;
end;

procedure TfrmMain.RefreshRelinkedBook(const Before, After: TBookRecord);
var Tree: TBookTree;
begin
  NotifyFavoriteCatalogChanged([After.BookKey.DatabaseID]);
  if Before.GetBookFormat in [bfFb2Archive, bfRawArchive] then
  begin
    InitCollection;
    Exit;
  end;
  UpdateNodes(After.BookKey,
    procedure(Data: PBookRecord)
    begin
      if (Data^.LibID <> Before.LibID) or not SameText(Data^.GetBookFileName, Before.GetBookFileName) then Exit;
      Data^.Folder := After.Folder;
      Data^.FileName := After.FileName;
      Data^.FileExt := After.FileExt;
      Data^.Size := After.Size;
      Include(Data^.BookProps, bpIsLocal);
    end);
  GetActiveTree(Tree);
  if Assigned(Tree) then RefreshBookInfo(Tree);
end;

procedure TfrmMain.ReadPreparedBook(const BookRecord: TBookRecord; UseBuiltin, ChooseReader, ForceChoice: Boolean;
  const ReaderPathOverride: string; KeepKindlePreparation, FromNotes: Boolean; const InitialSearch: string);
var
  BookFileName: string;
  BookFormat: TBookFormat;
  CollectionInfo: TCollectionInfo;
  ReaderBook: TBookRecord;
  ReaderCollection: IBookCollection;
  ReaderKey: TBookKey;
  Snapshot, Before: TBookRecord;
  KindleReader: TReaderDesc;
  PrepareKindle, RequirePersonalProgress: Boolean;
  ReaderNamespace: string;
  ReaderDownloads: TBookIdList;
begin
  if not CatalogBookAvailable(BookRecord) then Exit;
  Assert(Assigned(FCollection));

  Assert(BookRecord.nodeType = ntBookInfo);

  // Automatic opening already has a global reader choice. Preparing a second
  // unconverted copy just to rediscover it defeats warm-cache hits.
  if ChooseReader and not ForceChoice then
  begin UseBuiltin:=Settings.UseBuiltinReaderByDefault; ChooseReader:=False; end;

  Snapshot := BookRecord; RequirePersonalProgress := (ActiveView = FavoritesView) and not FromNotes;
  ReaderCollection := FSystemData.GetCollection(Snapshot.BookKey.DatabaseID);
  ReaderBook := ResolveReaderBook(ReaderCollection, Snapshot);
  if CanRelinkMissingBook(Snapshot, ReaderCollection) and not FileExists(ReaderBook.GetBookFileName) then
  begin
    Before := Snapshot;
    if not ConfirmMissingBookRelink(Before.GetBookFileName) or
      not PickRelinkedBook(Self, ReaderCollection, Snapshot) then Exit;
    RefreshRelinkedBook(Before, Snapshot);
    ReaderCollection := FSystemData.GetCollection(Snapshot.BookKey.DatabaseID);
    ReaderBook := ResolveReaderBook(ReaderCollection, Snapshot);
  end;
  KindleReader := Settings.Readers.Find(Snapshot.FileExt);
  PrepareKindle := KeepKindlePreparation or UseBuiltin or ChooseReader or (Assigned(KindleReader) and
    SameText(ExtractFileName(KindleReader.Path),'SumatraPDF.exe'));
  ReaderNamespace := ''; try ReaderNamespace := VarToStr(ReaderCollection.GetProperty(PROP_SOURCE_LIBRARY)); except end;
  ReaderKey := Snapshot.BookKey;
  BookFileName := ReaderBook.GetBookFileName;
  BookFormat := ReaderBook.GetBookFormat;

  // Download remote FB2 before reading its bytes for reader compatibility.
  if (BookFormat in [bfFb2, bfFb2Archive]) and
    not (bpIsLocal in ReaderBook.BookProps) then
  begin
    CollectionInfo := FSystemData.GetCollectionInfo(Snapshot.BookKey.DatabaseID);
    if isOnlineCollection(CollectionInfo.CollectionType) then
    begin
      SetLength(ReaderDownloads,1); ReaderDownloads[0]:=Default(TBookIdStruct);
      ReaderDownloads[0].BookKey:=Snapshot.BookKey; ReaderDownloads[0].HasExpectedIdentity:=True;
      ReaderDownloads[0].ExpectedLibID:=Snapshot.LibID;
      ReaderDownloads[0].ExpectedPhysicalIdentity:=ReaderBookPhysicalIdentity(Snapshot);
      unit_ExportToDevice.DownloadBooks(ReaderDownloads);
      if not FileExists(BookFileName) then
        Exit; // The download already reported its failure or was cancelled.
    end;
  end;

  if UseBuiltin then
  begin
    OpenCatalogueReader(ReaderBook,Snapshot,ReaderNamespace,RequirePersonalProgress,InitialSearch);
    Exit;
  end;

  PrepareReaderFileInBackground(Self, ReaderBook, UseBuiltin or ChooseReader,
    procedure(WorkFile: string)
    var ChosenBuiltin, RewriteFB2: Boolean; ExternalPath, MissingComponent, ConfiguredPath: string;
      ExternalReader: TReaderDesc;
    begin
      try
        if WorkFile = '' then Exit;
        WorkFile := ExistingBookCacheFile(WorkFile);
        PinReaderCacheFile(WorkFile);

        ChosenBuiltin:=UseBuiltin; ExternalPath:=ReaderPathOverride;
        if ChooseReader and not ChooseBookReader(Self,WorkFile,Snapshot.FileExt,ChosenBuiltin,ExternalPath,ForceChoice,
          procedure(ID: string) begin RequestOptionalComponent(ID); end) then Exit;
        if ChooseReader and not ChosenBuiltin then
        begin
          // The first preparation preserves originals for the reader choice.
          // Apply the external reader's WebP compatibility policy afterwards.
          ReadPreparedBook(Snapshot,False,False,False,ExternalPath,PrepareKindle);
          Exit;
        end;
        if not ChosenBuiltin then
        begin
          ConfiguredPath:=ExternalPath;
          if ConfiguredPath='' then
          begin
            ExternalReader:=Settings.Readers.Find(ExtractFileExt(WorkFile));
            if Assigned(ExternalReader) then ConfiguredPath:=ExternalReader.Path;
          end;
          MissingComponent:=MissingExternalReaderComponent(Settings.AppPath,ConfiguredPath);
          if MissingComponent<>'' then
          begin
            RequestOptionalComponent(MissingComponent,
              Format('Для внешнего открытия %s выбрана программа %s. '+
                'Чтобы открыть книгу в другой программе, используйте «Выбрать читалку…» в меню книги. '+
                'Постоянный выбор можно изменить в разделе «Настройки → Типы файлов».',
                [UpperCase(ExtractFileExt(WorkFile).TrimLeft(['.'])),MissingComponent]));
            Exit;
          end;
        end;
        RewriteFB2:=not ChosenBuiltin and Settings.OverwriteFB2Info and (BookFormat=bfFb2) and
          SameText(ExtractFileExt(WorkFile),'.fb2');
        if ChosenBuiltin then
          OpenCatalogueReader(ReaderBook,Snapshot,ReaderNamespace,RequirePersonalProgress)
        else if ExternalPath<>'' then
          PrepareExternalReaderFileInBackground(Self,ReaderBook,WorkFile,ReaderNamespace,
            procedure(NamedFile: string)
            begin
              if RewriteFB2 and not WriteFb2InfoToFile(Snapshot,NamedFile) then
                raise Exception.Create('Не удалось обновить сведения FB2 в копии для читалки. Оригинал книги не изменён.');
              if SimpleShellExecute(Handle,ExternalPath,NamedFile)<=32 then
                raise Exception.Create('Не удалось открыть читалку: '+ExternalPath);
              RememberBookOpened(Snapshot);
              RecordComponentToolUse(ExternalPath);
            end,RewriteFB2)
        else
          PrepareExternalReaderFileInBackground(Self,ReaderBook,WorkFile,ReaderNamespace,
            procedure(NamedFile: string)
            begin
              if RewriteFB2 and not WriteFb2InfoToFile(Snapshot,NamedFile) then
                raise Exception.Create('Не удалось обновить сведения FB2 в копии для читалки. Оригинал книги не изменён.');
              Settings.Readers.RunReader(NamedFile);
              RememberBookOpened(Snapshot);
            end,RewriteFB2);
      finally
        TrimBookCache;
      end;
    end, False, PrepareKindle, UseBuiltin,
    procedure(ID: string) begin RequestOptionalComponent(ID); end);
end;

procedure TfrmMain.SetHideDeletedMode(Value: Boolean; RefreshCurrent: Boolean);
var
  Changed: Boolean;
  SavedCursor: TCursor;
begin
  if FUpdatingDeletedControls then Exit;
  Changed := Settings.HideDeletedBooks <> Value;
  SavedCursor := Screen.Cursor;
  FUpdatingDeletedControls := True;
  try
    if Changed and Assigned(FCollection) and not FInvisible then UpdatePositions;
    Settings.HideDeletedBooks := Value;
    if Assigned(FCollection) then FCollection.SetHideDeleted(Value);
    cbDeleted.Checked := Value;
    acViewHideDeletedBooks.Checked := Value;
    // Only this condition changes; unfinished search text stays in the controls.
    FSearchCriteria.Deleted := Value;
    if FFavoriteSearchPending then FFavoritePendingCriteria.Deleted := Value;
    if not Changed then Exit;
    FSearchDeletionJustRefreshed := False;

    FLoadedBookViews := FLoadedBookViews -
      [AuthorsView, SeriesView, GenresView, PublisherSeriesView, FavoritesView, SearchView];
    FPublisherListLoaded := False;
    InvalidatePublishers;
    FStaleSelectors := FStaleSelectors + [AuthorsView, SeriesView, GenresView];
    if RefreshCurrent and Assigned(FCollection) and not FInvisible then
    begin
      Screen.Cursor := crHourGlass;
      EnsureActiveBookViewLoaded;
      FSearchDeletionJustRefreshed := (ActiveView = SearchView) and
        FHasAppliedSearch and (SearchView in FLoadedBookViews) and not FBookListCancelled;
    end;
  finally
    FUpdatingDeletedControls := False;
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.SearchDeletedClick(Sender: TObject);
begin
  if FUpdatingDeletedControls or FInvisible or not Assigned(FCollection) then Exit;
  SetHideDeletedMode(cbDeleted.Checked);
end;

procedure TfrmMain.HideDeletedBooksExecute(Sender: TObject);
begin
  if not Assigned(FCollection) or FInvisible then Exit;
  SetHideDeletedMode(not Settings.HideDeletedBooks);
end;

procedure TfrmMain.ReloadAppliedSearch;
var
  Criteria: TBookSearchCriteria;
  SelectedKey: TBookKey;
  Data: PBookRecord;
begin
  if not FHasAppliedSearch then
  begin
    tvBooksSR.Clear;
    SetBookListTotals(tvBooksSR, 0, 0);
    ClearLabels(PAGE_SEARCH, True);
    FBookListCancelled := False;
    UpdateSearchEmptyMessage(False);
    Exit;
  end;

  SelectedKey.Clear;
  Data := tvBooksSR.GetNodeData(tvBooksSR.GetFirstSelected);
  if Assigned(Data) and (Data^.nodeType = ntBookInfo) then SelectedKey := Data^.BookKey;
  Criteria := FSearchCriteria;
  if not PrepareFavoriteSearch(Criteria) then
  begin
    FFavoritePendingCriteria := Criteria;
    FFavoritePendingCID := FCollection.CollectionID;
    FFavoriteSearchPending := True;
    tvBooksSR.Clear;
    SetBookListTotals(tvBooksSR, 0, 0);
    StatusMessage := 'Подготовка любимых авторов...';
    UpdateSearchEmptyMessage(False);
    Exit;
  end;
  FillBooksTree(tvBooksSR, nil,
    function: IBookIterator begin Result := FCollection.Search(Criteria, False); end,
    True, True, @SelectedKey);
  UpdateSearchEmptyMessage(FBookListCancelled);
end;

procedure TfrmMain.HideDeletedBooksUpdate(Sender: TObject);
begin
  acViewHideDeletedBooks.Visible := True;
  acViewHideDeletedBooks.Enabled := Assigned(FCollection);
  acViewHideDeletedBooks.Checked := Settings.HideDeletedBooks;
end;

function TfrmMain.GetFilterButton(ToolBars: array of TWinControl; const Filter: string): TToolButton;
var
  RealFilter: string;
  barIndex: Integer;
  bar: TWinControl;
  i: Integer;
begin
  Result := nil;

  if Filter = '' then
    Exit;

  RealFilter := Char.ToUpper(Copy(Filter, 1, 1));

  // Внимание: индекс в TCharHelper отсчитывается с нуля, в отличие от строк Delphi
  if not Char.IsLetter(RealFilter, 0) then
    RealFilter := ALPHA_FILTER_ALL;

  for barIndex := 0 to High(ToolBars) do
  begin
    bar := ToolBars[barIndex];

    for i := 0 to bar.ControlCount - 1 do
    begin
      if (bar.Controls[i] is TToolButton) and ((bar.Controls[i] as TToolButton).Caption = RealFilter) then
      begin
        Result := bar.Controls[i] as TToolButton;
        Exit;
      end;
    end;
  end;

  // Names may start with letters absent from the Russian and Latin toolbars.
  // Keep the saved name for LocateAuthor/LocateSeries, using the full list.
  if RealFilter <> ALPHA_FILTER_ALL then
    Result := GetFilterButton(ToolBars, ALPHA_FILTER_ALL);
  Assert(Assigned(Result));
end;

procedure SyncLetter(Bar: TToolBar; const Selected: string);
begin
  if not Assigned(Bar) then Exit;
  for var I := 0 to Bar.ButtonCount - 1 do
    Bar.Buttons[I].Down := Bar.Buttons[I].Caption = Selected;
end;

function TfrmMain.InternalSetAuthorFilter(Button: TToolButton): string;
begin
  Assert(Assigned(FCollection));
  if Assigned(FLastLetterA) then
    FLastLetterA.Down := False;
  FLastLetterA := Button;
  FLastLetterA.Down := True;
  SyncLetter(FCompactAuthors, Button.Caption);

  Result := Char.ToUpper(Button.Caption);

  FCollection.SetAuthorFilterType(Result);

  FillAuthorTree(tvAuthors, AuthorSelectorIterator, FLastAuthorID);

  if (Result = ALPHA_FILTER_ALL) or (Result = ALPHA_FILTER_NON_ALPHA) then
  begin
    Result := '';
  end
  else
  begin
    Assert(Length(Result) = 1);
  end;
end;

procedure TfrmMain.OnSetAuthorFilter(Sender: TObject);
var
  SavedCursor: TCursor;
  Button: TToolButton;
  AFilter: string;
begin
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    UpdatePositions;

    Assert(Sender is TToolButton);
    Button := Sender as TToolButton;

    AFilter := InternalSetAuthorFilter(Button);

    Assert(Length(AFilter) < 2);
    tmrSearchA.Enabled := False;
    SetTextNoChange(edLocateAuthor, AFilter);
    if AFilter <> '' then
    begin
      edLocateAuthor.SelStart := 1;
      edLocateAuthor.SelLength := 0;
    end;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

function TfrmMain.InternalSetSeriesFilter(Button: TToolButton): string;
begin
  Assert(Assigned(FCollection));
  if Assigned(FLastLetterS) then
    FLastLetterS.Down := False;
  FLastLetterS := Button;
  FLastLetterS.Down := True;
  SyncLetter(FCompactSeries, Button.Caption);

  Result := Char.ToUpper(Button.Caption);

  FCollection.SetSeriesFilterType(Result);

  if Assigned(FStartupData) and Assigned(FStartupData.Series) then
  begin
    FillSeriesTree(tvSeries, FStartupData.Series, FLastSeriesID);
    FStartupData.Series := nil;
  end
  else FillSeriesTree(tvSeries, FCollection.GetSeriesIterator(smFullFilter), FLastSeriesID);

  if (Result = ALPHA_FILTER_ALL) or (Result = ALPHA_FILTER_NON_ALPHA) then
  begin
    Result := '';
  end
  else
  begin
    Assert(Length(Result) = 1);
  end;
end;

procedure TfrmMain.OnSetSerieFilter(Sender: TObject);
var
  SaveCursor: TCursor;
  Button: TToolButton;
  AFilter: string;
begin
  Assert(Assigned(FCollection));
  SaveCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    UpdatePositions;

    Assert(Sender is TToolButton);
    Button := Sender as TToolButton;

    AFilter := InternalSetSeriesFilter(Button);

    Assert(Length(AFilter) < 2);
    tmrSearchS.Enabled := False;
    SetTextNoChange(edLocateSeries, AFilter);
    if AFilter <> '' then
    begin
      edLocateSeries.SelStart := 1;
      edLocateSeries.SelLength := 0;
    end;
  finally
    Screen.Cursor := SaveCursor;
  end;
end;

procedure TfrmMain.TrayIconDblClick(Sender: TObject);
begin
  Visible := not Visible;
  TrayIcon.Visible := not Visible;
end;

procedure TfrmMain.ShowLocalOnlyExecute(Sender: TObject);
var
  SavedCursor: TCursor;
begin
  Assert(Assigned(FCollection));
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    UpdatePositions;

    Settings.ShowLocalOnly := not Settings.ShowLocalOnly;

    FCollection.SetShowLocalOnly(Settings.ShowLocalOnly);
    Include(FStaleSelectors, GenresView);

    FillAuthorTree(tvAuthors, AuthorSelectorIterator, FLastAuthorID);
    FillSeriesTree(tvSeries, FCollection.GetSeriesIterator(smFullFilter), FLastSeriesID);
    FillAllBooksTree;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.ShowLocalOnlyUpdate(Sender: TObject);
begin
  acViewShowLocalOnly.Visible := IsOnline;
  acViewShowLocalOnly.Checked := Settings.ShowLocalOnly;
end;

procedure TfrmMain.ShowBookDelete(Sender: TObject);
begin
  if FBookDeleteCaption='' then
  begin FBookDeleteCaption:=acBookDelete.Caption; FBookDeleteHint:=acBookDelete.Hint; end;
  if ActiveView=FavoritesView then
  begin
    acBookDelete.Caption:='Удалить из исходных коллекций…';
    acBookDelete.Hint:='Проверить действие для каждой исходной коллекции перед удалением.';
  end
  else
  begin acBookDelete.Caption:=FBookDeleteCaption; acBookDelete.Hint:=FBookDeleteHint; end;
  acBookDelete.Visible := (ActiveView=FavoritesView) or (Assigned(FCollection) and (IsLocal or IsOnline));
  acCollectionSyncFiles.Visible := IsPrivate or IsOnline;
end;

procedure TfrmMain.BatchInfoPanels(Beginning: Boolean);
var Panels: TArray<TInfoPanel>; Panel: TInfoPanel;
begin
  Panels := [ipnlAuthors, ipnlSeries, ipnlGenres, ipnlSearch, ipnlFavorites];
  if Assigned(FPublisher) then Panels := Panels + [FPublisher.Info];
  if Assigned(FPublishers) then Panels := Panels + [FPublishers.Info];
  for Panel in Panels do
    if Assigned(Panel) then
      if Beginning then Panel.BeginUpdate else Panel.EndUpdate;
end;

procedure TfrmMain.BookViewResize(Sender: TObject);
begin
  if (csDestroying in ComponentState) or FUpdatingSearchLayout or
    (WindowState=wsMinimized) or not Assigned(FPublisher) then Exit;
  if Settings.ManualInfoPanelHeight > 0 then
    SetInfoPanelHeight(MulDiv(Settings.ManualInfoPanelHeight, ipnlAuthors.Font.PixelsPerInch, 96))
  else SetInfoPanelHeight(ipnlAuthors.Height);
end;

procedure TfrmMain.InfoPanelContentChanged(Sender: TObject);
var Info: TInfoPanel; Desired: Integer;
begin
  if FInSetInfoPanelHeight or (csDestroying in ComponentState) or
    (WindowState=wsMinimized) or not Settings.ShowInfoPanel or
    (Settings.ManualInfoPanelHeight > 0) then Exit;
  Info:=Sender as TInfoPanel;
  if not Info.Showing or not Assigned(Info.Parent) then Exit;
  // Automatic fitting leaves at least half of the view for the book list.
  // Manual splitter movement keeps its independent height behavior.
  Desired:=Max(Info.Constraints.MinHeight,Min(Info.PreferredHeight,Info.Parent.ClientHeight div 2));
  SetInfoPanelHeight(Desired);
end;

procedure TfrmMain.SetInfoPanelHeight(Height: Integer);
var Info: TInfoPanel; Tree: TBookTree; Child: TControl;
  Available, Spacing, I: Integer;
begin
  // Every panel's OnResize calls back in here, so without the guard each
  // assignment below re-enters and changes the panels' bounds while their
  // parent is still inside AlignControls. That leaves the splitter's bottom
  // edge below the info panel's, and since the VCL orders alBottom siblings by
  // that edge, the splitter gets parked at the bottom of the view for good.
  if FInSetInfoPanelHeight then
    Exit;

  FInSetInfoPanelHeight := True;
  try
    Info:=nil; Tree:=nil;
    if pgControl.ActivePage=tsByAuthor then begin Info:=ipnlAuthors; Tree:=tvBooksA; end
    else if pgControl.ActivePage=tsBySerie then begin Info:=ipnlSeries; Tree:=tvBooksS; end
    else if pgControl.ActivePage=tsByGenre then begin Info:=ipnlGenres; Tree:=tvBooksG; end
    else if pgControl.ActivePage=tsSearch then begin Info:=ipnlSearch; Tree:=tvBooksSR; end
    else if pgControl.ActivePage=tsByGroup then begin Info:=ipnlFavorites; Tree:=tvBooksF; end
    else if Assigned(FPublisher) and (pgControl.ActivePage=FPublisher.Tab) then
      begin Info:=FPublisher.Info; Tree:=FPublisher.Books; end
    else if Assigned(FPublishers) and (pgControl.ActivePage=FPublishers.Tab) then
      begin Info:=FPublishers.Info; Tree:=FPublishers.Books; end;
    if Assigned(Info) and Assigned(Info.Parent) and Info.Visible then
    begin
      // Reserve the header, three complete book rows and scrollbar where the
      // available space permits, while respecting the info panel minimum
      // after restoring a small window or dragging the shared info splitter.
      // Use the active view: hidden tabs can still have their old client size.
      Spacing:=MulDiv(GetSystemMetrics(SM_CYHSCROLL)+4,Max(1,Tree.Font.PixelsPerInch),96);
      Available:=Info.Parent.ClientHeight-Tree.Header.Height-3*Tree.DefaultNodeHeight-Spacing;
      if Info.AlignWithMargins then Dec(Available,Info.Margins.Top+Info.Margins.Bottom);
      if Tree.AlignWithMargins then Dec(Available,Tree.Margins.Top+Tree.Margins.Bottom);
      for I:=0 to Info.Parent.ControlCount-1 do
      begin
        Child:=Info.Parent.Controls[I];
        if (Child<>Info) and Child.Visible and (Child.Align in [alTop,alBottom]) then
        begin
          Dec(Available,Child.Height);
          if Child.AlignWithMargins then Dec(Available,Child.Margins.Top+Child.Margins.Bottom);
        end;
      end;
      Height:=Max(Info.Constraints.MinHeight,Min(Height,Available));
    end;
    ipnlAuthors.Height := Height;
    ipnlSeries.Height := Height;
    ipnlGenres.Height := Height;
    ipnlSearch.Height := Height;
    ipnlFavorites.Height := Height;
    if Assigned(FPublisher) then FPublisher.Info.Height := Height;
    if Assigned(FPublishers) then FPublishers.Info.Height := Height;
  finally
    FInSetInfoPanelHeight := False;
  end;
end;

procedure TfrmMain.SetInfoPanelVisible(State: Boolean);
begin
  ipnlAuthors.Visible := State;
  AuthorBookInfoSplitter.Visible := State;

  ipnlSeries.Visible := State;
  SerieBookInfoSplitter.Visible := State;

  ipnlGenres.Visible := State;
  GenreBookInfoSplitter.Visible := State;

  ipnlSearch.Visible := State;
  SearchBookInfoSplitter.Visible := State;

  ipnlFavorites.Visible := State;
  GroupBookInfoSplitter.Visible := State;
  FPublisher.Info.Visible := State;
  FPublishers.Info.Visible := State;
  FPublisher.InfoSplitter.Visible := State;
  FPublishers.InfoSplitter.Visible := State;
  if State then BookViewResize(nil);
end;

procedure TfrmMain.SetShowBookCover(State: Boolean);
begin
  ipnlAuthors.ShowCover := State;
  ipnlSeries.ShowCover := State;
  ipnlGenres.ShowCover := State;
  ipnlSearch.ShowCover := State;
  ipnlFavorites.ShowCover := State;
  FPublisher.Info.ShowCover := State;
  FPublishers.Info.ShowCover := State;
end;

procedure TfrmMain.SetShowBookAnnotation(State: Boolean);
begin
  ipnlAuthors.ShowAnnotation := State;
  ipnlSeries.ShowAnnotation := State;
  ipnlGenres.ShowAnnotation := State;
  ipnlSearch.ShowAnnotation := State;
  ipnlFavorites.ShowAnnotation := State;
  FPublisher.Info.ShowAnnotation := State;
  FPublishers.Info.ShowAnnotation := State;
end;

procedure TfrmMain.SetBookInfoPriority(State: Boolean);
begin
  ipnlAuthors.InfoPriority := State;
  ipnlSeries.InfoPriority := State;
  ipnlGenres.InfoPriority := State;
  ipnlSearch.InfoPriority := State;
  ipnlFavorites.InfoPriority := State;
  FPublisher.Info.InfoPriority := State;
  FPublishers.Info.InfoPriority := State;
end;

procedure TfrmMain.tbClearEdAuthorClick(Sender: TObject);
begin
  SetTextNoChange(edLocateAuthor, '');
  frmMain.ActiveControl := edLocateAuthor;
end;

procedure TfrmMain.tbCollapseClick(Sender: TObject);
var
  Tree: TBookTree;
begin
  GetActiveTree(Tree);
  if Tree.Expanded[Tree.GetFirst] then
    Tree.FullCollapse(nil)
  else
    Tree.FullExpand(nil);
end;

// Fills the info panel from whatever book the tree has focused. Only for the
// view on screen. Covers and annotations are read by the background preview.
procedure TfrmMain.RefreshBookInfo(const Tree: TBookTree);
begin
  if FInvisible or not Assigned(Tree) then
    Exit;

  if (ActiveView <> DownloadView) and (Tree = GetViewTree(ActiveView)) then
    tvBooksTreeChange(Tree, Tree.FocusedNode);
end;

procedure TfrmMain.RefreshActiveBookInfo;
begin
  if ActiveView <> DownloadView then
    RefreshBookInfo(GetViewTree(ActiveView));
end;

// Build only the book list that has actually become visible. Large imported
// collections can contain tens of thousands of books in the default genre, so
// eagerly building the hidden Genres page used to dominate application startup.
procedure TfrmMain.EnsureActiveBookViewLoaded(KeepSearchPreview: Boolean);
var
  View: TView;
  Tree: TBookTree;
  FocusedSearchBook: PBookRecord;
  LangSelector: TComboBox;
  PendingLangIndex: Integer;
  PendingBookID: Integer;
  AlreadyLoaded: Boolean;

  procedure RestoreBookSelection;
  var
    Node: PVirtualNode;
    Data: PBookRecord;
  begin
    if (PendingBookID = 0) or not Assigned(Tree) then Exit;

    Node:=Tree.FocusedNode;
    if Assigned(Node) and Tree.Selected[Node] then
    begin
      Data:=Tree.GetNodeData(Node);
      if Assigned(Data) and (Data^.nodeType=ntBookInfo) and (Data^.BookKey.BookID=PendingBookID) then Exit;
    end;
    Node := Tree.GetFirst;
    while Assigned(Node) do
    begin
      Data := Tree.GetNodeData(Node);
      if Assigned(Data) and (Data^.nodeType = ntBookInfo) and
         (Data^.BookKey.BookID = PendingBookID) then
      begin
        if Tree.Selected[Node] and (Tree.FocusedNode = Node) then Exit;
        Tree.ClearSelection;
        Tree.Selected[Node] := True;
        Tree.FocusedNode := Node;
        Tree.ScrollIntoView(Node, True);
        Break;
      end;
      Node := Tree.GetNext(Node);
    end;
  end;

begin
  if FInvisible or not Assigned(FCollection) then Exit;

  Inc(FBookInfoUpdateCount);
  try
  View := ActiveView;
  AlreadyLoaded := View in FLoadedBookViews;
  if View in FStaleSelectors then
  begin
    FInvisible := True;
    try
      if View = AuthorsView then
      begin
        FillAuthorTree(tvAuthors, AuthorSelectorIterator, FLastAuthorID);
        if (FLastAuthorID <= 0) and (FLastAuthorStr <> '') then LocateAuthor(FLastAuthorStr);
        if (tvAuthors.GetFirstSelected = nil) and Assigned(tvAuthors.FocusedNode) then
          tvAuthors.Selected[tvAuthors.FocusedNode] := True;
      end
      else if View = SeriesView then
      begin
        FillSeriesTree(tvSeries, FCollection.GetSeriesIterator(smFullFilter), FLastSeriesID);
        if (FLastSeriesID <= 0) and (FLastSeriesStr <> '') then LocateSeries(FLastSeriesStr);
        if (tvSeries.GetFirstSelected = nil) and Assigned(tvSeries.FocusedNode) then
          tvSeries.Selected[tvSeries.FocusedNode] := True;
      end
      else if View = GenresView then
        ReloadGenreSelector;
      Exclude(FStaleSelectors, View);
    finally FInvisible := False; end;
  end;

  Tree := nil;
  LangSelector := nil;
  PendingBookID := 0;

  case View of
    AuthorsView:
      begin
        Tree := tvBooksA;
        LangSelector := cbLangSelectA;
        if FLastAuthorBookID.BookID > 0 then
          PendingBookID := FLastAuthorBookID.BookID
        else
          PendingBookID := FPendingAuthorBookID;
        if not AlreadyLoaded then
          tvAuthorsChange(tvAuthors, tvAuthors.GetFirstSelected);
      end;
    SeriesView:
      begin
        Tree := tvBooksS;
        LangSelector := cbLangSelectS;
        if FLastSeriesBookID.BookID > 0 then
          PendingBookID := FLastSeriesBookID.BookID
        else
          PendingBookID := FPendingSeriesBookID;
        if not AlreadyLoaded then
          tvSeriesChange(tvSeries, tvSeries.GetFirstSelected);
      end;
    PublisherSeriesView:
      begin
        Tree := FPublisher.Books;
        LangSelector := FPublisher.Language;
        if FLastPublisherBookID.BookID > 0 then
          PendingBookID := FLastPublisherBookID.BookID
        else
          PendingBookID := FPendingPublisherBookID;
        if not FPublisherListLoaded then
          ReloadPublisherSeries
        else if not AlreadyLoaded then
          PublisherSeriesChange(FPublisher.SeriesTree, FPublisher.SeriesTree.GetFirstSelected);
      end;
    PublishersView:
      begin
        if not FPublishers.PublisherList.Ready then
        begin
          FPublishers.Books.Clear;
          ClearLabels(PAGE_PUBLISHERS, True);
          FPublishers.PublisherList.Load(FSystemData.GetCollectionInfo(FCollection.CollectionID).DBFileName,
            FCollection.GetHideDeleted, FCollection.GetShowLocalOnly);
          Exit;
        end;
        if not AlreadyLoaded then FillPublisherBooks;
      end;
    GenresView:
      begin
        Tree := tvBooksG;
        LangSelector := cbLangSelectG;
        StartGenreCounts;
        if not AlreadyLoaded then
          tvGenresChange(tvGenres, tvGenres.GetFirstSelected);
      end;
    SearchView:
      begin
        Tree := tvBooksSR;
        if not AlreadyLoaded then ReloadAppliedSearch;
      end;
    FavoritesView:
      begin
        Tree := tvBooksF;
        LangSelector := cbLangSelectF;
        if not AlreadyLoaded then
          tvGroupsChange(tvGroups, tvGroups.GetFirstSelected);
      end;
  end;

  if FBookListCancelled then Exit;
  Include(FLoadedBookViews, View);

  // A root genre has not built a language list until the explicit Show action.
  // Preserve the stored filter instead of treating the navigation-only list as data.
  if Assigned(LangSelector) and
    not ((View = GenresView) and FLastGenreIsTopLevelContainer and
      not FRootGenreBooksRequested) then
  begin
    PendingLangIndex := FPendingLangFilters[View];
    FPendingLangFilters[View] := -1;
    // When the saved language disappeared, only this exceptional case
    // needs a second pass. Show all languages instead of an empty list.
    if (PendingLangIndex > 0) and (PendingLangIndex >= LangSelector.Items.Count) and
      (LangSelector.Items.Count > 0) and not FViewLanguageSelected[View] and
      not ((View = GenresView) and FGenreBookLinkActive) then
    begin
      LangSelector.ItemIndex := 0;
      cbLangSelectAChange(LangSelector);
    end
    else if (PendingLangIndex >= 0) and
       (PendingLangIndex < LangSelector.Items.Count) and
       (PendingLangIndex <> LangSelector.ItemIndex) and
       ((View <> GenresView) or not FGenreBookLinkActive or
        (PendingLangIndex = 0) or SameText(LangSelector.Items[PendingLangIndex], FGenreBookLinkLanguage)) then
    begin
      LangSelector.ItemIndex := PendingLangIndex;
      cbLangSelectAChange(LangSelector);
    end;
  end;

  if not FBookListInput then RestoreBookSelection;
  if View = AuthorsView then FPendingAuthorBookID := 0;
  if View = SeriesView then FPendingSeriesBookID := 0;
  if View = PublisherSeriesView then FPendingPublisherBookID := 0;
  finally
    Dec(FBookInfoUpdateCount);
  end;
  if KeepSearchPreview and (View=SearchView) and AlreadyLoaded and (FSearchPreviewBook.BookID>0) then
  begin
    FocusedSearchBook:=tvBooksSR.GetNodeData(tvBooksSR.FocusedNode);
    if Assigned(FocusedSearchBook) and (FocusedSearchBook^.NodeType=ntBookInfo) and
      FocusedSearchBook^.BookKey.IsSameAs(FSearchPreviewBook) and ipnlSearch.DetailsButton.Visible then Exit;
  end;
  RefreshActiveBookInfo;
end;

function TfrmMain.GetViewTree(view: TView): TBookTree;
begin
  case view of
    AuthorsView:
      Result := tvBooksA;
    SeriesView:
      Result := tvBooksS;
    PublisherSeriesView:
      Result := FPublisher.Books;
    PublishersView:
      Result := FPublishers.Books;
    GenresView:
      Result := tvBooksG;
    SearchView:
      Result := tvBooksSR;
    FavoritesView:
      Result := tvBooksF;
  else
    begin
      Assert(False, rstrCheckUsage);
      Result := nil;
    end;
  end;
end;

procedure TfrmMain.GroupMenuItemClick(Sender: TObject);
begin
  AddBookToGroup(Sender);
end;

procedure TfrmMain.GetActiveTree(var Tree: TBookTree);
begin
  Tree := GetViewTree(ActiveView);
end;

procedure TfrmMain.Selection(SelState: Boolean);
var
  Node: PVirtualNode;
  Tree: TBookTree;
begin
  GetActiveTree(Tree);
  Tree.BeginUpdate;
  try
    Node := Tree.GetFirst;
    while Assigned(Node) do
    begin
      if SelState and not Tree.IsEffectivelyFiltered[Node] then
        Node.CheckState := csCheckedNormal
      else
        Node.CheckState := csUncheckedNormal;
      Node := Tree.GetNext(Node);
    end;
  finally
    Tree.EndUpdate;
  end;
end;

procedure TfrmMain.OnSelectBookHandler(MoveForward: Boolean);
begin
  SelectAdjacentBook(MoveForward,False);
end;

procedure TfrmMain.OnSelectMetadataBookHandler(MoveForward: Boolean);
begin
  SelectAdjacentBook(MoveForward,True);
end;

procedure TfrmMain.SelectAdjacentBook(MoveForward, ForMetadataEdit: Boolean);
var
  Tree: TBookTree; Node, OldNode: PVirtualNode;
  Data: PBookRecord; Attempts: Cardinal;
begin
  GetActiveTree(Tree); OldNode := Tree.GetFirstSelected; Node := OldNode;
  for Attempts := 1 to Tree.TotalCount do
  begin
    if MoveForward then
    begin
      Node := Tree.GetNext(Node);
      if not Assigned(Node) then Node := Tree.GetFirst;
    end
    else
    begin
      Node := Tree.GetPrevious(Node);
      if not Assigned(Node) then Node := Tree.GetLast;
    end;
    if not Assigned(Node) then Exit;
    Data := Tree.GetNodeData(Node);
    if (Data.nodeType = ntBookInfo) and not Tree.IsEffectivelyFiltered[Node] and
      (not ForMetadataEdit or (CatalogBookAvailable(Data^,False) and
        ((Tree<>tvBooksF) or CatalogBookMatchesSaved(Data^,False)))) then
    begin
      if Assigned(OldNode) then Tree.Selected[OldNode] := False;
      Tree.Selected[Node] := True; Tree.FocusedNode := Node; Exit;
    end;
  end;
end;

function TfrmMain.NextDisplayedBookNode(Tree: TBookTree; Previous: PVirtualNode): PVirtualNode;
begin
  if Assigned(FCoverGrid) and (FCoverGrid.Tree = Tree) then
    Result := FCoverGrid.NextCoverNode(Previous)
  else if Previous = nil then Result := Tree.GetFirstVisible
  else Result := Tree.GetNextVisible(Previous);
end;

function TfrmMain.NextVisibleBookMark(Tree: TBookTree; out Mark: Boolean): Boolean;
var Node: PVirtualNode; Book: PBookRecord;
begin
  Mark := False; Result := False;
  Node := NextDisplayedBookNode(Tree, nil);
  while Assigned(Node) do
  begin
    Book := Tree.GetNodeData(Node);
    if Assigned(Book) and (Book^.NodeType = ntBookInfo) then
    begin
      Result := True;
      if not (Node^.CheckState in [csCheckedNormal, csCheckedPressed]) then
      begin
        Mark := True;
        Exit;
      end;
    end;
    Node := NextDisplayedBookNode(Tree, Node);
  end;
end;

procedure TfrmMain.UpdateMarkAllHint(Sender: TObject);
var Mark: Boolean;
begin
  if ActiveView = DownloadView then Exit;
  if NextVisibleBookMark(GetViewTree(ActiveView), Mark) then
  begin
    if Mark then tbSelectAll.Hint := 'Отметить все видимые книги'
    else tbSelectAll.Hint := 'Снять отметки с видимых книг';
  end
  else tbSelectAll.Hint := 'В списке нет видимых книг';
end;

procedure TfrmMain.tbSelectAllClick(Sender: TObject);
var Tree: TBookTree; Node: PVirtualNode; Book: PBookRecord;
  Mark: Boolean; State: TCheckState;
begin
  if ActiveView = DownloadView then Exit;
  Tree := GetViewTree(ActiveView);
  if not NextVisibleBookMark(Tree, Mark) then Exit;
  if Mark then State := csCheckedNormal else State := csUncheckedNormal;
  Tree.BeginUpdate;
  try
    Node := NextDisplayedBookNode(Tree, nil);
    while Assigned(Node) do
    begin
      Book := Tree.GetNodeData(Node);
      if Assigned(Book) and (Book^.NodeType = ntBookInfo) then Node^.CheckState := State;
      Node := NextDisplayedBookNode(Tree, Node);
    end;
  finally
    Tree.EndUpdate;
  end;
  if Mark then tbSelectAll.Hint := 'Снять отметки с видимых книг'
  else tbSelectAll.Hint := 'Отметить все видимые книги';
end;


procedure TfrmMain.CancelBookList(Sender: TObject);
begin
  FBookListCancelled := True;
end;

function TfrmMain.PollBookListCancel: Boolean;
var Message: TMsg; Now: UInt64;

  function IsNavigation(Window: HWND): Boolean;
    function IsTarget(Control: TWinControl): Boolean;
    begin
      Result := Assigned(Control) and Control.HandleAllocated and (Window = Control.Handle);
    end;
  begin
    Result := IsTarget(pgControl) or IsTarget(tvAuthors) or IsTarget(tvSeries) or
      IsTarget(tvGenres) or IsTarget(tvGroups) or IsTarget(btnApplyFilter) or
      (Assigned(FPublisher) and IsTarget(FPublisher.SeriesTree)) or
      (Assigned(FPublishers) and Assigned(FPublishers.PublisherList) and
        IsTarget(FPublishers.PublisherList.List));
  end;

  function IsLocateInput(Window: HWND): Boolean;
  begin
    Result := (edLocateAuthor.HandleAllocated and (Window = edLocateAuthor.Handle)) or
      (edLocateSeries.HandleAllocated and (Window = edLocateSeries.Handle)) or
      (Assigned(FPublisher) and FPublisher.Search.HandleAllocated and
        (Window = FPublisher.Search.Handle)) or
      (Assigned(FPublishers) and FPublishers.Search.HandleAllocated and
        (Window = FPublishers.Search.Handle));
  end;

begin
  Now:=GetTickCount64;
  if Now-FBookListLastPump>=16 then
  begin
    FBookListLastPump:=Now;
    // Check the complete queue so Windows sees the UI as responsive, even
    // while actions and timers are intentionally left pending.
    PeekMessage(Message, 0, 0, 0, PM_NOREMOVE);
    if PeekMessage(Message, Handle, WM_CLOSE, WM_CLOSE, PM_NOREMOVE) and
      ((Message.message = WM_QUIT) or (FStreamingTree <> nil)) then
    begin FBookListCancelled := True; Exit(True); end;
    // WM_QUIT bypasses message range filters. Leave it for the main loop.
    while PeekMessage(Message,0,WM_PAINT,WM_PAINT,PM_NOREMOVE) do
    begin
      if Message.message = WM_QUIT then Exit(True);
      if PeekMessage(Message,0,WM_PAINT,WM_PAINT,PM_REMOVE) then DispatchMessage(Message);
    end;
    while PeekMessage(Message,0,WM_MOUSEFIRST,WM_MOUSELAST,PM_NOREMOVE) do
    begin
      // Leave navigation queued. First unwind the active iterator and its
      // caller, then let VCL start the new request on a clean stack.
      if (FStreamingTree <> nil) and (Message.message = WM_LBUTTONDOWN) and
        IsNavigation(Message.hwnd) then
      begin FBookListCancelled := True; Exit(True); end;
      if not PeekMessage(Message,0,WM_MOUSEFIRST,WM_MOUSELAST,PM_REMOVE) then Break;
      if Message.hwnd=FBookListCancel.Handle then
      begin
        // VCL can defer the button's command notification. Recognize the
        // actual release here as well, before the restricted pump returns.
        if (Message.message=WM_LBUTTONUP) and PtInRect(FBookListCancel.ClientRect,
          Point(SmallInt(LOWORD(Message.lParam)),SmallInt(HIWORD(Message.lParam)))) then
          FBookListCancelled:=True;
        DispatchMessage(Message);
      end
      else if FListAcceptInput and (FStreamingTree <> nil) and
        ((Message.hwnd = FStreamingTree.Handle) or
         (Assigned(FCoverGrid) and (FCoverGrid.Tree = FStreamingTree) and (Message.hwnd = FCoverGrid.Handle))) and
        ((Message.message = WM_MOUSEWHEEL) or (Message.message = WM_LBUTTONDOWN) or
         (Message.message = WM_LBUTTONUP)) then
      begin
        FBookListInput := True;
        DispatchMessage(Message);
      end
      else
        case Message.message of
          WM_LBUTTONUP, WM_RBUTTONUP, WM_MBUTTONUP, WM_XBUTTONUP:
            if (Message.hwnd = GetCapture) and IsChild(Handle, Message.hwnd) then
            begin
              // A press can start before streaming or while input is enabled.
              // Cancel its gesture when swallowing the release, or later clicks
              // will still be routed to that control. Do not execute its action
              // from the restricted message pump.
              SendMessage(Message.hwnd, WM_CANCELMODE, 0, 0);
              if GetCapture = Message.hwnd then ReleaseCapture;
            end;
        end;
    end;
    while PeekMessage(Message,0,WM_COMMAND,WM_COMMAND,PM_REMOVE) do
      if HWND(Message.lParam)=FBookListCancel.Handle then DispatchMessage(Message);
    while PeekMessage(Message,0,WM_KEYFIRST,WM_KEYLAST,PM_REMOVE) do
      if (Message.message=WM_KEYDOWN) and (Message.wParam=VK_ESCAPE) then FBookListCancelled:=True
      else if FListAcceptInput and (FStreamingTree <> nil) and
        (Message.hwnd = FStreamingTree.Handle) and (Message.message = WM_KEYDOWN) and
        (Message.wParam in [VK_UP,VK_DOWN,VK_PRIOR,VK_NEXT,VK_HOME,VK_END]) and
        (GetKeyState(VK_CONTROL) >= 0) then
      begin
        FBookListInput := True;
        DispatchMessage(Message);
      end
      else if IsLocateInput(Message.hwnd) and
        ((Message.message = WM_KEYDOWN) or (Message.message = WM_KEYUP) or (Message.message = WM_CHAR)) then
      begin
        // Preserve typing/editing while its previous book query runs. Navigation
        // keys and system shortcuts must not re-enter selectors or actions.
        if ((Message.message = WM_KEYDOWN) or (Message.message = WM_KEYUP)) and
          (Message.wParam in [VK_TAB, VK_RETURN, VK_UP, VK_DOWN, VK_ESCAPE]) then Continue;
        if (Message.message = WM_CHAR) and (Message.wParam in [9, 13, 27]) then Continue;
        if Message.message = WM_KEYDOWN then TranslateMessage(Message);
        DispatchMessage(Message);
      end;
  end;
  Result:=FBookListCancelled;
end;

procedure TfrmMain.FillBooksTree(const Tree: TBookTree; const LangSelector: TComboBox;
  const BookIterator: IBookIterator; ShowAuth, ShowSer: Boolean; SelectedID: PBookKey);
begin
  FillBooksTree(Tree, LangSelector,
    function: IBookIterator begin Result := BookIterator; end, ShowAuth, ShowSer, SelectedID);
end;

procedure TfrmMain.FillBooksTree(const Tree: TBookTree; const LangSelector: TComboBox;
  const Factory: TFunc<IBookIterator>; ShowAuth, ShowSer: Boolean; SelectedID: PBookKey);
var Iterator: TBookListLoader; SavedCursor: TCursor;
begin
  if FBookListLoading then Exit;
  FBookListLoading := True;
  FBookListCancelled := False;
  FBookListInput := False;
  FStreamingTree := Tree;
  SyncCoverSort(Tree);
  Iterator := nil;
  Inc(FBookInfoUpdateCount);
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crDefault;
  FBookListLastPump:=0;
  FController.CancelCheck:=function: Boolean begin Result:=PollBookListCancel; end;
  ShowStatusProgress := True;
  StatusProgress := 0;
  FBookListCancel.Visible := True;
  FBookListCancel.BringToFront;
  FStatusProgressBar.BringToFront;
  FBookListCancel.Update;
  FStatusProgressBar.Style := pbstMarquee;
  try
    try
      // The factory owns the query until the worker has joined. No new
      // catalogue command is dispatched while those cursors are active.
      Iterator := TBookListLoader.Create(Factory);
      Iterator.Start;
      FillBooksTreeCore(Tree, LangSelector, Iterator, ShowAuth, ShowSer, SelectedID);
      if Assigned(FCoverGrid) then FCoverGrid.FinishPreview(Tree);
    except
      on E: Exception do
      begin
        Tree.Clear;
        if Assigned(FCoverGrid) then FCoverGrid.RefreshOrder(Tree);
        SetBookListTotals(Tree, 0, 0);
        Exclude(FLoadedBookViews, TView(Tree.Tag));
        if not FBookListCancelled then raise;
      end;
    end;
  finally
    Iterator.Free;
    FStreamingTree := nil;
    FListAcceptInput := False;
    FController.CancelCheck:=nil;
    FBookListCancel.Visible := False;
    FStatusProgressBar.Style := pbstNormal;
    ShowStatusProgress := False;
    if FBookListClose then
    begin
      FBookListClose := False;
      PostMessage(Handle, WM_CLOSE, 0, 0);
    end;
    Screen.Cursor := SavedCursor;
    FBookListLoading := False;
    Dec(FBookInfoUpdateCount);
    SyncCoverSort(Tree);
  end;
  if FBookListCancelled then StatusMessage := 'Загрузка списка отменена';
  ClearFilteredBookFocus(Tree);
  RefreshBookInfo(Tree);
end;

procedure TfrmMain.FillBooksTreeCore(
  const Tree: TBookTree;
  const LangSelector: TComboBox;
  const BookIterator: TBookListLoader;
  ShowAuth: Boolean;
  ShowSer: Boolean;
  SelectedID: PBookKey
);
var
  AuthorNode: PVirtualNode;
  SerieNode: PVirtualNode;
  BookNode: PVirtualNode;
  SelectedNode: PVirtualNode;

  Data: PBookRecord;
  i, VisibleCount, LastShown, PendingLanguage: Integer;
  LastPosted, PaintDelay: UInt64;
  Pump: TFunc<Boolean>;
  Filter: TBookColumnFilters;
  Filtered, ResumingLanguage: Boolean;
  FirstVisible: PVirtualNode;
  Author: string;

  AuthorNodes: TDictionary<string, PVirtualNode>;
  SeriesNodes: TObjectDictionary<PVirtualNode, TDictionary<Integer, PVirtualNode>>;
  AuthorSeries: TDictionary<Integer, PVirtualNode>;
  Languages: TDictionary<string, Boolean>;
  Language: string;

  SeriesID: Integer;

  BookRecord: TBookRecord;
  SavedCursor: TCursor;

  SelectedLang: string;
  SelectedKey: TBookKey;
  SavedAutoSort, BatchFlatRoots: Boolean;
  NextFlatRoot, PreviousFlatRoot: PVirtualNode;
  RootBatchSize: Integer;
  {$IFDEF MHL_SQL_PROFILE}
  ProfileStarted, ProfileNext, ProfileNow, ProfileReadTicks: Int64;
  {$ENDIF}

  {$IFDEF MHL_SQL_PROFILE}
  function NextBook: Boolean;
  begin
    {$IFDEF MHL_SQL_PROFILE}
    ProfileNext := SQLiteProfileClock;
    {$ENDIF}
    Result := BookIterator.Next(BookRecord, Pump);
    {$IFDEF MHL_SQL_PROFILE}
    if ProfileNext <> 0 then
    begin
      QueryPerformanceCounter(ProfileNow);
      Inc(ProfileReadTicks, ProfileNow - ProfileNext);
    end;
    {$ENDIF}
  end;
  {$ENDIF}

begin
  Assert(Assigned(Tree));
  Assert(Assigned(BookIterator));
  {$IFDEF MHL_SQL_PROFILE}
  ProfileStarted := SQLiteProfileClock;
  ProfileReadTicks := 0;
  {$ENDIF}

  if Settings.TreeModes[Tree.Tag] = tmFlat then
  begin
    ShowAuth := False;
    ShowSer := False;
  end;

  BatchFlatRoots := not ShowAuth and not ShowSer;
  NextFlatRoot := nil;
  SelectedKey.Clear;
  if Assigned(SelectedID) then SelectedKey := SelectedID^;
  // VT's EndUpdate also auto-sorts NoColumn. A flat iterator is already in
  // ListOrder, and an explicit selected-column sort below is sufficient once.
  SavedAutoSort := toAutoSort in Tree.TreeOptions.AutoOptions;
  if SavedAutoSort then Tree.TreeOptions.AutoOptions := Tree.TreeOptions.AutoOptions - [toAutoSort];
  ShowStatusProgress := True;
  StatusProgress := 0;

  SavedCursor := Tree.Cursor;
  Tree.Cursor := crDefault;
  try
    Tree.BeginUpdate;
    try
      Tree.Clear;
      Tree.NodeDataSize := SizeOf(TBookRecord);

      SelectedNode := nil;
      LastShown := 0;
      LastPosted := 0;
      PaintDelay := 120;
      FirstVisible := nil;
      VisibleCount := 0;
      PendingLanguage := -1;
      ResumingLanguage := False;
      Filter := TBookColumnFilters.ForTree(Tree);
      Filtered := Filter.Count > 0;
      if Filtered then Filter.BeginLoad;
      if Assigned(FCoverGrid) then FCoverGrid.RefreshOrder(Tree);
      StatusMessage := rstrBuildingTheList;

      if LangSelector <> nil then
      begin
        SelectedLang := LangSelector.Text;
        // A saved language is its first-occurrence index. Earlier rows
        // cannot belong to it, so there is no need to snapshot every book.
        if (FPendingLangFilters[TView(Tree.Tag)] > 0) and
          not ((Tree = tvBooksG) and FGenreBookLinkActive) then
        begin
          PendingLanguage := FPendingLangFilters[TView(Tree.Tag)];
          ResumingLanguage := True;
        end;

        if not FViewLanguageSelected[TView(Tree.Tag)] then
        begin
          LangSelector.Items.Clear;
          LangSelector.Items.Add('-');
          LangSelector.ItemIndex := 0;
        end;

      end;

      i := 0;
      try
        AuthorNodes := TDictionary<string, PVirtualNode>.Create;
        try
          SeriesNodes := TObjectDictionary<PVirtualNode, TDictionary<Integer, PVirtualNode>>.Create([doOwnsValues]);
          Languages := TDictionary<string, Boolean>.Create;
          try
          if Assigned(LangSelector) then
            for Language in LangSelector.Items do Languages.AddOrSetValue(Language, True);
          // Only release the update lock between completely initialized batches.
          // Never publish the spare roots that VT allocates for a flat append.
          Pump := function: Boolean
          var Now: UInt64; InputPending: Boolean; Msg: TMsg;
          begin
            Now := GetTickCount64;
            InputPending := (LastShown > 0) and (Now - FBookListLastPump >= 16) and
              (PeekMessage(Msg,0,WM_LBUTTONDOWN,WM_MOUSELAST,PM_NOREMOVE) or
               PeekMessage(Msg,0,WM_KEYFIRST,WM_KEYLAST,PM_NOREMOVE));
            if (FirstVisible <> nil) and (InputPending or
              ((i > LastShown) and ((LastShown = 0) or (Now - LastPosted >= PaintDelay)))) then
            begin
              if BatchFlatRoots and (NextFlatRoot <> nil) then
              begin
                TBookTreeAccess(Tree).RootNodeCount := i;
                NextFlatRoot := nil;
              end;
              if LastShown = 0 then
              begin
                Tree.Selected[FirstVisible] := True;
                Tree.FocusedNode := FirstVisible;
                Tree.FullyVisible[FirstVisible] := True;
              end;
              Tree.EndUpdate;
              try
                if Assigned(FCoverGrid) and (FCoverGrid.Tree = Tree) then
                  FCoverGrid.PreviewRows(Tree, LastShown = 0)
                else if Tree.Showing then
                  RedrawWindow(Tree.Handle, nil, 0, RDW_INVALIDATE or RDW_UPDATENOW);
                LastShown := i;
                LastPosted := GetTickCount64;
                // Keep refresh work bounded on slower PCs; pending input
                // still bypasses this interval.
                PaintDelay := EnsureRange(Int64(LastPosted - Now) * 8, Int64(120), Int64(750));
                FListAcceptInput := not FStartupLoading;
                StatusMessage := Format('Загружено книг — %d…', [VisibleCount]);
                Result := PollBookListCancel;
                Exit;
              finally
                FListAcceptInput := False;
                Tree.BeginUpdate;
              end;
            end;
            Result := PollBookListCancel;
          end;

          try
          {$IFDEF MHL_SQL_PROFILE}
          while NextBook do
          {$ELSE}
          while BookIterator.Next(BookRecord, Pump) do
          {$ENDIF}
          begin
            if LangSelector <> nil then
            begin
              if not Languages.ContainsKey(BookRecord.Lang) then
              begin
                LangSelector.Items.Add(BookRecord.Lang);
                Languages.Add(BookRecord.Lang, True);
              end;

              if PendingLanguage >= 0 then
              begin
                if LangSelector.Items.Count <= PendingLanguage then Continue;
                LangSelector.ItemIndex := PendingLanguage;
                SelectedLang := LangSelector.Text;
                PendingLanguage := -1;
              end;
              if (BookRecord.Lang <> SelectedLang) and (SelectedLang <> '-') then Continue;
            end;

            // Серия берется из текущей книги и не зависит от LangSelector
            SeriesID := BookRecord.SeriesID;

            AuthorNode := nil;
            if ShowAuth then
            begin
              Author := TAuthorsHelper.GetList(BookRecord.Authors);
              if not AuthorNodes.TryGetValue(Author, AuthorNode) then
              begin
                AuthorNode := Tree.AddChild(nil);
                Data := Tree.GetNodeData(AuthorNode);

                Initialize(Data^);
                Data^.nodeType := ntAuthorInfo;
                Data^.Authors := BookRecord.Authors;

                if Filtered then Tree.IsFiltered[AuthorNode] := True;
                AuthorNodes.Add(Author, AuthorNode);
              end;
            end
            else
              AuthorNode := nil;

            Assert(ShowAuth = Assigned(AuthorNode));

            if ShowSer then
            begin
              if SeriesID = NO_SERIES_ID then
              begin
                SerieNode := AuthorNode;
              end
              else
              begin
                if not SeriesNodes.TryGetValue(AuthorNode, AuthorSeries) then
                begin
                  AuthorSeries := TDictionary<Integer, PVirtualNode>.Create;
                  SeriesNodes.Add(AuthorNode, AuthorSeries);
                end;
                if not AuthorSeries.TryGetValue(SeriesID, SerieNode) then
                begin
                  Assert(not Assigned(SerieNode));

                  SerieNode := Tree.AddChild(AuthorNode);

                  Data := Tree.GetNodeData(SerieNode);

                  Data^.nodeType := ntSeriesInfo;
                  Data^.SeriesID := SeriesID;
                  Data^.Series := BookRecord.Series;
                  if Filtered then Tree.IsFiltered[SerieNode] := True;
                  AuthorSeries.Add(SeriesID, SerieNode);
                end;
              end;
            end
            else
              SerieNode := AuthorNode;

            if BatchFlatRoots then
            begin
              if NextFlatRoot = nil then
              begin
                // VT can append siblings in one operation, avoiding per-row
                // parent validation, connection and height/count propagation.
                // Keep allocation bounded so cancellation stays responsive.
                RootBatchSize := 256;
                if i = 0 then RootBatchSize := 128;
                PreviousFlatRoot := Tree.RootNode.LastChild;
                TBookTreeAccess(Tree).RootNodeCount := TBookTreeAccess(Tree).RootNodeCount + Cardinal(RootBatchSize);
                if PreviousFlatRoot = nil then NextFlatRoot := Tree.RootNode.FirstChild
                else NextFlatRoot := PreviousFlatRoot.NextSibling;
              end;
              BookNode := NextFlatRoot;
              NextFlatRoot := NextFlatRoot.NextSibling;
            end
            else BookNode := Tree.AddChild(SerieNode);
            Data := Tree.GetNodeData(BookNode);
            {$IFDEF MHL_SQL_PROFILE}
            if CopyBookRecordsForProfile then Data^ := BookRecord else
            {$ENDIF}
            begin
              // This is a fresh zero-filled node. Transfer the read record's
              // ownership instead of adding, then releasing every string/array
              // reference. Clear the local storage before its next out call or
              // finalization; group nodes and the iterator keep their own refs.
              System.Move(BookRecord, Data^, SizeOf(BookRecord));
              FillChar(BookRecord, SizeOf(BookRecord), 0);
            end;
            Data^.ListOrder := i;

            if not Filtered or Filter.ShowDuringLoad(BookNode, Data^) then
            begin
              Inc(VisibleCount);
              if FirstVisible = nil then FirstVisible := BookNode;
              if (SelectedKey.BookID > 0) and SelectedKey.IsSameAs(Data^.BookKey) then
                SelectedNode := BookNode;
            end;
            Inc(i);
          end;
          finally
            // Language filters, short iterators or cancellation may leave a
            // partially filled batch. Never expose its unused empty rows.
            if BatchFlatRoots then TBookTreeAccess(Tree).RootNodeCount := i;
          end;
          if PollBookListCancel then Abort;
          FListAcceptInput := False;
          if ResumingLanguage and (PendingLanguage < 0) then
            FViewLanguageSelected[TView(Tree.Tag)] := True;
          {$IFDEF MHL_SQL_PROFILE}
          RecordSQLiteProfile('book-list', 'phase', 'clear + read + create nodes', ProfileStarted);
          if ProfileStarted <> 0 then
            RecordSQLiteProfile('book-list', 'phase', 'iterator reads', SQLiteProfileClock - ProfileReadTicks);
          ProfileStarted := SQLiteProfileClock;
          {$ENDIF}
          if (Settings.TreeModes[Tree.Tag] = tmFlat) then
          begin
            // Fresh flat rows already have increasing ListOrder. Sorting by
            // that same order would compare millions of unchanged rows.
            if (FSortSettings[Tree.Tag].Column<>NoColumn) or
              (FSortSettings[Tree.Tag].Direction<>sdAscending) then
              Tree.SortTree(FSortSettings[Tree.Tag].Column, FSortSettings[Tree.Tag].Direction);
          end
          else
            Tree.SortTree(NoColumn, sdAscending);
          if FBookListCancelled then Abort;
          {$IFDEF MHL_SQL_PROFILE}
          RecordSQLiteProfile('book-list', 'phase', 'sort', ProfileStarted);
          ProfileStarted := SQLiteProfileClock;
          {$ENDIF}
          finally
            Languages.Free; SeriesNodes.Free;
          end;
        finally
          FreeAndNil(AuthorNodes);
        end;
      finally
        ShowStatusProgress := False;
        StatusMessage := rstrReadyMessage;
      end;

      if Filtered then
        VisibleCount := Filter.Apply(False, function: Boolean begin Result := PollBookListCancel; end);
      if Assigned(SelectedNode) and Tree.IsEffectivelyFiltered[SelectedNode] then SelectedNode := nil;
      if not Assigned(SelectedNode) then
      begin
        SelectedNode := Tree.GetFirst;
        while Assigned(SelectedNode) do
        begin
          Data := Tree.GetNodeData(SelectedNode);
          if (Data^.nodeType = ntBookInfo) and not Tree.IsEffectivelyFiltered[SelectedNode] then
            Break;
          SelectedNode := Tree.GetNext(SelectedNode);
        end;
      end;

      if Assigned(SelectedNode) and not FBookListInput then
      begin
        if Tree.FocusedNode <> SelectedNode then Tree.ClearSelection;
        Tree.Selected[SelectedNode] := True;
        Tree.FocusedNode := SelectedNode;
        Tree.FullyVisible[SelectedNode] := True;
        Tree.ScrollIntoView(SelectedNode, True);
      end;
    finally
      Tree.EndUpdate;
    end;
    {$IFDEF MHL_SQL_PROFILE}
    RecordSQLiteProfile('book-list', 'phase', 'filters + selection + end update', ProfileStarted);
    {$ENDIF}

    SetBookListTotals(Tree, VisibleCount, i);

    case Tree.Tag of
      PAGE_AUTHORS:
        begin
          Include(FLoadedBookViews, AuthorsView);
          FPendingAuthorBookID := 0;
        end;
      PAGE_SERIES:
        begin
          Include(FLoadedBookViews, SeriesView);
          FPendingSeriesBookID := 0;
        end;
      PAGE_GENRES: Include(FLoadedBookViews, GenresView);
      PAGE_SEARCH: Include(FLoadedBookViews, SearchView);
      PAGE_FAVORITES: Include(FLoadedBookViews, FavoritesView);
      PAGE_PUBLISHER_SERIES: Include(FLoadedBookViews, PublisherSeriesView);
      PAGE_PUBLISHERS: Include(FLoadedBookViews, PublishersView);
    end;

    // The book above was focused inside BeginUpdate/EndUpdate, where the tree
    // swallows OnChange - so the info panel would keep showing nothing until
    // the user clicked a book.

  finally
    if SavedAutoSort then Tree.TreeOptions.AutoOptions := Tree.TreeOptions.AutoOptions + [toAutoSort];
    Tree.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.miCopyAuthorClick(Sender: TObject);
var
  AuthorData: PAuthorData;
  SerieData: PSeriesData;
  GenreData: PGenreData;
  strText: string;

  Node: PVirtualNode;
  SeriesTree: TVirtualStringTree;

begin
  strText := '';

  case ActiveView of
    AuthorsView:
      begin
        Node := tvAuthors.GetFirstSelected;
        while Assigned(Node) do
        begin
          AuthorData := tvAuthors.GetNodeData(Node);
          if strText = '' then
            strText := AuthorData^.GetFullName
          else
            strText := strText + CRLF + AuthorData^.GetFullName;
          Node := tvAuthors.GetNextSelected(Node);
        end;
      end;

    SeriesView, PublisherSeriesView:
      begin
        if ActiveView = PublisherSeriesView then SeriesTree := FPublisher.SeriesTree
        else SeriesTree := tvSeries;
        Node := SeriesTree.GetFirstSelected;
        while Assigned(Node) do
        begin
          SerieData := SeriesTree.GetNodeData(Node);
          if strText = '' then
            strText := SerieData^.SeriesTitle
          else
            strText := strText + CRLF + SerieData^.SeriesTitle;
          Node := SeriesTree.GetNextSelected(Node);
        end;
      end;

    PublishersView:
      strText := string.Join(CRLF, FPublishers.PublisherList.SelectedNames);

    GenresView:
      begin
        Node := tvGenres.GetFirstSelected;
        while Assigned(Node) do
        begin
          GenreData := tvGenres.GetNodeData(Node);
          if strText = '' then
            strText := GenreData.GenreAlias
          else
            strText := strText + CRLF + GenreData.GenreAlias;
          Node := tvGenres.GetNextSelected(Node);
        end;
      end;
  end;

  Clipboard.AsText := Trim(strText);
end;

procedure TfrmMain.miCopyClBrdClick(Sender: TObject);
var
  Tree: TBookTree;
  S, R: string;
  Data: PBookRecord;
  Node: PVirtualNode;

begin
  GetActiveTree(Tree);

  S := '';
  R := '';

  Node := Tree.GetFirstSelected;
  while Assigned(Node) do
  begin
    Data := Tree.GetNodeData(Node);

    case Data^.nodeType of
      ntSeriesInfo:
        S := TAuthorsHelper.GetList(Data^.Authors) + '. ' + rstrSingleSeries + Data^.Series;

      ntBookInfo:
        if NO_SERIES_TITLE = Data^.Series then
          S := TAuthorsHelper.GetList(Data^.Authors) + '. ' + Data^.Title
        else
          S := TAuthorsHelper.GetList(Data^.Authors) + '. ' + rstrSingleSeries + Data^.Series + '. ' + Data^.Title;
    end;
    if S = '' then
      R := S
    else
      R := R + CRLF + S;

    Node := Tree.GetNextSelected(Node);
  end;
  Clipboard.AsText := Trim(R);
end;

function TfrmMain.BookDeletionJournalRoot: string;
begin
  Result:=TPath.Combine(Settings.DataPath,'BookDeletion');
end;

procedure TfrmMain.StartBookDeletion(Operation: TBookDeletionOperation; ShowProgress, ReviewArchives: Boolean);
begin
  FBookDeletionOperation:=Operation;
  try
    if Assigned(FBookCompressionOperation) or FCompressionNeedsRecovery then
      raise EInvalidOperation.Create('Сначала завершите сжатие книг; сейчас их файлы могут изменяться.');
    FBookDeletionOperation.ReviewArchives:=ShowProgress and ReviewArchives;
    if not Assigned(FBookDeletionTimer) then
    begin
      FBookDeletionTimer:=TTimer.Create(Self); FBookDeletionTimer.Enabled:=False;
      FBookDeletionTimer.Interval:=120; FBookDeletionTimer.OnTimer:=BookDeletionTick;
    end;
    if ShowProgress then
    begin
      FBookDeletionProgress:=TBookDeletionProgress.CreateProgress(Self,StopBookDeletion,ConfirmArchiveDeletion);
      FBookDeletionProgress.Show;
    end;
    FBookDeletionOperation.Start;
    FBookDeletionTimer.Enabled:=True;
  except
    FreeAndNil(FBookDeletionProgress);
    FreeAndNil(FBookDeletionOperation);
    raise;
  end;
end;

procedure TfrmMain.StopBookDeletion(Sender: TObject);
begin
  if not Assigned(FBookDeletionOperation) then Exit;
  FBookDeletionOperation.RequestStop;
  if Assigned(FBookDeletionProgress) then
    FBookDeletionProgress.UpdateProgress(FBookDeletionOperation.Status);
end;

procedure TfrmMain.ConfirmArchiveDeletion(AllRemaining: Boolean);
begin
  if not Assigned(FBookDeletionOperation) then Exit;
  FBookDeletionOperation.ConfirmArchive(AllRemaining);
  if Assigned(FBookDeletionProgress) then
    FBookDeletionProgress.UpdateProgress(FBookDeletionOperation.Status);
end;

procedure TfrmMain.BookDeletionTick(Sender: TObject);
begin
  if not Assigned(FBookDeletionOperation) then Exit;
  var State:=FBookDeletionOperation.Status;
  if not State.Finished then
  begin
    if not Assigned(FBookDeletionProgress) and (State.ArchiveCount>0) then
    begin
      FBookDeletionProgress:=TBookDeletionProgress.CreateProgress(Self,StopBookDeletion,ConfirmArchiveDeletion);
      FBookDeletionProgress.Show;
    end;
    if Assigned(FBookDeletionProgress) then
    begin
      FBookDeletionProgress.UpdateProgress(State);
      if State.AwaitingArchiveConfirmation and not State.Stopping and not FBookDeletionProgress.Visible then
        FBookDeletionProgress.Show;
    end;
    Exit;
  end;
  // Keep the progress form available until a view load that may be pumping
  // messages finishes. Avoid re-entering its query or resetting its draft.
  if FStartupLoading or FBookListLoading or FFormBusy then Exit;
  FBookDeletionTimer.Enabled:=False;
  if Assigned(FBookDeletionProgress) then FBookDeletionProgress.UpdateProgress(State);
  FreeAndNil(FBookDeletionOperation);
  FreeAndNil(FBookDeletionProgress);
  FBookDeletionNeedsRecovery:=State.PendingJournal<>'';
  if State.Error<>'' then LogDiagnosticMessage('book-delete',State.Error);
  if State.CleanupWarning<>'' then LogDiagnosticMessage('book-delete-cleanup',State.CleanupWarning);
  if State.CatalogueChanged and not FCloseAfterBookDeletion and Assigned(FCollection) then
  begin
    var ActiveCollectionID:=FCollection.CollectionID;
    var ChangedHere:=State.AffectsCollection(ActiveCollectionID);
    RefreshAfterBookDeletion(ActiveCollectionID,ChangedHere,not ChangedHere);
  end;
  if FCloseAfterBookDeletion then
  begin
    FCloseAfterBookDeletion:=False;
    if State.Error<>'' then MHLShowWarning(State.Error);
    PostMessage(Handle,WM_CLOSE,0,0);
    Exit;
  end;
  if State.RequiredComponent<>'' then
  begin
    EnsureProgramUpdateForm;
    FProgramUpdateForm.RequestComponent(State.RequiredComponent,
      'Этот компонент нужен для удаления книг из выбранного архива. После установки повторите удаление.',True);
  end
  else if State.Error<>'' then
  begin
    var Detail:=State.Error;
    if (State.SelectedDuplicates>0) and (State.CompletedBooks+State.CompletedCopies>0) then
      Detail:=Detail+sLineBreak+Format('До остановки удалено копий: %d из %d.',
        [State.CompletedBooks+State.CompletedCopies,State.SelectedDuplicates])
    else if State.CompletedBooks>0 then
      Detail:=Detail+sLineBreak+Format('До остановки обработано книг: %d.',[State.CompletedBooks]);
    if State.SkippedDuplicates>0 then Detail:=Detail+sLineBreak+sLineBreak+State.DuplicateSkipReport;
    if State.SharedArchiveBooks>0 then Detail:=Detail+sLineBreak+sLineBreak+State.SharedArchiveSkipReport;
    if Length(State.SpaceByVolume)>0 then Detail:=Detail+sLineBreak+sLineBreak+
      BookDeletionSpaceSummary(State)+sLineBreak+BookDeletionSpaceDetails(State);
    if FBookDeletionNeedsRecovery then
      Detail:=Detail+sLineBreak+'Журнал сохранён. HomeLibre попробует завершить операцию при следующем запуске.';
    StatusMessage:='Не удалось завершить удаление. Подробности в отчёте.';
    ShowBookDeletionReport(Self,'Не удалось завершить удаление.',Detail);
  end
  else if State.CleanupWarning<>'' then
  begin
    StatusMessage:='Удаление завершено с предупреждением.';
    var Details:=State.CleanupWarning;
    if Length(State.SpaceByVolume)>0 then Details:=Details+sLineBreak+sLineBreak+
      BookDeletionSpaceSummary(State)+sLineBreak+BookDeletionSpaceDetails(State);
    ShowBookDeletionReport(Self,StatusMessage,Details);
  end
  else if State.SelectedDuplicates>0 then
  begin
    var Summary:=Format('Удалено копий: %d из %d отмеченных.',
      [State.CompletedBooks+State.CompletedCopies,State.SelectedDuplicates]);
    if State.Stopping then Summary:='Удаление остановлено. '+Summary;
    var Details:=State.DuplicateSkipReport;
    if Length(State.SpaceByVolume)>0 then
    begin
      Summary:=Summary+sLineBreak+BookDeletionSpaceSummary(State);
      if Details<>'' then Details:=Details+sLineBreak+sLineBreak;
      Details:=Details+BookDeletionSpaceDetails(State);
    end;
    StatusMessage:=Summary.Replace(sLineBreak,' ');
    ShowBookDeletionReport(Self,Summary,Details);
  end
  else if State.SharedArchiveBooks>0 then
  begin
    StatusMessage:=Format('Обработано книг: %d. Сохранено из общих архивов: %d.',
      [State.CompletedBooks,State.SharedArchiveBooks]);
    if State.Stopping then StatusMessage:='Удаление остановлено. '+StatusMessage;
    ShowBookDeletionReport(Self,StatusMessage,State.SharedArchiveSkipReport);
  end
  else if State.CompletedCopies>0 then
  begin
    if State.Stopping then
      StatusMessage:=Format('Удаление остановлено. Удалено дополнительных копий: %d.',[State.CompletedCopies])
    else StatusMessage:=Format('Удалено дополнительных копий: %d. Основные карточки сохранены.',[State.CompletedCopies]);
  end
  else if State.Stopping then StatusMessage:=Format('Удаление остановлено. Обработано книг: %d.',[State.CompletedBooks])
  else if State.CompletedBooks>0 then StatusMessage:=Format('Обработано книг: %d.',[State.CompletedBooks]);
  if not FCloseAfterBookDeletion and not FBookDeletionNeedsRecovery then CheckCompressionRecovery;
end;

procedure TfrmMain.RefreshAfterBookDeletion(const CollectionID: Integer; RemoveRecords, GroupsOnly: Boolean);
var Tree: TBookTree; View: TView; Node, FocusNode, TopNode: PVirtualNode;
  FocusRanks, TopRanks: TDictionary<UInt64,Integer>; FocusRank, TopRank, OffsetX: Integer;

  function RowID(Row: PVirtualNode): UInt64;
  begin
    Result:=0;
    if not Assigned(Row) then Exit;
    var Data:=PBookRecord(Tree.GetNodeData(Row));
    if Assigned(Data) and (Data^.nodeType=ntBookInfo) and (Data^.BookKey.BookID>0) then
      Result:=(UInt64(Cardinal(Data^.BookKey.DatabaseID)) shl 32) or Cardinal(Data^.BookKey.BookID);
  end;

  procedure Remember(Ranks:TDictionary<UInt64,Integer>; Row:PVirtualNode; Backward:Boolean);
  begin
    for var I:=1 to 32 do
    begin
      if not Assigned(Row) then Break;
      var ID:=RowID(Row);
      if (ID<>0) and not Ranks.ContainsKey(ID) then Ranks.Add(ID,Ranks.Count);
      if Backward then Row:=Tree.GetPreviousVisible(Row)
      else Row:=Tree.GetNextVisible(Row);
    end;
  end;

begin
  if not Assigned(FCollection) or (FCollection.CollectionID<>CollectionID) then Exit;
  View:=ActiveView;
  if GroupsOnly then
  begin
    // Personal groups can contain cards from any collection.
    Exclude(FLoadedBookViews,FavoritesView);
    if View<>FavoritesView then Exit;
  end;
  if RemoveRecords then
  begin
    FStaleSelectors:=FStaleSelectors+[AuthorsView,SeriesView];
    QueueAlphabetRefresh;
  end;
  GetActiveTree(Tree);
  if not Assigned(Tree) or (View=DownloadView) then
  begin RefreshBookMetadataViews(CollectionID); Exit; end;
  FocusRanks:=TDictionary<UInt64,Integer>.Create;
  TopRanks:=TDictionary<UInt64,Integer>.Create;
  try
    OffsetX:=TBookTreeAccess(Tree).OffsetX;
    Remember(FocusRanks,Tree.FocusedNode,False);
    Remember(FocusRanks,Tree.FocusedNode,True);
    Remember(TopRanks,Tree.TopNode,False);
    Remember(TopRanks,Tree.TopNode,True);
    if GroupsOnly then
    begin EnsureActiveBookViewLoaded; RefreshActiveBookInfo; end
    else RefreshBookMetadataViews(CollectionID);
    if not Assigned(FCollection) or (FCollection.CollectionID<>CollectionID) or
      (View<>ActiveView) or (Tree<>GetViewTree(View)) then Exit;
    FocusNode:=nil; TopNode:=nil; FocusRank:=MaxInt; TopRank:=MaxInt;
    if FocusRanks.Count=0 then FocusRank:=0;
    if TopRanks.Count=0 then TopRank:=0;
    Node:=Tree.GetFirstVisible;
    while Assigned(Node) and ((FocusRank<>0) or (TopRank<>0)) do
    begin
      var Rank:Integer;
      var ID:=RowID(Node);
      if FocusRanks.TryGetValue(ID,Rank) and (Rank<FocusRank) then
      begin FocusNode:=Node; FocusRank:=Rank; end;
      if TopRanks.TryGetValue(ID,Rank) and (Rank<TopRank) then
      begin TopNode:=Node; TopRank:=Rank; end;
      Node:=Tree.GetNextVisible(Node);
    end;
    if Assigned(FocusNode) then
    begin
      Tree.ClearSelection;
      Tree.FocusedNode:=FocusNode; Tree.Selected[FocusNode]:=True;
    end;
    if Assigned(TopNode) then Tree.TopNode:=TopNode;
    if Assigned(FocusNode) then Tree.ScrollIntoView(FocusNode,False);
    TBookTreeAccess(Tree).OffsetX:=OffsetX;
  finally TopRanks.Free; FocusRanks.Free; end;
end;

function RemoveIndividualBookSource(const Book: TBookRecord): Boolean;
var FileName: string; Attributes, Error: Cardinal;
begin
  Result := False;
  if Book.IsLinkedSource then Exit;
  FileName := Book.GetBookFileName;
  Attributes := GetFileAttributes(PChar(FileName));
  if Attributes = INVALID_FILE_ATTRIBUTES then
  begin
    Error := GetLastError;
    if (Error = ERROR_FILE_NOT_FOUND) or (Error = ERROR_PATH_NOT_FOUND) then Exit(True);
    RaiseLastOSError(Error);
  end;
  if IsArchiveExt(FileName) then Exit;
  if Attributes and FILE_ATTRIBUTE_DIRECTORY <> 0 then
    raise EInOutError.Create('Путь книги указывает на папку. Папка не удалена.');
  if not System.SysUtils.DeleteFile(FileName) then RaiseLastOSError;
  Result := True;
end;

function TfrmMain.SelectedDeletionSelectors(out Mode:TBookIteratorMode):TArray<TBookDeletionSelector>;
var Tree:TBaseVirtualTree; Node:PVirtualNode; Selection:TList<TBookDeletionSelector>;
  Item:TBookDeletionSelector;
begin
  Result:=nil; Mode:=bmAll;
  case ActiveView of
    AuthorsView: begin Tree:=tvAuthors; Mode:=bmByAuthor; end;
    SeriesView: begin Tree:=tvSeries; Mode:=bmBySeries; end;
    PublisherSeriesView: begin Tree:=FPublisher.SeriesTree; Mode:=bmByPublisherSeries; end;
    GenresView: begin Tree:=tvGenres; Mode:=bmByGenre; end;
  else Exit; end;
  Selection:=TList<TBookDeletionSelector>.Create;
  try
    Node:=Tree.GetFirstSelected;
    while Assigned(Node) do
    begin
      var Data:=Tree.GetNodeData(Node);
      if Assigned(Data) and not Tree.IsEffectivelyFiltered[Node] then
      begin
        Item:=Default(TBookDeletionSelector);
        case Mode of
          bmByAuthor:
            begin Item.ID:=PAuthorData(Data)^.AuthorID; Item.Name:=PAuthorData(Data)^.GetFullName; end;
          bmByGenre:
            begin
              var Genre:=PGenreData(Data);
              Item.GenreCode:=Genre^.GenreCode;
              Item.Name:=Genre^.GenreAlias;
              Item.IncludeSubgenres:=(Genre^.HasSubgenres or (Node^.ChildCount>0)) and
                ((Genre^.ParentCode='0') or IncludeNestedGenreBooks);
            end;
        else
          begin Item.ID:=PSeriesData(Data)^.SeriesID; Item.Name:=PSeriesData(Data)^.SeriesTitle; end;
        end;
        if ((Item.ID>0) or (Item.GenreCode<>'')) and (Item.Name<>'') then Selection.Add(Item);
      end;
      Node:=Tree.GetNextSelected(Node);
    end;
    Result:=Selection.ToArray;
  finally Selection.Free; end;
end;

procedure TfrmMain.MergeSelectorNamesClick(Sender: TObject);
var Mode: TBookIteratorMode; Kind: TCatalogNameKind; Dialog: TfrmCatalogNameMerge;
  IDs: TArray<Integer>; PublisherNames: TArray<string>; CID, Target: Integer;
  PublisherName: string;
begin
  if not Assigned(FCollection) or IsOnline or FFormBusy or FBookListLoading or
    Assigned(FBookDeletionOperation) or FBookDeletionNeedsRecovery then Exit;
  if not (ActiveView in [AuthorsView,SeriesView,PublisherSeriesView,PublishersView]) then Exit;
  if CollectionTransferPending then begin ShowCollectionTransfer(Sender); Exit; end;
  if CompressionBlocksCatalogChange then Exit;
  if ActiveView=PublishersView then
  begin
    Kind:=cnPublishers;
    PublisherNames:=FPublishers.PublisherList.SelectedNames;
    if Length(PublisherNames)<2 then Exit;
  end
  else
  begin
    var Selection:=SelectedDeletionSelectors(Mode);
    if Length(Selection)<2 then Exit;
    case Mode of
      bmByAuthor: Kind:=cnAuthors;
      bmBySeries: Kind:=cnSeries;
      bmByPublisherSeries: Kind:=cnPublisherSeries;
    else Exit; end;
    SetLength(IDs,Length(Selection));
    for var I:=0 to High(IDs) do IDs[I]:=Selection[I].ID;
  end;
  CID:=FCollection.CollectionID;
  Target:=0;
  FFormBusy:=True;
  try
    try
      StopFavoriteRefresh(True);
      Dialog:=TfrmCatalogNameMerge.CreateFor(Self,FCollection,Kind,IDs,PublisherNames);
      try
        if Dialog.ShowModal=mrOk then
          if Kind=cnPublishers then PublisherName:=Dialog.TargetName
          else Target:=Dialog.TargetID;
      finally Dialog.Free; end;
    except
      on E: Exception do MHLShowWarning(E.Message);
    end;
  finally FFormBusy:=False; end;
  if ((Target=0) and (PublisherName='')) or not Assigned(FCollection) or (FCollection.CollectionID<>CID) then Exit;
  if Kind=cnAuthors then
  begin
    FLastAuthorID:=Target;
    Include(FStaleSelectors,AuthorsView);
    if Assigned(FFavoriteStore) then
    begin
      FFavoriteStore.Reload;
      PublishFavoriteFilterKeys;
    end;
    NotifyFavoriteCatalogChanged([CID]);
  end
  else if Kind=cnSeries then
  begin
    FLastSeriesID:=Target;
    Include(FStaleSelectors,SeriesView);
  end
  else if Kind=cnPublisherSeries then
  begin
    FLastPublisherSeriesID:=Target;
    FPublisher.SearchTimer.Enabled:=False;
    SetTextNoChange(FPublisher.Search,'');
  end
  else
  begin
    FPublishers.PublisherList.PreferredKey:=PublisherSearchKey(PublisherName);
    SetTextNoChange(FPublishers.Search,'');
  end;
  RefreshBookMetadataViews(CID);
  UpdateFavoriteControls;
end;

procedure TfrmMain.DeleteSelectorBooksClick(Sender:TObject);
var Mode:TBookIteratorMode; Binding:TBookDeletionBinding; Scope,Names:string;
  Observer:TSQLiteDatabase; Revision:Int64;
  RemoveRecords,RemoveFiles,Prepared:Boolean; Archives:Integer;
begin
  if Assigned(FBookDeletionOperation) then
  begin if Assigned(FBookDeletionProgress) then FBookDeletionProgress.Show; Exit; end;
  if not Assigned(FCollection) or not (IsLocal or IsOnline) or FFormBusy or FBookListLoading then Exit;
  if FBookDeletionNeedsRecovery then
  begin MHLShowWarning('Осталось незавершённое удаление. Перезапустите HomeLibre, чтобы его завершить.'); Exit; end;
  var Selectors:=SelectedDeletionSelectors(Mode);
  if Length(Selectors)=0 then Exit;
  var CID:=FCollection.CollectionID;
  Observer:=nil;
  try
    try
      var Info:=FSystemData.GetCollectionInfo(CID);
      if Info.ID<>CID then raise EReadError.Create('Исходная коллекция недоступна.');
      RemoveRecords:=not isOnlineCollection(Info.CollectionType); RemoveFiles:=not RemoveRecords or Settings.DeleteFiles;
      Observer:=TSQLiteDatabase.CreateReadOnly(Info.DBFileName);
      Revision:=Observer.QuerySingleInt('PRAGMA main.data_version');
      FFormBusy:=True;
      try Prepared:=PrepareSelectorBookDeletion(Self,Info,Mode,Selectors,RemoveRecords,Binding);
      finally FFormBusy:=False; end;
      if not Prepared then Exit;
      if not Assigned(FCollection) or (FCollection.CollectionID<>CID) or
        (Observer.QuerySingleInt('PRAGMA main.data_version')<>Revision) then
        raise EReadError.Create('Каталог изменился во время подготовки списка. Повторите выбор.');
      var Books:=Binding.ExpectedBooks;
      if Length(Books)=0 then begin StatusMessage:='Книг для удаления нет.'; Exit; end;
      Archives:=0;
      var Linked:=0;
      for var Book in Books do
        if Book.IsLinkedSource then Inc(Linked)
        else if IsArchiveBookSource(Book) then Inc(Archives);
      Names:=Copy(Selectors[0].Name,1,100);
      if Length(Selectors[0].Name)>100 then Names:=Names+'…';
      var IncludeSubgenres:=False;
      if Mode=bmByGenre then
      begin
        IncludeSubgenres:=Selectors[0].IncludeSubgenres;
        var Shown:=1;
        for var I:=1 to High(Selectors) do
        begin
          IncludeSubgenres:=IncludeSubgenres or Selectors[I].IncludeSubgenres;
          if (Shown=I) and (Length(Names)+Length(Selectors[I].Name)+2<=180) then
          begin
            Names:=Names+', '+Selectors[I].Name;
            Inc(Shown);
          end;
        end;
        if Shown<Length(Selectors) then Names:=Names+Format(' и ещё %d',[Length(Selectors)-Shown]);
      end
      else if Length(Selectors)>1 then Names:=Names+Format(' и ещё %d',[Length(Selectors)-1]);
      case Mode of
        bmByAuthor: Scope:='Авторы: '+Names;
        bmBySeries: Scope:='Серии: '+Names;
        bmByGenre: Scope:='Жанры: '+Names;
        else Scope:='Книжные серии: '+Names;
      end;
      Scope:=Scope+sLineBreak;
      if IncludeSubgenres then Scope:=Scope+'Поджанры также входят в выбор.'+sLineBreak;
      if RemoveRecords then
      begin
        case Mode of
          bmByAuthor: Scope:=Scope+'Все их книги в этой коллекции, включая соавторство. ';
          bmByGenre: Scope:=Scope+'Все книги, относящиеся к выбранным жанрам в этой коллекции. ';
        else
          Scope:=Scope+'Все книги этих серий в этой коллекции. ';
        end;
        Scope:=Scope+'Фильтры списка не ограничивают выбор.';
      end
      else Scope:=Scope+'Только загруженные книги на всех языках. Записи онлайн-каталога сохраняются.';
      if not ConfirmBookDeletion(Info.DisplayName,Length(Books),Archives,RemoveRecords,RemoveFiles,Scope,Linked) then Exit;
      if not Assigned(FCollection) or (FCollection.CollectionID<>CID) or
        (Observer.QuerySingleInt('PRAGMA main.data_version')<>Revision) then
        raise EReadError.Create('Каталог изменился во время подтверждения. Повторите выбор.');
      var Item:TBookDeletionBatchItem;
      Item.Binding:=Binding; Item.CollectionName:=Info.DisplayName; Item.RemoveFiles:=RemoveFiles;
      StartBookDeletion(TBookDeletionOperation.CreateBatch([Item],Settings.SystemFileName[sfSystemDB],
        BookDeletionJournalRoot),True);
    except
      on E:Exception do begin LogDiagnosticError('book-delete-selector',E); MHLShowWarning(E.Message); end;
    end;
  finally Observer.Free; end;
end;

procedure TfrmMain.RemoveGroupedBooks(const OnlyFiles:Boolean);
var Tree:TBookTree; Node:PVirtualNode; Data:PBookRecord;
  Groups:TObjectDictionary<Integer,TList<TBookRecord>>; Order:TList<Integer>;
  Seen:TDictionary<UInt64,Byte>; Items:TArray<TBookDeletionBatchItem>;
  procedure AddBook(const Book:TBookRecord);
  var Key:UInt64; List:TList<TBookRecord>;
  begin
    if (Book.BookKey.DatabaseID<=0) or (Book.BookKey.BookID<=0) then
      raise EInvalidOperation.Create('У книги нет доступной исходной коллекции. Можно убрать её из группы отдельной командой.');
    Key:=(UInt64(Cardinal(Book.BookKey.DatabaseID)) shl 32) or Cardinal(Book.BookKey.BookID);
    if Seen.ContainsKey(Key) then Exit;
    if (Seen.Count>=100000) or (not Groups.ContainsKey(Book.BookKey.DatabaseID) and (Order.Count>=128)) then
      raise EArgumentException.Create('Выберите не более 100000 книг из 128 коллекций за одну операцию.');
    Seen.Add(Key,0);
    if not Groups.TryGetValue(Book.BookKey.DatabaseID,List) then
    begin List:=TList<TBookRecord>.Create; Groups.Add(Book.BookKey.DatabaseID,List); Order.Add(Book.BookKey.DatabaseID); end;
    List.Add(Book);
  end;
begin
  if FFormBusy or FBookListLoading then Exit;
  if FBookDeletionNeedsRecovery then
  begin MHLShowWarning('Осталось незавершённое удаление. Перезапустите HomeLibre, чтобы его завершить.'); Exit; end;
  GetActiveTree(Tree); if not Assigned(Tree) then Exit;
  Groups:=TObjectDictionary<Integer,TList<TBookRecord>>.Create([doOwnsValues]);
  Order:=TList<Integer>.Create; Seen:=TDictionary<UInt64,Byte>.Create;
  try
    try
      Node:=Tree.GetFirst;
      while Assigned(Node) do
      begin
        Data:=Tree.GetNodeData(Node);
        if Assigned(Data) and (Data^.nodeType=ntBookInfo) and not Tree.IsEffectivelyFiltered[Node] then
          if (OnlyFiles and (Node^.CheckState=csCheckedNormal)) or
            (not OnlyFiles and IsSelectedBookNode(Node,Data)) then AddBook(Data^);
        Node:=Tree.GetNext(Node);
      end;
      if OnlyFiles and (Seen.Count=0) then
      begin
        Node:=Tree.FocusedNode;
        if Assigned(Node) and not Tree.IsEffectivelyFiltered[Node] then
        begin
          Data:=Tree.GetNodeData(Node);
          if Assigned(Data) and (Data^.nodeType=ntBookInfo) then AddBook(Data^);
        end;
      end;
      if Order.Count=0 then Exit;
      SetLength(Items,Order.Count);
      for var I:=0 to Order.Count-1 do
      begin
        var Info:=FSystemData.GetCollectionInfo(Order[I]);
        if (Info.ID<>Order[I]) or not (isLocalCollection(Info.CollectionType) or isOnlineCollection(Info.CollectionType)) then
          raise EInvalidOperation.Create('Исходная коллекция недоступна. Повторите выбор книг.');
        var RemoveRecords:=not OnlyFiles and not isOnlineCollection(Info.CollectionType);
        Items[I].Binding:=TBookDeletionBinding.Capture(Info,Groups[Order[I]].ToArray,RemoveRecords);
        Items[I].CollectionName:=Info.DisplayName;
        Items[I].RemoveFiles:=not RemoveRecords or Settings.DeleteFiles;
      end;
      if not ConfirmBookDeletionBatch(Items) then Exit;
      StartBookDeletion(TBookDeletionOperation.CreateBatch(Items,Settings.SystemFileName[sfSystemDB],
        BookDeletionJournalRoot),True);
    except
      on E:Exception do
      begin LogDiagnosticError('book-delete-groups',E); MHLShowWarning(E.Message); end;
    end;
  finally Seen.Free; Order.Free; Groups.Free; end;
end;

procedure TfrmMain.RemoveSelectedBooks(const OnlyFiles: Boolean);
var Tree: TBookTree; Node: PVirtualNode; Data: PBookRecord;
  Books: TList<TBookRecord>; Seen: TDictionary<UInt64, Byte>;
  Book, Current: TBookRecord; CollectionID, ArchiveCount, LinkedCount, Failures: Integer;
  Key: UInt64; RemoveRecords, RemoveFiles, Wanted, Changed, AttemptedRecords: Boolean;
  SavedCursor: TCursor; CollectionName: string;
  Writer: IBookIdentityDeletionWriter; Match: TBookIdentityPredicate;
begin
  if CompressionBlocksCatalogChange then Exit;
  if Assigned(FBookDeletionOperation) then
  begin
    if Assigned(FBookDeletionProgress) then FBookDeletionProgress.Show;
    Exit;
  end;
  if FFormBusy or FBookListLoading then Exit;
  if ActiveView=FavoritesView then
  begin RemoveGroupedBooks(OnlyFiles); Exit; end;
  if not Assigned(FCollection) then Exit;
  GetActiveTree(Tree); if not Assigned(Tree) then Exit;
  CollectionID := FCollection.CollectionID;
  RemoveRecords := not IsOnline and not OnlyFiles;
  RemoveFiles := IsOnline or OnlyFiles or Settings.DeleteFiles;
  Books := TList<TBookRecord>.Create; Seen := TDictionary<UInt64, Byte>.Create;
  try
    ArchiveCount := 0; LinkedCount := 0; Node := Tree.GetFirst;
    while Assigned(Node) do
    begin
      Data := Tree.GetNodeData(Node);
      Wanted := Assigned(Data) and (Data^.nodeType = ntBookInfo) and
        (Data^.BookKey.DatabaseID = CollectionID) and not Tree.IsEffectivelyFiltered[Node];
      if Wanted then
        if OnlyFiles then Wanted := (Node^.CheckState = csCheckedNormal) or (Node = Tree.FocusedNode)
        else Wanted := IsSelectedBookNode(Node, Data);
      if Wanted then
      begin
        Key := (UInt64(Cardinal(Data^.BookKey.DatabaseID)) shl 32) or Cardinal(Data^.BookKey.BookID);
        if not Seen.ContainsKey(Key) then
        begin
          Seen.Add(Key, 0); Books.Add(Data^);
          if Data^.IsLinkedSource then Inc(LinkedCount)
          else if IsArchiveBookSource(Data^) then Inc(ArchiveCount);
        end;
      end;
      Node := Tree.GetNext(Node);
    end;
    if Books.Count = 0 then Exit;
    CollectionName := FSystemData.GetCollectionInfo(CollectionID).DisplayName;
    if not ConfirmBookDeletion(CollectionName, Books.Count, ArchiveCount,
      RemoveRecords, RemoveFiles, '', LinkedCount) then Exit;
    if not Assigned(FCollection) or (FCollection.CollectionID <> CollectionID) then
    begin MHLShowWarning('Коллекция изменилась. Повторите выбор книг.'); Exit; end;

    if RemoveFiles and (ArchiveCount>0) then
    begin
      if FBookDeletionNeedsRecovery then
      begin
        MHLShowWarning('Осталось незавершённое удаление из архива. Перезапустите HomeLibre, чтобы его завершить.');
        Exit;
      end;
      try
        var Binding:=TBookDeletionBinding.Capture(FSystemData.GetCollectionInfo(CollectionID),
          Books.ToArray,RemoveRecords);
        StartBookDeletion(TBookDeletionOperation.Create(Binding,Settings.SystemFileName[sfSystemDB],
          BookDeletionJournalRoot),True);
      except
        on E:Exception do
        begin LogDiagnosticError('book-delete-start',E); MHLShowWarning(E.Message); end;
      end;
      Exit;
    end;

    SavedCursor := Screen.Cursor; Screen.Cursor := crHourGlass; FFormBusy := True;
    Failures := 0; Changed := False; AttemptedRecords := False;
    try
      if RemoveFiles then
        try CheckLinkedLooseReferences(FSystemData,Books.ToArray);
        except
          on E: Exception do
          begin
            LogDiagnosticError('book-delete-shared-source',E);
            MHLShowWarning(E.Message);
            Exit;
          end;
        end;
      for Book in Books do
        try
          FCollection.GetBookRecord(Book.BookKey, Current, False);
          if not Current.BookKey.IsSameAs(Book.BookKey) or
            (Current.LibID <> Book.LibID) or
            (ReaderBookPhysicalIdentity(Current) <> ReaderBookPhysicalIdentity(Book)) then
            raise EInvalidOperation.Create('Книга в каталоге изменилась. Повторите её выбор.');
          if RemoveRecords then
          begin
            if not Supports(FCollection, IBookIdentityDeletionWriter, Writer) then
              raise EInvalidOperation.Create('Эта коллекция не поддерживает безопасное удаление записей.');
            Match := function(const Value: TBookRecord): Boolean
              begin
                Result := Value.BookKey.IsSameAs(Book.BookKey) and (Value.LibID = Book.LibID) and
                  (Value.InsideNo = Book.InsideNo) and (ReaderBookPhysicalIdentity(Book) <> '') and
                  (ReaderBookPhysicalIdentity(Value) = ReaderBookPhysicalIdentity(Book));
              end;
            AttemptedRecords := True;
            case Writer.DeleteBookIfIdentity(Book, Match) of
              bdwDeleted: Changed := True;
              bdwMissing: Continue;
              else raise EInvalidOperation.Create('Книга или её личная карточка изменились. Повторите выбор.');
            end;
          end;
          if RemoveFiles and (RemoveRecords or OnlyFiles or (bpIsLocal in Current.BookProps)) then
            if RemoveIndividualBookSource(Current) then
              if not RemoveRecords then
              begin FCollection.SetLocal(Book.BookKey, False); Changed := True; end;
        except
          on E: Exception do
          begin
            Inc(Failures);
            LogDiagnosticMessage('book-delete-context', Format('Коллекция: %d; ID книги: %d.',
              [Book.BookKey.DatabaseID, Book.BookKey.BookID]));
            LogDiagnosticError('book-delete', E, Book.GetFileType);
          end;
        end;
    finally
      FFormBusy := False; Screen.Cursor := SavedCursor;
      if Changed or AttemptedRecords then RefreshAfterBookDeletion(CollectionID,RemoveRecords);
    end;
    if Failures > 0 then MHLShowWarning(Format('Не удалось полностью обработать книг: %d.'+
      sLineBreak+'Подробности: «Помощь → Журнал ошибок…».', [Failures]));
  finally Seen.Free; Books.Free; end;
end;

procedure TfrmMain.DeleteBookExecute(Sender: TObject);
begin RemoveSelectedBooks(False); end;

procedure TfrmMain.DeleteCollectionExecute(Sender: TObject);
var
  CollectionID: Integer;
  deleteAction: TDeleteCollectionAction;
  CollectionInfoIterator: ICollectionInfoIterator;
  CollectionInfo: TCollectionInfo;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));

  deleteAction := AskDeleteCollectionAction;
  if deleteAction in [dcaDelete, dcaUnregister] then
  begin
    CollectionID := FCollection.CollectionID;

    PurgeDownloadsForCollection(CollectionID);
    CloseCollection;
    FSystemData.DeleteCollection(CollectionID, dcaDelete = deleteAction);

    CollectionInfoIterator := FSystemData.GetCollectionInfoIterator;
    if CollectionInfoIterator.Next(CollectionInfo) then
      Settings.ActiveCollection := CollectionInfo.ID
    else
      Settings.ActiveCollection := INVALID_COLLECTION_ID;

    InitCollection;
  end;

end;

procedure TfrmMain.miDeleteFilesClick(Sender: TObject);
begin RemoveSelectedBooks(True); end;



procedure TfrmMain.acBookAdd2FavoritesExecute(Sender: TObject);
begin
  if ActiveView = FavoritesView then
    DeleteBookFromGroup(Sender)
  else if FSystemData.ActivateGroup(FAVORITES_GROUP_ID) then
    AddBookToGroup(Sender);
end;

procedure TfrmMain.acBookRemoveFromGroupExecute(Sender: TObject);
begin
  if ActiveView = FavoritesView then DeleteBookFromGroup(Sender)
end;

procedure TfrmMain.acViewSetInfoPriorityExecute(Sender: TObject);
var Tree: TBookTree;
begin
  Settings.Fb2InfoPriority := not Settings.Fb2InfoPriority;
  SetBookInfoPriority(Settings.Fb2InfoPriority);
  if Settings.ShowInfoPanel and (ActiveView <> DownloadView) then
  begin
    GetActiveTree(Tree);
    if Assigned(Tree) and Assigned(Tree.FocusedNode) then
      tvBooksTreeChange(Tree, Tree.FocusedNode);
  end;
end;

procedure TfrmMain.Add2DownloadListExecute(Sender: TObject);
var
  Tree: TBookTree;

  BookNode: PVirtualNode;
  BookData: PBookRecord;

  DownloadNode: PVirtualNode;
  DownloadData: PDownloadData;
  Skipped: Integer;

  function BookInDownloadList(const BookKey: TBookKey): Boolean;
  var
    Node: PVirtualNode;
    Data: PDownloadData;
  begin
    Result := False;

    Node := tvDownloadList.GetFirst;
    while Assigned(Node) do
    begin
      Data := tvDownloadList.GetNodeData(Node);
      if (Data^.BookKey.IsSameAs(BookKey)) then
      begin
        Result := True;
        Break;
      end;

      Node := tvDownloadList.GetNext(Node);
    end;
  end;

begin
  Assert(Assigned(FCollection));
  if ActiveView = DownloadView then
  begin
    btnDeleteDownloadClick(Sender);
    Exit;
  end;

  GetActiveTree(Tree); Skipped := 0;

  BookNode := Tree.GetFirst;
  while Assigned(BookNode) do
  begin
    BookData := Tree.GetNodeData(BookNode);
    Assert(Assigned(BookData));
    if IsSelectedBookNode(BookNode, BookData) then
    begin
      if (Tree = tvBooksF) and not CatalogBookMatchesSaved(BookData^, False) then
      begin
        Inc(Skipped); BookNode := Tree.GetNext(BookNode); Continue;
      end;
      if CatalogBookAvailable(BookData^, False) and not (bpIsLocal in BookData^.BookProps) and (BookData^.BookKey.DatabaseID = FCollection.CollectionID) then
      begin
        if not BookInDownloadList(BookData^.BookKey) then
        begin
          DownloadNode := tvDownloadList.AddChild(nil);
          DownloadData := tvDownloadList.GetNodeData(DownloadNode);

          Initialize(DownloadData^);
          DownloadData^.BookKey := BookData^.BookKey;
          DownloadData^.Author := TAuthorsHelper.GetList(BookData^.Authors);
          DownloadData^.Title := BookData^.Title;
          // The persisted download list still uses a 32-bit optional size.
          if (BookData^.Size >= 0) and (BookData^.Size <= MaxInt) then
            DownloadData^.Size := Integer(BookData^.Size)
          else DownloadData^.Size := 0;
          DownloadData^.FileName := BookData^.GetBookFileName;
          DownloadData^.URL := Format(Settings.InpxURL + 'b/%s/get', [BookData^.LibID]);
          DownloadData^.State := dsWait;
          DownloadData^.HasExpectedIdentity := True;
          DownloadData^.ExpectedLibID := BookData^.LibID;
          DownloadData^.ExpectedPhysicalIdentity := ReaderBookPhysicalIdentity(BookData^);

        end;
      end;

      Tree.CheckState[BookNode] := csUncheckedNormal;
    end;
    BookNode := Tree.GetNext(BookNode);
  end;

  if Skipped > 0 then MHLShowInfo('Некоторые книги из группы больше не совпадают с каталогом. ' +
    'Записи, заметки и отметки выбора сохранены; скачивание для них пропущено.');
  UpdateDownloadCount;

  if Settings.AutoStartDwnld then
    btnStartDownloadClick(Sender);
end;

procedure TfrmMain.EditAuthorExecute(Sender: TObject);
var
  Data: PAuthorData;
begin
  if CompressionBlocksCatalogChange then Exit;
  Data := tvAuthors.GetNodeData(tvAuthors.GetFirstSelected);
  try
    frmEditAuthorData := TfrmEditAuthorData.Create(Self);
    with frmEditAuthorData do
    begin
      FirstName := Data.FirstName;
      LastName := Data.LastName;
      MidName := Data.MiddleName;
      if ShowModal = mrOK then
      begin
        Data.FirstName := FirstName;
        Data.LastName := LastName;
        Data.MiddleName := MidName;

        FCollection.UpdateAuthor(Data);
        QueueAlphabetRefresh;
        tvAuthors.RepaintNode(tvAuthors.GetFirstSelected);
      end;
    end;
  finally
    FreeAndNil(frmEditAuthorData);
  end;
end;

function TfrmMain.IsLibRusecEdit(const BookKey: TBookKey): Boolean;
var
  BookRecord: TBookRecord;
  URL: string;
  BookCollection: IBookCollection;
begin
  if BookKey.DatabaseID <> FCollection.CollectionID then
    BookCollection := FSystemData.GetCollection(BookKey.DatabaseID)
  else
    BookCollection := FCollection;

  Assert(Assigned(BookCollection));
  Result := False;
  if not isExternalCollection(BookCollection.CollectionCode) then Exit;
  BookCollection.GetBookRecord(BookKey,BookRecord,False);
  URL := BookCollection.GetEditURL(BookRecord.LibID);
  if URL='' then Exit;
  Result := True;
  if MHLShowWarning(Format(rstrGoToLibrarySite, [BookCollection.CollectionURL]), mbYesNo) = mrYes then
    SimpleShellExecute(Handle,URL);
end;

procedure TfrmMain.EditBookExecute(Sender: TObject);
var
  Tree: TBookTree;
  Data: PBookRecord;
  frmEditBook: TfrmEditBookInfo;
  BookCollection: IBookCollection;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  if (ActiveView = DownloadView) then
  begin
    MHLShowWarning(rstrNotFromDownloadsError);
    Exit;
  end;

  GetActiveTree(Tree);
  Data := SelectedBookForFileAction;
  if not Assigned(Data) then Exit;

  if not CatalogBookAvailable(Data^) then Exit;
  if (Tree = tvBooksF) and not CatalogBookMatchesSaved(Data^) then Exit;
  BookCollection := FSystemData.GetCollection(Data^.BookKey.DatabaseID);
  if not Assigned(BookCollection) then Exit;
  if Sender <> acEditBookMetadata then
  begin
    ShowBookInfoPage(Sender, Data);
    Exit;
  end;

  frmEditBook := TfrmEditBookInfo.Create(Application);
  try
    frmEditBook.Collection := BookCollection;

    if ActiveView = AuthorsView then
       FCollection.SetProperty(PROP_LAST_AUTHOR_BOOK, Data.BookKey.BookID);

    if ActiveView = SeriesView then
       FCollection.SetProperty(PROP_LAST_SERIES_BOOK, Data.BookKey.BookID);

    frmEditBook.OnReadBook := OnReadBookHandler;
    frmEditBook.OnGetBook := OnGetBookHandler;
    frmEditBook.OnSelectBook := OnSelectMetadataBookHandler;
    frmEditBook.OnUpdateBook := OnUpdateBookHandler;
    frmEditBook.OnUpdateBookFile := OnUpdateBookFileHandler;
    frmEditBook.OnHelp := OnHelpHandler;

    frmEditBook.ShowModal;
    if frmEditBook.SavedChanges then
    begin
      UpdatePositions;
      InitCollection;
    end;
  finally
    frmEditBook.Free;
  end;
end;

procedure TfrmMain.EditGenresExecute(Sender: TObject);
var
  NodeB: PVirtualNode;
  DataB: PBookRecord;
  Tree: TBookTree;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  if ActiveView = FavoritesView then
  begin
    MHLShowWarning(rstrUnableToEditBooksFromFavourites);
    Exit;
  end;

  if IsLibRusecEdit(CreateBookKey(0, FCollection.CollectionID)) then
    Exit;

  GetActiveTree(Tree);

  FillGenresTree(frmGenreTree.tvGenresTree, FCollection.GetGenreIterator(gmAll));

  if frmGenreTree.ShowModal = mrOk then
  begin
    NodeB := Tree.GetFirst;
    while Assigned(NodeB) do
    begin
      DataB := Tree.GetNodeData(NodeB);
      if (DataB^.nodeType = ntBookInfo) and not Tree.IsEffectivelyFiltered[NodeB] and
        ((Tree.CheckState[NodeB] = csCheckedNormal) or (Tree.Selected[NodeB])) then
      begin
        frmGenreTree.GetSelectedGenres(DataB^);

        FCollection.BeginBulkOperation;
        try
          FCollection.SetBookGenres(DataB.BookKey.BookID, DataB^.Genres, True);

          FCollection.EndBulkOperation(True);
        except
          FCollection.EndBulkOperation(False);
        end;
      end;
      Tree.RepaintNode(NodeB);
      NodeB := Tree.GetNext(NodeB);
    end;
    UpdatePositions;
    InitCollection;
  end;
end;

procedure TfrmMain.EditSeriesExecute(Sender: TObject);
var
  Tree: TBookTree;
  Data: PBookRecord;
  Node: PVirtualNode;
  S: string;
  SeriesID: Integer;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  if ActiveView = FavoritesView then
  begin
    MHLShowWarning(rstrUnableToEditBooksFromFavourites);
    Exit;
  end;

  GetActiveTree(Tree);
  Node := Tree.GetFirstSelected;
  Data := Tree.GetNodeData(Node);
  if not Assigned(Data) then
    Exit;

  if IsLibRusecEdit(Data^.BookKey) then
    Exit;



  S := Data^.Series;

  if Data^.nodeType = ntBookInfo then
  begin
    if InputQuery(rstrCreateMoveSeries, rstrTitle, S) then
    begin
      SeriesID := FCollection.FindOrCreateSeries(S);
      Node := Tree.GetFirst;
      while Assigned(Node) do
      begin
        Data := Tree.GetNodeData(Node);
        if not Tree.IsEffectivelyFiltered[Node] and
          ((Tree.CheckState[Node] = csCheckedNormal) or (Tree.Selected[Node])) then
          FCollection.SetSeriesID(Data^.BookKey, SeriesID);
        Node := Tree.GetNext(Node);
      end;

      FillAllBooksTree;
    end;
  end
  else if InputQuery(rstrEditSeries, rstrTitle, S) then
  begin
    if S = NO_SERIES_TITLE then
    begin
      FCollection.ChangeBookSeriesID(Data^.SeriesID, NO_SERIES_ID, FCollection.CollectionID);
      FillAllBooksTree;
    end
    else
    begin
      FCollection.SetSeriesTitle(Data^.SeriesID, S);
      Data^.Series := S;
      Tree.RepaintNode(Node);
    end;
  end;
end;

resourcestring
  rstrGroupExportDestination = 'Папка экспорта групп';
  rstrGroupExportDestinationUnavailable = 'Папка недоступна для записи: %s';

function TfrmMain.ChooseGroupExportDestination(ForcePrompt: Boolean): Boolean;
var
  Directory, ProbeName: string;
  ShellItem: IShellItem;
  GUID: TGUID;
  FileHandle: THandle;

  function CanWrite(const Path: string): Boolean;
  begin
    Result := False;
    if (Path = '') or IsShellPath(Path) or not DirectoryExists(Path) then
      Exit;
    CreateGUID(GUID);
    ProbeName := TPath.Combine(Path, '.mhl-export-check-' + GUIDToString(GUID));
    FileHandle := CreateFile(PChar(ProbeName), GENERIC_WRITE, 0, nil, CREATE_NEW,
      FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_DELETE_ON_CLOSE, 0);
    if FileHandle <> INVALID_HANDLE_VALUE then
    begin
      CloseHandle(FileHandle);
      Result := True;
    end;
  end;

begin
  Directory := Settings.GroupExportDir;
  if not ForcePrompt and CanWrite(Directory) then
    Exit(True);
  Result := False;
  if not GetFolderShellItem(Handle, rstrGroupExportDestination, Directory, ShellItem) then
    Exit;
  if not CanWrite(Directory) then
  begin
    MHLShowError(Format(rstrGroupExportDestinationUnavailable, [Directory]));
    Exit;
  end;
  Settings.GroupExportDir := Directory;
  Settings.SaveSettings;
  Result := True;
end;

procedure TfrmMain.ExportGroupMetabibExecute(Sender: TObject);
var
  Group: PGroupData;
  GroupID: Integer;
  Info: TMetabibExportResult;
begin
  if ActiveView <> FavoritesView then
    Exit;
  Group := tvGroups.GetNodeData(tvGroups.GetFirstSelected);
  if not Assigned(Group) then
    Exit;
  GroupID := Group^.GroupID;
  if not ChooseGroupExportDestination(False) then
    Exit;
  Info := ExportGroupCollection(GroupID, Settings.GroupExportDir);
  if (Info.Status = mesFailed) and (Info.ErrorText <> '') then
    MHLShowError(Info.ErrorText);
end;

procedure TfrmMain.GroupExportDestinationExecute(Sender: TObject);
begin
  ChooseGroupExportDestination(True);
end;

procedure TfrmMain.GroupExportMetabibUpdate(Sender: TObject);
begin
  if InternalUpdateGroupAction(acGroupExportMetabib) then
    Exit;
  acGroupExportMetabib.Enabled := tvGroups.GetFirstSelected() <> nil;
end;

procedure TfrmMain.AddGroupExecute(Sender: TObject);
var
  GroupName: string;
begin
  if NewGroup(GroupName) then
  begin
    if FSystemData.AddGroup(GroupName) then
    begin
      CreateGroupsMenu;
      FillGroupsList(tvGroups, FSystemData.GetGroupIterator, FLastGroupID);
    end
    else
      MHLShowError(rstrGroupAlreadyExists);
  end;
end;

procedure TfrmMain.RenameGroupExecute(Sender: TObject);
var
  Data: PGroupData;
  GroupName: string;
begin
  Data := tvGroups.GetNodeData(tvGroups.GetFirstSelected());
  if not Assigned(Data) or not Data^.CanDelete then
    Exit;

  GroupName := Data^.Text;

  if EditGroup(GroupName) then
  begin
    if FSystemData.RenameGroup(Data^.GroupID, GroupName) then
    begin
      CreateGroupsMenu;
      FillGroupsList(tvGroups, FSystemData.GetGroupIterator, FLastGroupID);
    end
    else
      MHLShowError(rstrGroupAlreadyExists);
  end;
end;

function TfrmMain.ConfirmGroupChange(const Group: TGroupData; Remove: Boolean): Boolean;
var Count: Integer; Prompt, Action: string; Dialog: TTaskDialog; Button: TTaskDialogButtonItem;
begin
  Count := FSystemData.GroupBookCount(Group.GroupID);
  if Count = 0 then Exit(True);
  if Remove then
  begin
    Action := 'Удалить группу';
    Prompt := Format('Удалить группу «%s»?', [Group.Text]);
  end
  else
  begin
    Action := 'Очистить группу';
    Prompt := Format('Убрать все книги из группы «%s»? Группа останется.', [Group.Text]);
  end;
  Dialog := TTaskDialog.Create(Self);
  try
    Dialog.Caption := 'Группы книг';
    Dialog.Title := Prompt;
    Dialog.Text := Format('Всего книг в группе — %d, включая скрытые фильтрами.', [Count]) +
      sLineBreak + 'Книги останутся в каталоге и на диске.';
    Dialog.Flags := [tfAllowDialogCancellation];
    Dialog.CommonButtons := [];
    Button := TTaskDialogButtonItem(Dialog.Buttons.Add);
    Button.Caption := Action; Button.ModalResult := mrYes;
    Button := TTaskDialogButtonItem(Dialog.Buttons.Add);
    Button.Caption := 'Отмена'; Button.ModalResult := mrCancel; Button.Default := True;
    Result := Dialog.Execute(Handle) and (Dialog.ModalResult = mrYes);
  finally Dialog.Free; end;
end;

procedure TfrmMain.DeleteGroupExecute(Sender: TObject);
var
  Data: PGroupData;
  Group: TGroupData;
begin
  Data := tvGroups.GetNodeData(tvGroups.GetFirstSelected());
  if not Assigned(Data) then
    Exit;

  Group := Data^;
  if Group.CanDelete then
  begin
    if not ConfirmGroupChange(Group, True) then Exit;
    FSystemData.DeleteGroup(Group.GroupID);

    CreateGroupsMenu;
    FillGroupsList(tvGroups, FSystemData.GetGroupIterator, FLastGroupID);
  end
  else
    MHLShowError(rstrUnableDeleteBuiltinGroupError);
end;

procedure TfrmMain.ClearGroupExecute(Sender: TObject);
var
  GroupData: PGroupData;
  Group: TGroupData;
  SavedCursor: TCursor;
begin
  GroupData := tvGroups.GetNodeData(tvGroups.GetFirstSelected());
  if not Assigned(GroupData) then
    Exit;
  Group := GroupData^;
  if not ConfirmGroupChange(Group, False) then Exit;

  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    FSystemData.ClearGroup(Group.GroupID);

    Exclude(FLoadedBookViews, FavoritesView);

    if ActiveView = FavoritesView then EnsureActiveBookViewLoaded;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.ChangeToolbarVisability(ToolBars: array of TWinControl; ToolBar: TWinControl; ShowToolbar: Boolean);
var
  BarTop: Integer;
  i: Integer;
begin
  DisableAlign;
  try
    if ShowToolbar then
    begin
      // Располагаем текущий тулбар под первым видимым старшим
      // а все видимые младшие сдвигаем на 1 ниже
      BarTop := 0;
      for i := 0 to High(ToolBars) do
      begin
        if ToolBars[i] = ToolBar then
          Break;
        if ToolBars[i].Visible then
          BarTop := ToolBars[i].BoundsRect.Bottom;
      end;

      ToolBar.Top := BarTop;

      for i := High(ToolBars) downto 0 do
      begin
        if ToolBars[i] = ToolBar then
          Break;
        if ToolBars[i].Visible then
          ToolBars[i].Top := ToolBars[i].Top + 1;
      end;
    end;
    ToolBar.Visible := ShowToolbar;
  finally
    EnableAlign;
  end;
  UpdateThemeToolbar;
end;

procedure TfrmMain.CreateCompactAlphabets;
  function BuildBar(Source: TToolBar; const ControlName: string): TToolBar;
  begin
    Result := TToolBar.Create(Self);
    Result.Name := ControlName;
    Result.Visible := False;
    Result.Parent := Source.Parent;
    Result.Align := alTop;
    Result.AlignWithMargins := True;
    Result.ShowCaptions := True;
    Result.List := True;
    Result.Font.Assign(Source.Font);
    Result.ButtonWidth := Source.ButtonWidth;
    Result.ButtonHeight := Source.ButtonHeight;
    Result.Constraints.MinHeight := Source.Constraints.MinHeight;
    Result.DrawingStyle := Source.DrawingStyle;
    Result.Wrapable := False;
    Result.DisableAlign;
    try
      for var Letter in ALPHA_FILTER_ALL + ALPHA_FILTER_NON_ALPHA + CYRILLIC_ALPHABET + LATIN_ALPHABET do
      begin
        var Button := TToolButton.Create(Result);
        Button.Left := Result.ButtonCount * Result.ButtonWidth;
        Button.Caption := Letter;
        Button.ImageIndex := -1;
        Button.OnClick := Source.Buttons[0].OnClick;
        Button.Parent := Result;
      end;
    finally Result.EnableAlign; end;
    Result.Wrapable := True;
    Result.AutoSize := True;
  end;
begin
  FCompactAuthors := BuildBar(tbarAuthorsRus, 'CompactAuthorAlphabet');
  FCompactSeries := BuildBar(tbarSeriesRus, 'CompactSeriesAlphabet');
  FCompactAlphabetItem := TMenuItem.Create(Self);
  FCompactAlphabetItem.Name := 'miCompactAlphabet';
  FCompactAlphabetItem.Caption := 'Компактный алфавит';
  FCompactAlphabetItem.Hint := 'Показывать буквы с данными в общей строке для обоих языков';
  FCompactAlphabetItem.OnClick := ToggleCompactAlphabet;
  miShowEngAlphabet.Parent.Insert(miShowEngAlphabet.MenuIndex + 1, FCompactAlphabetItem);
  FAlphabetTimer := TTimer.Create(Self);
  FAlphabetTimer.Enabled := False;
  FAlphabetTimer.Interval := 100;
  FAlphabetTimer.OnTimer := AlphabetTimer;
end;

procedure TfrmMain.UpdateAlphabets;
  procedure Apply(Bar, Russian, English: TToolBar; Last: TToolButton; const Letters: string);
  var Letter: string; ShowLetter: Boolean;
  begin
    Bar.Parent.DisableAlign;
    try
      Russian.Visible := Settings.ShowRusBar and not Settings.CompactAlphabet;
      English.Visible := Settings.ShowEngBar and not Settings.CompactAlphabet;
      Bar.Visible := Settings.CompactAlphabet and (Settings.ShowRusBar or Settings.ShowEngBar);
      if not Bar.Visible then
      begin
        SyncLetter(Russian, Last.Caption);
        SyncLetter(English, Last.Caption);
        Exit;
      end;
      Bar.DisableAlign;
      try
        for var I := 0 to Bar.ButtonCount - 1 do
        begin
          Letter := Bar.Buttons[I].Caption;
          ShowLetter := (Letter = ALPHA_FILTER_ALL) or (Letter = ALPHA_FILTER_NON_ALPHA) or
            (((Settings.ShowRusBar and (Pos(Letter, CYRILLIC_ALPHABET) > 0)) or
              (Settings.ShowEngBar and (Pos(Letter, LATIN_ALPHABET) > 0))) and
              (not FAlphabetReady or (Pos(Letter, Letters) > 0)));
          Bar.Buttons[I].Visible := ShowLetter;
        end;
        SyncLetter(Bar, Last.Caption);
      finally Bar.EnableAlign; end;
    finally Bar.Parent.EnableAlign; end;
  end;
begin
  FCompactAlphabetItem.Checked := Settings.CompactAlphabet;
  Apply(FCompactAuthors,tbarAuthorsRus,tbarAuthorsEng,FLastLetterA,FAuthorLetters);
  Apply(FCompactSeries,tbarSeriesRus,tbarSeriesEng,FLastLetterS,FSeriesLetters);
end;

procedure TfrmMain.ToggleCompactAlphabet(Sender: TObject);
begin
  Settings.CompactAlphabet := not Settings.CompactAlphabet;
  UpdateAlphabets;
  if Settings.CompactAlphabet then QueueAlphabetRefresh else StopAlphabetRefresh;
end;

procedure TfrmMain.QueueAlphabetRefresh;
begin
  if not Settings.CompactAlphabet or not Assigned(FAlphabetTimer) or not Assigned(FCollection) then Exit;
  FAlphabetPending := True;
  if Assigned(FAlphabetWorker) then FAlphabetWorker.Terminate;
  FAlphabetTimer.Enabled := True;
end;

procedure TfrmMain.StopAlphabetRefresh;
begin
  if Assigned(FAlphabetTimer) then FAlphabetTimer.Enabled := False;
  FAlphabetReady := False;
  FAlphabetPending := False;
  if Assigned(FAlphabetWorker) then FAlphabetWorker.Terminate;
  FreeAndNil(FAlphabetWorker);
end;

procedure TfrmMain.AlphabetTimer(Sender: TObject);
begin
  if FInvisible or FFormBusy or FBookListLoading or FStartupLoading then Exit;
  if Assigned(FAlphabetWorker) then
  begin
    if not FAlphabetWorker.Finished then Exit;
    if not FAlphabetPending then
    begin
      FAlphabetReady := not Assigned(FAlphabetWorker.FatalException);
      FAuthorLetters := FAlphabetWorker.AuthorLetters;
      FSeriesLetters := FAlphabetWorker.SeriesLetters;
    end;
    FreeAndNil(FAlphabetWorker);
  end;
  FAlphabetTimer.Enabled := False;
  if FAlphabetPending and Settings.CompactAlphabet and Assigned(FCollection) then
  begin
    FAlphabetPending := False;
    try
      FAlphabetWorker := TAlphabetLoader.Create(
        FSystemData.GetCollectionInfo(FCollection.CollectionID).DBFileName, Settings.TempPath,
        FCollection.GetHideDeleted, FCollection.GetShowLocalOnly);
      FAlphabetWorker.Start;
      FAlphabetTimer.Enabled := True;
      Exit;
    except
      FreeAndNil(FAlphabetWorker);
      FAlphabetReady := False;
    end;
  end;
  UpdateAlphabets;
end;

procedure TfrmMain.ShowRusAlphabetUpdate(Sender: TObject);
begin
  acShowRusAlphabet.Checked := Settings.ShowRusBar;
end;

procedure TfrmMain.ShowRusAlphabetExecute(Sender: TObject);
begin
  Settings.ShowRusBar := not Settings.ShowRusBar;
  UpdateAlphabets;
end;

procedure TfrmMain.ShowEngAlphabetUpdate(Sender: TObject);
begin
  acShowEngAlphabet.Checked := Settings.ShowEngBar;
end;

procedure TfrmMain.ShowEngAlphabetExecute(Sender: TObject);
begin
  Settings.ShowEngBar := not Settings.ShowEngBar;
  UpdateAlphabets;
end;

procedure TfrmMain.ShowEditToolbarUpdate(Sender: TObject);
begin
  acShowEditToolbar.Checked := Settings.EditToolBarVisible;
end;

procedure TfrmMain.ShowEditToolbarExecute(Sender: TObject);
begin
  Settings.EditToolBarVisible := not Settings.EditToolBarVisible;
  ChangeToolbarVisability(FMainBars, tlbrEdit, Settings.EditToolBarVisible);
end;

procedure TfrmMain.ShowMainToolbarUpdate(Sender: TObject);
begin
  acShowMainToolbar.Checked := Settings.ShowToolbar;
end;

procedure TfrmMain.ShowMainToolbarExecute(Sender: TObject);
begin
  Settings.ShowToolbar := not Settings.ShowToolbar;
  ChangeToolbarVisability(FMainBars, tlbrMain, Settings.ShowToolbar);
end;

procedure TfrmMain.ShowStatusbarUpdate(Sender: TObject);
begin
  acShowStatusbar.Checked := Settings.ShowStatusBar;
end;

procedure TfrmMain.ShowStatusbarExecute(Sender: TObject);
begin
  Settings.ShowStatusBar := not Settings.ShowStatusBar;
  StatusBar.Visible := Settings.ShowStatusBar;
end;

procedure TfrmMain.ShowBookInfoPanelUpdate(Sender: TObject);
begin
  acShowBookInfoPanel.Checked := Settings.ShowInfoPanel;
end;

procedure TfrmMain.ShowBookInfoPanelExecute(Sender: TObject);
var
  Tree: TBookTree;
begin
  Settings.ShowInfoPanel := not Settings.ShowInfoPanel;
  SetInfoPanelVisible(Settings.ShowInfoPanel);

  if Settings.ShowInfoPanel and (ActiveView <> DownloadView) then
  begin
    GetActiveTree(Tree);
    if Assigned(Tree) and Assigned(Tree.FocusedNode) then
      tvBooksTreeChange(Tree, Tree.FocusedNode);
  end;
end;

procedure TfrmMain.ShowBookCoverExecute(Sender: TObject);
var
  Tree: TBookTree;
begin
  Settings.ShowBookCover := not Settings.ShowBookCover;
  SetShowBookCover(Settings.ShowBookCover);

  if Settings.ShowInfoPanel and Settings.ShowBookCover and (ActiveView <> DownloadView) then
  begin
    GetActiveTree(Tree);
    if Assigned(Tree) and Assigned(Tree.FocusedNode) then
      tvBooksTreeChange(Tree, Tree.FocusedNode);
  end;
end;

procedure TfrmMain.ShowBookCoverUpdate(Sender: TObject);
begin
  acShowBookCover.Checked := Settings.ShowBookCover;
  acShowBookCover.Enabled := Settings.ShowInfoPanel;
end;

procedure TfrmMain.ShowBookAnnotationExecute(Sender: TObject);
var
  Tree: TBookTree;
begin
  Settings.ShowBookAnnotation := not Settings.ShowBookAnnotation;
  SetShowBookAnnotation(Settings.ShowBookAnnotation);

  if Settings.ShowInfoPanel and Settings.ShowBookAnnotation and (ActiveView <> DownloadView) then
  begin
    GetActiveTree(Tree);
    if Assigned(Tree) and Assigned(Tree.FocusedNode) then
      tvBooksTreeChange(Tree, Tree.FocusedNode);
  end;
end;

procedure TfrmMain.ShowBookAnnotationUpdate(Sender: TObject);
begin
  acShowBookAnnotation.Checked := Settings.ShowBookAnnotation;
  acShowBookAnnotation.Enabled := Settings.ShowInfoPanel;
end;

procedure TfrmMain.BookSetRateExecute(Sender: TObject);
var
  NewRate: Integer;
begin
  Assert(Assigned(FCollection));
  if Sender = acBookSetRate1 then
    NewRate := 1
  else if Sender = acBookSetRate2 then
    NewRate := 2
  else if Sender = acBookSetRate3 then
    NewRate := 3
  else if Sender = acBookSetRate4 then
    NewRate := 4
  else if Sender = acBookSetRate5 then
    NewRate := 5
  else
    NewRate := 0;

  ProcessNodes(
    procedure (Tree: TBookTree; Node: PVirtualNode)
    var
      Data: PBookRecord; Changed: TBookRecord;
    begin
      Data := Tree.GetNodeData(Node);
      if Assigned(Data) and (Data^.nodeType = ntBookInfo) then
      begin
        if Tree = tvBooksF then
        begin
          Changed := Data^; Changed.Rate := NewRate;
          if TryStoreReaderBookPersonal(FSystemData.GetCollection(Data^.BookKey.DatabaseID), FSystemData,
            Changed, [bpfRate]) <> rpwRejected then
          begin Data^.Rate := NewRate; Tree.InvalidateNode(Node); end
          else MHLShowInfo('Не удалось подтвердить личную карточку книги. Оценка не изменена.');
          Exit;
        end;
        FCollection.SetRate(Data^.BookKey, NewRate);
        UpdateNodes(
          Data^.BookKey,
          procedure(BookData: PBookRecord)
          begin
            Assert(Assigned(BookData));
            BookData^.Rate := NewRate;
          end
        );
      end;
    end
  );
end;

procedure TfrmMain.UpdateBookAction(Sender: TObject);
var Tree: TBookTree; Node: PVirtualNode; Data: PBookRecord; Available: Boolean;
begin
  GetActiveTree(Tree); Available:=False;
  if Assigned(Tree) and (Tree.VisibleCount>0) then
  begin
    // Action updates run repeatedly during idle and after every selection.
    // A focused visible book already answers the question; enumerating all
    // checked nodes here scanned the entire loaded catalogue six times.
    Node:=Tree.FocusedNode;
    if Assigned(Node) and not Tree.IsEffectivelyFiltered[Node] then
    begin
      Data:=Tree.GetNodeData(Node); Available:=Assigned(Data) and (Data.NodeType=ntBookInfo);
    end;
    if not Available then
    begin
      // A group or empty focus still permits operations on checked books.
      // Reuse that answer until checks, filters or rows actually change.
      if not FBookActionCached or (FBookActionTree<>Tree) or
        (FBookActionVersion<>Tree.ActionVersion) then
      begin
        Node:=Tree.GetFirstChecked;
        while Assigned(Node) do
        begin
          Data:=Tree.GetNodeData(Node);
          if not Tree.IsEffectivelyFiltered[Node] and Assigned(Data) and (Data.NodeType=ntBookInfo) then
          begin Available:=True; Break; end;
          Node:=Tree.GetNextChecked(Node);
        end;
        FBookActionTree:=Tree; FBookActionVersion:=Tree.ActionVersion;
        FBookActionAvailable:=Available; FBookActionCached:=True;
      end
      else Available:=FBookActionAvailable;
    end;
  end;
  (Sender as TAction).Enabled:=Available;
end;

procedure TfrmMain.SavePresetUpdate(Sender: TObject);
begin
  acSavePreset.Enabled := Assigned(FPresets) and (Trim(cbPresetName.Text) <> '');
end;

procedure TfrmMain.DeletePresetUpdate(Sender: TObject);
begin
  acDeletePreset.Enabled := Assigned(FPresets) and
    (SearchPresetIndex(cbPresetName.Text) >= 0);
end;

procedure TfrmMain.UpdateAllEditActions;
begin
  UpdateEditAction(acEditAuthor);
  UpdateEditAction(acEditSerie);
  UpdateEditAction(acEditGenre);

  tbtnAutoFBD.Visible := IsPrivate and not IsFB2;
  tbtnFBD.Visible := IsPrivate and not IsFB2;

  ChangeToolbarVisability(FMainBars, tlbrEdit, Settings.EditToolBarVisible);
end;

function TfrmMain.UpdateEditAction(Action: TAction): Boolean;
begin
  if not Assigned(FCollection) then
  begin
    Action.Enabled := False;
    Action.Visible := False;
    Exit(False);
  end;
  Result := isPrivateCollection(FCollection.CollectionCode);

  if Result then
    Action.Enabled := True;

  Action.Visible := Result;
end;

procedure TfrmMain.EditAuthorUpdate(Sender: TObject);
var
  Data: PAuthorData;
begin
  if UpdateEditAction(acEditAuthor) then
    Exit;

  if ActiveView <> AuthorsView then
  begin
    acEditAuthor.Enabled := False;
    Exit;
  end;

  Data := tvAuthors.GetNodeData(tvAuthors.GetFirstSelected);
  acEditAuthor.Enabled := Assigned(Data);
end;

procedure TfrmMain.EditSerieUpdate(Sender: TObject);
var
  Data: PSeriesData;
begin
  if UpdateEditAction(acEditSerie) then
    Exit;

  if ActiveView <> SeriesView then
  begin
    acEditSerie.Enabled := False;
    Exit;
  end;

  Data := tvSeries.GetNodeData(tvSeries.GetFirstSelected);
  acEditSerie.Enabled := Assigned(Data);
end;

procedure TfrmMain.EditGenreUpdate(Sender: TObject);
var
  Data: PGenreData;
begin
  if UpdateEditAction(acEditGenre) then
    Exit;

  if ActiveView <> GenresView then
  begin
    acEditGenre.Enabled := False;
    Exit;
  end;

  Data := tvGenres.GetNodeData(tvGenres.GetFirstSelected);
  acEditGenre.Enabled := Assigned(Data);
end;

function TfrmMain.InternalUpdateGroupAction(Action: TAction): Boolean;
begin
  Result := ActiveView <> FavoritesView;
  if Result then
    Action.Enabled := False;
end;

procedure TfrmMain.AddGroupUpdate(Sender: TObject);
begin
  if InternalUpdateGroupAction(acGroupCreate) then
    Exit;

  acGroupCreate.Enabled := True;
end;

procedure TfrmMain.EditGroupUpdate(Sender: TObject);
var
  Data: PGroupData;
begin
  if InternalUpdateGroupAction(Sender as TAction) then
    Exit;

  Data := tvGroups.GetNodeData(tvGroups.GetFirstSelected);
  (Sender as TAction).Enabled := Assigned(Data) and Data^.CanDelete;
end;

procedure TfrmMain.ClearGroupUpdate(Sender: TObject);
var
  Data: PGroupData;
begin
  if InternalUpdateGroupAction(acGroupClear) then
    Exit;

  Data := tvGroups.GetNodeData(tvGroups.GetFirstSelected);
  acGroupClear.Enabled := Assigned(Data);
end;

procedure TfrmMain.AddBookToGroup(Sender: TObject);
var
  Tree: TBookTree;
  booksToProcess: Integer;
  booksProcessed: Integer;
  GroupID: Integer;
  GroupData: PGroupData;
  SavedCursor: TCursor;
begin
  Assert(Assigned(FCollection));
  GetActiveTree(Tree);
  Assert(Assigned(Tree));

  booksToProcess := Tree.CheckedCount;
  if Assigned(Tree.FocusedNode) and (Tree.CheckState[Tree.FocusedNode] <> csCheckedNormal) then
    Inc(booksToProcess);
  if booksToProcess = 0 then
    Exit;
  booksProcessed := 0;

  if Sender is TMenuItem then
    GroupID := (Sender as TMenuItem).Tag
  else
    GroupID := FAVORITES_GROUP_ID;

  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    StatusMessage := rstrAddingBookToGroup;
    StatusProgress := 0;
    ShowStatusProgress := True;
    try
      ProcessNodes(
        procedure (Tree: TBookTree; Node: PVirtualNode)
        var
          Data: PBookRecord;
        begin
          Data := Tree.GetNodeData(Node);
          if Assigned(Data) and (Data^.nodeType = ntBookInfo) then
          begin
            FCollection.AddBookToGroup(Data^.BookKey, GroupID);
            Tree.CheckState[Node] := csUncheckedNormal;
            Inc(booksProcessed);
            StatusProgress := booksProcessed * 100 div booksToProcess;
          end;
        end
      );
    finally
      ShowStatusProgress := False;
    end;
  finally
    Screen.Cursor := SavedCursor;
  end;

  // если выделенная группа совпадает с той, куда добавляем книги, нужно перерисовать список
  GroupData := tvGroups.GetNodeData(tvGroups.GetFirstSelected);
  if Assigned(GroupData) and (GroupData^.GroupID = GroupID) then
  begin
    Exclude(FLoadedBookViews, FavoritesView);
    if ActiveView = FavoritesView then EnsureActiveBookViewLoaded;
  end;
end;

procedure TfrmMain.DeleteBookFromGroup(Sender: TObject);
var
  GroupData: PGroupData;
  booksToProcess: Integer;
  booksProcessed: Integer;
  SavedCursor: TCursor;
begin
  Assert(ActiveView = FavoritesView);

  booksToProcess := tvBooksF.CheckedCount;
  if Assigned(tvBooksF.FocusedNode) and (tvBooksF.CheckState[tvBooksF.FocusedNode] <> csCheckedNormal) then
    Inc(booksToProcess);
  if booksToProcess = 0 then
    Exit;
  booksProcessed := 0;

  GroupData := tvGroups.GetNodeData(tvGroups.GetFirstSelected);
  if not Assigned(GroupData) then
    Exit;

  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    StatusMessage := rstrRemovingBookFromGroup;
    StatusProgress := 0;
    ShowStatusProgress := True;
    try
      ProcessNodes(
        procedure (Tree: TBookTree; Node: PVirtualNode)
        var
          Data: PBookRecord;
        begin
          Data := Tree.GetNodeData(Node);
          if Assigned(Data) and (Data^.nodeType = ntBookInfo) then
          begin
            FSystemData.DeleteFromGroup(Data.BookKey, GroupData^.GroupID);

            Inc(booksProcessed);
            StatusProgress := booksProcessed * 100 div booksToProcess;
          end;
        end
      );

      FSystemData.RemoveUnusedBooks;

      Exclude(FLoadedBookViews, FavoritesView);

      if ActiveView = FavoritesView then EnsureActiveBookViewLoaded;
    finally
      ShowStatusProgress := False;
    end;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.miAddToSearchClick(Sender: TObject);
var
  Node: PVirtualNode;
  Data: PAuthorData;
  Expression, AuthorCondition: string;
  QueryMode: TSearchQueryMode;
  Added: Boolean;
begin
  if ActiveView <> AuthorsView then Exit;

  Node := tvAuthors.GetFirstSelected;
  if not Assigned(Node) then Exit;
  Expression := edFFullName.Text;
  QueryMode := sqmLegacy;
  if Assigned(FSearchMode) then QueryMode := FSearchMode.Mode;
  if Trim(Expression) <> '' then
  begin
    if QueryMode = sqmText then
      Expression := PrepareSearchQuery(Expression, False, sqmText)
    else if QueryMode = sqmLegacy then
      Expression := PrepareQuery(Expression, True);
    Expression := '(' + Expression + ')';
  end
  else Expression := '';
  Added := False;
  while Assigned(Node) do
  begin
    Data := tvAuthors.GetNodeData(Node);
    if Assigned(Data) then
    begin
      AuthorCondition := '="' + StringReplace(Data^.GetFullName, '"', '""', [rfReplaceAll]) + '"';
      if Expression = '' then Expression := AuthorCondition
      else Expression := Expression + ' OR' + CRLF + AuthorCondition;
      Added := True;
    end;
    Node := tvAuthors.GetNextSelected(Node);
  end;
  if Added then
  begin
    edFFullName.Text := Expression;
    if Assigned(FSearchMode) then FSearchMode.Mode := sqmExpression;
  end;
end;

procedure TfrmMain.QuickSearchExecute(Sender: TObject);
begin
  CatalogSearchUpdate(acToolsQuickSearch);
  if not acToolsQuickSearch.Enabled then Exit;
  unit_Utils.LocateBook;
end;

procedure TfrmMain.CatalogSearchUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := Assigned(FCollection) and
    not (FStartupLoading or FBookListLoading or FFormBusy);
end;

procedure TfrmMain.CatalogSearchExecute(Sender: TObject);
begin
  CatalogSearchUpdate(acCatalogSearch);
  if not acCatalogSearch.Enabled then Exit;
  if ActiveView<>SearchView then
  begin
    Inc(FBookInfoUpdateCount);
    try ActivateView(SearchView);
    finally Dec(FBookInfoUpdateCount); end;
    pgControlChange(nil);
  end;
  ctpBook.Collapsed:=False;
  if edFTitle.CanFocus then
  begin
    edFTitle.SetFocus;
    edFTitle.SelectAll;
  end;
end;

procedure TfrmMain.ImportSelectedBookUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := Assigned(FCollection) and isLocalCollection(FCollection.CollectionCode) and
    not FFormBusy and not FStartupLoading and not FBookListLoading and
    not Assigned(FBookCompressionOperation) and not FCompressionNeedsRecovery;
end;

procedure TfrmMain.ImportSelectedBookExecute(Sender: TObject);
begin
  ImportSelectedBookUpdate(acImportSelectedBook);
  if acImportSelectedBook.Enabled then
    SelectFilesForCollectionImport(FCollection.CollectionID);
end;

procedure TfrmMain.SelectFilesForCollectionImport(CollectionID: Integer);
begin
  if not Assigned(FCollection) or (FCollection.CollectionID <> CollectionID) then Exit;
  ImportBooksFromFiles(nil,CollectionID);
end;

procedure TfrmMain.ImportBooksFromFiles(const FileNames: TArray<string>; CollectionID: Integer);
var
  Committed: Boolean;
  Dialog: TfrmBookImport;
begin
  if CompressionBlocksCatalogChange then Exit;
  if not Assigned(FCollection) or (FCollection.CollectionID<>CollectionID) then Exit;
  if not isLocalCollection(FCollection.CollectionCode) or
    IsPackedCollectionCatalog(FCollection.GetProperty(PROP_DATAFILE)) then
  begin
    MHLShowInfo('Добавление файлов и папок доступно для обычных локальных коллекций.');
    Exit;
  end;
  Dialog := TfrmBookImport.CreateForCollection(Self,
    FSystemData.GetCollectionInfo(CollectionID),FileNames);
  FFormBusy := True;
  try
    UpdatePositions;
    Dialog.ShowModal;
    // Closing the report via the window button also commits successful files.
    Committed := Dialog.Committed;
  finally
    FFormBusy := False;
    Dialog.Free;
  end;
  if Committed then
  begin
    NotifyFavoriteCatalogChanged(TArray<Integer>.Create(CollectionID));
    InitCollection;
    QueueCollectionCompressionOffer(CollectionID);
  end;
end;

procedure TfrmMain.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.ExStyle := Params.ExStyle or WS_EX_ACCEPTFILES;
end;

procedure TfrmMain.WMDropFiles(var Message: TWMDropFiles);
begin
  Message.Result := 0;
  try
    QueueExplorerImport(ReadDroppedImportFiles(Message.Drop));
  finally
    DragFinish(Message.Drop);
  end;
end;

procedure TfrmMain.ExplorerFilesDragOver(Sender: TBaseVirtualTree; Source: TObject; Shift: TShiftState;
  State: TDragState; Pt: TPoint; Mode: TDropMode; var Effect: Integer; var Accept: Boolean);
begin
  if Assigned(Source) or (State = dsDragLeave) then Exit;
  Accept := ExplorerDropHasFiles(Sender.DragManager.DataObject);
  if Accept then Effect := DROPEFFECT_COPY;
end;

procedure TfrmMain.ExplorerFilesDragDrop(Sender: TBaseVirtualTree; Source: TObject; DataObject: TVTDragDataObject;
  Formats: TFormatArray; Shift: TShiftState; Pt: TPoint; var Effect: Integer; Mode: TDropMode);
begin
  if Assigned(Source) then Exit;
  if QueueExplorerImport(ReadExplorerDropData(DataObject)) then
    Effect := DROPEFFECT_COPY
  else
    Effect := DROPEFFECT_NONE;
end;

function TfrmMain.QueueExplorerImport(const FileNames: TArray<string>): Boolean;
begin
  Result := not (csDestroying in ComponentState) and (Length(FExplorerImportFiles) = 0) and
    (Length(FileNames) > 0);
  if not Result then Exit;
  if not Assigned(FExplorerImportTimer) then
  begin
    FExplorerImportTimer := TTimer.Create(Self);
    FExplorerImportTimer.Enabled := False;
    FExplorerImportTimer.Interval := 150;
    FExplorerImportTimer.OnTimer := ExplorerImportTick;
  end;
  FExplorerImportFiles := Copy(FileNames);
  FExplorerImportTimer.Enabled := True;
end;

function TfrmMain.ReceiveExplorerImport(var Message: TMessage): Boolean;
var FileNames: TArray<string>;
begin
  Result := ReadExplorerImport(Message, FileNames);
  if not Result then Exit;
  Message.Result := 0;
  if QueueExplorerImport(FileNames) then Message.Result := EXPLORER_IMPORT_ACK;
end;

procedure TfrmMain.ExplorerImportTick(Sender: TObject);
var
  FileNames: TArray<string>;
begin
  if FStartupLoading or FFormBusy or FBookListLoading or
    Assigned(FBookCompressionOperation) or FCompressionNeedsRecovery or
    (Application.ModalLevel > 0) or not Enabled then Exit;
  FExplorerImportTimer.Enabled := False;
  FileNames := FExplorerImportFiles;
  FExplorerImportFiles := nil;
  Application.Restore;
  BringToFront;
  if not Assigned(FCollection) or not isLocalCollection(FCollection.CollectionCode) or
    IsPackedCollectionCatalog(FCollection.GetProperty(PROP_DATAFILE)) then
  begin
    MHLShowWarning('Чтобы добавить файлы из Проводника, откройте обычную локальную коллекцию и повторите действие.');
    Exit;
  end;
  ImportBooksFromFiles(FileNames, FCollection.CollectionID);
end;

procedure TfrmMain.ExplorerImportShortcutClick(Sender: TObject);
begin
  try
    if ToggleExplorerImportShortcut then
      MHLShowInfo('В Проводнике откройте «Отправить → Добавить в HomeLibre». '+
        'Повторное нажатие этой команды в HomeLibre уберёт ярлык.')
    else
      MHLShowInfo('Ярлык «Добавить в HomeLibre» убран из меню «Отправить».');
  except
    on E: Exception do MHLShowError('Не удалось изменить ярлык Проводника. '+E.Message);
  end;
end;

procedure TfrmMain.ImportFb2Execute(Sender: TObject);
var CommittedChanges: Boolean;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  var CollectionID:=FCollection.CollectionID;
  unit_Import.ImportFB2(CollectionID, afZip, CommittedChanges);
  if CommittedChanges then NotifyFavoriteCatalogChanged(TArray<Integer>.Create(CollectionID));

  InitCollection;
  if CommittedChanges then QueueCollectionCompressionOffer(CollectionID);
end;

procedure TfrmMain.ImportFb2Update(Sender: TObject);
var
  Action: TAction;
begin
  Assert(Sender is TAction);

  Action := Sender as TAction;
  Action.Visible := IsPrivate;
  Action.Enabled := Action.Visible;
end;

procedure TfrmMain.ImportFBDExecute(Sender: TObject);
var CommittedChanges: Boolean;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  var CollectionID:=FCollection.CollectionID;
  unit_Import.ImportFBD(CollectionID, CommittedChanges);
  if CommittedChanges then NotifyFavoriteCatalogChanged(TArray<Integer>.Create(CollectionID));

  InitCollection;
  if CommittedChanges then QueueCollectionCompressionOffer(CollectionID);
end;

function TfrmMain.CatalogBookAvailable(const Book: TBookRecord; Notify: Boolean): Boolean;
begin
  Result := Book.BookKey.BookID > 0;
  if not Result and Notify then
    MHLShowInfo('Книга больше не найдена в каталоге. Заметки и запись в группе сохранены.');
end;

function TfrmMain.CatalogBookMatchesSaved(const Book: TBookRecord; Notify: Boolean): Boolean;
begin
  Result := False;
  try
    Result := ReaderBookMatchesCatalog(FSystemData.GetCollection(Book.BookKey.DatabaseID), Book);
  except on E: Exception do Result := False; end;
  if not Result and Notify then MHLShowInfo('Книга из группы больше не совпадает с каталогом. ' +
    'Её запись и заметки сохранены; операция с каталогом не выполнена.');
end;

procedure TfrmMain.PublishFavoriteFilterKeys;
var Tree: TBookTree; Filters: TBookColumnFilters; Visible: Integer; Changed: Boolean;
begin
  if Assigned(FFavoriteStore) then Changed := SetFavoriteAuthorFilterKeys(FFavoriteStore.Keys)
  else Changed := SetFavoriteAuthorFilterKeys(nil);
  if not Changed then Exit;
  for var View := Low(TView) to High(TView) do
    if View in FLoadedBookViews then
    begin
      Tree := nil;
      case View of
        AuthorsView: Tree := tvBooksA;
        SeriesView: Tree := tvBooksS;
        GenresView: Tree := tvBooksG;
        SearchView: Tree := tvBooksSR;
        FavoritesView: Tree := tvBooksF;
        PublisherSeriesView: if Assigned(FPublisher) then Tree := FPublisher.Books;
        PublishersView: if Assigned(FPublishers) then Tree := FPublishers.Books;
      end;
      if Assigned(Tree) then
      begin
        Filters := TBookColumnFilters.ForTree(Tree);
        if Filters.FavoriteAuthorsOnly then
        begin
          Visible := Filters.Apply(False);
          SetBookListTotals(Tree, Visible, Filters.Total);
          if Ord(View) = Ord(ActiveView) then RefreshBookInfo(Tree);
        end;
      end;
    end;
end;

function TfrmMain.FavoriteProfileFile: string;
begin
  Result := IncludeTrailingPathDelimiter(Settings.DataPath) + AUTHOR_FAVORITES_FILE_NAME;
end;

function TfrmMain.FavoriteStore: TAuthorFavorites;
begin
  if not Assigned(FFavoriteStore) then FFavoriteStore := TAuthorFavorites.Create(FavoriteProfileFile);
  Result := FFavoriteStore;
end;

function TfrmMain.FavoriteDescriptor(const Collection: IBookCollection): TAuthorFavoriteCollection;
var Info: TCollectionInfo;
  function Stamp(const Name: string): string;
  var Data: WIN32_FILE_ATTRIBUTE_DATA;
  begin
    if GetFileAttributesEx(PChar(Name), GetFileExInfoStandard, @Data) then
      Result := IntToStr(Data.ftLastWriteTime.dwHighDateTime) + ':' +
        IntToStr(Data.ftLastWriteTime.dwLowDateTime) + ':' +
        IntToStr(Data.nFileSizeHigh) + ':' + IntToStr(Data.nFileSizeLow)
    else if GetLastError in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND] then Result := '-'
    else RaiseLastOSError;
  end;
begin
  Info := FSystemData.GetCollectionInfo(Collection.CollectionID);
  Result.ID := Info.ID;
  Result.DatabaseFile := Info.DBFileName;
  Result.RootFolder := Info.RootFolder;
  Result.LibraryNamespace := VarToStr(Collection.GetProperty(PROP_SOURCE_LIBRARY));
  // These stamps survive process restarts. Connection total_changes() also
  // counts TEMP search rows and is deliberately not a persistent revision.
  Result.Revision := Stamp(Info.DBFileName) + '/' + Stamp(Info.DBFileName + '-wal');
end;

function TfrmMain.FavoriteBindingsReady(const Descriptor: TAuthorFavoriteCollection): Boolean;
begin
  Result := not FFavoriteDirtyCollections.ContainsKey(Descriptor.ID) and
    (FavoriteStore.CollectionRevision(Descriptor.ID) = Descriptor.Revision);
  if Length(FavoriteStore.Entries) = 0 then Exit(True);
  if Result then
    for var Entry in FavoriteStore.Entries do
      if not FavoriteStore.State(Descriptor.ID, Entry.Key).HasBaseline then Exit(False);
end;

procedure TfrmMain.QueueFavoriteRefresh(const Descriptor: TAuthorFavoriteCollection; ForceRefresh: Boolean);
begin
  if Length(FavoriteStore.Entries) = 0 then Exit;
  if not ForceRefresh and Assigned(FFavoriteWorker) and (FFavoriteWorker.Collection.ID = Descriptor.ID) and
    (FFavoriteWorker.Collection.Revision = Descriptor.Revision) then Exit;
  for var Queued in FFavoriteQueue do
    if (Queued.ID = Descriptor.ID) and (Queued.Revision = Descriptor.Revision) then Exit;
  FFavoriteQueue.Enqueue(Descriptor);
  StartFavoriteRefresh;
end;

procedure TfrmMain.StartFavoriteRefresh;
var Descriptor: TAuthorFavoriteCollection;
begin
  if Assigned(FFavoriteWorker) or (FFavoriteQueue.Count = 0) or (csDestroying in ComponentState) then Exit;
  EnsureBackgroundMessageWindow;
  Descriptor := FFavoriteQueue.Dequeue;
  Inc(FFavoriteGeneration);
  FFavoriteWorker := TAuthorFavoriteRefreshThread.Create(FBackgroundMessageWindow, FFavoriteGeneration, FavoriteProfileFile, Descriptor);
  FFavoriteWorker.Start;
  UpdateFavoriteControls;
end;

procedure TfrmMain.EnsureBackgroundMessageWindow;
begin
  // Main's HWND can be recreated asynchronously by VCL style/DPI changes.
  // A separate owned message window preserves producer delivery across that gap.
  if FBackgroundMessageWindow = 0 then
    FBackgroundMessageWindow := AllocateHWnd(BackgroundMessageWindowProc);
end;

procedure TfrmMain.BackgroundMessageWindowProc(var Message: TMessage);
begin
  case Message.Msg of
    WM_AUTHOR_FAVORITES_READY: WMFavoriteReady(Message);
    WM_AUTHOR_FAVORITES_PROGRESS: WMFavoriteProgress(Message);
    WM_PROGRAM_UPDATE_CHECKED: ProgramUpdateChecked(Message);
  else
    Message.Result := DefWindowProc(FBackgroundMessageWindow, Message.Msg, Message.WParam, Message.LParam);
  end;
end;

procedure TfrmMain.StopFavoriteRefresh(ClearQueue: Boolean);
var Message: TMsg;
begin
  FFavoriteSearchPending := False;
  if ClearQueue and Assigned(FFavoriteQueue) then FFavoriteQueue.Clear;
  if Assigned(FFavoriteWorker) then
  begin
    FFavoriteWorker.Terminate;
    // The worker never synchronizes with the GUI; SQLite cancellation is bounded.
    FFavoriteWorker.WaitFor;
    FreeAndNil(FFavoriteWorker);
  end;
  Inc(FFavoriteGeneration);
  if FBackgroundMessageWindow <> 0 then
    while PeekMessage(Message, FBackgroundMessageWindow, WM_AUTHOR_FAVORITES_READY, WM_AUTHOR_FAVORITES_PROGRESS, PM_REMOVE) do ;
end;

procedure TfrmMain.CheckFavoriteCollection;
begin
  if FStartupLoading then Exit;
  if not Assigned(FCollection) or not Assigned(FFavoriteQueue) then Exit;
  if not Assigned(FFavoriteStore) then
  begin
    if not FileExists(FavoriteProfileFile) then Exit;
    FavoriteStore;
    PublishFavoriteFilterKeys;
  end;
  if Length(FFavoriteStore.Entries) = 0 then Exit;
  try
    FFavoriteDescriptor := FavoriteDescriptor(FCollection);
    if not FavoriteBindingsReady(FFavoriteDescriptor) then QueueFavoriteRefresh(FFavoriteDescriptor);
  except on E: Exception do StatusMessage := 'Не удалось проверить любимых авторов: ' + E.Message; end;
  UpdateFavoriteControls;
end;

procedure TfrmMain.NotifyFavoriteCatalogChanged(const CollectionIDs: TArray<Integer>);
var Collection: IBookCollection; Descriptor: TAuthorFavoriteCollection; Seen: TDictionary<Integer, Boolean>;
begin
  if Assigned(FCollection) and not (csDestroying in ComponentState) then
    for var ChangedID in CollectionIDs do
      if ChangedID = FCollection.CollectionID then
      begin
        QueueAlphabetRefresh;
        Break;
      end;
  if not Assigned(FFavoriteQueue) or (csDestroying in ComponentState) then Exit;
  if not Assigned(FFavoriteStore) then
  begin
    if not FileExists(FavoriteProfileFile) then Exit;
    FavoriteStore;
    PublishFavoriteFilterKeys;
  end;
  if Length(FFavoriteStore.Entries) = 0 then Exit;
  Seen := TDictionary<Integer, Boolean>.Create;
  try
    for var CID in CollectionIDs do
      if (CID > 0) and not Seen.ContainsKey(CID) then
      begin
        Seen.Add(CID, True);
        try
          if FSystemData.GetCollectionInfo(CID).ID <> CID then Continue;
          Collection := FSystemData.GetCollection(CID);
          if not Assigned(Collection) then Continue;
          Descriptor := FavoriteDescriptor(Collection);
          // A known commit invalidates bindings even when NTFS has not yet
          // changed the write-time stamp of an open catalog/WAL handle.
          Inc(FFavoriteGeneration);
          FFavoriteDirtyCollections.AddOrSetValue(CID, FFavoriteGeneration);
          QueueFavoriteRefresh(Descriptor, True);
        except
          on E: Exception do StatusMessage := 'Не удалось проверить любимых авторов: ' + E.Message;
        end;
      end;
  finally Seen.Free; end;
  UpdateFavoriteControls;
end;

function TfrmMain.PrepareFavoriteSearch(var Criteria: TBookSearchCriteria): Boolean;
begin
  Result := True;
  if not Criteria.FavoriteAuthorsOnly then Exit;
  FFavoriteDescriptor := FavoriteDescriptor(FCollection);
  if not FavoriteBindingsReady(FFavoriteDescriptor) then
  begin
    QueueFavoriteRefresh(FFavoriteDescriptor);
    Exit(False);
  end;
  Criteria.FavoriteAuthorIDs := FavoriteStore.BoundAuthorIDs(FCollection.CollectionID);
end;

procedure TfrmMain.WMFavoriteProgress(var Message: TMessage);
begin
  if not Assigned(FFavoriteWorker) or (Message.WParam <> WPARAM(NativeUInt(FFavoriteWorker))) or
    (Cardinal(Message.LParam) <> FFavoriteWorker.Generation) then Exit;
  if (FFavoriteWorker.Collection.ID = Settings.ActiveCollection) and
    ((ActiveView = AuthorsView) or FFavoriteSearchPending) then
    StatusMessage := Format('Любимые авторы: %d из %d · книг проверено %d',
      [FFavoriteWorker.AuthorsDone, FFavoriteWorker.AuthorsTotal, FFavoriteWorker.BooksRead]);
end;

procedure TfrmMain.WMFavoriteReady(var Message: TMessage);
var Worker: TAuthorFavoriteRefreshThread; Criteria: TBookSearchCriteria; Matching: Boolean; DirtyGeneration: Cardinal;
begin
  if not Assigned(FFavoriteWorker) or (Message.WParam <> WPARAM(NativeUInt(FFavoriteWorker))) or
    (Cardinal(Message.LParam) <> FFavoriteWorker.Generation) then Exit;
  Worker := FFavoriteWorker;
  FFavoriteWorker := nil;
  Worker.WaitFor;
  try
    Matching := Assigned(FCollection) and (Worker.Collection.ID = FCollection.CollectionID);
    if Worker.Succeeded then
    begin
      if FFavoriteDirtyCollections.TryGetValue(Worker.Collection.ID, DirtyGeneration) and
        (Worker.Generation >= DirtyGeneration) then FFavoriteDirtyCollections.Remove(Worker.Collection.ID);
      FavoriteStore.Reload;
      PublishFavoriteFilterKeys;
      if Matching then
      begin
        FFavoriteDescriptor := FavoriteDescriptor(FCollection);
        if not FavoriteBindingsReady(FFavoriteDescriptor) then QueueFavoriteRefresh(FFavoriteDescriptor)
        else
        begin
          Include(FStaleSelectors, AuthorsView);
          Exclude(FLoadedBookViews, AuthorsView);
          if FFavoriteSearchPending and (FFavoritePendingCID = FCollection.CollectionID) then
          begin
            Criteria := FFavoritePendingCriteria;
            Criteria.FavoriteAuthorIDs := FavoriteStore.BoundAuthorIDs(FCollection.CollectionID);
            FFavoriteSearchPending := False;
            ApplySearchCriteria(Criteria);
          end
          else if FHasAppliedSearch and FSearchCriteria.FavoriteAuthorsOnly then
          begin
            FSearchCriteria.FavoriteAuthorIDs := FavoriteStore.BoundAuthorIDs(FCollection.CollectionID);
            Exclude(FLoadedBookViews, SearchView);
          end;
          EnsureActiveBookViewLoaded;
          if ActiveView = SearchView then StatusMessage := SearchCompletionMessage
          else StatusMessage := rstrReadyMessage;
        end;
      end;
    end
    else if Matching then
    begin
      FFavoriteSearchPending := False;
      UpdateSearchEmptyMessage(False);
      if Worker.ErrorMessage <> '' then
        StatusMessage := 'Не удалось проверить любимых авторов: ' + Worker.ErrorMessage
      else StatusMessage := 'Проверка любимых авторов отменена';
    end;
  finally Worker.Free; end;
  UpdateFavoriteControls;
  StartFavoriteRefresh;
end;

function TfrmMain.SelectedFavoriteAuthor(out Author: TAuthorData; out Key: string): Boolean;
var Data: PAuthorData;
begin
  Result := False; Key := '';
  if not Assigned(FCollection) then Exit;
  Data := tvAuthors.GetNodeData(tvAuthors.GetFirstSelected);
  if not Assigned(Data) or (Data^.AuthorID <= 0) then Exit;
  Author := Data^;
  try Key := AuthorFavoriteKey(Author.LastName, Author.FirstName, Author.MiddleName);
  except on E: EAuthorFavorites do Exit; end;
  Result := Key <> '';
end;

procedure TfrmMain.UpdateFavoriteControls;
var Author: TAuthorData; Key: string; Selected, Marked, Ready: Boolean; NewCount: Integer;
begin
  if not Assigned(FFavoriteListCheck) then Exit;
  Selected := SelectedFavoriteAuthor(Author, Key);
  Marked := Selected and Assigned(FFavoriteStore) and FFavoriteStore.IsFavorite(Author);
  Ready := Marked and FFavoriteStore.State(Settings.ActiveCollection, Key).HasBaseline and
    not FFavoriteDirtyCollections.ContainsKey(Settings.ActiveCollection) and
    (FFavoriteStore.CollectionRevision(Settings.ActiveCollection) = FFavoriteDescriptor.Revision);
  FFavoriteAuthorHeart.Enabled := Selected;
  if Marked then FFavoriteAuthorHeart.Caption := '♥' else FFavoriteAuthorHeart.Caption := '♡';
  if Marked then FFavoriteAuthorHeart.Hint := 'Убрать автора из любимых'
  else FFavoriteAuthorHeart.Hint := 'Добавить автора в любимые';
  FFavoriteToggleMenu.Caption := FFavoriteAuthorHeart.Hint;
  FFavoriteToggleMenu.Enabled := Selected;
  FFavoriteNewMenu.Enabled := Ready;
  FFavoriteViewedMenu.Enabled := Ready;
  FFavoriteNewMenu.Checked := FOnlyNewFavoriteBooks;
  FFavoriteNewButton.Enabled := Ready;
  FFavoriteNewButton.Font.Style := [];
  if FOnlyNewFavoriteBooks then FFavoriteNewButton.Font.Style := [fsBold];
  if Ready then
  begin
    NewCount := FFavoriteStore.NewCount(Settings.ActiveCollection, Key);
    if FOnlyNewFavoriteBooks then FFavoriteNewButton.Caption := '✓ ' + IntToStr(NewCount)
    else if NewCount > 0 then FFavoriteNewButton.Caption := '+' + IntToStr(NewCount)
    else FFavoriteNewButton.Caption := 'Новые';
    FFavoriteViewedMenu.Enabled := NewCount > 0;
  end
  else if Assigned(FFavoriteWorker) then FFavoriteNewButton.Caption := '…'
  else FFavoriteNewButton.Caption := 'Новые';
  if FOnlyNewFavoriteBooks then
    FFavoriteNewButton.Hint := 'Показаны только новые книги. Нажмите, чтобы показать все книги автора.'
  else FFavoriteNewButton.Hint := 'Показать только новые книги выбранного любимого автора';
  FFavoriteStopMenu.Enabled := Assigned(FFavoriteWorker);
end;

procedure TfrmMain.FavoriteSelectedAuthorClick(Sender: TObject);
var Author: TAuthorData; Key: string;
begin
  if (ActiveView=AuthorsView) and SelectedFavoriteAuthor(Author,Key) then
    ToggleFavoriteAuthor(Author);
end;

procedure TfrmMain.ToggleFavoriteAuthor(const Author: TAuthorData);
var Enabled: Boolean;
begin
  Enabled:=not FavoriteStore.IsFavorite(Author);
  StopFavoriteRefresh(True);
  FavoriteStore.SetFavorite(Author.LastName,Author.FirstName,Author.MiddleName,Enabled);
  FavoriteMembershipChanged;
end;

procedure TfrmMain.FavoriteBookAuthorClick(Sender: TObject);
var Index: NativeInt; Author: TAuthorData;
begin
  Index:=TMenuItem(Sender).Tag;
  if Assigned(FCollection) and not FFormBusy and not FBookListLoading and
    (Index>=0) and (Index<Length(FFavoriteBookAuthors)) then
  begin
    Author:=FFavoriteBookAuthors[Index];
    ToggleFavoriteAuthor(Author);
  end;
end;

procedure TfrmMain.BookWebSearchClick(Sender: TObject);
var URLs: TArray<string>; Item: TMenuItem; Failed: Boolean;
begin
  if Sender = pmiSearchBookOnline then URLs := FBookSearchURLs
  else
  begin
    if not (Sender is TMenuItem) then Exit;
    Item:=TMenuItem(Sender);
    if (Item<>pmiSearchAuthorOnline) and (Item.Parent<>pmiSearchAuthorOnline) then Exit;
    if (Item.Tag<0) or (Item.Tag>=Length(FAuthorSearchURLs)) then Exit;
    URLs:=FAuthorSearchURLs[Item.Tag];
  end;
  Failed := False;
  for var URL in URLs do
    if SimpleShellExecute(Handle,URL)<=32 then Failed := True;
  if Failed then MHLShowError('Не удалось открыть один или несколько сайтов в браузере.');
end;

procedure TfrmMain.BookMenuPopup(Sender: TObject);
var Tree: TBookTree; Node: PVirtualNode; Book: PBookRecord; Location: TPoint;
  Seen: TDictionary<string,Boolean>; Item: TMenuItem; Key: string; Count: Integer;
  AuthorName, FirstAuthor, Title: string; SearchTarget: TReaderLookupTarget;
  AuthorNames: TArray<string>;
  SearchURLs: TArray<string>;
  WebSites: TWebSearchSites;

  function IsFavorite(const Author: TAuthorData): Boolean;
  begin
    Result:=Assigned(FFavoriteStore) and FFavoriteStore.IsFavorite(Author);
  end;

begin
  UpdateConversionMenu(Sender);
  FBookSearchURLs := nil;
  FAuthorSearchURLs := nil;
  pmiSearchAuthorOnline.Clear;
  pmiSearchAuthorOnline.OnClick := nil;
  pmiBookWebSearch.Visible := False;
  if not Assigned(FFavoriteBookMenu) then Exit;
  FFavoriteBookMenu.Clear;
  FFavoriteBookMenu.Visible:=False;
  FFavoriteBookMenu.OnClick:=nil;
  FFavoriteBookAuthors:=nil;
  if not Assigned(FCollection) or FFormBusy or FBookListLoading or
    not (ActiveView in [AuthorsView,SeriesView,PublisherSeriesView,PublishersView,GenresView,SearchView,FavoritesView]) then Exit;
  GetActiveTree(Tree);
  if not Assigned(Tree) then Exit;
  Node:=Tree.FocusedNode;
  if pmMain.PopupComponent=Tree then
  begin
    Location:=Tree.ScreenToClient(pmMain.PopupPoint);
    // VCL places keyboard-invoked context menus at the control origin.
    if (Location.X<>0) or (Location.Y<>0) then Node:=Tree.GetNodeAt(Location);
  end;
  if not Assigned(Node) or Tree.IsEffectivelyFiltered[Node] then Exit;
  Book:=Tree.GetNodeData(Node);
  if not Assigned(Book) or (Book^.NodeType<>ntBookInfo) then Exit;

  SearchTarget := rltGoogle;
  if Settings.BookWebSearchYandex then SearchTarget := rltYandex;
  WebSites.IncludeDefault := True;
  try
    WebSites := LoadWebSearchSites(Settings.DataDir);
  except on E: Exception do LogDiagnosticError('web-search-sites',E); end;
  FirstAuthor:='';
  for var Author in Book^.Authors do
  begin
    AuthorName := ReaderLookupText(Author.GetFullName);
    if AuthorName='' then Continue;
    if FirstAuthor='' then FirstAuthor:=AuthorName;
    if MatchText(AuthorName,AuthorNames) then Continue;
    SearchURLs := WebSites.URLs(AuthorName,SearchTarget,AuthorName+' писатель');
    if Length(SearchURLs)=0 then Continue;
    AuthorNames:=AuthorNames+[AuthorName];
    FAuthorSearchURLs:=FAuthorSearchURLs+[SearchURLs];
  end;
  Title := ReaderLookupText(Book^.Title);
  if Title <> '' then FBookSearchURLs := WebSites.URLs(FirstAuthor+' '+Title,SearchTarget);
  if Length(AuthorNames)=1 then pmiSearchAuthorOnline.OnClick:=BookWebSearchClick
  else
    for var Index:=0 to High(AuthorNames) do
    begin
      Item:=TMenuItem.Create(pmiSearchAuthorOnline);
      Item.Caption:=AuthorNames[Index].Replace('&','&&');
      Item.Tag:=Index;
      Item.OnClick:=BookWebSearchClick;
      pmiSearchAuthorOnline.Add(Item);
    end;
  pmiSearchBookOnline.Visible := Length(FBookSearchURLs)>0;
  pmiSearchAuthorOnline.Visible := Length(FAuthorSearchURLs)>0;
  pmiBookWebSearch.Visible := pmiSearchBookOnline.Visible or pmiSearchAuthorOnline.Visible;

  SetLength(FFavoriteBookAuthors,Length(Book^.Authors)); Count:=0;
  Seen:=TDictionary<string,Boolean>.Create;
  try
    for var Author in Book^.Authors do
    begin
      try Key:=AuthorFavoriteKey(Author.LastName,Author.FirstName,Author.MiddleName);
      except on E: EAuthorFavorites do Continue; end;
      if (Key='') or Seen.ContainsKey(Key) then Continue;
      Seen.Add(Key,True);
      FFavoriteBookAuthors[Count]:=Author; Inc(Count);
    end;
  finally Seen.Free; end;
  SetLength(FFavoriteBookAuthors,Count);
  if Count=0 then Exit;

  if Count=1 then
  begin
    if IsFavorite(FFavoriteBookAuthors[0]) then
      FFavoriteBookMenu.Caption:='Убрать автора из любимых'
    else FFavoriteBookMenu.Caption:='Добавить автора в любимые';
    FFavoriteBookMenu.Tag:=0;
    FFavoriteBookMenu.OnClick:=FavoriteBookAuthorClick;
  end
  else
  begin
    FFavoriteBookMenu.Caption:='Любимые авторы';
    for var I:=0 to Count-1 do
    begin
      Item:=TMenuItem.Create(FFavoriteBookMenu);
      Item.Caption:=FFavoriteBookAuthors[I].GetFullName.Replace('&','&&');
      Item.Checked:=IsFavorite(FFavoriteBookAuthors[I]);
      Item.Tag:=I;
      Item.OnClick:=FavoriteBookAuthorClick;
      FFavoriteBookMenu.Add(Item);
    end;
  end;
  FFavoriteBookMenu.Visible:=True;
end;

procedure TfrmMain.FavoriteMembershipChanged;
begin
  PublishFavoriteFilterKeys;
  FOnlyNewFavoriteBooks := False;
  CheckFavoriteCollection;
  Include(FStaleSelectors, AuthorsView);
  Exclude(FLoadedBookViews, AuthorsView);
  if FHasAppliedSearch and FSearchCriteria.FavoriteAuthorsOnly then
  begin
    FSearchCriteria.FavoriteAuthorIDs := FavoriteStore.BoundAuthorIDs(FCollection.CollectionID);
    Exclude(FLoadedBookViews, SearchView);
  end;
  EnsureActiveBookViewLoaded;
  tvAuthors.Invalidate;
  UpdateFavoriteControls;
end;

procedure TfrmMain.FavoriteListClick(Sender: TObject);
begin
  FOnlyNewFavoriteBooks := False;
  if FFavoriteListCheck.Checked then CheckFavoriteCollection;
  Include(FStaleSelectors, AuthorsView);
  Exclude(FLoadedBookViews, AuthorsView);
  if ActiveView = AuthorsView then EnsureActiveBookViewLoaded;
  UpdateFavoriteControls;
end;

procedure TfrmMain.FavoriteNewClick(Sender: TObject);
var Author: TAuthorData; Key: string;
begin
  if not SelectedFavoriteAuthor(Author, Key) or not FavoriteStore.IsFavorite(Author) then Exit;
  FOnlyNewFavoriteBooks := not FOnlyNewFavoriteBooks;
  Exclude(FLoadedBookViews, AuthorsView);
  if ActiveView = AuthorsView then EnsureActiveBookViewLoaded;
  UpdateFavoriteControls;
end;

procedure TfrmMain.FavoriteViewedClick(Sender: TObject);
var Author: TAuthorData; Key: string;
begin
  if not SelectedFavoriteAuthor(Author, Key) or not FavoriteStore.IsFavorite(Author) then Exit;
  StopFavoriteRefresh(True);
  FavoriteStore.MarkViewed(FCollection.CollectionID, Key);
  Exclude(FLoadedBookViews, AuthorsView);
  if ActiveView = AuthorsView then EnsureActiveBookViewLoaded;
  tvAuthors.Invalidate;
  UpdateFavoriteControls;
end;

procedure TfrmMain.FavoriteStopClick(Sender: TObject);
begin
  StopFavoriteRefresh(True);
  StatusMessage := 'Проверка любимых авторов остановлена';
  UpdateFavoriteControls;
end;

procedure TfrmMain.FavoriteMenuClick(Sender: TObject);
var Position: TPoint;
begin
  UpdateFavoriteControls;
  Position := FFavoriteMenuButton.ClientToScreen(Point(0, FFavoriteMenuButton.Height));
  FFavoriteMenu.Popup(Position.X, Position.Y);
end;

procedure TfrmMain.FavoriteTransferClick(Sender: TObject);
var FileName: string; Data: TUserData; ReplacePersonal: Boolean; Reply: Integer;
begin
  if TMenuItem(Sender).Tag=0 then
  begin
    if not GetFileName(fnSaveUserData,FileName) then Exit;
    Data:=TUserData.Create;
    try Data.FavoriteAuthors:=FavoriteStore.Entries; Data.PersonalAuthors:=FavoriteStore.PersonalEntries; Data.Save(FileName);
    finally Data.Free; end;
    StatusMessage:='Личные настройки авторов экспортированы: '+FileName;
  end
  else
  begin
    if not GetFileName(fnOpenUserData,FileName) then Exit;
    Data:=TUserData.Create;
    try
      Data.Load(FileName);
      if (Length(Data.FavoriteAuthors)=0) and (Length(Data.PersonalAuthors)=0) then
      begin MHLShowInfo('В этом файле нет личных настроек авторов.'); Exit; end;
      ReplacePersonal:=False;
      if Length(Data.PersonalAuthors)>0 then
      begin
        Reply:=MessageDlg('Заменять имеющиеся личные оценки и скрытие авторов данными из файла?'+#13#10+
          '«Нет» сохранит ваши настройки и добавит только новых авторов.',mtConfirmation,[mbYes,mbNo,mbCancel],0,mbNo);
        if Reply=mrCancel then Exit;
        ReplacePersonal:=Reply=mrYes;
      end;
      StopFavoriteRefresh(True); FavoriteStore.ImportFavorites(Data.FavoriteAuthors,Data.PersonalAuthors,ReplacePersonal);
      PublishPersonalAuthorPreferences;
      PublishFavoriteFilterKeys; FOnlyNewFavoriteBooks:=False;
      Include(FStaleSelectors,AuthorsView); Exclude(FLoadedBookViews,AuthorsView);
      CheckFavoriteCollection; EnsureActiveBookViewLoaded;
      tvAuthors.Invalidate; UpdateFavoriteControls;
      StatusMessage:='Личные настройки авторов импортированы.';
    finally Data.Free; end;
  end;
end;

procedure TfrmMain.FavoriteManageClick(Sender: TObject);
var Form: TfrmAuthorFavorites; Changed: Boolean;
begin
  StopFavoriteRefresh(True);
  FavoriteStore.Reload;
  Form:=TfrmAuthorFavorites.Create(Self);
  try
    Form.Load(FavoriteStore);
    Form.ScaleForPPI(PixelsPerInch);
    Form.ShowModal;
    Changed:=Form.Changed;
  finally Form.Free; end;
  if Changed then
  begin PublishPersonalAuthorPreferences; FavoriteMembershipChanged; end
  else begin CheckFavoriteCollection; UpdateFavoriteControls; end;
end;

function TfrmMain.AuthorSelectorIterator: IAuthorIterator;
var View: IAuthorFavoriteCollectionView; IDs: TArray<Integer>;
  Authors: TList<TAuthorData>; Author: TAuthorData;
begin
  if not Assigned(FFavoriteListCheck) or not FFavoriteListCheck.Checked then
  begin
    if Assigned(FStartupData) and Assigned(FStartupData.Authors) then
    begin Result := FStartupData.Authors; FStartupData.Authors := nil; end
    else Result:=FCollection.GetAuthorIterator(amFullFilter);
  end;
  if Assigned(FFavoriteListCheck) and FFavoriteListCheck.Checked then
  begin
    if not Supports(FCollection, IAuthorFavoriteCollectionView, View) then
      raise EAuthorFavorites.Create('Любимые авторы недоступны для этого типа каталога.');
    FFavoriteDescriptor := FavoriteDescriptor(FCollection);
    if FavoriteBindingsReady(FFavoriteDescriptor) then IDs := FavoriteStore.BoundAuthorIDs(FCollection.CollectionID)
    else QueueFavoriteRefresh(FFavoriteDescriptor);
    Result := View.GetFavoriteAuthorIterator(IDs);
  end;
  if not PersonalAuthorFilterActive then Exit;
  Authors:=TList<TAuthorData>.Create;
  try
    while Result.Next(Author) do if PersonalAuthorVisible(Author) then Authors.Add(Author);
    Result:=TRecordArrayIterator<TAuthorData>.Create(Authors.ToArray);
  finally Authors.Free; end;
end;

procedure TfrmMain.PublishPersonalAuthorPreferences(const BeforeCommit: TProc; Cancellable: Boolean);
var Entries: TArray<TAuthorPersonalEntry>; Previous: TPersonalAuthorFilterState;
  Hidden, Visible: Integer; Tree: TBookTree; WasActive, NeedsFiltering, WasBusy: Boolean;
  SavedCursor: TCursor; Plans: TObjectList<TBookColumnFilterPlan>;
begin
  if FBookListLoading then raise EInvalidOp.Create('Дождитесь завершения текущей фильтрации.');
  Previous:=GetPersonalAuthorFilterState; WasActive:=PersonalAuthorFilterActive;
  if Assigned(FFavoriteStore) then Entries:=FFavoriteStore.PersonalEntries;
  Plans:=TObjectList<TBookColumnFilterPlan>.Create(True);
  SavedCursor:=Screen.Cursor; WasBusy:=FFormBusy; FFormBusy:=True;
  FBookListLoading:=True; FBookListCancelled:=False; FBookListLastPump:=0;
  Inc(FBookInfoUpdateCount);
  try
    try
      SetPersonalAuthorFilter(Entries,FPersonalMinimumRating,FPersonalIncludeUnrated,FPersonalShowHidden);
      NeedsFiltering:=WasActive or PersonalAuthorFilterActive;
      if NeedsFiltering then
      begin
        FBookListCancel.Visible:=Cancellable; FBookListCancel.BringToFront;
        ShowStatusProgress:=True; StatusProgress:=0;
        for var View:=Low(TView) to High(TView) do
          if View in FLoadedBookViews then
          begin
            Tree:=nil;
            case View of
              AuthorsView: Tree:=tvBooksA;
              SeriesView: Tree:=tvBooksS;
              GenresView: Tree:=tvBooksG;
              SearchView: Tree:=tvBooksSR;
              FavoritesView: Tree:=tvBooksF;
              PublisherSeriesView: if Assigned(FPublisher) then Tree:=FPublisher.Books;
              PublishersView: if Assigned(FPublishers) then Tree:=FPublishers.Books;
            end;
            if Assigned(Tree) then
            begin
              Plans.Add(TBookColumnFilters.ForTree(Tree).PrepareApply(True,
                function: Boolean
                var Requested: Boolean;
                begin
                  Requested:=PollBookListCancel;
                  if not Cancellable then FBookListCancelled:=False;
                  Result:=Cancellable and Requested;
                end));
              StatusProgress:=(Ord(View)+1)*100 div (Ord(High(TView))+1);
            end;
          end;
      end;
      // Nothing visible or durable changes while a cancellable plan is evaluated.
      // Validate every view before writing the shared preferences and committing.
      for var Plan in Plans do Plan.CheckReady;
      if Assigned(BeforeCommit) then BeforeCommit();
      for var Plan in Plans do
      begin
        Visible:=Plan.Commit; Tree:=Plan.Tree;
        SetBookListTotals(Tree,Visible,TBookColumnFilters.ForTree(Tree).Total);
        ClearFilteredBookFocus(Tree);
      end;
      Hidden:=0; for var Entry in Entries do if Entry.Hidden then Inc(Hidden);
      FPersonalMenu.Caption:='Мои авторы';
      if PersonalAuthorFilterActive then FPersonalMenu.Caption:='Мои авторы • фильтр';
      FPersonalShowHiddenMenu.Caption:=Format('Показывать скрытых авторов (%d)',[Hidden]);
      FPersonalShowHiddenMenu.Checked:=FPersonalShowHidden;
      FPersonalUnratedMenu.Checked:=FPersonalIncludeUnrated;
      for var I:=0 to FPersonalMinimumMenu.Count-1 do
        FPersonalMinimumMenu.Items[I].Checked:=FPersonalMinimumMenu.Items[I].Tag=FPersonalMinimumRating;
      tvAuthors.Invalidate;
    except
      SetPersonalAuthorFilter(Previous.Entries,Previous.MinimumRating,Previous.IncludeUnrated,Previous.ShowHidden);
      raise;
    end;
  finally
    Plans.Free; Dec(FBookInfoUpdateCount);
    FBookListCancel.Visible:=False; ShowStatusProgress:=False;
    FBookListLoading:=False; FFormBusy:=WasBusy; Screen.Cursor:=SavedCursor;
  end;
  if not NeedsFiltering then Exit;
  Include(FStaleSelectors,AuthorsView); Exclude(FLoadedBookViews,AuthorsView);
  if Assigned(FCollection) and not FStartupLoading then
  begin
    if ActiveView=AuthorsView then EnsureActiveBookViewLoaded;
    RefreshActiveBookInfo;
  end;
end;

procedure TfrmMain.PersonalAuthorClick(Sender: TObject);
var Author: TAuthorData; Key: string; Entry: TAuthorPersonalEntry;
begin
  if (ActiveView<>AuthorsView) or not SelectedFavoriteAuthor(Author,Key) then Exit;
  try
    StopFavoriteRefresh(True);
    if Sender=FPersonalHideMenu then
    begin
      Entry:=FavoriteStore.PersonalEntry(Author.LastName,Author.FirstName,Author.MiddleName);
      FavoriteStore.SetHidden(Author.LastName,Author.FirstName,Author.MiddleName,not Entry.Hidden);
    end
    else FavoriteStore.SetPersonalRating(Author.LastName,Author.FirstName,Author.MiddleName,TMenuItem(Sender).Tag);
    PublishPersonalAuthorPreferences;
    CheckFavoriteCollection;
    UpdateFavoriteControls;
  except on E: Exception do MHLShowError(E.Message); end;
end;

procedure TfrmMain.PersonalFilterClick(Sender: TObject);
var Minimum, PreviousMinimum: Integer; IncludeUnrated, ShowHidden, PreviousUnrated, PreviousHidden: Boolean;
begin
  if FFormBusy or FBookListLoading then Exit;
  PreviousMinimum:=FPersonalMinimumRating; PreviousUnrated:=FPersonalIncludeUnrated;
  PreviousHidden:=FPersonalShowHidden;
  Minimum:=PreviousMinimum; IncludeUnrated:=PreviousUnrated; ShowHidden:=PreviousHidden;
  if Sender=FPersonalShowHiddenMenu then ShowHidden:=not ShowHidden
  else if Sender=FPersonalUnratedMenu then IncludeUnrated:=not IncludeUnrated
  else if TMenuItem(Sender).Tag=-1 then
  begin Minimum:=0; IncludeUnrated:=True; ShowHidden:=False; end
  else Minimum:=TMenuItem(Sender).Tag;
  FPersonalMinimumRating:=Minimum; FPersonalIncludeUnrated:=IncludeUnrated; FPersonalShowHidden:=ShowHidden;
  try
    PublishPersonalAuthorPreferences(
      procedure
      var Ini: TMemIniFile;
      begin
        Ini:=TMemIniFile.Create(Settings.SettingsFileName,TEncoding.UTF8);
        try
          Ini.WriteInteger('AuthorPreferences','MinimumRating',Minimum);
          Ini.WriteBool('AuthorPreferences','IncludeUnrated',IncludeUnrated);
          Ini.WriteBool('AuthorPreferences','ShowHidden',ShowHidden);
          SaveMemIniFileAtomically(Ini);
        finally Ini.Free; end;
      end,True);
  except
    on E: Exception do
    begin
      FPersonalMinimumRating:=PreviousMinimum; FPersonalIncludeUnrated:=PreviousUnrated;
      FPersonalShowHidden:=PreviousHidden;
      if (E is EAbort) and FBookListCancelled then
        StatusMessage:='Фильтрация отменена; сохранены прежние настройки и результаты'
      else MHLShowError(E.Message);
    end;
  end;
end;

procedure TfrmMain.CreatePersonalAuthorControls;
var Item: TMenuItem; Ini: TMemIniFile;
begin
  FPersonalMenu:=TMenuItem.Create(Self); FPersonalMenu.Name:='miPersonalAuthors';
  FPersonalMenu.Caption:='Мои авторы'; MainMenu.Items.Add(FPersonalMenu);
  Item:=TMenuItem.Create(Self); Item.Caption:='Список и настройки…'; Item.OnClick:=FavoriteManageClick;
  FPersonalMenu.Add(Item);
  FPersonalMinimumMenu:=TMenuItem.Create(Self); FPersonalMinimumMenu.Caption:='Оценка автора не ниже';
  FPersonalMinimumMenu.Name:='miPersonalAuthorMinimum'; FPersonalMenu.Add(FPersonalMinimumMenu);
  FPersonalRatingMenu:=TMenuItem.Create(Self); FPersonalRatingMenu.Name:='miPersonalAuthorRating';
  FPersonalRatingMenu.Caption:='Моя оценка автора'; pmAuthor.Items.Add(FPersonalRatingMenu);
  for var I:=0 to 5 do
  begin
    Item:=TMenuItem.Create(Self); Item.Tag:=I; Item.RadioItem:=True;
    if I=0 then Item.Caption:='Любая оценка' else Item.Caption:=IntToStr(I);
    Item.OnClick:=PersonalFilterClick; FPersonalMinimumMenu.Add(Item);
    Item:=TMenuItem.Create(Self); Item.Tag:=I; Item.RadioItem:=True;
    if I=0 then Item.Caption:='Снять оценку' else Item.Caption:=IntToStr(I);
    Item.OnClick:=PersonalAuthorClick; FPersonalRatingMenu.Add(Item);
  end;
  FPersonalUnratedMenu:=TMenuItem.Create(Self); FPersonalUnratedMenu.Name:='miPersonalAuthorUnrated';
  FPersonalUnratedMenu.Caption:='Показывать авторов без оценки'; FPersonalUnratedMenu.OnClick:=PersonalFilterClick;
  FPersonalMenu.Add(FPersonalUnratedMenu);
  FPersonalShowHiddenMenu:=TMenuItem.Create(Self); FPersonalShowHiddenMenu.Name:='miPersonalAuthorShowHidden';
  FPersonalShowHiddenMenu.OnClick:=PersonalFilterClick; FPersonalMenu.Add(FPersonalShowHiddenMenu);
  Item:=TMenuItem.Create(Self); Item.Tag:=-1; Item.Caption:='Сбросить личные фильтры авторов';
  Item.OnClick:=PersonalFilterClick; FPersonalMenu.Add(Item);
  FPersonalHideMenu:=TMenuItem.Create(Self); FPersonalHideMenu.Name:='miPersonalAuthorHidden';
  FPersonalHideMenu.Caption:='Скрыть автора'; FPersonalHideMenu.OnClick:=PersonalAuthorClick; pmAuthor.Items.Add(FPersonalHideMenu);
  Ini:=TMemIniFile.Create(Settings.SettingsFileName,TEncoding.UTF8);
  try
    FPersonalMinimumRating:=EnsureRange(Ini.ReadInteger('AuthorPreferences','MinimumRating',0),0,5);
    FPersonalIncludeUnrated:=Ini.ReadBool('AuthorPreferences','IncludeUnrated',True);
    FPersonalShowHidden:=Ini.ReadBool('AuthorPreferences','ShowHidden',False);
  finally Ini.Free; end;
  try
    if FileExists(FavoriteProfileFile) then FavoriteStore;
    PublishPersonalAuthorPreferences;
  except on E: Exception do LogDiagnosticError('author-preferences-load',E); end;
end;

procedure TfrmMain.FillCurrentAuthorBooks;
var Filter: TFilterValue; Criteria: TBookSearchCriteria; Author: TAuthorData; Key: string;
begin
  if not FOnlyNewFavoriteBooks then
  begin
    Filter := AuthorBookFilter;
    FillBooksTree(tvBooksA, cbLangSelectA,
      function: IBookIterator begin Result := FCollection.GetBookIterator(bmByAuthor, False, @Filter); end,
      False, True, @FLastAuthorBookID);
    Exit;
  end;
  Criteria := Default(TBookSearchCriteria);
  Criteria.DateIdx := -1;
  Criteria.Deleted := Settings.HideDeletedBooks;
  Criteria.CollapseMultiSeriesResults := True;
  Criteria.FavoriteAuthorsOnly := True;
  Criteria.FavoriteAuthorIDs := TArray<Integer>.Create(FLastAuthorID);
  Criteria.RestrictBookIDs := True;
  if FCollection.GetShowLocalOnly then Criteria.DownloadedIdx := 1;
  if SelectedFavoriteAuthor(Author, Key) and FavoriteStore.IsFavorite(Author) then
  begin
    FFavoriteDescriptor := FavoriteDescriptor(FCollection);
    if FavoriteBindingsReady(FFavoriteDescriptor) then
      Criteria.BookIDs := FavoriteStore.NewBookIDs(FCollection.CollectionID, Key)
    else QueueFavoriteRefresh(FFavoriteDescriptor);
  end;
  FillBooksTree(tvBooksA, cbLangSelectA,
    function: IBookIterator begin Result := FCollection.Search(Criteria, False); end,
    False, True, @FLastAuthorBookID);
end;

procedure TfrmMain.FavoriteAuthorGetText(Sender: TBaseVirtualTree; Node: PVirtualNode;
  Column: TColumnIndex; TextType: TVSTTextType; var CellText: string);
var Data: PAuthorData; Count: Integer; Personal: TAuthorPersonalEntry;
begin
  if Assigned(FFavoriteOriginalGetText) then FFavoriteOriginalGetText(Sender, Node, Column, TextType, CellText);
  if Column = 1 then Exit;
  Data := Sender.GetNodeData(Node);
  if Settings.AuthorInitials and Assigned(Data) then CellText := Data^.GetFullName(True);
  if not Assigned(FFavoriteStore) then Exit;
  try
  if Assigned(Data) and FFavoriteStore.IsFavorite(Data^) and
    not FFavoriteDirtyCollections.ContainsKey(Settings.ActiveCollection) and
    (FFavoriteStore.CollectionRevision(Settings.ActiveCollection) = FFavoriteDescriptor.Revision) then
  begin
    Count := FFavoriteStore.NewCount(Settings.ActiveCollection,
      AuthorFavoriteKey(Data^.LastName, Data^.FirstName, Data^.MiddleName));
    if Count > 0 then CellText := CellText + '  +' + IntToStr(Count);
  end;
  if Assigned(Data) then
  begin
    Personal:=FFavoriteStore.PersonalEntry(Data^.LastName,Data^.FirstName,Data^.MiddleName);
    if Personal.Rating>0 then CellText:=CellText+'  ★'+IntToStr(Personal.Rating);
    if Personal.Hidden then CellText:=CellText+'  [скрыт]';
  end;
  except
    // Keep the ordinary author text usable when source metadata cannot form
    // a valid favorite key. A malformed row must not interrupt UI painting.
    on E: EAuthorFavorites do Exit;
  end;
end;

procedure TfrmMain.AuthorNameStyleClick(Sender: TObject);
begin
  Settings.AuthorInitials := not Settings.AuthorInitials;
  for var Name in TArray<string>.Create('miAuthorInitials', 'miAuthorInitialsFavorite') do
  begin
    var Item := FindComponent(Name) as TMenuItem;
    if Assigned(Item) then Item.Checked := Settings.AuthorInitials;
  end;
  // Only paint changes: IDs, ordering, exact author expressions and search
  // continue to use the full names from the catalogue.
  tvAuthors.Invalidate;
  Settings.SaveSettings;
end;

function TfrmMain.IsFavoriteAuthorNode(Sender: TBaseVirtualTree; Node: PVirtualNode): Boolean;
var Data: PAuthorData;
begin
  Result := False;
  if not Assigned(FFavoriteStore) or not Assigned(Node) then Exit;
  Data := Sender.GetNodeData(Node);
  if not Assigned(Data) then Exit;
  try Result := FFavoriteStore.IsFavorite(Data^);
  except on E: EAuthorFavorites do Exit; end;
end;

procedure TfrmMain.FavoriteAuthorBeforeCellPaint(Sender: TBaseVirtualTree; TargetCanvas: TCanvas;
  Node: PVirtualNode; Column: TColumnIndex; CellPaintMode: TVTCellPaintMode;
  CellRect: TRect; var ContentRect: TRect);
var PPI: Integer;
begin
  if Assigned(FFavoriteOriginalBeforeCellPaint) then
    FFavoriteOriginalBeforeCellPaint(Sender, TargetCanvas, Node, Column, CellPaintMode, CellRect, ContentRect);
  if Column > 0 then Exit;
  PPI := tvAuthors.Font.PixelsPerInch; if PPI <= 0 then PPI := CurrentPPI;
  Inc(ContentRect.Left, Min(Max(0, ContentRect.Width), MulDiv(18, PPI, 96)));
end;

procedure TfrmMain.FavoriteAuthorAfterCellPaint(Sender: TBaseVirtualTree; TargetCanvas: TCanvas;
  Node: PVirtualNode; Column: TColumnIndex; CellRect: TRect);
var PPI: Integer; Bounds: TRect; OldColor: TColor; OldBrush: TBrushStyle;
begin
  if Assigned(FFavoriteOriginalAfterCellPaint) then
    FFavoriteOriginalAfterCellPaint(Sender, TargetCanvas, Node, Column, CellRect);
  if (Column > 0) or not IsFavoriteAuthorNode(Sender, Node) then Exit;
  PPI := tvAuthors.Font.PixelsPerInch; if PPI <= 0 then PPI := CurrentPPI;
  Bounds := CellRect; Inc(Bounds.Left, MulDiv(2, PPI, 96));
  Bounds.Right := Min(CellRect.Right, Bounds.Left + MulDiv(14, PPI, 96));
  if Bounds.Width <= 0 then Exit;
  OldColor := TargetCanvas.Font.Color; OldBrush := TargetCanvas.Brush.Style;
  try
    if vsSelected in Node.States then TargetCanvas.Font.Color := clHighlightText
    else if MHLThemeDark then TargetCanvas.Font.Color := RGB(150, 166, 180)
    else TargetCanvas.Font.Color := RGB(90, 112, 130);
    TargetCanvas.Brush.Style := bsClear;
    DrawText(TargetCanvas.Handle, PChar('♥'), 1, Bounds, DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_NOPREFIX);
  finally
    TargetCanvas.Font.Color := OldColor; TargetCanvas.Brush.Style := OldBrush;
  end;
end;

procedure TfrmMain.SearchFavoriteClick(Sender: TObject);
begin
  // This is a draft condition: repaint its indicator without querying books.
  UpdateBookFilterIndicators(tvBooksSR);
end;

procedure TfrmMain.UpdateBookFilterIndicators(Tree: TBookTree);
var Filters: TBookColumnFilters; ActiveTags: TArray<Integer>; Tag: Integer;
begin
  Filters := TBookColumnFilters.ForTree(Tree);
  for var I := 0 to Tree.Header.Columns.Count - 1 do
  begin
    Tag := Tree.Header.Columns[I].Tag;
    if (Filters.Value(Tag) <> '') or ((Tag = COL_AUTHOR) and
      (Filters.FavoriteAuthorsOnly or PersonalAuthorFilterActive or ((Tree = tvBooksSR) and
        Assigned(FSearchFavoriteCheck) and FSearchFavoriteCheck.Checked))) then
      ActiveTags := ActiveTags + [Tag];
  end;
  Tree.HeaderFilteredTags := ActiveTags;
  Tree.Header.Invalidate(nil);
end;

procedure TfrmMain.CreateFavoriteAuthorControls;
var Panel: TPanel; Item: TMenuItem; PPI: Integer;
begin
  PPI := Font.PixelsPerInch;
  if PPI <= 0 then PPI := CurrentPPI;
  FFavoriteQueue := TQueue<TAuthorFavoriteCollection>.Create;
  FFavoriteDirtyCollections := TDictionary<Integer, Cardinal>.Create;
  FSearchFavoriteCheck := TFavoriteAuthorCheckBox.Create(Self);
  FSearchFavoriteCheck.Name := 'cbSearchFavoriteAuthorsOnly';
  TFavoriteAuthorCheckBox(FSearchFavoriteCheck).FIconOnly := True;
  FSearchFavoriteCheck.Parent := pnSearchAuthor;
  FSearchFavoriteCheck.Width := MulDiv(24, PPI, 96);
  FSearchFavoriteCheck.Align := alRight;
  FSearchFavoriteCheck.TabOrder := 1;
  FSearchFavoriteCheck.Caption := 'Только любимые авторы';
  FSearchFavoriteCheck.ShowHint := True;
  FSearchFavoriteCheck.Hint := 'Показать книги любимых авторов';
  FSearchFavoriteCheck.OnClick := SearchFavoriteClick;

  Panel := TPanel.Create(Self); Panel.Name := 'pnFavoriteAuthors';
  Panel.Parent := pnAuthorsView; Panel.BevelOuter := bvNone; Panel.Caption := '';
  Panel.Height := MulDiv(32, PPI, 96); Panel.Top := 0; Panel.Align := alTop;
  FFavoriteListCheck := TFavoriteAuthorCheckBox.Create(Self);
  FFavoriteListCheck.Name := 'cbFavoriteAuthorsList';
  FFavoriteListCheck.Parent := Panel; FFavoriteListCheck.Caption := 'Любимые';
  FFavoriteListCheck.AlignWithMargins := True; FFavoriteListCheck.Align := alClient;
  FFavoriteListCheck.Font.Style := [fsBold];
  FFavoriteListCheck.ShowHint := True;
  FFavoriteListCheck.Hint := 'Показать только любимых авторов';
  FFavoriteListCheck.OnClick := FavoriteListClick;
  FFavoriteMenuButton := TButton.Create(Self); FFavoriteMenuButton.Parent := Panel;
  FFavoriteMenuButton.Name := 'btnFavoriteAuthorMenu'; FFavoriteMenuButton.Caption := '⋮';
  FFavoriteMenuButton.Align := alRight; FFavoriteMenuButton.Width := MulDiv(26, PPI, 96);
  FFavoriteMenuButton.OnClick := FavoriteMenuClick;
  FFavoriteNewButton := TButton.Create(Self); FFavoriteNewButton.Parent := Panel;
  FFavoriteNewButton.Name := 'btnFavoriteAuthorNew'; FFavoriteNewButton.Caption := 'Новые';
  FFavoriteNewButton.Align := alRight; FFavoriteNewButton.Width := MulDiv(58, PPI, 96);
  FFavoriteNewButton.ShowHint := True; FFavoriteNewButton.Hint := 'Только новые книги выбранного любимого автора';
  FFavoriteNewButton.OnClick := FavoriteNewClick;
  FFavoriteAuthorHeart := TButton.Create(Self); FFavoriteAuthorHeart.Name := 'btnFavoriteSelectedAuthor';
  FFavoriteAuthorHeart.Parent := pnAuthorBooksTitle; FFavoriteAuthorHeart.Align := alRight;
  FFavoriteAuthorHeart.Width := MulDiv(32, PPI, 96); FFavoriteAuthorHeart.Caption := '♡';
  FFavoriteAuthorHeart.ShowHint := True; FFavoriteAuthorHeart.OnClick := FavoriteSelectedAuthorClick;

  FFavoriteMenu := TPopupMenu.Create(Self); FFavoriteMenu.Name := 'pmFavoriteAuthors';
  Item:=TMenuItem.Create(Self); Item.Name:='miAllFavoriteAuthors';
  Item.Caption:='Мои авторы…'; Item.OnClick:=FavoriteManageClick;
  FFavoriteMenu.Items.Add(Item);
  for var I := 0 to 3 do
  begin
    Item := TMenuItem.Create(Self);
    case I of
      0: begin Item.Caption := 'Добавить автора в любимые'; Item.OnClick := FavoriteSelectedAuthorClick; FFavoriteToggleMenu := Item; end;
      1: begin Item.Caption := 'Только новые книги'; Item.OnClick := FavoriteNewClick; FFavoriteNewMenu := Item; end;
      2: begin Item.Name := 'miFavoriteAuthorViewed'; Item.Caption := 'Отметить новые просмотренными'; Item.OnClick := FavoriteViewedClick; FFavoriteViewedMenu := Item; end;
      3: begin Item.Name := 'miFavoriteAuthorStop'; Item.Caption := 'Остановить проверку'; Item.OnClick := FavoriteStopClick; FFavoriteStopMenu := Item; end;
    end;
    FFavoriteMenu.Items.Add(Item);
  end;
  Item:=TMenuItem.Create(Self); Item.Caption:='-'; FFavoriteMenu.Items.Add(Item);
  for var I:=0 to 1 do
  begin
    Item:=TMenuItem.Create(Self); Item.Tag:=I;
    if I=0 then Item.Caption:='Экспорт моих авторов…' else Item.Caption:='Импорт моих авторов…';
    Item.OnClick:=FavoriteTransferClick; FFavoriteMenu.Items.Add(Item);
  end;
  Item := TMenuItem.Create(Self); Item.Name := 'miFavoriteSelectedAuthor';
  Item.Caption := 'Добавить автора в любимые'; Item.OnClick := FavoriteSelectedAuthorClick;
  pmAuthor.Items.Add(Item); FFavoriteContextMenu := Item;
  FFavoriteBookMenu:=TMenuItem.Create(Self); FFavoriteBookMenu.Name:='miFavoriteBookAuthor';
  FFavoriteBookMenu.Visible:=False;
  pmMain.Items.Insert(miGoToAuthor.MenuIndex+1,FFavoriteBookMenu);
  for var I := 0 to 1 do
  begin
    Item := TMenuItem.Create(Self);
    if I = 0 then Item.Name := 'miAuthorInitials' else Item.Name := 'miAuthorInitialsFavorite';
    Item.Caption := 'Фамилия и инициалы в списке авторов';
    Item.Checked := Settings.AuthorInitials; Item.OnClick := AuthorNameStyleClick;
    if I = 0 then miView.Add(Item) else FFavoriteMenu.Items.Add(Item);
  end;
  FFavoriteOriginalGetText := tvAuthors.OnGetText;
  tvAuthors.OnGetText := FavoriteAuthorGetText;
  FFavoriteOriginalBeforeCellPaint := tvAuthors.OnBeforeCellPaint;
  FFavoriteOriginalAfterCellPaint := tvAuthors.OnAfterCellPaint;
  tvAuthors.OnBeforeCellPaint := FavoriteAuthorBeforeCellPaint;
  tvAuthors.OnAfterCellPaint := FavoriteAuthorAfterCellPaint;
  CreatePersonalAuthorControls;
  UpdateFavoriteControls;
end;

function TfrmMain.SearchCompletionMessage: string;
begin
  Result := rstrReadyMessage;
  if FHasAppliedSearch and not FBookListCancelled and (FSearchCriteria.DateIdx=SEARCH_DATE_LAST_CATALOG_UPDATE) and
    Assigned(FCollection) and not FCollection.HasLastCatalogUpdate then
    Exit('Список новых книг появится после следующего обновления коллекции из INPX или metabib.');
  if not FHasAppliedSearch or FBookListCancelled or not FSearchCriteria.FavoriteAuthorsOnly or
    (Length(FSearchCriteria.FavoriteAuthorIDs) <> 0) then Exit;
  if Length(FavoriteStore.Entries) = 0 then
    Result := 'Нет любимых авторов. Отметьте их сердечком на вкладке «Авторы».'
  else Result := 'В этой коллекции любимые авторы не найдены.';
end;

procedure TfrmMain.UpdateSearchEmptyMessage(Cancelled: Boolean);
var MessageText: string;
begin
  if Cancelled then
    MessageText := 'Поиск отменён. Нажмите «Применить», чтобы повторить.'
  else if FFavoriteSearchPending then
    MessageText := 'Подготовка любимых авторов…'
  else if not FHasAppliedSearch then
    MessageText := 'Введите условия и нажмите «Применить», чтобы найти книги.'
  else
  begin
    MessageText := SearchCompletionMessage;
    if MessageText = rstrReadyMessage then
      if tvBooksSR.GetFirst <> nil then
        MessageText := 'Фильтры столбцов скрыли все найденные книги.'
      else
        MessageText := 'Книги не найдены. Попробуйте изменить условия поиска.';
  end;
  tvBooksSR.EmptyListMessage := MessageText;
end;

procedure TfrmMain.ApplySearchCriteria(const Criteria: TBookSearchCriteria; SelectedID: PBookKey);
var Search: TFunc<IBookIterator>;
begin
  FSearchDeletionJustRefreshed := False;
  Exclude(FLoadedBookViews, SearchView);
  tvBooksSR.EmptyListMessage := 'Выполняется поиск…';
  ClearLabels(PAGE_SEARCH, True);
  Search := function: IBookIterator begin Result := FCollection.Search(Criteria, False); end;
  try
    FillBooksTree(tvBooksSR, nil, Search, True, True, SelectedID);
  except
    tvBooksSR.EmptyListMessage := 'Не удалось выполнить поиск. Проверьте условия и нажмите «Применить».';
    raise;
  end;
  if not FBookListCancelled then
  begin
    FSearchCriteria := Criteria;
    FHasAppliedSearch := True;
  end;
  UpdateSearchEmptyMessage(FBookListCancelled);
end;

function TfrmMain.SearchPresetIndex(const Name: string): Integer;
var
  TrimmedName: string;
begin
  TrimmedName := Trim(Name);
  Result := cbPresetName.ItemIndex;
  // Retain an explicitly selected legacy entry even if another differs only in case.
  if (Result >= 0) and (Result < cbPresetName.Items.Count) and
    (Trim(cbPresetName.Items[Result]) = TrimmedName) then Exit;
  for var I := 0 to cbPresetName.Items.Count - 1 do
    if Trim(cbPresetName.Items[I]) = TrimmedName then Exit(I);
  for var I := 0 to cbPresetName.Items.Count - 1 do
    if AnsiSameText(Trim(cbPresetName.Items[I]), TrimmedName) then Exit(I);
  Result := -1;
end;

procedure TfrmMain.SaveSearchPreset(Sender: TObject);
var
  presetName: string;
  preset, ExistingPreset, CopiedPreset: TSearchPreset;
  Candidate, Previous: TSearchPresets;
  Field: TPair<string, string>;
  PresetIndex: Integer;
begin
  presetName := Trim(cbPresetName.Text);
  if (presetName = '') or not Assigned(FPresets) then
    Exit;
  PresetIndex := SearchPresetIndex(presetName);
  if PresetIndex >= 0 then presetName := cbPresetName.Items[PresetIndex];

  // Keep the current presets and controls intact until the file is committed.
  Candidate := TSearchPresets.Create;
  try
    for ExistingPreset in FPresets do
    begin
      CopiedPreset := Candidate.GetPreset(ExistingPreset.DisplayName);
      for Field in ExistingPreset do
        CopiedPreset.AddOrSetValue(Field.Key, Field.Value);
    end;
    preset := Candidate.GetPreset(presetName);
    preset.Clear;
    FSearchMode.SavePreset(preset);

    preset.AddOrSetValue(SF_AUTHORS, edFFullName.Text);
    preset.AddOrSetValue(SF_FAVORITE_AUTHORS, BoolToStr(FSearchFavoriteCheck.Checked));
    preset.AddOrSetValue(SF_TITLE, edFTitle.Text);
    preset.AddOrSetValue(SF_SERIES, edFSeries.Text);
    preset.AddOrSetValue(SF_PUBLISHER, FPublisherSearchEdit.Text);
    if FPublisherSearchExact then preset.AddOrSetValue(SF_PUBLISHER_EXACT, BoolToStr(True));
    preset.AddOrSetValue(SF_TRANSLATORS,FTranslatorSearchEdit.Text);
    preset.AddOrSetValue(SF_CITY,FCitySearchEdit.Text);
    preset.AddOrSetValue(SF_PUBYEAR,FPubYearSearchEdit.Text);
    preset.AddOrSetValue(SF_ISBN,FISBNSearchEdit.Text);
    preset.AddOrSetValue(SF_WITH_NOTES,BoolToStr(FNotesOnlySearchCheck.Checked));
    preset.AddOrSetValue(SF_GENRE_TITLE, edFGenre.Text);
    preset.AddOrSetValue(SF_GENRE_CODES, edFGenre.Hint);
    preset.AddOrSetValue(SF_ANNOTATION, edFAnnotation.Text);

    preset.AddOrSetValue(SF_FILE, edFFile.Text);
    preset.AddOrSetValue(SF_FOLDER, edFFolder.Text);
    preset.AddOrSetValue(SF_EXTENSION, edFExt.Text);

    preset.AddOrSetValue(SF_DOWNLOADED, IntToStr(cbDownloaded.ItemIndex));
    preset.AddOrSetValue(SF_KEYWORDS, edFKeyWords.Text);
    preset.AddOrSetValue(SF_DELETED, BoolToStr(cbDeleted.Checked));

    if cbDate.ItemIndex = -1 then
    begin
      preset.AddOrSetValue(SF_DATE, IntToStr(-1));
      preset.AddOrSetValue(SF_DATE_STR, cbDate.Text);
    end
    else begin
      preset.AddOrSetValue(SF_DATE, IntToStr(cbDate.ItemIndex));
      preset.AddOrSetValue(SF_DATE_STR, '');
    end;

    if cbLibRate.ItemIndex = -1 then
    begin
      preset.AddOrSetValue(SF_LIBRATE, IntToStr(-1));
      preset.AddOrSetValue(SF_LIBRATE_STR, cbLibRate.Text);
    end
    else begin
      preset.AddOrSetValue(SF_LIBRATE, IntToStr(cbLibRate.ItemIndex));
      preset.AddOrSetValue(SF_LIBRATE_STR, '');
    end;

    preset.AddOrSetValue(SF_LANG, IntToStr(cbLang.ItemIndex));
    preset.AddOrSetValue(SF_READED, BoolToStr(cbReaded.Checked));

    try
      Candidate.Save(Settings.SystemFileName[sfPresets]);
    except
      on E: Exception do
        raise EInOutError.Create('Не удалось сохранить пресет. Предыдущие пресеты сохранены. ' + E.Message);
    end;

    Previous := FPresets;
    FPresets := Candidate;
    Candidate := nil;
    Previous.Free;
    PresetIndex := SearchPresetIndex(presetName);
    if PresetIndex < 0 then
      PresetIndex := cbPresetName.Items.Add(presetName);
    cbPresetName.ItemIndex := PresetIndex;
  finally
    Candidate.Free;
  end;
end;

function TfrmMain.LocateAuthor(const Text: string; TargetID: Integer): Boolean;
var
  Node: PVirtualNode;
  Data: PAuthorData;
begin
  Result := False;
  if TargetID <= 0 then tvAuthors.ClearSelection;
  Node := tvAuthors.GetFirst;

  while Assigned(Node) do
  begin
    Data := tvAuthors.GetNodeData(Node);
    Assert(Assigned(Data));
    if ((TargetID > 0) and (Data^.AuthorID = TargetID)) or
       ((TargetID <= 0) and StartsText(Text, Data^.GetFullName)) then
    begin
      if TargetID > 0 then tvAuthors.ClearSelection;
      tvAuthors.Selected[Node] := True;
      tvAuthors.FocusedNode := Node;
      tvAuthors.TopNode := Node;
      tvAuthorsChange(tvAuthors, Node);
      Exit(True);
    end;
    Node := tvAuthors.GetNext(Node);
  end;
end;

function TfrmMain.LocateSeries(const Text: string; TargetID: Integer): Boolean;
var
  Node: PVirtualNode;
  Data: PSeriesData;
begin
  Result := False;
  if TargetID <= 0 then tvSeries.ClearSelection;
  Node := tvSeries.GetFirst;

  while Assigned(Node) do
  begin
    Data := tvSeries.GetNodeData(Node);
    Assert(Assigned(Data));
    if ((TargetID > 0) and (Data^.SeriesID = TargetID)) or
       ((TargetID <= 0) and StartsText(Text, Data^.SeriesTitle)) then
    begin
      if TargetID > 0 then tvSeries.ClearSelection;
      tvSeries.Selected[Node] := True;
      tvSeries.FocusedNode := Node;
      tvSeries.TopNode := Node;
      tvSeriesChange(tvSeries, Node);
      Exit(True);
    end;
    Node := tvSeries.GetNext(Node);
  end;
end;

function TfrmMain.LocateBook(const Text: string; MoveForward: Boolean): Boolean;
var
  Node, Start: PVirtualNode;
  Data: PBookRecord;
  Tree: TBookTree;
  FixedText: string;
begin
  Result := False;
  FixedText := AnsiUpperCase(Trim(Text));
  if FixedText='' then Exit;
  GetActiveTree(Tree);
  if not Assigned(Tree) then Exit;
  Start := nil;
  if MoveForward and Assigned(Tree.FocusedNode) then
    Start := Tree.GetNext(Tree.FocusedNode);
  if not Assigned(Start) then Start := Tree.GetFirst;
  if not Assigned(Start) then Exit;
  Node := Start;
  repeat
    Data := Tree.GetNodeData(Node);
    if Assigned(Data) and (Data.NodeType=ntBookInfo) and
      not Tree.IsEffectivelyFiltered[Node] and (Pos(FixedText,AnsiUpperCase(Data.Title))>0) then
    begin
      Tree.ClearSelection;
      Tree.Selected[Node] := True;
      Tree.FocusedNode := Node;
      Tree.ScrollIntoView(Node,False);
      Exit(True);
    end;
    Node := Tree.GetNext(Node);
    if not Assigned(Node) then Node := Tree.GetFirst;
  until Node=Start;
end;

procedure TfrmMain.LocateAuthorAndBook(const FullAuthorName: string; const BookKey: TBookKey; AuthorID: Integer);
var
  AuthorData: PAuthorData;
  SavedCursor: TCursor;
  Button: TToolButton;
  WasInvisible: Boolean;
begin
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    if BookKey.DatabaseID <> FCollection.CollectionID then
    begin
      Settings.ActiveCollection := BookKey.DatabaseID;
      InitCollection;
    end;

    // Select the link target before loading its books. Do not let a pending
    // prefix search or the first row of a rebuilt selector override the link.
    WasInvisible := FInvisible;
    FInvisible := True;
    try
      tmrSearchA.Enabled := False;
      if Assigned(FFavoriteListCheck) then FFavoriteListCheck.Checked := False;
      FOnlyNewFavoriteBooks := False;
      Button := GetFilterButton(FAuthorBars, FullAuthorName);
      if Assigned(Button) and ((Button <> FLastLetterA) or (AuthorsView in FStaleSelectors)) then
      begin
        InternalSetAuthorFilter(Button);
        Exclude(FStaleSelectors, AuthorsView);
      end;
      if not LocateAuthor(FullAuthorName, AuthorID) then Exit;
      AuthorData := tvAuthors.GetNodeData(tvAuthors.GetFirstSelected);
      if not Assigned(AuthorData) then Exit;
      FLastAuthorID := AuthorData^.AuthorID;
      FLastAuthorStr := AuthorData^.GetFullName;
      SetTextNoChange(edLocateAuthor, FLastAuthorStr);
      FLastAuthorBookID := BookKey;
      Exclude(FLoadedBookViews, AuthorsView);
      ActivateView(AuthorsView);
    finally
      FInvisible := WasInvisible;
    end;
    pgControlChange(nil);
  finally
    Screen.Cursor := SavedCursor;
  end;
end;

procedure TfrmMain.edLocateAuthorKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if ActiveView = AuthorsView then
  begin
    if Key = VK_UP then
      tvAuthors.Perform(WM_KEYDOWN, VK_UP, 0)
    else if Key = VK_DOWN then
      tvAuthors.Perform(WM_KEYDOWN, VK_DOWN, 0)
    else if Key = VK_RETURN then
      frmMain.ActiveControl := tvBooksA;
  end
  else if ActiveView = SeriesView then
  begin
    if Key = VK_UP then
      tvSeries.Perform(WM_KEYDOWN, VK_UP, 0)
    else if Key = VK_DOWN then
      tvSeries.Perform(WM_KEYDOWN, VK_DOWN, 0)
    else if Key = VK_RETURN then
      frmMain.ActiveControl := tvBooksS;
  end;
end;

procedure TfrmMain.edLocateSeriesChange(Sender: TObject);
begin
  if not tmrSearchS.Enabled then
  begin
    tmrSearchS.Enabled := True;
    FTimerDone := False;
  end;
end;

procedure TfrmMain.ShowExpressionEditor(Sender: TObject);
var
  frmEditor: TfrmEditor;
begin
  frmEditor := TfrmEditor.Create(Self);
  try
    frmEditor.Text := (Sender as TMHLButtonedEdit).Text;
    if frmEditor.ShowModal = mrOk then
      (Sender as TMHLButtonedEdit).Text := frmEditor.Text;
  finally
    frmEditor.Free;
  end;
end;

procedure TfrmMain.PresetFieldKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
    acApplyPreset.Execute;
end;

procedure TfrmMain.ShowGenreEditor(Sender: TObject);
var
  frmGenres: TfrmGenreTree;
  Genres: TBookGenres;
  Names, Conditions: TArray<string>;
  I: Integer;
begin
  Assert(Assigned(FCollection));
  frmGenres := TfrmGenreTree.Create(Application);
  try
    FillGenresTree(frmGenres.tvGenresTree, FCollection.GetGenreIterator(gmAll));
    if frmGenres.ShowModal = mrOk then
    begin
      frmGenres.GetSelectedGenres(Genres);

      SetLength(Names, Length(Genres));
      SetLength(Conditions, Length(Genres));
      for I := 0 to High(Genres) do
      begin
        Names[I] := Genres[I].GenreAlias;
        Conditions[I] := Format('(g.GenreCode = "%s")', [Genres[I].GenreCode]);
      end;
      edFGenre.Text := TArrayUtils.Join(Names, ' / ');
      edFGenre.Hint := TArrayUtils.Join(Conditions, ' OR ');
    end;
  finally
    frmGenres.Free;
  end;
end;

procedure TfrmMain.edFGenreKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = Chr(8) then
  begin
    edFGenre.Text := '';
    edFGenre.Hint := '';
  end;
  Key := Chr(0);
end;

procedure TfrmMain.ShowAboutExecute(Sender: TObject);
var
  frmAbout: TfrmAbout;
begin
  frmAbout := TfrmAbout.Create(Application);
  try
    frmAbout.ShowModal;
  finally
    frmAbout.Free;
  end;
end;

procedure TfrmMain.miActiveCollectionClick(Sender: TObject);
var
  i: Integer;
begin
  i := (Sender as TMenuItem).Tag;
  (Sender as TMenuItem).Checked := True;
  Settings.ActiveCollection := i;
  InitCollection;
end;

function TfrmMain.ReadSavedBookText(const Saved: TBookRecord;
  const BookCollection: IBookCollection; PersonalOnly: Boolean): TBookRecord;
var Stored: TBookRecord; Namespace: string;
begin
  Result := Saved;
  // A reused positive catalogue key must not supply the text for a personal card.
  if PersonalOnly then
  begin
    if ReaderTryGetPersonalBook(FSystemData, BookCollection, Saved, Stored) then Result := Stored;
    Exit;
  end;
  try
    Stored := Default(TBookRecord);
    Namespace := '';
    if Assigned(BookCollection) then
    begin
      BookCollection.GetBookRecord(Saved.BookKey, Stored, True);
      Namespace := VarToStr(BookCollection.GetProperty(PROP_SOURCE_LIBRARY));
    end;
    if (Stored.NodeType = ntBookInfo) and Stored.BookKey.IsSameAs(Saved.BookKey) and
      ReaderBookMatchesExpectedIdentity(Saved.LibID, ReaderBookPhysicalIdentity(Saved), Stored, Namespace) then
    begin
      Result.Review := Stored.Review;
      Result.Annotation := Stored.Annotation;
      Result.KeyWords := Stored.KeyWords;
    end
    else if ReaderTryGetPersonalBook(FSystemData, BookCollection, Saved, Stored) then
      Result := Stored;
  except
    // Keep the list's saved text if the collection becomes unavailable.
  end;
end;

function TfrmMain.StorePreviewReview(const Saved: TBookRecord; PersonalOnly: Boolean;
  const Namespace, URL, Previous, Review: string; out Failure: string): Boolean;
var Collection: IBookCollection; Stored, Changed: TBookRecord;
  Outcome: TReaderPersonalWriteResult; Node: PVirtualNode; Data: PBookRecord;
begin
  Result := False;
  Failure := 'Карточка книги изменилась или недоступна. Сохранённые отзывы оставлены.';
  if FFormBusy or not Assigned(FCollection) then Exit;
  try Collection := FSystemData.GetCollection(Saved.BookKey.DatabaseID); except Exit; end;
  if not Assigned(Collection) or Collection.InBulkOperation or
    (VarToStr(Collection.GetProperty(PROP_SOURCE_LIBRARY)) <> Namespace) or
    (Collection.GetViewURL(Saved.LibID) <> URL) then Exit;
  Stored := ReadSavedBookText(Saved, Collection, PersonalOnly);
  if Stored.Review <> Previous then
  begin Failure := 'Отзывы уже изменены в другом окне. Новая загрузка их не заменила.'; Exit; end;
  Changed := Saved; Changed.Review := Review;
  Outcome := TryStoreReaderBookPersonal(Collection, FSystemData, Changed, [bpfReview], PersonalOnly);
  if Outcome = rpwRejected then Exit;
  if Outcome = rpwCatalog then
    UpdateNodes(Saved.BookKey,
      procedure(BookData: PBookRecord)
      begin
        if Assigned(BookData) and ReaderBookMatchesExpectedIdentity(Saved.LibID,
          ReaderBookPhysicalIdentity(Saved), BookData^, Namespace) then
        begin BookData^.Review := Review; Include(BookData^.BookProps, bpHasReview); end;
      end)
  else
  begin
    Node := tvBooksF.GetFirst;
    while Assigned(Node) do
    begin
      Data := tvBooksF.GetNodeData(Node);
      if Assigned(Data) and Data^.BookKey.IsSameAs(Saved.BookKey) and
        ReaderBookMatchesExpectedIdentity(Saved.LibID, ReaderBookPhysicalIdentity(Saved), Data^, Namespace) then
      begin
        Data^.Review := Review; Include(Data^.BookProps, bpHasReview);
        tvBooksF.InvalidateNode(Node);
      end;
      Node := tvBooksF.GetNext(Node);
    end;
  end;
  Failure := ''; Result := True;
end;

procedure TfrmMain.BookDetailsUpdate(Sender: TObject);
var Tree: TBookTree; Node: PVirtualNode; Book: PBookRecord; Available: Boolean;
begin
  Available := False;
  if Assigned(FCollection) and not FStartupLoading and not FBookListLoading and (ActiveView <> DownloadView) then
  begin
    GetActiveTree(Tree);
    if Assigned(Tree) then
    begin
      Node := Tree.FocusedNode;
      if Assigned(Node) and not Tree.IsEffectivelyFiltered[Node] then
      begin
        Book := Tree.GetNodeData(Node);
        Available := Assigned(Book) and (Book^.NodeType = ntBookInfo);
      end;
    end;
  end;
  // Action updates also run while Windows tracks the menu. Publish the final state once.
  acBookDetails.Enabled := Available;
end;

procedure TfrmMain.ShowBookInfo(Sender: TObject);
begin
  ShowBookInfoPage(Sender, nil);
end;

procedure TfrmMain.ShowBookInfoPage(Sender: TObject; EditDescription: PBookRecord);
var
  Tree: TBookTree;
  Data: PBookRecord;
  frmBookDetails: TfrmBookDetails;

  bookStream: TStream;
  ReviewEditable, LocalReadable: Boolean;
  BookCollection: IBookCollection;
  AuthorNames: TArray<string>; I: Integer;

  URL: string;

  strReview, strAnnotation, PreviousReview: string;
  ChangedFields: TBookPersonalFields;
  Saved, Stored, DetailsBook, Changed, BeforeRelink: TBookRecord;
  PersonalOnly, RetrySave, Relinked: Boolean;
  Outcome: TReaderPersonalWriteResult;
  DraftPath, DraftText, Namespace: string;
  DraftHandle: THandle; DraftStream: THandleStream; DraftBytes: TBytes;
  GroupNode: PVirtualNode; GroupData: PBookRecord; Modal: Integer;
  PreviewPanel: TInfoPanel;
begin
  GetActiveTree(Tree);
  Data := EditDescription;
  if not Assigned(Data) then
  begin
    BookDetailsUpdate(acBookDetails);
    if not acBookDetails.Enabled then Exit;
    Data := Tree.GetNodeData(Tree.FocusedNode);
  end;

  Saved := Data^; PersonalOnly := (Tree = tvBooksF) or (Saved.BookKey.BookID <= 0);
  PreviewPanel := nil;
  if (Sender is TButton) and (TButton(Sender).Parent is TInfoPanel) then
    PreviewPanel := TInfoPanel(TButton(Sender).Parent);
  BookCollection := nil;
  try BookCollection := FSystemData.GetCollection(Saved.BookKey.DatabaseID); except end;
  Relinked := False;
  FFormBusy := True;
  try
    ReviewEditable := (Saved.BookKey.BookID <= 0) or
      (Saved.BookKey.DatabaseID = FCollection.CollectionID);

    frmBookDetails := TfrmBookDetails.Create(Application);
    try
      Stored := ReadSavedBookText(Saved, BookCollection, PersonalOnly);
      DetailsBook := Saved;
      DetailsBook.KeyWords := Stored.KeyWords;
      LocalReadable := (bpIsLocal in Saved.BookProps) and CatalogBookAvailable(Saved, False) and
        FileExists(Saved.GetBookFileName);
      frmBookDetails.ConfigureDescription(Saved, ReviewEditable, LocalReadable);
      if LocalReadable then
      begin
        try
          bookStream := Data^.GetBookDescriptorStream(False);
          try
            frmBookDetails.FillBookInfo(DetailsBook, bookStream)
          finally
            FreeAndNil(bookStream);
          end;
        except
          // Скорее всего произошла ошибка при чтении файла (не найден, а должен был быть)
          // или при парсинге книги (загрузили какую-то ерунду).
          on e: Exception do
          begin
            if not FileExists(Saved.GetBookFileName) then
            begin
              frmBookDetails.ConfigureDescription(Saved, ReviewEditable, False);
              frmBookDetails.FillBookInfo(DetailsBook, nil);
            end
            else if e is ENotSupportedException then frmBookDetails.FillBookInfo(DetailsBook, nil)
            else
              frmBookDetails.FillBookInfo(DetailsBook, nil, 'Не удалось прочитать сведения: ' + e.Message);
          end;
        end;
      end
      else
        frmBookDetails.FillBookInfo(DetailsBook, nil);

      if CanRelinkMissingBook(Saved, BookCollection) then
        frmBookDetails.ConfigureRelink(
          procedure
          begin
            BeforeRelink := Saved;
            if not PickRelinkedBook(frmBookDetails, BookCollection, Saved) then Exit;
            Relinked := True;
            frmBookDetails.ConfigureRelink(nil);
            frmBookDetails.ConfigureDescription(Saved, ReviewEditable, True);
            DetailsBook.Folder := Saved.Folder; DetailsBook.FileName := Saved.FileName;
            DetailsBook.FileExt := Saved.FileExt; DetailsBook.Size := Saved.Size;
            frmBookDetails.FillBookInfo(DetailsBook, nil);
          end);

      frmBookDetails.mmReview.ReadOnly := not ReviewEditable;
      SetLength(AuthorNames, Length(Data^.Authors));
      for I := 0 to High(AuthorNames) do AuthorNames[I] := Data^.Authors[I].GetFullName;
      if Assigned(BookCollection) then
        frmBookDetails.AuthorInformation.Configure(Saved.CollectionRoot,
          BookCollection.GetProperty(PROP_AUTHOR_INFO_FOLDER), AuthorNames,
          procedure(Folder: string)
          begin if Assigned(BookCollection) then BookCollection.SetProperty(PROP_AUTHOR_INFO_FOLDER, Folder); end);

      URL := '';
      if Assigned(BookCollection) and not isPrivateCollection(BookCollection.CollectionCode) then
      begin
        URL := BookCollection.GetViewURL(Data^.LibID);

        frmBookDetails.AllowOnlineReview(URL);
      end;

      frmBookDetails.Review := Stored.Review;
      frmBookDetails.LoadDescription(Stored.Annotation);
      if Assigned(EditDescription) then
        frmBookDetails.FocusDescription;
      PreviousReview := frmBookDetails.Review;
      if not Assigned(EditDescription) and not PersonalOnly and (Stored.Review = '') and
        IsOnline and ReviewEditable and Settings.AutoLoadReview then
        DownloadReview(frmBookDetails, URL);
      if Assigned(PreviewPanel) and PreviewPanel.ReviewsVisible then
        frmBookDetails.pcBookInfo.ActivePage := frmBookDetails.tsReview;

      Namespace := ''; if Assigned(BookCollection) then
        try Namespace := VarToStr(BookCollection.GetProperty(PROP_SOURCE_LIBRARY)); except end;
      RetrySave := False;
      repeat
        Modal := frmBookDetails.ShowModal;
        if RetrySave and (Modal = mrCancel) then
          if MHLShowWarning('Изменения пока не сохранены. Закрыть редактор и отказаться от них?', mbYesNo) = mrYes then Exit
          else Continue;
        if ReviewEditable and (Modal <> mrOk) then Exit;
        if not frmBookDetails.ReviewChanged then Exit;
        strReview := frmBookDetails.Review; strAnnotation := frmBookDetails.AnnotationForSave;
        ChangedFields := [];
        if strReview <> PreviousReview then Include(ChangedFields, bpfReview);
        if frmBookDetails.AnnotationChanged then Include(ChangedFields, bpfAnnotation);
        if ChangedFields = [] then Exit;
        Changed := Saved; Changed.Review := strReview; Changed.Annotation := strAnnotation;
        Outcome := rpwRejected;
        if ReviewEditable then
          Outcome := TryStoreReaderBookPersonal(BookCollection, FSystemData, Changed,
            ChangedFields, PersonalOnly);
        if Outcome <> rpwRejected then
        begin
          if Outcome = rpwCatalog then
            UpdateNodes(Saved.BookKey,
              procedure(BookData: PBookRecord)
              begin
                if Assigned(BookData) and ReaderBookMatchesExpectedIdentity(Saved.LibID,
                  ReaderBookPhysicalIdentity(Saved), BookData^, Namespace) then
                begin
                  if bpfAnnotation in ChangedFields then BookData^.Annotation := strAnnotation;
                  if bpfReview in ChangedFields then
                  begin
                    BookData^.Review := strReview;
                    if strReview <> '' then Include(BookData^.BookProps,bpHasReview)
                    else Exclude(BookData^.BookProps,bpHasReview);
                  end;
                end;
              end)
          else
          begin
            GroupNode := tvBooksF.GetFirst;
            while Assigned(GroupNode) do
            begin
              GroupData := tvBooksF.GetNodeData(GroupNode);
              if Assigned(GroupData) and GroupData^.BookKey.IsSameAs(Saved.BookKey) and
                ReaderBookMatchesExpectedIdentity(Saved.LibID, ReaderBookPhysicalIdentity(Saved), GroupData^, Namespace) then
              begin
                if bpfAnnotation in ChangedFields then GroupData^.Annotation := strAnnotation;
                if bpfReview in ChangedFields then
                begin
                  GroupData^.Review := strReview;
                  if strReview <> '' then Include(GroupData^.BookProps,bpHasReview)
                  else Exclude(GroupData^.BookProps,bpHasReview);
                end;
                tvBooksF.InvalidateNode(GroupNode);
              end;
              GroupNode := tvBooksF.GetNext(GroupNode);
            end;
            StatusMessage := 'Изменения сохранены в личной карточке.';
          end;
          if Assigned(PreviewPanel) and (bpfReview in ChangedFields) then PreviewPanel.SetSavedReview(strReview);
          if bpfAnnotation in ChangedFields then RefreshBookInfo(Tree);
          Exit;
        end;
        // Publish a fresh, durable draft without replacing an existing file.
        DraftHandle := INVALID_HANDLE_VALUE; DraftPath := '';
        try
          DraftPath := TPath.Combine(Settings.DataDir, 'ReviewDrafts'); ForceDirectories(DraftPath);
          DraftPath := TPath.Combine(DraftPath, TGUID.NewGuid.ToString + '.txt');
          DraftText := 'Книга: ' + Saved.Title + sLineBreak + 'LibID: ' + Saved.LibID + sLineBreak +
            'Коллекция/номер: ' + IntToStr(Saved.BookKey.DatabaseID) + '/' + IntToStr(Saved.BookKey.BookID) +
            sLineBreak + sLineBreak + 'Отзыв:' + sLineBreak + strReview + sLineBreak + sLineBreak +
            'Аннотация:' + sLineBreak + strAnnotation;
          DraftHandle := CreateFile(PChar(DraftPath), GENERIC_WRITE, 0, nil, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
          if DraftHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
          DraftStream := THandleStream.Create(DraftHandle);
          try
            DraftBytes := TEncoding.UTF8.GetBytes(DraftText);
            if Length(DraftBytes) > 0 then DraftStream.WriteBuffer(DraftBytes[0], Length(DraftBytes));
            if not FlushFileBuffers(DraftHandle) then RaiseLastOSError;
          finally DraftStream.Free; end;
          CloseHandle(DraftHandle); DraftHandle := INVALID_HANDLE_VALUE;
          MHLShowInfo('Карточка книги недоступна для записи. Исходные данные не затронуты. ' +
            'Ваш текст сохранён в файле:' + sLineBreak + DraftPath);
          Exit;
        except
          on E: Exception do
          begin
            if DraftHandle <> INVALID_HANDLE_VALUE then
            begin CloseHandle(DraftHandle); DraftHandle := INVALID_HANDLE_VALUE; SysUtils.DeleteFile(DraftPath); end;
            MHLShowInfo('Не удалось сохранить отзыв и черновик. Текст остался в редакторе.' + sLineBreak + E.Message);
            RetrySave := True;
          end;
        end;
      until False;
    finally FreeAndNil(frmBookDetails); end;
  finally
    FFormBusy := False;
    if Relinked then RefreshRelinkedBook(BeforeRelink, Saved);
  end;
end;

procedure TfrmMain.QuitAppExecute(Sender: TObject);
begin
  Close;
end;

procedure TfrmMain.pmiCheckAllClick(Sender: TObject);
begin
  Selection(True);
end;

procedure TfrmMain.pmAuthorPopup(Sender: TObject);
var Author: TAuthorData; Key: string; Personal: TAuthorPersonalEntry;
begin
  UpdateFavoriteControls;
  FFavoriteContextMenu.Visible := ActiveView = AuthorsView;
  FFavoriteContextMenu.Enabled := FFavoriteToggleMenu.Enabled;
  FFavoriteContextMenu.Caption := FFavoriteToggleMenu.Caption;
  FPersonalRatingMenu.Visible:=ActiveView=AuthorsView;
  FPersonalHideMenu.Visible:=FPersonalRatingMenu.Visible;
  FPersonalRatingMenu.Enabled:=SelectedFavoriteAuthor(Author,Key);
  FPersonalHideMenu.Enabled:=FPersonalRatingMenu.Enabled;
  if FPersonalRatingMenu.Enabled then
  begin
    Personal:=FavoriteStore.PersonalEntry(Author.LastName,Author.FirstName,Author.MiddleName);
    for var I:=0 to FPersonalRatingMenu.Count-1 do
      FPersonalRatingMenu.Items[I].Checked:=FPersonalRatingMenu.Items[I].Tag=Personal.Rating;
    if Personal.Hidden then FPersonalHideMenu.Caption:='Показывать автора'
    else FPersonalHideMenu.Caption:='Скрыть автора';
  end;
  miAddToSearch.Visible := ActiveView = AuthorsView;
  FGenreCodesMenu.Visible:=Assigned(FCollection) and (ActiveView=GenresView);
  FGenreCodesMenu.Enabled:=not FFormBusy and not FBookListLoading;
  FGenreCodesMenu.Checked:=Settings.ShowGenreCodes;
  var GenreViewActive:=FGenreCodesMenu.Visible and not IsOnline;
  var CanEditGenre:=GenreViewActive and FGenreCodesMenu.Enabled and not Assigned(FBookDeletionOperation)
    and not FBookDeletionNeedsRecovery;
  var OnlyLeaves:=True;
  if GenreViewActive then
  begin
    var Node:=tvGenres.GetFirstSelected;
    while Assigned(Node) do
    begin
      var G:PGenreData:=tvGenres.GetNodeData(Node);
      if not Assigned(G) or (G.GenreCode=UNKNOWN_GENRE_CODE) or G.HasSubgenres or (Node^.ChildCount>0) then
      begin OnlyLeaves:=False; Break; end;
      Node:=tvGenres.GetNextSelected(Node);
    end;
  end;
  for var Action:=Low(TCatalogGenreAction) to High(TCatalogGenreAction) do
  begin
    FGenreEditMenus[Action].Visible:=GenreViewActive;
    FGenreEditMenus[Action].Enabled:=CanEditGenre and ((Action=cgCreateGenre) or
      (OnlyLeaves and (((Action=cgRenameGenre) and (tvGenres.SelectedCount=1)) or
       ((Action=cgMergeGenres) and (tvGenres.SelectedCount>=2)) or
       ((Action=cgRemoveGenres) and (tvGenres.SelectedCount>0)))));
  end;
  FSelectorMergeMenu.Visible:=Assigned(FCollection) and not IsOnline and
    (ActiveView in [AuthorsView,SeriesView,PublisherSeriesView,PublishersView]);
  if FSelectorMergeMenu.Visible then
  begin
    var CanMerge:=not FFormBusy and not FBookListLoading and not Assigned(FBookDeletionOperation) and not FBookDeletionNeedsRecovery;
    if ActiveView=PublishersView then
    begin
      FSelectorMergeMenu.Caption:='Объединить выбранные издательства…';
      FSelectorMergeMenu.Enabled:=CanMerge and FPublishers.PublisherList.Ready and
        (FPublishers.PublisherList.List.SelectedCount>=2);
    end
    else
    begin
      var Mode: TBookIteratorMode;
      FSelectorMergeMenu.Enabled:=(Length(SelectedDeletionSelectors(Mode))>=2) and CanMerge;
      case Mode of
        bmByAuthor: FSelectorMergeMenu.Caption:='Объединить выбранных авторов…';
        bmBySeries: FSelectorMergeMenu.Caption:='Объединить выбранные серии…';
        bmByPublisherSeries: FSelectorMergeMenu.Caption:='Объединить выбранные книжные серии…';
      end;
    end;
  end;
  FSelectorDeleteMenu.Visible:=Assigned(FCollection) and (IsLocal or IsOnline) and
    (ActiveView in [AuthorsView,SeriesView,PublisherSeriesView,GenresView]);
  FSelectorDeleteSeparator.Visible:=FSelectorDeleteMenu.Visible;
  if FSelectorDeleteMenu.Visible then
  begin
    var Mode:TBookIteratorMode;
    FSelectorDeleteMenu.Enabled:=(Length(SelectedDeletionSelectors(Mode))>0) and
      not FFormBusy and not FBookListLoading;
    case Mode of
      bmByAuthor: FSelectorDeleteMenu.Caption:='Удалить книги выбранных авторов…';
      bmBySeries: FSelectorDeleteMenu.Caption:='Удалить книги выбранных серий…';
      bmByPublisherSeries: FSelectorDeleteMenu.Caption:='Удалить книги выбранных книжных серий…';
      bmByGenre: FSelectorDeleteMenu.Caption:='Удалить книги выбранных жанров…';
    end;
  end;
end;

procedure TfrmMain.pmiDeselectAllClick(Sender: TObject);
begin
  Selection(False);
end;

procedure TfrmMain.pmiSelectAllClick(Sender: TObject);
var
  Tree: TBookTree;
  Node: PVirtualNode;
begin
  GetActiveTree(Tree);
  Tree.BeginUpdate;
  try
    Node := Tree.GetFirst;
    while Assigned(Node) do
    begin
      Tree.Selected[Node] := not Tree.IsEffectivelyFiltered[Node];
      Node := Tree.GetNext(Node);
    end;
  finally Tree.EndUpdate; end;
end;

procedure TfrmMain.pmMarkSelectedClick(Sender: TObject);
var
  Node: PVirtualNode;
  Tree: TBookTree;
begin
  GetActiveTree(Tree);
  Tree.BeginUpdate;
  try
    Node := Tree.GetFirstSelected;
    while Assigned(Node) do
    begin
      Node.CheckState := csCheckedNormal;
      Node := Tree.GetNextSelected(Node);
    end;
  finally
    Tree.EndUpdate;
  end;
end;

procedure TfrmMain.GoSiteExecute(Sender: TObject);
begin
  SimpleShellExecute(Handle, PROGRAM_HOMEPAGE);
end;

procedure TfrmMain.miGoToAuthorClick(Sender: TObject);
var
  Tree: TBookTree;
  Node: PVirtualNode;
  Data: PBookRecord;
  BookKey: TBookKey;
  FullAuthorName: string;
begin
  Assert(Assigned(FCollection));
  GetActiveTree(Tree);

  Node := Tree.FocusedNode;
  Assert(Assigned(Node));

  Data := Tree.GetNodeData(Node);

  if not Assigned(Data) then
    Exit;

  if (Data^.nodeType <> ntBookInfo) then
  begin
    if not Tree.HasChildren[Node] then
      Exit;
    repeat
      Node := Tree.GetFirstChild(Node);
      Data := Tree.GetNodeData(Node);
    until (Data^.nodeType = ntBookInfo);
  end;

  Assert(Length(Data^.Authors) > 0);
  FullAuthorName := Data^.Authors[0].GetFullName;
  BookKey := Data^.BookKey;

  LocateAuthorAndBook(FullAuthorName, BookKey, Data^.Authors[0].AuthorID);
end;

procedure TfrmMain.ShowCollectionStatisticsExecute(Sender: TObject);
var
  frmStat: TfrmStat;
begin
  Assert(Assigned(FCollection));
  frmStat := TfrmStat.Create(Application);
  try
    frmStat.LoadCollectionInfo(FCollection);
    frmStat.ShowModal;
  finally
    frmStat.Free;
  end;
end;

procedure TfrmMain.SyncFilesExecute(Sender: TObject);
begin
  Assert(Assigned(FCollection));
  UpdatePositions;

  if isOnlineCollection(FCollection.CollectionCode) then
    unit_Utils.SyncOnLineFiles(FCollection.CollectionID)
  else
  begin
    unit_Utils.SyncFolders(FCollection.CollectionID);
    // Пока это нужно, т к рабочий поток не сообщает основному об изменении свойств книги
    InitCollection;
  end;
end;

procedure TfrmMain.UpdateMissingBooksCommand(Sender: TObject);
begin
  var Item := FindComponent('miMissingBookRecords') as TMenuItem;
  if Assigned(Item) then
  begin
    Item.Visible := Assigned(FCollection) and isLocalCollection(FCollection.CollectionCode);
    Item.Enabled := Item.Visible and not FFormBusy and not FStartupLoading and not FBookListLoading and
      not Assigned(FBookDeletionOperation) and not FBookDeletionNeedsRecovery;
  end;
end;

procedure TfrmMain.ReviewMissingBooksExecute(Sender: TObject);
begin
  if not Assigned(FCollection) or not isLocalCollection(FCollection.CollectionCode) or FFormBusy or
    FStartupLoading or FBookListLoading or Assigned(FBookDeletionOperation) or FBookDeletionNeedsRecovery or
    CompressionBlocksCatalogChange then Exit;
  var CollectionID := FCollection.CollectionID;
  var Changed := False;
  FFormBusy := True;
  try
    try
      Changed := ReviewMissingBookRecords(Self, FSystemData.GetCollectionInfo(CollectionID));
    except
      on E: Exception do begin LogDiagnosticError('missing-book-records', E); MHLShowWarning(E.Message); end;
    end;
  finally FFormBusy := False; end;
  if Changed then RefreshAfterBookDeletion(CollectionID, True, False);
end;

procedure TfrmMain.UpdateOnlineCollectionExecute(Sender: TObject);
var
  ActiveCollectionID: Integer;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  if CheckLibUpdates(False) then
  begin
    UpdatePositions;

    ActiveCollectionID := FCollection.CollectionID;
    StartLibUpdate;
    Settings.ActiveCollection := ActiveCollectionID;
    InitCollection;
  end;
end;

procedure TfrmMain.LibraryUpdateSourcesExecute(Sender: TObject);
begin OpenLibraryUpdateSources(nil); end;

procedure TfrmMain.OpenLibraryUpdateSources(const Restart:ILibraryUpdateRestart);
var Dialog:TfrmLibraryUpdateSources; CollectionID,NewID:Integer; Changed:Boolean;
  Target:IBookCollection; Pending:ILibraryUpdateRestart; Required:TArray<string>;
  Request:TLibraryUpdateRestartRequest;
begin
  if FFormBusy or FStartupLoading or FBookListLoading or CompressionBlocksCatalogChange then
  begin
    if Assigned(Restart) then raise EInvalidOperation.Create('Коллекция занята. Проверьте обновление заново.');
    Exit;
  end;
  Target:=FCollection;
  if Assigned(Restart) then
  begin
    Request:=Restart.Request;
    Target:=FSystemData.GetCollection(Request.Identity.SourceID);
    if not Assigned(Target) then raise EReadError.Create('Коллекция для продолжения обновления недоступна.');
  end;
  if not Assigned(Target) then Exit;
  CollectionID:=Target.CollectionID; Changed:=False;
  Dialog:=TfrmLibraryUpdateSources.CreateForCollection(Self,Target);
  FFormBusy:=True;
  try
    Dialog.BeforeApply:=LibraryUpdateSourcesBeginApply;
    Dialog.AllowModuleRestart:=True;
    if Assigned(Restart) then Dialog.RestoreRestart(Restart);
    Dialog.ShowModal; Changed:=Dialog.Committed; NewID:=Dialog.PublishedCollectionID;
    Pending:=Dialog.PendingRestart;
    Required:=Copy(Dialog.RestartComponents);
  finally Dialog.Free; FFormBusy:=False; end;
  if Assigned(Pending) then
  begin
    EnsureProgramUpdateForm;
    FProgramUpdateForm.RequestComponents(Required,
      'Для упаковки новых книг нужны дополнительные модули. После установки откроется проверенное обновление.',
      True,function:string begin Result:=Pending.Arm; end,
      procedure begin Pending.Disarm; end);
  end
  else if Changed then
  begin
    if NewID>0 then CollectionID:=NewID;
    NotifyFavoriteCatalogChanged(TArray<Integer>.Create(CollectionID));
    Settings.ActiveCollection:=CollectionID; InitCollection;
    if NewID=0 then QueueCollectionCompressionOffer(CollectionID);
  end;
end;

procedure TfrmMain.LibraryUpdateSourcesBeginApply(Sender: TObject);
begin
  if Assigned(FOPDSForm) then FOPDSForm.StopServer;
  UpdatePositions;
end;

procedure TfrmMain.ShowLibraryUpdateRecoveryReport(Sender: TObject);
begin
  if Sender is TTimer then TTimer(Sender).Enabled:=False;
  ShowOperationReport(Self,'Восстановление обновления коллекции','LibraryUpdateRecoveryReport',
    'Восстановление не завершено. Проверьте причины ниже. Резервные копии и журналы сохранены.',
    DMUser.LibraryUpdateRecoveryWarnings.Text);
end;

procedure TfrmMain.LibraryUpdateActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled:=Assigned(FCollection) and not FFormBusy and not FStartupLoading and not FBookListLoading;
end;

procedure TfrmMain.UpdateCollectionFromFileExecute(Sender: TObject);
var
  ActiveCollectionID: Integer;
  Succeeded, CommittedChanges, OpenUpdatedBooks: Boolean;
begin
  if CompressionBlocksCatalogChange then Exit;
  if not Assigned(FCollection) or FFormBusy or FStartupLoading or FBookListLoading then Exit;
  try
    if IsPackedCollectionCatalog(FCollection.GetProperty(PROP_DATAFILE)) then
    begin
      PackCollection(True);
      Exit;
    end;
  except
    on E:Exception do
    begin
      MessageDlg('Не удалось проверить каталог перед обновлением.'+sLineBreak+E.Message,mtError,[mbOK],0);
      Exit;
    end;
  end;
  if Assigned(FOPDSForm) then FOPDSForm.StopServer;
  UpdatePositions;

  ActiveCollectionID := FCollection.CollectionID;
  Succeeded := unit_Utils.ManualCollectionUpdate(ActiveCollectionID, Settings.SystemFileName[sfUpdateLog],
    CommittedChanges, OpenUpdatedBooks);
  if CommittedChanges then NotifyFavoriteCatalogChanged(TArray<Integer>.Create(ActiveCollectionID));
  if Succeeded or CommittedChanges then
  begin
    Settings.ActiveCollection := ActiveCollectionID;
    InitCollection;
    if OpenUpdatedBooks then ShowUpdatedBooks(ActiveCollectionID);
    if CommittedChanges then QueueCollectionCompressionOffer(ActiveCollectionID);
  end;
end;

procedure TfrmMain.UpdateCollectionFromFileUpdate(Sender: TObject);
var
  Action: TAction;
begin
  Assert(Sender is TAction);

  Action := Sender as TAction;
  Action.Enabled := Assigned(FCollection);
end;

procedure TfrmMain.mi_dwnl_LocateAuthorClick(Sender: TObject);
var
  Data: PDownloadData;
begin
  Data := tvDownloadList.GetNodeData(tvDownloadList.FocusedNode);
  if Assigned(Data) then
  begin
    LocateAuthorAndBook(Data.Author, Data^.BookKey);
  end;
end;

procedure TfrmMain.N27Click(Sender: TObject);
begin
  DeleteFile(Settings.SystemFileName[sfColumnsStore]);
  SetColumns;
  SetHeaderPopUp;
end;

procedure TfrmMain.CompactDataBaseExecute(Sender: TObject);
begin
  if CompressionBlocksCatalogChange then Exit;
  if Assigned(FOPDSForm) then FOPDSForm.StopServer;
  Assert(Assigned(FCollection));
  FCollection.CompactDatabase;
end;

procedure TfrmMain.Conver2FBDExecute(Sender: TObject);
var
  Tree: TBookTree;
  Node: PVirtualNode;
  Data: PBookRecord;
  frmConvert: TfrmConvertToFBD;
begin
  if CompressionBlocksCatalogChange then Exit;
  if (ActiveView = DownloadView) then
  begin
    MHLShowWarning(rstrNotFromDownloadsError);
    Exit;
  end;

  GetActiveTree(Tree);
  Node := Tree.GetFirstSelected;
  Data := Tree.GetNodeData(Node);
  if not Assigned(Data) or (Data^.nodeType <> ntBookInfo) then
    Exit;

  if (AnsiLowerCase(Data^.FileExt) = FB2_EXTENSION) then
  begin
    MHLShowWarning(Format(rstrNotForExtension, [Data^.FileExt]));
    Exit;
  end;

  frmConvert := TfrmConvertToFBD.Create(Application);
  try
    frmConvert.OnGetBook := OnGetBookHandler;
    frmConvert.OnReadBook := OnReadBookHandler;
    frmConvert.OnSelectBook := OnSelectBookHandler;
    frmConvert.OnChangeBook2Zip := OnChangeBook2ZipHandler;

    frmConvert.ShowModal;
  finally
    frmConvert.Free;
  end;
end;

procedure TfrmMain.N33Click(Sender: TObject);
begin
  Close;
end;

procedure TfrmMain.ClearReadFolderExecute(Sender: TObject);
var
  dirPath: string;
begin
  if Assigned(FOPDSForm) then FOPDSForm.StopServer;
  dirPath := Settings.ReadPath;
  if DirectoryExists(dirPath) then
    ClearReadFolder(dirPath,Settings.ReadDir<>'');
  ClearBookCache;
  BookCacheActionUpdate(nil);
end;

procedure TfrmMain.BookCacheActionUpdate(Sender: TObject);
begin
  if (Sender<>nil) and (GetTickCount64-FCacheMenuUpdated<1000) then Exit;
  FCacheMenuUpdated:=GetTickCount64; ScheduleBookCacheMaintenance;
  acToolsClearReadFolder.Caption:='Очистить кэш — '+BookCacheSizeText(BookCacheUsage);
end;

procedure TfrmMain.ShowDiagnosticsExecute(Sender: TObject);
begin unit_Diagnostics.ShowDiagnostics(Self); end;

procedure TfrmMain.Export2HTMLExecute(Sender: TObject);
var
  Tree: TBookTree;
begin
  GetActiveTree(Tree);
  SimpleShellExecute(Handle, Export2HTML((Sender as TAction).Tag, Settings.TempPath, Tree));
end;

procedure TfrmMain.ExportUserDataExecute(Sender: TObject);
var
  FileName: string;
  Data: TUserData;
begin
  Assert(Assigned(FCollection));
  if not unit_Helpers.GetFileName(fnSaveUserData, FileName) then
    Exit;

  Data := TUserData.Create;
  try
    FCollection.ExportUserData(Data);
    Data.FavoriteAuthors:=FavoriteStore.Entries;
    Data.PersonalAuthors:=FavoriteStore.PersonalEntries;
    Data.Save(FileName);
  finally
    Data.Free;
  end;
end;

procedure TfrmMain.SelectColumnsExecute(Sender: TObject);
var
  Tree: TBookTree;
  PopupPosition: TPoint;
begin
  if FFormBusy or (ActiveView = DownloadView) then Exit;
  GetActiveTree(Tree);
  if not Assigned(Tree) then Exit;
  SetHeaderPopUp;
  PopupPosition := Tree.ClientToScreen(Point(0, Tree.Header.Height));
  pmHeaders.Popup(PopupPosition.X, PopupPosition.Y);
end;

procedure TfrmMain.SelectColumnsUpdate(Sender: TObject);
begin
  acViewSelectColumns.Enabled := not FFormBusy and (ActiveView <> DownloadView);
end;

procedure TfrmMain.SetBookListTotals(Tree: TBookTree; VisibleCount, TotalCount: Integer);
var Text, FilterNames: string; TotalLabel: TLabel; Button: TButton; Filters: TBookColumnFilters;
begin
  if Assigned(FCoverGrid) then FCoverGrid.RefreshOrder(Tree);
  Filters := TBookColumnFilters.ForTree(Tree);
  UpdateBookFilterIndicators(Tree);
  Tree.Invalidate;
  TotalLabel := nil;
  case Tree.Tag of
    PAGE_AUTHORS: TotalLabel := lblBooksTotalA;
    PAGE_SERIES: TotalLabel := lblBooksTotalS;
    PAGE_GENRES: TotalLabel := lblBooksTotalG;
    PAGE_SEARCH: TotalLabel := lblTotalBooksFL;
    PAGE_FAVORITES: TotalLabel := lblBooksTotalF;
    PAGE_PUBLISHER_SERIES: TotalLabel := FPublisher.Total;
    PAGE_PUBLISHERS: TotalLabel := FPublishers.Total;
  end;
  if Assigned(TotalLabel) then
  begin
    Button := FColumnReset[Tree.Tag];
    if not Assigned(Button) then
    begin
      Button := TButton.Create(Self); FColumnReset[Tree.Tag] := Button;
      Button.Visible := False;
      Button.Parent := TotalLabel.Parent; Button.Caption := 'Сбросить фильтры столбцов';
      Button.Width := MulDiv(176,Tree.CurrentPPI,96); Button.Height := MulDiv(24,Tree.CurrentPPI,96);
      Button.Left := -Button.Width; Button.Align := alRight;
      Button.Margins.Right := 8; Button.AlignWithMargins := True; Button.OnClick := ResetColumnFiltersClick;
    end;
    if (Filters.Count > Ord(PersonalAuthorFilterActive)) and not Button.Visible then
    begin
      // Insert before the complete right-aligned language/total group. Using
      // TotalLabel.Left puts the action between the language label and combo.
      Button.Parent.DisableAlign;
      try
        Button.Left := -Button.Width;
        Button.Visible := True;
      finally Button.Parent.EnableAlign; end;
    end
    else Button.Visible := Filters.Count > Ord(PersonalAuthorFilterActive);
    FilterNames := Filters.ActiveColumnNames;
    if FilterNames <> '' then FilterNames := 'Активные фильтры — ' + FilterNames;
    Button.Hint := FilterNames;
    Button.ShowHint := FilterNames <> '';
    TotalLabel.Hint := FilterNames;
    TotalLabel.ShowHint := FilterNames <> '';
  end;

  if PersonalAuthorFilterActive then
    Text := Format('(%d из %d · мои авторы)', [VisibleCount, TotalCount])
  else if TBookColumnFilters.ForTree(Tree).Count > 0 then
    Text := Format('(%d из %d · фильтр)', [VisibleCount, TotalCount])
  else Text := Format('(%d)', [TotalCount]);
  case Tree.Tag of
    PAGE_AUTHORS: lblBooksTotalA.Caption := Text;
    PAGE_SERIES: lblBooksTotalS.Caption := Text;
    PAGE_GENRES: lblBooksTotalG.Caption := Text;
    PAGE_SEARCH: lblTotalBooksFL.Caption := Text;
    PAGE_FAVORITES: lblBooksTotalF.Caption := Text;
    PAGE_PUBLISHER_SERIES: FPublisher.Total.Caption := Text;
    PAGE_PUBLISHERS: FPublishers.Total.Caption := Text;
  end;
end;

procedure TfrmMain.ResetColumnFiltersClick(Sender: TObject);
var Tree: TBookTree;
begin
  GetActiveTree(Tree);
  TBookColumnFilters.ForTree(Tree).Clear;
  ApplyBookColumnFilters(Tree);
end;

procedure TfrmMain.ApplyBookColumnFilters(Tree: TBookTree);
var Node: PVirtualNode; Book: PBookRecord; Total, VisibleCount: Integer; SavedCursor: TCursor;
begin
  if FBookListLoading then Exit;
  FBookListLoading:=True; FBookListCancelled:=False; FBookListLastPump:=0;
  Inc(FBookInfoUpdateCount); SavedCursor:=Screen.Cursor; Screen.Cursor:=crDefault;
  FBookListCancel.Visible:=True; FBookListCancel.BringToFront;
  ShowStatusProgress:=True; StatusProgress:=0;
  try
    try
      if FBookListCancelled then Abort;
      VisibleCount:=TBookColumnFilters.ForTree(Tree).Apply(True,
        function: Boolean begin Result:=PollBookListCancel; end);
      Total:=TBookColumnFilters.ForTree(Tree).Total;
    except
      on E: EAbort do
      begin
        if not FBookListCancelled then raise;
        // The filter evaluator leaves the previous display intact on cancel.
        // Restore its conditions as well, including case-sensitive matching.
        TBookColumnFilters.ForTree(Tree).RestoreApplied;
        VisibleCount:=TBookColumnFilters.ForTree(Tree).Apply;
        Total:=TBookColumnFilters.ForTree(Tree).Total;
      end;
    end;
    SetBookListTotals(Tree,VisibleCount,Total);
  finally
    FBookListCancel.Visible:=False; ShowStatusProgress:=False;
    Screen.Cursor:=SavedCursor; FBookListLoading:=False; Dec(FBookInfoUpdateCount);
  end;
  ClearFilteredBookFocus(Tree);
  RefreshBookInfo(Tree);
  if FBookListCancelled then StatusMessage:='Фильтрация отменена; сохранён предыдущий результат';
end;

procedure TfrmMain.ShowBookColumnFilters(Sender: TObject);
var Tree: TBookTree;
begin
  if FFormBusy or (ActiveView = DownloadView) then Exit;
  GetActiveTree(Tree);
  if (Sender is TMenuItem) and (TMenuItem(Sender).Tag = 1) then
    TBookColumnFilters.ForTree(Tree).Clear
  else if not EditBookColumnFilters(Tree) then Exit;
  ApplyBookColumnFilters(Tree);
end;

procedure TfrmMain.HeaderPopupItemClick(Sender: TObject);
var
  i, J: Integer;
  Tree: TBookTree;
  Tag: Integer;
  Column: TVirtualTreeColumn;

  S: string;
  MinWidth, MaxWidth: Integer;
  Options: TVTColumnOptions;
  Alignment: TAlignment;
  Keys, Kept: TArray<TBookSortKey>; Key: TBookSortKey;

begin
  GetActiveTree(Tree);

  Tag := (Sender as TMenuItem).Tag;

  if (Sender as TMenuItem).Checked then
  begin
    for i := 0 to Tree.Header.Columns.Count - 1 do
      if Tree.Header.Columns[i].Tag = Tag then
      begin
        Keys := Tree.SortKeys; Kept := nil;
        for Key in Keys do if Key.Tag <> Tag then
        begin SetLength(Kept,Length(Kept)+1); Kept[High(Kept)] := Key; end;
        Tree.SortKeys := Kept;
        if Length(Keys)>0 then Tree.Header.SortColumn := NoColumn;
        Tree.Header.Columns.Delete(i);
        if Length(Kept)>0 then
          for J := 0 to Tree.Header.Columns.Count-1 do
            if Tree.Header.Columns[J].Tag = Kept[0].Tag then
            begin Tree.Header.SortColumn := J; Tree.Header.SortDirection := Kept[0].Direction; end;
        FSortSettings[Tree.Tag].Column := Tree.Header.SortColumn;
        FSortSettings[Tree.Tag].Direction := Tree.Header.SortDirection;
        (Sender as TMenuItem).Checked := False;
        Break;
      end;
  end
  else
  begin
    Column := TVirtualTreeColumn.Create(Tree.Header.Columns);

    GetDefaultColumnProperties(Settings.TreeModes[Tree.Tag], Tag, S, MinWidth,
      MaxWidth, Alignment, Options, Tree.CurrentPPI);
    Column.Tag := Tag;
    Column.Text := S;
    Column.MinWidth := MinWidth;
    Column.MaxWidth := MaxWidth;
    Column.Alignment := Alignment;
    Column.Options := Options;
    if Tag = COL_PROGRESS then Column.Width := MulDiv(86, Tree.CurrentPPI, 96);
    (Sender as TMenuItem).Checked := True;
  end;

  SaveColumns;
  SyncCoverSort(Tree);
end;

function TfrmMain.OnHelpHandler(Command: Word; Data: NativeInt; var CallHelp: Boolean): Boolean;
begin
  ShowHelpTopic(Integer(Data));

  CallHelp := False;
  Result := True;
end;

procedure TfrmMain.ShowCollectionSettingsExecute(Sender: TObject);
var
  frmBases: TfrmBases;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  frmBases := TfrmBases.Create(Application);
  try
    frmBases.SetCollection(FSystemData, FCollection);
    if frmBases.ShowModal = mrOk then
    begin
      Assert(Settings.ActiveCollection = FCollection.CollectionID);
      // Refresh the collection cache (so that each book picks up the altered root path):
      FCollection := FSystemData.GetCollection(Settings.ActiveCollection, True);

      InitCollection;
    end;
  finally
    frmBases.Free;
  end;
end;

procedure TfrmMain.MarkAsReadedExecute(Sender: TObject);
begin
  Assert(Assigned(FCollection));

  ProcessNodes(
    procedure (Tree: TBookTree; Node: PVirtualNode)
    var
      Data: PBookRecord; Changed: TBookRecord;
      NewProgress: Integer;
    begin
      Data := Tree.GetNodeData(Node);
      if Assigned(Data) and (Data^.nodeType = ntBookInfo) then
      begin
        // Переключатель по признаку «прочитано полностью»: книга с любым
        // промежуточным прогрессом становится прочитанной (100%), уже прочитанная —
        // непрочитанной (0%). Таким образом, текущий прогресс чтения не теряется.
        NewProgress := IfThen(Data^.Progress = 100, 0, 100);
        if Tree = tvBooksF then
        begin
          Changed := Data^; Changed.Progress := NewProgress;
          if TryStoreReaderBookPersonal(FSystemData.GetCollection(Data^.BookKey.DatabaseID), FSystemData,
            Changed, [bpfProgress]) <> rpwRejected then
          begin
            Data^.Progress := NewProgress; Tree.InvalidateNode(Node);
            if Assigned(FBookPreviews[Tree.Tag]) then FBookPreviews[Tree.Tag].UpdateReadingProgress(Data^);
          end
          else MHLShowInfo('Не удалось подтвердить личную карточку книги. Прогресс не изменён.');
          Exit;
        end;

        FCollection.SetProgress(Data^.BookKey, NewProgress);
        UpdateNodes(
          Data^.BookKey,
          procedure(BookData: PBookRecord)
          begin
            Assert(Assigned(BookData));
            BookData^.Progress := NewProgress;
          end
        );
      end;
    end
  );
end;

procedure TfrmMain.UpdateGenresExecute(Sender: TObject);
var
  AFileName: string;
  SourceGenres: Variant;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  if isFB2Collection(FCollection.CollectionCode) then
    AFileName := Settings.SystemFileName[sfGenresFB2]
  else if not unit_Helpers.GetFileName(fnGenreList, AFileName) then
    Exit;
  SourceGenres := FCollection.GetProperty(PROP_SOURCE_GENRES);
  if not VarIsEmpty(SourceGenres) and not VarIsNull(SourceGenres) then
    if Boolean(SourceGenres) then
      if MHLShowWarning('Заменить справочник жанров во всей коллекции?' + sLineBreak +
        'Собственные названия будут сброшены. Жанры, которых нет в новом справочнике, ' +
        'и их связи с книгами будут удалены. Сами книги сохранятся.', mbYesNo) <> mrYes then
        Exit;
  FCollection.ReloadGenres(AFileName);
  InitCollection;
end;

procedure TfrmMain.RepairDataBaseExecute(Sender: TObject);
var
  CheckResult: string;
begin
  Assert(Assigned(FCollection));
  CheckResult := FCollection.CheckDatabase;
  if SameText(CheckResult, 'ok') then
    MHLShowInfo(rstrDatabaseCheckOk)
  else
    MHLShowError(Format(rstrDatabaseCheckFailed, [CheckResult]));
end;

procedure TfrmMain.ChangeSettingsExecute(Sender: TObject);
var
  frmSettings: TfrmSettings;
begin
  var PreviousCodes := Settings.ShowGenreCodes;
  var PreviousNested := Settings.ShowSubGenreBooks;
  SaveMainFormSettings;

  frmSettings := TfrmSettings.Create(Application);
  try
    frmSettings.LoadSetting;
    if (Sender is TComponent) and (TComponent(Sender).Name = 'miExternalToolsSetup') then
      frmSettings.tvSections.Selected := frmSettings.tvSections.Items[5];
    if frmSettings.ShowModal <> mrOk then Exit;

  finally
    frmSettings.Free;
  end;
  ReadINIData;
  CreateScriptMenu;
  if (PreviousCodes <> Settings.ShowGenreCodes) or
    (PreviousNested <> Settings.ShowSubGenreBooks) then RefreshGenrePresentation;
end;

procedure TfrmMain.SetHeaderPopUp;
var
  Tree: TBookTree;
  i: Integer;
begin
  if ActiveView = DownloadView then
    Exit;

  GetActiveTree(Tree);

  for i := 0 to pmHeaders.Items.Count - 1 do
  begin
    pmHeaders.Items[i].Checked := False;
  end;

  for i := 0 to Tree.Header.Columns.Count - 1 do
  begin
    case Tree.Header.Columns[i].Tag of
      COL_AUTHOR:
        pmHeaders.Items[0].Checked := True;
      COL_TITLE:
        pmHeaders.Items[1].Checked := True;
      COL_SERIES:
        pmHeaders.Items[2].Checked := True;
      COL_NO:
        pmHeaders.Items[3].Checked := True;
      COL_GENRE:
        pmHeaders.Items[4].Checked := True;
      COL_SIZE:
        pmHeaders.Items[5].Checked := True;
      COL_RATE:
        pmHeaders.Items[6].Checked := True;
      COL_DATE:
        pmHeaders.Items[7].Checked := True;
      COL_TYPE:
        pmHeaders.Items[8].Checked := True;
      COL_COLLECTION:
        pmHeaders.Items[9].Checked := True;
      COL_LANG:
        pmHeaders.Items[10].Checked := True;
      COL_LIBRATE:
        pmHeaders.Items[11].Checked := True;
      COL_LIBID:
        pmHeaders.Items[12].Checked := True;
    end;
  end;
  for i := 0 to pmHeaders.Items.Count-1 do
    if pmHeaders.Items[i].Tag in [COL_PUBLISHER_SERIES, COL_PUBLISHER,
      COL_TRANSLATORS, COL_CITY, COL_PUBYEAR, COL_ISBN, COL_PROGRESS, COL_LAST_OPENED] then
      for var J := 0 to Tree.Header.Columns.Count-1 do
        if Tree.Header.Columns[J].Tag = pmHeaders.Items[i].Tag then pmHeaders.Items[i].Checked := True;
  pmHeaders.Items[9].Visible := True;
end;

procedure TfrmMain.UpdateBookToolbarForView;
var ToolBuutonVisible: Boolean;
begin
  ToolBuutonVisible := (ActiveView <> DownloadView);
  BtnFav_add.Enabled := ToolBuutonVisible;
  tbSelectAll.Enabled := ToolBuutonVisible;
  if ToolBuutonVisible then UpdateMarkAllHint(nil);
  tbCollapse.Enabled := ToolBuutonVisible;
  tbtnRead.Enabled := ToolBuutonVisible and acBookRead.Enabled;
  tbSendToDevice.Enabled := ToolBuutonVisible;
  btnSwitchTreeMode.Enabled := not (ActiveView in [SeriesView, PublisherSeriesView, PublishersView, DownloadView]);
end;

procedure TfrmMain.pgControlChange(Sender: TObject);
begin
  UpdateSearchGuide(Visible and (pgControl.ActivePage=tsSearch));
  UpdateActions;
  BookViewResize(nil);

  EnsureActiveBookViewLoaded(True);
  UpdateBookModeBar;
  UpdateBookToolbarForView;
  miGoToAuthor.Visible := ActiveView in [SeriesView, PublisherSeriesView, PublishersView, GenresView, SearchView, FavoritesView];

  case ActiveView of
    FavoritesView:
      begin
        miDelFavorites.Visible := True;
        miAddFavorites.Visible := False;
        BtnFav_add.Hint := rstrRemoveFromGroup;
        BtnFav_add.DropdownMenu := nil;
        BtnFav_add.ImageIndex := 16;
        pmiGroups.Visible := False;
        miAddToGroup.Visible := False;
        miAdd2Favorites.Visible := False;
        miRemoveFromGroup.Visible := True;
      end;
    DownloadView:
      begin
        tbtnDownloadList_Add.ImageIndex := 23;
        tbtnDownloadList_Add.Hint := rstrRemoveFromDownloadList;
        btnSwitchTreeMode.Enabled := False;
        Exit;
      end;
  else
    begin
      miDelFavorites.Visible := False;
      miAddFavorites.Visible := True;
      BtnFav_add.Hint := rstrAddToFavorites;
      if pmGroups.Items.Count>0 then BtnFav_add.DropdownMenu:=pmGroups
      else BtnFav_add.DropdownMenu:=nil;
      BtnFav_add.ImageIndex := 15;
      pmiGroups.Visible := pmiGroups.Count>0;
      miAddToGroup.Visible := pmiGroups.Visible;
      miAdd2Favorites.Visible := True;
      miRemoveFromGroup.Visible := False;
    end;

  end;

  tbtnDownloadList_Add.ImageIndex := 2;
  tbtnDownloadList_Add.Hint := rstrAddToDownloads;


  SetHeaderPopUp;

  Settings.ActivePage := Ord(ActiveView);
end;


procedure TfrmMain.ShowHelpExecute(Sender: TObject);
begin
  ShowHelpTopic(1);
end;

procedure TfrmMain.ImportNonFB2Execute(Sender: TObject);
var
  frmAddBooks: TfrmAddnonfb2;
begin
  if CompressionBlocksCatalogChange then Exit;
  Assert(Assigned(FCollection));
  frmAddBooks := TfrmAddnonfb2.Create(Application);
  try
    frmAddBooks.Collection := FCollection;
    frmAddBooks.ShowModal;
    CheckFavoriteCollection;
    InitCollection;
    if frmAddBooks.BooksAdded then QueueCollectionCompressionOffer(frmAddBooks.Collection.CollectionID);
  finally
    frmAddBooks.Free;
  end;
end;

procedure TfrmMain.ImportNonFB2Update(Sender: TObject);
var
  Action: TAction;
begin
  Assert(Sender is TAction);

  Action := Sender as TAction;
  Action.Visible := IsPrivate;
  Action.Enabled := Action.Visible;
end;

procedure TfrmMain.OnChangeLocalStatus(var Message: TLocalStatusChangedMessage);
var Collection: IBookCollection; Current, Personal: TBookRecord; Namespace: string;
begin
  Assert(Assigned(Message.Params));
  try
    // A posted completion can outlive a catalog replacement. Refresh from
    // current, proven records instead of applying the old key-only Boolean.
    Collection := nil; Current := Default(TBookRecord); Personal := Default(TBookRecord); Namespace := '';
    try
      Collection := FSystemData.GetCollection(Message.Params^.BookKey.DatabaseID);
      Collection.GetBookRecord(Message.Params^.BookKey, Current, False);
      Namespace := VarToStr(Collection.GetProperty(PROP_SOURCE_LIBRARY));
    except Current := Default(TBookRecord); end;
    try FSystemData.GetBookRecord(Message.Params^.BookKey, Personal);
    except Personal := Default(TBookRecord); end;
    UpdateNodes(Message.Params^.BookKey,
      procedure(BookData: PBookRecord)
      var IsLocal: Boolean;
      begin
        if not Assigned(BookData) then Exit;
        if Current.BookKey.IsSameAs(BookData^.BookKey) and
          ReaderBookMatchesExpectedIdentity(BookData^.LibID, ReaderBookPhysicalIdentity(BookData^), Current, Namespace) then
          IsLocal := bpIsLocal in Current.BookProps
        else if Personal.BookKey.IsSameAs(BookData^.BookKey) and
          ReaderBookMatchesExpectedIdentity(BookData^.LibID, ReaderBookPhysicalIdentity(BookData^), Personal, Namespace) then
          IsLocal := bpIsLocal in Personal.BookProps
        else Exit;
        if IsLocal then Include(BookData^.BookProps, bpIsLocal)
        else Exclude(BookData^.BookProps, bpIsLocal);
      end);
  finally Dispose(Message.Params); end;
  Message.Result := 0;
end;

procedure TfrmMain.SetBookLocalStatus(const BookKey: TBookKey; IsLocal: Boolean);
begin
  UpdateNodes(
    BookKey,
    procedure(BookData: PBookRecord)
    begin
      Assert(Assigned(BookData));
      if IsLocal then
        Include(BookData^.BookProps, bpIsLocal)
      else
        Exclude(BookData^.BookProps, bpIsLocal);
    end
  );
end;

procedure TfrmMain.ImportUserDataExecute(Sender: TObject);
var
  FileName: string;
  Data: TUserData;
  SavedCursor: TCursor;
begin
  if not GetFileName(fnOpenUserData, FileName) then
    Exit;


  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    Data := TUserData.Create;
    try
      if SameText(ExtractFileExt(FileName), '.mhlud') then
      begin
        Screen.Cursor := SavedCursor;
        if not ShowLegacyUserDataImportPreview(FileName, Data, FSystemData, Self) then Exit;
        Screen.Cursor := crHourGlass;
      end
      else
        Data.Load(FileName);
      OnImportUserDataHandler(Data);
    finally
      Data.Free;
    end;
  finally
    Screen.Cursor := SavedCursor;
  end;
end;



procedure TfrmMain.OnImportUserDataHandler(const UserDataSource: TUserData);
var
  SavedCursor: TCursor;
  Imported: TUserDataImportResult;
  CollectionName, Summary: string;
begin
  Assert(Assigned(FCollection));
  SavedCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    CollectionName := FSystemData.GetCollectionInfo(FCollection.CollectionID).DisplayName;
    Imported := FCollection.ImportUserData(
      UserDataSource,
      procedure(const BookKey: TBookKey; extra: TBookExtra)
      begin
        // На всех страницах (кроме "Группы") необходимо обновить список книг,
        // т к могли поменяться пользовательские данные
        UpdateNodes(
          BookKey,
          procedure(BookData: PBookRecord)
          begin
            Assert(Assigned(BookData));
            if extra.Rating <> 0 then
              BookData^.Rate := extra.Rating;
            if extra.Progress <> 0 then
              BookData^.Progress := extra.Progress;
            if extra.Review <> '' then
              Include(BookData^.BookProps, bpHasReview);
          end
        );
      end
    );

    CreateGroupsMenu;

    if (Length(UserDataSource.FavoriteAuthors)>0) or (Length(UserDataSource.PersonalAuthors)>0) then
    begin
      StopFavoriteRefresh(True);
      FavoriteStore.ImportFavorites(UserDataSource.FavoriteAuthors,UserDataSource.PersonalAuthors,False);
      PublishPersonalAuthorPreferences;
      PublishFavoriteFilterKeys;
      FOnlyNewFavoriteBooks:=False;
      Include(FStaleSelectors,AuthorsView);
      Exclude(FLoadedBookViews,AuthorsView);
      CheckFavoriteCollection;
      tvAuthors.Invalidate;
      UpdateFavoriteControls;
    end;

    // Обновим список групп. Побочным эффектом будет перечитывание списка книг на странице "Группы"
    FillGroupsList(tvGroups, FSystemData.GetGroupIterator, FLastGroupID);
    if (Imported.BookDetails > 0) and FHasAppliedSearch and FSearchCriteria.Readed then
      ReloadAppliedSearch;
  finally
    Screen.Cursor := SavedCursor;
  end;

  Summary := Format('Коллекция «%s». Записей о книгах обработано: %d. Записей в группах обработано: %d.',
    [CollectionName, Imported.BookDetails, Imported.GroupMemberships]);
  StatusMessage := Summary;
  if (Length(UserDataSource.FavoriteAuthors) > 0) or (Length(UserDataSource.PersonalAuthors) > 0) then
    StatusMessage := StatusMessage + ' Личные настройки авторов импортированы.';
  if Imported.UnmatchedEntries > 0 then
    MHLShowInfo(StatusMessage + sLineBreak + sLineBreak +
      Format('Пропущено записей: %d. Книга отсутствует в этой коллекции или её нельзя определить однозначно.',
        [Imported.UnmatchedEntries]) + sLineBreak +
      'Проверьте выбранную коллекцию. Файл импорта можно использовать повторно.');
end;

procedure TfrmMain.Export2INPXExecute(Sender: TObject);
var
  FileName: string;
begin
  Assert(Assigned(FCollection));
  if not GetFileName(fnSaveINPX, FileName) then
    Exit;

  unit_Export.Export2INPX(FCollection.CollectionID, FileName);
end;

procedure TfrmMain.cbLangSelectAChange(Sender: TObject);
var
  filterValue: TFilterValue;
begin
  if not ((Sender as TComboBox).Tag in [Ord(AuthorsView), Ord(SeriesView),
    Ord(GenresView), Ord(FavoritesView), Ord(PublisherSeriesView), Ord(PublishersView)]) then Exit;
  FViewLanguageSelected[TView((Sender as TComboBox).Tag)] := True;
  case (Sender as TComboBox).Tag of
    0:begin
        FillCurrentAuthorBooks; // авторы
       end;


    1: begin
         FilterValue := SeriesBookFilter;
         FillBooksTree(tvBooksS, cbLangSelectS,
        function: IBookIterator begin Result := FCollection.GetBookIterator(bmBySeries, False, @FilterValue); end, False, False, @FLastSeriesBookID); // серии
       end;
    2: begin
         FillCurrentGenreBooks; // жанры
       end;
    4: FillBooksTree(tvBooksF, cbLangSelectF,
        function: IBookIterator begin Result := FSystemData.GetBookIterator(FLastGroupID); end, True, True, @FLastGroupBookID);  // избранное
    PAGE_PUBLISHER_SERIES:
      PublisherSeriesChange(FPublisher.SeriesTree, FPublisher.SeriesTree.GetFirstSelected);
    PAGE_PUBLISHERS:
      FillPublisherBooks;
  end;
end;

procedure TfrmMain.cbPresetNameSelect(Sender: TObject);
var
  preset: TSearchPreset;
  Value: string;
  PresetIndex: Integer;
begin
  PresetIndex := SearchPresetIndex(cbPresetName.Text);
  if (PresetIndex < 0) or not Assigned(FPresets) then Exit;
  DoClearFilter(True);
  cbPresetName.ItemIndex := PresetIndex;
  preset := FPresets.GetPreset(cbPresetName.Items[PresetIndex]);
  FSearchMode.LoadPreset(preset);

  if preset.TryGetValue(SF_AUTHORS, Value) then edFFullName.Text := Value;
  if preset.TryGetValue(SF_FAVORITE_AUTHORS, Value) then
    FSearchFavoriteCheck.Checked := StrToBoolDef(Value, False);
  if preset.TryGetValue(SF_TITLE, Value) then edFTitle.Text := Value;
  if preset.TryGetValue(SF_SERIES, Value) then edFSeries.Text := Value;
  if preset.TryGetValue(SF_PUBLISHER, Value) then FPublisherSearchEdit.Text := Value;
  if preset.TryGetValue(SF_PUBLISHER_EXACT, Value) then
  begin
    SetPublisherSearchExact((FPublisherSearchEdit.Text <> '') and StrToBoolDef(Value, False));
    SearchAdvancedChange(nil);
  end;
  if preset.TryGetValue(SF_TRANSLATORS,Value) then FTranslatorSearchEdit.Text:=Value;
  if preset.TryGetValue(SF_CITY,Value) then FCitySearchEdit.Text:=Value;
  if preset.TryGetValue(SF_PUBYEAR,Value) then FPubYearSearchEdit.Text:=Value;
  if preset.TryGetValue(SF_ISBN,Value) then FISBNSearchEdit.Text:=Value;
  if preset.TryGetValue(SF_WITH_NOTES,Value) then FNotesOnlySearchCheck.Checked:=StrToBoolDef(Value,False);
  if preset.TryGetValue(SF_GENRE_TITLE, Value) then edFGenre.Text := Value;
  if preset.TryGetValue(SF_GENRE_CODES, Value) then edFGenre.Hint := Value;
  if preset.TryGetValue(SF_ANNOTATION, Value) then edFAnnotation.Text := Value;

  if preset.TryGetValue(SF_FILE, Value) then edFFile.Text := Value;
  if preset.TryGetValue(SF_FOLDER, Value) then edFFolder.Text := Value;
  if preset.TryGetValue(SF_EXTENSION, Value) then edFExt.Text := Value;

  if preset.TryGetValue(SF_DOWNLOADED, Value) then
    cbDownloaded.ItemIndex := EnsureRange(StrToIntDef(Value, 0), 0, cbDownloaded.Items.Count - 1);
  if preset.TryGetValue(SF_KEYWORDS, Value) then edFKeyWords.Text := Value;
  if preset.TryGetValue(SF_DELETED, Value) then
    SetHideDeletedMode(StrToBoolDef(Value, False), False);

  if preset.TryGetValue(SF_DATE, Value) then
  begin
    cbDate.ItemIndex := EnsureRange(StrToIntDef(Value, -1), -1, cbDate.Items.Count - 1);
    if cbDate.ItemIndex = -1 then
     if preset.TryGetValue(SF_DATE_STR, Value) then cbDate.Text := Value;
  end;

  if preset.TryGetValue(SF_LIBRATE, Value) then
  begin
    cbLibRate.ItemIndex := EnsureRange(StrToIntDef(Value, -1), -1, cbLibRate.Items.Count - 1);
    if cbLibRate.ItemIndex = -1 then
     if preset.TryGetValue(SF_LIBRATE_STR, Value) then cbLibRate.Text := Value;
  end;

  if preset.TryGetValue(SF_LANG, Value) then
    cbLang.ItemIndex := EnsureRange(StrToIntDef(Value, -1), -1, cbLang.Items.Count - 1);
  if preset.TryGetValue(SF_READED, Value) then cbReaded.Checked := StrToBoolDef(Value, False);
  // Selecting a saved condition should reveal its extra metadata fields.
  for var I:=0 to (Length(FSearchAdvancedControls) div 2)-1 do
    if Trim(TMHLButtonedEdit(FSearchAdvancedControls[2*I+1]).Text)<>'' then
    begin
      ctpBook.Collapsed:=False; ShowAdvancedSearchFields(True); Break;
    end;
end;

procedure TfrmMain.btnStartDownloadClick(Sender: TObject);
begin
  if tvDownloadList.GetFirst = nil then
    Exit;

  btnPauseDownload.Enabled := True;
  btnStartDownload.Enabled := False;

  // Предыдущий менеджер уже остановлен (кнопка "Пауза" или пустая очередь),
  // но сам объект оставался живым. Освобождаем его перед запуском нового.
  if Assigned(FDMThread) then
  begin
    FDMThread.TerminateNow;
    FDMThread.WaitFor;
    FreeAndNil(FDMThread);
  end;

  FDMThread := TDownloadManagerThread.Create(Self);
  // Start after construction: the RTL also processes suspension there.
  FDMThread.Start;
end;

procedure TfrmMain.btnPauseDownloadClick(Sender: TObject);
begin
  btnPauseDownload.Enabled := False;
  btnStartDownload.Enabled := True;
  if Assigned(FDMThread) then
    FDMThread.Stop;
end;

procedure TfrmMain.BtnSaveClick(Sender: TObject);
begin
  try SaveDownloadsList;
  except
    on E: Exception do MHLShowError('Не удалось сохранить очередь загрузок. Предыдущий файл сохранён.' +
      sLineBreak + E.Message);
  end;
end;

procedure TfrmMain.btnDeleteDownloadClick(Sender: TObject);
var
  Data: PDownloadData;
  i: Integer;
  List: TSelectionList;
begin
  GetSelections(tvDownloadList, List);
  for i := 0 to tvDownloadList.SelectedCount - 1 do
  begin
    Data := tvDownloadList.GetNodeData(List[i]);
    if Data.State <> dsRun then
    begin
      if List[i] = FDownloadNode then
        FDownloadNode := nil;
      tvDownloadList.DeleteNode(List[i]);
    end;
  end;
  UpdateDownloadCount;
end;

// Реализация для потока загрузок. Вызывается исключительно из главного потока.

procedure TfrmMain.UpdateDownloadCount;
begin
  lblDownloadCount.Caption := Format('(%d)', [tvDownloadList.ChildCount[nil]]);
end;

// Следующая книга очереди: двигаемся от текущего узла, а достигнув конца -
// возвращаемся к началу и пропускаем ошибочные. Если ошибочными оказались
// все, очередь начинается заново - ошибки загружаются повторно.
function TfrmMain.SelectNextDownload(out Item: TDownloadItem): Boolean;
var
  Data: PDownloadData;
  ErrorCount: Integer;
begin
  Result := False;
  Item := Default(TDownloadItem);

  if Assigned(FDownloadNode) then
    FDownloadNode := tvDownloadList.GetNext(FDownloadNode);

  if not Assigned(FDownloadNode) then
  begin
    ErrorCount := 0;
    FDownloadNode := tvDownloadList.GetFirst;
    Data := tvDownloadList.GetNodeData(FDownloadNode);
    while Assigned(Data) and Assigned(FDownloadNode) and (Data^.State = dsError) do
    begin
      FDownloadNode := tvDownloadList.GetNext(FDownloadNode);
      Data := tvDownloadList.GetNodeData(FDownloadNode);
      Inc(ErrorCount);
    end;

    if (ErrorCount > 0) and not Assigned(FDownloadNode) then
      FDownloadNode := tvDownloadList.GetFirst;
  end;

  while Assigned(FDownloadNode) do
  begin
    Data := tvDownloadList.GetNodeData(FDownloadNode);
    if not Assigned(Data) then
      Break;

    if Data^.State <> dsOk then
    begin
      Data^.State := dsRun;
      tvDownloadList.RepaintNode(FDownloadNode);

      Item.BookKey := Data^.BookKey;
      Item.Author := Data^.Author;
      Item.Title := Data^.Title;
      Item.Expected.BookKey := Data^.BookKey;
      Item.Expected.HasExpectedIdentity := True;
      if Data^.HasExpectedIdentity then
      begin
        Item.Expected.ExpectedLibID := Data^.ExpectedLibID;
        Item.Expected.ExpectedPhysicalIdentity := Data^.ExpectedPhysicalIdentity;
      end
      else
      begin
        // Old persisted queues know only their original whole-file path.
        // No library or archive member is guessed from an old positive key.
        Item.Expected.ExpectedLibID := '';
        try
          if Data^.FileName <> '' then
            Item.Expected.ExpectedPhysicalIdentity := TPath.GetFullPath(Data^.FileName).Replace('/', '\');
        except Item.Expected.ExpectedPhysicalIdentity := ''; end;
      end;
      Exit(True);
    end;

    FDownloadNode := tvDownloadList.GetNext(FDownloadNode);
  end;
end;

procedure TfrmMain.CompleteCurrentDownload(Success: Boolean);
var
  Data: PDownloadData;
  Node: PVirtualNode;
begin
  if not Assigned(FDownloadNode) then
    Exit;

  Data := tvDownloadList.GetNodeData(FDownloadNode);
  if not Assigned(Data) then
    Exit;

  if Success then
  begin
    Data^.State := dsOk;

    // Узел мог исчезнуть из дерева, пока книга загружалась (например, вместе с
    // удаленной коллекцией), поэтому сначала убеждаемся, что он еще на месте.
    Node := tvDownloadList.GetFirst;
    while Assigned(Node) do
    begin
      if Node = FDownloadNode then
      begin
        tvDownloadList.DeleteNode(FDownloadNode);
        Break;
      end;
      Node := tvDownloadList.GetNext(Node);
    end;

    FDownloadNode := nil;
  end
  else
  begin
    Data^.State := dsError;
    tvDownloadList.RepaintNode(FDownloadNode);
  end;

  UpdateDownloadCount;
end;

procedure TfrmMain.CancelCurrentDownload;
var
  Data: PDownloadData;
begin
  if not Assigned(FDownloadNode) then
    Exit;

  Data := tvDownloadList.GetNodeData(FDownloadNode);
  if not Assigned(Data) then
    Exit;

  Data^.State := dsError;
  tvDownloadList.RepaintNode(FDownloadNode);
end;

function TfrmMain.IsMainFormVisible: Boolean;
begin
  Result := Visible;
end;

procedure TfrmMain.ShowDownloadInfo(const Author, Title: string);
begin
  lblDnldAuthor.Caption := Author;
  lblDnldTitle.Caption := Title;
  pbDownloadProgress.Visible := True;
end;

procedure TfrmMain.ShowDownloadState(const State: string);
begin
  lblDownloadState.Caption := State;
end;

procedure TfrmMain.ShowDownloadProgress(Position: Integer);
begin
  pbDownloadProgress.Position := Position;
end;

procedure TfrmMain.ResetDownloadState;
begin
  pbDownloadProgress.Position := 0;
  pbDownloadProgress.Visible := False;
  lblDownloadState.Caption := rstrDownloadDone;
  lblDnldAuthor.Caption := '';
  lblDnldTitle.Caption := '';
end;

procedure TfrmMain.SetTrayHint(const Hint: string);
begin
  TrayIcon.Hint := Hint;
end;

procedure TfrmMain.SetDownloadRunning(Running: Boolean);
begin
  btnPauseDownload.Enabled := Running;
  btnStartDownload.Enabled := not Running;
end;

procedure TfrmMain.SetQueueControlsEnabled(Enabled: Boolean);
begin
  BtnFirstRecord.Enabled := Enabled;
  BtnDwnldUp.Enabled := Enabled;
  BtnDwnldDown.Enabled := Enabled;
  BtnLastRecord.Enabled := Enabled;
  BtnSave.Enabled := Enabled and FDownloadsReady and not FDownloadsLoadFailed;
  mi_dwnl_Delete.Enabled := Enabled;
end;

function TfrmMain.AskIgnoreDownloadErrors: Integer;
begin
  Result := Application.MessageBox(PWideChar(rstrIgnoreDownloadErrors), '', MB_YESNOCANCEL);
end;

procedure TfrmMain.DeleteSearchPreset(Sender: TObject);
var
  presetName: string;
  PresetIndex: Integer;
  ExistingPreset, CopiedPreset: TSearchPreset;
  Candidate, Previous: TSearchPresets;
  Field: TPair<string, string>;
begin
  presetName := Trim(cbPresetName.Text);
  PresetIndex := SearchPresetIndex(presetName);
  if (PresetIndex < 0) or not Assigned(FPresets) then
    Exit;
  presetName := cbPresetName.Items[PresetIndex];

  Candidate := TSearchPresets.Create;
  try
    for ExistingPreset in FPresets do
      if ExistingPreset.DisplayName <> presetName then
      begin
        CopiedPreset := Candidate.GetPreset(ExistingPreset.DisplayName);
        for Field in ExistingPreset do
          CopiedPreset.AddOrSetValue(Field.Key, Field.Value);
      end;
    try
      Candidate.Save(Settings.SystemFileName[sfPresets]);
    except
      on E: Exception do
        raise EInOutError.Create('Не удалось удалить пресет. Пресет сохранён. ' + E.Message);
    end;

    Previous := FPresets;
    FPresets := Candidate;
    Candidate := nil;
    Previous.Free;
    cbPresetName.Items.Delete(PresetIndex);
    cbPresetName.ItemIndex := -1;
    cbPresetName.Text := '';
  finally
    Candidate.Free;
  end;
end;

function TfrmMain.GetBookNode(const Tree: TBookTree; const BookKey: TBookKey): PVirtualNode;
var
  Data: PBookRecord;
  Node: PVirtualNode;
begin
  Assert(Assigned(Tree));

  Result := nil;

  Node := Tree.GetFirst;
  while Assigned(Node) do
  begin
    Data := Tree.GetNodeData(Node);
    Assert(Assigned(Data));
    if (Data^.nodeType = ntBookInfo) and (Data^.BookKey.IsSameAs(BookKey)) then
    begin
      Result := Node;
      Exit;
    end;
    Node := Tree.GetNext(Node);
  end;
end;

procedure TfrmMain.ProcessNodes(ProcessProc: TNodeProcessProc);
var
  Tree: TBookTree;
  FNode: PVirtualNode;
  Node: PVirtualNode;
begin
  GetActiveTree(Tree);
  Assert(Assigned(Tree));

  FNode := Tree.FocusedNode;

  Node := Tree.GetFirstChecked;
  while Assigned(Node) do
  begin
    if Node = FNode then
      FNode := nil;
    if not Tree.IsEffectivelyFiltered[Node] then ProcessProc(Tree, Node);
    Node := Tree.GetNextChecked(Node);
  end;

  if Assigned(FNode) and not Tree.IsEffectivelyFiltered[FNode] then
    ProcessProc(Tree, FNode);
end;

procedure TfrmMain.UpdateNodes(const BookKey: TBookKey; UpdateProc: TNodeUpdateProc);
type
  TTreeArray = array of TBookTree;
var
  BookTrees: TTreeArray;
  Tree: TBookTree;
  Node: PVirtualNode;
  Data: PBookRecord;
begin
  BookTrees := TTreeArray.Create(tvBooksA, tvBooksS, tvBooksG, tvBooksSR, tvBooksF, FPublisher.Books, FPublishers.Books);
  for Tree in BookTrees do
  begin
    Node := GetBookNode(Tree, BookKey);
    if Assigned(Node) then
    begin
      Data := Tree.GetNodeData(Node);
      Assert(Assigned(Data));
      if Assigned(Data) then
      begin
        if Assigned(UpdateProc) then
        begin
          UpdateProc(Data);
          if Assigned(FBookPreviews[Tree.Tag]) then FBookPreviews[Tree.Tag].UpdateReadingProgress(Data^);
        end;
        Tree.RepaintNode(Node);
      end;
    end;
  end;
end;

function TfrmMain.IsSelectedBookNode(Node: PVirtualNode; Data: PBookRecord): Boolean;
begin
  if Assigned(Node) and (vsFiltered in Node.States) then Exit(False);
  if Settings.SelectedIsChecked then
     Result :=
        Assigned(Node) and Assigned(Data) and
       (Data^.nodeType = ntBookInfo) and
       ((Node^.CheckState = csCheckedNormal) or (vsSelected in Node.States))
  else
    Result :=
      Assigned(Node) and Assigned(Data) and
     (Data^.nodeType = ntBookInfo) and ((Node^.CheckState = csCheckedNormal));
end;

procedure TfrmMain.OnGetBookHandler(var BookRecord: TBookRecord);
var
  Tree: TBookTree;
  Node: PVirtualNode;
  Data: PBookRecord;
  BookCollection: IBookCollection;
begin
  GetActiveTree(Tree);
  Node := Tree.GetFirstSelected;
  Data := Tree.GetNodeData(Node);

  Assert(Assigned(Data) and (Data^.nodeType = ntBookInfo));
  Assert(Assigned(FCollection));

  if (Data^.BookKey.DatabaseID <> FCollection.CollectionID) then
    BookCollection := FSystemData.GetCollection(Data^.BookKey.DatabaseID)
  else
    BookCollection := FCollection;

  BookCollection.GetBookRecord(Data^.BookKey, BookRecord, True);
end;

procedure TfrmMain.OnUpdateBookHandler(const Original, Edited: TBookRecord;
  const Cycles: TBookSeries; CyclesChanged: Boolean);
var
  BookCollection: IBookCollection;
begin
  if CompressionBlocksCatalogChange then
    raise EInvalidOperation.Create(StatusMessage);
  BookCollection:=FSystemData.GetCollection(Original.BookKey.DatabaseID);
  if not Assigned(BookCollection) then
    raise EInvalidOperation.Create('Коллекция больше недоступна.');
  BookCollection.SaveCatalogMetadata(Original,Edited,Cycles,CyclesChanged);
  NotifyFavoriteCatalogChanged([Original.BookKey.DatabaseID]);
end;

procedure TfrmMain.OnUpdateBookFileHandler(const Original, Edited: TBookRecord;
  const Cycles: TBookSeries; CyclesChanged: Boolean);
var BookCollection: IBookCollection; OldCycles: TBookSeries; Commit: TCommitBookMetadata;
  Worker: TArchivedMetadataEditWorker; Progress: TImportProgressFormEx;
begin
  if CompressionBlocksCatalogChange then raise EInvalidOperation.Create(StatusMessage);
  BookCollection:=FSystemData.GetCollection(Original.BookKey.DatabaseID);
  if not Assigned(BookCollection) then
    raise EInvalidOperation.Create('Коллекция больше недоступна.');
  OldCycles:=BookCollection.GetBookSeries(Original.BookKey);
  Commit:=
    procedure(NewSize: Int64)
    var Updated: TBookRecord;
    begin
      Updated:=Edited;
      Updated.Size:=NewSize;
      BookCollection.SaveCatalogMetadata(Original,Updated,Cycles,CyclesChanged);
    end;
  if SupportsArchivedBookMetadataEdit(Original) then
  begin
    Worker:=TArchivedMetadataEditWorker.Create(Original,Edited,OldCycles,Cycles,Commit);
    try
      Progress:=TImportProgressFormEx.Create(Application);
      try
        Progress.Caption:='Сохранение сведений в архив';
        Progress.CloseOnTimer:=True;
        Progress.WorkerThread:=Worker;
        Progress.ShowModal;
        Worker.WaitFor;
        if Worker.FatalException is Exception then
          raise EInOutError.Create(Exception(Worker.FatalException).Message);
        if not Worker.Saved then Abort;
      finally Progress.Free; end;
    finally Worker.Free; end;
  end
  else
    SaveLooseBookMetadataInPlace(Original,Edited,OldCycles,Cycles,Commit);
  NotifyFavoriteCatalogChanged([Original.BookKey.DatabaseID]);
end;

// A raw file just became a zip archive (FBD + raw)
procedure TfrmMain.OnChangeBook2ZipHandler;
var
  NewFileName: string;
  BookCollection: IBookCollection;
begin
  Assert(Assigned(FCollection));
  if (BookRecord.BookKey.DatabaseID <> FCollection.CollectionID) then
    BookCollection := FSystemData.GetCollection(BookRecord.BookKey.DatabaseID)
  else
    BookCollection := FCollection;

  Assert(BookRecord.nodeType = ntBookInfo);

  NewFileName := BookRecord.FileName + ZIP_EXTENSION;
  BookCollection.SetFileName(BookRecord.BookKey, NewFileName);
  UpdateNodes(
    BookRecord.BookKey,
    procedure(BookData: PBookRecord)
    begin
      Assert(Assigned(BookData));
      BookData^.FileName := NewFileName;
    end
  );
end;

function TfrmMain.AuthorBookFilter: TFilterValue;
begin
  Result.ValueInt := FLastAuthorID;
end;

function TfrmMain.SeriesBookFilter: TFilterValue;
begin
  Result.ValueInt := FLastSeriesID;
end;

function TfrmMain.IncludeNestedGenreBooks: Boolean;
begin
  Result := Settings.ShowSubGenreBooks and not isFB2Collection(FCollection.CollectionCode);
end;

procedure TfrmMain.StopGenreCounts;
begin
  if Assigned(FGenreCountsTimer) then FGenreCountsTimer.Enabled := False;
  FreeAndNil(FGenreCountsWorker);
end;

procedure TfrmMain.CreateGenreCommands;
const
  Labels: array[TCatalogGenreAction] of string =
    ('Создать жанр…','Переименовать жанр…','Объединить выбранные жанры…','Убрать выбранные жанры у книг…');
  Names: array[TCatalogGenreAction] of string =
    ('miNewCatalogGenre','miRenameCatalogGenre','miMergeCatalogGenres','miDetachCatalogGenres');
begin
  for var Kind:=Low(TCatalogGenreAction) to High(TCatalogGenreAction) do
  begin
    var Item:=TMenuItem.Create(Self);
    FGenreEditMenus[Kind]:=Item;
    Item.Name:=Names[Kind];
    Item.Caption:=Labels[Kind];
    Item.Tag:=Ord(Kind);
    Item.Visible:=False;
    Item.OnClick:=EditCatalogGenresClick;
    pmAuthor.Items.Add(Item);
  end;
end;

procedure TfrmMain.EditCatalogGenresClick(Sender: TObject);
var
  Target: string;
  Selection: TBookGenres;
  Item: TGenreData;
begin
  if not Assigned(FCollection) or (ActiveView<>GenresView) or IsOnline or
    FFormBusy or FBookListLoading or Assigned(FBookDeletionOperation) or FBookDeletionNeedsRecovery then Exit;
  if CollectionTransferPending then begin ShowCollectionTransfer(Sender); Exit; end;
  if CompressionBlocksCatalogChange then Exit;
  if IsPackedCollectionCatalog(FCollection.GetProperty(PROP_DATAFILE)) then
  begin
    MHLShowInfo('Для изменения жанров распакуйте каталог коллекции.');
    Exit;
  end;
  var Kind:=TCatalogGenreAction(TMenuItem(Sender).Tag);
  var CID:=FCollection.CollectionID;
  FFormBusy:=True;
  try
    try
      if Kind<>cgCreateGenre then
      begin
        var Mode:TBookIteratorMode;
        var Rows:=SelectedDeletionSelectors(Mode);
        if (Mode<>bmByGenre) or (Length(Rows)=0) then Exit;
        // The flat view shows codes. Resolve the real catalogue names for
        // confirmation and capture them for the worker's stale-selection check.
        var Index:=TDictionary<string,Integer>.Create;
        try
          SetLength(Selection,Length(Rows));
          for var I:=0 to High(Rows) do Index.Add(Rows[I].GenreCode,I);
          var Genres:=FCollection.GetGenreIterator(gmAll);
          while Genres.Next(Item) do
          begin
            var Posn:Integer;
            if Index.TryGetValue(Item.GenreCode,Posn) then Selection[Posn]:=Item;
          end;
          Genres:=nil;
        finally Index.Free; end;
        for var G in Selection do
          if (G.GenreCode='') or (G.GenreCode=UNKNOWN_GENRE_CODE) then Exit;
      end;
      if not EditSelectedGenres(Self,FCollection,Kind,Selection,Target) then Exit;
    except
      on E:Exception do begin MHLShowWarning(E.Message); Exit; end;
    end;
  finally FFormBusy:=False; end;
  if not Assigned(FCollection) or (FCollection.CollectionID<>CID) then Exit;
  if Kind<>cgCreateGenre then
  begin
    FLastGenreCode:=Target;
    FLastGenreBookID.Clear;
    FRootGenreBooksRequested:=False;
    RefreshBookMetadataViews(CID);
  end;
end;

procedure TfrmMain.ToggleGenreCodes(Sender: TObject);
begin
  if FFormBusy or FBookListLoading or (ActiveView <> GenresView) then Exit;
  Settings.ShowGenreCodes := not Settings.ShowGenreCodes;
  RefreshGenrePresentation;
end;

procedure TfrmMain.RefreshGenrePresentation;
begin
  StopGenreCounts;
  FGenreCountsReady := False;
  Include(FStaleSelectors, GenresView);
  Exclude(FLoadedBookViews, GenresView);
  if Assigned(FCollection) and (ActiveView = GenresView) then EnsureActiveBookViewLoaded;
end;

procedure TfrmMain.ReloadGenreSelector;
begin
  StopGenreCounts;
  FGenreCountsReady := False;
  var Mode := gmInUse;
  if Settings.ShowGenreCodes then Mode := gmSourceCodes;
  FillGenresTree(tvGenres, FCollection.GetGenreIterator(Mode), False, FLastGenreCode);
  if Settings.ShowGenreCodes and (tvGenres.Header.SortColumn = NoColumn) then
  begin
    tvGenres.Header.SortColumn := 0;
    tvGenres.Header.SortDirection := sdAscending;
  end;
  if tvGenres.Header.SortColumn = 0 then
    tvGenres.SortTree(0, tvGenres.Header.SortDirection);
end;

procedure TfrmMain.StartGenreCounts;
begin
  if not Assigned(FCollection) or (tvGenres.RootNodeCount = 0) then Exit;
  if FGenreCountsReady and (FGenreCountsIncludeNested = IncludeNestedGenreBooks) then Exit;
  if Assigned(FGenreCountsWorker) then
  begin
    if FGenreCountsWorker.IncludeNested = IncludeNestedGenreBooks then Exit;
    StopGenreCounts;
  end;
  FGenreCountsReady := False;
  if not Assigned(FGenreCountsTimer) then
  begin
    FGenreCountsTimer := TTimer.Create(Self);
    FGenreCountsTimer.Enabled := False;
    FGenreCountsTimer.Interval := 100;
    FGenreCountsTimer.OnTimer := GenreCountsTimer;
  end;
  FGenreCountsWorker := TGenreCountsLoader.Create(
    FSystemData.GetCollectionInfo(FCollection.CollectionID).DBFileName, Settings.TempPath,
    FCollection.GetHideDeleted, FCollection.GetShowLocalOnly, IncludeNestedGenreBooks, Settings.ShowGenreCodes);
  FGenreCountsWorker.Start;
  FGenreCountsTimer.Enabled := True;
end;

procedure TfrmMain.GenreCountsTimer(Sender: TObject);
var
  Node: PVirtualNode;
  Data: PGenreData;
begin
  if FInvisible or FFormBusy or FBookListLoading or not FGenreCountsWorker.Finished then Exit;
  try
    if GenresView in FStaleSelectors then Exit;
    if FGenreCountsWorker.IncludeNested <> IncludeNestedGenreBooks then Exit;
    FGenreCountsIncludeNested := FGenreCountsWorker.IncludeNested;
    FGenreCountsReady := not Assigned(FGenreCountsWorker.FatalException);
    Node := tvGenres.GetFirst;
    while Assigned(Node) do
    begin
      Data := tvGenres.GetNodeData(Node);
      if FGenreCountsReady then Data^.BookCount := FGenreCountsWorker.FindCount(Data^.GenreCode)
      else Data^.BookCount := -2;
      Node := tvGenres.GetNext(Node);
    end;
    if FGenreCountsReady and (tvGenres.Header.SortColumn = 1) then
      tvGenres.SortTree(1, tvGenres.Header.SortDirection);
    tvGenres.Invalidate;
  finally
    StopGenreCounts;
  end;
end;

procedure TfrmMain.FillCurrentGenreBooks;
var
  FilterValue: TFilterValue;
  Mode: TBookIteratorMode;
begin
  btnShowGenreBooks.Visible := FLastGenreIsTopLevelContainer;

  if not Assigned(FCollection) or (FLastGenreCode = '') or
    (FLastGenreIsTopLevelContainer and not FRootGenreBooksRequested) then
  begin
    lblBooksTotalG.Caption := '(0)';
    ipnlGenres.Clear;
    tvBooksG.Clear;
    Exit;
  end;

  FilterValue.ValueString := FLastGenreCode;
  if FLastGenreIsTopLevelContainer or (FLastGenreIsContainer and IncludeNestedGenreBooks) then
    Mode := bmByGenreRecursive
  else
    Mode := bmByGenre;

  FillBooksTree(tvBooksG, cbLangSelectG,
        function: IBookIterator begin Result := FCollection.GetBookIterator(Mode, False, @FilterValue); end, True, True, @FLastGenreBookID);
end;

end.
