// Actual settings actions against the wrapper-owned profile. No script is launched.
// Include after FilterCaptionTests.inc for TFCTModalProbe.
procedure TestSettingsWorkflowAudit;
var Form: TfrmSettings; Probe: TFCTModalProbe; SavedScripts: TScripts;
  SavedDefault, SavedMinutes, Value, Parsed, ExpectedDefault: Integer; SavedChecks, SavedTheme: Boolean;
  ScriptPath: string;
  SavedLastCheck: TDateTime;
  TargetPPI, BasePPI, BaseWidth, BaseFontHeight: Integer;

  procedure DeleteRow(Index: Integer);
  begin
    Form.lvScripts.Items[Index].Selected := True;
    Form.btnDeleteScriptClick(nil);
  end;

begin
  RequireIsolatedRegression;
  SavedScripts := TScripts.Create; SavedScripts.Assign(Settings.Scripts);
  SavedDefault := Settings.DefaultScript; SavedMinutes := Settings.ProgramUpdateMinutes;
  SavedChecks := Settings.CheckUpdate; SavedTheme := MHLThemeDark;
  SavedLastCheck := Settings.ProgramUpdateLastCheckUTC;
  // Keep scheduler tests deterministic and prevent a real HTTP check while
  // the optional visual inspection leaves this temporary form open.
  Settings.ProgramUpdateLastCheckUTC := TTimeZone.Local.ToUniversalTime(Now);
  Form := nil; Probe := nil;
  try
    // Reopen an interval large enough for Windows to insert a thousands
    // separator, then save through the actual validated button handler.
    for var CaseIndex := 0 to 2 do
    begin
      Value := TArray<Integer>.Create(1000,1020,525600)[CaseIndex];
      Settings.CheckUpdate := True; Settings.ProgramUpdateMinutes := Value;
      SetMHLTheme(CaseIndex = 1);
      Form := TfrmSettings.Create(nil);
      try
        Form.LoadSetting; Form.Show;
        Form.tvSections.Select(Form.tvSections.Items[Form.tsInternet.PageIndex]);
        Application.ProcessMessages;
        // Showing the tab and applying a VCL style can recreate its handle and
        // restore the physical monitor DPI. Simulate DPI only after that work.
        TargetPPI := 96 + CaseIndex * 48;
        BasePPI := Form.edProgramInterval.Font.PixelsPerInch;
        BaseWidth := Form.edProgramInterval.Width;
        BaseFontHeight := Abs(Form.edProgramInterval.Font.Height);
        Form.ScaleForPPI(TargetPPI);
        Require((Form.Font.PixelsPerInch = TargetPPI) and
          (Form.edProgramInterval.Font.PixelsPerInch = TargetPPI),
          'Settings form and interval fonts did not adopt the requested scale');
        Require(Abs(Form.edProgramInterval.Width - MulDiv(BaseWidth, TargetPPI, BasePPI)) <= 2,
          'Settings interval geometry did not scale');
        Require(Abs(Abs(Form.edProgramInterval.Font.Height) -
          MulDiv(BaseFontHeight, TargetPPI, BasePPI)) <= 1,
          'Settings interval font height did not scale');
        var Sites := Form.btnWebSearchSites;
        Require(Sites.Showing and Sites.Enabled and (Sites.Parent = Form.cbBookWebSearch.Parent) and
          (Sites.Left >= Form.cbBookWebSearch.BoundsRect.Right) and (Sites.Top >= 0) and
          (Sites.BoundsRect.Right <= Sites.Parent.ClientWidth) and
          (Sites.BoundsRect.Bottom <= Sites.Parent.ClientHeight),
          Format('Internet settings clip or cover the search sites button at %d DPI',[TargetPPI]));
        Writeln('PASS Internet settings show the search sites button at ',TargetPPI,' DPI');
        Require((Form.cbProgramInterval.ItemIndex = 8) and
          not Form.udProgramInterval.Thousands and
          TryStrToInt(Form.edProgramInterval.Text,Parsed) and (Parsed = Value),
          'Reopened custom update interval is not a valid plain integer: ' + Form.edProgramInterval.Text);
        Form.SaveSettingsClick(nil);
        Require(Settings.CheckUpdate and (Settings.ProgramUpdateMinutes = Value),
          'Saving other settings changed a custom update interval');
        Settings.SaveSettings; Settings.LoadSettings;
        Require(Settings.CheckUpdate and (Settings.ProgramUpdateMinutes = Value),
          'Custom update interval did not survive profile save/reload');
        Writeln('PASS settings custom update interval ',Value,
          ' survives actual load/save/reload at ',96 + CaseIndex * 48,' DPI dark=',Ord(MHLThemeDark));
      finally FreeAndNil(Form); end;
    end;

    Settings.Scripts.Clear;
    ScriptPath := Settings.AppPath + 'unused-tool-fixture.cmd';
    Settings.Scripts.Add('First export',ScriptPath,'first');
    Settings.Scripts.Add('Second export',ScriptPath,'second');
    Settings.Scripts.Add('Selected export',ScriptPath,'third');
    Settings.DefaultScript := 3;
    SetMHLTheme(False); Form := TfrmSettings.Create(nil); Form.LoadSetting;
    Form.Show; Form.tvSections.Select(Form.tvSections.Items[Form.tsScripts.PageIndex]);
    Application.ProcessMessages;
    Probe := TFCTModalProbe.Create('TfrmEditScript','Добавление скрипта',
      procedure(Popup: TForm)
      var Editor: TfrmEditScript;
      begin
        Editor := TfrmEditScript(Popup);
        Require((Editor.Title = '') and (Editor.Path = ''),'New script inherited another editor value');
        Editor.Title := 'Инструмент ё 中文'; Editor.Path := ScriptPath;
        Editor.Params := '--literal "путь с пробелами"'; Editor.Standalone := True;
        Editor.btnSaveClick(nil);
      end);
    try
      Form.btnAddScriptClick(nil);
      Require(Probe.Completed and (Form.lvScripts.Items.Count = 4) and
        (Form.lvScripts.Items[3].Caption = 'Инструмент ё 中文') and
        (NativeInt(Form.lvScripts.Items[3].Data) = 1) and (Form.cbDefaultAction.ItemIndex = 3),
        'Actual Add script action failed or changed the selected default');
    finally FreeAndNil(Probe); end;
    Writeln('PASS settings Add script opens the actual editor with its own caption and preserves Unicode, mode and default');

    SetMHLTheme(True); Form.ScaleForPPI(192);
    Form.lvScripts.Items[2].Selected := True;
    Probe := TFCTModalProbe.Create('TfrmEditScript','Изменение параметров скрипта',
      procedure(Popup: TForm)
      var Editor: TfrmEditScript;
      begin
        Editor := TfrmEditScript(Popup);
        Writeln('TRACE script edit scale'); Flush(Output);
        Editor.ScaleForPPI(192);
        Writeln('TRACE script edit values'); Flush(Output);
        Require((Editor.Title = 'Selected export') and (Editor.Params = 'third') and
          not Editor.Standalone,'Actual script editor loaded another row');
        Editor.Title := 'Выбранный экспорт ё'; Editor.Params := 'changed';
        Writeln('TRACE script edit save'); Flush(Output);
        Editor.btnSaveClick(nil);
        Writeln('TRACE script edit callback complete'); Flush(Output);
      end);
    try
      Form.btnEditScriptClick(nil);
      Writeln('TRACE script edit modal returned'); Flush(Output);
      Require(Probe.Completed and (Form.lvScripts.Items.Count = 4) and
        (Form.lvScripts.Items[2].Caption = 'Выбранный экспорт ё') and
        (Form.lvScripts.Items[2].SubItems[1] = 'changed') and
        (Form.cbDefaultAction.Items[3] = 'Выбранный экспорт ё') and (Form.cbDefaultAction.ItemIndex = 3),
        'Actual Edit script action lost its default or failed to save the selected row');
    finally FreeAndNil(Probe); end;
    Writeln('PASS settings Edit script opens the selected row, saves Unicode and keeps the renamed default at 192 DPI in dark theme');

    Probe := TFCTModalProbe.Create('TfrmEditScript','Изменение параметров скрипта',
      procedure(Popup: TForm)
      var Editor: TfrmEditScript;
      begin
        Editor := TfrmEditScript(Popup); Editor.Title := 'Discarded';
        Editor.Params := 'discarded'; Editor.Standalone := True;
        Editor.ModalResult := mrCancel;
      end);
    try
      Form.btnEditScriptClick(nil);
      Require(Probe.Completed and (Form.lvScripts.Items[2].Caption = 'Выбранный экспорт ё') and
        (Form.lvScripts.Items[2].SubItems[1] = 'changed') and
        (NativeInt(Form.lvScripts.Items[2].Data) = 0) and (Form.cbDefaultAction.ItemIndex = 3),
        'Canceling script editing changed saved values');
    finally FreeAndNil(Probe); end;
    Writeln('PASS settings Cancel script editing leaves title, arguments, mode and default unchanged');

    DeleteRow(0);
    Require((Form.cbDefaultAction.ItemIndex = 2) and
      (Form.cbDefaultAction.Text = 'Выбранный экспорт ё'),
      'Deleting an earlier script reset the unrelated default');
    DeleteRow(2);
    Require((Form.cbDefaultAction.ItemIndex = 2) and
      (Form.cbDefaultAction.Text = 'Выбранный экспорт ё'),
      'Deleting a later script reset the unrelated default');
    Form.SaveSettingsClick(nil); Settings.SaveSettings; Settings.LoadSettings;
    Require((Settings.Scripts.Count = 2) and (Settings.DefaultScript = 2) and
      (Settings.Scripts[1].Title = 'Выбранный экспорт ё'),
      'The preserved default did not survive profile save/reload');
    Form.LoadSetting; DeleteRow(1);
    Require((Form.cbDefaultAction.ItemIndex = 0) and (Form.lvScripts.Items.Count = 1),
      'Deleting the selected default did not fall back to the standard action');
    Writeln('PASS settings deleting other scripts preserves the default by identity; deleting that default restores Standard');

    for var DefaultChoice := 0 to 4 do
      for var Removed := 0 to 3 do
      begin
        Settings.Scripts.Clear;
        for var Index := 0 to 3 do
          Settings.Scripts.Add('Script ' + IntToStr(Index),ScriptPath,'unused');
        Settings.DefaultScript := DefaultChoice; Form.LoadSetting;
        Form.lvScripts.Selected := nil; Form.btnDeleteScriptClick(nil);
        Require((Form.lvScripts.Items.Count = 4) and (Form.cbDefaultAction.ItemIndex = DefaultChoice),
          'Delete without a selected script changed the list or default');
        ExpectedDefault := DefaultChoice;
        if ExpectedDefault = Removed + 1 then ExpectedDefault := 0
        else if ExpectedDefault > Removed + 1 then Dec(ExpectedDefault);
        DeleteRow(Removed);
        Require((Form.lvScripts.Items.Count = 3) and (Form.cbDefaultAction.ItemIndex = ExpectedDefault),
          Format('Incorrect default after deleting row %d with default %d',[Removed,DefaultChoice]));
        if ExpectedDefault > 0 then
          Require(Form.cbDefaultAction.Text = 'Script ' + IntToStr(DefaultChoice - 1),
            'The surviving default now names a different command');
        Form.SaveSettingsClick(nil); Settings.SaveSettings; Settings.LoadSettings;
        Require(Settings.DefaultScript = ExpectedDefault,'Deleting a script persisted an incorrect ScriptIndex');
        if ExpectedDefault > 0 then
          Require(Settings.Scripts[ExpectedDefault - 1].Title = 'Script ' + IntToStr(DefaultChoice - 1),
            'Profile reload changed the default command identity');
      end;
    Writeln('PASS settings delete boundaries cover no selection, Standard, first/middle/last default and every removed row with profile reload (20 combinations)');
    if ParamStr(2) = 'visual' then
    begin
      Form.LoadSetting; SetMHLTheme(True);
      Writeln('VISUAL isolated settings workflow at 192 DPI; close with Cancel'); Flush(Output);
      Form.ShowModal;
    end;
  finally
    Probe.Free; Form.Free;
    Settings.Scripts.Assign(SavedScripts); SavedScripts.Free;
    Settings.DefaultScript := SavedDefault; Settings.ProgramUpdateMinutes := SavedMinutes;
    Settings.CheckUpdate := SavedChecks;
    Settings.ProgramUpdateLastCheckUTC := SavedLastCheck; Settings.SaveSettings;
    SetMHLTheme(SavedTheme);
  end;
end;
