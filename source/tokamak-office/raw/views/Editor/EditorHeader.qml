// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The window's one tool bar: File, the tabs of commands, and what is wanted
// whatever tab shows.
ToolBar {
    id: header

    // [{ id, text }], the ones of what is selected at the end with `contextual`.
    property var tabs: []
    property string currentTab
    property bool commandsShown: true
    property alias trailing: trailing.data
    signal tabPicked(string id)
    signal fileMenuRequested(Item button)
    signal findRequested(Item field)

    // Where there is little room the field shows only while it is used.
    property bool finding: false
    function openFileMenu() { fileButton.clicked() }
    function startFind() {
        header.finding = true
        find.forceActiveFocus(Qt.ShortcutFocusReason)
    }
    // In a narrow window the buttons at the ends keep only their icons, then the field does.
    readonly property int buttonDisplay: fit.level > 0 ? AbstractButton.IconOnly : AbstractButton.TextBesideIcon
    // Told only once all is laid out: before, the field would be counted in where it has gone already.
    onImplicitContentWidthChanged: fit.needed = header.implicitContentWidth - (find.visible ? find.Layout.preferredWidth - find.Layout.minimumWidth : 0)
    Office.WidthFit {
        id: fit
        available: header.availableWidth
        levels: 2
    }
    // What brings the others to the height of the words of the tabs, which reach down to the commands.
    readonly property real rise: Kirigami.Units.smallSpacing / 4

    Kirigami.Theme.colorSet: Kirigami.Theme.Header
    Kirigami.Theme.inherit: false
    leftPadding: Kirigami.Units.smallSpacing * 2
    rightPadding: Kirigami.Units.smallSpacing * 2
    topPadding: Kirigami.Units.smallSpacing
    bottomPadding: 0

    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing

        ToolButton {
            id: fileButton
            objectName: "fileButton"
            text: i18nc("@action:button the menu of the document's file", "File")
            icon.name: "application-menu"
            display: header.buttonDisplay
            focusPolicy: Qt.TabFocus
            Layout.bottomMargin: header.rise
            onClicked: header.fileMenuRequested(fileButton)
        }

        TabBar {
            id: bar
            objectName: "commandTabs"
            // The tab shown is one with the commands under it, which have the window's colours.
            Kirigami.Theme.colorSet: Kirigami.Theme.Window
            Kirigami.Theme.inherit: false
            Layout.alignment: Qt.AlignBottom
            Layout.fillWidth: true
            Layout.maximumWidth: implicitWidth
            // The field gives its room first; at last, those that do not fit are scrolled to.
            Layout.minimumWidth: fit.level < fit.levels ? implicitWidth : 0
            clip: width < implicitWidth
            // A list does not go back by itself to the one it shows when its width changes.
            onWidthChanged: Qt.callLater(() => {
                const list = bar.contentItem, tab = bar.currentItem
                if (tab) list.contentX = Math.min(Math.max(list.contentX, tab.x + tab.width - bar.width), tab.x)
            })
            currentIndex: header.tabs.findIndex(t => t.id === header.currentTab)
            focusPolicy: Qt.TabFocus
            Repeater {
                model: header.tabs
                TabButton {
                    required property var modelData
                    text: modelData.text
                    width: implicitWidth
                    focusPolicy: Qt.TabFocus
                    onClicked: header.tabPicked(modelData.id)
                    // A click on the tab shown folds its commands away, and back.
                    TapHandler { onDoubleTapped: header.commandsShown = !header.commandsShown }
                }
            }
        }

        Office.SidewaysWheel { target: bar.contentItem }

        Item { Layout.fillWidth: true }

        ToolButton {
            visible: !find.visible
            Layout.bottomMargin: header.rise
            icon.name: "search"
            display: AbstractButton.IconOnly
            text: i18n("Find a command")
            ToolTip.text: text
            ToolTip.visible: hovered
            ToolTip.delay: Kirigami.Units.toolTipDelay
            onClicked: header.startFind()
        }
        Kirigami.SearchField {
            id: find
            visible: fit.level < 2 || header.finding
            objectName: "findCommand"
            placeholderText: i18n("Find a command")
            Layout.preferredWidth: Kirigami.Units.gridUnit * 11
            Layout.minimumWidth: Kirigami.Units.gridUnit * (header.finding ? 11 : 5)
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 11
            Layout.bottomMargin: header.rise
            focusSequences: []
            onActiveFocusChanged: if (activeFocus) header.findRequested(find)
        }
        Office.CommandButton { command: "Undo"; Layout.bottomMargin: header.rise; tip: Office.Keymap.tip(i18n("Undo"), "edit.undo") }
        Office.CommandButton { command: "Redo"; Layout.bottomMargin: header.rise; tip: Office.Keymap.tip(i18n("Redo"), "edit.redo") }
        RowLayout {
            id: trailing
            Layout.bottomMargin: header.rise
            spacing: Kirigami.Units.smallSpacing
        }
    }
}
