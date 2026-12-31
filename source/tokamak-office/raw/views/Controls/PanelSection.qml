// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A section of a side panel: its name on a line that folds it, buttons of its
// own at the end of that line, and its rows under it.
ColumnLayout {
    id: section

    property string title
    // What it is remembered by; none for one that opens as it is told.
    property string name: ""
    property bool expanded: true
    default property alias rows: body.data
    property alias buttons: trailing.data
    // The rows line up on this column.
    property real settingLabelColumnWidth: 0
    // Not before its width has settled: a row laid out one way and then the other at once keeps the places of the first.
    property bool settingLabelsAbove: false
    onWidthChanged: measuring.restart()
    Timer { id: measuring; interval: 0; onTriggered: section.settingLabelsAbove = section.width > 0 && section.width < Kirigami.Units.gridUnit * 11 }
    spacing: 0
    Layout.fillWidth: true

    readonly property Settings kept: Settings {
        category: "Panels"
    }
    Component.onCompleted: if (section.name !== "") section.expanded = section.kept.value(section.name, section.expanded) !== "false" && section.kept.value(section.name, section.expanded) !== false
    function toggle() {
        unfolding.pulse()
        section.expanded = !section.expanded
        if (section.name !== "") section.kept.setValue(section.name, section.expanded)
    }
    Office.Moment { id: unfolding; interval: Kirigami.Units.longDuration }

    Kirigami.ListSectionHeader {
        id: header
        Layout.fillWidth: true
        text: section.title
        focusPolicy: Qt.TabFocus
        hoverEnabled: true
        Accessible.role: Accessible.Button
        Accessible.onPressAction: section.toggle()
        onClicked: section.toggle()
        // On top, as its contents would take the click.
        TapHandler { onTapped: section.toggle() }

        // It is open unless this says otherwise: it shows where it can be shut, and as long as it is.
        Kirigami.Icon {
            source: "arrow-down"
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
            color: Kirigami.Theme.disabledTextColor
            opacity: !section.expanded || pointer.hovered || header.visualFocus ? 1 : 0
            rotation: section.expanded ? 0 : -90
            Behavior on rotation { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
        RowLayout { id: trailing; spacing: 0; Layout.fillWidth: false }
        HoverHandler { id: pointer }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: section.expanded ? body.implicitHeight + Office.SettingStyle.panelMargin : 0
        // Only while it folds: what the keyboard is on has a frame around it.
        clip: height < body.implicitHeight
        Behavior on Layout.preferredHeight {
            enabled: unfolding.up
            NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        }
        ColumnLayout {
            id: body
            x: Office.SettingStyle.panelMargin
            width: parent.width - x * 2
            spacing: Office.SettingStyle.rowGap
            opacity: section.expanded ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
                enabled: unfolding.up
                NumberAnimation { duration: Kirigami.Units.shortDuration }
            }
        }
    }
    Kirigami.Separator { Layout.fillWidth: true }
}
