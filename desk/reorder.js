// An icon dragged among its like: its picture goes along with the pointer, and the others make room, one place at a time
// (the task manager and the favourites of the launcher).
import { h, dp } from "./kit.js";
import { calm } from "./state.js";
import { follow } from "./hand.js";

// f() puts them elsewhere: they go there from where they are
export const slide = (all, f, ms = 200, ease = "cubic-bezier(.25,.46,.45,.94)") => { const was = all.map(o => [o, o.getBoundingClientRect(), o.offsetWidth]); f();
  return Promise.allSettled(was.map(([o, r, w]) => { const n = o.getBoundingClientRect(), k = w / r.width || 1, dx = (r.x - n.x) * k, dy = (r.y - n.y) * k; return !calm() && (dx || dy) ? o.animate({ translate: [`${dx}px ${dy}px`, "0 0"] }, { duration: ms, easing: ease }).finished : null; })); };
// item: what can be dragged; group(t): those it can change places with; order(all): they are now in this order; out(t): it is held outside of the zone or, with an end, was let go there
export function reorder(desk, box, { item, group, order, ms, ease, at = [0, 0], zone, out }) {
  box.addEventListener("pointerdown", e => {
    const t = e.target.closest(item); if (!t || e.button || e.pointerType === "touch") return; const { clientX: x, clientY: y } = e; let veil, pic, last, busy, first, away = false;
    const inside = (e, p) => { const r = e.getBoundingClientRect(); return p.clientX >= r.left && p.clientX < r.right && p.clientY >= r.top && p.clientY < r.bottom; };
    const lay = f => { busy = true; slide(group(t), () => { f(); order(group(t)); }, ms, ease).then(() => { busy = false; step(); }); };
    const back = () => first.some((o, i) => o !== group(t)[i]) && lay(() => first.forEach(o => o.parentNode.append(o)));
    // while they move nothing else does; then what the pointer is on by now
    const step = () => { if (busy || !pic) return; const now = zone && !inside(zone, last); if (now !== away) { away = now; out?.(t, away); if (away) return void back(); } const all = group(t), o = all.find(o => o !== t && inside(o, last)); if (o && !away) lay(() => all.indexOf(o) > all.indexOf(t) ? o.after(t) : o.before(t)); };
    follow(ev => { last = ev;
      if (!pic) { if (Math.hypot(ev.clientX - x, ev.clientY - y) < 10) return; first = group(t); desk.tip?.(); desk.light.clear(); veil = h(`<i class="free"></i>`); pic = t.querySelector("k-icon").cloneNode(true); pic.className = "carried"; desk.over.append(veil, pic); t.classList.add("held"); if (t.contains(document.activeElement)) desk.refocus(); }
      const p = desk.scale(ev); pic.style.translate = `${dp(p.x + at[0])}px ${dp(p.y + at[1])}px`; step(); },
    ev => { if (!pic) return; veil.remove(); pic.remove(); pic = null; t.classList.remove("held"); if (away) { if (ev && inside(box, last)) out?.(t, away, true); else out?.(t, false); } });
  });
}
