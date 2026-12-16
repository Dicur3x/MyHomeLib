unit unit_BookCoverGrid;

interface

uses Winapi.Windows, Winapi.Messages, System.Classes, System.Types, System.Generics.Collections,
  Vcl.Controls, Vcl.ExtCtrls, Vcl.Graphics, Vcl.Grids, VirtualTrees.Types, BookTreeView, unit_Globals;

type
  TCompareCoverBooks = function(Tag: Integer; Data1, Data2: PBookRecord; PublisherSeries: Boolean): Integer of object;
  TBookCoverGrid = class(TDrawGrid)
  private
    FTree: TBookTree;
    FNodes: TList<PVirtualNode>;
    FCompare: TCompareCoverBooks;
    FOrder: TBookSortKey;
    FSortSource, FSortTarget: TArray<PVirtualNode>;
    FRunSize, FRunStart, FLeftIndex, FRightIndex, FOutput: Integer;
    FImages: TObjectDictionary<PVirtualNode, TBitmap>;
    FSpineShade: TBitmap;
    FQueue: TQueue<PVirtualNode>;
    FTimer: TTimer;
    FVersion, FActionVersion: UInt64;
    FIndexing, FIndexStarted, FBookHit, FPreviewing, FShowFirst: Boolean;
    FNextNode, FLoading, FReveal: PVirtualNode;
    FWorker: TThread;
    FAnchor, FTileWidth, FWheelRemainder: Integer;
    FThumbWidth, FThumbHeight, FLoadingIndex: Integer;
    FOnRead, FOnDelete: TNotifyEvent;
    procedure ResetOrder(KeepCovers: Boolean);
    procedure TrimCoverCache(First, Last: Integer);
    procedure ContinueSort;
    procedure Tick(Sender: TObject);
    procedure UpdateGridSize;
    procedure SelectBook(Index: Integer; Shift: TShiftState);
    procedure WMMouseWheel(var Message: TWMMouseWheel); message WM_MOUSEWHEEL;
  protected
    procedure Resize; override;
    procedure Paint; override;
    procedure DrawCell(ACol, ARow: Longint; ARect: TRect; AState: TGridDrawState); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Attach(Tree: TBookTree);
    procedure RefreshOrder(Tree: TBookTree);
    procedure PreviewRows(Tree: TBookTree; First: Boolean);
    procedure FinishPreview(Tree: TBookTree);
    procedure SetCoverSize(Size: Integer);
    procedure SetGridOrder(const Key: TBookSortKey; Compare: TCompareCoverBooks);
    procedure ShowFirstRow;
    function OrderPending: Boolean;
    function NextCoverNode(Previous: PVirtualNode): PVirtualNode;
    procedure RefreshCover(Tree: TBookTree; Node: PVirtualNode);
    property Tree: TBookTree read FTree;
    property OnRead: TNotifyEvent read FOnRead write FOnRead;
    property OnDelete: TNotifyEvent read FOnDelete write FOnDelete;
  end;

function CoverCacheCapacity(ThumbWidth, ThumbHeight, RequiredCount: Integer): Integer;

implementation

uses System.SysUtils, System.Math, System.StrUtils, System.UITypes, VirtualTrees, unit_Consts, dm_user, unit_BookInfoPreview, unit_MHLTheme, unit_FB2Utils;

constructor TBookCoverGrid.Create(AOwner: TComponent);
const SpineSamples = 8;
begin
  inherited;
  Visible := False;
  Align := alClient;
  DefaultDrawing := False;
  // Match the unused space beyond the last row and column to the cells.
  StyleElements := StyleElements - [seClient];
  Options := [];
  ScrollBars := TScrollStyle.ssVertical;
  FixedCols := 0;
  FixedRows := 0;
  ColCount := 1;
  RowCount := 1;
  DoubleBuffered := True;
  FAnchor := -1;
  FTileWidth := 132;
  FNodes := TList<PVirtualNode>.Create;
  FImages := TObjectDictionary<PVirtualNode, TBitmap>.Create([doOwnsValues]);
  FSpineShade := TBitmap.Create;
  FSpineShade.PixelFormat := pf32bit;
  FSpineShade.SetSize(SpineSamples, 1);
  // Premultiplied black needs only an alpha channel.
  for var Sample := 0 to SpineSamples - 1 do
    PCardinal(PByte(FSpineShade.ScanLine[0]) + Sample * SizeOf(Cardinal))^ :=
      Cardinal(78 * (SpineSamples - 1 - Sample) div (SpineSamples - 1)) shl 24;
  FQueue := TQueue<PVirtualNode>.Create;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 35;
  FTimer.OnTimer := Tick;
end;

destructor TBookCoverGrid.Destroy;
begin
  Attach(nil);
  FreeAndNil(FWorker);
  FreeAndNil(FQueue);
  FreeAndNil(FSpineShade);
  FreeAndNil(FImages);
  FreeAndNil(FNodes);
  inherited;
end;

procedure TBookCoverGrid.Attach(Tree: TBookTree);
begin
  if FTree = Tree then Exit;
  if Assigned(FTree) then
  begin
    FTree.Visible := True;
    if Assigned(FTree.FocusedNode) then FTree.ScrollIntoView(FTree.FocusedNode, True);
  end;
  Visible := False;
  FTree := Tree;
  RefreshOrder(Tree);
  FTimer.Enabled := Assigned(Tree);
  if not Assigned(Tree) then Exit;
  Parent := Tree.Parent;
  Color := Tree.Color;
  Font.Assign(Tree.Font);
  Tree.Visible := False;
  Visible := True;
  UpdateGridSize;
end;

procedure TBookCoverGrid.RefreshOrder(Tree: TBookTree);
begin
  if FTree = Tree then ResetOrder(False);
end;

procedure TBookCoverGrid.ResetOrder(KeepCovers: Boolean);
begin
  if not KeepCovers then
  begin
    if Assigned(FWorker) then FWorker.Terminate;
    FLoading := nil;
    FImages.Clear;
    FQueue.Clear;
  end;
  FRunSize := 0;
  FSortSource := nil;
  FSortTarget := nil;
  FNodes.Clear;
  FNextNode := nil;
  FReveal := nil;
  FIndexStarted := False;
  FPreviewing := False;
  FShowFirst := False;
  FIndexing := Assigned(FTree);
  if FIndexing then
  begin
    FVersion := FTree.DataVersion;
    FReveal := FTree.FocusedNode;
  end;
  FAnchor := -1;
  TopRow := 0;
  RowCount := 1;
  Invalidate;
end;

function TBookCoverGrid.OrderPending: Boolean;
begin
  Result := FIndexing or (FRunSize > 0);
end;

function TBookCoverGrid.NextCoverNode(Previous: PVirtualNode): PVirtualNode;
begin
  // A collapsed series is a presentation choice in the table. The grid
  // contains all matching books, without expanding the user's tree.
  if Previous = nil then Result := FTree.GetFirst
  else Result := FTree.GetNext(Previous);
  while Assigned(Result) and not FTree.IsEffectivelyVisible[Result] do
  begin
    // Skip the entire filtered subtree, including any unfiltered children.
    while (Result <> FTree.RootNode) and (Result^.NextSibling = nil) do
      Result := Result^.Parent;
    if Result = FTree.RootNode then Exit(nil);
    Result := FTree.GetNextSibling(Result);
  end;
end;

procedure TBookCoverGrid.ShowFirstRow;
begin
  // Explicit newest/oldest orders should reveal the first results even
  // when the previously selected book sorts to the very last row.
  FShowFirst := True;
  FReveal := nil;
  TopRow := 0;
end;

procedure TBookCoverGrid.SetGridOrder(const Key: TBookSortKey; Compare: TCompareCoverBooks);
begin
  FCompare := Compare;
  if (FOrder.Tag = Key.Tag) and (FOrder.Direction = Key.Direction) then Exit;
  FOrder := Key;
  RefreshOrder(FTree);
end;

// Group headers cannot participate in a global book sort. Merge only the
// visible leaf pointers, keeping the previous order usable until the swap.
// Each slice runs on the UI thread, so nodes never cross thread boundaries.
procedure TBookCoverGrid.ContinueSort;
var Started: UInt64; Middle, Stop, C, Count, Focus: Integer;
  TakeLeft: Boolean; Swap: TArray<PVirtualNode>;
begin
  Count := FNodes.Count;
  Started := GetTickCount64;
  if FSortSource = nil then
  begin
    FSortSource := FNodes.ToArray;
    SetLength(FSortTarget, Count);
    FRunStart := 0;
    FOutput := 0;
  end;
  while FRunSize < Count do
  begin
    Middle := Min(FRunStart + FRunSize, Count);
    Stop := Min(FRunStart + 2 * FRunSize, Count);
    if FOutput = FRunStart then
    begin
      FLeftIndex := FRunStart;
      FRightIndex := Middle;
    end;
    while FOutput < Stop do
    begin
      if FLeftIndex = Middle then TakeLeft := False
      else if FRightIndex = Stop then TakeLeft := True
      else
      begin
        C := FCompare(FOrder.Tag, FTree.GetNodeData(FSortSource[FLeftIndex]),
          FTree.GetNodeData(FSortSource[FRightIndex]), FTree.Tag = PAGE_PUBLISHER_SERIES);
        if FOrder.Direction = sdDescending then TakeLeft := C >= 0 else TakeLeft := C <= 0;
      end;
      if TakeLeft then
      begin
        FSortTarget[FOutput] := FSortSource[FLeftIndex];
        Inc(FLeftIndex);
      end
      else
      begin
        FSortTarget[FOutput] := FSortSource[FRightIndex];
        Inc(FRightIndex);
      end;
      Inc(FOutput);
      if ((FOutput and 127) = 0) and (GetTickCount64 - Started >= 8) then Exit;
    end;
    FRunStart := Stop;
    if Stop = Count then
    begin
      Swap := FSortSource;
      FSortSource := FSortTarget;
      FSortTarget := Swap;
      FRunSize := FRunSize * 2;
      FRunStart := 0;
      FOutput := 0;
    end;
  end;
  System.Move(FSortSource[0], FNodes.List[0], Count * SizeOf(PVirtualNode));
  FSortSource := nil;
  FSortTarget := nil;
  FRunSize := 0;
  FAnchor := -1;
  if FShowFirst then Focus := -1
  else Focus := FNodes.IndexOf(FTree.FocusedNode);
  if Focus >= 0 then
  begin
    Col := Focus mod ColCount;
    Row := Focus div ColCount;
  end;
  Invalidate;
end;

procedure TBookCoverGrid.PreviewRows(Tree: TBookTree; First: Boolean);
begin
  if FTree <> Tree then Exit;
  // Keep the first visible covers and the pending thumbnail. Final order
  // is rebuilt once after sorting, including groups that grew in the middle.
  if First then RefreshOrder(Tree)
  else
  begin
    FVersion := Tree.DataVersion;
    if not FIndexing and (FNodes.Count > 0) then
    begin
      FNextNode := NextCoverNode(FNodes.Last);
      FIndexing := FNextNode <> nil;
    end;
  end;
  FPreviewing := True;
  Tick(nil);
end;

procedure TBookCoverGrid.FinishPreview(Tree: TBookTree);
begin
  if (FTree <> Tree) or not FPreviewing then Exit;
  // Final sorting can move books under earlier groups. Reindex those same
  // nodes in their final order while retaining the decoded thumbnails.
  ResetOrder(True);
  Tick(nil);
end;

procedure TBookCoverGrid.UpdateGridSize;
var Width, Columns, PrevFirst: Integer;
begin
  if not Assigned(FNodes) or (ClientWidth <= 0) then Exit;
  PrevFirst := TopRow * ColCount;
  Width := Max(1, MulDiv(FTileWidth, CurrentPPI, 96));
  // One predictable resolution per size and DPI. Resizing the window or
  // receiving another batch of rows should not invalidate the visible covers.
  var TargetHeight:=Min(1024, MulDiv(FTileWidth * 3 div 2, CurrentPPI, 96));
  var TargetWidth:=Min(1024, Width);
  if (FThumbWidth<>TargetWidth) or (FThumbHeight<>TargetHeight) then
  begin
    FThumbWidth:=TargetWidth;
    FThumbHeight:=TargetHeight;
    if Assigned(FWorker) then FWorker.Terminate;
    FLoading:=nil;
    FImages.Clear;
    FQueue.Clear;
  end;
  Columns := Max(1, (ClientWidth - GetSystemMetrics(SM_CXVSCROLL)) div Width);
  if ColCount <> Columns then ColCount := Columns;
  var ColumnWidth := Max(1, (ClientWidth - 2) div Columns);
  var TileHeight := MulDiv((FTileWidth * 3 div 2) + 35, CurrentPPI, 96);
  var Rows := Max(1, (FNodes.Count + Columns - 1) div Columns);
  if DefaultColWidth <> ColumnWidth then DefaultColWidth := ColumnWidth;
  if DefaultRowHeight <> TileHeight then DefaultRowHeight := TileHeight;
  if RowCount <> Rows then RowCount := Rows;
  if TopRow <> Min(RowCount - 1, PrevFirst div Columns) then
    TopRow := Min(RowCount - 1, PrevFirst div Columns);
end;

procedure TBookCoverGrid.SetCoverSize(Size: Integer);
begin
  FTileWidth := EnsureRange(Size, 80, 320);
  UpdateGridSize;
  Invalidate;
end;

procedure TBookCoverGrid.RefreshCover(Tree: TBookTree; Node: PVirtualNode);
begin
  if (Tree <> FTree) or not Assigned(Node) then Exit;
  if FLoading = Node then
  begin
    FLoading := nil;
    FWorker.Terminate;
  end;
  if FImages.ContainsKey(Node) then
  begin
    FImages.Remove(Node);
    var Pending := FQueue.ToArray;
    FQueue.Clear;
    for var Cached in Pending do
      if Cached <> Node then FQueue.Enqueue(Cached);
  end;
  Invalidate;
end;

procedure TBookCoverGrid.Resize;
begin
  inherited;
  UpdateGridSize;
end;

function CoverCacheCapacity(ThumbWidth, ThumbHeight, RequiredCount: Integer): Integer;
const Budget = 32 * 1024 * 1024;
begin
  var Bytes:=4*EnsureRange(ThumbWidth,1,1024)*EnsureRange(ThumbHeight,1,1024);
  Result:=Max(RequiredCount,Min(80,Budget div Bytes));
end;

procedure TBookCoverGrid.TrimCoverCache(First, Last: Integer);
var Pending: Integer; Candidate: PVirtualNode; VisibleNodes: TDictionary<PVirtualNode,Boolean>;
begin
  // Bound off-screen retention by pixels. Pin the visible rows and the
  // look-ahead row even on wide displays, otherwise FIFO keeps reloading them.
  var Capacity:=CoverCacheCapacity(FThumbWidth,FThumbHeight,Last-First+1);
  if FQueue.Count<=Capacity then Exit;
  VisibleNodes:=TDictionary<PVirtualNode,Boolean>.Create;
  try
    for var I:=First to Last do VisibleNodes.AddOrSetValue(FNodes[I],True);
    Pending:=FQueue.Count;
    while (Pending>0) and (FQueue.Count>Capacity) do
    begin
      Candidate:=FQueue.Dequeue;
      if VisibleNodes.ContainsKey(Candidate) then FQueue.Enqueue(Candidate)
      else FImages.Remove(Candidate);
      Dec(Pending);
    end;
  finally VisibleNodes.Free; end;
end;

procedure TBookCoverGrid.Tick(Sender: TObject);
var Started: UInt64; Index, First, Last, RevealIndex: Integer; Node: PVirtualNode; Book: PBookRecord;
  Thumb: TBitmap;
begin
  if not Assigned(FTree) or not Showing or not Enabled then Exit;
  if FTree.DataVersion <> FVersion then
  begin
    if FPreviewing then Exit;
    RefreshOrder(FTree);
  end;
  if FIndexing then
  begin
    Started := GetTickCount64;
    RevealIndex := -1;
    if not FIndexStarted then
    begin
      FNextNode := NextCoverNode(nil);
      FIndexStarted := True;
    end;
    while Assigned(FNextNode) do
    begin
      Node := FNextNode;
      FNextNode := NextCoverNode(Node);
      Book := FTree.GetNodeData(Node);
      if Assigned(Book) and (Book^.NodeType = ntBookInfo) then
      begin
        if Node = FReveal then
        begin
          RevealIndex := FNodes.Count;
          FReveal := nil;
        end;
        FNodes.Add(Node);
      end;
      if GetTickCount64 - Started >= 8 then Break;
    end;
    FIndexing := Assigned(FNextNode);
    // PreviewRows calls Tick(nil) on a growing list, before its final order.
    if not FIndexing and not FPreviewing and (FOrder.Tag <> 0) and
       Assigned(FCompare) and (FNodes.Count > 1) then FRunSize := 1;
    FVersion := FTree.DataVersion;
    UpdateGridSize;
    if RevealIndex >= 0 then
    begin
      Col := RevealIndex mod ColCount;
      Row := RevealIndex div ColCount;
    end;
    Invalidate;
  end;
  if (FRunSize > 0) and Assigned(Sender) then ContinueSort;
  if FTree.ActionVersion <> FActionVersion then
  begin
    FActionVersion := FTree.ActionVersion;
    Invalidate;
  end;
  if Assigned(FWorker) then
  begin
    if not FWorker.Finished then Exit;
    try
      if Assigned(FLoading) then
      begin
        Thumb := nil;
        try Thumb := TakeBookCoverThumbnail(FWorker); except end;
        FImages.Add(FLoading, Thumb);
        FQueue.Enqueue(FLoading);
        if (FLoadingIndex<FNodes.Count) and (FNodes[FLoadingIndex]=FLoading) then
          InvalidateCell(FLoadingIndex mod ColCount,FLoadingIndex div ColCount)
        else Invalidate; // the sort order changed while decoding
      end;
    finally
      FreeAndNil(FWorker);
      FLoading := nil;
    end;
  end;
  First := TopRow * ColCount;
  Last := Min(FNodes.Count - 1, (TopRow + (ClientHeight div Max(1, DefaultRowHeight)) + 2) * ColCount - 1);
  TrimCoverCache(First,Last);
  for Index := First to Last do
  begin
    Node := FNodes[Index];
    if FImages.ContainsKey(Node) then Continue;
    Book := FTree.GetNodeData(Node);
    if not Assigned(Book) or not (bpIsLocal in Book^.BookProps) then Continue;
    FLoadingIndex:=Index;
    FWorker := StartBookCoverThumbnail(Book^, Settings.CacheCoverThumbnails,FThumbWidth,FThumbHeight);
    FLoading := Node;
    Break;
  end;
end;

procedure PaintCoverEdges(Canvas: TCanvas; const Bounds: TRect; PPI: Integer);
var Offset, Spine: Integer; Paint: TRect;
begin
  Offset := Max(1, MulDiv(2, PPI, 96));
  Spine := Max(2, MulDiv(5, PPI, 96));
  if (Bounds.Width <= 2 * Spine) or (Bounds.Height <= 2 * Spine) then Exit;
  Paint := Bounds;
  OffsetRect(Paint, Offset, Offset);
  Canvas.Brush.Color := MHLThemeBackground;
  Canvas.FillRect(Paint);
end;

procedure PaintCoverSpine(Canvas: TCanvas; Shade: TBitmap; const Bounds: TRect; PPI: Integer);
var Spine: Integer; Blend: TBlendFunction;
begin
  Spine := Max(2, MulDiv(7, PPI, 96));
  if (Bounds.Width <= 2 * Spine) or (Bounds.Height <= 2 * Spine) then Exit;
  Blend.BlendOp := AC_SRC_OVER;
  Blend.BlendFlags := 0;
  Blend.SourceConstantAlpha := 255;
  Blend.AlphaFormat := AC_SRC_ALPHA;
  Winapi.Windows.AlphaBlend(Canvas.Handle, Bounds.Left, Bounds.Top, Spine, Bounds.Height,
    Shade.Canvas.Handle, 0, 0, Shade.Width, Shade.Height, Blend);
end;

function CoverFormatColor(const Extension: string): TColor;
begin
  if Extension = 'EPUB' then Exit(RGB(193, 225, 160));
  if MatchText(Extension, ['FB2','FB3']) then Exit(RGB(223, 201, 245));
  if Extension = 'ZIP' then Exit(RGB(247, 221, 157));
  if Extension = 'PDF' then Exit(RGB(247, 184, 183));
  if MatchText(Extension, ['DJVU','DJV','DJU','DJM','DJVM']) then Exit(RGB(255, 210, 170));
  if MatchText(Extension, ['CBR','CBZ','CB7']) then Exit(RGB(172, 221, 238));
  Result := RGB(219, 225, 236);
end;

procedure PaintCoverFormat(Canvas: TCanvas; const Bounds: TRect; const Extension: string; PPI: Integer);
var Gap, Padding, Width, Height: Integer; Badge: TRect;
begin
  if Extension = '' then Exit;
  Gap := Max(2, MulDiv(4, PPI, 96));
  Padding := Max(2, MulDiv(5, PPI, 96));
  Width := Canvas.TextWidth(Extension) + 2 * Padding;
  Height := Canvas.TextHeight('Ag') + Gap;
  if (Width + 2 * Gap > Bounds.Width) or (Height + 2 * Gap > Bounds.Height) then Exit;
  Badge := Rect(Bounds.Right - Width - Gap, Bounds.Bottom - Height - Gap,
    Bounds.Right - Gap, Bounds.Bottom - Gap);
  Canvas.Brush.Color := CoverFormatColor(Extension);
  Canvas.FillRect(Badge);
  Canvas.Font.Color := RGB(30, 34, 41);
  SetBkMode(Canvas.Handle, TRANSPARENT);
  DrawText(Canvas.Handle, PChar(Extension), Length(Extension), Badge,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TBookCoverGrid.Paint;
begin
  if Assigned(FTree) then Color := FTree.Color;
  inherited;
end;

procedure TBookCoverGrid.DrawCell(ACol, ARow: Longint; ARect: TRect; AState: TGridDrawState);
var Index, Gap, TextHeight, W, H: Integer; Node: PVirtualNode; Book: PBookRecord;
  Thumb: TBitmap; Cover, Picture, Line: TRect; Selected: Boolean; Title, Subtitle, Extension: string;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ARect);
  Index := ARow * ColCount + ACol;
  // Between streamed batches the tree only appends rows. Continue to
  // paint the last published set while the next batch is being filled.
  if not Assigned(FTree) or ((FVersion <> FTree.DataVersion) and not FPreviewing) or
    (Index >= FNodes.Count) then Exit;
  Node := FNodes[Index];
  Book := FTree.GetNodeData(Node);
  if not Assigned(Book) then Exit;
  Gap := MulDiv(7, CurrentPPI, 96);
  InflateRect(ARect, -2, -2);
  Selected := (Node = FTree.FocusedNode) or FTree.Selected[Node] or
    (Node^.CheckState in [csCheckedNormal, csCheckedPressed]);
  Canvas.Font.Assign(FTree.Font);
  if Selected then
  begin
    Canvas.Brush.Color := MHLThemeSelection;
    Canvas.FillRect(ARect);
    Canvas.Font.Color := MHLThemeSelectionText;
  end;
  TextHeight := Canvas.TextHeight('Ag');
  Cover := Rect(ARect.Left + Gap, ARect.Top + Gap, ARect.Right - Gap, ARect.Bottom - 2 * TextHeight - Gap * 2);
  if (Cover.Width <= 0) or (Cover.Height <= 0) then Exit;
  Extension := UpperCase(Copy(Trim(Book^.FileExt), 1, 10).TrimLeft(['.']));
  if not FImages.TryGetValue(Node, Thumb) then Thumb := nil;
  if Assigned(Thumb) then
  begin
    W := Min(Cover.Width, MulDiv(Cover.Height, Thumb.Width, Thumb.Height));
    H := MulDiv(W, Thumb.Height, Thumb.Width);
    Picture := Rect(Cover.Left + (Cover.Width-W) div 2, Cover.Top + (Cover.Height-H) div 2,
      Cover.Left + (Cover.Width+W) div 2, Cover.Top + (Cover.Height+H) div 2);
    PaintCoverEdges(Canvas, Picture, CurrentPPI);
    DrawSmoothBookImage(Canvas, Picture, Thumb);
    PaintCoverSpine(Canvas, FSpineShade, Picture, CurrentPPI);
  end
  else
  begin
    W := Min(Cover.Width, Cover.Height * 2 div 3);
    Picture := Rect(Cover.Left + (Cover.Width-W) div 2, Cover.Top,
      Cover.Left + (Cover.Width-W) div 2 + W, Cover.Bottom);
    Canvas.Brush.Color := MHLThemeBackground;
    Canvas.FillRect(Picture);
  end;
  PaintCoverFormat(Canvas, Picture, Extension, CurrentPPI);
  if Selected then Canvas.Font.Color := MHLThemeSelectionText
  else Canvas.Font.Color := FTree.Font.Color;
  SetBkMode(Canvas.Handle, TRANSPARENT);
  Line := Rect(ARect.Left+Gap, Cover.Bottom+3, ARect.Right-Gap, Cover.Bottom+3+TextHeight);
  Title := Book^.Title;
  DrawText(Canvas.Handle, PChar(Title), Length(Title), Line,
    DT_END_ELLIPSIS or DT_SINGLELINE or DT_NOPREFIX);
  OffsetRect(Line, 0, TextHeight);
  Subtitle := '';
  if Book^.AuthorCount > 0 then Subtitle := Book^.Authors[0].GetFullName;
  var Field := FOrder.Tag;
  if (Field = 0) and (FTree.Header.SortColumn >= 0) and (Length(FTree.SortKeys) > 0) then
    Field := FTree.SortKeys[0].Tag;
  if (Field = COL_DATE) and (Book^.Date > 0) then Subtitle := BookAddedText(Book^.Date);
  DrawText(Canvas.Handle, PChar(Subtitle), Length(Subtitle), Line,
    DT_END_ELLIPSIS or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure TBookCoverGrid.SelectBook(Index: Integer; Shift: TShiftState);
var Node: PVirtualNode;
begin
  if not Assigned(FTree) or ((FVersion <> FTree.DataVersion) and not FPreviewing) or
    (Index < 0) or (Index >= FNodes.Count) then Exit;
  FReveal := nil;
  FShowFirst := False;
  Node := FNodes[Index];
  FTree.BeginUpdate;
  try
    if (ssShift in Shift) and (FAnchor >= 0) then
      for var I := Min(FAnchor, Index) to Max(FAnchor, Index) do
        FNodes[I]^.CheckState := csCheckedNormal
    else
    begin
      FAnchor := Index;
      if ssCtrl in Shift then
        if Node^.CheckState in [csCheckedNormal, csCheckedPressed] then
          Node^.CheckState := csUncheckedNormal
        else Node^.CheckState := csCheckedNormal;
    end;
    FTree.ClearSelection;
    FTree.FocusedNode := Node;
    FTree.Selected[Node] := True;
  finally
    FTree.EndUpdate;
  end;
  Col := Index mod ColCount;
  Row := Index div ColCount;
  Invalidate;
end;

procedure TBookCoverGrid.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var Cell: TGridCoord; Index: Integer;
begin
  inherited;
  FBookHit := False;
  if not (Button in [mbLeft, mbRight]) then Exit;
  Cell := MouseCoord(X, Y);
  Index := Cell.Y * ColCount + Cell.X;
  if (Cell.X >= 0) and (Cell.Y >= 0) and (Index < FNodes.Count) then
  begin
    FBookHit := Button = mbLeft;
    SelectBook(Index, Shift);
  end;
end;

procedure TBookCoverGrid.DblClick;
begin
  inherited;
  if FBookHit and Assigned(FOnRead) then FOnRead(Self);
end;

procedure TBookCoverGrid.KeyDown(var Key: Word; Shift: TShiftState);
var Index: Integer;
begin
  if (Shift = [ssCtrl]) and (Key in [VK_LEFT, VK_RIGHT]) then
  begin inherited; Exit; end;
  Index := Row * ColCount + Col;
  case Key of
    VK_LEFT: SelectBook(Index - 1, Shift);
    VK_RIGHT: SelectBook(Index + 1, Shift);
    VK_UP: SelectBook(Index - ColCount, Shift);
    VK_DOWN: SelectBook(Index + ColCount, Shift);
    VK_HOME: SelectBook(0, Shift);
    VK_END: SelectBook(FNodes.Count - 1, Shift);
    VK_SPACE: SelectBook(Index, [ssCtrl]);
    VK_RETURN: if Assigned(FOnRead) then FOnRead(Self);
    VK_DELETE: if Assigned(FOnDelete) then FOnDelete(Self);
  else
    inherited;
    Exit;
  end;
  Key := 0;
end;

procedure TBookCoverGrid.WMMouseWheel(var Message: TWMMouseWheel);
var Steps: Integer;
begin
  FReveal := nil;
  Inc(FWheelRemainder, Message.WheelDelta);
  Steps := FWheelRemainder div WHEEL_DELTA;
  FWheelRemainder := FWheelRemainder mod WHEEL_DELTA;
  if Steps <> 0 then TopRow := EnsureRange(TopRow - Steps, 0, RowCount - 1);
  Message.Result := 1;
end;

end.
