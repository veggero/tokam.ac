// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// Draws a path for an object over the slide: held down, the pointer draws; clicked, it goes from point to
// point, until a double click, Return or a click on the first one.
Item {
    id: root

    property rect slide
    // Where the object is on the slide.
    property rect object
    signal done(string path)
    signal cancelled()

    // As MotionPaths has them, in parts of the slide from the middle of the object.
    property var points: []
    property var stroke: []
    property var hover: null
    readonly property point middle: Qt.point(root.slide.x + root.object.x + root.object.width / 2, root.slide.y + root.object.y + root.object.height / 2)
    function toView(point) { return { x: root.middle.x + point.x * root.slide.width, y: root.middle.y + point.y * root.slide.height } }
    function toPath(at) { return { x: (at.x - root.middle.x) / root.slide.width, y: (at.y - root.middle.y) / root.slide.height, c1: null, c2: null, begins: false, closes: false } }
    // One that begins on the object begins from its middle.
    function begin(at) {
        const inside = at.x >= root.slide.x + root.object.x && at.x <= root.slide.x + root.object.x + root.object.width && at.y >= root.slide.y + root.object.y && at.y <= root.slide.y + root.object.y + root.object.height
        root.points = [Object.assign(root.toPath(inside ? root.middle : at), { begins: true })]
    }
    function end() {
        if (root.points.length > 1) root.done(Office.MotionPaths.write(root.points))
        else root.cancelled()
    }

    focus: true
    Keys.onEscapePressed: root.cancelled()
    Keys.onReturnPressed: root.end()
    Keys.onEnterPressed: root.end()
    Keys.onPressed: (event) => {
        if (event.key !== Qt.Key_Backspace) return
        event.accepted = true
        root.points = root.points.slice(0, -1)
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Kirigami.Theme.highlightColor
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: Office.MotionPaths.write([...root.points, ...root.stroke, ...root.points.length && !root.stroke.length && root.hover ? [root.hover] : []], p => { const at = root.toView(p); return { x: +at.x.toFixed(2), y: +at.y.toFixed(2) } })
            }
        }
    }
    Repeater {
        model: root.points.length
        Rectangle {
            required property int index
            readonly property var at: root.points[index] ? root.toView(root.points[index]) : root.middle
            x: at.x - 4.5
            y: at.y - 4.5
            width: 9
            height: 9
            radius: 4.5
            color: "white"
            border.color: Kirigami.Theme.highlightColor
            border.width: 1.5
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.CrossCursor
        property bool ended: false
        property bool first: false
        onWheel: (wheel) => wheel.accepted = false
        onPressed: (mouse) => {
            root.forceActiveFocus()
            ended = mouse.button === Qt.RightButton
            if (ended) return root.end()
            first = !root.points.length
            if (first) root.begin(mouse)
        }
        onPositionChanged: (mouse) => {
            root.hover = root.toPath(mouse)
            if (!pressed || ended) return
            const last = root.toView(root.stroke.length ? root.stroke[root.stroke.length - 1] : root.points[root.points.length - 1])
            if (Math.hypot(mouse.x - last.x, mouse.y - last.y) > 3) root.stroke = [...root.stroke, root.toPath(mouse)]
        }
        onReleased: (mouse) => {
            if (ended) return
            const last = root.points[root.points.length - 1]
            if (root.stroke.length > 3) {
                const drawn = Office.MotionPaths.smooth([last, ...root.stroke], 4 / root.slide.width).slice(1)
                root.stroke = []
                root.points = [...root.points, ...drawn]
                if (first) root.end()
                return
            }
            root.stroke = []
            if (first) return
            const start = root.toView(root.points[0])
            const closes = root.points.length > 2 && Math.hypot(mouse.x - start.x, mouse.y - start.y) < 8
            root.points = [...root.points, closes ? Object.assign({}, root.points[0], { begins: false, closes: true }) : root.toPath(mouse)]
            if (closes) root.end()
        }
        onDoubleClicked: { ended = true; root.end() }
    }

    // What to do.
    Office.FloatingSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Kirigami.Units.largeSpacing
        width: words.implicitWidth + Kirigami.Units.largeSpacing * 2
        height: words.implicitHeight + Kirigami.Units.smallSpacing * 3
        Label {
            id: words
            anchors.centerIn: parent
            text: root.points.length ? i18n("Click on the next point; a double click ends the path") : i18n("Press and draw a path, or click from point to point")
        }
    }
}
