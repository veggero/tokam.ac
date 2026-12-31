// What the example apps share. Each of them is there twice: here, and as a small Kirigami app for the real Tokamak (apps/qml),
// with the same sizes and states, so that one can be compared with the other. Looks: apps.css, from Union's own values.
import { h, icon, act, veil, led, boxIn, dp } from "./kit.js";
import { Morph } from "./motion.js";
import { still } from "./frost.js";
// a name is as wide as whole pixels, as in the layouts of Qt
export const whole = root => { const f = () => { const k = root.offsetWidth / root.getBoundingClientRect().width || 1; /* (it may still be growing) */ for (const e of root.querySelectorAll(".x-w")) { e.style.width = ""; if (e.offsetWidth) e.style.width = Math.ceil(e.getBoundingClientRect().width * k - .05) + "px"; } }; f(); if (document.fonts.status !== "loaded") document.fonts.ready.then(f); };
export const tool = (name, label, f, text) => { const b = act(h(`<span class="x-tool ${text ? "text" : ""}">${icon(name, 22)}${text ? `<span class="x-w">${label}</span>` : ""}</span>`), text ? "" : label, f); if (!text) b.dataset.says = label; return b; };
export const button = (label, name, f, cls = "") => act(h(`<span class="x-button ${cls}">${name ? icon(name, 16) : ""}<span class="x-w">${label}</span></span>`), "", f);
// the current one of some tabs, and which of them was it before
export const mark = (all, k) => all.forEach((t, i) => { const was = t.classList.contains("on"); t.classList.toggle("went", was && i !== k); t.classList.toggle("came", !was && i === k && t.isConnected); t.classList.toggle("on", i === k); t.setAttribute("aria-selected", i === k); });
// tabs, each [name, icon]
export const tabs = (names, f, cls = "") => { const el = h(`<div class="tabs ${cls}" role="tablist"></div>`), all = names.map(([n, i], k) => { const t = act(h(`<span class="tab">${i ? icon(i, 22) : ""}<span class="x-w">${n}</span></span>`), "", () => { if (t.classList.contains("on")) return; const d = k - all.findIndex(o => o.classList.contains("on")); el.set(k); f(k, Math.sign(d)); }, "tab"); el.append(t); return t; }); el.set = k => { if (all[k]?.classList.contains("on")) return; mark(all, k); if (el.isConnected) whole(el); }; el.set(0); return el; };
export const row = (label, name, f) => act(h(`<div class="x-row">${icon(name, 22)}<span class="ellipsis">${label}</span></div>`), "", f);
// one of several is chosen: with the arrows too
export function choose(list, rows, now) {
  list.addEventListener("keydown", e => { const d = { ArrowDown: 1, ArrowUp: -1, ArrowRight: 1, ArrowLeft: -1 }[e.key], i = rows.indexOf(e.target); if (!d || i < 0) return; e.preventDefault(); e.stopPropagation(); const r = rows[i + d]; if (r) { r.focus({ preventScroll: true }); r.scrollIntoView({ block: "nearest" }); r.click(); } });
  return { sync() { rows.forEach((r, i) => { const o = now(i, r); r.classList.toggle("selected", o); r.setAttribute("aria-current", o); r.tabIndex = o ? 0 : -1; }); } };
}
export const slides = el => el.scrollTo?.({ top: 0, left: 0, behavior: "instant" });

// a button without a name says what it is when the pointer rests on it
export function says(box, desk) {
  let t = 0, tip, at, mute, p; const hide = () => { clearTimeout(t); at = null; if (!tip) return; const x = tip; tip = null; x.m.go(false, x.from, { done: () => { x.el.remove(); x.veil.remove(); } }); };
  const show = el => { if (!el.isConnected || desk.menus?.length || el !== at) return; const b = boxIn(el, desk.root), qt = el.matches(".k-deco-button"), e = h(`<div class="k-tooltip ${qt ? "qt" : ""}" role="tooltip">${el.dataset.says}</div>`); desk.over.append(e); if (qt) e.style.width = Math.ceil(parseFloat(getComputedStyle(e).width)) + "px"; const w = e.offsetWidth, hh = e.offsetHeight; let x = Math.max(0, Math.min(desk.W - w, Math.round(b.x + (b.w - w) / 2))), y = Math.round(b.y - hh < 0 ? b.y + b.h : b.y - hh - 2 * el.matches(".cell"));
    if (qt) { x = Math.min(desk.W - w, p.x + 2); y = Math.min(desk.H - hh, p.y + 16); }   // (KWin: next to the pointer)
    e.style.left = x + "px"; e.style.top = y + "px"; still(e, desk);
    const v = veil({ hole: qt ? { ...b, r: 12 } : b, reach: 110 }); e.before(v); v.put({ x, y, w, h: hh }, desk.W, desk.H); const m = new Morph(e, desk.root, { around: (b, k) => led(v, b, k) }); m.go(true, b); tip = { el: e, m, from: b, veil: v }; };
  box.addEventListener("pointermove", e => { p = desk.scale(e); });
  box.addEventListener("pointerover", e => { if (e.pointerType === "touch") return; const el = e.target.closest("[data-says]:not(.disabled)"); if (el === at || el && el === mute) return; mute = null; hide(); at = el; if (el) t = setTimeout(show, 700, el); });
  box.addEventListener("pointerleave", () => { mute = null; hide(); }); box.addEventListener("pointerdown", e => { mute = e.target.closest("[data-says]"); if (!mute || mute !== at || !mute.closest(".pp")) hide(); });
  // (in a popup it stays while the pointer does, and says what the button does now)
  box.addEventListener("click", e => at && setTimeout(() => { if (at && (desk.menus?.length || !at.isConnected || at.closest("[inert]"))) hide(); else if (at && tip && tip.el.textContent !== at.dataset.says) tip.el.textContent = at.dataset.says; }));
  return hide;
}
// what every window of theirs does: the keyboard stays in it
export function base(win, desk) {
  const box = win.box, over = () => box.querySelector(".x-over:not(.gone)");
  box.addEventListener("keydown", e => {
    if (e.key === "Escape" && !e.defaultPrevented && !desk.panel?.popup) return e.preventDefault();
    if (e.key !== "Tab" || e.defaultPrevented) return; const all = [...(over() ?? box).querySelectorAll("[tabindex],input,textarea")].filter(x => x.tabIndex >= 0 && x.offsetWidth && !x.closest("[inert]") && x.getAttribute("aria-disabled") !== "true"), i = all.indexOf(e.target);
    if (all.length) { e.preventDefault(); all.at(e.shiftKey ? (i < 0 ? -1 : i - 1) : (i + 1) % all.length).focus(); }
  });
  const hide = says(box, desk);
  const gone = win.gone; win.gone = () => { hide(); gone?.(); };
}

// a dialog of the window, over what it is about, which is darker behind it. put: more than text in it
export function ask(win, { title, text = "", put, buttons, focus, cancel }) {
  const o = h(`<div class="x-over gone"><div class="x-dialog" role="alertdialog" tabindex="-1"><div class="x-what"><div class="x-title"></div></div><div class="x-acts"></div></div></div>`), d = o.firstElementChild, what = d.firstElementChild, rest = [...win.body.children]; d.setAttribute("aria-label", title); what.firstElementChild.textContent = title;
  if (text) { const p = h(`<div class="x-w"></div>`); p.textContent = text; what.append(p); } if (put) what.append(put);
  const still = () => Promise.allSettled(o.getAnimations({ subtree: true }).map(a => a.finished)), off = v => { for (const b of d.lastElementChild.children) b.classList.toggle("disabled", v); };   // (its buttons are gray until it is where it goes)
  const end = f => { if (!o.parentNode || o.inert) return; o.inert = true; o.classList.add("gone"); off(true); still().then(() => o.remove()); rest.forEach(e => e.inert = false); win.ask = null; win.focus?.(); f?.(); };
  d.lastElementChild.append(...buttons.map(([l, i, f]) => button(l, i, () => end(f)))); o.addEventListener("keydown", e => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); end(cancel); } });
  rest.forEach(e => e.inert = true); win.body.append(o); whole(d); off(true); void o.offsetWidth; o.classList.remove("gone"); still().then(() => o.inert || off(false)); win.ask = { el: d, end }; (focus ?? d).focus({ preventScroll: true }); return true;
}
// the thinnest line of Kirigami: one pixel, and on a denser screen as many of its own as that makes (never a bit less: sizes are kept in 64ths)
const line = () => document.documentElement.style.setProperty("--x-line", Math.ceil(dp(1) * 64) / 64 + "px"); line(); addEventListener("resize", line);
