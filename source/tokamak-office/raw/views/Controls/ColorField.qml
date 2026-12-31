// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A color, and the ones to pick from under it.
Button {
    id: field

    // "#rrggbb", or "" where none can be had.
    property string color
    property string noneText
    signal picked(string color)

    implicitWidth: Math.round(Kirigami.Units.gridUnit * 2.4)
    implicitHeight: Office.SettingStyle.fieldHeight
    Accessible.name: field.color || field.noneText
    onClicked: palette.load().open()

    Rectangle {
        anchors.fill: parent
        anchors.margins: Math.round(Kirigami.Units.smallSpacing * 1.2)
        radius: 2
        color: field.color || "transparent"
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
        Kirigami.Icon { anchors.centerIn: parent; height: parent.height; width: height; source: "edit-none"; visible: field.color === "" }
    }
    Office.MenuLoader {
        id: palette
        sourceComponent: Office.ColorPalette {
            parent: field
            y: field.height
            noneText: field.noneText
            current: field.color
            onPicked: (color) => field.picked(color)
        }
    }
}
