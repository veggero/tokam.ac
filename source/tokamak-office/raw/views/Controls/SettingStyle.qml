// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick
import org.kde.kirigami as Kirigami

// How the settings of the panels and the dialogs are laid out. How they look is the style's.
QtObject {
    // A row of settings, as tall as what the style puts in one.
    readonly property int fieldHeight: Math.round(Kirigami.Units.gridUnit * 1.75)
    readonly property int labelWidth: Math.round(Kirigami.Units.gridUnit * 4.9)
    readonly property int columnGap: Kirigami.Units.largeSpacing
    readonly property int rowGap: Math.round(Kirigami.Units.smallSpacing * 1.5)
    // Between a name and the value under it, and a row and what goes under it.
    readonly property int nameGap: Math.round(Kirigami.Units.smallSpacing * 0.5)
    // From the edges of a panel to what is in it.
    readonly property int panelMargin: Kirigami.Units.smallSpacing * 3

    // From the edges of a dialog to what is in it. The name of a group has room of its own over it.
    readonly property int dialogEdge: Kirigami.Units.largeSpacing * 2
    readonly property int dialogNameEdge: Kirigami.Units.smallSpacing
    // Whether the first thing in a part of a dialog is the name of a group.
    function startsNamed(control) {
        if (!control || control.type === "tabcontrol") return false
        return control.type === "frame" ? control.children.length > 1 && control.children[0].type === "fixedtext" && control.children[0].visible : startsNamed(control.children.find(c => c.visible))
    }

    // The panel an item sits in, whose name column it lines up with; null outside one.
    function panelOf(item) {
        for (let p = item ? item.parent : null; p; p = p.parent) if (p.settingLabelColumnWidth !== undefined) return p
        return null
    }
}
