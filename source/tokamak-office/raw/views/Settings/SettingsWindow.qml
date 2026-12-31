// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Office as Office
import org.kde.kirigami as Kirigami

// The application's settings, which are only ever about this computer:
// searchable categories on the left, the chosen one's cards on the right.
Kirigami.AbstractApplicationWindow {
    id: root

    property string current: "general"
    readonly property alias search: frame.search
    // Restart Now in the message about settings that wait for one.
    signal restartRequested()
    // Quit, from here as from the main window: asked about there.
    signal quitRequested()
    Office.WindowContext.search: root.search.text

    // The document on show in the main window, or null.
    property var document: null

    readonly property var categories: [
        { id: "general", icon: "configure", name: i18n("General"), page: generalPage,
          keywords: i18n("startup starts welcome screen reopen last document empty recent history clear name author initials comments autosave save backup recovery format opendocument word excel powerpoint") },
        { id: "appearance", icon: "color-management", name: i18n("Appearance"), page: appearancePage,
          keywords: i18n("color scheme theme dark light pages white night") },
        { id: "editing", icon: "document-edit", name: i18n("Editing"), page: editingPage,
          keywords: i18n("language spelling dictionary words correct autocorrect format complete typing measurements units centimeters inches points smooth scrolling libreoffice options") },
        { id: "shortcuts", icon: "configure-shortcuts", name: i18n("Shortcuts"), page: shortcutsPage,
          keywords: i18n("keyboard keys shortcuts") },
    ]
    // Whether the Shortcuts page lists an action for `query`, by the rule its own
    // list is narrowed by: "ctrl+o" finds Open, "ctrl" no key. Apart from the
    // categories, whose page would be made again whenever a key is changed on it.
    function findsShortcut(query) {
        return Office.Keymap.custom.overrides !== null && Office.Keymap.contexts.some(c => c.actions.some(a => Office.Keymap.found(a.id, query)))
            || query.length > 2 && [0, 1, 2].some(kind => Office.CommandCatalog.all(kind).some(c => c.name.toLowerCase().includes(query)))
    }
    readonly property var shownCategories: {
        let q = root.search.text.trim().toLowerCase()
        if (q === "") return root.categories
        return root.categories.filter(c => c.name.toLowerCase().includes(q) || c.keywords.toLowerCase().includes(q)
                                           || c.id === "shortcuts" && root.findsShortcut(q))
    }
    readonly property var currentCategory: root.categories.find(c => c.id === root.current) ?? root.categories[0]

    // Shows the window on `category`, or on the one it last showed.
    function showCategory(category) {
        if (category !== "") root.current = category
        root.show()
        root.raise()
        root.requestActivate()
    }

    // Opened again, it shows every setting, not a search from before that may find none.
    onVisibleChanged: if (!visible) root.search.text = ""

    title: i18nc("@title:window", "Settings — Tokamak Office")
    // Its designed size, or what the screen has room for.
    width: Screen.desktopAvailableWidth > 0 ? Math.min(1100, Math.round(Screen.desktopAvailableWidth * 0.9)) : 1100
    height: Screen.desktopAvailableHeight > 0 ? Math.min(760, Math.round(Screen.desktopAvailableHeight * 0.9)) : 760
    minimumWidth: Kirigami.Units.gridUnit * 40
    minimumHeight: Kirigami.Units.gridUnit * 25

    onShownCategoriesChanged: {
        if (root.shownCategories.length > 0 && !root.shownCategories.some(c => c.id === root.current))
            root.current = root.shownCategories[0].id
    }

    Shortcut {
        sequences: Office.Keymap.keys("settings.close")
        onActivated: root.close()
    }
    Shortcut {
        sequences: Office.Keymap.keys("app.quit")
        onActivated: root.quitRequested()
    }
    // Kirigami's own, on Ctrl+Q whatever the Keymap says, closed only this window.
    Component.onCompleted: root.quitAction.enabled = false
    Shortcut {
        sequences: Office.Keymap.keys("settings.search")
        onActivated: root.search.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    Office.PagesFrame {
        id: frame
        anchors.fill: parent
        pages: root.shownCategories.map(c => ({ id: c.id, text: c.name, icon: c.icon }))
        current: root.current
        title: root.currentCategory.name
        onPicked: (id) => root.current = id
        search {
            objectName: "settingsSearch"
            placeholderText: i18n("Search settings")
            // Escape empties a search before it closes the window, which took it first.
            Keys.onShortcutOverride: (event) => event.accepted = event.key === Qt.Key_Escape && search.text !== ""
            Keys.onEscapePressed: (event) => { if (search.text !== "") search.text = ""; else event.accepted = false }
            onAccepted: if (root.shownCategories.length > 0) root.current = root.shownCategories[0].id
        }
        actions: Office.TipButton {
            objectName: "resetPage"
            text: i18n("Reset All")
            icon.name: "edit-undo"
            enabled: pageStack.currentItem?.changed ?? false
            onClicked: pageStack.currentItem.askReset()
            ToolTip.text: pageStack.currentItem?.resetTip ?? ""
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            StackView {
                id: pageStack
                property int row: root.categories.indexOf(root.currentCategory)
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                visible: root.shownCategories.length > 0
                initialItem: root.currentCategory.page
                // A category further down comes from the other side than one further up.
                onRowChanged: {
                    if (!pageStack.currentItem) return
                    const row = root.categories.indexOf(root.currentCategory)
                    pageStack.replace(null, root.currentCategory.page, {}, row > pageStack.last ? StackView.PushTransition : StackView.PopTransition)
                    pageStack.last = row
                }
                property int last: 0
                Component.onCompleted: pageStack.last = pageStack.row
                Connections {
                    target: pageStack.currentItem
                    ignoreUnknownSignals: true
                    function onDefaultsRestored() {
                        pageStack.replace(null, root.currentCategory.page, {}, StackView.Immediate)
                    }
                }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.shownCategories.length === 0
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 8
                    icon.name: "search"
                    text: i18n("No setting matches “%1”", root.search.text.trim())
                }
            }

            // Under the page: it shows as a setting is changed, and over the page it pushed
            // that setting, and everything else, down from under the pointer.
            Kirigami.InlineMessage {
                objectName: "restartMessage"
                Layout.fillWidth: true
                visible: Office.AppSettings.restartNeeded
                position: Kirigami.InlineMessage.Position.Footer
                type: Kirigami.MessageType.Information
                text: i18n("The color scheme applies after a restart.")
                showCloseButton: true
                actions: [Kirigami.Action {
                    objectName: "restartNow"
                    text: i18n("Restart Now")
                    icon.name: "system-reboot"
                    tooltip: i18n("Close Tokamak Office, asking about unsaved changes, and open it again with the same documents")
                    onTriggered: root.restartRequested()
                }]
            }
        }
    }

    Component { id: generalPage; GeneralSettings {} }
    Component { id: appearancePage; AppearanceSettings {} }
    Component { id: editingPage; EditingSettings { document: root.document; onOptionsRequested: root.close() } }
    Component { id: shortcutsPage; ShortcutSettings {} }
}
