// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How many rows and columns a new table has, by pointing or with the arrows.
Office.Popover {
    id: root

    property Office.OfficeDocument document: Office.Editing.document
    property int columns: 3
    property int rows: 3
    signal picked(int columns, int rows)
    onPicked: (columns, rows) => {
        root.document.run("InsertTable", { Columns: columns, Rows: rows })
        root.close()
        Office.Editing.view?.forceActiveFocus()
    }
    padding: Kirigami.Units.largeSpacing
    onAboutToShow: { root.columns = 3; root.rows = 3; grid.forceActiveFocus() }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Label {
            text: i18nc("columns by rows of a table", "%1 × %2 table", root.columns, root.rows)
            Layout.alignment: Qt.AlignHCenter
        }
        Item {
            implicitWidth: grid.width
            implicitHeight: grid.height
            Grid {
                id: grid
                columns: 10
                spacing: 2
                readonly property int side: Math.round(Kirigami.Units.gridUnit * 0.95)
                Accessible.role: Accessible.Table
                Accessible.name: i18n("Size of the table")
                Keys.onLeftPressed: root.columns = Math.max(1, root.columns - 1)
                Keys.onRightPressed: root.columns = Math.min(10, root.columns + 1)
                Keys.onUpPressed: root.rows = Math.max(1, root.rows - 1)
                Keys.onDownPressed: root.rows = Math.min(8, root.rows + 1)
                Keys.onReturnPressed: root.picked(root.columns, root.rows)
                Keys.onEnterPressed: root.picked(root.columns, root.rows)
                Repeater {
                    model: 80
                    Rectangle {
                        required property int index
                        readonly property bool taken: index % 10 < root.columns && Math.floor(index / 10) < root.rows
                        width: grid.side
                        height: grid.side
                        radius: 2
                        color: taken ? Qt.alpha(Kirigami.Theme.highlightColor, 0.35) : "transparent"
                        border.width: 1
                        border.color: taken ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.25)
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onPositionChanged: (mouse) => {
                    const step = grid.side + grid.spacing
                    root.columns = Math.max(1, Math.min(10, Math.ceil(mouse.x / step)))
                    root.rows = Math.max(1, Math.min(8, Math.ceil(mouse.y / step)))
                }
                onClicked: root.picked(root.columns, root.rows)
            }
        }
        ToolButton {
            text: i18nc("@action:button", "More Options…")
            icon.name: "configure"
            Layout.fillWidth: true
            onClicked: { root.close(); root.document.run("InsertTable") }
        }
    }
}
