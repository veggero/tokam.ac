// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// The functions of a kind, under a button.
Office.Popover {
    id: root

    required property Item calc
    property alias category: functions.category
    padding: Kirigami.Units.largeSpacing
    margins: Kirigami.Units.smallSpacing
    onOpened: functions.field.forceActiveFocus()

    Item {
        implicitWidth: Kirigami.Units.gridUnit * 16
        implicitHeight: Kirigami.Units.gridUnit * 20
        Office.FunctionList {
            id: functions
            anchors.fill: parent
            sideMargin: root.leftPadding
            onPicked: (name) => { root.close(); root.calc.insertFunction(name) }
        }
    }
}
