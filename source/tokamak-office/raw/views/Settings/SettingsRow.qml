// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// One setting on a card: its name and what it does on the left, the control
// on the right.
ItemDelegate {
    id: root

    property string description: ""
    // Other words the Settings window's search finds it by.
    property string keywords: ""
    // The control, placed on the right.
    default property alias trailing: trailingSlot.data
    // What the row has to say about its setting, under it and as wide.
    property alias below: belowSlot.data
    property bool belowShown: false
    // The AppSettings switch the row is, by name, or "": then a click anywhere on it toggles the setting.
    property string setting: ""
    // A row that does something when clicked: hovered like a list item.
    property bool activatable: root.setting !== ""
    onClicked: if (root.setting !== "") Office.AppSettings[root.setting] = !Office.AppSettings[root.setting]
    // Named by the Settings window's search: the page's others stand back.
    readonly property string query: Office.WindowContext.search.trim().toLowerCase()
    readonly property bool matched: root.query.length >= 2
        && (root.text + " " + root.description + " " + root.keywords).toLowerCase().includes(root.query)

    // The page it is on.
    property Item page: null
    opacity: root.page?.narrowed && !root.matched ? 0.4 : 1
    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

    Layout.fillWidth: true
    hoverEnabled: root.activatable
    focusPolicy: root.activatable ? Qt.StrongFocus : Qt.NoFocus
    // Known to its page, which scrolls to the first row a search names.
    Component.onCompleted: {
        for (let p = root.parent; p; p = p.parent)
            if (p.searchRows !== undefined) { p.searchRows.push(root); root.page = p; break }
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    text: root.text
                    // A narrow window wraps the name rather than cutting it.
                    wrapMode: Text.Wrap
                }
                Label {
                    Layout.fillWidth: true
                    visible: root.description !== ""
                    text: root.description
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                    wrapMode: Text.Wrap
                }
            }
            RowLayout {
                id: trailingSlot
                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                spacing: Kirigami.Units.smallSpacing
                Switch {
                    id: settingSwitch
                    visible: root.setting !== ""
                    Office.TickFollows {
                        button: settingSwitch
                        on: root.setting !== "" && Office.AppSettings[root.setting]
                        onAsked: (wanted) => Office.AppSettings[root.setting] = wanted
                    }
                }
            }
        }
        ColumnLayout {
            id: belowSlot
            Layout.fillWidth: true
            visible: root.belowShown
            spacing: Kirigami.Units.smallSpacing
        }
    }
}
