// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// A separator a menu can hide with the entries around it: hidden, it takes no room.
MenuSeparator {
    height: visible ? implicitHeight : 0
}
