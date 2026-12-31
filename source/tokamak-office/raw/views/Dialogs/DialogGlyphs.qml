// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick
import Office as Office

// The icon of a button of a dialog that LibreOffice gives a picture of its own instead of words,
// and the words for the ones it only calls by what the dialog does with them.
QtObject {
    id: root

    // The first that fits the button's name and what a screen reader calls it.
    readonly property var signs: [
        [/^(IB_RANGE|IMB_RANGE.*)|Shrink|Select data range|[iI]nputRange|[oO]utputRange/, "edit-select"],
        [/ToggleB?t|togglebt/, "password-show-on"], [/clock/, "clock"],
        [/^down\dcb|Descending/, "view-sort-descending"], [/^up\dcb|Ascending/, "view-sort-ascending"],
        [/[lL]oad|selectsource/, "document-open"], [/[sS]ave/, "document-save"], [/^browse|fileopen/, "document-open"],
        [/icon_view/, "view-list-icons"], [/list_view/, "view-list-details"], [/new_folder/, "folder-new"],
        [/^gear|[gG]ear|GEAR/, "configure"], [/^(remove|del)|Remove|Delete/, "list-remove"], [/^clear|^remove.*key|Clear/, "edit-clear"],
        [/^(add|new)/, "list-add"], [/^edit/, "document-edit"], [/^apply/, "dialog-ok-apply"], [/^sync/, "view-refresh"], [/^assign/, "arrow-right"],
        [/^(script.*|FX\d)/, "insert-math-expression"], [/^left$/, "format-justify-left"], [/^center$/, "format-justify-center"], [/^right$/, "format-justify-right"],
        [/BTN_TEXT/, "format-text-bold"], [/BTN_FILE/, "document-properties"], [/BTN_TABLE/, "table"], [/BTN_PAGES/, "document-multiple"], [/BTN_PAGE/, "document-page-setup"],
        [/BTN_DATE/, "view-calendar"], [/BTN_TIME/, "clock"], [/addressbook/, "view-pim-contacts"], [/linkbutton|LINKED|link/, "link"], [/search|find/, "edit-find"],
    ]
    readonly property var symbols: ({
        ARROW_UP: "arrow-up", ARROW_DOWN: "arrow-down", ARROW_LEFT: "arrow-left", ARROW_RIGHT: "arrow-right", SPIN_UP: "arrow-up", SPIN_DOWN: "arrow-down", SPIN_LEFT: "arrow-left", SPIN_RIGHT: "arrow-right",
        FIRST: "go-first", LAST: "go-last", PREV: "go-previous", NEXT: "go-next", PLUS: "list-add", MENU: "application-menu", PLAY: "media-playback-start", STOP: "media-playback-stop", CLOSE: "dialog-close",
    })
    // The answers of a dialog.
    readonly property var answers: ({
        ok: "dialog-ok", cancel: "dialog-cancel", close: "dialog-close", apply: "dialog-ok-apply", reset: "edit-undo", standard: "document-revert", yes: "dialog-ok", no: "dialog-cancel",
        prev: "go-previous", back: "go-previous", previous: "go-previous", next: "go-next", finish: "dialog-ok-apply", delete: "edit-delete", remove: "edit-delete", insert: "list-add",
    })

    // In Plasma's order: the one that gives up last.
    readonly property var order: ({ back: -2, prev: -2, previous: -2, next: -1, yes: 1, ok: 2, finish: 2, apply: 3, no: 4, close: 8, cancel: 9 })
    function inOrder(buttons) { return buttons.filter(b => b.visible && b.type.endsWith("button") && b.name !== "help" && !b.name.endsWith("_help")).sort((a, b) => (root.order[a.name] ?? 0) - (root.order[b.name] ?? 0)) }

    function of(control) {
        const symbol = root.symbols[control.values.symbol]
        if (symbol) return symbol
        // Those with words that have a picture are for any colour there is.
        if (control.plainText !== "" && control.picture !== "" && ["edit", "color_picker_button"].includes(control.name)) return "color-picker"
        if (control.plainText !== "" || (control.picture === "" && control.type !== "menubutton")) return ""
        const name = control.name + " " + control.label
        return root.signs.find(s => s[0].test(control.name) || s[0].test(name))?.[1] ?? ""
    }
    // A picture of LibreOffice's icon theme in a list: mostly the ones of its commands.
    function entry(name) {
        if (name === "") return ""
        const file = name.replace(/^.*\//, "").replace(/\.png$/, "")
        const command = file.match(/^[ls]c_(.*)$/)?.[1]
        return (command ? root.commands[command] : root.pictures[file]) ?? ""
    }
    readonly property var commands: {
        const out = {}
        for (const name in Office.CommandIcons.names) out[name.toLowerCase()] = Office.CommandIcons.names[name]
        return out
    }
    readonly property var pictures: ({
        harddisk_16: "drive-harddisk", sx03249: "view-calendar-day", sx03250: "text-plain", sx03251: "folder", sx03247: "folder-open", redline_inserted: "list-add", redline_deleted: "list-remove", redline_formatted: "format-text-color",
        type_column_16: "office-chart-bar", typecolumn_16: "office-chart-bar", typebar_16: "office-chart-bar", typepie_16: "office-chart-pie", typearea_16: "office-chart-area", typepointline_16: "office-chart-line", typexy_16: "office-chart-scatter",
        typebubble_16: "office-chart-scatter", typenet_16: "office-chart-polar", typestock_16: "office-chart-line-stacked", typecolumnline_16: "office-chart-bar", typeofpie_16: "office-chart-pie", typehistogram_16: "office-chart-bar",
    })
    // What the pointer resting on it reads.
    function tip(control) {
        if (control.plainText !== "") return control.tip
        return root.of(control) === "edit-select" ? i18n("Select in the document") : control.label || control.tip
    }
}
