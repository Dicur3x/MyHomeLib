// New metadata predicates and cross-book notes. Isolated catalogs/profile only.
type
  TFeedback20NoteOpenProbe = class
    Timer: TTimer;
    Stage: Integer;
    Done: Boolean;
    procedure Tick(Sender: TObject);
  end;
  TDescriptionDialogProbe = class
    Timer: TTimer;
    Collection: IBookCollection;
    Book: TBookRecord;
    Done, HasSource, ExpectEditor: Boolean;
    Failure: string;
    procedure Tick(Sender: TObject);
  end;

procedure TDescriptionDialogProbe.Tick(Sender: TObject);
var Details: TfrmBookDetails; KeywordsVisible: Boolean;
begin
  for var I:=0 to Screen.FormCount-1 do
    if (Screen.Forms[I] is TfrmBookDetails) and Screen.Forms[I].Visible then
    begin
      Details:=TfrmBookDetails(Screen.Forms[I]);
      Timer.Enabled:=False;
      try
        Require((Details.Annotation.Trim=Book.Annotation) and not Details.ReviewChanged,
          'Opening a stored description changed or hid it');
        KeywordsVisible:=False;
        for var Item in Details.lvFileInfo.Items do
          if (Item.Caption='Ключевые слова') and (Item.SubItems[0]=Book.KeyWords) then KeywordsVisible:=True;
        Require(KeywordsVisible,'Catalogue keywords were not shown when the book file is absent');
        Require((Details.btnAnnotationFile.Enabled=HasSource) and not Details.mmoAnnotation.ReadOnly,
          'Wrong source availability or edit access in book details');
        if ExpectEditor then
          Require((Details.pcBookInfo.ActivePage=Details.tsAnnotation) and Details.btnAnnotationSite.Enabled,
            'Edit Description did not focus the local editor or offer the source description');
        Collection.SetReview(Book.BookKey,'Другой отзыв, сохранённый параллельно');
        Details.mmoAnnotation.Text:='Моё новое описание — ё 😀';
        Done:=True;
      except
        on E: Exception do Failure:=E.Message;
      end;
      if Failure='' then TButton(Details.FindComponent('btnSaveDescription')).Click
      else Details.Close;
      Exit;
    end;
end;

procedure TFeedback20NoteOpenProbe.Tick(Sender: TObject);
begin
  for var I:=0 to Screen.FormCount-1 do
    if Screen.Forms[I].Visible then
    begin
      if (Stage=0) and Assigned(Screen.Forms[I].FindComponent('NotesList')) then
      begin
        var Manager:=Screen.Forms[I]; var List:=TListView(Manager.FindComponent('NotesList'));
        Require(List.Items.Count=2,'Integrated global note manager lost its books');
        List.Items[0].Selected:=True; List.Items[0].Focused:=True; Stage:=1;
        for var Component in Manager do
          if (Component is TButton) and (TButton(Component).Caption='Открыть книгу') then
          begin TButton(Component).Click; Exit; end;
      end
      else if (Stage=1) and (Screen.Forms[I] is TfrmBuiltinReader) then
      begin
        var Reader:=TfrmBuiltinReader(Screen.Forms[I]); if not Reader.Ready then Continue;
        Require(Reader.BookText.Contains('Exact note book body'),'Global note command opened an unrelated book');
        Require(Reader.TextPosition=17,'Global note command lost its saved position');
        Reader.NextPage; Require(Reader.TextPosition>17,'Integrated note reader did not advance');
        Stage:=2; Done:=True; Timer.Enabled:=False; Reader.Close; Exit;
      end;
    end;
end;

function Feedback20HasAnnotation(Control: TWinControl; const Text: string): Boolean;
begin
  Result:=(Control is TMemo) and Control.Visible and string(TMemo(Control).Text).Contains(Text);
  if Result then Exit;
  for var I:=0 to Control.ControlCount-1 do
    if (Control.Controls[I] is TWinControl) and Feedback20HasAnnotation(TWinControl(Control.Controls[I]),Text) then Exit(True);
end;

procedure TestCatalogueDescription(const One: IBookCollection; OneID: Integer); forward;

procedure ConfirmAllListedNotes(Accept: Boolean; EntryCount: Integer);
begin
  TThread.ForceQueue(nil,procedure
    begin
      for var I:=0 to Screen.FormCount-1 do
        if Screen.Forms[I].Visible and (Screen.Forms[I].Name='ReaderDeleteAllListedNotesPrompt') then
        begin
          var Prompt:=Screen.Forms[I]; Prompt.ModalResult:=mrCancel;
          var ShowsCount:=False;
          for var Component in Prompt do
            if (Component is TLabel) and string(TLabel(Component).Caption).Contains('('+IntToStr(EntryCount)+')') then
              ShowsCount:=True;
          Require(ShowsCount,'Bulk cleanup did not show the number of listed notes');
          if Accept then Prompt.ModalResult:=mrOk;
          Exit;
        end;
      Require(False,'Bulk cleanup did not ask for confirmation');
    end,150);
end;

procedure ConfirmCatalogueNotesCleanup(Accept, SelectLegacy: Boolean; ConfirmedCount, LegacyCount: Integer;
  DeleteAll: Boolean = False);
begin
  TThread.ForceQueue(nil,procedure
    begin
      for var I:=0 to Screen.FormCount-1 do
        if Screen.Forms[I].Visible and (Screen.Forms[I].Name='ReaderDeleteMissingNotesPrompt') then
        begin
          var Prompt:=Screen.Forms[I];
          try
            Require(ColorToRGB(Prompt.Color)=ColorToRGB(MHLThemeBackground),'Cleanup review ignored the dark theme');
            var List:=TListView(Prompt.FindComponent('NotesCleanupList'));
            var Confirm:=TButton(Prompt.FindComponent('ConfirmNotesCleanup'));
            Require(List.Items.Count=ConfirmedCount+LegacyCount,'Cleanup review omitted a candidate or included a protected note');
            var Checked:=0;
            for var Item in List.Items do
              if Item.Checked then
              begin
                Inc(Checked);
                Require(Item.SubItems[1]='Книга отсутствует в каталогах','Cleanup preselected a legacy note');
              end;
            Require((Checked=ConfirmedCount) and (Confirm.Enabled=(Checked>0)),'Wrong initial cleanup selection');
            if DeleteAll then
            begin
              var Bulk:=TButton(Prompt.FindComponent('ConfirmAllNotesCleanup'));
              Require(Bulk.Enabled,'Deleting all listed notes required individual checkmarks');
              ConfirmAllListedNotes(Accept,List.Items.Count);
              Bulk.Click;
              Require(Prompt.ModalResult<>mrOk,'Bulk cleanup used the selected-only action');
              if not Accept then
              begin
                Require(Prompt.ModalResult=mrNone,'Cancelling bulk confirmation closed the review');
                Prompt.ModalResult:=mrCancel;
              end;
              Exit;
            end;
            if SelectLegacy then
              for var Item in List.Items do
                if Item.SubItems[1]='Старая заметка без привязки' then begin Item.Checked:=True; Break; end;
            if Accept then
            begin Require(Confirm.Enabled,'Checking the legacy note did not enable deletion'); Confirm.Click; end
            else Prompt.ModalResult:=mrCancel;
          except
            Prompt.ModalResult:=mrCancel;
            raise;
          end;
          Exit;
        end;
      Require(False,'Cleanup did not ask before deleting notes');
    end,150);
end;

procedure TestCatalogueNotesCleanup(const One: IBookCollection);
var Profile, OrphanID, LiveID, LegacyID, StandaloneID: string; Store: TReaderAnnotations;
  MissingBook, LiveBook, LegacyBook, StandaloneBook, Found: TBookRecord; Notes: TArray<TReaderAnnotation>;
  Review: TArray<TReaderNoteCleanupEntry>;
  ExtraLegacyIDs: array[1..2] of string;
  Unchecked: Integer; Ini: TMemIniFile; Ran: Boolean;
  function AddNote(const Book: TBookRecord; Bind: Boolean): string;
  var Note: TReaderAnnotation;
  begin
    Note:=Default(TReaderAnnotation);
    Note.BookID:=ReaderNoteIdentity(ReaderHistoryName(Book,''));
    Note.BookTitle:=Book.Title; Note.Text:='Проверка заметок';
    if Bind then RegisterReaderNoteBook(Profile,Book,'');
    Result:=Store.Put(Note);
  end;
begin
  RequireIsolatedRegression;
  Profile:=ResolveReaderSettingsFile(Settings.DataDir);
  One.GetBookRecord(CreateBookKey(AddBook(One,'Removed note book','Test','ru','','0.1'),One.CollectionID),MissingBook,True);
  One.GetBookRecord(CreateBookKey(AddBook(One,'Available note book','Test','ru','','0.1'),One.CollectionID),LiveBook,True);
  Store:=TReaderAnnotations.Create(Profile);
  try
    OrphanID:=AddNote(MissingBook,True); LiveID:=AddNote(LiveBook,True);
    LegacyBook:=LiveBook; LegacyBook.Title:='Legacy note book'; LegacyBook.LibID:=LegacyBook.Title;
    LegacyBook.FileName:=LegacyBook.Title; LegacyID:=AddNote(LegacyBook,False);
    StandaloneBook:=LegacyBook; StandaloneBook.Title:='Standalone old note'; StandaloneBook.LibID:=StandaloneBook.Title;
    StandaloneBook.FileName:=StandaloneBook.Title; StandaloneID:=AddNote(StandaloneBook,False);
    for var I:=Low(ExtraLegacyIDs) to High(ExtraLegacyIDs) do
    begin
      var Extra:=LegacyBook; Extra.Title:='Extra legacy note '+IntToStr(I);
      Extra.LibID:=Extra.Title; Extra.FileName:=Extra.Title; ExtraLegacyIDs[I]:=AddNote(Extra,False);
    end;
    Notes:=Store.Items;
  finally Store.Free; end;
  var BookID:=ReaderNoteIdentity(ReaderHistoryName(LiveBook,''));
  Ini:=TMemIniFile.Create(Profile,TEncoding.UTF8);
  try
    var Section:='Book.'+ReaderNoteIdentity(ReaderHistoryName(LegacyBook,''));
    Ini.WriteString(Section,'Title',LegacyBook.Title); Ini.WriteInteger(Section,'Position',24);
    Ini.WriteInteger(Section,'Zoom',100);
    Section:='Book.'+ReaderNoteIdentity(ReaderHistoryName(StandaloneBook,''));
    Ini.WriteString(Section,'StandaloneFile',Settings.AppPath+'standalone.fb2');
    Ini.WriteInteger('Bookmarks.'+BookID,'Count',1); Ini.WriteInteger('Bookmarks.'+BookID,'Position0',10); Ini.UpdateFile;
  finally Ini.Free; end;
  One.DeleteBook(MissingBook.BookKey);
  Review:=ReviewMissingCatalogueNotes(SystemDB,Profile,Notes,Unchecked);
  Require((Length(Review)=4) and (Review[0].Note.ID=OrphanID) and Review[0].ConfirmedMissing and
    (Review[1].Note.ID=LegacyID) and not Review[1].ConfirmedMissing and (Unchecked=1),
    'Expected a confirmed catalogue orphan, a legacy orphan to review and a protected standalone note');
  var Live:=Default(TReaderAnnotation);
  for var Note in Notes do if Note.ID=LiveID then Live:=Note;
  Require(FindReaderNoteBook(SystemDB,Profile,Live,One.CollectionID,Found) and
    Found.BookKey.IsSameAs(LiveBook.BookKey),'The remaining catalogue book could not be resolved');
  Ran:=False; SetMHLTheme(True);
  TThread.ForceQueue(nil,procedure
    begin
      var Dialog: TForm:=nil;
      for var I:=0 to Screen.FormCount-1 do
        if Screen.Forms[I].Visible and (Screen.Forms[I] is TReaderSavedDialog) then
        begin Dialog:=Screen.Forms[I]; Break; end;
      Require(Assigned(Dialog),'The catalog notes action did not open its dialog');
      try
        var Manager:=TReaderSavedDialog(Dialog);
        var List:=TListView(Manager.FindComponent('NotesList'));
        var Status:=TLabel(Manager.FindComponent('NotesResultStatus'));
        var Cleanup:=TButton(Manager.FindComponent('NotesDeleteMissing'));
        for var Row:=0 to List.Items.Count-1 do
          if List.Items[Row].SubItems[2]=LegacyBook.Title then
          begin List.Items[Row].Selected:=True; List.Items[Row].Focused:=True; Break; end;
        List.OnDblClick(List);
        Require((Manager.ModalResult=mrNone) and Manager.Visible and (List.Items.Count=7) and
          string(Status.Caption).Contains('Книга этой записи не найдена'),'Double-click closed notes or hid the missing-book message');
        ConfirmCatalogueNotesCleanup(False,False,1,3,True); Cleanup.Click;
        Require(List.Items.Count=7,'Cancelling bulk cleanup deleted an entry');
        ConfirmCatalogueNotesCleanup(True,False,1,3); Cleanup.Click;
        Require(List.Items.Count=6,'An unchecked legacy note was deleted with the confirmed orphan');
        ConfirmCatalogueNotesCleanup(True,True,0,3); Cleanup.Click;
        Require(List.Items.Count=5,'Review did not delete the manually selected legacy note');
        ConfirmCatalogueNotesCleanup(True,False,0,2,True); Cleanup.Click;
        Require((Manager.ModalResult=mrNone) and (List.Items.Count=3) and string(Status.Caption).Contains('Удалено заметок: 2'),
          'Bulk cleanup did not delete exactly the unchecked notes in the review');
        Ran:=True;
      finally Dialog.ModalResult:=mrCancel; end;
    end,150);
  try TAction(frmMain.FindComponent('acAllReaderNotes')).Execute;
  finally SetMHLTheme(False); end;
  Require(Ran,'The actual catalogue notes dialog was not exercised');
  Store:=TReaderAnnotations.Create(Profile);
  try
    Require(not Store.Find(OrphanID,Live) and not Store.Find(LegacyID,Live) and
      Store.Find(LiveID,Live) and Store.Find(StandaloneID,Live),'Cleanup changed an unrelated note');
    for var ID in ExtraLegacyIDs do Require(not Store.Find(ID,Live),'Bulk cleanup left a listed note behind');
  finally Store.Free; end;
  Ini:=TMemIniFile.Create(Profile,TEncoding.UTF8);
  try Require(Ini.ReadInteger('Bookmarks.'+BookID,'Count',0)=1,'Cleanup deleted a bookmark');
  finally Ini.Free; end;
  Writeln('PASS catalogue notes double-click, themed review, explicit deletion, bulk confirmation and bookmark protection');
end;

procedure TestFeedback20(const One, Two: IBookCollection; OneID, TwoID: Integer);
var A,B,C,Remapped: Integer; Book,Original,Found: TBookRecord;
  Criteria: TBookSearchCriteria; Iterator: IBookIterator;
  Profile,Zone,JSONHash: string; Store,Stale: TReaderAnnotations;
  Note,Other,Requested: TReaderAnnotation; Ini: TMemIniFile; DB: TSQLiteDatabase;
  IDs: TArray<Integer>; Before: TBytes; Stamp: TDateTime; Rejected,Opened: Boolean; OpenProbe: TFeedback20NoteOpenProbe; StartOpen: UInt64;
  function SearchCount: Integer;
  begin Iterator:=One.Search(Criteria,False); Result:=Iterator.RecordCount; end;
  procedure CheckIDs(Expected: Integer);
  begin
    IDs:=ReaderNoteBookIDs(SystemDB,Profile,OneID);
    Require((Length(IDs)=1) and (IDs[0]=Expected),'Notes filter chose the wrong catalog identity');
  end;
begin
  RequireIsolatedRegression;
  A:=AddBook(One,'Metadata twenty A','Metadata author','ru','','0.1');
  B:=AddBook(One,'Metadata twenty B','Metadata author','ru','','0.1');
  One.GetBookRecord(CreateBookKey(A,OneID),Book,True);
  Book.Translators:='Ёлкин Émile'; Book.City:='Санкт-Петербург'; Book.PubYear:=2015;
  Book.ISBN:='978-5-00000-001-X'; One.UpdateBook(Book); Original:=Book;
  One.GetBookRecord(CreateBookKey(B,OneID),Book,True);
  Book.Translators:='Другой переводчик'; Book.City:='Москва'; Book.PubYear:=1990;
  Book.ISBN:='9785000000028'; One.UpdateBook(Book);
  Criteria:=Default(TBookSearchCriteria); Criteria.DateIdx:=-1; Criteria.CollapseMultiSeriesResults:=True;
  Criteria.Translators:='="елКИН éMILE"'; Require(SearchCount=1,'Unicode translator exact search failed');
  Criteria.City:='="санкт-петербург"'; Criteria.PubYear:='>= 2010 AND <= 2020';
  Criteria.ISBN:='="978 5 00000 001 x"'; Require(SearchCount=1,'Combined publication metadata search failed');
  Require(Iterator.Next(Book) and (Book.BookKey.BookID=A),'Metadata search returned an unrelated book');
  Criteria.ISBN:='9785000000028'; Require(SearchCount=0,'Metadata predicates were ORed across fields');
  Criteria:=Default(TBookSearchCriteria); Criteria.DateIdx:=-1; Criteria.ISBN:='="978-5-00000-002-8"';
  Require(SearchCount=1,'Formatted ISBN did not match unformatted catalog ISBN');
  Criteria.ISBN:='="978-5-00000-001-X" OR ="978-5-00000-002-8"';
  Require(SearchCount=2,'Normalized ISBN broke advanced OR operator spacing');
  Criteria.ISBN:='123'' OR 1=1 --'; Require(SearchCount=0,'ISBN query escaped into SQL');
  Writeln('PASS feedback20 metadata predicates Unicode, year range, normalized ISBN and intersections');

  ShowPage(PAGE_SEARCH); frmMain.DoClearFilter(False);
  var QueryMode:=frmMain.FindComponent('SearchQueryModeControl') as TSearchQueryModeControl;
  Require(Assigned(QueryMode) and (QueryMode.Mode=sqmText),'Fresh metadata search did not reset to ordinary text mode');
  QueryMode.Mode:=sqmExpression;
  TMHLButtonedEdit(frmMain.FindComponent('edFTranslators')).Text:='="елкин Émile"';
  TMHLButtonedEdit(frmMain.FindComponent('edFCity')).Text:='="Санкт-Петербург"';
  TMHLButtonedEdit(frmMain.FindComponent('edFPubYear')).Text:='>=2010 AND <=2020';
  TMHLButtonedEdit(frmMain.FindComponent('edFISBN')).Text:='="978500000001X"';
  frmMain.cbPresetName.Text:='Сведения 20'; frmMain.SaveSearchPreset(nil);
  var ReopenedPreset:=TSearchPresets.Create;
  try
    ReopenedPreset.Load(Settings.SystemFileName[sfPresets]);
    Require(ReopenedPreset.GetPreset('Сведения 20').QueryMode=sqmExpression,
      'Metadata preset lost its explicit query mode after compressed XML reopen');
  finally ReopenedPreset.Free; end;
  frmMain.DoClearFilter(False); Require(QueryMode.Mode=sqmText,'Metadata Clear retained expression mode');
  frmMain.cbPresetName.Text:='Сведения 20'; frmMain.cbPresetNameSelect(nil);
  Require(QueryMode.Mode=sqmExpression,'Metadata preset selection did not restore expression mode');
  Require(TMHLButtonedEdit(frmMain.FindComponent('edFCity')).Text='="Санкт-Петербург"','City preset lost its explicit expression');
  Require(TMHLButtonedEdit(frmMain.FindComponent('edFISBN')).Text='="978500000001X"','ISBN preset lost its explicit expression');
  frmMain.DoApplyFilter(nil); ExpectTitles(frmMain.tvBooksSR,['Metadata twenty A']);
  Require(Assigned(frmMain.FindComponent('cbSearchWithNotes')),'Books with notes checkbox missing');
  Writeln('PASS feedback20 actual search fields and presets apply the complete metadata expression');

  Profile:=ResolveReaderSettingsFile(Settings.DataDir);
  Note:=Default(TReaderAnnotation); Note.BookID:=ReaderNoteIdentity(ReaderHistoryName(Original,''));
  Note.BookTitle:=Original.Title; Note.Text:='Первая мысль ё'; Note.Position:=17;
  Note.Created:='2026-10-15T05:18:02.888Z';
  Store:=TReaderAnnotations.Create(Profile);
  try Note.ID:=Store.Put(Note); finally Store.Free; end;
  // A legacy note is still resolved by title AND stable reader identity.
  Require(FindReaderNoteBook(SystemDB,Profile,Note,TwoID,Found) and
    Found.BookKey.IsSameAs(Original.BookKey),'Legacy note cannot resolve its actual book');
  CheckIDs(A); RegisterReaderNoteBook(Profile,Original,'');
  C:=AddBook(Two,Original.Title,'Unrelated author','ru','','0.1');
  Two.GetBookRecord(CreateBookKey(C,TwoID),Book,True); Book.LibID:='UNRELATED_NOTE_BOOK'; Two.UpdateBook(Book);
  Require(FindReaderNoteBook(SystemDB,Profile,Note,TwoID,Found) and
    Found.BookKey.IsSameAs(Original.BookKey),'Matching title selected a different collection book');
  // The saved positive ID is reused; the original title also changes.
  Remapped:=AddBook(One,'Renamed metadata twenty A','Metadata author','ru','','0.1');
  One.GetBookRecord(CreateBookKey(Remapped,OneID),Book,True);
  Book.LibID:=Original.LibID; Book.FileName:=Original.FileName; One.UpdateBook(Book);
  One.GetBookRecord(CreateBookKey(A,OneID),Book,True); Book.LibID:='REUSED_UNRELATED'; One.UpdateBook(Book);
  Require(FindReaderNoteBook(SystemDB,Profile,Note,OneID,Found) and
    (Found.BookKey.BookID=Remapped),'Reimported note opened a reused ID'); CheckIDs(Remapped);
  Criteria:=Default(TBookSearchCriteria); Criteria.DateIdx:=-1; Criteria.NotesOnly:=True; Criteria.NoteBookIDs:=IDs;
  Require(SearchCount=1,'Books with notes SQL filter returned wrong count');
  Criteria.NoteBookIDs:=nil; Require(SearchCount=0,'Empty notes filter returned the whole library');
  Writeln('PASS feedback20 note identities survive legacy lookup, same titles, reimport, rename and reused IDs');

  Other:=Note; Other.ID:=''; Other.BookID:='other-note-book'; Other.BookTitle:='Другая книга'; Other.Text:='Другая мысль';
  Store:=TReaderAnnotations.Create(Profile);
  try Other.ID:=Store.Put(Other); finally Store.Free; end;
  JSONHash:=THashSHA2.GetHashStringFromFile(TPath.Combine(ExtractFilePath(Profile),'reader-notes.json'));
  TThread.ForceQueue(nil,procedure
    var Manager: TForm; Books: TComboBox; List: TListView;
    begin
      Manager:=Screen.ActiveForm; Books:=TComboBox(Manager.FindComponent('NotesBooks'));
      List:=TListView(Manager.FindComponent('NotesList'));
      Require(Assigned(Books) and (Books.Items.Count=3) and (Books.ItemIndex=0),'Global manager did not list all note books');
      Require((List.Items.Count=2) and (List.Columns.Count=5),'Global manager does not show two books and dates');
      Require(TMenuItem(Manager.FindComponent('ExportAllNotes')).Caption.StartsWith('Экспорт закладок и заметок всех книг'),
        'All-books export scope is ambiguous');
      Require(List.Items[0].SubItems[3].Contains('(UTC'),'Note list omits local timezone');
      List.Items[0].Selected:=True; List.Items[0].Focused:=True;
      for var Component in Manager do
        if (Component is TButton) and (TButton(Component).Caption='Открыть книгу') then
          TButton(Component).OnClick(Component);
    end);
  Opened:=BrowseReaderNotes(frmMain,Profile,Requested);
  Require(Opened and (Requested.ID=Note.ID) and (Requested.Position=17),'Global manager lost requested note/book position');
  Require(THashSHA2.GetHashStringFromFile(TPath.Combine(ExtractFilePath(Profile),'reader-notes.json'))=JSONHash,'Viewing notes rewrote stored notes');
  Writeln('PASS feedback20 global notes manager lists books and local dates and opens the selected exact note');
  One.GetBookRecord(CreateBookKey(Remapped,OneID),Found,True);
  var SourcePath:=Found.GetBookFileName;
  Require(TPath.GetFullPath(SourcePath).StartsWith(TPath.GetFullPath(Settings.AppPath),True),'Integrated note fixture outside isolated runtime');
  ForceDirectories(ExtractFilePath(SourcePath));
  TFile.WriteAllText(SourcePath,'<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description><title-info><book-title>Exact note</book-title></title-info></description><body><section><p>Exact note book body '+StringOfChar('x',30000)+'</p></section></body></FictionBook>',TEncoding.UTF8);
  ShowPage(PAGE_FAVORITES);
  OpenProbe:=TFeedback20NoteOpenProbe.Create; OpenProbe.Timer:=TTimer.Create(nil);
  OpenProbe.Timer.Interval:=10; OpenProbe.Timer.OnTimer:=OpenProbe.Tick;
  try
    TAction(frmMain.FindComponent('acAllReaderNotes')).Execute;
    StartOpen:=GetTickCount64;
    while not OpenProbe.Done and (GetTickCount64-StartOpen<15000) do
    begin Application.ProcessMessages; CheckSynchronize(5); end;
    Require(OpenProbe.Done,'Global notes Main action did not open its resolved reader');
    Application.ProcessMessages;
    One.GetBookRecord(CreateBookKey(Remapped,OneID),Found,False);
    Require(Found.Progress>0,'Opening a note while Groups is active incorrectly required an unrelated saved group row');
  finally OpenProbe.Timer.Free; OpenProbe.Free; ShowPage(PAGE_SEARCH); end;
  Writeln('PASS feedback20 actual Main note command opens exact book and position and saves catalog progress independently of active Groups');


  Zone:=ReaderAnnotationLocalTime(Note.Created); Require(TryISO8601ToDate(Note.Created,Stamp,True),'Bad timestamp fixture');
  Require(Zone.StartsWith(FormatDateTime('dd.mm.yyyy hh:nn',TTimeZone.Local.ToLocalTime(Stamp))) and
    Zone.Contains('(UTC') and not Zone.Contains('T05:18'),'Local note time/zone formatting failed');
  if SameText(TTimeZone.Local.ID,'Russian Standard Time') then
    Require(Zone='15.10.2026 08:18 · Москва (UTC+03:00)','Moscow note timestamp is not readable');
  Require(ReaderAnnotationLocalTime('legacy unknown')='legacy unknown','Unknown old timestamp was destroyed');
  Store:=TReaderAnnotations.Create(Profile); Stale:=TReaderAnnotations.Create(Profile);
  try
    for var HTML in [False,True] do
    begin
      var Exported:=ReaderAnnotationsText(Store.Items,HTML);
      Require(Exported.Contains(Zone) and not Exported.Contains(Note.Created),'Export exposed raw UTC instead of user zone');
    end;
    Store.RemoveAll(Note.BookID); Require((Length(Store.Items)=1) and (Store.Items[0].ID=Other.ID),
      'Delete selected book erased a different book');
    Rejected:=False; try Stale.RemoveAll; except on E: Exception do Rejected:=True; end;
    Require(Rejected and (Length(Stale.Items)=2),'Stale bulk delete was accepted or lost its in-memory recovery state');
    Store.RemoveAll; Require(Length(Store.Items)=0,'Delete all notes left notes behind');
  finally Stale.Free; Store.Free; end;
  Store:=TReaderAnnotations.Create(Profile); try Require(Length(Store.Items)=0,'Bulk deletion did not persist'); finally Store.Free; end;
  Writeln('PASS feedback20 local export timestamps, scoped/all deletion, stale-writer rejection and atomic reopen');
  TestCatalogueDescription(One,OneID);
end;

procedure TestCatalogueDescription(const One: IBookCollection; OneID: Integer);
var Found: TBookRecord;
begin
  RequireIsolatedRegression;
  var AnnotationID:=AddBook(One,'catalog-only-annotation-missing','Описание','ru','Проверка описания','prose_contemporary');
  var DescriptionKey:=CreateBookKey(AnnotationID,OneID);
  One.GetBookRecord(DescriptionKey,Found,True);
  Found.KeyWords:='Личные ключевые слова ё';
  if ParamStr(1)='catalogue-description' then Found.LibID:='flibusta:895621';
  One.UpdateBook(Found);
  One.SetAnnotation(DescriptionKey,'Каталожное описание — ё, ї, ў. Исходный файл недоступен.');
  One.SetReview(DescriptionKey,'Прежний отзыв');
  var WasInfo:=Settings.ShowInfoPanel; var WasCover:=Settings.ShowBookCover;
  var WasAnnotation:=Settings.ShowBookAnnotation; var WasPriority:=Settings.Fb2InfoPriority;
  var PanelAnnotation:=frmMain.ipnlSearch.ShowAnnotation;
  var PanelPriority:=frmMain.ipnlSearch.InfoPriority;
  try
    Settings.ShowInfoPanel:=True; Settings.ShowBookCover:=False;
    Settings.ShowBookAnnotation:=True; Settings.Fb2InfoPriority:=False;
    frmMain.ipnlSearch.ShowAnnotation:=True;
    frmMain.ipnlSearch.InfoPriority:=False;
    ShowPage(PAGE_SEARCH);
    var Key:=CreateBookKey(AnnotationID,OneID);
    frmMain.FillBooksTree(frmMain.tvBooksSR,nil,One.GetBookIterator(bmAll,False),False,False,@Key);
    var Row:=PBookRecord(frmMain.tvBooksSR.GetNodeData(frmMain.tvBooksSR.GetFirstSelected));
    Require(Assigned(Row),'Catalog annotation test lost selected book');
    Row.Annotation:=''; // A lean list row must resolve its catalog description in the worker.
    frmMain.tvBooksTreeChange(frmMain.tvBooksSR,frmMain.tvBooksSR.GetFirstSelected);
    var Deadline:=GetTickCount64+5000;
    while not Feedback20HasAnnotation(frmMain.ipnlSearch,'Каталожное описание — ё, ї, ў.') and (GetTickCount64<Deadline) do
    begin Application.ProcessMessages; CheckSynchronize(5); end;
    Require(Feedback20HasAnnotation(frmMain.ipnlSearch,'Каталожное описание — ё, ї, ў.'),
      'Actual information card did not show catalog annotation without an available source file');
    One.GetBookRecord(Key,Found,True);
    Require(Found.Annotation='Каталожное описание — ё, ї, ў. Исходный файл недоступен.',
      'Read-only card preview changed stored annotation');
    Writeln('PASS feedback20 actual information card shows catalog annotation from a lean row without source files or writes');
    Row.KeyWords:='';
    frmMain.tvBooksSR.FocusedNode:=frmMain.tvBooksSR.GetFirstSelected;
    var Probe:=TDescriptionDialogProbe.Create;
    try
      Probe.Collection:=One; Probe.Book:=Found;
      Probe.ExpectEditor:=ParamStr(1)='catalogue-description';
      Probe.Timer:=TTimer.Create(nil);
      Probe.Timer.Interval:=20; Probe.Timer.OnTimer:=Probe.Tick;
      Probe.Timer.Enabled:=True;
      if Probe.ExpectEditor then frmMain.acEditBook.Execute
      else frmMain.ipnlSearch.DetailsButton.Click;
      Require(Probe.Done,'The catalogue details did not open or could not be inspected. '+Probe.Failure);
    finally
      Probe.Timer.Free;
      Probe.Free;
    end;
    One.GetBookRecord(Key,Found,True);
    Require((Found.Annotation.Trim='Моё новое описание — ё 😀') and
      (Found.Review='Другой отзыв, сохранённый параллельно') and
      (Found.KeyWords='Личные ключевые слова ё'),'Editing a description changed other catalogue fields');
    Deadline:=GetTickCount64+5000;
    while not Feedback20HasAnnotation(frmMain.ipnlSearch,'Моё новое описание') and (GetTickCount64<Deadline) do
    begin Application.ProcessMessages; CheckSynchronize(5); end;
    Require(Feedback20HasAnnotation(frmMain.ipnlSearch,'Моё новое описание'),
      'The description did not refresh in the lower card');
    Writeln('PASS catalogue description and keywords in actual details and refreshed lower card');
  finally
    Settings.ShowInfoPanel:=WasInfo; Settings.ShowBookCover:=WasCover;
    Settings.ShowBookAnnotation:=WasAnnotation; Settings.Fb2InfoPriority:=WasPriority;
    frmMain.ipnlSearch.ShowAnnotation:=PanelAnnotation;
    frmMain.ipnlSearch.InfoPriority:=PanelPriority;
  end;

  var FileBook:=Default(TBookRecord);
  FileBook.CollectionRoot:=Settings.AppPath;
  FileBook.FileName:='description-source'; FileBook.FileExt:='.epub';
  var FilePath:=FileBook.GetBookFileName;
  var Zip:=TZipFile.Create;
  try
    Zip.Open(FilePath,zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes(
      '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles>'+
      '<rootfile full-path="book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>'),
      'META-INF/container.xml');
    Zip.Add(TEncoding.UTF8.GetBytes(
      '<package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'+
      '<dc:title>Проверка</dc:title><dc:description>Описание из EPUB — ё, ї.</dc:description></metadata></package>'),
      'book.opf');
  finally Zip.Free; end;
  var SourceHash:=UpdateSHA256(FilePath);
  var Details:=TfrmBookDetails.Create(nil);
  try
    Details.ConfigureDescription(FileBook,True,True);
    Details.Annotation:='Старый текст';
    Details.Review:='Сохранённый отзыв';
    Details.btnAnnotationFile.Click;
    var Deadline:=GetTickCount64+10000;
    while Assigned(Details.Downloading) and (GetTickCount64<Deadline) do
    begin Application.ProcessMessages; CheckSynchronize(5); end;
    Require(not Assigned(Details.Downloading),'File description worker did not finish');
    Require((Details.Annotation.Trim='Описание из EPUB — ё, ї.') and
      (Details.Review.Trim='Сохранённый отзыв') and Details.ReviewChanged and
      (UpdateSHA256(FilePath)=SourceHash),'Importing an embedded EPUB description changed its source or the review');
  finally Details.Free; end;
  Writeln('PASS explicit local EPUB description preserves source and review');
end;

procedure TestFB2DescriptionPriority(const One: IBookCollection; OneID: Integer);
const FileDescription = 'Аннотация внутри FB2 — ё.';
  CatalogDescription = 'Описание из каталога — ї.';
  ManualDescription = 'Моё новое описание — ё 😀';
var Book: TBookRecord; Key: TBookKey; Panel: TInfoPanel; Tree: TBookTree;
  Probe: TDescriptionDialogProbe; Row: PBookRecord; Path, SourceHash: string;
  Keywords: TLabel;
  WasInfo, WasCover, WasAnnotation, WasPriority, PanelAnnotation, PanelPriority: Boolean;

  procedure WaitForDescription(const Text: string);
  var Deadline: UInt64;
  begin
    Deadline:=GetTickCount64+5000;
    while not Feedback20HasAnnotation(Panel,Text) and (GetTickCount64<Deadline) do
    begin Application.ProcessMessages; CheckSynchronize(5); end;
    Require(Feedback20HasAnnotation(Panel,Text),'Lower FB2 card did not display '+Text);
  end;

  function FindKeywords(Control: TWinControl): TLabel;
  begin
    Result := Control.FindComponent('BookPreviewKeywords') as TLabel;
    if Assigned(Result) then Exit;
    for var I := 0 to Control.ControlCount - 1 do
      if Control.Controls[I] is TWinControl then
      begin
        Result := FindKeywords(TWinControl(Control.Controls[I]));
        if Assigned(Result) then Exit;
      end;
  end;

begin
  RequireIsolatedRegression;
  Key:=CreateBookKey(AddBook(One,'fb2-description-priority','Описание','ru','','0.1'),OneID);
  One.GetBookRecord(Key,Book,True);
  Book.KeyWords:='Проверка ключевых слов';
  One.UpdateBook(Book);
  Path:=Book.GetBookFileName;
  TFile.WriteAllText(Path,'<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">'+
    '<description><title-info><genre>prose_contemporary</genre><author><nickname>Автор</nickname></author>'+
    '<book-title>Название из файла</book-title><annotation><p>'+FileDescription+'</p></annotation><lang>ru</lang>'+
    '</title-info></description><body><section><p>Текст книги.</p></section></body></FictionBook>',TEncoding.UTF8);
  SourceHash:=UpdateSHA256(Path);
  Panel:=frmMain.ipnlSearch; Tree:=frmMain.tvBooksSR;
  WasInfo:=Settings.ShowInfoPanel; WasCover:=Settings.ShowBookCover;
  WasAnnotation:=Settings.ShowBookAnnotation; WasPriority:=Settings.Fb2InfoPriority;
  PanelAnnotation:=Panel.ShowAnnotation; PanelPriority:=Panel.InfoPriority;
  try
    frmMain.Show;
    Application.ProcessMessages;
    Settings.ShowInfoPanel:=True; Settings.ShowBookCover:=False;
    Settings.ShowBookAnnotation:=True; Settings.Fb2InfoPriority:=True;
    Panel.Visible:=True; Panel.ShowAnnotation:=True; Panel.InfoPriority:=True;
    ShowPage(PAGE_SEARCH);
    Application.ProcessMessages;
    Require(Panel.Showing,'Lower card must be shown to verify the keyword layout');
    frmMain.FillBooksTree(Tree,nil,One.GetBookIterator(bmAll,False),False,False,@Key);
    Tree.FocusedNode:=Tree.GetFirstSelected;
    Row:=PBookRecord(Tree.GetNodeData(Tree.FocusedNode));
    Require(Assigned(Row) and Row.BookKey.IsSameAs(Key),'FB2 preview selected the wrong book');
    frmMain.tvBooksTreeChange(Tree,Tree.FocusedNode);
    WaitForDescription(FileDescription);
    Keywords := FindKeywords(Panel);
    Require(Assigned(Keywords) and Keywords.Visible and
      (Keywords.Caption = 'Ключевые слова: Проверка ключевых слов'),
      'Lower FB2 card did not show its catalogue keywords');
    for var I := 0 to Keywords.Parent.ControlCount - 1 do
      if (Keywords.Parent.Controls[I] is TMemo) and Keywords.Parent.Controls[I].Visible then
        Require(Keywords.Top >= Keywords.Parent.Controls[I].BoundsRect.Bottom,
          'Catalogue keywords overlap the lower card description');

    One.SetAnnotation(Key,CatalogDescription);
    Row.Annotation:='';
    frmMain.tvBooksTreeChange(Tree,Tree.FocusedNode);
    WaitForDescription(CatalogDescription);
    One.GetBookRecord(Key,Book,True);
    Probe:=TDescriptionDialogProbe.Create;
    try
      Probe.Collection:=One; Probe.Book:=Book; Probe.HasSource:=True;
      Probe.Timer:=TTimer.Create(nil); Probe.Timer.Interval:=20; Probe.Timer.OnTimer:=Probe.Tick;
      Probe.Timer.Enabled:=True;
      Panel.DetailsButton.Click;
      Require(Probe.Done,'Could not edit the FB2 description. '+Probe.Failure);
    finally Probe.Timer.Free; Probe.Free; end;
    WaitForDescription(ManualDescription);
    One.GetBookRecord(Key,Book,True);
    Require((Book.Annotation.Trim=ManualDescription) and (UpdateSHA256(Path)=SourceHash),
      'Manual FB2 description was not saved independently of the file');

    Book.KeyWords := 'Новые & сохранённые слова';
    One.UpdateBook(Book);
    frmMain.FillBooksTree(Tree,nil,One.GetBookIterator(bmAll,False),False,False,@Key);
    frmMain.tvBooksTreeChange(Tree,Tree.GetFirstSelected);
    Require(Keywords.Visible and (Keywords.Caption = 'Ключевые слова: Новые & сохранённые слова'),
      'Lower card kept old keywords after the catalogue was refreshed');
    Key := CreateBookKey(AddBook(One,'fb2-without-keywords','Описание','ru','','0.1'),OneID);
    frmMain.FillBooksTree(Tree,nil,One.GetBookIterator(bmAll,False),False,False,@Key);
    frmMain.tvBooksTreeChange(Tree,Tree.GetFirstSelected);
    Require(not Keywords.Visible, 'Keywords from the previous selection remained in the lower card');
    Writeln('PASS lower card shows catalogue keywords below description, refreshes edits and hides empty values');
  finally
    Settings.ShowInfoPanel:=WasInfo; Settings.ShowBookCover:=WasCover;
    Settings.ShowBookAnnotation:=WasAnnotation; Settings.Fb2InfoPriority:=WasPriority;
    Panel.ShowAnnotation:=PanelAnnotation; Panel.InfoPriority:=PanelPriority;
  end;
  Writeln('PASS lower FB2 card keeps file catalog and manually edited descriptions with metadata enabled');
end;
