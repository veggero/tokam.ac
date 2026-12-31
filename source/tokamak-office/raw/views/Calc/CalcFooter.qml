// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A workbook's footer: its sheets, and what the selected cells come to.
Office.EditorFooter {
    id: footer

    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property var known: [
        { name: "SUM", label: i18n("Sum"), text: value => i18nc("the sum of the selected cells", "Sum <b>%1</b>", value) },
        { name: "AVERAGE", label: i18n("Average"), text: value => i18nc("of the selected cells", "Average <b>%1</b>", value) },
        { name: "COUNT", label: i18n("Count of Filled Cells"), text: value => i18nc("how many of the selected cells are filled", "Count <b>%1</b>", value) },
        { name: "COUNTNUMS", label: i18n("Count of Numbers"), text: value => i18nc("how many of the selected cells are numbers", "Numbers <b>%1</b>", value) },
        { name: "MIN", label: i18n("Smallest"), text: value => i18nc("the smallest of the selected cells", "Min <b>%1</b>", value) },
        { name: "MAX", label: i18n("Largest"), text: value => i18nc("the largest of the selected cells", "Max <b>%1</b>", value) },
        { name: "PRODUCT", label: i18n("Product"), text: value => i18nc("of the selected cells", "Product <b>%1</b>", value) },
        { name: "STDEV", label: i18n("Standard Deviation"), text: value => i18nc("standard deviation of the selected cells", "Std. dev. <b>%1</b>", value) },
    ]
    Settings {
        id: kept
        category: "Calc"
        property string totals: "SUM,AVERAGE,COUNT"
    }
    readonly property var chosen: kept.totals.split(",")

    fits: [
        { text: i18nc("@action:inmenu zoom", "Selected Cells"), icon: "zoom-fit-selection", run: () => Office.Editing.editor.kindEditor.fit(true) },
        { text: i18nc("@action:inmenu zoom", "Everything"), icon: "zoom-fit-best", run: () => Office.Editing.editor.kindEditor.fit(false) },
    ]
    leading: Office.SheetTabs {
        id: tabs
        Layout.fillWidth: true
        Layout.fillHeight: true
    }

    Office.OfficeQuery {
        id: totals
        document: footer.document
        script: "calc.status"
        arguments: ({ functions: footer.chosen.filter(f => f !== "") })
        active: footer.document?.context !== "EditCell"
    }
    Connections {
        target: footer.document
        function onContentChanged() { settled.restart() }
    }
    Timer { id: settled; interval: 300; onTriggered: totals.refresh() }

    TextEdit {
        id: carrier
        visible: false
        function copyText(text) { carrier.text = text; carrier.selectAll(); carrier.copy() }
    }
    Office.OfficeCommand { id: size; document: footer.document; name: "RowColSelCount" }
    Office.FooterStatus {
        text: size.value ?? ""
        tip: i18n("What is selected, or found by the filter")
    }
    Repeater {
        model: footer.known.filter(f => footer.chosen.includes(f.name) && totals.value?.[f.name])
        Office.FooterStatus {
            id: total
            required property var modelData
            readonly property var said: totals.value?.[modelData.name]
            text: total.said ? modelData.text(total.said.text) : ""
            tip: copied.running ? i18n("Copied") : i18nc("%1 is a total, such as Sum", "%1: click to copy it, right-click to choose what is shown", modelData.label)
            clickable: true
            onClicked: {
                carrier.copyText(String(total.said.value))
                copied.restart()
            }
            Timer { id: copied; interval: 1500 }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: choices.above(total) }
        }
    }
    Office.MenuLoader {
        id: choices
        sourceComponent: Menu {
            Repeater {
                model: footer.known
                MenuItem {
                    required property var modelData
                    text: modelData.label
                    checkable: true
                    checked: footer.chosen.includes(modelData.name)
                    onTriggered: kept.totals = footer.known.map(f => f.name).filter(f => f === modelData.name ? !footer.chosen.includes(f) : footer.chosen.includes(f)).join(",")
                }
            }
        }
    }
}
