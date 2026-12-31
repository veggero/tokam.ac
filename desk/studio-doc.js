// A project of Plasma Studio: its nodes, the wires between them, and what can be undone.
import { sizeOf, NOWHERE } from "./studio-gl.js";
export const BLUE = "#3daee9";
export const FLOWS = [["Visual", BLUE], ["Audio", "#27ae60"], ["Number", "#9aa3ab"], ["Color", "#fdbc4b"], ["Text", "#e93a9a"], ["Mask", "#d9dde1"], ["3D", "#7b6ff0"]];
const color = (l, v, k = "fill") => ({ k, l, type: "color", v }), num = (k, l, v, from, to, o) => ({ k, l, type: "num", v, from, to, ...o }), two = (k, l, v, from, to, o) => ({ k, l, type: "two", v, from, to, ...o }), pct = { pct: true }, px = { unit: " px" }, free = { free: true, unit: " px" }, center = two("center", "Center", [.5, .5], 0, 1, pct);
// name, family, color, icon and settings: as the program has them. in: takes a picture. of: names of the two fields of a pair
export const KINDS = {
  video: { name: "Video", title: "Night.mp4", fam: "Media", col: "#3daee9", icon: "video-x-generic", out: "Video", rows: [] },
  circle: { name: "Circle", fam: "Vector", col: "#e93a9a", icon: "draw-circle", rows: [color("Fill color", "#ffffff"), two("size", "Size", [260, 260], 1, 1920, { ...free, of: ["Width", "Height"] })] },
  rectangle: { name: "Rectangle", fam: "Vector", col: "#e93a9a", icon: "draw-rectangle", rows: [color("Fill color", "#ffffff"), two("size", "Size", [400, 240], 1, 1920, { ...free, of: ["Width", "Height"] })] },
  text: { name: "Text", fam: "Text", col: "#d6317f", icon: "draw-text", rows: [color("Fill color", "#ffffff"), { k: "text", l: "Text", type: "text", v: "Text" }, num("font", "Font size", 120, 8, 600, free)] },
  contrast: { name: "Contrast", fam: "Color", col: "#f67400", icon: "contrast", in: true, rows: [num("amount", "Contrast", 1, 0, 3), num("pivot", "Pivot", .5, 0, 1)] },
  saturation: { name: "Saturation", fam: "Color", col: "#f67400", icon: "format-fill-color", in: true, rows: [num("amount", "Saturation", 1, 0, 3)] },
  blur: { name: "Blur", fam: "Effect", col: "#9b59b6", icon: "blur", in: true, rows: [num("radius", "Radius", 10, 0, 200, px), { k: "repeat", l: "Repeat edges", type: "check", v: false }] },
  aberration: { name: "Chromatic Aberration", fam: "Effect", col: "#9b59b6", icon: "lensautofix", in: true, rows: [num("amount", "Amount", .2, -1, 1, pct), center] },
  vignette: { name: "Vignette", fam: "Effect", col: "#9b59b6", icon: "antivignetting", in: true, rows: [num("amount", "Amount", .5, -1, 1, pct), num("radius", "Radius", .2, 0, 1, pct), num("falloff", "Falloff", .4, 0, 1, pct), center] },
  pixelate: { name: "Pixelate", fam: "Effect", col: "#9b59b6", icon: "pixelate", in: true, rows: [num("cell", "Cell size", 12, 1, 100, px)] },
  canvas: { name: "Canvas", fam: "Group", col: "#d68910", icon: "dialog-layers", in: true, many: true, rows: [two("size", "Page size", [1920, 1080], 16, 4096, { ...free, of: ["Width", "Height"] }), color("Page color", "#ffffff")] },
  // (no card: it lies on the wire that it moves)
  transform: { name: "Transform", fam: "Geometry", col: "#16a085", icon: "transform-browse", rows: [two("pos", "Position", [0, 0], -4096, 4096, free), num("turn", "Rotation", 0, -360, 360, { unit: "°", free: true }), two("scale", "Scale", [1, 1], .05, 8, { unit: "×", free: true, step: .01, of: ["Horizontal", "Vertical"] })] },
};
export const EFFECTS = ["contrast", "saturation", "blur", "aberration", "vignette", "pixelate"], SOURCES = ["video", "text", "rectangle", "circle"];
export const fresh = kind => Object.fromEntries(KINDS[kind].rows.map(r => [r.k, structuredClone(r.v)]));
export const same = (a, b) => JSON.stringify(a) === JSON.stringify(b), nice = v => +v.toFixed(4);
// a value as its field shows it: [number, unit]
export const says = (r, v) => { if (r.pct) return [(r.from < 0 && v > 0 ? "+" : "") + +(v * 100).toFixed(1), "%"]; if (r.digits !== undefined) { const n = (v / (r.per ?? 1)).toFixed(r.digits); return [(r.sign && v > 0 ? "+" : "") + (r.free ? +n : n), r.unit ?? ""]; } if (r.unit) return [(r.sign && v > 0 ? "+" : "") + +v.toFixed(r.unit === "×" ? 2 : 1), r.unit]; return [v.toFixed(2), ""]; };
const hex = c => c.slice(1).toUpperCase();

const N = (id, kind, x, y, p) => ({ id, kind, x, y, p: { ...fresh(kind), ...p } }), L = (id, from, to, place) => ({ id, from, to, ...place && { place: { ...structuredClone(NOWHERE), ...place } } });
export const SAMPLE = () => ({ nodes: [N("video1", "video", 0, 0), N("contrast1", "contrast", 220, 0, { amount: 1.3 }), N("aberration1", "aberration", 440, 0, { amount: .4 }), N("circle1", "circle", 0, 220, { fill: "#ffe9d2" }), N("blur1", "blur", 220, 220, { radius: 24 }), N("text1", "text", 220, 360, { text: "Night sky", font: 170 }), N("canvas1", "canvas", 680, 100, { fill: "#ffffff" })],
  links: [L(1, "video1", "contrast1"), L(2, "contrast1", "aberration1"), L(3, "aberration1", "canvas1"), L(4, "circle1", "blur1"), L(5, "blur1", "canvas1", { pos: [1240, 170] }), L(6, "text1", "canvas1", { pos: [150, 770] })] });
export const EMPTY = () => ({ nodes: [N("canvas1", "canvas", 0, 0)], links: [] });

export class Doc {
  constructor() { this.heard = new Set(); this.open(SAMPLE()); }
  // what: "graph" when nodes or wires changed, "value" for a setting, "place" for a card that moved
  tell(what) { this.index = null; this.heard.forEach(f => f(what)); }
  open(d) { Object.assign(this, d); this.title = "Night sky"; this.back = []; this.ahead = []; this.saved = null; this.tell("graph"); }
  get now() { return JSON.stringify({ nodes: this.nodes, links: this.links }); }
  // one step for undo, however many changes a gesture makes: begin(), then done()
  begin(name) { if (this.was) this.done(); this.was = [name, this.now]; } done() { const w = this.was; this.was = null; if (!w || w[1] === this.now) return false; this.back.push(w); this.ahead = []; if (this.back.length > 100) this.back.shift(); this.tell("steps"); return true; }
  drop() { const w = this.was; this.was = null; if (w && w[1] !== this.now) { Object.assign(this, JSON.parse(w[1])); this.tell("graph"); } }
  edit(name, f, what = "graph") { this.begin(name); f(); this.tell(what); this.done(); }
  step(from, to) { if (this.was) this.done(); const s = from.pop(); if (!s) return; to.push([s[0], this.now]); Object.assign(this, JSON.parse(s[1])); this.tell("graph"); return s[0]; }
  undo() { return this.step(this.back, this.ahead); } redo() { return this.step(this.ahead, this.back); }
  node(id) { return (this.index ??= new Map(this.nodes.map(n => [n.id, n]))).get(id); }
  into(n) { return this.links.filter(l => l.to === n.id).map(link => ({ link, node: this.node(link.from) })); } from(n) { return this.links.filter(l => l.from === n.id).map(link => ({ link, node: this.node(link.to) })); }
  get page() { return this.nodes.find(n => n.kind === "canvas"); }
  name(n) { return n.kind === "video" ? "Night.mp4" : KINDS[n.kind].name; }
  // everything that is behind a node
  behind(n, set = new Set()) { if (!set.has(n)) { set.add(n); for (const { node } of this.into(n)) this.behind(node, set); } return set; }
  source(n) { for (let k = n, i = 0; i < 99; i++) { const p = KINDS[k.kind].many ? null : this.into(k)[0]?.node; if (!p) return k; k = p; } return n; }
  can(a, b) { return a !== b && !!KINDS[b.kind].in && a.kind !== "canvas" && !this.behind(a).has(b); }
  // the chain that a node is in: where it comes from, its effects, and the wire into the canvas
  chain(n) { const s = this.source(n), all = [s]; let link; for (let k = s; ;) { const to = this.from(k), next = to.find(t => this.behind(n).has(t.node)) ?? to[0]; if (!next) break; if (KINDS[next.node.kind].many) { link = next.link; break; } all.push(k = next.node); } return { all, link }; }
  // nodes that reach the picture
  get seen() { const s = new Set(), p = this.page; if (p) this.behind(p, s); return s; }
  fresh(kind) { let i = 1; while (this.node(kind + i)) i++; return kind + i; } nextLink() { return Math.max(0, ...this.links.map(l => l.id)) + 1; }
  connect(a, b, at) { const many = KINDS[b.kind].many, l = { id: this.nextLink(), from: a.id, to: b.id }; if (!many) this.links = this.links.filter(l => l.to !== b.id); this.insert(l, at); this.index = null; return l; }
  // the wires into the canvas are in the order in which it draws
  insert(l, at) { const own = this.links.filter(o => o.to === l.to), before = at === undefined ? null : own[at]; before ? this.links.splice(this.links.indexOf(before), 0, l) : this.links.push(l); }
  cut(link) { this.links = this.links.filter(l => l !== link && l.id !== link.id); }
  // without a node in the middle, what came in goes on to where it went
  remove(nodes) { for (const n of nodes) { const i = this.into(n)[0], out = this.links.filter(l => l.from === n.id); if (i && KINDS[n.kind].in && !KINDS[n.kind].many) for (const l of out) l.from = i.node.id; this.links = this.links.filter(l => l.from !== n.id && l.to !== n.id); this.nodes = this.nodes.filter(k => k !== n); this.index = null; } }
  summary(n) { const [w, h] = n.kind === "video" ? [] : KINDS[n.kind].in && n.kind !== "canvas" ? [] : sizeOf(n).map(Math.round), k = KINDS[n.kind], s = this.source(n); if (n.kind === "video") return "Video · 1080p H.264 · 60 s"; if (n.kind === "text") return `Text · Noto Sans · ${Math.round(n.p.font)} px`; if (n.kind === "canvas") { const c = this.into(n).length; return `Canvas · ${w}×${h} · ${c} element${c === 1 ? "" : "s"}`; } if (!k.in) return `${k.name} · ${w}×${h}`; return k.fam + (s === n ? "" : ` · on ${this.name(s)}`); }
  // next to the name of a section that is closed: what is not as it comes
  brief(kind, p) { if (kind === "video") return "Night.mp4"; const k = KINDS[kind], rows = k.rows.filter(r => !same(p[r.k], r.v)); if (kind === "transform") return `x ${Math.round(p.pos[0])} · y ${Math.round(p.pos[1])}`; if (k.in && rows.length === 1 && rows[0].type === "num" && rows[0] === k.rows[0]) return says(rows[0], p[rows[0].k]).join(""); return rows.map(r => r.type === "text" ? p[r.k] : r.type === "check" ? r.l.toLowerCase() : `${r.l.toLowerCase()} ${r.type === "color" ? "#" + hex(p[r.k]) : [p[r.k]].flat().map(v => says(r, v).join("")).join(", ")}`).join(" · "); }
}
