// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The menu LibreOffice gives for what is under the pointer, as one of ours.
QtObject {
    id: root

    property Office.OfficeDocument document: Office.Editing.document
    property Item view: Office.Editing.view
    property Menu shown: null

    readonly property Connections asked: Connections {
        target: root.document
        function onContextMenuRequested(menu) { root.open(menu.menu ?? []) }
    }

    // LibreOffice lists all it could ever offer: what cannot be done here is left out, but for the usual three.
    readonly property var always: [".uno:Cut", ".uno:Copy", ".uno:Paste"]
    function worth(entries) {
        const out = []
        for (const entry of entries) {
            if (entry.type === "separator") {
                if (out.length && out[out.length - 1].type !== "separator") out.push(entry)
            } else if (entry.type === "menu") {
                const inner = root.worth(entry.menu ?? [])
                if (inner.length) out.push(Object.assign({}, entry, { menu: inner }))
            } else if ((entry.enabled !== "false" && entry.enabled !== false) || root.always.includes(entry.command)) out.push(entry)
        }
        while (out.length && out[out.length - 1].type === "separator") out.pop()
        return out
    }
    // What it says only beside its other entries.
    readonly property var clearer: ({ ".uno:NextTrackedChange": i18n("Next Change"), ".uno:PreviousTrackedChange": i18n("Previous Change") })
    function open(given) {
        const entries = root.worth(given)
        if (!entries.length) return
        if (root.shown) root.shown.destroy()
        root.shown = menuKind.createObject(root.view)
        root.fill(root.shown, entries)
        root.shown.closed.connect(root.view.forceActiveFocus)
        root.shown.popup(root.view, root.view.menuAt)
    }
    function fill(menu, entries) {
        for (const entry of entries) {
            const text = root.clearer[entry.command] ?? (entry.text ?? "").replace(/~/g, "&")
            if (entry.type === "separator") menu.addItem(lineKind.createObject(menu.contentItem))
            else if (entry.type === "menu") {
                const inner = menuKind.createObject(menu, { title: text })
                root.fill(inner, entry.menu ?? [])
                menu.addMenu(inner)
            } else menu.addItem(entryKind.createObject(menu.contentItem, { entry: entry, text: text }))
        }
    }

    readonly property Component menuKind: Component { Menu {} }
    readonly property Component lineKind: Component { MenuSeparator {} }
    readonly property Component entryKind: Component {
        MenuItem {
            required property var entry
            readonly property string name: (entry.command ?? "").split("?")[0]
            icon.name: Office.CommandIcons.of(name)
            enabled: entry.enabled !== "false" && entry.enabled !== false
            checkable: entry.checktype === "checkmark" || entry.checktype === "radio"
            checked: entry.checked === "true" || entry.checked === true
            onTriggered: root.document.run(entry.command)
        }
    }
}
