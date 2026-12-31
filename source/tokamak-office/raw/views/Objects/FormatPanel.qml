// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What is at the right of a document: how the objects selected look, or else the panel put in here.
Item {
    id: root

    default property alias other: other.data
    required property Office.DocumentView view
    readonly property bool objects: root.view.object.rect !== undefined || settings.shown
    implicitWidth: settings.implicitWidth

    Office.ObjectSettings {
        id: settings
        anchors.fill: parent
        visible: root.objects
    }
    Item {
        id: other
        anchors.fill: parent
        visible: !root.objects
    }
}
