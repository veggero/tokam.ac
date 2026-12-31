// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// The strip along the top of a side panel: its title, or whatever `leading`
// puts there instead, with the panel's own tools at the right end and a hairline
// under it.
Item {
    id: root

    property string title
    // Stands in for the title, e.g. a breadcrumb.
    property Component leading: null
    // Right-aligned tools: flat ToolButtons, a JoinedButtons.
    default property alias tools: toolRow.data

    implicitHeight: Kirigami.Units.gridUnit * 2 + 2
    Layout.fillWidth: true

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing
        anchors.rightMargin: Kirigami.Units.smallSpacing * 2
        spacing: Kirigami.Units.smallSpacing

        Loader {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            sourceComponent: root.leading ?? titleComponent
        }

        RowLayout {
            id: toolRow
            spacing: 0
        }
    }

    Component {
        id: titleComponent
        // Gives way to the tools when only a stub of it would fit.
        Label {
            objectName: "panelTitle"
            text: root.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            visible: width >= Math.min(implicitWidth, Kirigami.Units.gridUnit * 4)
        }
    }

    Kirigami.Separator {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        opacity: 0.6
    }
}
