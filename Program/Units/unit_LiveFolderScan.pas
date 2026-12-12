{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_LiveFolderScan;

interface

uses System.SysUtils, Winapi.Windows;

type
  TLiveFolderFile = record
    Path, Identity, Revision, MetadataRevision: string;
    PendingArchiveMembers: TArray<string>;
    Ready: Boolean;
  end;

  TLiveFolderSnapshot = record
    Complete: Boolean;
    RootIdentity: string;
    Files: TArray<TLiveFolderFile>;
  end;

  TLiveFolderChange = record
    Source: TLiveFolderFile;
    PreviousPath: string; // Empty for a new file. No action removes a file or a record.
    AlreadyTracked, MetadataChanged, ArchiveChanged: Boolean;
  end;

function ScanLiveFolder(const Root: string; const SupportsFile: TFunc<string,Boolean>;
  const Canceled: TFunc<Boolean> = nil; const MetadataName: string = '';
  const SupportsDirectory: TFunc<string,Boolean> = nil;
  const VisitFile: TProc<string,Int64> = nil;
  const OnDirectoryError: TProc<string> = nil): TLiveFolderSnapshot;
function LiveFolderRootIdentity(const Root: string): string;
function HoldLiveFolderFile(const Expected: TLiveFolderFile): THandle;
function PlanLiveFolderChanges(const Previous, Current: TLiveFolderSnapshot;
  const Tracked: TArray<TLiveFolderFile>): TArray<TLiveFolderChange>;

implementation

uses
  System.IOUtils, System.Generics.Collections, unit_ZipMemberDeletion;

type
  TLiveFileMatch = record
    Path: string;
    Count: Integer;
  end;

function PathKey(const Path: string): string;
begin
  Result := Path.ToUpperInvariant;
end;

function HandleIdentity(const Info: TByHandleFileInformation): string;
begin
  Result := IntToHex(Info.dwVolumeSerialNumber,8) + ':' +
    IntToHex(Info.nFileIndexHigh,8) + IntToHex(Info.nFileIndexLow,8) + ':' +
    IntToHex(Info.ftCreationTime.dwHighDateTime,8) + IntToHex(Info.ftCreationTime.dwLowDateTime,8);
end;

function LiveFolderRootIdentity(const Root: string): string;
var Handle: THandle; Info: TByHandleFileInformation; Path: string;
begin
  Result := '';
  Path := Root;
  if Length(Path)>Length(TPath.GetPathRoot(Path)) then Path := ExcludeTrailingPathDelimiter(Path);
  Handle := CreateFile(PChar(DeletionNativePath(Path)), FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OPEN_REPARSE_POINT, 0);
  if Handle = INVALID_HANDLE_VALUE then Exit;
  try
    if GetFileInformationByHandle(Handle, Info) and
      (Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT) =
       FILE_ATTRIBUTE_DIRECTORY) then Result := HandleIdentity(Info);
  finally
    CloseHandle(Handle);
  end;
end;

function DescribeFile(const Path: string; Handle: THandle): TLiveFolderFile;
var Info: TByHandleFileInformation;
begin
  Result := Default(TLiveFolderFile);
  Result.Path := Path;
  if not GetFileInformationByHandle(Handle, Info) then Exit;
  if (Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) <> 0 then Exit;
  if (Info.nFileSizeHigh=0) and (Info.nFileSizeLow=0) then Exit;
  if ((Info.nFileIndexHigh<>0) or (Info.nFileIndexLow<>0)) and (Info.nNumberOfLinks=1) then
    Result.Identity := HandleIdentity(Info);
  Result.Revision := IntToHex(Info.ftLastWriteTime.dwHighDateTime,8) +
    IntToHex(Info.ftLastWriteTime.dwLowDateTime,8) + IntToHex(Info.nFileSizeHigh,8) +
    IntToHex(Info.nFileSizeLow,8);
  Result.Ready := True;
end;

function OpenLiveFile(const Path: string; ShareMode: DWORD): THandle;
begin
  Result := CreateFile(PChar(DeletionNativePath(Path)), GENERIC_READ, ShareMode, nil,
    OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
end;

function ObserveFile(const Path: string): TLiveFolderFile;
var Handle: THandle;
begin
  // An open writer prevents this observation. Two observations also have to agree
  // for downloaders that close the file between writes.
  Handle := OpenLiveFile(Path, FILE_SHARE_READ or FILE_SHARE_DELETE);
  if Handle = INVALID_HANDLE_VALUE then
  begin
    Result := Default(TLiveFolderFile);
    Result.Path := Path;
    Exit;
  end;
  try
    Result := DescribeFile(Path, Handle);
  finally
    CloseHandle(Handle);
  end;
end;

function HoldLiveFolderFile(const Expected: TLiveFolderFile): THandle;
var Current: TLiveFolderFile;
begin
  Result := OpenLiveFile(Expected.Path, FILE_SHARE_READ);
  if Result = INVALID_HANDLE_VALUE then Exit;
  Current := DescribeFile(Expected.Path, Result);
  if not Current.Ready or (Current.Identity<>Expected.Identity) or (Current.Revision<>Expected.Revision) then
  begin
    CloseHandle(Result);
    Result := INVALID_HANDLE_VALUE;
  end;
end;

function ScanLiveFolder(const Root: string; const SupportsFile: TFunc<string,Boolean>;
  const Canceled: TFunc<Boolean>; const MetadataName: string;
  const SupportsDirectory: TFunc<string,Boolean>;
  const VisitFile: TProc<string,Int64>; const OnDirectoryError: TProc<string>): TLiveFolderSnapshot;
var
  Paths: TStack<string>;
  Items: TList<TLiveFolderFile>;
  Folder, Name, Path, RootPath: string;
  FirstItem: Integer;
  Metadata, Item: TLiveFolderFile;
  Search: TWin32FindData;
  Handle: THandle;
  Status: DWORD;
begin
  Result := Default(TLiveFolderSnapshot);
  if not Assigned(SupportsFile) and not Assigned(VisitFile) then
    raise EArgumentException.Create('Нужна проверка поддерживаемых типов книг.');
  RootPath := TPath.GetFullPath(Root);
  Folder := RootPath;
  Result.RootIdentity := LiveFolderRootIdentity(RootPath);
  if Result.RootIdentity = '' then Exit;
  if Assigned(SupportsDirectory) and not SupportsDirectory(RootPath) then
  begin
    Result.Complete := True;
    Exit;
  end;
  Paths := TStack<string>.Create;
  Items := nil;
  try
    Items := TList<TLiveFolderFile>.Create;
    Paths.Push(Folder);
    while Paths.Count > 0 do
    begin
      if Assigned(Canceled) and Canceled() then Abort;
      Folder := Paths.Pop;
      FirstItem := Items.Count;
      Metadata := Default(TLiveFolderFile);
      Handle := FindFirstFile(PChar(DeletionNativePath(IncludeTrailingPathDelimiter(Folder)+'*')), Search);
      if Handle = INVALID_HANDLE_VALUE then
      begin
        if (GetLastError = ERROR_FILE_NOT_FOUND) and DirectoryExists(DeletionNativePath(Folder)) then Continue;
        if not Assigned(OnDirectoryError) then Exit;
        OnDirectoryError(Folder);
        Continue;
      end;
      try
        repeat
          if Assigned(Canceled) and Canceled() then Abort;
          Name := Search.cFileName;
          if (Name <> '.') and (Name <> '..') and
            (Search.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT = 0) then
          begin
            Path := TPath.Combine(Folder,Name);
            if Search.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY <> 0 then
            begin
              if not Assigned(SupportsDirectory) or SupportsDirectory(Path) then Paths.Push(Path);
            end
            else if Assigned(VisitFile) then
              VisitFile(Path, (Int64(Search.nFileSizeHigh) shl 32) or Search.nFileSizeLow)
            else if (MetadataName<>'') and SameText(Name,MetadataName) then
              Metadata := ObserveFile(Path)
            else if SupportsFile(Path) then
            begin
              Item := ObserveFile(Path);
              Items.Add(Item);
            end;
          end;
          if not FindNextFile(Handle,Search) then Break;
        until False;
        Status := GetLastError;
        if Status <> ERROR_NO_MORE_FILES then
        begin
          if not Assigned(OnDirectoryError) then Exit;
          OnDirectoryError(Folder);
        end;
      finally
        Winapi.Windows.FindClose(Handle);
      end;
      // The directory may list metadata.opf after its books. Observe it
      // once if present, without probing every ordinary folder for it.
      if Metadata.Ready then
        for var I:=FirstItem to Items.Count-1 do
        begin
          Item := Items[I];
          Item.MetadataRevision := Metadata.Identity+':'+Metadata.Revision;
          Items[I] := Item;
        end;
    end;
    if LiveFolderRootIdentity(RootPath) <> Result.RootIdentity then Exit;
    Result.Files := Items.ToArray;
    Result.Complete := True;
  finally
    Items.Free;
    Paths.Free;
  end;
end;

procedure AddIdentity(Route: TDictionary<string,TLiveFileMatch>; const Item: TLiveFolderFile);
var Match: TLiveFileMatch;
begin
  if Item.Identity = '' then Exit;
  if not Route.TryGetValue(Item.Identity,Match) then
  begin
    Match.Path := Item.Path;
    Match.Count := 0;
  end;
  Inc(Match.Count);
  Route.AddOrSetValue(Item.Identity,Match);
end;

function PlanLiveFolderChanges(const Previous, Current: TLiveFolderSnapshot;
  const Tracked: TArray<TLiveFolderFile>): TArray<TLiveFolderChange>;
var
  Earlier: TDictionary<string,TLiveFolderFile>;
  Present: TDictionary<string,Byte>;
  Registered: TDictionary<string,TLiveFolderFile>;
  KnownIDs, CurrentIDs: TDictionary<string,TLiveFileMatch>;
  Changes: TList<TLiveFolderChange>;
  Key: string;
  Old: TLiveFolderFile;
  Known, NowMatch: TLiveFileMatch;
  Change: TLiveFolderChange;
begin
  Result := nil;
  if not Previous.Complete or not Current.Complete or
    (Previous.RootIdentity<>Current.RootIdentity) then Exit;
  Earlier := nil;
  Present := nil;
  Registered := nil;
  KnownIDs := nil;
  CurrentIDs := nil;
  Changes := nil;
  try
    Earlier := TDictionary<string,TLiveFolderFile>.Create;
    Present := TDictionary<string,Byte>.Create;
    Registered := TDictionary<string,TLiveFolderFile>.Create;
    KnownIDs := TDictionary<string,TLiveFileMatch>.Create;
    CurrentIDs := TDictionary<string,TLiveFileMatch>.Create;
    Changes := TList<TLiveFolderChange>.Create;
    for var Item in Previous.Files do Earlier.AddOrSetValue(PathKey(Item.Path),Item);
    for var Item in Current.Files do
    begin
      Present.AddOrSetValue(PathKey(Item.Path),0);
      AddIdentity(CurrentIDs,Item);
    end;
    for var Item in Tracked do
    begin
      Registered.AddOrSetValue(PathKey(Item.Path),Item);
      AddIdentity(KnownIDs,Item);
    end;
    for var Item in Current.Files do
    begin
      Key := PathKey(Item.Path);
      if not Item.Ready or
        not Earlier.TryGetValue(Key,Old) or not Old.Ready or
        (Old.Identity<>Item.Identity) or (Old.Revision<>Item.Revision) or
        (Old.MetadataRevision<>Item.MetadataRevision) then Continue;
      Change.Source := Item;
      Change.PreviousPath := '';
      Change.MetadataChanged := Item.MetadataRevision<>'';
      Change.ArchiveChanged := False;
      Change.AlreadyTracked := Registered.TryGetValue(Key,Old);
      if Change.AlreadyTracked then
      begin
        if (Item.Identity=Old.Identity) and (Item.Revision=Old.Revision) and
          (Item.MetadataRevision=Old.MetadataRevision) then Continue;
        Change.MetadataChanged := Change.MetadataChanged and (Item.MetadataRevision<>Old.MetadataRevision);
        Change.Source.PendingArchiveMembers := Old.PendingArchiveMembers;
        Change.ArchiveChanged := (Item.Identity<>Old.Identity) or (Item.Revision<>Old.Revision);
      end
      else if (Item.Identity<>'') and KnownIDs.TryGetValue(Item.Identity,Known) then
      begin
        if (Known.Count<>1) or not CurrentIDs.TryGetValue(Item.Identity,NowMatch) or
          (NowMatch.Count<>1) or Present.ContainsKey(PathKey(Known.Path)) or
          not SameText(ExtractFileExt(Known.Path),ExtractFileExt(Item.Path)) then Continue;
        Change.PreviousPath := Known.Path;
        Old := Registered[PathKey(Known.Path)];
        Change.Source.PendingArchiveMembers := Old.PendingArchiveMembers;
        Change.ArchiveChanged := Item.Revision<>Old.Revision;
      end;
      Changes.Add(Change);
    end;
    Result := Changes.ToArray;
  finally
    Changes.Free;
    CurrentIDs.Free;
    KnownIDs.Free;
    Registered.Free;
    Present.Free;
    Earlier.Free;
  end;
end;

end.
