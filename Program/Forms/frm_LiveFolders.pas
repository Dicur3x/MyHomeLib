{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit frm_LiveFolders;

interface

uses
  System.Classes, Vcl.Forms, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.ExtCtrls,
  unit_Globals, unit_LiveFolders, unit_ContextToolGuide;

type
  TfrmLiveFolders = class(TForm)
  private
    FCollection: TCollectionInfo;
    FMonitor: TLiveFolderMonitor;
    FFolders: TListView;
    FRemove: TButton;
    FToolGuide: TContextToolGuide;
    procedure UpdateRows;
    procedure AddFolder(Sender: TObject);
    procedure RemoveFolder(Sender: TObject);
    procedure SelectionChanged(Sender: TObject; Item: TListItem; Change: TItemChange);
    procedure RefreshStatus(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    constructor CreateForCollection(Owner: TComponent; const Collection: TCollectionInfo;
      Monitor: TLiveFolderMonitor);
  end;

implementation

uses
  System.SysUtils, Vcl.Controls, Vcl.Dialogs, unit_HelpTopics;

constructor TfrmLiveFolders.CreateForCollection(Owner: TComponent;
  const Collection: TCollectionInfo; Monitor: TLiveFolderMonitor);
var Intro: TLabel; Actions: TPanel; Button: TButton; Column: TListColumn; Timer: TTimer;
begin
  inherited CreateNew(Owner);
  FCollection := Collection;
  FMonitor := Monitor;
  Caption := 'Живые папки — ' + Collection.DisplayName;
  Position := poMainFormCenter;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  ClientWidth := 750;
  ClientHeight := 300;
  Constraints.MinWidth := 560;
  Constraints.MinHeight := 230;
  Padding.SetBounds(10,8,10,8);

  Intro := TLabel.Create(Self);
  Intro.Parent := Self;
  Intro.Align := alTop;
  Intro.AutoSize := False;
  Intro.Height := 40;
  Intro.WordWrap := True;
  Intro.Caption := 'HomeLibre добавляет книги из этих папок и их подпапок. '+
    'Файлы остаются на диске, а записи сохраняются при отключении диска.';

  Actions := TPanel.Create(Self);
  Actions.Parent := Self;
  Actions.Align := alBottom;
  Actions.BevelOuter := bvNone;
  Actions.Height := 42;
  Button := TButton.Create(Self);
  Button.Parent := Actions;
  Button.Name := 'AddLiveFolder';
  Button.Caption := 'Добавить папку…';
  Button.SetBounds(0,9,125,28);
  Button.OnClick := AddFolder;
  FRemove := TButton.Create(Self);
  FRemove.Parent := Actions;
  FRemove.Name := 'RemoveLiveFolder';
  FRemove.Caption := 'Прекратить наблюдение';
  FRemove.SetBounds(133,9,170,28);
  FRemove.OnClick := RemoveFolder;
  Button := TButton.Create(Self);
  Button.Parent := Actions;
  Button.Caption := 'Закрыть';
  Button.SetBounds(ClientWidth-110,9,90,28);
  Button.Anchors := [akTop,akRight];
  Button.Cancel := True;
  Button.ModalResult := mrClose;
  FToolGuide := TContextToolGuide.CreateForTool(Self,Actions,'live-folders','Как работают живые папки',
    'Нажмите «Добавить папку…» и укажите, где лежат книги. Пока HomeLibre открыт, он проверяет папку и её подпапки.',
    'Книги добавляются в каталог, а сами файлы остаются в исходной папке. Если отключить диск, HomeLibre продолжит проверку, когда диск снова появится.'+
    sLineBreak+sLineBreak+'Чтобы подключить библиотеку calibre, выберите папку с metadata.db. HomeLibre возьмёт сведения из metadata.opf или, если его нет, из базы calibre. Изменения в metadata.opf попадут в каталог при следующей проверке.'+
    sLineBreak+sLineBreak+'«Прекратить наблюдение» отключает проверку выбранной папки. Уже добавленные книги остаются в каталоге.',
    HELP_ADD_BOOKS,'live-folders');
  FToolGuide.HelpButton.Anchors := [akLeft,akTop];
  FToolGuide.HelpButton.SetBounds(311,9,28,28);

  FFolders := TListView.Create(Self);
  FFolders.Parent := Self;
  FFolders.Name := 'LiveFolderList';
  FFolders.Align := alClient;
  FFolders.ViewStyle := vsReport;
  FFolders.ReadOnly := True;
  FFolders.RowSelect := True;
  FFolders.HideSelection := False;
  FFolders.OnChange := SelectionChanged;
  Column := FFolders.Columns.Add;
  Column.Caption := 'Папка';
  Column.Width := 390;
  Column := FFolders.Columns.Add;
  Column.Caption := 'Состояние';
  Column.Width := 310;
  UpdateRows;

  Timer := TTimer.Create(Self);
  Timer.Interval := 1000;
  Timer.OnTimer := RefreshStatus;
end;

procedure TfrmLiveFolders.DoShow;
begin
  inherited;
  FToolGuide.FirstUse;
end;

procedure TfrmLiveFolders.UpdateRows;
begin
  FFolders.Items.BeginUpdate;
  try
    FFolders.Items.Clear;
    for var Watch in FMonitor.Store.Watches do
      if LiveFolderMatches(Watch,FCollection) then
      begin
        var Item := FFolders.Items.Add;
        Item.Caption := Watch.Root;
        Item.Data := Pointer(NativeInt(Watch.ID));
        Item.SubItems.Add(FMonitor.Status(Watch.ID));
      end;
  finally
    FFolders.Items.EndUpdate;
  end;
  FRemove.Enabled := Assigned(FFolders.Selected);
end;

procedure TfrmLiveFolders.AddFolder(Sender: TObject);
var Picker: TFileOpenDialog;
begin
  Picker := TFileOpenDialog.Create(Self);
  try
    Picker.Title := 'Выберите папку с книгами для наблюдения';
    Picker.Options := [fdoPickFolders, fdoPathMustExist, fdoForceFileSystem, fdoNoChangeDir];
    if not Picker.Execute(Handle) then Exit;
    try
      FMonitor.Store.Add(FCollection,Picker.FileName);
      FMonitor.Reload;
      UpdateRows;
    except
      on E: Exception do MessageDlg(E.Message,mtWarning,[mbOK],0);
    end;
  finally
    Picker.Free;
  end;
end;

procedure TfrmLiveFolders.RemoveFolder(Sender: TObject);
begin
  if not Assigned(FFolders.Selected) then Exit;
  try
    FMonitor.Store.Remove(NativeInt(FFolders.Selected.Data));
    FMonitor.Reload;
    UpdateRows;
  except
    on E: Exception do MessageDlg(E.Message,mtWarning,[mbOK],0);
  end;
end;

procedure TfrmLiveFolders.SelectionChanged(Sender: TObject; Item: TListItem; Change: TItemChange);
begin
  FRemove.Enabled := Assigned(FFolders.Selected);
end;

procedure TfrmLiveFolders.RefreshStatus(Sender: TObject);
begin
  for var Item in FFolders.Items do
    if Item.SubItems.Count>0 then Item.SubItems[0] := FMonitor.Status(NativeInt(Item.Data));
end;

end.
