procedure WriteBookSavePlanChild;
var Options: TBookSendOptions; Books: TBookIdList; ComponentID, SourceFile: string; RequestedMode: Integer;
begin
 try
  Options:=Default(TBookSendOptions); Options.Folder:=ExtractFilePath(ParamStr(2))+'saved';
  Options.Mode:=emEpub; Options.KeepFB2EPUB:=ParamStr(4)<>'host'; Options.ExplicitFormat:=True;
  Options.ZipEachBook:=True; Options.FileNameTemplate:='[%s - ][%n - ]%t';
  Options.NameCollision:=bncReplace;
  Options.FolderTemplate:='%f\[%s]'; Options.ImageQuality:='maximum|auto|except=1,9-10'; Options.Grayscale:=True;
  Options.StopOnDamage:=True;
  Options.FillCatalogueMetadata:=True;
  ComponentID:='BookConverter'; SourceFile:=ParamStr(3);
  if SourceFile.StartsWith('--target=') then
  begin
    Require(TryStrToInt(SourceFile.Substring(9),RequestedMode) and
      ((RequestedMode=Ord(emTxt)) or (RequestedMode=Ord(emMobi)) or (RequestedMode=Ord(emAZW3)) or
        (RequestedMode=Ord(emKepub))),
      'Unexpected new save-plan target');
    SourceFile:='';
    Options.Mode:=TExportMode(RequestedMode); Options.KeepFB2EPUB:=False; Options.ZipEachBook:=False;
    if Options.Mode=emTxt then ComponentID:='BookProcessing'
    else if Options.Mode=emKepub then
    begin ComponentID:='KoboExport'; Options.ImageQuality:='economy'; end
    else ComponentID:='KindleExport';
  end;
  if SourceFile='' then
  begin
    Options.TemplateContext.CollectionID:=1;
    Options.TemplateContext.AuthorID:=17;
    SetLength(Books,2);
    for var I:=0 to High(Books) do
    begin
      Books[I].BookKey:=CreateBookKey(101+I,1); Books[I].HasExpectedIdentity:=True;
      Books[I].ExpectedLibID:='lib-Ё-'+IntToStr(I); Books[I].ExpectedPhysicalIdentity:='archive|member-'+IntToStr(I);
    end;
  end;
  StoreBookSaveContinuation(ParamStr(2),ComponentID,Options,Books,SourceFile);
  ArmBookSaveContinuation(ParamStr(2),ComponentID);
 except
   on E: Exception do
   begin TFile.WriteAllText(ParamStr(2)+'.producer-error.txt',E.ClassName+': '+E.Message,TEncoding.UTF8); raise; end;
 end;
end;

type
  TSaveHostResumeProbe = class
    Host: TfrmReaderHost;
    Probe: TUnifiedSendProbe;
    Timer: TTimer;
    Completed: Boolean;
    Failure: string;
    procedure Tick(Sender: TObject);
  end;

procedure TSaveHostResumeProbe.Tick(Sender: TObject);
var View: TfrmBuiltinReader;
begin
  View:=nil;
  for var I:=0 to Host.ComponentCount-1 do
    if Host.Components[I] is TfrmBuiltinReader then View:=TfrmBuiltinReader(Host.Components[I]);
  try
    Require(GetTickCount64<Probe.Deadline,'Reader host did not restore its Save As review');
    for var I:=0 to Screen.FormCount-1 do
      if (Screen.Forms[I] is TBookSendOptionsForm) and Screen.Forms[I].Visible then
      begin
        Require(Assigned(View) and View.Visible and not Host.Visible,
          'Restored save showed the empty launcher instead of the book');
        Require(TForm(Screen.Forms[I]).PopupParent=View,
          'Restored save dialog is not owned by the visible book');
        Probe.Tick(Sender); Exit;
      end;
    if Probe.Dialogs=0 then Exit;
    Require(Assigned(View),'Cancelling restored save closed the reading view');
    if not View.Ready or View.PageLoading then Exit;
    Require(View.BookText.Contains('HOST RESUME ORIGINAL TEXT'),
      'Reader host resumed saving a different book');
    Require((Probe.Dialogs=1) and (Probe.Failure=''),'Reader host repeated the restored review');
    Completed:=True;
  except
    on E: Exception do
    begin
      Failure:=E.ClassName+': '+E.Message;
      for var I:=0 to Screen.FormCount-1 do
        if Screen.Forms[I] is TBookSendOptionsForm then Screen.Forms[I].ModalResult:=mrCancel;
    end;
  end;
  Timer.Enabled:=False;
  if Assigned(View) then View.Close;
end;

procedure TestReaderSaveHostResume;
var Source, Hash, Command: string; Startup: TStartupInfo; Process: TProcessInformation;
  Code: Cardinal; Host: TfrmReaderHost; Driver: TSaveHostResumeProbe; Started: UInt64;
  SavedShowMain: Boolean;
begin
  RequireIsolatedRegression;
  Source:=Settings.AppPath+'host-resume.fb2';
  TFile.WriteAllText(Source,'<FictionBook><body><section><p>HOST RESUME ORIGINAL TEXT</p></section></body></FictionBook>',TEncoding.UTF8);
  Hash:=UpdateSHA256(Source);
  Startup:=Default(TStartupInfo); Startup.cb:=SizeOf(Startup);
  Command:='"'+ParamStr(0)+'" save-plan-producer "'+Settings.SettingsFileName+'" "'+Source+'" host';
  UniqueString(Command);
  Require(CreateProcess(PChar(ParamStr(0)),PChar(Command),nil,nil,False,CREATE_NO_WINDOW,nil,
    PChar(Settings.AppPath),Startup,Process),'Cannot create the previous reader save process');
  try
    Require(WaitForSingleObject(Process.hProcess,15000)=WAIT_OBJECT_0,'Previous reader save process did not exit');
    Require(GetExitCodeProcess(Process.hProcess,Code) and (Code=0),'Previous reader save process failed');
  finally CloseHandle(Process.hThread); CloseHandle(Process.hProcess); end;
  SavedShowMain:=Application.ShowMainForm;
  Host:=TfrmReaderHost.Create(nil); Driver:=TSaveHostResumeProbe.Create;
  Driver.Host:=Host; Driver.Probe:=TUnifiedSendProbe.Create;
  try
    Driver.Probe.Initial:=Default(TBookSendOptions);
    Driver.Probe.Initial.Mode:=emEpub; Driver.Probe.Initial.ExplicitFormat:=True;
    Driver.Probe.Initial.ZipEachBook:=True;
    Driver.Probe.Initial.NameCollision:=bncReplace;
    Driver.Probe.Initial.Folder:=ExtractFilePath(Settings.SettingsFileName)+'saved';
    Driver.Probe.Initial.FileNameTemplate:='[%s - ][%n - ]%t';
    Driver.Probe.Initial.FolderTemplate:='%f\[%s]';
    Driver.Probe.Initial.ImageQuality:='maximum|auto|except=1,9-10'; Driver.Probe.Initial.Grayscale:=True;
    Driver.Probe.Initial.StopOnDamage:=True;
    Driver.Probe.VerifyInitial:=True; Driver.Probe.Deadline:=GetTickCount64+20000;
    Driver.Timer:=TTimer.Create(nil); Driver.Timer.Interval:=50; Driver.Timer.OnTimer:=Driver.Tick;
    Host.OpenInitialFile(Source); Host.Show; Started:=GetTickCount64;
    repeat Application.ProcessMessages; CheckSynchronize(5); Sleep(5);
    until Driver.Completed or (Driver.Failure<>'') or (GetTickCount64-Started>25000);
    Require(Driver.Completed and (Driver.Failure=''),'Reader Save As host integration failed: '+Driver.Failure);
    Require(not FileExists(BookSaveContinuationFile(Settings.SettingsFileName)),
      'Reader host did not clear the consumed save review');
    Require(not DirectoryExists(Driver.Probe.Initial.Folder),'Review cancellation created output');
    Require(UpdateSHA256(Source)=Hash,'Reader save continuation changed the source book');
    Writeln('PASS actual reader host consumes restarted Save As once, restores options over visible book, cancels without output and preserves source');
  finally
    Driver.Timer.Free; Driver.Probe.Free; Driver.Free; Host.Free;
    Application.ShowMainForm:=SavedShowMain;
  end;
end;

procedure TestBookSaveContinuation;
var Name, Source, Token: string; Plan: TBookSaveContinuation; Options: TBookSendOptions;
  Books: TBookIdList; Startup: TStartupInfo; Process: TProcessInformation; Command: string;
  Code: Cardinal;
  procedure Child(const SourceFile: string = ''; Mode: TExportMode = emEpub);
  begin
    Startup:=Default(TStartupInfo); Startup.cb:=SizeOf(Startup);
    Process:=Default(TProcessInformation);
    Command:='"'+ParamStr(0)+'" save-plan-producer "'+Name+'"';
    if Mode<>emEpub then
    begin
      Require(SourceFile='','New target fixture expects catalogue rows');
      Command:=Command+' --target='+IntToStr(Ord(Mode));
    end
    else if SourceFile<>'' then Command:=Command+' "'+SourceFile+'"';
    UniqueString(Command);
    Require(CreateProcess(PChar(ParamStr(0)),PChar(Command),nil,nil,False,CREATE_NO_WINDOW,nil,
      PChar(Settings.AppPath),Startup,Process),'Cannot start save-plan producer');
    try
      Require(WaitForSingleObject(Process.hProcess,15000)=WAIT_OBJECT_0,'Save-plan producer did not exit');
      Require(GetExitCodeProcess(Process.hProcess,Code),'Cannot read producer exit code');
      if Code<>0 then
      begin
        var Details:='exit='+IntToStr(Code);
        if FileExists(Name+'.producer-error.txt') then Details:=TFile.ReadAllText(Name+'.producer-error.txt',TEncoding.UTF8);
        raise Exception.Create('Save-plan producer failed: '+Details);
      end;
    finally CloseHandle(Process.hThread); CloseHandle(Process.hProcess); end;
  end;
begin
  Name:=Settings.AppPath+'save-plan-test.ini';
  Options:=Default(TBookSendOptions); Options.Folder:=Settings.AppPath+'saved';
  Options.Mode:=emFB2Zip; Options.FileNameTemplate:='%t'; Options.ImageQuality:='original';
  SetLength(Books,1); Books[0].BookKey:=CreateBookKey(7,1); Books[0].HasExpectedIdentity:=True;
  Books[0].ExpectedLibID:='original-7';
  StoreBookSaveContinuation(Name,'BookConverter',Options,Books);
  ArmBookSaveContinuation(Name,'PDFium');
  Require(not FileExists(BookSaveContinuationFile(Name)+'.ready'),'Unrelated update armed a save plan');
  ArmBookSaveContinuation(Name,'BookConverter');
  Require(not TakeBookSaveContinuation(Name,Plan),'A live originating process lost ownership of its save plan');
  Child;
  Require(TakeBookSaveContinuation(Name,Plan),'Successor cannot reopen a completed producer plan');
  Token:=Plan.Token;
  Require((Length(Plan.Books)=2) and (Plan.Books[1].ExpectedLibID='lib-Ё-1') and
    (Plan.Books[1].BookKey.BookID=102) and Plan.Books[1].HasExpectedIdentity,
    'Save restart lost the remaining books or their identities');
  Require((Plan.Options.TemplateContext.CollectionID=1) and (Plan.Options.TemplateContext.AuthorID=17),
    'Save restart lost the originally selected author');
  Require(Plan.Options.KeepFB2EPUB and Plan.Options.ZipEachBook and (Plan.Options.NameCollision=bncReplace) and
    (Plan.Options.Mode=emEpub) and (Plan.Options.FolderTemplate='%f\[%s]') and
    (Plan.Options.ImageQuality='maximum|auto|except=1,9-10') and Plan.Options.Grayscale and
    Plan.Options.StopOnDamage and Plan.Options.FillCatalogueMetadata,
    'Save restart lost source policy, ZIP, folders, image or metadata controls');
  Require(not TakeBookSaveContinuation(Name,Plan),'Save restart can be consumed twice');
  ClearBookSaveContinuation(Name,'wrong-token');
  Require(FileExists(BookSaveContinuationFile(Name)),'Old dialog removed a newer save plan');
  ClearBookSaveContinuation(Name,Token);
  Require(not FileExists(BookSaveContinuationFile(Name)),'Completed save plan was retained');
  for var Mode in [emTxt,emMobi,emAZW3] do
  begin
    Child('',Mode);
    Require(TakeBookSaveContinuation(Name,Plan),'New export target lost its save continuation');
    Require((Plan.Options.Mode=Mode) and not Plan.Options.KeepFB2EPUB and not Plan.Options.ZipEachBook and
      (Length(Plan.Books)=2) and (Plan.Books[1].ExpectedLibID='lib-Ё-1') and
      (Plan.Options.FileNameTemplate='[%s - ][%n - ]%t') and
      (Plan.Options.ImageQuality='maximum|auto|except=1,9-10') and Plan.Options.Grayscale,
      'New-target continuation lost format, source identities, masks or image controls');
    if Mode=emTxt then Require(Plan.RequiredComponent='BookProcessing','TXT continuation requested unrelated module')
    else Require(Plan.RequiredComponent='KindleExport','Kindle continuation lost the required writer');
    Token:=Plan.Token;
    Require(not TakeBookSaveContinuation(Name,Plan),'New-target save continuation was consumed twice');
    ClearBookSaveContinuation(Name,Token);
  end;
  Writeln('PASS TXT MOBI AZW3 continuation crosses real producer successor boundary with exact options and required module');
  Source:=Settings.AppPath+'plan-source.fb2'; TFile.WriteAllText(Source,'source',TEncoding.UTF8);
  Child(Source); TFile.AppendAllText(Source,' changed',TEncoding.UTF8);
  var Failed:=False;
  try TakeBookSaveContinuation(Name,Plan); except on E: Exception do Failed:=E.Message.Contains('изменился'); end;
  Require(Failed,'Restart silently accepted a changed source file');
  Require(not FileExists(BookSaveContinuationFile(Name)+'.ready'),'Invalid source left an endlessly repeating restart prompt');
  Child;
  var Lines:=TFile.ReadAllLines(BookSaveContinuationFile(Name),TEncoding.UTF8);
  var Header:=TJSONObject.ParseJSONValue(Lines[0]) as TJSONObject;
  try
    Header.RemovePair('count').Free; Header.AddPair('count',TJSONNumber.Create(2000000000));
    Lines[0]:=Header.ToJSON;
  finally Header.Free; end;
  TFile.WriteAllLines(BookSaveContinuationFile(Name),Lines,TEncoding.UTF8);
  Failed:=False;
  try TakeBookSaveContinuation(Name,Plan); except on E: Exception do Failed:=E.Message.Contains('число'); end;
  Require(Failed,'Untrusted row count can allocate an unbounded save plan');
  Writeln('PASS save continuation exact Unicode options remaining identities one consumer live owner stale source unrelated update and bounded count');

  for var OldName in ['myhomelib2.ini','HomeLibReader.ini'] do
  begin
    Name:=Settings.AppPath+OldName;
    Child;
    var NewName:=Settings.AppPath+'HomeLibre.ini';
    if OldName='HomeLibReader.ini' then NewName:=Settings.AppPath+'HomeLibreReader.ini';
    Require(TakeBookSaveContinuation(NewName,Plan),'The renamed profile lost its armed export');
    ClearBookSaveContinuation(NewName,Plan.Token);
    Require(not FileExists(BookSaveContinuationFile(Name)),'The renamed profile left its completed export plan');
    Require(not TakeBookSaveContinuation(NewName,Plan),'The renamed profile replayed its completed export plan');
  end;
  Writeln('PASS both renamed settings profiles resume and clear their previous export plans');
end;

procedure TestArchivedKnownBookSaveEstimates;
var ArchiveName: string; Archive: TZipFile; Books: TArray<TBookRecord>;
  Choice: TBookSaveChoice; Items: TBookSaveEstimateItems; Probe: TUnifiedSendProbe;
  Options, Initial: TBookSendOptions;
begin
  RequireIsolatedRegression;
  ArchiveName:=Settings.AppPath+'known-copy-size.zip';
  TFile.WriteAllText(Settings.AppPath+'known-size.fb2',StringOfChar('F',2048),TEncoding.UTF8);
  TFile.WriteAllText(Settings.AppPath+'known-size.pdf','%PDF-1.4 '+StringOfChar('P',4096),TEncoding.ASCII);
  Archive:=TZipFile.Create;
  try
    Archive.Open(ArchiveName,zmWrite);
    Archive.Add(Settings.AppPath+'known-size.fb2','nested/book.fb2');
    Archive.Add(Settings.AppPath+'known-size.pdf','nested/book.pdf');
  finally Archive.Free; end;
  Books:=[FileBook(Settings.AppPath+'known-size.fb2'),FileBook(Settings.AppPath+'known-size.pdf')];
  for var I:=0 to High(Books) do
  begin
    Books[I].CollectionRoot:=Settings.AppPath; Books[I].Folder:='known-copy-size.zip';
    Books[I].FileName:='nested/book'; Books[I].Size:=TFile.GetSize(Settings.AppPath+'known-size'+Books[I].FileExt);
  end;
  Choice:=BookSaveChoices(['fb2','pdf'])[0]; Items:=KnownBookSaveEstimates(Books,Choice);
  Require((Items[0].Options.OutputBytes[0,0]=Books[0].Size) and Items[0].CatalogueSize and
    (Items[0].Options.OutputBytes[0,1]=0),'ZIP copy size missing or image optimization size invented');
  Require((Items[1].Options.OutputBytes[0,BOOK_QUALITY_NONE]=Books[1].Size) and Items[1].CatalogueSize,
    'Unchanged archived PDF does not retain its known size for all image choices');
  var Hash:=UpdateSHA256(ArchiveName);
  Probe:=TUnifiedSendProbe.Create;
  try
    Probe.ExpectedKnownSizes:=[Books[0].Size,Books[1].Size]; Probe.Deadline:=GetTickCount64+10000;
    Probe.Timer:=TTimer.Create(nil); Probe.Timer.Interval:=50; Probe.Timer.OnTimer:=Probe.Tick;
    Initial:=Default(TBookSendOptions); Initial.KeepSourceFormat:=True; Initial.Mode:=emFB2;
    Initial.Folder:=Settings.AppPath; Initial.FileNameTemplate:='%t'; Initial.ImageQuality:='original';
    Require(not ChooseBookSendOptions(2,Settings.AppPath,emFB2,Options,True,Books,@Initial),
      'Known-size dialog cancellation started a save');
    Require((Probe.Dialogs=1) and (Probe.Failure=''),'Known-size dialog was not checked');
  finally Probe.Timer.Free; Probe.Free; end;
  var Original:=Books[0]; Books[0].Size:=0; Items:=KnownBookSaveEstimates(Books,Choice);
  Require(Items[0].Options.OutputBytes[0,0]=0,'Missing catalogue size was invented');
  Books[0]:=Original; Books[0].Folder:='missing-known-copy-size.zip';
  Items:=KnownBookSaveEstimates(Books,Choice);
  Require(Items[0].Options.OutputBytes[0,0]=0,'Missing ZIP archive reported a locally available copy size');
  TFile.Copy(ArchiveName,ChangeFileExt(ArchiveName,'.7z'));
  Books[0]:=Original; Books[0].Folder:='known-copy-size.7z';
  Items:=KnownBookSaveEstimates(Books,Choice);
  Require(Items[0].Options.OutputBytes[0,0]=0,'FLibrary reconstruction was estimated from the index alone');
  Choice.KeepOriginal:=False; Choice.KeepFB2EPUB:=False; Choice.Mode:=emEpub;
  Books[0]:=Original; Items:=KnownBookSaveEstimates(Books,Choice);
  Require(Items[0].Options.OutputBytes[0,0]=0,'Conversion incorrectly reused original ZIP member size');
  Choice.Mode:=emFB2Zip; Items:=KnownBookSaveEstimates(Books,Choice);
  Require((Items[0].Options.OutputBytes[0,0]=Books[0].Size) and
    (Items[0].Options.ZipOutputBytes[0,0]=0),'ZIP wrapping size was invented before compression');
  Require(UpdateSHA256(ArchiveName)=Hash,'Known-size dialog changed the source archive');
  Writeln('PASS known ZIP copy sizes appear in the normal Save As dialog without extraction or guessed conversion output');
end;

procedure TestBookSaveEstimates;
const XML='<?xml version="1.0" encoding="utf-8"?><FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">'+
  '<description><title-info><book-title>Оценка Ё</book-title><lang>ru</lang></title-info></description>'+
  '<body><section><p>Полный текст для сохранения и проверки размера.</p></section></body></FictionBook>';
var Source, Opaque, Status: string; Books: TArray<TBookRecord>; Choice: TBookSaveChoice;
  Thread: TBookSendEstimateThread; Items: TBookSaveEstimateItems; Revision: Integer; Complete: Boolean;
  procedure WaitForEstimate;
  var Deadline: UInt64;
  begin
    Deadline:=GetTickCount64+45000; Revision:=-1; Complete:=False; Thread.Start;
    repeat
      Application.ProcessMessages; Thread.Poll(Revision,Items,Status,Complete);
      if GetTickCount64>Deadline then begin Thread.Terminate; raise Exception.Create('Save estimate did not finish: '+Status); end;
      if not Complete then Sleep(10);
    until Complete;
    Require(not Assigned(Thread.FatalException),'Size worker raised an unexpected error');
  end;
begin
  Source:=Settings.AppPath+'estimate-source.fb2'; Opaque:=Settings.AppPath+'estimate-source.pdf';
  TFile.WriteAllText(Source,XML,TEncoding.UTF8); TFile.WriteAllText(Opaque,'%PDF-1.4 copy-only',TEncoding.ASCII);
  Books:=[FileBook(Source),FileBook(Opaque)]; Choice:=BookSaveChoices(['fb2','pdf'])[0];
  Items:=KnownBookSaveEstimates(Books,Choice);
  Require((Items[0].Options.OutputBytes[0,0]=TFile.GetSize(Source)) and
    (Items[0].Options.OutputBytes[0,1]=0),'Initial FB2 estimate invents compressed output size');
  Require(Items[1].Options.OutputBytes[0,BOOK_QUALITY_NONE]=TFile.GetSize(Opaque),'Opaque original does not show its known copy size');
  var Hash:=UpdateSHA256(Source);
  Thread:=TBookSendEstimateThread.Create(Books,Choice,Settings.AppPath,Settings.TempPath);
  try
    WaitForEstimate;
    Require((Length(Items)=2) and Items[0].Completed and (Items[0].ErrorText=''),Status+' '+Items[0].ErrorText);
    Require(Items[0].Options.OutputBytes[0,0]=TFile.GetSize(Source),'Estimate lost exact original FB2 size');
    for var Quality:=0 to High(BOOK_IMAGE_PROFILES) do
    begin
      Require(Items[0].Options.OutputBytes[0,Quality]>0,'A no-image text book has no mode estimate');
      Require(Items[0].Options.ZipOutputBytes[0,Quality]>0,'ZIP output is not estimated');
    end;
    Require((Items[1].ErrorText='') and (Items[1].Options.ZipOutputBytes[0,0]>0),'Native opaque ZIP estimate requested conversion');
  finally Thread.Free; end;
  Thread:=TBookSendEstimateThread.Create([Books[0]],Choice,Settings.AppPath+'no-converter\',Settings.TempPath);
  try
    WaitForEstimate;
    Require((Items[0].RequiredComponent='BookProcessing') and (Items[0].ErrorText<>''),
      'Unavailable size module was presented as a successful estimate');
  finally Thread.Free; end;
  Thread:=TBookSendEstimateThread.Create(Books,Choice,Settings.AppPath,Settings.TempPath);
  try Thread.Terminate; WaitForEstimate; Require(not Items[0].Completed,'Cancelled estimate reported completion');
  finally Thread.Free; end;
  var TextOutput:=(Settings.TempPath+'long-').PadRight(270,'x')+'.txt';
  var TextSource:=TFileStream.Create(Source,fmOpenRead or fmShareDenyWrite);
  try
    ConvertToTxt(TextOutput,enUTF8,TextSource);
    Require(TFile.ReadAllText(BookOutputPath(TextOutput),TEncoding.UTF8).Contains('Полный текст'),
      'TXT export with a long output path lost its content');
    var Refused:=False;
    try ConvertToTxt(TextOutput,enUTF8,TextSource); except on EInOutError do Refused:=True; end;
    Require(Refused and (TextSource.Position=0),'TXT overwrote a long output path or changed the source position');
  finally TextSource.Free; TFile.Delete(BookOutputPath(TextOutput)); end;
  Writeln('PASS TXT export with a long output path and collision protection');
  Require(UpdateSHA256(Source)=Hash,'Size estimation changed source bytes');
  Writeln('PASS save estimate known bytes four modes native ZIP unavailable module cancellation and unchanged source');
end;

procedure TestRestoredSaveOptions;
var Probe: TUnifiedSendProbe; Options: TBookSendOptions;
begin
  Probe:=TUnifiedSendProbe.Create;
  try
    Probe.Initial:=Default(TBookSendOptions); Probe.Initial.Mode:=emEpub;
    Probe.Initial.KeepFB2EPUB:=True; Probe.Initial.ZipEachBook:=True;
    Probe.Initial.NameCollision:=bncReplace;
    Probe.Initial.Folder:=Settings.AppPath+'restored destination ё';
    Probe.Initial.FileNameTemplate:='[%n - ]%t'; Probe.Initial.FolderTemplate:='%f\[%s]';
    Probe.Initial.ImageQuality:='economy|auto|except=1,9-10';
    Probe.VerifyInitial:=True; Probe.Deadline:=GetTickCount64+10000;
    Probe.Timer:=TTimer.Create(nil); Probe.Timer.Interval:=50; Probe.Timer.OnTimer:=Probe.Tick;
    Require(not ChooseBookSendOptions(2,'C:\wrong-fallback',emFB2,Options,True,
      [FileBook(Settings.AppPath+'estimate-source.fb2'),FileBook(Settings.AppPath+'estimate-source.pdf')],@Probe.Initial),
      'Cancelled restored options started a save');
    Require((Probe.Dialogs=1) and (Probe.Failure=''),'Restored save options did not appear');
    Probe.Initial.Mode:=emFB2Zip; Probe.Initial.KeepSourceFormat:=True; Probe.Initial.KeepFB2EPUB:=False;
    Probe.Initial.ZipEachBook:=False; Probe.Dialogs:=0; Probe.Deadline:=GetTickCount64+10000;
    Require(not ChooseBookSendOptions(1,'C:\wrong-fallback',emFB2,Options,True,
      [FileBook(Settings.AppPath+'estimate-source.fb2')],@Probe.Initial),
      'Cancelling the restored explicit FB2 ZIP choice started a save');
    Require((Probe.Dialogs=1) and (Probe.Failure=''),'Restored FB2 ZIP choice did not appear');
  finally Probe.Timer.Free; Probe.Free; end;
  Writeln('PASS restored Save As dialog keeps mixed policy image quality ZIP masks path and scan exclusions');
end;

procedure TestCatalogueMetadataSave;
const SourceTitle='Title in the file'; CatalogueAuthor='Author in the catalogue';
var Probe: TUnifiedSendProbe; Book: TBookRecord; Options: TBookSendOptions;
  Source, SourceHash, Required, Destination: string; SavedLayout: Integer;
  Results: TBookExportResults; Zip: TZipFile; Data: TBytes;
  procedure Choose(HasCatalogue, Checked: Boolean);
  begin
    Probe.InspectCatalogueOption:=
      procedure(Dialog: TBookSendOptionsForm)
      begin
        var Control:=Dialog.FindComponent('SaveFillCatalogueMetadata') as TCheckBox;
        var Formats:=Dialog.FindComponent('SendFormat') as TComboBox;
        Formats.ItemIndex:=0; Formats.OnChange(Formats);
        Require(not Control.Visible,'Metadata control shown for a source copy');
        var Recovery:=Dialog.FindComponent('SaveRestoreDamaged') as TCheckBox;
        Require(Assigned(Recovery) and Recovery.Visible and Recovery.Checked,'Recovery must default to on');
        var More:=Dialog.FindComponent('SaveMoreFormats') as TCheckBox;
        More.Checked:=True;
        for var Caption in TArray<string>.Create('Преобразовать в FB2','Преобразовать в FB2 в ZIP',
          'Преобразовать в EPUB 2','Преобразовать в EPUB 3','Преобразовать в MOBI — для старых Kindle',
          'Преобразовать в AZW3 (KF8) — Kindle по USB','Преобразовать в KFX — для совместимых Kindle',
          'Преобразовать в KEPUB — для Kobo','Преобразовать в PDF','Преобразовать в Markdown',
          'Преобразовать в TXT — только текст') do
        begin
          Formats.ItemIndex:=Formats.Items.IndexOf(Caption);
          // A homogeneous FB2 selection offers a copy for those two choices.
          if (Formats.ItemIndex<0) and Caption.StartsWith('Преобразовать в FB2') then Continue;
          Require(Formats.ItemIndex>=0,'Missing export choice: '+Caption);
          Formats.OnChange(Formats);
          Require(Control.Visible=(HasCatalogue and not Caption.Contains('в TXT ')),
            'Metadata control visibility for '+Caption);
          Require(Recovery.Visible and Recovery.Checked,'Recovery setting is unavailable for '+Caption);
        end;
        Formats.ItemIndex:=Formats.Items.IndexOf('Преобразовать в EPUB');
        Require(Formats.ItemIndex>=0,'EPUB conversion is unavailable');
        Formats.OnChange(Formats);
        Require(Control.Visible=HasCatalogue,'Metadata control visibility does not match the book origin');
        if HasCatalogue then
        begin
          Require(Control.Checked and Control.Enabled,'Catalogue fallback is not initially available and checked');
          Control.Checked:=Checked;
        end;
        (Dialog.FindComponent('SendDestination') as TEdit).Text:=Destination;
        (Dialog.FindComponent('SaveNameTemplate') as TEdit).Text:='%t';
        (Dialog.FindComponent('SendBooks') as TButton).Click;
      end;
    Probe.Deadline:=GetTickCount64+10000; Probe.Timer.Enabled:=True;
    try Require(ChooseBookSendOptions(1,Destination,emEpub,Options,False,[Book],nil,'','',HasCatalogue),
      'Could not accept export settings');
    finally Probe.Timer.Enabled:=False; Probe.InspectCatalogueOption:=nil; end;
    Require(Options.FillCatalogueMetadata=(HasCatalogue and Checked),'Export lost the user metadata choice');
  end;
begin
  RequireIsolatedRegression;
  Source:=Settings.AppPath+'metadata-choice.fb2';
  TFile.WriteAllText(Source,'<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description>'+
    '<title-info><genre>sf</genre><author><nickname>Не указан</nickname></author><book-title>'+SourceTitle+
    '</book-title><lang>und</lang></title-info></description>'+
    '<body><section><p>Text of the book.</p></section></body></FictionBook>',TEncoding.UTF8);
  SourceHash:=UpdateSHA256(Source);
  Book:=FileBook(Source); Book.Title:='Title in the catalogue'; Book.Lang:='ru';
  TAuthorsHelper.Add(Book.Authors,CatalogueAuthor,'','');
  TAuthorsHelper.Add(Book.Authors,'Second author in the catalogue','','');
  Book.Annotation:='Annotation in the catalogue';
  Book.KeyWords:='First keyword; second keyword';
  Book.Translators:='First translator; Second translator';
  Book.Publisher:='Publisher in the catalogue';
  Book.City:='City in the catalogue';
  Book.PubYear:=2024; Book.ISBN:='9781234567897';
  Book.Series:='Book series in the catalogue'; Book.SeriesID:=1; Book.SeqNumber:=7;
  TSeriesHelper.Add(Book.PublisherSeries,2,'Publisher series in the catalogue',9,True);
  var ReaderBook:=Book;
  ReaderBook.Annotation:=StringOfChar('Б',70000);
  ReaderBook.ExportCatalogueMetadata:=BookSaveCatalogueData(ReaderBook);
  var ReaderRequest:=CreateReaderSession(Settings.DataDir,ReaderBook,'metadata-fixture',
    ResolveReaderSettingsFile(Settings.DataDir));
  Require(ReaderRequest.Book.ExportCatalogueMetadata=ReaderBook.ExportCatalogueMetadata,
    'Isolated reader session lost catalogue metadata or its long annotation');
  Probe:=TUnifiedSendProbe.Create; SavedLayout:=Settings.SaveAsLayout; Settings.SaveAsLayout:=0;
  try
    Probe.Timer:=TTimer.Create(nil); Probe.Timer.Enabled:=False;
    Probe.Timer.Interval:=50; Probe.Timer.OnTimer:=Probe.Tick;
    Destination:=Settings.AppPath+'metadata-standalone'; ForceDirectories(Destination);
    Choose(False,False);
    for var Checked in [False,True] do
    begin
      Destination:=Settings.AppPath+'metadata-output-'+IntToStr(Ord(Checked)); ForceDirectories(Destination);
      Choose(True,Checked);
      Results:=SaveFileBook(Book,Options,Required);
      Require((Required='') and (Length(Results)=1),'Metadata test could not export a book: '+Required);
      Require(Results[0].State=besSucceeded,Results[0].ErrorText);
      Zip:=TZipFile.Create;
      try
        Zip.Open(Results[0].OutputFile,zmRead); Zip.Read('OEBPS/package.opf',Data);
        var PackageText:=TEncoding.UTF8.GetString(Data);
        Require(PackageText.Contains('>'+SourceTitle+'<'),'Catalogue title replaced embedded title');
        Require((PackageText.Contains('>'+CatalogueAuthor+'<')=Checked) and
          (PackageText.Contains('<dc:language>ru</dc:language>')=Checked),
          'Exported author or language did not respect the metadata checkbox');
        for var Value in TArray<string>.Create('Second author in the catalogue',
          'Annotation in the catalogue','First keyword; second keyword','First translator',
          'Second translator','Publisher in the catalogue','City in the catalogue',
          '>2024<','9781234567897','Book series in the catalogue','Publisher series in the catalogue') do
          Require(PackageText.Contains(Value)=Checked,'Exported field ignored the checkbox: '+Value);
        Require(PackageText.Contains('>sf<'),'Original genre was lost');
      finally Zip.Free; end;
    end;
    Require(UpdateSHA256(Source)=SourceHash,'Export modified the source book');
    Source:=Settings.AppPath+'truncated-cover.fb2';
    TFile.WriteAllText(Source,'<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0" '+
      'xmlns:l="http://www.w3.org/1999/xlink"><description><title-info><genre>sf</genre>'+
      '<author><nickname>Fixture</nickname></author><book-title>Recovery</book-title>'+
      '<coverpage><image l:href="#cover"/></coverpage><lang>ru</lang></title-info></description>'+
      '<body><section><p>Text remains available.</p></section></body>'+
      '<binary id="cover" content-type="image/jpeg">AA',TEncoding.UTF8);
    SourceHash:=UpdateSHA256(Source);
    Book:=FileBook(Source);
    Options:=Default(TBookSendOptions); Options.KeepSourceFormat:=True;
    Options.ImageQuality:='original'; Options.FileNameTemplate:='%t';
    Probe.Messages:=TStringList.Create;
    Probe.SavedModal:=Application.OnModalBegin; Application.OnModalBegin:=Probe.ModalBegin;
    try
    for var Pass:=0 to 3 do
    begin
      Options.Folder:=Settings.AppPath+'source-recovery-'+IntToStr(Pass);
      ForceDirectories(Options.Folder);
      Options.StopOnDamage:=Pass=0;
      if Pass=3 then Options.Mode:=emFB2Zip;
      if Pass=1 then Probe.PartialDecision:=mrCancel else Probe.PartialDecision:=mrOk;
      Probe.PartialNotices:=nil;
      Probe.Deadline:=GetTickCount64+15000; Probe.Timer.Enabled:=True;
      try Results:=SaveFileBook(Book,Options,Required);
      finally Probe.Timer.Enabled:=False; end;
      Require((Required='') and (Length(Results)=1),'Could not save an original FB2: '+Required);
      if Pass<2 then
      begin
        Require((Results[0].State<>besSucceeded) and (Length(TDirectory.GetFiles(Options.Folder))=0),
          'Disabled or declined recovery published a book');
        Require(Length(Probe.PartialNotices)=Pass,'Unexpected recovery confirmation');
      end
      else
      begin
        Require(Results[0].State=besSucceeded,Results[0].ErrorText);
        var Restored: string;
        if Pass=3 then
        begin
          Zip:=TZipFile.Create;
          try
            Zip.Open(Results[0].OutputFile,zmRead);
            Require((Zip.FileCount=1) and Zip.FileNames[0].EndsWith('.fb2'),'Recovered copy is not packaged as FB2');
            Zip.Read(0,Data);
            Restored:=TEncoding.UTF8.GetString(Data);
          finally Zip.Free; end;
        end
        else Restored:=TFile.ReadAllText(Results[0].OutputFile,TEncoding.UTF8);
        Require((Length(Probe.PartialNotices)=1) and Restored.Contains('Text remains available.') and
          Restored.Contains('Повреждённая обложка пропущена'),
          'Original-format export lost the text or the marker for the damaged cover');
      end;
    end;
    Require(UpdateSHA256(Source)=SourceHash,'Recovery changed the source FB2');
    Writeln('PASS unified recovery confirms original-format FB2 cover recovery and preserves the source');

    Source:=Settings.AppPath+'missing-chapter.epub';
    Zip:=TZipFile.Create;
    try
      Zip.Open(Source,zmWrite);
      Zip.Add(TEncoding.ASCII.GetBytes('application/epub+zip'),'mimetype',zcStored);
      Zip.Add(TEncoding.UTF8.GetBytes('<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'+
        '<rootfiles><rootfile full-path="package.opf" media-type="application/oebps-package+xml"/></rootfiles></container>'),
        'META-INF/container.xml');
      Zip.Add(TEncoding.UTF8.GetBytes('<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">'+
        '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">fixture</dc:identifier>'+
        '<dc:title>Recovery in EPUB</dc:title><dc:language>en</dc:language></metadata><manifest>'+
        '<item id="good" href="good.xhtml" media-type="application/xhtml+xml"/>'+
        '<item id="lost" href="lost.xhtml" media-type="application/xhtml+xml"/></manifest>'+
        '<spine><itemref idref="good"/><itemref idref="lost"/></spine></package>'),'package.opf');
      Zip.Add(TEncoding.UTF8.GetBytes('<html xmlns="http://www.w3.org/1999/xhtml"><head><title>Fixture</title></head>'+
        '<body><p>The good chapter remains.</p></body></html>'),'good.xhtml');
    finally Zip.Free; end;
    SourceHash:=UpdateSHA256(Source);
    Book:=FileBook(Source);
    Options.Mode:=emEpub; Options.Folder:=Settings.AppPath+'epub-source-recovery';
    ForceDirectories(Options.Folder);
    Probe.PartialNotices:=nil;
    Probe.Deadline:=GetTickCount64+15000; Probe.Timer.Enabled:=True;
    try Results:=SaveFileBook(Book,Options,Required);
    finally Probe.Timer.Enabled:=False; end;
    Require((Required='') and (Length(Results)=1) and (Results[0].State=besSucceeded),
      'Original-format EPUB recovery did not save a book');
    Zip:=TZipFile.Create;
    try
      Zip.Open(Results[0].OutputFile,zmRead);
      Zip.Read('good.xhtml',Data);
      Require(TEncoding.UTF8.GetString(Data).Contains('The good chapter remains.'),'Recovered EPUB lost a readable chapter');
      Zip.Read('lost.xhtml',Data);
      Require(TEncoding.UTF8.GetString(Data).Contains('отсутствует раздел') and (Length(Probe.PartialNotices)=1),
        'Recovered EPUB did not mark and report the missing chapter');
    finally Zip.Free; end;
    Require(UpdateSHA256(Source)=SourceHash,'Recovery changed the source EPUB');
    Writeln('PASS unified recovery confirms original-format EPUB recovery and marks the missing chapter');
    finally Application.OnModalBegin:=Probe.SavedModal; Probe.Messages.Free; end;
  finally Settings.SaveAsLayout:=SavedLayout; Probe.Timer.Free; Probe.Free; end;
  Writeln('PASS catalogue metadata checkbox controls exported fields and stays hidden for standalone files and copies');
end;

procedure TestCompactSavePrompt;
var Server: TUpdateProposalServer; Dialog: TOptionalUpdateForm; Small: TForm; Started: UInt64;
  Releases: TComponentReleases; SavedDark: Boolean;
begin
  Server:=TUpdateProposalServer.Create; Dialog:=TOptionalUpdateForm.CreateForHead(Server.HeadURL);
  SavedDark:=MHLThemeDark;
  try
    Dialog.RequestComponent('DocSharp','Для сохранения выбранных книг нужен модуль DOC.',True);
    Started:=GetTickCount64;
    while not (Dialog.FindComponent('UpdateCheckComponents') as TButton).Enabled do
    begin
      Application.ProcessMessages; CheckSynchronize(2); Sleep(5);
      Require(GetTickCount64-Started<10000,'Compact module check did not finish');
    end;
    Releases:=Default(TComponentReleases);
    for var I:=Low(UPDATE_COMPONENTS) to High(UPDATE_COMPONENTS) do if UPDATE_COMPONENTS[I].ID='DocSharp' then
    begin
      Releases[I].ComponentID:='DocSharp'; Releases[I].ComponentVersion:='99.0';
      Releases[I].DownloadURL:='https://example.invalid/never-downloaded.zip';
      Releases[I].Size:=12345678; Releases[I].SHA256:=StringOfChar('a',64);
    end;
    Dialog.ComponentsReceived(Releases,True,''); Application.ProcessMessages;
    Small:=Dialog.FindComponent('OptionalComponentPrompt') as TForm;
    Require(Assigned(Small) and Small.Visible and not Dialog.Visible,'Operation exposed the full updater');
    Require((Dialog.DownloadID='') and TButton(Small.FindComponent('ComponentPromptDownload')).Enabled,
      'Compact prompt downloaded without a click or offers no action');
    Require(Pos('сохранения',TMemo(Small.FindComponent('ComponentPromptReason')).Text)>0,
      'Compact prompt lost the reason for the module');
    var ReasonText: string := TMemo(Small.FindComponent('ComponentPromptReason')).Text;
    Require((Pos('DocSharp',ReasonText)>0) and (Pos('DOC',ReasonText)>0) and
      (Pos('PPT',ReasonText)>0) and (Pos('XLS',ReasonText)>0),
      'Compact prompt omits the named source reader engine');
    Require(Assigned(Small.FindComponent('ComponentPromptBytes')) and
      (string(TLabel(Small.FindComponent('ComponentPromptBytes')).Caption)<>''),'Compact prompt omits download size');
    for var Dark in [False,True] do for var PPI in [96,144,192] do
    begin
      SetMHLTheme(Dark); Small.ScaleForPPI(PPI); Application.ProcessMessages;
      for var I:=0 to Small.ControlCount-1 do
      begin
        var Control:=Small.Controls[I]; if not Control.Visible then Continue;
        Require((Control.Left>=0) and (Control.Top>=0) and
          (Control.Left+Control.Width<=Small.ClientWidth) and
          (Control.Top+Control.Height<=Small.ClientHeight),'Compact prompt control is clipped');
      end;
    end;
    TButton(Small.FindComponent('ComponentPromptCancel')).Click; Application.ProcessMessages;
    Require(not Small.Visible and (Dialog.DownloadID=''),'Declining module prompt started a download');
    Dialog.UseFullWindow;
    Require(not Assigned(Dialog.FindComponent('OptionalComponentPrompt')),'Manual updater retained the compact prompt');
    Writeln('PASS compact save module prompt reason size explicit action cancel and hidden full updater at 96 144 192 DPI');
  finally SetMHLTheme(SavedDark); Dialog.Free; Server.Free; end;
end;

procedure TestRealMixedBookSaving;
var Root, Required, Status: string; Books: TArray<TBookRecord>; Hashes: TArray<string>;
  Options: TBookSendOptions; Results: TBookExportResults; Probe: TUnifiedSendProbe;
  Choice: TBookSaveChoice; Thread: TBookSendEstimateThread; Items: TBookSaveEstimateItems;
  Revision: Integer; Complete: Boolean; Deadline: UInt64;
  function WithoutSpace(const Value: string): string;
  begin Result:=Value.Replace(' ','').Replace(#9,'').Replace(#13,'').Replace(#10,'').Replace(#$00A0,''); end;
  procedure Run(const Name: string; Mode: TExportMode; Keep, Prefer, Zipped: Boolean);
  var Expected, Target: string; Document: TReaderDocument; Archive: TZipFile; Bytes: TBytes;
  begin
    Options:=Default(TBookSendOptions); Options.Folder:=TPath.Combine(Root,Name);
    ForceDirectories(Options.Folder); Options.Mode:=Mode; Options.KeepSourceFormat:=Keep;
    Options.KeepFB2EPUB:=Prefer; Options.ExplicitFormat:=not Keep;
    Options.ImageQuality:='original'; Options.ZipEachBook:=Zipped;
    // Distinct source formats deliberately share a basename in this fixture.
    // Name-collision prompting is exercised separately by export-path-feedback.
    Options.NameCollision:=bncKeepBoth;
    Probe.Deadline:=GetTickCount64+120000; Probe.Messages.Clear; Probe.Worker:=nil;
    Probe.Timer.Enabled:=True;
    try Results:=SaveFileBooks(Books,Options,Required);
    finally Probe.Timer.Enabled:=False; Probe.Worker:=nil; end;
    Require((Required='') and (Probe.Failure=''),Name+': '+Required+Probe.Failure);
    Require(Length(Results)=Length(Books),Name+': mixed results incomplete');
    for var I:=0 to High(Results) do
    begin
      Require(Results[I].State=besSucceeded,Name+': '+Results[I].ErrorText+Probe.Messages.Text);
      Expected:=BookSaveTargetExtension(Books[I].FileExt,Mode,Keep,Prefer);
      Target:=Results[I].OutputFile;
      if BookSaveZipsTarget(Expected,Mode,Zipped) then
      begin
        Archive:=TZipFile.Create;
        try
          Archive.Open(Target,zmRead);
          Require((Archive.FileCount=1) and SameText(ExtractFileExt(Archive.FileNames[0]),Expected),
            Name+': wrong format inside ZIP');
          Archive.Read(Archive.FileNames[0],Bytes);
        finally Archive.Free; end;
        Target:=TPath.Combine(Options.Folder,'check-'+IntToStr(I)+Expected);
        TFile.WriteAllBytes(Target,Bytes);
      end;
      Require(SameText(ExtractFileExt(Target),Expected),Name+': changed requested format');
      if SameText(Books[I].FileExt,Expected) then
        Require(UpdateSHA256(Target)=Hashes[I],Name+': matching format was converted unnecessarily');
      if (Expected='.fb2') or (Expected='.epub') then
      begin
        Document:=TReaderDocument.Create;
        try
          Document.Load(Target);
          Require((Length(Trim(Document.PlainText))>0) or (Document.ImageCount>0),Name+': empty result');
          if I<=1 then Require(Document.PlainText.Contains('Full text, final sentence. Ё, Україна, 中文.'),
            Name+': Unicode text was lost');
          // The guide's OCR page contains text only. It must remain readable;
          // the independent scan variant below must retain the entire image.
          if I=6 then
          begin
            var Reference:=TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Root,'doc-reference.json'),TEncoding.UTF8)) as TJSONObject;
            try
              var Paragraphs:=Reference.GetValue<TJSONArray>('paragraphs');
              Require(Paragraphs.Count>0,'Real DOC has no decoded body reference');
              var Actual:=WithoutSpace(Document.PlainText); var Offset:=1;
              for var Paragraph in Paragraphs do
              begin
                var Needle:=WithoutSpace(Paragraph.Value); var Found:=Pos(Needle,Actual,Offset);
                Require(Found>0,Name+': real DOC paragraph missing or out of order'); Offset:=Found+Length(Needle);
              end;
              Require(Document.ImageCount>=Reference.GetValue<Integer>('images'),Name+': DOC image was lost');
            finally Reference.Free; end;
          end
          else if I=3 then Require(Document.PlainText.Contains('knowledge'),Name+': DjVu OCR text was lost')
          else Require(Document.ImageCount>0,Name+' '+Books[I].FileExt+': source illustration/page was lost');
        finally Document.Free; end;
      end;
      Require(UpdateSHA256(Books[I].GetBookFileName)=Hashes[I],Name+': changed source book');
    end;
    Writeln('PASS real mixed save ',Name,' book_count=',Length(Books)); Flush(Output);
  end;
  procedure RunEstimate(const Sources: TArray<TBookRecord>; BudgetMilliseconds: Cardinal = 0; Grayscale: Boolean = False);
  begin
    Thread:=TBookSendEstimateThread.Create(Sources,Choice,Settings.AppPath,Settings.TempPath,Grayscale,BudgetMilliseconds);
    try
      Revision:=-1; Complete:=False; Deadline:=GetTickCount64+120000; Thread.Start;
      repeat
        Application.ProcessMessages; Thread.Poll(Revision,Items,Status,Complete);
        if GetTickCount64>Deadline then begin Thread.Terminate; raise Exception.Create('Mixed estimate timeout: '+Status); end;
        if not Complete then Sleep(10);
      until Complete;
      Require(Length(Items)=Length(Sources),'Mixed estimate lost a book');
    finally Thread.Free; end;
  end;
  procedure TextLayerCases;
  var SavedEncoding: TTXTEncoding;
  begin
    SavedEncoding:=Settings.TXTEncoding; Settings.TXTEncoding:=enUTF8;
    try
      Choice:=Default(TBookSaveChoice); Choice.Mode:=emTxt;
      RunEstimate(Books);
      Options:=Default(TBookSendOptions); Options.Mode:=emTxt; Options.ExplicitFormat:=True;
      Options.Folder:=TPath.Combine(Root,'mixed-text'); Options.ImageQuality:='original';
      Options.FileNameTemplate:='%t'; Options.NameCollision:=bncKeepBoth;
      ForceDirectories(Options.Folder);
      Probe.Deadline:=GetTickCount64+120000; Probe.Messages.Clear; Probe.Worker:=nil;
      Probe.Timer.Enabled:=True;
      try Results:=SaveFileBooks(Books,Options,Required);
      finally Probe.Timer.Enabled:=False; Probe.Worker:=nil; end;
      Require((Required='') and (Probe.Failure='') and (Length(Results)=Length(Books)),
        'TXT mixed save did not finish: '+Required+Probe.Failure);
      for var I:=0 to High(Books) do
      begin
        Require(Items[I].Completed and (UpdateSHA256(Books[I].GetBookFileName)=Hashes[I]),
          'TXT size/save changed or lost a source');
        if I in [4,5] then
        begin
          Require((Results[I].State=besFailed) and Results[I].ErrorText.Contains('Выберите FB2 или EPUB') and
            Items[I].ErrorText.Contains('Выберите FB2 или EPUB') and (Items[I].Options.OutputBytes[0,0]=0) and
            not FileExists(Results[I].OutputFile),'A scan did not refuse TXT and suggest an image-capable format');
          Continue;
        end;
        Require((Results[I].State=besSucceeded) and (Items[I].ErrorText='') and
          SameText(ExtractFileExt(Results[I].OutputFile),'.txt'),Results[I].ErrorText+Items[I].ErrorText);
        Require(Items[I].Options.OutputBytes[0,0]=TFile.GetSize(Results[I].OutputFile),
          'TXT estimate did not match final encoded bytes');
        var Text:=TFile.ReadAllText(Results[I].OutputFile,TEncoding.UTF8);
        if I=2 then Require(Text.Contains('Last paragraph preserves'), 'PDF text layer was truncated');
        if I=3 then Require(Text.Contains('knowledge'), 'DjVu text layer was lost');
      end;
      Require(Length(TDirectory.GetFiles(Options.Folder,'*.txt'))=Length(Books)-2,
        'TXT saved a partial or duplicate file');
      var Capability:=TPath.Combine(Settings.AppPath,'tools/bookconvert/SAVE_OPTIONS_API.txt');
      var Original:=TFile.ReadAllBytes(Capability);
      TFile.WriteAllText(Capability,'1',TEncoding.ASCII);
      try
        RunEstimate([Books[2]]);
        Require(String.Join(',',Items[0].RequiredComponents)='BookProcessing',
          'Old processing engine was accepted for PDF text-layer extraction');
      finally TFile.WriteAllBytes(Capability,Original); end;
      Writeln('PASS native mixed TXT exports PDF and DjVu text layers, rejects scans, estimates exact bytes and requests only the needed update');
      Flush(Output);
    finally Settings.TXTEncoding:=SavedEncoding; end;
  end;
begin
  Root:=Settings.AppPath+'mixed-save-inputs';
  Require(DirectoryExists(Root),'Real mixed conversion fixtures were not prepared');
  var LargeSource:=TPath.Combine(Root,'large.3-pdf');
  if FileExists(LargeSource) then
  begin
    var BeforeHash:=UpdateSHA256(LargeSource);
    var LargeOutput:=TPath.Combine(Root,'large.epub');
    ConvertBasicBook(Settings.AppPath,Settings.TempPath,LargeSource,'.3-pdf',LargeOutput,nil,nil,
      nil,'','','',False,nil,'maximum',nil,False,'',False,'',False,True);
    var LargeBook:=TReaderDocument.Create;
    try
      LargeBook.Load(LargeOutput);
      Require(LargeBook.PlainText.Contains('First readable paragraph') and
        LargeBook.PlainText.Contains('Last paragraph preserves') and (LargeBook.ImageCount>0),
        'Large misnamed PDF did not preserve its text and illustrations');
      Require(UpdateSHA256(LargeSource)=BeforeHash,'Large PDF conversion modified the source');
    finally LargeBook.Free; TFile.Delete(LargeOutput); end;
    Writeln('PASS native Save As converter accepts a PDF over 64 MiB with a false extension'); Flush(Output);
  end;
  var Names:TArray<string>:=TArray<string>.Create('source.fb2','source.epub','source.pdf','source.djvu','scan.pdf','scan.djvu');
  if FileExists(TPath.Combine(Root,'source.doc')) then Names:=Names+TArray<string>.Create('source.doc');
  SetLength(Books,Length(Names)); SetLength(Hashes,Length(Names));
  for var I:=0 to High(Books) do
  begin Books[I]:=FileBook(TPath.Combine(Root,Names[I])); Hashes[I]:=UpdateSHA256(Books[I].GetBookFileName); end;
  Probe:=TUnifiedSendProbe.Create; Probe.Messages:=TStringList.Create;
  Probe.Timer:=TTimer.Create(nil); Probe.Timer.Interval:=50; Probe.Timer.OnTimer:=Probe.Tick;
  Probe.SavedModal:=Application.OnModalBegin; Application.OnModalBegin:=Probe.ModalBegin;
  try
    Run('original',emFB2,True,False,False);
    Run('all-fb2',emFB2,False,False,False);
    Run('all-fb2-zip',emFB2Zip,False,False,False);
    Run('all-epub-legacy-zip-ignored',emEpub,False,False,True);
    Run('keep-fb2-epub-other-fb2',emFB2,False,True,False);
    Run('keep-epub-other-fb2-zip',emFB2Zip,False,True,False);
    Run('keep-fb2-epub-other-epub',emEpub,False,True,False);
    TextLayerCases;
  finally
    Application.OnModalBegin:=Probe.SavedModal; Probe.Timer.Free; Probe.Messages.Free; Probe.Free;
  end;
  Choice:=BookSaveChoices(['.fb2','.epub','.pdf','.djvu'])[3];
  RunEstimate(Books);
  for var I:=0 to High(Items) do
  begin
    Require(Items[I].Completed and (Items[I].ErrorText=''),Names[I]+': '+Items[I].ErrorText);
    for var Q:=0 to BOOK_QUALITY_MAXIMUM do
      Require((Items[I].Options.OutputBytes[0,Q]>0) and (Items[I].Options.ZipOutputBytes[0,Q]>0),
        Names[I]+': size was not estimated for an image mode');
    if I<2 then Require(Items[I].Options.OutputBytes[0,BOOK_QUALITY_NONE]>0,'Illustrated text has no no-images estimate');
    Require(UpdateSHA256(Books[I].GetBookFileName)=Hashes[I],'Mixed estimate changed its source');
  end;
  var RealScan:=GetEnvironmentVariable('HOMELIB_TEST_REAL_SCAN_ESTIMATE');
  var MixedArchive:=GetEnvironmentVariable('HOMELIB_TEST_REAL_MIXED_PDF_ARCHIVE');
  if MixedArchive<>'' then
  begin
    var Member:=GetEnvironmentVariable('HOMELIB_TEST_REAL_MIXED_PDF_MEMBER');
    var MemberHash:=GetEnvironmentVariable('HOMELIB_TEST_REAL_MIXED_PDF_SHA256');
    var MemberSize:=StrToInt(GetEnvironmentVariable('HOMELIB_TEST_REAL_MIXED_PDF_SIZE'));
    Require((Member<>'') and (Length(MemberHash)=64),'The archived estimate needs an exact ZIP member and checksum');
    var ArchiveSize:=TFile.GetSize(MixedArchive);
    var ArchiveTime:=TFile.GetLastWriteTimeUtc(MixedArchive);
    for var Mode in [emFB2,emFB2Zip,emEpub] do
    begin
      var ArchiveName:=Settings.AppPath+'mixed-cold-'+IntToStr(Ord(Mode))+'.zip';
      // Each alias has its own cache identity and points to the owned snapshot.
      Win32Check(CreateHardLink(PChar(ArchiveName),PChar(MixedArchive),nil));
      var ArchivedBook:=Default(TBookRecord);
      ArchivedBook.NodeType:=ntBookInfo; ArchivedBook.BookKey:=CreateBookKey(1,Ord(Mode)+1);
      ArchivedBook.BookProps:=[bpIsLocal]; ArchivedBook.Size:=MemberSize;
      ArchivedBook.LibID:='archived-estimate:'+ArchiveName;
      ArchivedBook.CollectionRoot:=Settings.AppPath; ArchivedBook.Folder:=ExtractFileName(ArchiveName);
      ArchivedBook.FileExt:=ExtractFileExt(Member); ArchivedBook.FileName:=ChangeFileExt(Member,'');
      ArchivedBook.Title:=ExtractFileName(ArchivedBook.FileName);
      Require((ArchivedBook.GetBookFormat=bfRawArchive) and SameText(ArchivedBook.GetBookFileName,ArchiveName),
        'Mixed PDF fixture must be an exact member of a fresh archive');
      var CachedCopy:=TPath.Combine(BookCachePath,ReaderCopyName(ArchivedBook));
      Require(not FileExists(CachedCopy),'Archived PDF fixture reused a warm cache');
      Choice:=Default(TBookSaveChoice); Choice.Mode:=Mode;
      var Started:=GetTickCount64;
      RunEstimate([ArchivedBook],9500,True);
      var Elapsed:=GetTickCount64-Started;
      var Estimate:=Items[0].Options;
      Require(Items[0].Completed and (Items[0].ErrorText='') and (Items[0].SourceExtension='.pdf') and Estimate.DistributedSamples and
        (Estimate.SampleCount>0) and (Estimate.SampleCount<Estimate.ImageCount) and (Elapsed<=10000),
        'Native mixed PDF estimate lost its sample or deadline: '+Status+' '+Items[0].ErrorText);
      for var L:=0 to 2 do
        for var Q:=0 to BOOK_QUALITY_MAXIMUM do
          Require((Estimate.OutputBytes[L,Q]>0) and (Estimate.ZipOutputBytes[L,Q]>0) and
            (Estimate.MarginBytes[L,Q]>0),'Native mixed PDF estimate lost a layout, quality or range');
      Require((TFile.GetSize(ArchiveName)=ArchiveSize) and (TFile.GetLastWriteTimeUtc(ArchiveName)=ArchiveTime),
        'Native estimate changed its source archive');
      Require(SameText(UpdateSHA256(CachedCopy),MemberHash),'The extracted PDF does not match the ZIP member');
      Writeln('PASS cold archived mixed PDF estimate mode=',Ord(Mode),' ms=',Elapsed,
        ' maximum=',Estimate.OutputBytes[0,BOOK_QUALITY_MAXIMUM],
        ' packed=',Estimate.ZipOutputBytes[0,BOOK_QUALITY_MAXIMUM]); Flush(Output);
    end;
  end;
  if RealScan<>'' then
  begin
    var Before:=UpdateSHA256(RealScan);
    Choice:=Default(TBookSaveChoice); Choice.Mode:=emEpub;
    var Started:=GetTickCount64;
    RunEstimate([FileBook(RealScan)],9500,True);
    var Elapsed:=GetTickCount64-Started;
    var Estimate:=Items[0].Options;
    Require(Items[0].Completed and (Items[0].ErrorText='') and Estimate.DistributedSamples and
      (Estimate.ImageCount=84) and (Estimate.SampleCount=2) and
      (Estimate.MarginBytes[0,BOOK_QUALITY_MAXIMUM]>0) and (Elapsed<=10000),
      'Native scan estimate lost its sample, range or deadline: '+Status+' '+Items[0].ErrorText);
    Writeln('PASS native real scan range uses 2 of 84 pages in ',Elapsed,' ms'); Flush(Output);
    Started:=GetTickCount64;
    RunEstimate([FileBook(RealScan),Default(TBookRecord)],1,True);
    Require((GetTickCount64-Started<=1000) and not Items[0].Completed and
      Items[1].ErrorText.Contains('исходный файл не определён'),
      'One limited calculation stopped the following book or published an unfinished result');
    Started:=GetTickCount64;
    RunEstimate([FileBook(RealScan),Books[1],FileBook(RealScan)],9500,True);
    Elapsed:=GetTickCount64-Started;
    for var I:=0 to High(Items) do
      Writeln('TRACE batch estimate ',I+1,' completed=',Ord(Items[I].Completed),' ',
        Items[I].Options.OutputBytes[0,BOOK_QUALITY_MAXIMUM],' ',Items[I].ErrorText);
    Require((Elapsed<=30000) and Items[0].Completed and Items[1].Completed and Items[2].Completed and
      (Items[2].Options.OutputBytes[0,BOOK_QUALITY_MAXIMUM]>0),
      'A mixed batch did not give later books their own calculation time: '+Status);
    Writeln('PASS native mixed batch estimates all three books with separate limits in ',Elapsed,' ms'); Flush(Output);
    Require(UpdateSHA256(RealScan)=Before,'Native distributed estimate changed its source');
    Writeln('PASS native estimate deadline preserves the source and withholds uncalculated sizes'); Flush(Output);
  end;
  Writeln('PASS real illustrated and scan size estimates include all image modes and ZIP without source changes'); Flush(Output);
end;

{$I ImageContainerSaveTests.inc}

procedure TestBookSavePlanning;
var PreviousMask: string; PreviousSubfolders: Boolean; Reloaded: TMHLSettings;
begin
  RequireIsolatedRegression;
  Require(IsValidBookSaveFolderTemplate('%f\[%s]') and IsValidBookSaveFolderTemplate('') and
    not IsValidBookSaveFolderTemplate('..\%f') and not IsValidBookSaveFolderTemplate('C:\%f'),
    'Save folder template accepts an absolute or escaping path');
  TestBookSaveEstimates;
  TestBookSaveContinuation;
  TestRestoredSaveOptions;
  TestCatalogueMetadataSave;
  TestCompactSavePrompt;
  TestRealMixedBookSaving;
  TestImageContainerBookSaving;
  PreviousMask:=Settings.SaveAsFolderTemplate; PreviousSubfolders:=Settings.SaveAsUseSubfolders;
  try
    Settings.SaveAsFolderTemplate:='%f\[%s]'; Settings.SaveAsUseSubfolders:=False; Settings.SaveSettings;
    Reloaded:=TMHLSettings.Create;
    try
      Reloaded.LoadSettings;
      Require(not Reloaded.SaveAsUseSubfolders and (Reloaded.SaveAsFolderTemplate='%f\[%s]'),
        'Flat save lost its remembered subfolder preset across settings reload');
    finally Reloaded.Free; end;
  finally
    Settings.SaveAsFolderTemplate:=PreviousMask; Settings.SaveAsUseSubfolders:=PreviousSubfolders;
    Settings.SaveSettings;
  end;
  Writeln('PASS flat save and editable subfolder preset persist independently of legacy export settings');
end;
