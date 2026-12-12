(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Oleksiy Penkov  oleksiy.penkov@gmail.com
  * Created             12.02.2010
  * Description
  *
  * $Id: unit_TreeUtils.pas 1128 2013-06-27 08:07:15Z koreec $
  *
  * History
  * NickR 15.02.2010    Код переформатирован
  *
  ****************************************************************************** *)

unit unit_TreeUtils;

interface

uses
  VirtualTrees,
  BookTreeView,
  SysUtils,
  unit_Globals,
  unit_Consts,
  unit_Interfaces;

type
  TSelectionList = array of PVirtualNode;

function FindParentInTree(Tree: TVirtualStringTree; const Folder: string): PVirtualNode;
function FindSeriesInTree(Tree: TBookTree; Parent: PVirtualNode; SeriesID: Integer): PVirtualNode;
procedure GetSelections(Tree: TBookTree; out List: TSelectionList);

procedure FillAuthorTree(Tree: TVirtualStringTree; const AuthorIterator: IAuthorIterator; SelectID: Integer = MHL_INVALID_ID);
procedure FillSeriesTree(Tree: TVirtualStringTree; const SeriesIterator: ISeriesIterator; SelectID: Integer = MHL_INVALID_ID);
procedure FillGenresTree(Tree: TVirtualStringTree; const GenreIterator: IGenreIterator; FillFB2: Boolean = False; const SelectCode: string = '');
procedure FillGroupsList(Tree: TVirtualStringTree; const GroupIterator: IGroupIterator; SelectID: Integer = MHL_INVALID_ID);

function Export2HTML(const Tag: integer; const Path: string; var Tree: TBookTree): string;

implementation

uses
  unit_UserData,
  unit_Settings,
  Generics.Collections,
  System.Classes, Winapi.Windows, Winapi.Messages, VirtualTrees.Types, unit_StartupCatalog;

type
  // Only fully initialized nodes are exposed to paint. Tree events remain
  // synchronized until selection, counts and the requested sort are final.
  TSelectorFeed<T: record> = class
  private
    FTree: TVirtualStringTree;
    FSource: IIterator<T>;
    FReader: TStreamedRows<T>;
    FPump: TFunc<Boolean>;
    FLastPaint, FLastCheck, FDelay: UInt64;
    FNextRoot: PVirtualNode;
    FRowsPainted: Cardinal;
    function PaintBatch: Boolean;
  public
    constructor Create(Tree: TVirtualStringTree; const Source: IIterator<T>);
    destructor Destroy; override;
    function Next(out Value: T): Boolean;
    function AddFlatRow: PVirtualNode;
  end;

constructor TSelectorFeed<T>.Create(Tree: TVirtualStringTree; const Source: IIterator<T>);
begin
  inherited Create;
  FTree := Tree;
  FSource := Source;
  if not Tree.Showing then Exit;
  FPump := function: Boolean begin Result := PaintBatch; end;
  FReader := TStreamedRows<T>.Create(function: IIterator<T> begin Result := FSource; end);
  FReader.Start;
end;

destructor TSelectorFeed<T>.Destroy;
begin
  FReader.Free;
  inherited;
end;

function TSelectorFeed<T>.PaintBatch: Boolean;
var Now: UInt64; Msg: TMsg;
begin
  Result := False;
  Now := GetTickCount64;
  if (FTree.TotalCount > FRowsPainted) and ((FLastPaint = 0) or
    ((FTree.TotalCount - FRowsPainted >= 4096) and (Now - FLastPaint >= FDelay))) then
  begin
    // Do not re-sort an increasingly large list on every preview.
    var Options := FTree.TreeOptions.AutoOptions;
    FTree.TreeOptions.AutoOptions := Options - [toAutoSort];
    try
      FTree.EndUpdate;
      RedrawWindow(FTree.Handle, nil, 0, RDW_INVALIDATE or RDW_UPDATENOW);
      FLastPaint := GetTickCount64;
      FDelay := 250 + (FLastPaint - Now) * 8;
      FRowsPainted := FTree.TotalCount;
      Now := FLastPaint;
    finally
      FTree.BeginUpdate;
      FTree.TreeOptions.AutoOptions := Options;
    end;
  end;
  if Now - FLastCheck < 16 then Exit;
  FLastCheck := Now;
  PeekMessage(Msg, 0, 0, 0, PM_NOREMOVE);
  while PeekMessage(Msg, 0, WM_PAINT, WM_PAINT, PM_NOREMOVE) do
  begin
    if Msg.message = WM_QUIT then Exit(True);
    if PeekMessage(Msg, 0, WM_PAINT, WM_PAINT, PM_REMOVE) then DispatchMessage(Msg);
  end;
end;

function TSelectorFeed<T>.Next(out Value: T): Boolean;
begin
  if FReader = nil then Exit(FSource.Next(Value));
  Result := FReader.Next(Value, FPump);
end;

function TSelectorFeed<T>.AddFlatRow: PVirtualNode;
var Previous: PVirtualNode;
begin
  if FReader = nil then Exit(FTree.AddChild(nil));
  // Flat selectors map one-to-one to rows. Reserve precisely this batch
  // and do not call the tree's per-child insert/update path on every name.
  if FNextRoot = nil then
  begin
    Previous := FTree.RootNode.LastChild;
    FTree.RootNodeCount := FTree.RootNodeCount + Cardinal(1 + FReader.RemainingInBatch);
    if Previous = nil then FNextRoot := FTree.RootNode.FirstChild
    else FNextRoot := Previous.NextSibling;
  end;
  Result := FNextRoot;
  FNextRoot := Result.NextSibling;
end;

function Export2HTML;
const
  HTMLHead =
    '<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.0//EN">' + CRLF +
    '<html>' + CRLF +
    '<head>' + CRLF +
    '  <meta http-equiv="Content-Type" content="text/html; charset=utf-8">' + CRLF +
    '  <title>HomeLibre HTML</title>' + CRLF +
    '</head>' + CRLF +
    '<body>' + CRLF;
  HTMLFoot =
    '</body>' + CRLF +
    '</html>' + CRLF;

  Ext: array [351 .. 353] of string = ('html', 'txt', 'rtf');
var
  FS: TFileStream;
  Str: AnsiString;
  Bytes: TBytes;
  BOM: TBytes;
begin
  Result := (Path + 'book_list.' + Ext[Tag]);

  FS := TFileStream.Create(Result, fmCreate);
  try
    case Tag of
      351:
        begin
          // И наш заголовок, и <META> от VirtualTrees объявляют charset=utf-8,
          // поэтому и байты файла должны быть UTF-8, а не ANSI. BOM здесь лишний:
          // кодировка уже указана в самой разметке.
          Bytes := TEncoding.UTF8.GetBytes(HTMLHead + Tree.ContentToHTML(tstAll) + HTMLFoot);
          if Length(Bytes) > 0 then
            FS.WriteBuffer(Bytes[0], Length(Bytes));
        end;

      352:
        begin
          // В .txt нет места для указания кодировки, поэтому пишем UTF-8 с BOM —
          // именно по нему Notepad, Excel и другие правильно распознают файл.
          BOM := TEncoding.UTF8.GetPreamble;
          FS.WriteBuffer(BOM[0], Length(BOM));

          Bytes := TEncoding.UTF8.GetBytes(Tree.ContentToText(tstAll, Chr(9)));
          if Length(Bytes) > 0 then
            FS.WriteBuffer(Bytes[0], Length(Bytes));
        end;

      353:
        begin
          // RTF от VirtualTrees уже содержит собственный \ansicpg и \'xx-последовательности,
          // поэтому отдаём его байт за байтом.
          Str := Tree.ContentToRTF(tstAll);
          if Length(Str) > 0 then
            FS.WriteBuffer(PAnsiChar(Str)^, Length(Str));
        end;
    end;
  finally
    FreeAndNil(FS);
  end;
end;


procedure GetSelections(Tree: TBookTree; out List: TSelectionList);
var
  Node: PVirtualNode;
  i: Integer;
begin
  SetLength(List, Tree.SelectedCount);
  Node := Tree.GetFirstSelected;
  for i := 0 to Tree.SelectedCount - 1 do
  begin
    List[i] := Node;
    Node := Tree.GetNextSelected(Node);
  end;
end;

function FindParentInTree(Tree: TVirtualStringTree; const Folder: string): PVirtualNode;
var
  Node: PVirtualNode;
  Data: PFileData;
begin
  Result := nil;
  Node := Tree.GetFirst;
  Data := Tree.GetNodeData(Node);
  if Data = nil then
    Exit;

  while Node <> nil do
  begin
    Data := Tree.GetNodeData(Node);
    if (Data.DataType = dtFolder) and (Data.Folder = Folder) then
    begin
      Result := Node;
      Break;
    end;
    Node := Tree.GetNext(Node);
  end;
end;

function FindSeriesInTree(Tree: TBookTree; Parent: PVirtualNode; SeriesID: Integer): PVirtualNode;
var
  Node: PVirtualNode;
  Data: PBookRecord;
begin
  Result := nil;
  if Assigned(Parent) then
    Node := Parent.FirstChild
  else
    Node := Tree.GetFirst;

  while Assigned(Node) do
  begin
    Data := Tree.GetNodeData(Node);
    Assert(Assigned(Data));
    if (Data^.nodeType = ntSeriesInfo) and (Data.SeriesID = SeriesID) then
    begin
      Result := Node;
      Break;
    end;
    Node := Tree.GetNextSibling(Node);
  end;
end;

procedure SafeSelectNode(Tree: TVirtualStringTree; Node: PVirtualNode);
begin
  Assert(Assigned(Tree));

  if not Assigned(Node) then
    Node := Tree.GetFirst;

  if Assigned(Node) then
  begin
    Tree.Selected[Node] := True;
    Tree.FocusedNode := Node;
    Tree.TopNode := Node;
    Tree.ScrollIntoView(Node, True);
  end;
end;

procedure FillAuthorTree(Tree: TVirtualStringTree; const AuthorIterator: IAuthorIterator; SelectID: Integer = MHL_INVALID_ID);
var
  Node: PVirtualNode;
  NodeData: PAuthorData;
  AuthorData: TAuthorData;
  SelectedNode: PVirtualNode;
begin
  Tree.NodeDataSize := SizeOf(TAuthorData);

  Tree.BeginSynch;
  try
    Tree.BeginUpdate;
    try
      Tree.Clear;
      SelectedNode := nil;

      var Rows := TSelectorFeed<TAuthorData>.Create(Tree, AuthorIterator);
      try
        while Rows.Next(AuthorData) do
        begin
          Node := Rows.AddFlatRow;
          NodeData := Tree.GetNodeData(Node);

          Initialize(NodeData^);
          NodeData^ := AuthorData;

          if NodeData^.AuthorID = SelectID then
            SelectedNode := Node;
        end;
      finally Rows.Free; end;

      if (Tree.Header.SortColumn >= 0) and not (toAutoSort in Tree.TreeOptions.AutoOptions) then
        Tree.SortTree(Tree.Header.SortColumn, Tree.Header.SortDirection);
      SafeSelectNode(Tree, SelectedNode);
    finally
      Tree.EndUpdate;
    end;
  finally
    Tree.EndSynch;
  end;
end;

procedure FillSeriesTree(Tree: TVirtualStringTree; const SeriesIterator: ISeriesIterator; SelectID: Integer = MHL_INVALID_ID);
var
  Node: PVirtualNode;
  Data: PSeriesData;
  SelectedNode: PVirtualNode;
  SeriesData: TSeriesData;
begin
  Tree.NodeDataSize := SizeOf(TSeriesData);

  Tree.BeginSynch;
  try
    Tree.BeginUpdate;
    try
      Tree.Clear;
      SelectedNode := nil;

      var Rows := TSelectorFeed<TSeriesData>.Create(Tree, SeriesIterator);
      try
        while Rows.Next(SeriesData) do
        begin
          Node := Rows.AddFlatRow;
          Data := Tree.GetNodeData(Node);

          Initialize(Data^);
          Data^ := SeriesData;

          if Data^.SeriesID = SelectID then
            SelectedNode := Node;
        end;
      finally Rows.Free; end;

      if (Tree.Header.SortColumn >= 0) and not (toAutoSort in Tree.TreeOptions.AutoOptions) then
        Tree.SortTree(Tree.Header.SortColumn, Tree.Header.SortDirection);
      SafeSelectNode(Tree, SelectedNode);
    finally
      Tree.EndUpdate;
    end;
  finally
    Tree.EndSynch;
  end;
end;

procedure FillGenresTree(Tree: TVirtualStringTree; const GenreIterator: IGenreIterator; FillFB2: Boolean = False; const SelectCode: string = '');
var
  GenreNode: PVirtualNode;
  Data: PGenreData;
  Genre: TGenreData;
  Nodes: TDictionary<string, PVirtualNode>;
  ParentNode: PVirtualNode;
  SelectedNode: PVirtualNode;
  UnknownGenre: TGenreData;
  HasUnknownGenre: Boolean;

  procedure AddGenreNode(const Item: TGenreData);
  begin
    ParentNode := nil;
    if (Item.ParentCode <> '0') and Nodes.ContainsKey(Item.ParentCode) then
      ParentNode := Nodes[Item.ParentCode];

    GenreNode := Tree.AddChild(ParentNode);
    Data := Tree.GetNodeData(GenreNode);

    Initialize(Data^);
    Data^ := Item;
    if not FillFB2 then
      Data^.FB2GenreCode := '';

    Nodes.AddOrSetValue(Data^.GenreCode, GenreNode);

    if Data^.GenreCode = SelectCode then
      SelectedNode := GenreNode;
  end;

begin
  Tree.NodeDataSize := SizeOf(TGenreData);

  Nodes := TDictionary<string, PVirtualNode>.Create;
  try
    Tree.BeginSynch;
    try
      Tree.BeginUpdate;
      try
        Tree.Clear;
        SelectedNode := nil;
        UnknownGenre.Clear;
        HasUnknownGenre := False;

        var Rows := TSelectorFeed<TGenreData>.Create(Tree, GenreIterator);
        try
          while Rows.Next(Genre) do
          begin
            if Genre.GenreCode = UNKNOWN_GENRE_CODE then
            begin
              UnknownGenre := Genre;
              HasUnknownGenre := True;
              Continue;
            end;

            AddGenreNode(Genre);
          end;
        finally Rows.Free; end;

        // "Unsorted" is a fallback bucket rather than a useful browsing
        // category. Keep it available, but place it after all regular genres
        // so an empty saved selection never opens the largest bucket first.
        if HasUnknownGenre then
          AddGenreNode(UnknownGenre);

        SafeSelectNode(Tree, SelectedNode);
      finally
        Tree.EndUpdate;
      end;
    finally
      Tree.EndSynch;
    end;
  finally
    Nodes.Free;
  end;
end;

procedure FillGroupsList(Tree: TVirtualStringTree; const GroupIterator: IGroupIterator; SelectID: Integer = MHL_INVALID_ID);
var
  Node: PVirtualNode;
  Data: PGroupData;
  SelectedNode: PVirtualNode;
  Group: TGroupData;
begin
  Tree.BeginSynch;
  try
    Tree.BeginUpdate;
    try
      Tree.Clear;
      SelectedNode := nil;

      var Rows := TSelectorFeed<TGroupData>.Create(Tree, GroupIterator);
      try
        while Rows.Next(Group) do
        begin
          Node := Rows.AddFlatRow;
          Data := Tree.GetNodeData(Node);

          Initialize(Data^);
          Data^ := Group;

          if Data^.GroupID = SelectID then
            SelectedNode := Node;
        end;
      finally Rows.Free; end;

      SafeSelectNode(Tree, SelectedNode);
    finally
      Tree.EndUpdate;
    end;
  finally
    Tree.EndSynch;
  end;
end;


end.
