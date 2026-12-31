// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The font of what is selected: a field that opens a searchable list of every
// family, each in its own face.
ComboBox {
    id: combo

    property Office.OfficeDocument document: Office.Editing.document
    readonly property string family: status.value ?? ""
    Office.OfficeCommand { id: status; document: combo.document; name: "CharFontName" }

    implicitWidth: Kirigami.Units.gridUnit * 9
    wheelEnabled: false
    focusPolicy: Qt.TabFocus
    Accessible.name: i18n("Font")
    ToolTip.text: i18n("Font")
    ToolTip.visible: hovered && !popup.visible
    ToolTip.delay: Kirigami.Units.toolTipDelay
    // One row, what the field shows: the families live in the popup's own model.
    model: [combo.family]
    currentIndex: 0
    displayText: combo.family
    font.family: combo.family || Kirigami.Theme.defaultFont.family

    popup: Office.FontPopup {
        family: combo.family
        onFamilyPicked: (family) => {
            status.trigger({ "CharFontName.FamilyName": family })
            Office.Editing.view?.forceActiveFocus()
        }
    }
}
