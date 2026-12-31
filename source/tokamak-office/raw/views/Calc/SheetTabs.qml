// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The sheets of a workbook, in its footer: picked, several with Ctrl or Shift,
// named by a double click, dragged to another place, and all the rest in the
// menu of each.
RowLayout {
    id: root

    readonly property Office.OfficeDocument document: Office.Editing.document
    // Every one, hidden ones too: { part, name, shown, color, locked, selected }.
    readonly property var sheets: {
        const said = query.value ?? [], names = root.document?.partNames ?? []
        return names.map((name, i) => said.length === names.length ? Object.assign({}, said[i], { part: i, name }) : { part: i, name, shown: true, color: "", locked: false, selected: false })
    }
    readonly property var hidden: root.sheets.filter(s => !s.shown && !s.scenario)
    readonly property var shown: root.sheets.filter(s => s.shown)
    readonly property int part: root.document?.part ?? 0
    // What is done to a sheet is done to the ones selected with it.
    readonly property var picked: {
        const list = root.sheets.filter(s => s.selected).map(s => s.part)
        return list.includes(root.part) ? list : [root.part]
    }

    spacing: 0

    Office.SidewaysWheel { target: root.tabList }

    Office.OfficeQuery {
        id: query
        document: root.document
        script: "calc.sheets"
        follows: Office.OfficeQuery.Content
    }
    Connections {
        target: root.document
        function onInfoChanged() { query.refresh() }
    }
    function change(what, values) {
        root.document.call("calc." + what, values, () => query.refresh())
        Office.Editing.view.forceActiveFocus()
    }
    function go(part) {
        if (part !== root.part) {
            root.document.sendAhead(part)
            Office.Editing.editor.kindEditor.area.change(part > root.part, done => { root.document.part = part; done() })
        }
        Office.Editing.view.forceActiveFocus()
    }
    function step(by) {
        const at = root.shown.findIndex(s => s.part === root.part) + by
        if (root.shown[at]) root.go(root.shown[at].part)
    }
    function add(at) {
        root.document.call("calc.addSheet", { at, name: i18nc("the name of a new sheet, a number follows", "Sheet"), title: i18n("Insert Sheet") }, part => { query.refresh(); root.go(part) })
    }
    function select(parts) { root.document.call("calc.selectSheets", { sheets: parts }, () => query.refresh()) }
    function remove() {
        if (root.picked.length >= root.shown.length) return only.load().open()
        question.load().open()
    }

    Office.MiniButton {
        id: listButton
        icon.name: "application-menu"
        tip: i18n("All sheets")
        Layout.alignment: Qt.AlignVCenter
        Layout.rightMargin: Kirigami.Units.smallSpacing
        down: pressed || list.shown
        onClicked: list.above(listButton)
        Office.MenuLoader {
            id: list
            sourceComponent: Menu {
                Repeater {
                    model: root.sheets.filter(s => !s.scenario)
                    MenuItem {
                        required property var modelData
                        text: modelData.name.replace(/&/g, "&&")
                        icon.name: modelData.shown ? "" : "view-hidden"
                        checkable: true
                        checked: modelData.part === root.part
                        onTriggered: {
                            if (!modelData.shown) root.change("showSheets", { sheets: [modelData.part], shown: true, title: i18n("Show Sheet") })
                            root.go(modelData.part)
                        }
                    }
                }
            }
        }
    }
    component Step: Office.MiniButton {
        required property bool forward
        visible: root.tabList.contentWidth > root.tabList.width + 1
        enabled: forward ? !root.tabList.atXEnd : !root.tabList.atXBeginning
        icon.name: forward ? "arrow-right" : "arrow-left"
        tip: forward ? i18n("Later sheets") : i18n("Earlier sheets")
        autoRepeat: true
        Layout.alignment: Qt.AlignVCenter
        onClicked: bar.scroll((forward ? 1 : -1) * Kirigami.Units.gridUnit * 6)
    }
    readonly property ListView tabList: bar.contentItem
    Step { forward: false }

    TabBar {
        id: bar
        // The tab shown is one with the edge of the sheet above it, as in FooterTabs.
        Kirigami.Theme.colorSet: Kirigami.Theme.Button
        Kirigami.Theme.inherit: false
        position: TabBar.Footer
        focusPolicy: Qt.TabFocus
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumWidth: Math.min(implicitWidth, Kirigami.Units.gridUnit * 6)
        Layout.maximumWidth: implicitWidth
        implicitHeight: Kirigami.Units.gridUnit * 2
        contentHeight: bar.height
        clip: true
        // The bar has its own idea as tabs are clicked, come and go.
        readonly property int wanted: root.shown.findIndex(s => s.part === root.part)
        function follow() {
            if (bar.currentIndex !== bar.wanted) bar.currentIndex = bar.wanted
            root.tabList.positionViewAtIndex(bar.wanted, ListView.Contain)
        }
        onWidthChanged: Qt.callLater(bar.follow)
        onWantedChanged: Qt.callLater(bar.follow)
        onCurrentIndexChanged: Qt.callLater(bar.follow)
        onCountChanged: Qt.callLater(bar.follow)

        // The tab being dragged, and where it would go.
        property Item dragged: null
        property int target: -1
        // Let go, it settles there, until LibreOffice says the new order.
        property bool settling: false
        property string before
        readonly property string order: root.shown.map(s => s.name).join("/")
        onOrderChanged: if (bar.order !== bar.before) bar.settle()
        function settle() {
            if (!bar.settling) return
            bar.settling = false
            bar.dragged = null
            Qt.callLater(tabs.renew)
        }
        Timer { running: bar.settling; interval: 1500; onTriggered: bar.settle() }
        function scroll(by) {
            const least = root.tabList.originX, most = least + root.tabList.contentWidth - root.tabList.width
            root.tabList.contentX = Math.max(least, Math.min(most, root.tabList.contentX + by))
        }

        Repeater {
            id: tabs
            // One that was dragged stays pressed otherwise: the drag took its release.
            function renew() { tabs.model = 0; tabs.model = Qt.binding(() => root.shown.length) }
            model: root.shown.length
            TabButton {
                id: tab
                required property int index
                readonly property var sheet: root.shown[tab.index] ?? { part: -1, name: "", color: "", locked: false, selected: false }
                readonly property bool current: tab.sheet.part === root.part

                // Its field is see-through.
                text: rename.editing ? "" : tab.sheet.name.replace(/&/g, "&&")
                icon.name: tab.sheet.locked && !rename.editing ? "object-locked" : ""
                width: rename.editing ? rename.implicitWidth : tab.implicitWidth
                height: bar.height
                focusPolicy: Qt.TabFocus
                // Selected with the one shown.
                down: pressed || (tab.sheet.selected && !tab.current && root.picked.length > 1)
                Accessible.name: tab.sheet.name
                ToolTip.text: tab.sheet.locked ? i18n("This sheet is protected") : ""
                ToolTip.visible: hovered && ToolTip.text !== ""
                ToolTip.delay: Kirigami.Units.toolTipDelay

                function pick(modifiers) {
                    if (modifiers & Qt.ControlModifier) {
                        const parts = root.picked.includes(tab.sheet.part) ? root.picked.filter(p => p !== tab.sheet.part) : [...root.picked, tab.sheet.part]
                        if (parts.length) root.select(parts)
                    } else if (modifiers & Qt.ShiftModifier) {
                        const from = Math.min(root.part, tab.sheet.part), to = Math.max(root.part, tab.sheet.part)
                        root.select(root.shown.map(s => s.part).filter(p => p >= from && p <= to))
                    } else {
                        if (root.picked.length > 1) root.select([tab.sheet.part])
                        root.go(tab.sheet.part)
                    }
                }
                // The keys held as the pointer went down.
                property int held: 0
                onClicked: { tab.pick(tab.held); tab.held = 0 }
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_F2) rename.open(tab.sheet.name)
                    else if (event.key === Qt.Key_Delete) root.remove()
                    else if (event.key === Qt.Key_Menu) tab.openMenu()
                    else return
                    event.accepted = true
                }
                function openMenu() {
                    if (!root.picked.includes(tab.sheet.part)) tab.pick(0)
                    sheetMenu.tab = tab
                    sheetMenu.above(tab)
                }
                function openRename() { rename.open(tab.sheet.name) }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Kirigami.Units.smallSpacing
                    height: 3
                    radius: 1.5
                    visible: tab.sheet.color !== ""
                    color: visible ? tab.sheet.color : "transparent"
                }
                TapHandler { onPressedChanged: if (pressed) tab.held = point.modifiers }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: tab.openMenu()
                }
                TapHandler { onDoubleTapped: Qt.callLater(tab.openRename) }

                Office.RenameField {
                    id: rename
                    anchors.fill: parent
                    anchors.margins: Math.round(Kirigami.Units.smallSpacing / 2)
                    implicitWidth: contentWidth + leftPadding + rightPadding + Kirigami.Units.gridUnit
                    keysBack: Office.Editing.view
                    onRenamed: (name) => {
                        const part = tab.sheet.part
                        root.document.call("calc.renameSheet", { at: part, name: name.trim(), title: i18n("Rename Sheet") }, done => { if (!done) refused.tell(tab) })
                    }
                }

                // Dragged along the bar it goes over the others, which make room for it.
                z: bar.dragged === tab ? 1 : 0
                readonly property real aside: {
                    if (!bar.dragged || bar.dragged === tab) return 0
                    const from = bar.dragged.index, to = bar.target
                    return tab.index > from && tab.index <= to ? -bar.dragged.width : tab.index < from && tab.index >= to ? bar.dragged.width : 0
                }
                // From its place to the one it was dropped at.
                readonly property real there: {
                    let there = 0
                    for (let i = tab.index + 1; i <= bar.target; ++i) there += bar.itemAt(i)?.width ?? 0
                    for (let i = bar.target; i < tab.index; ++i) there -= bar.itemAt(i)?.width ?? 0
                    return there
                }
                readonly property real carried: drag.active ? drag.activeTranslation.x : bar.settling && bar.dragged === tab ? tab.there : 0
                // What it goes over fades under it, the tabs being see-through.
                opacity: {
                    if (!bar.dragged || bar.dragged === tab) return 1
                    const covered = (bar.dragged.width + tab.width) / 2 - Math.abs(bar.dragged.x + bar.dragged.carried + bar.dragged.width / 2 - tab.x - tab.aside - tab.width / 2)
                    return Math.max(0, Math.min(1, 1 - covered * 3 / tab.width))
                }
                Behavior on opacity { enabled: bar.dragged !== null; NumberAnimation { duration: Kirigami.Units.shortDuration } }
                transform: [
                    Translate { x: tab.aside; Behavior on x { enabled: bar.dragged !== null; NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } } },
                    Translate { x: tab.carried; Behavior on x { enabled: bar.settling; NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } } }
                ]
                DragHandler {
                    id: drag
                    target: null
                    yAxis.enabled: false
                    grabPermissions: PointerHandler.CanTakeOverFromAnything
                    onActiveChanged: {
                        if (active) {
                            bar.target = tab.index
                            bar.dragged = tab
                            return
                        }
                        const to = bar.target
                        bar.before = bar.order
                        bar.settling = true
                        if (to < 0 || to === tab.index) return bar.settle()
                        const moved = root.picked.includes(tab.sheet.part) ? root.picked : [tab.sheet.part]
                        root.change("moveSheets", { sheets: moved, to: root.shown[to].part, title: i18n("Move Sheet") })
                    }
                    onActiveTranslationChanged: {
                        if (!active) return
                        const middle = tab.x + tab.width / 2 + activeTranslation.x
                        let to = tab.index
                        for (let i = 0; i < root.shown.length; ++i) {
                            const other = bar.itemAt(i)
                            if (i < tab.index && middle < other.x + other.width / 2) { to = i; break }
                            if (i > tab.index && middle > other.x + other.width / 2) to = i
                        }
                        bar.target = to
                    }
                }
            }
        }
        ToolTip {
            id: refused
            function tell(tab) { parent = tab; open() }
            visible: false
            timeout: 5000
            text: i18n("A sheet's name cannot be empty, that of another one, or have any of these in it: \\ / ? * [ ] :")
        }
    }
    Step { forward: true }
    Office.MiniButton {
        icon.name: "list-add"
        tip: i18n("New sheet")
        Layout.alignment: Qt.AlignVCenter
        Layout.leftMargin: Kirigami.Units.smallSpacing
        onClicked: root.add(Math.max(...root.picked) + 1)
    }

    Office.MenuLoader {
        id: sheetMenu
        property Item tab: null
        sourceComponent: Office.HidingMenu {
            onClosed: if (!sheetMenu.tab?.activeFocus) Office.Editing.view.forceActiveFocus()
            Office.MenuEntry { text: i18n("New Sheet"); icon.name: "list-add"; onTriggered: root.add(Math.max(...root.picked) + 1) }
            Office.CommandEntry { command: "Insert"; label: i18n("Insert Sheets…"); icon.name: "" }
            MenuSeparator {}
            Office.MenuEntry { text: i18n("Rename…"); icon.name: "edit-rename"; visible: root.picked.length === 1; onTriggered: Qt.callLater(sheetMenu.tab.openRename) }
            Office.MenuEntry { text: i18n("Duplicate"); icon.name: "edit-duplicate"; onTriggered: root.document.call("calc.copySheets", { sheets: root.picked, title: i18n("Duplicate Sheet") }, part => { query.refresh(); root.go(part) }) }
            Office.CommandEntry { command: "Move"; label: i18n("Move or Copy…") }
            Office.MenuEntry { text: i18n("Delete…"); icon.name: "edit-delete"; onTriggered: root.remove() }
            MenuSeparator {}
            Office.MenuEntry { text: i18n("Hide"); icon.name: "view-hidden"; enabled: root.picked.length < root.shown.length; onTriggered: root.change("showSheets", { sheets: root.picked, shown: false, title: i18n("Hide Sheet") }) }
            Menu {
                title: i18n("Show")
                enabled: root.hidden.length > 0
                Repeater {
                    model: root.hidden
                    MenuItem {
                        required property var modelData
                        text: modelData.name.replace(/&/g, "&&")
                        onTriggered: root.change("showSheets", { sheets: [modelData.part], shown: true, title: i18n("Show Sheet") })
                    }
                }
            }
            MenuSeparator {}
            Office.MenuEntry { text: i18n("Tab Color…"); icon.name: "color-picker"; onTriggered: Qt.callLater(colors.above, sheetMenu.tab) }
            Office.CommandEntry { command: "Protect"; label: i18n("Protect Sheet…") }
            Office.CommandEntry { command: "ToggleSheetGrid"; label: i18n("Show Grid Lines") }
            Office.CommandEntry { command: "SheetRightToLeft"; label: i18n("Right to Left") }
            MenuSeparator {}
            Office.MenuEntry { text: i18n("Select All Sheets"); icon.name: "edit-select-all"; onTriggered: root.select(root.shown.map(s => s.part)) }
        }
    }
    Office.MenuLoader {
        id: colors
        sourceComponent: Office.ColorPalette {
            noneText: i18nc("no colour", "None")
            current: root.sheets[root.part]?.color ?? ""
            onPicked: (color) => root.change("colorSheets", { sheets: root.picked, color, title: i18n("Tab Color") })
        }
    }
    Office.DialogLoader {
        id: question
        host: root
        sourceComponent: Office.ConfirmDialog {
            title: i18ncp("@title:window", "Delete Sheet", "Delete %1 Sheets", root.picked.length)
            subtitle: root.picked.length === 1 ? i18n("Delete “%1” and all that is in it?", root.sheets[root.part]?.name ?? "") : i18n("Delete %1 sheets and all that is in them?", root.picked.length)
            confirmText: i18n("Delete")
            confirmIcon: "edit-delete"
            onConfirmed: root.change("removeSheets", { sheets: root.picked, title: i18n("Delete Sheet") })
        }
    }
    Office.DialogLoader {
        id: only
        host: root
        sourceComponent: Office.QuestionDialog {
            title: i18nc("@title:window", "Delete Sheet")
            subtitle: i18n("A workbook has at least one sheet that is shown.")
            standardButtons: Kirigami.Dialog.Ok
        }
    }
}
