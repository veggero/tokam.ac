// What the panel says of itself: a title and lines, of a running app its windows, small. Each grows out of the cell it is about,
// eight pixels over the panel, and what is around both is out of focus. data-tip: lines, the first is the title; without one it begins with a new line.
import { h, esc, act, veil, led, snap, ink } from "./kit.js";
import { Morph } from "./motion.js";
import { still } from "./frost.js";
import { tool } from "./app.js";
// what is in a cell of the panel, without the space around it: things grow out of that, and that stays sharp
export const seat = (el, { dock }) => { const b = dock.at(el), k = el.matches(".p-kickoff"), p = el.matches(".p-showdesktop"), c = el.matches(".p-clock"), { pad, pc } = dock.sizes, i = k ? pad : pc, l = dock.sizes.kick; if (!(k || p || c)) return b; const [x, y, w, h] = dock.tall ? ["y", "x", "h", "w"] : ["x", "y", "w", "h"]; b[y] += i; b[h] -= 2 * i; if (k) { b[x] += b[w] - 9 - l; b[w] = l; } else if (p) b[w] = 32; return b; };
const zone = d => ["en-US", "en-GB", "en-AU"].map(l => new Intl.DateTimeFormat(l, { timeZoneName: "short" }).formatToParts(d).find(p => p.type === "timeZoneName").value).find((z, i, all) => !/\d/.test(z) || i === all.length - 1);
export function tips(panel) {
  const { desk } = panel, W = () => desk.W; let t = 0, clock = 0, tip = null, at = null, mute = null, warm = -1e4;
  const hide = () => { clearTimeout(t); clearInterval(clock); at = null; if (!tip) return; const x = tip; tip = null; warm = performance.now(); if (!x.inside) desk.pops.prepend(...x.m.under ? [x.m.under] : [], x.el); /* (a popup that opens covers it) */ x.m.go(false, x.from, { sideways: x.sideways, done: () => { x.el.remove(); x.veil.remove(); } }); };
  const say = tip => { const [title, ...rest] = tip.split("\n"); return h(`<div class="p-popup p-surface tip" role="tooltip">${title && `<b>${esc(title)}</b>`}${rest.map(l => `<p>${esc(l)}</p>`).join("")}</div>`); };
  // a window: what is in its title without the name of the app, a button that closes it, a small copy
  const one = (app, w, i, all) => {
    const width = Math.min(304, W() - 28), k = Math.min((width - 32) / w.g.w, 128 / w.g.h, 1), c = h(`<div class="win" inert style="width:${w.g.w}px;height:${w.g.h}px;transform:scale(${k});transform-origin:0 0"></div>`), e = h(`<div class="one" style="width:${width}px"><b class="ellipsis">${i ? "&nbsp;" : esc(app.name)}</b><p class="ellipsis ${all.length > 1 && w === desk.active ? "on" : ""}">${esc(w.caption.replace(` — ${app.name}`, "").replace(app.name, ""))}</p><div class="pv" aria-hidden="true" style="width:${w.g.w * k}px;height:${w.g.h * k}px"></div></div>`);
    c.append(ink(w.box, w.box.cloneNode(true))); e.lastChild.append(c); const x = tool("window-close", "Close", () => { hide(); desk.close(w); }); delete x.dataset.says; e.append(x);
    e.addEventListener("click", ev => { if (x.contains(ev.target)) return; hide(); if (w.desk !== desk.cur) desk.goto(w.desk); desk.show(w); }); return e; };
  const windows = (app, ws) => { const { tall, side } = desk.dock, e = h(`<div class="p-popup p-surface tip wins ${tall ? "tall " + side : ws.length > 1 ? "many" : ""}"></div>`); e.append(...ws.slice(-Math.max(1, Math.floor(tall ? (desk.H - 33) / 208 : (W() - 20) / 312))).map((w, i, all) => one(app, w, i, all))); return e; };
  const now = e => { const d = new Date(); e.replaceChildren(...h(`<div><b>${d.toLocaleDateString("en-US", { weekday: "long", month: "long", day: "numeric", year: "numeric" })}</b><p><span>${zone(d)}:</span> ${d.toLocaleTimeString("en-US").replace(" ", " ")}</p></div>`).children); };
  const show = el => {
    if (el !== at || !el.isConnected || desk.menus?.length || el.matches(".expanded")) return; const { dock } = desk, b = seat(el, desk), inside = el.closest(".pp"), app = desk.apps[el.dataset.app], ws = app ? desk.wins.filter(w => w.app === el.dataset.app && w.desk === desk.cur && w.g && !w.closing) : [], e = ws.length ? windows(app, ws) : say(app ? `${app.name}\n${app.about}` : el.dataset.tip ?? "");
    if (el.matches(".p-clock")) { e.classList.add("clock"); now(e); clock = setInterval(now, 1000, e); } desk.over.append(e); const w = Math.ceil(e.getBoundingClientRect().width / (desk.root.getBoundingClientRect().width / W()) - .2), hh = e.offsetHeight, { rim } = panel, spot = inside ? { x: Math.max(rim, Math.min(b.x + (b.w - w) / 2, W() - w - rim)), y: b.y + b.h + 1.1 } : dock.beside(w, hh, b, panel.gap, rim), x = Math.round(spot.x - .1), y = Math.round(spot.y - .1); snap(e, { x, y, w, h: hh }); still(e, desk);
    // its veil lies over the panel too, but not over what it is about
    const v = veil({ reach: inside ? 110 : 200 }); e.before(v); v.put({ x, y, w, h: hh }, W(), desk.H, null, [el.matches(".p-showdesktop") ? (i => ({ x: i.x - 2, y: i.y - .3, w: i.w + 4, h: i.h, r: -3 }))(dock.at(el.querySelector("k-icon"))) : b]); const m = new Morph(e, desk.root, { around: (b, k) => led(v, b, k) }), sideways = !inside && dock.tall; m.go(true, b, { sideways, done: () => { for (const c of e.querySelectorAll(".pv > *")) { c.hidden = true; void c.offsetWidth; c.hidden = false; } /* Chrome draws them again, now in their size */ } }); tip = { el: e, m, from: b, veil: v, inside, sideways }; };
  const on = q => e => { if (desk.guide?.busy || e.pointerType === "touch" || tip?.el.contains(e.target) || desk.root.classList.contains("dragging")) return; const el = e.target.closest(q); if (el && el === mute) return; mute = null; if (el === at) return; const next = tip || performance.now() - warm < 200; hide(); at = el; if (el) next ? show(el) : t = setTimeout(show, 700, el); }, PANEL = ".p-panel :is([data-tip], [data-app])";
  desk.root.addEventListener("pointerover", on(PANEL + ", .pp [data-tip]")); desk.root.addEventListener("pointerdown", e => { if (tip?.el.contains(e.target) || e.target.closest(".p-showdesktop") && !e.button) return; mute = e.pointerType === "touch" ? null : e.target.closest(PANEL + ", .pp [data-tip]"); hide(); }); desk.root.addEventListener("pointerleave", () => { mute = null; hide(); });
  desk.changed.add(() => tip?.el.matches(".wins") && hide());
  // a launcher that was pressed is a window now: another thing under the pointer
  hide.again = el => { if (el !== mute) return; mute = null; at = el; t = setTimeout(show, 700, el); };
  // it says something else at once
  hide.anew = el => { if (at !== el || !tip) return; const x = tip; tip = null; x.m.finish(); x.el.remove(); x.veil.remove(); show(el); tip?.m.finish(); }; return hide;
}
