// Example File Manager: places, a path, icons or a list, search. What the desktop does with files is here too.
import { h, icon, esc, act, enable, boxIn, dp } from "./kit.js";
import { clamp, turn, SPRING } from "./motion.js";
import { calm } from "./state.js";
import { follow, fade } from "./hand.js";
import { base, tool, row, ask, whole, slides } from "./app.js";
import * as fs from "./files.js";

// files that are cut are pale until they are pasted
export const take = (desk, list, cut) => { if (!list.length) return; desk.files = { list, cut }; fs.tell(); }, pale = (desk, n) => desk.files?.cut && desk.files.list.includes(n) ? " cut" : "";
export const paste = (desk, dir) => { const f = desk.files; if (!f || !dir) return []; if (!f.cut) return fs.duplicate(f.list, dir); desk.files = null; fs.move(f.list, dir); fs.tell(); return f.list; };
// where files that are dragged would go: a folder, a place, the folder a window shows, the desktop
export function dropAt(e, list) {
  const u = document.elementFromPoint(e.clientX, e.clientY), o = u?.closest("[role=option]"), n = o?.node, p = u?.closest("[data-p]"), v = u?.closest(".x-files"), d = u?.closest(".deskicons");
  if (n?.kids && !list.includes(n) && n.up !== fs.bin()) return { el: o, to: n }; if (p) return { el: p, to: fs.node(p.dataset.p) }; if (v) return { to: v.folder(), all: true }; if (d) return { to: fs.node("/Desktop"), icons: d.icons, all: true };
}
export function drop(desk, list, t, e) { if (!t?.to || !list.length) return; const l = list.filter(n => n.up !== t.to); if (l.length) t.to === fs.bin() ? fs.toTrash(l) : fs.move(l, t.to); if (t.icons && !t.icons.by) t.icons.put(list, list.map(() => t.icons.cell(desk.scale(e)))); }
// the name becomes a field; Enter keeps, Escape leaves it. done(true): it was one of these keys, so the keyboard goes back
export function editName(el, n, done) {
  const i = h(`<label class="x-field"><input type="text" aria-label="Name" spellcheck="false" autocomplete="off"></label>`), f = i.firstElementChild; f.value = n.name; el.replaceChildren(i); f.focus({ preventScroll: true }); const dot = n.kids ? -1 : n.name.lastIndexOf("."); f.setSelectionRange(0, dot > 0 ? dot : n.name.length); let over = false;
  const end = (ok, key) => { if (over) return; over = true; const v = f.value; el.textContent = n.name; if (ok) fs.rename(n, v); done?.(key); }; f.addEventListener("blur", () => end(true)); for (const k of ["pointerdown", "click", "dblclick", "contextmenu"]) i.addEventListener(k, e => e.stopPropagation());
  f.addEventListener("keydown", e => { if (e.key === "Tab") return; e.stopPropagation(); if (e.key === "Enter") end(true, true); if (e.key === "Escape") { e.preventDefault(); end(false, true); } });
}
export const undoItem = () => ({ label: fs.canUndo() ? "Undo " + fs.canUndo().replace(/^(Create) .*/, "$1") : "Undo", icon: "edit-undo", off: !fs.canUndo(), do: fs.undoLast });
const CELL = 116, SORT = [["name", "Name"], ["size", "Size"], ["time", "Modified"]];

export default { name: "Example File Manager", about: "Files and folders", icon: "example.files", cat: "System", cls: "x-app files", w: 780, h: 500, minW: 430, minH: 300, words: "folders documents",
  build(win, path = "", desk) {
    let dir = fs.node(path) ?? fs.node(""), at = dir.path, past = [], next = [], list = false, by = "name", q = "", items = [], sel = new Set(), cur = -1, begun = 0, held = null;
    const bin = () => dir === fs.bin(), one = () => sel.size === 1 && [...sel][0], chosen = () => [...sel], home = () => view.focus({ preventScroll: true });
    const back = tool("go-previous", "Back", () => hop(past, next)), forth = tool("go-next", "Forward", () => hop(next, past)), nav = h(`<span class="x-path" role="navigation" aria-label="Location"></span>`), find = tool("search", "Search", () => seek(!seeking())), how = tool("view-list-details", "List", () => { list = !list; how.dataset.says = list ? "Icons" : "List"; how.setAttribute("aria-label", how.dataset.says); how.firstElementChild.setAttribute("name", list ? "view-list-icons" : "view-list-details"); draw(); slides(view); home(); });
    const menu = tool("application-menu", "Menu", () => { const b = boxIn(menu, desk.root); desk.menu([...fresh(), { sep: 1 }, ...rest(), { sep: 1 }, { label: "Sort By", icon: "view-sort", sub: SORT.map(([k, n]) => ({ label: n, radio: by === k, do: () => { by = k; draw(); } })) }, { label: "Empty Trash…", icon: "trash-empty", off: !fs.bin().kids.length, do: () => remove(fs.bin().kids) }], { x: b.x, y: b.y + b.h + 2 }, { from: b, hole: b, on: menu, cls: "x-menu" }); });
    const search = h(`<label class="x-field x-seek" hidden>${icon("search", 22)}<input type="text" aria-label="Search" autocomplete="off" spellcheck="false"><span class="wipe" hidden>${icon("edit-clear", 22)}</span></label>`), inp = search.children[1], wipe = search.lastElementChild, seeking = () => !search.hidden;
    const bar = h(`<div class="x-bar"></div>`), body = h(`<div class="x-panes"><div class="x-side"></div><i class="x-rule"></i><div class="x-turn"><div class="x-files x-pane" tabindex="0" role="listbox" aria-multiselectable="true"></div></div></div>`), [side, , room] = body.children, view = room.firstElementChild; bar.append(back, forth, nav, search, find, how, menu); win.body.append(bar, body); view.folder = () => dir;
    for (const [n, i, p] of fs.PLACES) { const r = row(n, i, () => go(fs.node(p))); r.dataset.p = p; side.append(r); }

    // ---- where
    const go = to => { if (!to || to === dir) return; past.push(dir.path); next = []; enter(to); }, hop = (from, to) => { while (from.length && !fs.node(from.at(-1))) from.pop(); if (!from.length) return bars(); to.push(dir.path); enter(fs.node(from.pop())); };
    const trail = (n = dir) => { const l = [n]; while (l[0] !== fs.bin() && l[0].up) l.unshift(l[0].up); return l; };
    const enter = to => { const was = trail(); turn(view, trail(to).includes(dir) ? 1 : was.includes(to) ? -1 : 0, () => { dir = to; at = to.path; q = ""; seek(false); sel.clear(); cur = -1; draw(); slides(view); }); walk(was); home(); };
    // the part of the path that changes: it slides by 16 px where the path gets longer or shorter, and else only fades
    const walk = was => {
      const now = trail(), i = now.findIndex((n, i) => n !== was[i]), k = i < 0 ? now.length : i, more = k === was.length, less = k === now.length, from = more || less ? Math.max(0, 2 * k - 1) : 2 * k, x = more || less ? "16px" : "0", o = { duration: 240, easing: SPRING }, gone = more ? [] : [...nav.children].slice(from).map(e => [e, e.offsetLeft, e.offsetTop]); bars(); if (calm()) return;
      if (!less) for (const e of [...nav.children].slice(from)) e.animate({ opacity: [0, 1], translate: [x, "0"] }, o);
      for (const [e, l, t] of gone) { e.inert = true; e.style.cssText += `;position:absolute;margin:0;left:${l}px;top:${t}px`; nav.append(e); e.animate({ opacity: [1, 0], translate: ["0", x] }, { ...o, fill: "forwards" }).finished.then(() => e.remove(), () => e.remove()); }
    };
    const bars = () => { enable(back, past.length); enable(forth, next.length); const parts = trail();
      nav.replaceChildren(...parts.flatMap((n, i) => [i && h(icon("arrow-right", 16)), act(h(`<span class="x-tool text ${n === dir ? "here" : ""}"><span class="x-w">${esc(n.name)}</span></span>`), "", () => go(n))].filter(Boolean))); whole(nav);
      for (const r of side.children) { const o = fs.node(r.dataset.p) === dir; r.classList.toggle("selected", o); r.setAttribute("aria-current", o); } side.lastElementChild.firstElementChild.setAttribute("name", fs.bin().kids.length ? "user-trash-full" : "user-trash"); win.title(dir.name + " — Example File Manager"); };
    const seek = on => { if (seeking() === on) return; search.hidden = !on; nav.hidden = on; find.classList.toggle("checked", on); find.setAttribute("aria-pressed", on); inp.value = q = ""; wipe.hidden = true; if (on) { inp.placeholder = "Search in " + dir.name; inp.focus({ preventScroll: true }); } else { draw(); home(); } };
    inp.addEventListener("input", () => { q = inp.value.toLowerCase(); wipe.hidden = !q; draw(); }); wipe.addEventListener("click", e => { e.preventDefault(); inp.value = q = ""; wipe.hidden = true; draw(); inp.focus(); });
    inp.addEventListener("keydown", e => { const f = { Escape: () => seek(false), ArrowDown: () => { home(); if (items.length) reach(0); }, Enter: () => items[0] && open(items[0]) }[e.key]; if (e.key === "Tab") return; e.stopPropagation(); if ((e.ctrlKey || e.metaKey) && e.key === "f") e.preventDefault(); if (f) { e.preventDefault(); f(); } });

    // ---- what
    const cells = () => [...view.children].filter(e => e.node), elOf = n => cells().find(e => e.node === n), mark = () => { for (const e of cells()) { const o = sel.has(e.node); e.classList.toggle(list ? "selected" : "picked", o); e.setAttribute("aria-selected", o); } };
    const draw = () => { items = fs.sorted(q ? fs.inside(dir).filter(n => n.name.toLowerCase().includes(q)) : dir.kids, by); sel = new Set(chosen().filter(n => items.includes(n))); cur = Math.min(cur, items.length - 1); view.classList.toggle("list", list); view.setAttribute("aria-label", dir.name);
      view.replaceChildren(...items.map(n => { const e = h(`<div class="${list ? "x-wide" : "x-cell"}${pale(desk, n)}" role="option">${list ? fs.picture(n, 22) : fs.picture(n, 64, 96)}<span class="name">${esc(n.name)}</span>${list ? `<span class="x-fact">${fs.size(n)}</span><span class="x-fact when">${fs.when(n)}</span>` : ""}</div>`); e.node = n; return e; })); if (!items.length) view.append(h(`<div class="x-none">${q ? "Nothing found" : bin() ? "The trash is empty" : "This folder is empty"}</div>`)); mark(); lay(); };
    const cols = () => list ? 1 : Math.max(1, Math.floor((view.offsetWidth - 32) / CELL)), lay = () => { const n = cols(); view.style.setProperty("--n", n); view.style.setProperty("--cell", Math.floor((view.offsetWidth - 32) / n) + "px"); }; new ResizeObserver(lay).observe(view);
    const open = n => { if (bin()) return; n.kids ? go(n) : desk.openFile(n, boxIn(elOf(n).firstElementChild, desk.root)); }, all = () => { sel = new Set(items); mark(); }, put = () => { const l = paste(desk, dir); if (l.length) { sel = new Set(l); mark(); } };
    const make = (name, text) => { seek(false); const n = fs.create(dir, name, text); sel = new Set([n]); draw(); cur = items.indexOf(n); rename(n); }, rename = n => { const e = elOf(n); if (!e) return; e.scrollIntoView({ block: "nearest" }); editName(e.querySelector(".name"), n, back => { draw(); cur = items.indexOf(n); if (back && !win.closing) home(); }); };
    const remove = l => { l = [...l]; if (l.length) ask(win, { title: "Delete Forever", text: `${l.length === 1 ? `“${l[0].name}”` : l.length + " files"} will be deleted. This can’t be undone.`, buttons: [["Delete", "edit-delete", () => fs.empty(l)], ["Cancel", "dialog-cancel"]] }); };
    const fresh = () => [{ label: "New Folder", icon: "folder-new", off: bin(), do: () => make("New Folder") }, { label: "New Text File", icon: "document-new", off: bin(), do: () => make("Text File.txt", "") }], rest = () => [undoItem(), { label: "Paste", icon: "edit-paste", shortcut: "Ctrl+V", off: !desk.files || bin(), do: put }, { label: "Select All", icon: "edit-select-all", do: all }];
    const trash = () => fs.toTrash(chosen());

    // ---- by hand
    const pick = (i, e = {}) => { const n = items[i]; if (e.shiftKey && cur >= 0) { sel = new Set(items.slice(Math.min(i, begun), Math.max(i, begun) + 1)); cur = i; return mark(); } if (e.ctrlKey || e.metaKey) sel.has(n) ? sel.delete(n) : sel.add(n); else sel = new Set([n]); cur = begun = i; mark(); };
    const reach = (i, e) => { pick(i, { shiftKey: e?.shiftKey }); cells()[i].scrollIntoView({ block: "nearest" }); }; let typed = "", pause;
    const type = e => { if (e.key.length !== 1 || !e.key.trim() || e.ctrlKey || e.metaKey || e.altKey) return; e.preventDefault(); typed += e.key.toLowerCase(); clearTimeout(pause); pause = setTimeout(() => typed = "", 900); const i = items.findIndex(n => n.name.toLowerCase().startsWith(typed)); if (i >= 0) reach(i); };
    const popup = (at, o) => { if (o) { if (!sel.has(o.node)) pick(items.indexOf(o.node)); const n = one(); return desk.menu(bin() ? [{ label: "Restore", icon: "edit-reset", do: () => fs.restore(chosen()) }, { label: "Delete…", icon: "edit-delete", do: () => remove(sel) }] : [{ label: "Open", icon: "document-open", off: !n, do: () => open(n) }, { sep: 1 }, { label: "Cut", icon: "edit-cut", do: () => take(desk, chosen(), true) }, { label: "Copy", icon: "edit-copy", do: () => take(desk, chosen()) }, { label: "Rename…", icon: "edit-rename", off: !n, do: () => rename(n) }, { sep: 1 }, { label: "Move to Trash", icon: "user-trash", do: trash }], at, { cls: "x-menu" }); }
      sel.clear(); mark(); bin() ? desk.menu([...rest(), { sep: 1 }, { label: "Empty Trash…", icon: "trash-empty", off: !fs.bin().kids.length, do: () => remove(fs.bin().kids) }], at, { cls: "x-menu" }) : desk.menu([...fresh(), { sep: 1 }, ...rest()], at, { cls: "x-menu" }); };
    const touch = () => desk.root.dataset.touch !== undefined || matchMedia("(pointer: coarse)").matches, option = e => e.target.closest?.("[role=option]"), ctx = (e, at) => popup(at ?? e, option(e)); view.addEventListener("contextmenu", ctx); desk.hold(view, ctx);
    view.addEventListener("dblclick", e => { const o = option(e); if (o && !touch()) open(o.node); }); view.addEventListener("click", e => { const o = option(e); if (o && touch() && !held?.done) open(o.node); });
    // a press chooses; from the empty part it draws a box that does, a file goes along to where it is let go
    view.addEventListener("pointerdown", e => {
      held = {}; if (e.button || e.pointerType === "touch" || e.target.closest("input") || e.offsetX > view.clientWidth && e.target === view) return; const o = option(e), x = e.clientX, y = e.clientY; e.preventDefault(); home();
      if (!o) { if (!e.ctrlKey) { sel.clear(); mark(); } } else if (e.shiftKey || e.ctrlKey || e.metaKey || !sel.has(o.node)) pick(items.indexOf(o.node), e); let box, ghost, into, goal; const was = new Set(sel);
      follow(ev => { if (!box && !ghost && Math.hypot(ev.clientX - x, ev.clientY - y) < (o ? 10 : 5)) return; held.done = true;
        if (o) { if (!ghost) { ghost = h(`<div class="x-ghost"></div>`); const c = o.cloneNode(true); c.querySelector(".lt")?.remove(); c.classList.remove("picked", "selected"); c.style.cssText = `width:${o.offsetWidth}px;height:${o.offsetHeight}px;margin:0`; ghost.append(c); desk.over.append(ghost); desk.root.classList.add("dragging"); view.classList.add("away"); } const p = desk.scale(ev); ghost.style.transform = `translate(${dp(p.x - 54)}px,${dp(p.y - 38)}px)`; goal = dropAt(ev, chosen()); if (goal?.to === dir && !goal.icons) goal = null; if (into !== goal?.el) { into?.classList.remove("into"); into = goal?.el; into?.classList.add("into"); } return; }
        const a = view.getBoundingClientRect(), k = a.width / view.offsetWidth, cut = (v, lo, m) => clamp((v - lo) / k, 0, m), p1 = [cut(x, a.left, view.clientWidth), cut(y, a.top, view.clientHeight)], p2 = [cut(ev.clientX, a.left, view.clientWidth), cut(ev.clientY, a.top, view.clientHeight)], l = Math.min(p1[0], p2[0]), t = Math.min(p1[1], p2[1]), w = Math.abs(p1[0] - p2[0]), hh = Math.abs(p1[1] - p2[1]);
        if (!box) { box = h(`<i class="x-band"></i>`); room.append(box); } Object.assign(box.style, { left: view.offsetLeft + l + "px", top: view.offsetTop + t + "px", width: w + "px", height: hh + "px" }); const T = t + view.scrollTop; sel = new Set([...(e.ctrlKey ? was : []), ...cells().filter(c => c.offsetLeft < l + w && c.offsetLeft + c.offsetWidth > l && c.offsetTop < T + hh && c.offsetTop + c.offsetHeight > T).map(c => c.node)]); mark(); },
      ev => { fade(box); ghost?.remove(); desk.root.classList.remove("dragging"); view.classList.remove("away"); into?.classList.remove("into"); if (goal && ev) drop(desk, chosen(), goal, ev); else if (o && !held.done && ev && !e.shiftKey && !e.ctrlKey && !e.metaKey) pick(items.indexOf(o.node)); });
    });
    win.box.addEventListener("keydown", e => {
      if (win.ask || e.defaultPrevented) return; const ctrl = e.ctrlKey || e.metaKey, n = one(), some = sel.size, inside = e.target === view, to = i => () => items.length && reach(clamp(i, 0, items.length - 1), e);
      const f = e.altKey ? { ArrowLeft: () => back.click(), ArrowRight: () => forth.click(), ArrowUp: () => !bin() && dir.up && go(dir.up) }[e.key] : ctrl ? { f: () => seek(true), z: () => fs.canUndo() && fs.undoLast(), v: () => !bin() && put(), ...(inside && { a: all, c: () => take(desk, chosen()), x: () => !bin() && take(desk, chosen(), true) }) }[e.key]
        : inside && { ArrowRight: to(cur + 1), ArrowLeft: to(cur - 1), ArrowDown: to(cur < 0 ? 0 : cur + cols()), ArrowUp: to(cur - cols()), Home: to(0), End: to(items.length - 1), Escape: () => { sel.clear(); mark(); }, Backspace: () => back.click(), ContextMenu: () => { const o = some && elOf(chosen()[0]), b = boxIn(o || view, desk.root); popup({ x: b.x + b.w / 2, y: b.y + (o ? b.h : b.h / 2) }, o); }, Enter: () => n && open(n), F2: () => n && !bin() && rename(n), Delete: () => some && (bin() ? remove(sel) : trash()) }[e.key];
      if (f) { e.preventDefault(); e.stopPropagation(); f(); } else if (inside) type(e); });
    win.take = p => p !== undefined && go(fs.node(p)); win.gone = fs.listen(() => { if (view.querySelector("input")) return; if (!fs.node(at) || fs.node(at) !== dir) { at = fs.follow(dir, at); dir = fs.node(at) ?? fs.node(""); } draw(); bars(); });
    win.focus = () => (win.ask ? win.ask.el : view).focus({ preventScroll: true }); draw(); bars(); base(win, desk);
  } };
