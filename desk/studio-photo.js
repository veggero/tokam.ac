// A document of Plasma Studio that is a photograph: a raw file with its effects, the picture they make, and what is set on the
// picture itself: a crop, a gradient for a mask, a vignette, and the line between before and after.
import { h, icon, act, enable, boxIn, dp } from "./kit.js";
import { on } from "./state.js";
import { tool, button, whole } from "./app.js";
import { follow } from "./hand.js";
import { Doc, KINDS, says, same, nice } from "./studio-doc.js";
import { BLANK } from "./studio.js";
import { Develop } from "./studio-photo-gl.js";
import { PhotoSide, fresh } from "./studio-photo-side.js";
import { W, H, clampTo, grip, kept, ratio, unturned } from "./studio-photo-math.js";
const FILE = "DSC_4127.NEF", QUICK = ["toneeq", "curves", "vibrance", "crop"], MORE = ["vignette"], COLOR = ["exposure", "curves", "toneeq", "saturation", "vibrance"], ZOOMS = [.125, .25, .5, 1, 2, 4, 8], MASKED = k => KINDS[k].in && k !== "crop";
const N = (kind, p, more) => ({ id: kind + 1, kind, p: { ...fresh(kind), ...p }, ...more });
const EDIT = () => [N("raw", { balance: "Custom", temp: 5300, tint: 28, ev: .12, highlights: "Rebuild", noise: 18 }), N("toneeq", { blacks: [1.6, 1.55, 1.6], shadows: [1.7, 1.6, 1.5], midtones: [.35, .2, .1], highlights: [0, -.05, -.1], whites: [-.1, -.15, -.2], smoothing: 14 }), N("exposure", { exposure: -1.1, gain: [1.03, 1, 1.04] }, { mask: { a: [1080, 30], b: [1080, 540], feather: 0, invert: false } }), N("curves", { curves: [[[0, 0], [.22, .175], [.7, .775], [1, 1]], [[0, 0], [.22, .17], [.7, .76], [1, 1]], [[0, .015], [.22, .18], [.7, .74], [1, .985]], [[0, 0], [1, 1]]] }), N("vibrance", { amount: .6 }), N("vignette", { amount: .3, radius: .36, falloff: .5 })];

class Photo extends Doc {
  open() { Object.assign(this, { nodes: EDIT(), title: FILE, scope: true, back: [], ahead: [] }); this.order(this.nodes); this.tell("graph"); }
  get now() { return JSON.stringify({ nodes: this.nodes, links: this.links, scope: this.scope }); }
  order(l) { this.nodes = l; this.links = l.slice(1).map((n, i) => ({ id: i + 1, from: l[i].id, to: n.id })); this.index = null; }
  name(n) { return n.kind === "raw" ? FILE : KINDS[n.kind].name; }
  summary(n) { return n.kind === "raw" ? `Raw photo · ${this.brief_ ? "" : `${W}×${H} · 14-bit · `}Nikon D850` : `${KINDS[n.kind].fam} · on ${FILE}`; }
  brief(kind, p) { if (kind === "raw") return FILE; if (kind === "crop") { const b = kept(p); return `${Math.round(b.w)}×${Math.round(b.h)}`; } if (kind === "curves") return ""; const all = KINDS[kind].rows.flatMap(r => r.type === "wheels" ? r.of : r.type === "content" ? [] : r).filter(r => !same(p[r.k], r.v)), one = r => !r.from && r.from !== 0 ? "" : " " + (Array.isArray(p[r.k]) ? (v => (r.from < 0 && v > 0 ? "+" : "") + v.toFixed(2))(p[r.k].reduce((a, b) => a + b) / 3) : says(r, p[r.k]).join("")); return all.length === 1 && all[0].l === KINDS[kind].name ? one(all[0]).trim() : all.map(r => r.l.toLowerCase() + one(r)).join(" · "); }
}

export default class Editor {
  constructor(body, studio) {
    const { win, desk } = studio; Object.assign(this, { studio, win, desk, body, box: win.box, room: [0, 0], sel: "raw1", part: "node", split: .44, compare: true, cam: null }); const doc = this.doc = new Photo(); this.graph = { about: n => this.about(n, this.part === "mask") };
    const bar = h(`<div class="x-bar s-bar"></div>`), foot = h(`<div class="x-bar s-bar s-low"></div>`), sep = () => h(`<i class="x-sep"></i>`), file = (...a) => { const b = tool(...a, true); b.classList.add("wide"); return b; };
    this.undo = tool("edit-undo", "Undo", () => this.step(false), true); this.redo = tool("edit-redo", "Redo", () => this.step(true), true); this.plus = button("Add node", "list-add", () => this.drop(this.plus, this.kinds())); this.plus.append(h(icon("arrow-down", 12))); this.plus.classList.add("s-plus");
    const quick = h(`<span class="p-quick"></span>`), all = QUICK.map(k => tool(KINDS[k].icon, KINDS[k].name, () => this.effect(k), true)), more = tool("overflow-menu", "More effects", () => this.drop(more, [...[...QUICK.filter((_, i) => !all[i].offsetWidth), 0, ...MORE].map(k => k ? this.item(k) : { sep: 1 })].filter((m, i) => i || !m.sep))); quick.append(...all, more);
    bar.append(file("document-new", "New", () => studio.show(studio.add(BLANK))), file("document-open", "Open", e => this.drop(e.currentTarget, studio.files())), sep(), this.undo, this.redo, sep(), this.plus, sep(), quick);
    const main = this.main = h(`<div class="s-main"><div class="s-view"></div><i class="x-rule"></i></div>`), view = this.view = main.firstChild; this.side = new PhotoSide(this); main.append(this.side.el);
    view.append(h(`<div class="p-stage"><div class="p-sheet"></div><canvas class="p-picture" role="img" aria-label="${FILE}"></canvas><svg class="p-over" aria-hidden="true"></svg><div class="p-split"><i></i><b><svg width="16" height="12" viewBox="0 0 16 12"><path d="M5 1 .8 6 5 11M11 1l4.2 5L11 11"/></svg></b><span class="was">Before</span><span class="is">After</span></div><span class="s-float p-tip" hidden></span></div>`), this.chip = h(`<div class="s-float p-chip"></div>`)); [this.sheet, this.canvas, this.over, this.line, this.tip] = view.firstChild.children; this.stage = view.firstChild;
    const flip = (name, label, f) => { const b = tool(name, label, f, true); b.setAttribute("role", "checkbox"); return b; }; this.veil = flip("view-visible", "Mask overlay", () => { this.red = !this.red; this.tell(); this.dirty(); }); this.red = true; this.both = flip("view-split-left-right", "Before / after", () => { this.compare = !this.compare; this.tell(); this.dirty(); }); this.much = act(h(`<span class="x-tool text p-zoom"><span></span>${icon("arrow-down", 12)}</span>`), "Zoom", () => this.zooms()); this.chip.append(this.veil, this.both, h(`<i class="x-sep"></i>`), this.much, tool("zoom-fit-best", "Fit to View", () => { this.cam = null; this.fit(); }));
    const state = this.state = h(`<span class="s-state"></span>`), side = this.sideTab = act(h(`<span class="tab on">${icon("configure", 22)}<span class="x-w">Effects</span></span>`), "", () => { const o = main.classList.toggle("alone"); side.classList.toggle("on", !o); side.setAttribute("aria-pressed", !o); this.side.el.inert = o; this.dirty(true); }); side.setAttribute("aria-pressed", true); const low = h(`<div class="tabs low"></div>`); low.append(side); foot.append(state, low);
    body.dataset.view = "preview"; body.append(bar, main, foot); whole(bar); whole(foot); whole(this.chip); doc.heard.add(w => this.heard(w));
    this.dev = new Develop(this.canvas, { ready: () => { this.side.refresh(); this.tell(); this.dirty(true); }, seen: (n, b) => this.side.seen(n, b) }); setTimeout(() => this.dev.open(), 60); this.hands();
    this.off = on(() => { this.red_ = null; this.tell(); this.plot?.paint(); }); this.see = new IntersectionObserver(([e]) => { this.seen = e.isIntersecting; this.dirty(); }); this.see.observe(body); const wake = () => this.dirty(); document.addEventListener("visibilitychange", wake); this.gone = () => { this.over_ = true; this.off(); this.see.disconnect(); this.shape.disconnect(); document.removeEventListener("visibilitychange", wake); cancelAnimationFrame(this.raf); this.dev.gone(); };
    this.shape = new ResizeObserver(() => { const w = body.offsetWidth; if (!w) return; body.classList.toggle("s-tight", w < 1130); body.classList.toggle("s-tighter", w < 980); this.narrow = w < 820; body.classList.toggle("s-narrow", this.narrow); const phone = w < 600, low = body.offsetHeight < 560, brief = w < 980; if (phone !== this.phone || low !== this.low) { this.phone = phone; this.low = low; body.classList.toggle("s-phone", phone); this.side.fold(phone || low); /* the settings first where there is no room for both */ this.side.draw(); } if (brief !== doc.brief_) { doc.brief_ = brief; this.side.line(); } this.room = [view.offsetWidth, view.offsetHeight]; this.fit(); }); this.shape.observe(body); this.shape.observe(view);
    for (const n of doc.nodes.slice(1, 4)) if (n.kind !== "exposure") this.side.open.set(n.id, true); this.side.draw(); this.steps(); this.tell();
  }
  get one() { return this.doc.node(this.sel) ?? this.doc.nodes[0]; }
  get crop() { return this.doc.nodes.find(n => n.kind === "crop" && !n.off); }
  // the crop that is being set: all of the photo is there meanwhile
  get cutting() { return this.one.kind === "crop" && !this.one.off ? this.one : null; }
  focus() { this.box.focus({ preventScroll: true }); }
  dress() {}
  heard(what) { if (what === "steps") return this.steps(); if (!this.doc.node(this.sel)) { this.sel = this.doc.nodes[0].id; this.part = "node"; } if (this.part === "mask" && !this.one.mask) this.part = "node"; if (what === "value") this.side.refresh(); else this.side.draw(); this.fit(true); this.tell(); this.dirty(true); }
  steps() { this.studio.mark(this, this.doc.back.length > 0); enable(this.undo, this.doc.back.length); enable(this.redo, this.doc.ahead.length); }
  step(ahead) { ahead ? this.doc.redo() : this.doc.undo(); this.steps(); }
  tell() {
    const { w, h: hh } = this.page, masks = this.part === "mask", say = (b, v) => { b.classList.toggle("checked", !!v); b.setAttribute("aria-checked", !!v); }; this.veil.hidden = !masks; say(this.veil, this.red); say(this.both, this.compare);
    const state = this.armed ? `<span>${this.armed === "gray" ? "Click a gray in the picture · Esc to stop" : "Drag to draw a Gradient Mask · Esc to stop"}</span>` : `<span>${Math.round(w)}×${Math.round(hh)}</span>${this.dev?.on ? `<span><i></i>GPU · OpenGL</span><span>16-bit float</span>` : ""}`; if (state !== this.said) this.state.innerHTML = this.said = state; this.stage.classList.toggle("armed", !!this.armed); this.place();
  }
  select([id], part = "node") { if (!id) return; const was = this.cutting; this.sel = id; this.part = part; this.arm(null, true); this.side.draw(); if (was !== this.cutting) this.cam = null; this.fit(); this.tell(); this.dirty(true); }
  arm(what, quiet) { if (this.armed === what) return; this.armed = what; if (!quiet) { this.side.refresh(); this.tell(); } }

  // ---- what the buttons do
  menu(items, at) { this.desk.menu(items.filter(Boolean), at, { cls: "x-menu" }); }
  drop(b, items) { const r = boxIn(b, this.desk.root), W = this.desk.W, right = r.x > W * .7; this.desk.menu(items.filter(Boolean), { x: right ? -(r.x + r.w) : r.x, y: r.y + r.h + 2 }, { from: r, hole: r, on: b, cls: "x-menu" }); }
  item(k) { return { label: KINDS[k].name, icon: KINDS[k].icon, do: () => this.effect(k) }; }
  kinds() { const n = this.one, { scope } = this.doc; return [...COLOR.map(k => this.item(k)), { sep: 1 }, this.item("vignette"), this.item("crop"), { sep: 1 }, { label: "Gradient Mask", icon: "color-gradient", off: !MASKED(n.kind), do: () => this.arm("mask") }, { label: "Histogram", icon: "office-chart-bar", off: scope, do: () => this.doc.edit("Add Histogram", () => { this.doc.scope = true; }) }]; }
  askEffect(b) { const items = this.kinds(), r = boxIn(b, this.desk.root); this.desk.menu(items, { x: r.x, y: Math.max(8, r.y - items.length * 30 - 24) }, { from: r, hole: r, cls: "x-menu" }); }
  // on top of what is chosen; on the photo itself, on top of all of it
  effect(kind) { const { doc } = this, l = [...doc.nodes], at = this.one.kind === "raw" ? l.length : l.indexOf(this.one) + 1, n = { id: doc.fresh(kind), kind, p: kind === "vignette" || kind === "saturation" ? Object.fromEntries(KINDS[kind].rows.map(r => [r.k, structuredClone(r.v)])) : fresh(kind) }; doc.edit(`Add ${KINDS[kind].name}`, () => { l.splice(at, 0, n); doc.order(l); }); this.select([n.id]); }
  remove(n) { const { doc } = this, l = doc.nodes, i = l.indexOf(n); if (i < 1) return; const next = l[i - 1].id; doc.edit(`Delete ${KINDS[n.kind].name}`, () => { doc.order(l.filter(m => m !== n)); if (this.sel === n.id) { this.sel = next; this.part = "node"; this.cam = null; } }); }
  dropMask(n) { this.doc.edit("Delete Mask", () => { delete this.doc.node(n.id).mask; }); }
  bypass(n) { this.doc.edit(n.off ? "Turn Back On" : "Bypass", () => { const m = this.doc.node(n.id); m.off = !m.off; }); }
  bypassMask(n) { this.doc.edit(n.mask.off ? "Turn Back On" : "Bypass", () => { const { mask } = this.doc.node(n.id); mask.off = !mask.off; }); }
  about(n, masked) {
    const { doc } = this, l = doc.nodes, i = l.indexOf(n), name = KINDS[n.kind].name, move = d => doc.edit("Move " + name, () => { const o = [...doc.nodes]; o.splice(i, 1); o.splice(i + d, 0, n); doc.order(o); });
    if (masked) return [{ label: "Reset Settings", icon: "edit-reset", do: () => doc.edit("Reset Mask", () => Object.assign(doc.node(n.id).mask, { feather: 0, invert: false })) }, { sep: 1 }, { label: n.mask.off ? "Turn Back On" : "Bypass", icon: n.mask.off ? "view-visible" : "view-hidden", do: () => this.bypassMask(n) }, { label: "Delete Mask", icon: "edit-delete", do: () => this.dropMask(n) }];
    const reset = { label: "Reset Settings", icon: "edit-reset", do: () => doc.edit(`Reset ${name}`, () => { doc.node(n.id).p = n.kind === "vignette" || n.kind === "saturation" ? Object.fromEntries(KINDS[n.kind].rows.map(r => [r.k, structuredClone(r.v)])) : fresh(n.kind); }) }; if (n.kind === "raw") return [reset];
    return [{ label: "Duplicate", icon: "edit-copy", do: () => { const m = { ...structuredClone(n), id: doc.fresh(n.kind) }; doc.edit("Duplicate", () => { const o = [...doc.nodes]; o.splice(i + 1, 0, m); doc.order(o); }); this.select([m.id]); } }, reset, { sep: 1 }, { label: "Move Up", icon: "arrow-up", off: i < 2, do: () => move(-1) }, { label: "Move Down", icon: "arrow-down", off: i === l.length - 1, do: () => move(1) }, { sep: 1 }, { label: n.off ? "Turn Back On" : "Bypass", icon: n.off ? "view-visible" : "view-hidden", do: () => this.bypass(n) }, { label: `Delete ${name}`, icon: "edit-delete", shortcut: "Del", do: () => this.remove(n) }];
  }
  async save() { if (!this.dev.on) return; const blob = await this.dev.save(this.doc.nodes); this.dirty(true); const a = h(`<a download="${FILE.replace("NEF", "png")}" href="${URL.createObjectURL(blob)}"></a>`); this.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 2e4); }
  key(e) {
    if (e.defaultPrevented || e.target.matches("input") || this.desk.menus?.length) return; const ctrl = e.ctrlKey || e.metaKey, k = e.key.toLowerCase(), f = ctrl ? { z: () => this.step(e.shiftKey), y: () => this.step(true) }[k] : e.altKey ? null : { e: () => this.askEffect(this.side.add), delete: this.one.kind !== "raw" && (() => this.part === "mask" ? this.dropMask(this.one) : this.remove(this.one)), escape: this.armed && (() => this.arm(null)) }[k]; if (f) { e.preventDefault(); e.stopPropagation(); f(); }
  }

  // ---- where the picture is: cam is its place and size once somebody has moved it, without one it fits
  get page() { const c = this.crop; return c && c !== this.cutting ? kept(c.p) : { x: 0, y: 0, w: W, h: H }; }
  fit(quiet) {
    const [w, hh] = this.room; if (!w || this.over_) return; const p = this.page, m = this.phone ? 0 : this.narrow ? 24 : 48, a = this.cutting?.p.straighten * Math.PI / 180 || 0, bw = p.w * Math.abs(Math.cos(a)) + p.h * Math.abs(Math.sin(a)), bh = p.h * Math.abs(Math.cos(a)) + p.w * Math.abs(Math.sin(a));
    if (!this.cam) { const pad = this.phone && this.cutting ? 24 : m, low = this.cutting ? 40 : 0, z = Math.min((w - pad) / bw, (hh - pad - low) / bh); /* (its corners are not under the buttons) */ this.at = { z, x: dp((w - p.w * z) / 2), y: dp((hh - low - p.h * z) / 2) }; } else { const c = this.cam, k = 40; c.x = clampTo(c.x, k - p.w * c.z, w - k); c.y = clampTo(c.y, k - p.h * c.z, hh - k); this.at = c; }
    const k = Math.min(devicePixelRatio, 2, Math.sqrt(3e6 / (w * hh))); this.k = k; const cw = Math.round(w * k), ch = Math.round(hh * k); if (this.canvas.width !== cw || this.canvas.height !== ch) { this.canvas.width = cw; this.canvas.height = ch; if (this.dev.on && this.seen && !document.hidden) this.paint(); else this.dirty(true); } if (!quiet) this.place(); this.dirty(true);
  }
  zoom(z, x, y) { const { at, view } = this; x ??= view.offsetWidth / 2; y ??= view.offsetHeight / 2; z = clampTo(z, .05, 16); this.cam = { z, x: x - (x - at.x) / at.z * z, y: y - (y - at.y) / at.z * z }; this.fit(); }
  zooms() { this.drop(this.much, [{ label: "Fit to View", icon: "zoom-fit-best", do: () => { this.cam = null; this.fit(); } }, { sep: 1 }, ...ZOOMS.map(z => ({ label: z * 100 + "%", on: !!this.cam && Math.abs(this.at.z - z) < 1e-3, radio: true, do: () => this.zoom(z) }))]); }
  // points of the photo on the screen, and back
  on(x, y) { const o = this.page, { at } = this; return [at.x + (x - o.x) * at.z, at.y + (y - o.y) * at.z]; }
  under(e) { const r = this.view.getBoundingClientRect(), s = r.width / this.view.offsetWidth || 1, o = this.page, { at } = this; return [((e.clientX - r.left) / s - at.x) / at.z + o.x, ((e.clientY - r.top) / s - at.y) / at.z + o.y]; }

  // ---- what lies over the picture
  place() {
    const { at } = this; if (!at) return; const p = this.page, [w, high] = this.room, box = { x: at.x, y: at.y, w: p.w * at.z, h: p.h * at.z }, cut = this.cutting, turn = cut?.p.straighten ?? 0; Object.assign(this.sheet.style, { width: p.w * at.z + "px", height: p.h * at.z + "px", transform: `translate(${at.x}px,${at.y}px) rotate(${turn}deg)` });
    this.much.firstChild.textContent = Math.round(at.z * 100) + "%"; const { line } = this, x = box.x + box.w * this.split, top = Math.max(0, box.y), low = Math.min(high, box.y + box.h); line.hidden = !this.compare; if (this.compare) { line.style.cssText = `transform:translate(${x}px,${top}px);height:${Math.max(0, low - top)}px`; const [was, is] = line.querySelectorAll("span"); const [a, b] = this.words ??= [was.offsetWidth, is.offsetWidth]; was.style.opacity = +(x - Math.max(0, box.x) > a + 24); is.style.opacity = +(Math.min(w, box.x + box.w) - x > b + 24); line.setAttribute("aria-valuenow", Math.round(this.split * 100)); }
    this.draw();
  }
  draw() {
    const { over, at } = this, n = this.one, z = at.z, path = l => "M" + l.map(q => q.map(v => v.toFixed(2)).join(" ")).join("L") + "Z", dot = (k, [x, y], look = "dot") => `<g class="grip ${look}" data-k="${k}" transform="translate(${x.toFixed(2)} ${y.toFixed(2)})"><circle class="hit" r="${this.phone ? 20 : 13}"/>${look === "stop" ? `<rect x="-6.5" y="-6.5" width="13" height="13" rx="3"/>` : `<circle r="5"/>`}</g>`; let s = "";
    if (this.armed) s = this.sketch ? `<path class="ray" d="M${this.sketch.flat().join(" ")}"/>` : ""; else if (this.cutting) {
      const b = kept(n.p), a = n.p.straighten, frame = [[0, 0], [W, 0], [W, H], [0, H]].map(c => this.on(...unturned(c, -a))), k = (u, v) => this.on(b.x + b.w * u, b.y + b.h * v), box = [k(0, 0), k(1, 0), k(1, 1), k(0, 1)]; s = `<path class="veil" fill-rule="evenodd" d="${path(frame)}${path(box)}"/><path class="edge" d="${path(frame)}"/><path class="keep" d="${path(box)}"/>`;
      for (const u of [.5, 0, 1]) for (const v of [.5, 0, 1]) { if (u === .5 && v === .5) continue; const [x, y] = k(u, v), l = Math.min(13, b.w * z / 4), m = Math.min(13, b.h * z / 4), d = u !== .5 && v !== .5 ? `M${u ? -l : l} 0H0V${v ? -m : m}` : u === .5 ? "M-9 0H9" : "M0-9V9", len = u === .5 ? [Math.max(20, b.w * z - 40), 24] : [24, Math.max(20, b.h * z - 40)], r = this.phone ? 22 : 14; s += `<g class="grip" data-k="${u},${v}" style="cursor:${u === .5 ? "ns" : v === .5 ? "ew" : u === v ? "nwse" : "nesw"}-resize" transform="translate(${x.toFixed(2)} ${y.toFixed(2)})">${u === .5 || v === .5 ? `<rect class="hit" x="${-len[0] / 2}" y="${-len[1] / 2}" width="${len[0]}" height="${len[1]}"/>` : `<circle class="hit" r="${r}"/>`}<path class="corner" d="${d}"/></g>`; }
    } else if (this.part === "mask" && n.mask) { const a = this.on(...n.mask.a), b = this.on(...n.mask.b); s = `<path class="ray" d="M${a.join(" ")}L${b.join(" ")}"/><path class="ray hit" d="M${a.join(" ")}L${b.join(" ")}" data-k="both"/>` + dot("b", b, "stop none") + dot("a", a, "stop"); } else if (n.kind === "vignette" && !n.off) {
      const { p } = n, o = this.page, c = this.on(o.x + o.w * p.center[0], o.y + o.h * p.center[1]), rx = o.w * z, ry = o.h * z, ring = (v, c2) => v > 0 ? `<ellipse class="${c2}" cx="${c[0]}" cy="${c[1]}" rx="${rx * v}" ry="${ry * v}"/>` : ""; s = ring(p.radius, "edge in") + ring(p.radius + p.falloff, "keep") + dot("falloff", [c[0] + rx * (p.radius + p.falloff), c[1]], "dot full") + dot("radius", [c[0] + rx * p.radius, c[1]]) + dot("center", c, "dot full");
    }
    if (s !== this.drawn) over.innerHTML = this.drawn = s;
  }
  // the pointer on the picture
  hands() {
    const { stage, line, doc } = this, points = new Map(); act(line, "Before and after", null, "slider"); line.setAttribute("aria-valuemin", 0); line.setAttribute("aria-valuemax", 100); const to = v => { this.split = clampTo(v, 0, 1); this.place(); this.dirty(); };
    line.addEventListener("pointerdown", e => { if (e.button || this.armed) return; e.preventDefault(); e.stopPropagation(); const r = this.view.getBoundingClientRect(), s = r.width / this.view.offsetWidth, x = ev => (ev.clientX - r.left) / s, d = x(e) - this.at.x - this.page.w * this.at.z * this.split, was = this.split; line.classList.add("held"); follow(ev => points.size < 2 && to((x(ev) - d - this.at.x) / (this.page.w * this.at.z)), ev => { line.classList.remove("held"); if (!ev) to(was); }); }); line.addEventListener("dblclick", () => to(.5)); line.addEventListener("keydown", e => { const d = { ArrowLeft: -.02, ArrowRight: .02, Home: -1, End: 1 }[e.key]; if (!d) return; e.preventDefault(); e.stopPropagation(); to(this.split + d); });
    stage.addEventListener("wheel", e => { if (!e.ctrlKey) return; e.preventDefault(); const [x, y] = this.spot(e); this.zoom(this.at.z * Math.exp(-clampTo(e.deltaY, -60, 60) * .006), x, y); }, { passive: false });
    // two fingers: closer and along
    stage.addEventListener("touchmove", e => { if (e.touches.length > 1 || this.cam || this.going) e.preventDefault(); }, { passive: false });
    stage.addEventListener("pointerdown", e => { if (e.pointerType !== "touch") return; points.set(e.pointerId, e); const end = ev => { points.delete(ev.pointerId); if (points.has(e.pointerId)) return; removeEventListener("pointerup", end); removeEventListener("pointercancel", end); }; addEventListener("pointerup", end); addEventListener("pointercancel", end); if (points.size === 2 && (!this.going || this.along)) { e.stopPropagation(); e.preventDefault(); this.pinch([...points.values()]); } }, true);
    stage.addEventListener("pointerdown", e => {
      if (e.button > 1 || this.going) return; if (e.pointerType !== "touch") e.preventDefault(); this.focus(); const g = e.target.closest("[data-k]");
      if (e.button === 0 && this.armed) return this.armed === "gray" ? this.pick(e) : this.ray(e); if (e.button === 0 && g) return this.grab(g.dataset.k, e); if (e.button === 0 && !this.cam) return;
      const from = this.spot(e), c = { ...this.at }; this.going = this.along = true; stage.classList.add("panning"); follow(ev => { if (points.size > 1) return; const [x, y] = this.spot(ev); this.cam = { z: c.z, x: c.x + x - from[0], y: c.y + y - from[1] }; this.fit(); }, () => { this.going = this.along = false; stage.classList.remove("panning"); });
    });
  }
  spot(e) { const r = this.view.getBoundingClientRect(), s = r.width / this.view.offsetWidth || 1; return [(e.clientX - r.left) / s, (e.clientY - r.top) / s]; }
  pinch([a, b]) { const at = [this.spot(a), this.spot(b)], ids = [a.pointerId, b.pointerId], now = at.map(p => [...p]), c = { ...this.at }, mid = l => [(l[0][0] + l[1][0]) / 2, (l[0][1] + l[1][1]) / 2], far = l => Math.hypot(l[0][0] - l[1][0], l[0][1] - l[1][1]), m = mid(at), d = far(at); this.going = true; const move = e => { const i = ids.indexOf(e.pointerId); if (i < 0) return; now[i] = this.spot(e); const n = mid(now), z = clampTo(c.z * far(now) / d, .05, 16); this.cam = { z, x: n[0] - (m[0] - c.x) / c.z * z, y: n[1] - (m[1] - c.y) / c.z * z }; this.fit(); }, end = e => { if (!ids.includes(e.pointerId)) return; removeEventListener("pointermove", move); removeEventListener("pointerup", end); removeEventListener("pointercancel", end); this.going = false; }; addEventListener("pointermove", move); addEventListener("pointerup", end); addEventListener("pointercancel", end); }
  // the photo as it is under a point of the picture, turned back if a crop turns it
  source([x, y]) { const c = this.crop; return c?.p.straighten ? unturned([x, y], c.p.straighten) : [x, y]; }
  pick(e) { const [x, y] = this.source(this.under(e)); if (x < 0 || y < 0 || x > W || y > H) return; const l = this.dev.pick(x, y); this.arm(null, true); if (l) this.doc.edit("Pick White Balance", () => Object.assign(this.doc.nodes[0].p, { balance: "Custom", ...l }), "value"); this.side.refresh(); this.tell(); }
  ray(e) {
    const { doc } = this, id = this.one.id, a = this.under(e); this.going = true; follow(ev => { this.sketch = ["", this.on(...a), "L", this.on(...this.under(ev))]; this.last = this.under(ev); this.draw(); }, ev => { this.going = false; const b = this.last; this.sketch = this.last = null; if (!ev || !b || Math.hypot(b[0] - a[0], b[1] - a[1]) < 4) return this.draw(); this.arm(null, true); doc.edit("Add Gradient Mask", () => { doc.node(id).mask = { a: a.map(Math.round), b: b.map(Math.round), feather: 0, invert: false }; }); this.select([id], "mask"); });
  }
  grab(k, e) {
    const { doc } = this, id = this.one.id, n = () => doc.node(id), start = this.under(e), cut = this.cutting, from = structuredClone(this.part === "mask" ? n().mask : cut ? kept(n().p) : n().p), { crop } = this, [u, v] = k.split(",").map(Number), o = this.page; this.going = true; doc.begin(cut ? "Crop" : this.part === "mask" ? "Move Gradient" : { center: "Move Vignette Center", radius: "Change Vignette Radius", falloff: "Change Vignette Falloff" }[k]);
    const corner = cut && [from.x + from.w * u, from.y + from.h * v], go = ev => {
      const p = this.under(ev), dx = p[0] - start[0], dy = p[1] - start[1];
      if (cut) { const a = n().p.straighten, b = grip(from, u, v, corner[0] + dx, corner[1] + dy, ratio(n().p.aspect), a, { ctrl: ev.ctrlKey, shift: ev.shiftKey }), up = a ? Math.ceil : Math.round, down = a ? Math.floor : Math.round, x = up(b.x - 1e-6), y = up(b.y - 1e-6); Object.assign(n().p, { at: [x, y], size: [Math.max(1, down(b.x + b.w + 1e-6) - x), Math.max(1, down(b.y + b.h + 1e-6) - y)] }); const q = kept(n().p); this.tip.hidden = false; this.tip.textContent = `${Math.round(q.w)} px × ${Math.round(q.h)} px`; const [sx, sy] = this.spot(ev), w = this.view.offsetWidth; this.tip.style.transform = `translate(${Math.round(clampTo(sx + 14, 4, w - this.tip.offsetWidth - 4))}px,${Math.round(clampTo(sy + 14, 4, this.view.offsetHeight - 32))}px)`; } else if (this.part === "mask") { const m = n().mask; for (const q of k === "both" ? ["a", "b"] : [k]) { let to = [from[q][0] + dx, from[q][1] + dy]; if (ev.shiftKey && k !== "both") { const w = from[q === "a" ? "b" : "a"], r = Math.hypot(to[0] - w[0], to[1] - w[1]), t = Math.round(Math.atan2(to[1] - w[1], to[0] - w[0]) / (Math.PI / 12)) * Math.PI / 12; to = [w[0] + r * Math.cos(t), w[1] + r * Math.sin(t)]; } m[q] = to.map(x => Math.round(x)); } }
      else { const q = n().p, at = (p[0] - o.x) / o.w, down = (p[1] - o.y) / o.h, far = Math.hypot(at - q.center[0], down - q.center[1]); if (k === "center") q.center = [from.center[0] + dx / o.w, from.center[1] + dy / o.h].map(x => nice(clampTo(x, 0, 1))); else q[k] = nice(clampTo(k === "radius" ? far : far - q.radius, 0, 1)); }
      doc.tell("value");
    }; follow(go, ev => { this.going = false; this.tip.hidden = true; ev ? doc.done() : doc.drop(); });
  }

  // ---- the picture
  dirty(all) { this.stale = true; if (all) this.levels_ = true; if (!this.over_) this.raf ||= requestAnimationFrame(() => this.frame()); }
  frame() { this.raf = 0; if (!this.seen || document.hidden || this.win.min || !this.box.isConnected || this.body.hidden) return; if (!this.dev.on) return; if (this.stale) this.paint(); if (this.dev.poll()) this.raf = requestAnimationFrame(() => this.frame()); }
  paint() {
    this.stale = false; const { dev, k, at, doc } = this, cut = this.cutting, need = W * at.z * k, size = [400, 600, 800, 1200].find(v => v >= need * .98) ?? 1600, p = this.page, px = b => [b.x * k, b.y * k, b.w * k, b.h * k]; dev.run(doc.nodes, size, cut?.id); const n = this.one, m = this.part === "mask" && this.red && n.mask, on = m && { ...n.mask, a: n.mask.a.map((v, i) => v - (i ? p.y : p.x)), b: n.mask.b.map((v, i) => v - (i ? p.y : p.x)) };
    dev.show({ box: px({ x: at.x, y: at.y, w: p.w * at.z, h: p.h * at.z }), split: this.compare ? (at.x + p.w * at.z * this.split) * k : -1, turn: cut?.p.straighten, mask: on, red: this.tone() }); dev.tidy();
    if (dev.drawn || this.levels_) { this.levels_ = false; if (this.side.watching) dev.probe("scope", dev.out); if (this.plot?.el.isConnected) { const c = doc.nodes.findLast(n => n.kind === "curves" && this.side.list.contains(this.plot.el)), t = dev.into[(this.one.kind === "curves" ? this.one : c)?.id]; if (t) dev.probe("curves", t); } }
  }
  tone() { if (this.red_) return this.red_; const c = document.createElement("i"); c.style.color = "var(--u-text-negative)"; this.body.append(c); const v = getComputedStyle(c).color.match(/[\d.]+/g).slice(0, 3).map(x => x / 255); c.remove(); return this.red_ = v; }
}
