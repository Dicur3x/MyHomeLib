procedure TestReaderAssociations;
var Registry:TRegistry; Root,Original,Moved,ClassRoot,ChoiceKey:string; Names:TStringList;
  Dialog:TReaderAssociationsForm;
  const FolderCommand='Directory\shell\HomeLibre.Reader.OpenComic';
    ZipCommand='SystemFileAssociations\.zip\shell\HomeLibre.Reader.OpenComic';
  function Read(const Key,Name:string):string;
  begin
    Result:='';
    if Registry.OpenKey(Key,False) then
    try if Registry.ValueExists(Name) then Result:=Registry.ReadString(Name);
    finally Registry.CloseKey; end;
  end;
  procedure Write(const Key,Name,Value:string);
  begin Require(Registry.OpenKey(Key,True),'Private registry fixture cannot be created');
    try Registry.WriteString(Name,Value); finally Registry.CloseKey; end; end;
  procedure RemoveTree(const Key:string);
  var Children:TStringList;
  begin
    Children:=TStringList.Create;
    try
      if Registry.OpenKey(Key,False) then
      begin
        try Registry.GetKeyNames(Children); finally Registry.CloseKey; end;
        for var Child in Children do RemoveTree(Key+'\'+Child);
      end;
      Registry.DeleteKey(Key);
    finally Children.Free; end;
  end;
begin
  RequireIsolatedRegression;
  Root:='Software\HomeLibreOwnedTests\Associations-'+TGUID.NewGuid.ToString;
  ClassRoot:=Root+'\Classes\'; Original:=ParamStr(0);
  ChoiceKey:=Root+'\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.epub\UserChoice';
  Moved:=Settings.AppPath+'Читалка в новой папке\HomeLibre Reader.exe';
  ForceDirectories(ExtractFilePath(Moved)); TFile.Copy(Original,Moved,False);
  Registry:=TRegistry.Create(KEY_READ or KEY_WRITE or KEY_WOW64_64KEY);
  Names:=TStringList.Create;
  try
    Registry.RootKey:=HKEY_CURRENT_USER;
    Write(ClassRoot+'.epub','','Another.Reader');
    Write(ClassRoot+'.epub\OpenWithProgids','Another.Reader','');
    Write(ChoiceKey,'Hash','Protected choice sentinel');
    Write(ChoiceKey,'ProgId','Another.Reader');
    Write(ClassRoot+'Directory\shell','','OriginalFolderAction');
    Write(ClassRoot+'.zip','','Another.Archiver');
    ConfigureReaderContextMenu(Original,True,Root);
    Require(ReaderContextMenuRegistered(Original,Root),'Folder and ZIP context commands were not registered');
    for var Verb in TArray<string>.Create(FolderCommand,ZipCommand) do
    begin
      Require((Read(ClassRoot+Verb+'\command','')='"'+Original+'" --open="%1"') and
        (Read(ClassRoot+Verb,'MultiSelectModel')='Single'),'Context command did not quote the selected path');
      Require(Registry.OpenKey(ClassRoot+Verb,False),'Context command key disappeared');
      try Require(Registry.ValueExists('NeverDefault'),'Explorer may use Read as the default verb');
      finally Registry.CloseKey; end;
    end;
    RemoveTree(ClassRoot+ZipCommand+'\command');
    Require(not ReaderContextMenuRegistered(Original,Root),'An incomplete ZIP command still appeared installed');
    ConfigureReaderContextMenu(Moved,True,Root);
    ConfigureReaderContextMenu(Original,False,Root);
    Require(ReaderContextMenuRegistered(Moved,Root) and
      (Read(ClassRoot+FolderCommand+'\command','')='"'+Moved+'" --open="%1"'),
      'Moving the reader did not repair context commands or the old copy removed them');
    ConfigureReaderContextMenu(Moved,False,Root);
    Require(not ReaderContextMenuRegistered(Moved,Root) and
      (Read(ClassRoot+FolderCommand+'\command','')='') and (Read(ClassRoot+ZipCommand+'\command','')='') and
      (Read(ClassRoot+'Directory\shell','')='OriginalFolderAction') and (Read(ClassRoot+'.zip','')='Another.Archiver'),
      'Removing context commands changed the folder or ZIP default or left a command behind');
    RegisterReaderAssociations(Original,[ragBooks,ragDocuments,ragImages,ragArchives],Root);
    Require(ReaderAssociationsRegistered(Original,Root),'Reader registration was not visible');
    for var Ext in ReaderAssociationExtensions([ragBooks,ragDocuments,ragImages,ragArchives]) do
    begin
      Require(Names.IndexOf(Ext)<0,'Duplicate supported association'); Names.Add(Ext);
      Require(Read(Root+'\HomeLibre\ReaderAssociations\Capabilities\FileAssociations',Ext)='HomeLibre.Reader.Document',
        'Supported format was not registered: '+Ext);
    end;
    Require((Names.Count>70) and (Read(ClassRoot+'.epub','')='Another.Reader') and
      (Read(ChoiceKey,'Hash')='Protected choice sentinel'),
      'Registration overwrote a default application or user choice');
    RegisterReaderAssociations(Moved,[ragBooks],Root);
    Require(ReaderAssociationsRegistered(Moved,Root) and not ReaderAssociationsRegistered(Original,Root) and
      (Read(ClassRoot+'HomeLibre.Reader.Document\shell\open\command','')='"'+Moved+'" "%1"'),
      'Portable move did not repair the Unicode/space executable command');
    Require(RegisteredReaderAssociationGroups(Root)=[ragBooks],'The saved association groups were not read back');
    Require(UnregisterReaderAssociations(Original,Root)=rarNone,'Old portable instance removed the current registration');
    Write(ClassRoot+'HomeLibre.Reader.Document\shell\open\command','','Replaced command');
    var Refused:=False;
    try UnregisterReaderAssociations(Moved,Root); except on E:ERegistryException do Refused:=True; end;
    Require(Refused and ReaderAssociationsRegistered(Moved,Root),'Unregistration removed a modified command');
    Refused:=False;
    try RegisterReaderAssociations(Moved,[ragDocuments],Root); except on E:ERegistryException do Refused:=True; end;
    Require(Refused,'Registration overwrote a modified command');
    RemoveTree(ClassRoot+'HomeLibre.Reader.Document\shell\open\command');
    RegisterReaderAssociations(Moved,[ragDocuments],Root);
    Require((Read(Root+'\HomeLibre\ReaderAssociations\Capabilities\FileAssociations','.epub')='') and
      (RegisteredReaderAssociationGroups(Root)=[ragDocuments]),
      'Changing groups kept an unwanted association');
    Write(ChoiceKey,'ProgId','HomeLibre.Reader.Document');
    Require((UnregisterReaderAssociations(Moved,Root)=rarDefaultKept) and
      (Read(ClassRoot+'HomeLibre.Reader.Document\shell\open\command','')='"'+Moved+'" "%1"') and
      (Read(ChoiceKey,'ProgId')='HomeLibre.Reader.Document') and (RegisteredReaderAssociationGroups(Root)=[]),
      'Removing the listing broke an existing Windows default');
    Write(ChoiceKey,'ProgId','Another.Reader');
    RegisterReaderAssociations(Original,[ragDocuments],Root);
    Require((UnregisterReaderAssociations(Original,Root)=rarRemoved) and not ReaderAssociationsRegistered(Original,Root) and
      (Read(ClassRoot+'HomeLibre.Reader.Document\shell\open\command','')=''),
      'Reader registration was not removed');
    Require((Read(ClassRoot+'.epub','')='Another.Reader') and
      (Read(ChoiceKey,'Hash')='Protected choice sentinel') and (Read(ChoiceKey,'ProgId')='Another.Reader'),
      'Removing registration changed somebody else''s defaults');
    Require(Registry.OpenKey(ClassRoot+'.epub\OpenWithProgids',False),'Removing reader erased Open With');
    try Require(Registry.ValueExists('Another.Reader') and not Registry.ValueExists('HomeLibre.Reader.Document'),
      'Removing reader erased another handler or left its own candidate'); finally Registry.CloseKey; end;
    Dialog:=TReaderAssociationsForm.Create(frmMain);
    try
      var Buttons:=0;
      var Checks:=0;
      for var Component in Dialog do
        if Component is TButton then
        begin
          Require(Component is TReaderPaletteButton,'Windows association button ignores the reader palette');
          Inc(Buttons);
        end
        else if Component is TCheckBox then
        begin
          Require(Component is TReaderPaletteCheckBox,'Windows association checkbox ignores the reader palette');
          Inc(Checks);
        end;
      Require((Buttons=5) and (Checks=4),'Missing Windows association controls');
      for var PPI in TArray<Integer>.Create(96,144,192,288) do
      begin
        Dialog.ScaleForPPI(PPI);
        for var Component in Dialog do
          if Component is TButton then Require((TButton(Component).Parent is TScrollBox) or
            (TButton(Component).BoundsRect.Bottom<=TButton(Component).Parent.ClientHeight),
            'Association actions clip at scaled DPI '+IntToStr(PPI));
      end;
    finally Dialog.Free; end;
    Writeln('PASS private association registration portable repair removal and defaults preservation on x86/x64');
  finally
    Registry.CloseKey; RemoveTree(Root); Registry.Free; Names.Free;
    TFile.Delete(Moved); RemoveDir(ExtractFilePath(Moved));
  end;
end;
