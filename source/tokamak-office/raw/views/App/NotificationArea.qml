// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office
import org.kde.kirigami as Kirigami

// What AppNotifier's list looks like on screen: messages across the head of
// what they are about, which goes down to make room, so they never cover it.
// Each folds open and folds away once dismissed. Past a few, the newest stay
// and the older ones fold into one that shows them all or dismisses them all.
Column {
    id: root

    // Something with showPassiveNotification(text, timeout), which takes the transient ones.
    property var passiveHost: null
    // Only the messages posted after the one with this id: an area over a
    // screen that came up later shows what happened while it was up.
    property int since: 0
    // Whether the transient ones are another area's to show.
    property bool leavesTransient: false
    readonly property var allMessages: Office.AppNotifier.messages
    readonly property var shownMessages: root.allMessages.filter(m => m.id > root.since
        && !(m.transient && (root.passiveHost || root.leavesTransient)))
    // Messages on screen, the ones still folding away included.
    readonly property bool hasMessages: entries.count > 0 || root.held > 0

    // How many show at once, the newest; the rest wait behind the line above them.
    property int limit: 2
    property bool showsAll: false
    readonly property var listed: root.showsAll ? root.shownMessages : root.shownMessages.slice(-root.limit)
    readonly property int held: root.shownMessages.length - root.listed.length
    // Back to the few once there are no more than those.
    onShownMessagesChanged: if (root.shownMessages.length <= root.limit) root.showsAll = false

    function dismissAll() {
        for (const m of root.shownMessages) Office.AppNotifier.dismiss(m.id)
        root.showsAll = false
    }

    Office.PresenceModel { id: entries }
    function syncEntries() {
        entries.sync(root.listed.map(m => ({
            key: String(m.id), messageId: m.id, severity: m.severity, title: m.title, detail: m.detail || "",
            isTransient: !!m.transient, actionsText: JSON.stringify(m.actions) })))
    }
    onListedChanged: root.syncEntries()

    // Its details under its title, which alone leaves its reason or advice unsaid. One
    // with a button takes it along, and stays to be acted on until it times out.
    function showPassively(message) {
        const text = message.detail ? message.title + "\n" + message.detail : message.title
        if (message.actions.length > 0) {
            root.passiveHost.showPassiveNotification(text, Office.AppNotifier.actionTimeout, message.actions[0].text,
                                                     () => Office.AppNotifier.invokeAction(message.id, 0))
            return
        }
        root.passiveHost.showPassiveNotification(text, Office.AppNotifier.infoTimeout)
        Office.AppNotifier.dismiss(message.id)
    }

    function flushTransient() {
        if (!root.passiveHost) return
        for (let m of root.allMessages) if (m.transient) root.showPassively(m)
    }

    Component.onCompleted: {
        root.syncEntries()
        Qt.callLater(root.flushTransient)
    }

    Connections {
        target: Office.AppNotifier
        function onPosted(id) {
            // Not among the messages when another document's, out of the window while it is.
            const shown = Office.AppNotifier.messages.find(m => m.id === id)
            if (shown?.transient && root.passiveHost) root.showPassively(shown)
        }
    }

    component Message: Kirigami.InlineMessage {
        width: root.width
        visible: true
        position: Kirigami.InlineMessage.Position.Header
    }

    // The older ones, counted, where they would be.
    Message {
        objectName: "notificationsHeld"
        visible: root.shownMessages.length > root.limit
        text: root.showsAll ? i18np("%1 message", "%1 messages", root.shownMessages.length)
                            : i18np("%1 earlier message", "%1 earlier messages", root.held)
        actions: [
            Kirigami.Action {
                objectName: "notificationsShowAll"
                text: root.showsAll ? i18n("Show Fewer") : i18n("Show All")
                icon.name: root.showsAll ? "arrow-up" : "arrow-down"
                onTriggered: root.showsAll = !root.showsAll
            },
            Kirigami.Action {
                objectName: "notificationsDismissAll"
                text: i18n("Dismiss All")
                icon.name: "edit-clear-all"
                onTriggered: root.dismissAll()
            }
        ]
    }

    Repeater {
        model: entries

        Item {
            id: slot
            required property int uid
            required property bool leaving
            required property int messageId
            required property int severity
            required property string title
            required property string detail
            required property bool isTransient
            required property string actionsText

            // 0 folded away, 1 in place.
            property real presence: 0
            Component.onCompleted: slot.presence = Qt.binding(() => slot.leaving ? 0 : 1)
            Behavior on presence {
                NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Office.Motion.easing(!slot.leaving) }
            }
            // Away, however it got there (see PresenceModel).
            readonly property bool gone: slot.leaving && slot.presence <= 0
            onGoneChanged: if (slot.gone) entries.drop(slot.uid)

            width: root.width
            height: message.implicitHeight * slot.presence
            clip: slot.presence < 1
            opacity: slot.presence
            enabled: !slot.leaving

            Message {
                id: message
                objectName: slot.leaving ? "" : "notification"
                readonly property int messageId: slot.messageId
                anchors.bottom: parent.bottom
                // Names in them are not markup.
                function plain(text) { return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/\n/g, "<br>") }
                text: slot.detail === "" ? message.plain(slot.title) : "<b>" + message.plain(slot.title) + "</b>&nbsp; " + message.plain(slot.detail)
                type: slot.severity === Office.AppNotifier.Error ? Kirigami.MessageType.Error
                    : slot.severity === Office.AppNotifier.Warning ? Kirigami.MessageType.Warning
                    : Kirigami.MessageType.Information
                showCloseButton: !slot.isTransient

                // The close button writes `visible = false` and tells nobody.
                onVisibleChanged: {
                    if (!message.visible && !slot.leaving && root.visible) Office.AppNotifier.dismiss(message.messageId)
                }

                // At most two, made with the message.
                readonly property var offered: JSON.parse(slot.actionsText)
                component Offer: Kirigami.Action {
                    required property int at
                    readonly property var offer: message.offered[at]
                    visible: !!offer
                    text: offer?.text ?? ""
                    icon.name: offer?.icon ?? ""
                    onTriggered: Office.AppNotifier.invokeAction(message.messageId, at)
                }
                actions: [Offer { at: 0 }, Offer { at: 1 }]
            }
        }
    }
}
