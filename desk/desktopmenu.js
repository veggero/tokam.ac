// The menus of the desktop and of the icons on it, entry by entry as in Plasma: what the page cannot do is there too, but switched off.
import { h, icon, boxIn } from "./kit.js";
import { setWall } from "./state.js";
import { USER } from "./data.js";
import * as fs from "./files.js";
import { paste, take } from "./filemanager.js";
const off = (label, icon, more) => ({ label, icon, off: true, ...more }), sep = { sep: 1 };
export const place = l => l.map(n => "/home/" + USER.name.split(" ")[0].toLowerCase() + n.path).join("\n");
// make(name, text) says what a new file or folder does; open is told while the entries are shown, and gives what ends it
const create = (make, notes, open) => ({ label: "Create New", icon: "document-new", open, sub: [{ label: "Folder…", icon: "folder", shortcut: "Ctrl+Shift+N", do: () => make("New Folder") }, sep, { label: "Text File…", icon: "text-plain", do: () => make("Text File.txt", "") }, off("Empty File…", "application-x-zerosize"), off("HTML File…", "text-html"), sep, off("Link to Location (URL)…", "text-html"), off("Link to File or Directory…", "emblem-symbolic-link"), off("Link to Application…", "system-run"), ...notes ? [sep, off("Sticky Note", "knotes")] : []] });
const COLOURS = ["red", "yellow", "orange", "green", "cyan"];

export function iconMenu(I, n, l) {
  const { desk } = I, dir = fs.node("/Desktop"), many = l.length > 1, copy = t => desk.panel.copy(t), app = desk.apps[n.kids ? "files" : n.wall ? "viewer" : "editor"];
  const top = many ? [{ label: "Open", do: () => l.forEach(n => I.open(n)) }, off("Open With…", "system-run")] : n.kids ? [{ label: "Open Folder With", icon: "system-run", sub: [{ label: app.name, icon: app.icon, do: () => I.open(n) }, sep, off("Other Application…", "system-run")] }, sep, create((name, text) => fs.create(n, name, text))]
    : [{ label: "Open with " + app.name, icon: app.icon, do: () => I.open(n) }, off("Open With…", "system-run")];
  const out = () => { const at = I.at.get(n), d = fs.create(dir, "New Folder"); fs.move(l, d); I.put([d], [at]); I.rename(d); };
  return [...top, sep, { label: "Cut", icon: "edit-cut", shortcut: "Ctrl+X", do: () => take(desk, l, true) }, { label: "Copy", icon: "edit-copy", shortcut: "Ctrl+C", do: () => take(desk, l) }, { label: "Copy Location", icon: "edit-copy-path", shortcut: "Ctrl+Alt+C", off: many, do: () => copy(place(l)) }, { label: "Duplicate Here", icon: "edit-duplicate", shortcut: "Ctrl+D", do: () => fs.duplicate(l, dir) },
    (n.kids || many) && { label: "Paste", icon: "edit-paste", shortcut: "Ctrl+V", off: many || !desk.files, do: () => paste(desk, n) }, { label: "Rename…", icon: "edit-rename", shortcut: "F2", off: many, do: () => I.rename(n) }, sep, { label: "Move to Trash", icon: "user-trash", shortcut: "Del", do: () => fs.toTrash(l) }, sep,
    ...n.kids && !many ? [off("Open Terminal Here", "utilities-terminal"), { el: h(`<div class="k-menu-row" aria-hidden="true">${COLOURS.map(c => `<span>${icon("folder-" + c, 16)}</span>`).join("")}<span class="more">Other<i></i></span></div>`) }] : [{ label: "Move to New Folder…", icon: "folder-new", do: out }],
    n.wall && !many && { label: "Set as Wallpaper", icon: "viewimage", sub: [{ label: "Desktop", do: () => setWall(n.wall) }, off("Lockscreen"), off("Both")] },
    { label: "Activities", icon: "activities", sub: [off("Link to the current activity", "list-add"), { head: "Link to:" }, off("Default", "activities")] }, !many && { label: "Assign Tags", icon: "tag", sub: [off("Edit tags…", "tag-new")] },
    (!n.kids || many) && { label: "Share", icon: "document-share", sub: [{ label: "Copy to Clipboard", icon: "edit-copy", off: many || n.text === undefined, do: () => copy(n.text) }, off("Send via Bluetooth…", "preferences-system-bluetooth"), off("Send via Email…", "mail-message"), off("Upload to Nextcloud…", "")] }, sep, off("Properties", "document-properties", { shortcut: "Alt+Return" })];
}

const KINDS = [["Name", "name"], ["Size", "size"], ["Type", "type"], ["Date", "time"]];
export function freeMenu(I, cell) {
  const { desk } = I, one = (label, on, how, more) => ({ label, radio: on, do: () => I.arrange(how), ...more }), box = (label, icon, key, more) => ({ label, icon, on: !!I[key], do: () => I.arrange({ [key]: !I[key] }), ...more }), no = (label, icon, key) => ({ ...box(label, icon, key), on: !I[key] });
  const done = fs.canUndo();
  return [create((name, text) => I.make(name, text, cell), true, () => I.aim([cell])), { label: "Paste", icon: "edit-paste", shortcut: "Ctrl+V", off: !desk.files, do: () => paste(desk, fs.node("/Desktop")) }, { label: done ? "Undo: " + ({ "Move to Trash": "Trash", Paste: "Copy" }[done] ?? done) : "Undo", icon: "edit-undo", shortcut: "Ctrl+Z", off: !done, do: fs.undoLast },
    { label: "Icons", icon: "view-list-icons", sub: [
      { label: "Sort By", icon: "view-sort", sub: [one("Unsorted", !I.by, { by: undefined }), ...KINDS.map(([l, by]) => one(l, I.by === by, { by })), sep, ...I.by ? [] : [...KINDS.map(([l, by]) => ({ label: "Arrange by " + l, off: I.locked, do: () => I.once(by) })), sep], box("Descending", undefined, "desc"), no("Folders First", undefined, "mixed")] },
      { label: "Icon Size", icon: "transform-scale", sub: [22, 32, 48, 64, 96, 128, 160, 192, 224, 256].map(s => ({ label: s + "px", radio: s === 64, off: s !== 64 })) },
      { label: "Arrange", icon: "object-rows", sub: [one("In Rows", !I.down, { down: false }), one("In Columns", !!I.down, { down: true })] }, { label: "Sort Alignment", icon: "align-horizontal-left", sub: [one("Left-to-Right", !I.rtl, { rtl: false }), one("Right-to-Left", !!I.rtl, { rtl: true })] },
      no("Show Previews", "view-preview", "plain"), off("Stack Files by Type", "view-group", { on: false }), off("Snap to Grid", "snap-grid-guide-intersections", { on: true }), box("Locked", "lock", "locked"), no("Show Icons", "view-visible", "bare")] },
    sep, { label: "Enter Edit Mode", icon: "document-edit", off: !desk.edit || desk.small, do: () => desk.edit() }, sep, { label: "Configure Desktop…", icon: "preferences-desktop-wallpaper", shortcut: "Ctrl+Shift+D", do: () => desk.open("settings", "wallpaper") }, off("Display Configuration", "preferences-desktop-display")];
}
