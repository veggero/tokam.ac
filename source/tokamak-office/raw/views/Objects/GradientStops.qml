// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The colours a gradient goes through, on a bar with a handle under each: a click on the bar adds one,
// dragging moves it, dragging it down off the bar or Delete takes it away. The one picked is under it.
ColumnLayout {
    id: root

    // [[at, "#rrggbb"]…] in their order.
    property var stops: []
    property int selected: 0
    readonly property var current: root.stops[root.selected] ?? root.stops[0] ?? [0, "#000000"]
    signal edited(var stops)
    signal dragged(bool active)
    spacing: Office.SettingStyle.rowGap
    onStopsChanged: if (root.selected >= root.stops.length) root.selected = 0

    function change(index, values) {
        const next = root.stops.slice()
        next[index] = [values.at ?? next[index][0], values.color ?? next[index][1]]
        root.edited(next)
    }
    // Between the ones beside it.
    function move(index, at) {
        const low = index > 0 ? root.stops[index - 1][0] : 0, high = index < root.stops.length - 1 ? root.stops[index + 1][0] : 1
        root.change(index, { at: Math.max(low, Math.min(high, at)) })
    }
    function add(at) {
        const next = root.stops.findIndex(stop => stop[0] > at), index = next < 0 ? root.stops.length : next
        root.edited([...root.stops.slice(0, index), [at, String(bar.colorAt(at))], ...root.stops.slice(index)])
        root.selected = index
    }
    function remove(index) {
        if (root.stops.length < 3) return
        track.forceActiveFocus()
        root.selected = Math.max(0, index - 1)
        root.edited(root.stops.filter((stop, i) => i !== index))
    }

    Item {
        id: track
        Layout.fillWidth: true
        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.65)

        Office.GradientPicture {
            id: bar
            y: Math.round(Kirigami.Units.gridUnit * 0.2)
            width: parent.width
            height: Math.round(Kirigami.Units.gridUnit * 0.8)
            gradient: ({ style: "linear", angle: 90, border: 0, x: 0.5, y: 0.5, stops: root.stops })
            TapHandler { onTapped: (point) => root.add(Math.max(0, Math.min(1, point.position.x / bar.width))) }
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            ToolTip.text: i18nc("@info:tooltip", "Click to add a color")
            ToolTip.visible: hover.hovered
            ToolTip.delay: Kirigami.Units.toolTipDelay
        }
        Repeater {
            model: root.stops.length
            AbstractButton {
                id: stop
                required property int index
                readonly property var here: root.stops[stop.index] ?? [0, "#000000"]
                property bool leaving: false
                x: Math.round(stop.here[0] * (track.width - width))
                y: bar.y + bar.height - Math.round(height * 0.2) + (stop.leaving ? Kirigami.Units.gridUnit * 0.6 : 0)
                z: root.selected === stop.index ? 1 : 0
                width: Math.round(Kirigami.Units.gridUnit * 0.7)
                height: width
                hoverEnabled: true
                activeFocusOnTab: true
                opacity: stop.leaving ? 0.35 : 1
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                Behavior on y { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                Accessible.name: ToolTip.text
                onPressed: {
                    root.selected = stop.index
                    stop.forceActiveFocus()
                }
                Keys.onDeletePressed: root.remove(stop.index)
                Keys.onLeftPressed: (event) => root.move(stop.index, stop.here[0] - (event.modifiers & Qt.ShiftModifier ? 0.1 : 0.01))
                Keys.onRightPressed: (event) => root.move(stop.index, stop.here[0] + (event.modifiers & Qt.ShiftModifier ? 0.1 : 0.01))
                DragHandler {
                    id: drag
                    target: null
                    dragThreshold: 2
                    onActiveChanged: {
                        if (active) return root.dragged(true)
                        const leaving = stop.leaving, index = stop.index, stops = root
                        stop.leaving = false
                        if (leaving) stops.remove(index)
                        stops.dragged(false)
                    }
                    onCentroidChanged: {
                        if (!active) return
                        const p = stop.mapToItem(track, centroid.position.x, centroid.position.y)
                        stop.leaving = root.stops.length > 2 && p.y > track.height + Kirigami.Units.gridUnit * 1.2
                        if (!stop.leaving) root.move(stop.index, p.x / track.width)
                    }
                }
                background: Rectangle {
                    radius: 3
                    color: stop.here[1]
                    border.width: 2
                    border.color: root.selected === stop.index || stop.visualFocus ? Kirigami.Theme.highlightColor : "white"
                    Rectangle {
                        z: -1
                        anchors.fill: parent
                        anchors.topMargin: 1
                        anchors.bottomMargin: -1
                        radius: parent.radius
                        color: Qt.rgba(0, 0, 0, 0.3)
                    }
                }
                ToolTip.text: root.stops.length > 2 ? i18nc("@info:tooltip", "Color %1. Drag it down or press Delete to remove it.", stop.index + 1) : i18nc("@info:tooltip one color of a gradient", "Color %1", stop.index + 1)
                ToolTip.visible: stop.hovered && !drag.active
                ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }
    Office.SettingRow {
        label: i18nc("@label one color of a gradient", "Color %1", root.selected + 1)
        Office.ColorBox {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            color: parseInt(String(root.current[1]).slice(-6), 16)
            onPicked: (color) => root.change(root.selected, { color: "#" + color.toString(16).padStart(6, "0") })
        }
        Office.DraggableValueBox {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            from: 0
            to: 100
            format: ({ unit: "%", decimals: 0 })
            value: root.current[0] * 100
            ToolTip.text: i18nc("@info:tooltip", "Where on the gradient")
            onDraggingChanged: root.dragged(dragging)
            onValueEdited: (value) => root.move(root.selected, value / 100)
        }
    }
}
