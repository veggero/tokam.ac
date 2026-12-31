// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// What two fingers scroll where no Flickable has the contents: nothing to be seen, only the room there is and the place
// in it, for the scrolling to go on after the fingers lift, and to stop, as in every other view.
Flickable {
    id: root

    // Said by follow(), as they change together.
    property bool following: false
    signal moved()

    interactive: false
    onContentXChanged: if (!root.following) root.moved()
    onContentYChanged: if (!root.following) root.moved()

    function follow(room, place) {
        root.following = true
        root.contentWidth = room.width
        root.contentHeight = room.height
        root.contentX = place.x
        root.contentY = place.y
        root.following = false
    }

    Kirigami.WheelHandler {
        target: root
        // Fingers hold what they scroll. A wheel turns as elsewhere.
        onWheel: (event) => {
            if (!event.pixelDelta.x && !event.pixelDelta.y) return
            root.contentX = Math.max(0, Math.min(root.contentWidth - root.width, root.contentX - event.pixelDelta.x))
            root.contentY = Math.max(0, Math.min(root.contentHeight - root.height, root.contentY - event.pixelDelta.y))
            event.accepted = true
        }
    }
}
