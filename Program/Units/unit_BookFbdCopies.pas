unit unit_BookFbdCopies;

interface

uses System.SysUtils, unit_Globals, unit_BookImportScan;

type
  TFbdCopyOptions = record
    Destination: string;
    Pattern: TImportFileNamePattern;
    UsePattern, UseCatalogueNames, IncludeCover, MakeZip, BesideBook: Boolean;
  end;
  TFbdCopyItem = record
    Title, Author, Stem, FileName: string;
    MaskMatched: Boolean;
  end;
  TFbdCopyResult = (fcrSaved, fcrSkipped, fcrExists);

function FbdCopyPreview(const Book: TBookRecord; const Options: TFbdCopyOptions): TFbdCopyItem;
function FbdCopyAllowed(const Book: TBookRecord; BesideBook: Boolean=False): Boolean;
function WriteFbdCopy(const Book: TBookRecord; const Options: TFbdCopyOptions;
  const Canceled: TFunc<Boolean>): TFbdCopyResult;

implementation

uses Winapi.Windows, System.Classes, System.IOUtils, System.StrUtils, System.Zip,
  FBDDocument, FBDAuthorTable, unit_BookMetadataCache, unit_MHLArchiveHelpers;

function SafeStem(const Value: string): string;
begin
  Result := Copy(Trim(Value), 1, 150);
  for var I := 1 to Length(Result) do
    if (Ord(Result[I]) < 32) or CharInSet(Result[I], ['<', '>', ':', '"', '/', '\', '|', '?', '*']) then
      Result[I] := '_';
  if (Length(Result) > 0) and CharInSet(Result[1], ['.', ' ']) then Result := '_' + Result;
  while (Length(Result) > 0) and CharInSet(Result[Length(Result)], ['.', ' ']) do
    SetLength(Result, Length(Result) - 1);
  if Result = '' then Result := 'Книга';
  if MatchText(Result.Split(['.'])[0], ['CON','PRN','AUX','NUL','COM1','COM2','COM3','COM4','COM5',
    'COM6','COM7','COM8','COM9','LPT1','LPT2','LPT3','LPT4','LPT5','LPT6','LPT7','LPT8','LPT9']) then
    Result := '_' + Result;
end;

function FbdCopyPreview(const Book: TBookRecord; const Options: TFbdCopyOptions): TFbdCopyItem;
var SourceStem, Name, Author, Title: string;
begin
  Result := Default(TFbdCopyItem);
  SourceStem := ExtractFileName(StringReplace(Book.FileName, '/', '\', [rfReplaceAll]));
  Result.Title := Book.Title;
  Result.Author := TAuthorsHelper.GetList(Book.Authors);
  if Options.UsePattern and Options.Pattern.TryMatch(SourceStem, Author, Title) then
  begin
    Result.MaskMatched := True;
    Result.Author := Author;
    Result.Title := Title;
  end;
  if Trim(Result.Title) = '' then Result.Title := SourceStem;
  Name := SourceStem;
  if Options.MakeZip and Options.UseCatalogueNames then
  begin
    Name := Result.Title;
    if Trim(Result.Author) <> '' then Name := Result.Author + ' — ' + Name;
  end;
  if Options.BesideBook then Result.Stem := SourceStem
  else Result.Stem := SafeStem(Name);
  Result.FileName := Result.Stem + IfThen(Options.MakeZip and not Options.BesideBook, '.zip', '.fbd');
end;

function FbdCopyAllowed(const Book: TBookRecord; BesideBook: Boolean): Boolean;
begin
  Result := (bpIsLocal in Book.BookProps) and (Length(Book.FileExt) >= 2) and
    (Book.FileExt[1] = '.') and (ExtractFileExt('x' + Book.FileExt) = Book.FileExt) and
    not MatchText(Book.FileExt, ['.fb2', '.fbd', '.html', '.htm', '.xhtml']) and
    (Book.IsLinkedSource or not SameText(ExtractFileExt(Book.FileName), '.zip'));
  if Result and BesideBook then
    // Loose books have a directory where other tools can find the sidecar.
    // Managed archives use the ordinary export mode and are never repacked here.
    Result := not IsArchiveExt(Book.Folder) and not IsArchiveExt(Book.FileExt);
end;

function WriteFbdCopy(const Book: TBookRecord; const Options: TFbdCopyOptions;
  const Canceled: TFunc<Boolean>): TFbdCopyResult;
var
  Item: TFbdCopyItem;
  Doc: TFBDDocument;
  Lines: TStringList;
  Authors: TAuthorDataList;
  Target, TempBase, Descriptor, ArchivePath, SourceName, CoverPath, Stage, Destination: string; MakeZip: Boolean;
  Archive: TZipFile;
  Payload: TStream;
  Token: TGUID;
  ErrorCode: DWORD;
  Format: TBookFormat;
begin
  if not FbdCopyAllowed(Book, Options.BesideBook) then Exit(fcrSkipped);
  Format := Book.GetBookFormat;
  if not (Format in [bfRaw, bfRawArchive]) or (Options.BesideBook and (Format<>bfRaw)) then Exit(fcrSkipped);
  Item := FbdCopyPreview(Book, Options);
  Destination := Options.Destination;
  MakeZip := Options.MakeZip and not Options.BesideBook;
  if Options.BesideBook then
  begin
    SourceName := Book.GetBookFileName;
    Destination := ExtractFileDir(SourceName);
    Target := ChangeFileExt(SourceName, '.fbd');
  end
  else Target := TPath.Combine(Destination, Item.FileName);
  if FileExists(Target) or DirectoryExists(Target) then Exit(fcrExists);
  if Assigned(Canceled) and Canceled() then Abort;
  Payload := nil;
  Archive := nil;
  Doc := nil;
  Lines := nil;
  CreateGUID(Token);
  TempBase := TPath.Combine(Destination, GUIDToString(Token));
  Descriptor := TempBase + '.fbd.tmp';
  ArchivePath := TempBase + '.zip.tmp';
  try
    Payload := OpenRawBookSource(Book, nil, Canceled);
    Doc := TFBDDocument.Create(nil);
    Lines := TStringList.Create;
    Lines.Text := Book.Annotation;
    Doc.New(Destination, Item.Stem, Book.FileExt);
    Doc.ProgramUsed := 'HomeLibre';
    Doc.Title.Booktitle.Text := Item.Title;
    Doc.Title.Keywords.Text := Book.KeyWords;
    Doc.Title.Lang := Book.Lang;
    Doc.AddSeries(sltBook, Book.Series, Book.SeqNumber);
    for var Genre in Book.Genres do Doc.Title.Genre.Add(Genre.FB2GenreCode);
    if Length(Book.PublisherSeries) > 0 then Doc.AddSeries(sltPublisher,
      Book.PublisherSeries[0].SeriesTitle, Book.PublisherSeries[0].SeqNumber);
    Doc.Publisher.Publisher.Text := Book.Publisher;
    Doc.Publisher.City.Text := Book.City;
    Doc.Publisher.ISBN.Text := Book.ISBN;
    if Book.PubYear > 0 then Doc.Publisher.Year := IntToStr(Book.PubYear);
    if Item.MaskMatched then
    begin
      SetLength(Authors, 1);
      var NameParts := Item.Author.Split([' '], TStringSplitOptions.ExcludeEmpty);
      if Length(NameParts) > 0 then Authors[0].Last := NameParts[0];
      if Length(NameParts) > 1 then Authors[0].First := NameParts[1];
      if Length(NameParts) > 2 then Authors[0].Middle := string.Join(' ', Copy(NameParts, 2, MaxInt));
    end
    else
    begin
      SetLength(Authors, Book.AuthorCount);
      for var I := 0 to High(Authors) do
      begin
        Authors[I].Last := Book.Authors[I].LastName;
        Authors[I].First := Book.Authors[I].FirstName;
        Authors[I].Middle := Book.Authors[I].MiddleName;
      end;
    end;
    Doc.SetAuthors(Authors, atlBook);
    if Options.IncludeCover and (Format = bfRaw) then
    begin
      SourceName := Book.GetBookFileName;
      for var Ext in TArray<string>.Create('.jpg', '.jpeg', '.png') do
      begin
        CoverPath := ChangeFileExt(SourceName, Ext);
        if SameText(CoverPath, SourceName) or not FileExists(CoverPath) or
          (TFile.GetSize(CoverPath) > 16 * 1024 * 1024) then Continue;
        Doc.LoadCoverFromFile(CoverPath);
        Break;
      end;
    end;
    Doc.SaveDescriptionTo(Descriptor, Lines);
    Stage := Descriptor;
    if MakeZip then
    begin
      Archive := TZipFile.Create;
      Archive.Open(ArchivePath, zmWrite);
      Archive.Add(Payload, Item.Stem + Book.FileExt, zcStored);
      Archive.Add(Descriptor, Item.Stem + '.fbd');
      Archive.Close;
      Archive.Open(ArchivePath, zmRead);
      if (Archive.FileCount <> 2) or (Archive.FileInfo[0].UncompressedSize64 <> UInt64(Payload.Size)) or
        (Archive.FileInfo[1].UncompressedSize64 = 0) then
        raise EWriteError.Create('В ZIP не удалось проверить книгу и описание.');
      Archive.Close;
      Stage := ArchivePath;
    end;
    if Assigned(Canceled) and Canceled() then Abort;
    if not MoveFileEx(PChar(Stage), PChar(Target), MOVEFILE_WRITE_THROUGH) then
    begin
      ErrorCode := GetLastError;
      if ErrorCode in [ERROR_ALREADY_EXISTS, ERROR_FILE_EXISTS] then Exit(fcrExists);
      RaiseLastOSError(ErrorCode);
    end;
    Result := fcrSaved;
  finally
    Archive.Free;
    Lines.Free;
    Doc.Free;
    Payload.Free;
    System.SysUtils.DeleteFile(Descriptor);
    System.SysUtils.DeleteFile(ArchivePath);
  end;
end;

end.
