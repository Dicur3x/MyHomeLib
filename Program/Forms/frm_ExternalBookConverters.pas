unit frm_ExternalBookConverters;

interface

uses Vcl.Forms, unit_ExternalBookConverters;

function EditExternalBookConverters(Owner: TForm; const FileName: string;
  var Profiles: TExternalBookConverters; var SelectedID: string): Boolean;

implementation

uses System.Classes, System.SysUtils, System.RegularExpressions, Vcl.Controls, Vcl.StdCtrls,
  Vcl.Dialogs, Vcl.ExtCtrls, unit_MHLTheme, unit_ContextToolGuide;

type
  TConverterEditor = class(TForm)
  private
    FProfile: TExternalBookConverter;
    FName, FExecutable, FInputs, FOutput, FArguments: TEdit;
    FInputFlag, FOutputFlag, FExtraArguments: TEdit;
    FBasicFields, FCommandFields: TPanel;
    FArgumentMode: TButton;
    function LoadArgumentFields(const Command: string): Boolean;
    function ArgumentsFromFields(ValidateFlags: Boolean): string;
    procedure ShowFullCommand(Value: Boolean);
    procedure ChangeArgumentMode(Sender: TObject);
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

const
  ConverterFlagName = '[-/]{1,2}[A-Za-z0-9][A-Za-z0-9_.-]*';
  ConverterFlagPrefix = '((?:'+ConverterFlagName+'(?:[:=]|[ \t]+))?)';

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
    'Для calibre выберите ebook-convert.exe, укажите, например, epub и оставьте поля флагов пустыми.'+
    sLineBreak+sLineBreak+
    'Если программа требует флаги, впишите их в два поля. Например, -i для книги и -o для результата. '+
    'Остальные настройки можно вписать в «Дополнительные параметры».'+
    sLineBreak+sLineBreak+
    'Если программе важен другой порядок аргументов, нажмите «Ввести команду целиком». '+
    'Пример команды с двумя флагами — -i {input} -o {output}. HomeLibre сама подставит оба пути.'+
    sLineBreak+sLineBreak+
    'В поле «Исходные форматы» можно указать, например, fb2, epub. Пустое поле оставляет профиль доступным для любых книг. '+
    'После сохранения выберите профиль в списке форматов «Сохранить как».',0,'');
  Result.Name:='ExternalConverterHelp';
end;

constructor TConverterEditor.CreateForProfile(Owner: TComponent; const Profile: TExternalBookConverter);
var Button: TButton;

  function Field(const Name, Caption, Value, Hint: string; X,Y,W: Integer; Container: TWinControl = nil): TEdit;
  var LabelControl: TLabel;
  begin
    if not Assigned(Container) then Container:=Self;
    LabelControl:=ConverterLabel(Self,Caption,X,Y,W,18);
    LabelControl.Parent:=Container;
    Result:=TEdit.Create(Self); Result.Parent:=Container; Result.Name:=Name;
    Result.Text:=Value; Result.TextHint:=Hint; Result.SetBounds(X,Y+19,W,25);
    LabelControl.FocusControl:=Result;
  end;

begin
  inherited CreateNew(Owner);
  FProfile:=Profile; Caption:='Профиль конвертера'; BorderStyle:=bsDialog;
  Position:=poOwnerFormCenter; Font.Name:='Segoe UI'; Font.Size:=9;
  ClientWidth:=608; ClientHeight:=358;
  FName:=Field('ConverterName','Название',Profile.Name,'Например, calibre',14,12,540);
  FExecutable:=Field('ConverterExecutable','Программа (.exe)',Profile.Executable,
    'Для calibre выберите ebook-convert.exe',14,64,465);
  Button:=DialogButton(Self,'BrowseConverter','Выбрать…',488,82,106); Button.OnClick:=Browse;
  FInputs:=Field('ConverterInputs','Исходные форматы',Profile.InputExtensions,
    'Любые, если пусто',14,116,380);
  FOutput:=Field('ConverterOutput','Формат результата',Profile.OutputExtension,'Например, epub',408,116,186);
  FBasicFields:=TPanel.Create(Self); FBasicFields.Parent:=Self; FBasicFields.BevelOuter:=bvNone;
  FBasicFields.SetBounds(14,167,580,110);
  FInputFlag:=Field('ConverterInputFlag','Флаг перед путём к книге','','Например, -i',0,0,274,FBasicFields);
  FOutputFlag:=Field('ConverterOutputFlag','Флаг перед путём к результату','','Например, -o',306,0,274,FBasicFields);
  FExtraArguments:=Field('ConverterExtraArguments','Дополнительные параметры','','Необязательно',0,47,580,FBasicFields);
  ConverterLabel(Self,'Оставьте флаги пустыми, если программе достаточно двух путей.',0,93,580,16).Parent:=FBasicFields;
  FCommandFields:=TPanel.Create(Self); FCommandFields.Parent:=Self; FCommandFields.BevelOuter:=bvNone;
  FCommandFields.SetBounds(14,167,580,110);
  FArguments:=Field('ConverterArguments','Аргументы запуска',Profile.Arguments,EXTERNAL_BOOK_DEFAULT_ARGUMENTS,0,0,580,FCommandFields);
  ConverterLabel(Self,'{input} — путь к книге, {output} — путь к результату.'+sLineBreak+
    'Пример с флагами — -i {input} -o {output}.',0,51,580,41).Parent:=FCommandFields;
  FArgumentMode:=DialogButton(Self,'ToggleConverterArguments','',14,282,224); FArgumentMode.OnClick:=ChangeArgumentMode;
  ShowFullCommand(not LoadArgumentFields(Profile.Arguments));
  Button:=DialogButton(Self,'SaveConverter','Сохранить',365,318,110); Button.Default:=True; Button.OnClick:=Save;
  Button:=DialogButton(Self,'CancelConverter','Отмена',484,318,110); Button.Cancel:=True; Button.ModalResult:=mrCancel;
  ConverterGuide(Self);
  ApplyMHLControlTheme(Self);
end;

function TConverterEditor.LoadArgumentFields(const Command: string): Boolean;
var Match: TMatch;
begin
  Match:=TRegEx.Match(Trim(Command),'^'+ConverterFlagPrefix+'(?:"\{input\}"|\{input\})[ \t]+'+
    ConverterFlagPrefix+'(?:"\{output\}"|\{output\})((?:[ \t]+.+)?)$');
  Result:=Match.Success;
  if not Result then Exit;
  FInputFlag.Text:=Trim(Match.Groups[1].Value);
  FOutputFlag.Text:=Trim(Match.Groups[2].Value);
  FExtraArguments.Text:=Trim(Match.Groups[3].Value);
end;

function TConverterEditor.ArgumentsFromFields(ValidateFlags: Boolean): string;
  function WithPath(Field: TEdit; const PathPlaceholder: string): string;
  var Flag: string;
  begin
    Flag:=Trim(Field.Text);
    if Flag='' then Exit(PathPlaceholder);
    if ValidateFlags and not TRegEx.IsMatch(Flag,'^'+ConverterFlagName+'[:=]?$') then
    begin
      Field.SetFocus;
      raise EArgumentException.Create('Введите один флаг, например -i или --input=. Для других команд выберите «Ввести команду целиком».');
    end;
    if not CharInSet(Flag[Length(Flag)],['=',':']) then Flag:=Flag+' ';
    Result:=Flag+PathPlaceholder;
  end;
begin
  Result:=Trim(WithPath(FInputFlag,'{input}')+' '+WithPath(FOutputFlag,'{output}')+' '+Trim(FExtraArguments.Text));
end;

procedure TConverterEditor.ShowFullCommand(Value: Boolean);
begin
  FBasicFields.Visible:=not Value; FCommandFields.Visible:=Value;
  if Value then FArgumentMode.Caption:='Показать отдельные поля'
  else FArgumentMode.Caption:='Ввести команду целиком';
end;

procedure TConverterEditor.ChangeArgumentMode(Sender: TObject);
begin
  try
    if FCommandFields.Visible then
    begin
      if not LoadArgumentFields(FArguments.Text) then
        raise EArgumentException.Create('Здесь нестандартная команда. Её можно редактировать целиком в текущем поле.');
      ShowFullCommand(False);
    end
    else
    begin
      FArguments.Text:=ArgumentsFromFields(False);
      ShowFullCommand(True);
    end;
  except on E:EArgumentException do MessageDlg(E.Message,mtInformation,[mbOK],0); end;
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
  FProfile.OutputExtension:=FOutput.Text;
  try
    if FCommandFields.Visible then FProfile.Arguments:=FArguments.Text
    else FProfile.Arguments:=ArgumentsFromFields(True);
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
