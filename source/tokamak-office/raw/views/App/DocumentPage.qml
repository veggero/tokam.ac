// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// One document open in the window: its editor, its session, and every
// question the two may have for the user.
FocusScope {
    id: page

    // The one on show. Another is out of the window, and what it would ask waits until it is back.
    property bool shown: false
    readonly property alias document: doc
    readonly property alias session: session
    readonly property alias editor: editor
    // Told from its name while it opens, or where it could not.
    readonly property int kind: doc.kind !== Office.OfficeDocument.None ? doc.kind : Office.FileFormats.kindOf(doc.file)
    readonly property bool opened: doc.status === Office.OfficeDocument.Ready
    readonly property bool broken: doc.status === Office.OfficeDocument.Failed || doc.status === Office.OfficeDocument.Crashed || session.problem !== ""

    signal closeRequested()
    signal chooseFileRequested()
    // An earlier version as a document of its own.
    signal copyRequested(url file, string name)

    Office.OfficeDocument {
        id: doc
        onPasswordAsked: (onlyToModify) => { page.passwordWanted = onlyToModify ? "modify" : "open"; page.askPassword() }
    }

    Office.DocumentSession {
        id: session
        document: doc
        autosaveInterval: Office.AppSettings.autosaveSeconds
        asksFormat: Office.AppSettings.asksFormat
        onSaveLocationAsked: page.chooseSave(false)
        onFormatAsked: (format) => formatPrompt.load().ask(format)
        onReplaceAsked: (file, changed) => replacePrompt.load().ask(file, changed)
        onUnsavedChangesAsked: unsavedPrompt.load().open()
    }

    function focusDocument() { editor.focusDocument() }
    onShownChanged: if (page.shown) { page.askPassword(); Qt.callLater(page.focusDocument) }

    Connections {
        target: Office.AppNotifier
        function onActionInvoked(key, arg, about) {
            if (about !== doc) return
            switch (key) {
            case "reload": return session.reload()
            case "save": return session.save()
            case "saveAs": return page.chooseSave(false)
            case "allowMacros": return macrosPrompt.load().open()
            }
        }
    }

    Office.DocumentEditor {
        id: editor
        anchors.fill: parent
        document: doc
        focus: true
        onPropertiesRequested: page.showProperties()
    }

    // ---- where there is no document to show

    Item {
        anchors.fill: parent
        anchors.topMargin: editor.header.height
        visible: page.broken

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: Math.min(parent.width - Kirigami.Units.gridUnit * 4, Kirigami.Units.gridUnit * 30)
            readonly property bool crashed: doc.status === Office.OfficeDocument.Crashed
            icon.name: crashed ? "tools-report-bug" : "dialog-error"
            text: crashed ? i18n("LibreOffice stopped while “%1” was open", doc.name) : i18n("“%1” could not be opened", doc.name)
            explanation: !crashed ? session.problem
                : !isNaN(session.autosaved.getTime()) ? i18n("Your work was kept at %1.", session.autosaved.toLocaleTimeString(Qt.locale(), Locale.ShortFormat))
                : String(doc.file) !== "" ? i18n("Its file is as it was last saved.") : i18n("It was not kept yet.")
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Kirigami.Units.smallSpacing
                Button {
                    objectName: "openAgain"
                    text: i18n("Open Again")
                    icon.name: "view-refresh"
                    highlighted: true
                    onVisibleChanged: if (visible) Qt.callLater(() => forceActiveFocus(Qt.OtherFocusReason))
                    Keys.onReturnPressed: click()
                    Keys.onEnterPressed: click()
                    onClicked: session.reopen()
                }
                Button {
                    visible: Office.DocumentVersions.versionsOf(doc.file).length > 0
                    text: i18n("Versions…")
                    icon.name: "view-history"
                    onClicked: page.showVersions()
                }
                Button {
                    visible: doc.status !== Office.OfficeDocument.Crashed
                    text: i18n("Open Another…")
                    icon.name: "document-open"
                    onClicked: page.chooseFileRequested()
                }
                Button {
                    text: i18n("Close")
                    icon.name: "document-close"
                    onClicked: page.closeRequested()
                }
            }
        }
    }

    // A file on its way from or to another computer.
    Office.FloatingSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Kirigami.Units.gridUnit * 2.5
        visible: session.transfer !== "" && transferLong.up
        width: transferRow.implicitWidth + Kirigami.Units.gridUnit * 2
        height: transferRow.implicitHeight + Kirigami.Units.gridUnit
        Office.Moment { id: transferLong; interval: 300; held: session.transfer !== "" }
        RowLayout {
            id: transferRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.largeSpacing
            Label { text: session.transfer }
            ProgressBar {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 9
                value: session.transferred
                indeterminate: session.transferred <= 0
            }
        }
    }

    // ---- questions

    component PageDialog: Office.DialogLoader {
        host: page
        onItemChanged: item?.closed.connect(() => Qt.callLater(page.keepKeys))
    }
    // A question asked right after the desktop's file dialog leaves the keys with nobody: they are the document's.
    function keepKeys() {
        let around = page
        while (around && around !== page.Window.activeFocusItem) around = around.parent
        if (page.shown && (around || !page.Window.activeFocusItem)) page.focusDocument()
    }

    PageDialog {
        id: unsavedPrompt
        sourceComponent: Office.QuestionDialog {
            id: unsaved
            objectName: "unsavedPrompt"
            parent: Overlay.overlay
            readonly property bool named: String(doc.file) !== "" && !session.readOnly

            title: String(doc.file) !== "" ? i18n("Save changes to “%1”?", doc.name) : i18n("Save “%1”?", doc.name)
            subtitle: String(doc.file) !== "" ? i18n("Unsaved changes will be lost.") : i18n("This document has never been saved.")
            dialogType: Kirigami.PromptDialog.Warning
            lead: saveAction
            onRejected: session.cancel()

            customFooterActions: [
                Kirigami.Action {
                    id: saveAction
                    text: unsaved.named ? i18n("Save") : i18n("Save As…")
                    icon.name: unsaved.named ? "document-save" : "document-save-as"
                    onTriggered: { unsaved.close(); session.saveFirst() }
                },
                Kirigami.Action {
                    text: i18n("Discard")
                    icon.name: "edit-delete"
                    onTriggered: { unsaved.close(); session.discard() }
                },
                Kirigami.Action {
                    text: i18n("Cancel")
                    icon.name: "dialog-cancel"
                    onTriggered: unsaved.reject()
                }
            ]
        }
    }

    PageDialog {
        id: formatPrompt
        sourceComponent: Office.QuestionDialog {
            id: foreign
            objectName: "formatPrompt"
            property string format
            readonly property string formatName: Office.FileFormats.formatName(foreign.format)
            function ask(format) { foreign.format = format; neverAgain.checked = false; foreign.open() }
            function keepAsking() { if (neverAgain.checked) Office.AppSettings.asksFormat = false }

            parent: Overlay.overlay
            title: i18n("Keep it a %1?", foreign.formatName)
            subtitle: foreign.format === "csv" ? i18n("Only the values of the sheet on show are saved in this format.")
                    : foreign.format === "txt" ? i18n("Only the text is saved in this format.")
                    : i18n("What this format has no place for is not saved in it. The OpenDocument format keeps everything.")
            lead: keepAction
            onRejected: session.cancel()

            CheckBox {
                id: neverAgain
                text: i18n("Do not ask again")
            }

            customFooterActions: [
                Kirigami.Action {
                    id: keepAction
                    text: i18n("Keep Format")
                    icon.name: "document-save"
                    onTriggered: { foreign.close(); foreign.keepAsking(); session.keepFormat() }
                },
                Kirigami.Action {
                    text: i18n("Save as OpenDocument…")
                    icon.name: "document-save-as"
                    onTriggered: { foreign.close(); foreign.keepAsking(); page.chooseSave(false, Office.FileFormats.ownExtension(doc.kind)) }
                },
                Kirigami.Action {
                    text: i18n("Cancel")
                    icon.name: "dialog-cancel"
                    onTriggered: foreign.reject()
                }
            ]
        }
    }

    PageDialog {
        id: replacePrompt
        sourceComponent: Office.ConfirmDialog {
            property url file
            property bool changed: false
            function ask(file, changed) { this.file = file; this.changed = changed; this.open() }
            title: i18n("Replace “%1”?", decodeURIComponent(String(file).split("/").pop()))
            subtitle: changed ? i18n("Another program changed it since you opened it. Its changes will be lost.")
                              : i18n("A file of this name is there already. What is in it will be lost.")
            confirmText: i18n("Replace")
            confirmIcon: "document-save"
            onConfirmed: session.replace()
            onRejected: session.cancel()
        }
    }

    PageDialog {
        id: macrosPrompt
        sourceComponent: Office.ConfirmDialog {
            title: i18n("Allow the macros in “%1”?", doc.name)
            subtitle: i18n("Allow them only if you trust who sent you this document. It opens again with its macros on, until you close it.")
            confirmText: i18n("Allow Macros")
            confirmIcon: "system-run"
            onConfirmed: session.allowMacros()
        }
    }

    // ---- passwords

    property string passwordWanted: ""
    function askPassword() {
        if (page.passwordWanted === "" || !page.shown) return
        const only = page.passwordWanted === "modify"
        page.passwordWanted = ""
        passwordPrompt.load().ask(only)
    }
    PageDialog {
        id: passwordPrompt
        sourceComponent: PasswordDialog {
            document: doc
            onRefused: page.closeRequested()
        }
    }
    function askNewPassword() { newPassword.load().open() }
    PageDialog {
        id: newPassword
        sourceComponent: NewPasswordDialog { document: doc }
    }

    // ---- where to save

    // `format` is an extension, for one asked for rather than the document's own.
    function chooseSave(copy, format) { saveDialog.ask(!!copy, format ?? "") }
    Office.FileChooser {
        id: saveDialog
        property bool copy: false
        readonly property var formats: Office.FileFormats.saveFilters(doc.kind)
        readonly property string format: Office.FileFormats.extensionOf(saveDialog.formats[saveDialog.selectedNameFilter.index] ?? "")

        function ask(copy, format) {
            saveDialog.copy = copy
            const suffix = /\.([^./]+)$/.exec(String(doc.file))?.[1].toLowerCase()
            const wanted = format || suffix || Office.AppSettings.formatOf(doc.kind)
            const at = Math.max(0, saveDialog.formats.findIndex(f => Office.FileFormats.extensionOf(f) === wanted))
            saveDialog.selectedNameFilter.index = at
            saveDialog.offer((copy ? i18nc("the name offered for a copy of a document", "%1 (copy)", doc.name) : doc.name)
                             + "." + Office.FileFormats.extensionOf(saveDialog.formats[at]))
        }
        title: saveDialog.copy ? i18nc("@title:window", "Save a Copy") : i18nc("@title:window", "Save As")
        fileMode: FileDialog.SaveFile
        nameFilters: saveDialog.formats
        // Another format picked: the name offered follows.
        onFormatChanged: {
            const file = String(saveDialog.selectedFile)
            if (saveDialog.visible && file !== "" && saveDialog.format !== "")
                saveDialog.selectedFile = file.replace(/\.(odt|docx|doc|rtf|ott|fodt|txt|ods|xlsx|xls|csv|ots|fods|odp|pptx|ppt|otp|fodp)$/i, "") + "." + saveDialog.format
        }
        onPicked: (files) => {
            let file = String(files[0]), asked = true
            // Typed without its ending, the file it becomes was not asked about.
            if (Office.FileFormats.kindOf(file) === Office.OfficeDocument.None) {
                file += "." + saveDialog.format
                asked = false
            }
            if (saveDialog.copy) session.saveCopyTo(file)
            else session.saveTo(file, asked)
        }
        onRejected: if (!saveDialog.copy) session.cancel()
    }

    function askTemplateName() { templatePrompt.load().open() }
    PageDialog {
        id: templatePrompt
        sourceComponent: Office.SaveNameDialog {
            store: Office.Templates
            title: i18n("Save as Template")
            name: doc.name
            replacesText: i18n("This replaces the template of that name.")
            onChosen: (name) => session.saveTemplate(name)
        }
    }

    function askName() { namePrompt.load().open() }
    readonly property string suffix: /\.[^./]+$/.exec(String(doc.file))?.[0] ?? ""
    function beside(name) { return String(doc.file).replace(/[^/]*$/, "") + encodeURIComponent(name) + page.suffix }
    PageDialog {
        id: namePrompt
        sourceComponent: Office.SaveNameDialog {
            store: QtObject {
                function nameFor(typed) { return typed.trim().replace(/\//g, "-") }
                function contains(typed) { return typed.trim() !== doc.name && typed.trim() !== "" && Office.Places.exists(page.beside(nameFor(typed))) }
            }
            title: i18n("Rename “%1”", doc.name)
            name: doc.name
            onAboutToShow: name = doc.name
            replaces: false
            replacesText: i18n("There is a file of that name already.")
            confirmText: i18n("Rename")
            confirmIcon: "edit-rename"
            onChosen: (name) => { if (name !== doc.name) session.moveTo(page.beside(name)) }
        }
    }

    function chooseFolder() { folderDialog.open() }
    Office.FolderChooser {
        id: folderDialog
        title: i18nc("@title:window", "Move “%1” to a Folder", doc.name)
        onAccepted: {
            const to = String(selectedFolder).replace(/\/?$/, "/") + String(doc.file).split("/").pop()
            if (Office.Places.exists(to)) Office.AppNotifier.post(Office.AppNotifier.Error, i18n("Could not move “%1”", doc.name), i18n("There is a file of that name in that folder already."), [], doc)
            else session.moveTo(to)
        }
    }

    // ---- earlier versions

    function showVersions() { versions.load().open() }
    PageDialog {
        id: versions
        sourceComponent: VersionsDialog {
            document: doc
            file: doc.file
            onRestoreRequested: (version) => session.restoreVersion(version)
            onCopyRequested: (version, name) => page.copyRequested(version, name)
        }
    }

    function showProperties() { properties.load().ask() }
    PageDialog {
        id: properties
        sourceComponent: PropertiesDialog { document: doc; readOnly: session.readOnly }
    }

    // ---- out of the application: files of other kinds, paper, somebody else

    readonly property alias output: output
    DocumentOutput {
        id: output
        anchors.fill: parent
        document: doc
        session: session
    }
}
