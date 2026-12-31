// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.components as Components
import Office as Office

// A comment and its replies on a card, with a field to answer in while it is the current one.
Item {
    id: card

    required property var thread
    required property Office.CommentThreads comments
    property bool current: false
    signal taken()
    function edit() { own.editing = true }

    implicitHeight: column.implicitHeight + Kirigami.Units.largeSpacing * 1.5
    opacity: card.thread.resolved && !card.current ? 0.6 : 1

    Office.FloatingSurface {
        anchors.fill: parent
        lifted: card.current
        border.color: card.current ? Kirigami.Theme.highlightColor : outline
    }
    TapHandler { onTapped: card.taken() }
    HoverHandler { id: hover }

    component Said: ColumnLayout {
        id: said
        required property var modelData
        property bool first: false
        property bool editing: false
        spacing: Kirigami.Units.smallSpacing / 2
        Layout.fillWidth: true
        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Components.Avatar {
                name: said.modelData.author
                implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.2)
                implicitHeight: implicitWidth
            }
            Label { text: said.modelData.author || i18n("Unknown author"); font.weight: Font.DemiBold; elide: Text.ElideRight; Layout.fillWidth: true }
            Office.MutedLabel {
                readonly property date time: said.modelData.time
                visible: !isNaN(time) && !more.visible
                font: Kirigami.Theme.smallFont
                text: {
                    const now = new Date(), days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(time.getFullYear(), time.getMonth(), time.getDate())) / 86400000)
                    return days === 0 ? time.toLocaleTimeString(Qt.locale(), Locale.ShortFormat) : days === 1 ? i18n("Yesterday") : time.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
                }
            }
            Office.MiniButton {
                id: more
                visible: hover.hovered || card.current || menu.shown
                icon.name: "overflow-menu"
                tip: i18n("Comment")
                onClicked: menu.load().popup(more, 0, more.height)
                Office.MenuLoader {
                    id: menu
                    sourceComponent: Menu {
                        MenuItem { text: i18nc("@action:inmenu", "Edit"); icon.name: "document-edit"; onTriggered: said.editing = true }
                        MenuItem { visible: said.first && card.comments.texts; height: visible ? implicitHeight : 0; text: card.thread.resolved ? i18nc("@action:inmenu", "Unresolve") : i18nc("@action:inmenu", "Resolve"); icon.name: "dialog-ok-apply"; onTriggered: card.comments.resolve(card.thread.id) }
                        MenuSeparator {}
                        MenuItem { text: i18nc("@action:inmenu", "Delete"); icon.name: "edit-delete"; onTriggered: said.first && card.thread.replies.length ? card.comments.removeThread(card.thread.id) : card.comments.remove(said.modelData.id) }
                    }
                }
            }
        }
        Label {
            visible: !said.editing
            text: said.modelData.text
            textFormat: Text.StyledText
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Loader {
            active: said.editing
            visible: active
            Layout.fillWidth: true
            sourceComponent: Office.CommentField {
                text: card.comments.plain(said.modelData.text)
                // Once it is in the window, and the menu it was asked for in isn't.
                Component.onCompleted: Qt.callLater(take)
                onGiven: (text) => { if (text !== "") card.comments.edit(said.modelData.id, text); said.editing = false }
                onGivenUp: said.editing = false
            }
        }
    }

    ColumnLayout {
        id: column
        x: Kirigami.Units.largeSpacing
        y: Math.round(Kirigami.Units.largeSpacing * 0.75)
        width: parent.width - x * 2
        spacing: Kirigami.Units.smallSpacing * 1.5
        Said { id: own; modelData: card.thread; first: true }
        Repeater {
            model: card.thread.replies
            ColumnLayout {
                id: reply
                required property var modelData
                spacing: column.spacing
                Kirigami.Separator { Layout.fillWidth: true }
                Said { modelData: reply.modelData }
            }
        }
        Loader {
            active: card.current && card.comments.replies
            visible: active
            Layout.fillWidth: true
            sourceComponent: Office.CommentField {
                placeholderText: i18n("Reply")
                onGiven: (text) => { if (text !== "") card.comments.reply(card.thread.id, text); clear() }
                onGivenUp: Office.Editing.view?.forceActiveFocus()
            }
        }
    }
}
