// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A page of the Settings window: its sections in a centred column that scrolls.
ScrollView {
    id: root

    // The page's settings in AppSettings.defaults, which Reset All puts back.
    property string defaultsOf: ""
    // What the window's Reset All does here, and whether there is anything for it to do.
    property bool changed: root.defaultsOf !== "" && !Office.AppSettings.isDefault(root.defaultsOf)
    property string resetTip: i18n("Put every setting on this page back to its default")
    function askReset() { resetPrompt.open() }
    // Its settings were put back: the window makes the page again, as a
    // control the person changed no longer follows its setting.
    signal defaultsRestored()
    default property alias content: column.data
    // Its rows in page order, which the search scrolls to the first match of.
    property var searchRows: []
    readonly property string query: Office.WindowContext.search.trim().toLowerCase()
    // Some of them match: the others stand back.
    property bool narrowed: false

    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    // As wide as its column likes to be. The style's own width is its
    // content's, which takes the page's width, which the window's layout
    // takes from this: a loop.
    implicitWidth: 720 + Kirigami.Units.gridUnit * 2

    // The control Tab moves to is scrolled into view.
    Office.FocusReveal {
        flickable: root.contentItem
        margin: Kirigami.Units.gridUnit
    }

    // Once the rows have matched, laid out as they now are.
    onQueryChanged: Qt.callLater(root.reveal)
    Component.onCompleted: Qt.callLater(root.reveal)
    function reveal() {
        column.ensurePolished()
        let first = root.searchRows.find(r => r && r.matched && r.visible)
        let flick = root.contentItem
        root.narrowed = !!first
        if (first) flick.contentY = Math.max(0, Math.min(first.mapToItem(flick.contentItem, 0, 0).y - Kirigami.Units.gridUnit * 3, flick.contentHeight - flick.height))
    }

    Item {
        width: root.availableWidth
        implicitHeight: column.implicitHeight + Kirigami.Units.gridUnit * 2

        ColumnLayout {
            id: column
            y: Kirigami.Units.gridUnit
            width: Math.min(720, parent.width - Kirigami.Units.gridUnit * 2)
            x: (parent.width - width) / 2
            spacing: Kirigami.Units.largeSpacing
        }
    }

    Office.ConfirmDialog {
        id: resetPrompt
        title: i18n("Reset all settings on this page?")
        subtitle: i18n("Every one of them goes back to its default.")
        confirmText: i18n("Reset All")
        confirmIcon: "edit-undo"
        onConfirmed: {
            Office.AppSettings.resetPage(root.defaultsOf)
            root.defaultsRestored()
        }
    }
}
