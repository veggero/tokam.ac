// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "CommandFinder.h"
#include "FuzzyMatch.h"
#include "engine/CommandCatalog.h"

#include <QSettings>

namespace
{
const QString key = QStringLiteral("Commands/recent");
constexpr int remembered = 8;

// What is of no use here, though LibreOffice would run it.
bool isLeftOut(const QString &command)
{
    static const QString names = QStringLiteral(
        // The application's own to do: files, windows, help, its bars, the zoom.
        " Open OpenRemote OpenReadOnly OpenUrl OpenFromWriter OpenFromCalc OpenTemplate NewDoc NewGlobalDoc NewHtmlDoc NewPresentation NewDocFromTemplate AddDirect CloseDoc CloseWin CloseDocs "
        "CloseFrame Quit Save SaveSimple SaveAs SaveAsRemote SaveAll SaveACopy SaveAsTemplate SaveAsMenu ExportTo ExportToPDF ExportDirectToPDF ExportToEPUB ExportDirectToEPUB Export Print "
        "PrintDefault PrintPreview PrintPageBeforeView PrinterSetup SendMail SendMailDocAsPDF SendMailDocAsMS SendMailDocAsOOo SendFax SendViaBluetooth RecentFileList TemplateManager Reload "
        "SetDocumentProperties FullScreen NewWindow HelpIndex HelpMenu About ShowCredits Donation SendFeedback QuestionAnswers Documentation GetInvolved WhatsNew ShowLicense SafeMode TipOfTheDay "
        "ExtendedHelp HelpTip ActiveHelp OnlineUpdate CheckForUpdates ToolbarMode ToolbarModeUI ToolbarLock AvailableToolbars Notebookbar CustomizeDialog ConfigureDialog Config StatusBarVisible "
        "StandardBar EditDoc ReadOnlyDoc CommandPopup BackingWindow StartCenter VersionDialog CheckOut CheckIn CancelCheckOut AutoPilotMenu Menubar MenuBarVisible UIPicker ChangeTheme ExtensionManager "
        "MoreDictionaries AdditionsDialog OpenXMLFilterSettings AddressBookSource LanguageStatus ModifiedStatus IsLoading ShareDocument HScroll VScroll Ruler VRuler ShowRuler NavigationBar "
        "InputLineVisible FocusInputLine FunctionBox StatusDocPos StatusPageStyle StatusSelectionMode StatusSelectionModeExp StatusSelectionModeExt PageStatus LayoutStatus Context StatePageNumber "
        "Zoom ZoomPlus ZoomMinus ZoomPage ZoomPageWidth Zoom100Percent ZoomIn ZoomOut ZoomOptimal ZoomPrevious ZoomNext ZoomObjects ZoomMode ZoomToolBox ZoomSlider View50Percent View75Percent "
        "View100Percent View125Percent View150Percent View175Percent View200Percent ZoomPanning "
        // What it opens in a panel or a window it does not have here, or puts in a document nobody would see.
        "Sidebar SidebarMenu Navigator NavElement DesignerDialog Gallery AVMediaPlayer Window3D BmpMask AnimationObjects TableDesign CustomAnimation SlideChangeWindow SlideMasterPage MasterSlidesPanel "
        "LeftPaneDraw LeftPaneImpress BottomPaneImpress NormalMultiPaneGUI SlideSorterMultiPaneGUI ToggleTabBarVisibility DevelopmentToolsDockingWindow InspectSelectedObject BibliographyComponent "
        "ViewDataSourceBrowser DSBrowserExplorer InternetDialog CharmapControl AccessibilityCheck AccessibilityCheckOnline SmartTagOptions BookView BrowseView RestoreEditingView PagePreview Remote "
        "BasicIDEAppear BasicBreak MacroDialog MacroManager MacroOrganizer ScriptOrganizer MacroRecorder MacroSignature TableEvents InsertScript MergeDialog AutoPilotAddressDataSource ChangeDatabaseField "
        "CreateAbstract SendAbstractToStarImpress SendOutlineToStarImpress SendOutlineToClipboard AutoRedactDoc RedactDoc Translate TwainSelect TwainTransfer Scan SignSignatureLine CommentChangeTracking "
        // Shapes drawn over a picture, which it paints on no picture it gives.
        "ContourDialog ImageMapDialog "
        // Forms with a database behind them, whose fields have no way to be told what they are for.
        "Pushbutton PushButton Checkbox CheckBox Radiobutton RadioButton Combobox ComboBox ListBox Listbox Groupbox GroupBox Label Edit Imagebutton ImageControl FileControl CurrencyField DateField "
        "FormattedField NumericField PatternField TimeField ScrollBar Scrollbar Spinbutton SpinButton FormDesignTools SwitchControlDesignMode AutoControlFocus ToggleControlFocus UseWizards "
        "ShowFmExplorer ShowDataNavigator ViewFormAsGrid AddField TabDialog ControlProperties FormProperties RecSave RecSearch RecTotal RecUndo RecText RecFromText AbsoluteRecord ChangeControlType "
        "RefreshFormControl OrderCrit "
        // Of what is set to a value, which the lists and fields of its bars give them.
        "CharFontName FontHeight Size Scale BackColor CharacterBackgroundPattern CharColorExt FillStyle FillTransparence FillFloatTransparence XLineStyle LineWidth LineTransparence LineCap LineJoint "
        "LineDash LineEndStyle FrameLineColor TabBgColor NumberFormatType PageMargin AttributePageSize Orientation PageStyleName PageColumnType TransformRotationAngle TransformRotationX "
        "TransformRotationY StateTableCell GetColorTable EditStyle Spacing LineSpacing DisplayMode SetBorderStyle CurrentBulletListType CurrentNumListType CellProtection CurrentValidation "
        "DataDataPilotRun PagesPerRow InsertContents SetOutline StyleNewByExample StyleUpdateByExample "
        // Menus, and what only its own window has: its views, bars, modes of the pointer and rows of sheets.
        "InsertCtrl InsertObjCtrl InsertFieldCtrl InsCellsCtrl InsertDraw FormatColumns DiaMode DrawingMode HandoutMode NotesMode OutlineMode PageMode LayerMode MasterPage "
        "NotesMasterPage ModifyPage ColorControl AdvancedMode FocusCellAddress NavigatorSelectComment ScrollToNext ScrollToPrevious SplitWindow Repaint RefreshView Escape Cancel CloseObject "
        "SelectObject SelectionMode SelectionModeDefault SelectionModeBlock SelectionCycle SetExtSelection SetMultiSelection SetInputMode InsertMode ShadowCursor SimpleReferenz SolidCreate "
        "ClickChangeRotation PickThrough QuickEdit DoubleClickTextEdit TrackChangesBar OutputQualityColor OutputQualityBlackWhite OutputQualityContrast OutputQualityGrayscale UpdateChart LoadStyles "
        "InsertFrameInteract InsertPageQuick InsertTextFrame Text_Marquee TextFitToSizeTool VerticalTextFitToSizeTool PrintLayout NormalViewMode PagebreakMode SinglePagePerRow MultiplePagesPerRow "
        "CurrentSheetView NewSheetView ExitSheetView SelectSheetView SwitchToNextSheetView SwitchToPreviousSheetView "
        "AutoFormatApply AutoFormatRedlineApply StartAutoCorrect SpellCheckIgnore SpellCheckIgnoreAll SpellCheckApplySuggestion "
        // What works with things there are not here: other programs, documents of another window, a rule book of a company.
        "ClassificationApply ClassificationDialog ParagraphClassificationDialog EditDiagram RegenerateDiagram ExternalEdit WebHtml InsertSpreadsheet InsertObjectFloatingFrame InsertBusinessCard "
        "InsertLabels HangulHanjaConversion OptionsTreeDialog PresentationMinimizer "
        // Of no use any more in LibreOffice either.
        "ViewBounds SectionBoundaries TableBoundaries ");
    static const QRegularExpression kinds(QStringLiteral("Toolbox$|^SidebarDeck|^MailMerge|^FormFilter|Record$|Redact|(Direction|Surface|Lighting|Depth|Alignment|Spacing)Floater$|^Macro.*TabId"
                                                         "|^ConvertTo(Button|CheckBox|Combo|Currency|Date|Edit|FileControl|Fixed|Formatted|Group|Image.*|List|NavigationBar|Numeric|Pattern|Radio|ScrollBar|SpinButton|Time)$"));
    return names.contains(QLatin1Char(' ') + command + QLatin1Char(' ')) || kinds.match(command).hasMatch();
}

int worth(const QVariantMap &command)
{
    return 2 * command.value(QStringLiteral("enabled")).toBool() + !command.value(QStringLiteral("key")).toString().isEmpty();
}
}

CommandFinder::CommandFinder(QObject *parent)
    : QObject(parent)
    , m_recent(QSettings().value(key).toStringList())
{
}

void CommandFinder::setKind(OfficeDocument::Kind kind)
{
    if (m_kind == kind) return;
    m_kind = kind;
    forget();
}

void CommandFinder::setOwn(const QVariantList &own)
{
    m_own = own;
    forget();
}

void CommandFinder::forget()
{
    m_items.clear();
    Q_EMIT changed();
}

void CommandFinder::look(OfficeDocument *document, const QStringList &always)
{
    const auto *catalog = qmlEngine(this)->singletonInstance<CommandCatalog *>("Office", "CommandCatalog");
    if (always != m_always) {
        m_always = always;
        forget();
    }
    QStringList names;
    for (const QVariant &command : catalog->all(document->kind())) {
        const QString id = command.toMap().value(QStringLiteral("id")).toString();
        const QString name = id.section(QLatin1Char(':'), 1);
        if (!isLeftOut(name) && !always.contains(name)) names << id;
    }
    document->callScript(QStringLiteral("settings.commandStates"), {{QStringLiteral("names"), names}}, [finder = QPointer(this), names](const QVariant &answer) {
        if (!finder) return;
        const QStringList states = answer.toStringList();
        QSet<QString> disabled;
        for (qsizetype i = 0; i < states.size(); ++i)
            if (states[i] != QLatin1String("enabled")) disabled.insert(names[i]);
        if (disabled == finder->m_disabled) return;
        finder->m_disabled = disabled;
        finder->forget();
    });
}

const QVariantList &CommandFinder::items() const
{
    const auto *catalog = qmlEngine(this)->singletonInstance<CommandCatalog *>("Office", "CommandCatalog");
    // Read or given other keys since.
    connect(catalog, &CommandCatalog::readyChanged, this, &CommandFinder::forget, Qt::UniqueConnection);
    if (!m_items.isEmpty()) return m_items;
    m_items = m_own;
    // Two of the same name can't be told apart: the one there is a use for now, or that has a key, is the one people know.
    QHash<QString, qsizetype> named;
    for (const QVariant &entry : catalog->all(m_kind)) {
        QVariantMap map = entry.toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        const QString command = id.section(QLatin1Char(':'), 1);
        if (isLeftOut(command) && !m_always.contains(command)) continue;
        const QString name = map.value(QStringLiteral("name")).toString().remove(QLatin1Char('~'));
        map.insert(QStringLiteral("enabled"), !m_disabled.contains(id));
        const auto known = named.constFind(name);
        if (known == named.cend()) {
            named.insert(name, m_items.size());
            m_items << map;
        } else if (worth(map) > worth(m_items.at(*known).toMap())) {
            m_items[*known] = map;
        }
    }
    return m_items;
}

QVariantList CommandFinder::find(const QString &query) const
{
    const QVariantList &all = items();
    QVariantList found;
    if (query.trimmed().isEmpty()) {
        QHash<QString, QVariant> byId;
        for (const QVariant &item : all) byId.insert(item.toMap().value(QStringLiteral("id")).toString(), item);
        for (const QString &id : m_recent) {
            QVariantMap item = byId.value(id).toMap();
            if (item.isEmpty()) continue;
            item.insert(QStringLiteral("recent"), true);
            found << item;
        }
        for (const QVariant &item : all)
            if (!m_recent.contains(item.toMap().value(QStringLiteral("id")).toString())) found << item;
    } else {
        for (const int index : FuzzyMatch::rank(query, all, m_recent)) found << all.at(index);
    }
    std::stable_partition(found.begin(), found.end(), [](const QVariant &item) { return item.toMap().value(QStringLiteral("enabled"), true).toBool(); });
    return found;
}

void CommandFinder::ran(const QString &id)
{
    m_recent.removeAll(id);
    m_recent.prepend(id);
    m_recent = m_recent.first(std::min<qsizetype>(m_recent.size(), remembered));
    QSettings().setValue(key, m_recent);
}
