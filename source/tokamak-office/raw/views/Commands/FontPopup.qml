// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A searchable list of every font family, each in its own face.
Office.SearchPopup {
    id: popup

    property string family
    signal familyPicked(string family)

    width: Math.max(parent?.width ?? 0, Kirigami.Units.gridUnit * 16)
    placeholderText: i18nc("@info:placeholder", "Search fonts")
    startRow: () => families.indexOf(popup.family)
    model: Office.FontFamilies { id: families; filter: popup.query }
    delegate: ItemDelegate {
        required property string name
        required property int index
        width: ListView.view.width
        implicitHeight: Kirigami.Units.gridUnit * 1.8
        text: name
        font.family: families.writesItsName(name) ? name : Kirigami.Theme.defaultFont.family
        highlighted: ListView.isCurrentItem
        onClicked: popup.picked(index)
    }
    onPicked: (index) => {
        const family = index >= 0 && index < families.count ? families.familyAt(index) : ""
        popup.close()
        if (family) popup.familyPicked(family)
    }
}
