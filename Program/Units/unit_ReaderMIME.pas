unit unit_ReaderMIME;

interface

uses System.SysUtils, System.Generics.Collections;

const ReaderHTMLTokenPattern =
  '<!\[CDATA\[.*?\]\]>|<!--.*?-->|<script\b[^>]*>.*?</script\s*>|<style\b[^>]*>.*?</style\s*>|'+
  '<(?:"[^"<]*"|''[^''<]*''|[^''"<>])*>|<[^>]*>|[^<]+|<';

type
  TReaderMHTMLRoot = record
    Location: string;
    CodePage: Integer;
  end;
  PReaderMHTMLRoot = ^TReaderMHTMLRoot;

function ReaderHTMLAttribute(const Token, Name: string): string;
function ReaderHTMLImageSource(const Token: string): string;
function ReaderHTMLImageDescription(const Token: string): string;
function ReaderHTMLCodePage(const Bytes: TBytes; const Charset: string = ''): Integer;
function DecodeReaderHTML(const Bytes: TBytes; const Charset: string = ''): string;
function ReadReaderMHTML(const Bytes: TBytes; Resources: TDictionary<string,TBytes>;
  const Canceled: TFunc<Boolean>; Root: PReaderMHTMLRoot = nil): string;

implementation

uses System.Classes, System.Math, System.RegularExpressions, System.NetEncoding, Winapi.Windows;

function ReaderHTMLAttribute(const Token, Name: string): string;
begin
  for var Part in TRegEx.Matches(Token,'([^\s=<>/]+)\s*=\s*(?:"([^"]*)"|''([^'']*)''|([^\s>]+))') do
    if SameText(Part.Groups[1].Value,Name) then
    begin
      for var ValueIndex:=2 to Min(4,Part.Groups.Count-1) do
        if Part.Groups[ValueIndex].Value<>'' then Exit(TNetEncoding.HTML.Decode(Part.Groups[ValueIndex].Value));
      Exit('');
    end;
  Result:='';
end;

function ReaderHTMLImageSource(const Token: string): string;
begin
  Result:=ReaderHTMLAttribute(Token,'src');
end;

function ReaderHTMLImageDescription(const Token: string): string;
begin
  Result:=ReaderHTMLAttribute(Token,'alt');
end;

function DetectHTMLCodePage(const Bytes: TBytes; const Charset: string; out Offset: Integer): Integer;
var Name, Prefix: string; Match: TMatch; Encoding: TEncoding;
begin
  Offset:=0;
  if Length(Bytes)=0 then Exit(CP_UTF8);
  if (Length(Bytes)>=2) and (Bytes[0]=$FF) and (Bytes[1]=$FE) then begin Offset:=2; Exit(1200); end;
  if (Length(Bytes)>=2) and (Bytes[0]=$FE) and (Bytes[1]=$FF) then begin Offset:=2; Exit(1201); end;
  while (Offset+3<=Length(Bytes)) and (Bytes[Offset]=$EF) and
    (Bytes[Offset+1]=$BB) and (Bytes[Offset+2]=$BF) do Inc(Offset,3);
  if Offset>0 then Exit(CP_UTF8);
  Name:=Trim(Charset);
  if Name='' then
  begin
    Prefix:=TEncoding.ASCII.GetString(Bytes,0,Min(Length(Bytes),8192));
    Match:=TRegEx.Match(Prefix,'charset\s*=\s*["'']?([^\s;"''/>]+)',[roIgnoreCase]);
    if Match.Success then Name:=Match.Groups[1].Value;
  end;
  if Name<>'' then
  begin
    Match:=TRegEx.Match(Name,'^(?:win(?:dows)?|cp)[-_]?(125[0-8])$',[roIgnoreCase]);
    if Match.Success then Exit(StrToInt(Match.Groups[1].Value));
    try
      Encoding:=TEncoding.GetEncoding(Name);
      try Exit(Encoding.CodePage); finally Encoding.Free; end;
    except
      on E: EEncodingError do
      begin
        // An unknown declaration does not make the file unreadable.
      end;
    end;
  end;
  if MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,PAnsiChar(@Bytes[0]),Length(Bytes),nil,0)>0 then
    Exit(CP_UTF8);
  Result:=1251;
end;

function ReaderHTMLCodePage(const Bytes: TBytes; const Charset: string): Integer;
var Offset: Integer;
begin
  Result:=DetectHTMLCodePage(Bytes,Charset,Offset);
end;

function DecodeReaderHTML(const Bytes: TBytes; const Charset: string): string;
var Offset: Integer; Encoding: TEncoding;
begin
  if Length(Bytes)=0 then Exit('');
  Encoding:=TEncoding.GetEncoding(DetectHTMLCodePage(Bytes,Charset,Offset));
  try Result:=Encoding.GetString(Bytes,Offset,Length(Bytes)-Offset); finally Encoding.Free; end;
end;

function ReadReaderMHTML(const Bytes: TBytes; Resources: TDictionary<string,TBytes>;
  const Canceled: TFunc<Boolean>; Root: PReaderMHTMLRoot): string;
var Raw, HTML, Plain, WantedRoot: string; Encoding: TEncoding; PartCount: Integer; Total: Int64;
  HTMLRoot, PlainRoot: TReaderMHTMLRoot;
  FoundHTML, FoundPlain: Boolean;
  function Param(const Value, Name: string): string;
  var Match: TMatch;
  begin
    Match:=TRegEx.Match(Value,'(?:^|;)\s*'+Name+'\s*=\s*(?:"([^"]*)"|([^;\s]+))',[roIgnoreCase]);
    if not Match.Success then Exit('');
    Result:='';
    if Match.Groups.Count>1 then Result:=Match.Groups[1].Value;
    if (Result='') and (Match.Groups.Count>2) then Result:=Match.Groups[2].Value;
  end;
  function QuotedPrintable(const Value: string): TBytes;
  var I,N,A,B: Integer;
    function Hex(C: Char): Integer;
    begin
      if CharInSet(C,['0'..'9']) then Exit(Ord(C)-Ord('0'));
      if CharInSet(C,['a'..'f']) then Exit(Ord(C)-Ord('a')+10);
      if CharInSet(C,['A'..'F']) then Exit(Ord(C)-Ord('A')+10);
      Result:=-1;
    end;
  begin
    SetLength(Result,Length(Value)); I:=1; N:=0;
    while I<=Length(Value) do
    begin
      if Value[I]='=' then
      begin
        if (I+2<=Length(Value)) and (Copy(Value,I+1,2)=#13#10) then begin Inc(I,3); Continue; end;
        if (I<Length(Value)) and (Value[I+1]=#10) then begin Inc(I,2); Continue; end;
        if I+2<=Length(Value) then
        begin
          A:=Hex(Value[I+1]); B:=Hex(Value[I+2]);
          if (A>=0) and (B>=0) then begin Result[N]:=A*16+B; Inc(N); Inc(I,3); Continue; end;
        end;
      end;
      Result[N]:=Ord(Value[I]) and $FF; Inc(N); Inc(I);
    end;
    SetLength(Result,N);
  end;
  function DecodeLocation(const Value: string): string;
  var Position: Integer; Gap, Decoded: string; Payload: TBytes;
  begin
    Result:=''; Position:=1;
    for var Word in TRegEx.Matches(Value,'=\?([^?\s]+)\?([bq])\?([^?]*)\?=',[roIgnoreCase]) do
    begin
      Gap:=Copy(Value,Position,Word.Index-Position);
      if (Position=1) or (Gap.Trim<>'') then Result:=Result+Gap;
      try
        if SameText(Word.Groups[2].Value,'b') then
          Payload:=TNetEncoding.Base64.DecodeStringToBytes(Word.Groups[3].Value)
        else
          Payload:=QuotedPrintable(Word.Groups[3].Value.Replace('_',' '));
        Decoded:=DecodeReaderHTML(Payload,Word.Groups[1].Value);
      except
        // An invalid encoded word may still occur literally in an image URL.
        Exit(Value);
      end;
      Result:=Result+Decoded;
      Position:=Word.Index+Word.Length;
    end;
    Result:=Result+Copy(Value,Position,MaxInt);
  end;
  procedure Parse(const Part: string; Depth: Integer);
  var Header,Body,ContentType,Transfer,Location,CID,Boundary,Line,Name,Value,Item,Charset: string;
    Divider,At,Finish,Start: Integer; Payload: TBytes; Lines: TStringList;
  begin
    if Assigned(Canceled) and Canceled() then raise EAbort.Create('Чтение отменено.');
    Inc(PartCount);
    if (Depth>12) or (PartCount>4096) then raise Exception.Create('Слишком сложный MHTML.');
    Divider:=Pos(#13#10#13#10,Part);
    if Divider>0 then begin Header:=Copy(Part,1,Divider-1); Body:=Copy(Part,Divider+4,MaxInt); end
    else begin Divider:=Pos(#10#10,Part); if Divider=0 then Exit; Header:=Copy(Part,1,Divider-1); Body:=Copy(Part,Divider+2,MaxInt); end;
    Header:=TRegEx.Replace(Header,'\r?\n[ \t]+',' ');
    Lines:=TStringList.Create;
    try
      Lines.Text:=Header;
      for Line in Lines do
      begin
        At:=Pos(':',Line); if At=0 then Continue;
        Name:=LowerCase(Trim(Copy(Line,1,At-1))); Value:=Trim(Copy(Line,At+1,MaxInt));
        if Name='content-type' then ContentType:=Value
        else if Name='content-transfer-encoding' then Transfer:=LowerCase(Value)
        else if Name='content-location' then Location:=DecodeLocation(Value)
        else if Name='content-id' then CID:=Value.Trim(['<','>']);
      end;
    finally Lines.Free; end;
    if LowerCase(ContentType).StartsWith('multipart/') then
    begin
      if Depth=0 then WantedRoot:=Param(ContentType,'start').Trim(['<','>']);
      Boundary:='--'+Param(ContentType,'boundary'); if Boundary='--' then raise Exception.Create('В MHTML не задана граница частей.');
      // Match MIME boundary lines, not the same text inside an attachment.
      Start:=0;
      for var Match in TRegEx.Matches(Body,'(?m)^'+TRegEx.Escape(Boundary)+'(--)?[ \t]*\r?$',[]) do
      begin
        if Start>0 then begin Finish:=Match.Index; Item:=Copy(Body,Start,Finish-Start); Parse(Item.TrimRight([#13,#10]),Depth+1); end;
        if (Match.Groups.Count>1) and (Match.Groups[1].Value='--') then Break;
        Start:=Match.Index+Match.Length; if (Start<=Length(Body)) and (Body[Start]=#10) then Inc(Start);
      end;
      Exit;
    end;
    if Transfer='base64' then Payload:=TNetEncoding.Base64.DecodeStringToBytes(Body)
    else if Transfer='quoted-printable' then Payload:=QuotedPrintable(Body)
    else Payload:=Encoding.GetBytes(Body);
    Inc(Total,Length(Payload)); if Total>128*1024*1024 then raise Exception.Create('MHTML содержит слишком много данных.');
    if (WantedRoot='') or (CID=WantedRoot) then
    begin
      Charset:=Param(ContentType,'charset');
      if not FoundHTML and (LowerCase(ContentType).StartsWith('text/html') or
        LowerCase(ContentType).StartsWith('application/xhtml+xml')) then
      begin
        HTML:=DecodeReaderHTML(Payload,Charset);
        HTMLRoot.Location:=Location;
        At:=Pos('#',Location);
        if At>0 then HTMLRoot.Location:=Copy(Location,1,At-1);
        HTMLRoot.CodePage:=ReaderHTMLCodePage(Payload,Charset);
        FoundHTML:=(HTML<>'') or (WantedRoot<>'');
      end
      else if not FoundPlain and LowerCase(ContentType).StartsWith('text/plain') then
      begin
        Plain:=DecodeReaderHTML(Payload,Charset);
        PlainRoot.CodePage:=ReaderHTMLCodePage(Payload,Charset);
        FoundPlain:=(Plain<>'') or (WantedRoot<>'');
      end;
    end;
    if LowerCase(ContentType).StartsWith('image/') then
    begin
      if Location<>'' then Resources.AddOrSetValue(Location,Payload);
      if CID<>'' then Resources.AddOrSetValue('cid:'+CID,Payload);
    end;
  end;
begin
  Encoding:=TEncoding.GetEncoding(28591); PartCount:=0; Total:=0; FoundHTML:=False; FoundPlain:=False;
  HTMLRoot:=Default(TReaderMHTMLRoot); PlainRoot:=Default(TReaderMHTMLRoot);
  try
    Raw:=Encoding.GetString(Bytes); Parse(Raw,0);
    if FoundHTML then
    begin
      if Root<>nil then Root^:=HTMLRoot;
      Exit(HTML);
    end;
    if FoundPlain then
    begin
      if Root<>nil then Root^:=PlainRoot;
      Exit('<html><body><pre>'+TNetEncoding.HTML.Encode(Plain)+'</pre></body></html>');
    end;
    if WantedRoot<>'' then raise Exception.Create('В MHTML не найден указанный основной документ.');
    raise Exception.Create('В MHTML не найден текст документа.');
  finally Encoding.Free; end;
end;

end.
