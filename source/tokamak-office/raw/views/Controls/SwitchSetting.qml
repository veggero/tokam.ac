// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// On or off: its name at the left, the switch at the right. A click anywhere on the row turns it.
Item {
    id: root

    property string text
    property bool on: false
    signal asked(bool wanted)

    Layout.fillWidth: true
    implicitWidth: row.implicitWidth
    implicitHeight: Math.max(row.implicitHeight, Kirigami.Units.gridUnit * 1.55)

    TapHandler { onTapped: toggle.toggle() }
    RowLayout {
        id: row
        anchors.fill: parent
        spacing: Office.SettingStyle.columnGap
        Label {
            text: root.text
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Switch {
            id: toggle
            Accessible.name: root.text
            Office.TickFollows {
                button: toggle
                on: root.on
                onAsked: (wanted) => root.asked(wanted)
            }
        }
    }
}
