// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// What the rules of conditional formatting are called, as engine/scripts/rules.mjs has them.
QtObject {
    id: root

    readonly property var kinds: [
        { id: "value", text: i18nc("@item:inlistbox a rule about", "Cell value") },
        { id: "formula", text: i18nc("@item:inlistbox a rule about", "Formula") },
        { id: "date", text: i18nc("@item:inlistbox a rule about", "Date") },
        { id: "scale", text: i18nc("@item:inlistbox a rule that draws", "Color scale") },
        { id: "bar", text: i18nc("@item:inlistbox a rule that draws", "Data bar") },
        { id: "icons", text: i18nc("@item:inlistbox a rule that draws", "Icon set") }
    ]
    // How many values each compares with, and what the rule reads as.
    readonly property var operators: [
        { id: 0, text: i18nc("@item:inlistbox cell value", "is equal to"), values: 1, says: (a) => i18nc("rule", "Equal to %1", a) },
        { id: 5, text: i18nc("@item:inlistbox cell value", "is not equal to"), values: 1, says: (a) => i18nc("rule", "Not equal to %1", a) },
        { id: 2, text: i18nc("@item:inlistbox cell value", "is above"), values: 1, says: (a) => i18nc("rule", "Above %1", a) },
        { id: 4, text: i18nc("@item:inlistbox cell value", "is at least"), values: 1, says: (a) => i18nc("rule", "At least %1", a) },
        { id: 1, text: i18nc("@item:inlistbox cell value", "is below"), values: 1, says: (a) => i18nc("rule", "Below %1", a) },
        { id: 3, text: i18nc("@item:inlistbox cell value", "is at most"), values: 1, says: (a) => i18nc("rule", "At most %1", a) },
        { id: 6, text: i18nc("@item:inlistbox cell value", "is between"), values: 2, says: (a, b) => i18nc("rule", "Between %1 and %2", a, b) },
        { id: 7, text: i18nc("@item:inlistbox cell value", "is not between"), values: 2, says: (a, b) => i18nc("rule", "Not between %1 and %2", a, b) },
        { id: 22, text: i18nc("@item:inlistbox cell value", "contains"), values: 1, says: (a) => i18nc("rule", "Contains %1", a) },
        { id: 23, text: i18nc("@item:inlistbox cell value", "does not contain"), values: 1, says: (a) => i18nc("rule", "Does not contain %1", a) },
        { id: 20, text: i18nc("@item:inlistbox cell value", "begins with"), values: 1, says: (a) => i18nc("rule", "Begins with %1", a) },
        { id: 21, text: i18nc("@item:inlistbox cell value", "ends with"), values: 1, says: (a) => i18nc("rule", "Ends with %1", a) },
        { id: 8, text: i18nc("@item:inlistbox cell value", "is there more than once"), values: 0, says: () => i18nc("rule", "Duplicates") },
        { id: 9, text: i18nc("@item:inlistbox cell value", "is there only once"), values: 0, says: () => i18nc("rule", "Unique values") },
        { id: 10, text: i18nc("@item:inlistbox cell value", "is among the highest"), values: 1, says: (a) => i18nc("rule", "Highest %1", a) },
        { id: 11, text: i18nc("@item:inlistbox cell value", "is among the lowest"), values: 1, says: (a) => i18nc("rule", "Lowest %1", a) },
        { id: 12, text: i18nc("@item:inlistbox cell value", "is in the highest percent"), values: 1, says: (a) => i18nc("rule", "Highest %1%", a) },
        { id: 13, text: i18nc("@item:inlistbox cell value", "is in the lowest percent"), values: 1, says: (a) => i18nc("rule", "Lowest %1%", a) },
        { id: 14, text: i18nc("@item:inlistbox cell value", "is above average"), values: 0, says: () => i18nc("rule", "Above average") },
        { id: 15, text: i18nc("@item:inlistbox cell value", "is below average"), values: 0, says: () => i18nc("rule", "Below average") },
        { id: 16, text: i18nc("@item:inlistbox cell value", "is average or above"), values: 0, says: () => i18nc("rule", "Average or above") },
        { id: 17, text: i18nc("@item:inlistbox cell value", "is average or below"), values: 0, says: () => i18nc("rule", "Average or below") },
        { id: 18, text: i18nc("@item:inlistbox cell value", "is an error"), values: 0, says: () => i18nc("rule", "Errors") },
        { id: 19, text: i18nc("@item:inlistbox cell value", "is not an error"), values: 0, says: () => i18nc("rule", "No errors") }
    ]
    function operatorOf(id) { return root.operators.find(one => one.id === id) ?? root.operators[0] }

    readonly property var dates: [
        i18nc("@item:inlistbox a date is", "Today"), i18nc("@item:inlistbox a date is", "Yesterday"), i18nc("@item:inlistbox a date is", "Tomorrow"), i18nc("@item:inlistbox a date is", "In the last 7 days"),
        i18nc("@item:inlistbox a date is", "This week"), i18nc("@item:inlistbox a date is", "Last week"), i18nc("@item:inlistbox a date is", "Next week"),
        i18nc("@item:inlistbox a date is", "This month"), i18nc("@item:inlistbox a date is", "Last month"), i18nc("@item:inlistbox a date is", "Next month"),
        i18nc("@item:inlistbox a date is", "This year"), i18nc("@item:inlistbox a date is", "Last year"), i18nc("@item:inlistbox a date is", "Next year")
    ]

    readonly property var stops: [
        { id: "auto", text: i18nc("@item:inlistbox where a data bar begins or ends", "Automatic") },
        { id: "least", text: i18nc("@item:inlistbox of the cells", "Lowest value") },
        { id: "most", text: i18nc("@item:inlistbox of the cells", "Highest value") },
        { id: "value", text: i18nc("@item:inlistbox", "Value") },
        { id: "percent", text: i18nc("@item:inlistbox", "Percent") },
        { id: "percentile", text: i18nc("@item:inlistbox", "Percentile") },
        { id: "formula", text: i18nc("@item:inlistbox", "Formula") }
    ]

    // From the highest to the lowest: what each icon looks like, and its color.
    readonly property color good: "#2f9e5b"
    readonly property color fair: "#e0a21b"
    readonly property color poor: "#d23f3f"
    readonly property color plain: "#7a8288"
    function signs(text, colors) { return Array.from(text).map((sign, i) => ({ sign: sign, color: colors[i % colors.length] })) }
    readonly property var icons: {
        const three = [root.good, root.fair, root.poor], four = [root.good, root.fair, "#df7a2c", root.poor], five = [root.good, "#8fb63a", root.fair, "#df7a2c", root.poor], one = [root.plain], blue = ["#3079c4"]
        return [
            { id: 0, icons: root.signs("▲▶▼", three) }, { id: 1, icons: root.signs("▲▶▼", one) }, { id: 2, icons: root.signs("⚑⚑⚑", three) },
            { id: 3, icons: root.signs("●●●", three) }, { id: 4, icons: root.signs("◉◉◉", three) }, { id: 5, icons: root.signs("●▲◆", three) },
            { id: 6, icons: root.signs("✔❢✘", three) }, { id: 7, icons: root.signs("✓!✗", three) }, { id: 8, icons: root.signs("☺☹☹", [root.fair]) },
            { id: 9, icons: root.signs("★⯪☆", [root.fair]) }, { id: 10, icons: root.signs("▲▬▼", three) }, { id: 11, icons: root.signs("☺☹☹", three) },
            { id: 12, icons: root.signs("▲◥◢▼", four) }, { id: 13, icons: root.signs("▲◥◢▼", one) }, { id: 14, icons: root.signs("●●●●", [root.poor, "#e79a9a", "#a7adb1", "#31363b"]) },
            { id: 15, icons: root.signs("█▆▄▂", blue) }, { id: 16, icons: root.signs("●●●●", [root.good, root.fair, root.poor, "#31363b"]) },
            { id: 17, icons: root.signs("▲◥▶◢▼", five) }, { id: 18, icons: root.signs("▲◥▶◢▼", one) }, { id: 19, icons: root.signs("█▆▅▃▁", blue) },
            { id: 20, icons: root.signs("●◕◑◔○", one) }, { id: 21, icons: root.signs("■▣▤▢□", blue) }
        ]
    }

    readonly property var scales: [
        ["#f8696b", "#ffeb84", "#63be7b"], ["#63be7b", "#ffeb84", "#f8696b"], ["#f8696b", "#fcfcff", "#63be7b"], ["#63be7b", "#fcfcff", "#f8696b"], ["#f8696b", "#fcfcff", "#5a8ac6"], ["#5a8ac6", "#fcfcff", "#f8696b"],
        ["#f8696b", "#fcfcff"], ["#fcfcff", "#f8696b"], ["#63be7b", "#fcfcff"], ["#fcfcff", "#63be7b"], ["#63be7b", "#ffef9c"], ["#ffef9c", "#63be7b"]
    ]
    readonly property var bars: ["#638ec6", "#63c384", "#ff555a", "#ffb628", "#008aef", "#d6007b"]

    function scale(colors) {
        const types = colors.length > 2 ? ["least", "percentile", "most"] : ["least", "most"]
        return { kind: "scale", stops: types.map((type, i) => ({ type: type, value: type === "percentile" ? "50" : "", color: colors[i] })) }
    }
    function bar(color, gradient) { return { kind: "bar", stops: [{ type: "auto", value: "" }, { type: "auto", value: "" }], color: color, negative: "#ff0000", gradient: gradient, axis: 2, shown: true } }
    function iconSet(id) {
        const count = root.icons[id].icons.length
        return { kind: "icons", set: id, reversed: false, shown: true, stops: Array.from({ length: count }, (_, i) => ({ type: i === 0 ? "least" : "percent", value: i === 0 ? "" : String(Math.round(100 * i / count)) })) }
    }
    // A new one of a kind.
    function start(kind) {
        if (kind === "scale") return root.scale(root.scales[0])
        if (kind === "bar") return root.bar(root.bars[0], false)
        if (kind === "icons") return root.iconSet(3)
        return { kind: kind, operator: kind === "formula" ? 24 : 2, first: kind === "formula" ? "" : "0", second: "", date: 0, style: "Good" }
    }

    function describe(rule) {
        const plain = text => String(text ?? "").replace(/^"(.*)"$/, "$1")
        switch (rule.kind) {
        case "value": return root.operatorOf(rule.operator).says(plain(rule.first), plain(rule.second))
        case "formula": return "=" + rule.first
        case "date": return i18nc("rule about a date: today, last week…", "Date: %1", root.dates[rule.date])
        }
        return root.kinds.find(kind => kind.id === rule.kind).text
    }
}
