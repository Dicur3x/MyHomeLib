unit unit_ReaderDOC;

interface

uses System.SysUtils;

function IsDirectDOCFormat(const Extension: string): Boolean;
function FindDirectDOCReader: string;
function TryRasterizeOfficeWMF(const Input: TBytes; const Canceled: TFunc<Boolean>; out PNG: TBytes): Boolean;
function RenderWordDrawingBatch(const Tool: string; const Request: TBytes; Count: Integer;
  const Canceled: TFunc<Boolean>; TimeoutMs: UInt64 = 15000): TArray<TBytes>;
function PreparedDOCWarning(const FileName: string): string;
function PrepareBinaryDOC(const SourceFile, DocxName, TextName, AppPath: string;
  const CheckCanceled: TProc; out Warning: string; out Partial: Boolean): string;
function PrepareDirectDOC(const SourceFile, OriginalSource, AppPath: string;
  const OnStage: TProc<string> = nil; const IsCanceled: TFunc<Boolean> = nil): string;

implementation

uses System.Classes, System.IOUtils, System.Hash, System.Zip, System.Win.Registry,
  Winapi.Windows, System.RegularExpressions, unit_BookCache, unit_MHLExternalTools, unit_FormatComponents,
  unit_Diagnostics;

const
  DOCStampVersion = 'doc-reflow-v3|';
  ApproximateDOCWarning = 'Некоторые элементы оформления старого DOC могли не перенестись.';
  DOCNoteLayoutWarning = 'Не удалось восстановить все связи сносок DOC. Номера и текст отдельных сносок могут не совпадать.';
  TextOnlyDOCWarning = 'Из DOC формата Word 6/95 извлечён только текст. Оформление и изображения не перенесены.';
  RecoveredDOCWarning = 'В повреждённом DOC сохранился текст. Оформление и данные отмеченных объектов недоступны.';

type
  EDOCReadTimeout = class(Exception);

function IsDirectDOCFormat(const Extension: string): Boolean;
begin Result:=SameText(Extension.TrimLeft(['.']),'doc') or SameText(Extension.TrimLeft(['.']),'dot'); end;

function FindDirectDOCReader: string;
const Views: array[0..1] of Cardinal = (KEY_READ or KEY_WOW64_64KEY,KEY_READ or KEY_WOW64_32KEY);
var Registry: TRegistry; Flags: Cardinal;
begin
  Result:=FindExternalTool('HomeLibDoc.exe','doc');
  if Result='' then Exit;
  // .NET 4 is a Windows component. Check quietly before launching a managed
  // helper, so an older machine gets our own reader message, no installer UI.
  for Flags in Views do
  begin
    Registry:=TRegistry.Create(Flags);
    try
      Registry.RootKey:=HKEY_LOCAL_MACHINE;
      if Registry.OpenKeyReadOnly('\Software\Microsoft\NET Framework Setup\NDP\v4\Full') and
        Registry.ValueExists('Release') and (Registry.ReadInteger('Release')>=394802) then Exit;
    finally Registry.Free; end;
  end;
  Result:='';
end;

function TryRasterizeOfficeWMF(const Input: TBytes; const Canceled: TFunc<Boolean>; out PNG: TBytes): Boolean;
const MaxImageBytes = 16*1024*1024;
var Tool, Work, Source, Destination: string; Started: UInt64; Log: TMemoryStream;
begin
  Result:=False; PNG:=nil;
  // Match the standard, non-placeable WMF header used by embedded Word images.
  if (Length(Input)<18) or (Length(Input)>MaxImageBytes) or not (Input[0] in [1,2]) or
    (Input[1]<>0) or (Input[2]<>9) or (Input[3]<>0) or (Input[4]<>0) or
    not (Input[5] in [1,3]) then Exit;
  Tool:=FindDirectDOCReader;
  if Tool='' then Exit;
  Work:=TPath.Combine(TPath.GetTempPath,'HomeLibre-wmf-'+TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(Work);
  Source:=TPath.Combine(Work,'picture.wmf');
  Destination:=TPath.Combine(Work,'picture.png');
  Log:=nil;
  try
    Log:=TMemoryStream.Create;
    TFile.WriteAllBytes(Source,Input);
    Started:=GetTickCount64;
    try
      RunExternalToolToStream(Tool,['--image-to-png',Source,Destination],Log,
        function: Boolean
        begin
          if Assigned(Canceled) and Canceled() then
            raise EAbort.Create('Чтение отменено.');
          if GetTickCount64-Started>15000 then
            raise EDOCReadTimeout.Create('Превышено время чтения рисунка Word.');
          Result:=False;
        end,0,True,128*1024*1024);
    except
      on E: EMHLExternalToolError do Exit;
      on E: EDOCReadTimeout do Exit;
    end;
    if FileExists(Destination) and (TFile.GetSize(Destination)<=MaxImageBytes) then
    begin
      PNG:=TFile.ReadAllBytes(Destination);
      Result:=Length(PNG)>0;
    end;
  finally
    Log.Free;
    System.SysUtils.DeleteFile(Destination);
    System.SysUtils.DeleteFile(Source);
    Winapi.Windows.RemoveDirectory(PChar(Work));
  end;
end;

function RenderWordDrawingBatch(const Tool: string; const Request: TBytes; Count: Integer;
  const Canceled: TFunc<Boolean>; TimeoutMs: UInt64): TArray<TBytes>;
const MaxImage = 16*1024*1024; MaxBatch = 64*1024*1024;
var Work, Source, Destination: string; Started: UInt64; Log: TMemoryStream;
  Pictures: TZipFile; Index, Entry: Integer; Remaining, Size: Int64;
  procedure CheckCanceled;
  begin
    if Assigned(Canceled) and Canceled() then raise EAbort.Create('Чтение отменено.');
  end;
begin
  Result:=nil;
  if (Length(Request)=0) or (Length(Request)>MaxImage) or (Count<1) or (Count>128) then Exit;
  CheckCanceled;
  Work:=TPath.Combine(TPath.GetTempPath,'HomeLibre-word-drawings-'+TGUID.NewGuid.ToString);
  Source:=TPath.Combine(Work,'drawings.xml'); Destination:=TPath.Combine(Work,'pictures.zip');
  Log:=nil; Pictures:=nil;
  try
    try
      TDirectory.CreateDirectory(Work);
      Log:=TMemoryStream.Create;
      TFile.WriteAllBytes(Source,Request);
      Started:=GetTickCount64;
      RunExternalToolToStream(Tool,['--drawingml-to-png-batch',Source,Destination],Log,
        function: Boolean
        begin
          if Assigned(Canceled) and Canceled() then raise EAbort.Create('Чтение отменено.');
          if GetTickCount64-Started>TimeoutMs then
            raise EDOCReadTimeout.Create('Превышено время чтения рисунков Word.');
          Result:=False;
        end,0,True,256*1024*1024);
      if not FileExists(Destination) or (TFile.GetSize(Destination)>MaxBatch+64*1024) then Exit;
      Pictures:=TZipFile.Create;
      Pictures.Open(Destination,zmRead);
      if Pictures.FileCount>Count then Exit;
      SetLength(Result,Count);
      Remaining:=MaxBatch;
      for Index:=0 to Count-1 do
      begin
        CheckCanceled;
        Entry:=Pictures.IndexOf(IntToStr(Index)+'.png');
        if Entry<0 then Continue;
        Size:=Pictures.FileInfo[Entry].UncompressedSize;
        if (Size<1) or (Size>MaxImage) or (Size>Remaining) then Continue;
        Pictures.Read(Entry,Result[Index]);
        Dec(Remaining,Size);
      end;
    except
      on E: EAbort do raise;
      on E: Exception do
      begin
        LogDiagnosticTrace('word-drawings',E.Message,'DOCX');
        Result:=nil;
      end;
    end;
  finally
    Pictures.Free; Log.Free;
    System.SysUtils.DeleteFile(Destination);
    System.SysUtils.DeleteFile(Source);
    Winapi.Windows.RemoveDirectory(PChar(Work));
  end;
end;

function RecoverShiftedCompoundDOC(const SourceFile, TextName: string; const CheckCanceled: TProc;
  out Warning: string): Boolean;
const
  SectorSize = 512;
  EndOfChain = $FFFFFFFE;
  MaxSourceSize = 64*1024*1024;
  MaxStoryLength = 4000000;
var
  Raw: TBytes;
  Fat: TArray<Cardinal>;
  Seen: TArray<Boolean>;
  Input: TFileStream;
  HeaderFatCount, SectorCount, Directory, DirectoryGap, Difat, Shift: Integer;
  WordSector, WordSize, TableSector, TableSize, WordBase, TableBase, Lid: Integer;
  WordTable, Recovered: string;
  Story: TStringBuilder;
  Page: TEncoding;

  function U16(const Position: Integer): Word;
  begin
    Move(Raw[Position], Result, SizeOf(Result));
  end;

  function U32(const Position: Integer): Cardinal;
  begin
    Move(Raw[Position], Result, SizeOf(Result));
  end;

  function WithinFile(const Offset, Size: Int64): Boolean;
  begin
    Result := (Offset >= SectorSize) and (Size > 0) and (Offset + Size <= Length(Raw));
  end;

  function SectorOffset(const Sector, Gap: Integer): Integer;
  begin
    Result := (Sector+1)*SectorSize-Gap;
  end;

  function ReadUniqueFat(const Gap: Integer): Boolean;
  var Position, Index: Integer; Sector: Cardinal;
  begin
    Result := False;
    Position := SectorOffset(Difat, Gap);
    if not WithinFile(Position, SectorSize) or (U32(Position+SectorSize-4)<>EndOfChain) then Exit;
    Seen[Difat] := True;
    for Index := 0 to High(Fat) do
    begin
      if Index < 109 then Sector := U32(76+Index*4)
      else Sector := U32(Position+(Index-109)*4);
      if (Sector>=Cardinal(SectorCount)) or Seen[Sector] then Exit;
      Seen[Sector] := True;
      Fat[Index] := Sector;
    end;
    Result := True;
  end;

  function ReadStreamEntry(const Position: Integer; out Start, Size: Integer): Boolean;
  var LengthLow, StartLow: Cardinal;
  begin
    LengthLow := U32(Position+120);
    StartLow := U32(Position+116);
    Result := (Raw[Position+66]=2) and (LengthLow>=4096) and (LengthLow<=MaxSourceSize) and
      (U32(Position+124)=0) and (StartLow<Cardinal(SectorCount));
    if Result then
    begin
      Start := Integer(StartLow);
      Size := Integer(LengthLow);
    end;
  end;

  function ContiguousChain(const Start, Size, FatGap: Integer): Boolean;
  var Index, Last, FatIndex, Entry: Integer; Next: Cardinal;
  begin
    Result := False;
    Last := Start+(Size-1) div SectorSize;
    if Last>=SectorCount then Exit;
    for Index := Start to Last do
    begin
      FatIndex := Index div 128;
      if FatIndex>=Length(Fat) then Exit;
      Entry := SectorOffset(Fat[FatIndex], FatGap)+(Index mod 128)*4;
      if not WithinFile(Entry,4) then Exit;
      Next := U32(Entry);
      if Index=Last then
      begin
        if Next<>EndOfChain then Exit;
      end
      else if Next<>Cardinal(Index+1) then Exit;
    end;
    Result := True;
  end;

  function ExtractStory: Boolean;
  var P, FibLongs, FibPairs, TextLength, Clx, ClxSize, Stop, PieceCount,
    Index, StartCP, EndCP, Piece, Count, StartByte: Integer;
    Position, LengthLong, Stored: Cardinal;
    Compressed: Boolean;
  begin
    Result := False;
    if WordSize<512 then Exit;
    P := WordBase+32;
    if U16(P)<>14 then Exit;
    FibLongs := P+2+2*U16(P);
    if U16(FibLongs)<22 then Exit;
    FibPairs := FibLongs+2+4*U16(FibLongs);
    if (FibPairs+2+34*8>WordBase+512) or (U16(FibPairs)<34) then Exit;
    LengthLong := U32(FibLongs+2+3*4);
    if (LengthLong<32) or (LengthLong>MaxStoryLength) then Exit;
    TextLength := Integer(LengthLong);
    Position := U32(FibPairs+2+33*8);
    LengthLong := U32(FibPairs+6+33*8);
    if (Position>=Cardinal(TableSize)) or (LengthLong>Cardinal(TableSize)-Position) or
      (LengthLong<9) then Exit;
    Clx := TableBase+Integer(Position);
    ClxSize := Integer(LengthLong);
    Stop := Clx+ClxSize;
    P := Clx;
    while (P+3<=Stop) and (Raw[P]=1) do Inc(P,3+U16(P+1));
    if (P+5>Stop) or (Raw[P]<>2) or (U32(P+1)<>Cardinal(Stop-P-5)) or ((Stop-P-9) mod 12<>0) then Exit;
    PieceCount := (Stop-P-9) div 12;
    if (PieceCount<1) or (PieceCount>16384) then Exit;
    Inc(P,5);
    if U32(P)<>0 then Exit;
    Piece := P+4*(PieceCount+1);
    for Index := 0 to PieceCount-1 do
    begin
      if (Index mod 256)=0 then CheckCanceled;
      if U32(P+4*(Index+1))>MaxStoryLength then Exit;
      StartCP := U32(P+4*Index);
      EndCP := U32(P+4*(Index+1));
      if EndCP<StartCP then Exit;
      if StartCP>=TextLength then Break;
      if EndCP>TextLength then EndCP := TextLength;
      Count := EndCP-StartCP;
      if Count=0 then Continue;
      Stored := U32(Piece+8*Index+2);
      if (Stored and $80000000)<>0 then Exit;
      Compressed := (Stored and $40000000)<>0;
      StartByte := Integer(Stored and $3FFFFFFF);
      if Compressed then StartByte := StartByte div 2 else Count := Count*2;
      if (StartByte<32) or (StartByte+Count>WordSize) then Exit;
      if Compressed then Story.Append(Page.GetString(Raw,WordBase+StartByte,Count))
      else Story.Append(TEncoding.Unicode.GetString(Raw,WordBase+StartByte,Count));
    end;
    Result := Story.Length=TextLength;
  end;

begin
  Result := False;
  Input := TFileStream.Create(SourceFile,fmOpenRead or fmShareDenyWrite);
  try
    if (Input.Size<4*SectorSize) or (Input.Size>MaxSourceSize) or (Input.Size mod SectorSize=0) then Exit;
    SetLength(Raw,SectorSize);
    Input.ReadBuffer(Raw[0],SectorSize);
    if (U32(0)<>$E011CFD0) or (U32(4)<>$E11AB1A1) or (U16(26)<>3) or
      (U16(28)<>$FFFE) or (U16(30)<>9) or (U32(72)<>1) then Exit;
    if (U32(44)<=109) or (U32(44)>236) or (U32(48)>=Cardinal(Input.Size div SectorSize)) or
      (U32(68)>=Cardinal(Input.Size div SectorSize)) then Exit;
    HeaderFatCount := U32(44);
    Difat := U32(68);
    SectorCount := (Integer(Input.Size)+SectorSize-1) div SectorSize-1;
    DirectoryGap := SectorSize-Integer(Input.Size mod SectorSize);
    Directory := SectorOffset(U32(48), DirectoryGap);
    Input.Position := 0;
    SetLength(Raw,Integer(Input.Size));
    Input.ReadBuffer(Raw[0],Length(Raw));
  finally Input.Free; end;
  CheckCanceled;
  if not WithinFile(Directory,SectorSize) or (Raw[Directory+66]<>5) or
    (TEncoding.Unicode.GetString(Raw,Directory,20)<>'Root Entry') then Exit;
  WordSector := -1; WordSize := 0; TableSector := -1; TableSize := 0;
  // The supported recovery has an intact first directory sector and streams
  // with complete, contiguous chains. It does not interpret unrelated sectors.
  for var Entry := 1 to 3 do
  begin
    var Pos := Directory+Entry*128;
    var NameSize := U16(Pos+64);
    if (NameSize<4) or (NameSize>64) or Odd(NameSize) or (U16(Pos+NameSize-2)<>0) then Continue;
    var Name := TEncoding.Unicode.GetString(Raw,Pos,NameSize-2);
    if Name='WordDocument' then
      if not ReadStreamEntry(Pos, WordSector, WordSize) then Exit;
    if (Name='0Table') or (Name='1Table') then
    begin
      if (TableSector<>-1) or not ReadStreamEntry(Pos, TableSector, TableSize) then Exit;
      WordTable := Name;
    end;
  end;
  if (WordSector<0) or (TableSector<0) then Exit;
  WordBase := SectorOffset(WordSector,0);
  if not WithinFile(WordBase,WordSize) or (U16(WordBase)<>$A5EC) or (U16(WordBase+2)<$C1) or
    ((U16(WordBase+10) and $8100)<>0) then Exit;
  if ((U16(WordBase+10) and $0200)<>0) <> (WordTable='1Table') then Exit;
  Lid := U16(WordBase+6) and $03FF;
  SetLength(Fat,HeaderFatCount);
  SetLength(Seen,SectorCount);
  Page := nil;
  Story := TStringBuilder.Create;
  try
    if Lid in [$02,$19,$22,$23,$2F,$3F,$44] then Page := TEncoding.GetEncoding(1251)
    else Page := TEncoding.GetEncoding(1252);
    for Shift := 1 to SectorSize-1 do
    begin
      FillChar(Seen[0],Length(Seen),0);
      if not ReadUniqueFat(Shift) then Continue;
      // The final directory can have a different displacement from the DIFAT.
      // Accept either only when it validates the complete FAT chain.
      if not (ContiguousChain(WordSector,WordSize,Shift) or ContiguousChain(WordSector,WordSize,DirectoryGap)) or
        not (ContiguousChain(TableSector,TableSize,Shift) or ContiguousChain(TableSector,TableSize,DirectoryGap)) then Continue;
      TableBase := SectorOffset(TableSector, Shift);
      if not WithinFile(TableBase,TableSize) then Continue;
      Story.Clear;
      if not ExtractStory then Continue;
      if Result then Exit(False);
      Result := True;
      Recovered := Story.ToString;
    end;
  finally Story.Free; Page.Free; end;
  if not Result then Exit;
  var Text := Recovered;
  Warning := RecoveredDOCWarning+sLineBreak+'Восстановлен основной текст. Оформление, иллюстрации и отдельные примечания не перенесены.';
  Text := TRegEx.Replace(Text,'\x01+','[Данные объекта недоступны]');
  Text := TRegEx.Replace(Text,'[\x00-\x08\x0E-\x1F]','');
  Text := TRegEx.Replace(Text,'\r\n?|\x0B|\x0C',sLineBreak);
  CheckCanceled;
  TFile.WriteAllText(TextName,Text,TEncoding.UTF8);
end;

function RecoverDamagedDOCText(const SourceFile, TextName: string; const CheckCanceled: TProc;
  out Warning: string): Boolean;
const
  PageField = '(?m)^\x13PAGE[ \t]*';
  PageFieldEnd = '\x15(?=\r?$)';
  PageWithValue = PageField+'\x14([0-9]+)'+PageFieldEnd;
  PageWithoutValue = PageField+PageFieldEnd;
  CommonWords = '(?i)(?<![а-яё])(?:что|для|было|если|только|можно|этот|после|перед|себя|через)(?![а-яё])';
  ObjectMarker = '\x01+';
  UnknownControl = '[\x00-\x08\x0B\x0E-\x1F\x7F-\x9F]';
var Bytes: TBytes; Text: string; Encoding: TEncoding;
  ControlCount, ObjectCount, UnknownCount, MissingPageNumbers: Integer;
begin
  Result:=False;
  if TFile.GetSize(SourceFile)>4*1024*1024 then Exit;
  CheckCanceled;
  Bytes:=TFile.ReadAllBytes(SourceFile);
  if (Length(Bytes)<512) or ((Bytes[0]=$D0) and (Bytes[1]=$CF)) or
    ((Bytes[0]=$DB) and (Bytes[1]=$A5)) then Exit;
  Encoding:=TEncoding.GetEncoding(1251);
  try Text:=Encoding.GetString(Bytes);
  finally Encoding.Free; end;
  // A recovered Word text stream has ordinary paragraph text and sole-line
  // PAGE fields. Reject general binary files and ambiguous legacy encodings.
  MissingPageNumbers:=TRegEx.Matches(Text,PageWithoutValue).Count;
  if ((MissingPageNumbers=0) and not TRegEx.IsMatch(Text,PageWithValue)) or
    (TRegEx.Matches(Copy(Text,1,65536),CommonWords).Count<8) then Exit;
  ControlCount:=TRegEx.Matches(Text,UnknownControl).Count;
  if (ControlCount>Length(Text) div 200) or (ControlCount>4096) then Exit;
  Text:=TRegEx.Replace(Text,PageWithValue,'$1');
  Text:=TRegEx.Replace(Text,PageWithoutValue,'[Номер страницы недоступен]');
  ObjectCount:=TRegEx.Matches(Text,ObjectMarker).Count;
  Text:=TRegEx.Replace(Text,ObjectMarker,'[Данные объекта недоступны]');
  UnknownCount:=TRegEx.Matches(Text,UnknownControl).Count;
  Text:=TRegEx.Replace(Text,UnknownControl,#$FFFD);
  CheckCanceled;
  TFile.WriteAllText(TextName,Text,TEncoding.UTF8);
  Warning:=RecoveredDOCWarning;
  if ObjectCount>0 then Warning:=Warning+sLineBreak+'Места недоступных объектов отмечены в тексте ('+IntToStr(ObjectCount)+').';
  if UnknownCount>0 then Warning:=Warning+sLineBreak+'Неизвестные служебные знаки заменены на � ('+IntToStr(UnknownCount)+').';
  if MissingPageNumbers>0 then Warning:=Warning+sLineBreak+'Поля без номера страницы отмечены в тексте ('+IntToStr(MissingPageNumbers)+').';
  Result:=True;
end;

function PrepareBinaryDOC(const SourceFile, DocxName, TextName, AppPath: string;
  const CheckCanceled: TProc; out Warning: string; out Partial: Boolean): string;
var Tool, RichTool, TextTool: string; Log: TStringStream; Legacy: Boolean;
  WorkerTimeout: UInt64; WorkerMemory: NativeUInt;
  function RunWorker(const Worker, Destination: string): Boolean;
  var Started: UInt64;
  begin
    Log.Clear;
    CheckCanceled;
    Started:=GetTickCount64;
    try
      RunExternalToolToStream(Worker,[TPath.GetFullPath(SourceFile),TPath.GetFullPath(Destination)],Log,
        function: Boolean
        begin
          CheckCanceled;
          if GetTickCount64-Started>WorkerTimeout then
            raise EDOCReadTimeout.CreateFmt('Чтение DOC превысило %d секунд.',[WorkerTimeout div 1000]);
          Result:=False;
        end,0,True,WorkerMemory);
    except
      on E: EMHLExternalToolError do Exit(False);
    end;
    CheckCanceled;
    Result:=FileExists(Destination) and (TFile.GetSize(Destination)>0);
  end;
  function ValidDocx: Boolean;
  var Zip: TZipFile;
  begin
    Zip:=TZipFile.Create;
    try
      try
        Zip.Open(DocxName,zmRead);
        Result:=(Zip.IndexOf('word/document.xml')>=0) and (Zip.IndexOf('[Content_Types].xml')>=0);
      except
        on E: EZipException do Result:=False;
      end;
    finally Zip.Free; end;
  end;
  procedure CheckPassword;
  begin
    if Log.DataString.Contains('ERROR PASSWORD') then
      raise Exception.Create('Этот DOC защищён паролем. Если у вас есть пароль, сохраните копию в DOCX без пароля.');
  end;
begin
  Warning:=''; Partial:=False;
  WorkerTimeout:=30000; WorkerMemory:=384*1024*1024;
  if TFile.GetSize(SourceFile)>2*1024*1024 then
  begin
    WorkerTimeout:=120000;
    WorkerMemory:=768*1024*1024;
  end;
  Tool:=FindDirectDOCReader;
  if Tool='' then raise EMHLComponentRequired.Create('DocSharp','Для этого DOC нужен компонент DocSharp.');
  Log:=TStringStream.Create('',TEncoding.UTF8);
  try
    if RunWorker(Tool,DocxName) and ValidDocx then
    begin
      Partial:=Log.DataString.Contains('NOTE_LAYOUT ');
      if Partial then Warning:=DOCNoteLayoutWarning;
      Exit(DocxName);
    end;
    CheckPassword;
    Legacy:=Log.DataString.Contains('ERROR OLD');
    if not Legacy and (RecoverShiftedCompoundDOC(SourceFile,TextName,CheckCanceled,Warning) or
      RecoverDamagedDOCText(SourceFile,TextName,CheckCanceled,Warning)) then
    begin
      Partial:=True;
      Exit(TextName);
    end;
    RichTool:=RuntimeFilePath(TPath.Combine(AppPath,LEGACY_DOC_RICH_WORKER));
    if FileExists(RichTool) then
    begin
      // The destination is private to this operation. Discard a partial
      // result so the second worker can also require a new output file.
      if FileExists(DocxName) then TFile.Delete(DocxName);
      var RichReady:=False;
      try
        RichReady:=RunWorker(RichTool,DocxName) and ValidDocx;
      except
        on E: EDOCReadTimeout do
          if not (Legacy or Log.DataString.Contains('LEGACY DOC')) then raise;
      end;
      CheckPassword;
      Legacy:=Legacy or Log.DataString.Contains('LEGACY DOC');
      if RichReady then
      begin
        if Log.DataString.Contains('DOC APPROXIMATED') then Warning:=ApproximateDOCWarning;
        var Losses:=TRegEx.Match(Log.DataString,'DOC DROPPED (\d+) (\d+) (\d+)');
        if Losses.Success then
        begin
          Partial:=True;
          Warning:='Из DOC можно сохранить доступное содержимое. Часть объектов не читается.';
          if Losses.Groups[1].Value<>'0' then Warning:=Warning+sLineBreak+'Формул: '+Losses.Groups[1].Value+'.';
          if Losses.Groups[2].Value<>'0' then Warning:=Warning+sLineBreak+'Иллюстраций: '+Losses.Groups[2].Value+'.';
          if Losses.Groups[3].Value<>'0' then Warning:=Warning+sLineBreak+'Других элементов: '+Losses.Groups[3].Value+'.';
        end;
        var Drawings:=TRegEx.Match(Log.DataString,'DOC RASTERIZED ([1-9]\d*)');
        if Drawings.Success then
        begin
          Partial:=True;
          if Warning<>'' then Warning:=Warning+sLineBreak;
          Warning:=Warning+'Схемы и фигуры DOC сохранены как изображения ('+Drawings.Groups[1].Value+
            '). Их расположение может отличаться.';
          var Incomplete:=TRegEx.Match(Log.DataString,'DOC RASTERIZED_PARTIAL ([1-9]\d*)');
          if Incomplete.Success then Warning:=Warning+sLineBreak+
            'Схем с неполным изображением: '+Incomplete.Groups[1].Value+'.';
        end;
        Exit(DocxName);
      end;
    end;
    if not Legacy then
      raise Exception.Create('Не удалось прочитать DOC. Возможно, файл повреждён или использует неподдерживаемый вариант формата.');
    TextTool:=RuntimeFilePath(TPath.Combine(AppPath,LEGACY_DOC_WORKER));
    if not FileExists(TextTool) then
      raise EMHLComponentRequired.Create('BookProcessing','Для обработки DOC формата Word 6/95 обновите модуль обработки книг.');
    if not RunWorker(TextTool,TextName) then
      raise Exception.Create('Не удалось извлечь текст из старого DOC. Можно сохранить копию в исходном формате.');
    Warning:=TextOnlyDOCWarning;
    Partial:=True;
    Result:=TextName;
  finally Log.Free; end;
end;

function PreparedDOCWarning(const FileName: string): string;
var Stamp, StampFile: string;
begin
  Result:='';
  if not CanonicalBookCacheName(ExtractFileName(FileName)).StartsWith(BOOK_CACHE_FILE_PREFIX+'doc-',True) then Exit;
  StampFile:=FileName+'.source';
  if not FileExists(StampFile) then Exit;
  try
    if TFile.GetSize(StampFile)>65536 then Exit;
    Stamp:=TFile.ReadAllText(StampFile,TEncoding.UTF8);
  except
    on E: EInOutError do Exit;
    on E: EStreamError do Exit;
  end;
  if not Stamp.StartsWith(DOCStampVersion) then Exit;
  if Stamp.EndsWith('|recovered-text') then Result:='Восстановлен доступный текст DOC'
  else if Stamp.EndsWith('|text') then Result:='Открыт только текст DOC'
  else if Stamp.EndsWith('|approximate') then Result:='Оформление DOC перенесено частично';
end;

function PrepareDirectDOC(const SourceFile, OriginalSource, AppPath: string;
  const OnStage: TProc<string>; const IsCanceled: TFunc<Boolean>): string;
var Input: TStream; Writer: TBookCacheWrite;
  Tool, Stamp, TemporaryDocx, TemporaryText, TemporaryStamp, Dependency,
  DocxName, TextName, Prepared, Warning: string;
  Attributes: TWin32FileAttributeData;
  CheckCanceled: TProc;
  procedure AddStamp(const FileName: string);
  begin
    Stamp:=Stamp+'|'+FileName+'|';
    if GetFileAttributesEx(PChar(FileName),GetFileExInfoStandard,@Attributes) then
      Stamp:=Stamp+IntToStr(Attributes.nFileSizeHigh)+':'+IntToStr(Attributes.nFileSizeLow)+'|'+
        IntToStr(Attributes.ftLastWriteTime.dwHighDateTime)+':'+IntToStr(Attributes.ftLastWriteTime.dwLowDateTime);
  end;
  function Reuse(const Name: string): Boolean;
  var StoredStamp: string;
  begin
    Result:=False;
    if not FileExists(Name) or not FileExists(Name+'.source') then Exit;
    try
      StoredStamp:=TFile.ReadAllText(Name+'.source',TEncoding.UTF8);
    except
      on E: EInOutError do Exit;
      on E: EStreamError do Exit;
    end;
    if StoredStamp=Stamp+'|approximate' then Warning:=ApproximateDOCWarning
    else if StoredStamp=Stamp+'|notes' then Warning:=DOCNoteLayoutWarning
    else if StoredStamp=Stamp+'|recovered-text' then Warning:=RecoveredDOCWarning
    else if StoredStamp=Stamp+'|text' then Warning:=TextOnlyDOCWarning
    else if StoredStamp<>Stamp then Exit;
    RegisterBookCacheFile(Name,OriginalSource);
    if Assigned(OnStage) then
      if Warning<>'' then OnStage(Warning)
      else OnStage('Открытие DOC из кэша…');
    Result:=True;
  end;
begin
  Result:=SourceFile; if not IsDirectDOCFormat(ExtractFileExt(SourceFile)) then Exit;
  CheckCanceled:=procedure
  begin
    if (Assigned(IsCanceled) and IsCanceled()) or
      ((GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated) then Abort;
  end;
  CheckCanceled;
  Tool:=FindDirectDOCReader;
  if Tool='' then raise EMHLComponentRequired.Create('DocSharp','Для этой книги нужен модуль DocSharp.');
  Input:=OpenCachedBookFile(SourceFile);
  try
    if (Input.Size<512) or (Input.Size>64*1024*1024) then
      raise Exception.Create('Размер DOC превышает предел читалки (64 МБ) или файл неполный.');
    Stamp:=DOCStampVersion+BookCacheInputStamp(SourceFile,OriginalSource); AddStamp(Tool);
    for Dependency in ['DocSharp.Binary.Doc.dll','DocSharp.Binary.Common.dll'] do
      AddStamp(TPath.Combine(ExtractFilePath(Tool),Dependency));
    AddStamp(RuntimeFilePath(TPath.Combine(AppPath,LEGACY_DOC_RICH_WORKER)));
    AddStamp(RuntimeFilePath(TPath.Combine(AppPath,LEGACY_DOC_WORKER)));
    var CacheBase:=TPath.Combine(BookCachePath,BOOK_CACHE_FILE_PREFIX+'doc-'+Copy(THashSHA2.GetHashString(SourceFile),1,32));
    DocxName:=ExistingBookCacheFile(CacheBase+'.docx');
    TextName:=ExistingBookCacheFile(CacheBase+'.txt');
    Warning:='';
    if Reuse(DocxName) then Exit(DocxName);
    if Reuse(TextName) then Exit(TextName);
    if Assigned(OnStage) then OnStage('Открытие текста и изображений DOC…');
    ForceDirectories(ExtractFileDir(DocxName));
    ForceDirectories(ExtractFileDir(TextName));
    Writer:=TBookCacheWrite.Create(OriginalSource);
    try
      TemporaryDocx:=Writer.TemporaryName(DocxName);
      TemporaryText:=Writer.TemporaryName(TextName);
      var Partial: Boolean;
      Prepared:=PrepareBinaryDOC(SourceFile,TemporaryDocx,TemporaryText,AppPath,CheckCanceled,Warning,Partial);
      Result:=DocxName;
      if Prepared=TemporaryText then
      begin
        Result:=TextName;
        if Warning.StartsWith(RecoveredDOCWarning) then Stamp:=Stamp+'|recovered-text'
        else Stamp:=Stamp+'|text';
      end
      else if Warning=DOCNoteLayoutWarning then Stamp:=Stamp+'|notes'
      else if Warning<>'' then Stamp:=Stamp+'|approximate';
      TemporaryStamp:=Writer.TemporaryName(Result+'.source');
      TFile.WriteAllText(TemporaryStamp,Stamp,TEncoding.UTF8);
      CheckCanceled;
      Writer.Publish(Prepared,Result,TemporaryStamp);
      if (Warning<>'') and Assigned(OnStage) then OnStage(Warning);
    finally Writer.Free; end;
  finally Input.Free; end;
end;

end.
