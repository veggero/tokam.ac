// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// A window that picks a colour of any kind.
Office.AnswerWindow {
    id: root

    readonly property alias color: colors.color
    readonly property alias hexText: colors.hexText

    function ask(initial) {
        colors.reset(initial)
        area.initialColor = initial
        root.open()
    }

    title: i18nc("@title:window", "Pick a Color")
    leastWidth: Kirigami.Units.gridUnit * 18
    maximumWidth: minimumWidth
    maximumHeight: minimumHeight
    onAccepted: Office.RecentColors.remember(colors.hexText)

    Office.ColorPicker { id: colors; showAlpha: false }

    contents: Office.ColorPickerArea {
        id: area
        picker: colors
        onAccepted: root.answer(true)
    }
}
