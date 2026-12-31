// What Plasma Studio renders: its document, drawn by the graphics card, node after node. The effects are the ones of the program
// (their shaders, line by line); the film is the night in time lapse of film.js, but at any moment of it.
export const LENGTH = 60, FILM = [1920, 1080];
const rnd = s => () => (s = Math.imul(s ^ s >>> 15, 2246822519) + 1 | 0, ((s ^ s >>> 13) >>> 0) / 4294967296);
const STARS = (r => Array.from({ length: 620 }, () => ({ r: Math.sqrt(r()) * 1.25, a: r() * 6.2832, m: r() ** 4, t: r() })))(rnd(7));
const ridge = (seed, rough) => { const r = rnd(seed), p = Array.from({ length: 6 }, (_, i) => [r() * 6.28, (i + 1) ** 1.25 * (1 + r()), rough / (i + 1) ** 1.05]); return x => p.reduce((s, [o, f, a]) => s + (1 - Math.abs(Math.sin(x * f + o))) ** 1.25 * a, 0); };
const HILLS = [[ridge(3, .2), .2, .19], [ridge(11, .13), .12, .11], [ridge(29, .07), .04, .05]];
const pic = (w, h, f) => { const o = document.createElement("canvas"); o.width = w; o.height = h; f(o.getContext("2d")); return o; };

// the film: three pictures, of which only the one with the stars turns
export function night(W, H, hue) {
  const px = W * .66, py = H * .6, R = Math.hypot(px, py), k = Math.max(.75, H / 700), S = Math.min(2048, Math.ceil(R * 2)), z = S / 2 / R;
  const sky = pic(W, H, g => { const f = g.createLinearGradient(0, 0, 0, H); [[0, "62% 7%"], [.55, "52% 21%"], [.88, "46% 46%"], [1, "60% 66%"]].forEach(([o, c]) => f.addColorStop(o, `hsl(${hue} ${c})`)); g.fillStyle = f; g.fillRect(0, 0, W, H); });
  const stars = pic(S, S, g => { g.translate(S / 2, S / 2); g.scale(z, z); g.lineCap = "round"; for (const s of STARS) { const r = s.r * R; if (r > R) continue; g.strokeStyle = `hsl(${hue + (s.t - .5) * 90} 90% ${84 + s.m * 12}% / ${.22 + s.m * .75})`; g.lineWidth = (.7 + s.m * 1.7) * k; g.beginPath(); g.arc(0, 0, r, s.a, s.a + .05 + s.m * .1); g.stroke(); } });
  const front = pic(W, H, g => { const m = g.createLinearGradient(0, H * .62, 0, H * .92); m.addColorStop(0, "transparent"); m.addColorStop(1, "#000"); g.fillStyle = m; g.fillRect(0, H * .62, W, H * .38); g.globalCompositeOperation = "source-in"; g.drawImage(sky, 0, 0); g.globalCompositeOperation = "source-over";
    HILLS.forEach(([f, base, l], i) => { g.fillStyle = `hsl(${hue + 8 - i * 4} ${46 - i * 4}% ${l * 100}%)`; g.beginPath(); g.moveTo(0, H); for (let x = 0; x <= W + 2; x += 2) g.lineTo(x, H * (1 - base) - f(x / Math.max(W, H * 1.2) * 3.4 + i * 1.7) * H * .75); g.lineTo(W, H); g.fill(); }); });
  // the stars at a moment, [angle, how much]: the last second goes over into the first, so that it can go on without end
  const at = t => { t %= LENGTH; const x = Math.max(0, t - LENGTH + 1); return x ? [[t, 1 - x], [t - LENGTH, x]] : [[t, 1]]; };
  return { W, H, px, py, R, sky, stars, front, turns: t => at(t).map(([t, a]) => [-(t + 40) * .022, a]),
    paint(c, w, h, t) { c.setTransform(w / W, 0, 0, h / H, 0, 0); c.globalAlpha = 1; c.drawImage(sky, 0, 0); for (const [a, k] of this.turns(t)) { c.save(); c.globalAlpha = k; c.translate(px, py); c.rotate(a); c.drawImage(stars, -R, -R, 2 * R, 2 * R); c.restore(); } c.drawImage(front, 0, 0); c.setTransform(1, 0, 0, 1, 0, 0); } };
}

const FONT = `"Noto Sans", sans-serif`, LINE = 1.362, ruler = pic(1, 1, () => {}).getContext("2d");
// how large an element is before any effect, in pixels of the page
export function sizeOf({ kind, p }) {
  if (kind === "video") return FILM; if (kind !== "text") return p.size; ruler.font = `100px ${FONT}`; const all = p.text.split("\n");
  return [Math.max(1, ...all.map(l => ruler.measureText(l).width)) * p.font / 100, all.length * p.font * LINE];
}
const letters = (p, w, h, k) => pic(w, h, g => { g.scale(k, k); g.font = `${p.font}px ${FONT}`; g.fillStyle = p.fill; g.textBaseline = "alphabetic"; p.text.split("\n").forEach((l, i) => g.fillText(l, 0, p.font * (i * LINE + 1.069))); });

const VERTEX = `attribute vec2 a; uniform vec4 box; uniform vec2 page; uniform vec4 turn; varying vec2 v; void main() { v = a; vec2 q = (a - .5) * box.zw, o = vec2(q.x * turn.x - q.y * turn.y, q.x * turn.y + q.y * turn.x) + box.xy + .5 * box.zw; gl_Position = vec4(o / page * 2. - 1., 0, 1); }`;
const HEAD = `precision highp float; varying vec2 v; uniform sampler2D s; uniform vec4 p; uniform vec2 c, px; uniform vec4 col;
  vec4 at(vec2 u) { return texture2D(s, clamp(u, 0., 1.)); }
  vec4 open(vec2 u) { vec4 k = at(u); return vec4(k.a > 0. ? k.rgb / k.a : vec3(0), k.a); } vec4 shut(vec3 k, float a) { return vec4(clamp(k, 0., 1.) * a, a); }
  float in1(vec2 u) { return step(0., u.x) * step(u.x, 1.) * step(0., u.y) * step(u.y, 1.); }`;
const SHADERS = {
  copy: `gl_FragColor = at(v) * p.x;`,
  fill: `gl_FragColor = vec4(col.rgb * col.a, col.a);`,
  circle: `float d = (length((v - .5) * 2.) - 1.) / max(fwidth(length((v - .5) * 2.)), 1e-5); float a = clamp(.5 - d, 0., 1.) * col.a; gl_FragColor = vec4(col.rgb * a, a);`,
  contrast: `vec4 k = open(v); vec3 x = clamp(k.rgb, .0001, .9999); float q = pow((1. - p.y) / p.y, 1. - p.x); gl_FragColor = shut(1. / (1. + pow((1. - x) / x, vec3(p.x)) * q), k.a);`,
  saturation: `vec4 k = open(v); gl_FragColor = shut(mix(vec3(dot(k.rgb, vec3(.2126, .7152, .0722))), k.rgb, p.x), k.a);`,
  aberration: `vec2 d = v - c; float q = p.x * .02; vec4 g = at(v); gl_FragColor = vec4(at(c + d * (1. - q)).r, g.g, at(c + d * (1. + q)).b, g.a);`,
  vignette: `vec4 k = at(v); float m = smoothstep(p.y, p.y + max(p.z, 1e-4), distance(v, c)); gl_FragColor = vec4(clamp(k.rgb * (1. - m * p.x), 0., k.a), k.a);`,
  pixelate: `vec2 o = floor(v / px) * px; vec4 k = vec4(0); for (int i = 0; i < 6; i++) for (int j = 0; j < 6; j++) k += at(o + (vec2(i, j) + .5) / 6. * px); gl_FragColor = k / 36.;`,
  // (outside of it there is nothing, unless its edges go on: p.y)
  blur: `vec4 k = vec4(0); float n = 0.; for (int i = -12; i <= 12; i++) { float w = exp(-.5 * float(i * i) / (p.x * p.x)); vec2 u = v + float(i) * px; k += at(u) * w * max(p.y, in1(u)); n += w; } gl_FragColor = k / n;`,
  pad: `vec2 u = (v - c) / px; gl_FragColor = at(u) * in1(u);`,
};

export class Picture {
  constructor() {
    const el = this.el = document.createElement("canvas"); el.className = "s-picture"; el.setAttribute("role", "img"); el.setAttribute("aria-label", "The picture of the Canvas"); this.free = []; this.words = new Map(); }
  // (the graphics chip takes its time to begin: it does so after the window is there, and nothing waits for it)
  async open() {
    const { el } = this, gl = this.gl = el.getContext("webgl", { alpha: false, antialias: false, depth: false, powerPreference: "low-power" }); if (gl && gl.getExtension("OES_standard_derivatives")) { this.ready(); const many = gl.getExtension("KHR_parallel_shader_compile"), first = ["copy", "contrast", "aberration", "circle", "pad", "blur"], nap = ms => new Promise(r => setTimeout(r, ms)); for (const n of first) this.link(n); for (let i = 0; many && i < 60 && !first.every(n => gl.getProgramParameter(this.progs[n].g, many.COMPLETION_STATUS_KHR)); i++) await nap(30); for (const n of first) { this.prog(n); await nap(0); } setTimeout(() => { for (const n in SHADERS) this.link(n); }, 1500); el.addEventListener("webglcontextlost", e => { e.preventDefault(); this.lost = true; }); el.addEventListener("webglcontextrestored", () => { this.lost = false; this.free = []; this.words.clear(); this.film = null; this.ready(); this.again?.(); }); }
    else { this.gl = null; this.flat = el.getContext("2d") ?? pic(1, 1, () => {}).getContext("2d"); }   // (without WebGL: what a 2D canvas can do)
    this.on = true; this.again?.();
  }
  ready() {
    const { gl } = this, make = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); return o; }; this.quad = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, this.quad); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); this.progs = {};
    const vs = make(gl.VERTEX_SHADER, VERTEX); this.link = name => this.progs[name] ??= (() => { const g = gl.createProgram(); gl.attachShader(g, vs); gl.attachShader(g, make(gl.FRAGMENT_SHADER, `#extension GL_OES_standard_derivatives : enable\n${HEAD} void main() { ${SHADERS[name]} }`)); gl.bindAttribLocation(g, 0, "a"); gl.linkProgram(g); return { g }; })(); this.prog = name => { const o = this.link(name), { g } = o; if (o.u) return o; if (!gl.getProgramParameter(g, gl.LINK_STATUS) && !gl.isContextLost()) console.error(name, gl.getProgramInfoLog(g)); const u = o.u = {}; for (const n of ["box", "page", "turn", "s", "p", "c", "px", "col"]) u[n] = gl.getUniformLocation(g, n); return o; };
  }
  texture(w, h, src) { const { gl } = this, t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v); src ? gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, src) : gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null); return t; }
  // a sheet to draw on, used again when the picture is done
  sheet(w, h) { w = Math.max(1, Math.min(4096, Math.round(w))); h = Math.max(1, Math.min(4096, Math.round(h))); const { gl } = this, i = this.free.findIndex(s => s.w === w && s.h === h); let s; if (i >= 0) [s] = this.free.splice(i, 1); else { s = { w, h, t: this.texture(w, h), f: gl.createFramebuffer() }; gl.bindFramebuffer(gl.FRAMEBUFFER, s.f); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, s.t, 0); } this.used.push(s); return s; }
  // to: a sheet, or nothing for the page itself, which lies upside down
  draw(name, to, src, { p = [1, 0, 0, 0], c = [0, 0], px = [0, 0], col = [0, 0, 0, 0], box, turn = [1, 0], over, clear } = {}) {
    const { gl } = this, w = to?.w ?? this.el.width, h = to?.h ?? this.el.height; gl.bindFramebuffer(gl.FRAMEBUFFER, to?.f ?? null); gl.viewport(0, 0, w, h); if (clear) { gl.clearColor(...clear); gl.clear(gl.COLOR_BUFFER_BIT); } over ? (gl.enable(gl.BLEND), gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA)) : gl.disable(gl.BLEND); if (!name) return;
    const { g, u } = this.prog(name); gl.useProgram(g); if (src) { gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, src); gl.uniform1i(u.s, 0); } box ??= [0, 0, w, h]; gl.uniform4f(u.box, box[0], box[1] - (to ? 0 : h), box[2], box[3]); gl.uniform2f(u.page, w, to ? h : -h); gl.uniform4f(u.turn, turn[0], turn[1], 0, 0); gl.uniform4f(u.p, ...p); gl.uniform2f(u.c, ...c); gl.uniform2f(u.px, ...px); gl.uniform4f(u.col, ...col); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }
  // { s: its sheet, x, y, w, h: where that is, in pixels of the page around the element's own corner }
  node(n, doc, k, t) {
    const { p } = n;
    if (n.kind === "video") { const f = this.films(k), s = this.sheet(FILM[0] * k, FILM[1] * k), z = s.w / f.W; this.draw("copy", s, f.t.sky); for (const [a, q] of f.turns(t)) this.draw("copy", s, f.t.stars, { p: [q, 0, 0, 0], box: [(f.px - f.R) * z, (f.py - f.R) * z, 2 * f.R * z, 2 * f.R * z], turn: [Math.cos(a), Math.sin(a)], over: true }); this.draw("copy", s, f.t.front, { over: true }); return { s, x: 0, y: 0, w: FILM[0], h: FILM[1] }; }
    if (n.kind === "canvas") return null; if (FLAT.has(n.kind)) { const [w, h] = sizeOf(n), s = this.sheet(Math.ceil(w * k), Math.ceil(h * k)); if (n.kind === "text") this.draw("copy", s, this.text(p, s.w, s.h, k)); else this.draw(n.kind === "circle" ? "circle" : "fill", s, null, { col: rgba(p.fill) }); return { s, x: 0, y: 0, w: s.w / k, h: s.h / k }; }
    const from = doc.into(n)[0]; if (!from) return null; const e = this.node(from.node, doc, k, t); if (!e || n.off) return e; const same = () => this.sheet(e.s.w, e.s.h), one = (name, o) => { const s = same(); this.draw(name, s, e.s.t, o); return { ...e, s }; };
    if (n.kind === "contrast") return one("contrast", { p: [p.amount, Math.min(.999, Math.max(.001, p.pivot)), 0, 0] }); if (n.kind === "saturation") return one("saturation", { p: [p.amount, 0, 0, 0] });
    if (n.kind === "aberration") return one("aberration", { p: [p.amount, 0, 0, 0], c: p.center }); if (n.kind === "vignette") return one("vignette", { p: [p.amount, p.radius, p.falloff, 0], c: p.center }); if (n.kind === "pixelate") return one("pixelate", { px: [p.cell / e.w, p.cell / e.h] });
    if (n.kind === "blur") {
      if (p.radius < .05) return e; const pad = p.repeat ? 0 : Math.ceil(p.radius * k / 16) * 16 / k, w = e.w + 2 * pad, h = e.h + 2 * pad; let sigma = p.radius * k / 2.5, W = w * k, H = h * k, s = this.sheet(W, H); this.draw("pad", s, e.s.t, { c: [pad / w, pad / h], px: [e.w / w, e.h / h] });
      // (the room around it grows in steps, so that its sheets are used again) a wide one is made of a smaller picture, which nobody can tell
      while (sigma > 4.2) { W /= 2; H /= 2; sigma /= 2; const o = this.sheet(W, H); this.draw("copy", o, s.t); s = o; } for (const d of [[1 / s.w, 0], [0, 1 / s.h]]) { const o = this.sheet(s.w, s.h); this.draw("blur", o, s.t, { p: [Math.max(.05, sigma), p.repeat ? 1 : 0, 0, 0], px: d }); s = o; } return { s, x: e.x - pad, y: e.y - pad, w, h };
    }
    return e;
  }
  films(k) { const { gl } = this, w = Math.min(1920, Math.max(256, Math.ceil(1920 * k / 128) * 128)), key = w + "/" + this.hue; if (this.film?.key !== key) { if (this.film) for (const t of Object.values(this.film.t)) gl.deleteTexture(t); const f = this.film = night(w, w * 9 / 16, this.hue); f.key = key; f.t = { sky: this.texture(0, 0, f.sky), stars: this.texture(0, 0, f.stars), front: this.texture(0, 0, f.front) }; } return this.film; }
  text(p, w, h, k) { const key = [p.text, p.font, p.fill, w, h].join("\n"); let t = this.words.get(key); if (!t) { this.words.set(key, t = this.texture(0, 0, letters(p, w, h, k))); if (this.words.size > 4) { const old = this.words.keys().next().value; this.gl.deleteTexture(this.words.get(old)); this.words.delete(old); } } return t; }
  size(w, h) { w = Math.max(2, Math.round(w)); h = Math.max(2, Math.round(h)); if (this.el.width !== w || this.el.height !== h) { this.el.width = w; this.el.height = h; for (const s of this.free) { this.gl.deleteTexture(s.t); this.gl.deleteFramebuffer(s.f); } this.free = []; return true; } }
  render(doc, page, t) {
    if (this.lost || !this.on) return; if (!this.gl) return this.plain(doc, page, t); const [w] = page.p.size, k = this.el.width / w; this.used = []; const layers = doc.into(page).map(l => ({ l, e: this.node(l.node, doc, k, t) })); this.draw("", null, null, { clear: rgba(page.p.fill) });
    for (const { l, e } of layers) if (e) { const q = l.link.place ?? NOWHERE, a = q.off ? NOWHERE : q, [sx, sy] = a.scale, r = a.turn * Math.PI / 180, W = e.w * sx, H = e.h * sy; this.draw("copy", null, e.s.t, { box: [(a.pos[0] + e.x + (e.w - W) / 2) * k, (a.pos[1] + e.y + (e.h - H) / 2) * k, W * k, H * k], turn: [Math.cos(r), Math.sin(r)], over: true }); }
    this.free.push(...this.used); while (this.free.length > 24) { const s = this.free.shift(); this.gl.deleteTexture(s.t); this.gl.deleteFramebuffer(s.f); }
  }
  plain(doc, page, t) {
    const c = this.flat, k = c.canvas.width / page.p.size[0]; c.setTransform(1, 0, 0, 1, 0, 0); c.filter = "none"; c.fillStyle = page.p.fill; c.fillRect(0, 0, c.canvas.width, c.canvas.height);
    for (const l of doc.into(page)) { const f = []; let n = l.node; while (n && !FLAT.has(n.kind) && n.kind !== "video") { if (!n.off) f.unshift({ contrast: `contrast(${n.p.amount})`, saturation: `saturate(${n.p.amount})`, blur: `blur(${n.p.radius * k / 2.5}px)` }[n.kind] ?? ""); n = doc.into(n)[0]?.node; } if (!n) continue;
      const q = l.link.place ?? NOWHERE, a = q.off ? NOWHERE : q, [w, h] = sizeOf(n); c.save(); c.filter = f.join(" ").trim() || "none"; c.translate((a.pos[0] + w / 2) * k, (a.pos[1] + h / 2) * k); c.rotate(a.turn * Math.PI / 180); c.scale(...a.scale); c.translate(-w / 2 * k, -h / 2 * k); c.fillStyle = n.p.fill;
      if (n.kind === "video") { const s = pic(w * k, h * k, () => {}); (this.film?.key === this.hue ? this.film : this.film = Object.assign(night(960, 540, this.hue), { key: this.hue })).paint(s.getContext("2d"), s.width, s.height, t); c.drawImage(s, 0, 0); } else if (n.kind === "circle") { c.beginPath(); c.ellipse(w / 2 * k, h / 2 * k, w / 2 * k, h / 2 * k, 0, 0, 7); c.fill(); } else if (n.kind === "text") c.drawImage(letters(n.p, Math.ceil(w * k), Math.ceil(h * k), k), 0, 0); else c.fillRect(0, 0, w * k, h * k); c.restore(); }
  }
}
// what is drawn, not taken from another node
const FLAT = new Set(["circle", "rectangle", "text"]);
export const NOWHERE = { pos: [0, 0], turn: 0, scale: [1, 1] };
const rgba = s => [1, 3, 5].map(i => parseInt(s.slice(i, i + 2), 16) / 255).concat(1);
