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
  * $Id: frm_edit_book_info.pas 854 2010-10-08 13:43:19Z eg_ $
  *
  * History
  *
  ****************************************************************************** *)

unit frm_edit_book_info;

interface

uses
  Windows,
  Messages,
  Classes,
  Graphics,
  Controls,
  StdCtrls,
  ExtCtrls,
  ComCtrls,
  Grids,
  Forms,
  Dialogs,
  unit_Globals,
  unit_Interfaces,
  unit_Events,
  unit_ContextToolGuide;

type
  TSaveCatalogMetadata = procedure(const Original, Edited: TBookRecord;
    const Cycles: TBookSeries; CyclesChanged: Boolean) of object;

  TfrmEditBookInfo = class(TForm)
    edT: TEdit;
    btnADelete: TButton;
    btnAChange: TButton;
    btnAddAuthor: TButton;
    lblGenre: TEdit;
    btnGenres: TButton;
    edKeyWords: TEdit;
    cbLang: TComboBox;
    btnNextBook: TButton;
    btnPrevBook: TButton;
    pnButtons: TPanel;
    btnOk: TButton;
    btnCancel: TButton;
    Label1: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label7: TLabel;
    gbAuthors: TGroupBox;
    pcMetadata: TPageControl;
    tsBook, tsEdition, tsSeries, tsPublisherSeries: TTabSheet;
    lblAnnotation, lblPublisher, lblCity, lblPubYear, lblISBN, lblTranslators,
      lblCycles, lblPublisherSeries: TLabel;
    memAnnotation: TMemo;
    edPublisher, edCity, edPubYear, edISBN, edTranslators: TEdit;
    sgCycles, sgPublisherSeries: TStringGrid;
    btnOpenBook: TButton;
    lvAuthors: TListView;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnGenresClick(Sender: TObject);
    procedure btnAddAuthorClick(Sender: TObject);
    procedure btnAChangeClick(Sender: TObject);
    procedure btnADeleteClick(Sender: TObject);
    procedure edTChange(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure btnNextBookClick(Sender: TObject);
    procedure btnPrevBookClick(Sender: TObject);
    procedure btnOpenBookClick(Sender: TObject);
    procedure DrawAuthorGrid(Sender: TCustomListView; const ARect: TRect;
      Stage: TCustomDrawStage; var DefaultDraw: Boolean);
    procedure DrawSeriesGrid(Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState);
    procedure SeriesEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);

  private
    FCollection: IBookCollection;
    FToolGuide: TContextToolGuide;
    FSaveSourceFile: TButton;
    FOriginal, FBookRecord: TBookRecord;
    FCycles: TBookSeries;
    FChanged, FSavedChanges, FCyclesChanged, FPublisherSeriesChanged: Boolean;

    FOnHelp: TOnHelpEvent;
    FOnGetBook: TGetBookEvent;
    FOnReadBook: TBookEvent;
    FOnUpdateBook, FOnUpdateBookFile: TSaveCatalogMetadata;
    FOnSelectBook: TSelectBookEvent;

    procedure PrepareForm;
    procedure LoadSeries(Grid: TStringGrid; const Series: TBookSeries);
    function ReadSeries(Grid: TStringGrid; out Series: TBookSeries): Boolean;
    function ReadBookEdits(out Book: TBookRecord; out Cycles: TBookSeries): Boolean;
    function SaveData: Boolean;
    procedure SaveSourceMetadataClick(Sender: TObject);
    procedure DoNextBook(const MoveForward: Boolean);

  protected
    procedure DoCreate; override;

  public
    property Collection: IBookCollection read FCollection write FCollection;

    property OnReadBook: TBookEvent read FOnReadBook write FOnReadBook;
    property OnHelp: TOnHelpEvent read FOnHelp write FOnHelp;
    property OnGetBook: TGetBookEvent read FOnGetBook write FOnGetBook;
    property OnSelectBook: TSelectBookEvent read FOnSelectBook write FOnSelectBook;
    property OnUpdateBook: TSaveCatalogMetadata read FOnUpdateBook write FOnUpdateBook;
    property OnUpdateBookFile: TSaveCatalogMetadata read FOnUpdateBookFile write FOnUpdateBookFile;
    property SavedChanges: Boolean read FSavedChanges;
  end;

var
  frmEditBookInfo: TfrmEditBookInfo;

implementation

uses
  SysUtils, Winapi.CommCtrl,
  frm_genre_tree,
  frm_edit_author,
  unit_TreeUtils,
  unit_BookMetadataFile,
  unit_BookOutput,
  VirtualTrees,
  unit_Consts,
  unit_Localization;

resourcestring
   rstrProvideAtLeastOneAuthor = 'Укажите минимум одного автора!';
   rstrProvideBookTitle = 'Укажите название книги!';
   rstrInvalidEditionYear = 'Введите год издания от 1 до 9999 или оставьте поле пустым.';
   rstrInvalidSeriesNumber = 'Введите номер в серии от 1 до 5000 или оставьте ячейку пустой.';
   rstrRepeatedSeries = 'Укажите каждую серию один раз.';

function SameSeries(const Left, Right: TBookSeries): Boolean;
begin
  if Length(Left)<>Length(Right) then Exit(False);
  for var Index:=0 to High(Left) do
    if (Left[Index].SeriesTitle<>Right[Index].SeriesTitle) or
      (Left[Index].SeqNumber<>Right[Index].SeqNumber) then Exit(False);
  Result:=True;
end;

{$R *.dfm}

function EditorGridLineColor(Background, Foreground: TColor): TColor;
  function Blend(Back, Ink: Byte): Byte;
  begin
    Result:=(Back*7+Ink+4) div 8;
  end;
begin
  Background:=ColorToRGB(Background); Foreground:=ColorToRGB(Foreground);
  Result:=RGB(Blend(GetRValue(Background),GetRValue(Foreground)),
    Blend(GetGValue(Background),GetGValue(Foreground)),Blend(GetBValue(Background),GetBValue(Foreground)));
end;

procedure TfrmEditBookInfo.DrawAuthorGrid(Sender: TCustomListView; const ARect: TRect;
  Stage: TCustomDrawStage; var DefaultDraw: Boolean);
var List: TListView; Header: HWND; Bounds, Column, Row: TRect; RowHeight, Y, RightEdge: Integer;
begin
  if Stage<>cdPostPaint then Exit;
  List:=TListView(Sender);
  Header:=ListView_GetHeader(List.Handle);
  if (Header=0) or not GetWindowRect(Header,Bounds) then Exit;
  MapWindowPoints(0,List.Handle,Bounds,2);
  if (List.Items.Count>0) and ListView_GetItemRect(List.Handle,
    ListView_GetTopIndex(List.Handle),Row,LVIR_BOUNDS) then
    RowHeight:=Row.Bottom-Row.Top
  else RowHeight:=List.Canvas.TextHeight('Ag')+MulDiv(4,CurrentPPI,96);
  if RowHeight<=0 then Exit;
  List.Canvas.Pen.Color:=EditorGridLineColor(List.Color,List.Font.Color);
  RightEdge:=0;
  for var I:=0 to List.Columns.Count-1 do
    if Header_GetItemRect(Header,I,@Column) then
    begin
      MapWindowPoints(Header,List.Handle,Column,2);
      RightEdge:=Column.Right;
      List.Canvas.MoveTo(RightEdge-1,Bounds.Bottom);
      List.Canvas.LineTo(RightEdge-1,List.ClientHeight);
    end;
  Y:=Bounds.Bottom+RowHeight-1;
  while Y<List.ClientHeight do
  begin
    List.Canvas.MoveTo(0,Y);
    List.Canvas.LineTo(RightEdge,Y);
    Inc(Y,RowHeight);
  end;
end;

procedure TfrmEditBookInfo.DrawSeriesGrid(Sender: TObject; ACol, ARow: Integer;
  Rect: TRect; State: TGridDrawState);
var Grid: TStringGrid;
begin
  if gdFixed in State then Exit;
  Grid:=TStringGrid(Sender);
  Grid.Canvas.Pen.Color:=EditorGridLineColor(Grid.Color,Grid.Font.Color);
  Grid.Canvas.MoveTo(Rect.Left,Rect.Bottom-1);
  Grid.Canvas.LineTo(Rect.Right-1,Rect.Bottom-1);
  Grid.Canvas.LineTo(Rect.Right-1,Rect.Top-1);
end;

procedure TfrmEditBookInfo.DoCreate;
begin
  inherited;
  lvAuthors.OnAdvancedCustomDraw:=DrawAuthorGrid;
  for var Grid in TArray<TStringGrid>.Create(sgCycles,sgPublisherSeries) do
  begin
    Grid.OnDrawCell:=DrawSeriesGrid;
    Grid.Cells[0,0]:='Название серии';
    Grid.Cells[1,0]:='Номер';
    Grid.ColWidths[0]:=MulDiv(490,CurrentPPI,96);
    Grid.ColWidths[1]:=MulDiv(72,CurrentPPI,96);
  end;
  Localize(Self);
  FToolGuide:=TContextToolGuide.CreateForTool(Self,pnButtons,'catalog-book-edit','Как изменить сведения о книге',
    'Название и авторов можно править вверху. На вкладке «Книга» указаны жанры и язык, на вкладке «Издание» — издательство, год и ISBN.',
    'Номер тома укажите рядом с названием на вкладке «Серии» или «Издательские серии». Чтобы убрать книгу из серии, очистите название серии в нужной строке.'+
    sLineBreak+sLineBreak+'«Сохранить» обновляет карточку. Если доступна кнопка «Сохранить в файл», она обновит карточку и исходный FB2 или EPUB, в том числе внутри ZIP или 7z. '+
    'Кнопки со стрелками сохраняют карточку и переходят к соседней книге.',
    117,'catalog-book-edit');
  FToolGuide.HelpButton.Anchors:=[akLeft,akTop];
  FToolGuide.HelpButton.SetBounds(btnNextBook.Left+btnNextBook.Width+MulDiv(10,CurrentPPI,96),
    btnNextBook.Top,MulDiv(28,CurrentPPI,96),btnNextBook.Height);
  FSaveSourceFile := TButton.Create(Self);
  FSaveSourceFile.Name := 'SaveBookMetadataSourceFile';
  FSaveSourceFile.Parent := pnButtons;
  FSaveSourceFile.Caption := 'Сохранить в файл';
  FSaveSourceFile.Hint := 'Записать правки в исходную книгу и обновить каталог.';
  FSaveSourceFile.ShowHint := True;
  FSaveSourceFile.Visible := False;
  FSaveSourceFile.SetBounds(FToolGuide.HelpButton.Left+FToolGuide.HelpButton.Width+MulDiv(12,CurrentPPI,96),
    btnNextBook.Top,MulDiv(158,CurrentPPI,96),btnNextBook.Height);
  FSaveSourceFile.OnClick := SaveSourceMetadataClick;
end;

procedure TfrmEditBookInfo.FormShow(Sender: TObject);
begin
  Assert(Assigned(FCollection));
  FillGenresTree(frmGenreTree.tvGenresTree, FCollection.GetGenreIterator(gmAll));
  PrepareForm;
  FToolGuide.FirstUse;
end;

procedure TfrmEditBookInfo.PrepareForm;
var
  Author: TAuthorData;
  Family: TListItem;
begin
  Assert(Assigned(FOnGetBook));
  FOnGetBook(FBookRecord);
  FOriginal:=FBookRecord;
  FSaveSourceFile.Visible := Assigned(FOnUpdateBookFile) and
    (SupportsLooseBookMetadataEdit(FOriginal) or SupportsArchivedBookMetadataEdit(FOriginal));

  lvAuthors.Items.Clear;
  for Author in FBookRecord.Authors do
  begin
    Family := lvAuthors.Items.Add;
    Family.Caption := Author.LastName;
    Family.SubItems.Add(Author.FirstName);
    Family.SubItems.Add(Author.MiddleName);
  end;

  frmGenreTree.SelectGenres(FBookRecord.Genres);
  lblGenre.Text := TGenresHelper.GetList(FBookRecord.Genres);

  edT.Text := FBookRecord.Title;
  edKeyWords.Text := FBookRecord.KeyWords;
  cbLang.Text := FBookRecord.Lang;
  edPublisher.Text:=FBookRecord.Publisher;
  edCity.Text:=FBookRecord.City;
  edISBN.Text:=FBookRecord.ISBN;
  edTranslators.Text:=FBookRecord.Translators;
  edPubYear.Clear;
  if FBookRecord.PubYear<>0 then edPubYear.Text:=IntToStr(FBookRecord.PubYear);
  memAnnotation.Text:=FBookRecord.Annotation;
  memAnnotation.Modified:=False;
  FCycles:=FCollection.GetBookSeries(FBookRecord.BookKey);
  LoadSeries(sgCycles,FCycles);
  LoadSeries(sgPublisherSeries,FBookRecord.PublisherSeries);
  FChanged:=False; FCyclesChanged:=False; FPublisherSeriesChanged:=False;
end;

procedure TfrmEditBookInfo.LoadSeries(Grid: TStringGrid; const Series: TBookSeries);
begin
  Grid.RowCount:=Length(Series)+2;
  for var I:=1 to Grid.RowCount-1 do
  begin
    Grid.Cells[0,I]:='';
    Grid.Cells[1,I]:='';
    if I>Length(Series) then Break;
    Grid.Cells[0,I]:=Series[I-1].SeriesTitle;
    if Series[I-1].SeqNumber<>0 then Grid.Cells[1,I]:=IntToStr(Series[I-1].SeqNumber);
  end;
end;

procedure TfrmEditBookInfo.SeriesEditText(Sender: TObject; ACol, ARow: Integer; const Value: string);
var Grid: TStringGrid;
begin
  FChanged:=True;
  Grid:=TStringGrid(Sender);
  if Grid=sgCycles then FCyclesChanged:=True else FPublisherSeriesChanged:=True;
  if (ACol=0) and (ARow=Grid.RowCount-1) and (Trim(Value)<>'') then
    Grid.RowCount:=Grid.RowCount+1;
end;

function TfrmEditBookInfo.ReadSeries(Grid: TStringGrid; out Series: TBookSeries): Boolean;
var Title, Text, Error: string; Number: Integer;
begin
  Series:=nil;
  for var Row:=1 to Grid.RowCount-1 do
  begin
    Title:=Trim(Grid.Cells[0,Row]);
    if Title='' then Continue;
    Text:=Trim(Grid.Cells[1,Row]); Number:=0; Error:='';
    if (Text<>'') and (not TryStrToInt(Text,Number) or (Number<0) or (Number>5000)) then
      Error:=rstrInvalidSeriesNumber
    else
      for var Item in Series do
        if SameText(Item.SeriesTitle,Title) then begin Error:=rstrRepeatedSeries; Break; end;
    if Error<>'' then
    begin
      pcMetadata.ActivePage:=TTabSheet(Grid.Parent);
      Grid.Row:=Row; Grid.SetFocus;
      MessageDlg(Error,mtError,[mbOk],0);
      Exit(False);
    end;
    TSeriesHelper.Add(Series,NO_SERIES_ID,Title,Number,Length(Series)=0);
  end;
  Result:=True;
end;

procedure TfrmEditBookInfo.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Dummy: boolean;
begin
  if Key = VK_F1 then
  begin
    Assert(Assigned(FOnHelp));
    FOnHelp(0, 0, Dummy)
  end;
end;

procedure TfrmEditBookInfo.btnGenresClick(Sender: TObject);
begin
  FillGenresTree(frmGenreTree.tvGenresTree, FCollection.GetGenreIterator(gmAll));
  if frmGenreTree.EditBookGenres(FBookRecord) then
  begin
    lblGenre.Text := TGenresHelper.GetList(FBookRecord.Genres);
    FChanged := True;
  end;
end;

procedure TfrmEditBookInfo.btnAddAuthorClick(Sender: TObject);
var
  Family: TListItem;
  frmEditAuthor: TfrmEditAuthorData;
begin
  frmEditAuthor := TfrmEditAuthorData.Create(Self);
  try
    if frmEditAuthor.ShowModal = mrOk then
    begin
      Family := lvAuthors.Items.Add;
      Family.Caption := frmEditAuthor.LastName;
      Family.SubItems.Add(frmEditAuthor.FirstName);
      Family.SubItems.Add(frmEditAuthor.MidName);

      FChanged := True;
    end;
  finally
    frmEditAuthor.Free;
  end;
end;

procedure TfrmEditBookInfo.btnAChangeClick(Sender: TObject);
var
  Family: TListItem;
  frmEditAuthor: TfrmEditAuthorData;
begin
  Family := lvAuthors.Selected;
  if not Assigned(Family) then
    Exit;

  frmEditAuthor := TfrmEditAuthorData.Create(Self);
  try
    frmEditAuthor.LastName := Family.Caption;
    frmEditAuthor.FirstName := Family.SubItems[0];
    frmEditAuthor.MidName := Family.SubItems[1];

    if frmEditAuthor.ShowModal = mrOk then
    begin
      Family.Caption := frmEditAuthor.LastName;
      Family.SubItems[0] := frmEditAuthor.FirstName;
      Family.SubItems[1] := frmEditAuthor.MidName;

      FChanged := True;
    end;
  finally
    frmEditAuthor.Free;
  end;
end;

procedure TfrmEditBookInfo.btnADeleteClick(Sender: TObject);
begin
  if Assigned(lvAuthors.Selected) then
  begin
    lvAuthors.DeleteSelected;
    FChanged:=True;
  end;
end;

procedure TfrmEditBookInfo.edTChange(Sender: TObject);
begin
  FChanged := True;
end;

procedure TfrmEditBookInfo.btnSaveClick(Sender: TObject);
begin
  if SaveData then
    ModalResult := mrOk;
end;

procedure TfrmEditBookInfo.btnNextBookClick(Sender: TObject);
begin
  DoNextBook(True);
end;

procedure TfrmEditBookInfo.btnOpenBookClick(Sender: TObject);
begin
  Assert(Assigned(FOnReadBook));
  FOnReadBook(FBookRecord);
end;

procedure TfrmEditBookInfo.btnPrevBookClick(Sender: TObject);
begin
  DoNextBook(False);
end;

function TfrmEditBookInfo.ReadBookEdits(out Book: TBookRecord; out Cycles: TBookSeries): Boolean;
var
  I, Year: Integer;
  PublisherSeries: TBookSeries;
begin

  Result := False;

  if lvAuthors.Items.Count = 0 then
  begin
    MessageDlg(rstrProvideAtLeastOneAuthor, mtError, [mbOk], 0);
    Exit;
  end;

  if edT.Text = '' then
  begin
    MessageDlg(rstrProvideBookTitle, mtError, [mbOk], 0);
    Exit;
  end;
  Year:=FOriginal.PubYear;
  var YearText:=Trim(edPubYear.Text);
  if YearText='' then Year:=0
  else if (YearText<>IntToStr(Year)) and
    (not TryStrToInt(YearText,Year) or (Year<1) or (Year>9999)) then
  begin
    pcMetadata.ActivePage:=tsEdition; edPubYear.SetFocus;
    MessageDlg(rstrInvalidEditionYear,mtError,[mbOk],0);
    Exit;
  end;
  Cycles:=FCycles; PublisherSeries:=FOriginal.PublisherSeries;
  if FCyclesChanged and not ReadSeries(sgCycles,Cycles) then Exit;
  if FPublisherSeriesChanged and not ReadSeries(sgPublisherSeries,PublisherSeries) then Exit;

  Book := FBookRecord;
  Book.Title := edT.Text;
  Book.ClearAuthors;
  for I := 0 to lvAuthors.Items.Count - 1 do
    TAuthorsHelper.Add(Book.Authors,lvAuthors.Items[I].Caption,lvAuthors.Items[I].SubItems[0],lvAuthors.Items[I].SubItems[1]);
  Book.KeyWords := edKeyWords.Text;
  Book.Lang := cbLang.Text;
  Book.Publisher := edPublisher.Text;
  Book.City := edCity.Text;
  Book.ISBN := edISBN.Text;
  Book.Translators := edTranslators.Text;
  Book.PubYear := Year;
  if memAnnotation.Modified then Book.Annotation := Trim(memAnnotation.Text);
  Book.PublisherSeriesKnown := not SameSeries(PublisherSeries,FOriginal.PublisherSeries);
  Book.PublisherSeries := PublisherSeries;
  Result := True;
end;

function TfrmEditBookInfo.SaveData: Boolean;
var Book: TBookRecord; Cycles: TBookSeries;
begin
  if not FChanged then Exit(True);
  if not ReadBookEdits(Book,Cycles) then Exit(False);
  Result := False;
  try
    FOnUpdateBook(FOriginal,Book,Cycles,not SameSeries(Cycles,FCycles));
  except
    on E: Exception do
    begin
      MessageDlg('Не удалось сохранить сведения о книге.'+sLineBreak+E.Message,mtError,[mbOk],0);
      Exit;
    end;
  end;
  FBookRecord := Book;
  FSavedChanges:=True;
  FChanged := False;

  Result := True;
end;

procedure TfrmEditBookInfo.SaveSourceMetadataClick(Sender: TObject);
var
  Book: TBookRecord;
  Cycles: TBookSeries;
  SavedCursor: TCursor;
begin
  if not Assigned(FOnUpdateBookFile) or not ReadBookEdits(Book,Cycles) then Exit;
  SavedCursor:=Screen.Cursor;
  Screen.Cursor:=crHourGlass;
  try
    try
      FOnUpdateBookFile(FOriginal,Book,Cycles,not SameSeries(Cycles,FCycles));
    except
      on E: Exception do
      begin
        MessageDlg('Не удалось сохранить сведения в исходный файл.'+sLineBreak+
          BookSaveErrorMessage(E),mtError,[mbOk],0);
        Exit;
      end;
    end;
  finally Screen.Cursor:=SavedCursor; end;
  FSavedChanges:=True;
  FChanged:=False;
  ModalResult:=mrOk;
end;

procedure TfrmEditBookInfo.DoNextBook(const MoveForward: Boolean);
begin
  Assert(Assigned(FOnUpdateBook) and Assigned(FOnSelectBook));

  if SaveData then
  begin
    FOnSelectBook(MoveForward);

    PrepareForm;
  end;
end;

end.
