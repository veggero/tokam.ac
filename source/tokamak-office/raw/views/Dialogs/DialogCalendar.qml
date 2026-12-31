// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A month of days to pick one from.
ColumnLayout {
    id: root

    required property Office.DialogControl control
    readonly property date picked: new Date(root.control.values.year, root.control.values.month - 1, root.control.values.day)
    property date shown: root.picked
    onPickedChanged: root.shown = root.picked
    spacing: Kirigami.Units.smallSpacing

    function turn(by) { root.shown = new Date(root.shown.getFullYear(), root.shown.getMonth() + by, 1) }
    function pick(date) { root.control.send("selectdate", Qt.formatDate(date, "MM/dd/yyyy")) }

    RowLayout {
        Layout.fillWidth: true
        Office.TipToolButton { icon.name: "go-previous"; display: AbstractButton.IconOnly; text: i18n("Previous Month"); onClicked: root.turn(-1) }
        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            font.weight: Font.DemiBold
            text: root.shown.toLocaleDateString(Qt.locale(), "MMMM yyyy")
        }
        Office.TipToolButton { icon.name: "go-next"; display: AbstractButton.IconOnly; text: i18n("Next Month"); onClicked: root.turn(1) }
    }
    DayOfWeekRow {
        Layout.fillWidth: true
        delegate: Office.MutedLabel {
            required property string shortName
            text: shortName
            horizontalAlignment: Text.AlignHCenter
        }
    }
    MonthGrid {
        Layout.fillWidth: true
        month: root.shown.getMonth()
        year: root.shown.getFullYear()
        delegate: ItemDelegate {
            id: day
            required property var model
            readonly property bool chosen: model.year === root.picked.getFullYear() && model.month === root.picked.getMonth() && model.day === root.picked.getDate()
            implicitWidth: Kirigami.Units.gridUnit * 1.8
            implicitHeight: Kirigami.Units.gridUnit * 1.6
            padding: 0
            text: model.day
            highlighted: chosen
            opacity: model.month === root.shown.getMonth() ? 1 : 0.4
            Accessible.name: model.date.toLocaleDateString(Qt.locale(), Locale.LongFormat)
            contentItem: Label { text: day.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.weight: day.model.today ? Font.Bold : Font.Normal; color: day.chosen ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor }
            onClicked: root.pick(model.date)
        }
    }
}
