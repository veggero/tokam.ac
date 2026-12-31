// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// One choice of several of a dialog, with a picture of it where there is one.
RadioButton {
    id: root

    required property Office.DialogControl control
    readonly property bool leads: true
    // The controls say which others it goes with.
    autoExclusive: false
    text: root.control.text.replace(/:\s*$/, "")
    Accessible.name: root.control.label
    Accessible.description: root.control.tip
    rightPadding: picture.visible ? picture.width + Kirigami.Units.smallSpacing : 0
    onClicked: {
        root.checked = Qt.binding(() => root.control.checked)
        root.control.setChecked(true)
    }
    checked: root.control.checked
    Image {
        id: picture
        visible: root.control.picture !== ""
        source: root.control.picture
        anchors.verticalCenter: parent.verticalCenter
        x: root.implicitWidth - width
    }
}
