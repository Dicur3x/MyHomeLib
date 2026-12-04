unit frm_ExternalBookConverters;

interface

uses Vcl.Forms, unit_ExternalBookConverters;

function EditExternalBookConverters(Owner: TForm; const FileName: string;
  var Profiles: TExternalBookConverters; var SelectedID: string): Boolean;

implementation

uses System.Classes, System.SysUtils, Vcl.Controls, Vcl.StdCtrls, Vcl.Dialogs,
  unit_MHLTheme, unit_ContextToolGuide;

type
  TConverterEditor = class(TForm)
  private
    FProfile: TExternalBookConverter;
    FName, FExecutable, FInputs, FOutput, FArguments: TEdit;
    procedure Browse(Sender: TObject);
    procedure Save(Sender: TObject);
  public
    constructor CreateForProfile(Owner: TComponent; const Profile: TExternalBookConverter);
  end;

  TConverterList = class(TForm)
  private
    FProfiles: TExternalBookConverters;
    FList: TListBox;
    FEdit, FRemove: TButton;
    FGuide: TContextToolGuide;
    procedure Fill(Index: Integer);
    procedure SelectItem(Sender: TObject);
    procedure Add(Sender: TObject);
    procedure Edit(Sender: TObject);
    procedure Remove(Sender: TObject);
  protected
    procedure DoShow; override;
    procedure DoHide; override;
  public
    constructor CreateForProfiles(Owner: TComponent; const Profiles: TExternalBookConverters);
  end;

function DialogButton(Owner: TForm; const Name, Text: string; X,Y,W: Integer): TButton;
begin
  Result:=TButton.Create(Owner); Result.Parent:=Owner; Result.Name:=Name; Result.Caption:=Text;
  Result.SetBounds(X,Y,W,29);
end;

function ConverterLabel(Owner: TForm; const Text: string; X,Y,W,H: Integer): TLabel;
begin
  Result:=TLabel.Create(Owner); Result.Parent:=Owner; Result.Caption:=Text;
  Result.AutoSize:=False; Result.WordWrap:=True; Result.ShowAccelChar:=False;
  Result.SetBounds(X,Y,W,H);
end;

function ConverterGuide(Owner: TForm): TContextToolGuide;
begin
  Result:=TContextToolGuide.CreateForTool(Owner,Owner,'external-converters','Как добавить конвертер',
    'Нажмите «Добавить…» и выберите файл программы (.exe), которая умеет конвертировать через командную строку.',
    'Для calibre выберите ebook-convert.exe, укажите, например, epub и оставьте аргументы {input} {output}.'+
    sLineBreak+sLineBreak+
    'Для других программ возьмите команду из их справки. Вместо пути к книге впишите {input}, вместо пути к результату — {output}. '+
    'Если нужны флаги, добавьте их, например -i {input} -o {output}. HomeLibre сама обработает пробелы в путях.'+
    sLineBreak+sLineBreak+
    'В поле «Исходные форматы» можно указать, например, fb2, epub. Пустое поле оставляет профиль доступным для любых книг. '+
    'После сохранения выберите профиль в списке форматов «Сохранить как».',0,'');
  Result.Name:='ExternalConverterHelp';
end;

constructor TConverterEditor.CreateForProfile(Owner: TComponent; const Profile: TExternalBookConverter);
var Button: TButton;

  function Field(const Name, Caption, Value, Hint: string; X,Y,W: Integer): TEdit;
  var LabelControl: TLabel;
  begin
    LabelControl:=ConverterLabel(Self,Caption,X,Y,W,18);
    Result:=TEdit.Create(Self); Result.Parent:=Self; Result.Name:=Name;
    Result.Text:=Value; Result.TextHint:=Hint; Result.SetBounds(X,Y+19,W,25);
    LabelControl.FocusControl:=Result;
  end;

begin
  inherited CreateNew(Owner);
  FProfile:=Profile; Caption:='Профиль конвертера'; BorderStyle:=bsDialog;
  Position:=poOwnerFormCenter; Font.Name:='Segoe UI'; Font.Size:=9;
  ClientWidth:=608; ClientHeight:=310;
  FName:=Field('ConverterName','Название',Profile.Name,'Например, calibre',14,12,540);
  FExecutable:=Field('ConverterExecutable','Программа (.exe)',Profile.Executable,
    'Для calibre выберите ebook-convert.exe',14,64,465);
  Button:=DialogButton(Self,'BrowseConverter','Выбрать…',488,82,106); Button.OnClick:=Browse;
  FInputs:=Field('ConverterInputs','Исходные форматы',Profile.InputExtensions,
    'Любые, если пусто',14,116,380);
  FOutput:=Field('ConverterOutput','Формат результата',Profile.OutputExtension,'Например, epub',408,116,186);
  FArguments:=Field('ConverterArguments','Аргументы запуска',Profile.Arguments,EXTERNAL_BOOK_DEFAULT_ARGUMENTS,14,168,580);
  ConverterLabel(Self,'{input} — путь к книге, {output} — путь к результату.'+sLineBreak+
    'Можно добавить флаги из справки программы, например -i {input} -o {output}.',14,222,580,40);
  Button:=DialogButton(Self,'SaveConverter','Сохранить',365,271,110); Button.Default:=True; Button.OnClick:=Save;
  Button:=DialogButton(Self,'CancelConverter','Отмена',484,271,110); Button.Cancel:=True; Button.ModalResult:=mrCancel;
  ConverterGuide(Self);
  ApplyMHLControlTheme(Self);
end;

procedure TConverterEditor.Browse(Sender: TObject);
var Dialog: TOpenDialog;
begin
  Dialog:=TOpenDialog.Create(Self);
  try
    Dialog.Title:='Выбрать программу для конвертации';
    Dialog.Filter:='Программы (*.exe)|*.exe'; Dialog.Options:=[ofFileMustExist,ofPathMustExist,ofEnableSizing];
    if FExecutable.Text<>'' then Dialog.FileName:=FExecutable.Text;
    if Dialog.Execute then
    begin
      FExecutable.Text:=Dialog.FileName;
      if FName.Text='' then
      begin
        if SameText(ExtractFileName(Dialog.FileName),'ebook-convert.exe') then FName.Text:='calibre'
        else FName.Text:=ChangeFileExt(ExtractFileName(Dialog.FileName),'');
      end;
    end;
  finally Dialog.Free; end;
end;

procedure TConverterEditor.Save(Sender: TObject);
begin
  FProfile.Name:=FName.Text; FProfile.Executable:=FExecutable.Text; FProfile.InputExtensions:=FInputs.Text;
  FProfile.OutputExtension:=FOutput.Text; FProfile.Arguments:=FArguments.Text;
  try
    NormalizeExternalBookConverter(FProfile);
    if not FileExists(FProfile.Executable) then
      raise EFileNotFoundException.Create('Выберите установленную программу для конвертации.');
    ModalResult:=mrOk;
  except on E: Exception do MessageDlg(E.Message,mtInformation,[mbOK],0); end;
end;

constructor TConverterList.CreateForProfiles(Owner: TComponent; const Profiles: TExternalBookConverters);
var Button: TButton;
begin
  inherited CreateNew(Owner); FProfiles:=Copy(Profiles);
  Caption:='Внешние конвертеры'; BorderStyle:=bsDialog; Position:=poOwnerFormCenter;
  Font.Name:='Segoe UI'; Font.Size:=9; ClientWidth:=550; ClientHeight:=290;
  ConverterLabel(Self,'Нажмите «Добавить…». После настройки конвертер появится в списке форматов «Сохранить как».',14,12,480,36);
  FList:=TListBox.Create(Self); FList.Parent:=Self; FList.Name:='ExternalConverterList';
  FList.SetBounds(14,53,393,182); FList.OnClick:=SelectItem; FList.OnDblClick:=Edit;
  Button:=DialogButton(Self,'AddConverter','Добавить…',417,53,119); Button.OnClick:=Add;
  Button.Enabled:=Length(Profiles)<EXTERNAL_BOOK_CONVERTER_LIMIT;
  FEdit:=DialogButton(Self,'EditConverter','Изменить…',417,89,119); FEdit.OnClick:=Edit;
  FRemove:=DialogButton(Self,'RemoveConverter','Удалить',417,125,119); FRemove.OnClick:=Remove;
  Button:=DialogButton(Self,'SaveConverters','Готово',306,249,110); Button.Default:=True; Button.ModalResult:=mrOk;
  Button:=DialogButton(Self,'CancelConverters','Отмена',426,249,110); Button.Cancel:=True; Button.ModalResult:=mrCancel;
  FGuide:=ConverterGuide(Self);
  Fill(0); ApplyMHLControlTheme(Self);
end;

procedure TConverterList.DoShow;
begin
  inherited;
  FGuide.FirstUse;
end;

procedure TConverterList.DoHide;
begin
  if Assigned(FGuide) then FGuide.Hide;
  inherited;
end;

procedure TConverterList.Fill(Index: Integer);
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for var Profile in FProfiles do
      FList.Items.Add(Profile.Name+' · '+UpperCase(Profile.OutputExtension.TrimLeft(['.'])));
    if Index>=FList.Count then Index:=FList.Count-1;
    FList.ItemIndex:=Index;
  finally FList.Items.EndUpdate; end;
  TButton(FindComponent('AddConverter')).Enabled:=Length(FProfiles)<EXTERNAL_BOOK_CONVERTER_LIMIT;
  SelectItem(nil);
end;

procedure TConverterList.SelectItem(Sender: TObject);
begin
  FEdit.Enabled:=FList.ItemIndex>=0; FRemove.Enabled:=FEdit.Enabled;
end;

procedure TConverterList.Add(Sender: TObject);
var Profile: TExternalBookConverter; Dialog: TConverterEditor;
begin
  FGuide.Hide;
  Profile:=Default(TExternalBookConverter); Profile.ID:=TGUID.NewGuid.ToString;
  Profile.OutputExtension:='epub'; Profile.Arguments:=EXTERNAL_BOOK_DEFAULT_ARGUMENTS;
  Dialog:=TConverterEditor.CreateForProfile(Self,Profile);
  try
    if Dialog.ShowModal<>mrOk then Exit;
    FProfiles:=FProfiles+[Dialog.FProfile];
    Fill(High(FProfiles));
  finally Dialog.Free; end;
end;

procedure TConverterList.Edit(Sender: TObject);
var Index: Integer; Dialog: TConverterEditor;
begin
  Index:=FList.ItemIndex;
  if Index<0 then Exit;
  FGuide.Hide;
  Dialog:=TConverterEditor.CreateForProfile(Self,FProfiles[Index]);
  try
    if Dialog.ShowModal<>mrOk then Exit;
    FProfiles[Index]:=Dialog.FProfile; Fill(Index);
  finally Dialog.Free; end;
end;

procedure TConverterList.Remove(Sender: TObject);
var Index: Integer;
begin
  Index:=FList.ItemIndex;
  if Index<0 then Exit;
  Delete(FProfiles,Index,1); Fill(Index);
end;

function EditExternalBookConverters(Owner: TForm; const FileName: string;
  var Profiles: TExternalBookConverters; var SelectedID: string): Boolean;
var Revision: string; Snapshot: TExternalBookConverters; Dialog: TConverterList;
begin
  Result:=False;
  Snapshot:=LoadExternalBookConverters(FileName,Revision);
  Dialog:=TConverterList.CreateForProfiles(Owner,Snapshot);
  try
    for var Index:=0 to High(Snapshot) do
      if Snapshot[Index].ID=SelectedID then Dialog.Fill(Index);
    if Dialog.ShowModal<>mrOk then Exit;
    SaveExternalBookConverters(FileName,Revision,Dialog.FProfiles);
    Profiles:=Dialog.FProfiles; SelectedID:='';
    if Dialog.FList.ItemIndex>=0 then SelectedID:=Profiles[Dialog.FList.ItemIndex].ID;
    Result:=True;
  finally Dialog.Free; end;
end;

end.
