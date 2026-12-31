// Plasma Studio, small: a window with a tab for each document (studio-tabs.js), and the one that is a graph: nodes, wires and settings
// that work, and the picture they make. In its section it is the only window of a desktop of its own.
import "./more-icons.js";
import { h, icon, act, enable, boxIn, dp } from "./kit.js";
import { on, calm } from "./state.js";
import { tool, button, whole } from "./app.js";
import { start as desktop } from "./desk.js";
import { Doc, KINDS, EFFECTS, SOURCES, EMPTY, fresh } from "./studio-doc.js";
import { Picture, night, NOWHERE, sizeOf, LENGTH } from "./studio-gl.js";
import { Graph } from "./studio-graph.js";
import { Side } from "./studio-side.js";
import { Stage } from "./studio-stage.js";
import { Studio } from "./studio-tabs.js";
const VIEWS = ["nodes", "preview"], WIDE = 96 * 16 / 9;

export class Graphs {
  constructor(body, studio) {
    const { win, desk } = studio; this.studio = studio; this.win = win; this.desk = desk; this.box = win.box; this.body = body; this.focus = () => this.graph.list.focus({ preventScroll: true }); const doc = this.doc = new Doc(); this.sel = new Set(["contrast1"]); this.pics = true; this.view = "nodes"; this.t = 8; this.playing = !calm(); this.picture = new Picture(); this.picture.el.paint = () => this.paint(); this.picture.again = () => { this.states(); this.dirty(); }; setTimeout(() => this.picture.open(), 80);
    const bar = h(`<div class="x-bar s-bar"></div>`), foot = h(`<div class="x-bar s-bar s-low"></div>`), sep = () => h(`<i class="x-sep"></i>`), file = (...a) => { const b = tool(...a, true); b.classList.add("wide"); return b; };
    this.undo = tool("edit-undo", "Undo", () => this.step(false), true); this.redo = tool("edit-redo", "Redo", () => this.step(true), true); this.plus = button("Add node", "list-add", () => this.drop(this.plus, this.kinds())); this.plus.append(h(icon("arrow-down", 12))); this.plus.classList.add("s-plus");
    const clean = tool("distribute-graph-directed", "Clean up", () => this.graph.tidy(), true); clean.classList.add("s-only");
    this.views = h(`<div class="s-views" role="group" aria-label="View"></div>`); this.views.append(...[["Nodes", "node"], ["Preview", "view-preview"]].map(([n, i], k) => tool(i, n, () => this.show(VIEWS[k]), true)));
    bar.append(file("document-new", "New", () => studio.show(studio.add(BLANK))), file("document-open", "Open", e => this.drop(e.currentTarget, studio.files())), sep(), this.undo, this.redo, clean, sep(), this.plus, h(`<span class="s-more"></span>`), h(`<span class="grow"></span>`), this.views); bar.querySelector(".s-more").append(sep(), ...["text", "rectangle", "circle"].map(k => tool(KINDS[k].icon, KINDS[k].name, () => this.create(k), true)));
    this.graph = new Graph(this); this.side = new Side(this); this.stage = new Stage(this); const main = this.main = h(`<div class="s-main"></div>`), rule = h(`<i class="x-rule"></i>`); main.append(h(`<div class="s-view"></div>`), rule, this.side.el); main.firstChild.append(this.stage.el, this.graph.el);
    const state = this.state = h(`<span class="s-state"></span>`), side = this.sideTab = act(h(`<span class="tab on">${icon("configure", 22)}<span class="x-w">Effects</span></span>`), "", () => { const o = main.classList.toggle("alone"); side.classList.toggle("on", !o); side.setAttribute("aria-pressed", !o); this.side.el.inert = o; }); side.setAttribute("aria-pressed", true); const low = h(`<div class="tabs low"></div>`); low.append(side); foot.append(state, low);
    body.append(bar, main, foot); whole(bar); whole(foot); doc.heard.add(w => this.heard(w));
    this.off = on(() => this.colors()); this.see = new IntersectionObserver(([e]) => { this.seen = e.isIntersecting; this.dirty(); }); this.see.observe(body); const wake = () => this.dirty(); document.addEventListener("visibilitychange", wake); this.gone = () => { this.off(); this.see.disconnect(); this.shape.disconnect(); document.removeEventListener("visibilitychange", wake); cancelAnimationFrame(this.raf); };
    this.shape = new ResizeObserver(() => { const w = body.offsetWidth, was = this.narrow; if (!w) return; body.classList.toggle("s-tight", w < 1130); body.classList.toggle("s-tighter", w < 980); this.narrow = w < 820; body.classList.toggle("s-narrow", this.narrow); const phone = w < 600; body.classList.toggle("s-phone", phone); if (phone !== this.phone) { this.phone = phone; if (phone) { this.pics = false; this.graph.draw(); if (!doc.back.length) { for (const [id, p] of this.graph.lay()) Object.assign(doc.node(id), p); doc.tell("graph"); } } this.side.at = null; this.side.draw(); } if (was !== this.narrow) { this.graph.moved = false; this.put(); } }); this.shape.observe(body);
    this.colors(); this.show("nodes"); this.graph.draw(); this.side.draw(); this.steps();
  }
  get one() { return this.wire ? this.doc.node(this.wire.from) : this.sel.size === 1 ? this.doc.node([...this.sel][0]) : null; }
  dress() {}
  // ---- what changed
  heard(what) {
    if (what === "steps") return this.steps(); for (const id of this.sel) if (!this.doc.node(id)) this.sel.delete(id); if (this.link && !this.doc.links.some(l => l.id === this.link)) this.link = null; if (this.wire) this.wire = this.doc.links.find(l => l.id === this.wire.id && l.place) ?? null; if (!this.wire) this.part = "node";
    if (what === "value") { this.side.refresh(); if (this.one?.kind === "canvas" || this.host === this.stage.page) this.stage.fit(); } else if (what === "place") this.graph.draw(); else { this.graph.draw(); this.side.draw(); this.stage.fit(); } this.states(); this.dirty();
  }
  steps() { this.studio.mark(this, this.doc.back.length > 0); enable(this.undo, this.doc.back.length); enable(this.redo, this.doc.ahead.length); }
  step(ahead) { ahead ? this.doc.redo() : this.doc.undo(); this.steps(); }
  states() { const n = this.doc.nodes.length, p = this.doc.page; this.state.innerHTML = `<span>${this.view === "nodes" || !p ? `${n} node${n === 1 ? "" : "s"}` : p.p.size.join("×")}</span>${this.picture.gl ? `<span><i></i>GPU · OpenGL</span>` : ""}`; }
  select(ids, { quiet, show } = {}) { this.sel = new Set(ids); this.link = null; this.wire = null; this.part = "node"; this.graph.mark(); if (!quiet) this.side.draw(); this.stage.box(); if (show && this.one) this.graph.show(this.one); }
  selectLink(id) { this.sel = new Set(); this.link = id; this.wire = null; this.part = "node"; this.graph.mark(); this.side.draw(); this.stage.box(); }
  // the place of an element: it is on the wire into the canvas
  selectWire(l) { this.sel = new Set(); this.link = null; this.wire = l; this.part = "transform"; this.graph.mark(); this.side.draw(); this.stage.box(); }

  // ---- what the buttons do
  menu(items, at) { this.desk.menu(items.filter(Boolean), at, { cls: "x-menu" }); }
  drop(b, items) { const r = boxIn(b, this.desk.root), W = this.desk.W, right = r.x > W * .7; this.desk.menu(items.filter(Boolean), { x: right ? -(r.x + r.w) : r.x, y: r.y + r.h + 2 }, { from: r, hole: r, on: b, cls: "x-menu" }); }
  kinds(add = "") { const item = k => ({ label: add + (KINDS[k].title ?? KINDS[k].name), icon: KINDS[k].icon, do: () => this.create(k) }); return [...SOURCES.map(item), { sep: 1 }, ...EFFECTS.map(item), ...this.doc.page ? [] : [{ sep: 1 }, item("canvas")]]; }
  askEffect(b) { if (!this.one || KINDS[this.one.kind].many) return; const items = EFFECTS.map(k => ({ label: KINDS[k].name, icon: KINDS[k].icon, do: () => this.effect(k) })), r = boxIn(b, this.desk.root); this.desk.menu(items, { x: r.x, y: Math.max(8, r.y - items.length * 30 - 18) }, { from: r, hole: r, cls: "x-menu" }); }
  // a place where no other card is
  free(n, x, y) { const { graph, doc } = this, s = graph.size(n), hits = () => doc.nodes.some(o => { if (o === n) return false; const k = graph.size(o); return x < o.x + k.w + 20 && x + s.w + 20 > o.x && y < o.y + k.h + 20 && y + s.h + 20 > o.y; }); x = Math.round(x / 20) * 20; y = Math.round(y / 20) * 20; while (hits()) y += 20; n.x = x; n.y = y; }
  after(n) { this.select([n.id]); const g = this.graph; g.moved && !this.phone ? g.show(n) : g.fit(true); }
  create(kind) {
    const { doc, graph } = this; if (EFFECTS.includes(kind) && this.one && !KINDS[this.one.kind].many) return this.effect(kind); let n; doc.edit(`Add ${KINDS[kind].name}`, () => { n = { id: doc.fresh(kind), kind, x: 0, y: 0, p: fresh(kind) }; const page = doc.page, b = graph.box(); doc.nodes.push(n); doc.index = null; page && !KINDS[kind].in ? this.free(n, page.x - 240, page.y) : this.free(n, b.x, b.y + b.h + 20); if (page && !KINDS[kind].in) { const l = doc.connect(n, page), [w, hh] = sizeOf(n), [W, H] = page.p.size; if (kind !== "video") l.place = { ...structuredClone(NOWHERE), pos: [Math.round((W - w) / 2), Math.round((H - hh) / 2)] }; } }); this.after(n);
  }
  effect(kind) {
    const { doc } = this, at = this.one; let n; doc.edit(`Add ${KINDS[kind].name}`, () => { n = { id: doc.fresh(kind), kind, x: 0, y: 0, p: fresh(kind) }; const out = doc.from(at); doc.nodes.push(n); for (const { link } of out) link.from = n.id; doc.index = null; doc.connect(at, n);
      // what comes after it makes room
      const x = at.x + 220, rest = new Set(), go = m => { for (const { node } of doc.from(m)) if (!rest.has(node)) { rest.add(node); go(node); } }; go(n); const near = Math.min(...[...rest].map(m => m.x)), by = Math.max(0, x + 220 - near); if (Number.isFinite(by)) for (const m of rest) m.x += by; this.free(n, x, at.y); }); this.after(n);
  }
  copy(n) { const { doc } = this; let m; doc.edit("Duplicate", () => { m = { ...structuredClone(n), id: doc.fresh(n.kind) }; doc.nodes.push(m); doc.index = null; this.free(m, n.x + 20, n.y + 20); for (const { link, node } of doc.into(n)) if (!KINDS[n.kind].many) doc.connect(node, m); for (const { link, node } of doc.from(n)) if (KINDS[node.kind].many) { const l = doc.connect(m, node); if (link.place) l.place = { ...structuredClone(link.place), pos: link.place.pos.map(v => v + 60) }; } }); this.after(m); }
  remove(nodes) { const { doc } = this; if (this.link && !nodes) return doc.edit("Disconnect", () => doc.cut({ id: this.link })); nodes ??= [...this.sel].map(i => doc.node(i)); if (nodes.length) doc.edit(nodes.length > 1 ? "Delete Nodes" : "Delete Node", () => doc.remove(nodes)); }
  bypass(n) { this.doc.edit(n.off ? "Turn Back On" : "Bypass", () => { this.doc.node(n.id).off = !n.off; }); }
  key(e) { if (e.defaultPrevented || e.target.matches("input") || this.desk.menus?.length) return; const ctrl = e.ctrlKey || e.metaKey, k = e.key.toLowerCase(), f = ctrl ? { z: () => this.step(e.shiftKey), y: () => this.step(true) }[k] : e.altKey ? null : { e: () => this.askEffect(this.side.add), " ": this.view === "preview" && !e.target.matches("[role=button],[role=tab],[role=checkbox]") && (() => this.run(!this.playing)) }[k]; if (f) { e.preventDefault(); e.stopPropagation(); f(); } }

  // ---- the picture is there once: on the card of the canvas or in the preview. Everywhere else are copies of it
  show(view) { this.view = view; [...this.views.children].forEach((t, i) => { t.classList.toggle("checked", VIEWS[i] === view); t.setAttribute("aria-pressed", VIEWS[i] === view); }); this.body.dataset.view = view; this.put(); this.states(); }
  put() { this.stage.el.inert = this.view === "nodes" && !this.narrow; this.graph.el.inert = this.view === "preview" && !this.narrow; const wide = this.view === "preview" || this.narrow, page = this.doc.page, card = page && this.graph.cards.get(page.id)?.querySelector(".pic"), host = wide ? this.stage.page : card; if (host && this.host !== host) { this.host = host; host.append(this.picture.el); } this.copies();
    if (wide) { this.stage.fit(); if (this.narrow && this.graph.W) this.graph.fit(); } else this.scaled(this.graph.cam.z, true); this.dirty(); }
  copies() { this.others = []; for (const n of this.doc.nodes) { if (n.kind !== "video" && n.kind !== "canvas") continue; const p = this.graph.cards.get(n.id)?.querySelector(".pic"); if (!p) continue; const own = n.kind === "canvas" && this.host === p; let c = p.querySelector(".s-copy"); if (own) { c?.remove(); continue; } if (!c) p.append(c = h(`<canvas class="s-copy" aria-hidden="true"></canvas>`)); this.others.push({ c, g: c.getContext("2d"), film: n.kind === "video" }); } this.scaled(this.graph.cam.z, true); }
  scaled(z, now) { clearTimeout(this.sizeT); const f = () => { const k = z * devicePixelRatio, page = this.doc.page, [W, H] = page?.p.size ?? [16, 9], q = Math.min(168 / W, 96 / H); if (page && this.host !== this.stage.page) { const el = this.picture.el; el.style.width = W * q + "px"; el.style.height = H * q + "px"; if (this.picture.size(Math.max(64, W * q * k), Math.max(36, H * q * k))) this.paint(); } for (const o of this.others ?? []) { const w = Math.round((o.film ? WIDE : W * q) * k), hh = Math.round((o.film ? 96 : H * q) * k); o.c.style.width = (o.film ? WIDE : W * q) + "px"; o.c.style.height = (o.film ? 96 : H * q) + "px"; if (o.c.width !== w || o.c.height !== hh) { o.c.width = w; o.c.height = hh; this.dirty(); } } }; now ? f() : this.sizeT = setTimeout(f, 120); }
  size(w, hh) { const k = devicePixelRatio, most = Math.min(1, 1920 / (w * k)); this.picture.el.style.width = this.picture.el.style.height = ""; if (this.picture.size(w * k * most, hh * k * most)) this.paint(); }
  colors() { const hue = +getComputedStyle(this.box).getPropertyValue("--tk-hue") || 220; if (hue !== this.picture.hue) { this.picture.hue = hue; this.small = null; } this.dirty(); }
  run(on) { this.playing = on; this.last = 0; this.stage.tell(); this.dirty(); }
  dirty() { this.stale = true; this.raf ||= requestAnimationFrame(t => this.frame(t)); }
  frame(now) {
    this.raf = 0; if (!this.seen || document.hidden || this.win.min || !this.box.isConnected) return; const go = this.playing && !this.hold; if (go || this.hold || this.playing) this.raf = requestAnimationFrame(t => this.frame(t)); if (!this.stale && (!go || now - this.last < 31)) return;
    if (go) { this.t = (this.t + Math.min(.1, (now - (this.last || now)) / 1000)) % LENGTH; this.last = now; } this.paint(); this.stage.tick();
  }
  paint() { this.stale = false; const { page } = this.doc, { picture, t } = this; if (page) picture.render(this.doc, page, t); for (const o of this.others ?? []) { const { width: w, height: hh } = o.c; if (!w) continue; if (o.film) (this.small ??= night(512, 288, picture.hue)).paint(o.g, w, hh, t); else o.g.drawImage(picture.el, 0, 0, w, hh); } }
}

// a document without anything in it
class Blank extends Graphs { constructor(...a) { super(...a); this.doc.open(EMPTY()); this.select([]); } }
export const BLANK = { title: "Untitled", load: () => Blank };
export const DOCS = [
  { title: "Northern Shores", icon: "video-x-generic", load: () => import("./studio-film.js").then(m => m.default) },
  { title: "DSC_4127.NEF", icon: "camera-photo-symbolic", load: () => import("./studio-photo.js").then(m => m.default) },
  { title: "Night sky", icon: "node", load: () => Graphs },
  { title: "Orbit poster", icon: "camera-photo", load: () => import("./studio-orbit.js").then(m => m.default) },
  { title: "Slow Radio", icon: "view-presentation", load: () => import("./studio-radio.js").then(m => m.default) },
];

export const APP = { name: "Plasma Studio", about: "Video, images and vector graphics", icon: "love.nicco.plasmastudio", cat: "Graphics", cls: "x-app studio", w: 1264, h: 726, minW: 420, minH: 420, single: true, build(win, _, desk) { win.studio = new Studio(win, desk, DOCS); } };
// a desktop with this window on it. Until somebody comes in, nothing of it takes the keyboard
export function start(root) {
  root.inert = true; root.classList.add("tk"); const desk = desktop(root, { desks: 1, begin: desk => { Object.defineProperty(desk.apps, "studio", { value: APP }); desk.panel.pinned = ["files", "settings", "studio"]; const w = desk.open("studio"), a = desk.area(); w.morph.finish(); if (w.mode === "normal") { w.w = Math.round(Math.min(a.w - 24, Math.max(1264, a.w * .84))); w.h = Math.round(Math.min(a.h - 16, Math.max(760, a.h * .9))); w.x = a.x + Math.round((a.w - w.w) / 2); w.y = a.y + Math.round((a.h - w.h) / 2); desk.place(w); }
    // its icons in a column, so that the window is beside them. Without room for that they wait until it is closed
    root.classList.toggle("covered", w.x - a.x < 116);
    const all = root.querySelector(".deskicons")?.icons; if (all) { all.down = true; all.at.clear(); all.draw(); } desk.tell(); } });
  if (root.contains(document.activeElement)) document.activeElement.blur(); root.inert = false; root.desk = desk; return desk;
}
