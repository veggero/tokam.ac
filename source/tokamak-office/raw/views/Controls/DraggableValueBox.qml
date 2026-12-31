// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A numeric field: drag sideways to change it (Shift for fine), double-click, Return or type for
// exact entry. A bounded value is tinted as far as it goes; Escape during a drag puts it back.
FocusScope {
    id: root

    property real value: 0
    // Leave either NaN for an unbounded field, which drags by dragSensitivity per pixel.
    property real from: NaN
    property real to: NaN
    property real dragSensitivity: 0.02
    // { unit, scale, decimals, showSign } as Office.SettingRows.numberFormat hands out; scaled only for display.
    property var format: ({})
    // Shown instead of the value, dimmed, when several nodes disagree.
    property bool mixed: false
    // How the value reads and typed text is read back (NaN for none), where not by the format (an Audio Plugin's).
    property var textOf: null
    property var valueOf: null
    // Typed text valueOf could not read, said on the field until the value moves.
    property string problem: ""
    onValueChanged: root.problem = ""
    signal valueEdited(real newValue)

    readonly property bool bounded: !isNaN(from) && !isNaN(to)
    // Bounded: the range over the box (at least 200px); else a format step per pixel (an int a tenth).
    readonly property real dragScale: bounded ? (to - from) / Math.max(width, 200) : step > 0 ? step / (integer ? 10 : 1) : dragSensitivity
    // Typed in, it is not hovered again until the pointer moves: its tip would come up where
    // the pointer was left, over the row above, and take the click meant for that row.
    readonly property bool hovered: frame.hovered && !mouseArea.stillSinceTyping
    readonly property bool editing: typing.active
    onEditingChanged: if (editing) mouseArea.stillSinceTyping = true
    readonly property bool dragging: mouseArea.dragging
    readonly property real unitScale: root.format && root.format.scale ? root.format.scale : 1
    readonly property string unit: root.format && root.format.unit ? root.format.unit : ""
    // Held in an int: steps, drags and typing land on whole numbers.
    readonly property bool integer: !!(root.format && root.format.integer)
    // What an arrow press is worth without bounds, from the format; 0 for ten pixels of drag.
    readonly property real step: root.format && root.format.step > 0 ? root.format.step : 0
    readonly property string displayText: root.textOf ? root.textOf(root.value) : Office.SettingRows.formatNumber(root.value, root.format || {})
    // A range of frequencies spreads its decades evenly along the box.
    readonly property bool logarithmic: root.bounded && root.from > 0 && !!(root.format && root.format.logarithmic)
    readonly property real fraction: bounded ? Math.max(0, Math.min(1, root.fractionOf(root.value))) : 0
    function fractionOf(v) {
        return root.logarithmic ? Math.log(Math.max(root.from, v) / root.from) / Math.log(root.to / root.from) : (v - root.from) / (root.to - root.from)
    }
    function valueAt(f) { return root.logarithmic ? root.from * Math.pow(root.to / root.from, f) : root.from + f * (root.to - root.from) }
    // A range either side of zero fills from zero, so a neutral value reads as empty.
    readonly property real origin: bounded && root.from < 0 && root.to > 0 ? -root.from / (root.to - root.from) : 0

    // A whole turn: past one end comes round from the other.
    readonly property bool wraps: root.bounded && !!(root.format && root.format.wraps)

    // Within the bounds (one end alone holds too), round them for a turn, and whole for an int.
    function clamp(v) {
        let span = root.to - root.from
        v = root.wraps && (v < root.from || v > root.to) ? root.from + ((v - root.from) % span + span) % span
            : Math.max(isNaN(root.from) ? -Infinity : root.from, Math.min(isNaN(root.to) ? Infinity : root.to, v))
        return root.integer ? Math.max(-2147483648, Math.min(2147483647, Math.round(v))) : v
    }

    function beginTyping(initial) {
        root.problem = ""
        typing.initial = initial !== undefined ? initial : root.textOf ? root.displayText : String(+(root.value * root.unitScale).toFixed(6))
        typing.selects = initial === undefined
        typing.active = true
    }

    function stepBy(steps) {
        if (root.logarithmic) return root.valueEdited(root.clamp(root.valueAt(root.fraction + steps / 100)))
        let per = root.bounded ? (root.to - root.from) / 100 : root.step > 0 ? root.step : Office.DragScale.step(root.value, root.dragScale, 0) * 10
        root.valueEdited(root.clamp(root.value + steps * (root.integer ? Math.max(1, Math.round(per)) : per)))
    }

    implicitHeight: frame.implicitHeight
    implicitWidth: Kirigami.Units.gridUnit * 4
    activeFocusOnTab: true

    // What a key does to the focused field, or null; these win over the window's keys (Ctrl+A picking every clip).
    function keyAction(event) {
        if (root.editing) return null
        let shift = event.modifiers & Qt.ShiftModifier
        let plain = (event.modifiers & ~(Qt.ShiftModifier | Qt.KeypadModifier)) === 0
        if (event.key === Qt.Key_Escape) return mouseArea.dragging ? () => mouseArea.finish(true) : null
        if (event.matches(StandardKey.SelectAll)) return () => root.beginTyping()
        if (!plain) return null
        switch (event.key) {
        case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_F2: return () => root.beginTyping()
        case Qt.Key_Up: case Qt.Key_Right: return () => root.stepBy(shift ? 10 : 1)
        case Qt.Key_Down: case Qt.Key_Left: return () => root.stepBy(shift ? -10 : -1)
        case Qt.Key_PageUp: return () => root.stepBy(10)
        case Qt.Key_PageDown: return () => root.stepBy(-10)
        }
        let typed = event.text
        return /^[0-9.,\-+]$/.test(typed) ? () => root.beginTyping(typed) : null
    }

    Accessible.role: Accessible.SpinBox
    // What the field sets; a field that names itself only in a tooltip is called by it.
    Accessible.name: ToolTip.text
    Accessible.description: i18n("Drag or use the arrow keys, or type a number")
    Accessible.focusable: true
    Accessible.editable: true
    ToolTip.visible: root.hovered && !root.dragging && ToolTip.text !== ""
    ToolTip.delay: Kirigami.Units.toolTipDelay

    // The style's own, for its field and its arrows: what it counts is the steps, back at none after each.
    SpinBox {
        id: frame
        anchors.fill: parent
        focus: true
        from: -1
        to: 1
        editable: false
        wheelEnabled: false
        textFromValue: () => ""
        onValueModified: {
            const steps = frame.value
            frame.value = 0
            if (steps !== 0) root.stepBy(steps)
        }
        Accessible.ignored: true
        Keys.onShortcutOverride: (event) => event.accepted = root.keyAction(event) !== null
        Keys.onPressed: (event) => Office.Keymap.run(event, root.keyAction(event))

        // How much of its range it is.
        Rectangle {
            visible: root.bounded && !root.mixed && !root.editing
            readonly property real room: frame.width - 2
            x: 1 + room * Math.min(root.origin, root.fraction)
            y: 1
            height: parent.height - 2
            width: Math.max(0, room * Math.abs(root.fraction - root.origin))
            radius: Math.max(0, Kirigami.Units.cornerRadius - 1)
            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
        }

        // Clear of the arrows, which keep the pointer for themselves.
        Item {
            id: words
            readonly property Item arrows: frame.up.indicator
            readonly property real taken: frame.mirrored ? words.arrows.x + words.arrows.width : frame.width - words.arrows.x
            anchors.fill: parent
            anchors.leftMargin: frame.mirrored ? words.taken : 0
            anchors.rightMargin: frame.mirrored ? 0 : words.taken

            Row {
                id: face
                x: frame.mirrored ? parent.width - width - frame.rightPadding : frame.leftPadding
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.editing
                // A sign of its own ("35°", "80%") hugs the number; a word keeps its distance.
                spacing: ["°", "%", "×"].includes(root.unit) ? 0 : Kirigami.Units.smallSpacing
                // A value too long for the box with its unit drops the unit; too long alone, it is cut short.
                readonly property real room: words.width - Kirigami.Units.smallSpacing * 1.5
                Label {
                    id: valueLabel
                    width: Math.min(implicitWidth, face.room - (unitLabel.visible ? unitLabel.width + face.spacing : 0))
                    elide: Text.ElideRight
                    text: root.mixed ? i18nc("@info several values that differ", "Mixed") : root.displayText
                    color: root.mixed ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.textColor
                }
                MutedLabel {
                    id: unitLabel
                    visible: root.unit !== "" && !root.mixed && valueLabel.implicitWidth + face.spacing + implicitWidth <= face.room
                    text: root.unit
                }
            }

            // Made only while typing: one in every box was a good part of what a long chain cost to show.
            Loader {
                id: typing
                anchors.fill: parent
                active: false
                property string initial
                property bool selects: false
                sourceComponent: TextField {
                    leftPadding: frame.leftPadding
                    rightPadding: 0
                    verticalAlignment: TextInput.AlignVCenter
                    topPadding: 0
                    bottomPadding: 0
                    validator: root.valueOf ? null : numberOnly
                    RegularExpressionValidator { id: numberOnly; regularExpression: /^[-+]?[0-9]*[.,]?[0-9]*([eE][-+]?[0-9]*)?$/ }
                    background: null
                    text: typing.initial
                    Component.onCompleted: {
                        forceActiveFocus()
                        if (typing.selects) selectAll()
                    }
                    // Unchanged or not a number writes nothing; Return keeps the keys on the box.
                    function commit() {
                        if (!typing.active) return
                        const typed = text.trim()
                        let v = root.valueOf ? root.valueOf(text) * root.unitScale : parseFloat(text.replace(",", "."))
                        let untouched = typing.selects && text === typing.initial
                        let kept = activeFocus
                        typing.active = false
                        if (isFinite(v) && !untouched) root.valueEdited(root.clamp(v / root.unitScale))
                        else if (root.valueOf && !untouched && typed !== "")
                            root.problem = i18nc("@info:tooltip %1 text typed into a setting", "“%1” is not a value this setting can read.", typed)
                        if (kept) root.forceActiveFocus()
                    }
                    onEditingFinished: commit()
                    onActiveFocusChanged: if (!activeFocus) commit()
                    Keys.onEscapePressed: { typing.active = false; root.forceActiveFocus() }
                    Keys.onShortcutOverride: (event) => event.accepted = event.key === Qt.Key_Escape
                }
            }

            // Moves are measured from the press or the last Shift change, so the bounds clamp what is written, not the drag.
            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                visible: !root.editing
                preventStealing: true
                property real startX
                property real startVal
                // Where the drag's current rate took over, and whether that rate is fine.
                property real anchorX
                property real anchorVal
                property bool fine: false
                property bool dragging: false
                // Escaped: the rest of this press is ignored.
                property bool ignoring: false
                property bool stillSinceTyping: false
                // Where the pointer was last seen over it.
                property point pointerAt: Qt.point(-1, -1)
                function seen(x, y) {
                    if (x !== pointerAt.x || y !== pointerAt.y) stillSinceTyping = false
                    pointerAt = Qt.point(x, y)
                }

                function finish(cancelled) {
                    if (!dragging) return
                    ignoring = cancelled
                    if (cancelled) root.valueEdited(startVal)
                    dragging = false
                }

                onPressed: (mouse) => {
                    ignoring = false
                    startX = anchorX = mouse.x
                    startVal = anchorVal = root.value
                    fine = (mouse.modifiers & Qt.ShiftModifier) !== 0
                    root.forceActiveFocus()
                }
                onEntered: seen(mouseX, mouseY)
                onPositionChanged: (mouse) => {
                    seen(mouse.x, mouse.y)
                    if (!pressed || ignoring) return
                    if (!dragging) {
                        if (Math.abs(mouse.x - startX) < Qt.styleHints.startDragDistance / 2) return
                        dragging = true
                    }
                    if (((mouse.modifiers & Qt.ShiftModifier) !== 0) !== fine) {
                        fine = !fine
                        anchorX = mouse.x
                        anchorVal = root.value
                    }
                    let moved = Office.DragScale.accelerate(mouse.x - anchorX, mouse.modifiers) * (fine && !root.integer ? 0.1 : 1)
                    if (root.logarithmic)
                        return root.valueEdited(root.clamp(root.valueAt(root.fractionOf(anchorVal) + moved / Math.max(root.width, 200))))
                    // An unbounded field moves in the units its starting value is written in. Shift slows any but an int to a tenth.
                    let per = root.bounded ? root.dragScale : Office.DragScale.step(anchorVal, root.dragScale, mouse.modifiers)
                    root.valueEdited(root.clamp(anchorVal + moved * per))
                }
                onReleased: finish(false)
                onCanceled: finish(true)
                onDoubleClicked: root.beginTyping()
            }
        }
    }

    // What could not be read.
    Rectangle {
        anchors.fill: parent
        visible: root.problem !== "" && !root.editing
        radius: Kirigami.Units.cornerRadius
        color: "transparent"
        border.color: Kirigami.Theme.negativeTextColor
    }
    ToolTip {
        text: root.problem
        visible: root.problem !== ""
        timeout: 6000
    }
}
