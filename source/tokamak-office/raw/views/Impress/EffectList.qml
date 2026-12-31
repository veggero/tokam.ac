// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The effects of the slide one under the other, those a click on an object starts after the others under
// its name. Rows are picked like any list's, and dragged to another place, the picked ones together.
FocusScope {
    id: root

    required property var animations
    signal menuRequested()
    implicitHeight: column.implicitHeight

    // { effect } or { object }: the row of an effect, or the name over the ones an object starts.
    readonly property var lines: {
        const lines = []
        let sequence = 0
        for (const effect of root.animations.effects) {
            if (effect.sequence !== sequence) lines.push({ object: effect.object, sequence: effect.sequence })
            sequence = effect.sequence
            lines.push({ effect: effect, sequence: sequence })
        }
        return lines
    }
    function lineOf(id) { return root.lines.findIndex(line => line.effect?.id === id) }
    function has(id) { return root.animations.picked.includes(id) }

    // Where the keyboard is, and where a range picked with Shift begins.
    property int current: -1
    property int anchor: -1
    Connections {
        target: root.animations
        function onPickedChanged() {
            const picked = root.animations.picked
            if (picked.length && !picked.includes(root.current)) {
                root.anchor = picked[0]
                Qt.callLater(root.goTo, picked[0])
            }
        }
    }
    function reveal() {
        const row = rows.itemAt(root.lineOf(root.current))
        if (!row || order.dragIndex >= 0) return
        const top = row.y
        if (top < flick.contentY) flick.contentY = Math.max(0, top)
        else if (top + row.height > flick.contentY + flick.height) flick.contentY = Math.min(flick.contentHeight - flick.height, top + row.height - flick.height)
    }
    function pick(id, modifiers) {
        const picked = root.animations.picked
        if (modifiers & Qt.ShiftModifier && root.anchor >= 0) {
            const from = Math.min(root.anchor, id), to = Math.max(root.anchor, id)
            root.animations.pick(root.animations.effects.map(effect => effect.id).filter(one => one >= from && one <= to))
        } else {
            root.anchor = id
            root.animations.pick(modifiers & Qt.ControlModifier ? picked.includes(id) ? picked.filter(one => one !== id) : [...picked, id].sort((a, b) => a - b) : [id])
        }
        root.goTo(id)
    }
    // The row that has the keyboard wears the style's mark once it is a key that brought it there.
    function goTo(id) {
        root.current = id
        if (root.activeFocus) rows.itemAt(root.lineOf(id))?.face.forceActiveFocus(Office.ModifierWatcher.keyboardNavigating ? Qt.TabFocusReason : Qt.MouseFocusReason)
        root.reveal()
    }

    activeFocusOnTab: root.animations.effects.length > 0
    Accessible.role: Accessible.List
    Accessible.name: i18n("Effects of this slide")
    onActiveFocusChanged: if (activeFocus && root.lineOf(root.current) < 0 && root.animations.effects.length) root.goTo(0)
    Keys.onPressed: (event) => {
        event.accepted = true
        const last = root.animations.effects.length - 1, by = ({ [Qt.Key_Up]: -1, [Qt.Key_Down]: 1 })[event.key]
        if (by && event.modifiers & Qt.AltModifier) root.animations.shift(by)
        else if (by) root.pick(Math.max(0, Math.min(last, root.current + by)), event.modifiers & Qt.ShiftModifier)
        else if (event.key === Qt.Key_Home) root.pick(0, event.modifiers & Qt.ShiftModifier)
        else if (event.key === Qt.Key_End) root.pick(last, event.modifiers & Qt.ShiftModifier)
        else if (event.key === Qt.Key_Space) root.pick(root.current, event.modifiers & Qt.ControlModifier)
        else if (event.key === Qt.Key_A && event.modifiers === Qt.ControlModifier) root.animations.pick(root.animations.effects.map(effect => effect.id))
        else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) root.animations.remove()
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.animations.play(root.animations.pickedEffects)
        else if (event.key === Qt.Key_Menu) root.menuRequested()
        else if (event.key === Qt.Key_Escape && order.dragIndex >= 0) order.cancel()
        else event.accepted = false
    }
    Keys.onShortcutOverride: (event) => event.accepted = [Qt.Key_Delete, Qt.Key_Backspace, Qt.Key_Home, Qt.Key_End].includes(event.key) || (event.key === Qt.Key_A && event.modifiers === Qt.ControlModifier)

    Office.RowReorder {
        id: order
        rows: rows
        onMoved: (from, to) => {
            const line = root.lines[from], sequence = line.sequence
            // Before the first one after its new place that is not going along.
            const next = root.lines.slice(to > from ? to + 1 : to).find(one => one.sequence !== sequence || !root.has(one.effect?.id))
            root.animations.move(next?.sequence === sequence ? next.effect.id : -1, sequence)
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        // The pointer drags rows, not the list.
        interactive: false
        ScrollBar.vertical: ScrollBar {}
        Kirigami.WheelHandler { target: flick }
        TapHandler { onTapped: root.forceActiveFocus() }

        Column {
            id: column
            width: flick.width
            Repeater {
                id: rows
                // The rows stay as the effects change, or one being dragged would go.
                model: root.lines.length
                Item {
                    id: row
                    required property int index
                    property alias face: face
                    readonly property var line: root.lines[row.index] ?? ({})
                    readonly property var effect: row.line.effect ?? null
                    readonly property bool chosen: !!row.effect && root.has(row.effect.id)
                    readonly property bool lifted: order.dragIndex === row.index
                    width: column.width
                    height: (row.effect ? face : heading).implicitHeight
                    z: row.lifted ? 2 : 0
                    transform: Office.RowShift { reorder: order; index: row.index }
                    // Those that go along with the one in the hand.
                    opacity: order.dragIndex >= 0 && !row.lifted && row.chosen ? 0.4 : 1

                    Kirigami.ListSectionHeader {
                        id: heading
                        visible: !row.effect
                        width: parent.width
                        text: row.line.object ? i18nc("over the effects a click on an object starts", "On a click of “%1”", root.animations.objectName(row.line.object)) : ""
                    }
                    Office.EffectRow {
                        id: face
                        width: parent.width
                        visible: !!row.effect
                        effect: row.effect ?? root.animations.effects[0] ?? null
                        animations: root.animations
                        times: root.animations.times.effects[row.effect?.id ?? 0] ?? ({ from: 0, to: 0 })
                        longest: root.animations.times.longest
                        starts: row.effect?.trigger === "click" || (row.effect?.id === 0)
                        highlighted: row.chosen
                        focusPolicy: Qt.NoFocus
                        Keys.onSpacePressed: (event) => root.pick(root.current, event.modifiers & Qt.ControlModifier)
                        lifted: row.lifted
                        carried: row.lifted ? root.animations.picked.length : 1
                        MouseArea {
                            id: pointer
                            z: 1
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            preventStealing: true
                            cursorShape: drags ? Qt.ClosedHandCursor : Qt.ArrowCursor
                            // In the window's coordinates: the row moves under the pointer.
                            property real pressY
                            property real pressScroll
                            property bool drags: false
                            function follow(y) { order.drag(row.index, y - pressY + flick.contentY - pressScroll) }
                            property real at
                            onPressed: (mouse) => {
                                root.forceActiveFocus(Qt.MouseFocusReason)
                                at = pressY = mapToItem(null, mouse.x, mouse.y).y
                                pressScroll = flick.contentY
                                if (mouse.button === Qt.RightButton) {
                                    if (!row.chosen) root.pick(row.effect.id, 0)
                                    root.menuRequested()
                                }
                            }
                            onPositionChanged: (mouse) => {
                                if (!(pressedButtons & Qt.LeftButton)) return
                                at = mapToItem(null, mouse.x, mouse.y).y
                                if (!drags) {
                                    if (Math.abs(at - pressY) < Qt.styleHints.startDragDistance) return
                                    if (!row.chosen) root.pick(row.effect.id, 0)
                                    const first = root.lines.findIndex(line => line.effect && line.sequence === row.line.sequence)
                                    drags = true
                                    order.begin(row.index, first, first + root.lines.filter(line => line.effect && line.sequence === row.line.sequence).length - 1)
                                }
                                follow(at)
                            }
                            onReleased: { if (drags) order.end(); drags = false }
                            onCanceled: { if (drags) order.cancel(); drags = false }
                            onClicked: (mouse) => { if (mouse.button === Qt.LeftButton && Math.abs(at - pressY) < Qt.styleHints.startDragDistance) root.pick(row.effect.id, mouse.modifiers) }
                            onDoubleClicked: root.animations.play([row.effect])
                            // Near an edge the list goes on.
                            FrameAnimation {
                                running: pointer.drags
                                onTriggered: {
                                    const y = flick.mapFromItem(null, 0, pointer.at).y, near = Kirigami.Units.gridUnit
                                    const by = y < near ? y - near : y > flick.height - near ? y - flick.height + near : 0
                                    const to = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + by * frameTime * 12))
                                    if (!by || to === flick.contentY) return
                                    flick.contentY = to
                                    pointer.follow(pointer.at)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
