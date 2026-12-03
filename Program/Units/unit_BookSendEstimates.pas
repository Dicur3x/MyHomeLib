unit unit_BookSendEstimates;

interface

uses System.Classes, System.SysUtils, System.SyncObjs, unit_Globals,
  unit_BookConversion, unit_BookSavePolicy;

type
  TBookSaveEstimateItem = record
    SourceExtension, TargetExtension, ErrorText, PartialExportDetails, RequiredComponent: string;
    RequiredComponents: TArray<string>;
    Options: TBookImageQualityOptions;
    Completed, TimedOut, ImagesUnchanged, CatalogueSize: Boolean;
  end;
  TBookSaveEstimateItems = TArray<TBookSaveEstimateItem>;

  TBookSendEstimateThread = class(TThread)
  private
    FBooks: TArray<TBookRecord>;
    FPlan: TBookSaveChoice;
    FAppPath, FTempRoot, FStage, FStagePrefix: string;
    FTXTEncoding: TTXTEncoding;
    FItems: TBookSaveEstimateItems;
    FLock: TCriticalSection;
    FRevision: Integer;
    FBookBudget: Cardinal;
    FDeadline: UInt64;
    FComplete, FGrayscale, FStopOnDamage, FFillCatalogueMetadata: Boolean;
    function TimeLimitReached: Boolean;
    function ShouldStop: Boolean;
    procedure Stage(const Text: string);
    function Estimate(const Book: TBookRecord): TBookSaveEstimateItem;
  protected
    procedure Execute; override;
  public
    constructor Create(const Books: TArray<TBookRecord>; const Plan: TBookSaveChoice;
      const AppPath, TempRoot: string; Grayscale: Boolean = False; BudgetMilliseconds: Cardinal = 0;
      const InitialItems: TBookSaveEstimateItems = nil; StopOnDamage: Boolean = False;
      FillCatalogueMetadata: Boolean = False);
    destructor Destroy; override;
    function Poll(var Revision: Integer; out Items: TBookSaveEstimateItems;
      out Status: string; out Complete: Boolean): Boolean;
  end;

function BookSaveMissingComponents(const Items: TBookSaveEstimateItems): TArray<string>;

function KnownBookSaveEstimates(const Books: TArray<TBookRecord>;
  const Plan: TBookSaveChoice; Grayscale: Boolean = False): TBookSaveEstimateItems;

implementation

uses Winapi.Windows, System.IOUtils, System.StrUtils, System.ZLib, unit_ReaderCache, unit_BookCache,
  unit_ComponentUpdates, unit_MHLExternalTools, unit_ReaderFormats, unit_Diagnostics, unit_Settings, dm_user,
  unit_BookConversionRequirements, unit_BookOutput, unit_Interfaces, System.Generics.Collections;

type
  TSizeCounter = class(TStream)
  private FCount: Int64;
  public
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

function TSizeCounter.Read(var Buffer; Count: Longint): Longint;
begin raise EStreamError.Create('Счётчик размера нельзя читать.'); end;
function TSizeCounter.Write(const Buffer; Count: Longint): Longint;
begin Inc(FCount,Count); Result:=Count; end;
function TSizeCounter.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  if (Offset<>0) or (Origin<>soCurrent) then raise EStreamError.Create('Счётчик размера не поддерживает перемещение.');
  Result:=FCount;
end;

function BookSaveMissingComponents(const Items: TBookSaveEstimateItems): TArray<string>;
begin
  Result:=nil;
  for var Item in Items do
  begin
    var IDs:=Item.RequiredComponents;
    if (Length(IDs)=0) and (Item.RequiredComponent<>'') then IDs:=TArray<string>.Create(Item.RequiredComponent);
    for var ID in IDs do
      if (ID<>'') and (IndexText(ID,Result)<0) then Result:=Result+TArray<string>.Create(ID);
  end;
end;

function KnownBookSaveEstimates(const Books: TArray<TBookRecord>;
  const Plan: TBookSaveChoice; Grayscale: Boolean): TBookSaveEstimateItems;
var ArchiveAvailability: TDictionary<string,Boolean>;
begin
  SetLength(Result,Length(Books));
  ArchiveAvailability:=TDictionary<string,Boolean>.Create;
  try
  for var I:=0 to High(Books) do
  begin
    Result[I]:=Default(TBookSaveEstimateItem);
    try
      Result[I].SourceExtension:=BookSaveKnownExtension(Books[I]);
      Result[I].TargetExtension:=BookSaveTargetExtension(Result[I].SourceExtension,Plan.Mode,
        Plan.KeepOriginal,Plan.KeepFB2EPUB);
      var KeepSource:=BookSaveKeepsSource(Result[I].SourceExtension,Plan.Mode,Plan.KeepOriginal,Plan.KeepFB2EPUB);
      Result[I].ImagesUnchanged:=not ((Result[I].TargetExtension='.fb2') or (Result[I].TargetExtension='.epub') or
        (not KeepSource and ((Result[I].TargetExtension='.mobi') or (Result[I].TargetExtension='.azw3') or
        (Plan.Mode in BOOK_SAVE_ADVANCED_MODES))));
      if (KeepSource or not (Plan.Mode in BOOK_SAVE_ADVANCED_MODES)) and
        (Books[I].FileName<>'') and SameText(Result[I].SourceExtension,Result[I].TargetExtension) then
      begin
        var Bytes: Int64:=0;
        var Source:=Books[I].GetBookFileName;
        var BookFormat:=Books[I].GetBookFormat;
        if BookFormat in [bfFb2Archive,bfRawArchive] then
        begin
          // The index already carries a ZIP member's uncompressed size. Do
          // not unpack books or read every central directory on the UI thread.
          // FLibrary 7z can restore separate images, so its index size is not
          // the size of the saved book and still needs the explicit estimate.
          if (Books[I].Size>0) and SameText(ExtractFileExt(Source),'.zip') then
          begin
            var Available: Boolean;
            if not ArchiveAvailability.TryGetValue(Source,Available) then
            begin Available:=FileExists(Source); ArchiveAvailability.Add(Source,Available); end;
            if Available then
            begin Bytes:=Books[I].Size; Result[I].CatalogueSize:=True; end;
          end;
        end
        else if (BookFormat<>bfFbd) and FileExists(Source) then Bytes:=TFile.GetSize(Source);
        if Bytes>0 then
        begin
          if not Grayscale or Result[I].ImagesUnchanged then
            Result[I].Options.OutputBytes[0,0]:=Bytes;
          if Result[I].ImagesUnchanged then for var Q:=1 to High(BOOK_IMAGE_PROFILES) do Result[I].Options.OutputBytes[0,Q]:=Bytes;
        end;
      end;
    except
      on E: Exception do Result[I].ErrorText:=BookSaveErrorMessage(E);
    end;
  end;
  finally ArchiveAvailability.Free; end;
end;

constructor TBookSendEstimateThread.Create(const Books: TArray<TBookRecord>;
  const Plan: TBookSaveChoice; const AppPath, TempRoot: string; Grayscale: Boolean; BudgetMilliseconds: Cardinal;
  const InitialItems: TBookSaveEstimateItems; StopOnDamage, FillCatalogueMetadata: Boolean);
begin
  inherited Create(True); FreeOnTerminate:=False;
  FBookBudget:=BudgetMilliseconds;
  FBooks:=Copy(Books); FPlan:=Plan; FAppPath:=AppPath; FTempRoot:=TPath.GetFullPath(TempRoot);
  FTXTEncoding:=Settings.TXTEncoding; FGrayscale:=Grayscale;
  FStopOnDamage:=StopOnDamage;
  FFillCatalogueMetadata:=FillCatalogueMetadata;
  FLock:=TCriticalSection.Create;
  if Length(InitialItems)=Length(Books) then FItems:=Copy(InitialItems)
  else FItems:=KnownBookSaveEstimates(Books,Plan,Grayscale);
  FRevision:=1; FStage:='Оценка размера…';
end;

destructor TBookSendEstimateThread.Destroy;
begin Terminate; WaitFor; FLock.Free; inherited; end;

function TBookSendEstimateThread.TimeLimitReached: Boolean;
begin Result:=(FDeadline<>0) and (GetTickCount64>=FDeadline); end;

function TBookSendEstimateThread.ShouldStop: Boolean;
begin Result:=Terminated or TimeLimitReached; end;

procedure TBookSendEstimateThread.Stage(const Text: string);
var Changed: Boolean; Progress: string;
begin
  if ShouldStop then Abort;
  Progress:=FStagePrefix+Text;
  FLock.Enter;
  try Changed:=FStage<>Progress; FStage:=Progress; Inc(FRevision); finally FLock.Leave; end;
  if Changed then LogDiagnosticTrace('save-estimate-stage',Progress);
end;

function TBookSendEstimateThread.Poll(var Revision: Integer; out Items: TBookSaveEstimateItems;
  out Status: string; out Complete: Boolean): Boolean;
begin
  FLock.Enter;
  try
    // Delphi skips Execute when cancellation wins the race with Start. In
    // that case Execute's finally block cannot publish FComplete.
    Complete:=FComplete or Finished;
    Result:=(Revision<>FRevision) or (Complete and not FComplete); Status:=FStage;
    if Complete and not FComplete then Status:='Оценка остановлена. Исходные книги сохранены.';
    if Result then begin Items:=Copy(FItems); Revision:=FRevision; end;
  finally FLock.Leave; end;
end;

function TBookSendEstimateThread.Estimate(const Book: TBookRecord): TBookSaveEstimateItem;
const Layouts: array[0..2] of string = ('keep','split','auto');
var Prepared, Work, Candidate, Token, OutputProfile, Title, Author, Language: string;
  Pin: TStream; Warnings, PartialNotices: TStringList;
  Captured: Boolean; Item: TBookSaveEstimateItem;
  IsCanceled: TFunc<Boolean>; RecordPartial: TFunc<string,Boolean>;
  function PackedBytes(Input: TStream): Int64;
  var Counter: TSizeCounter; Compressor: TZCompressionStream; Buffer: TBytes; Count: Integer; Saved: Int64;
  begin
    Counter:=TSizeCounter.Create; Saved:=Input.Position;
    try
      Input.Position:=0; Compressor:=TZCompressionStream.Create(Counter,zcDefault,-15);
      try
        SetLength(Buffer,256*1024);
        repeat
          if ShouldStop then Abort;
          Count:=Input.Read(Buffer[0],Length(Buffer)); if Count=0 then Break;
          Compressor.WriteBuffer(Buffer[0],Count);
        until False;
      finally Compressor.Free; end;
      Result:=Counter.Position+512; // UTF-8 member name and ZIP structures.
    finally Input.Position:=Saved; Counter.Free; end;
  end;
begin
  Item:=Default(TBookSaveEstimateItem); Prepared:=''; Work:=''; Pin:=nil;
  Warnings:=nil; PartialNotices:=nil; Captured:=False;
  IsCanceled:=function: Boolean begin Result:=ShouldStop; end;
  OutputProfile:=BookSaveAdvancedProfile(FPlan.Mode);
  if DetailedDiagnosticLogging then
    LogDiagnosticTrace('save-estimate-start',Format('Книга: %s'+sLineBreak+
      'Коллекция: %d; запись: %d; ID источника: %s'+sLineBreak+
      'Папка коллекции: %s'+sLineBreak+'Папка / архив: %s'+sLineBreak+'Файл / элемент архива: %s',
      [Book.Title,Book.BookKey.DatabaseID,Book.BookKey.BookID,Book.LibID,
       Book.CollectionRoot,Book.Folder,Book.FileName+Book.FileExt]),Book.FileExt);
  try
    try
      Item.SourceExtension:=BookSaveKnownExtension(Book);
      Item.TargetExtension:=BookSaveTargetExtension(Item.SourceExtension,FPlan.Mode,FPlan.KeepOriginal,FPlan.KeepFB2EPUB);
      if Book.FileName='' then raise Exception.Create('Книга недоступна: исходный файл не определён.');
      if Book.GetBookFormat in [bfFb2Archive,bfRawArchive] then
        Pin:=OpenArchivedBookSaveSource(Book,Item.SourceExtension,IsCanceled);
      Item.TargetExtension:=BookSaveTargetExtension(Item.SourceExtension,FPlan.Mode,FPlan.KeepOriginal,FPlan.KeepFB2EPUB);
      if BookSaveKeepsSource(Item.SourceExtension,FPlan.Mode,FPlan.KeepOriginal,FPlan.KeepFB2EPUB) and
        not ((Item.SourceExtension='.fb2') or (Item.SourceExtension='.epub')) then
      begin
        if not Assigned(Pin) then Pin:=Book.GetBookStream(True,True,IsCanceled);
        if not Assigned(Pin) then raise Exception.Create('Исходный файл книги не найден. Подключите диск с книгой или проверьте папку источника.');
        var Bytes:=Pin.Size;
        Item.ImagesUnchanged:=True;
        for var L:=0 to 2 do for var Q:=0 to High(BOOK_IMAGE_PROFILES) do
          Item.Options.OutputBytes[L,Q]:=Bytes;
        var ArchiveBytes:=PackedBytes(Pin);
        for var L:=0 to 2 do for var Q:=0 to High(BOOK_IMAGE_PROFILES) do
          Item.Options.ZipOutputBytes[L,Q]:=ArchiveBytes;
      end
      else
      begin
        Prepared:=PrepareConversionSource(Book,
          procedure(Text: string) begin Stage(Text); end,Item.TargetExtension,Item.TargetExtension<>'.txt',FBookBudget=0,IsCanceled);
        if Prepared='' then Abort;
        FreeAndNil(Pin);
        Pin:=OpenCachedBookFile(Prepared);
        Item.SourceExtension:=BookSaveFileExtension(Prepared,Item.SourceExtension);
        Item.TargetExtension:=BookSaveTargetExtension(Item.SourceExtension,FPlan.Mode,FPlan.KeepOriginal,FPlan.KeepFB2EPUB);
        Title:=ExtractFileName(Book.FileName.Replace('/','\'));
        var FillMetadata:=FFillCatalogueMetadata and BookSaveCanFillCatalogueMetadata(Item.SourceExtension,FPlan);
        var CatalogueData: string:='';
        if FillMetadata then
        begin
          var Collection: IBookCollection;
          if (Book.ExportCatalogueMetadata='') and (Book.BookKey.DatabaseID>0) and (Book.BookKey.BookID>0) then
          begin
            var SystemData:=DMUser.GetSystemDBConnection;
            Collection:=SystemData.GetCollection(Book.BookKey.DatabaseID);
          end;
          CatalogueData:=BookSaveCatalogueData(Book,Collection);
          if Book.Title<>'' then Title:=Book.Title;
          Author:=TAuthorsHelper.GetList(Book.Authors); Language:=Book.Lang;
        end;
        if (OutputProfile='') and not FGrayscale and SameText(Item.SourceExtension,Item.TargetExtension) then
        begin
          Item.Options.OutputBytes[0,0]:=Pin.Size;
          Item.Options.ZipOutputBytes[0,0]:=PackedBytes(Pin);
        end;
        Token:=TGUID.NewGuid.ToString; Work:=TPath.Combine(FTempRoot,'homelibre-save-estimate-'+Token);
        if DirectoryExists(Work) then raise Exception.Create('Временная папка оценки уже существует.');
        ForceDirectories(Work); TFile.WriteAllText(TPath.Combine(Work,'owned-save-estimate.marker'),Token,TEncoding.UTF8);
        Candidate:=TPath.Combine(Work,'estimate'+Item.TargetExtension);
        Warnings:=TStringList.Create;
        PartialNotices:=TStringList.Create;
        // The confirmation applies only to a disposable estimate.
        RecordPartial:=function(Details: string): Boolean
        begin
          for var Notice in Details.Split([sLineBreak],TStringSplitOptions.ExcludeEmpty) do
            if PartialNotices.IndexOf(Notice)<0 then PartialNotices.Add(Notice);
          Result:=True;
        end;
        if (OutputProfile<>'') or (Item.TargetExtension='.mobi') or (Item.TargetExtension='.azw3') then
        begin
          // Measure the selected writer's actual output for each image mode.
          // The EPUB intermediary is not a size estimate for other formats.
          var Missing:=MissingBookConversionComponents(FAppPath,Prepared,Item.SourceExtension,True,
            IsCanceled,Item.TargetExtension,OutputProfile);
          if Length(Missing)>0 then
            raise EMHLComponentRequired.Create(Missing,'Для оценки выбранной книги нужны дополнительные компоненты.');
          var LayoutCount:=1;
          Item.Options.ScanPages:=BookSaveIsScanSource(Item.SourceExtension);
          if Item.Options.ScanPages then LayoutCount:=3;
          Item.Options.TargetFormat:=Item.TargetExtension;
          for var L:=0 to LayoutCount-1 do for var Q:=0 to High(BOOK_IMAGE_PROFILES) do
          begin
            if (Q=BOOK_QUALITY_NONE) and (Item.Options.ScanPages or (L>0) or not BookSaveSupportsNoImages(FPlan.Mode)) then Continue;
            Stage(Format('Оценка %s · %s · %s',[UpperCase(Item.TargetExtension.TrimLeft(['.'])),BOOK_IMAGE_PROFILES[Q],Layouts[L]]));
            Candidate:=TPath.Combine(Work,Format('estimate-%d-%d%s',[L,Q,Item.TargetExtension]));
            var ProfileName:=BOOK_IMAGE_PROFILES[Q];
            var Quality:=ProfileName; if L>0 then Quality:=Quality+'|'+Layouts[L];
            ConvertBasicBook(FAppPath,FTempRoot,Prepared,Item.SourceExtension,Candidate,Pin,Warnings,
              IsCanceled,Title,Author,Language,False,
              procedure(Percent, Completed, Total: Integer; const Text: string)
              begin Stage(Format('Оценка %s · %s · %d%%',[UpperCase(Item.TargetExtension.TrimLeft(['.'])),ProfileName,Percent])); end,
              Quality,nil,False,'',False,OutputProfile,False,FGrayscale,False,
              RecordPartial,False,FillMetadata,CatalogueData,FStopOnDamage);
            Item.Options.OutputBytes[L,Q]:=TFile.GetSize(Candidate);
            TFile.Delete(Candidate);
          end;
          Captured:=True;
        end
        else if Item.TargetExtension='.txt' then
        begin
          Item.ImagesUnchanged:=True;
          var TextSource:=Pin;
          if not SameText(Item.SourceExtension,'.fb2') then
          begin
            var TextFB2:=TPath.Combine(Work,'text-source.fb2');
            ConvertBasicBook(FAppPath,FTempRoot,Prepared,Item.SourceExtension,TextFB2,Pin,Warnings,
              IsCanceled,'','','',False,
              procedure(Percent, Completed, Total: Integer; const Text: string)
              begin Stage(Format('Оценка TXT · %d%%',[Percent])); end,
              'none',nil,False,'',False,'',True,False,False,
              RecordPartial,False,False,'',FStopOnDamage);
            TextSource:=TFileStream.Create(TextFB2,fmOpenRead or fmShareDenyWrite);
          end;
          try
            if ShouldStop then Abort;
            ConvertToTxt(Candidate,FTXTEncoding,TextSource);
            if ShouldStop then Abort;
          finally if TextSource<>Pin then TextSource.Free; end;
        end
        else
        try
          ConvertBasicBook(FAppPath,FTempRoot,Prepared,Item.SourceExtension,Candidate,Pin,Warnings,
            IsCanceled,Title,Author,Language,False,
            procedure(Percent, Completed, Total: Integer; const Text: string)
            begin Stage('Оценка изображений: '+IntToStr(Percent)+'%'); end,'ask',
            function(const Options: TBookImageQualityOptions): string
            var OriginalBytes, OriginalZip: Int64;
            begin
              OriginalBytes:=Item.Options.OutputBytes[0,0]; OriginalZip:=Item.Options.ZipOutputBytes[0,0];
              Captured:=True;
              Item.Options:=Options;
              if OriginalBytes>0 then Item.Options.OutputBytes[0,0]:=OriginalBytes;
              if OriginalZip>0 then Item.Options.ZipOutputBytes[0,0]:=OriginalZip;
              // The chooser runs on this worker. Returning cancel terminates
              // the sample conversion, without creating the full output.
              Result:='';
            end,False,'',FPlan.Mode=emFB2Zip,'',False,FGrayscale,BookSaveIsScanSource(Item.SourceExtension),
            RecordPartial,FBookBudget>0,FillMetadata,CatalogueData,FStopOnDamage);
        except on E: EAbort do if not Captured then raise; end;
        if not Captured then
        begin
          // No raster images: the converter finishes normally. All modes have
          // the same output and can be counted without decoding any pictures.
          var Input:=TFileStream.Create(Candidate,fmOpenRead or fmShareDenyWrite);
          try
            var Bytes:=Input.Size; var ArchiveBytes:=PackedBytes(Input);
            for var L:=0 to 2 do for var Q:=0 to High(BOOK_IMAGE_PROFILES) do
            begin
              if Item.Options.OutputBytes[L,Q]=0 then Item.Options.OutputBytes[L,Q]:=Bytes;
              if Item.Options.ZipOutputBytes[L,Q]=0 then Item.Options.ZipOutputBytes[L,Q]:=ArchiveBytes;
            end;
          finally Input.Free; end;
        end;
        Item.PartialExportDetails:=TrimRight(PartialNotices.Text);
      end;
    except
      on E: EAbort do if not ShouldStop then Item.ErrorText:='Оценка книги отменена.';
      on E: EMHLComponentRequired do begin Item.RequiredComponent:=E.ComponentID; Item.RequiredComponents:=Copy(E.ComponentIDs); Item.ErrorText:=E.Message; end;
      on E: EReaderComponentRequired do begin Item.RequiredComponent:=E.ComponentID; Item.ErrorText:=E.Message; end;
      on E: Exception do
        begin Item.ErrorText:=BookSaveErrorMessage(E); LogDiagnosticError('save-size-estimate',E,Item.SourceExtension); end;
    end;
  finally
    PartialNotices.Free; Warnings.Free; Pin.Free;
    try
      if (Work<>'') and TPath.GetFullPath(Work).StartsWith(IncludeTrailingPathDelimiter(FTempRoot),True) and
        FileExists(TPath.Combine(Work,'owned-save-estimate.marker')) and
        (TFile.ReadAllText(TPath.Combine(Work,'owned-save-estimate.marker'),TEncoding.UTF8)=Token) then
        TDirectory.Delete(Work,True);
    except
      on E: Exception do
      begin
        LogDiagnosticError('save-size-estimate-cleanup',E);
        Item.ErrorText:=Item.ErrorText+' Не удалось удалить временные данные оценки.';
      end;
    end;
  end;
  Item.TimedOut:=not Terminated and TimeLimitReached and not Captured;
  Item.Completed:=not Terminated and not Item.TimedOut;
  if DetailedDiagnosticLogging then
  begin
    var Outcome: string;
    if ShouldStop then Outcome:='остановлено' else if Item.ErrorText<>'' then Outcome:='ошибка' else Outcome:='готово';
    LogDiagnosticTrace('save-estimate-result',Format('Книга: %s; коллекция: %d; запись: %d'+sLineBreak+
      'Форматы: %s → %s'+sLineBreak+'Результат: %s'+sLineBreak+
      'Нужные компоненты: %s'+sLineBreak+'Причина: %s',
      [Book.Title,Book.BookKey.DatabaseID,Book.BookKey.BookID,Item.SourceExtension,Item.TargetExtension,
       Outcome,String.Join(', ',Item.RequiredComponents),Item.ErrorText]),Item.SourceExtension);
  end;
  Result:=Item;
end;

procedure TBookSendEstimateThread.Execute;
begin
  try
    for var I:=0 to High(FBooks) do
    begin
      if Terminated then Break;
      FStagePrefix:=Format('Книга %d из %d · ',[I+1,Length(FBooks)]);
      try Stage(FBooks[I].Title);
      except on E: EAbort do Break; end;
      if FBookBudget>0 then FDeadline:=GetTickCount64+FBookBudget;
      var Item:=Estimate(FBooks[I]);
      FDeadline:=0;
      FLock.Enter;
      try FItems[I]:=Item; Inc(FRevision); finally FLock.Leave; end;
    end;
  finally
    FLock.Enter;
    try
      FComplete:=True;
      if Terminated then FStage:='Оценка остановлена. Рассчитанные результаты сохранены.'
      else FStage:='Оценка завершена';
      Inc(FRevision);
    finally FLock.Leave; end;
  end;
end;

end.
