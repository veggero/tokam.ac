// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A dialog of ours that stands among LibreOffice's, as OfficeDialog shows them: what is chosen in it, over OK and Cancel.
ApplicationWindow {
    id: root

    property alias contents: page.contentItem
    property real leastWidth: 0
    readonly property real edge: Kirigami.Units.largeSpacing * 2
    signal accepted
    signal rejected
    // Whether it was answered since it opened.
    property bool answered: true

    function open() {
        root.answered = false
        root.show()
        root.requestActivate()
    }
    function answer(taken) {
        if (root.answered) return
        root.answered = true
        taken ? root.accepted() : root.rejected()
        root.close()
    }

    flags: Qt.Dialog
    modality: Qt.WindowModal
    color: Kirigami.Theme.backgroundColor
    width: minimumWidth
    height: minimumHeight
    minimumWidth: Math.max(root.leastWidth + root.edge * 2, page.implicitWidth, answers.implicitWidth + root.edge * 2)
    minimumHeight: page.implicitHeight + footer.height
    onClosing: root.answer(false)

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.answer(false)
        Keys.onPressed: (event) => {
            if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return
            const on = root.activeFocusItem
            on instanceof Button ? on.clicked() : root.answer(true)
            event.accepted = true
        }

        Control {
            id: page
            anchors { fill: parent; bottomMargin: footer.height }
            padding: root.edge
        }
        Item {
            id: footer
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: answers.implicitHeight + Kirigami.Units.largeSpacing * 2 + 1
            Kirigami.Separator { anchors { left: parent.left; right: parent.right; top: parent.top } }
            RowLayout {
                id: answers
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: root.edge }
                spacing: Kirigami.Units.smallSpacing * 2
                Button { text: i18nc("@action:button", "OK"); icon.name: "dialog-ok"; highlighted: true; onClicked: root.answer(true) }
                Button { text: i18nc("@action:button", "Cancel"); icon.name: "dialog-cancel"; onClicked: root.answer(false) }
            }
        }
    }
}
