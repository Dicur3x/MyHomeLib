{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_PublisherList;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  VirtualTrees, VirtualTrees.Types, VirtualTrees.BaseTree;

type
  TPublisherRow = record
    Name, Key: string;
    BookCount: Int64;
  end;

  TPublisherListWorker = class(TThread)
  private
    FFileName: string;
    FHideDeleted, FLocalOnly: Boolean;
    FRows: TArray<TPublisherRow>;
    FByCount: TArray<Integer>;
    FError: string;
    FDone, FPreviewReady: Integer;
    FPreview: TArray<TPublisherRow>;
    function Cancelled: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const FileName: string; HideDeleted, LocalOnly: Boolean);
    function Done: Boolean;
  end;

  TPublisherList = class(TComponent)
  private
    FWorker: TPublisherListWorker;
    FTimer: TTimer;
    FQuery: TEdit;
    FList: TVirtualStringTree;
    FStatus: TLabel;
    FRows: TArray<TPublisherRow>;
    FMatches, FByCount: TArray<Integer>;
    FSortColumn: Integer;
    FDescending: Boolean;
    FReady, FUpdating: Boolean;
    FPreferredKey: string;
    FOnSelectionChanged: TNotifyEvent;
    procedure FinishLoading(Sender: TObject);
    procedure FilterRows(Sender: TObject);
    procedure ReadRow(Sender: TBaseVirtualTree; Node: PVirtualNode; Column: TColumnIndex;
      TextType: TVSTTextType; var CellText: string);
    procedure ItemFocused(Sender: TBaseVirtualTree; Node: PVirtualNode; Column: TColumnIndex);
    procedure FitColumns(Sender: TObject);
    procedure SortColumn(Sender: TVTHeader; HitInfo: TVTHeaderHitInfo);
    procedure FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SetStatus(const Text: string);
    function GetSelectedName: string;
  public
    constructor CreateIn(Owner: TComponent; Sidebar: TWinControl; Search: TEdit);
    destructor Destroy; override;
    procedure Load(const FileName: string; HideDeleted, LocalOnly: Boolean);
    procedure Invalidate;
    procedure Reset;
    function SelectedNames: TArray<string>;
    property Ready: Boolean read FReady;
    property SelectedName: string read GetSelectedName;
    property PreferredKey: string read FPreferredKey write FPreferredKey;
    property List: TVirtualStringTree read FList;
    property OnSelectionChanged: TNotifyEvent read FOnSelectionChanged write FOnSelectionChanged;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Math, System.SyncObjs, System.Generics.Collections,
  System.Generics.Defaults, SQLiteWrap, unit_SearchUtils, unit_Diagnostics;

constructor TPublisherListWorker.Create(const FileName: string; HideDeleted, LocalOnly: Boolean);
begin
  inherited Create(True);
  FFileName := FileName;
  FHideDeleted := HideDeleted;
  FLocalOnly := LocalOnly;
end;

function TPublisherListWorker.Cancelled: Boolean;
begin
  Result := Terminated;
end;

function TPublisherListWorker.Done: Boolean;
begin
  Result := TInterlocked.CompareExchange(FDone,0,0) <> 0;
end;

procedure TPublisherListWorker.Execute;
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
        if FLocalOnly then SQL := SQL + ' AND b.IsLocal=1';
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
              // SQLite has already grouped and ordered these names. Keep an
              // immutable prefix while the count-sort index is being built.
              if Rows.Count = 128 then
              begin
                FPreview := Rows.ToArray;
                TInterlocked.Exchange(FPreviewReady, 1);
              end;
              Query.Next;
            end;
            if not Terminated then
            begin
              FRows := Rows.ToArray;
              SetLength(FByCount, Length(FRows));
              for var I := 0 to High(FByCount) do FByCount[I] := I;
              TArray.Sort<Integer>(FByCount, TComparer<Integer>.Construct(
                function(const Left, Right: Integer): Integer
                begin
                  Result := CompareValue(FRows[Right].BookCount, FRows[Left].BookCount);
                  if Result = 0 then Result := CompareValue(Left, Right);
                end));
            end;
          finally Rows.Free; end;
        finally Query.Free; end;
      finally DB.Free; end;
    except
      on E: Exception do
        if not Terminated then
        begin
          FError := 'Не удалось прочитать список издательств.';
          LogDiagnosticError('publisher-browse', E);
        end;
    end;
  finally
    SQLiteCancelCallback := nil;
    TInterlocked.Exchange(FDone,1);
  end;
end;

constructor TPublisherList.CreateIn(Owner: TComponent; Sidebar: TWinControl; Search: TEdit);
var Column: TVirtualTreeColumn;
begin
  inherited Create(Owner);
  FQuery := Search;
  FQuery.OnChange := FilterRows;
  FQuery.OnKeyDown := FilterKeyDown;

  FStatus := TLabel.Create(Self);
  FStatus.Parent := Sidebar;
  FStatus.Name := 'PublisherListStatus';
  FStatus.AlignWithMargins := True;
  FStatus.Margins.SetBounds(6,5,6,5);
  FStatus.Align := alBottom;
  FStatus.WordWrap := True;
  FStatus.Visible := False;

  // The native owner-data list exposes every offscreen row to UI Automation.
  // Use the same accessible virtual tree as the other catalogue selectors.
  FList := TVirtualStringTree.Create(Self);
  FList.Parent := Sidebar;
  FList.Name := 'PublisherList';
  FList.Align := alClient;
  FList.Header.Options := FList.Header.Options +
    [hoAutoResize, hoVisible, hoHotTrack, hoShowSortGlyphs, hoColumnResize, hoOwnerDraw];
  FList.TreeOptions.PaintOptions := FList.TreeOptions.PaintOptions - [toShowRoot, toShowTreeLines, toShowButtons];
  FList.TreeOptions.SelectionOptions := [toFullRowSelect, toRightClickSelect];
  FList.TreeOptions.MiscOptions := FList.TreeOptions.MiscOptions - [toEditable];
  FList.OnHeaderClick := SortColumn;
  FList.OnGetText := ReadRow;
  FList.OnFocusChanged := ItemFocused;
  Column := FList.Header.Columns.Add;
  Column.Text := 'Издательство';
  Column := FList.Header.Columns.Add;
  Column.Text := 'Книг';
  Column.Alignment := taRightJustify;
  FList.OnResize := FitColumns;
  FitColumns(FList);

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 60;
  FTimer.OnTimer := FinishLoading;
end;

destructor TPublisherList.Destroy;
begin
  if Assigned(FTimer) then FTimer.Enabled := False;
  if Assigned(FWorker) then FWorker.Terminate;
  FWorker.Free;
  inherited;
end;

procedure TPublisherList.Load(const FileName: string; HideDeleted, LocalOnly: Boolean);
begin
  if FReady or Assigned(FWorker) then Exit;
  SetStatus('Загрузка издательств…');
  FWorker := TPublisherListWorker.Create(FileName, HideDeleted, LocalOnly);
  FWorker.Start;
  FTimer.Enabled := True;
end;

procedure TPublisherList.Invalidate;
begin
  FTimer.Enabled := False;
  if Assigned(FWorker) then FWorker.Terminate;
  FreeAndNil(FWorker);
  FReady := False;
  FList.Clear;
  FMatches := nil;
  FRows := nil;
  FByCount := nil;
  SetStatus('');
end;

procedure TPublisherList.Reset;
begin
  Invalidate;
  FPreferredKey := '';
  FQuery.Clear;
end;

procedure TPublisherList.FinishLoading(Sender: TObject);
begin
  if not FWorker.Done then
  begin
    if (FSortColumn = 0) and not FDescending and (Trim(FQuery.Text) = '') and
      (TInterlocked.Exchange(FWorker.FPreviewReady, 0) <> 0) then
    begin
      FRows := FWorker.FPreview;
      SetLength(FMatches, Length(FRows));
      for var I := 0 to High(FMatches) do FMatches[I] := I;
      FList.RootNodeCount := Length(FMatches);
      FList.Invalidate;
    end;
    Exit;
  end;
  FTimer.Enabled := False;
  FWorker.WaitFor;
  FRows := FWorker.FRows;
  FByCount := FWorker.FByCount;
  FReady := FWorker.FError = '';
  SetStatus(FWorker.FError);
  FreeAndNil(FWorker);
  FilterRows(FQuery);
end;

procedure TPublisherList.FilterRows(Sender: TObject);
var Lookup: string; Count, RestoreIndex, Row, Position: Integer; Node: PVirtualNode;
begin
  if not FReady then
  begin
    // A changed sort/filter or a failed worker invalidates the prefix.
    FList.Clear;
    FMatches := nil;
    FRows := nil;
    Exit;
  end;
  Lookup := PublisherSearchKey(FQuery.Text);
  SetLength(FMatches, Length(FRows));
  Count := 0;
  RestoreIndex := -1;
  for var I := 0 to High(FRows) do
  begin
    Position := I;
    if FDescending <> (FSortColumn = 1) then Position := High(FRows)-I;
    if FSortColumn = 1 then Row := FByCount[Position]
    else Row := Position;
    if (Lookup <> '') and not FRows[Row].Key.Contains(Lookup) then Continue;
    if FRows[Row].Key = FPreferredKey then RestoreIndex := Count;
    FMatches[Count] := Row;
    Inc(Count);
  end;
  SetLength(FMatches, Count);
  FUpdating := True;
  FList.BeginUpdate;
  try
    FList.ClearSelection;
    FList.RootNodeCount := Count;
    if Count > 0 then
    begin
      Node := FList.GetFirst;
      for var I := 1 to RestoreIndex do Node := FList.GetNextSibling(Node);
      FList.FocusedNode := Node;
      FList.Selected[Node] := True;
      FList.ScrollIntoView(Node, True);
    end;
  finally
    FList.EndUpdate;
    FUpdating := False;
  end;
  FList.Header.SortColumn := FSortColumn;
  if FDescending then FList.Header.SortDirection := sdDescending
  else FList.Header.SortDirection := sdAscending;
  FList.Invalidate;
  if Length(FRows) = 0 then
    SetStatus('В коллекции нет издательств.')
  else if Count = 0 then
    SetStatus('Издательства не найдены.')
  else
    SetStatus('');
  if Assigned(FOnSelectionChanged) then FOnSelectionChanged(Self);
end;

procedure TPublisherList.SortColumn(Sender: TVTHeader; HitInfo: TVTHeaderHitInfo);
begin
  if (HitInfo.Button <> mbLeft) or not (HitInfo.Column in [0,1]) then Exit;
  if FSortColumn = HitInfo.Column then FDescending := not FDescending
  else
  begin
    FSortColumn := HitInfo.Column;
    FDescending := HitInfo.Column = 1;
  end;
  if SelectedName <> '' then FPreferredKey := PublisherSearchKey(SelectedName);
  FilterRows(FQuery);
end;

procedure TPublisherList.ReadRow(Sender: TBaseVirtualTree; Node: PVirtualNode; Column: TColumnIndex;
  TextType: TVSTTextType; var CellText: string);
begin
  if not Assigned(Node) or (Node.Index >= Cardinal(Length(FMatches))) then Exit;
  var Row := FRows[FMatches[Node.Index]];
  if Column = 0 then CellText := Row.Name
  else if Column = 1 then CellText := IntToStr(Row.BookCount);
end;

function TPublisherList.GetSelectedName: string;
var Node: PVirtualNode;
begin
  Result := '';
  Node := FList.FocusedNode;
  if FReady and Assigned(Node) and (Node.Index < Cardinal(Length(FMatches))) then
    Result := FRows[FMatches[Node.Index]].Name;
end;

function TPublisherList.SelectedNames: TArray<string>;
var Node: PVirtualNode; Count: Integer;
begin
  Result := nil;
  if not FReady then Exit;
  SetLength(Result, FList.SelectedCount);
  Count := 0;
  Node := FList.GetFirstSelected;
  while Assigned(Node) do
  begin
    if Node.Index < Cardinal(Length(FMatches)) then
    begin
      Result[Count] := FRows[FMatches[Node.Index]].Name;
      Inc(Count);
    end;
    Node := FList.GetNextSelected(Node);
  end;
  SetLength(Result, Count);
end;

procedure TPublisherList.ItemFocused(Sender: TBaseVirtualTree; Node: PVirtualNode; Column: TColumnIndex);
begin
  if FUpdating or not Assigned(Node) or (Node.Index >= Cardinal(Length(FMatches))) then Exit;
  FPreferredKey := FRows[FMatches[Node.Index]].Key;
  if not FReady then Exit;
  if Assigned(FOnSelectionChanged) then FOnSelectionChanged(Self);
end;

procedure TPublisherList.FitColumns(Sender: TObject);
begin
  FList.Header.Columns[1].Width := MulDiv(64,FList.CurrentPPI,96);
  FList.Header.AutoSizeIndex := 0;
end;

procedure TPublisherList.FilterKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key=VK_DOWN) and (FList.RootNodeCount>0) then
  begin
    FList.SetFocus;
    Key := 0;
  end;
end;

procedure TPublisherList.SetStatus(const Text: string);
begin
  FStatus.Caption := Text;
  FStatus.Visible := Text <> '';
end;

end.
