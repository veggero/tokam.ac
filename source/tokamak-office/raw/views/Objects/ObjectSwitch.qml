// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// A yes or no of the objects selected: LibreOffice's property `name`.
Office.SwitchSetting {
    id: field

    required property Office.ObjectLook look
    required property string name
    on: field.look.now[field.name] ?? false
    onAsked: (wanted) => field.look.set({ [field.name]: wanted }, field.text)
}
