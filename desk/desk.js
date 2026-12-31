// Puts the desktop together: icons on the desktop, its menu, which application opens what, lock and restart.
import { Desk } from "./wm.js";
import { Panel, clockText } from "./panel.js";
import { h, esc, icon, boxIn } from "./kit.js";
import { state, on, calm, reset as resetLook } from "./state.js";
import { Lock } from "./lock.js";
import { dial } from "./clock.js";
import { calendar } from "./popups.js";
import { still } from "./frost.js";
import { overview } from "./overview.js";
import { live } from "./edit.js";
import * as fs from "./files.js";
import files, { paste, take, pale, dropAt, drop, editName } from "./filemanager.js";
import { follow, letGo, fade } from "./hand.js";
import { iconMenu, freeMenu, place } from "./desktopmenu.js";
import settings from "./settings.js";
import viewer from "./viewer.js";
import editor from "./editor.js";
import calculator from "./calculator.js";

// the icons of the Desktop folder in a grid: each keeps its cell, unless they are sorted
const BADGE = o => `<svg class="badge" viewBox="0 0 22 22">${o ? `<rect x="3" y="3" width="16" height="16" rx="2"/><path d="M5 10h12v2H5z"/>` : `<circle cx="11" cy="11" r="8"/><path d="M10 5h2v5h5v2h-5v5h-2v-5H5v-2h5z"/>`}</svg>`;
class Icons {
  constructor(desk, i) {
    this.desk = desk; this.at = new Map(); this.sel = new Set(); const el = this.el = h(`<div class="deskicons" tabindex="0" role="listbox" aria-multiselectable="true" aria-label="Desktop"></div>`); desk.vds[i].prepend(el); el.icons = this;
    this.draw(); const again = () => el.querySelector("input") || this.draw(), deaf = fs.listen(again), size = new ResizeObserver(again); size.observe(el); this.gone = () => { deaf(); size.disconnect(); el.remove(); };
    const option = e => e.target.closest("[role=option]"); el.addEventListener("click", e => { const o = option(e); if (this.moved || !o) return; if (this.touch) return this.open(o.node); e.target.closest(".badge") || e.ctrlKey || e.metaKey ? this.sel.delete(o.node) || this.sel.add(o.node) : this.sel = new Set([o.node]); this.last = o.node; this.mark(); });
    el.addEventListener("dblclick", e => { const o = option(e); if (o && !this.touch && !e.target.closest(".badge")) this.open(o.node); });
    const ctx = (e, at) => this.menu(e, at); el.addEventListener("contextmenu", ctx); desk.hold(el, ctx); el.addEventListener("pointerdown", e => this.press(e));
    el.addEventListener("keyup", e => { if (e.key === "Tab" && e.target === el && !this.sel.size && this.nodes()[0]) this.only(this.nodes()[0]); }); el.addEventListener("keydown", e => this.key(e));
  }
  nodes() { return fs.ordered(fs.node("/Desktop")?.kids ?? [], this.by, this); }
  only(n) { this.sel = new Set([n]); this.last = n; this.mark(); }
  // as Plasma divides the room: cells of 108 x 112, and what is left over goes to all of them
  grid() { const { x, y, w: W, h: H } = this.desk.dock.room, div = (all, one) => { const n = Math.max(1, Math.floor(all / one)); return [n, one + Math.max(0, Math.floor((all - n * one) / n))]; }, [cols, cw] = div(W, 108), [rows, ch] = div(H, 112); return { x, y, cols, cw, rows, ch }; }
  // cells counted along the way they are filled: in rows or in columns, from the left or from the right
  no(p) { const g = this.g, c = this.rtl ? g.cols - 1 - p.c : p.c; return this.down ? c * g.rows + p.r : p.r * g.cols + c; }
  of(i) { const g = this.g, [a, b] = this.down ? [Math.floor(i / g.rows), i % g.rows] : [i % g.cols, Math.floor(i / g.cols)]; return { c: this.rtl ? g.cols - 1 - a : a, r: b }; }
  draw() {
    const all = this.nodes(), old = this.g, g = this.g = this.grid(), other = !old || old.cols !== g.cols || old.rows !== g.rows; this.sel = new Set([...this.sel].filter(n => all.includes(n)));
    // those that nobody has put there move up when the desktop changes its size
    for (const [n, p] of this.at) if (!all.includes(n) || this.by || (p.auto && other) || p.c >= g.cols || p.r >= g.rows) this.at.delete(n); const used = new Set([...this.at.values()].map(p => this.no(p))); let i = 0;
    for (const n of all) if (!this.at.has(n)) { while (used.has(i)) i++; this.at.set(n, { ...this.of(i++), auto: true }); }
    this.el.replaceChildren(...all.map(n => { const p = this.at.get(n), e = h(`<div class="di${pale(this.desk, n)}" role="option" aria-label="${esc(n.name)}">${this.plain && n.wall ? icon("image-x-generic", 64) : fs.picture(n, 64)}<span class="name"></span></div>`); e.node = n; e.style.cssText = `left:${g.x + p.c * g.cw + 4}px;top:${g.y + p.r * g.ch + 5}px;width:${g.cw - 8}px`; return e; }));
    this.cells = [...this.el.children]; for (const e of this.cells) this.name(e); this.el.classList.toggle("bare", !!this.bare); this.mark();
  }
  // two lines, and the end of the name stays
  name(e) { const s = e.lastElementChild, [, a, z] = /^(.*?)(\.[^.]*)?$/.exec(e.node.name); s.textContent = e.node.name; for (let k = a.length; k && s.scrollHeight > 38; k--) s.textContent = a.slice(0, k) + "…" + (z ?? ""); }
  mark() { for (const e of this.cells) { const o = this.sel.has(e.node); if (o !== e.classList.contains("picked") || !e.querySelector(".badge")) { e.querySelector(".badge")?.remove(); e.insertAdjacentHTML("afterbegin", BADGE(o)); } e.classList.toggle("picked", o); e.setAttribute("aria-selected", o); } }
  elOf(n) { return this.cells.find(e => e.node === n); }
  open(n) { this.desk.openFile(n, boxIn(this.elOf(n).querySelector("k-icon, .x-pic"), this.desk.root)); }
  rename(n) { const e = this.elOf(n)?.querySelector(".name"); if (e) editName(e, n, back => { this.draw(); back && this.el.focus({ preventScroll: true }); }); }
  make(name, text, cell) { const d = fs.node("/Desktop"); if (!d) return; const n = fs.create(d, name, text); if (cell && !this.by) this.put([n], [cell]); else this.only(n); this.rename(n); }
  cell(p) { return { c: Math.max(0, Math.min(this.g.cols - 1, Math.floor((p.x - this.g.x) / this.g.cw))), r: Math.max(0, Math.min(this.g.rows - 1, Math.floor((p.y - this.g.y) / this.g.ch))) }; }
  // where files go that are let go at these cells: from one that is taken to the next that is free, or to one before it
  land(list, want) {
    const used = new Set([...this.at].filter(([n]) => !list.includes(n)).map(([, p]) => this.no(p))), end = this.g.cols * this.g.rows;
    return want.map(p => { const i = this.no(p); let k = i; while (k < end && used.has(k)) k++; if (k >= end) for (k = i; k && used.has(k); k--); used.add(k); return this.of(k); });
  }
  put(list, want) { const to = this.land(list, want); list.forEach((n, i) => this.at.set(n, to[i])); for (const p of this.at.values()) delete p.auto; this.sel = new Set(list); this.draw(); }
  // where the picture of an icon is over most, for all that are dragged together
  under(list, dx, dy) { const g = this.g, w = list.map(n => { const p = this.at.get(n); return { c: Math.max(0, Math.min(g.cols - 1, Math.floor(p.c + dx / g.cw + .5))), r: Math.max(0, Math.floor((p.r * g.ch + dy + 40) / g.ch)) }; }), up = Math.max(0, Math.min(Math.max(...w.map(p => p.r)) - g.rows + 1, ...w.map(p => p.r))); return w.map(p => ({ c: p.c, r: p.r - up })); }
  // the cells that will be used light up, until it is called again
  aim(cells = []) { this.aims?.forEach(e => e.remove()); const g = this.g; this.aims = cells.map(p => { const e = h(`<i class="aim"></i>`); e.style.cssText = `left:${g.x + p.c * g.cw + 4}px;top:${g.y + p.r * g.ch + 4}px;width:${g.cw - 8}px;height:${Math.min(g.ch, 112) - 8}px`; return e; }); this.el.prepend(...this.aims); return () => this.aim(); }
  arrange(how) {
    const was = [...this.at].map(([n, p]) => [n, this.no(p), this.down ? this.g.rows : this.g.cols]), d = this.down; Object.assign(this, how); const by = "by" in how || "desc" in how || "mixed" in how;
    if (!by) for (const [n, i, one] of was) { const now = this.down ? this.g.rows : this.g.cols, a = Math.floor(i / one), b = i % one; if (!!d === !!this.down) this.at.set(n, this.of(i)); else if (b < now) this.at.set(n, this.of(a * now + b)); else this.at.delete(n); } this.draw();
  }
  // sorted this once
  once(by) { fs.ordered(this.nodes(), by, this).forEach((n, i) => this.at.set(n, this.of(i))); this.draw(); }
  menu(e, at) {
    const { desk } = this, kb = e.target === this.el && e.button === 0 && this.sel.size && this.elOf(this.sel.has(this.last) ? this.last : [...this.sel][0]), o = kb || e.target.closest("[role=option]");
    if (o) { const n = o.node; if (kb) { const b = boxIn(o, desk.root); at = { x: b.x + b.w / 2, y: b.y + 40 }; e.preventDefault?.(); } if (!this.sel.has(n)) this.only(n); return desk.menu(iconMenu(this, n, [...this.sel]), at ?? e, { late: true, hole: boxIn(o, desk.root) }); }
    this.sel.clear(); this.mark(); desk.menu(freeMenu(this, this.cell(desk.scale(e))), at ?? e, { late: true });   // (Plasma fills the menus in them only when they open)
  }
  // a press chooses; from the free part it draws a box that does, icons go along to where they are let go
  press(e) {
    this.moved = false; this.touch = e.pointerType === "touch"; if (e.button || this.touch || e.target.matches("input")) return;
    const { desk, el } = this, o = e.target.closest("[role=option]"), s = desk.scale(e), cells = this.cells, was = e.ctrlKey ? new Set(this.sel) : []; e.preventDefault(); el.focus({ preventScroll: true }); if (!o && !e.ctrlKey) { this.sel.clear(); this.mark(); } let band, from, into, goal, want;
    follow(ev => { const p = desk.scale(ev), dx = p.x - s.x, dy = p.y - s.y; if (!this.moved && Math.hypot(dx, dy) < (o ? 10 : 5)) return;
      if (!this.moved) { this.moved = true; desk.root.classList.add("dragging"); if (!o) { el.append(band = h(`<i class="x-band"></i>`)); el.addEventListener("blur", letGo, { once: true }); } else { if (!this.sel.has(o.node)) this.only(o.node); from = [...this.sel].map(n => { const e = this.elOf(n), g = e.cloneNode(true); g.classList.add("held"); desk.over.append(g); e.classList.add("away"); return g; }); } }
      if (o) { for (const g of from) g.style.transform = `translate(${dx}px,${dy}px)`; goal = dropAt(ev, [...this.sel]); this.aim(); if (goal?.icons === this) { const c = this.cell(p), l = [...this.sel]; if (this.by || this.locked || [...this.at.values()].some(q => q.c === c.c && q.r === c.r)) goal = null; else this.aim(this.land(l, want = this.under(l, dx, dy))); } if (into !== goal?.el) { into?.classList.remove("into"); into = goal?.el; into?.classList.add("into"); } return; }
      const m = desk.dock.room, keep = (v, a, l) => Math.min(Math.max(v, a), a + l), a = [keep(s.x, m.x, m.w), keep(p.x, m.x, m.w)], b = [keep(s.y, m.y, m.h), keep(p.y, m.y, m.h)], x = Math.min(...a), y = Math.min(...b), w = Math.abs(a[0] - a[1]), hh = Math.abs(b[0] - b[1]);   /* (not into the panel's place) */ Object.assign(band.style, { left: x + "px", top: y + "px", width: w + "px", height: hh + "px" }); this.sel = new Set([...was, ...cells.filter(c => c.offsetLeft < x + w && c.offsetLeft + c.offsetWidth > x && c.offsetTop < y + hh && c.offsetTop + c.offsetHeight > y).map(c => c.node)]); this.mark(); },
    ev => { desk.root.classList.remove("dragging"); fade(band); from?.forEach(g => g.remove()); into?.classList.remove("into"); for (const e of cells) e.classList.remove("away"); this.aim(); if (!ev || !from || !goal) return; if (goal.icons === this) { const l = [...this.sel]; this.put(l, want); for (const n of l) this.elOf(n)?.classList.add("landed"); } else drop(desk, [...this.sel], goal, ev); });
  }
  key(e) {
    if (e.target !== this.el) return; const all = this.nodes(), sel = [...this.sel], one = sel.length === 1 && sel[0], some = sel.length, ctrl = e.ctrlKey || e.metaKey, dir = { ArrowRight: [1, 0], ArrowLeft: [-1, 0], ArrowDown: [0, 1], ArrowUp: [0, -1] }[e.key], dirTo = fs.node("/Desktop");
    const go = () => { const a = this.at.get(this.sel.has(this.last) ? this.last : sel[0]); if (!a) return all[0] && this.only(all[0]); let best, d0 = 1e9; for (const n of all) { const b = this.at.get(n), along = (b.c - a.c) * dir[0] + (b.r - a.r) * dir[1], off = Math.abs((b.c - a.c) * dir[1]) + Math.abs((b.r - a.r) * dir[0]); if (along > 0 && along + 2 * off < d0) { d0 = along + 2 * off; best = n; } } if (best) { if (e.shiftKey) { this.sel.add(best); this.last = best; this.mark(); } else this.only(best); } };
    const f = dir ? go : ctrl && e.altKey ? e.key === "c" && one && (() => this.desk.panel.copy(place(sel))) : ctrl ? { a: () => { this.sel = new Set(all); this.mark(); }, z: () => fs.canUndo() && fs.undoLast(), c: () => take(this.desk, sel), x: () => take(this.desk, sel, true), v: () => paste(this.desk, dirTo), d: () => some && fs.duplicate(sel, dirTo), D: () => this.desk.open("settings", "wallpaper"), N: () => this.make("New Folder") }[e.key] : { Enter: () => one && this.open(one), F2: () => one && this.rename(one), Delete: () => some && fs.toTrash(sel), Home: () => all[0] && this.only(all[0]), End: () => all[0] && this.only(all.at(-1)), Escape: some && (() => { this.sel.clear(); this.mark(); }) }[e.key];
    if (f) { e.preventDefault(); f(); }
    // letters choose the icon that begins with them
    else if (e.key.length === 1 && e.key !== " " && !ctrl && !e.altKey) { clearTimeout(this.typeT); this.typed = (this.typed ?? "") + e.key.toLowerCase(); this.typeT = setTimeout(() => { this.typed = ""; }, 1000); const n = all.find(n => n.name.toLowerCase().startsWith(this.typed)); n && this.only(n); }
  }
}

// widgets that only the second and the third desktop have
const widget = (desk, name, el) => { el.classList.add("widget"); el.addEventListener("contextmenu", e => { e.preventDefault(); e.stopPropagation(); const b = boxIn(el, desk.root), d = el.matches(".pp") ? 10 : 4; if (desk.many) desk.menu([{ label: `Configure ${name}…`, icon: "configure", off: true }, { label: "Show Alternatives…", icon: "widget-alternatives", off: true }, { sep: 1 }, { label: "Enter Edit Mode", icon: "document-edit", off: !desk.edit || desk.small, do: () => desk.edit() }, { sep: 1 }, { label: `Remove ${name}`, icon: "delete", do: () => el.remove() }], desk.scale(e), { hole: { x: b.x + d, y: b.y + d, w: b.w - 2 * d, h: b.h - 2 * d, r: 0 } }); }); return el; };
const clockWidget = desk => { const el = h(`<div class="w-clock" role="img" aria-label="Analog Clock"></div>`); el.append(dial()); return widget(desk, "Analog Clock", el); };
const monthWidget = desk => { const p = { el: h(`<div class="w-month pp p-surface"></div>`), widget: true }; calendar(null, p); p.place = () => still(p.el, desk, true); new ResizeObserver(p.place).observe(p.el); return widget(desk, "Calendar", p.el); };
export const WIDGETS = [null, clockWidget, monthWidget];

export function start(root, { desks = 3, begin } = {}) {
  // a long press is the right button of a finger
  const hold = (el, f, mouse) => {   /* (mouse: with its button, too long) */ let t, p; el.addEventListener("pointerdown", e => { if ((e.pointerType !== "touch") !== !!mouse || e.button) return; p = { x: e.clientX, y: e.clientY }; const o = { target: e.target, clientX: e.clientX, clientY: e.clientY }; clearTimeout(t); t = setTimeout(() => { p = null; const stop = ev => { ev.preventDefault(); ev.stopPropagation(); }; root.addEventListener("click", stop, { capture: true, once: true }); setTimeout(() => root.removeEventListener("click", stop, true), 700); f(o); }, mouse ?? 480); }); el.addEventListener("pointermove", e => { if (p && Math.hypot(e.clientX - p.x, e.clientY - p.y) > 9) clearTimeout(t); }); for (const n of ["pointerup", "pointercancel"]) el.addEventListener(n, () => clearTimeout(t)); };
  const desk = new Desk(root, { desks }); desk.hold = hold; desk.apps = { files, settings, editor, viewer, calculator };
  desk.openFile = (n, from) => { desk.from = from; const same = desk.wins.find(w => w.node?.() === n); if (same) { desk.from = null; return desk.show(same); } n.kids ? desk.open("files", n.path) : desk.open(n.wall ? "viewer" : "editor", n); };
  desk.icons = []; desk.grown = i => { const c = desk.icons[i] = new Icons(desk, i), v = desk.vds[i]; v.gone = () => { c.gone?.(); desk.icons.splice(desk.icons.indexOf(c), 1); }; if (desk.many && WIDGETS[i]) v.append(WIDGETS[i](desk)); }; desk.vds.forEach((_, i) => desk.grown(i));
  // the handle of a scroll bar lights up wherever on the bar the pointer is
  let bar; const onbar = e => { const t = e.type === "pointermove" && e.target, o = t && t.scrollHeight > t.clientHeight && t.offsetWidth > t.clientWidth && e.offsetX >= t.clientWidth && e.offsetX < t.offsetWidth ? t : null; if (o !== bar) { bar?.classList.remove("onbar"); bar = o; o?.classList.add("onbar"); } }; root.addEventListener("pointermove", onbar); root.addEventListener("pointerleave", onbar);
  const own = () => root.classList.toggle("same", !state.per); own(); on(own);
  new Panel(desk); overview(desk); live(desk);
  let lock; const shut = lock => { desk.panel.close(true); desk.unrun?.(true); desk.closeMenus(true); lock.el.focus?.(); };
  desk.lockWay = "password"; desk.lock = way => { if (lock) return lock; letGo(); desk.unedit(); desk.unview(); way ??= desk.lockWay; desk.panel.toast?.drop(); lock = new Lock(root, { way, unlocked: l => { desk.lockWay = l.way; lock = desk.locked = null; desk.lockChange?.(false); l.live(false); setTimeout(() => l.gone(), calm() ? 0 : 320); desk.over.inert = desk.panel.el.inert = false; desk.vds.forEach((v, i) => v.inert = i !== desk.cur); root.focus({ preventScroll: true }); }, restart: () => fresh() }); desk.locked = lock; desk.lockChange?.(true); shut(lock); lock.live(true); lock.el.tabIndex = -1; if (!document.activeElement || document.activeElement === document.body || root.contains(document.activeElement)) lock.el.focus({ preventScroll: true }); desk.over.inert = desk.panel.el.inert = true; desk.vds.forEach(v => v.inert = true); };
  const fresh = () => { letGo(); desk.unedit(); desk.unview(); desk.unrun?.(true); desk.closeMenus(true); desk.peek(false, null, true); for (const w of [...desk.wins]) { desk.close(w, true); w.morph.finish(); } fs.reset(); desk.icons.forEach(i => { i.at.clear(); i.sel.clear(); i.by = i.down = i.rtl = i.locked = i.desc = i.mixed = i.plain = i.bare = undefined; i.draw(); }); desk.panel.fresh(); desk.files = null; desk.tell(); };
  desk.restart = () => { const b = h(`<div class="dark"></div>`); root.append(b); desk.panel.close(true); root.inert = true; setTimeout(() => { fresh(); desk.lock(); lock.el.getAnimations().forEach(a => a.finish()); root.inert = false; if (document.activeElement === document.body) lock.el.focus({ preventScroll: true }); b.classList.add("gone"); setTimeout(() => b.remove(), 400); }, calm() ? 0 : 1400); };
  desk.first = () => { const w = desk.open("files"), a = desk.area(); w.morph.finish(); if (w.mode === "normal") { w.w = Math.min(1000, a.w - 130, Math.max(600, Math.round(a.w * .5))); w.h = Math.min(660, a.h - 24, Math.max(384, Math.round(a.h * .62))); w.x = a.x + Math.round(Math.max(106, a.w * .095)); w.y = a.y + Math.round((a.h - w.h) * .38); desk.place(w); } return w; };
  // on a phone a window would cover all of it: there it starts empty
  desk.begin = begin ? () => begin(desk) : () => desk.small || matchMedia("(pointer: coarse) and (max-height: 500px)").matches || desk.first();
  desk.reset = () => { if (lock) { lock.gone(); lock = desk.locked = null; desk.lockChange?.(false); desk.over.inert = desk.panel.el.inert = false; } fresh(); while (desk.many && desk.n > 1) desk.shed(1); desk.vds[0].querySelector(".widget")?.remove(); resetLook(); desk.plainPanel(); desk.vds.forEach((v, i) => v.inert = i !== desk.cur); desk.begin(); };
  desk.begin(); root.tabIndex = -1; return desk;
}
