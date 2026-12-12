(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Authors Oleksiy Penkov   oleksiy.penkov@gmail.com
  *         Nick Rymanov     nrymanov@gmail.com
  *         Matvienko Sergei matv84@mail.ru
  *
  ****************************************************************************** *)

unit unit_ExportToDeviceThread;

interface

uses
  Classes,
  ShlObj,
  ActiveX,
  unit_WorkerThread,
  unit_globals,
  Dialogs,
  unit_Templater,
  unit_Interfaces,
  unit_BookExportResults, unit_BookOutput, unit_ExternalBookConverters;

type
  TExportToDeviceThread = class(TWorker)
  private type
    TFileOprecord = record
      SourceFile: string;
      OriginalSourceFile: string;
      SourceExtension: string;
      BookTitle, BookAuthor, BookLanguage, FileTitle, CatalogueData: string;
      TargetFile: string;
      CreatedOutputFile: string;
      TargetFolder: string;
      TempFile: string;
      FileName: string;
      Stream: TStream;
      ConversionTempFolder: string;
    end;

  protected
    FSystemData: ISystemData;

  private
    FAppPath: string;
    FTempPath: string;
    FFolderTemplate: string;
    FFileNameTemplate: string;
    FOverwriteFB2Info: Boolean;
    FTXTEncoding: TTXTEncoding;

    FFileOprecord: TFileOprecord;

    FBookFormat: TBookFormat;
    FBookIdList: TBookIdList;
    FStandaloneBooks: TArray<TBookRecord>;
    FResults: TBookExportResults;
    FTemplater: TTemplater;
    FExportMode: TExportMode;
    FExtractOnly: boolean;
    FExplicitFormat: Boolean;
    FKeepSourceFormat: Boolean;
    FKeepFB2EPUB, FZipEachBook, FCurrentKeepSource, FNativeZipCopy, FOverwriteExisting: Boolean;
    FNameCollision: TBookNameCollision;
    FOnNameCollision: TBookCollisionPrompt;
    FRequestedExportMode: TExportMode;
    FRequestedExplicitFormat: Boolean;
    FConvertBasic: Boolean;
    FLastWarnings: string;
    FPartialExportDeclined: Boolean;
    FProcessedFiles: string;
    FDeviceDir: string;
    FUseMTP: Boolean;
    FMarshalStream: IStream;
    FDeviceShellItem: IShellItem;
    FLastError, FRequiredComponent: string;
    FRequiredComponents: TArray<string>;
    FConverterExitCode: Cardinal;
    FCurrentBookIndex: Integer;
    FShowImageQualityChoice, FGrayscale, FStopOnDamage, FFillCatalogueMetadata: Boolean;
    FSourceFileTitle: string;
    FProtectedSourceFile: string;
    FExternalConverter: TExternalBookConverter;
    FImageQuality: string;

    FMaxTempPathLength: Integer;

    function fb2Lrf(const InpFile: string; const OutFile: string): Boolean;
    function fb2PDF(const InpFile: string; const OutFile: string): Boolean;
    function fb2Mobi(const InpFile, OutFile: string): Boolean;
    procedure ExportToZip;
    procedure SetDeviceDir(const Value: string);
    function CallExternalConverter: boolean;
    function ProcessFileFromStream: boolean;
    function ExportToFB2: boolean;
    function ActualOutputFile(const FileName: string): string;
    function ConvertBasicFile: Boolean;
    function SaveUnchangedFile: Boolean;
    procedure RemoveConversionTempFolder;
    procedure SetBookIdList(const Value: TBookIdList);
    procedure SetStandaloneBooks(const Value: TArray<TBookRecord>);
    function GetResults: TBookExportResults;
    function ResolveNameCollision(const FileName: string; out ReplaceFile: Boolean): Boolean;

  strict private
    function PrepareFile(const BookKey: TBookKey; Expected: PBookIdStruct = nil): Boolean;
    function SendFileToDevice: Boolean;
    procedure RemoveEmptyTargetFolders;

  protected
    procedure Initialize; override;
    procedure Uninitialize; override;
    procedure WorkFunction; override;

  public
    TemplateContext: TBookTemplateContext;
    constructor Create;

    property BookIdList: TBookIdList read FBookIdList write SetBookIdList;
    property StandaloneBooks: TArray<TBookRecord> write SetStandaloneBooks;
    property Results: TBookExportResults read GetResults;
    property DeviceDir: string read FDeviceDir write SetDeviceDir;
    property UseMTP: Boolean read FUseMTP write FUseMTP;
    property MarshalStream: IStream write FMarshalStream;
    property ProcessedFiles: string read FProcessedFiles;
    property RequiredComponent: string read FRequiredComponent;
    property RequiredComponents: TArray<string> read FRequiredComponents;
    property ExportMode: TExportMode read FExportMode write FExportMode;
    property ExtractOnly: boolean write FExtractOnly;
    property ExplicitFormat: Boolean read FExplicitFormat write FExplicitFormat;
    property ShowImageQualityChoice: Boolean write FShowImageQualityChoice;
    property KeepSourceFormat: Boolean read FKeepSourceFormat write FKeepSourceFormat;
    property KeepFB2EPUB: Boolean read FKeepFB2EPUB write FKeepFB2EPUB;
    property ZipEachBook: Boolean read FZipEachBook write FZipEachBook;
    property NameCollision: TBookNameCollision read FNameCollision write FNameCollision;
    property OnNameCollision: TBookCollisionPrompt read FOnNameCollision write FOnNameCollision;
    property Grayscale: Boolean read FGrayscale write FGrayscale;
    property StopOnDamage: Boolean read FStopOnDamage write FStopOnDamage;
    property FillCatalogueMetadata: Boolean read FFillCatalogueMetadata write FFillCatalogueMetadata;
    property SourceFileTitle: string read FSourceFileTitle write FSourceFileTitle;
    property ProtectedSourceFile: string write FProtectedSourceFile;
    property ExternalConverter: TExternalBookConverter write FExternalConverter;
    property ImageQuality: string read FImageQuality write FImageQuality;
    property FileNameTemplate: string read FFileNameTemplate write FFileNameTemplate;
    property FolderTemplate: string read FFolderTemplate write FFolderTemplate;
  end;

// Полный путь к внешнему конвертеру, необходимому для режима Mode.
// Возвращает '', если режим обрабатывается собственными средствами (FB2/EPUB/ZIP/TXT).
function GetConverterPath(const AppPath: string; Mode: TExportMode): string;

implementation

uses
  Windows,
  ComCtrls,
  SysUtils,
  System.StrUtils,
  IOUtils,
  unit_Consts,
  unit_Settings,
  unit_Helpers,
  dm_user,
  unit_MHLHelpers,
  unit_MHLArchiveHelpers,
  unit_WriteFb2Info,
  unit_BookConversion, unit_BookCache, unit_ReaderCache, unit_MHLExternalTools, unit_ComponentUpdates, System.Variants, unit_Diagnostics,
  unit_ExportImageQuality, unit_BookSavePolicy, unit_ReaderFormats, unit_BookCollisionDialog;

resourcestring
  rstrSaveFolderHint = 'Выберите папку, в которую можно записывать.';
  rstrSaveSourceMissing = 'Не найден исходный файл книги «%s». ' +
    'Подключите диск с книгой или проверьте папку источника.';
  rstrSaveDeviceHint = 'Подключите устройство и снова выберите папку или сохраните книгу на компьютере.';
  rstrExportFileFailed = 'Невозможно экспортировать файл «%s»' + CR + '%s' + CR + CR +
    'Обрабатывать оставшиеся файлы?';
  rstrFilesProcessed = 'Обработано книг: %u из %u';
  rstrCompleted = 'Завершение операции...';
  rstrRememberChoise = 'Запомнить выбор?';
  rstrExportErrors = 'Во время экспорта возникли ошибки: не удалось экспортировать файлов — %d из %d.' + CR +
    'Подробности записаны в файл: %s';
  rstrExportWarnings = 'Копии сохранены: %d из %d. Ошибок сохранения нет.' + CR +
    'Книг с примечаниями: %d.' + CR +
    'Подробности: %s';
  rstrPreparedWarnings = 'Файлы подготовлены: %d из %d. Ошибок подготовки нет.' + CR +
    'Книг с примечаниями: %d.' + CR +
    'Подробности: %s';
  rstrBasicFormatUnsupported = 'Книгу «%s» в формате %s не удалось преобразовать в %s. ' +
    'Выберите сохранение в исходном формате.';

const
  MaxPathLength = 240;

type
  TCancelableExportStream = class(TStream)
  private
    FSource: TStream;
    FIsCanceled: TFunc<Boolean>;
    procedure CheckCanceled;
  public
    constructor Create(Source: TStream; const IsCanceled: TFunc<Boolean>);
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TCancelableExportStream.Create(Source: TStream; const IsCanceled: TFunc<Boolean>);
begin inherited Create; FSource:=Source; FIsCanceled:=IsCanceled; end;

procedure TCancelableExportStream.CheckCanceled;
begin if Assigned(FIsCanceled) and FIsCanceled() then Abort; end;

function TCancelableExportStream.Read(var Buffer; Count: Longint): Longint;
begin CheckCanceled; Result:=FSource.Read(Buffer,Count); end;

function TCancelableExportStream.Write(const Buffer; Count: Longint): Longint;
begin raise EStreamError.Create('Поток исходной книги доступен только для чтения.'); end;

function TCancelableExportStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin CheckCanceled; Result:=FSource.Seek(Offset,Origin); end;

function GetConverterPath(const AppPath: string; Mode: TExportMode): string;
begin
  case Mode of
    emLrf:  Result := AppPath + 'converters\fb2lrf\fb2lrf_c.exe';
    emPDF:  Result := AppPath + 'converters\fb2pdf\fb2pdf.cmd';
    emMobi: Result := AppPath + 'converters\fb2mobi\fb2mobi.exe';
  else
    Result := '';
  end;
end;


constructor TExportToDeviceThread.Create;
var
  FSettings: TMHLSettings;
begin
  inherited Create;
  // Legacy callers keep numbered siblings; Save As supplies its own policy.
  FNameCollision:=bncKeepBoth;
  FSettings := Settings;
  FAppPath := FSettings.AppPath;
  FTempPath := FSettings.TempPath;
  FFolderTemplate := FSettings.FolderTemplate;
  FFileNameTemplate := FSettings.FileNameTemplate;
  FOverwriteFB2Info := FSettings.OverwriteFB2Info;
  FTXTEncoding := FSettings.TXTEncoding;

  FMaxTempPathLength := MaxPathLength - Length(FTempPath);
end;

procedure TExportToDeviceThread.SetBookIdList(const Value: TBookIdList);
begin
  FStandaloneBooks:=nil;
  FBookIdList := Copy(Value);
  FResults := PendingBookExportResults(FBookIdList);
  FProcessedFiles := '';
end;

procedure TExportToDeviceThread.SetStandaloneBooks(const Value: TArray<TBookRecord>);
var IDs: TBookIdList;
begin
  SetLength(IDs,Length(Value));
  for var I:=0 to High(IDs) do
  begin IDs[I]:=Default(TBookIdStruct); IDs[I].BookKey:=CreateBookKey(I+1,0); end;
  SetBookIdList(IDs);
  FStandaloneBooks:=Copy(Value);
  // Local files carry their own metadata. Never rewrite it with an empty
  // catalogue card or derive target subfolders from catalogue preferences.
  FOverwriteFB2Info:=False; FFolderTemplate:=''; FFileNameTemplate:='%t';
end;

function TExportToDeviceThread.GetResults: TBookExportResults;
begin
  // Callers read the snapshot after the modal form has joined its worker.
  Result := Copy(FResults);
end;

function TExportToDeviceThread.ResolveNameCollision(const FileName: string;
  out ReplaceFile: Boolean): Boolean;
var Accepted, ReplaceAnswer, ApplyAll: Boolean;
begin
  Result:=False; ReplaceFile:=False;
  if Canceled or Terminated then Exit;
  case FNameCollision of
    bncReplace: ReplaceFile:=True;
    bncAsk:
      begin
        Accepted:=False; ReplaceAnswer:=False; ApplyAll:=False;
        Synchronize(procedure
          begin
            if Canceled or Terminated then Exit;
            if Assigned(FOnNameCollision) then
              Accepted:=FOnNameCollision(FileName,ReplaceAnswer,ApplyAll)
            else Accepted:=ChooseBookNameCollision(FileName,ReplaceAnswer,ApplyAll);
          end);
        if not Accepted then begin Canceled:=True; Exit; end;
        ReplaceFile:=ReplaceAnswer;
        if ApplyAll then
          if ReplaceFile then FNameCollision:=bncReplace else FNameCollision:=bncKeepBoth;
      end;
  end;
  Result:=not Canceled and not Terminated;
end;

function TExportToDeviceThread.PrepareFile(const BookKey: TBookKey; Expected: PBookIdStruct): Boolean;
var
  Collection: IBookCollection;
  R: TBookRecord;
  FTargetFolder: string;
  FTargetFileName: string;
  FTargetFullFilePath: string;
  FTempFileName, PreparedSource, SourceExtension: string;
  NameExtension: string;
  ProcessSourceImages, External: Boolean;
begin
  Result := False;
  FFileOprecord := Default(TFileOprecord);
  FLastError := '';
  FLastWarnings := '';
  FPartialExportDeclined := False;
  FConvertBasic := False;
  External:=FExternalConverter.ID<>'';
  FNativeZipCopy:=False; FCurrentKeepSource:=FKeepSourceFormat and not External;
  FExportMode:=FRequestedExportMode; FExplicitFormat:=FRequestedExplicitFormat;
  // A retained user card can refer to a book absent from a newer catalogue.
  // Its negative ID is not a catalogue row and must never be guessed/reused.
  if BookKey.BookID <= 0 then
  begin
    FFileOprecord.FileName := 'Недоступная книга';
    FLastError := 'Книга временно отсутствует в обновлённой коллекции. ' +
      'Экспорт станет доступен, если она снова появится.';
    Exit;
  end;
  try
    if Length(FStandaloneBooks)>0 then
    begin
      if (FCurrentBookIndex<0) or (FCurrentBookIndex>=Length(FStandaloneBooks)) then
        raise EInvalidOperation.Create('Неверный индекс открытого файла.');
      R:=FStandaloneBooks[FCurrentBookIndex];
    end
    else
    begin
      Collection := FSystemData.GetCollection(BookKey.DatabaseID);
      Collection.GetBookRecord(BookKey, R, False);
    end;
    FFileOprecord.FileName:=R.Title;
    FFileOprecord.BookTitle:=R.Title;
    FFileOprecord.OriginalSourceFile:=R.GetBookFileName;
    if External and (FProtectedSourceFile<>'') then FFileOprecord.OriginalSourceFile:=FProtectedSourceFile;
    if FFileOprecord.FileName='' then FFileOprecord.FileName:=R.FileName+R.FileExt;
    if (Length(FStandaloneBooks)=0) and Assigned(Expected) and Expected^.HasExpectedIdentity and
      not ReaderBookMatchesExpectedIdentity(Expected^.ExpectedLibID, Expected^.ExpectedPhysicalIdentity,
        R, VarToStr(Collection.GetProperty(PROP_SOURCE_LIBRARY))) then
    begin
      FFileOprecord.FileName := 'Книга из группы';
      FLastError := 'Книга из группы больше не совпадает с каталогом. ' +
        'Её запись и заметки сохранены; экспорт пропущен.';
      Exit;
    end;
    PreparedSource:=''; SourceExtension:=LowerCase(R.FileExt);
    if External then
    begin
      FBookFormat:=R.GetBookFormat;
      if FBookFormat in [bfFb2Archive,bfRawArchive] then
      begin
        FFileOprecord.Stream:=OpenArchivedBookSaveSource(R,SourceExtension,
          function: Boolean begin Result:=Canceled or Terminated; end);
        if IsReaderContainer('book'+SourceExtension) then FreeAndNil(FFileOprecord.Stream);
      end;
      if not Assigned(FFileOprecord.Stream) and
        ((FBookFormat in [bfFb2Archive,bfRawArchive,bfFbd]) or IsReaderContainer(R.GetBookFileName)) then
      begin
        PreparedSource:=PrepareConversionSource(R,
          procedure(Stage: string) begin SetComment(Stage); end,'',True,True,
          function: Boolean begin Result:=Canceled or Terminated; end);
        if PreparedSource='' then Abort;
        SourceExtension:=LowerCase(ExtractFileExt(PreparedSource));
      end
      else if not Assigned(FFileOprecord.Stream) then
      begin
        PreparedSource:=R.GetBookFileName;
        SourceExtension:=BookSaveFileExtension(PreparedSource,SourceExtension);
      end;
      // These signatures identify a family. External tools can choose the
      // input plugin by extension, so retain the known member of that family.
      var Declared:=LowerCase(R.FileExt);
      if (Declared<>'') and ((SourceExtension='.txt') or
        ((SourceExtension='.mobi') and (IndexText(Declared,['.azw','.azw3','.azw4','.prc'])>=0)) or
        ((SourceExtension='.djvu') and (IndexText(Declared,['.djv','.dju','.djm','.djvm'])>=0)) or
        ((SourceExtension='.html') and (IndexText(Declared,['.htm','.xhtml','.shtml'])>=0)) or
        ((SourceExtension='.mht') and (Declared='.mhtml')) or
        ((SourceExtension='.xps') and (Declared='.oxps'))) then
        SourceExtension:=Declared;
    end
    else
    begin
    if (R.GetBookFormat in [bfFb2Archive,bfRawArchive]) and
      (FKeepFB2EPUB or BookSaveKeepsSource(SourceExtension,FExportMode,FKeepSourceFormat,FKeepFB2EPUB)) then
      FFileOprecord.Stream:=OpenArchivedBookSaveSource(R,SourceExtension)
    else if not (R.GetBookFormat in [bfFb2Archive,bfRawArchive,bfFbd]) then
      SourceExtension:=BookSaveFileExtension(R.GetBookFileName,R.FileExt);
    FCurrentKeepSource:=BookSaveKeepsSource(SourceExtension,FExportMode,FKeepSourceFormat,FKeepFB2EPUB);
    if FCurrentKeepSource then FExplicitFormat:=False;
    ProcessSourceImages:=FCurrentKeepSource and
      ((FImageQuality<>'original') or FGrayscale) and ((SourceExtension='.fb2') or (SourceExtension='.epub'));
    if (FExplicitFormat or ProcessSourceImages or
      (not FCurrentKeepSource and (FExportMode in ([emMobi,emAZW3]+BOOK_SAVE_ADVANCED_MODES)))) and not FExtractOnly then
    begin
      var TargetExtension:=BookSaveTargetExtension(SourceExtension,FExportMode,False,False);
      if FCurrentKeepSource then TargetExtension:='';
      PreparedSource:=PrepareConversionSource(R,
        procedure(Stage: string) begin if Canceled or Terminated then Abort; SetComment(Stage); end,TargetExtension,
        (FExportMode<>emTxt) and not (FShowImageQualityChoice and SameText(FImageQuality,'none')));
      if PreparedSource='' then Abort;
      SourceExtension:=LowerCase(ExtractFileExt(PreparedSource));
      // Re-evaluate after exact archive extraction: a catalogue extension may
      // be wrong. A previous book's effective format never affects this one.
      FCurrentKeepSource:=BookSaveKeepsSource(SourceExtension,FExportMode,FKeepSourceFormat,FKeepFB2EPUB);
      FExplicitFormat:=FRequestedExplicitFormat and not FCurrentKeepSource;
      ProcessSourceImages:=FCurrentKeepSource and
        ((FImageQuality<>'original') or FGrayscale) and ((SourceExtension='.fb2') or (SourceExtension='.epub'));
      if FCurrentKeepSource then
      begin
        if SourceExtension='.epub' then
        begin
          FExportMode:=emEpub;
        end
        else if SourceExtension='.fb2' then
        begin
          if FExportMode in [emFB2Zip,emEpubZip] then FExportMode:=emFB2Zip else FExportMode:=emFB2;
        end
        else if not ProcessSourceImages then
        begin
          // Keep arbitrary source formats byte-for-byte. Image adaptation is
          // available for FB2/EPUB, not a reason to convert another format.
          ProcessSourceImages:=False;
        end
        else if SourceExtension<>'.fb2' then
          raise Exception.Create('Изменение изображений с сохранением формата '+UpperCase(SourceExtension)+
            ' пока недоступно. Выберите «Как есть» для отправки как есть или явно выберите FB2/EPUB.');
      end;
      // FB2/EPUB processing resolves its complete known dependencies after
      // its unchanged-copy fast path. Do not stop on one decoder here.
      if not (FExportMode in ([emFB2,emFB2Zip,emEpub,emEpubZip,emTxt,emMobi,emAZW3]+BOOK_SAVE_ADVANCED_MODES)) then
      begin
        var Required:=RequiredReaderComponent(FAppPath,SourceExtension);
        if Required<>'' then raise EMHLComponentRequired.Create(Required,
          'Для преобразования книги из '+UpperCase(SourceExtension.TrimLeft(['.']))+
          ' сначала нужен модуль чтения. '+ComponentPurpose(Required));
      end;
    end;
    if FCurrentKeepSource and not ProcessSourceImages then
      FExportMode:=emFB2; // The unchanged-copy branch does not convert.
    if not FCurrentKeepSource or ProcessSourceImages then
      FreeAndNil(FFileOprecord.Stream);
    FNativeZipCopy:=FCurrentKeepSource and not ProcessSourceImages and
      BookSaveZipsTarget(SourceExtension,FRequestedExportMode,FZipEachBook);
    if FCurrentKeepSource and ((FImageQuality<>'original') or FGrayscale) and not ProcessSourceImages then
      FLastWarnings:='Для '+UpperCase(SourceExtension.TrimLeft(['.']))+
        ' сохранён исходный файл; настройка изображений применяется только к FB2 и EPUB.';
    FBookFormat := R.GetBookFormat;
    FFileOprecord.FileName := R.FileName + R.FileExt;
    FFileOprecord.SourceExtension := SourceExtension;
    FFileOprecord.BookTitle:=R.Title; FFileOprecord.BookAuthor:=TAuthorsHelper.GetList(R.Authors);
    FFileOprecord.BookLanguage:=R.Lang;
    if FFillCatalogueMetadata then
    begin
      var Choice:=Default(TBookSaveChoice);
      Choice.Mode:=FExportMode; Choice.KeepOriginal:=FCurrentKeepSource;
      if BookSaveCanFillCatalogueMetadata(SourceExtension,Choice) then
        FFileOprecord.CatalogueData:=BookSaveCatalogueData(R,Collection);
    end;
    FFileOprecord.FileTitle:=ExtractFileName(R.FileName.Replace('/','\'));
    if FSourceFileTitle<>'' then FFileOprecord.FileTitle:=FSourceFileTitle;
    FConvertBasic := not FExtractOnly and
      (FExplicitFormat or ProcessSourceImages or
        (not FCurrentKeepSource and (FExportMode in ([emMobi,emAZW3]+BOOK_SAVE_ADVANCED_MODES))) or
        (not FCurrentKeepSource and ((FExportMode = emEpub) and
        IsBasicConversionSource(SourceExtension) and
        (Pos('|'+SourceExtension.TrimLeft(['.'])+'|','|pdf|djvu|djv|dju|djm|djvm|')=0))));
    if FConvertBasic and FZipEachBook and (FExportMode=emFB2) then FExportMode:=emFB2Zip;
    if FExplicitFormat and not FExtractOnly and not FConvertBasic then
    begin
      var FormatName := 'FB2';
      if FExportMode = emEpub then FormatName := 'EPUB';
      FLastError := Format(rstrBasicFormatUnsupported,
        [R.Title, UpperCase(SourceExtension.TrimLeft(['.'])), FormatName]);
      Exit;
    end;
    end;

    if External then
    begin
      FFileOprecord.SourceExtension:=SourceExtension;
      FFileOprecord.FileTitle:=R.Title;
      if FFileOprecord.FileTitle='' then FFileOprecord.FileTitle:=R.FileName;
    end;

    FTargetFolder := '';
    if not FExtractOnly Then
    begin

      if FTemplater.SetTemplate(FFolderTemplate, TpPath) = ErFine then
        FTargetFolder := BookSaveRelativeFolder(FTemplater.ParseString(R, TpPath))
      else
      begin
        raise Exception.Create('Исправьте маску подпапок или снимите «Создавать подпапки по маске».');
      end;

      if FTargetFolder <> '' then
        FTargetFolder := IncludeTrailingPathDelimiter(Trim(FTargetFolder));

      if not FUseMTP and not ForceDirectories(BookOutputPath(TPath.Combine(DeviceDir,FTargetFolder))) then
        raise EInOutError.Create('Не удалось создать папку сохранения: '+TPath.Combine(DeviceDir,FTargetFolder)+sLineBreak+
          rstrSaveFolderHint);
    end;

    FFileOprecord.TargetFolder := FTargetFolder;

    if FTemplater.SetTemplate(FFileNameTemplate, TpFile) = ErFine then
      FTargetFileName := FTemplater.ParseString(R, TpFile)
    else
    begin
      raise Exception.Create('Проверьте параметры и скобки в маске имени. Например, %t подставляет название книги.');
    end;

    NameExtension:=R.FileExt;
    if External then NameExtension:=FExternalConverter.OutputExtension;
    if FCurrentKeepSource and (SourceExtension<>'') then NameExtension:=SourceExtension;
    if FConvertBasic and (FExportMode in BOOK_SAVE_ADVANCED_MODES) then
      NameExtension:=BookSaveTargetExtension(SourceExtension,FExportMode,False,False);
    var EffectiveExtension:=ExtractFileName(ActualOutputFile('book'+NameExtension)).Substring(4);
    FTargetFileName:=BookOutputName(Trim(FTargetFileName),EffectiveExtension,R.BookKey.BookID);
    FTargetFullFilePath:=TPath.Combine(FDeviceDir,TPath.Combine(FTargetFolder,FTargetFileName+NameExtension));

    if not FUseMTP then
    begin
      var ActualOutputPath: string;
      ActualOutputPath := ActualOutputFile(FTargetFullFilePath);

      FOverwriteExisting:=False;
      if BookOutputExists(ActualOutputPath) then
      begin
        if not ResolveNameCollision(ActualOutputPath,FOverwriteExisting) then Exit;
        if FOverwriteExisting and SameBookOutputFile(ActualOutputPath,FFileOprecord.OriginalSourceFile) then
          raise Exception.Create('Папка и имя результата совпадают с исходной книгой. Выберите другую папку или маску имени.');
        if not FOverwriteExisting then
        begin
        var Ext := ExtractFileExt(FTargetFullFilePath);
        if External or (FConvertBasic and (FExportMode in BOOK_SAVE_ADVANCED_MODES)) then Ext:=NameExtension;
        var BaseName := Copy(FTargetFullFilePath,1,Length(FTargetFullFilePath)-Length(Ext));
        var Counter := 1;
        repeat
          FTargetFullFilePath := Format('%s (%d)%s', [BaseName, Counter, Ext]);
          ActualOutputPath := ActualOutputFile(FTargetFullFilePath);
          Inc(Counter);
        until not BookOutputExists(ActualOutputPath);
        end;
      end;
    end;

    FFileOprecord.SourceFile := R.GetBookFileName;
    if PreparedSource<>'' then FFileOprecord.SourceFile:=PreparedSource;
    FFileOprecord.FileName := FTargetFileName + NameExtension;

    // For MTP: write to temp, then shell-copy to device
    if FUseMTP then
    begin
      if External or FConvertBasic or FCurrentKeepSource then
      begin
        FFileOprecord.ConversionTempFolder := TPath.Combine(FTempPath,
          'homelibre-export-' + TGUID.NewGuid.ToString);
        ForceDirectories(FFileOprecord.ConversionTempFolder);
        FFileOprecord.TargetFile := TPath.Combine(
          FFileOprecord.ConversionTempFolder, FFileOprecord.FileName);
      end
      else
        FFileOprecord.TargetFile := TPath.Combine(FTempPath, FFileOprecord.FileName);
    end
    else
      FFileOprecord.TargetFile := FTargetFullFilePath;

    if External or FConvertBasic or (FBookFormat in [bfFb2, bfFb2Archive, bfRawArchive, bfFbd]) then
    begin
      if not FileExists(FFileOprecord.SourceFile) then
      begin
        FLastError:=Format(rstrSaveSourceMissing,[FFileOprecord.SourceFile]);
        Exit;
      end;

      if Length(FTargetFileName) < FMaxTempPathLength then
        FTempFileName := Format('%s%s', [FTargetFileName, R.FileExt])
      else
        FTempFileName := Format('%s%s',[Copy(FTargetFileName, 1, FMaxTempPathLength), R.FileExt]);

      FFileOprecord.TempFile := TPath.Combine(FTempPath, FTempFileName);

      if PreparedSource<>'' then
      begin
        FreeAndNil(FFileOprecord.Stream);
        FFileOprecord.Stream:=OpenCachedBookFile(PreparedSource);
      end
      else if not Assigned(FFileOprecord.Stream) then
        FFileOprecord.Stream := R.GetBookStream(FCurrentKeepSource and not ProcessSourceImages);
      if not Assigned(FFileOprecord.Stream) then
        raise Exception.Create('Не удалось извлечь исходную книгу. Проверьте, открывается ли архив и есть ли в нём нужный файл.');

      if not External and (PreparedSource='') and (FBookFormat in [bfFb2, bfFb2Archive]) and FOverwriteFB2Info and not FCurrentKeepSource then
      begin
        // A loose FB2 is opened read-only. Rewrite an export copy, never the source.
        if not (FFileOprecord.Stream is TMemoryStream) then
        begin
          var Writable := TMemoryStream.Create;
          try
            Writable.CopyFrom(FFileOprecord.Stream, 0);
            Writable.Position := 0;
          except
            Writable.Free;
            raise;
          end;
          FFileOprecord.Stream.Free;
          FFileOprecord.Stream := Writable;
        end;
        WriteFb2InfoToStream(R, FFileOprecord.Stream, @TemplateContext);
      end;

    end;

    if FExtractOnly and not Assigned(FFileOprecord.Stream) then
    begin
      if not FileExists(FFileOprecord.SourceFile) then
      begin
        FLastError := Format(rstrSaveSourceMissing, [FFileOprecord.SourceFile]);
        Exit;
      end;
      // Raw files are handed to scripts by path. Existence alone does not
      // prove that this batch can read them (for example, an exclusive lock).
      var ReadProbe := TFileStream.Create(FFileOprecord.SourceFile, fmOpenRead or fmShareDenyNone);
      ReadProbe.Free;
    end;
    Result := True;
  except
    on E: EMHLComponentRequired do begin Canceled:=True; FRequiredComponent:=E.ComponentID; FRequiredComponents:=Copy(E.ComponentIDs); FLastError:=E.Message; end;
    on E: EAbort do begin Canceled:=True; FLastError:=E.Message; end;
    on E: Exception do
      FLastError := BookSaveErrorMessage(E);
  end;
end;

procedure TExportToDeviceThread.ExportToZip;
var
  archiver: TMHLZip;
  ZipFile: string;
  Creating: Boolean;
begin
  Creating := False;
  archiver := nil;
  ZipFile := '';
  try
  try
    ZipFile := FFileOprecord.TargetFile + ZIP_EXTENSION;
    if FileExists(ZipFile) then
    begin
      var BaseName := ChangeFileExt(FFileOprecord.TargetFile, '');
      var Ext := ExtractFileExt(FFileOprecord.TargetFile);
      var Counter := 1;
      repeat
        ZipFile := Format('%s (%d)%s', [BaseName, Counter, Ext]) + ZIP_EXTENSION;
        Inc(Counter);
      until not FileExists(ZipFile);
    end;
    Creating := True;
    archiver := TMHLZip.Create(ZipFile, False);
    FFileOprecord.Stream.Seek(0, soFromBeginning);
    archiver.AddFromStream(FFileOprecord.FileName, FFileOprecord.Stream);
  finally
    FreeAndNil(archiver);
  end;
  except
    // Only this newly selected output belongs to this attempt.
    if Creating then SysUtils.DeleteFile(ZipFile);
    raise;
  end;
  FFileOprecord.CreatedOutputFile := ZipFile;
end;

procedure TExportToDeviceThread.SetDeviceDir(const Value: string);
begin
  FDeviceDir := Value;
end;

function StreamToFile(const AFileName: string; AStream: TStream): boolean;
var
  FileStream: TFileStream;
begin
  FileStream := TFileStream.Create(AFileName, fmCreate);
  try
    AStream.Seek(0, soFromBeginning);
    FileStream.CopyFrom(AStream, AStream.Size);
    Result := True;
  finally
    FileStream.Free;
  end;
end;

function TExportToDeviceThread.CallExternalConverter: boolean;
var
  OutputPath: string;
  ConverterExe: string;
  TempFileCreated: Boolean;
begin
  Result := False;
  TempFileCreated := False;
  OutputPath := '';
  FConverterExitCode := 0;
  try
    if FFileOprecord.Stream <> nil then
    begin
      StreamToFile(FFileOprecord.TempFile, FFileOprecord.Stream);
      FFileOprecord.SourceFile := FFileOprecord.TempFile;
      TempFileCreated := True;
    end;

    case FExportMode of
      emLrf:  OutputPath := ChangeFileExt(FFileOprecord.TargetFile, '.lrf');
      emPDF:  OutputPath := ChangeFileExt(FFileOprecord.TargetFile, '.pdf');
      emMobi: OutputPath := ChangeFileExt(FFileOprecord.TargetFile, '.mobi');
    else
      OutputPath := FFileOprecord.TargetFile;
    end;

    // Remove any stale output from a previous run so we don't mistake it for
    // fresh converter output if the exe silently fails (#65).
    if FileExists(OutputPath) then
      DeleteFile(OutputPath);

    case FExportMode of
      emLrf:
        Result := fb2Lrf(FFileOprecord.SourceFile, FFileOprecord.TargetFile);

      emPDF:
        Result := fb2PDF(FFileOprecord.SourceFile, FFileOprecord.TargetFile);

      emMobi:
        Result := fb2Mobi(FFileOprecord.SourceFile, FFileOprecord.TargetFile);
    end;

    ConverterExe := GetConverterPath(FAppPath, FExportMode);
    if not Result then
    begin
      if FConverterExitCode <> 0 then
        FLastError := Format('Converter "%s" failed with exit code %d: %s',
          [ConverterExe, FConverterExitCode, OutputPath])
      else
        FLastError := Format('Converter "%s" could not be started: %s',
          [ConverterExe, OutputPath]);
    end
    // A process may exit successfully without producing output (for example,
    // with a locked target or invalid CLI arguments). Verify the artifact too.
    else if not FileExists(OutputPath) then
    begin
      Result := False;
      FLastError := Format('Converter "%s" exited OK but produced no output: %s',
        [ConverterExe, OutputPath]);

      // fb2pdf.cmd - оболочка над Java; без установленной JRE она сразу выходит с кодом 1
    end;
    if (not Result) and (FExportMode = emPDF) then
      FLastError := FLastError + ' (fb2pdf requires an installed Java runtime)';
  except
    on E: Exception do
      FLastError := Format('CallExternalConverter exception: %s', [E.Message]);
  end;

  if not Result and (OutputPath <> '') then SysUtils.DeleteFile(OutputPath);

  // Промежуточный файл нужен только конвертеру - не оставляем его в $tmp (#59)
  if TempFileCreated and FileExists(FFileOprecord.TempFile) then
    DeleteFile(FFileOprecord.TempFile);
end;

function TExportToDeviceThread.ActualOutputFile(const FileName: string): string;
begin
  if (FileName = FFileOprecord.TargetFile) and
    (FFileOprecord.CreatedOutputFile <> '') then
    Exit(FFileOprecord.CreatedOutputFile);
  Result := FileName;
  if FExternalConverter.ID<>'' then Exit;
  if FNativeZipCopy then Exit(FileName+ZIP_EXTENSION);
  if FConvertBasic then
  begin
    // PrepareFile has already attached the full suffix of the selected writer.
    if FExportMode in BOOK_SAVE_ADVANCED_MODES then Exit;
    case FExportMode of
      emEpub: Result:=ChangeFileExt(FileName,'.epub');
      emFB2: Result:=ChangeFileExt(FileName,'.fb2');
      emFB2Zip: Result:=ChangeFileExt(FileName,'.fb2.zip');
      emEpubZip: Result:=ChangeFileExt(FileName,'.epub.zip');
      emTxt: Result:=ChangeFileExt(FileName,'.txt');
      emLrf: Result:=ChangeFileExt(FileName,'.lrf');
      emPDF: Result:=ChangeFileExt(FileName,'.pdf');
      emMobi: Result:=ChangeFileExt(FileName,'.mobi');
      emAZW3: Result:=ChangeFileExt(FileName,'.azw3');
    end;
    Exit;
  end;

  // Raw books use the original-copy branch. Its extension must also be used
  // for collision checks; reserving a hypothetical converted name is unsafe.
  if not (FBookFormat in [bfFb2, bfFb2Archive]) then Exit;
  case FExportMode of
    emFB2Zip: Result := FileName + ZIP_EXTENSION;
    emLrf: Result := ChangeFileExt(FileName, '.lrf');
    emPDF: Result := ChangeFileExt(FileName, '.pdf');
    emMobi: Result := ChangeFileExt(FileName, '.mobi');
    emAZW3: Result := ChangeFileExt(FileName, '.azw3');
    emTxt: Result := ChangeFileExt(FileName, '.txt');
  end;
end;

function TExportToDeviceThread.ConvertBasicFile: Boolean;
var
  Warnings: TStringList;
  Quality, ConversionTarget, OriginalTemp: string;
  OriginalStream: TStream;
  OriginalSource, Title, Author, Language: string;
begin
  Result := False;
  Quality:='original';
  if FShowImageQualityChoice then
  begin
    Quality:=FImageQuality; if Quality='' then Quality:='ask';
  end;
  if FExportMode=emTxt then
  begin
    // FB2 text extraction is built in. Other formats prepare a text-only FB2,
    // so TXT never downloads image codecs just to discard the illustrations.
    if SameText(FFileOprecord.SourceExtension,'.fb2') then Quality:='original'
    else Quality:='none';
  end;
  ConversionTarget:=ActualOutputFile(FFileOprecord.TargetFile);
  if not (FExportMode in ([emFB2,emEpub,emMobi,emAZW3]+BOOK_SAVE_ADVANCED_MODES)) then
  begin
    if FFileOprecord.ConversionTempFolder='' then
    begin
      FFileOprecord.ConversionTempFolder:=TPath.Combine(FTempPath,'homelibre-export-'+TGUID.NewGuid.ToString);
      ForceDirectories(FFileOprecord.ConversionTempFolder);
    end;
    if FExportMode=emEpubZip then
      ConversionTarget:=TPath.Combine(FFileOprecord.ConversionTempFolder,'prepared.epub')
    else ConversionTarget:=TPath.Combine(FFileOprecord.ConversionTempFolder,'prepared.fb2');
  end;
  Warnings := TStringList.Create;
  try
    try
      var Choice:=Default(TBookSaveChoice);
      Choice.Mode:=FExportMode; Choice.KeepOriginal:=FCurrentKeepSource;
      Title:=FFileOprecord.FileTitle;
      var FillMetadata:=FFillCatalogueMetadata and BookSaveCanFillCatalogueMetadata(FFileOprecord.SourceExtension,Choice);
      if FillMetadata then
      begin
        if FFileOprecord.BookTitle<>'' then Title:=FFileOprecord.BookTitle;
        Author:=FFileOprecord.BookAuthor;
        Language:=FFileOprecord.BookLanguage;
      end;
      ConvertBasicBook(FAppPath, FTempPath, FFileOprecord.SourceFile,
        FFileOprecord.SourceExtension, ConversionTarget,
        FFileOprecord.Stream, Warnings,
        function: Boolean begin Result := Canceled or Terminated; end,
        Title,Author,Language,False,
        procedure(Percent, Completed, Total: Integer; const Stage: string)
        var DisplayPercent: Integer; StageComment: string; Measured: Boolean;
        begin
          Measured:=(Total>0) and ((Stage='pages') or (Stage='rendering') or
            (Stage='image-estimates') or (Stage='scan-estimates') or
            (Stage='optimizing-images') or (Stage='scan-images'));
          if Measured then SetProgressHint(pbstNormal) else SetProgressHint(pbstMarquee);
          DisplayPercent:=Percent; if DisplayPercent>99 then DisplayPercent:=99;
          if not Measured then DisplayPercent:=0;
          if Length(FBookIdList)>0 then
            SetProgress((FCurrentBookIndex*100+DisplayPercent) div Length(FBookIdList));
          if Stage='pages' then
            StageComment:=Format('Страницы: %d/%d (%d%%)',[Completed,Total,Percent])
          else if Stage='rendering' then StageComment:=Format('Подготовка страниц: %d/%d…',[Completed,Total])
          else if (Stage='image-estimates') or (Stage='scan-estimates') then StageComment:='Оценка размера книги для выбора изображений…'
          else if (Stage='optimizing-images') or (Stage='scan-images') then StageComment:='Сжатие изображений для экспорта…'
          else if Stage='finalizing' then StageComment:='Сборка книги…'
          else if Stage='writing-epub' then StageComment:='Запись EPUB…'
          else if Stage='checking-epub' then StageComment:='Проверка EPUB…'
          else if Stage='preparing-scan-fb2' then StageComment:='Подготовка страниц для FB2…'
          else if (Stage='writing-fb2') or (Stage='writing-fb2-sections') then StageComment:='Запись FB2…'
          else if Stage='checking-fb2-sections' then StageComment:='Проверка FB2…'
          else if Stage='gif-preparation' then StageComment:='Подготовка статичных изображений GIF…'
          else if Stage='preparing-docx' then
          begin
            if Total>0 then StageComment:=Format('Чтение текста и иллюстраций Word · %d%% разметки',[Completed*100 div Total])
            else StageComment:='Чтение текста и иллюстраций Word…';
          end
          else if Stage='preparing-rtf' then StageComment:='Чтение текста и иллюстраций RTF…'
          else if Stage='preparing-office-images' then StageComment:='Подготовка иллюстраций…'
          else if Stage='preparing-djvu-batch' then StageComment:='Подготовка страниц DjVu…'
          else if Stage='preparing-docx-notes' then StageComment:='Чтение примечаний Word…'
          else if Stage='preparing-fb2' then StageComment:='Чтение разделов и иллюстраций FB2…'
          else if Stage='preparing-epub' then StageComment:='Чтение разделов и иллюстраций EPUB…'
          else if Stage='preparing-chm' then StageComment:='Чтение разделов и иллюстраций CHM…'
          else if Stage='kindle-writing' then StageComment:='Запись книги для Kindle…'
          else if Stage='advanced-writing' then StageComment:='Запись книги в выбранном формате…'
          else if Stage='complete' then StageComment:='Сохранение готовой книги…'
          else StageComment:='Подготовка к конвертации…';
          SetComment(Format('Книга %d/%d · %s',[FCurrentBookIndex+1,Length(FBookIdList),StageComment]));
        end,Quality,
        function(const Options: TBookImageQualityOptions): string
        var Selected: string; ApplyToAll: Boolean;
        begin
          Selected:='';
          Synchronize(procedure
            begin
              if Canceled or Terminated then Exit;
              Selected:=ChooseExportImageQuality(FFileOprecord.BookTitle,Options,Length(FBookIdList)>1,ApplyToAll);
              if ApplyToAll then FImageQuality:=Selected;
            end);
          Result:=Selected;
        end,FOverwriteExisting,FFileOprecord.OriginalSourceFile,
        (FExportMode=emFB2Zip) or (FZipEachBook and SameText(ExtractFileExt(ConversionTarget),'.fb2')),
        BookSaveAdvancedProfile(FExportMode),FExportMode=emTxt,FGrayscale and (FExportMode<>emTxt),
        False,
        function(Damage: string): Boolean
        var Confirmed: Boolean;
        begin
          Confirmed:=False;
          Synchronize(procedure
            begin
              if not (Canceled or Terminated) then
                Confirmed:=ConfirmDamagedBookExport(FFileOprecord.BookTitle,Damage);
            end);
          Result:=Confirmed;
        end,False,FillMetadata,FFileOprecord.CatalogueData,FStopOnDamage);
      FLastWarnings := Warnings.Text;
      Result := True;
      if not (FExportMode in ([emFB2,emEpub,emMobi,emAZW3]+BOOK_SAVE_ADVANCED_MODES)) then
      begin
        if Canceled or Terminated then Abort;
        OriginalStream:=FFileOprecord.Stream; OriginalSource:=FFileOprecord.SourceFile;
        OriginalTemp:=FFileOprecord.TempFile;
        FFileOprecord.TempFile:=TPath.Combine(FFileOprecord.ConversionTempFolder,'legacy-input.fb2');
        FFileOprecord.Stream:=TFileStream.Create(ConversionTarget,fmOpenRead or fmShareDenyWrite);
        FFileOprecord.SourceFile:=ConversionTarget;
        try
          if FExportMode in [emFB2Zip,emEpubZip] then
          begin
            var OutputPath:=ActualOutputFile(FFileOprecord.TargetFile);
            var ArchivePath:=CreateBookOutputStage(OutputPath);
            try
              var Archive:=TMHLZip.Create(ArchivePath,False);
              try
                var MemberExtension:='.fb2'; if FExportMode=emEpubZip then MemberExtension:='.epub';
                Archive.AddFromStream(ChangeFileExt(ExtractFileName(FFileOprecord.TargetFile),MemberExtension),FFileOprecord.Stream);
              finally Archive.Free; end;
              PublishBookOutput(ArchivePath,OutputPath,FOverwriteExisting,FFileOprecord.OriginalSourceFile);
            finally DeleteBookOutputStage(ArchivePath); end;
          end
          else if FExportMode=emTxt then
          begin
            var TextFile:=TPath.Combine(FFileOprecord.ConversionTempFolder,'prepared.txt');
            unit_globals.ConvertToTxt(TextFile,FTXTEncoding,FFileOprecord.Stream);
            FreeAndNil(FFileOprecord.Stream);
            FFileOprecord.Stream:=TFileStream.Create(TextFile,fmOpenRead or fmShareDenyWrite);
            // Use the same cancellable, atomic collision handling as copying
            // other formats; the low-level TXT writer never replaces a file.
            Result:=SaveUnchangedFile;
          end
          else Result:=CallExternalConverter;
        finally
          FFileOprecord.Stream.Free; FFileOprecord.Stream:=OriginalStream;
          FFileOprecord.SourceFile:=OriginalSource; FFileOprecord.TempFile:=OriginalTemp;
        end;
      end;
      if Result and not BookOutputExists(ActualOutputFile(FFileOprecord.TargetFile)) then
        raise EInOutError.Create('Конвертер не создал итоговый файл книги.');
    except
      on E: EMHLComponentRequired do
      begin
        Result:=False; Canceled:=True; FRequiredComponent:=E.ComponentID; FRequiredComponents:=Copy(E.ComponentIDs);
        FLastError:=E.Message;
      end;
      on E: EBookPartialExportDeclined do
      begin
        Result:=False;
        FPartialExportDeclined:=True;
        FLastWarnings:=E.Message;
      end;
      on E: EAbort do
      begin
        Result:=False;
        Canceled := True;
        FLastError := E.Message;
      end;
      on E: Exception do
      begin
        Result:=False;
        LogDiagnosticError('book-export',E,FFileOprecord.SourceExtension);
        FLastError := BookSaveErrorMessage(E);
      end;
    end;
  finally
    Warnings.Free;
  end;
end;

procedure TExportToDeviceThread.RemoveConversionTempFolder;
var
  Root, Folder: string;
begin
  if FFileOprecord.ConversionTempFolder = '' then Exit;
  try
    Root := IncludeTrailingPathDelimiter(TPath.GetFullPath(FTempPath));
    Folder := TPath.GetFullPath(FFileOprecord.ConversionTempFolder);
    if Folder.StartsWith(Root, True) and
      ExtractFileName(Folder).StartsWith('homelibre-export-') and
      DirectoryExists(Folder) and
      ((GetFileAttributes(PChar(Folder)) and FILE_ATTRIBUTE_REPARSE_POINT) = 0) then
    begin
      if FExternalConverter.ID<>'' then RemoveExternalBookWorkspace(Folder)
      else TDirectory.Delete(Folder, True);
    end;
  except
    // A failed cleanup must not turn a successfully written book into an error.
  end;
  FFileOprecord.ConversionTempFolder := '';
end;

function TExportToDeviceThread.SaveUnchangedFile: Boolean;
var Input, Reader: TStream; Owned: Boolean; SavedPosition: Int64;
  Output: TFileStream; Archive: TMHLZip; Published, Partial: string;
  Buffer: TBytes; Count: Integer;
begin
  Result:=False; Input:=nil; Reader:=nil; Owned:=False; Partial:='';
  try
    try
      Input:=FFileOprecord.Stream;
      if not Assigned(Input) then
      begin
        Input:=TFileStream.Create(FFileOprecord.SourceFile,fmOpenRead or fmShareDenyWrite);
        Owned:=True;
      end;
      SavedPosition:=Input.Position;
      try
        if FCurrentKeepSource and BookCopyNeedsRecovery(FFileOprecord.SourceExtension,Input,
          function: Boolean begin Result:=Canceled or Terminated; end) then
        begin
          if FStopOnDamage then
            raise EReadError.Create('Исходная книга повреждена. Включите восстановление в окне сохранения.');
          var OriginalStream:=FFileOprecord.Stream;
          var OriginalMode:=FExportMode;
          FFileOprecord.Stream:=Input;
          if FFileOprecord.SourceExtension='.fb2' then
          begin
            if FNativeZipCopy then FExportMode:=emFB2Zip else FExportMode:=emFB2;
          end
          else if FNativeZipCopy then FExportMode:=emEpubZip else FExportMode:=emEpub;
          try Exit(ConvertBasicFile);
          finally FFileOprecord.Stream:=OriginalStream; FExportMode:=OriginalMode; end;
        end;
        Input.Position:=0;
        Reader:=TCancelableExportStream.Create(Input,
          function: Boolean begin Result:=Canceled or Terminated; end);
        Published:=ActualOutputFile(FFileOprecord.TargetFile);
        Partial:=CreateBookOutputStage(Published);
        if FNativeZipCopy then
        begin
          Archive:=TMHLZip.Create(Partial,False);
          try Archive.AddFromStream(ExtractFileName(FFileOprecord.TargetFile),Reader);
          finally Archive.Free; end;
        end
        else
        begin
          Output:=TFileStream.Create(Partial,fmCreate);
          try
            SetLength(Buffer,256*1024);
            repeat
              Count:=Reader.Read(Buffer[0],Length(Buffer));
              if Count=0 then Break;
              Output.WriteBuffer(Buffer[0],Count);
            until False;
            if not FlushFileBuffers(Output.Handle) then RaiseLastOSError;
          finally Output.Free; end;
        end;
        if Canceled or Terminated then Abort;
        // Atomic publication never replaces an existing user's file, even if
        // another process creates it after our collision check.
        PublishBookOutput(Partial,Published,FOverwriteExisting,FFileOprecord.OriginalSourceFile);
        Partial:=''; Result:=True;
      finally Reader.Free; Reader:=nil; Input.Position:=SavedPosition; end;
    except
      on E: EAbort do begin Canceled:=True; FLastError:='Сохранение отменено.'; end;
      on E: Exception do FLastError:='Не удалось сохранить исходную книгу: '+BookSaveErrorMessage(E);
    end;
  finally
    if Owned then Input.Free;
    DeleteBookOutputStage(Partial);
  end;
end;

function TExportToDeviceThread.ExportToFB2: boolean;
begin
  if FFileOprecord.Stream <> nil then
    Result := StreamToFile(FFileOprecord.TargetFile, FFileOprecord.Stream)
  else
   Result := unit_globals.CopyFile(FFileOprecord.SourceFile, FFileOprecord.TargetFile);
end;

function TExportToDeviceThread.ProcessFileFromStream: boolean;
begin
  Result := False;
  try

    case FExportMode of
         emFB2: if not ExportToFB2 then Exit;

      emFB2Zip: ExportToZip;

         emTxt: unit_globals.ConvertToTxt(FFileOprecord.TargetFile, FTXTEncoding, FFileOprecord.Stream);
    end;
    Result := True;
  except
    on E: Exception do
      FLastError := BookSaveErrorMessage(E);
  end;
end;

// Папки по шаблону создаются еще до конвертации, так что после неудачного
// при экспорте на устройства остаются пустые каталоги (#59). Убираем их,
// поднимаясь до DeviceDir; RemoveDir не трогает непустые папки, поэтому
// каталоги с уже записанными книгами уцелят.
procedure TExportToDeviceThread.RemoveEmptyTargetFolders;
var
  Root: string;
  Current: string;
begin
  if FUseMTP or FExtractOnly or (FFileOprecord.TargetFolder = '') then
    Exit;

  try
    Root := ExcludeTrailingPathDelimiter(FDeviceDir);
    Current := ExcludeTrailingPathDelimiter(TPath.Combine(FDeviceDir, FFileOprecord.TargetFolder));

    while (Length(Current) > Length(Root)) and
          SameText(Copy(Current, 1, Length(Root)), Root) and
          DirectoryExists(Current) do
    begin
      if not RemoveDir(Current) then
        Break;
      Current := ExcludeTrailingPathDelimiter(ExtractFilePath(Current));
    end;
  except
    // уборка не должна срывать экспорт
  end;
end;

function TExportToDeviceThread.SendFileToDevice: Boolean;
var
  TempFile: string;
  MTPTargetFolder: IShellItem;
  FreshRoot: IShellItem;
begin
  Result := False;
  FLastError := '';
  if Canceled or Terminated then Exit;

  if not FileExists(FFileOprecord.SourceFile) then
  begin
    FLastError := Format(rstrSaveSourceMissing, [FFileOprecord.SourceFile]);
    ShowMessage(FLastError, MB_ICONERROR or MB_OK);
    Exit;
  end;

  if FUseMTP then
  begin
    if not Assigned(FDeviceShellItem) then
    begin
      FLastError := 'Устройство недоступно. '+rstrSaveDeviceHint;
      Exit;
    end;
    MTPTargetFolder := ResolveOrCreateShellSubfolder(FDeviceShellItem, FFileOprecord.TargetFolder);

    if not Assigned(MTPTargetFolder) then
    begin
      // Оболочка Windows перечисляет папки MTP асинхронно: пока в Проводнике
      // видно "Working on it...", папка еще не готова - потомки кажутся
      // пустыми, а любая операция под ней возвращает E_UNEXPECTED.
      // Вручную это лечится повторным выбором папки в диалоге, так что делаем то
      // же программно: перечитываем корень по сохраненному пути и пробуем еще
      // раз. Делаем одну попытку без ожидания — этого достаточно для обхода чужой асинхронности.
      if Succeeded(SHCreateItemFromParsingName(PChar(FDeviceDir), nil, IShellItem, FreshRoot)) then
      begin
        MTPTargetFolder := ResolveOrCreateShellSubfolder(FreshRoot, FFileOprecord.TargetFolder);
        // Свежий корень работает - дальше пользуемся им, чтобы не повторять
        // это для каждой следующей книги.
        if Assigned(MTPTargetFolder) then
          FDeviceShellItem := FreshRoot;
      end;
    end;

    if not Assigned(MTPTargetFolder) then
    begin
      FLastError := 'Не удалось открыть или создать папку на устройстве. '+rstrSaveDeviceHint;
      Exit;
    end;
  end;

  if FConvertBasic or (FExternalConverter.ID<>'') then
  begin
    if FExternalConverter.ID<>'' then
    begin
      if FFileOprecord.ConversionTempFolder='' then
        FFileOprecord.ConversionTempFolder:=TPath.Combine(FTempPath,'homelibre-export-'+TGUID.NewGuid.ToString);
      SetProgressHint(pbstMarquee);
      SetComment(Format('Книга %d/%d · %s…',[FCurrentBookIndex+1,Length(FBookIdList),FExternalConverter.Name]));
      RunExternalBookConversion(FExternalConverter,FFileOprecord.Stream,FFileOprecord.SourceExtension,
        FFileOprecord.FileTitle,TPath.Combine(FFileOprecord.ConversionTempFolder,'converter'),
        FFileOprecord.TargetFile,FFileOprecord.OriginalSourceFile,FOverwriteExisting,
        function: Boolean begin Result:=Canceled or Terminated; end);
      Result:=True;
    end
    else Result:=ConvertBasicFile;
    if Result and FUseMTP then
    begin
      if Canceled or Terminated then Result := False
      else
      begin
        TempFile := ActualOutputFile(FFileOprecord.TargetFile);
        Result := ShellCopyFile(TempFile, MTPTargetFolder, ExtractFileName(TempFile),FOverwriteExisting,FFileOprecord.OriginalSourceFile,ResolveNameCollision);
        if not Result then
          FLastError := Format('Не удалось отправить книгу на устройство: %s',
            [ExtractFileName(TempFile)])+sLineBreak+rstrSaveDeviceHint;
      end;
    end;
    Exit;
  end;

  if FCurrentKeepSource then
  begin
    Result:=SaveUnchangedFile;
    if Result and FUseMTP then
    begin
      TempFile:=ActualOutputFile(FFileOprecord.TargetFile);
      if Canceled or Terminated then Result:=False
      else Result:=ShellCopyFile(TempFile,MTPTargetFolder,ExtractFileName(TempFile),FOverwriteExisting,FFileOprecord.OriginalSourceFile,ResolveNameCollision);
      if not Result then FLastError:='Не удалось сохранить исходную книгу на устройство. '+rstrSaveDeviceHint;
    end;
    Exit;
  end;

  if FBookFormat in [bfFb2, bfFb2Archive] then
  begin
    case FExportMode of
        emFB2, emFB2Zip, emTxt: Result := ProcessFileFromStream;
    else
      Result := CallExternalConverter;
    end;

    if not Result then
    begin
      if FLastError = '' then
        FLastError := Format('ProcessFile failed, Mode=%d, Target=%s', [Ord(FExportMode), FFileOprecord.TargetFile]);
      Exit;
    end;

    if FUseMTP then
    begin
      // Send the same actual artifact used by collision checks and results.
      // TXT conversion writes .txt, while TargetFile retains the source .fb2.
      TempFile := ActualOutputFile(FFileOprecord.TargetFile);

      if not FileExists(TempFile) then
      begin
        FLastError := Format('Temp file not found: %s', [TempFile]);
        Result := False;
        Exit;
      end;

      Result := ShellCopyFile(TempFile, MTPTargetFolder, ExtractFileName(TempFile),FOverwriteExisting,FFileOprecord.OriginalSourceFile,ResolveNameCollision);
      if not Result then
        FLastError := Format('Не удалось записать книгу на устройство: %s → %s\%s.'+sLineBreak+rstrSaveDeviceHint,
          [TempFile, FFileOprecord.TargetFolder, ExtractFileName(TempFile)]);
      DeleteFile(TempFile);
    end;
  end
  else
  begin
    // Книга из архива уже распакована в поток, а SourceFile указывает на сам архив -
    // копирование по SourceFile дало бы архив вместо книги.
    if FUseMTP then
    begin
      if FFileOprecord.Stream <> nil then
      begin
        if not StreamToFile(FFileOprecord.TempFile, FFileOprecord.Stream) then
        begin
          FLastError := Format('StreamToFile failed: %s', [FFileOprecord.TempFile]);
          Exit;
        end;

        Result := ShellCopyFile(FFileOprecord.TempFile, MTPTargetFolder, FFileOprecord.FileName,FOverwriteExisting,FFileOprecord.OriginalSourceFile,ResolveNameCollision);
        if not Result then
          FLastError := Format('Не удалось записать книгу на устройство: %s → %s\%s.'+sLineBreak+rstrSaveDeviceHint,
            [FFileOprecord.TempFile, FFileOprecord.TargetFolder, FFileOprecord.FileName]);

        if FileExists(FFileOprecord.TempFile) then
          DeleteFile(FFileOprecord.TempFile);
      end
      else
      begin
        Result := ShellCopyFile(FFileOprecord.SourceFile, MTPTargetFolder, FFileOprecord.FileName,FOverwriteExisting,FFileOprecord.OriginalSourceFile,ResolveNameCollision);
        if not Result then
          FLastError := Format('Не удалось записать книгу на устройство: %s → %s\%s.'+sLineBreak+rstrSaveDeviceHint,
            [FFileOprecord.SourceFile, FFileOprecord.TargetFolder, FFileOprecord.FileName]);
      end;
    end
    else
    begin
      if FFileOprecord.Stream <> nil then
      begin
        Result := StreamToFile(FFileOprecord.TargetFile, FFileOprecord.Stream);
        if not Result then
          FLastError := Format('StreamToFile failed: %s', [FFileOprecord.TargetFile]);
      end
      else
      begin
        Result := unit_globals.CopyFile(FFileOprecord.SourceFile, FFileOprecord.TargetFile);
        if not Result then
          FLastError := Format('CopyFile failed: %s -> %s', [FFileOprecord.SourceFile, FFileOprecord.TargetFile]);
      end;
    end;
  end;
end;

function TExportToDeviceThread.fb2Lrf(const InpFile: string; const OutFile: string): Boolean;
var
  params: string;
begin
  params := Format('-i "%s" -o "%s"', [InpFile, ChangeFileExt(OutFile, '.lrf')]);
  Result := unit_Globals.ExecAndWait(GetConverterPath(FAppPath, emLrf), params, SW_HIDE, FConverterExitCode,
    function: Boolean begin Result := Canceled or Terminated; end);
end;

function TExportToDeviceThread.fb2PDF(const InpFile: string; const OutFile: string): Boolean;
var
  params: string;
begin
  params := Format('"%s" "%s"', [InpFile, ChangeFileExt(OutFile, '.pdf')]);
  Result := unit_Globals.ExecAndWait(GetConverterPath(FAppPath, emPDF), params, SW_HIDE, FConverterExitCode,
    function: Boolean begin Result := Canceled or Terminated; end);
end;

function TExportToDeviceThread.fb2Mobi(const InpFile: string; const OutFile: string): Boolean;
var
  params: string;
begin
  params := Format('"%s" "%s" -nc -cl -us -nt', [InpFile, ChangeFileExt(OutFile, '.mobi')]);
  Result := unit_Globals.ExecAndWait(GetConverterPath(FAppPath, emMobi), params, SW_HIDE, FConverterExitCode,
    function: Boolean begin Result := Canceled or Terminated; end);
end;

procedure TExportToDeviceThread.Initialize;
begin
  inherited Initialize;
  if Length(FStandaloneBooks)=0 then
  begin
    FSystemData := DMUser.GetSystemDBConnection;
    Assert(Assigned(FSystemData));
  end;
  FTemplater := TTemplater.Create;
  FTemplater.Context := TemplateContext;

  if FUseMTP and Assigned(FMarshalStream) then
  begin
    CoGetInterfaceAndReleaseStream(FMarshalStream, IShellItem, FDeviceShellItem);
    // CoGetInterfaceAndReleaseStream принимает владение ссылкой, которую держит
    // FMarshalStream, и освобождает поток даже в случае ошибки. Обычное
    // присвоение nil вызвало бы Release ещё раз, на уже освобожденном потоке:
    // на ссылку приходилось два AddRef и три Release, так что экспорт падал с AV
    // в конце, когда ExportToDevice освобождал свою локальную переменную.
    // Обнуляем поле через Pointer, не освобождая его повторно.
    Pointer(FMarshalStream) := nil;
  end;
end;

procedure TExportToDeviceThread.Uninitialize;
begin
  FDeviceShellItem := nil;
  FTemplater.Free;
  if Assigned(FSystemData) then FSystemData.ClearCollectionCache;
  inherited Uninitialize;
end;

procedure TExportToDeviceThread.WorkFunction;
var
  i: Integer;
  totalBooks: Integer;
  Res: Boolean;
  ErrorLog: TStringList;
  LogFileName: string;
  FailedCount: Integer;
  WarningCount: Integer;
  CompletedCount: Integer;
  FirstError, FirstWarning, ResultLabel, Summary: string;
  function BookLabel: string;
  begin
    Result:=FFileOprecord.BookTitle;
    if Result='' then Result:=FFileOprecord.FileName
    else if (FFileOprecord.FileName<>'') and not SameText(Result,FFileOprecord.FileName) then
      Result:=Result+' ['+FFileOprecord.FileName+']';
    if (FCurrentBookIndex>=0) and (FCurrentBookIndex<Length(FBookIdList)) then
      Result:=Result+Format(' (коллекция %d, запись %d)',
        [FBookIdList[FCurrentBookIndex].BookKey.DatabaseID,FBookIdList[FCurrentBookIndex].BookKey.BookID]);
  end;
begin
  // EPUB is already a ZIP container. Old saved plans may still request its
  // former wrapper mode; preserve EPUB itself rather than making .epub.zip.
  if FExportMode=emEpubZip then FExportMode:=emEpub;
  FRequestedExportMode:=FExportMode; FRequestedExplicitFormat:=FExplicitFormat;
  FailedCount := 0;
  WarningCount := 0;
  FirstError := '';
  FirstWarning := '';
  ErrorLog := TStringList.Create;
  try
    FProgressEngine.BeginOperation(Length(FBookIdList), rstrFilesProcessed, rstrFilesProcessed);
    try
      totalBooks := Length(FBookIdList);
      for i := 0 to totalBooks - 1 do
      begin
        FCurrentBookIndex:=i;
        SetProgressHint(pbstNormal);
        if Canceled or Terminated then
          Break;

        FResults[i].State := besFailed;
        FResults[i].ErrorText := 'Обработка книги прервана до получения результата.';
        LogDiagnosticTrace('book-export-start',Format('Книга %d из %d; коллекция: %d; запись: %d',
          [i+1,totalBooks,FBookIdList[i].BookKey.DatabaseID,FBookIdList[i].BookKey.BookID]));
        Res := PrepareFile(FBookIdList[i].BookKey, @FBookIdList[i]);
        if DetailedDiagnosticLogging then
          LogDiagnosticTrace('book-export-prepare',BookLabel+sLineBreak+
            'Исходный / подготовленный файл: '+FFileOprecord.SourceFile+sLineBreak+
            'Файл назначения: '+FFileOprecord.TargetFile+sLineBreak+
            'Форматы: '+FFileOprecord.SourceExtension+' → '+ExtractFileExt(FFileOprecord.TargetFile)+sLineBreak+
            'Изображения: '+FImageQuality,FFileOprecord.SourceExtension);
        if Res then
        begin
          // Scripts must receive the extracted or restored book, rather than
          // its archive or the original FB2 containing incompatible pictures.
          if FExtractOnly and Assigned(FFileOprecord.Stream) and
            ((FBookFormat in [bfFb2Archive, bfFbd, bfRawArchive]) or
            not (FFileOprecord.Stream is TFileStream)) then
          begin
            try
              var TempPrefix := Format('script-%d-%d-',
                [FBookIdList[i].BookKey.DatabaseID, FBookIdList[i].BookKey.BookID]);
              var TempName := ExtractFileName(FFileOprecord.TempFile);
              var TempExt := ExtractFileExt(TempName);
              FFileOprecord.TempFile := TPath.Combine(FTempPath, TempPrefix +
                Copy(ChangeFileExt(TempName, ''), 1,
                  FMaxTempPathLength - Length(TempPrefix) - Length(TempExt)) + TempExt);
              Res := StreamToFile(FFileOprecord.TempFile, FFileOprecord.Stream);
              if Res then
                FFileOprecord.SourceFile := FFileOprecord.TempFile
              else
                FLastError := Format('Не удалось подготовить файл для скрипта: %s',
                  [FFileOprecord.TempFile]);
            except
              on E: Exception do
              begin
                Res := False;
                FLastError := Format('Не удалось подготовить файл для скрипта: %s (%s)',
                  [FFileOprecord.TempFile, E.Message]);
              end;
            end;
          end;

          if Res then
          begin
            try
              if not FExtractOnly Then Res := SendFileToDevice;
            except
              on E: EMHLComponentRequired do
              begin
                Res:=False; Canceled:=True; FRequiredComponent:=E.ComponentID;
                FRequiredComponents:=Copy(E.ComponentIDs); FLastError:=E.Message;
              end;
              on E: EAbort do begin Res:=False; Canceled:=True; FLastError:='Сохранение отменено.'; end;
              on E: Exception do begin Res:=False; FLastError:=BookSaveErrorMessage(E); end;
            end;
          end;
        end;

        // A successful copy remains successful if Cancel arrives immediately
        // afterwards. Preparation alone never acknowledges an external script.
        if Res then
        begin
          if FExtractOnly then
          begin
            FResults[i].State := besPrepared;
            FResults[i].OutputFile := FFileOprecord.SourceFile;
          end
          else
          begin
            FResults[i].State := besSucceeded;
            FResults[i].OutputFile := ActualOutputFile(FFileOprecord.TargetFile);
          end;
          if FProcessedFiles = '' then FProcessedFiles := FFileOprecord.SourceFile;
        end
        else if Canceled or Terminated or FPartialExportDeclined then FResults[i].State := besCanceled
        else FResults[i].State := besFailed;
        FResults[i].ErrorText := FLastError;
        if DetailedDiagnosticLogging then
        begin
          var Outcome: string;
          case FResults[i].State of
            besPrepared: Outcome:='подготовлено';
            besSucceeded: Outcome:='сохранено';
            besFailed: Outcome:='ошибка';
            besCanceled: Outcome:='отменено';
          else Outcome:='ожидает обработки'; end;
          LogDiagnosticTrace('book-export-result',BookLabel+sLineBreak+
            'Состояние: '+Outcome+sLineBreak+
            'Файл назначения: '+FResults[i].OutputFile+sLineBreak+
            'Нужный компонент: '+FRequiredComponent+sLineBreak+
            'Причина: '+FLastError+sLineBreak+'Примечания: '+FLastWarnings,FFileOprecord.SourceExtension);
        end;

        if FFileOprecord.Stream <> nil then
          FreeAndNil(FFileOprecord.Stream);
        RemoveConversionTempFolder;
        if FLastWarnings <> '' then
        begin
          Inc(WarningCount);
          if (Res or FPartialExportDeclined) and (FirstWarning='') then
            FirstWarning:=BookLabel+CR+Copy(FLastWarnings.Split([CR])[0],1,350);
          if Res then
          begin
            if FExtractOnly then ResultLabel:='Подготовлено с примечаниями'
            else ResultLabel:='Сохранено с примечаниями';
          end
          else if FPartialExportDeclined then ResultLabel:='Книга пропущена'
          else ResultLabel:='Примечания к незавершённой операции';
          ErrorLog.Add(Format('%s  |  [%s]  |  %s',
            [DateTimeToStr(Now), ResultLabel, BookLabel]));
          if Res then ErrorLog.Add('Файл: '+FResults[i].OutputFile);
          ErrorLog.Add(FLastWarnings);
          Teletype(BookLabel + CR + FLastWarnings, tsWarning);
        end;
        if Canceled then
        begin
          RemoveEmptyTargetFolders;
          Break;
        end;

        if not Res and not FPartialExportDeclined then
        begin
          LogDiagnosticMessage('book-export-failed',BookLabel+sLineBreak+FLastError);
          Inc(FailedCount);
          if FirstError = '' then
            FirstError := BookLabel + CR + FLastError;
          ErrorLog.Add(Format('%s  |  [Ошибка сохранения]  |  %s  |  %s', [DateTimeToStr(Now), BookLabel, FLastError]));
          Teletype(BookLabel+CR+FLastError,tsError);
        end;
        if not Res then RemoveEmptyTargetFolders;

        FProgressEngine.AddProgress;
      end;

    finally
      SetProgressHint(pbstNormal);
      FProgressEngine.EndOperation;
    end;

    if (FailedCount > 0) or (WarningCount > 0) then
    begin
      LogFileName := Settings.SystemFileName[sfExportErrorLog];
      if TFile.Exists(LogFileName) then
        TFile.AppendAllText(LogFileName, ErrorLog.Text, TEncoding.UTF8)
      else
        ErrorLog.SaveToFile(LogFileName, TEncoding.UTF8);
      if FailedCount > 0 then
        ShowMessage(Format(rstrExportErrors, [FailedCount, totalBooks, LogFileName]) +
          CR + CR + FirstError, MB_ICONWARNING or MB_OK)
      else if not Canceled and not Terminated then
      begin
        CompletedCount:=0;
        for var Item in FResults do
          if Item.State in [besSucceeded,besPrepared] then Inc(CompletedCount);
        if FExtractOnly then Summary:=rstrPreparedWarnings else Summary:=rstrExportWarnings;
        ShowMessage(Format(Summary, [CompletedCount,totalBooks,WarningCount,LogFileName])+CR+CR+FirstWarning,
          MB_ICONINFORMATION or MB_OK);
      end;
    end;
  finally
    FreeAndNil(FFileOprecord.Stream);
    RemoveConversionTempFolder;
    ErrorLog.Free;
  end;
end;

end.
