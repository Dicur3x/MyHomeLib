unit frm_BookFbdCopies;

interface

uses System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, unit_Globals,
  unit_BookFbdCopies;

procedure ShowFbdCopies(Owner: TComponent; const Books: TArray<TBookRecord>);

implementation

uses Winapi.Windows, Winapi.ActiveX, System.SysUtils, System.SyncObjs, System.IOUtils,
  Vcl.Controls, Vcl.Dialogs, unit_MHLTheme, unit_Errors, unit_BookImportScan;

type
  TFbdCopyWorker = class(TThread)
  private
    FBooks: TArray<TBookRecord>;
    FOptions: TFbdCopyOptions;
    FErrors: TStringList;
    FProcessed, FSaved, FSkipped, FExists, FFailed: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(const Books: TArray<TBookRecord>; const Options: TFbdCopyOptions);
    destructor Destroy; override;
    function Processed: Integer;
  end;

  TfrmBookFbdCopies = class(TForm)
  private
    FBooks: TArray<TBookRecord>;
    FOptions: TFbdCopyOptions;
    FInputs: TPanel;
    FDirectory, FMask: TEdit;
    FZip, FName, FCover, FBesideBook: TCheckBox;
    FBrowse: TButton;
    FPreview: TListView;
    FStatus: TLabel;
    FStart: TButton;
    FTimer: TTimer;
    FWorker: TFbdCopyWorker;
    procedure Browse(Sender: TObject);
    procedure Changed(Sender: TObject);
    procedure PreviewData(Sender: TObject; Item: TListItem);
    procedure StartOrStop(Sender: TObject);
    procedure Poll(Sender: TObject);
  public
    constructor CreateWithBooks(Owner: TComponent; const Books: TArray<TBookRecord>);
    destructor Destroy; override;
    function CloseQuery: Boolean; override;
  end;

constructor TFbdCopyWorker.Create(const Books: TArray<TBookRecord>; const Options: TFbdCopyOptions);
begin
  inherited Create(True);
  FBooks := Books;
  FOptions := Options;
  FErrors := TStringList.Create;
end;

destructor TFbdCopyWorker.Destroy;
begin
  inherited;
  FErrors.Free;
end;

function TFbdCopyWorker.Processed: Integer;
begin
  Result := TInterlocked.CompareExchange(FProcessed, 0, 0);
end;

procedure TFbdCopyWorker.Execute;
var HR: HRESULT;
begin
  HR := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    for var Book in FBooks do
    begin
      if Terminated then Break;
      try
        case WriteFbdCopy(Book, FOptions, function: Boolean begin Result := Terminated; end) of
          fcrSaved: Inc(FSaved);
          fcrSkipped: Inc(FSkipped);
          fcrExists: Inc(FExists);
        end;
      except
        on E: EAbort do if Terminated then Break else Inc(FFailed);
        on E: Exception do
        begin
          Inc(FFailed);
          if FErrors.Count < 50 then FErrors.Add(Book.Title + ' — ' + E.Message);
        end;
      end;
      TInterlocked.Increment(FProcessed);
    end;
  finally
    if Succeeded(HR) then CoUninitialize;
  end;
end;

constructor TfrmBookFbdCopies.CreateWithBooks(Owner: TComponent; const Books: TArray<TBookRecord>);
var Footer: TPanel; Button: TButton;

  procedure AddLabel(const Text: string; X, Y: Integer; Target: TWinControl);
  var LabelControl: TLabel;
  begin
    LabelControl := TLabel.Create(Self);
    LabelControl.Parent := FInputs;
    LabelControl.SetBounds(X, Y, 110, 22);
    LabelControl.Caption := Text;
    LabelControl.FocusControl := Target;
  end;

  function AddCheck(const Text: string; X, Y, W: Integer; Checked: Boolean): TCheckBox;
  begin
    Result := TCheckBox.Create(Self);
    Result.Parent := FInputs;
    Result.SetBounds(X, Y, W, 23);
    Result.Caption := Text;
    Result.Checked := Checked;
    Result.OnClick := Changed;
  end;

  procedure AddColumn(const Text: string; Width: Integer);
  var Column: TListColumn;
  begin
    Column := FPreview.Columns.Add;
    Column.Caption := Text;
    Column.Width := Width;
  end;
begin
  inherited CreateNew(Owner);
  FBooks := Books;
  Caption := 'Подготовить FBD';
  Position := poMainFormCenter;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  ClientWidth := 740;
  ClientHeight := 435;
  Constraints.MinWidth := 680;
  Constraints.MinHeight := 320;
  Padding.SetBounds(12, 10, 12, 10);
  FInputs := TPanel.Create(Self);
  FInputs.Parent := Self;
  FInputs.Align := alTop;
  FInputs.Height := 114;
  FInputs.BevelOuter := bvNone;
  FDirectory := TEdit.Create(Self);
  FDirectory.Parent := FInputs;
  FDirectory.SetBounds(129, 1, FInputs.ClientWidth - 235, 23);
  FDirectory.Anchors := [akLeft, akTop, akRight];
  FDirectory.OnChange := Changed;
  AddLabel('Папка сохранения', 0, 4, FDirectory);
  Button := TButton.Create(Self);
  Button.Parent := FInputs;
  Button.SetBounds(FInputs.ClientWidth - 96, 0, 96, 26);
  Button.Anchors := [akTop, akRight];
  Button.Caption := 'Выбрать…';
  Button.OnClick := Browse;
  FBrowse := Button;
  FMask := TEdit.Create(Self);
  FMask.Parent := FInputs;
  FMask.SetBounds(129, 32, FInputs.ClientWidth - 129, 23);
  FMask.Anchors := [akLeft, akTop, akRight];
  FMask.TextHint := 'Например, {author} - {title}';
  FMask.OnChange := Changed;
  AddLabel('Маска имени файла', 0, 35, FMask);
  FZip := AddCheck('Книга и описание в ZIP', 0, 60, 186, True);
  FName := AddCheck('Имена ZIP по автору и названию', 188, 60, 233, False);
  FCover := AddCheck('Добавить одноимённую обложку JPG или PNG из папки книги', 0, 84, 440, True);
  FBesideBook := AddCheck('Сохранять FBD рядом с книгами', 432, 60, 264, False);
  FBesideBook.Name := 'FbdBesideBook';
  FBesideBook.Hint := 'Для отдельных файлов. Книги в архивах и существующие описания пропускаются.';
  FBesideBook.ShowHint := True;

  Footer := TPanel.Create(Self);
  Footer.Parent := Self;
  Footer.Align := alBottom;
  Footer.Height := 65;
  Footer.BevelOuter := bvNone;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Footer;
  FStatus.AlignWithMargins := True;
  FStatus.Align := alTop;
  FStatus.AutoSize := False;
  FStatus.Height := 25;
  FStatus.Layout := tlCenter;
  FStart := TButton.Create(Self);
  FStart.Parent := Footer;
  FStart.SetBounds(Footer.ClientWidth - 220, 34, 114, 28);
  FStart.Anchors := [akRight, akTop];
  FStart.Caption := 'Сохранить…';
  FStart.OnClick := StartOrStop;
  Button := TButton.Create(Self);
  Button.Parent := Footer;
  Button.SetBounds(Footer.ClientWidth - 96, 34, 96, 28);
  Button.Anchors := [akRight, akTop];
  Button.Caption := 'Закрыть';
  Button.Cancel := True;
  Button.ModalResult := mrCancel;

  FPreview := TListView.Create(Self);
  FPreview.Parent := Self;
  FPreview.Align := alClient;
  FPreview.ViewStyle := vsReport;
  FPreview.OwnerData := True;
  FPreview.ReadOnly := True;
  FPreview.RowSelect := True;
  FPreview.OnData := PreviewData;
  AddColumn('Название', 235);
  AddColumn('Автор', 155);
  AddColumn('Имя файла', 280);
  FPreview.Items.Count := Length(FBooks);
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 100;
  FTimer.OnTimer := Poll;
  Changed(nil);
  ApplyMHLControlTheme(Self);
end;

destructor TfrmBookFbdCopies.Destroy;
begin
  if Assigned(FTimer) then FTimer.Enabled := False;
  if Assigned(FWorker) then FWorker.Terminate;
  FreeAndNil(FWorker);
  inherited;
end;

function TfrmBookFbdCopies.CloseQuery: Boolean;
begin
  Result := not Assigned(FWorker) and inherited CloseQuery;
  if Assigned(FWorker) then FWorker.Terminate;
end;

procedure TfrmBookFbdCopies.Browse(Sender: TObject);
var Picker: TFileOpenDialog;
begin
  Picker := TFileOpenDialog.Create(Self);
  try
    Picker.Options := [fdoPickFolders, fdoForceFileSystem, fdoPathMustExist];
    if DirectoryExists(FDirectory.Text) then Picker.DefaultFolder := FDirectory.Text;
    if Picker.Execute then FDirectory.Text := Picker.FileName;
  finally
    Picker.Free;
  end;
end;

procedure TfrmBookFbdCopies.Changed(Sender: TObject);
var Pattern: string;
begin
  if not Assigned(FPreview) or Assigned(FWorker) then Exit;
  FOptions.Destination := Trim(FDirectory.Text);
  FOptions.BesideBook := FBesideBook.Checked;
  FOptions.MakeZip := FZip.Checked and not FOptions.BesideBook;
  FDirectory.Enabled := not FOptions.BesideBook;
  FBrowse.Enabled := FDirectory.Enabled;
  FZip.Enabled := FDirectory.Enabled;
  FOptions.IncludeCover := FCover.Checked;
  FOptions.UseCatalogueNames := FName.Checked;
  FName.Enabled := FOptions.MakeZip;
  FOptions.UsePattern := False;
  if FOptions.BesideBook then
    FStatus.Caption := Format('Книг: %d. Пропускаются архивы и существующие FBD.', [Length(FBooks)])
  else FStatus.Caption := Format('Книг: %d. Существующие файлы в папке будут пропущены.', [Length(FBooks)]);
  Pattern := Trim(FMask.Text);
  if Pattern <> '' then
    try
      FOptions.Pattern := TImportFileNamePattern.Parse(Pattern);
      FOptions.UsePattern := True;
    except
      on E: EArgumentException do FStatus.Caption := E.Message;
    end;
  FStart.Enabled := (FOptions.BesideBook or (FOptions.Destination <> '')) and ((Pattern = '') or FOptions.UsePattern);
  FPreview.Invalidate;
end;

procedure TfrmBookFbdCopies.PreviewData(Sender: TObject; Item: TListItem);
var Preview: TFbdCopyItem;
begin
  if (Item.Index < 0) or (Item.Index >= Length(FBooks)) then Exit;
  Preview := FbdCopyPreview(FBooks[Item.Index], FOptions);
  Item.Caption := Preview.Title;
  Item.SubItems.Add(Preview.Author);
  if FbdCopyAllowed(FBooks[Item.Index], FOptions.BesideBook) then Item.SubItems.Add(Preview.FileName)
  else Item.SubItems.Add('Пропустить');
end;

procedure TfrmBookFbdCopies.StartOrStop(Sender: TObject);
begin
  if Assigned(FWorker) then
  begin
    FWorker.Terminate;
    FStart.Enabled := False;
    Exit;
  end;
  if not FOptions.BesideBook and not DirectoryExists(FOptions.Destination) then
  begin
    MHLShowWarning('Выберите существующую папку для копий.');
    Exit;
  end;
  FInputs.Enabled := False;
  FStart.Caption := 'Остановить';
  FWorker := TFbdCopyWorker.Create(FBooks, FOptions);
  FWorker.Start;
  FTimer.Enabled := True;
end;

procedure TfrmBookFbdCopies.Poll(Sender: TObject);
var Report: string;
begin
  if not Assigned(FWorker) then Exit;
  FStatus.Caption := Format('Обработано: %d из %d', [FWorker.Processed, Length(FBooks)]);
  if not FWorker.Finished then Exit;
  FTimer.Enabled := False;
  Report := Format('Сохранено: %d. Уже есть: %d. Пропущено: %d. Ошибок: %d.',
    [FWorker.FSaved, FWorker.FExists, FWorker.FSkipped, FWorker.FFailed]);
  if FWorker.Processed < Length(FBooks) then Report := 'Остановлено. ' + Report;
  if FWorker.FErrors.Count > 0 then Report := Report + sLineBreak + sLineBreak + FWorker.FErrors.Text;
  FreeAndNil(FWorker);
  FInputs.Enabled := True;
  FStart.Caption := 'Сохранить…';
  Changed(nil);
  MHLShowInfo(Report);
end;

procedure ShowFbdCopies(Owner: TComponent; const Books: TArray<TBookRecord>);
var Dialog: TfrmBookFbdCopies;
begin
  Dialog := TfrmBookFbdCopies.CreateWithBooks(Owner, Books);
  try
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

end.
