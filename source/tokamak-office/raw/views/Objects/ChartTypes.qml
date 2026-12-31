// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// The kinds of charts, by the names engine/scripts/charts.mjs has for them.
QtObject {
    readonly property var all: [
        { id: "columns", text: i18nc("@item a kind of chart", "Columns"), icon: "office-chart-bar" },
        { id: "bars", text: i18nc("@item a kind of chart", "Bars"), icon: "office-chart-bars" },
        { id: "lines", text: i18nc("@item a kind of chart", "Lines"), icon: "office-chart-line" },
        { id: "areas", text: i18nc("@item a kind of chart", "Areas"), icon: "office-chart-area" },
        { id: "pie", text: i18nc("@item a kind of chart", "Pie"), icon: "office-chart-pie" },
        { id: "donut", text: i18nc("@item a kind of chart", "Donut"), icon: "office-chart-ring" },
        { id: "points", text: i18nc("@item a kind of chart: by two numbers each", "Points"), icon: "office-chart-scatter" },
        { id: "net", text: i18nc("@item a kind of chart: as many axes around a middle", "Net"), icon: "office-chart-polar" }
    ]
}
