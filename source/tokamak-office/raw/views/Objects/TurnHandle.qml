// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// A handle over the selected object that turns it around its middle, with Shift by 15° at a time.
Item {
    id: root

    required property Office.DocumentView view
    readonly property var held: root.view.object
    readonly property rect at: root.held.rect ?? Qt.rect(0, 0, 0, 0)
    readonly property point middle: Qt.point(root.at.x + root.at.width / 2, root.at.y + root.at.height / 2)
    // With the clock, while it is dragged.
    property real turned: 0
    readonly property int reach: Math.round(Kirigami.Units.gridUnit * 1.4)
    // Under the object where there is no room over it.
    readonly property bool under: root.at.y < root.reach + grip.height / 2
    // LibreOffice numbers its kinds: a chart or a formula (23), a film (34) and a table (35) stay upright, and in a text (1) all but pictures.
    readonly property string context: root.view.document?.context ?? ""
    readonly property bool turns: ![undefined, 23, 34, 35].includes(root.held.type) && (root.held.type !== 1 || root.context === "Graphic" || root.view.document.kind !== Office.OfficeDocument.Text) && root.context !== "MultiObject"
        && (root.held.handles ?? []).filter(one => one.kind === "rectangle").length === 8
    visible: root.turns && !root.held.isCropMode && !root.view.readOnly && !root.view.caretVisible && !root.view.dragged.width

    // Its corners, which may be turned already.
    readonly property var corners: {
        const all = root.held.handles ?? [], found = [1, 3, 8, 6].map(number => all.find(one => one.kind === "rectangle" && one.number === number)?.point)
        return found.every(point => point) ? found : [Qt.point(at.x, at.y), Qt.point(at.x + at.width, at.y), Qt.point(at.x + at.width, at.y + at.height), Qt.point(at.x, at.y + at.height)]
    }
    // Then its outline is drawn here: a rectangle around it says little.
    readonly property bool tilted: root.visible && Math.abs(root.corners[0].y - root.corners[1].y) > 1 && Math.abs(root.corners[0].x - root.corners[3].x) > 1
    function around(point) {
        const by = root.turned * Math.PI / 180, x = point.x - root.middle.x, y = point.y - root.middle.y
        return Qt.point(root.middle.x + x * Math.cos(by) - y * Math.sin(by), root.middle.y + x * Math.sin(by) + y * Math.cos(by))
    }

    Shape {
        visible: root.tilted || root.turned !== 0
        ShapePath {
            fillColor: root.turned ? Qt.alpha(Kirigami.Theme.highlightColor, 0.12) : "transparent"
            strokeColor: Kirigami.Theme.highlightColor
            PathPolyline { path: [...root.corners, root.corners[0]].map(root.around) }
        }
    }
    Rectangle {
        visible: !grip.pressed
        x: Math.round(root.middle.x)
        y: root.under ? root.at.y + root.at.height : root.at.y - root.reach
        width: 1
        height: root.reach
        color: Kirigami.Theme.highlightColor
    }
    Rectangle {
        id: knob
        readonly property point place: root.around(Qt.point(root.middle.x, root.under ? root.at.y + root.at.height + root.reach : root.at.y - root.reach))
        width: 9
        height: 9
        radius: 5
        x: Math.round(place.x - 4.5)
        y: Math.round(place.y - 4.5)
        color: grip.containsMouse || grip.pressed ? Kirigami.Theme.highlightColor : "white"
        border.color: Kirigami.Theme.highlightColor
        border.width: 1.5
    }
    Office.FloatingSurface {
        visible: grip.pressed
        x: Math.round(knob.x + Kirigami.Units.gridUnit)
        y: Math.round(knob.y - Kirigami.Units.gridUnit)
        width: degrees.implicitWidth + Kirigami.Units.largeSpacing * 2
        height: degrees.implicitHeight + Kirigami.Units.smallSpacing * 2
        Label {
            id: degrees
            anchors.centerIn: parent
            text: i18nc("how far an object is turned, in degrees", "%1°", (Math.round((root.held.angle ?? 0) - root.turned) % 360 + 360) % 360)
        }
    }
    MouseArea {
        id: grip
        width: Kirigami.Units.gridUnit
        height: width
        // Where it was as it is held: it would run from under the pointer.
        x: Math.round(root.middle.x - width / 2)
        y: Math.round((root.under ? root.at.y + root.at.height + root.reach : root.at.y - root.reach) - height / 2)
        hoverEnabled: true
        preventStealing: true
        cursorShape: grip.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        function direction(mouse) { return Math.atan2(grip.y + mouse.y - root.middle.y, grip.x + mouse.x - root.middle.x) * 180 / Math.PI + (root.under ? -90 : 90) }
        onPositionChanged: (mouse) => {
            if (!grip.pressed) return
            const step = mouse.modifiers & Qt.ShiftModifier ? 15 : 1
            root.turned = Math.round(grip.direction(mouse) / step) * step
        }
        onReleased: {
            if (root.turned % 360) root.view.document.call("objects.turn", { by: -root.turned, title: i18nc("@action:undo", "Rotation") })
            root.turned = 0
        }
        onCanceled: root.turned = 0
    }
}
