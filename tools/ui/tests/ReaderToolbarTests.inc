procedure AuditReaderToolbar;
const WindowWidths: array[0..2] of Integer = (640,820,1280);
var Reader: TfrmBuiltinReader; Toolbar, Row, Navigation: TPanel; Button: TReaderPaletteButton;
  Bitmap: TBitmap; FileName, Name: string; R, Overlap, InitialBounds, MonitorBounds: TRect;
  Position: Integer; Key: Word; Controls: TList<TControl>; ChapterPath: TLabel;
begin
  Application.CreateForm(TDMUser,DMUser); DMUser.Init;
  if FileExists('reader-toolbar-preview.flag') then
  begin
    Reader:=TfrmBuiltinReader.Create(nil);
    try
      Reader.Show; Reader.OpenBook('words.fb2','HomeLibre — оформление чтения','toolbar-preview','toolbar-preview.ini','pdfium.dll');
      WaitReady(Reader); Reader.SetBounds(80,80,640,680);
      Reader.SetTypography('Georgia',118,36); Reader.SetPageLayout(rplDouble);
      Reader.SetPageAppearance(rpaBook); Reader.SetTheme(1); WaitPage(Reader);
      Reader.ShowInTaskBar:=True; Reader.Hide; Reader.Show; Reader.BringToFront;
      var Started:=GetTickCount64;
      while Reader.Visible and (GetTickCount64-Started<180000) do
      begin Application.ProcessMessages; CheckSynchronize(5); Sleep(20); end;
      Writeln('PASS interactive toolbar preview');
    finally Reader.Free; end;
    Exit;
  end;
  Controls:=TList<TControl>.Create; Bitmap:=TBitmap.Create;
  try
    for FileName in ['words.fb2','words.pdf'] do
    begin
      Reader:=TfrmBuiltinReader.Create(nil);
      try
        Reader.Show; Reader.OpenBook(FileName,'Панель чтения',FileName,'toolbar-'+FileName+'.ini','pdfium.dll');
        WaitReady(Reader); Toolbar:=Reader.FindComponent('ReaderToolbar') as TPanel;
        Row:=TPanel(TControl(Reader.FindComponent('ReaderSavedItems')).Parent);
        for var PPI in TArray<Integer>.Create(96,144,192,240,288) do
        begin
          for var Width in WindowWidths do
          begin
            for var Theme in [1,4,ReaderCustomThemeIndex] do
            begin
              // Apply the real monitor's theme/handle changes before forcing
              // each synthetic DPI; pumping after ScaleForPPI would let Windows
              // restore the actual monitor DPI instead of testing this value.
              Reader.ScaleForPPI(96); Reader.SetTheme(Theme); Application.ProcessMessages;
              Reader.SetBounds(40,40,Width,680);
              Reader.ScaleForPPI(PPI);
              Require(Reader.Font.PixelsPerInch=PPI,Format('Synthetic font scale not applied: %d/%d',[PPI,Reader.Font.PixelsPerInch])); Controls.Clear;
              for Name in ['ReaderPrevious','ReaderNext','ReaderSmaller','ReaderLarger',
                'ReaderThemeSelector','ReaderAddBookmark','ReaderAddNote','ReaderSavedItems',
                'ReaderAppearance','ReaderSearch','ReaderFitPage'] do
              begin
                var Control:=Reader.FindComponent(Name) as TControl;
                Require(Assigned(Control),'Named toolbar control absent: '+Name);
                if not Control.Visible then Continue;
                R:=Control.BoundsRect;
                Require((R.Left>=0) and (R.Top>=0) and (R.Right<=Row.ClientWidth) and
                  (R.Bottom<=Row.ClientHeight),'Toolbar clipped: '+Name+' DPI '+PPI.ToString+' width '+Width.ToString);
                for var Other in Controls do Require(not IntersectRect(Overlap,R,Other.BoundsRect),
                  'Toolbar controls overlap: '+Name+' / '+Other.Name);
                Controls.Add(Control);
                if Control is TReaderPaletteButton then
                begin
                  Button:=TReaderPaletteButton(Control);
                  Require(Button.Toolbar,'Toolbar reverted to an unrelated dialog button style');
                  Require(Button.ShowHint and (Button.Hint<>''),'Toolbar action has no explanation: '+Name);
                  if not Button.IconOnly then
                  begin
                    Bitmap.Canvas.Font.Assign(Button.Font);
                    var Needed:=Bitmap.Canvas.TextWidth(Button.Caption)+MulDiv(12,PPI,96);
                    if Button.Icon<>rciNone then Inc(Needed,MulDiv(27,PPI,96));
                    Require(Needed<=Button.Width,Format('Toolbar caption clipped: %s needs %d has %d DPI %d/%d width %d font %d',[Name,Needed,Button.Width,PPI,Reader.CurrentPPI,Width,Button.Font.Size]));
                  end;
                end;
              end;
              Require(Controls.Count>=10,'Toolbar unexpectedly hides primary commands');
              Navigation:=Reader.FindComponent('ReaderContentsRow') as TPanel;
              Require(Navigation.Caption='','Navigation row shows its component name');
              ChapterPath:=Reader.FindComponent('ReaderChapterPath') as TLabel;
              Require((Navigation.Height>=MulDiv(34,PPI,96)) and (Navigation.Top>=Row.Top+Row.Height) and
                (Navigation.Top+Navigation.Height<=Toolbar.ClientHeight),'Navigation row is clipped by its parent');
              if ChapterPath.Visible then
                Require((ChapterPath.Top>=Navigation.Top+Navigation.Height) and
                  (ChapterPath.Top+ChapterPath.Height<=Toolbar.ClientHeight),'Chapter label overlaps the navigation row');
              Controls.Clear;
              for Name in ['ReaderContents','ReaderChapterSelector','ReaderFullScreen','ReaderHideInterface'] do
              begin
                var Control:=Reader.FindComponent(Name) as TControl;
                if not Control.Visible then Continue;
                R:=Control.BoundsRect;
                Require((R.Left>=0) and (R.Right<=Navigation.ClientWidth) and
                  (R.Top>=0) and (R.Bottom<=Navigation.ClientHeight),'Navigation action clipped: '+Name);
                for var Other in Controls do Require(not IntersectRect(Overlap,R,Other.BoundsRect),
                  'Navigation actions overlap: '+Name+' / '+Other.Name);
                Controls.Add(Control);
              end;
              Require(Reader.ReadingSurface.Top>=Toolbar.Top+Toolbar.Height,Format('Book overlaps wrapped controls: surface %d toolbar %d+%d row %d DPI %d/%d width %d',[Reader.ReadingSurface.Top,Toolbar.Top,Toolbar.Height,Row.Height,PPI,Reader.CurrentPPI,Width]));
            end;
          end;
        end;
        Writeln('PASS '+FileName+' all toolbar commands fit without overlap at 640/820/1280 and 96/144/192/240/288 DPI in paper/night/custom palettes');
        Reader.ScaleForPPI(96); Reader.SetBounds(40,40,640,480); WaitPage(Reader);
        Position:=Reader.TextPosition; InitialBounds:=Reader.BoundsRect;
        TButton(Reader.FindComponent('ReaderHideInterface')).Click; Application.ProcessMessages;
        Require(Reader.InterfaceHidden and not Reader.FullScreenMode and (Reader.BoundsRect=InitialBounds),
          'Hide interface changed window size or entered full screen');
        TButton(Reader.FindComponent('ReaderShowInterface')).Click; Application.ProcessMessages;
        Require(not Reader.InterfaceHidden and (Reader.TextPosition=Position),'Interface restore lost position');
        MonitorBounds:=Reader.Monitor.BoundsRect;
        TButton(Reader.FindComponent('ReaderFullScreen')).Click; Application.ProcessMessages;
        Require(Reader.FullScreenMode and not Reader.InterfaceHidden,'Full screen unexpectedly hides controls');
        Require(GetWindowRect(Reader.Handle,R) and (R=MonitorBounds),
          Format('Full screen does not fill the monitor: window %d,%d,%d,%d monitor %d,%d,%d,%d',
            [R.Left,R.Top,R.Right,R.Bottom,MonitorBounds.Left,MonitorBounds.Top,
             MonitorBounds.Right,MonitorBounds.Bottom]));
        Key:=VK_F11; Reader.OnKeyDown(Reader,Key,[]); Application.ProcessMessages;
        Require(not Reader.FullScreenMode and not Reader.InterfaceHidden and (Reader.BoundsRect=InitialBounds),
          'F11 did not restore the resized window');
        Reader.WindowState:=wsMaximized; Application.ProcessMessages;
        Key:=VK_F11; Reader.OnKeyDown(Reader,Key,[]); Application.ProcessMessages;
        Require((Key=0) and Reader.FullScreenMode and GetWindowRect(Reader.Handle,R) and (R=MonitorBounds),
          'F11 did not fill the monitor from a maximized window');
        Key:=VK_F11; Reader.OnKeyDown(Reader,Key,[]); Application.ProcessMessages;
        Require((Key=0) and not Reader.FullScreenMode and (Reader.WindowState=wsMaximized),
          'Leaving full screen did not restore the maximized window');
        Reader.WindowState:=wsNormal; Application.ProcessMessages;
        Require(Reader.BoundsRect=InitialBounds,'Leaving full screen lost the normal window position');
        Writeln('PASS '+FileName+' hide/show remains independent from full screen and F11');
        Writeln('PASS '+FileName+' full screen fills the monitor and restores normal and maximized windows');
      finally Reader.Free; end;
    end;
    for FileName in ['styled.fb2','opening-cover.epub'] do
    begin
      Reader:=TfrmBuiltinReader.Create(nil);
      try
        Reader.Show; Reader.SetBounds(40,40,1000,730);
        Reader.OpenBook(FileName,'Opening cover',FileName,'opening-'+FileName+'.ini','pdfium.dll');
        WaitReady(Reader);
        Reader.SetPageLayout(rplSingle); WaitPage(Reader);
        if FileName='styled.fb2' then Name:='Первое название' else Name:='Opening chapter';
        Require(not Reader.PageText.Contains(Name),'The first page displays the chapter below the cover');
        Reader.NextPage; WaitPage(Reader);
        Require(Reader.PageText.Contains(Name),'The chapter is missing from the second page');
        Reader.PreviousPage; WaitPage(Reader);
        Require(not Reader.PageText.Contains(Name),'Returning to the cover moved its page break');
        Reader.SetPageLayout(rplDouble); WaitPage(Reader);
        Require(Reader.PageText.Contains(Name),'The facing text page is missing in the spread');
        Writeln('PASS '+FileName+' cover occupies one page and the first chapter starts on the next');
      finally Reader.Free; end;
    end;
  finally Bitmap.Free; Controls.Free; end;
end;
