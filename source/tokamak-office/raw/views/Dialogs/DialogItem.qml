// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Shows one control of a dialog with the item for its kind, and sits it in the box or grid it is in.
Item {
    id: root

    required property Office.DialogControl control
    readonly property string type: root.control.type
    // In a grid, the place LibreOffice gives it.
    readonly property bool placed: root.control.parentControl?.type === "grid" && root.control.values.left !== undefined
    readonly property bool box: ["container", "grid", "frame", "tabpage", "expander", "buttonbox"].includes(root.type)
    property bool seen: false

    readonly property var kinds: ({
        container: "Box", grid: "Box", tabpage: "Box", buttonbox: "Box", dockingwindow: "Box", overlay: "Box", window: "Box", panel: "Box",
        frame: "Frame", expander: "Expander", tabcontrol: "Tabs", verticaltabcontrol: "Tabs", scrollwindow: "Scroll",
        pushbutton: "Button", okbutton: "Button", cancelbutton: "Button", button: "Button", linkbutton: "Link", fixedhyperlink: "Link", menubutton: "MenuButton",
        checkbox: "Check", tristatebox: "Check", radiobutton: "Radio",
        edit: "Edit", multilineedit: "Text", formattedfield: "Spin", spinfield: "Spin", metricfield: "Spin", time: "Spin", timefield: "Spin", date: "Spin", datefield: "Spin",
        listbox: "Combo", combobox: "Combo", treelistbox: "Tree", iconview: "Icons",
        drawingarea: "Canvas", calendar: "Calendar", progressbar: "Progress", slider: "Slider", separator: "Line", fixedline: "Line",
        fixedtext: "Label", image: "Picture", fixedimage: "Picture", toolbox: "Tools",
    })

    readonly property alias item: made.item
    implicitWidth: made.implicitWidth
    implicitHeight: made.implicitHeight
    visible: root.control.visible
    enabled: root.control.enabled
    // What is hidden is made when it is first shown.
    onVisibleChanged: root.wake()
    Component.onCompleted: { root.control.item = root; root.wake() }
    function wake() {
        if (root.seen || !root.control.visible || !root.kinds[root.type]) return
        root.seen = true
        made.setSource(Qt.resolvedUrl("Dialog" + (root.type === "treelistbox" && ["menu", "list"].includes(root.control.name) && root.control.values.singleclickactivate ? "Choices" : root.kinds[root.type]) + ".qml"), { control: root.control })
    }

    // The cursor into it: some are a frame around what takes it.
    function takeFocus() {
        const to = made.item?.activeFocusOnTab ? made.item : made.item?.nextItemInFocusChain()
        for (let up = to; up; up = up.parent)
            if (up === made.item) return to.forceActiveFocus(Qt.TabFocusReason)
    }
    Connections { target: root.control; function onFocusWanted() { root.takeFocus() } }

    Loader {
        id: made
        // A field at the end of its line may have more room than it is good for.
        width: Math.min(root.width, root.control.last && item?.widest || Number.POSITIVE_INFINITY)
        height: root.height
    }

    // Beside a group with a name, which has room over it.
    readonly property bool besideName: {
        const line = root.control.parentControl
        if (!["container", "grid"].includes(line?.type) || (line.type === "container" && line.values.vertical === true)) return false
        return !Office.SettingStyle.startsNamed(root.control)
            && line.children.some(c => c.visible && (!root.placed || c.values.top === root.control.values.top) && Office.SettingStyle.startsNamed(c))
    }

    readonly property real gap: Office.SettingStyle.columnGap
    Layout.row: root.placed ? root.control.values.top : -1
    Layout.column: root.placed ? root.control.column : -1
    Layout.columnSpan: root.placed ? Math.max(1, root.control.span) : 1
    Layout.rowSpan: root.placed ? root.control.lines : 1
    Layout.fillWidth: root.control.grows || (root.item?.fills ?? false)
    Layout.fillHeight: root.control.growsDown
    // A name beside a tall thing is at its first line.
    Layout.alignment: root.control.growsDown || (root.box && root.implicitHeight > Office.SettingStyle.fieldHeight * 1.7) || (root.control.isName && root.item?.tallNeighbour) ? Qt.AlignTop : Qt.AlignVCenter
    // The names at the left are all as wide, and a tick before a field stands for one.
    readonly property real nameWidth: root.control.atEdge && root.control.form ? root.control.form.nameWidth : 0
    readonly property Office.DialogControl fields: ["combobox", "listbox", "edit"].includes(root.type) && root.visible ? root.control.fieldForm : null
    property Office.DialogControl measured: null
    function measure() {
        if (root.measured && root.measured !== root.fields) root.measured.measureField(root.control, 0)
        root.measured = root.fields
        root.fields?.measureField(root.control, root.implicitWidth)
    }
    onFieldsChanged: root.measure()
    onImplicitWidthChanged: root.measure()
    Component.onDestruction: root.measured?.measureField(root.control, 0)
    Layout.preferredWidth: root.fields ? Math.max(root.implicitWidth, root.fields.fieldWidth) : root.control.isName && root.control.atEdge ? root.nameWidth : root.item?.leads && !root.control.last ? Math.max(root.implicitWidth, root.nameWidth) : root.item?.preferred ?? -1
    Layout.topMargin: root.besideName ? Office.SettingStyle.dialogEdge - Office.SettingStyle.dialogNameEdge : 0
    Layout.leftMargin: root.control.alone && root.control.form && root.control.form.nameWidth > 0 ? root.control.form.nameWidth + root.gap
        : root.control.isName && !root.control.atEdge ? Kirigami.Units.largeSpacing : 0
}
