{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov.
  Read-only OPDS and browser catalogs for one local collection. }
unit unit_OPDSServer;

interface

uses
  System.Classes, System.SysUtils, unit_Globals, SQLiteWrap,
  IdHTTPServer, IdCustomHTTPServer, IdContext, unit_OPDSTlsTransport;

type
  TOPDSCatalogEntry = record
    ID, Title, Target, Mime, Language: string;
    Authors: TArray<string>;
  end;

  TOPDSCatalogPage = record
    Title, Route, QueryPrefix: string;
    Entries: TArray<TOPDSCatalogEntry>;
    Number: Integer;
    HasMore, IsBooks: Boolean;
  end;

  THomeLibOPDSServer = class
  private
    FHTTP: TIdHTTPServer;
    FTls: TOPDSTlsTransport;
    FCollection: TCollectionInfo;
    FPrefix, FExternalBase, FLinkBase: string;
    FPort: Integer;
    FUpdated: string;
    procedure Command(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
      AResponse: TIdHTTPResponseInfo);
    procedure Connected(AContext: TIdContext);
    function FeedStart(const Title, Route, Kind: string): string;
    function RootFeed: string;
    function ReadNavigationPage(DB: TSQLiteDatabase; const Route: string;
      const Page: Integer): TOPDSCatalogPage;
    function ReadBooksPage(DB: TSQLiteDatabase; const Route, Search, Filter: string;
      const Page: Integer): TOPDSCatalogPage;
    function AtomPage(const Catalog: TOPDSCatalogPage): string;
    function WebPage(const Catalog: TOPDSCatalogPage; const Search: string): string;
    function ReadBook(DB: TSQLiteDatabase; const BookID: Integer): TBookRecord;
    function GetActive: Boolean;
    procedure StartHTTP(const Collection: TCollectionInfo; Port: Integer;
      AllowLAN: Boolean; const ExternalBase: string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Start(const Collection: TCollectionInfo; const Port: Integer;
      const AllowLAN: Boolean; const ExternalBase: string = '');
    procedure StartHTTPS(const Collection: TCollectionInfo; Port: Integer; AllowLAN: Boolean;
      const Hostname, Certificate, PrivateKey, Tool: string);
    procedure Stop;
    function CatalogURL(const Host: string): string;
    function WebURL(const Host: string): string;
    property Active: Boolean read GetActive;
  end;

function OPDSXmlEscape(const Value: string): string;

implementation

uses
  System.DateUtils, System.NetEncoding, System.StrUtils, System.RegularExpressions,
  IdGlobal, unit_Consts, unit_Errors;

const
  PAGE_SIZE = 50;
  NAV_TYPE = 'application/atom+xml;profile=opds-catalog;kind=navigation';
  BOOK_TYPE = 'application/atom+xml;profile=opds-catalog;kind=acquisition';

function OPDSXmlEscape(const Value: string): string;
var
  C: Char;
begin
  Result := '';
  for C in Value do
    case C of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
      '"': Result := Result + '&quot;';
      '''': Result := Result + '&apos;';
      #9, #10, #13: Result := Result + C;
    else
      if (Ord(C) >= 32) and (Ord(C) < $FFFE) then Result := Result + C;
    end;
end;

function Link(const Rel, Href, Mime: string): string;
begin
  Result := '<link rel="' + Rel + '" href="' + OPDSXmlEscape(Href) +
    '" type="' + Mime + '"/>';
end;

function DownloadExtension(const Ext: string): string;
var
  C: Char;
begin
  Result := LowerCase(Ext);
  if (Result <> '') and (Result[1] <> '.') then Result := '.' + Result;
  if (Length(Result) < 2) or (Length(Result) > 12) or (Result[1] <> '.') then Exit('.bin');
  for C in Copy(Result, 2, MaxInt) do
    if not CharInSet(C, ['a'..'z', '0'..'9']) then Exit('.bin');
end;

function DownloadMime(const Ext: string): string;
begin
  Result := 'application/octet-stream';
  case IndexStr(DownloadExtension(Ext), ['.fb2', '.epub', '.pdf', '.txt']) of
    0: Result := 'application/x-fictionbook+xml';
    1: Result := 'application/epub+zip';
    2: Result := 'application/pdf';
    3: Result := 'text/plain';
  end;
end;

function Entry(const ID, Title, Updated, Href, Mime: string): string;
begin
  Result := '<entry><id>' + OPDSXmlEscape(ID) + '</id><title>' +
    OPDSXmlEscape(Title) + '</title><updated>' + Updated + '</updated>' +
    '<content type="text">' + OPDSXmlEscape(Title) + '</content>' +
    Link('subsection', Href, Mime) + '</entry>';
end;

constructor THomeLibOPDSServer.Create;
begin
  inherited Create;
  FHTTP := TIdHTTPServer.Create(nil);
  FHTTP.MaxConnections := 8;
  FHTTP.KeepAlive := False;
  FHTTP.OnConnect := Connected;
  FHTTP.OnCommandGet := Command;
  FHTTP.OnCommandOther := Command;
end;

destructor THomeLibOPDSServer.Destroy;
begin
  Stop;
  FHTTP.Free;
  inherited Destroy;
end;

procedure THomeLibOPDSServer.Connected(AContext: TIdContext);
begin
  AContext.Connection.IOHandler.ReadTimeout := 10000;
end;

function THomeLibOPDSServer.GetActive: Boolean;
begin
  Result := FHTTP.Active and (not Assigned(FTls) or FTls.Active);
end;

function CheckedExternalBase(const Value: string): string;
var Match: TMatch; Port: Integer; Part: string;
begin
  Result := Trim(Value);
  if Result = '' then Exit;
  if Length(Result)>1024 then
    raise EArgumentException.Create('Адрес внешнего сервера слишком длинный.');
  if Result.EndsWith('/') then SetLength(Result, Length(Result)-1);
  Match := TRegEx.Match(Result,
    '\Ahttps://[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)*(?::([0-9]{1,5}))?((?:/[a-z0-9._~-]+)*)\z',
    [roIgnoreCase]);
  if not Match.Success then
    raise EArgumentException.Create('Укажите адрес HTTPS внешнего сервера, например https://books.example.org/library.');
  if Match.Groups[1].Value <> '' then
  begin
    Port := StrToInt(Match.Groups[1].Value);
    if (Port < 1) or (Port > 65535) then
      raise EArgumentException.Create('Порт в адресе внешнего сервера должен быть от 1 до 65535.');
  end;
  for Part in Match.Groups[2].Value.Split(['/']) do
    if (Part = '.') or (Part = '..') then
      raise EArgumentException.Create('Адрес внешнего сервера должен содержать путь без «.» и «..».');
end;

procedure THomeLibOPDSServer.Start(const Collection: TCollectionInfo;
  const Port: Integer; const AllowLAN: Boolean; const ExternalBase: string);
begin
  Stop;
  if (Port < 1024) or (Port > 65535) then
    raise EArgumentException.Create('Укажите порт от 1024 до 65535.');
  StartHTTP(Collection, Port, AllowLAN, ExternalBase);
end;

procedure THomeLibOPDSServer.StartHTTPS(const Collection: TCollectionInfo;
  Port: Integer; AllowLAN: Boolean; const Hostname, Certificate, PrivateKey, Tool: string);
var PublicBase: string;
begin
  Stop;
  if (Port < 1024) or (Port > 65535) then
    raise EArgumentException.Create('Укажите порт от 1024 до 65535.');
  PublicBase := CheckedExternalBase('https://' + Trim(Hostname) + ':' + Port.ToString);
  try
    StartHTTP(Collection, 0, False, PublicBase);
    if FPort = Port then
    begin
      FHTTP.Active := False;
      StartHTTP(Collection, 0, False, PublicBase);
    end;
    FTls := TOPDSTlsTransport.Create(Tool, FPrefix, Trim(Hostname), Certificate, PrivateKey,
      Port, FPort, AllowLAN);
  except
    Stop;
    raise;
  end;
end;

procedure THomeLibOPDSServer.StartHTTP(const Collection: TCollectionInfo;
  Port: Integer; AllowLAN: Boolean; const ExternalBase: string);
var
  DB: TSQLiteDatabase;
  Key: TGUID;
begin
  if isOnlineCollection(Collection.CollectionType) then
    raise Exception.Create('Каталог для читалки доступен для локальных коллекций. Выберите коллекцию с книгами на диске.');
  FExternalBase := CheckedExternalBase(ExternalBase);
  if AllowLAN and (FExternalBase <> '') then
    raise EArgumentException.Create('В режиме внешнего HTTPS-сервера HomeLibre принимает подключения только с этого компьютера.');
  if not FileExists(Collection.DBFileName) then
    raise Exception.Create('Файл выбранной коллекции не найден.');
  DB := TSQLiteDatabase.CreateReadOnly(Collection.DBFileName);
  try
    DB.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE BookID < 0');
  finally
    DB.Free;
  end;
  FCollection := Collection;
  FPort := Port;
  CreateGUID(Key);
  FPrefix := '/' + LowerCase(StringReplace(StringReplace(
    GUIDToString(Key), '{', '', []), '}', '', [])) + '/opds';
  FLinkBase := FExternalBase + FPrefix;
  FUpdated := DateToISO8601(Now, False);
  FHTTP.Bindings.Clear;
  with FHTTP.Bindings.Add do
  begin
    IPVersion := Id_IPv4;
    if AllowLAN then IP := '0.0.0.0' else IP := '127.0.0.1';
    Port := FPort;
  end;
  FHTTP.Active := True;
  FPort := FHTTP.Bindings[0].Port;
end;

procedure THomeLibOPDSServer.Stop;
begin
  FreeAndNil(FTls);
  if Assigned(FHTTP) then FHTTP.Active := False;
end;

function THomeLibOPDSServer.CatalogURL(const Host: string): string;
begin
  if FExternalBase <> '' then Exit(FLinkBase);
  Result := 'http://' + Host + ':' + IntToStr(FPort) + FPrefix;
end;

function THomeLibOPDSServer.WebURL(const Host: string): string;
begin
  Result := CatalogURL(Host) + '/web';
end;

function THomeLibOPDSServer.FeedStart(const Title, Route, Kind: string): string;
begin
  Result := '<?xml version="1.0" encoding="utf-8"?>' +
    '<feed xmlns="http://www.w3.org/2005/Atom" ' +
    'xmlns:dc="http://purl.org/dc/terms/">' +
    '<id>urn:homelibru:collection:' + IntToStr(FCollection.ID) + ':' +
    OPDSXmlEscape(Route) + '</id><title>' + OPDSXmlEscape(Title) +
    '</title><updated>' + FUpdated + '</updated>' +
    '<author><name>HomeLibre</name></author>' +
    Link('self', FLinkBase + Route, Kind) + Link('start', FLinkBase, NAV_TYPE) +
    Link('search', FLinkBase + '/search.xml', 'application/opensearchdescription+xml');
end;

function THomeLibOPDSServer.RootFeed: string;
begin
  Result := FeedStart(FCollection.DisplayName, '', NAV_TYPE) +
    Entry('urn:homelibru:books', 'Все книги', FUpdated, FLinkBase + '/books', BOOK_TYPE) +
    Entry('urn:homelibru:authors', 'Авторы', FUpdated, FLinkBase + '/authors', NAV_TYPE) +
    Entry('urn:homelibru:genres', 'Жанры', FUpdated, FLinkBase + '/genres', NAV_TYPE) +
    Entry('urn:homelibru:series', 'Книжные серии', FUpdated, FLinkBase + '/series', NAV_TYPE) +
    '</feed>';
end;

function THomeLibOPDSServer.ReadNavigationPage(DB: TSQLiteDatabase;
  const Route: string; const Page: Integer): TOPDSCatalogPage;
var
  SQL, Title, Target, Name, ID: string;
  Q: TSQLiteQuery;
  Count: Integer;
begin
  if Route = '/authors' then
  begin
    Title := 'Авторы'; Target := '/author';
    SQL := 'SELECT a.AuthorID, trim(a.LastName || '' '' || coalesce(a.FirstName, '''') || ' +
      ''' '' || coalesce(a.MiddleName, '''')) FROM Authors a WHERE EXISTS ' +
      '(SELECT 1 FROM Author_List l JOIN Books b ON b.BookID=l.BookID ' +
      'WHERE l.AuthorID=a.AuthorID AND b.IsDeleted=0) ORDER BY a.LastName, a.FirstName, a.AuthorID';
  end
  else if Route = '/genres' then
  begin
    Title := 'Жанры'; Target := '/genre';
    SQL := 'SELECT g.GenreCode, g.GenreAlias FROM Genres g WHERE EXISTS ' +
      '(SELECT 1 FROM Genre_List l JOIN Books b ON b.BookID=l.BookID ' +
      'WHERE l.GenreCode=g.GenreCode AND b.IsDeleted=0) ORDER BY g.GenreAlias, g.GenreCode';
  end
  else
  begin
    Title := 'Книжные серии'; Target := '/cycle';
    SQL := 'SELECT s.SeriesID, s.SeriesTitle FROM Series s WHERE EXISTS ' +
      '(SELECT 1 FROM Series_List l JOIN Books b ON b.BookID=l.BookID ' +
      'WHERE l.SeriesID=s.SeriesID AND b.IsDeleted=0) ORDER BY s.SeriesTitle, s.SeriesID';
  end;
  SQL := SQL + ' LIMIT ? OFFSET ?';
  Result.Title := Title;
  Result.Route := Route;
  Result.QueryPrefix := '';
  Result.Number := Page;
  Result.IsBooks := False;
  SetLength(Result.Entries, PAGE_SIZE);
  Q := DB.NewQuery(SQL, [PAGE_SIZE + 1, Page * PAGE_SIZE]);
  try
    Q.Open;
    Count := 0;
    while not Q.Eof and (Count < PAGE_SIZE) do
    begin
      ID := Q.FieldAsString(0); Name := Q.FieldAsString(1);
      Result.Entries[Count].ID := 'urn:homelibru:' + Target + ':' + ID;
      Result.Entries[Count].Title := Name;
      Result.Entries[Count].Target := Target + '?id=' + TNetEncoding.URL.EncodeQuery(ID);
      Result.Entries[Count].Mime := BOOK_TYPE;
      Inc(Count); Q.Next;
    end;
    Result.HasMore := not Q.Eof;
    SetLength(Result.Entries, Count);
  finally
    Q.Free;
  end;
end;

function THomeLibOPDSServer.ReadBooksPage(DB: TSQLiteDatabase;
  const Route, Search, Filter: string; const Page: Integer): TOPDSCatalogPage;
var
  SQL, Condition, Params, Title, ID: string;
  Q, Authors: TSQLiteQuery;
  Count, AuthorCount: Integer;
begin
  Title := 'Все книги'; Condition := ''; Params := '';
  if Route = '/author' then
  begin
    Title := 'Книги автора';
    Condition := ' AND EXISTS (SELECT 1 FROM Author_List l WHERE l.BookID=b.BookID AND l.AuthorID=?)';
  end
  else if Route = '/genre' then
  begin
    Title := 'Книги жанра';
    Condition := ' AND EXISTS (SELECT 1 FROM Genre_List l WHERE l.BookID=b.BookID AND l.GenreCode=?)';
  end
  else if Route = '/cycle' then
  begin
    Title := 'Книги серии';
    Condition := ' AND EXISTS (SELECT 1 FROM Series_List l WHERE l.BookID=b.BookID AND l.SeriesID=?)';
  end
  else if Search <> '' then
  begin
    Title := 'Поиск: ' + Search;
    Condition := ' AND (instr(b.SearchTitle, ?)>0 OR EXISTS ' +
      '(SELECT 1 FROM Author_List l JOIN Authors a ON a.AuthorID=l.AuthorID ' +
      'WHERE l.BookID=b.BookID AND instr(a.SearchName, ?)>0))';
    Params := 'q=' + TNetEncoding.URL.EncodeQuery(Search) + '&';
  end;
  if Route <> '/books' then
    Params := 'id=' + TNetEncoding.URL.EncodeQuery(Filter) + '&';
  SQL := 'SELECT b.BookID, b.Title, b.Ext, b.Lang FROM Books b WHERE b.IsDeleted=0' +
    Condition + ' ORDER BY b.BookID DESC LIMIT ? OFFSET ?';
  if Route <> '/books' then
    Q := DB.NewQuery(SQL, [Filter, PAGE_SIZE + 1, Page * PAGE_SIZE])
  else if Search <> '' then
    Q := DB.NewQuery(SQL, [Search.ToUpper, Search.ToUpper, PAGE_SIZE + 1, Page * PAGE_SIZE])
  else
    Q := DB.NewQuery(SQL, [PAGE_SIZE + 1, Page * PAGE_SIZE]);
  Authors := nil;
  try
    Result.Title := Title;
    Result.Route := Route;
    Result.QueryPrefix := Params;
    Result.IsBooks := True;
    Result.Number := Page;
    SetLength(Result.Entries, PAGE_SIZE);
    Q.Open;
    Count := 0;
    Authors := DB.NewQuery('SELECT trim(a.LastName || '' '' || coalesce(a.FirstName, '''') || ' +
      ''' '' || coalesce(a.MiddleName, '''')) FROM Authors a ' +
      'JOIN Author_List l ON l.AuthorID=a.AuthorID WHERE l.BookID=? ORDER BY a.AuthorID');
    while not Q.Eof and (Count < PAGE_SIZE) do
    begin
      ID := Q.FieldAsString(0);
      Result.Entries[Count].ID := 'urn:homelibru:collection:' +
        IntToStr(FCollection.ID) + ':book:' + ID;
      Result.Entries[Count].Title := Q.FieldAsString(1);
      Result.Entries[Count].Target := '/book/' + ID + DownloadExtension(Q.FieldAsString(2));
      Result.Entries[Count].Mime := DownloadMime(Q.FieldAsString(2));
      Result.Entries[Count].Language := Q.FieldAsString(3);
      Authors.Reset;
      Authors.SetParam(0, StrToInt(ID));
      Authors.Open;
      AuthorCount := 0;
      while not Authors.Eof do
      begin
        SetLength(Result.Entries[Count].Authors, AuthorCount + 1);
        Result.Entries[Count].Authors[AuthorCount] := Authors.FieldAsString(0);
        Inc(AuthorCount);
        Authors.Next;
      end;
      Inc(Count);
      Q.Next;
    end;
    Result.HasMore := not Q.Eof;
    SetLength(Result.Entries, Count);
  finally
    Authors.Free;
    Q.Free;
  end;
end;

function CatalogPageRoute(const Catalog: TOPDSCatalogPage; Page: Integer): string;
begin
  Result := Catalog.Route + '?' + Catalog.QueryPrefix + 'page=' + IntToStr(Page);
end;

function THomeLibOPDSServer.AtomPage(const Catalog: TOPDSCatalogPage): string;
var
  Kind, Author: string;
  Item: TOPDSCatalogEntry;
begin
  if Catalog.IsBooks then Kind := BOOK_TYPE else Kind := NAV_TYPE;
  Result := FeedStart(Catalog.Title, CatalogPageRoute(Catalog, Catalog.Number), Kind);
  for Item in Catalog.Entries do
    if Catalog.IsBooks then
    begin
      Result := Result + '<entry><id>' + OPDSXmlEscape(Item.ID) + '</id><title>' +
        OPDSXmlEscape(Item.Title) + '</title><updated>' + FUpdated + '</updated>' +
        '<content type="text">' + OPDSXmlEscape(Item.Title) + '</content>';
      for Author in Item.Authors do
        Result := Result + '<author><name>' + OPDSXmlEscape(Author) + '</name></author>';
      Result := Result + '<dc:language>' + OPDSXmlEscape(Item.Language) + '</dc:language>' +
        Link('http://opds-spec.org/acquisition', FLinkBase + Item.Target, Item.Mime) + '</entry>';
    end
    else
      Result := Result + Entry(Item.ID, Item.Title, FUpdated, FLinkBase + Item.Target, Item.Mime);
  if Catalog.HasMore then
    Result := Result + Link('next', FLinkBase + CatalogPageRoute(Catalog, Catalog.Number + 1), Kind);
  if Catalog.Number > 0 then
    Result := Result + Link('previous', FLinkBase + CatalogPageRoute(Catalog, Catalog.Number - 1), Kind);
  Result := Result + '</feed>';
end;

function WebLink(const Href, Title: string): string;
begin
  Result := '<a href="' + OPDSXmlEscape(Href) + '">' + OPDSXmlEscape(Title) + '</a>';
end;

function THomeLibOPDSServer.WebPage(const Catalog: TOPDSCatalogPage; const Search: string): string;
const
  Style = 'html{color-scheme:light dark}' +
    'body{font:1rem/1.5 system-ui,sans-serif;margin:0;padding:1rem}' +
    'main{max-width:50rem;margin:auto}' +
    'h1{font-size:clamp(1.35rem,5vw,2rem);margin:.25rem 0 .8rem}' +
    'h2{font-size:1.15rem;margin:1.3rem 0 .5rem}' +
    'h1,h2,li{overflow-wrap:anywhere}' +
    'nav,form{display:flex;flex-wrap:wrap;gap:.5rem 1rem;align-items:center}' +
    'form{margin-top:1rem;gap:.45rem}' +
    'input,button{box-sizing:border-box;min-height:2.75rem;border:1px solid GrayText;' +
    'border-radius:.35rem;font:inherit;padding:.35rem .65rem}' +
    'input{flex:1;min-width:min(12rem,100%)}' +
    'ul{list-style:none;padding:0;margin:.5rem 0 1rem}' +
    'li{border-top:1px solid GrayText;padding:.65rem 0}' +
    'li a{display:inline-block;padding:.15rem 0}';
var
  WebBase, VisibleSearch, Ext: string;
  Item: TOPDSCatalogEntry;
begin
  WebBase := FLinkBase + '/web';
  VisibleSearch := '';
  if Catalog.Route = '/books' then
    VisibleSearch := Search;
  Result := '<!doctype html><html lang="ru"><head><meta charset="utf-8">' +
    '<meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>' + OPDSXmlEscape(Catalog.Title + ' · ' + FCollection.DisplayName) +
    '</title><style>' + Style + '</style></head><body><main><h1>' +
    OPDSXmlEscape(FCollection.DisplayName) + '</h1><nav aria-label="Разделы каталога">' +
    WebLink(WebBase, 'Все книги') + WebLink(WebBase + '/authors', 'Авторы') +
    WebLink(WebBase + '/series', 'Серии') + WebLink(WebBase + '/genres', 'Жанры') +
    '</nav><form action="' + OPDSXmlEscape(WebBase + '/books') + '" method="get">' +
    '<input type="search" name="q" aria-label="Название или автор" ' +
    'placeholder="Название или автор" maxlength="200" value="' + OPDSXmlEscape(VisibleSearch) +
    '"><button type="submit">Найти</button></form><h2>' +
    OPDSXmlEscape(Catalog.Title) + '</h2>';
  if Length(Catalog.Entries) = 0 then
    Result := Result + '<p>Ничего не найдено.</p>'
  else
  begin
    Result := Result + '<ul>';
    for Item in Catalog.Entries do
    begin
      if Catalog.IsBooks then
      begin
        Ext := UpperCase(Copy(ExtractFileExt(Item.Target), 2, MaxInt));
        Result := Result + '<li><strong>' + OPDSXmlEscape(Item.Title) + '</strong>';
        if Length(Item.Authors) > 0 then
          Result := Result + '<br>' + OPDSXmlEscape(string.Join(', ', Item.Authors));
        Result := Result + '<br><a href="' + OPDSXmlEscape(FLinkBase + Item.Target) +
          '" aria-label="' + OPDSXmlEscape('Скачать «' + Item.Title + '» (' + Ext + ')') +
          '">Скачать ' + OPDSXmlEscape(Ext) + '</a></li>';
      end
      else
        Result := Result + '<li>' + WebLink(WebBase + Item.Target, Item.Title) + '</li>';
    end;
    Result := Result + '</ul>';
  end;
  if (Catalog.Number > 0) or Catalog.HasMore then
  begin
    Result := Result + '<nav aria-label="Страницы каталога">';
    if Catalog.Number > 0 then
      Result := Result + WebLink(WebBase + CatalogPageRoute(Catalog, Catalog.Number - 1), 'Назад');
    Result := Result + '<span>Страница ' + IntToStr(Catalog.Number + 1) + '</span>';
    if Catalog.HasMore then
      Result := Result + WebLink(WebBase + CatalogPageRoute(Catalog, Catalog.Number + 1), 'Дальше');
    Result := Result + '</nav>';
  end;
  Result := Result + '</main></body></html>';
end;

function THomeLibOPDSServer.ReadBook(DB: TSQLiteDatabase;
  const BookID: Integer): TBookRecord;
var
  Q: TSQLiteQuery;
begin
  Result.Clear;
  Q := DB.NewQuery('SELECT Title, Folder, FileName, Ext, InsideNo, LibID FROM Books ' +
    'WHERE BookID=? AND IsDeleted=0', [BookID]);
  try
    Q.Open;
    if Q.Eof then Exit;
    Result.BookKey.BookID := BookID;
    Result.BookKey.DatabaseID := FCollection.ID;
    Result.Title := Q.FieldAsString(0);
    Result.Folder := Q.FieldAsString(1);
    Result.FileName := Q.FieldAsString(2);
    Result.FileExt := Q.FieldAsString(3);
    Result.InsideNo := Q.FieldAsInt(4);
    Result.LibID := Q.FieldAsString(5);
    Result.CollectionRoot := FCollection.GetRootPath;
  finally
    Q.Free;
  end;
end;

procedure THomeLibOPDSServer.Command(AContext: TIdContext;
  ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo);
var
  Route, Search, Filter, Body, BookPath, RequestedExt: string;
  Page, BookID, DotPosition: Integer;
  C: Char;
  DB: TSQLiteDatabase;
  Book: TBookRecord;
  Stream: TStream;
  Catalog: TOPDSCatalogPage;
  IsWeb: Boolean;
begin
  AResponse.ContentType := 'text/plain';
  AResponse.CharSet := 'utf-8';
  AResponse.CustomHeaders.Values['Cache-Control'] := 'no-store';
  AResponse.CustomHeaders.Values['X-Content-Type-Options'] := 'nosniff';
  AResponse.CloseConnection := True;
  if not SameText(ARequest.Command, 'GET') and not SameText(ARequest.Command, 'HEAD') then
  begin
    AResponse.ResponseNo := 405;
    AResponse.CustomHeaders.Values['Allow'] := 'GET, HEAD';
    AResponse.ContentText := 'Допустимы только GET и HEAD.'; Exit;
  end;
  if not ((ARequest.Document = FPrefix) or StartsStr(FPrefix + '/', ARequest.Document)) then
  begin
    AResponse.ResponseNo := 404; Exit;
  end;
  Route := Copy(ARequest.Document, Length(FPrefix) + 1, MaxInt);
  if Route = '/' then Route := '';
  IsWeb := (Route = '/web') or StartsStr('/web/', Route);
  if IsWeb then
  begin
    Route := Copy(Route, 5, MaxInt);
    if (Route = '') or (Route = '/') then Route := '/books';
    if IndexStr(Route, ['/authors', '/genres', '/series', '/books', '/author', '/genre', '/cycle']) < 0 then
    begin
      AResponse.ResponseNo := 404;
      Exit;
    end;
  end;
  Page := 0;
  if (ARequest.Params.Values['page'] <> '') and
    not TryStrToInt(ARequest.Params.Values['page'], Page) then
  begin
    AResponse.ResponseNo := 400; Exit;
  end;
  if (Page < 0) or (Page > 1000000) then
  begin
    AResponse.ResponseNo := 400; Exit;
  end;
  Search := Trim(ARequest.Params.Values['q']);
  Filter := ARequest.Params.Values['id'];
  if (Length(Search) > 200) or (Length(Filter) > 100) then
  begin
    AResponse.ResponseNo := 400; Exit;
  end;
  DB := nil;
  try
   try
    if Route = '' then
    begin
      Body := RootFeed; AResponse.ContentType := NAV_TYPE;
    end
    else if Route = '/search.xml' then
    begin
      Body := '<?xml version="1.0" encoding="utf-8"?>' +
        '<OpenSearchDescription xmlns="http://a9.com/-/spec/opensearch/1.1/">' +
        '<ShortName>HomeLibre</ShortName><Description>Поиск по названию и автору</Description>' +
        '<InputEncoding>UTF-8</InputEncoding><Url type="' + BOOK_TYPE + '" template="' +
        OPDSXmlEscape(CatalogURL(AContext.Connection.Socket.Binding.IP) +
        '/books?q={searchTerms}') + '"/></OpenSearchDescription>';
      AResponse.ContentType := 'application/opensearchdescription+xml';
    end
    else
    begin
      DB := TSQLiteDatabase.CreateReadOnly(FCollection.DBFileName);
      DB.ExecSQL('BEGIN');
      if (Route = '/authors') or (Route = '/genres') or (Route = '/series') then
      begin
        Catalog := ReadNavigationPage(DB, Route, Page);
        AResponse.ContentType := NAV_TYPE;
      end
      else if (Route = '/books') or (Route = '/author') or (Route = '/genre') or (Route = '/cycle') then
      begin
        Catalog := ReadBooksPage(DB, Route, Search, Filter, Page);
        AResponse.ContentType := BOOK_TYPE;
      end
      else if StartsStr('/book/', Route) then
      begin
        BookPath := Copy(Route, 7, MaxInt);
        RequestedExt := '';
        DotPosition := Pos('.', BookPath);
        if DotPosition > 0 then
        begin
          RequestedExt := Copy(BookPath, DotPosition, MaxInt);
          Delete(BookPath, DotPosition, MaxInt);
          if DownloadExtension(RequestedExt) <> LowerCase(RequestedExt) then
          begin
            AResponse.ResponseNo := 404; Exit;
          end;
        end;
        // The route contains only a decimal ID and its real format suffix.
        for C in BookPath do
          if not CharInSet(C, ['0'..'9']) then
          begin
            AResponse.ResponseNo := 404; Exit;
          end;
        if not TryStrToInt(BookPath, BookID) or (BookID <= 0) then
        begin
          AResponse.ResponseNo := 404; Exit;
        end;
        Book := ReadBook(DB, BookID);
        if (Book.BookKey.BookID <= 0) or ((RequestedExt <> '') and
          not SameText(RequestedExt, DownloadExtension(Book.FileExt))) then
        begin
          AResponse.ResponseNo := 404; Exit;
        end;
        Stream := Book.GetBookStream;
        if not Assigned(Stream) then
        begin
          AResponse.ResponseNo := 404; Exit;
        end;
        Stream.Position := 0;
        // The stream retains its own XML/text encoding and may be binary.
        AResponse.ContentType := DownloadMime(Book.FileExt);
        AResponse.CharSet := '';
        AResponse.CustomHeaders.Values['Content-Disposition'] :=
          'attachment; filename="book-' + IntToStr(BookID) + DownloadExtension(Book.FileExt) + '"';
        AResponse.FreeContentStream := True;
        AResponse.ContentStream := Stream;
        AResponse.ContentLength := Stream.Size;
        Exit;
      end
      else
      begin
        AResponse.ResponseNo := 404; Exit;
      end;
      if IsWeb then
      begin
        Body := WebPage(Catalog, Search);
        AResponse.ContentType := 'text/html';
        AResponse.CustomHeaders.Values['Content-Security-Policy'] :=
          'default-src ''none''; style-src ''unsafe-inline''; form-action ''self''; base-uri ''none''; frame-ancestors ''none''';
        AResponse.CustomHeaders.Values['Referrer-Policy'] := 'no-referrer';
      end
      else
        Body := AtomPage(Catalog);
    end;
    AResponse.ContentStream := TStringStream.Create(Body, TEncoding.UTF8);
    AResponse.FreeContentStream := True;
    AResponse.ContentLength := AResponse.ContentStream.Size;
  except
    on E: EBookNotFound do
    begin
      AResponse.ResponseNo := 404;
      AResponse.ContentText := 'Файл книги не найден.';
    end;
    on E: Exception do
    begin
      AResponse.ResponseNo := 503;
      AResponse.ContentText := 'Не удалось прочитать коллекцию или книгу. Повторите попытку позже.';
    end;
  end;
   finally
    DB.Free;
   end;
end;

end.
