// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// How all the slides look: their masters, their size and their colors.
Office.CommandRow {
    id: row

    required property Item impress
    readonly property Office.Slides slides: row.impress.slides
    Component.onCompleted: query.refresh()

    Office.OfficeQuery {
        id: query
        document: row.slides.document
        script: "impress.masters"
        arguments: ({ width: 320 })
        follows: Office.OfficeQuery.Nothing
        active: row.visible && !row.slides.masters
    }
    Connections {
        target: row.slides
        function onMastersChanged() { query.refresh() }
        function onSizeChanged() { query.refresh() }
    }
    readonly property var masters: (query.value ?? []).map(master => ({ id: master.name, text: master.name, picture: master.picture }))
    Component {
        id: picture
        Image {
            source: parent?.entry.picture ?? ""
            width: Kirigami.Units.gridUnit * 6
            height: Math.round(width / row.slides.ratio)
            sourceSize.width: 320
            Kirigami.ShadowedRectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2) }
        }
    }

    Office.CommandGallery {
        id: gallery
        property bool shown: !row.slides.masters && choices.length > 0
        room: Math.min(Kirigami.Units.gridUnit * 32, row.width * 0.4)
        choices: row.masters
        current: row.slides.now.master ?? ""
        picture: picture
        moreText: i18n("All Masters")
        onPicked: (entry) => row.slides.setMaster(entry.id)
        popup: Office.GalleryPopover {
            sections: [{ title: "", entries: row.masters }]
            current: row.slides.now.master ?? ""
            picture: picture
            tileWidth: Kirigami.Units.gridUnit * 7
            columns: Math.min(4, Math.max(2, row.masters.length))
            onPicked: (entry) => row.slides.setMaster(entry.id)
        }
    }
    Office.CommandButton { property bool shown: !row.slides.masters; command: "PresentationLayout"; icon.name: "folder-open"; labelled: true; label: i18nc("@action:button masters of other files", "More Masters…"); tip: i18n("Load a master from a template") }
    Office.CommandSeparator { property bool shown: !row.slides.masters }
    Office.CommandMenuButton {
        property bool shown: !row.slides.masters
        command: "AssignLayout"
        iconName: "view-grid"
        labelled: true
        label: i18nc("@action:button how things are laid out on a slide", "Layout")
        tip: i18n("How things are laid out on the slide")
        popup: Office.LayoutPopover { current: row.slides.now.layout ?? -1; onPicked: (entry) => row.slides.layOut(entry.id) }
    }
    Office.CommandMenuButton {
        command: "SlideSetup"
        labelled: true
        label: i18nc("@action:button how large slides are", "Slide Size")
        tip: i18n("How large the slides are")
        popup: Office.SlideSizeMenu { slides: row.slides }
    }
    Office.CommandButton { command: "ThemeDialog"; icon.name: "color-management"; labelled: true; label: i18nc("@action:button", "Theme Colors…") }
    Office.CommandSeparator {}
    Office.ToggleButton {
        text: i18nc("@action:button", "Edit Masters")
        icon.name: "document-edit"
        on: row.slides.masters
        onClicked: row.impress.editMasters(!on)
        ToolTip.text: i18n("Change what the slides have in common")
    }
    Office.CommandButton { property bool shown: row.slides.masters; command: "InsertMasterPage"; icon.name: "list-add"; labelled: true; label: i18nc("@action:button", "New Master") }
    Office.CommandButton { property bool shown: row.slides.masters; command: "DeleteMasterPage"; icon.name: "edit-delete"; labelled: true; label: i18nc("@action:button", "Delete Master"); enabled: row.slides.removable }
    Office.CommandButton { property bool shown: row.slides.masters; command: "MasterLayouts"; icon.name: "view-grid"; labelled: true; label: i18nc("@action:button what a master has room for", "Master Elements…") }
    Office.CommandButton { property bool shown: !row.slides.masters; command: "HeaderAndFooter"; icon.name: "office-page-header"; labelled: true; label: i18nc("@action:button", "Header and Footer…") }
}
