(* *****************************************************************************
  *
  * MyHomeLib
  *
  * Copyright (C) 2008-2026 Oleksiy Penkov (aka Koreec)
  *
  * Author(s)           Nick Rymanov (nrymanov@gmail.com)
  * Created             12.02.2010
  * Description         Глобальные константы
  *
  * $Id: unit_Consts.pas 1181 2015-04-01 02:06:36Z koreec $
  *
  * History
  * NickR 15.02.2010    Код переформатирован
  *
  ****************************************************************************** *)

unit unit_Consts;

interface

resourcestring
  rstrNoTitle = 'Без названия';
  rstrUnknownAuthor = 'Неизвестный';

const
  CR = #13;
  LF = #10;
  CRLF = CR + LF;

  MHL_INVALID_ID = -1;

  INVALID_COLLECTION_ID  = MHL_INVALID_ID;
  NO_ACTIVECOLLECTION_ID = MHL_INVALID_ID;
  NO_SERIES_ID           = MHL_INVALID_ID;

  UNVERSIONED_COLLECTION = MHL_INVALID_ID;
  NO_SERIES_TITLE = '';
  MANUAL_PUBLISHER_SERIES_KEY = 'catalogue-manual';
  FAVORITES_GROUP_ID = 1;
  UNKNOWN_GENRE_CODE = '0.0';
  FB2_CUSTOM_GENRE_INFO_TYPE = 'HomeLibre.genre';

  INPX_FIELD_DELIMITER   = Chr(4);
  INPX_ITEM_DELIMITER    = ':';
  INPX_SUBITEM_DELIMITER = ',';

  COLLECTION_EXTENSION_SHORT = 'hlc2';
  COLLECTION_EXTENSION       = '.' + COLLECTION_EXTENSION_SHORT;

  FB2_EXTENSION_SHORT        = 'fb2';
  FB2_EXTENSION              = '.' + FB2_EXTENSION_SHORT;

  ZIP_EXTENSION_SHORT        = 'zip';
  ZIP_EXTENSION              = '.' + ZIP_EXTENSION_SHORT;

  SEVENZIP_EXTENSION_SHORT   = '7z';
  SEVENZIP_EXTENSION         = '.' + SEVENZIP_EXTENSION_SHORT;

  FBD_EXTENSION_SHORT        = 'fbd';
  FBD_EXTENSION              = '.' + FBD_EXTENSION_SHORT;

  FB2ZIP_EXTENSION           = FB2_EXTENSION + ZIP_EXTENSION;
  FB2SEVENZIP_EXTENSION      = FB2_EXTENSION + SEVENZIP_EXTENSION;

  GENRELIST_EXTENSION_SHORT  = 'glst';
  GENRELIST_EXTENSION        = '.' + GENRELIST_EXTENSION_SHORT;

  LATIN_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  CYRILLIC_ALPHABET = 'АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ';

  LATIN_ALPHABET_SEPARATORS = '"A","B","C","D","E","F","G","H","I","J","K","L","M","N","O","P","Q","R","S","T","U","V","W","X","Y","Z"';
  // As UPPER() in SQL doesn't always convert correctly, need alphabet to include lower case letters as well
  CYRILLIC_ALPHABET_SEPARATORS = '"А","Б","В","Г","Д","Е","Ё","Ж","З","И","Й","К","Л","М","Н","О","П","Р","С","Т","У","Ф","Х","Ц","Ч","Ш","Щ","Ъ","Ы","Ь","Э","Ю","Я"'; //,"а","б","в","г","д","е","ё","ж","з","и","й","к","л","м","н","о","п","р","с","т","у","ф","х","ц","ч","ш","щ","ъ","ы","ь","э","ю","я"';

  DATA_DIR_NAME   = 'Data';

  SYSTEM_DATABASE_FILENAME = 'user.dbs2';
  GENRES_FB2_FILENAME = 'genres_fb2' + GENRELIST_EXTENSION;
  GENRES_NONFB2_FILENAME = 'genres_nonfb2'  + GENRELIST_EXTENSION;
  GENRELIST_DIR_NAME = 'tools\genres\';
  SERVER_ERRORLOG_FILENAME = 'server_error.html';
  IMPORT_ERRORLOG_FILENAME = 'import_errors.log';
  // Ukrainian help sits directly in Help\; a translation goes in Help\<locale>\.
  // A subdirectory rather than a filename suffix because the 55 pages link to
  // each other by bare relative name and share one stylesheet -- a suffix
  // scheme would mean rewriting every link in every page.
  APP_HELP_DIR_NAME = 'Help';
  APP_HELP_INDEX = 'index.html';
  APP_HELP_FILENAME = APP_HELP_DIR_NAME + '\' + APP_HELP_INDEX;
  VERINFO_FILENAME = 'version.info';
  STRUCTUREINFO_FILENAME = 'structure.info';
  PROGRAM_VERINFO_FILENAME = 'last_version.info';
  LIBRUSEC_INPX_FILENAME = 'librusec.inpx';
  COLUMNS_STORE_FILENAME = 'columns2.ini';
  DOWNLOADS_STORE_FILENAME = 'downloads.sav';
  DOWNLOAD_ERRORLOG_FILENAME = 'download_errors.log';
  EXPORT_ERRORLOG_FILENAME = 'export_report.log'; // Includes successful conversion notes as well as failures.
  COLLECTIONS_FILENAME = 'collections.ini';
  PRESETS_FILENAME = 'presets.cxml2';
  COLLECTIONINFO_FILENAME = 'collection.info';
  INP_EXTENSION = '.inp';
  EXTRA_INP_FILENAME = 'extra.inp'; // только online: список книг, которых нет в основной базе
  TEMP_FOLDER_NAME = '_HomeLibre';
  WEBP_READER_CACHE_FOLDER = 'webp-png';
  UPDATE_LOGFILE = 'update.log';
  PROGRAM_HOMEPAGE = 'https://github.com/Dicur3x/MyHomeLib';
  PROGRAM_UPDATE_URL = 'https://raw.githubusercontent.com/Dicur3x/MyHomeLib/master/update/last_version.info';

  // Номера вкладок в главном окне ( = tags)
  PAGE_AUTHORS = 0;
  PAGE_SERIES = 1;
  PAGE_GENRES = 2;
  PAGE_SEARCH = 3;
  PAGE_FAVORITES = 4;
  PAGE_DOWNLOAD = 5;    // загрузки
  PAGE_PUBLISHER_SERIES = 6; // logical book-view ID; existing saved IDs stay unchanged

  PAGE_PUBLISHERS = 7;
  PAGE_ALL = 99;

  COL_AUTHOR     = 20;
  COL_TITLE      = 11;
  COL_SERIES     = 12;
  COL_NO         = 13;
  COL_GENRE      = 14;
  COL_SIZE       = 15;
  COL_RATE       = 16;
  COL_DATE       = 17;
  COL_TYPE       = 18;
  COL_COLLECTION = 19;
  COL_LANG       = 21;
  COL_LIBRATE    = 22;
  COL_LIBID      = 23;
  COL_PUBLISHER_SERIES = 24;
  COL_PUBLISHER = 25;
  COL_TRANSLATORS = 26;
  COL_CITY = 27;
  COL_PUBYEAR = 28;
  COL_ISBN = 29;
  COL_PROGRESS = 30;
  COL_LAST_OPENED = 31;

  COL_STATE = 99;

  SECTION_A_TREE = 'COLUMNS_AUTHOR_TREE';
  SECTION_A_FLAT = 'COLUMNS_AUTHOR_FLAT';

  SECTION_S_FLAT = 'COLUMNS_SERIES_FLAT';
  SECTION_PUBLISHER_S_FLAT = 'PublisherSeriesFlat';
  SECTION_PUBLISHERS_FLAT = 'PublishersFlat';
  SECTION_S_TREE = 'COLUMNS_SERIES_TREE';

  SECTION_G_FLAT = 'COLUMNS_GENRES_FLAT';
  SECTION_G_TREE = 'COLUMNS_GENRES_TREE';

  SECTION_F_FLAT = 'COLUMNS_FAVORITES_FLAT';
  SECTION_F_TREE = 'COLUMNS_FAVORITES_TREE';

  SECTION_SR_FLAT = 'COLUMNS_SEARCH_FLAT';
  SECTION_SR_TREE = 'COLUMNS_SEARCH_TREE';

  SECTION_FL_FLAT = 'COLUMNS_FILTER_FLAT';
  SECTION_FL_TREE = 'COLUMNS_FILTER_TREE';

  SF_AUTHORS     = 'Authors';
  SF_TITLE       = 'Title';
  SF_SERIES      = 'Series';
  SF_GENRE_TITLE = 'Genres';
  SF_GENRE_CODES = 'GenreCodes';
  SF_ANNOTATION  = 'Annotation';
  SF_PUBLISHER   = 'Publisher';
  SF_PUBLISHER_EXACT = 'PublisherExact';
  SF_TRANSLATORS = 'Translators';
  SF_CITY        = 'City';
  SF_PUBYEAR     = 'PubYear';
  SF_ISBN        = 'ISBN';
  SF_WITH_NOTES  = 'WithReaderNotes';
  SF_FAVORITE_AUTHORS = 'FavoriteAuthorsOnly';

  SF_FILE        = 'File';
  SF_FOLDER      = 'Folder';
  SF_EXTENSION   = 'Extension';

  SF_DOWNLOADED  = 'Downloaded';
  SF_KEYWORDS    = 'Keywords';
  SF_DELETED     = 'Deleted';
  SF_DATE        = 'Date';
  SF_DATE_STR    = 'Date_Str';
  SEARCH_DATE_LAST_CATALOG_UPDATE = 6;
  SF_LANG        = 'Lang';
  SF_LIBRATE     = 'LibRate';
  SF_LIBRATE_STR = 'LibRate_Str';

  SF_READED      = 'Readed';
  ALPHA_FILTER_ALL       = '*';
  ALPHA_FILTER_NON_ALPHA = '#';

  {
    0000 0000
    \ /   |
     |    - тип содержимого
     |
     |-- тип коллекции

    Младшее слово - тип содержимого
    Пока определены следующие типы:
    0000        : книги в fb2
    0001        : книги не в fb2

    Старшее слово - тип коллекции
    Определены следующие диапазоны:
    0000        : пользовательская коллекция (всегда локальная)
    0001 - 07FF : внешние локальные коллекции
    0800 - 0FFF : внешние онлайн коллекции
    }

  CONTENT_FB       = $00000000;
  CONTENT_NONFB    = $00000001;

  LIBRARY_PRIVATE  = $00000000;
  LIBRARY_EXTERNAL = $00010000;

  LOCATION_LOCAL   = $00000000;
  LOCATION_ONLINE  = $08000000;

  CT_CONTENT_MASK  = $00000001;
  CT_LOCATION_MASK = $08000000;
  CT_TYPE_MASK     = $08030000;
  CT_MASK          = CT_CONTENT_MASK or CT_TYPE_MASK;

  CT_PRIVATE_FB            = LIBRARY_PRIVATE or LIBRARY_PRIVATE  or CONTENT_FB;
  CT_PRIVATE_NONFB         = LIBRARY_PRIVATE or LIBRARY_PRIVATE  or CONTENT_NONFB;
  CT_EXTERNAL_LOCAL_FB     = LOCATION_LOCAL  or LIBRARY_EXTERNAL or CONTENT_FB;
  CT_EXTERNAL_ONLINE_FB    = LOCATION_ONLINE or LIBRARY_EXTERNAL or CONTENT_FB;
  CT_EXTERNAL_LOCAL_NONFB  = LOCATION_LOCAL  or LIBRARY_EXTERNAL or CONTENT_NONFB;
  CT_EXTERNAL_ONLINE_NONFB = LOCATION_ONLINE or LIBRARY_EXTERNAL or CONTENT_NONFB;

  PROP_CLASS_SYSTEM     = $10000000;
  PROP_CLASS_COLLECTION = $20000000;
  PROP_CLASS_BOTH       = PROP_CLASS_SYSTEM or PROP_CLASS_COLLECTION;
  PROP_CLASS_MASK       = $F0000000;

  PROP_TYPE_INTEGER     = $00010000;
  PROP_TYPE_DATETIME    = $00020000;
  PROP_TYPE_BOOLEAN     = $00030000;
  PROP_TYPE_STRING      = $00040000;
  PROP_TYPE_MASK        = $0FFF0000;

  PROP_ID               = PROP_CLASS_SYSTEM     or PROP_TYPE_INTEGER  or $0000;
  PROP_DATAFILE         = PROP_CLASS_SYSTEM     or PROP_TYPE_STRING   or $0001;
  PROP_CODE             = PROP_CLASS_BOTH       or PROP_TYPE_INTEGER  or $0002;
  PROP_DISPLAYNAME      = PROP_CLASS_SYSTEM     or PROP_TYPE_STRING   or $0003;
  PROP_ROOTFOLDER       = PROP_CLASS_SYSTEM     or PROP_TYPE_STRING   or $0004;
  PROP_LIBUSER          = PROP_CLASS_SYSTEM     or PROP_TYPE_STRING   or $0005;
  PROP_LIBPASSWORD      = PROP_CLASS_SYSTEM     or PROP_TYPE_STRING   or $0006;
  PROP_URL              = PROP_CLASS_BOTH       or PROP_TYPE_STRING   or $0007;
  PROP_CONNECTIONSCRIPT = PROP_CLASS_BOTH       or PROP_TYPE_STRING   or $0008;
  PROP_DATAVERSION      = PROP_CLASS_BOTH       or PROP_TYPE_INTEGER  or $0009;
  PROP_NOTES            = PROP_CLASS_COLLECTION or PROP_TYPE_STRING   or $000A;
  PROP_CREATIONDATE     = PROP_CLASS_COLLECTION or PROP_TYPE_DATETIME or $000B;
  PROP_SCHEMA_VERSION   = PROP_CLASS_COLLECTION or PROP_TYPE_STRING   or $000C;

  PROP_LAST_AUTHOR      = PROP_CLASS_COLLECTION or PROP_TYPE_STRING   or $000D;
  PROP_LAST_AUTHOR_BOOK = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER  or $000F;

  PROP_LAST_SERIES      = PROP_CLASS_COLLECTION or PROP_TYPE_STRING   or $0010;
  PROP_LAST_SERIES_BOOK = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER  or $0011;

  PROP_BOOKS_LANG_FILTER  = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER  or $0012;
  PROP_SERIES_LANG_FILTER = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER  or $0013;
  PROP_GENRES_LANG_FILTER = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER  or $0014;
  PROP_GROUPS_LANG_FILTER = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER  or $0015;

  // Base name of the genre list a collection's Genres table was built from,
  // e.g. genres_fb2_uk.glst. Stores the FILE NAME rather than a locale code
  // so that the "no list for this locale, fall back to the Russian original"
  // case needs no special handling: two collections agree exactly when they
  // were filled from the same file. Empty on collections created before this
  // property existed.
  PROP_GENRE_FILE         = PROP_CLASS_COLLECTION or PROP_TYPE_STRING   or $0016;
  // Collection data from a curated catalogue, preserved across UI language changes.
  PROP_SOURCE_GENRES = PROP_CLASS_COLLECTION or PROP_TYPE_BOOLEAN or $001A;
  PROP_SOURCE_LIBRARY = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $001B;
  PROP_MIXED_LIBRARY_IDS = PROP_CLASS_COLLECTION or PROP_TYPE_BOOLEAN or $001C;
  PROP_LAST_PUBLISHER_NAME = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $0025;
  PROP_LAST_PUBLISHER_SERIES = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER or $0017;
  PROP_LAST_PUBLISHER_BOOK = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER or $0018;
  PROP_PUBLISHER_LANG_FILTER = PROP_CLASS_COLLECTION or PROP_TYPE_INTEGER or $0019;
  PROP_PUBLISHER_BY_GENRE = PROP_CLASS_COLLECTION or PROP_TYPE_BOOLEAN or $001D;
  PROP_AUTHOR_INFO_FOLDER = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $0020;
  PROP_CATALOG_SOURCES = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $001F;
  PROP_PUBLISHER_GENRE = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $001E;
  PROP_COMPRESSION_PREFERENCES = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $0021;
  PROP_LIBRARY_UPDATE_SOURCES = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $0022;
  PROP_LIBRARY_UPDATE_HISTORY = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $0023;
  PROP_LIBRARY_UPDATE_TRANSACTION = PROP_CLASS_COLLECTION or PROP_TYPE_STRING or $0024;
type
  TColumnSet = set of 0 .. 255;

implementation

end.
