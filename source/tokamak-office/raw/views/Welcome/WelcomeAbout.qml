// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What the application is, and who makes it.
WelcomePageFrame {
    maximumContentWidth: Kirigami.Units.gridUnit * 34

    ColumnLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Kirigami.Units.gridUnit
        Layout.bottomMargin: Kirigami.Units.gridUnit
        spacing: 0
        Image {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            source: "qrc:/qt/qml/Office/resources/tokamakoffice.svg"
            sourceSize.width: 96
            sourceSize.height: 96
        }
        Kirigami.Heading {
            Layout.alignment: Qt.AlignHCenter
            type: Kirigami.Heading.Primary
            text: "Tokamak Office"
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            text: i18n("Version %1", Qt.application.version)
            opacity: 0.7
        }
    }

    Kirigami.AbstractCard {
        Layout.fillWidth: true
        contentItem: Kirigami.FormLayout {
            Label { Kirigami.FormData.label: i18n("Author:"); text: "Niccolò Venerandi" }
            Label { Kirigami.FormData.label: i18n("License:"); text: "GPL-2.0-or-later" }
            RowLayout {
                Kirigami.FormData.label: i18n("Documents:")
                spacing: Kirigami.Units.smallSpacing
                Label { text: Office.SystemInfo.libreOffice }
                Kirigami.UrlButton { url: "https://www.libreoffice.org"; text: i18nc("a link to its home page", "libreoffice.org") }
            }
            Label { Kirigami.FormData.label: i18n("Built with:"); text: i18n("Qt, Kirigami, KDE Frameworks and LibreOffice") }
        }
    }
    // What a report needs to say about this computer, to paste into it.
    Office.TipButton {
        objectName: "copySystemInfo"
        Layout.alignment: Qt.AlignHCenter
        text: copied.up ? i18n("Copied") : i18n("Copy System Information")
        icon.name: copied.up ? "checkmark" : "edit-copy"
        ToolTip.text: i18n("The version, Qt, LibreOffice and the system, to paste into a problem report")
        onClicked: {
            Office.SystemInfo.copyReport()
            copied.pulse()
        }
        Office.Moment { id: copied; interval: 2000 }
    }
}
