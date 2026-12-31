// The desktop itself: wallpapers, virtual desktops, windows (move, resize, stack, minimise, maximise, tile), menus.
import { state, on, set, wallOf, wallUrl, midUrl, calm } from "./state.js";
import { Morph, Spring, run, clamp } from "./motion.js";
import { holds, letGo } from "./hand.js";
import { STILL, frost, still } from "./frost.js";
import { h, icon, esc, act, keys, glaze, veil, led, dp, snap, boxIn, ink } from "./kit.js";
import { Dock } from "./dock.js";
const GLYPH = { close: "M5 5 13 13M5 13 13 5", maximize: "M4 11 9 6 14 11", restore: "M4.5 9 9 4.5 13.5 9 9 13.5Z", minimize: "M4 7 9 12 14 7" };
export const deco = b => `<span class="k-deco-button ${b}"><svg viewBox="0 0 18 18"><path d="${GLYPH[b]}"/></svg></span>`;
const wide = e => { const r = document.createRange(); r.selectNodeContents(e); return r.getBoundingClientRect().width; };
export const BAR = 34;
// how far it is to the nearest corner, where only a sixteenth of the screen is left for a window (KWin's windowaperture)
export function corner({ x, y, w, h }, W, H) { const l = x + w, r = W - x, t = y + h, b = H - y, [, right, low] = [[l + t], [r + t, 1], [r + b, 1, 1], [l + b, 0, 1]].reduce((a, c) => c[0] < a[0] ? c : a); return { x: right ? W * 15 / 16 - x : W / 16 - l, y: low ? H * 15 / 16 - y : H / 16 - t }; }

// the middle of o is in b
const inside = (o, b, x = o.x + o.w / 2, y = o.y + o.h / 2) => x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h;

export class Desk {
  constructor(root, { desks = 3, edge } = {}) {
    this.root = root; this.dock = new Dock(this, edge); this.wins = []; this.z = 1; this.apps = {}; this.vds = []; this.many = desks > 1; this.changed = new Set(); this.leaving = new Set(); this.fade = { p: 1 };
    root.classList.add("tk-desk"); keys(root);
    this.walls = h(`<div class="walls" aria-hidden="true"></div>`); root.append(this.walls);
    do this.grow(); while (this.many && this.n < state.walls.length);
    this.below = h(`<div class="below" aria-hidden="true"></div>`); this.pops = h(`<div class="over pops"></div>`); this.over = h(`<div class="over"></div>`); root.append(this.below, this.pops, this.over);          // popups, menus, tool tips
    this.at = new Spring(this.cur, .0003); this.slide(true); this.paper();
    root.classList.toggle("small", this.small); this.light = glaze(root);
    on(c => { if ("walls" in c) this.match(); if ("walls" in c || "scheme" in c || "per" in c || "cur" in c || this.n < 2) this.paper(); const had = "cur" in c && root.querySelector(":scope > .vd :focus"); if ("cur" in c) { this.peek(false, null, true); this.held?.along(); for (const w of this.wins) this.home(w); this.slide("walls" in c); } if ("cur" in c && this.active?.desk !== this.cur) { for (const w of [...this.wins, ...this.leaving]) w.morph.finish(); this.activate(this.top(), false); } if (had) this.active ? this.focusIn(this.active) : root.focus({ preventScroll: true }); this.tell(); });
    this.fit(); new ResizeObserver(() => this.fit()).observe(root);
    root.addEventListener("contextmenu", e => e.preventDefault());
    // a press outside a menu or popup closes it; a press on a window brings it to the front
    root.addEventListener("pointerdown", e => { this.px = [e.clientX, e.clientY]; this.click = { clientX: e.clientX, clientY: e.clientY, t: performance.now() }; this.focusFrom(e.target); }, true);
    document.addEventListener("pointerdown", e => { if (this.menus?.length && !e.target.closest?.(".k-menu")) { this.closeMenus(); } }, true);
    // the keyboard is here while the last press was; a browser drops it with the element that had it
    document.addEventListener("pointerdown", e => { const mine = this.mine = root.contains(e.target); if (!mine) setTimeout(() => { this.mine = false; }); }, true); root.addEventListener("focusin", () => { this.mine = true; });
    document.addEventListener("keydown", e => { if (!this.mine || e.target !== document.body) return; this.refocus(); const { key, code, ctrlKey, altKey, shiftKey, metaKey } = e; if (!document.activeElement.dispatchEvent(new KeyboardEvent("keydown", { key, code, ctrlKey, altKey, shiftKey, metaKey, bubbles: true, cancelable: true }))) e.preventDefault(); });
    addEventListener("keyup", e => { if (e.key === "Alt") this.turns = null; }); addEventListener("blur", () => { this.turns = null; });
    // (KWin takes its keys before anything else sees them)
    root.addEventListener("keydown", e => this.locked || this.keyed(e), true);
    root.addEventListener("keydown", e => { if (e.defaultPrevented || this.locked || e.key !== "Escape") return;
      if (this.menus?.length) this.closeMenus(); else if (this.panel?.popup) this.panel.close(); else if (this.peeking) this.peek(false); else { document.activeElement?.blur(); this.mine = false; return; } e.preventDefault(); });
  }
  // while something is dragged its size is known: asking for it lays out the page at every move
  get W() { return (this.box ?? this.measure()).W; } get H() { return (this.box ?? this.measure()).H; } get small() { return this.W < 620; }
  // a desktop with only one virtual desktop shows the wallpaper of the current one
  get n() { return this.vds.length; } get cur() { return Math.min(this.n > 1 ? state.cur : 0, this.n - 1); } get vd() { return this.vds[this.cur]; }
  tell() { this.changed.forEach(f => f()); }

  // ---- wallpapers and virtual desktops. There are as many as there are wallpapers in the state, and no more than fit into the overview's row
  grow() { const v = h(`<div class="vd"></div>`); this.walls.append(h(`<div class="wall"></div>`)); (this.vds.at(-1) ?? this.walls).after(v); this.vds.push(v); this.grown?.(this.n - 1); }
  shed(i) { const [v] = this.vds.splice(i, 1), to = this.vds[Math.min(i, this.n - 1)]; for (const w of [...this.wins, ...this.leaving]) { if (w.on.delete(v) && !w.on.size) w.on.add(to); if (w.vd === v) this.home(w); } this.walls.children[i].remove(); v.gone?.(); v.remove(); }
  match() { if (!this.many) return; const n = state.walls.length; if (n === this.n) return; while (this.n < n) this.grow(); while (this.n > n) this.shed(this.n - 1); this.slide(true); }
  get most() { return Math.max(this.n, Math.floor((this.W - 8) / (90 * this.W / this.H + 12)) - 1); }
  name(i) { return state.names[i] ?? `Desktop ${i + 1}`; }
  // a new one has the wallpaper of the first
  addDesk() { if (!this.many || this.n >= this.most) return -1; set({ walls: [...state.walls, state.walls[0]], names: [...this.vds.map((_, i) => this.name(i)), `Desktop ${this.n + 1}`] }); return this.n - 1; }
  dropDesk(i = this.n - 1) { if (this.n < 2) return; const but = l => l.filter((_, k) => k !== i), names = but(this.vds.map((_, i) => this.name(i))), cur = Math.min(state.cur - (state.cur > i), this.n - 2); this.shed(i); set({ walls: but(state.walls), names, cur }); }
  // a window is on one desktop, on several or (none chosen) on all of them. Its element is on the current one if it can be
  isOn(w, i) { return !w.on.size || w.on.has(this.vds[i]); }
  home(w) { const v = this.isOn(w, this.cur) ? this.vd : w.on.has(w.vd) ? w.vd : [...w.on][0]; if (v === w.vd) return; w.vd = v; if (w.el) v.append(w.under, w.el); }
  onDesks(win, list) { const was = win.desk === this.cur; win.on = new Set(list.map(i => this.vds[i])); if (was && !this.isOn(win, this.cur)) { win.morph.finish(); if (this.active === win) this.next(win); } this.home(win); this.tune(); this.tell(); }
  flip(win, i) { const l = win.on.size ? this.vds.map((_, i) => i).filter(i => this.isOn(win, i)) : []; this.onDesks(win, l.includes(i) ? l.filter(k => k !== i) : [...l, i]); }
  paper() { [...this.walls.children].forEach((w, i) => { const p = wallOf(this.n > 1 ? i : state.cur), u = wallUrl(p); if (w.dataset.u === u || (this.n > 1 && i !== state.cur && !this.whole && w.dataset.u === p.id + state.scheme)) return;
    // in full only when its desktop is the current one; until then, and while it loads, the smaller picture
    const cs = w.dataset.u && !calm() && !this.scrub && w.style.visibility !== "hidden" ? getComputedStyle(w) : null, was = cs && { backgroundImage: w.style.backgroundImage, backgroundSize: cs.backgroundSize, backgroundPosition: cs.backgroundPosition }; w.replaceChildren(); if (was) this.fadeOut(w, was);
    const small = this.n > 1 && i !== state.cur && !this.whole; w.dataset.u = small ? p.id + state.scheme : u; w.style.backgroundImage = `${small ? "" : `url(${u}), `}url(${midUrl(p)})`; }); frost(this); }
  // the wallpaper before goes away over the new one
  fadeOut(w, look) { const o = document.createElement("i"); o.className = "was"; Object.assign(o.style, look); w.append(o); o.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 260, easing: "ease-out", fill: "forwards" }).finished.then(() => o.remove(), () => {}); }
  slide(now) {
    // KWin leaves 45 px between two desktops. What is on the one before and on this one stays where it is
    const way = this.W + 45, from = this.at.to, set = (x, both = this.wins) => both.forEach(w => { w.el.style.translate = w.under.style.translate = x ? -x + "px" : ""; }); set(0); const both = now || calm() ? [] : this.wins.filter(w => w === this.held?.win || w.on.size !== 1 && this.isOn(w, from) && this.isOn(w, this.cur));
    const put = () => [...this.walls.children].forEach((w, i) => { const x = dp((i - this.at.v) * way), away = Math.abs(x) >= this.W && i !== this.at.to, v = this.vds[i].style; for (const s of [w.style, v]) { s.transform = x ? `translateX(${x}px)` : ""; s.visibility = away ? "hidden" : ""; } v.contentVisibility = away ? "hidden" : ""; if (i === this.at.to) { v.overflow = both.length && x ? "visible" : ""; set(x, both); } });
    this.vds.forEach((v, i) => v.inert = i !== this.cur); this.stopSlide?.();
    if (this.free !== undefined) { this.at.to = this.cur; this.at.v = this.free; return put(); }
    if (now || calm()) { this.at.v = this.at.to = this.cur; return put(); }
    this.at.aim(this.cur, 350); put();
    this.stopSlide = run(dt => { this.at.step(dt); if (this.at.still) this.at.rest(); put(); return this.at.v !== this.at.to; });
  }
  // between two of them, wherever the page has scrolled to
  slideTo(v) { v = calm() ? Math.round(v) : v; const cur = Math.round(v); this.free = v === cur ? undefined : v; if (cur !== this.cur) set({ cur }, { passing: true }); else if (this.at.v !== v || this.at.to !== cur) this.slide(true); }
  goto(n) { if (n === this.cur || n < 0 || n >= this.n) return; this.unedit?.(true); this.panel?.close(); if (this.active) this.closeMenus();   /* (that of the desktop stays) */ set({ cur: n }); }
  hideTip() { this.tip?.(); }

  // ---- windows. A window has its place and size at once; how it gets there is up to its morph, which draws it somewhere else
  // for a while. Under it lie its shadow and the blur of its bars, which see what is behind it, and its veil
  area() { return this.dock.area; }
  open(app, arg) {
    const a = this.apps[app]; if (!a) return;
    const old = a.single && this.wins.find(w => w.app === app);
    if (old) { old.take?.(arg); if (old.desk !== this.cur) this.goto(old.desk); this.show(old); return old; }
    const r = this.area(), W = r.w, H = r.h, w = Math.min(a.w, W - 24), hh = Math.min(a.h + BAR, H - 24), win = { app, icon: a.icon, name: a.name, vd: this.vd, on: new Set([this.vd]), mode: "normal", w, h: hh, minW: Math.min(a.minW ?? 420, W), minH: Math.min(a.minH ?? 260, H), vv: 0, vt: 0 };
    Object.assign(win, this.placeNew(w, hh, r)); Object.defineProperty(win, "desk", { get: () => this.vds.indexOf(win.vd) });
    const el = win.el = h(`<div class="win"><k-window class="k-window ${a.cls ?? ""}" role="region" tabindex="-1"><div class="frost pic"><i></i></div><div class="frost pic foot"><i></i></div><div class="body-a"></div>
      <div class="k-titlebar"><span class="k-titlebar-left"><span class="k-deco-button appicon">${icon(a.icon, 18)}</span></span><span class="k-titlebar-caption ellipsis"></span>
      <span class="k-titlebar-right">${deco("minimize")}${deco("maximize")}${deco("close")}</span></div><div class="k-window-body"></div></k-window></div>`);
    win.box = el.firstElementChild; win.body = win.box.lastElementChild; win.morph = new Morph(el, this.root, { at: () => win.g, around: (...a) => this.around(win, ...a) });
    win.under = h(`<div class="under" aria-hidden="true"><b class="fro"></b><b class="fro"></b><div class="sh"><i></i><i></i></div></div>`); if (!STILL) win.under.prepend(win.veil = veil()); win.sh = win.under.lastElementChild; win.fro = win.under.querySelectorAll(".fro"); if (!STILL) led(win.veil, true, 0);
    const cap = win.box.querySelector(".k-titlebar-caption"), short = () => { const t = win.caption ?? ""; cap.textContent = t; for (let n = t.length - 1; n > 3 && cap.scrollWidth > cap.clientWidth; n--) cap.textContent = t.slice(0, Math.ceil(n / 2)).trimEnd() + "…" + t.slice(-Math.floor(n / 2)).trimStart(); };   // a long title loses its middle
    win.title = t => { win.caption = t; short(); win.box.setAttribute("aria-label", t); this.tell(); }; new ResizeObserver(short).observe(cap.parentNode);
    win.close = () => this.close(win); this.wins.push(win); win.title(a.name);
    act(win.box.querySelector(".minimize"), "Minimize", () => this.minimize(win)); act(win.box.querySelector(".maximize"), "Maximize", () => this.maximize(win)); act(win.box.querySelector(".close"), "Close", () => this.close(win)); for (const b of win.box.querySelectorAll(".k-titlebar-right > *")) b.dataset.says = b.getAttribute("aria-label");
    this.vd.append(win.under, el); this.raise(win); this.R ??= parseFloat(getComputedStyle(this.root).getPropertyValue("--tk-r-window")) || 9; a.build(win, arg, this); this.grip(win);
    if (this.small && !this.loose) { win.mode = "max"; win.forced = true; }   // (loose: a demo that shows a window with something around it)
    el.addEventListener("focusin", e => { if (win.body.contains(e.target)) win.last = e.target; });
    // a press on what doesn't take the keyboard leaves it where it is
    el.addEventListener("mousedown", e => { if ((e.target.closest("input, textarea, a, [contenteditable], [tabindex]") ?? win.box) === win.box || !win.body.contains(e.target)) e.preventDefault(); });
    // how high its bars are
    const mid = win.box.querySelector(".body-a"), bars = () => { const a = mid.offsetTop, b = win.g.h - a - mid.offsetHeight; if (Math.abs(a - win.head) < .5 && Math.abs(b - win.foot) < .5) return; win.head = dp(a); win.foot = b < 1 ? 0 : dp(b); this.ring(win); }; win.head = win.foot = 0; new ResizeObserver(bars).observe(mid);
    this.place(win); bars(); const from = this.from; this.from = null; this.activate(win); if (!this.small) this.ours() && win.focus?.(); this.toTask(win, true, null, from ?? this.launched(app));
    return win;
  }
  // in the middle, or a bit further down and to the right of a window it would cover (KWin's placement.cpp)
  placeNew(w, hh, a) {
    const has = (o, i) => i.x >= o.x && i.y >= o.y && i.x + i.w <= o.x + o.w && i.y + i.h <= o.y + o.h, first = { x: a.x + Math.max(0, Math.trunc((a.w - w) / 2)), y: a.y + Math.max(0, Math.trunc((a.h - hh) / 2)) }, all = this.stack().map(o => o.g); let at = first;
    for (let i = 0; i < 40; i++) { const g = { ...at, w, h: hh }, k = all.findIndex((o, k) => has(g, o) && !all.slice(0, k).some(u => has(u, o))); if (k < 0) return { x: dp(at.x), y: dp(at.y) }; at = { x: all[k].x + a.w / 48, y: all[k].y + a.h / 48 }; if (at.x + w > a.x + a.w || at.y + hh > a.y + a.h) break; } return first;
  }
  // where it was started: around the click, else its task
  launched(app) { const p = this.click; if (p && performance.now() - p.t < 1500) { const r = this.scale(p); return { x: r.x - 12, y: r.y - 12, w: 24, h: 24 }; } return this.panel?.taskBox(app); }
  ours() { const a = document.activeElement; return !a || a === document.body || this.root.contains(a); }
  // where a window is for its mode: "max", a half ("left", "right"), a quarter ("tl", "tr", "bl", "br") or its own place
  geometry(win) {
    const a = this.area(), w = dp(a.w / 2), hh = dp(a.h / 2), m = win.mode; if (m === "max") return a; if (m === "normal") return { x: win.x, y: win.y, w: win.w, h: win.h };
    const four = m.length === 2, up = m === "top" || m === "bottom", right = m === "right" || m[1] === "r", low = m[0] === "b"; return { x: a.x + (right ? w : 0), y: a.y + (low ? hh : 0), w: up ? a.w : right ? a.w - w : w, h: !four && !up ? a.h : low ? a.h - hh : hh };
  }
  // its new place, which it has at once or goes to (the morph runs) or, moved by hand, takes along
  put(win, g, how) {
    const s = win.el.style, m = win.morph, big = !win.g || g.w !== win.g.w || g.h !== win.g.h; g = { x: dp(g.x), y: dp(g.y), w: dp(g.w), h: dp(g.h) }; win.g = g; if (big) { s.width = g.w + "px"; s.height = g.h + "px"; }
    if (STILL) { win.fr ??= win.el.querySelectorAll(".frost > i"); win.fr[0].style.transform = `translate(${-g.x}px,${-g.y}px)`; win.fr[1].style.transform = `translate(${-g.x}px,${win.foot - g.h - g.y}px)`; } this.panel?.near();
    if (m.stop) how ? m.move(g) : m.shift(g); else { s.transform = `translate(${g.x}px,${g.y}px)`; m.f = g; this.ring(win, g); }
  }
  // another size, another mode: the contents it had fade into the new ones on the way
  place(win, animate) {
    const to = this.geometry(win), was = win.g, m = win.morph, same = was && ["x", "y", "w", "h"].every(k => dp(to[k]) === was[k]), max = win.mode === "max", c = win.box.classList, look = { r: win.mode === "normal" ? this.R : 0, sh: +!max };
    const change = () => { c.toggle("maximized", max); c.toggle("tiled", !max && win.mode !== "normal"); win.under.classList.toggle("max", max); win.under.classList.toggle("sq", win.mode !== "normal"); m.radius = look.r; win.sharp = look.sh; const b = win.box.querySelector(".k-titlebar-right .maximize"); b.querySelector("path").setAttribute("d", GLYPH[max ? "restore" : "maximize"]); b.dataset.says = max ? "Restore" : "Maximize"; b.setAttribute("aria-label", b.dataset.says); };
    if (!animate || calm() || !was || win.min || win.desk !== this.cur || (same && win.sharp === look.sh && m.radius === look.r)) { if (m.stop && was && !same) { m.finish(); if (win.closing) return; } change(); this.put(win, to); }
    else {
      // what fades is what one saw last; if that is still on its way it stays
      const next = !m.stop || (m.wide && m.open !== false && m.mix.v >= .9); if (next) this.ghost(win); change(); win.g = to; const g = { x: dp(to.x), y: dp(to.y), w: dp(to.w), h: dp(to.h) }; win.g = null; const st = win.el.style;
      win.g = g; st.width = g.w + "px"; st.height = g.h + "px"; m.open = true; m.move(g, next); this.panel?.near();
    }
    win.resized?.(); this.settle(win);
  }
  ghost(win) {
    const g = win.g, b = ink(win.box, win.box.cloneNode(true)), from = win.box.querySelectorAll("*"), to = b.querySelectorAll("*"); win.gone1?.remove(); from.forEach((e, i) => { if (e.scrollTop || e.scrollLeft) (win.scrolls ??= []).push([to[i], e.scrollTop, e.scrollLeft]); if ("value" in e && e.value !== undefined) to[i].value = e.value; to[i].removeAttribute("id"); });
    b.removeAttribute("id"); b.inert = true; b.classList.add("was"); b.setAttribute("aria-hidden", "true"); b.style.cssText = `width:${g.w}px;height:${g.h}px`; win.box.before(b); for (const [e, t, l] of win.scrolls ?? []) { e.scrollTop = t; e.scrollLeft = l; } win.scrolls = null; win.gone1 = b; b.g = g; win.was = { r: win.morph.radius, sh: win.sharp }; win.morph.r0 = win.was.r;
  }
  settle(win) { if (!win.fitting && !this.small && win.mode === "normal") { const a = this.area(); win.own = { x: win.x - a.x, y: win.y - a.y, w: win.w, h: win.h, W: a.w, H: a.h }; } this.tune(); this.tell(); }
  // the desktop has another size: each window keeps its share of the free space around it, and gets its own size back when
  // there is room for it again
  fit() {
    this.root.style.setProperty("--px", 1 / devicePixelRatio + "px"); const z = this.W + "x" + this.H; if (z === this.size || !this.W) return; const first = !this.size; this.size = z; this.root.classList.toggle("small", this.small); if (first && !this.wins.length) return;
    clearTimeout(this.frT); this.frT = setTimeout(() => frost(this), first ? 0 : 120); this.closeMenus(true); const a = this.area();
    for (const w of this.wins) {
      if (this.small && !this.loose && w.mode === "normal") { w.mode = "max"; w.forced = true; } else if (!this.small && w.forced) { w.forced = false; w.mode = "normal"; }
      if (this.small) { this.place(w); continue; }
      const me = this.apps[w.app], o = w.own ?? { x: 0, y: 0, w: me.w, h: me.h + BAR, W: me.w, H: me.h }, along = (v, len, all, now, size) => { const free = all - len, f = free > 0 ? v / free : .5, r = size - now; return f >= 0 && f <= 1 ? Math.round(f * r) : f < 0 ? Math.max(v, 100 - now) : Math.min(v - all + size, size - 100); };
      w.w = Math.max(Math.min(o.w, a.w - 16), Math.min(w.minW, a.w)); w.h = Math.max(Math.min(o.h, a.h - 16), Math.min(w.minH, a.h)); w.x = a.x + along(o.x, o.w, o.W, w.w, a.w); w.y = a.y + clamp(along(o.y, o.h, o.H, w.h, a.h), 0, a.h - BAR);
      w.fitting = true; this.place(w); w.fitting = false;
    }
    this.panel?.replace?.(); this.tell();
  }
  // the panel somewhere else or in another way: what fills the screen or a part of it gets its new place, the other windows stay where they are
  setPanel(o) { Object.assign(this.dock.look, o); for (const w of [...this.wins]) w.mode === "normal" ? this.settle(w) : this.place(w); this.icons?.forEach(i => i.draw()); this.panel.replace(); this.panel.near(); this.tell(); }
  // the windows one sees on a desktop, the upmost first
  stack(desk = this.cur) { return this.wins.filter(w => this.isOn(w, desk) && !w.min && w.g).sort((a, b) => b.el.style.zIndex - a.el.style.zIndex); }
  top(desk) { return this.peeking ? undefined : this.stack(desk)[0]; }
  raise(win) { win.under.style.zIndex = win.el.style.zIndex = ++this.z + 1e5 * ((win.layer ?? 0) + 1); }
  // up: false for the one that is next when another goes, which stays above it until it is gone
  activate(win, up = true) {
    if (win) this.unedit?.();
    if (win && this.peeking) return this.peek(false, win); if (win && up) { this.panel?.leave(); this.unrun?.(); }   // (a popup that loses the keyboard closes)
    const was = this.active; if (win && up && win !== this.stack()[0]) { this.raise(win); if (!STILL && was && was !== win && !was.min && was.vv && !calm()) this.cover(was, win); }
    if (was !== win) { this.active = win; for (const w of this.wins) { w.box.classList.toggle("inactive", w !== win); w.under.classList.toggle("on", w === win); } this.tune(); this.tell(); }
    if (win && this.ours() && !win.el.contains(document.activeElement)) this.focusIn(win);
  }
  // it has the keyboard where it had it before
  focusIn(win) { const ask = win.ask?.el, e = ask && !ask.contains(win.last) ? ask : win.last?.isConnected && !(this.small && win.last.matches("input, textarea")) ? win.last : win.box; e.focus({ preventScroll: true, focusVisible: false }); if (!win.el.contains(document.activeElement)) win.box.focus({ preventScroll: true }); /* (what had it is hidden now) */ }
  focusFrom(t) { const e = t.closest?.(".win"); const w = e && this.wins.find(x => x.el === e); if (w && w !== this.active) this.activate(w); else if (w && this.ours() && !w.el.contains(document.activeElement)) this.focusIn(w); else if (!w && t.closest?.(".tk-desk > .vd")) this.activate(null); }
  // ---- the veil: the active window puts all that lies behind it a little out of focus. All veils change together, in 150 ms or
  // with the window that opens, goes or gets as large as the screen (KWin's veilfade.h)
  tune() {
    if (this.scrub) return this.parts();
    const all = [...this.wins, ...this.leaving], f = this.fade; let odd = false; for (const w of all) { const t = +(w === this.active && !w.min && !w.closing && w.mode !== "max"); if (t !== w.vt) { odd = true; w.vt = t; } }
    if (!odd) return; for (const w of all) w.v0 = w.vv; Object.assign(f, { p: 0, start: 0, t: 0, by: null }); f.stop?.(); f.stop = null; if (calm()) { f.p = 1; return this.veils(); }
    queueMicrotask(() => { if (f.p < 1) f.stop ??= run(dt => this.fading(dt)); }); this.veils();
  }
  // while the page scrolls there is as much of the veil as of the active window, and the one before keeps the rest of its own
  parts() {
    const f = this.fade, a = this.active, k = w => 1 - Math.sqrt(1 - clamp(w.k ?? 1)); f.stop?.(); f.stop = f.by = null; f.p = 1; const all = [...this.wins, ...this.leaving], there = w => !w.min && !w.closing && w.mode !== "max", on = a && there(a) ? k(a) : 0;
    for (const w of all) { w.vt = +(w === a && there(w)); const v = w === a ? on : there(w) && w.vv ? Math.min(k(w), 1 - on) : 0, none = !w.vv; if (v === w.vv) continue; w.vv = v; if (STILL) continue; led(w.veil, true, v); if (none) this.dim(w); if (w.cover) { w.cover.remove(); w.cover = null; } } this.share();
  }
  fading(dt) {
    const f = this.fade, part = w => w.morph.wide ? clamp(w.morph.mix.v) : 1 - Math.sqrt(1 - clamp(w.k ?? 1)); if (f.by && !f.by.morph.stop) { f.by = null; f.start = f.p; f.t = 0; }
    if (!f.by) { f.by = [...this.wins, ...this.leaving].reverse().find(w => w.morph.stop && !w.morph.air && w.v0 !== w.vt && (w.v0 < .01 || w.v0 > .99)); if (f.by) { f.from = part(f.by); f.to = f.by.morph.wide ? 1 : f.by.vt; f.start = f.p; } }
    if (f.by) f.p = Math.max(f.p, f.from === f.to ? 1 : f.start + (1 - f.start) * clamp((part(f.by) - f.from) / (f.to - f.from))); else { f.t += dt; const t = clamp(f.t / Math.max(1, 150 * (1 - f.start))); f.p = f.start + (1 - f.start) * (.5 - Math.cos(Math.PI * t) / 2); }
    this.veils(); if (f.p < 1) return true; f.stop = null; return false;
  }
  veils() { const { p } = this.fade; for (const w of [...this.wins, ...this.leaving]) { const up = w.vt > w.v0, v = p >= 1 ? w.vt : w.v0 + (w.vt - w.v0) * (up ? 1 - (1 - p) ** 2 : p * p); if (v === w.vv && p < 1) continue; const none = !w.vv; w.vv = v; if (STILL) continue; led(w.veil, true, v); if (none && v) this.dim(w); if (w.cover) { if (!v || p >= 1) { w.cover.remove(); w.cover = null; } else led(w.cover, true, v); } } this.share(); }
  // Firefox takes long to make a veil. There each desktop has one, which goes with whatever window is active: for another one of the
  // same size it only moves, and from one window to the next it stays as strong as it is
  share() {
    if (!STILL) return; const all = [...this.wins, ...this.leaving]; for (const vd of this.vds) {
      const here = all.filter(w => w.vd === vd), w = here.find(w => w.vt) ?? here.find(w => w.vv), e = vd.veil; if (!w) { if (e) { e.of = null; led(e, true, 0); } continue; }
      const v = vd.veil ??= veil(), z = w.under.style.zIndex; if (!e) vd.prepend(v); if (v.style.zIndex !== z) v.style.zIndex = z; if (v.of !== w) { v.of = w; v.moves(w.g); this.dim(w); } led(v, true, w.vt && !w.morph.stop && here.some(o => o !== w && o.vv) ? 1 : w.vv);
    }
  }
  // a window that comes above the active one is still under that one's veil until it has gone
  cover(was, win) { was.cover?.remove(); const v = was.cover = veil(); v.on = win; v.style.zIndex = win.el.style.zIndex; win.el.after(v); v.put(was.g, this.W, this.H, win.g); led(v, true, was.vv); }
  // what goes with the window: where it is drawn, how large, its corners, and of its bars what one sees of them
  ring(win, b = win.g, r = win.morph.radius, s = 1) {
    const m = win.morph, st = win.sh.style, set = (e, k, v) => { if (e[k] !== v) e[k] = v; }, moving = !!m.stop, f = win.g, y = moving ? m.y : f.y, sy = moving ? m.sy : 1; set(st, "transform", `translate(${b.x}px,${b.y}px)${s === 1 ? "" : ` scale(${s})`}`); set(st, "width", b.w / s + "px"); set(st, "height", b.h / s + "px"); set(st, "borderRadius", moving ? r / s + "px" : "");
    if (!STILL) [[y, y + win.head * sy], [y + (f.h - win.foot) * sy, y + f.h * sy]].forEach(([a, z], i) => { const e = win.fro[i].style, t = Math.max(a, b.y), h = Math.min(z, b.y + b.h) - t; if (i && !win.foot || h <= 0 || win.mode === "max" && !win.gone1) return set(e, "display", "none"); set(e, "display", ""); set(e, "transform", `translate(${b.x}px,${t}px)`); set(e, "width", b.w + "px"); set(e, "height", h + "px"); const up = t <= b.y + .01 ? r : 0, low = t + h >= b.y + b.h - .01 ? r : 0; set(e, "borderRadius", `${up}px ${up}px ${low}px ${low}px`); });
    if (STILL ? win.vd.veil?.of === win : win.vv || win.vt) (win.veil ?? win.vd.veil).put(b, this.W, this.H, null, this.beside(win));
  }
  dim(w) { (w.veil ?? w.vd.veil).put(w.morph.stop ? w.morph.box : w.g, this.W, this.H, null, this.beside(w)); }
  // windows that are tiled next to it stay as sharp as it is
  beside(win) { return win.mode === "normal" ? null : this.stack(win.desk).filter(w => w !== win && w.mode !== "normal" && w.mode !== "max").map(w => w.g); }
  // the window as it is drawn while it morphs: the box, how strong the blur behind it is, how much is there of it, its corners,
  // the size of its shadow, how much is new in it
  around(win, b, k, o, r, s, m) {
    const st = win.sh.style, u = win.gone1, bs = win.box.style; win.k = b ? k : 1;
    if (!b) { st.opacity = bs.opacity = bs.mixBlendMode = ""; for (const e of win.fro) e.style.opacity = win.bare ?? ""; u?.remove(); win.gone1 = win.was = null; return this.ring(win); }
    this.ring(win, b, r, s); const w = u && win.was; st.opacity = o * (w ? w.sh + (win.sharp - w.sh) * m : win.sharp); for (const e of win.fro) e.style.opacity = o * o * k * (win.bare ?? 1);
    if (u) { u.style.transform = `scale(${win.g.w / u.g.w},${win.g.h / u.g.h})`; u.style.opacity = 1 - m; bs.opacity = m; bs.mixBlendMode = "plus-lighter"; }
  }
  show(win) { if (win.min) { win.min = false; win.under.style.visibility = win.el.style.visibility = ""; win.el.inert = false; this.activate(win); this.toTask(win, true); } else this.activate(win); }
  minimize(win) { if (win.min) return; win.min = true; if (this.active === win) this.next(win); win.el.inert = true; this.tune(); this.toTask(win, false, () => { if (win.min) win.under.style.visibility = win.el.style.visibility = "hidden"; }); this.tell(); }
  // what is active when a window goes
  next(win) { const had = win.el.contains(document.activeElement), t = this.top(); this.activate(t, false); if (had && !t) this.root.focus({ preventScroll: true }); else if (had) this.focusIn(t); }
  // windows go into their icon in the panel and come out of it, and that way ends at the panel's edge. What was started somewhere
  // else on the desktop comes from there
  toTask(win, open, done, o = this.panel?.taskBox(win.app)) { if (win.desk !== this.cur) { win.morph.finish(); return done?.(); } win.morph.go(open, o, { ...this.edge(o), done }); }
  edge(o) { const p = this.panel, e = p && o && !p.away ? boxIn(p.el, this.root) : null, on = e && inside(o, e), { dock: d } = this; return { clamped: false, sideways: on && d.tall, push: on ? d.push({ bottom: e.y, top: e.y + e.h, left: e.x + e.w, right: e.x }[d.side]) : undefined }; }
  // for the page that scrolls: a window that is kept for later, of which nothing is there, and one that is t of the way out of its task
  park(win) { if (win.parked) return; win.parked = true; win.morph.finish(); this.wins = this.wins.filter(w => w !== win); if (this.active === win) this.next(win); win.vv = win.vt = 0; if (!STILL) led(win.veil, true, 0); win.under.style.visibility = win.el.style.visibility = win.box.style.contentVisibility = "hidden"; win.el.inert = true; this.tune(); this.tell(); }
  unpark(win) { if (!win.parked) return; win.parked = false; this.wins.push(win); win.box.style.contentVisibility = ""; win.under.style.visibility = win.el.style.visibility = win.min ? "hidden" : ""; win.el.inert = !!win.min; if (win.desk < 0 || !win.on.size) this.home(win); this.tell(); }
  seek(win, t) { if (win.desk !== this.cur) return win.morph.finish(); const o = this.panel.taskBox(win.app); win.morph.seek(t, o, this.edge(o)); }
  // ---- the desktop without its windows (Meta+D): each goes to the nearest corner and is gone there. What is opened or activated, or another desktop, brings them back
  peek(on = !this.peeking, win, now) {
    if (on && this.editing?.()) return this.unedit(); if (on === !!this.peeking) return; this.peeking = on; const see = (w, v) => { w.under.style.visibility = w.el.style.visibility = v ? "" : "hidden"; };
    if (on) { if (this.active) this.closeMenus(); this.panel?.leave(); this.unrun?.(); for (const w of this.stack()) { w.hid = w.el.inert = true; w.morph.fly(true, corner(w.g, this.W, this.H), () => w.hid && see(w, false)); } this.activate(null); this.root.focus({ preventScroll: true }); return; }
    for (const w of this.wins) if (w.hid) { w.hid = false; w.el.inert = w.min; if (w.min) continue; see(w, true); w.g && w.desk === this.cur && !now ? w.morph.fly(false, corner(w.g, this.W, this.H)) : w.morph.finish(); }
    this.activate(win ?? this.top()); this.tell();
  }
  // all of them into the panel (Meta+Shift+D), and those that this has put there back
  get cleared() { return !this.stack().length && this.wins.some(w => w.swept && w.min && this.isOn(w, this.cur)); }
  sweep() {
    const all = this.wins.filter(w => this.isOn(w, this.cur) && w.g).sort((a, b) => (a === this.active) - (b === this.active) || a.el.style.zIndex - b.el.style.zIndex), away = all.some(w => !w.min); if (away) this.panel?.leave();
    for (const w of all) { const was = w.swept; w.swept = away && !w.min; if (w.swept) this.minimize(w); else if (!away && was) this.show(w); } this.tell();
  }
  maximize(win) { if (this.small) return; this.activate(win); win.mode = win.mode === "max" ? "normal" : "max"; this.place(win, true); }
  // with the keys, as KWin puts them together: from half of the screen to a quarter of it or to the other half, from a quarter back to a half
  tile(win, d) {
    if (this.small) return; const M = { left: " l", right: " r", top: "t ", bottom: "b ", tl: "tl", tr: "tr", bl: "bl", br: "br" }, i = +(d === "left" || d === "right"), o = [...M[win.mode] ?? "  "], k = M[d][i], half = (o[0] === " ") !== (o[1] === " ");
    o[i] = half || o[i] === " " || o[i] === k ? k : " "; const to = Object.keys(M).find(n => M[n] === o.join("")); this.activate(win); if (to === win.mode) return; win.mode = to; this.place(win, true);
  }
  close(win, force) {
    if (win.closing || (!force && win.asks?.())) return; win.closing = true; if (this.held?.win === win) letGo(); if (this.active === win) this.closeMenus(); win.gone?.(); const m = win.morph, done = () => { this.leaving.delete(win); win.cover?.remove(); win.el.remove(); win.under.remove(); }; this.hideTip();
    this.wins = this.wins.filter(w => w !== win); this.leaving.add(win); if (this.active === win) this.next(win); win.el.inert = true; this.tune(); this.tell(); if (win.min && !m.stop) return done(); this.toTask(win, false, done);
  }
  moveTo(win, i) { this.onDesks(win, [i]); }

  // ---- by hand: title bar and edges
  grip(win) {
    const bar = win.box.querySelector(".k-titlebar"), root = this.root, box = win.box;
    // the empty parts of what lies on the bars move the window as its title does
    const HELD = "input, textarea, button, a, [tabindex]", empty = e => { if (bar.contains(e.target)) return !e.target.closest(".k-deco-button:not(.appicon)"); if (!win.body.contains(e.target)) return e.target === box; const b = boxIn(box, root), y = this.scale(e).y - b.y; if (y >= win.head && y < b.h - win.foot || !(y < win.head || win.foot)) return false; const t = e.target.closest(HELD); return !t || t === box || t.contains(win.body); };
    box.addEventListener("dblclick", e => { if (empty(e) && !e.target.closest(".appicon")) this.maximize(win); });
    // the window's menu: a right click on the title bar, or a click on the icon in it
    const off = (label, icon, more) => ({ label, icon, off: true, ...more }), sep = { sep: 1 }, desks = () => { const full = this.n >= this.most, all = this.vds.map((_, i) => i); return [{ label: "All Desktops", on: !win.on.size, do: () => this.onDesks(win, win.on.size ? [] : [this.cur]) }, sep, ...all.map(i => ({ label: this.name(i), on: win.on.has(this.vds[i]), do: () => this.flip(win, i) })), sep, ...all.map(i => ({ label: "Move to " + this.name(i), do: () => this.moveTo(win, i) })), sep, { label: "Add to New Desktop", off: full, do: () => this.flip(win, this.addDesk()) }, { label: "Move to New Desktop", off: full, do: () => this.moveTo(win, this.addDesk()) }]; };
    const menu = win.menu = (e, o) => this.menu([this.n > 1 && { label: "Desktops", icon: "virtual-desktops", late: true, sub: desks() },
      !this.small && { label: "Maximize", icon: "window-maximize", shortcut: "Meta+PgUp", on: win.mode === "max", do: () => this.maximize(win) }, { label: "Minimize", icon: "window-minimize", shortcut: "Meta+PgDown", do: () => this.minimize(win) }, layer("Keep Above Others", "window-keep-above", 1),
      { label: "More Actions", icon: "overflow-menu", sub: [{ label: "Move", icon: "transform-move", off: this.small || win.mode === "max", do: () => win.byHand() }, { label: "Resize", icon: "transform-scale", off: this.small || win.mode === "max", do: () => win.byHand(true) }, layer("Keep Below Others", "window-keep-below", -1), off("Fullscreen", "view-fullscreen", { on: false }), off("No Titlebar and Frame", "edit-none-border", { on: false }), off("Hide from Screenshots and Screen Recordings", "view-private", { on: false }), sep,
        off("Set Window Shortcut…", "configure-shortcuts"), off("Configure Special Window Settings…", "configure"), off("Configure Special Application Settings…", "configure")] }, sep, { label: "Close", icon: "window-close", shortcut: "Alt+F4", do: () => this.close(win) }], e, { ...o, own: true });
    const layer = (label, icon, k) => ({ label, icon, on: win.layer === k, do: () => win.layered(k) }); win.layered = k => { win.layer = win.layer === k ? 0 : k; this.raise(win); this.activate(this.top(), false); }; win.byHand = size => free(size ? (e, c) => pull(e, c, "se") : drag);
    bar.addEventListener("contextmenu", e => { if (empty(e)) { e.preventDefault(); menu(this.scale(e)); } });
    this.hold?.(bar, e => empty(e) && menu(this.scale(e)));
    const ic = bar.querySelector(".appicon"), tapped = () => { const b = boxIn(ic, root); menu({ x: b.x, y: b.y + b.h }, { from: b, hole: b }); };
    // one hand on one window: f(move) says what the pointer does, Escape puts all back, letting go anywhere ends it. The window goes along to another desktop
    const hold = (el, e, { move, drop, tap }) => {
      const free = el.matches(".free");
      const stop = new AbortController(), o = { signal: stop.signal }, was = { mode: win.mode, x: win.x, y: win.y, w: win.w, h: win.h }; let begun = false, last = e, raf = 0;
      el.setPointerCapture(e.pointerId); this.box = this.measure();
      const end = (back, lost) => { if (stop.signal.aborted) return; if (raf) { cancelAnimationFrame(raf); if (begun && !back) move(this.scale(last)); } stop.abort(); over(); this.held = this.box = null; if (free) el.remove(); root.classList.remove("dragging"); this.hint(null); if (!begun) return void (!back && !lost && tap?.()); if (back) { Object.assign(win, was); this.place(win, true); } else drop(lost, was); };
      const over = holds(() => end(false, true)); this.held = { win, along: () => { if (begun && win.on.size) win.on = new Set([this.vd]); this.home(win); el.setPointerCapture(e.pointerId); } };
      el.addEventListener("pointermove", ev => { if (!free && !ev.buttons && ev.pointerType === "mouse") return end(); last = ev; if (!begun) { if (Math.hypot(ev.clientX - e.clientX, ev.clientY - e.clientY) < 4) return; begun = true; this.hideTip(); root.classList.add("dragging"); } raf ||= requestAnimationFrame(() => { raf = 0; move(this.scale(last)); }); }, o);
      el.addEventListener("pointerup", ev => { last = ev; end(); }, o); for (const n of ["pointercancel", "lostpointercapture"]) el.addEventListener(n, () => end(false, true), o);
      addEventListener("scroll", () => { this.box = this.measure(); }, { ...o, passive: true });
      document.addEventListener("keydown", ev => { if (ev.key !== "Escape" && !(free && ev.key === "Enter")) return; ev.preventDefault(); ev.stopPropagation(); end(ev.key === "Escape"); }, { ...o, capture: true });
    };
    // from the menu: it goes along with the pointer until a click
    const free = f => { const c = h(`<i class="free"></i>`), stop = new AbortController(), end = () => { stop.abort(); over(); c.remove(); }, over = holds(end), o = { signal: stop.signal }; this.over.append(c); c.addEventListener("mousedown", e => e.preventDefault()); c.addEventListener("pointermove", e => { stop.abort(); over(); f(e, c); }, o); c.addEventListener("pointerup", end, o); document.addEventListener("keydown", e => { if (e.key === "Escape" || e.key === "Enter") end(); }, o); };
    const drag = (e, el) => {
      const s = this.scale(e), shut = this.shut > performance.now() - 40, a = this.area(); let dx, dy, to = null;
      hold(el, e, { tap: () => e.target.closest(".appicon") && !shut && tapped(),
        move: p => {
          const at = () => { win.x = clamp(p.x - dx, 100 - win.w, this.W - 100); win.y = clamp(p.y - dy, a.y, a.y + a.h - BAR); this.snap(win, a); };
          if (dy === undefined) { const g = win.g; dx = s.x - g.x; dy = s.y - g.y;
            // off its edge a window gets its own size back under the pointer
            if (win.mode !== "normal") { dx *= win.w / g.w; at(); win.mode = "normal"; this.place(win, true); } }
          const top = p.y < a.y + a.h / 4, low = p.y > a.y + a.h * 3 / 4; to = p.x <= a.x + 20 ? top ? "tl" : low ? "bl" : "left" : p.x >= a.x + a.w - 20 ? top ? "tr" : low ? "br" : "right" : p.y <= a.y + 5 ? "max" : null; this.hint(to); at(); this.put(win, this.geometry(win)); this.light.follow(win.el);
        },
        drop: (lost, was) => { if (to && !lost) { win.mode = to; if (was.mode === "normal") Object.assign(win, { x: was.x, y: was.y }); this.place(win, true); } else { win.x = win.g.x; win.y = win.g.y; this.settle(win); } }
      });
    };
    box.addEventListener("pointerdown", e => { if (!e.button && !this.small && empty(e)) drag(e, box); });
    const pull = (e, g, d) => {
        const s = this.scale(e), a = this.area(); let f, mates;
        hold(g, e, {
          move: p => { if (!f) { f = { ...win.g }; mates = this.mates(win, d); if (!mates) { Object.assign(win, f); win.mode = "normal"; this.look(win); } }
            const x = p.x - s.x, y = p.y - s.y, n = { ...f }, near = (v, to) => Math.abs(v - to) < 10 ? to : v;
            if (d.includes("e")) n.w = clamp(near(f.x + f.w + x, a.x + a.w) - f.x, win.minW, Math.max(win.minW, this.W - f.x)); if (d.includes("s")) n.h = clamp(near(f.y + f.h + y, a.y + a.h) - f.y, win.minH, Math.max(win.minH, a.y + a.h - f.y));
            if (d.includes("w")) { n.w = clamp(f.x + f.w - near(f.x + x, a.x), win.minW, Math.max(win.minW, f.x + f.w)); n.x = f.x + f.w - n.w; } if (d.includes("n")) { n.h = clamp(f.y + f.h - near(f.y + y, a.y), win.minH, Math.max(win.minH, f.y + f.h - a.y)); n.y = f.y + f.h - n.h; }
            for (const q in n) n[q] = dp(n[q]); if (mates) mates(n); else Object.assign(win, n); this.put(win, n); win.resized?.(); this.light.follow(win.el); },
          drop: () => { if (!mates) this.place(win); }
        });
    };
    for (const d of ["n", "e", "s", "w", "ne", "nw", "se", "sw"]) { const g = h(`<i class="edge ${d}" aria-hidden="true"></i>`); win.el.append(g); g.addEventListener("pointerdown", e => { if (e.button || win.mode === "max") return; e.preventDefault(); pull(e, g, d); }); }
  }
  look(win) { win.box.classList.remove("tiled", "maximized"); win.under.classList.remove("sq", "max"); win.morph.radius = this.R; win.sharp = 1; }
  // tiled next to each other they share an edge: what one gets the other loses
  mates(win, d) {
    if (win.mode === "normal") return null; const g = win.g, others = this.stack().filter(w => w !== win && w.mode !== "normal" && w.mode !== "max").map(w => [w, { ...w.g }]); if (!others.length) return null;
    return n => { for (const [w, o] of others) { const m = { ...o }; if (n.x + n.w !== g.x + g.w && Math.abs(o.x - g.x - g.w) < 2) { m.x = n.x + n.w; m.w = o.x + o.w - m.x; } if (n.x !== g.x && Math.abs(o.x + o.w - g.x) < 2) m.w = n.x - o.x; if (n.y + n.h !== g.y + g.h && Math.abs(o.y - g.y - g.h) < 2) { m.y = n.y + n.h; m.h = o.y + o.h - m.y; } if (n.y !== g.y && Math.abs(o.y + o.h - g.y) < 2) m.h = n.y - o.y; if (["x", "y", "w", "h"].some(k => m[k] !== w.g[k])) { this.put(w, m); w.resized?.(); } } };
  }
  // within 10 px it goes to the edge of the desktop, or of another window next to it
  snap(win, a) {
    const { x, y, w, h: hh } = win; let nx = x, ny = y, bx = 10, by = 10; const X = (d, v) => { if ((d = Math.abs(d)) < bx) { bx = d; nx = v; } }, Y = (d, v) => { if ((d = Math.abs(d)) < by) { by = d; ny = v; } };
    X(x - a.x, a.x); X(x + w - a.x - a.w, a.x + a.w - w); Y(y - a.y, a.y); Y(y + hh - a.y - a.h, a.y + a.h - hh);
    for (const o of this.stack()) { if (o === win) continue; const g = o.g, r = g.x + g.w, b = g.y + g.h; if (y <= b && g.y <= y + hh) { X(r - x, r); X(x + w - g.x, g.x - w); } if (x <= r && g.x <= x + w) { Y(b - y, b); Y(y + hh - g.y, g.y - hh); } if (nx === r || nx + w === g.x) { Y(b - y - hh, b - hh); Y(y - g.y, g.y); } if (ny === b || ny + hh === g.y) { X(r - x - w, r - w); X(x - g.x, g.x); } } win.x = nx; win.y = Math.max(ny, a.y);
  }
  // the keys of KWin that a browser and the desktop around it let through
  keyed(e) {
    const p = this.panel, w = p ? p.front : this.active, k = [e.ctrlKey && "ctrl", e.altKey && "alt", e.shiftKey && "shift", e.metaKey && "meta", e.key.toLowerCase()].filter(Boolean).join("+"), tile = d => () => w && this.tile(w, d), to = n => () => this.goto(n);
    const f = { "meta+w": () => this.overview?.(), "alt+f4": () => w ? this.close(w) : p?.popup ? p.close() : this.unrun?.(true), "alt+f3": () => w?.menu({ x: w.g.x, y: w.g.y + BAR }), "meta+pageup": () => w && this.maximize(w), "meta+pagedown": () => w && this.minimize(w), "meta+arrowleft": tile("left"), "meta+arrowright": tile("right"), "meta+arrowup": tile("top"), "meta+arrowdown": tile("bottom"), "ctrl+f1": to(0), "ctrl+f2": to(1), "ctrl+f3": to(2), "ctrl+meta+arrowleft": to(this.cur - 1), "ctrl+meta+arrowright": to(this.cur + 1), "alt+tab": () => this.other(1), "alt+shift+tab": () => this.other(-1), "meta+d": () => this.peek(), "shift+meta+d": () => this.sweep() }[k];
    if (!f) return false; e.preventDefault(); e.stopPropagation(); f(); return true;
  }
  // Alt+Tab: the window before this one; while Alt stays pressed, Tab goes on to those before it
  other(d) {
    const l = (this.turns ??= { all: this.stack(), at: !this.panel?.front && this.running?.() ? -1 : 0 }), n = l.all.length; this.closeMenus(); if (!n) return; l.at = n === 1 ? 0 : (l.at + d + 2 * n) % n; const w = l.all[l.at]; this.wins.includes(w) && this.show(w);
  }
  // what the keyboard goes to when what had it is not there any more
  refocus() { const t = this.locked ? this.locked.el : this.root.querySelector(":scope > .ov input") ?? this.menus?.at(-1)?.el ?? this.panel?.popup?.el.querySelector("input") ?? this.panel?.popup?.el ?? this.running?.()?.input; t ? t.focus({ preventScroll: true }) : this.active ? this.focusIn(this.active) : this.root.focus({ preventScroll: true }); }
  measure() { const r = this.root.getBoundingClientRect(); const cs = getComputedStyle(this.root), W = parseFloat(cs.width) || 0, H = parseFloat(cs.height) || 0; return { left: r.left, top: r.top, W: dp(W), H: dp(H), s: r.width / W || 1 }; }   // (not whole css pixels: a maximized window ends where the screen does)
  scale(e) { const r = this.box ?? this.measure(), { s } = r; return { x: (e.clientX - r.left) / s, y: (e.clientY - r.top) / s }; }
  // where the window will go: it grows there out of the window
  hint(mode) {
    if (mode === (this.hinted ?? null)) return; this.hinted = mode; const o = this.outline; if (!mode) { this.outline = null; if (o) { o.classList.add("gone"); setTimeout(() => o.remove(), 600 / (state.speed || 1)); } return; }
    const e = this.outline ??= h(`<div class="outline gone"></div>`), g = this.geometry({ mode }); Object.assign(e.style, { left: g.x + "px", top: g.y + "px", width: g.w + "px", height: g.h + "px" }); if (!o) { this.vd.append(e); void e.offsetWidth; e.classList.remove("gone"); }
  }

  // ---- menus: grow from the click, stay in their room, arrow keys, submenus. items: { icon, label, shortcut, do, sub, off, on (a box), radio, sep, head, el (a row of its own), open (told when its sub is shown, gives what ends that) }
  menu(items, at, { hole, from, keep, on, own, room, late, lit, cls = "" } = {}) {
    at.preventDefault?.(); at.stopPropagation?.(); this.closeMenus(); if (!keep) this.panel?.leave(); this.tip?.();
    const p = at.clientX !== undefined ? (at.clientX || at.clientY ? (q => ({ x: q.x + (cls ? 0 : dp(1)), y: q.y }))(this.scale(at)) : (b => ({ x: b.x + b.w / 2, y: b.y + b.h / 2 }))(boxIn(at.target, this.root))) : at;
    const was = document.activeElement; this.back = this.panel?.el.contains(was) && !was.matches(":focus-visible") ? null : was;   /* (what was only clicked in the panel does not have the keyboard) */ this.menus = []; this.menuCls = cls; this.menuOwn = own; this.menuRoom = own || !this.panel ? { x: 0, y: 0, w: this.W, h: this.H } : room ?? this.area(); this.menuLate = late;   /* KWin keeps those of the others off the panel, its own it only keeps on the screen */  this.menuRight = at.right; this.menuKeep = keep; this.menuOf = on; on?.classList.add("open"); this.menuLit = lit; lit?.classList.add("lit");   /* (a task is as if it was hovered) */ this.popMenu(items, p.x, p.y, from ?? { x: p.x - 12, y: p.y - 12, w: 24, h: 24 }, hole);
  }
  // beside: the entry a submenu belongs to, where it will be when its menu has grown
  popMenu(items, x, y, origin, hole, level = 0, beside) {
    while (this.menus.length > level) this.dropMenu();
    const el = h(`<div class="k-menu ctx ${this.menuCls}${this.menuOwn ? " own" : ""}" role="menu" tabindex="-1"></div>`), checks = items.some(i => i && (i.on ?? i.radio) !== undefined), icons = items.some(i => i && i.icon); items = items.filter(Boolean);
    for (const it of items) {
      if (it.sep) { el.append(h(`<div class="k-menu-separator"></div>`)); continue; } if (it.head) { el.append(h(`<div class="k-menu-head">${it.head}</div>`)); continue; } if (it.el) { el.append(it.el); continue; }
      const box = it.on ?? it.radio, r = h(`<div class="k-menuitem ${it.off ? "disabled" : ""}" role="menuitem${box === undefined ? "" : it.radio === undefined ? "checkbox" : "radio"}" tabindex="-1">${checks ? `<span class="mark ${box === undefined ? "none" : it.radio === undefined ? "" : "radio"} ${box ? "on" : ""}"></span>` : ""}${icons ? icon(it.icon ?? "none", 16) : ""}<span class="ellipsis">${esc(it.label)}</span>${it.shortcut ? `<span class="shortcut">${it.shortcut}</span>` : ""}${it.sub ? `<span class="submenu-arrow"></span>` : ""}</div>`);
      if (it.off) r.setAttribute("aria-disabled", true); if (box !== undefined) r.setAttribute("aria-checked", !!box);
      const sub = k => { if (it.off) return; if (r.classList.contains("open") && this.menus[level + 1]) { if (k) this.menus[level + 1].el.querySelector(".k-menuitem:not(.disabled)")?.focus(); return; } this.popMenu(it.sub, 0, 0, null, null, level + 1, { x: el.offsetLeft, y: el.offsetTop + r.offsetTop - 1 - el.scrollTop, w: el.offsetWidth, h: r.offsetHeight + 2, late: it.late }); this.menus[level + 1].shut = it.open?.(); r.classList.add("open"); if (k) this.menus[level + 1].el.querySelector(".k-menuitem:not(.disabled)")?.focus(); };
      const pick = k => { if (it.off) return; if (it.sub) return sub(k); this.closeMenus(); it.do?.(); };
      r.addEventListener("click", () => pick()); r.addEventListener("pointerup", e => e.button === 2 && this.hover === r && pick());   // (also pressed, moved here and let go)
      // a menu that comes up under a pointer that does not move has not been pointed at
      const over = e => { if (e.pointerType === "touch" || this.hover === r || (this.px && e.clientX === this.px[0] && e.clientY === this.px[1])) return; this.px = null; this.hover = r; clearTimeout(this.subT); r.focus({ preventScroll: true });
        this.subT = setTimeout(() => { if (!this.menus.length || this.hover !== r) return; if (it.sub) sub(); else while (this.menus.length > level + 1) this.dropMenu(); }, 140); };
      r.addEventListener("pointerenter", over); r.addEventListener("pointermove", over); r.addEventListener("pointerleave", e => { if (this.hover === r) this.hover = null; if (e.pointerType !== "touch" && document.activeElement === r) el.focus({ preventScroll: true }); }); r.pick = pick; r.isSub = !!it.sub; el.append(r);
    }
    el.addEventListener("keydown", e => { const all = [...el.querySelectorAll(".k-menuitem:not(.disabled)")], i = all.indexOf(document.activeElement), go = n => all[(n + all.length) % all.length]?.focus(), up = () => { const o = this.menus.at(-2).el.querySelector(".open"); this.dropMenu(); o?.focus(); };
      const f = { ArrowDown: () => go(i + 1), ArrowUp: () => go(i < 0 ? -1 : i - 1), Home: () => go(0), End: () => go(-1), Enter: () => all[i]?.pick(true), " ": () => all[i]?.pick(true), ArrowRight: () => all[i]?.isSub && all[i].pick(true), ArrowLeft: () => level && up(), Escape: () => this.menus.length > 1 ? up() : this.closeMenus(), Tab: () => this.closeMenus() }[e.key] ?? (e.key.length === 1 && !e.ctrlKey && !e.metaKey && (() => [...all.slice(i + 1), ...all.slice(0, i + 1)].find(r => r.textContent.toLowerCase().startsWith(e.key.toLowerCase()))?.focus()));
      if (f) { if (e.key !== "Tab") e.preventDefault(); e.stopPropagation(); f(); } });
    // a submenu goes when the pointer has been outside for a second
    el.addEventListener("pointerenter", () => clearTimeout(this.outT)); el.addEventListener("pointerleave", e => { clearTimeout(this.outT); if (e.pointerType !== "touch") this.outT = setTimeout(() => { if (this.menus.length < 2) return; const own = this.menus.some(m => m.el.contains(document.activeElement)); while (this.menus.length > 1) this.dropMenu(); if (own) this.menus[0].el.focus({ preventScroll: true }); }, 900); });
    el.addEventListener("contextmenu", e => { e.preventDefault(); e.stopPropagation(); }); this.over.append(el);
    // as wide as Qt makes it: the longest entry, and next to it the longest shortcut at the size of the labels
    if (!this.menuCls) { let a = 0, b = 0; for (const r of el.querySelectorAll(".k-menuitem")) { const k = r.querySelector(".shortcut"), t = r.querySelector(".ellipsis"); a = Math.max(a, Math.round(wide(t) + .25) + (k ? 16 : 0) + (r.isSub ? 18 : 0)); if (k) { b = Math.max(b, Math.round(wide(k) * 13 / 12)); k.style.width = dp(Math.ceil(wide(k)) - .34) + "px"; } } el.style.width = Math.max(152, a + b + 34 + (checks + icons) * 24, ...items.map(it => it.el ? it.el.offsetWidth + 14 : 0)) + "px"; }
    const w = el.offsetWidth, hh = el.offsetHeight; snap(el, { w }); if (x < 0) x = -x - w;   // (its right edge)
    const o = this.menuRoom, R = o.x + o.w, B = o.y + o.h, put = (l, t) => { t = clamp(t, o.y, Math.max(o.y, B - hh)); l = l < R - w ? Math.max(o.x, l) - (this.menuOwn ? .01 : 0) : Math.max(o.x, R - w); Object.assign(el.style, { left: dp(l) + "px", width: dp(l + w) - dp(l) + "px", top: dp(t) + "px", height: dp(t + hh) - dp(t) + "px" }); }; if (beside) { const b = beside, left = b.x + b.w - 1 + w > R && b.x + 1 - w >= o.x; const c = 2 / 3, d = this.menuOwn ? -c : c; put(left ? b.x + 1 - d - w : b.x + b.w - 1 + d, b.y - (b.late || this.menuLate ? 0 : this.menuCls ? 7 * c : 9 * c))   /* (late: KWin fills that menu only when it opens, so Qt does not know its first entry) */; origin = this.menuCls ? { x: left ? b.x : b.x + b.w - 24, y: b.y, w: 24, h: b.h } : b; } else put(x + w > R && this.menuRight ? this.menuRight - w : x, !this.menuOwn && !this.menuCls && y + hh > this.H && y - hh > 0 ? y - hh : y);
    const m = { el, morph: new Morph(el, this.root, { around: (b, k) => m.veil && led(m.veil, b, k) }) }; this.menus.push(m); m.origin = origin;
    // the panel stays as it is while something is opened from it; the menus of a popup have a veil over that, but not over their button
    if (!level) { m.veil = veil({ hole: hole ?? (this.menuKeep && this.menuOf ? boxIn(this.menuOf, this.root) : undefined) }); m.held = !this.menuKeep && inside(origin, boxIn(this.panel.el, this.root)); m.held ? this.below.append(m.veil) : el.before(m.veil); m.veil.put({ x: parseFloat(el.style.left), y: parseFloat(el.style.top), w, h: hh }, this.W, this.H); }
    still(el, this); m.morph.go(true, m.origin); if (!level) el.focus({ preventScroll: true }); this.light.follow();
  }
  dropMenu(now) { const m = this.menus.pop(); if (!m) return; m.shut?.(); if (m.held) this.panel.hide?.(); const done = () => { m.el.remove(); m.veil?.remove(); }; if (now) return m.morph.finish(), done(); m.el.querySelector(":focus:not(.k-menu)")?.classList.add("open"); m.el.inert = true; m.morph.go(false, m.origin, { done }); this.menus.at(-1)?.el.querySelectorAll(".open").forEach(o => o.classList.remove("open")); }
  closeMenus(now) { clearTimeout(this.subT); clearTimeout(this.outT); if (!this.menus?.length) return; this.menuOf?.classList.remove("open"); this.menuOf = null; this.menuLit?.classList.remove("lit"); this.menuLit = null; this.shut = performance.now(); const inside = this.menus.some(m => m.el.contains(document.activeElement)); while (this.menus.length) this.dropMenu(now); if (inside) this.back?.isConnected ? this.back.focus({ preventScroll: true }) : this.refocus(); this.back = null; this.light.follow(); }
}
