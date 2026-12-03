unit unit_BookConversionRequirements;

interface

uses System.SysUtils, System.Classes;

// Inspect the already resolved book, never an unselected archive member.
// Unknown dependencies are left to the real decoder rather than guessed.
function MissingBookConversionComponents(const AppPath, SourceFile, Extension: string;
  InspectImages: Boolean; const IsCanceled: TFunc<Boolean> = nil;
  const TargetExtension: string = ''; const OutputProfile: string = ''): TArray<string>;
function ValidFB2Copy(const Stream: TStream; const IsCanceled: TFunc<Boolean>): Boolean;
function AdvancedBookOutputExtension(const Profile: string): string;
function AdvancedWriterComponent(const Ext, Profile: string): string;
procedure RecordBookConversionUse(const ResolvedExtension: string;
  const TargetExtension: string = ''; const OutputProfile: string = '');

implementation

uses System.StrUtils, System.Generics.Collections, System.Variants,
  System.Win.ComObj, System.IOUtils, Winapi.Windows, Winapi.ActiveX, Winapi.MSXML,
  unit_ProgramUpdateInstaller, unit_FormatComponents, unit_MHLArchiveHelpers,
  unit_ComponentUsage, unit_BookConversion, unit_BookSavePolicy;

type
  TFB2ImageProbe = class(TInterfacedObject, ISAXContentHandler)
  private
    FReferences, FBinaries: TDictionary<string,Boolean>;
    FCancel: TFunc<Boolean>;
    FValidateStructure, FRootFound, FBodyFound: Boolean;
    FDepth: Integer;
    function ContinueReading: HResult;
    function Attribute(const Values: ISAXAttributes; const Name: string;
      XLink: Boolean = False): string;
  public
    Found, Canceled: Boolean;
    constructor Create(const IsCanceled: TFunc<Boolean>; ValidateStructure: Boolean);
    destructor Destroy; override;
    function putDocumentLocator(const pLocator: ISAXLocator): HResult; stdcall;
    function startDocument: HResult; stdcall;
    function endDocument: HResult; stdcall;
    function startPrefixMapping(var pwchPrefix: Word; cchPrefix: Integer;
      var pwchUri: Word; cchUri: Integer): HResult; stdcall;
    function endPrefixMapping(var pwchPrefix: Word; cchPrefix: Integer): HResult; stdcall;
    function startElement(var pwchNamespaceUri: Word; cchNamespaceUri: Integer;
      var pwchLocalName: Word; cchLocalName: Integer; var pwchQName: Word;
      cchQName: Integer; const pAttributes: ISAXAttributes): HResult; stdcall;
    function endElement(var pwchNamespaceUri: Word; cchNamespaceUri: Integer;
      var pwchLocalName: Word; cchLocalName: Integer; var pwchQName: Word;
      cchQName: Integer): HResult; stdcall;
    function characters(var pwchChars: Word; cchChars: Integer): HResult; stdcall;
    function ignorableWhitespace(var pwchChars: Word; cchChars: Integer): HResult; stdcall;
    function processingInstruction(var pwchTarget: Word; cchTarget: Integer;
      var pwchData: Word; cchData: Integer): HResult; stdcall;
    function skippedEntity(var pwchName: Word; cchName: Integer): HResult; stdcall;
  end;

constructor TFB2ImageProbe.Create(const IsCanceled: TFunc<Boolean>; ValidateStructure: Boolean);
begin
  inherited Create; FCancel:=IsCanceled; FValidateStructure:=ValidateStructure;
  if not FValidateStructure then
  begin FReferences:=TDictionary<string,Boolean>.Create; FBinaries:=TDictionary<string,Boolean>.Create; end;
end;
destructor TFB2ImageProbe.Destroy;
begin FReferences.Free; FBinaries.Free; inherited; end;

function TFB2ImageProbe.ContinueReading: HResult;
begin
  Result:=S_OK;
  try
    if Assigned(FCancel) and FCancel() then begin Canceled:=True; Exit(E_ABORT); end;
    if Found then Exit(E_ABORT);
    // A hint must not build an unbounded index for a malformed input.
    if not FValidateStructure and (FReferences.Count+FBinaries.Count>32768) then Result:=E_ABORT;
  except Canceled:=True; Result:=E_ABORT; end;
end;

function TFB2ImageProbe.Attribute(const Values: ISAXAttributes; const Name: string; XLink: Boolean): string;
var Count, Size: Integer; Text: PWord1; Namespace, Local: string;
begin
  Result:=''; OleCheck(Values.getLength(Count));
  for var I:=0 to Count-1 do
  begin
    OleCheck(Values.getLocalName(I,Text,Size)); SetString(Local,PWideChar(Text),Size);
    if Local<>Name then Continue;
    OleCheck(Values.getURI(I,Text,Size)); SetString(Namespace,PWideChar(Text),Size);
    if (Namespace<>'') and not (XLink and (Namespace='http://www.w3.org/1999/xlink')) then Continue;
    OleCheck(Values.getValue(I,Text,Size));
    if Size<=2048 then SetString(Result,PWideChar(Text),Size);
    Exit;
  end;
end;

function TFB2ImageProbe.startElement(var pwchNamespaceUri: Word; cchNamespaceUri: Integer;
  var pwchLocalName: Word; cchLocalName: Integer; var pwchQName: Word;
  cchQName: Integer; const pAttributes: ISAXAttributes): HResult;
var Namespace, Name, ID, MIME: string;
begin
  Result:=ContinueReading; if Failed(Result) then Exit;
  try
    Inc(FDepth);
    SetString(Namespace,PWideChar(@pwchNamespaceUri),cchNamespaceUri);
    if (Namespace<>'') and (Namespace<>'http://www.gribuser.ru/xml/fictionbook/2.0') and
      (Namespace<>'http://www.gribuser.ru/xml/fictionbook/2.1') and
      (Namespace<>'http://www.gribuser.ru/xml/fictionbook/2.2') and
      (Namespace<>'http://www.gribuser.ru/xml/fictionbook/2.01') then Exit;
    SetString(Name,PWideChar(@pwchLocalName),cchLocalName);
    if FValidateStructure then
    begin
      if FDepth=1 then FRootFound:=Name='FictionBook'
      else if (FDepth=2) and (Name='body') then FBodyFound:=FRootFound;
      Exit;
    end;
    if Name='image' then
    begin
      ID:=Attribute(pAttributes,'href',True);
      if ID.StartsWith('#') and (Length(ID)>1) then
      begin ID:=ID.Substring(1); FReferences.AddOrSetValue(ID,True); Found:=FBinaries.ContainsKey(ID); end;
    end
    else if Name='binary' then
    begin
      ID:=Attribute(pAttributes,'id'); MIME:=LowerCase(Attribute(pAttributes,'content-type'));
      if (ID<>'') and (IndexText(MIME,['image/jpeg','image/jpg','image/png','image/gif','image/bmp',
        'image/tiff','image/webp','image/jxl'])>=0) then
      begin FBinaries.AddOrSetValue(ID,True); Found:=FReferences.ContainsKey(ID); end;
    end;
    Result:=ContinueReading;
  except Result:=E_FAIL; end;
end;

function TFB2ImageProbe.putDocumentLocator(const pLocator: ISAXLocator): HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.startDocument: HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.endDocument: HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.startPrefixMapping(var pwchPrefix: Word; cchPrefix: Integer;
  var pwchUri: Word; cchUri: Integer): HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.endPrefixMapping(var pwchPrefix: Word; cchPrefix: Integer): HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.endElement(var pwchNamespaceUri: Word; cchNamespaceUri: Integer;
  var pwchLocalName: Word; cchLocalName: Integer; var pwchQName: Word; cchQName: Integer): HResult;
begin Dec(FDepth); Result:=ContinueReading; end;
function TFB2ImageProbe.characters(var pwchChars: Word; cchChars: Integer): HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.ignorableWhitespace(var pwchChars: Word; cchChars: Integer): HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.processingInstruction(var pwchTarget: Word; cchTarget: Integer;
  var pwchData: Word; cchData: Integer): HResult;
begin Result:=ContinueReading; end;
function TFB2ImageProbe.skippedEntity(var pwchName: Word; cchName: Integer): HResult;
begin Result:=ContinueReading; end;

function InspectFB2(const Stream: TStream; const IsCanceled: TFunc<Boolean>; ValidateStructure: Boolean): Boolean;
var Reader: ISAXXMLReader; Handler: ISAXContentHandler; Probe: TFB2ImageProbe;
  Input: IStream; Value: OleVariant; COMStatus, ParseStatus: HResult;
  SavedPosition: Int64;
  procedure Feature(const Name: string; Enabled: Boolean);
  begin OleCheck(Reader.putFeature(PWord(PWideChar(Name))^,Enabled)); end;
begin
  SavedPosition:=Stream.Position;
  Result:=False; COMStatus:=CoInitializeEx(nil,COINIT_MULTITHREADED);
  if Failed(COMStatus) and (COMStatus<>RPC_E_CHANGED_MODE) then Exit;
  try
    try
      Reader:=CoSAXXMLReader60.Create as ISAXXMLReader;
      Feature('prohibit-dtd',True); Feature('schema-validation',False);
      Feature('use-schema-location',False); Feature('use-inline-schema',False);
      Feature('http://xml.org/sax/features/namespaces',True);
      Feature('http://xml.org/sax/features/external-general-entities',False);
      Feature('http://xml.org/sax/features/external-parameter-entities',False);
      OleCheck(Reader.putProperty(PWord(PWideChar('max-element-depth'))^,256));
      Probe:=TFB2ImageProbe.Create(IsCanceled,ValidateStructure); Handler:=Probe; OleCheck(Reader.putContentHandler(Handler));
      Stream.Position:=0;
      Input:=TStreamAdapter.Create(Stream,soReference); Value:=IUnknown(Input);
      ParseStatus:=Reader.parse(Value);
      if Probe.Canceled then Abort;
      if ValidateStructure then Result:=(ParseStatus=S_OK) and Probe.FBodyFound
      else Result:=Probe.Found; // A match deliberately stops the image probe early.
    except on E:EAbort do raise; on E:Exception do Result:=False; end;
  finally
    VarClear(Value); Reader:=nil; Handler:=nil; Input:=nil;
    if Succeeded(COMStatus) then CoUninitialize;
    Stream.Position:=SavedPosition;
  end;
end;

function ValidFB2Copy(const Stream: TStream; const IsCanceled: TFunc<Boolean>): Boolean;
begin
  Result:=InspectFB2(Stream,IsCanceled,True);
end;

function FB2HasImages(const FileName: string; const IsCanceled: TFunc<Boolean>): Boolean;
var Stream: TFileStream;
begin
  try Stream:=TFileStream.Create(FileName,fmOpenRead or fmShareDenyWrite);
  except on E: EFOpenError do Exit(False); end;
  try Result:=InspectFB2(Stream,IsCanceled,False); finally Stream.Free; end;
end;

function PackageHasRasterImages(const FileName: string; const IsCanceled: TFunc<Boolean>): Boolean;
var Archive: TMHLZip; Name, Ext: string;
begin
  Result:=False; Archive:=TMHLZip.Create(FileName,True,False,IsCanceled);
  try
    for var I:=0 to Archive.FileCount-1 do
    begin
      if Assigned(IsCanceled) and IsCanceled() then Abort;
      Name:=Archive.FileNames[I]; if Name.StartsWith('__MACOSX/',True) or ExtractFileName(Name).StartsWith('._') then Continue;
      Ext:=LowerCase(ExtractFileExt(Name));
      if (Archive.FileSizes[I]>0) and (IndexText(Ext,['.jpg','.jpeg','.png','.gif','.bmp','.tif','.tiff','.webp','.jxl'])>=0) then Exit(True);
    end;
  finally Archive.Free; end;
end;

function SourceComponent(const Ext: string): string;
begin
  Result:='';
  if Ext='.pdf' then Result:='PDFium'
  else if IndexText(Ext,['.djvu','.djv','.dju','.djm','.djvm'])>=0 then Result:='DjVuLibre'
  else if IndexText(Ext,['.doc','.dot','.ppt','.pps','.pot','.xls','.xlt'])>=0 then Result:='DocSharp'
  else if IndexText(Ext,['.mobi','.azw','.azw3','.prc'])>=0 then Result:='Kindle'
  else if IndexText(Ext,['.lit','.lrf'])>=0 then Result:='LegacyBooks'
  else if IndexText(Ext,['.wps','.wpd'])>=0 then Result:='LegacyOffice'
  else if IndexText(Ext,['.xps','.oxps'])>=0 then Result:='XPS'
  else if Ext='.ibk' then Result:='IBK'
  else if IndexText(Ext,['.chm','.cbr','.cb7'])>=0 then Result:='7-Zip';
end;

function AdvancedWriterComponent(const Ext, Profile: string): string;
begin
  Result:='';
  if AdvancedBookOutputExtension(Profile)='' then Exit;
  if (Ext='.fb2') and (Profile='md') then Exit('FB2Export');
  if not IsBasicConversionSource(Ext) then Exit;
  if (Profile='kfx') or (Profile='azw8') then Exit('KfxExport');
  if Profile='kepub' then Exit('KoboExport');
  if (Profile='pdf') and (Ext<>'.pdf') then Exit('EpubPdfExport');
  if (Profile='md') or (Profile='epub2') or (Profile='epub3') then Exit('BookProcessing');
end;

procedure RecordBookConversionUse(const ResolvedExtension, TargetExtension, OutputProfile: string);
begin
  // Called only after preparation, conversion, or opening its verified cache.
  // Availability checks above must never renew the unused-module interval.
  RecordComponentUse('BookProcessing');
  var Ext:='.'+LowerCase(ResolvedExtension.TrimLeft(['.']));
  var ID:=SourceComponent(Ext);
  if ID<>'' then RecordComponentUse(ID);
  ID:=AdvancedWriterComponent(Ext,OutputProfile);
  if (ID<>'') and (ID<>'BookProcessing') then RecordComponentUse(ID);
  if IndexText(TargetExtension,['.mobi','.azw3'])>=0 then RecordComponentUse('KindleExport');
end;

function AdvancedBookOutputExtension(const Profile: string): string;
begin
  case IndexText(Profile,['epub2','epub3','kepub','kfx','azw8','pdf','md']) of
    0,1: Result:='.epub';
    2: Result:='.kepub.epub';
    3: Result:='.kfx';
    4: Result:='.azw8';
    5: Result:='.pdf';
    6: Result:='.md';
  else Result:='';
  end;
end;

function MissingBookConversionComponents(const AppPath, SourceFile, Extension: string;
  InspectImages: Boolean; const IsCanceled: TFunc<Boolean>;
  const TargetExtension, OutputProfile: string): TArray<string>;
var Ext, Writer: string; Images: Boolean;
  procedure Need(const ID: string);
  begin
    if (ID<>'') and (IndexText(ID,Result)<0) and ComponentNeedsRepair(AppPath,ID) then
      Result:=Result+TArray<string>.Create(ID);
  end;
begin
  Result:=nil; if Assigned(IsCanceled) and IsCanceled() then Abort;
  Ext:='.'+LowerCase(Extension.TrimLeft(['.']));
  if FileExists(SourceFile) then Ext:=BookSaveFileExtension(SourceFile,Ext);
  Writer:=AdvancedWriterComponent(Ext,OutputProfile);
  if (OutputProfile<>'') and (Writer='') then
    raise Exception.Create('Выбранный формат недоступен для исходного файла '+UpperCase(Ext.TrimLeft(['.']))+'.');
  if not ModularBookProcessingAvailable(AppPath) then Result:=TArray<string>.Create('BookProcessing');
  if OutputProfile<>'' then
  begin
    var Capability:=TPath.Combine(AppPath,'tools/bookconvert/ADVANCED_EXPORT_API.txt');
    if Length(Result)=0 then
    begin
      var API:=0;
      var RequiredAPI:=1;
      if (Ext<>'.fb2') and (Ext<>'.epub') then RequiredAPI:=2;
      if Writer='BookProcessing' then RequiredAPI:=3;
      if (Writer='BookProcessing') and (OutputProfile='epub3') then RequiredAPI:=4;
      if (Writer='BookProcessing') and (OutputProfile='epub2') then RequiredAPI:=5;
      if Writer='KfxExport' then RequiredAPI:=6;
      if (OutputProfile='kepub') or ((Ext='.fb2') and (IndexText(OutputProfile,['epub2','epub3'])>=0)) then RequiredAPI:=7;
      if (Ext='.fb2') and (IndexText(OutputProfile,['pdf','kfx','azw8'])>=0) then RequiredAPI:=8;
      if FileExists(Capability) and (TFile.GetSize(Capability)<=16) then
        API:=StrToIntDef(Trim(TFile.ReadAllText(Capability,TEncoding.ASCII)),0);
      if (Writer='KfxExport') and
        (not FileExists(TPath.Combine(AppPath,'tools/bookconvert/epub_kfx_output.py')) or
        not FileExists(TPath.Combine(AppPath,'tools/bookconvert/kfx_image_input.py'))) then API:=0;
      if API<RequiredAPI then Result:=TArray<string>.Create('BookProcessing');
    end;
    Need(Writer);
  end;
  Need(SourceComponent(Ext));
  if IndexText(TargetExtension,['.mobi','.azw3'])>=0 then Need('KindleExport');
  if InspectImages and ComponentNeedsRepair(AppPath,'ImageProcessing') then
  begin
    Images:=IndexText(Ext,['.pdf','.djvu','.djv','.dju','.djm','.djvm','.cbz','.cbr','.cb7',
      '.jpg','.jpeg','.png','.gif','.bmp','.tif','.tiff','.webp'])>=0;
    if FileExists(SourceFile) then
    begin
      if Ext='.fb2' then Images:=FB2HasImages(SourceFile,IsCanceled)
      else if IndexText(Ext,['.epub','.docx','.odt','.fb3'])>=0 then Images:=PackageHasRasterImages(SourceFile,IsCanceled);
    end;
    if Images then Need('ImageProcessing');
  end;
end;

end.
