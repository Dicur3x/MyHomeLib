(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Nick Rymanov     nrymanov@gmail.com
  * Created             19.02.2010
  * Description         набор функций для получения информации из файлов в формате fb2
  *
  * $Id: unit_FB2Utils.pas 1064 2011-09-02 11:33:04Z eg_ $
  *
  * History
  * NickR 19.02.2010    создан
  *       07.05.2010    Формат обложки определяется более точно (не на основании расширения).
  *
  ****************************************************************************** *)

unit unit_FB2Utils;

interface

uses
  Classes, System.SysUtils, System.Types,
  Graphics,
  fictionbook_21;

type
  TFB2ImageVisitor = reference to procedure(const Name: string; Stream: TStream);
  TFB2PublisherSeriesItem = record
    Title: string;
    Number: Integer;
  end;
  TFB2PublisherSeries = TArray<TFB2PublisherSeriesItem>;

function LoadFB2Description(Stream: TStream; IncludeCover: Boolean = True): IXMLFictionBook;
procedure VisitFB2Images(Stream: TStream; const Visitor: TFB2ImageVisitor;
  const Canceled: TFunc<Boolean> = nil);

function GetBookCoverStream(book: IXMLFictionBook): TStream;
function GetBookCover(book: IXMLFictionBook; const TempRoot: string = '';
  const Canceled: TFunc<Boolean> = nil): TGraphic;
function CreateGraphicFromStream(const ImageStream: TStream; const MaxDecodedBytes: Int64 = 256*1024*1024): TGraphic;
function CreatePackageCoverGraphic(const Data: TBytes; MaxDecodedBytes: Int64): TGraphic;
procedure DrawSmoothBookImage(Canvas: TCanvas; const Bounds: TRect; Image: TGraphic);
function GetBookAnnotation(book: IXMLFictionBook): string;
function GetBookPublisherSeries(book: IXMLFictionBook): string;
function GetBookPublisherSeriesData(book: IXMLFictionBook): TFB2PublisherSeries;
function GetBookInfo(book: IXMLFictionBook): string;
function FormatName(const LastName: string; const FirstName: string; const MiddleName: string; const nickName: string = ''; onlyInitials: Boolean = False): string;


const
  dlmtr = ': ';

resourcestring
rstrFileInfo = 'Информация о файле';
   rstrFolder = 'Папка';
   rstrFile = 'Файл';
   rstrSize = 'Размер';
   rstrAdded = 'Добавленный';
   rstrGeneralInfo = 'Общая информация';
   rstrSrclInfo = 'Информация об источнике';
   rstrTitle = 'Название';
   rstrAuthors = 'Автор(ы)';
   rstrSingleSeries = 'Серия';
   rstrGenre = 'Жанр';
   rstrKeywords = 'Ключевые слова';
   rstrDate = 'Дата';
   rstrBookLanguage = 'Язык книги';
   rstrSourceLanguage = 'Язык оригинала';
   rstrTranslators = 'Переводчик(и)';
   rstrPublisherInfo = 'Издательская информация';
   rstrPublisher = 'Издательство';
   rstrCity = 'Город';
   rstrYear = 'Год';
   rstrISBN = 'ISBN';
   rstrOCRInfo = 'Информация о документе (OCR)';
   rstrProgram = 'Программа';
   rstrID = 'ID';
   rstrVersion = 'Версия';
   rstrSource = 'Источник';
   rstrSourceAuthor = 'Автор источника';
   rstrHistory = 'История';

implementation

uses
  Windows,
  ActiveX,
  Winapi.Wincodec,
  System.Win.ComObj,
  UrlMon,
  unit_MHLHelpers,
  GIFImg,
  jpeg,
  pngimage,
  unit_WebPCompat, unit_ImageBounds, unit_FB2MetadataRecovery, unit_MHLExternalTools, System.RegularExpressions,
  System.NetEncoding, System.Math, System.IOUtils, System.ZLib, Xml.XMLDoc, Xml.XMLIntf,
  unit_FB2Encoding, unit_SvgBookCover;

procedure DrawSmoothBookImage(Canvas: TCanvas; const Bounds: TRect; Image: TGraphic);
var Bitmap, Decoded: Graphics.TBitmap; DC: HDC; Saved: Integer;
begin
  if not Assigned(Image) or Image.Empty or Bounds.IsEmpty then Exit;
  if (Bounds.Width=Image.Width) and (Bounds.Height=Image.Height) then
  begin
    Canvas.Lock;
    try Canvas.Draw(Bounds.Left,Bounds.Top,Image);
    finally Canvas.Unlock; end;
    Exit;
  end;
  Bitmap:=nil;
  Decoded:=nil;
  Canvas.Lock;
  try
    if Image is Graphics.TBitmap then Bitmap:=Graphics.TBitmap(Image)
    else if (Image is TJPEGImage) or ((Image is TPngImage) and not Image.Transparent and
      (Bounds.Width<Image.Width) and (Bounds.Height<Image.Height)) then
    begin
      Decoded:=Graphics.TBitmap.Create;
      Decoded.Assign(Image);
      Bitmap:=Decoded;
    end;
    // The VCL can free unlocked memory DCs while a worker is decoding.
    // Keep both DCs valid through the blit and restoration of the DC state.
    if Assigned(Bitmap) and not Bitmap.Transparent and (Bitmap.AlphaFormat=afIgnored) then
    begin
      Bitmap.Canvas.Lock;
      try
        DC:=Canvas.Handle;
        Saved:=SaveDC(DC);
        if Saved<>0 then
        try
          SetStretchBltMode(DC,HALFTONE);
          SetBrushOrgEx(DC,0,0,nil);
          if StretchBlt(DC,Bounds.Left,Bounds.Top,Bounds.Width,Bounds.Height,
            Bitmap.Canvas.Handle,0,0,Bitmap.Width,Bitmap.Height,SRCCOPY) then Exit;
        finally RestoreDC(DC,Saved); end;
      finally Bitmap.Canvas.Unlock; end;
    end;
    Canvas.StretchDraw(Bounds,Image);
  finally
    Canvas.Unlock;
    Decoded.Free;
  end;
end;

type
  TFB2ImageWithTypeVisitor = reference to procedure(const Name, MediaType: string; Stream: TStream);

procedure VisitFB2ImagesWithType(Stream: TStream; const Visitor: TFB2ImageWithTypeVisitor;
  const Canceled: TFunc<Boolean>); forward;

function LoadFB2Description(Stream: TStream; IncludeCover: Boolean): IXMLFictionBook;
var Recorded: TRecordedMetadataStream; Buffer: array[0..8191] of Byte;
  XML, Details, CoverID: string; Canceled: Boolean; Minimal: TStringStream;
  Book: IXMLFictionBook;
begin
  Result := nil;
  if not Assigned(Stream) then Exit;
  Stream.Position := 0;
  Recorded := TRecordedMetadataStream.Create(Stream,16*1024*1024);
  try
    Recorded.Read(Buffer,SizeOf(Buffer));
    if not RecoverMetadataPrefix(Recorded,16*1024*1024,64,nil,XML,Details,Canceled,True) then
      raise Exception.Create('Не удалось прочитать описание книги.');
  finally Recorded.Free; end;
  Minimal := TStringStream.Create(XML,TEncoding.UTF8);
  try Book := LoadFictionBook(Minimal); finally Minimal.Free; end;
  if IncludeCover and (Book.Description.Titleinfo.Coverpage.Count > 0) then
  begin
    CoverID := Book.Description.Titleinfo.Coverpage[0].xlinkHref;
    if CoverID.StartsWith('#') then
    begin
      Delete(CoverID,1,1);
      VisitFB2ImagesWithType(Stream,
        procedure(const Name, MediaType: string; Image: TStream)
        var Bytes: TBytes; Binary: IXMLBinary;
        begin
          if Name <> CoverID then Exit;
          if Book.Binary.Count > 0 then Exit;
          SetLength(Bytes,Image.Size); Image.Position := 0;
          if Length(Bytes)>0 then Image.ReadBuffer(Bytes[0],Length(Bytes));
          Binary := Book.Binary.Add; Binary.Id := Name;
          if MediaType <> '' then Binary.Contenttype := MediaType;
          Binary.Text := TNetEncoding.Base64.EncodeBytesToString(Bytes);
        end, nil);
    end;
  end;
  Result := Book;
end;

procedure VisitFB2Images(Stream: TStream; const Visitor: TFB2ImageVisitor;
  const Canceled: TFunc<Boolean>);
begin
  if not Assigned(Visitor) then Exit;
  VisitFB2ImagesWithType(Stream,
    procedure(const Name, MediaType: string; Image: TStream)
    begin Visitor(Name, Image); end, Canceled);
end;

procedure VisitFB2ImagesWithType(Stream: TStream; const Visitor: TFB2ImageWithTypeVisitor;
  const Canceled: TFunc<Boolean>);
var Bytes, ImageBytes: TBytes; Text, Prefix, Fragment, Name, MediaType: string;
  Doc: IXMLDocument; Binary: IXMLNode;
  At, TagEnd, NameEnd, CloseAt, CloseEnd, ColonAt, Pictures: Integer; TagName, LocalTag: string;
  Image: TBytesStream; I, Count: Integer; Encoding: TEncoding; OwnEncoding: Boolean; Header: TMatch;
begin
  if not Assigned(Stream) or not Assigned(Visitor) then Exit;
  if Stream.Size > 128*1024*1024 then raise Exception.Create('Книга слишком велика для галереи.');
  Stream.Position := 0; SetLength(Bytes,Stream.Size); I := 0;
  while I < Length(Bytes) do
  begin
    if Assigned(Canceled) and Canceled() then Exit;
    Count := Stream.Read(Bytes[I],Min(65536,Length(Bytes)-I));
    if Count=0 then raise EReadError.Create('Файл книги прочитан не полностью.');
    Inc(I,Count);
  end;
  // Image tags/base64 are ASCII in UTF-8 and all common single-byte FB2
  // encodings. Do not decode or parse the body, where broken Unicode may occur.
  if (Length(Bytes)>=2) and (Bytes[0]=$FF) and (Bytes[1]=$FE) then
    Text := TEncoding.Unicode.GetString(Bytes,2,Length(Bytes)-2)
  else if (Length(Bytes)>=2) and (Bytes[0]=$FE) and (Bytes[1]=$FF) then
    Text := TEncoding.BigEndianUnicode.GetString(Bytes,2,Length(Bytes)-2)
  else
  begin
    Encoding := TEncoding.UTF8; OwnEncoding := False; I := 0;
    if (Length(Bytes)>=3) and (Bytes[0]=$EF) and (Bytes[1]=$BB) and (Bytes[2]=$BF) then I := 3;
    if not RepairFB2UTF8Declaration(Bytes) then
    begin
      Header := TRegEx.Match(TEncoding.ASCII.GetString(Bytes,0,Min(1024,Length(Bytes))),
        '^<\?xml\s+[^?]*\bencoding\s*=\s*(["''])([^"'']+)\1');
      if Header.Success then
        try Encoding := TEncoding.GetEncoding(Header.Groups[2].Value); OwnEncoding := True; except end;
    end;
    try Text := Encoding.GetString(Bytes,I,Length(Bytes)-I);
    finally if OwnEncoding then Encoding.Free; end;
  end;
  Bytes := nil;
  // Walk markup boundaries with fast string searches. A regular expression
  // over every character of a large body made an empty gallery need seconds.
  At := 1; Pictures := 0;
  repeat
    At := Pos('<',Text,At); if At=0 then Break;
    if Copy(Text,At,4)='<!--' then
    begin
      CloseAt := Pos('-->',Text,At+4); if CloseAt=0 then Break;
      At := CloseAt+3; Continue;
    end;
    if Copy(Text,At,9)='<![CDATA[' then
    begin
      CloseAt := Pos(']]>',Text,At+9); if CloseAt=0 then Break;
      At := CloseAt+3; Continue;
    end;
    if Assigned(Canceled) and Canceled() then Exit;
    NameEnd := At+1;
    while (NameEnd<=Length(Text)) and not CharInSet(Text[NameEnd],[' ',#9,#10,#13,'>','/']) do Inc(NameEnd);
    TagName := Copy(Text,At+1,NameEnd-At-1); LocalTag := TagName;
    ColonAt := Pos(':',LocalTag); if ColonAt>0 then Delete(LocalTag,1,ColonAt);
    TagEnd := Pos('>',Text,NameEnd); if TagEnd=0 then Break;
    if (LocalTag<>'binary') or (Text[TagEnd-1]='/') then begin At:=TagEnd+1; Continue; end;
    CloseAt := Pos('</'+TagName,Text,TagEnd+1);
    if (CloseAt=0) or (Pos('<',Text,TagEnd+1)<>CloseAt) then begin At:=TagEnd+1; Continue; end;
    CloseEnd := CloseAt+Length(TagName)+2;
    while (CloseEnd<=Length(Text)) and CharInSet(Text[CloseEnd],[' ',#9,#10,#13]) do Inc(CloseEnd);
    if (CloseEnd>Length(Text)) or (Text[CloseEnd]<>'>') then begin At:=TagEnd+1; Continue; end;
    Inc(Pictures); if Pictures>256 then Break;
    if CloseAt-TagEnd <= 16*1024*1024*4 div 3+1024 then
    begin
      Prefix := '';
      if ColonAt>0 then Prefix := ' xmlns:'+Copy(TagName,1,ColonAt-1)+'="'+TargetNamespace+'"';
      Fragment := '<FictionBook xmlns="'+TargetNamespace+'"'+Prefix+'>'+Copy(Text,At,CloseEnd-At+1)+'</FictionBook>';
      try
        Doc := LoadXMLData(Fragment); Binary := Doc.DocumentElement.ChildNodes[0];
        if Binary.HasAttribute('id') then Name := Binary.AttributeNodes['id'].Text else Name := IntToStr(Pictures);
        MediaType := '';
        if Binary.HasAttribute('content-type') then MediaType := Binary.AttributeNodes['content-type'].Text;
        ImageBytes := TNetEncoding.Base64.DecodeStringToBytes(Binary.Text);
        Image := TBytesStream.Create(ImageBytes);
        try Visitor(Name,MediaType,Image); finally Image.Free; end;
      except
        // Isolate malformed blocks; all other original images remain available.
      end;
      Binary := nil; Doc := nil;
    end;
    At := CloseEnd+1;
  until At>Length(Text);
end;

function InternalGetBookCoverStream(book: IXMLFictionBook; out MediaType: string): TStream;
var
  coverID: string;
  i: Integer;
  outStr: AnsiString;
begin
  Result := nil;
  MediaType := '';

  if book.Description.Titleinfo.Coverpage.Count > 0 then
  begin
    coverID := book.Description.Titleinfo.Coverpage[0].xlinkHref;
    if Pos('#', coverID) = 1 then
    begin
      coverID := Copy(coverID, 2, MaxInt);

      for i := 0 to book.Binary.Count - 1 do
      begin
        if book.Binary[i].Id = coverID then
        begin
          MediaType := book.Binary[i].Contenttype;
          outStr := DecodeBase64(AnsiString(book.Binary[i].Text));

          Result := TMemoryStream.Create;
          try
            Result.Write(PAnsiChar(outStr)^, Length(outStr));
          except
            FreeAndNil(Result);
          end;
          Break;
        end;
      end;
    end;
  end;
end;

function IsSupportedImageFormat(StreamFormat: TStreamFormat): Boolean;
begin
  Result := StreamFormat in [sfBitmap, sfGif, sfJPEGImage, sfMetafile, sfPngImage, fsIcon];
end;

function InternalCreateGraphic(StreamFormat: TStreamFormat): TGraphic;
begin
  Assert(IsSupportedImageFormat(StreamFormat));

  case StreamFormat of
    sfBitmap: Result := Graphics.TBitmap.Create;
    sfGif: Result := TGIFImage.Create;
    sfJPEGImage: Result := TJPEGImage.Create;
    sfPngImage: Result := TPngImage.Create;
    sfMetafile: Result := Graphics.TMetafile.Create;
    fsIcon: Result := Graphics.TIcon.Create;
  else
    Assert(False);
    Result := nil;
  end;
end;

function GetBookCoverStream(book: IXMLFictionBook): TStream;
var
  StreamFormat: TStreamFormat;
  Converted: TStream;
  MediaType: string;
begin
  Result := InternalGetBookCoverStream(book, MediaType);
  if Assigned(Result) then
  begin
    try
      Converted := ConvertWebPStreamToPNG(Result);
      if Assigned(Converted) then
      begin
        Result.Free;
        Result := Converted;
      end;
    except
      FreeAndNil(Result);
      Exit;
    end;
    Result.Seek(0, soFromBeginning);
    StreamFormat := DetectStreamFormat(Result);
    if not IsSupportedImageFormat(StreamFormat) then
      FreeAndNil(Result);
  end;
end;

function ValidatePNGChunks(const Source: TStream; out Completed: TBytesStream): Boolean;
const
  Header: array[0..15] of Byte = ($89,$50,$4E,$47,$0D,$0A,$1A,$0A,0,0,0,13,$49,$48,$44,$52);
  Ending: array[0..11] of Byte = (0,0,0,0,$49,$45,$4E,$44,$AE,$42,$60,$82);
var Data: TBytes; Offset, ChunkEnd, NextOffset, WriteOffset, Left: Integer;
  ChunkSize, Kind: Cardinal; HasPixels: Boolean;
  function BigEndian(Index: Integer): Cardinal;
  begin
    Result := (Cardinal(Data[Index]) shl 24) or (Cardinal(Data[Index+1]) shl 16) or
      (Cardinal(Data[Index+2]) shl 8) or Data[Index+3];
  end;
begin
  Result := False;
  Completed := nil;
  if (Source.Size<33) or (Source.Size>16*1024*1024) then Exit;
  Source.Position := 0;
  SetLength(Data,Source.Size);
  Source.ReadBuffer(Data[0],Length(Data));
  if not CompareMem(@Data[0],@Header[0],SizeOf(Header)) then Exit;
  Offset := 8;
  WriteOffset := Offset;
  HasPixels := False;
  while (Length(Data)-Offset)>=12 do
  begin
    ChunkSize := BigEndian(Offset);
    if ChunkSize>Cardinal(Length(Data)-Offset-12) then Exit;
    ChunkEnd := Offset+8+Integer(ChunkSize);
    NextOffset := ChunkEnd+4;
    Kind := BigEndian(Offset+4);
    if crc32(0,@Data[Offset+4],ChunkSize+4)<>BigEndian(ChunkEnd) then
    begin
      // Only remove private ancillary chunks marked safe to copy.
      if not (Data[Offset+4] in [Ord('a')..Ord('z')]) or
         not (Data[Offset+5] in [Ord('a')..Ord('z')]) or
         not (Data[Offset+6] in [Ord('A')..Ord('Z')]) or
         not (Data[Offset+7] in [Ord('a')..Ord('z')]) then Exit;
    end
    else
    begin
      if WriteOffset<>Offset then Move(Data[Offset],Data[WriteOffset],NextOffset-Offset);
      Inc(WriteOffset,NextOffset-Offset);
      case Kind of
        $49444154: HasPixels := True; // IDAT
        $49454E44: // IEND
          begin
            if not HasPixels or (ChunkSize<>0) then Exit;
            if WriteOffset<>NextOffset then
            begin
              SetLength(Data,WriteOffset);
              Completed:=TBytesStream.Create(Data);
            end;
            Exit(True);
          end;
      end;
    end;
    Offset := NextOffset;
  end;
  Left := Length(Data)-Offset;
  if not HasPixels or (Left<8) or not CompareMem(@Data[Offset],@Ending[0],Left) then Exit;
  SetLength(Data,WriteOffset+SizeOf(Ending));
  Move(Ending[0],Data[WriteOffset],SizeOf(Ending));
  Completed := TBytesStream.Create(Data);
  Result := True;
end;

function ReadTiffGraphic(const ImageStream: TStream; MaxDecodedBytes: Int64): TGraphic;
var Image: TWICImage; Stream: IStream; Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder; Frame: IWICBitmapFrameDecode; Info: IWICComponentInfo;
    PixelInfo: IWICPixelFormatInfo; Format: TGUID; W, H, Bits: Cardinal; BytesPerPixel: UInt64;
begin
  Result:=nil;
  if MaxDecodedBytes<=0 then Exit;
  try
    Image:=TWICImage.Create;
    try
      Factory:=TWICImage.ImagingFactory;
      Stream:=TStreamAdapter.Create(ImageStream,soReference);
      OleCheck(Factory.CreateDecoderFromStream(Stream,GUID_NULL,WICDecodeMetadataCacheOnDemand,Decoder));
      OleCheck(Decoder.GetFrame(0,Frame));
      OleCheck(Frame.GetSize(W,H));
      OleCheck(Frame.GetPixelFormat(Format));
      OleCheck(Factory.CreateComponentInfo(Format,Info));
      if not Supports(Info,IWICPixelFormatInfo,PixelInfo) then Exit;
      OleCheck(PixelInfo.GetBitsPerPixel(Bits));
      BytesPerPixel:=(UInt64(Bits)+7) div 8;
      if BytesPerPixel<4 then BytesPerPixel:=4;
      if (W=0) or (H=0) or (UInt64(W)*H>UInt64(MaxDecodedBytes) div BytesPerPixel) then Exit;
      // Embedded TIFFs are displayed as one picture using their first frame.
      ImageStream.Position:=0;
      Image.LoadFromStream(ImageStream);
      Result:=Image;
      Image:=nil;
    finally Image.Free; end;
  except
    on E: EOleSysError do Exit;
    on E: EInvalidGraphic do Exit;
    on E: EInvalidGraphicOperation do Exit;
  end;
end;

function CreateGraphicFromStream(const ImageStream: TStream; const MaxDecodedBytes: Int64): TGraphic;
var
  SavedPosition: Int64;
  StreamFormat: TStreamFormat;
  Converted, GraphicStream: TStream;
  Completed: TBytesStream;
  FirstGifFrameOnly, UseWindowsDecoder: Boolean;
begin
  Result := nil;
  if not Assigned(ImageStream) then Exit;
  SavedPosition:=ImageStream.Position;
  FirstGifFrameOnly:=False;
  if not ImageFitsMemory(ImageStream,MaxDecodedBytes) then
  begin
    // A metafile retains its bounded vector command stream, not a pixel grid.
    if ImageStream.Size>16*1024*1024 then Exit;
    try
      ImageStream.Position:=0;
      StreamFormat:=DetectStreamFormat(ImageStream);
      if StreamFormat=sfTiff then
      begin
        ImageStream.Position:=0;
        Exit(ReadTiffGraphic(ImageStream,MaxDecodedBytes));
      end;
    finally ImageStream.Position:=SavedPosition; end;
    if StreamFormat=sfGif then
    begin
      // WIC decodes one frame. Bound that frame and its canvas independently
      // of the memory the animation would need in the normal GIF decoder.
      if not ImageFitsMemory(ImageStream,MaxDecodedBytes,True) then Exit;
      FirstGifFrameOnly:=True;
    end
    else if StreamFormat<>sfMetafile then Exit;
  end;
  Converted := nil;
  Completed := nil;
  try
    try
      Converted := ConvertWebPStreamToPNG(ImageStream);
    except
      on E: EMHLComponentRequired do raise;
      on E: Exception do Exit;
    end;
    if Assigned(Converted) then
      GraphicStream := Converted
    else
      GraphicStream := ImageStream;
    GraphicStream.Position := 0;
    StreamFormat := DetectStreamFormat(GraphicStream);
    if not IsSupportedImageFormat(StreamFormat) then
      Exit;

    if not FirstGifFrameOnly then Result := InternalCreateGraphic(StreamFormat);
    if Assigned(Result) then
    try
      GraphicStream.Position := 0;
      Result.LoadFromStream(GraphicStream);
    except
      FreeAndNil(Result);
    end;
    UseWindowsDecoder := StreamFormat=sfGif;
    if (Result=nil) and (StreamFormat=sfPngImage) then
    begin
      // Retry with intact image chunks and a verified or reconstructed IEND.
      UseWindowsDecoder := ValidatePNGChunks(GraphicStream, Completed);
      if Assigned(Completed) then
      begin
        GraphicStream := Completed;
        Result:=InternalCreateGraphic(sfPngImage);
        try Result.LoadFromStream(GraphicStream); except FreeAndNil(Result); end;
      end;
    end;
    if (Result=nil) and UseWindowsDecoder then
    begin
      // Windows can decode some fully validated PNGs and legacy GIFs rejected by VCL.
      Result:=TWICImage.Create;
      try
        GraphicStream.Position:=0;
        Result.LoadFromStream(GraphicStream);
      except
        FreeAndNil(Result);
      end;
    end;
  finally
    Completed.Free;
    Converted.Free;
    ImageStream.Position := SavedPosition;
  end;
end;

function CreatePackageCoverGraphic(const Data: TBytes; MaxDecodedBytes: Int64): TGraphic;
var Header: TMetaHeader; Offset, DataSize: Integer; Words: Cardinal; Opcode: Word;
    Pict: TMetaFilePict; Handle: HENHMETAFILE; Info: TEnhMetaHeader;
    Meta: Graphics.TMetafile; Stream: TBytesStream; Thumbnail: Graphics.TBitmap;
begin
  // Office can embed a standard WMF. VCL's WMF stream loader expects an
  // additional placeable header. All other images use the usual decoder.
  if Length(Data)>=SizeOf(Header) then Move(Data[0],Header,SizeOf(Header));
  if (Length(Data)<SizeOf(Header)) or not (Header.mtType in [1,2]) or
    (Header.mtHeaderSize<>9) or ((Header.mtVersion<>$100) and (Header.mtVersion<>$300)) then
  begin
    Stream:=TBytesStream.Create(Data);
    try Result:=CreateGraphicFromStream(Stream,MaxDecodedBytes); finally Stream.Free; end;
    Exit;
  end;
  Result:=nil;
  if (Length(Data)>16*1024*1024) or (Header.mtSize<12) or
    (Header.mtSize>Cardinal(Length(Data) div 2)) or (Header.mtMaxRecord<3) or
    (Header.mtMaxRecord>Header.mtSize-9) then Exit;
  DataSize:=Integer(Header.mtSize)*2;
  Offset:=SizeOf(Header);
  repeat
    if Offset>DataSize-6 then Exit;
    Move(Data[Offset],Words,4);
    Move(Data[Offset+4],Opcode,2);
    if (Words<3) or (Words>Header.mtMaxRecord) or (Words>Cardinal((DataSize-Offset) div 2)) then Exit;
    // A thumbnail may carry an embedded enhanced metafile in a comment.
    // Device commands have no place in a catalogue preview.
    if Opcode=META_ESCAPE then
      if (Words<5) or (PWord(@Data[Offset+6])^<>MFCOMMENT) then Exit;
    Inc(Offset,Integer(Words)*2);
  until Opcode=0; // META_EOF
  if (Words<>3) or (Offset<>DataSize) then Exit;

  Pict:=Default(TMetaFilePict);
  Pict.mm:=MM_ANISOTROPIC;
  Handle:=SetWinMetaFileBits(DataSize,@Data[0],0,Pict);
  if Handle=0 then Exit;
  Meta:=nil;
  try
    if GetEnhMetaFileHeader(Handle,SizeOf(Info),@Info)=0 then Exit;
    var WidthMM:=Int64(Info.rclFrame.Right)-Info.rclFrame.Left;
    var HeightMM:=Int64(Info.rclFrame.Bottom)-Info.rclFrame.Top;
    if (WidthMM<=0) or (HeightMM<=0) or (WidthMM>MaxInt) or (HeightMM>MaxInt) then Exit;
    Meta:=Graphics.TMetafile.Create;
    Meta.Handle:=Handle;
    Handle:=0; // Meta owns it now.
    Meta.Inch:=96; // Display physical page dimensions at screen DPI.
    var W:=Meta.Width;
    var H:=Meta.Height;
    if (W<=0) or (H<=0) or (Int64(W)*H>MaxDecodedBytes div 4) then Exit;
    // Word can omit the paper from a WMF thumbnail. Paint the drawing on a
    // white page so that its black text remains readable in the dark theme.
    Thumbnail:=Graphics.TBitmap.Create;
    try
      Thumbnail.PixelFormat:=pf24bit;
      Thumbnail.SetSize(W,H);
      Thumbnail.Canvas.Brush.Color:=clWhite;
      Thumbnail.Canvas.FillRect(Rect(0,0,W,H));
      Thumbnail.Canvas.StretchDraw(Rect(0,0,W,H),Meta);
      Result:=Thumbnail;
      Thumbnail:=nil;
    finally
      Thumbnail.Free;
    end;
  finally
    Meta.Free;
    if Handle<>0 then DeleteEnhMetaFile(Handle);
  end;
end;

function GetBookCover(book: IXMLFictionBook; const TempRoot: string;
  const Canceled: TFunc<Boolean>): TGraphic;
var
  coverStream: TStream;
  MediaType, WorkRoot: string;
  Drawing, Preview: TBytes;
begin
  Result := nil;
  coverStream := InternalGetBookCoverStream(book, MediaType);
  if Assigned(coverStream) then
  try
    if SameText(MediaType, 'image/svg+xml') then
    begin
      if (coverStream.Size <= 0) or (coverStream.Size > 24*1024*1024) then
        raise EReadError.Create('Векторная обложка превышает допустимый размер.');
      WorkRoot := TempRoot;
      if WorkRoot = '' then WorkRoot := TPath.GetTempPath;
      SetLength(Drawing, Integer(coverStream.Size));
      coverStream.Position := 0;
      coverStream.ReadBuffer(Drawing[0], Length(Drawing));
      Preview := RenderSvgBookCover(Drawing, FindExternalTool('resvg.exe','kfx-export'), WorkRoot, Canceled);
      Result := CreatePackageCoverGraphic(Preview, 64*1024*1024);
    end
    else Result := CreateGraphicFromStream(coverStream);
  finally
    coverStream.Free;
  end;
end;

function GetBookAnnotation(book: IXMLFictionBook): string;
var
  Lines, Line: TStringBuilder;
  Namespace: string;

  procedure FinishLine;
  begin
    if Line.Length=0 then Exit;
    var Text:=Line.ToString.Trim;
    if Text<>'' then Lines.AppendLine(Text);
    Line.Clear;
  end;

  // FB2 allows citations, poems and subtitles alongside direct paragraphs.
  // Read text once in document order, retaining the spaces around inline tags.
  procedure Visit(const Node: IXMLNode; Depth: Integer);
  begin
    if Node.NodeType in [ntText,ntCData] then
    begin
      Line.Append(Node.Text);
      Exit;
    end;
    if (Node.NodeType<>ntElement) or (Depth>128) then Exit;
    if (Node.NamespaceURI<>'') and (Node.NamespaceURI<>Namespace) then Exit;
    var Name:=Node.LocalName;
    if Name='empty-line' then
    begin
      FinishLine;
      Lines.AppendLine;
      Exit;
    end;
    var Block:=(Name='p') or (Name='subtitle') or (Name='v') or (Name='text-author');
    if Block then FinishLine;
    for var I:=0 to Node.ChildNodes.Count-1 do Visit(Node.ChildNodes[I],Depth+1);
    if Block then FinishLine;
  end;

begin
  var Annotation:=book.Description.Titleinfo.Annotation;
  if not Assigned(Annotation) then Exit('');
  Namespace:=Annotation.NamespaceURI;
  Lines:=TStringBuilder.Create;
  Line:=TStringBuilder.Create;
  try
    Visit(Annotation,0);
    FinishLine;
    Result:=Lines.ToString;
  finally
    Line.Free;
    Lines.Free;
  end;
end;

function GetBookPublisherSeriesData(book: IXMLFictionBook): TFB2PublisherSeries;
var
  Sequences: IXMLSequenceTypeList;
  I: Integer;

  procedure AppendSequence(const Sequence: IXMLSequenceType);
  var
    Title: string;
    Number, ChildIndex, ItemIndex: Integer;
  begin
    Title := Trim(Sequence.Name);
    if Title <> '' then
    begin
      // Read the optional attribute as text: broken catalogue numbers must
      // not raise a variant conversion error or hide the rest of the panel.
      Number := 0;
      if Sequence.HasAttribute('number') then
        if not TryStrToInt(Sequence.AttributeNodes['number'].Text, Number) or
           (Number < 0) then
          Number := 0;
      ItemIndex := Length(Result);
      SetLength(Result, ItemIndex + 1);
      Result[ItemIndex].Title := Title;
      Result[ItemIndex].Number := Number;
    end;
    for ChildIndex := 0 to Sequence.Count - 1 do
      AppendSequence(Sequence[ChildIndex]);
  end;

begin
  Result := nil;
  if not Assigned(book) then Exit;
  Sequences := book.Description.Publishinfo.Sequence;
  for I := 0 to Sequences.Count - 1 do
    AppendSequence(Sequences[I]);
end;

function GetBookPublisherSeries(book: IXMLFictionBook): string;
var
  Item: TFB2PublisherSeriesItem;
begin
  Result := '';
  for Item in GetBookPublisherSeriesData(book) do
  begin
    if Result <> '' then
      Result := Result + '; ';
    Result := Result + Item.Title;
    if Item.Number > 0 then
      Result := Result + ' (' + IntToStr(Item.Number) + ')';
  end;
end;

function GetBookInfo(book: IXMLFictionBook): string;
var
  i: Integer;
  sl: TStringList;
begin
  Result := '';

  sl := TStringList.Create;
  try

    with book.Description.Titleinfo do
    begin
      sl.Add(rstrYear + dlmtr + Date.Text);

      sl.Add('');
      sl.Add(rstrSingleSeries + dlmtr);
      for i := 0 to Sequence.Count - 1 do
        sl.Add(Sequence[i].Name);

      sl.Add('');
      sl.Add(rstrTranslators + dlmtr);
      for i := 0 to Translator.Count - 1 do
        with Translator[i] do
          sl.Add(LastName.Text + Firstname.Text + Middlename.Text + NickName.Text);
    end;
    sl.Add('');

    with book.Description.Publishinfo do
    begin
      sl.Add(rstrTitle + dlmtr + Bookname.Text);
      sl.Add(rstrPublisher + dlmtr + Publisher.Text);
      sl.Add(rstrCity + dlmtr + City.Text);
      sl.Add(rstrYear + dlmtr + Year);
      sl.Add(rstrISBN + dlmtr + Isbn.Text);
    end;

    with book.Description.Documentinfo do
    begin
      sl.Add('');
      sl.Add(rstrAuthors + dlmtr);
      for i := 0 to Author.Count - 1 do
        with Author[i] do
          sl.Add(LastName.Text + Firstname.Text + Middlename.Text + NickName.Text);

      sl.Add(rstrProgram + dlmtr + Programused.Text);
      sl.Add(rstrDate + dlmtr + Date.Text);
      sl.Add(rstrID + dlmtr + book.Description.Documentinfo.Id);
      sl.Add(rstrVersion + dlmtr + Version);

      sl.Add('');
      sl.Add(rstrSource + dlmtr);
      for i := 0 to Srcurl.Count - 1 do
      begin
        sl.Add('URL :' + Srcurl[i]);
      end;
      sl.Add(rstrSourceAuthor + dlmtr + Srcocr.Text);

      sl.Add('');
      sl.Add(rstrHistory + dlmtr);
      for i := 0 to History.p.Count - 1 do
        sl.Add(History.p[i].OnlyText);
    end;

    Result := sl.Text;
  finally
    sl.Free;
  end;
end;

function FormatName;
begin
  // The common full name needs one concatenation/allocation, rather than
  // building and then immediately replacing an intermediate two-part name.
  if not onlyInitials and (FirstName <> '') and (MiddleName <> '') then
    Result := LastName + ' ' + FirstName + ' ' + MiddleName
  else
  begin
    Result := LastName;

    if FirstName <> '' then
    begin
      if onlyInitials then
        Result := Result + ' ' + FirstName[1] + '.'
      else
        Result := Result + ' ' + FirstName;
    end;

    if MiddleName <> '' then
    begin
      if onlyInitials then
        Result := Result + ' ' + MiddleName[1] + '.'
      else
        Result := Result + ' ' + MiddleName;
    end;
  end;

  if nickName <> '' then
  begin
    if Result = '' then
      Result := nickName
    else
      Result := Result + '(' + nickName + ')';
  end;
end;

end.
