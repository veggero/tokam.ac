// What the page and every desktop on it share: light or dark, a wallpaper for each virtual desktop, the accent and
// the style's three sliders. set() changes some of it, on() hears about it.
import { WALLS } from "./walls.js";
import { colors, contrast } from "./colors.js";
export { WALLS };
const html = document.documentElement;
export const DEFAULTS = { scheme: null, walls: ["glass-trans", "glass-tokamak", "glass-green"], names: [], per: true, cur: 0, accent: null, transparency: 12, corners: 9, density: 0, speed: 1 };
export const state = { ...DEFAULTS, walls: [...DEFAULTS.walls], names: [] };
const heard = new Set();
export const on = f => { heard.add(f); return () => heard.delete(f); };
export const wallOf = (d = state.cur) => WALLS.find(w => w.id === state.walls[state.per ? d : 0]) ?? WALLS[0];
export const wallUrl = (w, small) => `walls/${w.id}-${w.same ? "light" : state.scheme}${small ? "-s" : ""}.webp`;
// for where it is shown small, but larger than a thumbnail
export const midUrl = (w, scheme = state.scheme) => w.photo ? wallUrl(w) : `walls/${w.id}-${scheme}-m.webp`;
export const thumbUrl = (w, scheme = state.scheme) => `walls/${w.id}-${w.same ? "light" : scheme}-s.webp`;
const still = matchMedia("(prefers-reduced-motion: reduce)");
export const calm = () => still.matches;

// ---- colour, as kit/tokamak/build.py makes it from a wallpaper's hue ------------------------------------------------
function hsl(h, s, l = .57) {
  h = ((h % 360) + 360) % 360 / 360;
  const q = l < .5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q;
  const f = t => { t = (t + 1) % 1; return t < 1 / 6 ? p + (q - p) * 6 * t : t < .5 ? q : t < 2 / 3 ? p + (q - p) * (2 / 3 - t) * 6 : p; };
  return [f(h + 1 / 3), f(h), f(h - 1 / 3)].map(v => Math.round(v * 255));
}
// the hue at the lightness that has this contrast on `on`: from `l` on in steps, darker or lighter
function tone(h, s, l, on, want) {
  const step = contrast(on, [0, 0, 0]) > 7 ? -.005 : .005;
  let c = hsl(h, s, l);
  while (contrast(c, on) < want && l > .02 && l < .98) c = hsl(h, s, l += step);
  return c;
}
const SETS = { window: "Window", header: "Header", view: "View", button: "Button", tooltip: "Tooltip", complementary: "Complementary", "header-inactive": "Header][Inactive", selection: "Selection" };
export function css(scheme, hue, sat, light) {
  const accent = hsl(hue, sat, light), C = colors(scheme, accent), rgb = v => v.length > 3 ? `rgb(${v.slice(0, 3)},${v[3] / 255})` : `rgb(${v})`, dark = scheme === "dark", k = light ? sat : .8, out = ["--frame-contrast:10%", `--tk-hue:${Math.round(hue)}`];
  for (const [set, from] of Object.entries(SETS)) for (const [e, v] of Object.entries(C[from])) out.push(`--${set}-${e.replace(/(?!^)([A-Z])/g, "-$1").toLowerCase()}:${rgb(v)}`);
  out.push(`--tk-b-rgb:${C.Header.BackgroundNormal.join(" ")}`, `--tk-ink:${C.Window.ForegroundNormal.join(" ")}`);
  // the page around the desktop: the same hue, on a ground a step further from white (or from black)
  const c = Math.max(.74, Math.min(.96, sat * 1.15)), paper = dark ? hsl(hue, c * .34, .075) : hsl(hue, c * .62, .925), white = [255, 255, 255];
  out.push(`--paper:${rgb(paper)}`, `--ink:${rgb(dark ? hsl(hue, .3, .95) : hsl(hue, .45, .11))}`, `--muted:${rgb(dark ? tone(hue, .16, .66, paper, 7) : tone(hue, .22, .36, paper, 6))}`,
    `--line:${rgb(dark ? hsl(hue, c * .3, .2) : hsl(hue, c * .4, .81))}`, `--mark:${rgb(dark ? tone(hue, Math.min(k, .72), .52, paper, 4.2) : tone(hue, k, .52, paper, 3.4))}`,
    `--link:${rgb(dark ? tone(hue, k, .66, paper, 6) : tone(hue, k, .44, paper, 4.9))}`, `--strip:${rgb(dark ? hsl(hue, c * .36, .135) : hsl(hue, c * .6, .865))}`, `--fill:${rgb(tone(hue, Math.min(k, .76), .5, white, 4.8))}`);
  return out.join(";");
}
// the ground of the page and its strips with this wallpaper
export const grounds = (w, scheme = state.scheme) => { const c = css(scheme, ...(state.accent == null ? w[scheme] : [state.accent, .8])); return ["paper", "strip"].map(n => c.match(new RegExp(`--${n}:rgb\\(([^)]*)\\)`))[1].split(",").map(Number)); };
const sheet = document.createElement("style"); document.head.append(sheet);
export function paintColours() {
  const w = wallOf(), pick = s => state.accent == null ? w[s] : [state.accent, .8];
  sheet.textContent = ["light", "dark"].map(s => `html[data-style="tokamak"][data-scheme="${s}"],[data-style="tokamak"] [data-scheme="${s}"]{${css(s, ...pick(s))}}`).join("\n");
  html.dataset.scheme = state.scheme;
  const r = state.corners, st = html.style;
  for (const [k, v] of Object.entries({ "--tk-r-window": r, "--tk-r-popup": r, "--tk-r": r, "--tk-r-card": Math.max(0, r - 1), "--tk-r-item": Math.max(0, r - 1) })) r === 9 ? st.removeProperty(k) : st.setProperty(k, v + "px");
  st.setProperty("--den", state.density + "px");
  for (const [k, v] of Object.entries({ "--u-transparency": state.transparency, "--u-corner-radius": r, "--u-density": state.density })) st.setProperty(k, v);
}
// the three colours that go into the icons
export const palette = (st = state) => { const w = WALLS.find(w => w.id === st.walls[st.per ? st.cur : 0]) ?? WALLS[0], a = hsl(...(st.accent == null ? w[st.scheme] : [st.accent, .8])), C = colors(st.scheme, a).Window; return { text: `rgb(${C.ForegroundNormal})`, hl: `rgb(${a})`, bg: `rgb(${C.BackgroundNormal})` }; };
// what has to be there before the page changes: pictures, decoded
export const prepare = new Set(), decoded = new Map();
const picture = u => { if (!decoded.has(u)) { const i = new Image(); i.src = u; decoded.set(u, i); } return decoded.get(u).decode().catch(() => {}); };
prepare.add(next => { const w = WALLS.find(w => w.id === next.walls[next.per ? next.cur : 0]) ?? WALLS[0]; return picture(`walls/${w.id}-${w.same ? "light" : next.scheme}.webp`); });
// smooth: the pictures are there first, then the colours change at once and the wallpaper cross-fades (wm.js). Fading the
// whole page instead (a view transition) froze it for a moment on slower computers
// a change that is passing leaves it at that until `rested` is called: everything has to be styled again for it, which costs a frame or two
export const rested = () => html.classList.remove("recolour");
export function set(change, { smooth = false, passing } = {}) {   // passing: not to be remembered
  // (nothing fades to its new colours by itself: a surface would lag behind the text on it)
  const apply = () => { html.classList.add("recolour"); Object.assign(state, change); paintColours(); heard.forEach(f => f(change)); if (passing) return; void document.body.offsetWidth; html.classList.remove("recolour"); keep(); };
  if (!smooth || calm() || document.hidden) return apply();
  const next = { ...state, ...change };
  Promise.race([Promise.all([...prepare].map(f => f(next))), new Promise(r => setTimeout(r, 250))]).then(apply);
}
export const setWall = (id, d = state.cur, o = { smooth: true }) => { const walls = [...state.walls]; walls[state.per ? d : 0] = id; set({ walls, accent: null }, o); };
export function reset() { set({ ...DEFAULTS, walls: [...DEFAULTS.walls], names: [], scheme: state.scheme }, { smooth: true }); }
// the wallpaper and the scheme are remembered for the next visit
function keep() { try { localStorage.setItem("tokamak-glass-2", JSON.stringify({ scheme: state.scheme, walls: state.walls, names: state.names })); } catch {} }
try { const k = JSON.parse(localStorage.getItem("tokamak-glass-2")); if (k && /^(light|dark)$/.test(k.scheme) && k.walls?.length && k.walls.every(i => WALLS.some(w => w.id === i))) Object.assign(state, { scheme: k.scheme, walls: k.walls, names: (k.names ?? []).map(String) }); } catch {}
state.scheme ??= matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
paintColours();
