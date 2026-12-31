// The views of Calendar with days next to each other: the hours of one to seven days, and the weeks of a month. Events are made, moved
// and made longer with the pointer, or with a finger that rests on them first.
import { h, icon, act, esc, boxIn } from "./kit.js";
import { follow } from "./hand.js";
import { calm } from "./state.js";
import { DAY, COLORS, day, days, monday, month, same, at, mins, later, say, clock, today, week, store, holiday } from "./merkuro-data.js";
export const HOUR = 73; const STEP = 15, clamp = (v, a, b) => Math.max(a, Math.min(b, v)), GLYPH = { event: "view-calendar", task: "view-calendar-tasks", birthday: "view-calendar-birthday" };
const long = o => o.all || o.end - o.start >= DAY, over = o => o.all ? days(o.start, o.end) : days(o.start, new Date(o.end - 1)) + 1;
// the days they are on, and a row for each where none is in the way of another
export function rows(list, first, n) { const lanes = []; return list.map(o => { const a = Math.max(0, days(first, o.start)), b = Math.min(n, days(first, o.start) + over(o)); let r = lanes.findIndex(l => l.every(([x, y]) => b <= x || a >= y)); if (r < 0) r = lanes.push([]) - 1; lanes[r].push([a, b]); return { o, a, b, r }; }); }
// events at the same time are next to each other: [from, to, column, columns]
function beside(list) { const out = []; let group = [], end = 0; const flush = () => { const cols = []; for (const g of group) { let c = cols.findIndex(e => e <= g.a); if (c < 0) c = cols.push(0) - 1; cols[c] = g.b; g.c = c; } for (const g of group) { g.n = cols.length; out.push(g); } group = []; }; for (const g of list.sort((x, y) => x.a - y.a || y.b - x.b)) { if (g.a >= end) flush(); group.push(g); end = Math.max(group.length > 1 ? end : 0, g.b); } flush(); return out; }

class Days {
  constructor(cal, first, n) { this.cal = cal; this.desk = cal.desk; this.first = first; this.n = n; this.last = day(first, n); this.el = h(`<div class="m-page" style="--n:${n}"></div>`); this.els = new Map(); }
  // an event on the page: what a click, a second click, the other button and the keyboard do with it
  wire(el, o) {
    act(el, `${o.title}, ${say(o.start, { weekday: "long", day: "numeric", month: "long" })}${long(o) ? "" : `, ${clock(o.start)} to ${clock(o.end)}`}`, () => { if (!this.held) this.cal.info(o, el); }); el.o = o; el.classList.toggle("open", this.cal.open?.id === o.id); el.style.setProperty("--c", COLORS[o.cal]);
    el.addEventListener("dblclick", e => { e.stopPropagation(); this.cal.edit(o); }); el.addEventListener("contextmenu", e => { e.stopPropagation(); e.preventDefault(); if (!this.armed) this.cal.menu(o, e, el); }); el.addEventListener("keydown", e => { if (e.key === "Delete") { e.preventDefault(); this.cal.remove(o); } });
    const l = this.els.get(o.id) ?? []; l.push(el); this.els.set(o.id, l); return el;
  }
  bar(o, a, b, r, cls = "") { const el = h(`<div class="m-bar ${o.of?.done ? "done" : ""} ${o.start < this.first ? "before" : ""} ${later(o.start, over(o)) > this.last ? "after" : ""} ${cls}" style="--a:${a};--b:${b};--r:${r}">${o.kind && o.kind !== "event" ? icon(GLYPH[o.kind], 16) : ""}<span>${esc(o.title)}</span><i></i>${o.kind === "event" ? `<b class="s"></b><b class="e"></b>` : ""}</div>`); return el; }
  // a press on el: at once with the mouse; a finger rests first, and until then it scrolls. go: (event) => what to do, start: once it is on its way, tap: a finger that rested and went nowhere
  press(e, { start, go, end, tap }) {
    if (e.button || this.armed) return; const x0 = e.clientX, y0 = e.clientY, touch = e.pointerType === "touch"; let going, last;
    const run = () => { this.armed = true; const box = this.scroller, edge = () => { if (!this.armed || !box) return; const r = box.getBoundingClientRect(), d = last ? last.clientY < r.top + 28 ? -1 : last.clientY > r.bottom - 28 ? 1 : 0 : 0; if (d && going) { box.scrollTop += d * 7; go(last); } this.raf = requestAnimationFrame(edge); };
      follow(ev => { if (!going && Math.hypot(ev.clientX - x0, ev.clientY - y0) < 5) return; if (!going) { going = true; this.held = true; start?.(); this.el.classList.add("dragging"); edge(); } last = ev; go(ev); }, ev => { this.armed = false; cancelAnimationFrame(this.raf); this.el.classList.remove("dragging"); if (going) { end(ev); setTimeout(() => this.held = false); } else if (touch && ev) { this.held = true; setTimeout(() => this.held = false, 50); tap?.(ev); } }); };
    if (!touch) return run(); const t = setTimeout(() => { off.abort(); navigator.vibrate?.(8); run(); }, 380), off = new AbortController(), no = () => { clearTimeout(t); off.abort(); }; addEventListener("pointermove", ev => Math.hypot(ev.clientX - x0, ev.clientY - y0) > 8 && no(), { signal: off.signal }); for (const n of ["pointerup", "pointercancel"]) addEventListener(n, no, { signal: off.signal });
  }
  still() { this.el.addEventListener("touchmove", e => this.armed && e.cancelable && e.preventDefault(), { passive: false }); }
  // the column of days under the pointer
  col(x, box) { const r = box.getBoundingClientRect(); return Math.floor((x - r.left) / r.width * this.n); }
  hide(o, v) { for (const e of this.els.get(o.id) ?? []) e.classList.toggle("away", v); }
  // whole days: from where it is pressed; moved, or one end of it
  across(e, box, { o, way, week = 0, put, menu }) {
    const c0 = this.col(e.clientX, box) + week, first = o ? days(this.first, o.start) : c0, n = o ? over(o) : 1; let a = first, b = first + n;
    this.press(e, { start: () => o && this.hide(o, true), go: ev => { const c = this.over ? this.over(ev) : clamp(this.col(ev.clientX, box), 0, this.n - 1); if (!o) { a = Math.min(c0, c); b = Math.max(c0, c) + 1; } else if (way === "s") a = Math.min(c, b - 1); else if (way === "e") b = Math.max(c + 1, a + 1); else { a = first + c - c0; b = a + n; } put(a, b); },
      end: ev => { if (o) this.hide(o, false); if (!ev) return this.unmark(); const s = day(this.first, a), t = day(this.first, b); if (!o) return this.cal.create({ start: s, end: t, all: true }); this.unmark(); if (o.all) this.cal.change(o, s, t); else { const k = days(o.start, s); this.cal.change(o, later(o.start, k), later(o.end, days(o.start, o.end) && way === "e" ? b - first - n : k)); } }, tap: ev => menu?.(ev) });
  }
  unmark() { this.el.querySelectorAll(".m-new").forEach(e => e.remove()); }
  mark() { for (const [id, l] of this.els) for (const e of l) e.classList.toggle("open", this.cal.open?.id === id); }
}

// ---- hours
export class Hours extends Days {
  constructor(cal, first, n) {
    super(cal, first, n); const D = this.D = Array.from({ length: n }, (_, i) => day(first, i)), cols = f => D.map((d, i) => f(d, i)).join(""), off = d => holiday(d) ? "off" : "";
    this.el.classList.add("m-hourly"); this.el.append(h(`<div class="m-dayheads"><span class="m-weekno">${week(first)}</span>${cols(d => `<span class="${same(d, today()) ? "now" : ""}"><span class="d">${say(d, { weekday: "long" })}</span><span class="s">${say(d, { weekday: "short" })}</span> <b>${d.getDate()}</b></span>`)}</div>`));
    if (D.some(holiday)) this.el.append(h(`<div class="m-holidays"><span class="m-what">Holidays</span>${cols(d => `<span class="${off(d)}">${holiday(d) ?? ""}</span>`)}</div>`));
    this.top = h(`<div class="m-allday"><span class="m-what">All day</span><div class="m-lanes">${cols(d => `<span class="${off(d)}"></span>`)}</div></div>`); this.lanes = this.top.lastChild;
    this.scroller = h(`<div class="m-scroll" tabindex="-1"><div class="m-grid"><div class="m-labels">${Array.from({ length: 24 }, (_, i) => `<span style="top:${i * HOUR}px">${i ? clock(at(first, i * 60)) : ""}</span>`).join("")}</div><div class="m-cols">${cols(d => `<div class="m-col ${off(d)}"></div>`)}</div></div></div>`); this.cols = this.scroller.querySelector(".m-cols"); this.labels = this.scroller.querySelector(".m-labels"); this.el.append(this.top, this.scroller); this.still();
    // drawn over: a time in a day, with no event there
    const free = e => !e.target.closest(".m-tile, .m-bar");
    const minute = e => { const r = this.cols.getBoundingClientRect(); return (e.clientY - r.top) / r.height * 1440; }, start = e => at(D[clamp(this.col(e.clientX, this.cols), 0, n - 1)], clamp(Math.floor(minute(e) / 30) * 30, 0, 1410));
    this.cols.addEventListener("pointerdown", e => { if (!free(e)) return; const c = clamp(this.col(e.clientX, this.cols), 0, n - 1), m0 = Math.floor(minute(e) / STEP) * STEP; let a = m0, b = m0 + STEP; const draw = () => { this.unmark(); this.draft({ start: at(D[c], a), end: at(D[c], b), title: "" }); }; this.press(e, { go: ev => { const m = clamp(minute(ev), 0, 1440); a = Math.min(m0, Math.floor(m / STEP) * STEP); b = Math.max(m0 + STEP, Math.ceil(m / STEP) * STEP); draw(); }, end: ev => ev ? this.cal.create({ start: at(D[c], a), end: at(D[c], b) }) : this.unmark(), tap: ev => this.cal.blank(ev, start(e)) }); });
    this.cols.addEventListener("dblclick", e => { if (!free(e)) return; const s = start(e); this.draft({ start: s, end: later(s, 0, 60), title: "" }); this.cal.create({ start: s, end: later(s, 0, 60) }); }); this.cols.addEventListener("contextmenu", e => { if (this.armed) return; e.preventDefault(); this.cal.blank(e, start(e)); });
    const line = b => (a, z) => { this.unmark(); a = Math.max(0, a); z = Math.min(n, z); if (z > a) { const o = b ?? { title: "", start: D[a], end: day(D[a], z - a), all: true, cal: this.cal.usual }, el = this.bar(o, a, z, b ? +b.r : this.lane, "m-new"); el.style.setProperty("--c", COLORS[o.cal]); this.lanes.append(el); } };
    this.lanes.addEventListener("pointerdown", e => { const el = e.target.closest(".m-bar"), o = el?.o; if (el && o.kind === "birthday") return; const c = clamp(this.col(e.clientX, this.lanes), 0, n - 1); this.across(e, this.lanes, { o, way: e.target.closest("b")?.className, put: line(o && { ...o, r: el.style.getPropertyValue("--r") }), menu: ev => o ? this.cal.menu(o, ev, el) : this.cal.blank(ev, D[c], true) }); });
    this.lanes.addEventListener("dblclick", e => free(e) && this.cal.create({ start: D[clamp(this.col(e.clientX, this.lanes), 0, n - 1)], all: true })); this.lanes.addEventListener("contextmenu", e => { if (this.armed) return; e.preventDefault(); this.cal.blank(e, D[clamp(this.col(e.clientX, this.lanes), 0, n - 1)], true); });
    this.draw();
  }
  tile(o, a, b, c, n, cls = "") { const px = (b - a) / 60 * HOUR, el = h(`<div class="m-tile ${cls} ${px < 32 ? "low" : ""} ${n > 1 ? "part" : ""}" style="top:${a / 60 * HOUR + 1}px;height:${Math.max(px, 18) - 2}px;--at:${c};--of:${n}"><span class="t">${esc(o.title)}</span>${px > 58 ? `<span class="f">${icon("view-calendar", this.big ? 22 : 16)}<span>${clock(o.start)}–${clock(o.end)}</span></span>` : ""}<b class="s"></b><b class="e"></b></div>`); el.style.setProperty("--c", COLORS[o.cal ?? this.cal.usual]); return el; }
  parts(o) { return this.D.map((d, i) => { const a = Math.max(0, (o.start - d) / 6e4), b = Math.min(1440, (o.end - d) / 6e4); return a < 1440 && b > 0 ? { i, a: o.start < d ? 0 : mins(o.start), b: same(o.end, d) ? mins(o.end) : 1440 } : 0; }).filter(p => p && p.b > p.a); }
  draft(o) { for (const p of this.parts(o)) this.cols.children[p.i].append(this.tile(o, p.a, p.b, 0, 1, "m-new")); }
  draw() {
    this.els.clear(); const all = store.occurrences(this.first, this.last), r = rows(all.filter(long), this.first, this.n), most = Math.max(1, ...r.map(x => x.r + 1)); this.lane = Math.min(most, Math.max(0, ...r.map(x => x.r + 1))); this.lanes.querySelectorAll(".m-bar").forEach(e => e.remove()); this.top.style.setProperty("--rows", most); this.lanes.append(...r.map(({ o, a, b, r }) => this.wire(this.bar(o, a, b, r), o)));
    const by = this.D.map(() => []); for (const o of all) if (!long(o)) for (const p of this.parts(o)) by[p.i].push({ ...p, b: Math.max(p.b, p.a + 15), o });
    by.forEach((l, i) => { this.cols.children[i].replaceChildren(...beside(l).map(g => { const el = this.wire(this.tile(g.o, g.a, g.b, g.c, g.n), g.o); el.addEventListener("pointerdown", e => this.grab(e, el, g.o)); return el; })); }); this.now();
  }
  grab(e, el, o) {
    if (e.button) return; e.stopPropagation(); const box = this.cols, way = e.target.closest("b")?.className, at0 = ev => { const r = box.getBoundingClientRect(); return { d: clamp(Math.floor((ev.clientX - r.left) / r.width * this.n), 0, this.n - 1), m: (ev.clientY - r.top) / r.height * 1440 }; }, p = at0(e), snap = m => Math.round(m / STEP) * STEP; let s = o.start, t = o.end;
    this.press(e, { start: () => this.hide(o, true), go: ev => { const q = at0(ev); if (way === "s") s = new Date(Math.min(at(this.D[q.d], snap(q.m)), +later(o.end, 0, -STEP))); else if (way === "e") t = new Date(Math.max(at(this.D[q.d], snap(q.m)), +later(o.start, 0, STEP))); else { const m = snap(mins(o.start) + q.m - p.m) - mins(o.start); s = later(o.start, q.d - p.d, m); t = later(o.end, q.d - p.d, m); } this.unmark(); this.draft({ ...o, start: s, end: t }); }, end: ev => { this.hide(o, false); this.unmark(); if (ev && (+s !== +o.start || +t !== +o.end)) this.cal.change(o, s, t); }, tap: ev => this.cal.menu(o, ev, el) });
  }
  // the line of the time that it is
  now() { const d = new Date(), i = days(this.first, d); this.el.querySelectorAll(".m-now, .m-nowtime").forEach(e => e.remove()); for (const l of this.labels.children) l.style.visibility = ""; if (i < 0 || i >= this.n) return; const y = mins(d) / 60 * HOUR; this.cols.append(h(`<i class="m-now" style="top:${y}px;--i:${i}"><i></i></i>`)); this.labels.append(h(`<span class="m-nowtime" style="top:${y}px">${clock(d)}</span>`)); for (const l of this.labels.children) if (!l.matches(".m-nowtime") && Math.abs(parseFloat(l.style.top) - y) < 15) l.style.visibility = "hidden"; }
  fit() { const s = this.scroller; this.el.style.setProperty("--bar", s.offsetWidth - s.clientWidth + "px"); const w = this.cols.offsetWidth / this.n; this.el.classList.toggle("short", w > 0 && w < 117); this.big = w >= 122; for (const i of this.cols.querySelectorAll(".f > k-icon")) i.setAttribute("size", this.big ? 22 : 16); this.el.classList.toggle("shorter", w > 0 && w < 100); }
  at(m) { this.scroller.scrollTop = m / 60 * HOUR; } goto(m) { this.scroller.scrollTo({ top: m / 60 * HOUR, behavior: calm() ? "instant" : "smooth" }); }
  get place() { return this.scroller.scrollTop; } set place(v) { this.scroller.scrollTop = v; }
}

// ---- weeks
export class Weeks extends Days {
  constructor(cal, date) {
    const m = month(date), first = monday(m); super(cal, first, 7); this.m = m; this.weeks = 6; this.last = day(first, 42); this.el.classList.add("m-month");
    this.el.append(h(`<div class="m-dayheads">${Array.from({ length: 7 }, (_, i) => `<span><span class="d">${say(day(first, i), { weekday: "long" })}</span><span class="s">${say(day(first, i), { weekday: "short" })}</span></span>`).join("")}</div>`)); this.body = h(`<div class="m-weeks"></div>`); this.el.append(this.body); this.still();
    for (let w = 0; w < 6; w++) { const W = h(`<div class="m-week"><div class="m-cells">${Array.from({ length: 7 }, (_, i) => { const d = day(first, w * 7 + i), off = holiday(d), now = same(d, today()); return `<span class="${d.getMonth() === m.getMonth() ? "" : "other"} ${off ? "off" : ""} ${now ? "now" : ""}"><b class="ellipsis">${off ?? (now ? "Today" : "")}</b><i>${d.getDate()}${d.getDate() === 1 ? " " + say(d, { month: "short" }) : ""}</i></span>`; }).join("")}</div><div class="m-stack"><div></div></div></div>`); this.body.append(W); }
    const date0 = e => day(first, this.over(e)), blank = e => !e.target.closest(".m-bar, .m-item");
    this.body.addEventListener("pointerdown", e => { const el = e.target.closest(".m-bar, .m-item"), o = el?.o; if (o?.kind === "birthday") return; const put = (a, b) => { this.unmark(); const x = o ?? { title: "", all: true, cal: this.cal.usual }; for (let w = 0; w < 6; w++) { const p = Math.max(a, w * 7), q = Math.min(b, w * 7 + 7); if (q > p) { const s = this.body.children[w].lastChild.firstChild, n = this.bar({ ...x, start: day(first, a), end: day(first, b), all: true }, p - w * 7, q - w * 7, o ? 0 : +s.dataset.rows, "m-new"); n.style.setProperty("--c", COLORS[x.cal]); s.append(n); } } }; const w = this.week(e); this.across(e, this.body, { o, way: e.target.closest("b")?.className, week: w * 7, put, menu: ev => o ? this.cal.menu(o, ev, el) : this.cal.blank(ev, date0(e), true) }); });
    this.body.addEventListener("dblclick", e => blank(e) && this.cal.create({ start: date0(e), all: true })); this.body.addEventListener("contextmenu", e => { if (this.armed) return; e.preventDefault(); this.cal.blank(e, date0(e), true); }); this.draw();
  }
  week(e) { const r = this.body.getBoundingClientRect(); return clamp(Math.floor((e.clientY - r.top) / r.height * 6), 0, 5); }
  over(e) { return this.week(e) * 7 + clamp(this.col(e.clientX, this.body), 0, 6); }
  draw() {
    this.els.clear(); const all = store.occurrences(this.first, this.last);
    for (let w = 0; w < 6; w++) { const first = day(this.first, w * 7), last = day(first, 7), box = this.body.children[w].lastChild, in_ = box.firstChild, r = rows(all.filter(o => o.start < last && (long(o) ? later(o.start, over(o)) : o.end) > first), first, 7), most = Math.max(0, ...r.map(x => x.r + 1)); in_.dataset.rows = most; in_.style.setProperty("--rows", most);
      in_.replaceChildren(...r.map(({ o, a, b, r }) => { const past = day(first, a).getMonth() !== this.m.getMonth() ? "faint" : "", el = long(o) ? this.bar(o, a, b, r, past) : h(`<div class="m-item ${past}" style="--a:${a};--b:${b};--r:${r}"><i></i><span class="ellipsis">${esc(o.title)}</span><time>${clock(o.start)}</time></div>`); if (long(o)) { el.classList.toggle("before", o.start < first); el.classList.toggle("after", later(o.start, over(o)) > last); } return this.wire(el, o); })); }
  }
  now() {} at() {} get place() { return [...this.body.children].map(w => w.lastChild.scrollTop); } set place(v) { v.forEach?.((y, i) => this.body.children[i].lastChild.scrollTop = y); }
}
