unit unit_BookDeletionReferences;

interface

uses unit_Interfaces, unit_ArchiveDeletionQueue, unit_Globals, System.SysUtils;

procedure CheckArchiveDeletionReferences(const User: ISystemData;
  var Tasks: TArray<TArchiveDeletionTask>; const Cancelled: TFunc<Boolean>;
  const Progress: TProc<Int64>;
  const OnConflict: TProc<TArchiveDeletionTask,string> = nil;
  IncludeMatchingRecords: Boolean = False);
procedure CheckLooseDuplicateReferences(const User: ISystemData; CollectionID: Integer;
  const Removed: TArray<TBookRecord>; const Cancelled: TFunc<Boolean>);
procedure CheckLinkedLooseReferences(const User: ISystemData; const Removed: TArray<TBookRecord>;
  const Cancelled: TFunc<Boolean> = nil);

implementation

uses Winapi.Windows, System.Classes, System.IOUtils, System.Generics.Collections, SQLiteWrap,
  unit_BookDeletionBinding, unit_BookDeletionInventory,
  unit_BookDeletionMembers, unit_ZipMemberDeletion, unit_MHLArchiveHelpers, unit_FLibraryCompat;

type
  TCheckedArchive = class
    Task: TArchiveDeletionTask;
    Binding: TBookDeletionBinding;
    Conflict: string;
    SelectedIDs: TDictionary<Integer,Byte>;
    SelectedCopies: TDictionary<string,Byte>;
    RemovedNames, ExactRemovedNames: TDictionary<string,Byte>;
    MemberIndex: TBookDeletionMemberIndex;
    MatchingRecords: TList<TBookRecord>;
    constructor Create(const Value: TArchiveDeletionTask);
    destructor Destroy; override;
    function IsSelected(CollectionID, BookID: Integer; IsCopy: Boolean; const SourceKey: string): Boolean;
    procedure LoadInventory(const Cancelled: TFunc<Boolean>; var InventoryChars: Int64);
  end;

function NormalName(const Value:string):string;
begin Result:=Value.Replace('\','/'); end;

constructor TCheckedArchive.Create(const Value:TArchiveDeletionTask);
begin
  inherited Create;
  Task:=Value; Binding:=TBookDeletionBinding.Parse(Value.CatalogueBinding);
  SelectedIDs:=TDictionary<Integer,Byte>.Create;
  RemovedNames:=TDictionary<string,Byte>.Create;
  ExactRemovedNames:=TDictionary<string,Byte>.Create;
  if Binding.RemovesCopies then
  begin
    SelectedCopies:=TDictionary<string,Byte>.Create;
    for var Key in Binding.SourceKeys do SelectedCopies.Add(Key,0);
  end
  else
    for var Book in Binding.ExpectedBooks do SelectedIDs.Add(Book.BookKey.BookID,0);
  // Protect other records even when their reader can find the member by case.
  for var Name in Task.Members do
  begin
    RemovedNames.AddOrSetValue(LowerCase(NormalName(Name)),0);
    ExactRemovedNames.AddOrSetValue(NormalName(Name),0);
  end;
end;

destructor TCheckedArchive.Destroy;
begin
  MatchingRecords.Free; ExactRemovedNames.Free;
  MemberIndex.Free; RemovedNames.Free; SelectedCopies.Free; SelectedIDs.Free;
  inherited;
end;

function TCheckedArchive.IsSelected(CollectionID, BookID: Integer; IsCopy: Boolean;
  const SourceKey: string): Boolean;
begin
  if CollectionID<>Binding.CollectionID then Exit(False);
  if Assigned(SelectedCopies) then Exit(IsCopy and SelectedCopies.ContainsKey(SourceKey));
  Result:=SelectedIDs.ContainsKey(BookID);
end;

procedure TCheckedArchive.LoadInventory(const Cancelled:TFunc<Boolean>; var InventoryChars:Int64);
var Inventory: TBookDeletionArchiveInventory;
begin
  if Assigned(MemberIndex) then Exit;
  Inventory:=ReadBookDeletionArchiveInventory(Task.Archive,Task.SourceIdentity,Cancelled);
  for var I:=0 to High(Inventory.Names) do
  begin
    Inc(InventoryChars,Length(Inventory.Names[I]));
    if Inventory.UnflaggedUtf8Names<>nil then
      Inc(InventoryChars,Length(Inventory.UnflaggedUtf8Names[I]));
    if InventoryChars>8*1024*1024 then
      raise EReadError.Create('Слишком много имён в выбранных архивах. Удалите книги меньшими группами.');
  end;
  MemberIndex:=TBookDeletionMemberIndex.Create(Inventory.Names,Inventory.UnflaggedUtf8Names);
end;

function SourceKey(const Path: string; ArchiveLocator: Boolean = False): string;
begin
  try Result:=Copy(ArchiveDeletionSourceIdentity(Path),1,25);
  except
    on E:EOSError do
    begin
      if E.ErrorCode in [ERROR_FILE_NOT_FOUND,ERROR_PATH_NOT_FOUND,ERROR_NOT_READY] then Exit('');
      // A stale archive locator can name a directory after extraction.
      // Windows denies opening it as a file. Such a directory cannot be an
      // alias for the selected archive. Keep real file/ACL errors fatal.
      if ArchiveLocator and (E.ErrorCode=ERROR_ACCESS_DENIED) then
      begin
        var Attr:=GetFileAttributes(PChar(DeletionNativePath(Path)));
        if (Attr<>INVALID_FILE_ATTRIBUTES) and
          (Attr and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)=FILE_ATTRIBUTE_DIRECTORY) then Exit('');
      end;
      raise;
    end;
  end;
end;

procedure CheckLinkedLooseReferences(const User: ISystemData; const Removed: TArray<TBookRecord>;
  const Cancelled: TFunc<Boolean>);
const LinkFilter = ' WHERE (LibID>=''local:link:'' AND LibID<''local:link;'') OR '+
    '(LibID>=''merged:'' AND LibID<''merged;'' AND LibID GLOB ''merged:*:local:link:*'')';
var Paths: TDictionary<string, string>; Sources: TDictionary<string, Byte>;
  Collections: ICollectionInfoIterator;
  Info: TCollectionInfo; LoadedSources: Boolean;

  procedure CheckRows(Database: TSQLiteDatabase; const TableName: string);
  var Query: TSQLiteQuery; Book: TBookRecord; Path, Identity: string;
  begin
    Query:=Database.NewQuery('SELECT LibID,Folder,FileName,Ext FROM '+TableName+LinkFilter);
    try
      Query.Open;
      while not Query.Eof do
      begin
        if Assigned(Cancelled) and Cancelled() then Abort;
        Book:=Default(TBookRecord);
        Book.LibID:=Query.FieldAsString(0); Book.Folder:=Query.FieldAsString(1);
        Book.FileName:=Query.FieldAsString(2); Book.FileExt:=Query.FieldAsString(3);
        if Book.IsLinkedSource then
        begin
          Path:=ExpandFileName(Book.GetBookFileName);
          if Paths.ContainsKey(LowerCase(Path)) then
            raise EInOutError.CreateFmt('Исходный файл используется записью-ссылкой: %s. Удаление не началось.',[Path]);
          if not LoadedSources then
          begin
            for var Candidate in Paths.Values do
            begin
              if Assigned(Cancelled) and Cancelled() then Abort;
              Identity:=SourceKey(Candidate);
              if Identity<>'' then Sources.AddOrSetValue(Identity,0);
            end;
            LoadedSources:=True;
          end;
          if (Sources.Count>0) and Sources.ContainsKey(SourceKey(Path)) then
            raise EInOutError.CreateFmt('На тот же файл указывает запись-ссылка: %s. Удаление не началось.',[Path]);
        end;
        Query.Next;
      end;
    finally Query.Free; end;
  end;

begin
  Paths:=TDictionary<string,string>.Create;
  Sources:=TDictionary<string,Byte>.Create;
  try
    for var Book in Removed do
      if not Book.IsLinkedSource then
      begin
        var Path:=ExpandFileName(Book.GetBookFileName);
        if not IsArchiveExt(Path) then Paths.AddOrSetValue(LowerCase(Path),Path);
      end;
    if Paths.Count=0 then Exit;
    LoadedSources:=False;
    Collections:=User.GetCollectionInfoIterator;
    while Collections.Next(Info) do
    begin
      if Assigned(Cancelled) and Cancelled() then Abort;
      if not FileExists(Info.DBFileName) then Continue;
      var DB:=TSQLiteDatabase.CreateReadOnly(Info.DBFileName);
      try
        CheckRows(DB,'Books');
        if DB.QuerySingleInt('SELECT COUNT(*) FROM sqlite_master WHERE type=''table'' AND name=''CatalogBookCopies''')>0 then
          CheckRows(DB,'CatalogBookCopies');
      finally DB.Free; end;
    end;
  finally Sources.Free; Paths.Free; end;
end;

procedure CheckLooseDuplicateReferences(const User: ISystemData; CollectionID: Integer;
  const Removed: TArray<TBookRecord>; const Cancelled: TFunc<Boolean>);
var Names, Sources: TDictionary<string,Byte>; Selected: TDictionary<Integer,Byte>;
  Collections: ICollectionInfoIterator; Info: TCollectionInfo;

  procedure CheckRows(DB: TSQLiteDatabase; const SQL: string; HasRoot: Boolean);
  var Query: TSQLiteQuery; Book: TBookRecord;
  begin
    Book:=Default(TBookRecord);
    Query:=DB.NewQuery(SQL);
    try
      Query.Open;
      while not Query.Eof do
      begin
        if Assigned(Cancelled) and Cancelled() then Abort;
        Book.FileName:=Query.FieldAsString(2);
        Book.FileExt:=Query.FieldAsString(3);
        // A private loose source cannot have a second filename. Only probe
        // registered records whose final filename can refer to our file.
        if Names.ContainsKey(UpperCase(ExtractFileName(Book.FileName+Book.FileExt))) and
          ((Info.ID<>CollectionID) or not Selected.ContainsKey(Query.FieldAsInt(0))) then
        begin
          Book.Folder:=Query.FieldAsString(1);
          if HasRoot then Book.CollectionRoot:=Query.FieldAsString(4) else Book.CollectionRoot:=Info.GetRootPath;
          if not IsArchiveExt(Book.GetBookFileName(TPath.Combine(Book.CollectionRoot,Book.Folder))) then
          begin
            var Path:=Book.GetBookFileName;
            if Sources.ContainsKey(SourceKey(Path)) then
              raise EInOutError.CreateFmt('Файл нужен другой записи: %s. Удаление не началось.',[Path]);
          end;
        end;
        Query.Next;
      end;
    finally Query.Free; end;
  end;

begin
  Names:=TDictionary<string,Byte>.Create;
  Sources:=TDictionary<string,Byte>.Create;
  Selected:=TDictionary<Integer,Byte>.Create;
  try
    for var Book in Removed do
    begin
      Selected.Add(Book.BookKey.BookID,0);
      var Path:=Book.GetBookFileName;
      if IsArchiveExt(Path) then Continue;
      var Key:=SourceKey(Path);
      if Key='' then raise EReadError.CreateFmt('Файл удаляемой копии недоступен: %s.',[Path]);
      Sources.AddOrSetValue(Key,0);
      Names.AddOrSetValue(UpperCase(ExtractFileName(Path)),0);
    end;
    if Names.Count=0 then Exit;
    Collections:=User.GetCollectionInfoIterator;
    while Collections.Next(Info) do
    begin
      if Assigned(Cancelled) and Cancelled() then Abort;
      if not FileExists(Info.DBFileName) then Continue;
      var DB:=TSQLiteDatabase.CreateReadOnly(Info.DBFileName);
      try
        CheckRows(DB,'SELECT BookID,Folder,FileName,Ext FROM Books',False);
        if DB.QuerySingleInt('SELECT COUNT(*) FROM sqlite_master WHERE type=''table'' AND name=''CatalogBookCopies''')>0 then
          CheckRows(DB,'SELECT BookID,Folder,FileName,Ext,Root FROM CatalogBookCopies',True);
      finally DB.Free; end;
    end;
  finally Selected.Free; Sources.Free; Names.Free; end;
end;

procedure CheckArchiveDeletionReferences(const User:ISystemData;
  var Tasks:TArray<TArchiveDeletionTask>; const Cancelled:TFunc<Boolean>; const Progress:TProc<Int64>;
  const OnConflict:TProc<TArchiveDeletionTask,string>; IncludeMatchingRecords:Boolean);
var Targets:TObjectDictionary<string,TCheckedArchive>; Paths:TDictionary<string,string>;
  ImageOwners:TDictionary<string,string>; LooseNames:TDictionary<string,Byte>;
  Collections:ICollectionInfoIterator; Info:TCollectionInfo; InventoryChars, CheckedRows:Int64;

  procedure CheckPictureOwners(const Path,Key:string);
  begin
    if ImageOwners.Count=0 then Exit;
    if ImageOwners.ContainsKey(Key) then ImageOwners[Key]:='';
    if (Key='') or not IsSevenZipArchive(Path) then Exit;
    for var ImagePath in FLibraryImageSourceFiles(Path) do
      if ImagePath<>'' then
      begin
        var ImageKey:string;
        try ImageKey:=SourceKey(ImagePath);
        except
          on E:Exception do
          begin
            // The original book can still be removed. Keep every optional
            // companion if the comparison cannot rule out a shared source.
            ImageOwners.Clear; Exit;
          end;
        end;
        var Owner:string;
        if ImageOwners.TryGetValue(ImageKey,Owner) and (Owner<>Key) then ImageOwners[ImageKey]:='';
      end;
  end;

  procedure CheckRows(Database:TSQLiteDatabase; const SQL,DefaultRoot:string; CID:Integer; HasRoot:Boolean);
  var Query:TSQLiteQuery; Book:TBookRecord; Path,Key,LastFolder,LastRoot,LastKey,CopyKey,Actual:string;
    Format:TBookFormat; Target:TCheckedArchive;
    CachedFolder,MatchesCachedFolder,LastWasLink,IsLink,WholeSource,Descriptor,Resolved,ExactRemoved:Boolean;
    BookID: Integer;
  begin
    Book:=Default(TBookRecord);
    CachedFolder:=False; LastWasLink:=False; LastKey:='';
    Query:=Database.NewQuery(SQL);
    try
      Query.Open;
      while not Query.Eof do
      begin
        if Assigned(Cancelled) and Cancelled() then Abort;
        Inc(CheckedRows);
        if Assigned(Progress) and (CheckedRows mod 4096=0) then Progress(CheckedRows);
        Book.Folder:=Query.FieldAsString(1);
        Book.LibID:=Query.FieldAsString(4);
        if HasRoot then Book.CollectionRoot:=Query.FieldAsString(5)
        else Book.CollectionRoot:=DefaultRoot;
        IsLink:=Book.IsLinkedSource;
        MatchesCachedFolder:=CachedFolder and (LastWasLink=IsLink) and (LastFolder=Book.Folder) and
          (LastRoot=Book.CollectionRoot);
        if MatchesCachedFolder then
        begin
          // Once the folder is known to be a shared archive, the member's
          // filename and extension cannot change its container or resolver.
          Key:=LastKey; WholeSource:=False; Descriptor:=False;
        end
        else
        begin
          Book.FileName:=Query.FieldAsString(2); Book.FileExt:=Query.FieldAsString(3);
          var Container:=TPath.Combine(Book.CollectionRoot,Book.Folder);
          Format:=Book.GetBookFormat(Container);
          Descriptor:=Format=bfFbd;
          WholeSource:=((Format=bfRaw) and IsArchiveExt(Book.FileExt)) or
            ((Format in [bfRaw,bfFb2]) and (IsLink or
              ((LooseNames.Count>0) and LooseNames.ContainsKey(UpperCase(ExtractFileName(Book.FileName+Book.FileExt))))));
          if not WholeSource and not (Format in [bfFb2Archive,bfRawArchive,bfFbd]) then
          begin
            Query.Next;
            Continue;
          end;
          Path:=ExpandFileName(Book.GetBookFileName);
          if not Paths.TryGetValue(Path,Key) then
          begin
            Key:=SourceKey(Path,Format in [bfFb2Archive,bfRawArchive]);
            CheckPictureOwners(Path,Key);
            // Cache each distinct source, not each row in a large catalogue.
            if Paths.Count<65536 then Paths.Add(Path,Key);
          end;
          if not WholeSource and not Descriptor then
          begin
            CachedFolder:=True; LastWasLink:=IsLink; LastFolder:=Book.Folder;
            LastRoot:=Book.CollectionRoot; LastKey:=Key;
          end;
        end;
        if Targets.TryGetValue(Key,Target) and (Target.Conflict='') then
        begin
          BookID:=Query.FieldAsInt(0);
          if HasRoot then CopyKey:=Query.FieldAsString(6);
          if not IsLink and Target.IsSelected(CID,BookID,HasRoot,CopyKey) then
          begin
            Query.Next;
            Continue;
          end;
          // Other rows in a known archive need member names only if the
          // archive is about to change and the row is not being removed.
          if MatchesCachedFolder then
          begin
            Book.FileName:=Query.FieldAsString(2); Book.FileExt:=Query.FieldAsString(3);
          end;
          Resolved:=False;
          if not WholeSource and not Target.Task.WholeSource and not Descriptor then
          begin
            Target.LoadInventory(Cancelled,InventoryChars);
            Resolved:=Target.MemberIndex.TryResolveBookName(Book,Actual);
          end;
          if not Resolved or Target.RemovedNames.ContainsKey(LowerCase(NormalName(Actual))) then
          begin
            // Only a proved full path in the current catalogue can join its receipt.
            ExactRemoved:=Resolved and Target.ExactRemovedNames.ContainsKey(NormalName(Actual));
            if IncludeMatchingRecords and Target.Binding.RemoveRecords and
              (CID=Target.Binding.CollectionID) and isLocalCollection(Info.CollectionType) and
              not (HasRoot or IsLink or WholeSource or Target.Task.WholeSource or Descriptor) and
              ExactRemoved and (Query.FieldAsInt(6)=0) then
            begin
              if not Assigned(Target.MatchingRecords) then Target.MatchingRecords:=TList<TBookRecord>.Create;
              Book.BookKey:=CreateBookKey(BookID,CID);
              Book.InsideNo:=Query.FieldAsInt(5);
              Target.MatchingRecords.Add(Book);
            end
            else
            begin
              if ExactRemoved and (CID<>Target.Binding.CollectionID) then
                Target.Conflict:='На этот файл указывает запись в коллекции «'+Info.DisplayName+'».'
              else if not Resolved and not (WholeSource or Target.Task.WholeSource or Descriptor) then
                Target.Conflict:='Не удалось однозначно определить файл другой записи в архиве: '+
                  Book.FileName+Book.FileExt+'.'
              else
                Target.Conflict:='Файл используется другой записью.';
              if not Assigned(OnConflict) then
                raise EInOutError.Create(ExtractFileName(Target.Task.Archive)+' — '+Target.Conflict);
            end;
          end;
        end;
        Query.Next;
      end;
    finally Query.Free; end;
  end;


  procedure CheckIndexedRows(Database:TSQLiteDatabase; const TableName,SQL,DefaultRoot:string;
    CID:Integer; HasRoot:Boolean);
  var Folders:TSQLiteQuery; Book:TBookRecord; Root,Path,Key,Filter:string;
  begin
    // Old/foreign catalogues stay read-only and use the complete check. Never
    // run one unindexed table scan for every distinct container.
    var IndexName:='IXBooks_DeletionFolder';
    if HasRoot then IndexName:='IXCatalogBookCopies_DeletionFolder';
    if Database.QuerySingleInt('SELECT count(*) FROM sqlite_master WHERE type=''index'' AND name=?',
      [IndexName])=0 then
    begin CheckRows(Database,SQL,DefaultRoot,CID,HasRoot); Exit; end;
    if HasRoot then Folders:=Database.NewQuery('SELECT DISTINCT Root,Folder FROM '+TableName)
    else Folders:=Database.NewQuery('SELECT DISTINCT Folder FROM '+TableName);
    try
      Folders.Open;
      while not Folders.Eof do
      begin
        if Assigned(Cancelled) and Cancelled() then Abort;
        Book:=Default(TBookRecord); Root:=DefaultRoot;
        if HasRoot then Root:=Folders.FieldAsString(0);
        Book.CollectionRoot:=Root; Book.FileExt:='.unknown';
        Book.Folder:=Folders.FieldAsString(Ord(HasRoot));
        // Archive folders resolve independently of each member filename and
        // LibID, including legacy .zip names whose actual container is .7z.
        // Non-archive folders retain the full descriptor/link/loose-file check.
        var Inspect:=True;
        if IsArchiveExt(TPath.Combine(Root,Book.Folder)) then
        begin
          Path:=ExpandFileName(Book.GetBookFileName);
          if not Paths.TryGetValue(Path,Key) then
          begin
            Key:=SourceKey(Path,True); CheckPictureOwners(Path,Key);
            if Paths.Count<65536 then Paths.Add(Path,Key);
          end;
          Inspect:=Targets.ContainsKey(Key);
        end;
        if Inspect then
        begin
          if Folders.FieldIsNull(Ord(HasRoot)) then Filter:='Folder IS NULL'
          else Filter:='Folder='+QuotedStr(Book.Folder);
          if HasRoot then
            if Folders.FieldIsNull(0) then Filter:=Filter+' AND Root IS NULL'
            else Filter:=Filter+' AND Root='+QuotedStr(Root);
          CheckRows(Database,SQL+' WHERE '+Filter,DefaultRoot,CID,HasRoot);
        end;
        Folders.Next;
      end;
    finally Folders.Free; end;
  end;

begin
  if Length(Tasks)=0 then Exit;
  Targets:=TObjectDictionary<string,TCheckedArchive>.Create([doOwnsValues]);
  Paths:=TDictionary<string,string>.Create;
  ImageOwners:=TDictionary<string,string>.Create;
  LooseNames:=TDictionary<string,Byte>.Create;
  InventoryChars:=0;
  CheckedRows:=0;
  try
    for var Task in Tasks do
    begin
      Targets.Add(Copy(Task.SourceIdentity,1,25),TCheckedArchive.Create(Task));
      if Task.WholeSource and not IsArchiveExt(Task.Archive) then
        LooseNames.AddOrSetValue(UpperCase(ExtractFileName(Task.Archive)),0);
      for var Image in Task.Companions do
      begin
        var ImageKey:=Copy(Image.SourceIdentity,1,25);
        // The same physical companion appearing twice is ambiguous, even
        // when both primary archives are part of this deletion batch.
        if ImageOwners.ContainsKey(ImageKey) then ImageOwners[ImageKey]:=''
        else ImageOwners.Add(ImageKey,Copy(Task.SourceIdentity,1,25));
      end;
    end;
    Collections:=User.GetCollectionInfoIterator;
    while Collections.Next(Info) do
    begin
      if Assigned(Cancelled) and Cancelled() then Abort;
      if not FileExists(Info.DBFileName) then Continue;
      // Read only source fields. Do not load the book lists, alter another
      // collection's schema or read any book payload while finding references.
      var DB:=TSQLiteDatabase.CreateReadOnly(Info.DBFileName);
      try
        DB.Start;
        var HasCopies:=DB.QuerySingleInt(
          'SELECT COUNT(*) FROM sqlite_master WHERE type=''table'' AND name=''CatalogBookCopies''')>0;
        var CopiesColumn: string:='0';
        if IncludeMatchingRecords and HasCopies then
          CopiesColumn:='EXISTS(SELECT 1 FROM CatalogBookCopies WHERE CatalogBookCopies.BookID=Books.BookID)';
        CheckIndexedRows(DB,'Books','SELECT BookID,Folder,FileName,Ext,LibID,InsideNo,'+CopiesColumn+' FROM Books',
          Info.GetRootPath,Info.ID,False);
        if HasCopies then
          CheckIndexedRows(DB,'CatalogBookCopies','SELECT BookID,Folder,FileName,Ext,LibID,Root,SourceKey FROM CatalogBookCopies',
            '',Info.ID,True);
      finally DB.Free; end;
    end;
    if Assigned(Progress) then Progress(CheckedRows);
    var RetainedTasks:=0;
    for var I:=0 to High(Tasks) do
    begin
      var Task:=Tasks[I];
      var Target:=Targets[Copy(Task.SourceIdentity,1,25)];
      if Target.Conflict<>'' then
      begin
        OnConflict(Task,Target.Conflict);
        Continue;
      end;
      if Assigned(Target.MatchingRecords) then
      begin
        var Books: TArray<TBookRecord>:=Target.Binding.ExpectedBooks;
        Books:=Books+Target.MatchingRecords.ToArray;
        Task.CatalogueBinding:=TBookDeletionBinding.Capture(
          User.GetCollectionInfo(Target.Binding.CollectionID),Books,True).ToJSON;
        Task.AdditionalRecords:=Target.MatchingRecords.Count;
      end;
      var Count:=0;
      for var Image in Task.Companions do
      begin
        var Owner:string;
        if not ImageOwners.TryGetValue(Copy(Image.SourceIdentity,1,25),Owner) or (Owner='') then Continue;
        Task.Companions[Count]:=Image; Inc(Count);
      end;
      SetLength(Task.Companions,Count);
      Tasks[RetainedTasks]:=Task;
      Inc(RetainedTasks);
    end;
    SetLength(Tasks,RetainedTasks);
  finally LooseNames.Free; ImageOwners.Free; Paths.Free; Targets.Free; end;
end;

end.
