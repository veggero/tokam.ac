// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A question or a message of LibreOffice's, over the window it is about.
Office.QuestionDialog {
    id: root

    required property Office.DialogWindow dialog
    // The title of the dialog it comes from.
    property string about
    // Its words, and whatever else there is to tick or fill in.
    readonly property var parts: {
        const words = [], others = []
        const look = control => {
            if (!control.visible) return
            if (control.type === "image" || control.type === "fixedimage") return
            if (control.type === "multilineedit" && control.values.cursor === false || control.type === "fixedtext") { if (control.plainText.trim()) words.push(...root.own(control.plainText.trim()).split(/\n\s*\n/)) }
            else if (control.children.length > 0) control.children.forEach(look)
            else if (!["container", "grid", "buttonbox"].includes(control.type)) others.push(control)
        }
        look(root.dialog.content)
        return { words: words, others: others }
    }
    // People asked by this application.
    function own(text) { return text.replace(/LibreOffice( (Writer|Calc|Impress|Draw|Math))?/g, Application.displayName || Application.name) }
    readonly property bool generic: root.dialog.title === "" || /^LibreOffice/.test(root.dialog.title)
    readonly property bool titled: root.generic && root.parts.words.length > 1 && root.parts.words[0].length < 80
    property bool answered: false

    title: root.titled ? root.parts.words[0] : root.generic ? root.about || Application.displayName || Application.name : root.dialog.title
    subtitle: root.parts.others.length > 0 ? "" : (root.titled ? root.parts.words.slice(1) : root.parts.words).join("\n\n")
    showCloseButton: false
    closePolicy: Popup.CloseOnEscape
    customFooterActions: Office.DialogGlyphs.inOrder(root.dialog.buttons).map(b => answer.createObject(root, { button: b }))
    lead: customFooterActions.find(a => a.button === root.dialog.defaultButton) ?? null
    onRejected: if (!root.answered) { root.answered = true; root.dialog.close() }
    onClosed: if (!root.answered) { root.answered = true; root.dialog.close() }
    Component.onCompleted: { root.dialog.shownBy = root; root.open() }
    Component {
        id: answer
        Kirigami.Action {
            property Office.DialogControl button
            text: button?.plainText ?? ""
            icon.name: Office.DialogGlyphs.answers[button?.name] ?? ""
            enabled: button?.enabled ?? false
            onTriggered: { root.answered = true; button.click() }
        }
    }
    Loader {
        active: root.parts.others.length > 0
        visible: active
        Layout.fillWidth: true
        sourceComponent: Office.DialogBox { control: root.dialog.content }
    }
}
