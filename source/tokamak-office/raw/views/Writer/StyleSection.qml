// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The styles of a text, each written as it looks; the one at the caret is lit.
Office.PanelSection {
    id: section

    required property Item writer
    readonly property Office.OfficeDocument document: section.writer.document
    property string family: "ParagraphStyles"
    property bool all: false
    readonly property var families: [
        { id: "ParagraphStyles", text: i18nc("@title:group", "Paragraph Style"), icon: "office-paragraph" },
        { id: "CharacterStyles", text: i18nc("@title:group", "Character Style"), icon: "draw-text" },
        { id: "NumberingStyles", text: i18nc("@title:group", "List Style"), icon: "format-list-ordered" },
        { id: "PageStyles", text: i18nc("@title:group", "Page Style"), icon: "office-page-setup" },
        { id: "FrameStyles", text: i18nc("@title:group", "Frame Style"), icon: "insert-text-frame" },
        { id: "TableStyles", text: i18nc("@title:group", "Table Style"), icon: "table" }
    ]
    readonly property string current: {
        const place = section.writer.place
        switch (section.family) {
        case "ParagraphStyles": return place.style ?? ""
        case "CharacterStyles": return place.characterStyle ?? ""
        case "NumberingStyles": return place.listStyle ?? ""
        case "PageStyles": return place.page?.style ?? ""
        }
        return ""
    }

    title: section.families.find(f => f.id === section.family).text
    name: "writer.styles"

    Office.OfficeQuery {
        id: styles
        document: section.document
        script: "writer.styles"
        arguments: ({ family: section.family, all: section.all })
        follows: Office.OfficeQuery.Content
        active: section.visible && section.expanded
    }
    readonly property var list: styles.value ?? []

    Office.StyleActions {
        id: actions
        family: section.family
        styles: section.list
        onChanged: { styles.refresh(); section.writer.refresh() }
    }

    buttons: [
        Office.MiniButton { icon.name: "list-add"; tip: i18n("New Style from Selection…"); onClicked: actions.askNew() },
        Office.MiniButton { id: more; icon.name: "overflow-menu"; tip: i18n("Kinds of styles"); onClicked: familyMenu.load().popup(more, 0, more.height) }
    ]

    Office.MenuLoader {
        id: familyMenu
        sourceComponent: Menu {
            Repeater {
                model: section.families
                Office.CheckEntry {
                    required property var modelData
                    text: modelData.text
                    icon.name: modelData.icon
                    on: section.family === modelData.id
                    onTriggered: section.family = modelData.id
                }
            }
            MenuSeparator {}
            Office.CheckEntry { text: i18n("Show All Styles"); on: section.all; onTriggered: section.all = !on }
        }
    }

    ListView {
        id: list
        objectName: "styleList"
        Layout.fillWidth: true
        Layout.leftMargin: -Office.SettingStyle.panelMargin
        Layout.rightMargin: -Office.SettingStyle.panelMargin
        Layout.preferredHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 18)
        clip: true
        model: section.list
        reuseItems: true
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: section.list.findIndex(style => style.name === section.current)
        onCurrentIndexChanged: if (!activeFocus) positionViewAtIndex(currentIndex, ListView.Contain)
        Accessible.role: Accessible.List
        Accessible.name: section.title
        Keys.onReturnPressed: if (currentIndex >= 0) actions.change("apply", section.list[currentIndex].name)
        ScrollBar.vertical: ScrollBar { id: bar; policy: list.contentHeight > list.height + 1 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
        // At its ends the panel goes on.
        Kirigami.WheelHandler { target: list; blockTargetWheel: false }

        delegate: ItemDelegate {
            id: row
            required property int index
            required property var modelData
            readonly property color ink: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
            width: list.width - (bar.visible ? bar.width : 0)
            highlighted: row.modelData.name === section.current
            text: row.modelData.text
            onClicked: actions.change("apply", row.modelData.name)
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: actions.openFor(row.modelData) }
            contentItem: Label {
                text: row.text
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                font.family: row.modelData.font || Kirigami.Theme.defaultFont.family
                // Larger ones are larger, but all are read in one list.
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * Math.max(0.9, Math.min(1.6, row.modelData.height ? 0.55 + row.modelData.height / 24 : 1))
                font.weight: row.modelData.weight > 110 ? Font.Bold : Font.Normal
                font.italic: row.modelData.italic ?? false
                color: {
                    const own = row.modelData.color ?? -1
                    if (own < 0 || row.highlighted) return row.ink
                    const color = Qt.color("#" + own.toString(16).padStart(6, "0"))
                    // Its own colour, where it can be read on the panel.
                    return Math.abs(color.hslLightness - Kirigami.Theme.backgroundColor.hslLightness) > 0.35 ? color : row.ink
                }
            }
        }
    }
}
