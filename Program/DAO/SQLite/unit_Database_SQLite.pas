(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           eg
  *                     Nick Rymanov    nrymanov@gmail.com
  * Created             04.09.2010
  * Description
  *
  * $Id: unit_Database_SQLite.pas 1132 2013-12-11 16:35:00Z Demsa $
  *
  * History
  *
  ****************************************************************************** *)

unit unit_Database_SQLite;

interface

uses
  Classes, System.SysUtils, System.Generics.Collections,
  SQLiteWrap,
  unit_UserData,
  unit_Globals,
  unit_Interfaces,
  unit_MetadataSyncTypes,
  unit_Database_Abstract;

type
  TBookCollection_SQLite = class(TBookCollection, IBookCollection, IBookSeriesStreamProvider, IBookMergeMetadataUpdater, IBookMergeMetadataDeltaUpdater, IPackingPublisherWriter, IBookImportedLocationWriter, IArchiveIndexAppender, IReviewedBookIDWriter, IBookMergeOriginalCopyRecorder, IAuthorFavoriteCollectionView, IBookIdentityDeletionWriter, IBookIdentityProgressWriter, IBookIdentityPersonalWriter, IBookMetadataFillWriter, ICatalogUserDataRestorer, ICatalogContentDigest, ICatalogGenreEditor)
  strict private type
    TStreamAuthor = record
      Data: TAuthorData;
      NullNames: Byte;
    end;
    PStreamAuthor = ^TStreamAuthor;
    TBookIteratorImpl = class(TInterfacedObject, IBookIterator)
    public
      constructor Create(
        Collection: TBookCollection_SQLite;
        SystemData: ISystemData;
        const Mode: TBookIteratorMode;
        const LoadMemos: Boolean;
        const FilterValue: PFilterValue;
        const SearchCriteria: TBookSearchCriteria
      );
      destructor Destroy; override;

    protected
      function Next(out BookRecord: TBookRecord): Boolean;
      function RecordCount: Integer;

    strict private
      FCollection: TBookCollection_SQLite;
      FSystemData: ISystemData;
      FBooks: TSQLiteQuery;
      FAuthors: TSQLiteQuery;
      FGenres: TSQLiteQuery;
      FPublisherSeries: TSQLiteQuery;
      FCount: TSQLiteQuery;
      FCollectionID: Integer; // Active collection's ID at the time the iterator was created
      FCollectionRoot: string;
      FCollectionName: string;
      FLastSourcePrefix, FLastSourceName: string;
      FLoadMemos: Boolean;
      FMode: TBookIteratorMode;
      FQueryBatchStarted: Boolean;
      FExpandSearchSeries: Boolean;
      FMatchedViewID: string;
      FDirectSearch: Boolean;
      FLastStreamBook: TBookRecord;
      FSelectedSeriesID: Integer;
      FSelectedSeriesTitle: string;
      FHasLastDate: Boolean;
      FLastDateText: string;
      FLastDateValue: TDateTime;
      FStreamAuthors: TDictionary<Integer, TStreamAuthor>;
      FAllStreamAuthors: Boolean;
      FIndexedAuthors: TArray<TStreamAuthor>;
      FAuthorBookID, FGenreBookID, FPublisherBookID: Int64;
      FRootGenres: TDictionary<string, TGenreData>;
      FStreamAuthorNullNames: TArray<Byte>;
      FRepeatedBookFields: array[0..26] of TSQLiteTextCache;
      FRepeatedGenre, FRepeatedPublisherSeries: TSQLiteTextCache;

      class function LinkBookID(Query: TSQLiteQuery): Int64; static; inline;
      function TryLoadAllAuthors: Boolean;
      procedure PrepareData(const Mode: TBookIteratorMode; const FilterValue: PFilterValue; const SearchCriteria: TBookSearchCriteria);
      procedure PrepareSearchData(const SearchCriteria: TBookSearchCriteria);
    end;

    TBookSeriesReadStreamImpl = class(TInterfacedObject, IBookSeriesReadStream)
    private
      FCollection: IBookCollection;
      FQuery: TSQLiteQuery;
      FLastBookID: Integer;
      FLastSeries: TBookSeries;
    public
      constructor Create(Collection: TBookCollection_SQLite);
      destructor Destroy; override;
      function ReadBook(BookID: Integer): TBookSeries;
    end;

    TPublisherSeriesIndexIterator = class(TInterfacedObject, IPublisherSeriesIndexIterator)
    private
      FCollection: IBookCollection;
      FBooks: TSQLiteQuery;
      FCount: Integer;
      FCollectionID: Integer;
      FCollectionRoot: string;
      FCollectionName: string;
    public
      constructor Create(Collection: TBookCollection_SQLite);
      destructor Destroy; override;
      function Next(out Book: TBookRecord; out IndexedSourceKey: string): Boolean;
      function RecordCount: Integer;
    end;

    TAuthorIteratorImpl = class(TInterfacedObject, IAuthorIterator)
    public
      constructor CreateFavorite(Collection: TBookCollection_SQLite;
        SystemData: ISystemData; const AuthorIDs: TArray<Integer>);
      constructor Create(
        Collection: TBookCollection_SQLite;
        SystemData: ISystemData;
        const Mode: TAuthorIteratorMode;
        const FilterValue: PFilterValue
      );
      destructor Destroy; override;

    protected
      function Next(out AuthorData: TAuthorData): Boolean;
      function RecordCount: Integer;

    strict private
      FCollection: TBookCollection_SQLite;
      FSystemData: ISystemData;
      FAuthors: TSQLiteQuery;
      FOpened: Boolean;
      FCount: TSQLiteQuery;
      FCollectionID: Integer; // Active collection's ID at the time the iterator was created

      FRestrictAuthorIDs: Boolean;
      FRestrictedAuthorIDs: TArray<Integer>;
      procedure PrepareData(const Mode: TAuthorIteratorMode; const FilterValue: PFilterValue);
    end;

    TGenreIteratorImpl = class(TInterfacedObject, IGenreIterator)
    public
      constructor Create(Collection: TBookCollection_SQLite; SystemData: ISystemData; const Mode: TGenreIteratorMode; const FilterValue: PFilterValue);
      destructor Destroy; override;

    protected
      function Next(out GenreData: TGenreData): Boolean;
      function RecordCount: Integer;

    strict private
      FCollection: TBookCollection_SQLite;
      FSystemData: ISystemData;
      FGenres: TSQLiteQuery;
      FOpened, FSourceCodes: Boolean;
      FCount: TSQLiteQuery;
      FCollectionID: Integer; // Active collection's ID at the time the iterator was created

      procedure PrepareData(const Mode: TGenreIteratorMode; const FilterValue: PFilterValue);
    end;

    TSeriesIteratorImpl = class(TInterfacedObject, ISeriesIterator)
    public
      constructor Create(Collection: TBookCollection_SQLite; SystemData: ISystemData; const Mode: TSeriesIteratorMode); overload;
      constructor Create(Collection: TBookCollection_SQLite; SystemData: ISystemData;
        const FilterText, GenreCode: string); overload;
      destructor Destroy; override;

    protected
      function Next(out SeriesData: TSeriesData): Boolean;
      function RecordCount: Integer;

    strict private
      FCollection: TBookCollection_SQLite;
      FSystemData: ISystemData;
      FSeries: TSQLiteQuery;
      FOpened: Boolean;
      FCount: TSQLiteQuery;
      FCollectionID: Integer; // Active collection's ID at the time the iterator was created

      procedure PrepareData(const Mode: TSeriesIteratorMode);
      procedure PreparePublisherData(const FilterText, GenreCode: string);
    end;

  private const
    // При изменении схемы базы данных необходимо изменить следующее значение
    DATABASE_VERSION = '{FEC8CB6F-300A-4b92-86D1-7B40867F782B}';

  public
    class procedure CreateCollection(
      const SystemData: ISystemData;
      const DBFileName: string;
      CollectionType: COLLECTION_TYPE;
      const GenresFileName: string;
      const TempDirectory: string = '';
      PreserveGenreList: Boolean = False
    );

    class function IsValidCollection(
      const DBFileName: string;
      out CollectionType: COLLECTION_TYPE
    ): Boolean;

  public
    constructor Create(const CollectionInfo: TCollectionInfo; const SystemData: ISystemData; const TempDirectory:string='');
    constructor CreateTemp(const DBFileName: string; const SystemData: ISystemData; const TempDirectory:string='');
    destructor Destroy; override;

  protected

    function GetAuthorIterator(const Mode: TAuthorIteratorMode; const FilterValue: PFilterValue = nil): IAuthorIterator; override;
    function GetFavoriteAuthorIterator(const AuthorIDs: TArray<Integer>): IAuthorIterator;
    function GetGenreIterator(const Mode: TGenreIteratorMode; const FilterValue: PFilterValue = nil): IGenreIterator; override;
    function GetSeriesIterator(const Mode: TSeriesIteratorMode): ISeriesIterator;
    function GetPublisherSeriesIterator(const FilterText: string = '';
      const GenreCode: string = ''): ISeriesIterator;
    function GetPublisherSeriesIndexIterator: IPublisherSeriesIndexIterator;
    function GetBookIterator(const Mode: TBookIteratorMode; const LoadMemos: Boolean; const FilterValue: PFilterValue = nil): IBookIterator;
    function Search(const SearchCriteria: TBookSearchCriteria; const LoadMemos: Boolean): IBookIterator;

    function InsertBook(BookRecord: TBookRecord; const CheckFileName: Boolean; const FullCheck: Boolean): Integer; overload;
    function InsertBook(BookRecord: TBookRecord; const CheckFileName: Boolean; const FullCheck: Boolean;
      Cache: TImportCache): Integer; overload;
    procedure GetBookRecord(const BookKey: TBookKey; out BookRecord: TBookRecord; const LoadMemos: Boolean); override;
    function GetBookSeries(const BookKey: TBookKey): TBookSeries;
    function FindNextSeriesBook(const BookKey: TBookKey; SeriesID: Integer;
      out Next: TBookRecord): Boolean;
    function OpenBookSeriesReadStream: IBookSeriesReadStream;
    function GetBookPublisherSeries(const BookKey: TBookKey): TBookSeries;
    procedure SetBookPublisherSeries(const BookKey: TBookKey; const Series: TBookSeries);
    procedure CompletePublisherSeriesIndex(const BookKey: TBookKey;
      const Series: TBookSeries; const SourceKey: string; const Publisher: string = '';
      const ExpectedBook: PBookRecord = nil);
    procedure AddBookSeries(const BookID: Integer; const SeriesTitle: string;
      const SeqNumber: Integer; Cache: TImportCache = nil);
    function ResolveBookID(const LibID: string; const CurrentBookID: Integer): Integer; override;
    procedure BeginMetadataFillBatch;
    procedure EndMetadataFillBatch(Commit: Boolean);
    function MetadataCollectionRoot: string;
    function MetadataBookCount: Int64;
    function ReadMetadataBatch(AfterBookID, Limit: Integer): TArray<TBookRecord>;
    function FillEmptyMetadata(const Expected, Values: TBookRecord;
      const Fields: TMetadataSyncFields; const SourceStillMatches: TFunc<Boolean>;
      out Updated: TMetadataSyncFields): TMetadataFillResult;
    function GetCatalogRevision: string;
    function CaptureContentDigest(const Check: TProc): string;
    procedure SetImportedBookLocation(BookID: Integer; const Folder: string; InsideNo: Integer);
    procedure ReserveReviewedBookIDs(ThroughID:Integer);
    procedure RestoreReviewedLocalBooks(const Books:TArray<TLocalCatalogBook>);
    function InsertReviewedBook(BookRecord:TBookRecord; PreferredID:Integer; Cache:TImportCache):Integer;
    procedure RestoreCollectionBackup(const FileName: string);
    function GetCatalogBookID(const SourceKey: string): Integer;
    procedure SetCatalogBookID(const SourceKey: string; BookID: Integer);
    procedure SetCatalogBookCopy(const SourceKey, SourceName: string; const Book: TBookRecord);
    procedure CaptureOriginalCopyIfMissing(const SourceKey, SourceName: string; const Book: TBookRecord);
    procedure SetCatalogBookPreferredSource(const BookKey: TBookKey; const SourceName: string);
    function GetCatalogBookCopies(const BookKey: TBookKey): TArray<TBookRecord>;
    procedure UpdateBook(BookRecord: TBookRecord);
    procedure UpdateBookPreservingSeries(BookRecord: TBookRecord);
    procedure UpdateBookMetadataDelta(const Before: TBookRecord; BookRecord: TBookRecord; UpdateUserCard: Boolean = True);
    procedure StorePackingPublisherMetadata(const Book:TBookRecord; const Root:string; PayloadAvailable:Boolean);
    function AppendArchiveMember(const Book:TBookRecord; Cache:TImportCache):Integer;
    function SeriesTriggersEnabled: Boolean;
    procedure DeleteBook(const BookKey: TBookKey);
    function DeleteBookIfIdentity(const Expected: TBookRecord;
      const Matches: TBookIdentityPredicate;
      CheckOnly: Boolean = False): TBookDeletionWriteResult;

    procedure UpdateAuthor(Author : PAuthorData);
    procedure MergeSelectedAuthors(const AuthorIDs: TArray<Integer>; const Target: TAuthorData);

    function GetReview(const BookKey: TBookKey): string;
    function SetReview(const BookKey: TBookKey; const Review: string): Integer;
    procedure SetAnnotation(const BookKey: TBookKey; const Annotation: string);
    function GetAnnotation(const BookKey: TBookKey): string;
    procedure SetProgress(const BookKey: TBookKey; const Progress: Integer);
    function TrySetIdentityProgress(const Expected: TBookRecord; Progress: Integer;
      const Matches: TBookIdentityPredicate): Boolean;
    function TrySetIdentityPersonal(const Expected: TBookRecord;
      const Fields: TBookPersonalFields; const Matches: TBookIdentityPredicate;
      RequirePersonal: Boolean = False): TBookIdentityWriteResult;
    procedure SetRate(const BookKey: TBookKey; const Rate: Integer);
    procedure SetLocal(const BookKey: TBookKey; const AState: Boolean);
    procedure SetFolder(const BookKey: TBookKey; const Folder: string);
    procedure SetFileName(const BookKey: TBookKey; const FileName: string);
    procedure SetSeriesID(const BookKey: TBookKey; const SeriesID: Integer);

    function EnsureAuthor(const Author: TAuthorData): TAuthorData;
    procedure SetBookAuthors(const BookID: Integer; const Authors: TBookAuthors; Replace: Boolean);
    procedure SetBookGenres(const BookID: Integer; const Genres: TBookGenres; Replace: Boolean);
    procedure SaveCatalogMetadata(const Original, Edited: TBookRecord;
      const Cycles: TBookSeries; CyclesChanged: Boolean);

    function FindOrCreateSeries(const Title: string): Integer; overload;
    procedure SetSeriesTitle(const SeriesID: Integer; const NewSeriesTitle: string; KeepPreviousTitle: Boolean = False);
    procedure ChangeBookSeriesID(const OldSeriesID: Integer; const NewSeriesID: Integer; const DatabaseID: Integer);
    procedure MergePublisherSeries(const OldIDs: TArray<Integer>; TargetID: Integer;
      const Title: string; const CheckCanceled: TProc);
    procedure MergePublishers(const KeysJSON, Name: string);

    procedure SetProperty(const PropID: TPropertyID; const Value: Variant); virtual;
    function GetProperty(const PropID: TPropertyID): Variant; override;
    procedure UpdateProperies;

    function ImportUserData(data: TUserData;
      guiUpdateCallback: TGUIUpdateExtraProc): TUserDataImportResult;
    procedure RestoreCatalogUserData(Data: TUserData);
    procedure ExportUserData(data: TUserData);

    function CheckFileInCollection(const FileName: string; const FullNameSearch: Boolean; const ZipFolder: Boolean): Boolean;

    procedure BeginBulkOperation;
    function InBulkOperation: Boolean;
    procedure EndBulkOperation(Commit: Boolean = True);

    procedure CompactDatabase;
    function CheckDatabase: string;
    procedure ReloadGenres(const FileName: string);
    function EditCatalogGenres(Action: TCatalogGenreAction; const Selected: TBookGenres;
      const Name: string; KeepIndex: Integer; const Cancelled: TFunc<Boolean>): string;
    procedure RefreshGenreCache;
    function EnsureGenre(const FB2Code, Alias, Category: string): TGenreData; override;
    procedure GetStatistics(out AuthorsCount: Integer; out BooksCount: Integer; out SeriesCount: Integer);

    function CaptureLocalBooks: TArray<TLocalCatalogBook>;
    procedure RestoreLocalBooks(const Books: TArray<TLocalCatalogBook>);
    procedure TruncateTablesBeforeImport;
    function StartCatalogUpdateTracking(FullReimport: Boolean): Integer;
    procedure FinishCatalogUpdateTracking(FullReimport: Boolean; PreviousLastID: Integer);
    function HasLastCatalogUpdate: Boolean;

    procedure StartBatchUpdate;
    procedure AfterBatchUpdate;
    procedure FinishBatchUpdate;

  protected
    procedure InsertGenreIfMissing(const GenreData: TGenreData); override;
    function ImportedSourceKeyQuery:TSQLiteQuery;
    function ImportedSourceKeyWriter:TSQLiteQuery;

  private
    FMetadataRootGuard: IMetadataCollectionRootGuard;
    FMetadataFillBatch: Boolean;
    FTriggersEnabled: Boolean;

  strict private
    FDatabase: TSQLiteDatabase;
    FPreserveSeriesOnUpdate: Boolean;
    FBulkSavedCacheSize: Integer;
    FSourceDisplayNames: TStringList;
    FSourceGenres: Boolean;
    FCatalogLookup, FCatalogWrite, FCatalogCopyWrite, FCatalogOriginalCopyWrite, FCatalogPreferredWrite: TSQLiteQuery;
    function BookDisplaySource(const LibID: string; const DefaultName: string): string;

    procedure InternalLoadGenres;
    function ResolveGenreDraft(const Genre: TGenreData): TGenreData;
    procedure InternalUpdateField(const BookID: Integer; const UpdateSQL: string; const NewValue: string);
    function GetSeriesTitle(SeriesID: Integer): string;
    function GetRootGenre(const GenreCode: string): TGenreData;
    function FindOrCreateSeries(const Title: string; Cache: TImportCache): Integer; overload;
    function InsertAuthorIfMissing(const Author: TAuthorData): Integer; overload;
    function InsertAuthorIfMissing(const Author: TAuthorData; Cache: TImportCache): Integer; overload;
    function InternalInsertBook(BookRecord: TBookRecord; const CheckFileName: Boolean;
      const FullCheck: Boolean; Cache: TImportCache; PreferredID:Integer=0): Integer;
    procedure InternalRestoreLocalBooks(const Books:TArray<TLocalCatalogBook>; KeepIDs:Boolean);
    function IsFileNameConflict(const BookRecord: TBookRecord; const IncludeFolder: Boolean): Boolean;
    procedure InternalSetBookPublisherSeries(const BookKey: TBookKey;
      const Series: TBookSeries; const SourceKey: string; const Publisher: string = '';
      const ExpectedBook: PBookRecord = nil);

  private
    procedure EnsureSchemaCurrent;
    procedure EnsurePublisherSeriesSchema;
    procedure RememberSeriesTitle(SeriesID, TargetID: Integer);
    procedure EnsureTrigger(const Name, Definition: string);
  end;

implementation

uses
  {$IFDEF MHL_SQL_PROFILE}SQLiteProfile,{$ENDIF}
  Windows,
  Character,
  Generics.Collections,
  Variants,
  SQLite3,
  unit_CatalogContentDigest,
  DateUtils,
  Math,
  StrUtils,
  System.JSON,
  System.Hash,
  IOUtils,
  unit_Consts,
  unit_MHLArchiveHelpers,
  unit_Logger,
  unit_LibrarySourceID,
  unit_SearchUtils,
  unit_BookCompressionIndex,
  unit_CollectionPackingPublisher,
  dm_user,
  unit_Errors,
  unit_SQLiteUtils;

function SQLIntegerIDs(const IDs: TArray<Integer>): string;
var Seen: TDictionary<Integer, Boolean>; Builder: TStringBuilder;
begin
  if Length(IDs) > 1048576 then
    raise EArgumentOutOfRangeException.Create('Too many catalog IDs');
  Seen := TDictionary<Integer, Boolean>.Create;
  Builder := TStringBuilder.Create;
  try
    for var ID in IDs do
      if (ID > 0) and not Seen.ContainsKey(ID) then
      begin
        if Builder.Length > 0 then Builder.Append(',');
        Builder.Append(ID);
        Seen.Add(ID, True);
      end;
    // An empty restriction must never broaden to the whole collection.
    if Builder.Length = 0 then Result := '0' else Result := Builder.ToString;
  finally Builder.Free; Seen.Free; end;
end;

function OpenCollectionDatabase(const FileName,TempDirectory:string):TSQLiteDatabase;
begin
  Result:=TSQLiteDatabase.Create(FileName,True,False,TempDirectory);
  try
    if TempDirectory<>'' then Result.ExecSQL('PRAGMA temp_store=FILE');
  except Result.Free; raise; end;
end;

class procedure TBookCollection_SQLite.CreateCollection(
  const SystemData: ISystemData;
  const DBFileName: string;
  CollectionType: COLLECTION_TYPE;
  const GenresFileName: string;
  const TempDirectory: string;
  PreserveGenreList: Boolean
);
var
  ADatabase: TSQLiteDatabase;
  StringList: TStringList;
  StructureDDL: string;
  BookCollection: IBookCollection;
begin
  ADatabase := OpenCollectionDatabase(DBFileName,TempDirectory);
  try
    StringList := ReadResourceAsStringList('CreateCollectionDB_SQLite');
    try
      ADatabase.Start;
      try
        for StructureDDL in StringList do
        begin
          if Trim(StructureDDL) <> '' then
            ADatabase.ExecSQL(StructureDDL);
        end;
        ADatabase.Commit;
      except
        ADatabase.Rollback;
        raise;
      end;
    finally
      FreeAndNil(StringList);
    end;
  finally
    FreeAndNil(ADatabase);
  end;

  BookCollection := TBookCollection_SQLite.CreateTemp(DBFileName, SystemData,TempDirectory);
  BookCollection.BeginBulkOperation;
  try
    BookCollection.SetProperty(PROP_SCHEMA_VERSION, DATABASE_VERSION);
    BookCollection.SetProperty(PROP_CODE, CollectionType);
    BookCollection.SetProperty(PROP_CREATIONDATE, Now);

    BookCollection.LoadGenres(GenresFileName);
    BookCollection.SetProperty(PROP_GENRE_FILE, ExtractFileName(GenresFileName));
    if PreserveGenreList then
      BookCollection.SetProperty(PROP_SOURCE_GENRES, True);

    BookCollection.EndBulkOperation(True);
  except
    BookCollection.EndBulkOperation(False);
    raise;
  end;
end;

class function TBookCollection_SQLite.IsValidCollection(
  const DBFileName: string;
  out CollectionType: COLLECTION_TYPE
  ): Boolean;
const
  GET_SETTING_SQL = 'SELECT SettingValue FROM Settings WHERE SettingID = ?';
var
  FDatabase: TSQLiteDatabase;
begin
  try
    FDatabase := TSQLiteDatabase.Create(DBFileName);
    try
      Result := (DATABASE_VERSION = FDatabase.QuerySingleString(GET_SETTING_SQL, [PROP_SCHEMA_VERSION]));
      if Result then
      begin
        CollectionType := FDatabase.QuerySingleInt(GET_SETTING_SQL, [PROP_CODE]);
      end;
    finally
      FDatabase.Free;
    end;
  except
    Result := False;
  end;
end;

// Ленивое расширение схемы: GUID версии не меняем, поэтому старые сборки
// открывают мигрированную коллекцию, а старая коллекция добавляет колонки
// при первом открытии. Транзакция не нужна: каждый ALTER атомарен,
// а проверка существования колонки делает процедуру идемпотентной.
procedure TBookCollection_SQLite.EnsureTrigger(const Name, Definition: string);
begin
  if Trim(FDatabase.QuerySingleString('SELECT sql FROM sqlite_master WHERE type=''trigger'' AND name=?',[Name]))=Trim(Definition) then Exit;
  // Refresh legacy definitions once. A normal reopen must not mutate the
  // catalog, and interrupted replacement must retain the previous trigger.
  FDatabase.ExecSQL('SAVEPOINT homelib_trigger_refresh');
  try
    FDatabase.ExecSQL('DROP TRIGGER IF EXISTS "'+Name+'"');
    FDatabase.ExecSQL(Definition);
    FDatabase.ExecSQL('RELEASE SAVEPOINT homelib_trigger_refresh');
  except
    FDatabase.ExecSQL('ROLLBACK TO SAVEPOINT homelib_trigger_refresh');
    FDatabase.ExecSQL('RELEASE SAVEPOINT homelib_trigger_refresh');
    raise;
  end;
end;

procedure TBookCollection_SQLite.EnsureSchemaCurrent;
const
  NEW_COLUMNS: array [0 .. 4] of array [0 .. 1] of string = (
    ('Translators', 'VARCHAR(300) COLLATE MHL_SYSTEM_NOCASE'),
    ('Publisher',   'VARCHAR(200) COLLATE MHL_SYSTEM_NOCASE'),
    ('City',        'VARCHAR(100) COLLATE MHL_SYSTEM_NOCASE'),
    ('PubYear',     'INTEGER'),
    ('ISBN',        'VARCHAR(50)')
  );
var
  query: TSQLiteQuery;
  Existing: TStringList;
  i: Integer;
  SeriesListExists: Boolean;
begin
  Existing := TStringList.Create;
  try
    Existing.CaseSensitive := False;
    query := FDatabase.NewQuery('PRAGMA table_info(Books)');
    try
      query.Open;
      while not query.Eof do
      begin
        Existing.Add(query.FieldAsString(1)); // column 1 = name
        query.Next;
      end;
    finally
      FreeAndNil(query);
    end;

    for i := Low(NEW_COLUMNS) to High(NEW_COLUMNS) do
      if Existing.IndexOf(NEW_COLUMNS[i][0]) < 0 then
        FDatabase.ExecSQL(Format(
          'ALTER TABLE Books ADD COLUMN %s %s',
          [NEW_COLUMNS[i][0], NEW_COLUMNS[i][1]]
        ));

    SeriesListExists := FDatabase.QuerySingleInt(
      'SELECT COUNT(*) FROM sqlite_master ' +
      'WHERE type = ''table'' AND name = ''Series_List'''
    ) > 0;

    // INPX has only one SERIES field per row, so producers encode a book that
    // belongs to several series as several rows pointing to the same physical
    // archive entry. Keep one Books row and normalize those relationships here.
    // The legacy columns remain a primary-series mirror, which means an older
    // MyHomeLib build can still open the collection.
    FDatabase.ExecSQL(
      'CREATE TABLE IF NOT EXISTS Series_List (' +
      'BookID INTEGER NOT NULL, SeriesID INTEGER NOT NULL, SeqNumber INTEGER, ' +
      'IsPrimary INTEGER NOT NULL DEFAULT 0, OrdNum INTEGER NOT NULL DEFAULT 0, ' +
      'CONSTRAINT PKSeriesList PRIMARY KEY (BookID, SeriesID))'
    );
    FDatabase.ExecSQL(
      'CREATE INDEX IF NOT EXISTS IXSeriesList_SeriesID_BookID ' +
      'ON Series_List (SeriesID, BookID)'
    );
    if not SeriesListExists then
    begin
      // One-time migration. Do not rescan a multi-million-book collection at
      // every startup after the normalized table has been created.
      FDatabase.ExecSQL(
        'INSERT OR IGNORE INTO Series_List ' +
        '(BookID, SeriesID, SeqNumber, IsPrimary, OrdNum) ' +
        'SELECT BookID, SeriesID, SeqNumber, 1, 0 FROM Books ' +
        'WHERE SeriesID IS NOT NULL'
      );
    end;

    // Keep the legacy primary-series mirror and the normalized list aligned
    // even if this database is later edited by an older MyHomeLib build.
    EnsureTrigger('TRBooks_AI_Series',
      'CREATE TRIGGER TRBooks_AI_Series AFTER INSERT ON Books ' +
      'WHEN MHL_SERIES_TRIGGERS_ON() AND NEW.SeriesID IS NOT NULL BEGIN ' +
      'INSERT OR REPLACE INTO Series_List ' +
      '(BookID, SeriesID, SeqNumber, IsPrimary, OrdNum) ' +
      'VALUES (NEW.BookID, NEW.SeriesID, NEW.SeqNumber, 1, 0); END'
    );
    EnsureTrigger('TRBooks_AU_Series',
      'CREATE TRIGGER TRBooks_AU_Series AFTER UPDATE OF SeriesID, SeqNumber ON Books ' +
      'WHEN MHL_SERIES_TRIGGERS_ON() BEGIN ' +
      'UPDATE Series_List SET IsPrimary = 0 WHERE BookID = NEW.BookID; ' +
      'DELETE FROM Series_List WHERE BookID = NEW.BookID ' +
      'AND SeriesID = OLD.SeriesID AND OLD.SeriesID IS NOT NULL ' +
      'AND (NEW.SeriesID IS NULL OR OLD.SeriesID <> NEW.SeriesID); ' +
      'INSERT OR REPLACE INTO Series_List ' +
      '(BookID, SeriesID, SeqNumber, IsPrimary, OrdNum) ' +
      'SELECT NEW.BookID, NEW.SeriesID, NEW.SeqNumber, 1, 0 ' +
      'WHERE NEW.SeriesID IS NOT NULL; ' +
      'DELETE FROM Series WHERE SeriesID = OLD.SeriesID ' +
      'AND NOT EXISTS (SELECT 1 FROM Series_List sl ' +
      'WHERE sl.SeriesID = OLD.SeriesID); END'
    );

    EnsurePublisherSeriesSchema;
    FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS AuthorCatalogAliases (' +
      'LastName TEXT NOT NULL COLLATE MHL_SYSTEM_NOCASE, FirstName TEXT NOT NULL COLLATE MHL_SYSTEM_NOCASE, ' +
      'MiddleName TEXT NOT NULL COLLATE MHL_SYSTEM_NOCASE, AuthorID INTEGER NOT NULL, ' +
      'PRIMARY KEY(LastName,FirstName,MiddleName))');
    FDatabase.ExecSQL('CREATE INDEX IF NOT EXISTS IXAuthorCatalogAliases_AuthorID ON AuthorCatalogAliases(AuthorID)');
    FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS SeriesCatalogAliases (' +
      'Title TEXT NOT NULL PRIMARY KEY COLLATE MHL_SYSTEM_NOCASE, SeriesID INTEGER NOT NULL)');
    FDatabase.ExecSQL('CREATE INDEX IF NOT EXISTS IXSeriesCatalogAliases_SeriesID ON SeriesCatalogAliases(SeriesID)');
    FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS CatalogSourceBooks('
      + 'SourceKey TEXT NOT NULL PRIMARY KEY, BookID INTEGER NOT NULL)');
    FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS CatalogBookCopies('
      + 'SourceKey TEXT NOT NULL PRIMARY KEY, BookID INTEGER NOT NULL, '
      + 'SourceName TEXT, Root TEXT, Folder TEXT, FileName TEXT, Ext TEXT, '
      + 'InsideNo INTEGER, BookSize INTEGER, LibID TEXT)');
    FDatabase.ExecSQL('CREATE INDEX IF NOT EXISTS IXCatalogBookCopies_BookID ON CatalogBookCopies(BookID)');
    // The book-deletion trigger removes source mappings by BookID. SourceKey
    // is the table's primary key, so merged collections otherwise scan every
    // mapping for each removed book (millions of rows per deletion).
    FDatabase.ExecSQL('CREATE INDEX IF NOT EXISTS IXCatalogSourceBooks_BookID ON CatalogSourceBooks(BookID)');
    // Reference checks enumerate containers in SQLite and fetch only rows from
    // archives being changed, instead of decoding the whole library per batch.
    FDatabase.ExecSQL('CREATE INDEX IF NOT EXISTS IXBooks_DeletionFolder ON Books(Folder)');
    FDatabase.ExecSQL('CREATE INDEX IF NOT EXISTS IXCatalogBookCopies_DeletionFolder ON CatalogBookCopies(Root,Folder)');
    FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS CatalogPreferredSource('
      + 'BookID INTEGER NOT NULL PRIMARY KEY, SourceName TEXT NOT NULL)');

    // Replace the legacy cleanup trigger. It only inspected Books.SeriesID and
    // could delete a series still used as a secondary relationship.
    EnsureTrigger('TRBooks_BD',
      'CREATE TRIGGER TRBooks_BD BEFORE DELETE ON Books BEGIN ' +
      'DELETE FROM Genre_List WHERE BookID = OLD.BookID; ' +
      'DELETE FROM Author_List WHERE BookID = OLD.BookID; ' +
      'DELETE FROM CatalogBookCopies WHERE BookID = OLD.BookID; ' +
      'DELETE FROM CatalogPreferredSource WHERE BookID = OLD.BookID; ' +
      'DELETE FROM CatalogSourceBooks WHERE BookID = OLD.BookID; ' +
      'DELETE FROM Series WHERE SeriesID IN (' +
      'SELECT SeriesID FROM Series_List WHERE BookID = OLD.BookID) ' +
      'AND NOT EXISTS (SELECT 1 FROM Series_List sl ' +
      'WHERE sl.SeriesID = Series.SeriesID AND sl.BookID <> OLD.BookID); ' +
      'DELETE FROM Series_List WHERE BookID = OLD.BookID; ' +
      'END'
    );
  finally
    FreeAndNil(Existing);
  end;
end;

procedure TBookCollection_SQLite.EnsurePublisherSeriesSchema;
begin
  // Separate namespaces keep print publisher series distinct from author
  // cycles. These additions require no scan or change to the legacy schema ID.
  FDatabase.ExecSQL(
    'CREATE TABLE IF NOT EXISTS PublisherSeries (' +
    'SeriesID INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, ' +
    'SeriesTitle TEXT NOT NULL COLLATE MHL_SYSTEM_NOCASE UNIQUE, ' +
    'SearchSeriesTitle TEXT COLLATE NOCASE)');
  FDatabase.ExecSQL(
    'CREATE INDEX IF NOT EXISTS IXPublisherSeries_SearchTitle ' +
    'ON PublisherSeries (SearchSeriesTitle)');
  FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS PublisherSeriesCatalogAliases (' +
    'Title TEXT NOT NULL PRIMARY KEY COLLATE MHL_SYSTEM_NOCASE, SeriesID INTEGER NOT NULL)');
  FDatabase.ExecSQL('CREATE INDEX IF NOT EXISTS IXPublisherSeriesCatalogAliases_SeriesID ' +
    'ON PublisherSeriesCatalogAliases(SeriesID)');
  FDatabase.ExecSQL(
    'CREATE TABLE IF NOT EXISTS PublisherSeries_List (' +
    'BookID INTEGER NOT NULL, SeriesID INTEGER NOT NULL, ' +
    'SeqNumber INTEGER NOT NULL DEFAULT 0, OrdNum INTEGER NOT NULL DEFAULT 0, ' +
    'PRIMARY KEY (BookID, SeriesID))');
  FDatabase.ExecSQL(
    'CREATE INDEX IF NOT EXISTS IXPublisherSeriesList_SeriesID_BookID ' +
    'ON PublisherSeries_List (SeriesID, BookID)');
  FDatabase.ExecSQL(
    'CREATE TABLE IF NOT EXISTS PublisherSeries_Index (' +
    'BookID INTEGER NOT NULL PRIMARY KEY, SourceKey TEXT NOT NULL)');
  FDatabase.ExecSQL(
    'CREATE TRIGGER IF NOT EXISTS TRBooks_BD_PublisherSeriesIndex ' +
    'BEFORE DELETE ON Books BEGIN ' +
    'DELETE FROM PublisherSeries_Index WHERE BookID = OLD.BookID; END');
  EnsureTrigger('TRBooks_BD_PublisherSeries',
    'CREATE TRIGGER TRBooks_BD_PublisherSeries ' +
    'BEFORE DELETE ON Books BEGIN ' +
    'DELETE FROM PublisherSeries WHERE SeriesID IN (' +
    'SELECT SeriesID FROM PublisherSeries_List WHERE BookID = OLD.BookID) ' +
    'AND NOT EXISTS (SELECT 1 FROM PublisherSeries_List sl ' +
    'WHERE sl.SeriesID = PublisherSeries.SeriesID AND sl.BookID <> OLD.BookID) ' +
    'AND NOT EXISTS (SELECT 1 FROM PublisherSeriesCatalogAliases a WHERE a.SeriesID = PublisherSeries.SeriesID); ' +
    'DELETE FROM PublisherSeries_List WHERE BookID = OLD.BookID; END');
end;


{ TPublisherSeriesIndexIterator }

constructor TBookCollection_SQLite.TPublisherSeriesIndexIterator.Create(
  Collection: TBookCollection_SQLite);
const
  SQL =
    'SELECT b.BookID, b.Title, b.Folder, b.FileName, b.Ext, b.InsideNo, ' +
    'b.LibID, b.IsLocal, b.IsDeleted, p.SourceKey, b.BookSize, b.Rate, b.Progress, b.Lang, b.UpdateDate ' +
    'FROM Books b LEFT JOIN PublisherSeries_Index p ON p.BookID = b.BookID ' +
    'ORDER BY b.Folder, b.BookID';
begin
  inherited Create;
  FCollection := Collection;
  FCollectionID := Collection.CollectionID;
  if FCollectionID <> INVALID_COLLECTION_ID then
  begin
    FCollectionRoot := Collection.CollectionRoot;
    FCollectionName := Collection.CollectionDisplayName;
  end;
  FCount := Collection.FDatabase.QuerySingleInt('SELECT COUNT(*) FROM Books');
  FBooks := Collection.FDatabase.NewQuery(SQL);
  FBooks.Open;
end;

destructor TBookCollection_SQLite.TPublisherSeriesIndexIterator.Destroy;
begin
  FBooks.Free;
  inherited Destroy;
end;

function TBookCollection_SQLite.TPublisherSeriesIndexIterator.Next(
  out Book: TBookRecord; out IndexedSourceKey: string): Boolean;
begin
  Book.Clear;
  IndexedSourceKey := '';
  Result := not FBooks.Eof;
  if not Result then Exit;
  Book.NodeType := ntBookInfo;
  Book.BookKey := CreateBookKey(FBooks.FieldAsInt(0), FCollectionID);
  Book.Title := FBooks.FieldAsString(1);
  Book.Folder := FBooks.FieldAsString(2);
  Book.FileName := FBooks.FieldAsString(3);
  Book.FileExt := FBooks.FieldAsString(4);
  Book.InsideNo := FBooks.FieldAsInt(5);
  Book.LibID := FBooks.FieldAsString(6);
  if FBooks.FieldAsBoolean(7) then Include(Book.BookProps, bpIsLocal);
  if FBooks.FieldAsBoolean(8) then Include(Book.BookProps, bpIsDeleted);
  Book.CollectionRoot := FCollectionRoot;
  Book.CollectionName := FCollectionName;
  IndexedSourceKey := FBooks.FieldAsString(9);
  Book.Size := FBooks.FieldAsInt(10);
  Book.Rate := FBooks.FieldAsInt(11);
  Book.Progress := FBooks.FieldAsInt(12);
  Book.Lang := FBooks.FieldAsString(13);
  Book.Date := FBooks.FieldAsDateTime(14);
  FBooks.Next;
end;

function TBookCollection_SQLite.TPublisherSeriesIndexIterator.RecordCount: Integer;
begin
  Result := FCount;
end;


// Each ordered link cursor has one lookahead key. A missing or distant
// publisher-series link must not cost two SQLite calls for every book.
class function TBookCollection_SQLite.TBookIteratorImpl.LinkBookID(Query: TSQLiteQuery): Int64;
begin
  if Query.Eof then Exit(High(Int64));
  Result := Query.FieldAsInt(0);
end;

constructor TBookCollection_SQLite.TBookIteratorImpl.Create(
  Collection: TBookCollection_SQLite;
  SystemData: ISystemData;
  const Mode: TBookIteratorMode;
  const LoadMemos: Boolean;
  const FilterValue: PFilterValue;
  const SearchCriteria: TBookSearchCriteria
);
begin
  inherited Create;

  Assert(Assigned(Collection));
  Assert(Assigned(SystemData));

  FLoadMemos := LoadMemos;
  FMode := Mode;
  FExpandSearchSeries := False;
  if Mode = bmSearch then
    FExpandSearchSeries := not SearchCriteria.CollapseMultiSeriesResults;
  FSystemData := SystemData;
  FCollection := Collection;
  FCollectionID := FCollection.CollectionID;
  Assert(FCollectionID > 0);
  FCollectionRoot := FCollection.CollectionRoot;
  FCollectionName := FCollection.CollectionDisplayName;
  FCollection.FDatabase.BeginQueryBatch;
  FQueryBatchStarted := True;

  if Mode = bmSearch then
  begin
    Assert(not Assigned(FilterValue));
    PrepareSearchData(SearchCriteria);
  end
  else
    PrepareData(Mode, FilterValue, SearchCriteria);
  if Assigned(FAuthors) then
  begin
    FStreamAuthors := TDictionary<Integer, TStreamAuthor>.Create;
    SetLength(FStreamAuthorNullNames, 8);
    if ((Mode = bmAll) or FDirectSearch) and not FBooks.Eof and TryLoadAllAuthors then
    begin
      // The full list reuses author names across millions of relationships.
      // Read each bounded name once and scan only the covering link index.
      FreeAndNil(FAuthors);
      FAuthors := FCollection.FDatabase.NewQuery(
        'SELECT BookID,AuthorID FROM Author_List ORDER BY BookID,AuthorID');
      FAuthors.Open;
      FAllStreamAuthors := True;
    end;
    FPublisherSeries := FCollection.FDatabase.NewQuery(
      'SELECT sl.BookID,s.SeriesID,s.SeriesTitle,sl.SeqNumber FROM PublisherSeries_List sl ' +
      'JOIN PublisherSeries s ON s.SeriesID=sl.SeriesID ' +
      IfThen(FMatchedViewID <> '', 'WHERE sl.BookID IN (SELECT BookID FROM temp.MHLGenreMatches WHERE ViewID=' + QuotedStr(FMatchedViewID) + ') ', '') +
      'ORDER BY sl.BookID,sl.OrdNum,s.SeriesID');
    FPublisherSeries.Open;
    FAuthorBookID := LinkBookID(FAuthors);
    FGenreBookID := LinkBookID(FGenres);
    FPublisherBookID := LinkBookID(FPublisherSeries);
    if FDirectSearch or (Mode = bmAll) then
      FRootGenres := TDictionary<string, TGenreData>.Create;
  end;
end;

function TBookCollection_SQLite.TBookIteratorImpl.TryLoadAllAuthors: Boolean;
const
  MaxAuthors = 262144;
  MaxNameBytes = 16 * 1024 * 1024;
var
  Query: TSQLiteQuery;
  Author: TStreamAuthor;
  AuthorKey: Int64;
begin
  Result := False;
  // Bound both row and text storage before allocating Unicode names. Large
  // or unusual catalogues retain the existing joined stream and small cache.
  Query := FCollection.FDatabase.NewQuery(
    'SELECT COUNT(*),SUM(COALESCE(length(CAST(LastName AS BLOB)),0)+' +
    'COALESCE(length(CAST(FirstName AS BLOB)),0)+' +
    'COALESCE(length(CAST(MiddleName AS BLOB)),0)),MIN(AuthorID),MAX(AuthorID) FROM Authors');
  try
    Query.Open;
    if (Query.FieldAsInt(0) > MaxAuthors) or
      (Query.FieldAsInt(1) > MaxNameBytes) then Exit;
    // Dense positive IDs are common in INPX. Use the already bounded
    // names directly without rehashing or copying a record for each link.
    // Zero is reserved for an empty slot. Sparse IDs retain the dictionary.
    var MaxID := Query.FieldAsInt(3);
    if (Query.FieldAsInt(2) > 0) and (MaxID <= MaxAuthors) and
      (MaxID <= 2 * Query.FieldAsInt(0)) then
      SetLength(FIndexedAuthors, MaxID + 1)
    else
      FStreamAuthors.Capacity := Query.FieldAsInt(0);
  finally Query.Free; end;
  Query := FCollection.FDatabase.NewQuery(
    'SELECT AuthorID,LastName,FirstName,MiddleName FROM Authors');
  try
    Query.Open;
    while not Query.Eof do
    begin
      AuthorKey := Query.FieldAsInt(0);
      if (AuthorKey < Low(Integer)) or (AuthorKey > High(Integer)) or
        ((FIndexedAuthors <> nil) and ((AuthorKey <= 0) or (AuthorKey >= Length(FIndexedAuthors)))) then
      begin
        // An unrelated out-of-range ID must not break a previously readable
        // list merely because this optimization also examined unused authors.
        FStreamAuthors.Clear;
        FIndexedAuthors := nil;
        Exit;
      end;
      Author := Default(TStreamAuthor);
      Author.Data.AuthorID := Integer(AuthorKey);
      Author.Data.LastName := Query.FieldAsString(1);
      Author.Data.FirstName := Query.FieldAsString(2);
      Author.Data.MiddleName := Query.FieldAsString(3);
      Author.NullNames := Ord(Query.FieldIsNull(1)) or
        (Ord(Query.FieldIsNull(2)) shl 1) or (Ord(Query.FieldIsNull(3)) shl 2);
      if FIndexedAuthors <> nil then FIndexedAuthors[Author.Data.AuthorID] := Author
      else FStreamAuthors.Add(Author.Data.AuthorID, Author);
      Query.Next;
    end;
    Result := True;
  finally Query.Free; end;
end;

destructor TBookCollection_SQLite.TBookIteratorImpl.Destroy;
var SavedCancel: TSQLiteCancelCallback;
begin
  SavedCancel := SQLiteCancelCallback;
  SQLiteCancelCallback := nil;
  try
  FreeAndNil(FBooks);
  FreeAndNil(FAuthors);
  FreeAndNil(FGenres);
  FreeAndNil(FPublisherSeries);
  FreeAndNil(FCount);
  FreeAndNil(FRootGenres);
  FreeAndNil(FStreamAuthors);
  if FMatchedViewID <> '' then FCollection.FDatabase.ExecSQL(
    'DELETE FROM temp.MHLGenreMatches WHERE ViewID=' + QuotedStr(FMatchedViewID));
  finally
    if FQueryBatchStarted then FCollection.FDatabase.EndQueryBatch;
    SQLiteCancelCallback := SavedCancel;
  end;
  inherited Destroy;
end;

function TBookCollection_SQLite.BookDisplaySource(const LibID: string; const DefaultName: string): string;
var JSON, Item: TJSONValue; Values: TJSONArray; Obj: TJSONObject; ID: string;
begin
  Result := DefaultName;
  if IsLocalBookID(LibID) then Exit('Добавлено вручную');
  if not LibID.StartsWith('merged:') then Exit;
  if not Assigned(FSourceDisplayNames) then
  begin
    FSourceDisplayNames := TStringList.Create;
    JSON := TJSONObject.ParseJSONValue(VarToStr(GetProperty(PROP_CATALOG_SOURCES)));
    try
      if JSON is TJSONArray then
      begin
        Values := TJSONArray(JSON);
        for Item in Values do
          if Item is TJSONObject then
          begin
            Obj := TJSONObject(Item);
            FSourceDisplayNames.Values[Obj.GetValue<string>('id', '')] := Obj.GetValue<string>('name', '');
          end;
      end;
    finally JSON.Free; end;
  end;
  ID := Copy(LibID, 8, 38);
  Result := FSourceDisplayNames.Values[ID];
  if Result = '' then Result := 'Дополнительный источник';
end;

function TBookCollection_SQLite.TBookIteratorImpl.Next(out BookRecord: TBookRecord): Boolean;
var
  BookID: Integer;
  GenreCount: Integer;
  DateText: string;
  Author: TStreamAuthor;
  AuthorID, AuthorCount, AuthorPosition: Integer;
  CurrentAuthor: PStreamAuthor;
  {$IFDEF MHL_SQL_PROFILE}
  SampleStarted: Int64;
  procedure SampleMark(const Name: string);
  begin
    if SampleStarted=0 then Exit;
    RecordSQLiteProfile('iterator-sample','phase',Name,SampleStarted);
    SampleStarted:=SQLiteIteratorProfileClock;
  end;
  {$ENDIF}

  function CompareAuthors(const Left, Right: TAuthorData; LeftNull, RightNull: Byte): Integer;
    function CompareName(const LeftName, RightName: string; NullMask: Byte): Integer;
    begin
      if (LeftNull and NullMask) <> (RightNull and NullMask) then
        Exit(Ord((RightNull and NullMask) <> 0) - Ord((LeftNull and NullMask) <> 0));
      Result := CompareStringW(LOCALE_USER_DEFAULT, NORM_IGNORECASE,
        PWideChar(LeftName), Length(LeftName), PWideChar(RightName), Length(RightName)) - CSTR_EQUAL;
    end;
  begin
    Result := CompareName(Left.LastName, Right.LastName, 1);
    if Result = 0 then Result := CompareName(Left.FirstName, Right.FirstName, 2);
    if Result = 0 then Result := CompareName(Left.MiddleName, Right.MiddleName, 4);
  end;
begin
  Result := not FBooks.Eof;

  if Result then
  begin
    BookID := FBooks.FieldAsInt(0);
    {$IFDEF MHL_SQL_PROFILE}
    // Diagnose approximately one row in 512; no per-SQL-step timers.
    // Everything in this conditional is absent from ordinary Release builds.
    SampleStarted:=0;
    if (BookID and 511)=17 then SampleStarted:=SQLiteIteratorProfileClock;
    {$ENDIF}

    // The genre page may contain tens of thousands of books. Its iterator uses
    // three ordered result sets (books, authors and genres), avoiding several
    // new SQLite queries for every individual book.
    if Assigned(FAuthors) then
    begin
      if FExpandSearchSeries and (FLastStreamBook.BookKey.BookID = BookID) then
        BookRecord := FLastStreamBook
      else
      begin
      BookRecord.Clear;
      BookRecord.BookKey := CreateBookKey(BookID, FCollectionID);
      BookRecord.Title := FBooks.FieldAsString(1);
      BookRecord.Folder := FBooks.FieldAsSharedString(2, FRepeatedBookFields[2]);
      BookRecord.FileName := FBooks.FieldAsString(3);
      BookRecord.FileExt := FBooks.FieldAsSharedString(4, FRepeatedBookFields[4]);
      BookRecord.InsideNo := FBooks.FieldAsInt(5);
      if not FBooks.FieldIsNull(6) then
      begin
        BookRecord.SeriesID := FBooks.FieldAsInt(6);
        BookRecord.SeqNumber := FBooks.FieldAsInt(7);
        BookRecord.Series := FBooks.FieldAsSharedString(25, FRepeatedBookFields[25]);
      end;
      BookRecord.Size := FBooks.FieldAsInt(8);
      BookRecord.LibID := FBooks.FieldAsString(9);
      if FBooks.FieldAsBoolean(10) then
        Include(BookRecord.BookProps, bpIsDeleted);
      if FBooks.FieldAsBoolean(11) then
        Include(BookRecord.BookProps, bpIsLocal);
      // INPX dates commonly repeat across adjacent rows. Keep the existing
      // parser and its validation, but do not parse the same date per book.
      DateText := FBooks.FieldAsSharedString(12, FRepeatedBookFields[12]);
      if not FHasLastDate or (DateText <> FLastDateText) then
      begin
        FLastDateValue := TSQLiteQuery.ParseDateTime(DateText);
        FLastDateText := DateText;
        FHasLastDate := True;
      end;
      BookRecord.Date := FLastDateValue;
      BookRecord.Lang := FBooks.FieldAsSharedString(13, FRepeatedBookFields[13]);
      BookRecord.LibRate := FBooks.FieldAsInt(14);
      BookRecord.KeyWords := FBooks.FieldAsSharedString(15, FRepeatedBookFields[15]);
      BookRecord.Rate := FBooks.FieldAsInt(16);
      BookRecord.Progress := FBooks.FieldAsInt(17);
      if not FBooks.FieldIsNull(18) then
        Include(BookRecord.BookProps, bpHasReview);
      if FLoadMemos then
      begin
        BookRecord.Review := FBooks.FieldAsBlobString(18);
        BookRecord.Annotation := FBooks.FieldAsString(19);
      end;
      BookRecord.Translators := FBooks.FieldAsSharedString(20, FRepeatedBookFields[20]);
      BookRecord.Publisher := FBooks.FieldAsSharedString(21, FRepeatedBookFields[21]);
      BookRecord.City := FBooks.FieldAsSharedString(22, FRepeatedBookFields[22]);
      if not FBooks.FieldIsNull(23) then
        BookRecord.PubYear := FBooks.FieldAsInt(23);
      BookRecord.ISBN := FBooks.FieldAsString(24);
      {$IFDEF MHL_SQL_PROFILE}SampleMark('book fields');{$ENDIF}
      BookRecord.CollectionRoot := FCollectionRoot;
      // Resolve only sources belonging to the returned rows. Eagerly caching
      // this table used to load millions of unrelated names at the first book.
      if not FBooks.FieldIsNull(26) then BookRecord.CollectionName := FBooks.FieldAsSharedString(26, FRepeatedBookFields[26])
      else if (FLastSourcePrefix <> '') and BookRecord.LibID.StartsWith(FLastSourcePrefix) then
        BookRecord.CollectionName := FLastSourceName
      else
      begin
        BookRecord.CollectionName := FCollection.BookDisplaySource(BookRecord.LibID, FCollectionName);
        // Reuse only within this iterator. Independent lists keep independent
        // names, and reopening after source edits reads the current mapping.
        if (Length(BookRecord.LibID) >= 45) and BookRecord.LibID.StartsWith('merged:') then
        begin
          FLastSourcePrefix := Copy(BookRecord.LibID, 1, 45);
          FLastSourceName := BookRecord.CollectionName;
        end;
      end;

      {$IFDEF MHL_SQL_PROFILE}SampleMark('source name');{$ENDIF}
      // Ordered metadata may also contain deleted books omitted by FBooks.
      // Advance each stream to the current visible ID without another Books join.
      while FAuthorBookID < BookID do
      begin
        FAuthors.Next;
        FAuthorBookID := LinkBookID(FAuthors);
      end;
      while FAuthorBookID = BookID do
      begin
        AuthorID := FAuthors.FieldAsInt(1);
        CurrentAuthor := @Author;
        if FIndexedAuthors <> nil then
        begin
          if (AuthorID <= 0) or (AuthorID >= Length(FIndexedAuthors)) or
            (FIndexedAuthors[AuthorID].Data.AuthorID <> AuthorID) then
          begin
            FAuthors.Next;
            FAuthorBookID := LinkBookID(FAuthors);
            Continue;
          end;
          CurrentAuthor := @FIndexedAuthors[AuthorID];
        end
        else if not FStreamAuthors.TryGetValue(AuthorID, Author) then
        begin
          // Match the former INNER JOIN when a damaged catalogue contains a
          // dangling link. Never manufacture an empty author from that ID.
          if FAllStreamAuthors then
          begin
            FAuthors.Next;
            FAuthorBookID := LinkBookID(FAuthors);
            Continue;
          end;
          Author := Default(TStreamAuthor);
          Author.Data.AuthorID := AuthorID;
          Author.Data.LastName := FAuthors.FieldAsString(2);
          Author.Data.FirstName := FAuthors.FieldAsString(3);
          Author.Data.MiddleName := FAuthors.FieldAsString(4);
          Author.NullNames := Ord(FAuthors.FieldIsNull(2)) or
            (Ord(FAuthors.FieldIsNull(3)) shl 1) or (Ord(FAuthors.FieldIsNull(4)) shl 2);
          // Scope and bound this cache to one live iterator. Reopened views
          // always read current names; huge catalogues cannot grow it forever.
          if FStreamAuthors.Count >= 8192 then FStreamAuthors.Clear;
          FStreamAuthors.Add(AuthorID, Author);
        end;
        AuthorCount := Length(BookRecord.Authors);
        SetLength(BookRecord.Authors, AuthorCount + 1);
        if AuthorCount = Length(FStreamAuthorNullNames) then
          SetLength(FStreamAuthorNullNames, AuthorCount * 2);
        // Most books have one author. Sort only actual coauthors, using the
        // same Windows collation and NULL-first rules as the former SQL sort.
        AuthorPosition := AuthorCount;
        while (AuthorPosition > 0) and
          (CompareAuthors(CurrentAuthor^.Data, BookRecord.Authors[AuthorPosition - 1],
            CurrentAuthor^.NullNames, FStreamAuthorNullNames[AuthorPosition - 1]) < 0) do
        begin
          BookRecord.Authors[AuthorPosition] := BookRecord.Authors[AuthorPosition - 1];
          FStreamAuthorNullNames[AuthorPosition] := FStreamAuthorNullNames[AuthorPosition - 1];
          Dec(AuthorPosition);
        end;
        BookRecord.Authors[AuthorPosition] := CurrentAuthor^.Data;
        FStreamAuthorNullNames[AuthorPosition] := CurrentAuthor^.NullNames;
        FAuthors.Next;
        FAuthorBookID := LinkBookID(FAuthors);
      end;
      {$IFDEF MHL_SQL_PROFILE}SampleMark('authors');{$ENDIF}
      while FGenreBookID < BookID do
      begin
        FGenres.Next;
        FGenreBookID := LinkBookID(FGenres);
      end;
      while FGenreBookID = BookID do
      begin
        GenreCount := Length(BookRecord.Genres);
        SetLength(BookRecord.Genres, GenreCount + 1);
        FCollection.GetGenre(FGenres.FieldAsSharedString(1, FRepeatedGenre), BookRecord.Genres[GenreCount]);
        FGenres.Next;
        FGenreBookID := LinkBookID(FGenres);
      end;
      {$IFDEF MHL_SQL_PROFILE}SampleMark('genres');{$ENDIF}
      while FPublisherBookID < BookID do
      begin
        FPublisherSeries.Next;
        FPublisherBookID := LinkBookID(FPublisherSeries);
      end;
      while FPublisherBookID = BookID do
      begin
        TSeriesHelper.Add(BookRecord.PublisherSeries, FPublisherSeries.FieldAsInt(1),
          FPublisherSeries.FieldAsSharedString(2, FRepeatedPublisherSeries), FPublisherSeries.FieldAsInt(3), False);
        FPublisherSeries.Next;
        FPublisherBookID := LinkBookID(FPublisherSeries);
      end;
      BookRecord.PublisherSeriesKnown := True;
      if Length(BookRecord.Genres) > 0 then
      begin
        // Scope ancestry to this iterator. Unknown or invalid genres use
        // the collection's existing fallback, including broken parent links.
        var Code := BookRecord.Genres[0].GenreCode;
        if (FRootGenres = nil) or not FRootGenres.TryGetValue(Code, BookRecord.RootGenre) then
        begin
          BookRecord.RootGenre := FCollection.GetRootGenre(Code);
          if (FRootGenres <> nil) and (FRootGenres.Count < 4096) then
            FRootGenres.Add(Code, BookRecord.RootGenre);
        end;
      end;
      if FExpandSearchSeries then FLastStreamBook := BookRecord;
      {$IFDEF MHL_SQL_PROFILE}SampleMark('publisher and root genre');{$ENDIF}
      end;
    end
    else
    begin
      FCollection.GetBookRecord(CreateBookKey(BookID, FCollectionID), BookRecord, FLoadMemos);
      BookRecord.PublisherSeries := FCollection.GetBookPublisherSeries(BookRecord.BookKey);
      BookRecord.PublisherSeriesKnown := True;
    end;

    if FMode = bmByPublisherSeries then
      BookRecord.PublisherSeqNumber := FBooks.FieldAsInt(27);

    if FExpandSearchSeries then
    begin
      BookRecord.SeriesID := FBooks.FieldAsInt(27);
      if FBooks.FieldIsNull(27) then BookRecord.SeriesID := NO_SERIES_ID;
      BookRecord.SeqNumber := FBooks.FieldAsInt(28);
      BookRecord.Series := FBooks.FieldAsString(29);
    end
    else if FMode = bmBySeries then
    begin
      // Display the selected relationship; the primary card remains unchanged.
      BookRecord.SeriesID := FSelectedSeriesID;
      BookRecord.Series := FSelectedSeriesTitle;
      BookRecord.SeqNumber := FBooks.FieldAsInt(27);
    end;
    FBooks.Next;
    {$IFDEF MHL_SQL_PROFILE}SampleMark('next book');{$ENDIF}
  end;
end;

function TBookCollection_SQLite.TBookIteratorImpl.RecordCount: Integer;
begin
  Assert(Assigned(FCount), 'Calling RecordCount more than once!');

  FCount.Open;
  Result := FCount.FieldAsInt(0);
  FreeAndNil(FCount);
end;

procedure TBookCollection_SQLite.TBookIteratorImpl.PrepareData(
  const Mode: TBookIteratorMode;
  const FilterValue: PFilterValue;
  const SearchCriteria: TBookSearchCriteria
);
var
  Where: string;
  SQLRows: string;
  SQLCount: string;
  SQLAuthors: string;
  SQLGenres: string;
  MatchedBooksSQL: string;
  MemoFields, RelationFields, RelationJoin: string;
  MatchQuery: TSQLiteQuery;
  MatchID: TGUID;

  procedure SetParams(query: TSQLiteQuery; const Mode: TBookIteratorMode);
  begin
    case Mode of
      bmByGenre, bmByGenreRecursive:
      begin
        query.SetParam(':GenreCode', FilterValue^.ValueString);
      end;

      bmByAuthor:
      begin
        query.SetParam(':AuthorID', FilterValue^.ValueInt);
      end;

      bmBySeries, bmByPublisherSeries:
      begin
        query.SetParam(':SeriesID', FilterValue^.ValueInt);
      end;
    end;

    if Mode in [bmByGenre, bmByGenreRecursive, bmByAuthor, bmBySeries, bmByPublisherSeries] then
    begin
      if FCollection.GetHideDeleted then
        query.SetParam(':IsDeleted', False);

      if FCollection.GetShowLocalOnly then
        query.SetParam(':IsLocal', True);
    end;
  end;

begin
  Where := '';
  SQLAuthors := '';
  SQLGenres := '';

  case Mode of
    bmAll:
    begin
      SQLRows := 'SELECT BookID FROM Books';
    end;

    bmByGenre:
    begin
      Assert(Assigned(FilterValue));
      SQLRows := 'SELECT DISTINCT b.BookID FROM Genre_List gl INNER JOIN Books b ON gl.BookID = b.BookID ';
      AddToWhere(Where, 'gl.GenreCode = :GenreCode');
    end;

    bmByGenreRecursive:
    begin
      Assert(Assigned(FilterValue));
      SQLRows := 'SELECT DISTINCT b.BookID FROM Genre_List gl INNER JOIN Books b ON gl.BookID = b.BookID ';
      AddToWhere(Where, 'gl.GenreCode IN (WITH RECURSIVE descendants(GenreCode) AS (' +
        'SELECT GenreCode FROM Genres WHERE GenreCode = :GenreCode UNION ' +
        'SELECT g.GenreCode FROM Genres g JOIN descendants d ON g.ParentCode = d.GenreCode) ' +
        'SELECT GenreCode FROM descendants)');
    end;

    bmByAuthor:
    begin
      Assert(Assigned(FilterValue));
      SQLRows := 'SELECT b.BookID FROM Author_List al INNER JOIN Books b ON al.BookID = b.BookID ';
      AddToWhere(Where, 'al.AuthorID = :AuthorID ');
    end;

    bmBySeries:
    begin
      Assert(Assigned(FilterValue));
      SQLRows :=
        'SELECT b.BookID, sl.SeriesID, sl.SeqNumber ' +
        'FROM Series_List sl INNER JOIN Books b ON b.BookID = sl.BookID ';
      AddToWhere(Where, 'sl.SeriesID = :SeriesID ');
    end;

    bmByPublisherSeries:
    begin
      Assert(Assigned(FilterValue));
      SQLRows := 'SELECT b.BookID, sl.SeqNumber ' +
        'FROM PublisherSeries_List sl INNER JOIN Books b ON b.BookID = sl.BookID ';
      AddToWhere(Where, 'sl.SeriesID = :SeriesID ');
    end;

    else
      raise Exception.CreateFmt('Unexpected TBookIteratorMode: %d', [Ord(Mode)]);
  end;

  if Mode in [bmByGenre, bmByGenreRecursive, bmByAuthor, bmBySeries, bmByPublisherSeries] then
  begin
    if FCollection.GetHideDeleted then
      AddToWhere(Where, ' b.IsDeleted = :IsDeleted');

    if FCollection.GetShowLocalOnly then
      AddToWhere(Where, ' b.IsLocal = :IsLocal ');
  end;

  SQLRows := SQLRows + Where;
  if Mode in [bmAll, bmByGenre, bmByGenreRecursive, bmByAuthor, bmBySeries, bmByPublisherSeries] then
  begin
    MatchedBooksSQL := SQLRows;
    if Mode <> bmAll then
    begin
      // Separate membership rows belong to each iterator. Cleanup uses DELETE,
      // because DROP TABLE is blocked by any other active SQLite statement.
      CreateGUID(MatchID);
      FMatchedViewID := GUIDToString(MatchID);
      MatchQuery := FCollection.FDatabase.NewQuery('INSERT INTO temp.MHLGenreMatches ' +
        'SELECT ' + QuotedStr(FMatchedViewID) + ', BookID FROM (' + MatchedBooksSQL + ')');
      try SetParams(MatchQuery, Mode); MatchQuery.Open; finally MatchQuery.Free; end;
      MatchedBooksSQL := 'SELECT BookID FROM temp.MHLGenreMatches WHERE ViewID=' + QuotedStr(FMatchedViewID);
    end;
    SQLCount := 'SELECT COUNT(*) FROM (' + MatchedBooksSQL + ') ROWS ';
    RelationFields := '';
    RelationJoin := '';
    if Mode in [bmBySeries, bmByPublisherSeries] then
    begin
      RelationFields := ',selected.SeqNumber';
      if Mode = bmBySeries then
      begin
        FSelectedSeriesID := FilterValue^.ValueInt;
        FSelectedSeriesTitle := FCollection.GetSeriesTitle(FSelectedSeriesID);
        RelationJoin := 'JOIN Series_List selected ON selected.BookID=b.BookID AND selected.SeriesID=';
      end
      else
        RelationJoin := 'JOIN PublisherSeries_List selected ON selected.BookID=b.BookID AND selected.SeriesID=';
      RelationJoin := RelationJoin + IntToStr(FilterValue^.ValueInt) + ' ';
    end;

    if FLoadMemos then
      MemoFields := 'b.Review, b.Annotation, '
    else
      MemoFields :=
        'CASE WHEN b.Review IS NULL THEN NULL ELSE 1 END, NULL, ';

    SQLRows :=
      'SELECT b.BookID, ' +
      'b.Title, b.Folder, b.FileName, b.Ext, b.InsideNo, ' +
      'b.SeriesID, b.SeqNumber, b.BookSize, b.LibID, ' +
      'b.IsDeleted, b.IsLocal, b.UpdateDate, b.Lang, b.LibRate, ' +
      'b.KeyWords, b.Rate, b.Progress, ' + MemoFields +
      'b.Translators, b.Publisher, b.City, b.PubYear, b.ISBN, ' +
      's.SeriesTitle, preferred.SourceName' + RelationFields + ' ' +
      'FROM Books b LEFT JOIN CatalogPreferredSource preferred ON preferred.BookID=b.BookID ' +
      'LEFT JOIN Series s ON s.SeriesID = b.SeriesID ' + RelationJoin +
      'WHERE b.BookID IN (' + MatchedBooksSQL + ') ORDER BY b.BookID';

    SQLAuthors :=
      'SELECT al.BookID, a.AuthorID, a.LastName, a.FirstName, a.MiddleName ' +
      'FROM Author_List al INNER JOIN Authors a ON a.AuthorID = al.AuthorID ' +
      'WHERE al.BookID IN (' + MatchedBooksSQL + ') ' +
      'ORDER BY al.BookID, al.AuthorID';

    SQLGenres :=
      'SELECT gl.BookID, gl.GenreCode FROM Genre_List gl ' +
      'WHERE gl.BookID IN (' + MatchedBooksSQL + ') ' +
      'ORDER BY gl.BookID, gl.GenreCode';
    if Mode = bmAll then
    begin
      SQLCount := 'SELECT COUNT(*) FROM Books';
      SQLRows := StringReplace(SQLRows, 'WHERE b.BookID IN (' + MatchedBooksSQL + ') ', '', []);
      SQLAuthors := StringReplace(SQLAuthors, 'WHERE al.BookID IN (' + MatchedBooksSQL + ') ', '', []);
      SQLGenres := StringReplace(SQLGenres, 'WHERE gl.BookID IN (' + MatchedBooksSQL + ') ', '', []);
    end;
  end
  else
    SQLCount := 'SELECT COUNT(*) FROM (' + SQLRows + ') ROWS ';

  FCount := FCollection.FDatabase.NewQuery(SQLCount);
  if FMatchedViewID = '' then SetParams(FCount, Mode);

  FBooks := FCollection.FDatabase.NewQuery(SQLRows);
  try
    if FMatchedViewID = '' then SetParams(FBooks, Mode);
    FBooks.Open;

    if Mode in [bmAll, bmByGenre, bmByGenreRecursive, bmByAuthor, bmBySeries, bmByPublisherSeries] then
    begin
      FAuthors := FCollection.FDatabase.NewQuery(SQLAuthors);
      if FMatchedViewID = '' then SetParams(FAuthors, Mode);
      FAuthors.Open;

      FGenres := FCollection.FDatabase.NewQuery(SQLGenres);
      if FMatchedViewID = '' then SetParams(FGenres, Mode);
      FGenres.Open;
    end;
  except
    FreeAndNil(FBooks);
    FreeAndNil(FAuthors);
    FreeAndNil(FGenres);
    raise;
  end;
end;

function PrepareISBNQuery(const Value: string; Mode: TSearchQueryMode): string;
var Text: string; Quoted: Boolean; Quote, C: Char;
begin
  Text:=Trim(AnsiUpperCase(Value)); Result:=''; if Text='' then Exit;
  if Mode=sqmText then
    Exit(PrepareSearchQuery(Text.Replace('-','').Replace(' ','').Replace(#9,'').Replace(#160,''),
      True,Mode));
  // Ordinary pasted ISBN is a literal, including any accidental punctuation.
  // In an advanced expression normalize only literals, never operator spaces.
  if (Mode=sqmLegacy) and not CharInSet(Text[1],['=','<','>','(']) and not Text.StartsWith('LIKE ') and
    not Text.StartsWith('NOT ') then
    Exit('LIKE '+QuotedStr('%'+Text.Replace('-','').Replace(' ','').Replace(#9,'').Replace(#160,'')+'%'));
  Quoted:=False; Quote:=#0;
  for C in Text do
  begin
    if not Quoted then
    begin
      if CharInSet(C,[#34,#39]) then begin Quoted:=True; Quote:=C; end;
    end
    else if C=Quote then Quoted:=False
    else if CharInSet(C,['-',' ',#9,#160]) then Continue;
    Result:=Result+C;
  end;
  Result:=PrepareSearchQuery(Result,True,Mode);
end;

function PrepareLiteralTextFilter(const Column, Value: string): string;
var Text: string; Pattern: TStringBuilder; C: Char;
begin
  Text:=Trim(AnsiUpperCase(Value));
  if Text='' then Exit('');
  Pattern:=TStringBuilder.Create;
  try
    Pattern.Append('*');
    for C in Text do
      case C of
        // Normalized search columns are already uppercase. Match both spellings without
        // allocating two REPLACE results for every title in the collection.
        'Е','Ё': Pattern.Append('[ЕЁ]');
        '*': Pattern.Append('[*]');
        '?': Pattern.Append('[?]');
        '[': Pattern.Append('[[]');
      else Pattern.Append(C);
      end;
    Pattern.Append('*');
    Result:='('+Column+' GLOB '+QuotedStr(Pattern.ToString)+')';
  finally Pattern.Free; end;
end;

procedure TBookCollection_SQLite.TBookIteratorImpl.PrepareSearchData(const SearchCriteria: TBookSearchCriteria);
const
  SQL_START_STR = 'SELECT DISTINCT b.BookID ';
  DT_FORMAT = 'yyyy-mm-dd';
var
  FilterString, TitleFilterString, TitleBoundaryFilter: string;
  SeriesFilterString: string;
  SQLRows: string;
  SQLCount: string;
  MatchedBooksSQL: string;
  MemoFields, VisibilityWhere: string;
  MatchID: TGUID;
  MatchQuery: TSQLiteQuery;
  LookupValue, LookupSQL, SelectedPublisher: string;
begin
  SQLRows := '';
  SeriesFilterString := '';
  TitleBoundaryFilter := '';

  try
    FilterString := '';
    if SearchCriteria.FullName <> '' then
    begin
      AddToFilter('a.SearchName ',
      PrepareSearchQuery(SearchCriteria.FullName, True, SearchCriteria.QueryMode),
        False, FilterString);
      if FilterString <> '' then
      begin
        FilterString := SQL_START_STR +
          ' FROM Authors a INNER JOIN Author_List b ON (a.AuthorID = b.AuthorID) WHERE '
          + FilterString;

        SQLRows := SQLRows + FilterString;
      end;
    end;

    if SearchCriteria.FavoriteAuthorsOnly then
    begin
      if SQLRows <> '' then SQLRows := SQLRows + ' INTERSECT ';
      SQLRows := SQLRows + 'SELECT DISTINCT al.BookID FROM Author_List al ' +
        'INDEXED BY IXAuthorList_AuthorID_BookID WHERE al.AuthorID IN (' +
        SQLIntegerIDs(SearchCriteria.FavoriteAuthorIDs) + ')';
    end;
    if SearchCriteria.NotesOnly then
    begin
      if SQLRows<>'' then SQLRows:=SQLRows+' INTERSECT ';
      SQLRows:=SQLRows+SQL_START_STR+'FROM Books b WHERE b.BookID IN ('+
        SQLIntegerIDs(SearchCriteria.NoteBookIDs)+')';
    end;
    if SearchCriteria.RestrictBookIDs then
    begin
      if SQLRows <> '' then SQLRows := SQLRows + ' INTERSECT ';
      SQLRows := SQLRows + SQL_START_STR + 'FROM Books b WHERE b.BookID IN (' +
        SQLIntegerIDs(SearchCriteria.BookIDs) + ')';
    end;

    FilterString := '';
    if SearchCriteria.Series <> '' then
    begin
      AddToFilter('s.SearchSeriesTitle', PrepareSearchQuery(SearchCriteria.Series, True, SearchCriteria.QueryMode), False, FilterString);
      SeriesFilterString := FilterString;

      if FilterString <> '' then
      begin
        FilterString := SQL_START_STR +
          ' FROM Series s JOIN Series_List sl ON sl.SeriesID = s.SeriesID ' +
          'JOIN Books b ON b.BookID = sl.BookID WHERE ' + FilterString;
              if SQLRows <> '' then
          SQLRows := SQLRows + ' INTERSECT ';

        SQLRows := SQLRows + FilterString;
      end;
    end;

    FilterString := '';
    if (SearchCriteria.Genre <> '') then
    begin
      FilterString := SQL_START_STR +
        ' FROM Genre_List g JOIN Books b ON b.BookID = g.BookID WHERE (' +
       SearchCriteria.Genre + ')';

      if SQLRows <> '' then
        SQLRows := SQLRows + ' INTERSECT ';

      SQLRows := SQLRows + FilterString;
    end;

    TitleFilterString:='';
    if SearchCriteria.QueryMode=sqmText then
      TitleFilterString:=PrepareLiteralTextFilter('titlematch.SearchTitle',SearchCriteria.Title)
    else
      AddToFilter('titlematch.SearchTitle', PrepareSearchQuery(SearchCriteria.Title, True, SearchCriteria.QueryMode), False, TitleFilterString);
    if SearchCriteria.ExactTitle<>'' then
    begin
      if TitleFilterString<>'' then TitleFilterString:=TitleFilterString+' AND ';
      TitleFilterString:=TitleFilterString+'(titlematch.SearchTitle='+QuotedStr(AnsiUpperCase(SearchCriteria.ExactTitle))+')';
    end;
    if Length(SearchCriteria.ExactTitles)>0 then
    begin
      LookupSQL := '';
      for LookupValue in SearchCriteria.ExactTitles do
      begin
        if LookupSQL<>'' then LookupSQL:=LookupSQL+',';
        LookupSQL:=LookupSQL+QuotedStr(AnsiUpperCase(LookupValue));
      end;
      if TitleFilterString<>'' then TitleFilterString:=TitleFilterString+' AND ';
      TitleFilterString:=TitleFilterString+'(titlematch.SearchTitle IN ('+LookupSQL+'))';
    end;
    FilterString := '';
    // Search the existing narrow title index first. Combining a leading-wildcard
    // title with IsDeleted otherwise makes SQLite walk every wide Books row.
    // The IN boundary keeps the title-only scan covering, then checks only hits.
    if TitleFilterString<>'' then
    begin
      FilterString:='b.BookID IN (SELECT titlematch.BookID FROM Books titlematch WHERE '+TitleFilterString+')';
      TitleBoundaryFilter:=FilterString;
    end;
    AddToFilter('b.SearchAnnotation', PrepareSearchQuery(SearchCriteria.Annotation, True, SearchCriteria.QueryMode), False, FilterString);
    // Publisher is already stored metadata; do not read book files during search.
    // SQLite's native UPPER only maps ASCII, so use our Windows Unicode mapping.
    if SearchCriteria.PublisherExact then
    begin
      SelectedPublisher := PublisherSearchKey(SearchCriteria.Publisher);
      if FilterString <> '' then FilterString := FilterString + ' AND ';
      FilterString := FilterString + SQL_PUBLISHER_KEY + ' = :ExactPublisher';
    end
    else
      AddToFilter('MHL_UPPER(b.Publisher)', PrepareSearchQuery(SearchCriteria.Publisher, True, SearchCriteria.QueryMode), False, FilterString);
    AddToFilter('MHL_UPPER(b.Translators)', PrepareSearchQuery(SearchCriteria.Translators, True, SearchCriteria.QueryMode), False, FilterString);
    AddToFilter('MHL_UPPER(b.City)', PrepareSearchQuery(SearchCriteria.City, True, SearchCriteria.QueryMode), False, FilterString);
    AddToFilter('b.PubYear', PrepareQuery(SearchCriteria.PubYear, False, False), False, FilterString);
    // ISBN punctuation is presentation, including non-breaking spaces. Keep
    // the expression parser for exact matches and OR/AND as in other fields.
    AddToFilter('MHL_UPPER(REPLACE(REPLACE(REPLACE(REPLACE(b.ISBN,''-'',''''),'' '',''''),CHAR(9),''''),CHAR(160),''''))',
      PrepareISBNQuery(SearchCriteria.ISBN, SearchCriteria.QueryMode), False, FilterString);
    if Length(SearchCriteria.LibraryIDs)>0 then
    begin
      LookupSQL := '';
      for LookupValue in SearchCriteria.LibraryIDs do
      begin
        if LookupSQL<>'' then LookupSQL:=LookupSQL+',';
        LookupSQL:=LookupSQL+QuotedStr(LookupValue);
      end;
      if FilterString<>'' then FilterString:=FilterString+' AND ';
      FilterString:=FilterString+'(b.LibID IN ('+LookupSQL+'))';
    end;
    if (SearchCriteria.QueryMode=sqmText) and (Trim(SearchCriteria.FileName)<>'') then
    begin
      if FilterString<>'' then FilterString:=FilterString+' AND ';
      FilterString:=FilterString+'b.BookID IN (SELECT fieldmatch.BookID FROM Books fieldmatch WHERE '+
        PrepareLiteralTextFilter('fieldmatch.SearchFileName',SearchCriteria.FileName)+')';
    end
    else AddToFilter('b.SearchFileName', PrepareSearchQuery(SearchCriteria.FileName, True, SearchCriteria.QueryMode), False, FilterString);
    AddToFilter('b.SearchFolder', PrepareSearchQuery(SearchCriteria.Folder, True, SearchCriteria.QueryMode), False, FilterString);
    if (SearchCriteria.QueryMode=sqmText) and (Trim(SearchCriteria.FileExt)<>'') then
    begin
      if FilterString<>'' then FilterString:=FilterString+' AND ';
      FilterString:=FilterString+'b.BookID IN (SELECT fieldmatch.BookID FROM Books fieldmatch WHERE '+
        PrepareLiteralTextFilter('fieldmatch.SearchExt',SearchCriteria.FileExt)+')';
    end
    else AddToFilter('b.SearchExt', PrepareSearchQuery(SearchCriteria.FileExt, True, SearchCriteria.QueryMode), False, FilterString);
    AddToFilter('b.SearchLang', PrepareQuery(SearchCriteria.Lang, True, False), False, FilterString);
    AddToFilter('b.LibRate', PrepareQuery(SearchCriteria.LibRate, False, False), False, FilterString);
    AddToFilter('b.SearchKeyWords', PrepareSearchQuery(SearchCriteria.KeyWord, True, SearchCriteria.QueryMode), False, FilterString);
    if SearchCriteria.DateIdx = -1 then
      AddToFilter('b.UpdateDate', PrepareQuery(SearchCriteria.DateText, False), False, FilterString)
    else
      case SearchCriteria.DateIdx of
        // Indices are persisted by cbDate: today, 3 days, week, 2 weeks, month, 3 months.
        0: AddToFilter('b.UpdateDate', Format('> "%s"', [FormatDateTime(DT_FORMAT, IncDay(Now, -1))]), False, FilterString);
        1: AddToFilter('b.UpdateDate', Format('> "%s"', [FormatDateTime(DT_FORMAT, IncDay(Now, -3))]), False, FilterString);
        2: AddToFilter('b.UpdateDate', Format('> "%s"', [FormatDateTime(DT_FORMAT, IncDay(Now, -7))]), False, FilterString);
        3: AddToFilter('b.UpdateDate', Format('> "%s"', [FormatDateTime(DT_FORMAT, IncDay(Now, -14))]), False, FilterString);
        4: AddToFilter('b.UpdateDate', Format('> "%s"', [FormatDateTime(DT_FORMAT, IncMonth(Now, -1))]), False, FilterString);
        5: AddToFilter('b.UpdateDate', Format('> "%s"', [FormatDateTime(DT_FORMAT, IncMonth(Now, -3))]), False, FilterString);
        SEARCH_DATE_LAST_CATALOG_UPDATE:
          begin
            if FilterString<>'' then FilterString:=FilterString+' AND ';
            if FCollection.HasLastCatalogUpdate then
              FilterString:=FilterString+'b.BookID IN (SELECT BookID FROM LastInpxBooks)'
            else
              FilterString:=FilterString+'0=1';
          end;
      end;

    case SearchCriteria.DownloadedIdx of
      1: AddToFilter('b.IsLocal ', '= 1', False, FilterString);
      2: AddToFilter('b.IsLocal ', '= 0', False, FilterString);
    end;

    // An unfiltered search streams the catalogue with the chosen visibility.
    // Keep more selective or compound searches materialized.
    FDirectSearch := (SQLRows = '') and (FilterString = '') and not SearchCriteria.Readed;
    if SearchCriteria.Deleted then
      AddToFilter('b.IsDeleted ', '= 0', False, FilterString);

    if SearchCriteria.Readed then
     AddToFilter('b.Progress ', '> 0', False, FilterString);

    if FilterString <> '' then
    begin
      if SQLRows <> '' then
        SQLRows := SQLRows + ' INTERSECT ';
      // Title-only ordinary searches can stay entirely within the covering
      // title index; additional book predicates still use the ID boundary.
      if (SearchCriteria.QueryMode=sqmText) and (TitleBoundaryFilter<>'') and
        (FilterString=TitleBoundaryFilter) then
        SQLRows:=SQLRows+'SELECT DISTINCT titlematch.BookID FROM Books titlematch WHERE '+TitleFilterString
      else
        SQLRows := SQLRows + SQL_START_STR + ' FROM Books b WHERE ' + FilterString;
    end;
  except
    on E: Exception do
      raise Exception.Create(rstrFilterParamError);
  end;

  VisibilityWhere := '';
  if SearchCriteria.Deleted then VisibilityWhere := 'WHERE b.IsDeleted=0 ';

  // The current compact mode returns one row per physical book. The optional
  // classic mode expands those matched IDs back through Series_List so a book
  // linked to several series appears once for every relationship, without
  // duplicating the book itself in the database.
  begin
    // An unrestricted search can return the whole library. Read its metadata
    // in ordered streams instead of opening several new queries for every book.
    MatchedBooksSQL:='';
    if not FDirectSearch then
    begin
      CreateGUID(MatchID);
      FMatchedViewID := GUIDToString(MatchID);
      MatchQuery := FCollection.FDatabase.NewQuery('INSERT INTO temp.MHLGenreMatches SELECT ' +
        QuotedStr(FMatchedViewID) + ', BookID FROM (' + SQLRows + ')');
      try
        if SearchCriteria.PublisherExact then MatchQuery.SetParam(':ExactPublisher', SelectedPublisher);
        MatchQuery.Open;
      finally MatchQuery.Free; end;
      MatchedBooksSQL := 'SELECT BookID FROM temp.MHLGenreMatches WHERE ViewID=' + QuotedStr(FMatchedViewID);
    end;
    if FLoadMemos then MemoFields := 'b.Review, b.Annotation, '
    else MemoFields := 'CASE WHEN b.Review IS NULL THEN NULL ELSE 1 END, NULL, ';
    SQLRows := 'SELECT b.BookID,b.Title,b.Folder,b.FileName,b.Ext,b.InsideNo,' +
      'b.SeriesID,b.SeqNumber,b.BookSize,b.LibID,b.IsDeleted,b.IsLocal,b.UpdateDate,b.Lang,b.LibRate,' +
      'b.KeyWords,b.Rate,b.Progress,' + MemoFields +
      'b.Translators,b.Publisher,b.City,b.PubYear,b.ISBN,primaryseries.SeriesTitle,preferred.SourceName ';
    if FExpandSearchSeries then
      SQLRows := SQLRows + ',sl.SeriesID,sl.SeqNumber,s.SeriesTitle ';
    SQLRows := SQLRows + 'FROM Books b LEFT JOIN CatalogPreferredSource preferred ON preferred.BookID=b.BookID ' +
      'LEFT JOIN Series primaryseries ON primaryseries.SeriesID=b.SeriesID ';
    if FExpandSearchSeries then
      SQLRows := SQLRows + 'LEFT JOIN Series_List sl ON sl.BookID=b.BookID LEFT JOIN Series s ON s.SeriesID=sl.SeriesID ';
    if FDirectSearch then SQLRows := SQLRows + VisibilityWhere
    else SQLRows := SQLRows + 'WHERE b.BookID IN (' + MatchedBooksSQL + ') ';
    if FExpandSearchSeries and (SeriesFilterString <> '') then
      SQLRows := SQLRows + 'AND (' + SeriesFilterString + ') ';
    SQLRows := SQLRows + 'ORDER BY b.BookID';
    if FExpandSearchSeries then SQLRows := SQLRows + ',sl.IsPrimary DESC,sl.OrdNum,sl.SeriesID';
    if FDirectSearch then
    begin
      // Books already determines visibility. Scan the ordered relationship
      // indexes once, skipping omitted IDs in Next rather than joining Books
      // again for every author and genre of the complete catalogue.
      FAuthors:=FCollection.FDatabase.NewQuery(
        'SELECT al.BookID,a.AuthorID,a.LastName,a.FirstName,a.MiddleName FROM Author_List al ' +
        'JOIN Authors a ON a.AuthorID=al.AuthorID ORDER BY al.BookID,al.AuthorID');
      FGenres:=FCollection.FDatabase.NewQuery(
        'SELECT gl.BookID,gl.GenreCode FROM Genre_List gl ORDER BY gl.BookID,gl.GenreCode');
    end
    else
    begin
    FAuthors := FCollection.FDatabase.NewQuery(
      'SELECT al.BookID,a.AuthorID,a.LastName,a.FirstName,a.MiddleName FROM Author_List al ' +
      'JOIN Authors a ON a.AuthorID=al.AuthorID WHERE al.BookID IN (' + MatchedBooksSQL +
      ') ORDER BY al.BookID,al.AuthorID');
    FGenres := FCollection.FDatabase.NewQuery('SELECT gl.BookID,gl.GenreCode FROM Genre_List gl ' +
      'WHERE gl.BookID IN (' + MatchedBooksSQL + ') ORDER BY gl.BookID,gl.GenreCode');
    end;
  end;

  // Counts do not need full book metadata or an ordered result set.
  SQLCount := 'SELECT COUNT(*) FROM temp.MHLGenreMatches WHERE ViewID=' + QuotedStr(FMatchedViewID);
  if FDirectSearch then
  begin
    SQLCount:='SELECT COUNT(*) FROM Books b ';
    if FExpandSearchSeries then SQLCount:=SQLCount+'LEFT JOIN Series_List sl ON sl.BookID=b.BookID ';
    SQLCount := SQLCount + VisibilityWhere;
  end
  else if FExpandSearchSeries then
  begin
    SQLCount := 'SELECT COUNT(*) FROM temp.MHLGenreMatches m LEFT JOIN Series_List sl ON sl.BookID=m.BookID ';
    if SeriesFilterString <> '' then
      SQLCount := SQLCount + 'LEFT JOIN Series s ON s.SeriesID=sl.SeriesID ';
    SQLCount := SQLCount + 'WHERE m.ViewID=' + QuotedStr(FMatchedViewID);
    if SeriesFilterString <> '' then SQLCount := SQLCount + ' AND (' + SeriesFilterString + ')';
  end;
  FCount := FCollection.FDatabase.NewQuery(SQLCount);

  FBooks := FCollection.FDatabase.NewQuery(SQLRows);
  FBooks.Open;
  if Assigned(FAuthors) then FAuthors.Open;
  if Assigned(FGenres) then FGenres.Open;
end;


constructor TBookCollection_SQLite.TAuthorIteratorImpl.CreateFavorite(
  Collection: TBookCollection_SQLite; SystemData: ISystemData;
  const AuthorIDs: TArray<Integer>);
begin
  inherited Create;
  Assert(Assigned(Collection)); Assert(Assigned(SystemData));
  FSystemData := SystemData;
  FCollection := Collection;
  FCollectionID := FCollection.CollectionID;
  FRestrictAuthorIDs := True;
  FRestrictedAuthorIDs := Copy(AuthorIDs);
  PrepareData(amFullFilter, nil);
end;

constructor TBookCollection_SQLite.TAuthorIteratorImpl.Create(
  Collection: TBookCollection_SQLite;
  SystemData: ISystemData;
  const Mode: TAuthorIteratorMode;
  const FilterValue: PFilterValue
);
begin
  inherited Create;

  Assert(Assigned(Collection));
  Assert(Assigned(SystemData));

  FSystemData := SystemData;
  FCollection := Collection;
  FCollectionID := FCollection.CollectionID;
  Assert(FCollectionID > 0);

  PrepareData(Mode, FilterValue);
end;

destructor TBookCollection_SQLite.TAuthorIteratorImpl.Destroy;
begin
  FreeAndNil(FAuthors);
  FreeAndNil(FCount);

  inherited Destroy;
end;

function TBookCollection_SQLite.TAuthorIteratorImpl.Next(out AuthorData: TAuthorData): Boolean;
begin
  // The first step can sort or aggregate. Run it on the consuming thread.
  if not FOpened then
  begin
    FAuthors.Open;
    FOpened := True;
  end;
  Result := not FAuthors.Eof;

  if Result then
  begin
    AuthorData.AuthorID := FAuthors.FieldAsInt(0);
    AuthorData.LastName := FAuthors.FieldAsString(1);
    AuthorData.FirstName := FAuthors.FieldAsString(2);
    AuthorData.MiddleName := FAuthors.FieldAsString(3);
    AuthorData.BookCount := 0;
    if FAuthors.ColCount > 4 then AuthorData.BookCount := FAuthors.FieldAsInt(4);

    FAuthors.Next;
  end;
end;

function TBookCollection_SQLite.TAuthorIteratorImpl.RecordCount: Integer;
begin
  Assert(Assigned(FCount), 'Calling RecordCount more than once!');

  FCount.Open;
  Result := FCount.FieldAsInt(0);
  FreeAndNil(FCount);
end;

function VisibleSelectorCounts(const LinkTable, KeyColumn, BookWhere: string): string;
begin
  // Start with eligible books so the catalogue is read in BookID order.
  Result := 'WITH BookCounts AS MATERIALIZED (' +
    'SELECT l.' + KeyColumn + ' AS ItemID, COUNT(*) AS BookCount FROM Books b ' +
    'CROSS JOIN ' + LinkTable + ' l ON l.BookID = b.BookID WHERE 1=1' +
    BookWhere + ' GROUP BY l.' + KeyColumn + ') ';
end;

procedure TBookCollection_SQLite.TAuthorIteratorImpl.PrepareData(const Mode: TAuthorIteratorMode; const FilterValue: PFilterValue);
var
  Where: string;
  SQLRows: string;
  SQLCount: string;
  VisibleLinks: string;
  CountsSQL, BookWhere: string;

  procedure SetParams(query: TSQLiteQuery; const Mode: TAuthorIteratorMode);
  begin
    case Mode of
      amByBook:
        begin
          query.SetParam(0, FilterValue^.ValueInt);
        end;

      amFullFilter:
        begin
          if FCollection.GetHideDeleted then
            query.SetParam(':IsDeleted', False);

          if FCollection.GetShowLocalOnly then
            query.SetParam(':IsLocal', True);

          if
            (FCollection.GetAuthorFilterType <> '') and
            (FCollection.GetAuthorFilterType <> ALPHA_FILTER_ALL) and
            (FCollection.GetAuthorFilterType <> ALPHA_FILTER_NON_ALPHA)
          then
            query.SetParam(':FilterType', FCollection.GetAuthorFilterType + '%');
        end;
    end;
  end;

begin
  Where := '';

  case Mode of
    amAll:
      begin
        SQLRows := 'SELECT AuthorID, LastName, FirstName, MiddleName FROM Authors ORDER BY LastName, FirstName, MiddleName';
        SQLCount := 'SELECT COUNT(*) FROM Authors';
      end;

    amByBook:
      begin
        Assert(Assigned(FilterValue));
        SQLRows := 'SELECT a.AuthorID, a.LastName, a.FirstName, a.MiddleName FROM Author_List al INNER JOIN Authors a ON al.AuthorID = a.AuthorID WHERE BookID = :v0 ORDER BY a.LastName, a.FirstName, a.MiddleName ';
        SQLCount := 'SELECT COUNT(*) FROM Author_List WHERE BookID = :v0';
      end;

    amFullFilter:
      begin
        BookWhere := '';
        if FCollection.GetHideDeleted then BookWhere := BookWhere + ' AND b.IsDeleted = :IsDeleted';
        if FCollection.GetShowLocalOnly then BookWhere := BookWhere + ' AND b.IsLocal = :IsLocal';
        VisibleLinks := ' FROM Author_List al';
        if BookWhere <> '' then
          VisibleLinks := VisibleLinks + ' CROSS JOIN Books b ON b.BookID = al.BookID';
        VisibleLinks := VisibleLinks + ' WHERE al.AuthorID = a.AuthorID' + BookWhere;

        if FRestrictAuthorIDs then
          AddToWhere(Where, 'a.AuthorID IN (' + SQLIntegerIDs(FRestrictedAuthorIDs) + ')');


        if FCollection.GetAuthorFilterType = ALPHA_FILTER_NON_ALPHA then
        begin
          AddToWhere(Where,
            '(SUBSTR(a.SearchName, 1, 1) NOT IN (' + LATIN_ALPHABET_SEPARATORS + ')) AND ' +
            '(SUBSTR(a.SearchName, 1, 1) NOT IN (' + CYRILLIC_ALPHABET_SEPARATORS + '))'
          );
        end
        else if (FCollection.GetAuthorFilterType <> '') and (FCollection.GetAuthorFilterType <> ALPHA_FILTER_ALL) then
        begin
          Assert(Length(FCollection.GetAuthorFilterType) = 1);
          // Внимание: индекс в TCharHelper отсчитывается с нуля
          Assert(Char.IsUpper(FCollection.GetAuthorFilterType, 0));
          AddToWhere(Where,
            'a.SearchName LIKE :FilterType'
          );
        end;

        // Read in name-index order. For the visible rows use the indexed
        // links; materializing and sorting all names delays the first screen.
        if (Where = '') and (BookWhere <> '') then
        begin
          CountsSQL := VisibleSelectorCounts('Author_List', 'AuthorID', BookWhere);
          SQLCount := CountsSQL + 'SELECT COUNT(*) FROM Authors a JOIN BookCounts n ON n.ItemID = a.AuthorID';
        end;
        AddToWhere(Where, 'EXISTS (SELECT 1' + VisibleLinks + ')');
        if SQLCount = '' then SQLCount := 'SELECT COUNT(*) FROM Authors a ' + Where;
        SQLRows := 'SELECT a.AuthorID, a.LastName, a.FirstName, a.MiddleName, (SELECT COUNT(*)' +
          VisibleLinks + ') FROM Authors a ' + Where + ' ORDER BY a.LastName, a.FirstName, a.MiddleName, a.AuthorID';
      end;

    else
      raise Exception.CreateFmt('Unexpected TAuthorIteratorMode: %d', [Ord(Mode)]);
  end;

  FCount := FCollection.FDatabase.NewQuery(SQLCount);
  SetParams(FCount, Mode);

  FAuthors := FCollection.FDatabase.NewQuery(SQLRows);
  SetParams(FAuthors, Mode);
end;


constructor TBookCollection_SQLite.TGenreIteratorImpl.Create(Collection: TBookCollection_SQLite; SystemData: ISystemData; const Mode: TGenreIteratorMode; const FilterValue: PFilterValue);
begin
  inherited Create;

  Assert(Assigned(Collection));
  Assert(Assigned(SystemData));

  FSystemData := SystemData;
  FCollection := Collection;
  FCollectionID := FCollection.CollectionID;
  Assert(FCollectionID > 0);

  PrepareData(Mode, FilterValue);
end;

destructor TBookCollection_SQLite.TGenreIteratorImpl.Destroy;
begin
  FreeAndNil(FGenres);
  FreeAndNil(FCount);

  inherited Destroy;
end;

function TBookCollection_SQLite.TGenreIteratorImpl.Next(out GenreData: TGenreData): Boolean;
var
  GenreCode: String;
begin
  // The first step can sort or aggregate. Run it on the consuming thread.
  if not FOpened then
  begin
    FGenres.Open;
    FOpened := True;
  end;
  Result := not FGenres.Eof;

  if Result then
  begin
    GenreCode := FGenres.FieldAsString(0);
    FCollection.GetGenre(GenreCode, GenreData);
    // Flat mode is a projection for navigation only. Keep the cached name
    // and parent intact for editors, exports and the regular hierarchy.
    if FSourceCodes then
    begin
      GenreData.ParentCode := '0';
      var Code := GenreData.FB2GenreCode;
      if (Code <> '') and not Code.StartsWith('homelibre_epub_') and
        not Code.StartsWith('homelibre_custom_') then GenreData.GenreAlias := Code;
    end;
    if FGenres.ColCount > 1 then
    begin
      GenreData.HasSubgenres := FGenres.FieldAsInt(1) <> 0;
      GenreData.BookCount := -1;
    end;
    FGenres.Next;
  end;
end;

function TBookCollection_SQLite.TGenreIteratorImpl.RecordCount: Integer;
begin
  Assert(Assigned(FCount), 'Calling RecordCount more than once!');

  FCount.Open;
  Result := FCount.FieldAsInt(0);
  FreeAndNil(FCount);
end;

procedure TBookCollection_SQLite.TGenreIteratorImpl.PrepareData(const Mode: TGenreIteratorMode; const FilterValue: PFilterValue);
var
  SQLRows, SQLCount, VisibleGenresSQL, BookJoin, Visibility: string;
begin
  case Mode of
    gmAll:
    begin
      SQLRows := 'SELECT GenreCode FROM Genres ORDER BY (GenreCode = ''' + UNKNOWN_GENRE_CODE + '''), GenreCode';
      SQLCount := 'SELECT COUNT(*) FROM Genres';
    end;

    gmInUse, gmSourceCodes:
    begin
      FSourceCodes := Mode = gmSourceCodes;
      BookJoin := '';
      Visibility := '';
      if FCollection.GetHideDeleted or FCollection.GetShowLocalOnly then
        BookJoin := ' CROSS JOIN Books b ON b.BookID = gl.BookID';
      if FCollection.GetHideDeleted then Visibility := Visibility + ' AND b.IsDeleted = 0';
      if FCollection.GetShowLocalOnly then Visibility := Visibility + ' AND b.IsLocal = 1';
      // Look up one visible book per genre and keep ancestors as navigation.
      // After ANALYZE on single-genre imports SQLite can scan every book
      // for each absent genre. Hint that matches across all genres are rare
      // without requiring a particular index name from older catalogues.
      VisibleGenresSQL := 'WITH RECURSIVE visible(GenreCode) AS (' +
        'SELECT g.GenreCode FROM Genres g WHERE EXISTS (SELECT 1 FROM Genre_List gl' +
        BookJoin + ' WHERE unlikely(gl.GenreCode = g.GenreCode)' + Visibility + ') ';
      if not FSourceCodes then
        VisibleGenresSQL := VisibleGenresSQL +
          'UNION SELECT g.ParentCode FROM Genres g JOIN visible v ON v.GenreCode = g.GenreCode ' +
          'WHERE g.ParentCode <> ''0''';
      VisibleGenresSQL := VisibleGenresSQL + ') ';
      SQLRows := VisibleGenresSQL + 'SELECT v.GenreCode, ' +
        IfThen(FSourceCodes, '0', 'EXISTS (SELECT 1 FROM Genres child WHERE child.ParentCode = v.GenreCode)') +
        ' FROM visible v ORDER BY (v.GenreCode = ' + QuotedStr(UNKNOWN_GENRE_CODE) + '), v.GenreCode';
      SQLCount := VisibleGenresSQL + 'SELECT COUNT(*) FROM visible';
    end;

    gmByBook:
    begin
      Assert(Assigned(FilterValue));
      SQLRows := 'SELECT GenreCode FROM Genre_List WHERE BookID = :v0';
      SQLCount := 'SELECT COUNT(*) FROM Genre_List WHERE BookID = :v0';
    end;

    else
      raise Exception.CreateFmt('Unexpected TGenreIteratorMode: %d', [Ord(Mode)]);
  end;

  FCount := FCollection.FDatabase.NewQuery(SQLCount);
  if Mode = gmByBook then
    FCount.SetParam(0, FilterValue^.ValueInt);

  FGenres := FCollection.FDatabase.NewQuery(SQLRows);
  if Mode = gmByBook then FGenres.SetParam(0, FilterValue^.ValueInt);
end;


constructor TBookCollection_SQLite.TSeriesIteratorImpl.Create(Collection: TBookCollection_SQLite; SystemData: ISystemData; const Mode: TSeriesIteratorMode);
begin
  inherited Create;

  Assert(Assigned(Collection));
  Assert(Assigned(SystemData));

  FSystemData := SystemData;
  FCollection := Collection;
  FCollectionID := FCollection.CollectionID;
  Assert(FCollectionID > 0);

  PrepareData(Mode);
end;

constructor TBookCollection_SQLite.TSeriesIteratorImpl.Create(
  Collection: TBookCollection_SQLite; SystemData: ISystemData;
  const FilterText, GenreCode: string);
begin
  inherited Create;
  FCollection := Collection;
  FSystemData := SystemData;
  FCollectionID := Collection.CollectionID;
  PreparePublisherData(FilterText, GenreCode);
end;

destructor TBookCollection_SQLite.TSeriesIteratorImpl.Destroy;
begin
  FreeAndNil(FSeries);
  FreeAndNil(FCount);

  inherited Destroy;
end;

function TBookCollection_SQLite.TSeriesIteratorImpl.Next(out SeriesData: TSeriesData): Boolean;
begin
  // The first step can sort or aggregate. Run it on the consuming thread.
  if not FOpened then
  begin
    FSeries.Open;
    FOpened := True;
  end;
  Result := not FSeries.Eof;

  if Result then
  begin
    SeriesData.SeriesID := FSeries.FieldAsInt(0);
    SeriesData.SeriesTitle := FSeries.FieldAsString(1);
    SeriesData.BookCount := 0;
    if FSeries.ColCount > 2 then SeriesData.BookCount := FSeries.FieldAsInt(2);

    FSeries.Next;
  end;
end;

function TBookCollection_SQLite.TSeriesIteratorImpl.RecordCount: Integer;
begin
  Assert(Assigned(FCount), 'Calling RecordCount more than once!');

  FCount.Open;
  Result := FCount.FieldAsInt(0);
  FreeAndNil(FCount);
end;

procedure TBookCollection_SQLite.TSeriesIteratorImpl.PreparePublisherData(
  const FilterText, GenreCode: string);
var
  Where, BookWhere, Prefix, WithGenres, VisibleLinks, SelectCount, SelectRows: string;

  procedure SetParams(Query: TSQLiteQuery);
  begin
    if (Prefix <> '') and (Prefix <> ALPHA_FILTER_NON_ALPHA) then
      Query.SetParam(':FilterType', Char.ToUpper(Prefix) + '%');
    if GenreCode <> '' then
      Query.SetParam(':GenreCode', GenreCode);
  end;

begin
  Where := '';
  BookWhere := '';
  WithGenres := '';
  Prefix := Trim(FilterText);
  if Prefix = ALPHA_FILTER_ALL then Prefix := '';
  if FCollection.GetHideDeleted then
    BookWhere := BookWhere + ' AND b.IsDeleted = 0';
  if FCollection.GetShowLocalOnly then
    BookWhere := BookWhere + ' AND b.IsLocal = 1';
  if GenreCode <> '' then
  begin
    // Follow the actual parent relations, including imported source genres.
    // UNION terminates even if a malformed catalogue contains a parent cycle.
    WithGenres := 'WITH RECURSIVE selected_genres(GenreCode) AS (' +
      'SELECT GenreCode FROM Genres WHERE GenreCode = :GenreCode UNION ' +
      'SELECT g.GenreCode FROM Genres g INNER JOIN selected_genres p ' +
      'ON g.ParentCode = p.GenreCode) ';
    BookWhere := BookWhere + ' AND EXISTS (SELECT 1 FROM Genre_List gl ' +
      'WHERE gl.BookID = b.BookID AND gl.GenreCode IN (SELECT GenreCode FROM selected_genres))';
  end;
  // The outer relation lookup is indexed and stops on the first visible book.
  // Keep Books behind its primary key lookup even before SQLite ANALYZE runs.
  VisibleLinks := ' FROM PublisherSeries_List sl WHERE sl.SeriesID = s.SeriesID';
  if BookWhere <> '' then
    VisibleLinks := VisibleLinks + ' AND EXISTS (SELECT 1 FROM Books b WHERE b.BookID = sl.BookID' + BookWhere + ')';
  AddToWhere(Where, 'EXISTS (SELECT 1' + VisibleLinks + ')');
  if Prefix = ALPHA_FILTER_NON_ALPHA then
    AddToWhere(Where,
      '(SUBSTR(s.SearchSeriesTitle, 1, 1) NOT IN (' + LATIN_ALPHABET_SEPARATORS + ')) AND ' +
      '(SUBSTR(s.SearchSeriesTitle, 1, 1) NOT IN (' + CYRILLIC_ALPHABET_SEPARATORS + '))')
  else if Prefix <> '' then
    AddToWhere(Where, 's.SearchSeriesTitle LIKE :FilterType');

  if (Prefix = '') and (GenreCode = '') and (BookWhere <> '') then
  begin
    var CountsSQL := VisibleSelectorCounts('PublisherSeries_List', 'SeriesID', BookWhere);
    var FromList := ' FROM PublisherSeries s JOIN BookCounts n ON n.ItemID = s.SeriesID';
    SelectCount := CountsSQL + 'SELECT COUNT(*)' + FromList;
  end
  else
    SelectCount := WithGenres + 'SELECT COUNT(*) FROM PublisherSeries s ' + Where;
  SelectRows := WithGenres + 'SELECT s.SeriesID, s.SeriesTitle, (SELECT COUNT(*)' + VisibleLinks +
    ') FROM PublisherSeries s ' + Where + ' ORDER BY s.SeriesTitle, s.SeriesID';
  FCount := FCollection.FDatabase.NewQuery(SelectCount);
  SetParams(FCount);
  FSeries := FCollection.FDatabase.NewQuery(SelectRows);
  SetParams(FSeries);
end;

procedure TBookCollection_SQLite.TSeriesIteratorImpl.PrepareData(const Mode: TSeriesIteratorMode);
var
  Where: string;
  SQLRows: string;
  SQLCount, VisibleLinks, BookWhere: string;

  procedure SetParams(query: TSQLiteQuery; const Mode: TSeriesIteratorMode);
  begin
    if Mode = smFullFilter then
    begin
      if FCollection.GetHideDeleted then
        query.SetParam(':IsDeleted', False);

      if FCollection.GetShowLocalOnly then
        query.SetParam(':IsLocal', True);

      if
        (FCollection.GetSeriesFilterType <> '') and
        (FCollection.GetSeriesFilterType <> ALPHA_FILTER_NON_ALPHA) and
        (FCollection.GetSeriesFilterType <> ALPHA_FILTER_ALL)
      then
        query.SetParam(':FilterType', FCollection.GetSeriesFilterType + '%');
    end;
  end;

begin
  Where := '';

  case Mode of
    smAll:
    begin
      SQLRows := 'SELECT SeriesID, SeriesTitle FROM Series ORDER BY SeriesTitle';
      SQLCount := 'SELECT COUNT(*) FROM Series';
    end;

    smFullFilter:
    begin
      BookWhere := '';
      if FCollection.GetHideDeleted then BookWhere := BookWhere + ' AND b.IsDeleted = :IsDeleted';
      if FCollection.GetShowLocalOnly then BookWhere := BookWhere + ' AND b.IsLocal = :IsLocal';
      VisibleLinks := ' FROM Series_List sl';
      if BookWhere <> '' then
        VisibleLinks := VisibleLinks + ' CROSS JOIN Books b ON b.BookID = sl.BookID';
      VisibleLinks := VisibleLinks + ' WHERE sl.SeriesID = s.SeriesID' + BookWhere;
      if FCollection.GetSeriesFilterType <> '' then
      begin
        if FCollection.GetSeriesFilterType = ALPHA_FILTER_NON_ALPHA then
        begin
          AddToWhere(Where,
            '(SUBSTR(s.SearchSeriesTitle, 1, 1) NOT IN (' + LATIN_ALPHABET_SEPARATORS + ')) AND ' +
            '(SUBSTR(s.SearchSeriesTitle, 1, 1) NOT IN (' + CYRILLIC_ALPHABET_SEPARATORS + '))'
          );
        end
        else if FCollection.GetSeriesFilterType <> ALPHA_FILTER_ALL then
        begin
          Assert(Length(FCollection.GetSeriesFilterType) = 1);
          // Внимание: индекс в TCharHelper отсчитывается с нуля
          Assert(Char.IsUpper(FCollection.GetSeriesFilterType, 0));
          AddToWhere(Where,
            's.SearchSeriesTitle LIKE :FilterType'
          );
        end;
      end;

      if (Where = '') and (BookWhere <> '') then
      begin
        var CountsSQL := VisibleSelectorCounts('Series_List', 'SeriesID', BookWhere);
        var FromList := ' FROM Series s JOIN BookCounts n ON n.ItemID = s.SeriesID';
        SQLCount := CountsSQL + 'SELECT COUNT(*)' + FromList;
      end;
      if BookWhere <> '' then AddToWhere(Where, 'EXISTS (SELECT 1' + VisibleLinks + ')');
      if SQLCount = '' then SQLCount := 'SELECT COUNT(*) FROM Series s ' + Where;
      SQLRows := 'SELECT s.SeriesID, s.SeriesTitle, (SELECT COUNT(*)' + VisibleLinks +
        ') FROM Series s ' + Where + ' ORDER BY s.SeriesTitle, s.SeriesID';
    end;

    else
      raise Exception.CreateFmt('Unexpected TSeriesIteratorMode: %d', [Ord(Mode)]);
  end;

  FCount := FCollection.FDatabase.NewQuery(SQLCount);
  SetParams(FCount, Mode);

  FSeries := FCollection.FDatabase.NewQuery(SQLRows);
  SetParams(FSeries, Mode);
end;


function CreateFullAuthorName(pCtx: TSQLite3Context; nArgs: Integer; Args: TSQLite3Value): string; inline;
var
  LastName: string;
  FirstName: string;
  MiddleName: string;
begin
  LastName := SQLite3_Value_text16(Args^); Inc(Args);
  FirstName := SQLite3_Value_text16(Args^); Inc(Args);
  MiddleName := SQLite3_Value_text16(Args^);

  Result := TAuthorData.FormatName(LastName, FirstName, MiddleName);
end;

procedure fullAuthorName(pCtx: TSQLite3Context; nArgs: Integer; Args: TSQLite3Value); cdecl;
var
  FullName: string;
begin
  FullName := CreateFullAuthorName(pCtx, nArgs, Args);
  SQLite3_Result_Text16(pCtx, PWideChar(FullName), -1, SQLITE_TRANSIENT);
end;

procedure fullAuthorNameEx(pCtx: TSQLite3Context; nArgs: Integer; Args: TSQLite3Value); cdecl;
var
  FullName: string;
begin
  FullName := Char.ToUpper(CreateFullAuthorName(pCtx, nArgs, Args));
  SQLite3_Result_Text16(pCtx, PWideChar(FullName), -1, SQLITE_TRANSIENT);
end;

procedure getIsTriggersOn(pCtx: TSQLite3Context; nArgs: Integer; Args: TSQLite3Value); cdecl;
var
  db: TBookCollection_SQLite;
begin
  db := TBookCollection_SQLite(SQLite3_User_Data(pCtx));
  if Assigned(db) then
    SQLite3_Result_Int(pCtx, IfThen(db.FTriggersEnabled, 1, 0))
  else
    SQLite3_Result_Int(pCtx, 1);
end;

function TBookCollection_SQLite.SeriesTriggersEnabled: Boolean;
begin Result:=FTriggersEnabled and not FPreserveSeriesOnUpdate; end;

procedure getIsSeriesTriggersOn(pCtx: TSQLite3Context; nArgs: Integer; Args: TSQLite3Value); cdecl;
var DB: TBookCollection_SQLite;
begin
  DB:=TBookCollection_SQLite(SQLite3_User_Data(pCtx));
  if Assigned(DB) then SQLite3_Result_Int(pCtx,Ord(DB.SeriesTriggersEnabled))
  else SQLite3_Result_Int(pCtx,1);
end;

constructor TBookCollection_SQLite.Create(const CollectionInfo: TCollectionInfo; const SystemData: ISystemData; const TempDirectory:string);
begin
  Assert(Assigned(SystemData));

  inherited Create(SystemData, CollectionInfo);

  FDatabase := OpenCollectionDatabase(CollectionInfo.DBFileName,TempDirectory);

  FTriggersEnabled := True;

  FDatabase.AddFunction('MHL_FULLNAME',    3, fullAuthorName);
  FDatabase.AddFunction('MHL_FULLNAME',    4, fullAuthorNameEx);
  FDatabase.AddFunction('MHL_TRIGGERS_ON', 0, getIsTriggersOn, SQLITE_ANY, Self);
  FDatabase.AddFunction('MHL_SERIES_TRIGGERS_ON', 0, getIsSeriesTriggersOn, SQLITE_ANY, Self);

  EnsureSchemaCurrent;
  FDatabase.ExecSQL('CREATE TEMP TABLE MHLGenreMatches(' +
    'ViewID TEXT NOT NULL,BookID INTEGER NOT NULL,PRIMARY KEY(ViewID,BookID)) WITHOUT ROWID');

  InternalLoadGenres;
end;

constructor TBookCollection_SQLite.CreateTemp(const DBFileName: string; const SystemData: ISystemData; const TempDirectory:string);
begin
  Assert(Assigned(SystemData));

  inherited CreateTemp(SystemData);

  FDatabase := OpenCollectionDatabase(DBFileName,TempDirectory);

  FTriggersEnabled := True;

  FDatabase.AddFunction('MHL_FULLNAME',    3, fullAuthorName);
  FDatabase.AddFunction('MHL_FULLNAME',    4, fullAuthorNameEx);
  FDatabase.AddFunction('MHL_TRIGGERS_ON', 0, getIsTriggersOn, SQLITE_ANY, Self);
  FDatabase.AddFunction('MHL_SERIES_TRIGGERS_ON', 0, getIsSeriesTriggersOn, SQLITE_ANY, Self);

  EnsureSchemaCurrent;
  FDatabase.ExecSQL('CREATE TEMP TABLE MHLGenreMatches(' +
    'ViewID TEXT NOT NULL,BookID INTEGER NOT NULL,PRIMARY KEY(ViewID,BookID)) WITHOUT ROWID');

  InternalLoadGenres;
end;

destructor TBookCollection_SQLite.Destroy;
begin
  FreeAndNil(FSourceDisplayNames);
  FreeAndNil(FCatalogPreferredWrite);
  FreeAndNil(FCatalogLookup); FreeAndNil(FCatalogWrite);
  FreeAndNil(FCatalogCopyWrite); FreeAndNil(FCatalogOriginalCopyWrite);
  FreeAndNil(FDatabase);

  inherited Destroy;
end;

procedure TBookCollection_SQLite.SetProperty(const PropID: TPropertyID; const Value: Variant);
const
  SQL_DELETE = 'DELETE FROM Settings WHERE SettingID = ?';
  SQL_INSERT = 'INSERT INTO Settings (SettingID, SettingValue) VALUES (?, ?)';
var
  query: TSQLiteQuery;
begin
  if PropID = PROP_CATALOG_SOURCES then FreeAndNil(FSourceDisplayNames);
  if isCollectionProp(PropID) then
  begin
    FDatabase.ExecSQL(SQL_DELETE, [PropID]);

    if VarIsNull(Value) or VarIsEmpty(Value) then
      Exit;

    query := FDatabase.NewQuery(SQL_INSERT);
    try
      query.SetParam(0, PropID);

      case propertyType(PropID) of
        PROP_TYPE_INTEGER:  query.SetParam(1, Integer(Value));
        PROP_TYPE_DATETIME: query.SetParam(1, TDateTime(Value));
        PROP_TYPE_BOOLEAN:  query.SetParam(1, Boolean(Value));
        PROP_TYPE_STRING:   query.SetParam(1, string(Value));
      end;

      query.ExecSQL;
    finally
      query.Free;
    end;
  end;

  if isSystemProp(PropID) and (INVALID_COLLECTION_ID <>  CollectionID) then
  begin
    FSystemData.SetProperty(CollectionID, PropID, Value);
  end;
end;

function TBookCollection_SQLite.GetProperty(const PropID: TPropertyID): Variant;
const
  SQL = 'SELECT SettingValue FROM Settings WHERE SettingID = ?';
var
  query: TSQLiteQuery;
begin
  Result:=Unassigned;
  if isCollectionProp(PropID) then
  begin
    query := FDatabase.NewQuery(SQL);
    try
      query.SetParam(0, PropID);

      query.Open;
      if not query.Eof then
      begin
        case propertyType(PropID) of
          PROP_TYPE_INTEGER:  Result := query.FieldAsInt(0);
          PROP_TYPE_DATETIME: Result := query.FieldAsDateTime(0);
          PROP_TYPE_BOOLEAN:  Result := query.FieldAsBoolean(0);
          PROP_TYPE_STRING:   Result := query.FieldAsString(0);
        end;
      end;
    finally
      query.Free;
    end;
  end
  else
  begin
    Assert(INVALID_COLLECTION_ID <>  CollectionID);
    Result := FSystemData.GetProperty(CollectionID, PropID);
  end;
end;

procedure TBookCollection_SQLite.UpdateProperies;
const
  SQL = 'SELECT SettingID, SettingValue FROM Settings';
var
  query: TSQLiteQuery;
  PropID: TPropertyID;
  Value: Variant;
begin
  query := FDatabase.NewQuery(SQL);
  try
    query.Open;

    while not query.Eof do
    begin
      PropID := query.FieldAsInt(0);
      if isSystemProp(PropID) then
      begin
        case propertyType(PropID) of
          PROP_TYPE_INTEGER:  Value := query.FieldAsInt(1);
          PROP_TYPE_DATETIME: Value := query.FieldAsDateTime(1);
          PROP_TYPE_BOOLEAN:  Value := query.FieldAsBoolean(1);
          PROP_TYPE_STRING:   Value := query.FieldAsString(1);
        end;
        FSystemData.SetProperty(CollectionID, PropID, Value);
      end;
      query.Next;
    end;
  finally
    query.Free;
  end;
end;

function TBookCollection_SQLite.ImportUserData(data: TUserData;
  guiUpdateCallback: TGUIUpdateExtraProc): TUserDataImportResult;
var Importer: IAtomicLegacyUserDataImporter;
begin
  Assert(Assigned(data));
  if not Supports(FSystemData, IAtomicLegacyUserDataImporter, Importer) then
    raise ENotSupportedException.Create('Хранилище не поддерживает безопасный импорт пользовательских данных.');
  Result := Importer.ImportLegacyUserData(CollectionID, data, guiUpdateCallback);
end;

procedure TBookCollection_SQLite.RestoreCatalogUserData(Data: TUserData);
var Extra: TBookExtra; Query: TSQLiteQuery; Identity: string;
begin
  if not Assigned(Data) then raise EArgumentNilException.Create('Data');
  if not InBulkOperation then
    raise EInvalidOperation.Create('Восстановление требует активного обновления каталога.');
  for Extra in Data.Extras do
    if (Extra.Rating<>0) or (Extra.Progress<>0) or (Extra.Review<>'') then
    begin
      if Extra.LibID='' then Identity:='BookID' else Identity:='LibID';
      Query:=FDatabase.NewQuery('UPDATE Books SET '+
        'Rate=CASE WHEN ?=0 THEN Rate ELSE ? END, '+
        'Progress=CASE WHEN ?=0 THEN Progress ELSE ? END, '+
        'Review=CASE WHEN ? THEN ? ELSE Review END '+
        'WHERE BookID>0 AND BookID=(SELECT BookID FROM Books WHERE '+Identity+'=? LIMIT 1)');
      try
        Query.SetParam(0,Extra.Rating); Query.SetParam(1,Extra.Rating);
        Query.SetParam(2,Extra.Progress); Query.SetParam(3,Extra.Progress);
        Query.SetParam(4,Extra.Review<>''); Query.SetBlobParam(5,Trim(Extra.Review));
        if Extra.LibID='' then Query.SetParam(6,Extra.BookID) else Query.SetParam(6,Extra.LibID);
        Query.ExecSQL;
      finally Query.Free; end;
    end;
end;

procedure TBookCollection_SQLite.ExportUserData(data: TUserData);
const
  SQL = 'SELECT b.BookID, b.LibID, b.Rate, b.Progress, b.Review FROM Books b ' +
    'WHERE b.Rate > 0 OR b.Progress > 0 OR b.Review IS NOT NULL ' +
    'ORDER BY b.BookID ';
var
  query: TSQLiteQuery;
begin
  Assert(Assigned(data));

  query := FDatabase.NewQuery(SQL);
  try
    query.Open;
    while not query.Eof do
    begin
      data.Extras.AddExtra(
        query.FieldAsInt(0),
        query.FieldAsString(1),
        query.FieldAsInt(2),
        query.FieldAsInt(3),
        query.FieldAsBlobString(4)
      );
      query.Next;
    end;
  finally
    query.Free;
  end;
  FSystemData.ExportUserData(data, CollectionID);
end;

function TBookCollection_SQLite.CheckFileInCollection(const FileName: string; const FullNameSearch: Boolean; const ZipFolder: Boolean): Boolean;
const
  SQL_BY_FOLDER = 'SELECT 1 FROM Books b WHERE b.Folder = ?';
  SQL_BY_FILENAME = 'SELECT 1 FROM Books b WHERE b.FileName = ?';
var
  S: string;
  query: TSQLiteQuery;
begin
  query := FDatabase.NewQuery(IfThen(ZipFolder, SQL_BY_FOLDER, SQL_BY_FILENAME));
  try
    if ZipFolder then
      S := FileName
    else if FullNameSearch then
      S := ExtractFileName(FileName)
    else
      S := TPath.GetFileNameWithoutExtension(FileName);

    query.SetParam(0, s);

    query.Open;

    Result := not query.Eof;
  finally
    query.Free;
  end;
end;

function TBookCollection_SQLite.IsFileNameConflict(const BookRecord: TBookRecord; const IncludeFolder: Boolean): Boolean;
const
  SQL_SELECT_BY_MEMBER = 'SELECT 1 FROM Books b WHERE b.FileName = ? AND b.Folder = ? AND b.Ext = ?';
  SQL_SELECT_BY_FOLDER_AND_FILENAME = 'SELECT 1 FROM Books b WHERE b.FileName = ? AND b.Folder = ?';
  SQL_SELECT_BY_FILENAME = 'SELECT 1 FROM Books b WHERE b.FileName = ?';
var
  query: TSQLiteQuery;
  CheckMember: Boolean;
begin
  CheckMember := IncludeFolder and IsArchiveExt(BookRecord.Folder);
  if CheckMember then
    query := FDatabase.NewQuery(SQL_SELECT_BY_MEMBER)
  else
    query := FDatabase.NewQuery(IfThen(IncludeFolder, SQL_SELECT_BY_FOLDER_AND_FILENAME, SQL_SELECT_BY_FILENAME));
  try
    query.SetParam(0, BookRecord.FileName);
    if IncludeFolder then
      query.SetParam(1, BookRecord.Folder);
    if CheckMember then
      query.SetParam(2, BookRecord.FileExt);

    query.Open;

    Result := not query.Eof;
  finally
    query.Free;
  end;
end;

function TBookCollection_SQLite.AppendArchiveMember(const Book:TBookRecord; Cache:TImportCache):Integer;
const
  ExistingMember = 'SELECT Folder,LibID FROM Books '+
    'WHERE FileName=? AND Ext=? AND Folder IN (?,?,?,?,?,?)';
var
  ArchivePath, RelativePath, AlternateExtension: string;
  Incoming, Existing: TBookRecord;
  Query: TSQLiteQuery;
begin
  Incoming:=Book;
  Incoming.CollectionRoot:=IncludeTrailingPathDelimiter(TPath.GetFullPath(CollectionRoot));
  ArchivePath:=TPath.GetFullPath(TPath.Combine(Incoming.CollectionRoot,Book.Folder));
  RelativePath:=ExtractRelativePath(Incoming.CollectionRoot,ArchivePath);
  if SameText(ExtractFileExt(ArchivePath),ZIP_EXTENSION) then
    AlternateExtension:=SEVENZIP_ARCHIVE_EXTENSION
  else
    AlternateExtension:=ZIP_EXTENSION;
  Query:=FDatabase.NewQuery(ExistingMember,[Book.FileName,Book.FileExt,
    Book.Folder,ArchivePath,RelativePath,ChangeFileExt(Book.Folder,AlternateExtension),
    ChangeFileExt(ArchivePath,AlternateExtension),ChangeFileExt(RelativePath,AlternateExtension)]);
  try
    Query.Open;
    Existing:=Incoming;
    while not Query.Eof do
    begin
      Existing.Folder:=Query.FieldAsString(0);
      if SameFileName(ArchivePath,TPath.GetFullPath(TPath.Combine(Incoming.CollectionRoot,Existing.Folder))) then Exit(0);
      // A missing ZIP may be the old spelling of an existing 7z. Use the
      // normal reader's resolution, which keeps two present archives distinct.
      Existing.LibID:=Query.FieldAsString(1);
      if SameFileName(TPath.GetFullPath(Incoming.GetBookContainer),TPath.GetFullPath(Existing.GetBookContainer)) then
        Exit(0);
      Query.Next;
    end;
  finally Query.Free; end;
  Result:=InternalInsertBook(Book,False,False,Cache);
end;

function TBookCollection_SQLite.EnsureGenre(const FB2Code, Alias, Category: string): TGenreData;
const
  SAVEPOINT_NAME = 'mhl_source_genre';
  FALLBACK_CATEGORY = 'Жанры каталога';
var
  Root: TGenreData;
  CategoryAlias: string;
begin
  if FB2Code = '' then
  begin
    Result.Clear;
    Exit;
  end;

  // Existing IDs, aliases and book links are never changed by registration.
  if FGenreCache.TryGetByFB2Code(FB2Code, Result) then
    Exit;

  CategoryAlias := Trim(Category);
  if CategoryAlias = '' then
    CategoryAlias := FALLBACK_CATEGORY;

  // A savepoint also works within the import/repair bulk transaction.
  FDatabase.Start(SAVEPOINT_NAME);
  try
    // Exact source/category names are safe to reuse. Do not guess translations.
    if not FGenreCache.TryGetRootByAlias(CategoryAlias, Root) then
    begin
      Root.Clear;
      Root.GenreCode := FGenreCache.NextGenreCode('0');
      Root.ParentCode := '0';
      Root.GenreAlias := CategoryAlias;
      InsertGenreIfMissing(Root);
    end;

    Result.Clear;
    Result.GenreCode := FGenreCache.NextGenreCode(Root.GenreCode);
    Result.ParentCode := Root.GenreCode;
    Result.FB2GenreCode := FB2Code;
    Result.GenreAlias := Trim(Alias);
    if Result.GenreAlias = '' then
      Result.GenreAlias := FB2Code;
    InsertGenreIfMissing(Result);

    if not FSourceGenres then
      SetProperty(PROP_SOURCE_GENRES, True);
    FDatabase.Commit(SAVEPOINT_NAME);
    FSourceGenres := True;
  except
    // A trigger can roll back the outer transaction and remove this savepoint.
    // Cleanup failures must not hide the original error or skip cache recovery.
    try
      if FDatabase.InTransaction then
      begin
        FDatabase.Rollback(SAVEPOINT_NAME);
        FDatabase.Commit(SAVEPOINT_NAME);
      end;
    except
      // Preserve the original registration exception.
    end;
    try
      InternalLoadGenres;
    except
      // Never leave partially rebuilt or rolled-back genre data in the cache.
      FGenreCache.Clear;
      FSourceGenres := False;
    end;
    raise;
  end;
end;

procedure TBookCollection_SQLite.InsertGenreIfMissing(const GenreData: TGenreData);
const
  SQL_INSERT = 'INSERT INTO Genres (GenreCode, ParentCode, FB2Code, GenreAlias) VALUES(?, ?, ?, ?)';
var
  insertQuery: TSQLiteQuery;
begin
  if FGenreCache.HasGenre(GenreData.GenreCode) then
    Exit;

  insertQuery := FDatabase.NewQuery(SQL_INSERT);
  try
    insertQuery.SetParam(0, GenreData.GenreCode);
    insertQuery.SetParam(1, GenreData.ParentCode);
    insertQuery.SetParam(2, GenreData.FB2GenreCode);
    insertQuery.SetParam(3, GenreData.GenreAlias);
    insertQuery.ExecSQL;

    FGenreCache.Add(GenreData);
  finally
    insertQuery.Free;
  end;
end;

procedure TBookCollection_SQLite.InternalLoadGenres;
const
  SQL = 'SELECT GenreCode, ParentCode, FB2Code, GenreAlias FROM Genres ORDER BY GenreCode';
var
  query: TSQLiteQuery;
  Genre: TGenreData;
begin
  FGenreCache.Clear;
  // SQL only supplies the four text fields. Do not copy stack data into
  // the origin, subgenre flag or count when loading an existing collection.
  Genre.Clear;

  query := FDatabase.NewQuery(SQL);
  try
    query.Open;
    while not query.EOF do
    begin
      Genre.GenreCode := query.FieldAsString(0);
      Genre.ParentCode := query.FieldAsString(1);
      Genre.FB2GenreCode := query.FieldAsString(2);
      Genre.GenreAlias := query.FieldAsString(3);

      FGenreCache.Add(Genre);

      query.Next;
    end;
  finally
    FreeAndNil(query);
  end;
  FSourceGenres := FDatabase.QuerySingleInt(
    'SELECT SettingValue FROM Settings WHERE SettingID = ?', [PROP_SOURCE_GENRES]) <> 0;
end;

function TBookCollection_SQLite.GetBookIterator(const Mode: TBookIteratorMode; const LoadMemos: Boolean; const FilterValue: PFilterValue = nil): IBookIterator;
var
  EmptySearchCriteria: TBookSearchCriteria;
begin
  Result := TBookIteratorImpl.Create(Self, FSystemData, Mode, LoadMemos, FilterValue, EmptySearchCriteria);
end;

function TBookCollection_SQLite.Search(const SearchCriteria: TBookSearchCriteria; const LoadMemos: Boolean): IBookIterator;
begin
  Result := TBookIteratorImpl.Create(Self, FSystemData, bmSearch, LoadMemos, nil, SearchCriteria);
end;

function TBookCollection_SQLite.GetAuthorIterator(const Mode: TAuthorIteratorMode; const FilterValue: PFilterValue = nil): IAuthorIterator;
begin
  Result := TAuthorIteratorImpl.Create(Self, FSystemData, Mode, FilterValue);
end;

function TBookCollection_SQLite.GetFavoriteAuthorIterator(const AuthorIDs: TArray<Integer>): IAuthorIterator;
begin
  Result := TAuthorIteratorImpl.CreateFavorite(Self, FSystemData, AuthorIDs);
end;

function TBookCollection_SQLite.GetSeriesIterator(const Mode: TSeriesIteratorMode): ISeriesIterator;
begin
  Result := TSeriesIteratorImpl.Create(Self, FSystemData, Mode);
end;

function TBookCollection_SQLite.GetPublisherSeriesIterator(
  const FilterText, GenreCode: string): ISeriesIterator;
begin
  Result := TSeriesIteratorImpl.Create(Self, FSystemData, FilterText, GenreCode);
end;

function TBookCollection_SQLite.GetPublisherSeriesIndexIterator: IPublisherSeriesIndexIterator;
begin
  Result := TPublisherSeriesIndexIterator.Create(Self);
end;

function TBookCollection_SQLite.GetGenreIterator(const Mode: TGenreIteratorMode; const FilterValue: PFilterValue = nil): IGenreIterator;
begin
  Result := TGenreIteratorImpl.Create(Self, FSystemData, Mode, FilterValue);
end;

function TBookCollection_SQLite.GetAnnotation(const BookKey: TBookKey): string;
const
  SQL = 'SELECT Annotation FROM Books WHERE BookID = ?';
var
  query: TSQLiteQuery;
begin
  if BookKey.DatabaseID = CollectionID then
  begin
    query := FDatabase.NewQuery(SQL);
    try
      query.SetParam(0, BookKey.BookID);
      query.Open;

      if not query.Eof then
        Result := query.FieldAsBlobString(0)
      else
        Result := '';
    finally
      query.Free;
    end;
  end
  else
    Result := FSystemData.GetAnnotation(BookKey);

end;

function TBookCollection_SQLite.InsertAuthorIfMissing(const Author: TAuthorData): Integer;
const
  SQL_SELECT = 'SELECT AuthorID FROM Authors WHERE LastName = ?1 AND FirstName = ?2 AND MiddleName = ?3 ' +
    'UNION ALL SELECT aliases.AuthorID FROM AuthorCatalogAliases aliases JOIN Authors a USING(AuthorID) ' +
    'WHERE aliases.LastName = ?1 AND aliases.FirstName = ?2 AND aliases.MiddleName = ?3 LIMIT 1';
  SQL_INSERT = 'INSERT INTO Authors (LastName, FirstName, MiddleName) VALUES(?, ?, ?)';
var
  searchQuery: TSQLiteQuery;
  insertQuery: TSQLiteQuery;
begin
  searchQuery := FDatabase.NewQuery(SQL_SELECT);
  try
    searchQuery.SetParam(0, Author.LastName);
    searchQuery.SetParam(1, Author.FirstName);
    searchQuery.SetParam(2, Author.MiddleName);
    searchQuery.Open;

    if searchQuery.Eof then
    begin
      insertQuery := FDatabase.NewQuery(SQL_INSERT);
      try
        insertQuery.SetParam(0, Author.LastName);
        insertQuery.SetParam(1, Author.FirstName);
        insertQuery.SetParam(2, Author.MiddleName);
        insertQuery.ExecSQL;

        Result := FDatabase.LastInsertRowID;
      finally
        insertQuery.Free;
      end;
    end
    else
      Result := searchQuery.FieldAsInt(0);
  finally
    searchQuery.Free;
  end;
end;

function TBookCollection_SQLite.InsertAuthorIfMissing(const Author: TAuthorData;
  Cache: TImportCache): Integer;
var
  Key: string;
begin
  if not Assigned(Cache) then
    Exit(InsertAuthorIfMissing(Author));

  Key := Cache.AuthorKey(Author.LastName, Author.FirstName, Author.MiddleName);
  if not Cache.TryGetAuthor(Key, Result) then
  begin
    Result := InsertAuthorIfMissing(Author);
    Cache.AddAuthor(Key, Result);
  end;
end;

function TBookCollection_SQLite.FindOrCreateSeries(const Title: string): Integer;
const
  SQL_SELECT = 'SELECT SeriesID FROM Series WHERE SeriesTitle = ?1 UNION ALL ' +
    'SELECT aliases.SeriesID FROM SeriesCatalogAliases aliases JOIN Series s USING(SeriesID) ' +
    'WHERE aliases.Title = ?1 LIMIT 1';
  SQL_INSERT = 'INSERT INTO Series (SeriesTitle) VALUES (?)';
var
  searchQuery: TSQLiteQuery;
  insertQuery: TSQLiteQuery;
begin
  if NO_SERIES_TITLE = Title then
    Result := NO_SERIES_ID
  else
  begin
    searchQuery := FDatabase.NewQuery(SQL_SELECT);
    try
      searchQuery.SetParam(0, Title);
      searchQuery.Open;

      if searchQuery.Eof then
      begin
        insertQuery := FDatabase.NewQuery(SQL_INSERT);
        try
          insertQuery.SetParam(0, Title);
          insertQuery.ExecSQL;

          Result := FDatabase.LastInsertRowID;
        finally
          insertQuery.Free;
        end;
      end
      else
        Result := searchQuery.FieldAsInt(0);
    finally
      searchQuery.Free;
    end;
  end;
end;

function TBookCollection_SQLite.FindOrCreateSeries(const Title: string;
  Cache: TImportCache): Integer;
var
  NormalizedTitle: string;
begin
  if not Assigned(Cache) then
    Exit(FindOrCreateSeries(Title));
  if NO_SERIES_TITLE = Title then
    Exit(NO_SERIES_ID);

  NormalizedTitle := UpperCase(Trim(Title));
  if not Cache.TryGetSeries(NormalizedTitle, Result) then
  begin
    Result := FindOrCreateSeries(Title);
    Cache.AddSeries(NormalizedTitle, Result);
  end;
end;

procedure TBookCollection_SQLite.RememberSeriesTitle(SeriesID, TargetID: Integer);
begin
  FDatabase.ExecSQL('INSERT INTO SeriesCatalogAliases(Title,SeriesID) ' +
    'SELECT SeriesTitle, ? FROM Series WHERE SeriesID = ? ' +
    'ON CONFLICT(Title) DO UPDATE SET SeriesID=excluded.SeriesID', [TargetID, SeriesID]);
end;

procedure TBookCollection_SQLite.SetSeriesTitle(const SeriesID: Integer; const NewSeriesTitle: string;
  KeepPreviousTitle: Boolean);
const
  SQL_UPDATE = 'UPDATE Series Set SeriesTitle = ? WHERE SeriesID = ? ';
begin
  Assert(SeriesID <> NO_SERIES_ID);
  Assert(NewSeriesTitle <> NO_SERIES_TITLE);

  if KeepPreviousTitle then
  begin
    if not InBulkOperation then raise EInvalidOperation.Create('Название серии меняется внутри объединения.');
    RememberSeriesTitle(SeriesID, SeriesID);
  end;
  FDatabase.ExecSQL(SQL_UPDATE, [NewSeriesTitle, SeriesID]);
end;

procedure TBookCollection_SQLite.ChangeBookSeriesID(const OldSeriesID: Integer; const NewSeriesID: Integer; const DatabaseID: Integer);
const
  SQL_PRIMARY_BOOKS = 'SELECT BookID FROM Books WHERE SeriesID = ?';
var
  Query: TSQLiteQuery;
  UpdateQuery: TSQLiteQuery;
  PrimaryBooks: TList<Integer>;
  BookID: Integer;
  PromotedSeriesID: Integer;
  PromotedSeqNumber: Integer;
  OwnTransaction: Boolean;
begin
  Assert(OldSeriesID <> NewSeriesID);

  if (DatabaseID <> CollectionID) then
    FSystemData.GetCollection(DatabaseID).ChangeBookSeriesID(OldSeriesID, NewSeriesID, DatabaseID)
  else
  begin
    PrimaryBooks := nil;
    try
      if NewSeriesID=NO_SERIES_ID then
      begin
        PrimaryBooks:=TList<Integer>.Create;
        Query:=FDatabase.NewQuery(SQL_PRIMARY_BOOKS,[OldSeriesID]);
        try
          Query.Open;
          while not Query.Eof do
          begin
            PrimaryBooks.Add(Query.FieldAsInt(0));
            Query.Next;
          end;
        finally Query.Free; end;
      end;

      OwnTransaction := not FDatabase.InTransaction;
      if OwnTransaction then
        FDatabase.Start;
      try
        if NewSeriesID <> NO_SERIES_ID then
        begin
          RememberSeriesTitle(OldSeriesID, NewSeriesID);
          FDatabase.ExecSQL('UPDATE SeriesCatalogAliases SET SeriesID=? WHERE SeriesID=?', [NewSeriesID, OldSeriesID]);
          // Merge the old relationship into the target one. INSERT OR IGNORE
          // handles books that already belonged to both series.
          FDatabase.ExecSQL(
            'INSERT OR IGNORE INTO Series_List ' +
            '(BookID, SeriesID, SeqNumber, IsPrimary, OrdNum) ' +
            'SELECT BookID, ?, SeqNumber, IsPrimary, OrdNum ' +
            'FROM Series_List WHERE SeriesID = ?',
            [NewSeriesID, OldSeriesID]
          );
          // When both memberships exist, keep the target's number if set.
          // A missing target number can be filled from the old membership.
          FDatabase.ExecSQL('UPDATE Series_List AS target SET SeqNumber=source.SeqNumber FROM Series_List source ' +
            'WHERE target.SeriesID=? AND source.SeriesID=? AND target.BookID=source.BookID ' +
            'AND IFNULL(target.SeqNumber,0)=0 AND IFNULL(source.SeqNumber,0)<>0', [NewSeriesID, OldSeriesID]);
          FDatabase.ExecSQL(
            'UPDATE Series_List SET IsPrimary = 0 WHERE BookID IN (' +
            'SELECT BookID FROM Books WHERE SeriesID = ?)',
            [OldSeriesID]
          );
          FDatabase.ExecSQL(
            'UPDATE Series_List SET IsPrimary = 1 WHERE SeriesID = ? AND BookID IN (' +
            'SELECT BookID FROM Books WHERE SeriesID = ?)',
            [NewSeriesID, OldSeriesID]
          );
          FDatabase.ExecSQL(
            'UPDATE Books SET SeriesID = ?, SeqNumber = (' +
            'SELECT sl.SeqNumber FROM Series_List sl ' +
            'WHERE sl.BookID = Books.BookID AND sl.SeriesID = ?) ' +
            'WHERE SeriesID = ? OR (SeriesID = ? AND BookID IN (SELECT BookID FROM Series_List WHERE SeriesID = ?) ' +
            'AND SeqNumber IS NOT (SELECT SeqNumber FROM Series_List WHERE SeriesID = ? AND BookID = Books.BookID))',
            [NewSeriesID, NewSeriesID, OldSeriesID, NewSeriesID, OldSeriesID, NewSeriesID]
          );
          FDatabase.ExecSQL(
            'DELETE FROM Series_List WHERE SeriesID = ?', [OldSeriesID]
          );
        end
        else
        begin
          // Deleting a series must not discard other memberships. For books
          // whose primary series was removed, promote the first remaining one.
          FDatabase.ExecSQL(
            'DELETE FROM Series_List WHERE SeriesID = ?', [OldSeriesID]
          );

          for BookID in PrimaryBooks do
          begin
            PromotedSeriesID := NO_SERIES_ID;
            PromotedSeqNumber := 0;
            Query := FDatabase.NewQuery(
              'SELECT SeriesID, IFNULL(SeqNumber, 0) FROM Series_List ' +
              'WHERE BookID = ? ORDER BY OrdNum, SeriesID LIMIT 1'
            );
            try
              Query.SetParam(0, BookID);
              Query.Open;
              if not Query.Eof then
              begin
                PromotedSeriesID := Query.FieldAsInt(0);
                PromotedSeqNumber := Query.FieldAsInt(1);
              end;
            finally
              FreeAndNil(Query);
            end;

            UpdateQuery := FDatabase.NewQuery(
              'UPDATE Books SET SeriesID = ?, SeqNumber = ? WHERE BookID = ?'
            );
            try
              if PromotedSeriesID = NO_SERIES_ID then
              begin
                UpdateQuery.SetNullParam(0);
                UpdateQuery.SetNullParam(1);
              end
              else
              begin
                UpdateQuery.SetParam(0, PromotedSeriesID);
                UpdateQuery.SetParam(1, PromotedSeqNumber);
                FDatabase.ExecSQL(
                  'UPDATE Series_List SET IsPrimary = 1 ' +
                  'WHERE BookID = ? AND SeriesID = ?',
                  [BookID, PromotedSeriesID]
                );
              end;
              UpdateQuery.SetParam(2, BookID);
              UpdateQuery.ExecSQL;
            finally
              FreeAndNil(UpdateQuery);
            end;
          end;
        end;

        FDatabase.ExecSQL(
          'DELETE FROM Series WHERE SeriesID = ? AND NOT EXISTS (' +
          'SELECT 1 FROM Series_List sl WHERE sl.SeriesID = Series.SeriesID)',
          [OldSeriesID]
        );

        if OwnTransaction then
          FDatabase.Commit;
      except
        if OwnTransaction and FDatabase.InTransaction then
          FDatabase.Rollback;
        raise;
      end;

      // Обновим информацию в группах после фиксации коллекции.
      if NewSeriesID <> NO_SERIES_ID then
        FSystemData.ChangeBookSeriesID(OldSeriesID, NewSeriesID, DatabaseID)
      else
        for BookID in PrimaryBooks do
        begin
          PromotedSeriesID := FDatabase.QuerySingleInt(
            'SELECT IFNULL(SeriesID, -1) FROM Books WHERE BookID = ?', [BookID]
          );
          FSystemData.SetBookSeriesID(
            CreateBookKey(BookID, CollectionID), PromotedSeriesID
          );
        end;
    finally
      PrimaryBooks.Free;
    end;
  end;
end;

function TBookCollection_SQLite.ResolveGenreDraft(const Genre: TGenreData): TGenreData;
var
  Code, Category: string;
begin
  case Genre.Origin of
    goFB2, goInpx, goMetabib:
      begin
        Code := Genre.FB2GenreCode;
        if Code = '' then
        begin
          // Older non-FB2 indexes address the configured list by its internal ID.
          Code := Genre.GenreCode;
          if FGenreCache.TryGetValue(Code, Result) then Exit;
        end;
        if FGenreCache.TryGetByFB2Code(Code, Result) then Exit;
        case Genre.Origin of
          goInpx: Category := 'Жанры из INPX';
          goMetabib: Category := 'Жанры из Metabib';
        else Category := 'Жанры из FB2'; end;
      end;
    goEpubSubject:
      begin
        Code := 'homelibre_epub_' + THashSHA2.GetHashString(Char.ToUpper(Genre.GenreAlias));
        Category := 'Темы из EPUB';
      end;
    goUser:
      begin
        Code := 'homelibre_custom_' + THashSHA2.GetHashString(Char.ToUpper(Genre.GenreAlias));
        Category := 'Мои жанры';
      end;
    else Exit(Genre);
  end;
  Result := EnsureGenre(Code, Genre.GenreAlias, Category);
end;

function TBookCollection_SQLite.InsertBook(BookRecord: TBookRecord;
  const CheckFileName, FullCheck: Boolean): Integer;
begin
  Result := InternalInsertBook(BookRecord, CheckFileName, FullCheck, nil);
end;

function TBookCollection_SQLite.InsertBook(BookRecord: TBookRecord;
  const CheckFileName, FullCheck: Boolean; Cache: TImportCache): Integer;
begin
  Result := InternalInsertBook(BookRecord, CheckFileName, FullCheck, Cache);
end;

procedure TBookCollection_SQLite.ReserveReviewedBookIDs(ThroughID:Integer);
begin
  if not InBulkOperation or (ThroughID<0) then
    raise EInvalidOperation.Create('Нужен проверенный массовый импорт с допустимой границей номеров.');
  FDatabase.ExecSQL('INSERT INTO sqlite_sequence(name,seq) SELECT ''Books'',? '+
    'WHERE NOT EXISTS(SELECT 1 FROM sqlite_sequence WHERE name=''Books'')',[ThroughID]);
  FDatabase.ExecSQL('UPDATE sqlite_sequence SET seq=? WHERE name=''Books'' AND seq<?',[ThroughID,ThroughID]);
end;

function TBookCollection_SQLite.InsertReviewedBook(BookRecord:TBookRecord; PreferredID:Integer; Cache:TImportCache):Integer;
begin
  if not InBulkOperation or (PreferredID<=0) then
    raise EInvalidOperation.Create('Нужен проверенный массовый импорт с положительным номером книги.');
  Result:=InternalInsertBook(BookRecord,False,False,Cache,PreferredID);
end;

function TBookCollection_SQLite.InternalInsertBook(BookRecord: TBookRecord;
  const CheckFileName, FullCheck: Boolean; Cache: TImportCache; PreferredID:Integer): Integer;
const
  SQL_INSERT =
    'INSERT INTO Books (' +
    'Title,     Folder,    FileName,   Ext,      InsideNo, ' +
    'SeriesID,  SeqNumber, BookSize,   LibID, ' +
    'IsDeleted, IsLocal,   UpdateDate, Lang,     LibRate, ' +
    'KeyWords,  Rate,      Progress,   Review,   Annotation, ' +
    'Translators, Publisher, City,     PubYear,  ISBN, BookID' +
    ') ' +
    'VALUES (' +
    '?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ? ' +
    ')';
var
  i: Integer;
  NameConflict: Boolean;
  query: TSQLiteQuery;
begin
  Result := 0;

  if BookRecord.FileName = '' then
    Exit;

  BookRecord.Normalize;

  Assert(BookRecord.AuthorCount > 0);
  for i := 0 to BookRecord.AuthorCount - 1 do
    BookRecord.Authors[i].AuthorID := InsertAuthorIfMissing(BookRecord.Authors[i], Cache);

  BookRecord.SeriesID := FindOrCreateSeries(BookRecord.Series, Cache);

  NameConflict := CheckFileName and IsFileNameConflict(BookRecord, FullCheck);
  if not NameConflict then
  begin
    Assert(BookRecord.GenreCount > 0);
    for i := 0 to BookRecord.GenreCount - 1 do
    begin
      if BookRecord.Genres[i].Origin <> goCatalog then
        BookRecord.Genres[i] := ResolveGenreDraft(BookRecord.Genres[i])
      else if BookRecord.Genres[i].FB2GenreCode <> '' then
        BookRecord.Genres[i] := FGenreCache.ByFB2Code[BookRecord.Genres[i].FB2GenreCode]
      else
        BookRecord.Genres[i] := FGenreCache[BookRecord.Genres[i].GenreCode];
    end;
    if BookRecord.SeqNumber > 5000 then
      BookRecord.SeqNumber := 0;

    BookRecord.Review := Trim(BookRecord.Review);
    if BookRecord.Review <> '' then
      Include(BookRecord.BookProps, bpHasReview)
    else
      Exclude(BookRecord.BookProps, bpHasReview);
    BookRecord.Annotation := BookRecord.Annotation;

    query := FDatabase.NewQuery(SQL_INSERT);
    try
      if PreferredID>0 then query.SetParam(24,PreferredID) else query.SetNullParam(24);
      query.SetParam(0, BookRecord.Title);
      query.SetParam(1, BookRecord.Folder);
      query.SetParam(2, BookRecord.FileName);
      query.SetParam(3, BookRecord.FileExt);
      query.SetParam(4, BookRecord.InsideNo);
      if NO_SERIES_ID <> BookRecord.SeriesID then
      begin
        query.SetParam(5, BookRecord.SeriesID);
        query.SetParam(6, BookRecord.SeqNumber);
      end
      else
      begin
        query.SetNullParam(5);
        query.SetNullParam(6);
      end;
      query.SetParam(7, BookRecord.Size);
      query.SetParam(8, BookRecord.LibID);
      query.SetParam(9, bpIsDeleted in BookRecord.BookProps);
      query.SetParam(10, bpIsLocal in BookRecord.BookProps);
      query.SetParam(11, BookRecord.Date);
      query.SetParam(12, BookRecord.Lang);
      query.SetParam(13, BookRecord.LibRate);
      query.SetParam(14, BookRecord.KeyWords);
      query.SetParam(15, BookRecord.Rate);
      query.SetParam(16, BookRecord.Progress);

      if BookRecord.Review = '' then
        query.SetNullParam(17)
      else
        query.SetBlobParam(17, BookRecord.Review);

      if BookRecord.Annotation = '' then
        query.SetNullParam(18)
      else
        query.SetParam(18, BookRecord.Annotation);

      if BookRecord.Translators = '' then
        query.SetNullParam(19)
      else
        query.SetParam(19, BookRecord.Translators);
      if BookRecord.Publisher = '' then
        query.SetNullParam(20)
      else
        query.SetParam(20, BookRecord.Publisher);
      if BookRecord.City = '' then
        query.SetNullParam(21)
      else
        query.SetParam(21, BookRecord.City);
      if BookRecord.PubYear = 0 then
        query.SetNullParam(22)
      else
        query.SetParam(22, BookRecord.PubYear);
      if BookRecord.ISBN = '' then
        query.SetNullParam(23)
      else
        query.SetParam(23, BookRecord.ISBN);

      query.ExecSQL;

      BookRecord.BookKey.BookID := FDatabase.LastInsertRowID;
      BookRecord.BookKey.DatabaseID := CollectionID;
    finally
      query.Free;
    end;

    // Keep the normalized series list in sync with the legacy primary-series
    // columns. During batch imports the regular database triggers are disabled,
    // so this relationship has to be written explicitly.
    if BookRecord.SeriesID <> NO_SERIES_ID then
      FDatabase.ExecSQL(
        'INSERT OR REPLACE INTO Series_List ' +
        '(BookID, SeriesID, SeqNumber, IsPrimary, OrdNum) VALUES (?, ?, ?, 1, 0)',
        [BookRecord.BookKey.BookID, BookRecord.SeriesID, BookRecord.SeqNumber]
      );

    SetBookGenres(BookRecord.BookKey.BookID, BookRecord.Genres, False);
    SetBookAuthors(BookRecord.BookKey.BookID, BookRecord.Authors, False);
    if BookRecord.PublisherSeriesKnown and (Length(BookRecord.PublisherSeries) > 0) then
      SetBookPublisherSeries(BookRecord.BookKey, BookRecord.PublisherSeries);

    Result := BookRecord.BookKey.BookID;
  end;
end;

// BookID - это AUTOINCREMENT, он переприсваивается при полном переимпорте коллекции,
// поэтому сохранённые снаружи BookID (например, в группах) устаревают. LibID стабилен.
function TBookCollection_SQLite.ResolveBookID(const LibID: string; const CurrentBookID: Integer): Integer;
const
  SQL_CHECK = 'SELECT 1 FROM Books WHERE BookID = ? AND LibID = ? ';
  SQL_FIND  = 'SELECT BookID FROM Books WHERE LibID = ? ';
var
  query: TSQLiteQuery;
begin
  Result := CurrentBookID;

  // Для локальных коллекций LibID может быть пустым - сверять не с чем
  if (LibID = '') or (LibID = '0') then
    Exit;

  // Сначала проверяем текущий BookID: если он всё ещё указывает на книгу с этим
  // LibID, ничего искать не нужно. Это и быстрый путь, и защита от подмены книги,
  // если LibID в коллекции окажется неуникальным.
  query := FDatabase.NewQuery(SQL_CHECK);
  try
    query.SetParam(0, CurrentBookID);
    query.SetParam(1, LibID);
    query.Open;
    if not query.Eof then
      Exit;
  finally
    FreeAndNil(query);
  end;

  Result := 0;
  query := FDatabase.NewQuery(SQL_FIND);
  try
    query.SetParam(0, LibID);
    query.Open;
    if not query.Eof then
      Result := query.FieldAsInt(0);
  finally
    FreeAndNil(query);
  end;
end;

procedure TBookCollection_SQLite.GetBookRecord(const BookKey: TBookKey; out BookRecord: TBookRecord; const LoadMemos: Boolean);
const
  SQL =
    'SELECT ' +
    'b.Title, b.Folder, b.FileName, b.Ext, b.InsideNo, ' +
    'b.SeriesID, b.SeqNumber, b.BookSize, b.LibID, ' +
    'b.IsDeleted, b.IsLocal, b.UpdateDate, b.Lang, b.LibRate, ' +
    'b.KeyWords, b.Rate, b.Progress, b.Review, b.Annotation, ' +
    'b.Translators, b.Publisher, b.City, b.PubYear, b.ISBN, preferred.SourceName ' +
    'FROM Books b LEFT JOIN CatalogPreferredSource preferred ON preferred.BookID=b.BookID ' +
    'WHERE b.BookID = ?';
var
  Table: TSQLiteQuery;
  SavedKey: TBookKey;
begin
  // A caller may reload GetBookRecord(Book.BookKey, Book, ...). Preserve the
  // scalar input before clearing the output record that owns the same field.
  SavedKey := BookKey;
  BookRecord.Clear;

  if SavedKey.DatabaseID = CollectionID then
  begin
    Table := FDatabase.NewQuery(SQL);
    try
      Table.SetParam(0, SavedKey.BookID);
      Table.Open;

      Assert(not Table.Eof);

      BookRecord.NodeType := ntBookInfo;
      BookRecord.BookKey := SavedKey;
      BookRecord.Title := Table.FieldAsString(0);
      BookRecord.Folder := Table.FieldAsString(1);
      BookRecord.FileName := Table.FieldAsString(2);
      BookRecord.FileExt := Table.FieldAsString(3);
      BookRecord.InsideNo := Table.FieldAsInt(4);
      if not Table.FieldIsNull(5) then
      begin
        BookRecord.SeriesID := Table.FieldAsInt(5);
        BookRecord.Series := GetSeriesTitle(BookRecord.SeriesID);
        BookRecord.SeqNumber := Table.FieldAsInt(6);
      end;
      BookRecord.Size := Table.FieldAsInt(7);
      BookRecord.LibID := Table.FieldAsString(8);

      if Table.FieldAsBoolean(9) then
        Include(BookRecord.BookProps, bpIsDeleted)
      else
        Exclude(BookRecord.BookProps, bpIsDeleted);

      if Table.FieldAsBoolean(10) then
        Include(BookRecord.BookProps, bpIsLocal)
      else
        Exclude(BookRecord.BookProps, bpIsLocal);

      BookRecord.Date := Table.FieldAsDateTime(11);
      BookRecord.Lang := Table.FieldAsString(12);
      BookRecord.LibRate := Table.FieldAsInt(13);
      BookRecord.KeyWords := Table.FieldAsString(14);
      BookRecord.Rate := Table.FieldAsInt(15);
      BookRecord.Progress := Table.FieldAsInt(16);
      BookRecord.CollectionRoot := CollectionRoot;
      if not Table.FieldIsNull(24) then BookRecord.CollectionName := Table.FieldAsString(24)
      else BookRecord.CollectionName := BookDisplaySource(BookRecord.LibID, VarToStr(GetProperty(PROP_DISPLAYNAME)));

      BookRecord.Translators := Table.FieldAsString(19);
      BookRecord.Publisher := Table.FieldAsString(20);
      BookRecord.City := Table.FieldAsString(21);
      if not Table.FieldIsNull(22) then
        BookRecord.PubYear := Table.FieldAsInt(22);
      BookRecord.ISBN := Table.FieldAsString(23);

      if (not Table.FieldIsNull(17)) then
        Include(BookRecord.BookProps, bpHasReview)
      else
        Exclude(BookRecord.BookProps, bpHasReview);

      GetBookGenres(SavedKey.BookID, BookRecord.Genres, @(BookRecord.RootGenre));
      GetBookAuthors(SavedKey.BookID, BookRecord.Authors);

      if LoadMemos then
      begin
        BookRecord.Review := Table.FieldAsBlobString(17);
        BookRecord.Annotation := Table.FieldAsString(18);
        BookRecord.PublisherSeries := GetBookPublisherSeries(SavedKey);
        BookRecord.PublisherSeriesKnown := True;
      end;
    finally
      FreeAndNil(Table);
    end;
  end
  else
    FSystemData.GetBookRecord(SavedKey, BookRecord);
end;

constructor TBookCollection_SQLite.TBookSeriesReadStreamImpl.Create(Collection: TBookCollection_SQLite);
begin
  inherited Create; FCollection:=Collection;
  FQuery:=Collection.FDatabase.NewQuery(
    'SELECT sl.BookID,s.SeriesID,s.SeriesTitle,sl.SeqNumber,sl.IsPrimary ' +
    'FROM Series_List sl INNER JOIN Series s ON s.SeriesID=sl.SeriesID ' +
    'ORDER BY sl.BookID,sl.IsPrimary DESC,sl.OrdNum,s.SeriesTitle');
  FQuery.Open;
end;

destructor TBookCollection_SQLite.TBookSeriesReadStreamImpl.Destroy;
begin FQuery.Free; inherited; end;

function TBookCollection_SQLite.TBookSeriesReadStreamImpl.ReadBook(BookID: Integer): TBookSeries;
var Count: Integer;
begin
  if BookID<FLastBookID then raise EArgumentException.Create('Series stream requires increasing book IDs');
  if BookID=FLastBookID then Exit(Copy(FLastSeries));
  FLastBookID:=BookID; Result:=nil;
  while not FQuery.Eof and (FQuery.FieldAsInt(0)<BookID) do FQuery.Next;
  Count:=0;
  while not FQuery.Eof and (FQuery.FieldAsInt(0)=BookID) do
  begin
    SetLength(Result,Count+1); Result[Count].SeriesID:=FQuery.FieldAsInt(1);
    Result[Count].SeriesTitle:=FQuery.FieldAsString(2);
    if FQuery.FieldIsNull(3) then Result[Count].SeqNumber:=0 else Result[Count].SeqNumber:=FQuery.FieldAsInt(3);
    Result[Count].IsPrimary:=FQuery.FieldAsBoolean(4); Inc(Count); FQuery.Next;
  end;
  FLastSeries:=Copy(Result);
end;

function TBookCollection_SQLite.OpenBookSeriesReadStream: IBookSeriesReadStream;
begin Result:=TBookSeriesReadStreamImpl.Create(Self); end;

function TBookCollection_SQLite.GetBookSeries(const BookKey: TBookKey): TBookSeries;
const
  SQL =
    'SELECT s.SeriesID, s.SeriesTitle, sl.SeqNumber, sl.IsPrimary ' +
    'FROM Series_List sl INNER JOIN Series s ON s.SeriesID = sl.SeriesID ' +
    'WHERE sl.BookID = ? ORDER BY sl.IsPrimary DESC, sl.OrdNum, s.SeriesTitle';
var
  Query: TSQLiteQuery;
  Count: Integer;
begin
  SetLength(Result, 0);

  if BookKey.DatabaseID <> CollectionID then
  begin
    Result := FSystemData.GetCollection(BookKey.DatabaseID).GetBookSeries(BookKey);
    Exit;
  end;

  Query := FDatabase.NewQuery(SQL);
  try
    Query.SetParam(0, BookKey.BookID);
    Query.Open;
    Count := 0;
    while not Query.Eof do
    begin
      SetLength(Result, Count + 1);
      Result[Count].SeriesID := Query.FieldAsInt(0);
      Result[Count].SeriesTitle := Query.FieldAsString(1);
      if Query.FieldIsNull(2) then
        Result[Count].SeqNumber := 0
      else
        Result[Count].SeqNumber := Query.FieldAsInt(2);
      Result[Count].IsPrimary := Query.FieldAsBoolean(3);
      Inc(Count);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

function TBookCollection_SQLite.FindNextSeriesBook(const BookKey: TBookKey; SeriesID: Integer;
  out Next: TBookRecord): Boolean;
const SQL =
  'SELECT following.BookID, following.SeqNumber, s.SeriesTitle ' +
  'FROM Series_List reading ' +
  'JOIN Series s ON s.SeriesID=reading.SeriesID ' +
  'JOIN Books source ON source.BookID=reading.BookID ' +
  'JOIN Series_List following ON following.SeriesID=reading.SeriesID AND following.SeqNumber>reading.SeqNumber ' +
  'JOIN Books b ON b.BookID=following.BookID AND b.Lang IS source.Lang ' +
  'WHERE reading.BookID=? AND reading.SeriesID=? AND reading.SeqNumber>0 AND b.IsDeleted=0 ' +
  'ORDER BY following.SeqNumber LIMIT 2';
var Query: TSQLiteQuery; Key: TBookKey; Sequence: Integer; Title: string;
begin
  Next:=Default(TBookRecord);
  Result:=False;
  if (BookKey.DatabaseID<>CollectionID) or (BookKey.BookID<=0) or (SeriesID<=0) then Exit;
  Query:=FDatabase.NewQuery(SQL);
  try
    Query.SetParam(0,BookKey.BookID);
    Query.SetParam(1,SeriesID);
    Query.Open;
    if Query.Eof then Exit;
    Key:=CreateBookKey(Query.FieldAsInt(0),CollectionID);
    Sequence:=Query.FieldAsInt(1);
    Title:=Query.FieldAsString(2);
    Query.Next;
    // Different editions may share a number. Leave the choice to the reader.
    if not Query.Eof and (Query.FieldAsInt(1)=Sequence) then Exit;
  finally Query.Free; end;
  GetBookRecord(Key,Next,False);
  Result:=Next.BookKey.IsSameAs(Key) and not (bpIsDeleted in Next.BookProps);
  if Result then
  begin
    Next.SeriesID:=SeriesID;
    Next.Series:=Title;
    Next.SeqNumber:=Sequence;
  end;
end;

function TBookCollection_SQLite.GetBookPublisherSeries(
  const BookKey: TBookKey): TBookSeries;
var
  Query: TSQLiteQuery;
begin
  Result := nil;
  if BookKey.DatabaseID <> CollectionID then
    Exit(FSystemData.GetCollection(BookKey.DatabaseID).GetBookPublisherSeries(BookKey));
  Query := FDatabase.NewQuery(
    'SELECT s.SeriesID, s.SeriesTitle, sl.SeqNumber FROM PublisherSeries_List sl ' +
    'INNER JOIN PublisherSeries s ON s.SeriesID = sl.SeriesID ' +
    'WHERE sl.BookID = ? ORDER BY sl.OrdNum, s.SeriesID');
  try
    Query.SetParam(0, BookKey.BookID);
    Query.Open;
    while not Query.Eof do
    begin
      TSeriesHelper.Add(Result, Query.FieldAsInt(0), Query.FieldAsString(1),
        Query.FieldAsInt(2), False);
      Query.Next;
    end;
  finally
    Query.Free;
  end;
end;

procedure TBookCollection_SQLite.MergePublisherSeries(const OldIDs: TArray<Integer>; TargetID: Integer;
  const Title: string; const CheckCanceled: TProc);
const
  RememberTitle = 'INSERT INTO PublisherSeriesCatalogAliases(Title, SeriesID) ' +
    'SELECT SeriesTitle, ? FROM PublisherSeries WHERE SeriesID=? ' +
    'ON CONFLICT(Title) DO UPDATE SET SeriesID=excluded.SeriesID';
begin
  if not InBulkOperation or (Length(OldIDs)=0) or (TargetID<=0) or (Title.Trim='') then
    raise EInvalidOperation.Create('Для объединения книжных серий нужен действующий план изменений.');
  if (FDatabase.QuerySingleInt('SELECT COUNT(*) FROM PublisherSeries WHERE SeriesID=?',[TargetID])<>1) or
    (FDatabase.QuerySingleInt('SELECT COUNT(*) FROM PublisherSeries WHERE SeriesID IN ('+
      SQLIntegerIDs(OldIDs)+') AND SeriesID<>?',[TargetID])<>Length(OldIDs)) then
    raise EInvalidOperation.Create('Выбранные книжные серии изменились. Повторите объединение.');
  for var OldID in OldIDs do
  begin
    if Assigned(CheckCanceled) then CheckCanceled();
    FDatabase.ExecSQL(RememberTitle,[TargetID,OldID]);
    FDatabase.ExecSQL('UPDATE PublisherSeriesCatalogAliases SET SeriesID=? WHERE SeriesID=?',[TargetID,OldID]);
    FDatabase.ExecSQL('INSERT INTO PublisherSeries_List (BookID, SeriesID, SeqNumber, OrdNum) ' +
      'SELECT BookID, ?, SeqNumber, OrdNum FROM PublisherSeries_List WHERE SeriesID=? ' +
      'ON CONFLICT(BookID,SeriesID) DO UPDATE SET SeqNumber=excluded.SeqNumber ' +
      'WHERE PublisherSeries_List.SeqNumber=0 AND excluded.SeqNumber<>0',[TargetID,OldID]);
    FDatabase.ExecSQL('DELETE FROM PublisherSeries_List WHERE SeriesID=?',[OldID]);
    FDatabase.ExecSQL('DELETE FROM PublisherSeries WHERE SeriesID=?',[OldID]);
  end;
  // A former spelling stays resolvable when the book files are indexed again.
  if FDatabase.QuerySingleString('SELECT SeriesTitle FROM PublisherSeries WHERE SeriesID=?',[TargetID])<>Title then
  begin
    FDatabase.ExecSQL(RememberTitle,[TargetID,TargetID]);
    FDatabase.ExecSQL('UPDATE PublisherSeries SET SeriesTitle=?,SearchSeriesTitle=MHL_UPPER(?) WHERE SeriesID=?',
      [Title,Title,TargetID]);
  end;
end;

procedure TBookCollection_SQLite.MergePublishers(const KeysJSON, Name: string);
begin
  if not InBulkOperation or (PublisherSearchKey(Name) = '') then
    raise EInvalidOperation.Create('Для объединения издательств нужен действующий план изменений.');
  FDatabase.ExecSQL('UPDATE Books AS b SET Publisher=? WHERE b.Publisher<>'''' AND b.Publisher COLLATE BINARY<>? ' +
    'AND ' + SQL_PUBLISHER_KEY + ' IN (SELECT value FROM json_each(?))', [Name, Name, KeysJSON]);
end;

procedure TBookCollection_SQLite.SetBookPublisherSeries(
  const BookKey: TBookKey; const Series: TBookSeries);
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetBookPublisherSeries(BookKey, Series)
  else
    InternalSetBookPublisherSeries(BookKey, Series, '');
end;

procedure TBookCollection_SQLite.CompletePublisherSeriesIndex(
  const BookKey: TBookKey; const Series: TBookSeries; const SourceKey: string;
  const Publisher: string; const ExpectedBook: PBookRecord);
begin
  if SourceKey = '' then
    raise EArgumentException.Create('Publisher index source key must not be empty');
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).CompletePublisherSeriesIndex(
      BookKey, Series, SourceKey, Publisher, ExpectedBook)
  else
    InternalSetBookPublisherSeries(BookKey, Series, SourceKey, Publisher, ExpectedBook);
end;

procedure TBookCollection_SQLite.InternalSetBookPublisherSeries(
  const BookKey: TBookKey; const Series: TBookSeries; const SourceKey: string;
  const Publisher: string; const ExpectedBook: PBookRecord);
var
  Item: TBookSeriesData;
  NumberQuery: TSQLiteQuery;
  MergedNumbers: TArray<TPair<Integer,Integer>>;
  Title: string;
  SeriesID, Number, Position: Integer;
begin
  if FDatabase.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE BookID = ?',
    [BookKey.BookID]) = 0 then
    raise Exception.Create('Книга не найдена в коллекции');

  // A savepoint makes replacement atomic both on its own and in an import or
  // indexing transaction. Empty metadata is an intentional replacement.
  FDatabase.ExecSQL('SAVEPOINT PublisherSeriesUpdate');
  try
    if (SourceKey<>MANUAL_PUBLISHER_SERIES_KEY) and
      (FDatabase.QuerySingleInt('SELECT COUNT(*) FROM PublisherSeries_Index WHERE BookID=? AND SourceKey=?',
        [BookKey.BookID,MANUAL_PUBLISHER_SERIES_KEY])>0) then
    begin
      FDatabase.ExecSQL('RELEASE SAVEPOINT PublisherSeriesUpdate');
      Exit;
    end;
    if Assigned(ExpectedBook) then
    begin
      // Compare the persisted identity under the same transaction as every
      // metadata write. Never reload ExpectedBook from the current catalog:
      // its root and row fields describe the source that was actually parsed.
      if not ExpectedBook^.BookKey.IsSameAs(BookKey) or
        (ExpectedBook^.CollectionRoot = '') or
        not SameText(ExcludeTrailingPathDelimiter(ExpandFileName(ExpectedBook^.CollectionRoot)),
          ExcludeTrailingPathDelimiter(ExpandFileName(
            FSystemData.GetCollectionInfo(CollectionID).RootFolder))) or
        (FDatabase.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE BookID=? ' +
          'AND LibID COLLATE BINARY=? AND COALESCE(Folder,'''') COLLATE BINARY=? ' +
          'AND FileName COLLATE BINARY=? AND Ext COLLATE BINARY=? ' +
          'AND InsideNo=? AND COALESCE(BookSize,0)=?',
          [BookKey.BookID, ExpectedBook^.LibID, ExpectedBook^.Folder,
           ExpectedBook^.FileName, ExpectedBook^.FileExt, ExpectedBook^.InsideNo,
           ExpectedBook^.Size]) <> 1) then
        raise Exception.Create('Книга или папка коллекции изменились во время чтения FB2. Метаданные не сохранены.');
    end;
    // Keep the chosen number if automatic indexing finds an earlier spelling.
    if (Length(Series)>0) and (SourceKey<>MANUAL_PUBLISHER_SERIES_KEY) then
    begin
      NumberQuery:=FDatabase.NewQuery('SELECT p.SeriesID,p.SeqNumber FROM PublisherSeries_List p ' +
        'WHERE p.BookID=? AND p.SeqNumber<>0 AND EXISTS (SELECT 1 FROM PublisherSeriesCatalogAliases a ' +
        'WHERE a.SeriesID=p.SeriesID)',[BookKey.BookID]);
      try
        NumberQuery.Open;
        while not NumberQuery.Eof do
        begin
          MergedNumbers:=MergedNumbers+[TPair<Integer,Integer>.Create(NumberQuery.FieldAsInt(0),NumberQuery.FieldAsInt(1))];
          NumberQuery.Next;
        end;
      finally NumberQuery.Free; end;
    end;
    FDatabase.ExecSQL('DELETE FROM PublisherSeries_List WHERE BookID = ?',
      [BookKey.BookID]);
    Position := 0;
    for Item in Series do
    begin
      Title := Trim(Item.SeriesTitle);
      if Title = '' then Continue;
      SeriesID := FDatabase.QuerySingleInt(
        'SELECT a.SeriesID FROM PublisherSeriesCatalogAliases a JOIN PublisherSeries p USING(SeriesID) ' +
        'WHERE a.Title=?',[Title]);
      if SeriesID=0 then
      begin
        FDatabase.ExecSQL('INSERT OR IGNORE INTO PublisherSeries (SeriesTitle, SearchSeriesTitle) ' +
          'VALUES (?, MHL_UPPER(?))',[Title,Title]);
        SeriesID:=FDatabase.QuerySingleInt('SELECT SeriesID FROM PublisherSeries WHERE SeriesTitle=?',[Title]);
      end;
      Number := Item.SeqNumber;
      if Number < 0 then Number := 0;
      for var Pair in MergedNumbers do
        if Pair.Key=SeriesID then
        begin
          Number:=Pair.Value;
          Break;
        end;
      FDatabase.ExecSQL(
        'INSERT INTO PublisherSeries_List (BookID, SeriesID, SeqNumber, OrdNum) VALUES (?, ?, ?, ?) ' +
        'ON CONFLICT(BookID,SeriesID) DO UPDATE SET SeqNumber=excluded.SeqNumber ' +
        'WHERE PublisherSeries_List.SeqNumber=0 AND excluded.SeqNumber<>0 AND EXISTS ' +
        '(SELECT 1 FROM PublisherSeriesCatalogAliases WHERE SeriesID=excluded.SeriesID)',
        [BookKey.BookID, SeriesID, Number, Position]);
      Inc(Position);
    end;
    // Enrich missing information only. An existing publisher, including a
    // user's edit, is never replaced by a description from the source book.
    if Trim(Publisher) <> '' then
      FDatabase.ExecSQL('UPDATE Books SET Publisher = ? WHERE BookID = ? ' +
        'AND trim(COALESCE(Publisher, '''')) = ''''',
        [Trim(Publisher), BookKey.BookID]);
    // A successful empty result is still indexed. Other metadata writers
    // invalidate the completion marker instead of claiming a source was read.
    if SourceKey = '' then
      FDatabase.ExecSQL('DELETE FROM PublisherSeries_Index WHERE BookID = ?',
        [BookKey.BookID])
    else
      FDatabase.ExecSQL(
        'INSERT OR REPLACE INTO PublisherSeries_Index (BookID, SourceKey) VALUES (?, ?)',
        [BookKey.BookID, SourceKey]);
    FDatabase.ExecSQL('RELEASE SAVEPOINT PublisherSeriesUpdate');
  except
    FDatabase.ExecSQL('ROLLBACK TO SAVEPOINT PublisherSeriesUpdate');
    FDatabase.ExecSQL('RELEASE SAVEPOINT PublisherSeriesUpdate');
    raise;
  end;
end;

procedure TBookCollection_SQLite.AddBookSeries(const BookID: Integer;
  const SeriesTitle: string; const SeqNumber: Integer; Cache: TImportCache);
const
  SQL_INSERT =
    'INSERT OR IGNORE INTO Series_List ' +
    '(BookID, SeriesID, SeqNumber, IsPrimary, OrdNum) VALUES (?, ?, ?, ?, ?)';
var
  SeriesID: Integer;
  PrimarySeriesID: Integer;
  NormalizedSeqNumber: Integer;
  OrdNum: Integer;
  IsPrimary: Boolean;
begin
  if Trim(SeriesTitle) = NO_SERIES_TITLE then
    Exit;

  SeriesID := FindOrCreateSeries(SeriesTitle, Cache);
  if SeriesID = NO_SERIES_ID then
    Exit;

  NormalizedSeqNumber := SeqNumber;
  if NormalizedSeqNumber > 5000 then
    NormalizedSeqNumber := 0;

  PrimarySeriesID := FDatabase.QuerySingleInt(
    'SELECT IFNULL(SeriesID, -1) FROM Books WHERE BookID = ?', [BookID]);
  IsPrimary := PrimarySeriesID = NO_SERIES_ID;
  OrdNum := FDatabase.QuerySingleInt(
    'SELECT IFNULL(MAX(OrdNum), -1) + 1 FROM Series_List WHERE BookID = ?', [BookID]);

  FDatabase.ExecSQL(SQL_INSERT,
    [BookID, SeriesID, NormalizedSeqNumber, IsPrimary, OrdNum]);

  if IsPrimary then
    FDatabase.ExecSQL(
      'UPDATE Books SET SeriesID = ?, SeqNumber = ? WHERE BookID = ?',
      [SeriesID, NormalizedSeqNumber, BookID]);
end;

procedure TBookCollection_SQLite.UpdateAuthor(Author : PAuthorData);
const
  SQL_INSERT =
    'UPDATE Authors SET ' +
    'FirstName = ?,     MiddleName = ?,    LastName = ? ' +
    'WHERE AuthorID = ? ';
var
  query: TSQLiteQuery;
begin
  query := FDatabase.NewQuery(SQL_INSERT);
  try
    query.SetParam(0, Author.FirstName);
    query.SetParam(1, Author.MiddleName);
    query.SetParam(2, Author.LastName);
    query.SetParam(3, Author.AuthorID);
    query.ExecSQL;
  finally
    query.Free;
  end;
end;

procedure TBookCollection_SQLite.MergeSelectedAuthors(const AuthorIDs: TArray<Integer>; const Target: TAuthorData);
var AuthorID: Integer; Updated: TAuthorData;
begin
  if not InBulkOperation then raise EInvalidOperation.Create('Авторы объединяются внутри операции с каталогом.');
  if (Target.AuthorID <= 0) or (Target.GetFullName = '') then
    raise EArgumentException.Create('Укажите имя объединённого автора.');
  for AuthorID in AuthorIDs do
  begin
    FDatabase.ExecSQL('INSERT INTO AuthorCatalogAliases(LastName,FirstName,MiddleName,AuthorID) ' +
      'SELECT LastName,IFNULL(FirstName,''''),IFNULL(MiddleName,''''),? FROM Authors WHERE AuthorID=? ' +
      'ON CONFLICT(LastName,FirstName,MiddleName) DO UPDATE SET AuthorID=excluded.AuthorID',
      [Target.AuthorID, AuthorID]);
    if AuthorID = Target.AuthorID then Continue;
    FDatabase.ExecSQL('UPDATE AuthorCatalogAliases SET AuthorID=? WHERE AuthorID=?', [Target.AuthorID, AuthorID]);
    FDatabase.ExecSQL('INSERT OR IGNORE INTO Author_List(AuthorID,BookID) ' +
      'SELECT ?,BookID FROM Author_List WHERE AuthorID=?', [Target.AuthorID, AuthorID]);
    FDatabase.ExecSQL('DELETE FROM Author_List WHERE AuthorID=?', [AuthorID]);
    FDatabase.ExecSQL('DELETE FROM Authors WHERE AuthorID=?', [AuthorID]);
  end;
  Updated := Target;
  UpdateAuthor(@Updated);
end;

procedure TBookCollection_SQLite.BeginMetadataFillBatch;
begin
  if FMetadataFillBatch or FDatabase.InTransaction then
    raise EInvalidOperation.Create('Другая операция меняет коллекцию; повторите позже');
  if not Supports(FSystemData, IMetadataCollectionRootGuard, FMetadataRootGuard) then
    raise ENotSupportedException.Create('Эта коллекция не поддерживает безопасную сверку папки');
  FMetadataRootGuard.BeginMetadataRootGuard;
  try
    FDatabase.Start;
    FDatabase.BeginQueryBatch; FMetadataFillBatch := True;
  except
    if FDatabase.InTransaction then try FDatabase.Rollback; except end;
    try FMetadataRootGuard.EndMetadataRootGuard; finally FMetadataRootGuard := nil; end;
    raise;
  end;
end;

procedure TBookCollection_SQLite.EndMetadataFillBatch(Commit: Boolean);
begin
  if not FMetadataFillBatch then raise EInvalidOperation.Create('Нет транзакции заполнения сведений');
  try
  try
    if Commit then
    begin
      if not FDatabase.InTransaction then
        raise EInvalidOperation.Create('Транзакция заполнения была отменена; изменения не сохранены');
      FDatabase.Commit;
    end
    else if FDatabase.InTransaction then FDatabase.Rollback;
  except
    if FDatabase.InTransaction then
      try FDatabase.Rollback; except end;
    raise;
  end;
  finally
    FMetadataFillBatch := False;
    try FDatabase.EndQueryBatch;
    finally
      try FMetadataRootGuard.EndMetadataRootGuard;
      finally FMetadataRootGuard := nil; end;
    end;
  end;
end;

function TBookCollection_SQLite.MetadataCollectionRoot: string;
begin Result := FSystemData.GetCollectionInfo(CollectionID).RootFolder; end;

function TBookCollection_SQLite.MetadataBookCount: Int64;
begin
  Result := FDatabase.QuerySingleInt('SELECT COUNT(*) FROM Books WHERE BookID>0 AND IsLocal=1');
end;

function TBookCollection_SQLite.ReadMetadataBatch(AfterBookID, Limit: Integer): TArray<TBookRecord>;
var Query: TSQLiteQuery; Book: TBookRecord; Count: Integer; Root: string;
begin
  if (AfterBookID < 0) or (Limit < 1) or (Limit > 1000) then
    raise EArgumentException.Create('Invalid metadata batch bounds');
  Root := FSystemData.GetCollectionInfo(CollectionID).RootFolder;
  // Existing values need only an empty/nonempty marker. Never copy a large
  // annotation, review, author list or personal payload into the preview.
  // Use a printable marker: Delphi Trim removes control characters such as #1.
  Query := FDatabase.NewQuery('SELECT BookID,substr(Title,1,512),Folder,FileName,Ext,InsideNo,LibID,' +
    'BookSize,IsDeleted,' +
    'CASE WHEN trim(COALESCE(Publisher,''''))='''' THEN '''' ELSE ''x'' END,' +
    'CASE WHEN trim(COALESCE(City,''''))='''' THEN '''' ELSE ''x'' END,PubYear,' +
    'CASE WHEN trim(COALESCE(ISBN,''''))='''' THEN '''' ELSE ''x'' END,' +
    'CASE WHEN trim(COALESCE(Translators,''''))='''' THEN '''' ELSE ''x'' END,' +
    'CASE WHEN trim(COALESCE(Annotation,''''))='''' THEN '''' ELSE ''x'' END ' +
    'FROM Books WHERE BookID>? AND IsLocal=1 ORDER BY BookID LIMIT ?', [AfterBookID,Limit]);
  try
    Query.Open; Count := 0; SetLength(Result, Limit);
    while not Query.Eof do
    begin
      Book := Default(TBookRecord); Book.NodeType := ntBookInfo;
      Book.BookKey := CreateBookKey(Query.FieldAsInt(0),CollectionID);
      Book.Title := Query.FieldAsString(1); Book.Folder := Query.FieldAsString(2);
      Book.FileName := Query.FieldAsString(3); Book.FileExt := Query.FieldAsString(4);
      Book.InsideNo := Query.FieldAsInt(5); Book.LibID := Query.FieldAsString(6);
      Book.Size := Query.FieldAsInt(7); Include(Book.BookProps,bpIsLocal);
      if Query.FieldAsBoolean(8) then Include(Book.BookProps,bpIsDeleted);
      Book.Publisher := Query.FieldAsString(9); Book.City := Query.FieldAsString(10);
      Book.PubYear := Query.FieldAsInt(11); Book.ISBN := Query.FieldAsString(12);
      Book.Translators := Query.FieldAsString(13); Book.Annotation := Query.FieldAsString(14);
      Book.CollectionRoot := Root; Book.CollectionName := CollectionDisplayName;
      Result[Count] := Book; Inc(Count); Query.Next;
    end;
    SetLength(Result,Count);
  finally Query.Free; end;
end;

function TBookCollection_SQLite.FillEmptyMetadata(const Expected, Values: TBookRecord;
  const Fields: TMetadataSyncFields; const SourceStillMatches: TFunc<Boolean>;
  out Updated: TMetadataSyncFields): TMetadataFillResult;
var Query: TSQLiteQuery; Current: TBookRecord; Savepoint, Column, Text: string;
  ID: TGUID; Field: TMetadataSyncField; Released, OwnRootGuard: Boolean;
  RootGuard: IMetadataCollectionRootGuard;
  procedure WriteText(const Name, Value: string);
  begin
    FDatabase.ExecSQL('UPDATE Books SET '+Name+'=? WHERE BookID=? AND trim(COALESCE('+Name+',''''))=''''',
      [Value,Expected.BookKey.BookID]);
    if FDatabase.QuerySingleInt('SELECT changes()') <> 1 then
      raise Exception.Create('Запись сведений не подтверждена: '+Name);
  end;
begin
  Result := mfrIdentityChanged; Updated := [];
  if (Expected.BookKey.DatabaseID <> CollectionID) or (Expected.BookKey.BookID <= 0) or
    (Expected.CollectionRoot = '') or not Assigned(SourceStillMatches) then Exit;
  OwnRootGuard := not FMetadataFillBatch;
  if OwnRootGuard then
  begin
    // A standalone savepoint also reserves the SystemDB root first. It must
    // not silently join somebody else's catalog or personal transaction.
    if FDatabase.InTransaction then
      raise EInvalidOperation.Create('Другая операция меняет коллекцию; повторите позже');
    if not Supports(FSystemData, IMetadataCollectionRootGuard, RootGuard) then
      raise ENotSupportedException.Create('Нет безопасной сверки папки коллекции');
    RootGuard.BeginMetadataRootGuard;
  end;
  try
  CreateGUID(ID); Savepoint := 'MetadataFill'+StringReplace(StringReplace(
    StringReplace(GUIDToString(ID),'{','',[rfReplaceAll]),'}','',[rfReplaceAll]),'-','',[rfReplaceAll]);
  Released := False; FDatabase.ExecSQL('SAVEPOINT '+Savepoint);
  try
    if not SameText(ExcludeTrailingPathDelimiter(ExpandFileName(Expected.CollectionRoot)),
      ExcludeTrailingPathDelimiter(ExpandFileName(FSystemData.GetCollectionInfo(CollectionID).RootFolder))) then
    begin FDatabase.ExecSQL('RELEASE SAVEPOINT '+Savepoint); Released := True; Exit; end;
    Query := FDatabase.NewQuery('SELECT '+
      'CASE WHEN trim(COALESCE(Publisher,''''))='''' THEN '''' ELSE ''x'' END,'+
      'CASE WHEN trim(COALESCE(City,''''))='''' THEN '''' ELSE ''x'' END,PubYear,'+
      'CASE WHEN trim(COALESCE(ISBN,''''))='''' THEN '''' ELSE ''x'' END,'+
      'CASE WHEN trim(COALESCE(Translators,''''))='''' THEN '''' ELSE ''x'' END,'+
      'CASE WHEN trim(COALESCE(Annotation,''''))='''' THEN '''' ELSE ''x'' END '+
      'FROM Books WHERE BookID=? AND LibID COLLATE BINARY=? AND COALESCE(Folder,'''') COLLATE BINARY=? '+
      'AND FileName COLLATE BINARY=? AND Ext COLLATE BINARY=? AND InsideNo=? '+
      'AND COALESCE(BookSize,0)=? AND IsLocal=1 AND COALESCE(IsDeleted,0)=0',
      [Expected.BookKey.BookID,Expected.LibID,Expected.Folder,Expected.FileName,
       Expected.FileExt,Expected.InsideNo,Expected.Size]);
    try
      Query.Open;
      if Query.Eof then
      begin Query.Reset; FDatabase.ExecSQL('RELEASE SAVEPOINT '+Savepoint); Released := True; Exit; end;
      Current := Default(TBookRecord);
      Current.Publisher := Query.FieldAsString(0); Current.City := Query.FieldAsString(1);
      Current.PubYear := Query.FieldAsInt(2); Current.ISBN := Query.FieldAsString(3);
      Current.Translators := Query.FieldAsString(4); Current.Annotation := Query.FieldAsString(5);
      Updated := MissingMetadataFields(Current,Values,Fields);
    finally Query.Free; end;
    if not SourceStillMatches() then
    begin Updated := []; FDatabase.ExecSQL('RELEASE SAVEPOINT '+Savepoint); Released := True; Exit; end;
    for Field := Low(Field) to High(Field) do
      if Field in Updated then
      begin
        case Field of
          msfPublisher: begin Column := 'Publisher'; Text := Trim(Values.Publisher); end;
          msfCity: begin Column := 'City'; Text := Trim(Values.City); end;
          msfISBN: begin Column := 'ISBN'; Text := Trim(Values.ISBN); end;
          msfTranslators: begin Column := 'Translators'; Text := Trim(Values.Translators); end;
          msfAnnotation: begin Column := 'Annotation'; Text := Values.Annotation; end;
        else Column := ''; Text := ''; end;
        if Field = msfPubYear then
        begin
          FDatabase.ExecSQL('UPDATE Books SET PubYear=? WHERE BookID=? AND COALESCE(PubYear,0)=0',
            [Values.PubYear,Expected.BookKey.BookID]);
          if FDatabase.QuerySingleInt('SELECT changes()') <> 1 then
            raise Exception.Create('Запись года издания не подтверждена');
        end else WriteText(Column,Text);
      end;
    FDatabase.ExecSQL('RELEASE SAVEPOINT '+Savepoint); Released := True;
    if Updated = [] then Result := mfrUnchanged else Result := mfrChanged;
  except
    Updated := [];
    if not Released then
    begin
      // RAISE(ROLLBACK) can already have removed the savepoint. Preserve the
      // original error; cleanup failure must never turn a failure into success.
      try FDatabase.ExecSQL('ROLLBACK TO SAVEPOINT '+Savepoint); except end;
      try FDatabase.ExecSQL('RELEASE SAVEPOINT '+Savepoint); except end;
    end;
    raise;
  end;
  finally
    if OwnRootGuard then RootGuard.EndMetadataRootGuard;
  end;
end;

procedure TBookCollection_SQLite.StorePackingPublisherMetadata(const Book:TBookRecord;
  const Root:string; PayloadAvailable:Boolean);
begin
  if not InBulkOperation or (Book.BookKey.DatabaseID<>CollectionID) then
    raise EInvalidOperation.Create('Сведения издателя должны относиться к активному обновлению этой коллекции.');
  StorePackingPublisher(FDatabase,Book,Root,PayloadAvailable);
end;

procedure TBookCollection_SQLite.SetImportedBookLocation(BookID: Integer; const Folder: string; InsideNo: Integer);
begin
  if not InBulkOperation then raise EInvalidOperation.Create('Путь импорта сохраняется внутри обновления каталога.');
  FDatabase.ExecSQL('UPDATE Books SET Folder=?,InsideNo=? WHERE BookID=? AND (Folder IS NOT ? OR InsideNo IS NOT ?)',
    [Folder,InsideNo,BookID,Folder,InsideNo]);
end;

function TBookCollection_SQLite.GetCatalogRevision: string;
begin
  Result := IntToStr(FDatabase.QuerySingleInt('PRAGMA data_version')) + ':' +
    IntToStr(FDatabase.QuerySingleInt('SELECT total_changes()'));
end;

function TBookCollection_SQLite.CaptureContentDigest(const Check: TProc): string;
begin Result:=CatalogContentDigest(FDatabase,Check); end;

procedure TBookCollection_SQLite.RestoreCollectionBackup(const FileName: string);
begin
  FDatabase.RestoreFrom(FileName);
  InternalLoadGenres;
end;

function TBookCollection_SQLite.GetCatalogBookID(const SourceKey: string): Integer;
begin
  if not Assigned(FCatalogLookup) then
    FCatalogLookup := FDatabase.NewQuery('SELECT l.BookID FROM CatalogSourceBooks l '
      + 'INNER JOIN Books b ON b.BookID=l.BookID WHERE l.SourceKey=?');
  FCatalogLookup.Reset; FCatalogLookup.SetParam(0, SourceKey);
  try
    FCatalogLookup.Open; Result := 0;
    if not FCatalogLookup.Eof then Result := FCatalogLookup.FieldAsInt(0);
  finally FCatalogLookup.Reset; end;
end;

procedure TBookCollection_SQLite.SetCatalogBookID(const SourceKey: string; BookID: Integer);
begin
  if not Assigned(FCatalogWrite) then
    FCatalogWrite := FDatabase.NewQuery('INSERT INTO CatalogSourceBooks(SourceKey,BookID) VALUES(?,?) '+
      'ON CONFLICT(SourceKey) DO UPDATE SET BookID=excluded.BookID WHERE BookID IS NOT excluded.BookID');
  FCatalogWrite.Reset; FCatalogWrite.SetParam(0, SourceKey); FCatalogWrite.SetParam(1, BookID);
  try FCatalogWrite.Open; finally FCatalogWrite.Reset; end;
end;

procedure TBookCollection_SQLite.SetCatalogBookPreferredSource(const BookKey: TBookKey; const SourceName: string);
begin
  if not Assigned(FCatalogPreferredWrite) then
    FCatalogPreferredWrite := FDatabase.NewQuery('INSERT INTO CatalogPreferredSource(BookID,SourceName) VALUES(?,?) '+
      'ON CONFLICT(BookID) DO UPDATE SET SourceName=excluded.SourceName '+
      'WHERE SourceName COLLATE BINARY IS NOT excluded.SourceName');
  FCatalogPreferredWrite.Reset; FCatalogPreferredWrite.SetParam(0,BookKey.BookID);
  FCatalogPreferredWrite.SetParam(1,SourceName);
  try FCatalogPreferredWrite.Open; finally FCatalogPreferredWrite.Reset; end;
end;

procedure TBookCollection_SQLite.SetCatalogBookCopy(const SourceKey, SourceName: string;
  const Book: TBookRecord);
begin
  if not Assigned(FCatalogCopyWrite) then
    FCatalogCopyWrite := FDatabase.NewQuery('INSERT INTO CatalogBookCopies '
      + '(SourceKey,BookID,SourceName,Root,Folder,FileName,Ext,InsideNo,BookSize,LibID) '
      + 'VALUES(?,?,?,?,?,?,?,?,?,?) ON CONFLICT(SourceKey) DO UPDATE SET '
      + 'BookID=excluded.BookID,SourceName=excluded.SourceName,Root=excluded.Root,Folder=excluded.Folder,'
      + 'FileName=excluded.FileName,Ext=excluded.Ext,InsideNo=excluded.InsideNo,BookSize=excluded.BookSize,LibID=excluded.LibID '
      + 'WHERE BookID IS NOT excluded.BookID OR SourceName COLLATE BINARY IS NOT excluded.SourceName '
      + 'OR Root COLLATE BINARY IS NOT excluded.Root OR Folder COLLATE BINARY IS NOT excluded.Folder '
      + 'OR FileName COLLATE BINARY IS NOT excluded.FileName OR Ext COLLATE BINARY IS NOT excluded.Ext '
      + 'OR InsideNo IS NOT excluded.InsideNo OR BookSize IS NOT excluded.BookSize OR LibID COLLATE BINARY IS NOT excluded.LibID');
  FCatalogCopyWrite.Reset;
  FCatalogCopyWrite.SetParam(0, SourceKey); FCatalogCopyWrite.SetParam(1, Book.BookKey.BookID);
  FCatalogCopyWrite.SetParam(2, SourceName); FCatalogCopyWrite.SetParam(3, Book.CollectionRoot);
  FCatalogCopyWrite.SetParam(4, Book.Folder); FCatalogCopyWrite.SetParam(5, Book.FileName);
  FCatalogCopyWrite.SetParam(6, Book.FileExt); FCatalogCopyWrite.SetParam(7, Book.InsideNo);
  FCatalogCopyWrite.SetParam(8, Book.Size); FCatalogCopyWrite.SetParam(9, Book.LibID);
  try FCatalogCopyWrite.Open; finally FCatalogCopyWrite.Reset; end;
end;

procedure TBookCollection_SQLite.CaptureOriginalCopyIfMissing(const SourceKey, SourceName: string;
  const Book: TBookRecord);
begin
  if not InBulkOperation or not SourceKey.StartsWith('base:') or
    (Book.BookKey.DatabaseID<>CollectionID) or (Book.BookKey.BookID<=0) then
    raise EInvalidOperation.Create('Original copy capture requires the matching book and a bulk merge transaction.');
  if not Assigned(FCatalogOriginalCopyWrite) then
    FCatalogOriginalCopyWrite := FDatabase.NewQuery('INSERT INTO CatalogBookCopies '
      + '(SourceKey,BookID,SourceName,Root,Folder,FileName,Ext,InsideNo,BookSize,LibID) '
      + 'SELECT ?,?,?,?,?,?,?,?,?,? WHERE NOT EXISTS '
      + '(SELECT 1 FROM CatalogBookCopies WHERE BookID=?) ON CONFLICT(SourceKey) DO NOTHING');
  // Existing copy provenance is immutable here. A source-imported book already
  // has an incoming copy, so a repeat must not invent another base copy from its
  // current preferred metadata. The BookID index makes this an atomic point guard.
  FCatalogOriginalCopyWrite.Reset;
  FCatalogOriginalCopyWrite.SetParam(0,SourceKey); FCatalogOriginalCopyWrite.SetParam(1,Book.BookKey.BookID);
  FCatalogOriginalCopyWrite.SetParam(2,SourceName); FCatalogOriginalCopyWrite.SetParam(3,Book.CollectionRoot);
  FCatalogOriginalCopyWrite.SetParam(4,Book.Folder); FCatalogOriginalCopyWrite.SetParam(5,Book.FileName);
  FCatalogOriginalCopyWrite.SetParam(6,Book.FileExt); FCatalogOriginalCopyWrite.SetParam(7,Book.InsideNo);
  FCatalogOriginalCopyWrite.SetParam(8,Book.Size); FCatalogOriginalCopyWrite.SetParam(9,Book.LibID);
  FCatalogOriginalCopyWrite.SetParam(10,Book.BookKey.BookID);
  try FCatalogOriginalCopyWrite.Open; finally FCatalogOriginalCopyWrite.Reset; end;
end;

function TBookCollection_SQLite.GetCatalogBookCopies(const BookKey: TBookKey): TArray<TBookRecord>;
var Query: TSQLiteQuery; N: Integer;
begin
  Result := nil;
  Query := FDatabase.NewQuery('SELECT SourceName,Root,Folder,FileName,Ext,InsideNo,BookSize,LibID '
    + 'FROM CatalogBookCopies WHERE BookID=? ORDER BY SourceKey');
  try
    Query.SetParam(0, BookKey.BookID); Query.Open;
    while not Query.Eof do
    begin
      N := Length(Result); SetLength(Result, N+1); Result[N].Clear;
      Result[N].BookKey := BookKey; Result[N].NodeType := ntBookInfo;
      Result[N].CollectionName := Query.FieldAsString(0); Result[N].CollectionRoot := Query.FieldAsString(1);
      Result[N].Folder := Query.FieldAsString(2); Result[N].FileName := Query.FieldAsString(3);
      Result[N].FileExt := Query.FieldAsString(4); Result[N].InsideNo := Query.FieldAsInt(5);
      Result[N].Size := Query.FieldAsInt(6); Result[N].LibID := Query.FieldAsString(7);
      Include(Result[N].BookProps, bpIsLocal); Query.Next;
    end;
  finally Query.Free; end;
end;

procedure TBookCollection_SQLite.SaveCatalogMetadata(const Original, Edited: TBookRecord;
  const Cycles: TBookSeries; CyclesChanged: Boolean);
var Current, Updated: TBookRecord; BookID, SeriesID: Integer; AuthorsChanged, GenresChanged: Boolean;
  function SameAuthors(const Left, Right: TBookAuthors): Boolean;
  begin
    if Length(Left)<>Length(Right) then Exit(False);
    for var I:=0 to High(Left) do
      if (Left[I].LastName<>Right[I].LastName) or (Left[I].FirstName<>Right[I].FirstName) or
        (Left[I].MiddleName<>Right[I].MiddleName) then Exit(False);
    Result:=True;
  end;
  function SameGenres(const Left, Right: TBookGenres): Boolean;
  begin
    if Length(Left)<>Length(Right) then Exit(False);
    for var I:=0 to High(Left) do
      if Left[I].GenreCode<>Right[I].GenreCode then Exit(False);
    Result:=True;
  end;
begin
  if (Original.BookKey.DatabaseID<>CollectionID) or (Original.BookKey.BookID<=0) or
    not Original.BookKey.IsSameAs(Edited.BookKey) then
    raise EInvalidOperation.Create('Выбранная запись больше недоступна.');
  if InBulkOperation then raise EInvalidOperation.Create('Другая операция меняет коллекцию. Повторите позже.');
  BookID:=Original.BookKey.BookID;
  BeginBulkOperation;
  try
    GetBookRecord(Original.BookKey,Current,True);
    if (Current.FileName='') or (Current.LibID<>Original.LibID) or
      (Current.Folder<>Original.Folder) or (Current.FileName<>Original.FileName) or
      (Current.FileExt<>Original.FileExt) or (Current.InsideNo<>Original.InsideNo) then
      raise EInvalidOperation.Create('Запись изменилась. Откройте сведения о книге снова.');
    Updated:=Current;
    Updated.PublisherSeriesKnown:=False;
    if Original.Title<>Edited.Title then Updated.Title:=Edited.Title;
    if Original.Size<>Edited.Size then Updated.Size:=Edited.Size;
    if Original.Lang<>Edited.Lang then Updated.Lang:=Edited.Lang;
    if Original.KeyWords<>Edited.KeyWords then Updated.KeyWords:=Edited.KeyWords;
    if Original.Annotation<>Edited.Annotation then Updated.Annotation:=Edited.Annotation;
    if Original.Translators<>Edited.Translators then Updated.Translators:=Edited.Translators;
    if Original.Publisher<>Edited.Publisher then Updated.Publisher:=Edited.Publisher;
    if Original.City<>Edited.City then Updated.City:=Edited.City;
    if Original.PubYear<>Edited.PubYear then Updated.PubYear:=Edited.PubYear;
    if Original.ISBN<>Edited.ISBN then Updated.ISBN:=Edited.ISBN;
    AuthorsChanged:=not SameAuthors(Original.Authors,Edited.Authors);
    GenresChanged:=not SameGenres(Original.Genres,Edited.Genres);
    if AuthorsChanged then Updated.Authors:=Copy(Edited.Authors);
    if GenresChanged then
    begin
      Updated.Genres:=Copy(Edited.Genres);
      for var I:=0 to High(Updated.Genres) do
        if Updated.Genres[I].Origin<>goCatalog then
          Updated.Genres[I]:=ResolveGenreDraft(Updated.Genres[I]);
    end;
    Updated.Normalize;
    UpdateBookMetadataDelta(Current,Updated,False);
    if AuthorsChanged then
    begin
      for var I:=0 to High(Updated.Authors) do
        Updated.Authors[I].AuthorID:=InsertAuthorIfMissing(Updated.Authors[I]);
      SetBookAuthors(BookID,Updated.Authors,True);
    end;
    if GenresChanged then SetBookGenres(BookID,Updated.Genres,True);
    if CyclesChanged then
    begin
      var Previous:=GetBookSeries(Original.BookKey);
      FDatabase.ExecSQL('DELETE FROM Series_List WHERE BookID=?',[BookID]);
      Updated.SeriesID:=NO_SERIES_ID; Updated.Series:=''; Updated.SeqNumber:=0;
      for var I:=0 to High(Cycles) do
      begin
        SeriesID:=FindOrCreateSeries(Cycles[I].SeriesTitle);
        FDatabase.ExecSQL('INSERT INTO Series_List (BookID,SeriesID,SeqNumber,IsPrimary,OrdNum) '+
          'VALUES (?,?,?,?,?)',[BookID,SeriesID,Cycles[I].SeqNumber,I=0,I]);
        if I=0 then
        begin
          Updated.SeriesID:=SeriesID; Updated.Series:=GetSeriesTitle(SeriesID);
          Updated.SeqNumber:=Cycles[I].SeqNumber;
        end;
      end;
      if Updated.SeriesID=NO_SERIES_ID then
        FDatabase.ExecSQL('UPDATE Books SET SeriesID=NULL,SeqNumber=NULL WHERE BookID=?',[BookID])
      else
        FDatabase.ExecSQL('UPDATE Books SET SeriesID=?,SeqNumber=? WHERE BookID=?',
          [Updated.SeriesID,Updated.SeqNumber,BookID]);
      for var Item in Previous do
        FDatabase.ExecSQL('DELETE FROM Series WHERE SeriesID=? AND NOT EXISTS '+
          '(SELECT 1 FROM Series_List WHERE SeriesID=?)',[Item.SeriesID,Item.SeriesID]);
    end;
    if Edited.PublisherSeriesKnown then
      InternalSetBookPublisherSeries(Original.BookKey,Edited.PublisherSeries,MANUAL_PUBLISHER_SERIES_KEY);
    FSystemData.UpdateBook(Updated);
    EndBulkOperation(True);
  except
    if InBulkOperation then EndBulkOperation(False);
    raise;
  end;
end;

procedure TBookCollection_SQLite.UpdateBookMetadataDelta(const Before: TBookRecord; BookRecord: TBookRecord; UpdateUserCard: Boolean);
const Columns: array[0..22] of string = ('Title','Folder','FileName','Ext','InsideNo','SeqNumber','BookSize','LibID','IsDeleted','IsLocal','UpdateDate','Lang','LibRate','KeyWords','Rate','Progress','Review','Annotation','Translators','Publisher','City','PubYear','ISBN');
var Changed: array[0..22] of Boolean; SQL: string; I, ParamIndex: Integer;
  Query: TSQLiteQuery; Previous: Boolean;
begin
  if not InBulkOperation then raise EInvalidOperation.Create('Обновление метаданных объединения требует пакетной транзакции.');
  if (Before.BookKey.BookID<>BookRecord.BookKey.BookID) or
    (Before.BookKey.DatabaseID<>CollectionID) or (BookRecord.BookKey.DatabaseID<>CollectionID) then
    raise EInvalidOperation.Create('Предыдущая карточка относится к другой книге или коллекции.');
  BookRecord.Normalize;
  if Before.Series=BookRecord.Series then BookRecord.SeriesID:=Before.SeriesID
  else BookRecord.SeriesID:=FindOrCreateSeries(BookRecord.Series);
  if BookRecord.SeqNumber>5000 then BookRecord.SeqNumber:=0;
  // Existing personal text is retained verbatim when another source appends
  // its review. Trimming that prefix would silently change the stored thought.
  if (Before.Review='') or not BookRecord.Review.StartsWith(Before.Review) then
    BookRecord.Review:=Trim(BookRecord.Review);
  if BookRecord.Review<>'' then Include(BookRecord.BookProps,bpHasReview)
  else Exclude(BookRecord.BookProps,bpHasReview);
  Changed[0]:=(Before.Title<>BookRecord.Title);
  Changed[1]:=(Before.Folder<>BookRecord.Folder);
  Changed[2]:=(Before.FileName<>BookRecord.FileName);
  Changed[3]:=(Before.FileExt<>BookRecord.FileExt);
  Changed[4]:=(Before.InsideNo<>BookRecord.InsideNo);
  Changed[5]:=((Before.SeriesID<>BookRecord.SeriesID) or (Before.SeqNumber<>BookRecord.SeqNumber));
  Changed[6]:=(Before.Size<>BookRecord.Size);
  Changed[7]:=(Before.LibID<>BookRecord.LibID);
  Changed[8]:=((bpIsDeleted in Before.BookProps)<>(bpIsDeleted in BookRecord.BookProps));
  Changed[9]:=((bpIsLocal in Before.BookProps)<>(bpIsLocal in BookRecord.BookProps));
  Changed[10]:=(Before.Date<>BookRecord.Date);
  Changed[11]:=(Before.Lang<>BookRecord.Lang);
  Changed[12]:=(Before.LibRate<>BookRecord.LibRate);
  Changed[13]:=(Before.KeyWords<>BookRecord.KeyWords);
  Changed[14]:=(Before.Rate<>BookRecord.Rate);
  Changed[15]:=(Before.Progress<>BookRecord.Progress);
  Changed[16]:=(Before.Review<>BookRecord.Review);
  Changed[17]:=(Before.Annotation<>BookRecord.Annotation);
  Changed[18]:=(Before.Translators<>BookRecord.Translators);
  Changed[19]:=(Before.Publisher<>BookRecord.Publisher);
  Changed[20]:=(Before.City<>BookRecord.City);
  Changed[21]:=(Before.PubYear<>BookRecord.PubYear);
  Changed[22]:=(Before.ISBN<>BookRecord.ISBN);
  SQL:='';
  for I:=0 to High(Columns) do if Changed[I] then
  begin
    if SQL<>'' then SQL:=SQL+',';
    SQL:=SQL+Columns[I]+'=?';
  end;
  Previous:=FPreserveSeriesOnUpdate; FPreserveSeriesOnUpdate:=True;
  try
    // Retain the old primary as a secondary membership when it changes.
    // A different file location must not rewrite an unchanged series graph.
    if Before.SeriesID<>BookRecord.SeriesID then SetSeriesID(BookRecord.BookKey,BookRecord.SeriesID);
    if SQL<>'' then
    begin
      Query:=FDatabase.NewQuery('UPDATE Books SET '+SQL+' WHERE BookID=?');
      try
        ParamIndex:=0;
        for I:=0 to High(Columns) do if Changed[I] then
        begin
          case I of
          0: Query.SetParam(ParamIndex,BookRecord.Title);
          1: Query.SetParam(ParamIndex,BookRecord.Folder);
          2: Query.SetParam(ParamIndex,BookRecord.FileName);
          3: Query.SetParam(ParamIndex,BookRecord.FileExt);
          4: Query.SetParam(ParamIndex,BookRecord.InsideNo);
          5: if BookRecord.SeriesID=NO_SERIES_ID then Query.SetNullParam(ParamIndex) else Query.SetParam(ParamIndex,BookRecord.SeqNumber);
          6: Query.SetParam(ParamIndex,BookRecord.Size);
          7: Query.SetParam(ParamIndex,BookRecord.LibID);
          8: Query.SetParam(ParamIndex,bpIsDeleted in BookRecord.BookProps);
          9: Query.SetParam(ParamIndex,bpIsLocal in BookRecord.BookProps);
          10: Query.SetParam(ParamIndex,BookRecord.Date);
          11: Query.SetParam(ParamIndex,BookRecord.Lang);
          12: Query.SetParam(ParamIndex,BookRecord.LibRate);
          13: Query.SetParam(ParamIndex,BookRecord.KeyWords);
          14: Query.SetParam(ParamIndex,BookRecord.Rate);
          15: Query.SetParam(ParamIndex,BookRecord.Progress);
          16: if BookRecord.Review='' then Query.SetNullParam(ParamIndex) else Query.SetBlobParam(ParamIndex,BookRecord.Review);
          17: if BookRecord.Annotation='' then Query.SetNullParam(ParamIndex) else Query.SetParam(ParamIndex,BookRecord.Annotation);
          18: Query.SetParam(ParamIndex,BookRecord.Translators);
          19: Query.SetParam(ParamIndex,BookRecord.Publisher);
          20: Query.SetParam(ParamIndex,BookRecord.City);
          21: if BookRecord.PubYear=0 then Query.SetNullParam(ParamIndex) else Query.SetParam(ParamIndex,BookRecord.PubYear);
          22: Query.SetParam(ParamIndex,BookRecord.ISBN);
          end;
          Inc(ParamIndex);
        end;
        Query.SetParam(ParamIndex,BookRecord.BookKey.BookID); Query.ExecSQL;
      finally Query.Free; end;
    end;
    if (BookRecord.SeriesID<>NO_SERIES_ID) and Changed[5] then
      FDatabase.ExecSQL('UPDATE Series_List SET SeqNumber=? WHERE BookID=? AND SeriesID=? AND IsPrimary=1',
        [BookRecord.SeqNumber,BookRecord.BookKey.BookID,BookRecord.SeriesID]);
    if BookRecord.PublisherSeriesKnown then SetBookPublisherSeries(BookRecord.BookKey,BookRecord.PublisherSeries);
    // The merge refreshes an existing user card once after all relations.
    if UpdateUserCard then FSystemData.UpdateBook(BookRecord);
  finally FPreserveSeriesOnUpdate:=Previous; end;
end;

procedure TBookCollection_SQLite.UpdateBookPreservingSeries(BookRecord: TBookRecord);
var Previous: Boolean;
begin
  if not InBulkOperation then raise EInvalidOperation.Create('Обновление метаданных объединения требует пакетной транзакции.');
  Previous:=FPreserveSeriesOnUpdate; FPreserveSeriesOnUpdate:=True;
  try UpdateBook(BookRecord); finally FPreserveSeriesOnUpdate:=Previous; end;
end;

procedure TBookCollection_SQLite.UpdateBook(BookRecord: TBookRecord);
const
  SQL_INSERT =
    'UPDATE Books SET ' +
    'Title = ?,     Folder = ?,    FileName = ?,   Ext = ?,      InsideNo = ?, ' +
    'SeqNumber = ?, BookSize = ?, LibID = ?, ' +
    'IsDeleted = ?, IsLocal = ?,   UpdateDate = ?, Lang = ?,     LibRate = ?, ' +
    'KeyWords = ?,  Rate = ?,      Progress = ?,   Review = ?,   Annotation = ?, ' +
    'Translators = ?, Publisher = ?, City = ?, PubYear = ?, ISBN = ? ' +  // 18 .. 22
    'WHERE BookID = ? ';
var
  i: Integer;
  query: TSQLiteQuery;
begin
  Assert(BookRecord.FileName <> '');

  if (BookRecord.BookKey.DatabaseID <> CollectionID) then
    FSystemData.GetCollection(BookRecord.BookKey.DatabaseID).UpdateBook(BookRecord)
  else
  begin
    BookRecord.Normalize;

    Assert(BookRecord.AuthorCount > 0);
    if not FPreserveSeriesOnUpdate then
      for i := 0 to BookRecord.AuthorCount - 1 do
        BookRecord.Authors[i].AuthorID := InsertAuthorIfMissing(BookRecord.Authors[i]);

    Assert(BookRecord.GenreCount > 0);
    if not FPreserveSeriesOnUpdate then
    for i := 0 to BookRecord.GenreCount - 1 do
    begin
      if BookRecord.Genres[i].Origin <> goCatalog then
        BookRecord.Genres[i] := ResolveGenreDraft(BookRecord.Genres[i])
      else if BookRecord.Genres[i].FB2GenreCode <> '' then
        BookRecord.Genres[i] := FGenreCache.ByFB2Code[BookRecord.Genres[i].FB2GenreCode]
      else
        BookRecord.Genres[i] := FGenreCache[BookRecord.Genres[i].GenreCode];
    end;

    BookRecord.SeriesID := FindOrCreateSeries(BookRecord.Series);

    if BookRecord.SeqNumber > 5000 then
      BookRecord.SeqNumber := 0;

    BookRecord.Review := Trim(BookRecord.Review);
    if BookRecord.Review <> '' then
      Include(BookRecord.BookProps, bpHasReview)
    else
      Exclude(BookRecord.BookProps, bpHasReview);
    BookRecord.Annotation := BookRecord.Annotation;

    SetSeriesID(BookRecord.BookKey, BookRecord.SeriesID);

    query := FDatabase.NewQuery(SQL_INSERT);
    try
      query.SetParam(0, BookRecord.Title);
      query.SetParam(1, BookRecord.Folder);
      query.SetParam(2, BookRecord.FileName);
      query.SetParam(3, BookRecord.FileExt);
      query.SetParam(4, BookRecord.InsideNo);
      // SeriesID was set by SetSeriesID, so just change the SeqNumber
      if NO_SERIES_ID <> BookRecord.SeriesID then
        query.SetParam(5, BookRecord.SeqNumber)
      else
        query.SetNullParam(5);
      query.SetParam(6, BookRecord.Size);
      query.SetParam(7, BookRecord.LibID);
      query.SetParam(8, bpIsDeleted in BookRecord.BookProps);
      query.SetParam(9, bpIsLocal in BookRecord.BookProps);
      query.SetParam(10, BookRecord.Date);
      query.SetParam(11, BookRecord.Lang);
      query.SetParam(12, BookRecord.LibRate);
      query.SetParam(13, BookRecord.KeyWords);
      query.SetParam(14, BookRecord.Rate);
      query.SetParam(15, BookRecord.Progress);

      if BookRecord.Review = '' then
        query.SetNullParam(16)
      else
        query.SetBlobParam(16, BookRecord.Review);

      if BookRecord.Annotation = '' then
        query.SetNullParam(17)
      else
        query.SetParam(17, BookRecord.Annotation);

      query.SetParam(18, BookRecord.Translators);
      query.SetParam(19, BookRecord.Publisher);
      query.SetParam(20, BookRecord.City);
      if BookRecord.PubYear = 0 then query.SetNullParam(21) else query.SetParam(21, BookRecord.PubYear);
      query.SetParam(22, BookRecord.ISBN);
      query.SetParam(23, BookRecord.BookKey.BookID);

      query.ExecSQL;
    finally
      query.Free;
    end;

    if BookRecord.SeriesID <> NO_SERIES_ID then
      FDatabase.ExecSQL(
        'UPDATE Series_List SET SeqNumber = ? ' +
        'WHERE BookID = ? AND SeriesID = ? AND IsPrimary = 1',
        [BookRecord.SeqNumber, BookRecord.BookKey.BookID, BookRecord.SeriesID]
      );

    // Merge already resolved and unioned these memberships. Rewriting the
    // same author/genre relations for each metadata update dirties many pages.
    if not FPreserveSeriesOnUpdate then
    begin
      SetBookGenres(BookRecord.BookKey.BookID, BookRecord.Genres, True);
      SetBookAuthors(BookRecord.BookKey.BookID, BookRecord.Authors, True);
    end;
    if BookRecord.PublisherSeriesKnown then
      SetBookPublisherSeries(BookRecord.BookKey, BookRecord.PublisherSeries);

    FSystemData.UpdateBook(BookRecord);
  end;
end;



function TBookCollection_SQLite.DeleteBookIfIdentity(const Expected:TBookRecord;
  const Matches:TBookIdentityPredicate; CheckOnly:Boolean):TBookDeletionWriteResult;
const
  RemoveOrphanAuthors = 'DELETE FROM Authors WHERE AuthorID IN ('+
    'SELECT AuthorID FROM Author_List WHERE BookID=?) AND NOT EXISTS ('+
    'SELECT 1 FROM Author_List other WHERE other.AuthorID=Authors.AuthorID AND other.BookID<>?)';
var Query:TSQLiteQuery; Current:TBookRecord; Started,Present:Boolean;
  Personal:IBookIdentityDeletionWriter; State:TBookDeletionWriteResult;
begin
  Result:=bdwBusy; Started:=False;
  if (Expected.BookKey.BookID<=0) or (Expected.BookKey.DatabaseID<>CollectionID) or
    not Assigned(Matches) or FDatabase.InTransaction then Exit;
  if not Supports(FSystemData,IBookIdentityDeletionWriter,Personal) then Exit;
  try
    FDatabase.Start; Started:=True;
    Query:=FDatabase.NewQuery('SELECT LibID,Folder,FileName,Ext,InsideNo FROM Books WHERE BookID=?',
      [Expected.BookKey.BookID]);
    try
      Query.Open; Present:=not Query.Eof; Current:=Default(TBookRecord);
      if Present then
      begin
        Current.BookKey:=Expected.BookKey; Current.NodeType:=ntBookInfo;
        Current.LibID:=Query.FieldAsString(0); Current.Folder:=Query.FieldAsString(1);
        Current.FileName:=Query.FieldAsString(2); Current.FileExt:=Query.FieldAsString(3);
        Current.InsideNo:=Query.FieldAsInt(4);
        Current.CollectionRoot:=FSystemData.GetCollectionInfo(CollectionID).GetRootPath;
      end;
    finally Query.Free; end;
    if Present and not Matches(Current) then Exit(bdwChanged);
    // Validate a saved personal card before removing any catalogue record.
    // A missing catalogue row is expected when replaying a receipt whose
    // catalogue commit succeeded but whose separate personal commit failed.
    State:=Personal.DeleteBookIfIdentity(Expected,Matches,True);
    if State in [bdwBusy,bdwChanged] then Exit(State);
    if CheckOnly then
    begin
      if Present or (State=bdwReady) then Exit(bdwReady);
      Exit(bdwMissing);
    end;
    if Present then
    begin
      FDatabase.ExecSQL(RemoveOrphanAuthors,[Expected.BookKey.BookID,Expected.BookKey.BookID]);
      FDatabase.ExecSQL('DELETE FROM Books WHERE BookID=?',[Expected.BookKey.BookID]);
      if FDatabase.LastChangedRows<>1 then raise EInvalidOperation.Create('Книга изменилась во время удаления.');
    end;
    FDatabase.Commit; Started:=False;
  finally
    if Started and FDatabase.InTransaction then FDatabase.Rollback;
  end;
  // The two stores have independent commits. A durable archive receipt must
  // stay until BOTH finish; replay rechecks the identity and is idempotent.
  State:=Personal.DeleteBookIfIdentity(Expected,Matches,False);
  if State in [bdwBusy,bdwChanged] then Exit(State);
  if Present or (State=bdwDeleted) then Result:=bdwDeleted else Result:=bdwMissing;
end;

procedure TBookCollection_SQLite.DeleteBook(const BookKey: TBookKey);
const
  SQL_DELETE_BOOKS = 'DELETE FROM Books WHERE BookID = ?';
  SQL_DELETE_ORPHAN_AUTHORS =
    'DELETE FROM Authors ' +
    'WHERE AuthorID IN (' +
    '  SELECT al.AuthorID FROM Author_List al WHERE al.BookID = ?' +
    ') AND NOT EXISTS (' +
    '  SELECT 1 FROM Author_List other ' +
    '  WHERE other.AuthorID = Authors.AuthorID AND other.BookID <> ?' +
    ')';
var
  ID: Integer;
  OwnTransaction: Boolean;
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).DeleteBook(BookKey)
  else
  begin
    ID := BookKey.BookID;
    OwnTransaction := not FDatabase.InTransaction;
    if OwnTransaction then
      FDatabase.Start;
    try
      // Count every relation of each selected author. Restricting the count to
      // this book first would delete authors still used by other books.
      FDatabase.ExecSQL(SQL_DELETE_ORPHAN_AUTHORS, [ID, ID]);
      FDatabase.ExecSQL(SQL_DELETE_BOOKS, [ID]);
      if OwnTransaction then
        FDatabase.Commit;
    except
      if OwnTransaction and FDatabase.InTransaction then
        FDatabase.Rollback;
      raise;
    end;

    // The system database is separate, so update it only after the collection
    // transaction has completed successfully.
    FSystemData.DeleteBook(BookKey);
  end;
end;

function TBookCollection_SQLite.GetReview(const BookKey: TBookKey): string;
const
  SQL = 'SELECT Review FROM Books WHERE BookID = ?';
var
  query: TSQLiteQuery;
begin
  if BookKey.DatabaseID = CollectionID then
  begin
    query := FDatabase.NewQuery(SQL);
    try
      query.SetParam(0, BookKey.BookID);
      query.Open;

      if not query.Eof then
        Result := query.FieldAsBlobString(0)
      else
        Result := '';
    finally
      query.Free;
    end;
  end
  else
    Result := FSystemData.GetReview(BookKey);
end;

function TBookCollection_SQLite.SetReview(const BookKey: TBookKey; const Review: string): Integer;
const
  SQL_UPDATE = 'UPDATE Books SET Review = ? WHERE BookID = ?';
var
  NewReview: string;
  NewCode: Integer;
  query: TSQLiteQuery;
begin
  if BookKey.DatabaseID <> CollectionID then
    Result := FSystemData.GetCollection(BookKey.DatabaseID).SetReview(BookKey, Review)
  else
  begin
    NewReview := Trim(Review);
    NewCode := IfThen(NewReview = '', 0, 1);

    query := FDatabase.NewQuery(SQL_UPDATE);
    try
      query.SetBlobParam(0, NewReview);
      query.SetParam(1, BookKey.BookID);

      query.ExecSQL;
    finally
      query.Free;
    end;

    Result := NewCode or FSystemData.SetReview(BookKey, NewReview);
  end;
end;

function TBookCollection_SQLite.TrySetIdentityProgress(const Expected: TBookRecord;
  Progress: Integer; const Matches: TBookIdentityPredicate): Boolean;
var Changed: TBookRecord;
begin
  Changed := Expected; Changed.Progress := Progress;
  Result := TrySetIdentityPersonal(Changed, [bpfProgress], Matches) = biwSaved;
end;

function TBookCollection_SQLite.TrySetIdentityPersonal(const Expected: TBookRecord;
  const Fields: TBookPersonalFields; const Matches: TBookIdentityPredicate;
  RequirePersonal: Boolean): TBookIdentityWriteResult;
const Columns: array[TBookPersonalField] of string = ('Rate','Progress','Review','Annotation','IsLocal');
var Savepoint, SQL: string; Started: Boolean; Query: TSQLiteQuery; Current: TBookRecord;
  Field: TBookPersonalField; ParameterIndex: Integer;
  PersonalWriter: IBookIdentityPersonalWriter; PersonalResult: TBookIdentityWriteResult;
begin
  Result := biwUnavailable; Started := False;
  if (Expected.BookKey.BookID <= 0) or (Expected.BookKey.DatabaseID <> CollectionID) or not Assigned(Matches) or
    (Fields = []) or ((bpfProgress in Fields) and ((Expected.Progress < 0) or (Expected.Progress > 100))) or
    ((bpfRate in Fields) and ((Expected.Rate < 0) or (Expected.Rate > 5))) then Exit;
  // A separate store cannot durably synchronize an uncommitted outer batch.
  // The reader keeps its own position/notes and retries after that operation.
  if FDatabase.InTransaction then Exit;
  Savepoint := 'mhl_identity_personal_' + StringReplace(StringReplace(StringReplace(
    TGUID.NewGuid.ToString, '{', '', [rfReplaceAll]), '}', '', [rfReplaceAll]), '-', '', [rfReplaceAll]);
  try
    FDatabase.Start(Savepoint); Started := True;
    Query := FDatabase.NewQuery('SELECT LibID,Folder,FileName,Ext,InsideNo FROM Books WHERE BookID=?');
    try
      Query.SetParam(0, Expected.BookKey.BookID); Query.Open;
      Current := Default(TBookRecord);
      if not Query.Eof then
      begin
        Current.BookKey := Expected.BookKey; Current.NodeType := ntBookInfo;
        Current.LibID := Query.FieldAsString(0); Current.Folder := Query.FieldAsString(1);
        Current.FileName := Query.FieldAsString(2); Current.FileExt := Query.FieldAsString(3);
        Current.InsideNo := Query.FieldAsInt(4); Current.CollectionRoot := CollectionRoot;
      end;
    finally Query.Free; end;
    if not Current.BookKey.IsSameAs(Expected.BookKey) then
    begin
      FDatabase.Rollback(Savepoint); FDatabase.Commit(Savepoint); Started := False;
      Exit(biwNoCard);
    end;
    if not Matches(Current) then
    begin
      FDatabase.Rollback(Savepoint); FDatabase.Commit(Savepoint); Started := False;
      Exit(biwMismatch);
    end;
    SQL := '';
    for Field := Low(TBookPersonalField) to High(TBookPersonalField) do
      if Field in Fields then
      begin if SQL <> '' then SQL := SQL + ','; SQL := SQL + Columns[Field] + '=?'; end;
    Query := FDatabase.NewQuery('UPDATE Books SET ' + SQL + ' WHERE BookID=?');
    try
      ParameterIndex := 0;
      for Field := Low(TBookPersonalField) to High(TBookPersonalField) do
        if Field in Fields then
        begin
          case Field of
            bpfRate: Query.SetParam(ParameterIndex, Expected.Rate);
            bpfProgress: Query.SetParam(ParameterIndex, Expected.Progress);
            bpfReview: Query.SetBlobParam(ParameterIndex, Expected.Review);
            bpfAnnotation: Query.SetBlobParam(ParameterIndex, Expected.Annotation);
            bpfIsLocal: Query.SetParam(ParameterIndex, bpIsLocal in Expected.BookProps);
          end;
          Inc(ParameterIndex);
        end;
      Query.SetParam(ParameterIndex, Expected.BookKey.BookID); Query.ExecSQL;
      if FDatabase.LastChangedRows <> 1 then raise Exception.Create('Identity personal update was not applied.');
    finally Query.Free; end;
    // Synchronize only a matching saved card; never call the unguarded setter
    // on a personal card left at an old key after a failed/ambiguous remap.
    PersonalResult := biwUnavailable;
    if Supports(FSystemData, IBookIdentityPersonalWriter, PersonalWriter) then
      PersonalResult := PersonalWriter.TrySetIdentityPersonal(Expected, Fields, Matches);
    if (PersonalResult in [biwUnavailable,biwMismatch]) or
      (RequirePersonal and (PersonalResult <> biwSaved)) then
      raise Exception.Create('The saved personal card could not be safely synchronized.');
    FDatabase.Commit(Savepoint); Started := False; Result := biwSaved;
  except
    if Started and FDatabase.InTransaction then
      try FDatabase.Rollback(Savepoint); FDatabase.Commit(Savepoint); except end;
    Result := biwUnavailable;
  end;
end;

procedure TBookCollection_SQLite.SetProgress(const BookKey: TBookKey; const Progress: Integer);
const
  SQL_UPDATE = 'UPDATE Books SET Progress = ? WHERE BookID = ?';
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetProgress(BookKey, Progress)
  else
  begin
    FDatabase.ExecSQL(SQL_UPDATE, [Progress, BookKey.BookID]);

    FSystemData.SetProgress(BookKey, Progress);
  end;
end;

procedure TBookCollection_SQLite.SetRate(const BookKey: TBookKey; const Rate: Integer);
const
  SQL_UPDATE = 'UPDATE Books SET Rate = ? WHERE BookID = ?';
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetRate(BookKey, Rate)
  else
  begin
    FDatabase.ExecSQL(SQL_UPDATE, [Rate, BookKey.BookID]);

    FSystemData.SetRate(BookKey, Rate);
  end;
end;

procedure TBookCollection_SQLite.SetLocal(const BookKey: TBookKey; const AState: Boolean);
const
  SQL_UPDATE = 'UPDATE Books SET IsLocal = ? WHERE BookID = ?';
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetLocal(BookKey, AState)
  else
  begin
    FDatabase.ExecSQL(SQL_UPDATE, [AState, BookKey.BookID]);

    FSystemData.SetLocal(BookKey, AState);
  end;
end;

procedure TBookCollection_SQLite.InternalUpdateField(const BookID: Integer; const UpdateSQL: string; const NewValue: string);
var
  query: TSQLiteQuery;
begin
  query := FDatabase.NewQuery(UpdateSQL);
  try
    query.SetParam(0, NewValue);
    query.SetParam(1, BookID);

    query.ExecSQL;
  finally
    query.Free;
  end;
end;

procedure TBookCollection_SQLite.SetFolder(const BookKey: TBookKey; const Folder: string);
const
  SQL_UPDATE = 'UPDATE Books SET Folder = ? WHERE BookID = ?';
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetFolder(BookKey, Folder)
  else
  begin
    InternalUpdateField(BookKey.BookID, SQL_UPDATE, Folder);

    FSystemData.SetFolder(BookKey, Folder);
  end;
end;

procedure TBookCollection_SQLite.SetFileName(const BookKey: TBookKey; const FileName: string);
const
  SQL_UPDATE = 'UPDATE Books SET FileName = ? WHERE BookID = ?';
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetFileName(BookKey, FileName)
  else
  begin
    InternalUpdateField(BookKey.BookID, SQL_UPDATE, FileName);

    FSystemData.SetFileName(BookKey, FileName);
  end;
end;

procedure TBookCollection_SQLite.SetSeriesID(const BookKey: TBookKey; const SeriesID: Integer);
const
  SQL_SELECT_OLD_SERIES = 'SELECT IFNULL(b.SeriesID, -1) FROM Books b WHERE b.BookID = ? ';
  SQL_SELECT_SEQ_NUMBER = 'SELECT IFNULL(b.SeqNumber, 0) FROM Books b WHERE b.BookID = ? ';
  SQL_UPDATE = 'UPDATE Books SET SeriesID = ? WHERE BookID = ? ';
var
  Query: TSQLiteQuery;
  OldSeriesID: Integer;
  SeqNumber: Integer;
  OwnTransaction: Boolean;
  RemovedSeries: TArray<Integer>;
  N, RemovedID: Integer;
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetSeriesID(BookKey, SeriesID)
  else
  begin
    OldSeriesID := FDatabase.QuerySingleInt(SQL_SELECT_OLD_SERIES, [BookKey.BookID]);
    SeqNumber := FDatabase.QuerySingleInt(SQL_SELECT_SEQ_NUMBER, [BookKey.BookID]);
    OwnTransaction := not FDatabase.InTransaction;
    if OwnTransaction then
      FDatabase.Start;
    try
      if FPreserveSeriesOnUpdate then
      begin
        // The merge may choose another primary cycle, but old memberships and
        // IDs remain available for restored links and existing user cards.
        FDatabase.ExecSQL('UPDATE Series_List SET IsPrimary=0 WHERE BookID=? AND IsPrimary<>0',[BookKey.BookID]);
        if SeriesID<>NO_SERIES_ID then
          FDatabase.ExecSQL('INSERT INTO Series_List (BookID,SeriesID,SeqNumber,IsPrimary,OrdNum) VALUES(?,?,?,1,0) '+
            'ON CONFLICT(BookID,SeriesID) DO UPDATE SET IsPrimary=1,OrdNum=0',[BookKey.BookID,SeriesID,SeqNumber]);
      end
      else if SeriesID = NO_SERIES_ID then
      begin
        // In the existing UI an empty series means "remove the book from
        // series", not merely hide its primary label. Clear every membership
        // so no invisible secondary relationship survives that command.
        // Only memberships removed from this book can become orphaned.
        // Scanning every series for each unsequenced import made large merges quadratic.
        Query := FDatabase.NewQuery('SELECT SeriesID FROM Series_List WHERE BookID = ?');
        try
          Query.SetParam(0, BookKey.BookID); Query.Open;
          while not Query.Eof do
          begin
            N := Length(RemovedSeries); SetLength(RemovedSeries, N+1);
            RemovedSeries[N] := Query.FieldAsInt(0); Query.Next;
          end;
        finally Query.Free; end;
        FDatabase.ExecSQL(
          'DELETE FROM Series_List WHERE BookID = ?', [BookKey.BookID]
        );
      end
      else
      begin
        // Replacing the primary series must retain unrelated secondary
        // memberships. If the requested series was secondary, promote it.
        FDatabase.ExecSQL(
          'DELETE FROM Series_List WHERE BookID = ? AND IsPrimary = 1',
          [BookKey.BookID]
        );
        FDatabase.ExecSQL(
          'UPDATE Series_List SET IsPrimary = 0 WHERE BookID = ?',
          [BookKey.BookID]
        );
        FDatabase.ExecSQL(
          'DELETE FROM Series_List WHERE BookID = ? AND SeriesID = ?',
          [BookKey.BookID, SeriesID]
        );
        FDatabase.ExecSQL(
          'INSERT INTO Series_List ' +
          '(BookID, SeriesID, SeqNumber, IsPrimary, OrdNum) VALUES (?, ?, ?, 1, 0)',
          [BookKey.BookID, SeriesID, SeqNumber]
        );
      end;

      Query := FDatabase.NewQuery(SQL_UPDATE);
      try
        if NO_SERIES_ID = SeriesID then
          Query.SetNullParam(0)
        else
          Query.SetParam(0, SeriesID);
        Query.SetParam(1, BookKey.BookID);
        Query.ExecSQL;
      finally
        FreeAndNil(Query);
      end;

      if not FPreserveSeriesOnUpdate and (SeriesID = NO_SERIES_ID) then
      begin
        for RemovedID in RemovedSeries do
          FDatabase.ExecSQL(
            'DELETE FROM Series WHERE SeriesID = ? AND NOT EXISTS (' +
            'SELECT 1 FROM Series_List sl WHERE sl.SeriesID = Series.SeriesID)',
            [RemovedID]
          );
      end
      else if not FPreserveSeriesOnUpdate and (OldSeriesID <> NO_SERIES_ID) then
        FDatabase.ExecSQL(
          'DELETE FROM Series WHERE SeriesID = ? AND NOT EXISTS (' +
          'SELECT 1 FROM Series_List sl WHERE sl.SeriesID = Series.SeriesID)',
          [OldSeriesID]
        );

      if OwnTransaction then
        FDatabase.Commit;
    except
      if OwnTransaction and FDatabase.InTransaction then
        FDatabase.Rollback;
      raise;
    end;

    // Обновим информацию в группах только после успешного изменения коллекции
    FSystemData.SetBookSeriesID(BookKey, SeriesID);
  end;
end;

function TBookCollection_SQLite.GetSeriesTitle(SeriesID: Integer): string;
const
  SQL = 'SELECT s.SeriesTitle FROM Series s WHERE s.SeriesID = ?';
begin
  Result := NO_SERIES_TITLE;

  if (NO_SERIES_ID <> SeriesID) then
  begin
    Result := FDatabase.QuerySingleString(SQL, [SeriesID]);
  end
end;

function TBookCollection_SQLite.GetRootGenre(const GenreCode: string): TGenreData;
begin
  Result := FGenreCache.GetRootGenre(GenreCode);
end;

procedure TBookCollection_SQLite.BeginBulkOperation;
{$IFDEF WIN64}
var Memory: TMemoryStatusEx;
{$ENDIF}
begin
  Assert(not FDatabase.InTransaction);

  FDatabase.Start;
{$IFDEF WIN64}
  // Large merges touch several indexes per row. Keep their hot pages in RAM
  // when it is available; restore the ordinary connection budget afterwards.
  FBulkSavedCacheSize := FDatabase.QuerySingleInt('PRAGMA cache_size');
  Memory.dwLength := SizeOf(Memory);
  if GlobalMemoryStatusEx(Memory) then
    if Memory.ullAvailPhys >= UInt64(8) * 1024 * 1024 * 1024 then
      FDatabase.ExecSQL('PRAGMA cache_size = -524288')
    else if Memory.ullAvailPhys >= UInt64(2) * 1024 * 1024 * 1024 then
      FDatabase.ExecSQL('PRAGMA cache_size = -131072');
{$ENDIF}
  FDatabase.BeginQueryBatch;
end;

function TBookCollection_SQLite.InBulkOperation: Boolean;
begin
  Result := FDatabase.InTransaction;
end;

procedure TBookCollection_SQLite.EndBulkOperation(Commit: Boolean = True);
begin
  Assert(FDatabase.InTransaction);

  try
    if Commit then
      FDatabase.Commit
    else
    begin
      FDatabase.Rollback;
      InternalLoadGenres;
    end;
  finally
    FDatabase.EndQueryBatch;
    if FBulkSavedCacheSize <> 0 then
    begin
      FDatabase.ExecSQL('PRAGMA cache_size = ' + IntToStr(FBulkSavedCacheSize));
      FBulkSavedCacheSize := 0;
    end;
  end;
end;

procedure TBookCollection_SQLite.CompactDatabase;
begin
  FDatabase.CompactDatabase;
end;

function TBookCollection_SQLite.ImportedSourceKeyQuery:TSQLiteQuery;
begin
  Result:=nil;
  if FDatabase.QuerySingleInt('SELECT count(*) FROM sqlite_master WHERE type=''table'' AND name=''LibraryUpdateSourceKeys''')=1 then
    Result:=FDatabase.NewQuery('SELECT SourceKey FROM LibraryUpdateSourceKeys WHERE BookID=?');
end;

function TBookCollection_SQLite.ImportedSourceKeyWriter:TSQLiteQuery;
begin
  FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS LibraryUpdateSourceKeys('+
    'BookID INTEGER PRIMARY KEY,SourceKey TEXT NOT NULL)');
  Result:=FDatabase.NewQuery('INSERT INTO LibraryUpdateSourceKeys(BookID,SourceKey) VALUES(?,?)');
end;

function TBookCollection_SQLite.CheckDatabase: string;
var
  query: TSQLiteQuery;
  Lines: TStringList;
begin
  // SQLite не имеет автоматического восстановления. PRAGMA integrity_check возвращает
  // строку 'ok' для исправной базы или список найденных проблем.
  Lines := TStringList.Create;
  try
    query := FDatabase.NewQuery('PRAGMA integrity_check;');
    try
      query.Open;
      while not query.Eof do
      begin
        Lines.Add(query.FieldAsString(0));
        query.Next;
      end;
    finally
      query.Free;
    end;
    Result := Trim(Lines.Text);
  finally
    Lines.Free;
  end;
end;

procedure TBookCollection_SQLite.RefreshGenreCache;
begin
  InternalLoadGenres;
end;

function TBookCollection_SQLite.EditCatalogGenres(Action: TCatalogGenreAction;
  const Selected: TBookGenres; const Name: string; KeepIndex: Integer;
  const Cancelled: TFunc<Boolean>): string;
var
  Title, TargetCode, UserCode: string;
  Seen: TDictionary<string,Boolean>;
  SavedCancel: TSQLiteCancelCallback;
  procedure CheckCancel;
  begin
    if Assigned(Cancelled) and Cancelled() then Abort;
  end;
begin
  if not isLocalCollection(CollectionCode) then
    raise EInvalidOperation.Create('Жанры можно изменить в локальной коллекции.');
  if FDatabase.InTransaction then
    raise EInvalidOperation.Create('Другая операция меняет каталог. Повторите позже.');
  Title := Trim(Name);
  if Action in [cgCreateGenre,cgRenameGenre] then
  begin
    if (Title='') or (Length(Title)>512) then
      raise EArgumentException.Create('Введите название жанра от 1 до 512 символов.');
    UserCode := 'homelibre_custom_' + THashSHA2.GetHashString(Char.ToUpper(Title));
  end;
  if ((Action=cgCreateGenre) and (Length(Selected)<>0)) or
     ((Action=cgRenameGenre) and (Length(Selected)<>1)) or
     ((Action=cgRemoveGenres) and (Length(Selected)=0)) or
     ((Action=cgMergeGenres) and ((Length(Selected)<2) or (KeepIndex<0) or (KeepIndex>High(Selected)))) then
    raise EArgumentException.Create('Проверьте выбранные жанры.');

  Result := '';
  Seen := TDictionary<string,Boolean>.Create;
  SavedCancel := SQLiteCancelCallback;
  try
    CheckCancel;
    FDatabase.Start('','IMMEDIATE');
    try
      // Resolve the selection again after acquiring the write lock. A stale
      // selection or a category with hidden children must never affect books.
      for var G in Selected do
      begin
        CheckCancel;
        if (G.GenreCode='') or (G.GenreCode=UNKNOWN_GENRE_CODE) or Seen.ContainsKey(G.GenreCode) or
          (FDatabase.QuerySingleInt('SELECT COUNT(*) FROM Genres g WHERE GenreCode=? '+
            'AND GenreAlias COLLATE BINARY=? AND IFNULL(FB2Code,'''') COLLATE BINARY=? '+
            'AND NOT EXISTS(SELECT 1 FROM Genres c WHERE c.ParentCode=g.GenreCode)',
            [G.GenreCode,G.GenreAlias,G.FB2GenreCode])<>1) then
          raise EInvalidOperation.Create('Выберите отдельные жанры без вложенных рубрик и обновите список.');
        Seen.Add(G.GenreCode,True);
      end;
      if Action in [cgCreateGenre,cgRenameGenre] then
      begin
        var OldCode := '';
        if Action=cgRenameGenre then OldCode:=Selected[0].GenreCode;
        if FDatabase.QuerySingleInt('SELECT COUNT(*) FROM Genres WHERE (GenreAlias=? OR FB2Code=?) '+
          'AND GenreCode<>?', [Title,UserCode,OldCode])<>0 then
          raise EArgumentException.Create('Такой жанр уже есть. Можно объединить жанры или выбрать другое название.');
        if Action=cgCreateGenre then
        begin
          var Created := EnsureGenre(UserCode,Title,'Мои жанры');
          Result:=Created.GenreCode;
        end
        else
        begin
          // Only a private label has a key derived from its editable name.
          // Codes from external catalogues remain stable across a rename.
          if not Selected[0].FB2GenreCode.StartsWith('homelibre_custom_') then
            UserCode:=Selected[0].FB2GenreCode;
          FDatabase.ExecSQL('UPDATE Genres SET GenreAlias=?,FB2Code=? WHERE GenreCode=?',
            [Title,UserCode,OldCode]);
          SetProperty(PROP_SOURCE_GENRES,True);
          Result:=OldCode;
        end;
      end
      else
      begin
        if Action=cgMergeGenres then TargetCode:=Selected[KeepIndex].GenreCode;
        for var G in Selected do
        begin
          if G.GenreCode=TargetCode then Continue;
          CheckCancel;
          if Action=cgMergeGenres then
            FDatabase.ExecSQL('INSERT OR IGNORE INTO Genre_List(BookID,GenreCode) '+
              'SELECT BookID,? FROM Genre_List WHERE GenreCode=?',[TargetCode,G.GenreCode])
          else
            // Do this per genre. A book with several removed tags loses
            // its last tag only once. Unrelated memberships remain intact.
            FDatabase.ExecSQL('INSERT OR IGNORE INTO Genre_List(BookID,GenreCode) '+
              'SELECT old.BookID,? FROM Genre_List old WHERE old.GenreCode=? AND NOT EXISTS '+
              '(SELECT 1 FROM Genre_List keep WHERE keep.BookID=old.BookID AND keep.GenreCode<>old.GenreCode)',
              [UNKNOWN_GENRE_CODE,G.GenreCode]);
          FDatabase.ExecSQL('DELETE FROM Genre_List WHERE GenreCode=?',[G.GenreCode]);
          // Keep the installed dictionary so future imports can use it again.
          if G.FB2GenreCode.StartsWith('homelibre_custom_') then
            FDatabase.ExecSQL('DELETE FROM Genres WHERE GenreCode=?',[G.GenreCode]);
        end;
        Result:=TargetCode;
      end;
      CheckCancel;
      SQLiteCancelCallback:=nil;
      FDatabase.Commit;
    except
      SQLiteCancelCallback:=nil;
      if FDatabase.InTransaction then FDatabase.Rollback;
      InternalLoadGenres;
      raise;
    end;
    InternalLoadGenres;
  finally
    SQLiteCancelCallback:=SavedCancel;
    Seen.Free;
  end;
end;

procedure TBookCollection_SQLite.ReloadGenres(const FileName: string);
const
  SQL_DELETE_GENRES = 'DELETE FROM Genres ';
  SQL_DELETE_GENRE_LIST = 'DELETE FROM Genre_List WHERE GenreCode NOT IN (SELECT GenreCode FROM Genres) ';
begin
  FDatabase.ExecSQL(SQL_DELETE_GENRES);
  FGenreCache.Clear;

  LoadGenres(FileName);

  // Record which list the Genres table now holds, so that a later interface
  // language change can tell whether these names still match the UI.
  SetProperty(PROP_GENRE_FILE, ExtractFileName(FileName));
  SetProperty(PROP_SOURCE_GENRES, False);
  FSourceGenres := False;

  FDatabase.ExecSQL(SQL_DELETE_GENRE_LIST);
end;

procedure TBookCollection_SQLite.GetStatistics(out AuthorsCount: Integer; out BooksCount: Integer; out SeriesCount: Integer);
const
  SQL_SELECT = 'SELECT COUNT(*) FROM %s ';
var
  Sql: string;
begin
  Sql := Format(SQL_SELECT, ['Authors']);
  AuthorsCount := FDatabase.QuerySingleInt(Sql);

  Sql := Format(SQL_SELECT, ['Books']);
  BooksCount := FDatabase.QuerySingleInt(Sql);

  Sql := Format(SQL_SELECT, ['Series']);
  SeriesCount := FDatabase.QuerySingleInt(Sql);
end;

function TBookCollection_SQLite.CaptureLocalBooks: TArray<TLocalCatalogBook>;
var
  Query: TSQLiteQuery;
  Saved: TList<TLocalCatalogBook>;
  Entry: TLocalCatalogBook;
  Key: TBookKey;
begin
  Saved := TList<TLocalCatalogBook>.Create;
  try
    // Use IXBooks_LibID with alphabetical bounds, independent of how the
    // system collation sorts punctuation. Check the exact UUID syntax below.
    Query := FDatabase.NewQuery('SELECT BookID, LibID FROM Books ' +
      'WHERE LibID>=? AND LibID<? ORDER BY LibID',['local','locam']);
    try
      Query.Open;
      while not Query.Eof do
      begin
        if IsLocalBookID(Query.FieldAsString(1)) then
        begin
          Key := CreateBookKey(Query.FieldAsInt(0),CollectionID);
          GetBookRecord(Key,Entry.Book,True);
          Entry.Series := GetBookSeries(Key);
          Saved.Add(Entry);
        end;
        Query.Next;
      end;
    finally
      Query.Free;
    end;
    Result := Saved.ToArray;
  finally
    Saved.Free;
  end;
end;

procedure TBookCollection_SQLite.RestoreLocalBooks(const Books: TArray<TLocalCatalogBook>);
begin InternalRestoreLocalBooks(Books,False); end;

procedure TBookCollection_SQLite.RestoreReviewedLocalBooks(const Books:TArray<TLocalCatalogBook>);
begin InternalRestoreLocalBooks(Books,True); end;

procedure TBookCollection_SQLite.InternalRestoreLocalBooks(const Books:TArray<TLocalCatalogBook>; KeepIDs:Boolean);
var
  Entry: TLocalCatalogBook;
  Series: TBookSeriesData;
  Cache: TImportCache;
  ID: Integer;
begin
  if Length(Books)=0 then Exit;
  if not InBulkOperation then
    raise EInvalidOperation.Create('Восстановление своих книг требует активного обновления.');
  Cache := TImportCache.Create;
  try
    for Entry in Books do
    begin
      if ResolveBookID(Entry.Book.LibID,0)<>0 then
        raise EInvalidOperation.Create('Обновление содержит зарезервированный идентификатор своей книги.');
      if KeepIDs then ID:=InsertReviewedBook(Entry.Book,Entry.Book.BookKey.BookID,Cache)
      else ID := InsertBook(Entry.Book,False,False,Cache);
      if ID=0 then raise EInvalidOperation.CreateFmt('Не удалось восстановить свою книгу «%s».',[Entry.Book.Title]);
      for Series in Entry.Series do
        if not Series.IsPrimary then
          AddBookSeries(ID,Series.SeriesTitle,Series.SeqNumber,Cache);
    end;
  finally
    Cache.Free;
  end;
end;

procedure TBookCollection_SQLite.TruncateTablesBeforeImport;
const
  SQL_TRUNCATE = 'DROP TABLE %s';
  TABLE_NAMES: array [0 .. 9] of string = (
    'PublisherSeries_Index', 'PublisherSeries_List', 'PublisherSeriesCatalogAliases',
    'PublisherSeries', 'Series_List', 'Author_List',
    'Genre_List', 'Books', 'Authors', 'Series'
  );
var
  TableName: string;
  StringList: TStringList;
  StructureDDL: string;

begin
  FDatabase.ExecSQL('DELETE FROM CatalogSourceBooks');
  FDatabase.ExecSQL('DELETE FROM CatalogBookCopies');
  FDatabase.ExecSQL('DELETE FROM CatalogPreferredSource');
  FDatabase.ExecSQL('DROP TABLE IF EXISTS LastInpxBooks');
  for TableName in TABLE_NAMES do
    FDatabase.ExecSQL(Format(SQL_TRUNCATE, [TableName]));

  StringList := ReadResourceAsStringList('RecreateCollectionTables');
  for StructureDDL in StringList do
  begin
    if Trim(StructureDDL) <> '' then
      FDatabase.ExecSQL(StructureDDL);
  end;

  EnsurePublisherSeriesSchema;
end;

const
  // An INPX identity survives renumbering and moving to another archive.
  // Use an exact file locator for records without a library ID.
  InpxBookIdentitySQL =
    'CASE WHEN coalesce(trim(LibID),'''') NOT IN ('''',''0'') '+
    'THEN ''id:''||hex(MHL_UPPER(trim(LibID)))||'':''||hex(MHL_UPPER(coalesce(Ext,''''))) '+
    'ELSE ''path:''||hex(MHL_UPPER(coalesce(Folder,'''')))||'':''||hex(MHL_UPPER(FileName))'+
    '||'':''||hex(MHL_UPPER(coalesce(Ext,'''')))||'':''||InsideNo END';

function TBookCollection_SQLite.StartCatalogUpdateTracking(FullReimport: Boolean): Integer;
begin
  Assert(InBulkOperation);
  if not FullReimport then Exit(FDatabase.QuerySingleInt('SELECT coalesce(max(BookID),0) FROM Books'));
  CaptureCompressionIndexSizes(FDatabase,FCollectionInfo.GetRootPath,InpxBookIdentitySQL);
  FDatabase.ExecSQL('CREATE TEMP TABLE InpxPreviousBooks(Identity TEXT PRIMARY KEY) WITHOUT ROWID');
  FDatabase.ExecSQL('INSERT OR IGNORE INTO temp.InpxPreviousBooks SELECT '+InpxBookIdentitySQL+' FROM Books');
  Result:=0;
end;

procedure TBookCollection_SQLite.FinishCatalogUpdateTracking(FullReimport: Boolean; PreviousLastID: Integer);
begin
  Assert(InBulkOperation);
  if FullReimport then RestoreCompressionIndexSizes(FDatabase,FCollectionInfo.GetRootPath,InpxBookIdentitySQL);
  FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS LastInpxBooks(BookID INTEGER PRIMARY KEY)');
  FDatabase.ExecSQL('DELETE FROM LastInpxBooks');
  if FullReimport then
  begin
    FDatabase.ExecSQL('INSERT INTO LastInpxBooks SELECT BookID FROM Books WHERE '+
      InpxBookIdentitySQL+' NOT IN (SELECT Identity FROM temp.InpxPreviousBooks)');
    FDatabase.ExecSQL('DROP TABLE temp.InpxPreviousBooks');
  end
  else
    FDatabase.ExecSQL('INSERT INTO LastInpxBooks SELECT BookID FROM Books WHERE BookID>?',[PreviousLastID]);
end;

function TBookCollection_SQLite.HasLastCatalogUpdate: Boolean;
begin
  Result:=FDatabase.QuerySingleInt('SELECT count(*) FROM sqlite_master '+
    'WHERE type=''table'' AND name=''LastInpxBooks''')<>0;
end;

procedure TBookCollection_SQLite.StartBatchUpdate;
begin
  FTriggersEnabled := False;
end;

procedure TBookCollection_SQLite.AfterBatchUpdate;
begin
  FDatabase.ExecSQL(
    'UPDATE Series ' +
    'SET ' +
    '  SearchSeriesTitle = MHL_UPPER(SeriesTitle) ' +
    'WHERE ' +
    '  SearchSeriesTitle IS NULL'
  );

  FDatabase.ExecSQL(
    'UPDATE Authors ' +
    'SET ' +
    '  SearchName = MHL_FULLNAME(LastName, FirstName, MiddleName, 1) ' +
    'WHERE ' +
    '  SearchName IS NULL'
  );

  FDatabase.ExecSQL(
    'UPDATE Books ' +
    'SET ' +
    '  SearchTitle      = MHL_UPPER(Title), ' +
    '  SearchLang       = MHL_UPPER(Lang), ' +
    '  SearchFolder     = MHL_UPPER(Folder), ' +
    '  SearchFileName   = MHL_UPPER(FileName), ' +
    '  SearchExt        = MHL_UPPER(Ext), ' +
    '  SearchKeyWords   = MHL_UPPER(KeyWords), ' +
    '  SearchAnnotation = MHL_UPPER(Annotation) ' +
    'WHERE ' +
    '  SearchTitle IS NULL'
  );

  FDatabase.ReindexDatabase;
end;

procedure TBookCollection_SQLite.FinishBatchUpdate;
begin
  FTriggersEnabled := True;
end;

procedure TBookCollection_SQLite.SetAnnotation(const BookKey: TBookKey;
  const Annotation: string);
const
  SQL_UPDATE = 'UPDATE Books SET Annotation = ? WHERE BookID = ?';
var
  query: TSQLiteQuery;
begin
  if BookKey.DatabaseID <> CollectionID then
    FSystemData.GetCollection(BookKey.DatabaseID).SetAnnotation(BookKey, Annotation)
  else
  begin
    query := FDatabase.NewQuery(SQL_UPDATE);
    try
      if Annotation = '' then
        query.SetNullParam(0)
      else
        query.SetBlobParam(0, Annotation);
      query.SetParam(1, BookKey.BookID);
      query.ExecSQL;
    finally
      query.Free;
    end;
    FSystemData.SetAnnotation(BookKey, Annotation);
  end;
end;

function TBookCollection_SQLite.EnsureAuthor(const Author: TAuthorData): TAuthorData;
begin Result := Author; Result.AuthorID := InsertAuthorIfMissing(Author); end;

procedure TBookCollection_SQLite.SetBookAuthors(const BookID: Integer; const Authors: TBookAuthors; Replace: Boolean);
const
  SQL_DELETE = 'DELETE FROM Author_List WHERE BookID = ? ';
  SQL_INSERT = 'INSERT INTO Author_List (AuthorID, BookID) VALUES(?, ?) ON CONFLICT(BookID,AuthorID) DO NOTHING';
var
  insertedIds: TDictionary<Integer, Boolean>;
  query: TSQLiteQuery;
  Author: TAuthorData;
begin
  if Replace then
    FDatabase.ExecSQL(SQL_DELETE, [BookID]);

  insertedIds := TDictionary<Integer, Boolean>.Create;
  try
    query := FDatabase.NewQuery(SQL_INSERT);
    try
      for Author in Authors do
      begin
        if not insertedIds.ContainsKey(Author.AuthorID) then
        begin
            query.SetParam(0, Author.AuthorID);
            query.SetParam(1, BookID);
            query.ExecSQL;
            insertedIds.Add(Author.AuthorID, True);
        end;
      end;
    finally
      query.Free;
    end;
  finally
    insertedIds.Free;
  end;
end;

procedure TBookCollection_SQLite.SetBookGenres(const BookID: Integer; const Genres: TBookGenres; Replace: Boolean);
const
  SQL_DELETE = 'DELETE FROM Genre_List WHERE BookID = ?';
  SQL_INSERT = 'INSERT INTO Genre_List (BookID, GenreCode) VALUES(?, ?) ON CONFLICT(BookID,GenreCode) DO NOTHING';
var
  insertedCodes: TDictionary<string, Boolean>;
  Genre: TGenreData;
  query: TSQLiteQuery;
begin
  if Replace then
    FDatabase.ExecSQL(SQL_DELETE, [BookID]);

  insertedCodes := TDictionary<string, Boolean>.Create;
  try
    query := FDatabase.NewQuery(SQL_INSERT);
    try
      for Genre in Genres do
      begin
        if not insertedCodes.ContainsKey(Genre.GenreCode) then
        begin
          query.SetParam(0, BookID);
          query.SetParam(1, Genre.GenreCode);
          query.ExecSQL;
          insertedCodes.Add(Genre.GenreCode, True);
        end;
      end;
    finally
      query.Free;
    end;
  finally
    insertedCodes.Free;
  end;
end;

end.
