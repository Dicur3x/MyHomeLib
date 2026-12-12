{******************************************************************************}
{                                                                              }
{ MyHomeLib                                                                    }
{                                                                              }
{ Version 0.9                                                                  }
{ 20.08.2008                                                                   }
{ Copyright (c) Oleksiy Penkov  oleksiy.penkov@gmail.com                       }
{                                                                              }
{ @author Nick Rymanov nrymanov@gmail.com                                      }
{                                                                              }
{ [REFACTOR] Fixed constructor signature mismatch (interface vs implementation)}
{ [REFACTOR] Removed duplicate FFiles creation in WorkFunction (now owned by  }
{            base class constructor after previous refactor)                   }
{ [REFACTOR] Fixed TMHLZip leak when constructor throws in ProcessFileListArchive}
{ [REFACTOR] Fixed TMemoryStream leak when ExtractToStream throws              }
{ [REFACTOR] Replaced silent bare `except` in SortFilesZip with logging       }
{ [REFACTOR] Removed dead empty try/finally in ProcessFileList                 }
{ [REFACTOR] Fixed typo in rstrAddedBooks resource string                      }
{                                                                              }
{******************************************************************************}

unit unit_ImportFB2Thread;

interface

uses
  Classes,
  unit_ImportFB2ThreadBase,
  unit_Globals,
  unit_MHLArchiveHelpers, unit_FB2PublisherMetadataReader, unit_CalibreLibrary, unit_BookImportScan;

type

  TImportFB2Thread = class(TImportFB2ThreadBase)
  protected
    FAddCount: Integer;
    FDefectCount: Integer;
    FArchAdded: Integer;
    FFb2Added: Integer;

    procedure WorkFunction; override;
    procedure ProcessFileList; override;
    procedure ProcessFileListArchive; override;
    procedure ReadImportedMetadata(Input: TStream; var Book: TBookRecord);
    procedure SortFilesZip(var R: TBookRecord; const SourceArchive,
      SourceEntryName: string; out CreatedFileName: string);

  public
    // [BUGFIX] Signature now matches the interface declaration exactly.
    constructor Create(const CollectionID: Integer; const ArchiveFormat: TArchiveFormat);
  end;

  TImportLocalBookThread = class(TImportFB2Thread)
  private
    FSources: TArray<string>;
    FCurrentSource: string;
    FKeepSource: Boolean;
    FFileNamePattern: TImportFileNamePattern;
    FCalibreRoot: string;
    FCalibreLibrary: TCalibreLibrary;
    procedure AddSelectedBook(const DisplayName, RelativeFolder, Name, Extension, LocalID: string;
      const Size, ArchiveIndex: Integer; Input: TStream; const Metadata: TFB2CatalogMetadata;
      const MetadataExtension: string = '');
  protected
    function ImportSource(const Source, OpfFile, CalibreRoot: string): Integer; overload;
    function ImportSource(const Source, OpfFile, CalibreRoot: string;
      const PendingMembers, RegisteredMembers: TArray<string>;
      out SkippedMembers: TArray<string>): Integer; overload;
    function ReadCompanionMetadata(const Source, OpfFile, CalibreRoot: string;
      out Metadata: TFB2CatalogMetadata): Boolean;
    procedure ApplyCompanionMetadata(const Metadata: TFB2CatalogMetadata; var Book: TBookRecord);
    procedure Uninitialize; override;
    procedure WorkFunction; override;
  public
    // Available while the synchronized progress callback is running.
    property CurrentSource: string read FCurrentSource;
    constructor Create(const CollectionID: Integer; const Sources: TArray<string>;
      const KeepSource: Boolean = False; const FileNameMask: string = '');
  end;

function ImportBookOpf(const Source: string): string;

implementation

uses
  Winapi.Windows,
  SysUtils,
  IOUtils,
  System.JSON,
  System.NetEncoding,
  System.RegularExpressions,
  System.Zip, System.Generics.Collections, Xml.xmldom,
  unit_WorkerThread,
  FictionBook_21,
  unit_Helpers,
  unit_Consts,
  dm_user,
  unit_Templater,
  unit_ReaderFormats, unit_ReaderOffice, unit_ReaderCache, unit_CollectionPacking,
  unit_LibrarySourceID, unit_PackageBookMetadata, unit_ZipMemberDeletion, unit_MHLExternalTools, SQLiteWrap;

type
  EUnreadableImportBook = class(EReadError);

resourcestring
  rstrStructureError         = 'Ошибка структуры FB2 «%s»: %s';
  rstrProcessedFiles         = 'Обработаны файлы: %u из %u';
  rstrSelectedFilesProgress  = 'Обработано файлов: %u из %u';
  rstrAddedFiles             = 'Добавлены файлы: %u из %u';
  rstrErrorUnpackingWithCode = 'Ошибка распаковки архива %s, Код: %d';
  rstrFoundNewArchives       = 'Обнаружены новые архивы: %u';
  rstrErrorFB2Structure      = 'Ошибка структуры fb2: %s -> %s';
  rstrErrorUnpacking         = 'Ошибка распаковки архива: ';
  rstrNoSupportedArchiveBooks = 'В архиве «%s» нет книг поддерживаемых форматов.';
  rstrArchiveBookError       = 'Не удалось добавить «%s» из архива «%s»: %s';
  rstrProcessedArchives      = 'Обработаны архивы: %u из %u';
  // [BUGFIX] Removed stray ',;' typo — was: 'Добавлено книг: %u,; пропущено книг: %u'
  rstrAddedBooks             = 'Добавлено книг: %u; пропущено книг: %u';
  rstrAddedBooksTotal        = 'Добавлено всего книг: %u; пропущено всего книг: %u';
  rstrImportFB2              = 'Импорт файлов fb2:';
  rstrImportFB2Zip           = 'Импорт книг из архивов ZIP и 7z:';
  rstrErrorRenamingInArchive = 'Ошибка переименования файла в архиве %s: %s';


// [BUGFIX] Original implementation had no parameters — would not compile against
// the interface declaration. Parameters are now correctly forwarded to base class.
constructor TImportFB2Thread.Create(const CollectionID: Integer; const ArchiveFormat: TArchiveFormat);
begin
  inherited Create(CollectionID);

  FFullNameSearch := False;
  FArchiveFormat := ArchiveFormat;
end;

procedure TImportFB2Thread.ProcessFileList;
var
  i: Integer;
  R: TBookRecord;
  FileName: string;
  CreatedFileName: string;
  BookID: Integer;
  Added, Defective: Integer;
begin
  Added := 0;
  Defective := 0;

  FProgressEngine.BeginOperation(FFiles.Count, rstrProcessedFiles, rstrProcessedFiles);
  try
    for i := 0 to FFiles.Count - 1 do
    begin
      if Canceled then
        Break;

      R.Clear;
      FileName := ExtractFileName(FFiles[i]);
      R.FileExt := ExtractFileExt(FileName);
      R.FileName := TPath.GetFileNameWithoutExtension(CleanFileName(FileName));
      R.Size := unit_Helpers.GetFileSize(FFiles[i]);
      R.Date := Now;
      Include(R.BookProps, bpIsLocal);
      CreatedFileName := '';

      try
        var Source: TFileStream := TFileStream.Create(FFiles[i],fmOpenRead or fmShareDenyWrite);
        try ReadImportedMetadata(Source,R); finally Source.Free; end;
        if Settings.EnableSort then
        begin
          R.Folder := ExtractFilePath(FFiles[i]);
          SortFiles(R, FFiles[i], CreatedFileName);
        end
        else
          R.Folder := ExtractRelativePath(FCollectionRoot, ExtractFilePath(FFiles[i]));
        BookID := FCollection.InsertBook(R, True, True, FImportCache);
        if BookID <> 0 then
          Inc(Added)
        else
        begin
          ForgetCreatedFile(CreatedFileName, True);
          Inc(Defective);
        end;
      except
        on E: Exception do
        begin
          ForgetCreatedFile(CreatedFileName, True);
          Teletype(Format(rstrStructureError, [FileName, E.Message]), tsError);
          LogWarning('ProcessFileList: failed to import "%s" — %s', [FFiles[i], E.Message]);
          Inc(Defective);
        end;
      end;

      FProgressEngine.AddProgress;
    end;

    // [REFACTOR] Removed dead empty try/finally block that surrounded the loop —
    // it had no statements in the finally section and served no purpose.

    Teletype(Format(rstrAddedBooks, [Added, Defective]), tsInfo);
    FAddCount := Added;
    FDefectCount := Defective;
  finally
    FProgressEngine.EndOperation;
  end;
end;


procedure AddEpubAuthor(var Authors: TBookAuthors; const Name, SortName: string);
var FamilyName, GivenNames, SortKey, MiddleName: string; Separator: Integer;
begin
  SortKey := SortName;
  if Pos(',', SortKey) = 0 then SortKey := Name;
  Separator := Pos(',', SortKey);
  if Separator > 1 then
  begin
    FamilyName := Trim(Copy(SortKey, 1, Separator - 1));
    GivenNames := Trim(Copy(SortKey, Separator + 1, MaxInt));
  end
  else
  begin
    var Parts := Name.Split([' ', #9, #10, #13, #$A0], TStringSplitOptions.ExcludeEmpty);
    if Length(Parts) < 2 then
    begin
      TAuthorsHelper.Add(Authors, Name, '', '');
      Exit;
    end;
    FamilyName := Parts[High(Parts)];
    GivenNames := string.Join(' ', Parts, 0, High(Parts));
  end;
  // A Russian patronymic is stored separately so the key agrees with FB2.
  var GivenParts := GivenNames.Split([' '], TStringSplitOptions.ExcludeEmpty);
  if Length(GivenParts) = 2 then
  begin
    var Last := LowerCase(GivenParts[1]);
    if Last.EndsWith('ич') or Last.EndsWith('овна') or Last.EndsWith('евна') or
       Last.EndsWith('ична') then
    begin
      GivenNames := GivenParts[0];
      MiddleName := GivenParts[1];
    end;
  end;
  TAuthorsHelper.Add(Authors, FamilyName, GivenNames, MiddleName);
end;

procedure TImportFB2Thread.ReadImportedMetadata(Input: TStream; var Book: TBookRecord);
var
  Metadata: TFB2CatalogMetadata;
  Details, MetadataFormat: string;
  Signature: Cardinal;
  Status: TFB2MetadataStatus;
  BookXML: IXMLFictionBook;
begin
  MetadataFormat := Book.FileExt.ToLowerInvariant;
  if MetadataFormat = FB2_EXTENSION then
  begin
    Input.Position := 0;
    Signature := 0;
    Input.Read(Signature,SizeOf(Signature));
    Input.Position := 0;
    if Signature <> $04034B50 then
    begin
      var DamagedBinaries: Integer;
      try
        BookXML := LoadFictionBook(Input,DamagedBinaries);
      except
        on E: EDOMParseError do raise EUnreadableImportBook.Create(E.Message);
        on E: EReadError do raise EUnreadableImportBook.Create(E.Message);
        on E: EEncodingError do raise EUnreadableImportBook.Create(E.Message);
      end;
      GetBookInfo(BookXML,Book);
      if DamagedBinaries>0 then
        Teletype(Format('«%s». Повреждённых вложений: %d. При чтении они пропускаются. Исходный файл сохранён.',
          [Book.Title,DamagedBinaries]),tsWarning);
      Exit;
    end;
    // A few publishers distribute EPUB bytes under a .fb2 member name.
    // Keep the original member name so the collection can reopen exact bytes.
    MetadataFormat := '.epub';
  end;
  if not IsMetadataPackage(MetadataFormat) then Exit;
  Status := ReadPackageMetadata(Input,MetadataFormat,Metadata,Details,True,
    function: Boolean begin Result := Canceled; end);
  if Status=fmsCanceled then Abort;
  if (Status<>fmsComplete) and SameText(Book.FileExt,FB2_EXTENSION) then
    raise EUnreadableImportBook.Create('Вместо FB2 внутри найден архив без читаемого описания EPUB. '+Details);
  if Status=fmsComplete then
  begin
    if Metadata.Title <> '' then Book.Title := Metadata.Title;
    Book.Lang := Copy(Metadata.Language, 1, 2);
    if MetadataFormat = '.epub' then
    begin
      Book.KeyWords := Metadata.Keywords;
      Book.Series := Metadata.SeriesTitle;
      Book.SeqNumber := Metadata.SeriesNumber;
      if Metadata.PublisherSeriesJSON<>'' then
      begin
        var Values := TJSONObject.ParseJSONValue(Metadata.PublisherSeriesJSON);
        try
          if Values is TJSONArray then
          begin
            Book.PublisherSeriesKnown := True;
            for var Entry in TJSONArray(Values) do
              if Entry is TJSONObject then
              begin
                var Name := Trim(TJSONObject(Entry).GetValue<string>('title',''));
                var Number := TJSONObject(Entry).GetValue<Integer>('number',0);
                if (Name<>'') and (Number>=0) and (Number<=5000) then
                  TSeriesHelper.Add(Book.PublisherSeries,0,Name,Number,False);
              end;
          end;
        finally Values.Free; end;
      end;
      for var I := 0 to High(Metadata.Authors) do
        AddEpubAuthor(Book.Authors, Metadata.Authors[I], Metadata.AuthorSortNames[I]);
      for var Subject in Metadata.Subjects do
      begin
        TGenresHelper.Add(Book.Genres, '', Subject, '');
        Book.Genres[High(Book.Genres)].Origin := goEpubSubject;
      end;
    end
    else
      for var Author in Metadata.Authors do TAuthorsHelper.Add(Book.Authors, Author, '', '');
    Book.Publisher := Metadata.Publisher;
    Book.City := Metadata.City;
    Book.ISBN := Metadata.ISBN;
    Book.PubYear := Metadata.PubYear;
    Book.Translators := Metadata.Translators;
    Book.Annotation := Metadata.Annotation;
  end;
end;

procedure TImportFB2Thread.ProcessFileListArchive;
const
  MaxMetadataMember = 256*1024*1024;
type
  TBookRecordArray = array of TBookRecord;
  TStringArray = array of string;
var
  i, j, k, EntryIndex, EntryCount: Integer;
  R: TBookRecord;
  AFileName, Extension: string;
  FS: TMemoryStream;
  NoErrors, Comic: Boolean;
  ArchiveSize: Int64;
  MatchedEntryCount: Integer;
  Zip: TMHLZip;
  Records: TBookRecordArray;
  EntryNames: TStringArray;
  NewFolder: string;
  ArchiveName: string;
  StoredArchiveName: string;
  TargetArchiveName: string;
  CreatedArchiveName: string;
  AddedBeforeArchive: Integer;
  BookID: Integer;
  Added, Defective: Integer;
begin
  Added := 0;
  Defective := 0;

  FProgressEngine.BeginOperation(FFiles.Count, rstrProcessedArchives, rstrProcessedArchives);
  try
    for i := 0 to FFiles.Count - 1 do
    begin
      if Canceled then
        Break;

      NoErrors := True;
      Zip := nil;
      SetLength(Records, 0);
      SetLength(EntryNames, 0);
      CreatedArchiveName := '';

      // [BUGFIX] Zip is initialised to nil before the try so that FreeAndNil in
      // the finally block is always safe, even when the constructor throws.
      try
        try
          Zip := TMHLZip.Create(FFiles[i], True, False,
            function: Boolean begin Result := Canceled; end);
          Comic := Zip.IsImageOnlyComic;
          if Comic then
          begin
            ArchiveSize := TFile.GetSize(FFiles[i]);
            if ArchiveSize>MaxInt then raise EReadError.Create('Файл слишком велик для каталога.');
          end;
          EntryCount := Zip.FileCount;
        except
          on E: Exception do
          begin
            if Canceled then Break;
            Teletype(rstrErrorUnpacking + FFiles[i] + '. ' + E.Message, tsError);
            LogWarning('ProcessFileListArchive: cannot open "%s" — %s',
              [FFiles[i], E.Message]);
            Inc(Defective);
            FProgressEngine.AddProgress;
            Continue;
          end;
        end;

        MatchedEntryCount := 0;

        if Comic then
        begin
          ArchiveName := ExtractFileName(FFiles[i]);
          R.Clear;
          R.FileExt := LowerCase(ExtractFileExt(ArchiveName));
          R.FileName := ChangeFileExt(ArchiveName,'');
          R.Title := R.FileName;
          R.LibID := NewLocalBookID;
          R.Size := Integer(ArchiveSize);
          R.Date := Now;
          Include(R.BookProps,bpIsLocal);
          Records := TBookRecordArray.Create(R);
          EntryNames := TStringArray.Create(ArchiveName);
          MatchedEntryCount := 1;
        end
        else
          for EntryIndex := 0 to EntryCount - 1 do
          begin
            if Canceled then Break;
            AFileName := Zip.FileNames[EntryIndex];
            Extension := LowerCase(ExtractFileExt(AFileName));
            if not IsLocalImportFormat(Extension) or IsMetadataContainer(Extension) then Continue;
            R.Clear;
            Inc(MatchedEntryCount);

            R.FileExt := Extension;
            R.FileName := ChangeFileExt(AFileName, '');
            R.Title := ChangeFileExt(ExtractFileName(AFileName), '');
            R.InsideNo := EntryIndex;
            R.Date     := Now;
            Include(R.BookProps, bpIsLocal);
            if Extension <> FB2_EXTENSION then R.LibID := NewLocalBookID;

            FS := nil;
            try
              try
                R.Size := Zip.FileSizes[EntryIndex];
                if R.Size = 0 then raise EReadError.Create('Файл пуст.');
                if (Extension = FB2_EXTENSION) or IsMetadataPackage(Extension) then
                begin
                  if R.Size > MaxMetadataMember then
                    raise EReadError.Create('Файл слишком велик для чтения описания.');
                  FS := Zip.ExtractToStream(EntryIndex);
                  ReadImportedMetadata(FS, R);
                end;

                j := Length(Records);
                SetLength(Records, j + 1);
                SetLength(EntryNames, j + 1);
                Records[j] := R;
                EntryNames[j] := AFileName;
              except
                on E: Exception do
                begin
                  NoErrors := False;
                  Teletype(Format(rstrArchiveBookError,
                    [AFileName, ExtractFileName(FFiles[i]), E.Message]), tsError);
                  LogWarning('ProcessFileListArchive: failed to parse "%s" in "%s" — %s',
                    [AFileName, FFiles[i], E.Message]);
                  Inc(Defective);
                end;
              end;
            finally
              FreeAndNil(FS);
            end;
          end;

        if Canceled then Break;

        if MatchedEntryCount = 0 then
        begin
          Teletype(Format(rstrNoSupportedArchiveBooks, [ExtractFileName(FFiles[i])]), tsError);
          Inc(Defective);
        end;

        if Length(Records) > 0 then
        begin
          AddedBeforeArchive := Added;
          try
            if Settings.EnableSort and NoErrors and
               (MatchedEntryCount = 1) and (Length(Records) = 1) and
               (Records[0].FileExt = FB2_EXTENSION) and
               not IsSevenZipArchive(FFiles[i]) then
              SortFilesZip(Records[0], FFiles[i], EntryNames[0],
                CreatedArchiveName)
            else
            begin
              if Settings.EnableSort then
              begin
                // A multi-book container cannot have one unambiguous template
                // name.  A 7z container is deliberately read-only as well, so
                // it cannot be renamed internally like an ordinary ZIP.
                // Preserve the archive and every entry, but still place the
                // container in the templated folder of its first book.
                Records[0].Folder := FFiles[i];
                NewFolder := GetNewFolder(Settings.FB2FolderTemplate, Records[0]);
                if not CreateFolders(FCollectionRoot, NewFolder) then
                  RaiseLastOSError;

                ArchiveName := ExtractFileName(FFiles[i]);
                TargetArchiveName := TPath.Combine(
                  TPath.Combine(FCollectionRoot, NewFolder), ArchiveName
                );
                if CopyForImport(FFiles[i], TargetArchiveName) then
                  CreatedArchiveName := TargetArchiveName;
                StoredArchiveName := TPath.Combine(NewFolder, ArchiveName);
              end
              else
                StoredArchiveName := ExtractRelativePath(FCollectionRoot, FFiles[i]);

              for k := 0 to High(Records) do
                if Comic then
                  Records[k].Folder := ExtractFilePath(StoredArchiveName)
                else
                  Records[k].Folder := StoredArchiveName;
            end;

            for k := 0 to High(Records) do
            begin
              try
                if Canceled then Break;
                BookID := FCollection.InsertBook(
                  Records[k], True, True, FImportCache
                );
                if BookID <> 0 then
                  Inc(Added)
                else
                  Inc(Defective);
              except
                on E: Exception do
                begin
                  Teletype(Format(rstrArchiveBookError,
                    [EntryNames[k], ExtractFileName(FFiles[i]), E.Message]), tsError);
                  LogWarning('ProcessFileListArchive: failed to insert "%s" from "%s" — %s',
                    [Records[k].FileName, FFiles[i], E.Message]);
                  Inc(Defective);
                end;
              end;
            end;

            if Added = AddedBeforeArchive then
              ForgetCreatedFile(CreatedArchiveName, True);
          except
            on E: Exception do
            begin
              ForgetCreatedFile(CreatedArchiveName, True);
              Teletype(rstrErrorUnpacking + FFiles[i], tsError);
              LogWarning('ProcessFileListArchive: failed to sort "%s" — %s',
                [FFiles[i], E.Message]);
              Inc(Defective, Length(Records));
            end;
          end;
        end;

        FProgressEngine.AddProgress;
      finally
        // Safe: Zip is nil if constructor failed (caught above and we Continued),
        // or a valid instance otherwise.
        FreeAndNil(Zip);
      end;
    end;

    Inc(FAddCount, Added);
    Inc(FDefectCount, Defective);
  finally
    FProgressEngine.EndOperation;
  end;
end;

procedure TImportFB2Thread.SortFilesZip(var R: TBookRecord;
  const SourceArchive, SourceEntryName: string; out CreatedFileName: string);
var
  NewFileName, NewFolder: string;
  ArchiveName: string;
  NewArchiveName: string;
  ArchiveFileName: string;
  TemplateBook: TBookRecord;
  archiver: TMHLZip;
begin
  CreatedFileName := '';
  ArchiveName := ExtractFileName(SourceArchive);
  R.Folder := SourceArchive;
  NewFolder := GetNewFolder(Settings.FB2FolderTemplate, R);
  if not CreateFolders(FCollectionRoot, NewFolder) then
    RaiseLastOSError;

  // The historical template contract evaluates the file name after the book
  // already points at the copied (but not yet renamed) archive.
  R.Folder := TPath.Combine(NewFolder, ArchiveName);
  TemplateBook := R;
  TemplateBook.FileName := TPath.GetFileNameWithoutExtension(
    CleanFileName(ExtractFileName(SourceEntryName)));
  NewFileName := GetNewFileName(Settings.FB2FileTemplate, TemplateBook);
  if NewFileName <> '' then
    NewArchiveName := NewFileName + FFb2ArchiveExt
  else
    NewArchiveName := ExtractFileName(SourceArchive);

  ArchiveFileName := TPath.Combine(
    TPath.Combine(FCollectionRoot, NewFolder), NewArchiveName
  );
  if CopyForImport(SourceArchive, ArchiveFileName) then
    CreatedFileName := ArchiveFileName;
  R.Folder := TPath.Combine(NewFolder, NewArchiveName);

  if NewFileName = '' then
    Exit;

  archiver := nil;
  try
    archiver := TMHLZip.Create(ArchiveFileName, False, True);
    try
      archiver.RenameFile(SourceEntryName, NewFileName + R.FileExt);
      // Only publish the new inner name after System.Zip confirmed the rename.
      R.InsideNo := archiver.LastIndex;
      R.FileName := NewFileName;
    except
      on E: Exception do
        LogWarning('SortFilesZip: failed to rename file inside archive "%s" — %s',
          [ArchiveFileName, E.Message]);
    end;
  finally
    FreeAndNil(archiver);
  end;
end;

procedure TImportFB2Thread.WorkFunction;
var
  BulkOperationActive: Boolean;
begin
  FAddCount := 0;
  FDefectCount := 0;

  // [BUGFIX] Removed `FFiles := TStringList.Create` — FFiles is now created and
  // owned by the base class constructor (TImportFB2ThreadBase.Create).
  // Creating it here again was leaking the instance allocated by the base class.

  Teletype(rstrImportFB2);

  FTargetExt := FB2_EXTENSION;
  FZipFolder := False;

  ScanFolder;
  if Canceled then
  begin
    Teletype(Format(rstrAddedBooksTotal, [FAddCount, FDefectCount]), tsInfo);
    Exit;
  end;

  BulkOperationActive := True;
  FCollection.BeginBulkOperation;
  try
    ProcessFileList;
    if Canceled then
    begin
      FCollection.EndBulkOperation(False);
      BulkOperationActive := False;
      RollbackFileOperations;
      Exit;
    end;
    FCollection.EndBulkOperation(True);
    BulkOperationActive := False;
    FChangesCommitted := True;
    CommitFileOperations;
  except
    try
      if BulkOperationActive then
        FCollection.EndBulkOperation(False);
    finally
      RollbackFileOperations;
    end;
    raise;
  end;
  CollectionCommitted(FCollectionID);

  Teletype(rstrImportFB2Zip);
  FZipFolder := True;

  case FArchiveFormat of
    afZip:
    begin
      FTargetExt := ZIP_EXTENSION;
      FFb2ArchiveExt := FB2ZIP_EXTENSION;
    end;
    else
      Assert(False, 'Not supported');
  end;

  ScanFolder;
  if Canceled then
  begin
    Teletype(Format(rstrAddedBooksTotal, [FAddCount, FDefectCount]), tsInfo);
    Exit;
  end;

  BulkOperationActive := True;
  FCollection.BeginBulkOperation;
  try
    ProcessFileListArchive;
    if Canceled then
    begin
      FCollection.EndBulkOperation(False);
      BulkOperationActive := False;
      RollbackFileOperations;
      Exit;
    end;
    FCollection.EndBulkOperation(True);
    BulkOperationActive := False;
    FChangesCommitted := True;
    CommitFileOperations;
  except
    try
      if BulkOperationActive then
        FCollection.EndBulkOperation(False);
    finally
      RollbackFileOperations;
    end;
    raise;
  end;
  CollectionCommitted(FCollectionID);
  FOperationSuccess := True;

  Teletype(Format(rstrAddedBooksTotal, [FAddCount, FDefectCount]), tsInfo);
end;

constructor TImportLocalBookThread.Create(const CollectionID: Integer; const Sources: TArray<string>;
  const KeepSource: Boolean; const FileNameMask: string);
begin
  inherited Create(CollectionID,afZip);
  FSources := Copy(Sources);
  FKeepSource := KeepSource;
  FFileNamePattern := TImportFileNamePattern.Parse(FileNameMask);
end;

function ImportBookOpf(const Source: string): string;
var Folder, BaseName, Candidate: string; Entry: TSearchRec; Status: Integer;
  function BookBaseName(const Name: string): string;
  begin
    Result := ChangeFileExt(Name,'');
    if Name.EndsWith('.fb2.zip',True) then Result := ChangeFileExt(Result,'');
  end;
begin
  Result := '';
  Folder := ExtractFilePath(Source);
  BaseName := BookBaseName(ExtractFileName(Source));
  Candidate := Folder+BaseName+'.opf';
  if FileExists(DeletionNativePath(Candidate)) then Exit(Candidate);
  Candidate := Folder+CalibreMetadataName;
  if not FileExists(DeletionNativePath(Candidate)) then Exit;

  // A generic OPF can describe several formats of the same book, as in calibre.
  Status := FindFirst(DeletionNativePath(Folder+'*'),faAnyFile,Entry);
  if Status<>0 then Exit;
  try
    repeat
      if ((Entry.Attr and faDirectory)=0) and not SameText(Entry.Name,'cover.jpg') and
        IsLocalImportFormat(ExtractFileExt(Entry.Name).ToLowerInvariant) and
        not SameText(BookBaseName(Entry.Name),BaseName) then Exit;
      Status := FindNext(Entry);
    until Status<>0;
    if Status=ERROR_NO_MORE_FILES then Result := Candidate;
  finally System.SysUtils.FindClose(Entry); end;
end;

function TImportLocalBookThread.ReadCompanionMetadata(const Source, OpfFile, CalibreRoot: string;
  out Metadata: TFB2CatalogMetadata): Boolean;
  function ReadOpf: Boolean;
  var Handle: THandle; Info: TByHandleFileInformation; Stream: THandleStream;
    Details: string; Status: TFB2MetadataStatus;
  begin
    Result := False;
    if OpfFile='' then Exit;
    Handle := CreateFile(PChar(DeletionNativePath(OpfFile)),GENERIC_READ,FILE_SHARE_READ or FILE_SHARE_DELETE,
      nil,OPEN_EXISTING,FILE_FLAG_OPEN_REPARSE_POINT,0);
    if Handle=INVALID_HANDLE_VALUE then Exit;
    try
      if not GetFileInformationByHandle(Handle,Info) or
        ((Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT))<>0) then Exit;
      Stream := THandleStream.Create(Handle);
      try
        Status := ReadOpfMetadata(Stream,Metadata,Details,True,
          function: Boolean begin Result := Canceled; end);
      finally Stream.Free; end;
    finally CloseHandle(Handle); end;
    if Status=fmsCanceled then Abort;
    Result := Status=fmsComplete;
  end;
begin
  Metadata := Default(TFB2CatalogMetadata);
  if ReadOpf then Exit(True);
  Result := False;
  if (CalibreRoot='') or (CalibreBookID(Source)=0) then Exit;
  try
    if not SameText(FCalibreRoot,CalibreRoot) then
    begin
      FreeAndNil(FCalibreLibrary);
      FCalibreRoot := CalibreRoot;
      FCalibreLibrary := TCalibreLibrary.Create(CalibreRoot);
    end;
    if Assigned(FCalibreLibrary) then Result:=FCalibreLibrary.ReadMetadata(Source,Metadata);
  except
    on E: ESQLiteException do LogWarning('Calibre metadata could not be read: %s',[E.Message]);
  end;
  if not Result then Metadata:=Default(TFB2CatalogMetadata);
end;

function CompanionLanguage(const Value: string): string;
const ISO639Aliases =
  '|aar=aa|afr=af|aka=ak|amh=am|ara=ar|asm=as|aze=az|bak=ba|bam=bm|bel=be|ben=bn|bod=bo'+
  '|bos=bs|bre=br|bul=bg|cat=ca|ces=cs|che=ce|chu=cu|chv=cv|cor=kw|cos=co|cym=cy|dan=da'+
  '|deu=de|div=dv|dzo=dz|ell=el|eng=en|epo=eo|est=et|eus=eu|ewe=ee|fao=fo|fas=fa|fin=fi'+
  '|fra=fr|fry=fy|ful=ff|gla=gd|gle=ga|glg=gl|glv=gv|grn=gn|guj=gu|hau=ha|heb=he|hin=hi'+
  '|hrv=hr|hun=hu|hye=hy|ibo=ig|iii=ii|iku=iu|ina=ia|ind=id|isl=is|ita=it|jav=jv|jpn=ja'+
  '|kal=kl|kan=kn|kas=ks|kat=ka|kau=kr|kaz=kk|khm=km|kik=ki|kin=rw|kir=ky|kor=ko|lao=lo'+
  '|lat=la|lav=lv|lin=ln|lit=lt|ltz=lb|lub=lu|lug=lg|mal=ml|mar=mr|mkd=mk|mlg=mg|mlt=mt'+
  '|mon=mn|mri=mi|msa=ms|mya=my|nbl=nr|nde=nd|nep=ne|nld=nl|nno=nn|nob=nb|nor=no|oci=oc'+
  '|ori=or|orm=om|oss=os|pan=pa|pol=pl|por=pt|pus=ps|que=qu|roh=rm|ron=ro|run=rn|rus=ru'+
  '|sag=sg|san=sa|sin=si|slk=sk|slv=sl|sme=se|sna=sn|snd=sd|som=so|sot=st|spa=es|sqi=sq'+
  '|srd=sc|srp=sr|ssw=ss|sun=su|swa=sw|swe=sv|tam=ta|tat=tt|tel=te|tgk=tg|tha=th|tir=ti'+
  '|ton=to|tsn=tn|tso=ts|tuk=tk|tur=tr|uig=ug|ukr=uk|urd=ur|uzb=uz|ven=ve|vie=vi|vol=vo'+
  '|wol=wo|xho=xh|yid=yi|yor=yo|zho=zh|zul=zu|chi=zh|cze=cs|dut=nl|fre=fr|ger=de|gre=el'+
  '|ice=is|mac=mk|may=ms|mao=mi|per=fa|rum=ro|slo=sk|tib=bo|wel=cy|alb=sq|arm=hy|geo=ka'+
  '|baq=eu|bur=my|';
var Delimiter, AliasAt: Integer;
begin
  Result := Value.Trim.ToLowerInvariant;
  Delimiter := LastDelimiter('-_',Result);
  if Delimiter>0 then Result:=Result.Split(['-','_'])[0];
  if Result='und' then Exit('');
  if Length(Result)<>3 then Exit;
  AliasAt := Pos('|'+Result+'=',ISO639Aliases);
  if AliasAt>0 then Result := Copy(ISO639Aliases,AliasAt+5,2);
end;

procedure TImportLocalBookThread.ApplyCompanionMetadata(const Metadata: TFB2CatalogMetadata; var Book: TBookRecord);
var Annotation, Language: string;
begin
  if Metadata.Title<>'' then Book.Title := Metadata.Title;
  if Length(Metadata.Authors)>0 then
  begin
    Book.Authors := nil;
    for var I:=0 to High(Metadata.Authors) do
      AddEpubAuthor(Book.Authors,Metadata.Authors[I],Metadata.AuthorSortNames[I]);
  end;
  Language := CompanionLanguage(Metadata.Language);
  if Language<>'' then Book.Lang := Language;
  if Metadata.SeriesTitle<>'' then
  begin
    if (Book.Series<>Metadata.SeriesTitle) or (Metadata.SeriesNumber<>0) then
      Book.SeqNumber := Metadata.SeriesNumber;
    Book.Series := Metadata.SeriesTitle;
  end;
  if Metadata.Publisher<>'' then Book.Publisher := Metadata.Publisher;
  if Metadata.City<>'' then Book.City := Metadata.City;
  if Metadata.PubYear>0 then Book.PubYear := Metadata.PubYear;
  if Metadata.ISBN<>'' then Book.ISBN := Metadata.ISBN;
  if Metadata.Translators<>'' then Book.Translators := Metadata.Translators;
  if Metadata.Keywords<>'' then Book.KeyWords := Metadata.Keywords
  else if Length(Metadata.Subjects)>0 then Book.KeyWords := string.Join('; ',Metadata.Subjects);
  if Metadata.Annotation<>'' then
  begin
    Annotation := TRegEx.Replace(Metadata.Annotation,'(?i)</(?:p|div)>|<br\s*/?>',sLineBreak);
    Annotation := TNetEncoding.HTML.Decode(TRegEx.Replace(Annotation,'</?[A-Za-z][^<>]*>','')).Trim;
    if Annotation<>'' then Book.Annotation := Annotation;
  end;
end;

procedure TImportLocalBookThread.AddSelectedBook(const DisplayName, RelativeFolder,
  Name, Extension, LocalID: string; const Size, ArchiveIndex: Integer; Input: TStream;
  const Metadata: TFB2CatalogMetadata; const MetadataExtension: string);
var
  Book: TBookRecord;
  MatchedName: Boolean;
  FileAuthor, FileTitle: string;
begin
  Book.Clear;
  Book.LibID := LocalID;
  MatchedName := FFileNamePattern.TryMatch(
    ChangeFileExt(ExtractFileName(DisplayName.Replace('/', PathDelim)), ''), FileAuthor, FileTitle);
  if not MatchedName then Book.Title := ChangeFileExt(ExtractFileName(DisplayName),'');
  Book.Folder := RelativeFolder;
  Book.FileName := Name;
  Book.FileExt := Extension;
  Book.InsideNo := ArchiveIndex;
  Book.Size := Size;
  Book.Date := Now;
  Include(Book.BookProps,bpIsLocal);

  if Assigned(Input) then
  begin
    if MetadataExtension<>'' then Book.FileExt := MetadataExtension;
    ReadImportedMetadata(Input, Book);
    Book.FileExt := Extension;
  end;
  ApplyCompanionMetadata(Metadata,Book);
  if MatchedName then
  begin
    if Book.Title.Trim = '' then Book.Title := FileTitle;
    if Length(Book.Authors) = 0 then AddEpubAuthor(Book.Authors, FileAuthor, '');
  end;

  if Canceled then Abort;
  if FCollection.InsertBook(Book,False,False,FImportCache)=0 then
    raise EInvalidOperation.CreateFmt('Не удалось добавить книгу «%s».',[Book.Title]);
end;

function TImportLocalBookThread.ImportSource(const Source, OpfFile, CalibreRoot: string): Integer;
var SkippedMembers: TArray<string>;
begin
  Result := ImportSource(Source,OpfFile,CalibreRoot,nil,nil,SkippedMembers);
end;

function TImportLocalBookThread.ImportSource(const Source, OpfFile, CalibreRoot: string;
  const PendingMembers, RegisteredMembers: TArray<string>;
  out SkippedMembers: TArray<string>): Integer;
const
  MaxMetadataMember = 256*1024*1024;
var
  Extension, Detected, Folder, Path, RelativePath, Name, LocalID, Member, MemberExt, ID: string;
  BookFolder, StoredExtension, SourcePath: string;
  Attr: DWORD;
  Archive: TMHLZip;
  Input: TStream;
  Added: Integer;
  Pending, Registered: TDictionary<string,Byte>;
  Skipped: TList<string>;
  Metadata, MemberMetadata: TFB2CatalogMetadata;
  HasMetadata, Retrying: Boolean;
  function MemberKey(const Entry: string): string;
  begin
    // The catalogue stores the extension in lower case. Archive folders
    // and stems remain case-sensitive, even on Windows.
    Result := ChangeFileExt(Entry,LowerCase(ExtractFileExt(Entry)));
  end;
begin
  SkippedMembers := nil;
  Retrying := Length(PendingMembers)>0;
  SourcePath := Source;
  if Length(SourcePath)>=MAX_PATH then SourcePath := DeletionNativePath(SourcePath);
  if not FileExists(SourcePath) then raise EInOutError.Create('Выбранный файл недоступен.');
  Detected := DetectReaderExtension(SourcePath);
  Extension := LowerCase(ExtractFileExt(Source));
  // Comic archives remain a single book. Preserve the Kindle suffix when
  // the shared MOBI signature cannot distinguish the container versions.
  if not (((Detected='.zip') and (Extension='.cbz')) or
    ((Detected='.7z') and (Extension='.cb7')) or
    ((Detected='.rar') and (Extension='.cbr')) or
    ((Detected='.mobi') and ((Extension='.azw') or (Extension='.azw3') or (Extension='.prc')))) then
  begin
    if Detected<>'' then Extension := Detected;
  end;
  if not IsLocalImportFormat(Extension) then
    raise ENotSupportedException.Create('Этот файл не распознан как книга или документ.');
  if Retrying and not IsMetadataContainer(Extension) then Exit(0);
  HasMetadata := ReadCompanionMetadata(Source,OpfFile,CalibreRoot,Metadata);

  LocalID := NewLocalBookID(FKeepSource);
  if FKeepSource then
  begin
    Path := SourcePath;
    RelativePath := Source;
    BookFolder := ExtractFilePath(Source);
    StoredExtension := ExtractFileExt(Source);
    Name := ChangeFileExt(ExtractFileName(Source),'');
  end
  else
  begin
    Name := Copy(LocalID,Length(LOCAL_BOOK_ID_PREFIX)+1,MaxInt);
    BookFolder := ImportedBookFolder;
    StoredExtension := Extension;
    Folder := TPath.Combine(FCollectionRoot,ImportedBookFolder);
    if not DirectoryExists(Folder) and not CreateDir(ExcludeTrailingPathDelimiter(Folder)) then
      RaiseLastOSError;
    Attr := GetFileAttributes(PChar(ExcludeTrailingPathDelimiter(Folder)));
    if (Attr=INVALID_FILE_ATTRIBUTES) or ((Attr and FILE_ATTRIBUTE_REPARSE_POINT)<>0) then
      raise EInOutError.Create('Папка для своих книг недоступна или является ссылкой.');
    RelativePath := ImportedBookFolder+Name+Extension;
    Path := TPath.Combine(FCollectionRoot,RelativePath);
    if not CopyForImport(SourcePath,Path) then
      raise EInOutError.Create('Не удалось создать отдельную копию файла.');
  end;

  Pending := nil;
  Registered := nil;
  Skipped := nil;
  try
    if Retrying then
    begin
      Pending := TDictionary<string,Byte>.Create;
      Registered := TDictionary<string,Byte>.Create;
      for var Entry in PendingMembers do Pending.TryAdd(MemberKey(Entry),0);
      for var Entry in RegisteredMembers do Registered.TryAdd(MemberKey(Entry),0);
    end;
    if not FKeepSource then
    begin
      Attr := GetFileAttributes(PChar(Path));
      if (Attr=INVALID_FILE_ATTRIBUTES) or
        (((Attr and FILE_ATTRIBUTE_READONLY)<>0) and
        not SetFileAttributes(PChar(Path),Attr and not FILE_ATTRIBUTE_READONLY)) then
        RaiseLastOSError;
    end;
    if Canceled then Abort;
    FCollection.BeginBulkOperation;
    try
      Added := 0;
      // Index members only when the archive can be reopened at its original
      // name. A renamed archive is opened by signature from its single entry.
      if IsArchiveExt(Path) and SameText(StoredExtension,Extension) then
      begin
        Archive := TMHLZip.Create(Path,True,False,function: Boolean begin Result:=Canceled; end);
        try
          if not Retrying and Archive.IsImageOnlyComic then
          begin
            var ArchiveSize := TFile.GetSize(Path);
            if ArchiveSize>MaxInt then raise EReadError.Create('Файл слишком велик для каталога.');
            AddSelectedBook(Source,BookFolder,Name,StoredExtension,LocalID,Integer(ArchiveSize),0,nil,Metadata);
            Added := 1;
          end
          else
          begin
            MemberMetadata := Default(TFB2CatalogMetadata);
            if Retrying then
              for var I:=0 to Archive.FileCount-1 do
              begin
                if Canceled then Abort;
                var Key := MemberKey(Archive.FileNames[I]);
                var Matches: Byte;
                if Pending.TryGetValue(Key,Matches) and (Matches<2) then
                  Pending[Key] := Matches+1;
              end;
            if HasMetadata then
            begin
              var BooksInArchive := 0;
              for var I:=0 to Archive.FileCount-1 do
              begin
                if Canceled then Abort;
                MemberExt := ExtractFileExt(Archive.FileNames[I]).ToLowerInvariant;
                if IsLocalImportFormat(MemberExt) and not IsMetadataContainer(MemberExt) then Inc(BooksInArchive);
                if BooksInArchive>1 then Break;
              end;
              if BooksInArchive=1 then MemberMetadata := Metadata;
            end;
            for var I:=0 to Archive.FileCount-1 do
            begin
              if Canceled then Abort;
              Member := Archive.FileNames[I];
              MemberExt := LowerCase(ExtractFileExt(Member));
              if not IsLocalImportFormat(MemberExt) or IsMetadataContainer(MemberExt) then Continue;
              var MemberName := Copy(Member,1,Length(Member)-Length(MemberExt));
              if Retrying then
              begin
                var Key := MemberName+MemberExt;
                var Matches: Byte;
                if Registered.ContainsKey(Key) or not Pending.TryGetValue(Key,Matches) then Continue;
                if Matches>1 then
                begin
                  if not Assigned(Skipped) then Skipped := TList<string>.Create;
                  Skipped.Add(Member);
                  Teletype(Format(rstrArchiveBookError,[Member,ExtractFileName(Source),
                    'В архиве несколько файлов с одинаковым именем и расширением.']),tsWarning);
                  Continue;
                end;
              end;
              Input := nil;
              try
                try
                  var MemberSize := Archive.FileSizes[I];
                  if MemberSize<=0 then
                    raise EUnreadableImportBook.Create('Файл пуст или слишком велик для каталога.');
                  if Added=0 then ID := LocalID else ID := NewLocalBookID(FKeepSource);
                  if (MemberExt=FB2_EXTENSION) or IsMetadataPackage(MemberExt) then
                  begin
                    if MemberSize>MaxMetadataMember then
                      raise EUnreadableImportBook.Create('Файл слишком велик для чтения описания.');
                    Input := Archive.ExtractToStream(I);
                  end;
                  AddSelectedBook(Member,RelativePath,MemberName,
                    MemberExt,ID,MemberSize,I,Input,MemberMetadata);
                  Inc(Added);
                except
                  on E: EMHLComponentRequired do raise;
                  on E: Exception do
                  begin
                    if Canceled or
                      not ((E is EUnreadableImportBook) or (E is EZipException) or (E is EMHLExternalToolError)) then raise;
                    if not Assigned(Skipped) then Skipped := TList<string>.Create;
                    Skipped.Add(Member);
                    Teletype(Format(rstrArchiveBookError,[Member,ExtractFileName(Source),E.Message]),tsWarning);
                  end;
                end;
              finally
                Input.Free;
              end;
            end;
          end;
        finally
          Archive.Free;
        end;
      end
      else if not Retrying then
      begin
        Input := TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
        try
          if Input.Size=0 then raise EReadError.Create('Выбранный файл пуст.');
          if Input.Size>MaxInt then raise EReadError.Create('Файл слишком велик для каталога.');
          AddSelectedBook(Source,BookFolder,Name,StoredExtension,LocalID,Integer(Input.Size),0,Input,
            Metadata,Extension);
          Added := 1;
        finally
          Input.Free;
        end;
      end;
      if (Added=0) and not Retrying then
      begin
        if Assigned(Skipped) then raise EReadError.Create('В архиве не удалось прочитать ни одной книги.');
        raise EReadError.Create('В архиве нет поддерживаемых книг.');
      end;
      if Canceled then Abort;
      FCollection.EndBulkOperation(True);
    except
      if FCollection.InBulkOperation then FCollection.EndBulkOperation(False)
      else if FCollection.ResolveBookID(LocalID,0)<>0 then
      begin
        // A failure after committing must not remove a catalogued file.
        if not FKeepSource then ForgetCreatedFile(Path,False);
        CollectionCommitted(FCollectionID);
      end;
      raise;
    end;
    if not FKeepSource then ForgetCreatedFile(Path,False);
    if Added>0 then CollectionCommitted(FCollectionID);
    if Assigned(Skipped) then
    begin
      SkippedMembers := Skipped.ToArray;
      Teletype(Format('«%s». Добавлено книг: %d. Пропущено: %d.',[ExtractFileName(Source),Added,Skipped.Count]),tsInfo);
    end;
    Result := Added;
  finally
    Skipped.Free;
    Registered.Free;
    Pending.Free;
    RollbackFileOperations;
  end;
end;

procedure TImportLocalBookThread.Uninitialize;
begin
  try FreeAndNil(FCalibreLibrary); finally inherited; end;
end;

procedure TImportLocalBookThread.WorkFunction;
var
  Source: string;
  Added, Failed: Integer;
begin
  if not isLocalCollection(FCollection.CollectionCode) or
    IsPackedCollectionCatalog(FCollection.GetProperty(PROP_DATAFILE)) then
  begin
    Teletype('Свои файлы можно добавить в обычную локальную коллекцию.',tsError);
    Exit;
  end;
  Added := 0;
  Failed := 0;
  FProgressEngine.BeginOperation(Length(FSources),rstrSelectedFilesProgress,rstrSelectedFilesProgress);
  try
    for Source in FSources do
    begin
      if Canceled then Break;
      try
        FCurrentSource := TPath.GetFullPath(Source);
        Inc(Added, ImportSource(FCurrentSource,ImportBookOpf(FCurrentSource),CalibreLibraryForBook(FCurrentSource)));
      except
        on E: Exception do
        begin
          if Canceled and (E is EAbort) then Break;
          Inc(Failed);
          Teletype(Format('Не удалось добавить «%s». %s',[ExtractFileName(Source),E.Message]),tsError);
          LogWarning('Local book import failed for "%s": %s',[Source,E.Message]);
          // A rolled-back file may have added author or series IDs to this cache.
          FreeAndNil(FImportCache);
          FImportCache := TImportCache.Create;
        end;
      end;
      FCurrentSource := '';
      FProgressEngine.AddProgress;
    end;
  finally
    FCurrentSource := '';
    FProgressEngine.EndOperation;
  end;
  FOperationSuccess := (Added>0) and not Canceled;
  Teletype(Format('Добавлено книг: %d. Файлов с ошибками: %d.',[Added,Failed]),tsInfo);
end;

end.
