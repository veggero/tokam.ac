// The picture of Northern Shores: any frame of it, drawn by the graphics card from a few photos. The effects are the shaders of the program.
import { FILES, NOWHERE, REEL, SIZE, FPS, curve } from "./studio-film-doc.js";
import { same } from "./studio-doc.js";
import { clamp } from "./motion.js";
const [W, H] = SIZE, AT = "img/studio/film/", PICS = ["harbor", "sun", "forest", "summit", "fog", "kite", "pier", "leaves"], MODE = ["Crossfade", "Dip to Black", "Dip to White", "Wipe", "Slide", "Iris", "Clock", "Zoom"];
export const FONT = `"Film Montserrat", Montserrat, sans-serif`;
const pic = (w, h) => { const c = document.createElement("canvas"); c.width = w; c.height = h; return c; };
let faces; // (the letters of the titles come with the document)
const letter = () => faces ??= Promise.all([500, 600, 700].map(w => { const f = new FontFace("Film Montserrat", `url(${AT}montserrat-${w}.woff2)`, { weight: String(w) }); document.fonts.add(f); return f.load(); }));
export const thumbs = new Image(); export const ready = new Promise(r => { thumbs.onload = r; }); thumbs.src = AT + "thumbs.webp";

// ---- titles: a canvas each, with every letter at its moment of the animation and its shadow under it
const ruler = pic(1, 1).getContext("2d"), LINE = 1.219, UP = .968, face = p => `${p.weight ?? 500} ${p.font}px ${FONT}`, smooth = x => x * x * (3 - 2 * x), back = x => 1 + 2.70158 * (x - 1) ** 3 + 1.70158 * (x - 1) ** 2;
export function measure(p) { ruler.font = face(p); const all = [...p.text], at = [], gap = p.space * p.font; let x = 0; all.forEach((c, i) => { const w = ruler.measureText(c).width; at.push(ruler.measureText(all.slice(0, i + 1).join("")).width - w + gap * i); x = at[i] + w + gap; }); return { w: Math.max(1, x), h: p.font * LINE, all, at }; }
function write(c, f, k) {
  const { p } = c, m = measure(p), s = c.fx.find(e => e.kind === "film.shadow" && !e.off)?.p, pad = Math.ceil((s ? s.radius * 1.2 + Math.max(...s.off.map(Math.abs)) : 0) + p.font * .8), w = Math.min(4096, Math.ceil((m.w + 2 * pad) * k)), h = Math.min(4096, Math.ceil((m.h + 2 * pad) * k)), one = pic(w, h), g = one.getContext("2d");
  g.scale(k, k); g.translate(pad, pad); g.font = face(p); g.fillStyle = p.fill; const n = m.all.filter(c => c !== " ").length, q = clamp((f - c.t) / p.long), win = 1 - p.stagger; let i = 0;
  m.all.forEach((ch, j) => { if (ch === " ") return; const t = p.anim === "None" ? 1 : clamp((q - (n > 1 ? p.stagger * i / (n - 1) : 0)) / Math.max(win, .001)); i++; if (t <= 0) return; const e = 1 - (1 - t) ** 3; g.save(); g.translate(m.at[j], p.font * UP);
    g.globalAlpha = { Fade: smooth(t), Rise: e, Pop: Math.min(1, t * 2), Blur: smooth(t) }[p.anim] ?? 1; if (p.anim === "Rise") g.translate(0, .6 * p.font * (1 - e)); if (p.anim === "Pop") { const z = Math.max(.01, back(t)), a = ruler.measureText(ch).width / 2; g.translate(a, -p.font * .35); g.scale(z, z); g.translate(-a, p.font * .35); } if (p.anim === "Blur" && t < 1) g.filter = `blur(${.18 * p.font * (1 - e) * k}px)`; g.fillText(ch, 0, 0); g.restore(); });
  if (!s || !s.alpha) return { c: one, pad, ...m }; const z = Math.min(1, 4 / Math.max(1, s.radius * k)), sw = Math.max(1, Math.round(w * z)), sh = Math.max(1, Math.round(h * z)), dark = pic(sw, sh), d = dark.getContext("2d"), out = pic(w, h), o = out.getContext("2d");
  // (the letters are beside the canvas, only their shadow falls on it. A soft one needs few pixels)
  d.shadowColor = s.fill; d.shadowBlur = s.radius * k * z; d.shadowOffsetX = 2 * sw; d.drawImage(one, -2 * sw, 0, sw, sh); o.globalAlpha = s.alpha; o.drawImage(dark, s.off[0] * k, s.off[1] * k, w, h); o.globalAlpha = 1; o.drawImage(one, 0, 0); return { c: out, pad, ...m };
}
export const sizeOf = c => { if (c.kind !== "text") return SIZE; const m = measure(c.p); return [m.w, m.h]; };

// ---- shaders
const VERTEX = `attribute vec2 a; uniform vec4 box; uniform mat3 m; uniform float up; varying vec2 v; void main() { v = a; vec2 q = (m * vec3(box.xy + a * box.zw, 1.)).xy; gl_Position = vec4((q * 2. - 1.) * vec2(1, up), 0, 1); }`;
const HEAD = `precision highp float; varying vec2 v; uniform sampler2D s, s2; uniform vec4 p, p2, p3, p4; uniform vec2 px;
  vec4 at(vec2 u) { return texture2D(s, clamp(u, 0., 1.)); } vec4 open(vec2 u) { vec4 k = at(u); return vec4(k.a > 0. ? k.rgb / k.a : vec3(0), k.a); } vec4 shut(vec3 k, float a) { return vec4(clamp(k, 0., 1.) * a, a); }
  vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); } vec3 out3(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, 1e-6), vec3(1. / 2.4)) - .055, step(.0031308, c)); }`;
const SHADERS = {
  copy: `gl_FragColor = at(v) * p.x;`,
  // p: where on the photo, p2: which part of the texture that is
  photo: `vec2 u = clamp(p.xy + (v - .5) * p.zw, 0., 1.); gl_FragColor = vec4(texture2D(s, p2.xy + u * p2.zw, -.5).rgb, 1);`,
  "film.exposure": `vec4 k = open(v); vec3 x = lin(k.rgb) * p.w + p4.rgb; x = x * p3.rgb + p.rgb * (1. - x); gl_FragColor = shut(out3(pow(max(x, 0.), 1. / max(p2.rgb, .01))), k.a);`,
  "film.curves": `vec4 k = open(v); vec3 q = k.rgb * 255. / 256. + .5 / 256., x = vec3(texture2D(s2, vec2(q.r, .5)).r, texture2D(s2, vec2(q.g, .5)).g, texture2D(s2, vec2(q.b, .5)).b); float y = dot(x, vec3(.2126, .7152, .0722)); gl_FragColor = shut(x + texture2D(s2, vec2(y * 255. / 256. + .5 / 256., .5)).a - y, k.a);`,
  contrast: `vec4 k = open(v); vec3 x = clamp(k.rgb, .0001, .9999); float q = pow((1. - p.y) / p.y, 1. - p.x); gl_FragColor = shut(1. / (1. + pow((1. - x) / x, vec3(p.x)) * q), k.a);`,
  saturation: `vec4 k = open(v); gl_FragColor = shut(mix(vec3(dot(k.rgb, vec3(.2126, .7152, .0722))), k.rgb, p.x), k.a);`,
  aberration: `vec2 d = v - p.yz; float q = p.x * .02; vec4 g = at(v); gl_FragColor = vec4(at(p.yz + d * (1. - q)).r, g.g, at(p.yz + d * (1. + q)).b, g.a);`,
  vignette: `vec4 k = at(v); float m = smoothstep(p.y, p.y + max(p.z, 1e-4), distance(v, p2.xy)); gl_FragColor = vec4(clamp(k.rgb * (1. - m * p.x), 0., k.a), k.a);`,
  blur: `vec4 k = vec4(0); float n = 0.; for (int i = -12; i <= 12; i++) { float w = exp(-.5 * float(i * i) / (p.x * p.x)); k += at(v + float(i) * px) * w; n += w; } gl_FragColor = k / n;`,
  // p.x: how far, p.y: which of them
  pair: `float t = p.x, q = p.y; vec4 a, b; vec2 d = (v - .5) * vec2(16. / 9., 1); if (q == 4.) { gl_FragColor = v.x < 1. - t ? at(v + vec2(t, 0)) : texture2D(s2, v - vec2(1. - t, 0)); return; } if (q == 7.) { a = at(.5 + (v - .5) / (1. + t)); b = texture2D(s2, .5 + (v - .5) * (2. - t) / 2. ); gl_FragColor = mix(a, b, smoothstep(0., 1., t)); return; }
    a = at(v); b = texture2D(s2, v); float m = t; if (q == 1. || q == 2.) { vec4 c = vec4(vec3(q - 1.), 1); gl_FragColor = t < .5 ? mix(a, c, t * 2.) : mix(c, b, t * 2. - 1.); return; }
    if (q == 3.) m = 1. - smoothstep(t * 1.02 - .02, t * 1.02, v.x); if (q == 5.) m = 1. - smoothstep(t * 1.03 - .02, t * 1.03, length(d) / 1.02); if (q == 6.) m = t >= 1. ? 1. : step(mod(atan(d.x, -d.y) / 6.28318531 + 1., 1.), t); gl_FragColor = mix(a, b, m);`,
};
const ONE = [1, 0, 0, 0, 1, 0, 0, 0, 1], FULL = [0, 0, 1, 1], GRID = [208, 117];
// from an element to the page: about its middle
const matrix = ({ pos, turn, scale }, w, h) => { const r = turn * Math.PI / 180, c = Math.cos(r), s = Math.sin(r), [x, y] = scale, a = c * x, b = s * x, d = -s * y, e = c * y, tx = pos[0] + w / 2 - a * w / 2 - d * h / 2, ty = pos[1] + h / 2 - b * w / 2 - e * h / 2; return [a / W, b / H, 0, d / W, e / H, 0, tx / W, ty / H, 1]; };
// where a clip is in its ten seconds
const where = (file, s) => { const f = FILES[file], k = clamp(s / REEL), z = f.zoom[0] + (f.zoom[1] - f.zoom[0]) * k, [pw, ph] = f.size.map(v => v * z), [ox, oy] = f.pan.map(v => v * (k - .5)); return [.5 - ox / pw, .5 - oy / ph, W / pw, H / ph]; };

export class Screen {
  constructor() { this.el = pic(16, 9); this.el.className = "s-picture"; this.el.setAttribute("role", "img"); this.el.setAttribute("aria-label", "The film"); this.photos = []; this.words = new Map(); this.free = []; this.bins = null; }
  async open() {
    const { el } = this, o = { alpha: false, antialias: false, depth: false, powerPreference: "low-power" }; let gl = this.gl = el.getContext("webgl2", o) ?? el.getContext("webgl", o); this.two = !!window.WebGL2RenderingContext && gl instanceof WebGL2RenderingContext;
    if (gl) { this.begin(); el.addEventListener("webglcontextlost", this.lose = e => { e.preventDefault(); this.lost = true; }); el.addEventListener("webglcontextrestored", this.back = () => { this.lost = false; this.begin(); this.photos.forEach((p, i) => p && this.load(i, p.img)); this.again?.(); }); } else this.flat = el.getContext("2d");
    this.on = true; const go = () => this.gone || this.again?.(); ready.then(() => { if (gl && !this.gone) this.small = this.texture(0, 0, thumbs); go(); }); letter().then(() => { this.words.clear(); go(); }, () => {});
    // the one on show first; each is there as soon as it can be
    for (const [i, n] of PICS.entries()) { if (this.gone) return; const img = new Image(); img.src = AT + n + ".webp"; try { await img.decode(); } catch { continue; } if (this.gone) return; this.load(i, img); go(); await new Promise(r => setTimeout(r, 30)); }
  }
  load(i, img) { this.photos[i] = { img, t: this.gl && this.texture(0, 0, img, this.two) }; }
  begin() {
    const { gl } = this, make = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); return o; }; this.quad = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, this.quad); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    this.free = []; this.words.clear(); this.lut = null; this.wait = null; this.little = null; const progs = {}, vs = make(gl.VERTEX_SHADER, VERTEX), link = n => progs[n] ??= (() => { const g = gl.createProgram(); gl.attachShader(g, vs); gl.attachShader(g, make(gl.FRAGMENT_SHADER, `${HEAD} void main() { ${SHADERS[n]} }`)); gl.bindAttribLocation(g, 0, "a"); gl.linkProgram(g); return { g }; })();
    for (const n in SHADERS) link(n); this.prog = n => { const o = link(n); if (o.u) return o; if (!gl.getProgramParameter(o.g, gl.LINK_STATUS) && !gl.isContextLost()) console.error(n, gl.getProgramInfoLog(o.g)); o.u = {}; for (const k of ["box", "m", "up", "s", "s2", "p", "p2", "p3", "p4", "px"]) o.u[k] = gl.getUniformLocation(o.g, k); return o; }; if (thumbs.complete && thumbs.naturalWidth) this.small = this.texture(0, 0, thumbs);
  }
  texture(w, h, src, deep) { const { gl } = this, t = gl.createTexture(); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, t); for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, deep ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v); src ? gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, src) : gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null); if (deep) gl.generateMipmap(gl.TEXTURE_2D); return t; }
  // a sheet to draw on, used again
  sheet(w = this.el.width, h = this.el.height) { const { gl } = this, i = this.free.findIndex(s => s.w === w && s.h === h); let s = i < 0 ? null : this.free.splice(i, 1)[0]; if (!s) { const t = this.texture(w, h), f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); s = { t, f, w, h }; } this.used.push(s); return s; }
  done(s) { this.used.splice(this.used.indexOf(s), 1); this.free.push(s); }
  drop(s) { this.gl.deleteTexture(s.t); this.gl.deleteFramebuffer(s.f); }
  draw(name, to, src, { src2, p, p2, p3, p4, px, box = FULL, m = ONE, over, up = 1 } = {}) {
    const { gl } = this, { g, u } = this.prog(name); gl.useProgram(g); gl.bindFramebuffer(gl.FRAMEBUFFER, to?.f ?? null); gl.viewport(0, 0, to?.w ?? this.el.width, to?.h ?? this.el.height); over ? gl.enable(gl.BLEND) : gl.disable(gl.BLEND);
    gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, src); gl.uniform1i(u.s, 0); if (src2) { gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, src2); gl.uniform1i(u.s2, 1); } for (const [k, v] of [["p", p], ["p2", p2], ["p3", p3], ["p4", p4]]) if (v && u[k]) gl.uniform4f(u[k], v[0], v[1] ?? 0, v[2] ?? 0, v[3] ?? 0); if (px) gl.uniform2f(u.px, ...px); gl.uniform4f(u.box, ...box); gl.uniformMatrix3fv(u.m, false, m); gl.uniform1f(u.up, up); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }
  size(w, h) { w = Math.max(16, Math.round(w)); h = Math.max(9, Math.round(h)); const { el } = this; if (el.width === w && el.height === h) return false; el.width = w; el.height = h; if (this.gl) { this.free.forEach(s => this.drop(s)); this.free = []; } return true; }
  photo(file, s) { const { pic: i } = FILES[file], p = this.photos[i], to = this.sheet(); this.draw("photo", to, p?.t ?? this.small ?? null, { p: where(file, s), p2: p ? FULL : [i / 8 + .001, 0, 1 / 8 - .002, 1] }); return to; }
  effect(from, { kind, p }) {
    const { el } = this, to = this.sheet(), go = (n, o, src = from.t) => this.draw(n, to, src, o);
    if (kind === "film.exposure") { const { lift, gamma, gain, offset } = p.wheels; go(kind, { p: [...lift, 2 ** p.ev], p2: gamma, p3: gain, p4: offset }); }
    else if (kind === "film.curves") { const { gl } = this, key = JSON.stringify(p.curves); if (this.lut?.key !== key) { const d = new Uint8Array(1024); p.curves.forEach((c, k) => { const f = curve(c); for (let i = 0; i < 256; i++) d[i * 4 + k] = Math.round(f(i / 255) * 255); }); const t = this.lut?.t ?? this.texture(256, 1); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 256, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, d); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); this.lut = { key, t }; } go(kind, { src2: this.lut.t }); }
    else if (kind === "contrast") go(kind, { p: [p.amount, clamp(p.pivot, .01, .99)] }); else if (kind === "saturation") go(kind, { p: [p.amount] }); else if (kind === "aberration") go(kind, { p: [p.amount, ...p.center] }); else if (kind === "vignette") go(kind, { p: [p.amount, p.radius, p.falloff], p2: p.center });
    else if (kind === "blur") { const r = p.radius / 2 * el.width / W, step = Math.max(1, r / 5), mid = this.sheet(); if (r < .2) go("copy", { p: [1] }); else { this.draw("blur", mid, from.t, { p: [r / step], px: [step / el.width, 0] }); go("blur", { p: [r / step], px: [0, step / el.height] }, mid.t); } this.done(mid); } else { this.done(to); return from; }
    this.done(from); return to;
  }
  chain(s, fx, raw) { if (!raw) for (const e of fx ?? []) if (!e.off) s = this.effect(s, e); return s; }
  title(c, f) { const k = this.el.width / W * Math.max(...c.place.scale.map(Math.abs), .1), q = Math.min(f - c.t, c.p.anim === "None" ? 0 : c.p.long), key = JSON.stringify([c.p, c.fx, k, q]); let w = this.words.get(c.id); if (w?.key !== key) { const o = write(c, c.t + (c.p.anim === "None" ? 1e4 : q), Math.min(k, 3)); if (w?.t) this.gl.deleteTexture(w.t); this.words.set(c.id, w = { key, ...o, t: this.gl && this.texture(0, 0, o.c) }); } return w; }
  // what is on at a frame, from the bottom up, without what is wholly behind another
  layers(doc, f) { const all = doc.lanes.filter(l => l.kind !== "audio" && !l.hide).reverse().map(l => doc.on(l.id).find(c => c.t <= f && c.t + c.d > f)).filter(c => c && !c.off), top = all.findLastIndex(c => c.kind !== "text" && this.whole(c)); return all.slice(Math.max(0, top)); }
  whole(c) { return !c.place || c.place.off || same([c.place.pos, c.place.turn, c.place.scale], [[0, 0], 0, [1, 1]]); }
  // split: left of it (in parts of the picture) without effects
  render(doc, f, split) {
    if (this.lost || !this.on) return; if (!this.gl) return this.plain(doc, f); const { gl, el } = this; this.used ??= []; const all = this.layers(doc, f), page = this.sheet(), cut = split === undefined ? null : Math.round(split * el.width); gl.disable(gl.SCISSOR_TEST); gl.bindFramebuffer(gl.FRAMEBUFFER, page.f); gl.clearColor(0, 0, 0, 1); gl.clear(gl.COLOR_BUFFER_BIT);
    for (const c of all) for (const raw of cut === null ? [false] : [true, false]) {
      let s, m, box = [0, 0, W, H], at = f - c.t; const place = c.place && !c.place.off ? c.place : NOWHERE;
      if (c.kind === "text") { const w = this.title(c, f); m = matrix(place, w.w, w.h); box = [-w.pad, -w.pad, w.w + 2 * w.pad, w.h + 2 * w.pad]; if (!raw && c.fx.some(e => !e.off && e.kind !== "film.shadow")) { const o = this.sheet(); gl.bindFramebuffer(gl.FRAMEBUFFER, o.f); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); this.draw("copy", o, w.t, { p: [1], box, m }); s = this.chain(o, c.fx); m = ONE; box = FULL; } else s = { t: w.t, own: true }; }
      else if (c.kind === "video") { s = this.chain(this.photo(c.file, c.s + at), c.fx, raw); m = matrix(place, W, H); }
      else { const { a, b, p } = c, from = a.d - p.over, k = clamp((at - from) / p.over); let x = k < 1 && this.chain(this.photo(a.file, a.s + Math.min(at, a.d)), a.fx, raw), y = k > 0 && this.chain(this.photo(b.file, b.s + at - from), b.fx, raw); if (x && y) { s = this.sheet(); this.draw("pair", s, x.t, { src2: y.t, p: [k, MODE.indexOf(p.mode)] }); this.done(x); this.done(y); } else s = x || y; s = this.chain(s, c.fx, raw); m = matrix(place, W, H); }
      if (cut !== null) { gl.enable(gl.SCISSOR_TEST); raw ? gl.scissor(0, 0, cut, el.height) : gl.scissor(cut, 0, el.width - cut, el.height); } this.draw("copy", page, s.t, { p: [1], box, m, over: true }); gl.disable(gl.SCISSOR_TEST); if (!s.own) this.done(s);
    }
    this.draw("copy", null, page.t, { p: [1], up: -1 }); if (this.scoped) this.count(page); this.done(page); for (const [id, w] of this.words) if (!doc.clip(id)) { gl.deleteTexture(w.t); this.words.delete(id); }
  }
  // the pixels the scopes count: a small copy, which comes a moment later so that nothing waits for it
  count(page) { const { gl } = this, now = performance.now(); if (this.wait || now - (this.counted ?? 0) < 60) { this.late = true; return; } this.late = false; this.counted = now; const s = this.little ??= (() => { const s = this.sheet(...GRID); this.used.splice(this.used.indexOf(s), 1); return s; })(); this.draw("copy", s, page.t, { p: [1] }); this.data ??= new Uint8Array(GRID[0] * GRID[1] * 4);
    if (!this.two) { gl.readPixels(0, 0, ...GRID, gl.RGBA, gl.UNSIGNED_BYTE, this.data); this.scoped(this.data, ...GRID); return; } gl.bindBuffer(gl.PIXEL_PACK_BUFFER, this.pack ??= (() => { const b = gl.createBuffer(); gl.bindBuffer(gl.PIXEL_PACK_BUFFER, b); gl.bufferData(gl.PIXEL_PACK_BUFFER, this.data.length, gl.STREAM_READ); return b; })()); gl.readPixels(0, 0, ...GRID, gl.RGBA, gl.UNSIGNED_BYTE, 0); gl.bindBuffer(gl.PIXEL_PACK_BUFFER, null); this.asked = now; this.wait = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0); gl.flush(); }
  // true while something is still to come
  read() { const { gl } = this; if (!this.wait) return !!this.late; if (this.lost) { this.wait = null; return false; } const st = gl.clientWaitSync(this.wait, 0, 0); if (st === gl.TIMEOUT_EXPIRED) return true; gl.deleteSync(this.wait); this.wait = null; if (st === gl.WAIT_FAILED) return false; gl.bindBuffer(gl.PIXEL_PACK_BUFFER, this.pack); gl.getBufferSubData(gl.PIXEL_PACK_BUFFER, 0, this.data); gl.bindBuffer(gl.PIXEL_PACK_BUFFER, null); this.scoped?.(this.data, ...GRID); return !!this.late; }
  // (without WebGL: what a 2D canvas can do)
  plain(doc, f) {
    const c = this.flat, { width: w, height: h } = this.el, k = w / W; c.setTransform(1, 0, 0, 1, 0, 0); c.fillStyle = "#000"; c.fillRect(0, 0, w, h);
    const shot = (file, s, a = 1) => { const p = this.photos[FILES[file].pic]; if (!p) return; const [x, y, dx, dy] = where(file, s), i = p.img; c.globalAlpha = a; c.drawImage(i, (x - dx / 2) * i.width, (y - dy / 2) * i.height, dx * i.width, dy * i.height, 0, 0, W, H); c.globalAlpha = 1; };
    for (const l of this.layers(doc, f)) { const [ew, eh] = sizeOf(l), m = matrix(l.place && !l.place.off ? l.place : NOWHERE, ew, eh), at = f - l.t; c.setTransform(m[0] * w, m[1] * h, m[3] * w, m[4] * h, m[6] * w, m[7] * h); if (l.kind === "text") { const t = this.title(l, f); c.drawImage(t.c, -t.pad, -t.pad, t.w + 2 * t.pad, t.h + 2 * t.pad); } else if (l.kind === "video") { const e = l.fx.find(e => e.kind === "saturation" && !e.off); c.filter = e ? `saturate(${e.p.amount})` : "none"; shot(l.file, l.s + at); c.filter = "none"; } else { const { a, b, p } = l, from = a.d - p.over, t = clamp((at - from) / p.over); if (t < 1) shot(a.file, a.s + at); if (t > 0) shot(b.file, b.s + at - from, t); } }
  }
  close() { this.gone = true; const { gl } = this; if (!gl) return; this.el.removeEventListener("webglcontextlost", this.lose); this.el.removeEventListener("webglcontextrestored", this.back); gl.getExtension("WEBGL_lose_context")?.loseContext(); this.photos = []; this.words.clear(); this.el.width = this.el.height = 1; }
}

// ---- scopes. Both show the pixels as light: the more fall on a place, the brighter it is
const ROWS = 116;
export function waveform(c) {
  const g = c.getContext("2d"), n = GRID[0], bins = new Float32Array(n * ROWS), soft = new Float32Array(n * ROWS), im = g.createImageData(n, ROWS); c.width = n; c.height = ROWS;
  return (d, w, h) => { bins.fill(0); for (let i = 0, y = 0; y < h; y++) for (let x = 0; x < w; x++, i += 4) { const l = (d[i] * .2126 + d[i + 1] * .7152 + d[i + 2] * .0722) / 255 * (ROWS - 1), r = l | 0, q = l - r; bins[r * n + x] += (1 - q) / h; if (r < ROWS - 1) bins[(r + 1) * n + x] += q / h; }
    for (let y = 0; y < ROWS; y++) for (let x = 0; x < n; x++) { const i = y * n + x; soft[i] = (bins[i] * 2 + (x ? bins[i - 1] : 0) + (x < n - 1 ? bins[i + 1] : 0) + (y ? bins[i - n] : 0) + (y < ROWS - 1 ? bins[i + n] : 0)) / 6; }
    for (let y = 0, o = 0; y < ROWS; y++) for (let x = 0; x < n; x++, o += 4) { const i = (ROWS - 1 - y) * n + x, a = Math.min(1, bins[i] ** .6 * 1.9), b = Math.sqrt(soft[i]) * .55, k = Math.min(1, a * 1.05 + b * 1.15), hot = Math.max(0, a - .75) * 2; im.data[o] = 11 + 244 * Math.min(1, k * .82 + hot); im.data[o + 1] = 11.5 + 243 * Math.min(1, k * .86 + hot); im.data[o + 2] = 14 + 241 * Math.min(1, k * .95 + hot); im.data[o + 3] = 255; } g.putImageData(im, 0, 0); };
}
const N = 128;
export function vectorscope(c) {
  const g = c.getContext("2d"), bins = new Float32Array(N * N), im = g.createImageData(N, N), tint = new Float32Array(N * N * 3); c.width = c.height = N;
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const cb = (x + .5) / N - .5, cr = .5 - (y + .5) / N, r = cr * 1.5748, b = cb * 1.8556, gg = -(r * .2126 + b * .0722) / .7152, s = Math.min(1, Math.hypot(cb, cr) * 3.4); [r, gg, b].forEach((v, k) => { const f = Math.min(1, Math.max(0, .5 + v)); tint[(y * N + x) * 3 + k] = .72 + (f / Math.max(.5 + r, .5 + gg, .5 + b, .01) - .72) * s; }); }
  return d => { bins.fill(0); for (let i = 0; i < d.length; i += 4) { const r = d[i] / 255, gg = d[i + 1] / 255, b = d[i + 2] / 255, y = r * .2126 + gg * .7152 + b * .0722, u = Math.min(N - 1, Math.max(0, ((b - y) / 1.8556 + .5) * N | 0)), v = Math.min(N - 1, Math.max(0, (.5 - (r - y) / 1.5748) * N | 0)); bins[v * N + u]++; }
    const k = 700 / (d.length / 4); for (let i = 0, o = 0; i < bins.length; i++, o += 4) { const a = bins[i] ? 1 - Math.exp(-bins[i] * k) : 0, hot = Math.max(0, a - .8) * 3; im.data[o] = 8 + 247 * a * Math.min(1, tint[i * 3] + hot); im.data[o + 1] = 8 + 247 * a * Math.min(1, tint[i * 3 + 1] + hot); im.data[o + 2] = 10 + 245 * a * Math.min(1, tint[i * 3 + 2] + hot); im.data[o + 3] = 255; } g.putImageData(im, 0, 0); };
}
