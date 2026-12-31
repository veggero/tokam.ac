// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// A spin box that reads its number with a unit, "5 seconds", "8 px", and can be
// typed in. The desktop style takes each keystroke and writes the box again from
// its value: with the unit in it, "1" read "1 second" and the next digit went in
// after the word. While it is typed in it holds only the number; the unit comes
// back once the box has read what was typed, which it does as it loses focus.
SpinBox {
    id: box

    // Digits after the point: the value counts tenths with 1.
    property int decimals: 0
    // The box's text from the number as written and the amount it stands for.
    property var withUnit: (number, amount) => number

    readonly property int scale: Math.pow(10, decimals)
    property bool typing: false

    function written(value, locale) {
        // No thousands separator: it would read back as a decimal point in some
        // languages. A point other than the comma could not be typed back in.
        return (value / scale).toFixed(value % scale ? decimals : 0).replace(".", locale.decimalPoint === "," ? "," : ".")
    }
    function typed(text) {
        return Math.round(parseFloat(String(text).replace(",", ".")) * scale)
    }

    editable: true
    textFromValue: (value, locale) => typing ? written(value, locale) : withUnit(written(value, locale), value / scale)
    // Text with no number in it leaves the value as it was. One under the lowest is
    // taken only as the box loses focus or Enter is pressed: while typed it is on its
    // way to "0.5" or "05", and the typing would make it the lowest at its first digit.
    valueFromText: (text, locale) => {
        const number = typed(text)
        return isNaN(number) || (number < from && contentItem.activeFocus) ? value : number
    }
    // A point with no digit after it yet is on its way too: taken, "1.5" with its 5
    // rubbed out would be written again as "1", and the next digit typed made it 17.
    validator: RegularExpressionValidator {
        regularExpression: box.decimals > 0 ? new RegExp("\\d{0,6}([.,]\\d{1," + box.decimals + "})?") : /\d{0,6}/
    }

    function commit(event) {
        const number = typed(contentItem.text)
        const kept = isNaN(number) ? value : Math.max(from, Math.min(to, number))
        if (kept !== value) {
            value = kept
            valueModified()
        }
        // Written again as the value, "0" as the lowest, even where the value stays.
        typing = false
        typing = true
        // Qt reads the text again as the key is let go: by then it is the value's.
        event.accepted = false
    }
    Keys.onReturnPressed: (event) => commit(event)
    Keys.onEnterPressed: (event) => commit(event)

    // The box is as wide with or without its unit: as wide as its longest text,
    // which with a decimal is the one just under the highest ("599.9 seconds").
    TextMetrics {
        id: widest
        font: box.font
        text: { const longest = box.decimals > 0 ? box.to - 1 : box.to; return box.withUnit(box.written(longest, box.locale), longest / box.scale) }
    }
    Binding {
        target: box.contentItem
        property: "implicitWidth"
        value: Math.ceil(widest.width) + 2 + box.contentItem.leftPadding + box.contentItem.rightPadding
    }

    // The box writes its text again only with another value: here also as the typing begins and ends.
    Binding {
        target: box.contentItem
        property: "text"
        value: box.textFromValue(box.value, box.locale)
    }

    Connections {
        target: box.contentItem
        function onActiveFocusChanged() {
            if (box.contentItem.activeFocus) box.typing = true
            else Qt.callLater(() => box.typing = box.contentItem.activeFocus)
        }
    }
}
