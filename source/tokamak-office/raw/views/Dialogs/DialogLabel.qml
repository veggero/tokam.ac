// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Words of a dialog: the name of a field, muted, as Office.SettingLabel is, or a text.
Label {
    id: root

    required property Office.DialogControl control
    readonly property bool named: root.control.isName
    // The field it names, whose first line it is beside when it is tall.
    readonly property bool tallNeighbour: {
        const siblings = root.control.parentControl?.children ?? []
        return siblings.some(c => c !== root.control && (c.growsDown || (c.item?.implicitHeight ?? 0) > Office.SettingStyle.fieldHeight * 1.7) && (c.values.top === undefined || c.values.top === root.control.values.top))
    }
    readonly property bool lengthy: root.control.text.length > 60
    readonly property bool fills: !root.named && root.lengthy

    text: root.control.plainText.replace(/[:\uff1a]\s*$/, "")
    color: root.named ? Kirigami.Theme.disabledTextColor : Kirigami.Theme.textColor
    verticalAlignment: Text.AlignVCenter
    topPadding: root.named && root.tallNeighbour ? Math.max(0, Math.round((Office.SettingStyle.fieldHeight - fine.height) / 2)) : 0
    wrapMode: root.lengthy || root.text.includes("\n") || root.named ? Text.WordWrap : Text.NoWrap
    FontMetrics { id: fine; font: root.font }
    TextMetrics { id: line; font: root.font; text: root.text.split("\n").reduce((a, b) => a.length > b.length ? a : b, "") }
    readonly property real wanted: Math.ceil(line.advanceWidth) + 2
    // A long text wraps rather than make the window as wide.
    readonly property var preferred: root.fills ? Math.min(root.wanted, Kirigami.Units.gridUnit * 24) : undefined

    readonly property Office.DialogControl form: root.named && root.control.atEdge && root.control.visible ? root.control.form : null
    property Office.DialogControl measured: null
    function measure() {
        if (root.measured && root.measured !== root.form) root.measured.measureName(root.control, 0)
        root.measured = root.form
        // One very long name wraps rather than push every field away.
        root.form?.measureName(root.control, Math.min(root.wanted, Kirigami.Units.gridUnit * 13))
    }
    onFormChanged: root.measure()
    onWantedChanged: root.measure()
    Component.onCompleted: root.measure()
    Component.onDestruction: root.measured?.measureName(root.control, 0)
}
