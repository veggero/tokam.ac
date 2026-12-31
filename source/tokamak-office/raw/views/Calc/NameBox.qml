// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// Where the cursor is; an address or a name written here goes there, a new
// name is given to the cells that are selected.
ComboBox {
    id: box

    required property Item bar
    readonly property Office.OfficeDocument document: Office.Editing.document
    property string place
    property var names: []
    property bool chosen: false
    readonly property string typed: box.editText.trim()
    readonly property bool isPlace: /^(.+\.)?\$?[A-Z]{1,3}\$?\d+(:\$?[A-Z]{1,3}\$?\d+)?$/i.test(box.typed)
    readonly property bool isNew: /^[A-Za-z_\u00aa-\uffff][\w.\u00aa-\uffff]*$/.test(box.typed) && !box.isPlace && !box.names.some(n => n.name.toLowerCase() === box.typed.toLowerCase())
                                  && !(box.document?.partNames ?? []).includes(box.typed)

    readonly property bool naming: contentItem.activeFocus && box.isNew && box.typed !== box.place

    editable: true
    popup.width: Math.max(box.width, Kirigami.Units.gridUnit * 12)
    selectTextByMouse: true
    model: [...box.names.map(n => n.name), i18n("Manage Names…")]
    Accessible.name: i18n("Name of the cell")
    ToolTip.text: box.naming ? i18n("Enter calls the selected cells “%1”", box.typed) : i18n("Where the cursor is. Write a cell, a range or a name to go there")
    ToolTip.visible: (contentItem.activeFocus ? box.naming : hovered) && !popup.visible
    ToolTip.delay: box.naming ? 0 : Kirigami.Units.toolTipDelay

    function read() {
        box.document.call("calc.names", {}, names => {
            const written = box.editText, all = contentItem.selectedText === written
            box.names = names
            box.editText = written
            if (all && contentItem.activeFocus) contentItem.selectAll()
        })
    }
    // Whole columns and rows are written as such.
    function shortened(place) { return place.replace(/^([A-Z]+)1:([A-Z]+)1048576$/, "$1:$2").replace(/^A(\d+):XFD(\d+)$/, "$1:$2") }
    function show() { box.currentIndex = -1; box.editText = box.place }
    function leave() {
        box.show()
        Office.Editing.view.forceActiveFocus()
    }
    function go(text) {
        box.bar.finish(true)
        box.document.call("calc.goTo", { text }, how => {
            if (how === "named") box.place = text
            else if (how === "went") Office.Editing.view.showCells(Office.Editing.view.cursorCells)
        })
    }
    onPlaceChanged: if (!contentItem.activeFocus) box.show()
    onModelChanged: if (!contentItem.activeFocus) box.show()
    onAccepted: {
        const text = box.typed
        box.leave()
        if (text !== "" && text !== box.place) box.go(text)
    }
    onActivated: (index) => {
        const name = box.names[index]?.name
        box.chosen = box.popup.visible
        box.leave()
        if (name) box.go(name)
        else box.document.run("DefineName")
    }
    // The first may be said before this is here.
    function begin() { if (box.place === "") box.place = box.document.cell.address ?? "" }
    Component.onCompleted: { box.begin(); box.show() }

    Connections {
        target: box.popup
        function onAboutToShow() { box.read() }
        // It gives the focus back here, after a choice too.
        function onClosed() { if (box.chosen) box.leave(); box.chosen = false }
    }
    Connections {
        target: box.contentItem
        function onActiveFocusChanged() {
            if (!box.contentItem.activeFocus) return box.show()
            box.read()
            Qt.callLater(box.contentItem.selectAll)
        }
    }
    Keys.onEscapePressed: box.leave()

    Connections {
        target: box.document
        function onCellChanged() { box.begin() }
        function onDialogMessage(message) {
            if (message.jsontype === "addressinputfield" && message.data?.text !== undefined) box.place = box.shortened(message.data.text)
        }
    }
}
