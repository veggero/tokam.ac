// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The page the window shows while there is no document, and in the document's
// place when a new one is asked for: what to start from, recent documents and
// recovered work.
Item {
    id: root

    // The window's DocumentActions.
    required property var actions

    // Whether the screen is up; `backTo` names the document under it, if any.
    readonly property bool opened: root.shown
    property bool shown: false
    property string backTo: ""
    property string page: "home"

    signal createRequested(int kind)
    signal templateRequested(url file, string name)
    signal restoreRequested(var entry)
    signal openRequested(var files)
    // The Settings page to open on, or "" for the one it last showed.
    signal settingsRequested(string category)

    // Arriving without a fade, as at start, where there is nothing yet to fade from.
    property bool atOnce: false
    function open(backTo, atOnce) {
        root.backTo = backTo
        root.page = "home"
        frame.search.text = ""
        root.refresh()
        root.notesSince = atOnce ? 0 : Office.AppNotifier.lastId()
        root.atOnce = atOnce
        root.shown = true
        root.atOnce = false
        Qt.callLater(root.focusPage)
    }
    function close() { root.shown = false }
    // Back to the document underneath, when there is one.
    function goBack() { if (root.backTo !== "") root.close() }

    function refresh() {
        root.now = Date.now()
        Office.RecentFiles.lookAgain()
        Office.Templates.lookAgain()
        root.recoveries = Office.Recovery.leftBehind()
    }
    function focusPage() { frame.search.forceActiveFocus() }
    function choosePage(page) { root.page = page }

    property real now: Date.now()
    property var recoveries: []
    // The last message posted before the screen came up: what is said while it is up is said over its pages.
    property int notesSince: 0

    visible: opacity > 0
    opacity: root.shown ? 1 : 0
    enabled: root.shown
    // Fades as one picture, not as a stack of see-through parts.
    layer.enabled: opacity > 0 && opacity < 1
    focus: root.shown
    Behavior on opacity { enabled: !root.atOnce; NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Office.Motion.easing(root.shown) } }

    // The screen covers the window, so every key is the screen's while it is
    // up, but for the ones of the whole application.
    Keys.onShortcutOverride: (event) => event.accepted = !["app.settings", "app.quit", "app.fullScreen"].some(id => Office.Keymap.matches(event, id))
    Keys.onEscapePressed: root.goBack()
    Keys.onPressed: (event) => {
        if (Office.Keymap.matches(event, "document.open")) { root.actions.open.trigger(); event.accepted = true }
        else if (Office.Keymap.matches(event, "document.close")) { root.goBack(); event.accepted = true }
        else if (event.key === Qt.Key_Down) { root.focusFirst(); event.accepted = true }
        // Typed anywhere on the screen, it is searched for.
        else if (event.text > " " && event.text !== "\x7f" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            frame.search.forceActiveFocus(Qt.OtherFocusReason)
            frame.search.insert(frame.search.cursorPosition, event.text)
            event.accepted = true
        }
    }

    // What had the focus is gone, a card discarded or removed: the screen's keys go on.
    readonly property Item _focused: Window.activeFocusItem
    on_FocusedChanged: Qt.callLater(root.holdFocus)
    function holdFocus() {
        if (root.shown && (!root._focused || root._focused === Window.contentItem)) root.forceActiveFocus()
    }

    Settings {
        category: "Welcome"
        property alias recentMode: root.recentMode
        property alias recentOrder: root.recentOrder
    }
    property string recentMode: "grid"
    property string recentOrder: "opened"
    property int templateKind: Office.OfficeDocument.None

    readonly property var pages: [
        { id: "home", icon: "go-home", text: i18n("Home") },
        { id: "recent", icon: "document-open-recent", text: i18n("Recent") },
        { id: "templates", icon: "document-new-from-template", text: i18n("Templates") },
    ]
    readonly property string query: frame.search.text.trim().toLowerCase()
    // What the arrows go to under the field, and back.
    function focusFirst() { [homePage, recentPage, templatesPage].find(p => p.current)?.item?.focusStart() }
    function focusSearch() { frame.search.forceActiveFocus(Qt.BacktabFocusReason); return true }

    // Swallows the pointer, so nothing under the screen is hovered or clicked.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: (wheel) => wheel.accepted = true
    }

    component Recent: RecentDocuments {
        Layout.fillWidth: true
        documents: root.shown ? Office.RecentFiles.entries : []
        query: root.query
        now: root.now
        mode: root.recentMode
        order: root.recentOrder
        onOpenRequested: (file) => root.openRequested([file])
        onCopyRequested: (file, name) => root.templateRequested(file, i18nc("the name of a copy of a document", "%1 (copy)", name))
        onVersionsRequested: (file) => { versions.file = file; versions.open() }
    }

    Office.PagesFrame {
        id: frame
        anchors.fill: parent
        current: root.page
        title: [...root.pages, ...frame.after].find(p => p.id === root.page)?.text ?? ""
        pages: (root.backTo === "" ? [] : [{ id: "back", icon: "go-previous", text: i18n("Back to %1", root.backTo), tip: i18n("Back to the document (Esc)") }]).concat(root.pages)
        after: [{ id: "settings", icon: "configure", text: i18n("Settings") }, { id: "about", icon: "help-about", text: i18n("About Tokamak Office") }]
        onPicked: (id) => id === "back" ? root.goBack() : id === "settings" ? root.settingsRequested("") : root.page = id
        onEntered: root.focusFirst()
        search {
            objectName: "welcomeSearch"
            placeholderText: root.page === "templates" ? i18n("Search templates") : root.page === "recent" ? i18n("Search recent documents") : i18n("Search documents and templates")
            focusSequences: root.shown ? Office.Keymap.keys("edit.find") : []
            onTextChanged: if (root.page === "about" && root.query !== "") root.page = "home"
            Keys.onDownPressed: root.focusFirst()
            Keys.onEscapePressed: frame.search.text !== "" ? frame.search.text = "" : root.goBack()
            onAccepted: root.focusFirst()
        }
        actions: [
            Office.TipToolButton {
                objectName: "sortDocuments"
                visible: homePage.current || recentPage.current
                icon.name: "view-sort"
                text: i18n("Sort By")
                display: AbstractButton.IconOnly
                down: sortMenu.visible
                onClicked: sortMenu.popup(this, 0, height)
                Menu {
                    id: sortMenu
                    Repeater {
                        model: [{ id: "opened", text: i18n("Last Opened") }, { id: "edited", text: i18n("Last Edited") },
                                { id: "name", text: i18n("Name") }, { id: "kind", text: i18n("Kind") }]
                        Office.CheckEntry {
                            required property var modelData
                            text: modelData.text
                            autoExclusive: true
                            on: root.recentOrder === modelData.id
                            onTriggered: root.recentOrder = modelData.id
                        }
                    }
                }
            },
            Office.JoinedButtons {
                visible: homePage.current || recentPage.current
                currentIndex: root.recentMode === "grid" ? 0 : 1
                model: [{ icon: "view-list-icons", tip: i18n("Show as cards") }, { icon: "view-list-details", tip: i18n("Show as a list") }]
                onActivated: (index) => root.recentMode = index === 0 ? "grid" : "list"
            },
            Office.JoinedButtons {
                readonly property var kinds: [Office.OfficeDocument.None, Office.OfficeDocument.Text, Office.OfficeDocument.Spreadsheet, Office.OfficeDocument.Presentation]
                visible: templatesPage.current
                currentIndex: kinds.indexOf(root.templateKind)
                iconsOnly: root.width < Kirigami.Units.gridUnit * 45
                model: [{ text: i18n("All") }, { text: i18n("Text Documents"), icon: Office.FileFormats.iconName(kinds[1]) },
                        { text: i18n("Spreadsheets"), icon: Office.FileFormats.iconName(kinds[2]) }, { text: i18n("Presentations"), icon: Office.FileFormats.iconName(kinds[3]) }]
                onActivated: (index) => root.templateKind = kinds[index]
            },
            Office.TipButton {
                visible: recentPage.current
                text: i18n("Forget All")
                icon.name: "edit-clear-history"
                enabled: Office.RecentFiles.entries.some(d => !d.pinned)
                onClicked: forgetDialog.open()
                ToolTip.text: i18n("Empty this list, but for the pinned documents")
            },
            Office.TipButton {
                objectName: "openDocument"
                visible: homePage.current || recentPage.current
                text: i18n("Open…")
                icon.name: "document-open"
                onClicked: root.actions.open.trigger()
                ToolTip.text: Office.Keymap.tip(i18n("Open a document"), "document.open")
            }
        ]

        // The document's messages are with the document; these are the screen's own.
        Office.NotificationArea {
            id: messages
            objectName: "welcomeNotifications"
            width: parent.width
            since: root.notesSince
            leavesTransient: true
        }
        SwipeView {
            anchors.fill: parent
            anchors.topMargin: messages.height
            interactive: false
            clip: true
            currentIndex: ["home", "recent", "templates", "about"].indexOf(root.page)

            // A page, built the first time it is shown.
            component Page: Loader {
                id: pageLoader
                required property string name
                readonly property bool current: root.page === name
                active: false
                onCurrentChanged: if (current) active = true
                Component.onCompleted: if (current) active = true
                visible: SwipeView.isCurrentItem
            }

            Page {
                id: homePage
                name: "home"
                sourceComponent: WelcomePageFrame {
                    id: home
                    function focusStart() { starts.count > 0 ? starts.focusFirst() : recent.focusFirst() }

                    // An empty document of each kind, then templates to the end of the row, or of two where few
                    // go in one, those used most first; every one found for a search.
                    readonly property var startList: {
                        const found = (list) => list.filter(t => (t.name + " " + t.line).toLowerCase().includes(root.query))
                        const cardOf = (t) => ({ name: t.name, line: Office.FileFormats.typeName(t.kind), kind: t.kind, file: t.file })
                        const most = ["letter.ott", "cv.ott", "budget.ots", "color-slides.otp", "invoice.ots"]
                            .map(id => Office.Templates.all.find(t => t.id === id)).filter(t => !!t)
                        const favourites = most.concat(Office.Templates.all.filter(t => !most.includes(t)))
                            .slice(0, starts.columns * (starts.columns < 5 ? 2 : 1) - 3)
                        return found([Office.OfficeDocument.Text, Office.OfficeDocument.Spreadsheet, Office.OfficeDocument.Presentation]
                                .map(k => ({ name: Office.FileFormats.typeName(k), line: i18n("Empty"), kind: k, file: "" })))
                            .concat(root.query === "" ? favourites.map(cardOf) : found(Office.Templates.all.map(cardOf)))
                    }

                    RecoveredWork {
                        Layout.fillWidth: true
                        recoveries: root.query === "" ? root.recoveries : []
                        onRestoreRequested: (entry) => root.restoreRequested(entry)
                        onDiscarded: root.refresh()
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: starts.count > 0
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.ListSectionHeader {
                            leftPadding: 0
                            Layout.fillWidth: true
                            text: i18n("New Document")
                        }
                        WelcomeCards {
                            id: starts
                            Layout.fillWidth: true
                            above: root.focusSearch
                            below: () => recent.focusFirst()
                            model: home.startList
                            delegate: WelcomeCard {
                                required property var modelData
                                objectName: "startCard"
                                Layout.fillWidth: true
                                name: modelData.name
                                line: modelData.line
                                kind: modelData.kind
                                file: modelData.file
                                onClicked: modelData.file ? root.templateRequested(modelData.file, modelData.name) : root.createRequested(modelData.kind)
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: recent.shown.length > 0
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.ListSectionHeader {
                            leftPadding: 0
                            Layout.fillWidth: true
                            text: i18n("Recent Documents")
                        }
                        Recent {
                            id: recent
                            limit: 12
                            above: () => starts.count > 0 ? starts.focusFirst() : root.focusSearch()
                        }
                    }

                    Kirigami.PlaceholderMessage {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.gridUnit * 3
                        visible: starts.count === 0 && recent.shown.length === 0
                        icon.name: "search"
                        text: i18n("Nothing matches “%1”", frame.search.text.trim())
                    }
                }
            }
            Page {
                id: recentPage
                name: "recent"
                sourceComponent: WelcomePageFrame {
                    function focusStart() { every.focusFirst() }
                    Recent {
                        id: every
                        above: root.focusSearch
                    }
                    Kirigami.PlaceholderMessage {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.gridUnit * 3
                        visible: every.shown.length === 0
                        icon.name: root.query === "" ? "document-open-recent" : "search"
                        text: root.query === "" ? i18n("No recent documents") : i18n("No recent document matches “%1”", frame.search.text.trim())
                    }
                }
            }
            Page {
                id: templatesPage
                name: "templates"
                sourceComponent: WelcomeTemplates {
                    query: root.query
                    kind: root.templateKind
                    above: root.focusSearch
                    onTemplateRequested: (file, name) => root.templateRequested(file, name)
                    onEditRequested: (file) => root.openRequested([file])
                }
            }
            Page {
                name: "about"
                sourceComponent: WelcomeAbout {}
            }
        }
    }

    Office.ConfirmDialog {
        id: forgetDialog
        title: i18n("Forget the recent documents?")
        subtitle: i18n("The list is emptied, but for the pinned ones. The documents stay where they are.")
        confirmText: i18n("Forget All")
        confirmIcon: "edit-clear-history"
        onConfirmed: Office.RecentFiles.clear()
    }
    // The earlier versions of a document not open here: the way back to one that no longer opens.
    Office.VersionsDialog {
        id: versions
        file: ""
        onRestoreRequested: (version) => root.templateRequested(version, versions.name)
        onCopyRequested: (version, name) => root.templateRequested(version, name)
    }

    // Documents dropped anywhere on the screen open.
    DropArea {
        id: drop
        anchors.fill: parent
        onEntered: (drag) => drag.accepted = drag.hasUrls
        onDropped: (dropped) => { root.openRequested(dropped.urls); dropped.accept(Qt.CopyAction) }
        Rectangle {
            anchors.fill: parent
            visible: drop.containsDrag
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.1)
            Office.DashedFrame {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing
                strokeColor: Kirigami.Theme.highlightColor
                strokeWidth: 2
                radius: Kirigami.Units.cornerRadius
            }
            Kirigami.Heading {
                anchors.centerIn: parent
                text: i18n("Release to open")
            }
        }
    }
}
