// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A document's footer: the toggles of its panels, each on the side its panel is
// on, and between them what the document is and how it is seen.
//   panels: the EditorPanels it opens and closes, the editor's unless told otherwise
//   leading: what comes first (Office.FooterTabs of sheets, of views)
//   the statuses: Office.FooterStatus { text: … }
//   views: [{ text, icon, tip }] at the end, with `currentView` and viewPicked(index)
// In a narrow window the toggles and the views keep only their icons, then the statuses go.
ToolBar {
    id: footer

    property Office.EditorPanels panels: Office.Editing.editor?.kindEditor?.panels ?? null
    default property alias statuses: statusRow.data
    property alias leading: leadingRow.data
    property bool zooms: true
    property alias fits: zoom.fits
    property var views: []
    property int currentView: -1
    signal viewPicked(int index)
    // For what `leading` holds, to give way too.
    readonly property bool compact: fit.level > 0

    position: ToolBar.Footer
    leftPadding: Kirigami.Units.largeSpacing
    rightPadding: Kirigami.Units.largeSpacing
    topPadding: 0
    bottomPadding: 0

    Office.WidthFit {
        id: fit
        levels: 2
        needed: leftToggles.implicitWidth + leadingRow.implicitWidth + (statusRow.visible ? statusRow.implicitWidth : 0)
                + (viewTabs.visible ? viewTabs.implicitWidth : 0) + (zoom.visible ? zoom.implicitWidth : 0) + rightToggles.implicitWidth
                + Kirigami.Units.largeSpacing * 6
        available: footer.availableWidth
    }

    component Toggles: Row {
        id: toggles
        property list<Office.EditorPanel> list
        spacing: Kirigami.Units.smallSpacing
        visible: toggles.list.length > 0
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        Repeater {
            model: toggles.list
            Office.FooterToggle {
                required property var modelData
                objectName: "toggle_" + modelData.name
                visible: modelData.inFooter
                text: modelData.text
                description: modelData.description
                icon.name: modelData.icon
                compact: footer.compact
                on: footer.panels.shows(modelData.name)
                onClicked: footer.panels.toggle(modelData.name)
            }
        }
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Toggles { id: leftToggles; list: footer.panels?.leftPanels ?? [] }
        RowLayout {
            id: leadingRow
            spacing: Kirigami.Units.smallSpacing
            visible: children.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: implicitWidth
        }
        // What is said of a document with sheets goes beside the zoom.
        Item { Layout.fillWidth: true; visible: leadingRow.visible }
        RowLayout {
            id: statusRow
            spacing: Kirigami.Units.largeSpacing * 1.5
            visible: fit.level < 2
            clip: true
            Layout.minimumWidth: 0
            Layout.fillWidth: true
            Layout.maximumWidth: implicitWidth
        }
        Item { Layout.fillWidth: true; visible: !leadingRow.visible }
        Office.FooterTabs {
            id: viewTabs
            visible: footer.views.length > 0
            Layout.fillHeight: true
            model: footer.views
            compact: footer.compact
            current: footer.currentView
            onActivated: (index) => footer.viewPicked(index)
        }
        Office.ZoomControl { id: zoom; visible: footer.zooms }
        Toggles { id: rightToggles; list: footer.panels?.rightPanels ?? [] }
    }
}
