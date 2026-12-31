// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtCore
import QtQuick
import Office as Office

// This computer's preferences, as the Settings window writes them. The keys
// are QSettings' "<category>/<name>", which is how what is read before QML
// runs, and what LibreOffice is started with (EngineSettings), know them.
QtObject {
    id: root

    // General
    // What the window shows when started without a file: "welcome", "last" or "empty".
    property string startup: "welcome"
    // 0 for never on a timer: work since the last save is then lost in a crash.
    property int autosaveSeconds: 60
    // Who comments and changes are by; the account's own name when empty.
    property string author: ""
    property string initials: ""
    // The extension a new document of each kind is saved with, unless another is picked.
    property string textFormat: "odt"
    property string sheetFormat: "ods"
    property string slidesFormat: "odp"
    // Whether saving in a format that may lose something is asked about.
    property bool asksFormat: true

    // Appearance
    // A colour scheme's file name, or "" to follow the system. Read at start.
    property string colorScheme: ""
    // Whether pages are dark while the colours are.
    property bool darkPages: false

    // Editing
    // "mm", "cm", "in" or "pt", or "" for the country's; Units reads it.
    property string units: ""
    onUnitsChanged: Office.Units.name = root.units
    property bool spelling: true
    property bool autocorrect: true
    // What of it, by LibreOffice's names, or "" for EngineSettings.corrections(); CorrectionsDialog says what each does.
    property string corrected: ""
    property bool autocomplete: true
    property bool autoFormat: true
    // A language's tag, or "" for the system's.
    property string language: ""
    property bool smoothScrolling: true

    readonly property var formats: ["textFormat", "sheetFormat", "slidesFormat"]
    function formatOf(kind) { return root[root.formats[kind] ?? "textFormat"] }

    // What each Settings page's Reset All puts back, by page: the values the properties above start at.
    readonly property var defaults: ({
        general: { startup: "welcome", autosaveSeconds: 60, author: "", initials: "", textFormat: "odt", sheetFormat: "ods", slidesFormat: "odp", asksFormat: true },
        appearance: { colorScheme: "", darkPages: false },
        editing: { units: "", spelling: true, autocorrect: true, corrected: "", autocomplete: true, autoFormat: true, language: "", smoothScrolling: true },
    })
    function isDefault(page) {
        const values = root.defaults[page] ?? {}
        return Object.keys(values).every(name => root[name] === values[name])
    }
    function resetPage(page) {
        for (const [name, value] of Object.entries(root.defaults[page] ?? {})) root[name] = value
    }

    // What the colour scheme was at start, which the application runs on until it starts again.
    property string runningScheme
    readonly property bool restartNeeded: root.colorScheme !== root.runningScheme
    Component.onCompleted: root.runningScheme = root.colorScheme

    readonly property Settings _general: Settings {
        category: "General"
        property alias startup: root.startup
        property alias autosaveSeconds: root.autosaveSeconds
        property alias author: root.author
        property alias initials: root.initials
        property alias textFormat: root.textFormat
        property alias sheetFormat: root.sheetFormat
        property alias slidesFormat: root.slidesFormat
        property alias asksFormat: root.asksFormat
    }
    readonly property Settings _appearance: Settings {
        category: "Appearance"
        property alias colorScheme: root.colorScheme
        property alias darkPages: root.darkPages
    }
    readonly property Settings _editing: Settings {
        category: "Editing"
        property alias units: root.units
        property alias spelling: root.spelling
        property alias autocorrect: root.autocorrect
        property alias corrected: root.corrected
        property alias autocomplete: root.autocomplete
        property alias autoFormat: root.autoFormat
        property alias language: root.language
        property alias smoothScrolling: root.smoothScrolling
    }
}
