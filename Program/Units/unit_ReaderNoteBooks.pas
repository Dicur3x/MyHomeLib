unit unit_ReaderNoteBooks;

interface

uses System.SysUtils, unit_Globals, unit_Interfaces, unit_ReaderAnnotations;

function ReaderNoteIdentity(const Identity: string): string;
procedure RegisterReaderNoteBook(const SettingsFile: string; const Book: TBookRecord;
  const LibraryNamespace: string);
function FindReaderNoteBook(const User: ISystemData; const SettingsFile: string;
  const Note: TReaderAnnotation; PreferredCollection: Integer; out Book: TBookRecord): Boolean;
function ReviewMissingCatalogueNotes(const User: ISystemData; const SettingsFile: string;
  const Notes: TArray<TReaderAnnotation>; out Unchecked: Integer): TArray<TReaderNoteCleanupEntry>;
function ReaderNoteBookIDs(const User: ISystemData; const SettingsFile: string;
  CollectionID: Integer): TArray<Integer>;

implementation

uses System.IniFiles, System.Hash, System.Variants, System.Generics.Collections,
  unit_ReaderCache, unit_AtomicIniFile, unit_Consts;

function ReaderNoteIdentity(const Identity: string): string;
begin Result:=Copy(THashSHA2.GetHashString(Identity),1,40); end;

function NamespaceFor(const Collection: IBookCollection): string;
begin Result:=VarToStr(Collection.GetProperty(PROP_SOURCE_LIBRARY)); end;

procedure RegisterReaderNoteBook(const SettingsFile: string; const Book: TBookRecord;
  const LibraryNamespace: string);
var Ini: TMemIniFile; Section, Physical: string;
begin
  if (SettingsFile='') or (Book.BookKey.BookID<=0) then Exit;
  Section:='Book.'+ReaderNoteIdentity(ReaderHistoryName(Book,LibraryNamespace));
  Physical:=ReaderBookPhysicalIdentity(Book);
  Ini:=TMemIniFile.Create(SettingsFile,TEncoding.UTF8);
  try
    if (Ini.ReadInteger(Section,'CollectionID',-1)=Book.BookKey.DatabaseID) and
      (Ini.ReadInteger(Section,'CatalogBookID',-1)=Book.BookKey.BookID) and
      (Ini.ReadString(Section,'LibID','')=Book.LibID) and
      (Ini.ReadString(Section,'PhysicalIdentity','')=Physical) and
      (Ini.ReadString(Section,'Title','')=Book.Title) then Exit;
    Ini.WriteInteger(Section,'CollectionID',Book.BookKey.DatabaseID);
    Ini.WriteInteger(Section,'CatalogBookID',Book.BookKey.BookID);
    Ini.WriteString(Section,'LibID',Book.LibID);
    Ini.WriteString(Section,'PhysicalIdentity',Physical);
    Ini.WriteString(Section,'Title',Book.Title);
    SaveMemIniFileAtomically(Ini);
  finally Ini.Free; end;
end;

function Matches(const Book: TBookRecord; const Identity, Namespace: string): Boolean;
begin
  Result:=(Book.BookKey.BookID>0) and
    (ReaderNoteIdentity(ReaderHistoryName(Book,Namespace))=Identity);
end;

type TReaderNoteBookState = (rnbMissing, rnbLegacyMissing, rnbUnverified, rnbFound);

function LocateReaderNoteBook(const User: ISystemData; Ini: TMemIniFile;
  const Note: TReaderAnnotation; PreferredCollection: Integer; VerifyMissing: Boolean;
  out Book: TBookRecord): TReaderNoteBookState;
var BoundCID, BoundID: Integer; Section, LibID, Physical: string;
  Collections: ICollectionInfoIterator; Info: TCollectionInfo; BoundChecked, Uncertain, LegacyNote: Boolean;
  function InCollection(const Info: TCollectionInfo): Boolean;
  var Collection: IBookCollection; Candidate: TBookRecord; Criteria: TBookSearchCriteria;
    Iterator: IBookIterator; Namespace, OriginalHistory: string; ResolvedID: Integer;
    function Search: Boolean;
    begin
      Result:=False;
      Iterator:=Collection.Search(Criteria,False);
      try
        while Iterator.Next(Candidate) do
        begin
          if Matches(Candidate,Note.BookID,Namespace) then begin Book:=Candidate; Exit(True); end;
          if VerifyMissing and (Physical<>'') and (ReaderBookPhysicalIdentity(Candidate)=Physical) then
            Uncertain:=True;
        end;
      finally Iterator:=nil; end;
    end;
    procedure ResetCriteria;
    begin
      Criteria:=Default(TBookSearchCriteria); Criteria.DateIdx:=-1;
      Criteria.CollapseMultiSeriesResults:=True;
    end;
  begin
    Result:=False;
    try
      if not FileExists(Info.DBFileName) then begin Uncertain:=True; Exit; end;
      Collection:=User.GetCollection(Info.ID); Namespace:=NamespaceFor(Collection);
      if (Info.ID=BoundCID) and (BoundID>0) then
      begin
        ResolvedID:=Collection.ResolveBookID(LibID,BoundID);
        if (ResolvedID>0) or VerifyMissing then
        begin
          ResetCriteria; Criteria.RestrictBookIDs:=True;
          if (ResolvedID>0) and (ResolvedID<>BoundID) then Criteria.BookIDs:=[ResolvedID,BoundID]
          else Criteria.BookIDs:=[BoundID];
          Iterator:=Collection.Search(Criteria,False);
          try
            while Iterator.Next(Candidate) do
            begin
              // An occupied row can be the same book edited or re-linked. Leave
              // an uncertain binding in the profile even when the hash changed.
              Uncertain:=True;
              if Matches(Candidate,Note.BookID,Namespace) and
                (ReaderBookMatchesExpectedIdentity(LibID,Physical,Candidate,Namespace) or
                 ((LibID=Candidate.LibID) and TryReaderHistoryAlias(Candidate,Namespace,OriginalHistory) and
                  (ReaderNoteIdentity(OriginalHistory)=Note.BookID))) then
              begin Book:=Candidate; Exit(True); end;
            end;
          finally Iterator:=nil; end;
        end;
        BoundChecked:=True;
      end;
      if (LibID<>'') and (LibID<>'0') then
      begin ResetCriteria; Criteria.LibraryIDs:=[LibID]; if Search then Exit(True); end;
      if Note.BookTitle<>'' then
      begin ResetCriteria; Criteria.ExactTitle:=Note.BookTitle; if Search then Exit(True); end;
    except
      on E: EOutOfMemory do raise;
      on E: EAccessViolation do raise;
      on E: Exception do Uncertain:=True;
    end;
  end;
begin
  Result:=rnbUnverified; Book:=Default(TBookRecord);
  if not Assigned(User) or (Note.BookID='') then Exit;
  Section:='Book.'+Note.BookID;
  BoundCID:=Ini.ReadInteger(Section,'CollectionID',-1);
  BoundID:=Ini.ReadInteger(Section,'CatalogBookID',-1);
  LibID:=Ini.ReadString(Section,'LibID',''); Physical:=Ini.ReadString(Section,'PhysicalIdentity','');
  LegacyNote:=(BoundCID<0) and (BoundID<=0) and (LibID='') and (Physical='') and (Note.BookTitle<>'');
  if VerifyMissing and (Ini.ValueExists(Section,'StandaloneFile') or
    (not LegacyNote and ((BoundCID<0) or (BoundID<=0) or (Physical='')))) then Exit;
  Uncertain:=False; BoundChecked:=False;
  if PreferredCollection>=0 then
    if InCollection(User.GetCollectionInfo(PreferredCollection)) then Exit(rnbFound);
  Collections:=User.GetCollectionInfoIterator;
  while Collections.Next(Info) do
    if (Info.ID<>PreferredCollection) and InCollection(Info) then Exit(rnbFound);
  if not VerifyMissing or (BoundChecked and not Uncertain) then Result:=rnbMissing
  else if LegacyNote then Result:=rnbLegacyMissing;
end;

function FindReaderNoteBook(const User: ISystemData; const SettingsFile: string;
  const Note: TReaderAnnotation; PreferredCollection: Integer; out Book: TBookRecord): Boolean;
var Ini: TMemIniFile;
begin
  Ini:=TMemIniFile.Create(SettingsFile,TEncoding.UTF8);
  try
    Result:=LocateReaderNoteBook(User,Ini,Note,PreferredCollection,False,Book)=rnbFound;
  finally Ini.Free; end;
end;

function ReviewMissingCatalogueNotes(const User: ISystemData; const SettingsFile: string;
  const Notes: TArray<TReaderAnnotation>; out Unchecked: Integer): TArray<TReaderNoteCleanupEntry>;
var Ini: TMemIniFile; States: TDictionary<string,TReaderNoteBookState>;
  CheckedTitles: TDictionary<string,Boolean>; Entries: TList<TReaderNoteCleanupEntry>;
  State, Previous: TReaderNoteBookState; Book: TBookRecord; Entry: TReaderNoteCleanupEntry;
  Seen: Boolean;
begin
  Result:=nil; Unchecked:=0;
  if Length(Notes)=0 then Exit;
  Ini:=nil; States:=nil; CheckedTitles:=nil; Entries:=nil;
  try
    Ini:=TMemIniFile.Create(SettingsFile,TEncoding.UTF8);
    States:=TDictionary<string,TReaderNoteBookState>.Create;
    CheckedTitles:=TDictionary<string,Boolean>.Create;
    Entries:=TList<TReaderNoteCleanupEntry>.Create;
    for var Note in Notes do
    begin
      Seen:=States.TryGetValue(Note.BookID,Previous);
      if Seen and (Previous=rnbFound) then Continue;
      if not CheckedTitles.TryAdd(Note.BookID+#0+Note.BookTitle,True) then Continue;
      State:=LocateReaderNoteBook(User,Ini,Note,-1,True,Book);
      if not Seen or (Ord(State)>Ord(Previous)) then States.AddOrSetValue(Note.BookID,State);
    end;
    for var Note in Notes do
    begin
      State:=States[Note.BookID];
      if State in [rnbMissing,rnbLegacyMissing] then
      begin Entry.Note:=Note; Entry.ConfirmedMissing:=State=rnbMissing; Entries.Add(Entry); end
      else if State=rnbUnverified then Inc(Unchecked);
    end;
    Result:=Entries.ToArray;
  finally Entries.Free; CheckedTitles.Free; States.Free; Ini.Free; end;
end;

function ReaderNoteBookIDs(const User: ISystemData; const SettingsFile: string;
  CollectionID: Integer): TArray<Integer>;
const BatchSize = 128;
var Store: TReaderAnnotations; Ini: TMemIniFile; Notes: TArray<TReaderAnnotation>;
  Pending: TDictionary<string,TReaderAnnotation>; Candidates, Found: TDictionary<Integer,Boolean>;
  Lookups: TDictionary<string,Boolean>; Values: TArray<string>; IDs: TArray<Integer>;
  Collection: IBookCollection; Iterator: IBookIterator; Criteria: TBookSearchCriteria;
  Book: TBookRecord; Identity, Section, Namespace, Value: string;
  Note: TReaderAnnotation; CID, ID, Offset, Kind: Integer;
  procedure Collect;
  begin
    Iterator:=Collection.Search(Criteria,False);
    while Iterator.Next(Book) do
    begin
      Identity:=ReaderNoteIdentity(ReaderHistoryName(Book,Namespace));
      if Pending.ContainsKey(Identity) then
      begin Found.TryAdd(Book.BookKey.BookID,True); Pending.Remove(Identity); end;
    end;
    Iterator:=nil;
  end;
  procedure ResetCriteria;
  begin
    Criteria:=Default(TBookSearchCriteria); Criteria.DateIdx:=-1;
    Criteria.CollapseMultiSeriesResults:=True;
  end;
begin
  Result:=nil; if not Assigned(User) then Exit;
  // GetCollection opens SQLite with CREATE. A disconnected catalog is never
  // a reason to create a new empty file while looking for existing notes.
  if not FileExists(User.GetCollectionInfo(CollectionID).DBFileName) then Exit;
  Store:=nil; Ini:=nil; Pending:=nil; Candidates:=nil; Found:=nil; Lookups:=nil;
  try
    Store:=TReaderAnnotations.Create(SettingsFile); Notes:=Store.Items;
    if Length(Notes)=0 then Exit;
    Ini:=TMemIniFile.Create(SettingsFile,TEncoding.UTF8);
    Pending:=TDictionary<string,TReaderAnnotation>.Create;
    Candidates:=TDictionary<Integer,Boolean>.Create; Found:=TDictionary<Integer,Boolean>.Create;
    Lookups:=TDictionary<string,Boolean>.Create;
    Collection:=User.GetCollection(CollectionID); Namespace:=NamespaceFor(Collection);
    for Note in Notes do
    begin
      Pending.TryAdd(Note.BookID,Note); Section:='Book.'+Note.BookID;
      CID:=Ini.ReadInteger(Section,'CollectionID',-1); ID:=Ini.ReadInteger(Section,'CatalogBookID',-1);
      if (CID=CollectionID) and (ID>0) then Candidates.TryAdd(ID,True);
    end;
    IDs:=Candidates.Keys.ToArray; Offset:=0;
    while Offset<Length(IDs) do
    begin
      ResetCriteria; Criteria.RestrictBookIDs:=True;
      Criteria.BookIDs:=Copy(IDs,Offset,BatchSize); Collect;
      Inc(Offset,BatchSize);
    end;
    // First resolve stable library IDs after reimport, then legacy titles.
    // Deduplicate and bound every indexed query; never query once per note.
    for Kind:=0 to 1 do
    begin
      Lookups.Clear;
      for Note in Pending.Values do
      begin
        if Kind=0 then
        begin
          Section:='Book.'+Note.BookID;
          if Ini.ReadInteger(Section,'CollectionID',-1)<>CollectionID then Continue;
          Value:=Ini.ReadString(Section,'LibID','');
        end
        else Value:=AnsiUpperCase(Note.BookTitle);
        if Value<>'' then Lookups.TryAdd(Value,True);
      end;
      Values:=Lookups.Keys.ToArray; Offset:=0;
      while Offset<Length(Values) do
      begin
        ResetCriteria;
        if Kind=0 then Criteria.LibraryIDs:=Copy(Values,Offset,BatchSize)
        else Criteria.ExactTitles:=Copy(Values,Offset,BatchSize);
        Collect; Inc(Offset,BatchSize);
      end;
    end;
    Result:=Found.Keys.ToArray;
  finally
    Iterator:=nil; Lookups.Free; Found.Free; Candidates.Free;
    Pending.Free; Ini.Free; Store.Free;
  end;
end;

end.
