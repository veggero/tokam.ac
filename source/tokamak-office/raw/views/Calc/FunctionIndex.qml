// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick
import Office as Office

// The functions of formulas, the same in every workbook: [{ name, text, category, arguments: [{ name, text, optional }] }].
QtObject {
    id: root

    property var functions: []
    // The first document to come asks.
    property Office.OfficeDocument asked: null
    function load(document) { if (document && root.functions.length === 0) root.asked = document }
    readonly property Office.OfficeQuery query: Office.OfficeQuery {
        document: root.asked
        script: "calc.functions"
        follows: Office.OfficeQuery.Nothing
        onValueChanged: if (value) root.functions = value
    }

    // Their kinds, as com.sun.star.sheet.FunctionCategory numbers them.
    readonly property var kinds: [
        { id: 5, text: i18nc("kind of functions", "Logical"), icon: "code-context", usual: true },
        { id: 10, text: i18nc("kind of functions", "Text"), icon: "draw-text", usual: true },
        { id: 2, text: i18nc("kind of functions", "Date and Time"), icon: "view-calendar", usual: true },
        { id: 9, text: i18nc("kind of functions", "Lookup"), icon: "edit-find", usual: true },
        { id: 6, text: i18nc("kind of functions", "Mathematics"), icon: "office-sum", usual: true },
        { id: 8, text: i18nc("kind of functions", "Statistics"), icon: "view-statistics" },
        { id: 3, text: i18nc("kind of functions", "Finance"), icon: "view-currency-list" },
        { id: 7, text: i18nc("kind of functions", "Arrays"), icon: "labplot-matrix" },
        { id: 4, text: i18nc("kind of functions", "Information"), icon: "documentinfo" },
        { id: 1, text: i18nc("kind of functions", "Databases"), icon: "database-index" },
        { id: 11, text: i18nc("kind of functions", "Others"), icon: "plugins" }
    ]
    readonly property var usual: root.kinds.filter(one => one.usual)
    // "SUM(Number 1, …)" of one of them; what may be left out in brackets.
    function call(f) { return f.name + "(" + f.arguments.map(a => a.optional ? "[" + a.name + "]" : a.name).join(Qt.locale().decimalPoint === "," ? "; " : ", ") + ")" }
}
