// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A list of a dialog: one column or several with their headers, flat or a tree, with ticks and pictures.
Office.DialogWell {
    id: root

    required property Office.DialogControl control
    headerHeight: root.headed ? header.height + 1 : 0
    readonly property Office.DialogRows rows: root.control.rows
    readonly property var headers: root.control.values.headers ?? []
    readonly property bool headed: root.headers.some(h => h.text)
    readonly property bool radio: root.control.values.checkboxtype === "radio"
    // The fields of a pivot table go from one of its lists to another.
    readonly property bool draggable: root.control.name.startsWith("listbox-")
    readonly property real step: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
    readonly property real gap: Kirigami.Units.largeSpacing
    readonly property int longest: Math.min(root.rows.count, 60)
    property string sought

    // How wide each column has to be; the last has the rest.
    readonly property var widths: {
        const out = []
        for (let i = 0; i < Math.max(root.rows.columns, root.headed ? root.headers.length : 0); ++i)
            out.push(Math.min(Math.ceil(Math.max(fine.advanceWidth(root.rows.widest[i] ?? ""), root.headed ? bold.advanceWidth(root.headers[i]?.text ?? "") + root.step : 0)) + root.gap + (root.rows.pictured[i] ? root.step : 0), Kirigami.Units.gridUnit * 20))
        return out
    }
    readonly property real wanted: root.widths.reduce((a, b) => a + b, 0) + (root.rows.nested ? root.step * 2 : 0) + (root.rows.ticked ? root.step : 0) + sample.leftPadding + sample.rightPadding
    function widthOf(column, room) {
        if (column < root.widths.length - 1) return root.widths[column]
        return Math.max(root.widths[column] ?? 0, room - root.widths.slice(0, column).reduce((a, b) => a + b, 0))
    }

    implicitWidth: Math.max(Kirigami.Units.gridUnit * 9, Math.min(Math.ceil(root.wanted) + leftPadding + rightPadding + ScrollBar.vertical.implicitWidth, Kirigami.Units.gridUnit * 34))
    implicitHeight: Math.max(5, Math.min(root.longest, 9)) * sample.implicitHeight + Kirigami.Units.largeSpacing + topPadding + bottomPadding
    ListView {
        id: list
        clip: true
        activeFocusOnTab: true
        model: root.rows
        currentIndex: root.rows.current
        highlightFollowsCurrentItem: false
        keyNavigationEnabled: false
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalAndVerticalFlick
        contentWidth: Math.max(width, root.wanted)
        Accessible.role: root.rows.nested ? Accessible.Tree : Accessible.List
        Accessible.name: root.control.label
        Accessible.description: root.control.tip
        onActiveFocusChanged: if (activeFocus) root.control.focused()
        // What LibreOffice has chosen is in sight when the list first is.
        property bool placed: false
        onCountChanged: if (!placed && count > 0 && height > 0) { placed = true; Qt.callLater(() => positionViewAtIndex(Math.max(0, root.rows.current), ListView.Contain)) }
        onHeightChanged: if (root.rows.current >= 0 && !activeFocus) Qt.callLater(() => positionViewAtIndex(root.rows.current, ListView.Contain))

        Keys.onPressed: (event) => {
            // The next page of the dialog.
            if (event.modifiers & Qt.ControlModifier && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) return
            const at = root.rows.current, page = Math.max(1, Math.floor(height / sample.implicitHeight) - 1)
            const step = { [Qt.Key_Down]: 1, [Qt.Key_Up]: -1, [Qt.Key_PageDown]: page, [Qt.Key_PageUp]: -page }[event.key]
            const row = list.itemAtIndex(at)
            if (step) root.choose(Math.max(0, Math.min(count - 1, at + step)))
            else if (event.key === Qt.Key_Home) root.choose(0)
            else if (event.key === Qt.Key_End) root.choose(count - 1)
            else if (event.key === Qt.Key_Right && row?.expandable) row.expanded ? root.choose(at + 1) : root.control.expand(at, true)
            else if (event.key === Qt.Key_Left && row?.expandable && row.expanded) root.control.expand(at, false)
            else if (event.key === Qt.Key_Left && root.rows.above(at) >= 0) root.choose(root.rows.above(at))
            else if (event.key === Qt.Key_Space && row && row.checkState >= 0) row.tick()
            else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && at >= 0 && row?.expandable) root.control.expand(at, !row.expanded)
            else if (event.key === Qt.Key_Menu) root.control.contextMenu(at)
            else if (/[^\s\x00-\x1f\x7f]/.test(event.text) && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                root.sought = forget.running && root.sought !== event.text ? root.sought + event.text : event.text
                forget.restart()
                root.choose(root.rows.find(root.sought, at + (root.sought.length === 1 ? 1 : 0)))
            } else return
            event.accepted = true
        }
        Timer { id: forget; interval: 900 }

        delegate: ItemDelegate {
            id: row
            required property int index
            required text
            required property var columns
            required property int depth
            required property bool expandable
            required property bool expanded
            required property bool selected
            required property int checkState
            required property bool separator
            required property bool usable
            required property string tip
            required property string picture
            function tick() { root.control.tick(row.index, -1, row.checkState !== 1) }

            width: list.contentWidth
            height: separator ? Kirigami.Units.largeSpacing : implicitHeight
            enabled: usable && !separator
            focusPolicy: Qt.NoFocus
            highlighted: selected
            Accessible.name: columns.map(c => c.text).filter(t => t).join(", ") || text
            Accessible.role: root.rows.nested ? Accessible.TreeItem : Accessible.ListItem
            Accessible.checkable: checkState >= 0
            Accessible.checked: checkState === 1
            onClicked: {
                list.forceActiveFocus(Qt.MouseFocusReason)
                root.control.choose(index)
                if (root.control.values.singleclickactivate === true) root.control.activate(index)
            }
            onDoubleClicked: expandable ? root.control.expand(index, !expanded) : root.control.activate(index)
            ToolTip.text: tip
            ToolTip.visible: hovered && tip !== ""
            ToolTip.delay: Kirigami.Units.toolTipDelay
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: { root.control.choose(row.index); root.control.contextMenu(row.index) }
            }

            contentItem: Item {
                implicitHeight: Math.max(fine.height, drawn.implicitHeight)
                readonly property color ink: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                Kirigami.Separator { visible: row.separator; width: parent.width; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    anchors.fill: parent
                    Item {
                        visible: root.rows.nested
                        width: (row.depth + 1) * root.step - Kirigami.Units.smallSpacing
                        height: parent.height
                        Kirigami.Icon {
                            visible: row.expandable
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: Kirigami.Units.smallSpacing }
                            width: Kirigami.Units.iconSizes.small
                            height: width
                            source: "arrow-down"
                            selected: row.highlighted
                            rotation: row.expanded ? 0 : -90
                            TapHandler { gesturePolicy: TapHandler.WithinBounds; onTapped: root.control.expand(row.index, !row.expanded) }
                        }
                    }
                    Loader {
                        active: row.checkState >= 0
                        width: active ? root.step : 0
                        anchors.verticalCenter: parent.verticalCenter
                        sourceComponent: root.radio ? circle : box
                        Component { id: box; CheckBox { id: checkBox; focusPolicy: Qt.NoFocus; Office.TickFollows { button: checkBox; on: row.checkState === 1; onAsked: row.tick() } } }
                        Component { id: circle; RadioButton { id: radioBox; focusPolicy: Qt.NoFocus; autoExclusive: false; Office.TickFollows { button: radioBox; on: row.checkState === 1; onAsked: row.tick() } } }
                    }
                    Image { id: drawn; visible: row.picture !== ""; source: row.picture; anchors.verticalCenter: parent.verticalCenter }
                    Repeater {
                        model: row.separator ? [] : row.columns.length > 0 ? row.columns : [{ text: row.text }]
                        Item {
                            id: cell
                            required property var modelData
                            required property int index
                            readonly property string icon: Office.DialogGlyphs.entry(row.expanded && modelData.openIcon || modelData.icon || "")
                            width: root.widthOf(index, row.availableWidth - x)
                            height: parent.height
                            Kirigami.Icon {
                                id: sign
                                visible: cell.icon !== ""
                                source: cell.icon
                                selected: row.highlighted
                                anchors.verticalCenter: parent.verticalCenter
                                width: visible ? Kirigami.Units.iconSizes.small : 0
                                height: width
                            }
                            Image { id: shown; visible: !!cell.modelData.image; source: cell.modelData.image ?? ""; anchors.verticalCenter: parent.verticalCenter }
                            Label {
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: Kirigami.Units.smallSpacing; leftMargin: (sign.visible ? root.step : shown.visible ? shown.width + Kirigami.Units.smallSpacing : 0) }
                                text: cell.modelData.text ?? ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: row.contentItem.ink
                            }
                        }
                    }
                }
            }

            DragHandler {
                enabled: root.draggable
                target: null
                onActiveChanged: {
                    if (!active) { carried.Drag.drop(); carried.Drag.active = false; return }
                    root.control.choose(row.index)
                    root.control.send("dragstart", root.rows.rowAt(row.index))
                    carried.text = row.text
                    carried.Drag.active = true
                }
                onCentroidChanged: if (active) {
                    const at = row.mapToItem(carried.parent, centroid.position)
                    carried.x = at.x - carried.width / 2
                    carried.y = at.y - carried.height / 2
                }
            }
        }
    }

    FontMetrics { id: fine; font: Kirigami.Theme.defaultFont }
    FontMetrics { id: bold; font.family: Kirigami.Theme.defaultFont.family; font.pointSize: Kirigami.Theme.defaultFont.pointSize; font.weight: Font.DemiBold }
    // How tall a row is, and how far in what is on it.
    ItemDelegate { id: sample; visible: false; parent: root; contentItem: Label { text: "X" } }

    function choose(index) {
        if (index < 0 || index >= root.rows.count) return
        root.control.choose(index)
        list.positionViewAtIndex(index, ListView.Contain)
    }

    Item {
        id: header
        parent: root
        visible: root.headed
        clip: true
        x: 1
        y: 1
        width: root.width - 2
        height: visible ? sample.implicitHeight : 0
        Row {
            x: sample.leftPadding - list.contentX + (root.rows.ticked ? root.step : 0)
            height: parent.height
            Repeater {
                model: root.headed ? root.headers : []
                AbstractButton {
                    id: head
                    required property var modelData
                    required property int index
                    readonly property bool sorts: root.rows.sortColumn === index
                    width: root.widthOf(index, list.contentWidth - sample.leftPadding - sample.rightPadding)
                    height: header.height
                    text: modelData.text
                    focusPolicy: Qt.NoFocus
                    readonly property bool sortable: modelData.sortable === true
                    Accessible.role: Accessible.ColumnHeader
                    onClicked: if (head.sortable) root.rows.sort(index, head.sorts && root.rows.sortOrder === Qt.AscendingOrder ? Qt.DescendingOrder : Qt.AscendingOrder)
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Label { text: head.text; font.weight: head.sorts ? Font.DemiBold : Font.Medium; color: head.sorts || head.sortable && head.hovered ? Kirigami.Theme.textColor : Kirigami.Theme.disabledTextColor; elide: Text.ElideRight; Layout.fillWidth: !arrow.visible }
                        Kirigami.Icon { id: arrow; visible: head.sorts; source: root.rows.sortOrder === Qt.AscendingOrder ? "arrow-up" : "arrow-down"; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
                        Item { visible: arrow.visible; Layout.fillWidth: true }
                    }
                }
            }
        }
        Kirigami.Separator { anchors { left: parent.left; right: parent.right; top: parent.bottom } }
    }

    // A row on its way to another list, and where one lands.
    ItemDelegate {
        id: carried
        parent: root.Window.window?.contentItem ?? root
        z: 100
        visible: Drag.active
        highlighted: true
        Drag.keys: ["dialog-row"]
        Drag.source: root
        Drag.hotSpot: Qt.point(width / 2, height / 2)
    }
    DropArea {
        id: dropped
        parent: root
        anchors.fill: parent
        enabled: root.draggable
        keys: ["dialog-row"]
        onDropped: (drop) => {
            const at = list.indexAt(1, list.contentY + drop.y - list.y)
            root.control.send("dragend", at < 0 ? root.rows.count : root.rows.rowAt(at))
        }
    }
}
