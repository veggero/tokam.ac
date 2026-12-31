// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// The icon of each command, by its name without ".uno:"; "" for one with none.
QtObject {
    id: root

    function of(command) { return root.names[command.replace(".uno:", "")] ?? "" }

    readonly property var names: ({
        Undo: "edit-undo", Redo: "edit-redo", Cut: "edit-cut", Copy: "edit-copy", Paste: "edit-paste", PasteUnformatted: "edit-paste", PasteSpecial: "edit-paste",
        Delete: "edit-delete", SelectAll: "edit-select-all", FormatPaintbrush: "edit-paste-style", ResetAttributes: "edit-clear-all", SetDefault: "edit-clear-all",
        SearchDialog: "edit-find-replace", Save: "document-save", SaveAs: "document-save-as", Print: "document-print", ExportToPDF: "document-export", SetDocumentProperties: "document-properties",
        Bold: "format-text-bold", Italic: "format-text-italic", Underline: "format-text-underline", UnderlineDouble: "format-text-underline", Strikeout: "format-text-strikethrough",
        SuperScript: "format-text-superscript", SubScript: "format-text-subscript", Overline: "office-text-overline", Shadowed: "office-text-shadow", OutlineFont: "draw-text",
        Color: "format-text-color", FontColor: "format-text-color", CharBackColor: "draw-highlight", BackColor: "draw-highlight", BackgroundColor: "fill-color",
        Grow: "format-font-size-more", Shrink: "format-font-size-less", FontDialog: "font", ChangeCaseToUpper: "format-text-uppercase", ChangeCaseToLower: "format-text-lowercase",
        LeftPara: "format-justify-left", CenterPara: "format-justify-center", RightPara: "format-justify-right", JustifyPara: "format-justify-fill",
        AlignLeft: "format-justify-left", AlignHorizontalCenter: "format-justify-center", AlignRight: "format-justify-right", AlignBlock: "format-justify-fill",
        CommonAlignLeft: "format-justify-left", CommonAlignHorizontalCenter: "format-justify-center", CommonAlignRight: "format-justify-right", CommonAlignJustified: "format-justify-fill",
        AlignTop: "align-vertical-top", AlignVCenter: "align-vertical-center", AlignBottom: "align-vertical-bottom",
        CommonAlignTop: "align-vertical-top", CommonAlignVerticalCenter: "align-vertical-center", CommonAlignBottom: "align-vertical-bottom",
        DefaultBullet: "format-list-unordered", DefaultNumbering: "format-list-ordered", OutlineBullet: "format-list-unordered", BulletsAndNumberingDialog: "format-list-ordered",
        IncrementIndent: "format-indent-more", DecrementIndent: "format-indent-less", IncrementLevel: "format-indent-more", DecrementLevel: "format-indent-less",
        OutlineLeft: "format-indent-less", OutlineRight: "format-indent-more", OutlineUp: "arrow-up", OutlineDown: "arrow-down",
        LineSpacing: "format-line-spacing-double", ParaspaceIncrease: "format-line-spacing-triple", ParaspaceDecrease: "format-line-spacing-normal",
        ParagraphDialog: "office-paragraph", ParaLeftToRight: "format-text-direction-ltr", ParaRightToLeft: "format-text-direction-rtl",
        InsertTable: "insert-table", InsertGraphic: "insert-image", InsertObjectChart: "office-chart-bar", InsertAnnotation: "edit-comment", DeleteComment: "edit-delete",
        HyperlinkDialog: "insert-link", InsertHyperlinkDlg: "insert-link", InsertBookmark: "bookmark-new", InsertReferenceField: "link",
        InsertFootnote: "insert-footnote", InsertEndnote: "insert-endnote", InsertPagebreak: "insert-page-break", InsertBreak: "insert-page-break", InsertColumnBreak: "office-page-columns",
        InsertSymbol: "character-set", InsertPageHeader: "office-page-header", InsertPageFooter: "office-page-header", InsertPageNumberField: "insert-page-break", PageNumberWizard: "office-page-header",
        InsertObjectStarMath: "insert-math-expression", InsertObject: "insert-more-mark", InsertSection: "insert-text-frame", InsertFrame: "insert-text-frame", DrawText: "insert-text-frame", Text: "insert-text-frame",
        InsertField: "insert-text", InsertFieldCtrl: "insert-text", InsertDateField: "view-calendar", InsertTimeField: "clock", InsertAuthorField: "user", InsertTitleField: "draw-text",
        FontworkGalleryFloater: "draw-text", Gallery: "folder-images", InsertQrCode: "view-barcode-qr", InsertSignatureLine: "document-sign", InsertMultiIndex: "view-table-of-contents-ltr",
        UpdateAllIndexes: "view-refresh", UpdateCurIndex: "view-refresh", InsertAuthoritiesEntry: "bookmark-new-list", InsertIndexesEntry: "tag", InsertCaptionDialog: "insert-text", FootnoteDialog: "configure",
        PageDialog: "office-page-setup", PageFormatDialog: "office-page-setup", FormatColumns: "office-page-columns", Watermark: "color-picker", LineNumberingDialog: "format-list-ordered", TitlePageDialog: "office-page-title",
        Orientation: "office-page-orientation", AttributePageSize: "office-page-size", Hyphenate: "text-wrap", SpellDialog: "tools-check-spelling", SpellingAndGrammarDialog: "tools-check-spelling",
        SpellOnline: "tools-check-spelling", ThesaurusDialog: "kmouth-phrasebook", WordCountDialog: "view-list-text", LanguageMenu: "set-language", Translate: "set-language", AccessibilityCheck: "preferences-desktop-accessibility-symbolic",
        TrackChanges: "document-edit", ShowTrackedChanges: "view-visible", AcceptTrackedChange: "dialog-ok-apply", RejectTrackedChange: "dialog-cancel", AcceptAllTrackedChanges: "dialog-ok-apply", RejectAllTrackedChanges: "dialog-cancel",
        PreviousTrackedChange: "go-previous", NextTrackedChange: "go-next", AcceptTrackedChanges: "document-edit", CompareDocuments: "vcs-diff", ProtectTraceChangeMode: "object-locked",
        ControlCodes: "format-text-direction-ltr", Ruler: "office-ruler", VRuler: "office-ruler", BrowseView: "globe", PrintLayout: "view-pages-single", ViewBounds: "view-visible", TableBoundaries: "show-grid", GridVisible: "show-grid", HelplinesVisible: "show-guides",
        InsertRowsBefore: "edit-table-insert-row-above", InsertRowsAfter: "edit-table-insert-row-below", InsertColumnsBefore: "edit-table-insert-column-left", InsertColumnsAfter: "edit-table-insert-column-right",
        DeleteRows: "edit-table-delete-row", DeleteColumns: "edit-table-delete-column", DeleteTable: "edit-delete", MergeCells: "edit-table-cell-merge", SplitCell: "edit-table-cell-split", SplitTable: "edit-table-cell-split",
        TableDialog: "configure", EntireRow: "edit-select-all", EntireColumn: "edit-select-all", SelectTable: "edit-select-all", InsertFormula: "insert-math-expression", TableSort: "view-sort", TextToTable: "insert-table", AutoFormat: "table",
        InsertRows: "edit-table-insert-row-below", InsertColumns: "edit-table-insert-column-right", ToggleMergeCells: "edit-table-cell-merge", MergeAndCenter: "edit-table-cell-merge", SetOptimalColumnWidth: "resizecol", SetOptimalRowHeight: "resizerow", SetBorderStyle: "format-border-set-all", WrapText: "text-wrap",
        NumberFormatCurrency: "view-currency-list", NumberFormatPercent: "percent", NumberFormatDecimal: "code-context", NumberFormatDate: "view-calendar", NumberFormatIncDecimals: "format-precision-more", NumberFormatDecDecimals: "format-precision-less", FormatCellDialog: "configure",
        SortAscending: "view-sort-ascending", SortDescending: "view-sort-descending", DataSort: "view-sort", DataFilterAutoFilter: "view-filter", DataFilterStandardFilter: "view-filter", DataFilterRemoveFilter: "office-filter-remove", DataDataPilotRun: "table", InsertPivotTable: "table",
        Validation: "dialog-ok-apply", DataSubTotals: "view-statistics", TextToColumns: "office-page-columns", DefineName: "tag", FunctionDialog: "insert-math-expression", AutoSum: "office-sum", Calculate: "view-refresh", ConditionalFormatDialog: "color-gradient", ConditionalFormatMenu: "color-gradient",
        FreezePanes: "office-freeze-panes", ShowPrecedents: "arrow-left", ShowDependents: "arrow-right", ClearArrows: "edit-clear", ToggleFormula: "insert-math-expression", ProtectSheet: "object-locked", Protect: "object-locked", GoalSeekDialog: "crosshairs", Group: "object-group", Ungroup: "object-ungroup",
        InsertPage: "list-add", DuplicatePage: "edit-duplicate", DeletePage: "edit-delete", SlideMasterPage: "view-presentation", MasterSlidesPanel: "view-presentation", SlideSetup: "office-page-setup", AssignLayout: "view-grid", InsertMasterPage: "list-add", HeaderAndFooter: "office-page-header", ThemeDialog: "color-management", HideSlide: "view-hidden", ShowSlide: "view-visible",
        Presentation: "view-presentation", PresentationCurrentSlide: "view-presentation", CustomShowDialog: "view-media-playlist", PresentationDialog: "configure", RehearseTimings: "chronometer", CustomAnimation: "media-playback-start", SlideChangeWindow: "media-playlist-shuffle", InsertAVMedia: "camera-video", PhotoAlbumDialog: "folder-images",
        SelectObject: "edit-select", Line: "draw-line", Rect: "draw-rectangle", Ellipse: "draw-ellipse", BasicShapes: "draw-polygon-star", ConnectorLine: "draw-connector",
        BringToFront: "object-order-front", ObjectForwardOne: "object-order-raise", ObjectBackOne: "object-order-lower", EnterGroup: "go-down", LeaveGroup: "go-up", Forward: "object-order-raise", Backward: "object-order-lower", SendToBack: "object-order-back", FormatGroup: "object-group", FormatUngroup: "object-ungroup",
        RotateLeft: "object-rotate-left", RotateRight: "object-rotate-right", FlipVertical: "object-flip-vertical", FlipHorizontal: "object-flip-horizontal", MirrorVert: "object-flip-vertical", MirrorHorz: "object-flip-horizontal", Mirror: "object-flip-horizontal",
        ObjectAlignLeft: "align-horizontal-left", AlignCenter: "align-horizontal-center", ObjectAlignRight: "align-horizontal-right", AlignUp: "align-vertical-top", AlignMiddle: "align-vertical-center", AlignDown: "align-vertical-bottom",
        DistributeHorzDistance: "distribute-horizontal-gaps", DistributeVertDistance: "distribute-vertical-gaps", DistributeHorzCenter: "distribute-horizontal-center", DistributeVertCenter: "distribute-vertical-center",
        Merge: "path-union", Substract: "path-difference", Intersect: "path-intersection", Combine: "path-exclusion", Dismantle: "path-break-apart", ChangeBezier: "path-mode-bezier", ChangePolygon: "path-mode-polyline", ConvertInto3D: "shape-cuboid", ConvertInto3DLathe: "transform-rotate", convert_to_contour: "stroke-to-path", Connect: "node-join-segment", Break: "path-cut", ConvertIntoBitmap: "insert-image",
        CellVertTop: "align-vertical-top", CellVertCenter: "align-vertical-center", CellVertBottom: "align-vertical-bottom",
        TransformDialog: "transform-move", FormatArea: "fill-color", FormatLine: "draw-line", XLineColor: "draw-line", FillColor: "fill-color", FillShadow: "office-text-shadow", Crop: "transform-crop", ChangePicture: "document-replace", CompressGraphic: "archive-insert", SaveGraphic: "document-save-as", GrafAttrCrop: "transform-crop",
        EditStyle: "document-edit", StyleNewByExample: "list-add", StyleUpdateByExample: "view-refresh", Navigator: "compass", Sidebar: "view-sidetree", RunMacro: "system-run", MacroDialog: "system-run", MailMergeWizard: "mail-message", OptionsTreeDialog: "configure", AutoCorrectDlg: "tools-check-spelling", OnlineAutoFormat: "autocorrection", AutoFormatApply: "answer-correct", EditGlossary: "insert-text", SortDialog: "view-sort", ChapterNumberingDialog: "format-list-ordered",
        OpenHyperlinkOnCursor: "globe", CopyHyperlinkLocation: "edit-copy", EditHyperlink: "document-edit", RemoveHyperlink: "remove-link", ReplyComment: "mail-reply-sender", ResolveComment: "dialog-ok-apply", ResolveCommentThread: "dialog-ok-apply", InsertDoc: "document-import", ImportSlideFromFile: "document-import", ExpandPage: "expand-all", SummaryPage: "view-table-of-contents-ltr", DiagramType: "office-chart-bar", DiagramData: "table"
    })
}
