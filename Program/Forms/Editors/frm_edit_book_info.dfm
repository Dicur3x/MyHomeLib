object frmEditBookInfo: TfrmEditBookInfo
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = #1056#1077#1076#1072#1082#1090#1080#1088#1086#1074#1072#1085#1080#1077' '#1080#1085#1092#1086#1088#1084#1072#1094#1080#1080' '#1086' '#1082#1085#1080#1075#1077
  ClientHeight = 544
  ClientWidth = 639
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnKeyDown = FormKeyDown
  OnShow = FormShow
  TextHeight = 13
  object Label1: TLabel
    Left = 8
    Top = 20
    Width = 34
    Height = 13
    Caption = '&'#1053#1072#1079#1074#1072#1085#1080#1077':'
    FocusControl = edT
  end
  object pnButtons: TPanel
    Left = 0
    Top = 501
    Width = 639
    Height = 43
    Align = alBottom
    BevelOuter = bvNone
    Caption = 'pnButtons'
    ShowCaption = False
    TabOrder = 3
    ExplicitWidth = 635
    DesignSize = (
      639
      43)
    object btnOk: TButton
      Left = 465
      Top = 10
      Width = 78
      Height = 27
      Anchors = [akTop, akRight]
      Caption = '&'#1057#1086#1093#1088#1072#1085#1080#1090#1100
      Default = True
      TabOrder = 0
      OnClick = btnSaveClick
      ExplicitLeft = 461
    end
    object btnCancel: TButton
      Left = 550
      Top = 10
      Width = 78
      Height = 27
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = '&'#1054#1090#1084#1077#1085#1072
      ModalResult = 2
      TabOrder = 1
      ExplicitLeft = 546
    end
    object btnNextBook: TButton
      Left = 93
      Top = 10
      Width = 78
      Height = 27
      Hint = #1057#1086#1093#1088#1072#1085#1080#1090#1100' '#1080' '#1087#1077#1088#1077#1081#1090#1080' '#1082' '#1089#1083#1077#1076#1091#1102#1097#1077#1081' '#1082#1085#1080#1075#1077
      Caption = '&>>>'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
      OnClick = btnNextBookClick
    end
    object btnPrevBook: TButton
      Left = 8
      Top = 10
      Width = 79
      Height = 27
      Hint = #1057#1086#1093#1088#1072#1085#1080#1090#1100' '#1080' '#1087#1077#1088#1077#1081#1090#1080' '#1082' '#1087#1088#1077#1076#1099#1076#1091#1097#1077#1081' '#1082#1085#1080#1075#1077
      Caption = '&<<<'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 2
      OnClick = btnPrevBookClick
    end
  end
  object edT: TEdit
    AlignWithMargins = True
    Left = 69
    Top = 17
    Width = 462
    Height = 21
    TabOrder = 0
    OnChange = edTChange
  end
  object gbAuthors: TGroupBox
    Left = 8
    Top = 45
    Width = 621
    Height = 160
    Caption = '&'#1040#1074#1090#1086#1088#1099
    TabOrder = 1
    object btnAddAuthor: TButton
      Left = 530
      Top = 23
      Width = 78
      Height = 26
      Caption = '&'#1044#1086#1073#1072#1074#1080#1090#1100
      TabOrder = 0
      OnClick = btnAddAuthorClick
    end
    object btnAChange: TButton
      Left = 530
      Top = 55
      Width = 78
      Height = 27
      Caption = #1048#1079#1084#1077#1085#1080#1090#1100
      TabOrder = 1
      OnClick = btnAChangeClick
    end
    object btnADelete: TButton
      Left = 530
      Top = 88
      Width = 78
      Height = 26
      Caption = '&'#1059#1076#1072#1083#1080#1090#1100
      TabOrder = 2
      OnClick = btnADeleteClick
    end
    object lvAuthors: TListView
      Left = 3
      Top = 16
      Width = 520
      Height = 141
      BevelKind = bkFlat
      BorderStyle = bsNone
      Columns = <
      item
        Caption = #1060#1072#1084#1080#1083#1080#1103
        Width = 200
      end
      item
        Caption = #1048#1084#1103
        Width = 145
      end
      item
        Caption = #1054#1090#1095#1077#1089#1090#1074#1086
        Width = 165
      end>
      ColumnClick = False
      GridLines = True
      HideSelection = False
      ReadOnly = True
      RowSelect = True
      TabOrder = 3
      ViewStyle = vsReport
      OnDblClick = btnAChangeClick
    end
  end
  object pcMetadata: TPageControl
    Left = 8
    Top = 211
    Width = 625
    Height = 282
    ActivePage = tsBook
    TabOrder = 2
    object tsBook: TTabSheet
      Caption = #1050#1085#1080#1075#1072
      object Label6: TLabel
        Left = 17
        Top = 25
        Width = 38
        Height = 13
        Caption = '&'#1046#1072#1085#1088#1099':'
        FocusControl = lblGenre
      end
      object lblGenre: TEdit
        Left = 117
        Top = 22
        Width = 406
        Height = 21
        TabStop = False
        AutoSize = False
        BorderStyle = bsNone
        ParentColor = True
        ReadOnly = True
        TabOrder = 0
      end
      object btnGenres: TButton
        Left = 530
        Top = 20
        Width = 78
        Height = 26
        Caption = '&'#1042#1099#1073#1088#1072#1090#1100
        TabOrder = 1
        OnClick = btnGenresClick
      end
      object Label5: TLabel
        Left = 17
        Top = 58
        Width = 78
        Height = 13
        Caption = #1050#1083#1102#1095#1077#1074#1099#1077' '#1089#1083#1086#1074#1072':'
        FocusControl = edKeyWords
      end
      object edKeyWords: TEdit
        AlignWithMargins = True
        Left = 117
        Top = 55
        Width = 491
        Height = 21
        TabOrder = 2
        OnChange = edTChange
      end
      object Label7: TLabel
        Left = 17
        Top = 89
        Width = 30
        Height = 13
        Caption = '&'#1071#1079#1099#1082':'
        FocusControl = cbLang
      end
      object cbLang: TComboBox
        Left = 117
        Top = 86
        Width = 69
        Height = 21
        TabOrder = 3
        OnChange = edTChange
        Items.Strings = (
          'be'
          'bg'
          'bo'
          'br'
          'cs'
          'cz'
          'da'
          'de'
          'en'
          'eo'
          'es'
          'fr'
          'is'
          'it'
          'ja'
          'la'
          'lt'
          'lv'
          'pl'
          'pt'
          'ro'
          'ru'
          'sp'
          'sr'
          'sv'
          'th'
          'tr'
          'ua'
          'uk'
          'zh'
          #1082
          #1088#1091)
      end
      object lblAnnotation: TLabel
        Left = 17
        Top = 120
        Width = 100
        Height = 13
        Caption = #1040#1085#1085#1086#1090#1072#1094#1080#1103
        FocusControl = memAnnotation
      end
      object memAnnotation: TMemo
        Left = 117
        Top = 117
        Width = 491
        Height = 125
        ScrollBars = ssVertical
        TabOrder = 4
        OnChange = edTChange
      end
    end
    object tsEdition: TTabSheet
      Caption = #1048#1079#1076#1072#1085#1080#1077
      object lblPublisher: TLabel
        Left = 17
        Top = 25
        Width = 100
        Height = 13
        Caption = #1048#1079#1076#1072#1090#1077#1083#1100#1089#1090#1074#1086
        FocusControl = edPublisher
      end
      object edPublisher: TEdit
        Left = 117
        Top = 22
        Width = 491
        Height = 21
        TabOrder = 0
        OnChange = edTChange
      end
      object lblCity: TLabel
        Left = 17
        Top = 57
        Width = 100
        Height = 13
        Caption = #1043#1086#1088#1086#1076#32#1080#1079#1076#1072#1085#1080#1103
        FocusControl = edCity
      end
      object edCity: TEdit
        Left = 117
        Top = 54
        Width = 277
        Height = 21
        TabOrder = 1
        OnChange = edTChange
      end
      object lblPubYear: TLabel
        Left = 409
        Top = 57
        Width = 100
        Height = 13
        Caption = #1043#1086#1076#32#1080#1079#1076#1072#1085#1080#1103
        FocusControl = edPubYear
      end
      object edPubYear: TEdit
        Left = 530
        Top = 54
        Width = 78
        Height = 21
        NumbersOnly = True
        TabOrder = 2
        OnChange = edTChange
      end
      object lblISBN: TLabel
        Left = 17
        Top = 89
        Width = 100
        Height = 13
        Caption = #73#83#66#78
        FocusControl = edISBN
      end
      object edISBN: TEdit
        Left = 117
        Top = 86
        Width = 277
        Height = 21
        TabOrder = 3
        OnChange = edTChange
      end
      object lblTranslators: TLabel
        Left = 17
        Top = 121
        Width = 100
        Height = 13
        Caption = #1055#1077#1088#1077#1074#1086#1076#1095#1080#1082#1080
        FocusControl = edTranslators
      end
      object edTranslators: TEdit
        Left = 117
        Top = 118
        Width = 491
        Height = 21
        TabOrder = 4
        OnChange = edTChange
      end
    end
    object tsSeries: TTabSheet
      Caption = #1057#1077#1088#1080#1080
      object lblCycles: TLabel
        Left = 17
        Top = 12
        Width = 100
        Height = 13
        Caption = #1055#1077#1088#1074#1072#1103#32#1089#1090#1088#1086#1082#1072#32#8212#32#1086#1089#1085#1086#1074#1085#1072#1103#32#1089#1077#1088#1080#1103#46#32#1063#1090#1086#1073#1099#32#1091#1073#1088#1072#1090#1100#32#1089#1077#1088#1080#1102#44#32#1086#1095#1080#1089#1090#1080#1090#1077#32#1077#1105#32#1085#1072#1079#1074#1072#1085#1080#1077#46
        FocusControl = sgCycles
      end
      object sgCycles: TStringGrid
        Left = 17
        Top = 34
        Width = 587
        Height = 208
        ColCount = 2
        DefaultColWidth = 485
        FixedCols = 0
        RowCount = 2
        Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs]
        TabOrder = 0
        OnSetEditText = SeriesEditText
      end
    end
    object tsPublisherSeries: TTabSheet
      Caption = #1048#1079#1076#1072#1090#1077#1083#1100#1089#1082#1080#1077#32#1089#1077#1088#1080#1080
      object lblPublisherSeries: TLabel
        Left = 17
        Top = 12
        Width = 100
        Height = 13
        Caption = #1063#1090#1086#1073#1099#32#1091#1073#1088#1072#1090#1100#32#1089#1077#1088#1080#1102#44#32#1086#1095#1080#1089#1090#1080#1090#1077#32#1077#1105#32#1085#1072#1079#1074#1072#1085#1080#1077#46
        FocusControl = sgPublisherSeries
      end
      object sgPublisherSeries: TStringGrid
        Left = 17
        Top = 34
        Width = 587
        Height = 208
        ColCount = 2
        DefaultColWidth = 485
        FixedCols = 0
        RowCount = 2
        Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs]
        TabOrder = 0
        OnSetEditText = SeriesEditText
      end
    end
  end
  object btnOpenBook: TButton
    Left = 538
    Top = 14
    Width = 78
    Height = 27
    Hint = #1054#1090#1082#1088#1099#1090#1100' '#1082#1085#1080#1075#1091
    Caption = #1054#1090#1082#1088#1099#1090#1100
    ImageIndex = 2
    ParentShowHint = False
    ShowHint = True
    TabOrder = 4
    OnClick = btnOpenBookClick
  end
end
