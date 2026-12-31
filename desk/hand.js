// What the pointer holds: an icon, a file, a task, a window, one thing at a time. A right click does nothing meanwhile, and
// what covers the desktop (the lock screen, the overview) or takes the thing away lets go of it first.
import { calm } from "./state.js";
let held;
export const letGo = () => held?.();
// give: how it is given up. Returns what says that it is over
export const holds = give => { letGo(); held = give; const no = e => { e.preventDefault(); e.stopPropagation(); }; document.addEventListener("contextmenu", no, true); return () => { if (held === give) held = null; setTimeout(() => document.removeEventListener("contextmenu", no, true)); }; };
// Escape lets go of what is dragged. move, up: what the pointer does; up() without an event when it was given up
export function follow(move, up) {
  const stop = new AbortController(), o = { signal: stop.signal }, end = e => { if (stop.signal.aborted) return; stop.abort(); over(); up(e); }, over = holds(() => end());
  // (a button that was let go where the browser did not see it)
  addEventListener("pointermove", e => e.buttons || e.pointerType !== "mouse" ? move(e) : end(e), o); addEventListener("pointerup", end, o); addEventListener("pointercancel", () => end(), o); document.addEventListener("keydown", e => { if (e.key !== "Escape") return; e.preventDefault(); e.stopPropagation(); end(); }, { ...o, capture: true });
}
// a rubber band that is let go fades away
export const fade = e => e && (calm() ? e.remove() : e.animate({ opacity: [1, 0] }, { duration: 150, easing: "cubic-bezier(.4, 0, 1, 1)", fill: "forwards" }).finished.then(() => e.remove(), () => e.remove()));
