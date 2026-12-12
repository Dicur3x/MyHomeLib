procedure TestFB2Encoding;
const
  UTF8Title = 'Книга с неверной кодировкой';
  RealTitle = 'Отпуск';
  RealBody = 'Громада аэропорта';
  CyrillicBody = 'Текст в исходной кодировке ё';
  Sample = '<?xml version="1.0" encoding="windows-1251"?>' +
    '<FictionBook xmlns="http://www.gribuser.ru/xml/fictionbook/2.0"><description><title-info>' +
    '<genre>prose_contemporary</genre><author><last-name>Сорокин</last-name></author>' +
    '<book-title>'+UTF8Title+'</book-title><lang>ru</lang></title-info>' +
    '<publish-info><publisher>Русский издатель</publisher></publish-info></description>' +
    '<body><section><p>'+CyrillicBody+'</p></section></body></FictionBook>';
var
  Folder, Profile, ArchiveRoot, ExactArchive, ImportedArchive, LegacyFile, ReadFile, ErrorText, Hash: string;
  SystemData: ISystemData;
  Catalog: IBookCollection;
  Stored: TBookRecord;
  Worker: TOOFB2Worker;
  Reader: TReaderDocument;
  MetadataReader: TFB2PublisherMetadataReader;
  Series: TFB2PublisherSeries;
  Bytes, Mixed: TBytes;
  Legacy: TEncoding;
  Member, OutputStream: TStream;
  Archive: TZipFile;
  CID: Integer;
  SavedSort: Boolean;

  procedure CheckDescription(Stream: TStream; const Expected: string);
  begin
    Require(LoadFB2Description(Stream,False).Description.Titleinfo.Booktitle.Text=Expected,
      'FB2 description changed the book title');
  end;

begin
  RequireIsolatedRegression;
  Folder:=IncludeTrailingPathDelimiter(TPath.Combine(Settings.AppPath,'fb2-encoding-'+TGUID.NewGuid.ToString));
  ArchiveRoot:=Folder+'archives\';
  ForceDirectories(ArchiveRoot);
  Profile:=Folder+'system.sqlite';
  TSystemData_SQLite.CreateSystemTables(Profile);
  SystemData:=TSystemData_SQLite.Create(Profile);
  Reader:=TReaderDocument.Create;
  SavedSort:=Settings.EnableSort;
  Settings.EnableSort:=False;
  try
    LegacyFile:=Folder+'legacy.fb2';
    Legacy:=TEncoding.GetEncoding(1251);
    try TFile.WriteAllBytes(LegacyFile,Legacy.GetBytes(Sample)); finally Legacy.Free; end;
    Require(LoadFictionBook(LegacyFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'Ordinary Windows-1251 import changed the title');
    Reader.Load(LegacyFile);
    Require(Reader.PlainText.Contains(CyrillicBody),'Ordinary Windows-1251 reader changed the text');

    Bytes:=TEncoding.UTF8.GetBytes(Sample);
    ReadFile:=Folder+'misdeclared.fb2';
    TFile.WriteAllBytes(ReadFile,Bytes);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'Loose FB2 import did not recognize the real encoding');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody),'Misdeclared UTF-8 reader did not recover text');

    ReadFile:=Folder+'unicode.fb2';
    TFile.WriteAllText(ReadFile,Sample,TEncoding.UTF8);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'UTF-8 BOM did not take precedence');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody),'UTF-8 BOM reader changed the text');

    TFile.WriteAllText(ReadFile,Sample.Replace('windows-1251','utf-16'),TEncoding.Unicode);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'UTF-16 import changed the title');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody),'UTF-16 reader changed the text');

    var RepairSource:=Sample.Replace('windows-1251','UTF-8').Replace(
      '<p>'+CyrillicBody+'</p>','<p>'+CyrillicBody+' & текст</p></title>');
    TFile.WriteAllText(ReadFile,RepairSource,TEncoding.UTF8);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'An unambiguous FB2 markup error blocked the catalogue metadata');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody+' & текст') and
      Reader.Warnings.Text.Contains('Исправлена разметка FB2'),
      'FB2 markup recovery lost its literal text or warning');
    Member:=TFileStream.Create(ReadFile,fmOpenRead or fmShareDenyWrite);
    try ConvertToTxt(Folder+'repaired.txt',enUTF8,Member); finally Member.Free; end;
    Require(TFile.ReadAllText(Folder+'repaired.txt',TEncoding.UTF8).Contains(CyrillicBody+' & текст'),
      'TXT export lost the repaired FB2 text');
    Require(TFile.ReadAllText(ReadFile,TEncoding.UTF8)=RepairSource,'FB2 markup recovery changed its source');

    var NamedEntities := Sample.Replace('windows-1251','UTF-8').Replace(UTF8Title,UTF8Title+'&hellip;').Replace(
      CyrillicBody,CyrillicBody+'&nbsp;&hellip;');
    TFile.WriteAllText(ReadFile,NamedEntities,TEncoding.UTF8);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title+'…',
      'Import could not recover the named entity already supported by the reader');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody+#$00A0+'…'),'Reader changed the supported entity in the book text');
    Member:=TFileStream.Create(ReadFile,fmOpenRead or fmShareDenyWrite);
    try ConvertToTxt(Folder+'named-entities.txt',enUTF8,Member); finally Member.Free; end;
    Require(TFile.ReadAllText(Folder+'named-entities.txt',TEncoding.UTF8).Contains(CyrillicBody+#$00A0+'…') and
      (TFile.ReadAllText(ReadFile,TEncoding.UTF8)=NamedEntities),'Export changed the recovered text or original source');
    Writeln('PASS import, reader and TXT export agree on supported named entities in FB2');

    var TailSource:=Sample.Replace('windows-1251','UTF-8').Replace(
      '<section><p>','<section><!-- </section> --><section><p>').Replace('</section></body></FictionBook>','')+#13#10;
    TFile.WriteAllText(ReadFile,TailSource,TEncoding.UTF8);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'Missing outer tags blocked FB2 import');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody) and Reader.Warnings.Text.Contains('Полноту текста подтвердить нельзя'),
      'Outer tags recovery lost text or the incomplete-source warning');
    Member:=TFileStream.Create(ReadFile,fmOpenRead or fmShareDenyWrite);
    try ConvertToTxt(Folder+'repaired-tail.txt',enUTF8,Member); finally Member.Free; end;
    Require(TFile.ReadAllText(Folder+'repaired-tail.txt',TEncoding.UTF8).Contains(CyrillicBody),
      'TXT export lost the FB2 text after closing outer tags');
    Require(TFile.ReadAllText(ReadFile,TEncoding.UTF8)=TailSource,'Outer tags recovery changed its source');

    var OpenParagraph:=TailSource+'<p id="last">Последние &amp; доступные слова';
    TFile.WriteAllText(ReadFile,OpenParagraph,TEncoding.UTF8);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'An open final paragraph blocked FB2 import');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains('Последние & доступные слова') and
      Reader.Warnings.Text.Contains('Полноту текста подтвердить нельзя'),
      'Final paragraph recovery lost text or its warning');
    Member:=TFileStream.Create(ReadFile,fmOpenRead or fmShareDenyWrite);
    try ConvertToTxt(Folder+'repaired-paragraph.txt',enUTF8,Member); finally Member.Free; end;
    Require(TFile.ReadAllText(Folder+'repaired-paragraph.txt',TEncoding.UTF8).Contains('Последние & доступные слова'),
      'TXT export lost the open final paragraph');
    Require(TFile.ReadAllText(ReadFile,TEncoding.UTF8)=OpenParagraph,'Final paragraph recovery changed its source');

    for var Broken in [OpenParagraph+' &amp', OpenParagraph+'</pa', TailSource+'</sect',
      TailSource+'Оборванный текст', TailSource+'<p><strong>Оборванный тег'] do
    begin
      TFile.WriteAllText(ReadFile,Broken,TEncoding.UTF8);
      var Rejected:=False;
      try Reader.Load(ReadFile); except on E:Exception do Rejected:=True; end;
      Require(Rejected,'Invalid FB2 markup was silently completed');
    end;
    Writeln('PASS FB2 closes outer tags for import, reading with a warning and TXT export');
    Writeln('PASS FB2 retains text from an open final paragraph');

    var Sound := Sample.Replace('windows-1251','UTF-8');
    var Padding := Sound+#0#0#0;
    TFile.WriteAllText(ReadFile,Padding,TEncoding.UTF8);
    Require(LoadFictionBook(ReadFile).Description.Titleinfo.Booktitle.Text=UTF8Title,
      'Zero padding after the document blocked FB2 import');
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody) and (Reader.SkippedImages=0),
      'Zero padding after the document changed the FB2 content');
    Require(TFile.ReadAllText(ReadFile,TEncoding.UTF8)=Padding,'Padding recovery changed its source');

    var Images := Sound.Replace('xmlns=','xmlns:l="http://www.w3.org/1999/xlink" xmlns=').Replace(
      '</section></body></FictionBook>',
      '<image l:href="#bad.png"/><image l:href="#good.png"/></section></body>'+
      '<binary id="bad.png" content-type="image/png">AB'+#0#0+'CD</binary>'+
      '<binary id="good.png" content-type="image/png">'+
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGMQMgn7DwAClAGcHVtGXwAAAABJRU5ErkJggg=='+
      '</binary></FictionBook>');
    TFile.WriteAllText(ReadFile,Images,TEncoding.UTF8);
    Member:=TFileStream.Create(ReadFile,fmOpenRead or fmShareDenyWrite);
    try
      var Damaged: Integer;
      Require((LoadFictionBook(Member,Damaged).Description.Titleinfo.Booktitle.Text=UTF8Title) and (Damaged=1),
        'One damaged FB2 attachment blocked the book or was not reported');
      ConvertToTxt(Folder+'repaired-attachment.txt',enUTF8,Member);
    finally Member.Free; end;
    Reader.Load(ReadFile);
    Require(Reader.PlainText.Contains(CyrillicBody) and Reader.PlainText.Contains('[Изображение не читается.]') and
      (Reader.ImageCount=1) and (Reader.SkippedImages=1) and Reader.Warnings.Text.Contains('Повреждённых вложений FB2: 1'),
      'Attachment recovery lost readable text or failed to distinguish the two images');
    Require(TFile.ReadAllText(Folder+'repaired-attachment.txt',TEncoding.UTF8).Contains(CyrillicBody) and
      (TFile.ReadAllText(ReadFile,TEncoding.UTF8)=Images),'Attachment recovery lost exported text or changed its source');

    // Independent recoverable errors should compose, including through the
    // catalogue and conversion paths that load a repaired working stream.
    for var Combined in [RepairSource+#0#0,Images.Replace(CyrillicBody,CyrillicBody+' & текст')+#0] do
    begin
      TFile.WriteAllText(ReadFile,Combined,TEncoding.UTF8);
      var ExpectedDamaged := Ord(Combined.Contains('bad.png'));
      var ExportPath := Folder+'combined-'+IntToStr(ExpectedDamaged)+'.txt';
      Member:=TFileStream.Create(ReadFile,fmOpenRead or fmShareDenyWrite);
      try
        var Damaged: Integer;
        Require((LoadFictionBook(Member,Damaged).Description.Titleinfo.Booktitle.Text=UTF8Title) and
          (Damaged=ExpectedDamaged),'Combined FB2 damage prevented metadata recovery');
        ConvertToTxt(ExportPath,enUTF8,Member);
      finally Member.Free; end;
      Reader.Load(ReadFile);
      Require(Reader.PlainText.Contains(CyrillicBody+' & текст') and
        Reader.Warnings.Text.Contains('Исправлена разметка FB2') and
        (Reader.SkippedImages=ExpectedDamaged) and (Reader.ImageCount=ExpectedDamaged) and
        ((ExpectedDamaged=0) or Reader.Warnings.Text.Contains('Повреждённых вложений FB2: 1')),
        'Combined FB2 damage lost text, images or diagnostics');
      Require(TFile.ReadAllText(ExportPath,TEncoding.UTF8).Contains(CyrillicBody+' & текст') and
        (TFile.ReadAllText(ReadFile,TEncoding.UTF8)=Combined),'Combined FB2 export lost text or changed its source');
    end;
    Writeln('PASS FB2 combined padding, markup and attachment recovery preserves text, images and original bytes');

    for var Invalid in [Sound.Replace(CyrillicBody,'Текст'+#0+'книги'),
      Images.Replace(CyrillicBody,'Текст'+#0+'книги & текст'),
      OpenParagraph+#0,
      Sound.Replace(CyrillicBody,'<![CDATA[<binary>AB'+#0+'CD</binary>]]>'),
      Sound+#0+'Повреждённый хвост'] do
    begin
      TFile.WriteAllText(ReadFile,Invalid,TEncoding.UTF8);
      var Rejected:=False;
      try LoadFictionBook(ReadFile); except on E:EReadError do Rejected:=True; end;
      Require(Rejected,'FB2 with a zero byte outside supported locations was accepted');
    end;
    Writeln('PASS FB2 ignores trailing zero padding and preserves text and sound images around damaged attachments');

    Mixed:=Copy(Bytes);
    Mixed[High(Mixed)]:=$FF;
    Require(not unit_FB2Encoding.RepairFB2UTF8Declaration(Mixed),
      'Malformed UTF-8 later in the file was accepted');

    ImportedArchive:=ArchiveRoot+'sample.zip';
    ExactArchive:=GetEnvironmentVariable('HOMELIB_FB2_ENCODING_FIXTURE');
    if ExactArchive<>'' then
      TFile.Copy(ExactArchive,ImportedArchive,False)
    else
    begin
      Archive:=TZipFile.Create;
      try
        Archive.Open(ImportedArchive,zmWrite);
        Archive.Add(Bytes,'sample.fb2');
      finally Archive.Free; end;
    end;
    Hash:=THashSHA2.GetHashStringFromFile(ImportedArchive);
    CID:=SystemData.CreateCollection('FB2 encoding import',ArchiveRoot,Folder+'catalog.hlc2',
      CT_EXTERNAL_LOCAL_FB,Settings.SystemFileName[sfGenresFB2]);
    Worker:=TOOFB2Worker.Create(CID,afZip);
    Worker.FixtureProfile:=Profile;
    try
      TOORun(Worker);
      Require(Worker.Success and Worker.CommittedChanges,'FB2 archive import failed');
    finally Worker.Free; end;
    Require(TOOBookCount(SystemData,CID)=1,'FB2 archive import lost the book');

    Catalog:=SystemData.GetCollection(CID,True);
    Catalog.GetBookRecord(CreateBookKey(1,CID),Stored,True);
    if ExactArchive<>'' then Require(Stored.Title=RealTitle,'Wrong title from supplied ZIP')
    else Require(Stored.Title=UTF8Title,'Wrong title from synthetic ZIP');
    Member:=OpenBookMetadataSource(Stored);
    try CheckDescription(Member,Stored.Title); finally Member.Free; end;
    Member:=OpenBookMetadataSource(Stored);
    try CheckDescription(Member,Stored.Title); finally Member.Free; end;
    Member:=Stored.GetBookStream(False,False);
    try
      Require(Assigned(Member) and (Member.Size>0),'Imported archive member cannot be reopened');
      CheckDescription(Member,Stored.Title);
      Member.Position:=0;
      MetadataReader:=TFB2PublisherMetadataReader.Create;
      try
        Require(MetadataReader.Read(Member,Series,ErrorText)=fmsComplete,
          'Streaming FB2 metadata failed: '+ErrorText);
        if ExactArchive='' then
          Require(MetadataReader.LastPublisher='Русский издатель','Streaming metadata changed the publisher');
      finally MetadataReader.Free; end;
      Member.Position:=0;
      ReadFile:=Folder+'reopened.fb2';
      OutputStream:=TFileStream.Create(ReadFile,fmCreate);
      try OutputStream.CopyFrom(Member,0); finally OutputStream.Free; end;
    finally Member.Free; end;
    Reader.Load(ReadFile);
    if ExactArchive<>'' then Require((Reader.Title=RealTitle) and Reader.PlainText.Contains(RealBody),
      'Reader did not recover the supplied ZIP')
    else Require(Reader.PlainText.Contains(CyrillicBody),'Reader did not recover the imported archive');
    Require(THashSHA2.GetHashStringFromFile(ImportedArchive)=Hash,'Original ZIP bytes changed');
    Writeln('PASS FB2 encoding across metadata import and reader; supplied ZIP=',Ord(ExactArchive<>''));
  finally
    Catalog:=nil;
    SystemData:=nil;
    Settings.EnableSort:=SavedSort;
    Reader.Free;
  end;
end;
