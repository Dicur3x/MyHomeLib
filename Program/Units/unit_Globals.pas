(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Oleksiy Penkov  oleksiy.penkov@gmail.com
  *                     Nick Rymanov (nrymanov@gmail.com)
  * Created             12.02.2010
  * Description
  *
  * $Id: unit_Globals.pas 1166 2014-05-22 03:09:17Z koreec $
  *
  * History
  * NickR 15.02.2010    Код переформатирован
  *
  ****************************************************************************** *)

unit unit_Globals;

interface

uses
  Classes,
  SysUtils,
  Generics.Collections,
  VirtualTrees,
  VirtualTrees.Types,
  unit_Consts,
  Dialogs;

type
  TTeletypeSeverity = (tsInfo, tsWarning, tsError);

  COLLECTION_TYPE = Integer;
  TPropertyID = Integer;

  TTXTEncoding = (enUTF8, en1251, enUnicode, enUnknown);

  TTreeMode = (tmTree, tmFlat);

  TGenresType = (gtFb2, gtAny);

  TBookIteratorMode = (
    bmAll,
    bmByGenre,
    bmByAuthor,
    bmBySeries,
    bmSearch,
    bmByGenreRecursive,   // Books by a genre and all of its subgenres
    bmByPublisherSeries  // Books by a publisher's series, separate from cycles
  );

  TAuthorIteratorMode = (
    amAll,
    amByBook,
    amFullFilter
  );

  TGenreIteratorMode = (
    gmAll,
    gmByBook,
    gmInUse,
    gmSourceCodes
  );

  TSeriesIteratorMode = (
    smAll,
    smFullFilter
  );

  TBookFormat = (
    bfFb2,
    bfFb2Archive,
    bfFbd,        // An (FBD + a raw book file) packed together in a zip
    bfRaw,
    bfRawArchive
  );

  PBookKey = ^TBookKey;
  TBookKey = record
    BookID: Integer;
    DatabaseID: Integer;

    procedure Clear; inline;
    function IsSameAs(const other: TBookKey): Boolean; inline;
  end;

  // Snapshot of the selector at the start of one export. Never shared by
  // unrelated previews, reader windows or background imports.
  TBookTemplateContext = record
    CollectionID, AuthorID: Integer;
    GroupName: string;
  end;
  PBookTemplateContext = ^TBookTemplateContext;

  TBookIdStruct = record
    BookKey: TBookKey;
    Res: Boolean;
    // Group rows can outlive a catalogue's positive ID. Carry a compact
    // expected identity into the worker, without copying authors/memo blobs.
    HasExpectedIdentity: Boolean;
    ExpectedLibID, ExpectedPhysicalIdentity: string;
  end;
  PBookIdStruct = ^TBookIdStruct;

  TBookIdList = array of TBookIdStruct;

  TExportMode = (emFB2, emFB2Zip, emLrf, emTxt, emEpub, emPDF, emMobi, emEpubZip, emAZW3,
    emEpub2, emEpub3, emKepub, emKfx, emAzw8, emAdvancedPDF, emMarkdown);

  PAuthorData = ^TAuthorData;
  TAuthorData = record
    AuthorID: Integer;
    BookCount: Int64;
    FFirstName: string;
    FMiddleName: string;
    FLastName: string;

    procedure SetFirstName(const Value: string); inline;
    procedure SetLastName(const Value: string); inline;
    procedure SetMiddleName(const Value: string); inline;

    function GetFullName(onlyInitials: Boolean = False): string; inline;

    property FirstName: string read FFirstName write SetFirstName;
    property MiddleName: string read FMiddleName write SetMiddleName;
    property LastName: string read FLastName write SetLastName;

    procedure Clear;

    class function FormatName(const LastName: string; const FirstName: string; const MiddleName: string; const nickName: string = ''; onlyInitials: Boolean = False): string; static;
  end;
  TBookAuthors = array of TAuthorData;

  TAuthorsHelper = class
  public
    class procedure Add(
      var Authors: TBookAuthors;
      const LastName: string;
      const FirstName: string;
      const MiddleName: string;
      AuthorID: Integer = 0
    );

    class function GetList(const Authors: TBookAuthors): string;
    class function GetLinkList(const Authors: TBookAuthors): string;
  end;

  PSeriesData = ^TSeriesData;
  TSeriesData = record
    SeriesID: Integer;
    SeriesTitle: string;
    BookCount: Int64;
  end;

  TBookSeriesData = record
    SeriesID: Integer;
    SeriesTitle: string;
    SeqNumber: Integer;
    IsPrimary: Boolean;
  end;
  TBookSeries = array of TBookSeriesData;

  TSeriesHelper = class
  public
    class procedure Add(
      var Series: TBookSeries;
      const SeriesID: Integer;
      const SeriesTitle: string;
      const SeqNumber: Integer;
      const IsPrimary: Boolean
    );
    class function GetList(const Series: TBookSeries): string;
    class function GetLink(const SeriesID: Integer; const SeriesTitle: string): string;
    class function GetLinkList(const Series: TBookSeries;
      const LiteralTitles: Boolean = False): string;
  end;

  TGenreOrigin = (goCatalog, goFB2, goEpubSubject, goUser, goInpx, goMetabib);
  PGenreData = ^TGenreData;
  TGenreData = record
    GenreCode: string;
    ParentCode: string;
    FB2GenreCode: string;
    GenreAlias: string;
    HasSubgenres: Boolean;
    Origin: TGenreOrigin;
    BookCount: Int64;

    procedure Clear;
  end;
  TBookGenres = array of TGenreData;

  TGenresHelper = class
  public
    class procedure Add(
      var Genres: TBookGenres;
      const GenreCode: string;
      const Alias: string;
      const GenreFb2Code: string
    );

    class procedure AddSource(var Genres: TBookGenres; const Value: string;
      Kind: TGenresType; Origin: TGenreOrigin);
    class function GetList(const Genres: TBookGenres): string;
    class function GetLinkList(const Genres: TBookGenres): string;
  end;

  PGroupData = ^TGroupData;
  TGroupData = record
    GroupID: Integer;
    Text: string;
    CanDelete: Boolean;
  end;

  TDownloadState = (dsWait, dsRun, dsOk, dsError);
  PDownloadData = ^TDownloadData;
  TDownloadData = record
    BookKey: TBookKey;
    Author: string;
    Title: string;
    Size: Integer;
    FileName: string;
    URL: string;
    State: TDownloadState;
    HasExpectedIdentity: Boolean;
    ExpectedLibID: string;
    ExpectedPhysicalIdentity: string;
  end;

  TBookNodeType = (ntAuthorInfo = 1, ntSeriesInfo, ntBookInfo);

  TBookProp = (bpIsLocal = 1, bpIsDeleted, bpHasReview);
  TBookProps = set of TBookProp;

  PBookRecord = ^TBookRecord;
  TBookRecord = record
    nodeType: TBookNodeType;
    BookKey: TBookKey;
    ListOrder: Integer;
    SeriesID: Integer;
    Title: string;
    Series: string;
    Genres: TBookGenres;
    Authors: TBookAuthors;
    CollectionName: string;
    Lang: string;
    Size: Integer;
    Rate: Integer;
    SeqNumber: Integer;
    Progress: Integer;
    LibRate: Integer;
    BookProps: TBookProps;
    Date: TDateTime;
    FileExt: string;

    FileName: string;
    LibID: string;
    Folder: string;
    InsideNo: Integer;
    RootGenre: TGenreData;
    KeyWords: string;
    CollectionRoot: String;

    Annotation: string;
    Review: string;

    // Metabib-only metadata (empty/0 for INPX and FB2 imports)
    Translators: string;
    Publisher: string;
    City: string;
    PubYear: Integer;
    ISBN: string;
    PublisherSeries: TBookSeries;
    PublisherSeriesKnown: Boolean;
    PublisherSeqNumber: Integer;
    ExportCatalogueMetadata: string;

    function GetFileType: string;
    function DisplayLibID: string;
    procedure Normalize;
    procedure Clear;

    function GenerateLocation: string;

    procedure ClearAuthors; inline;
    function AuthorCount: Integer; inline;

    procedure ClearGenres; inline;
    function GenreCount: Integer; inline;

    function GetBookFormat: TBookFormat; overload;
    function GetBookFormat(const ResolvedContainer: string): TBookFormat; overload;
    function GetBookFileName: string; overload;
    function GetBookFileName(const ResolvedContainer: string): string; overload;
    function GetBookContainer: string;
    function IsLinkedSource: Boolean;
    function GetBookStream(const PreserveWebP: Boolean = False;
      const RestoreOriginalImages: Boolean = True; const IsCanceled: TFunc<Boolean> = nil): TStream;
    function GetBookDescriptorStream(const RestoreImages: Boolean = True): TStream;
    function GetBookPreviewCoverStream(const IsCanceled: TFunc<Boolean> = nil): TStream;
    procedure SaveBookToFile(const DestFileName: String);
    function SaveBookToStream:TStream;
  end;

  PFileData = ^TFileData;
  TFileData = record
    FullPath, FileName, Folder, Ext, Title: string;
    Size: Integer;
    DataType: (dtFolder, dtFile);
    Date: TDateTime;
  end;

  TColumnData = record
    Text: string;
    Position, Width, MaxWidth, MinWidth: Integer;
    Alignment: TAlignment;
    Options: TVTColumnOptions;
  end;

  // Zero retains the historical query interpretation for old callers/presets.
  TSearchQueryMode = (sqmLegacy, sqmText, sqmExpression);

  TBookSearchCriteria = record
    QueryMode: TSearchQueryMode;
    FullName: string;
    Publisher: string;
    PublisherExact: Boolean;
    Translators, City, PubYear, ISBN: string;
    // Internal indexed lookup for legacy note bindings; never a free SQL expression.
    ExactTitle: string;
    ExactTitles, LibraryIDs: TArray<string>;
    NotesOnly: Boolean;
    NoteBookIDs: TArray<Integer>;
    // A captured set of catalog IDs, independent of later UI changes.
    FavoriteAuthorsOnly: Boolean;
    FavoriteAuthorIDs: TArray<Integer>;
    RestrictBookIDs: Boolean;
    BookIDs: TArray<Integer>;
    Series: string;
    Annotation: string;
    Genre: string;
    Title: string;
    FileName: string;
    Folder: string;
    FileExt: string;
    Lang: string;
    KeyWord: string;
    Deleted: Boolean;
    LibRate: string;
    Readed: Boolean;

    DownloadedIdx: Integer;
    DateIdx: Integer;
    DateText: string;

    // True keeps one search row per physical book. False preserves the
    // classic MyHomeLib view where every series relationship has its own row.
    CollapseMultiSeriesResults: Boolean;
  end;

  PFilterValue = ^TFilterValue;
  TFilterValue = record
    // Only one of the following values will actually be used at a time
    ValueInt: Integer;
    ValueString: string;
  end;

  // Вспомогательная структура для обработки заголовков INPX
  // Структура заголовка
  // 1. Название коллекции
  // 2. Название файла коллекции
  // 3. Тип коллекции
  // 4. Notes
  // 5. URL
  // 6. Все оставшиеся строки содержат скрипт подключения
  TINPXHeader = record
    Name: string;
    FileName: string;
    ContentType: COLLECTION_TYPE;
    Notes: string;
    URL: string;
    Script: string;

    procedure Clear;
    function AsString: string;
    procedure ParseString(const Value: string);
  end;

  TCollectionInfo = record
    ID: Integer;
    DisplayName: string;
    RootFolder: string;
    DBFileName: string;
    Notes: string;
    User: string;
    Password: string;
    DataVersion: Integer;
    CollectionType: COLLECTION_TYPE;
    URL: string;
    Script: string;

    procedure Clear;
    function GetRootPath: string;
  end;

  // Per-import dictionaries eliminate repeated author and series SELECTs on
  // the hot path. One cache belongs to one worker thread.
  TImportCache = class
  private
    FAuthors: TDictionary<string, Integer>;
    FSeries: TDictionary<string, Integer>;
  public
    constructor Create;
    destructor Destroy; override;

    function AuthorKey(const LastName, FirstName, MiddleName: string): string; inline;
    function TryGetAuthor(const Key: string; out ID: Integer): Boolean; inline;
    procedure AddAuthor(const Key: string; const ID: Integer); inline;
    function TryGetSeries(const NormalizedTitle: string; out ID: Integer): Boolean; inline;
    procedure AddSeries(const NormalizedTitle: string; const ID: Integer); inline;
    procedure Clear;
  end;


  function CreateBookKey(BookID: Integer; DatabaseID: Integer): TBookKey; inline;

  function isPrivateCollection(t: COLLECTION_TYPE): Boolean; inline;
  function isExternalCollection(t: COLLECTION_TYPE): Boolean; inline;
  function isLocalCollection(t: COLLECTION_TYPE): Boolean; inline;
  function isOnlineCollection(t: COLLECTION_TYPE): Boolean; inline;
  function isFB2Collection(t: COLLECTION_TYPE): Boolean; inline;
  function isNonFB2Collection(t: COLLECTION_TYPE): Boolean; inline;

  function isSystemProp(propID: TPropertyID): Boolean; inline;
  function isCollectionProp(propID: TPropertyID): Boolean; inline;
  function propertyType(propID: TPropertyID): Integer; inline;

  function Transliterate(const Input: string): string;
  function CheckSymbols(const Input: string; const Full: boolean = False): string;
  function EncodePassString(const Input: string): string;
  function DecodePassString(const Input: string): string;
  procedure StrReplace(const s1: string; const s2: string; var s3: string);
  function CleanFileName(const Input: string): string;

  function ClearDir(const DirectoryName: string): Boolean;
  function ClearReadFolder(const DirectoryName: string; const OwnedOnly: Boolean = False): Boolean;
  function CreateFolders(const Root: string; const Path: string): Boolean;
  function CopyFile(const SourceFileName: string; const DestFileName: string): boolean;
  procedure ConvertToTxt(DestFileName: string; Enc: TTXTEncoding; Stream: TStream);

  function IncludeUrlSlash(const S: string): string;

  function PosChr(aCh: Char; const S: string): Integer;
  function CompareInt(i1, i2: Integer): Integer; inline;
  function CompareSeqNumber(i1, i2: Integer): Integer; inline;
  function BookAddedText(Value: TDateTime): string;
  function CompareDate(d1, d2: TDateTime): Integer; inline;

  function GenerateBookLocation(const FullName: string): string;
  function GenerateFileName(const Title: string; libID: string): string;

  procedure DebugOut(const DebugMessage: string); overload;
  procedure DebugOut(const DebugMessage: string; const Args: array of const ); overload;

  function GetSpecialPath(CSIDL: word): string;
  function ExecAndWait(const FileName, Params: string; const WinState: word): Boolean; overload;
  // Тот же запуск, но возвращает и код завершения процесса: внешние конвертеры
  // сигнализируют об ошибке именно им (например, fb2pdf.cmd -> 1, если нет Java)
  function ExecAndWait(const FileName, Params: string; const WinState: word;
    out ExitCode: Cardinal; const IsCanceled: TFunc<Boolean> = nil): Boolean; overload;

  function CleanExtension(const Ext: string): string;
  function c_GetTempPath: String;

implementation

uses
  Forms,
  Windows,
  StrUtils,
  Math,
  IOUtils,
  Character,
  dm_user,
  ShlObj,
  System.Net.HttpClient,
  System.Net.URLClient,
  unit_MHLHttpClient,
  unit_fb2ToText,
  unit_FB2Utils,
  unit_MHLGenerics,
  unit_MHLArchiveHelpers,
  unit_MHLExternalTools,
  unit_FLibraryCompat,
  unit_WebPCompat,
  unit_BookCache,
  unit_BookMetadataCache,
  unit_LibrarySourceID,
  unit_Errors,
  unit_ZipMemberDeletion,
  unit_Settings;

resourcestring
rstrUnableToLaunch = 'Не удалось запустить %s! ';
   rstrBookNotFoundInArchive = 'В архиве "%s" не найдено описания книги!';
   rstrUpdateFailedServerNotFound = 'Проверка обновления не удалась! Сервер не найден.' + CRLF + 'Код ошибки: %d';
   rstrUpdateFailedConnectionError = 'Проверка обновления не удалась! Ошибка подключения.' + CRLF + 'Код ошибки: %d';
   rstrUpdateFailedServerError = 'Проверка обновления не удалась! Сервер сообщает об ошибке.' + CRLF + 'Код ошибки: %d';
   rstrFoundNewAppVersion = 'Доступна новая версия: "%s". Посетите сайт приложения, чтобы загрузить обновление.';
   rstrLatestVersion = 'У вас самая свежая версия.';

const
  lat: set of AnsiChar = ['A' .. 'Z', 'a' .. 'z', '\', '-', ':', '`', ',', '.', '0' .. '9', '_', ' ', '(', ')', '[', ']', '{', '}'];

const
  denied: set of AnsiChar = ['<', '>', ':', '"', '/', '|', '*', '?'];
  denied_full: set of AnsiChar = ['<', '>', ':', '"', '/', '|', '*', '?', '\', '«', '»'];

const
  TransL: array [0 .. 31] of string = ('a', 'b', 'v', 'g', 'd', 'e', 'zh', 'z', 'i', 'y', 'k', 'l', 'm', 'n', 'o', 'p', 'r', 's', 't', 'u', 'f', 'h', 'c', 'ch', 'sh', 'sch', '''', 'i', '''', 'e', 'yu', 'ya');

const
  TransU: array [0 .. 31] of string = ('A', 'B', 'V', 'G', 'D', 'E', 'Zh', 'Z', 'I', 'Y', 'K', 'L', 'M', 'N', 'O', 'P', 'R', 'S', 'T', 'U', 'F', 'H', 'C', 'Ch', 'Sh', 'Sch', '''', 'I', '''', 'E', 'Yu', 'Ya');

constructor TImportCache.Create;
begin
  inherited;
  FAuthors := TDictionary<string, Integer>.Create(32768);
  FSeries := TDictionary<string, Integer>.Create(8192);
end;

destructor TImportCache.Destroy;
begin
  FreeAndNil(FAuthors);
  FreeAndNil(FSeries);
  inherited;
end;

function TImportCache.AuthorKey(const LastName, FirstName,
  MiddleName: string): string;
begin
  Result := LastName + #0 + FirstName + #0 + MiddleName;
end;

function TImportCache.TryGetAuthor(const Key: string; out ID: Integer): Boolean;
begin
  Result := FAuthors.TryGetValue(Key, ID);
end;

procedure TImportCache.AddAuthor(const Key: string; const ID: Integer);
begin
  FAuthors.AddOrSetValue(Key, ID);
end;

function TImportCache.TryGetSeries(const NormalizedTitle: string;
  out ID: Integer): Boolean;
begin
  Result := FSeries.TryGetValue(NormalizedTitle, ID);
end;

procedure TImportCache.AddSeries(const NormalizedTitle: string;
  const ID: Integer);
begin
  FSeries.AddOrSetValue(NormalizedTitle, ID);
end;

procedure TImportCache.Clear;
begin
  FAuthors.Clear;
  FSeries.Clear;
end;

function isPrivateCollection(t: COLLECTION_TYPE): Boolean;
begin
  Result := (t and CT_TYPE_MASK) = LIBRARY_PRIVATE;
end;

function isExternalCollection(t: COLLECTION_TYPE): Boolean;
begin
  Result := (t and CT_TYPE_MASK) <> LIBRARY_PRIVATE;
end;

function isLocalCollection(t: COLLECTION_TYPE): Boolean;
begin
  Result := (t and CT_LOCATION_MASK) = LOCATION_LOCAL;
end;

function isOnlineCollection(t: COLLECTION_TYPE): Boolean;
begin
  Result := (t and CT_LOCATION_MASK) = LOCATION_ONLINE;
end;

function isFB2Collection(t: COLLECTION_TYPE): Boolean; inline;
begin
  Result := (t and CT_CONTENT_MASK) = CONTENT_FB;
end;

function isNonFB2Collection(t: COLLECTION_TYPE): Boolean; inline;
begin
  Result := (t and CT_CONTENT_MASK) = CONTENT_NONFB;
end;

function isSystemProp(propID: TPropertyID): Boolean; inline;
begin
  Result := (propID and PROP_CLASS_SYSTEM) = PROP_CLASS_SYSTEM;
end;

function isCollectionProp(propID: TPropertyID): Boolean; inline;
begin
  Result := (propID and PROP_CLASS_COLLECTION) = PROP_CLASS_COLLECTION;
end;

function propertyType(propID: TPropertyID): Integer; inline;
begin
  Result := (propID and PROP_TYPE_MASK);
end;


function c_GetTempPath: String;
var
  Buffer: array[0..65535] of Char;
begin
  SetString(Result, Buffer, GetTempPath(Length(Buffer), Buffer));
end;

function PosChr(aCh: Char; const S: string): Integer;
var
  i, max: Integer;
begin
  Result := 0;
  max := Length(S);
  for i := 1 to max do
    if S[i] = aCh then
    begin
      Result := i;
      Exit;
    end;
end;

procedure StrReplace(const s1: string; const s2: string; var s3: string);
begin
  s3 := StringReplace(s3, s1, s2, [rfReplaceAll]);
end;

function IsReservedWindowsName(const Value: string): Boolean;
var
  BaseName: string;
  DotPos: Integer;
begin
  BaseName := Trim(Value);
  while (BaseName <> '') and CharInSet(BaseName[Length(BaseName)], [' ', '.']) do
    Delete(BaseName, Length(BaseName), 1);

  DotPos := Pos('.', BaseName);
  if DotPos > 0 then
    BaseName := Copy(BaseName, 1, DotPos - 1);
  BaseName := UpperCase(BaseName);

  Result := (BaseName = 'CON') or (BaseName = 'PRN') or
    (BaseName = 'AUX') or (BaseName = 'NUL') or
    ((Length(BaseName) = 4) and
     ((Copy(BaseName, 1, 3) = 'COM') or (Copy(BaseName, 1, 3) = 'LPT')) and
     CharInSet(BaseName[4], ['1'..'9']));
end;

function SanitizeWindowsComponent(const Value: string): string;
begin
  if (Trim(Value) = '.') or (Trim(Value) = '..') then
    Exit('_');

  Result := Value;
  while (Result <> '') and CharInSet(Result[Length(Result)], [' ', '.']) do
    Delete(Result, Length(Result), 1);

  if IsReservedWindowsName(Result) then
    Result := '_' + Result;
end;

function SanitizeWindowsPathComponents(const Value: string): string;
var
  Builder: TStringBuilder;
  ComponentStart: Integer;
  I: Integer;
begin
  Builder := TStringBuilder.Create(Length(Value));
  try
    ComponentStart := 1;
    for I := 1 to Length(Value) do
      if Value[I] = '\' then
      begin
        Builder.Append(SanitizeWindowsComponent(
          Copy(Value, ComponentStart, I - ComponentStart)));
        Builder.Append('\');
        ComponentStart := I + 1;
      end;
    Builder.Append(SanitizeWindowsComponent(
      Copy(Value, ComponentStart, MaxInt)));
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function CleanFileName(const Input: string): string;
var
  i: Integer;
begin
  Result := Input;

  Result := StringReplace(Result,'...','',[rfReplaceAll]);
  Result := StringReplace(Result,'..','',[rfReplaceAll]);

  for i := 1 to Length(Result) do
  begin
    if not TPath.IsValidFileNameChar(Result[i]) then
      Result[i] := ' ';
  end;
  Result := SanitizeWindowsComponent(Result);
end;


function CreateFolders(const Root: string; const Path: string): Boolean;
var
  RootPath: string;
  FullPath: string;
begin
  // Some established callers already pass an absolute destination and leave
  // Root empty (notably the downloader). In that mode there is no relative
  // template to confine; normalise the explicit path and create it directly.
  if Root = '' then
  begin
    if Path = '' then
      Exit(False);
    FullPath := TPath.GetFullPath(Path);
    Exit(SysUtils.ForceDirectories(FullPath));
  end;

  RootPath := ExcludeTrailingPathDelimiter(TPath.GetFullPath(Root));
  if (Path = '') or (Path = '\') then
    FullPath := RootPath
  else
    FullPath := TPath.GetFullPath(TPath.Combine(RootPath, Path));
  if not SameText(FullPath, RootPath) and
     not StartsText(IncludeTrailingPathDelimiter(RootPath), FullPath) then
    Exit(False);

  Result := SysUtils.ForceDirectories(FullPath);
end;
{$WARNINGS OFF}

function CopyFile(const SourceFileName: string; const DestFileName: string): boolean;
var
  SourceFile: TFileStream;
  DestFile: TFileStream;
begin
  SourceFile := TFileStream.Create(SourceFileName, fmOpenRead or fmShareDenyNone);
  try
    DestFile := TFileStream.Create(DestFileName, fmCreate or fmShareDenyRead);
    try
      if SourceFile.Size <> DestFile.CopyFrom(SourceFile, 0) then
        RaiseLastOSError;
    finally
      DestFile.Free;
    end;
    Result := True;
  finally
    SourceFile.Free;
  end;
end;
{$WARNINGS ON}

procedure ConvertToTxt(DestFileName: string; Enc: TTXTEncoding; Stream: TStream);
var
  Converter: TFb2ToText;
begin
  Converter := TFb2ToText.Create;
  try
    DestFileName := ChangeFileExt(DestFileName, '.txt');
    Converter.Convert(DestFileName, Enc, Stream);
  finally
    Converter.Free;
  end;
end;

function EncodePassString(const Input: string): string;
var
  i: Integer;
begin
  Result := Input;
  for i := 1 to Length(Input) do
    Result[i] := Chr(Ord(Input[i]) + 5);
end;

function DecodePassString(const Input: string): string;
var
  i: Integer;
begin
  Result := Input;
  for i := 1 to Length(Input) do
    Result[i] := Chr(Ord(Input[i]) - 5);
end;

{$WARNINGS OFF}
function ClearDir(const DirectoryName: string): Boolean;
var
  SearchRec: TSearchRec;
  ACurrentDir: string;
begin
  Result := True;
  ACurrentDir := IncludeTrailingPathDelimiter(DirectoryName);

  try
    if FindFirst(ACurrentDir + '*.*', faAnyFile, SearchRec) = 0 then
      try
        repeat
          if (SearchRec.Name <> '.') and (SearchRec.Name <> '..') then
            if (SearchRec.Attr and faDirectory) = 0 then
              Result := SysUtils.DeleteFile(ACurrentDir + SearchRec.Name) and Result;
        until FindNext(SearchRec) <> 0;
      finally
        SysUtils.FindClose(SearchRec);
      end;
  except
    Result := False;
  end;
end;
{$WARNINGS ON}

function ClearOwnedReaderFiles(const DirectoryName: string): Boolean;
var Search: TSearchRec; Name, EntryName: string; Files: TStringList; Attributes: DWORD;
begin
  Result:=True; Files:=TStringList.Create;
  try
    if FindFirst(TPath.Combine(DirectoryName,'homelib*'),faAnyFile,Search)=0 then
    try
      repeat
        EntryName:=Search.Name;
        Name:=TPath.Combine(DirectoryName,EntryName);
        if (not EntryName.StartsWith('homelibre-',True) and not EntryName.StartsWith('homelib-',True)) or
          (Search.Attr and faDirectory<>0) or EntryName.Contains('.pending') or
          EntryName.EndsWith('.source',True) or EntryName.EndsWith('.origin',True) or
          EntryName.EndsWith('.retire',True) then Continue;
        Attributes:=GetFileAttributes(PChar(Name));
        if (Attributes=INVALID_FILE_ATTRIBUTES) or (Attributes and FILE_ATTRIBUTE_REPARSE_POINT<>0) then Continue;
        if FileExists(Name+'.source') or FileExists(Name+'.origin') then Files.Add(Name);
      until FindNext(Search)<>0;
    finally System.SysUtils.FindClose(Search); end;
    for Name in Files do
      if System.SysUtils.DeleteFile(Name) then
      begin
        System.SysUtils.DeleteFile(Name+'.source'); System.SysUtils.DeleteFile(Name+'.origin');
        System.SysUtils.DeleteFile(Name+'.retire');
      end else Result:=False;
  finally Files.Free; end;
end;

function ClearReadFolder(const DirectoryName: string; const OwnedOnly: Boolean): Boolean;
var
  ReadDirectory, CacheDirectory: string;
  Attributes: DWORD;
begin
  Result := False;
  if DirectoryName = '' then Exit;
  try
    ReadDirectory := TPath.GetFullPath(DirectoryName);
    Attributes := GetFileAttributes(PChar(ReadDirectory));
    if Attributes = INVALID_FILE_ATTRIBUTES then Exit(True);
    if ((Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0) or
      ((Attributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then Exit;

    Result := True;
    // Reader copies are flat files in this known child. Never recurse into
    // arbitrary folders or follow a junction into another location.
    CacheDirectory := TPath.Combine(ReadDirectory, WEBP_READER_CACHE_FOLDER);
    Attributes := GetFileAttributes(PChar(CacheDirectory));
    if (Attributes <> INVALID_FILE_ATTRIBUTES) and
      ((Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) then
    begin
      if (Attributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
        Result := False
      else
      begin
        if OwnedOnly then Result:=ClearOwnedReaderFiles(CacheDirectory)
        else Result:=ClearDir(CacheDirectory);
        if Result then
          if OwnedOnly then RemoveDir(CacheDirectory) else Result:=RemoveDir(CacheDirectory);
      end;
    end;
    // A busy reader file may remain; still clean the other temporary files.
    if OwnedOnly then Result:=ClearOwnedReaderFiles(ReadDirectory) and Result
    else Result:=ClearDir(ReadDirectory) and Result;
  except
    Result := False;
  end;
end;

function Transliterate(const Input: string): string;
var
  S: string;
  SB: TStringBuilder;
  f, o: Integer;
begin
  SB := TStringBuilder.Create(Length(Input));
  try
    for f := 1 to Length(Input) do
    begin
      o := Ord(Input[f]);
      if (o >= 1072) and (o <= 1103) then
        S := TransL[o - 1072]
      else if Input[f] = 'ё' then
        S := 'e'
      else if (o >= 1040) and (o <= 1071) then
        S := TransU[o - 1040]
      else if Input[f] = 'Ё' then
        S := 'E'
      else if CharInSet(Input[f], lat) then
        S := Input[f]
      else
        S := '_';
      SB.Append(S);
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function CheckSymbols(const Input: string; const Full: boolean = False): string;
var
  SB: TStringBuilder;
  f: Integer;
  ch: Char;
  IsDenied: Boolean;
begin
  SB := TStringBuilder.Create(Length(Input));
  try
    for f := 1 to Length(Input) do
    begin
      ch := Input[f];
      if Full then
        IsDenied := CharInSet(ch, denied_full)
      else
        IsDenied := CharInSet(ch, denied);

      if IsDenied then
        SB.Append(' ')
      else
        SB.Append(ch);
    end;

    // Windows ignores trailing spaces/dots and reserves several device names.
    while (SB.Length > 0) and CharInSet(SB.Chars[SB.Length - 1], [' ', '.']) do
      SB.Length := SB.Length - 1;

    if Full then
      Result := SanitizeWindowsComponent(SB.ToString)
    else
      Result := SanitizeWindowsPathComponents(SB.ToString);
  finally
    SB.Free;
  end;
end;

function GenerateBookLocation(const FullName: string): string;
var
  Letter: Char;
  AuthorName: string;
begin
  // Не обрезаем пробелы здесь!!! От их наличия зависит расположение файла - на букве или в каталоге '_'
  AuthorName := Trim(CheckSymbols(FullName));

  if AuthorName = '' then
    AuthorName := rstrUnknownAuthor;

  Letter := AuthorName[1];
  if not Letter.IsLetterOrDigit then
    Letter := '_';

  Result := IncludeTrailingPathDelimiter(Letter) + IncludeTrailingPathDelimiter(AuthorName);
end;

function GenerateFileName(const Title: string; libID: string): string;
var
  BookTitle: string;
begin
  BookTitle := Trim(CheckSymbols(Title));
  if BookTitle = '' then
    BookTitle := rstrNoTitle;
  Result := libID + ' ' + BookTitle;
end;

{ TAuthorRecord }

procedure TAuthorData.Clear;
begin
  AuthorID := 0;
  BookCount := 0;
  FFirstName := '';
  FMiddleName := '';
  FLastName := rstrUnknownAuthor;
end;

class function TAuthorData.FormatName(const LastName: string; const FirstName: string; const MiddleName: string; const nickName: string = ''; onlyInitials: Boolean = False): string;
begin
  Result := unit_FB2Utils.FormatName(Lastname, Firstname, Middlename, NickName, onlyInitials)
end;

function TAuthorData.GetFullName(onlyInitials: Boolean = False): string;
begin
  Assert(LastName <> '');

  Result := FormatName(LastName, FirstName, MiddleName, '', onlyInitials);
end;

procedure TAuthorData.SetFirstName(const Value: string);
begin
  FFirstName := Trim(Value);
end;

procedure TAuthorData.SetLastName(const Value: string);
begin
  FLastName := Trim(Value);
end;

procedure TAuthorData.SetMiddleName(const Value: string);
begin
  FMiddleName := Trim(Value);
end;

{ TAuthorsHelper }

class procedure TAuthorsHelper.Add(
  var Authors: TBookAuthors;
  const LastName: string;
  const FirstName: string;
  const MiddleName: string;
  AuthorID: Integer = 0
);
var
  i: Integer;
begin
  i := Length(Authors);
  SetLength(Authors, i + 1);

  Authors[i].LastName := LastName;
  Authors[i].FirstName := FirstName;
  Authors[i].MiddleName := MiddleName;
  Authors[i].AuthorID := AuthorID;
end;

class function TAuthorsHelper.GetList(const Authors: TBookAuthors): string;
begin
  // Avoid a generic conversion callback in the overwhelmingly common cases.
  case Length(Authors) of
    0: Exit('');
    1: Exit(Authors[0].GetFullName);
  end;
  Result := TArrayUtils.Join<TAuthorData>(
    Authors,
    ', ',
    function(const Author: TAuthorData): string
    begin
      Result := Author.GetFullName;
    end
  );
end;

class function TAuthorsHelper.GetLinkList(const Authors: TBookAuthors): string;
begin
  Result := TArrayUtils.Join<TAuthorData>(
    Authors,
    ' ',
    function(const Author: TAuthorData): string
    begin
      Result := Format('<a href="%d">%s</a>', [Author.AuthorID, Author.GetFullName(True)]);
    end
  );
end;

{ TSeriesHelper }

class procedure TSeriesHelper.Add(var Series: TBookSeries;
  const SeriesID: Integer; const SeriesTitle: string;
  const SeqNumber: Integer; const IsPrimary: Boolean);
var
  i: Integer;
begin
  i := Length(Series);
  SetLength(Series, i + 1);
  Series[i].SeriesID := SeriesID;
  Series[i].SeriesTitle := SeriesTitle;
  Series[i].SeqNumber := SeqNumber;
  Series[i].IsPrimary := IsPrimary;
end;

class function TSeriesHelper.GetList(const Series: TBookSeries): string;
var Item: TBookSeriesData;
begin
  Result := '';
  for Item in Series do
  begin
    if Result <> '' then Result := Result + ' / ';
    Result := Result + Item.SeriesTitle;
  end;
end;

class function TSeriesHelper.GetLink(const SeriesID: Integer; const SeriesTitle: string): string;
begin
  Result := Format('<a href="%d">%s</a>', [SeriesID, SeriesTitle]);
end;

class function TSeriesHelper.GetLinkList(const Series: TBookSeries;
  const LiteralTitles: Boolean): string;
begin
  Result := TArrayUtils.Join<TBookSeriesData>(
    Series,
    '<br>',
    function(const Item: TBookSeriesData): string
    var
      Title: string;
    begin
      Title := Item.SeriesTitle;
      // Native SysLink does not decode HTML entities. A zero-width separator
      // prevents literal title text from opening links or our <br> separators.
      // The stored title is unchanged; publisher labels also use LWS_NOPREFIX.
      if LiteralTitles then
        Title := StringReplace(Title, '<', '<' + #$200B, [rfReplaceAll]);
      Result := GetLink(Item.SeriesID, Title);
      if Item.SeqNumber <> 0 then
        Result := Result + Format(' № %d', [Item.SeqNumber]);
    end
  );
end;

{ TGenreData }

procedure TGenreData.Clear;
begin
  BookCount := 0;
  GenreCode := UNKNOWN_GENRE_CODE;
  ParentCode := '';
  FB2GenreCode := '';
  GenreAlias := '';
  HasSubgenres := False;
  Origin := goCatalog;
end;

{ TGenresHelper }

class procedure TGenresHelper.Add(var Genres: TBookGenres; const GenreCode, Alias, GenreFb2Code: string);
var
  i: Integer;
begin
  i := Length(Genres);
  SetLength(Genres, i + 1);

  Genres[i].GenreCode := GenreCode;
  Genres[i].ParentCode := '';
  Genres[i].FB2GenreCode := GenreFb2Code;
  Genres[i].GenreAlias := Alias;
end;

class procedure TGenresHelper.AddSource(var Genres: TBookGenres; const Value: string;
  Kind: TGenresType; Origin: TGenreOrigin);
begin
  var Code := Trim(Value);
  if Code = '' then Exit;
  if Kind = gtFb2 then Add(Genres, '', Code, Code)
  else Add(Genres, Code, Code, '');
  Genres[High(Genres)].Origin := Origin;
end;

class function TGenresHelper.GetList(const Genres: TBookGenres): string;
begin
  case Length(Genres) of
    0: Exit('');
    1: Exit(Genres[0].GenreAlias);
  end;
  Result := TArrayUtils.Join<TGenreData>(
    Genres,
    ' / ',
    function(const genre: TGenreData): string
    begin
      Result := genre.GenreAlias;
    end
  );
end;

class function TGenresHelper.GetLinkList(const Genres: TBookGenres): string;
begin
  Result := TArrayUtils.Join<TGenreData>(
    Genres,
    ' ',
    function(const genre: TGenreData): string
    begin
      Result := Format('<a href="%s">%s</a>', [genre.GenreCode, genre.GenreAlias]);
    end
  );
end;

function CreateBookKey(BookID: Integer; DatabaseID: Integer): TBookKey;
begin
  Result.BookID := BookID;
  Result.DatabaseID := DatabaseID;
end;

procedure TBookKey.Clear;
begin
  BookID := MHL_INVALID_ID;
  DatabaseID := MHL_INVALID_ID;
end;

function TBookKey.IsSameAs(const other: TBookKey): Boolean;
begin
  Result := (BookID = other.BookID) and (DatabaseID = other.DatabaseID);
end;

procedure TBookRecord.Clear;
begin
  nodeType := ntBookInfo;
  BookKey.Clear;
  ListOrder := 0;
  SeriesID := NO_SERIES_ID;
  Title := '';
  Series := NO_SERIES_TITLE;
  ClearAuthors;
  ClearGenres;
  CollectionName := '';
  Lang := '';
  Size := 0;
  Rate := 0;
  SeqNumber := 0;
  Progress := 0;
  LibRate := 0;
  BookProps := [];
  Date := 0;
  FileExt := '';
  FileName := '';
  LibID := '';
  Folder := '';
  InsideNo := 0;
  RootGenre.Clear;
  KeyWords := '';
  CollectionRoot := '';
  Annotation := '';
  Review := '';
  ExportCatalogueMetadata := '';
  Translators := '';
  Publisher := '';
  City := '';
  PubYear := 0;
  ISBN := '';
  PublisherSeries := nil;
  PublisherSeriesKnown := False;
  PublisherSeqNumber := 0;
end;

procedure TBookRecord.Normalize;
var
  i: Integer;
begin
  if Title = '' then
    Title := rstrNoTitle;

  for i := 0 to AuthorCount - 1 do
    if Authors[i].LastName = '' then
      Authors[i].LastName := rstrUnknownAuthor;
  if AuthorCount = 0 then
    TAuthorsHelper.Add(Authors, rstrUnknownAuthor, '', '');

  for i := 0 to GenreCount - 1 do
    if Genres[i].GenreCode = '' then
      Genres[i].GenreCode := UNKNOWN_GENRE_CODE;
  if GenreCount = 0 then
    TGenresHelper.Add(Genres, UNKNOWN_GENRE_CODE, '', '');
end;

function TBookRecord.GetFileType: string;
  function ValidExtension(const Value: string): Boolean;
  var C: Char; HasLetter: Boolean;
  begin
    Result := (Length(Value) > 0) and (Length(Value) <= 10); HasLetter := False;
    for C in Value do
    begin
      if not CharInSet(C,['a'..'z','0'..'9']) then Exit(False);
      if CharInSet(C,['a'..'z']) then HasLetter := True;
    end;
    Result := Result and HasLetter;
  end;
begin
  Result := LowerCase(CleanExtension(FileExt));
  if not ValidExtension(Result) then Result := LowerCase(CleanExtension(ExtractFileExt(FileName)));
  if not ValidExtension(Result) then
    if (Trim(FileExt)='') and (ExtractFileExt(FileName)='') then Result := 'Без расширения'
    else Result := 'Некорректный тип';
end;

// Формирует И\Иванов Иван Иванович\Просто книга
function TBookRecord.GenerateLocation: string;
begin
  Assert(AuthorCount > 0);
  Result := GenerateBookLocation(Authors[0].GetFullName) + GenerateFileName(Title, libID);
end;

procedure TBookRecord.ClearAuthors;
begin
  SetLength(Authors, 0);
end;

function TBookRecord.AuthorCount: Integer;
begin
  Result := Length(Authors);
end;

procedure TBookRecord.ClearGenres;
begin
  SetLength(Genres, 0);
end;

function TBookRecord.GenreCount: Integer;
begin
  Result := Length(Genres);
end;

function TBookRecord.GetBookFormat: TBookFormat;
begin Result:=GetBookFormat(GetBookContainer); end;

function TBookRecord.GetBookFormat(const ResolvedContainer: string): TBookFormat;
var
  BookContainer: string;
  PathLen: Integer;
  LongFileName: string;
begin
  Result := bfRaw;
  BookContainer := ResolvedContainer;
  PathLen := Length(BookContainer);

  if
    (PathLen = 0) or
    (BookContainer[PathLen] = TPath.DirectorySeparatorChar) or
    (BookContainer[PathLen] = TPath.AltDirectorySeparatorChar) then
  begin
    LongFileName := TPath.Combine(BookContainer, FileName);

    if (AnsiLowercase(ExtractFileExt(LongFileName)) = ZIP_EXTENSION) and not IsLinkedSource then
      Result := bfFbd
    else if SameText(FileExt, FB2_EXTENSION) then
      Result := bfFb2
  end
  else
  begin

    if IsArchiveExt(BookContainer) then
    begin
      if (SameText(FileExt, FB2_EXTENSION)) then
        Result := bfFb2Archive
      else
        Result := bfRawArchive;
    end;
  end;

  if (Result = bfRaw) and (SameText(FileExt, FB2_EXTENSION)) then
    Result := bfFb2
end;

function TBookRecord.GetBookFileName: string;
begin Result:=GetBookFileName(GetBookContainer); end;

function TBookRecord.GetBookFileName(const ResolvedContainer: string): string;
var
  BookFormat: TBookFormat;
  BookContainer: string;
begin
  BookContainer := ResolvedContainer;
  BookFormat := GetBookFormat(BookContainer);
  if BookFormat = bfFBD then
    Result := TPath.Combine(BookContainer, FileName)
  else if (BookFormat = bfFb2Archive) or (BookFormat = bfRawArchive)  then
    Result := BookContainer
  else
    Result := TPath.Combine(BookContainer, FileName) + FileExt;
end;

function TBookRecord.IsLinkedSource: Boolean;
begin
  // Packing gives the materialized copy its own relative storage path.
  Result := IsLinkedLocalBookID(LibID) and TPath.IsPathRooted(Folder);
end;

function TBookRecord.GetBookContainer: string;
var
  SevenZipFallback: string;
begin
  Result := TPath.Combine(CollectionRoot, Folder);
  if IsLinkedSource then Exit;
  // Collections imported by older MyHomeLib builds assumed that every INPX
  // member referred to a ZIP.  FLibrary keeps the same base name in 7z.  Make
  // an already-created collection usable without rewriting its database.
  if SameText(ExtractFileExt(Result), ZIP_EXTENSION) and
    not FileExists(Result) then
  begin
    SevenZipFallback := ChangeFileExt(Result,
      SEVENZIP_ARCHIVE_EXTENSION);
    if FileExists(SevenZipFallback) then
      Result := SevenZipFallback;
  end;
end;

// The caller code must free the stream when done!
// For FBD archives brings the raw book (and NOT the FBD descriptor)
function TBookRecord.DisplayLibID: string;
var Separator: Integer;
begin
  Result := LibID;
  if Copy(LibID, 1, 7) = 'merged:' then
  begin
    Separator := LastDelimiter(':', LibID);
    if Separator > 7 then Result := Copy(LibID, Separator + 1, MaxInt);
    if Pos(':file:', LibID) > 0 then Result := '';
  end;
end;

function TBookRecord.GetBookStream(const PreserveWebP, RestoreOriginalImages: Boolean;
  const IsCanceled: TFunc<Boolean>): TStream;
var
  ArchiveFileName: string;
  ArchiveEntryName: string;
  BookFormat: TBookFormat;
  BookFileName: string;
  archiver: TMHLZip;
  RestoredStream: TStream;
begin
  if Assigned(IsCanceled) and IsCanceled() then Abort;
  Result := nil;
  archiver := nil;
  var ResolvedContainer := GetBookContainer;
  BookFileName := GetBookFileName(ResolvedContainer);
  if IsLinkedSource and (Length(BookFileName)>=MAX_PATH) then BookFileName:=DeletionNativePath(BookFileName);

  BookFormat := GetBookFormat(ResolvedContainer);
  if BookFormat in [bfFb2Archive, bfFbd, bfRawArchive] then
  begin
    try
      try
        ArchiveFileName := TPath.Combine(Settings.ReadPath, BookFileName);
        archiver := TMHLZip.Create(ArchiveFileName, True, False, IsCanceled);
        ArchiveEntryName := FileName + FileExt;
        // The INPX locator is the file name, not a source archive index. A
        // compact distribution can remove books or reorder its ZIP entries.
        Result := TMemoryStream.Create;
        archiver.ExtractBookToStream(ArchiveEntryName, InsideNo, Result);
      except
        on E: EAbort do
        begin
          FreeAndNil(Result);
          raise;
        end;
        on E: EMHLExternalToolError do
        begin
          FreeAndNil(Result);
          raise;
        end;
        on E: Exception do
        begin
          FreeAndNil(Result);
          if not Settings.IgnoreAbsentArchives then
          begin
            if not FileExists(ArchiveFileName) then
              raise EBookNotFound.Create('Не найден архив коллекции: '+ArchiveFileName+#13#10+
                'Книга внутри: '+FileName+FileExt+#13#10+'Проверьте папку книг и наличие этого архива. Запись в INPX не означает, что файл скачан.');
            raise EBookNotFound.Create('Не удалось прочитать книгу '+FileName+FileExt+' из архива '+ArchiveFileName+#13#10+E.Message);
          end;
        end;
      end;

      // Even conversion without illustrations needs the original PDF
      // container in order to read its text layer and page structure.
      if Assigned(Result) and (RestoreOriginalImages or SameText(FileExt, '.pdf')) and
        IsSevenZipArchive(ArchiveFileName) then
      begin
        try
          if Assigned(IsCanceled) and IsCanceled() then Abort;
          RestoredStream := RestoreFLibraryBook(ArchiveFileName,
            archiver.LastName, Result);
          if Assigned(RestoredStream) then
          begin
            FreeAndNil(Result);
            Result := RestoredStream;
          end;
        except
          FreeAndNil(Result);
          raise;
        end;
      end;
    finally
      FreeAndNil(archiver);
    end;
  end
  else
    Result := OpenLocalBookFile(BookFileName);

  if Assigned(Result) and (Result.Size=0) then
  begin
    FreeAndNil(Result);
    raise EBookNotFound.CreateFmt('Файл книги «%s» пуст.',[FileName+FileExt]);
  end;

  if Assigned(Result) and SameText(FileExt, FB2_EXTENSION) and
    Settings.ConvertWebPToPNG and not PreserveWebP then
  begin
    try
      RestoredStream := NormalizeEmbeddedWebPFb2(Result);
      if Assigned(RestoredStream) then
      begin
        FreeAndNil(Result);
        Result := RestoredStream;
      end;
    except
      FreeAndNil(Result);
      raise;
    end;
  end;
  Assert(Assigned(Result) or Settings.IgnoreAbsentArchives);
end;

// The caller code must free the stream when done!
//  For bfFbd - brings the FBD descriptor file
//  For bfFb2Zip and bfFb2 - brings the FB2 file
//  For bfRaw - raise ENotSupportedException exception
function TBookRecord.GetBookDescriptorStream(
  const RestoreImages: Boolean): TStream;
var
  bookFileName: string;
  archiveFileName: string;
  archiveEntryName: string;
  archiver: TMHLZip;
begin
  if not RestoreImages then Exit(OpenBookMetadataSource(Self));
  Result := nil;
  archiver := nil;

  case GetBookFormat of
    bfFb2:
      begin
        if RestoreImages then
          Result := GetBookStream
        else
          Result := TFileStream.Create(GetBookFileName,
            fmOpenRead or fmShareDenyWrite);
      end;

    bfFb2Archive:
      begin
        bookFileName := GetBookFileName;
        archiveFileName := TPath.Combine(Settings.ReadPath, bookFileName);
        if RestoreImages then
          Result := GetBookStream
        else
        begin
          // The information panel only needs metadata and one cover. Do not
          // restore every FLibrary picture or convert every embedded WebP.
          archiveEntryName := FileName + FileExt;
          archiver := TMHLZip.Create(archiveFileName, True);
          try
            Result := TMemoryStream.Create;
            try
              archiver.ExtractBookToStream(archiveEntryName, InsideNo, Result);
            except
              FreeAndNil(Result);
              raise;
            end;
          finally
            FreeAndNil(archiver);
          end;
        end;
      end;

    bfFbd:
      begin
        bookFileName := GetBookFileName;
        archiveFileName := TPath.Combine(Settings.ReadPath, bookFileName);
        if not FileExists(archiveFileName) then
          raise EBookNotFound.CreateFmt(rstrFileNotFound, [archiveFileName]);

        try
          archiver := TMHLZip.Create(archiveFileName, True);
          if not archiver.Find('*' + FBD_EXTENSION) then
            raise EBookNotFound.CreateFmt(rstrBookNotFoundInArchive,
              [archiveFileName]);

          Result := TMemoryStream.Create;
          try
            archiver.ExtractToStream(archiver.LastName, Result);
          except
            FreeAndNil(Result);
            raise;
          end;
        finally
          FreeAndNil(archiver);
        end;
      end;

    bfRaw:
      begin
        raise ENotSupportedException.Create(rstrErrorNotSupported);
      end;
  end;

end;

function TBookRecord.GetBookPreviewCoverStream(const IsCanceled: TFunc<Boolean>): TStream;
var
  ArchiveFileName: string;
  BookFormat: TBookFormat;
begin
  Result := nil;
  BookFormat := GetBookFormat;
  if not (BookFormat in [bfFb2Archive, bfRawArchive]) then
    Exit;

  ArchiveFileName := TPath.Combine(Settings.ReadPath, GetBookFileName);
  if IsSevenZipArchive(ArchiveFileName) then
    Result := ExtractFLibraryBookCover(ArchiveFileName,
      FileName + FileExt, IsCanceled);
end;

procedure TBookRecord.SaveBookToFile(const DestFileName: String);
var
  SourceStream: TStream;
  DestStream: TFileStream;
begin
  SourceStream := GetBookStream;
  try
    if SourceStream <> nil then
    begin
      DestStream := TFileStream.Create(DestFileName, fmCreate);
      try
        DestStream.CopyFrom(SourceStream, 0);
      finally
        FreeAndNil(DestStream);
      end;
    end;
  finally
    FreeAndNil(SourceStream);
  end;
end;

function TBookRecord.SaveBookToStream: TStream;
begin
  Result := GetBookStream;
end;


function IncludeUrlSlash(const S: string): string;
begin
  Result := S;
  if Result <> '' then
  begin
    if Result[Length(Result)] <> '/' then
      Result := Result + '/';
  end;
end;

function BookAddedText(Value: TDateTime): string;
begin
  Result := DateToStr(Value);
  // A date-only INPX record has no known time of day.
  if Frac(Value) <> 0 then Result := Result + FormatDateTime(' hh:nn:ss', Value);
end;

function CompareDate(d1, d2: TDateTime): Integer;
begin
  if d1 > d2 then
    Result := 1
  else if d1 < d2 then
    Result := -1
  else
    Result := 0;
end;

function CompareInt(i1, i2: Integer): Integer;
begin
  if i1 > i2 then
    Result := 1
  else if i1 < i2 then
    Result := -1
  else
    Result := 0;
end;

function CompareSeqNumber(i1, i2: Integer): Integer;
begin
  if (i1 > 0) and (i2 = 0) then
    Result := -1
  else if (i1 = 0) and (i2 > 0) then
    Result := 1
  else
    Result := Sign(i1 - i2);
end;

procedure DebugOut(const DebugMessage: string);
begin
{$IFOPT D+}
  DebugOut(DebugMessage, []);
{$ENDIF}
end;

procedure DebugOut(const DebugMessage: string; const Args: array of const );
begin
{$IFOPT D+}
  OutputDebugString(PChar(Format(DebugMessage, Args)));
{$ENDIF}
end;

function GetSpecialPath(CSIDL: word): string;
var
  S: string;
begin
  SetLength(S, MAX_PATH);
  if not SHGetSpecialFolderPath(0, PChar(S), CSIDL, True) then
  begin
    Result := '';
    Exit;
  end;
  Result := IncludeTrailingPathDelimiter(PChar(S));
end;

function ExecAndWait(const FileName, Params: string; const WinState: word): Boolean;
var
  ExitCode: Cardinal;
begin
  Result := ExecAndWait(FileName, Params, WinState, ExitCode);
end;

function ExecAndWait(const FileName, Params: string; const WinState: word;
  out ExitCode: Cardinal; const IsCanceled: TFunc<Boolean>): Boolean;
var
  StartInfo: TStartupInfo;
  ProcInfo: TProcessInformation;
  ApplicationName: string;
  CmdLine: string;
  Job: THandle;
  Limits: JOBOBJECT_EXTENDED_LIMIT_INFORMATION;
  Flags, WaitResult: DWORD;
  Started: UInt64;
begin
  Result := False;
  ExitCode := 0;
  if Assigned(IsCanceled) and IsCanceled() then
  begin ExitCode := ERROR_CANCELLED; Exit; end;
  if SameText(ExtractFileExt(FileName), '.cmd') or
     SameText(ExtractFileExt(FileName), '.bat') then
  begin
    ApplicationName := GetEnvironmentVariable('ComSpec');
    if ApplicationName = '' then
      ApplicationName := TPath.Combine(
        GetEnvironmentVariable('SystemRoot'), 'System32\cmd.exe');
    CmdLine := '"' + ApplicationName + '" /D /S /C ""' + FileName +
      '" ' + Params + '"';
  end
  else
  begin
    ApplicationName := FileName;
    CmdLine := '"' + FileName + '"';
    if Params <> '' then
      CmdLine := CmdLine + ' ' + Params;
  end;
  FillChar(StartInfo, Sizeof(StartInfo), #0);
  with StartInfo do
  begin
    cb := Sizeof(StartInfo);
    dwFlags := STARTF_USESHOWWINDOW;
    wShowWindow := WinState;
  end;

  Job := 0;
  Flags := CREATE_NEW_CONSOLE or NORMAL_PRIORITY_CLASS;
  if Assigned(IsCanceled) then
  begin
    Job := CreateJobObject(nil, nil);
    if Job = 0 then RaiseLastOSError;
    FillChar(Limits, SizeOf(Limits), 0);
    Limits.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    if not SetInformationJobObject(Job, JobObjectExtendedLimitInformation,
      @Limits, SizeOf(Limits)) then
    begin CloseHandle(Job); RaiseLastOSError; end;
    Flags := CREATE_NO_WINDOW or CREATE_SUSPENDED or NORMAL_PRIORITY_CLASS;
  end;
  try
    UniqueString(CmdLine);
    if not CreateProcess(PChar(ApplicationName), PChar(CmdLine), nil, nil,
      False, Flags, nil, PChar(ExtractFilePath(FileName)), StartInfo, ProcInfo) then
    begin ExitCode := GetLastError; Exit; end;
    try
      if Job <> 0 then
      begin
        if not AssignProcessToJobObject(Job, ProcInfo.hProcess) then
        begin TerminateProcess(ProcInfo.hProcess, ERROR_CANCELLED); RaiseLastOSError; end;
        if ResumeThread(ProcInfo.hThread) = DWORD(-1) then RaiseLastOSError;
      end;
      Started := GetTickCount64;
      repeat
        if Assigned(IsCanceled) then
        begin
          if IsCanceled() then
          begin ExitCode := ERROR_CANCELLED; Exit; end;
          if GetTickCount64 - Started >= 30 * 60 * 1000 then
          begin ExitCode := ERROR_TIMEOUT; Exit; end;
        end;
        WaitResult := WaitForSingleObject(ProcInfo.hProcess, 50);
        if WaitResult = WAIT_FAILED then RaiseLastOSError;
      until WaitResult = WAIT_OBJECT_0;
      if not GetExitCodeProcess(ProcInfo.hProcess, ExitCode) then
      begin ExitCode := GetLastError; Exit; end;
      Result := ExitCode = 0;
    finally
      if Job <> 0 then
      begin
        // Kill descendants before returning so they cannot recreate a partial
        // output after the export worker has cleaned it up.
        TerminateJobObject(Job, ERROR_CANCELLED);
        WaitForSingleObject(ProcInfo.hProcess, 5000);
      end;
      CloseHandle(ProcInfo.hProcess);
      CloseHandle(ProcInfo.hThread);
    end;
  finally
    if Job <> 0 then CloseHandle(Job);
  end;
end;

function CleanExtension(const Ext: string): string;
begin
  Result := Trim(Ext);
  if (Result <> '') and (Result[1] = '.') then
    Delete(Result, 1, 1);
end;

{ TINPXHeader }

procedure TINPXHeader.Clear;
begin
  Name := '';
  FileName := '';
  ContentType := CT_PRIVATE_FB;
  Notes := '';
  URL := '';
  Script := '';
end;

function TINPXHeader.AsString: string;
begin
  Result :=
    Name + CRLF +
    ExtractFileName(FileName) + CRLF +
    IntToStr(ContentType) + CRLF +
    Notes + CRLF +
    URL + CRLF +
    Script;
end;

procedure TINPXHeader.ParseString(const Value: string);
var
  slHelper: TStringList;
  i: Integer;
begin
  Clear;

  slHelper := TStringList.Create;
  try
    slHelper.Text := Value;

    if slHelper.Count > 0 then
      Name := slHelper[0];

    if slHelper.Count > 1 then
      FileName := slHelper[1];

    if slHelper.Count > 2 then
      ContentType := StrToIntDef(slHelper[2], CT_PRIVATE_FB);

    if slHelper.Count > 3 then
      Notes := slHelper[3];

    if slHelper.Count > 4 then
      URL := slHelper[4];

    for i := 5 to slHelper.Count - 1 do
      Script := Script + slHelper[i] + CRLF;
  finally
    slHelper.Free;
  end;
end;

{ TCollectionInfo }

procedure TCollectionInfo.Clear;
begin
  ID := INVALID_COLLECTION_ID;
  DisplayName := '';
  RootFolder := '';
  DBFileName := '';
  Notes := '';
  DataVersion := UNVERSIONED_COLLECTION;
  CollectionType := CT_PRIVATE_FB;
  User := '';
  Password := '';
  URL := '';
  Script := '';
end;

function TCollectionInfo.GetRootPath: string;
begin
  Result := IncludeTrailingPathDelimiter(RootFolder);
end;

end.
