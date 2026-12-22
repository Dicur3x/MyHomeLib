{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov.
  Rebuildable text index, stored separately from the collection database. }
unit unit_CollectionTextIndex;

interface

uses
  System.Classes, System.SysUtils, System.RegularExpressions, SQLiteWrap;

type
  TCollectionTextLayout = (ctlTerms, ctlPositions);

  TCollectionTextHit = record
    BookID: Integer;
    SourceRevision: string;
    Snippet: string;
    MatchText: string;
    NeedsSnippet: Boolean;
  end;

  TCollectionTextIndex = class
  private
    FDatabase: TSQLiteDatabase;
    FStoresText: Boolean;
    FLayout: TCollectionTextLayout;
    FSearchVocabulary: Boolean;
    procedure Initialize(Layout: TCollectionTextLayout);
    function SearchTerm(const Term: string): string;
  public
    constructor Create(const FileName: string; ReadOnly: Boolean = False;
      Layout: TCollectionTextLayout = ctlTerms);
    destructor Destroy; override;
    procedure BeginBatch;
    procedure CommitBatch;
    procedure CancelBatch;
    function SourceRevision(BookID: Integer): string;
    procedure ReplaceBook(BookID: Integer; const Revision, Text: string);
    procedure RemoveBook(BookID: Integer);
    procedure SetAvailable(BookID: Integer; const Available: Boolean);
    procedure BeginInventory;
    procedure RecordSeen(BookID: Integer);
    procedure PruneUnlisted;
    function FindPhrase(const Phrase: string; const Limit, Offset: Integer): TArray<TCollectionTextHit>;
    function FindTermCandidates(const Phrase: string; const Limit, AfterBookID: Integer): TArray<TCollectionTextHit>;
    procedure CopyTo(const FileName: string; const Progress: TSQLiteBackupProgress);
    function SnapshotBytes: Int64;
    function SampleSources: TArray<TCollectionTextHit>;
    property Layout: TCollectionTextLayout read FLayout;
  end;

procedure FillCollectionTextHit(const Text, Phrase: string; var Hit: TCollectionTextHit);
function TryFillCollectionTextHit(const Text: string; const Expression: TRegEx;
  var Hit: TCollectionTextHit): Boolean;

implementation

uses
  System.ZLib, unit_ReaderTextPhrase;

const
  CachedTextSchemaVersion = 1;
  PositionalSchemaVersion = 2;
  TermSchemaVersion = 3;
  SnippetContext = 85;
  MaximumMaskWords = 256;

constructor TCollectionTextIndex.Create(const FileName: string; ReadOnly: Boolean;
  Layout: TCollectionTextLayout);
var Version: Integer;
begin
  inherited Create;
  if ReadOnly then
    FDatabase := TSQLiteDatabase.CreateReadOnly(FileName)
  else
  begin
    FDatabase := TSQLiteDatabase.Create(FileName);
    FDatabase.ExecSQL('PRAGMA cache_size = -8192');
    FDatabase.QuerySingleInt('PRAGMA mmap_size = 0');
    Initialize(Layout);
  end;
  Version := FDatabase.QuerySingleInt('PRAGMA user_version');
  if not (Version in [CachedTextSchemaVersion,PositionalSchemaVersion,TermSchemaVersion]) then
    raise EInvalidOperation.Create('Версия полнотекстового индекса отличается. Перестройте индекс.');
  FStoresText := Version=CachedTextSchemaVersion;
  if Version=TermSchemaVersion then FLayout := ctlTerms else FLayout := ctlPositions;
end;

destructor TCollectionTextIndex.Destroy;
begin
  FDatabase.Free;
  inherited;
end;

procedure TCollectionTextIndex.Initialize(Layout: TCollectionTextLayout);
var Detail: string; Version: Integer;
begin
  if FDatabase.QuerySingleInt('PRAGMA user_version') <> 0 then Exit;
  if Layout=ctlTerms then
  begin
    Detail := 'none';
    Version := TermSchemaVersion;
  end
  else
  begin
    Detail := 'full';
    Version := PositionalSchemaVersion;
  end;
  FDatabase.Start;
  try
    FDatabase.ExecSQL('CREATE TABLE IF NOT EXISTS IndexedBooks (' +
      'BookID INTEGER PRIMARY KEY, SourceRevision TEXT NOT NULL, Available INTEGER NOT NULL,' +
      'TextBytes INTEGER NOT NULL, CompressedText BLOB)');
    FDatabase.ExecSQL('CREATE VIRTUAL TABLE IF NOT EXISTS IndexedText USING ' +
      'fts5(Body, tokenize = ''unicode61 remove_diacritics 0'', content='''', contentless_delete=1, detail='+Detail+')');
    FDatabase.ExecSQL('PRAGMA user_version=' + IntToStr(Version));
    FDatabase.Commit;
  except
    FDatabase.Rollback;
    raise;
  end;
end;

procedure TCollectionTextIndex.CopyTo(const FileName: string; const Progress: TSQLiteBackupProgress);
begin
  FDatabase.BackupTo(FileName,Progress);
end;

function TCollectionTextIndex.SnapshotBytes: Int64;
begin
  Result := Int64(FDatabase.QuerySingleInt('PRAGMA page_size')) *
    FDatabase.QuerySingleInt('PRAGMA page_count');
end;

function TCollectionTextIndex.SampleSources: TArray<TCollectionTextHit>;
var Query: TSQLiteQuery; Count: Integer;
begin
  // Sample both ends by primary key, independent of the size of the index.
  Query := FDatabase.NewQuery(
    'SELECT * FROM (SELECT BookID,SourceRevision FROM IndexedBooks ORDER BY BookID LIMIT 4) ' +
    'UNION SELECT * FROM (SELECT BookID,SourceRevision FROM IndexedBooks ORDER BY BookID DESC LIMIT 4)');
  try
    SetLength(Result,8);
    Count := 0;
    Query.Open;
    while not Query.Eof do
    begin
      Result[Count].BookID := Query.FieldAsInt(0);
      Result[Count].SourceRevision := Query.FieldAsString(1);
      Inc(Count);
      Query.Next;
    end;
    SetLength(Result,Count);
  finally Query.Free; end;
end;

procedure TCollectionTextIndex.BeginBatch;
begin
  FDatabase.Start;
  FDatabase.BeginQueryBatch;
end;

procedure TCollectionTextIndex.CommitBatch;
begin
  FDatabase.Commit;
  FDatabase.EndQueryBatch;
end;

procedure TCollectionTextIndex.CancelBatch;
begin
  try
    if FDatabase.InTransaction then FDatabase.Rollback;
  finally
    FDatabase.EndQueryBatch;
  end;
end;

function TCollectionTextIndex.SourceRevision(BookID: Integer): string;
begin
  Result := FDatabase.QuerySingleString(
    'SELECT SourceRevision FROM IndexedBooks WHERE BookID=?', [BookID]);
end;

procedure TCollectionTextIndex.ReplaceBook(BookID: Integer; const Revision, Text: string);
var
  Data: TBytes;
  Compressed: TMemoryStream;
  Encoder: TZCompressionStream;
  Query: TSQLiteQuery;
begin
  if (BookID <= 0) or (Revision = '') then
    raise EArgumentException.Create('Для индексации требуется запись и версия исходной книги.');
  FDatabase.Start('replace_indexed_book');
  try
    FDatabase.ExecSQL('DELETE FROM IndexedText WHERE rowid=?', [BookID]);
    if not FStoresText or (Text = '') then
      FDatabase.ExecSQL('INSERT OR REPLACE INTO IndexedBooks VALUES(?,?,1,0,NULL)', [BookID, Revision])
    else
    begin
      Data := TEncoding.UTF8.GetBytes(Text);
      Compressed := TMemoryStream.Create;
      try
        Encoder := TZCompressionStream.Create(Compressed);
        try
          Encoder.WriteBuffer(Data[0], Length(Data));
        finally
          Encoder.Free;
        end;
        Compressed.Position := 0;
        Query := FDatabase.NewQuery('INSERT OR REPLACE INTO IndexedBooks VALUES(?,?,1,?,?)');
        try
          Query.SetParam(0, BookID);
          Query.SetParam(1, Revision);
          Query.SetParam(2, Length(Data));
          Query.SetBlobParam(3, Compressed);
          Query.ExecSQL;
        finally
          Query.Free;
        end;
      finally
        Compressed.Free;
      end;
    end;
    if Text<>'' then FDatabase.ExecSQL('INSERT INTO IndexedText(rowid,Body) VALUES(?,?)', [BookID, Text]);
    FDatabase.Commit('replace_indexed_book');
  except
    FDatabase.Rollback('replace_indexed_book');
    FDatabase.Commit('replace_indexed_book');
    raise;
  end;
end;

procedure TCollectionTextIndex.RemoveBook(BookID: Integer);
begin
  FDatabase.Start('remove_indexed_book');
  try
    FDatabase.ExecSQL('DELETE FROM IndexedText WHERE rowid=?', [BookID]);
    FDatabase.ExecSQL('DELETE FROM IndexedBooks WHERE BookID=?', [BookID]);
    FDatabase.Commit('remove_indexed_book');
  except
    FDatabase.Rollback('remove_indexed_book');
    FDatabase.Commit('remove_indexed_book');
    raise;
  end;
end;

procedure TCollectionTextIndex.SetAvailable(BookID: Integer; const Available: Boolean);
begin
  FDatabase.ExecSQL('UPDATE IndexedBooks SET Available=? WHERE BookID=? AND Available<>?',
    [Available, BookID, Available]);
end;

procedure TCollectionTextIndex.BeginInventory;
begin
  FDatabase.ExecSQL('CREATE TEMP TABLE IF NOT EXISTS SeenBooks(BookID INTEGER PRIMARY KEY)');
  FDatabase.ExecSQL('DELETE FROM temp.SeenBooks');
end;

procedure TCollectionTextIndex.RecordSeen(BookID: Integer);
begin
  FDatabase.ExecSQL('INSERT OR IGNORE INTO temp.SeenBooks VALUES(?)', [BookID]);
end;

procedure TCollectionTextIndex.PruneUnlisted;
const
  Unlisted = 'SELECT BookID FROM IndexedBooks WHERE BookID NOT IN (SELECT BookID FROM temp.SeenBooks)';
begin
  FDatabase.Start('prune_unlisted_books');
  try
    FDatabase.ExecSQL('DELETE FROM IndexedText WHERE rowid IN (' + Unlisted + ')');
    FDatabase.ExecSQL('DELETE FROM IndexedBooks WHERE BookID IN (' + Unlisted + ')');
    FDatabase.Commit('prune_unlisted_books');
  except
    FDatabase.Rollback('prune_unlisted_books');
    FDatabase.Commit('prune_unlisted_books');
    raise;
  end;
end;

function ReadCompressedText(Stream: TStream; const TextBytes: Int64): string;
var
  Decoder: TZDecompressionStream;
  Data: TBytes;
  Extra: Byte;
begin
  if (TextBytes < 1) or (TextBytes > High(Integer)) then
    raise EReadError.Create('Размер текста в индексе повреждён.');
  SetLength(Data, Integer(TextBytes));
  Decoder := TZDecompressionStream.Create(Stream);
  try
    Decoder.ReadBuffer(Data[0], Length(Data));
    if Decoder.Read(Extra, SizeOf(Extra)) <> 0 then
      raise EReadError.Create('Размер текста в индексе не совпадает с исходным.');
  finally
    Decoder.Free;
  end;
  Result := TEncoding.UTF8.GetString(Data);
end;

function TryFillCollectionTextHit(const Text: string; const Expression: TRegEx;
  var Hit: TCollectionTextHit): Boolean;
var
  Match: TMatch;
  First, Last: Integer;
begin
  Match := Expression.Match(Text);
  Result := Match.Success;
  if Result then
  begin
    Hit.MatchText := Match.Value;
    First := Match.Index - SnippetContext;
    if First < 0 then First := 0;
    Last := Match.Index + Match.Length + SnippetContext;
    if Last > Text.Length then Last := Text.Length;
  end
  else
  begin
    First := 0;
    Last := 2 * SnippetContext;
    if Last > Text.Length then Last := Text.Length;
  end;
  // The reader receives the unmodified matched text. Collapse line breaks only
  // in the excerpt used for display in the search results.
  Hit.Snippet := TRegEx.Replace(Text.Substring(First, Last - First), '\s+', ' ').Trim;
  if First > 0 then Hit.Snippet := '…' + Hit.Snippet;
  if Last < Text.Length then Hit.Snippet := Hit.Snippet + '…';
  Hit.NeedsSnippet := False;
end;

procedure FillCollectionTextHit(const Text, Phrase: string; var Hit: TCollectionTextHit);
var Terms: TArray<string>; Expression: TRegEx; HasMask: Boolean;
begin
  if BuildCollectionTextPhrase(Phrase,Terms,Expression,HasMask) then
    TryFillCollectionTextHit(Text,Expression,Hit);
end;

function TCollectionTextIndex.SearchTerm(const Term: string): string;
var Star, Count: Integer; Query: TSQLiteQuery;
begin
  Star := Term.IndexOf('*');
  if Star<0 then Exit('"'+Term+'"');
  if Star=Term.Length-1 then Exit('"'+Term.Substring(0,Star)+'"*');
  if not FSearchVocabulary then
  begin
    // The main database is open read-only. Only the temporary FTS view needs DDL.
    FDatabase.ExecSQL('PRAGMA query_only=OFF');
    try
      FDatabase.ExecSQL('CREATE VIRTUAL TABLE temp.SearchVocabulary USING fts5vocab(main,IndexedText,row)');
      FSearchVocabulary := True;
    finally FDatabase.ExecSQL('PRAGMA query_only=ON'); end;
  end;
  Result := '';
  Count := 0;
  Query := FDatabase.NewQuery('SELECT term FROM temp.SearchVocabulary WHERE term GLOB ? LIMIT ?',
    [Term.ToLowerInvariant,MaximumMaskWords+1]);
  try
    Query.Open;
    while not Query.Eof do
    begin
      if Count=MaximumMaskWords then
        raise EArgumentException.Create('По маске найдено слишком много разных слов. Уточните запрос.');
      if Count>0 then Result := Result + ' OR ';
      Result := Result + '"'+Query.FieldAsString(0).Replace('"','""')+'"';
      Inc(Count);
      Query.Next;
    end;
  finally Query.Free; end;
  if Result<>'' then Result := '('+Result+')';
end;

function TCollectionTextIndex.FindTermCandidates(const Phrase: string;
  const Limit, AfterBookID: Integer): TArray<TCollectionTextHit>;
var Terms: TArray<string>; MatchQuery, Condition: string; Expression: TRegEx;
  Query: TSQLiteQuery; Count: Integer; HasMask: Boolean;
begin
  Result := nil;
  if (Limit<=0) or not BuildCollectionTextPhrase(Phrase,Terms,Expression,HasMask) then Exit;
  MatchQuery := '';
  for var Term in Terms do
  begin
    Condition := SearchTerm(Term);
    if Condition='' then Exit;
    if MatchQuery<>'' then MatchQuery := MatchQuery + ' AND ';
    MatchQuery := MatchQuery + Condition;
  end;
  Query := FDatabase.NewQuery('SELECT b.BookID,b.SourceRevision '+
    'FROM IndexedText f JOIN IndexedBooks b ON b.BookID=f.rowid '+
    'WHERE IndexedText MATCH ? AND f.rowid>? AND b.Available=1 ORDER BY f.rowid LIMIT ?',
    [MatchQuery,AfterBookID,Limit]);
  try
    Query.Open;
    SetLength(Result,Limit);
    Count := 0;
    while not Query.Eof do
    begin
      Result[Count].BookID := Query.FieldAsInt(0);
      Result[Count].SourceRevision := Query.FieldAsString(1);
      Result[Count].NeedsSnippet := True;
      Inc(Count);
      Query.Next;
    end;
    SetLength(Result,Count);
  finally Query.Free; end;
end;

function TCollectionTextIndex.FindPhrase(const Phrase: string;
  const Limit, Offset: Integer): TArray<TCollectionTextHit>;
var
  MatchQuery, BookText: string;
  Expression: TRegEx;
  Query: TSQLiteQuery;
  Stream: TStream;
  Count: Integer;
begin
  Result := nil;
  if (Limit <= 0) or (Offset < 0) or not BuildReaderTextPhrase(Phrase, MatchQuery, Expression) then Exit;
  if FLayout=ctlTerms then
    raise EInvalidOperation.Create('Для проверки фразы в компактном индексе нужен исходный текст.');
  Query := FDatabase.NewQuery('SELECT b.BookID,b.SourceRevision,b.TextBytes,b.CompressedText ' +
    'FROM IndexedText f JOIN IndexedBooks b ON b.BookID=f.rowid ' +
    'WHERE IndexedText MATCH ? AND b.Available=1 ORDER BY rank, b.BookID LIMIT ? OFFSET ?',
    ['"' + MatchQuery + '"', Limit, Offset]);
  try
    Query.Open;
    SetLength(Result, Limit);
    Count := 0;
    while not Query.Eof do
    begin
      Result[Count].BookID := Query.FieldAsInt(0);
      Result[Count].SourceRevision := Query.FieldAsString(1);
      Result[Count].NeedsSnippet := not FStoresText;
      if FStoresText then
      begin
        Stream := Query.FieldAsBlob(3);
        try
          BookText := ReadCompressedText(Stream, Query.FieldAsInt(2));
        finally
          Stream.Free;
        end;
        TryFillCollectionTextHit(BookText, Expression, Result[Count]);
      end;
      Inc(Count);
      Query.Next;
    end;
    SetLength(Result, Count);
  finally
    Query.Free;
  end;
end;

end.
