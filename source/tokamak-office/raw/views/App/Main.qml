// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The application window: the documents open in it, one DocumentPage each
// with a tab over it once there are two, the welcome screen over them all,
// Settings, and the questions asked before the window closes.
Kirigami.ApplicationWindow {
    id: root

    // Opens as large as the screen comfortably takes.
    width: Screen.desktopAvailableWidth > 0 ? Math.min(1600, Math.round(Screen.desktopAvailableWidth * 0.9)) : 1440
    height: Screen.desktopAvailableHeight > 0 ? Math.min(1100, Math.round(Screen.desktopAvailableHeight * 0.9)) : 900
    minimumWidth: Kirigami.Units.gridUnit * 34
    minimumHeight: Kirigami.Units.gridUnit * 25
    visible: true

    readonly property string appName: "Tokamak Office"
    title: welcome.opened || !root.document
        ? i18nc("@title:window", "Welcome — %1", root.appName)
        : i18nc("@title:window document, modified marker, application", "%1%2 — %3",
                root.document.name, root.document.modified ? "*" : "", root.appName)

    // What the command line asked for: { files: [url], kind, template: url }.
    required property var request
    // Started again by Restart Now (--reopen): the documents open as it quit
    // come back, whatever At startup says.
    property bool reopen: false

    // Every document open, side by side; the one on show is the only one in the window.
    property var pages: []
    property DocumentPage current: null
    readonly property Office.OfficeDocument document: root.current?.document ?? null

    Component.onCompleted: {
        // The window holds one page: the page row's Back and Forward keys (Alt+Left, Alt+Right) have nowhere to go.
        for (const o of root.pageStack.resources) if (o instanceof Shortcut) o.enabled = false
        // Kirigami's own Quit (Ctrl+Q, whatever the Keymap says) closed the window past the questions.
        root.quitAction.enabled = false
        root.restoreWindow()
        root.startUp()
        root.started = true
    }

    Component {
        id: pageComponent
        DocumentPage {
            id: page
            // Its LibreOffice may have started before the last change.
            onOpenedChanged: if (opened) Office.EngineSettings.apply(page.document)
            onCloseRequested: root.closeDocument(page)
            onChooseFileRequested: root.chooseFile()
            onCopyRequested: (file, name) => root.createFrom(file, name)
            editor.messagesHeight: messages.visible ? messages.height : 0
            editor.onFileMenuRequested: (button) => fileMenu.load().popup(button, 0, button.height)
            editor.onOpenRequested: (file) => root.openFiles([file])
            editor.onFindRequested: (field) => commandFinder.load().openFor(field, page)
            Connections {
                target: page.session
                function onCloseApproved() { root.closeAnswered(page, true) }
                function onCloseDeclined() { root.closeAnswered(page, false) }
            }
        }
    }

    // `page` in front, the one shown before put aside.
    function showPage(page) {
        if (!page || page === root.current) return
        if (root.current) root.current.shown = false
        const area = page.editor?.kindEditor?.area
        documentArea.show(page, root.pages.indexOf(page), false, area && page.document.status === Office.OfficeDocument.Ready ? done => area.whenDrawn(done) : null)
        Office.AppNotifier.shownDocument = page.document
        root.current = page
        page.shown = true
    }
    // The next document along (`step` 1) or the one before (-1), round the end.
    function showNext(step) {
        const count = root.pages.length
        if (count > 1) root.showPage(root.pages[(root.pages.indexOf(root.current) + step + count) % count])
    }
    // After the tab of `after`, or of the one on show; `behind` it.
    function addPage(behind, after) {
        // Made in the window, also when put aside: its dialogs find the window's overlay as they are made.
        const page = pageComponent.createObject(documentArea)
        if (behind && root.current) page.parent = null
        const list = root.pages.slice()
        list.splice(list.indexOf(after ?? root.current) + 1, 0, page)
        root.pages = list
        if (!behind || !root.current) root.showPage(page)
        welcome.close()
        return page
    }
    // `page` moved to be the `to`th along the tabs.
    function movePage(page, to) {
        const list = root.pages.filter(p => p !== page)
        list.splice(Math.max(0, Math.min(to, list.length)), 0, page)
        root.pages = list
    }
    // Gone for good, its neighbour in front if it was; after the last one, the welcome screen.
    function dropPage(page) {
        const at = root.pages.indexOf(page)
        const next = root.pages[at + 1] ?? root.pages[at - 1] ?? null
        root.pages = root.pages.filter(p => p !== page)
        if (page === root.current) {
            page.shown = false
            root.current = null
            if (next) root.showPage(next)
            else root.showWelcome()
        }
        // It is seen while it leaves, which may wait for the next one to be drawn.
        page.destroy(Kirigami.Units.longDuration * 2 + 600)
    }

    // ---- making and opening

    function create(kind) { root.addPage().session.create(kind) }
    function createFrom(file, name) { root.addPage().session.openNew(file, name) }
    // In its document's tab, if that is open.
    function restore(entry) {
        const open = String(entry.document) === "" ? null : root.pageOf(entry.document)
        if (open) root.showPage(open)
        welcome.close();
        (open ?? root.addPage()).session.restore(entry)
    }
    function openFiles(files) {
        let after = null
        files.forEach((file, i) => after = root.openFile(file, i > 0, after))
    }
    // The page a file is open in, also through a link to it.
    function pageOf(file) {
        const real = String(Office.Places.real(file))
        return root.pages.find(p => String(p.document.file) !== "" && String(Office.Places.real(p.document.file)) === real)
    }
    // One already open is shown and not opened twice.
    function openFile(file, behind, after) {
        const real = String(Office.Places.real(file)), open = root.pageOf(file)
        if (open) {
            welcome.close()
            if (!behind) root.showPage(open)
            return open
        }
        const page = root.addPage(behind, after)
        page.session.open(file)
        const left = Office.Recovery.leftBehind().find(r => String(r.document) !== "" && String(Office.Places.real(r.document)) === real)
        if (left) root.offerBack(page, left)
        return page
    }
    // Work a crash left unsaved in the file just opened.
    function offerBack(page, left) {
        const recovery = String(left.recovery)
        Office.AppNotifier.post(Office.AppNotifier.Warning, i18n("“%1” has work that was not saved", page.document.name),
            i18n("It was kept at %1.", root.whenText(left.when)),
            [Office.AppNotifier.action(i18n("Restore"), "document-revert", "restoreLeft", recovery),
             Office.AppNotifier.action(i18n("Discard"), "edit-delete", "discardLeft", recovery)], page.document)
    }
    function whenText(date) { return date.toLocaleString(Qt.locale(), Locale.ShortFormat) }
    Connections {
        target: Office.AppNotifier
        function onActionInvoked(key, arg, document) {
            if (key === "showRecovered") return root.showWelcome("home")
            if (key === "discardLeft") return Office.Recovery.discard(arg)
            if (key !== "restoreLeft") return
            const page = root.pages.find(p => p.document === document), left = Office.Recovery.leftBehind().find(r => String(r.recovery) === arg)
            if (page && left) page.session.restore(left)
        }
    }

    function chooseFile() { openDialog.open() }
    Office.FileChooser {
        id: openDialog
        title: i18nc("@title:window", "Open")
        fileMode: FileDialog.OpenFiles
        nameFilters: Office.FileFormats.openFilters()
        onPicked: (files) => root.openFiles(files)
    }

    // What the command line, or a second start of the application, asks for; false when that is nothing.
    function answer(request) {
        const files = request.files ?? [], template = String(request.template ?? "")
        if (files.length > 0) root.openFiles(files)
        if (template !== "") root.createFrom(template, i18n("Untitled"))
        if (request.kind >= 0) root.create(request.kind)
        return files.length > 0 || template !== "" || request.kind >= 0
    }
    Connections {
        target: Office.Instance
        function onAsked(request) {
            if (!root.answer(request) && request.kind === undefined) root.showWelcome()
            if (root.visibility === Window.Minimized) root.show()
            root.raise()
            root.requestActivate()
        }
    }

    // ---- starting and closing

    // The window comes back as it was left: at the size it had, and maximized if it was.
    Settings {
        id: windowState
        category: "Window"
        property bool maximized: false
        property int width: 0
        property int height: 0
        // The documents open in it, in their tabs' order (a JSON list), and the one on show.
        property string documents: ""
        property string shownDocument: ""
    }
    // What a desktop's title bar and borders take around the window, at most.
    readonly property size frameAllowance: Qt.size(16, 48)
    function restoreWindow() {
        // No larger than the screen it now opens on, which may be smaller or scaled up since.
        if (windowState.width > 0 && windowState.height > 0) {
            const freeWidth = Math.min(Screen.width || Infinity, Screen.desktopAvailableWidth || Infinity)
            const freeHeight = Math.min(Screen.height || Infinity, Screen.desktopAvailableHeight || Infinity)
            root.width = Math.max(root.minimumWidth, Math.min(windowState.width, freeWidth - root.frameAllowance.width))
            root.height = Math.max(root.minimumHeight, Math.min(windowState.height, freeHeight - root.frameAllowance.height))
        }
        if (windowState.maximized) root.showMaximized()
    }
    function rememberWindow() {
        const inFull = root.visibility === Window.FullScreen
        windowState.maximized = root.visibility === Window.Maximized || inFull && root.wasMaximized
        if (root.visibility === Window.Windowed) {
            windowState.width = root.width
            windowState.height = root.height
        }
        const files = root.pages.map(p => String(p.document.file)).filter(f => f !== "")
        windowState.documents = JSON.stringify(files)
        const shown = String((root.shownAtQuit ?? root.current)?.document.file ?? "")
        windowState.shownDocument = files.includes(shown) ? shown : ""
    }
    // The documents that were open as the window closed, in their tabs, the
    // one on show in front; false when there were none still there.
    function reopenLast() {
        let files = []
        try { files = JSON.parse(windowState.documents || "[]") } catch (e) {}
        files = files.filter(f => typeof f === "string" && Office.Places.exists(f))
        if (files.length === 0) return false
        root.openFiles(files)
        root.showPage(root.pages[Math.max(0, files.indexOf(windowState.shownDocument))])
        return true
    }
    function startUp() {
        const left = Office.Recovery.leftBehind()
        const answered = root.answer(root.request)
            || ((root.reopen || Office.AppSettings.startup === "last" && left.length === 0) && root.reopenLast())
        if (!answered && Office.AppSettings.startup === "empty" && left.length === 0) return root.create(Office.OfficeDocument.Text)
        if (!answered) return root.showWelcome("home", true)
        const others = left.filter(r => !root.pages.some(p => String(p.document.file) === String(r.document)))
        if (others.length > 0)
            Office.AppNotifier.post(Office.AppNotifier.Warning, i18n("There is work that was not saved"), i18n("Tokamak Office closed before it was."),
                                    [Office.AppNotifier.action(i18n("Show"), "document-open-recent", "showRecovered")])
    }

    // Closing one document asks about its unsaved changes; closing the window asks each in turn.
    property bool quitting: false
    property bool quitAgreed: false
    property var closesAgreed: []
    // The document on show as the quit began: asking each in turn shows them all.
    property DocumentPage shownAtQuit: null
    function closeDocument(page) {
        if (!page || root.quitting) return
        // Only one that has something to ask comes to the front.
        if (page.document.modified) root.showPage(page)
        welcome.close()
        if (page.session.mayClose()) root.dropPage(page)
    }
    function closeAnswered(page, agreed) {
        if (!root.quitting) {
            if (agreed) root.dropPage(page)
            return
        }
        if (!agreed) {
            // Backed out of: the window stays, and the documents agreed to close ask again next time.
            root.quitting = false
            root.closesAgreed = []
            Office.SystemInfo.restarting = false
            return
        }
        root.closesAgreed = root.closesAgreed.concat([page])
        root.quitNext()
    }
    function quitNext() {
        for (;;) {
            const next = root.pages.find(p => !root.closesAgreed.includes(p))
            if (!next) break
            // One with nothing to ask is not shown for it.
            if (next.document.modified || next.document.saving) { root.showPage(next); welcome.close() }
            if (!next.session.mayClose()) return
            root.closesAgreed = root.closesAgreed.concat([next])
        }
        root.quitting = false
        root.quitAgreed = true
        // Agreed to inside the window's own close, that close goes through: another would be ignored.
        if (!root.closingNow) root.close()
    }
    // Set while the window's own close asks: everything agreed to at once lets that close through.
    property bool closingNow: false
    onClosing: (close) => {
        if (!root.quitAgreed) {
            root.closingNow = true
            root.askToQuit()
            root.closingNow = false
        }
        close.accepted = root.quitAgreed
        if (!close.accepted) return
        root.quitAgreed = false
        root.rememberWindow()
        // Settings, on its own, would keep the application running.
        Qt.callLater(Qt.quit)
    }
    function askToQuit() {
        // Asked again while the questions are up, it carries on with them.
        if (!root.quitting) {
            root.quitting = true
            root.closesAgreed = []
            root.shownAtQuit = root.current
        }
        root.quitNext()
    }
    // Settings' Restart Now: a quit, asking about every document as Quit
    // does, after which the application starts again with them.
    function restart() {
        Office.SystemInfo.restarting = true
        root.askToQuit()
    }

    property bool wasMaximized: false
    function toggleFullScreen() {
        if (root.visibility === Window.FullScreen) return root.wasMaximized ? root.showMaximized() : root.showNormal()
        root.wasMaximized = root.visibility === Window.Maximized
        root.showFullScreen()
    }

    // ---- what is over the documents

    readonly property DocumentActions actions: DocumentActions {
        window: root
        page: root.current
    }
    Binding { target: Office.CommandCatalog; property: "taken"; value: Office.Keymap.takenKeys }
    // What is changed in the settings reaches every document at once, and those opened from then on.
    readonly property string engineSettings: JSON.stringify([Office.AppSettings.author, Office.AppSettings.initials, Office.AppSettings.units, Office.AppSettings.spelling,
        Office.AppSettings.autocorrect, Office.AppSettings.corrected, Office.AppSettings.autocomplete, Office.AppSettings.autoFormat, Office.AppSettings.language,
        Office.AppSettings.darkPages, Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor)])
    onEngineSettingsChanged: if (root.started) { applySoon.restart(); Office.EngineSettings.renew() }
    property bool started: false
    Connections {
        target: Office.CommandCatalog
        function onReadyChanged() { applySoon.restart() }
    }
    Timer {
        id: applySoon
        // Written down by then.
        interval: 800
        onTriggered: root.pages.forEach(p => Office.EngineSettings.apply(p.document))
    }
    WindowKeys {
        actions: root.actions
        covered: welcome.opened
        onFindRequested: root.current.editor.header.startFind()
        onMenuRequested: root.current.editor.header.openFileMenu()
    }
    Office.MenuLoader {
        id: fileMenu
        sourceComponent: FileMenu { actions: root.actions }
    }
    Office.DialogLoader {
        id: commandFinder
        host: documentArea
        sourceComponent: CommandPopup { actions: root.actions }
    }

    function showWelcome(page, atOnce) {
        welcome.open(root.current ? root.document.name : "", !!atOnce)
        if (page) welcome.choosePage(page)
    }

    // `category` is the page to show, as SettingsWindow names them.
    function showSettings(category) {
        settingsLoader.active = true
        settingsLoader.item.showCategory(category || "")
    }
    Office.WindowContext.onSettingsRequested: (category) => root.showSettings(category)
    Loader {
        id: settingsLoader
        active: false
        sourceComponent: Office.SettingsWindow {
            id: settingsWindow
            document: root.actions.ready ? root.document : null
            // Their questions are asked in this window, which it is always in front of.
            onRestartRequested: { settingsWindow.close(); root.restart() }
            onQuitRequested: { settingsWindow.close(); root.close() }
        }
    }

    // A text field lets go of the keys when the pointer is pressed elsewhere.
    Office.FieldFocus { window: root }

    pageStack.initialPage: Page {
        padding: 0
        // The window's own shows: its style may draw the header and the footer as one with the title bar.
        background: null
        // Kirigami's page row takes for granted that a page has these, as a Kirigami.Page does.
        Kirigami.ColumnView.globalHeader: Item {}
        Kirigami.ColumnView.globalFooter: Item {}

        // The welcome screen, or in its place the documents.
        Office.PageStack {
            id: places
            anchors.fill: parent
            currentIndex: 1

            Office.WelcomeScreen {
                id: welcome
                actions: root.actions
                onSettingsRequested: (category) => root.showSettings(category)
                onCreateRequested: (kind) => root.create(kind)
                onTemplateRequested: (file, name) => root.createFrom(file, name)
                onRestoreRequested: (entry) => root.restore(entry)
                onOpenRequested: (files) => root.openFiles(files)
                onOpenedChanged: {
                    places.show(opened ? welcome : documents, opened ? 0 : 1, atOnce)
                    // Gone, the keys are the document's again.
                    if (!opened) Qt.callLater(() => root.current?.focusDocument())
                }
            }
            ColumnLayout {
                id: documents
                spacing: 0

                DocumentTabBar {
                    visible: root.pages.length > 1
                    Layout.fillWidth: true
                    pages: root.pages
                    current: root.current
                    onActivated: (page) => root.showPage(page)
                    onCloseRequested: (page) => root.closeDocument(page)
                    onMoveRequested: (page, to) => root.movePage(page, to)
                }
                // Out of the window while another shows, a document's keys and views stand down.
                Office.PageStack {
                    id: documentArea
                    aside: null
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }
        }

        // Documents dropped on the tabs or the commands; the document itself takes those dropped on it.
        DropArea {
            anchors.fill: parent
            z: -1
            onEntered: (drag) => drag.accepted = drag.hasUrls
            onDropped: (drop) => { root.openFiles(drop.urls); drop.accept(Qt.CopyAction) }
        }

        // Where AppNotifier's messages are drawn: under the header of the document shown, which makes room for them.
        NotificationArea {
            id: messages
            y: documentArea.y + (root.current?.editor.messagesTop ?? 0)
            width: parent.width
            visible: !welcome.opened && hasMessages
            passiveHost: root
        }
    }
}
