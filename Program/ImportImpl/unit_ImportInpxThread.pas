(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Nick Rymanov (nrymanov@gmail.com)
  *                     Oleksiy Penkov  oleksiy.penkov@gmail.com
  * Created             12.02.2010
  * Description
  *
  * $Id: unit_ImportInpxThread.pas 1144 2014-03-26 05:22:37Z ENikS $
  *
  * History
  * NickR 02.03.2010    Код переформатирован
  * NickR 02.09.2010    INPX больше не распаковывается на диск для обработки. Вся работа происходит в памяти.
  *
  ****************************************************************************** *)

unit unit_ImportInpxThread;

interface

uses
  Windows,
  Classes,
  System.SysUtils,
  unit_InpxSeries,
  unit_WorkerThread,
  unit_CollectionWorkerThread,
  unit_Globals,
  unit_Interfaces;

type
  TFields = (
    flNone,
    flAuthor,
    flTitle,
    flSeries,
    flSerNo,
    flGenre,
    flLibID,
    flInsideNo,
    flFile,
    flFolder,
    flExt,
    flSize,
    flLang,
    flDate,
    flCode,
    flDeleted,
    flRate,
    flURI,
    flLibRate,
    flKeyWords
  );

  TFieldDescr = record
    Code: string;
    FType: TFields;
  end;

  TImportInpxThreadBase = class(TCollectionWorker)
  protected
    FGenresType: TGenresType;

    FFields: array of TFields;
    FParsedSeries: TInpxSeriesItems;
    FUseStoredFolder: Boolean;
    FAllowExtractedFolders, FExactFileName: Boolean;
    FOriginalExtractedArchive: string;
    // False (по умолчанию) — collection.info из архива применяется к коллекции.
    // True — свойства коллекции не изменяются: файл может быть чужим, и его
    // URL со скриптом подключения стер бы настройки пользователя.
    FKeepCollectionProps: Boolean;
    // Read-only index snapshots retain publisher names. Resolution to an
    // existing ZIP/7z belongs to the consumer, not to the imported metadata.
    FKeepIndexArchiveNames: Boolean;
    FImportCheck: TProc;
    FInvalidRows: Integer;

  protected
    procedure GetFields(const StructureInfo: string);
    procedure ParseData(const input: string; const OnlineCollection: Boolean;
      var R: TBookRecord; Params: TStringList);
    procedure Import(const INPXFileName: string; CheckFiles: Boolean; BookCollection: IBookCollection);
    function StoreImportedBook(const Book: TBookRecord; CheckFiles: Boolean;
      const Collection: IBookCollection; Cache: TImportCache): Integer; virtual;
  end;

  TImportInpxThread = class(TImportInpxThreadBase)
  protected
    FInpxFileName: string;

  protected
    procedure WorkFunction; override;

  public
    constructor Create(const CollectionID: Integer; const INPXFileName: string; GenresType: TGenresType);
  end;

// Returns a relative directory including the final separator. A real archive
// always wins, and two possible directories are not a safe deletion target.
function ExtractedInpxFolder(const Root, ArchiveName: string): string;

implementation

uses
  Variants,
  IOUtils,
  ComCtrls,
  Generics.Collections,
  System.JSON,
  unit_InpLineReader,
  unit_LibrarySourceID,
  unit_MHLArchiveHelpers,
  unit_Consts,
  unit_Helpers,
  unit_Errors,
  dm_user;

resourcestring
   rstrProcessingFile = 'Обработка файла %s';
   rstrAddedBooks = 'Добавлено %u книг';
   rstrErrorInpStructure = 'Ошибка обработки inp. Файл %s, строка %u';
   rstrDBErrorInp = 'Ошибка импорта в базу данных. Файл %s, строка %u';
   rstrUpdatingDB = 'Обновление базы данных. Подождите...';
   rstrInvalidFormat = 'Неверный формат файла INPX!';

const
  FieldsDescr: array [1 .. 20] of TFieldDescr = (
    (Code: 'AUTHOR';   FType: flAuthor),
    (Code: 'TITLE';    FType: flTitle),
    (Code: 'SERIES';   FType: flSeries),
    (Code: 'SERNO';    FType: flSerNo),
    (Code: 'GENRE';    FType: flGenre),
    (Code: 'LIBID';    FType: flLibID),
    (Code: 'INSNO';    FType: flInsideNo),
    (Code: 'FILE';     FType: flFile),
    (Code: 'FOLDER';   FType: flFolder),
    (Code: 'EXT';      FType: flExt),
    (Code: 'SIZE';     FType: flSize),
    (Code: 'LANG';     FType: flLang),
    (Code: 'DATE';     FType: flDate),
    (Code: 'CODE';     FType: flCode),
    (Code: 'DEL';      FType: flDeleted),
    (Code: 'RATE';     FType: flRate),
    (Code: 'URI';      FType: flURI),
    (Code: 'LIBRATE';  FType: flLibRate),
    (Code: 'KEYWORDS'; FType: flKeyWords),
    (Code: 'URL';      FType: flURI)
  );

  DEFAULTSTRUCTURE = 'AUTHOR;GENRE;TITLE;SERIES;SERNO;FILE;SIZE;LIBID;DEL;EXT;DATE;LANG;LIBRATE;KEYWORDS';
  ALTERNATE_VERSION_INFO = 'version.inf';


function ExtractStrings(Content: PChar; const Separator: Char; Strings: TStrings): Integer;
var
  Head, Tail: PChar;
  EOS: Boolean;
  Item: string;
begin
  Result := 0;
  if (Content = nil) or (Content^ = #0) or (Strings = nil) then
    Exit;
  Tail := Content;

  Strings.BeginUpdate;
  try
    repeat
      Head := Tail;
      while not CharInSet(Tail^, [Separator, #0]) do
        Tail := StrNextChar(Tail);

      EOS := Tail^ = #0;
      if  (Head^ <> #0) then
      begin
        SetString(Item, Head, Tail - Head);
        Strings.Add(Item);

        Inc(Result);
      end;
      Tail := StrNextChar(Tail);
    until EOS;
  finally
    Strings.EndUpdate;
  end;
end;

function ExtractedInpxFolder(const Root, ArchiveName: string): string;
var Base, Found: string; Attr: DWORD;
begin
  Result:='';
  if (Root='') or not TPath.IsPathRooted(Root) or not IsArchiveExt(ArchiveName) then Exit;
  Base:=ChangeFileExt(ArchiveName,'');
  if (Base='') or (Base<>ExtractFileName(Base)) or (Base<>CleanFileName(Base)) then Exit;
  Found:='';
  for var Name in [Base+ZIP_EXTENSION,Base+SEVENZIP_ARCHIVE_EXTENSION,Base] do
  begin
    Attr:=GetFileAttributes(PChar(TPath.Combine(Root,Name)));
    if Attr=INVALID_FILE_ATTRIBUTES then
    begin
      if not (GetLastError in [ERROR_FILE_NOT_FOUND,ERROR_PATH_NOT_FOUND]) then Exit;
      Continue;
    end;
    if (Attr and FILE_ATTRIBUTE_DIRECTORY)=0 then
    begin
      if Name<>Base then Exit;
      Continue;
    end;
    if (Found<>'') or (Attr and FILE_ATTRIBUTE_REPARSE_POINT<>0) then Exit;
    Found:=Name;
  end;
  if Found<>'' then Result:=IncludeTrailingPathDelimiter(Found);
end;

function CanBindExtractedBook(const Book: TBookRecord): Boolean;
begin
  // Only flat, unchanged member names may become ordinary file paths.
  // Never turn a sanitised name into a reference to a different file.
  Result:=(Book.FileName<>'') and (Length(Book.FileExt)>1) and
    (Book.FileName=ExtractFileName(Book.FileName)) and not Book.FileName.Contains('/') and
    not IsArchiveExt(Book.FileName);
  if not Result then Exit;
  for var I:=2 to Length(Book.FileExt) do
    if not CharInSet(Book.FileExt[I],['a'..'z','A'..'Z','0'..'9']) then Exit(False);
end;

procedure TImportInpxThreadBase.ParseData(const input: string;
  const OnlineCollection: Boolean; var R: TBookRecord; Params: TStringList);
var
  i: Integer;
  AuthorList: string;
  strLastName: string;
  strFirstName: string;
  strMidName: string;
  GenreList: string;
  s: string;
  SeriesTitles, SeriesNumbers: string;
  mm, dd, yy: word;
  pStart, pCur, pItemStart, pSub, pSubStart: PChar;

  Max: Integer;
begin
  R.Clear;
  FExactFileName:=False;
  FOriginalExtractedArchive:='';
  SetLength(FParsedSeries, 0);
  SeriesTitles := '';
  SeriesNumbers := '';
  Params.Clear;
  ExtractStrings(PChar(input), INPX_FIELD_DELIMITER, Params);

    if Params.Count <= High(FFields) then
      Max := Params.Count - 1
    else
      Max := High(FFields);

    for i := 0 to Max do
    begin
      case FFields[i] of
        flAuthor:
          begin
            AuthorList := Params[i];
            pStart := PChar(AuthorList);
            pCur := pStart;
            while pCur^ <> #0 do
            begin
              pItemStart := pCur;
              while (pCur^ <> #0) and (pCur^ <> INPX_ITEM_DELIMITER) do
                Inc(pCur);

              if pCur > pItemStart then
              begin
                pSub := pItemStart;

                pSubStart := pSub;
                while (pSub < pCur) and (pSub^ <> INPX_SUBITEM_DELIMITER) do
                  Inc(pSub);
                SetString(strLastName, pSubStart, pSub - pSubStart);
                if (pSub < pCur) then Inc(pSub);

                pSubStart := pSub;
                while (pSub < pCur) and (pSub^ <> INPX_SUBITEM_DELIMITER) do
                  Inc(pSub);
                SetString(strFirstName, pSubStart, pSub - pSubStart);
                if (pSub < pCur) then Inc(pSub);

                SetString(strMidName, pSub, pCur - pSub);

                TAuthorsHelper.Add(R.Authors, strLastName, strFirstName, strMidName);
              end;

              if pCur^ <> #0 then
                Inc(pCur);
            end;
          end;

        flGenre:
          begin
            GenreList := Params[i];
            pStart := PChar(GenreList);
            pCur := pStart;
            while pCur^ <> #0 do
            begin
              pItemStart := pCur;
              while (pCur^ <> #0) and (pCur^ <> INPX_ITEM_DELIMITER) do
                Inc(pCur);

              if pCur > pItemStart then
              begin
                SetString(s, pItemStart, pCur - pItemStart);
                TGenresHelper.AddSource(R.Genres, s, FGenresType, goInpx);
              end;

              if pCur^ <> #0 then
                Inc(pCur);
            end;
          end;

        flTitle:
          R.Title := Params[i];

        flSeries:
          SeriesTitles := Params[i];

        flSerNo:
          SeriesNumbers := Params[i];

        flFile:
          begin
            R.FileName := CheckSymbols(Trim(Params[i]));
            FExactFileName := R.FileName = Params[i];
          end;

        flExt:
          begin
            s := Trim(Params[i]);
            if (s <> '') and (s[1] <> '.') then
              Insert('.', s, 1);
            R.FileExt := s;
          end;

        flSize:
          R.Size := StrToInt64Def(Params[i], 0);

        flLibID: R.LibID := Params[i];

        flDeleted:
          begin
            if Params[i] = '1' then
              Include(R.BookProps, bpIsDeleted)
            else
              Exclude(R.BookProps, bpIsDeleted);
          end;

        flDate:
          begin
            if Params[i] <> '' then
            begin
              yy := StrToInt(Copy(Params[i], 1, 4));
              mm := StrToInt(Copy(Params[i], 6, 2));
              dd := StrToInt(Copy(Params[i], 9, 2));
              R.Date := EncodeDate(yy, mm, dd);
            end
            else
              R.Date := EncodeDate(1970, 1, 1);
          end;

        flInsideNo:
          R.InsideNo := StrToIntDef(Params[i], 0);

        flFolder:
          R.Folder := Params[i];

        flLibRate:
          R.LibRate := StrToIntDef(Params[i], 0);

        flRate:
          R.Rate := StrToIntDef(Params[i], 0);

        flLang:
          R.Lang := Params[i];

        flKeyWords:
          R.KeyWords := Params[i];

        flURI:
          Assert(False, 'Not supported anymore');
      end;
    end;

  FParsedSeries := ParseInpxSeries(SeriesTitles, SeriesNumbers);
  if Length(FParsedSeries) > 0 then
  begin
    R.Series := FParsedSeries[0].Title;
    R.SeqNumber := FParsedSeries[0].Number;
  end;
  R.Normalize;
end;

procedure TImportInpxThreadBase.GetFields(const StructureInfo: string);
var
  sl: TStringList;
  i: Integer;

  function FindType(const s: string): TFields;
  var
    F: TFieldDescr;
  begin
    for F in FieldsDescr do
      if SameText(F.Code, Trim(s)) then
      begin
        Result := F.FType;
        Exit;
      end;
    Result := flNone;
  end;

begin
  sl := TStringList.Create;
  try
    sl.Delimiter := ';';
    sl.StrictDelimiter := True;
    sl.DelimitedText := StructureInfo;

    SetLength(FFields, sl.Count);
    for i := 0 to sl.Count - 1 do
    begin
      FFields[i] := FindType(sl[i]);
      FUseStoredFolder := FUseStoredFolder or (FFields[i] = flFolder);
    end;
  finally
    sl.Free;
  end;
end;

function ReadSqlSourceGenres(const Zip: TMHLZip; const Collection: IBookCollection;
  const Genres: TDictionary<string, TGenreData>): string;
var
  Metadata: TJSONValue;
  Items: TJSONArray;
  Item: TJSONValue;
  Code, Alias, Category, ExistingSource: string;
begin
  Result := '';
  if not Zip.Find('homelibre-sql.json') then
    Exit;
  if (Zip.LastSize <= 0) or (Zip.LastSize > 2 * 1024 * 1024) then
    raise EDBError.Create('Неверный размер сведений о жанрах SQL-каталога.');
  Metadata := TJSONObject.ParseJSONValue(Zip.ExtractToString(Zip.LastName));
  try
    if not (Metadata is TJSONObject) then
      raise EDBError.Create('Неверные сведения о SQL-каталоге.');
    if Metadata.GetValue<Integer>('format', 0) <> 1 then
      raise EDBError.Create('Неизвестный формат сведений о SQL-каталоге.');
    Result := Metadata.GetValue<string>('source', '');
    if (Result <> 'flibusta') and (Result <> 'librusec') then
      raise EDBError.Create('Неизвестный источник SQL-каталога.');
    ExistingSource := VarToStr(Collection.GetProperty(PROP_SOURCE_LIBRARY));
    if (ExistingSource <> '') and not SameText(ExistingSource, Result) then
      raise EDBError.Create('SQL-каталог относится к другой библиотеке.');
    Items := Metadata.GetValue<TJSONArray>('genres');
    if (Items = nil) or (Items.Count > 4096) then
      raise EDBError.Create('Неверный список жанров SQL-каталога.');
    for Item in Items do
    begin
      if not (Item is TJSONObject) then
        raise EDBError.Create('Неверная запись жанра SQL-каталога.');
      Code := Item.GetValue<string>('code', '');
      Alias := Item.GetValue<string>('name', '');
      Category := Item.GetValue<string>('category', '');
      if (Code = '') or (Length(Code) > 256) or (Alias = '') or
        (Length(Alias) > 512) or (Length(Category) > 512) or Genres.ContainsKey(Code) then
        raise EDBError.Create('Неверный код или название жанра SQL-каталога.');
      Genres.Add(Code, Collection.EnsureGenre(Code, Alias, Category));
    end;
  finally
    Metadata.Free;
  end;
end;

procedure TImportInpxThreadBase.Import(const INPXFileName: string; CheckFiles: Boolean; BookCollection: IBookCollection);
type
  TInpEntry = record
    Name: string;
    Size, Index: Integer;
  end;
var
  CollectionRoot: string;
  i: Integer;
  j: Integer;
  R: TBookRecord;
  filesProcessed: Integer;
  CurrentFile: string;
  IndexArchive, ExtractedFolder: string;
  ExtractedFolders: TDictionary<string,string>;
  IsOnline: Boolean;
  Reader: TInpLineReader;
  InputLine: string;
  StructureInfo: string;
  header: TINPXHeader;
  strVersion: string;
  strCollection: string;
  Zip: TMHLZip;
  collectionCode: Integer;
  InpEntries: TArray<TInpEntry>;
  EntryCount: Integer;
  TotalBytes: Int64;
  BytesDone: Int64;
  ProgressValue: Int64;
  Params: TStringList;
  Cache: TImportCache;
  ImportedBooks: TDictionary<string, Integer>;
  ArchiveEntries: TDictionary<string, Integer>;
  SqlGenres: TDictionary<string, TGenreData>;
  SqlSource, GenreKey: string;
  SqlGenre: TGenreData;
  GenreIndex: Integer;
  BookIdentity: string;
  ArchiveEntryKey: string;
  ExistingBookID: Integer;
  InsertedBookID: Integer;
  SeriesIndex: Integer;
  MixedLibraryIndex: Boolean;
  StoredMixedLibraryIDs: Variant;
  IndexNames: TArray<string>;

  function EntryBaseName(const EntryName: string): string;
  begin
    Result := ExtractFileName(StringReplace(EntryName, '/', '\', [rfReplaceAll]));
  end;

begin
  filesProcessed := 0;
  FInvalidRows := 0;
  SetProgress(0);
  collectionCode := BookCollection.CollectionCode;

  IsOnline := isOnlineCollection(collectionCode);
  // The system database may store a path relative to the portable work folder.
  CollectionRoot := Settings.ExpandCollectionRoot(BookCollection.GetProperty(PROP_ROOTFOLDER));

  SetLength(FFields, 0);
  FUseStoredFolder := False;
  Zip := nil;
  Reader := nil;
  Params := nil;
  Cache := nil;
  ImportedBooks := nil;
  ArchiveEntries := nil;
  ExtractedFolders:=nil;
  SqlGenres := nil;

  BookCollection.StartBatchUpdate;
  try
    Params := TStringList.Create;
    Cache := TImportCache.Create;
    ImportedBooks := TDictionary<string, Integer>.Create;
    ArchiveEntries := TDictionary<string, Integer>.Create;
    Zip := TMHLZip.Create(INPXFileName, True, False,
      function: Boolean begin Result := Canceled; end);
    SqlGenres := TDictionary<string, TGenreData>.Create;
    SqlSource := ReadSqlSourceGenres(Zip, BookCollection, SqlGenres);
    SetLength(IndexNames, Zip.FileCount);
    for i := 0 to Zip.FileCount - 1 do
      IndexNames[i] := Zip.FileNames[i];
    MixedLibraryIndex := IsMixedLibraryIndex(IndexNames);
    StoredMixedLibraryIDs := BookCollection.GetProperty(PROP_MIXED_LIBRARY_IDS);
    if not VarIsEmpty(StoredMixedLibraryIDs) and not VarIsNull(StoredMixedLibraryIDs) then
      MixedLibraryIndex := MixedLibraryIndex or Boolean(StoredMixedLibraryIDs);
    // Scoped source IDs cannot identify books on a single online server.
    // Fail before changing rows or connection properties; the caller rolls back.
    if MixedLibraryIndex and IsOnline then
      raise Exception.Create('Объединённый каталог Либрусека и Флибусты можно использовать только в локальной коллекции.');

    // Remember the namespace when a combined collection is later updated with
    // a single original-source INPX. Ordinary collections never enable it.
    if MixedLibraryIndex then
      BookCollection.SetProperty(PROP_MIXED_LIBRARY_IDS, True);
    IndexNames := nil;
    if Zip.Find(STRUCTUREINFO_FILENAME) then
      StructureInfo := Zip.ExtractToString(STRUCTUREINFO_FILENAME)
    else
      StructureInfo := DEFAULTSTRUCTURE;

    GetFields(StructureInfo);
    if FAllowExtractedFolders and FUseStoredFolder and not IsOnline then
      ExtractedFolders:=TDictionary<string,string>.Create;

    // Предыдущий проход: собираем .inp-члены архива и их распакованные
    // размеры. Размер находится в центральном каталоге zip, чтение ничего не
    // стоит, а учитывать прогресс байтами точнее, чем количеством членов: строки
    // .inp почти одинаковой длины, а сами члены очень разные по объему.
    // Заодно это устраняет старый недостаток обхода: TMHLZip.FindNext не проверяет
    // расширение, поэтому старый цикл, пропустив последний .inp, передавал
    // в ParseData файлы version.info и collection.info и засорял журнал ошибок.
    SetLength(InpEntries, Zip.FileCount);
    EntryCount := 0;
    TotalBytes := 0;
    for i := 0 to Zip.FileCount - 1 do
    begin
      CurrentFile := Zip.FileNames[i];
      if not SameText(ExtractFileExt(CurrentFile), INP_EXTENSION) then
        Continue;
      if not IsOnline and SameText(EntryBaseName(CurrentFile), EXTRA_INP_FILENAME) then
        Continue;

      InpEntries[EntryCount].Name := CurrentFile;
      InpEntries[EntryCount].Index := i;
      InpEntries[EntryCount].Size := Zip.FileSizes[i];
      Inc(TotalBytes, InpEntries[EntryCount].Size);
      Inc(EntryCount);
    end;
    SetLength(InpEntries, EntryCount);

    // TWorker.OpenProgress открывает операцию с Total = 0, и TProgressEngine
    // устанавливает стиль бегущей строки pbstMarquee. Пока стиль marquee, Position не виден -
    // именно из-за этого диалог обновления показывал бесконечную «бегущую дорожку»
    // вместо прогресса.
    if TotalBytes > 0 then
      SetProgressHint(pbstNormal, pbsNormal);

    BytesDone := 0;
    for i := 0 to High(InpEntries) do
    begin
      CurrentFile := InpEntries[i].Name;

      Teletype(Format(rstrProcessingFile, [CurrentFile]), tsInfo);

      try
        try
        // Multi-series rows for one physical archive are emitted into the same
        // .inp member. Reuse the dictionary for every member but do not retain
        // millions of path strings for the entire import (important for x86).
        ImportedBooks.Clear;
        ArchiveEntries.Clear;
        ExtractedFolder:='';
        if not IsOnline and not FUseStoredFolder then
        begin
          // All rows of a conventional .inp share the same container.
          IndexArchive:=ChangeFileExt(CurrentFile,ZIP_EXTENSION);
          if not FKeepIndexArchiveNames and FileExists(TPath.Combine(CollectionRoot,
            ChangeFileExt(CurrentFile,SEVENZIP_ARCHIVE_EXTENSION))) then
            IndexArchive:=ChangeFileExt(CurrentFile,SEVENZIP_ARCHIVE_EXTENSION);
          if FAllowExtractedFolders then
            ExtractedFolder:=ExtractedInpxFolder(CollectionRoot,IndexArchive);
        end;
        Reader := TInpLineReader.Create(Zip, InpEntries[i].Index, Settings.TempPath,
          function: Boolean begin
            if Assigned(FImportCheck) then FImportCheck;
            Result := Canceled;
          end);
        while not Canceled and Reader.ReadLine(InputLine) do
        begin
          if Assigned(FImportCheck) then FImportCheck;
          j := Reader.LineNumber;
          try
            ParseData(InputLine, IsOnline, R, Params);
            if SqlSource <> '' then
              for GenreIndex := 0 to High(R.Genres) do
              begin
                GenreKey := R.Genres[GenreIndex].FB2GenreCode;
                if GenreKey = '' then
                  GenreKey := R.Genres[GenreIndex].GenreCode;
                if not SqlGenres.TryGetValue(GenreKey, SqlGenre) then
                begin
                  SqlGenre := BookCollection.EnsureGenre(GenreKey, GenreKey, SqlSource);
                  SqlGenres.Add(GenreKey, SqlGenre);
                end;
                R.Genres[GenreIndex] := SqlGenre;
              end;
            if IsLocalBookID(R.LibID) then
              raise EConvertError.Create('INPX содержит зарезервированный идентификатор локальной книги.');
            // Numeric source IDs collide in combined Librusec/Flibusta INPX.
            // Scope only such indexes; ordinary and existing FLibrary IDs keep
            // their historical values for groups, ratings and read progress.
            if MixedLibraryIndex then
              R.LibID := ScopedLibraryID(CurrentFile, R.LibID);
            if IsOnline then
            begin

              if 0 = (CONTENT_NONFB and collectionCode) then
                R.Folder := R.GenerateLocation + FB2ZIP_EXTENSION;  // И\Иванов Иван\1234 Просто книга.fb2.zip
              R.CollectionRoot := CollectionRoot;
              if FileExists(R.GetBookFileName) then
                Include(R.BookProps, bpIsLocal)
              else
                Exclude(R.BookProps, bpIsLocal);
            end
            else
            begin
              Include(R.BookProps, bpIsLocal);
              if not FUseStoredFolder then
              begin
                R.Folder:=IndexArchive;
                // A multi-series INPX repeats the same physical file on several
                // lines. Count unique archive entries so subsequent files keep
                // their real zero-based index.
                ArchiveEntryKey := LowerCase(R.FileName + #1 + R.FileExt);
                if not ArchiveEntries.TryGetValue(ArchiveEntryKey, R.InsideNo) then
                begin
                  R.InsideNo := ArchiveEntries.Count;
                  ArchiveEntries.Add(ArchiveEntryKey, R.InsideNo);
                end;
              end
              else if Assigned(ExtractedFolders) and not ExtractedFolders.TryGetValue(R.Folder,ExtractedFolder) then
              begin
                // Combined INPX distributes rows of one archive across many
                // genre files. Cache misses as well as hits, bounded on x86.
                ExtractedFolder:=ExtractedInpxFolder(CollectionRoot,R.Folder);
                if ExtractedFolders.Count>=16384 then ExtractedFolders.Clear;
                ExtractedFolders.Add(R.Folder,ExtractedFolder);
              end;
              if (ExtractedFolder<>'') and FExactFileName and CanBindExtractedBook(R) then
              begin
                FOriginalExtractedArchive:=R.Folder;
                R.Folder:=ExtractedFolder;
                R.InsideNo:=0;
              end;
            end;

            try
              // INPX can express several series only by repeating a row with
              // the same physical locator and changing SERIES/SERNO. Collapse
              // those rows into one book and attach every series relationship.
              BookIdentity := LowerCase(R.Folder) + #1 +
                IntToStr(R.InsideNo) + #1 + LowerCase(R.FileName) + #1 +
                LowerCase(R.FileExt) + #1 + LowerCase(R.LibID);

              if ImportedBooks.TryGetValue(BookIdentity, ExistingBookID) then
              begin
                BookCollection.AddBookSeries(
                  ExistingBookID, R.Series, R.SeqNumber, Cache
                );
                InsertedBookID := ExistingBookID;
              end
              else
              begin
                InsertedBookID := StoreImportedBook(R, CheckFiles, BookCollection, Cache);
                if InsertedBookID <> 0 then
                begin
                  ImportedBooks.Add(BookIdentity, InsertedBookID);
                  Inc(filesProcessed);
                end;
              end;
              if InsertedBookID <> 0 then
                for SeriesIndex := 1 to High(FParsedSeries) do
                  BookCollection.AddBookSeries(InsertedBookID,
                    FParsedSeries[SeriesIndex].Title,
                    FParsedSeries[SeriesIndex].Number, Cache);
            except
              on E: Exception do
                raise EDBError.Create(E.Message);
            end;

          except
            on E: EConvertError do
            begin
              Inc(FInvalidRows);
              Teletype(Format(rstrErrorInpStructure, [CurrentFile, j]), tsError);
            end;
            on E: EDBError do
            begin
              Teletype(Format(rstrDBErrorInp, [CurrentFile, j]), tsError);
              // A malformed source row can be skipped, but a database failure
              // means the transaction itself is no longer trustworthy.
              raise;
            end;
            on E: Exception do
            begin
              Teletype(E.Message, tsError);
              raise;
            end;
          end;

          // Продвигаем полосу на каждой разобранной строке, а не на каждой сотой
          // *вставленной* книге: инкрементальное обновление, где почти всё уже есть
          // в коллекции, иначе стоит на месте. SetProgress сам отсекает вызовы
          // Synchronize, пока целое число процентов не изменилось.
          if TotalBytes > 0 then
          begin
            ProgressValue := (BytesDone + Reader.BytePosition) * 100 div TotalBytes;
            // StreamReader reads ahead. Do not show completion until the last
            // buffered row has actually passed the importer.
            if ProgressValue >= 100 then ProgressValue := 99;
            SetProgress(Integer(ProgressValue));
          end;

          if (j mod ProcessedItemThreshold) = 0 then
          begin
            SetComment(Format(rstrAddedBooks, [filesProcessed]));

            if Canceled then
              Break;
          end;
        end;
        except
          on E: EAbort do if not Canceled then raise;
        end;
      finally FreeAndNil(Reader); end;

      Inc(BytesDone, InpEntries[i].Size);
      if Canceled then
        Break;
      if TotalBytes > 0 then SetProgress(Integer(BytesDone * 100 div TotalBytes));
    end;

    if Canceled then
      Exit;

    Teletype(Format(rstrAddedBooks, [filesProcessed]), tsInfo);
    FProgressEngine.BeginOperation(-1, rstrUpdatingDB, '');
    try
      // Read archive metadata only when this import is allowed to replace the
      // current collection connection settings.
      if not FKeepCollectionProps and Zip.Find(COLLECTIONINFO_FILENAME) then
      begin
        strCollection := Zip.ExtractToString(Zip.LastName);
        header.ParseString(strCollection);
        BookCollection.SetProperty(PROP_NOTES, header.Notes);
        BookCollection.SetProperty(PROP_URL, header.URL);
        BookCollection.SetProperty(PROP_CONNECTIONSCRIPT, header.Script);
      end;

      if Zip.Find(VERINFO_FILENAME) or Zip.Find(ALTERNATE_VERSION_INFO) then
      begin
        strVersion := Trim(Zip.ExtractToString(Zip.LastName));
        BookCollection.SetProperty(PROP_DATAVERSION,
          StrToIntDef(strVersion, UNVERSIONED_COLLECTION));
      end;

      if SqlSource <> '' then
        BookCollection.SetProperty(PROP_SOURCE_LIBRARY, SqlSource);
      BookCollection.AfterBatchUpdate;
    finally
      FProgressEngine.EndOperation;
    end;
  finally
    FreeAndNil(Zip);
    FreeAndNil(Reader);
    FreeAndNil(SqlGenres);
    FreeAndNil(ExtractedFolders);
    FreeAndNil(ArchiveEntries);
    FreeAndNil(ImportedBooks);
    FreeAndNil(Cache);
    FreeAndNil(Params);
    BookCollection.FinishBatchUpdate;
  end;
end;

function TImportInpxThreadBase.StoreImportedBook(const Book: TBookRecord; CheckFiles: Boolean;
  const Collection: IBookCollection; Cache: TImportCache): Integer;
var Appender:IArchiveIndexAppender;
begin
  if CheckFiles and IsArchiveExt(Book.Folder) and not isOnlineCollection(Collection.CollectionCode) then
  begin
    if not Supports(Collection,IArchiveIndexAppender,Appender) then
      raise ENotSupportedException.Create('Каталог не поддерживает добавление книг из архивов INPX.');
    Result:=Appender.AppendArchiveMember(Book,Cache);
  end
  else
    Result:=Collection.InsertBook(Book,CheckFiles,False,Cache);
end;

constructor TImportInpxThread.Create(const CollectionID: Integer; const INPXFileName: string; GenresType: TGenresType);
begin
  inherited Create(CollectionID);
  FInpxFileName := INPXFileName;
  FGenresType := GenresType;
  // Resolve only during creation. Snapshot, comparison and update workers
  // must retain the paths supplied by the publisher.
  FAllowExtractedFolders:=True;
end;

procedure TImportInpxThread.WorkFunction;
begin
  Assert(Assigned(FCollection));

  FCollection.BeginBulkOperation;
  try
    Import(FInpxFileName, False, FCollection);
    if Canceled then
      FCollection.EndBulkOperation(False)
    else
    begin
      FCollection.EndBulkOperation(True);
      FChangesCommitted := True;
    end;
  except
    on E: Exception do
    begin
      Teletype(E.Message, tsError);
      FCollection.EndBulkOperation(False);
      raise;
    end;
  end;
  if FChangesCommitted then
  begin
    CollectionCommitted(FCollectionID);
    FOperationSuccess := True;
  end;
end;

end.
