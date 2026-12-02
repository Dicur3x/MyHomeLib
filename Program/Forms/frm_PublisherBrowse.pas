{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit frm_PublisherBrowse;

interface

uses
  System.Classes, Vcl.Forms, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.ExtCtrls, unit_Globals;

type
  TPublisherRow = record
    Name, Key: string;
    BookCount: Int64;
  end;

  TPublisherBrowseWorker = class(TThread)
  private
    FFileName: string;
    FHideDeleted: Boolean;
    FRows: TArray<TPublisherRow>;
    FError: string;
    FDone: Integer;
    function Cancelled: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const FileName: string; HideDeleted: Boolean);
    function Done: Boolean;
  end;

  TfrmPublisherBrowse = class(TForm)
  private
    FWorker: TPublisherBrowseWorker;
    FTimer: TTimer;
    FQuery: TEdit;
    FList: TListView;
    FStatus: TLabel;
    FChoose: TButton;
    FRows: TArray<TPublisherRow>;
    FMatches: TArray<Integer>;
    FReady: Boolean;
    FSelectedPublisher: string;
    procedure FinishLoading(Sender: TObject);
    procedure FilterRows(Sender: TObject);
    procedure ReadRow(Sender: TObject; Item: TListItem);
    procedure SelectionChanged(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure FitColumns(Sender: TObject);
    procedure FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ChoosePublisher(Sender: TObject);
  public
    constructor CreateForCollection(Owner: TComponent; const Collection: TCollectionInfo;
      HideDeleted: Boolean);
    destructor Destroy; override;
    property SelectedPublisher: string read FSelectedPublisher;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Math, System.SyncObjs, System.Generics.Collections,
  Vcl.Controls, SQLiteWrap, unit_SearchUtils, unit_MHLTheme, unit_Diagnostics;

constructor TPublisherBrowseWorker.Create(const FileName: string; HideDeleted: Boolean);
begin
  inherited Create(True);
  FFileName := FileName;
  FHideDeleted := HideDeleted;
end;

function TPublisherBrowseWorker.Cancelled: Boolean;
begin
  Result := Terminated;
end;

function TPublisherBrowseWorker.Done: Boolean;
begin
  Result := TInterlocked.CompareExchange(FDone,0,0) <> 0;
end;

procedure TPublisherBrowseWorker.Execute;
var DB: TSQLiteDatabase; Query: TSQLiteQuery; Rows: TList<TPublisherRow>;
  SQL: string; Row: TPublisherRow;
begin
  SQLiteCancelCallback := Cancelled;
  try
    try
      DB := TSQLiteDatabase.CreateReadOnly(FFileName);
      try
        DB.SetTimeout(300);
        SQL := 'SELECT MIN(' + SQL_PUBLISHER_NAME + ') AS Name, ' +
          SQL_PUBLISHER_KEY + ' AS PublisherKey, COUNT(*) FROM Books b WHERE ' +
          SQL_PUBLISHER_NAME + '<>''''';
        if FHideDeleted then SQL := SQL + ' AND b.IsDeleted=0';
        SQL := SQL + ' GROUP BY PublisherKey ORDER BY Name COLLATE MHL_SYSTEM_NOCASE,PublisherKey';
        Query := DB.NewQuery(SQL);
        try
          Rows := TList<TPublisherRow>.Create;
          try
            Query.Open;
            while not Query.Eof and not Terminated do
            begin
              Row.Name := Query.FieldAsString(0);
              Row.Key := Query.FieldAsString(1);
              Row.BookCount := Query.FieldAsInt(2);
              Rows.Add(Row);
              Query.Next;
            end;
            if not Terminated then FRows := Rows.ToArray;
          finally Rows.Free; end;
        finally Query.Free; end;
      finally DB.Free; end;
    except
      on E: Exception do
        if not Terminated then
        begin
          FError := 'Не удалось прочитать список издательств. Откройте его снова после завершения других операций.';
          LogDiagnosticError('publisher-browse', E);
        end;
    end;
  finally
    SQLiteCancelCallback := nil;
    TInterlocked.Exchange(FDone,1);
  end;
end;

constructor TfrmPublisherBrowse.CreateForCollection(Owner: TComponent;
  const Collection: TCollectionInfo; HideDeleted: Boolean);
var Footer: TPanel; CloseButton: TButton; Column: TListColumn;
begin
  inherited CreateNew(Owner);
  Name := 'PublisherBrowse';
  Caption := 'Издательства — ' + Collection.DisplayName;
  Position := poOwnerFormCenter;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  ClientWidth := 560;
  ClientHeight := 410;
  Constraints.MinWidth := 430;
  Constraints.MinHeight := 275;
  Padding.SetBounds(12,10,12,8);

  FQuery := TEdit.Create(Self); FQuery.Parent := Self;
  FQuery.Name := 'PublisherBrowseFilter';
  FQuery.Text := '';
  FQuery.TextHint := 'Название издательства';
  FQuery.Align := alTop;
  FQuery.OnChange := FilterRows;
  FQuery.OnKeyDown := FilterKeyDown;

  Footer := TPanel.Create(Self); Footer.Parent := Self;
  Footer.Align := alBottom; Footer.BevelOuter := bvNone;
  Footer.Height := 38;
  FChoose := TButton.Create(Self); FChoose.Parent := Footer;
  FChoose.Name := 'PublisherBrowseChoose';
  FChoose.Caption := 'Показать книги';
  FChoose.SetBounds(Footer.Width-205,5,112,29);
  FChoose.Anchors := [akTop,akRight];
  FChoose.Default := True; FChoose.Enabled := False;
  FChoose.OnClick := ChoosePublisher;
  CloseButton := TButton.Create(Self); CloseButton.Parent := Footer;
  CloseButton.Caption := 'Отмена';
  CloseButton.SetBounds(Footer.Width-86,5,86,29);
  CloseButton.Anchors := [akTop,akRight];
  CloseButton.ModalResult := mrCancel; CloseButton.Cancel := True;

  FStatus := TLabel.Create(Self); FStatus.Parent := Self;
  FStatus.Name := 'PublisherBrowseStatus';
  FStatus.AlignWithMargins := True;
  FStatus.Margins.Top := 5; FStatus.Margins.Bottom := 5;
  FStatus.Align := alBottom; FStatus.WordWrap := True;
  FStatus.Caption := 'Читаем список издательств…';

  FList := TListView.Create(Self); FList.Parent := Self;
  FList.Name := 'PublisherBrowseList';
  FList.AlignWithMargins := True; FList.Margins.SetBounds(0,8,0,0);
  FList.Align := alClient; FList.ViewStyle := vsReport; FList.OwnerData := True;
  FList.ReadOnly := True; FList.RowSelect := True; FList.HideSelection := False;
  FList.ColumnClick := False;
  FList.OnData := ReadRow; FList.OnSelectItem := SelectionChanged;
  FList.OnDblClick := ChoosePublisher;
  Column := FList.Columns.Add; Column.Caption := 'Издательство';
  Column := FList.Columns.Add; Column.Caption := 'Книг'; Column.Alignment := taRightJustify;
  FList.OnResize := FitColumns;
  FitColumns(FList);
  ActiveControl := FQuery;

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False; FTimer.Interval := 60; FTimer.OnTimer := FinishLoading;
  ApplyMHLControlTheme(Self);
  FWorker := TPublisherBrowseWorker.Create(Collection.DBFileName,HideDeleted);
  FWorker.Start;
  FTimer.Enabled := True;
end;

destructor TfrmPublisherBrowse.Destroy;
begin
  if Assigned(FTimer) then FTimer.Enabled := False;
  if Assigned(FWorker) then FWorker.Terminate;
  FWorker.Free;
  inherited;
end;

procedure TfrmPublisherBrowse.FinishLoading(Sender: TObject);
begin
  if not FWorker.Done then Exit;
  FTimer.Enabled := False;
  FWorker.WaitFor;
  FRows := FWorker.FRows;
  var Failed := FWorker.FError <> '';
  if Failed then FStatus.Caption := FWorker.FError;
  FreeAndNil(FWorker);
  if Failed then Exit;
  FReady := True;
  FilterRows(FQuery);
end;

procedure TfrmPublisherBrowse.FilterRows(Sender: TObject);
var Lookup: string; Count: Integer;
begin
  if not FReady then Exit;
  Lookup := PublisherSearchKey(FQuery.Text);
  SetLength(FMatches,Length(FRows));
  Count := 0;
  for var I := 0 to High(FRows) do
    if (Lookup = '') or FRows[I].Key.Contains(Lookup) then
    begin
      FMatches[Count] := I;
      Inc(Count);
    end;
  SetLength(FMatches,Count);
  FList.Items.BeginUpdate;
  try
    FList.Items.Count := 0;
    FList.Items.Count := Count;
    if Count>0 then
    begin
      FList.Items[0].Selected := True;
      FList.Items[0].Focused := True;
      FList.Items[0].MakeVisible(False);
    end;
  finally FList.Items.EndUpdate; end;
  FChoose.Enabled := Count>0;
  if Length(FRows)=0 then
    FStatus.Caption := 'В карточках книг нет сведений об издательствах.'
  else if Count=0 then
    FStatus.Caption := 'Издательства не найдены.'
  else
    FStatus.Caption := Format('Найдено издательств: %d',[Count]);
end;

procedure TfrmPublisherBrowse.ReadRow(Sender: TObject; Item: TListItem);
begin
  if (Item.Index<0) or (Item.Index>=Length(FMatches)) then Exit;
  var Row := FRows[FMatches[Item.Index]];
  Item.Caption := Row.Name;
  Item.SubItems.Add(IntToStr(Row.BookCount));
end;

procedure TfrmPublisherBrowse.SelectionChanged(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  FChoose.Enabled := FList.SelCount > 0;
end;

procedure TfrmPublisherBrowse.FitColumns(Sender: TObject);
begin
  FList.Columns[1].Width := MulDiv(92,CurrentPPI,96);
  FList.Columns[0].Width := Max(MulDiv(160,CurrentPPI,96),
    FList.ClientWidth-FList.Columns[1].Width-MulDiv(22,CurrentPPI,96));
end;

procedure TfrmPublisherBrowse.FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key=VK_DOWN) and (FList.Items.Count>0) then
  begin
    FList.SetFocus;
    Key := 0;
  end;
end;

procedure TfrmPublisherBrowse.ChoosePublisher(Sender: TObject);
begin
  if not Assigned(FList.Selected) then Exit;
  var Index := FList.Selected.Index;
  if (Index<0) or (Index>=Length(FMatches)) then Exit;
  FSelectedPublisher := FRows[FMatches[Index]].Name;
  ModalResult := mrOk;
end;

end.
