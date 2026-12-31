// Northern Shores: a film of half a minute on six lanes. Everything is counted in its frames, 30 a second.
import { Doc, KINDS, same, says } from "./studio-doc.js";
export const FPS = 30, SIZE = [1920, 1080], REEL = 300, NOWHERE = { pos: [0, 0], turn: 0, scale: [1, 1] };
// The footage: slow moves over still pictures. size: of the picture, in pixels of the film; zoom, pan: from the first frame of its ten seconds to the last
const reel = (name, pic, size, zoom, pan) => ({ name, pic, size, zoom, pan, kind: "video", long: REEL }), sound = (name, level, long) => ({ name, level, long, kind: "audio" });
const W = [2560, 1600];
export const FILES = {
  score: sound("Score.mp3", "score", 4890), waves: sound("Waves.wav", "waves", 360), birds: sound("Birdsong.wav", "birds", 240), wind: sound("Mountain wind.wav", "wind", 360),
  sun: reel("Midnight sun.mp4", 1, W, [.78, .84], [0, 20]), pier: reel("Pier.mp4", 6, W, [.78, .86], [-40, 0]), kite: reel("Kite.mp4", 5, W, [.92, .8], [30, 0]), forest: reel("Forest path.mp4", 2, W, [.78, .94], [0, 0]),
  summit: reel("Summit.mp4", 3, [5120, 2880], [.42, .38], [0, -20]), fog: reel("Fog.mp4", 4, W, [.8, .86], [40, 0]), leaves: reel("Leaves.mp4", 7, W, [.94, .8], [0, 0]), harbor: reel("Harbor.mp4", 0, W, [.8, .88], [-60, 0]),
};
export const MODES = ["Crossfade", "Wipe", "Slide", "Dip to Black", "Dip to White", "Iris", "Clock", "Zoom"], ANIMATIONS = ["None", "Typewriter", "Fade", "Pop", "Rise", "Blur"];
export const HUES = { video: "#3daee9", audio: "#27ae60", graphics: "#9b59b6" };

const num = (k, l, v, from, to, o) => ({ k, l, type: "num", v, from, to, ...o }), pick = (k, l, v, of) => ({ k, l, type: "film.pick", v, of }), pct = { pct: true }, free = { free: true, unit: " px" }, color = (k, l, v) => ({ k, l, type: "color", v });
const flat = [0, 1], line = () => [0, 1, 2, 3].map(() => [[0, 0], [1, 1]]);
// the settings that only this document has, next to those of the nodes
Object.assign(KINDS, {
  "film.clip": { name: "Video", fam: "Media", col: "#3daee9", icon: "video-x-generic", rows: [] },
  "film.sound": { name: "Audio", fam: "Media", col: "#27ae60", icon: "audio-x-generic", rows: [] },
  "film.pair": { name: "Transition", fam: "Media", col: "#3daee9", icon: "auto-transition", rows: [pick("mode", "Mode", "Crossfade", MODES), num("over", "Overlap", 30, 2, 90, { unit: " s", per: FPS, digits: 2, step: 1 })] },
  "film.text": { name: "Text", fam: "Text", col: "#d6317f", icon: "draw-text", rows: [{ k: "text", l: "Text", type: "text", v: "Text" }, num("font", "Font size", 64, 8, 400, free), num("space", "Letter spacing", 0, -.2, 1, { digits: 2 }), color("fill", "Fill color", "#ffffff"), pick("anim", "Animation", "None", ANIMATIONS), num("long", "Duration", 21, 1, 90, { unit: " s", per: FPS, digits: 2, step: 1 }), num("stagger", "Stagger", .5, 0, 1)] },
  "film.exposure": { name: "Exposure", fam: "Color", col: "#f67400", icon: "brightness-high", in: true, rows: [num("ev", "Exposure", 0, -3, 3, { unit: " EV", digits: 2, sign: true, step: .01 }), { k: "wheels", l: "Wheels", type: "film.wheels", v: { lift: [0, 0, 0], gamma: [1, 1, 1], gain: [1, 1, 1], offset: [0, 0, 0] } }] },
  "film.curves": { name: "RGB Curves", fam: "Color", col: "#f67400", icon: "adjustcurves", in: true, rows: [{ k: "curves", l: "Curves", type: "film.curves", v: line() }] },
  "film.shadow": { name: "Drop Shadow", fam: "Effect", col: "#9b59b6", icon: "layer-bottom", in: true, rows: [{ k: "off", l: "Offset", type: "two", v: [0, 4], from: -200, to: 200, ...free }, num("radius", "Radius", 20, 0, 50), color("fill", "Color", "#000000"), num("alpha", "Opacity", .5, 0, 1, pct)] },
  "film.volume": { name: "Audio Volume", fam: "Audio", col: "#27ae60", icon: "audio-volume-low", in: true, rows: [num("volume", "Volume", 1, 0, 1, pct)] },
});
export const EFFECTS = ["film.exposure", "film.curves", "saturation", "contrast", "vignette", "blur", "aberration"];
export const fresh = kind => Object.fromEntries(KINDS[kind].rows.map(r => [r.k, structuredClone(r.v)]));

const fx = (kind, p) => ({ kind, p: { ...fresh(kind), ...p } }), T = s => Math.round(s * FPS);
const shot = (file, lane, t, s, d, ...e) => ({ kind: "video", file, lane, t: T(t), s: T(s), d: T(d), fx: e }), heard = (file, t, d, volume) => ({ kind: "audio", file, lane: file === "score" ? "music" : "ambience", t: T(t), s: file === "score" ? 600 : 0, d: T(d), fx: [fx("film.volume", { volume })] });
const title = (text, lane, t, d, pos, p) => ({ kind: "text", lane, t: T(t), d: T(d), s: 0, p: { ...fresh("film.text"), text, ...p }, place: { ...structuredClone(NOWHERE), pos }, fx: [fx("film.shadow", { radius: 40, alpha: .55 })] });
const HARBOR = [fx("film.exposure", { ev: .22, wheels: { lift: [-.012, 0, .03], gamma: [1.07, 1, .95], gain: [1.16, 1.03, .9], offset: [.006, 0, -.004] } }), fx("film.curves", { curves: [[[0, .015], [.25, .2], [.5, .52], [.75, .82], [1, 1]], [[0, 0], [.3, .27], [.7, .74], [1, .98]], [[0, 0], [.5, .49], [1, .97]], [[0, .05], [.35, .36], [.7, .66], [1, .9]]] }), fx("vignette")];
const NORTHERN = () => structuredClone({
  // from the top down, as the timeline shows them
  lanes: [["titles", "Titles", "graphics"], ["tagline", "Tagline", "graphics"], ["broll", "B-roll", "video"], ["main", "Main", "video"], ["ambience", "Ambience", "audio"], ["music", "Music", "audio"]].map(([id, name, kind]) => ({ id, name, kind })),
  clips: [title("NORTHERN SHORES", "titles", 4.9, 3.9, [201, 120], { font: 130, weight: 700, space: .08, anim: "Rise" }), title("Day 2  ·  Into the woods", "titles", 12.9, 3, [130, 860], { weight: 600, space: .01, anim: "Fade" }), title("Day 5  ·  2,214 m", "titles", 17.2, 3, [130, 860], { weight: 600, space: .01, anim: "Fade" }),
    title("A summer above the Arctic Circle", "tagline", 5.6, 3.2, [573, 290], { font: 44, weight: 500, space: .02, fill: "#ffe3b8", anim: "Fade" }), shot("pier", "broll", 9, 0, 2.6), shot("kite", "broll", 22.4, .5, 2.8),
    shot("sun", "main", 0, 0, 4), shot("harbor", "main", 4, .8, 8.2, ...HARBOR), shot("forest", "main", 12.2, .5, 4.3, fx("saturation", { amount: 1.15 })),
    { kind: "pair", lane: "main", t: T(16.5), d: 276, s: 0, a: { file: "summit", s: 0, d: 150 }, b: { file: "fog", s: 0, d: 156 }, p: { mode: "Slide", over: 30 }, fx: [] }, shot("leaves", "main", 25.7, 1, 4.3, fx("saturation", { amount: 1.15 })),
    heard("waves", 3.6, 7.8, .9), heard("birds", 12, 4.7, .7), heard("wind", 16.7, 8.6, .8), heard("score", 0, 30, .8)].map((c, i) => ({ id: i + 1, place: NOWHERE, ...c, fx: c.fx.map((f, k) => ({ ...f, id: `${i + 1}.${k}` })) })),
  marks: [[4.9, "#f67400", "Title"], [12.2, "#27ae60", "Forest"], [16.5, "#3daee9", "Summit"]].map(([t, col, name], i) => ({ id: i + 1, t: T(t), col, name })),
});

export class Film extends Doc {
  open() { super.open(NORTHERN()); }
  get now() { return JSON.stringify({ lanes: this.lanes, clips: this.clips, marks: this.marks }); }
  lane(id) { return this.lanes.find(l => l.id === id); } clip(id) { return this.clips.find(c => c.id === id); } on(lane) { return this.clips.filter(c => c.lane === lane).sort((a, b) => a.t - b.t); }
  get end() { return Math.max(FPS, ...this.clips.map(c => c.t + c.d)); }
  id() { return Math.max(0, ...this.clips.map(c => c.id), ...this.marks.map(m => m.id)) + 1; } laneId() { let i = 1; while (this.lane("lane" + i)) i++; return "lane" + i; }
  label(c) { return c.kind === "text" ? c.p.text : c.kind === "pair" ? `${FILES[c.a.file].name} → ${FILES[c.b.file].name}` : FILES[c.file].name; }
  sort(c) { return c.kind === "audio" ? "audio" : c.kind === "text" ? "graphics" : "video"; }
  takes(lane, c) { return (lane.kind === "audio") === (c.kind === "audio"); }
  // another overlap: the clips give or take what it needs, the transition stays as long as it is
  tell(what) { if (what === "value") for (const c of this.clips) if (c.kind === "pair") { let n = c.p.over - (c.a.d + c.b.d - c.d); if (!n) continue; const { a, b } = c, x = Math.min(n > 0 ? Math.ceil(n / 2) : Math.floor(n / 2), FILES[a.file].long - a.s - a.d, c.d - 1 - a.d); a.d += x; n = Math.min(n - x, b.s, c.d - 1 - b.d); b.s -= n; b.d += n; c.p.over = a.d + b.d - c.d; } super.tell(what); }
  // a lane looks like what is on it
  dress() { for (const l of this.lanes) if (l.kind !== "audio") { const c = this.on(l.id); if (c.length) l.kind = c.some(c => c.kind !== "text") ? "video" : "graphics"; } }
  free(lane, t, d, not = []) { return !this.clips.some(c => c.lane === lane && !not.includes(c.id) && c.t < t + d && c.t + c.d > t); }
  // what is left of its footage before and after it
  spare(c) { if (c.kind === "text") return [Infinity, Infinity]; if (c.kind === "pair") return [c.a.s, FILES[c.b.file].long - c.b.s - c.b.d]; return [c.s, FILES[c.file].long - c.s - c.d]; }
  least(c, side) { return c.kind === "pair" ? c.p.over + 1 - c[side < 0 ? "a" : "b"].d + c.d : 1; }
  // the left edge or the right one goes n frames further
  trim(c, side, n) { const e = c.kind === "pair" ? c[side < 0 ? "a" : "b"] : null; if (side < 0) { c.t += n; c.d -= n; if (e) { e.s += n; e.d -= n; } else if (c.kind !== "text") c.s += n; } else { c.d += n; if (e) e.d += n; } }
  // how far an edge can go. alone: the clips next to it stay where they are
  reach(c, side, alone = true) { const [l, r] = this.spare(c), on = this.on(c.lane).filter(o => o !== c), room = c.d - this.least(c, side), before = Math.max(0, ...on.filter(o => o.t < c.t).map(o => o.t + o.d)), after = Math.min(Infinity, ...on.filter(o => o.t > c.t).map(o => o.t)); return side < 0 ? [Math.max(-l, alone ? Math.min(0, before - c.t) : -c.t), room] : [-room, Math.min(r, alone ? Math.max(0, after - c.t - c.d) : Infinity)]; }
  slips(c) { if (c.kind === "text") return [0, 0]; if (c.kind === "pair") { const a = FILES[c.a.file].long - c.a.s - c.a.d, b = FILES[c.b.file].long - c.b.s - c.b.d; return [-Math.min(c.a.s, c.b.s), Math.min(a, b)]; } const [l, r] = this.spare(c); return [-l, r]; }
  slip(c, n) { for (const e of c.kind === "pair" ? [c.a, c.b] : [c]) e.s += n; }
  copy(c) { const n = structuredClone(c); n.id = this.id(); n.fx.forEach((f, k) => f.id = `${n.id}.${k}`); this.clips.push(n); return n; }
  // cut in two at a frame; not in the middle of a transition
  cuts(c, t) { const n = t - c.t; return n > 0 && n < c.d && !this.lane(c.lane).lock && (c.kind !== "pair" || n <= c.a.d - c.p.over || n >= c.a.d); }
  split(c, t) {
    const n = t - c.t, m = this.copy(c); m.t = t; m.d = c.d - n; c.d = n; if (c.kind !== "pair") { if (c.kind !== "text") m.s += n; return m; }
    const one = (o, e) => { o.kind = "video"; o.file = e.file; o.s = e.s; delete o.a; delete o.b; delete o.p; }, { a, b, p } = structuredClone(c), k = n - (a.d - p.over);
    if (k <= 0) { one(c, a); m.a.s += n; m.a.d -= n; if (!k) { one(m, b); m.s = b.s; } } else { c.b.d = k; one(m, { file: b.file, s: b.s + k }); } return m;
  }
  // two clips that touch go over into each other: each brings some of what it left out
  meets(c) { const n = this.on(c.lane).find(o => o.t === c.t + c.d); return c.kind === "video" && n?.kind === "video" && !this.lane(c.lane).lock && Math.min(15, this.spare(c)[1], c.d - 2, this.spare(n)[0], n.d - 2) > 0 ? n : null; }
  join(c) { const n = this.meets(c), h = Math.min(15, this.spare(c)[1], c.d - 2, this.spare(n)[0], n.d - 2); Object.assign(c, { kind: "pair", a: { file: c.file, s: c.s, d: c.d + h, fx: c.fx }, b: { file: n.file, s: n.s - h, d: n.d + h, fx: n.fx }, d: c.d + n.d, p: { mode: "Crossfade", over: 2 * h }, fx: [] }); delete c.file; this.clips = this.clips.filter(o => o !== n); return c; }
  part(c) { const { a, b, p } = c, h = p.over / 2 | 0, m = this.copy(c); Object.assign(c, { kind: "video", file: a.file, s: a.s, d: a.d - h, fx: a.fx ?? [] }); const cut = p.over - h; Object.assign(m, { kind: "video", file: b.file, s: b.s + cut, d: b.d - cut, t: c.t + c.d, fx: b.fx ?? [] }); for (const o of [c, m]) { delete o.a; delete o.b; delete o.p; } return m; }
  brief(kind, p) {
    if (kind === "film.curves") { const s = p.curves.filter(c => c.length > 2 || !same(c, line()[0])); if (!s.length) return ""; const all = s.flat().filter(([x, y]) => Math.abs(x - y) >= .01), low = all.some(([x, y]) => x < .5 && y < x), high = all.some(([x, y]) => x > .5 && y > x); return low && high ? "S-curve" : `${all.length} point${all.length === 1 ? "" : "s"}`; }
    if (kind === "film.exposure") return p.ev ? says(KINDS[kind].rows[0], p.ev).join("") : ""; if (kind === "film.pair") return p.mode; if (kind === "film.text") return p.text; if (kind === "film.shadow") return ""; if (kind === "transform" && same([p.pos, p.turn, p.scale], [[0, 0], 0, [1, 1]])) return ""; if (kind === "film.clip" || kind === "film.sound") return p.name; if (kind === "film.volume") return says(KINDS[kind].rows[0], p.volume).join(""); return super.brief(kind, p);
  }
}

// ---- curves: through their points and never past them (Fritsch and Carlson), 256 values each
export function curve(p) {
  p = [...p].sort((a, b) => a[0] - b[0]); const n = p.length, x = p.map(q => q[0]), y = p.map(q => q[1]), h = [], d = [], m = []; for (let i = 0; i < n - 1; i++) { h[i] = Math.max(1e-6, x[i + 1] - x[i]); d[i] = (y[i + 1] - y[i]) / h[i]; }
  const end = (h0, h1, d0, d1) => { let s = ((2 * h0 + h1) * d0 - h0 * d1) / (h0 + h1); if (s * d0 <= 0) s = 0; else if (d0 * d1 <= 0 && Math.abs(s) > 3 * Math.abs(d0)) s = 3 * d0; return s; };
  if (n === 2) m[0] = m[1] = d[0]; else if (n > 2) { for (let i = 1; i < n - 1; i++) { if (d[i - 1] * d[i] <= 0) m[i] = 0; else { const a = 2 * h[i] + h[i - 1], b = h[i] + 2 * h[i - 1]; m[i] = (a + b) / (a / d[i - 1] + b / d[i]); } } m[0] = end(h[0], h[1], d[0], d[1]); m[n - 1] = end(h[n - 2], h[n - 3], d[n - 2], d[n - 3]); }
  return u => { if (n === 1 || u <= x[0]) return y[0]; if (u >= x[n - 1]) return y[n - 1]; let i = 0; while (u > x[i + 1]) i++; const t = (u - x[i]) / h[i], s = 1 - t; return Math.min(1, Math.max(0, (1 + 2 * t) * s * s * y[i] + t * s * s * h[i] * m[i] + t * t * (3 - 2 * t) * y[i + 1] - t * t * s * h[i] * m[i + 1])); };
}

