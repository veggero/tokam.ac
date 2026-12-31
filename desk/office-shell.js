// What Writer, Calc and Impress share: the window with its command tabs, tool bar, side panels and footer, the commands and
// the field that finds them, undo, and the controls. A command is { label, icon, key, do, on, off, menu, text }: menu gives
// what drops from it, with do beside a button of its own. A row of the tool bar is a list of names of commands, "-" and controls.
import { h, icon, act, enable, esc, slider, boxIn, veil, led } from "./kit.js";
import { tool, button, tabs, whole, base, ask } from "./app.js";
import { pswitch } from "./popups.js";
import { Morph, turn, pass } from "./motion.js";
import { calm } from "./state.js";
import { still } from "./frost.js";
export const near = (v, a, b) => Math.min(b, Math.max(a, v)), num = (v, d = 2) => String(+(+v).toFixed(d));
export const FONTS = { "IBM Plex Serif": `"Plex Serif", "IBM Plex Serif", serif`, "IBM Plex Sans": `"Plex Sans", "IBM Plex Sans", sans-serif`, "Noto Sans": `"Noto Sans", sans-serif`, "Hack": `Hack, "Noto Sans Mono", monospace` };
export const PALETTE = ["#000000", "#3f4752", "#7f8c8d", "#bdc3c7", "#ffffff", "#0a4536", "#00825e", "#6db89f", "#d5e9e0", "#1d99f3", "#1f5fa8", "#8e44ad", "#c0282d", "#e8743b", "#d99a00", "#fff0b8", "#ffd9d9", "#ccffcc", "#ffffcc", "#dbe9fa"];

// ---- controls. Each has sync(), which reads its value again
const press = el => { el.addEventListener("mousedown", e => { if (!e.target.closest("input, textarea")) e.preventDefault(); }); return el; };   // (what is edited keeps the keyboard)
export const combo = (app, { label, get, items, cls = "", face, off }) => { const c = act(h(`<span class="x-field of-combo ${cls}"><span></span>${icon("arrow-down", 12)}</span>`), "", () => app.drop(c, items()), "combobox"); c.setAttribute("aria-label", label); c.dataset.says = label; if (cls.includes("wide") || !cls.includes("bar")) delete c.dataset.says;
  c.addEventListener("keydown", e => { if (e.key !== "ArrowDown" && e.key !== "Enter" && e.key !== " ") return; e.preventDefault(); e.stopPropagation(); c.click(); }); c.sync = () => { const v = get(); c.firstChild.textContent = v; if (face) c.firstChild.style.fontFamily = face(v); if (off) enable(c, !off()); }; return press(c); };
export const spin = ({ label, get, put, step = 1, min = -Infinity, max = Infinity, unit = "", digits = 2, cls = "", off }) => {
  const el = h(`<label class="x-field of-spin ${cls}"><input type="text" inputmode="decimal" aria-label="${label}" autocomplete="off" spellcheck="false"><small>${unit}</small><span class="of-steps"><i>${icon("arrow-up", 12)}</i><i>${icon("arrow-down", 12)}</i></span></label>`), i = el.querySelector("input"), wide = () => { el.classList.toggle("long", i.value.length > 3 && !!unit && el.offsetWidth < 100); i.style.width = Math.max(1, i.value.replace(/[.,]/g, "").length) * 7.65 + (/[.,]/.test(i.value) ? 4 : 0) + 1 + "px"; }; let v;
  const show = () => { i.value = v == null || Number.isNaN(v) ? "" : num(v, digits); wide(); }, set = n => { v = near(+n.toFixed(6), min, max); show(); put(v); }, by = d => set(((v ?? 0) || 0) + d * step), take = () => { const n = parseFloat(i.value.replace(",", ".")); Number.isFinite(n) && num(n, digits) !== num(v ?? NaN, digits) ? set(n) : show(); };
  i.addEventListener("input", wide); i.addEventListener("focus", () => { el.typing = true; i.select(); }); i.addEventListener("blur", () => { el.typing = false; take(); });
  i.addEventListener("keydown", e => { const f = { ArrowUp: () => { take(); by(1); i.select(); }, ArrowDown: () => { take(); by(-1); i.select(); }, Enter: () => { take(); i.select(); }, Escape: () => { show(); el.focusBack?.(); } }[e.key]; if (f) { e.preventDefault(); f(); } if (e.key !== "Tab") e.stopPropagation(); });
  [...el.querySelectorAll("i")].forEach((b, k) => { let t; const d = k ? -1 : 1, end = () => { clearTimeout(t); clearInterval(t); }; b.addEventListener("pointerdown", e => { if (e.button) return; e.preventDefault(); by(d); t = setTimeout(() => t = setInterval(by, 60, d), 400); for (const n of ["pointerup", "pointercancel"]) addEventListener(n, end, { once: true }); }); b.addEventListener("click", e => e.preventDefault()); });
  el.sync = () => { if (el.typing && document.activeElement === i) return; v = get(); if (v === undefined) v = null; show(); if (off) { const o = off(); el.classList.toggle("disabled", o); i.disabled = o; } }; return press(el);
};
export const seg = (all, cls = "") => { const el = h(`<div class="of-seg ${cls}" role="group"></div>`); const bs = all.map(a => { const b = tool(a.icon, a.label, a.do); el.append(b); return b; }); el.sync = () => bs.forEach((b, i) => { const on = !!all[i].on(); b.classList.toggle("checked", on); b.setAttribute("aria-pressed", on); }); return press(el); };
export const flip = ({ label, get, put }) => { const s = pswitch(false, label, put), el = h(`<div class="of-row of-flip"><span>${label}</span></div>`); el.append(s); el.addEventListener("click", e => { if (!s.contains(e.target)) s.click(); }); el.sync = () => { const v = !!get(); if (v !== s.classList.contains("on")) s.set(v); }; return press(el); };
export const line = (label, ...x) => { const el = h(`<div class="of-row"><span>${label}</span><div></div></div>`); el.lastChild.append(...x); el.sync = () => x.forEach(c => c.sync?.()); return el; };
export const section = (title, ...x) => { const t = Array.isArray(x[0]) ? x.shift() : [], el = h(`<div class="of-sec" role="group" aria-label="${title}"><header><span>${title}</span></header></div>`); el.firstChild.append(...t.map(([i, l, f]) => { const b = press(tool(i, l, () => f(b))); b.classList.add("sm"); return b; })); el.append(...x.filter(Boolean)); el.sync = () => { for (const c of el.children) c.sync?.(); }; return el; };
// the colors that drop from a button
export const colors = (value, put, none) => { const g = h(`<div class="of-colors" role="group"></div>`); return [{ el: g }, { sep: 1 }, none && { label: none, icon: "edit-none", do: () => put(null) }, { label: "Other…", icon: "color-gradient", do: () => { const i = h(`<input type="color" class="of-pick">`); i.value = value ?? "#000000"; document.body.append(i); i.addEventListener("change", () => { put(i.value); i.remove(); }); i.addEventListener("cancel", () => i.remove()); i.click(); } }].map((it, k) => { if (k) return it;
  const all = PALETTE.map(c => { const b = act(h(`<span style="--c:${c}" class="${c === value ? "now" : ""}"></span>`), c, () => { g.done(); put(c); }); b.tabIndex = -1; return b; }); g.append(...all); all[0].tabIndex = 0;
  g.addEventListener("keydown", e => { const i = all.indexOf(document.activeElement), d = { ArrowRight: 1, ArrowLeft: -1, ArrowDown: 5, ArrowUp: -5 }[e.key]; if (d && all[i + d]) { all[i + d].focus(); e.preventDefault(); e.stopPropagation(); } if (e.key === "Enter" || e.key === " ") { e.stopPropagation(); e.preventDefault(); document.activeElement.click(); } }); return it; }); };
export const save = (name, type, text) => { const a = document.createElement("a"); a.href = URL.createObjectURL(new Blob([text], { type })); a.download = name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 5000); };

// ---- a window of the suite. An app gives name, kind (its icon), docs, tabs { name: row }, cmds, left and right (panels), extra (what
// is at the end of its header), foot, fill(main), and for its document snap(), restore(s), blank(); sync() is called after each change
export class Shell {
  constructor(win, desk, suite) {
    Object.assign(this, { win, desk, suite, box: win.box, back: [], ahead: [] }); base(win, desk);
    this.cmds = { undo: { label: "Undo", icon: "edit-undo", key: "Ctrl+Z", off: () => !this.back.length, do: () => this.step(-1) }, redo: { label: "Redo", icon: "edit-redo", key: "Ctrl+Shift+Z", off: () => !this.ahead.length, do: () => this.step(1) }, rename: { label: "Rename…", icon: "edit-rename", do: () => this.rename() }, zoomin: { label: "Zoom In", icon: "zoom-in", key: "Ctrl++", do: () => this.zoomBy(1) }, zoomout: { label: "Zoom Out", icon: "zoom-out", key: "Ctrl+-", do: () => this.zoomBy(-1) }, zoom1: { label: "Actual Size", icon: "zoom-original", key: "Ctrl+0", do: () => this.zoomTo(1) } };
  }
  build() {
    const { win, desk, cmds } = this, b = win.body, names = Object.keys(this.tabs);
    const head = this.head = press(h(`<div class="of-head"></div>`)), file = tool("application-menu", "File", () => this.drop(file, this.files()), true), find = this.find = this.finder(), look = tool("search", "Find a command", () => { head.classList.add("seek"); find.input.focus(); }); look.classList.add("of-look"); file.classList.add("of-file");
    this.strip = tabs(names.map(n => [n]), (k, d) => this.passBar(d, () => this.row(names[k])), "of-tabs"); this.strip.setAttribute("aria-label", "Commands"); this.strip.addEventListener("keydown", e => { const all = [...this.strip.children], i = all.indexOf(e.target) + ({ ArrowRight: 1, ArrowLeft: -1 }[e.key] ?? 0); if (e.key.startsWith("Arrow") && all[i]) { e.preventDefault(); e.stopPropagation(); all[i].focus(); all[i].click(); } });
    this.heads = ["undo", "redo"].map(n => this.make(n)); head.append(file, this.strip, h(`<span class="grow"></span>`), find, look, ...this.heads, ...this.extra ?? []);
    this.bar = press(h(`<div class="of-bar" role="toolbar" aria-label="Tools"></div>`)); this.main = h(`<div class="of-main"></div>`); this.foot = press(h(`<div class="of-foot"></div>`));
    b.append(head, this.bar, ...this.under ?? [], this.main, this.foot); this.fill(this.main); this.row(names[0]);
    this.main.addEventListener("pointerdown", e => { if (this.small && !e.target.closest(".of-side")) this.shutSides(); }, true);
    this.box.addEventListener("keydown", e => this.keys(e)); win.focus = () => this.focus(); const gone = win.gone; win.gone = () => { gone?.(); this.shape.disconnect(); this.gone?.(); };
    whole(head); whole(this.foot); this.shape = new ResizeObserver(() => this.fits()); this.shape.observe(b); document.fonts.ready.then(() => { whole(head); this.over(); }); this.fits();
  }
  // ---- its width: panels lie over the document where there is no room beside it
  fits() {
    const w = this.win.body.offsetWidth; if (!w || w === this.w) return; const was = this.w; this.w = w; const small = w < 880, phone = w < 600, b = this.win.body; b.classList.toggle("of-small", small); b.classList.toggle("of-phone", phone); b.classList.toggle("of-tight", w < 1180);
    if (small !== this.small || was === undefined) { this.small = small; if (small) this.shutSides(true); else for (const s of ["left", "right"]) this.side(s, s === "left" ? w >= 980 : true, true); } this.over(); this.resized?.();
  }
  shutSides(now) { for (const s of ["left", "right"]) this.side(s, false, now); }
  side(s, open = !this.shown(s), now) { const el = this[s]; if (!el) return; if (open && this.small && !now) this.side(s === "left" ? "right" : "left", false, true); el.classList.toggle("shut", !open); el.inert = !open; this.sync(); this.resized?.(); }
  shown(s) { return !!this[s] && !this[s].classList.contains("shut"); }
  toggle(s, label, ic) { this.cmds["side" + s] = { label, icon: ic, words: "panel sidebar", text: true, on: () => this.shown(s), do: () => this.side(s) }; return this.make("side" + s); }

  // ---- tool bar
  make(n, text) {
    const c = this.cmds[n], label = c.label.replace("…", ""), run = () => this.run(n, b), drops = c.menu && !c.do, b = tool(c.icon, c.short && (text || c.text) ? c.short : label, drops ? () => this.drop(b, c.menu()) : run, text || c.text); b.cmd = n; if (c.key) b.dataset.says = `${label} (${c.key})`; if (c.short) b.setAttribute("aria-label", label);
    if (c.ink) { b.classList.add("ink"); b.append(h(`<i></i>`)); } if (drops) { b.append(h(icon("arrow-down", 12))); b.classList.add("drops"); }
    b.sync = () => { const on = c.on?.(); if (c.on) { b.classList.toggle("checked", !!on); b.setAttribute("aria-pressed", !!on); } enable(b, !c.off?.()); if (c.ink) b.querySelector("i").style.background = c.ink() ?? "transparent"; if (b.more) enable(b.more, !c.off?.()); };
    if (c.menu && c.do) { const m = tool("arrow-down", c.more ?? `${label}: more`, () => this.drop(m, c.menu())); m.querySelector("k-icon").setAttribute("size", 12); m.classList.add("of-more"); b.more = m; const s = h(`<span class="of-split"></span>`); s.append(b, m); s.cmd = n; s.sync = b.sync; return s; }
    return b;
  }
  // other tools in the bar, and other contents in the middle: they pass like the pages of every tab
  passBar(d, f) { const { bar } = this, old = calm() || !bar.offsetWidth ? null : bar.cloneNode(true); if (old) { old.inert = true; old.setAttribute("aria-hidden", "true"); old.classList.add("went"); Object.assign(old.style, { top: bar.offsetTop + "px", height: bar.offsetHeight + "px" }); bar.after(old); } f(); if (old) pass([...old.children], [...bar.children], d, () => old.remove()); }
  leaf(host, d, f) { turn(host, d, f, true); }
  row(name) {
    this.tab = name; const row = this.tabs[name].map(x => x === "-" ? h(`<i class="x-sep"></i>`) : typeof x === "string" ? this.make(x) : x); this.items = row; this.bar.replaceChildren(...row, this.rest ??= (b => (b.classList.add("of-rest"), b))(tool("overflow-menu", "More", () => this.drop(this.rest, this.hidden.map(x => x.alt?.() ?? (x.cmd ? this.item(x.cmd) : null)).filter(Boolean)))));
    whole(this.bar); this.over(); this.sync();
  }
  // what does not fit is in the menu at the end
  over() {
    const all = this.items; if (!all || !this.bar.clientWidth) return; for (const x of all) x.hidden = false; this.rest.hidden = true; const W = this.bar.clientWidth - 8, end = x => x.offsetLeft + x.offsetWidth; this.hidden = [];
    if (!all.length || end(all.at(-1)) <= W) return; this.rest.hidden = false; const ends = all.map(end); let k = all.length; while (k > 1 && ends[k - 1] > W - 36) k--; while (k > 1 && all[k - 1].matches(".x-sep")) k--; this.hidden = all.slice(k); for (const x of this.hidden) x.hidden = true;
  }
  item(n) { const c = this.cmds[n]; return { label: c.label, icon: c.icon, shortcut: c.key, off: c.off?.(), on: c.on ? !!c.on() : undefined, sub: c.menu && !c.do ? c.menu() : undefined, do: () => this.run(n) }; }
  run(n, b) { const c = this.cmds[n]; if (c.off?.()) return; if (!c.do) return this.drop(b ?? this.find, c.menu()); c.do(b); this.sync(); }
  drop(b, items) { const { desk } = this; if (!b.offsetWidth) b = this.bar; const r = boxIn(b, desk.root), right = r.x > desk.W * .7; items = items.filter(Boolean); for (const i of items) if (i.el) i.el.done = () => desk.closeMenus(); desk.menu(items, { x: right ? -(r.x + r.w) : r.x, y: r.y + r.h + 2 }, { from: r, hole: r, on: b, cls: "x-menu" }); }
  menu(e, items) { this.desk.menu(items.filter(Boolean).map(i => typeof i === "string" ? i === "-" ? { sep: 1 } : this.item(i) : i), e, { cls: "x-menu" }); }

  // ---- "Find a command"
  finder() {
    const f = h(`<label class="x-field x-seek of-find">${icon("search")}<input type="text" placeholder="Find a command" aria-label="Find a command" role="combobox" aria-expanded="false" autocomplete="off" spellcheck="false"></label>`), i = f.input = f.querySelector("input"); let pop, hits = [], at = 0;
    const shut = () => { if (!pop) return; const p = pop; pop = null; i.setAttribute("aria-expanded", false); p.el.inert = true; p.m.go(false, p.from, { done: () => { p.el.remove(); p.veil.remove(); } }); }, end = () => { shut(); i.value = ""; this.head.classList.remove("seek"); }, go = k => { const n = hits[k]; end(); this.focus(); if (n) this.run(n); };
    const mark = k => { at = k; [...pop.el.children].forEach((r, j) => { r.classList.toggle("open", j === at); if (j === at) r.scrollIntoView({ block: "nearest" }); }); };
    const list = () => { const q = i.value.trim().toLowerCase(), rank = c => { const l = c.label.toLowerCase(), s = `${l} ${c.words ?? ""}`; return l.startsWith(q) ? 0 : s.split(/\s+/).some(w => w.startsWith(q)) ? 1 : q.split(/\s+/).every(w => s.includes(w)) ? 2 : 9; }; hits = q ? Object.keys(this.cmds).map(n => [n, rank(this.cmds[n])]).filter(([n, r]) => r < 9 && !this.cmds[n].off?.()).sort((a, b) => a[1] - b[1]).slice(0, 9).map(a => a[0]) : [];
      if (!q) return shut(); const fresh = !pop, { desk } = this, r = boxIn(f, desk.root); if (fresh) { const el = h(`<div class="k-menu ctx x-menu of-hits" role="listbox"></div>`); el.addEventListener("mousedown", e => e.preventDefault()); desk.over.append(el); pop = { el, from: r }; i.setAttribute("aria-expanded", true); }
      pop.el.replaceChildren(...hits.length ? hits.map((n, k) => { const c = this.cmds[n], x = h(`<div class="k-menuitem" role="option">${icon(c.icon ?? "none", 16)}<span class="ellipsis">${esc(c.label)}</span>${c.key ? `<span class="shortcut">${c.key}</span>` : ""}</div>`); x.addEventListener("click", () => go(k)); x.addEventListener("pointermove", () => at !== k && mark(k)); return x; }) : [h(`<div class="k-menuitem disabled"><span class="ellipsis">Nothing found</span></div>`)]);
      const w = Math.max(r.w, 280), x = Math.max(4, Math.min(desk.W - w - 4, r.x + r.w - w)), y = r.y + r.h + 4; Object.assign(pop.el.style, { left: x + "px", top: y + "px", width: w + "px" });
      if (fresh) { const v = pop.veil = veil({ hole: r }); pop.el.before(v); v.put({ x, y, w, h: pop.el.offsetHeight }, desk.W, desk.H); still(pop.el, desk); const p = pop; pop.m = new Morph(pop.el, desk.root, { around: (b, k) => led(p.veil, b, k) }); pop.m.go(true, r); } else { const f = { x, y, w, h: pop.el.offsetHeight }; pop.veil.put(f, desk.W, desk.H); if (pop.m.stop) pop.m.move(f); } if (hits.length) mark(0); };
    i.addEventListener("input", list); i.addEventListener("blur", () => setTimeout(() => document.activeElement !== i && end())); this.unfind = end;
    i.addEventListener("keydown", e => { const f = { ArrowDown: () => pop && hits.length && mark((at + 1) % hits.length), ArrowUp: () => pop && hits.length && mark((at + hits.length - 1) % hits.length), Enter: () => hits.length && go(at), Escape: () => { end(); this.focus(); } }[e.key]; if (f) { e.preventDefault(); f(); } if (e.key !== "Tab") e.stopPropagation(); }); return f;
  }
  keys(e) {
    if (e.defaultPrevented || this.desk.menus?.length || this.showing) return; const typing = e.target.matches("input, textarea"), k = [(e.ctrlKey || e.metaKey) && "Ctrl", e.shiftKey && e.key.length > 1 || e.shiftKey && /[a-z]/i.test(e.key) ? "Shift" : "", e.altKey && "Alt", e.key.length === 1 ? e.key.toUpperCase() : e.key].filter(Boolean).join("+"); if (typing && !/^Ctrl\+F$|^F\d/.test(k)) return;
    if (k === "Ctrl+Y") { e.preventDefault(); return this.run("redo"); } for (const n in this.cmds) if (this.cmds[n].key === k || this.cmds[n].also === k) { e.preventDefault(); e.stopPropagation(); return this.run(n); }
  }

  // ---- undo: the document as it was before each change. Those with the same key soon after one another are one
  mark(label, key) { const now = performance.now(); if (key && key === this.key && now - this.last < 1500) { this.last = now; return; } this.key = key; this.last = now; this.back.push({ label, s: this.snap() }); if (this.back.length > 100) this.back.shift(); this.ahead = []; }
  step(d) { this.settle?.(); const from = d < 0 ? this.back : this.ahead, to = d < 0 ? this.ahead : this.back, was = from.pop(); if (!was) return; to.push({ label: was.label, s: this.snap() }); this.key = null; this.restore(was.s); this.sync(); }
  // what shows the state of the document, once for all changes of a moment
  sync() { this.soon ??= requestAnimationFrame(() => { this.soon = null; if (!this.items || this.nth === undefined) return; for (const x of [...this.heads, ...this.items, ...this.extra ?? []]) x.sync?.(); for (const s of ["left", "right"]) if (this.shown(s)) for (const x of this[s].querySelectorAll(":scope > *, .of-scroll > *")) x.sync?.(); this.state?.(); }); }

  // ---- zoom: as on the slider, with 100% in the middle
  zoomer() { const el = h(`<div class="of-zoom"><span class="x-slider"></span><span class="of-pct"></span></div>`), back = v => v <= 1 ? (v - .25) / .75 * 50 : 50 + (v - 1) * 50, s = slider(el.firstChild, { label: "Zoom", value: 50, max: 100, format: () => Math.round(this.zoom * 100) + "%", input: v => this.zoomTo(v < 50 ? .25 + v / 50 * .75 : 1 + (v - 50) / 50) }); el.prepend(this.make("zoomout")); el.insertBefore(this.make("zoomin"), el.lastChild); el.sync = () => { s.set(near(back(this.zoom), 0, 100)); el.lastChild.textContent = Math.round(this.zoom * 100) + "%"; }; const p = el.lastChild; act(p, "Zoom", () => this.drop(p, this.zooms())); return el; }
  zooms() { return [...[.5, .75, 1, 1.25, 1.5, 2].map(z => ({ label: z * 100 + "%", radio: Math.abs(this.zoom - z) < .005, do: () => this.zoomTo(z) })), { sep: 1 }, { label: this.fitLabel ?? "Fit Width", icon: "zoom-fit-width", do: () => this.zoomFit() }]; }
  zoomTo(z) { this.fitted = false; this.zoom = near(z, .25, 2); this.zoomed(); this.sync(); }
  zoomBy(d) { const all = [.25, .33, .5, .67, .75, .9, 1, 1.1, 1.25, 1.5, 1.75, 2]; this.zoomTo(d > 0 ? all.find(z => z > this.zoom + .01) ?? 2 : all.findLast(z => z < this.zoom - .01) ?? .25); }

  // ---- files
  get doc() { return this.docs[this.nth]; }
  files() { const { suite } = this; return [{ label: "New", icon: "document-new", sub: suite.map(a => ({ label: a.fresh, icon: a.icon, do: () => a.go(null) })) }, { label: "Open", icon: "document-open", sub: suite.flatMap(a => a.docs.map((d, i) => ({ label: d.title, icon: a.icon, do: () => a.go(i) }))) }, { sep: 1 }, this.item("rename"), { label: "Export", icon: "document-export", sub: this.exports.map(([label, ic, f]) => ({ label, icon: ic, do: f })) }, { sep: 1 }, { label: "Close", icon: "document-close", do: () => this.win.close() }]; }
  title() { this.win.title(`${this.doc.title} — Tokamak Office`); }
  rename() { this.asks("Rename", "Name", this.doc.title, t => { if (t) { this.doc.title = t; this.title(); } }, "Rename"); }
  // a question with one answer
  asks(title, label, value, go, yes = "OK") { const f = h(`<label class="x-field"><input type="text" aria-label="${label}" placeholder="${label}" autocomplete="off" spellcheck="false"></label>`), i = f.firstChild; i.value = value ?? ""; const done = () => go(i.value.trim()); i.addEventListener("keydown", e => { if (e.key === "Enter") { e.preventDefault(); this.win.ask.end(done); } }); ask(this.win, { title, put: f, focus: i, buttons: [[yes, "dialog-ok-apply", done], ["Cancel", "dialog-cancel"]] }); i.select(); }
  // another document in this window; what was open waits as it is
  show(i) { this.settle?.(); if (i == null) { this.docs.push({ title: this.untitled(), s: null }); i = this.docs.length - 1; } if (i === this.nth) return this.focus(); if (this.nth !== undefined) Object.assign(this.doc, { s: this.snap(), back: this.back, ahead: this.ahead }); this.nth = i; const d = this.doc; this.back = d.back ?? []; this.ahead = d.ahead ?? []; this.key = null; this.restore(d.s ?? this.blank(), true); this.title(); this.sync(); this.focus(); }
  untitled() { const n = this.docs.filter(d => d.title.startsWith("Untitled")).length; return n ? `Untitled ${n + 1}` : "Untitled"; }
}
export { button };
