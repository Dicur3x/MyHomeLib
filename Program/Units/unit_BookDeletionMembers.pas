unit unit_BookDeletionMembers;

interface

uses System.SysUtils, System.Generics.Collections, unit_Globals;

type
  TBookDeletionMemberIndex = class
  private
    FNames: TDictionary<string,string>;
    FFoldedNames: TDictionary<string,string>;
    FUtf8Names: TDictionary<string,string>;
    FLegacyNames: TDictionary<string,string>;
    FInventory: TArray<string>;
    function Exact(const Name: string): string;
    function TryResolveName(const Name: string; out Member: string; out Ambiguous: Boolean): Boolean;
  public
    constructor Create(const Inventory: TArray<string>; const UnflaggedUtf8Names: TArray<string> = nil);
    destructor Destroy; override;
    function TryResolveBookName(const Book: TBookRecord; out Member: string): Boolean;
    function Resolve(const Book: TBookRecord): TArray<string>;
  end;

function IsWholeBookArchive(const Book: TBookRecord): Boolean;

// Resolves a proved full internal path, including unique names transformed by
// legacy INPX filename cleanup. Never uses the ordinal.
// FBD containers require exactly one matching descriptor/payload pair.
function ExactBookDeletionMembers(const Book: TBookRecord;
  const Inventory: TArray<string>): TArray<string>;

implementation

uses System.Classes, System.IOUtils, unit_MHLArchiveHelpers;

function IsWholeBookArchive(const Book: TBookRecord): Boolean;
begin
  Result := IsArchiveExt(Book.FileExt) and
    (Book.GetBookFormat(TPath.Combine(Book.CollectionRoot, Book.Folder)) = bfRaw);
end;

constructor TBookDeletionMemberIndex.Create(const Inventory,UnflaggedUtf8Names:TArray<string>);
begin
  inherited Create;
  if (Length(Inventory)=0) or (Length(Inventory)>200000) then
    raise EReadError.Create('Неверный список файлов внутри архива.');
  FNames:=TDictionary<string,string>.Create(Length(Inventory));
  FFoldedNames:=TDictionary<string,string>.Create(Length(Inventory));
  for var Name in Inventory do
  begin
    var Key:=Name.Replace('\','/');
    if (Key='') or FNames.ContainsKey(Key) then
      raise EReadError.Create('В архиве есть неоднозначные имена файлов. Удаление не начато.');
    FNames.Add(Key,Name);
    if not (Name.EndsWith('/') or Name.EndsWith('\')) then
    begin
      var Folded:=Key.ToUpperInvariant;
      if not FFoldedNames.TryAdd(Folded,Name) then FFoldedNames[Folded]:='';
    end;
  end;
  if UnflaggedUtf8Names<>nil then
  begin
    if Length(UnflaggedUtf8Names)<>Length(Inventory) then
      raise EReadError.Create('Неверный список имён ZIP.');
    FUtf8Names:=TDictionary<string,string>.Create;
    for var I:=0 to High(UnflaggedUtf8Names) do
    begin
      var Alias:=UnflaggedUtf8Names[I];
      var Path:=Inventory[I];
      if (Alias='') or (Alias=Path) or Path.EndsWith('/') or Path.EndsWith('\') then Continue;
      var Key:=Alias.Replace('\','/').ToUpperInvariant;
      if not FUtf8Names.TryAdd(Key,Path) then FUtf8Names[Key]:='';
    end;
  end;
  FInventory:=Inventory;
end;

destructor TBookDeletionMemberIndex.Destroy;
begin
  FLegacyNames.Free;
  FUtf8Names.Free;
  FFoldedNames.Free;
  FNames.Free;
  inherited;
end;

function TBookDeletionMemberIndex.TryResolveName(const Name: string; out Member: string;
  out Ambiguous: Boolean): Boolean;
var Key, Extension, Stem, ImportedExtension, MatchKey, Utf8Member, DirectMember: string;

  procedure AddAlias(const Alias, Path: string);
  var Folded, Previous: string;
  begin
    if (Alias='') or SameText(Alias,Path.Replace('\','/')) then Exit;
    Folded:=Alias.ToUpperInvariant;
    if FLegacyNames.TryGetValue(Folded,Previous) then
    begin
      if Previous<>Path then FLegacyNames[Folded]:='';
    end
    else FLegacyNames.Add(Folded,Path);
  end;
begin
  Ambiguous:=False;
  Key:=Name.Replace('\','/');
  MatchKey:=Key.ToUpperInvariant;
  if Assigned(FUtf8Names) and FUtf8Names.TryGetValue(MatchKey,Utf8Member) then
  begin
    Ambiguous:=(Utf8Member='') or (FFoldedNames.TryGetValue(MatchKey,DirectMember) and
      (DirectMember<>Utf8Member));
    if Ambiguous then Exit(False);
    Member:=Utf8Member;
    Exit(True);
  end;
  if FNames.TryGetValue(Key,Member) then
    Exit(not (Member.EndsWith('/') or Member.EndsWith('\')));
  if FFoldedNames.TryGetValue(MatchKey,Member) then
  begin
    Ambiguous:=Member='';
    Exit(not Ambiguous);
  end;
  if not Assigned(FLegacyNames) then
  begin
    FLegacyNames:=TDictionary<string,string>.Create;
    for var Path in FInventory do
    begin
      if Path.EndsWith('/') or Path.EndsWith('\') then Continue;
      Extension:=ExtractFileExt(Path);
      if Extension='' then Continue;
      AddAlias(TrimmedArchiveBookPath(Path),Path);
      // Reconstruct the legacy INPX stem, preserving its archive directories.
      Stem:=Copy(Path,1,Length(Path)-Length(Extension)).Replace('/','\').Replace(#9,'');
      Stem:=CheckSymbols(Trim(Stem)).Replace('\','/');
      AddAlias(Stem+Extension,Path);
      // INPX stores the suffix separately and trims it before adding the dot.
      // Some old USR entries use part of the title as that suffix.
      ImportedExtension:=Trim(Copy(Extension,2,MaxInt));
      if ImportedExtension<>'' then
        AddAlias(Stem+'.'+ImportedExtension,Path);
    end;
  end;
  if not FLegacyNames.TryGetValue(MatchKey,Member) then Exit(False);
  Ambiguous:=Member='';
  Result:=not Ambiguous;
end;

function TBookDeletionMemberIndex.TryResolveBookName(const Book: TBookRecord; out Member: string): Boolean;
var Found, Ambiguous, FullFound, FullAmbiguous: Boolean; FullMember: string;
begin
  Member:='';
  if Book.FileName='' then Exit(False);
  Found:=TryResolveName(Book.FileName+Book.FileExt,Member,Ambiguous);
  if Ambiguous then Exit(False);
  if (Book.FileExt='') or not SameText(ExtractFileExt(Book.FileName),Book.FileExt) then Exit(Found);

  // INPX stores the stem, which can itself end in the extension. Older
  // locators can instead store a complete member name. A collision between
  // the two spellings cannot be resolved using the shifting archive ordinal.
  FullFound:=TryResolveName(Book.FileName,FullMember,FullAmbiguous);
  if FullAmbiguous or (Found and FullFound and (Member<>FullMember)) then Exit(False);
  if not Found and FullFound then Member:=FullMember;
  Result:=Found or FullFound;
end;

function TBookDeletionMemberIndex.Exact(const Name:string):string;
begin
  if not FNames.TryGetValue(Name.Replace('\','/'),Result) then
    raise EReadError.Create('В архиве не найден точный путь книги: '+Name);
  if Result.EndsWith('/') or Result.EndsWith('\') then
    raise EReadError.Create('Вместо файла книги выбрана папка архива.');
end;

function TBookDeletionMemberIndex.Resolve(const Book:TBookRecord):TArray<string>;
var Format:TBookFormat; Actual,Descriptor,Payload:string; PairCount:Integer;
begin
  Format:=Book.GetBookFormat(TPath.Combine(Book.CollectionRoot,Book.Folder));
  if not (Format in [bfFb2Archive,bfRawArchive,bfFbd]) then
    raise EArgumentException.Create('Эта книга не является файлом внутри общего архива.');
  if Format<>bfFbd then
  begin
    if Book.FileName='' then
      raise EReadError.Create('Для удаления недостаточно номера файла внутри архива. Нужен его точный путь.');
    if not TryResolveBookName(Book,Actual) then
      raise EReadError.Create('В архиве не найден однозначный путь книги: '+Book.FileName+Book.FileExt);
    Exit(TArray<string>.Create(Actual));
  end;
  if (Book.FileExt='') or SameText(Book.FileExt,'.fbd') then
    raise EReadError.Create('В каталоге не указан формат файла книги внутри FBD-архива.');
  PairCount:=0; Descriptor:=''; Payload:='';
  for var Name in FInventory do
    if SameText(ExtractFileExt(Name),'.fbd') then
    begin
      var Candidate:=ChangeFileExt(Name,Book.FileExt).Replace('\','/');
      if FNames.TryGetValue(Candidate,Actual) and not Actual.EndsWith('/') and not Actual.EndsWith('\') then
      begin Inc(PairCount); Descriptor:=Name; Payload:=Actual; end;
    end;
  if PairCount<>1 then
    raise EReadError.Create('В архиве FBD не найдена единственная пара описания и файла книги. Удаление по номеру не применяется.');
  Result:=TArray<string>.Create(Exact(Descriptor),Exact(Payload));
end;

function ExactBookDeletionMembers(const Book:TBookRecord;
  const Inventory:TArray<string>):TArray<string>;
var Index:TBookDeletionMemberIndex;
begin
  Index:=TBookDeletionMemberIndex.Create(Inventory);
  try Result:=Index.Resolve(Book); finally Index.Free; end;
end;

end.
