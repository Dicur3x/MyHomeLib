{ HomeLibre. Original project copyright (C) 2008-2026 Oleksiy Penkov. }
unit unit_ReaderTextPhrase;

interface

uses System.RegularExpressions;

function BuildReaderTextPhrase(const Phrase: string; out Words: string;
  out Expression: TRegEx): Boolean;

implementation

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

end.
