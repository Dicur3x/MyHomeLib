// Publisher search, tab and aligned annotation regression.

procedure TestPublisherSearch(const One: IBookCollection; OneID: Integer);
var
  Edit: TMHLButtonedEdit;
  QueryMode: TSearchQueryModeControl;
  Menu: TMenuItem;
  IDs: array[0..7] of Integer;
  I, OriginalPPI: Integer;
  BeforeData, PresetHash: string;
  Reopened: TSearchPresets;

  function DataSnapshot(IncludePublisher: Boolean = True): string;
  var DB: TSQLiteDatabase; Rows: TSQLiteQuery;
  begin
    Result := '';
    DB := TSQLiteDatabase.CreateReadOnly(SystemDB.GetCollectionInfo(OneID).DBFileName);
    try
      var PublisherColumn := '';
      if IncludePublisher then PublisherColumn := 'quote(Publisher),';
      Rows := DB.NewQuery('SELECT BookID,quote(LibID),quote(Title),'+PublisherColumn+'quote(Ext),' +
        'Rate,Progress,hex(Review),IsDeleted,IsLocal,BookSize,Folder,FileName,InsideNo,ISBN,City,PubYear ' +
        'FROM Books ORDER BY BookID');
      try
        Rows.Open;
        while not Rows.Eof do
        begin
          for var Column := 0 to Rows.ColCount - 1 do
          begin
            var Value := Rows.FieldAsString(Column);
            Result := Result + IntToStr(Length(Value)) + ':' + Value;
          end;
          Result := Result + #10;
          Rows.Next;
        end;
      finally Rows.Free; end;
    finally DB.Free; end;
  end;

  function AddPublisherBook(const Title, Publisher, Extension: string): Integer;
  var Book: TBookRecord;
  begin
    Result := AddBook(One, Title, 'Publisher oracle', 'ru', '', '0.1');
    One.GetBookRecord(CreateBookKey(Result, OneID), Book, True);
    Book.Publisher := Publisher;
    Book.FileExt := Extension;
    One.UpdateBook(Book);
  end;

  procedure ExpectSearch(const Value: string; const Expected: array of string; Exact: Boolean = False);
  var Criteria: TBookSearchCriteria; Iterator: IBookIterator; Book: TBookRecord;
    Actual, Wanted: TStringList;
  begin
    Criteria := Default(TBookSearchCriteria);
    Criteria.DateIdx := -1;
    Criteria.CollapseMultiSeriesResults := True;
    Criteria.Publisher := Value;
    Criteria.PublisherExact := Exact;
    Iterator := One.Search(Criteria, False);
    Actual := TStringList.Create;
    Wanted := TStringList.Create;
    try
      Require(Iterator.RecordCount = Length(Expected), 'Publisher search count differs from expected books');
      while Iterator.Next(Book) do Actual.Add(Book.Title);
      for var Title in Expected do Wanted.Add(Title);
      Actual.Sort;
      Wanted.Sort;
      Require(Actual.Text = Wanted.Text,
        'Publisher query mismatch for ' + Value + ': ' + Actual.CommaText);
    finally Wanted.Free; Actual.Free; end;
  end;

  procedure SortByCount(List: TVirtualStringTree);
  var Hit: TVTHeaderHitInfo;
  begin
    Hit:=Default(TVTHeaderHitInfo); Hit.Button:=mbLeft; Hit.Column:=1;
    List.OnHeaderClick(List.Header,Hit);
  end;

  procedure CheckPublishersTab;
  var View: TPublisherSeriesView; List: TVirtualStringTree;
    Status: TLabel;
    Deadline: UInt64;
  begin
    View := nil;
    for var I := 0 to frmMain.pgControl.PageCount-1 do
      if frmMain.pgControl.Pages[I].Tag = PAGE_PUBLISHERS then
        View := frmMain.pgControl.Pages[I].Owner as TPublisherSeriesView;
    Require(Assigned(View) and (View.Tab.Caption = 'Издательства') and
      (frmMain.pgControl.Pages[View.Tab.PageIndex-1].Tag = PAGE_PUBLISHER_SERIES),
      'Publishers tab is missing beside publisher series');
    List := View.PublisherList.List;
    frmMain.pgControl.ActivePage := View.Tab;
    frmMain.pgControlChange(nil);
    Deadline := GetTickCount64 + 10000;
    repeat
      Application.ProcessMessages;
      Sleep(10);
    until View.PublisherList.Ready or (GetTickCount64 >= Deadline);
    Require(View.PublisherList.Ready, 'Publisher list did not load');
    // A hidden VCL edit without a window handle only stores Text. Exercise
    // the real EN_CHANGE path used when typing in the visible publisher tab.
    frmMain.Show;
    Application.ProcessMessages;
    Require(View.Search.HandleAllocated, 'Publisher search edit was not created');
    Require(Assigned(View.Search.OnChange), 'Publisher filter has no change handler');
    Require(View.PublisherList.Ready, 'Publisher filter suspended during tab activation');
    Status := View.PublisherList.FindComponent('PublisherListStatus') as TLabel;
    Require(not Status.Visible, 'Loaded publishers leave an empty status strip');
    View.Search.SetFocus;
    View.Search.SelectAll;
    for var C in string('еЖиК') do View.Search.Perform(WM_CHAR, Ord(C), 1);
    Require(View.Search.Text = 'еЖиК', 'Publisher filter did not receive keystrokes');
    Require(List.RootNodeCount = 2, 'Publisher filter did not group name variants or hid the wrong deleted rows');
    SortByCount(List);
    Require(List.Text[List.GetFirst,1] = '2', 'Descending book count is incorrect');
    List.FocusedNode := List.GetFirst;
    Deadline := GetTickCount64 + 10000;
    repeat
      Application.ProcessMessages;
      Sleep(10);
    until (View.Books.TotalCount = 2) or (GetTickCount64 >= Deadline);
    ExpectTitles(View.Books, ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB']);
    SortByCount(List);
    Require(List.Text[List.GetFirst,1] = '1', 'Ascending book count is incorrect');
    Require(Assigned(List.FocusedNode) and (List.FocusedNode.Index = 1), 'Sorting lost the selected publisher');
    List.FocusedNode := List.GetFirst;
    Deadline := GetTickCount64 + 10000;
    repeat
      Application.ProcessMessages;
      Sleep(10);
    until (View.Books.TotalCount = 1) or (GetTickCount64 >= Deadline);
    ExpectTitles(View.Books, ['Publisher prefix TXT']);
    ShowPage(PAGE_SEARCH);
    Require(Edit.Text = 'Unapplied publisher text', 'Publisher navigation overwrote the current search draft');
    ExpectTitles(frmMain.tvBooksSR, []);
    frmMain.pgControl.ActivePage := View.Tab;
    frmMain.pgControlChange(nil);
    ExpectTitles(View.Books, ['Publisher prefix TXT']);
    View.Search.Text := 'no publisher with this name';
    Require(Status.Visible and (Status.Caption <> ''), 'No-results status is hidden');
    View.Search.Clear;
    Require(not Status.Visible, 'Clearing the filter leaves an empty status strip');
    ShowPage(PAGE_SEARCH);
  end;

  procedure CheckLargePublisherSort;
  var View: TPublisherSeriesView; DB: TSQLiteDatabase; List: TVirtualStringTree;
    FileName: string; Deadline, Started: UInt64;
    Bitmap: TBitmap;
    SavedDark: Boolean;
    HeaderEdge, HeaderHeight: Integer;
  begin
    FileName := Settings.AppPath + 'publishers-scale.sqlite';
    DB := TSQLiteDatabase.Create(FileName);
    try
      DB.ExecSQL('CREATE TABLE Books (Publisher TEXT, IsDeleted INTEGER, IsLocal INTEGER)');
      DB.ExecSQL('WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM n WHERE i<30000) '+
        'INSERT INTO Books SELECT printf(''Publisher %05d'', i), 0, 1 FROM n');
      DB.ExecSQL('INSERT INTO Books VALUES (''Publisher 30000'', 0, 1)');
      Require(DB.QuerySingleInt('SELECT COUNT(DISTINCT Publisher) FROM Books')=30000,
        'Publisher scale fixture was incomplete before displaying it');
    finally DB.Free; end;
    View := nil;
    for var Index := 0 to frmMain.pgControl.PageCount-1 do
      if frmMain.pgControl.Pages[Index].Tag = PAGE_PUBLISHERS then
        View := frmMain.pgControl.Pages[Index].Owner as TPublisherSeriesView;
    Require(Assigned(View),'Publisher scale test could not find the production tab');
    var PreviousPage := frmMain.pgControl.ActivePage;
    try
      frmMain.pgControl.ActivePage := View.Tab;
      View.PublisherList.Invalidate;
      View.Search.Clear;
      List := View.PublisherList.List;
      View.PublisherList.Load(FileName, True, False);
      Deadline := GetTickCount64 + 20000;
      repeat
        Application.ProcessMessages;
        Sleep(10);
      until View.PublisherList.Ready or (GetTickCount64 >= Deadline);
      Require(View.PublisherList.Ready and (List.RootNodeCount = 30000),
        Format('Large publisher list: loaded=%s, count=%d, status=%s',
          [BoolToStr(View.PublisherList.Ready,True),List.RootNodeCount,
           TLabel(View.PublisherList.FindComponent('PublisherListStatus')).Caption]));
      Started := GetTickCount64;
      SortByCount(List);
      Require((List.Text[List.GetFirst,0] = 'Publisher 30000') and (List.Text[List.GetFirst,1] = '2'),
        'Sorting the large list omitted the publisher with the most books');
      SortByCount(List);
      Require(List.Text[List.GetLast,0] = 'Publisher 30000',
        'Reversing the large publisher sort gave the wrong results');
      Require(GetTickCount64 - Started < 1500, 'Sorting 30000 publishers blocked the window');
      Writeln('PASS 30000 publishers sorted twice in ', GetTickCount64 - Started, ' ms');
      SavedDark := MHLThemeDark;
      Bitmap := TBitmap.Create;
      try
        SetMHLTheme(True);
        Application.ProcessMessages;
        Require(MHLThemeDark and (GetWindowLong(List.Handle,GWL_STYLE) and WS_VSCROLL <> 0),
          'Publisher theme test needs the dark style and a vertical scrollbar');
        HeaderEdge := List.Header.Columns.TotalWidth;
        HeaderHeight := List.Header.Height;
        Bitmap.SetSize(List.Width, HeaderHeight);
        List.Header.Columns.PaintHeader(Bitmap.Canvas, Rect(0,0,List.Width,HeaderHeight), Point(0,0));
        Require((HeaderEdge<List.Width-2) and
          (Bitmap.Canvas.Pixels[HeaderEdge+1,HeaderHeight div 2] = ColorToRGB(MHLThemeBackground)),
          'The gap above the publisher scrollbar ignored the dark palette');
        Writeln('PASS publisher header corner uses the dark palette beside a vertical scrollbar');
      finally Bitmap.Free; SetMHLTheme(SavedDark); end;
    finally
      frmMain.pgControl.ActivePage := PreviousPage;
      View.PublisherList.Invalidate;
      TFile.Delete(FileName);
    end;
  end;

  procedure CheckPublisherMerge;
  const FinalName = 'ЁЖИК PRESS';
  var View: TPublisherSeriesView; List: TVirtualStringTree; Plan: TSeriesAliasPlan;
    Book: TBookRecord; BeforeMerge, BeforeOtherFields, Backup: string;
    DB: TSQLiteDatabase; Deadline: UInt64; Rejected, Applying: Boolean;
    Selection: TArray<string>;
  begin
    View := nil;
    for var Index := 0 to frmMain.pgControl.PageCount-1 do
      if frmMain.pgControl.Pages[Index].Tag = PAGE_PUBLISHERS then
        View := frmMain.pgControl.Pages[Index].Owner as TPublisherSeriesView;
    Require(Assigned(View),'Publisher merge requires the production tab');
    List := View.PublisherList.List;
    One.GetBookRecord(CreateBookKey(IDs[7],OneID), Book, True);
    Book.Publisher := 'Ежик Press — серия';
    One.UpdateBook(Book);
    frmMain.pgControl.ActivePage := View.Tab;
    frmMain.pgControlChange(nil);
    View.Search.Text := 'ежик';
    Deadline := GetTickCount64+10000;
    repeat Application.ProcessMessages; Sleep(10);
    until ((List.RootNodeCount=2) and (View.Books.TotalCount>0)) or (GetTickCount64>=Deadline);
    Require((List.RootNodeCount=2) and (toMultiSelect in List.TreeOptions.SelectionOptions) and
      Assigned(List.PopupMenu), 'The publisher list is missing multi-selection or its popup');
    var MergeItem := frmMain.FindComponent('miMergeCatalogNames') as TMenuItem;
    List.PopupMenu.OnPopup(List.PopupMenu);
    Require(MergeItem.Visible and not MergeItem.Enabled, 'Merge must require more than one selected publisher');
    List.Selected[List.GetLast] := True;
    List.Selected[List.GetFirst] := True;
    List.PopupMenu.OnPopup(List.PopupMenu);
    Require(MergeItem.Visible and MergeItem.Enabled and string(MergeItem.Caption).Contains('издательства'),
      'The selected publishers have no merge command');
    Selection := View.PublisherList.SelectedNames;
    BeforeMerge := DataSnapshot;
    BeforeOtherFields := DataSnapshot(False);
    Plan := TSeriesAliasPlan.Create(One,SystemDB);
    try
      Rejected := False;
      try Plan.PreviewPublishers(Selection,'ÉLAN Éditions');
      except on E: Exception do Rejected := E.Message.Contains('уже есть'); end;
      Require(Rejected and (BeforeMerge=DataSnapshot), 'Merge preview consumed an unselected publisher');
      Plan.PreviewPublishers(Selection,FinalName);
      Require((Plan.Count=1) and (Plan.PublisherBooks=4) and (BeforeMerge=DataSnapshot),
        'Publisher preview lost a hidden book or changed the catalog');
      Applying := False;
      Rejected := False;
      try
        Plan.Apply('',
          procedure(const Stage: string; Current, Total: Integer)
          begin Applying := Stage='Объединение записей коллекции'; end,
          function: Boolean begin Result:=Applying; end);
      except on E: EAbort do Rejected:=True; end;
      Require(Rejected and (BeforeMerge=DataSnapshot), 'Canceled publisher merge changed catalog data');
      Plan.PreviewPublishers(Selection,FinalName);
      Backup := TPath.Combine(Settings.TempPath,'publisher-merge-test-'+TGUID.NewGuid.ToString);
      Plan.Apply(Backup,nil,nil);
      Require((BeforeOtherFields=DataSnapshot(False)) and
        (ReadCollectionBackupInfo(Backup).Operation=cboPublishers) and
        TFile.Exists(TPath.Combine(Backup,'publishers.txt')), 'Merge changed other fields or omitted its backup report');
      DB := TSQLiteDatabase.CreateReadOnly(TPath.Combine(Backup,'destination.hlc2'));
      try
        Require(DB.QuerySingleString('SELECT Publisher FROM Books WHERE BookID=?',[IDs[0]])<>FinalName,
          'Publisher merge backup does not represent the previous catalog');
      finally DB.Free; end;
      for var Index in [0,1,4,7] do
      begin
        One.GetBookRecord(CreateBookKey(IDs[Index],OneID),Book,True);
        Require(Book.Publisher=FinalName,'Publisher merge left a selected book under the old name');
      end;
      ExpectSearch(FinalName,['Publisher Cyrillic FB2','Publisher Cyrillic EPUB','Publisher prefix TXT',
        'Publisher deleted fixture'],True);
      ExpectSearch('Ежик Press — серия',[],True);
    finally Plan.Free; end;
    Writeln('PASS publisher merge combines selected names including hidden books, rolls back cancellation and preserves other fields');
  end;

  function PublisherColumn(Tree: TBookTree): Integer;
  begin
    Result := -1;
    for var Index := 0 to Tree.Header.Columns.Count - 1 do
      if Tree.Header.Columns[Index].Tag = COL_PUBLISHER then Exit(Index);
  end;

  procedure CheckAnnotationLayout;
  var Body: TWinControl;
  begin
    Body := frmMain.edFAnnotation.Parent;
    Require(frmMain.Label7.Visible and frmMain.edFAnnotation.Visible,
      'Expanded extra search fields lost the annotation label/input');
    Require((frmMain.Label7.Top + frmMain.Label7.Height <= frmMain.edFAnnotation.Top) and
      (frmMain.edFAnnotation.Top + frmMain.edFAnnotation.Height <= Body.ClientHeight - Body.Padding.Bottom),
      'Annotation is covered, clipped or outside its expanded panel at ' + IntToStr(frmMain.CurrentPPI));
    Require((frmMain.edFSeries.BoundsRect.Bottom<=frmMain.edFGenre.Top) and
      (frmMain.edFGenre.BoundsRect.Bottom<Edit.Top),
      'Extra publisher field moved ahead of the compact common search fields');
  end;

begin
  RequireIsolatedRegression;
  Require(One.CollectionID = OneID, 'Publisher regression requires the isolated current collection');
  Edit := TMHLButtonedEdit(frmMain.FindComponent('edFPublisher'));
  Require(Assigned(Edit) and (Edit.Parent = frmMain.edFSeries.Parent) and
    Assigned(Edit.OnKeyDown) and Assigned(Edit.OnRightButtonClick),
    'Publisher search field is missing its layout, Enter or expression editor');
  Require(Edit.Hint.Contains('каталоге') and Edit.Hint.Contains('INPX'),
    'Publisher field does not explain unavailable catalog metadata');
  IDs[0] := AddPublisherBook('Publisher Cyrillic FB2', 'Ёжик Press', '.fb2');
  IDs[1] := AddPublisherBook('Publisher Cyrillic EPUB', 'еЖиК pReSs', '.epub');
  IDs[2] := AddPublisherBook('Publisher accented DOCX', 'ÉLAN Éditions', '.docx');
  IDs[3] := AddPublisherBook('Publisher apostrophe PDF', 'O''Reilly Media', '.pdf');
  IDs[4] := AddPublisherBook('Publisher prefix TXT', 'Ежик Press — серия', '.txt');
  IDs[5] := AddPublisherBook('Publisher absent DjVu', '', '.djvu');
  IDs[6] := AddPublisherBook('Publisher punctuation', #$00A0 + 'O''Reilly 100%_ AND Sons' + #$00A0, '.fb2');
  IDs[7] := AddPublisherBook('Publisher deleted fixture', 'Ежик hidden', '.fb2');
  var DeletedBook: TBookRecord;
  One.GetBookRecord(CreateBookKey(IDs[7],OneID), DeletedBook, True);
  Include(DeletedBook.BookProps,bpIsDeleted);
  One.UpdateBook(DeletedBook);
  One.SetReview(CreateBookKey(IDs[0], OneID), 'Издательство не должно менять мою заметку ё');
  One.SetRate(CreateBookKey(IDs[0], OneID), 5);
  One.SetProgress(CreateBookKey(IDs[0], OneID), 63);
  BeforeData := DataSnapshot;

  // Independent result oracle across Unicode case, ё/е, exact and partial forms.
  ExpectSearch('еЖиК pReSs', ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB', 'Publisher prefix TXT']);
  ExpectSearch('="ёжИК press"', ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB']);
  ExpectSearch('="éLaN éditions"', ['Publisher accented DOCX']);
  ExpectSearch('="O''Reilly Media"', ['Publisher apostrophe PDF']);
  ExpectSearch('UNKNOWN PUBLISHER', []);
  ExpectSearch('еЖиК pReSs', ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB'], True);
  ExpectSearch('o''reilly 100%_ and sons', ['Publisher punctuation'], True);
  Require(DataSnapshot = BeforeData, 'Publisher search changed catalog or personal data');
  Writeln('PASS publisher queries preserve Unicode case, ё/е and exact matches for FB2, EPUB, DOCX, PDF and TXT metadata');

  ShowPage(PAGE_SEARCH);
  frmMain.DoClearFilter(False);
  QueryMode := frmMain.FindComponent('SearchQueryModeControl') as TSearchQueryModeControl;
  Require(Assigned(QueryMode) and (QueryMode.Mode = sqmText),
    'Fresh publisher search did not reset to ordinary text mode');
  QueryMode.Mode := sqmExpression;
  StartSQLiteProfile;
  Edit.Text := '="ёжИК press"';
  SaveSQLiteProfile(Settings.AppPath + 'publisher-search-typing.tsv');
  StopSQLiteProfile;
  {$IFDEF MHL_SQL_PROFILE}
  Require(not TFile.ReadAllText(Settings.AppPath + 'publisher-search-typing.tsv').Contains('MHLGenreMatches'),
    'Typing the publisher condition started a catalog query before Apply');
  {$ENDIF}
  ExpectTitles(frmMain.tvBooksSR, []);
  frmMain.DoApplyFilter(nil);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB']);
  Edit.Text := 'Unapplied publisher draft';
  frmMain.HideDeletedBooksExecute(nil);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB']);
  Require(Edit.Text = 'Unapplied publisher draft', 'Deletion toggle erased or applied a publisher draft');
  QueryMode.Mode := sqmText;
  frmMain.DoApplyFilter(nil);
  ExpectTitles(frmMain.tvBooksSR, []);
  Writeln('PASS publisher input waits for Apply and is part of the applied snapshot without consuming later drafts');

  QueryMode.Mode := sqmExpression;
  Edit.Text := '="éLaN éditions"';
  frmMain.cbPresetName.Text := 'Издательство — точное';
  frmMain.SaveSearchPreset(nil);
  PresetHash := THashSHA2.GetHashStringFromFile(Settings.SystemFileName[sfPresets]);
  Reopened := TSearchPresets.Create;
  try
    Reopened.Load(Settings.SystemFileName[sfPresets]);
    Require(QueryMode.Mode = sqmExpression, 'Saving the publisher preset changed its query mode');
    Require(Reopened.GetPreset('Издательство — точное').QueryMode = sqmExpression,
      'Publisher preset lost its explicit query mode after compressed XML reopen');
    Require(Reopened.GetPreset('Издательство — точное').Items[SF_PUBLISHER] = Edit.Text,
      'Publisher preset lost its typed Unicode expression after compressed XML reopen');
  finally Reopened.Free; end;
  frmMain.DoClearFilter(False);
  Require((Edit.Text = '') and (QueryMode.Mode = sqmText),
    'Clear did not reset the publisher condition and ordinary text mode');
  frmMain.cbPresetName.Text := 'Издательство — точное';
  frmMain.cbPresetNameSelect(nil);
  Require((Edit.Text = '="éLaN éditions"') and (QueryMode.Mode = sqmExpression),
    'Selecting the publisher preset lost its expression or explicit query mode');
  ExpectTitles(frmMain.tvBooksSR, []);
  frmMain.DoApplyFilter(nil);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher accented DOCX']);
  Require(THashSHA2.GetHashStringFromFile(Settings.SystemFileName[sfPresets]) = PresetHash,
    'Publisher preset selection rewrote stored bytes');
  Writeln('PASS publisher presets preserve typed expressions across save/clear/select/reopen without automatic search');

  frmMain.DoClearFilter(False);
  if not Settings.HideDeletedBooks then frmMain.HideDeletedBooksExecute(nil);
  Edit.Text := 'Unapplied publisher text';
  CheckPublishersTab;
  CheckLargePublisherSort;
  Edit.Text := 'еЖиК pReSs';
  frmMain.DoApplyFilter(nil);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB', 'Publisher prefix TXT']);
  Writeln('PASS publishers tab filters and sorts counts, lists exact books and preserves the existing search');

  Menu := TMenuItem(frmMain.FindComponent('miColumnPublisher'));
  Require(Assigned(Menu) and (Menu.Tag = COL_PUBLISHER) and Assigned(Menu.OnClick),
    'Publisher column is absent from the header menu');
  var HadColumn := PublisherColumn(frmMain.tvBooksSR) >= 0;
  Require(Menu.Checked = HadColumn, 'Publisher header menu disagrees with the current view');
  Menu.OnClick(Menu);
  Require((PublisherColumn(frmMain.tvBooksSR) >= 0) <> HadColumn, 'Publisher column menu cannot toggle visibility');
  Menu.OnClick(Menu);
  Require((PublisherColumn(frmMain.tvBooksSR) >= 0) = HadColumn,
    'Publisher column toggle did not restore the original layout');
  Writeln('PASS publisher header toggle preserves each saved column layout');

  OriginalPPI := frmMain.CurrentPPI;
  if not Settings.SearchMoreExpanded then
    TButton(frmMain.FindComponent('SearchMoreFiltersButton')).Click;
  frmMain.ctpBook.Collapsed := False;
  for I in [96, 144, 192] do
  begin
    frmMain.ScaleForPPI(I);
    frmMain.FormAfterMonitorDpiChanged(nil, OriginalPPI, I);
    CheckAnnotationLayout;
    frmMain.ctpBook.Collapsed := True;
    frmMain.FormAfterMonitorDpiChanged(nil, I, I);
    Require(frmMain.ctpBook.Collapsed, 'Search layout automatically opened a user-collapsed category');
    frmMain.ctpBook.Collapsed := False;
    CheckAnnotationLayout;
  end;
  frmMain.Label7.Font.Size := 24;
  frmMain.FormAfterMonitorDpiChanged(nil, frmMain.CurrentPPI, frmMain.CurrentPPI);
  CheckAnnotationLayout;
  Require(DataSnapshot = BeforeData, 'Search layout/preset/column operations changed source or personal data');
  Writeln('PASS expanded annotation remains visible at 100%, 150% and 200% and larger caption fonts while collapsed sections stay collapsed');
  frmMain.ScaleForPPI(OriginalPPI);
  CheckPublisherMerge;
end;
