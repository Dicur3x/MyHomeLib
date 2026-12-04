program ExternalBookConverterTest;

{$APPTYPE CONSOLE}
{$R *.res}
{$R '..\..\..\Program\HomeLibre.res'}
{$R '..\..\..\Program\HomeLibre.dres'}
{$R '..\..\..\Program\lang.res'}

uses
  NativeRegressionGuard, System.SysUtils, System.Classes, System.IOUtils, System.UITypes, System.Zip,
  Winapi.Windows, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, dm_user, frm_splash,
  frm_ExportToDeviceProgressForm, unit_Globals, unit_Consts, unit_Settings, unit_Localization,
  unit_Interfaces, unit_ExternalBookConverters, unit_BookSendOptions, unit_BookOutput,
  unit_BookExportResults, unit_ExportToDevice, unit_ExportToDeviceThread, unit_ReaderDocument,
  unit_FileBooks, unit_ProgramUpdateInstaller, unit_ContextToolGuide, frm_ExternalBookConverters;

type
  TExternalSaveProbe = class
    Timer: TTimer;
    Deadline: UInt64;
    SavedModal, SavedShow: TNotifyEvent;
    Failure: string;
    Messages: TStringList;
    Worker: TExportToDeviceThread;
    InspectOptions: TProc<TBookSendOptionsForm>;
    GuideStage: Integer;
    procedure ModalBegin(Sender: TObject);
    procedure Shown(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure TickGuides(Sender: TObject);
    function Message(const Text: string; Flags: Longint): Integer;
  end;

procedure Require(Condition: Boolean; const Error: string);
begin
  if not Condition then raise Exception.Create(Error);
end;

procedure TExternalSaveProbe.ModalBegin(Sender: TObject);
begin
  for var I:=0 to Screen.FormCount-1 do
    if (Screen.Forms[I] is TExportToDeviceProgressForm) and not Screen.Forms[I].Visible then
    begin
      var Progress:=TExportToDeviceProgressForm(Screen.Forms[I]);
      Worker:=TExportToDeviceThread(Progress.WorkerThread);
      SavedShow:=Progress.OnShow;
      Progress.OnShow:=Shown;
      Exit;
    end;
end;

procedure TExternalSaveProbe.Shown(Sender: TObject);
begin
  if Assigned(SavedShow) then SavedShow(Sender);
  Worker.OnShowMessage:=Message;
end;

function TExternalSaveProbe.Message(const Text: string; Flags: Longint): Integer;
begin
  Messages.Add(Text);
  Result:=IDOK;
end;

procedure TExternalSaveProbe.Tick(Sender: TObject);
begin
  if GetTickCount64>Deadline then
  begin
    Failure:='External Save As timed out'; Timer.Enabled:=False;
    if Screen.ActiveForm is TExportToDeviceProgressForm then Worker.Cancel
    else if Screen.ActiveForm is TBookSendOptionsForm then Screen.ActiveForm.ModalResult:=mrCancel;
    Exit;
  end;
  if Assigned(InspectOptions) and (Screen.ActiveForm is TBookSendOptionsForm) then
    try
      InspectOptions(TBookSendOptionsForm(Screen.ActiveForm));
    except
      on E: Exception do
      begin Failure:=E.Message; Screen.ActiveForm.ModalResult:=mrCancel; end;
    end;
end;

procedure TExternalSaveProbe.TickGuides(Sender: TObject);
var Popup: TForm;
  procedure CheckGuide(Parent: TCustomForm; Help: TContextToolGuide);
  begin
    Popup:=Help.FindComponent('ToolGuidePopupexternalconverters') as TForm;
    Require(Assigned(Popup) and Popup.Visible,'External converter guide did not open');
    Require(Popup.PopupParent=Parent,'The guide is attached to a different window');
    var Guide:=Popup.FindComponent('ToolFirstUseGuide');
    var Instructions:=string(TLabel(Guide.FindComponent('GuideDetails')).Caption);
    Require(Instructions.Contains('ebook-convert.exe') and Instructions.Contains('-i {input} -o {output}'),
      'External converter guide did not explain both setup methods');
    Require(TCheckBox(Guide.FindComponent('GuideNever')).Visible,'The first-use guide cannot be dismissed permanently');
    Popup.Close;
  end;
begin
  for var I:=0 to Screen.FormCount-1 do
  begin
    var Dialog:=Screen.Forms[I];
    var Help:=TContextToolGuide(Dialog.FindComponent('ExternalConverterHelp'));
    if not Assigned(Help) or not Dialog.Visible or not IsWindowEnabled(Dialog.Handle) then Continue;
    try
      Require(GetTickCount64<Deadline,'External converter help did not complete');
      Popup:=nil;
      if GuideStage=0 then
      begin
        Popup:=Help.FindComponent('ToolGuidePopupexternalconverters') as TForm;
        if not Assigned(Popup) or not Popup.Visible then Exit;
        CheckGuide(Dialog,Help);
        Help.HelpButton.Click;
        CheckGuide(Dialog,Help);
        GuideStage:=1;
        TButton(Dialog.FindComponent('AddConverter')).Click;
      end
      else if (GuideStage=1) and Assigned(Dialog.FindComponent('ConverterArguments')) then
      begin
        Help.HelpButton.Click;
        CheckGuide(Dialog,Help);
        var Toggle:=TButton(Dialog.FindComponent('ToggleConverterArguments'));
        var InputFlag:=TEdit(Dialog.FindComponent('ConverterInputFlag'));
        var OutputFlag:=TEdit(Dialog.FindComponent('ConverterOutputFlag'));
        var Extra:=TEdit(Dialog.FindComponent('ConverterExtraArguments'));
        var Command:=TEdit(Dialog.FindComponent('ConverterArguments'));
        Require(InputFlag.Showing and not Command.Showing,'New profiles should start with the short fields');
        InputFlag.Text:='-i'; OutputFlag.Text:='--output='; Extra.Text:='--profile "test book"';
        Toggle.Click;
        Require(Command.Showing and (Command.Text='-i {input} --output={output} --profile "test book"'),
          'The full command did not preserve the flags and quoted argument');
        Toggle.Click;
        Require(InputFlag.Showing and (InputFlag.Text='-i') and (OutputFlag.Text='--output=') and
          (Extra.Text='--profile "test book"'),'The short fields did not restore their values');
        TEdit(Dialog.FindComponent('ConverterName')).Text:='Short fields';
        TEdit(Dialog.FindComponent('ConverterExecutable')).Text:=ParamStr(0);
        GuideStage:=2; TButton(Dialog.FindComponent('SaveConverter')).Click;
      end
      else if (GuideStage=2) and Assigned(Dialog.FindComponent('ExternalConverterList')) then
      begin GuideStage:=3; TButton(Dialog.FindComponent('SaveConverters')).Click; end;
    except
      on E: Exception do
      begin Failure:=E.Message; if Assigned(Popup) then Popup.Close; Dialog.ModalResult:=mrCancel; end;
    end;
    Exit;
  end;
end;

procedure TestExternalConverterGuides;
var Probe: TExternalSaveProbe; Profiles: TExternalBookConverters; SelectedID: string; Owner: TForm;
begin
  Probe:=TExternalSaveProbe.Create;
  Probe.Timer:=TTimer.Create(nil);
  Owner:=TForm.CreateNew(nil);
  try
    Owner.Show;
    Probe.Timer.Interval:=70; Probe.Timer.OnTimer:=Probe.TickGuides;
    Probe.Deadline:=GetTickCount64+10000; Probe.Timer.Enabled:=True;
    Require(EditExternalBookConverters(Owner,Settings.DataPath+'guide-test.json',Profiles,SelectedID),
      'Could not save the test profile. '+Probe.Failure);
    Require((Probe.Failure='') and (Probe.GuideStage=3),'External converter guide test: '+Probe.Failure);
    Require((Length(Profiles)=1) and (Profiles[0].ID=SelectedID),'Selected profile was lost after saving');
    var Args:=ExternalBookArguments(Profiles[0].Arguments,'C:\input file.fb2','C:\output file.epub');
    Require((Length(Args)=5) and (Args[0]='-i') and (Args[1]='C:\input file.fb2') and
      (Args[2]='--output=C:\output file.epub') and (Args[3]='--profile') and (Args[4]='test book'),
      'Saved short fields did not produce the expected process arguments');
  finally Probe.Timer.Free; Owner.Free; Probe.Free; end;
  Writeln('PASS external converter help, optional fields and full command round trip');
end;

procedure ExternalConverterFixture;
var Source, Target, Text: string;
begin
  Source:=ParamStr(2); Target:=ParamStr(3);
  Require(SameFileName(ExtractFileDir(Target),GetCurrentDir) and
    SameFileName(ExtractFileDir(Source),TPath.Combine(GetCurrentDir,'source')),
    'External converter received files outside its private working directory');
  if ParamStr(4)='closed-pipes' then
  begin
    CloseHandle(GetStdHandle(STD_OUTPUT_HANDLE));
    Sleep(15000);
    Exit;
  end;
  if ParamStr(4)='missing' then Exit;
  if ParamStr(4)='invalid' then
  begin TFile.WriteAllText(Target,'Pretend FB2',TEncoding.UTF8); Exit; end;
  if ParamStr(4)='failure' then
  begin
    TFile.WriteAllText(Target,'partial',TEncoding.UTF8);
    Writeln(ErrOutput,'Fixture converter failed'); Flush(ErrOutput);
    Halt(7);
  end;
  Text:=TFile.ReadAllText(Source,TEncoding.UTF8);
  // Even a converter that writes to its input can only modify a staged copy.
  TFile.WriteAllText(Source,'External process modified the copy',TEncoding.UTF8);
  Text:=Text.Replace('&','&amp;').Replace('<','&lt;').Replace('>','&gt;');
  TFile.WriteAllText(Target,
    '<?xml version="1.0" encoding="utf-8"?>'+
    '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">'+
    '<description><title-info><book-title>Converted</book-title><lang>ru</lang></title-info></description>'+
    '<body><section><p>'+Text+'</p></section></body></FictionBook>',TEncoding.UTF8);
end;

procedure TestExternalBookConverters(const Collection: IBookCollection; CollectionID: Integer);
var Root, Config, Revision, Source, Contents, SourceHash, ArchivePath, ArchiveHash, Published, Processed: string;
  Profile: TExternalBookConverter; Profiles: TExternalBookConverters;
  Book: TBookRecord; Options, Initial: TBookSendOptions; Results: TBookExportResults;
  Required: TArray<string>; Probe: TExternalSaveProbe; Zip: TZipFile; Document: TReaderDocument;
  Started: UInt64; Input: TFileStream; Keys: TBookIdList;

  procedure CheckOutput(const Path: string);
  begin
    Document:=TReaderDocument.Create;
    try
      Document.Load(Path);
      Require(Document.PlainText.Contains(Contents),'External converter lost source text');
    finally Document.Free; end;
  end;

  procedure ExpectFailure(const TestCase, ErrorText: string);
  var Failed: Boolean; Original: string;
  begin
    Original:=UpdateSHA256(Published); Failed:=False;
    Profile.Arguments:='external-save-fixture-child {input} {output} '+TestCase;
    try
      RunExternalBookConversion(Profile,Input,'.txt','Original',TPath.Combine(Root,TestCase),Published,Source,True,nil);
    except
      on E: Exception do
      begin Failed:=True; Require(E.Message.Contains(ErrorText),E.Message); end;
    end;
    Require(Failed and (UpdateSHA256(Published)=Original),'Failed converter replaced an existing result');
  end;

begin
  Root:=TPath.Combine(Settings.TempPath,'external-export-'+TGUID.NewGuid.ToString);
  ForceDirectories(Root);
  Source:=TPath.Combine(Root,'Тест & книга.txt'); Contents:='Текст & иллюстрации для внешнего конвертера.';
  TFile.WriteAllText(Source,Contents,TEncoding.UTF8); SourceHash:=UpdateSHA256(Source);
  Profile.ID:=TGUID.NewGuid.ToString; Profile.Name:='Тестовый конвертер';
  Profile.Executable:=ParamStr(0); Profile.InputExtensions:='TXT, .txt'; Profile.OutputExtension:='FB2';
  Profile.Arguments:='external-save-fixture-child "{input}" "{output}" success';
  NormalizeExternalBookConverter(Profile);
  Require((Profile.InputExtensions='.txt') and (Profile.OutputExtension='.fb2'),'Extension normalization failed');
  var Args:=ExternalBookArguments('--source="{input}" "{output}" "--item=spaces & literal"',
    'C:\книга {output}.txt','G:\выход готов.fb2');
  Require((Length(Args)=3) and (Args[0]='--source=C:\книга {output}.txt') and
    (Args[1]='G:\выход готов.fb2') and (Args[2]='--item=spaces & literal'),'Argument expansion changed literal input');
  Config:=Settings.DataPath+'ExternalConverters.json';
  Profiles:=LoadExternalBookConverters(Config,Revision);
  Require(Length(Profiles)=0,'External converter test requires a fresh configuration');
  SaveExternalBookConverters(Config,Revision,[Profile]);
  Profiles:=LoadExternalBookConverters(Config,Revision);
  Require((Length(Profiles)=1) and (Profiles[0].ID=Profile.ID) and
    (Profiles[0].Arguments=Profile.Arguments),'External converter profile did not round-trip');
  try
    SaveExternalBookConverters(Config,'',[]);
    Require(False,'Concurrent configuration replacement was accepted');
  except on E:EWriteError do begin end; end;

  Book:=FileBook(Source); Book.Title:='Внешняя книга';
  Initial:=Default(TBookSendOptions);
  Initial.Folder:=TPath.Combine(Root,'out'); Initial.FileNameTemplate:='%t';
  Initial.NameCollision:=bncKeepBoth; Initial.ImageQuality:='original';
  Initial.ExternalConverter.ID:=Profile.ID;
  Probe:=TExternalSaveProbe.Create; Probe.Messages:=TStringList.Create;
  Probe.Timer:=TTimer.Create(nil); Probe.Timer.Enabled:=False; Probe.Timer.Interval:=35; Probe.Timer.OnTimer:=Probe.Tick;
  Probe.SavedModal:=Application.OnModalBegin; Application.OnModalBegin:=Probe.ModalBegin;
  try
    Probe.InspectOptions:=
      procedure(Dialog:TBookSendOptionsForm)
      begin
        Require(string(TComboBox(Dialog.FindComponent('SendFormat')).Text).Contains(Profile.Name),'External format not restored');
        Require(TButton(Dialog.FindComponent('ConfigureExternalConverters')).Visible,'Converter settings button missing');
        Require(not TButton(Dialog.FindComponent('EstimateSaveSize')).Visible,'External conversion exposes native estimate');
        TButton(Dialog.FindComponent('SendBooks')).Click;
      end;
    Probe.Deadline:=GetTickCount64+25000; Probe.Timer.Enabled:=True;
    Require(ChooseBookSendOptions(1,Root,emFB2,Options,False,[Book],@Initial),
      'Save dialog did not return external profile. '+Probe.Failure);
    Require(Options.ExternalConverter.ID=Profile.ID,'Save selected a different converter');
    Probe.InspectOptions:=nil;
    Results:=SaveFileBooks([Book],Options,Required);
    Require(Probe.Failure='',Probe.Failure);
    Require((Length(Results)=1) and (Results[0].State=besSucceeded),Probe.Messages.Text);
    Published:=Results[0].OutputFile;
    CheckOutput(Published);
    Require(UpdateSHA256(Source)=SourceHash,'External conversion changed the local original');
    Results:=SaveFileBooks([Book],Options,Required);
    Require((Length(Results)=1) and (Results[0].State=besSucceeded) and (Results[0].OutputFile<>Published),
      'External conversion did not honor keep-both');

    ArchivePath:=Settings.AppPath+'external-export-fixture.zip';
    Zip:=TZipFile.Create;
    try Zip.Open(ArchivePath,zmWrite); Zip.Add(Source,'sample.txt');
    finally Zip.Free; end;
    ArchiveHash:=UpdateSHA256(ArchivePath);
    Book:=Default(TBookRecord); Book.Title:='Из архива'; Book.FileName:='sample';
    Book.FileExt:='.txt'; Book.Lang:='ru'; Book.Date:=Date; Book.Size:=TFile.GetSize(Source); Book.Folder:=ExtractFileName(ArchivePath); Book.LibID:='external-profile-archive';
    SetLength(Keys,1); Keys[0].BookKey:=CreateBookKey(Collection.InsertBook(Book,False,False),CollectionID);
    Require(Keys[0].BookKey.BookID>0,'Could not register archive fixture');
    Probe.Deadline:=GetTickCount64+25000;
    ExportToDevice(Options.Folder,Keys,emFB2,False,Processed,Results,nil,False,True,nil,'original',
      False,False,False,nil,bncKeepBoth,False,False,False,@Profile);
    Require((Length(Results)=1) and (Results[0].State=besSucceeded),Probe.Messages.Text);
    CheckOutput(Results[0].OutputFile);
    Require(UpdateSHA256(ArchivePath)=ArchiveHash,'External conversion changed the source archive');
  finally
    Application.OnModalBegin:=Probe.SavedModal;
    Probe.Timer.Free; Probe.Messages.Free; Probe.Free;
  end;

  Input:=TFileStream.Create(Source,fmOpenRead or fmShareDenyWrite);
  try
    ExpectFailure('failure','Fixture converter failed');
    ExpectFailure('missing','не создал');
    ExpectFailure('invalid','повреждён');
    Profile.Arguments:='external-save-fixture-child {input} {output} closed-pipes';
    Started:=GetTickCount64;
    try
      RunExternalBookConversion(Profile,Input,'.txt','Original',TPath.Combine(Root,'canceled'),Published,Source,True,
        function: Boolean begin Result:=GetTickCount64-Started>=1000; end);
      Require(False,'External converter completed after cancellation');
    except on E:EAbort do Require(GetTickCount64-Started<7000,'Cancellation waited for a child with closed pipes'); end;
  finally Input.Free; end;
  Writeln('PASS external CLI profiles, Save As, local and catalogue archive exports, failure, cancellation and original protection');
end;

procedure TestCalibreConversion(const Executable: string; const Collection: IBookCollection; CollectionID: Integer);
const Sample = 'Книга с кириллицей и двумя абзацами.';
var Root, Source, SourceHash: string; Profile: TExternalBookConverter;
  Options: TBookSendOptions; Required: TArray<string>; Results: TBookExportResults;
  Probe: TExternalSaveProbe;

  function Convert(const InputFile, InputExtension, OutputExtension, Title: string;
    CheckReader: Boolean = True; FromArchive: Boolean = False): string;
  var Book: TBookRecord; Document: TReaderDocument; Zip: TZipFile;
    ArchivePath, ArchiveHash, Processed: string; Keys: TBookIdList;
  begin
    Book:=FileBook(InputFile); Book.Title:=Title;
    Profile.InputExtensions:=InputExtension;
    Profile.OutputExtension:=OutputExtension;
    NormalizeExternalBookConverter(Profile);
    Options.ExternalConverter:=Profile;
    Probe.Messages.Clear;
    if FromArchive then
    begin
      ArchivePath:=Settings.AppPath+'calibre-kindle-fixture.zip';
      Zip:=TZipFile.Create;
      try
        Zip.Open(ArchivePath,zmWrite); Zip.Add(InputFile,'kindle'+InputExtension);
      finally Zip.Free; end;
      ArchiveHash:=UpdateSHA256(ArchivePath);
      Book:=Default(TBookRecord); Book.Title:=Title; Book.FileName:='kindle';
      Book.FileExt:=InputExtension; Book.Lang:='ru'; Book.Date:=Date;
      Book.Size:=TFile.GetSize(InputFile); Book.Folder:=ExtractFileName(ArchivePath);
      Book.LibID:='calibre-archive-fixture';
      SetLength(Keys,1); Keys[0].BookKey:=CreateBookKey(Collection.InsertBook(Book,False,False),CollectionID);
      Require(Keys[0].BookKey.BookID>0,'Could not register the Kindle archive fixture');
      ExportToDevice(Options.Folder,Keys,emFB2,False,Processed,Results,nil,False,True,nil,'original',
        False,False,False,nil,bncKeepBoth,False,False,False,@Profile);
      Require(UpdateSHA256(ArchivePath)=ArchiveHash,'calibre export changed the source ZIP');
    end
    else Results:=SaveFileBooks([Book],Options,Required);
    Require(Length(Results)=1,'calibre did not return an export result');
    Require(Results[0].State=besSucceeded,Results[0].ErrorText+sLineBreak+Probe.Messages.Text);
    Result:=Results[0].OutputFile;
    if not CheckReader then Exit;
    Document:=TReaderDocument.Create;
    try
      Document.Load(Result);
      Require(Document.PlainText.Contains(Sample),'The converted '+OutputExtension+' lost readable text');
      Require(Document.PlainText.Contains('Второй абзац с длинным тире — здесь.'),'The second paragraph is missing');
    finally Document.Free; end;
  end;

begin
  Root:=TPath.Combine(Settings.TempPath,'calibre внешний экспорт');
  ForceDirectories(Root);
  Source:=TPath.Combine(Root,'Тест & книга.fb2');
  TFile.WriteAllText(Source,'<?xml version="1.0" encoding="utf-8"?>'+
    '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description>'+
    '<title-info><genre>prose_contemporary</genre><author><first-name>Анна</first-name>'+
    '<last-name>Петрова</last-name></author><book-title>Тестовая книга</book-title>'+
    '<lang>ru</lang></title-info></description><body><section><title><p>Глава</p></title>'+
    '<p>'+Sample+'</p><p>Второй абзац с длинным тире — здесь.</p></section></body></FictionBook>',TEncoding.UTF8);
  SourceHash:=UpdateSHA256(Source);
  Profile:=Default(TExternalBookConverter);
  Profile.ID:=TGUID.NewGuid.ToString;
  Profile.Name:='calibre'; Profile.Executable:=Executable;
  Profile.Arguments:=EXTERNAL_BOOK_DEFAULT_ARGUMENTS;
  Options:=Default(TBookSendOptions); Options.Folder:=TPath.Combine(Root,'результат с пробелами');
  Options.FileNameTemplate:='%t'; Options.NameCollision:=bncKeepBoth; Options.ImageQuality:='original';
  Probe:=TExternalSaveProbe.Create;
  Probe.Messages:=TStringList.Create;
  Probe.SavedModal:=Application.OnModalBegin;
  Application.OnModalBegin:=Probe.ModalBegin;
  try
    var EPub:=Convert(Source,'.fb2','.epub','Сохранённая книга');
    var EPubHash:=UpdateSHA256(EPub);
    Convert(EPub,'.epub','.fb2','Повторная конвертация');
    var AZW3:=Convert(EPub,'.epub','.azw3','Издание для Kindle',False);
    Convert(AZW3,'.azw3','.epub','Проверка издания для Kindle');
    Convert(AZW3,'.azw3','.epub','Книга Kindle из архива',True,True);
    Require((UpdateSHA256(Source)=SourceHash) and (UpdateSHA256(EPub)=EPubHash),
      'calibre export changed its input');
  finally Application.OnModalBegin:=Probe.SavedModal; Probe.Messages.Free; Probe.Free; end;
  Writeln('PASS calibre FB2 -> EPUB -> FB2, loose and archived AZW3 -> EPUB, books reopened and originals preserved');
end;

procedure Run;
var Collection: IBookCollection; ID: Integer;
begin
  Application.Initialize;
  InitLocalization;
  frmSplash:=TfrmSplash.Create(Application);
  try
    Application.CreateForm(TDMUser, DMUser);
    DMUser.Init;
    ID:=SystemDB.CreateCollection('External book converter',Settings.AppPath,
      'external.hlc2',CT_EXTERNAL_LOCAL_FB,Settings.AppPath+'genres_fb2.glst');
    Collection:=SystemDB.GetCollection(ID);
    try
      TestExternalBookConverters(Collection,ID);
      TestExternalConverterGuides;
      if ParamStr(1)<>'' then TestCalibreConversion(ParamStr(1),Collection,ID);
    finally Collection:=nil; end;
  finally
    FreeAndNil(DMUser);
    FreeAndNil(frmSplash);
  end;
end;

begin
  SetTextCodePage(Output,65001);
  SetTextCodePage(ErrOutput,65001);
  try
    RequireIsolatedRegression;
    if ParamStr(1)='external-save-fixture-child' then ExternalConverterFixture else Run;
  except
    on E: Exception do
    begin Writeln(ErrOutput,E.ClassName,': ',E.Message); ExitCode:=1; end;
  end;
end.
