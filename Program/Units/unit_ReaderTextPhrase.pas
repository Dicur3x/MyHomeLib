{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_ReaderTextPhrase;

interface

uses System.RegularExpressions;

function BuildReaderTextPhrase(const Phrase: string; out Words: string;
  out Expression: TRegEx): Boolean;
function BuildCollectionTextPhrase(const Phrase: string; out Terms: TArray<string>;
  out Expression: TRegEx; out HasMask: Boolean): Boolean;

implementation

uses System.SysUtils, System.Generics.Collections;

const
  WordCharacterPattern = '[\p{L}\p{N}\p{Co}]';
  WordSeparatorPattern = '[^\p{L}\p{N}\p{Co}]+';

function BuildReaderTextPhrase(const Phrase: string; out Words: string;
  out Expression: TRegEx): Boolean;
var Terms: TMatchCollection; Term: TMatch; Pattern: string;
begin
  Words := '';
  Terms := TRegEx.Matches(Phrase, WordCharacterPattern + '+');
  if Terms.Count = 0 then Exit(False);
  Pattern := '';
  for Term in Terms do
  begin
    if Words <> '' then
    begin
      Words := Words + ' ';
      Pattern := Pattern + WordSeparatorPattern;
    end;
    Words := Words + Term.Value;
    Pattern := Pattern + Term.Value;
  end;
  Expression := TRegEx.Create('(?<!' + WordCharacterPattern + ')' +
    Pattern + '(?!' + WordCharacterPattern + ')', [roIgnoreCase]);
  Result := True;
end;

function BuildCollectionTextPhrase(const Phrase: string; out Terms: TArray<string>;
  out Expression: TRegEx; out HasMask: Boolean): Boolean;
var Tokens: TList<string>; Pattern, Term: string;
begin
  Terms := nil;
  HasMask := False;
  if Phrase.Length>512 then raise EArgumentException.Create('Запрос слишком длинный.');
  Tokens := TList<string>.Create;
  try
    Pattern := '';
    for var Match in TRegEx.Matches(Phrase, '(?:' + WordCharacterPattern + '|\*)+') do
    begin
      Term := TRegEx.Replace(Match.Value, '\*+', '*');
      if Term='*' then Continue;
      if Term.IndexOf('*')<>Term.LastIndexOf('*') then
        raise EArgumentException.Create('Укажите не больше одной звёздочки в слове.');
      Tokens.Add(Term);
      if Pattern<>'' then Pattern := Pattern + WordSeparatorPattern;
      Pattern := Pattern + Term.Replace('*', WordCharacterPattern + '*');
      HasMask := HasMask or Term.Contains('*');
    end;
    Terms := Tokens.ToArray;
  finally Tokens.Free; end;
  Result := Length(Terms)>0;
  if Result then
    Expression := TRegEx.Create('(?<!' + WordCharacterPattern + ')' +
      Pattern + '(?!' + WordCharacterPattern + ')', [roIgnoreCase]);
end;

end.
