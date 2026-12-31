// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// All the slides as small pictures, to go to one of them.
FocusScope {
    id: root

    required property Item presenter
    readonly property Office.SlideShow show: root.presenter.show
    focus: true
    Component.onCompleted: grid.forceActiveFocus()
    // What the list has no use for is the show's; its arrow keys are not, at its ends neither.
    Keys.onPressed: (event) => event.accepted = [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key) || root.presenter.key(event)

    Office.ShowDeck {
        id: thumbs
        document: root.presenter.document
        room: Qt.size(Math.round(grid.pictureWidth * Screen.devicePixelRatio), Math.round(grid.pictureWidth * Screen.devicePixelRatio))
        Component.onCompleted: load()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing
        RowLayout {
            Kirigami.Heading { text: i18n("Go to Slide"); level: 2; Layout.fillWidth: true }
            Office.TipToolButton { icon.name: "window-close"; text: i18n("Close"); display: AbstractButton.IconOnly; onClicked: root.presenter.listing = false }
        }
        Office.SteadyScrollView {
            focus: true
            Layout.fillWidth: true
            Layout.fillHeight: true
            GridView {
                id: grid
                focus: true
                clip: true
                readonly property int columns: Math.max(1, Math.floor(width / (Kirigami.Units.gridUnit * 13)))
                readonly property int pictureWidth: Math.floor(width / columns) - Kirigami.Units.largeSpacing * 2
                cellWidth: Math.floor(width / columns)
                cellHeight: Math.round(pictureWidth / thumbs.aspect) + Kirigami.Units.gridUnit * 2.4
                model: thumbs.slides
                // Without this it would start on the first.
                onCountChanged: currentIndex = Math.max(0, root.show.index)
                highlightMoveDuration: 0
                highlightFollowsCurrentItem: true
                keyNavigationEnabled: true
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) grid.go(grid.currentIndex)
                    else if (event.key === Qt.Key_Home) grid.currentIndex = 0
                    else if (event.key === Qt.Key_End) grid.currentIndex = grid.count - 1
                    else if (event.key === Qt.Key_PageDown) grid.currentIndex = Math.min(grid.count - 1, grid.currentIndex + grid.columns)
                    else if (event.key === Qt.Key_PageUp) grid.currentIndex = Math.max(0, grid.currentIndex - grid.columns)
                    else return
                    event.accepted = true
                }
                function go(index) {
                    root.presenter.listing = false
                    root.show.goTo(index)
                }
                delegate: ItemDelegate {
                    id: entry
                    required property int index
                    required property var modelData
                    width: grid.cellWidth
                    height: grid.cellHeight
                    highlighted: grid.currentIndex === index
                    Accessible.name: i18nc("@info a slide's number and title", "Slide %1, %2", entry.index + 1, entry.modelData.title || entry.modelData.name)
                    onClicked: grid.go(entry.index)
                    contentItem: ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(width / thumbs.aspect)
                            color: "white"
                            opacity: entry.modelData.hidden ? 0.45 : 1
                            Office.SlideCanvas { anchors.fill: parent; play: Office.SlidePlay { deck: thumbs; index: entry.index } }
                            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25) }
                        }
                        RowLayout {
                            spacing: Kirigami.Units.smallSpacing
                            Label { text: entry.index + 1; font.weight: entry.index === root.show.index ? Font.Bold : Font.Normal; color: entry.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
                            Label { text: entry.modelData.title || entry.modelData.name; elide: Text.ElideRight; opacity: 0.8; Layout.fillWidth: true; color: entry.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
                            Kirigami.Icon { visible: entry.modelData.hidden; source: "view-hidden"; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
                        }
                    }
                }
            }
        }
    }
}
