type
  TReaderResizeProbe = class
    Host: TfrmReaderHost;
    Finished: Boolean;
    MessageText: string;
    procedure Capture(Sender: TObject; E: Exception);
    procedure CheckWindow(Sender: TObject);
  end;

procedure TReaderResizeProbe.Capture(Sender: TObject; E: Exception);
begin
  MessageText:=E.Message;
end;

procedure TReaderResizeProbe.CheckWindow(Sender: TObject);
var Reader: TfrmBuiltinReader; Bar: TScrollBar; Menu: TMenuItem; OldPageSize: Integer;
  procedure WaitForRender;
  var Settle, Deadline: UInt64;
  begin
    Settle:=GetTickCount64+250;
    Deadline:=GetTickCount64+15000;
    repeat
      Application.ProcessMessages; CheckSynchronize(5); Sleep(5);
      Require(MessageText='',MessageText);
      if GetTickCount64>=Deadline then raise Exception.Create('Timed out waiting for a PDF page');
    until Reader.Ready and not Reader.PageLoading and (GetTickCount64>=Settle);
  end;

begin
  Reader:=nil;
  for var Item in Host do
    if (Item is TfrmBuiltinReader) and TfrmBuiltinReader(Item).Visible then Reader:=TfrmBuiltinReader(Item);
  if not Assigned(Reader) or not Reader.Ready then Exit;
  TTimer(Sender).Enabled:=False;
  try
    WaitForRender;
    Menu:=Reader.Menu.FindComponent('ReaderPrintBook') as TMenuItem;
    Require(Assigned(Menu) and Menu.Enabled and (Menu.ShortCut=Vcl.Menus.ShortCut(Ord('P'),[ssCtrl])),
      'Printing is unavailable from the PDF File menu or Ctrl+P');
    Reader.SetPageLayout(rplSingle);
    Reader.SetBounds(30,30,920,950); WaitForRender;
    Reader.ChangeSize((210-Reader.PDFZoom) div 10); WaitForRender;
    Bar:=Reader.FindComponent('ReaderRasterVerticalScroll') as TScrollBar;
    Require(Assigned(Bar) and Bar.Visible,'PDF fixture does not need a vertical scrollbar before resize');
    OldPageSize:=Bar.PageSize;
    Reader.SetBounds(30,30,640,360); WaitForRender;
    Require(Bar.Visible and (Bar.Max<OldPageSize) and (Bar.PageSize<=Bar.Max),
      'Resize did not reproduce a vertical range smaller than the previous page size');
    Reader.NextPage; WaitForRender;
    Require(Reader.TextPosition=1,'A second PDF page could not be opened after resize');
  except
    on E:Exception do MessageText:=E.Message;
  end;
  Finished:=True;
  Reader.Close;
end;

procedure TestReaderPdfResizeAndPrint;
var Probe: TReaderResizeProbe; Timer: TTimer; Previous: TExceptionEvent; Deadline: UInt64;
  Source, OutputName, LibraryFile, SourceHash: string; Document, Printed: TReaderPDF;
  Device: HDC; Info: TDocInfo; Image: TBitmap;
begin
  RequireIsolatedRegression;
  Source:=Settings.AppPath+'resize-source.pdf';
  OutputName:=Settings.AppPath+'printed-second-page.pdf';
  LibraryFile:=Settings.AppPath+'tools\pdfium\pdfium.dll';
  Require(FileExists(Source),'Provide a two-page portrait PDF named resize-source.pdf');
  SourceHash:=THashSHA2.GetHashStringFromFile(Source);
  Probe:=TReaderResizeProbe.Create;
  Timer:=TTimer.Create(nil);
  Previous:=Application.OnException; Application.OnException:=Probe.Capture;
  try
    Probe.Host:=TfrmReaderHost.Create(nil);
    Timer.Interval:=50; Timer.OnTimer:=Probe.CheckWindow;
    Probe.Host.Show; Probe.Host.OpenInitialFile(Source);
    Deadline:=GetTickCount64+15000;
    repeat Application.ProcessMessages; CheckSynchronize(5); Sleep(5);
    until Probe.Finished or (Probe.MessageText<>'') or (GetTickCount64>=Deadline);
    Require(Probe.MessageText='',Probe.MessageText);
    Require(Probe.Finished,'The standalone PDF window did not open');
  finally
    Timer.Free;
    Application.OnException:=Previous; Probe.Host.Free; Probe.Free;
  end;
  Writeln('PASS PDF window shrank below the previous scrollbar page size and still opened page 2');

  Document:=TReaderPDF.Create(LibraryFile,Source);
  try
    Device:=CreateDC('WINSPOOL','Microsoft Print to PDF',nil,nil);
    Require(Device<>0,'Microsoft Print to PDF is needed for the isolated print test');
    try
      Info:=Default(TDocInfo); Info.cbSize:=SizeOf(Info);
      Info.lpszDocName:='HomeLibre Reader test'; Info.lpszOutput:=PChar(OutputName);
      Require(StartDoc(Device,Info)>0,'The virtual printer refused the test job');
      try
        Require(StartPage(Device)>0,'The virtual printer refused the selected page');
        Document.PrintPage(1,Device,Rect(0,0,GetDeviceCaps(Device,HORZRES),GetDeviceCaps(Device,VERTRES)));
        Require(EndPage(Device)>0,'The virtual printer could not finish the page');
        Require(EndDoc(Device)>0,'The virtual printer could not finish the test job');
      except AbortDoc(Device); raise; end;
    finally DeleteDC(Device); end;
  finally Document.Free; end;
  Deadline:=GetTickCount64+15000;
  repeat
    try
      Printed:=TReaderPDF.Create(LibraryFile,OutputName);
    except
      if GetTickCount64>=Deadline then raise;
      Printed:=nil; Sleep(100);
    end;
  until Assigned(Printed);
  try
    Require(Printed.PageCount=1,'A one-page range produced a different page count');
    Image:=Printed.Render(0,320,450);
    try
      var VisibleMarks:=0;
      for var Y:=12 to Image.Height-12 do
        for var X:=12 to Image.Width-12 do
          if GetRValue(ColorToRGB(Image.Canvas.Pixels[X,Y]))<128 then Inc(VisibleMarks);
      Require(VisibleMarks>500,'The printed PDF is blank');
    finally Image.Free; end;
  finally Printed.Free; end;
  Require(THashSHA2.GetHashStringFromFile(Source)=SourceHash,'Printing modified the PDF source');
  Writeln('PASS Windows virtual printer wrote the selected PDF page with visible content');
end;
