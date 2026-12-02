// Publisher search, browser and aligned annotation regression.

type
  TPublisherBrowseDriver = class
    Started: UInt64;
    CancelOnly, Finished: Boolean;
    Error: string;
    procedure Tick(Sender: TObject);
  end;

procedure TPublisherBrowseDriver.Tick(Sender: TObject);
var
  Dialog: TForm;
  List: TListView;
  Filter: TEdit;
  Choose: TButton;
begin
  Dialog := nil;
  for var I := 0 to Screen.FormCount - 1 do
    if Screen.Forms[I].Name = 'PublisherBrowse' then
      Dialog := Screen.Forms[I];
  if not Assigned(Dialog) or not Dialog.Visible then Exit;
  try
    List := Dialog.FindComponent('PublisherBrowseList') as TListView;
    Filter := Dialog.FindComponent('PublisherBrowseFilter') as TEdit;
    Choose := Dialog.FindComponent('PublisherBrowseChoose') as TButton;
    if GetTickCount64 - Started > 10000 then
      raise Exception.Create('Publisher browser did not load: ' +
        TLabel(Dialog.FindComponent('PublisherBrowseStatus')).Caption);
    Require(Filter.Text = '', 'Publisher browser search was prefilled');
    if List.Items.Count = 0 then Exit;
    Filter.Text := 'еЖиК';
    Require(List.Items.Count = 2, 'Publisher browser must group spelling variants, hide deleted-only matches and retain the prefix match');
    var Found := False;
    for var I := 0 to List.Items.Count - 1 do
    begin
      var Item := List.Items[I];
      if Item.Caption.Contains(' — ') then Continue;
      Require(Item.SubItems.Count > 0, 'Publisher browser omitted the book count');
      Require(Item.SubItems[0] = '2', 'Publisher browser did not count both variant spellings');
      Item.Selected := True;
      Found := True;
      Break;
    end;
    Require(Found, 'Publisher browser omitted the grouped publisher');
    Require(Choose.Enabled, 'Ready publisher browser cannot open the selected publisher');
    if CancelOnly then Dialog.ModalResult := mrCancel
    else Choose.Click;
    Finished := True;
    TTimer(Sender).Enabled := False;
  except
    on E: Exception do
    begin
      Error := E.Message;
      Dialog.ModalResult := mrCancel;
      TTimer(Sender).Enabled := False;
    end;
  end;
end;

procedure TestPublisherSearch(const One: IBookCollection; OneID: Integer);
var
  Edit: TMHLButtonedEdit;
  QueryMode: TSearchQueryModeControl;
  Menu: TMenuItem;
  IDs: array[0..7] of Integer;
  I, OriginalPPI: Integer;
  BeforeData, PresetHash: string;
  Reopened: TSearchPresets;

  function DataSnapshot: string;
  var DB: TSQLiteDatabase; Rows: TSQLiteQuery;
  begin
    Result := '';
    DB := TSQLiteDatabase.CreateReadOnly(SystemDB.GetCollectionInfo(OneID).DBFileName);
    try
      Rows := DB.NewQuery('SELECT BookID,quote(LibID),quote(Title),quote(Publisher),quote(Ext),' +
        'Rate,Progress,hex(Review),IsDeleted,IsLocal,BookSize FROM Books ORDER BY BookID');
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

  procedure RunPublisherBrowse(CancelOnly: Boolean);
  var
    Driver: TPublisherBrowseDriver;
    Timer: TTimer;
  begin
    Menu := frmMain.FindComponent('miBrowsePublishers') as TMenuItem;
    Require(Assigned(Menu) and Assigned(Menu.OnClick), 'Collection menu lacks publisher browsing');
    Driver := TPublisherBrowseDriver.Create;
    Timer := TTimer.Create(nil);
    try
      Driver.CancelOnly := CancelOnly;
      Driver.Started := GetTickCount64;
      Timer.Interval := 50;
      Timer.OnTimer := Driver.Tick;
      Menu.Click;
      Require(Driver.Finished, 'Publisher browser failed: ' + Driver.Error);
    finally
      Timer.Free;
      Driver.Free;
    end;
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
  RunPublisherBrowse(True);
  Require(Edit.Text = 'Unapplied publisher text', 'Cancel changed the current search');
  ExpectTitles(frmMain.tvBooksSR, []);
  frmMain.edFTitle.Text := 'FB2';
  RunPublisherBrowse(False);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher Cyrillic FB2']);
  frmMain.edFTitle.Text := '';
  frmMain.DoApplyFilter(nil);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB']);
  frmMain.cbPresetName.Text := 'Выбранное издательство';
  frmMain.SaveSearchPreset(nil);
  frmMain.DoClearFilter(False);
  frmMain.cbPresetName.Text := 'Выбранное издательство';
  frmMain.cbPresetNameSelect(nil);
  frmMain.DoApplyFilter(nil);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB']);
  Edit.Text := 'еЖиК pReSs';
  frmMain.DoApplyFilter(nil);
  ExpectTitles(frmMain.tvBooksSR, ['Publisher Cyrillic FB2', 'Publisher Cyrillic EPUB', 'Publisher prefix TXT']);
  Writeln('PASS publisher browser counts visible books, applies the exact publisher and preserves other search conditions');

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
end;
