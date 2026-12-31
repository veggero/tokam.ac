// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What to say with the slide edited, under it.
Pane {
    id: pane

    required property Office.Slides slides
    padding: 0

    Office.OfficeQuery {
        id: query
        document: pane.slides.document
        script: "impress.notes"
        arguments: ({ slide: pane.slides.current })
        follows: Office.OfficeQuery.Content
        active: pane.visible && !pane.slides.masters
    }
    // The slide the words shown are of: what is typed is still its when another is gone to.
    property int of: -1
    property string stored: ""
    Connections {
        target: query
        function onValueChanged() {
            if (query.value === undefined || pane.typed) return
            pane.of = pane.slides.current
            pane.stored = query.value
            if (field.text !== pane.stored) field.text = pane.stored
        }
    }
    Connections {
        target: pane.slides
        function onCurrentChanged() { pane.settle() }
    }
    property bool typed: false
    function settle() {
        waiting.stop()
        if (!pane.typed) return
        pane.typed = false
        pane.stored = field.text
        pane.slides.document.call("impress.setNotes", { slide: pane.of, text: field.text, title: i18nc("@action:undo", "Notes") }, () => query.refresh())
    }
    Timer { id: waiting; interval: 1200; onTriggered: pane.settle() }

    contentItem: ColumnLayout {
        spacing: 0
        Kirigami.ListSectionHeader { text: i18nc("@title:group what to say with a slide", "Notes"); Layout.fillWidth: true }
        ScrollView {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            TextArea {
                id: field
                objectName: "notes"
                placeholderText: i18nc("@info:placeholder", "What to say with this slide")
                wrapMode: TextEdit.Wrap
                // The pane is its field.
                background: null
                leftPadding: Office.SettingStyle.panelMargin
                rightPadding: Office.SettingStyle.panelMargin
                topPadding: 0
                Accessible.name: i18nc("@title:group what to say with a slide", "Notes")
                onTextEdited: { pane.typed = true; waiting.restart() }
                onActiveFocusChanged: if (!activeFocus) pane.settle()
                Keys.onEscapePressed: Office.Editing.view.forceActiveFocus()
            }
        }
    }
}
