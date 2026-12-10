unit unit_ReaderPalette;

interface

uses Winapi.Windows, Winapi.Messages, System.Classes, System.Types, Vcl.Controls,
  Vcl.StdCtrls, Vcl.Forms, Vcl.Graphics, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TReaderCommandIcon = (rciNone, rciPrevious, rciNext, rciSmaller,
    rciLarger, rciBookmark, rciNote, rciContents, rciFullScreen, rciSearch);
  // Native button behaviour/accessibility, with colours scoped to this reader.
  TReaderPaletteButton = class(TButton)
  private
    FHot: Boolean;
    FToolbar, FIconOnly: Boolean;
    FIcon: TReaderCommandIcon;
    procedure PaintIcon(Canvas: TCanvas; const R: TRect);
    procedure DrawItem(var Message: TWMDrawItem); message CN_DRAWITEM;
    procedure MouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure MouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure SetButtonStyle(ADefault: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Toolbar: Boolean read FToolbar write FToolbar;
    property IconOnly: Boolean read FIconOnly write FIconOnly;
    property Icon: TReaderCommandIcon read FIcon write FIcon;
  end;
  TReaderPaletteCombo = class(TComboBox)
  private
    FDeferredChoices: string;
    procedure LoadChoices;
    procedure EnsureItemHeight;
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
  protected
    procedure DropDown; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyPress(var Key: Char); override;
    procedure DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState); override;
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetDeferredChoices(const Choices, Current: string);
  end;

  TReaderPaletteCheckBox = class(TCheckBox)
  protected
    procedure WndProc(var Message: TMessage); override;
  public constructor Create(AOwner: TComponent); override;
  end;
  TReaderPaletteMemo = class(TMemo)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;
  TReaderPaletteTree = class(TTreeView)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;
  TReaderPaletteListView = class(TListView)
  private
    procedure WMNotify(var Message: TWMNotify); message WM_NOTIFY;
  end;
  TReaderPaletteColorBox = class(TColorBox)
  private
    FBeforeDropDown: Integer;
    FListClosed: Boolean;
    procedure AddPalette(Sender: TCustomColorBox; Items: TStrings);
  protected
    function PickCustomColor: Boolean; override;
    procedure DropDown; override;
    procedure CloseUp; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyPress(var Key: Char); override;
    procedure Select; override;
    procedure DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState); override;
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Configure(SelectedColor: TColor);
  end;

function ReaderThemeBackground(Index: Integer): TColor;
function ReaderThemeText(Index: Integer): TColor;
function ReaderBlendColor(Background, Foreground: TColor; Amount: Integer): TColor;
procedure ApplyReaderPalette(Form: TCustomForm; Background, Foreground: TColor; Dark: Boolean);

implementation

uses System.SysUtils, System.Math, Vcl.Menus, Vcl.Dialogs, Winapi.Dwmapi, Winapi.CommCtrl;

type TControlAccess = class(TControl);
  TReaderMenuPalette = class(TComponent)
  private
    FForm: TCustomForm;
    FBrush: TBrush;
    procedure Draw(Sender: TObject; Canvas: TCanvas; ARect: TRect; Selected: Boolean);
    procedure Measure(Sender: TObject; Canvas: TCanvas; var Width, Height: Integer);
  public
    constructor CreateFor(Form: TCustomForm);
    destructor Destroy; override;
    procedure Apply;
  end;

function ReaderBlendColor(Background, Foreground: TColor; Amount: Integer): TColor;
var B,F: Cardinal;
begin
  B:=ColorToRGB(Background); F:=ColorToRGB(Foreground); Amount:=EnsureRange(Amount,0,255);
  Result:=RGB((GetRValue(B)*(255-Amount)+GetRValue(F)*Amount) div 255,
    (GetGValue(B)*(255-Amount)+GetGValue(F)*Amount) div 255,
    (GetBValue(B)*(255-Amount)+GetBValue(F)*Amount) div 255);
end;

function ReaderThemeBackground(Index: Integer): TColor;
const Colors: array[0..5] of TColor = ($00F4F7FB,$00DDECF5,$00C5DBEC,$00E4E4E4,$002B2927,$00222222);
begin Result:=Colors[EnsureRange(Index,0,5)]; end;

procedure PaintReaderScroll(Handle: HWND; PPI: Integer; Background, Foreground: TColor; ObjectID: Longint);
var Info: TScrollBarInfo; WindowBounds, Track, Thumb: TRect; DC: HDC; Thickness: Integer;
  procedure Fill(const Bounds: TRect; Shade: TColor);
  var Brush: HBRUSH;
  begin
    Brush:=CreateSolidBrush(ColorToRGB(Shade));
    try Winapi.Windows.FillRect(DC,Bounds,Brush); finally DeleteObject(Brush); end;
  end;
begin
  if not IsWindowVisible(Handle) then Exit;
  Info:=Default(TScrollBarInfo); Info.cbSize:=SizeOf(Info);
  if not GetScrollBarInfo(Handle,ObjectID,Info) or
    ((Info.rgstate[0] and STATE_SYSTEM_INVISIBLE)<>0) or not GetWindowRect(Handle,WindowBounds) then Exit;
  Track:=Info.rcScrollBar;
  OffsetRect(Track,-WindowBounds.Left,-WindowBounds.Top);
  if Track.IsEmpty then Exit;
  DC:=GetWindowDC(Handle);
  if DC=0 then Exit;
  try
    Fill(Track,ReaderBlendColor(Background,Foreground,17));
    Thickness:=Max(2,MulDiv(5,PPI,96));
    if ObjectID=Longint(OBJID_VSCROLL) then
    begin
      Thickness:=Min(Track.Width,Thickness);
      Thumb:=Rect(Track.Left+(Track.Width-Thickness) div 2,Track.Top+Info.xyThumbTop,
        Track.Left+(Track.Width+Thickness) div 2,Track.Top+Info.xyThumbBottom);
    end
    else
    begin
      Thickness:=Min(Track.Height,Thickness);
      Thumb:=Rect(Track.Left+Info.xyThumbTop,Track.Top+(Track.Height-Thickness) div 2,
        Track.Left+Info.xyThumbBottom,Track.Top+(Track.Height+Thickness) div 2);
    end;
    if IntersectRect(Thumb,Thumb,Track) then Fill(Thumb,ReaderBlendColor(Background,Foreground,126));
  finally ReleaseDC(Handle,DC); end;
end;

procedure TReaderPaletteMemo.WndProc(var Message: TMessage);
begin
  inherited;
  // The edit still handles scrolling, selection and the native scroll hit areas.
  case Message.Msg of
    WM_NCPAINT,WM_NCACTIVATE,WM_NCMOUSEMOVE,WM_NCLBUTTONDOWN,WM_VSCROLL,WM_MOUSEWHEEL,
    WM_KEYDOWN,EM_LINESCROLL,EM_SCROLLCARET,CM_COLORCHANGED,CM_FONTCHANGED:
      if HandleAllocated and (ScrollBars=ssVertical) then
        PaintReaderScroll(Handle,CurrentPPI,Color,Font.Color,Longint(OBJID_VSCROLL));
  end;
end;

procedure TReaderPaletteTree.WndProc(var Message: TMessage);
begin
  inherited;
  case Message.Msg of
    WM_PAINT,WM_NCPAINT,WM_NCACTIVATE,WM_NCMOUSEMOVE,WM_NCLBUTTONDOWN,WM_VSCROLL,WM_HSCROLL,
    WM_MOUSEWHEEL,WM_KEYDOWN,TVM_ENSUREVISIBLE,TVM_EXPAND,CM_COLORCHANGED,CM_FONTCHANGED:
      if HandleAllocated then
      begin
        PaintReaderScroll(Handle,CurrentPPI,Color,Font.Color,Longint(OBJID_VSCROLL));
        PaintReaderScroll(Handle,CurrentPPI,Color,Font.Color,Longint(OBJID_HSCROLL));
      end;
  end;
end;

procedure TReaderPaletteListView.WMNotify(var Message: TWMNotify);
var Draw: PNMCustomDraw; Bounds, Column: TRect; DCState: Integer;
  Shade: TColor; Caption: string;
  procedure Fill(const Area: TRect; Color: TColor);
  var Brush: HBRUSH;
  begin
    Brush:=CreateSolidBrush(ColorToRGB(Color));
    try FillRect(Draw.hdc,Area,Brush); finally DeleteObject(Brush); end;
  end;
begin
  if HandleAllocated and not (csDestroying in ComponentState) and Assigned(Message.NMHdr) and
    (Message.NMHdr.code=NM_CUSTOMDRAW) and (Message.NMHdr.hwndFrom=ListView_GetHeader(Handle)) then
  begin
    Draw:=PNMCustomDraw(Message.NMHdr);
    Shade:=ReaderBlendColor(Color,Font.Color,17);
    case Draw.dwDrawStage of
      CDDS_PREPAINT:
        begin Message.Result:=CDRF_NOTIFYITEMDRAW or CDRF_NOTIFYPOSTPAINT; Exit; end;
      CDDS_ITEMPREPAINT:
        if Draw.dwItemSpec<NativeUInt(Columns.Count) then
        begin
          Bounds:=Draw.rc;
          Fill(Bounds,Shade);
          Fill(Rect(Bounds.Right-1,Bounds.Top,Bounds.Right,Bounds.Bottom),ReaderBlendColor(Color,Font.Color,60));
          DCState:=SaveDC(Draw.hdc);
          try
            SelectObject(Draw.hdc,Font.Handle); SetTextColor(Draw.hdc,ColorToRGB(Font.Color));
            SetBkMode(Draw.hdc,TRANSPARENT);
            InflateRect(Bounds,-MulDiv(6,CurrentPPI,96),0);
            Caption:=Columns[Integer(Draw.dwItemSpec)].Caption;
            DrawText(Draw.hdc,PChar(Caption),Length(Caption),Bounds,
              DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
          finally RestoreDC(Draw.hdc,DCState); end;
          Message.Result:=CDRF_SKIPDEFAULT; Exit;
        end;
      CDDS_POSTPAINT:
        begin
          Winapi.Windows.GetClientRect(Message.NMHdr.hwndFrom,Bounds);
          for var I:=0 to Columns.Count-1 do
            if Header_GetItemRect(Message.NMHdr.hwndFrom,I,@Column) then
              Bounds.Left:=Max(Bounds.Left,Column.Right);
          if not Bounds.IsEmpty then Fill(Bounds,Shade);
          Message.Result:=CDRF_DODEFAULT; Exit;
        end;
    end;
  end;
  inherited;
end;

function ReaderThemeText(Index: Integer): TColor;
const Colors: array[0..5] of TColor = ($00202020,$002E343A,$00353B44,$00252525,$00B8C3CE,$00DCE1E8);
begin Result:=Colors[EnsureRange(Index,0,5)]; end;

constructor TReaderPaletteButton.Create(AOwner: TComponent);
begin inherited; StyleName:='Windows'; StyleElements:=[]; end;

procedure TReaderPaletteButton.CreateParams(var Params: TCreateParams);
begin inherited; Params.Style:=(Params.Style and not $F) or BS_OWNERDRAW; end;

procedure TReaderPaletteButton.SetButtonStyle(ADefault: Boolean);
begin Invalidate; end;

procedure TReaderPaletteButton.MouseEnter(var Message: TMessage);
begin inherited; FHot:=True; Invalidate; end;

procedure TReaderPaletteButton.MouseLeave(var Message: TMessage);
begin inherited; FHot:=False; Invalidate; end;

procedure TReaderPaletteButton.PaintIcon(Canvas: TCanvas; const R: TRect);
var X,Y,S: Integer; A: TRect;
  procedure Stroke(X1,Y1,X2,Y2: Integer);
  begin Canvas.MoveTo(X+MulDiv(X1,S,8),Y+MulDiv(Y1,S,8));
    Canvas.LineTo(X+MulDiv(X2,S,8),Y+MulDiv(Y2,S,8)); end;
begin
  X:=(R.Left+R.Right) div 2; Y:=(R.Top+R.Bottom) div 2;
  S:=Max(6,MulDiv(8,Font.PixelsPerInch,96));
  Canvas.Pen.Color:=Canvas.Font.Color; Canvas.Pen.Width:=Max(1,MulDiv(1,Font.PixelsPerInch,96));
  Canvas.Brush.Style:=bsClear;
  case FIcon of
    rciPrevious: begin Stroke(3,-6,-3,0); Stroke(-3,0,3,6); end;
    rciNext: begin Stroke(-3,-6,3,0); Stroke(3,0,-3,6); end;
    rciSmaller,rciLarger:
      begin
        A:=R; Canvas.Font.Name:='Segoe UI'; Canvas.Font.Style:=[fsBold];
        if FIcon=rciSmaller then DrawText(Canvas.Handle,'A−',2,A,DT_CENTER or DT_VCENTER or DT_SINGLELINE)
        else DrawText(Canvas.Handle,'A+',2,A,DT_CENTER or DT_VCENTER or DT_SINGLELINE);
      end;
    rciBookmark:
      Canvas.Polyline([Point(X-S div 2,Y-S),Point(X+S div 2,Y-S),
        Point(X+S div 2,Y+S),Point(X,Y+S div 2),Point(X-S div 2,Y+S),Point(X-S div 2,Y-S)]);
    rciNote:
      begin Stroke(-6,6,-4,1); Stroke(-4,1,4,-7); Stroke(4,-7,7,-4);
        Stroke(7,-4,-1,4); Stroke(-1,4,-6,6); Stroke(-4,1,-1,4); end;
    rciContents:
      for var Row:=-1 to 1 do begin Stroke(-7,Row*5,-5,Row*5); Stroke(-2,Row*5,7,Row*5); end;
    rciFullScreen:
      begin
        Stroke(-7,-3,-7,-7); Stroke(-7,-7,-3,-7); Stroke(3,-7,7,-7); Stroke(7,-7,7,-3);
        Stroke(7,3,7,7); Stroke(7,7,3,7); Stroke(-3,7,-7,7); Stroke(-7,7,-7,3);
      end;
    rciSearch:
      begin Canvas.Ellipse(X-S,Y-S,X+S div 2,Y+S div 2); Stroke(2,2,7,7); end;
  end;
  Canvas.Pen.Width:=1; Canvas.Font.Assign(Font);
end;

procedure TReaderPaletteButton.DrawItem(var Message: TWMDrawItem);
var Canvas: TCanvas; R, TextRect, IconRect: TRect; Selected: Boolean; Ink: TColor;
begin
  Canvas:=TCanvas.Create;
  try
    Canvas.Handle:=Message.DrawItemStruct.hDC; R:=Message.DrawItemStruct.rcItem;
    Selected:=Message.DrawItemStruct.itemState and ODS_SELECTED<>0;
    Canvas.Brush.Color:=Color;
    if Selected then Canvas.Brush.Color:=ReaderBlendColor(Color,Font.Color,30)
    else if FHot then Canvas.Brush.Color:=ReaderBlendColor(Color,Font.Color,16);
    Canvas.FillRect(R); Canvas.Pen.Color:=ReaderBlendColor(Color,Font.Color,70);
    if FToolbar and not (FHot or Selected) then Canvas.Pen.Color:=Canvas.Brush.Color;
    InflateRect(R,-2,-2); Canvas.RoundRect(R,5,5); Canvas.Font.Assign(Font);
    Ink:=Font.Color; if not Enabled then Ink:=ReaderBlendColor(Color,Ink,110);
    Canvas.Font.Color:=Ink; Canvas.Brush.Style:=bsClear; TextRect:=R;
    InflateRect(TextRect,-2,-1); if Selected then OffsetRect(TextRect,1,1);
    if FToolbar and (FIcon<>rciNone) then
    begin
      IconRect:=TextRect;
      if not FIconOnly then IconRect.Right:=IconRect.Left+MulDiv(24,Font.PixelsPerInch,96);
      PaintIcon(Canvas,IconRect); Canvas.Font.Color:=Ink;
      if not FIconOnly then
      begin
        TextRect.Left:=IconRect.Right+MulDiv(3,Font.PixelsPerInch,96);
        DrawText(Canvas.Handle,PChar(Caption),Length(Caption),TextRect,
          DT_SINGLELINE or DT_LEFT or DT_VCENTER or DT_END_ELLIPSIS);
      end;
    end
    else DrawText(Canvas.Handle,PChar(Caption),Length(Caption),TextRect,
      DT_SINGLELINE or DT_CENTER or DT_VCENTER or DT_END_ELLIPSIS);
    if (Message.DrawItemStruct.itemState and ODS_FOCUS<>0) and
      (Message.DrawItemStruct.itemState and $0100 {ODS_NOFOCUSRECT}=0) then
    begin InflateRect(R,-3,-3); Canvas.DrawFocusRect(R); end;
    Message.Result:=1;
  finally Canvas.Handle:=0; Canvas.Free; end;
end;

constructor TReaderPaletteCombo.Create(AOwner: TComponent);
begin
  inherited;
  StyleName:='Windows'; StyleElements:=[]; Style:=csOwnerDrawFixed;
  EnsureItemHeight;
end;

procedure TReaderPaletteCombo.EnsureItemHeight;
var Required: Integer;
begin
  // An owner-drawn combo starts with a 16-pixel item, even if it is
  // created after its parent has already changed to a larger monitor DPI.
  Required:=Max(MulDiv(16,Font.PixelsPerInch,96),Abs(Font.Height)+MulDiv(4,Font.PixelsPerInch,96));
  if ItemHeight<Required then ItemHeight:=Required;
end;

procedure TReaderPaletteCombo.CMFontChanged(var Message: TMessage);
begin
  inherited;
  if not (csDestroying in ComponentState) and (Style in [csOwnerDrawFixed,csOwnerDrawVariable]) then
    EnsureItemHeight;
end;

procedure TReaderPaletteCombo.SetDeferredChoices(const Choices, Current: string);
begin
  FDeferredChoices:=Choices;
  Items.Clear;
  Items.Add(Current);
  ItemIndex:=0;
end;

procedure TReaderPaletteCombo.LoadChoices;
var Current: string; Index: Integer;
begin
  if FDeferredChoices='' then Exit;
  Current:=Text;
  Items.BeginUpdate;
  try
    Items.Text:=FDeferredChoices;
    Index:=Items.IndexOf(Current);
    if Index<0 then Index:=Items.Add(Current);
    ItemIndex:=Index;
    FDeferredChoices:='';
  finally Items.EndUpdate; end;
end;

procedure TReaderPaletteCombo.DropDown;
begin LoadChoices; inherited; end;

procedure TReaderPaletteCombo.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if Key in [VK_UP,VK_DOWN,VK_HOME,VK_END,VK_PRIOR,VK_NEXT] then LoadChoices;
  inherited;
end;

procedure TReaderPaletteCombo.KeyPress(var Key: Char);
begin
  if Key>=#32 then LoadChoices;
  inherited;
end;

procedure TReaderPaletteCombo.DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState);
var Text: string;
begin
  if Assigned(OnDrawItem) then begin inherited; Exit; end;
  Canvas.Brush.Color:=Color; Canvas.Font.Assign(Font);
  if (odSelected in State) and not (odComboBoxEdit in State) then
    Canvas.Brush.Color:=ReaderBlendColor(Color,Font.Color,36);
  Canvas.FillRect(Rect); Inc(Rect.Left,5); Dec(Rect.Right,5); Text:='';
  if (Index>=0) and (Index<Items.Count) then Text:=Items[Index];
  DrawText(Canvas.Handle,PChar(Text),Length(Text),Rect,DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure PaintReaderComboChrome(Control: TWinControl; var Message: TMessage);
var Canvas: TCanvas; DC: HDC; R, Arrow: TRect; MidX, MidY, Size: Integer;
  Background, Foreground: TColor;
begin
  if not Control.HandleAllocated or
    ((Message.Msg<>WM_PAINT) and (Message.Msg<>WM_PRINT) and (Message.Msg<>WM_PRINTCLIENT)) then Exit;
  DC:=0; Canvas:=TCanvas.Create;
  try
    if Message.Msg=WM_PAINT then DC:=GetDC(Control.Handle) else DC:=HDC(Message.WParam);
    if DC=0 then Exit;
    Background:=TControlAccess(Control).Color; Foreground:=TControlAccess(Control).Font.Color;
    Canvas.Handle:=DC; R:=Control.ClientRect;
    // Cover the complete native bevel, retaining a single quiet outline.
    Canvas.Brush.Color:=Background; Canvas.FrameRect(R); InflateRect(R,-1,-1);
    Canvas.FrameRect(R); Canvas.Brush.Style:=bsClear;
    Canvas.Pen.Color:=ReaderBlendColor(Background,Foreground,65); Canvas.Rectangle(R);
    Arrow:=Rect(Max(2,R.Right-MulDiv(20,Control.CurrentPPI,96)),R.Top+1,R.Right-1,R.Bottom-1);
    Canvas.Brush.Style:=bsSolid; Canvas.Brush.Color:=Background; Canvas.FillRect(Arrow);
    Canvas.Brush.Color:=Foreground; Canvas.Pen.Color:=Foreground;
    MidX:=(Arrow.Left+Arrow.Right) div 2; MidY:=(Arrow.Top+Arrow.Bottom) div 2;
    Size:=Max(2,MulDiv(3,Control.CurrentPPI,96));
    Canvas.Polygon([Point(MidX-Size,MidY-1),Point(MidX+Size,MidY-1),Point(MidX,MidY+Size-1)]);
  finally
    Canvas.Handle:=0; Canvas.Free;
    if (Message.Msg=WM_PAINT) and (DC<>0) then ReleaseDC(Control.Handle,DC);
  end;
end;

procedure TReaderPaletteCombo.WndProc(var Message: TMessage);
begin inherited; PaintReaderComboChrome(Self,Message); end;

constructor TReaderPaletteCheckBox.Create(AOwner: TComponent);
begin inherited; StyleName:='Windows'; StyleElements:=[]; end;

procedure TReaderPaletteCheckBox.WndProc(var Message: TMessage);
var Canvas: TCanvas; DC: HDC; Paint: TPaintStruct; R, Box: TRect;
  Size, Pad: Integer; Ink: TColor;
begin
  if (Message.Msg<>WM_PAINT) and (Message.Msg<>WM_PRINTCLIENT) then
  begin
    inherited;
    if Message.Msg=BM_SETCHECK then Invalidate;
    Exit;
  end;
  // Keep the native checkbox class, state, keyboard and accessibility.
  // Only painting is local: themed Windows checkbox text ignores Font.Color.
  if Message.Msg=WM_PAINT then DC:=BeginPaint(Handle,Paint) else DC:=HDC(Message.WParam);
  if DC=0 then Exit;
  Canvas:=TCanvas.Create;
  try
    Canvas.Handle:=DC; Canvas.Brush.Color:=Color; R:=ClientRect; Canvas.FillRect(R);
    Canvas.Font.Assign(Font); Ink:=Font.Color;
    if not Enabled then Ink:=ReaderBlendColor(Color,Ink,110);
    Canvas.Font.Color:=Ink;
    Size:=Max(13,MulDiv(14,CurrentPPI,96)); Pad:=MulDiv(7,CurrentPPI,96);
    Box:=Rect(1,(Height-Size) div 2,Size+1,(Height+Size) div 2);
    if Alignment=taLeftJustify then OffsetRect(Box,Width-Size-2,0);
    Canvas.Pen.Color:=ReaderBlendColor(Color,Ink,135);
    Canvas.Brush.Color:=ReaderBlendColor(Color,Ink,10); Canvas.RoundRect(Box,3,3);
    if State<>cbUnchecked then
    begin
      Canvas.Pen.Color:=Ink; Canvas.Pen.Width:=Max(1,MulDiv(2,CurrentPPI,96));
      if State=cbGrayed then
      begin
        Canvas.MoveTo(Box.Left+3,Box.CenterPoint.Y); Canvas.LineTo(Box.Right-3,Box.CenterPoint.Y);
      end
      else
      begin
        Canvas.MoveTo(Box.Left+3,Box.CenterPoint.Y);
        Canvas.LineTo(Box.Left+Size div 2-1,Box.Bottom-4);
        Canvas.LineTo(Box.Right-3,Box.Top+3);
      end;
    end;
    if Alignment=taLeftJustify then R.Right:=Box.Left-Pad else R.Left:=Box.Right+Pad;
    Canvas.Brush.Style:=bsClear;
    DrawText(Canvas.Handle,PChar(Caption),Length(Caption),R,DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS);
    if Focused and (Perform(WM_QUERYUISTATE,0,0) and UISF_HIDEFOCUS=0) then
    begin InflateRect(R,-1,-3); Canvas.DrawFocusRect(R); end;
    Message.Result:=0;
  finally
    Canvas.Handle:=0; Canvas.Free;
    if Message.Msg=WM_PAINT then EndPaint(Handle,Paint);
  end;
end;

constructor TReaderPaletteColorBox.Create(AOwner: TComponent);
begin inherited; StyleName:='Windows'; StyleElements:=[]; end;

procedure TReaderPaletteColorBox.AddPalette(Sender: TCustomColorBox; Items: TStrings);
const
  Colors: array[0..15] of TColor = (clBlack,clMaroon,clGreen,clOlive,clNavy,clPurple,
    clTeal,clGray,clSilver,clRed,clLime,clYellow,clBlue,clFuchsia,clAqua,clWhite);
  Names: array[0..15] of string = ('Чёрный','Бордовый','Зелёный','Оливковый','Тёмно-синий',
    'Фиолетовый','Бирюзовый','Серый','Светло-серый','Красный','Лаймовый','Жёлтый',
    'Синий','Фуксия','Голубой','Белый');
begin
  Items.AddObject('Другой цвет…',TObject(NativeInt(clBlack)));
  for var I:=0 to High(Colors) do Items.AddObject(Names[I],TObject(NativeInt(Colors[I])));
  Items.AddObject('Автоматически (по теме)',TObject(NativeInt(clDefault)));
end;

procedure TReaderPaletteColorBox.Configure(SelectedColor: TColor);
begin
  // Populate only the reader palette, skipping the VCL system color list.
  OnGetColors:=AddPalette;
  Style:=[cbCustomColors];
  for var I:=1 to Items.Count-1 do
    if Colors[I]=SelectedColor then
    begin
      ItemIndex:=I;
      Exit;
    end;
  Items.Objects[0]:=TObject(NativeInt(SelectedColor));
  ItemIndex:=0;
end;

function TReaderPaletteColorBox.PickCustomColor: Boolean;
var Dialog: TColorDialog;
begin
  Dialog:=TColorDialog.Create(Self);
  try
    Dialog.Options:=Dialog.Options+[cdFullOpen];
    Dialog.Color:=ColorToRGB(Colors[0]);
    Result:=Dialog.Execute;
    if Result then
    begin
      Items.Objects[0]:=TObject(NativeInt(Dialog.Color));
      Invalidate;
    end;
  finally Dialog.Free; end;
end;

procedure TReaderPaletteColorBox.DropDown;
begin
  FBeforeDropDown:=ItemIndex;
  FListClosed:=False;
  inherited;
end;

procedure TReaderPaletteColorBox.CloseUp;
begin
  inherited;
  FListClosed:=True;
end;

procedure TReaderPaletteColorBox.KeyDown(var Key: Word; Shift: TShiftState);
begin
  FListClosed:=False;
  inherited;
end;

procedure TReaderPaletteColorBox.KeyPress(var Key: Char);
begin
  inherited;
  if (Key=#13) and (ItemIndex=0) then
  begin
    if PickCustomColor and Assigned(OnSelect) then OnSelect(Self);
    Key:=#0;
  end;
end;

procedure TReaderPaletteColorBox.Select;
begin
  if FListClosed then
  begin
    FListClosed:=False;
    if (ItemIndex=0) and not PickCustomColor then
    begin
      ItemIndex:=FBeforeDropDown;
      Exit;
    end;
  end;
  inherited;
end;

procedure TReaderPaletteColorBox.DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState);
var Swatch: TRect; Value: TColor; Text: string;
begin
  Canvas.Font.Assign(Font); Canvas.Brush.Color:=Color;
  if (odSelected in State) and not (odComboBoxEdit in State) then
    Canvas.Brush.Color:=ReaderBlendColor(Color,Font.Color,36);
  Canvas.FillRect(Rect);
  if (Index<0) or (Index>=Items.Count) then Exit;
  Swatch:=Rect; InflateRect(Swatch,-4,-4); Swatch.Right:=Swatch.Left+Swatch.Height;
  Value:=Colors[Index];
  if Value=clDefault then Value:=Font.Color else if Value=clNone then Value:=Color;
  Canvas.Brush.Color:=Value; Canvas.Pen.Color:=ReaderBlendColor(Color,Font.Color,100);
  Canvas.Rectangle(Swatch); Rect.Left:=Swatch.Right+7;
  Canvas.Brush.Style:=bsClear; Text:=Items[Index];
  DrawText(Canvas.Handle,PChar(Text),Length(Text),Rect,DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TReaderPaletteColorBox.WndProc(var Message: TMessage);
begin inherited; PaintReaderComboChrome(Self,Message); end;

constructor TReaderMenuPalette.CreateFor(Form: TCustomForm);
begin inherited Create(Form); Name:='ReaderMenuPalette'; FForm:=Form; FBrush:=TBrush.Create; end;
destructor TReaderMenuPalette.Destroy;
begin FBrush.Free; inherited; end;

procedure TReaderMenuPalette.Draw(Sender: TObject; Canvas: TCanvas; ARect: TRect; Selected: Boolean);
var Item: TMenuItem; Text, Keys: string; KeysRect: TRect; Popup: Boolean; X,Y: Integer;
begin
  Item:=TMenuItem(Sender); Canvas.Font.Assign(TControlAccess(FForm).Font);
  Popup:=Assigned(Item.Parent) and Assigned(Item.Parent.Parent);
  Canvas.Brush.Style:=bsSolid;
  Canvas.Brush.Color:=TControlAccess(FForm).Color;
  if Selected then Canvas.Brush.Color:=ReaderBlendColor(Canvas.Brush.Color,Canvas.Font.Color,32);
  Canvas.FillRect(ARect);
  if not Item.Enabled then Canvas.Font.Color:=ReaderBlendColor(Canvas.Brush.Color,Canvas.Font.Color,110);
  if Item.IsLine then
  begin
    Canvas.Pen.Color:=ReaderBlendColor(Canvas.Brush.Color,Canvas.Font.Color,60);
    Canvas.MoveTo(ARect.Left+8,ARect.CenterPoint.Y); Canvas.LineTo(ARect.Right-8,ARect.CenterPoint.Y); Exit;
  end;
  if Popup then
  begin
    X:=ARect.Left+11; Y:=ARect.CenterPoint.Y;
    Canvas.Pen.Color:=Canvas.Font.Color; Canvas.Brush.Color:=Canvas.Font.Color;
    if Item.Checked then
      if Item.RadioItem then Canvas.Ellipse(X-2,Y-2,X+3,Y+3)
      else begin Canvas.MoveTo(X-4,Y); Canvas.LineTo(X-1,Y+3); Canvas.LineTo(X+4,Y-3); end;
    if Item.Count>0 then
    begin X:=ARect.Right-9; Canvas.Polygon([Point(X-2,Y-4),Point(X+2,Y),Point(X-2,Y+4)]); end;
    Inc(ARect.Left,14); Dec(ARect.Right,12);
  end;
  Text:=Item.Caption; InflateRect(ARect,-10,0); Canvas.Brush.Style:=bsClear;
  if Item.ShortCut<>0 then
  begin
    Keys:=ShortCutToText(Item.ShortCut); KeysRect:=ARect;
    DrawText(Canvas.Handle,PChar(Keys),Length(Keys),KeysRect,DT_SINGLELINE or DT_VCENTER or DT_RIGHT or DT_NOPREFIX);
    Dec(ARect.Right,Canvas.TextWidth(Keys)+20);
  end;
  DrawText(Canvas.Handle,PChar(Text),Length(Text),ARect,DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS);
end;

procedure TReaderMenuPalette.Measure(Sender: TObject; Canvas: TCanvas; var Width, Height: Integer);
begin
  Canvas.Font.Assign(TControlAccess(FForm).Font);
  Width:=Canvas.TextWidth(StripHotkey(TMenuItem(Sender).Caption))+20;
  if Assigned(TMenuItem(Sender).Parent) and Assigned(TMenuItem(Sender).Parent.Parent) then Inc(Width,26);
  if TMenuItem(Sender).ShortCut<>0 then
    Inc(Width,Canvas.TextWidth(ShortCutToText(TMenuItem(Sender).ShortCut))+20);
  Height:=Canvas.TextHeight('Ag')+10;
  if TMenuItem(Sender).IsLine then Height:=8;
end;

procedure TReaderMenuPalette.Apply;
var Info: TMenuInfo;
  procedure Hook(Item: TMenuItem);
  begin
    Item.OnDrawItem:=Draw; Item.OnMeasureItem:=Measure;
    for var I:=0 to Item.Count-1 do Hook(Item[I]);
  end;
  procedure ApplyNativeItems(Menu: HMENU);
  var Item: TMenuItemInfo; Child: HMENU;
  begin
    // VCL may keep the existing native menu bar when OwnerDraw changes.
    // Set the documented native flag too, so it sends the draw callbacks.
    for var I:=0 to GetMenuItemCount(Menu)-1 do
    begin
      Item:=Default(TMenuItemInfo); Item.cbSize:=SizeOf(Item); Item.fMask:=MIIM_FTYPE;
      if GetMenuItemInfo(Menu,I,True,Item) and (Item.fType and MFT_OWNERDRAW=0) then
      begin Item.fType:=Item.fType or MFT_OWNERDRAW; SetMenuItemInfo(Menu,I,True,Item); end;
      Child:=GetSubMenu(Menu,I); if Child<>0 then ApplyNativeItems(Child);
    end;
  end;
begin
  if not Assigned(TForm(FForm).Menu) then Exit;
  Hook(TForm(FForm).Menu.Items); TForm(FForm).Menu.OwnerDraw:=True;
  ApplyNativeItems(TForm(FForm).Menu.Handle);
  FBrush.Color:=TControlAccess(FForm).Color;
  Info:=Default(TMenuInfo); Info.cbSize:=SizeOf(Info);
  Info.fMask:=MIM_BACKGROUND or MIM_APPLYTOSUBMENUS; Info.hbrBack:=FBrush.Handle;
  SetMenuInfo(TForm(FForm).Menu.Handle,Info); if FForm.HandleAllocated then DrawMenuBar(FForm.Handle);
end;

procedure ApplyReaderPalette(Form: TCustomForm; Background, Foreground: TColor; Dark: Boolean);
var Painter: TComponent; Value: Cardinal; IsDark: BOOL;
  procedure Apply(Control: TControl);
  begin
    if (Control is TCustomRichEdit) or SameText(Control.Name,'ReaderFormattingHost') then Exit;
    // A local native style prevents the catalogue's global VCL style from
    // painting this paper/sepia/dark palette with unrelated stock colours.
    TControlAccess(Control).StyleName:='Windows';
    Control.StyleElements:=[]; TControlAccess(Control).Color:=Background;
    TControlAccess(Control).Font.Color:=Foreground;
    if Control is TWinControl then
      for var I:=0 to TWinControl(Control).ControlCount-1 do Apply(TWinControl(Control).Controls[I]);
    Control.Invalidate;
  end;
begin
  Apply(Form);
  Painter:=Form.FindComponent('ReaderMenuPalette');
  if not Assigned(Painter) then Painter:=TReaderMenuPalette.CreateFor(Form);
  TReaderMenuPalette(Painter).Apply;
  if Form.HandleAllocated then
  begin
    IsDark:=Dark; DwmSetWindowAttribute(Form.Handle,20,@IsDark,SizeOf(IsDark));
    Value:=ColorToRGB(Background); DwmSetWindowAttribute(Form.Handle,35,@Value,SizeOf(Value));
    Value:=ColorToRGB(Foreground); DwmSetWindowAttribute(Form.Handle,36,@Value,SizeOf(Value));
  end;
end;

end.
