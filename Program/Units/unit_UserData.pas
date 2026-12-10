(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Nick Rymanov (nrymanov@gmail.com)
  * Created             13.07.2010
  * Description
  *
  * $Id: unit_UserData.pas 1064 2011-09-02 11:33:04Z eg_ $
  *
  * History
  *
  ****************************************************************************** *)

unit unit_UserData;

interface

uses
  Classes,
  msxml,
  ComObj,
  Generics.Collections,
  unit_Globals, unit_AuthorFavorites;

type
  TBookInfo = class
  private
    FNodeName: string;
    FBookID: Integer;
    FLibID: string;

    procedure Load(element: IXMLDOMNode);
    procedure Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);

  protected
    constructor Create(const nodeName: string); overload;
    constructor Create(const nodeName: string; BookID: Integer; LibID: string); overload;
    constructor Create(const nodeName: string; element: IXMLDOMNode); overload;

    procedure SaveData(doc: IXMLDOMDocument; thisElement: IXMLDOMElement); virtual;

  public
    property BookID: Integer read FBookID write FBookID;
    property LibID: string read FLibID write FLibID;
  end;

  TBookExtra = class(TBookInfo)
  private
    FRating: Integer;
    FProgress: Integer;
    FReview: string;

    procedure Load(element: IXMLDOMNode);

  protected
    procedure SaveData(doc: IXMLDOMDocument; thisElement: IXMLDOMElement); override;

  public
    constructor Create(
      BookID: Integer;
      LibID: string;
      Rating: Integer;
      Progress: Integer;
      const Review: string
    ); overload;
    constructor Create(element: IXMLDOMNode); overload;

    property Rating: Integer read FRating write FRating;
    property Progress: Integer read FProgress write FProgress;
    property Review: string read FReview write FReview;
  end;

  TBookExtras = class(TObjectList<TBookExtra>)
  private
    procedure Load(element: IXMLDOMNode);
    procedure Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);

  public
    procedure AddExtra(
      BookID: Integer;
      LibID: string;
      Rating: Integer;
      Progress: Integer;
      const Review: string
    );
  end;

  TGroupBook = class(TBookInfo)
  protected
    constructor Create(BookID: Integer; LibID: string); overload;
    constructor Create(element: IXMLDOMNode); overload;
  end;

  TBookGroup = class(TObjectList<TGroupBook>)
  private
    FGroupID: Integer;
    FGroupName: string;

    constructor Create(GroupID: Integer; const GroupName: string); overload;
    constructor Create(element: IXMLDOMNode); overload;

    procedure Load(element: IXMLDOMNode);
    procedure Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);

  public
    procedure AddBook(BookID: Integer; LibID: string);

    property GroupID: Integer read FGroupID write FGroupID;
    property GroupName: string read FGroupName write FGroupName;
  end;

  TBookGroups = class(TObjectList<TBookGroup>)
  private
    procedure Load(element: IXMLDOMNode);
    procedure Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);

  public
    function AddGroup(GroupID: Integer; const GroupName: string): TBookGroup;
  end;

  TUserData = class
  private
    FExtras: TBookExtras;
    FGroups: TBookGroups;
    FFavoriteAuthors: TArray<TAuthorFavoriteEntry>;
    FPersonalAuthors: TArray<TAuthorPersonalEntry>;

  public
    constructor Create;
    destructor Destroy; override;

    procedure Load(const FileName: string);
    procedure Save(const FileName: string);

    property Extras: TBookExtras read FExtras;
    property Groups: TBookGroups read FGroups;
    property FavoriteAuthors: TArray<TAuthorFavoriteEntry> read FFavoriteAuthors write FFavoriteAuthors;
    property PersonalAuthors: TArray<TAuthorPersonalEntry> read FPersonalAuthors write FPersonalAuthors;
  end;

  TUserDataImportResult = record
    BookDetails: Integer;
    GroupMemberships: Integer;
    UnmatchedEntries: Integer;
  end;

  TOnImportUserDataEvent = procedure(const UserDataSource: TUserData) of object;

implementation

uses
  msxmldom,
  XMLConst,
  SysUtils,
  unit_xmlUtils;


const
  ATTRIBUTE_ID       = 'id';
  ATTRIBUTE_LIBID    = 'libid';
  ATTRIBUTE_NAME     = 'name';
  ATTRIBUTE_RATE     = 'rate';
  ATTRIBUTE_PROGRESS = 'progress';

  ELEMENT_BOOK       = 'Book';
  ELEMENT_REVIEW     = 'Review';
  ELEMENT_EXTRAS     = 'Extras';
  ELEMENT_GROUP      = 'Group';
  ELEMENT_GROUPS     = 'Groups';
  ELEMENT_USERDATA   = 'UserData';

constructor TBookInfo.Create(const nodeName: string);
begin
  inherited Create;
  FNodeName := nodeName;
end;

constructor TBookInfo.Create(const nodeName: string; BookID: Integer; LibID: string);
begin
  Create(nodeName);
  FBookID := BookID;
  FLibID := LibID;
end;

constructor TBookInfo.Create(const nodeName: string; element: IXMLDOMNode);
begin
  Create(nodeName);
  Load(element);
end;

procedure TBookInfo.Load(element: IXMLDOMNode);
var
  Node: IXMLDOMNode;
begin
  Node := element.attributes.getNamedItem(ATTRIBUTE_ID);
  if Assigned(Node) then
    FBookID := StrToIntDef(Node.Text, 0);

  Node := element.attributes.getNamedItem(ATTRIBUTE_LIBID);
  if Assigned(Node) then
    FLibID := Node.Text;
end;

procedure TBookInfo.Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);
var
  xmlExtra: IXMLDOMElement;
begin
  xmlExtra := doc.createElement(FNodeName);
  SaveData(doc, xmlExtra);
  parentElement.appendChild(xmlExtra);
end;

procedure TBookInfo.SaveData(doc: IXMLDOMDocument; thisElement: IXMLDOMElement);
begin
  if FBookID <> 0 then
  begin
    thisElement.setAttribute(ATTRIBUTE_ID, FBookID);
  end;

  if FLibID <> '' then
  begin
    thisElement.setAttribute(ATTRIBUTE_LIBID, FLibID);
  end;
end;


constructor TBookExtra.Create(element: IXMLDOMNode);
begin
  inherited Create(ELEMENT_BOOK);
  Load(element);
end;

constructor TBookExtra.Create(
  BookID: Integer;
  LibID: string;
  Rating: Integer;
  Progress: Integer;
  const Review: string
  );
begin
  inherited Create(ELEMENT_BOOK, BookID, LibID);
  FRating := Rating;
  FProgress := Progress;
  FReview := Review;
end;

procedure TBookExtra.Load(element: IXMLDOMNode);
var
  n: IXMLDOMNode;
begin
  inherited Load(element);

  n := element.attributes.getNamedItem(ATTRIBUTE_RATE);
  if Assigned(n) then
  begin
    FRating := StrToIntDef(n.Text, 0);
  end;

  n := element.attributes.getNamedItem(ATTRIBUTE_PROGRESS);
  if Assigned(n) then
  begin
    FProgress := StrToIntDef(n.Text, 0);
  end;

  n := element.selectSingleNode(ELEMENT_REVIEW);
  if Assigned(n) then
  begin
    FReview := n.Text;
  end;
end;

procedure TBookExtra.SaveData(doc: IXMLDOMDocument; thisElement: IXMLDOMElement);
var
  xmlElement: IXMLDOMElement;
begin
  inherited SaveData(doc, thisElement);

  if FRating <> 0 then
  begin
    thisElement.setAttribute(ATTRIBUTE_RATE, FRating);
  end;

  if FProgress <> 0 then
  begin
    thisElement.setAttribute(ATTRIBUTE_PROGRESS, FProgress);
  end;

  if FReview <> '' then
  begin
    xmlElement := doc.createElement(ELEMENT_REVIEW);
    xmlElement.appendChild(doc.createCDATASection(FReview));
    thisElement.appendChild(xmlElement);
  end;
end;


procedure TBookExtras.AddExtra(BookID: Integer; LibID: string; Rating, Progress: Integer; const Review: string);
begin
  Add(TBookExtra.Create(BookID, LibID, Rating, Progress, Review));
end;

procedure TBookExtras.Load(element: IXMLDOMNode);
var
  xmlExtras: IXMLDOMNodeList;
  xmlExtra: IXMLDOMNode;
begin
  Clear;

  xmlExtras := element.selectNodes(ELEMENT_EXTRAS + '/' + ELEMENT_BOOK);
  if Assigned(xmlExtras) then
  begin
    xmlExtra := xmlExtras.nextNode;
    while Assigned(xmlExtra) do
    begin
      Add(TBookExtra.Create(xmlExtra));

      xmlExtra := xmlExtras.nextNode;
    end;
  end;
end;

procedure TBookExtras.Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);
var
  xmlExtras: IXMLDOMElement;
  info: TBookExtra;
begin
  if 0 = Count then
    Exit;

  xmlExtras := doc.createElement(ELEMENT_EXTRAS);
  for info in Self do
  begin
    info.Save(doc, xmlExtras);
  end;
  parentElement.appendChild(xmlExtras);
end;


constructor TGroupBook.Create(BookID: Integer; LibID: string);
begin
  inherited Create(ELEMENT_BOOK, BookID, LibID);
end;

constructor TGroupBook.Create(element: IXMLDOMNode);
begin
  inherited Create(ELEMENT_BOOK, element);
end;


constructor TBookGroup.Create(element: IXMLDOMNode);
begin
  inherited Create;
  Load(element);
end;

constructor TBookGroup.Create(GroupID: Integer; const GroupName: string);
begin
  inherited Create;
  FGroupID := GroupID;
  FGroupName := GroupName;
end;

procedure TBookGroup.Load(element: IXMLDOMNode);
var
  xmlBooks: IXMLDOMNodeList;
  xmlBook: IXMLDOMNode;
  Node: IXMLDOMNode;
begin
  Clear;

  Node := element.attributes.getNamedItem(ATTRIBUTE_ID);
  if Assigned(Node) then
    FGroupID := StrToIntDef(Node.Text, -1);

  Node := element.attributes.getNamedItem(ATTRIBUTE_NAME);
  if Assigned(Node) then
    FGroupName := Node.Text;

  xmlBooks := element.selectNodes(ELEMENT_BOOK);
  if Assigned(xmlBooks) then
  begin
    xmlBook := xmlBooks.nextNode;
    while Assigned(xmlBook) do
    begin
      Add(TGroupBook.Create(xmlBook));

      xmlBook := xmlBooks.nextNode;
    end;
  end;
end;

procedure TBookGroup.Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);
var
  xmlGroup: IXMLDOMElement;
  book: TBookInfo;
begin
  xmlGroup := doc.createElement(ELEMENT_GROUP);

  xmlGroup.setAttribute(ATTRIBUTE_ID, FGroupID);
  xmlGroup.setAttribute(ATTRIBUTE_NAME, FGroupName);

  for book in Self do
  begin
    book.Save(doc, xmlGroup);
  end;

  parentElement.appendChild(xmlGroup);
end;

procedure TBookGroup.AddBook(BookID: Integer; LibID: string);
begin
  Add(TGroupBook.Create(BookID, LibID));
end;


procedure TBookGroups.Load(element: IXMLDOMNode);
var
  xmlGroups: IXMLDOMNodeList;
  xmlGroup: IXMLDOMNode;
begin
  Clear;

  xmlGroups := element.selectNodes(ELEMENT_GROUPS + '/' + ELEMENT_GROUP);
  if Assigned(xmlGroups) then
  begin
    xmlGroup := xmlGroups.nextNode;
    while Assigned(xmlGroup) do
    begin
      Add(TBookGroup.Create(xmlGroup));

      xmlGroup := xmlGroups.nextNode;
    end;
  end;
end;

procedure TBookGroups.Save(doc: IXMLDOMDocument; parentElement: IXMLDOMElement);
var
  xmlGroups: IXMLDOMElement;
  group: TBookGroup;
begin
  if 0 = Count then
    Exit;

  xmlGroups := doc.createElement(ELEMENT_GROUPS);
  for group in Self do
  begin
    group.Save(doc, xmlGroups);
  end;
  parentElement.appendChild(xmlGroups);
end;

function TBookGroups.AddGroup(GroupID: Integer; const GroupName: string): TBookGroup;
begin
  Result := Items[Add(TBookGroup.Create(GroupID, GroupName))];
end;


constructor TUserData.Create;
begin
  inherited;

  FExtras := TBookExtras.Create;
  FGroups := TBookGroups.Create;
end;

destructor TUserData.Destroy;
begin
  FreeAndNil(FExtras);
  FreeAndNil(FGroups);
  inherited;
end;

procedure TUserData.Load(const FileName: string);
var
  xmlDoc: IXMLDOMDocument;
  xmlRoot: IXMLDOMNode;
  Nodes: IXMLDOMNodeList; Node, Attribute: IXMLDOMNode;
  Authors: TList<TAuthorFavoriteEntry>; Entry: TAuthorFavoriteEntry;
  Personal: TList<TAuthorPersonalEntry>; Value: TAuthorPersonalEntry; Rating: Integer; Hidden: string;
  function NamePart(const Name: string): string;
  begin
    Attribute:=Node.attributes.getNamedItem(Name);
    if Assigned(Attribute) then Result:=Attribute.Text else Result:='';
  end;
begin
  FFavoriteAuthors:=nil;
  FPersonalAuthors:=nil;
  xmlDoc := TMSXMLHelper.LoadFromZFile(FileName);
  xmlRoot := xmlDoc.documentElement;
  if not Assigned(xmlRoot) or (xmlRoot.nodeName <> ELEMENT_USERDATA) then
    raise EConvertError.Create('В файле нет данных пользователя HomeLibre.');

  FExtras.Load(xmlRoot);
  FGroups.Load(xmlRoot);
  Authors:=TList<TAuthorFavoriteEntry>.Create;
  try
    Nodes:=xmlRoot.selectNodes('FavoriteAuthors/Author'); Node:=Nodes.nextNode;
    while Assigned(Node) do
    begin
      if Authors.Count>=4096 then raise Exception.Create('В файле слишком много любимых авторов.');
      Entry:=Default(TAuthorFavoriteEntry);
      Entry.LastName:=NamePart('last'); Entry.FirstName:=NamePart('first'); Entry.MiddleName:=NamePart('middle');
      Entry.Key:=AuthorFavoriteKey(Entry.LastName,Entry.FirstName,Entry.MiddleName);
      if Entry.Key<>'' then Authors.Add(Entry);
      Node:=Nodes.nextNode;
    end;
    FFavoriteAuthors:=Authors.ToArray;
  finally Authors.Free; end;
  Personal:=TList<TAuthorPersonalEntry>.Create;
  try
    Nodes:=xmlRoot.selectNodes('PersonalAuthors/Author'); Node:=Nodes.nextNode;
    while Assigned(Node) do
    begin
      if Personal.Count>=4096 then raise Exception.Create('В файле слишком много личных настроек авторов.');
      Value:=Default(TAuthorPersonalEntry);
      Value.Author.LastName:=NamePart('last'); Value.Author.FirstName:=NamePart('first');
      Value.Author.MiddleName:=NamePart('middle');
      Value.Author.Key:=AuthorFavoriteKey(Value.Author.LastName,Value.Author.FirstName,Value.Author.MiddleName);
      Hidden:=NamePart('hidden');
      if (Value.Author.Key='') or not TryStrToInt(NamePart('rating'),Rating) or (Rating<0) or (Rating>5) or
        ((Hidden<>'0') and (Hidden<>'1')) then
        raise Exception.Create('В файле некорректные личные настройки автора.');
      Value.Rating:=Rating; Value.Hidden:=Hidden='1'; Personal.Add(Value);
      Node:=Nodes.nextNode;
    end;
    FPersonalAuthors:=Personal.ToArray;
  finally Personal.Free; end;
end;

procedure TUserData.Save(const FileName: string);
var
  xmlDoc : IXMLDOMDocument;
  xmlRoot: IXMLDOMElement;
  Authors, Author: IXMLDOMElement; Entry: TAuthorFavoriteEntry;
begin
  xmlDoc := TMSXMLHelper.CreateEmptyDocument;

  xmlRoot := xmlDoc.createElement(ELEMENT_USERDATA);

  FExtras.Save(xmlDoc, xmlRoot);
  FGroups.Save(xmlDoc, xmlRoot);
  if Length(FFavoriteAuthors)>0 then
  begin
    Authors:=xmlDoc.createElement('FavoriteAuthors');
    for Entry in FFavoriteAuthors do
    begin
      Author:=xmlDoc.createElement('Author');
      Author.setAttribute('last',Entry.LastName); Author.setAttribute('first',Entry.FirstName);
      Author.setAttribute('middle',Entry.MiddleName); Authors.appendChild(Author);
    end;
    xmlRoot.appendChild(Authors);
  end;
  if Length(FPersonalAuthors)>0 then
  begin
    Authors:=xmlDoc.createElement('PersonalAuthors');
    for var Personal in FPersonalAuthors do
    begin
      Author:=xmlDoc.createElement('Author');
      Author.setAttribute('last',Personal.Author.LastName); Author.setAttribute('first',Personal.Author.FirstName);
      Author.setAttribute('middle',Personal.Author.MiddleName); Author.setAttribute('rating',IntToStr(Personal.Rating));
      Author.setAttribute('hidden',IntToStr(Ord(Personal.Hidden))); Authors.appendChild(Author);
    end;
    xmlRoot.appendChild(Authors);
  end;

  xmlDoc.appendChild(xmlRoot);

  TMSXMLHelper.SaveToZFile(xmlDoc, FileName);
end;

end.
