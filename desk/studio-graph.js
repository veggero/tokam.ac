// The Nodes view of Plasma Studio: cards, wires, and everything that floats over them. Sizes in the graph's own pixels, as in the program.
import { h, icon, act, esc, boxIn, dp } from "./kit.js";
import { run, clamp, mix } from "./motion.js";
import { calm } from "./state.js";
import { follow } from "./hand.js";
import { KINDS, FLOWS } from "./studio-doc.js";
const CARD = 180, HEAD = 30, PIC = 102, ROW = 24, GRID = 20, NS = "http://www.w3.org/2000/svg", grid = v => Math.round(v / GRID) * GRID;
const svg = (name, at = {}) => { const e = document.createElementNS(NS, name); for (const k in at) e.setAttribute(k, at[k]); return e; };
const curve = (a, b, z) => { const d = Math.max(40 * z, Math.abs(b.x - a.x) / 2); return `M${a.x} ${a.y}C${a.x + d} ${a.y} ${b.x - d} ${b.y} ${b.x} ${b.y}`; };

export class Graph {
  constructor(app) {
    this.app = app; this.doc = app.doc; this.cam = { x: 0, y: 0, z: 1 }; this.cards = new Map(); this.wires = new Map(); this.chips = new Map();
    const el = this.el = h(`<div class="s-graph"><div class="s-under" aria-hidden="true"></div><svg class="s-wires" aria-hidden="true"></svg><div class="s-cards" role="listbox" aria-multiselectable="true" aria-label="Nodes" tabindex="0"></div><svg class="s-wires top" aria-hidden="true"></svg></div>`); [this.back, this.svg, this.list, this.over] = el.children;
    const find = this.find = h(`<div class="s-float s-find">${icon("search", 16)}<input type="text" aria-label="Find node" placeholder="Find node" spellcheck="false"><kbd class="s-key" aria-hidden="true">/</kbd></div>`), input = find.querySelector("input");
    const top = h(`<div class="s-float s-top"></div>`), tip = (e, says) => { e.dataset.says = says; return e; }; this.seePics = act(h(`<span class="x-tool text checked" aria-pressed="true">${icon("view-preview", 22)}<span class="x-w">Previews</span></span>`), "", () => { app.pics = !app.pics; this.seePics.classList.toggle("checked", app.pics); this.seePics.setAttribute("aria-pressed", app.pics); this.draw(); this.fit(true); });
    top.append(this.seePics, act(h(`<span class="x-tool text">${icon("distribute-graph-directed", 22)}<span class="x-w">Clean up</span></span>`), "", () => this.tidy()), tip(act(h(`<span class="x-tool">${icon("zoom-fit-best", 22)}</span>`), "Fit in view", () => this.fit(true)), "Fit in view"));
    const legend = h(`<div class="s-float s-legend" aria-hidden="true"></div>`); for (const [n, c] of FLOWS) { const e = h(`<span><i style="background:${c}"></i>${n}</span>`); e.addEventListener("pointerenter", () => { el.dataset.flow = n; e.classList.add("on"); }); e.addEventListener("pointerleave", () => { delete el.dataset.flow; e.classList.remove("on"); }); legend.append(e); }
    this.map = h(`<div class="s-float s-map" aria-hidden="true"><svg></svg></div>`); el.append(find, top, legend, this.map);
    input.addEventListener("input", () => { this.sought = 0; this.seek(input.value); }); input.addEventListener("keydown", e => { if (e.key === "Enter") { e.preventDefault(); const f = this.found; if (f?.length) { const n = f[this.sought++ % f.length]; app.select([n.id]); this.show(n); } } if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); input.value = ""; this.seek(""); this.list.focus({ preventScroll: true }); } });
    el.addEventListener("pointerdown", e => this.press(e)); el.addEventListener("dblclick", e => this.twice(e)); el.addEventListener("keydown", e => this.key(e)); const ctx = (e, at) => this.menu(e, at); el.addEventListener("contextmenu", ctx); app.desk.hold?.(el, ctx);
    // (the wheel is the page's; only with Ctrl it makes this larger or smaller, as everywhere)
    el.addEventListener("wheel", e => { if (!e.ctrlKey) return; e.preventDefault(); const p = this.at(e); this.zoom(this.cam.z * Math.exp(-clamp(e.deltaY, -60, 60) * .006), p.x, p.y); }, { passive: false });
    this.list.addEventListener("focusin", e => { const c = e.target.closest(".s-card"); if (c && c.matches(":focus-visible") && !app.sel.has(c.dataset.id)) app.select([c.dataset.id]); });
    new ResizeObserver(() => { const w = el.clientWidth, hh = el.clientHeight; if (!w || (w === this.W && hh === this.H)) return; const first = !this.W; this.W = w; this.H = hh; if (first || !this.moved) this.fit(); else this.put(); }).observe(el);
  }
  // ---- where things are
  scale() { return this.el.getBoundingClientRect().width / this.el.offsetWidth || 1; }
  at(e) { const r = this.el.getBoundingClientRect(), k = this.scale(); return { x: (e.clientX - r.left) / k, y: (e.clientY - r.top) / k }; }
  world(p) { return { x: p.x / this.cam.z + this.cam.x, y: p.y / this.cam.z + this.cam.y }; } view(p) { return { x: (p.x - this.cam.x) * this.cam.z, y: (p.y - this.cam.y) * this.cam.z }; }
  pic(n) { return this.app.pics && !n.folded && (n.kind === "video" || n.kind === "canvas"); }
  rows(n) { const k = KINDS[n.kind], into = this.doc.into(n), spare = k.many && (!into.length || this.spare === n.id); return { into: k.many ? into.map(l => ({ says: this.doc.name(this.doc.source(l.node)), link: l.link })).concat(spare ? [{ says: "Element" }] : []) : k.in ? [{ says: "Target", link: into[0]?.link }] : [], out: k.out ?? "Output" }; }
  size(n) { if (n.folded) return { w: CARD, h: HEAD }; const r = this.rows(n); return { w: CARD, h: HEAD + (this.pic(n) ? PIC : 0) + (r.into.length + 1) * ROW + 7 }; }
  // the middle of a socket: "out", or the number of an input
  socket(n, i) { const c = this.now?.get(n.id) ?? n; if (n.folded) return { x: c.x + (i === "out" ? CARD - 1 : 1), y: c.y + HEAD / 2 }; const k = i === "out" ? this.rows(n).into.length : i; return { x: c.x + (i === "out" ? CARD - 1 : 1), y: c.y + HEAD + (this.pic(n) ? PIC : 0) + 15 + k * ROW }; }
  input(link) { const n = this.doc.node(link.to), i = this.doc.into(n).findIndex(l => l.link === link); return this.socket(n, KINDS[n.kind].many ? i : 0); }
  box(list = this.doc.nodes) { if (!list.length) return { x: 0, y: 0, w: CARD, h: 100 }; const b = list.map(n => ({ ...n, ...this.size(n) })), x = Math.min(...b.map(n => n.x)), y = Math.min(...b.map(n => n.y)); return { x, y, w: Math.max(...b.map(n => n.x + n.w)) - x, h: Math.max(...b.map(n => n.y + n.h)) - y }; }

  // ---- the view
  glide(to, then) { this.stop?.(); const a = { ...this.cam }; if (!then || calm()) { Object.assign(this.cam, to); this.put(); return; } let t = 0; this.stop = run(dt => { t = Math.min(1, t + dt / 400); const k = t < .5 ? 4 * t ** 3 : 1 - (2 - 2 * t) ** 3 / 2; for (const n of ["x", "y", "z"]) this.cam[n] = mix(a[n], to[n], k); this.put(); return t < 1; }); }
  // everything in view, between what floats along the top and the bottom
  fit(slow) { if (!this.W) return; this.moved = false; if (this.app.phone) return this.strip(slow); const small = this.app.narrow, b = this.box(), top = small ? 0 : 54, low = small ? 0 : 20, m = small ? 24 : 56, H = this.H - top - low, z = clamp(Math.min((this.W - m) / b.w, (H - (small ? 24 : 40)) / b.h), .2, small ? .9 : this.W > 1100 ? 1.3 : 1); this.glide({ z, x: b.x + b.w / 2 - this.W / z / 2, y: b.y + b.h / 2 - (top + H / 2) / z }, slow); }
  // on a phone they are as high as there is room, and a finger moves along them
  strip(slow) { const b = this.box(), z = clamp((this.H - 20) / b.h, .38, .85), n = this.app.one ?? b, w = this.W / z, x = clamp(n.x + CARD / 2 - w / 2, b.x - 12 / z, Math.max(b.x - 12 / z, b.x + b.w + 12 / z - w)); this.glide({ z, x, y: b.y + b.h / 2 - this.H / z / 2 }, slow); }
  zoom(z, x = this.W / 2, y = this.H / 2) { this.stop?.(); this.moved = true; const p = this.world({ x, y }); z = clamp(z, .2, 2); Object.assign(this.cam, { z, x: p.x - x / z, y: p.y - y / z }); this.put(); }
  show(n) { const { w, h: hh } = this.size(n), z = this.cam.z, p = this.view(n), m = 20; if (p.x > m && p.y > 60 && p.x + w * z < this.W - m && p.y + hh * z < this.H - m) return; this.moved = true; this.glide({ z, x: n.x + w / 2 - this.W / z / 2, y: n.y + hh / 2 - this.H / z / 2 }, true); }

  // ---- drawing: cards that are there stay, so that they keep the keyboard and their picture
  draw() {
    const { doc, app } = this, seen = doc.seen, old = new Set(this.cards.keys()), names = [];
    for (const n of doc.nodes) {
      const k = KINDS[n.kind]; let c = this.cards.get(n.id); old.delete(n.id);
      if (!c) { c = h(`<div class="s-card" role="option" tabindex="-1" data-id="${n.id}"><div class="hd"><span class="s-badge" style="background:${k.col}">${icon(k.icon, 12)}</span><b></b><span class="why"></span><span class="fold lit">${icon("arrow-down", 12)}</span></div><div class="pic"></div><div class="rows"></div></div>`); act(c.querySelector(".fold"), "Collapse", () => { doc.edit(n.folded ? "Expand" : "Collapse", () => { const m = doc.node(n.id); m.folded = !m.folded; }); }).tabIndex = -1; this.cards.set(n.id, c); this.list.append(c); }
      const pic = this.pic(n), r = this.rows(n), key = JSON.stringify([n.off, n.folded, pic, r.into.map(i => [i.says, i.link?.id]), doc.from(n).length, seen.has(n)]); if (c.key === key) continue; c.key = key;
      const why = n.off ? "view-hidden" : seen.has(n) ? "" : "remove-link"; c.classList.toggle("folded", !!n.folded); c.classList.toggle("off", !!n.off); c.classList.toggle("bare", !pic); c.setAttribute("aria-label", `${doc.name(n)}${n.off ? ", bypassed" : ""}`); c.querySelector(".why").innerHTML = why ? icon(why, 14) : ""; names.push([c.querySelector("b"), doc.name(n)]); const f = c.querySelector(".fold"); f.setAttribute("aria-label", n.folded ? "Expand" : "Collapse");
      const rows = c.querySelector(".rows"), dot = (dir, i, link, y) => `<i class="s-dot ${dir}${link ? "" : " spare"}" data-dot="${i}" style="top:${y}px" data-says="${dir === "in" ? "Visual input" : "Visual output"}"></i>`; c.querySelector(".dots")?.remove();
      const y0 = HEAD + (pic ? PIC : 0) + 15, y = i => n.folded ? HEAD / 2 : y0 + i * ROW; rows.replaceChildren(...r.into.map(i => h(`<span class="in">${esc(i.says)}</span>`)), h(`<span class="out">${k.out ?? "Output"}</span>`)); c.append(h(`<div class="dots">${r.into.map((i, j) => dot("in", j, i.link, y(j))).join("")}${dot("out", "out", true, y(r.into.length))}</div>`));
    }
    for (const id of old) { this.cards.get(id).remove(); this.cards.delete(id); }
    for (const [b, t] of names) { b.textContent = t; b.classList.remove("less"); } for (const [b, t] of names.filter(([b]) => b.clientWidth && b.scrollWidth > b.clientWidth)) this.title(b, t);
    app.dress(); this.mark(); this.put();
  }
  // a name that is too long is first a bit smaller, then it loses its middle
  title(b, t) { const over = () => b.scrollWidth > b.clientWidth; b.classList.add("less"); for (let k = t.length - 1; k > 6 && over(); k--) b.textContent = t.slice(0, Math.ceil(k / 2)).trimEnd() + "…" + t.slice(-Math.floor(k / 2)).trimStart(); }
  mark() { const { sel, link } = this.app; for (const [id, c] of this.cards) { const o = sel.has(id); c.classList.toggle("sel", o); c.setAttribute("aria-selected", o); c.tabIndex = o && id === [...sel].at(-1) ? 0 : -1; } this.list.tabIndex = sel.size ? -1 : 0; for (const [id, g] of this.wires) g.classList.toggle("sel", link === id); for (const [id, c] of this.chips) c.classList.toggle("sel", this.app.part === "transform" && this.app.wire?.id === id); }
  put() {
    const { x, y, z } = this.cam, k = devicePixelRatio, to = v => Math.round(v * k) / k, step = GRID * z * (GRID * z < 12 ? 2 : 1); this.el.style.setProperty("--z", z); this.back.style.backgroundSize = `${step}px ${step}px`; this.back.style.backgroundPosition = `${-x * z % step - step / 2}px ${-y * z % step - step / 2}px`; this.app.scaled?.(z);
    for (const [id, c] of this.cards) { const n = this.doc.node(id); if (!n) continue; const p = this.view(this.now?.get(id) ?? n); c.style.transform = `translate(${to(p.x)}px,${to(p.y)}px) scale(${z})`; c.style.width = to(CARD * z) / z + "px"; }
    this.wire(); this.little();
  }
  wire() {
    const { doc } = this, z = this.cam.z, old = new Set(this.wires.keys()), noChip = new Set(this.chips.keys());
    for (const l of doc.links) {
      let g = this.wires.get(l.id); old.delete(l.id); if (!g) { g = svg("g"); g.dataset.l = l.id; g.append(svg("path", { class: "hit" }), svg("path", { class: "line" })); this.wires.set(l.id, g); this.svg.append(g); g.classList.toggle("sel", this.app.link === l.id); }
      const a = this.view(this.socket(doc.node(l.from), "out")), b = this.view(this.input(l)), d = curve(a, b, z); g.style.display = this.held === l ? "none" : ""; if (g.d !== d) { g.d = d; for (const p of g.children) p.setAttribute("d", d); }
      if (l.place && this.held !== l) { noChip.delete(l.id); let c = this.chips.get(l.id); if (!c) { c = act(h(`<span class="s-chip" data-l="${l.id}">${icon("transform-move", 12)}Placed</span>`), "Transform", () => this.app.selectWire(doc.links.find(k => k.id === l.id))); c.setAttribute("aria-label", `Transform, ${doc.name(doc.source(doc.node(l.from)))}`); c.dataset.says = "Transform"; this.chips.set(l.id, c); this.el.insertBefore(c, this.over); } const p = g.lastChild.getPointAtLength(Math.min(g.lastChild.getTotalLength() / 2, 56 * z)); c.style.transform = `translate(${dp(p.x)}px,${dp(p.y)}px) scale(${z}) translate(-50%,-50%)`; c.classList.toggle("off", !!l.place.off); }
    }
    for (const id of old) { this.wires.get(id).remove(); this.wires.delete(id); } for (const id of noChip) { this.chips.get(id).remove(); this.chips.delete(id); }
  }
  little() { const el = this.map.firstChild; if (!this.W || !this.map.offsetWidth) return; const b = this.box(), v = { ...this.cam, w: this.W / this.cam.z, h: this.H / this.cam.z }, x = Math.min(b.x, v.x), y = Math.min(b.y, v.y), W = Math.max(b.x + b.w, v.x + v.w) - x, H = Math.max(b.y + b.h, v.y + v.h) - y, k = Math.min(188 / W, 106 / H), ox = 6 + (188 - W * k) / 2, oy = 6 + (106 - H * k) / 2; this.mini = { x, y, k, ox, oy };
    const r = (a, c, more) => `<rect x="${(ox + (a.x - x) * k).toFixed(1)}" y="${(oy + (a.y - y) * k).toFixed(1)}" width="${(a.w * k).toFixed(1)}" height="${(a.h * k).toFixed(1)}" ${more}/>`; el.innerHTML = this.doc.nodes.map(n => r({ ...(this.now?.get(n.id) ?? n), ...this.size(n) }, 0, `rx="2" fill="${KINDS[n.kind].col}" fill-opacity=".55"`)).join("") + r(v, 0, `rx="3" class="here"`); }

  // ---- the pointer
  press(e) {
    if (e.target.closest(".s-float")) { if (e.target.closest(".s-map") && !e.button) this.travel(e); return; } const { app } = this, dot = e.target.closest(".s-dot"), card = e.target.closest(".s-card"), wire = e.target.closest("g"), touch = e.pointerType === "touch";
    if (e.button === 1) { e.preventDefault(); return this.pan(e); } if (e.button) return; this.stop?.();
    if (dot && !this.doc.node(card.dataset.id).folded) { e.preventDefault(); card.focus({ preventScroll: true }); return this.pull(e, this.doc.node(card.dataset.id), dot.dataset.dot); }
    if (card) { if (e.target.closest(".fold")) return; return this.carry(e, card); } if (e.target.closest(".s-chip")) return;
    if (wire) { e.preventDefault(); app.selectLink(+wire.dataset.l); this.list.focus({ preventScroll: true }); return; }
    if (touch) return this.swipe(e, () => app.select([])); e.preventDefault(); this.list.focus({ preventScroll: true }); this.band(e);
  }
  // a finger moves only a card that is chosen; from the others it scrolls the page
  carry(e, card) {
    const { app, doc } = this, id = card.dataset.id, add = e.ctrlKey || e.metaKey || e.shiftKey, touch = e.pointerType === "touch", had = app.sel.has(id), s = this.world(this.at(e)); if (!touch) { e.preventDefault(); card.focus({ preventScroll: true }); if (add) app.select(had ? [...app.sel].filter(k => k !== id) : [...app.sel, id]); else if (!had || app.part) app.select(had ? [...app.sel] : [id]); }
    this.list.append(...[...this.cards.values()].filter(c => c === card && c !== this.list.lastElementChild)); if (!touch) card.focus({ preventScroll: true });
    if (touch && !had) return this.swipe(e, () => app.select([id]));
    let going, from, p = s; follow(ev => { p = this.world(this.at(ev)); const dx = p.x - s.x, dy = p.y - s.y; if (!going) { if (Math.hypot(dx, dy) * this.cam.z < 4) return; if (!app.sel.has(id)) app.select([id]); going = true; from = [...app.sel].map(k => doc.node(k)); this.now = new Map(); for (const n of from) this.cards.get(n.id).classList.add("held"); this.el.classList.add("moving"); }
      // it stays where it can be found again
      const a = this.world({ x: 8, y: 8 }), b = this.world({ x: this.W - 8, y: this.H - 8 }), h1 = doc.node(id), x = clamp(h1.x + dx, a.x - CARD + 40, b.x - 40) - h1.x, y = clamp(h1.y + dy, a.y, b.y - HEAD) - h1.y; for (const n of from) this.now.set(n.id, { x: n.x + x, y: n.y + y }); this.put(); },
    ev => { if (!going) { if (ev && !add && app.sel.size > 1) app.select([id]); return; } this.el.classList.remove("moving"); for (const n of from) this.cards.get(n.id)?.classList.remove("held"); const to = new Map(from.map(n => [n.id, ev ? { x: grid(this.now.get(n.id).x), y: grid(this.now.get(n.id).y) } : { x: n.x, y: n.y }])); this.moved = true; this.settle(to, from.length > 1 ? "Move Nodes" : "Move Node"); });
  }
  // cards go to where they belong; the document has them there at once
  settle(to, name, ms = 120) { const { doc } = this, start = new Map([...to].map(([id]) => [id, { ...(this.now?.get(id) ?? doc.node(id)) }])); doc.edit(name, () => { for (const [id, p] of to) Object.assign(doc.node(id), p); }, "place"); let t = 0; this.stopMove?.(); if (calm()) { this.now = null; return this.put(); } this.now = start; const a = new Map([...start].map(([id, p]) => [id, { ...p }])); this.stopMove = run(dt => { t = Math.min(1, t + dt / ms); const k = 1 - (1 - t) ** 3; for (const [id, p] of to) this.now?.set(id, { x: mix(a.get(id).x, p.x, k), y: mix(a.get(id).y, p.y, k) }); if (t >= 1) this.now = null; this.put(); return t < 1; }); }
  band(e) { const { app } = this, s = this.at(e), was = e.ctrlKey || e.shiftKey ? [...app.sel] : []; let b; follow(ev => { const p = this.at(ev), x = clamp(Math.min(s.x, p.x), 0, this.W), y = clamp(Math.min(s.y, p.y), 0, this.H), w = clamp(Math.max(s.x, p.x), 0, this.W) - x, hh = clamp(Math.max(s.y, p.y), 0, this.H) - y; if (!b) { if (w + hh < 5) return; this.el.insertBefore(b = h(`<i class="x-band"></i>`), this.find); } Object.assign(b.style, { left: x + "px", top: y + "px", width: w + "px", height: hh + "px" }); app.select([...new Set([...was, ...this.doc.nodes.filter(n => { const q = this.view(n), z = this.cam.z, k = this.size(n); return q.x < x + w && q.x + k.w * z > x && q.y < y + hh && q.y + k.h * z > y; }).map(n => n.id)])], { quiet: true }); }, () => { if (b) { b.remove(); app.select([...app.sel]); } else if (!was.length) app.select([]); }); }
  // a finger: a tap chooses, across it moves the view, and up and down the browser scrolls the page
  swipe(e, tap) { const s = this.at(e), x = this.cam.x; let far; follow(ev => { const d = this.at(ev).x - s.x; if (!far && Math.abs(d) < 8) return; far = this.moved = true; const b = this.box(), w = this.W / this.cam.z, m = 60; this.cam.x = clamp(x - d / this.cam.z, Math.min(b.x - m, x), Math.max(b.x + b.w + m - w, b.x - m, Math.min(x, b.x + b.w - w))); this.put(); }, ev => { if (ev && !far) tap(); }); }
  pan(e) { const s = this.at(e), c = { ...this.cam }; this.moved = true; this.el.classList.add("panning"); follow(ev => { const p = this.at(ev); this.cam.x = c.x - (p.x - s.x) / c.z; this.cam.y = c.y - (p.y - s.y) / c.z; this.put(); }, ev => { this.el.classList.remove("panning"); if (!ev) { this.cam = c; this.put(); } }); }
  // the small map: where it is pressed, that is in the middle
  travel(e) { e.preventDefault(); const { x, y, k, ox, oy } = this.mini, r = this.map.getBoundingClientRect(), s = this.scale(), go = ev => { const z = this.cam.z, px = clamp((ev.clientX - r.left) / s, 6, 194), py = clamp((ev.clientY - r.top) / s, 6, 112); this.moved = true; this.cam.x = (px - ox) / k + x - this.W / z / 2; this.cam.y = (py - oy) / k + y - this.H / z / 2; this.wait ||= requestAnimationFrame(() => { this.wait = 0; this.put(); }); }; const keep = this.little; this.little = () => { keep.call(this); }; go(e); follow(go, () => {}); }

  // ---- pulling a wire: out of an output, off an input that has one, or backwards from one that has none
  pull(e, n, i) {
    const { doc, app } = this, touch = e.pointerType === "touch", many = KINDS[n.kind].many, link = i === "out" ? null : doc.into(n)[+i]?.link, back = i !== "out" && !link, a = back ? n : link ? doc.node(link.from) : n, s = [e.clientX, e.clientY]; let line, aim, going, p, raf = 0;
    const fits = m => back ? doc.can(m, a) : doc.can(a, m) || (link && m === n), begin = () => { going = true; this.held = link; this.el.classList.add("pulling"); for (const [id, c] of this.cards) c.classList.toggle("no", id !== a.id && !fits(doc.node(id))); this.cards.get(a.id).classList.add("from"); if (!back) { this.spare = doc.page?.id; this.draw(); } this.el.classList.add(back ? "wants-out" : "wants-in"); this.over.append(line = svg("path", { class: "line" })); };
    const seek = () => { raf = 0; const z = this.cam.z, w = this.world(p), near = touch ? 44 : 26; let best = null, d0 = near / z; const under = [...this.cards].reverse().find(([id]) => { const m = doc.node(id), k = this.size(m); return w.x >= m.x && w.x <= m.x + k.w && w.y >= m.y && w.y <= m.y + k.h; })?.[0];
      for (const m of doc.nodes) { if (m === a || !fits(m)) continue; const at = back ? ["out"] : this.rows(m).into.map((_, j) => j); for (const j of at) { /* (on the canvas itself it goes on top of the others) */ const q = this.socket(m, j), far = Math.hypot(q.x - w.x, q.y - w.y), d = far - (under === m.id ? 1e3 : 0) - (under === m.id && far > near / z && j === this.rows(m).into.length - 1 ? 1e3 : 0); if (d < d0) { d0 = d; best = { m, j, q }; } } }
      if (best?.m !== aim?.m || best?.j !== aim?.j) { this.el.querySelectorAll(".s-dot.aim").forEach(d => d.classList.remove("aim")); if (best) this.cards.get(best.m.id).querySelector(`[data-dot="${best.j}"]`)?.classList.add("aim"); } aim = best; const own = this.view(back ? this.socket(a, +i) : this.socket(a, "out")), end = best ? this.view(best.q) : p; line.setAttribute("d", back ? curve(end, own, z) : curve(own, end, z)); };
    follow(ev => { p = this.at(ev); if (!going) { if (Math.hypot(ev.clientX - s[0], ev.clientY - s[1]) < 2) return; begin(); } raf ||= requestAnimationFrame(seek); },
      ev => { cancelAnimationFrame(raf); if (!going) return app.select([n.id]); if (ev) seek(); line.remove(); this.held = null; this.spare = null; this.el.classList.remove("pulling", "wants-in", "wants-out"); for (const c of this.cards.values()) c.classList.remove("no", "from"); this.el.querySelectorAll(".s-dot.aim").forEach(d => d.classList.remove("aim"));
        const all = aim && KINDS[aim.m.kind].many, had = aim && !back && doc.into(aim.m)[aim.j]?.link; if (!ev || (aim && had === link && link) || (!aim && !link)) return this.draw();
        doc.edit(aim ? "Connect" : "Disconnect", () => { if (back) return doc.connect(aim.m, a, many ? undefined : 0); if (link) doc.cut(link); if (!aim) return; if (had && had !== link && !all) doc.cut(had); if (link) { const l = { ...link, to: aim.m.id }; if (!KINDS[aim.m.kind].many) delete l.place; doc.insert(l, aim.j); } else doc.connect(a, aim.m, aim.j); }); });
  }
  twice(e) { const c = e.target.closest(".s-card"), n = c && this.doc.node(c.dataset.id), dot = e.target.closest(".s-dot"); if (dot && n) { const l = dot.dataset.dot === "out" ? null : this.doc.into(n)[+dot.dataset.dot]?.link; if (l) this.doc.edit("Disconnect", () => this.doc.cut(l)); return; } if (n?.kind === "canvas" && !e.target.closest(".fold")) this.app.show("preview"); }

  // ---- keyboard, menus, tidying up, finding
  key(e) {
    if (e.target.closest(".s-find") || e.altKey) return; const { app, doc } = this, ctrl = e.ctrlKey || e.metaKey, dir = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key], sel = [...app.sel].map(i => doc.node(i)).filter(Boolean); let f;
    if (dir && e.target.closest(".s-card, .s-cards")) f = ctrl ? () => { if (sel.length) this.settle(new Map(sel.map(n => [n.id, { x: n.x + dir[0] * GRID, y: n.y + dir[1] * GRID }])), "Move Node"); } : () => { const a = sel.at(-1); let best = a ? null : doc.nodes[0], d0 = 1e9; if (a) for (const n of doc.nodes) { const along = (n.x - a.x) * dir[0] + (n.y - a.y) * dir[1], off = Math.abs((n.x - a.x) * dir[1]) + Math.abs((n.y - a.y) * dir[0]); if (along > 0 && along + 2 * off < d0) { d0 = along + 2 * off; best = n; } } if (best) { app.select([best.id]); this.cards.get(best.id).focus({ preventScroll: true }); this.show(best); } };
    else f = ctrl ? { a: () => app.select(doc.nodes.map(n => n.id)) }[e.key] : { Delete: () => app.remove(), Backspace: () => app.remove(), "+": () => this.zoom(this.cam.z * 1.2), "=": () => this.zoom(this.cam.z * 1.2), "-": () => this.zoom(this.cam.z / 1.2), 0: () => this.fit(true), "/": () => this.find.querySelector("input").focus({ preventScroll: true }), Escape: (sel.length || app.link) && (() => app.select([])) }[e.key];
    if (f) { e.preventDefault(); e.stopPropagation(); f(); }
  }
  menu(e, at) {
    const { app, doc } = this; if (e.target.closest(".s-float")) return; e.preventDefault?.(); e.stopPropagation?.(); const g = e.target.closest("g, .s-chip"), l = g && doc.links.find(k => k.id === +g.dataset.l); if (l) { app.selectLink(l.id); return app.menu([{ label: "Disconnect", icon: "remove-link", do: () => app.remove() }], at ?? e); }
    const c = e.target.closest(".s-card"); if (!c) return app.menu(app.kinds("Add "), at ?? e); if (!app.sel.has(c.dataset.id)) app.select([c.dataset.id]); const b = boxIn(c, app.desk.root); app.menu(this.about(doc.node(c.dataset.id)), at ?? (e.clientX || e.clientY ? e : { x: b.x + 20, y: b.y + 30 }));
  }
  about(n) { const { app, doc } = this, k = KINDS[n.kind], to = doc.nodes.filter(m => doc.can(n, m) && !doc.from(n).some(l => l.node === m)); return [k.in && !k.many && { label: "Bypass", on: !!n.off, do: () => app.bypass(n) }, { label: "Connect to", icon: "node", off: !to.length, sub: to.map(m => ({ label: doc.name(m), icon: KINDS[m.kind].icon, do: () => doc.edit("Connect", () => doc.connect(n, m)) })) }, { label: "Disconnect", icon: "remove-link", off: !doc.links.some(l => l.from === n.id || l.to === n.id), do: () => doc.edit("Disconnect", () => { doc.links = doc.links.filter(l => l.from !== n.id && l.to !== n.id); }) }, { sep: 1 }, { label: "Duplicate", icon: "edit-copy", off: !!k.many, do: () => app.copy(n) }, { label: "Delete", icon: "edit-delete", shortcut: "Del", do: () => app.remove([n]) }]; }
  // what feeds the canvas in columns before it, one chain under the other
  tidy() { this.settle(this.lay(), "Clean Up", 260); this.fit(true); }
  lay() { const { doc } = this, to = new Map(), page = doc.page, gap = this.app.phone ? 10 : 2 * GRID; let y = 0; const lay = (n, col, y) => { if (to.has(n.id)) return y; const { h: hh } = this.size(n); to.set(n.id, { col, y }); let end = y + hh, k = y; for (const l of doc.into(n)) { k = lay(l.node, col - 1, k); end = Math.max(end, k); k += gap; } return end; };
    if (page) { to.set(page.id, { col: 0, y: 0 }); for (const l of doc.into(page)) y = grid(lay(l.node, -1, y) + gap + 9); } for (const n of doc.nodes) if (!to.has(n.id) && !doc.from(n).length) y = grid(lay(n, -1, y) + gap + 9); const first = Math.min(...[...to.values()].map(p => p.col)); for (const [id, p] of to) to.set(id, { x: (p.col - first) * 220 + (p.col ? 0 : 60), y: grid(p.y) }); if (page) to.get(page.id).y = grid(Math.max(0, (y - gap - this.size(page).h) / 2));
    return to; }
  seek(t) { t = t.trim().toLowerCase(); this.found = t ? this.doc.nodes.filter(n => `${this.doc.name(n)} ${KINDS[n.kind].name}`.toLowerCase().includes(t)) : null; for (const [id, c] of this.cards) c.classList.toggle("dim", !!this.found && !this.found.some(n => n.id === id)); this.el.classList.toggle("seeking", !!this.found); }
}
