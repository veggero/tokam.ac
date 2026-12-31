// A raw photo, developed on the graphics card in half floats: what the sensor saw, its white balance and highlights, and then
// one picture after another for the effects. The shaders are those of the program, the develop is LibRaw's.
import { W, H, TO_RGB, SHOT, multipliers, lightOf, curve, straight, kept } from "./studio-photo-math.js";
const RAW = ["raw", "raw-shadows"].map(n => new URL(`../img/studio/photo/${n}.webp`, import.meta.url)), SEE = [320, 213];
const HEAD = `#version 300 es
precision highp float; precision highp int; in vec2 uv; out vec4 o; uniform sampler2D src; uniform vec2 px;
vec3 toLinear(vec3 c) { return mix(c / 12.92, pow((c + .055) / 1.055, vec3(2.4)), step(.04045, c)); } vec3 toSrgb(vec3 c) { c = max(c, 0.); return mix(c * 12.92, 1.055 * pow(c, vec3(1. / 2.4)) - .055, step(.0031308, c)); } float luma(vec3 c) { return dot(c, vec3(.2126, .7152, .0722)); }
`;
// an effect changes the color of a pixel. Through a mask only as far as the mask lets it: a gradient from a to b, softened at its ends
const EFFECT = f => HEAD + f + `uniform float masked, feather, flip; uniform vec4 ab; float ramp(float t) { t = clamp(t, 0., 1.) ; return t - t * t * .5 ; } float under(float t) { return t <= 0. ? t : t >= 1. ? .5 : ramp(t); }
float cover(vec2 p) { vec2 d = ab.zw - ab.xy; float l = max(dot(d, d), 1.), t = dot(p - ab.xy, d) / l, r = feather / sqrt(l) * .73, m = r < 1e-3 ? 1. - clamp(t, 0., 1.) : (under(t + r) - under(t - r)) / (2. * r); return flip > .5 ? 1. - m : m; }
void main() { vec3 c = texture(src, uv).rgb, g = effect(c); o = vec4(masked > .5 ? mix(c, g, cover(uv * px)) : g, 1.); }`;
const SHADERS = {
  // two exposures of the sensor become one, with the noise that it has
  sensor: HEAD + `uniform sampler2D low; uint mixed(uint x) { x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; return x ^ x >> 16; } vec2 pair(uint n) { return vec2(mixed(n), mixed(n ^ 0x9e3779b9u)) / 4294967296.; }
    float normal(uint n) { vec2 r = pair(n); return sqrt(-2. * log(max(r.x, 1e-6))) * cos(6.2831853 * r.y); }
    void main() { vec3 a = texture(src, uv).rgb, b = texture(low, uv).rgb, v = mix(toLinear(b) / 16., toLinear(a), smoothstep(.72, .92, b)); uvec2 p = uvec2(gl_FragCoord.xy); uint n = (p.x + p.y * 1600u) * 3u; vec3 e = vec3(normal(n), normal(n + 1u), normal(n + 2u)); vec3 s = sqrt(v) + e * .0034; o = vec4(mix(clamp(s * abs(s), 0., 1.), v, step(.998, v)), 1.); }`,
  // LibRaw's wavelets, a level at a time: along, down, and what is left of the difference
  root: HEAD + `void main() { o = vec4(sqrt(max(texture(src, uv).rgb, 0.)), 1.); }`,
  hat: HEAD + `uniform vec2 far; void main() { o = vec4(texture(src, uv).rgb * .5 + (texture(src, uv - far).rgb + texture(src, uv + far).rgb) * .25, 1.); }`,
  keep: HEAD + `uniform sampler2D low; uniform float most; void main() { vec3 d = texture(src, uv).rgb - texture(low, uv).rgb; o = vec4(sign(d) * max(abs(d) - most, 0.), 1.); }`,
  square: HEAD + `uniform sampler2D low; void main() { vec3 v = max(texture(src, uv).rgb + texture(low, uv).rgb, 0.); o = vec4(v * v, 1.); }`,
  develop: HEAD + `uniform sampler2D map; uniform vec3 by, share; uniform float gain; uniform int way; uniform mat3 rgb;
    void main() { vec3 v = texture(src, uv).rgb, w = v * by; float least = min(by.r, min(by.g, by.b));
      if (way == 0) w = min(w / least, 1.); else { w /= least;
        if (way == 2 && max(w.r, max(w.g, w.b)) > 1.) { const mat3 T = mat3(1., 1.7320508, -1., 1., -1.7320508, -1., 1., 0., 2.), I = mat3(1., 1., 1., .8660254, -.8660254, 0., -.5, -.5, 1.); vec3 a = T * w, b = T * min(w, 1.); a.yz *= sqrt(dot(b.yz, b.yz) / max(dot(a.yz, a.yz), 1e-9)); w = I * a / 3.; }
        if (way == 3) { vec4 m = texture(map, uv); float top = max(by.r, max(by.g, by.b)); int k = by.r == top ? 0 : by.g == top ? 1 : 2; vec3 full = w[k] * m.rgb * share; w = mix(w, max(w, full), step(.977, v)); } }
      o = vec4(toSrgb(rgb * w * gain), 1.); }`,
  toneeq: EFFECT(`uniform vec3 band[5]; uniform float radius, show; vec3 at(int i) { return band[clamp(i, 0, 4)]; } vec3 tint(int i) { i = clamp(i, 0, 4); return i == 0 ? vec3(.45, 0., .55) : i == 1 ? vec3(.3, .35, .8) : i == 2 ? vec3(.6, .6, .55) : i == 3 ? vec3(.95, .85, .15) : vec3(1., .5, 0.); }
    vec3 spline(vec3 a, vec3 b, vec3 c, vec3 d, float t) { return .5 * (2. * b + (c - a) * t + (2. * a - 5. * b + 4. * c - d) * t * t + (3. * b - a - 3. * c + d) * t * t * t); }
    vec3 effect(vec3 c) { vec2 far = max(radius / 3., 1.) / px; float s = 0., q = 0., n = 0.; for (int y = -3; y <= 3; y++) for (int x = -3; x <= 3; x++) { float k = exp(-float(x * x + y * y) / 4.5), l = clamp(luma(texture(src, uv + vec2(x, y) * far).rgb), 0., 1.); s += l * k; q += l * l * k; n += k; } s /= n; float v = max(q / n - s * s, 0.), t = clamp(s + v / (v + .02) * (clamp(luma(c), 0., 1.) - s), 0., 1.);
      float x = clamp(t * 4., 0., 3.999); int i = int(x); x -= float(i); if (show > .5) return mix(tint(i), tint(i + 1), x) * (.35 + .65 * clamp(luma(c), 0., 1.)); return toSrgb(toLinear(max(c, 0.)) * exp2(spline(at(i - 1), at(i), at(i + 1), at(i + 2), x))); }`),
  curves: EFFECT(`uniform sampler2D lut; vec4 read(float v) { return texture(lut, vec2(clamp(v, 0., 1.) * 1023. / 1024. + .5 / 1024., .5)); } vec3 effect(vec3 c) { c = vec3(read(c.r).r, read(c.g).g, read(c.b).b); float l = luma(c); return c + read(l).a - l; }`),
  vibrance: EFFECT(`uniform float amount, skin; vec3 effect(vec3 c) { float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b)), d = hi - lo, a = amount * (1. - clamp(d, 0., 1.)); if (skin > .5) { float hue = d < 1e-4 ? 0. : hi == c.r ? fract((c.g - c.b) / d / 6.) : hi == c.g ? (2. + (c.b - c.r) / d) / 6. : (4. + (c.r - c.g) / d) / 6., f = abs(hue - .07); f = min(f, 1. - f); a *= 1. - (1. - smoothstep(.07, .12, f)) * smoothstep(.1, .25, d / max(hi, 1e-4)) * smoothstep(.2, .4, hi); } return mix(vec3(luma(c)), c, 1. + a); }`),
  saturation: EFFECT(`uniform float amount; vec3 effect(vec3 c) { return mix(vec3(luma(c)), c, amount); }`),
  exposure: EFFECT(`uniform float stops; uniform vec3 lift, gam, gain, offset; vec3 effect(vec3 c) { c = toSrgb(toLinear(max(c, 0.)) * exp2(stops)) + offset; c = c * gain + lift * (1. - c); return pow(max(c, 0.), 1. / max(gam, vec3(.01))); }`),
  vignette: EFFECT(`uniform float amount, radius, falloff; uniform vec2 center; vec3 effect(vec3 c) { return c * (1. - smoothstep(radius, radius + max(falloff, 1e-4), distance(uv, center)) * amount); }`),
  // (box: what is kept, in pixels; the photo is turned under it)
  crop: HEAD + `uniform vec4 box; uniform vec2 size, turn; void main() { vec2 p = box.xy + uv * box.zw - size * .5; p = vec2(p.x * turn.x + p.y * turn.y, p.y * turn.x - p.x * turn.y); o = vec4(texture(src, p / size + .5).rgb, 1.); }`,
  copy: HEAD + `void main() { o = vec4(clamp(texture(src, uv).rgb, 0., 1.), 1.); }`,
  // the picture where it is on the screen, and up to split the photo as it was shot, cropped like it. part: what a crop keeps of it
  view: EFFECT("vec3 effect(vec3 c) { return c; }").split("void main")[0] + `uniform sampler2D was; uniform vec4 box, part; uniform vec2 canvas, turn, bend, whole; uniform vec3 red; uniform float split, veil; vec2 through(vec2 q, vec4 r, vec2 t) { vec2 k = (r.xy + q * r.zw - .5) * whole; return vec2(k.x * t.x + k.y * t.y, k.y * t.x - k.x * t.y) / whole + .5; } float inside(vec2 p) { vec2 d = min(p, 1. - p), w = max(fwidth(p), 1e-6); return clamp(d.x / w.x + .5, 0., 1.) * clamp(d.y / w.y + .5, 0., 1.); }
    void main() { vec2 p = vec2(uv.x, 1. - uv.y) * canvas, b = (p - box.xy) / box.zw, q = turn.y == 0. ? b : through(b, vec4(0., 0., 1., 1.), turn); float a = inside(q); vec3 c = clamp(texture(src, q).rgb, 0., 1.), w = clamp(texture(was, through(b, part, bend)).rgb, 0., 1.); if (veil > .5) c = mix(c, red, (1. - cover(q * px)) * .13); if (p.x < split) c = w;
      float n = fract(52.9829189 * fract(dot(floor(gl_FragCoord.xy), vec2(.06711056, .00583715)))) - .5; o = vec4((c + n / 255.) * a, a); }`,
};
const NOISE = [.8002, .2735, .1202, .0585, .0291], turned = a => [Math.cos(a * Math.PI / 180), Math.sin(a * Math.PI / 180)];

export class Develop {
  // seen(name, levels): what a picture is made of, a moment after it is drawn
  constructor(canvas, { ready, seen }) { this.el = canvas; this.ready = ready; this.seen = seen; this.stop = new AbortController(); canvas.addEventListener("webglcontextlost", e => { e.preventDefault(); this.dead(); }); canvas.addEventListener("webglcontextrestored", () => this.open()); }
  dead() { this.gl = this.cleaned = null; this.on = false; this.stages = new Map(); this.probes = {}; }
  async open() {
    try {
      const got = this.got ??= Promise.all(RAW.map(async u => createImageBitmap(await (await fetch(u, { signal: this.stop.signal })).blob(), { colorSpaceConversion: "none", premultiplyAlpha: "none" }))), [a, b] = await got; if (this.over) return;
      this.dead(); const gl = this.el.getContext("webgl2", { alpha: true, antialias: false, depth: false, powerPreference: "high-performance" }); if (!gl || !gl.getExtension("EXT_color_buffer_float") && !gl.getExtension("EXT_color_buffer_half_float")) return; this.gl = gl; this.programs = {};
      gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE); const t = [a, b].map(m => { const t = this.texture(gl.LINEAR); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, m); return t; });
      this.sensor = this.target(W, H, true); this.pass("sensor", this.sensor, { src: t[0], low: t[1] }); this.mips(this.sensor); t.forEach(k => gl.deleteTexture(k)); this.lut = this.texture(gl.LINEAR); this.map = this.texture(gl.LINEAR); this.mapped = null; this.auto = null; gl.bindTexture(gl.TEXTURE_2D, this.map); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, null); this.on = true; this.ready();
    } catch (e) { if (!this.over) this.got = null; }
  }
  gone() { this.over = true; this.stop.abort(); this.got?.then(l => l.forEach(b => b.close()), () => {}); const { gl } = this; this.dead(); gl?.getExtension("WEBGL_lose_context")?.loseContext(); this.el.width = this.el.height = 1; }

  // ---- what WebGL needs
  texture(how) { const { gl } = this, t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); for (const [k, v] of [["WRAP_S", "CLAMP_TO_EDGE"], ["WRAP_T", "CLAMP_TO_EDGE"]]) gl.texParameteri(gl.TEXTURE_2D, gl["TEXTURE_" + k], gl[v]); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, how); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, how); return t; }
  target(w, h, mips, bytes) { const { gl } = this, tex = this.texture(bytes ? gl.NEAREST : gl.LINEAR), fb = gl.createFramebuffer(); gl.texStorage2D(gl.TEXTURE_2D, mips ? 11 : 1, bytes ? gl.RGBA8 : gl.RGBA16F, w, h); if (mips) gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0); return { tex, fb, w, h }; }
  drop(t) { if (!t) return; this.gl.deleteTexture(t.tex); this.gl.deleteFramebuffer(t.fb); }
  mips(t) { const { gl } = this; gl.bindTexture(gl.TEXTURE_2D, t.tex); gl.generateMipmap(gl.TEXTURE_2D); }
  program(name) {
    if (this.programs[name]) return this.programs[name]; const { gl } = this, p = gl.createProgram(), add = (k, s) => { const o = gl.createShader(k); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS) && !gl.isContextLost()) console.error(name, gl.getShaderInfoLog(o)); gl.attachShader(p, o); };
    add(gl.VERTEX_SHADER, "#version 300 es\nout vec2 uv; void main() { uv = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2.; gl_Position = vec4(uv * 2. - 1., 0., 1.); }"); add(gl.FRAGMENT_SHADER, SHADERS[name]); gl.linkProgram(p); const u = {}; for (let i = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i--;) { const a = gl.getActiveUniform(p, i); u[a.name.replace("[0]", "")] = [gl.getUniformLocation(p, a.name), a.type]; } return this.programs[name] = { p, u };
  }
  // draws with a shader into a target (none: the canvas)
  pass(name, to, vals = {}, blend) {
    const { gl } = this, { p, u } = this.program(name); gl.useProgram(p); let unit = 0; vals.px ??= to ? [to.w, to.h] : [1, 1];
    for (const [k, [at, type]] of Object.entries(u)) { const v = vals[k] ?? 0; if (type === gl.SAMPLER_2D) { gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(gl.TEXTURE_2D, v?.tex ?? v ?? null); gl.uniform1i(at, unit++); } else if (type === gl.FLOAT) gl.uniform1f(at, v); else if (type === gl.INT) gl.uniform1i(at, v); else if (type === gl.FLOAT_VEC2) gl.uniform2fv(at, v || [0, 0]); else if (type === gl.FLOAT_VEC3) gl.uniform3fv(at, v || [0, 0, 0]); else if (type === gl.FLOAT_VEC4) gl.uniform4fv(at, v || [0, 0, 0, 0]); else gl.uniformMatrix3fv(at, true, v); }
    gl.activeTexture(gl.TEXTURE0); gl.bindFramebuffer(gl.FRAMEBUFFER, to?.fb ?? null); gl.viewport(0, 0, to?.w ?? this.el.width, to?.h ?? this.el.height); blend ? (gl.enable(gl.BLEND), gl.blendFunc(gl.ONE, gl.ONE)) : gl.disable(gl.BLEND); gl.drawArrays(gl.TRIANGLES, 0, 3);
  }
  // the sensor on so many pixels, in numbers
  read(w, h) { const { gl } = this, t = this.target(w, h), out = new Float32Array(w * h * 4); this.pass("copy", t, { src: this.sensor }); gl.readPixels(0, 0, w, h, gl.RGBA, gl.FLOAT, out); this.drop(t); return out; }

  // ---- white balance and highlights
  light(p) { return p.balance === "As shot" ? SHOT : p.balance === "Auto" ? this.auto ??= this.gray() : p; }
  // gray on average, without what is clipped
  gray() { if (!this.on) return SHOT; const v = this.read(100, 67), s = [0, 0, 0]; for (let i = 0; i < v.length; i += 4) if (Math.max(v[i], v[i + 1], v[i + 2]) < .98) for (let c = 0; c < 3; c++) s[c] += v[i + c]; return lightOf([s[1] / s[0], 1, s[1] / s[2]]); }
  // the light that makes what is at x, y of the photo gray
  pick(x, y) { if (!this.on) return null; const { gl } = this, t = this.target(5, 5), v = new Float32Array(100), s = [0, 0, 0]; this.pass("crop", t, { src: this.sensor, box: [x - 8, y - 8, 16, 16], size: [W, H], turn: [1, 0] }); gl.readPixels(0, 0, 5, 5, gl.RGBA, gl.FLOAT, v); this.drop(t); for (let i = 0; i < 100; i++) if (i % 4 < 3) s[i % 4] += v[i]; return Math.min(...s) > 1e-6 ? lightOf([s[1] / s[0], 1, s[1] / s[2]]) : null; }
  // how the channels were to each other around what is clipped, spread into it (recover_highlights of dcraw). k: the one that clips last
  rebuild(k, by) {
    const w = 400, h = 267, key = k; if (this.mapped?.key === key) return this.mapped.by; const v = this.read(w, h), out = new Float32Array(w * h * 4).fill(1), grow = .5;
    for (let c = 0; c < 3; c++) { if (c === k) continue; const m = new Float32Array(w * h), q = by[c] / by[k]; for (let i = 0; i < w * h; i++) { const a = v[i * 4 + c], b = v[i * 4 + k]; if (a > .488 && a < .977 && b > .366) m[i] = a / b * q; }
      let edge = []; const near = (i, f) => { const x = i % w, y = i / w | 0; for (let dy = -1; dy < 2; dy++) for (let dx = -1; dx < 2; dx++) if ((dx || dy) && x + dx >= 0 && x + dx < w && y + dy >= 0 && y + dy < h) f(i + dy * w + dx, dx && dy ? 1 : 2); }; for (let i = 0; i < w * h; i++) if (!m[i]) { let n = 0; near(i, j => { if (m[j]) n = 1; }); if (n) edge.push(i); }
      for (let t = 32 / grow; t-- && edge.length;) { const put = [], next = new Set(); for (const i of edge) { let s = 0, n = 0; near(i, (j, k) => { if (m[j]) { s += m[j] * k; n += k; } }); if (n > 3) put.push([i, (s + grow) / (n + grow)]); else next.add(i); } for (const [i, a] of put) m[i] = a; for (const [i] of put) near(i, j => { if (!m[j]) next.add(j); }); edge = [...next]; if (!put.length) break; }
      for (let i = 0; i < w * h; i++) out[i * 4 + c] = m[i] || 1; }
    const { gl } = this, half = new Float32Array(out); gl.bindTexture(gl.TEXTURE_2D, this.map); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, w, h, 0, gl.RGBA, gl.FLOAT, half); this.mapped = { key, by }; return by;
  }
  // the sensor without its noise
  clean(n) {
    if (!n) return this.sensor; if (this.cleaned?.n === n) return this.cleaned; const { gl } = this, z = this.cleaned ??= this.target(W, H, true), a = this.target(W, H), b = this.target(W, H), c = this.target(W, H), sum = this.target(W, H); let hi = a, lo = b; gl.bindFramebuffer(gl.FRAMEBUFFER, sum.fb); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); this.pass("root", hi, { src: this.sensor });
    NOISE.forEach((k, l) => { this.pass("hat", c, { src: hi, far: [2 ** l / W, 0] }); this.pass("hat", lo, { src: c, far: [0, 2 ** l / H] }); this.pass("keep", sum, { src: hi, low: lo, most: n * 10 * k / 46340 }, true); [hi, lo] = [lo, hi]; }); this.pass("square", z, { src: sum, low: hi }); this.mips(z); [a, b, c, sum].forEach(t => this.drop(t)); z.n = n; return z;
  }
  develop(to, p, light) {
    const by = multipliers(light.temp, light.tint), way = ["Clip", "Unclip", "Blend", "Rebuild"].indexOf(p.highlights); let share = [1, 1, 1]; const src = this.clean(p.noise); if (way === 3) { const k = by.indexOf(Math.max(...by)), was = this.rebuild(k, by); share = by.map((v, c) => v / by[k] / (was[c] / was[k])); }
    this.pass("develop", to, { src, map: this.map, by, share, way, gain: 2 ** p.ev, rgb: TO_RGB });
  }

  // ---- the chain. Each step keeps its picture until something before it or in it changes
  step(id, key, w, h, f) { let s = this.stages.get(id); if (s && (s.w !== w || s.h !== h)) { this.drop(s); s = null; } if (!s) this.stages.set(id, s = this.target(w, h)); s.used = true; if (s.key !== key) { f(s); s.key = key; this.drawn = true; } return s; }
  table(c) { const { gl } = this, f = c.map(curve), v = new Float32Array(4096); for (let i = 0; i < 1024; i++) for (let k = 0; k < 4; k++) v[i * 4 + k] = f[k](i / 1023); gl.bindTexture(gl.TEXTURE_2D, this.lut); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, 1024, 1, 0, gl.RGBA, gl.FLOAT, v); }
  effect(n, src, to, k) {
    const { p } = n, m = n.mask && !n.mask.off ? n.mask : null, v = { src, ...m && { masked: 1, ab: [...m.a, ...m.b].map(x => x * k), feather: m.feather * k, flip: +m.invert } };
    if (n.kind === "toneeq") Object.assign(v, { band: BANDS.flatMap(b => p[b]), radius: p.smoothing / 100 * .05 * Math.min(to.w, to.h), show: +p.bands }); else if (n.kind === "curves") { this.table(p.curves); v.lut = this.lut; } else if (n.kind === "exposure") Object.assign(v, { stops: p.exposure, lift: p.lift, gam: p.gamma, gain: p.gain, offset: p.offset }); else Object.assign(v, p, { skin: +p.skin }); this.pass(n.kind, to, v);
  }
  // nodes: the raw photo, then its effects. cut: also what a Crop leaves out (it is being set). Gives the picture and what it is of
  run(nodes, size, cut) {
    this.drawn = false; this.size = size; this.bend = 0; for (const s of this.stages.values()) s.used = false; const [raw, ...rest] = nodes, k = size / W, light = this.light(raw.p); let w = size, h = Math.round(H * k), key = JSON.stringify([raw.p, light, w]), at = this.step(raw.id, key, w, h, t => this.develop(t, raw.p, light)), box = { x: 0, y: 0, w: W, h: H }; const into = {};
    for (const n of rest) { if (n.off) continue; into[n.id] = at; if (n.kind === "crop") { if (cut === n.id) continue; const b = box = kept(n.p); this.bend = n.p.straighten; w = Math.max(1, Math.round(b.w * k)); h = Math.max(1, Math.round(b.h * k)); key += JSON.stringify([n.p]); const src = at; at = this.step(n.id, key, w, h, t => this.pass("crop", t, { src, box: [b.x, b.y, b.w, b.h], size: [W, H], turn: turned(n.p.straighten) })); continue; } key += JSON.stringify([n.kind, n.p, n.mask]); const src = at; at = this.step(n.id, key, w, h, t => this.effect(n, src, t, k)); }
    this.out = at; this.box = box; this.into = into; return this;
  }
  before(size) { const p = { balance: "As shot", ev: 0, highlights: "Clip", noise: 0 }; return this.step("before", size, size, Math.round(H * size / W), t => this.develop(t, p, SHOT)); }
  tidy() { for (const [id, s] of this.stages) if (!s.used && id !== "before") { this.drop(s); this.stages.delete(id); } }
  // box: where the picture is, in pixels of the canvas. split: up to where it is the one before. turn: how far a crop that is being set turns it
  show({ box, split, turn = 0, mask, red }) { const { gl } = this, was = split > 0 ? this.before(this.size) : this.out, b = this.box, k = this.out.w / b.w; gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); this.pass("view", null, { src: this.out, was, box, split, canvas: [this.el.width, this.el.height], turn: turned(turn), part: [b.x / W, b.y / H, b.w / W, b.h / H], bend: turned(turn || this.bend), whole: [W, H], px: [this.out.w, this.out.h], ...mask && { veil: 1, ab: [...mask.a, ...mask.b].map(v => v * k), feather: mask.feather * k, flip: +mask.invert, red } }); }

  // ---- how many pixels have each level. The card is not waited for
  probe(name, tex) {
    if (!tex) return; const { gl } = this, [w, h] = SEE, s = this.probes[name] ??= { ...this.target(w, h, false, true), pack: gl.createBuffer(), data: new Uint8Array(w * h * 4) }; if (s.fence) { s.again = tex; return; } this.pass("copy", s, { src: tex }); gl.bindBuffer(gl.PIXEL_PACK_BUFFER, s.pack); gl.bufferData(gl.PIXEL_PACK_BUFFER, s.data.length, gl.STREAM_READ); gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, 0); gl.bindBuffer(gl.PIXEL_PACK_BUFFER, null); s.fence = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0); gl.flush();
  }
  // whether something is still to come
  poll() {
    let more = false; const { gl } = this; for (const [name, s] of Object.entries(this.probes)) { if (!s.fence) continue; const r = gl.clientWaitSync(s.fence, 0, 0); if (r === gl.TIMEOUT_EXPIRED) { more = true; continue; } gl.deleteSync(s.fence); s.fence = null; gl.bindBuffer(gl.PIXEL_PACK_BUFFER, s.pack); gl.getBufferSubData(gl.PIXEL_PACK_BUFFER, 0, s.data); gl.bindBuffer(gl.PIXEL_PACK_BUFFER, null); const n = s.data.length / 4, bins = [0, 1, 2, 3].map(() => new Float32Array(256)), d = s.data; for (let i = 0; i < d.length; i += 4) { const r = d[i], g = d[i + 1], b = d[i + 2]; bins[0][r]++; bins[1][g]++; bins[2][b]++; bins[3][Math.round(r * .2126 + g * .7152 + b * .0722)]++; } for (const b of bins) for (let i = 0; i < 256; i++) b[i] /= n; this.seen(name, bins); if (s.again && this.gl.isTexture(s.again.tex)) { const t = s.again; s.again = null; this.probe(name, t); more = true; } } return more;
  }
  // the whole picture in its own size, as a file
  async save(nodes) { const { gl } = this, had = this.stages; this.stages = new Map(); this.run(nodes, W); const { w, h } = this.out, t = this.target(w, h, false, true), px = new Uint8ClampedArray(w * h * 4); this.pass("copy", t, { src: this.out }); gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, px); this.drop(t); this.stages.forEach(s => this.drop(s)); this.stages = had; const c = document.createElement("canvas"); c.width = w; c.height = h; c.getContext("2d").putImageData(new ImageData(px, w, h), 0, 0); return new Promise(r => c.toBlob(r, "image/png")); }
}
export const BANDS = ["blacks", "shadows", "midtones", "highlights", "whites"];
