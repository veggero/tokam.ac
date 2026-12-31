// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The pages of a dialog, each made when it is first shown.
ColumnLayout {
    id: root

    required property Office.DialogControl control
    // Off where the window has the tabs somewhere else.
    property bool barShown: true
    readonly property var tabs: root.control.values.tabs ?? []
    spacing: Kirigami.Units.largeSpacing

    Loader {
        active: root.barShown && root.tabs.length > 1
        visible: active
        Layout.fillWidth: true
        sourceComponent: Office.DialogTabBar { pages: root.control }
    }
    Item {
        id: pages
        Layout.fillWidth: true
        Layout.fillHeight: true
        implicitWidth: { let w = 0; for (let i = 0; i < made.count; ++i) w = Math.max(w, made.itemAt(i)?.implicitWidth ?? 0); return w }
        implicitHeight: { let h = 0; for (let i = 0; i < made.count; ++i) h = Math.max(h, made.itemAt(i)?.implicitHeight ?? 0); return h }
        Repeater {
            id: made
            model: root.control.parts
            Loader {
                id: page
                required property Office.DialogControl part
                required property int index
                readonly property bool shown: index === root.control.page
                property bool seen: false
                onShownChanged: if (shown) seen = true
                Component.onCompleted: if (shown) seen = true
                // Not stretched where nothing in it wants the room.
                width: part.growsDown ? pages.width : Math.min(pages.width, Math.max(implicitWidth, Kirigami.Units.gridUnit * 36))
                height: part.growsDown ? pages.height : Math.min(pages.height, implicitHeight)
                visible: shown
                active: seen
                sourceComponent: Component { Office.DialogItem { control: page.part } }
            }
        }
    }
}
