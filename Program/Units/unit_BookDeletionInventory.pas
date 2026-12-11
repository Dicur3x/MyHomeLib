unit unit_BookDeletionInventory;

interface

uses System.SysUtils;

type
  TBookDeletionArchiveInventory = record
    Names: TArray<string>;
    UnflaggedUtf8Names: TArray<string>;
  end;

function ReadBookDeletionArchiveInventory(const Archive, ExpectedSourceIdentity: string;
  const Cancel: TFunc<Boolean> = nil): TBookDeletionArchiveInventory;
function ReadBookDeletionInventory(const Archive, ExpectedSourceIdentity: string;
  const Cancel: TFunc<Boolean> = nil): TArray<string>;

implementation

uses System.Classes, System.Zip, Winapi.Windows, unit_ZipMemberDeletion, unit_SevenZipDeletionPlan, unit_MHLArchiveBusy;

function ReadBookDeletionArchiveInventory(const Archive,ExpectedSourceIdentity:string;
  const Cancel:TFunc<Boolean>):TBookDeletionArchiveInventory;
var Source:TFileStream; Zip:TZipFile; Signature:array[0..5] of Byte;
  Characters:Int64;
  procedure Check;
  begin
    if Assigned(Cancel) and Cancel() then Abort;
    if (ExpectedSourceIdentity='') or
      (ArchiveDeletionSourceIdentity(Archive)<>ExpectedSourceIdentity) then
      raise EReadError.Create('Архив изменился после выбора книг. Удаление не начато.');
  end;
begin
  Result:=Default(TBookDeletionArchiveInventory); CheckArchiveReadable(Archive); Check;
  // No unpacking and no write access. Keep the inventory stable while the
  // decoder reads metadata, then check the captured source once more.
  Source:=TFileStream.Create(DeletionNativePath(Archive),fmOpenRead or fmShareDenyWrite);
  try
    Check;
    if Source.Size<SizeOf(Signature) then raise EReadError.Create('Архив слишком короткий.');
    Source.ReadBuffer(Signature,SizeOf(Signature)); Source.Position:=0;
    if (Signature[0]=$37) and (Signature[1]=$7A) and (Signature[2]=$BC) and
      (Signature[3]=$AF) and (Signature[4]=$27) and (Signature[5]=$1C) then
      Result.Names:=ReadSevenZipInventory(Source,Cancel)
    else
    begin
      Zip:=TZipFile.Create;
      try
        Zip.Open(Source,zmRead);
        if (Zip.FileCount=0) or (Zip.FileCount>200000) then
          raise EReadError.Create('Неверный размер списка файлов архива.');
        Result.Names:=Zip.FileNames;
        var Headers:=Zip.FileInfos;
        for var I:=0 to High(Headers) do
        begin
          if (I mod 512=0) and Assigned(Cancel) and Cancel() then Abort;
          var RawName:=Headers[I].FileName;
          if ((Headers[I].Flag and $0800)<>0) or (Length(RawName)=0) then Continue;
          var WideLength:=MultiByteToWideChar(CP_UTF8,MB_ERR_INVALID_CHARS,
            PAnsiChar(@RawName[0]),Length(RawName),nil,0);
          if (WideLength=0) or (WideLength=Length(RawName)) then Continue;
          if Result.UnflaggedUtf8Names=nil then
            SetLength(Result.UnflaggedUtf8Names,Length(Headers));
          // Keep the ZIP reader's original names for the actual rewrite.
          // Old archives can omit the UTF-8 bit even when the name is UTF-8.
          Result.UnflaggedUtf8Names[I]:=TEncoding.UTF8.GetString(RawName);
        end;
      finally Zip.Free; end;
    end;
    if (Length(Result.Names)=0) or (Length(Result.Names)>200000) then
      raise EReadError.Create('Неверный размер списка файлов архива.');
    Characters:=0;
    for var Name in Result.Names do
    begin
      Inc(Characters,Length(Name));
      if (Name='') or (Characters>8*1024*1024) then
        raise EReadError.Create('Слишком большой список имён внутри архива.');
    end;
    Check;
  finally Source.Free; end;
end;

function ReadBookDeletionInventory(const Archive,ExpectedSourceIdentity:string;
  const Cancel:TFunc<Boolean>):TArray<string>;
begin
  Result:=ReadBookDeletionArchiveInventory(Archive,ExpectedSourceIdentity,Cancel).Names;
end;

end.
