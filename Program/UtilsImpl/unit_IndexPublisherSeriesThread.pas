(*
  HomeLibre, based on MyHomeLib
  Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
*)

unit unit_IndexPublisherSeriesThread;

interface

uses
  System.Classes,
  unit_CollectionWorkerThread,
  unit_Globals,
  unit_PublisherSeriesSource,
  unit_FB2PublisherMetadataReader;

type
  TIndexPublisherSeriesThread = class(TCollectionWorker)
  private
    FIndexedCount: Integer;
    FSkippedCount: Integer;
    FFailedCount: Integer;
    FRecoveredCount: Integer;
    FCachedCount: Integer;
    FForceRescan: Boolean;
    FCompleted: Boolean;
    FSource: TPublisherSeriesSource;
    FReader: TFB2PublisherMetadataReader;
    FArchiveOpenCount: Integer;
    FBatchCount: Integer;
    FErrorLog: TStreamWriter;
    FErrorLogFileName: string;
    procedure EnsureLog(const BookRecord: TBookRecord);
    procedure ReportFailure(const BookRecord: TBookRecord; const ErrorText: string);
    procedure ReportIndexProgress(Percent: Integer);
    function ReadPublisherSeries(const BookRecord: TBookRecord;
      out Series: TBookSeries; out Publisher: string): Boolean;
  protected
    procedure WorkFunction; override;
  public
    constructor Create(const CollectionID: Integer;
      const ForceRescan: Boolean = False);
    destructor Destroy; override;
    // Read these counters only after the worker has finished.
    property IndexedCount: Integer read FIndexedCount;
    property SkippedCount: Integer read FSkippedCount;
    property FailedCount: Integer read FFailedCount;
    property RecoveredCount: Integer read FRecoveredCount;
    property CachedCount: Integer read FCachedCount;
    property ArchiveOpenCount: Integer read FArchiveOpenCount;
    property BatchCount: Integer read FBatchCount;
    property ErrorLogFileName: string read FErrorLogFileName;
  end;

implementation

uses
  SysUtils,
  System.Math,
  System.IOUtils,
  unit_FB2Utils,
  unit_Consts, unit_Interfaces, unit_MHLExternalTools;

resourcestring
  rstrIndexPublisherSeriesProgress = 'Проверено книг: %u из %u';
  rstrIndexPublisherSeriesMissing = 'Описание книги недоступно';
  rstrIndexPublisherSeriesError = 'Книга %d (%s): %s';
  rstrIndexPublisherSeriesSummary = 'Издательства и книжные серии: сохранено книг %u, уже проверено %u, пропущено %u, ошибок %u.';
  rstrIndexPublisherSeriesCanceled = 'Индексация отменена. Завершённые книги сохранены.';
  rstrIndexPublisherSeriesMoreErrors = 'В окне показаны первые 20 ошибок. Полный список доступен по кнопке «Сохранить журнал» после завершения или отмены.';
  rstrIndexPublisherSeriesLog = 'Полный журнал: %s';
  rstrIndexPublisherSeriesRecovered = 'Восстановлено описаний при чтении: %u. Исходные файлы не изменялись.';
  rstrIndexPublisherSeriesChanged = 'Файл книги изменился во время чтения; метаданные не сохранены';

constructor TIndexPublisherSeriesThread.Create(const CollectionID: Integer;
  const ForceRescan: Boolean);
var
  ID: TGUID;
begin
  inherited Create(CollectionID);
  FForceRescan := ForceRescan;
  CreateGUID(ID);
  FErrorLogFileName := TPath.Combine(TPath.GetTempPath,
    'HomeLibre-publisher-errors-' + GUIDToString(ID) + '.log');
end;

destructor TIndexPublisherSeriesThread.Destroy;
begin
  FErrorLog.Free;
  inherited;
end;

procedure TIndexPublisherSeriesThread.EnsureLog(const BookRecord: TBookRecord);
begin
  if FErrorLog = nil then
  begin
    FErrorLog := TStreamWriter.Create(FErrorLogFileName, False, TEncoding.UTF8);
    FErrorLog.WriteLine('HomeLibre — заполнение издательств и книжных серий');
    FErrorLog.WriteLine(Format('Коллекция: %s (%d)',
      [BookRecord.CollectionName, FCollectionID]));
    FErrorLog.WriteLine(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
    FErrorLog.WriteLine;
  end;
end;

procedure TIndexPublisherSeriesThread.ReportFailure(
  const BookRecord: TBookRecord; const ErrorText: string);
const
  MaxReportedErrors = 20;
var
  MessageText: string;
begin
  EnsureLog(BookRecord);
  Inc(FFailedCount);
  MessageText := Format(rstrIndexPublisherSeriesError,
    [BookRecord.BookKey.BookID, BookRecord.Title, ErrorText]);
  FErrorLog.WriteLine(MessageText);
  FErrorLog.WriteLine('  Источник: ' + BookRecord.GetBookFileName);
  FErrorLog.WriteLine('  Файл в архиве: ' + BookRecord.FileName + BookRecord.FileExt);
  if FFailedCount <= MaxReportedErrors then
    Teletype(MessageText, tsWarning)
  else if FFailedCount = MaxReportedErrors + 1 then
    Teletype(rstrIndexPublisherSeriesMoreErrors, tsWarning);
end;

procedure TIndexPublisherSeriesThread.ReportIndexProgress(Percent: Integer);
begin
  if not FCompleted and (Percent = 100) then
    SetProgress(FProgressEngine.GetProgress)
  else
    SetProgress(Percent);
end;

function TIndexPublisherSeriesThread.ReadPublisherSeries(
  const BookRecord: TBookRecord; out Series: TBookSeries; out Publisher: string): Boolean;
var
  Stream: TStream;
  Metadata: TFB2PublisherSeries;
  Item: TFB2PublisherSeriesItem;
  ErrorText: string;
  Status: TFB2MetadataStatus;
begin
  Result := False;
  Series := nil;
  Publisher := '';
  try
    Stream := FSource.OpenDescriptor(BookRecord);
    try
      if not Assigned(Stream) then
        raise EReadError.Create(rstrIndexPublisherSeriesMissing);
      Status := FReader.Read(Stream, Metadata, ErrorText,
        function: Boolean
        begin
          Result := Canceled;
        end);
      if Status = fmsCanceled then
        Exit;
      if Status = fmsNoMetadata then
      begin
        Inc(FSkippedCount);
        Exit;
      end;
      if Status <> fmsComplete then
        raise EReadError.Create(ErrorText);
      if FReader.LastRecoveryDetails <> '' then
      begin
        Inc(FRecoveredCount);
        EnsureLog(BookRecord);
        FErrorLog.WriteLine(Format('Восстановлено при чтении: книга %d (%s)',
          [BookRecord.BookKey.BookID, BookRecord.Title]));
        FErrorLog.WriteLine('  ' + FReader.LastRecoveryDetails);
      end;
      for Item in Metadata do
        TSeriesHelper.Add(Series, 0, Item.Title, Item.Number, False);
      Publisher := FReader.LastPublisher;
      Result := True;
    finally
      Stream.Free;
    end;
  except
    on E: EOutOfMemory do raise;
    on E: EAccessViolation do raise;
    on E: EMHLComponentRequired do begin Teletype(E.Message,tsWarning); raise; end;
    on E: Exception do
    begin
      Series := nil;
      Publisher := '';
      if Canceled then
        Exit;
      ReportFailure(BookRecord, E.Message);
    end;
  end;
end;

procedure TIndexPublisherSeriesThread.WorkFunction;
const
  ChunkSize = 100;
type
  TPendingBook = record
    BookKey: TBookKey;
    Series: TBookSeries;
    SourceKey: string;
    Publisher: string;
    SourceBook: TBookRecord;
  end;
var
  Iterator: IPublisherSeriesIndexIterator;
  BookRecord: TBookRecord;
  Books: TArray<TBookRecord>;
  IndexedKeys: TArray<string>;
  SourceKey: string;
  Series: TBookSeries;
  Publisher: string;
  Pending: array[0..ChunkSize - 1] of TPendingBook;
  PendingCount, BookCount, BookIndex: Integer;

  procedure CommitPending;
  var
    I: Integer;
    BulkActive: Boolean;
  begin
    if PendingCount = 0 then
      Exit;
    BulkActive := False;
    try
      // A completed chunk may wait while later files are read. Recheck each
      // physical source immediately before starting its write transaction.
      for I := 0 to PendingCount - 1 do
        if Pending[I].SourceKey <> FSource.GetSourceKey(Pending[I].SourceBook) then
          raise EReadError.Create(rstrIndexPublisherSeriesChanged);
      // Keep disk extraction and XML parsing outside the write transaction.
      FCollection.BeginBulkOperation;
      BulkActive := True;
      for I := 0 to PendingCount - 1 do
        FCollection.CompletePublisherSeriesIndex(Pending[I].BookKey,
          Pending[I].Series, Pending[I].SourceKey, Pending[I].Publisher,
          @Pending[I].SourceBook);
      FCollection.EndBulkOperation(True);
      BulkActive := False;
      FChangesCommitted := True;
      Inc(FIndexedCount, PendingCount);
      for I := 0 to PendingCount - 1 do
      begin
        Pending[I].Series := nil;
        Pending[I].Publisher := '';
        Pending[I].SourceBook.Clear;
      end;
      PendingCount := 0;
    except
      if BulkActive then
        FCollection.EndBulkOperation(False);
      raise;
    end;
  end;

begin
  PendingCount := 0;
  FProgressEngine.OnSetProgress := ReportIndexProgress;
  FSource := TPublisherSeriesSource.Create(
    function: Boolean
    begin
      Result := Canceled;
    end);
  try
    FReader := TFB2PublisherMetadataReader.Create;
    Iterator := FCollection.GetPublisherSeriesIndexIterator;
    FProgressEngine.BeginOperation(Iterator.RecordCount,
      rstrIndexPublisherSeriesProgress, rstrIndexPublisherSeriesProgress);
    while not Canceled do
    begin
      BookCount := 0;
      SetLength(Books, ChunkSize);
      SetLength(IndexedKeys, ChunkSize);
      while (BookCount < ChunkSize) and not Canceled and
        Iterator.Next(Books[BookCount], IndexedKeys[BookCount]) do
      begin
        Inc(BookCount);
      end;
      if BookCount = 0 then Break;
      SetLength(Books, BookCount);
      for BookIndex := 0 to BookCount - 1 do
      begin
        if Canceled then Break;
        FSource.SetUpcoming(Books, BookIndex);
        BookRecord := Books[BookIndex];
        if not (bpIsLocal in BookRecord.BookProps) or
           (BookRecord.GetBookFormat in [bfRaw, bfRawArchive]) or
           ((bpIsDeleted in BookRecord.BookProps) and (BookRecord.Size = 0)) then
          Inc(FSkippedCount)
        else
        begin
          SourceKey := FSource.GetSourceKey(BookRecord);
          if (IndexedKeys[BookIndex]=MANUAL_PUBLISHER_SERIES_KEY) or
            (not FForceRescan and (SourceKey<>'') and (SourceKey=IndexedKeys[BookIndex])) then
            Inc(FCachedCount)
          else if ReadPublisherSeries(BookRecord, Series, Publisher) then
          begin
            if Canceled then Break;
            // Never certify metadata if the underlying source changed mid-read.
            if (SourceKey <> '') and
               (SourceKey = FSource.GetSourceKey(BookRecord)) then
            begin
              Pending[PendingCount].BookKey := BookRecord.BookKey;
              Pending[PendingCount].Series := Series;
              Pending[PendingCount].SourceKey := SourceKey;
              Pending[PendingCount].Publisher := Publisher;
              Pending[PendingCount].SourceBook := BookRecord;
              Inc(PendingCount);
              if PendingCount = ChunkSize then
                CommitPending;
            end
            else
              ReportFailure(BookRecord, rstrIndexPublisherSeriesChanged);
          end;
        end;
        FProgressEngine.AddProgress;
      end;
    end;
    // Cancellation retains only metadata from completely parsed books.
    CommitPending;
    if Canceled then
      Teletype(rstrIndexPublisherSeriesCanceled);
    FCompleted := not Canceled;
    Teletype(Format(rstrIndexPublisherSeriesSummary,
      [FIndexedCount, FCachedCount, FSkippedCount, FFailedCount]));
    if FRecoveredCount > 0 then
      Teletype(Format(rstrIndexPublisherSeriesRecovered, [FRecoveredCount]));
  finally
    try
      if FErrorLog <> nil then
      begin
        try
          FErrorLog.WriteLine;
          FErrorLog.WriteLine(Format(rstrIndexPublisherSeriesSummary,
            [FIndexedCount, FCachedCount, FSkippedCount, FFailedCount]));
          if FRecoveredCount > 0 then
            FErrorLog.WriteLine(Format(rstrIndexPublisherSeriesRecovered, [FRecoveredCount]));
          if Canceled then
            FErrorLog.WriteLine(rstrIndexPublisherSeriesCanceled);
          if not FCompleted and not Canceled then
            FErrorLog.WriteLine('Обработка прервана ошибкой.');
        finally
          FreeAndNil(FErrorLog);
        end;
        Teletype(Format(rstrIndexPublisherSeriesLog, [FErrorLogFileName]));
      end;
    finally
      Iterator := nil;
      FArchiveOpenCount := FSource.ArchiveOpenCount;
      FBatchCount := FSource.BatchCount;
      FreeAndNil(FReader);
      FreeAndNil(FSource);
      FProgressEngine.EndOperation;
    end;
  end;
  FOperationSuccess := FCompleted;
end;

end.
