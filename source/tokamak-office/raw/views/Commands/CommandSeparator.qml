// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// Between two groups of a row of commands.
Item {
    readonly property bool separates: true
    implicitWidth: Kirigami.Units.smallSpacing * 2 + 1
    implicitHeight: Kirigami.Units.gridUnit
    Kirigami.Separator {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Kirigami.Units.smallSpacing
        height: parent.height - Kirigami.Units.smallSpacing * 2
    }
}
