// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The keys of LibreOffice's own commands in the documents of one kind.
Office.KeyTable {
    id: map

    required property int kind
    // Commands listed as well though LibreOffice has no key for them.
    property var others: []

    category: ["TextKeys", "SheetKeys", "SlidesKeys"][map.kind]
    function fixedText(key, names) { return i18n("%1 is used by %2, whose keys are changed under Tokamak Office.", key, names) }

    // Not bindings: a key changed on the page would make every row of it again.
    function list() {
        map.contexts = [
            { id: "commands", title: i18n("Commands"), note: "",
              actions: Office.CommandCatalog.withKeys(map.kind, map.others.concat(Object.keys(map.custom.overrides))) },
            // The application's own keys never reach the document.
            { id: "window", title: "", note: "", actions: Office.Keymap.contexts
                .filter(c => c.id !== "settings" && (c.id !== "slides" || map.kind === 2))
                .reduce((all, c) => all.concat(c.actions), []).map(a => ({ id: a.id, name: a.name, keys: Office.Keymap.keys(a.id), range: true })) },
        ]
    }
    onOthersChanged: map.list()
    onKindChanged: map.list()
    Component.onCompleted: map.list()
    readonly property Connections _taken: Connections {
        target: Office.Keymap.custom
        function onOverridesChanged() { map.list() }
    }
    readonly property Connections _told: Connections {
        target: map.custom
        function onOverridesChanged() { Office.CommandCatalog.setChosen(map.kind, map.custom.overrides) }
    }
}
