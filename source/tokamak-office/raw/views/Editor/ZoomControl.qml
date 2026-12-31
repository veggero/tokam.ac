// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How large the document is shown: a slider, and its number, which opens the usual sizes.
RowLayout {
    id: root

    property Item view: Office.Editing.view
    readonly property real zoom: root.view?.zoom ?? 1
    // The ways to fit it in the window: a fit of the view, or what `run` does.
    property var fits: [
        { text: i18nc("@action:inmenu zoom to 100%, or less where the window is too narrow", "Automatic"), icon: "zoom-original", fit: Office.DocumentView.Automatic },
        { text: i18nc("@action:inmenu zoom so the page is as wide as the view", "Fit Width"), icon: "zoom-fit-width", fit: Office.DocumentView.FitWidth },
        { text: i18nc("@action:inmenu zoom so all of the page is seen", "Fit Page"), icon: "zoom-fit-page", fit: Office.DocumentView.FitPage },
    ]
    function percent(zoom) { return i18nc("@item zoom level", "%1%", Math.round(zoom * 100)) }
    Office.ZoomSteps { id: zooming; view: root.view }

    spacing: Kirigami.Units.smallSpacing

    Office.TipToolButton {
        icon.name: "zoom-out"
        text: Office.Keymap.tip(i18n("Zoom Out"), "zoom.out")
        display: AbstractButton.IconOnly
        focusPolicy: Qt.TabFocus
        onClicked: zooming.step(false)
    }
    // Halfway is 100%: as far down to a tenth as up to six times.
    Slider {
        id: slider
        Layout.preferredWidth: Kirigami.Units.gridUnit * 6
        focusPolicy: Qt.TabFocus
        from: -1
        to: 1
        readonly property real place: root.zoom < 1 ? Math.log(root.zoom) / Math.log(10) : Math.log(root.zoom) / Math.log(6)
        value: slider.place
        onPlaceChanged: if (!pressed) value = place
        onMoved: zooming.set(Math.abs(value) < 0.04 ? 1 : value < 0 ? Math.pow(10, value) : Math.pow(6, value))
        Accessible.name: i18n("Zoom")
        TapHandler { onDoubleTapped: zooming.set(1) }
    }
    Office.TipToolButton {
        icon.name: "zoom-in"
        text: Office.Keymap.tip(i18n("Zoom In"), "zoom.in")
        display: AbstractButton.IconOnly
        focusPolicy: Qt.TabFocus
        onClicked: zooming.step(true)
    }
    ToolButton {
        id: number
        text: root.percent(root.zoom)
        focusPolicy: Qt.TabFocus
        Layout.preferredWidth: Math.ceil(widest.width) + leftPadding + rightPadding + 2
        TextMetrics { id: widest; font: number.font; text: "000%" }
        ToolTip.text: i18n("Zoom")
        ToolTip.visible: hovered && !menu.shown
        ToolTip.delay: Kirigami.Units.toolTipDelay
        down: pressed || menu.shown
        onClicked: menu.above(number)
        Office.MenuLoader {
            id: menu
            sourceComponent: Menu {
                Repeater {
                    model: root.fits
                    MenuItem {
                        required property var modelData
                        text: modelData.text
                        icon.name: modelData.icon
                        checkable: !modelData.run
                        checked: root.view?.fit === modelData.fit
                        onTriggered: if (modelData.run) modelData.run(); else root.view.fit = modelData.fit
                    }
                }
                MenuSeparator {}
                Repeater {
                    model: [0.5, 0.75, 1, 1.25, 1.5, 2, 4]
                    MenuItem { required property real modelData; text: root.percent(modelData); onTriggered: zooming.set(modelData) }
                }
            }
        }
    }
}
