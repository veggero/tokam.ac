// The panel and what opens from it: launcher, pager, tasks, clipboard, volume, networks, notifications, calendar.
import { STILL, still, refrost } from "./frost.js";
import { state, on, wallOf, thumbUrl, reset, calm } from "./state.js";
import { Morph, Spring, SPRING, run, mix } from "./motion.js";
import { h, icon, esc, act, tb, veil, led, boxIn, dp, snap } from "./kit.js";
import { paint } from "./surface.js";
import { calendar, kickoff, level, pswitch, menu, keep } from "./popups.js"; export { pswitch };
import { tray, seed } from "./tray.js";
import { whole, says, tool } from "./app.js";
import { tips, seat } from "./tips.js";
import { panelMenu } from "./menus.js";
import { reorder, slide } from "./reorder.js";
import { runner } from "./runner.js";
import * as fs from "./files.js";
export const clockText = (d = new Date()) => [d.toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit" }).replace(" ", "\u202f"), d.toLocaleDateString("en-US", { month: "numeric", day: "numeric", year: "2-digit" })];
const SET = `<i class="set" aria-hidden="true"></i>`;   // the accent fill of what is active or open, which fades
export const PEEK = ["Peek at Desktop\nTemporarily shows the desktop by moving windows away", "Stop Peeking at Desktop\nMoves windows back to their original positions", "Restore Windows\nRestores the previously minimized windows"];

// the files somebody has used lately: how many minutes ago, or at what time yesterday
const USED = [["/Documents/Trip to Genoa.txt", 12], ["/Pictures/Clouds.png", 47], ["/Documents/Notes.txt", 130], ["/Desktop/Shopping.txt", 21, 14], ["/Pictures/Forest path.png", 18, 52], ["/Documents/Recipes/Focaccia.txt", 11, 35]];
export class Panel {
  constructor(desk, { pinned = ["files", "settings", "editor"] } = {}) {
    this.desk = desk; desk.panel = this; this.fresh(pinned);
    const el = this.el = h(`<div class="p-panel p-surface bottom floating" role="toolbar" aria-label="Panel"><div class="applets">
      <span class="p-applet p-kickoff">${icon("start-here-kde-symbolic", 32)}</span><span class="p-applet p-pager"></span><span class="p-tasks"></span><span class="spacer"></span>
      <span class="p-applet p-tray"></span><span class="p-applet p-clock"><span class="time"></span><span class="date"></span></span><span class="p-applet p-showdesktop">${icon("user-desktop-symbolic", 22)}${SET}</span></div></div>`);
    desk.root.insertBefore(el, desk.over); new ResizeObserver(() => requestAnimationFrame(() => { still(el, desk, true); this.length(); })).observe(el); const q = s => el.querySelector(s);
    act(q(".p-kickoff"), "Schede", () => this.toggle("kickoff", q(".p-kickoff")));
    act(q(".p-clock"), "Calendar", () => this.toggle("calendar", q(".p-clock"))); act(q(".p-showdesktop"), "Peek at Desktop", () => desk.cleared ? desk.sweep() : desk.peek());
    this.tray = {}; for (const [k, n] of [["notes", "Notifications"], ["clipboard", "Clipboard"], ["volume", "Audio Volume"], ["network", "Networks"], ["hidden", "Status and Notifications"]]) { const b = this.tray[k] = act(h(`<span class="item ${k === "hidden" ? "arrow" : ""}" data-k="${k}">${k === "hidden" ? icon("arrow-up-symbolic", 22) + icon("arrow-down-symbolic", 22) : `<k-icon size="22" name="klipper-symbolic"></k-icon>` + (k === "notes" ? icon("notifications-disabled", 22) : "")}</span>`), n, () => this.toggle(k, b)); q(".p-tray").append(b); }
    q(".p-kickoff").dataset.tip = "Schede\nLauncher with applications in tabs, without scrolling"; q(".p-clock").dataset.tip = "";
    const { dock } = desk, tick = this.tick = () => { const [t, d] = clockText(), { apart } = dock.sizes; q(".time").textContent = apart ? t.replace(/[:\s]/g, "\n") : t; q(".date").textContent = d; const c = q(".p-clock"); c.style.width = c.style.marginInlineEnd = ""; if (c.offsetWidth && !desk.small && !(dock.tall && !dock.plain)) { /* (always as wide as with an hour of two digits; it begins on a whole pixel) */ const { time } = dock.sizes, w = parseFloat(getComputedStyle(c).width) + (t.length > 7 ? 0 : .606 * time); c.style.width = w + "px"; c.style.marginInlineEnd = 2 + Math.ceil(w - .1) - w + "px"; } };
    for (const c of el.querySelectorAll(".p-kickoff, .p-tray .item, .p-clock")) c.append(h(SET));
    this.fl = { v: 1, to: 1 }; this.slid = new Spring(0, .001); this.tasks = q(".p-tasks"); this.dress(); setInterval(tick, 5000); document.fonts.ready.then(tick); this.watch(); desk.changed.add(() => this.draw()); this.tray.hidden.dataset.tip = "\nShow hidden icons"; this.draw(); this.status(); this.hideTip = desk.tip = tips(this); runner(this);
    const pin = t => this.pinned.includes(t.dataset.app); reorder(desk, el, { item: ".p-task", at: [4, 0], group: t => [...this.tasks.children].filter(o => !o.leaving && pin(o) === pin(t)), order: all => { const ids = all.map(t => t.dataset.app); pin(all[0]) ? this.pinned = [...ids, ...this.pinned.filter(a => !ids.includes(a))] : this.order = ids; this.draw(); } });
    const ctx = e => panelMenu(this, e); el.addEventListener("contextmenu", ctx); desk.hold?.(el, ctx); desk.hold?.(q(".p-tray"), ctx, 600);
    el.addEventListener("click", e => e.detail && el.contains(document.activeElement) && this.back());   // (a click on the panel leaves the keyboard where it is)
    el.addEventListener("wheel", e => this.wheel(e), { passive: false }); el.addEventListener("mousedown", e => { if (e.button === 1) e.preventDefault(); }); el.addEventListener("auxclick", e => { if (e.button !== 1) return; const a = e.target.closest(".p-task")?.dataset.app; if (a) desk.open(a); else if (this.tray.volume.contains(e.target)) this.mute(); else if (this.tray.notes.contains(e.target)) { this.quiet = !this.quiet; this.status(); this.popup?.redraw?.(); } else if (this.tray.network.contains(e.target)) { this.net.plane = !this.net.plane; this.wifi(!this.net.plane); this.popup?.redraw?.(); } });
    // (a window can have the keyboard next to one that is pinned)
    for (const n of ["focusin", "focusout"]) desk.root.addEventListener(n, () => [this.popup, desk.running?.()].some(p => p?.pinned) && requestAnimationFrame(() => this.draw()));
    // a press anywhere else closes what is open, unless it is pinned
    document.addEventListener("pointerdown", e => { if (this.popup && !this.popup.pinned && !this.popup.el.contains(e.target) && !this.el.contains(e.target) && !e.target.closest?.(".k-menu")) this.close(); }, true);
  }
  // as it is after starting the computer
  fresh(pinned = ["files", "settings", "editor"]) {
    clearTimeout(this.netT); this.pinned = pinned; this.order = []; this.unread = 0; this.used = []; this.usedAt = new WeakMap();
    this.recent = USED.map(([p, t, m]) => { const n = fs.node(p); this.usedAt.set(n, m === undefined ? Date.now() - t * 6e4 : new Date().setHours(t - 24, m)); return n; }); this.favs = [...this.desk.favs ?? Object.keys(this.desk.apps)]; Object.assign(this, seed()); this.shade();
    this.sound = { out: "speakers", up: false, dev: { speakers: ["Speakers", "audio-speakers-symbolic", [65, false]], headphones: ["Headphones", "audio-headphones-symbolic", [40, false]] }, mic: [80, false], notes: [100, false] };
    this.net = { wifi: true, plane: false, at: "Home", busy: null, list: [["Home", 100, 100], ["Office", 100, 80], ["Library", 80, 62], ["Café", 60, 41]] };   // [name, bars, strength]
    this.notes = []; this.quiet = false; this.clips = ["Dinner on Friday at 8", "nora.vale@example.org", "Via Garibaldi 14, Turin"]; if (this.tray) this.status();
  }
  task(app) { return [...this.tasks.children].find(t => t.dataset.app === app && !t.leaving); }
  taskBox(app) { const t = this.task(app) ?? this.el.querySelector(".p-kickoff"), b = t && this.desk.dock.at(t); if (b && !this.desk.dock.tall) b.w = Math.max(b.w, 40); if (b && this.desk.dock.tall) b.h = Math.max(b.h, 40); return b; }
  // it makes room for a new task and closes the gap of one that goes
  grow(t, open) { const w = this.desk.dock.tall ? t.offsetHeight : t.offsetWidth, k = [{ inlineSize: 0, marginInline: 0, opacity: 0 }, { inlineSize: w + "px", opacity: 1 }]; return calm() || !w ? Promise.resolve() : t.animate(open ? k : k.reverse(), { duration: open ? 240 : 160, easing: SPRING, fill: open ? "none" : "forwards" }).finished.catch(() => {}); }
  // at its place and as large as it is to be, and what goes by that
  dress() {
    const { desk, el } = this, { dock } = desk, { room: r } = dock, note = (k, v) => desk.root.style.setProperty("--note-" + k, v + "px"); dock.shape(el); dock.slide(el, this.slid.v);
    note("b", desk.H - r.y - r.h + 36); this.tick(); this.length();
    // notifications come at the end of a panel that lies, at the screen's edge with one that stands
    const { box: b } = dock, end = dock.tall ? r.x + r.w - 36 : b.w < 352 ? b.x + b.w / 2 + 176 : b.x + b.w - 36; note("r", Math.max(36, desk.W - Math.max(388, end))); this.pager(); still(el, desk, true); }
  // how long its contents are, when it is as long as they are
  length() { const { desk, el } = this, { dock } = desk; if (!dock.o.width) return dock.long = undefined; if (this.fl.v !== this.fl.to) return; dock.long = (dock.tall ? el.offsetHeight : el.offsetWidth) - 2 * dock.m * (1 - this.fl.v); const b = dock.box; el.style.setProperty("--at", dock.tall ? b.y : b.x); }
  // with these windows: down at the edge while one is near it, and solid. One that hides stays as it is
  state(wins) { const { desk } = this, { o } = desk.dock, beside = !desk.editing?.() && wins.some(w => { return desk.dock.meets(w.goal ?? w.g); }); return { float: +!(beside && !o.vis || desk.small || o.float < 2), solid: o.clear ? o.clear === 1 : beside }; }
  get beside() { const { desk } = this; return desk.wins.filter(w => w.desk === desk.cur && !w.min && !w.hid && !w.closing && (w.goal ?? w.g)); }
  // ---- one that hides goes past the screen's edge, by as much as its window is thick, once nothing needs it for a while; the pointer at the edge gets it back
  get needed() { const { desk, popup, over } = this, { vis } = desk.dock.o; return !vis || vis === 3 || over || !!popup || !!desk.editing?.() || desk.menus?.some(m => m.held) || this.el.matches(":has(:focus-visible)") || vis === 2 && !desk.editing?.() && !this.beside.some(w => desk.dock.meets(w.goal ?? w.g, -1)); }
  get away() { return this.slid.v === 1; }
  hide(now) {
    const { desk, slid, el } = this, { dock } = desk, to = +!this.needed, go = () => { this.hideT = 0; if (+!this.needed !== to) return; const done = () => { slid.rest(); dock.slide(el, slid.v); }; this.stopSlide?.(); slid.aim(to, to ? 160 : 240); if (now || calm()) return done(); el.style.visibility = ""; this.stopSlide = run(dt => { slid.step(dt); if (slid.still) return done(), false; dock.slide(el, slid.v); return true; }); };
    if (to === slid.to) { clearTimeout(this.hideT); this.hideT = 0; } else if (!to || now) { clearTimeout(this.hideT); go(); } else this.hideT ||= setTimeout(go, dock.o.delay); }
  // where the pointer is: on the panel, or at its edge. (On a real screen it stops there, here it may go a bit further.) The edge glows as it comes near
  // What the pointer holds does not call it, nor keep it, unless that can be dropped here (KWin's screen edges)
  watch() { const { desk } = this, { dock } = desk, glow = h(`<i class="p-glow" hidden></i>`); desk.over.append(glow); let here = false, mine = false; const f = e => { const { o } = dock; if (e.type === "pointerdown") mine = this.el.contains(e.target); if (!o.vis || o.vis === 3) { glow.hidden = true; return this.over = false; } const p = desk.scale(e), b = dock.box, along = dock.tall ? p.y >= b.y && p.y < b.y + b.h : p.x >= b.x && p.x < b.x + b.w, deep = { bottom: desk.H - p.y, top: p.y, left: p.x, right: desk.W - p.x }[dock.side], held = e.pointerType === "mouse" && e.buttons && !mine && !desk.over.querySelector(".held, .carried, .x-ghost"), over = !held && along && deep > -80 && (deep >= 0 || here) && deep <= (this.slid.to ? (o.touch ? e.pointerType === "touch" ? 16 : 2 : -1e3) : dock.thick); here = p.x >= 0 && p.y >= 0 && p.x <= desk.W && p.y <= desk.H || over; const g = here && !held && !over && this.away && o.touch && e.pointerType === "mouse" ? Math.max(0, 1 - Math.max(0, deep) / 40) : 0; glow.hidden = !g; glow.dataset.side = dock.side; glow.style.opacity = g; if (over !== this.over) { this.over = over; this.hide(); } };
    for (const n of ["pointermove", "pointerdown"]) document.addEventListener(n, f, { passive: true, capture: true }); document.documentElement.addEventListener("pointerleave", f); }
  // a floating panel goes down to the edge while a window is near it
  near(now) {
    if (this.desk.hush) return;
    this.pagT ||= setTimeout(() => this.pager(), 60); refrost(this.desk); this.hide(now);
    const { desk } = this, { float: to, solid } = this.state(this.beside); desk.root.classList.toggle("solid", solid); desk.root.classList.toggle("docked", !to); if (to === this.fl.to) return;
    // (as panelview.cpp does it: slow first when it goes down, slow at last when it comes up or changes its mind)
    const fl = this.fl, from = fl.v, down = from === 1 && !to, put = v => { fl.v = v; this.el.style.setProperty("--fl", v.toFixed(4)); this.el.classList.toggle("defloated", !v); }; fl.to = to; this.stopFl?.(); if (now || calm()) return put(to);
    let t = 0; this.stopFl = run(dt => { t = Math.min(1, t + dt / 200); put(t === 1 ? to : mix(from, to, down ? t ** 3 : 1 - (1 - t) ** 3)); return t < 1; });
  }
  // the small windows in the pager, which go along while one is moved
  pager() {
    const { desk } = this, el = this.el.querySelector(".p-pager"), names = desk.vds.map((_, i) => desk.name(i)); clearTimeout(this.pagT); this.pagT = 0;
    if (el.names !== names.join("\n")) { el.names = names.join("\n"); el.hidden = desk.n < 2; el.replaceChildren(...names.map((n, i) => { const d = act(h(`<span class="desk"></span>`), n, () => desk.goto(i)); d.dataset.tip = n; return d; })); }
    [...el.children].forEach((d, i) => { d.classList.toggle("current", i === desk.cur); const ws = desk.wins.filter(w => desk.isOn(w, i) && !w.min && w.g).sort((a, b) => a.el.style.zIndex - b.el.style.zIndex); while (d.childElementCount > ws.length) d.lastChild.remove(); while (d.childElementCount < ws.length) d.append(h(`<i class="win"></i>`));
      const r = (v, k) => Math.round(v * k) + "px", { dock } = desk, s = dock.sizes, [kx, ky] = dock.plain ? [59 / desk.W, 38 / desk.H] : dock.tall ? [(s.inner - 1) / desk.W, s.desk / desk.H] : [s.desk / desk.W, s.inner / desk.H]; ws.forEach((w, n) => { const { g } = w, e = d.children[n], m = `left:${r(g.x, kx)};top:${r(g.y, ky)};width:${r(g.w, kx)};height:${r(g.h, ky)}`; if (e.m !== m) e.style.cssText = e.m = m; e.classList.toggle("on", w === this.front); }); });
  }
  // the window with the keyboard: a popup takes it away
  get front() { return [this.popup, this.desk.running?.()].some(p => p && (!p.pinned || p.el.contains(document.activeElement))) ? null : this.desk.active; }
  draw() {
    if (this.desk.hush) return; const { desk } = this; for (const w of desk.wins) { const n = w.node?.(); if (n && !n.kids && w.seen !== n) { w.seen = n; this.usedAt.set(n, Date.now()); this.recent = [n, ...this.recent.filter(x => x !== n)].slice(0, 8); } } const here = desk.wins.filter(w => w.desk === desk.cur), rank = a => (this.order.indexOf(a) + 1 || 99), open = [...new Set(here.map(w => w.app))].sort((a, b) => rank(a) - rank(b)), every = [...this.pinned, ...open.filter(a => !this.pinned.includes(a))], apps = desk.small ? every.sort((a, b) => (b === desk.active?.app) - (a === desk.active?.app) || open.includes(b) - open.includes(a)).slice(0, (desk.W - (desk.n > 1 && desk.W >= 480 ? 258 + 44 * desk.n : 236)) / 44 | 0) : every;
    for (const t of [...this.tasks.children]) if (!t.leaving && !apps.includes(t.dataset.app)) { t.leaving = t.inert = true; this.grow(t, false).then(() => t.remove()); }
    for (const a of apps) {
      let t = this.task(a);
      if (!t) { t = act(h(`<span class="p-task" data-app="${a}">${icon(desk.apps[a].icon, 32).replace(">", ` art="${devicePixelRatio > 1.1 ? 48 : 32}">`)}${SET}<i class="cut"></i></span>`), "", () => this.press(a)); this.tasks.append(t); desk.dock.dress(t); if (this.drawn) this.grow(t, true); }
      const wins = here.filter(w => w.app === a), act2 = wins.includes(this.front) && !desk.active.min; if (!t.has && wins.length) this.hideTip?.again(t); t.has = wins.length > 0;
      t.classList.toggle("running", wins.some(w => !w.min)); t.classList.toggle("minimized", wins.length > 0 && wins.every(w => w.min)); t.classList.toggle("active", act2); t.classList.toggle("group", wins.length > 1); t.classList.toggle("loose", !desk.small && a !== apps[0] && a === apps.find(x => !this.pinned.includes(x)));
      t.setAttribute("aria-label", desk.apps[a].name + (act2 ? ", active" : wins.length ? ", running" : ""));
    }
    // (one that is not pinned any more goes to the others)
    const now = [...this.tasks.children].filter(t => !t.leaving); if (!desk.small && apps.some((a, i) => a !== now[i].dataset.app)) slide(now, () => this.tasks.append(...apps.map(a => this.task(a))));
    if (desk.dock.shape(this.el)) this.dress(); this.near(!this.drawn); this.drawn = true;
    const b = this.el.querySelector(".p-showdesktop"), s = PEEK[desk.cleared ? 2 : +!!desk.peeking]; if (b.dataset.tip !== s) { b.dataset.tip = s; b.classList.toggle("on", s !== PEEK[0]); b.setAttribute("aria-label", s.split("\n")[0]); this.hideTip?.anew(b); }
    this.pager();
  }
  press(app) {
    const { desk } = this; this.hideTip?.(); this.leave(); const all = desk.wins.filter(w => w.app === app && w.desk === desk.cur), w = all.find(w => w === desk.active);
    if (!all.length) return desk.open(app); if (all.length > 1) return desk.show(all.sort((a, b) => a.el.style.zIndex - b.el.style.zIndex)[0]);
    w && !w.min ? desk.minimize(w) : desk.show(all[0]);
  }
  // the wheel on the volume changes it, by five; on the pager it goes to the next desktop
  wheel(e) { const { desk } = this, v = this.tray.volume.contains(e.target), n = (this.turned = (this.turned ?? 0) + e.deltaY * (e.deltaMode ? 40 : 1)) / 100 | 0; if (!v && !e.target.closest(".p-pager")) return; e.preventDefault(); if (!n) return; this.turned = 0; if (!v) return desk.goto(desk.cur + n);
    const s = this.sound, d = s.dev[s.out][2]; d[0] = Math.max(0, Math.min(s.up ? 150 : 100, d[0] - 5 * n)); d[1] = false; this.told(); }
  told() { const s = this.sound, d = s.dev[s.out][2]; this.status(); this.popup?.redraw?.(); this.osd(`audio-volume-${level(d)}`, d[1] ? "Audio Muted" : d[0], s.up ? 150 : 100); }
  // what changed, large, for a moment
  osd(i, v, max = 100) { const { desk } = this, t = { duration: calm() ? 0 : 120 }; let el = this.said; if (!el) { el = this.said = h(`<div class="p-popup p-surface pp osd" role="status"></div>`); desk.over.append(el); el.animate({ opacity: [0, 1] }, t); } const num = typeof v === "number"; el.classList.toggle("num", num);
    el.innerHTML = icon(i, 32) + (num ? `<div class="progress" style="--p:${v / max * 100}%"></div><b class="${v > 125 ? "neg" : v > 100 ? "neu" : ""}">${v}%</b>` : `<b>${v}</b>`); el.fr = null; const a = desk.area(); el.style.left = dp(a.x + (a.w - (num ? 309.33 : 284)) / 2) + "px"; el.style.top = a.y + Math.round((a.h - 34) * 2 / 3) + "px"; still(el, desk);
    clearTimeout(this.saidT); this.saidT = setTimeout(() => { this.said = null; el.animate({ opacity: [1, 0] }, { ...t, duration: t.duration * 2 / 3, fill: "forwards" }).finished.then(() => el.remove(), () => el.remove()); }, 1800); }
  // a screen that is less bright, and warmer at night
  shade() { const v = Math.max(0, (70 - this.light) / 70 * .55), { night, desk } = this; if (!v && !night && !this.dim) return; this.dim ??= desk.root.appendChild(h(`<i class="shade" aria-hidden="true"></i>`)); this.dim.style.background = `linear-gradient(rgb(255 130 20 / ${night ? .14 : 0}) 0 0), rgb(0 0 0 / ${v.toFixed(3)})`; }
  mute() { const d = this.sound.dev[this.sound.out][2]; d[1] = !d[1]; this.told(); }
  raise(v) { this.sound.up = v; if (!v) for (const d of Object.values(this.sound.dev)) d[2][0] = Math.min(100, d[2][0]); this.status(); }
  // switched on, it goes back to the network it knows
  wifi(v) { const n = this.net; n.wifi = v; if (!v) { clearTimeout(this.netT); n.at = n.busy = null; } else this.join("Home", true); this.status(); }
  join(name, hush) { const n = this.net; clearTimeout(this.netT); n.busy = name; this.netT = setTimeout(() => { if (n.busy !== name) return; n.busy = null; n.at = name; this.status(); this.popup?.redraw?.(); if (!hush) this.note({ app: "Network Management", icon: "network-wireless-100", title: name, text: `Connection '${name}' activated.` }); }, 1100); }
  status() {
    const s = this.sound, d = s.dev[s.out], [v, m] = d[2], n = this.net, set = (k, i) => this.tray[k].firstElementChild.setAttribute("name", i);
    set("clipboard", "klipper-symbolic"); set("volume", `audio-volume-${level(d[2])}`);
    set("network", n.busy ? "network-wireless-acquiring" : n.wifi && n.at ? `network-wireless-connected-${n.list.find(l => l[0] === n.at)[1]}` : "network-wireless-disconnected"); set("notes", this.unread ? "notification-active" : "notifications");
    // it rings once somebody has missed something
    const bell = this.tray.notes, rings = this.unread > 0; bell.classList.toggle("quiet", this.quiet); if (rings && !this.rings && !this.quiet && !calm()) bell.firstElementChild.animate([[0, 0], [30, .25], [-30, .75], [0, 1]].map(([d, offset]) => ({ rotate: d + "deg", offset, easing: "cubic-bezier(.455,.03,.515,.955)" })), 800); this.rings = rings;
    const tip = (k, ...v) => { const e = this.tray[k], says = v.join("\n"); if (e.dataset.tip === says) return; e.dataset.tip = says; this.hideTip?.anew(e); }, un = this.unread;
    tip("clipboard", "Clipboard Contents", this.clips[0] ?? "Clipboard is empty"); tip("volume", m ? "Audio Muted" : `Volume at ${v}%`, "Built-in Audio Analog Stereo", m ? "Middle-click to unmute" : "Middle-click to mute all audio", "Scroll to adjust volume");
    tip("network", "Networks", ...n.plane ? ["Middle-click to turn off Airplane Mode"] : [n.busy ? `Wi-Fi: Connecting to ${n.busy}` : n.at && `Wi-Fi: Connected to ${n.at}`, "Middle-click to turn on Airplane Mode"].filter(Boolean));
    tip("notes", "Notifications", ...un ? [`${un} unread notification${un > 1 ? "s" : ""}`] : this.quiet ? [] : ["No unread notifications"], this.quiet ? "Do not disturb mode active; middle-click to exit" : "Middle-click to enter do not disturb mode"); this.el.dispatchEvent(new Event("status"));
  }

  // ---- popups: they grow out of what opens them; the panel stays sharp over the veil
  toggle(k, from) { this.hideTip?.(); this.desk.closeMenus(); const at = this.tray[k] && k, p = this.popup, c = this.going; if (at) k = "tray";
    if (p?.k === k) return at && p.at !== at ? p.go(at) : this.close(); this.close();
    if (c?.k !== k || c.at !== (at || undefined) || !c.el.isConnected) return this.show(k, from, at);
    this.popup = c; this.going = null; c.el.inert = false; c.el.querySelector(".kept")?.classList.remove("kept"); this.lit(c); this.settle(true); c.morph.go(true, c.origin, { sideways: this.desk.dock.tall }); c.ready?.(); }
  // its button is lit; the arrow of the tray turns while something is open there
  lit(p) { const on = this.popup === p; this.draw(); if (p.k === "tray") { p.from = this.tray[p.at] ?? this.tray.hidden; for (const [k, b] of Object.entries(this.tray)) { b.classList.toggle("expanded", on && k === p.at && k !== "hidden"); b.setAttribute("aria-expanded", on && b === p.from); } const all = on && p.at === "hidden"; this.tray.hidden.classList.toggle("open", all); this.tray.hidden.dataset.tip = all ? "\nClose popup" : "\nShow hidden icons"; } else { p.from.classList.toggle("expanded", on); p.from.setAttribute("aria-expanded", on); } }
  show(k, from, at) {
    const el = h(`<div class="p-popup p-surface pp from-bottom" role="dialog" tabindex="-1"></div>`), { desk } = this, p = this.popup = { k, el, from, at, morph: new Morph(el, desk.root, { around: (b, s) => led(p.veil, b, s) }) };
    ({ tray, calendar, kickoff })[k](this, p); desk.pops.append(el); this.lit(p); this.lay(p); whole(el); this.settle(true); p.untip = says(el, desk);
    // what was pressed may be drawn anew: the keyboard stays in the popup
    el.addEventListener("click", () => { if (this.popup === p && document.activeElement === document.body) (el.querySelector(".selected[tabindex='0']") ?? el).focus({ preventScroll: true }); });
    p.morph.go(true, p.origin, { sideways: desk.dock.tall }); p.ready?.(); if (!el.contains(document.activeElement)) el.focus({ preventScroll: true });
  }
  // what is left free around the panel; how far from its thickness something begins that is next to it
  get rim() { const { dock, small } = this.desk; return small || this.fl.to || dock.o.float === 1 ? 8 : 0; } get gap() { return this.rim + (this.fl.to || this.desk.small ? this.rim : 0); }
  // over what opened it (or over the whole tray), inside the desktop, with the veil around it
  lay(p) { const { desk } = this, { el, k } = p, b = p.origin = seat(p.from, desk), { dock } = desk, o = k === "tray" ? dock.at(p.from.parentNode) : b, w = el.offsetWidth, m = desk.small ? 4 : this.rim; el.style.height = el.style.top = el.style.bottom = ""; const hh = el.offsetHeight, at = dock.beside(w, hh, k === "kickoff" && desk.small ? { ...o, w: 0 } : o, this.gap, m); snap(el, { x: Math.round(at.x), y: desk.small ? desk.H - parseFloat(getComputedStyle(el).bottom) - hh : Math.round(at.y), h: hh }); el.style.bottom = "auto"; still(el, desk); p.veil?.remove();
    p.veil = veil(); desk.below.append(p.veil); p.veil.put({ x: el.offsetLeft, y: el.offsetTop, w, h: el.offsetHeight }, desk.W, desk.H); }
  // the window has the keyboard again
  back(e = this.desk.root) { const w = this.desk.active; w ? this.desk.focusIn(w) : e.focus({ preventScroll: true, focusVisible: false }); }
  replace() { this.dress(); if (this.popup) this.lay(this.popup); }
  // a pinned one stays when something else is pressed
  leave() { if (!this.popup?.pinned) this.close(); }
  close(now) { const p = this.popup; if (!p) return; this.popup = null; this.hideTip?.(); p.untip(); this.lit(p); this.settle(true); p.origin = seat(p.from, this.desk);
    if (p.el.contains(document.activeElement)) this.back(p.from); const done = () => { p.el.remove(); p.veil.remove(); }; if (now) { p.morph.finish(); return done(); } keep(p.el); p.el.inert = true; this.going = p; p.morph.go(false, p.origin, { sideways: this.desk.dock.tall, done }); }
  copy(t) { t = t.trim(); if (!t) return; this.clips = [t, ...this.clips.filter(c => c !== t)].slice(0, 20); if (this.popup?.at === "clipboard") this.popup.redraw(); }
  // beside or above what is open, so neither covers the other
  settle(move) { const t = this.toast?.el, { desk } = this, e = this.popup?.el; if (!t) return; const a = boxIn(t, desk.root), gap = 8; t.style.right = t.style.bottom = "";
    if (e) { const l = e.offsetLeft, r = l + e.offsetWidth, w = t.offsetWidth; if (t.offsetTop < e.offsetTop + e.offsetHeight + gap && t.offsetTop + t.offsetHeight > e.offsetTop - gap && t.offsetLeft < r + gap && t.offsetLeft + w > l - gap) { if (l - gap - w >= gap) t.style.right = desk.W - l + gap + "px"; else if (r + gap + w <= desk.W - gap) t.style.right = desk.W - r - gap - w + "px"; else if (e.offsetTop - gap - t.offsetHeight >= 4) t.style.bottom = desk.H - e.offsetTop + gap + "px"; } }
    still(t, desk); const x = a.x - t.offsetLeft, y = a.y - t.offsetTop; if (move && !calm() && Math.hypot(x, y) > 2) t.animate({ translate: [`${x}px ${y}px`, "0 0"] }, { duration: 200, easing: "cubic-bezier(.215,.61,.355,1)" }); }
  note(n) {
    n.at = Date.now(); this.notes.unshift(n); if (this.popup?.at === "notes") return this.popup.redraw(); this.quiet ? this.missed() : this.pop(n); }
  // it counts as unread once it has gone by itself
  missed() { this.unread++; this.status(); }
  pop(n) { this.toast?.drop();
    const el = h(`<div class="p-popup p-surface pp toast" role="status"><div class="plate"></div><span class="app ellipsis">${esc(n.app)}</span><i class="left"></i><b class="ellipsis">${esc(n.title)}</b><p class="mut">${esc(n.text)}</p>${icon(n.icon, 48)}</div>`), untip = says(el, this.desk);
    // it slides in from the right by its own width and out again (KWin's slidingnotifications)
    const x = new Spring(1, .001), o = new Spring(0, .01); let mv; const slide = (on, done) => { x.aim(+!on, 220); o.aim(+on, 150); mv?.(); const put = () => { const end = x.still && o.still; el.style.transform = end && on ? "" : `translateX(${x.v * el.offsetWidth}px)`; el.style.opacity = end && on ? "" : o.v; if (end) done?.(); return !end; }; if (calm()) { x.rest(); o.rest(); put(); } else { put(); mv = run(dt => { x.step(dt); o.step(dt); return put(); }); } };
    let left = 5000, t0 = performance.now(), next, over = false; const bar = el.querySelector(".left"), step = now => { if (!over && !this.desk.menus?.length) left -= (now - t0) * state.speed; t0 = now; bar.style.setProperty("--t", Math.max(0, left / 50) + "%"); left > 0 ? next = requestAnimationFrame(step) : drop(); }, drop = seen => { if (el.inert) return; cancelAnimationFrame(next); untip(); if (!seen) this.missed(); if (this.toast?.el === el) this.toast = null; el.inert = true; slide(false, () => el.remove()); };
    const later = tool("alarm-symbolic", "Snooze", () => menu(this, later, [["For 15 minutes", 15], ["For 1 hour", 60], ["For 4 hours", 240]].map(([label, m]) => ({ label, do: () => { drop(true); setTimeout(() => this.notes.includes(n) && this.pop(n), m * 6e4); } })))); el.append(later, tool("window-close", "Close", () => { drop(true); this.notes = this.notes.filter(x => x !== n); })); this.desk.over.append(el); this.toast = { el, drop }; this.settle(); slide(true);
    next = requestAnimationFrame(step); el.addEventListener("pointerenter", () => over = true); el.addEventListener("pointerleave", () => over = false);
  }
}
