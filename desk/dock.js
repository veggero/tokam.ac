// Where the panel is and how large everything in it is: the only place that knows it. The rest of the desktop asks here for the room
// that is left for windows and icons, and for the places next to the panel. All numbers are those of the real one (tok items), and of
// panelview.cpp and Panel.qml.
import { dp, boxIn } from "./kit.js";
import { clamp } from "./motion.js";
// align 0 start, 1 middle, 2 end; width 1 as long as its contents; vis 1 hides, 2 hides from windows, 3 over the windows, 4 hides on a tablet, which no page is; float 1 only the applets
export const LOOK = { side: "bottom", align: 1, width: 0, vis: 0, clear: 0, float: 2, thick: 46, most: 0, delay: 50, touch: true };
const OUT = { bottom: "up", top: "down", left: "right", right: "left" }, set = (e, k, v) => e.getAttribute(k) !== "" + v && e.setAttribute(k, v);
export const whole = v => v >= 64 ? v : [16, 22, 32, 48].findLast(s => s <= v) ?? v;

export class Dock {
  constructor(desk, own) { this.desk = desk; this.own = own; this.look = { ...LOOK, ...own }; this.off = { x: 0, y: 0 }; }
  // (a phone has the panel as it is at first, and so has a screen where the launcher does not fit beside an upright one; own: a panel that is always the same)
  get o() { const { side } = this.look; return !this.own && (this.desk.small || this.desk.W < 760 && (side === "left" || side === "right")) ? { ...LOOK, clear: this.look.clear } : this.look.vis === 4 ? { ...this.look, vis: 0 } : this.look; }
  get side() { return this.o.side; } get tall() { return this.side === "left" || this.side === "right"; } get far() { return this.side === "right" || this.side === "bottom"; } get T() { return this.o.thick; }
  // what a floating one leaves free around it, twice across: its window is that much thicker
  get m() { return this.o.float === 2 ? 8 : 0; } get thick() { return this.T + 2 * this.m; }
  // the screen without so much of it at the panel's edge
  cut(d) { const { W, H } = this.desk, s = this.side; return { x: s === "left" ? d : 0, y: s === "top" ? d : 0, w: W - (this.tall ? d : 0), h: H - (this.tall ? 0 : d) }; }
  // for windows; for icons (one that windows cover, or make go away, takes its place there too)
  get area() { return this.cut(this.o.vis ? 0 : this.T); } get room() { return this.cut(this.o.vis === 1 ? 0 : this.thick); }
  // the line that is so far from the panel's edge
  line(d) { const { W, H } = this.desk; return { bottom: H - d, top: d, left: d, right: W - d }[this.side]; }
  // something as large as this next to the panel, `gap` from it and in the middle over b, but not nearer than `rim` to the ends
  beside(w, h, b, gap, rim = gap) { const { W, H } = this.desk, { tall } = this, d = this.T + gap, at = tall ? clamp(b.y + (b.h - h) / 2, rim, Math.max(rim, H - h - rim)) : clamp(b.x + (b.w - w) / 2, rim, Math.max(rim, W - w - rim)), to = clamp(this.far ? this.line(d) - (tall ? w : h) : d, 0, Math.max(0, tall ? W - w - rim : H - h - rim)); return tall ? { x: to, y: at } : { x: at, y: to }; }
  // what grows out of the panel begins at its inner edge, which is at `line`
  push(line) { const { tall, far } = this; return b => { b[tall ? "x" : "y"] = far ? line - (tall ? b.w : b.h) : line; }; }
  // the panel's window, and is something nearer to it than d
  get box() { const { W, H } = this.desk, { tall } = this, all = tall ? H : W, long = this.o.width ? Math.min(all, (this.long ?? all) + 2 * this.m) : all, at = this.o.width ? [0, Math.round((all - long) / 2), all - long][this.o.align] : 0, a = this.far ? this.line(this.thick) : 0; return tall ? { x: a, y: at, w: this.thick, h: long } : { x: at, y: a, w: long, h: this.thick }; }
  meets(g, d = 1) { const b = this.box; return g.x < b.x + b.w + d && g.x + g.w > b.x - d && g.y < b.y + b.h + d && g.y + g.h > b.y - d; }

  // where something in the panel is, also while the panel slides or is gone: `off` is how far it is from its place, `gone` (0 to 1) of all of the way
  at(el) { const b = boxIn(el, this.desk.root), { off } = this; b.x -= off.x; b.y -= off.y; return b; }
  slide(el, gone) { const d = Math.round(gone * this.thick * 1.5) / 1.5 * (this.far ? 1 : -1), off = this.off = { x: this.tall ? d : 0, y: this.tall ? 0 : d }; el.style.translate = d ? `${off.x}px ${off.y}px` : ""; el.style.visibility = gone === 1 ? "hidden" : ""; if (el.fr) el.fr.style.translate = d ? `${-off.x}px ${-off.y}px` : ""; }

  // how large everything in it is
  get sizes() {
    const { T, tall } = this, { W, H } = this.desk, most = this.o.most || 1e3, spare = Math.floor((T - 22) / 2), pad = Math.min(4, spare), inner = T - 2 * pad, pc = Math.min(8, spare), c = T - 2 * pc, tray = Math.min(22, most), lines = Math.max(1, Math.floor(T / (tray + 4)));
    // (from one desktop to the next is a whole number of the screen's own pixels)
    const kick = Math.min(inner, 64, most), task = Math.min(T, most) + 10, art = whole(Math.min(tall ? T - 8 : T - 10, most)), n = this.desk.n, k = inner * (tall ? H / W : W / H), all = Math.floor(n * k), desk = tall ? Math.floor((all - n + 1) / n) : Math.floor(k), dpr = devicePixelRatio, step = Math.round((desk + 1) * dpr) / dpr, pager = tall ? all : Math.round(n * step - 1), early = tall && ((all - n + 1) % n > 1 || step > desk + 1.01) ? 1 : 0;
    // the clock: two lines, or (upright, and too narrow for the time in one) each part of the time in its own
    const one = !tall || Math.floor(c / 4.23) >= 13, time = tall ? Math.floor(c / (one ? 4.23 : 1.545)) : Math.round(c * .56), date = tall ? Math.min(18, Math.floor(c / 4.168)) : Math.round(c * .448), line = (f, k) => tall ? Math.ceil(f * 1.362) : c * k;
    return { T, pad, inner, pc, kick, sign: whole(kick), task, art, tray, lines, row: Math.floor(T / lines), desk, step, pager, early, peek: whole(Math.min(32, c, most)), time, date, tl: line(time, .56), dl: line(date, .448), apart: tall && !one };
  }
  // as at first: that is what the style sheets know by themselves
  get plain() { const o = this.o; return o.side === "bottom" && o.thick === LOOK.thick && !o.width && !o.most && o.float === 2; }
  shape(el) {
    const { o, plain } = this, c = el.classList, s = this.sizes, key = plain ? "" : JSON.stringify([o.side, o.thick, o.width, o.align, o.most, o.float, this.desk.W, this.desk.H, this.desk.n]), was = el.shaped; el.shaped = key;
    const icons = (q, size, art) => el.querySelectorAll(q).forEach(i => { art ? set(i, "art", art) : i.removeAttribute("art"); set(i, "size", size); }); this.dress = t => { if (plain) return; const i = t.querySelector("k-icon"); set(i, "art", Math.round(s.art * devicePixelRatio) > 32 ? 48 : 32); set(i, "size", s.art); };
    if (was === key || !was && plain) return; c.toggle("bottom", plain); c.toggle("shaped", !plain); c.toggle("tall", this.tall && !plain); c.toggle("far", this.far && !plain); c.toggle("fit", !!o.width); for (const [i, n] of ["at-start", "at-middle", "at-end"].entries()) c.toggle(n, !!o.width && o.align === i);
    const v = plain ? null : { T: o.thick, m: this.m, ...s, ex: { left: 1, right: -1 }[o.side] ?? 0, ey: { top: 1, bottom: -1 }[o.side] ?? 0 }; for (const k of ["T", "m", "pad", "inner", "pc", "kick", "task", "tray", "lines", "row", "desk", "step", "pager", "early", "time", "date", "tl", "dl", "ex", "ey"]) v ? el.style.setProperty("--" + k, v[k]) : el.style.removeProperty("--" + k);
    const at = plain ? LOOK : o, first = plain ? { sign: 32, tray: 22, peek: 22 } : s; icons(".p-kickoff > k-icon", first.sign); icons(".p-tray k-icon", first.tray); icons(".p-showdesktop > k-icon", first.peek, first.peek > 22 && first.peek * devicePixelRatio > 40 ? 48 : 0); if (plain) icons(".p-task > k-icon", 32, devicePixelRatio > 1.1 ? 48 : 32); else for (const t of el.querySelectorAll(".p-task")) this.dress(t);
    [OUT[at.side], at.side === "bottom" ? "down" : at.side === "top" ? "up" : at.side].forEach((n, i) => { const a = el.querySelectorAll(".p-tray .arrow > k-icon")[i]; a && set(a, "name", `arrow-${n}-symbolic`); }); return true;
  }
}
