{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_CollectionTextSource;

interface

uses
  System.Classes, System.SysUtils;

function SupportsCollectionText(const Extension: string): Boolean;
function ExtractCollectionText(Source: TStream; const Extension: string;
  const Canceled: TFunc<Boolean> = nil): string;

implementation

uses
  System.StrUtils, System.Variants, System.Win.ComObj, Winapi.Windows, Winapi.ActiveX,
  Winapi.MSXML, unit_ReaderDocument;

type
  TFB2TextHandler = class(TInterfacedObject, ISAXContentHandler)
  private
    FOutput: TStringBuilder;
    FCancel: TFunc<Boolean>;
    FDepth, FBodyDepth, FSkipDepth: Integer;
    FRootFound, FBodyFound, FInterrupted: Boolean;
    function ContinueReading: HResult;
  public
    constructor Create(Output: TStringBuilder; const Canceled: TFunc<Boolean>);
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

constructor TFB2TextHandler.Create(Output: TStringBuilder; const Canceled: TFunc<Boolean>);
begin
  inherited Create;
  FOutput := Output;
  FCancel := Canceled;
end;

function TFB2TextHandler.ContinueReading: HResult;
begin
  Result := S_OK;
  try
    if Assigned(FCancel) and FCancel() then
    begin
      FInterrupted := True;
      Result := E_ABORT;
    end;
  except
    Result := E_FAIL;
  end;
end;

function TFB2TextHandler.startElement(var pwchNamespaceUri: Word; cchNamespaceUri: Integer;
  var pwchLocalName: Word; cchLocalName: Integer; var pwchQName: Word;
  cchQName: Integer; const pAttributes: ISAXAttributes): HResult;
var Name: string;
begin
  Result := ContinueReading;
  if Failed(Result) then Exit;
  try
    Inc(FDepth);
    SetString(Name, PWideChar(@pwchLocalName), cchLocalName);
    if FDepth = 1 then FRootFound := Name = 'FictionBook';
    if (FDepth = 2) and FRootFound and (Name = 'body') then
    begin
      FBodyFound := True;
      FBodyDepth := FDepth;
    end;
    if (FBodyDepth > 0) and (FSkipDepth = 0) and MatchText(Name,['binary','style','script']) then
      FSkipDepth := FDepth;
  except
    Result := E_FAIL;
  end;
end;

function TFB2TextHandler.endElement(var pwchNamespaceUri: Word; cchNamespaceUri: Integer;
  var pwchLocalName: Word; cchLocalName: Integer; var pwchQName: Word; cchQName: Integer): HResult;
var Name: string;
begin
  Result := ContinueReading;
  if Failed(Result) then Exit;
  try
    if (FBodyDepth > 0) and (FSkipDepth = 0) then
    begin
      SetString(Name, PWideChar(@pwchLocalName), cchLocalName);
      if MatchText(Name,['body','section','p','v','subtitle','text-author','empty-line','td','th']) then
        FOutput.AppendLine;
    end;
    if FBodyDepth = FDepth then FBodyDepth := 0;
    if FSkipDepth = FDepth then FSkipDepth := 0;
    Dec(FDepth);
  except
    Result := E_FAIL;
  end;
end;

function TFB2TextHandler.characters(var pwchChars: Word; cchChars: Integer): HResult;
var Text: string;
begin
  Result := ContinueReading;
  if Failed(Result) or (FBodyDepth = 0) or (FSkipDepth <> 0) then Exit;
  try
    SetString(Text, PWideChar(@pwchChars), cchChars);
    FOutput.Append(Text);
  except
    Result := E_FAIL;
  end;
end;

function TFB2TextHandler.putDocumentLocator(const pLocator: ISAXLocator): HResult;
begin Result := S_OK; end;
function TFB2TextHandler.startDocument: HResult;
begin Result := ContinueReading; end;
function TFB2TextHandler.endDocument: HResult;
begin Result := ContinueReading; end;
function TFB2TextHandler.startPrefixMapping(var pwchPrefix: Word; cchPrefix: Integer;
  var pwchUri: Word; cchUri: Integer): HResult;
begin Result := S_OK; end;
function TFB2TextHandler.endPrefixMapping(var pwchPrefix: Word; cchPrefix: Integer): HResult;
begin Result := S_OK; end;
function TFB2TextHandler.ignorableWhitespace(var pwchChars: Word; cchChars: Integer): HResult;
begin Result := characters(pwchChars, cchChars); end;
function TFB2TextHandler.processingInstruction(var pwchTarget: Word; cchTarget: Integer;
  var pwchData: Word; cchData: Integer): HResult;
begin Result := S_OK; end;
function TFB2TextHandler.skippedEntity(var pwchName: Word; cchName: Integer): HResult;
begin Result := S_OK; end;

function SupportsCollectionText(const Extension: string): Boolean;
begin
  Result := MatchText(Extension, ['.fb2', '.epub', '.txt']);
end;

function ReadSourceBytes(Source: TStream): TBytes;
begin
  Source.Position := 0;
  if Source.Size > High(Integer) then raise EReadError.Create('Текст книги слишком велик.');
  SetLength(Result, Source.Size);
  if Length(Result) <> 0 then Source.ReadBuffer(Result[0], Length(Result));
end;

function ReadFB2(Source: TStream; const Canceled: TFunc<Boolean>): string;
var
  Reader: ISAXXMLReader;
  Probe: TFB2TextHandler;
  Handler: ISAXContentHandler;
  Input: IStream;
  Value: OleVariant;
  Output: TStringBuilder;
  Status: HResult;
  procedure Feature(const Name: string; const Enabled: Boolean);
  begin
    OleCheck(Reader.putFeature(PWord(PWideChar(Name))^, Enabled));
  end;
begin
  Output := TStringBuilder.Create;
  try
    Reader := CoSAXXMLReader60.Create as ISAXXMLReader;
    Feature('prohibit-dtd', True);
    Feature('schema-validation', False);
    Feature('use-schema-location', False);
    Feature('use-inline-schema', False);
    Feature('http://xml.org/sax/features/namespaces', True);
    Feature('http://xml.org/sax/features/external-general-entities', False);
    Feature('http://xml.org/sax/features/external-parameter-entities', False);
    OleCheck(Reader.putProperty(PWord(PWideChar('max-element-depth'))^, 256));
    Probe := TFB2TextHandler.Create(Output, Canceled);
    Handler := Probe;
    OleCheck(Reader.putContentHandler(Handler));
    Input := TStreamAdapter.Create(Source, soReference);
    Value := IUnknown(Input);
    Status := Reader.parse(Value);
    if Probe.FInterrupted then Abort;
    if (Status = S_OK) and Probe.FBodyFound then
      Result := Output.ToString.Trim
    else
      Result := ReaderRecoveredFB2PlainText(ReadSourceBytes(Source), Canceled);
  finally
    VarClear(Value);
    Reader := nil;
    Handler := nil;
    Input := nil;
    Output.Free;
  end;
end;

function ExtractCollectionText(Source: TStream; const Extension: string;
  const Canceled: TFunc<Boolean>): string;
var Status: HResult;
begin
  if not SupportsCollectionText(Extension) then
    raise EArgumentException.Create('Формат не поддерживается полнотекстовым поиском.');
  if Assigned(Canceled) and Canceled() then Abort;
  Source.Position := 0;
  if SameText(Extension, '.txt') then
    Exit(ReaderDecodeText(ReadSourceBytes(Source), True));
  Status := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  if Failed(Status) and (Status <> RPC_E_CHANGED_MODE) then OleCheck(Status);
  try
    if SameText(Extension, '.epub') then Result := ReaderEpubPlainText(Source, Canceled)
    else Result := ReadFB2(Source, Canceled);
  finally
    if Succeeded(Status) then CoUninitialize;
  end;
end;

end.
