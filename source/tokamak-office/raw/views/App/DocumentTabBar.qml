// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The documents the window has open, one tab each, over the header of the one
// on show: its name, a dot while it has unsaved changes, and a button (or a
// middle click) that closes it. A tab dragged along the bar moves there.
//
// Part of the header, whose commands are those of the tab on show: buttons on
// the header's own surface, that one pressed. The close button of the others
// shows only under the pointer. Tabs share the width once they no longer fit,
// down to a least width, past which the strip scrolls, by the wheel too.
ToolBar {
    id: strip

    // The DocumentPages open, in order, and the one on show.
    required property var pages
    required property var current

    signal activated(var page)
    signal closeRequested(var page)
    // `page`'s tab dragged to be the `to`th.
    signal moveRequested(var page, int to)

    onPagesChanged: tabs.syncRows()
    bottomPadding: 0

    // Down or right goes on to the last tab.
    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        enabled: tabs.contentWidth > tabs.width
        onWheel: (event) => {
            const turn = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
            const pixels = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.pixelDelta.x
            const by = pixels !== 0 ? pixels : turn / 120 * Kirigami.Units.gridUnit * 3
            const least = tabs.originX, most = tabs.originX + tabs.contentWidth - tabs.width
            tabs.contentX = Math.max(least, Math.min(most, tabs.contentX - by))
        }
    }

    contentItem: ListView {
        id: tabs
        objectName: "documentTabs"
        Accessible.role: Accessible.PageTabList
        // A tab is as wide as its name needs, between these.
        readonly property real tabMinimum: Kirigami.Units.gridUnit * 8
        readonly property real tabMaximum: Kirigami.Units.gridUnit * 14
        // Each tab's share of the strip once they no longer all fit.
        readonly property real tabShare: Math.max(tabs.tabMinimum, (tabs.width - (tabs.count - 1) * tabs.spacing) / Math.max(1, tabs.count))

        implicitHeight: tabs.contentItem.childrenRect.height
        spacing: Kirigami.Units.smallSpacing
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        // Dragged, a tab goes along; the wheel scrolls.
        interactive: false
        clip: true
        // Every tab is there to be measured, out of sight as well.
        cacheBuffer: Kirigami.Units.gridUnit * 1000
        // The tab on show is kept in sight.
        highlightMoveDuration: 0
        highlightRangeMode: ListView.ApplyRange
        preferredHighlightBegin: Kirigami.Units.gridUnit * 2
        preferredHighlightEnd: width - Kirigami.Units.gridUnit * 2

        // The tab whose place the pointer, at `x` on the bar, has reached while
        // `tab` is dragged: a neighbour once `tab`, put in its place, would still
        // be under the pointer, so tabs of different widths do not swap back and
        // forth; -1 for none. Places are read from the tabs' widths, not from
        // where they are drawn, as those sliding aside are still on their way.
        function placeAt(tab, x) {
            const at = strip.pages.indexOf(tab.page)
            let left = tabs.originX - tabs.contentX
            for (let i = 0; i < tabs.count; ++i) {
                const other = tabs.itemAtIndex(i)
                if (!other) return -1
                const right = left + other.width
                // Over the neighbour, and far enough over it that `tab` in its place is still under the pointer.
                if (i !== at && x >= left && x < right) {
                    if (i > at && x >= right - tab.width) return i
                    if (i < at && x <= left + tab.width) return i
                }
                left = right + tabs.spacing
            }
            return -1
        }

        // The tabs, one row each, kept in step with `pages` a row at a time:
        // made again all at once, the ones that stay would blink.
        ListModel { id: rows }
        // The tab being dragged along the bar, if any.
        property Item dragged: null
        function syncRows() {
            for (let i = rows.count - 1; i >= 0; --i)
                if (!strip.pages.includes(rows.get(i).page)) rows.remove(i)
            strip.pages.forEach((page, i) => {
                const at = Array.from({ length: rows.count }, (_, r) => rows.get(r).page).indexOf(page)
                if (at < 0) rows.insert(i, { page: page })
                else if (at !== i) rows.move(at, i, 1)
            })
            tabs.currentIndex = Qt.binding(() => strip.pages.indexOf(strip.current))
        }
        Component.onCompleted: tabs.syncRows()

        model: rows
        delegate: ToolButton {
            id: tab
            required property var page
            required property int index
            readonly property bool dirty: tab.page.document.modified
            readonly property string title: tab.page.document.name
            readonly property bool chosen: tab.page === strip.current
            // The close button on a tab hovered or on show, the unsaved dot otherwise.
            readonly property bool closable: tab.hovered || closeButton.hovered || (tab.chosen && !tab.dirty)

            objectName: "documentTab"
            // Not its text, which Breeze would draw as well.
            Accessible.name: i18nc("document tab: name, unsaved marker", "%1%2", tab.title, tab.dirty ? "*" : "")
            Accessible.role: Accessible.PageTab
            focusPolicy: Qt.NoFocus
            // Breeze draws only a checkable one as checked.
            checkable: tab.chosen
            checked: tab.chosen
            // Dragged off, a button is never told that it was let go.
            property bool carried: false
            onPressed: tab.carried = false
            down: pressed && !tab.carried
            onClicked: {
                tab.checked = Qt.binding(() => tab.chosen)
                strip.activated(tab.page)
            }
            width: Math.min(Math.max(tabs.tabMinimum, tab.wanted), tabs.tabMaximum, tabs.tabShare)
            readonly property real wanted: icon.width + name.implicitWidth + closeButton.implicitWidth + 2 * words.spacing + leftPadding + rightPadding

            contentItem: RowLayout {
                id: words
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    id: icon
                    source: Office.FileFormats.iconName(tab.page.kind)
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                Label {
                    id: name
                    Layout.fillWidth: true
                    text: tab.title
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    opacity: tab.chosen ? 1 : 0.7
                }
                Item {
                    // A name cut short has this room as well, while there is nothing in it.
                    visible: tab.closable || tab.dirty || tab.width >= tab.wanted
                    Layout.preferredWidth: closeButton.implicitWidth
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    Kirigami.Icon {
                        objectName: "documentTabUnsaved"
                        anchors.centerIn: parent
                        visible: tab.dirty && !tab.closable
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        source: "modified-symbolic"
                    }
                    ToolButton {
                        id: closeButton
                        objectName: "documentTabClose"
                        anchors.centerIn: parent
                        opacity: tab.closable ? 1 : 0
                        focusPolicy: Qt.NoFocus
                        display: AbstractButton.IconOnly
                        icon.name: "window-close-symbolic"
                        icon.width: Kirigami.Units.iconSizes.small
                        icon.height: Kirigami.Units.iconSizes.small
                        padding: Kirigami.Units.smallSpacing / 2
                        text: i18nc("@action:button", "Close %1", tab.title)
                        onClicked: strip.closeRequested(tab.page)
                        // Ctrl+W closes the tab on show.
                        ToolTip.text: tab.chosen ? Office.Keymap.tip(text, "document.close") : text
                        ToolTip.visible: hovered
                        ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }

            ToolTip.text: {
                const notes = [Office.Places.pathOf(tab.page.document.file) || tab.title]
                if (tab.dirty) notes.push(i18nc("@info:tooltip", "Unsaved changes"))
                return notes.join("\n")
            }
            ToolTip.visible: hovered && !closeButton.hovered && !drag.active
            ToolTip.delay: Kirigami.Units.toolTipDelay

            // Dragged along the bar, it follows the pointer, over the others, and
            // takes the place it reaches; let go, it settles into that place.
            z: drag.active ? 1 : 0
            transform: [Translate { x: tab.slide }, Translate {
                x: drag.shift
                Behavior on x {
                    enabled: !drag.active
                    NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
                }
            }]
            // Moved aside by the dragged tab: drawn where it was, sliding to its new place.
            property real slide: 0
            property real placedX: 0
            onXChanged: {
                if (tabs.dragged && tabs.dragged !== tab) {
                    tab.slide += tab.placedX - tab.x
                    slideIn.restart()
                }
                tab.placedX = tab.x
            }
            NumberAnimation { id: slideIn; target: tab; property: "slide"; to: 0; duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
            DragHandler {
                id: drag
                // Where on the tab it was taken, and the pointer on the tabs.
                property real grabX: 0
                property real pointerX: 0
                // From the tab's place to where the pointer holds it, kept on the strip.
                readonly property real shift: {
                    if (!drag.active) return 0
                    const place = tab.x - tabs.contentX
                    const left = Math.max(0, Math.min(tabs.width - tab.width, drag.pointerX - drag.grabX))
                    return left - place
                }
                target: null
                // The strip's own sideways scroll, once the tabs overflow, does not take the drag away.
                grabPermissions: PointerHandler.CanTakeOverFromAnything
                yAxis.enabled: false
                onActiveChanged: {
                    tabs.dragged = active ? tab : null
                    if (!active) return
                    tab.carried = true
                    drag.grabX = centroid.pressPosition.x
                    drag.pointerX = tabs.mapFromItem(null, centroid.scenePosition.x, 0).x
                }
                onCentroidChanged: {
                    if (!active) return
                    drag.pointerX = tabs.mapFromItem(null, centroid.scenePosition.x, 0).x
                    const to = tabs.placeAt(tab, drag.pointerX)
                    if (to >= 0) strip.moveRequested(tab.page, to)
                }
            }

            // A middle click closes it, as in a browser.
            TapHandler {
                acceptedButtons: Qt.MiddleButton
                onTapped: strip.closeRequested(tab.page)
            }
        }
    }
}
