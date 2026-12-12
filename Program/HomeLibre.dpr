(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov aka Koreec (oleksiy.penkov@gmail.com)
  *
  *  MIT License
  *
  * Permission is hereby granted, free of charge, to any person obtaining a copy
  * of this software and associated documentation files (the "Software"), to deal
  * in the Software without restriction, including without limitation the rights
  * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
  * copies of the Software, and to permit persons to whom the Software is
  * furnished to do so, subject to the following conditions:
  *
  * The above copyright notice and this permission notice shall be included in all
  * copies or substantial portions of the Software.
  *
  * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
  * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
  * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
  * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
  * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
  * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
  * SOFTWARE.
  *
  * Author(s)           Oleksiy Penkov (oleksiy.penkov@gmail.com)
  *                     Nick Rymanov (nrymanov@gmail.com)
  *                     eg_
  *
  * Home: https://github.com/OleksiyPenkov/myhomelib
  *
  * $Id: MyhomeLib.dpr 1128 2013-06-27 08:07:15Z koreec $
  *
  * History
  *
  ****************************************************************************** *)

program HomeLibre;

{$R 'HomeLibre.dres'}

uses
{$IFDEF USE_FASTMM5}
  FastMM5,
{$ENDIF}
  Forms, System.SysUtils, Winapi.Windows,
  unit_FormatComponents in 'Units\unit_FormatComponents.pas',
  unit_ZstdRuntime in 'Units\unit_ZstdRuntime.pas',
  unit_CatalogComponents in 'Units\unit_CatalogComponents.pas',
  frm_MCPSetup in 'Forms\frm_MCPSetup.pas',
  IMouse,
  unit_StaticTip in '..\Components\MHLComponents\unit_StaticTip.pas',
  files_list in '..\Components\MHLComponents\files_list.pas',
  unit_AutoCompleteEdit in '..\Components\MHLComponents\unit_AutoCompleteEdit.pas',
  unit_MHLHelpers in '..\Components\MHLComponents\unit_MHLHelpers.pas',
  fictionbook_21 in '..\Components\MHLComponents\fictionbook_21.pas',
  unit_FB2Utils in '..\Components\MHLComponents\unit_FB2Utils.pas',
  BookInfoPanel in '..\Components\MHLComponents\BookInfoPanel.pas',
  MHLLinkLabel in '..\Components\MHLComponents\MHLLinkLabel.pas',
  MHLSplitter in '..\Components\MHLComponents\MHLSplitter.pas',
  BookTreeView in '..\Components\MHLComponents\BookTreeView.pas',
  MHLSimplePanel in '..\Components\MHLComponents\MHLSimplePanel.pas',
  MHLButtonedEdit in '..\Components\MHLComponents\MHLButtonedEdit.pas',
  FBDDocument in '..\Components\MHLComponents\FBDDocument.pas',
  fbd_xml in '..\Components\MHLComponents\fbd_xml.pas',
  FBDAuthorTable in '..\Components\MHLComponents\FBDAuthorTable.pas' {frmEditAuthorFull},
  unit_MHLExternalTools in '..\Components\MHLComponents\unit_MHLExternalTools.pas',
  unit_MHLArchiveHelpers in '..\Components\MHLComponents\unit_MHLArchiveHelpers.pas',
  unit_FLibraryCompat in '..\Components\MHLComponents\unit_FLibraryCompat.pas',
  unit_BookGallery in '..\Components\MHLComponents\unit_BookGallery.pas',
  unit_AuthorInfo in 'Units\unit_AuthorInfo.pas',
  unit_ReaderFormats in 'Units\unit_ReaderFormats.pas',
  unit_ReaderMIME in 'Units\unit_ReaderMIME.pas',
  unit_ReaderLaunch in 'Units\unit_ReaderLaunch.pas',
  unit_ReaderOffice in 'Units\unit_ReaderOffice.pas',
  unit_ReaderDOC in 'Units\unit_ReaderDOC.pas',
  unit_ReaderCache in 'Units\unit_ReaderCache.pas',
  unit_ReaderKindle in 'Units\unit_ReaderKindle.pas',
  unit_ReaderLegacy in 'Units\unit_ReaderLegacy.pas',
  unit_SeriesAliases in 'Units\unit_SeriesAliases.pas',
  frm_CatalogNameMerge in 'Forms\frm_CatalogNameMerge.pas',
  unit_SeriesAliasMatching in 'Units\unit_SeriesAliasMatching.pas',
  unit_BookMetadataCache in 'Units\unit_BookMetadataCache.pas',
  unit_BookCache in 'Units\unit_BookCache.pas',
  unit_Diagnostics in 'Units\unit_Diagnostics.pas',
  unit_ExportImageQuality in 'Units\unit_ExportImageQuality.pas',
  unit_BookSendOptions in 'Units\unit_BookSendOptions.pas',
  unit_BookSavePolicy in 'Units\unit_BookSavePolicy.pas',
  unit_BookSendEstimates in 'Units\unit_BookSendEstimates.pas',
  unit_BookSaveContinuation in 'Units\unit_BookSaveContinuation.pas',
  unit_SevenZipDeletionPlan in 'Units\unit_SevenZipDeletionPlan.pas',
  unit_ZipMemberDeletion in 'Units\unit_ZipMemberDeletion.pas',
  unit_ArchiveDeletionQueue in 'Units\unit_ArchiveDeletionQueue.pas',
  unit_BookDeletionMembers in 'Units\unit_BookDeletionMembers.pas',
  unit_BookDeletionInventory in 'Units\unit_BookDeletionInventory.pas',
  unit_BookDeletionPreparation in 'Units\unit_BookDeletionPreparation.pas',
  unit_BookDeletionSelection in 'Units\unit_BookDeletionSelection.pas',
  unit_MissingBookRecords in 'Units\unit_MissingBookRecords.pas',
  unit_BookDeletionDialog in 'Units\unit_BookDeletionDialog.pas',
  unit_BookDeletionReferences in 'Units\unit_BookDeletionReferences.pas',
  unit_BookDeletionBinding in 'Units\unit_BookDeletionBinding.pas',
  unit_BookDeletionOperation in 'Units\unit_BookDeletionOperation.pas',
  unit_BookOutput in 'Units\unit_BookOutput.pas',
  unit_BookCollisionDialog in 'Units\unit_BookCollisionDialog.pas',
  unit_BookConversionRequirements in 'Units\unit_BookConversionRequirements.pas',
  unit_BookEstimateReport in 'Units\unit_BookEstimateReport.pas',
  unit_EpubPdfRuntime in 'Units\unit_EpubPdfRuntime.pas',
  unit_ReaderBookSkin in 'Units\unit_ReaderBookSkin.pas',
  unit_ReaderLookup in 'Units\unit_ReaderLookup.pas',
  unit_WebSearchSites in 'Units\unit_WebSearchSites.pas',
  frm_WebSearchSites in 'Forms\frm_WebSearchSites.pas',
  unit_ReaderAdapters in 'Units\unit_ReaderAdapters.pas',
  unit_BookExportPlan in 'Units\unit_BookExportPlan.pas',
  unit_BookExportResults in 'Units\unit_BookExportResults.pas',
  unit_BookExportSelection in 'Units\unit_BookExportSelection.pas',
  unit_BookCoverGrid in 'Units\unit_BookCoverGrid.pas',
  unit_BookFbdCopies in 'Units\unit_BookFbdCopies.pas',
  frm_BookFbdCopies in 'Forms\frm_BookFbdCopies.pas',
  unit_BookSearchPanel in 'Units\unit_BookSearchPanel.pas',
  unit_SearchQueryModeControl in 'Units\unit_SearchQueryModeControl.pas',
  unit_LegacyUserDataPreview in 'Units\unit_LegacyUserDataPreview.pas',
  frm_LegacyUserDataPreview in 'Forms\frm_LegacyUserDataPreview.pas',
  unit_MHLOperationStatus in '..\Components\MHLComponents\unit_MHLOperationStatus.pas',
  unit_ReaderCSS in 'Units\unit_ReaderCSS.pas',
  unit_ReaderAnnotations in 'Units\unit_ReaderAnnotations.pas',
  unit_ReaderDocument in 'Units\unit_ReaderDocument.pas',
  unit_ReaderRTF in 'Units\unit_ReaderRTF.pas',
  unit_ReaderPageSelection in 'Units\unit_ReaderPageSelection.pas',
  unit_ReaderFontDownloads in 'Units\unit_ReaderFontDownloads.pas',
  unit_BookConversion in 'Units\unit_BookConversion.pas',
  unit_AtomicIniFile in 'Units\unit_AtomicIniFile.pas',
  unit_AuthorFavorites in 'Units\unit_AuthorFavorites.pas',
  unit_AuthorFavoriteRefresh in 'Units\unit_AuthorFavoriteRefresh.pas',
  unit_ReaderFonts in 'Units\unit_ReaderFonts.pas',
  unit_ReaderFontFallback in 'Units\unit_ReaderFontFallback.pas',
  unit_ReaderPDF in 'Units\unit_ReaderPDF.pas',
  unit_PDFProtocol in 'Units\unit_PDFProtocol.pas',
  unit_ReaderPDFWorker in 'Units\unit_ReaderPDFWorker.pas',
  unit_ReaderPDFAsync in 'Units\unit_ReaderPDFAsync.pas',
  unit_ReaderRaster in 'Units\unit_ReaderRaster.pas',
  unit_ReaderDjvu in 'Units\unit_ReaderDjvu.pas',
  unit_DjvuProtocol in 'Units\unit_DjvuProtocol.pas',
  unit_ReaderDjvuNative in 'Units\unit_ReaderDjvuNative.pas',
  unit_ReaderRichEdit in 'Units\unit_ReaderRichEdit.pas',
  unit_ReaderPalette in 'Units\unit_ReaderPalette.pas',
  unit_ReaderSession in 'Units\unit_ReaderSession.pas',
  unit_ReaderSessionRunner in 'Units\unit_ReaderSessionRunner.pas',
  frm_BuiltinReader in 'Forms\frm_BuiltinReader.pas',
  frm_StoryReader in 'Forms\frm_StoryReader.pas',
  unit_BookColumnFilters in 'Units\unit_BookColumnFilters.pas',
  unit_BookViewSessions in 'Units\unit_BookViewSessions.pas',
  unit_CatalogSources in 'Units\unit_CatalogSources.pas',
  unit_CollectionSpace in 'Units\unit_CollectionSpace.pas',
  unit_CollectionMerge in 'Units\unit_CollectionMerge.pas',
  unit_CollectionBackup in 'Units\unit_CollectionBackup.pas',
  unit_CollectionPacking in 'Units\unit_CollectionPacking.pas',
  unit_LibraryUpdateContinuation in 'Units\unit_LibraryUpdateContinuation.pas',
  unit_CollectionPackingInpx in 'Units\unit_CollectionPackingInpx.pas',
  unit_BookDuplicates in 'Units\unit_BookDuplicates.pas',
  unit_MetadataSyncTypes in 'Units\unit_MetadataSyncTypes.pas',
  unit_MetadataReadCache in 'Units\unit_MetadataReadCache.pas',
  unit_MetadataScanReader in 'Units\unit_MetadataScanReader.pas',
  unit_ReaderNoteBooks in 'Units\unit_ReaderNoteBooks.pas',
  unit_CollectionMetadataSync in 'UtilsImpl\unit_CollectionMetadataSync.pas',
  frm_BookMetadataFill in 'Forms\frm_BookMetadataFill.pas',
  frm_AuthorInformation in 'Forms\frm_AuthorInformation.pas',
  frm_CatalogSources in 'Forms\frm_CatalogSources.pas',
  frm_CollectionBackup in 'Forms\frm_CollectionBackup.pas',
  frm_CollectionPackingProgress in 'Forms\frm_CollectionPackingProgress.pas',
  frm_BookDuplicates in 'Forms\frm_BookDuplicates.pas',
  frm_AuthorFavorites in 'Forms\frm_AuthorFavorites.pas',
  frm_main in 'Forms\frm_main.pas' {frmMain},
  dm_user in 'DataModules\dm_user.pas' {DMUser: TDataModule},
  unit_MHLTheme,
  unit_Globals in 'Units\unit_Globals.pas',
  unit_MetabibWriter in 'Units\unit_MetabibWriter.pas',
  unit_ProgramUpdates in 'Units\unit_ProgramUpdates.pas',
  unit_UpdateNotes in 'Units\unit_UpdateNotes.pas',
  unit_UpdateTextCache in 'Units\unit_UpdateTextCache.pas',
  unit_ComponentUpdates in 'Units\unit_ComponentUpdates.pas',
  unit_UpdateAuthenticity in 'Units\unit_UpdateAuthenticity.pas',
  unit_ProgramUpdatePaths in 'Units\unit_ProgramUpdatePaths.pas',
  unit_ProfileIni in 'Units\unit_ProfileIni.pas',
  unit_ProgramUpdateInstaller in 'Units\unit_ProgramUpdateInstaller.pas',
  unit_ComponentRemoval in 'Units\unit_ComponentRemoval.pas',
  unit_IBKRuntime in 'Units\unit_IBKRuntime.pas',
  frm_ProgramUpdate in 'Forms\frm_ProgramUpdate.pas',
  frm_ComponentMaintenance in 'Forms\frm_ComponentMaintenance.pas',
  frm_settings in 'Forms\frm_settings.pas' {frmSettings},
  frm_OPDS in 'Forms\frm_OPDS.pas',
  frm_CollectionTextSearch in 'Forms\frm_CollectionTextSearch.pas',
  frm_LiveFolders in 'Forms\frm_LiveFolders.pas',
  unit_LiveFolders in 'Units\unit_LiveFolders.pas',
  unit_LiveFolderScan in 'Units\unit_LiveFolderScan.pas',
  unit_OPDSServer in 'Units\unit_OPDSServer.pas',
  unit_OPDSTlsTransport in 'Units\unit_OPDSTlsTransport.pas',
  frm_about in 'Forms\frm_about.pas' {frmAbout},
  frm_statistic in 'Forms\frm_statistic.pas' {frmStat},
  unit_PrevInst in 'Units\unit_PrevInst.pas',
  unit_ExplorerImport in 'Units\unit_ExplorerImport.pas',
  frm_bases in 'Forms\frm_bases.pas' {frmBases},
  frm_book_info in 'Forms\frm_book_info.pas' {frmBookDetails},
  frm_splash in 'Forms\frm_splash.pas' {frmSplash},
  frm_add_nonfb2 in 'Forms\frm_add_nonfb2.pas' {frmAddnonfb2},
  frm_edit_book_info in 'Forms\Editors\frm_edit_book_info.pas' {frmEditBookInfo},
  frm_genre_tree in 'Forms\frm_genre_tree.pas' {frmGenreTree},
  unit_TreeUtils in 'Units\unit_TreeUtils.pas',
  frm_edit_reader in 'Forms\Editors\frm_edit_reader.pas' {frmEditReader},
  unit_MHL_strings in 'Units\unit_MHL_strings.pas',
  frm_edit_script in 'Forms\Editors\frm_edit_script.pas' {frmEditScript},
  unit_Settings in 'Units\unit_Settings.pas',
  unit_Readers in 'Units\unit_Readers.pas',
  unit_Scripts in 'Units\unit_Scripts.pas',
  unit_Errors in 'Units\unit_Errors.pas',
  unit_Consts in 'Units\unit_Consts.pas',
  unit_WorkerThread in 'ImportImpl\unit_WorkerThread.pas',
  unit_Import in 'ImportImpl\unit_Import.pas',
  unit_BookImportScan in 'ImportImpl\unit_BookImportScan.pas',
  frm_BookImport in 'Forms\frm_BookImport.pas',
  frm_ImportIssues in 'Forms\frm_ImportIssues.pas',
  frm_BaseProgressForm in 'ImportImpl\frm_BaseProgressForm.pas' {ProgressFormBase},
  frm_ImportProgressForm in 'ImportImpl\frm_ImportProgressForm.pas' {ImportProgressForm},
  unit_ImportFBDThread in 'ImportImpl\unit_ImportFBDThread.pas',
  unit_Helpers in 'Units\unit_Helpers.pas',
  unit_HelpTopics in 'Units\unit_HelpTopics.pas',
  frm_ImportProgressFormEx in 'ImportImpl\frm_ImportProgressFormEx.pas' {ImportProgressFormEx},
  unit_ImportFB2ThreadBase in 'ImportImpl\unit_ImportFB2ThreadBase.pas',
  unit_ImportInpxThread in 'ImportImpl\unit_ImportInpxThread.pas',
  unit_InpLineReader in 'ImportImpl\unit_InpLineReader.pas',
  unit_ImportMetabibThread in 'ImportImpl\unit_ImportMetabibThread.pas',
  unit_ExportMetabibThread in 'ImportImpl\unit_ExportMetabibThread.pas',
  unit_Export in 'ImportImpl\unit_Export.pas',
  frm_ExportProgressForm in 'ImportImpl\frm_ExportProgressForm.pas' {ExportProgressForm},
  frm_SyncOnLineProgressForm in 'UtilsImpl\frm_SyncOnLineProgressForm.pas' {SyncOnLineProgressForm},
  unit_SyncOnLineThread in 'UtilsImpl\unit_SyncOnLineThread.pas',
  unit_Utils in 'UtilsImpl\unit_Utils.pas',
  frm_ExportToDeviceProgressForm in 'UtilsImpl\frm_ExportToDeviceProgressForm.pas' {ExportToDeviceProgressForm},
  unit_ExportToDevice in 'UtilsImpl\unit_ExportToDevice.pas',
  unit_ExportToDeviceThread in 'UtilsImpl\unit_ExportToDeviceThread.pas',
  frame_DecorativePageBase in 'Wizards\Base\frame_DecorativePageBase.pas' {DecorativePageBase: TFrame},
  frame_InteriorPageBase in 'Wizards\Base\frame_InteriorPageBase.pas' {InteriorPageBase: TFrame},
  frame_NCWWelcom in 'Wizards\NewCollection\frame_NCWWelcom.pas' {frameNCWWelcom: TFrame},
  frm_MHLWizardBase in 'Wizards\Base\frm_MHLWizardBase.pas' {MHLWizardBase},
  frame_NCWOperation in 'Wizards\NewCollection\frame_NCWOperation.pas' {frameNCWOperation: TFrame},
  frame_NCWFinish in 'Wizards\NewCollection\frame_NCWFinish.pas' {frameNCWFinish: TFrame},
  frame_NCWInpxSource in 'Wizards\NewCollection\frame_NCWInpxSource.pas' {frameNCWInpxSource: TFrame},
  frame_NCWCollectionNameAndLocation in 'Wizards\NewCollection\frame_NCWCollectionNameAndLocation.pas' {frameNCWNameAndLocation: TFrame},
  frame_NCWSelectGenreFile in 'Wizards\NewCollection\frame_NCWSelectGenreFile.pas' {frameNCWSelectGenreFile: TFrame},
  frame_NCWProgress in 'Wizards\NewCollection\frame_NCWProgress.pas' {frameNCWProgress: TFrame},
  frame_WizardPageBase in 'Wizards\Base\frame_WizardPageBase.pas' {WizardPageBase: TFrame},
  unit_NCWParams in 'Wizards\NewCollection\unit_NCWParams.pas',
  unit_fb2ToText in 'UtilsImpl\unit_fb2ToText.pas',
  unit_SyncFoldersThread in 'UtilsImpl\unit_SyncFoldersThread.pas',
  unit_libupdateThread in 'UtilsImpl\unit_libupdateThread.pas',
  unit_DownloadBooksThread in 'DwnldImpl\unit_DownloadBooksThread.pas',
  frm_DownloadProgressForm in 'DwnldImpl\frm_DownloadProgressForm.pas' {DownloadProgressForm},
  unit_Columns in 'Units\unit_Columns.pas',
  unit_DownloadManagerThread in 'DwnldImpl\unit_DownloadManagerThread.pas',
  unit_Messages in 'Units\unit_Messages.pas',
  unit_Lib_Updates in 'Units\unit_Lib_Updates.pas',
  frm_editor in 'Forms\Editors\frm_editor.pas' {frmEditor},
  unit_SearchUtils in 'Units\unit_SearchUtils.pas',
  unit_ExportINPXThread in 'ImportImpl\unit_ExportINPXThread.pas',
  frm_info_popup in 'Forms\frm_info_popup.pas' {frmInfoPopup},
  frm_search in 'Forms\frm_search.pas' {frmBookSearch},
  unit_ReviewParser in 'Units\unit_ReviewParser.pas',
  unit_BookReviewPreview in 'Units\unit_BookReviewPreview.pas',
  unit_WriteFb2Info in 'Units\unit_WriteFb2Info.pas',
  unit_BookMetadataFile in 'Units\unit_BookMetadataFile.pas',
  unit_ImportFB2Thread in 'ImportImpl\unit_ImportFB2Thread.pas',
  frm_ConverToFBD in 'Forms\frm_ConverToFBD.pas' {frmConvertToFBD},
  frm_author_list in 'Forms\frm_author_list.pas' {frmAuthorList},
  frm_edit_author in 'Forms\Editors\frm_edit_author.pas' {frmEditAuthorData},
  frm_create_mask in 'Forms\Editors\frm_create_mask.pas' {frmCreateMask},
  unit_Downloader in 'DwnldImpl\unit_Downloader.pas',
  frame_NCWDownload in 'Wizards\NewCollection\frame_NCWDownload.pas' {frameNCWDownload: TFrame},
  unit_Templater in 'Units\unit_Templater.pas',
  unit_TemplaterInternal in 'Units\unit_TemplaterInternal.pas',
  unit_SearchPresets in 'Units\unit_SearchPresets.pas',
  unit_UserData in 'Units\unit_UserData.pas',
  unit_xmlUtils in 'Units\unit_xmlUtils.pas',
  unit_ZstdStream in 'Units\unit_ZstdStream.pas',
  unit_MetabibReader in 'Units\unit_MetabibReader.pas',
  frm_EditGroup in 'Forms\Editors\frm_EditGroup.pas' {frmEditGroup},
  unit_Logger in 'Units\unit_Logger.pas',
  unit_Localization in 'Units\unit_Localization.pas',
  unit_LangSignature in 'Units\unit_LangSignature.pas',
  unit_Interfaces in 'Units\unit_Interfaces.pas',
  SQLite3 in 'DAO\SQLite\Lib\SQLite3.pas',
  SQLite3UDF in 'DAO\SQLite\Lib\SQLite3UDF.pas',
  SQLiteProfile in 'DAO\SQLite\Lib\SQLiteProfile.pas',
  SQLiteWrap in 'DAO\SQLite\Lib\SQLiteWrap.pas',
  unit_Database_SQLite in 'DAO\SQLite\unit_Database_SQLite.pas',
  unit_SQLiteUtils in 'DAO\SQLite\unit_SQLiteUtils.pas',
  unit_ProgressEngine in 'Units\unit_ProgressEngine.pas',
  unit_ProgressBarEx in 'Units\unit_ProgressBarEx.pas',
  unit_MHLGenerics in 'Units\unit_MHLGenerics.pas',
  frm_NewCollectionWizard in 'Wizards\NewCollection\frm_NewCollectionWizard.pas' {NewCollectionWizard},
  unit_CollectionWorkerThread in 'ImportImpl\unit_CollectionWorkerThread.pas',
  unit_IndexPublisherSeriesThread in 'UtilsImpl\unit_IndexPublisherSeriesThread.pas',
  unit_PublisherSeriesSource in 'UtilsImpl\unit_PublisherSeriesSource.pas',
  unit_PublisherSeriesView in 'Forms\unit_PublisherSeriesView.pas',
  unit_PublisherList in 'Forms\unit_PublisherList.pas',
  unit_Events in 'Units\unit_Events.pas',
  frm_DeleteCollection in 'Forms\frm_DeleteCollection.pas' {dlgDeleteCollection},
  frm_UpdateFromFile in 'Forms\frm_UpdateFromFile.pas' {dlgUpdateFromFile},
  unit_ImportOldUserData in 'Units\unit_ImportOldUserData.pas',
  unit_SystemDatabase_SQLite in 'DAO\SQLite\unit_SystemDatabase_SQLite.pas',
  unit_ColorTabs in 'Units\unit_ColorTabs.pas',
  unit_Database_Abstract in 'DAO\unit_Database_Abstract.pas',
  unit_SystemDatabase_Abstract in 'DAO\unit_SystemDatabase_Abstract.pas',
  unit_BookInfoPreview in 'Units\unit_BookInfoPreview.pas',
  unit_StartupCatalog in 'Units\unit_StartupCatalog.pas',
  unit_treeController in 'Units\unit_treeController.pas',
  unit_MHLHttpClient in 'Units\unit_MHLHttpClient.pas',
  unit_FileMutex in 'Units\unit_FileMutex.pas',
  unit_DownloadView in 'DwnldImpl\unit_DownloadView.pas',
  dm_Images in 'DataModules\dm_Images.pas' {dmImages: TDataModule};

{$R 'HomeLibre.res'}
{$R 'HomeLibreManifest.res'}
// Language catalogs for the locales we ship. Generated before every build by
// embed_lang.cmd; always present, possibly empty. See
// docs/superpowers/specs/2026-08-11-signed-lang-catalogs-design.md.
{$R lang.res}

var
  FirstAppHandle: HWND;
  ExplorerFiles: TArray<string>;

begin
  Application.Initialize;
  InitializeDiagnostics;
  try
   try

  // Must run before any form is constructed, so that every resourcestring and
  // every DFM property is read through the hook. ResolveMHLPaths is used
  // instead of Settings() because DMUser does not exist yet.
  InitLocalization;

  if SameText(ParamStr(1), EXPLORER_IMPORT_SWITCH) and
    not ReadExplorerImportArguments(ExplorerFiles) then
  begin
    MessageBox(0, 'Не удалось получить список файлов из Проводника.', 'HomeLibre', MB_OK or MB_ICONWARNING);
    Exit;
  end;

  // Keep the original instance key while existing installations share the same data.
  if FirstHinstanceRunning(1, 'MyHomeLib.exe', FirstAppHandle) then
  begin
    if (Length(ExplorerFiles) > 0) and not DeliverExplorerImport(FirstAppHandle, ExplorerFiles) then
      MessageBox(0, 'Не удалось передать файлы. Дождитесь запуска этой копии HomeLibre и попробуйте снова.',
        'HomeLibre', MB_OK or MB_ICONWARNING);
    Exit;
  end;

  Application.MainFormOnTaskbar := True;
  Application.Title := 'HomeLibre';
  try
    CompleteCompactPackageNames(ExtractFilePath(ParamStr(0)),PROGRAM_RELEASE_VERSION);
  except
    on E: Exception do LogDiagnosticError('compact-installation',E);
  end;
  // Choose the persisted style before constructing any window. A late switch
  // recreates all VCL handles and exposes the initial light frame at startup.
  Application.CreateForm(TDMUser, DMUser);
  DMUser.Init;
  LogCatalogueStartupPhase('settings-ready');
  SetMHLTheme(Settings.DarkTheme);
  frmSplash := TfrmSplash.Create(Application);
  try
    frmSplash.Show;
    frmSplash.Update; // Update the splash screen to ensure it gets drawn

    // Важно! сначала создаем датамодули и главную форму, а потом - остальные формы!
    Application.CreateForm(TdmImages, dmImages);
    dmImages.ApplyThemeIcons;

    TfrmMain.DeferInitialCollection := True;
    Application.CreateForm(TfrmMain, frmMain);
    Application.HookMainWindow(frmMain.ReceiveExplorerImport);
    LogCatalogueStartupPhase('window-created');

    frmSplash.Hide;
  finally
    frmSplash.Free;
  end;

  frmMain.StartInitialCollectionLoad;
  if Length(ExplorerFiles) > 0 then frmMain.QueueExplorerImport(ExplorerFiles);
  Application.Run;
  except
    on E: Exception do begin LogDiagnosticError('startup-or-main-loop',E); raise; end;
   end;
  finally
    FinalizeMHLTheme;
  end;
end.
