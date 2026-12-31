// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A combo's popup over a list too long to look through: a search above the
// rows narrows them as one types, Up and Down move through them from the
// field, and Return or a click picks one. Typing alone picks nothing.
Popup {
    id: popup

    // The rows, narrowed by the owner as `query` changes; their delegate calls picked(index).
    property alias model: list.model
    property alias delegate: list.delegate
    property alias placeholderText: search.placeholderText
    // Without it, a short list shows every row and has its keys.
    property bool searchable: true
    // The row current when it opens or the search is emptied, asked at that
    // moment: the owner's rows shift as the search narrows them.
    property var startRow: () => -1
    property string query: ""
    signal picked(int index)

    y: parent ? parent.height : 0
    padding: Kirigami.Units.largeSpacing
    height: popup.searchable ? Kirigami.Units.gridUnit * 20 : list.contentHeight + 2 * padding
    // Kept inside the window, moved up when the field is near its bottom.
    margins: Kirigami.Units.smallSpacing

    onAboutToShow: {
        search.text = ""
        list.currentIndex = popup.startRow()
        if (popup.searchable) search.forceActiveFocus()
        else list.forceActiveFocus()
    }

    // In a window of its own it has no size before.
    onOpened: list.positionViewAtIndex(Math.max(0, list.currentIndex), ListView.Center)

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        Kirigami.SearchField {
            id: search
            objectName: "popupSearch"
            visible: popup.searchable
            focusSequences: []
            Layout.fillWidth: true
            // The rows go to the edges of the popup, the field doesn't.
            Layout.topMargin: Math.max(0, Layout.leftMargin - popup.topPadding)
            Layout.leftMargin: Math.max(0, Math.round(Kirigami.Units.smallSpacing * 1.5) - popup.leftPadding)
            Layout.rightMargin: Layout.leftMargin
            // Picked on Return or a click, not when typing pauses, nor by the
            // clear button, which accepts the field whatever autoAccept says.
            autoAccept: false
            onTextChanged: {
                popup.query = text
                list.currentIndex = text === "" ? popup.startRow() : 0
                list.positionViewAtIndex(Math.max(0, list.currentIndex), ListView.Center)
            }
            Keys.onReturnPressed: popup.picked(list.currentIndex)
            Keys.onEnterPressed: popup.picked(list.currentIndex)
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onEscapePressed: popup.close()
        }

        ListView {
            id: list
            objectName: "popupList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            Kirigami.WheelHandler { target: list }
            Keys.onReturnPressed: popup.picked(list.currentIndex)
            Keys.onEscapePressed: popup.close()

            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: list.count === 0
                text: i18n("Nothing matches “%1”", popup.query.trim())
            }
        }
    }
}
