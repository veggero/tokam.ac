// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A setting in a row of commands: its name, then what is put in it.
Row {
    property alias label: name.text
    leftPadding: Kirigami.Units.smallSpacing * 1.5
    rightPadding: Kirigami.Units.smallSpacing
    spacing: Kirigami.Units.smallSpacing * 1.5
    height: implicitHeight
    Office.MutedLabel {
        id: name
        height: Office.SettingStyle.fieldHeight
        verticalAlignment: Text.AlignVCenter
    }
}
