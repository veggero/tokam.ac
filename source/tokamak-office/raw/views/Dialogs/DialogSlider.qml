// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// LibreOffice describes a slider without its value: beside it is always a field with it, which this one moves.
Slider {
    id: root
    required property Office.DialogControl control
    readonly property Office.DialogControl field: (control.parentControl?.children ?? []).find(c => c.type === "formattedfield") ?? null
    implicitWidth: Kirigami.Units.gridUnit * 10
    visible: root.field !== null
    from: root.field?.values.min ?? 0
    to: root.field?.values.max ?? 100
    value: root.field?.values.value ?? 0
    Accessible.name: control.label || (root.field?.label ?? "")
    onMoved: root.field.send("value", Math.round(root.value))
}
