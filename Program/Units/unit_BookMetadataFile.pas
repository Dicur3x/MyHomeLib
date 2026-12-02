unit unit_BookMetadataFile;

interface

uses System.Classes, unit_Globals;

function SupportsBookMetadataCopy(const Book: TBookRecord): Boolean;
procedure SaveBookMetadataCopy(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const FileName: string; Overwrite: Boolean);

implementation

uses
  System.SysUtils, System.Variants, Winapi.ActiveX, Winapi.MSXML, System.Win.ComObj,
  unit_BookOutput, unit_Consts, unit_Settings, dm_user;

const
  FB2Namespace = 'http://www.gribuser.ru/xml/fictionbook/2.0';
  DescriptionOrder: array[0..5] of string = ('title-info', 'src-title-info',
    'document-info', 'publish-info', 'custom-info', 'output');
  TitleOrder: array[0..10] of string = ('genre', 'author', 'book-title', 'annotation',
    'keywords', 'date', 'coverpage', 'lang', 'src-lang', 'translator', 'sequence');
  PersonOrder: array[0..6] of string = ('first-name', 'middle-name', 'last-name',
    'nickname', 'home-page', 'email', 'id');
  EditionOrder: array[0..5] of string = ('book-name', 'publisher', 'city', 'year', 'isbn', 'sequence');

function SupportsBookMetadataCopy(const Book: TBookRecord): Boolean;
begin
  Result := SameText(Book.FileExt, '.fb2');
end;

function LoadMetadataDocument(Source: TStream): IXMLDOMDocument3;
var Input: OleVariant;
begin
  Result := CreateOleObject('Msxml2.DOMDocument.6.0') as IXMLDOMDocument3;
  Result.async := False;
  Result.validateOnParse := False;
  Result.resolveExternals := False;
  Result.preserveWhiteSpace := True;
  Result.setProperty('ProhibitDTD', True);
  Source.Position := 0;
  Input := TStreamAdapter.Create(Source, soReference) as IStream;
  try
    if not Result.load(Input) then
      raise EReadError.Create('Не удалось прочитать разметку книги. ' + Trim(Result.parseError.reason));
  finally Input := Unassigned; end;
end;

function IsChild(const Node, Parent: IXMLDOMNode; const Name: string): Boolean;
begin
  Result := (Node.nodeType = NODE_ELEMENT) and (VarToStr(Node.namespaceURI) = VarToStr(Parent.namespaceURI)) and
    (Node.baseName = Name);
end;

function FindChild(const Parent: IXMLDOMNode; const Name: string): IXMLDOMNode;
begin
  Result := Parent.firstChild;
  while Assigned(Result) and not IsChild(Result, Parent, Name) do
    Result := Result.nextSibling;
end;

function AddChild(const Parent: IXMLDOMNode; const Name: string;
  const Order: array of string): IXMLDOMNode;
var
  QualifiedName, Prefix: string;
  Sibling: IXMLDOMNode;
  Reference: OleVariant;
  NameIndex: Integer;
begin
  Prefix := VarToStr(Parent.prefix);
  QualifiedName := Name;
  if Prefix <> '' then QualifiedName := Prefix + ':' + Name;
  Result := Parent.ownerDocument.createNode(NODE_ELEMENT, QualifiedName, VarToStr(Parent.namespaceURI));
  NameIndex := 0;
  while (NameIndex <= High(Order)) and (Order[NameIndex] <> Name) do Inc(NameIndex);
  Sibling := Parent.firstChild;
  while Assigned(Sibling) do
  begin
    for var I := NameIndex + 1 to High(Order) do
      if IsChild(Sibling, Parent, Order[I]) then
      begin
        Reference := Sibling as IDispatch;
        Parent.insertBefore(Result, Reference);
        Exit;
      end;
    Sibling := Sibling.nextSibling;
  end;
  Parent.appendChild(Result);
end;

function EnsureChild(const Parent: IXMLDOMNode; const Name: string;
  const Order: array of string): IXMLDOMNode;
begin
  Result := FindChild(Parent, Name);
  if not Assigned(Result) then Result := AddChild(Parent, Name, Order);
end;

procedure SetChildText(const Parent: IXMLDOMNode; const Name, Value: string;
  const Order: array of string);
var Node: IXMLDOMNode;
begin
  Node := FindChild(Parent, Name);
  if Value = '' then
  begin
    if Assigned(Node) then Parent.removeChild(Node);
    Exit;
  end;
  if not Assigned(Node) then Node := AddChild(Parent, Name, Order);
  Node.text := Value;
end;

procedure RemoveChildren(const Parent: IXMLDOMNode; const Name: string);
var Node, Next: IXMLDOMNode;
begin
  Node := Parent.firstChild;
  while Assigned(Node) do
  begin
    Next := Node.nextSibling;
    if IsChild(Node,Parent,Name) then Parent.removeChild(Node);
    Node := Next;
  end;
end;

function SameAuthors(const A, B: TBookAuthors): Boolean;
begin
  if Length(A) <> Length(B) then Exit(False);
  for var I := 0 to High(A) do
    if (A[I].FirstName <> B[I].FirstName) or (A[I].MiddleName <> B[I].MiddleName) or
      (A[I].LastName <> B[I].LastName) then Exit(False);
  Result := True;
end;

function SameSeries(const A, B: TBookSeries): Boolean;
begin
  if Length(A) <> Length(B) then Exit(False);
  for var I := 0 to High(A) do
    if (A[I].SeriesTitle <> B[I].SeriesTitle) or (A[I].SeqNumber <> B[I].SeqNumber) then Exit(False);
  Result := True;
end;

procedure UpdateFb2Authors(const Title: IXMLDOMNode; const Authors: TBookAuthors);
var Node, Next: IXMLDOMNode; Index: Integer;
begin
  Index := 0;
  Node := Title.firstChild;
  while Assigned(Node) do
  begin
    Next := Node.nextSibling;
    if IsChild(Node, Title, 'author') then
    begin
      if Index >= Length(Authors) then Title.removeChild(Node)
      else
      begin
        SetChildText(Node,'first-name',Authors[Index].FirstName,PersonOrder);
        SetChildText(Node,'middle-name',Authors[Index].MiddleName,PersonOrder);
        SetChildText(Node,'last-name',Authors[Index].LastName,PersonOrder);
        Inc(Index);
      end;
    end;
    Node := Next;
  end;
  for var I := Index to High(Authors) do
  begin
    Node := AddChild(Title,'author',TitleOrder);
    SetChildText(Node,'first-name',Authors[I].FirstName,PersonOrder);
    SetChildText(Node,'middle-name',Authors[I].MiddleName,PersonOrder);
    SetChildText(Node,'last-name',Authors[I].LastName,PersonOrder);
  end;
end;

procedure UpdateFb2Series(const Parent: IXMLDOMNode; const Series: TBookSeries;
  const Order: array of string);
var Node: IXMLDOMElement;
begin
  RemoveChildren(Parent,'sequence');
  for var Item in Series do
  begin
    Node := AddChild(Parent,'sequence',Order) as IXMLDOMElement;
    Node.setAttribute('name',Item.SeriesTitle);
    if Item.SeqNumber > 0 then Node.setAttribute('number',IntToStr(Item.SeqNumber));
  end;
end;

function SameGenres(const A, B: TBookGenres): Boolean;
begin
  if Length(A) <> Length(B) then Exit(False);
  for var I := 0 to High(A) do
    if (A[I].GenreCode <> B[I].GenreCode) or (A[I].GenreAlias <> B[I].GenreAlias) then Exit(False);
  Result := True;
end;

procedure UpdateFb2Genres(const Description, Title: IXMLDOMNode; const Genres: TBookGenres);
var
  Definitions, Codes: TStringList;
  Node, Next: IXMLDOMNode;
  Separator, Space: Integer;
  HasStandardGenre: Boolean;
begin
  Definitions := TStringList.Create;
  Codes := TStringList.Create;
  try
    Codes.Sorted := True;
    Codes.Duplicates := dupIgnore;
    var GenreFile := Settings.SystemFileName[sfGenresFB2];
    if FileExists(GenreFile) then Definitions.LoadFromFile(GenreFile);
    for var Line in Definitions do
    begin
      Separator := Pos(';', Line);
      Space := Pos(' ', Line);
      if (Space > 0) and (Separator > Space) and Line.StartsWith('0.') then
        Codes.Add(Trim(Copy(Line,Space + 1,Separator - Space - 1)));
    end;
    RemoveChildren(Title,'genre');
    Node := Description.firstChild;
    while Assigned(Node) do
    begin
      Next := Node.nextSibling;
      if IsChild(Node,Description,'custom-info') and
        (VarToStr((Node as IXMLDOMElement).getAttribute('info-type'))=FB2_CUSTOM_GENRE_INFO_TYPE) then
        Description.removeChild(Node);
      Node := Next;
    end;
    HasStandardGenre := False;
    for var Genre in Genres do
      if (Genre.Origin=goCatalog) and (Codes.IndexOf(Genre.FB2GenreCode)>=0) then
      begin
        Node := AddChild(Title,'genre',TitleOrder);
        Node.text := Genre.FB2GenreCode;
        HasStandardGenre := True;
      end
      else if Genre.GenreAlias<>'' then
      begin
        Node := AddChild(Description,'custom-info',DescriptionOrder);
        (Node as IXMLDOMElement).setAttribute('info-type',FB2_CUSTOM_GENRE_INFO_TYPE);
        Node.text := Genre.GenreAlias;
      end;
    if not HasStandardGenre then
    begin
      Node := AddChild(Title,'genre',TitleOrder);
      Node.text := 'unrecognised';
    end;
  finally Codes.Free; Definitions.Free; end;
end;

procedure EditFb2Metadata(const XML: IXMLDOMDocument3; const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries);
var
  Root, Description, Title, Edition, Annotation, Person, Paragraph: IXMLDOMNode;
  Lines: TStringList;
  Year: string;
  PublisherSeriesChanged: Boolean;
begin
  Root := XML.documentElement;
  if not Assigned(Root) or (Root.baseName <> 'FictionBook') or
    not (VarToStr(Root.namespaceURI).IsEmpty or (VarToStr(Root.namespaceURI) = FB2Namespace)) then
    raise EReadError.Create('В файле отсутствует документ FictionBook.');
  Description := FindChild(Root,'description');
  if not Assigned(Description) then raise EReadError.Create('В FB2 отсутствует раздел описания.');
  Title := EnsureChild(Description,'title-info',DescriptionOrder);
  if Original.Title <> Edited.Title then SetChildText(Title,'book-title',Edited.Title,TitleOrder);
  if not SameAuthors(Original.Authors,Edited.Authors) then UpdateFb2Authors(Title,Edited.Authors);
  if not SameGenres(Original.Genres,Edited.Genres) then UpdateFb2Genres(Description,Title,Edited.Genres);
  if Original.Lang <> Edited.Lang then
    if Edited.Lang = '' then SetChildText(Title,'lang','und',TitleOrder)
    else SetChildText(Title,'lang',Edited.Lang,TitleOrder);
  if Original.KeyWords <> Edited.KeyWords then SetChildText(Title,'keywords',Edited.KeyWords,TitleOrder);
  if Original.Annotation <> Edited.Annotation then
  begin
    RemoveChildren(Title,'annotation');
    if Edited.Annotation <> '' then
    begin
      Annotation := AddChild(Title,'annotation',TitleOrder);
      Lines := TStringList.Create;
      try
        Lines.Text := Edited.Annotation;
        for var Line in Lines do
        begin
          Paragraph := AddChild(Annotation,'p',[]);
          Paragraph.text := Line;
        end;
      finally Lines.Free; end;
    end;
  end;
  if Original.Translators <> Edited.Translators then
  begin
    RemoveChildren(Title,'translator');
    for var Name in Edited.Translators.Split([';'], TStringSplitOptions.ExcludeEmpty) do
      if Trim(Name) <> '' then
      begin
        Person := AddChild(Title,'translator',TitleOrder);
        SetChildText(Person,'nickname',Trim(Name),PersonOrder);
      end;
  end;
  if not SameSeries(OldSeries,NewSeries) then UpdateFb2Series(Title,NewSeries,TitleOrder);
  PublisherSeriesChanged := not SameSeries(Original.PublisherSeries,Edited.PublisherSeries);
  if (Original.Publisher <> Edited.Publisher) or (Original.City <> Edited.City) or
    (Original.ISBN <> Edited.ISBN) or (Original.PubYear <> Edited.PubYear) or PublisherSeriesChanged then
  begin
    Edition := EnsureChild(Description,'publish-info',DescriptionOrder);
    if Original.Publisher <> Edited.Publisher then SetChildText(Edition,'publisher',Edited.Publisher,EditionOrder);
    if Original.City <> Edited.City then SetChildText(Edition,'city',Edited.City,EditionOrder);
    if Original.ISBN <> Edited.ISBN then SetChildText(Edition,'isbn',Edited.ISBN,EditionOrder);
    if Original.PubYear <> Edited.PubYear then
    begin
      Year := '';
      if Edited.PubYear > 0 then Year := IntToStr(Edited.PubYear);
      SetChildText(Edition,'year',Year,EditionOrder);
    end;
    if PublisherSeriesChanged then UpdateFb2Series(Edition,Edited.PublisherSeries,EditionOrder);
  end;
end;

procedure SaveBookMetadataCopy(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const FileName: string; Overwrite: Boolean);
var
  Source, Output: TStream;
  Stage, SourceName: string;
  Destination: OleVariant;
  XML: IXMLDOMDocument3;
begin
  if not SupportsBookMetadataCopy(Original) or not SameText(ExtractFileExt(FileName),'.fb2') then
    raise EInOutError.Create('Выберите имя копии с расширением .fb2.');
  SourceName := Original.GetBookFileName;
  if SameBookOutputFile(FileName,SourceName) then
    raise EInOutError.Create('Выберите другое имя для копии книги.');
  Source := Original.GetBookStream(True,False);
  if not Assigned(Source) then raise EReadError.Create('Исходный файл книги недоступен.');
  try
    XML := LoadMetadataDocument(Source);
    EditFb2Metadata(XML,Original,Edited,OldSeries,NewSeries);
  finally Source.Free; end;
  Stage := CreateBookOutputStage(FileName);
  try
    Output := TFileStream.Create(Stage,fmOpenReadWrite or fmShareExclusive);
    try
      Destination := TStreamAdapter.Create(Output,soReference) as IStream;
      try XML.save(Destination); finally Destination := Unassigned; end;
    finally Output.Free; end;
    PublishBookOutput(Stage,FileName,Overwrite,SourceName);
  finally DeleteBookOutputStage(Stage); end;
end;

end.
