// The document "Slow Radio": the design of an app, with its screens, that can be tried where it is made.
import { h, icon, act, enable, boxIn } from "./kit.js";
import { tool, button, whole } from "./app.js";
import { follow } from "./hand.js";
import { Design, Run } from "./studio-radio-logic.js";
import { Stage } from "./studio-radio-stage.js";
import { Screens } from "./studio-radio-map.js";
import { Side } from "./studio-radio-side.js";
import { BLANK } from "./studio.js";
const ADD = [["text", "Text", "draw-text"], ["rectangle", "Rectangle", "draw-rectangle"], ["circle", "Circle", "draw-circle"], null, ["button", "Button", "insert-button"], ["slider", "Slider", "adjustlevels"], ["toggle", "Toggle", "checkbox"], ["field", "Text Field", "edit-rename"]], FONTS = [["medium", 500], ["semibold", 600], ["bold", 700], ["extrabold", 800]];
let fonts;

export default class Radio {
  constructor(body, studio) {
    const { win, desk } = studio; this.studio = studio; this.win = win; this.desk = desk; this.body = body; this.sel = "playMix"; this.snap = { on: true, page: true, edges: true, centers: true }; const doc = this.doc = new Design(); this.screen = doc.screens[0]; body.classList.add("r-doc");
    fonts ??= Promise.all(FONTS.map(([n, weight]) => { const f = new FontFace("Radio Inter", `url(${new URL(`../img/studio/radio/inter-${n}.woff2`, import.meta.url)})`, { weight }); document.fonts.add(f); return f.load(); })); fonts.then(() => { if (this.over) return; for (const s of [this.stage.base, ...this.stage.skins.values()]) for (const o of s.all.values()) o.key = o.size = null; this.stage.draw(); }, () => {});
    const bar = h(`<div class="x-bar s-bar"></div>`), foot = h(`<div class="x-bar s-bar s-low"></div>`), sep = () => h(`<i class="x-sep"></i>`), file = (...a) => { const b = tool(...a, true); b.classList.add("wide"); return b; };
    this.undo = tool("edit-undo", "Undo", () => this.step(false), true); this.redo = tool("edit-redo", "Redo", () => this.step(true), true); this.plus = button("Add node", "list-add", () => this.drop(this.plus, ADD.map(a => a ? { label: a[1], icon: a[2], do: () => this.create(a[0]) } : { sep: 1 }))); this.plus.append(h(icon("arrow-down", 12))); this.plus.classList.add("s-plus"); bar.append(file("document-new", "New", () => studio.show(studio.add(BLANK))), file("document-open", "Open", e => this.drop(e.currentTarget, studio.files())), sep(), this.undo, this.redo, sep(), this.plus, h(`<span class="s-more"></span>`), h(`<span class="grow"></span>`)); bar.querySelector(".s-more").append(sep(), ...ADD.slice(0, 3).map(([k, n, i]) => tool(i, n, () => this.create(k), true)));
    this.side = new Side(this); this.stage = new Stage(this); this.map = new Screens(this); const main = this.main = h(`<div class="s-main"><div class="s-view r-left"></div><i class="x-rule"></i></div>`); this.split = act(h(`<div class="r-split"></div>`), "Height of Screens", null, "separator"); this.split.tabIndex = 0; main.firstChild.append(this.stage.el, this.split, this.map.el); main.append(this.side.el);
    const pane = (label, name, k) => act(h(`<span class="tab on">${icon(name, 22)}<span class="x-w">${label}</span></span>`), "", () => this.pane(k)), low = t => { const b = h(`<div class="tabs low"></div>`); b.append(t); return b; }; this.state = h(`<span class="s-state"></span>`); this.tabs = { screens: pane("Screens", "view-presentation", "screens"), side: pane("Effects", "configure", "side") }; foot.append(this.state, low(this.tabs.screens), low(this.tabs.side)); this.shows = { screens: true, side: true }; body.append(bar, main, foot); whole(bar); whole(foot); this.panes();
    this.split.addEventListener("pointerdown", e => { if (e.button) return; e.preventDefault(); const y = e.clientY, was = this.map.el.offsetHeight; document.documentElement.classList.add("s-upright"); follow(ev => this.tall(was - (ev.clientY - y)), () => document.documentElement.classList.remove("s-upright")); }); this.split.addEventListener("dblclick", () => this.tall()); this.split.addEventListener("keydown", e => { const d = { ArrowUp: 20, ArrowDown: -20 }[e.key]; if (d) { e.preventDefault(); e.stopPropagation(); this.tall(this.map.el.offsetHeight + d); } });
    doc.heard.add(w => this.heard(w)); this.wake = () => { this.awake = this.seen && !document.hidden && body.offsetWidth > 0; this.beat(); }; this.see = new IntersectionObserver(([e]) => { this.seen = e.isIntersecting; this.wake(); }); this.see.observe(body); document.addEventListener("visibilitychange", this.wake);
    this.shape = new ResizeObserver(() => this.sizes()); this.shape.observe(body); this.shape.observe(main.firstChild); this.sizes(); this.all(); this.steps();
  }
  focus() { this.stage.desk.focus({ preventScroll: true }); }
  gone() { this.over = true; this.try(false); this.see.disconnect(); this.shape.disconnect(); this.stage.shape.disconnect(); clearTimeout(this.map.later); clearInterval(this.clock); document.removeEventListener("visibilitychange", this.wake); this.body.replaceChildren(); }
  dress() {}
  get one() { const e = this.sel && this.doc.node(this.sel); return e && e.kind !== "canvas" ? e : null; }
  // ---- room
  sizes() {
    const { body } = this, w = body.offsetWidth, c = body.classList; if (!w) return; c.toggle("s-tight", w < 1130); c.toggle("s-tighter", w < 980); const old = [this.narrow, this.phone], key = w + " " + this.main.clientHeight + " " + this.main.firstChild.clientWidth + this.shows.screens; this.narrow = w < 820; this.phone = w < 600; c.toggle("s-narrow", this.narrow); c.toggle("s-phone", this.phone); if (old[0] !== this.narrow || old[1] !== this.phone) { if (this.phone) this.look("side"); this.body.dataset.pane = this.tabNow ?? "side"; this.side.at = null; if (this.drawn) this.side.draw(); this.panes(); } if (key === this.was) return; this.was = key; const low = this.main.clientHeight < 480; if (low !== this.short) { this.short = low; if (this.drawn) this.side.draw(); } this.map.draw(); this.tall(this.high); }
  mapRoom() { const H = this.main.clientHeight; return this.phone ? 999 : this.narrow ? 270 : Math.max(118, Math.min(300, H * (H < 420 ? .43 : .4))) - 30; }
  tall(v) { this.high = v; const el = this.map.el, H = this.main.clientHeight; if (this.narrow) { el.style.height = ""; return; } const most = Math.max(90, H - 150), best = ((this.map.want ?? 200) <= this.mapRoom() ? this.map.want ?? 200 : this.map.least) + (el.classList.contains("r-slim") ? 26 : 36); el.style.height = Math.round(Math.min(most, Math.max(74, v ?? best))) + "px"; const m = this.map.map; if (v === undefined) m.scrollTop = m.scrollHeight; }
  // the panes: a button of the footer has each of them; on a phone they take turns
  look(k) { this.tabNow = k; this.body.dataset.pane = k; }
  pane(k) { if (this.phone) { this.look(k); this.panes(); if (k === "screens") this.map.draw(); return; } this.shows[k] = !this.shows[k]; this.panes(); this.sizes(); }
  panes() { for (const k in this.tabs) { const on = this.phone ? this.tabNow === k : this.shows[k]; this.tabs[k].classList.toggle("on", on); this.tabs[k].setAttribute("aria-pressed", on); } this.main.classList.toggle("alone", !this.phone && !this.shows.side); this.main.classList.toggle("r-alone", !this.phone && !this.shows.screens); this.side.el.inert = this.phone ? this.tabNow !== "side" : !this.shows.side; this.map.el.inert = this.phone ? this.tabNow !== "screens" : !this.shows.screens; }
  // ---- what changed
  all() { this.drawn = true; this.stage.draw(); this.map.draw(); this.side.draw(); this.states(); }
  heard(what) { if (!this.stage) return; if (what === "steps") return this.steps(); const { doc, run } = this; if (!doc.screens.includes(this.screen)) this.screen = doc.screens[0]; if (this.sel && !doc.node(this.sel)) this.sel = null; run?.heard(); if (what === "value") { this.stage.draw(); this.side.refresh(); if (this.stage.fits && !this.one) this.stage.fit(); this.map.thumbs(); if (!doc.was) this.map.draw(); } else { if (this.one?.on && this.one.on !== (run?.screen ?? this.screen)) this.stage.screen !== this.one.on && !run && (this.screen = this.one.on); this.all(); if (this.stage.fits) this.stage.fit(); } this.states(); }
  // while the hand moves or sizes an element, only that is drawn
  moved(e) { const { stage } = this; (e.on ? stage.skins.get(e.on) : stage.base).draw(this.doc, [e], this.run, true); stage.marks(); this.side.refresh(); }
  steps() { this.studio.mark(this, this.doc.back.length > 0); enable(this.undo, this.doc.back.length); enable(this.redo, this.doc.ahead.length); }
  step(on) { this.stage.typing?.(true); on ? this.doc.redo() : this.doc.undo(); this.steps(); }
  states() { this.state.innerHTML = this.run ? `<span class="r-trying"><i></i>Trying</span>` : `<span>${this.doc.page.p.size.join("×")}</span>`; }
  select(ids) { const id = ids[0] ?? null; if (id === this.sel) return; this.sel = id; this.stage.hot = null; this.side.draw(); this.stage.marks(); this.map.draw(); }
  show(s) { if (this.run) { this.run.open(s); return this.run.after(); } this.screen = s; this.sel = null; this.stage.hot = null; this.all(); this.map.see(s); }
  // an arrow: the element that it starts from, and its rule
  goto(e, r) { if (!this.run && e.on) this.screen = e.on; this.sel = e.kind === "canvas" ? null : e.id; this.side.open.set("rules", true); this.side.show = String(e.rules.indexOf(r)); if (this.phone) this.look("side"), this.panes(); this.side.at = null; this.all(); }

  // ---- Try
  try(on) {
    if (on === !!this.run) return; if (on) { this.stage.typing?.(true); this.doc.done(); this.stage.hot = null; this.run = new Run(this.doc, this.screen, () => this.told()); this.now = this.run.screen; } else { this.stage.still(); this.run = null; } if (this.over) return; this.stage.tell(); this.all(); this.beat(); if (on) this.stage.desk.focus({ preventScroll: true }); }
  told() { const { run } = this; if (!run) return; this.stage.draw(); this.side.refresh(); if (run.screen !== this.now) { this.now = run.screen; this.map.draw(); this.map.see(run.screen); } this.beat(); }
  beat() { const go = !!this.run?.lasts && this.awake && !this.win.min; if (go === !!this.clock) return; clearInterval(this.clock); this.clock = 0; if (!go) return; let last = performance.now(); this.clock = setInterval(() => { const n = performance.now(), dt = Math.min(.5, (n - last) / 1000); last = n; if (this.win.min) return this.beat(); this.run?.tick(dt); }, 100); }

  // ---- what the buttons do
  menu(items, at) { this.desk.menu(items.filter(Boolean), at, { cls: "x-menu" }); }
  drop(b, items) { const r = boxIn(b, this.desk.root), right = r.x > this.desk.W * .7; this.desk.menu(items.filter(Boolean), { x: right ? -(r.x + r.w) : r.x, y: r.y + r.h + 2 }, { from: r, hole: r, on: b, cls: "x-menu" }); }
  about(e) { const { doc } = this; if (e.kind === "canvas") return [{ label: "Add node", icon: "list-add", sub: ADD.map(a => a ? { label: a[1], icon: a[2], do: () => this.create(a[0]) } : { sep: 1 }) }, { label: "Add Screen", icon: "view-presentation", off: !!this.run, do: () => this.addScreen() }, { sep: 1 }, { label: "Fit to View", icon: "zoom-fit-best", do: () => this.stage.fit(true) }]; const own = doc.els.filter(o => o.on === e.on), i = own.indexOf(e), to = (label, ic, j) => ({ label, icon: ic, off: j === i || j < 0 || j >= own.length, do: () => doc.edit(label, () => { const at = doc.els.indexOf(own[j]); doc.els.splice(doc.els.indexOf(e), 1); doc.els.splice(at, 0, e); }) });
    return [{ label: "Rename…", icon: "edit-rename", do: () => this.side.rename() }, { label: "Duplicate", icon: "edit-copy", shortcut: "Ctrl+D", do: () => this.copy(e) }, { sep: 1 }, to("Bring to Front", "", own.length - 1), to("Bring Forward", "", i + 1), to("Send Backward", "", i - 1), to("Send to Back", "", 0), { sep: 1 }, { label: "Delete", icon: "edit-delete", shortcut: "Del", do: () => this.remove(e) }]; }
  after(id) { this.sel = id; this.all(); }
  create(kind) { const { doc } = this, s = this.run?.screen ?? this.screen; let e; doc.edit(`Add ${ADD.find(a => a?.[0] === kind)[1]}`, () => { e = doc.make(kind, s); doc.els.push(e); }); const f = this.stage.frame(e), [w, hh] = doc.page.p.size; e.t.pos = [Math.round((w - f.w) / 2), Math.round((hh - f.h) / 2)]; this.after(e.id); }
  copy(e) { const { doc } = this; let m; doc.edit("Duplicate", () => { let i = 1; while (doc.node(e.kind + i)) i++; m = { ...structuredClone(e), id: e.kind + i, name: doc.unused(e.name) }; m.t.pos = m.t.pos.map(v => v + 40); doc.els.splice(doc.els.indexOf(e) + 1, 0, m); }); this.after(m.id); }
  remove(e) { this.doc.edit("Delete", () => { this.doc.els = this.doc.els.filter(o => o.id !== e.id); }); }
  addScreen() { const { doc } = this; let i = doc.screens.length + 1; while (doc.screens.includes("Screen " + i)) i++; doc.edit("Add Screen", () => doc.screens.push("Screen " + i)); this.show("Screen " + i); }
  dropScreen(s) { this.doc.edit("Remove Screen", () => { const { doc } = this; doc.screens = doc.screens.filter(o => o !== s); doc.els = doc.els.filter(e => e.on !== s); }); }
  renameScreen(was, to) { if (this.screen === was) this.screen = to; this.doc.edit("Rename Screen", () => this.doc.renameScreen(was, to)); }
  key(e) {
    if (e.defaultPrevented || e.target.closest("input, [contenteditable=true], [contenteditable=plaintext-only]") || this.desk.menus?.length) return; const ctrl = e.ctrlKey || e.metaKey, k = e.key.toLowerCase(), one = this.one, bare = !e.target.closest("[role=button], [role=radio], [role=slider], [role=switch], [role=tab]") || e.target === this.stage.desk;
    const f = ctrl ? { z: () => this.step(e.shiftKey), y: () => this.step(true), d: one && (() => this.copy(one)), enter: () => this.try(!this.run) }[k] : e.altKey ? null : k === "escape" ? this.run ? () => this.try(false) : one && bare && (() => this.select([])) : k === "delete" && one && bare && !this.run && (() => this.remove(one)); if (f) { e.preventDefault(); e.stopPropagation(); f(); } }
}
