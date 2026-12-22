{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit frm_CollectionTextSearch;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  unit_Globals, unit_CollectionTextIndex, unit_CollectionTextWorker, unit_ContextToolGuide;

type
  TOpenCollectionTextHit = procedure(const Collection: TCollectionInfo;
    const Hit: TCollectionTextHit; const Phrase: string) of object;

  TfrmCollectionTextSearch = class(TForm)
  private type
    TCountThread = class(TThread)
    private
      Collection: TCollectionInfo;
      BookCount: Int64;
      function Canceled: Boolean;
    protected
      procedure Execute; override;
    public
      constructor Create(const Source: TCollectionInfo);
    end;
    TIndexLookupThread = class(TThread)
    private
      Collection: TCollectionInfo;
      Folder, ExtraFolder, SelectedFile, FoundFile, ErrorMessage: string;
      Ambiguous: Boolean;
    protected
      procedure Execute; override;
    public
      constructor Create(const Source: TCollectionInfo;
        const DefaultFolder, SavedFolder, ExistingFile: string);
      destructor Destroy; override;
    end;
    TExcerptThread = class(TThread)
    private
      Collection: TCollectionInfo;
      Phrase: string;
      Hit: TCollectionTextHit;
      function Canceled: Boolean;
    protected
      procedure Execute; override;
    public
      constructor Create(const Source: TCollectionInfo; const Query: string; const Match: TCollectionTextHit);
    end;
    TSearchRow = record
      Title: string;
      Hit: TCollectionTextHit;
    end;
    TMoveThread = class(TThread)
    private
      SourceFile, TargetFile, StagedFile, ErrorMessage: string;
      Percent: Integer;
      function IsCanceled: Boolean;
    protected
      procedure Execute; override;
    public
      constructor Create(const Source, Target: string);
      destructor Destroy; override;
    end;
    TSearchThread = class(TThread)
    private
      Collection: TCollectionInfo;
      IndexPath, QueryText: string;
      Offset: Integer;
      ErrorMessage: string;
      HasMore: Boolean;
      NextCursor, Checked: Integer;
      VerifyingPhrases: Boolean;
      Rows: TArray<TSearchRow>;
      function Canceled: Boolean;
    protected
      procedure Execute; override;
    public
      constructor Create(const Source: TCollectionInfo; const FileName, Query: string; PageOffset: Integer);
    end;
  private
    FCollection: TCollectionInfo;
    FDefaultIndexPath, FIndexPath, FSettingsFile, FQuery, FPendingQuery: string;
    FWorker: TCollectionTextWorker;
    FQueryWorker: TSearchThread;
    FCountWorker: TCountThread;
    FIndexLookup: TIndexLookupThread;
    FExcerptWorker: TExcerptThread;
    FMoveWorker: TMoveThread;
    FBookCount, FEstimateFree: Int64;
    FLayout: TCollectionTextLayout;
    FResults: TArray<TCollectionTextHit>;
    FSearch, FIndex, FRebuild, FDelete, FMove, FAttach, FPrevious, FNext, FOpen: TButton;
    FPhrase, FFolder: TEdit;
    FProgress, FResultStatus, FStorage, FSetupEstimate: TLabel;
    FSetupFastPhrases: TCheckBox;
    FMatches: TListView;
    FTimer: TTimer;
    FSearchGuide: TContextToolGuide;
    FPageIndex, FNextOffset: Integer;
    FPageStarts: TArray<Integer>;
    FPaused, FPausing, FPageAfter, FCancellingSearch, FTriedIndexLookup: Boolean;
    FOnOpenHit: TOpenCollectionTextHit;
    procedure CheckWorker(Sender: TObject);
    procedure CheckSearch;
    procedure CheckExcerpt;
    procedure StartIndex;
    function ConfirmCreateIndex(Rebuild: Boolean = False): Boolean;
    function SelectedSetupLayout: TCollectionTextLayout;
    procedure EstimateModeChanged(Sender: TObject);
    function EstimateText(Layout: TCollectionTextLayout): string;
    procedure RefreshStorage;
    procedure ShowStorage(Bytes, FreeBytes: Int64);
    procedure MoveIndexClick(Sender: TObject);
    procedure CheckMove;
    procedure AttachIndexClick(Sender: TObject);
    procedure CheckIndexLookup;
    procedure LoadIndexFolder;
    procedure SaveIndexPath(const FileName: string);
    procedure ResetIndex;
    procedure IndexClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    procedure RebuildClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure SearchClick(Sender: TObject);
    procedure ChangePage(Sender: TObject);
    procedure PhraseKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure OpenClick(Sender: TObject);
    procedure ResultsChanged(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure ReadPage(Page: Integer);
    procedure RefreshButtons;
  protected
    procedure DoShow; override;
    procedure DoHide; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor CreateForCollection(AOwner: TComponent; const Collection: TCollectionInfo;
      const ProfileDir: string; const OpenHit: TOpenCollectionTextHit);
    destructor Destroy; override;
    property Collection: TCollectionInfo read FCollection;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Math, System.IniFiles, System.RegularExpressions, System.SyncObjs,
  Winapi.Windows, Winapi.Messages, Winapi.CommCtrl, Vcl.Dialogs, Vcl.Graphics, SQLiteWrap,
  unit_AtomicIniFile, unit_CollectionSpace,
  unit_CollectionTextSource, unit_ReaderTextPhrase, unit_HelpTopics, unit_MHLTheme;

const
  PageSize = 24;
  CandidateLimit = 48;
  BookTextHelpAnchor = 'book-text';

type
  TCollectionTextPhraseEdit = class(TEdit)
  protected
    procedure DoSetTextHint(const Value: string); override;
    procedure WndProc(var Message: TMessage); override;
  end;

procedure TCollectionTextPhraseEdit.DoSetTextHint(const Value: string);
begin
  if HandleAllocated then
    SendMessage(Handle,EM_SETCUEBANNER,WPARAM(1),LPARAM(PChar(Value)));
end;

procedure TCollectionTextPhraseEdit.WndProc(var Message: TMessage);
var DC: HDC; Paint: TPaintStruct; OwnDC: Boolean; Canvas: TCanvas; Bounds: TRect;
begin
  if ((Message.Msg<>WM_PAINT) and (Message.Msg<>WM_PRINTCLIENT)) or not MHLThemeDark or
    (TextHint='') or (GetTextLen<>0) then
  begin
    inherited;
    Exit;
  end;
  // The native cue is too dim on dark fields. Keep the native edit and cue
  // for input and accessibility, and draw only the empty client's caption.
  DC:=HDC(Message.WParam);
  OwnDC:=(Message.Msg=WM_PAINT) and (DC=0);
  if OwnDC then DC:=BeginPaint(Handle,Paint);
  if DC=0 then Exit;
  Canvas:=TCanvas.Create;
  try
    Canvas.Handle:=DC;
    Canvas.Brush.Color:=Color;
    Canvas.FillRect(ClientRect);
    Canvas.Font.Assign(Font);
    var Paper:=ColorToRGB(Color);
    var Ink:=ColorToRGB(Font.Color);
    Canvas.Font.Color:=RGB((GetRValue(Paper)+3*GetRValue(Ink)) div 4,
      (GetGValue(Paper)+3*GetGValue(Ink)) div 4,(GetBValue(Paper)+3*GetBValue(Ink)) div 4);
    Canvas.Brush.Style:=bsClear;
    Bounds:=ClientRect;
    SendMessage(Handle,EM_GETRECT,0,LPARAM(@Bounds));
    Bounds.Top:=0;
    Bounds.Bottom:=ClientHeight;
    DrawText(Canvas.Handle,PChar(TextHint),Length(TextHint),Bounds,DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
    Message.Result:=0;
  finally
    Canvas.Handle:=0;
    Canvas.Free;
    if OwnDC then EndPaint(Handle,Paint);
  end;
end;

function IndexSizeText(Bytes: Int64): string;
begin
  if Bytes>=IndexDiskReserve then Result := FormatFloat('0.#',Bytes/(1024.0*1024*1024))+' ГиБ'
  else Result := FormatFloat('0.#',Bytes/(1024.0*1024))+' МиБ';
end;

procedure DeleteIndexFiles(const FileName: string);
begin
  for var Suffix in TArray<string>.Create('', '-wal', '-shm', '-journal') do
    if TFile.Exists(FileName+Suffix) then TFile.Delete(FileName+Suffix);
end;

constructor TfrmCollectionTextSearch.TIndexLookupThread.Create(const Source: TCollectionInfo;
  const DefaultFolder, SavedFolder, ExistingFile: string);
begin
  inherited Create(False);
  Collection := Source;
  Folder := DefaultFolder;
  ExtraFolder := SavedFolder;
  SelectedFile := ExistingFile;
end;

destructor TfrmCollectionTextSearch.TIndexLookupThread.Destroy;
begin
  ShutdownThread;
  inherited;
end;

procedure TfrmCollectionTextSearch.TIndexLookupThread.Execute;
  procedure FindIn(const Directory: string);
  begin
    if not TDirectory.Exists(Directory) then Exit;
    for var FileName in TDirectory.GetFiles(Directory,'*.sqlite') do
    begin
      if Terminated then Exit;
      try
        if not ExistingCollectionTextIndexMatches(Collection,FileName) then Continue;
      except
        on E: Exception do Continue; // Other databases, damaged or inaccessible files.
      end;
      if FoundFile<>'' then
      begin
        FoundFile := '';
        Ambiguous := True;
        Exit;
      end;
      FoundFile := FileName;
    end;
  end;
begin
  try
    if SelectedFile<>'' then
    begin
      if ExistingCollectionTextIndexMatches(Collection,SelectedFile) then FoundFile := SelectedFile;
      Exit;
    end;
    FindIn(Folder);
    if not Terminated and not Ambiguous and (ExtraFolder<>'') and not SameFileName(Folder,ExtraFolder) then
      FindIn(ExtraFolder);
  except on E: Exception do
    if SelectedFile<>'' then ErrorMessage := E.Message;
  end;
end;

function SelectIndexFolder(Owner: TWinControl; var Folder: string): Boolean;
var Picker: TFileOpenDialog;
begin
  Picker := TFileOpenDialog.Create(Owner);
  try
    Picker.Title := 'Выберите папку для индекса';
    Picker.Options := [fdoPickFolders,fdoPathMustExist,fdoForceFileSystem,fdoNoChangeDir];
    if DirectoryExists(Folder) then Picker.DefaultFolder := Folder;
    Result := Picker.Execute(Owner.Handle);
    if Result then Folder := TPath.GetFullPath(Picker.FileName);
  finally Picker.Free; end;
end;

constructor TfrmCollectionTextSearch.TMoveThread.Create(const Source, Target: string);
var ID: TGUID;
begin
  inherited Create(False);
  if CreateGUID(ID)<>0 then raise EInOutError.Create('Не удалось задать имя копии индекса.');
  SourceFile := Source;
  TargetFile := Target;
  StagedFile := Target + '.copy-' + GUIDToString(ID);
end;

function TfrmCollectionTextSearch.TMoveThread.IsCanceled: Boolean;
begin
  Result := Terminated;
end;

destructor TfrmCollectionTextSearch.TMoveThread.Destroy;
begin
  ShutdownThread;
  if StagedFile<>'' then
    try DeleteIndexFiles(StagedFile);
    except on E: Exception do ; end;
  inherited;
end;

procedure TfrmCollectionTextSearch.TMoveThread.Execute;
var Index, Copy: TCollectionTextIndex; Required, FreeBytes: Int64; NextCheck: UInt64;
begin
  try
    if TFile.Exists(TargetFile) then raise EInOutError.Create('В этой папке уже есть индекс коллекции.');
    Index := TCollectionTextIndex.Create(SourceFile,True);
    try
      Required := Index.SnapshotBytes;
      FreeBytes := CollectionDiskFree(ExtractFileDir(TargetFile));
      if not IndexHasSpace(FreeBytes,Required) then
        raise EInOutError.Create('На диске назначения нужно свободное место: '+IndexSizeText(Required+IndexDiskReserve)+'.');
      NextCheck := GetTickCount64+1000;
      Index.CopyTo(StagedFile,
        procedure(CopiedPages, TotalPages: Integer)
        begin
          if Terminated then Abort;
          if TotalPages>0 then
            TInterlocked.Exchange(Percent,Integer(Int64(CopiedPages)*100 div TotalPages));
          if GetTickCount64>=NextCheck then
          begin
            if not IndexHasSpace(CollectionDiskFree(ExtractFileDir(TargetFile))) then
              raise EInOutError.Create('На диске назначения закончилось свободное место.');
            NextCheck := GetTickCount64+1000;
          end;
        end);
      Copy := TCollectionTextIndex.Create(StagedFile,True);
      try
        if (Copy.Layout<>Index.Layout) or (Copy.SnapshotBytes<>Required) then
          raise EReadError.Create('Размер копии индекса изменился во время переноса.');
      finally Copy.Free; end;
    finally Index.Free; end;
  except on E: Exception do
    if not Terminated then ErrorMessage := E.Message;
  end;
end;

constructor TfrmCollectionTextSearch.TCountThread.Create(const Source: TCollectionInfo);
begin
  inherited Create(False);
  Collection := Source;
  BookCount := -1;
end;

function TfrmCollectionTextSearch.TCountThread.Canceled: Boolean;
begin
  Result := Terminated;
end;

procedure TfrmCollectionTextSearch.TCountThread.Execute;
begin
  SQLiteCancelCallback := Canceled;
  try
    try
      BookCount := CountCollectionTextBooks(Collection);
    except on E: Exception do BookCount := -1; end;
  finally
    SQLiteCancelCallback := nil;
  end;
end;

constructor TfrmCollectionTextSearch.TExcerptThread.Create(const Source: TCollectionInfo;
  const Query: string; const Match: TCollectionTextHit);
begin
  inherited Create(False);
  Collection := Source;
  Phrase := Query;
  Hit := Match;
end;

function TfrmCollectionTextSearch.TExcerptThread.Canceled: Boolean;
begin
  Result := Terminated;
end;

procedure TfrmCollectionTextSearch.TExcerptThread.Execute;
var Book: TBookRecord; Revision, Text: string; Source: TStream; CancelCheck: TFunc<Boolean>;
begin
  CancelCheck := function: Boolean begin Result := Terminated; end;
  SQLiteCancelCallback := Canceled;
  try
    try
      if Terminated then Exit;
      if TryReadCollectionTextBook(Collection,Hit.BookID,Book) and
        TryCollectionTextRevision(Book,Revision) and (Revision=Hit.SourceRevision) then
      begin
        Source := Book.GetBookStream(True,False,CancelCheck);
        try
          if Assigned(Source) then
          begin
            Text := ExtractCollectionText(Source,Book.FileExt,CancelCheck);
            if TryCollectionTextRevision(Book,Revision) and (Revision=Hit.SourceRevision) then
              FillCollectionTextHit(Text,Phrase,Hit);
          end;
        finally
          Source.Free;
        end;
      end;
    except on E: Exception do
      if not Terminated then Hit.Snippet := 'Отрывок недоступен.';
    end;
    if Terminated then Exit;
    if Hit.Snippet='' then Hit.Snippet := 'Отрывок недоступен.';
    Hit.NeedsSnippet := False;
  finally
    SQLiteCancelCallback := nil;
  end;
end;

constructor TfrmCollectionTextSearch.TSearchThread.Create(const Source: TCollectionInfo;
  const FileName, Query: string; PageOffset: Integer);
begin
  inherited Create(False);
  Collection := Source;
  IndexPath := FileName;
  QueryText := Query;
  Offset := PageOffset;
end;

function TfrmCollectionTextSearch.TSearchThread.Canceled: Boolean;
begin
  Result := Terminated;
end;

procedure TfrmCollectionTextSearch.TSearchThread.Execute;
var
  Index: TCollectionTextIndex;
  Hits: TArray<TCollectionTextHit>;
  Book: TBookRecord; Hit: TCollectionTextHit;
  Revision: string;
  Terms: TArray<string>;
  Expression: TRegEx;
  Count, Consumed, Limit: Integer;
  CandidatesOnly, HasMask, Relocated: Boolean;
  Deadline: UInt64;
  SavedCancel: TSQLiteCancelCallback;
  CancelCheck: TFunc<Boolean>;

  function ConfirmPhrase(const Book: TBookRecord; var Hit: TCollectionTextHit): Boolean;
  var Source: TStream;
  begin
    Result := False;
    try
      Source := Book.GetBookStream(True,False,CancelCheck);
      try
        if Assigned(Source) then
          Result := TryFillCollectionTextHit(ExtractCollectionText(Source,Book.FileExt,CancelCheck),Expression,Hit)
            and TryCollectionTextRevision(Book,Revision) and (Revision=Hit.SourceRevision);
      finally Source.Free; end;
    except
      on E: EAbort do raise;
      on E: EOutOfMemory do raise;
      on E: EAccessViolation do raise;
      on E: Exception do Result := False;
    end;
  end;

begin
  CancelCheck := function: Boolean begin Result := Terminated; end;
  SavedCancel := SQLiteCancelCallback;
  SQLiteCancelCallback := Canceled;
  try
    try
      if not BuildCollectionTextPhrase(QueryText,Terms,Expression,HasMask) then Exit;
      Index := TCollectionTextIndex.Create(IndexPath, True);
      try
        CandidatesOnly := (Index.Layout=ctlTerms) or HasMask;
        VerifyingPhrases := HasMask or (CandidatesOnly and (Length(Terms)>1));
        Limit := PageSize;
        if VerifyingPhrases then Limit := CandidateLimit;
        SetLength(Rows, PageSize);
        Count := 0;
        NextCursor := Offset;
        Deadline := GetTickCount64 + 1500;
        repeat
          if CandidatesOnly then Hits := Index.FindTermCandidates(QueryText,Limit+1,NextCursor)
          else Hits := Index.FindPhrase(QueryText,Limit+1,NextCursor);
          Consumed := 0;
          for var I := 0 to Min(High(Hits),Limit-1) do
          begin
            if Terminated then Exit;
            Hit := Hits[I];
            Inc(Consumed);
            if CandidatesOnly then NextCursor := Hit.BookID else Inc(NextCursor);
            if not TryReadCollectionTextBook(Collection,Hit.BookID,Book) or
              not TryCollectionTextRevision(Book,Revision) or
              not CollectionTextRevisionMatches(Book,Hit.SourceRevision,Revision) then Continue;
            Relocated := Revision<>Hit.SourceRevision;
            Hit.SourceRevision := Revision;
            if VerifyingPhrases or Relocated then
            begin
              Inc(Checked);
              if not ConfirmPhrase(Book,Hit) then Continue;
            end;
            Rows[Count].Title := Book.Title;
            Rows[Count].Hit := Hit;
            Inc(Count);
            if Count=PageSize then Break;
          end;
          HasMore := Consumed<Length(Hits);
        until (Count>0) or not HasMore or (GetTickCount64>=Deadline) or Terminated;
        SetLength(Rows,Count);
      finally
        Index.Free;
      end;
    except
      on E: Exception do
        if not Terminated then ErrorMessage := E.Message;
    end;
  finally
    SQLiteCancelCallback := SavedCancel;
  end;
end;

constructor TfrmCollectionTextSearch.CreateForCollection(AOwner: TComponent;
  const Collection: TCollectionInfo; const ProfileDir: string; const OpenHit: TOpenCollectionTextHit);
var TopPanel, BottomPanel: TPanel; Column: TListColumn; CloseButton: TButton; FolderLabel: TLabel;

  function Button(Parent: TWinControl; const Name, Text: string; X,Y,W: Integer;
    Click: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Parent;
    Result.Name := Name;
    Result.Caption := Text;
    Result.SetBounds(X,Y,W,29);
    Result.OnClick := Click;
  end;

begin
  inherited CreateNew(AOwner);
  FCollection := Collection;
  FBookCount := -1;
  FDefaultIndexPath := CollectionTextIndexPath(ProfileDir,Collection);
  FSettingsFile := TPath.Combine(ProfileDir,'text-index.ini');
  LoadIndexFolder;
  FOnOpenHit := OpenHit;
  Caption := 'Поиск по текстам книг — ' + Collection.DisplayName;
  Position := poMainFormCenter;
  KeyPreview := True;
  HelpContext := 126;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  ClientWidth := 780;
  ClientHeight := 510;
  Constraints.MinWidth := 640;
  Constraints.MinHeight := 420;

  TopPanel := TPanel.Create(Self);
  TopPanel.Parent := Self;
  TopPanel.Align := alTop;
  TopPanel.Height := 168;
  TopPanel.BevelOuter := bvNone;
  FPhrase := TCollectionTextPhraseEdit.Create(Self);
  FPhrase.Parent := TopPanel;
  FPhrase.Name := 'CollectionTextPhrase';
  FPhrase.Text := '';
  FPhrase.TextHint := 'Слово, фраза или маска, например пере*';
  FPhrase.MaxLength := 512;
  FPhrase.MaxLength := 256;
  FPhrase.SetBounds(12,12,620,27);
  FPhrase.Anchors := [akLeft,akTop,akRight];
  FPhrase.OnKeyDown := PhraseKeyDown;
  FSearch := Button(TopPanel,'CollectionTextFind','Найти',638,11,94,SearchClick);
  FSearch.Anchors := [akTop,akRight];
  FSearchGuide := TContextToolGuide.CreateForTool(Self,TopPanel,'collection-text-search',
    'Как искать по текстам книг',
    'Введите слово или фразу и нажмите «Найти».',
    'При первом поиске HomeLibre предложит создать индекс для FB2, EPUB и TXT.'+sLineBreak+sLineBreak+
    'Выберите результат и нажмите «Открыть найденное», чтобы перейти к совпадению в читалке.',
    HelpContext,BookTextHelpAnchor);
  FSearchGuide.HelpButton.Name := 'CollectionTextHelp';
  FSearchGuide.HelpButton.SetBounds(738,11,29,29);
  FIndex := Button(TopPanel,'CollectionTextIndex','Создать индекс',12,48,161,IndexClick);
  FRebuild := Button(TopPanel,'CollectionTextRebuild','Перестроить…',179,48,125,RebuildClick);
  FDelete := Button(TopPanel,'CollectionTextDelete','Удалить индекс…',310,48,139,DeleteClick);
  FMove := Button(TopPanel,'CollectionTextMove','Перенести индекс…',455,48,145,MoveIndexClick);
  FolderLabel := TLabel.Create(Self);
  FolderLabel.Parent := TopPanel;
  FolderLabel.SetBounds(12,89,99,19);
  FolderLabel.Caption := 'Папка индекса';
  FFolder := TEdit.Create(Self);
  FFolder.Parent := TopPanel;
  FFolder.Name := 'CollectionTextFolder';
  FFolder.ReadOnly := True;
  FFolder.SetBounds(114,84,472,25);
  FFolder.Anchors := [akLeft,akTop,akRight];
  FFolder.Text := ExtractFileDir(FIndexPath);
  FAttach := Button(TopPanel,'CollectionTextAttach','Подключить индекс…',595,83,172,AttachIndexClick);
  FAttach.Anchors := [akTop,akRight];
  FStorage := TLabel.Create(Self);
  FStorage.Parent := TopPanel;
  FStorage.AutoSize := False;
  FStorage.SetBounds(12,116,755,20);
  FStorage.Anchors := [akLeft,akTop,akRight];
  FProgress := TLabel.Create(Self);
  FProgress.Parent := TopPanel;
  FProgress.AutoSize := False;
  FProgress.ShowAccelChar := False;
  FProgress.SetBounds(12,140,755,22);
  FProgress.Anchors := [akLeft,akTop,akRight];
  if not TFile.Exists(FIndexPath) then
    FProgress.Caption := 'Индекс выключен. Введите запрос или нажмите «Создать индекс».'
  else FProgress.Caption := 'Индекс готов к поиску.';

  BottomPanel := TPanel.Create(Self);
  BottomPanel.Parent := Self;
  BottomPanel.Align := alBottom;
  BottomPanel.Height := 74;
  BottomPanel.BevelOuter := bvNone;
  FResultStatus := TLabel.Create(Self);
  FResultStatus.Parent := BottomPanel;
  FResultStatus.AutoSize := False;
  FResultStatus.SetBounds(12,7,755,21);
  FResultStatus.Anchors := [akLeft,akRight,akTop];
  FPrevious := Button(BottomPanel,'CollectionTextPrevious','Назад',12,35,94,ChangePage);
  FNext := Button(BottomPanel,'CollectionTextNext','Дальше',112,35,94,ChangePage);
  FOpen := Button(BottomPanel,'CollectionTextOpen','Открыть найденное',496,35,164,OpenClick);
  FOpen.Anchors := [akRight,akTop];
  CloseButton := Button(BottomPanel,'CollectionTextClose','Скрыть',666,35,101,CloseClick);
  CloseButton.Anchors := [akRight,akTop];
  CloseButton.ModalResult := mrCancel;
  CloseButton.Cancel := True;

  FMatches := TListView.Create(Self);
  FMatches.Parent := Self;
  FMatches.Name := 'CollectionTextResults';
  FMatches.Align := alClient;
  FMatches.ReadOnly := True;
  FMatches.RowSelect := True;
  FMatches.ViewStyle := vsReport;
  FMatches.OnChange := ResultsChanged;
  FMatches.OnDblClick := OpenClick;
  Column := FMatches.Columns.Add;
  Column.Caption := 'Книга';
  Column.Width := 240;
  Column := FMatches.Columns.Add;
  Column.Caption := 'Фрагмент';
  Column.Width := 512;

  FTimer := TTimer.Create(Self);
  FTimer.Interval := 350;
  FTimer.OnTimer := CheckWorker;
  ApplyMHLControlTheme(Self);
  RefreshButtons;
end;

destructor TfrmCollectionTextSearch.Destroy;
begin
  if Assigned(FTimer) then FTimer.Enabled := False;
  if Assigned(FCountWorker) then FCountWorker.Terminate;
  if Assigned(FExcerptWorker) then FExcerptWorker.Terminate;
  FIndexLookup.Free;
  FCountWorker.Free;
  FExcerptWorker.Free;
  FMoveWorker.Free;
  if Assigned(FQueryWorker) then
  begin
    FQueryWorker.Terminate;
    FQueryWorker.Free;
  end;
  FWorker.Free;
  inherited;
end;

procedure TfrmCollectionTextSearch.DoShow;
begin
  inherited;
  if FPhrase.CanFocus then FPhrase.SetFocus;
  if not TFile.Exists(FIndexPath) and (FBookCount<0) and not Assigned(FCountWorker) then
    FCountWorker := TCountThread.Create(FCollection);
  if not FTriedIndexLookup and not TFile.Exists(FIndexPath) then
  begin
    FTriedIndexLookup := True;
    FProgress.Caption := 'Ищем существующий индекс…';
    FIndexLookup := TIndexLookupThread.Create(FCollection,ExtractFileDir(FDefaultIndexPath),
      ExtractFileDir(FIndexPath),'');
  end;
  RefreshStorage;
  RefreshButtons;
  FSearchGuide.FirstUse;
end;

procedure TfrmCollectionTextSearch.DoHide;
begin
  if Assigned(FSearchGuide) then FSearchGuide.Hide;
  inherited;
end;

procedure TfrmCollectionTextSearch.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if Key=VK_F1 then
  begin
    Key := 0;
    ShowHelpTopic(HelpContext,BookTextHelpAnchor);
  end;
  inherited;
end;

procedure TfrmCollectionTextSearch.RefreshStorage;
begin
  ShowStorage(CollectionTextIndexBytes(FIndexPath),CollectionDiskFree(ExtractFileDir(FIndexPath)));
end;

procedure TfrmCollectionTextSearch.ShowStorage(Bytes, FreeBytes: Int64);
begin
  FStorage.Caption := 'Индекс занимает '+IndexSizeText(Bytes);
  if FreeBytes>=0 then FStorage.Caption := FStorage.Caption + ' · свободно '+IndexSizeText(FreeBytes);
end;

procedure TfrmCollectionTextSearch.LoadIndexFolder;
var Ini: TMemIniFile; Folder, FileName, Key: string;
begin
  FIndexPath := FDefaultIndexPath;
  if not TFile.Exists(FSettingsFile) then Exit;
  Ini := TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Key := ExtractFileName(FDefaultIndexPath);
    FileName := Ini.ReadString('Files',Key,'');
    if FileName<>'' then FIndexPath := TPath.Combine(ExtractFileDir(FSettingsFile),FileName)
    else
    begin
      Folder := Ini.ReadString('Folders',Key,'');
      if (Folder<>'') and TPath.IsPathRooted(Folder) then
        FIndexPath := TPath.Combine(Folder,Key);
    end;
  finally
    Ini.Free;
  end;
end;

procedure TfrmCollectionTextSearch.SaveIndexPath(const FileName: string);
var Ini: TMemIniFile; Key, Stored, Profile: string;
begin
  if SameFileName(FileName,FIndexPath) then Exit;
  Key := ExtractFileName(FDefaultIndexPath);
  Profile := IncludeTrailingPathDelimiter(ExtractFileDir(FSettingsFile));
  Stored := FileName;
  if FileName.StartsWith(Profile,True) then Stored := Copy(FileName,Length(Profile)+1,MaxInt);
  Ini := TMemIniFile.Create(FSettingsFile,TEncoding.UTF8);
  try
    Ini.DeleteKey('Folders',Key);
    if SameFileName(FileName,FDefaultIndexPath) then Ini.DeleteKey('Files',Key)
    else Ini.WriteString('Files',Key,Stored);
    SaveMemIniFileAtomically(Ini);
  finally
    Ini.Free;
  end;
  FIndexPath := FileName;
  FFolder.Text := ExtractFileDir(FileName);
end;

procedure TfrmCollectionTextSearch.AttachIndexClick(Sender: TObject);
var Picker: TFileOpenDialog;
begin
  if Assigned(FIndexLookup) or Assigned(FWorker) or Assigned(FQueryWorker) or Assigned(FMoveWorker) then Exit;
  Picker := TFileOpenDialog.Create(Self);
  try
    Picker.Title := 'Выберите файл индекса поиска';
    Picker.Options := [fdoFileMustExist,fdoPathMustExist,fdoForceFileSystem,fdoNoChangeDir];
    with Picker.FileTypes.Add do
    begin
      DisplayName := 'Индекс поиска (*.sqlite)';
      FileMask := '*.sqlite';
    end;
    if DirectoryExists(FFolder.Text) then Picker.DefaultFolder := FFolder.Text;
    if not Picker.Execute(Handle) then Exit;
    FIndexLookup := TIndexLookupThread.Create(FCollection,'','',Picker.FileName);
    FProgress.Caption := 'Проверяем выбранный индекс…';
    RefreshButtons;
  finally Picker.Free; end;
end;

procedure TfrmCollectionTextSearch.CheckIndexLookup;
var Located: TIndexLookupThread;
begin
  if not Assigned(FIndexLookup) or not FIndexLookup.Finished then Exit;
  Located := FIndexLookup;
  FIndexLookup := nil;
  try
    if Located.ErrorMessage<>'' then FProgress.Caption := 'Не удалось прочитать индекс. '+Located.ErrorMessage
    else if Located.FoundFile<>'' then
      try
        SaveIndexPath(Located.FoundFile);
        FProgress.Caption := 'Индекс подключён и готов к поиску.';
        FMatches.Items.Clear;
        FResults := nil;
        FPageStarts := nil;
        FPageIndex := 0;
        FPageAfter := False;
        FPaused := False;
        FResultStatus.Caption := '';
      except on E: Exception do FProgress.Caption := 'Не удалось подключить индекс. '+E.Message; end
    else if Located.SelectedFile<>'' then FProgress.Caption := 'Не удалось сопоставить этот индекс с коллекцией.'
    else if Located.Ambiguous then FProgress.Caption := 'Найдено несколько индексов. Выберите нужный файл.'
    else FProgress.Caption := 'Создайте индекс или подключите готовый файл.';
  finally
    Located.Free;
    RefreshStorage;
    RefreshButtons;
  end;
end;

function TfrmCollectionTextSearch.ConfirmCreateIndex(Rebuild: Boolean): Boolean;
var
  Folder: string;
  Dialog: TForm;
  FolderPath: TEdit;
  FreeSpace: TLabel;
  CreateButton: TButton;
  SetupGuide: TContextToolGuide;
  Choice: TModalResult;
  FooterTop: Integer;

  function LabelAt(const Name: string; Y, Height: Integer): TLabel;
  begin
    Result := TLabel.Create(Dialog);
    Result.Parent := Dialog;
    Result.Name := Name;
    Result.AutoSize := False;
    Result.WordWrap := True;
    Result.SetBounds(12,Y,576,Height);
  end;

  function DialogButton(const Name, Caption: string; X, Y, Width: Integer; Choice: TModalResult): TButton;
  begin
    Result := TButton.Create(Dialog);
    Result.Parent := Dialog;
    Result.Name := Name;
    Result.Caption := Caption;
    Result.ModalResult := Choice;
    Result.SetBounds(X,Y,Width,28);
  end;

begin
  Result := False;
  if (FBookCount<0) and not Assigned(FCountWorker) then FCountWorker := TCountThread.Create(FCollection);
  Folder := ExtractFileDir(FIndexPath);
  Dialog := TForm.CreateNew(Self);
  try
    Dialog.Name := 'CollectionTextIndexSetup';
    Dialog.Caption := 'Создать индекс для поиска по книгам';
    if Rebuild then Dialog.Caption := 'Перестроить индекс';
    Dialog.Position := poOwnerFormCenter;
    Dialog.BorderStyle := bsDialog;
    Dialog.ClientWidth := 600;
    FooterTop := 191;
    if Rebuild then Inc(FooterTop,26);
    Dialog.ClientHeight := FooterTop+40;
    Dialog.HelpContext := HelpContext;

    LabelAt('IndexFolderLabel',12,18).Caption := 'Папка индекса';
    FolderPath := TEdit.Create(Dialog);
    FolderPath.Parent := Dialog;
    FolderPath.Name := 'IndexFolderPath';
    FolderPath.ReadOnly := True;
    FolderPath.SetBounds(12,34,576,24);
    if not Rebuild then
    begin
      FolderPath.Width := 424;
      DialogButton('CollectionTextChooseFolder','Выбрать папку…',444,32,144,mrRetry);
    end;
    FreeSpace := LabelAt('IndexDiskSpace',67,22);
    FSetupEstimate := LabelAt('CollectionTextIndexEstimate',95,61);

    FSetupFastPhrases := TCheckBox.Create(Dialog);
    FSetupFastPhrases.Parent := Dialog;
    FSetupFastPhrases.Name := 'CollectionTextIndexFastPhrases';
    FSetupFastPhrases.Caption := 'Ускорить поиск фраз (индекс займёт больше места)';
    FSetupFastPhrases.SetBounds(12,158,576,24);
    FSetupFastPhrases.Checked := FLayout=ctlPositions;
    FSetupFastPhrases.OnClick := EstimateModeChanged;
    if Rebuild then LabelAt('IndexRebuildNote',190,21).Caption := 'Книги и каталог сохранятся.';

    SetupGuide := TContextToolGuide.CreateForTool(Dialog,Dialog,'collection-text-index-setup',
      'Как настроить индекс',
      'Сравните примерный размер индекса со свободным местом на диске.',
      'При создании индекса можно выбрать папку на другом диске.'+sLineBreak+sLineBreak+
      'Параметр «Ускорить поиск фраз» ускоряет поиск точных фраз и увеличивает размер индекса.',
      HelpContext,BookTextHelpAnchor);
    SetupGuide.HelpButton.Name := 'CollectionTextSetupHelp';
    SetupGuide.HelpButton.Anchors := [akLeft,akBottom];
    SetupGuide.HelpButton.SetBounds(12,FooterTop,29,28);
    CreateButton := DialogButton('CollectionTextConfirmCreate','Создать индекс',348,FooterTop,130,mrOk);
    if Rebuild then CreateButton.Caption := 'Перестроить';
    CreateButton.Default := True;
    DialogButton('CollectionTextCancelCreate','Отмена',488,FooterTop,100,mrCancel).Cancel := True;
    ApplyMHLControlTheme(Dialog);
    repeat
      FEstimateFree := CollectionDiskFree(Folder);
      if Rebuild and (FEstimateFree>=0) then Inc(FEstimateFree,CollectionTextIndexBytes(FIndexPath));
      FolderPath.Text := Folder;
      if FEstimateFree<0 then FreeSpace.Caption := 'Свободное место на диске неизвестно.'
      else if Rebuild then
        FreeSpace.Caption := 'Свободно после удаления старого индекса '+IndexSizeText(FEstimateFree)
      else FreeSpace.Caption := 'Свободно на диске '+IndexSizeText(FEstimateFree);
      CreateButton.Enabled := IndexHasSpace(FEstimateFree);
      EstimateModeChanged(FSetupFastPhrases);
      SetupGuide.FirstUse;
      Choice := Dialog.ShowModal;
      SetupGuide.Hide;
      case Choice of
        mrOk:
          begin
            try
              if not Rebuild then SaveIndexPath(TPath.Combine(Folder,ExtractFileName(FDefaultIndexPath)));
              FLayout := SelectedSetupLayout;
              Result := True;
            except
              on E: Exception do FProgress.Caption := 'Не удалось сохранить папку индекса. ' + E.Message;
            end;
            Exit;
          end;
        mrRetry:
          SelectIndexFolder(Self,Folder);
      else
        Exit;
      end;
    until False;
  finally
    FSetupEstimate := nil;
    FSetupFastPhrases := nil;
    Dialog.Free;
  end;
end;

function TfrmCollectionTextSearch.EstimateText(Layout: TCollectionTextLayout): string;
var LowerBytesPerBook, UpperBytesPerBook: Integer; Bytes: Int64;
begin
  if not IndexHasSpace(FEstimateFree) then Exit('Для индексации нужен запас 1 ГиБ свободного места.');
  if Layout=ctlTerms then
  begin
    LowerBytesPerBook := 70000;
    UpperBytesPerBook := 110000;
  end
  else
  begin
    LowerBytesPerBook := 180000;
    UpperBytesPerBook := 240000;
  end;
  if FBookCount<0 then
    Exit('Ориентир по замерам FB2 — '+IndexSizeText(UpperBytesPerBook*1000)+' на тысячу книг.');
  if FBookCount=0 then Exit('В коллекции нет записей FB2, EPUB или TXT для индексации.');
  Bytes := FBookCount*UpperBytesPerBook;
  Result := 'Для '+FormatFloat('#,##0',FBookCount)+' книг понадобится примерно '+
    IndexSizeText(FBookCount*LowerBytesPerBook)+' – '+IndexSizeText(Bytes)+'.';
  if not IndexHasSpace(FEstimateFree,Bytes) then
    Result := Result+sLineBreak+'По верхней оценке может не хватить '+
      IndexSizeText(Bytes+IndexDiskReserve-FEstimateFree)+'.';
end;

function TfrmCollectionTextSearch.SelectedSetupLayout: TCollectionTextLayout;
begin
  if FSetupFastPhrases.Checked then Result := ctlPositions
  else Result := ctlTerms;
end;

procedure TfrmCollectionTextSearch.EstimateModeChanged(Sender: TObject);
begin
  if Assigned(FSetupEstimate) then FSetupEstimate.Caption := EstimateText(SelectedSetupLayout);
end;

procedure TfrmCollectionTextSearch.MoveIndexClick(Sender: TObject);
var Folder, Target: string;
begin
  if Assigned(FMoveWorker) then
  begin
    FMoveWorker.Terminate;
    FMove.Enabled := False;
    FProgress.Caption := 'Отменяем перенос индекса…';
    Exit;
  end;
  if Assigned(FWorker) or Assigned(FQueryWorker) or not TFile.Exists(FIndexPath) then Exit;
  Folder := ExtractFileDir(FIndexPath);
  if not SelectIndexFolder(Self,Folder) then Exit;
  Target := TPath.Combine(Folder,ExtractFileName(FIndexPath));
  if SameFileName(FIndexPath,Target) then Exit;
  if TFile.Exists(Target) then
  begin
    FProgress.Caption := 'В папке назначения уже есть индекс этой коллекции.';
    Exit;
  end;
  FMoveWorker := TMoveThread.Create(FIndexPath,Target);
  FProgress.Caption := 'Копируем индекс…';
  RefreshButtons;
end;

procedure TfrmCollectionTextSearch.CheckMove;
var Worker: TMoveThread; Source: string;
begin
  if not Assigned(FMoveWorker) then Exit;
  if not FMoveWorker.Finished then
  begin
    if not FMoveWorker.IsCanceled then
      FProgress.Caption := Format('Копируем индекс · %d%%',[FMoveWorker.Percent]);
    Exit;
  end;
  Worker := FMoveWorker;
  FMoveWorker := nil;
  try
    if Worker.IsCanceled then FProgress.Caption := 'Перенос индекса отменён.'
    else if Worker.ErrorMessage<>'' then FProgress.Caption := 'Перенос не выполнен. '+Worker.ErrorMessage
    else
    begin
      Source := FIndexPath;
      try
        if not Winapi.Windows.MoveFile(PChar(Worker.StagedFile),PChar(Worker.TargetFile)) then RaiseLastOSError;
        try
          SaveIndexPath(Worker.TargetFile);
        except
          DeleteIndexFiles(Worker.TargetFile);
          raise;
        end;
        try
          DeleteIndexFiles(Source);
          FProgress.Caption := 'Индекс перенесён. Записанные результаты сохранены.';
        except
          on E: Exception do
            FProgress.Caption := 'Новый путь сохранён. Освободите прежний файл вручную: '+Source;
        end;
      except on E: Exception do FProgress.Caption := 'Перенос не выполнен. '+E.Message; end;
    end;
  finally
    Worker.Free;
    RefreshStorage;
    RefreshButtons;
  end;
end;

procedure TfrmCollectionTextSearch.CheckWorker(Sender: TObject);
var Data: TCollectionTextProgress;
begin
  CheckIndexLookup;
  if Assigned(FCountWorker) and FCountWorker.Finished then
  begin
    FBookCount := FCountWorker.BookCount;
    FreeAndNil(FCountWorker);
    if Assigned(FSetupEstimate) then EstimateModeChanged(FSetupFastPhrases);
  end;
  CheckSearch;
  CheckExcerpt;
  CheckMove;
  if not Assigned(FWorker) then Exit;
  Data := FWorker.Progress;
  if Data.Running then
  begin
    if Data.Examined>0 then ShowStorage(Data.IndexBytes,Data.FreeBytes);
    if FPausing then FProgress.Caption := 'Приостанавливаю индексацию…'
    else FProgress.Caption := Format('Проверено %d из %d · добавлено или обновлено %d · пропущено %d',
      [Data.Examined, Max(Data.Total,Data.Examined), Data.Indexed, Data.Unavailable]);
    RefreshButtons;
    Exit;
  end;
  FreeAndNil(FWorker);
  RefreshStorage;
  FPausing := False;
  FPaused := Data.Paused;
  if FPaused then
  begin
    if Data.ErrorMessage<>'' then FProgress.Caption := Data.ErrorMessage
    else FProgress.Caption := Format('На паузе. Проверено %d из %d.',
      [Data.Examined,Max(Data.Total,Data.Examined)]);
  end
  else if Data.ErrorMessage <> '' then
    FProgress.Caption := 'Не удалось обновить индекс. ' + Data.ErrorMessage
  else
    FProgress.Caption := Format('Проверено %d · обновлено %d · пропущено %d.',
      [Data.Examined,Data.Indexed,Data.Unavailable]);
  FProgress.Hint := Data.SampleWarning;
  FProgress.ShowHint := Data.SampleWarning <> '';
  if (FPendingQuery<>'') and (Data.ErrorMessage='') and not FPaused then
  begin
    if FPendingQuery=Trim(FPhrase.Text) then
    begin
      FQuery := FPendingQuery;
      FPageStarts := [0];
      ReadPage(0);
    end;
    FPendingQuery := '';
  end;
  RefreshButtons;
end;

procedure TfrmCollectionTextSearch.StartIndex;
begin
  if Assigned(FWorker) or Assigned(FMoveWorker) then Exit;
  FPaused := False;
  FProgress.Hint := '';
  FProgress.Caption := 'Подготовка списка книг…';
  FWorker := TCollectionTextWorker.Create(FCollection,FIndexPath,FLayout);
  RefreshButtons;
end;

procedure TfrmCollectionTextSearch.IndexClick(Sender: TObject);
begin
  if Assigned(FWorker) then
  begin
    FWorker.Terminate;
    FPausing := True;
    FProgress.Caption := 'Приостанавливаю индексацию…';
    RefreshButtons;
  end
  else if TFile.Exists(FIndexPath) or ConfirmCreateIndex then StartIndex;
end;

procedure TfrmCollectionTextSearch.CloseClick(Sender: TObject);
begin
  Hide;
end;

procedure TfrmCollectionTextSearch.ResetIndex;
begin
  DeleteIndexFiles(FIndexPath);
  FMatches.Items.Clear;
  FResults := nil;
  FPageAfter := False;
  FPageIndex := 0;
  FPageStarts := nil;
  FPaused := False;
  FPendingQuery := '';
  FProgress.Hint := '';
  FResultStatus.Caption := '';
end;

procedure TfrmCollectionTextSearch.RebuildClick(Sender: TObject);
begin
  if Assigned(FWorker) or Assigned(FQueryWorker) or Assigned(FMoveWorker) then Exit;
  FLayout := ctlTerms;
  if not ConfirmCreateIndex(True) then Exit;
  try
    ResetIndex;
    StartIndex;
  except on E: Exception do
    FProgress.Caption := 'Не удалось перестроить индекс. ' + E.Message;
  end;
end;

procedure TfrmCollectionTextSearch.DeleteClick(Sender: TObject);
begin
  if Assigned(FWorker) or Assigned(FQueryWorker) or Assigned(FMoveWorker) then Exit;
  if MessageDlg('Удалить индекс этой коллекции и освободить место? Книги и каталог сохранятся.',
    mtConfirmation,[mbYes,mbNo],0)<>mrYes then Exit;
  try
    ResetIndex;
    FProgress.Caption := 'Индекс удалён. При создании можно выбрать другую папку.';
  except on E: Exception do
    FProgress.Caption := 'Не удалось удалить индекс. ' + E.Message;
  end;
  RefreshStorage;
  RefreshButtons;
end;

procedure TfrmCollectionTextSearch.SearchClick(Sender: TObject);
var Query: string;
begin
  if Assigned(FQueryWorker) then
  begin
    FQueryWorker.Terminate;
    FCancellingSearch := True;
    FResultStatus.Caption := 'Отменяю поиск…';
    RefreshButtons;
    Exit;
  end;
  Query := Trim(FPhrase.Text);
  if Query='' then Exit;
  if not TFile.Exists(FIndexPath) then
  begin
    if not Assigned(FWorker) and ConfirmCreateIndex then
    begin
      FPendingQuery := Query;
      StartIndex;
    end;
    Exit;
  end;
  FPendingQuery := '';
  FQuery := Query;
  FPageStarts := [0];
  ReadPage(0);
end;

procedure TfrmCollectionTextSearch.ChangePage(Sender: TObject);
begin
  if Sender = FPrevious then ReadPage(FPageIndex-1)
  else
  begin
    SetLength(FPageStarts,FPageIndex+2);
    FPageStarts[FPageIndex+1] := FNextOffset;
    ReadPage(FPageIndex+1);
  end;
end;

procedure TfrmCollectionTextSearch.PhraseKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and FSearch.Enabled then
  begin
    Key:=0;
    SearchClick(Sender);
  end;
end;

procedure TfrmCollectionTextSearch.ReadPage(Page: Integer);
begin
  if Assigned(FQueryWorker) or (Page<0) or (Page>=Length(FPageStarts)) then Exit;
  if Assigned(FExcerptWorker) then FExcerptWorker.Terminate;
  FPageIndex := Page;
  FPageAfter := False;
  FResults := nil;
  FMatches.Items.Clear;
  if FQuery='' then FResultStatus.Caption := ''
  else
  begin
    FResultStatus.Caption := 'Поиск в индексе…';
    FQueryWorker := TSearchThread.Create(FCollection,FIndexPath,FQuery,FPageStarts[Page]);
  end;
  RefreshButtons;
end;

procedure TfrmCollectionTextSearch.CheckExcerpt;
var Item: TListItem; ID: Integer;
begin
  Item := FMatches.Selected;
  ID := -1;
  if Assigned(Item) and (Item.Index>=0) and (Item.Index<Length(FResults)) then ID := Item.Index;
  if Assigned(FExcerptWorker) then
  begin
    if not FExcerptWorker.Finished then
    begin
      if (ID<0) or (FResults[ID].BookID<>FExcerptWorker.Hit.BookID) then FExcerptWorker.Terminate;
      Exit;
    end;
    if not FExcerptWorker.Canceled and (FQuery=FExcerptWorker.Phrase) then
      for var I := 0 to High(FResults) do
        if (FResults[I].BookID=FExcerptWorker.Hit.BookID) and
          (FResults[I].SourceRevision=FExcerptWorker.Hit.SourceRevision) then
        begin
          FResults[I] := FExcerptWorker.Hit;
          FMatches.Items[I].SubItems[0] := FResults[I].Snippet;
          Break;
        end;
    FreeAndNil(FExcerptWorker);
  end;
  if (ID>=0) and FResults[ID].NeedsSnippet then
  begin
    Item.SubItems[0] := 'Загрузка отрывка…';
    FExcerptWorker := TExcerptThread.Create(FCollection,FQuery,FResults[ID]);
  end;
end;

procedure TfrmCollectionTextSearch.CheckSearch;
var
  Worker: TSearchThread;
  Item: TListItem;
begin
  if not Assigned(FQueryWorker) then Exit;
  if not FQueryWorker.Finished then
  begin
    if FQueryWorker.VerifyingPhrases and not FCancellingSearch then
      FResultStatus.Caption := Format('Проверяем совпадения в книгах · проверено %d',[FQueryWorker.Checked]);
    Exit;
  end;
  Worker := FQueryWorker;
  FQueryWorker := nil;
  try
    if FCancellingSearch then FResultStatus.Caption := 'Поиск отменён.'
    else if Worker.ErrorMessage<>'' then FResultStatus.Caption := 'Поиск не выполнен. ' + Worker.ErrorMessage
    else
    begin
      FPageAfter := Worker.HasMore;
      FNextOffset := Worker.NextCursor;
      SetLength(FResults,Length(Worker.Rows));
      FMatches.Items.BeginUpdate;
      try
        for var I := 0 to High(Worker.Rows) do
        begin
          FResults[I] := Worker.Rows[I].Hit;
          Item := FMatches.Items.Add;
          Item.Caption := Worker.Rows[I].Title;
          Item.SubItems.Add(FResults[I].Snippet);
        end;
      finally
        FMatches.Items.EndUpdate;
      end;
      if Length(FResults)=0 then
      begin
        if FPageAfter then FResultStatus.Caption := 'Здесь совпадений нет. Нажмите «Дальше», чтобы продолжить поиск.'
        else FResultStatus.Caption := 'Совпадений нет.';
      end
      else
      begin
        FResultStatus.Caption := 'Страница ' + IntToStr(FPageIndex + 1);
        if FResults[0].NeedsSnippet then FResultStatus.Caption :=
          FResultStatus.Caption + ' · Выберите книгу, чтобы увидеть отрывок';
      end;
    end;
  finally
    Worker.Free;
    FCancellingSearch := False;
    RefreshButtons;
  end;
end;

procedure TfrmCollectionTextSearch.OpenClick(Sender: TObject);
var Item: TListItem;
begin
  Item := FMatches.Selected;
  if Assigned(FOnOpenHit) and Assigned(Item) and (Item.Index<Length(FResults)) then
    FOnOpenHit(FCollection,FResults[Item.Index],FQuery);
end;

procedure TfrmCollectionTextSearch.ResultsChanged(Sender: TObject; Item: TListItem; Change: TItemChange);
begin
  FOpen.Enabled := Assigned(FMatches.Selected);
end;

procedure TfrmCollectionTextSearch.RefreshButtons;
var HasIndex, Idle: Boolean;
begin
  HasIndex := TFile.Exists(FIndexPath);
  Idle := not Assigned(FWorker) and not Assigned(FQueryWorker) and not Assigned(FMoveWorker) and not Assigned(FIndexLookup);
  FSearch.Enabled := not FCancellingSearch and not Assigned(FMoveWorker) and not Assigned(FIndexLookup) and
    (HasIndex or not Assigned(FWorker));
  if Assigned(FQueryWorker) then FSearch.Caption := 'Отменить'
  else FSearch.Caption := 'Найти';
  FRebuild.Enabled := HasIndex and Idle;
  FDelete.Enabled := HasIndex and Idle;
  FAttach.Enabled := Idle;
  if Assigned(FMoveWorker) then
  begin
    FMove.Caption := 'Отменить перенос';
    FMove.Enabled := not FMoveWorker.IsCanceled;
  end
  else
  begin
    FMove.Caption := 'Перенести индекс…';
    FMove.Enabled := HasIndex and Idle;
  end;
  FPrevious.Enabled := HasIndex and not Assigned(FQueryWorker) and not Assigned(FMoveWorker) and (FPageIndex>0);
  FNext.Enabled := HasIndex and not Assigned(FQueryWorker) and not Assigned(FMoveWorker) and FPageAfter;
  FOpen.Enabled := Assigned(FMatches.Selected);
  FIndex.Enabled := not FPausing and not Assigned(FMoveWorker) and not Assigned(FIndexLookup);
  if Assigned(FWorker) then FIndex.Caption := 'Пауза'
  else if FPaused and HasIndex then FIndex.Caption := 'Продолжить'
  else if HasIndex then FIndex.Caption := 'Обновить индекс'
  else FIndex.Caption := 'Создать индекс';
end;

end.
