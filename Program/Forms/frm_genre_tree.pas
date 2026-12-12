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
  Dialogs, VirtualTrees, ExtCtrls, unit_globals, StdCtrls, unit_Interfaces;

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

function EditSelectedGenres(Owner: TForm; const Collection: IBookCollection;
  Action: TCatalogGenreAction; const Selection: TBookGenres; out Target: string): Boolean;

var
  frmGenreTree: TfrmGenreTree;

implementation

uses
  unit_Consts,
  unit_Localization,
  unit_MHLTheme, unit_CollectionWorkerThread, frm_ImportProgressForm, SQLiteWrap, ComCtrls;

{$R *.dfm}

type
  TGenreEditWorker = class(TCollectionWorker)
  private
    function IsCancelled: Boolean;
  protected
    procedure WorkFunction; override;
  public
    Action: TCatalogGenreAction;
    Selected: TBookGenres;
    Title, Target, Failure: string;
    KeepIndex: Integer;
  end;

function TGenreEditWorker.IsCancelled: Boolean;
begin
  Result:=Canceled;
end;

procedure TGenreEditWorker.WorkFunction;
var Editor: ICatalogGenreEditor;
begin
  var Saved: TSQLiteCancelCallback := SQLiteCancelCallback;
  try
    try
      SetProgressHint(pbstMarquee);
      SetComment('Обновляем жанры в каталоге…');
      if not Supports(FCollection,ICatalogGenreEditor,Editor) then
        raise EInvalidOperation.Create('Эта коллекция не поддерживает изменение жанров.');
      SQLiteCancelCallback:=IsCancelled;
      Target:=Editor.EditCatalogGenres(Action,Selected,Title,KeepIndex,
        function: Boolean begin Result:=Canceled; end);
      FChangesCommitted:=True;
      FOperationSuccess:=True;
    except
      on E:Exception do if not Canceled then Failure:=E.Message;
    end;
  finally SQLiteCancelCallback:=Saved; end;
end;

function EditSelectedGenres(Owner: TForm; const Collection: IBookCollection;
  Action: TCatalogGenreAction; const Selection: TBookGenres; out Target: string): Boolean;
const
  Titles: array[TCatalogGenreAction] of string =
    ('Создать жанр','Переименовать жанр','Объединить жанры','Убрать жанры у книг');
  Verbs: array[TCatalogGenreAction] of string =
    ('Создать','Сохранить','Объединить','Убрать у книг');
var
  Editor: ICatalogGenreEditor;
  Dialog: TForm;
  Worker: TGenreEditWorker;
  Names: TListBox;
  NameEdit: TEdit;
  function Px(Value: Integer): Integer;
  begin Result:=MulDiv(Value,Dialog.CurrentPPI,96); end;
  function LabelAt(Y,H: Integer; const Text: string): TLabel;
  begin
    Result:=TLabel.Create(Dialog);
    Result.Parent:=Dialog;
    Result.AutoSize:=False;
    Result.WordWrap:=True;
    Result.ShowAccelChar:=False;
    Result.SetBounds(Px(16),Px(Y),Px(478),Px(H));
    Result.Caption:=Text;
  end;
  function AddButton(X,Y,W,Answer: Integer; const Text: string): TButton;
  begin
    Result:=TButton.Create(Dialog);
    Result.Parent:=Dialog;
    Result.SetBounds(Px(X),Px(Y),Px(W),Px(30));
    Result.Caption:=Text;
    Result.ModalResult:=Answer;
  end;
begin
  Result:=False;
  Target:='';
  if not Supports(Collection,ICatalogGenreEditor,Editor) then Exit;
  if (Action<>cgCreateGenre) and (Length(Selection)=0) then Exit;
  Dialog:=TForm.CreateNew(Owner);
  try
    Dialog.Name:='CatalogGenreDialog';
    Dialog.BorderStyle:=bsDialog;
    Dialog.Position:=poOwnerFormCenter;
    Dialog.Font:=Owner.Font;
    Dialog.Caption:=Titles[Action];
    Dialog.ClientWidth:=Px(510);
    var Y:=16;
    Names:=nil;
    NameEdit:=nil;
    if Action in [cgCreateGenre,cgRenameGenre] then
    begin
      var Explanation: string;
      if Action=cgCreateGenre then Explanation:='Название нового жанра'
      else Explanation:='Новое название жанра в каталоге';
      LabelAt(Y,24,Explanation);
      NameEdit:=TEdit.Create(Dialog);
      NameEdit.Name:='GenreName';
      NameEdit.Parent:=Dialog;
      NameEdit.MaxLength:=512;
      NameEdit.SetBounds(Px(16),Px(Y+25),Px(478),Px(26));
      if Action=cgRenameGenre then NameEdit.Text:=Selection[0].GenreAlias;
      Inc(Y,64);
      if Action=cgCreateGenre then
        LabelAt(Y,54,'Жанр появится в разделе «Мои жанры» при редактировании книги. На вкладке «Жанры» он будет виден, когда в нём появятся книги.')
      else
        LabelAt(Y,54,'Название изменится во всей коллекции. Исходный код жанра и содержимое файлов сохранятся.');
    end
    else
    begin
      if Action=cgMergeGenres then LabelAt(Y,24,'Выберите жанр, который останется у всех этих книг')
      else LabelAt(Y,24,'Эти жанры будут сняты со всех книг коллекции');
      Names:=TListBox.Create(Dialog);
      Names.Name:='SelectedGenres';
      Names.Parent:=Dialog;
      Names.SetBounds(Px(16),Px(Y+26),Px(478),Px(125));
      Names.Items.BeginUpdate;
      try
        for var Genre in Selection do
        begin
          var S:=Genre.GenreAlias;
          if (Genre.FB2GenreCode<>'') and (Genre.FB2GenreCode<>S) and
             not Genre.FB2GenreCode.StartsWith('homelibre_') then S:=S+'  ·  '+Genre.FB2GenreCode;
          Names.Items.Add(S);
          if Names.Canvas.TextWidth(S)+Px(16)>Names.ScrollWidth then
            Names.ScrollWidth:=Names.Canvas.TextWidth(S)+Px(16);
        end;
      finally Names.Items.EndUpdate; end;
      Inc(Y,163);
      if Action=cgMergeGenres then
      begin
        Names.ItemIndex:=0;
        LabelAt(Y,62,'Изменятся все книги этих жанров, включая скрытые фильтрами. Остальные жанры и файлы книг останутся без изменений.');
      end
      else
      begin
        // For removal all rows are affected. A read-only report still
        // allows scrolling without implying that one row can be deselected.
        var Summary:=TMemo.Create(Dialog);
        Summary.Parent:=Dialog;
        Summary.BoundsRect:=Names.BoundsRect;
        Summary.ReadOnly:=True;
        Summary.WordWrap:=False;
        Summary.ScrollBars:=ssBoth;
        Summary.Lines.Assign(Names.Items);
        Names.Visible:=False;
        LabelAt(Y,62,'Книги и файлы останутся на месте. Если у книги больше нет жанров, она попадёт в «Неотсортированное». Изменения затронут и скрытые книги.');
      end;
    end;
    Inc(Y,70);
    Dialog.ClientHeight:=Px(Y+46);
    var Accept:=AddButton(236,Y,150,mrOk,Verbs[Action]);
    Accept.Name:='ConfirmGenreEdit';
    var Cancel:=AddButton(394,Y,100,mrCancel,'Отмена');
    Cancel.Cancel:=True;
    if Action in [cgMergeGenres,cgRemoveGenres] then Cancel.Default:=True
    else Accept.Default:=True;
    ApplyMHLControlTheme(Dialog);
    if Dialog.ShowModal<>mrOk then Exit;
    Worker:=TGenreEditWorker.Create(Collection.CollectionID);
    try
      Worker.Action:=Action;
      Worker.Selected:=Selection;
      if Assigned(NameEdit) then Worker.Title:=NameEdit.Text;
      if Assigned(Names) then Worker.KeepIndex:=Names.ItemIndex;
      var Progress:=TImportProgressForm.Create(Owner);
      try
        Progress.Caption:=Titles[Action];
        Progress.WorkerThread:=Worker;
        Progress.ShowModal;
        Worker.WaitFor;
      finally Progress.Free; end;
      if Worker.Failure<>'' then raise EInvalidOperation.Create(Worker.Failure);
      if not Worker.CommittedChanges then Exit;
      Target:=Worker.Target;
      Editor.RefreshGenreCache;
      Result:=True;
    finally Worker.Free; end;
  finally Dialog.Free; end;
end;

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
