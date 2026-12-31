// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import Office as Office

// A row of a panel: its name in the name column, then what is put in it.
SettingCells {
    id: root
    property string label
    property alias firstLine: name.firstLine

    named: root.label !== ""
    Layout.fillWidth: true
    width: parent ? parent.width : 0

    SettingLabel {
        id: name
        visible: root.label !== ""
        text: root.label
    }
}
