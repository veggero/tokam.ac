// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A pane of a SplitView that slides in and out: `open` moves it between nothing
// and the size it was last dragged to, remembered under `name`, while its content
// keeps that size and slides in from behind the window's `edge`, cut rather than
// squashed. In a window too small for that size it opens only to `maximumSize`,
// and back to the size once there is room.
Item {
    id: pane

    property bool open: false
    property int edge: Qt.LeftEdge
    property real minimumSize: 0
    property real defaultSize: Kirigami.Units.gridUnit * 15
    // The most it takes, so the view beside it keeps room; never below minimumSize.
    property real maximumSize: Infinity
    property string name
    default property alias content: holder.data

    readonly property bool horizontal: pane.edge === Qt.LeftEdge || pane.edge === Qt.RightEdge
    // The size it opens to, and what of it the window has room for.
    property real size: pane.defaultSize
    readonly property real fittedSize: Math.min(pane.size, Math.max(pane.minimumSize, pane.maximumSize))
    // 0 shut, 1 open.
    property real openness: pane.open ? 1 : 0
    Behavior on openness {
        // Not while it is being made: a panel left open is there at once.
        enabled: pane.restored
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Office.Motion.easing(pane.open) }
    }
    readonly property real extent: Math.round(pane.fittedSize * pane.openness)

    visible: pane.openness > 0
    clip: pane.openness < 1
    SplitView.preferredWidth: pane.horizontal ? pane.extent : -1
    SplitView.preferredHeight: pane.horizontal ? -1 : pane.extent
    SplitView.minimumWidth: pane.horizontal && pane.openness === 1 ? pane.minimumSize : 0
    SplitView.minimumHeight: !pane.horizontal && pane.openness === 1 ? pane.minimumSize : 0
    SplitView.maximumWidth: pane.horizontal ? Math.max(pane.minimumSize, pane.maximumSize) : Infinity
    SplitView.maximumHeight: pane.horizontal ? Infinity : Math.max(pane.minimumSize, pane.maximumSize)

    // A drag on the handle is the user choosing a new size, kept once they let go.
    readonly property bool userResizing: pane.openness === 1 && !!pane.SplitView.view && pane.SplitView.view.resizing
    onWidthChanged: if (pane.userResizing && pane.horizontal) pane.size = pane.width
    onHeightChanged: if (pane.userResizing && !pane.horizontal) pane.size = pane.height
    onUserResizingChanged: if (!pane.userResizing && pane.name !== "") kept.setValue(pane.name, pane.size)

    // The size remembered under `name`, else the default; a pane whose name
    // follows what it shows opens each content at its own size.
    function restore() {
        const size = pane.name !== "" ? Number(kept.value(pane.name, 0)) : 0
        pane.size = size > 0 ? Math.max(pane.minimumSize, size) : pane.defaultSize
    }
    // It does not slide for what work() changes.
    function atOnce(work) {
        pane.restored = false
        work()
        pane.restored = true
    }
    property bool restored: false
    Component.onCompleted: { pane.restore(); Qt.callLater(() => pane.restored = true) }
    onNameChanged: pane.restore()
    onDefaultSizeChanged: pane.restore()
    Behavior on size {
        enabled: pane.restored && pane.openness === 1 && !pane.userResizing
        NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }
    Settings { id: kept; category: "Panels" }

    // Pinned to the edge that moves, so it slides in with it; the pane's
    // children fill it.
    Item {
        id: holder
        width: pane.horizontal && pane.openness < 1 ? Math.max(pane.fittedSize, pane.width) : pane.width
        height: !pane.horizontal && pane.openness < 1 ? Math.max(pane.fittedSize, pane.height) : pane.height
        x: pane.edge === Qt.LeftEdge ? pane.width - width : 0
        y: pane.edge === Qt.TopEdge ? pane.height - height : 0
    }
}
