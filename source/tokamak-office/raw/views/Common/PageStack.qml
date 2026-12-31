// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls

// Pages of which one shows, such as those of tabs. They change as the style does it, from the side they are on. Every
// page is made once and put `aside` while another shows. They are the children, of which `currentIndex` shows, or are
// given to show().
StackView {
    id: stack

    default property list<Item> pages
    property int currentIndex: -1
    readonly property Item page: stack.currentItem?.page ?? null
    // Where the page is among the others.
    property int place: -1
    property Item aside: shelf
    Item { id: shelf; parent: stack; visible: false }

    // Room for the largest, so that nothing around them changes its size with them.
    implicitWidth: Math.max(stack.currentItem?.implicitWidth ?? 0, ...Array.from(stack.pages, page => page.implicitWidth))
    implicitHeight: Math.max(stack.currentItem?.implicitHeight ?? 0, ...Array.from(stack.pages, page => page.implicitHeight))

    onCurrentIndexChanged: stack.follow()
    Component.onCompleted: {
        for (const page of stack.pages) if (page !== stack.page) stack.putAside(page)
        stack.follow()
    }
    function putAside(page) {
        page.visible = false
        page.anchors.fill = undefined
        page.parent = stack.aside
    }
    function follow() { if (stack.pages[stack.currentIndex]) stack.show(stack.pages[stack.currentIndex], stack.currentIndex) }

    // `page`, whose place is the `at`th. With `ready` it comes once that calls the function it is given: until then it is
    // there without being seen.
    function show(page: Item, at: int, atOnce = false, ready = null) {
        const how = atOnce || !stack.page || !stack.visible ? StackView.Immediate : at > stack.place ? StackView.PushTransition : StackView.PopTransition
        stack.place = at
        if (stack.coming && stack.coming !== page) stack.putAside(stack.coming)
        stack.coming = null
        if (page === stack.page) return
        if (!ready || how === StackView.Immediate) return stack.turn(page, how)
        stack.coming = page
        page.parent = wings
        page.anchors.fill = wings
        page.visible = true
        ready(() => {
            if (stack.coming !== page) return
            stack.coming = null
            stack.turn(page, how)
        })
    }
    property Item coming: null
    Item { id: wings; parent: stack; anchors.fill: parent; z: -1; opacity: 0 }
    function turn(page, how) {
        // What has the keys keeps them when it is the same page that comes again, or one that had them while it waited.
        const active = stack.Window.activeFocusItem
        let around = active
        while (around && around !== page) around = around.parent
        stack.replace(null, sheet, { page: page }, how)
        if (around) active.forceActiveFocus()
    }

    // The page stays, and what is on it becomes something else in work(done), which calls done() once that is there.
    // Until then the page is seen as it was.
    function change(forward: bool, work) {
        const from = stack.currentItem
        const go = () => {
            const mine = from.picture
            work(() => { if (from && stack.currentItem === from && from.picture === mine) stack.turn(from.page, forward ? StackView.PushTransition : StackView.PopTransition) })
        }
        // One asked for just before this comes first.
        from?.picture?.take()
        if (!from || !stack.visible || stack.busy || from.picture) return work(() => {})
        from.picture = still.createObject(from, { sourceItem: from.page, taken: go })
    }
    Component {
        id: still
        ShaderEffectSource {
            property var taken
            function take() {
                const go = taken
                taken = null
                go?.()
            }
            anchors.fill: parent
            z: 1
            live: false
            onScheduledUpdateCompleted: take()
            // A window that is not drawn takes no pictures.
            Timer { running: true; interval: 100; onTriggered: parent.take() }
        }
    }

    Component {
        id: sheet
        Item {
            id: holder
            property Item page
            property Item picture: null
            implicitWidth: holder.page?.implicitWidth ?? 0
            implicitHeight: holder.page?.implicitHeight ?? 0
            Component.onCompleted: {
                holder.page.anchors.fill = undefined
                holder.page.parent = holder
                holder.page.anchors.fill = holder
                holder.page.visible = true
            }
            StackView.onRemoved: if (holder.page?.parent === holder) stack.putAside(holder.page)
        }
    }
}
