(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Authors Oleksiy Penkov   oleksiy.penkov@gmail.com
  *         Nick Rymanov     nrymanov@gmail.com
  * Created                  20.08.2008
  * Description              
  *
  * $Id: frm_genre_tree.pas 859 2010-10-11 08:46:46Z eg_ $
  *
  * History
  *
  ****************************************************************************** *)

unit frm_genre_tree;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, VirtualTrees, ExtCtrls, unit_globals, StdCtrls;

type
  TfrmGenreTree = class(TForm)
    tvGenresTree: TVirtualStringTree;
    pnButtons: TPanel;
    btnOk: TButton;
    btnCancel: TButton;
    procedure tvGenresTreeGetNodeDataSize(Sender: TBaseVirtualTree; var NodeDataSize: Integer);
    procedure tvGenresTreeGetText(Sender: TBaseVirtualTree; Node: PVirtualNode; Column: TColumnIndex; TextType: TVSTTextType; var CellText: String);
    procedure tvGenresTreeFreeNode(Sender: TBaseVirtualTree; Node: PVirtualNode);

  private
    FGenrePanel: TPanel;
    FGenreName: TEdit;
    FDraftNodes: TArray<PVirtualNode>;
    procedure AddCustomGenre(Sender: TObject);
    procedure AcceptGenres(Sender: TObject);
    procedure GenreNameKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    function AddDraftNode(const Draft: TGenreData): PVirtualNode;
  protected
    procedure DoCreate; override;

  public
    procedure SelectGenres(const Genres: TBookGenres);
    function EditBookGenres(var Book: TBookRecord): Boolean;

    procedure GetSelectedGenres(var R: TBookRecord); overload;
    procedure GetSelectedGenres(var Genres: TBookGenres); overload;
  end;

var
  frmGenreTree: TfrmGenreTree;

implementation

uses
  unit_Consts,
  unit_Localization,
  unit_MHLTheme;

{$R *.dfm}

procedure TfrmGenreTree.DoCreate;
var AddButton: TButton;
begin
  inherited;
  Localize(Self);
  FGenrePanel := TPanel.Create(Self);
  FGenrePanel.Parent := Self;
  FGenrePanel.Visible := False;
  FGenrePanel.Align := alTop;
  FGenrePanel.BevelOuter := bvNone;
  FGenrePanel.Height := MulDiv(38,CurrentPPI,96);
  FGenrePanel.Padding.SetBounds(MulDiv(8,CurrentPPI,96),MulDiv(7,CurrentPPI,96),
    MulDiv(8,CurrentPPI,96),MulDiv(5,CurrentPPI,96));

  AddButton := TButton.Create(Self);
  AddButton.Name := 'AddCustomGenre';
  AddButton.Parent := FGenrePanel;
  AddButton.Align := alRight;
  AddButton.Width := MulDiv(88,CurrentPPI,96);
  AddButton.Caption := 'Добавить';
  AddButton.OnClick := AddCustomGenre;

  FGenreName := TEdit.Create(Self);
  FGenreName.Name := 'CustomGenreName';
  FGenreName.Parent := FGenrePanel;
  FGenreName.AlignWithMargins := True;
  FGenreName.Margins.SetBounds(0,0,MulDiv(6,CurrentPPI,96),0);
  FGenreName.Align := alClient;
  FGenreName.Text := '';
  FGenreName.TextHint := 'Свой жанр';
  FGenreName.OnKeyDown := GenreNameKeyDown;
  btnOk.OnClick := AcceptGenres;
end;

function TfrmGenreTree.AddDraftNode(const Draft: TGenreData): PVirtualNode;
var Data: PGenreData;
begin
  Result := tvGenresTree.AddChild(nil);
  Data := tvGenresTree.GetNodeData(Result);
  Initialize(Data^);
  Data^ := Draft;
  FDraftNodes := FDraftNodes + [Result];
end;

procedure TfrmGenreTree.AddCustomGenre(Sender: TObject);
var
  Name: string;
  Node: PVirtualNode;
  Data: PGenreData;
  Draft: TGenreData;
begin
  Name := Trim(FGenreName.Text);
  if Name = '' then Exit;
  Node := tvGenresTree.GetFirst;
  while Assigned(Node) do
  begin
    Data := tvGenresTree.GetNodeData(Node);
    if (Node^.ChildCount = 0) and SameText(Data^.GenreAlias, Name) then Break;
    Node := tvGenresTree.GetNext(Node);
  end;
  if not Assigned(Node) then
  begin
    Draft := Default(TGenreData);
    Draft.GenreAlias := Name;
    Draft.Origin := goUser;
    Node := AddDraftNode(Draft);
  end;
  tvGenresTree.Selected[Node] := True;
  tvGenresTree.FocusedNode := Node;
  tvGenresTree.ScrollIntoView(Node, True);
  FGenreName.Text := '';
end;

procedure TfrmGenreTree.AcceptGenres(Sender: TObject);
begin
  if FGenrePanel.Visible then AddCustomGenre(Sender);
end;

procedure TfrmGenreTree.GenreNameKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Trim(FGenreName.Text) <> '') then
  begin
    AddCustomGenre(Sender);
    Key := 0;
  end;
end;

function TfrmGenreTree.EditBookGenres(var Book: TBookRecord): Boolean;
begin
  tvGenresTree.ClearSelection;
  SelectGenres(Book.Genres);
  for var Genre in Book.Genres do
    if Genre.Origin = goUser then tvGenresTree.Selected[AddDraftNode(Genre)] := True;
  FGenreName.Text := '';
  FGenrePanel.Visible := True;
  try
    ApplyMHLControlTheme(Self);
    Result := ShowModal = mrOk;
    if Result then GetSelectedGenres(Book);
  finally
    FGenrePanel.Visible := False;
    for var Node in FDraftNodes do tvGenresTree.DeleteNode(Node);
    FDraftNodes := nil;
  end;
end;

procedure TfrmGenreTree.SelectGenres(const Genres: TBookGenres);
var
  Genre: TGenreData;
  Node: PVirtualNode;
  Data: PGenreData;
begin
  for Genre in Genres do
  begin
    Node := tvGenresTree.GetFirst;
    while Assigned(Node) do
    begin
      Data := tvGenresTree.GetNodeData(Node);
      if Data^.GenreCode = Genre.GenreCode then
      begin
        tvGenresTree.Selected[Node] := True;
        tvGenresTree.Expanded[Node.Parent] := True;
        Break;
      end;
      Node := tvGenresTree.GetNext(Node);
    end;
  end;
end;

procedure TfrmGenreTree.GetSelectedGenres(var Genres: TBookGenres);
var
  Node: PVirtualNode;
  Data: PGenreData;
begin
  SetLength(Genres, 0);

  Node := tvGenresTree.GetFirstSelected;
  while Assigned(Node) do
  begin
    Data := tvGenresTree.GetNodeData(Node);
    if Assigned(Data) then
      Genres := Genres + [Data^];
    Node := tvGenresTree.GetNextSelected(Node);
  end;
end;

procedure TfrmGenreTree.GetSelectedGenres(var R: TBookRecord);
begin
  R.ClearGenres;

  GetSelectedGenres(R.Genres);

  if R.GenreCount = 0 then
    TGenresHelper.Add(R.Genres, UNKNOWN_GENRE_CODE, '', '');
end;

procedure TfrmGenreTree.tvGenresTreeFreeNode(Sender: TBaseVirtualTree; Node: PVirtualNode);
var
  Data: PGenreData;
begin
  Data := tvGenresTree.GetNodeData(Node);
  if Assigned(Data) then
    Finalize(Data^);
end;

procedure TfrmGenreTree.tvGenresTreeGetNodeDataSize(Sender: TBaseVirtualTree; var NodeDataSize: Integer);
begin
  NodeDataSize := Sizeof(TGenreData);
end;

procedure TfrmGenreTree.tvGenresTreeGetText(Sender: TBaseVirtualTree; Node: PVirtualNode; Column: TColumnIndex;
  TextType: TVSTTextType; var CellText: String);
var
  Data: PGenreData;
begin
  Data := tvGenresTree.GetNodeData(Node);
  CellText := Data^.GenreAlias;
end;

end.
