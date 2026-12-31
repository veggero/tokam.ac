// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// The way an object goes, drawn over the slide, which it is as large as. Its points can be dragged, the
// small ones between them become points of their own, and a double click takes one away.
Item {
    id: root

    property string path
    // Where the object is.
    property rect from
    property bool picked: false
    property bool editable: false
    signal asked(int modifiers)
    signal changed(string path)

    // As it is being changed, until the document has it.
    property var edited: null
    onPathChanged: if (!dragged.on) root.edited = null
    readonly property var points: root.edited ?? Office.MotionPaths.parse(root.path)
    readonly property point middle: Qt.point(root.from.x + root.from.width / 2, root.from.y + root.from.height / 2)
    function toView(point) { return { x: root.middle.x + point.x * root.width, y: root.middle.y + point.y * root.height } }
    function toPath(x, y) { return { x: (x - root.middle.x) / root.width, y: (y - root.middle.y) / root.height } }
    readonly property var last: root.points.length ? root.toView(root.points[root.points.length - 1]) : root.middle
    readonly property var begin: root.points.length ? root.toView(root.points[0]) : root.middle
    readonly property color color: root.picked ? Kirigami.Theme.highlightColor : Kirigami.ColorUtils.linearInterpolation("#808080", Kirigami.Theme.highlightColor, 0.35)

    // Where it ends up.
    Rectangle {
        visible: root.picked
        x: Math.round(root.last.x - width / 2)
        y: Math.round(root.last.y - height / 2)
        width: Math.round(root.from.width)
        height: Math.round(root.from.height)
        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.08)
        border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.5)
    }
    Shape {
        id: line
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.picked ? 2 : 1.5
            strokeStyle: root.picked ? ShapePath.SolidLine : ShapePath.DashLine
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: Office.MotionPaths.write(root.points, p => { const at = root.toView(p); return { x: +at.x.toFixed(2), y: +at.y.toFixed(2) } }) }
        }
    }
    // The start is empty, the end is full.
    component End: Rectangle {
        property var at
        width: 9
        height: 9
        radius: 4.5
        x: at.x - width / 2
        y: at.y - height / 2
        border.width: 2
        border.color: root.color
        MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onPressed: (mouse) => root.asked(mouse.modifiers) }
    }
    End { visible: !root.editable; at: root.begin; color: "white" }
    End { visible: !root.editable; at: root.last; color: root.color }

    // Which point goes with the pointer.
    QtObject { id: dragged; property bool on: false; property int at: 0 }
    component Handle: Rectangle {
        id: handle
        property var at: ({ x: 0, y: 0 })
        // Before the first move: which point it is then.
        property var take: () => -1
        signal doubled()
        radius: width / 2
        x: at.x - width / 2
        y: at.y - height / 2
        color: "white"
        border.color: root.color
        border.width: 1.5
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.CrossCursor
            property point pressed: Qt.point(0, 0)
            onPressed: (mouse) => pressed = mapToItem(root, mouse.x, mouse.y)
            onPositionChanged: (mouse) => {
                const to = mapToItem(root, mouse.x, mouse.y)
                if (!dragged.on) {
                    if (Math.abs(to.x - pressed.x) + Math.abs(to.y - pressed.y) < 3) return
                    dragged.at = handle.take()
                    dragged.on = true
                }
                root.edited = Office.MotionPaths.moved(root.points, dragged.at, root.toPath(to.x, to.y))
            }
            onReleased: {
                if (!dragged.on) return
                dragged.on = false
                root.changed(Office.MotionPaths.write(root.edited))
            }
            onCanceled: { dragged.on = false; root.edited = null }
            onDoubleClicked: handle.doubled()
        }
    }
    Repeater {
        model: root.editable && root.points.length < 40 ? Math.max(0, root.points.length - 1) : 0
        Handle {
            required property int index
            readonly property var halves: root.points[index + 1]?.begins || !root.points[index + 1] ? null : Office.MotionPaths.split(root.points, index + 1)
            visible: !!halves
            width: 7
            height: 7
            opacity: 0.7
            at: halves ? root.toView(halves[index + 1]) : root.middle
            take: () => { root.edited = halves; return index + 1 }
        }
    }
    Repeater {
        model: root.editable ? root.points.length : 0
        Handle {
            id: point
            required property int index
            width: 11
            height: 11
            at: root.points[index] ? root.toView(root.points[index]) : root.middle
            color: index === root.points.length - 1 ? root.color : "white"
            take: () => index
            onDoubled: if (index > 0 && index < root.points.length - 1 && !root.points[index + 1].begins) root.changed(Office.MotionPaths.write(Office.MotionPaths.without(root.points, index)))
        }
    }
}
