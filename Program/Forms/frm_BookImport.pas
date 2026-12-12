unit frm_BookImport;

interface

uses System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls,
  unit_Globals, unit_BookImportScan, frm_ImportProgressFormEx, unit_ImportFB2Thread;

type
  TfrmBookImport = class(TForm)
  private
    FCollection: TCollectionInfo;
    FSources: TListBox;
    FPreview: TListView;
    FAddFiles, FAddFolders, FRemove, FScanButton, FImportButton, FProblemButton: TButton;
    FFilter, FDuplicateMode: TComboBox;
    FExtensions, FFileNameMask: TEdit;
    FRecursive, FKeepSource: TCheckBox;
    FStatus, FStorageNote: TLabel;
    FTimer: TTimer;
    FScan: TBookImportScan;
    FProgress: TImportProgressFormEx;
    FWriter: TImportLocalBookThread;
    FFiles: TArray<TBookImportFile>;
    FWarnings: TArray<TImportIssue>;
    FDuplicateCount, FExaminedCount, FWarningCount: Integer;
    FCanceled, FScanned, FModeChosen: Boolean;
    procedure DuplicateModeChanged(Sender: TObject);
    procedure ChooseSources(Sender: TObject);
    procedure RemoveSource(Sender: TObject);
    procedure OptionsChanged(Sender: TObject);
    procedure RefreshControls(Sender: TObject);
    procedure StorageChanged(Sender: TObject);
    procedure ShowProblems(Sender: TObject);
    procedure ConfirmImport(Sender: TObject);
    procedure StartOrCancel(Sender: TObject);
    procedure Poll(Sender: TObject);
    procedure PreviewData(Sender: TObject; Item: TListItem);
    function GetCommitted: Boolean;
    function GetKeepSource: Boolean;
    function GetFileNameMask: string;
  public
    constructor CreateForCollection(Owner: TComponent; const Collection: TCollectionInfo;
      const Sources: TArray<string>);
    destructor Destroy; override;
    function CloseQuery: Boolean; override;
    function SelectedFiles: TArray<string>;
    property Committed: Boolean read GetCommitted;
    property KeepSource: Boolean read GetKeepSource;
    property FileNameMask: string read GetFileNameMask;
  end;

implementation

uses System.SysUtils, System.Generics.Collections, Vcl.Controls, Vcl.Dialogs,
  unit_MHLTheme, frm_ImportIssues;

const ImportScanReport = 'BookImportScanReport';

// Reuse the same worker callbacks, error report and cancel semantics as the
// standalone importer. The parent stays modal throughout preview and commit.
type
  TImportWritePage = class(TImportProgressFormEx)
  private
    procedure Finish(Sender: TObject);
  protected
    procedure CloseProgress; override;
  public
    procedure Run(Writer: TImportLocalBookThread);
  end;

procedure TImportWritePage.Run(Writer: TImportLocalBookThread);
begin
  // Showing the host again (e.g. after minimising) must not restart a worker.
  OnShow := nil;
  btnSaveLog.Visible := True;
  btnSaveLog.Caption := 'Сохранить отчёт…';
  btnSaveLog.Width := ScaleValue(155);
  btnUpdatedBooks.Left := btnSaveLog.Left + btnSaveLog.Width + ScaleValue(8);
  btnCancel.Default := False;
  txtComment.Caption := 'Добавляем книги в коллекцию…';
  Show;
  WorkerThread := Writer;
  StartWorker;
end;

procedure TImportWritePage.CloseProgress;
begin
  inherited;
  btnCancel.OnClick := Finish;
  if WorkerThread.Canceled then txtComment.Caption := 'Добавление остановлено.'
  else if TImportLocalBookThread(WorkerThread).Success then txtComment.Caption := 'Добавление завершено.'
  else txtComment.Caption := 'Не удалось завершить добавление. Подробности в отчёте.';
end;

procedure TImportWritePage.Finish(Sender: TObject);
begin
  TfrmBookImport(Parent).ModalResult := mrOk;
end;

constructor TfrmBookImport.CreateForCollection(Owner: TComponent;
  const Collection: TCollectionInfo; const Sources: TArray<string>);
var
  Options, Actions: TPanel;
  LabelControl: TLabel;
  Column: TListColumn;
  CloseButton: TButton;

  function AddButton(Parent: TWinControl; const Title: string; X, Y, Width: Integer;
    Handler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Parent;
    Result.Caption := Title;
    Result.SetBounds(X,Y,Width,29);
    Result.OnClick := Handler;
  end;

  function AddCheck(Parent: TWinControl; const Title: string; X, Y, Width: Integer;
    Checked: Boolean; Handler: TNotifyEvent): TCheckBox;
  begin
    Result := TCheckBox.Create(Self);
    Result.Parent := Parent;
    Result.Caption := Title;
    Result.SetBounds(X,Y,Width,24);
    Result.Checked := Checked;
    Result.OnClick := Handler;
  end;

begin
  inherited CreateNew(Owner);
  FCollection := Collection;
  Caption := 'Добавить книги — '+Collection.DisplayName;
  Position := poMainFormCenter;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  ClientWidth := 760;
  ClientHeight := 520;
  Constraints.MinWidth := 650;
  Constraints.MinHeight := 410;
  Padding.SetBounds(12,10,12,10);

  Options := TPanel.Create(Self);
  Options.Parent := Self;
  Options.Align := alTop;
  Options.BevelOuter := bvNone;
  Options.Height := 196;
  LabelControl := TLabel.Create(Self);
  LabelControl.Parent := Options;
  LabelControl.Caption := 'Файлы и папки для добавления';
  LabelControl.SetBounds(0,0,350,18);
  FAddFiles := AddButton(Options,'Добавить файлы…',0,24,142,ChooseSources);
  FAddFolders := AddButton(Options,'Добавить папки…',150,24,142,ChooseSources);
  FRemove := AddButton(Options,'Убрать из списка',300,24,140,RemoveSource);
  FRecursive := AddCheck(Options,'Включая подпапки',462,27,163,True,OptionsChanged);
  FSources := TListBox.Create(Self);
  FSources.Name := 'ImportSources';
  FSources.Parent := Options;
  FSources.SetBounds(0,61,Options.ClientWidth,60);
  FSources.Anchors := [akLeft,akTop,akRight];
  FSources.OnClick := RefreshControls;
  for var Source in Sources do
    if FSources.Items.IndexOf(Source)<0 then FSources.Items.Add(Source);

  FFilter := TComboBox.Create(Self);
  FFilter.Parent := Options;
  FFilter.Style := csDropDownList;
  FFilter.SetBounds(0,130,220,25);
  FFilter.Items.AddStrings(['Все поддерживаемые форматы','Только указанные форматы','Кроме указанных форматов']);
  FFilter.ItemIndex := Ord(iffAll);
  FFilter.OnChange := OptionsChanged;
  FExtensions := TEdit.Create(Self);
  FExtensions.Parent := Options;
  FExtensions.SetBounds(230,130,Options.ClientWidth-230,25);
  FExtensions.Anchors := [akLeft,akTop,akRight];
  FExtensions.TextHint := 'Например, epub, fb2.zip, pdf';
  FExtensions.OnChange := OptionsChanged;
  FScanButton := AddButton(Options,'Сканировать',0,159,142,StartOrCancel);
  FScanButton.Name := 'ScanImport';
  FScanButton.Default := True;
  FDuplicateMode := TComboBox.Create(Self);
  FDuplicateMode.Name := 'ImportDuplicateMode';
  FDuplicateMode.Parent := Options;
  FDuplicateMode.Style := csDropDownList;
  FDuplicateMode.SetBounds(151,160,215,25);
  FDuplicateMode.Items.AddStrings(['Пропускать пути и копии','Пропускать знакомые пути','Добавлять все файлы']);
  FDuplicateMode.ItemIndex := Ord(idmPathAndContent);
  FDuplicateMode.ShowHint := True;
  FDuplicateMode.Hint := 'Знакомый путь — файл или архив, который уже есть в каталоге.'+sLineBreak+
    'В режиме «Пропускать пути и копии» также сравнивается содержимое файлов в выборке и в папке копий HomeLibre.'+sLineBreak+
    'Чтобы учесть одинаковые файлы из разных папок, выберите «Пропускать знакомые пути».';
  FDuplicateMode.OnChange := DuplicateModeChanged;
  LabelControl := TLabel.Create(Self);
  LabelControl.Parent := Options;
  LabelControl.Caption := 'Данные из имени';
  LabelControl.SetBounds(376,165,108,18);
  FFileNameMask := TEdit.Create(Self);
  FFileNameMask.Name := 'ImportFileNameMask';
  FFileNameMask.Parent := Options;
  FFileNameMask.SetBounds(485,160,Options.ClientWidth-485,25);
  FFileNameMask.Anchors := [akLeft,akTop,akRight];
  FFileNameMask.Text := '';
  FFileNameMask.TextHint := '{author} — {title} (необязательно)';
  FFileNameMask.Hint := 'По имени файла заполняет недостающие поля «Автор» и «Название» в каталоге. '+
    'Если включено «Оставить файлы на месте», имена файлов сохраняются. '+
    'Например, для «Иван Петров — Книга.pdf» подойдёт шаблон {author} — {title}.';
  FFileNameMask.ShowHint := True;
  LabelControl.FocusControl := FFileNameMask;

  Actions := TPanel.Create(Self);
  Actions.Parent := Self;
  Actions.Align := alBottom;
  Actions.BevelOuter := bvNone;
  Actions.Height := 100;
  FStatus := TLabel.Create(Self);
  FStatus.Name := 'BookImportStatus';
  FStatus.Parent := Actions;
  FStatus.AutoSize := False;
  FStatus.WordWrap := True;
  FStatus.SetBounds(0,7,Actions.ClientWidth,33);
  FStatus.Anchors := [akLeft,akTop,akRight];
  FKeepSource := AddCheck(Actions,'Оставить файлы на месте',0,42,220,False,nil);
  FKeepSource.Name := 'ImportKeepSource';
  FKeepSource.ShowHint := True;
  FKeepSource.Hint := 'С галочкой HomeLibre запомнит путь к файлу или архиву. При удалении записи оригинал сохранится.'+
    sLineBreak+'Без галочки в папке коллекции появится копия. Её можно будет удалить с диска.';
  FStorageNote := TLabel.Create(Self);
  FStorageNote.Name := 'ImportStorageNote';
  FStorageNote.Parent := Actions;
  FStorageNote.AutoSize := False;
  FStorageNote.SetBounds(222,42,Actions.ClientWidth-222,24);
  FStorageNote.Anchors := [akLeft,akTop,akRight];
  FStorageNote.Layout := tlCenter;
  FKeepSource.OnClick := StorageChanged;
  StorageChanged(nil);
  FProblemButton := AddButton(Actions,'Пропущенные файлы…',0,66,210,ShowProblems);
  FProblemButton.Name := 'ImportScanProblems';
  FImportButton := AddButton(Actions,'Добавить книги',Actions.ClientWidth-250,66,148,ConfirmImport);
  FImportButton.Name := 'ApplyImport';
  FImportButton.Anchors := [akTop,akRight];
  CloseButton := AddButton(Actions,'Закрыть',Actions.ClientWidth-94,66,94,nil);
  CloseButton.ModalResult := mrCancel;
  CloseButton.Cancel := True;
  CloseButton.Anchors := [akTop,akRight];

  FPreview := TListView.Create(Self);
  FPreview.Parent := Self;
  FPreview.Align := alClient;
  FPreview.ViewStyle := vsReport;
  FPreview.ReadOnly := True;
  FPreview.RowSelect := True;
  FPreview.OwnerData := True;
  FPreview.OnData := PreviewData;
  Column := FPreview.Columns.Add;
  Column.Caption := 'Файл';
  Column.Width := 270;
  Column := FPreview.Columns.Add;
  Column.Caption := 'Результат';
  Column.Width := 155;
  Column := FPreview.Columns.Add;
  Column.Caption := 'Папка';
  Column.Width := 285;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 125;
  FTimer.OnTimer := Poll;
  OptionsChanged(nil);
  ActiveControl := FAddFiles;
  ApplyMHLControlTheme(Self);
end;

destructor TfrmBookImport.Destroy;
begin
  if Assigned(FTimer) then FTimer.Enabled := False;
  if Assigned(FWriter) and Assigned(FProgress) and Assigned(FProgress.WorkerThread) then
  begin
    if not FWriter.Finished then FWriter.Cancel;
    FWriter.WaitFor;
  end;
  FreeAndNil(FProgress);
  FreeAndNil(FWriter);
  if Assigned(FScan) then
  begin
    FScan.Terminate;
    FScan.Free;
  end;
  inherited;
end;

function TfrmBookImport.GetCommitted: Boolean;
begin
  if not Assigned(FWriter) or not FWriter.Finished then Exit(False);
  FWriter.WaitFor;
  Result := FWriter.CommittedChanges;
end;

function TfrmBookImport.CloseQuery: Boolean;
begin
  Result := inherited CloseQuery;
  if Result and Assigned(FWriter) and not FWriter.Finished then
  begin
    if not FWriter.Canceled then FProgress.CancelWorker;
    Exit(False);
  end;
  if Result and Assigned(FScan) then
  begin
    if not FCanceled then StartOrCancel(FScanButton);
    Result := False;
  end;
end;

procedure TfrmBookImport.ChooseSources(Sender: TObject);
var Dialog: TFileOpenDialog;
begin
  Dialog := TFileOpenDialog.Create(Self);
  try
    Dialog.Options := [fdoAllowMultiSelect,fdoPathMustExist,fdoForceFileSystem,fdoNoChangeDir];
    if Sender=FAddFolders then
    begin
      Dialog.Title := 'Выберите папки с книгами';
      Dialog.Options := Dialog.Options+[fdoPickFolders];
    end
    else
    begin
      Dialog.Title := 'Выберите файлы книг';
      Dialog.Options := Dialog.Options+[fdoFileMustExist];
    end;
    if not Dialog.Execute(Handle) then Exit;
    if (Sender=FAddFolders) and (FSources.Count=0) then FKeepSource.Checked := True;
    for var Path in Dialog.Files do
      if FSources.Items.IndexOf(Path)<0 then FSources.Items.Add(Path);
    OptionsChanged(Sender);
  finally
    Dialog.Free;
  end;
end;

procedure TfrmBookImport.RemoveSource(Sender: TObject);
begin
  if FSources.ItemIndex<0 then Exit;
  FSources.Items.Delete(FSources.ItemIndex);
  OptionsChanged(Sender);
end;

procedure TfrmBookImport.OptionsChanged(Sender: TObject);
begin
  FScanned := False;
  FPreview.Items.Count := 0;
  FWarnings := nil;
  FWarningCount := 0;
  var Report := FindComponent(ImportScanReport) as TImportIssuesForm;
  if Assigned(Report) then Report.Reset;
  FFiles := nil;
  FExaminedCount := 0;
  FStatus.Caption := 'Выберите файлы или папки и нажмите «Сканировать».';
  RefreshControls(Sender);
end;

procedure TfrmBookImport.DuplicateModeChanged(Sender: TObject);
begin
  FModeChosen := True;
  OptionsChanged(Sender);
end;

procedure TfrmBookImport.StorageChanged(Sender: TObject);
begin
  if FKeepSource.Checked then
    FStorageNote.Caption := 'Добавится ссылка. Удалить можно только запись.'
  else
    FStorageNote.Caption := 'В папке коллекции появится копия файла.';
  // An explicit choice takes precedence over the storage default.
  if not FModeChosen then
  begin
    if FKeepSource.Checked then FDuplicateMode.ItemIndex := Ord(idmPathOnly)
    else FDuplicateMode.ItemIndex := Ord(idmPathAndContent);
    if FScanned then OptionsChanged(Sender);
  end;
end;

procedure TfrmBookImport.RefreshControls(Sender: TObject);
begin
  var Scanning := Assigned(FScan);
  FAddFiles.Enabled := not Scanning;
  FAddFolders.Enabled := not Scanning;
  FRemove.Enabled := not Scanning and (FSources.ItemIndex>=0);
  FRecursive.Enabled := not Scanning;
  FFilter.Enabled := not Scanning;
  FKeepSource.Enabled := not Scanning;
  FDuplicateMode.Enabled := not Scanning;
  FExtensions.Enabled := not Scanning and (FFilter.ItemIndex<>Ord(iffAll));
  FFileNameMask.Enabled := not Scanning;
  FProblemButton.Visible := not Scanning and (FWarningCount>0);
  if FProblemButton.Visible then
    FProblemButton.Caption := Format('Пропущено (%d)…',[FWarningCount]);
  FScanButton.Enabled := (FSources.Count>0) and not FCanceled;
  FImportButton.Enabled := False;
  if not FScanned then Exit;
  var AddCount := Length(FFiles);
  Dec(AddCount,FDuplicateCount);
  FImportButton.Enabled := AddCount>0;
  if Length(FFiles)=0 then
    FStatus.Caption := Format('Просмотрено файлов: %d. Подходящих файлов не найдено.'+sLineBreak+
      'Проверьте папки и фильтр форматов.',[FExaminedCount])
  else
    FStatus.Caption := Format('Просмотрено файлов: %d · Подходит: %d · Пропустить: %d · К добавлению: %d'+sLineBreak+
      'В архиве может быть несколько книг.',[FExaminedCount,Length(FFiles),FDuplicateCount,AddCount]);
  FPreview.Invalidate;
end;

procedure TfrmBookImport.ShowProblems(Sender: TObject);
begin
  ShowImportIssues(Self,ImportScanReport,'Пропуски при сканировании',FWarnings);
end;

procedure TfrmBookImport.ConfirmImport(Sender: TObject);
begin
  if Assigned(FProgress) or Assigned(FScan) or not FScanned then Exit;
  try
    TImportFileNamePattern.Parse(FileNameMask);
  except
    on E: EArgumentException do
    begin
      FStatus.Caption := E.Message;
      FFileNameMask.SetFocus;
      Exit;
    end;
  end;
  var Files := SelectedFiles;
  if Length(Files) = 0 then Exit;
  DisableAlign;
  try
    try
      FProgress := TImportWritePage.Create(Self);
      FProgress.Name := 'BookImportWritePage';
      FProgress.Position := poDesigned;
      FProgress.BorderStyle := bsNone;
      FProgress.Parent := Self;
      FProgress.Align := alClient;
      FProgress.Font := Font;
      ApplyMHLControlTheme(FProgress);
      FWriter := TImportLocalBookThread.Create(FCollection.ID,Files,KeepSource,FileNameMask);
      FSources.Parent.Visible := False;
      FPreview.Visible := False;
      FStatus.Parent.Visible := False;
      FImportButton.Enabled := False;
      FImportButton.Visible := False;
      TImportWritePage(FProgress).Run(FWriter);
    except
      if Assigned(FProgress) then FProgress.WorkerThread := nil;
      FreeAndNil(FProgress);
      FreeAndNil(FWriter);
      FSources.Parent.Visible := True;
      FPreview.Visible := True;
      FStatus.Parent.Visible := True;
      FImportButton.Visible := True;
      FImportButton.Enabled := True;
      raise;
    end;
  finally EnableAlign; end;
  FPreview.Items.Count := 0;
  FFiles := nil;
end;

procedure TfrmBookImport.StartOrCancel(Sender: TObject);
var Options: TBookImportOptions;
begin
  if Assigned(FScan) then
  begin
    FScan.Terminate;
    FCanceled := True;
    FStatus.Caption := 'Останавливаем сканирование…';
    RefreshControls(Sender);
    Exit;
  end;
  Options.Sources := FSources.Items.ToStringArray;
  Options.Recursive := FRecursive.Checked;
  Options.DuplicateMode := TImportDuplicateMode(FDuplicateMode.ItemIndex);
  Options.Filter := TImportFormatFilter(FFilter.ItemIndex);
  try
    if Options.Filter<>iffAll then Options.Extensions := ParseImportExtensions(FExtensions.Text);
  except
    on E: EArgumentException do
    begin
      FStatus.Caption := E.Message;
      FExtensions.SetFocus;
      Exit;
    end;
  end;
  OptionsChanged(Sender);
  FScan := TBookImportScan.Create(FCollection,Options);
  FScan.Start;
  FScanButton.Caption := 'Остановить';
  FStatus.Caption := 'Ищем файлы…';
  FTimer.Enabled := True;
  RefreshControls(Sender);
end;

procedure TfrmBookImport.Poll(Sender: TObject);
begin
  if not FScan.Finished then
  begin
    if not FCanceled then
      if FScan.Checking then
      begin
        if FScan.Compared=0 then
          FStatus.Caption := Format('Сверяем с каталогом… Проверено записей: %d.',[FScan.CatalogRows])
        else
          FStatus.Caption := Format('Проверяем дубли. Проверено файлов: %d из %d.',
            [FScan.Compared,FScan.Found]);
      end
      else
      begin
        var Found := FScan.Found;
        FStatus.Caption := Format('Ищем файлы… Просмотрено: %d · Подходит: %d',[FScan.Examined,Found]);
      end;
    Exit;
  end;
  FTimer.Enabled := False;
  FScanned := not FCanceled and (FScan.ErrorMessage='');
  if FScanned then
  begin
    FFiles := FScan.Files;
    FDuplicateCount := FScan.Duplicates;
    FExaminedCount := FScan.Examined;
    FWarningCount := FScan.WarningCount;
    FWarnings := FScan.Warnings.ToArray;
    FPreview.Items.Count := Length(FFiles);
  end
  else if FCanceled then
    FStatus.Caption := 'Сканирование остановлено.'
  else
    FStatus.Caption := 'Не удалось завершить сканирование. '+FScan.ErrorMessage;
  FreeAndNil(FScan);
  FCanceled := False;
  FScanButton.Caption := 'Сканировать';
  RefreshControls(Sender);
end;

procedure TfrmBookImport.PreviewData(Sender: TObject; Item: TListItem);
begin
  if (Item.Index<0) or (Item.Index>=Length(FFiles)) then Exit;
  var FileInfo := FFiles[Item.Index];
  Item.Caption := ExtractFileName(FileInfo.Path);
  Item.SubItems.Clear;
  if FileInfo.KnownPath then
    Item.SubItems.Add('Путь уже в каталоге')
  else if FileInfo.Duplicate then
    Item.SubItems.Add('Совпадает содержимое')
  else
    Item.SubItems.Add('Добавить');
  Item.SubItems.Add(ExtractFileDir(FileInfo.Path));
end;

function TfrmBookImport.SelectedFiles: TArray<string>;
begin
  if not FScanned then Exit(nil);
  var Count := Length(FFiles);
  Dec(Count,FDuplicateCount);
  SetLength(Result,Count);
  Count := 0;
  for var Item in FFiles do
    if not Item.Duplicate then
    begin
      Result[Count] := Item.Path;
      Inc(Count);
    end;
end;

function TfrmBookImport.GetKeepSource: Boolean;
begin
  Result := FKeepSource.Checked;
end;

function TfrmBookImport.GetFileNameMask: string;
begin
  Result := FFileNameMask.Text;
end;

end.
