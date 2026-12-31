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
    Office.PageStack {
        id: pages
        Layout.fillWidth: true
        Layout.fillHeight: true
        implicitWidth: { let w = 0; for (let i = 0; i < made.count; ++i) w = Math.max(w, made.itemAt(i)?.implicitWidth ?? 0); return w }
        implicitHeight: { let h = 0; for (let i = 0; i < made.count; ++i) h = Math.max(h, made.itemAt(i)?.implicitHeight ?? 0); return h }
    }
    Item {
        visible: false
        Repeater {
            id: made
            model: root.control.parts
            Item {
                id: page
                required property Office.DialogControl part
                required property int index
                readonly property bool shown: index === root.control.page
                onShownChanged: page.follow()
                Component.onCompleted: page.follow()
                function follow() {
                    if (!page.shown) return
                    content.active = true
                    pages.show(page, page.index)
                }
                implicitWidth: content.implicitWidth
                implicitHeight: content.implicitHeight
                Loader {
                    id: content
                    // Not stretched where nothing in it wants the room.
                    width: page.part.growsDown ? page.width : Math.min(page.width, Math.max(implicitWidth, Kirigami.Units.gridUnit * 36))
                    height: page.part.growsDown ? page.height : Math.min(page.height, implicitHeight)
                    active: false
                    sourceComponent: Component { Office.DialogItem { control: page.part } }
                }
            }
        }
    }
}
