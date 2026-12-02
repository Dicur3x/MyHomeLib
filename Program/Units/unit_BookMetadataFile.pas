unit unit_BookMetadataFile;

interface

uses System.Classes, System.SysUtils, unit_Globals, unit_WorkerThread;

type
  TCommitBookMetadata = reference to procedure(NewSize: Int64);

  TArchivedMetadataEditWorker = class(TWorker)
  private
    FOriginal, FEdited: TBookRecord;
    FOldSeries, FNewSeries: TBookSeries;
    FCommit: TCommitBookMetadata;
    FSaved: Boolean;
  protected
    procedure WorkFunction; override;
  public
    constructor Create(const Original, Edited: TBookRecord;
      const OldSeries, NewSeries: TBookSeries; const Commit: TCommitBookMetadata);
    property Saved: Boolean read FSaved;
  end;

function SupportsBookMetadataCopy(const Book: TBookRecord): Boolean;
function SupportsLooseBookMetadataEdit(const Book: TBookRecord): Boolean;
function SupportsArchivedBookMetadataEdit(const Book: TBookRecord): Boolean;
procedure WriteBookMetadataPayload(Source, Output: TStream; const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries);
procedure SaveBookMetadataCopy(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const FileName: string; Overwrite: Boolean);

procedure SaveLooseBookMetadataInPlace(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const Commit: TCommitBookMetadata);
procedure SaveArchivedBookMetadataInPlace(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const Commit: TCommitBookMetadata;
  const IsCanceled: TFunc<Boolean> = nil);

implementation

uses
  System.Variants, System.Zip, System.JSON, System.DateUtils, Vcl.ComCtrls,
  Winapi.Windows, Winapi.ActiveX, Winapi.MSXML, System.Win.ComObj, System.IOUtils, System.Hash,
  unit_MHLArchiveHelpers, unit_MHLExternalTools, unit_FormatComponents, unit_Diagnostics,
  unit_ZipMemberDeletion, unit_MHLArchiveBusy,
  unit_BookOutput, unit_Consts, unit_Settings, dm_user, unit_PackageBookMetadata;

const
  FB2Namespace = 'http://www.gribuser.ru/xml/fictionbook/2.0';
  OpfNamespace = 'http://www.idpf.org/2007/opf';
  DublinCore = 'http://purl.org/dc/elements/1.1/';
  EpubMimetype = 'application/epub+zip';
  DescriptionOrder: array[0..5] of string = ('title-info', 'src-title-info',
    'document-info', 'publish-info', 'custom-info', 'output');
  TitleOrder: array[0..10] of string = ('genre', 'author', 'book-title', 'annotation',
    'keywords', 'date', 'coverpage', 'lang', 'src-lang', 'translator', 'sequence');
  PersonOrder: array[0..6] of string = ('first-name', 'middle-name', 'last-name',
    'nickname', 'home-page', 'email', 'id');
  EditionOrder: array[0..5] of string = ('book-name', 'publisher', 'city', 'year', 'isbn', 'sequence');

function SupportsBookMetadataCopy(const Book: TBookRecord): Boolean;
begin
  Result := SameText(Book.FileExt, '.fb2') or SameText(Book.FileExt, '.epub');
end;

function SupportsLooseBookMetadataEdit(const Book: TBookRecord): Boolean;
begin
  Result := SupportsBookMetadataCopy(Book) and (Book.FileName<>'') and
    (Book.GetBookFormat in [bfFb2,bfRaw]) and FileExists(Book.GetBookFileName);
end;

function SupportsArchivedBookMetadataEdit(const Book: TBookRecord): Boolean;
begin
  if not SupportsBookMetadataCopy(Book) or (Book.FileName='') or
    not (Book.GetBookFormat in [bfFb2Archive,bfRawArchive]) then Exit(False);
  var Target:=Book.GetBookFileName;
  Result:=(SameText(ExtractFileExt(Target),'.zip') or SameText(ExtractFileExt(Target),'.7z')) and
    FileExists(Target);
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

procedure StoreDocument(const XML: IXMLDOMDocument3; Output: TStream);
var Destination: OleVariant;
begin
  Destination := TStreamAdapter.Create(Output,soReference) as IStream;
  try XML.save(Destination); finally Destination := Unassigned; end;
end;

function FindEpubEntry(Archive: TZipFile; const Name: string): Integer;
begin
  Result := -1;
  for var I := 0 to Archive.FileCount - 1 do
    if Archive.FileName[I] = Name then
    begin
      if Result >= 0 then raise EReadError.Create('В EPUB несколько файлов с одним именем: '+Name);
      Result := I;
    end;
end;

function ReadZipDocument(Archive: TZipFile; Index: Integer): IXMLDOMDocument3;
var Data: TBytes; Source: TBytesStream;
begin
  Archive.Read(Index, Data);
  Source := TBytesStream.Create(Data);
  try Result := LoadMetadataDocument(Source); finally Source.Free; end;
end;

function EpubPackageEntry(Archive: TZipFile): Integer;
var Index: Integer; Container: IXMLDOMDocument3; Entries: IXMLDOMNodeList; Name: string;
begin
  Index := FindEpubEntry(Archive,'META-INF/container.xml');
  if Index < 0 then raise EReadError.Create('В EPUB отсутствует описание контейнера.');
  if (FindEpubEntry(Archive,'META-INF/signatures.xml')>=0) then
    raise EReadError.Create('В EPUB есть цифровая подпись. Любая правка описания нарушит подпись.');
  Container := ReadZipDocument(Archive,Index);
  Entries := Container.selectNodes('/*[local-name()="container"]/*[local-name()="rootfiles"]/*[local-name()="rootfile"]');
  if Entries.length <> 1 then raise EReadError.Create('В EPUB нужен один однозначно заданный файл описания.');
  Name := VarToStr((Entries.item[0] as IXMLDOMElement).getAttribute('full-path'));
  Result := FindEpubEntry(Archive,Name);
  if (Name='') or (Result<0) then raise EReadError.Create('Файл описания EPUB не найден.');
end;

function IsDublin(const Node: IXMLDOMNode; const Name: string): Boolean;
begin
  Result := (Node.nodeType=NODE_ELEMENT) and (VarToStr(Node.namespaceURI)=DublinCore) and (Node.baseName=Name);
end;

function NewDublin(const Parent: IXMLDOMNode; const Name, Value: string): IXMLDOMNode;
begin
  Result := Parent.ownerDocument.createNode(NODE_ELEMENT,'dc:'+Name,DublinCore);
  Result.text := Value;
  Parent.appendChild(Result);
end;

procedure SetEpubValue(const Parent: IXMLDOMNode; const Name, Value: string);
var Node: IXMLDOMNode;
begin
  Node := Parent.firstChild;
  while Assigned(Node) and not IsDublin(Node,Name) do Node := Node.nextSibling;
  if not Assigned(Node) then
  begin
    if Value<>'' then NewDublin(Parent,Name,Value);
  end
  else if (Value='') and (VarToStr((Node as IXMLDOMElement).getAttribute('id'))='') then
    Parent.removeChild(Node)
  else Node.text := Value;
end;

function OpfAttribute(const Element: IXMLDOMNode; const Name: string): string;
var Attr: IXMLDOMNode;
begin
  Attr := Element.attributes.getQualifiedItem(Name,OpfNamespace);
  if Assigned(Attr) then Result := Attr.text
  else Result := VarToStr((Element as IXMLDOMElement).getAttribute(Name));
end;

function EpubMeta(const Metadata: IXMLDOMNode; const PropertyName, Refines: string): IXMLDOMElement;
var Node: IXMLDOMNode; Item: IXMLDOMElement;
begin
  Node := Metadata.firstChild;
  while Assigned(Node) do
  begin
    if IsChild(Node,Metadata,'meta') then
    begin
      Item := Node as IXMLDOMElement;
      if (VarToStr(Item.getAttribute('property'))=PropertyName) and
        (VarToStr(Item.getAttribute('refines'))=Refines) then Exit(Item);
    end;
    Node := Node.nextSibling;
  end;
  Result := nil;
end;

procedure SetEpubMeta(const Metadata: IXMLDOMNode; const PropertyName, Refines, Value: string);
var Node: IXMLDOMElement;
begin
  Node := EpubMeta(Metadata,PropertyName,Refines);
  if not Assigned(Node) then
  begin
    Node := AddChild(Metadata,'meta',[]) as IXMLDOMElement;
    Node.setAttribute('property',PropertyName);
    if Refines<>'' then Node.setAttribute('refines',Refines);
  end;
  Node.text := Value;
end;

function EpubRole(const Metadata, Person: IXMLDOMNode): string;
var ID: string; Meta: IXMLDOMElement;
begin
  Result := OpfAttribute(Person,'role');
  ID := VarToStr((Person as IXMLDOMElement).getAttribute('id'));
  if ID<>'' then
  begin
    Meta := EpubMeta(Metadata,'role','#'+ID);
    if Assigned(Meta) then Result := Meta.text;
  end;
end;

procedure RemoveEpubMetadataNode(const Metadata, Element: IXMLDOMNode);
var Node, Next: IXMLDOMNode; ID: string;
begin
  ID := VarToStr((Element as IXMLDOMElement).getAttribute('id'));
  if ID <> '' then
  begin
    Node := Metadata.firstChild;
    while Assigned(Node) do
    begin
      Next := Node.nextSibling;
      if IsChild(Node,Metadata,'meta') and
        (VarToStr((Node as IXMLDOMElement).getAttribute('refines'))='#'+ID) then Metadata.removeChild(Node);
      Node := Next;
    end;
  end;
  Metadata.removeChild(Element);
end;

procedure SetOpfAttribute(const Node: IXMLDOMNode; const Name, Value: string);
var Attr: IXMLDOMAttribute;
begin
  Attr := Node.ownerDocument.createNode(NODE_ATTRIBUTE,'opf:'+Name,OpfNamespace) as IXMLDOMAttribute;
  Attr.value := Value;
  (Node as IXMLDOMElement).setAttributeNode(Attr);
end;

function EnsureEpubID(const Node: IXMLDOMNode): string;
begin
  Result := VarToStr((Node as IXMLDOMElement).getAttribute('id'));
  if Result='' then
  begin
    Result := 'hl-'+TGUID.NewGuid.ToString.Replace('{','').Replace('}','');
    (Node as IXMLDOMElement).setAttribute('id',Result);
  end;
end;

function DublinNodes(const Metadata: IXMLDOMNode; const Name: string): TArray<IXMLDOMNode>;
var Node: IXMLDOMNode;
begin
  Result := nil;
  Node := Metadata.firstChild;
  while Assigned(Node) do
  begin
    if IsDublin(Node,Name) then Result := Result+[Node];
    Node := Node.nextSibling;
  end;
end;

procedure UpdateEpubAuthors(const Metadata: IXMLDOMNode; const Authors: TBookAuthors; Version3: Boolean);
var Index: Integer; Role: string;

  procedure SetAuthor(const AuthorNode: IXMLDOMNode; const Author: TAuthorData);
  var Name, GivenNames, SortName: string;
  begin
    GivenNames := Trim(Author.FirstName+' '+Author.MiddleName);
    Name := Trim(GivenNames+' '+Author.LastName);
    SortName := Author.LastName;
    if GivenNames<>'' then SortName := SortName+', '+GivenNames;
    AuthorNode.text := Name;
    if Version3 then SetEpubMeta(Metadata,'file-as','#'+EnsureEpubID(AuthorNode),SortName)
    else SetOpfAttribute(AuthorNode,'file-as',SortName);
  end;

begin
  Index := 0;
  for var Node in DublinNodes(Metadata,'creator') do
  begin
    Role := EpubRole(Metadata,Node);
    if (Role<>'') and not SameText(Role,'aut') then Continue;
    if Index>=Length(Authors) then RemoveEpubMetadataNode(Metadata,Node)
    else
    begin
      SetAuthor(Node,Authors[Index]);
      Inc(Index);
    end;
  end;
  for var I := Index to High(Authors) do SetAuthor(NewDublin(Metadata,'creator',''),Authors[I]);
end;

procedure SetEpubLegacyMeta(const Metadata: IXMLDOMNode; const Name, Value: string);
var Node: IXMLDOMNode; Meta: IXMLDOMElement;
begin
  Node := Metadata.firstChild;
  while Assigned(Node) do
  begin
    if IsChild(Node,Metadata,'meta') and
      (VarToStr((Node as IXMLDOMElement).getAttribute('name'))=Name) then Break;
    Node := Node.nextSibling;
  end;
  if Value='' then
  begin
    if Assigned(Node) then RemoveEpubMetadataNode(Metadata,Node);
    Exit;
  end;
  if not Assigned(Node) then Node := AddChild(Metadata,'meta',[]);
  Meta := Node as IXMLDOMElement;
  Meta.setAttribute('name',Name);
  Meta.setAttribute('content',Value);
end;

function SeriesMetadata(const Series: TBookSeries): string;
var List: TJSONArray;
begin
  if Length(Series)=0 then Exit('');
  List := TJSONArray.Create;
  try
    for var Item in Series do
    begin
      var Value := TJSONObject.Create;
      List.AddElement(Value);
      Value.AddPair('title',Item.SeriesTitle);
      Value.AddPair('number',TJSONNumber.Create(Item.SeqNumber));
    end;
    Result := List.ToJSON;
  finally List.Free; end;
end;

procedure UpdateEpubSeries(const Metadata: IXMLDOMNode; const Series: TBookSeries; Version3: Boolean);
var Node: IXMLDOMNode; Meta: IXMLDOMElement; Old: TArray<IXMLDOMNode>; ID: string;
begin
  if Version3 then
  begin
    Node := Metadata.firstChild;
    while Assigned(Node) do
    begin
      if IsChild(Node,Metadata,'meta') and
        (VarToStr((Node as IXMLDOMElement).getAttribute('property'))='belongs-to-collection') then
      begin
        ID := VarToStr((Node as IXMLDOMElement).getAttribute('id'));
        if ID<>'' then
        begin
          Meta := EpubMeta(Metadata,'collection-type','#'+ID);
          if Assigned(Meta) and (Meta.text='series') then Old := Old+[Node];
        end;
      end;
      Node := Node.nextSibling;
    end;
    for Node in Old do RemoveEpubMetadataNode(Metadata,Node);
    for var Item in Series do
    begin
      Meta := AddChild(Metadata,'meta',[]) as IXMLDOMElement;
      Meta.setAttribute('property','belongs-to-collection');
      Meta.text := Item.SeriesTitle;
      ID := '#'+EnsureEpubID(Meta);
      SetEpubMeta(Metadata,'collection-type',ID,'series');
      if Item.SeqNumber>0 then SetEpubMeta(Metadata,'group-position',ID,IntToStr(Item.SeqNumber));
    end;
  end;
  if Length(Series)>0 then
  begin
    SetEpubLegacyMeta(Metadata,'calibre:series',Series[0].SeriesTitle);
    if Series[0].SeqNumber>0 then SetEpubLegacyMeta(Metadata,'calibre:series_index',IntToStr(Series[0].SeqNumber))
    else SetEpubLegacyMeta(Metadata,'calibre:series_index','');
  end
  else
  begin
    SetEpubLegacyMeta(Metadata,'calibre:series','');
    SetEpubLegacyMeta(Metadata,'calibre:series_index','');
  end;
  SetEpubLegacyMeta(Metadata,'homelibre:series',SeriesMetadata(Series));
end;

procedure UpdateEpubTranslators(const Metadata: IXMLDOMNode; const Text: string; Version3: Boolean);
var Node: IXMLDOMNode;
begin
  for var Contributor in DublinNodes(Metadata,'contributor') do
    if SameText(EpubRole(Metadata,Contributor),'trl') then RemoveEpubMetadataNode(Metadata,Contributor);
  for var Name in Text.Split([';'],TStringSplitOptions.ExcludeEmpty) do
    if Trim(Name)<>'' then
    begin
      Node := NewDublin(Metadata,'contributor',Trim(Name));
      if Version3 then SetEpubMeta(Metadata,'role','#'+EnsureEpubID(Node),'trl')
      else SetOpfAttribute(Node,'role','trl');
    end;
end;

procedure UpdateEpubISBN(const Package, Metadata: IXMLDOMNode; const Value: string);
var Primary, ID: string;
begin
  Primary := VarToStr((Package as IXMLDOMElement).getAttribute('unique-identifier'));
  for var Node in DublinNodes(Metadata,'identifier') do
    if SameText(OpfAttribute(Node,'scheme'),'ISBN') or
       string(Node.text).StartsWith('urn:isbn:',True) then
    begin
      ID := VarToStr((Node as IXMLDOMElement).getAttribute('id'));
      if (ID='') or (ID<>Primary) then RemoveEpubMetadataNode(Metadata,Node)
      else if Value='' then
        raise EInOutError.Create('ISBN используется как основной идентификатор EPUB. Оставьте его или укажите новый ISBN для копии.');
    end;
  if Value<>'' then NewDublin(Metadata,'identifier','urn:isbn:'+Value);
end;

procedure EditEpubMetadata(const XML: IXMLDOMDocument3; const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries);
var Package, Metadata: IXMLDOMNode; Version3: Boolean; Year: string;
begin
  Package := XML.documentElement;
  if not Assigned(Package) or (Package.baseName<>'package') or
    (VarToStr(Package.namespaceURI)<>OpfNamespace) then
    raise EReadError.Create('В EPUB отсутствует описание книги OPF.');
  Metadata := FindChild(Package,'metadata');
  if not Assigned(Metadata) then raise EReadError.Create('В EPUB отсутствует раздел метаданных.');
  Version3 := VarToStr((Package as IXMLDOMElement).getAttribute('version')).StartsWith('3.');
  if Original.Title<>Edited.Title then SetEpubValue(Metadata,'title',Edited.Title);
  if Original.Lang<>Edited.Lang then
    if Edited.Lang='' then SetEpubValue(Metadata,'language','und')
    else SetEpubValue(Metadata,'language',Edited.Lang);
  if Original.Annotation<>Edited.Annotation then SetEpubValue(Metadata,'description',Edited.Annotation);
  if Original.Publisher<>Edited.Publisher then SetEpubValue(Metadata,'publisher',Edited.Publisher);
  if Original.City<>Edited.City then SetEpubLegacyMeta(Metadata,EpubCityMetadataName,Edited.City);
  if Original.KeyWords<>Edited.KeyWords then SetEpubLegacyMeta(Metadata,EpubKeywordsMetadataName,Edited.KeyWords);
  if Original.ISBN<>Edited.ISBN then UpdateEpubISBN(Package,Metadata,Edited.ISBN);
  if Original.Translators<>Edited.Translators then UpdateEpubTranslators(Metadata,Edited.Translators,Version3);
  if not SameSeries(OldSeries,NewSeries) then UpdateEpubSeries(Metadata,NewSeries,Version3);
  if not SameSeries(Original.PublisherSeries,Edited.PublisherSeries) then
    SetEpubLegacyMeta(Metadata,EpubPublisherSeriesMetadataName,SeriesMetadata(Edited.PublisherSeries));
  if Original.PubYear<>Edited.PubYear then
  begin
    Year := '';
    if Edited.PubYear>0 then Year := Format('%.4d',[Edited.PubYear]);
    SetEpubValue(Metadata,'date',Year);
  end;
  if not SameAuthors(Original.Authors,Edited.Authors) then UpdateEpubAuthors(Metadata,Edited.Authors,Version3);
  if not SameGenres(Original.Genres,Edited.Genres) then
  begin
    for var Node in DublinNodes(Metadata,'subject') do RemoveEpubMetadataNode(Metadata,Node);
    for var Genre in Edited.Genres do
      if Genre.GenreAlias<>'' then NewDublin(Metadata,'subject',Genre.GenreAlias);
  end;
  if Version3 then SetEpubMeta(Metadata,'dcterms:modified','',
    FormatDateTime('yyyy-mm-dd"T"hh:nn:ss"Z"',TTimeZone.Local.ToUniversalTime(Now)));
end;

type
  TZipMemberReader = class(TStream)
  private
    FSource: TStream;
    FCount, FPosition: Int64;
  protected
    function GetSize: Int64; override;
  public
    constructor Create(Source: TStream; Count: Int64);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TZipMemberReader.Create(Source: TStream; Count: Int64);
begin
  inherited Create;
  FSource := Source;
  FCount := Count;
end;

function TZipMemberReader.GetSize: Int64;
begin
  Result := FCount;
end;

function TZipMemberReader.Read(var Buffer; Count: Longint): Longint;
begin
  Result := FSource.Read(Buffer,Count);
  Inc(FPosition,Result);
  if (Result=0) and (FPosition<>FCount) then raise EReadError.Create('Данные ресурса EPUB оборваны.');
end;

function TZipMemberReader.Write(const Buffer; Count: Longint): Longint;
begin
  raise EStreamError.Create('Ресурс EPUB открыт для чтения.');
end;

function TZipMemberReader.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  if (Offset<>0) or (Origin<>soCurrent) then
    raise EStreamError.Create('Ресурс EPUB читается последовательно.');
  Result := FPosition;
end;

procedure WriteEpubMetadataCopy(Source, Output: TStream; const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries);
var
  InputZip, OutputZip: TZipFile;
  PackageIndex: Integer;
  XML: IXMLDOMDocument3;
  Package, Member: TStream;
  CheckedMember: TZipMemberReader;
  Name: string;
  Header: TZipHeader;
begin
  InputZip := TZipFile.Create;
  OutputZip := TZipFile.Create;
  try
    Source.Position := 0;
    InputZip.Open(Source,zmRead);
    PackageIndex := EpubPackageEntry(InputZip);
    XML := ReadZipDocument(InputZip,PackageIndex);
    EditEpubMetadata(XML,Original,Edited,OldSeries,NewSeries);
    OutputZip.Open(Output,zmWrite);
    OutputZip.Add(TEncoding.ASCII.GetBytes(EpubMimetype),'mimetype',zcStored);
    for var I := 0 to InputZip.FileCount - 1 do
    begin
      Name := InputZip.FileName[I];
      if Name='mimetype' then Continue;
      if I=PackageIndex then
      begin
        Package := TMemoryStream.Create;
        try
          StoreDocument(XML,Package);
          Package.Position := 0;
          OutputZip.Add(Package,Name);
        finally Package.Free; end;
      end
      else
      begin
        InputZip.Read(I,Member,Header,True);
        try
          var OriginalHeader := InputZip.FileInfo[I];
          CheckedMember := TZipMemberReader.Create(Member,OriginalHeader.UncompressedSize64);
          try OutputZip.Add(CheckedMember,Name,zcDeflate,OriginalHeader.FileAttributes);
          finally CheckedMember.Free; end;
        finally Member.Free; end;
      end;
    end;
    OutputZip.Close;
  finally OutputZip.Free; InputZip.Free; end;
end;

procedure WriteBookMetadataPayload(Source, Output: TStream; const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries);
var XML: IXMLDOMDocument3;
begin
  if SameText(Original.FileExt,'.epub') then
    WriteEpubMetadataCopy(Source,Output,Original,Edited,OldSeries,NewSeries)
  else if SameText(Original.FileExt,'.fb2') then
  begin
    XML := LoadMetadataDocument(Source);
    EditFb2Metadata(XML,Original,Edited,OldSeries,NewSeries);
    StoreDocument(XML,Output);
  end
  else
    raise ENotSupportedException.Create('Редактирование метаданных этого формата пока недоступно.');
end;

procedure SaveBookMetadataCopy(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const FileName: string; Overwrite: Boolean);
var
  Source, Output: TStream;
  Stage, SourceName: string;
begin
  if not SupportsBookMetadataCopy(Original) or not SameText(ExtractFileExt(FileName),Original.FileExt) then
    raise EInOutError.Create('Укажите для копии такое же расширение, как у книги.');
  SourceName := Original.GetBookFileName;
  if SameBookOutputFile(FileName,SourceName) then
    raise EInOutError.Create('Выберите другое имя для копии книги.');
  Source := Original.GetBookStream(True,False);
  if not Assigned(Source) then raise EReadError.Create('Исходный файл книги недоступен.');
  try
    Stage := CreateBookOutputStage(FileName);
    try
      Output := TFileStream.Create(Stage,fmOpenReadWrite or fmShareExclusive);
      try
        WriteBookMetadataPayload(Source,Output,Original,Edited,OldSeries,NewSeries);
      finally Output.Free; end;
      PublishBookOutput(Stage,FileName,Overwrite,SourceName);
    finally DeleteBookOutputStage(Stage); end;
  finally Source.Free; end;
end;


procedure PublishBookMetadata(const Target, Stage, SourceIdentity: string;
  NewSize: Int64; const Commit: TCommitBookMetadata);
const
  ERROR_UNABLE_TO_MOVE_REPLACEMENT_2 = 1177; // WinError.h
var
  Backup: string;
  Guard: THandleStream;
  ErrorCode: DWORD;
begin
  Guard:=OpenPrivateReplacementFile(Target,False);
  Guard.Free;
  if ArchiveDeletionSourceIdentity(Target)<>SourceIdentity then
    raise EInOutError.Create('Исходная книга изменилась во время редактирования.');
  Backup:=CreateBookOutputStage(Target);
  if not DeleteFile(PChar(Backup)) then RaiseLastOSError;
  if not ReplaceFile(PChar(Target),PChar(Stage),PChar(Backup),0,nil,nil) then
  begin
    ErrorCode:=GetLastError;
    if (ErrorCode=ERROR_UNABLE_TO_MOVE_REPLACEMENT_2) and
      not MoveFileEx(PChar(Backup),PChar(Target),MOVEFILE_WRITE_THROUGH) then
      raise EWriteError.Create('Восстановите исходную книгу из файла '+Backup);
    RaiseLastOSError(ErrorCode);
  end;
  try
    if ArchiveDeletionSourceIdentity(Backup)<>SourceIdentity then
      raise EInOutError.Create('Исходная книга изменилась во время редактирования.');
    Commit(NewSize);
  except
    if not MoveFileEx(PChar(Backup),PChar(Target),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      raise EWriteError.Create('Восстановите исходную книгу из файла '+Backup);
    raise;
  end;
  DeleteBookOutputStage(Backup);
end;

procedure SaveLooseBookMetadataInPlace(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const Commit: TCommitBookMetadata);
var
  Target, Stage, SourceIdentity: string;
  Source, Output: THandleStream;
  Lease: IInterface;
  NewSize: Int64;
begin
  if not SupportsLooseBookMetadataEdit(Original) or not Assigned(Commit) then
    raise ENotSupportedException.Create('Редактирование исходного файла этой книги недоступно.');
  Target:=BookOutputPath(Original.GetBookFileName);
  Lease:=AcquireArchiveChange(Target);
  Stage:=CreateBookOutputStage(Target);
  try
    SourceIdentity:=ArchiveDeletionSourceIdentity(Target);
    Source:=OpenPrivateReplacementFile(Target,False);
    try
      Output:=OpenPrivateReplacementFile(Stage,False);
      try
        WriteBookMetadataPayload(Source,Output,Original,Edited,OldSeries,NewSeries);
        NewSize:=Output.Size;
        if NewSize<=0 then raise EWriteError.Create('Подготовленный файл книги пуст.');
        if not FlushFileBuffers(Output.Handle) then RaiseLastOSError;
      finally Output.Free; end;
    finally Source.Free; end;
    PublishBookMetadata(Target,Stage,SourceIdentity,NewSize,Commit);
  finally
    DeleteBookOutputStage(Stage);
    Lease:=nil;
  end;
end;

procedure SaveArchivedBookMetadataInPlace(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const Commit: TCommitBookMetadata;
  const IsCanceled: TFunc<Boolean>);
var
  Archive: TMHLZip;
  Target, SourceIdentity, Member, Work, Payload, Candidate, Python, Worker, SevenZip: string;
  Source, Output: TFileStream;
  Log: TStringStream;
  Lease: IInterface;
  Report: TJSONValue;
  NewSize: Int64;
begin
  if not SupportsArchivedBookMetadataEdit(Original) or not Assigned(Commit) then
    raise ENotSupportedException.Create('Редактирование этой книги внутри архива пока недоступно.');
  Target:=Original.GetBookFileName;
  Python:=FindBookProcessingPython(Settings.AppPath);
  Worker:=TPath.Combine(Settings.AppPath,'tools/bookconvert/archive_replacement.py');
  SevenZip:=FindFullSevenZip(Settings.AppPath);
  if (Python='') or not FileExists(Worker) or
    (BookProcessingSaveOptionsAPI(Settings.AppPath)<BOOK_PROCESSING_METADATA_ARCHIVE_API) then
    raise EMHLComponentRequired.Create('BookProcessing','Для записи книги в архив нужен модуль обработки книг.');
  if SevenZip='' then
    raise EMHLComponentRequired.Create('7-Zip','Для записи книги в архив нужен модуль 7-Zip.');

  SourceIdentity:=ArchiveDeletionSourceIdentity(Target);
  Work:=TPath.Combine(ExtractFilePath(Target),'.homelibre-metadata-'+TGUID.NewGuid.ToString);
  if not CreateDir(BookOutputPath(Work)) then RaiseLastOSError;
  try
    Payload:=TPath.Combine(Work,'book'+Original.FileExt);
    Source:=TFileStream.Create(BookOutputPath(TPath.Combine(Work,'original'+Original.FileExt)),fmCreate);
    try
      Archive:=TMHLZip.Create(Target,True,False,IsCanceled);
      try
        Archive.ExtractBookToStream(Original.FileName+Original.FileExt,Original.InsideNo,Source);
        Member:=Archive.LastName.Replace('\','/');
      finally Archive.Free; end;
      Lease:=AcquireArchiveChange(Target);
      if ArchiveDeletionSourceIdentity(Target)<>SourceIdentity then
        raise EInOutError.Create('Исходный архив изменился во время редактирования.');
      Output:=TFileStream.Create(BookOutputPath(Payload),fmCreate);
      try
        WriteBookMetadataPayload(Source,Output,Original,Edited,OldSeries,NewSeries);
        NewSize:=Output.Size;
        if NewSize<=0 then raise EWriteError.Create('Подготовленный файл книги пуст.');
      finally Output.Free; end;
    finally Source.Free; end;

    var Preparation:=TPath.Combine(Work,'verified');
    if not CreateDir(BookOutputPath(Preparation)) then RaiseLastOSError;
    Log:=TStringStream.Create('',TEncoding.UTF8);
    try
      RunExternalToolToStream(Python,['-B','-X','utf8',Worker,'--archive',Target,'--member',Member,
        '--book',Payload,'--workspace',Preparation,'--seven-zip',SevenZip],Log,IsCanceled,0,True);
      Report:=TJSONObject.ParseJSONValue(Log.DataString);
      try
        if not (Report is TJSONObject) or (Report.GetValue<string>('member','')<>Member) then
          raise EReadError.Create('Не удалось проверить подготовленный архив.');
        Candidate:=Report.GetValue<string>('candidate','');
        if (Candidate<>'prepared.zip') and (Candidate<>'prepared.7z') then
          raise EReadError.Create('Обработчик вернул неверное имя подготовленного архива.');
        Candidate:=TPath.Combine(Preparation,Candidate);
        if not SameText(THashSHA2.GetHashStringFromFile(BookOutputPath(Candidate)),
          Report.GetValue<string>('candidate_sha256','')) then
          raise EReadError.Create('Подготовленный архив изменился после проверки.');
      finally Report.Free; end;
    finally Log.Free; end;
    if Assigned(IsCanceled) and IsCanceled() then Abort;
    PublishBookMetadata(BookOutputPath(Target),BookOutputPath(Candidate),SourceIdentity,NewSize,Commit);
  finally
    Lease:=nil;
    try
      if TDirectory.Exists(Work) then TDirectory.Delete(Work,True);
    except on E: Exception do LogDiagnosticError('book-metadata-archive-cleanup',E); end;
  end;
end;

constructor TArchivedMetadataEditWorker.Create(const Original, Edited: TBookRecord;
  const OldSeries, NewSeries: TBookSeries; const Commit: TCommitBookMetadata);
begin
  inherited Create;
  FOriginal:=Original;
  FEdited:=Edited;
  FOldSeries:=Copy(OldSeries);
  FNewSeries:=Copy(NewSeries);
  FCommit:=Commit;
end;

procedure TArchivedMetadataEditWorker.WorkFunction;
begin
  SetProgressHint(pbstMarquee);
  SetComment('Подготовка архива и проверка его содержимого…');
  try
    SaveArchivedBookMetadataInPlace(FOriginal,FEdited,FOldSeries,FNewSeries,
      procedure(NewSize: Int64)
      begin
        TThread.Synchronize(Self,
          procedure
          begin
            FCommit(NewSize);
          end);
      end,
      function: Boolean begin Result:=Canceled; end);
    FSaved:=True;
  except
    on E: EAbort do if not Canceled then raise;
  end;
end;

end.
