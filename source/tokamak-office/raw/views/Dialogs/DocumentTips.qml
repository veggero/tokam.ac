// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The small things LibreOffice asks for beside the document: what a link, a change or a mark is when the pointer
// is on it, the button of a cell that offers a list, and what such a cell is for.
Item {
    id: root

    required property Office.OfficeDocument document
    required property Office.DocumentView view
    property bool offers: false
    // What a cell is for is told just before the cell is the current one, and nothing of the cells after it.
    property var help: null
    property var next: null
    property var tip: null
    readonly property rect cell: root.view?.cell ?? Qt.rect(0, 0, 0, 0)

    Connections {
        target: root.document
        // By LibreOfficeKit's numbers for them.
        function onCallback(type, payload) {
            if (type === 37) root.offers = payload.split(",")[2]?.trim() === "1"
            else if (type === 51) { const said = JSON.parse(payload); root.next = said.title || said.content ? said : null }
            else if (type === 17) { root.help = root.next; root.next = null }
            else if (type === 71) { const said = JSON.parse(payload); root.tip = said.text ? said : null }
        }
    }

    Button {
        visible: root.offers && root.cell.width > 0
        x: Math.min(root.cell.x + root.cell.width + Kirigami.Units.smallSpacing, root.width - width)
        y: root.cell.y + (root.cell.height - height) / 2
        width: height
        height: Math.max(Kirigami.Units.iconSizes.small, Math.min(root.cell.height + 4, Kirigami.Units.gridUnit * 1.6))
        padding: 0
        focusPolicy: Qt.NoFocus
        icon { name: "arrow-down-symbolic"; width: Kirigami.Units.iconSizes.sizeForLabels; height: Kirigami.Units.iconSizes.sizeForLabels }
        display: AbstractButton.IconOnly
        text: i18nc("@action:button of a cell", "Choose from List")
        onClicked: root.document.run(".uno:DataSelect")
    }

    ToolTip {
        readonly property bool wanted: root.help !== null && root.cell.width > 0
        visible: wanted
        x: root.cell.x
        y: root.cell.y + root.cell.height + Kirigami.Units.smallSpacing
        closePolicy: Popup.NoAutoClose
        text: root.help ? [root.help.title, root.help.content].filter(t => t).join("\n") : ""
    }

    HoverHandler { id: pointer }
    ToolTip {
        readonly property var at: root.tip?.rectangle?.split(",").map(Number) ?? [0, 0, 0, 0]
        readonly property rect place: root.view ? root.view.toView(Qt.rect(at[0], at[1], at[2], at[3])) : Qt.rect(0, 0, 0, 0)
        // LibreOffice doesn't say when the pointer has left.
        readonly property bool wanted: root.tip !== null && pointer.hovered && pointer.point.position.x > place.x - 8 && pointer.point.position.x < place.x + place.width + 8
            && pointer.point.position.y > place.y - 8 && pointer.point.position.y < place.y + place.height + 8
        visible: wanted
        x: Math.round(place.x + (place.width - width) / 2)
        y: Math.round(place.y + place.height + Kirigami.Units.smallSpacing)
        text: root.tip?.text ?? ""
        delay: Kirigami.Units.toolTipDelay
    }
}
