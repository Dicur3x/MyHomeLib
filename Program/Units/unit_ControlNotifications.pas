unit unit_ControlNotifications;

interface

uses Winapi.Messages, Vcl.Forms, Vcl.ExtCtrls;

type
  TNotificationForm = class(TForm)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

  TNotificationPanel = class(TPanel)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

implementation

uses Winapi.Windows, System.Classes, Vcl.Controls;

// When Windows cannot register VCL control atoms, FindControl returns nil
// even for a live child. Only in that case reflect its notification by
// matching the already allocated handle in the parent's own control list.
function ReflectMissingChild(Parent: TWinControl; var Message: TMessage): Boolean;
var Child: TWinControl; Source: HWND;
begin
  Result := False;
  if (Message.Msg<>WM_NOTIFY) and (Message.Msg<>WM_COMMAND) then Exit;
  if (Message.LParam=0) or (csDestroying in Parent.ComponentState) then Exit;
  case Message.Msg of
    WM_NOTIFY: Source := PNMHdr(Message.LParam).hwndFrom;
    WM_COMMAND: Source := HWND(Message.LParam);
  else Exit; end;
  if (Source=0) or Assigned(FindControl(Source)) then Exit;
  for var I:=0 to Parent.ControlCount-1 do
    if Parent.Controls[I] is TWinControl then
    begin
      Child := TWinControl(Parent.Controls[I]);
      if Child.HandleAllocated and (Child.Handle=Source) and
        not (csDestroying in Child.ComponentState) then
      begin
        Message.Result := Child.Perform(Message.Msg+CN_BASE,Message.WParam,Message.LParam);
        Exit(True);
      end;
    end;
end;

procedure TNotificationForm.WndProc(var Message: TMessage);
begin
  if not ReflectMissingChild(Self,Message) then inherited;
end;

procedure TNotificationPanel.WndProc(var Message: TMessage);
begin
  if not ReflectMissingChild(Self,Message) then inherited;
end;

end.
