// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The size of the text selected, in points: typed, or moved along the usual sizes.
Office.UnitSpinBox {
    id: box

    property Office.OfficeDocument document: Office.Editing.document
    readonly property real size: parseFloat(status.value) || 0
    readonly property var sizes: [6, 7, 8, 9, 10, 10.5, 11, 12, 13, 14, 16, 18, 20, 22, 24, 28, 32, 36, 40, 44, 48, 54, 60, 66, 72, 80, 88, 96]
    Office.OfficeCommand { id: status; document: box.document; name: "FontHeight" }

    function ask(size) { status.trigger({ "FontHeight.Height": { type: "float", value: size } }) }

    decimals: 1
    from: 10
    to: 9999
    withUnit: (number, amount) => amount > 1 ? i18nc("a font size in points", "%1 pt", number) : ""
    implicitWidth: Kirigami.Units.gridUnit * 4.6
    focusPolicy: Qt.TabFocus
    Accessible.name: i18n("Font size")
    ToolTip.text: i18n("Font size")
    ToolTip.visible: hovered
    ToolTip.delay: Kirigami.Units.toolTipDelay
    value: Math.round(box.size * 10)
    onSizeChanged: value = Qt.binding(() => Math.round(box.size * 10))
    // The arrows go to the next of the usual sizes rather than a tenth away.
    function next(up) {
        const size = up ? box.sizes.find(s => s > box.size + 0.05) : box.sizes.filter(s => s < box.size - 0.05).pop()
        if (size) box.ask(size)
    }
    onValueModified: {
        const wanted = value / 10
        if (Math.abs(wanted - box.size) < 0.15 && !typing) box.next(wanted > box.size)
        else box.ask(wanted)
    }
    Keys.onUpPressed: box.next(true)
    Keys.onDownPressed: box.next(false)
    Keys.onEscapePressed: Office.Editing.view?.forceActiveFocus()
    Keys.onReleased: (event) => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) Office.Editing.view?.forceActiveFocus() }
}
