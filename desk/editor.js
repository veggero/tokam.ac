// Example Text Editor: one text, undo, and it says whether it is saved.
import { h, enable } from "./kit.js";
import { base, tool, ask, whole } from "./app.js";
import * as fs from "./files.js";

export default { name: "Example Text Editor", about: "Notes and texts", icon: "example.editor", cat: "Utilities", cls: "x-app editor", w: 600, h: 420, minW: 360, minH: 240, words: "write notes text",
  build(win, node, desk) {
    const bar = h(`<div class="x-bar"></div>`), t = h(`<textarea class="x-text" aria-label="Text" spellcheck="false" wrap="soft"></textarea>`), says = h(`<span class="x-says"></span>`); let saved = "";
    const name = () => node?.name ?? "Untitled", dirty = () => t.value !== saved, fresh = () => desk.open("editor");
    const show = () => { win.title(`${name()} — Example Text Editor`); enable(save, dirty() || !node); enable(back, past.length); enable(again, next.length); says.textContent = dirty() ? "Not saved" : node ? "Saved" : ""; };
    const keep = then => { if (!node?.up) return naming(then); fs.write(node, t.value); saved = t.value; show(); then?.(); };
    const naming = then => { const f = h(`<label class="x-field"><input type="text" value="Untitled.txt" aria-label="Name" spellcheck="false" autocomplete="off"></label>`), i = f.firstElementChild, done = () => { const v = i.value.trim().replaceAll("/", "-"); if (v) { node = fs.create(fs.node("/Documents") ?? fs.node(""), v, ""); keep(then); } };
      i.addEventListener("keydown", e => { if (e.key === "Enter") { e.preventDefault(); win.ask.end(done); } }); ask(win, { title: "Save in Documents", put: f, focus: i, buttons: [["Save", "document-save", done], ["Cancel", "dialog-cancel"]] }); i.select(); };
    // its own undo: a word or so at a time, and it lasts after saving
    let past = [], next = [], now = { v: "", s: 0 }, kind, when = 0; const typed = e => { const T = performance.now(), k = e?.inputType, go = k && k === kind && T - when < 1200 && !/\s/.test(e.data ?? "") && k !== "insertLineBreak"; if (!go) past.push(now); now = { v: t.value, s: t.selectionStart }; next = []; kind = k; when = T; };
    const step = (from, to) => { win.focus(); if (!from.length) return; to.push(now); now = from.pop(); t.value = now.v; t.setSelectionRange(now.s, now.s); kind = null; show(); }, undo = () => step(past, next), redo = () => step(next, past);
    const save = tool("document-save", "Save", () => { keep(); win.focus(); }, 1), back = tool("edit-undo", "Undo", undo), again = tool("edit-redo", "Redo", redo);
    bar.append(tool("document-new", "New", fresh, 1), save, h(`<i class="x-sep"></i>`), back, again, h(`<span class="grow"></span>`), says); win.body.append(bar, t); whole(bar);
    t.addEventListener("beforeinput", e => { const k = { historyUndo: undo, historyRedo: redo }[e.inputType]; if (k) { e.preventDefault(); k(); } }); t.addEventListener("input", e => { typed(e); show(); });
    // Tab is a character here; Shift+Tab leaves, and so does Tab after Escape
    let out; t.addEventListener("keydown", e => { if (e.key === "Tab" && !out && !e.shiftKey && !e.ctrlKey && !e.altKey && !e.metaKey) { e.preventDefault(); t.setRangeText("\t", t.selectionStart, t.selectionEnd, "end"); t.dispatchEvent(new InputEvent("input", { inputType: "insertText", data: "\t", bubbles: true })); } else if (e.key !== "Shift") out = e.key === "Escape"; }); t.addEventListener("blur", () => { out = false; });
    const copy = () => { const s = t.value.slice(t.selectionStart, t.selectionEnd); if (s) desk.panel.copy(s); }; t.addEventListener("copy", copy); t.addEventListener("cut", copy);
    win.box.addEventListener("keydown", e => { const f = !win.ask && (e.ctrlKey || e.metaKey) && { s: () => keep(), z: e.shiftKey ? redo : undo, y: redo, n: fresh }[e.key.toLowerCase()]; if (f) { e.preventDefault(); f(); } });
    win.paste = c => { win.focus(); t.setRangeText(c, t.selectionStart, t.selectionEnd, "end"); typed(); show(); };     // the clipboard's history too pastes into the window that has the focus
    t.addEventListener("contextmenu", e => { const s = t.selectionStart !== t.selectionEnd; desk.menu([{ label: "Undo", icon: "edit-undo", shortcut: "Ctrl+Z", off: !past.length, do: undo }, { label: "Redo", icon: "edit-redo", shortcut: "Ctrl+Shift+Z", off: !next.length, do: redo }, { sep: 1 }, { label: "Cut", icon: "edit-cut", shortcut: "Ctrl+X", off: !s, do: () => { copy(); win.paste(""); } }, { label: "Copy", icon: "edit-copy", shortcut: "Ctrl+C", off: !s, do: copy }, { label: "Paste", icon: "edit-paste", shortcut: "Ctrl+V", off: !desk.panel.clips.length, do: () => win.paste(desk.panel.clips[0]) }, { label: "Delete", icon: "edit-delete", shortcut: "Del", off: !s, do: () => win.paste("") }, { sep: 1 }, { label: "Select All", icon: "edit-select-all", shortcut: "Ctrl+A", off: !t.value, do: () => { win.focus(); t.select(); } }], e, { cls: "x-menu" }); });
    const leave = () => desk.close(win, true); win.asks = () => !!win.ask || (dirty() && ask(win, { title: "Save Changes?", text: `“${name()}” was changed and is not saved.`, buttons: [["Save", "document-save", () => keep(leave)], ["Discard", "edit-delete", leave], ["Cancel", "dialog-cancel"]] }));
    win.take = n => { node = n; t.value = saved = n?.text ?? ""; t.setSelectionRange(0, 0); past = []; next = []; now = { v: saved, s: 0 }; kind = null; show(); }; win.take(node); win.gone = fs.listen(show); win.node = () => node; win.focus = () => (win.ask ? win.ask.el.querySelector("input") ?? win.ask.el : t).focus({ preventScroll: true }); base(win, desk);
  } };
