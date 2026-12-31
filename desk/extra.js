// The windows that only the pictures further down the page open. They are not in the launcher.
import { h, icon, act } from "./kit.js";
import { base, tabs } from "./app.js";
import { turn } from "./motion.js";
import { MEMORY } from "./memory.js";

// ---- Example Task Manager: how much memory each program of a session has for itself after login, on KDE Linux and on Tokamak, and what they share (real/memory.py)
const TOP = MEMORY.kde.rows[0][1];
export const monitor = { name: "Example Task Manager", about: "Memory", icon: "example.monitor", cat: "System", cls: "x-app tabbed", w: 420, h: 520, minW: 300, minH: 260, single: true,
  build(win, _, desk) {
    const box = h(`<div class="x-tasks"><div class="sum"><div class="of"><span>Memory in use</span><b></b></div><div class="part" aria-hidden="true"><i></i><i></i><i></i></div><p class="key"><span>Programs</span><span>Shared libraries</span><span>Windows</span></p></div><div class="x-pane" tabindex="0" aria-label="Programs"><div class="head"></div><div></div></div></div>`), [sum, pane] = box.children, [head, list] = pane.children, total = sum.querySelector("b"), parts = [...sum.querySelectorAll(".part i")]; let now = "tokamak", by = "size", raf = 0, shown = MEMORY.tokamak.all;
    const pick = k => { if (k === now) return; turn(list, k === "kde" ? -1 : 1, () => { now = k; draw(); }); }, KEYS = ["kde", "tokamak"], which = tabs([["KDE Linux"], ["Tokamak"]], i => pick(KEYS[i])), bar = h(`<div class="x-bar"></div>`); which.setAttribute("aria-label", "System"); bar.append(which); win.body.append(bar, box);
    const heads = [["name", "Program"], ["size", "Memory"]].map(([k, n]) => { const b = act(h(`<span class="x-tool">${n}</span>`), `Sort by ${n.toLowerCase()}`, () => { by = k; draw(); }); b.k = k; return b; }); head.append(...heads);
    const mb = v => (v < 100 ? v.toFixed(1) : Math.round(v)) + " MB";
    const draw = win.draw = () => { for (const p of parts) p.style.transition = ""; const d = MEMORY[now], own = d.rows.reduce((a, r) => a + r[1], 0), rows = by === "name" ? [...d.rows].sort((a, b) => a[0].replace("(", "").localeCompare(b[0].replace("(", ""))) : d.rows;
      which.set(KEYS.indexOf(now)); [...which.children].forEach((b, i) => b.tabIndex = KEYS[i] === now ? 0 : -1); for (const b of heads) b.classList.toggle("by", b.k === by);
      [own, d.shared, d.windows].forEach((v, i) => { parts[i].style.width = v / MEMORY.kde.all * 100 + "%"; }); list.replaceChildren(...rows.map(([n, v]) => { const r = h(`<div class="x-wide"><span class="name"></span><i class="how"></i><span class="x-fact">${mb(v)}</span></div>`); r.firstElementChild.textContent = n; r.children[1].style.width = Math.max(.4, v / TOP * 100) + "%"; return r; }));
      cancelAnimationFrame(raf); const from = shown, t0 = performance.now(), step = t => { const p = Math.min(1, Math.max(0, (t - t0) / 420)), k = 1 - (1 - p) ** 3; shown = from + (d.all - from) * k; total.textContent = Math.round(shown) + " MB"; if (p < 1) raf = requestAnimationFrame(step); }; from === d.all ? total.textContent = d.all + " MB" : raf = requestAnimationFrame(step); };
    which.addEventListener("keydown", e => { if (!/^Arrow(Left|Right)/.test(e.key)) return; e.preventDefault(); pick(now === "kde" ? "tokamak" : "kde"); which.querySelector(".on").focus(); });
    win.gone = () => cancelAnimationFrame(raf); win.focus = () => which.querySelector(".on").focus({ preventScroll: true }); draw(); base(win, desk);
  } };

export const EXTRA = { monitor };
