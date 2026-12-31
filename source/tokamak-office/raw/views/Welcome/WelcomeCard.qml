// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A document or a template to start from: its first page on a card, its name
// and a line on it below.
FocusScope {
    id: root

    property string name
    property string line
    property url file
    property int kind: Office.OfficeDocument.Text
    property bool pinned: false
    // Its file cannot be reached.
    property bool gone: false
    property alias tip: tip.text
    property int pictureHeight: (root.parent as WelcomeCards)?.pictureHeight ?? Math.round(root.width * 0.72)
    // The arrows are on it.
    readonly property bool ringed: card.visualFocus

    signal clicked()
    // Asked for with the pointer, or with the Menu key.
    signal menuRequested(bool byPointer)

    // The first arrow on a card that is not ringed yet rings it where it is.
    function ring() { card.focusReason = Qt.TabFocusReason }

    implicitWidth: Kirigami.Units.gridUnit * 10
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        width: root.width
        spacing: 0

        Kirigami.AbstractCard {
            id: card
            objectName: "card"
            Layout.fillWidth: true
            Layout.preferredHeight: root.pictureHeight
            focus: true
            focusPolicy: Qt.StrongFocus
            showClickFeedback: true
            // A page of text stands on the card's lower edge.
            bottomPadding: picture.upright ? 1 : topPadding
            onClicked: root.clicked()
            Accessible.name: root.name
            Accessible.description: root.line
            Keys.onReturnPressed: root.clicked()
            Keys.onEnterPressed: root.clicked()
            Keys.onMenuPressed: root.menuRequested(false)
            contentItem: Office.DocumentPictureFrame {
                id: picture
                implicitHeight: card.availableHeight
                opacity: root.gone ? 0.4 : 1
                file: root.file
                kind: root.kind
            }
            // The style draws none on a card.
            Office.FocusFrame { shown: card.visualFocus }
            ToolTip {
                id: tip
                visible: card.hovered && text !== ""
                delay: Kirigami.Units.toolTipDelay
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.width
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            opacity: root.gone ? 0.6 : 1
            Kirigami.Icon {
                visible: root.pinned
                source: "window-pin"
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
            }
            Label {
                objectName: "cardName"
                Layout.fillWidth: true
                text: root.name
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
            }
        }
        Label {
            Layout.fillWidth: true
            text: root.line
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            elide: Text.ElideRight
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.menuRequested(true)
    }
}
