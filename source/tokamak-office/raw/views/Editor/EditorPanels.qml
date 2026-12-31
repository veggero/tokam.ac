// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The body of an editor: the document with a panel at either side. The panels
// slide in and out from the footer's toggles (EditorFooter { panels: … }); which
// ones are open and how wide they are is remembered under `name`.
//   leftPanels, rightPanels: [Office.EditorPanel]     shownLeft, shownRight: the open one's name, or ""
SplitView {
    id: panels

    property string name
    property list<Office.EditorPanel> leftPanels
    property list<Office.EditorPanel> rightPanels
    // The ones open the first time.
    property string shownLeft: panels.leftPanels.length ? panels.leftPanels[0].name : ""
    property string shownRight: panels.rightPanels.length ? panels.rightPanels[0].name : ""
    property real leftSize: Kirigami.Units.gridUnit * 12
    property real rightSize: Kirigami.Units.gridUnit * 16
    // The least the document keeps, however the panels are dragged.
    property real documentMinimumWidth: Kirigami.Units.gridUnit * 22
    default property alias content: middle.data
    readonly property alias leftPane: leftPane
    readonly property alias rightPane: rightPane

    function shows(name) { return name !== "" && (panels.shownLeft === name || panels.shownRight === name) }
    function show(name) {
        if (panels.leftPanels.some(panel => panel.name === name)) panels.shownLeft = name
        else if (panels.rightPanels.some(panel => panel.name === name)) panels.shownRight = name
        panels.keep()
    }
    function toggle(name) {
        if (!panels.shows(name)) return panels.show(name)
        if (panels.shownLeft === name) panels.shownLeft = ""
        else panels.shownRight = ""
        panels.keep()
    }
    function keep() {
        kept.setValue(panels.name + ".left", panels.shownLeft)
        kept.setValue(panels.name + ".right", panels.shownRight)
    }
    Settings { id: kept; category: "Panels" }
    Component.onCompleted: {
        const left = kept.value(panels.name + ".left"), right = kept.value(panels.name + ".right")
        if (left !== undefined) panels.shownLeft = left
        if (right !== undefined) panels.shownRight = right
    }

    handle: Office.SplitLine {}

    Side {
        id: leftPane
        name: panels.name + ".leftSize"
        edge: Qt.LeftEdge
        list: panels.leftPanels
        shown: panels.shownLeft
        defaultSize: panels.leftSize
        // The right one keeps its room first; this side gives way.
        maximumSize: panels.width - panels.documentMinimumWidth - rightPane.extent
    }

    Item {
        id: middle
        SplitView.fillWidth: true
        SplitView.minimumWidth: panels.documentMinimumWidth
    }

    Side {
        id: rightPane
        name: panels.name + ".rightSize"
        edge: Qt.RightEdge
        list: panels.rightPanels
        shown: panels.shownRight
        defaultSize: panels.rightSize
        maximumSize: panels.width - panels.documentMinimumWidth
    }

    component Side: Office.SlidingPane {
        id: side
        property list<Office.EditorPanel> list
        property string shown
        minimumSize: Kirigami.Units.gridUnit * 9
        open: side.shown !== ""
        SplitView.fillHeight: true

        // Each is built the first time it is shown, and the one last shown
        // stays while the pane slides shut; one taking another's place fades in.
        property string last
        onShownChanged: if (side.shown !== "") side.last = side.shown
        Repeater {
            model: side.list
            Loader {
                id: page
                required property var modelData
                readonly property bool current: page.modelData.name === side.last
                property bool wanted: false
                onCurrentChanged: if (page.current) page.wanted = true
                Component.onCompleted: if (page.current) page.wanted = true
                anchors.fill: parent
                active: page.wanted
                sourceComponent: page.modelData.content
                enabled: page.current
                opacity: page.current ? 1 : 0
                visible: page.opacity > 0
                Behavior on opacity {
                    enabled: side.openness === 1
                    NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Office.Motion.easing(page.current) }
                }
            }
        }
    }
}
