type
  TFileDropPromptProbe = class
  public
    ExpectedSources: TArray<string>;
    BadSource, ImportIssues: string;
    Reply: Integer;
    PromptSeen, KeepSource, SkipDuplicates, StartedScan, SawWritePage: Boolean;
    PreviewHandle: HWND;
    procedure Poll(Sender: TObject);
  end;

  TBookRelinkPromptProbe = class
  public
    PromptSeen, PickerSeen: Boolean;
    Folder, LastCaption, NewFileName: string;
    Deadline: UInt64;
    procedure Poll(Sender: TObject);
  end;

  TImportProgressProbe = class(TStringList)
    procedure RecordComment(const Comment: string);
  end;

procedure TImportProgressProbe.RecordComment(const Comment: string);
begin
  if Comment<>'' then Add(Comment);
end;

procedure TBookRelinkPromptProbe.Poll(Sender: TObject);
var Window: HWND; Caption: array[0..511] of Char; Picker: TFileOpenDialog;
  FolderItem: IShellItem; Path: PWideChar;
begin
  Window := GetActiveWindow;
  if (Window = 0) or (Window = frmMain.Handle) then Window := GetLastActivePopup(frmMain.Handle);
  if (Window = 0) or (Window = frmMain.Handle) then Exit;
  if GetTickCount64 >= Deadline then
  begin
    TTimer(Sender).Enabled := False;
    PostMessage(Window, WM_CLOSE, 0, 0);
    Exit;
  end;
  Caption[0] := #0;
  GetWindowText(Window, Caption, Length(Caption));
  LastCaption := string(PChar(@Caption[0]));
  if (not PromptSeen) and (LastCaption = Application.Title) then
  begin
    PromptSeen := True;
    PostMessage(Window, TDM_CLICK_BUTTON, mrOk, 0);
  end
  else if PromptSeen and not PickerSeen and (LastCaption = 'Укажите новое расположение исходного файла') then
  begin
    for var Index := 0 to frmMain.ComponentCount - 1 do
      if frmMain.Components[Index] is TFileOpenDialog then
      begin
        Picker := TFileOpenDialog(frmMain.Components[Index]);
        if (Picker.Title <> LastCaption) or not Assigned(Picker.Dialog) or
          not Succeeded(Picker.Dialog.GetFolder(FolderItem)) then Continue;
        if not Succeeded(FolderItem.GetDisplayName(SIGDN_FILESYSPATH, Path)) then Exit;
        try Folder := Path; finally CoTaskMemFree(Path); end;
        if (NewFileName <> '') and not Succeeded(Picker.Dialog.SetFileName(PWideChar(NewFileName))) then Exit;
        PickerSeen := True;
        if NewFileName = '' then
        begin
          TTimer(Sender).Enabled := False;
          PostMessage(Window, WM_CLOSE, 0, 0);
        end
        else PostMessage(Window, WM_COMMAND, IDOK, 0);
        Exit;
      end;
  end;
end;

procedure TFileDropPromptProbe.Poll(Sender: TObject);
var Active: TCustomForm;
begin
  Active := Screen.ActiveForm;
  if not (Active is TfrmBookImport) then Exit;
  var Page := Active.FindComponent('BookImportWritePage') as TImportProgressFormEx;
  if Assigned(Page) then
  begin
    if not Assigned(Page.WorkerThread) then Exit;
    Require(Active.Handle=PreviewHandle, 'Import replaced the preview window handle');
    Require(Page.Parent=Active, 'The progress control is outside the preview window');
    Require(Page.Visible, 'The progress control is hidden');
    Require(Page.BorderStyle=bsNone, 'Embedded progress has a separate title bar');
    Require(not (Active.FindComponent('ApplyImport') as TButton).Showing,
      'Import left a usable second import action');
    SawWritePage := True;
    if (Page.btnCancel.Caption = 'Закрыть') and Page.WorkerThread.Finished then
    begin
      var Button := Page.btnUpdatedBooks;
      if (BadSource<>'') and Button.Visible and (Button.ModalResult=mrNone) then
      begin
        Button.Click;
        var Report := Page.FindComponent('BookImportIssueReport') as TImportIssuesForm;
        if Assigned(Report) then
        begin
          ImportIssues := Report.ReportText(False);
          Report.Hide;
        end;
      end;
      if KeepSource then Active.Close else Page.btnCancel.Click;
    end;
    Exit;
  end;
  if not StartedScan then
  begin
    var Sources := Active.FindComponent('ImportSources') as TListBox;
    Require(Assigned(Sources) and (Sources.Count=Length(ExpectedSources)),
      'The unified import did not receive the dropped sources');
    for var Path in ExpectedSources do
      Require(Sources.Items.IndexOf(Path)>=0,'A dropped file was missing from the import sources');
    var FileNameMask := Active.FindComponent('ImportFileNameMask') as TEdit;
    Require(Assigned(FileNameMask) and (FileNameMask.Text='') and (FileNameMask.TextHint<>''),
      'The optional filename mask must start empty and show its example only as a hint');
    var KeepFile := Active.FindComponent('ImportKeepSource') as TCheckBox;
    Require(Assigned(KeepFile) and not KeepFile.Checked,'Explicit files must default to making a copy');
    var Storage := Active.FindComponent('ImportStorageNote') as TLabel;
    Require(Assigned(Storage) and Storage.Visible and string(Storage.Caption).Contains('копия') and
      (Storage.Left>=KeepFile.Left+KeepFile.Width) and (Storage.Top+Storage.Height<=
        (Active.FindComponent('ApplyImport') as TButton).Top),'Missing or overlapping import storage note');
    KeepFile.Checked := True;
    Require(string(Storage.Caption).Contains('только запись'),'Linked import did not explain deletion');
    KeepFile.Checked := KeepSource;
    Require(string(Storage.Caption).Contains('копия')=not KeepSource,'Import note did not follow the file choice');
    var Mode := Active.FindComponent('ImportDuplicateMode') as TComboBox;
    Require(Assigned(Mode) and ((KeepSource and (Mode.ItemIndex=Ord(idmPathOnly))) or
      (not KeepSource and (Mode.ItemIndex=Ord(idmPathAndContent)))), 'Incorrect duplicate default for linked/copy imports');
    if not SkipDuplicates then
    begin
      Mode.ItemIndex := Ord(idmAddAll);
      Mode.OnChange(Mode);
      KeepFile.Checked := not KeepSource;
      KeepFile.Checked := KeepSource;
      Require(Mode.ItemIndex=Ord(idmAddAll),'Changing storage reset the explicit duplicate rule');
    end;
    if Reply=mrYes then
    begin
      StartedScan := True;
      (Active.FindComponent('ScanImport') as TButton).Click;
      Exit;
    end;
    PromptSeen := True;
    Active.ModalResult := mrCancel;
    Exit;
  end;
  var ImportButton := Active.FindComponent('ApplyImport') as TButton;
  if ImportButton.Enabled then
  begin
    var Status := Active.FindComponent('BookImportStatus') as TLabel;
    Require(Assigned(Status) and string(Status.Caption).Contains(
      Format('Просмотрено файлов: %d',[Length(ExpectedSources)])),
      'The import preview does not show the number of examined files');
    PromptSeen := True;
    PreviewHandle := Active.Handle;
    ImportButton.Click;
  end;
end;

procedure TestExplorerFileDrop(const Catalog, OtherCatalog: IBookCollection);
var
  Folder, First, Second, FirstHash, SecondHash, SavedDirectory, LaunchDirectory, LinkedArchive: string;
  ReaderReport, OldReaderMode, OldReaderReport: string;
  Watch: TTimer;
  Probe: TFileDropPromptProbe;
  SavedDialogs, OldBuiltinReader: Boolean;
  LooseBook, ArchiveBook, Current: TBookRecord;
  MovedFile, MovedArchive, WrongArchive: string;
  GroupID: Integer;
  Group: TGroupData;
  Groups: IGroupIterator;

  procedure DropOnBookList(const Paths: TArray<string>);
  var
    Items: TArray<PItemIDList>;
    ShellItems: IShellItemArray;
    Data: IDataObject;
    Target: IDropTarget;
    Attributes: DWORD;
    Effect: Longint;
    DropPoint: TPoint;
  begin
    SetLength(Items, Length(Paths));
    try
      for var Index := 0 to High(Paths) do
      begin
        Attributes := 0;
        Require(Succeeded(SHParseDisplayName(PChar(Paths[Index]), nil, Items[Index], 0, Attributes)),
          'The Shell could not resolve a drop fixture');
      end;
      Require(Succeeded(SHCreateShellItemArrayFromIDLists(Length(Items), @Items[0], ShellItems)),
        'The Shell could not group the dropped books');
      Require(Succeeded(ShellItems.BindToHandler(nil, BHID_DataObject, IDataObject, Data)),
        'The Shell could not make file drop data');
      Target := frmMain.tvBooksA.DragManager as IDropTarget;
      DropPoint := frmMain.tvBooksA.ClientToScreen(Point(30, 40));
      Effect := DROPEFFECT_COPY or DROPEFFECT_MOVE;
      Require(Succeeded(Target.DragEnter(Data, MK_LBUTTON, DropPoint, Effect)) and
        (Effect = DROPEFFECT_COPY), 'The book list did not offer to copy Shell files');
      Require(Succeeded(Target.Drop(Data, 0, DropPoint, Effect)) and
        (Effect = DROPEFFECT_COPY), 'The book list did not accept the Shell file drop');
    finally
      for var Item in Items do CoTaskMemFree(Item);
    end;
  end;

  procedure DropFiles(const Paths: TArray<string>; Reply: Integer;
    OnBookList: Boolean = False);
  var
    Header: PDropFiles;
    Drop: HGLOBAL;
    Files: string;
    Deadline: UInt64;
  begin
    Probe.ExpectedSources := Paths;
    Probe.Reply := Reply;
    Probe.PromptSeen := False;
    Probe.StartedScan := False;
    Probe.SawWritePage := False;
    if OnBookList then DropOnBookList(Paths)
    else
    begin
      Files := string.Join(#0, Paths) + #0#0;
      Drop := GlobalAlloc(GHND, SizeOf(TDropFiles) + Length(Files) * SizeOf(Char));
      Require(Drop <> 0, 'Could not allocate a shell file-drop fixture');
      Header := GlobalLock(Drop);
      if not Assigned(Header) then
      begin
        GlobalFree(Drop);
        Require(False, 'Could not lock the shell file-drop fixture');
      end;
      Header.pFiles := SizeOf(TDropFiles);
      Header.fWide := True;
      Move(PChar(Files)^, (PByte(Header) + Header.pFiles)^, Length(Files) * SizeOf(Char));
      GlobalUnlock(Drop);
      frmMain.Perform(WM_DROPFILES, WPARAM(Drop), 0);
    end;
    Deadline := GetTickCount64 + 3000;
    repeat
      Application.ProcessMessages;
      Sleep(10);
    until Probe.PromptSeen or (GetTickCount64 >= Deadline);
    Require(Probe.PromptSeen, 'File drop did not ask to import into the selected collection');
    Require(Probe.SawWritePage=(Reply=mrYes),'Import preview and commit did not share the same window');
    var Offer:=frmMain.FindComponent('pnCompressionOffer') as TPanel;
    if Reply=mrYes then
    begin
      Require(Assigned(Offer) and Offer.Visible and frmMain.Enabled,'Committed Explorer import has no nonmodal compression offer');
      TButton(frmMain.FindComponent('btnCompressArrivalsLater')).Click;
      frmMain.RefreshCollectionCompressionOffer;
      Require(not Offer.Visible,'Postponed import compression reopened itself');
    end
    else Require(not Assigned(Offer) or not Offer.Visible,'Declined file drop offered compression');
  end;

begin
  RequireIsolatedRegression;
  Require((GetWindowLongPtr(frmMain.Handle, GWL_EXSTYLE) and WS_EX_ACCEPTFILES) <> 0,
    'The catalogue window is not registered for Windows file drops');
  Folder := TPath.Combine(Settings.AppPath, 'file-drop');
  ForceDirectories(Folder);
  First := TPath.Combine(Folder, 'Книга с пробелами.txt');
  Second := TPath.Combine(Folder, 'Вторая книга.txt');
  TFile.WriteAllText(First, DupeString('Первая тестовая книга. Текст должен читаться по ссылке после перемещения файла.' +
    sLineBreak, 240), TEncoding.UTF8);
  TFile.WriteAllText(Second, 'Вторая тестовая книга.', TEncoding.UTF8);
  FirstHash := THashSHA2.GetHashStringFromFile(First);
  SecondHash := THashSHA2.GetHashStringFromFile(Second);
  Require(VarToStr(Catalog.GetProperty(PROP_COMPRESSION_PREFERENCES))='', 'Explorer fixture is not fresh');
  frmMain.QueueCollectionCompressionOffer(Catalog.CollectionID);
  Require(not Assigned(frmMain.FindComponent('pnCompressionOffer')), 'Fresh collection received a compression offer');
  var CompressionOptions:=Default(TBookCompressionOperationOptions);
  CompressionOptions.Profile:='economy'; CompressionOptions.Grayscale:=True;
  CompressionOptions.ReviewResults:=True; CompressionOptions.WorkRoot:=Settings.AppPath+'compression-work';
  RememberCollectionCompressionWork(TPath.Combine(Settings.DataPath,'compression-work.ini'),Catalog,CompressionOptions);
  Probe := TFileDropPromptProbe.Create;
  Probe.SkipDuplicates := True;
  Watch := TTimer.Create(nil);
  SavedDialogs := UseLatestCommonDialogs;
  SavedDirectory := GetCurrentDir;
  LaunchDirectory := TPath.Combine(Folder,'outside-profile');
  ForceDirectories(LaunchDirectory);
  try
    Require(SetCurrentDir(LaunchDirectory),'Could not simulate an Explorer launch directory');
    UseLatestCommonDialogs := False;
    Watch.Interval := 30;
    Watch.OnTimer := Probe.Poll;
    DropFiles(TArray<string>.Create(First),mrNo);
    Require(Length(Catalog.CaptureLocalBooks) = 0, 'A declined drop changed the catalogue');
    DropFiles(TArray<string>.Create(First, Second),mrYes,True);
    Require(Length(Catalog.CaptureLocalBooks) = 2, 'The accepted drop did not import both books');
    Require(Length(OtherCatalog.CaptureLocalBooks) = 0, 'The drop changed a different collection');
    var ImportedFolder := TPath.Combine(Catalog.CollectionRoot,'HomeLibre-local-books');
    Require(Length(TDirectory.GetFiles(ImportedFolder,'*.txt')) = 2,
      'Imported copies were not written to the collection root');
    Require(not DirectoryExists(TPath.Combine(LaunchDirectory,'HomeLibre-local-books')),
      'Imported copies were written relative to the process launch directory');
    Require((THashSHA2.GetHashStringFromFile(First) = FirstHash) and
      (THashSHA2.GetHashStringFromFile(Second) = SecondHash), 'A drop changed its source books');
    LinkedArchive := TPath.Combine(Folder,'Сборник.zip');
    var Zip := TZipFile.Create;
    try
      Zip.Open(LinkedArchive,zmWrite);
      Zip.Add(Second,'Тексты/Вторая книга.txt');
      Zip.Add(Second,'Тексты/Третья книга.txt');
    finally Zip.Free; end;
    var ArchiveHash := THashSHA2.GetHashStringFromFile(LinkedArchive);
    Probe.KeepSource := True;
    Probe.SkipDuplicates := False;
    Probe.BadSource := TPath.Combine(Folder,'Ошибка — книга.fb2');
    TFile.WriteAllText(Probe.BadSource,'<FictionBook><body>'+#0+'</body>',TEncoding.UTF8);
    DropFiles([First, LinkedArchive, Probe.BadSource],mrYes,True);
    Require(Probe.ImportIssues.Contains(Probe.BadSource) and not Probe.ImportIssues.Contains(LinkedArchive),
      'The import log did not associate a failed file with its own full path: '+Probe.ImportIssues);
    Probe.BadSource := '';
    var Recheck := Default(TBookImportOptions);
    Recheck.Sources := [First,Second,LinkedArchive];
    Recheck.DuplicateMode := idmPathOnly;
    var LinkedScan := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Recheck);
    try
      LinkedScan.Start;
      LinkedScan.WaitFor;
      Require((LinkedScan.Found=3) and (LinkedScan.Duplicates=2) and (LinkedScan.ErrorMessage=''),
        'Known paths must cover both the linked file and the ZIP but not an earlier managed copy');
      for var Item in LinkedScan.Files do
        Require(Item.KnownPath<>SameFileName(Item.Path,Second),'Wrong source skipped in linked folder');
    finally LinkedScan.Free; end;
    var LinkedCount := 0;
    for var Entry in Catalog.CaptureLocalBooks do
      if Entry.Book.IsLinkedSource then
      begin
        Inc(LinkedCount);
        var Source := Entry.Book.GetBookFileName;
        var Expected := FirstHash;
        if SameFileName(Source,LinkedArchive) then
        begin
          Expected := SecondHash;
          if Entry.Book.FileName.Contains('Третья книга') then ArchiveBook := Entry.Book;
        end
        else
        begin
          Require(SameFileName(Source,First),'Linked book did not retain its absolute source path');
          LooseBook := Entry.Book;
        end;
        var Prepared := PrepareReaderFile(Entry.Book,True);
        Require(THashSHA2.GetHashStringFromFile(Prepared)=Expected,'Reader changed the linked payload');
        Prepared := PrepareConversionSource(Entry.Book,nil,'.epub',True,False,nil);
        Require(THashSHA2.GetHashStringFromFile(Prepared)=Expected,'Export preparation changed the linked payload');
        if SameFileName(Source,First) then
        begin
          TFile.Move(First,First+'.moved');
          try
            var Rejected := False;
            try PrepareReaderFile(Entry.Book,True);
            except on E: EFileNotFoundException do
              Rejected := E.Message.Contains('Не найден исходный файл') and E.Message.Contains(First);
            end;
            Require(Rejected,'A missing linked source was resolved silently or had the wrong error');
          finally TFile.Move(First+'.moved',First); end;
        end;
      end;
    Require((LinkedCount=3) and (Length(Catalog.CaptureLocalBooks)=5),
      'The import did not store separate stable identities for linked and copied books');
    Require(Length(TDirectory.GetFiles(ImportedFolder))=2,'Linked import wrote unnecessary copies');
    Require((THashSHA2.GetHashStringFromFile(First)=FirstHash) and
      (THashSHA2.GetHashStringFromFile(LinkedArchive)=ArchiveHash),'Linked import changed the original files');
    Writeln('PASS Explorer links loose and archived books without copying and reports the unavailable original');
    Writeln('PASS Explorer import offers compression only after accepted imports; Later leaves original files intact');

    Require(SystemDB.AddGroup('Linked book relocation'),'Could not create the linked book group');
    GroupID:=MHL_INVALID_ID;
    Groups:=SystemDB.GetGroupIterator;
    while Groups.Next(Group) do if Group.Text='Linked book relocation' then GroupID:=Group.GroupID;
    Groups:=nil;
    Require(GroupID<>MHL_INVALID_ID,'The linked book group is missing');
    Catalog.SetProgress(LooseBook.BookKey,42);
    Catalog.SetAnnotation(LooseBook.BookKey,'Saved annotation');
    Catalog.AddBookToGroup(LooseBook.BookKey,GroupID);
    MovedFile:=TPath.Combine(LaunchDirectory,'Перенесённая книга.txt');
    TFile.Move(First,MovedFile);
    begin
      frmMain.pgControl.ActivePage := frmMain.tsByAuthor;
      var RelinkProbe := TBookRelinkPromptProbe.Create;
      var Tree := frmMain.tvBooksA;
      var Node := Tree.AddChild(nil);
      var Displayed: PBookRecord := Tree.GetNodeData(Node);
      try
        Displayed^ := LooseBook;
        Displayed^.NodeType := ntBookInfo;
        Tree.ClearSelection;
        Tree.FocusedNode := Node;
        Tree.Selected[Node] := True;
        Watch.OnTimer := RelinkProbe.Poll;
        RelinkProbe.Deadline := GetTickCount64 + 10000;
        Watch.Enabled := True;
        frmMain.ReadBookExecute(nil);
        Require(RelinkProbe.PromptSeen and RelinkProbe.PickerSeen and
          SameFileName(ExcludeTrailingPathDelimiter(RelinkProbe.Folder), ExcludeTrailingPathDelimiter(Folder)),
          Format('Missing-file dialog: prompt=%d picker=%d caption="%s" folder="%s" expected="%s"',
            [Ord(RelinkProbe.PromptSeen), Ord(RelinkProbe.PickerSeen), RelinkProbe.LastCaption, RelinkProbe.Folder, Folder]));
        Catalog.GetBookRecord(LooseBook.BookKey, Current, False);
        Require(SameFileName(Current.GetBookFileName, First), 'Cancelling the picker changed the source path');
        Writeln('PASS a missing linked file offers relinking in the last source folder and cancellation keeps its path');

        ReaderReport := TPath.Combine(Settings.AppPath, 'relinked-reader.ini');
        OldBuiltinReader := Settings.UseBuiltinReaderByDefault;
        OldReaderMode := GetEnvironmentVariable('HLRU_SESSION_TEST_MODE');
        OldReaderReport := GetEnvironmentVariable('HLRU_READER_TEST_REPORT');
        Settings.UseBuiltinReaderByDefault := True;
        SetEnvironmentVariable('HLRU_SESSION_TEST_MODE','render');
        SetEnvironmentVariable('HLRU_READER_TEST_REPORT',PChar(ReaderReport));
        try
          RelinkProbe.PromptSeen := False;
          RelinkProbe.PickerSeen := False;
          RelinkProbe.NewFileName := MovedFile;
          RelinkProbe.Deadline := GetTickCount64 + 10000;
          Watch.Enabled := True;
          frmMain.ReadBookExecute(nil);
          Watch.Enabled := False;
          Require(RelinkProbe.PromptSeen and RelinkProbe.PickerSeen, 'The replacement picker was not accepted');
          Catalog.GetBookRecord(LooseBook.BookKey, Current, True);
          Require((Current.LibID = LooseBook.LibID) and SameFileName(Current.GetBookFileName, MovedFile) and
            (Current.Progress = 42) and (Current.Annotation = 'Saved annotation'),
            'The replacement picker did not save the path or discarded personal data');
          var Deadline := GetTickCount64 + 25000;
          while not FileExists(ReaderReport) and (GetTickCount64 < Deadline) do
          begin Application.ProcessMessages; CheckSynchronize(5); Sleep(10); end;
          Require(FileExists(ReaderReport), 'Choosing the replacement did not launch the built-in reader');
          var Report := TMemIniFile.Create(ReaderReport, TEncoding.UTF8);
          try
            Require((Report.ReadString('Reader','error','missing') = '') and
              (Report.ReadInteger('Reader','pages',0) = 5) and
              (Cardinal(Report.ReadInteger('Reader','pid',0)) <> GetCurrentProcessID) and
              Report.ReadString('Reader','caption','').Contains(LooseBook.Title),
              'The reader did not render the replacement book: '+Report.ReadString('Reader','error','missing'));
          finally Report.Free; end;
          Writeln('PASS choosing a replacement in the missing-file dialog opens that book in the independent reader');
        finally
          Settings.UseBuiltinReaderByDefault := OldBuiltinReader;
          SetEnvironmentVariable('HLRU_SESSION_TEST_MODE',PChar(OldReaderMode));
          SetEnvironmentVariable('HLRU_READER_TEST_REPORT',PChar(OldReaderReport));
        end;
      finally
        Watch.Enabled := False;
        Watch.OnTimer := Probe.Poll;
        RelinkProbe.Free;
        Tree.DeleteNode(Node);
      end;
    end;
    Catalog.GetBookRecord(LooseBook.BookKey,Current,True);
    Require((Current.LibID=LooseBook.LibID) and Current.IsLinkedSource and
      SameFileName(Current.GetBookFileName,MovedFile) and
      (Current.Annotation='Saved annotation') and
      (ReaderHistoryName(Current,'')=ReaderHistoryName(LooseBook,'')) and
      (THashSHA2.GetHashStringFromFile(PrepareReaderFile(Current,True))=FirstHash),
      'Relinking a moved loose file changed its identity, progress, annotation, or text');
    var CatalogDB:=TSQLiteDatabase.CreateReadOnly(SystemDB.GetCollectionInfo(Catalog.CollectionID).DBFileName);
    try
      Require(CatalogDB.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE BookID=? AND SearchFolder=MHL_UPPER(?)',
        [LooseBook.BookKey.BookID,ExtractFilePath(MovedFile)])=1,'Relinking left the search path index stale');
    finally CatalogDB.Free; end;
    SystemDB.GetBookRecord(LooseBook.BookKey,Current);
    Require((Current.LibID=LooseBook.LibID) and SameFileName(Current.GetBookFileName,MovedFile) and
      (Current.Progress>0) and (Current.Annotation='Saved annotation'),
      'The group card did not retain its personal data and update its locator');
    var Rejected:=False;
    try SystemDB.RelinkLocalBookSource(LooseBook,MovedFile);
    except on E: EInvalidOperation do Rejected:=E.Message.Contains('изменилась'); end;
    Require(Rejected,'A stale catalogue card changed the already moved link');

    MovedArchive:=TPath.Combine(LaunchDirectory,'Перенесённый сборник.zip');
    WrongArchive:=TPath.Combine(LaunchDirectory,'Неполный сборник.zip');
    TFile.Move(LinkedArchive,MovedArchive);
    Zip:=TZipFile.Create;
    try
      Zip.Open(WrongArchive,zmWrite);
      Zip.Add(Second,'Тексты/Третья книга.txt');
    finally Zip.Free; end;
    Rejected:=False;
    try SystemDB.RelinkLocalBookSource(ArchiveBook,WrongArchive);
    except on E: EReadError do Rejected:=E.Message.Contains('нет файла'); end;
    Require(Rejected,'A replacement archive without all linked entries was accepted');
    Catalog.GetBookRecord(ArchiveBook.BookKey,Current,False);
    Require(SameFileName(Current.GetBookFileName,LinkedArchive),'Invalid archive changed the catalogue locator');
    SystemDB.RelinkLocalBookSource(ArchiveBook,MovedArchive);
    var MemberCount:=0;
    for var Entry in Catalog.CaptureLocalBooks do
      if Entry.Book.IsLinkedSource and (Entry.Book.BookKey.BookID<>LooseBook.BookKey.BookID) then
      begin
        Inc(MemberCount);
        Require(SameFileName(Entry.Book.GetBookFileName,MovedArchive) and (Entry.Book.InsideNo=-1) and
          (THashSHA2.GetHashStringFromFile(PrepareReaderFile(Entry.Book,True))=SecondHash),
          'Relinking an archive did not restore a sibling by its exact member path');
      end;
    Require((MemberCount=2) and (THashSHA2.GetHashStringFromFile(MovedArchive)=ArchiveHash),
      'Relinking changed the original archive or lost a record');
    Writeln('PASS linked book relocation preserves progress and group data and validates all archive members');
  finally
    SetCurrentDir(SavedDirectory);
    UseLatestCommonDialogs := SavedDialogs;
    Watch.Free;
    Probe.Free;
  end;
  Writeln('PASS Windows file-drop message and book list confirm the destination, support cancellation and import multiple books');
end;

procedure CheckCalibreScanScope(const Catalog: IBookCollection; const Parent: string);
var LibraryDir, AuthorDir, BookDir, Attachments, Trash, Notes, Book, Image, Ordinary: string;

  procedure CheckPaths(const Source: string; const Expected: TArray<string>);
  var Options: TBookImportOptions; Manual: TBookImportScan; Live: TLiveFolderCheck;
    FoundManual, FoundLive: Boolean;
  begin
    Options := Default(TBookImportOptions);
    Options.Recursive := True;
    Options.Sources := [Source];
    Manual := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
    Live := nil;
    try
      Manual.Start;
      Live := TLiveFolderCheck.Create(Source);
      Manual.WaitFor;
      Live.WaitFor;
      Require((Manual.ErrorMessage='') and (Live.ErrorMessage='') and Live.Snapshot.Complete,
        'Could not scan '+Source+' '+Manual.ErrorMessage+' '+Live.ErrorMessage);
      Require((Manual.Found=Length(Expected)) and (Length(Live.Snapshot.Files)=Length(Expected)),
        Format('Wrong Calibre scope %s: expected %d, manual %d, watched %d',
          [Source,Length(Expected),Manual.Found,Length(Live.Snapshot.Files)]));
      for var Path in Expected do
      begin
        FoundManual := False;
        FoundLive := False;
        for var FileItem in Manual.Files do
          if SameFileName(FileItem.Path,Path) then FoundManual := True;
        for var FileItem in Live.Snapshot.Files do
          if SameFileName(FileItem.Path,Path) then
          begin
            FoundLive := True;
            Require((FileItem.MetadataRevision<>'')=SameFileName(Path,Book),
              'Calibre metadata attached to the wrong file '+Path);
          end;
        Require(FoundManual and FoundLive,'Missing manual or watched file '+Path);
      end;
    finally
      Live.Free;
      Manual.Free;
    end;
  end;
begin
  LibraryDir := Parent+'Библиотека\';
  AuthorDir := LibraryDir+'Автор\';
  BookDir := AuthorDir+'Книга (202)\';
  Attachments := BookDir+'data\extra\';
  Trash := LibraryDir+'.caltrash\books\202\';
  Notes := LibraryDir+'.calnotes\resources\';
  Book := BookDir+'Рассказ.txt';
  Image := LibraryDir+'Иллюстрации\cover.jpg';
  Ordinary := Parent+'data\Обычная книга.txt';
  for var Dir in TArray<string>.Create(Attachments,Trash,Notes,ExtractFileDir(Image),ExtractFileDir(Ordinary)) do
    ForceDirectories(Dir);
  for var Path in TArray<string>.Create(Book,Image,Ordinary,LibraryDir+'metadata.db',
    BookDir+'cover.jpg',BookDir+'metadata.opf',Attachments+'Map.txt',Trash+'Deleted.txt',Notes+'Note.txt') do
    TFile.WriteAllText(Path,ExtractFileName(Path),TEncoding.UTF8);
  CheckPaths(LibraryDir,[Book,Image]);
  CheckPaths(Parent,[Book,Image,Ordinary]);
  CheckPaths(AuthorDir,[Book]);
  CheckPaths(BookDir,[Book]);
  CheckPaths(Attachments,nil);
  CheckPaths(Trash,nil);
  CheckPaths(Notes,nil);
  var Selected := Default(TBookImportOptions);
  Selected.Sources := [BookDir+'cover.jpg',Image,Trash+'Deleted.txt',Notes+'Note.txt',Book];
  var Scan := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Selected);
  try
    Scan.Start;
    Scan.WaitFor;
    Require((Scan.ErrorMessage='') and (Scan.Found=2) and SameFileName(Scan.Files[0].Path,Image) and
      SameFileName(Scan.Files[1].Path,Book),'Selection of individual files bypassed Calibre filters');
  finally Scan.Free; end;
  Writeln('PASS manual and live scans respect Calibre boundaries above, inside and below a library');
end;

procedure CheckLooseFileOpenErrors(const Path: string);
var Book: TBookRecord; Locked: TFileStream; Source: TStream; Reason: string;
begin
  Book := Default(TBookRecord);
  Book.Folder := ExtractFilePath(Path);
  Book.FileName := ChangeFileExt(ExtractFileName(Path),'');
  Book.FileExt := ExtractFileExt(Path);
  Locked := TFileStream.Create(Path,fmOpenRead or fmShareExclusive);
  try
    for var Method := 0 to 1 do
    begin
      Reason := '';
      try
        if Method=0 then Source:=Book.GetBookStream(True)
        else Source:=OpenRawBookSource(Book);
        Source.Free;
      except
        on E: Exception do Reason:=E.Message;
      end;
      Require(Reason.Contains('занят') and Reason.Contains(ExtractFileName(Path)),
        'Locked book incorrectly reported missing: '+Reason);
    end;
  finally Locked.Free; end;
  Source:=Book.GetBookStream(True);
  try Require(Source.Size>0,'Released book did not reopen'); finally Source.Free; end;
  Book.FileName:='deliberately-absent';
  Reason:='';
  try
    Source:=Book.GetBookStream(True);
    Source.Free;
  except
    on E: Exception do Reason:=E.Message;
  end;
  Require(Reason.Contains('не найден') and Reason.Contains(Book.FileName),
    'Missing book was not reported accurately: '+Reason);
  Writeln('PASS locked and absent books have distinct diagnostics and a released book reopens');
end;

procedure CheckMixedImportFailures(const Catalog: IBookCollection; const GoodPath: string);
var Options: TBookImportOptions; Scan: TBookImportScan; Locked: TFileStream;
  Unknown, EmptyPath: string;
begin
  Options:=Default(TBookImportOptions);
  Unknown:=GoodPath+'.unknown';
  TFile.WriteAllText(Unknown,'Valid book with renamed extension',TEncoding.UTF8);
  Options.Sources:=[Unknown,GoodPath,GoodPath+'.missing'];
  for var I:=1 to 35 do
  begin
    EmptyPath:=GoodPath+'.'+IntToStr(I)+'.txt';
    TFile.WriteAllBytes(EmptyPath,nil);
    Options.Sources:=Options.Sources+[EmptyPath];
  end;
  Locked:=TFileStream.Create(Unknown,fmOpenRead or fmShareExclusive);
  try
    Scan:=TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
    try
      Scan.Start;
      Scan.WaitFor;
      Require((Scan.ErrorMessage='') and (Scan.Found=1) and SameFileName(Scan.Files[0].Path,GoodPath),
        'One inaccessible file aborted the whole preview: '+Scan.ErrorMessage);
      Require((Scan.WarningCount=37) and (Scan.Warnings.Count=37) and SameFileName(Scan.Warnings[0].Path,Unknown) and
        Scan.Warnings[0].Reason.Contains('занят') and SameFileName(Scan.Warnings[1].Path,GoodPath+'.missing') and
        Scan.Warnings[1].Reason.Contains('не найдены') and Scan.Warnings[2].Reason.Contains('пуст'),
        'Preview did not report separate causes for unreadable, missing and empty files');
    finally Scan.Free; end;
    var Form:=TfrmBookImport.CreateForCollection(nil,SystemDB.GetCollectionInfo(Catalog.CollectionID),Options.Sources);
    try
      var Start:=Form.FindComponent('ScanImport') as TButton;
      var Problems:=Form.FindComponent('ImportScanProblems') as TButton;
      Start.OnClick(Start);
      var Deadline:=GetTickCount64+10000;
      while not Problems.Visible and (GetTickCount64<Deadline) do
      begin Application.ProcessMessages; CheckSynchronize(0); Sleep(5); end;
      Require(Problems.Visible and (Pos('37',Problems.Caption)>0) and
        (Problems.Top+Problems.Height<=Problems.Parent.ClientHeight),
        'The preview clipped the report button or displayed a truncated total');
      var Selection:=Form.SelectedFiles;
      Require((Length(Selection)=1) and SameFileName(Selection[0],GoodPath),
        'A warning disabled selection of the good file');
      Problems.OnClick(Problems);
      var Report:=Form.FindComponent('BookImportScanReport') as TImportIssuesForm;
      Require(Assigned(Report) and Report.Visible and Assigned(Report.FindComponent('CopyImportReport')),
        'The preview report was not available for copying');
      var Details:=Report.ReportText(False);
      var Rows:=Report.FindComponent('ImportIssueList') as TListView;
      Require((Rows.Items.Count=37) and Details.Contains(Unknown) and Details.Contains(EmptyPath) and
        Details.Contains('занят') and Details.Contains('пуст'),'The import report was truncated or lost the reason');
      Rows.Items[0].Selected:=True;
      Rows.Items[36].Selected:=True;
      Report.Perform(CM_UPDATEACTIONS,0,0);
      Require(Report.ReportText(True)=Unknown+sLineBreak+EmptyPath+sLineBreak,
        'Selected paths include unrelated files: '+Report.ReportText(True)+' expected '+Unknown+' and '+EmptyPath);
      Require(not (Report.FindComponent('ShowImportSource') as TButton).Enabled,
        Format('Multiple rows offered single-file reveal. Count=%d, panel=%s',
          [Rows.SelCount,(Report.FindComponent('ImportIssueDetails') as TMemo).Text]));
      Rows.Items[0].Selected:=False;
      Report.Perform(CM_UPDATEACTIONS,0,0);
      Require((Report.ReportText(True)=EmptyPath+sLineBreak) and
        (Report.FindComponent('ShowImportSource') as TButton).Enabled,'Single-file reveal does not target the selected row');
      Start.OnClick(Start);
      Require(not Report.Visible,'A new scan kept a stale report open');
    finally Form.Free; end;
  finally Locked.Free; end;
  Options.Sources:=[Unknown,GoodPath];
  Scan:=TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
  try
    Scan.Start;
    Scan.WaitFor;
    Require((Scan.ErrorMessage='') and (Scan.Found=2) and (Scan.Warnings.Count=0),
      'Released file with a non-standard extension was not retried');
  finally Scan.Free; end;
  Writeln('PASS import preview isolates a locked unknown input, lists causes and retries after release');
end;

procedure CheckLargeLinkedComics(const Catalog: IBookCollection; const Root: string);
var
  Image: Vcl.Graphics.TBitmap;
  JPEG: TJPEGImage;
  Page, ZipBytes: TMemoryStream;
  Zip: TZipFile;
  OriginalOffset, LargeDirectoryOffset: UInt32;
  Files: TArray<string>;
  Options: TBookImportOptions;
  Scan: TBookImportScan;
  Worker: TImportLocalBookThread;
  Book: TBookRecord;
  Count: Integer;
  Session: TReaderSessionRequest;
  Raster: TReaderRaster;
begin
  Page := TMemoryStream.Create;
  ZipBytes := TMemoryStream.Create;
  Image := Vcl.Graphics.TBitmap.Create;
  JPEG := TJPEGImage.Create;
  Zip := TZipFile.Create;
  try
    Image.SetSize(24,32);
    Image.Canvas.Brush.Color := clBlue;
    Image.Canvas.FillRect(Rect(0,0,24,32));
    JPEG.Assign(Image);
    JPEG.SaveToStream(Page);
    Zip.Open(ZipBytes,zmWrite);
    Page.Position := 0;
    Zip.Add(Page,'01.jpg');
    Page.Position := 0;
    Zip.Add(Page,'02.jpg');
    Zip.Close;

    // Leave the image data in place and move the central directory beyond
    // 2 GiB. The hole uses no disk space and the image entries stay small.
    ZipBytes.Position := ZipBytes.Size-6;
    ZipBytes.ReadBuffer(OriginalOffset,SizeOf(OriginalOffset));
    ZipBytes.Position := ZipBytes.Size-6;
    LargeDirectoryOffset := $80010000;
    ZipBytes.WriteBuffer(LargeDirectoryOffset,SizeOf(LargeDirectoryOffset));
    Files := [TPath.Combine(Root,'large comic.cbz'), TPath.Combine(Root,'large comic archive.zip')];
    for var Path in Files do
    begin
      var FileStream := TFileStream.Create(Path,fmCreate);
      try
        var BytesReturned: DWORD;
        Require(DeviceIoControl(FileStream.Handle,FSCTL_SET_SPARSE,nil,0,nil,0,BytesReturned,nil),
          'The native test volume must support sparse files');
        ZipBytes.Position := 0;
        FileStream.CopyFrom(ZipBytes,OriginalOffset);
        FileStream.Position := LargeDirectoryOffset;
        FileStream.CopyFrom(ZipBytes,ZipBytes.Size-OriginalOffset);
      finally FileStream.Free; end;
    end;
  finally
    Zip.Free; JPEG.Free; Image.Free; ZipBytes.Free; Page.Free;
  end;

  Options := Default(TBookImportOptions);
  Options.Sources := Files;
  Options.DuplicateMode := idmPathOnly;
  Scan := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
  try
    Scan.Start;
    Scan.WaitFor;
    Require((Scan.ErrorMessage='') and (Scan.Found=2), 'Large linked comics were omitted from the preview');
  finally Scan.Free; end;

  Worker := TImportLocalBookThread.Create(Catalog.CollectionID,Files,True);
  try
    TOORun(Worker);
    Require(Worker.Success and Worker.CommittedChanges, 'Large linked comics were rejected during import');
  finally Worker.Free; end;

  Count := 0;
  for var Entry in Catalog.CaptureLocalBooks do
  begin
    Book := Entry.Book;
    for var Path in Files do
      if SameFileName(Book.GetBookFileName,Path) then
      begin
        Inc(Count);
        Require(Book.IsLinkedSource and (Book.GetBookFormat=bfRaw) and
          (Book.Size=TFile.GetSize(Path)) and (Book.Size>MaxInt),
          'A large comic lost its original link or exact 64-bit size');
        if SameText(Book.FileExt,'.cbz') then
        begin
          Session := CreateReaderSession(TPath.Combine(Root,'large-comic-sessions'),Book,
            'large-linked-comic',TPath.Combine(Root,'large-comic-reader.ini'));
          try
            Require((Session.Book.Size=Book.Size) and SameFileName(Session.SourceFile,Path),
              'The reader session rejected or truncated the catalogue size');
            var RequestJSON := TJSONObject.ParseJSONValue(TFile.ReadAllText(Session.RequestFile,TEncoding.UTF8));
            try
              var Locator := TJSONObject(RequestJSON).GetValue<TJSONObject>('book');
              Require((Locator.GetValue<Integer>('size')=0) and (Locator.GetValue<Int64>('size64')=Book.Size),
                'The reader request is incompatible with clients that require a 32-bit size');
            finally RequestJSON.Free; end;
            Require(SameFileName(PrepareReaderFile(Session.Book,True),Path),
              'Opening the linked CBZ should use the original file');
            Raster := TReaderRaster.Create(Path,200);
            try
              Require(Raster.PageCount=2, 'The large linked CBZ lost its pages');
              Raster.PreparePage(1,False,200);
              Require(Raster.PageSize(1).Y>0, 'The last page of the linked CBZ did not open');
            finally Raster.Free; end;
          finally RemoveReaderSessionFiles(Session); end;
        end;
      end;
  end;
  Require(Count=Length(Files), 'A large comic was omitted or imported more than once');
  Writeln('PASS linked comics above 2 GiB retain their original paths and 64-bit sizes, and the CBZ opens in the reader');
end;

procedure TestUnifiedBookImport(const Catalog: IBookCollection);
var
  Root, Nested, Other, First, Alias, Edition, PackedFile, Copied: string;
  Options: TBookImportOptions;
  Scan: TBookImportScan;
  Worker: TImportLocalBookThread;
  FromName, WithOpf, Unmatched, ParsedAuthor, ParsedTitle, SourceHash: string;
  Matched, Preserved, Kept, InvalidMask: Boolean;
begin
  RequireIsolatedRegression;
  Root := TPath.Combine(Settings.AppPath,'unified-import');
  Nested := TPath.Combine(Root,'books');
  Other := TPath.Combine(Root,'other');
  ForceDirectories(Nested);
  ForceDirectories(Other);
  ForceDirectories(TPath.Combine(Root,'.caltrash'));
  First := TPath.Combine(Nested,'first.txt');
  Alias := TPath.Combine(Other,'alias.txt');
  Edition := TPath.Combine(Other,'another edition.txt');
  PackedFile := TPath.Combine(Nested,'manual.FB2.ZIP');
  Copied := TPath.Combine(Root,'book copied earlier.txt');
  TFile.WriteAllText(First,'Identical contents',TEncoding.UTF8);
  TFile.Copy(First,Alias);
  TFile.WriteAllText(Edition,'Different contents',TEncoding.UTF8);
  TFile.WriteAllText(Copied,'Already in the catalogue',TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(Nested,'metadata.opf'),'<package/>',TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(TPath.Combine(Root,'.caltrash'),'deleted.txt'),'Do not import');
  var Archive := TZipFile.Create;
  try
    Archive.Open(PackedFile,zmWrite);
    Archive.Add(First,'chapter.txt');
  finally
    Archive.Free;
  end;
  Worker := TImportLocalBookThread.Create(Catalog.CollectionID,[Copied]);
  try
    Worker.Start;
    Worker.WaitFor;
    Require(Worker.CommittedChanges,'Could not seed the managed-copy baseline');
  finally
    Worker.Free;
  end;
  Options := Default(TBookImportOptions);
  Options.Sources := [Root,Other,First];
  Options.Recursive := True;
  Scan := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
  try
    Scan.Start;
    Scan.WaitFor;
    Require(Scan.ErrorMessage='','Import scan failed: '+Scan.ErrorMessage);
    Require((Scan.Found=5) and (Scan.Duplicates=2),'Preview must skip identical bytes and the previously copied input');
    Require(Scan.Examined=7,'The examined count must include ignored formats and explicit file visits');
    for var BookFile in Scan.Files do
      if SameFileName(BookFile.Path,Edition) then
        Require(not BookFile.Duplicate,'The preview discarded an equally sized different edition');
  finally
    Scan.Free;
  end;
  Options.Filter := iffInclude;
  Options.Extensions := ParseImportExtensions('*.FB2.ZIP');
  Scan := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
  try
    Scan.Start;
    Scan.WaitFor;
    Require((Scan.ErrorMessage='') and (Scan.Found=1) and SameFileName(Scan.Files[0].Path,PackedFile),
      'Compound extension filter included the wrong files');
    Require(Scan.Examined=7,'The examined count must advance for files excluded by a narrow filter');
  finally
    Scan.Free;
  end;
  Options.Filter := iffExclude;
  Options.Recursive := False;
  Options.Sources := [Root,Nested];
  Scan := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
  try
    Scan.Start;
    Scan.WaitFor;
    Require((Scan.ErrorMessage='') and (Scan.Found=2) and (Scan.Duplicates=1),
      'Non-recursive exclusions did not respect multiple explicitly selected folders');
    Require(Scan.Examined=4,'The examined count included files in skipped folders');
  finally
    Scan.Free;
  end;
  Writeln('PASS unified import handles overlapping folders, filter masks, copies, distinct content and calibre trash');
  var ManagedPath := Catalog.CaptureLocalBooks[0].Book.GetBookFileName;
  for var Mode in [idmPathOnly,idmPathAndContent,idmAddAll] do
  begin
    Options := Default(TBookImportOptions);
    Options.DuplicateMode := Mode;
    Options.Sources := [First,Alias,Copied,ManagedPath,First];
    Scan := TBookImportScan.Create(SystemDB.GetCollectionInfo(Catalog.CollectionID),Options);
    try
      Scan.Start;
      Scan.WaitFor;
      Require((Scan.ErrorMessage='') and (Scan.Found=4), 'The same input path must be enumerated once');
      case Mode of
        idmPathOnly: Require(Scan.Duplicates=1,'Path matching skipped an identical file in a different folder');
        idmPathAndContent: Require(Scan.Duplicates=3,'Identical content no longer filtered on request');
        idmAddAll: Require((Scan.Duplicates=0) and (Scan.CatalogRows=0),'Add all checked or excluded files');
      end;
      for var Item in Scan.Files do
        Require(Item.KnownPath=((Mode<>idmAddAll) and SameFileName(Item.Path,ManagedPath)),
          'The preview confuses matching paths with identical content');
    finally Scan.Free; end;
  end;
  Writeln('PASS import distinguishes known paths, byte-identical copies and unfiltered selection');
  CheckLooseFileOpenErrors(First);
  CheckCalibreScanScope(Catalog,Root+'\scope\');
  CheckMixedImportFailures(Catalog,First);

  var ReversePattern := TImportFileNamePattern.Parse('{title} - {author}');
  Require(ReversePattern.TryMatch('Одна глава - другая - Иван Петров',ParsedAuthor,ParsedTitle) and
    (ParsedAuthor='Иван Петров') and (ParsedTitle='Одна глава - другая'),
    'The reverse filename mask did not preserve the separator in the title');
  InvalidMask := False;
  try
    TImportFileNamePattern.Parse('{author} — {author}');
  except
    on E: EArgumentException do InvalidMask := True;
  end;
  Require(InvalidMask,'An invalid filename mask was accepted');

  FromName := TPath.Combine(Nested,'Иван Петров — Письма — выпуск первый.txt');
  WithOpf := TPath.Combine(Nested,'Иван Петров — Лишнее название.txt');
  Unmatched := TPath.Combine(Nested,'Без разделителя.txt');
  TFile.WriteAllText(FromName,'Filename fixture',TEncoding.UTF8);
  TFile.WriteAllText(WithOpf,'Companion fixture',TEncoding.UTF8);
  TFile.WriteAllText(Unmatched,'Unmatched filename fixture',TEncoding.UTF8);
  TFile.WriteAllText(ChangeFileExt(WithOpf,'.opf'),
    '<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">'+
    '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'+
    '<dc:identifier id="id">urn:home-libre:filename-mask</dc:identifier>'+
    '<dc:title>Название из OPF</dc:title><dc:creator>Лев Толстой</dc:creator><dc:language>ru</dc:language>'+
    '</metadata></package>',TEncoding.UTF8);
  SourceHash := THashSHA2.GetHashStringFromFile(FromName);
  Worker := TImportLocalBookThread.Create(Catalog.CollectionID,[FromName,WithOpf,Unmatched],
    True,'{author} — {title}');
  try
    Worker.Start;
    Worker.WaitFor;
    Require(Worker.CommittedChanges,'Filename mask import did not commit');
  finally
    Worker.Free;
  end;
  Matched := False;
  Preserved := False;
  Kept := False;
  for var Entry in Catalog.CaptureLocalBooks do
  begin
    var Book := Entry.Book;
    if SameFileName(Book.GetBookFileName,FromName) then
      Matched := (Book.Title='Письма — выпуск первый') and (Book.AuthorCount=1) and
        (Book.Authors[0].LastName='Петров') and (Book.Authors[0].FirstName='Иван')
    else if SameFileName(Book.GetBookFileName,WithOpf) then
      Preserved := (Book.Title='Название из OPF') and (Book.AuthorCount=1) and
        (Book.Authors[0].LastName='Толстой')
    else if SameFileName(Book.GetBookFileName,Unmatched) then
      Kept := Book.Title='Без разделителя';
  end;
  Require(Matched and Preserved and Kept and (THashSHA2.GetHashStringFromFile(FromName)=SourceHash),
    'Filename mask did not fill missing catalogue fields, preserve OPF or leave unmatched files intact');
  Writeln('PASS filename masks fill missing title and author in the catalogue and preserve OPF and source bytes');

  var MixedArchive := TPath.Combine(Nested,'partly readable.zip');
  var UnreadableArchive := TPath.Combine(Nested,'unreadable.zip');
  Archive := TZipFile.Create;
  try
    Archive.Open(MixedArchive,zmWrite);
    var BrokenFB2 := TEncoding.UTF8.GetBytes('<FictionBook><body>'+ #0 +'</body>');
    Archive.Add(BrokenFB2,'broken.fb2');
    Archive.Add(TEncoding.UTF8.GetBytes('First readable book'),'first.txt');
    Archive.Add(TBytes(nil),'empty.txt');
    Archive.Add(TEncoding.UTF8.GetBytes('Second readable book'),'second.txt');
    Archive.Close;
    Archive.Open(UnreadableArchive,zmWrite);
    Archive.Add(BrokenFB2,'broken.fb2');
    Archive.Close;
  finally Archive.Free; end;
  var OriginalArchiveHash := THashSHA2.GetHashStringFromFile(MixedArchive);
  var ArchiveReport := TStringList.Create;
  var Progress := TImportProgressProbe.Create;
  var ImportStarted := Now;
  Worker := TImportLocalBookThread.Create(Catalog.CollectionID,[MixedArchive,UnreadableArchive],True);
  try
    Worker.OnSetComment := Progress.RecordComment;
    TOORun(Worker,False,ArchiveReport);
    Require(Worker.Success and Worker.CommittedChanges and
      ArchiveReport.Text.Contains('broken.fb2') and ArchiveReport.Text.Contains('empty.txt') and
      ArchiveReport.Text.Contains('Добавлено книг: 2. Пропущено: 2.') and
      ArchiveReport.Text.Contains('В архиве не удалось прочитать ни одной книги.'),
      'Archive results did not distinguish imported members, skipped members and archives without any readable books');
    Require((Progress.IndexOf('Обработано файлов: 0 из 2')>=0) and
      (Progress.IndexOf('Обработано файлов: 1 из 2')>=0) and
      (Progress.IndexOf('Обработано файлов: 2 из 2')>=0) and
      (Progress.IndexOf('Добавляем книгу в каталог…')<0),
      'The selected-file progress was overwritten or failed to count an unreadable input');
  finally
    Worker.Free;
    Progress.Free;
    ArchiveReport.Free;
  end;
  Writeln('PASS import progress counts completed inputs including failed archives');
  var MemberCount := 0;
  for var Entry in Catalog.CaptureLocalBooks do
  begin
    var Book := Entry.Book;
    Require(not SameFileName(Book.GetBookFileName,UnreadableArchive),'An unreadable archive left a catalogue row');
    if not SameFileName(Book.GetBookFileName,MixedArchive) then Continue;
    Inc(MemberCount);
    Require((Book.Date >= ImportStarted - 1/86400) and (Book.Date <= Now + 1/86400),
      'Archive member lost its import time on the way to the catalogue: '+BookAddedText(Book.Date));
    Require((Frac(Book.Date)=0) or (Pos(FormatDateTime('hh:nn:ss',Book.Date),BookAddedText(Book.Date))>0),
      'The catalogue hides the time of this import');
    Require(Book.IsLinkedSource and (((Book.FileName='first') and (Book.InsideNo=1)) or
      ((Book.FileName='second') and (Book.InsideNo=3))),'An archive member lost its exact source identity');
  end;
  Require((MemberCount=2) and (THashSHA2.GetHashStringFromFile(MixedArchive)=OriginalArchiveHash),
    'A damaged member blocked other books or changed the original archive');
  Writeln('PASS catalogue retains the import time of both readable archive members');
  Writeln('PASS archive import skips unreadable entries and preserves readable members and source bytes');

  var SevenZipTool := TPath.Combine(Settings.AppPath,'tools\7zip\7z.exe');
  if FileExists(SevenZipTool) then
  begin
    var SevenZipArchive := TPath.Combine(Nested,'partly readable.7z');
    var InvalidBook := TPath.Combine(Nested,'broken.fb2');
    var ValidBook := TPath.Combine(Nested,'readable.txt');
    TFile.WriteAllText(InvalidBook,'<FictionBook><body>'+#0+'</body>',TEncoding.UTF8);
    TFile.WriteAllText(ValidBook,'Readable text in a mixed 7z archive',TEncoding.UTF8);
    var Output := TMemoryStream.Create;
    try RunExternalToolToStream(SevenZipTool,['a','-t7z','-ms=off',SevenZipArchive,InvalidBook,ValidBook],Output);
    finally Output.Free; end;
    var OriginalSevenZipHash := THashSHA2.GetHashStringFromFile(SevenZipArchive);
    Worker := TImportLocalBookThread.Create(Catalog.CollectionID,[SevenZipArchive]);
    try
      TOORun(Worker);
      Require(Worker.Success and Worker.CommittedChanges,'A damaged 7z member blocked the other book');
    finally Worker.Free; end;
    var SevenZipBookCount := 0;
    for var Entry in Catalog.CaptureLocalBooks do
      if Entry.Book.GetBookFileName.EndsWith('.7z',True) then
      begin
        Inc(SevenZipBookCount);
        var Prepared := PrepareReaderFile(Entry.Book,True);
        Require(not Entry.Book.IsLinkedSource and SameFileName(Entry.Book.FileName,'readable') and
          (THashSHA2.GetHashStringFromFile(Prepared)=THashSHA2.GetHashStringFromFile(ValidBook)) and
          (THashSHA2.GetHashStringFromFile(Entry.Book.GetBookFileName)=OriginalSevenZipHash),
          'Partial import changed the identity or contents of the readable 7z member');
      end;
    Require((SevenZipBookCount=1) and (THashSHA2.GetHashStringFromFile(SevenZipArchive)=OriginalSevenZipHash),
      'Partial 7z import changed the archive or retained an unreadable member');
    Writeln('PASS 7z import keeps the readable member and reopens its exact bytes');
  end;

  CheckLargeLinkedComics(Catalog,Root);

  var RecoveryFixtures := GetEnvironmentVariable('HOMELIB_FB2_ZERO_FIXTURES');
  if RecoveryFixtures<>'' then
  begin
    var Sources: TArray<string> := [TPath.Combine(RecoveryFixtures,'damaged-images.fb2'),
      TPath.Combine(RecoveryFixtures,'trailing-padding.fb2')];
    var Titles: TArray<string> := ['Голый человек (сборник)','Спаси нас, Мария Монтанелли'];
    var Hashes: TArray<string> := [THashSHA2.GetHashStringFromFile(Sources[0]),
      THashSHA2.GetHashStringFromFile(Sources[1])];
    var Messages := TStringList.Create;
    var Reader := TReaderDocument.Create;
    Worker := TImportLocalBookThread.Create(Catalog.CollectionID,Sources,True);
    try
      TOORun(Worker,False,Messages);
      Require(Worker.Success and Worker.CommittedChanges and
        Messages.Text.Contains('Повреждённых вложений: 3') and Messages.Text.Contains('Файлов с ошибками: 0'),
        'The reported FB2 files did not import with the expected warning: '+Messages.Text);
      for var I := 0 to High(Sources) do
      begin
        var Found := False;
        for var Entry in Catalog.CaptureLocalBooks do
          if SameFileName(Entry.Book.GetBookFileName,Sources[I]) then
            Found := Entry.Book.IsLinkedSource and (Entry.Book.Title=Titles[I]);
        Require(Found,'The reported FB2 lost its title or original catalogue link');
        Reader.Load(Sources[I]);
        Writeln('TRACE reported FB2 ',ExtractFileName(Sources[I]),' images=',Reader.ImageCount,
          ' skipped=',Reader.SkippedImages,' characters=',Length(Reader.PlainText));
        if I=0 then
        begin
          // The source also refers to i_122.jpg, which has no matching binary.
          Require((Reader.SkippedImages=4) and (Reader.ImageCount=150) and (Length(Reader.PlainText)>1000000) and
            Reader.Warnings.Text.Contains('Повреждённых вложений FB2: 3'),
            'The reader lost available text or images, or failed to report all broken references');
        end
        else
          Require((Reader.SkippedImages=0) and (Reader.ImageCount=1) and (Length(Reader.PlainText)>150000),
            'Trailing padding changed text or pictures in the reported book');
        Require(THashSHA2.GetHashStringFromFile(Sources[I])=Hashes[I],'Recovered FB2 source was modified');
      end;
      Writeln('PASS reported FB2 files import and open with original bytes, preserving readable text and images');
    finally
      Worker.Free;
      Reader.Free;
      Messages.Free;
    end;
  end;
end;

type
  TLocalImportProbe = class(TImportLocalBookThread)
  private
    FCOM: Boolean;
  protected
    procedure Initialize; override;
    procedure Uninitialize; override;
  public
    Profile: string;
  end;

procedure TLocalImportProbe.Initialize;
begin FCOM:=TOOInitialize(Self,Profile); end;

procedure TLocalImportProbe.Uninitialize;
begin try inherited; finally if FCOM then CoUninitialize; end; end;

type
  TCalibreLiveFolderProbe = class(TLiveFolderApply)
  private
    FCOM: Boolean;
  protected
    procedure Initialize; override;
    procedure Uninitialize; override;
  public
    Profile: string;
  end;

procedure TCalibreLiveFolderProbe.Initialize;
begin FCOM:=TOOInitialize(Self,Profile); end;

procedure TCalibreLiveFolderProbe.Uninitialize;
begin try inherited; finally if FCOM then CoUninitialize; end; end;

procedure TestLiveArchiveRecovery(const SystemData: ISystemData; const Profile, Root, EpubPath, Fb2: string);
var StorePath, WatchRoot, Source, InvalidLoose, GoodLoose, OriginalHash: string;
  Watch: TLiveFolderWatch; Catalog: IBookCollection; OriginalBookID, CID: Integer;

  procedure WriteArchive(Repaired, Ambiguous: Boolean);
  var Archive: TZipFile; Book: string;
  begin
    Archive := TZipFile.Create;
    try
      Archive.Open(Source,zmWrite);
      if Repaired then Archive.Add(TEncoding.UTF8.GetBytes('Book in its previous place'),'second.txt');
      if Repaired then Book := Fb2 else Book := '<FictionBook><body>'+#0+'</body>';
      if Repaired then Archive.Add(TEncoding.UTF8.GetBytes(Book),'inner/book.FB2')
      else Archive.Add(TEncoding.UTF8.GetBytes(Book),'inner/book.fb2');
      if Ambiguous then Archive.Add(TEncoding.UTF8.GetBytes(Book+' '),'inner/book.fb2');
      Archive.Add(EpubPath,'good.epub');
      if not Repaired then Archive.Add(TEncoding.UTF8.GetBytes('Book in its previous place'),'second.txt');
      if not Repaired then Archive.Add(TBytes(nil),'empty.djvu');
    finally Archive.Free; end;
  end;

  procedure CheckFolderFilter(const Fragment: string; Expected: Integer);
  var Criteria: TBookSearchCriteria; Matches: IBookIterator; Hit: TBookRecord; Count: Integer;
  begin
    Criteria:=Default(TBookSearchCriteria);
    Criteria.DateIdx:=-1;
    Criteria.QueryMode:=sqmText;
    Criteria.Folder:=Fragment;
    Criteria.CollapseMultiSeriesResults:=True;
    Matches:=Catalog.Search(Criteria,False);
    Count:=0;
    while Matches.Next(Hit) do
    begin
      Require(Hit.IsLinkedSource and UpperCase(Hit.Folder).Contains(UpperCase(Fragment)),
        'Folder search matched a book from another source');
      Inc(Count);
    end;
    Require(Count=Expected,Format('Folder filter %s: expected %d, received %d',[Fragment,Expected,Count]));
  end;

  procedure ApplyScan(ExpectedFiles, ExpectedPending, ExpectedReported: Integer);
  var Snapshot: TLiveFolderSnapshot; Worker: TCalibreLiveFolderProbe;
    Store: TLiveFolderStore; Found: Boolean;
  begin
    Snapshot := ScanLiveFolder(WatchRoot,
      function(Path: string): Boolean
      begin Result := IsLocalImportFormat(ExtractFileExt(Path)); end);
    Require(Snapshot.Complete,'The live import test did not scan its source directory');
    Worker := TCalibreLiveFolderProbe.Create(StorePath,Watch,Snapshot,Snapshot);
    try
      Worker.Profile := Profile;
      TOORun(Worker);
      Require((Worker.ChangedFiles=ExpectedFiles) and (Worker.SkippedArchiveBooks=ExpectedReported),
        Format('Unexpected live import result: added=%d skipped=%d error=%s',
          [Worker.ChangedFiles,Worker.SkippedArchiveBooks,Worker.ErrorMessage]));
    finally Worker.Free; end;
    Store := TLiveFolderStore.Create(StorePath);
    try
      Found := False;
      for var Item in Store.Tracked(Watch.ID) do
        if SameFileName(Item.Path,Source) then
        begin
          Require(Length(Item.PendingArchiveMembers)=ExpectedPending,'Live import lost its pending archive members on reload');
          Found := True;
        end;
      Require(Found,'The live archive revision was not recorded');
    finally Store.Free; end;
  end;

begin
  StorePath := Root+'live-recovery.sqlite';
  WatchRoot := Root+'live-recovery\';
  ForceDirectories(WatchRoot);
  CID := SystemData.CreateCollection('Live archive recovery',WatchRoot,Root+'live-recovery.hlc2',
    CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
  var Store := TLiveFolderStore.Create(StorePath);
  try
    Store.Add(SystemData.GetCollectionInfo(CID),WatchRoot);
    Watch := Store.Watches[0];
  finally Store.Free; end;
  Source := WatchRoot+'mixed.zip';
  InvalidLoose := WatchRoot+'broken.fb2';
  ForceDirectories(WatchRoot+'Source 42\');
  GoodLoose := WatchRoot+'Source 42\good.html';
  TFile.WriteAllText(InvalidLoose,'<FictionBook><body>'+#0+'</body>',TEncoding.UTF8);
  TFile.WriteAllText(GoodLoose,'<html><body>Readable HTML</body></html>',TEncoding.UTF8);
  WriteArchive(False,False);
  OriginalHash := THashSHA2.GetHashStringFromFile(Source);
  ApplyScan(2,2,2);
  Require(OriginalHash=THashSHA2.GetHashStringFromFile(Source),'Live import changed the original ZIP');
  Catalog := SystemData.GetCollection(CID,True);
  Require(Length(Catalog.CaptureLocalBooks)=3,'Unreadable loose and archived books blocked healthy formats or were added');
  OriginalBookID := 0;
  for var Entry in Catalog.CaptureLocalBooks do
    if Entry.Book.Title='Мой EPUB' then OriginalBookID := Entry.Book.BookKey.BookID;
  Require(OriginalBookID>0,'Live import did not preserve the EPUB metadata');
  ApplyScan(0,2,0);

  TFile.Delete(InvalidLoose);
  WriteArchive(True,True);
  OriginalHash := THashSHA2.GetHashStringFromFile(Source);
  ApplyScan(0,2,2);
  Require((Length(Catalog.CaptureLocalBooks)=3) and (OriginalHash=THashSHA2.GetHashStringFromFile(Source)),
    'Retry guessed between two case variants or changed the source archive');
  WriteArchive(True,False);
  OriginalHash := THashSHA2.GetHashStringFromFile(Source);
  ApplyScan(1,0,0);
  Require(OriginalHash=THashSHA2.GetHashStringFromFile(Source),'Retry changed the repaired ZIP');
  Require(Length(Catalog.CaptureLocalBooks)=4,'Retry did not add just the repaired archive member');
  ApplyScan(0,0,0);
  Require(Length(Catalog.CaptureLocalBooks)=4,'A second scan duplicated a repaired book');
  var Recovered := False;
  for var Entry in Catalog.CaptureLocalBooks do
    if Entry.Book.Title='Мой EPUB' then
    begin
      Require(Entry.Book.BookKey.BookID=OriginalBookID,'Reordering replaced the existing EPUB record');
      Require(THashSHA2.GetHashStringFromFile(PrepareReaderFile(Entry.Book,True))=THashSHA2.GetHashStringFromFile(EpubPath),
        'The existing EPUB no longer opens its original member after reordering');
    end
    else if SameText(Entry.Book.FileExt,'.fb2') then
    begin
      Require(TFile.ReadAllText(PrepareReaderFile(Entry.Book,True),TEncoding.UTF8)=Fb2,
        'The repaired archive member no longer opens with its new extension spelling');
      Recovered := True;
    end;
  Require(Recovered,'A repaired archive member with an uppercase extension was forgotten');
  CheckFolderFilter('live-recovery\',4);
  CheckFolderFilter('source 42',1);
  CheckFolderFilter('mixed.zip',3);
  Writeln('PASS literal folder search finds the linked branch, a nested source and the ZIP separately');
  var LooseHash:=THashSHA2.GetHashStringFromFile(GoodLoose);
  for var Entry in Catalog.CaptureLocalBooks do
    if SameText(Entry.Book.FileExt,'.html') or SameText(Entry.Book.FileExt,'.fb2') then
    begin
      Require(Entry.Book.IsLinkedSource,'Live scan changed a book to a managed copy');
      Catalog.DeleteBook(Entry.Book.BookKey);
    end;
  Require(Length(Catalog.CaptureLocalBooks)=2,'The two linked records were not removed');
  ApplyScan(0,0,0);
  Require((Length(Catalog.CaptureLocalBooks)=2) and
    (OriginalHash=THashSHA2.GetHashStringFromFile(Source)) and
    (LooseHash=THashSHA2.GetHashStringFromFile(GoodLoose)),
    'A live rescan restored removed rows or changed an original');
  CheckFolderFilter('live-recovery\',2);
  CheckFolderFilter('source 42',0);
  CheckFolderFilter('mixed.zip',2);
  Writeln('PASS unchanged live rescan keeps the deleted loose and ZIP rows absent and both originals intact');
  Writeln('PASS live folders import healthy EPUB, TXT and HTML, remember failed archive entries and retry only them after a change');
end;

// Compare the saved catalogue with the actual second-pass command. An empty
// field absent from the source is expected and must not require another pass.
procedure CheckImportMetadataParity(const SystemData: ISystemData;
  const Profile, Root, EpubPath, Fb2: string);
  procedure Compare(const Tag: string; const Paths: TArray<string>);
  var Counts:TMetadataSyncCounts; Plan:TCollectionMetadataPlan;
  begin
    var Books:=Root+Tag+'\';
    ForceDirectories(Books);
    var ID:=SystemData.CreateCollection(Tag,Books,Root+Tag+'.hlc2',
      CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
    var Worker:=TLocalImportProbe.Create(ID,Paths);
    Worker.Profile:=Profile;
    var Messages:=TStringList.Create;
    try
      TOORun(Worker,False,Messages);
      if Messages.Count>1 then Writeln('METADATA report ',Messages.Text);
      Require(Worker.Success and Worker.CommittedChanges,'First metadata pass failed for '+Tag);
    finally Messages.Free; Worker.Free; end;
    var Catalog:=SystemData.GetCollection(ID,True);
    if (Tag='samples-epub') and (GetEnvironmentVariable('HOMELIB_TEST_EPUB_SUBJECTS')<>'') then
    begin
      var Expected:=GetEnvironmentVariable('HOMELIB_TEST_EPUB_SUBJECTS').Split(['|']);
      var SampleBooks:=Catalog.CaptureLocalBooks;
      Require(Length(SampleBooks)=1,'Expected one subject sample');
      var Saved:=SampleBooks[0].Book;
      Require(Saved.GenreCount=Length(Expected),'Unexpected subject count');
      for var Subject in Expected do
      begin
        var Found:=False;
        for var Genre in Saved.Genres do
          Found:=Found or (Genre.GenreAlias=Subject);
        Require(Found,'Missing EPUB subject '+Subject);
      end;
      Writeln('PASS exact EPUB subjects from catalogue: ',Saved.GenreCount);
    end;
    if Tag='first-pass' then
      for var Item in Catalog.CaptureLocalBooks do
        if Item.Book.FileExt='.fb2' then
        begin
          Require((Item.Book.AuthorCount=1) and (Item.Book.Authors[0].LastName='Псевдоним'),
            'First pass lost an author identified by nickname only');
          Require(Item.Book.Annotation='Описание книги.'+sLineBreak+sLineBreak+'Вторая строка.',
            'Nested or inline annotation text was lost: '+Item.Book.Annotation);
        end;
    Plan:=PreviewCollectionMetadata(Catalog,[msfPublisher..msfAnnotation],Counts);
    try
      for var Failure in Counts.ErrorExamples do Writeln('METADATA failure ',Failure);
      Writeln('METADATA ',Tag,' inputs=',Length(Paths),' checked=',Counts.BooksChecked,
        ' read=',Counts.FilesRead,' failed=',Counts.BooksFailed,' planned=',Counts.BooksPlanned,
        ' publisher=',Counts.FieldCounts[msfPublisher],' city=',Counts.FieldCounts[msfCity],
        ' year=',Counts.FieldCounts[msfPubYear],' isbn=',Counts.FieldCounts[msfISBN],
        ' translators=',Counts.FieldCounts[msfTranslators],' annotation=',Counts.FieldCounts[msfAnnotation]);
      Flush(Output);
      Require(Assigned(Plan) and (Counts.BooksChecked=Length(Paths)) and (Counts.BooksFailed=0) and
        (Counts.BooksPlanned=0),'Refresh after import found missing fields or unreadable books in '+Tag);
    finally Plan.Free; end;
  end;
begin
  var Samples:=Settings.AppPath+'import-metadata-samples\';
  if DirectoryExists(Samples) then
    for var Ext in ['epub','fb2'] do
    begin
      var Paths:=TDirectory.GetFiles(Samples,'*.'+Ext);
      if Length(Paths)>0 then Compare('samples-'+Ext,Paths);
    end;
  var Nested:=Root+'nested-annotation.fb2';
  TFile.WriteAllText(Nested,Fb2.Replace('<last-name>Сорокин</last-name>',
    '<nickname>Псевдоним</nickname>').Replace('<lang>ru</lang>',
    '<annotation><cite><p>Описание <emphasis>книги</emphasis>.</p></cite><empty-line/>'+
    '<subtitle>Вторая строка.</subtitle></annotation><lang>ru</lang>'),TEncoding.UTF8);
  var Variants:=TArray<string>.Create(EpubPath,Nested);
  for var Version in ['2.01','2.1','2.2'] do
  begin
    var Name:=Root+'namespace-'+Version+'.fb2';
    TFile.WriteAllText(Name,TFile.ReadAllText(Nested,TEncoding.UTF8).Replace(
      'fictionbook/2.0','fictionbook/'+Version),TEncoding.UTF8);
    Variants:=Variants+[Name];
  end;
  Compare('first-pass',Variants);
  Writeln('PASS metadata refresh after initial FB2 and EPUB import finds no additional fields');
end;

procedure TestLocalBookImport;
const
  FB2 = '<?xml version="1.0" encoding="UTF-8"?>' +
    '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description><title-info>' +
    '<genre>prose_contemporary</genre><author><last-name>Сорокин</last-name></author>' +
    '<book-title>Моя книга</book-title><lang>ru</lang><sequence name="Основная серия" number="2"/>' +
    '<translator><first-name>Ирина</first-name><last-name>Белова</last-name></translator>'+
    '<translator><nickname>Мастер</nickname></translator></title-info>'+
    '<publish-info><publisher>Книги</publisher><city>Тула</city><year>1998</year><isbn>123-45</isbn></publish-info>'+
    '</description><body><section><p>Свой текст.</p></section></body></FictionBook>';
  CalibreOPF = '<package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata '+
    'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:opf="http://www.idpf.org/2007/opf">'+
    '<dc:title>Название из calibre</dc:title><dc:creator opf:file-as="Пушкин, Александр">Александр Пушкин</dc:creator>'+
    '<dc:publisher>Издательство из calibre</dc:publisher><dc:date>2024-01-01</dc:date>'+
    '<dc:identifier opf:scheme="ISBN">9781234567890</dc:identifier><dc:subject>Классика</dc:subject>'+
    '<dc:description>&lt;p&gt;Описание книги&lt;/p&gt;</dc:description>'+
    '<meta name="calibre:series" content="Серия из calibre"/><meta name="calibre:series_index" content="7.0"/>'+
    '</metadata></package>';
var
  Root, Files, Profile, Original, Index, LocalID, OriginalHash, History, NotesPath, Managed: string;
  EPUB, PDF, ZipName, HtmlZip, HtmlPath, Invalid: string;
  SystemData: ISystemData;
  Catalog: IBookCollection;
  Cursor: IBookIterator;
  Book, Favorite: TBookRecord;
  BookSeries: TBookSeries;
  Snapshot: TArray<TLocalCatalogBook>;
  CID, FolderCID, OldID, RemoteID, FileCount: Integer;
  SourceZip: TZipFile;
  Member, HtmlOutput: TStream;
  HtmlEncoding: TEncoding;
  FoundHtml: Boolean;
  TestReader: TReaderDocument;
  Notes: TReaderAnnotations;
  Note: TReaderAnnotation;
  AddedNote: string;

  function ReadLiveFolder(const SourceRoot: string): TLiveFolderSnapshot;
  var ScanCheck: TLiveFolderCheck;
  begin
    ScanCheck:=TLiveFolderCheck.Create(SourceRoot);
    try
      ScanCheck.WaitFor;
      Require(ScanCheck.Snapshot.Complete,'calibre folder scan failed: '+ScanCheck.ErrorMessage);
      Result:=ScanCheck.Snapshot;
    finally ScanCheck.Free; end;
  end;

  procedure ApplyLiveFolder(const StorePath: string; const Watch: TLiveFolderWatch;
    const Current: TLiveFolderSnapshot; ExpectedChanges: Integer);
  var Worker: TCalibreLiveFolderProbe;
  begin
    Worker:=TCalibreLiveFolderProbe.Create(StorePath,Watch,Current,Current);
    Worker.Profile:=Profile;
    try
      TOORun(Worker);
      Require((Worker.ErrorMessage='') and (Worker.ChangedFiles=ExpectedChanges) and
        (Worker.CommittedChanges=(ExpectedChanges>0)),
        Format('Live folder changed %d of %d expected books: %s',
          [Worker.ChangedFiles,ExpectedChanges,Worker.ErrorMessage]));
    finally Worker.Free; end;
  end;

  procedure SeedCalibreDatabase(const FileName: string);
  var DB: TSQLiteDatabase;
  begin
    DB:=TSQLiteDatabase.Create(FileName);
    try
      DB.ExecSQL('PRAGMA application_id=0x63616C69');
      DB.ExecSQL('CREATE TABLE books (id INTEGER PRIMARY KEY, title TEXT, pubdate TEXT, series_index REAL, path TEXT)');
      DB.ExecSQL('CREATE TABLE data (book INTEGER, format TEXT COLLATE NOCASE, name TEXT)');
      DB.ExecSQL('CREATE TABLE authors (id INTEGER PRIMARY KEY, name TEXT, sort TEXT)');
      DB.ExecSQL('CREATE TABLE books_authors_link (id INTEGER PRIMARY KEY, book INTEGER, author INTEGER)');
      DB.ExecSQL('CREATE TABLE publishers (id INTEGER PRIMARY KEY, name TEXT)');
      DB.ExecSQL('CREATE TABLE books_publishers_link (book INTEGER, publisher INTEGER)');
      DB.ExecSQL('CREATE TABLE series (id INTEGER PRIMARY KEY, name TEXT)');
      DB.ExecSQL('CREATE TABLE books_series_link (book INTEGER, series INTEGER)');
      DB.ExecSQL('CREATE TABLE languages (id INTEGER PRIMARY KEY, lang_code TEXT)');
      DB.ExecSQL('CREATE TABLE books_languages_link (book INTEGER, lang_code INTEGER, item_order INTEGER)');
      DB.ExecSQL('CREATE TABLE identifiers (book INTEGER, type TEXT, val TEXT)');
      DB.ExecSQL('CREATE TABLE comments (book INTEGER, text TEXT)');
      DB.ExecSQL('CREATE TABLE tags (id INTEGER PRIMARY KEY, name TEXT)');
      DB.ExecSQL('CREATE TABLE books_tags_link (id INTEGER PRIMARY KEY, book INTEGER, tag INTEGER)');
      DB.ExecSQL('INSERT INTO books VALUES(42,?,?,?,?)', ['Название из базы','2022-05-04',3,'Автор/Без OPF (42)']);
      DB.ExecSQL('INSERT INTO data VALUES(42,''FB2'',?)',['Книга']);
      DB.ExecSQL('INSERT INTO data VALUES(42,''EPUB'',?)',['Книга']);
      DB.ExecSQL('INSERT INTO authors VALUES(1,?,?)',['Лев Толстой','Толстой, Лев']);
      DB.ExecSQL('INSERT INTO books_authors_link VALUES(1,42,1)');
      DB.ExecSQL('INSERT INTO publishers VALUES(1,?)',['Издатель из базы']);
      DB.ExecSQL('INSERT INTO books_publishers_link VALUES(42,1)');
      DB.ExecSQL('INSERT INTO series VALUES(1,?)',['Серия из базы']);
      DB.ExecSQL('INSERT INTO books_series_link VALUES(42,1)');
      DB.ExecSQL('INSERT INTO languages VALUES(1,''spa'')');
      DB.ExecSQL('INSERT INTO books_languages_link VALUES(42,1,0)');
      DB.ExecSQL('INSERT INTO identifiers VALUES(42,''isbn'',''9781234567890'')');
      DB.ExecSQL('INSERT INTO comments VALUES(42,?)',['<p>Аннотация из базы</p>']);
      DB.ExecSQL('INSERT INTO tags VALUES(1,?)',['История']);
      DB.ExecSQL('INSERT INTO books_tags_link VALUES(1,42,1)');
    finally DB.Free; end;
  end;

  function PreviewCoverWidth(Panel: TInfoPanel; Preview: TBookInfoPreview): Integer;
  var Deadline: UInt64;
  begin
    Deadline:=GetTickCount64+10000;
    while Preview.Busy and (GetTickCount64<Deadline) do
    begin Application.ProcessMessages; CheckSynchronize(5); Sleep(5); end;
    Require(not Preview.Busy,'Calibre cover preview did not finish');
    Result:=0;
    for var I:=0 to Panel.ControlCount-1 do
      if Panel.Controls[I] is TImage then Exit(TImage(Panel.Controls[I]).Picture.Width);
  end;

  procedure AddFile(const Path: string; ExpectSuccess: Boolean = True; Cancel: Boolean = False);
  var Worker: TLocalImportProbe;
  begin
    Worker:=TLocalImportProbe.Create(CID,TArray<string>.Create(Path));
    Worker.Profile:=Profile; Worker.Canceled:=Cancel;
    try
      TOORun(Worker);
      Require((Worker.Success=ExpectSuccess) and (Worker.CommittedChanges=ExpectSuccess),
        'Unexpected import outcome for '+Path);
    finally Worker.Free; end;
  end;

  procedure CheckComic(const Record_: TBookRecord; const OriginalArchive: string);
  var Prepared, ExpectedExtension: string; Comic: TReaderRaster;
  begin
    Require(Record_.GetBookFormat=bfRaw,'A comic must point to the whole archive');
    Require(THashSHA2.GetHashStringFromFile(Record_.GetBookFileName)=
      THashSHA2.GetHashStringFromFile(OriginalArchive),'Comic archive contents changed');
    Prepared:=PrepareReaderFile(Record_,True);
    ExpectedExtension:='.cbz';
    if SameText(ExtractFileExt(OriginalArchive),'.7z') then ExpectedExtension:='.cb7';
    Require(SameText(ExtractFileExt(Prepared),ExpectedExtension),'The reader did not recognize the comic');
    Comic:=TReaderRaster.Create(Prepared,640);
    try
      Require(Comic.PageCount=25,'The comic lost pages');
      Comic.PreparePage(24,False,640);
      Require((Comic.PageSize(0).X>0) and (Comic.PageSize(24).Y>0),
        'The first or last comic page could not be read');
    finally Comic.Free; end;
  end;

  procedure AddReservedSourceRow(const FileName: string);
  var Zip: TZipFile; Lines: TBytes;
  begin
    Zip:=TZipFile.Create;
    try
      Zip.Open(FileName,zmReadWrite);
      Zip.Read('books.inp',Lines);
      Zip.Delete('books.inp');
      Zip.Add(TEncoding.UTF8.GetBytes(TEncoding.UTF8.GetString(Lines)+sLineBreak+
        'Автор,Тест:'#4'prose_contemporary:'#4'Чужая запись с локальным UUID'#4#4#4+
        'spoof'#4'100'#4+LocalID+#4'0'#4'fb2'#4'2026-10-13'#4'ru'),'books.inp');
    finally Zip.Free; end;
  end;

  procedure UpdateFrom(const Path: string; Full: Boolean; Cancel: Boolean = False);
  var Worker: TOOManualWorker;
  begin
    Worker:=TOOManualWorker.Create(CID,Path,Full,gtFb2);
    Worker.FixtureProfile:=Profile;
    try
      TOORun(Worker,Cancel);
      Require((Worker.Success=not Cancel) and (Worker.CommittedChanges=not Cancel),
        'Unexpected INPX update outcome');
    finally Worker.Free; end;
  end;

  procedure CheckBook(ExpectedRemote: Boolean);
  var CurrentID: Integer;
  begin
    Catalog:=SystemData.GetCollection(CID,True);
    CurrentID:=Catalog.ResolveBookID(LocalID,OldID);
    Require(CurrentID>0,'Full update lost the local key');
    Catalog.GetBookRecord(CreateBookKey(CurrentID,CID),Book,True);
    Require((Book.LibID=LocalID) and (Book.Title='Моя книга') and
      (Book.CollectionName='Добавлено вручную') and (Book.Progress=37) and (Book.Rate=4) and
      (Book.Review='Своё примечание') and (Book.Annotation='Своя аннотация'),
      'The local catalogue record or its personal data changed');
    Require((Book.AuthorCount=1) and (Book.Authors[0].LastName='Сорокин'),'Local author was lost');
    Require(Book.GetBookFileName=Managed,'Managed copy moved during the update');
    Require(THashSHA2.GetHashStringFromFile(Managed)=OriginalHash,'Managed copy changed during the update');
    Require((Catalog.GetViewURL(LocalID)='') and (Catalog.GetEditURL(LocalID)=''),
      'Manual book was assigned the external library URL');
    BookSeries:=Catalog.GetBookSeries(Book.BookKey);
    Require((Length(BookSeries)=2) and BookSeries[0].IsPrimary and
      (BookSeries[0].SeriesTitle='Основная серия') and (BookSeries[1].SeriesTitle='Дополнительная серия'),
      'Local series relationships did not survive the update');
    Require(ReaderNoteIdentity(ReaderHistoryName(Book,'flibusta'))=History,
      'The new catalogue key changed the Reader bookmark key');
    Notes:=TReaderAnnotations.Create(NotesPath);
    try
      Require(Notes.Find(AddedNote,Note) and (Note.BookID=History) and (Note.Position=12),
        'The bookmark was lost');
      Require(FindReaderNoteBook(SystemData,NotesPath,Note,CID,Favorite) and
        Favorite.BookKey.IsSameAs(Book.BookKey),'The bookmark resolves to the wrong catalogue record');
    finally Notes.Free; end;
    Cursor:=SystemData.GetBookIterator(FAVORITES_GROUP_ID,CID);
    Require(Cursor.Next(Favorite),'The favorite is missing after update');
    Require((Favorite.LibID=LocalID) and Favorite.BookKey.IsSameAs(Book.BookKey),
      'The favorites card was bound to the wrong book');
    Cursor:=nil;
    if ExpectedRemote then
    begin
      RemoteID:=Catalog.ResolveBookID(IntToStr(OldID),0);
      Require((RemoteID>0) and (RemoteID<>CurrentID),'The remote numeric ID overwrote the local book');
      Catalog.GetBookRecord(CreateBookKey(RemoteID,CID),Favorite,False);
      Require(Favorite.Title='Запись Флибусты','The external book was not imported independently');
    end;
    Catalog:=nil;
  end;

begin
  RequireIsolatedRegression;
  frmMain.ImportSelectedBookUpdate(frmMain.acImportSelectedBook);
  Require((frmMain.miImportSelectedBook.Parent=frmMain.N39) and
    (frmMain.miImportSelectedBook.Action=frmMain.acImportSelectedBook) and
    frmMain.acImportSelectedBook.Enabled,'The main menu does not expose local file import');
  Root:=IncludeTrailingPathDelimiter(TPath.Combine(Settings.AppPath,'local-book-import-'+TGUID.NewGuid.ToString));
  Files:=Root+'arbitrary source\'; ForceDirectories(Files);
  Profile:=Root+'system.sqlite';
  TSystemData_SQLite.CreateSystemTables(Profile);
  SystemData:=TSystemData_SQLite.Create(Profile);
  ForceDirectories(Root+'collection\');
  CID:=SystemData.CreateCollection('Local imports and Flibusta',Root+'collection\',Root+'collection.hlc2',
    CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);

  Original:=Files+'Выбранный файл.fb2'; TFile.WriteAllText(Original,FB2,TEncoding.UTF8);
  OriginalHash:=THashSHA2.GetHashStringFromFile(Original);
  AddFile(Original);
  Catalog:=SystemData.GetCollection(CID,True);
  Catalog.SetProperty(PROP_SOURCE_LIBRARY,'flibusta');
  Snapshot:=Catalog.CaptureLocalBooks;
  Require(Length(Snapshot)=1,'The selected file did not receive a protected local key');
  Book:=Snapshot[0].Book; LocalID:=Book.LibID; OldID:=Book.BookKey.BookID;
  Require(IsLocalBookID(LocalID),'Invalid local UUID');
  Require(Book.Title='Моя книга','The selected FB2 title was not imported');
  Require((Book.Publisher='Книги') and (Book.City='Тула') and (Book.PubYear=1998) and
    (Book.ISBN='123-45') and (Book.Translators='Белова Ирина; Мастер'),
    'First FB2 import lost publication fields or translators: '+Book.Publisher+' / '+Book.Translators);
  Managed:=Book.GetBookFileName;
  Require(Managed.StartsWith(Root+'collection\') and (Managed<>Original),'The managed path is incorrect');
  Require(THashSHA2.GetHashStringFromFile(Original)=OriginalHash,'Import modified the selected file');
  Catalog.SetProgress(Book.BookKey,37); Catalog.SetRate(Book.BookKey,4);
  Catalog.SetReview(Book.BookKey,'Своё примечание'); Catalog.SetAnnotation(Book.BookKey,'Своя аннотация');
  Catalog.AddBookSeries(OldID,'Дополнительная серия',3);
  Catalog.AddBookToGroup(Book.BookKey,FAVORITES_GROUP_ID);
  History:=ReaderNoteIdentity(ReaderHistoryName(Book,'flibusta'));
  NotesPath:=Root+'reader.ini';
  RegisterReaderNoteBook(NotesPath,Book,'flibusta');
  Note:=Default(TReaderAnnotation); Note.BookID:=History; Note.BookTitle:=Book.Title;
  Note.Title:='Закладка'; Note.Position:=12;
  Notes:=TReaderAnnotations.Create(NotesPath);
  try AddedNote:=Notes.Put(Note); finally Notes.Free; end;
  Catalog:=nil;

  // A correct title and other subjects can share an OPF with a broken genre.
  var BrokenSubject:='';
  for var Octet in TEncoding.UTF8.GetBytes('Ужасы и Мистика') do
    BrokenSubject:=BrokenSubject+Char(Octet);
  EPUB:=Files+'wrong filename.epub';
  SourceZip:=TZipFile.Create;
  try
    SourceZip.Open(EPUB,zmWrite);
    SourceZip.Add(TEncoding.UTF8.GetBytes('<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles>'+
      '<rootfile full-path="book.opf" media-type="application/oebps-package+xml"/></rootfiles></container>'),'META-INF/container.xml');
    SourceZip.Add(TEncoding.UTF8.GetBytes('<package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'+
      '<dc:title>Мой EPUB</dc:title><dc:creator>Александр Пушкин</dc:creator><dc:creator id="second">Ursula K. Le Guin</dc:creator>'+
      '<meta property="file-as" refines="#second">Le Guin, Ursula K.</meta><dc:language>ru</dc:language>'+
      '<dc:publisher>Пример EPUB</dc:publisher><dc:date>2011-09-10</dc:date>'+
      '<dc:identifier>urn:isbn:1234567890</dc:identifier><dc:description>Об издании</dc:description>'+
      '<dc:contributor id="t">Светлана</dc:contributor><meta refines="#t" property="role">trl</meta>'+
      '<dc:subject>Теория цвета &amp; света</dc:subject><dc:subject>Теория цвета &amp; света</dc:subject>'+
      '<dc:subject>'+BrokenSubject+'</dc:subject><dc:subject>Ужасы и Мистика</dc:subject>'+
      '<dc:subject>Ð / Þjóð</dc:subject><dc:subject>Математика / λ</dc:subject><dc:subject> </dc:subject></metadata>'+
      '<manifest><item id="text" href="book.xhtml" media-type="application/xhtml+xml"/></manifest>'+
      '<spine><itemref idref="text"/></spine></package>'),'book.opf');
    SourceZip.Add(TEncoding.UTF8.GetBytes('<html xmlns="http://www.w3.org/1999/xhtml"><body><p>Текст EPUB.</p></body></html>'),'book.xhtml');
  finally SourceZip.Free; end;

  CheckImportMetadataParity(SystemData,Profile,Root,EPUB,FB2);
  TestLiveArchiveRecovery(SystemData,Profile,Root,EPUB,FB2);

  PDF:=Files+'Мой PDF.pdf'; TFile.WriteAllText(PDF,'%PDF-1.4'+#10+'%%EOF',TEncoding.ASCII);
  ZipName:=Files+'archived books.zip';
  SourceZip:=TZipFile.Create;
  try
    SourceZip.Open(ZipName,zmWrite);
    SourceZip.Add(TEncoding.UTF8.GetBytes(FB2.Replace('Моя книга','Книга из архива')
      .Replace('<genre>prose_contemporary</genre>','<genre>Химия растворов</genre><genre>prose_contemporary</genre>')),'inner/Книга.fb2');
  finally SourceZip.Free; end;

  HtmlZip:=Files+'Архив с HTML.zip';
  SourceZip:=TZipFile.Create;
  try
    SourceZip.Open(HtmlZip,zmWrite);
    SourceZip.UTF8Support:=False;
    HtmlEncoding:=TEncoding.GetEncoding(1251);
    try
      SourceZip.Add(HtmlEncoding.GetBytes('<html><head><meta charset="windows-1251"></head>'+
        '<body><p>Текст из старого HTML.</p></body></html>'),'Книга.html');
    finally HtmlEncoding.Free; end;
  finally SourceZip.Free; end;
  Invalid:=Files+'invalid.exe';
  TFile.WriteAllText(Invalid,'MZ is an executable signature',TEncoding.ASCII);
  var Batch:=TLocalImportProbe.Create(CID,TArray<string>.Create(EPUB,Invalid,PDF,ZipName,HtmlZip));
  Batch.Profile:=Profile;
  try
    TOORun(Batch);
    Require(Batch.Success and Batch.CommittedChanges,'A failed file stopped the selected batch');
  finally Batch.Free; end;

  Catalog:=SystemData.GetCollection(CID,True);
  Snapshot:=Catalog.CaptureLocalBooks;
  Require(Length(Snapshot)=5,'Multiple chosen formats did not create separate local keys');
  FileCount:=Length(TDirectory.GetFiles(ExtractFilePath(Managed)));
  Require(FileCount=5,'The selected batch left an unexpected managed copy');
  FoundHtml:=False;
  for var Entry in Snapshot do
  begin
    if Entry.Book.FileExt='.epub' then
    begin
      Require((Entry.Book.Title='Мой EPUB') and (Entry.Book.AuthorCount=2),
        'The EPUB title and authors were not extracted');
      Require((Entry.Book.Publisher='Пример EPUB') and (Entry.Book.PubYear=2011) and
        (Entry.Book.ISBN='1234567890') and (Entry.Book.Translators='Светлана') and
        (Entry.Book.Annotation='Об издании'),'First EPUB import lost publication metadata');
      var PushkinFound:=False;
      var LeGuinFound:=False;
      for var Person in Entry.Book.Authors do
      begin
        PushkinFound:=PushkinFound or ((Person.LastName='Пушкин') and (Person.FirstName='Александр'));
        LeGuinFound:=LeGuinFound or ((Person.LastName='Le Guin') and (Person.FirstName='Ursula K.'));
      end;
      Require(PushkinFound and LeGuinFound,'EPUB author names were not filed by surname');
      Require(Entry.Book.GenreCount=4,'EPUB subjects were lost or duplicated');
      var RepairedFound:=False;
      var LatinFound:=False;
      var ColorFound:=False;
      var MathFound:=False;
      for var Subject in Entry.Book.Genres do
      begin
        RepairedFound:=RepairedFound or (Subject.GenreAlias='Ужасы и Мистика');
        LatinFound:=LatinFound or (Subject.GenreAlias='Ð / Þjóð');
        ColorFound:=ColorFound or (Subject.GenreAlias='Теория цвета & света');
        MathFound:=MathFound or (Subject.GenreAlias='Математика / λ');
      end;
      Require(ColorFound and MathFound and RepairedFound and LatinFound,'EPUB subject spelling or punctuation changed');
      Writeln('PASS EPUB repairs double-encoded Cyrillic subjects before deduplication and preserves valid Latin and Greek');
      Require(THashSHA2.GetHashStringFromFile(Entry.Book.GetBookFileName)=THashSHA2.GetHashStringFromFile(EPUB),
        'The EPUB copy changed');
    end;
    if Entry.Book.FileExt='.pdf' then Require(Entry.Book.Title='Мой PDF','Missing PDF fallback title');
    if Entry.Book.Title='Книга из архива' then
    begin
      var Known:=False;
      var Custom:=False;
      for var G in Entry.Book.Genres do
      begin
        Known:=Known or (G.FB2GenreCode='prose_contemporary');
        Custom:=Custom or ((G.GenreAlias='Химия растворов') and (G.FB2GenreCode='Химия растворов'));
      end;
      Require((Entry.Book.GenreCount=2) and Known and Custom,
        'Mixed standard and custom FB2 genres were lost from an archived import');
      Member:=Entry.Book.GetBookStream(False,False);
      try Require(Assigned(Member) and (Member.Size>0),'The selected ZIP member cannot be read by name');
      finally Member.Free; end;
    end;
    if Entry.Book.FileExt='.html' then
    begin
      FoundHtml:=True;
      Require(THashSHA2.GetHashStringFromFile(Entry.Book.GetBookFileName)=THashSHA2.GetHashStringFromFile(HtmlZip),
        'The ZIP with HTML was changed during import');
      HtmlPath:=Files+'extracted.html';
      Member:=Entry.Book.GetBookStream(False,False);
      try
        Require(Assigned(Member),'The selected HTML entry cannot be read');
        HtmlOutput:=TFileStream.Create(HtmlPath,fmCreate);
        try HtmlOutput.CopyFrom(Member,0); finally HtmlOutput.Free; end;
      finally Member.Free; end;
      TestReader:=TReaderDocument.Create;
      try
        TestReader.Load(HtmlPath);
        Require(TestReader.PlainText.Contains('Текст из старого HTML.'),'The HTML text did not decode');
      finally TestReader.Free; end;
    end;
  end;
  Require(FoundHtml,'A ZIP containing only HTML was not catalogued');
  Catalog:=nil;

  AddFile(Invalid,False);
  Invalid:=Files+'incomplete.fb2';
  TFile.WriteAllText(Invalid,'<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description>',TEncoding.UTF8);
  AddFile(Invalid,False);
  AddFile(Original,False,True);
  Require(Length(TDirectory.GetFiles(ExtractFilePath(Managed)))=FileCount,'Rejected import left a managed copy');

  Index:=Root+'remote.inpx';
  TOOIndex(Index,'Запись Флибусты',IntToStr(OldID));
  UpdateFrom(Index,False);
  CheckBook(True);
  AddReservedSourceRow(Index);
  UpdateFrom(Index,True);
  CheckBook(True);
  Require(Book.BookKey.BookID<>OldID,'The full reimport did not exercise a changed numeric catalogue key');
  Require(TOOBookCount(SystemData,CID)=6,'Full INPX import lost or duplicated records');
  UpdateFrom(Index,True,True);
  CheckBook(True);

  TestReader:=TReaderDocument.Create;
  try
    TestReader.Load(Managed);
    Require(TestReader.PlainText.Contains('Свой текст.'),'The local book cannot be read after the update');
  finally TestReader.Free; end;
  Require(THashSHA2.GetHashStringFromFile(Original)=OriginalHash,'Catalogue changes modified the selected file');

  // Use the same folder worker as the menu and the new-collection wizard.
  var FolderRoot:=Root+'folder scan\';
  ForceDirectories(FolderRoot);
  FolderCID:=SystemData.CreateCollection('Folder import',FolderRoot,Root+'folder-scan.hlc2',
    CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
  var OrdinaryArchive := FolderRoot+'ordinary.fb2.zip';
  TFile.Copy(ZipName,OrdinaryArchive);
  TFile.Copy(HtmlZip,FolderRoot+'html-only.zip');
  var Mixed:=FolderRoot+'mixed.zip';
  SourceZip:=TZipFile.Create;
  try
    SourceZip.Open(Mixed,zmWrite);
    SourceZip.Add(TEncoding.UTF8.GetBytes(FB2),'inner/book.fb2');
    SourceZip.Add(TEncoding.UTF8.GetBytes('<html><body>Другой формат.</body></html>'),'inner/book.html');
    SourceZip.Add(TEncoding.ASCII.GetBytes('MZ'),'inner/ignore.exe');
  finally SourceZip.Free; end;
  var MixedHash:=THashSHA2.GetHashStringFromFile(Mixed);
  var MangaSources:=TArray<string>.Create(GetEnvironmentVariable('HOMELIB_TEST_MANGA_ARCHIVE'),
    GetEnvironmentVariable('HOMELIB_TEST_MANGA_7Z'));
  var ExpectedFolderBooks:=4;
  for var Source in MangaSources do
  begin
    if Source='' then Continue;
    TFile.Copy(Source,FolderRoot+ExtractFileName(Source));
    Inc(ExpectedFolderBooks);
  end;
  var SavedSort:=Settings.EnableSort;
  Settings.EnableSort:=False;
  try
    for var Scan:=1 to 2 do
    begin
      if Scan=2 then
        TFile.SetLastWriteTimeUtc(OrdinaryArchive,TFile.GetLastWriteTimeUtc(OrdinaryArchive)+2);
      var FolderWorker:=TOOFB2Worker.Create(FolderCID,afZip);
      FolderWorker.FixtureProfile:=Profile;
      var Messages:=TStringList.Create;
      try
        TOORun(FolderWorker,False,Messages);
        Require(FolderWorker.Success,'The folder scanner did not complete');
        Require(TOOBookCount(SystemData,FolderCID)=ExpectedFolderBooks,
          'The folder scanner lost or duplicated an archive member after repeated scanning: '+Messages.Text);
      finally
        Messages.Free;
        FolderWorker.Free;
      end;
    end;
  finally Settings.EnableSort:=SavedSort; end;
  Catalog:=SystemData.GetCollection(FolderCID,True);
  Cursor:=Catalog.GetBookIterator(bmAll,False);
  var MixedCount:=0;
  while Cursor.Next(Book) do
    if SameFileName(Book.GetBookFileName,Mixed) then
    begin
      Inc(MixedCount);
      Member:=Book.GetBookStream(False,False);
      try
        Require(Assigned(Member),'The mixed archive member could not be opened');
        var Bytes: TBytes;
        SetLength(Bytes,Member.Size);
        Member.ReadBuffer(Bytes[0],Length(Bytes));
        if Book.FileExt='.fb2' then
          Require(TEncoding.UTF8.GetString(Bytes)=FB2,'FB2 resolved to a different archive member')
        else
          Require((Book.FileExt='.html') and TEncoding.UTF8.GetString(Bytes).Contains('Другой формат.'),
            'HTML resolved to a different archive member');
      finally Member.Free; end;
    end;
  Require(MixedCount=2,'Both same-name books must be readable from the original ZIP');
  Require(THashSHA2.GetHashStringFromFile(Mixed)=MixedHash,'The folder scanner changed the ZIP');
  for var Source in MangaSources do
  begin
    if Source='' then Continue;
    var OriginalArchiveHash:=THashSHA2.GetHashStringFromFile(Source);
    var ScannedPath:=FolderRoot+ExtractFileName(Source);
    Cursor:=Catalog.GetBookIterator(bmAll,False);
    var FoundComic:=False;
    while Cursor.Next(Book) do
      if SameFileName(Book.GetBookFileName,ScannedPath) then
      begin
        Require(not FoundComic,'The folder scanner split the comic into multiple books');
        CheckComic(Book,Source);
        FoundComic:=True;
      end;
    Require(FoundComic,'The folder scanner did not add the comic');
    Cursor:=nil;

    var BeforeImport:=TOOBookCount(SystemData,CID);
    AddFile(Source);
    var SelectedCatalog:=SystemData.GetCollection(CID,True);
    Require(TOOBookCount(SystemData,CID)=BeforeImport+1,
      'Selected-file import did not add exactly one comic');
    FoundComic:=False;
    for var Entry in SelectedCatalog.CaptureLocalBooks do
      if (Entry.Book.Title=ChangeFileExt(ExtractFileName(Source),'')) and
        SameText(Entry.Book.FileExt,ExtractFileExt(Source)) then
      begin
        CheckComic(Entry.Book,Source);
        FoundComic:=True;
      end;
    Require(FoundComic,'Selected-file import did not preserve the archive');
    Require(THashSHA2.GetHashStringFromFile(Source)=OriginalArchiveHash,'Import modified the original archive');
    Writeln('PASS 25-page comic from selected file and repeated folder scan: '+ExtractFileExt(Source));
  end;
  Writeln('PASS local batch, mixed folder import, member readback and local identity across INPX updates');

  var CalibreRoot:=Root+'calibre\';
  var CalibreBook:=CalibreRoot+'Автор\'+StringOfChar('а',100)+'\'+StringOfChar('б',100)+'\Название (1)\';
  var StandaloneImage:=CalibreRoot+'Иллюстрации\cover.jpg';
  Require(Length(CalibreBook+'Название.epub')>MAX_PATH,'The recursive fixture does not exercise a long path');
  ForceDirectories(DeletionNativePath(CalibreBook));
  ForceDirectories(DeletionNativePath(CalibreBook+'Пустая папка\'));
  ForceDirectories(ExtractFilePath(StandaloneImage));
  TFile.WriteAllText(CalibreRoot+'metadata.db','calibre database fixture',TEncoding.ASCII);
  TFile.WriteAllText(DeletionNativePath(CalibreBook+'metadata.opf'),CalibreOPF,TEncoding.UTF8);
  TFile.WriteAllBytes(DeletionNativePath(CalibreBook+'cover.jpg'),[$FF,$D8,$FF,$D9]);
  TFile.Copy(DeletionNativePath(CalibreBook+'cover.jpg'),StandaloneImage);
  TFile.Copy(EPUB,DeletionNativePath(CalibreBook+'Название.epub'));
  TFile.WriteAllText(DeletionNativePath(CalibreBook+'Название.fb2'),FB2,TEncoding.UTF8);
  var CalibreScan:=ReadLiveFolder(CalibreRoot);
  Require(Length(CalibreScan.Files)=3,'calibre sidecars were counted as books');
  var FoundEpub:=False;
  var FoundFb2:=False;
  var FoundImage:=False;
  for var FileItem in CalibreScan.Files do
  begin
    Require(FileItem.Ready,'A supported file was not readable: '+FileItem.Path);
    FoundEpub:=FoundEpub or (SameFileName(FileItem.Path,CalibreBook+'Название.epub') and (FileItem.MetadataRevision<>''));
    FoundFb2:=FoundFb2 or (SameFileName(FileItem.Path,CalibreBook+'Название.fb2') and (FileItem.MetadataRevision<>''));
    FoundImage:=FoundImage or (SameFileName(FileItem.Path,StandaloneImage) and (FileItem.MetadataRevision=''));
  end;
  Require(FoundEpub and FoundFb2 and FoundImage,'The scan excluded a book or a standalone image');
  Writeln('PASS live folder finds calibre books and ignores only companion files');
  // Keep the catalogue and its live-folder state outside the source library.
  var WatchStorePath:=Root+'calibre-watch.sqlite';
  var WatchStore:=TLiveFolderStore.Create(WatchStorePath);
  var CalibreCatalogRoot:=Root+'calibre-catalog\';
  ForceDirectories(CalibreCatalogRoot);
  var CalibreCID:=SystemData.CreateCollection('Calibre import',CalibreCatalogRoot,Root+'calibre-catalog.hlc2',
    CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
  try
    WatchStore.Add(SystemData.GetCollectionInfo(CalibreCID),CalibreRoot);
    var Watch:=WatchStore.Watches[0];
    TFile.Delete(StandaloneImage);
    ApplyLiveFolder(WatchStorePath,Watch,ReadLiveFolder(CalibreRoot),2);
    Catalog:=SystemData.GetCollection(CalibreCID,True);
    var Cards:=Catalog.CaptureLocalBooks;
    Require(Length(Cards)=2,'The same calibre metadata was not attached to both book formats');
    for var Item in Cards do
    begin
      Catalog.GetBookRecord(Item.Book.BookKey,Book,True);
      Require(Book.IsLinkedSource and (Book.Title='Название из calibre') and (Book.Lang='ru') and
        (Book.AuthorCount=1) and (Book.Authors[0].LastName='Пушкин') and (Book.Series='Серия из calibre') and
        (Book.SeqNumber=7) and (Book.Publisher='Издательство из calibre') and (Book.PubYear=2024) and
        (Book.ISBN='9781234567890') and (Book.KeyWords='Классика') and (Book.Annotation='Описание книги'),
        'The catalogue lost calibre metadata or the language fallback');
      var Opened:=Book.GetBookStream(True);
      try Require(Assigned(Opened) and (Opened.Size>0),'Linked book could not supply a stream from a long path');
      finally Opened.Free; end;
      TestReader:=TReaderDocument.Create;
      try
        TestReader.Load(PrepareReaderFile(Book,True));
        Require(TestReader.PlainText.Length>0,'The reader could not open a book from a long path');
      finally TestReader.Free; end;
      Catalog.SetReview(Book.BookKey,'Моя заметка');
    end;
    var OriginalEpubHash:=THashSHA2.GetHashStringFromFile(DeletionNativePath(CalibreBook+'Название.epub'));
    TFile.WriteAllText(DeletionNativePath(CalibreBook+'metadata.opf'),CalibreOPF.Replace('Название из calibre','Новое название')
      .Replace('Пушкин, Александр','Толстой, Лев').Replace('Александр Пушкин','Лев Толстой')
      .Replace('content="7.0"','content="8.0"'),TEncoding.UTF8);
    ApplyLiveFolder(WatchStorePath,Watch,ReadLiveFolder(CalibreRoot),2);
    ApplyLiveFolder(WatchStorePath,Watch,ReadLiveFolder(CalibreRoot),0);
    var MovedCalibreBook:=ExtractFilePath(ExcludeTrailingPathDelimiter(CalibreBook))+'Новое название (1)\';
    TDirectory.Move(DeletionNativePath(ExcludeTrailingPathDelimiter(CalibreBook)),
      DeletionNativePath(ExcludeTrailingPathDelimiter(MovedCalibreBook)));
    CalibreBook:=MovedCalibreBook;
    CalibreScan:=ReadLiveFolder(CalibreRoot);
    ApplyLiveFolder(WatchStorePath,Watch,CalibreScan,2);
    ApplyLiveFolder(WatchStorePath,Watch,CalibreScan,0);
    Catalog:=SystemData.GetCollection(CalibreCID,True);
    for var Item in Cards do
    begin
      Catalog.GetBookRecord(Item.Book.BookKey,Book,True);
      Require((Book.Title='Новое название') and (Book.SeqNumber=8) and
        (Book.AuthorCount=1) and (Book.Authors[0].LastName='Толстой') and (Catalog.GetReview(Book.BookKey)='Моя заметка'),
        'Updating calibre metadata replaced a catalogue identity or its personal note');
      Require(SameFileName(ExtractFilePath(Book.GetBookFileName),CalibreBook),
        'The live folder failed to follow a renamed long directory');
    end;
    Require((TOOBookCount(SystemData,CalibreCID)=2) and
      (THashSHA2.GetHashStringFromFile(DeletionNativePath(CalibreBook+'Название.epub'))=OriginalEpubHash),
      'Rechecking a calibre folder duplicated records or changed the source book');
  finally WatchStore.Free; end;
  Writeln('PASS calibre OPF metadata imports and refreshes independently of source books and personal data');
  Writeln('PASS nested paths exceed MAX_PATH through folder scan, catalogue, export streams, reader open and renames');

  var SelectedInput:=Root+'selected-opf-input\';
  var SelectedRoot:=Root+'selected-opf-catalog\';
  ForceDirectories(SelectedInput);
  ForceDirectories(SelectedRoot);
  TFile.Copy(EPUB,SelectedInput+'One.epub');
  TFile.Copy(EPUB,SelectedInput+'Another.epub');
  TFile.WriteAllText(SelectedInput+'One.opf',CalibreOPF.Replace('Название из calibre','Сведения выбранной книги'),TEncoding.UTF8);
  TFile.WriteAllText(SelectedInput+'metadata.opf',CalibreOPF.Replace('Название из calibre','Чужие сведения'),TEncoding.UTF8);
  TFile.Copy(OrdinaryArchive,SelectedInput+'Single.fb2.zip');
  TFile.WriteAllText(SelectedInput+'Single.opf',CalibreOPF.Replace('Название из calibre','Сведения для одного файла в ZIP'),TEncoding.UTF8);
  TFile.Copy(Mixed,SelectedInput+'Mixed.zip');
  TFile.WriteAllText(SelectedInput+'Mixed.opf',CalibreOPF.Replace('Название из calibre','Чужие сведения'),TEncoding.UTF8);
  var SelectedCID:=SystemData.CreateCollection('Selected books with OPF',SelectedRoot,Root+'selected-opf.hlc2',
    CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
  var SelectedWorker:=TLocalImportProbe.Create(SelectedCID,[SelectedInput+'One.epub',SelectedInput+'Another.epub',
    CalibreBook+'Название.epub',SelectedInput+'Single.fb2.zip',SelectedInput+'Mixed.zip']);
  SelectedWorker.Profile:=Profile;
  try
    TOORun(SelectedWorker);
    Require(SelectedWorker.Success and SelectedWorker.CommittedChanges,'Selected-book OPF import did not commit');
  finally SelectedWorker.Free; end;
  Catalog:=SystemData.GetCollection(SelectedCID,True);
  var SelectedTitles:=TStringList.Create;
  try
    for var Item in Catalog.CaptureLocalBooks do SelectedTitles.Add(Item.Book.Title);
    Require((SelectedTitles.Count=6) and (SelectedTitles.IndexOf('Сведения выбранной книги')>=0) and
      (SelectedTitles.IndexOf('Мой EPUB')>=0) and (SelectedTitles.IndexOf('Новое название')>=0) and
      (SelectedTitles.IndexOf('Сведения для одного файла в ZIP')>=0) and (SelectedTitles.IndexOf('Чужие сведения')<0),
      'Selected files used missing or unrelated OPF metadata: '+SelectedTitles.Text);
  finally SelectedTitles.Free; end;
  Writeln('PASS selected books use only matching OPF metadata, including a single book in an archive');

  var DatabaseRoot:=Root+'calibre-database-only\';
  var DatabaseBook:=DatabaseRoot+'Автор\Без OPF (42)\';
  var DataFile:=DatabaseBook+'Книга.fb2';
  var SecondFormat:=DatabaseBook+'Книга.epub';
  var OtherFile:=DatabaseBook+'Другая.fb2';
  ForceDirectories(DatabaseBook);
  SeedCalibreDatabase(DatabaseRoot+'metadata.db');
  var DatabaseHash:=THashSHA2.GetHashStringFromFile(DatabaseRoot+'metadata.db');
  TFile.WriteAllText(DataFile,FB2,TEncoding.UTF8);
  TFile.Copy(EPUB,SecondFormat);
  TFile.WriteAllText(OtherFile,FB2.Replace('Моя книга','Другая книга'),TEncoding.UTF8);
  var CoverName:=DatabaseBook+'cover.jpg';
  var CoverBitmap:=TBitmap.Create;
  var CoverJpeg:=TJPEGImage.Create;
  var EmbeddedCover:=TBytesStream.Create;
  try
    CoverBitmap.SetSize(47,73);
    CoverBitmap.Canvas.Brush.Color:=clTeal;
    CoverBitmap.Canvas.FillRect(Rect(0,0,CoverBitmap.Width,CoverBitmap.Height));
    CoverJpeg.Assign(CoverBitmap);
    CoverJpeg.SaveToFile(CoverName);
    CoverBitmap.SetSize(29,43);
    CoverBitmap.Canvas.Brush.Color:=clMaroon;
    CoverBitmap.Canvas.FillRect(Rect(0,0,CoverBitmap.Width,CoverBitmap.Height));
    CoverJpeg.Assign(CoverBitmap);
    CoverJpeg.SaveToStream(EmbeddedCover);
    TFile.WriteAllText(DataFile,FB2.Replace('<lang>',
      '<coverpage><image xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="#embedded.jpg"/></coverpage><lang>')
      .Replace('</FictionBook>','<binary id="embedded.jpg" content-type="image/jpeg">'+
      TNetEncoding.Base64.EncodeBytesToString(Copy(EmbeddedCover.Bytes,0,EmbeddedCover.Size))+'</binary></FictionBook>'),TEncoding.UTF8);
  finally EmbeddedCover.Free; CoverJpeg.Free; CoverBitmap.Free; end;
  ForceDirectories(DatabaseBook+'data\Карты');
  TFile.WriteAllText(DatabaseBook+'data\Пояснения.txt','Приложение',TEncoding.UTF8);
  TFile.Copy(CoverName,DatabaseBook+'data\Карты\Карта.jpg');
  ForceDirectories(DatabaseRoot+'.caltrash\books\777');
  TFile.Copy(DataFile,DatabaseRoot+'.caltrash\books\777\Удалённая.fb2');
  var DatabaseScan:=ReadLiveFolder(DatabaseRoot);
  Require(Length(DatabaseScan.Files)=3,'The Calibre scan included a sidecar, attachment or trashed book');
  Require(Length(ReadLiveFolder(DatabaseRoot+'.caltrash').Files)=0,'A watch on the trash scanned deleted books');
  var AttachmentFolder: string;
  var Attachments:=CalibreBookAttachments(DataFile,AttachmentFolder);
  Require((Length(Attachments)=2) and (IndexText('Карты\Карта.jpg',Attachments)>=0) and
    (IndexText('Пояснения.txt',Attachments)>=0) and (Length(CalibreBookAttachments(SecondFormat,AttachmentFolder))=2) and
    (Length(CalibreBookAttachments(OtherFile,AttachmentFolder))=0),'Calibre attachments did not stay with the registered formats');
  var LoadedCover:=LoadCalibreBookCover(OtherFile);
  try Require(not Assigned(LoadedCover),'An unrelated file received the Calibre cover'); finally LoadedCover.Free; end;
  LoadedCover:=LoadCalibreBookCover(SecondFormat);
  try
    Require(Assigned(LoadedCover) and (LoadedCover.Width=47) and (LoadedCover.Height=73),
      'The two formats did not share the Calibre cover');
  finally LoadedCover.Free; end;
  WatchStore:=TLiveFolderStore.Create(WatchStorePath);
  try
    WatchStore.Add(SystemData.GetCollectionInfo(CalibreCID),DatabaseRoot);
    var Watch:=WatchStore.Watches[1];
    ApplyLiveFolder(WatchStorePath,Watch,DatabaseScan,3);
    Catalog:=SystemData.GetCollection(CalibreCID,True);
    var Matched:=False;
    var Unmatched:=False;
    for var Item in Catalog.CaptureLocalBooks do
    begin
      Catalog.GetBookRecord(Item.Book.BookKey,Book,True);
      if SameFileName(Book.GetBookFileName,DataFile) then
      begin
        Matched:=(Book.Title='Название из базы') and (Book.AuthorCount=1) and
          (Book.Authors[0].LastName='Толстой') and (Book.Lang='es') and (Book.Series='Серия из базы') and
          (Book.SeqNumber=3) and (Book.Publisher='Издатель из базы') and (Book.PubYear=2022) and
          (Book.ISBN='9781234567890') and (Book.KeyWords='История') and (Book.Annotation='Аннотация из базы');
        var Details:=TfrmBookDetails.Create(nil);
        try
          Details.ConfigureDescription(Book,False,True);
          Details.FillBookInfo(Book,nil);
          var AttachmentsTab:=Details.FindComponent('BookAttachments') as TTabSheet;
          Require(Assigned(AttachmentsTab) and AttachmentsTab.TabVisible and
            (AttachmentsTab.PageIndex=Details.pcBookInfo.PageCount-1),'The attachment tab is absent or not at the end');
          var List:=AttachmentsTab.FindComponent('BookAttachmentFiles') as TListBox;
          Require(Assigned(List) and (List.Items.Count=2),'The book details do not list its attachments');
        finally Details.Free; end;
        var PreviewPanel:=TInfoPanel.Create(nil);
        var Preview:=TBookInfoPreview.CreateFor(nil,PreviewPanel);
        try
          var BookBefore:=THashSHA2.GetHashStringFromFile(DataFile);
          var CoverBefore:=THashSHA2.GetHashStringFromFile(CoverName);
          Preview.Load(Book,True,False,False);
          Require(PreviewCoverWidth(PreviewPanel,Preview)=47,'The Calibre cover did not take precedence');
          var SourceButton:=PreviewPanel.FindComponent('BookCoverSource') as TButton;
          var SourceMenu:=PreviewPanel.FindComponent('BookCoverSourceMenu') as TPopupMenu;
          Require(Assigned(SourceButton) and SourceButton.Visible and (SourceButton.Caption='Обложка Calibre ▾') and
            Assigned(SourceMenu) and SourceMenu.Items[0].Checked,'The Calibre cover is unlabelled');
          SourceMenu.Items[1].Click;
          Require((PreviewCoverWidth(PreviewPanel,Preview)=29) and SourceMenu.Items[1].Checked,
            'The cover menu did not switch to the book file');
          FreeAndNil(Preview);
          Preview:=TBookInfoPreview.CreateFor(nil,PreviewPanel);
          Preview.Load(Book,True,False,False);
          Require(PreviewCoverWidth(PreviewPanel,Preview)=29,'The chosen cover was forgotten when reopening the preview');
          SourceMenu.Items[0].Click;
          Require((PreviewCoverWidth(PreviewPanel,Preview)=47) and SourceMenu.Items[0].Checked and
            (THashSHA2.GetHashStringFromFile(DataFile)=BookBefore) and
            (THashSHA2.GetHashStringFromFile(CoverName)=CoverBefore),
            'Switching back to Calibre failed or changed a source file');
          var OriginalCover:=TFile.ReadAllBytes(CoverName);
          try
            TFile.WriteAllBytes(CoverName,[$FF,$D8,$FF,$D9]);
            Preview.Load(Book,True,False,False);
            Require(PreviewCoverWidth(PreviewPanel,Preview)=29,'A broken Calibre cover suppressed the embedded cover');
          finally TFile.WriteAllBytes(CoverName,OriginalCover); end;
        finally Preview.Free; PreviewPanel.Free; end;
      end;
      if SameFileName(Book.GetBookFileName,OtherFile) then Unmatched:=(Book.Title='Другая книга');
    end;
    Require(Matched and Unmatched,'The live folder failed to match the database record to its exact filename');
  finally WatchStore.Free; end;
  SelectedWorker:=TLocalImportProbe.Create(SelectedCID,[DataFile]);
  SelectedWorker.Profile:=Profile;
  try
    TOORun(SelectedWorker);
    Require(SelectedWorker.Success,'Selected-book import did not discover the calibre database');
  finally SelectedWorker.Free; end;
  Catalog:=SystemData.GetCollection(SelectedCID,True);
  var MatchedSelected:=False;
  for var Item in Catalog.CaptureLocalBooks do
    MatchedSelected:=MatchedSelected or (Item.Book.Title='Название из базы');
  Require(MatchedSelected and (THashSHA2.GetHashStringFromFile(DatabaseRoot+'metadata.db')=DatabaseHash),
    'Selected-book fallback did not read the metadata database intact');
  Writeln('PASS calibre database fallback matches the registered file and leaves metadata.db intact');
  Writeln('PASS calibre card shows its cover and attachments while live scan skips data and trash');
  Writeln('PASS calibre cover source label and per-book choice survive preview recreation without changing either file');

  var NestedCID:=SystemData.CreateCollection('Nested Calibre watch',Root,Root+'nested-calibre.hlc2',
    CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
  var NestedStore:=TLiveFolderStore.Create(Root+'nested-live.sqlite');
  try
    var AuthorDir:=DatabaseRoot+'Автор\';
    NestedStore.Add(SystemData.GetCollectionInfo(NestedCID),AuthorDir);
    var NestedWatch:=NestedStore.Watches[0];
    ApplyLiveFolder(Root+'nested-live.sqlite',NestedWatch,ReadLiveFolder(AuthorDir),3);
    // Metadata belonging to one book must not rename an unrelated neighbour.
    TFile.WriteAllText(DatabaseBook+'metadata.opf',CalibreOPF,TEncoding.UTF8);
    ApplyLiveFolder(Root+'nested-live.sqlite',NestedWatch,ReadLiveFolder(AuthorDir),2);
    ApplyLiveFolder(Root+'nested-live.sqlite',NestedWatch,ReadLiveFolder(AuthorDir),0);
    var NestedCatalog:=SystemData.GetCollection(NestedCID,True);
    var Matches:=0;
    for var Item in NestedCatalog.CaptureLocalBooks do
    begin
      NestedCatalog.GetBookRecord(Item.Book.BookKey,Book,True);
      if SameFileName(Book.GetBookFileName,DataFile) or SameFileName(Book.GetBookFileName,SecondFormat) then
      begin
        Require(Book.Title='Название из базы','Nested watch lost Calibre database metadata');
        Inc(Matches);
      end
      else Require(SameFileName(Book.GetBookFileName,OtherFile) and (Book.Title='Другая книга'),
        'Nested watch imported an attachment or assigned metadata to another book');
    end;
    Require((Matches=2) and (TOOBookCount(SystemData,NestedCID)=3),'Nested watch lost a book or duplicated a format');
    Require(THashSHA2.GetHashStringFromFile(DatabaseRoot+'metadata.db')=DatabaseHash,'Nested scan changed metadata.db');
  finally NestedStore.Free; end;
  Writeln('PASS nested author watch imports only registered Calibre metadata and repeat scanning is idempotent');

  // Optional exact reporter samples. Add each through the same worker that
  // handles the menu and Explorer, into a separate temporary collection.
  var ReportSamples:=GetEnvironmentVariable('HOMELIB_TEST_IMPORT_FIXTURES');
  if ReportSamples<>'' then
  begin
    var ReportRoot:=Root+'report-imports\'; ForceDirectories(ReportRoot);
    var ReportCID:=SystemData.CreateCollection('Reported book imports',ReportRoot,Root+'report-imports.hlc2',
      CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
    var Samples:=TDirectory.GetFiles(ReportSamples,'*.zip');
    Require(Length(Samples)=8,'Reporter sample set is incomplete');
    for var Sample in Samples do
    begin
      var Hash:=THashSHA2.GetHashStringFromFile(Sample);
      var Worker:=TLocalImportProbe.Create(ReportCID,[Sample]);
      var Messages:=TStringList.Create;
      Worker.Profile:=Profile;
      try
        TOORun(Worker,False,Messages);
        Require(THashSHA2.GetHashStringFromFile(Sample)=Hash,'Import changed an attached archive');
        Writeln('REPORT import ',ExtractFileName(Sample),' committed=',Ord(Worker.CommittedChanges),
          ' messages=',Messages.Text.Trim.Replace(#13,' ').Replace(#10,' ')); Flush(Output);
        var SampleName:=ExtractFileName(Sample);
        var Expected:=SampleName.StartsWith('ВАЛЬДИРА+') or SampleName.StartsWith('2002+') or
          SampleName.StartsWith('Рев+') or SampleName.StartsWith('Максим+');
        Require(Worker.CommittedChanges=Expected,'Unexpected import result: '+SampleName);
        if not Expected then
          if SampleName.StartsWith('Орловский+') then
            Require(Messages.Text.Contains('нулевые байты'),'The zeroed book lacks a damage diagnosis')
          else Require(Messages.Text.Contains('обрывается'),'The truncated book lacks a damage diagnosis');
      finally Messages.Free; Worker.Free; end;
    end;
    Catalog:=SystemData.GetCollection(ReportCID,True);
    Cursor:=Catalog.GetBookIterator(bmAll,False);
    var RecognizedEPUB:=0; var RepairedFB2:=0;
    while Cursor.Next(Book) do
    begin
      var Prepared:=PrepareReaderFile(Book,True);
      TestReader:=TReaderDocument.Create;
      try
        TestReader.Load(Prepared);
        Require(TestReader.PlainText.Length>500,'The imported book lost its text');
        if SameText(ExtractFileExt(Prepared),'.epub') then
        begin
          Require(TestReader.ImageCount>0,'The imported EPUB lost its illustration');
          Inc(RecognizedEPUB);
        end
        else
        begin
          Require(TestReader.Warnings.Text.Contains('Исправлена разметка FB2'),
            'The imported FB2 did not report its reading repair');
          Inc(RepairedFB2);
        end;
      finally TestReader.Free; end;
    end;
    Require(RecognizedEPUB=2,'The two mislabeled reporter EPUBs did not both reopen');
    Require(RepairedFB2=3,'The three recoverable reporter FB2 files did not all reopen');
  end;
end;
