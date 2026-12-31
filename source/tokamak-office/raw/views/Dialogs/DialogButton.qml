// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A button of a dialog: with words, or with one of our icons where LibreOffice has a small picture.
Button {
    id: root

    required property Office.DialogControl control
    readonly property string sign: Office.DialogGlyphs.of(root.control)
    readonly property bool pictured: root.sign === "" && root.control.picture !== "" && root.control.plainText === ""
    // Buttons one above the other are all as wide, whatever row of small ones is among them.
    readonly property bool fills: {
        const holder = root.control.parentControl
        const row = c => c.children.length > 0 && c.children.every(b => b.type === "pushbutton")
        if (!holder || holder.children.length < 2 || !holder.children.every(c => c.type === "pushbutton" || !c.visible || row(c))) return false
        return holder.type === "grid" ? holder.children.every(c => c.column === root.control.column) : holder.values.vertical === true
    }

    // LibreOffice calls it so too while the text is worked on, without telling.
    readonly property bool resumes: root.control.name === "ignore" && root.control.enabled && root.control.window.name === "SpellingDialog"
        && root.control.parentControl.children.some(c => c.name === "ignoreall" && !c.enabled)

    text: root.resumes ? i18nc("@action:button Go on with the spell check", "Resume") : root.control.text.replace(/:$/, "")
    icon.name: root.sign
    icon.source: root.sign === "" && !root.pictured ? root.control.picture : ""
    display: root.control.plainText === "" ? AbstractButton.IconOnly : AbstractButton.TextBesideIcon
    checkable: root.control.values.isToggle === true
    Accessible.name: root.control.label || Office.DialogGlyphs.tip(root.control)
    Accessible.description: root.control.tip
    ToolTip.text: Office.DialogGlyphs.tip(root.control)
    ToolTip.visible: root.hovered && ToolTip.text !== ""
    ToolTip.delay: Kirigami.Units.toolTipDelay
    onClicked: if (!root.checkable) root.control.click()
    Office.TickFollows {
        button: root
        on: root.control.checked
        onAsked: (wanted) => root.control.setChecked(wanted)
    }
    Image {
        id: picture
        visible: root.pictured
        source: root.pictured ? root.control.picture : ""
        anchors.centerIn: parent
        opacity: root.enabled ? 1 : 0.4
    }
}
