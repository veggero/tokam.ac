// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The editor of one document: its header, the commands of the tab shown, and
// the body and the footer of the document's kind (WriterEditor, CalcEditor,
// ImpressEditor), which say what tabs there are:
//   tabs: [{ id, text, row: Component }]     the ones always there
//   contextTabs: [{ id, text, row }]         the ones of what is selected
//   footer: Component     trailing: Component     view: the DocumentView
Item {
    id: editor

    required property Office.OfficeDocument document
    property string currentTab: "home"
    readonly property Item kindEditor: kindLoader.item
    readonly property Item view: editor.kindEditor?.view ?? null
    signal fileMenuRequested(Item button)
    signal openRequested(url file)
    // The field a command is looked for in has the keys.
    signal findRequested(Item field)
    signal propertiesRequested()
    readonly property alias header: header
    // Where the window's messages go, under the header and its commands, and the room they take there.
    readonly property real messagesTop: messageRoom.y
    property alias messagesHeight: messageRoom.implicitHeight

    Office.Editing.document: editor.document
    Office.Editing.view: editor.view
    Office.Editing.editor: editor

    // Those of what is selected stay for a moment: a click elsewhere in it lets go of it first.
    readonly property var contextTabs: editor.kindEditor?.contextTabs ?? []
    property var heldTabs: []
    onContextTabsChanged: if (editor.contextTabs.length) { letGo.stop(); editor.heldTabs = editor.contextTabs } else letGo.restart()
    Timer { id: letGo; interval: 300; onTriggered: editor.heldTabs = editor.contextTabs }
    readonly property var tabs: editor.kindEditor ? [...editor.kindEditor.tabs, ...editor.heldTabs] : []
    // The tab of an object goes when the object is let go, and is back if that was only for the moment.
    property string leftTab: ""
    Timer { id: forgetting; interval: 2000; onTriggered: editor.leftTab = "" }
    onTabsChanged: {
        const has = id => editor.tabs.some(t => t.id === id)
        if (editor.leftTab && has(editor.leftTab)) {
            if (editor.currentTab === editor.previousTab) editor.currentTab = editor.leftTab
            editor.leftTab = ""
        } else if (editor.tabs.length && !has(editor.currentTab)) {
            editor.leftTab = editor.currentTab
            forgetting.restart()
            editor.currentTab = editor.previousTab
        }
    }
    property string previousTab: "home"
    function pickTab(id) {
        if (editor.kindEditor.tabs.some(t => t.id === id)) editor.previousTab = id
        editor.currentTab = id
    }
    function turn(by) { editor.document.call("objects.turn", { by: by, title: i18nc("@action:undo", "Rotation") }) }
    // The numbers of the chart selected.
    function editChart() { chartData.load().open() }
    Office.DialogLoader { id: chartData; host: editor; sourceComponent: Office.ChartDataDialog { document: editor.document } }
    function find() { editor.view?.parent.find() }
    function findNext(backward) { editor.view?.parent.findNext(backward) }
    function replace() { editor.view?.parent.replace() }
    // What LibreOffice leaves to the window: the editor of the kind has its own, by the command's name.
    readonly property var own: Object.assign({
        SearchDialog: editor.replace,
        SetDocumentProperties: () => editor.propertiesRequested(),
        InsertGraphic: (given) => given?.FileName ? editor.document.run("InsertGraphic", given) : pictures.insert(),
        AutoCorrectDlg: () => corrections.load().open(),
        // LibreOffice's own turn only a picture of a text.
        RotateLeft: () => editor.turn(90),
        RotateRight: () => editor.turn(-90)
    }, editor.kindEditor?.presenter?.own, editor.kindEditor?.own)
    // Commands of a color, which wait for one when they are run by name.
    readonly property var ofColor: ["FontColor", "Color", "CharBackColor", "BackgroundColor", "FillColor", "XLineColor", "TableCellBackgroundColor"]
    // `at` is where on the document, in twips, for what is dropped there.
    function run(command, args, at) {
        const name = command.replace(/^\.uno:/, "")
        const own = editor.own[name]
        if (own) own(args, at)
        else if (!args && editor.ofColor.includes(name)) colors.load().askFor(name)
        else editor.document.run(command, args ?? {})
    }
    readonly property alias pictures: pictures
    Office.PictureFiles { id: pictures; document: editor.document; place: (file) => editor.run("InsertGraphic", { FileName: file }) }
    Office.DialogLoader { id: corrections; host: editor; sourceComponent: Office.CorrectionsDialog {} }
    Office.DialogLoader {
        id: colors
        host: editor
        sourceComponent: Office.ColorWindow {
            id: colorWindow
            function askFor(command) {
                asked.name = command
                const now = parseInt(asked.value)
                title = Office.CommandCatalog.label(command, editor.document.kind)
                ask(isNaN(now) || now < 0 ? "#3daee9" : "#" + now.toString(16).padStart(6, "0"))
            }
            transientParent: editor.Window.window
            onAccepted: asked.trigger({ [asked.name.replace(".uno:", "") + ".Color"]: { type: "long", value: parseInt(hexText.slice(1), 16) } })
            onClosing: editor.focusDocument()
            readonly property Office.OfficeCommand asked: Office.OfficeCommand { document: editor.document }
        }
    }
    function focusDocument() { (editor.kindEditor?.focusTarget ?? editor.view)?.forceActiveFocus(Qt.OtherFocusReason) }
    // The keyboard goes round the parts of the window, the document among them.
    function goToPart(by) {
        const panels = editor.kindEditor.panels
        const parts = [header, commands, panels?.leftPane, editor.view, panels?.rightPane, footer]
        const within = (part, item) => { while (item && item !== part) item = item.parent; return !!item }
        const at = parts.findIndex(part => part && within(part, editor.Window.activeFocusItem))
        for (let n = 1; n <= parts.length; ++n) {
            const part = parts[((at < 0 ? 3 : at) + by * n + parts.length) % parts.length]
            if (part === editor.view) return editor.focusDocument()
            const first = part?.visible ? part.nextItemInFocusChain(true) : null
            if (first && within(part, first)) return first.forceActiveFocus(by < 0 ? Qt.BacktabFocusReason : Qt.TabFocusReason)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Office.EditorHeader {
            id: header
            Layout.fillWidth: true
            tabs: editor.tabs
            currentTab: editor.currentTab
            onTabPicked: (id) => editor.pickTab(id)
            onFileMenuRequested: (button) => editor.fileMenuRequested(button)
            onFindRequested: (field) => editor.findRequested(field)
            trailing: Loader {
                id: trailing
                sourceComponent: editor.kindEditor?.trailing ?? null
                Binding { target: trailing.item; property: "display"; value: header.buttonDisplay; when: trailing.item }
            }
        }

        // The commands of the tab shown. Each row is made the first time its tab is.
        Item {
            id: commands
            Layout.fillWidth: true
            Layout.preferredHeight: header.commandsShown ? rows.implicitHeight + rows.y * 2 : 0
            visible: Layout.preferredHeight > 0
            clip: true
            Item {
                id: rows
                x: Kirigami.Units.largeSpacing
                y: Kirigami.Units.largeSpacing
                width: parent.width - x * 2
                implicitHeight: Office.SettingStyle.fieldHeight
                height: implicitHeight
                Repeater {
                    model: editor.tabs
                    Loader {
                        required property var modelData
                        readonly property bool shown: modelData.id === editor.currentTab
                        property bool wanted: false
                        onShownChanged: if (shown) wanted = true
                        Component.onCompleted: if (shown) wanted = true
                        anchors.fill: parent
                        active: wanted
                        visible: shown
                        sourceComponent: modelData.row
                    }
                }
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Item { id: messageRoom; Layout.fillWidth: true }

        Loader {
            id: kindLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true
            active: editor.document.status === Office.OfficeDocument.Ready
            source: {
                switch (editor.document.kind) {
                case Office.OfficeDocument.Text: return Qt.resolvedUrl("../Writer/WriterEditor.qml")
                case Office.OfficeDocument.Spreadsheet: return Qt.resolvedUrl("../Calc/CalcEditor.qml")
                case Office.OfficeDocument.Presentation:
                case Office.OfficeDocument.Drawing: return Qt.resolvedUrl("../Impress/ImpressEditor.qml")
                }
                return ""
            }
            onLoaded: editor.focusDocument()
        }

        Loader {
            id: footer
            Layout.fillWidth: true
            active: !!editor.kindEditor?.footer
            sourceComponent: editor.kindEditor?.footer ?? null
        }
    }

    Office.EditorKeys { editor: editor }
    Office.DialogHost { anchors.fill: parent }
    Office.DocumentMenu {}

    BusyIndicator {
        anchors.centerIn: parent
        // Not for a document that opens at once.
        visible: waited.up && editor.document.status === Office.OfficeDocument.Loading
        running: visible
        Office.Moment { id: waited; property bool past: false; interval: 400 }
    }
}
