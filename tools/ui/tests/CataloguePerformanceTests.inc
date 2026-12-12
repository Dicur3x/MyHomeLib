// The wrapper stages an owned copy. Never register the user's original here.
type
  TFirstPaintProbe = class
    Tree: TCustomVirtualStringTree;
    Selector: Boolean;
    Previous: TWndMethod;
    Started, Elapsed, PaintMS: UInt64;
    Rows, Paints, WithRow, WithSelection: Cardinal;
    MoveDown: Boolean;
    procedure Watch(var Msg: TMessage);
  end;

procedure TFirstPaintProbe.Watch(var Msg: TMessage);
var Node: PVirtualNode; Book: PBookRecord;
begin
  if Msg.Msg <> WM_PAINT then
  begin Previous(Msg); Exit; end;
  var Before := GetTickCount64;
  Previous(Msg);
  Inc(PaintMS, GetTickCount64 - Before);
  Inc(Paints);
  if (Rows <> 0) or not Tree.Showing then Exit;
  Node := Tree.GetFirstVisible;
  if Node = nil then Exit;
  Inc(WithRow);
  if Selector then
  begin
    Rows := Tree.TotalCount;
    Elapsed := GetTickCount64 - Started;
    Exit;
  end;
  if not Tree.Selected[Node] then Exit;
  Inc(WithSelection);
  Book := Tree.GetNodeData(Node);
  if (Book = nil) or (Book^.NodeType <> ntBookInfo) or (Book^.BookKey.BookID <= 0) then Exit;
  Rows := Tree.TotalCount;
  Elapsed := GetTickCount64 - Started;
  if MoveDown then PostMessage(Tree.Handle, WM_KEYDOWN, VK_DOWN, 0);
end;

procedure BenchmarkActualCatalogue;
type
  TLoadSample = record
    Idle, Total, MainCPU, ReadBytes, Reads: UInt64;
  end;
var
  FileName: string;
  CID, Expected, Seen, Kind, Trial, Trials: Integer;
  Started, Elapsed, PhaseStarted: UInt64;
  CPUStarted, CPUElapsed: UInt64;
  DB: TSQLiteDatabase;
  Collection: IBookCollection;
  Filter: TFilterValue;
  Factory: TFunc<IBookIterator>;
  Node: PVirtualNode;
  ProfileOnly, StartupOnly, InterfaceOnly, SampleOnly, RecordTransfer: Boolean;
  Soak, Mixed, Fingerprint: Boolean;
  Digest: THashSHA2;
  LoadStart, LoadEnd: TLoadSample;
  SoakMinutes: Integer;
  RoundIndex, BaseGDI, BaseUser: Integer;
  SoakStart: UInt64;
  BaseBytes: Int64;

  // Hash values in display order, never managed-record pointers or padding.
  // Leave this work outside the list timer and out of ordinary soak tests.
  procedure HashBook(const B: TBookRecord);
    procedure TextValue(const S: string);
    begin
      var Bytes := Length(S) * SizeOf(Char);
      Digest.Update(Bytes, SizeOf(Bytes));
      if Bytes > 0 then Digest.Update(S[1], Bytes);
    end;
    procedure Number(Value: Int64);
    begin Digest.Update(Value, SizeOf(Value)); end;
    procedure Genre(const G: TGenreData);
    begin
      Require((G.Origin = goCatalog) and (G.BookCount = 0) and not G.HasSubgenres,
        'A cached genre contains uninitialized fields');
      TextValue(G.GenreCode); TextValue(G.ParentCode); TextValue(G.FB2GenreCode);
      TextValue(G.GenreAlias); Number(Ord(G.HasSubgenres)); Number(Ord(G.Origin)); Number(G.BookCount);
    end;
  begin
    Number(B.BookKey.BookID); Number(B.ListOrder);
    TextValue(B.Title); TextValue(B.Series); Number(B.SeriesID); Number(B.SeqNumber);
    TextValue(B.FileName); TextValue(B.FileExt); TextValue(B.Folder); TextValue(B.LibID);
    TextValue(B.CollectionName); TextValue(B.Lang); Number(B.Size); Number(B.InsideNo);
    Number(B.Rate); Number(B.Progress); Number(B.LibRate);
    Digest.Update(B.BookProps, SizeOf(B.BookProps)); Digest.Update(B.Date, SizeOf(B.Date));
    TextValue(B.KeyWords); TextValue(B.Publisher); TextValue(B.City); TextValue(B.ISBN);
    TextValue(B.Translators); Number(B.PubYear); Number(B.PublisherSeqNumber);
    Number(Length(B.Authors));
    for var A in B.Authors do
    begin
      Number(A.AuthorID); TextValue(A.LastName); TextValue(A.FirstName); TextValue(A.MiddleName);
    end;
    Genre(B.RootGenre); Number(Length(B.Genres));
    for var G in B.Genres do Genre(G);
    Number(Ord(B.PublisherSeriesKnown)); Number(Length(B.PublisherSeries));
    for var P in B.PublisherSeries do
    begin
      Number(P.SeriesID); TextValue(P.SeriesTitle); Number(P.SeqNumber); Number(Ord(P.IsPrimary));
    end;
  end;
  function Ticks(const Value: TFileTime): UInt64;
  begin
    Result := (UInt64(Value.dwHighDateTime) shl 32) + Value.dwLowDateTime;
  end;
  // Sample outside the timer. Process I/O is logical, including cached reads.
  // Main-thread time excludes work done concurrently by other threads.
  procedure SampleLoad(out Sample: TLoadSample);
  var Idle, Kernel, User, Created, Exited: TFileTime;
      IO: TIOCounters;
  begin
    Win32Check(GetSystemTimes(Idle,Kernel,User));
    Sample.Idle:=Ticks(Idle);
    Sample.Total:=Ticks(Kernel)+Ticks(User);
    Win32Check(GetThreadTimes(GetCurrentThread,Created,Exited,Kernel,User));
    Sample.MainCPU:=Ticks(Kernel)+Ticks(User);
    Win32Check(GetProcessIoCounters(GetCurrentProcess,IO));
    Sample.ReadBytes:=IO.ReadTransferCount;
    Sample.Reads:=IO.ReadOperationCount;
  end;
  procedure ReportLoad;
  var Busy: Integer; Total, Idle: UInt64; AppPct: Double;
  begin
    // Very short queries can fit between two Windows sampling ticks.
    Busy:=-1;
    AppPct:=-1;
    if (LoadEnd.Total>LoadStart.Total) and (LoadEnd.Idle>=LoadStart.Idle) then
    begin
      Total:=LoadEnd.Total-LoadStart.Total;
      Idle:=LoadEnd.Idle-LoadStart.Idle;
      AppPct:=1000000.0*CPUElapsed/Total;
      if Idle<=Total then Busy:=Round(100.0*(Total-Idle)/Total);
    end;
    Writeln('LOAD round=',RoundIndex,' query=',Kind,' trial=',Trial,
      ' main_cpu_ms=',(LoadEnd.MainCPU-LoadStart.MainCPU) div 10000,
      ' process_cpu_pct=',AppPct:0:2,' system_busy_pct=',Busy,' reads=',LoadEnd.Reads-LoadStart.Reads,
      ' read_bytes=',LoadEnd.ReadBytes-LoadStart.ReadBytes,
      ' priority_class=',GetPriorityClass(GetCurrentProcess));
  end;
  function ProcessCPUMilliseconds: UInt64;
  var Created, Exited, Kernel, User: TFileTime;
  begin
    Win32Check(GetProcessTimes(GetCurrentProcess,Created,Exited,Kernel,User));
    Result := (Ticks(Kernel)+Ticks(User)) div 10000;
  end;
  procedure CheckAlphabet(Bar: TToolBar; const Alphabet: string);
  var Index: Integer; PreviousRight: Integer; Button: TToolButton;
  begin
    Require(Bar.ButtonCount=Length(Alphabet),'Streamed alphabet count differs from the shared constants');
    PreviousRight:=0;
    for Index:=0 to Length(Alphabet)-1 do
    begin
      Button:=Bar.Buttons[Index];
      Require((Button.Caption=Alphabet[Index+1]) and Assigned(Button.OnClick) and
        (Button.ImageIndex=-1),'Streamed alphabet lost a letter or its action');
      Require((Button.Left>=PreviousRight) and (Button.Width>0) and
        (Button.Top+Button.Height<=Bar.ClientHeight),Format('Streamed alphabet geometry %s[%d]: left=%d previous=%d width=%d top=%d height=%d client=%d ppi=%d', [Bar.Name,Index,Button.Left,PreviousRight,Button.Width,Button.Top,Button.Height,Bar.ClientHeight,frmMain.CurrentPPI]));
      PreviousRight:=Button.Left+Button.Width;
    end;
  end;
  function VisibleAlphabet(Bar: TToolBar): string;
  begin
    Result := '';
    for var I:=0 to Bar.ButtonCount-1 do
      if Bar.Buttons[I].Visible then Result := Result + Bar.Buttons[I].Caption;
  end;
  procedure CheckCompactBar(Bar: TToolBar; const Expected: string);
  var PreviousRight: Integer;
  begin
    Require(Bar.Visible and (VisibleAlphabet(Bar)=Expected),'Compact letters: '+VisibleAlphabet(Bar));
    PreviousRight:=0;
    for var I:=0 to Bar.ButtonCount-1 do
    begin
      var B:=Bar.Buttons[I];
      if not B.Visible then Continue;
      Require((B.Left>=PreviousRight) and (B.Width>0) and (B.BoundsRect.Right<=Bar.Width) and
        (B.BoundsRect.Bottom<=Bar.ClientHeight) and Assigned(B.OnClick),
        Format('Compact letter %s geometry x=%d width=%d prev=%d right=%d height=%d/%d',
          [B.Caption,B.Left,B.Width,PreviousRight,Bar.Width,B.BoundsRect.Bottom,Bar.ClientHeight]));
      PreviousRight:=B.BoundsRect.Right;
    end;
  end;
  procedure ClickLetter(Bar: TToolBar; Index: Integer);
  begin Bar.Buttons[Index].OnClick(Bar.Buttons[Index]); end;
  procedure CheckSelector(Tree: TVirtualStringTree; const Relation, Key: string);
  var Probe: TFirstPaintProbe; Row: PVirtualNode; Author: PAuthorData; Series: PSeriesData;
    Counts: TDictionary<Integer, Integer>; ID, Books, N: Integer; Query: TSQLiteQuery;
  begin
    Probe := TFirstPaintProbe.Create;
    Probe.Tree := Tree;
    Probe.Selector := True;
    Probe.Previous := Tree.WindowProc;
    Tree.WindowProc := Probe.Watch;
    try
      frmMain.Update;
      Probe.Started := GetTickCount64;
      if Tree=frmMain.tvAuthors then ClickLetter(frmMain.tbarAuthorsEng, 0)
      else if Tree=frmMain.tvSeries then ClickLetter(frmMain.tbarSeriesEng, 0)
      else
      begin
        frmMain.pgControl.ActivePage := PublisherView.Tab;
        frmMain.pgControlChange(nil);
      end;
      Writeln('SELECTOR ', Relation, ' ms=', Probe.Elapsed, ' rows=', Probe.Rows,
        ' total_ms=', GetTickCount64-Probe.Started, ' total_rows=', Tree.TotalCount,
        ' paints=', Probe.Paints, ' paint_ms=', Probe.PaintMS,
        ' visible=', Ord(Tree.Showing),' sort=',Tree.Header.SortColumn);
      Flush(Output);
      Require((Probe.Rows>0) and (Probe.Rows<=128) and (Tree.TotalCount>Probe.Rows),
        'Selector did not show a partial batch: ' + Relation);
    finally
      Tree.WindowProc := Probe.Previous;
      Probe.Free;
    end;
    Counts := TDictionary<Integer, Integer>.Create;
    try
      Query := DB.NewQuery('SELECT l.' + Key + ', COUNT(*) FROM Books b CROSS JOIN ' +
        Relation + ' l ON b.BookID=l.BookID WHERE b.IsDeleted=0 GROUP BY l.' + Key);
      try
        Query.Open;
        while not Query.Eof do
        begin
          Counts.Add(Query.FieldAsInt(0), Query.FieldAsInt(1));
          Query.Next;
        end;
      finally Query.Free; end;
      Row := Tree.GetFirst;
      while Assigned(Row) do
      begin
        if Key='AuthorID' then
        begin
          Author := Tree.GetNodeData(Row);
          ID := Author^.AuthorID;
          Books := Author^.BookCount;
        end
        else
        begin
          Series := Tree.GetNodeData(Row);
          ID := Series^.SeriesID;
          Books := Series^.BookCount;
        end;
        Require(Counts.TryGetValue(ID, N) and (N=Books), 'Missing, repeated or miscounted selector row: '+Relation);
        Counts.Remove(ID);
        Row := Tree.GetNext(Row);
      end;
      Require(Counts.Count=0, 'Omitted selector rows: '+Relation);
      Writeln('PASS selector identities and counts ',Relation); Flush(Output);
    finally Counts.Free; end;
  end;
  procedure PrepareSearch(const Title: string);
  begin
    frmMain.DoClearFilter(False);
    frmMain.cbDeleted.Checked := True;
    frmMain.cbDeleted.OnClick(frmMain.cbDeleted);
    frmMain.cbCollapseMultiSeriesResults.Checked := True;
    frmMain.edFTitle.Text := Title;
  end;
  procedure CheckSurnameSearch;
  var Filters: TBookColumnFilters; Views: TBookViewSessions;
    Key: Word; ViewFile: string;

    function VisibleBooks: Integer;
    var Row: PVirtualNode;
    begin
      Result:=0; Row:=frmMain.tvBooksSR.GetFirst;
      while Assigned(Row) do
      begin
        if not frmMain.tvBooksSR.IsEffectivelyFiltered[Row] then Inc(Result);
        Row:=frmMain.tvBooksSR.GetNext(Row);
      end;
    end;

  begin
    Expected:=DB.QuerySingleInt('SELECT count(DISTINCT b.BookID) FROM Books b '+
      'JOIN Author_List l ON l.BookID=b.BookID JOIN Authors a ON a.AuthorID=l.AuthorID '+
      'WHERE instr(a.SearchName,?)>0 AND b.IsDeleted=0',['ПУШКИН']);
    Require(Expected>0,'Catalogue fixture has no Pushkin books');
    frmMain.acCatalogSearch.Execute;
    Require(frmMain.pgControl.ActivePage=frmMain.tsSearch,'Search toolbar did not activate search');
    Settings.TreeModes[PAGE_SEARCH]:=tmFlat;
    PrepareSearch('');
    frmMain.edFFullName.Text:='Пушкин';
    frmMain.btnApplyFilter.Click;
    Require(VisibleBooks=Expected,'Ordinary Cyrillic surname returned wrong results');
    frmMain.edFFullName.Text:='  пушкин  ';
    Key:=VK_RETURN; frmMain.edFFullName.OnKeyDown(frmMain.edFFullName,Key,[]);
    Require(VisibleBooks=Expected,'Enter did not apply the lowercase surname');
    Writeln('PASS catalogue surname applies button and Enter rows=',Expected); Flush(Output);

    Filters:=TBookColumnFilters.ForTree(frmMain.tvBooksSR);
    Filters.SetValue(COL_TITLE,'fixture retained filter with no matching titles');
    ViewFile:=Settings.AppPath+'surname-book-views.ini';
    Views:=TBookViewSessions.Create(ViewFile);
    try Views.Capture(CID,frmMain.tvBooksSR); Views.Save; finally Views.Free; end;
    Filters.Clear;
    Views:=TBookViewSessions.Create(ViewFile);
    try Views.Restore(CID,frmMain.tvBooksSR); finally Views.Free; end;
    frmMain.btnApplyFilter.Click;
    Require((Filters.Value(COL_TITLE)<>'') and (Filters.Total=Expected) and (VisibleBooks=0),
      'Retained column filter did not reproduce hidden surname results');
    Writeln('TRACE restored column filter hides surname matches'); Flush(Output);

    frmMain.btnClearFilterEdits.Click;
    frmMain.edFFullName.Text:='Пушкин';
    frmMain.btnApplyFilter.Click;
    Require((Filters.Count=0) and (VisibleBooks=Expected),
      'Clear left an old column filter hiding the surname results');
    Writeln('PASS catalogue surname Clear restores all matches after a saved filter'); Flush(Output);
  end;

  procedure CheckTreeMetrics(Tree: TCustomVirtualStringTree; HasHeader: Boolean);
  var Height: Integer;
  begin
    TVirtualStringTree(Tree).Canvas.Font.Assign(Tree.Font);
    Height := TVirtualStringTree(Tree).Canvas.TextHeight('Щ');
    Require(TVirtualStringTree(Tree).DefaultNodeHeight >= Height,
      Format('%s row=%d text=%d ppi=%d font=%d/%d', [Tree.Name,
        TVirtualStringTree(Tree).DefaultNodeHeight, Height, frmMain.CurrentPPI,
        Tree.Font.Size, Tree.Font.PixelsPerInch]));
    if HasHeader then
    begin
      TVirtualStringTree(Tree).Canvas.Font.Assign(Tree.Header.Font);
      Require(Tree.Header.Height >= TVirtualStringTree(Tree).Canvas.TextHeight('Щ'),
        Format('%s header=%d text=%d ppi=%d font=%d/%d header-font=%d/%d',
          [Tree.Name, Tree.Header.Height, TVirtualStringTree(Tree).Canvas.TextHeight('Щ'),
           frmMain.CurrentPPI, Tree.Font.Size, Tree.Font.PixelsPerInch,
           Tree.Header.Font.Size, Tree.Header.Font.PixelsPerInch]));
    end;
  end;
begin
  RecordTransfer:=ParamStr(2)='record-transfer';
  Soak:=ParamStr(2)='soak';
  SoakMinutes:=15;
  Mixed:=Soak and (ParamStr(4)='mixed');
  if Soak then
  begin
    if ParamStr(3)<>'' then SoakMinutes:=StrToInt(ParamStr(3));
    Require((SoakMinutes>=1) and (SoakMinutes<=1440),'Soak duration must be 1..1440 minutes');
    Require((ParamCount<=3) or ((ParamCount=4) and Mixed),'Unknown soak mode');
  end;
  Trials:=3;
  Fingerprint:=ParamStr(2)='fingerprint';
  if Soak or Fingerprint then Trials:=1;
  if RecordTransfer then
  begin
    {$IFNDEF MHL_SQL_PROFILE}
    raise Exception.Create('Record transfer comparison requires the GUI Performance build');
    {$ENDIF}
    Trials:=8;
  end;
  SampleOnly:=ParamStr(2)='sample';
  InterfaceOnly:=ParamStr(2).StartsWith('ui');
  StartupOnly:=ParamStr(2).StartsWith('startup') or InterfaceOnly;
  ProfileOnly:=(ParamStr(2)='profile') or StartupOnly or SampleOnly;
  if InterfaceOnly then
  begin
    Writeln('ACTUAL startup ui_fixture=1');
    SetDetailedDiagnosticLogging(True);
    CID := SystemDB.CreateCollection('Startup interface fixture',Settings.AppPath,
      'startup-ui.hlc2',CT_EXTERNAL_LOCAL_FB,Settings.AppPath+'genres_fb2.glst');
    Collection := SystemDB.GetCollection(CID);
    AddBook(Collection,'Startup UI book','Author','ru','Series','0.1');
    AddBook(Collection,'Привет startup UI','Author','ru','Series','0.1');
    AddBook(Collection,'Привет deleted fixture','Author','ru','Series','0.1',True);
    Collection := nil;
  end
  else
  begin
    FileName := Settings.AppPath + 'performance-copy.hlc2';
    Require(FileExists(FileName), 'Owned catalogue copy is required');
    CID := SystemDB.RegisterCollection(FileName, 'Actual catalogue performance',
      Settings.AppPath + 'absent-books\');
  end;
  Settings.ActiveCollection := CID;
  if ParamStr(2)='startup-series' then Settings.ActivePage:=PAGE_SERIES
  else Settings.ActivePage:=PAGE_AUTHORS;
  Settings.HideDeletedBooks := True;
  Settings.ShowInfoPanel := False; Settings.ShowBookCover := False;
  Settings.ShowBookAnnotation := False; Settings.CheckUpdate := False;
  if ProfileOnly then StartSQLiteProfile(not SampleOnly);
  TfrmMain.DeferInitialCollection := True;
  {$IFDEF MHL_SQL_PROFILE}
  TfrmMain.UseLegacyStartupForProfile := (ParamStr(2)='startup-late') or
    (ParamStr(2)='ui-legacy');
  {$ENDIF}
  CPUStarted := ProcessCPUMilliseconds;
  Started := GetTickCount64;
  PhaseStarted := GetTickCount64;
  Application.CreateForm(TdmImages, dmImages);
  Writeln('ACTUAL startup images_create_ms=',GetTickCount64-PhaseStarted); Flush(Output);
  PhaseStarted := GetTickCount64;
  dmImages.ApplyThemeIcons;
  Writeln('ACTUAL startup icons_load_ms=',GetTickCount64-PhaseStarted); Flush(Output);
  PhaseStarted := GetTickCount64;
  Application.CreateForm(TfrmMain, frmMain);
  Writeln('ACTUAL startup main_create_ms=',GetTickCount64-PhaseStarted); Flush(Output);
  PhaseStarted := GetTickCount64;
  frmMain.Show; frmMain.Update;
  Writeln('ACTUAL startup show_ms=',GetTickCount64-PhaseStarted); Flush(Output);
  Writeln('ACTUAL startup visible_ms=',GetTickCount64-Started); Flush(Output);
  Require(frmMain.StartupLoading, 'Actual startup must use the distributed deferred loading path');
  frmMain.StartInitialCollectionLoad;
  while frmMain.StartupLoading and (GetTickCount64-Started < 180000) do
  begin Application.ProcessMessages; CheckSynchronize(0); Sleep(1); end;
  Require(not frmMain.StartupLoading, 'Actual catalogue startup did not finish');
  if ParamStr(2)='startup-series' then
    Require((frmMain.pgControl.ActivePageIndex=PAGE_SERIES) and (frmMain.tvSeries.RootNodeCount>0),
      'Startup from the Series tab did not load its selector');
  Writeln('ACTUAL startup ready_ms=',GetTickCount64-Started); Flush(Output);
  Writeln('ACTUAL startup cpu_ms=',ProcessCPUMilliseconds-CPUStarted); Flush(Output);
  Writeln('PASS actual catalogue uses the distributed deferred startup path');
  if ProfileOnly then
  begin SaveSQLiteProfile(Settings.AppPath+'actual-startup-profile.tsv'); StopSQLiteProfile; end;
  if InterfaceOnly then
  begin
    var StartupLog:=TFile.ReadAllText(DiagnosticLogFile,TEncoding.UTF8);
    var FirstPaint:=Pos('first-window-paint elapsed_ms=',StartupLog);
    Require((FirstPaint>0) and (Pos('collection-ready elapsed_ms=',StartupLog)>FirstPaint),
      'Startup diagnostics did not record the first visible paint before the collection was ready');
    Writeln('PASS startup diagnostics distinguish the visible window from collection readiness');
    Require(frmMain.pgControl.OwnerDraw and frmMain.pgControl.DoubleBuffered and
      Assigned(frmMain.pgControl.OnDrawTab),'Streamed navigation tabs lost their drawing handler or buffering');
    CheckAlphabet(frmMain.tbarAuthorsRus,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+CYRILLIC_ALPHABET);
    CheckAlphabet(frmMain.tbarAuthorsEng,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+LATIN_ALPHABET);
    CheckAlphabet(frmMain.tbarSeriesRus,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+CYRILLIC_ALPHABET);
    CheckAlphabet(frmMain.tbarSeriesEng,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+LATIN_ALPHABET);
    var AuthorBar:=frmMain.FindComponent('CompactAuthorAlphabet') as TToolBar;
    var SeriesBar:=frmMain.FindComponent('CompactSeriesAlphabet') as TToolBar;
    var Compact:=frmMain.FindComponent('miCompactAlphabet') as TMenuItem;
    var Deadline:=GetTickCount64+5000;
    repeat
      Application.ProcessMessages;
      Sleep(5);
    until ((VisibleAlphabet(AuthorBar)='*#A') and (VisibleAlphabet(SeriesBar)='*#S')) or (GetTickCount64>Deadline);
    CheckCompactBar(AuthorBar,'*#A');
    Require(not frmMain.tbarAuthorsRus.Visible and not frmMain.tbarAuthorsEng.Visible,
      'Compact alphabet leaves duplicate bars');
    ClickLetter(AuthorBar,1);
    Require(frmMain.tvAuthors.RootNodeCount=0,'Non-alphabetic button did not filter the author list');
    ClickLetter(AuthorBar,2+Length(CYRILLIC_ALPHABET));
    Require(frmMain.tvAuthors.RootNodeCount=1,'Compact A did not find author');
    ClickLetter(AuthorBar,0);
    Compact.Click;
    Require(not AuthorBar.Visible and frmMain.tbarAuthorsRus.Visible and frmMain.tbarAuthorsEng.Visible,
      'Full alphabets not restored');
    Compact.Click;
    Require(AuthorBar.Visible and Settings.CompactAlphabet,'Compact mode not restored');
    Deadline:=GetTickCount64+5000;
    repeat
      Application.ProcessMessages;
      Sleep(5);
    until (VisibleAlphabet(AuthorBar)='*#A') or (GetTickCount64>Deadline);
    var OriginalPPI:=frmMain.CurrentPPI;
    var OriginalTheme:=MHLThemeDark;
    try
      for var Dark:=0 to 1 do
      begin
        Settings.DarkTheme:=Dark<>0; SetMHLTheme(Dark<>0);
        for var PPI in [96,144,192] do
        begin
          var PreviousPPI:=frmMain.CurrentPPI;
          frmMain.ScaleForPPI(PPI); frmMain.FormAfterMonitorDpiChanged(nil,PreviousPPI,PPI);
          CheckCompactBar(AuthorBar,'*#A');
          CheckAlphabet(frmMain.tbarAuthorsRus,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+CYRILLIC_ALPHABET);
          CheckAlphabet(frmMain.tbarAuthorsEng,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+LATIN_ALPHABET);
          CheckAlphabet(frmMain.tbarSeriesRus,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+CYRILLIC_ALPHABET);
          CheckAlphabet(frmMain.tbarSeriesEng,ALPHA_FILTER_ALL+ALPHA_FILTER_NON_ALPHA+LATIN_ALPHABET);
          Require(frmMain.pgControl.OwnerDraw and Assigned(frmMain.pgControl.OnDrawTab),
            'Scaling or theme switching lost navigation drawing');
          for var Tree in TArray<TCustomVirtualStringTree>.Create(frmMain.tvAuthors,
            frmMain.tvSeries, frmMain.tvGenres, frmMain.tvGroups,
            PublisherView.SeriesTree) do CheckTreeMetrics(Tree,False);
          for var Tree in TArray<TCustomVirtualStringTree>.Create(frmMain.tvBooksA,
            frmMain.tvBooksS, frmMain.tvBooksG, frmMain.tvBooksSR, frmMain.tvBooksF,
            PublisherView.Books, frmMain.tvDownloadList) do CheckTreeMetrics(Tree,True);
          Writeln('PASS streamed alphabet theme=',Dark,' ppi=',PPI);
          Writeln('PASS tree text and headers fit theme=',Dark,' ppi=',PPI);
        end;
      end;
    finally
      frmMain.ScaleForPPI(OriginalPPI); Settings.DarkTheme:=OriginalTheme; SetMHLTheme(OriginalTheme);
    end;
    ClickLetter(frmMain.tbarAuthorsEng,2);
    Require(frmMain.tvAuthors.RootNodeCount=1,'Streamed Author A action does not find the fixture');
    ClickLetter(frmMain.tbarAuthorsEng,27);
    Require(frmMain.tvAuthors.RootNodeCount=0,'Streamed Author Z action retained an unrelated author');
    ClickLetter(frmMain.tbarAuthorsEng,0);
    Require(frmMain.tvAuthors.RootNodeCount=1,'Streamed Author all action failed');
    ShowPage(PAGE_SERIES);
    CheckCompactBar(SeriesBar,'*#S');
    ClickLetter(SeriesBar,1);
    Require(frmMain.tvSeries.RootNodeCount=0,'Non-alphabetic filter retained series');
    ClickLetter(SeriesBar,2+Length(CYRILLIC_ALPHABET)+18);
    Require(frmMain.tvSeries.RootNodeCount=1,'Compact S did not find series');
    Writeln('PASS compact author and series alphabets show only data initials and shared controls');
    ClickLetter(frmMain.tbarSeriesEng,20);
    Require(frmMain.tvSeries.RootNodeCount=1,'Streamed Series S action does not find the fixture');
    ClickLetter(frmMain.tbarSeriesEng,27);
    Require(frmMain.tvSeries.RootNodeCount=0,'Streamed Series Z action retained an unrelated series');
    ClickLetter(frmMain.tbarSeriesEng,0);
    Require(frmMain.tvSeries.RootNodeCount=1,'Streamed Series all action failed');
    Writeln('PASS streamed alphabets preserve exact letters order geometry and real author series filter actions');
    ShowPage(PAGE_SEARCH);
    Settings.TreeModes[PAGE_SEARCH] := tmFlat;
    PrepareSearch('');
    frmMain.DoApplyFilter(nil);
    Require(frmMain.tvBooksSR.TotalCount=2,'Empty benchmark search did not exclude the deleted book');
    PrepareSearch('привет');
    frmMain.DoApplyFilter(nil);
    Require((frmMain.tvBooksSR.TotalCount=1) and
      (PBookRecord(frmMain.tvBooksSR.GetNodeData(frmMain.tvBooksSR.GetFirst)).Title='Привет startup UI'),
      'Title benchmark action did not apply its visible search field');
    Writeln('PASS catalogue benchmark applies the visible search fields and verifies both results');
  end;
  if StartupOnly then
  begin Writeln('PASS actual catalogue startup phase profile completed'); Exit; end;
  Collection := SystemDB.GetCollection(CID);
  Collection.SetHideDeleted(True); Collection.SetShowLocalOnly(False);
  DB := TSQLiteDatabase.CreateReadOnly(FileName);
  try
    if ParamStr(2)='surname' then
    begin CheckSurnameSearch; Exit; end;
    Require(DB.QuerySingleInt('SELECT COUNT(*) FROM Books') > 1000000,
      'Actual benchmark requires the full merged catalogue');
    if Fingerprint then
    begin
      ShowPage(PAGE_AUTHORS);
      CheckSelector(frmMain.tvAuthors, 'Author_List', 'AuthorID');
      ShowPage(PAGE_SERIES);
      CheckSelector(frmMain.tvSeries, 'Series_List', 'SeriesID');
      CheckSelector(PublisherView.SeriesTree, 'PublisherSeries_List', 'SeriesID');
    end;
    ShowPage(PAGE_SEARCH);
    Settings.TreeModes[PAGE_SEARCH] := tmFlat;
    Factory := function: IBookIterator
      begin
        case Kind of
          2: Result := Collection.GetBookIterator(bmByAuthor,False,@Filter);
          3: Result := Collection.GetBookIterator(bmBySeries,False,@Filter);
          4: Result := Collection.GetBookIterator(bmByPublisherSeries,False,@Filter);
        else raise Exception.Create('Unknown actual catalogue query'); end;
      end;
    if Mixed then frmMain.Hide;
    RoundIndex:=0; SoakStart:=GetTickCount64;
    if Soak then
    begin
      Writeln('SOAK start minutes=',SoakMinutes,' mixed=',Ord(Mixed));
      Flush(Output);
    end;
    BaseBytes:=0; BaseGDI:=0; BaseUser:=0;
    repeat
    Inc(RoundIndex);
    for Kind := 0 to 4 do
    begin
      Filter := Default(TFilterValue); Expected := -1;
      case Kind of
        0: Expected := DB.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE IsDeleted=0');
        1: Expected := DB.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE IsDeleted=0 AND SearchTitle GLOB ''*ПРИВ[ЕЁ]Т*''');
        2: begin
          Filter.ValueInt := DB.QuerySingleInt('SELECT AuthorID FROM Author_List GROUP BY AuthorID ORDER BY COUNT(*) DESC LIMIT 1');
          Expected := DB.QuerySingleInt('SELECT COUNT(DISTINCT b.BookID) FROM Books b JOIN Author_List l ON l.BookID=b.BookID WHERE b.IsDeleted=0 AND l.AuthorID=?',[Filter.ValueInt]);
        end;
        3: begin
          Filter.ValueInt := DB.QuerySingleInt('SELECT SeriesID FROM Books WHERE SeriesID>0 GROUP BY SeriesID ORDER BY COUNT(*) DESC LIMIT 1');
          Expected:=DB.QuerySingleInt('SELECT COUNT(DISTINCT b.BookID) FROM Books b JOIN Series_List sl ON sl.BookID=b.BookID WHERE b.IsDeleted=0 AND sl.SeriesID=?',[Filter.ValueInt]);
        end;
        4: begin
          Filter.ValueInt := DB.QuerySingleInt('SELECT SeriesID FROM PublisherSeries_List GROUP BY SeriesID ORDER BY COUNT(*) DESC LIMIT 1');
          Expected:=DB.QuerySingleInt('SELECT COUNT(DISTINCT b.BookID) FROM Books b JOIN PublisherSeries_List sl ON sl.BookID=b.BookID WHERE b.IsDeleted=0 AND sl.SeriesID=?',[Filter.ValueInt]);
        end;
      end;
      for Trial := 1 to Trials do
      begin
        {$IFDEF MHL_SQL_PROFILE}
        // Warm same-process ABBA/BAAB; reference is exactly the former record
        // assignment, while all query/tree/validation paths stay identical.
        TfrmMain.CopyBookRecordsForProfile:=RecordTransfer and (Trial in [1,4,6,7]);
        {$ENDIF}
        if ProfileOnly then StartSQLiteProfile(not SampleOnly,SampleOnly);
        if (Kind=0) and (Trial=1) and (RoundIndex=1) then PrepareSearch('')
        else if Kind in [0,1] then
        begin
          if Kind=1 then frmMain.edFTitle.Text := 'привет' else frmMain.edFTitle.Text := '';
        end;
        SampleLoad(LoadStart);
        var Probe := TFirstPaintProbe.Create;
        Probe.Tree := frmMain.tvBooksSR;
        Probe.Previous := Probe.Tree.WindowProc;
        Probe.MoveDown := Fingerprint and (Kind=0);
        Probe.Tree.WindowProc := Probe.Watch;
        try
          CPUStarted := ProcessCPUMilliseconds;
          Started := GetTickCount64;
          Probe.Started := Started;
          if Kind in [0,1] then frmMain.DoApplyFilter(nil)
          else frmMain.FillBooksTree(frmMain.tvBooksSR,nil,Factory,True,True,nil);
          Elapsed := GetTickCount64-Started;
          CPUElapsed := ProcessCPUMilliseconds-CPUStarted;
          Writeln('FIRST query=',Kind,' trial=',Trial,' ms=',Probe.Elapsed,
            ' rows=',Probe.Rows,' total_ms=',Elapsed,' showing=',Ord(Probe.Tree.Showing),
            ' paints=',Probe.Paints,' visible=',Probe.WithRow,' selected=',Probe.WithSelection);
          Flush(Output);
          if (Kind=0) and not Mixed then
            Require((Probe.Rows>0) and (Probe.Rows<=128) and (Probe.Elapsed<Elapsed),
              'Full catalogue was not painted incrementally');
          if Probe.MoveDown then
            Require(Probe.Tree.FocusedNode=Probe.Tree.GetNextVisible(Probe.Tree.GetFirstVisible),
              'Loading overwrote or ignored keyboard navigation');
        finally
          Probe.Tree.WindowProc := Probe.Previous;
          Probe.Free;
        end;
        SampleLoad(LoadEnd);
        if (Kind=0) or (Elapsed>=1000) then ReportLoad;
        if ProfileOnly then
        begin SaveSQLiteProfile(Settings.AppPath+'actual-book-list-profile.tsv'); StopSQLiteProfile; end;
        Require(not frmMain.BookListCancelled,'Actual catalogue query was cancelled');
        if Fingerprint then Digest:=THashSHA2.Create;
        Seen := 0; Node := frmMain.tvBooksSR.GetFirst;
        while Assigned(Node) do
        begin
          var Book := PBookRecord(frmMain.tvBooksSR.GetNodeData(Node));
          Require((Book.NodeType=ntBookInfo) and not (bpIsDeleted in Book.BookProps),
            'Actual catalogue produced a blank, grouped or deleted book row');
          if Fingerprint then HashBook(Book^);
          Inc(Seen); Node := frmMain.tvBooksSR.GetNext(Node);
        end;
        if Fingerprint then Writeln('FINGERPRINT query=',Kind,' sha256=',Digest.HashAsString);
        if Expected>=0 then Require(Seen=Expected,'Actual catalogue row count differs from independent SQL');
        Require((Kind=0) or (Seen>0),'Actual catalogue selective query returned no books');
        Writeln('ACTUAL query=',Kind,' trial=',Trial,' ms=',Elapsed,' rows=',Seen,
          ' cpu_ms=',CPUElapsed); Flush(Output);
        if RecordTransfer then
        begin
          {$IFDEF MHL_SQL_PROFILE}
          Writeln('TRANSFER copy=',Ord(TfrmMain.CopyBookRecordsForProfile),
            ' trial=',Trial,' ms=',Elapsed,' rows=',Seen); Flush(Output);
          {$ENDIF}
        end;
        if ProfileOnly then Break;
      end;
      if ProfileOnly or RecordTransfer then Break;
    end;
    if not Soak then Break;
    if Mixed then
    begin
      // Exercise real writes on the staged copy. Revisit rows with different
      // values and check visibility from the independent read-only connection.
      var TargetID:=DB.QuerySingleInt('SELECT BookID FROM Books WHERE IsDeleted=0 '+
        'ORDER BY BookID LIMIT 1 OFFSET ?',[(RoundIndex-1) mod 128]);
      var TargetKey:=CreateBookKey(TargetID,CID);
      var NewRate:=1+RoundIndex mod 5;
      var NewProgress:=1+RoundIndex mod 99;
      Collection.SetRate(TargetKey,NewRate);
      Collection.SetProgress(TargetKey,NewProgress);
      Require(DB.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE BookID=? AND Rate=? AND Progress=?',
        [TargetID,NewRate,NewProgress])=1,'Rating or reading progress did not persist');
      Writeln('MIXED verified round=',RoundIndex);
    end;
    // Sample at the same small publisher-series list, after releasing the
    // million-row tree and draining posted work. Allow a cold and a warm pass.
    Application.ProcessMessages;
    var PrivateNow:=DuplicatePrivateBytes;
    var GDINow:=Integer(GetGuiResources(GetCurrentProcess, GR_GDIOBJECTS));
    var UserNow:=Integer(ReaderApplicationUSERCount);
    Writeln('SOAK round=',RoundIndex,' elapsed_ms=',GetTickCount64-SoakStart,
      ' private_bytes=',PrivateNow,' gdi=',GDINow,' user=',UserNow);
    Flush(Output);
    Require((PrivateNow>0) and (GDINow>0) and (UserNow>0),'Resource counters unavailable');
    if RoundIndex=2 then
    begin BaseBytes:=PrivateNow; BaseGDI:=GDINow; BaseUser:=UserNow; end;
    if RoundIndex>2 then
    begin
      Require(PrivateNow-BaseBytes<128*Int64(1024)*1024,'Private memory grew by 128 MiB after warm-up');
      Require((GDINow-BaseGDI<32) and (UserNow-BaseUser<32),'GUI resource growth in the catalogue loop');
    end;
    until (RoundIndex>=4) and (GetTickCount64-SoakStart>=UInt64(SoakMinutes)*60000);
    if Soak then
    begin
      Require(DB.QuerySingleString('PRAGMA quick_check')='ok','Invalid catalogue after sustained workload');
      Writeln('PASS sustained native catalogue queries and resource bounds');
    end;
  finally
    {$IFDEF MHL_SQL_PROFILE}TfrmMain.CopyBookRecordsForProfile:=False;{$ENDIF}
    StopSQLiteProfile; DB.Free;
  end;
  if RecordTransfer then Writeln('PASS same-binary full catalogue record ownership transfer comparison preserves all row counts')
  else if SampleOnly then Writeln('PASS actual catalogue sampled iterator profile completed')
  else if ProfileOnly then Writeln('PASS actual catalogue startup and full-list profile completed')
  else Writeln('PASS actual catalogue startup empty hide-deleted title author series publisher queries completed');
end;
