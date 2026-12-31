// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// One of a few options: side by side where there is room for all of them, a list otherwise.
Item {
    id: root

    required property var options
    required property int storedIndex
    // Options asked for each time the list opens.
    property bool dynamic: false
    // What the choice is about, for a screen reader.
    property string name
    // Several that differ: nothing reads as chosen.
    property bool mixed: false
    readonly property int shownIndex: root.mixed ? -1 : root.storedIndex
    signal activated(int index)
    signal refresh()

    // Options that are a standard action's, drawn as its icon: an alignment.
    readonly property var knownIcons: ({ "Left": "format-justify-left", "Center": "format-justify-center", "Right": "format-justify-right", "Justify": "format-justify-fill" })
    readonly property var icons: root.options.every(o => String(o) in root.knownIcons) ? root.options.map(o => root.knownIcons[String(o)]) : []

    FontMetrics { id: metrics; font: Kirigami.Theme.defaultFont }
    readonly property real widest: Math.max(0, ...root.options.map(option => Math.ceil(metrics.advanceWidth(String(option)))))
    readonly property bool sideBySide: !root.dynamic && (root.icons.length > 0 || (root.widest + Kirigami.Units.gridUnit) * root.options.length <= root.width)

    Layout.fillWidth: true
    implicitHeight: loader.item ? loader.item.implicitHeight : 0
    implicitWidth: Kirigami.Units.gridUnit * 4

    Loader {
        id: loader
        width: parent.width
        // Nothing until the options and the room for them are known, so a control is built once.
        sourceComponent: root.options.length === 0 && !root.dynamic || root.width <= 0 ? null : root.sideBySide ? joined : list
    }
    Component {
        id: joined
        Office.JoinedButtons {
            Accessible.name: root.name
            fill: true
            model: root.options.map((option, i) => root.icons.length ? { icon: root.icons[i], tip: option } : { text: option })
            currentIndex: root.shownIndex
            onActivated: (index) => root.activated(index)
        }
    }
    Component {
        id: list
        Office.OptionsCombo {
            Accessible.name: root.name
            options: root.options
            storedIndex: root.shownIndex
            detail: root.mixed ? i18nc("@info several values that differ", "Mixed") : ""
            onRefresh: root.refresh()
            onActivated: (index) => root.activated(index)
        }
    }
}
