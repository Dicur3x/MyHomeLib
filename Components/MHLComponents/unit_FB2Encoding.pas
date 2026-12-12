unit unit_FB2Encoding;

interface

uses System.Classes, System.SysUtils, Winapi.MSXML;

const FB2_ENCODING_PROBE_SIZE = 8192;

// The DOM importer and the streaming catalogue reader must recognize the
// same published namespaces without rewriting XML text or the source file.
function IsKnownFB2Namespace(const Value: string): Boolean;

function BookHtmlEntityCode(const Name: string): Word;
function NormalizeBookXML(const Value: string): string;

// Correct an ASCII XML declaration in the caller's working buffer.
// PrefixOnly is for metadata readers that do not load the rest of the book.
function RepairFB2UTF8Declaration(var Bytes: TBytes; PrefixOnly: Boolean = False): Boolean;

// Retry only local, unambiguous syntax errors reported by a strict parser.
function TryRepairFB2Markup(const Document: IXMLDOMDocument3; var XML: string;
  out ClosedTail: Boolean): Boolean;
function TryRepairFB2ZeroBytes(const Document: IXMLDOMDocument3; var XML: string;
  out DamagedBinaries: Integer; out RepairedMarkup: Boolean): Boolean;
function FB2MarkupFailure(const Error: IXMLDOMParseError; const XML: string): string;
function FB2BinaryFailure(const Bytes: TBytes): string;
function RepairedFB2Stream(const Source: TStream; out Failure: string): TStream; overload;
function RepairedFB2Stream(const Source: TStream; out Failure: string;
  out DamagedBinaries: Integer): TStream; overload;

implementation

uses System.Math, System.RegularExpressions, System.Win.ComObj, Winapi.Windows;

const
  MaxFB2RepairBytes = 16*1024*1024;
  MaxFB2TextRepairSize = 64*1024*1024;
  XMLUnexpectedEnd = $C00CE553;
  XMLUnexpectedSpace = $C00CE513;
  XMLMismatchedTag = $C00CE56D;
  XMLUndeclaredPrefix = $C00CE01D;
  ZeroedFB2 = 'FB2 повреждён: внутри файла найдены нулевые байты.';
  XMLTagPattern = '<!--[\s\S]*?-->|<!\[CDATA\[[\s\S]*?\]\]>|<\?[\s\S]*?\?>|' +
    '</?([A-Za-z_][\w.:-]*)(?=[\s/>])(?:[^"''<>]++|"[^"]*"|''[^'']*'')*>';

function IsKnownFB2Namespace(const Value: string): Boolean;
begin
  Result:=(Value='http://www.gribuser.ru/xml/fictionbook/2.0') or
    (Value='http://www.gribuser.ru/xml/fictionbook/2.01') or
    (Value='http://www.gribuser.ru/xml/fictionbook/2.1') or
    (Value='http://www.gribuser.ru/xml/fictionbook/2.2');
end;

function BookHtmlEntityCode(const Name: string): Word;
type TEntity = record
  Name: string;
  Code: Word;
end;
const
  // HTML 4 names, sorted by ordinal name. XML already handles its built-in entities.
  Entities: array[0..247] of TEntity = (
    (Name: 'AElig'; Code: 198), (Name: 'Aacute'; Code: 193), (Name: 'Acirc'; Code: 194),
    (Name: 'Agrave'; Code: 192), (Name: 'Alpha'; Code: 913), (Name: 'Aring'; Code: 197),
    (Name: 'Atilde'; Code: 195), (Name: 'Auml'; Code: 196), (Name: 'Beta'; Code: 914),
    (Name: 'Ccedil'; Code: 199), (Name: 'Chi'; Code: 935), (Name: 'Dagger'; Code: 8225),
    (Name: 'Delta'; Code: 916), (Name: 'ETH'; Code: 208), (Name: 'Eacute'; Code: 201),
    (Name: 'Ecirc'; Code: 202), (Name: 'Egrave'; Code: 200), (Name: 'Epsilon'; Code: 917),
    (Name: 'Eta'; Code: 919), (Name: 'Euml'; Code: 203), (Name: 'Gamma'; Code: 915),
    (Name: 'Iacute'; Code: 205), (Name: 'Icirc'; Code: 206), (Name: 'Igrave'; Code: 204),
    (Name: 'Iota'; Code: 921), (Name: 'Iuml'; Code: 207), (Name: 'Kappa'; Code: 922),
    (Name: 'Lambda'; Code: 923), (Name: 'Mu'; Code: 924), (Name: 'Ntilde'; Code: 209),
    (Name: 'Nu'; Code: 925), (Name: 'OElig'; Code: 338), (Name: 'Oacute'; Code: 211),
    (Name: 'Ocirc'; Code: 212), (Name: 'Ograve'; Code: 210), (Name: 'Omega'; Code: 937),
    (Name: 'Omicron'; Code: 927), (Name: 'Oslash'; Code: 216), (Name: 'Otilde'; Code: 213),
    (Name: 'Ouml'; Code: 214), (Name: 'Phi'; Code: 934), (Name: 'Pi'; Code: 928),
    (Name: 'Prime'; Code: 8243), (Name: 'Psi'; Code: 936), (Name: 'Rho'; Code: 929),
    (Name: 'Scaron'; Code: 352), (Name: 'Sigma'; Code: 931), (Name: 'THORN'; Code: 222),
    (Name: 'Tau'; Code: 932), (Name: 'Theta'; Code: 920), (Name: 'Uacute'; Code: 218),
    (Name: 'Ucirc'; Code: 219), (Name: 'Ugrave'; Code: 217), (Name: 'Upsilon'; Code: 933),
    (Name: 'Uuml'; Code: 220), (Name: 'Xi'; Code: 926), (Name: 'Yacute'; Code: 221),
    (Name: 'Yuml'; Code: 376), (Name: 'Zeta'; Code: 918), (Name: 'aacute'; Code: 225),
    (Name: 'acirc'; Code: 226), (Name: 'acute'; Code: 180), (Name: 'aelig'; Code: 230),
    (Name: 'agrave'; Code: 224), (Name: 'alefsym'; Code: 8501), (Name: 'alpha'; Code: 945),
    (Name: 'and'; Code: 8743), (Name: 'ang'; Code: 8736), (Name: 'aring'; Code: 229),
    (Name: 'asymp'; Code: 8776), (Name: 'atilde'; Code: 227), (Name: 'auml'; Code: 228),
    (Name: 'bdquo'; Code: 8222), (Name: 'beta'; Code: 946), (Name: 'brvbar'; Code: 166),
    (Name: 'bull'; Code: 8226), (Name: 'cap'; Code: 8745), (Name: 'ccedil'; Code: 231),
    (Name: 'cedil'; Code: 184), (Name: 'cent'; Code: 162), (Name: 'chi'; Code: 967),
    (Name: 'circ'; Code: 710), (Name: 'clubs'; Code: 9827), (Name: 'cong'; Code: 8773),
    (Name: 'copy'; Code: 169), (Name: 'crarr'; Code: 8629), (Name: 'cup'; Code: 8746),
    (Name: 'curren'; Code: 164), (Name: 'dArr'; Code: 8659), (Name: 'dagger'; Code: 8224),
    (Name: 'darr'; Code: 8595), (Name: 'deg'; Code: 176), (Name: 'delta'; Code: 948),
    (Name: 'diams'; Code: 9830), (Name: 'divide'; Code: 247), (Name: 'eacute'; Code: 233),
    (Name: 'ecirc'; Code: 234), (Name: 'egrave'; Code: 232), (Name: 'empty'; Code: 8709),
    (Name: 'emsp'; Code: 8195), (Name: 'ensp'; Code: 8194), (Name: 'epsilon'; Code: 949),
    (Name: 'equiv'; Code: 8801), (Name: 'eta'; Code: 951), (Name: 'eth'; Code: 240),
    (Name: 'euml'; Code: 235), (Name: 'euro'; Code: 8364), (Name: 'exist'; Code: 8707),
    (Name: 'fnof'; Code: 402), (Name: 'forall'; Code: 8704), (Name: 'frac12'; Code: 189),
    (Name: 'frac14'; Code: 188), (Name: 'frac34'; Code: 190), (Name: 'frasl'; Code: 8260),
    (Name: 'gamma'; Code: 947), (Name: 'ge'; Code: 8805), (Name: 'hArr'; Code: 8660),
    (Name: 'harr'; Code: 8596), (Name: 'hearts'; Code: 9829), (Name: 'hellip'; Code: 8230),
    (Name: 'iacute'; Code: 237), (Name: 'icirc'; Code: 238), (Name: 'iexcl'; Code: 161),
    (Name: 'igrave'; Code: 236), (Name: 'image'; Code: 8465), (Name: 'infin'; Code: 8734),
    (Name: 'int'; Code: 8747), (Name: 'iota'; Code: 953), (Name: 'iquest'; Code: 191),
    (Name: 'isin'; Code: 8712), (Name: 'iuml'; Code: 239), (Name: 'kappa'; Code: 954),
    (Name: 'lArr'; Code: 8656), (Name: 'lambda'; Code: 955), (Name: 'lang'; Code: 9001),
    (Name: 'laquo'; Code: 171), (Name: 'larr'; Code: 8592), (Name: 'lceil'; Code: 8968),
    (Name: 'ldquo'; Code: 8220), (Name: 'le'; Code: 8804), (Name: 'lfloor'; Code: 8970),
    (Name: 'lowast'; Code: 8727), (Name: 'loz'; Code: 9674), (Name: 'lrm'; Code: 8206),
    (Name: 'lsaquo'; Code: 8249), (Name: 'lsquo'; Code: 8216), (Name: 'macr'; Code: 175),
    (Name: 'mdash'; Code: 8212), (Name: 'micro'; Code: 181), (Name: 'middot'; Code: 183),
    (Name: 'minus'; Code: 8722), (Name: 'mu'; Code: 956), (Name: 'nabla'; Code: 8711),
    (Name: 'nbsp'; Code: 160), (Name: 'ndash'; Code: 8211), (Name: 'ne'; Code: 8800),
    (Name: 'ni'; Code: 8715), (Name: 'not'; Code: 172), (Name: 'notin'; Code: 8713),
    (Name: 'nsub'; Code: 8836), (Name: 'ntilde'; Code: 241), (Name: 'nu'; Code: 957),
    (Name: 'oacute'; Code: 243), (Name: 'ocirc'; Code: 244), (Name: 'oelig'; Code: 339),
    (Name: 'ograve'; Code: 242), (Name: 'oline'; Code: 8254), (Name: 'omega'; Code: 969),
    (Name: 'omicron'; Code: 959), (Name: 'oplus'; Code: 8853), (Name: 'or'; Code: 8744),
    (Name: 'ordf'; Code: 170), (Name: 'ordm'; Code: 186), (Name: 'oslash'; Code: 248),
    (Name: 'otilde'; Code: 245), (Name: 'otimes'; Code: 8855), (Name: 'ouml'; Code: 246),
    (Name: 'para'; Code: 182), (Name: 'part'; Code: 8706), (Name: 'permil'; Code: 8240),
    (Name: 'perp'; Code: 8869), (Name: 'phi'; Code: 966), (Name: 'pi'; Code: 960),
    (Name: 'piv'; Code: 982), (Name: 'plusmn'; Code: 177), (Name: 'pound'; Code: 163),
    (Name: 'prime'; Code: 8242), (Name: 'prod'; Code: 8719), (Name: 'prop'; Code: 8733),
    (Name: 'psi'; Code: 968), (Name: 'rArr'; Code: 8658), (Name: 'radic'; Code: 8730),
    (Name: 'rang'; Code: 9002), (Name: 'raquo'; Code: 187), (Name: 'rarr'; Code: 8594),
    (Name: 'rceil'; Code: 8969), (Name: 'rdquo'; Code: 8221), (Name: 'real'; Code: 8476),
    (Name: 'reg'; Code: 174), (Name: 'rfloor'; Code: 8971), (Name: 'rho'; Code: 961),
    (Name: 'rlm'; Code: 8207), (Name: 'rsaquo'; Code: 8250), (Name: 'rsquo'; Code: 8217),
    (Name: 'sbquo'; Code: 8218), (Name: 'scaron'; Code: 353), (Name: 'sdot'; Code: 8901),
    (Name: 'sect'; Code: 167), (Name: 'shy'; Code: 173), (Name: 'sigma'; Code: 963),
    (Name: 'sigmaf'; Code: 962), (Name: 'sim'; Code: 8764), (Name: 'spades'; Code: 9824),
    (Name: 'sub'; Code: 8834), (Name: 'sube'; Code: 8838), (Name: 'sum'; Code: 8721),
    (Name: 'sup'; Code: 8835), (Name: 'sup1'; Code: 185), (Name: 'sup2'; Code: 178),
    (Name: 'sup3'; Code: 179), (Name: 'supe'; Code: 8839), (Name: 'szlig'; Code: 223),
    (Name: 'tau'; Code: 964), (Name: 'there4'; Code: 8756), (Name: 'theta'; Code: 952),
    (Name: 'thetasym'; Code: 977), (Name: 'thinsp'; Code: 8201), (Name: 'thorn'; Code: 254),
    (Name: 'tilde'; Code: 732), (Name: 'times'; Code: 215), (Name: 'trade'; Code: 8482),
    (Name: 'uArr'; Code: 8657), (Name: 'uacute'; Code: 250), (Name: 'uarr'; Code: 8593),
    (Name: 'ucirc'; Code: 251), (Name: 'ugrave'; Code: 249), (Name: 'uml'; Code: 168),
    (Name: 'upsih'; Code: 978), (Name: 'upsilon'; Code: 965), (Name: 'uuml'; Code: 252),
    (Name: 'weierp'; Code: 8472), (Name: 'xi'; Code: 958), (Name: 'yacute'; Code: 253),
    (Name: 'yen'; Code: 165), (Name: 'yuml'; Code: 255), (Name: 'zeta'; Code: 950),
    (Name: 'zwj'; Code: 8205), (Name: 'zwnj'; Code: 8204)
  );
var First, Last, Middle, Order: Integer;
begin
  First:=Low(Entities); Last:=High(Entities);
  while First<=Last do
  begin
    Middle:=(First+Last) div 2;
    Order:=CompareStr(Name,Entities[Middle].Name);
    if Order=0 then Exit(Entities[Middle].Code);
    if Order<0 then Last:=Middle-1 else First:=Middle+1;
  end;
  Result:=0;
end;

function NormalizeBookXML(const Value: string): string;
var M: TMatch; B: TStringBuilder; Start, Finish: Integer; Quote: Char; Code: Word;
begin
  B:=TStringBuilder.Create; Start:=1;
  try
    // Literal text, comments and processing instructions are opaque. HTML
    // entities and external DTD declarations only affect actual XML markup.
    for M in TRegEx.Matches(Value,
      '<!\[CDATA\[.*?\]\]>|<!--.*?-->|<\?.*?\?>|<!DOCTYPE|&(?!amp;|lt;|gt;|quot;|apos;)([A-Za-z][A-Za-z0-9]{0,7});',
      [roSingleLine]) do
    begin
      if M.Index<Start then Continue;
      B.Append(Copy(Value,Start,M.Index-Start));
      if M.Value='<!DOCTYPE' then
      begin
        Finish:=M.Index+9; Quote:=#0;
        while Finish<=Length(Value) do
        begin
          if Quote<>#0 then begin if Value[Finish]=Quote then Quote:=#0; end
          else if CharInSet(Value[Finish],['"',#39]) then Quote:=Value[Finish]
          else if Value[Finish]='[' then raise EReadError.Create('Документы с внутренними DTD пока открываются внешней читалкой.')
          else if Value[Finish]='>' then Break;
          Inc(Finish);
        end;
        if Finish>Length(Value) then raise EReadError.Create('Некорректное объявление DTD.');
        Start:=Finish+1;
      end
      else
      begin
        Code:=0;
        if M.Groups.Count>1 then Code:=BookHtmlEntityCode(M.Groups[1].Value);
        if Code>0 then B.Append('&#').Append(Integer(Code)).Append(';')
        else B.Append(M.Value);
        Start:=M.Index+M.Length;
      end;
    end;
    B.Append(Copy(Value,Start,MaxInt)); Result:=B.ToString;
  finally B.Free; end;
end;

function RepairFB2UTF8Declaration(var Bytes: TBytes; PrefixOnly: Boolean): Boolean;
const
  UTF8Name: AnsiString = 'UTF-8';
var
  Header: string;
  Declaration: TMatch;
  Name: TGroup;
  Start, CheckLength, ProbeEnd, I, RunLength, NameOffset: Integer;
begin
  Result := False;
  if Length(Bytes) < 6 then Exit;
  Start := 0;
  if (Bytes[0]=$EF) and (Bytes[1]=$BB) and (Bytes[2]=$BF) then Start := 3;
  if (Bytes[Start]<>Ord('<')) or (Bytes[Start+1]<>Ord('?')) then Exit;
  Header := TEncoding.ASCII.GetString(Bytes,Start,Min(512,Length(Bytes)-Start));
  Declaration := TRegEx.Match(Header,
    '^<\?xml\s+[^?]*\bencoding\s*=\s*(["''])(windows-1251|cp1251)\1', [roIgnoreCase]);
  if not Declaration.Success then Exit;

  // A CP1251 document can contain isolated byte pairs that also decode as UTF-8.
  // Require a UTF-8 BOM or a run of Russian letters, then verify the UTF-8 bytes.
  CheckLength := Length(Bytes);
  if PrefixOnly then
  begin
    // The final read can stop partway through a UTF-8 character.
    // The preceding markup boundary ends on an ASCII byte.
    while (CheckLength>Start) and (Bytes[CheckLength-1]<>Ord('>')) do
      Dec(CheckLength);
  end;
  ProbeEnd := Min(CheckLength,FB2_ENCODING_PROBE_SIZE);
  if Start=0 then
  begin
    RunLength := 0;
    I := Declaration.Length;
    while I+1 < ProbeEnd do
    begin
      if ((Bytes[I]=$D0) and ((Bytes[I+1]=$81) or (Bytes[I+1] in [$90..$BF]))) or
        ((Bytes[I]=$D1) and ((Bytes[I+1]=$91) or (Bytes[I+1] in [$80..$8F]))) then
      begin
        Inc(RunLength);
        Inc(I,2);
        if RunLength=4 then Break;
      end
      else
      begin
        RunLength := 0;
        Inc(I);
      end;
    end;
    if RunLength<4 then Exit;
  end;

  if (CheckLength<=Start) or
    (MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,PAnsiChar(@Bytes[Start]),
      CheckLength-Start,nil,0)=0) then Exit;

  Name := Declaration.Groups[2];
  NameOffset := Start+Name.Index-1;
  Bytes[NameOffset+Length(UTF8Name)] := Bytes[NameOffset+Name.Length];
  Move(UTF8Name[1],Bytes[NameOffset],Length(UTF8Name));
  // Keep the declaration and all following byte offsets the same length.
  FillChar(Bytes[NameOffset+Length(UTF8Name)+1],Name.Length-Length(UTF8Name),Ord(' '));
  Result := True;
end;

function CloseFB2Tail(const Document: IXMLDOMDocument3; var XML: string): Boolean;
var
  Stack: array[0..128] of string;
  Depth, LastEnd: Integer;
  Closing, Candidate, Name, Tail: string;
  Match: TMatch;
  Bodies: IXMLDOMNodeList;
  Node: IXMLDOMNode;
  HasText, OpenFinalParagraph: Boolean;
begin
  Result := False;
  Depth := 0;
  LastEnd := 0;
  OpenFinalParagraph := False;
  Match := TRegEx.Match(XML,XMLTagPattern);
  while Match.Success do
  begin
    Name := '';
    if Match.Groups.Count>1 then Name := Match.Groups[1].Value;
    LastEnd := 0;
    OpenFinalParagraph := False;
    if Name<>'' then
      if Match.Value.StartsWith('</') then
      begin
        if (Depth=0) or (Stack[Depth-1]<>Name) then Exit;
        Dec(Depth);
        LastEnd := Match.Index+Match.Length;
      end
      else if not Match.Value.EndsWith('/>') then
      begin
        if Depth=Length(Stack) then Exit;
        Stack[Depth] := Name;
        Inc(Depth);
        if (Depth>=4) and (Copy(Name,Pos(':',Name)+1,MaxInt)='p') then
        begin
          OpenFinalParagraph := True;
          LastEnd := Match.Index+Match.Length;
        end;
      end;
    Match := Match.NextMatch;
  end;
  if (Depth=0) or (LastEnd=0) then Exit;
  Tail := Trim(Copy(XML,LastEnd,MaxInt));
  if OpenFinalParagraph then
  begin
    // Preserve character data already present. A partial tag or entity must
    // still fail the strict parse, and the caller warns about missing text.
    if (Tail='') or (Pos('<',Tail)>0) then Exit;
  end
  else if Tail<>'' then Exit;
  for var I := 0 to Depth-1 do
  begin
    Name := Copy(Stack[I],Pos(':',Stack[I])+1,MaxInt);
    case I of
      0: if Name<>'FictionBook' then Exit;
      1: if Name<>'body' then Exit;
    else
      if (Name<>'section') and not (OpenFinalParagraph and (I=Depth-1)) then Exit;
    end;
  end;
  Closing := '';
  for var I := Depth-1 downto 0 do Closing := Closing+'</'+Stack[I]+'>';
  Candidate := XML+Closing;
  if not Document.loadXML(Candidate) then Exit;
  if (Document.documentElement.baseName<>'FictionBook') or
    not IsKnownFB2Namespace(Document.documentElement.namespaceURI) then Exit;
  Node := Document.documentElement;
  for var I := 1 to Depth-1 do
  begin
    Node := Node.selectSingleNode('*[last()]');
    if (Node=nil) or (Node.namespaceURI<>Document.documentElement.namespaceURI) or
      (Node.nodeName<>Stack[I]) then Exit;
  end;
  Bodies := Document.documentElement.selectNodes(
    '*[local-name()="body" and namespace-uri()="'+Document.documentElement.namespaceURI+'"]');
  HasText := False;
  for var I := 0 to Bodies.length-1 do
    if Trim(Bodies.item[I].text)<>'' then
    begin
      HasText := True;
      Break;
    end;
  if not HasText then Exit;
  XML := Candidate;
  Result := True;
end;

function TryRepairFB2ZeroBytes(const Document: IXMLDOMDocument3; var XML: string;
  out DamagedBinaries: Integer; out RepairedMarkup: Boolean): Boolean;
var LastContent, ZeroAt, Depth, PayloadStart, CopiedTo, Count: Integer;
  Token, Previous: TMatch;
  Name, Candidate: string;
  Output: TStringBuilder;
begin
  Result := False;
  DamagedBinaries := 0;
  RepairedMarkup := False;
  if Length(XML)>MaxFB2TextRepairSize then Exit;
  ZeroAt := Pos(#0,XML);
  if ZeroAt=0 then Exit;
  LastContent := Length(XML);
  while (LastContent>=ZeroAt) and CharInSet(XML[LastContent],[#0,#9,#10,#13,' ']) do
    Dec(LastContent);

  // Trailing padding is harmless when the complete document still parses.
  Count := 0;
  if ZeroAt>LastContent then Candidate := Copy(XML,1,LastContent)
  else
  begin
    Token := TRegEx.Match(XML,XMLTagPattern);
    Previous := Default(TMatch);
    Depth := 0;
    CopiedTo := 1;
    Output := TStringBuilder.Create;
    try
      while (ZeroAt>0) and (ZeroAt<=LastContent) do
      begin
        while Token.Success and (Token.Index+Token.Length<=ZeroAt) do
        begin
          if (Token.Groups.Count>1) and Token.Groups[1].Success then
          begin
            if Token.Value.StartsWith('</') then Dec(Depth)
            else if not Token.Value.EndsWith('/>') then Inc(Depth);
          end;
          Previous := Token;
          Token := Token.NextMatch;
        end;
        if (Depth<>2) or not Previous.Success or (Previous.Groups.Count<=1) or
          not Token.Success or (Token.Index<=ZeroAt) then Exit;
        Name := Previous.Groups[1].Value;
        if (Copy(Name,Pos(':',Name)+1,MaxInt)<>'binary') or Previous.Value.StartsWith('</') or
          Previous.Value.EndsWith('/>') or not Token.Value.StartsWith('</') or (Token.Groups.Count<=1) or
          (Token.Groups[1].Value<>Name) then Exit;
        PayloadStart := Previous.Index+Previous.Length;
        // Keep the ID and XML boundaries. An empty payload uses the reader's
        // existing unreadable-image marker at every reference to this binary.
        Output.Append(XML,CopiedTo-1,PayloadStart-CopiedTo);
        CopiedTo := Token.Index;
        Inc(Count);
        ZeroAt := Pos(#0,XML,Token.Index+Token.Length);
      end;
      Output.Append(XML,CopiedTo-1,LastContent-CopiedTo+1);
      Candidate := Output.ToString;
    finally Output.Free; end;
  end;
  if not Document.loadXML(Candidate) then
  begin
    // Apply the same bounded syntax repairs as for intact streams. Never
    // synthesize a missing end when zeros could have replaced book text.
    var ClosedTail: Boolean;
    if not Candidate.EndsWith('</FictionBook>') or
      not TryRepairFB2Markup(Document,Candidate,ClosedTail) or ClosedTail then Exit;
    RepairedMarkup := True;
  end;
  if (Document.documentElement=nil) or
    (Document.documentElement.baseName<>'FictionBook') or
    not IsKnownFB2Namespace(Document.documentElement.namespaceURI) then Exit;
  XML := Candidate;
  DamagedBinaries := Count;
  Result := True;
end;

function EscapeFB2TextPunctuation(const XML: string): string;
const Tokens = '<!--.*?-->|<!\[CDATA\[.*?\]\]>|<\?[\p{L}_:][\w:.-]*(?=\s|\?>).*?\?>|'+
  '<([А-Яа-яЁё]{1,48})((?:[ \t]+[А-Яа-яЁё]{1,48}){0,8})>|'+
  '<(?=[ \t\r\n.0-9]|\?[ \t\r\n0-9&<]|[A-Za-zА-Яа-яЁё][A-Za-zА-Яа-яЁё0-9]{0,15}'+
  '(?:[<,+=?()]|\.(?=[ \t\r\n<])|[ \t][^<>\r\n]{0,1024}<))|'+
  '&(?![A-Za-z_:][A-Za-z0-9_.:-]*;|#[0-9]+;|#x[0-9A-Fa-f]+;)';
var Output: TStringBuilder; Start: Integer; Match: TMatch; Token, Replacement, Name: string;
begin
  Result:=XML;
  Start:=1;
  Output:=nil;
  try
    Match:=TRegEx.Match(XML,Tokens,[roSingleLine]);
    while Match.Success do
    begin
      Token:=Match.Value;
      Replacement:='';
      if Token='<' then Replacement:='&lt;'
      else if Token='&' then Replacement:='&amp;'
      else if Match.Groups.Count>1 then
      begin
        Name:=Match.Groups[1].Value;
        if (Name<>'') and ((Match.Groups[2].Value<>'') or (Pos('</'+Name,XML)=0)) then
          Replacement:='&lt;'+Copy(Token,2,MaxInt);
      end;
      if Replacement<>'' then
      begin
        if not Assigned(Output) then Output:=TStringBuilder.Create;
        Output.Append(Copy(XML,Start,Match.Index-Start)).Append(Replacement);
        Start:=Match.Index+Match.Length;
      end;
      Match:=Match.NextMatch;
    end;
    if Assigned(Output) then Result:=Output.Append(Copy(XML,Start,MaxInt)).ToString;
  finally Output.Free; end;
end;

function TryRepairFB2Markup(const Document: IXMLDOMDocument3; var XML: string;
  out ClosedTail: Boolean): Boolean;
begin
  ClosedTail := False;
  Result := False;
  if (Length(XML)>MaxFB2TextRepairSize) or (Pos(#0,XML)>0) then Exit;
  if Cardinal(Document.parseError.errorCode)<>XMLUnexpectedEnd then
  begin
    var Candidate:=EscapeFB2TextPunctuation(XML);
    if Candidate<>XML then
    begin
      if Document.loadXML(Candidate) and (Document.documentElement.baseName='FictionBook') and
        IsKnownFB2Namespace(Document.documentElement.namespaceURI) then
      begin
        XML:=Candidate;
        Exit(True);
      end;
      Document.loadXML(XML);
    end;
  end;
  if Length(XML)>MaxFB2RepairBytes then Exit;
  for var Attempt := 1 to 4 do
  begin
    if Cardinal(Document.parseError.errorCode)=XMLUnexpectedEnd then
    begin
      ClosedTail := CloseFB2Tail(Document,XML);
      Exit(ClosedTail);
    end;
    // MSXML reports a zero-based UTF-16 position after loadXML.
    var At := Document.parseError.filepos + 1;
    if (At<2) or (At>Length(XML)) then Exit;
    case Cardinal(Document.parseError.errorCode) of
      XMLUnexpectedSpace:
        begin
          if (XML[At-1]<>'&') or not CharInSet(XML[At],[' ',#9,#10,#13]) then Exit;
          Insert('amp;',XML,At);
        end;
      XMLMismatchedTag:
        begin
          if (At<3) or (Copy(XML,At-2,8)<>'</title>') then Exit;
          Delete(XML,At-2,8);
        end;
      XMLUndeclaredPrefix:
        begin
          var TagStart := At-1;
          while (TagStart>Max(1,At-2048)) and (XML[TagStart]<>'<') do Dec(TagStart);
          if not TRegEx.IsMatch(Copy(XML,TagStart,At-TagStart+1),
            '^<[^<>]*\s+xlink:(?:href|type)\s*=') then Exit;
          var Root := TRegEx.Match(Copy(XML,1,8192),
            '^\s*(?:<\?xml[^?]*\?>\s*)?<FictionBook(?=[\s>])');
          if not Root.Success then Exit;
          Insert(' xmlns:xlink="http://www.w3.org/1999/xlink"',XML,Root.Index+Root.Length);
        end;
    else
      Exit;
    end;
    if Document.loadXML(XML) then
      Exit((Document.documentElement.baseName='FictionBook') and
        IsKnownFB2Namespace(Document.documentElement.namespaceURI));
  end;
end;

function FB2MarkupFailure(const Error: IXMLDOMParseError; const XML: string): string;
begin
  if Pos(#0,XML)>0 then
    Exit(ZeroedFB2);
  if Cardinal(Error.errorCode)=XMLUnexpectedEnd then
    Exit('FB2 обрывается до конца документа. '+Trim(Error.reason));
  Result := '';
end;

function FB2BinaryFailure(const Bytes: TBytes): string;
begin
  Result := '';
  if Length(Bytes)<4 then Exit;
  // Zero bytes are part of the encoding of UTF-16/32 XML. Inspect those
  // documents after decoding instead.
  if (Bytes[0]=0) or (Bytes[1]=0) or (Bytes[2]=0) or (Bytes[3]=0) or
    ((Bytes[0]=$FF) and (Bytes[1]=$FE)) or ((Bytes[0]=$FE) and (Bytes[1]=$FF)) then Exit;
  for var Value in Bytes do if Value=0 then Exit(ZeroedFB2);
end;

function RepairedFB2Stream(const Source: TStream; out Failure: string): TStream;
var DamagedBinaries: Integer;
begin
  Result := RepairedFB2Stream(Source,Failure,DamagedBinaries);
end;

function RepairedFB2Stream(const Source: TStream; out Failure: string;
  out DamagedBinaries: Integer): TStream;
var
  Bytes, RoundTrip: TBytes;
  Enc: TEncoding;
  Offset: Integer;
  XML, Normalized: string;
  Declaration: TMatch;
  Document: IXMLDOMDocument3;
  ClosedTail, NormalizedMarkup: Boolean;
begin
  Result := nil;
  Failure := '';
  DamagedBinaries := 0;
  if (Source.Size=0) or (Source.Size>MaxFB2TextRepairSize) then Exit;
  Source.Position := 0;
  SetLength(Bytes,Source.Size);
  Source.ReadBuffer(Bytes,Length(Bytes));
  Failure := FB2BinaryFailure(Bytes);
  Enc := nil;
  Offset := TEncoding.GetBufferEncoding(Bytes,Enc,TEncoding.UTF8);
  if Offset=0 then
  begin
    Declaration := TRegEx.Match(TEncoding.ASCII.GetString(Bytes,0,Min(512,Length(Bytes))),
      '^<\?xml\s+[^?]*?\bencoding\s*=\s*["'']([^"'']+)');
    if Declaration.Success then
      try Enc := TEncoding.GetEncoding(Declaration.Groups[1].Value); except Exit; end;
  end;
  try
    if Offset>=Length(Bytes) then Exit;
    XML := Enc.GetString(Bytes,Offset,Length(Bytes)-Offset);
    RoundTrip := Enc.GetBytes(XML);
    if (Length(RoundTrip)<>Length(Bytes)-Offset) or
      not CompareMem(Pointer(RoundTrip),@Bytes[Offset],Length(RoundTrip)) then Exit;
    RoundTrip := nil;
    Document := CreateOleObject('Msxml2.DOMDocument.6.0') as IXMLDOMDocument3;
    Document.async := False;
    Document.resolveExternals := False;
    Document.validateOnParse := False;
    Document.preserveWhiteSpace := True;
    Document.setProperty('ProhibitDTD',True);
    Normalized := NormalizeBookXML(XML);
    NormalizedMarkup := Normalized<>XML;
    XML := Normalized;
    Normalized := '';
    if Pos(#0,XML)>0 then
    begin
      Failure := ZeroedFB2;
      if not TryRepairFB2ZeroBytes(Document,XML,DamagedBinaries,NormalizedMarkup) then Exit;
    end
    else if Document.loadXML(XML) then
    begin
      if not NormalizedMarkup or (Document.documentElement=nil) or
        (Document.documentElement.baseName<>'FictionBook') or
        not IsKnownFB2Namespace(Document.documentElement.namespaceURI) then Exit;
    end
    else
    begin
      Failure := FB2MarkupFailure(Document.parseError,XML);
      if not TryRepairFB2Markup(Document,XML,ClosedTail) then Exit;
    end;
    var Repaired := TMemoryStream.Create;
    try
      if Offset>0 then Repaired.WriteBuffer(Bytes[0],Offset);
      Bytes := Enc.GetBytes(XML);
      Repaired.WriteBuffer(Bytes[0],Length(Bytes));
      Repaired.Position := 0;
      Result := Repaired;
      Failure := '';
    except
      Repaired.Free;
      raise;
    end;
  finally
    if not TEncoding.IsStandardEncoding(Enc) then Enc.Free;
  end;
end;

end.
