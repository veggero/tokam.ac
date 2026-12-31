// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// A document's comments, each with the replies to it, and what can be done to them.
QtObject {
    id: root

    property Office.OfficeDocument document: Office.Editing.document
    readonly property var kind: root.document?.kind
    readonly property bool texts: root.kind === Office.OfficeDocument.Text
    readonly property bool sheets: root.kind === Office.OfficeDocument.Spreadsheet
    readonly property bool slides: root.kind === Office.OfficeDocument.Presentation
    // [{ id, author, time, text (HTML), resolved, raw, replies: [the same] }]
    readonly property var threads: {
        const all = (root.document?.comments ?? []).map(c => ({
            id: String(c.id), parent: String(c.parentId ?? c.parent ?? 0), author: c.author ?? "", time: new Date(String(c.dateTime ?? "").replace(",", ".")),
            text: c.html ?? root.escaped(c.text ?? ""), resolved: c.resolved === "true" || c.resolved === true, raw: c, replies: []
        }))
        const byId = {}
        for (const comment of all) byId[comment.id] = comment
        const top = c => { let at = c, hops = 0; while (byId[at.parent] && at.parent !== at.id && hops++ < 50) at = byId[at.parent]; return at }
        const roots = []
        for (const comment of all) {
            const first = top(comment)
            if (first === comment) roots.push(comment)
            else first.replies.push(comment)
        }
        return roots
    }

    function escaped(text) { return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\n/g, "<br>") }
    function plain(html) { return html.replace(/<br\s*\/?>|<\/(div|p)>(?=.)/gi, "\n").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&nbsp;/g, " ").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&").trim() }
    function add(text) { root.slides ? root.document.call("impress.comment", { text: text }) : root.document.run("InsertAnnotation", { Text: text }) }
    // The comments of cells have none.
    readonly property bool replies: !root.sheets
    function reply(id, text) {
        // A comment of a slide has no others under it: LibreOffice would put the answer in its place.
        if (root.slides) return root.document.call("impress.author", {}, name => root.edit(id, root.plain(root.threads.find(one => one.id === id).text) + "\n\n" + i18nc("an answer in a comment: who wrote it, and what", "%1: %2", name, text)))
        root.document.run(root.texts ? "ReplyComment" : "ReplyNote", { Id: String(id), Text: text })
    }
    function edit(id, text) { root.document.run(root.sheets ? "EditNote" : "EditAnnotation", { Id: String(id), Text: text }) }
    function remove(id) { root.document.run(root.texts ? "DeleteComment" : root.sheets ? "DeleteNote" : "DeleteAnnotation", { Id: String(id) }) }
    function removeThread(id) { root.texts ? root.document.run("DeleteCommentThread", { Id: String(id) }) : root.remove(id) }
    function resolve(id) { root.document.run("ResolveCommentThread", { Id: String(id) }) }
}
