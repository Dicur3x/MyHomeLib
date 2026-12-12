type
  TInpxSourceAccess = class(TframeNCWInpxSource)
    function Params: PNCWParams;
  end;
  TInpxSourceWizard = class(TNewCollectionWizard)
    procedure ShowLocalSource;
    function SourcePageVisible: Boolean;
  end;

function TInpxSourceAccess.Params: PNCWParams;
begin Result:=FPParams; end;

procedure TInpxSourceWizard.ShowLocalSource;
var Source: TInpxSourceAccess;
begin
  Source:=TInpxSourceAccess(FindComponent('frameNCWInpxSource'));
  Require(Assigned(Source),'Wizard source frame is absent');
  Source.Params^.Operation:=otInpx;
  Require(Source.Activate(True),'Local source page did not activate');
  ShowPage(2);
end;

function TInpxSourceWizard.SourcePageVisible: Boolean;
begin Result:=IsPageVisible(2); end;

procedure TestInpxWizardLocalSource;
var Host: TForm; Source: TframeNCWInpxSource; Params: TNCWParams;
  Wizard: TInpxSourceWizard; Names: TframeNCWNameAndLocation; Finish: TframeNCWFinish;
  Zip: TZipFile; Ini: TMemIniFile; Collection: IBookCollection;
  Store, OldURL, Root, IndexFile, SourceFile, SourceHash, IndexHash: string;
  HadStore: Boolean; StoreData: TBytes; Watch: TStopwatch; Authors, Books, Series: Integer;
  procedure SetServerList(Populated: Boolean);
  begin
    Ini:=TMemIniFile.Create(Store,TEncoding.UTF8);
    try
      Ini.EraseSection('GROUPS'); Ini.EraseSection('INPX');
      if Populated then
      begin
        Ini.WriteString('GROUPS','Group0','Fixture catalogues');
        Ini.WriteString('INPX','Inpx0','0;Fixture catalogue;Fixture description;server.inpx;unused');
      end;
      Ini.UpdateFile;
    finally Ini.Free; end;
  end;
begin
  RequireIsolatedRegression;
  Store:=Settings.SystemFileName[sfCollectionsStore];
  Require(TPath.GetFullPath(Store).StartsWith(TPath.GetFullPath(Settings.AppPath),True),
    'INPX wizard fixture would touch a non-private catalogue store');
  OldURL:=Settings.InpxURL; HadStore:=TFile.Exists(Store);
  if HadStore then StoreData:=TFile.ReadAllBytes(Store);
  Root:=TPath.Combine(Settings.AppPath,'local-inpx-source'); ForceDirectories(Root);
  IndexFile:=TPath.Combine(Root,'fb2.flibusta.lib.rus.ec.7z.inpx');
  SourceFile:=TPath.Combine(Root,'book.fb2');
  TFile.WriteAllText(SourceFile,'<?xml version="1.0" encoding="UTF-8"?>'+
    '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description><title-info>'+
    '<genre>prose_contemporary</genre><author><first-name>Test</first-name><last-name>Writer</last-name></author>'+
    '<book-title>Local INPX book</book-title><lang>ru</lang></title-info></description>'+
    '<body><section><p>Unchanged source book.</p></section></body></FictionBook>',TEncoding.UTF8);
  SourceHash:=THashSHA2.GetHashStringFromFile(SourceFile);
  Zip:=TZipFile.Create;
  try
    Zip.Open(IndexFile,zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes('Local INPX source regression'#13#10'local-source.hlc2'#13#10+
      IntToStr(CT_EXTERNAL_LOCAL_FB)+#13#10'Private fixture'),'collection.info');
    Zip.Add(TEncoding.UTF8.GetBytes('20261113'),'version.info');
    Zip.Add(TEncoding.UTF8.GetBytes('AUTHOR;GENRE;TITLE;SERIES;SERNO;FILE;SIZE;LIBID;DEL;EXT;DATE;LANG;FOLDER'),'structure.info');
    Zip.Add(TEncoding.UTF8.GetBytes('Writer,Test:'#4'prose_contemporary:Химия растворов:sf_new.test:sf_new.test:'#4'Local INPX book'#4#4#4'book'#4+
      IntToStr(TFile.GetSize(SourceFile))+#4'91002'#4'0'#4'fb2'#4'2026-11-13'#4'ru'#4'.'),'books.inp');
    Zip.Close;
  finally Zip.Free; end;
  IndexHash:=THashSHA2.GetHashStringFromFile(IndexFile);
  try
    Settings.InpxURL:=''; SetServerList(False);
    Host:=TForm.CreateNew(nil);
    try
      Source:=TframeNCWInpxSource.Create(Host); Source.Parent:=Host;
      Params:=Default(TNCWParams); Params.Operation:=otInpx; Source.Initialize(@Params);
      Require(Source.Activate(True),'Local page with no server did not activate');
      Require((Source.lvCollections.Items.Count=0) and not Source.rbDownload.Enabled,
        'Clean installation unexpectedly requires an INPX server');
      Require(Source.Deactivate(False),'Back navigation rejected an empty local path');
      Require(not Source.Deactivate(True),'Empty local INPX path was accepted');
      Source.edINPXPath.Text:=IndexFile+'.missing';
      Require(not Source.Deactivate(True),'Missing local INPX path was accepted');
      Source.edINPXPath.Text:=IndexFile;
      Require(Source.Deactivate(True) and (Params.Operation=otInpx) and
        (Params.INPXFile=IndexFile) and (Params.INPXUrl=''),
        'Local INPX still requires selection from the server catalogue list');
      SetServerList(True); Settings.InpxURL:='https://example.invalid/inpx';
      Require(Source.Activate(True) and (Source.lvCollections.Items.Count=1),'Fixture server list did not load');
      Source.rbDownload.Checked:=True; Source.OnSetINPXSource(Source.rbDownload);
      Require(Source.Deactivate(True) and (Params.Operation=otInpxDownload) and
        (Params.INPXUrl='https://example.invalid/inpx/server.inpx'),'Download source lost its selected catalogue');
      Source.lvCollections.Selected:=nil;
      Require(Source.Deactivate(False) and not Source.Deactivate(True),
        'Unselected download source asserts or accepts an undefined catalogue');
      Source.rbLocal.Checked:=True; Source.OnSetINPXSource(Source.rbLocal);
      Require(Source.Deactivate(True) and (Params.Operation=otInpx) and (Params.INPXUrl=''),
        'Switching from a server catalogue to a local INPX retained the download operation');
      SetServerList(False); Settings.InpxURL:='';
      Require(Source.Activate(True) and (Source.lvCollections.Items.Count=0),'Removed server entries remain in the list');
      Require(Source.Deactivate(True),'Local index stopped working after the server list became empty');
    finally Host.Free; end;
    Writeln('PASS local INPX source without server selected download missing file and backwards navigation'); Flush(Output);
    Wizard:=TInpxSourceWizard.Create(nil);
    try
      Wizard.Show; Wizard.ShowLocalSource;
      Source:=TframeNCWInpxSource(Wizard.FindComponent('frameNCWInpxSource'));
      Source.edINPXPath.Text:=IndexFile;
      Wizard.btnForward.Click;
      Names:=TframeNCWNameAndLocation(Wizard.FindComponent('frameNCWNameAndLocation'));
      Require(Assigned(Names) and Names.Visible and (Names.edCollectionName.Text='Local INPX source regression'),
        'Actual Next button did not read the local INPX header');
      Wizard.btnBackward.Click;
      Require(Source.Visible and (Source.edINPXPath.Text=IndexFile),'Back button lost the local source');
      Wizard.btnForward.Click;
      Names.edCollectionFile.Text:=TPath.Combine(Root,'registered.hlc2'); Names.edCollectionRoot.Text:=Root;
      Wizard.btnForward.Click;
      Finish:=TframeNCWFinish(Wizard.FindComponent('frameNCWFinish'));
      Watch:=TStopwatch.StartNew;
      while not Finish.Visible and (Watch.ElapsedMilliseconds<20000) do
      begin Application.ProcessMessages; CheckSynchronize(10); end;
      Require(Finish.Visible and Wizard.OperationSucceeded and Wizard.CommittedChanges and
        (Wizard.NewCollectionID>0),'Actual wizard did not finish importing the local INPX');
      Collection:=SystemDB.GetCollection(Wizard.NewCollectionID);
      Collection.GetStatistics(Authors,Books,Series);
      Require((Books=1) and (Authors=1),'Actual wizard imported an unexpected book count');
      var Book:TBookRecord;
      Collection.GetBookRecord(CreateBookKey(Collection.ResolveBookID('91002',0),Collection.CollectionID),Book,False);
      var SourceCodes:=TList<string>.Create;
      try
        for var Genre in Book.Genres do
          SourceCodes.Add(Genre.FB2GenreCode);
        Require((SourceCodes.Count=3) and SourceCodes.Contains('prose_contemporary') and
          SourceCodes.Contains('Химия растворов') and SourceCodes.Contains('sf_new.test'),
          'INPX lost one of the source codes: '+string.Join(', ',SourceCodes.ToArray));
      finally SourceCodes.Free; end;
      Writeln('PASS INPX preserves known and unknown genre codes on one book without extra unsorted links'); Flush(Output);
      Collection:=nil;
      TInpxSourceAccess(Source).Params^.Operation:=otInpxDownload;
      Require(Wizard.SourcePageVisible,'Download navigation hides its own source page');
      Wizard.Close;
    finally Collection:=nil; Wizard.Free; end;
    Require((THashSHA2.GetHashStringFromFile(SourceFile)=SourceHash) and
      (THashSHA2.GetHashStringFromFile(IndexFile)=IndexHash),'Wizard regression changed its input files');
    Writeln('PASS actual local INPX wizard next back completed collection one book and unchanged inputs'); Flush(Output);
  finally
    Settings.InpxURL:=OldURL;
    if HadStore then TFile.WriteAllBytes(Store,StoreData) else TFile.Delete(Store);
  end;
end;

procedure TestInpxNestedArchiveSource;
const
  BookXML = '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">'+
    '<body><section><p>Текст из вложенной папки.</p></section></body></FictionBook>';
var Wizard: TInpxSourceWizard; Source: TframeNCWInpxSource;
  Names: TframeNCWNameAndLocation; Finish: TframeNCWFinish;
  Zip: TZipFile; Collection: IBookCollection; Book: TBookRecord; Stream: TStream;
  Root, BooksRoot, IndexFile: string; Watch: TStopwatch; ID: Integer;
begin
  RequireIsolatedRegression;
  Root:=TPath.Combine(Settings.AppPath,'nested-inpx-source');
  BooksRoot:=TPath.Combine(Root,'fb2.Flibusta.Net');
  ForceDirectories(BooksRoot);
  IndexFile:=TPath.Combine(Root,'legacy-fb2.inpx');
  Zip:=TZipFile.Create;
  try
    Zip.Open(TPath.Combine(BooksRoot,'f.fb2-91002-91003.zip'),zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes(BookXML),'91002.fb2');
    Zip.Close;
    Zip.Open(IndexFile,zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes('Nested books'#13#10'nested-books.hlc2'#13#10+
      IntToStr(CT_EXTERNAL_LOCAL_FB)),'collection.info');
    Zip.Add(TEncoding.UTF8.GetBytes('20261101'),'version.inf');
    Zip.Add(TEncoding.UTF8.GetBytes('Автор,Имя:'#4'prose_contemporary:'#4'Книга из архива'#4#4#4'91002'#4+
      IntToStr(TEncoding.UTF8.GetByteCount(BookXML))+#4'91002'#4'0'#4'fb2'#4'2026-11-01'#4'ru'#4#4#4),
      'f.fb2-91002-91003.inp');
    Zip.Close;
  finally Zip.Free; end;
  Wizard:=TInpxSourceWizard.Create(nil);
  try
    Wizard.Show; Wizard.ShowLocalSource;
    Source:=TframeNCWInpxSource(Wizard.FindComponent('frameNCWInpxSource'));
    Source.edINPXPath.Text:=IndexFile;
    Wizard.btnForward.Click;
    Names:=TframeNCWNameAndLocation(Wizard.FindComponent('frameNCWNameAndLocation'));
    Require((Names.edCollectionName.Text='Nested books') and SameFileName(Names.edCollectionRoot.Text,BooksRoot),
      'INPX wizard missed the nested book archives');
    Names.edCollectionFile.Text:=TPath.Combine(Root,'nested-books.hlc2');
    Wizard.btnForward.Click;
    Finish:=TframeNCWFinish(Wizard.FindComponent('frameNCWFinish'));
    Watch:=TStopwatch.StartNew;
    while not Finish.Visible and (Watch.ElapsedMilliseconds<20000) do
    begin Application.ProcessMessages; CheckSynchronize(10); end;
    Require(Finish.Visible and Wizard.OperationSucceeded and Wizard.CommittedChanges,
      'INPX import did not finish for the nested archive');
    Collection:=SystemDB.GetCollection(Wizard.NewCollectionID);
    Require(Integer(Collection.GetProperty(PROP_DATAVERSION))=20261101,'version.inf was not imported');
    ID:=Collection.ResolveBookID('91002',0);
    Require(ID>0,'INPX lost the indexed book');
    Collection.GetBookRecord(CreateBookKey(ID,Collection.CollectionID),Book,False);
    Require(Book.Title='Книга из архива','The UTF-8 title was changed');
    Stream:=Book.GetBookStream;
    try
      Require(Assigned(Stream),'Nested archive did not resolve from the imported collection');
      var Text:=TStringStream.Create('',TEncoding.UTF8);
      try Text.CopyFrom(Stream,0); Require(Text.DataString=BookXML,'Wrong FB2 bytes'); finally Text.Free; end;
    finally Stream.Free; end;
    Collection:=nil;
    Wizard.Close;
  finally Collection:=nil; Wizard.Free; end;
  Writeln('PASS local INPX wizard finds nested archives and imports version.inf'); Flush(Output);
end;

procedure TestInpxExtractedFolders;
const
  FB2 = '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">'+
    '<body><section><p>Книга %s</p></section></body></FictionBook>';
var Root, IndexFile: string; Collection: IBookCollection; CID: Integer; Zip: TZipFile;
  function Row(const ID: string): string;
  begin
    Result:='Автор,Имя:'#4'prose_contemporary:'#4'Книга '+ID+#4#4#4+ID+#4'123'#4+ID+
      #4'0'#4'fb2'#4'2026-11-01'#4'ru'#4#4#4#13#10;
  end;
  function WriteBook(const Folder, ID:string):string;
  begin
    ForceDirectories(Root+Folder);
    Result:=Root+Folder+'\'+ID+'.fb2';
    TFile.WriteAllBytes(Result,TEncoding.UTF8.GetBytes(Format(FB2,[ID])));
  end;
  function Lookup(const ID:string):TBookRecord;
  begin
    var LocalID:=Collection.ResolveBookID(ID,0);
    Require(LocalID>0,'Missing INPX row '+ID);
    Collection.GetBookRecord(CreateBookKey(LocalID,CID),Result,False);
  end;
  procedure RemoveOne(const ID, Target, Neighbour: string);
  var Operation:TBookDeletionOperation; Status:TBookDeletionOperationStatus;
  begin
    var Book:=Lookup(ID);
    Writeln('TRACE INPX ', ID, ' folder=',Book.Folder,' format=',Ord(Book.GetBookFormat)); Flush(Output);
    Require((Book.GetBookFormat=bfFb2) and SameFileName(Book.GetBookFileName,Target),
      'INPX did not bind the exact extracted file '+ID);
    var Hash:=THashSHA2.GetHashStringFromFile(Neighbour);
    Require(THashSHA2.GetHashStringFromFile(PrepareReaderFile(Book,True))=THashSHA2.GetHashStringFromFile(Target),
      'Reader did not open the selected file '+ID);
    Operation:=TBookDeletionOperation.Create(TBookDeletionBinding.Capture(SystemDB.GetCollectionInfo(CID),
      [Book],True),Settings.SystemFileName[sfSystemDB],Root+'journal');
    try
      Operation.Start; Operation.WaitFor; Status:=Operation.Status;
      Require(not Assigned(Operation.FatalException) and (Status.Error='') and (Status.CompletedBooks=1),
        'Extracted file deletion failed '+Status.Error);
    finally Operation.Free; end;
    Require(not FileExists(Target) and (Collection.ResolveBookID(ID,0)<=0) and
      (Hash=THashSHA2.GetHashStringFromFile(Neighbour)),'Deletion affected the wrong book '+ID);
  end;
begin
  RequireIsolatedRegression;
  Root:=IncludeTrailingPathDelimiter(Settings.AppPath+'extracted-inpx');
  var A:=WriteBook('f.fb2-1-2','1');
  var B:=WriteBook('f.fb2-1-2','2');
  var C:=WriteBook('batch.zip','3');
  var D:=WriteBook('batch.zip','4');
  var E:=WriteBook('normal','5');
  WriteBook('conflict','6');
  WriteBook('conflict.zip','6');
  IndexFile:=Root+'books.inpx';
  Zip:=TZipFile.Create;
  try
    Zip.Open(Root+'normal.zip',zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes(Format(FB2,['archived'])),'5.fb2');
    Zip.Close;
    Zip.Open(IndexFile,zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes('Extracted books'#13#10'books.hlc2'#13#10+
      IntToStr(CT_EXTERNAL_LOCAL_FB)),'collection.info');
    Zip.Add(TEncoding.UTF8.GetBytes(Row('1')+Row('2')),'f.fb2-1-2.inp');
    Zip.Add(TEncoding.UTF8.GetBytes(Row('3')+Row('4')),'batch.inp');
    Zip.Add(TEncoding.UTF8.GetBytes(Row('5')),'normal.inp');
    Zip.Add(TEncoding.UTF8.GetBytes(Row('6')),'conflict.inp');
    Zip.Close;
  finally Zip.Free; end;
  CID:=SystemDB.CreateCollection('Extracted books',Root,Root+'books.hlc2',
    CT_EXTERNAL_LOCAL_FB,Settings.AppPath+'genres_fb2.glst');
  var Importer:=TImportInpxThread.Create(CID,IndexFile,gtFb2);
  try
    Importer.Start; Importer.WaitFor;
    Require(not Assigned(Importer.FatalException),'Extracted INPX import failed');
  finally Importer.Free; end;
  Collection:=SystemDB.GetCollection(CID);
  RemoveOne('1',A,B);
  RemoveOne('3',C,D);
  Require(SameFileName(Lookup('2').GetBookFileName,B) and SameFileName(Lookup('4').GetBookFileName,D),
    'INPX lost neighbouring records');
  Require((Lookup('5').GetBookFormat=bfFb2Archive) and FileExists(E),'Directory shadowed an existing ZIP');
  Require(Lookup('6').GetBookFormat=bfFb2Archive,'Ambiguous directory silently selected');
  Writeln('PASS INPX opens extracted folders with and without .zip, deletes a single file, preserves neighbours and prefers real archives');
  Flush(Output);
end;

procedure TestInpxStoredFolders;
const
  Body='<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0">'+
    '<body><section><p>Одна книга во внутреннем ZIP.</p></section></body></FictionBook>';
  Header='AUTHOR;GENRE;TITLE;SERIES;SERNO;FILE;SIZE;LIBID;DEL;EXT;DATE;INSNO;FOLDER;LANG;LIBRATE;KEYWORDS;';
var Wizard:TInpxSourceWizard; Collection:IBookCollection; CID:Integer;
  function Row(const ID, Ext, Folder, Name: string):string;
  begin
    Result:='Автор,Имя:'#4'prose_contemporary:'#4'Книга '+ID+#4#4#4+Name+#4'123'#4+ID+#4'0'#4+
      Ext+#4'2026-11-01'#4'7'#4+Folder+#4'ru'#4#4#4#13#10;
  end;
  function Book(const ID:string):TBookRecord;
  begin
    var LocalID:=Collection.ResolveBookID(ID,0);
    Require(LocalID>0,'Missing INPX record '+ID);
    Collection.GetBookRecord(CreateBookKey(LocalID,CID),Result,False);
  end;
begin
  RequireIsolatedRegression;
  var Root:=IncludeTrailingPathDelimiter(Settings.AppPath+'inpx-explicit');
  var BooksRoot:=Root+'Flibusta';
  var U:=BooksRoot+'\f.usr-10-12\';
  var F:=BooksRoot+'\f.fb2-20-21.zip\';
  ForceDirectories(U); ForceDirectories(F);
  TFile.WriteAllText(U+'Книга 10.txt','Отдельный файл.',TEncoding.UTF8);
  TFile.WriteAllText(U+'12.txt','Соседняя книга.',TEncoding.UTF8);
  TFile.WriteAllBytes(F+'20.fb2',TEncoding.UTF8.GetBytes(Body));
  var Hash:=THashSHA2.GetHashStringFromFile(U+'12.txt');
  var IndexFile:=Root+'combined.inpx';
  var Zip:=TZipFile.Create;
  try
    Zip.Open(U+'11.zip',zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes(Body),'test.fb2');
    Zip.Close;
    Zip.Open(IndexFile,zmWrite);
    Zip.Add(TEncoding.UTF8.GetBytes('Combined books'#13#10'combined.hlc2'#13#10+
      IntToStr(CT_EXTERNAL_LOCAL_FB)),'collection.info');
    Zip.Add(TEncoding.UTF8.GetBytes(Header),'structure.info');
    Zip.Add(TEncoding.UTF8.GetBytes('f.usr-10-12.zip'#13#10'f.fb2-20-21.zip'#13#10),'archives.info');
    Zip.Add(TEncoding.UTF8.GetBytes(Row('10','txt','f.usr-10-12.zip','Книга 10')+
      Row('20','fb2','f.fb2-20-21.zip','20')+Row('11','zip','f.usr-10-12.zip','11')),'genre-a.inp');
    Zip.Add(TEncoding.UTF8.GetBytes(Row('12','txt','f.usr-10-12.zip','12')+
      Row('13','txt','f.usr-10-12.zip','bad*name')+Row('14','txt','other.zip','14')),'genre-b.inp');
    Zip.Close;
  finally Zip.Free; end;
  Wizard:=TInpxSourceWizard.Create(nil);
  try
    Wizard.Show; Wizard.ShowLocalSource;
    TframeNCWInpxSource(Wizard.FindComponent('frameNCWInpxSource')).edINPXPath.Text:=IndexFile;
    Wizard.btnForward.Click;
    var Names:=TframeNCWNameAndLocation(Wizard.FindComponent('frameNCWNameAndLocation'));
    Require(SameFileName(Names.edCollectionRoot.Text,BooksRoot),'Wizard missed extracted archives.info root');
    Names.edCollectionFile.Text:=Root+'combined.hlc2';
    Wizard.btnForward.Click;
    var Finish:=TframeNCWFinish(Wizard.FindComponent('frameNCWFinish'));
    var Watch:=TStopwatch.StartNew;
    while not Finish.Visible and (Watch.ElapsedMilliseconds<20000) do
    begin Application.ProcessMessages; CheckSynchronize(10); end;
    Require(Finish.Visible and Wizard.OperationSucceeded and Wizard.CommittedChanges,'Combined INPX import failed');
    CID:=Wizard.NewCollectionID;
    Wizard.Close;
  finally Wizard.Free; end;
  Collection:=SystemDB.GetCollection(CID);
  var TextBook:=Book('10'); var InnerZip:=Book('11'); var FB:=Book('20');
  Require(SameFileName(PrepareReaderFile(TextBook,True),U+'Книга 10.txt') and
    SameFileName(PrepareReaderFile(FB,True),F+'20.fb2'),'Wrong path in mixed INPX');
  Require(IsWholeBookArchive(InnerZip) and
    (THashSHA2.GetHashStringFromFile(PrepareReaderFile(InnerZip,True))=THashSHA2.GetHashStringFromFile(F+'20.fb2')),
    'Reader missed the inner ZIP');
  Require((Book('13').GetBookFormat=bfRawArchive) and (Book('14').GetBookFormat=bfRawArchive),
    'An altered or unresolved name became a loose deletion target');
  var Op:=TBookDeletionOperation.Create(TBookDeletionBinding.Capture(SystemDB.GetCollectionInfo(CID),
    [TextBook,FB,InnerZip],True),Settings.SystemFileName[sfSystemDB],Root+'journal');
  try
    Op.Start; Op.WaitFor;
    var State:=Op.Status;
    Require(not Assigned(Op.FatalException) and (State.Error='') and (State.CompletedBooks=3),
      'Mixed deletion failed '+State.Stage+' '+State.Archive+' '+State.Error);
  finally Op.Free; end;
  Require(not FileExists(U+'Книга 10.txt') and not FileExists(U+'11.zip') and not FileExists(F+'20.fb2') and
    (Collection.ResolveBookID('10',0)<=0) and (Collection.ResolveBookID('11',0)<=0) and
    (Collection.ResolveBookID('20',0)<=0) and (THashSHA2.GetHashStringFromFile(Book('12').GetBookFileName)=Hash),
    'Removing a mixed group did not preserve the neighbouring record and file');
  Writeln('PASS combined INPX wizard resolves stored FB2 and USR folders, reads an inner ZIP and deletes only selected files');
  Flush(Output);
end;
