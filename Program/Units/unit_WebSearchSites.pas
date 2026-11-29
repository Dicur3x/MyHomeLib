unit unit_WebSearchSites;

interface

uses unit_ReaderLookup;

type
  TWebSearchSite = record
    Name, Template: string;
    Enabled: Boolean;
  end;
  TWebSearchSites = record
    IncludeDefault: Boolean;
    Sites: TArray<TWebSearchSite>;
    function URLs(const Query: string; DefaultTarget: TReaderLookupTarget;
      const DefaultQuery: string = ''): TArray<string>;
  end;

function LoadWebSearchSites(const ProfileDir: string): TWebSearchSites;
procedure SaveWebSearchSites(const ProfileDir: string; const Config: TWebSearchSites);
function ValidWebSearchTemplate(const Template: string): Boolean;
function SuggestWebSearchTemplate(const URL, Example: string): string;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.IniFiles, System.Character,
  System.Net.URLClient, System.NetEncoding, System.Generics.Collections, unit_AtomicIniFile;

const
  Marker = '{query}';
  SettingsName = 'web-search-sites.ini';

function SearchAddressStart(const Value: string): Integer;
begin
  Result := 0;
  if Value.StartsWith('https://',True) then Result := 9
  else if Value.StartsWith('http://',True) then Result := 8;
  if Result=0 then Exit;
  while (Result<=Value.Length) and not CharInSet(Value[Result],['/','?','#']) do Inc(Result);
end;

function ValidWebSearchTemplate(const Template: string): Boolean;
var Start: Integer; Authority: string; URI: TURI;
begin
  Result := False;
  Start := SearchAddressStart(Template);
  if (Start=0) or (Template.IndexOf(Marker)<Start-1) then Exit;
  Authority := Template.Substring(0,Start-1);
  if Authority.Contains('@') then Exit;
  for var C in Template do
    if TCharacter.IsWhiteSpace(C) or TCharacter.IsControl(C) or CharInSet(C,['\','"','<','>']) then Exit;
  try
    URI := TURI.Create(Template.Replace(Marker,'homelibre-search'));
    Result := (URI.Host<>'') and (URI.Username='') and (URI.Password='');
  except on E: Exception do Result := False; end;
end;

function SuggestWebSearchTemplate(const URL, Example: string): string;
var Value, Decoded: string; Start, First, Last, MatchStart, MatchLength: Integer;
begin
  Result := '';
  Value := URL.Trim;
  if ValidWebSearchTemplate(Value) then Exit(Value);
  Start := SearchAddressStart(Value);
  if (Start=0) or (Example.Trim='') then Exit;
  MatchStart := 0;
  MatchLength := 0;
  First := Start;
  while First<=Value.Length do
  begin
    if CharInSet(Value[First],['/','?','#','&','=']) then
    begin
      Inc(First);
      Continue;
    end;
    Last := First;
    while (Last<=Value.Length) and not CharInSet(Value[Last],['/','?','#','&','=']) do Inc(Last);
    try
      Decoded := TNetEncoding.URL.Decode(Copy(Value,First,Last-First));
    except on E: Exception do Decoded := ''; end;
    if SameText(Decoded,Example.Trim) then
    begin
      if MatchStart<>0 then Exit;
      MatchStart := First;
      MatchLength := Last-First;
    end;
    First := Last+1;
  end;
  if MatchStart=0 then Exit;
  Delete(Value,MatchStart,MatchLength);
  Insert(Marker,Value,MatchStart);
  if ValidWebSearchTemplate(Value) then Result := Value;
end;

function LoadWebSearchSites(const ProfileDir: string): TWebSearchSites;
var Ini: TMemIniFile; Sections: TStringList; Paths: TList<TWebSearchSite>;
  Site: TWebSearchSite; FileName: string;
begin
  Result.IncludeDefault := True;
  Result.Sites := nil;
  FileName := TPath.Combine(ProfileDir,SettingsName);
  if not TFile.Exists(FileName) then Exit;
  Ini := TMemIniFile.Create(FileName,TEncoding.UTF8);
  Sections := TStringList.Create;
  Paths := TList<TWebSearchSite>.Create;
  try
    Result.IncludeDefault := Ini.ReadBool('Search','IncludeDefault',True);
    Ini.ReadSections(Sections);
    for var Section in Sections do
      if Section.StartsWith('Site.',True) then
      begin
        Site.Name := Ini.ReadString(Section,'Name','');
        Site.Template := Ini.ReadString(Section,'URL','');
        Site.Enabled := Ini.ReadBool(Section,'Enabled',False);
        if (Site.Name<>'') and ValidWebSearchTemplate(Site.Template) then Paths.Add(Site);
      end;
    Result.Sites := Paths.ToArray;
  finally
    Paths.Free;
    Sections.Free;
    Ini.Free;
  end;
end;

procedure SaveWebSearchSites(const ProfileDir: string; const Config: TWebSearchSites);
var Ini: TMemIniFile; Section: string;
begin
  Ini := TMemIniFile.Create(TPath.Combine(ProfileDir,SettingsName),TEncoding.UTF8);
  try
    Ini.Clear;
    Ini.WriteBool('Search','IncludeDefault',Config.IncludeDefault);
    for var I := 0 to High(Config.Sites) do
    begin
      Section := 'Site.'+IntToStr(I);
      Ini.WriteString(Section,'Name',Config.Sites[I].Name);
      Ini.WriteString(Section,'URL',Config.Sites[I].Template);
      Ini.WriteBool(Section,'Enabled',Config.Sites[I].Enabled);
    end;
    SaveMemIniFileAtomically(Ini);
  finally Ini.Free; end;
end;

function TWebSearchSites.URLs(const Query: string; DefaultTarget: TReaderLookupTarget;
  const DefaultQuery: string): TArray<string>;
var Encoded, URL: string; Links: TList<string>;
begin
  Result := nil;
  Encoded := EncodeReaderLookup(Query);
  if Encoded='' then Exit;
  Links := TList<string>.Create;
  try
    if IncludeDefault then
    begin
      if DefaultQuery<>'' then URL := ReaderLookupURL(DefaultQuery,DefaultTarget)
      else URL := ReaderLookupURL(Query,DefaultTarget);
      if URL<>'' then Links.Add(URL);
    end;
    for var Site in Sites do
      if Site.Enabled and ValidWebSearchTemplate(Site.Template) then
      begin
        URL := Site.Template.Replace(Marker,Encoded);
        if not Links.Contains(URL) then Links.Add(URL);
      end;
    Result := Links.ToArray;
  finally Links.Free; end;
end;

end.
