(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Oleksiy Penkov  oleksiy.penkov@gmail.com
  *                     Nick Rymanov (nrymanov@gmail.com)
  * Created             12.02.2010
  * Description
  *
  * $Id: unit_Columns.pas 1115 2012-04-23 07:37:40Z koreec $
  *
  * History
  * NickR 15.02.2010    Код переформатирован
  *
  ****************************************************************************** *)

unit unit_Columns;

interface

uses
  Windows,
  Classes,
  SysUtils,
  VirtualTrees,
  VirtualTrees.Types,
  IniFiles,
  unit_Globals;

type
  TColumnDesc = class(TCollectionItem)
  private
    FCaption: string;
    FTag: Integer;
    FWidth: Integer;
    FMaxWidth: Integer;
    FMinWidth: Integer;
    FAlignment: TAlignment;
    FOptions: TVTColumnOptions;
    FPosition: Integer;

  public
    property Caption: string read FCaption write FCaption;
    property Tag: Integer read FTag write FTag;
    property Width: Integer read FWidth write FWidth;
    property MaxWidth: Integer read FMaxWidth write FMaxWidth;
    property MinWidth: Integer read FMinWidth write FMinWidth;
    property Alignment: TAlignment read FAlignment write FAlignment;
    property Options: TVTColumnOptions read FOptions write FOptions;
    property Position: Integer read FPosition write FPosition;
  end;

  TColumns = class(TCollection)
  private
    FIniFile: TIniFile;
    FMode: TTreeMode;
    FPixelsPerInch: Integer;

    function GetColumn(Index: Integer): TColumnDesc;
    procedure SetColumn(Index: Integer; const Value: TColumnDesc);

    function AddColumn: TColumnDesc;

    procedure LoadDefault(const Section: string);

  public
    constructor Create(const FileName: string; PixelsPerInch: Integer = 0);
    destructor Destroy; override;

    procedure Add(const Tag: Integer; const Width: Integer; const Position: Integer);

    procedure Load(const Section: string; Mode: TTreeMode);
    procedure Save(const Section: string);

    procedure SetColumns(Obj: TVirtualTreeColumns);
    procedure GetColumns(Obj: TVirtualTreeColumns);

    property Mode: TTreeMode read FMode write FMode;
    property Items[Index: Integer]: TColumnDesc read GetColumn write SetColumn; default;
  end;

procedure GetDefaultColumnProperties(
  Mode: TTreeMode;
  Tag: Integer;
  out Caption: string;
  out MinWidth: Integer;
  out MaxWidth: Integer;
  out Alignment: TAlignment;
  out Options: TVTColumnOptions;
  PixelsPerInch: Integer = 0
  );

implementation

uses
  Forms,
  System.Math,
  unit_Consts,
  unit_Helpers;

function S(Value: Integer; PixelsPerInch: Integer = 0): Integer; inline;
begin
  if PixelsPerInch = 0 then PixelsPerInch := Screen.PixelsPerInch;
  Result := MulDiv(Value, PixelsPerInch, 96);
end;

resourcestring
rstrAuthor = 'Автор';
   rstrTitle = 'Название';
   rstrSeries = 'Серия';
   rstrPublisher = 'Издательство';
   rstrTranslators = 'Переводчики';
   rstrCity = 'Город издания';
   rstrPubYear = 'Год издания';
   rstrISBN = 'ISBN';
   rstrProgress = 'Прочитано';
   rstrNO = '№';
   rstrSize = 'Размер';
   rstrRate = 'Моя оценка';
   rstrDate = 'Добавлено';
   rstrGenre = 'Жанр';
   rstrCollection = 'Коллекция';
   rstrType = 'Тип';
   rstrLang = 'Язык';
   rstrLibrate = 'Рейтинг';
   rstrLibID = 'BookID';

const
  BASE_COLUMN_OPTIONS              = [coDraggable, coEnabled, coParentColor, coVisible, coShowDropMark];

  RESIZABLE_COLUMN_OPTIONS         = BASE_COLUMN_OPTIONS + [coResizable, coAutoSpring, coAllowClick];
  RESIZABLE_CLICK_COLUMN_OPTIONS   = BASE_COLUMN_OPTIONS + [coResizable, coAllowClick];

  FIXED_COLUMN_OPTIONS             = BASE_COLUMN_OPTIONS + [coAllowClick];
  FIXED_CLICK_COLUMN_OPTIONS       = BASE_COLUMN_OPTIONS + [coAllowClick];

procedure GetDefaultColumnProperties(
  Mode: TTreeMode;
  Tag: Integer;
  out Caption: string;
  out MinWidth: Integer;
  out MaxWidth: Integer;
  out Alignment: TAlignment;
  out Options: TVTColumnOptions;
  PixelsPerInch: Integer
  );
var
  Fix: TVTColumnOptions;
  Rez: TVTColumnOptions;
begin
  if Mode = tmTree then
  begin
    Rez := RESIZABLE_COLUMN_OPTIONS;
    Fix := FIXED_COLUMN_OPTIONS;
  end
  else
  begin
    Rez := RESIZABLE_CLICK_COLUMN_OPTIONS;
    Fix := FIXED_CLICK_COLUMN_OPTIONS;
  end;

  case Tag of
    COL_AUTHOR:
      begin
        Caption := rstrAuthor;
        MaxWidth := 900;
        MinWidth := 30;
        Alignment := taLeftJustify;
        Options := Rez;
      end;

    COL_TITLE:
      begin
        Caption := rstrTitle;
        MaxWidth := 900;
        MinWidth := 30;
        Alignment := taLeftJustify;
        Options := Rez;
      end;

    COL_PUBLISHER, COL_PUBLISHER_SERIES, COL_SERIES, COL_TRANSLATORS, COL_CITY, COL_ISBN:
      begin
        case Tag of
          COL_PUBLISHER: Caption := rstrPublisher;
          COL_PUBLISHER_SERIES: Caption := 'Книжная серия';
          COL_TRANSLATORS: Caption := rstrTranslators;
          COL_CITY: Caption := rstrCity;
          COL_ISBN: Caption := rstrISBN;
        else Caption := rstrSeries;
        end;
        MaxWidth := 900;
        MinWidth := 30;
        case Tag of
          COL_TRANSLATORS: MinWidth := S(120);
          COL_CITY: MinWidth := S(140);
          COL_ISBN: MinWidth := S(100);
        end;
        Alignment := taLeftJustify;
        Options := Rez;
      end;

    COL_PUBYEAR:
      begin
        Caption := rstrPubYear;
        MaxWidth := S(200);
        MinWidth := S(115);
        Alignment := taRightJustify;
        Options := Rez;
      end;

    COL_NO:
      begin
        Caption := rstrNO;
        MaxWidth := 900;
        MinWidth := S(45);
        Alignment := taRightJustify;
        Options := Rez;
      end;

    COL_SIZE:
      begin
        Caption := rstrSize;
        MaxWidth := 900;
        MinWidth := 20;
        Alignment := taRightJustify;
        Options := Rez;
      end;

    COL_RATE:
      begin
        Caption := rstrRate;
        MaxWidth := S(100);
        MinWidth := S(70);
        Alignment := taCenter;
        Options := Rez;
      end;

    COL_PROGRESS:
      begin
        Caption := rstrProgress;
        MaxWidth := S(200, PixelsPerInch);
        MinWidth := S(52, PixelsPerInch);
        Alignment := taCenter;
        Options := Rez;
      end;

    COL_LAST_OPENED:
      begin
        Caption := 'Последнее открытие';
        MaxWidth := S(250);
        MinWidth := S(130);
        Alignment := taLeftJustify;
        Options := Rez;
      end;

    COL_DATE:
      begin
        Caption := rstrDate;
        MaxWidth := 900;
        MinWidth := 40;
        Alignment := taLeftJustify;
        Options := Rez;
      end;

    COL_GENRE:
      begin
        Caption := rstrGenre;
        MaxWidth := 900;
        MinWidth := 30;
        Alignment := taLeftJustify;
        Options := Rez;
      end;

    COL_COLLECTION:
      begin
        Caption := rstrCollection;
        MaxWidth := 900;
        MinWidth := 30;
        Alignment := taLeftJustify;
        Options := Rez;
      end;

    COL_TYPE:
      begin
        Caption := rstrType;
        MaxWidth := S(900);
        MinWidth := S(45);
        Alignment := taCenter;
        Options := Rez;
      end;

    COL_LANG:
      begin
        Caption := rstrLang;
        MaxWidth := S(900);
        MinWidth := S(45);
        Alignment := taCenter;
        Options := Rez;
      end;

    COL_LIBRATE:
      begin
        Caption := rstrLibrate;
        MaxWidth := S(100);
        MinWidth := S(70);
        Alignment := taCenter;
        Options := Rez;
      end;

    COL_STATE:
      begin
        Caption := '';
        MaxWidth := S(35);
        MinWidth := S(35);
        Alignment := taCenter;
        Options := Fix - [coDraggable] + [coFixed];
      end;

    COL_LIBID:
      begin
        Caption := rstrLibID;
        MaxWidth := 100;
        MinWidth := 55;
        Alignment := taCenter;
        Options := Rez;
      end;
  end;
end;


constructor TColumns.Create(const FileName: string; PixelsPerInch: Integer);
begin
  inherited Create(TColumnDesc);
  FIniFile := TIniFile.Create(FileName);
  FPixelsPerInch := PixelsPerInch;
end;

destructor TColumns.Destroy;
begin
  FreeAndNil(FIniFile);
  inherited Destroy;
end;

procedure TColumns.Add(const Tag: Integer; const Width: Integer; const Position: Integer);
var
  Column: TColumnDesc;
begin
  BeginUpdate;
  try
    Column := AddColumn;
    try
      Column.Tag := Tag;
      Column.Width := Width;
      Column.Position := Position;
      GetDefaultColumnProperties(FMode, Tag, Column.FCaption, Column.FMinWidth,
        Column.FMaxWidth, Column.FAlignment, Column.FOptions, FPixelsPerInch);
    except
      Column.Free;
      raise ;
    end;
  finally
    EndUpdate;
  end;
end;

function TColumns.AddColumn: TColumnDesc;
begin
  Result := TColumnDesc(inherited Add);
end;

function TColumns.GetColumn(Index: Integer): TColumnDesc;
begin
  Result := TColumnDesc(inherited Items[Index]);
end;

procedure TColumns.SetColumn(Index: Integer; const Value: TColumnDesc);
begin
  inherited Items[Index] := Value;
end;

procedure TColumns.GetColumns(Obj: TVirtualTreeColumns);
var
  i: Integer;
  Column: TColumnDesc;
begin
  BeginUpdate;
  try
    Clear;

    for i := 0 to Obj.Count - 1 do
    begin
      Column := AddColumn;
      Column.Caption := Obj.Items[i].Text;
      Column.Width := Obj.Items[i].Width;
      Column.MaxWidth := Obj.Items[i].MaxWidth;
      Column.MinWidth := Obj.Items[i].MinWidth;
      Column.Alignment := Obj.Items[i].Alignment;
      Column.Options := Obj.Items[i].Options;
      Column.Tag := Obj.Items[i].Tag;
      Column.Position := Obj.Items[i].Position;
    end;
  finally
    EndUpdate;
  end;
end;

procedure TColumns.Load(const Section: string; Mode: TTreeMode);
var
  sl: TStringList;
  slHelper: TStringList;
  i, j, Tag, Width, Position: Integer;
  HasSource, Duplicate: Boolean;
begin
  Clear;
  FMode := Mode;
  sl := TStringList.Create;
  try
    FIniFile.ReadSection(Section, sl);
    if sl.Count > 0 then
    begin
      slHelper := TIniStringList.Create;
      try
        for i := 0 to sl.Count - 1 do
        begin
          if Pos('Column', sl[i]) = 1 then
          begin
            slHelper.DelimitedText := FIniFile.ReadString(Section, sl[i], '');
            if (slHelper.Count <> 3) or
              not TryStrToInt(slHelper[0], Tag) or
              not TryStrToInt(slHelper[1], Width) or
              not TryStrToInt(slHelper[2], Position) then Continue;
            if not (((Tag >= COL_TITLE) and (Tag <= COL_LAST_OPENED)) or
              (Tag = COL_STATE)) or (Width < 0) or (Width > 65535) or
              (Position < 0) or (Position >= sl.Count) then Continue;
            Duplicate := False;
            for j := 0 to Count - 1 do
              if Items[j].Tag = Tag then Duplicate := True;
            if not Duplicate then Add(Tag, Width, Position);
          end;
        end;
      finally
        slHelper.Free;
      end;
    end;
    if Count = 0 then LoadDefault(Section);
    // Introduce the source column once, including profiles with saved layouts.
    // A later explicit removal stays respected on subsequent launches.
    if ((Section = SECTION_SR_FLAT) or (Section = SECTION_SR_TREE)) and
      not FIniFile.ReadBool('ColumnMigrations', Section + '_source', False) then
    begin
      HasSource := False;
      for i := 0 to Count - 1 do
        if Items[i].Tag = COL_COLLECTION then HasSource := True;
      if not HasSource then Add(COL_COLLECTION, 200, Count);
      Save(Section);
      FIniFile.WriteBool('ColumnMigrations', Section + '_source', True);
    end;
  finally
    sl.Free;
  end;
end;

procedure TColumns.LoadDefault(const Section: string);
begin
  if Section = SECTION_A_FLAT then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_TITLE, 200, 1);
    Add(COL_SERIES, 200, 2);
    Add(COL_NO, 30, 3);
    Add(COL_SIZE, 70, 4);
    Add(COL_RATE, S(80), 5);
    Add(COL_DATE, 200, 6);
    Add(COL_GENRE, 200, 7);
  end
  else if Section = SECTION_A_TREE then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_TITLE, 200, 1);
    Add(COL_NO, 30, 2);
    Add(COL_SIZE, 70, 3);
    Add(COL_RATE, S(80), 4);
    Add(COL_DATE, 200, 5);
    Add(COL_GENRE, 200, 6);
  end
  else if (Section = SECTION_S_FLAT) or (Section = SECTION_PUBLISHER_S_FLAT) then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_AUTHOR, 200, 1);
    Add(COL_TITLE, 200, 2);
    Add(COL_NO, 40, 3);
    Add(COL_SIZE, 70, 4);
    Add(COL_RATE, S(80), 5);
    Add(COL_DATE, 200, 7);
    Add(COL_GENRE, 200, 6);
  end
  else if Section = SECTION_PUBLISHERS_FLAT then
    LoadDefault(SECTION_SR_FLAT)
  else if Section = SECTION_S_TREE then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_AUTHOR, 200, 1);
    Add(COL_TITLE, 200, 2);
    Add(COL_NO, 40, 3);
    Add(COL_SIZE, 70, 4);
    Add(COL_RATE, S(80), 5);
    Add(COL_DATE, 200, 7);
    Add(COL_GENRE, 200, 6);
  end
  else if Section = SECTION_G_FLAT then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_AUTHOR, 200, 1);
    Add(COL_TITLE, 200, 2);
    Add(COL_SERIES, 200, 3);
    Add(COL_NO, 30, 4);
    Add(COL_SIZE, 70, 5);
    Add(COL_RATE, S(80), 6);
    Add(COL_DATE, 200, 8);
    Add(COL_GENRE, 200, 7);
  end
  else if Section = SECTION_G_TREE then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_TITLE, 300, 1);
    Add(COL_NO, 30, 2);
    Add(COL_SIZE, 70, 3);
    Add(COL_RATE, S(80), 4);
    Add(COL_GENRE, 200, 5);
  end
  else if Section = SECTION_F_FLAT then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_AUTHOR, 200, 1);
    Add(COL_TITLE, 200, 2);
    Add(COL_SERIES, 200, 3);
    Add(COL_NO, 30, 4);
    Add(COL_SIZE, 70, 5);
    Add(COL_RATE, S(80), 6);
    Add(COL_DATE, 200, 8);
    Add(COL_GENRE, 200, 7);
  end
  else if Section = SECTION_F_TREE then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_TITLE, 300, 1);
    Add(COL_NO, 30, 2);
    Add(COL_SIZE, 70, 3);
    Add(COL_RATE, S(80), 4);
    Add(COL_DATE, 200, 6);
    Add(COL_GENRE, 200, 5);
    Add(COL_COLLECTION, 200, 7);
  end
  else if Section = SECTION_SR_FLAT then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_AUTHOR, 200, 1);
    Add(COL_TITLE, 200, 2);
    Add(COL_SERIES, 200, 3);
    Add(COL_NO, 30, 4);
    Add(COL_SIZE, 70, 5);
    Add(COL_RATE, S(80), 6);
    Add(COL_DATE, 200, 8);
    Add(COL_GENRE, 200, 7);
    Add(COL_COLLECTION, 200, 9);
  end
  else if Section = SECTION_SR_TREE then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_TITLE, 300, 1);
    Add(COL_NO, 30, 2);
    Add(COL_SIZE, 70, 3);
    Add(COL_RATE, S(80), 4);
    Add(COL_DATE, 200, 6);
    Add(COL_GENRE, 200, 5);
    Add(COL_COLLECTION, 200, 7);
  end
  else if Section = SECTION_FL_FLAT then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_AUTHOR, 200, 1);
    Add(COL_TITLE, 200, 2);
    Add(COL_SERIES, 200, 3);
    Add(COL_NO, 30, 4);
    Add(COL_SIZE, 70, 5);
    Add(COL_RATE, S(80), 6);
    Add(COL_DATE, 200, 8);
    Add(COL_GENRE, 200, 7);
  end
  else if Section = SECTION_FL_TREE then
  begin
    Add(COL_STATE, S(15), 0);
    Add(COL_TITLE, 300, 1);
    Add(COL_NO, 30, 2);
    Add(COL_SIZE, 70, 3);
    Add(COL_RATE, S(80), 4);
    Add(COL_DATE, 200, 6);
    Add(COL_GENRE, 200, 5);
  end;
end;

procedure TColumns.Save(const Section: string);
var
  i: Integer;
  sl: TStringList;
begin
  FIniFile.EraseSection(Section);

  if Count > 0 then
  begin
    sl := TIniStringList.Create;
    try
      for i := 0 to Count - 1 do
      begin
        sl.Clear;
        sl.Add(IntToStr(Items[i].Tag));
        sl.Add(IntToStr(Items[i].Width));
        sl.Add(IntToStr(Items[i].Position));

        FIniFile.WriteString(Section, Format('%s%u', ['Column', i]), sl.DelimitedText);
      end;
    finally
      sl.Free;
    end;
  end;
end;

procedure TColumns.SetColumns(Obj: TVirtualTreeColumns);
var
  i: Integer;
  Column: TVirtualTreeColumn;
begin
  Obj.BeginUpdate;
  try
    Obj.Clear;
    for i := 0 to Count - 1 do
    begin
      Column := TVirtualTreeColumn.Create(Obj);
      Column.Text := Items[i].Caption;
      Column.Position := i;
      Column.Width := Max(Items[i].MinWidth, Items[i].Width);
      Column.MaxWidth := Items[i].MaxWidth;
      Column.MinWidth := Items[i].MinWidth;
      Column.Alignment := Items[i].Alignment;
      Column.Options := Items[i].Options;
      Column.Tag := Items[i].Tag;
      Column.Position := Items[i].Position;
    end;
  finally
    Obj.EndUpdate;
  end;
end;

end.
