// The wallpaper, blurred once into a small picture, of which a frosted surface shows its part. Firefox uses it for all frost,
// because it blurs again whatever lies behind a window at every small change near it. Elsewhere backdrop-filter does this,
// but not in a window that grows out of its icon: what is cut or half transparent sees nothing behind it, so it has the picture.
import { wallOf, midUrl, state } from "./state.js";
export const STILL = CSS.supports("-moz-appearance", "none"); if (STILL) document.documentElement.classList.add("still-frost");
const made = new Map(), Q = 4;
const at = (v, room) => /%$/.test(v) ? room * parseFloat(v) / 100 : parseFloat(v) || 0;
// src, blurred and coloured, on a canvas. Safari's has no filters: there it is made very small and then large again
export function soften(g, src, x, y, w, h, filter) {
  g.imageSmoothingQuality = "high"; g.filter = filter; if ("filter" in CanvasRenderingContext2D.prototype) return g.drawImage(src, x, y, w, h);
  const n = (f, d) => { const v = filter.match(new RegExp(f + "\\(([\\d.]+)(%?)")); return v ? v[1] / (v[2] ? 100 : 1) : d; }, r = n("blur", 8), b = n("brightness", 1);
  for (const s of [r * 1.6, r * .5]) { const t = document.createElement("canvas"); t.width = Math.max(2, Math.round(w / s)); t.height = Math.max(2, Math.round(h / s)); const c = t.getContext("2d"); c.imageSmoothingQuality = "high"; c.drawImage(src, 0, 0, t.width, t.height); src = t; }
  g.drawImage(src, x, y, w, h); if (b < 1) { g.fillStyle = `rgb(0 0 0 / ${1 - b})`; g.fillRect(x, y, w, h); }
}
export async function bake(wall, url, W, H, filter) {
  const img = new Image(); img.src = url; await img.decode(); const cs = getComputedStyle(wall), size = cs.backgroundSize.split(",")[0].trim().split(" "), pos = cs.backgroundPosition.split(",")[0].trim().split(" "), iw = img.naturalWidth, ih = img.naturalHeight;
  const k = size[0] === "cover" ? Math.max(W / iw, H / ih) : (size[0] === "auto" ? at(size[1], H) / ih : at(size[0], W) / iw), w = Math.ceil(W / Q), hh = Math.ceil(H / Q), p = 24;
  const a = document.createElement("canvas"), c = a.getContext("2d"); a.width = w + 2 * p; a.height = hh + 2 * p; c.imageSmoothingQuality = "high";
  c.drawImage(img, p + at(pos[0], W - iw * k) / Q, p + at(pos[1] ?? pos[0], H - ih * k) / Q, iw * k / Q, ih * k / Q);
  // past its edges the picture goes on as it ends
  c.drawImage(a, p, p, 1, hh, 0, p, p, hh); c.drawImage(a, p + w - 1, p, 1, hh, p + w, p, p, hh); c.drawImage(a, 0, p, a.width, 1, 0, 0, a.width, p); c.drawImage(a, 0, p + hh - 1, a.width, 1, 0, p + hh, a.width, p);
  const b = document.createElement("canvas"), g = b.getContext("2d"); b.width = w; b.height = hh; soften(g, a, -p, -p, a.width, a.height, filter.replace(/blur\(([\d.]+)px\)/, (_, v) => `blur(${v / Q}px)`)); return b.toDataURL();
}
export function frost(desk) {
  if (!desk.W) return; const { root, W, H } = desk, kind = state.scheme + state.transparency, filter = root.filters?.[kind] ?? ((root.filters ??= {})[kind] = getComputedStyle(root).getPropertyValue("--tk-b-filter").trim()); root.style.setProperty("--fw", W + "px"); root.style.setProperty("--fh", H + "px");
  desk.vds.forEach((vd, i) => { const p = wallOf(desk.n > 1 ? i : state.cur), url = midUrl(p), key = [url, W, H].join(), wall = desk.walls.children[i]; vd.frost = key; const put = v => { if (vd.frost !== key) return; vd.style.setProperty("--fr", v); if (i === desk.cur) root.style.setProperty("--fr", v); };
    if (vd.fr === key) { if (i === desk.cur) made.get(key)?.then(put); return; } vd.fr = key; if (!made.has(key)) { made.set(key, bake(wall, url, W, H, filter).then(v => `url("${v}")`)); if (made.size > 24) made.delete(made.keys().next().value); } made.get(key).then(put, () => {}); });
}
// el shows the frost of the place where it is now. The panel has it ready everywhere: nothing lies behind a floating panel but the
// wallpaper, and while a window is dragged a blur less makes every frame a good bit cheaper
export function still(el, desk, always) {
  if (!STILL && !always) return; let i = el.fr; if (!i?.isConnected || i.parentElement.parentElement !== el) { const f = document.createElement("div"); f.className = "fr"; f.setAttribute("aria-hidden", "true"); f.append(i = el.fr = document.createElement("i")); el.append(f); el.classList.add("sf"); }
  let x = 0, y = 0; for (let o = el; o && o !== desk.root; o = o.offsetParent) { x += o.offsetLeft; y += o.offsetTop; } i.style.transform = `translate(${-x}px,${-y}px)`; if (always) return;
  el.lies = { x: x - 60, y: y - 60, w: el.offsetWidth + 120, h: el.offsetHeight + 120 }; (desk.frosted ??= new Set()).add(el); under(el, desk);
}
// the windows behind it, as the two colors that are left of them after the blur
function under(el, desk) {
  const b = el.lies, all = (desk.peeking ? [] : desk.stack()).filter(({ g }) => g.x < b.x + b.w && g.x + g.w > b.x && g.y < b.y + b.h && g.y + g.h > b.y).reverse(), key = all.map(w => [w.g.x, w.g.y, w.g.w, w.g.h]).join(); if (el.lain === key && el.fr.firstChild) return; el.lain = key;
  const u = document.createElement("u"); for (const { g, head = 0, foot = 0 } of all) { const e = document.createElement("b"); e.style.cssText = `left:${g.x}px;top:${g.y}px;width:${g.w}px;height:${g.h - head - foot}px;border-width:${head}px 0 ${foot}px`; u.append(e); } el.fr.replaceChildren(u);
}
// called when windows move, come or go
export function refrost(desk) { if (!desk.frosted?.size || desk.frosting) return; desk.frosting = requestAnimationFrame(() => { desk.frosting = 0; for (const el of desk.frosted) el.isConnected && el.fr?.isConnected ? under(el, desk) : desk.frosted.delete(el); }); }
