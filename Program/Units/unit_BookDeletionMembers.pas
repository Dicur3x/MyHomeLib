unit unit_BookDeletionMembers;

interface

uses System.SysUtils, System.Generics.Collections, unit_Globals;

type
  TBookDeletionMemberIndex = class
  private
    FNames: TDictionary<string,string>;
    FLegacyNames: TDictionary<string,TPair<string,string>>;
    FInventory: TArray<string>;
    function Exact(const Name: string): string;
  public
    constructor Create(const Inventory: TArray<string>);
    destructor Destroy; override;
    function TryResolveName(const Name: string; out Member: string): Boolean;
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

constructor TBookDeletionMemberIndex.Create(const Inventory:TArray<string>);
begin
  inherited Create;
  if (Length(Inventory)=0) or (Length(Inventory)>200000) then
    raise EReadError.Create('Неверный список файлов внутри архива.');
  FNames:=TDictionary<string,string>.Create(Length(Inventory));
  for var Name in Inventory do
  begin
    var Key:=Name.Replace('\','/');
    if (Key='') or FNames.ContainsKey(Key) then
      raise EReadError.Create('В архиве есть неоднозначные имена файлов. Удаление не начато.');
    FNames.Add(Key,Name);
  end;
  FInventory:=Inventory;
end;

destructor TBookDeletionMemberIndex.Destroy;
begin
  FLegacyNames.Free;
  FNames.Free;
  inherited;
end;

function TBookDeletionMemberIndex.TryResolveName(const Name: string; out Member: string): Boolean;
var Key, Extension, Stem: string; Match: TPair<string,string>;

  procedure AddAlias(const Alias, Path: string);
  var Folded: string; Previous: TPair<string,string>;
  begin
    if (Alias='') or SameText(Alias,Path.Replace('\','/')) then Exit;
    Folded:=LowerCase(Alias);
    if FLegacyNames.TryGetValue(Folded,Previous) then
    begin
      if Previous.Value<>Path then FLegacyNames[Folded]:=Default(TPair<string,string>);
    end
    else FLegacyNames.Add(Folded,TPair<string,string>.Create(Alias,Path));
  end;
begin
  Key:=Name.Replace('\','/');
  if FNames.TryGetValue(Key,Member) then
    Exit(not (Member.EndsWith('/') or Member.EndsWith('\')));
  if not Assigned(FLegacyNames) then
  begin
    FLegacyNames:=TDictionary<string,TPair<string,string>>.Create;
    for var Path in FInventory do
    begin
      if Path.EndsWith('/') or Path.EndsWith('\') then Continue;
      Extension:=ExtractFileExt(Path);
      if Extension='' then Continue;
      AddAlias(TrimmedArchiveBookPath(Path),Path);
      // Reconstruct the legacy INPX stem, preserving its archive directories.
      Stem:=Copy(Path,1,Length(Path)-Length(Extension)).Replace('/','\').Replace(#9,'');
      AddAlias(CheckSymbols(Trim(Stem)).Replace('\','/')+Extension,Path);
    end;
    // The reader checks a case-insensitive full path before using a legacy alias.
    for var Path in FNames.Keys do
    begin
      var Folded:=LowerCase(Path);
      if FLegacyNames.ContainsKey(Folded) then FLegacyNames[Folded]:=Default(TPair<string,string>);
    end;
  end;
  Result:=FLegacyNames.TryGetValue(LowerCase(Key),Match) and (Match.Value<>'') and (Match.Key=Key);
  if Result then Member:=Match.Value;
end;

function TBookDeletionMemberIndex.Exact(const Name:string):string;
begin
  if not FNames.TryGetValue(Name.Replace('\','/'),Result) then
    raise EReadError.Create('В архиве не найден точный путь книги: '+Name);
  if Result.EndsWith('/') or Result.EndsWith('\') then
    raise EReadError.Create('Вместо файла книги выбрана папка архива.');
end;

function TBookDeletionMemberIndex.Resolve(const Book:TBookRecord):TArray<string>;
var Format:TBookFormat; Member,Actual,Descriptor,Payload:string; PairCount:Integer;
begin
  Format:=Book.GetBookFormat(TPath.Combine(Book.CollectionRoot,Book.Folder));
  if not (Format in [bfFb2Archive,bfRawArchive,bfFbd]) then
    raise EArgumentException.Create('Эта книга не является файлом внутри общего архива.');
  if Format<>bfFbd then
  begin
    Member:=Book.FileName;
    if Member='' then
      raise EReadError.Create('Для удаления недостаточно номера файла внутри архива. Нужен его точный путь.');
    if not SameText(ExtractFileExt(Member),Book.FileExt) then Member:=Member+Book.FileExt;
    if not TryResolveName(Member,Actual) then
      raise EReadError.Create('В архиве не найден однозначный путь книги: '+Member);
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
