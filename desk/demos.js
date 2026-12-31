// The live pictures of the features further down the page. Each one is made when it comes near the screen.
import { EXTRA } from "./extra.js";
import { MEMORY } from "./memory.js";
import { start } from "./desk.js";

// a small desktop with one window of the kind that is not in its launcher
const alone = (root, later, name, at) => { root.classList.add("tk", "alone"); return start(root, { desks: 1, begin: desk => { for (const k in EXTRA) Object.defineProperty(desk.apps, k, { value: EXTRA[k] }); later(() => { const w = desk.open(...[name].flat()), a = desk.area(); w.morph.finish(); if (w.mode === "normal") { const [W, H, x = .5, y = .42] = at(a); w.w = Math.round(Math.min(a.w - 24, W)); w.h = Math.round(Math.min(a.h - 24, H)); w.x = a.x + Math.round((a.w - w.w) * x); w.y = a.y + Math.round((a.h - w.h) * y); desk.place(w); } if (root.contains(document.activeElement)) document.activeElement.blur(); }); } }); };

export const DEMOS = {
  // what each program of a session takes, on KDE Linux and on Tokamak
  memory(root, later) { const [kde, tokamak] = root.closest("section").querySelectorAll(".mem :is(s, b)"); kde.textContent = MEMORY.kde.all; tokamak.textContent = MEMORY.tokamak.all; alone(root, later, "monitor", a => [Math.min(560, a.w * .72), a.h * .88]); },
};
