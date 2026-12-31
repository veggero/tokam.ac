// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import QtQuick.Window
import org.kde.kirigami as Kirigami
import Office as Office

// The slide that is up and all that can be done on it with a pointer or a finger.
FocusScope {
    id: root

    required property Item presenter
    // The audience's: its videos play, slides are drawn for its size, and what moves does at its pace.
    property bool leads: false
    readonly property Office.SlideShow show: root.presenter.show
    readonly property Office.ShowTools tools: root.presenter.tools

    Keys.onPressed: (event) => event.accepted = root.presenter.key(event)

    // --- What is seen ---

    // Under the slide, for a video on it to take its own clicks.
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
        property point pressedAt
        property bool resting: false
        property real wheeled: 0
        readonly property bool draws: root.tools.tool === "pen" || root.tools.tool === "eraser"
        property var under: ({})

        cursorShape: root.leads && root.presenter.settings.pointer === false && !root.tools.tool && !menu.shown ? Qt.BlankCursor
            : root.tools.tool === "laser" || root.tools.tool === "eraser" ? Qt.BlankCursor
            : root.tools.tool === "pen" ? Qt.CrossCursor
            : pointer.under?.does ? Qt.PointingHandCursor
            : root.leads && pointer.resting ? Qt.BlankCursor : Qt.ArrowCursor
        Timer { id: rest; interval: 2500; running: root.leads; onTriggered: pointer.resting = true }

        function moved(mouse) {
            pointer.resting = false
            rest.restart()
            const at = stage.partOf(Qt.point(mouse.x, mouse.y))
            root.tools.at = root.tools.tool && at.x >= 0 && at.y >= 0 && at.x <= 1 && at.y <= 1 ? at : null
            pointer.under = root.tools.tool || root.show.changing ? {} : root.show.play.under(at)
            return at
        }
        onExited: root.tools.at = null
        onPositionChanged: (mouse) => {
            const at = pointer.moved(mouse)
            if (pointer.pressedButtons & Qt.LeftButton && pointer.draws) root.tools.drag(at)
        }
        onPressed: (mouse) => {
            root.forceActiveFocus()
            pointer.pressedAt = Qt.point(mouse.x, mouse.y)
            const at = pointer.moved(mouse)
            if (mouse.button === Qt.LeftButton && pointer.draws) root.tools.press(at)
        }
        onReleased: (mouse) => {
            if (mouse.button === Qt.RightButton) return menu.load().popup()
            if (mouse.button === Qt.BackButton || mouse.button === Qt.MiddleButton && mouse.modifiers & Qt.ShiftModifier) return root.show.previous()
            if (mouse.button !== Qt.LeftButton) return root.show.next()
            if (pointer.draws) return root.tools.lift()
            const across = mouse.x - pointer.pressedAt.x, down = mouse.y - pointer.pressedAt.y
            // A finger moved sideways turns the slide.
            if (mouse.source !== Qt.MouseEventNotSynthesized && Math.abs(across) > Kirigami.Units.gridUnit * 3 && Math.abs(across) > Math.abs(down) * 1.5)
                return across < 0 ? root.show.next() : root.show.previous()
            root.show.click(stage.partOf(Qt.point(mouse.x, mouse.y)))
        }
        onCanceled: root.tools.lift()
        onWheel: (wheel) => {
            pointer.wheeled += wheel.angleDelta.y || -wheel.angleDelta.x
            // A step a notch, however finely it turns.
            if (Math.abs(pointer.wheeled) < 120) return
            pointer.wheeled < 0 ? root.show.next() : root.show.previous()
            pointer.wheeled = 0
        }
    }

    Office.SlideStage {
        id: stage
        anchors.fill: parent
        show: root.show
        plays: root.leads
        clickable: !root.tools.tool

        component Stroke: Shape {
            id: stroke
            property var drawn
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: stroke.drawn?.color ?? "transparent"
                strokeWidth: (stroke.drawn?.width ?? 0) * stroke.width
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: stroke.drawn ? root.tools.path(stroke.drawn.points, stroke.width, stroke.height) : "" }
            }
        }
        Repeater {
            model: root.tools.here.length
            Stroke { required property int index; drawn: root.tools.here[index] }
        }
        Stroke { visible: !!root.tools.live; drawn: root.tools.live }

        // The laser's spot, and how far the eraser reaches.
        Rectangle {
            visible: !!root.tools.at && (root.tools.tool === "laser" || root.tools.tool === "eraser")
            readonly property bool laser: root.tools.tool === "laser"
            width: parent.width * (laser ? 0.014 : root.tools.eraserSize)
            height: width
            radius: width / 2
            x: (root.tools.at?.x ?? 0) * parent.width - width / 2
            y: (root.tools.at?.y ?? 0) * parent.height - height / 2
            color: laser ? "#ff2d2d" : Qt.rgba(1, 1, 1, 0.35)
            border.color: laser ? "transparent" : Qt.rgba(0, 0, 0, 0.6)
            border.width: laser ? 0 : 1
            Rectangle {
                visible: parent.laser
                z: -1
                anchors.centerIn: parent
                width: parent.width * 2.4
                height: width
                radius: width / 2
                color: Qt.rgba(1, 0.1, 0.1, 0.28)
            }
        }
    }

    Binding { target: root.show; property: "window"; value: root.Window.window; when: root.leads }
    // Slides are drawn in the pixels there are, once the window has stopped changing size.
    readonly property size room: Qt.size(Math.round(root.width * Screen.devicePixelRatio), Math.round(root.height * Screen.devicePixelRatio))
    onRoomChanged: sized.restart()
    Timer { id: sized; interval: root.presenter.windowed ? 200 : 0; onTriggered: if (root.leads && root.room.width > 0) root.presenter.deck.room = root.room }

    // --- Said over it ---

    component Said: Label {
        color: "white"
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * (root.leads ? 1.3 : 1)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
    }
    Said {
        visible: root.show.state === Office.SlideShow.Ended
        width: parent.width
        y: Kirigami.Units.gridUnit * 2
        text: i18n("End of the slide show. Click to leave it.")
    }
    Said {
        visible: root.show.state === Office.SlideShow.Pausing
        anchors.centerIn: parent
        width: parent.width
        text: i18np("Starting over in %1 second", "Starting over in %1 seconds", root.show.pauseLeft)
    }
    // Over the slide in white on dark, whatever is on it.
    component Corner: Rectangle {
        default property alias text: label.text
        color: Qt.rgba(0, 0, 0, 0.7)
        radius: Kirigami.Units.cornerRadius
        width: label.implicitWidth + Kirigami.Units.gridUnit
        height: label.implicitHeight + Kirigami.Units.smallSpacing * 2
        Said { id: label; anchors.centerIn: parent }
    }
    Corner {
        visible: root.leads && !root.presenter.hasConsole && root.presenter.typed !== ""
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: Kirigami.Units.gridUnit }
        text: i18nc("@info %1 the number of a slide", "Slide %1", root.presenter.typed)
    }
    Corner {
        visible: root.leads && root.show.rehearsing && root.show.state === Office.SlideShow.Showing
        anchors { bottom: parent.bottom; right: parent.right; margins: Kirigami.Units.gridUnit }
        text: i18nc("@info how long this slide has been up, and the whole show", "%1  of  %2", Office.ShowTime.of(root.show.slideElapsed), Office.ShowTime.of(root.show.elapsed))
    }
    Loader {
        anchors.fill: parent
        active: root.leads && root.presenter.listing && !root.presenter.hasConsole
        sourceComponent: Pane { Office.ShowSlides { anchors.fill: parent; presenter: root.presenter } }
        onLoaded: item.forceActiveFocus()
        onActiveChanged: if (!active) root.forceActiveFocus()
    }

    Office.MenuLoader { id: menu; sourceComponent: Office.ShowMenu { presenter: root.presenter } }
}
