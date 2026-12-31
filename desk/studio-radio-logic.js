// What is behind the design of an app: its elements and their settings, the formulas that these can have, and what happens in Try.
import { Doc } from "./studio-doc.js";
import { FILE, PLACE, UI, box } from "./studio-radio-file.js";
const color = (k, l, v) => ({ k, l, type: "color", v }), num = (k, l, v, from, to, o) => ({ k, l, type: "num", v, from, to, free: true, digits: 0, unit: " px", ...o }), text = (k, l, v) => ({ k, l, type: "text", v }), pick = (k, l, v, all, type = "pick") => ({ k, l, type, v, all }), yes = (k, l, v) => ({ k, l, type: "yes", v }), plain = { unit: "" };
const pair = (k, l, v, from, to, o) => ({ ...num(k, l, v, from, to, o), type: "two" });
export const ICONS = ["None", "Heart", "Star", "Check", "Close", "Plus", "Minus", "Arrow right", "Arrow left", "Arrow up", "Arrow down", "Play", "Pause", "Search", "Home", "User", "Mail", "Bell", "Send", "Bookmark", "Trash", "Pencil", "Camera", "Pin", "Download", "Upload", "Menu"], WEIGHTS = [["Medium", 500], ["SemiBold", 600], ["Bold", 700], ["ExtraBold", 800]];
const control = (size, font = UI.size, ground = UI.ground) => [yes("enabled", "Enabled", true), pair("size", "Size", size, 8, 4096, { of: ["Width", "Height"] }), color("accent", "Accent", UI.accent), color("ink", "Text color", UI.ink), color("ground", "Background", ground), num("radius", "Corner radius", UI.radius, 0, 999), num("font", "Font size", font, 6, 400)], FORM = "#16a085", VEC = "#e93a9a", no = k => r => r.k !== k;
// name, color, icon and settings: as the program has them. sized: its handles change its size, those of the others its scale
export const KINDS = {
  path: { name: "Path", col: VEC, icon: "editpath", rows: [color("fill", "Fill color", "#ffffff")] },
  text: { name: "Text", col: "#d6317f", icon: "draw-text", rows: [text("text", "Text", "Text"), pick("weight", "Style", 500, WEIGHTS), num("font", "Font size", 72, 8, 999), num("wrap", "Wrap width", 1200, 40, 4096), color("fill", "Fill color", "#ffffff")] },
  image: { name: "Image", col: "#3daee9", icon: "image-x-generic", rows: [] },
  button: { name: "Button", col: FORM, icon: "insert-button", sized: true, rows: [text("label", "Text", "Button"), pick("icon", "Icon", "None", ICONS.map(i => [i, i])), pick("style", "Style", "Filled", ["Filled", "Tonal", "Outline", "Text"], "pills"), ...control([150, 44])] },
  slider: { name: "Slider", col: FORM, icon: "adjustlevels", sized: true, rows: [num("value", "Value", 50, -1e5, 1e5, plain), num("min", "Minimum", 0, -1e5, 1e5, plain), num("max", "Maximum", 100, -1e5, 1e5, plain), num("step", "Step", 1, 0, 1e4, plain), ...control([200, 32]).filter(no("radius")).filter(no("ink"))] },
  toggle: { name: "Toggle", col: FORM, icon: "checkbox", sized: true, rows: [text("label", "Text", "Toggle"), yes("checked", "On", false), pick("style", "Style", "Switch", ["Switch", "Checkbox"], "pills"), ...control([200, 36])] },
  field: { name: "Text Field", col: FORM, icon: "edit-rename", sized: true, rows: [text("text", "Text", ""), text("hint", "Placeholder", "Type here"), ...control([260, 44])] },
  canvas: { name: "Canvas", col: "#d68910", icon: "dialog-layers", rows: [pair("size", "Page size", [2880, 1800], 320, 4096, { of: ["Width", "Height"] }), color("fill", "Page color", "#ffffff")] },
  transform: { name: "Transform", col: FORM, icon: "transform-browse", rows: [pair("pos", "Position", [0, 0], -9999, 9999), num("turn", "Rotation", 0, -360, 360, { unit: "°", digits: 1, step: 1 }), pair("shear", "Shear", [0, 0], -4, 4, { unit: "", digits: 2, step: .01 }), pair("scale", "Scale", [1, 1], .01, 20, { unit: "×", digits: 2, step: .01, of: ["Horizontal", "Vertical"] })] },
};
export const TYPES = [["number", "Number", 0], ["text", "Text", ""], ["bool", "Yes/no", false], ["color", "Color", "#3daee9"]];
// what a rule waits for (state: it lasts, and what it set is given back), and what it does
export const TRIGGERS = [["clicked", "Clicked", "input-mouse-click-left"], ["pressed", "Pressed", "input-mouse-click-left", "while held down"], ["hovered", "Hovered", "input-mouse", "while the pointer is over it"], ["every", "Every", "chronometer"], ["screenOpens", "Screen opens", "view-presentation"], ["becomes", "Becomes", "code-variable"], ["changes", "Changes", "code-variable"], ["edited", "Is changed", "edit-rename"]];
export const ACTIONS = [["set", "Set"], ["change", "Change"], ["goToScreen", "Go to screen"], ["show", "Show"], ["hide", "Hide"], ["wait", "Wait"]];
export const STATE = new Set(["pressed", "hovered"]);

// ---- formulas: "playing ? "Pause" : "Play"" becomes a function that asks for the names in it
const RANK = { "?": 1, "||": 2, "&&": 3, "==": 4, "!=": 4, "<": 5, ">": 5, "<=": 5, ">=": 5, "+": 6, "-": 6, "*": 7, "/": 7, "%": 7, "^": 9 }, WORDS = { and: "&&", or: "||", not: "!" }, M = Math;
const two = { "||": (a, b) => a || b, "&&": (a, b) => a && b, "==": (a, b) => a == b, "!=": (a, b) => a != b, "<": (a, b) => a < b, ">": (a, b) => a > b, "<=": (a, b) => a <= b, ">=": (a, b) => a >= b, "+": (a, b) => typeof a === "string" || typeof b === "string" ? String(a) + b : +a + +b, "-": (a, b) => a - b, "*": (a, b) => a * b, "/": (a, b) => a / b, "%": (a, b) => a % b, "^": (a, b) => a ** b };
const CALLS = { clamp: (v, a, b) => M.min(b, M.max(a, v)), min: M.min, max: M.max, round: M.round, floor: M.floor, ceil: M.ceil, abs: M.abs, sign: M.sign, sqrt: M.sqrt, pow: M.pow, mod: (a, b) => (a % b + b) % b, lerp: (a, b, t) => a + (b - a) * t, sin: M.sin, cos: M.cos, atan2: M.atan2, distance: (a, b, c, d) => M.hypot(a - c, b - d), random: (a = 0, b = 1) => a + M.random() * (b - a), text: String, number: v => parseFloat(v) || 0, length: s => String(s).length, upper: s => String(s).toUpperCase(), lower: s => String(s).toLowerCase() }, known = new Map();
function parse(s) {
  const all = [], re = /\s*(?:(\d+\.?\d*|\.\d+)|"((?:[^"\\]|\\.)*)"|'((?:[^'\\]|\\.)*)'|\[([^\]]+)\]|([A-Za-z_]\w*)|(==|!=|<=|>=|&&|\|\||[-+*/%^<>!?:(),.]))/y; let m; const end = s.trimEnd().length; while (re.lastIndex < end) { const at = re.lastIndex; m = re.exec(s); if (!m) throw Error(`“${s.slice(at).trim()[0]}” is not expected`); all.push(m[1] !== undefined ? { v: +m[1] } : m[2] !== undefined || m[3] !== undefined ? { v: (m[2] ?? m[3]).replace(/\\(.)/g, "$1") } : m[4] ? { name: m[4].trim() } : m[5] ? WORDS[m[5]] ? { op: WORDS[m[5]] } : { name: m[5] } : { op: m[6] }); }
  let i = 0; const op = o => all[i]?.op === o && ++i, need = o => { if (!op(o)) throw Error(all[i] ? `“${o}” is missing` : "It is not finished"); };
  const one = () => { const t = all[i++]; if (!t) throw Error("It is not finished"); if (t.v !== undefined) return () => t.v; if (t.op === "-") { const f = go(8); return e => -f(e); } if (t.op === "!") { const f = go(8); return e => !f(e); } if (t.op === "(") { const f = go(0); need(")"); return f; } if (!t.name) throw Error(`“${t.op}” is not expected`);
    if (op("(")) { const f = CALLS[t.name], args = []; if (!f) throw Error(`There is no ${t.name}()`); if (!op(")")) { do args.push(go(0)); while (op(",")); need(")"); } return e => f(...args.map(a => a(e))); } if (op(".")) { const k = all[i++]?.name; if (!k) throw Error("It is not finished"); return e => e.of(t.name, k); } return t.name === "true" ? () => true : t.name === "false" ? () => false : e => e.name(t.name); };
  const go = least => { let a = one(); for (;;) { const o = all[i]?.op, r = RANK[o]; if (!r || r <= least && !(o === "?" && !least)) return a; i++; if (o === "?") { const c = a, y = go(0); need(":"); const n = go(0); a = e => c(e) ? y(e) : n(e); } else { const l = a, f = two[o], b = go(o === "^" ? r - 1 : r); a = o === "&&" ? e => l(e) && b(e) : o === "||" ? e => l(e) || b(e) : e => f(l(e), b(e)); } } };
  const f = go(0); if (i < all.length) throw Error(`“${all[i].op ?? all[i].name ?? all[i].v}” is not expected`); return f;
}
// { v } or { wrong }
export function calc(s, env) { let f = known.get(s); if (!f) { try { f = parse(s); } catch (e) { f = { wrong: e.message }; } known.set(s, f); if (known.size > 400) known.delete(known.keys().next().value); } if (f.wrong) return f; try { const v = f(env); return typeof v === "number" && !Number.isFinite(v) ? { wrong: "It is not a number" } : { v }; } catch (e) { return { wrong: e.message }; } }
const HEX = /^#([\da-f]{3}|[\da-f]{6}|[\da-f]{8})$/i, as = (v, was) => Array.isArray(was) ? +v : typeof was === "number" ? +v || 0 : typeof was === "boolean" ? !!v : /^#/.test(was) ? HEX.test(v) ? v : was : typeof v === "number" ? String(+v.toFixed(4)) : String(v);
export const show = v => typeof v === "number" ? String(+v.toFixed(2)) : String(v), isColor = v => typeof v === "string" && HEX.test(v);

export class Design extends Doc {
  get page() { return this.sheet; } set page(p) { this.sheet = p; }
  open() { Object.assign(this, FILE()); this.title = "Slow Radio"; this.back = []; this.ahead = []; this.tell("graph"); }
  get now() { return JSON.stringify({ page: this.page, screens: this.screens, els: this.els, vars: this.vars }); }
  node(id) { return (this.index ??= new Map([this.page, ...this.els].map(n => [n.id, n]))).get(id); }
  name(e) { return e.kind === "canvas" ? this.title : e.name; }
  on(screen) { return this.els.filter(e => !e.on || e.on === screen); }
  var(n) { return this.vars.find(v => v.name === n); }
  env(e, run) { const doc = this, of = (o, k) => { const v = o && doc.value(o, k, run); if (v === undefined) throw Error(`There is no ${k}`); return v; }; return { of: (n, k) => { if (n === "self") return of(e, k); const o = doc.els.find(o => o.name === n && (!o.on || o.on === (run?.screen ?? e.on))) ?? doc.els.find(o => o.name === n); if (!o) throw Error(`There is no ${n}`); return of(o, k); }, name: n => { if (run?.vars.has(n)) return run.vars.get(n); if (n === "screen") return run?.screen ?? doc.screens[0]; if (n === "time") return run ? run.time : 0; const v = doc.var(n); if (!v) throw Error(`There is no ${n}`); return v.value; } }; }
  // a setting as it is now: what Try gave it, its formula, or what was typed
  value(e, k, run) { const o = run?.over.get(e.id); if (o && k in o) return o[k]; if (k in PROPS) return PROPS[k].get(e); const own = e.kind !== "canvas" && k in e.t ? e.t[k] : e.p[k], f = e.f[k]; if (!f || (this.deep ??= 0) > 12) return own; this.deep++; const r = calc(f, this.env(e, run)); this.deep--; return r.wrong ? own : as(r.v, own); }
  // as it is drawn
  look(e, run) { const l = { kind: e.kind }; for (const k in e.p) l[k] = this.value(e, k, run); const t = l.t = e.t && !e.t.off ? { ...e.t } : { ...PLACE(), ...e.t && { pos: e.t.pos } }, o = run?.over.get(e.id); l.hidden = !!o?.hidden; if (o) for (const k in PROPS) if (k in o) PROPS[k].put(t, l, o[k]); l.ease = o?.ease; return l; }
  brief(kind, p) { return kind === "transform" ? p.pos.map((v, i) => "xy"[i] + " " + Math.round(v)).join(" · ") : kind === "button" ? `“${p.label}”${p.icon === "None" ? "" : " · " + p.icon}` : kind === "path" ? `fill color ${p.fill.toUpperCase()}` : kind === "text" ? `“${p.text}”` : kind === "slider" ? `${show(p.value)} · ${show(p.min)}–${show(p.max)}` : kind === "toggle" ? `“${p.label}”` : kind === "field" ? `“${p.hint}”` : kind === "image" ? p.file + ".webp" : p.size.join("×"); }
  about(e, n) { if (e.kind === "canvas") return `Canvas · ${e.p.size.join("×")} · ${n} elements`; if (e.kind === "path") { const c = e.p.path.match(/[LC]/g).length; return `Path · ${c > 4 ? c : c + 1} points · closed`; } return e.kind === "text" ? `Text · Inter · ${Math.round(e.p.font)} px` : e.kind === "image" ? `Image · ${e.p.w}×${e.p.h}` : KINDS[e.kind].name; }
  uses(name) { const re = new RegExp(`(?<![\\w.\\]"])${name}(?!\\w)`, "g"), all = [this.page, ...this.els]; return { all, re }; }
  // formulas and rules go on with the new name
  rename(v, to) { const { all, re } = this.uses(v.name), was = v.name, f = s => typeof s === "string" ? s.split(/("[^"]*")/).map((p, i) => i % 2 ? p : p.replace(re, to)).join("") : s; for (const e of all) { for (const k in e.f) e.f[k] = f(e.f[k]); for (const r of e.rules) { r.if = f(r.if); for (const k of ["watch", "value"]) if (r.opt[k] !== undefined) r.opt[k] = f(r.opt[k]); for (const a of r.acts) { if (a.variable === was) a.variable = to; for (const k of ["value", "by", "seconds"]) if (a[k] !== undefined) a[k] = f(a[k]); } } } v.name = to; }
  renameScreen(was, to) { this.screens[this.screens.indexOf(was)] = to; for (const e of [this.page, ...this.els]) { if (e.on === was) e.on = to; for (const r of e.rules) for (const a of r.acts) if (a.screen === was) a.screen = to; } }
  unused(name) { let i = 2, n = name; while (this.els.some(e => e.name === n)) n = `${name} ${i++}`; return n; }
  make(kind, on) { const k = kind === "rectangle" || kind === "circle" ? "path" : kind, p = Object.fromEntries(KINDS[k].rows.map(r => [r.k, structuredClone(r.v)])), acc = this.var("accent")?.type === "color"; if (k === "path") { p.path = kind === "circle" ? box(480, 480, 240) : box(640, 400); p.fill = this.var("accent")?.value ?? "#ffffff"; } if (KINDS[k].sized) { p.size = p.size.map(v => v * 2); p.font *= 2; if (p.radius) p.radius *= 2; if (k === "toggle" || k === "field") p.ink = "#ffffff"; if (k !== "button") p.ground = "#4a4287"; } const name = this.unused(kind === "rectangle" ? "Rectangle" : kind === "circle" ? "Circle" : KINDS[k].name); let i = 1; while (this.node(kind + i)) i++; return { id: kind + i, kind: k, name, on, p, t: PLACE(), f: acc && KINDS[k].sized ? { accent: "accent" } : {}, rules: [], acts: [] }; }
}
// what a rule can set of an element beside its settings
const two1 = (i, k) => ({ get: e => e.t?.[k][i] ?? 0, put: (t, l, v) => { t[k] = [...t[k]]; t[k][i] = +v || 0; } });
export const PROPS = { x: two1(0, "pos"), y: two1(1, "pos"), rotation: { get: e => e.t?.turn ?? 0, put: (t, l, v) => { t.turn = +v || 0; } }, scale: { get: e => e.t?.scale[0] ?? 1, put: (t, l, v) => { t.scale = [+v || 0, (+v || 0) * t.scale[1] / (t.scale[0] || 1)]; } }, opacity: { get: () => 1, put: (t, l, v) => { l.opacity = +v; } } };

// ---- Try: the app runs, with copies of its variables, until Stop. told(): something is different
export class Run {
  constructor(doc, screen, told) { this.doc = doc; this.told = told; this.vars = new Map(doc.vars.map(v => [v.name, v.value])); this.over = new Map(); this.was = new Map(); this.held = new Map(); this.waits = new Set(); this.beat = new Map(); this.time = 0; this.screen = screen; this.start = new Map(this.vars); this.watch(true); this.fire("screenOpens"); }
  // how the design was changed meanwhile counts at once, for what Try itself has not changed
  heard() { const { doc } = this; this.rest(); this.was.clear(); for (const v of doc.vars) { const s = this.start?.get(v.name); if (!this.vars.has(v.name) || s !== v.value) this.vars.set(v.name, v.value); } for (const n of this.vars.keys()) if (!doc.var(n)) this.vars.delete(n); this.start = new Map(doc.vars.map(v => [v.name, v.value])); if (!doc.screens.includes(this.screen)) this.screen = doc.screens[0]; this.watch(true); }
  rest() { for (const l of this.held.values()) l.reverse().forEach(f => f()); this.held.clear(); }
  get els() { return [this.doc.page, ...this.doc.on(this.screen)]; }
  rules(e, on) { return e.rules.filter(r => r.on === on && !r.off); }
  fire(on, e) { let did = false; for (const o of e ? [e] : this.els) for (const r of this.rules(o, on)) { this.go(o, r); did = true; } if (did) this.after(); return did; }
  can(e, r) { if (!r.if) return true; const c = calc(r.if, this.doc.env(e, this)); return !c.wrong && !!c.v; }
  go(e, r) { if (this.can(e, r)) this.acts(e, r.acts, 0, STATE.has(r.on) && r); }
  put(id, k, v, ease) { const o = this.over.get(id) ?? {}; if (v === undefined) delete o[k]; else o[k] = v; o.ease = ease || 0; this.over.set(id, o); }
  acts(e, acts, from, state) {
    const { doc } = this; for (let i = from; i < acts.length; i++) { const a = acts[i], num = s => { const c = calc(String(s), doc.env(e, this)); return c.wrong ? undefined : c.v; };
      if (a.do === "wait") { const t = { left: Math.max(0, +num(a.seconds) || 0), f: () => { this.acts(e, acts, i + 1); this.after(); } }; this.waits.add(t); return; }
      if (a.do === "goToScreen") { if (doc.screens.includes(a.screen)) this.open(a.screen); continue; }
      const o = a.element ? doc.els.find(o => o.id === a.element) ?? e : e; if (a.do === "show" || a.do === "hide") { this.put(o.id, "hidden", a.do === "hide"); continue; }
      const now = a.variable ? this.vars.get(a.variable) : doc.value(o, a.property, this), to = a.do === "set" ? num(a.value) : (v => v === undefined ? v : two["+"](now, v))(num(a.by)); if (to === undefined || now === undefined) continue;
      if (a.variable) { if (state) this.keep(state, () => this.vars.set(a.variable, now)); this.vars.set(a.variable, as(to, now)); } else { const had = this.over.get(o.id), old = had && a.property in had ? had[a.property] : undefined; if (state) this.keep(state, () => this.put(o.id, a.property, old, a.ease)); this.put(o.id, a.property, as(to, now), a.ease); } }
  }
  keep(r, f) { this.held.get(r)?.push(f) ?? this.held.set(r, [f]); }
  // it is under the pointer, or held down
  state(on, e, yes) { for (const r of this.rules(e, on)) if (yes) this.held.has(r) || this.go(e, r); else { this.held.get(r)?.reverse().forEach(f => f()); this.held.delete(r); } this.after(); }
  open(s) { if (s === this.screen) return; this.rest(); this.screen = s; this.moved = true; this.fire("screenOpens"); }
  // the user moved a slider, flipped a switch or typed
  edit(e, k, v) { this.put(e.id, k, v); this.fire("edited", e); if (e.f[k]) this.put(e.id, k, undefined); this.after(); }
  after() { this.watch(); this.told(); }
  watch(first) { for (let i = 0; i < 9; i++) { let again; for (const e of this.els) for (const r of e.rules) { if (r.off || r.on !== "becomes" && r.on !== "changes") continue; const c = calc(r.opt.watch || "0", this.doc.env(e, this)), v = c.wrong ? undefined : r.on === "changes" ? c.v : c.v == calc(r.opt.value || "0", this.doc.env(e, this)).v, old = this.was.get(r); this.was.set(r, v); if (first || old === undefined || v === old || r.on === "becomes" && !v) continue; this.go(e, r); again = true; } if (!again) return; } }
  get lasts() { return this.waits.size > 0 || [this.doc.page, ...this.doc.els].some(e => e.rules.some(r => r.on === "every" && !r.off)); }
  tick(dt) { this.time += dt; let did; for (const w of [...this.waits]) if ((w.left -= dt) <= 0) { this.waits.delete(w); w.f(); } for (const e of this.els) for (const r of this.rules(e, "every")) { const s = Math.max(.05, +r.opt.seconds || 1); let t = (this.beat.get(r) ?? 0) + dt; if (t >= s) { t = Math.min(t - s, s); this.go(e, r); did = true; } this.beat.set(r, t); } if (did) this.after(); }
}

// ---- where an element is on the page
const sizes = new Map(), paths = d => { let s = sizes.get(d); if (!s) { const n = d.match(/-?\d+\.?\d*/g).map(Number); let w = 0, h = 0; n.forEach((v, i) => i % 2 ? h = Math.max(h, v) : w = Math.max(w, v)); sizes.set(d, s = [w, h]); } return s; };
export const sizeOf = (l, seen) => l.size ?? (l.kind === "path" ? paths(l.path) : l.kind === "image" ? [l.w, l.h] : seen ?? [l.font, l.font]);
// a point from its middle, turned, scaled and sheared: to the page, and back
export function frame(l, seen) { const [w, h] = sizeOf(l, seen), { pos: [x, y], turn, shear: [a, b], scale: [sx, sy] } = l.t, cx = x + w / 2, cy = y + h / 2, r = turn * M.PI / 180, c = M.cos(r), s = M.sin(r), A = c * sx - s * sy * b, B = s * sx + c * sy * b, C = c * sx * a - s * sy, D = s * sx * a + c * sy, det = A * D - B * C || 1e-9; return { w, h, cx, cy, c, s, sx, sy, turn, out: (u, v) => [cx + A * u + C * v, cy + B * u + D * v], in: (px, py) => { const X = px - cx, Y = py - cy; return [(D * X - C * Y) / det, (A * Y - B * X) / det]; } }; }
export const bounds = f => { const p = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([u, v]) => f.out(u * f.w / 2, v * f.h / 2)), x = p.map(q => q[0]), y = p.map(q => q[1]); return { p, x: M.min(...x), y: M.min(...y), r: M.max(...x), b: M.max(...y) }; };
