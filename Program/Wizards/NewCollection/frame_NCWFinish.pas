{******************************************************************************}
{                                                                              }
{ MyHomeLib                                                                    }
{                                                                              }
{ Version 0.9                                                                  }
{ 20.08.2008                                                                   }
{ Copyright (c) Oleksiy Penkov  oleksiy.penkov@gmail.com                          }
{                                                                              }
{ @author Nick Rymanov nrymanov@gmail.com                                      }
{                                                                              }
{******************************************************************************}

unit frame_NCWFinish;

interface

uses
  Windows,
  Messages,
  Variants,
  Classes,
  Graphics,
  Controls,
  Forms,
  Dialogs,
  frame_WizardPageBase,
  frame_DecorativePageBase,
  StdCtrls, ExtCtrls;

type
  TframeNCWFinish = class(TDecorativePageBase)
    btnAddFiles: TButton;
    btnMetadataFill: TButton;
    lblMetadataFill: TLabel;
  private
  public
    procedure SetFinishActions(const NewLocal, Available: Boolean);
    function PageButtons: TWizardButtons; override;
  end;

var
  frameNCWFinish: TframeNCWFinish;

implementation

{$R *.dfm}


procedure TframeNCWFinish.SetFinishActions(const NewLocal, Available: Boolean);
begin
  btnAddFiles.Visible := NewLocal;
  btnAddFiles.Enabled := Available;
  btnMetadataFill.Visible := not NewLocal;
  lblMetadataFill.Visible := not NewLocal;
  btnMetadataFill.Enabled := Available;
end;

function TframeNCWFinish.PageButtons: TWizardButtons;
begin
  Result := [wbFinish];
end;

end.
