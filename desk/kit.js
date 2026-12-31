// The mockup kit's parts, live: icons, small builders, the light under the pointer (glaze), the soft focus around what is
// open (veil). Looks come from kit.css; this follows plasma-mockups/kit/kit.js.
import { MAP, SVG } from "./icons.js";
import { moving, settled } from "./motion.js";
import { on, palette, prepare, state } from "./state.js";
import { LIGHT, NEAR, LIGHT_TIME } from "./scheme.js";
import { STILL } from "./frost.js";
export const h = markup => { const t = document.createElement("template"); t.innerHTML = markup.trim(); return t.content.firstElementChild; };
// what is drawn on the canvases of `from` goes along to its copy (WebGL has it only right after it was painted)
export const ink = (from, to) => { const all = to.querySelectorAll("canvas"); from.querySelectorAll("canvas").forEach((c, i) => { c.paint?.(); if (c.width && c.height) all[i].getContext("2d").drawImage(c, 0, 0); }); return to; };
export const esc = s => String(s).replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);

// ---- icons: pictures, not elements, so a desktop full of them stays light. One of a single colour is a mask over the
// colour of the text around it, one with an accent in it is two masks; the colourful ones are images, made again when the
// accent changes. The rules are written when an icon is first used.
const sheet = document.createElement("style"), tinted = document.createElement("style"); document.head.append(sheet, tinted);
const COLOUR = /#[0-9a-f]{3,8}\b|rgba?\(|hsl|<image|stop-color=|fill="(?!none|currentColor|url)[a-z]+"/i, kinds = [], used = new Set(), scopes = new WeakMap(), keep = new Map();
const kindOf = i => { if (!kinds[i]) { const s = SVG[i], c = new Set([...s.matchAll(/ColorScheme-(\w+)/g)].map(m => m[1])), hex = COLOUR.test(s.replace(/(?:href="|url\()#[^")]*/g, "")); kinds[i] = hex || c.has("Background") ? c.size ? "tint" : "still" : [...c].some(k => k !== "Text") ? "duo" : "mono"; } return kinds[i]; };
const TEXT = /^(Text|ViewText|ButtonText)$/, ACC = /^(Accent|Highlight|ButtonFocus|ViewFocus)$/;
function uri(i, colour) {
  let s = SVG[i]; const c = [...new Set([...s.matchAll(/ColorScheme-(\w+)/g)].map(m => m[1]))];
  if (!/^<svg[^>]*\sxmlns=/.test(s)) s = s.replace("<svg", '<svg xmlns="http://www.w3.org/2000/svg"'); if (/xlink:/.test(s) && !/xmlns:xlink/.test(s)) s = s.replace("<svg", '<svg xmlns:xlink="http://www.w3.org/1999/xlink"');
  if (!/^<svg[^>]*\sviewBox=/.test(s)) { const w = s.match(/^<svg[^>]*\swidth="([\d.]+)/)?.[1], hh = s.match(/^<svg[^>]*\sheight="([\d.]+)/)?.[1]; if (w && hh) s = s.replace("<svg", `<svg viewBox="0 0 ${w} ${hh}"`); }
  // with no size of its own Firefox would take it for 300 by 150 and squeeze it
  if (!/^<svg[^>]*\swidth=/.test(s)) { const [, w, hh] = s.match(/^<svg[^>]*\sviewBox=\\?["'][\d.-]+[ ,]+[\d.-]+[ ,]+([\d.]+)[ ,]+([\d.]+)/) ?? []; if (w) s = s.replace("<svg", `<svg width="${w}" height="${hh}"`); }
  return `url("data:image/svg+xml,${encodeURIComponent(s.replace(/(<svg[^>]*>)/, `$1<style>${c.map(k => `.ColorScheme-${k}{color:${colour(k)}!important}`).join("")}</style>`)).replace(/'/g, "%27")}")`;
}
const made = new Map(), tint = (i, p) => { const k = i + p.text + p.hl + p.bg; let u = made.get(k); if (!u) { made.set(k, u = tinge(i, p)); if (made.size > 900) made.delete(made.keys().next().value); } return u; };
const tinge = (i, p) => uri(i, k => TEXT.test(k) ? p.text : ACC.test(k) ? p.hl : k === "Background" ? p.bg : p.hl);
const masks = (i, text) => { const k = i + "m" + text; let u = made.get(k); if (!u) made.set(k, u = uri(i, text === undefined ? () => "#000" : k => TEXT.test(k) === !!text ? "#000" : "transparent")); return u; };
// what the page shows are bitmaps of these pictures, made in quiet moments with the very pixels they have on the screen: a
// picture that is still an SVG has to be drawn again whenever something near it changes. id = 1000 * picture + size
const pic = new Map(), RULES = {}, of = id => Math.trunc(id / 1e3), px = id => Math.round(id % 1e3 * devicePixelRatio), shown = (u, id) => pic.get(px(id) + u) ?? u;
async function raster(id, u) {
  const z = px(id); if (pic.has(z + u)) return; const m = new Image(); m.src = u.slice(5, -2); try { await m.decode(); } catch { return; }
  const cv = document.createElement("canvas"), [w, hh] = (SVG[of(id)].match(/viewBox="[\d.-]+[ ,]+[\d.-]+[ ,]+([\d.]+)[ ,]+([\d.]+)/) ?? [0, 1, 1]).slice(1).map(Number), k = z / Math.max(w, hh); cv.width = cv.height = z; cv.getContext("2d").drawImage(m, (z - w * k) / 2, (z - hh * k) / 2, w * k, hh * k); pic.set(z + u, `url("${cv.toDataURL()}")`); if (pic.size > 1500) pic.delete(pic.keys().next().value);
}
const swap = i => { for (const r of RULES[i] ?? []) { const n = shown(r.u, i), set = v => r.rule.style.setProperty(r.prop, v, r.imp); if (n === r.now) continue;
  // (Firefox shows nothing until it has read the new picture: the old one stays under it that long)
  if (STILL && r.now === r.u) { set(`${n},${r.u}`); setTimeout(() => { if (r.now === n) set(n); }, 1500); } else set(n); r.now = n; } };
const own = id => { const i = of(id), k = kindOf(i); return k === "duo" ? [masks(i, 1), masks(i, 0)] : k === "tint" ? [tint(i, palette())] : [masks(i)]; };
function use(id) {
  if (used.has(id)) return; used.add(id); const i = of(id), k = kindOf(i), R = RULES[id] = [], put = (s, r) => s.sheet.cssRules[s.sheet.insertRule(r, s.sheet.cssRules.length)], add = r => put(sheet, r), pict = (s, sel, prop, u, imp = "") => R.push({ rule: put(s, `${sel}{${prop}:${shown(u, id)}${imp && "!" + imp}}`), prop, u, now: shown(u, id), imp });
  if (k === "mono") { add(`.i${id}{background-color:var(--icon-fg,var(--fg));mask:center/100% 100% no-repeat}`); pict(sheet, ".i" + id, "mask-image", masks(i)); }
  if (k === "duo") { const other = [...SVG[i].matchAll(/ColorScheme-(\w+)/g)].map(m => m[1]).find(k => !TEXT.test(k)), col = ACC.test(other) ? "var(--hl)" : other === "NegativeText" ? "var(--fg-negative)" : "var(--fg-neutral)";
    add(`.i${id}{position:relative}`); add(`.i${id}::before,.i${id}::after{content:"";position:absolute;inset:0;background:var(--icon-fg,var(--fg));mask:center/100% 100% no-repeat}`); add(`.i${id}::after{background:${col}}`); pict(sheet, `.i${id}::before`, "mask-image", masks(i, 1)); pict(sheet, `.i${id}::after`, "mask-image", masks(i, 0)); }
  if (k === "still") { add(`.i${id}{background:center/100% 100% no-repeat}`); pict(sheet, ".i" + id, "background-image", masks(i)); }
  if (k === "tint") { add(`.i${id}{background:center/100% 100% no-repeat}`); pict(tinted, ".i" + id, "background-image", tint(i, palette()), "important"); }
}
const recolour = () => { const p = palette(), k = p.text + p.hl; if (recolour.k === k) return; recolour.k = k; for (const i of used) if (kindOf(of(i)) === "tint") { RULES[i][0].u = tint(of(i), p); swap(i); } again(); };
// after a change of colour the new pictures become bitmaps too
let round = 0; const again = async all => { const me = ++round; for (const i of [...used]) if (all || kindOf(of(i)) === "tint") { await free(); if (me !== round) return; for (const u of own(i)) await raster(i, u); } await free(); if (me === round) for (const i of used) swap(i); };
let zoom = devicePixelRatio; addEventListener("resize", () => { if (zoom === devicePixelRatio) return; zoom = devicePixelRatio; for (const i of used) swap(i); again(true); });
on(recolour); recolour.k = palette().text + palette().hl;
// the pictures for the next colours are made before the page changes, so nothing flashes
const breath = () => new Promise(r => setTimeout(r));
prepare.add(async next => { const p = palette(next); let t = performance.now(); for (const i of [...used]) if (kindOf(of(i)) === "tint") { const u = tint(of(i), p); if (pic.has(px(i) + u)) continue; const m = new Image(); m.src = u.slice(5, -2); await m.decode().catch(() => {}); if (performance.now() - t > 6) { await breath(); t = performance.now(); } } });
// every icon that the page may show is written down and shown once, unseen, while nothing happens: the browser keeps it
const quiet = f => (window.requestIdleCallback ?? (f => setTimeout(f, 60)))(f), shelf = h(`<div aria-hidden="true" style="position:absolute;top:0;left:0;width:1px;height:1px;overflow:hidden;visibility:hidden;contain:strict"></div>`);
const order = () => [...new Set([...used, ...Object.values(MAP).flatMap(e => Object.entries(e).map(([z, i]) => i * 1e3 + +z))])];
let busyAt = 0; for (const n of ["pointermove", "pointerdown", "wheel", "scroll", "keydown", "touchstart"]) addEventListener(n, () => { busyAt = performance.now(); }, { passive: true, capture: true });
const free = async () => { do { await new Promise(r => setTimeout(r, 40)); await new Promise(quiet); } while (performance.now() - busyAt < 500 || moving() || document.documentElement.classList.contains("resting")); };
const rest = async all => {
  for (let n = 0; n < all.length;) { const d = await new Promise(quiet); do { const i = all[n++]; use(i); const e = document.createElement("i"); e.className = "i" + i; e.style.cssText = "display:block;width:16px;height:16px"; shelf.append(e); getComputedStyle(e).maskImage; getComputedStyle(e, "::after").maskImage; } while (n < all.length && d?.timeRemaining?.() > 8); }
  // (all of them change at once: at each change Firefox draws every icon and mask of the page again)
  for (const i of all) { await free(); for (const u of own(i)) await raster(i, u); } await free(); for (const i of all) swap(i);
};
const begin = () => setTimeout(() => { document.body.append(shelf); rest(order()); }, 200); document.readyState === "complete" ? begin() : addEventListener("load", begin);
class KIcon extends HTMLElement {
  static observedAttributes = ["name", "size"];
  connectedCallback() { if (!this.done) this.draw(); }
  attributeChangedCallback(_, a, b) { if (this.done && a !== b) this.draw(); }
  draw() {
    // (art: the size it was drawn for, where Qt takes the picture for as many pixels as the screen has)
    const name = this.getAttribute("name"), size = +(this.getAttribute("size") || 16), e = MAP[name], st = this.style, was = this.done; if (this.done !== undefined && this.done !== -1) this.classList.remove("i" + this.done);
    this.classList.add("k-icon"); st.width = st.height = size + "px"; this.setAttribute("aria-hidden", "true"); this.done = -1;
    if (!e) { if (name && name !== "none") console.warn("missing icon", name, size); return; }
    const i = e[this.getAttribute("art") ?? size] ?? e[Object.keys(e).map(Number).sort((a, b) => Math.abs(a - size) - Math.abs(b - size))[0]], id = this.done = i * 1e3 + size; use(id); this.classList.add("i" + id);
    if (was >= 0 && kindOf(of(was)) !== kindOf(i)) { st.transition = "none"; requestAnimationFrame(() => requestAnimationFrame(() => { st.transition = ""; })); }   // (the colour of one is no colour of the other)
    if (kindOf(i) === "tint") { const sc = this.closest("[data-scheme][style]"); if (sc && sc !== document.documentElement) { if (!scopes.has(sc)) { const v = getComputedStyle(sc), g = n => v.getPropertyValue(n).trim(); scopes.set(sc, { text: g("--tk-a-fg") || g("--window-foreground-normal"), hl: g("--selection-background-normal"), bg: g("--window-background-normal") }); } const u = tint(i, scopes.get(sc)), put = () => st.setProperty("background-image", shown(u, id), "important"); put(); raster(id, u).then(put); } }
  }
}
customElements.define("k-icon", KIcon);
export const icon = (name, size = 16) => `<k-icon name="${name}" size="${size}"></k-icon>`;
// a flat button; act() makes anything a button for the keyboard and for screen readers
export const tb = (name, label = "", cls = "", size = 22) => `<span class="p-toolbutton ${label ? "" : "icon-only"} ${cls}">${icon(name, size)}${label ? `<span>${label}</span>` : ""}</span>`;
export function act(el, label, f, role = "button") {
  if (!el) return el;
  el.setAttribute("role", role); el.tabIndex = el.tabIndex < 0 && !el.hasAttribute("tabindex") ? 0 : el.tabIndex; if (label) el.setAttribute("aria-label", label);
  if (f) el.addEventListener("click", e => { if (el.getAttribute("aria-disabled") !== "true") f(e); });
  return el;
}
export function enable(el, yes) { el.classList.toggle("disabled", !yes); el.setAttribute("aria-disabled", !yes); }
// Enter and Space press what has the focus
export function keys(root) { root.addEventListener("keydown", e => {
  if ((e.key === "Enter" || e.key === " ") && e.target.matches("[role=button],[role=switch],[role=tab],[role=option],[role=checkbox],[role=radio]") && !e.defaultPrevented) { e.preventDefault(); e.target.click(); }
}); }

// a slider: value 0..max, by pointer, wheel no, arrow keys yes
export function slider(el, { value = 0, min = 0, max = 100, step = 1, label = "", input, format = v => v }) {
  if (!el.querySelector(".handle")) el.append(h(`<span class="handle"></span>`));
  const show = () => { el.style.setProperty("--v", (value - min) / (max - min)); el.style.setProperty("--value", (value - min) / (max - min) * 100 + "%"); el.setAttribute("aria-valuenow", value); el.setAttribute("aria-valuetext", format(value)); };
  Object.assign(el, { tabIndex: 0 }); el.setAttribute("role", "slider"); el.setAttribute("aria-label", label); el.setAttribute("aria-valuemin", min);
  const put = v => { v = Math.min(max, Math.max(min, Math.round((v - min) / step) * step + min)); if (v === value) return; value = v; show(); input?.(value); };
  const at = e => { const r = el.getBoundingClientRect(), k = 9 * r.width / el.offsetWidth; put(min + (e.clientX - r.left - k) / (r.width - 2 * k) * (max - min)); };
  el.addEventListener("pointerdown", e => { if (e.button) return; el.setPointerCapture(e.pointerId); at(e); el.dragging = true; });
  el.addEventListener("pointermove", e => el.dragging && at(e));
  for (const n of ["pointerup", "pointercancel"]) el.addEventListener(n, () => el.dragging = false);
  el.addEventListener("keydown", e => { const d = { ArrowLeft: -1, ArrowDown: -1, ArrowRight: 1, ArrowUp: 1, PageDown: -5, PageUp: 5 }[e.key]; if (d) { e.preventDefault(); e.stopPropagation(); put(value + d * step); } });
  const set = (v, m = max) => { max = m; el.setAttribute("aria-valuemax", max); value = v; show(); }; set(value); return { set, get value() { return value; } };
}

// ---- the glaze: the light of the pointer, as Tokamak's states.css has it. What the pointer is on is lit, what it comes close to
// in the same window begins to glow. Every lit thing has its own light, over its background and under its text, so it is
// cut, covered, moved and scaled together with it. The colors and how far they reach come from Tokamak (scheme.js).
const EVEN = ".k-radio, .k-switch, .p-switch, .x-radio, .x-switch", PART = ".p-kickoff, .p-task, .p-tray .item, .p-clock, .p-showdesktop, .x-entry.press", OUTLINED = ".k-button, .x-button", ACCENT = ".x-row, .x-wide, .x-cell, .x-wall, .x-thumb, .di, .tk-sel, .p-listitem, .p-tab, .pp:not(.run) .li:not(.cell), .tabs > .tab";
const ACTION = ".x-tool, .p-toolbutton, .k-menuitem, .k-deco-button:not(.appicon), .pp .cell, .run .li, .d:not(.other), .key, .lit", LIVE = [EVEN, PART, OUTLINED, ACCENT, ACTION].join();
const SETT = ".x-button.set, .selected, .default, .checked:not(.x-tool, .p-toolbutton), .on:not(.x-tool, .p-toolbutton), .expanded, .p-task.active, .today", NONE = ".disabled, [aria-disabled=true], .p-tab.tk-sel-on, .p-tab.active, .tabs > .tab.on, .k-deco-button.close:hover, .k-menu:not(.x-menu) > .open", ALONE = ".p-listitem, .kickoff .cell, .di";   // (ALONE: only what the pointer is on)
const lights = el => el.matches(SETT) ? [el.matches(PART) ? null : "rim-set", "fill-set", "fill-set-pressed"] : el.matches(EVEN) ? ["rim-accent-even", "fill-accent-even", "fill-accent-pressed"] : el.matches(PART) ? [null, "fill", "fill-pressed"] : el.matches(OUTLINED) ? ["rim-outlined", "fill", "fill-pressed"] : el.matches(ACCENT) ? ["rim-accent", el.matches(".di.picked") ? "fill-accent-pressed" : "fill-accent", "fill-accent-pressed"] : ["rim", "fill", el.matches(".maximized .maximize") ? "fill-set-pressed" : "fill-pressed"];
const flat = t => t >= 1 ? 0 : (1 - t * t) ** 2, bez = (x1, y1, x2, y2) => t => { if (t <= 0 || t >= 1) return t < 0 ? 0 : Math.min(t, 1); let a = 0, b = 1, m = t; for (let i = 0; i < 20; i++) { m = (a + b) / 2; 3 * m * (1 - m) ** 2 * x1 + 3 * m * m * (1 - m) * x2 + m ** 3 < t ? a = m : b = m; } return 3 * m * (1 - m) ** 2 * y1 + 3 * m * m * (1 - m) * y2 + m ** 3; };
const EASE = bez(.33, 0, .33, 1), QUICK = bez(.215, .61, .355, 1), INK = { text: "var(--u-text)", glow: "var(--u-glow)", white: "#fff", black: "#000" };
{ let css = ""; const names = Object.keys(LIGHT.light);
  for (const [sc, all] of Object.entries(LIGHT)) css += `[data-scheme="${sc}"]{${names.map(n => { const [, col, near, far] = all[n]; return `--lt-${n}:${Array.from({ length: 13 }, (_, i) => `rgb(from ${INK[col]} r g b/${(far + (near - far) * flat(i / 12)).toFixed(4)}) ${(i / .12).toFixed(1)}%`).join()}`; }).join(";")}}`;
  for (const n of names) css += `.lt>.${n}{background:radial-gradient(${LIGHT.light[n][0]}px circle at var(--lx) var(--ly),var(--lt-${n}))}`;
  document.head.append(h(`<style>${css}</style>`)); }
// a line of 1px at the edge, also where that is one and a half on the screen
const rings = new Map(), ring = r => { let u = rings.get(r); if (!u) rings.set(r, u = `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg"><rect style="x:.5px;y:.5px;width:calc(100% - 1px);height:calc(100% - 1px);rx:${Math.max(0, r - .5)}px" fill="none" stroke="#000"/></svg>`)}")`); return u; };
export function glaze(root) {
  let items = null, geo = null, pt = null, raf = 0, hot = null, menu = null, still = false; const lit = new Map(), forget = () => { geo = null; }, OWNER = ".win, .p-panel, .p-popup, .k-menu, .lock", shown = new Map();
  const ours = n => n.classList?.contains("lt"); new MutationObserver(l => { if (l.some(m => ![...m.addedNodes, ...m.removedNodes].every(ours))) items = geo = null; }).observe(root, { childList: true, subtree: true });
  const f = v => parseFloat(v) || 0;
  // where the light of a thing is, if not all over it: on the plate of a cell of the panel, on the box or the track of a switch
  const shape = el => {
    const p = el.matches(PART) ? getComputedStyle(el, "::before") : null, cs = getComputedStyle(el);
    if (p) return [p.left, p.top, p.width, p.height, p.borderRadius];
    if (el.matches(".p-switch")) { const t = el.querySelector(".track"); return [t.offsetLeft + "px", t.offsetTop + "px", t.offsetWidth + "px", t.offsetHeight + "px", "99px"]; }
    if (el.matches(EVEN)) { const b = getComputedStyle(el, "::before"); return [f(cs.paddingLeft) + f(b.marginLeft) + "px", (el.clientHeight - f(b.height)) / 2 + "px", b.width, b.height, b.borderTopLeftRadius]; }
    if (el.matches(".pp .d")) { const b = getComputedStyle(el.firstElementChild); return [b.left, b.top, b.width, b.height, b.borderTopLeftRadius]; }
    if (el.matches(".tabbed .tab")) return ["0px", "calc(var(--u-tab-rise) * 2)", "100%", "calc(100% - var(--u-tab-rise) * 3)", "var(--u-radius-item)"];
    if (el.matches(".widget .tab")) return ["0px", "6px", "100%", "calc(100% - 9px)", "var(--u-radius)"]; if (el.matches(".pp .tab")) return ["0px", "4px", "100%", "calc(100% - 8px)", "var(--u-radius)"];
    return ["0px", "0px", "100%", "100%", f(cs.borderTopLeftRadius) >= 1 ? "inherit" : "var(--u-radius-item)"];
  };
  const dress = (el, g) => {
    const cs = getComputedStyle(el); if (cs.position === "static") el.style.position = "relative"; if (cs.isolation !== "isolate") el.style.isolation = "isolate";
    if (g.box?.parentNode !== el) { g.box = [...el.children].find(ours) ?? h(`<i class="lt" aria-hidden="true"><b></b><b></b><b></b></i>`); el.append(g.box); g.kind = null; }
    const [l, t, w, hh, r] = shape(el); g.box.style.cssText = `left:${l};top:${t};width:${w};height:${hh};border-radius:${r}`; g.at = null; const u = ring(f(getComputedStyle(g.box).borderTopLeftRadius)); g.box.firstChild.style.mask = u;
  };
  // where everything is that can be lit, measured in one go and kept until something moves: its box, cut to what shows of it
  const clips = new WeakMap(), measure = () => {
    items ??= [...root.querySelectorAll(LIVE)].filter(el => { const off = el.closest("[inert]"); return !off || off.contains(root); }).map(el => { const cut = []; let o = el.parentElement; for (; o && o !== root && !o.matches(OWNER); o = o.parentElement) { if (!clips.has(o)) clips.set(o, getComputedStyle(o).overflowY !== "visible"); if (clips.get(o)) cut.push(o); } return { el, cut, owner: o }; });
    const boxes = new Map(), box = o => { let r = boxes.get(o); if (!r) boxes.set(o, r = o.getBoundingClientRect()); return r; }, own = pt?.owner; geo = { own, t: performance.now(), s: box(root).width / root.offsetWidth || 1, list: [] };
    for (const it of items) { if (it.owner !== own) continue; const r = it.el.getBoundingClientRect(); if (!r.width) continue; const q = { l: r.left, t: r.top, r: r.right, b: r.bottom }; for (const o of it.cut) { const k = box(o); q.l = Math.max(q.l, k.left); q.t = Math.max(q.t, k.top); q.r = Math.min(q.r, k.right); q.b = Math.min(q.b, k.bottom); } if (q.r - q.l > 1 && q.b - q.t > 1) geo.list.push({ el: it.el, owner: it.owner, r }); }
  };
  const go = (g, n, to, ms, ease, now) => { const a = g[n] ??= { v: 0, to: 0 }; if (a.to !== to) Object.assign(a, { from: a.v, to, t: now, ms, ease }); if (a.v !== a.to) { const k = a.ms ? (now - a.t) / a.ms : 1; a.v = k >= 1 ? a.to : a.from + (a.to - a.from) * a.ease(k); } return a.v !== a.to; };
  const frame = now => {
    raf = 0; let over = null, busy = false; const speed = 1 / (state.speed || 1), near = new Map();
    if (pt) {
      if (!pt.held) { const top = document.elementFromPoint(pt.x, pt.y), inside = root.contains(top); pt.owner = inside ? top.closest(OWNER) ?? root : null; pt.over = inside ? top.closest(LIVE) : null;
        const m = root.querySelector(".k-menu:not([inert])"); if (m !== menu) { menu = m; still = !!m; } if (still) pt.over = pt.owner = null; else if (m && !pt.owner?.matches(".k-menu")) { const r = m.getBoundingClientRect(); pt.over = null; pt.owner = pt.x >= r.left - 2 && pt.x <= r.right && pt.y >= r.top - 2 && pt.y <= r.bottom ? m : null; } }   // (a menu has the pointer for itself, once that moves)
      over = pt.over?.matches(NONE) ? null : pt.over;
      if (!geo || geo.own !== pt.owner || now - geo.t > 600) measure();
      for (const { el, r } of geo.list) { const d = Math.hypot(Math.max(r.left - pt.x, 0, pt.x - r.right), Math.max(r.top - pt.y, 0, pt.y - r.bottom)) / geo.s; if (el === over || (d < NEAR[0][0] && !el.matches(NONE) && !el.matches(ALONE))) near.set(el, { r, d }); }
      if (over && !near.has(over)) near.set(over, { r: over.getBoundingClientRect(), d: 0 });
    }
    const kept = root.querySelector(".p-task.lit"); if (kept && pt && !near.has(kept)) near.set(kept, { r: kept.getBoundingClientRect(), d: 0 });
    for (const el of near.keys()) if (!lit.has(el)) lit.set(el, {});
    for (const o of new Set([...shown.keys(), pt?.owner])) if (o) { const g = shown.get(o) ?? {}; shown.set(o, g); if (go(g, "v", o === pt?.owner ? 1 : 0, 160 * speed, QUICK, now)) busy = true; else if (!g.v.v) shown.delete(o); }
    for (const [el, g] of lit) {
      const n = near.get(el), on = el === over, down = el === over && !!pt.down && !el.matches(".x-cell, .x-wide"); if (!el.isConnected) { lit.delete(el); continue; }
      if (g.owner?.inert) { if (g.owner.style.visibility === "hidden") { lit.delete(el); g.box.remove(); } continue; }   // (what is closing stays as it was, like the picture of it that KWin has)
      if (n) { const s = geo.s, w = n.r.width, hh = n.r.height; if (g.box?.parentNode !== el || g.w !== w || g.h !== hh) { g.w = w; g.h = hh; dress(el, g); } g.owner = pt.owner; g.x = (pt.x - n.r.left) / s * (el.offsetWidth * s / w || 1) - f(g.box.style.left); g.y = (pt.y - n.r.top) / s * (el.offsetHeight * s / hh || 1) - f(g.box.style.top); g.d = n.d; } else if (g.owner === pt?.owner || el.matches(NONE)) g.d = 1e3;
      const kind = lights(el).join(); if (kind !== g.kind) { g.kind = kind; lights(el).forEach((c, i) => { g.box.children[i].className = c ?? ""; }); }
      if (go(g, "hover", on ? 1 : el === kept ? .5 : 0, (down ? LIGHT_TIME[2] : on ? LIGHT_TIME[0] : LIGHT_TIME[1]) * speed, down ? QUICK : EASE, now)) busy = true;
      if (go(g, "press", down ? 1 : 0, (down ? LIGHT_TIME[2] : LIGHT_TIME[0]) * speed, down ? QUICK : EASE, now)) busy = true;
      const there = shown.get(g.owner)?.v.v ?? 0, v = NEAR.map(([far, k]) => { const p = el.matches(ALONE) ? 0 : k / 100 * there * flat(g.d / far); return g.hover.v + (1 - g.hover.v) * p; }), [rim, fill, press] = g.box.children, at = `${g.x.toFixed(2)}px ${g.y.toFixed(2)}px`;
      if (at !== g.at) { g.at = at; g.box.style.setProperty("--lx", g.x.toFixed(2) + "px"); g.box.style.setProperty("--ly", g.y.toFixed(2) + "px"); }
      rim.style.opacity = v[0].toFixed(3); fill.style.opacity = (v[1] * (1 - g.press.v)).toFixed(3); press.style.opacity = (v[1] * g.press.v).toFixed(3);
      if (!n && !g.hover.v && !g.hover.to && (!there || g.d >= NEAR[0][0])) { lit.delete(el); g.box.remove(); }
    }
    if (over !== hot) { hot?.classList.remove("tk-hot"); hot = over; if (hot && !hot.matches(PART)) hot.classList.add("tk-hot"); }
    if (busy) ask();
  };
  const ask = () => { if (!raf) raf = requestAnimationFrame(frame); }, clear = () => { if (!pt) return; pt = null; ask(); }, at = (e, down, held) => { if (e.pointerType === "touch") return; pt = { ...pt, x: e.clientX, y: e.clientY, down, held }; ask(); };
  settled.add(() => { geo = null; pt && ask(); });
  root.addEventListener("pointermove", e => { still = false; at(e, e.buttons & 1, e.buttons & 1 && pt?.held); }, { passive: true }); root.addEventListener("pointerdown", e => { geo = null; at(e, 1, false); requestAnimationFrame(() => { if (pt) pt.held = 1; }); }, { passive: true });
  root.addEventListener("pointerup", () => { geo = null; if (pt) { pt.down = pt.held = 0; ask(); } }); root.addEventListener("pointerleave", clear); root.addEventListener("click", forget); root.addEventListener("keydown", forget);
  addEventListener("scroll", () => { geo = null; clear(); }, { passive: true });
  root.addEventListener("scroll", () => { geo = null; if (pt) ask(); }, { passive: true, capture: true });
  return { ask, clear, follow: () => { geo = null; pt && ask(); } };
}

// ---- the veil: what lies around a thing is out of focus, less and less further out, as KWin's focusveil does it: next to it
// a gaussian of 2px, whose variance falls with (1 - d / reach)^2. Blurs on top of each other add up their variances, so there
// are N thin ones, each inside the line where the sum needs it. All end at the desktop's edge: Chromium mirrors and shifts
// what a blur reaching past it shows. put() says around what (in the desktop's coordinates); `hole` (the same) stays sharp.
const N = 3, SIGMA = 2 / Math.sqrt(N), SAT = .88 ** (1 / N);
const edges = {}, ramp = (reach, k) => edges[reach + "," + k] ??= (() => { const far = reach * (1 - Math.sqrt(k / N)), near = reach * (1 - Math.sqrt((k + 1) / N)), st = Array.from({ length: 9 }, (_, i) => { const d = far + (near - far) * i / 8; return [far - d, N * (1 - d / reach) ** 2 - k]; });
  const f = dir => `linear-gradient(${dir},${st.map(([x, v]) => `rgb(0 0 0/${v.toFixed(3)}) ${x.toFixed(1)}px`).join()},${[...st].reverse().map(([x, v]) => `rgb(0 0 0/${v.toFixed(3)}) calc(100% - ${x.toFixed(1)}px)`).join()})`; return { far, mask: `${f("to right")},${f("to bottom")}` }; })();
export const dp = v => Math.round(v * devicePixelRatio + 1e-3) / devicePixelRatio;   // whole pixels of the screen (what was measured can be a hair under a half)
// a surface has all its edges on them: past one that has not, its frost would show. b: x, y, w, h, or some of them
export const snap = (el, b) => { for (const [k, s] of [["x", "left"], ["y", "top"], ["w", "width"], ["h", "height"]]) if (b[k] !== undefined) el.style[s] = dp(b[k]) + "px"; };
// what of the desktop is in the browser's window: Chromium mirrors and shifts what a blur reaching past that shows, too
const live = new Set(), views = new WeakMap(), seen = (box, W, H) => { const d = box.closest(".tk-desk"); if (!d) return { x: 0, y: 0, w: W, h: H }; let v = views.get(d); if (!v || v.W !== W || v.H !== H) { const r = d.getBoundingClientRect(), s = r.width / d.offsetWidth || 1, x = Math.max(0, dp(-r.left / s)), y = Math.max(0, dp(-r.top / s)); views.set(d, v = { W, H, x, y, w: Math.min(W, dp((innerWidth - r.left) / s)) - x, h: Math.min(H, dp((innerHeight - r.top) / s)) - y }); } return v; };
let later = 0; for (const n of ["scroll", "resize"]) addEventListener(n, () => { later ||= requestAnimationFrame(() => { later = 0; for (const d of document.querySelectorAll(".tk-desk")) views.delete(d); for (const v of live) v.isConnected ? v.put(...v.args) : live.delete(v); }); }, { passive: true });
// all but what stays sharp, and a little around that, or the blur next to it would have its color
const plate = ({ x, y, w, h, r = 0 }, g = 0) => { x -= g; y -= g; w += 2 * g; h += 2 * g; r = Math.min(r + g, w / 2, h / 2); return `M${x + r} ${y}h${w - 2 * r}a${r} ${r} 0 0 1 ${r} ${r}v${h - 2 * r}a${r} ${r} 0 0 1 ${-r} ${r}h${2 * r - w}a${r} ${r} 0 0 1 ${-r} ${-r}v${2 * r - h}a${r} ${r} 0 0 1 ${r} ${-r}Z`; };
const cutout = (sharp, W, H) => `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" fill-rule="evenodd"><path d="M-20 -20H${W + 20}V${H + 20}H-20Z${sharp.map(b => plate(b, 5)).join("")}"/>${[[5, 4, .7], [4, 3, .3]].map(([o, i, a]) => `<path fill-opacity="${a}" d="${sharp.map(b => plate(b, o) + plate(b, i)).join("")}"/>`).join("")}</svg>`)}")`;
// the same for Firefox, which takes long over a picture as large as the desktop: one of each such place, to be taken away from the rest
const spot = ({ x, y, w, h, r = 0 }) => { const one = (g, a) => `<rect x="${5 - g}" y="${5 - g}" width="${w + 2 * g}" height="${h + 2 * g}" rx="${r + g}" fill-opacity="${a}"/>`; return { x: x - 5, y: y - 5, w: w + 10, h: h + 10, url: `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w + 10}" height="${h + 10}">${one(5, .3)}${one(4, .57)}${one(3, 1)}</svg>`)}")` }; };
export function veil({ reach = 200, hole } = {}) {
  const box = h(`<div class="veil" aria-hidden="true">${"<i></i>".repeat(N)}</div>`), was = []; box.style.setProperty("--blur", `blur(${SIGMA.toFixed(3)}px) saturate(${SAT.toFixed(3)})`);
  // Firefox: `fine` of the blurs have their mask. They get it one by one, when nothing has changed for a while
  box.fine = 0; box.rest = (wait = 300) => { if (box.fine === N) return; clearTimeout(box.wait); box.wait = setTimeout(() => { if (!box.isConnected || box.classList.contains("off") || !box.args) return; box.fine++; box.put(...box.args); box.rest(50); }, wait); };
  box.moves = g => { const a = box.args?.[0]; if (box.fine && a && (a.x !== g.x || a.y !== g.y)) { box.fine = 0; box.rest(500); } };
  box.off = () => { if (box.fine) { box.fine = 0; box.put(...box.args); } };
  box.put = (b, W, H, clip, holes) => { live.add(box); box.args = [b, W, H, clip, holes]; const v = seen(box, W, H), c = clip ?? v, L = Math.max(v.x, c.x), T = Math.max(v.y, c.y), R = Math.min(v.x + v.w, c.x + c.w), B = Math.min(v.y + v.h, c.y + c.h), sharp = [...hole ? [{ r: 8, ...hole }] : [], ...holes ?? []]; [...box.children].forEach((e, k) => {
    const { far, mask } = ramp(reach, k), s = e.style;
    // In Firefox a blur may reach past the desktop's edge. Its mask is slow to make: it stays the same while only its place changes,
    // and until the veil has its size and strength each blur just ends, too faint to show in what moves
    if (STILL) {
      const x = dp(b.x - far), y = dp(b.y - far), w = dp(b.w + 2 * far), hh = dp(b.h + 2 * far), size = [w, hh, ...sharp.length ? [x, y, JSON.stringify(sharp)] : []].join(); s.transform = `translate(${x}px,${y}px)`;
      if (!k && box.size !== size) { box.size = size; box.fine = 0; box.rest(); } const key = size + (k < box.fine); if (was[k] === key) return; was[k] = key; s.width = w + "px"; s.height = hh + "px";
      if (k >= box.fine) { const e = reach * (1 - Math.sqrt((k + .5) / N)), o = far - e; s.maskImage = "none"; s.clipPath = sharp.length ? `path(evenodd,"${[{ x: o, y: o, w: b.w + 2 * e, h: b.h + 2 * e, r: e }, ...sharp.map(n => ({ x: n.x - x - 4, y: n.y - y - 4, w: n.w + 8, h: n.h + 8, r: (n.r ?? 0) + 4 }))].map(n => plate(n)).join("")}")` : `inset(${o}px round ${e}px)`; return; }
      const no = sharp.map(spot); s.clipPath = ""; s.maskImage = [mask, ...no.map(o => o.url)].join(); s.maskSize = ["100% 100%,100% 100%", ...no.map(o => `${o.w}px ${o.h}px`)].join(); s.maskPosition = ["0 0,0 0", ...no.map(o => `${o.x - x}px ${o.y - y}px`)].join(); s.maskComposite = no.length ? ["intersect,subtract", ...no.map(() => "add")].join() : "intersect"; return;
    }
    const x = dp(b.x - far), y = dp(b.y - far), w = dp(b.w + 2 * far), hh = dp(b.h + 2 * far), l = Math.max(L, x), t = Math.max(T, y), r = Math.min(R, x + w), o = Math.min(B, y + hh), key = [x, y, w, hh, l, t, r, o, JSON.stringify(holes)].join(); if (was[k] === key) return; was[k] = key;
    s.left = l + "px"; s.top = t + "px"; s.width = Math.max(0, r - l) + "px"; s.height = Math.max(0, o - t) + "px"; const m = [mask], at = `${x - l}px ${y - t}px`, size = `${w}px ${hh}px`;
    if (sharp.length) m.push(cutout(sharp, W, H));
    const more = sharp.length > 0; s.maskImage = s.webkitMaskImage = m.join(); s.maskSize = s.webkitMaskSize = [size, size, ...more ? [`${W}px ${H}px`] : []].join(); s.maskPosition = s.webkitMaskPosition = [at, at, ...more ? [`${-l}px ${-t}px`] : []].join(); }); return box; };
  return box;
}
// while the thing opens or closes its veil has the strength that goes with it (Morph's around)
// (in Firefox by blurring less: with the opacity it would make the mask again each time)
export const led = (v, b, k = 1) => { v.classList.toggle("off", !!b && k <= 0); if (STILL) { if (b && k <= 0) v.off?.(); else v.rest?.(); k = b ? Math.min(1, Math.max(0, k)) : 1; v.style.setProperty("--blur", `blur(${(SIGMA * Math.sqrt(k)).toFixed(2)}px) saturate(${(1 - (1 - SAT) * k).toFixed(3)})`); } else v.style.setProperty("--v", b ? k.toFixed(3) : 1); };
export const boxIn = (el, root) => { const r = el.getBoundingClientRect(), o = root.getBoundingClientRect(), s = o.width / root.offsetWidth || 1, k = parseFloat(getComputedStyle(el).scale) || 1, w = r.width / s / k, h = r.height / s / k; return { x: (r.left - o.left) / s - w * (1 - k) / 2, y: (r.top - o.top) / s - h * (1 - k) / 2, w, h }; };   // (as it is when it is not pressed)
