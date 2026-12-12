// Issue #17: selecting an author through a series must change both the visible
// heading and the %fc folder used by the real Save As preview and worker.
procedure TestAuthorLinkExport;
var
  Book: PBookRecord;
  Node: PVirtualNode;
  Expected, Preview, Destination: string;
  Probe: TUnifiedSendProbe;
  Checked: Integer;
begin
  RequireIsolatedRegression;
  ShowPage(PAGE_AUTHORS);
  frmMain.edLocateAuthor.Text := 'Bet';
  frmMain.tmrSearchATimer(nil);
  Require(string(frmMain.lblAuthor.Caption).StartsWith('Beta'), 'Initial author search failed');
  ShowPage(PAGE_SERIES);
  frmMain.cbLangSelectS.ItemIndex := 0;
  frmMain.cbLangSelectS.OnChange(frmMain.cbLangSelectS);
  frmMain.edLocateSeries.Text := 'Alpha series';
  frmMain.tmrSearchSTimer(nil);
  Book := frmMain.tvBooksS.GetNodeData(frmMain.tvBooksS.GetFirstSelected);
  Require(Assigned(Book) and (Length(Book.Authors) = 1), 'Missing author in series');
  Expected := Book.Authors[0].GetFullName;
  Require(Expected.StartsWith('Alpha'), 'Wrong series fixture');
  var LinkedKey := Book.BookKey;
  frmMain.ipnlSeries.OnAuthorLinkClicked(frmMain.ipnlSeries, IntToStr(Book.Authors[0].AuthorID), Low(TSysLinkType));
  Require(frmMain.pgControl.ActivePage = frmMain.tsByAuthor, 'Author link did not switch pages');
  Book := frmMain.tvBooksA.GetNodeData(frmMain.tvBooksA.FocusedNode);
  Require(Assigned(Book) and Book.BookKey.IsSameAs(LinkedKey), 'Author link lost the selected book');

  Destination := TPath.Combine(Settings.AppPath, 'author-export');
  ForceDirectories(Destination);
  Settings.SyncExportDir := Destination;
  Settings.SelectedIsChecked := False;
  Settings.SaveAsUseSubfolders := True;
  Settings.SaveAsFolderTemplate := '%fc';
  Settings.FileNameTemplate := '%t';
  Settings.SaveAsKeepSourceFormat := True;
  Settings.OverwriteFB2Info := False;
  Checked := 0;
  Node := frmMain.tvBooksA.GetFirst;
  while Assigned(Node) do
  begin
    Book := frmMain.tvBooksA.GetNodeData(Node);
    if Assigned(Book) and (Book.NodeType = ntBookInfo) and (Book.Series = 'Alpha series') then
    begin
      TFile.WriteAllText(Settings.AppPath + Book.FileName + '.fb2',
        '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><body><section><p>' +
        Book.Title + '</p></section></body></FictionBook>', TEncoding.UTF8);
      frmMain.tvBooksA.CheckState[Node] := csCheckedNormal;
      Inc(Checked);
    end;
    Node := frmMain.tvBooksA.GetNext(Node);
  end;
  Require(Checked = 2, 'Expected two checked volumes');
  Probe := TUnifiedSendProbe.Create;
  Probe.Timer := TTimer.Create(nil);
  Probe.Messages := TStringList.Create;
  Probe.SavedModal := Application.OnModalBegin;
  try
    Probe.InspectCatalogueOption :=
      procedure(Dialog: TBookSendOptionsForm)
      begin
        Probe.Timer.Enabled := False;
        Preview := TLabel(Dialog.FindComponent('SaveNamePreview')).Caption;
        TButton(Dialog.FindComponent('SendBooks')).Click;
      end;
    Probe.Deadline := GetTickCount64 + 15000;
    Probe.Timer.Interval := 50;
    Probe.Timer.OnTimer := Probe.Tick;
    Application.OnModalBegin := Probe.ModalBegin;
    frmMain.SendToDeviceExecute(frmMain.pmiSendToDevice);
    Require((Probe.Dialogs = 1) and (Probe.Failure = ''), 'Save As failed: ' + Probe.Failure);
    Writeln('TRACE heading=', frmMain.lblAuthor.Caption, ' search=', frmMain.edLocateAuthor.Text,
      ' preview=', Preview, ' saved=', Length(Probe.Results), ' messages=', Probe.Messages.Text);
    Require(Preview.Contains(Expected + '\'), 'Stale author in Save As: ' + Preview);
    Require((frmMain.lblAuthor.Caption = Expected) and (frmMain.edLocateAuthor.Text = Expected) and
      not frmMain.tmrSearchA.Enabled, 'Old author search or heading survived the link');
    Require(Length(Probe.Results) = 2, 'Did not export both checked volumes');
    for var Title in TArray<string>.Create('Alpha ru', 'Alpha uk') do
    begin
      var Saved := TPath.Combine(Destination, Expected + '\' + Title + '.fb2');
      Require(FileExists(Saved) and (THashSHA2.GetHashStringFromFile(Saved) =
        THashSHA2.GetHashStringFromFile(Settings.AppPath + Title + '.fb2')), 'Incorrect copy: ' + Saved);
    end;
  finally
    Application.OnModalBegin := Probe.SavedModal;
    Probe.Timer.Free;
    Probe.Messages.Free;
    Probe.Free;
  end;
  // A pending search must not undo an explicit link in either direction.
  Book := frmMain.tvBooksA.GetNodeData(frmMain.tvBooksA.FocusedNode);
  Require(Assigned(Book) and (Book.SeriesID > 0), 'No series after export');
  frmMain.edLocateSeries.Text := 'Other';
  frmMain.ipnlAuthors.OnSeriesLinkClicked(frmMain.ipnlAuthors, IntToStr(Book.SeriesID), Low(TSysLinkType));
  Require((frmMain.pgControl.ActivePage = frmMain.tsBySerie) and
    (frmMain.lblSeries.Caption = 'Alpha series') and (frmMain.edLocateSeries.Text = 'Alpha series') and
    not frmMain.tmrSearchS.Enabled, 'Old series search survived a link');
  Book := frmMain.tvBooksS.GetNodeData(frmMain.tvBooksS.FocusedNode);
  Require(Assigned(Book) and Book.BookKey.IsSameAs(LinkedKey), 'Series link lost the selected book');
  frmMain.edLocateAuthor.Text := 'Gamma';
  frmMain.miGoToAuthorClick(nil);
  Require((frmMain.lblAuthor.Caption = Expected) and (frmMain.edLocateAuthor.Text = Expected) and
    not frmMain.tmrSearchA.Enabled, 'Go to author left a pending search');

  var Sample := Default(TBookRecord);
  Sample.BookKey := CreateBookKey(7, 1);
  TAuthorsHelper.Add(Sample.Authors, 'First', '', '', 1);
  TAuthorsHelper.Add(Sample.Authors, 'Second', '', '', 2);
  var Mask := TTemplater.Create;
  try
    Require(Mask.SetTemplate('%fc - %f', TpFile) = ErFine, 'Invalid author mask');
    Mask.Context.CollectionID := 1;
    Mask.Context.AuthorID := 2;
    Require(Mask.ParseString(Sample, TpFile) = 'Second - First', 'Selected coauthor was lost');
    Mask.Context.CollectionID := 2;
    Require(Mask.ParseString(Sample, TpFile) = 'First - First', 'Author leaked between collections');
    Mask.Context.CollectionID := 1;
    Mask.Context.AuthorID := 3;
    Require(Mask.ParseString(Sample, TpFile) = 'First - First', 'Non-author selected for a book');
    Mask.Context.GroupName := 'Group';
    Require((Mask.SetTemplate('%gr', TpPath) = ErFine) and
      (Mask.ParseString(Sample, TpPath) = 'Group'), 'Group folder lost its context');
    Mask.Context := Default(TBookTemplateContext);
    Require(Mask.ParseString(Sample, TpPath) = '', 'Group leaked into another save');
  finally Mask.Free; end;
  Writeln('PASS author link export uses the linked author for the heading, preview and both files');
end;
