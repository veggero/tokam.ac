// The video wallpaper: a night in time lapse, drawn live. The sky turns around the pole star, behind a mountain ridge.
import { h } from "./kit.js";
import { calm, on as heard } from "./state.js";
import { soften } from "./frost.js";
const rnd = s => () => (s = Math.imul(s ^ s >>> 15, 2246822519) + 1 | 0, ((s ^ s >>> 13) >>> 0) / 4294967296);
const STARS = (r => Array.from({ length: 620 }, () => ({ r: Math.sqrt(r()) * 1.25, a: r() * 6.2832, m: r() ** 4, t: r() })))(rnd(7));
const ridge = (seed, rough) => { const r = rnd(seed), p = Array.from({ length: 6 }, (_, i) => [r() * 6.28, (i + 1) ** 1.25 * (1 + r()), rough / (i + 1) ** 1.05]); return x => p.reduce((s, [o, f, a]) => s + (1 - Math.abs(Math.sin(x * f + o))) ** 1.25 * a, 0); };
const HILLS = [[ridge(3, .2), .2, .19], [ridge(11, .13), .12, .11], [ridge(29, .07), .04, .05]];
// behind: gets a blurred copy of it. frost: the element whose frost that is; without, it is that of the lock screen
export function film(host, behind, frost) {
  const el = h(`<canvas class="film" aria-hidden="true"></canvas>`), c = el.getContext("2d"); host.append(el); const mist = document.createElement("canvas"), fog = mist.getContext("2d"); mist.className = "film"; behind?.append(mist); let soft = false, W = 0, H = 0, on = false, id, t0 = 0, time = 40, last = 0;
  // three pictures, made when the size or the colour changes: the sky, the stars around the pole, and the ridges with the haze above them
  const pic = (w, h, f) => { const o = document.createElement("canvas"); o.width = w; o.height = h; f(o.getContext("2d")); return o; };
  let look = [18, "brightness(65.12%) contrast(86%) saturate(150%)"], hue, sky, stars, front, px, py, R;
  const make = () => { const fill = (g, y, stops) => { const f = g.createLinearGradient(0, y, 0, H); stops.forEach(([o, c]) => f.addColorStop(o, c)); g.fillStyle = f; g.fillRect(0, y, W, H - y); };
    px = W * .66; py = H * .6; R = Math.hypot(px, py); const D = R, k = Math.max(1, H / 700), S = Math.min(2400, Math.ceil(R * 2)), z = S / 2 / R;
    sky = pic(W, H, g => fill(g, 0, [[0, `hsl(${hue} 62% 7%)`], [.55, `hsl(${hue} 52% 21%)`], [.88, `hsl(${hue} 46% 46%)`], [1, `hsl(${hue} 60% 66%)`]]));
    stars = pic(S, S, g => { g.translate(S / 2, S / 2); g.scale(z, z); g.lineCap = "round"; for (const s of STARS) { const r = s.r * D; if (r > R) continue; g.strokeStyle = `hsl(${hue + (s.t - .5) * 90} 90% ${84 + s.m * 12}% / ${.22 + s.m * .75})`; g.lineWidth = (.7 + s.m * 1.7) * k; g.beginPath(); g.arc(0, 0, r, s.a, s.a + .05 + s.m * .1); g.stroke(); } });
    front = pic(W, H, g => { const m = g.createLinearGradient(0, H * .62, 0, H * .92); m.addColorStop(0, "transparent"); m.addColorStop(1, "#000"); g.fillStyle = m; g.fillRect(0, H * .62, W, H * .38); g.globalCompositeOperation = "source-in"; g.drawImage(sky, 0, 0); g.globalCompositeOperation = "source-over";
      HILLS.forEach(([f, base, l], i) => { g.fillStyle = `hsl(${hue + 8 - i * 4} ${46 - i * 4}% ${l * 100}%)`; g.beginPath(); g.moveTo(0, H); for (let x = 0; x <= W + 4; x += 4) g.lineTo(x, H * (1 - base) - f(x / Math.max(W, H * 1.2) * 3.4 + i * 1.7) * H * .75); g.lineTo(W, H); g.fill(); }); }); };
  const draw = () => { if (!sky) make(); c.drawImage(sky, 0, 0); c.save(); c.translate(px, py); c.rotate(-time * .022); c.drawImage(stars, -R, -R, 2 * R, 2 * R); c.restore(); c.drawImage(front, 0, 0); if (soft && behind) { const k = el.clientWidth / mist.width, p = 6; soften(fog, el, -p, -p, mist.width + 2 * p, mist.height + 2 * p, `blur(${look[0] / k}px) ${look[1]}`); } };
  const tint = () => { const m = frost && getComputedStyle(frost).getPropertyValue("--tk-b-filter").match(/blur\(([\d.]+)px\)(.*)/); if (m && look[1] !== m[2].trim()) { look = [+m[1], m[2].trim()]; if (W && !on && sky) draw(); } const n = +getComputedStyle(el).getPropertyValue("--tk-hue") || 220; if (n === hue) return; hue = n; sky = null; if (W && !on) draw(); }; const off = heard(tint);
  const step = now => { id = requestAnimationFrame(step); if (now - last < 32) return; time += Math.min(.1, (now - last) / 1000); last = now; draw(); };
  const go = () => { cancelAnimationFrame(id); if (on && !calm()) { last = performance.now(); id = requestAnimationFrame(step); } else if (W) draw(); };
  const ro = new ResizeObserver(() => { const k = Math.min(1.5, devicePixelRatio); W = el.width = Math.max(2, Math.round(el.clientWidth * k)); H = el.height = Math.max(2, Math.round(el.clientHeight * k)); mist.width = 240; mist.height = Math.max(2, Math.round(240 * H / W)); sky = null; tint(); draw(); }); ro.observe(el);
  const io = new IntersectionObserver(es => { on = es.at(-1).isIntersecting; go(); }); io.observe(el);
  return { el, set soft(v) { soft = v; if (W) draw(); }, gone() { cancelAnimationFrame(id); on = false; off(); ro.disconnect(); io.disconnect(); el.remove(); mist.remove(); } };
}
