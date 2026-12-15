unit unit_ReaderAdapters;

interface

type
  TReaderAdapterPackage = record
    ID, Name, SHA256: string;
    Size: Int64;
  end;

function ReaderAdapterFiles(const ID: string): TArray<string>;
function ReaderAdapterPackage(const ID: string; out Package: TReaderAdapterPackage): Boolean;
function ReaderAdapterRequired(const AppPath, ID: string): Boolean;
function ReaderAdapterURL(const Package: TReaderAdapterPackage): string;

function ObsoleteDjVuAdapter(const FileName: string): Boolean;

implementation

uses System.SysUtils, System.IOUtils, System.Hash, unit_MHLExternalTools;

{$I ReaderAdapterPackages.inc}

function ReaderAdapterFiles(const ID: string): TArray<string>;
begin
  Result:=nil;
  if ID='DocSharp' then Exit(TArray<string>.Create('tools/doc/HomeLibDoc.exe',
    'tools/doc/HomeLibDoc-MIT.txt','tools/doc/DocSharp-MIT.txt','tools/doc/b2xtranslator-BSD-3-Clause.txt'));
  if ID='DjVuLibre' then Result:=TArray<string>.Create('tools/djvu/HomeLibDjvu.exe',
    'tools/djvu/COPYING.txt','tools/djvu/COPYRIGHT','tools/djvu/IJG-README.txt',
    'tools/djvu/LIBTIFF-COPYRIGHT.txt','tools/djvu/ZLIB-README.txt',
    'tools/djvu/HomeLibDjvu-source/HomeLibDjvu.dpr','tools/djvu/HomeLibDjvu-source/HomeLibDjvu.dproj',
    'tools/djvu/HomeLibDjvu-source/LICENSE','tools/djvu/HomeLibDjvu-source/README.md',
    'tools/djvu/HomeLibDjvu-source/unit_DjvuProtocol.pas');
end;

function ReaderAdapterPackage(const ID: string; out Package: TReaderAdapterPackage): Boolean;
begin
  Package:=Default(TReaderAdapterPackage);
  for var Item in READER_ADAPTER_PACKAGES do
    if Item.ID=ID then begin Package:=Item; Exit(True); end;
  Result:=False;
end;

function ObsoleteDjVuAdapter(const FileName: string): Boolean;
begin
  Result:=FileExists(FileName) and SameText(THashSHA2.GetHashStringFromFile(FileName),
    '68b8c5f03944f5457e2447bdf8397704902fb5d5dc4e92c15f7a2ad199c2c6a0');
end;

function ReaderAdapterRequired(const AppPath, ID: string): Boolean;
begin
  Result:=False;
  for var Name in ReaderAdapterFiles(ID) do
    if not FileExists(RuntimeFilePath(TPath.Combine(AppPath,Name))) then Exit(True);
  if ID='DjVuLibre' then
    Result:=ObsoleteDjVuAdapter(RuntimeFilePath(TPath.Combine(AppPath,'tools/djvu/HomeLibDjvu.exe')));
end;

function ReaderAdapterURL(const Package: TReaderAdapterPackage): string;
begin
  Result:='https://github.com/Dicur3x/MyHomeLib/releases/download/'+
    'optional-alreader-2.5.1009.25/'+Package.Name;
end;

end.
