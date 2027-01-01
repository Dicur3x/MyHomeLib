unit unit_ReaderRaster;

interface

uses Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.Generics.Collections, Vcl.Graphics,
  unit_ReaderPDF, unit_MHLArchiveHelpers, unit_ReaderDjvuNative;

function IsRasterReaderFormat(const Extension: string): Boolean;
function FindFollowingComic(const FileName: string): string;
function CanReadTiffDirectly(const FileName: string): Boolean;

type
  TReaderRasterPage = record
    Pixels: TBytes;
    Width, Height, SourceWidth, SourceHeight, RenderEdge, TargetWidth: Integer;
    Used: Int64;
  end;
  // Bounded pixel and comic image caches retain nearby pages while reading.
  TReaderRaster = class(TReaderPDF)
  private
    FArchive: TMHLZip;
    FOutline: TArray<TPDFChapter>;
    FArchiveEntries: TArray<Integer>;
    FFolderPages: TArray<string>;
    FComicSources: TDictionary<Integer,TBytes>;
    FComicSourceBytes, FComicDirection: Integer;
    FFileName, FFirstPageError: string;
    FPageCache: TDictionary<Integer,TReaderRasterPage>;
    FCacheLock: TObject;
    FVisiblePage, FVisibleFirst, FVisibleCount: Integer;
    FCacheBytes, FCacheClock: Int64;
    FTiff, FDjvu: Boolean;
    FSourceStream: TStream;
    FNativeDjvu: TReaderDjvuNative;
    function GetNativeDjvu: Boolean;
    procedure LoadFolderPages;
    procedure CacheComicSource(Index, Anchor: Integer; const Data: TBytes);
    procedure PrepareComicSources(Index, Direction: Integer);
    function OpenComicPage(Index: Integer): TStream;
    function DecodePage(Index, RenderEdge, TargetWidth: Integer): TReaderRasterPage;
    function PreparedFor(const Page: TReaderRasterPage; MinEdge, MinWidth: Integer): Boolean;
    function CachedPage(Index: Integer; out Page: TReaderRasterPage; Visible: Boolean = False): Boolean;
  public
    constructor Create(const FileName: string; RenderEdge: Integer = 4000;
      RequireImageOnly: Boolean = False; RecoverFirstPage: Boolean = False);
    destructor Destroy; override;
    function AsyncPages: Boolean; override;
    property NativeDjvu: Boolean read GetNativeDjvu;
    procedure PreparePage(Index: Integer; Prefetch: Boolean = False; RenderEdge: Integer = 4000; TargetWidth: Integer = 0); override;
    function IsPageCached(Index: Integer; MinEdge: Integer = 0; MinWidth: Integer = 0): Boolean; override;
    procedure SetVisibleRange(First, Count: Integer); override;
    function PageSize(Index: Integer): TPoint; override;
    function SourcePageSize(Index: Integer): TPoint;
    function PreparedPagePixels(Index: Integer; out Width, Height: Integer): TBytes;
    function FitsContinuousWidth: Boolean;
    procedure DrawVisiblePage(Index: Integer; Canvas: TCanvas; const Bounds, Clip: TRect);
    function Render(Index, Width, Height: Integer; Night: Boolean = False): TBitmap; override;
    procedure PrintPage(Index: Integer; Device: HDC; const Area: TRect); override;
    function Chapters: TArray<TPDFChapter>; override;
    function DisplayName: string; override;
    function HasTextSearch: Boolean; override;
    function FindOnPage(Page: Integer; const Query: string; Start: Integer;
      out Match: TPDFMatch; MatchCase: Boolean = False; WholeWord: Boolean = False;
      Backward: Boolean = False): Boolean; override;
    function FindAllOnPage(Page: Integer; const Query: string; MatchCase,
      WholeWord: Boolean): TArray<TPDFMatch>; override;
    property FirstPageError: string read FFirstPageError;
  end;

implementation

uses Winapi.ActiveX, Winapi.Wincodec, System.Math, System.IOUtils,
  System.Generics.Defaults, System.RegularExpressions, System.Win.ComObj,
  unit_WebPCompat, unit_ReaderDjvu, unit_BookCache, unit_MHLExternalTools;

const ComicPageLimit = 32*1024*1024;
  ComicSourceBudget = 24*1024*1024;
  ComicSourcePageLimit = 12;

type TBitmap = Vcl.Graphics.TBitmap;
  TComicPageStream = class(TMemoryStream)
  public
    function Write(const Buffer; Count: Longint): Longint; override;
  end;

function TComicPageStream.Write(const Buffer; Count: Longint): Longint;
begin
  if (Count<0) or (Position>ComicPageLimit-Int64(Count)) then
    raise EReadError.Create('Распакованное изображение комикса превышает 32 МБ.');
  Result:=inherited Write(Buffer,Count);
end;

function ImageExtension(const E: string): Boolean;
begin Result:=Pos('|'+LowerCase(E)+'|','|.jpg|.jpeg|.png|.gif|.bmp|.webp|.tif|.tiff|')>0; end;

function IsRasterReaderFormat(const Extension: string): Boolean;
begin Result:=ImageExtension(Extension) or (Pos('|'+LowerCase(Extension)+'|','|.cbr|.cbz|.cb7|.djvu|.djv|.dju|.djm|.djvm|')>0); end;

function PageCompare(const A,B: string): Integer;
var I,J,AI,BJ: Integer; X,Y: string;
begin
  I:=1; J:=1;
  while (I<=Length(A)) and (J<=Length(B)) do
  begin
    if CharInSet(A[I],['0'..'9']) and CharInSet(B[J],['0'..'9']) then
    begin
      AI:=I; BJ:=J;
      while (I<=Length(A)) and CharInSet(A[I],['0'..'9']) do Inc(I);
      while (J<=Length(B)) and CharInSet(B[J],['0'..'9']) do Inc(J);
      X:=Copy(A,AI,I-AI).TrimLeft(['0']); Y:=Copy(B,BJ,J-BJ).TrimLeft(['0']);
      Result:=Length(X)-Length(Y); if Result<>0 then Exit;
      Result:=CompareStr(X,Y); if Result<>0 then Exit;
    end
    else
    begin Result:=CompareText(A[I],B[J]); if Result<>0 then Exit; Inc(I); Inc(J); end;
  end;
  Result:=(Length(A)-I)-(Length(B)-J);
  if Result=0 then Result:=CompareStr(A,B);
end;

function ComicFolderPages(const FileName: string; FirstOnly: Boolean): TArray<string>; forward;

function FindFollowingComic(const FileName: string): string;
const ArchiveExtensions = '|.cbz|.cbr|.cb7|.zip|.rar|.7z|';
var Source, Parent, Family, Number, CandidateFamily, CandidateNumber, BestNumber, BestFile, Ext: string;
  Comparison: Integer; Attributes: DWORD; Ambiguous, Folder: Boolean; Archive: TMHLZip;

  function ReadNumber(const Path: string; out Prefix, Sequence: string): Boolean;
  var Name: string; Match: TMatch;
  begin
    Name:=ExtractFileName(Path);
    if not Folder then Name:=ChangeFileExt(Name,'');
    // Chapter folders often have a title after the number, and the next
    // volume may start at chapter one again.
    Match:=TRegEx.Match(Name,'^(.*?)(?:^|[\s_.-])(?:том|vol(?:ume)?\.?|v)[\s_.-]*([0-9]+)[\s_.-]*(?:глава|chapter|ch\.?|c)[\s_.-]*([0-9]+(?:[-_.][0-9]+)*)(?![0-9])',
      [roIgnoreCase]);
    if Match.Success then
    begin
      Prefix:='volume:'+Match.Groups[1].Value.Trim([' ','_','-','.']);
      Sequence:=Match.Groups[2].Value+'-'+Match.Groups[3].Value;
    end
    else
    begin
      Match:=TRegEx.Match(Name,'^(.*?)(?:^|[\s_.-])(?:глава|chapter|ch\.?|c)[\s_.-]*([0-9]+(?:[-_.][0-9]+)*)(?![0-9])',
        [roIgnoreCase]);
      if not Match.Success then Match:=TRegEx.Match(Name,'^(.*?)([0-9]+(?:[-_.][0-9]+)*)[^0-9]*$');
      if not Match.Success then Exit(False);
      Prefix:=Match.Groups[1].Value.Trim;
      Sequence:=Match.Groups[2].Value;
    end;
    Sequence:=Sequence.Replace('.','-').Replace('_','-');
    Sequence:=TRegEx.Replace(Sequence,'(^|-)0+(?=[0-9])','$1');
    Result:=True;
  end;

begin
  Result:='';
  Source:=ExcludeTrailingPathDelimiter(FileName);
  Folder:=DirectoryExists(FileName);
  Parent:=ExtractFileDir(Source);
  if (Parent='') or not ReadNumber(Source,Family,Number) then Exit;
  BestFile:=''; Ambiguous:=False;
  for var Candidate in TDirectory.GetFileSystemEntries(Parent) do
  begin
    Attributes:=GetFileAttributes(PChar(Candidate));
    if (Attributes=INVALID_FILE_ATTRIBUTES) or (Attributes and FILE_ATTRIBUTE_REPARSE_POINT<>0) or
      ((Attributes and FILE_ATTRIBUTE_DIRECTORY<>0)<>Folder) then Continue;
    Ext:=LowerCase(ExtractFileExt(Candidate));
    if (not Folder and (Pos('|'+Ext+'|',ArchiveExtensions)=0)) or
      not ReadNumber(Candidate,CandidateFamily,CandidateNumber) or
      not SameText(Family,CandidateFamily) or (PageCompare(CandidateNumber,Number)<=0) then Continue;
    if BestFile='' then Comparison:=-1 else Comparison:=PageCompare(CandidateNumber,BestNumber);
    if Comparison<0 then
    begin BestFile:=Candidate; BestNumber:=CandidateNumber; Ambiguous:=False; end
    else if Comparison=0 then Ambiguous:=True;
  end;
  if (BestFile='') or Ambiguous then Exit;
  if Folder then
  begin
    if Length(ComicFolderPages(BestFile,True))>0 then Result:=BestFile;
    Exit;
  end;
  Ext:=LowerCase(ExtractFileExt(BestFile));
  Archive:=TMHLZip.Create(BestFile,True,False,nil,(Ext<>'.zip') and (Ext<>'.cbz'));
  try
    if Archive.IsImageOnlyComic then Result:=BestFile;
  finally Archive.Free; end;
end;

function CanReadTiffDirectly(const FileName: string): Boolean;
var Factory: IWICImagingFactory; Decoder: IWICBitmapDecoder; Stream: IWICStream;
  Capabilities: DWORD; COMStatus: HRESULT;
begin
  Result:=False;
  COMStatus:=CoInitializeEx(nil,COINIT_APARTMENTTHREADED);
  if Failed(COMStatus) and (COMStatus<>RPC_E_CHANGED_MODE) then Exit;
  try
    if Failed(CoCreateInstance(CLSID_WICImagingFactory,nil,CLSCTX_INPROC_SERVER,IWICImagingFactory,Factory)) then Exit;
    if Failed(Factory.CreateStream(Stream)) then Exit;
    if Failed(Stream.InitializeFromFilename(PWideChar(FileName),GENERIC_READ)) then Exit;
    if Failed(CoCreateInstance(CLSID_WICTiffDecoder,nil,CLSCTX_INPROC_SERVER,IWICBitmapDecoder,Decoder)) then Exit;
    Capabilities:=0;
    Result:=Succeeded(Decoder.QueryCapability(Stream,Capabilities)) and
      ((Capabilities and WICBitmapDecoderCapabilityCanDecodeAllImages)<>0);
  finally
    Decoder:=nil; Stream:=nil; Factory:=nil;
    if Succeeded(COMStatus) then CoUninitialize;
  end;
end;

procedure TiffDecoder(const FileName: string; out Factory: IWICImagingFactory;
  out Decoder: IWICBitmapDecoder);
begin
  OleCheck(CoCreateInstance(CLSID_WICImagingFactory,nil,CLSCTX_INPROC_SERVER,IWICImagingFactory,Factory));
  OleCheck(Factory.CreateDecoderFromFilename(PWideChar(FileName),GUID_NULL,GENERIC_READ,WICDecodeMetadataCacheOnDemand,Decoder));
end;

function ComicFolderPages(const FileName: string; FirstOnly: Boolean): TArray<string>;
var Paths: TList<string>; Directories: TStack<string>; Folder, Base, Relative: string;
  Attributes: DWORD;
begin
  Base:=IncludeTrailingPathDelimiter(FileName);
  Paths:=TList<string>.Create;
  Directories:=TStack<string>.Create;
  try
    Directories.Push(FileName);
    while Directories.Count>0 do
    begin
      if (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
      Folder:=Directories.Pop;
      for var Child in TDirectory.GetFileSystemEntries(Folder) do
      begin
        if (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
        Attributes:=GetFileAttributes(PChar(Child));
        if (Attributes=INVALID_FILE_ATTRIBUTES) or (Attributes and FILE_ATTRIBUTE_REPARSE_POINT<>0) then Continue;
        Relative:=Copy(Child,Length(Base)+1,MaxInt).Replace('\','/');
        if Relative.StartsWith('__MACOSX/',True) or SameText(Relative,'__MACOSX') then Continue;
        if Attributes and FILE_ATTRIBUTE_DIRECTORY<>0 then Directories.Push(Child)
        else if IsComicPageName(Relative) then
        begin
          if FirstOnly then Exit(TArray<string>.Create(Child));
          if Paths.Count>=100000 then raise EReadError.Create('В папке слишком много страниц комикса.');
          Paths.Add(Child);
        end;
      end;
    end;
    Paths.Sort(TComparer<string>.Construct(
      function(const A,B: string): Integer
      begin Result:=PageCompare(A,B); end));
    Result:=Paths.ToArray;
  finally Directories.Free; Paths.Free; end;
end;

procedure TReaderRaster.LoadFolderPages;
begin
  FFolderPages:=ComicFolderPages(FFileName,False);
  FPageCount:=Length(FFolderPages);
  if FPageCount=0 then raise EReadError.Create('В папке не найдены изображения страниц.');
end;

constructor TReaderRaster.Create(const FileName: string; RenderEdge: Integer; RequireImageOnly, RecoverFirstPage: Boolean);
var Names: TList<Integer>; I, SortChecks: Integer; Name, E: string; Factory: IWICImagingFactory;
  Decoder: IWICBitmapDecoder; Frames: Cardinal;
begin
  inherited CreateEmpty; FFileName:=TPath.GetFullPath(FileName); FVisiblePage:=-1;
  FCacheLock:=TObject.Create; FPageCache:=TDictionary<Integer,TReaderRasterPage>.Create;
  E:=LowerCase(ExtractFileExt(FFileName));
  var Folder:=DirectoryExists(FFileName);
  if not Folder then
  begin
    FTiff:=(E='.tif') or (E='.tiff');
    FDjvu:=Pos('|'+E+'|','|.djvu|.djv|.dju|.djm|.djvm|')>0;
    FSourceStream:=OpenCachedBookFile(FFileName);
  end;
  if Folder then LoadFolderPages
  else if FDjvu then
  begin
    Name:=FFileName;
    if NativeDjvuAvailable then
    begin
      FNativeDjvu:=TReaderDjvuNative.Create(FFileName);
      FPageCount:=FNativeDjvu.PageCount;
      Name:=FNativeDjvu.SourceForReading;
    end
    else FPageCount:=DjvuPageCount(FFileName);
    try
      FOutline := DjvuOutline(Name, FPageCount);
    except
      on E: EAbort do raise;
      // Optional damaged metadata must not prevent opening the pages.
      on E: Exception do FOutline := nil;
    end;
  end
  else if ImageExtension(E) then
  begin
    FPageCount:=1;
    if FTiff then
    begin TiffDecoder(FFileName,Factory,Decoder); OleCheck(Decoder.GetFrameCount(Frames));
      if (Frames=0) or (Frames>100000) then raise Exception.Create('Некорректное число страниц TIFF.');
      FPageCount:=Frames;
    end;
  end
  else
  begin
    FArchive:=TMHLZip.Create(FFileName,True,False,
      function: Boolean begin Result:=(GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated; end,
      (E<>'.cbz') and (E<>'.zip'));
    if RequireImageOnly and not FArchive.IsImageOnlyComic then
      raise ENotSupportedException.Create('Этот архив содержит документы, а не только страницы комикса.');
    Names:=TList<Integer>.Create;
    try
      for I:=0 to FArchive.FileCount-1 do
      begin
        if (I mod 256=0) and (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
        Name:=FArchive.FileNames[I].Replace('\','/');
        if IsComicPageName(Name) then Names.Add(I);
      end;
      SortChecks:=0;
      Names.Sort(TComparer<Integer>.Construct(
        function(const A,B: Integer): Integer
        begin
          Inc(SortChecks);
          if (SortChecks mod 1024=0) and (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
          Result:=PageCompare(FArchive.FileNames[A],FArchive.FileNames[B]);
        end));
      FArchiveEntries:=Names.ToArray;
    finally Names.Free; end;
    FPageCount:=Length(FArchiveEntries);
    if FPageCount=0 then raise Exception.Create('В комиксе не найдены изображения страниц.');
    if RecoverFirstPage and (FPageCount>1) then
    begin
      FComicSources:=TDictionary<Integer,TBytes>.Create;
      FComicDirection:=1;
    end;
  end;
  if RecoverFirstPage and FDjvu and (FPageCount>1) then Exit;
  try
    PreparePage(0,False,RenderEdge);
  except
    on E: EMHLComponentRequired do raise;
    on E: EAbort do raise;
    on E: EOutOfMemory do raise;
    on E: Exception do
    begin
      if not RecoverFirstPage or (FPageCount=1) then raise;
      FFirstPageError:=E.Message;
      if FFirstPageError='' then FFirstPageError:=E.ClassName;
    end;
  end;
end;

destructor TReaderRaster.Destroy;
begin FNativeDjvu.Free; FArchive.Free; FSourceStream.Free; FComicSources.Free; FPageCache.Free; FCacheLock.Free; inherited; end;

function TReaderRaster.CachedPage(Index: Integer; out Page: TReaderRasterPage; Visible: Boolean): Boolean;
begin
  TMonitor.Enter(FCacheLock);
  try
    Result:=FPageCache.TryGetValue(Index,Page);
    if Result then
    begin
      Inc(FCacheClock); Page.Used:=FCacheClock; FPageCache[Index]:=Page;
      if Visible then FVisiblePage:=Index;
    end;
  finally TMonitor.Exit(FCacheLock); end;
end;

procedure TReaderRaster.SetVisibleRange(First, Count: Integer);
var Page: TReaderRasterPage;
begin
  TMonitor.Enter(FCacheLock);
  try
    if Assigned(FComicSources) and (FVisibleCount>0) and (First<>FVisibleFirst) then
      FComicDirection:=Sign(First-FVisibleFirst);
    FVisibleFirst:=Max(0,First); FVisibleCount:=EnsureRange(Count,1,2);
    // Refit buffers retained from a magnified single-page view before loading
    // its neighbour. The displayed composite remains valid while reloading.
    if FVisibleCount=2 then
      for var I:=FVisibleFirst to FVisibleFirst+1 do
        if FPageCache.TryGetValue(I,Page) and (Page.RenderEdge>3200) then
        begin Dec(FCacheBytes,Length(Page.Pixels)); FPageCache.Remove(I); end;
  finally TMonitor.Exit(FCacheLock); end;
end;

function TReaderRaster.IsPageCached(Index, MinEdge, MinWidth: Integer): Boolean;
var Page: TReaderRasterPage;
begin
  TMonitor.Enter(FCacheLock);
  try
    Result:=FPageCache.TryGetValue(Index,Page);
    if Result then Result:=PreparedFor(Page,MinEdge,MinWidth);
  finally TMonitor.Exit(FCacheLock); end;
end;

function TReaderRaster.PreparedFor(const Page: TReaderRasterPage; MinEdge, MinWidth: Integer): Boolean;
begin
  if MinWidth<0 then Exit((Page.TargetWidth<0) or
    ((Page.Width=Page.SourceWidth) and (Page.Height=Page.SourceHeight)));
  if (Page.TargetWidth<0) and ((MinEdge>0) or (MinWidth>0)) and
    (Int64(Page.Width)*Page.Height>11500000) then Exit(False);
  if MinWidth>0 then
    Exit((Page.TargetWidth>=MinWidth) or (Page.Width>=MinWidth) or (Page.Width=Page.SourceWidth));
  Result:=(MinEdge=0) or ((Page.TargetWidth=0) and (Page.RenderEdge>=MinEdge)) or
    (Max(Page.Width,Page.Height)>=MinEdge);
end;

function TReaderRaster.GetNativeDjvu: Boolean;
begin
  Result:=Assigned(FNativeDjvu);
end;

function TReaderRaster.AsyncPages: Boolean;
begin Result:=True; end;

procedure TReaderRaster.PreparePage(Index: Integer; Prefetch: Boolean; RenderEdge, TargetWidth: Integer);
var Page, Visible, Old: TReaderRasterPage; Pair: TPair<Integer,TReaderRasterPage>;
  Oldest, Protected, Budget, PageLimit: Integer; Stamp: Int64;
begin
  Budget:=96*1024*1024;
  PageLimit:=3;
  // Keep look-ahead previews and recently visited pages in the same byte budget.
  if FPageCount>1 then PageLimit:=12;
  if TargetWidth<0 then Budget:=2*Budget;
  RenderEdge:=EnsureRange(RenderEdge,200,4000);
  TMonitor.Enter(FCacheLock);
  try if FVisibleCount=2 then RenderEdge:=Min(RenderEdge,3200);
  finally TMonitor.Exit(FCacheLock); end;
  if CachedPage(Index,Page) and PreparedFor(Page,RenderEdge,TargetWidth) then Exit;
  Page:=DecodePage(Index,RenderEdge,TargetWidth);
  TMonitor.Enter(FCacheLock);
  try
    Protected:=FVisiblePage; if FVisibleCount>0 then Protected:=FVisibleFirst;
    // A very large neighbour must not evict the page currently being read.
    if Prefetch and (Protected<>Index) and FPageCache.TryGetValue(Protected,Visible) and
      (Int64(Length(Visible.Pixels))+Length(Page.Pixels)>Budget) then Exit;
    if FPageCache.TryGetValue(Index,Old) then
    begin Dec(FCacheBytes,Length(Old.Pixels)); FPageCache.Remove(Index); end;
    if not Prefetch then Protected:=Index;
    while (FPageCache.Count>=PageLimit) or (FCacheBytes+Length(Page.Pixels)>Budget) do
    begin
      Oldest:=-1; Stamp:=High(Int64);
      for Pair in FPageCache do
        if (Pair.Key<>Protected) and
          ((FVisibleCount=0) or (Pair.Key<FVisibleFirst) or (Pair.Key>=FVisibleFirst+FVisibleCount)) and (Pair.Value.Used<Stamp) then
        begin Oldest:=Pair.Key; Stamp:=Pair.Value.Used; end;
      if Oldest<0 then Break;
      Old:=FPageCache[Oldest]; Dec(FCacheBytes,Length(Old.Pixels)); FPageCache.Remove(Oldest);
    end;
    Inc(FCacheClock); Page.Used:=FCacheClock;
    FPageCache.Add(Index,Page); Inc(FCacheBytes,Length(Page.Pixels));
  finally TMonitor.Exit(FCacheLock); end;
end;

procedure TReaderRaster.CacheComicSource(Index, Anchor: Integer; const Data: TBytes);
var Farthest, Distance: Integer;
begin
  if (Length(Data)=0) or (Length(Data)>ComicSourceBudget) or FComicSources.ContainsKey(Index) then Exit;
  while (FComicSources.Count>=ComicSourcePageLimit) or (FComicSourceBytes+Length(Data)>ComicSourceBudget) do
  begin
    Farthest:=-1;
    Distance:=Abs(Index-Anchor)-1;
    for var Page in FComicSources.Keys do
      if Abs(Page-Anchor)>Distance then
      begin
        Farthest:=Page;
        Distance:=Abs(Page-Anchor);
      end;
    if Farthest<0 then Exit;
    Dec(FComicSourceBytes,Length(FComicSources[Farthest]));
    FComicSources.Remove(Farthest);
  end;
  FComicSources.Add(Index,Data);
  Inc(FComicSourceBytes,Length(Data));
end;

procedure TReaderRaster.PrepareComicSources(Index, Direction: Integer);
const Neighbours: array[0..7] of Integer = (0,1,2,-1,3,4,-2,5);
var Pages, Entries: TArray<Integer>; Images: TArray<TBytes>; Page: Integer;
begin
  for var Offset in Neighbours do
  begin
    Page:=Index+Offset*Direction;
    if (Page<0) or (Page>=FPageCount) or FComicSources.ContainsKey(Page) then Continue;
    Pages:=Pages+[Page];
    Entries:=Entries+[FArchiveEntries[Page]];
  end;
  try
    if not FArchive.TryReadExternalEntries(Entries,Images) then Exit;
  except
    // A bad neighbour must not prevent the requested page from opening by itself.
    on E: EMHLExternalToolError do Exit;
  end;
  for var I:=0 to High(Images) do CacheComicSource(Pages[I],Index,Images[I]);
end;

function TReaderRaster.OpenComicPage(Index: Integer): TStream;
var Entry, EntrySize, Direction: Integer; Image: TBytes; Stream: TComicPageStream;
  CacheSource: Boolean;
begin
  // Use the enumerated entry index after natural page sorting. Names may contain brackets.
  Entry:=FArchiveEntries[Index];
  EntrySize:=FArchive.FileSizes[Entry];
  if EntrySize=0 then raise EReadError.Create('Страница комикса пуста.');
  if (EntrySize<0) or (EntrySize>ComicPageLimit) then raise EReadError.Create('Изображение комикса превышает 32 МБ.');
  CacheSource:=Assigned(FComicSources) and (EntrySize<=ComicSourceBudget) and FArchive.EntryUsesExternalDecoder(Entry);
  if CacheSource then
  begin
    if FComicSources.TryGetValue(Index,Image) then Exit(TBytesStream.Create(Image));
    TMonitor.Enter(FCacheLock);
    try
      Direction:=0;
      if (FVisibleCount>0) and ((Index<FVisibleFirst) or (Index>=FVisibleFirst+FVisibleCount)) then
        Direction:=FComicDirection;
    finally TMonitor.Exit(FCacheLock); end;
    // Display and jumps take priority. Nearby prefetch fills one bounded batch.
    if Direction<>0 then PrepareComicSources(Index,Direction);
    if FComicSources.TryGetValue(Index,Image) then Exit(TBytesStream.Create(Image));
  end;
  Stream:=TComicPageStream.Create;
  try
    FArchive.ExtractToStream(Entry,Stream);
    if CacheSource and (Stream.Size>0) and (Stream.Size<=ComicSourceBudget) then
    begin
      SetLength(Image,Integer(Stream.Size));
      Move(Stream.Memory^,Image[0],Length(Image));
      CacheComicSource(Index,Index,Image);
    end;
  except
    Stream.Free;
    raise;
  end;
  Result:=Stream;
end;

function TReaderRaster.DecodePage(Index, RenderEdge, TargetWidth: Integer): TReaderRasterPage;
var Stream, Converted, PageStream: TStream; Adapter: IStream;
  Factory: IWICImagingFactory; Decoder: IWICBitmapDecoder;
  Frame: IWICBitmapFrameDecode; Converter: IWICFormatConverter;
  Scaler: IWICBitmapScaler; Source: IWICBitmapSource;
  W,H: Cardinal; Scale: Double; PageFile: string; OriginalPixels: TBytes;
  I,A,NativeWidth,NativeHeight: Integer;
begin
  Result:=Default(TReaderRasterPage);
  Result.RenderEdge:=RenderEdge; Result.TargetWidth:=TargetWidth;
  if (Index<0) or (Index>=FPageCount) then raise ERangeError.Create('Номер страницы вне диапазона.');
  if (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
  if Assigned(FNativeDjvu) then
  begin
    FNativeDjvu.RenderPage(Index,OriginalPixels,NativeWidth,NativeHeight,RenderEdge);
    Result.RenderEdge:=RenderEdge;
    Result.Width:=NativeWidth; Result.Height:=NativeHeight;
    Result.Pixels:=OriginalPixels; Exit;
  end;
  Stream:=nil; Converted:=nil; PageStream:=nil;
  try
    OleCheck(CoCreateInstance(CLSID_WICImagingFactory,nil,CLSCTX_INPROC_SERVER,IWICImagingFactory,Factory));
    if FTiff or FDjvu then
    begin
      PageFile:=FFileName;
      if FDjvu then
      begin PageFile:=PrepareDjvuPage(FFileName,Index); PageStream:=OpenCachedBookFile(PageFile); end;
      OleCheck(Factory.CreateDecoderFromFilename(PWideChar(PageFile),GUID_NULL,GENERIC_READ,WICDecodeMetadataCacheOnDemand,Decoder));
      if FDjvu then OleCheck(Decoder.GetFrame(0,Frame)) else OleCheck(Decoder.GetFrame(Index,Frame));
    end
    else
    begin
      if Assigned(FArchive) then Stream:=OpenComicPage(Index)
      else if Length(FFolderPages)>0 then
        Stream:=TFileStream.Create(FFolderPages[Index],fmOpenRead or fmShareDenyNone)
      else Stream:=TFileStream.Create(FFileName,fmOpenRead or fmShareDenyNone);
      Stream.Position:=0; Converted:=ConvertWebPStreamToPNG(Stream);
      if Assigned(Converted) then Adapter:=TStreamAdapter.Create(Converted,soReference)
      else begin Stream.Position:=0; Adapter:=TStreamAdapter.Create(Stream,soReference); end;
      OleCheck(Factory.CreateDecoderFromStream(Adapter,GUID_NULL,WICDecodeMetadataCacheOnDemand,Decoder));
      OleCheck(Decoder.GetFrame(0,Frame));
    end;
    OleCheck(Frame.GetSize(W,H));
    if (W=0) or (H=0) or (W>100000) or (H>100000) then raise Exception.Create('Некорректный размер изображения страницы.');
    Result.SourceWidth:=W; Result.SourceHeight:=H;
    Source:=Frame;
    if TargetWidth<0 then
      Scale:=Min(1.0,Sqrt(23000000.0/(Double(W)*H)))
    else if TargetWidth>0 then
      // Keep two prepared pages within the raster cache even for tall images.
      Scale:=Min(TargetWidth/Double(W),Sqrt(11500000.0/(Double(W)*H)))
    else
      Scale:=Min(RenderEdge/Double(Max(W,H)),Sqrt(16000000.0/(Double(W)*H)));
    if Scale<1 then
    begin
      W:=Max(1,Trunc(W*Scale)); H:=Max(1,Trunc(H*Scale));
      OleCheck(Factory.CreateBitmapScaler(Scaler));
      OleCheck(Scaler.Initialize(Frame,W,H,WICBitmapInterpolationModeFant)); Source:=Scaler;
    end;
    OleCheck(Factory.CreateFormatConverter(Converter));
    OleCheck(Converter.Initialize(Source,GUID_WICPixelFormat32bppBGRA,WICBitmapDitherTypeNone,nil,0,WICBitmapPaletteTypeCustom));
    SetLength(OriginalPixels,W*H*4);
    OleCheck(Converter.CopyPixels(nil,W*4,Length(OriginalPixels),@OriginalPixels[0]));
    // Flatten transparency on paper without using a VCL canvas in a worker.
    I:=0;
    while I<Length(OriginalPixels) do
    begin
      A:=OriginalPixels[I+3];
      if A<>255 then
      begin
        OriginalPixels[I]:=(Integer(OriginalPixels[I])*A+255*(255-A)) div 255;
        OriginalPixels[I+1]:=(Integer(OriginalPixels[I+1])*A+255*(255-A)) div 255;
        OriginalPixels[I+2]:=(Integer(OriginalPixels[I+2])*A+255*(255-A)) div 255;
      end;
      OriginalPixels[I+3]:=255; Inc(I,4);
    end;
    if (GetCurrentThreadID<>MainThreadID) and TThread.CheckTerminated then Abort;
    // Only a finished pixel buffer crosses the thread boundary, never a GDI handle.
    Result.Width:=W; Result.Height:=H; Result.Pixels:=OriginalPixels;
  finally
    Converter:=nil; Source:=nil; Scaler:=nil; Frame:=nil; Decoder:=nil; Adapter:=nil; Factory:=nil;
    Converted.Free; Stream.Free; PageStream.Free;
  end;
end;

function TReaderRaster.PageSize(Index: Integer): TPoint;
var Page: TReaderRasterPage;
begin
  if not CachedPage(Index,Page,True) then raise Exception.Create('Страница ещё подготавливается.');
  Result:=Point(Page.Width,Page.Height);
end;

function TReaderRaster.SourcePageSize(Index: Integer): TPoint;
var Page: TReaderRasterPage;
begin
  if not CachedPage(Index,Page,True) then raise Exception.Create('Страница ещё подготавливается.');
  Result:=Point(Page.SourceWidth,Page.SourceHeight);
end;

function TReaderRaster.PreparedPagePixels(Index: Integer; out Width, Height: Integer): TBytes;
var Page: TReaderRasterPage;
begin
  if not CachedPage(Index,Page) then raise Exception.Create('Страница ещё подготавливается.');
  Width:=Page.Width; Height:=Page.Height;
  // Finished immutable BGRA storage can cross a worker boundary. A TBitmap
  // canvas/DC created in a worker must not be retained by the UI after it exits.
  Result:=Page.Pixels;
end;

function TReaderRaster.FitsContinuousWidth: Boolean;
begin Result:=not FDjvu and not FTiff; end;

procedure TReaderRaster.DrawVisiblePage(Index: Integer; Canvas: TCanvas; const Bounds, Clip: TRect);
var Visible: TRect; Page: TReaderRasterPage; Info: TBitmapInfo;
  FirstRow, LastRow, Top, Bottom: Integer;
begin
  if not IntersectRect(Visible,Bounds,Clip) or not CachedPage(Index,Page) then Exit;
  // Map the viewport to source rows before calling GDI. The full page may
  // be much taller than any bitmap we could allocate at the display scale.
  FirstRow:=Integer(Int64(Visible.Top-Bounds.Top)*Page.Height div Bounds.Height);
  LastRow:=Integer((Int64(Visible.Bottom-Bounds.Top)*Page.Height+Bounds.Height-1) div Bounds.Height);
  Top:=Bounds.Top+MulDiv(FirstRow,Bounds.Height,Page.Height);
  Bottom:=Bounds.Top+MulDiv(LastRow,Bounds.Height,Page.Height);
  FillChar(Info,SizeOf(Info),0);
  Info.bmiHeader.biSize:=SizeOf(TBitmapInfoHeader);
  Info.bmiHeader.biWidth:=Page.Width; Info.bmiHeader.biHeight:=FirstRow-LastRow;
  Info.bmiHeader.biPlanes:=1; Info.bmiHeader.biBitCount:=32;
  SetStretchBltMode(Canvas.Handle,HALFTONE);
  SetBrushOrgEx(Canvas.Handle,0,0,nil);
  StretchDIBits(Canvas.Handle,Bounds.Left,Top,Bounds.Width,Bottom-Top,0,0,
    Page.Width,LastRow-FirstRow,@Page.Pixels[FirstRow*Page.Width*4],Info,DIB_RGB_COLORS,SRCCOPY);
end;

function TReaderRaster.Render(Index, Width, Height: Integer; Night: Boolean): TBitmap;
var Info: TBitmapInfo; Page: TReaderRasterPage;
begin
  if not CachedPage(Index,Page,True) then raise Exception.Create('Страница ещё подготавливается.');
  if (Width<=0) or (Height<=0) or (Int64(Width)*Height>25000000) then raise ERangeError.Create('Слишком большой масштаб страницы.');
  Result:=TBitmap.Create;
  try
    Result.PixelFormat:=pf32bit; Result.SetSize(Width,Height);
    SetStretchBltMode(Result.Canvas.Handle,HALFTONE); SetBrushOrgEx(Result.Canvas.Handle,0,0,nil);
    FillChar(Info,SizeOf(Info),0); Info.bmiHeader.biSize:=SizeOf(TBitmapInfoHeader);
    Info.bmiHeader.biWidth:=Page.Width; Info.bmiHeader.biHeight:=-Page.Height;
    Info.bmiHeader.biPlanes:=1; Info.bmiHeader.biBitCount:=32;
    if StretchDIBits(Result.Canvas.Handle,0,0,Width,Height,0,0,Page.Width,Page.Height,
      @Page.Pixels[0],Info,DIB_RGB_COLORS,SRCCOPY)<=0 then
      raise Exception.Create('Не удалось отрисовать страницу.');
    // Comics retain their original colours even in a dark interface theme.
  except Result.Free; raise; end;
end;

procedure TReaderRaster.PrintPage(Index: Integer; Device: HDC; const Area: TRect);
var Page: TReaderRasterPage; Bounds: TRect;
begin
  Page:=DecodePage(Index,EnsureRange(Max(Area.Width,Area.Height),200,4000),0);
  Bounds:=PrintedPageBounds(Point(Page.Width,Page.Height),Device,Area);
  DrawPrintedPixels(Device,Bounds,Page.Width,Page.Height,Page.Pixels);
end;

function TReaderRaster.Chapters: TArray<TPDFChapter>;
begin
  Result := Copy(FOutline);
end;

function TReaderRaster.DisplayName: string;
begin if FDjvu then Result:='DjVu' else if FTiff then Result:='TIFF' else if Assigned(FArchive) or (Length(FFolderPages)>0) then Result:='Комикс' else Result:='Изображение'; end;
function TReaderRaster.HasTextSearch: Boolean;
begin Result:=False; end;
function TReaderRaster.FindOnPage(Page: Integer; const Query: string; Start: Integer;
  out Match: TPDFMatch; MatchCase, WholeWord, Backward: Boolean): Boolean;
begin Match:=Default(TPDFMatch); Result:=False; end;
function TReaderRaster.FindAllOnPage(Page: Integer; const Query: string; MatchCase, WholeWord: Boolean): TArray<TPDFMatch>;
begin Result:=nil; end;

end.
