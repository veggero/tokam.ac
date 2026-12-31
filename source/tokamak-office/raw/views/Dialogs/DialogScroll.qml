// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A part of a dialog that scrolls. Where LibreOffice shifts what is in it by itself, the bar is its.
Item {
    id: root

    required property Office.DialogControl control
    readonly property var bar: root.control.values.vertical ?? ({})
    readonly property bool shifted: root.control.values.user_managed_scrolling === true && root.bar.policy !== "never" && root.bar.upper - root.bar.lower > root.bar.page_size
    readonly property bool drawing: {
        let inner = root.control
        while (inner.children.length === 1) inner = inner.children[0]
        return inner.type === "drawingarea"
    }
    // A drawing is all in sight, whatever is said of it.
    readonly property bool scrolls: !root.shifted && !root.drawing && inside.implicitHeight > root.height + 1

    // Not taller than this: what is beside it, and the answers, stay in sight.
    readonly property real most: Kirigami.Units.gridUnit * 26
    readonly property real barWidth: scrollBar.implicitWidth + 2
    implicitWidth: inside.implicitWidth + (root.shifted || (!root.drawing && inside.implicitHeight > root.most) ? root.barWidth : 0)
    implicitHeight: root.drawing ? inside.implicitHeight : Math.min(inside.implicitHeight, root.most)

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.rightMargin: root.shifted || root.scrolls ? root.barWidth : 0
        contentWidth: Math.max(width, inside.implicitWidth)
        contentHeight: Math.max(height, inside.implicitHeight)
        interactive: root.scrolls
        boundsBehavior: Flickable.StopAtBounds
        clip: contentHeight > height || contentWidth > width
        Office.DialogBox {
            id: inside
            control: root.control
            width: flick.contentWidth
            height: flick.contentHeight
        }
        ScrollBar.vertical: root.shifted ? null : flickBar
    }
    ScrollBar { id: flickBar; policy: root.scrolls ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff; parent: root; anchors { right: parent.right; top: parent.top; bottom: parent.bottom } }
    ScrollBar {
        id: scrollBar
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        policy: root.shifted ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        readonly property real range: Math.max(1, root.bar.upper - root.bar.lower)
        size: root.shifted ? root.bar.page_size / range : 1
        position: root.shifted ? (root.bar.value - root.bar.lower) / range : 0
        onPositionChanged: if (pressed) root.control.send("scrollv", Math.round(root.bar.lower + position * range))
    }
    // The lines LibreOffice shifts go by what one of them takes here.
    readonly property real step: root.height / Math.max(1, root.bar.page_size ?? 1)
    Office.FingerScroller {
        id: fingers
        anchors.fill: parent
        visible: root.shifted
        readonly property real most: root.shifted ? root.bar.upper - root.bar.lower - root.bar.page_size : 0
        readonly property int line: Math.round(fingers.contentY / root.step)
        function settle() {
            if (root.shifted && !answer.running) fingers.follow(Qt.size(width, height + fingers.most * root.step), Qt.point(0, (root.bar.value - root.bar.lower) * root.step))
        }
        onMoved: answer.restart()
        onLineChanged: if (!fingers.following) root.control.send("scrollv", Math.round(root.bar.lower + fingers.line))
        Component.onCompleted: fingers.settle()
        // What it says while it is on its way is where it was.
        Timer { id: answer; interval: 300; onTriggered: fingers.settle() }
        Connections { target: root; function onBarChanged() { fingers.settle() } function onStepChanged() { fingers.settle() } }
    }
}
