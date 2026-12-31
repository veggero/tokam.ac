// Tokamak's motion, live: critically damped springs that keep their speed when the target changes, boxes that grow out of
// what opened them. Rules and numbers from work/materials/MOTION.md and plasma-mockups/mockups/motion/motion.js.
import { state, calm } from "./state.js";
export const mix = (a, b, p) => a + (b - a) * p, clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
export class Spring {
  constructor(v = 0, near = .002) { this.near = near; this.v = this.to = v; this.s = 0; this.w = .03; }
  aim(to, settle) { this.to = to; this.w = 6.64 / Math.max(1, settle); }
  step(dt) { const x = this.v - this.to, b = this.s + this.w * x, e = Math.exp(-this.w * dt); this.v = this.to + (x + b * dt) * e; this.s = (b - this.w * (x + b * dt)) * e; }
  get still() { return Math.abs(this.v - this.to) < this.near && Math.abs(this.s) < this.near / 10; }
  rest() { this.v = this.to; this.s = 0; }
  get there() { return Math.abs(this.v - this.to) < .3 && Math.abs(this.s) < .01; }   // for one that counts pixels
}
// the same spring for CSS, over its settle time
export const SPRING = "linear(0, 0.032, 0.107, 0.202, 0.303, 0.402, 0.494, 0.577, 0.649, 0.711, 0.763, 0.807, 0.844, 0.874, 0.899, 0.919, 0.935, 0.948, 0.959, 0.967, 0.974, 0.98, 0.984, 0.987, 1)"; document.documentElement.style.setProperty("--tk-spring", SPRING);
// one loop for everything that moves; a mover returns true while it wants another frame
const movers = new Set(); let raf = 0, last = 0;
export const settled = new Set(), moving = () => movers.size > 0;
function tick(t) {
  const dt = Math.min(40, (last ? t - last : 16) * state.speed); last = t;
  for (const m of [...movers]) if (!m(dt)) movers.delete(m);
  if (movers.size) raf = requestAnimationFrame(tick); else { raf = last = 0; settled.forEach(f => f()); }
}
export function run(m) { movers.add(m); if (!raf) raf = requestAnimationFrame(tick); return () => movers.delete(m); }
// how far something goes decides how long it takes: d = the longest way of an edge, as a part of the screen
const far = d => clamp((d - 1 / 3) / (2 / 3));
export const settleIn = d => 240 + 110 * far(d), settleOut = d => 160 + 190 * far(d);

// KWin's morph (tokamak-style/repos/kwin/src/plugins/morph): el grows out of `origin`, a box in root's coordinates, and goes
// back into it. Four springs are the edges of the box it is drawn in, two say how far it is across and up and down, one mixes
// the contents it had before with the new ones while a window gets another size
const HELD = () => {};   // moved by the page that scrolls, not by time
const cut = v => Math.max(0, v), px = v => v.toFixed(3) + "px";
export class Morph {
  // at: where it is when it is not at its place in the layout (a window); around: told the box as drawn, for what goes with it
  constructor(el, root, { at, around } = {}) { Object.assign(this, { el, root, at, around }); this.e = [0, 0, 0, 0].map(() => new Spring()); this.across = new Spring(1, .005); this.down = new Spring(1, .005); this.mix = new Spring(1, .005); this.o = 1; this.r0 = 0; }
  frame() { const e = this.el; return this.at?.() ?? { x: e.offsetLeft, y: e.offsetTop, w: e.offsetWidth, h: e.offsetHeight }; }
  set box(b) { [b.x, b.y, b.x + b.w, b.y + b.h].forEach((v, i) => { this.e[i].v = this.e[i].to = v; this.e[i].s = 0; }); }
  get box() { const [l, t, r, b] = this.e.map(s => s.v); return { x: l, y: t, w: r - l, h: b - t }; }
  aim(b, leaves, sideways) {
    const from = this.box, to = [b.x, b.y, b.x + b.w, b.y + b.h], W = this.root.clientWidth, H = this.root.clientHeight, way = i => Math.max(Math.abs(to[i] - this.e[i].v), Math.abs(to[i + 2] - this.e[i + 2].v)), x = way(0) / W, y = way(1) / H;
    leaves ||= b.w * b.h < from.w * from.h - .01; const all = (leaves ? settleOut : settleIn)(Math.max(x, y)), lead = x > 0 && y > 0 ? all * .6 : all;
    const first = leaves !== !!sideways; this.e.forEach((s, i) => s.aim(to[i], (i % 2 === 0) === first ? lead : all)); this.across.aim(this.across.to, first ? lead : all); this.down.aim(this.down.to, first ? all : lead); this.mix.aim(1, all);
  }
  // the box in which it starts, as large as `o` at most and with its own proportions
  seat(f, o, { clamped = true, push, sideways } = {}) {
    const high = Math.min(o.h, f.h), w = Math.min(o.w, f.w, sideways ? high * f.w / f.h : Infinity), h = sideways ? high : Math.min(high, w * f.h / f.w), b = { x: o.x + o.w / 2 - w / 2, y: o.y + o.h / 2 - h / 2, w, h };
    if (push) push(b); else if (clamped) { b.x = clamp(b.x, f.x, f.x + f.w - w); b.y = clamp(b.y, f.y, f.y + f.h - h); } return b;
  }
  // t (0 to 1) of the way out of `origin`, there and back as the page scrolls. All of it is there from 1 on
  way(t, f, origin, o) { const b = this.seat(f, origin, o), k = v => v * v * (3 - 2 * v), lead = k(Math.min(1, t / .75)), all = k(t), [x, y] = o?.sideways ? [lead, all] : [all, lead], l = mix(b.x, f.x, x), u = mix(b.y, f.y, y); return { x: l, y: u, w: mix(b.x + b.w, f.x + f.w, x) - l, h: mix(b.y + b.h, f.y + f.h, y) - u, across: x, down: y }; }
  seek(t, origin, o) {
    if (t >= 1 || calm()) return this.finish(); if (this.stop !== HELD) this.stop?.(); const f = this.f = this.frame(), b = this.way(t, f, origin, o);
    Object.assign(this, { origin, open: true, to: 1, o: 1, done: null, air: null, wide: false, stop: HELD }); this.box = b; [[this.across, b.across], [this.down, b.down], [this.mix, 1]].forEach(([s, v]) => { s.v = v; s.to = 1; s.s = 0; }); this.el.classList.add("morphing"); this.draw();
  }
  // origin null: no place to come from, a plain fade. clamped: it stays inside its own place, next to what it belongs to;
  // else it may start anywhere, and `push` puts it at the inner edge of the panel its origin is on. sideways: that one is upright
  go(open, origin, { clamped = true, push, sideways, done } = {}) {
    const f = this.f = this.frame(); this.open = open; this.done = done; this.air = null;
    if (calm()) { this.stop?.(); this.stop = null; this.end(); return; }
    if (origin) {
      const b = this.seat(f, this.origin = origin, { clamped, push, sideways });
      if (!this.stop) { this.box = open ? b : f; this.across.v = this.down.v = +!open; this.across.s = this.down.s = 0; this.o = 1; }
      this.across.to = this.down.to = +open; if (open) this.to = 1; this.aim(open ? f : b, !open, sideways);
    } else { if (!this.stop) { this.origin = null; this.box = f; this.o = +!open; } this.to = +open; this.across.to = this.down.to = 1; this.aim(f); }
    this.begin();
  }
  // its place has changed. next: with new contents, that take over from the old ones on the way
  move(f, next) { if (next) { if (!this.stop) { this.origin = null; this.to = this.o = 1; this.box = this.f; } this.wide = true; this.mix.v = 0; } this.air = null; this.f = f; this.aim(f); this.begin(); }
  // to d from its place, where it is gone, and back from there (KWin's windowaperture: 250 ms, slow at both ends; it has no blur behind its bars on the way). Turned round half way it goes back from where it is
  fly(away, d, done) {
    const f = this.f = this.frame(); if (calm()) { this.stop?.(); this.stop = null; this.done = done; return this.end(); }
    this.air ??= { t: +!away }; Object.assign(this.air, d, { away }); this.done = done; Object.assign(this, { origin: null, open: !away }); this.box = f; for (const s of [this.across, this.down, this.mix]) { s.to = 1; s.rest(); } this.flies(0); this.el.classList.add("flies"); this.begin();
  }
  flies(dt) { const { air: a, f } = this; a.t = clamp(a.t + (a.away ? dt : -dt) / 250); const { t } = a, p = t < .5 ? 4 * t ** 3 : 1 - 4 * (1 - t) ** 3; this.box = { ...f, x: f.x + a.x * p, y: f.y + a.y * p }; this.o = 1 - p; return t === +a.away; }
  // it goes with the pointer, whatever else it does
  shift(f) { const a = this.f; [f.x - a.x, f.y - a.y, f.x + f.w - a.x - a.w, f.y + f.h - a.y - a.h].forEach((d, i) => { this.e[i].v += d; this.e[i].to += d; }); this.f = f; this.draw(); }
  begin() { if (this.stop === HELD) this.stop = null; this.el.classList.add("morphing"); this.draw(); this.stop ??= run(dt => this.step(dt)); }
  step(dt) {
    if (this.air) { if (this.flies(dt)) { this.stop = null; this.end(); return false; } this.draw(); return true; }
    const { e, across, down, mix, to } = this; for (const s of [...e, across, down, mix]) s.step(dt);
    this.o = to > this.o ? Math.min(to, this.o + dt / 120) : Math.max(to, this.o - dt / 80);
    if (this.o === to && e.every(s => s.there) && [across, down, mix].every(s => s.still)) { this.stop = null; this.end(); return false; }
    this.draw(); return true;
  }
  finish() { if (!this.stop) return; this.stop(); this.stop = null; this.end(); }
  // at rest: exactly in its place, with nothing left of the way there
  end() {
    for (const s of [...this.e, this.across, this.down, this.mix]) s.rest(); this.o = 1; this.across.v = this.across.to = this.down.v = this.down.to = this.mix.v = 1; this.wide = false; this.air = null; const s = this.el.style, f = this.f = this.frame();
    s.transform = this.at ? `translate(${f.x}px,${f.y}px)` : ""; s.clipPath = s.opacity = s.transformOrigin = s.willChange = s.backdropFilter = s.webkitBackdropFilter = ""; this.el.classList.remove("morphing", "flies"); this.under?.remove(); this.under = null; this.around?.(null); const d = this.done; this.done = null; d?.();
  }
  draw() {
    const { el, f, wide } = this, { x: L, y: T, w, h } = this.box, bw = cut(w), bh = cut(h), bx = bw / f.w, by = bh / f.h, st = el.style, o = this.origin;
    const opacity = clamp(this.o * clamp(2 * Math.max(this.across.v, this.down.v))), k = this.air ? 0 : this.o * clamp(Math.min(this.across.v, this.down.v)) ** 2, m = clamp(this.mix.v), s = wide ? 1 : Math.max(bx, by), sx = Math.max(1e-4, wide ? bx : Math.sqrt(s * bx)), sy = Math.max(1e-4, wide ? by : Math.sqrt(s * by));
    const cx = o ? o.x + o.w / 2 : f.x + f.w / 2, cy = o ? o.y + o.h / 2 : f.y + f.h / 2, x = L + (bw - f.w * sx) * clamp((cx - f.x) / f.w), y = T + (bh - f.h * sy) * clamp((cy - f.y) / f.h), r1 = this.radius ?? (parseFloat(getComputedStyle(el).borderTopLeftRadius) || 0), r = wide ? mix(this.r0, r1, m) : r1 * s;
    st.opacity = opacity; st.transformOrigin = "0 0"; st.willChange = "transform, clip-path, opacity"; st.transform = `translate(${px(this.at ? x : x - f.x)},${px(this.at ? y : y - f.y)}) scale(${sx},${sy})`;
    st.clipPath = `inset(${px(cut((T - y) / sy))} ${px(cut((x + f.w * sx - L - bw) / sx))} ${px(cut((y + f.h * sy - T - bh) / sy))} ${px(cut((L - x) / sx))} round ${px(r / sx)} / ${px(r / sy)})`;
    const box = { x: L, y: T, w: bw, h: bh }; this.y = y; this.sy = sy; if (!this.at) this.shade(box, opacity, k, r, s, r1); this.around?.(box, k, opacity, r, s, m);
  }
  // a popup's shadow and blur are drawn beside it on the way: cut, it has no shadow, and half transparent its blur would show at once
  shade(b, o, k, r, s, r1) {
    if (!this.under) { const cs = getComputedStyle(this.el), u = this.under = document.createElement("div"); u.style.cssText = `position:absolute;inset:0;pointer-events:none;z-index:${cs.zIndex}`; u.innerHTML = "<i></i><i></i>"; for (const i of u.children) i.style.cssText = "position:absolute;left:0;top:0;transform-origin:0 0"; u.setAttribute("aria-hidden", "true");
      u.firstChild.style.boxShadow = cs.boxShadow.split(/,(?![^(]*\))/).filter(s => !s.includes("inset")).join(","); const f = cs.backdropFilter ?? cs.webkitBackdropFilter ?? "none"; if (f !== "none") { u.lastChild.style.backdropFilter = u.lastChild.style.webkitBackdropFilter = f; this.el.style.backdropFilter = this.el.style.webkitBackdropFilter = "none"; } this.el.before(u); }
    const [a, c] = this.under.children, at = `translate(${px(b.x)},${px(b.y)})`; Object.assign(a.style, { transform: `${at} scale(${s})`, width: px(b.w / s), height: px(b.h / s), borderRadius: px(r1), opacity: o }); Object.assign(c.style, { transform: at, width: px(b.w), height: px(b.h), borderRadius: px(r), opacity: o * o * k });
  }
}
// one view after another: into something (dir 1) or back (-1) the old one leaves to one side and the new one comes from the other
// (72 px, 240 ms), elsewhere (0) they only fade. change() draws the new one; what is around the host cuts both
// copy: the host keeps what is in it (it goes on drawing there), and a picture of it leaves
export function turn(host, dir, change, copy) {
  if (calm() || !host.isConnected || !host.offsetWidth) return change();
  if (copy) { const old = picture(host); host.before(old); change(); return pass([old], [host], dir, () => old.remove()); }
  const old = host.cloneNode(false), y = host.scrollTop, o = { duration: 240, easing: SPRING, fill: "both" }, x = v => `${72 * dir * v}px`; old.removeAttribute("id"); old.removeAttribute("tabindex"); old.setAttribute("aria-hidden", "true"); old.inert = true; lay(old, host); old.append(...host.childNodes); old.querySelectorAll(".cur, .lt").forEach(e => e.matches(".lt") ? e.remove() : e.classList.remove("cur")); host.before(old); old.scrollTop = y; change(); host.turned?.forEach(a => a.cancel());
  old.animate({ opacity: [1, 0, 0], offset: [0, 2 / 3, 1] }, o); old.animate({ translate: ["0", x(-1)] }, o).finished.then(() => old.remove(), () => old.remove()); host.turned = [host.animate({ opacity: [0, 0, 1], offset: [0, 1 / 3, 1] }, { ...o, fill: "backwards" }), host.animate({ translate: [x(1), "0"] }, { ...o, fill: "backwards" })];
}
// over the place that something has, without a share of the room there
const lay = (e, on) => { const s = e.style; s.position = "absolute"; s.inset = "auto"; s.left = on.offsetLeft + "px"; s.top = on.offsetTop + "px"; s.width = on.offsetWidth + "px"; s.height = on.offsetHeight + "px"; s.boxSizing = "border-box"; s.margin = 0; s.flex = "none"; s.pointerEvents = "none"; };
const picture = host => { const old = host.cloneNode(true), was = [host, ...host.querySelectorAll("*")], now = [old, ...old.querySelectorAll("*")], down = was.map((e, i) => [e.scrollLeft, e.scrollTop, i]).filter(([x, y]) => x || y); was.forEach((e, i) => { const n = now[i]; if (e.localName === "canvas" && e.width && e.height) n.getContext("2d").drawImage(e, 0, 0); else if ("value" in e && e.localName !== "li") n.value = e.value; n.removeAttribute("id"); });
  old.setAttribute("aria-hidden", "true"); old.inert = true; lay(old, host); requestAnimationFrame(() => down.forEach(([x, y, i]) => { now[i].scrollLeft = x; now[i].scrollTop = y; })); return old; };
// what is there already takes the place of something else: it leaves to one side and this comes from the other
export function pass(gone, come, dir, done) {
  if (calm()) return done?.(); const o = { duration: 240, easing: SPRING }, x = v => `${72 * dir * v}px`; let last;
  for (const e of gone) { e.turned?.forEach(a => a.cancel()); e.turned = [e.animate({ opacity: [1, 0, 0], offset: [0, 2 / 3, 1] }, { ...o, fill: "forwards" }), last = e.animate({ translate: ["0", x(-1)] }, { ...o, fill: "forwards" })]; }
  for (const e of come) { e.turned?.forEach(a => a.cancel()); e.turned = [e.animate([{ opacity: 0 }, { opacity: 0, offset: 1 / 3 }, {}], o), e.animate({ translate: [x(1), "0"] }, o)]; }
  last ? last.finished.then(done, done) : done?.();
}
// a list drawn anew: a row that goes shrinks and fades, the others close the gap a moment later, a new one makes room.
// change() draws it; key(row) says which one it is. What is chosen in it fades to its new state
const STATES = ["selected", "on", "checked"];
export function relist(host, change, key = r => r.textContent) {
  const map = () => { const m = new Map(); for (const r of host.children) { let k = key(r); while (m.has(k)) k += "+"; m.set(k, r); } return m; };
  if (calm() || !host.isConnected || !host.children.length) return change();
  const at = r => ({ x: r.offsetLeft, y: r.offsetTop, w: r.offsetWidth, h: r.offsetHeight }), old = new Map([...map()].filter(([, r]) => !r.leaving).map(([k, r]) => [k, { r, b: at(r) }]));
  const state = r => [r, ...r.querySelectorAll(".x-radio, .x-switch")].map(e => STATES.filter(c => e.classList.contains(c))), was = new Map([...old].map(([k, o]) => [k, state(o.r)]));
  change(); const now = map(), gone = [...old].filter(([k]) => !now.has(k)), stays = [...old].some(([k]) => now.has(k)); if (!stays) return;
  // each starts in its old state, before anything is laid out, and gets its new one after
  const next = []; for (const [k, r] of now) if (old.has(k) && old.get(k).r !== r) [r, ...r.querySelectorAll(".x-radio, .x-switch")].forEach((e, i) => { const a = was.get(k)[i], c = STATES.filter(c => e.classList.contains(c)); if (!a || a.join() === c.join()) return; e.classList.remove(...c); e.classList.add(...a); next.push(() => { e.classList.remove(...a); e.classList.add(...c); }); });
  if (next.length) { for (const e of host.children) void getComputedStyle(e, "::before").boxShadow; next.forEach(f => f()); }
  for (const [k, r] of now) {
    const o = old.get(k), b = at(r); if (!o) { r.animate({ opacity: [0, 1] }, 120); continue; }
    if (o.r !== r && (o.b.x !== b.x || o.b.y !== b.y)) r.animate({ translate: [`${o.b.x - b.x}px ${o.b.y - b.y}px`, "0 0"] }, { duration: 240, delay: gone.length && b.y < o.b.y ? 90 : 0, fill: "backwards", easing: SPRING });
  }
  for (const [, { r, b }] of gone) {
    if (!r.matches(".li, .cap, .grp, .p-listitem, .p-section-header, .label")) continue;
    r.leaving = r.inert = true; r.style.cssText += `;position:absolute;margin:0;box-sizing:border-box;left:${b.x}px;top:${b.y}px;width:${b.w}px;height:${b.h}px`; host.append(r);
    r.animate({ opacity: [1, 0], scale: [1, .94] }, { duration: 160, easing: "cubic-bezier(.33, 0, .33, 1)", fill: "forwards" }).finished.then(() => r.remove(), () => r.remove());
  }
}
// the speed one has set is that of fades and CSS transitions, too
const animate = Element.prototype.animate, paced = a => { if (state.speed && state.speed !== 1) a.playbackRate = state.speed; return a; };
Element.prototype.animate = function (...a) { const r = animate.apply(this, a); return this.closest(".tk") ? paced(r) : r; };
addEventListener("transitionrun", e => { if (state.speed !== 1 && e.target.closest?.(".tk")) e.target.getAnimations({ subtree: !!e.pseudoElement }).forEach(paced); }, true);
