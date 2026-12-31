// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// The first page of a document, as wide as it is given: a sheet or a slide
// fills it, a page of text stands in it with its foot cut off. Its kind's
// icon until there is a picture.
Item {
    id: root

    property url file
    // Given instead of a file's, for what is not a document yet.
    property url source: root.file.toString() ? Office.DocumentPicture.of(root.file) : ""
    property int kind: Office.OfficeDocument.Text
    readonly property bool loaded: image.status === Image.Ready
    readonly property bool upright: image.implicitHeight > image.implicitWidth

    clip: root.loaded

    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.min(parent.height * 0.5, Kirigami.Units.iconSizes.huge)
        height: width
        visible: !root.loaded
        source: Office.FileFormats.iconName(root.kind)
    }

    Rectangle {
        id: page
        readonly property real margin: root.upright ? Math.round(root.width * 0.14) : 0
        x: page.margin
        width: root.width - page.margin * 2
        height: Math.ceil(image.implicitHeight / Math.max(1, image.implicitWidth) * page.width)
        // Wider than it is high, all of it is there, in the middle.
        y: root.upright ? 0 : Math.max(0, Math.round((root.height - page.height) / 2))
        color: "white"
        border.color: Qt.rgba(0, 0, 0, 0.15)
        border.width: 1
        opacity: root.loaded ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
        Image {
            id: image
            anchors.fill: parent
            anchors.margins: page.border.width
            source: root.source
            asynchronous: true
            cache: false
            mipmap: true
            sourceSize.width: 480
        }
    }
}
