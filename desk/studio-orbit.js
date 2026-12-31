// Plasma Studio with the project "Orbit poster" open: the poster as it comes out, drawn by the graphics card whenever something changes,
// with what can be done on the picture itself (studio-orbit-view.js), its settings and its nodes.
import { h, icon, act, enable, dp } from "./kit.js";
import { calm } from "./state.js";
import { tool, button, whole } from "./app.js";
import { Graphs, BLANK } from "./studio.js";
import { KINDS, fresh } from "./studio-doc.js";
import { PLACE, POSTER, Poster3, FONTS, V, fontOf, forget, lay } from "./studio-orbit-doc.js";
import { Poster } from "./studio-orbit-gl.js";
import { Nodes } from "./studio-orbit-graph.js";
import { Sections } from "./studio-orbit-side.js";
import { Board } from "./studio-orbit-view.js";
const VIEWS = ["nodes", "preview"], FLAT = ["orbText", "rectangle", "circle"], SOLID = ["orbCube", "orbSphere", "orbCylinder"];

export default class Orbit {
  constructor(body, studio) {
    const { win, desk } = studio; Object.assign(this, { studio, win, desk, box: win.box, body, pics: true, part: "node", view: "preview", scope: "camera", at: "moonPlace", sharp: 1 }); this.sel = new Set(["moon"]); const doc = this.doc = new Poster3(); doc.open(POSTER()); this.now = doc.view(); this.el = h(`<canvas class="s-picture" aria-hidden="true"></canvas>`); this.poster = new Poster(this.el); this.poster.again = () => this.dirty();
    const bar = h(`<div class="x-bar s-bar"></div>`), foot = h(`<div class="x-bar s-bar s-low"></div>`), sep = () => h(`<i class="x-sep"></i>`), file = (...a) => { const b = tool(...a, true); b.classList.add("wide"); return b; };
    this.undo = tool("edit-undo", "Undo", () => this.step(false), true); this.redo = tool("edit-redo", "Redo", () => this.step(true), true); this.plus = button("Add node", "list-add", () => this.drop(this.plus, this.kinds())); this.plus.append(h(icon("arrow-down", 12))); this.plus.classList.add("s-plus");
    this.views = h(`<div class="s-views" role="group" aria-label="View"></div>`); this.views.append(...[["Nodes", "node"], ["Preview", "view-preview"]].map(([n, i], k) => tool(i, n, () => this.show(VIEWS[k]), true)));
    bar.append(file("document-new", "New", () => studio.show(studio.add(BLANK))), file("document-open", "Open", e => this.drop(e.currentTarget, studio.files())), sep(), this.undo, this.redo, sep(), this.plus, h(`<span class="s-more"></span>`), h(`<span class="grow"></span>`), this.views); this.shapes = [FLAT, SOLID].map(l => { const s = h(`<span class="s-more"></span>`); s.append(sep(), ...l.map(k => tool(KINDS[k].icon, KINDS[k].name, () => this.create(k), true))); return s; }); bar.querySelector(".s-more").replaceWith(...this.shapes);
    this.side = new Sections(this); this.board = new Board(this); this.board.page.prepend(this.el); const main = this.main = h(`<div class="s-main"></div>`), v = this.stack = h(`<div class="s-view"></div>`); v.append(this.board.el); main.append(v, h(`<i class="x-rule"></i>`), this.side.el);
    const state = this.state = h(`<span class="s-state"></span>`), side = act(h(`<span class="tab on">${icon("configure", 22)}<span class="x-w">Effects</span></span>`), "", () => { const o = main.classList.toggle("alone"); side.classList.toggle("on", !o); side.setAttribute("aria-pressed", !o); this.side.el.inert = o; }), low = h(`<div class="tabs low"></div>`); side.setAttribute("aria-pressed", true); low.append(side); foot.append(state, low);
    body.classList.add("o-doc"); body.append(bar, main, foot); doc.heard.add(w => this.heard(w)); const wake = () => this.dirty(); this.see = new IntersectionObserver(([e]) => { this.seen = e.isIntersecting; this.dirty(); }); this.see.observe(body); document.addEventListener("visibilitychange", wake);
    this.shape = new ResizeObserver(() => { const w = body.offsetWidth, was = this.narrow, phone = w < 600; if (!w) return; this.narrow = w < 820; for (const [c, on] of [["tight", w < 1130], ["tighter", w < 980], ["narrow", this.narrow], ["phone", phone]]) body.classList.toggle("s-" + c, on); if (phone !== this.phone) { this.phone = phone; this.side.draw(); } if (was !== this.narrow) this.show(this.narrow ? "preview" : this.view); }); this.shape.observe(body);
    this.gone = () => { this.over = true; this.see.disconnect(); this.shape.disconnect(); this.board.gone(); document.removeEventListener("visibilitychange", wake); cancelAnimationFrame(this.raf); clearTimeout(this.rest); this.poster.gone(); };
    this.show("preview"); this.side.draw(); this.steps(); this.dress(); whole(bar); whole(foot); this.letters(); this.start();
  }
  // until then the picture of it is there
  async start() { const ok = await this.poster.open(); await this.fonts; if (this.over) return; this.live = ok; this.states(); if (!ok) return; this.dirty(); }
  focus() { (this.view === "nodes" ? this.graph.list : this.board.desk).focus({ preventScroll: true }); }
  get graph() { if (!this.nodes) { this.nodes = new Nodes(this); this.stack.append(this.nodes.el); this.nodes.draw(); } return this.nodes; }
  get one() { const { doc, wire } = this, n = wire && doc.node(wire.from); return n ? doc.source(n) : this.sel.size === 1 ? doc.node([...this.sel][0]) : null; }
  get camera() { return this.doc.node(this.scope) ?? this.doc.nodes.find(n => n.kind === "orbCamera"); }

  // ---- what changed
  heard(what) {
    const { doc } = this; if (what === "steps") return this.steps(); if (!doc.node(this.scope)) this.scope = null; for (const id of this.sel) if (!doc.node(id)) this.sel.delete(id); if (this.link && !doc.links.some(l => l.id === this.link)) this.link = null; if (this.wire) this.wire = doc.links.find(l => l.id === this.wire.id && l.place) ?? null; if (!this.wire) this.part = "node"; if (this.at && !doc.node(this.at)) this.at = null; if (this.scope && !this.sel.size && !this.wire) this.sel.add(this.scope); if (this.board.writing && !doc.node(this.board.writing)) this.board.write(null);
    this.now = doc.view(); if (what === "place") return this.graph.draw(); this.letters(); if (what === "value") { this.side.refresh(); if (this.one?.kind === "canvas") this.board.fit(); } else { this.old = true; if (this.view === "nodes") this.cards(); this.side.draw(); this.board.fit(); } what === "value" ? this.board.draw() : this.board.dress(); this.states(); this.dirty();
  }
  // a font that comes later changes how wide the words are
  letters() { const all = this.doc.nodes.filter(n => n.kind === "orbText").map(n => fontOf({ ...n.p, font: 20 })), key = all.join(); if (key === this.lettered) return; this.lettered = key; this.fonts = Promise.all(all.map(f => document.fonts.load(f).catch(() => {}))).then(() => { forget(); if (this.over) return; this.poster.forget(); this.now = this.doc.view(); this.board.draw(); this.dirty(); }); }
  cards() { this.old = false; this.graph.draw(); }
  dress() { this.shapes[0].hidden = !!this.scope && this.view === "preview"; this.shapes[1].hidden = !this.shapes[0].hidden; }
  states() { const n = this.doc.nodes.length, p = this.doc.page, s = `<span>${this.view === "nodes" || !p ? `${n} node${n === 1 ? "" : "s"}` : p.p.size.map(Math.round).join("×")}</span>${this.live ? `<span><i></i>GPU · OpenGL</span>` : ""}`; if (this.said !== s) this.state.innerHTML = this.said = s; }

  // ---- what is chosen. at: the section of it that is open
  chose() { this.link = null; this.part = this.wire ? "transform" : "node"; this.nodes?.mark(); this.side.draw(); this.board.dress(); this.dirty(); }
  select(ids, { quiet, show } = {}) { this.sel = new Set(ids.length || !this.scope || this.view === "nodes" ? ids : [this.scope]); this.wire = null; this.at = null; if (!this.one || this.board.writing !== this.one.id) this.board.write(null); if (this.board.lining !== this.one?.id) this.board.lining = null; this.chose(); if (show && this.one) this.graph.show(this.one); }
  selectLink(id) { this.sel = new Set(); this.wire = null; this.at = null; this.chose(); this.link = id; this.graph.mark(); }
  selectWire(l) { this.sel = new Set(); this.wire = l; this.at = null; this.chose(); }
  open(id) { if (this.wire) { this.sel = new Set([this.one.id]); this.wire = null; } this.at = id; this.chose(); }
  // something on the picture: an object with the 3D Transform that places it
  choose(id) { const n = this.doc.node(id), move = n && KINDS[n.kind].flow === "3D" || n?.kind === "orbPath" ? this.board.placed(n) : null; this.select([n.kind === "orbExtrude" ? this.doc.source(n).id : id]); if (move) { this.at = move.id; this.side.draw(); } }
  enter(id) { this.board.write(null); this.board.lining = null; const was = this.scope; this.scope = id; this.select(id || was ? [id ?? was] : []); this.dress(); }

  // ---- what the buttons do
  about(n) { return this.graph.about(n); }
  kinds(add = "") { const item = k => ({ label: add + KINDS[k].name, icon: KINDS[k].icon, do: () => this.create(k) }), more = this.adds(); return [...FLAT.map(item), ...this.camera ? [{ sep: 1 }, ...SOLID.map(item)] : [], ...more.length ? [{ sep: 1 }, ...more.map(k => ({ ...item(k), do: () => this.effect(k) }))] : []]; }
  // the effects that what is chosen can go through
  adds() { const n = this.one, k = n && KINDS[n.kind]; if (!n || k.many || k.sink) return []; const s = this.doc.source(n), all = this.doc.chain(s).all, has = kind => all.some(m => m.kind === kind); if (s.kind === "orbSky") return []; if (KINDS[s.kind].light) return ["orbMove"]; if (KINDS[s.kind].flow === "3D" || has("orbExtrude")) return ["orbMaterial", "orbMove", "orbArray"]; if (s.kind === "orbText") return has("orbShadow") ? [] : ["orbShadow"]; return KINDS[s.kind].fam === "Vector" && s.kind !== "orbPath" && !has("orbGradient") ? ["orbGradient"] : []; }
  askEffect(b) { const all = this.adds(); if (!all.length) return; const root = this.desk.root.getBoundingClientRect(), k = root.width / this.desk.root.offsetWidth || 1, q = b.getBoundingClientRect(), r = { x: (q.x - root.x) / k, y: (q.y - root.y) / k, w: q.width / k, h: q.height / k }; this.desk.menu(all.map(e => ({ label: KINDS[e].name, icon: KINDS[e].icon, do: () => this.effect(e) })), { x: r.x, y: Math.max(8, r.y - all.length * 30 - 18) }, { from: r, hole: r, on: b, cls: "x-menu" }); }
  after(n) { this.select([n.id]); if (this.view === "nodes") this.graph.show(n); }
  node(kind, p = {}) { const { doc } = this, n = { id: doc.fresh(kind), kind, x: 0, y: 0, p: { ...fresh(kind), ...p } }; doc.nodes.push(n); doc.index = null; return n; }
  // a node behind another: what that one went to is now behind it
  put(kind, after, p) { const { doc } = this, n = this.node(kind, p), out = doc.from(after); for (const { link } of out) link.from = n.id; doc.index = null; doc.connect(after, n); this.free(n, after.x + 215, after.y); return n; }
  splice(s, kind) { const n = this.put(kind, this.doc.chain(s).all.at(-1)); this.doc.tell("graph"); return n; }
  effect(kind) {
    const { doc } = this, { all } = doc.chain(this.one), here = all.find(n => n.id === (this.at ?? this.one.id)), i = all.findIndex(n => n.kind === "orbExtrude"), last = !here || all.indexOf(here) < i || kind === "orbShadow" || kind === "orbGradient" ? all[Math.max(0, i)] : here; let n; const s = all[0].id, l = doc.element(all[0])?.box; doc.edit(`Add ${KINDS[kind].name}`, () => { n = this.put(kind, last, kind === "orbMaterial" && last.p.color ? { color: last.p.color } : kind === "orbGradient" ? { line: [0, 0, l[2], 0] } : {}); }); if (this.view === "nodes") return this.after(n); this.select([s]); this.open(n.id);
  }
  create(kind) {
    const { doc } = this, k = KINDS[kind], solid = k.flow === "3D"; let n; if (solid && !this.camera) return; doc.edit(`Add ${k.name}`, () => {
      n = this.node(kind, kind === "orbText" ? { font: 120 } : {}); const to = solid ? this.camera : doc.page; this.free(n, to ? to.x - (solid ? 430 : 215) : 0, to?.y ?? 0); if (!to) return; const l = doc.connect(n, to); if (solid) this.put("orbMove", n, { pos: this.spot() }); else { const [x, y, w, hh] = doc.element(n).box, [W, H] = to.p.size; l.place = { ...structuredClone(PLACE), pos: [Math.round((W - w) / 2 - x), Math.round((H - hh) / 2 - y)] }; } });
    if (this.view === "nodes") return this.after(n); if (solid) { if (!this.scope) this.enter(this.camera.id); } else if (this.scope) this.enter(null); this.choose(n.id);
  }
  // where a new object can be seen: nearer than what is in the middle of the picture, and over the podium
  spot() { const c = this.camera.p, up = V.add(c.centre, [0, 130, 0]), turn = c.orbit.map(v => v * Math.PI / 180), n = this.doc.nodes.filter(n => n.kind === "orbMove").length % 5; return V.add(up, [Math.sin(turn[1]) * 330 + (n - 2) * 70 * Math.cos(turn[1]), 0, Math.cos(turn[1]) * 330 - (n - 2) * 70 * Math.sin(turn[1])]).map(Math.round); }
  remove(nodes) { const { doc } = this; if (this.link && !nodes) return doc.edit("Disconnect", () => doc.cut({ id: this.link })); nodes ??= [...this.sel].map(i => doc.node(i)); if (nodes.length) doc.edit(nodes.length > 1 ? "Delete Nodes" : "Delete Node", () => doc.remove(nodes)); }
  // on the picture: the object with everything it went through
  removeWhole() { const { doc } = this, n = this.one; if (!n || KINDS[n.kind].many) return; const { all } = doc.chain(n); doc.edit("Delete", () => { const ids = new Set(all.map(m => m.id)); doc.links = doc.links.filter(l => !ids.has(l.from) && !ids.has(l.to)); doc.nodes = doc.nodes.filter(m => !ids.has(m.id)); doc.index = null; }); this.select([]); }
  key(e) { if (e.defaultPrevented || e.target.matches("input, textarea") || this.desk.menus?.length) return; const k = e.key.toLowerCase(), f = e.ctrlKey || e.metaKey ? { z: () => this.step(e.shiftKey), y: () => this.step(true) }[k] : e.altKey ? null : { e: () => this.askEffect(this.side.add), delete: this.view === "preview" && (() => this.removeWhole()) }[k]; if (f) { e.preventDefault(); e.stopPropagation(); f(); } }
  export() { const { el, doc } = this, page = doc.page; if (!this.live || !page || this.saving) return; const [w, hh] = page.p.size.map(Math.round); this.next = [el.width, el.height]; this.saving = true; el.width = w; el.height = hh; this.poster.render(this.now); el.toBlob(b => { this.saving = false; this.dirty(); if (!b) return; const a = document.createElement("a"); a.download = "Orbit poster.png"; a.href = URL.createObjectURL(b); a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 5e3); }); }

  // the page is shown as it is before its effects, or after the one whose settings are open
  get shot() { const { now, at, one } = this, i = now.finish.findIndex(n => n.id === (at ?? one?.id)); return { ...now, finish: now.finish.slice(0, i + 1) }; }
  // ---- the picture: only when something changed and somebody sees it
  show(view) {
    if (view === "nodes" && this.narrow) view = "preview"; this.view = view; [...this.views.children].forEach((t, i) => { t.classList.toggle("checked", VIEWS[i] === view); t.setAttribute("aria-pressed", VIEWS[i] === view); }); this.body.dataset.view = view; const nodes = view === "nodes"; if (nodes) { this.board.write(null); this.graph; if (this.old) this.cards(); this.copies(); this.side.draw(); } this.board.el.inert = nodes; if (this.nodes) this.nodes.el.inert = !nodes;
    if (!nodes) { const n = this.one, s = n && this.doc.source(n), c = s && (KINDS[s.kind].flow === "3D" || s.kind === "orbPath") && this.doc.nodes.find(m => m.kind === "orbCamera" && this.doc.behind(m).has(s)); if (n?.kind === "orbCamera") this.scope &&= n.id; else if (c) this.scope = c.id; else if (s || !this.scope) this.scope = null; if (!n && this.scope) this.sel = new Set([this.scope]); this.board.fit(); this.board.dress(); }
    this.dress(); this.states(); this.dirty();
  }
  size(w, hh) { this.want = [w, hh]; this.fits(); }
  fits() { if (!this.want || this.view === "nodes") return; const k = devicePixelRatio * this.sharp, most = Math.min(1, 1920 / (this.want[0] * k)), a = Math.max(2, Math.round(this.want[0] * k * most)), b = Math.max(2, Math.round(this.want[1] * k * most)), { el } = this; this.next = null; if (el.width === a && el.height === b) return; this.next = [a, b]; this.dirty(); }
  // the small pictures on the cards
  copies() { const all = this.others = []; for (const n of this.doc.nodes) { const p = this.graph.pic(n) && this.graph.cards.get(n.id)?.querySelector(".pic"); if (!p) continue; let c = p.querySelector(".s-copy"); if (!c) p.append(c = h(`<canvas class="s-copy" aria-hidden="true"></canvas>`)); all.push({ id: n.id, c, g: c.getContext("2d") }); } this.dirty(); }
  scaled(z) { const k = Math.min(2.5, Math.ceil(z * devicePixelRatio * 2) / 2); if (k !== this.little) { this.little = k; this.dirty(); } }
  smalls() {
    const { doc, el, now, poster } = this, k = this.little || 1; if (!now || !this.others) return; const seen = this.sight = {}, W = Math.round(168 * k), at = (w, hh) => { const q = Math.min(168 / w, 96 / hh); return [Math.round(w * q * k), Math.round(hh * q * k)]; }, draw = (view, o) => { const [w, hh] = at(...view.size); if (el.width !== w || el.height !== hh) { el.width = w; el.height = hh; } poster.render(view); this.stamp(o, el, w, hh, k); };
    for (const o of this.others) { const n = doc.node(o.id), i = now.finish.findIndex(m => m.id === o.id); if (!n) continue; if (n.kind === "orbGradient") { const f = doc.from(doc.into(n)[0]?.node ?? n)[0] && doc.element(n); if (!f?.gradient) { this.stamp(o); continue; } const [w, hh] = at(f.w, f.h); draw({ size: [f.w, f.h], fill: "#ffffff", layers: [{ ...f, m: [1, 0, 0, 1, 0, 0] }], finish: [] }, o); } else if (n.kind === "orbCamera") { const l = doc.element(n); draw({ size: [l.w, l.h], fill: document.documentElement.dataset.scheme === "dark" ? "#17171c" : "#f1f0f2", layers: [{ ...l, m: [1, 0, 0, 1, 0, 0] }], finish: [] }, o); } else if (n.kind === "canvas") draw({ ...now, finish: [] }, o); else if (i >= 0 || n.off) draw({ ...now, finish: now.finish.slice(0, i + 1) }, o); else this.stamp(o); }
  }
  stamp(o, from, w = 0, hh = 0, k = 1) { if (o.c.width !== w || o.c.height !== hh) { o.c.width = w; o.c.height = hh; o.c.style.width = w / k + "px"; o.c.style.height = hh / k + "px"; } if (from) o.g.drawImage(from, 0, 0); }
  dirty() { this.stale = true; this.raf ||= requestAnimationFrame(t => this.frame(t)); }
  // while something is dragged on a slow machine the picture is less sharp, and sharp again when it rests
  frame(t) {
    this.raf = 0; if (!this.stale || this.saving || this.over || !this.live || !this.seen || document.hidden || this.win.min || this.body.hidden || !this.box.isConnected) return; const d = t - (this.last ?? 0); this.last = t; if (d < 150) { this.pace = (this.pace ?? 16) * .8 + d * .2; if (this.pace > 34 && this.sharp === 1) { this.sharp = .6; this.pace = 16; this.fits(); } } if (this.sharp < 1) { clearTimeout(this.rest); this.rest = setTimeout(() => { this.sharp = 1; this.pace = 16; this.fits(); this.dirty(); }, 200); } this.paint();
  }
  paint() { this.stale = false; if (!this.live || !this.now) return; if (this.view === "nodes") return this.smalls(); if (this.next) { [this.el.width, this.el.height] = this.next; this.next = null; } this.poster.render(this.shot); if (!this.shown) { this.shown = true; const s = this.board.page.querySelector(".o-still"); s.classList.add("gone"); setTimeout(() => s.remove(), calm() ? 0 : 300); } }
}
for (const k of ["menu", "drop", "free", "copy", "bypass", "steps", "step"]) Orbit.prototype[k] = Graphs.prototype[k];
