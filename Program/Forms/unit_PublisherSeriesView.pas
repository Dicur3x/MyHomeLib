unit unit_PublisherSeriesView;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, Vcl.Controls, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.ExtCtrls,
  VirtualTrees, BookTreeView, BookInfoPanel, MHLSimplePanel, MHLSplitter,
  unit_ColorTabs, unit_PublisherList;

type
  TPublisherSeriesView = class(TComponent)
  public
    Tab: unit_ColorTabs.TTabSheet;
    Sidebar: TMHLSimplePanel;
    SeriesTree: TVirtualStringTree;
    PublisherList: TPublisherList;
    Books: TBookTree;
    Info: TInfoPanel;
    InfoSplitter: TMHLSplitter;
    Language: TComboBox;
    Search: TEdit;
    ClearSearch: TButton;
    IndexButton: TButton;
    FullScan: TCheckBox;
    Title, Total: TLabel;
    SearchTimer: TTimer;
    constructor CreateView(AOwner: TComponent; Pages: TPageControl;
      SeriesTemplate: TVirtualStringTree; BooksTemplate: TBookTree;
      const ViewTag: Integer; ListPublishers: Boolean = False);
  end;

implementation

type
  TPublisherSearchEdit = class(TEdit)
  private
    FLastText: string;
  protected
    procedure Change; override;
    procedure WndProc(var Message: TMessage); override;
  end;

procedure TPublisherSearchEdit.Change;
begin
  var Current := Text;
  if FLastText = Current then Exit;
  FLastText := Current;
  inherited;
end;

procedure TPublisherSearchEdit.WndProc(var Message: TMessage);
begin
  inherited;
  // A dynamically hosted edit may miss the parent's reflected EN_CHANGE.
  // Check only edits, never poll. Change coalesces the native and fallback paths.
  case Message.Msg of
    WM_SETTEXT, WM_CHAR, WM_CUT, WM_CLEAR, WM_PASTE, WM_UNDO, EM_UNDO,
    EM_REPLACESEL, WM_IME_COMPOSITION: Change;
    WM_KEYDOWN: if Message.WParam = VK_DELETE then Change;
  end;
end;

constructor TPublisherSeriesView.CreateView(AOwner: TComponent;
  Pages: TPageControl; SeriesTemplate: TVirtualStringTree;
  BooksTemplate: TBookTree; const ViewTag: Integer; ListPublishers: Boolean);
var
  SearchPanel, BooksPanel, TitlePanel: TMHLSimplePanel;
  Splitter: TMHLSplitter;
  SearchLabel, LangLabel: TLabel;

  function Scale(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, Pages.CurrentPPI, 96);
  end;
begin
  inherited Create(AOwner);
  Tab := unit_ColorTabs.TTabSheet.Create(Self);
  Tab.PageControl := Pages;
  if ListPublishers then Tab.Caption := 'Издательства'
  else Tab.Caption := 'Книжные серии';
  Tab.Tag := ViewTag;

  Sidebar := TMHLSimplePanel.Create(Self);
  Sidebar.Parent := Tab;
  Sidebar.Align := alLeft;
  Sidebar.Width := Scale(250);
  SearchPanel := TMHLSimplePanel.Create(Self);
  SearchPanel.Parent := Sidebar;
  SearchPanel.Align := alTop;
  SearchPanel.Height := Scale(30);
  SearchLabel := TLabel.Create(Self);
  SearchLabel.Parent := SearchPanel;
  SearchLabel.Align := alLeft;
  SearchLabel.Layout := tlCenter;
  SearchLabel.Caption := 'Поиск: ';
  ClearSearch := TButton.Create(Self);
  ClearSearch.Parent := SearchPanel;
  ClearSearch.Align := alRight;
  ClearSearch.Width := Scale(28);
  ClearSearch.Caption := 'X';
  ClearSearch.Hint := 'Очистить поиск';
  ClearSearch.ShowHint := True;
  Search := TPublisherSearchEdit.Create(Self);
  Search.Parent := SearchPanel;
  Search.Align := alClient;
  Search.Hint := 'Название издательской серии';
  Search.ShowHint := True;
  if ListPublishers then
  begin
    Tab.Name := 'tsPublishers';
    Search.Name := 'PublisherFilter';
    Search.Hint := 'Название издательства';
    PublisherList := TPublisherList.CreateIn(Self, Sidebar, Search);
  end
  else
  begin
    IndexButton := TButton.Create(Self);
    IndexButton.Parent := Sidebar;
    IndexButton.Align := alBottom;
    IndexButton.Height := Scale(30);
    IndexButton.Caption := 'Заполнить из FB2...';
    IndexButton.Hint := 'Заполнить издательства и издательские серии из описаний FB2. Ранее проверенные файлы используются из кэша.';
    IndexButton.ShowHint := True;
    FullScan := TCheckBox.Create(Self);
    FullScan.Parent := Sidebar;
    FullScan.Align := alBottom;
    FullScan.Height := Scale(26);
    FullScan.Caption := 'Полная проверка';
    FullScan.Hint := 'Включая ранее проверенные и неизменившиеся файлы';
    FullScan.ShowHint := True;
    SeriesTree := TVirtualStringTree.Create(Self);
    SeriesTree.Parent := Sidebar;
    SeriesTree.Align := alClient;
    SeriesTree.TreeOptions.Assign(SeriesTemplate.TreeOptions);
    SeriesTree.Header.Assign(SeriesTemplate.Header);
    SeriesTree.DefaultNodeHeight := SeriesTemplate.DefaultNodeHeight;
    SeriesTree.ChangeDelay := SeriesTemplate.ChangeDelay;
    SeriesTree.Font.Assign(SeriesTemplate.Font);
  end;

  Splitter := TMHLSplitter.Create(Self);
  Splitter.Parent := Tab;
  Splitter.Left := Sidebar.Width;
  Splitter.Align := alLeft;
  Splitter.ResizeControl := Sidebar;
  Splitter.MinSize := Scale(160);
  Splitter.Width := Scale(3);
  BooksPanel := TMHLSimplePanel.Create(Self);
  BooksPanel.Parent := Tab;
  BooksPanel.Align := alClient;
  TitlePanel := TMHLSimplePanel.Create(Self);
  TitlePanel.Parent := BooksPanel;
  TitlePanel.Align := alTop;
  TitlePanel.Height := Scale(28);
  Language := TComboBox.Create(Self);
  Language.Parent := TitlePanel;
  Language.Align := alRight;
  Language.Width := Scale(64);
  Language.Style := csDropDownList;
  Language.Tag := ViewTag;
  Language.Items.Add('-');
  Language.ItemIndex := 0;
  LangLabel := TLabel.Create(Self);
  LangLabel.Parent := TitlePanel;
  LangLabel.Align := alRight;
  LangLabel.Layout := tlCenter;
  LangLabel.Caption := 'Язык: ';
  Total := TLabel.Create(Self);
  Total.Parent := TitlePanel;
  Total.Align := alRight;
  Total.AlignWithMargins := True;
  Total.Margins.SetBounds(Scale(6), 0, Scale(6), 0);
  Total.Layout := tlCenter;
  Title := TLabel.Create(Self);
  Title.Parent := TitlePanel;
  Title.Align := alClient;
  Title.AutoSize := False;
  Title.ShowAccelChar := False;
  Title.EllipsisPosition := epEndEllipsis;
  Title.Layout := tlCenter;

  Info := TInfoPanel.Create(Self);
  Info.Parent := BooksPanel;
  Info.Align := alBottom;
  InfoSplitter := TMHLSplitter.Create(Self);
  InfoSplitter.Parent := BooksPanel;
  InfoSplitter.Align := alBottom;
  InfoSplitter.Height := Scale(3);
  InfoSplitter.Cursor := crVSplit;
  InfoSplitter.ResizeControl := Info;
  InfoSplitter.MinSize := Scale(80);
  Books := TBookTree.Create(Self);
  Books.Parent := BooksPanel;
  Books.Align := alClient;
  Books.Tag := ViewTag;
  if ListPublishers then Books.Name := 'PublisherBooks';
  Books.TreeOptions.Assign(BooksTemplate.TreeOptions);
  Books.Header.Assign(BooksTemplate.Header);
  Books.DefaultNodeHeight := BooksTemplate.DefaultNodeHeight;
  Books.ChangeDelay := BooksTemplate.ChangeDelay;
  Books.Font.Assign(BooksTemplate.Font);
  Books.Images := BooksTemplate.Images;
  Books.PopupMenu := BooksTemplate.PopupMenu;
  Books.OnChange := BooksTemplate.OnChange;
  Books.OnDblClick := BooksTemplate.OnDblClick;
  Books.OnHeaderClick := BooksTemplate.OnHeaderClick;
  Books.OnKeyDown := BooksTemplate.OnKeyDown;
  Books.OnMouseUp := BooksTemplate.OnMouseUp;
  InfoSplitter.Top := Info.Top - InfoSplitter.Height;
  SearchTimer := TTimer.Create(Self);
  SearchTimer.Enabled := False;
  SearchTimer.Interval := 300;
end;

end.
