// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A menu LibreOffice opens on something in one of its dialogs or in the document.
Menu {
    id: root

    required property Office.DialogWindow dialog
    readonly property var lines: {
        const find = c => c.type === "menu" ? c : c.children.map(find).find(f => f)
        return find(root.dialog.content)?.values.entries ?? []
    }
    property bool answered: false

    onClosed: if (!root.answered) { root.answered = true; root.dialog.close() }
    Component.onCompleted: { root.dialog.shownBy = root; root.popup() }
    Instantiator {
        model: root.lines
        delegate: MenuItem {
            required property var modelData
            readonly property string words: (modelData.columns ?? []).map(c => c.text).filter(t => t)[0] ?? modelData.text ?? ""
            text: words.replace("~", "&")
            enabled: modelData.enabled !== false
            checkable: modelData.state !== undefined
            checked: modelData.state === "true" || modelData.state === true
            onTriggered: { root.answered = true; root.dialog.choose(modelData.row) }
        }
        onObjectAdded: (index, item) => root.insertItem(index, item)
        onObjectRemoved: (index, item) => root.removeItem(item)
    }
}
