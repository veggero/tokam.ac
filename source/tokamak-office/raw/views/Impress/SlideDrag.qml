// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// Slides dragged to another place in a ListView or a GridView of them: a line shows where they would go,
// and the view rolls on when the pointer is at its edge. Goes in the view, as its child.
Item {
    id: root

    required property Office.Slides slides
    required property Item view
    // Side by side, so the line stands.
    property bool across: false
    property bool dragging: false
    // They go before this one.
    property int target: -1
    property point at

    function begin(index) {
        if (root.slides.masters) return
        if (!root.slides.picked.includes(index)) root.slides.pick(index)
        root.dragging = true
    }
    // To a point of the view.
    function move(point) {
        if (!root.dragging) return
        root.at = point
        const x = root.across ? Math.max(1, Math.min(root.view.contentItem.childrenRect.width - 1, point.x)) : 1, y = point.y + root.view.contentY
        const index = root.view.indexAt(x, y)
        if (index < 0) return root.target = y < 0 ? 0 : root.slides.count
        const item = root.view.itemAtIndex(index)
        root.target = index + ((root.across ? x > item.x + item.width / 2 : y > item.y + item.height / 2) ? 1 : 0)
    }
    function end() {
        if (root.dragging && root.target >= 0) root.slides.place(root.slides.picked, root.target)
        root.dragging = false
        root.target = -1
    }

    FrameAnimation {
        readonly property real edge: Kirigami.Units.gridUnit * 2
        readonly property real pull: root.at.y < edge ? root.at.y - edge : root.at.y > root.view.height - edge ? root.at.y - root.view.height + edge : 0
        running: root.dragging && pull !== 0
        onTriggered: {
            root.view.contentY = Math.max(0, Math.min(root.view.contentHeight - root.view.height, root.view.contentY + pull * 10 * frameTime))
            root.move(root.at)
        }
    }

    Rectangle {
        // The one it stands after, or before the first.
        readonly property bool last: root.target > 0 && (!root.across || root.target === root.slides.count)
        readonly property Item beside: root.target < 0 ? null : root.view.itemAtIndex(last ? root.target - 1 : root.target)
        parent: root.view.contentItem
        visible: beside !== null
        z: 2
        x: !beside ? 0 : root.across ? beside.x + (last ? beside.width : 0) - 1 : Kirigami.Units.largeSpacing
        y: !beside ? 0 : root.across ? beside.y + Kirigami.Units.largeSpacing : beside.y + (last ? beside.height : 0) - 1
        width: root.across ? 2 : root.view.width - Kirigami.Units.largeSpacing * 2
        height: !root.across ? 2 : beside ? beside.height - Kirigami.Units.largeSpacing * 2 : 0
        radius: 1
        color: Kirigami.Theme.highlightColor
    }
}
