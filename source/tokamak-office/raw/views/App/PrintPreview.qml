// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Pdf
import org.kde.kirigami as Kirigami
import Office as Office

// The document's pages as the printer gets them.
Kirigami.Dialog {
    id: root

    required property Office.OfficeDocument document
    required property Office.DocumentPages pages
    signal printRequested()

    property string problem: ""
    // Pages beside one another: as many as fit at this width, which Ctrl and the wheel change.
    property real pageWidth: Kirigami.Units.gridUnit * 24

    title: i18nc("@title:window", "Print Preview")
    parent: Overlay.overlay
    padding: 0
    preferredWidth: parent ? parent.width - Kirigami.Units.gridUnit * 4 : 0
    preferredHeight: parent ? parent.height - Kirigami.Units.gridUnit * 4 : 0
    standardButtons: Kirigami.Dialog.NoButton

    onAboutToShow: {
        root.problem = ""
        root.pages.make("pdf", (file, error) => {
            root.problem = error
            if (error === "") pdf.source = file
        })
    }
    onClosed: pdf.source = ""
    onOpened: grid.forceActiveFocus()

    PdfDocument { id: pdf }

    Pane {
        // What the header and the footer leave of the dialog.
        height: root.contentItem.availableHeight
        topPadding: 0
        bottomPadding: 0
        leftPadding: 0
        rightPadding: 0
        // As behind a document.
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        Kirigami.Theme.inherit: false

        GridView {
            id: grid
            readonly property size first: pdf.status === PdfDocument.Ready ? pdf.pagePointSize(0) : Qt.size(210, 297)
            readonly property int columns: Math.max(1, Math.min(count, Math.floor(parent.width / root.pageWidth)))
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: grid.columns * grid.cellWidth
            clip: true
            topMargin: Kirigami.Units.largeSpacing
            bottomMargin: Kirigami.Units.largeSpacing
            cellWidth: Math.min(root.pageWidth, parent.width)
            cellHeight: Math.round((grid.cellWidth - Kirigami.Units.gridUnit * 1.5) * grid.first.height / grid.first.width) + Kirigami.Units.gridUnit * 2.5
            model: pdf.status === PdfDocument.Ready ? pdf.pageCount : 0
            keyNavigationEnabled: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { parent: grid.parent; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom }
            Kirigami.WheelHandler { target: grid }

            delegate: Item {
                id: cell
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight
                readonly property size points: pdf.pagePointSize(cell.index)
                readonly property real scaling: Math.min((width - Kirigami.Units.gridUnit * 1.5) / points.width, (height - Kirigami.Units.gridUnit * 2.5) / points.height)
                Kirigami.ShadowedRectangle {
                    id: paper
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Kirigami.Units.largeSpacing
                    width: Math.round(cell.points.width * cell.scaling)
                    height: Math.round(cell.points.height * cell.scaling)
                    // Paper is white whatever the colours of the window are.
                    color: "white"
                    shadow.size: 8
                    shadow.yOffset: 2
                    shadow.color: Qt.rgba(0, 0, 0, 0.25)
                    PdfPageImage {
                        anchors.fill: parent
                        document: pdf
                        currentFrame: cell.index
                        asynchronous: true
                        sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), 0)
                        fillMode: Image.PreserveAspectFit
                    }
                }
                Label {
                    anchors.top: paper.bottom
                    anchors.topMargin: Kirigami.Units.smallSpacing
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: i18nc("a page's number of so many", "%1 of %2", cell.index + 1, pdf.pageCount)
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                }
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                acceptedModifiers: Qt.ControlModifier
                onWheel: (event) => root.zoom(Math.pow(1.2, event.angleDelta.y / 120))
            }
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) root.zoom(1.2)
                else if (event.key === Qt.Key_Minus) root.zoom(1 / 1.2)
                else return
                event.accepted = true
            }
        }
        Kirigami.LoadingPlaceholder {
            anchors.centerIn: parent
            width: Math.min(parent.width - Kirigami.Units.gridUnit * 4, Kirigami.Units.gridUnit * 20)
            visible: root.pages.busy
        }
        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 8
            visible: root.problem !== ""
            icon.name: "dialog-error"
            text: i18n("LibreOffice could not lay out the pages")
            explanation: root.problem
        }
    }

    function zoom(by) { root.pageWidth = Math.max(Kirigami.Units.gridUnit * 10, Math.min(Kirigami.Units.gridUnit * 70, root.pageWidth * by)) }

    footerLeadingComponent: RowLayout {
        Office.TipToolButton { icon.name: "zoom-out"; display: AbstractButton.IconOnly; text: i18n("Smaller Pages"); onClicked: root.zoom(1 / 1.2) }
        Office.TipToolButton { icon.name: "zoom-in"; display: AbstractButton.IconOnly; text: i18n("Larger Pages"); onClicked: root.zoom(1.2) }
        Label {
            leftPadding: Kirigami.Units.smallSpacing
            text: pdf.status === PdfDocument.Ready ? i18np("%1 page", "%1 pages", pdf.pageCount) : ""
            color: Kirigami.Theme.disabledTextColor
        }
    }
    customFooterActions: [
        Kirigami.Action {
            text: i18n("Print…")
            icon.name: "document-print"
            enabled: pdf.status === PdfDocument.Ready
            onTriggered: { root.close(); root.printRequested() }
        },
        Kirigami.Action {
            text: i18n("Close")
            icon.name: "dialog-close"
            onTriggered: root.close()
        }
    ]
}
