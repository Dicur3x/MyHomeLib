unit frm_ImportIssues;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls,
  unit_BookImportScan;

type
  TImportIssuesForm = class(TForm)
  private
    FIssues: TArray<TImportIssue>;
    FList: TListView;
    FDetails: TMemo;
    FShow, FCopyPaths: TButton;
    FLastCount, FLastIndex: Integer;
    procedure RowData(Sender: TObject; Item: TListItem);
    procedure RefreshSelection;
    procedure ShowFile(Sender: TObject);
    procedure CopyText(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CloseClick(Sender: TObject);
  protected
    procedure UpdateActions; override;
  public
    constructor CreateReport(AOwner: TForm; const ComponentName: string);
    procedure Reset;
    function ReportText(PathsOnly: Boolean): string;
  end;

procedure ShowImportIssues(Owner: TForm; const ComponentName, Title: string;
  const Issues: TArray<TImportIssue>);

implementation

uses
  System.SysUtils, System.Generics.Collections, Vcl.ExtCtrls, Vcl.Clipbrd,
  Winapi.Windows, Winapi.ShlObj, Winapi.ActiveX, Winapi.CommCtrl, unit_MHLTheme;

constructor TImportIssuesForm.CreateReport(AOwner: TForm; const ComponentName: string);
var Footer: TPanel;

  function AddButton(const ID, Text: string; X, W: Integer; Handler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Name := ID;
    Result.Parent := Footer;
    Result.SetBounds(X,9,W,29);
    Result.Caption := Text;
    Result.OnClick := Handler;
  end;

  procedure AddColumn(const Text: string; W: Integer);
  begin
    var Column := FList.Columns.Add;
    Column.Caption := Text;
    Column.Width := W;
  end;

begin
  inherited CreateNew(AOwner);
  Name := ComponentName;
  PopupParent := AOwner;
  Position := poOwnerFormCenter;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  ClientWidth := 820;
  ClientHeight := 420;
  Constraints.MinWidth := 640;
  Constraints.MinHeight := 300;
  Padding.SetBounds(10,10,10,0);
  Footer := TPanel.Create(Self);
  Footer.Parent := Self;
  Footer.Align := alBottom;
  Footer.Height := 47;
  Footer.BevelOuter := bvNone;
  FShow := AddButton('ShowImportSource','Показать в папке',0,146,ShowFile);
  FCopyPaths := AddButton('CopyImportPaths','Копировать пути',154,148,CopyText);
  AddButton('CopyImportReport','Копировать весь отчёт',310,172,CopyText);
  var Done := AddButton('CloseReport','Закрыть',Footer.ClientWidth-96,96,CloseClick);
  Done.Anchors := [akRight,akTop];
  Done.Cancel := True;
  FDetails := TMemo.Create(Self);
  FDetails.Name := 'ImportIssueDetails';
  FDetails.Parent := Self;
  FDetails.Align := alBottom;
  FDetails.Height := 86;
  FDetails.ReadOnly := True;
  FDetails.ScrollBars := ssVertical;
  FList := TListView.Create(Self);
  FList.Name := 'ImportIssueList';
  FList.Parent := Self;
  FList.Align := alClient;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.MultiSelect := True;
  FList.HideSelection := False;
  FList.OwnerData := True;
  FList.ColumnClick := False;
  AddColumn('Файл или папка',200);
  AddColumn('Причина',335);
  AddColumn('Расположение',235);
  FList.OnData := RowData;
  FList.OnDblClick := ShowFile;
  FList.OnKeyDown := ListKeyDown;
  ActiveControl := FList;
  ApplyMHLControlTheme(Self);
end;

procedure TImportIssuesForm.Reset;
begin
  Hide;
  FList.Items.Count := 0;
  FIssues := nil;
  FLastCount := -1;
  FDetails.Clear;
end;

procedure TImportIssuesForm.RowData(Sender: TObject; Item: TListItem);
begin
  if (Item.Index<0) or (Item.Index>=Length(FIssues)) then Exit;
  var Issue := FIssues[Item.Index];
  var Path := ExcludeTrailingPathDelimiter(Issue.Path);
  Item.Caption := ExtractFileName(Path);
  Item.SubItems.Clear;
  Item.SubItems.Add(Issue.Reason);
  Item.SubItems.Add(ExtractFileDir(Path));
end;

procedure TImportIssuesForm.UpdateActions;
begin
  inherited;
  // Virtual lists can send different notifications for clicks, ranges and
  // keyboard selection. Read the actual selection once the event has finished.
  if Visible and Assigned(FList) and FList.HandleAllocated then RefreshSelection;
end;

procedure TImportIssuesForm.RefreshSelection;
begin
  var Count := FList.SelCount;
  var I := -1;
  if Count=1 then I := ListView_GetNextItem(FList.Handle,-1,LVNI_SELECTED);
  if (FLastCount=Count) and (FLastIndex=I) then Exit;
  FLastCount := Count;
  FLastIndex := I;
  FShow.Enabled := Count=1;
  FCopyPaths.Enabled := Count>0;
  if Count=0 then FDetails.Clear
  else if Count>1 then FDetails.Text := Format('Выбрано строк: %d. Можно скопировать пути к файлам.',[Count])
  else if (I>=0) and (I<Length(FIssues)) then
    FDetails.Text := FIssues[I].Path+sLineBreak+FIssues[I].Reason;
end;

procedure TImportIssuesForm.ShowFile(Sender: TObject);
var PIDL: PItemIDList; Attributes: DWORD;
begin
  if (FList.SelCount<>1) or not Assigned(FList.Selected) then Exit;
  var Path := FIssues[FList.Selected.Index].Path;
  // Only select the original file or its container. Never execute it or
  // interpret an archive member name or error message as a shell argument.
  PIDL := nil;
  Attributes := 0;
  if Succeeded(SHParseDisplayName(PChar(Path),nil,PIDL,0,Attributes)) then
  try
    if Succeeded(SHOpenFolderAndSelectItems(PIDL,0,nil,0)) then Exit;
  finally
    CoTaskMemFree(PIDL);
  end;
  FDetails.Text := Path+sLineBreak+'Не удалось показать файл в Проводнике. Проверьте путь и доступ к папке.';
end;

function TImportIssuesForm.ReportText(PathsOnly: Boolean): string;
var Lines: TStringList; Seen: TDictionary<string,Boolean>;
begin
  Lines := TStringList.Create;
  Seen := nil;
  try
    if PathsOnly then
    begin
      Seen := TDictionary<string,Boolean>.Create;
      var Item := FList.Selected;
      while Assigned(Item) do
      begin
        var Path := FIssues[Item.Index].Path;
        if Seen.TryAdd(Path,True) then Lines.Add(Path);
        Item := FList.GetNextItem(Item,sdAll,[isSelected]);
      end;
    end
    else
      for var Issue in FIssues do Lines.Add(Issue.Path+' — '+Issue.Reason);
    Result := Lines.Text;
  finally
    Seen.Free;
    Lines.Free;
  end;
end;

procedure TImportIssuesForm.CopyText(Sender: TObject);
begin
  var Text := ReportText(Sender=FCopyPaths);
  if Text<>'' then Clipboard.AsText := Text;
end;

procedure TImportIssuesForm.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key=VK_RETURN) and (Shift=[]) then ShowFile(Sender)
  else if (Shift=[ssCtrl]) and (Key=Ord('C')) then CopyText(FCopyPaths)
  else if (Shift=[ssCtrl]) and (Key=Ord('A')) then
  begin
    ListView_SetItemState(FList.Handle,-1,LVIS_SELECTED,LVIS_SELECTED);
    RefreshSelection;
  end
  else Exit;
  Key := 0;
end;

procedure TImportIssuesForm.CloseClick(Sender: TObject);
begin
  Close;
end;

procedure ShowImportIssues(Owner: TForm; const ComponentName, Title: string;
  const Issues: TArray<TImportIssue>);
begin
  if Length(Issues)=0 then Exit;
  var Report := Owner.FindComponent(ComponentName) as TImportIssuesForm;
  if not Assigned(Report) then Report := TImportIssuesForm.CreateReport(Owner,ComponentName);
  Report.Reset;
  Report.Caption := Format('%s (%d)',[Title,Length(Issues)]);
  Report.FIssues := Issues;
  Report.FList.Items.Count := Length(Issues);
  Report.Show;
  Report.FList.ItemIndex := 0;
  Report.RefreshSelection;
  Report.BringToFront;
end;

end.
