(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)             Nick Rymanov     nrymanov@gmail.com
  * Created               20.08.2008
  * Description
  *
  * $Id: frm_ImportProgressFormEx.pas 1167 2014-06-16 02:07:14Z koreec $
  *
  * History
  *
  ****************************************************************************** *)

unit frm_ImportProgressFormEx;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, unit_WorkerThread, frm_ImportProgressForm, StdCtrls, ComCtrls, unit_Globals,
  ExtCtrls, System.Generics.Collections, unit_BookImportScan;

type
  TImportProgressFormEx = class(TImportProgressForm)
    errorLog: TListView;
    btnSaveLog: TButton;
    btnUpdatedBooks: TButton;
    Timer: TTimer;

    procedure FormCreate(Sender: TObject);
    procedure btnSaveLogClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure TimerTimer(Sender: TObject);
  private
    FCloseOnTimer: boolean;
    FOfferUpdatedBooks: Boolean;
    FErrors: TStringList;
    FIssues: TList<TImportIssue>;
    FFullErrorLogFileName: string;
    procedure ShowIssues(Sender: TObject);
    procedure DoCloseForm(Sender: TObject);

  protected
    procedure ShowTeletype(const Msg: string; Severity: TTeletypeSeverity); override;
    procedure CloseProgress; override;

  public
    property CloseOnTimer: Boolean read FCloseOnTimer write FCloseOnTimer;
    property OfferUpdatedBooks: Boolean read FOfferUpdatedBooks write FOfferUpdatedBooks;
    property FullErrorLogFileName: string read FFullErrorLogFileName write FFullErrorLogFileName;
    procedure SaveErrorLog(AFileName: string);
  end;

var
  ImportProgressFormEx: TImportProgressFormEx;

implementation

uses
  unit_Helpers, System.IOUtils, unit_CollectionWorkerThread, unit_ImportFB2Thread, frm_ImportIssues;

resourcestring
  rstrClose = 'Закрыть';

{$R *.dfm}


procedure TImportProgressFormEx.btnSaveLogClick(Sender: TObject);
var
  FileName: string;
begin
  if GetFileName(fnSaveLog, FileName) then SaveErrorLog(FileName);
end;

procedure TImportProgressFormEx.DoCloseForm(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TImportProgressFormEx.CloseProgress;
begin
  if (FErrors.Count <> 0) or FileExists(FFullErrorLogFileName) then
    btnSaveLog.Visible := True;
  btnCancel.OnClick := DoCloseForm;
  btnCancel.Caption := rstrClose;
  if FOfferUpdatedBooks and (WorkerThread is TCollectionWorker) then
  begin
    var Update:=TCollectionWorker(WorkerThread);
    if Update.Success and Update.CommittedChanges and not Update.Canceled then
    begin
      Constraints.MinWidth:=ScaleValue(400);
      if Width<Constraints.MinWidth then Width:=Constraints.MinWidth;
      btnUpdatedBooks.Visible:=True;
    end;
  end;
  if (FIssues.Count>0) and not FOfferUpdatedBooks then
  begin
    Constraints.MinWidth := ScaleValue(400);
    if Width<Constraints.MinWidth then Width:=Constraints.MinWidth;
    btnUpdatedBooks.ModalResult := mrNone;
    btnUpdatedBooks.Caption := Format('Проблемы (%d)…',[FIssues.Count]);
    btnUpdatedBooks.OnClick := ShowIssues;
    btnUpdatedBooks.Visible := True;
  end;
  Timer.Enabled := FCloseOnTimer and (FIssues.Count=0);
end;

procedure TImportProgressFormEx.FormCreate(Sender: TObject);
begin
  inherited;
  FErrors := TStringList.Create;
  FIssues := TList<TImportIssue>.Create;
  errorLog.ShowColumnHeaders := False;
  errorLog.Clear;
  FCloseOnTimer := False;
end;

procedure TImportProgressFormEx.FormDestroy(Sender: TObject);
begin
  FIssues.Free;
  FErrors.Free;
  inherited;
end;

procedure TImportProgressFormEx.SaveErrorLog;
begin
  try
    if (FFullErrorLogFileName <> '') and FileExists(FFullErrorLogFileName) then
    begin
      if not SameFileName(ExpandFileName(AFileName), ExpandFileName(FFullErrorLogFileName)) then
        TFile.Copy(FFullErrorLogFileName, AFileName, True);
    end
    else
      FErrors.SaveToFile(AFileName, TEncoding.Unicode);
  except
    on e: Exception do
    begin
      Application.MessageBox(
        PChar(e.Message),
        PChar(Application.Title),
        MB_OK or MB_ICONERROR
        );
    end;
  end;
end;

procedure TImportProgressFormEx.ShowIssues(Sender: TObject);
begin
  ShowImportIssues(Self,'BookImportIssueReport','Предупреждения и ошибки импорта',FIssues.ToArray);
end;

procedure TImportProgressFormEx.ShowTeletype(const Msg: string; Severity: TTeletypeSeverity);
var
  item: TListItem;
begin
  item := errorLog.Items.Add;

  case Severity of
    tsInfo: item.ImageIndex := 0;
    tsWarning: item.ImageIndex := 1;
    tsError: item.ImageIndex := 2;
  end;
  item.SubItems.Add(Msg);

  var Issue: TImportIssue;
  if (Severity in [tsError,tsWarning]) and (WorkerThread is TImportLocalBookThread) then
    Issue.Path := TImportLocalBookThread(WorkerThread).CurrentSource;
  if Issue.Path<>'' then
  begin
    Issue.Reason := Msg;
    FIssues.Add(Issue);
    FErrors.Add(Issue.Path+' — '+Msg);
  end
  else
    FErrors.Add(Msg);
  errorLog.Perform(WM_KEYDOWN, VK_DOWN, 0);
end;

procedure TImportProgressFormEx.TimerTimer(Sender: TObject);
begin
  Close;
end;

end.
