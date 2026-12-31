// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The formula selected, as words that LibreOffice Math draws while they are typed.
Office.CommandRow {
    id: row

    // The editor of the kind, which says with `formulaAsked` that one was just put in, and whose script it is.
    required property Item editor
    property string script: "writer"

    component Parts: Office.CommandMenuButton {
        id: parts
        // [what it reads as, the words it writes]
        property var model: []
        labelled: true
        popup: Menu {
            Repeater {
                model: parts.model
                MenuItem {
                    required property var modelData
                    text: modelData[0]
                    onTriggered: words.put(modelData[1])
                }
            }
        }
    }

    TextField {
        id: words
        objectName: "formulaField"
        implicitWidth: Kirigami.Units.gridUnit * 22
        font.family: "monospace"
        placeholderText: "{a} over {b} = sqrt{c}"
        Accessible.name: i18n("Formula")
        property string known: ""
        function put(text) {
            words.insert(words.cursorPosition, (words.cursorPosition > 0 ? " " : "") + text)
            words.send()
            words.forceActiveFocus()
        }
        function send() {
            words.known = words.text
            row.editor.document.call(row.script + ".setFormula", { text: words.text, title: i18nc("@action:undo", "Formula") })
        }
        onTextEdited: sending.restart()
        Timer { id: sending; interval: 150; onTriggered: words.send() }
        onAccepted: { words.send(); row.editor.view.forceActiveFocus() }
        Keys.onEscapePressed: row.editor.view.forceActiveFocus()
        Office.OfficeQuery {
            document: row.editor.document
            script: row.script + ".readFormula"
            active: words.visible
            onValueChanged: if (value && !words.activeFocus) words.text = words.known = value.formula
        }
        // Just put in: it is written at once.
        readonly property bool asked: words.visible && words.known !== "" && row.editor.formulaAsked
        onAskedChanged: if (words.asked) Qt.callLater(() => { row.editor.formulaAsked = false; words.forceActiveFocus(); words.selectAll() })
    }
    Office.CommandSeparator {}
    Parts {
        label: i18nc("@action:button of a formula", "Structures")
        iconName: "sqrt"
        model: [[i18n("Fraction"), "{a} over {b}"], [i18n("Square Root"), "sqrt{x}"], [i18n("Root"), "nroot{n}{x}"], [i18n("Power"), "x^{n}"], [i18n("Index"), "x_{i}"], [i18n("Parentheses"), "left( {x} right)"], [i18n("Brackets"), "left[ {x} right]"],
            [i18n("Absolute Value"), "abs{x}"], [i18n("Matrix"), "left[ matrix{a # b ## c # d} right]"], [i18n("Cases"), "left lbrace stack{a # b} right none"], [i18n("Text"), "\"text\""]]
    }
    Parts {
        label: i18nc("@action:button of a formula", "Sums")
        iconName: "office-sum"
        model: [[i18n("Sum"), "sum from{i=1} to{n} x_i"], [i18n("Product"), "prod from{i=1} to{n} x_i"], [i18n("Integral"), "int from{a} to{b} f(x) dx"], [i18n("Double Integral"), "iint f(x, y) dx dy"], [i18n("Limit"), "lim from{x -> infinity} f(x)"],
            [i18n("Derivative"), "{d f} over {d x}"], [i18n("Partial Derivative"), "{partial f} over {partial x}"]]
    }
    Parts {
        label: i18nc("@action:button of a formula", "Operators")
        iconName: "mathmode"
        model: [["±", "+-"], ["×", "times"], ["·", "cdot"], ["÷", "div"], ["≠", "<>"], ["≤", "<="], ["≥", ">="], ["≈", "approx"], ["≡", "equiv"], ["∝", "prop"], ["→", "toward"], ["⇒", "drarrow"], ["⇔", "dlrarrow"], ["∈", "in"], ["∉", "notin"], ["⊂", "subset"], ["∪", "union"], ["∩", "intersection"], ["∀", "forall"], ["∃", "exists"], ["∞", "infinity"], ["∂", "partial"], ["∇", "nabla"]]
    }
    Parts {
        label: i18nc("@action:button of a formula", "Greek")
        iconName: "draw-text"
        model: ["alpha", "beta", "gamma", "delta", "varepsilon", "zeta", "eta", "theta", "lambda", "mu", "nu", "xi", "pi", "rho", "sigma", "tau", "varphi", "chi", "psi", "omega", "GAMMA", "DELTA", "THETA", "LAMBDA", "PI", "SIGMA", "PHI", "PSI", "OMEGA"]
            .map((name, i) => ["αβγδεζηθλμνξπρστφχψωΓΔΘΛΠΣΦΨΩ"[i] + "  " + name.toLowerCase().replace("var", ""), "%" + name])
    }
    Office.CommandSeparator {}
    Office.WrapButton { property bool shown: row.script === "writer" }
    Office.CommandButton { property bool shown: row.script === "writer"; command: "InsertCaptionDialog"; labelled: true; label: i18n("Caption") }
    Office.ArrangeButton { property bool shown: row.script !== "writer" }
    Office.AlignButton { property bool shown: row.script !== "writer" }
}
