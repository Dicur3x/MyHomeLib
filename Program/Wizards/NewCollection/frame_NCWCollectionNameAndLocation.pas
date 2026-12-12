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

unit frame_NCWCollectionNameAndLocation;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, frame_InteriorPageBase, StdCtrls, ExtCtrls, unit_StaticTip, unit_AutoCompleteEdit,
  dm_user, unit_Interfaces;

type
  TframeNCWNameAndLocation = class(TInteriorPageBase)
    Label1: TLabel;
    Panel2: TPanel;
    Label9: TLabel;
    edCollectionFile: TMHLAutoCompleteEdit;
    btnNewFile: TButton;
    Label5: TLabel;
    edCollectionRoot: TMHLAutoCompleteEdit;
    btnSelectRoot: TButton;
    Label8: TLabel;
    edCollectionName: TEdit;
    pageHint: TMHLStaticTip;
    procedure btnNewFileClick(Sender: TObject);
    procedure btnSelectRootClick(Sender: TObject);
    procedure CheckControlData(Sender: TObject);
    procedure edCollectionNameChange(Sender: TObject);
    procedure edCollectionFileChange(Sender: TObject);

  private
    FAutoInpxRoot: string;
    procedure ShowPageMessage(const Message: string; AImageIndex: Integer);
    procedure HidePageMessage;
    function IsDataValid(Sender: TObject = nil): Boolean;
    function GetCollectionDataFromINPX:boolean;
    function GetCollectionDataFromMetabib: Boolean;

  public
    function Activate(LoadData: Boolean): Boolean; override;
    function Deactivate(CheckData: Boolean): Boolean; override;
  end;

var
  frameNCWNameAndLocation: TframeNCWNameAndLocation;

implementation

uses
  System.IOUtils, System.Generics.Collections,
  unit_Helpers,
  unit_NCWParams,
  unit_Errors,
  unit_Consts,
  unit_Globals,
  unit_MHLArchiveHelpers, unit_ImportInpxThread,
  unit_MetabibReader, unit_CollectionSpace, unit_Settings;

resourcestring
rstrShowCollectionType = 'Укажите название коллекции.';
   rstrShowCollectionFile = 'Укажите файл коллекции.';
   rstrShowCollectionFolder = 'Укажите расположение папки с книгами.';
   rstrSelectFolder = 'Выберите папку с книгами';
   rstrDamagedArchive = 'Архив повреждён или имеет неправильный формат!';
   rstrInvalidFormat = 'Неправильный формат файла INPX!';

{$R *.dfm}

function SuggestInpxBooksFolder(Archive: TMHLZip; const IndexFile: string): string;
var IndexFolder, Member: string; ArchiveNames: TDictionary<string,Byte>;
  Children: TList<string>; Budget: Integer;

  procedure AddName(const Name: string);
  var Base: string;
  begin
    Base:=ChangeFileExt(Name,'');
    if (Base<>'') and (Base=ExtractFileName(Base)) and (Base=CleanFileName(Base)) then
      ArchiveNames.AddOrSetValue(UpperCase(Base),0);
  end;

  function ContainsBooks(const Folder: string; CollectChildren: Boolean): Boolean;
  var Item: TSearchRec; Path, Base: string;
  begin
    Result:=False;
    Path:=IncludeTrailingPathDelimiter(Folder);
    if System.SysUtils.FindFirst(Path+'*',faAnyFile,Item)<>0 then Exit;
    try
      repeat
        Dec(Budget);
        if Budget<=0 then Exit;
        if (Item.Name='.') or (Item.Name='..') or (Item.Attr and FILE_ATTRIBUTE_REPARSE_POINT<>0) then Continue;
        Base:=UpperCase(Item.Name);
        if Item.Attr and faDirectory<>0 then
        begin
          if IsArchiveExt(Base) then Base:=ChangeFileExt(Base,'');
          if ArchiveNames.ContainsKey(Base) then
          begin
            if ExtractedInpxFolder(Folder,Base+ZIP_EXTENSION)<>'' then Exit(True);
          end
          else if CollectChildren then Children.Add(Path+Item.Name);
        end
        else if IsArchiveExt(Base) and ArchiveNames.ContainsKey(ChangeFileExt(Base,'')) then
          Exit(True);
      until System.SysUtils.FindNext(Item)<>0;
    finally System.SysUtils.FindClose(Item); end;
  end;

begin
  Result:='';
  IndexFolder:=ExtractFileDir(TPath.GetFullPath(IndexFile));
  ArchiveNames:=TDictionary<string,Byte>.Create;
  Children:=TList<string>.Create;
  try
    // Combined catalogues group .inp members by genre. Physical names are
    // listed separately. Never let a malformed optional hint block import.
    if Archive.Find('archives.info') and (Archive.LastSize>0) and (Archive.LastSize<=1024*1024) then
      try
        for var Line in Archive.ExtractToString('archives.info').Split([#10]) do
          if IsArchiveExt(Trim(Line)) then AddName(Trim(Line));
      except
        on E:Exception do ArchiveNames.Clear;
      end;
    if ArchiveNames.Count=0 then
      for var I:=0 to Archive.FileCount-1 do
      begin
        Member:=Archive.FileNames[I];
        if SameText(ExtractFileExt(Member),INP_EXTENSION) and not SameText(Member,EXTRA_INP_FILENAME) then
          AddName(Member);
      end;
    if ArchiveNames.Count=0 then Exit;
    // One bounded directory pass instead of probing every .inp in every
    // child folder on the UI thread. The user can always pick a root.
    Budget:=16384;
    if ContainsBooks(IndexFolder,True) then Exit(IndexFolder);
    if Children.Count>256 then Exit;
    for var Folder in Children do
    begin
      if Budget<=0 then Exit('');
      if ContainsBooks(Folder,False) then
      begin
        if Result<>'' then Exit('');
        Result:=Folder;
      end;
    end;
    if Budget<=0 then Result:='';
  finally Children.Free; ArchiveNames.Free; end;
end;

function TframeNCWNameAndLocation.GetCollectionDataFromINPX: boolean;
var
  header: TINPXHeader;
  archiver: TMHLZip;
begin
  Result := False;
  archiver := nil;
  Assert(FPParams^.INPXFile <> '');

  if (FPParams^.INPXFile = '') or not (FileExists(FPParams^.INPXFile)) then
    Exit;

  try
    try
      archiver := TMHLZip.Create(FPParams^.INPXFile, True);
      if archiver.Find(COLLECTIONINFO_FILENAME) then
        header.ParseString(archiver.ExtractToString(COLLECTIONINFO_FILENAME))
      else
        raise Exception.Create(rstrInvalidFormat);

      edCollectionName.Text := header.Name;
      edCollectionFile.Text := header.FileName;
      FPParams^.CollectionCode := header.ContentType;
      if not isOnlineCollection(header.ContentType) and
        ((Trim(edCollectionRoot.Text)='') or SameText(edCollectionRoot.Text,FAutoInpxRoot)) then
      begin
        FAutoInpxRoot:=SuggestInpxBooksFolder(archiver,FPParams^.INPXFile);
        edCollectionRoot.Text:=FAutoInpxRoot;
      end;

      case FPParams^.CollectionCode of
        CT_PRIVATE_FB:
          FPParams^.CollectionType := ltUserFB;

        CT_PRIVATE_NONFB:
          FPParams^.CollectionType := ltUserAny;

        CT_EXTERNAL_LOCAL_FB:
          FPParams^.CollectionType := ltExternalLocalFB;

        CT_EXTERNAL_LOCAL_NONFB:
          FPParams^.CollectionType := ltExternalLocalAny;

        CT_EXTERNAL_ONLINE_FB:
          FPParams^.CollectionType := ltExternalOnlineFB;

        CT_EXTERNAL_ONLINE_NONFB:
          FPParams^.CollectionType := ltExternalOnlineAny;
      end;
      Result := True;
    except
      on E: Exception do
      begin
        MessageDlg(E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    FreeAndNil(archiver);
  end;
end;

function TframeNCWNameAndLocation.GetCollectionDataFromMetabib: Boolean;
var
  Reader: TMetabibReader;
  BaseName: string;
begin
  Result := False;
  Reader := nil;
  Assert(FPParams^.INPXFile <> '');

  if (FPParams^.INPXFile = '') or not (FileExists(FPParams^.INPXFile)) then
    Exit;

  try
    try
      Reader := TMetabibReader.Create(FPParams^.INPXFile);

      if Reader.LibraryName <> '' then
        edCollectionName.Text := Reader.LibraryName
      else
      begin
        BaseName := ExtractFileName(FPParams^.INPXFile);
        if SameText(ExtractFileExt(BaseName), '.zst') or SameText(ExtractFileExt(BaseName), '.gz') then
          BaseName := ChangeFileExt(BaseName, '');
        if SameText(ExtractFileExt(BaseName), '.jsonl') then
          BaseName := ChangeFileExt(BaseName, '');
        edCollectionName.Text := BaseName;
      end;

      edCollectionFile.Text := edCollectionName.Text + COLLECTION_EXTENSION;

      FPParams^.CollectionCode := CT_EXTERNAL_LOCAL_FB;
      FPParams^.CollectionType := ltExternalLocalFB;

      Result := True;
    except
      on E: Exception do
      begin
        MessageDlg(E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    FreeAndNil(Reader);
  end;
end;

procedure TframeNCWNameAndLocation.ShowPageMessage(const Message: string; AImageIndex: Integer);
begin
  pageHint.Caption := Message;
  pageHint.ImageIndex := AImageIndex;
  pageHint.Visible := True;
end;

procedure TframeNCWNameAndLocation.HidePageMessage;
var Estimate: TCollectionSpaceEstimate; Destination: string;
begin
  pageHint.Visible := False;
  if not (FPParams^.Operation in [otInpx,otInpxDownload,otMetabib]) or (FPParams^.INPXFile='') then Exit;
  Estimate:=EstimateCatalogBytes(FPParams^.INPXFile);
  Destination:=Settings.ExpandCollectionFileName(edCollectionFile.Text);
  ShowPageMessage(CollectionSpaceText(Estimate,Estimate.HighBytes,CollectionDiskFree(Destination))+#13#10+
    'Книги остаются в своей папке. Оценка приблизительная.',1);
  pageHint.Height:=MulDiv(92,CurrentPPI,96);
end;

function TframeNCWNameAndLocation.Activate(LoadData: Boolean): Boolean;
begin
  Result := True;
  if LoadData then
  begin
    if FPParams^.Operation = otInpx then
      Result := GetCollectionDataFromINPX
    else if FPParams^.Operation = otMetabib then
      Result := GetCollectionDataFromMetabib;
    IsDataValid;
  end;
end;

function TframeNCWNameAndLocation.Deactivate(CheckData: Boolean): Boolean;
begin
  FPParams^.DisplayName := edCollectionName.Text;
  FPParams^.CollectionFile := edCollectionFile.Text;
  FPParams^.CollectionRoot := edCollectionRoot.Text;

  if CheckData then
  begin
    Result := IsDataValid;
    if not Result then
      Exit;
  end;

  Result := True;
end;

procedure TframeNCWNameAndLocation.edCollectionFileChange(Sender: TObject);
begin
  CheckControlData(Sender);
end;

procedure TframeNCWNameAndLocation.edCollectionNameChange(Sender: TObject);
begin
  CheckControlData(Sender);
end;

function TframeNCWNameAndLocation.IsDataValid(Sender: TObject = nil): Boolean;
var
  strValue: string;
  SystemData: ISystemData;

  function CheckThis(Control: TObject): Boolean;
  begin
    Result := not Assigned(Sender) or (Sender = Control);
  end;

begin
  Result := False;

  SystemData := SystemDB;

  if CheckThis(edCollectionName) then
  begin
    strValue := Trim(edCollectionName.Text);
    if strValue = '' then
    begin
      ShowPageMessage(rstrShowCollectionType, 0);
      Exit;
    end;

    if SystemData.HasCollectionWithProp(PROP_DISPLAYNAME, strValue) then
    begin
      ShowPageMessage(Format(rstrCollectionAlreadyExists, [strValue]), 2);
      Exit;
    end;
  end;

  if CheckThis(edCollectionFile) then
  begin
    strValue := Trim(edCollectionFile.Text);
    if strValue = '' then
    begin
      ShowPageMessage(rstrShowCollectionFile, 0);
      Exit;
    end;

    if (FPParams^.Operation = otExisting) and not FileExists(strValue)  then
    begin
      ShowPageMessage(Format(rstrFileDoesntExists, [strValue]), 2);
      Exit;
    end;

    if SystemData.HasCollectionWithProp(PROP_DATAFILE, strValue) then
    begin
      ShowPageMessage(Format(rstrFileAlreadyExistsInDB, [strValue]), 2);
      Exit;
    end;
  end;

  if CheckThis(edCollectionRoot) then
  begin
    strValue := Trim(edCollectionRoot.Text);
    if strValue = '' then
    begin
      ShowPageMessage(rstrShowCollectionFolder, 0);
      Exit;
    end;
  end;

  HidePageMessage;

  Result := True;
end;

procedure TframeNCWNameAndLocation.btnNewFileClick(Sender: TObject);
var
  key: TMHLFileName;
  AFileName: string;
begin
  key := fnSaveCollection;
  if FPParams^.Operation = otExisting then
    key := fnOpenCollection;

  if GetFileName(key, AFileName) then
    edCollectionFile.Text := AFileName;
end;

procedure TframeNCWNameAndLocation.CheckControlData(Sender: TObject);
begin
  IsDataValid(Sender);
end;

procedure TframeNCWNameAndLocation.btnSelectRootClick(Sender: TObject);
var
  AFolder: string;
begin
  if GetFolderName(Handle, rstrSelectFolder, AFolder) then
    edCollectionRoot.Text := AFolder;
end;

end.
