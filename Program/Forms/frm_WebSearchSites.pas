unit frm_WebSearchSites;

interface

uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.CheckLst, unit_WebSearchSites,
  unit_ContextToolGuide;

type
  TfrmWebSearchSites = class(TForm)
  private
    FConfig: TWebSearchSites;
    FList: TCheckListBox;
    FIncludeDefault: TCheckBox;
    FEdit, FRemove: TButton;
    FToolGuide: TContextToolGuide;
    procedure AddClick(Sender: TObject);
    procedure EditClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure SelectClick(Sender: TObject);
    procedure CheckClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    constructor CreateForProfile(Owner: TComponent; const Config: TWebSearchSites);
    function Configuration: TWebSearchSites;
  end;

implementation

uses
  System.SysUtils, Vcl.Dialogs, unit_MHLTheme;

function EditWebSite(Owner: TWinControl; var Site: TWebSearchSite): Boolean;
var Dialog: TForm; Name, Address, Example: TEdit; Note: TLabel; Button: TButton; Template: string;

  function Field(const Caption, Value: string; Y: Integer): TEdit;
  var L: TLabel;
  begin
    L := TLabel.Create(Dialog);
    L.Parent := Dialog;
    L.Caption := Caption;
    L.SetBounds(12,Y,500,18);
    Result := TEdit.Create(Dialog);
    Result.Parent := Dialog;
    Result.Text := Value;
    Result.SetBounds(12,Y+19,526,25);
    L.FocusControl := Result;
  end;

begin
  Result := False;
  Dialog := TForm.CreateNew(Owner);
  try
    Dialog.Position := poOwnerFormCenter;
    Dialog.BorderStyle := bsDialog;
    Dialog.Caption := 'Сайт для поиска';
    Dialog.ClientWidth := 550;
    Dialog.ClientHeight := 256;
    Name := Field('Название сайта',Site.Name,10);
    Name.Name := 'WebSearchSiteName';
    Address := Field('Адрес страницы результатов',Site.Template,59);
    Address.Name := 'WebSearchSiteAddress';
    Address.TextHint := 'https://example.org/search?q={query}';
    Example := Field('Что искали на сайте, если в адресе ещё нет {query}','',108);
    Example.Name := 'WebSearchSiteExample';
    Example.TextHint := 'Например, авиатор';
    Note := TLabel.Create(Dialog);
    Note.Parent := Dialog;
    Note.AutoSize := False;
    Note.WordWrap := True;
    Note.SetBounds(12,162,526,44);
    Note.Caption := 'Скопируйте адрес после поиска на сайте. Можно сразу поставить {query} вместо искомого слова.';
    Button := TButton.Create(Dialog);
    Button.Parent := Dialog;
    Button.Caption := 'ОК';
    Button.Default := True;
    Button.ModalResult := mrOk;
    Button.SetBounds(354,214,87,28);
    Button := TButton.Create(Dialog);
    Button.Parent := Dialog;
    Button.Caption := 'Отмена';
    Button.Cancel := True;
    Button.ModalResult := mrCancel;
    Button.SetBounds(451,214,87,28);
    ApplyMHLControlTheme(Dialog);
    repeat
      if Dialog.ShowModal<>mrOk then Exit;
      Template := SuggestWebSearchTemplate(Address.Text,Example.Text);
      if (Trim(Name.Text)<>'') and (Template<>'') then
      begin
        Site.Name := Trim(Name.Text);
        Site.Template := Template;
        Result := True;
        Exit;
      end;
      Note.Caption := 'Укажите название и адрес HTTP или HTTPS с {query}. '+
        'Для автоматической подстановки пробное слово должно встречаться в адресе один раз.';
    until False;
  finally Dialog.Free; end;
end;

constructor TfrmWebSearchSites.CreateForProfile(Owner: TComponent; const Config: TWebSearchSites);
var Button: TButton; Note: TLabel;

  function Action(const Name, Caption: string; X,Y,Width: Integer; Click: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.Name := Name;
    Result.Caption := Caption;
    Result.SetBounds(X,Y,Width,28);
    Result.OnClick := Click;
  end;

begin
  inherited CreateNew(Owner);
  FConfig := Config;
  FConfig.Sites := Copy(Config.Sites);
  Caption := 'Сайты поиска книг';
  Position := poOwnerFormCenter;
  BorderStyle := bsDialog;
  ClientWidth := 536;
  ClientHeight := 326;
  FIncludeDefault := TCheckBox.Create(Self);
  FIncludeDefault.Parent := Self;
  FIncludeDefault.Name := 'WebSearchIncludeDefault';
  FIncludeDefault.Caption := 'Искать также через выбранный Google или Яндекс';
  FIncludeDefault.SetBounds(12,12,512,24);
  FIncludeDefault.Checked := FConfig.IncludeDefault;
  Note := TLabel.Create(Self);
  Note.Parent := Self;
  Note.AutoSize := False;
  Note.WordWrap := True;
  Note.SetBounds(12,45,512,40);
  Note.Caption := 'Отметьте сайты, которые нужно открывать из меню «Найти в интернете».';
  FList := TCheckListBox.Create(Self);
  FList.Parent := Self;
  FList.Name := 'WebSearchSiteList';
  FList.SetBounds(12,89,382,180);
  FList.OnClick := SelectClick;
  FList.OnClickCheck := CheckClick;
  FList.OnDblClick := EditClick;
  for var Site in FConfig.Sites do
    FList.Checked[FList.Items.Add(Site.Name)] := Site.Enabled;
  Action('AddWebSearchSite','Добавить…',404,89,120,AddClick);
  FEdit := Action('EditWebSearchSite','Изменить…',404,124,120,EditClick);
  FRemove := Action('RemoveWebSearchSite','Удалить',404,159,120,RemoveClick);
  FToolGuide := TContextToolGuide.CreateForTool(Self,Self,'web-search-sites','Как добавить сайт для поиска',
    'Найдите на сайте любое слово. Скопируйте адрес страницы с результатами и замените в адресе это слово на {query}.',
    'Нажмите «Добавить…» и впишите название сайта и получившийся адрес. Отметьте сайт галочкой и нажмите «Сохранить».'+
    sLineBreak+sLineBreak+'В каталоге щёлкните правой кнопкой по книге и выберите «Найти в интернете». Результаты с каждого отмеченного сайта откроются в браузере.',
    133,'site-search');
  FToolGuide.HelpButton.Name := 'WebSearchSitesHelp';
  FToolGuide.HelpButton.Anchors := [akLeft,akTop];
  FToolGuide.HelpButton.SetBounds(12,285,29,28);
  Button := Action('SaveWebSearchSites','Сохранить',320,285,101,nil);
  Button.Default := True;
  Button.ModalResult := mrOk;
  Button := Action('CancelWebSearchSites','Отмена',429,285,95,nil);
  Button.Cancel := True;
  Button.ModalResult := mrCancel;
  SelectClick(Self);
  ApplyMHLControlTheme(Self);
end;

procedure TfrmWebSearchSites.DoShow;
begin
  inherited;
  FToolGuide.FirstUse;
end;

function TfrmWebSearchSites.Configuration: TWebSearchSites;
begin
  FConfig.IncludeDefault := FIncludeDefault.Checked;
  Result := FConfig;
end;

procedure TfrmWebSearchSites.AddClick(Sender: TObject);
var Site: TWebSearchSite; Index: Integer;
begin
  Site := Default(TWebSearchSite);
  Site.Enabled := True;
  if not EditWebSite(Self,Site) then Exit;
  FConfig.Sites := FConfig.Sites+[Site];
  Index := FList.Items.Add(Site.Name);
  FList.Checked[Index] := Site.Enabled;
  FList.ItemIndex := Index;
  SelectClick(Self);
end;

procedure TfrmWebSearchSites.EditClick(Sender: TObject);
var Index: Integer; Site: TWebSearchSite;
begin
  Index := FList.ItemIndex;
  if Index<0 then Exit;
  Site := FConfig.Sites[Index];
  if EditWebSite(Self,Site) then
  begin
    FConfig.Sites[Index] := Site;
    FList.Items[Index] := Site.Name;
    FList.Checked[Index] := Site.Enabled;
  end;
end;

procedure TfrmWebSearchSites.RemoveClick(Sender: TObject);
var Index: Integer;
begin
  Index := FList.ItemIndex;
  if Index<0 then Exit;
  Delete(FConfig.Sites,Index,1);
  FList.Items.Delete(Index);
  SelectClick(Self);
end;

procedure TfrmWebSearchSites.SelectClick(Sender: TObject);
begin
  FEdit.Enabled := FList.ItemIndex>=0;
  FRemove.Enabled := FEdit.Enabled;
end;

procedure TfrmWebSearchSites.CheckClick(Sender: TObject);
begin
  for var I := 0 to FList.Count-1 do FConfig.Sites[I].Enabled := FList.Checked[I];
end;

end.
