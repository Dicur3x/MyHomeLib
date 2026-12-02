// Native main-form favorite authors regression. Extra uses: unit_ReaderAnnotations.
// All catalogs, profile files and books belong to a guarded disposable profile.
type TFavoriteBookPopupAccess = class(TPopupMenu);

procedure TestFavoriteBookMenu(const Collection: IBookCollection);
var Authors: TBookAuthors; Tree: TBookTree; Row, Single, Multiple: PVirtualNode;
  Book: PBookRecord; MultiID: Integer; Bounds: TRect; Menu, Coauthor: TMenuItem;
  Store: TAuthorFavorites;

  procedure OpenBookMenu(Books: TBookTree; const PointInTree: TPoint);
  begin
    frmMain.pmMain.PopupComponent:=Books;
    TFavoriteBookPopupAccess(frmMain.pmMain).SetPopupPoint(Books.ClientToScreen(PointInTree));
    frmMain.pmMain.OnPopup(frmMain.pmMain);
  end;

  procedure ReadPersistedFavorites;
  var Started: UInt64;
  begin
    Started := GetTickCount64;
    repeat
      try
        if Assigned(Store) then Store.Reload
        else Store := TAuthorFavorites.Create(TPath.Combine(Settings.DataPath,AUTHOR_FAVORITES_FILE_NAME));
        Exit;
      except
        // Saving membership starts a background refresh. The oracle opens a
        // second handle, so read after the worker releases its short write lock.
        on E: EAuthorFavoritesBusy do
          if GetTickCount64 - Started >= 5000 then raise;
      end;
      Application.ProcessMessages;
      Sleep(10);
    until False;
  end;

begin
  RequireIsolatedRegression;
  AddBook(Collection,'Favorite menu single','Alpha','ru','','0.1');
  MultiID:=AddBook(Collection,'Favorite menu multiple','Placeholder','ru','','0.1');
  TAuthorsHelper.Add(Authors,'А&Б','Анна','');
  TAuthorsHelper.Add(Authors,'Миронов','Павел','');
  for var I:=0 to High(Authors) do Authors[I]:=Collection.EnsureAuthor(Authors[I]);
  Collection.SetBookAuthors(MultiID,Authors,True);

  ShowPage(PAGE_SEARCH);
  Settings.TreeModes[PAGE_SEARCH]:=tmFlat;
  frmMain.DoClearFilter(False);
  frmMain.edFTitle.Text:='Favorite menu';
  frmMain.btnApplyFilter.Click;
  Tree:=frmMain.tvBooksSR; Single:=nil; Multiple:=nil; Row:=Tree.GetFirst;
  while Assigned(Row) do
  begin
    Book:=Tree.GetNodeData(Row);
    if Assigned(Book) and (Book^.NodeType=ntBookInfo) then
      if Book^.BookKey.BookID=MultiID then Multiple:=Row
      else Single:=Row;
    Row:=Tree.GetNext(Row);
  end;
  Require(Assigned(Single) and Assigned(Multiple),'Favorite book menu fixtures are missing');
  Menu:=frmMain.FindComponent('miFavoriteBookAuthor') as TMenuItem;
  Require(Assigned(Menu),'Book popup has no favorite-author command');
  Tree.FocusedNode:=Single;
  Tree.Selected[Single]:=True;
  Bounds:=Tree.GetDisplayRect(Multiple,-1,False);
  var Hit:=Point(Max(2,Bounds.Left+4),(Bounds.Top+Bounds.Bottom) div 2);
  Require(Tree.GetNodeAt(Hit)=Multiple,'Test click does not land on the coauthored book');
  OpenBookMenu(Tree,Hit);
  Require(Menu.Visible and (Menu.Caption='Любимые авторы') and (Menu.Count=2),
    'Book popup did not resolve the coauthors of the row under the mouse');
  Coauthor:=nil;
  for var Item in Menu do
  begin
    Require(not Item.Checked,'Fresh profile unexpectedly marks a coauthor');
    if string(Item.Caption).Contains('А&&Б') then Coauthor:=Item;
  end;
  Require(Assigned(Coauthor),'Coauthor name lost its escaped ampersand');
  Coauthor.Click;
  Store:=nil;
  ReadPersistedFavorites;
  try
    Require(Store.IsFavorite('А&Б','Анна','') and not Store.IsFavorite('Миронов','Павел','') and
      not Store.IsFavorite('Alpha','Alex',''),'Clicking one coauthor modified another author');

    ShowPage(PAGE_SEARCH);
    Row:=Tree.GetFirst;
    while Assigned(Row) do
    begin
      Book:=Tree.GetNodeData(Row);
      if Assigned(Book) and (Book^.BookKey.BookID=MultiID) then Break;
      Row:=Tree.GetNext(Row);
    end;
    Require(Assigned(Row),'Favorite change lost the coauthored result');
    Tree.FocusedNode:=Row;
    OpenBookMenu(Tree,Point(0,0));
    Require(Menu.Visible and (Menu.Count=2),'Keyboard context lost the coauthored result');
    for var Item in Menu do
      Require(Item.Checked=string(Item.Caption).Contains('А&&Б'),'Favorite check mark is stale');

    ShowPage(PAGE_AUTHORS);
    frmMain.edLocateAuthor.Text:='Alpha Alex'; frmMain.tmrSearchATimer(nil);
    Tree:=frmMain.tvBooksA;
    Require(Assigned(Tree.FocusedNode),'Ordinary book list has no focused book');
    OpenBookMenu(Tree,Point(0,0));
    Require(Menu.Visible and (Menu.Count=0) and (Menu.Caption='Добавить автора в любимые'),
      'Single author did not get the direct add action in the ordinary book list');
    Menu.Click; ReadPersistedFavorites;
    Require(Store.IsFavorite('Alpha','Alex',''),'Direct add did not persist author membership');
    OpenBookMenu(Tree,Point(0,0));
    Require(Menu.Visible and (Menu.Caption='Убрать автора из любимых'),'Single-author removal action is stale');
    Menu.Click; ReadPersistedFavorites;
    Require(not Store.IsFavorite('Alpha','Alex','') and Store.IsFavorite('А&Б','Анна',''),
      'Direct removal also removed a different author');
    OpenBookMenu(Tree,Point(5,Tree.ClientHeight-4));
    Require(not Menu.Visible,'Blank area offered a favorite action for the focused book');
  finally Store.Free; end;
  Writeln('PASS favorite book popup targets the clicked row, chooses one coauthor and toggles a single author');
end;

type
  TAllFavoriteAuthorsProbe = class
  public
    Timer: TTimer;
    Stage, ExpectedCount: Integer;
    Profile, CancelHash: string;
    Deadline: UInt64;
    procedure Tick(Sender: TObject);
  end;

procedure TAllFavoriteAuthorsProbe.Tick(Sender: TObject);
var Form: TfrmAuthorFavorites; List: TListView; Search: TEdit; Remove, Button: TButton;
  Dialog: TCustomForm;
begin
  Require(GetTickCount64<Deadline,'All-favorite authors modal probe timed out at stage '+IntToStr(Stage));
  if Stage=-1 then Exit;
  if Stage in [1,3] then
  begin
    Dialog:=Screen.ActiveCustomForm;
    if not Assigned(Dialog) or (Dialog is TfrmAuthorFavorites) or (Dialog=frmMain) then Exit;
    for var I:=0 to Dialog.ComponentCount-1 do
      if Dialog.Components[I] is TButton then
      begin
        Button:=TButton(Dialog.Components[I]);
        if ((Stage=1) and (Button.ModalResult=mrNo)) or ((Stage=3) and (Button.ModalResult=mrYes)) then
        begin Inc(Stage); Button.Click; Exit; end;
      end;
    Exit;
  end;
  Form:=nil;
  for var I:=0 to Screen.FormCount-1 do
    if Screen.Forms[I] is TfrmAuthorFavorites then Form:=TfrmAuthorFavorites(Screen.Forms[I]);
  if not Assigned(Form) or not Form.Visible or not (fsModal in Form.FormState) then Exit;
  List:=Form.FindComponent('lvAllFavoriteAuthors') as TListView;
  Search:=Form.FindComponent('edAllFavoriteAuthorsSearch') as TEdit;
  Remove:=Form.FindComponent('btnRemoveFavoriteAuthors') as TButton;
  if Stage=0 then
  begin
    Stage:=-1;
    Require(List.Items.Count=ExpectedCount,Format('Global manager omits absent authors: %d, expected %d',
      [List.Items.Count,ExpectedCount]));
    Require(not Remove.Enabled,'Global manager allows removal without selection');
    for var DPI in TArray<Integer>.Create(96,144,192) do
    begin
      Form.ScaleForPPI(DPI);
      Require(Form.ClientWidth=MulDiv(760,DPI,96),'Favorite manager window did not scale with its controls');
      Require((List.Top>=Search.Top+Search.Height) and
        (List.Top+List.Height<Remove.Top) and (Remove.Left+Remove.Width<Form.ClientWidth),
        'All-favorite authors controls overlap at DPI '+IntToStr(DPI));
    end;
    Search.Text:='Васильев';
    Require(List.Items.Count=2,'Global manager cannot find both spellings of absent author');
    var Bitmap:=Form.GetFormImage;
    var Png:=TPngImage.Create;
    try
      Png.Assign(Bitmap); Png.SaveToFile(Settings.AppPath+'all-favorite-authors.png');
    finally Png.Free; Bitmap.Free; end;
    CancelHash:=THashSHA2.GetHashStringFromFile(Profile);
    Stage:=0;
  end;
  if Stage in [0,2] then
  begin
    if Stage=2 then
      Require((List.Items.Count=2) and (THashSHA2.GetHashStringFromFile(Profile)=CancelHash),
        'Cancel confirmation changed favorite membership or profile');
    for var Item in List.Items do
      Item.Selected:=Item.Caption='Васильев [#168147] Андрей Александрович';
    Require((List.SelCount=1) and Remove.Enabled,'Absent old author spelling cannot be selected for removal');
    Inc(Stage); Remove.Click; Exit;
  end;
  if Stage in [4,5] then
  begin
    Search.Text:='Васильев';
    Require((List.Items.Count=1) and (List.Items[0].Caption='Васильев Андрей Александрович [#168147]'),
      'Global manager removed the wrong identity or did not persist removal');
    if Stage=4 then Require(Form.Changed,'Global manager did not publish membership changes');
    Inc(Stage); Timer.Enabled:=False;
    TButton(Form.FindComponent('btnCloseFavoriteAuthors')).Click;
  end;
end;

procedure TestFavoriteAuthorUI(const One: IBookCollection; OneID, TwoID: Integer);
var
  SearchCheck, ListCheck: TCheckBox;
  Heart, NewButton: TButton;
  StopItem, ViewedItem: TMenuItem;
  Store: TAuthorFavorites;
  ProfileFile, ReaderFile, NotesFile, BookFile, Key: string;
  BookHash, ReaderHash, NotesHash, CatalogBefore, OtherBefore, UserBefore: string;
  NewID, ExistingID, OriginalPPI, SearchHeight, SearchWidth: Integer;
  OriginalInfo: Boolean;
  OriginalCommonDialogs: Boolean;

  function DumpTables(const FileName: string; const Tables: array of string): string;
  var DB: TSQLiteDatabase; Columns, Rows: TSQLiteQuery; Projection, Name, Value: string;
  begin
    Result := ''; DB := TSQLiteDatabase.CreateReadOnly(FileName);
    try
      for Name in Tables do
      begin
        Projection := '';
        Columns := DB.NewQuery('PRAGMA table_info("' + Name + '")');
        try
          Columns.Open;
          while not Columns.Eof do
          begin
            if Projection <> '' then Projection := Projection + ',';
            Projection := Projection + 'quote("' + Columns.FieldAsString(1) + '")';
            Columns.Next;
          end;
        finally Columns.Free; end;
        Require(Projection <> '', 'Favorite UI data oracle has no table: ' + Name);
        Result := Result + Name + #10;
        Rows := DB.NewQuery('SELECT ' + Projection + ' FROM "' + Name + '" ORDER BY rowid');
        try
          Rows.Open;
          while not Rows.Eof do
          begin
            for var Column := 0 to Rows.ColCount - 1 do
            begin
              Value := Rows.FieldAsString(Column);
              Result := Result + IntToStr(Length(Value)) + ':' + Value;
            end;
            Result := Result + #10; Rows.Next;
          end;
        finally Rows.Free; end;
      end;
    finally DB.Free; end;
  end;

  function CatalogData(CID: Integer): string;
  begin
    Result := DumpTables(SystemDB.GetCollectionInfo(CID).DBFileName,
      ['Books', 'Authors', 'Author_List', 'Series', 'Series_List', 'Genre_List']);
  end;

  procedure CheckProtected;
  begin
    Require(CatalogData(OneID) = CatalogBefore, 'Favorite UI changed source books, metadata, personal fields or relations');
    Require(CatalogData(TwoID) = OtherBefore, 'Favorite UI changed the other catalog');
    Require(DumpTables(Settings.SystemFileName[sfSystemDB], ['Books', 'BookGroups', 'Groups']) = UserBefore,
      'Favorite authors changed saved book cards or book-group membership');
    Require((THashSHA2.GetHashStringFromFile(BookFile) = BookHash) and
      (THashSHA2.GetHashStringFromFile(ReaderFile) = ReaderHash) and
      (THashSHA2.GetHashStringFromFile(NotesFile) = NotesHash),
      'Favorite UI changed book contents, reading positions/bookmarks or notes');
    Require(One.GetReview(CreateBookKey(ExistingID, OneID)) = 'Моя мысль — ё, ї, ў 😀',
      'Favorite UI lost a personal review');
  end;

  procedure WaitForRefresh;
  var Started: UInt64;
  begin
    Started := GetTickCount64;
    repeat
      Application.ProcessMessages;
      Require(GetTickCount64 - Started < 10000, 'Favorite background refresh did not finish');
      if not StopItem.Enabled then Break;
      TThread.Sleep(1);
    until False;
    Application.ProcessMessages;
  end;

  procedure ToggleList(Value: Boolean);
  begin
    ListCheck.Checked := Value;
    Require(Assigned(ListCheck.OnClick), 'Favorite list mode has no handler');
    ListCheck.OnClick(ListCheck);
  end;

  procedure SelectAuthor(const LastName: string);
  var Node: PVirtualNode; Data: PAuthorData;
  begin
    Node := frmMain.tvAuthors.GetFirst;
    while Assigned(Node) do
    begin
      Data := frmMain.tvAuthors.GetNodeData(Node);
      if Assigned(Data) and (Data^.LastName = LastName) then
      begin
        frmMain.tvAuthors.ClearSelection;
        frmMain.tvAuthors.Selected[Node] := True;
        frmMain.tvAuthors.FocusedNode := Node;
        frmMain.tvAuthorsChange(frmMain.tvAuthors, Node);
        Exit;
      end;
      Node := frmMain.tvAuthors.GetNext(Node);
    end;
    Require(False, 'Favorite UI author selector lost ' + LastName);
  end;

  procedure SelectAllAuthorNames;
  begin
    for var I := 0 to frmMain.tbarAuthorsRus.ButtonCount - 1 do
    begin
      var Button := frmMain.tbarAuthorsRus.Buttons[I];
      if Button.Caption = ALPHA_FILTER_ALL then
      begin
        Require(Assigned(Button.OnClick), 'All-author alphabet button has no handler');
        Button.OnClick(Button);
        Exit;
      end;
    end;
    Require(False, 'All-author alphabet button is absent');
  end;

  procedure ExpectAuthors(const Names: array of string);
  var Actual, Expected: TStringList; Node: PVirtualNode; Data: PAuthorData;
  begin
    Actual := TStringList.Create; Expected := TStringList.Create;
    try
      Node := frmMain.tvAuthors.GetFirst;
      while Assigned(Node) do
      begin
        Data := frmMain.tvAuthors.GetNodeData(Node);
        if Assigned(Data) then Actual.Add(Data^.LastName);
        Node := frmMain.tvAuthors.GetNext(Node);
      end;
      for var Name in Names do Expected.Add(Name);
      Actual.Sort; Expected.Sort;
      Require(Actual.Text = Expected.Text, 'Favorite author selector does not match complete cached author IDs');
    finally Expected.Free; Actual.Free; end;
  end;

  function ProfileState: TAuthorFavoriteState;
  begin
    Store.Reload; Result := Store.State(OneID, Key);
  end;

  procedure CheckInlineLayout;
  var PPI: Integer;
  begin
    PPI := frmMain.edFFullName.Font.PixelsPerInch;
    Require((SearchCheck.Parent = frmMain.edFFullName.Parent) and
      (SearchCheck.Left >= frmMain.edFFullName.BoundsRect.Right) and
      (SearchCheck.Top >= 0) and (SearchCheck.Height > 0) and
      (SearchCheck.BoundsRect.Right <= SearchCheck.Parent.ClientWidth) and
      (SearchCheck.BoundsRect.Bottom <= SearchCheck.Parent.ClientHeight),
      Format('Favorite checkbox overlaps or escapes its row: edit %d,%d %dx%d, heart %d,%d %dx%d, row %dx%d',
        [frmMain.edFFullName.Left,frmMain.edFFullName.Top,frmMain.edFFullName.Width,
        frmMain.edFFullName.Height,SearchCheck.Left,SearchCheck.Top,SearchCheck.Width,SearchCheck.Height,
        SearchCheck.Parent.ClientWidth,SearchCheck.Parent.ClientHeight]));
    Require(SearchCheck.Width >= MulDiv(16, PPI, 96), 'Favorite checkbox is not scaled with the actual input font DPI');
    if MHLThemeDark then
    begin
      SearchCheck.Invalidate; SearchCheck.Update;
      var DC:=GetDC(SearchCheck.Handle);
      try
        Require(GetPixel(DC,SearchCheck.ClientWidth-2,1)=ColorToRGB(MHLThemeBackground),
          'Favorite-author checkbox has a white backing next to the dark author field');
      finally ReleaseDC(SearchCheck.Handle,DC); end;
    end;
  end;

  procedure CheckHeartWhileEditing;
  var
    Saved: Boolean;
    DC: HDC;
    Color: COLORREF;
    RedInk: Boolean;
  begin
    Saved := SearchCheck.Checked;
    SearchCheck.Checked := True;
    try
      SearchCheck.SetFocus;
      Application.ProcessMessages;
      frmMain.edFFullName.SetFocus;
      Application.ProcessMessages;
      Require(frmMain.edFFullName.Focused, 'The author field did not receive focus');
      DC := GetDC(SearchCheck.Handle);
      try
        RedInk := False;
        for var Y := 2 to SearchCheck.ClientHeight - 3 do
          for var X := 2 to SearchCheck.ClientWidth - 3 do
          begin
            Color := GetPixel(DC,X,Y);
            if (Color <> CLR_INVALID) and
              (GetRValue(Color) > Integer(GetGValue(Color)) + 60) then
              RedInk := True;
          end;
        Require(RedInk, 'Focusing the author field erased the filled heart');
      finally
        ReleaseDC(SearchCheck.Handle,DC);
      end;
    finally
      SearchCheck.Checked := Saved;
    end;
  end;

begin
  RequireIsolatedRegression;
  Require((One.CollectionID = OneID) and (OneID <> TwoID), 'Favorite UI requires two isolated catalogs');
  SearchCheck := frmMain.FindComponent('cbSearchFavoriteAuthorsOnly') as TCheckBox;
  ListCheck := frmMain.FindComponent('cbFavoriteAuthorsList') as TCheckBox;
  Heart := frmMain.FindComponent('btnFavoriteSelectedAuthor') as TButton;
  NewButton := frmMain.FindComponent('btnFavoriteAuthorNew') as TButton;
  StopItem := frmMain.FindComponent('miFavoriteAuthorStop') as TMenuItem;
  ViewedItem := frmMain.FindComponent('miFavoriteAuthorViewed') as TMenuItem;
  Require(Assigned(SearchCheck) and Assigned(ListCheck) and Assigned(Heart) and Assigned(NewButton) and
    Assigned(StopItem) and Assigned(ViewedItem), 'Favorite author controls are missing');
  ProfileFile := TPath.Combine(Settings.DataPath, AUTHOR_FAVORITES_FILE_NAME);
  Require(not FileExists(ProfileFile), 'Fresh unused profile already contains favorite-author data');
  OriginalInfo := Settings.ShowInfoPanel; Settings.ShowInfoPanel := False;
  Store := nil;
  try
    ShowPage(PAGE_SEARCH); frmMain.DoClearFilter(False);
    SearchHeight := frmMain.ctpBook.Height; SearchWidth := frmMain.ctpBook.Width;
    StartSQLiteProfile;
    SearchCheck.Checked := True; Application.ProcessMessages;
    SearchCheck.Checked := False; Application.ProcessMessages;
    SaveSQLiteProfile(Settings.AppPath + 'favorite-checkbox-draft.tsv'); StopSQLiteProfile;
    {$IFDEF MHL_SQL_PROFILE}
    Require(not TFile.ReadAllText(Settings.AppPath + 'favorite-checkbox-draft.tsv').Contains('MHLGenreMatches'),
      'Draft favorite checkbox unexpectedly queried books before Apply');
    {$ENDIF}
    Require((frmMain.ctpBook.Height = SearchHeight) and (frmMain.ctpBook.Width = SearchWidth),
      'Favorite search control enlarged the search category');
    Require(not FileExists(ProfileFile), 'Draft favorite checkbox created a profile file');
    ExpectTitles(frmMain.tvBooksSR, []); CheckInlineLayout;
    SearchCheck.Checked := True; frmMain.DoApplyFilter(nil); WaitForRefresh;
    ExpectTitles(frmMain.tvBooksSR, []);
    Require(not FileExists(ProfileFile), 'Applying an empty favorite set created profile data or broadened the query');
    Require(frmMain.StatusMessage.Contains('сердечком'),
      'Empty favorite-author search does not explain how to select authors');
    frmMain.DoClearFilter(False);

    ShowPage(PAGE_AUTHORS); SelectAuthor('Alpha');
    var Book: PBookRecord := frmMain.tvBooksA.GetNodeData(frmMain.tvBooksA.GetFirstSelected);
    Require(Assigned(Book), 'Favorite UI fixture has no selected book'); ExistingID := Book^.BookKey.BookID;
    One.SetReview(CreateBookKey(ExistingID, OneID), 'Моя мысль — ё, ї, ў 😀');
    One.SetRate(CreateBookKey(ExistingID, OneID), 4); One.SetProgress(CreateBookKey(ExistingID, OneID), 37);
    BookFile := TPath.Combine(Settings.AppPath, 'favorite-source-protected.fb2');
    TFile.WriteAllText(BookFile, '<FictionBook>Исходная книга ё, ї, ў 😀</FictionBook>', TEncoding.UTF8);
    ReaderFile := TPath.Combine(Settings.DataPath, 'reader.ini');
    TFile.WriteAllText(ReaderFile, '[reader]' + sLineBreak + 'position=9876' + sLineBreak + 'bookmark=443', TEncoding.UTF8);
    var Notes := TReaderAnnotations.Create(ReaderFile);
    try
      var Note := Default(TReaderAnnotation);
      Note.BookID := 'favorite-ui-book'; Note.BookTitle := 'Исходная книга'; Note.Position := 9876;
      Note.Title := 'Сохранённая мысль'; Note.Text := 'Мои заметки — ё, ї, ў 😀'; Note.Quote := 'Исходный фрагмент';
      Notes.Put(Note);
    finally Notes.Free; end;
    NotesFile := TPath.Combine(Settings.DataPath, 'reader-notes.json');
    BookHash := THashSHA2.GetHashStringFromFile(BookFile); ReaderHash := THashSHA2.GetHashStringFromFile(ReaderFile);
    NotesHash := THashSHA2.GetHashStringFromFile(NotesFile);
    CatalogBefore := CatalogData(OneID); OtherBefore := CatalogData(TwoID);
    UserBefore := DumpTables(Settings.SystemFileName[sfSystemDB], ['Books', 'BookGroups', 'Groups']);

    Heart.Click; WaitForRefresh;
    Store := TAuthorFavorites.Create(ProfileFile); Key := AuthorFavoriteKey('Alpha', 'Alex', '');
    var State := ProfileState;
    Require(Store.IsFavorite('Alpha', 'Alex', '') and State.HasBaseline and
      (State.BookCount = 3) and (State.NewCount = 0), 'Adding a favorite failed to establish the existing-book baseline');
    ToggleList(True); WaitForRefresh; ExpectAuthors(['Alpha']); SelectAuthor('Alpha');
    Require(not SearchCheck.Checked, 'Authors favorite mode changed the independent search condition');
    ExpectTitles(frmMain.tvBooksA, ['Alpha uk', 'Alpha ru', 'Alpha extra uk']); CheckProtected;
    Writeln('PASS favorite baseline, independent author selector and unchanged books, groups, positions and notes');

    ShowPage(PAGE_SEARCH); frmMain.DoClearFilter(False);
    SearchCheck.Checked := True; frmMain.edFTitle.Text := ''; frmMain.DoApplyFilter(nil); WaitForRefresh;
    ExpectTitles(frmMain.tvBooksSR, ['Alpha uk', 'Alpha ru', 'Alpha extra uk']);
    var QueryMode := frmMain.FindComponent('SearchQueryModeControl') as TSearchQueryModeControl;
    Require(Assigned(QueryMode), 'Favorite search query-mode control is missing');
    QueryMode.Mode := sqmExpression;
    frmMain.edFTitle.Text := '="Alpha ru"'; frmMain.DoApplyFilter(nil); WaitForRefresh;
    ExpectTitles(frmMain.tvBooksSR, ['Alpha ru']);
    frmMain.edFTitle.Text := ''; frmMain.DoApplyFilter(nil); WaitForRefresh;
    ExpectTitles(frmMain.tvBooksSR, ['Alpha uk', 'Alpha ru', 'Alpha extra uk']);
    frmMain.edFTitle.Text := 'This draft must not be searched'; SearchCheck.Checked := False;
    frmMain.HideDeletedBooksExecute(nil);
    ExpectTitles(frmMain.tvBooksSR, ['Alpha uk', 'Alpha ru', 'Alpha extra uk']);
    Require(frmMain.edFTitle.Text = 'This draft must not be searched', 'Favorite search reload consumed a draft title');
    QueryMode.Mode := sqmText;
    SearchCheck.Checked := True; frmMain.edFTitle.Text := 'Alpha';
    frmMain.cbPresetName.Text := 'Любимые авторы — пресет'; frmMain.SaveSearchPreset(nil);
    var Presets := TSearchPresets.Create;
    try
      Presets.Load(Settings.SystemFileName[sfPresets]);
      Require(StrToBoolDef(Presets.GetPreset('Любимые авторы — пресет').Items[SF_FAVORITE_AUTHORS], False),
        'Favorite search preset did not survive compressed XML reopen');
    finally Presets.Free; end;
    frmMain.DoClearFilter(False); Require(not SearchCheck.Checked, 'Clear kept the favorite search draft');
    frmMain.cbPresetName.Text := 'Любимые авторы — пресет'; frmMain.cbPresetNameSelect(nil);
    Require(SearchCheck.Checked, 'Preset selection lost the favorite condition'); ExpectTitles(frmMain.tvBooksSR, []);
    frmMain.DoApplyFilter(nil); WaitForRefresh;
    ExpectTitles(frmMain.tvBooksSR, ['Alpha uk', 'Alpha ru', 'Alpha extra uk']); CheckProtected;
    Writeln('PASS favorite search intersects explicit criteria, preserves drafts and reopens presets without automatic queries');

    NewID := AddBook(One, 'Alpha newest ru', 'Alpha', 'ru', '', 'prose_contemporary');
    Require(NewID > 0, 'New favorite fixture book was not committed'); CatalogBefore := CatalogData(OneID);
    frmMain.NotifyFavoriteCatalogChanged(TArray<Integer>.Create(OneID, OneID, TwoID));
    ChangeCollection(TwoID); ShowPage(PAGE_AUTHORS); WaitForRefresh;
    ExpectAuthors([]); ExpectTitles(frmMain.tvBooksA, []);
    ChangeCollection(OneID); ShowPage(PAGE_AUTHORS); WaitForRefresh; SelectAuthor('Alpha');
    State := ProfileState; Require((State.BookCount = 4) and (State.NewCount = 1), 'Committed new book was not counted after switching collections');
    Require(NewButton.Enabled and (NewButton.Caption = '+1'), 'Cached new-book badge is missing');
    var SameRevision := Store.CollectionRevision(OneID);
    frmMain.NotifyFavoriteCatalogChanged(TArray<Integer>.Create(OneID));
    Require(StopItem.Enabled, 'A known commit with an unchanged file stamp was not scheduled');
    WaitForRefresh; Store.Reload;
    Require((Store.CollectionRevision(OneID) = SameRevision) and (ProfileState.NewCount = 1),
      'Repeated file revision skipped the known commit or changed the new-book baseline');
    NewButton.Click; ExpectTitles(frmMain.tvBooksA, ['Alpha newest ru']);
    Require(ProfileState.NewCount = 1, 'Selecting a new book silently marked it viewed');
    Require(ViewedItem.Enabled, 'Explicit mark-viewed action is unavailable'); ViewedItem.Click;
    Require(ProfileState.NewCount = 0, 'Explicit mark-viewed action failed'); ExpectTitles(frmMain.tvBooksA, []);
    NewButton.Click; ExpectTitles(frmMain.tvBooksA, ['Alpha uk', 'Alpha ru', 'Alpha extra uk', 'Alpha newest ru']);
    // Collection switching restores the ordinary saved A/Alpha alphabet
    // scope. Turning off favorites must retain that scope; explicitly choose
    // all names before asking the selector for Beta.
    ToggleList(False); SelectAllAuthorNames; ExpectAuthors(['Alpha', 'Beta', 'Gamma']);
    SelectAuthor('Alpha'); NewButton.Click; ExpectTitles(frmMain.tvBooksA, []);
    SelectAuthor('Beta');
    if Settings.HideDeletedBooks then ExpectTitles(frmMain.tvBooksA, ['Genre uk', 'Genre ru'])
    else ExpectTitles(frmMain.tvBooksA, ['Genre uk', 'Genre ru', 'Genre deleted']);
    Require(not NewButton.Enabled, 'Nonfavorite author inherited a stale only-new mode');
    SelectAuthor('Alpha'); ToggleList(True); WaitForRefresh; CheckProtected;
    Writeln('PASS known commits refresh cached new-book IDs across collection switches and only explicit action marks them viewed');

    ShowPage(PAGE_AUTHORS); SelectAuthor('Alpha');
    var Filters := TBookColumnFilters.ForTree(frmMain.tvBooksA);
    Filters.FavoriteAuthorsOnly := True; Require(Filters.Apply(False) = 4, 'Loaded favorite column filter has stale keys');
    Heart.Click; WaitForRefresh;
    Store.Reload; Require(not Store.IsFavorite('Alpha', 'Alex', ''), 'Removing the favorite failed');
    Require(Filters.Apply(False) = 0, 'Favorite removal did not refresh the already-loaded column filter');
    ToggleList(False); Filters.Clear; Filters.Apply(False); SelectAuthor('Alpha'); Heart.Click; WaitForRefresh;
    Store.Reload; Require(Store.IsFavorite('Alpha', 'Alex', ''), 'Favorite re-add failed');
    Require(ProfileState.NewCount = 0, 'Re-add mislabeled the existing book baseline as new'); CheckProtected;
    frmMain.NotifyFavoriteCatalogChanged(TArray<Integer>.Create(OneID, TwoID));
    Require(StopItem.Enabled, 'Queued refresh has no visible cancellation action'); StopItem.Click;
    Require(not StopItem.Enabled, 'Cancellation left a stale worker action');
    Store.Reload; Require(Store.IsFavorite('Alpha', 'Alex', '') and ProfileState.HasBaseline,
      'Cancellation damaged the last complete favorite profile');
    CheckProtected;
    Writeln('PASS favorite removal refreshes loaded filters, re-add preserves baseline, cancellation retains complete profile data');

    // Corrupt catalog names must not escape favorite lookups during painting
    // or selection. This mutates only an in-memory row and restores it.
    ShowPage(PAGE_AUTHORS); SelectAuthor('Alpha');
    var AuthorNode := frmMain.tvAuthors.GetFirstSelected;
    var AuthorData: PAuthorData := frmMain.tvAuthors.GetNodeData(AuthorNode);
    Require(Assigned(AuthorData), 'Malformed author fixture has no row');
    var SavedAuthor := AuthorData^;
    try
      for var BadName in TArray<string>.Create(StringOfChar('x', 2049), 'Alpha' + #0 + 'bad') do
      begin
        AuthorData^.LastName := BadName;
        var Text := '';
        frmMain.tvAuthors.OnGetText(frmMain.tvAuthors, AuthorNode, 0, ttNormal, Text);
        frmMain.tvAuthorsChange(frmMain.tvAuthors, AuthorNode);
        Require(not Heart.Enabled, 'Malformed author remains eligible for favorite mutation');
      end;
    finally
      AuthorData^ := SavedAuthor;
      frmMain.tvAuthorsChange(frmMain.tvAuthors, AuthorNode);
    end;
    CheckProtected;
    Writeln('PASS malformed long/NUL author names keep ordinary rendering and selection usable without changing profile or catalogs');

    Writeln('TRACE favorite DPI sweep before search page'); Flush(Output);
    ShowPage(PAGE_SEARCH); OriginalPPI := frmMain.CurrentPPI;
    Writeln('TRACE favorite DPI sweep search page ready ppi=',OriginalPPI); Flush(Output);
    for var DPI in TArray<Integer>.Create(96, 144, 192, 216, 288) do
    begin
      Writeln('TRACE favorite DPI before ScaleForPPI ppi=',DPI,' tick_ms=',GetTickCount64); Flush(Output);
      frmMain.ScaleForPPI(DPI);
      Writeln('TRACE favorite DPI after ScaleForPPI ppi=',DPI,' tick_ms=',GetTickCount64); Flush(Output);
      frmMain.FormAfterMonitorDpiChanged(nil, OriginalPPI, DPI);
      Writeln('TRACE favorite DPI after monitor callback ppi=',DPI); Flush(Output);
      Application.ProcessMessages;
      Writeln('TRACE favorite DPI after messages ppi=',DPI); Flush(Output);
      var DarkBefore:=MHLThemeDark;
      try
        SetMHLTheme(True); Application.ProcessMessages; CheckInlineLayout; CheckHeartWhileEditing;
        SearchCheck.Checked:=not SearchCheck.Checked; Application.ProcessMessages; CheckInlineLayout;
        SetMHLTheme(False); Application.ProcessMessages; CheckInlineLayout; CheckHeartWhileEditing;
      finally SetMHLTheme(DarkBefore); end;
      SearchHeight := frmMain.ctpBook.Height; SearchWidth := frmMain.ctpBook.Width;
      Writeln('TRACE favorite DPI before toggle ppi=',DPI); Flush(Output);
      SearchCheck.Checked := not SearchCheck.Checked; Application.ProcessMessages;
      Writeln('TRACE favorite DPI after toggle ppi=',DPI); Flush(Output);
      Require((frmMain.ctpBook.Height = SearchHeight) and (frmMain.ctpBook.Width = SearchWidth),
        'Favorite checkbox enlarged search at DPI ' + IntToStr(DPI));
    end;
    Writeln('TRACE favorite DPI sweep before restore tick_ms=',GetTickCount64); Flush(Output);
    frmMain.ScaleForPPI(96);
    Writeln('TRACE favorite DPI after restore scale tick_ms=',GetTickCount64); Flush(Output);
    frmMain.FormAfterMonitorDpiChanged(nil, OriginalPPI, 96); Application.ProcessMessages;
    Writeln('TRACE favorite DPI sweep before protected data check'); Flush(Output);
    CheckProtected;
    Writeln('PASS inline favorite condition fits 100 to 300 percent including 225 percent without covering expression controls or expanding search');
    Store.SetFavorite('Васильев [#168147]','Андрей','Александрович',True);
    Store.SetFavorite('Васильев','Андрей','Александрович [#168147]',True);
    var AllAuthors:=frmMain.FindComponent('miAllFavoriteAuthors') as TMenuItem;
    Require(Assigned(AllAuthors) and Assigned(AllAuthors.OnClick),'Global favorite manager is not reachable from actual menu');
    var Probe:=TAllFavoriteAuthorsProbe.Create;
    Probe.Timer:=TTimer.Create(nil); Probe.Timer.Enabled:=False; Probe.Timer.Interval:=20;
    Probe.Timer.OnTimer:=Probe.Tick; Probe.ExpectedCount:=Length(Store.Entries);
    Probe.Profile:=ProfileFile; Probe.Deadline:=GetTickCount64+30000;
    // Exercise the ordinary VCL confirmation branch, which exposes buttons to
    // this in-process form probe; the native TaskDialog is not a Screen form.
    OriginalCommonDialogs:=UseLatestCommonDialogs; UseLatestCommonDialogs:=False;
    try
      Probe.Timer.Enabled:=True; AllAuthors.OnClick(AllAuthors);
      Require(Probe.Stage=5,'All-favorite manager did not complete cancel/confirm workflow');
      WaitForRefresh;
      Probe.Timer.Enabled:=True; AllAuthors.OnClick(AllAuthors);
      Require(Probe.Stage=6,'All-favorite manager could not reopen persisted list');
      Store.Reload;
      Require(not Store.IsFavorite('Васильев [#168147]','Андрей','Александрович') and
        Store.IsFavorite('Васильев','Андрей','Александрович [#168147]'),
        'Global favorite UI removed another spelling');
      WaitForRefresh; CheckProtected;
      Writeln('PASS all favorite authors actual menu includes absent names, filters, DPI, cancel, exact-key removal and reopen without changing books');
    finally UseLatestCommonDialogs:=OriginalCommonDialogs; Probe.Timer.Free; Probe.Free; end;
    Flush(Output);
  finally
    Store.Free; Settings.ShowInfoPanel := OriginalInfo;
  end;
end;
