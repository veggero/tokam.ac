// The window of Plasma Studio: the documents it has open, each with a tab under its tool bar: the tabs of Tokamak, which do what those of DocumentTabBar.qml do.
// A document is { title, load }, where load gives (at once or later) the class of its editor: new Editor(body, studio) fills body, a
// .s-doc of its own that is only there while its tab is on show. What the window asks of it, all optional: focus(), key(e), gone().
import { h, icon, act, esc } from "./kit.js";
import { base, mark } from "./app.js";
import { pass, SPRING } from "./motion.js";
import { STILL } from "./frost.js";
import { calm } from "./state.js";
import { follow } from "./hand.js";
const LEAST = 96, MOST = 240;

export class Studio {
  constructor(win, desk, docs) {
    this.win = win; this.desk = desk; this.docs = docs; this.open = []; this.strip = h(`<div class="tabs s-tabs" role="tablist" aria-label="Documents"></div>`); win.body.append(this.strip); base(win, desk);
    win.box.addEventListener("keydown", e => { if (e.target.closest(".s-tabs")) return; this.now?.ed?.key?.(e); }); win.focus = () => this.now?.ed?.focus?.(); const gone = win.gone; win.gone = () => { gone?.(); this.fits.disconnect(); for (const t of this.open) t.ed?.gone?.(); };
    this.fits = new ResizeObserver(() => this.sizes()); this.fits.observe(this.strip); document.fonts.ready.then(() => this.sizes()); this.strip.addEventListener("wheel", e => { const s = this.strip; if (s.scrollWidth <= s.clientWidth || Math.abs(e.deltaX) > Math.abs(e.deltaY)) return; e.preventDefault(); s.scrollLeft += e.deltaY; }, { passive: false });
    for (const d of docs) this.add(d); this.show(this.open[0]);
  }
  add(doc) {
    const t = { doc, title: doc.title, body: h(`<div class="s-doc" role="tabpanel" hidden></div>`) }, el = t.tab = act(h(`<div class="tab s-tab"><span>${esc(doc.title)}</span><i></i><b>${icon("window-close", 16)}</b></div>`), "", () => { if (!t.dragged) this.show(t); }, "tab"); el.setAttribute("aria-label", doc.title); t.body.setAttribute("aria-label", doc.title);
    act(el.lastChild, `Close ${doc.title}`, e => { e?.stopPropagation(); this.close(t); }).tabIndex = -1; el.addEventListener("auxclick", e => { if (e.button === 1) { e.preventDefault(); this.close(t); } }); el.addEventListener("pointerdown", e => this.drag(t, e));
    el.addEventListener("keydown", e => { const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key], to = this.open[(this.open.indexOf(t) + d + this.open.length) % this.open.length]; if (e.key === "Delete") this.close(t); else if (!d) return; else { this.show(to); to.tab.focus(); } e.preventDefault(); e.stopPropagation(); });
    this.open.push(t); this.strip.append(el); this.win.body.append(t.body); this.sizes(); return t;
  }
  // (Firefox takes long to fade the pictures of two documents: there the new one only comes)
  show(t) {
    if (!t || t === this.now) return; const was = this.now; this.now = t; mark(this.open.map(o => o.tab), this.open.indexOf(t)); for (const o of this.open) { const on = o === t; o.tab.tabIndex = on ? 0 : -1; o.body.hidden = !on; o.body.classList.remove("leaves", "warms"); }
    if (was && this.open.includes(was)) { const way = Math.sign(this.open.indexOf(t) - this.open.indexOf(was)), parts = b => [...b.children], b = was.body; if (STILL) { if (!calm()) t.body.querySelector(".s-main")?.animate({ translate: [`${72 * way}px`, "0"] }, { duration: 240, easing: SPRING }); } else { b.classList.add("leaves"); b.inert = true; pass(parts(b), parts(t.body), way, () => { b.classList.remove("leaves"); b.inert = false; }); } } this.win.title(`${t.title} — Plasma Studio`);
    const make = C => { if (!t.ed && t.body.isConnected) { t.ed = new C(t.body, this); t.ready?.(); this.warm(); } }; if (!t.ed && !t.asked) { t.asked = true; const c = t.doc.load(); c.then ? c.then(make) : make(c); }
    const s = this.strip, x = t.tab.offsetLeft; if (was) s.scrollTo({ left: x < s.scrollLeft + 36 ? x - 36 : x + t.tab.offsetWidth > s.scrollLeft + s.clientWidth - 36 ? x + t.tab.offsetWidth - s.clientWidth + 36 : s.scrollLeft, behavior: calm() ? "instant" : "smooth" }); this.edges();
  }
  // the others are there at once when somebody wants them
  warm() { if (this.warmed) return; this.warmed = true; (window.requestIdleCallback ?? (f => setTimeout(f, 1500)))(async () => { for (const t of [...this.open]) { const C = await t.doc.load(); await new Promise(r => (window.requestIdleCallback ?? setTimeout)(r)); if (t.ed || t.asked || !t.body.isConnected || !this.open.includes(t)) continue; t.asked = true; t.body.hidden = true; t.body.classList.add("warms"); t.ed = new C(t.body, this); t.ready?.(); await new Promise(r => setTimeout(r, 900)); t.body.classList.remove("warms"); } }); }
  close(t) { const i = this.open.indexOf(t); if (i < 0) return; if (this.open.length === 1) return this.win.close(); if (t === this.now) this.show(this.open[i + 1] ?? this.open[i - 1]); this.open.splice(this.open.indexOf(t), 1); t.ed?.gone?.(); t.tab.remove(); t.body.remove(); this.sizes(); }
  // one of its documents: the tab it has, or a new one
  find(doc) { const t = this.open.find(t => t.doc === doc) ?? this.add(doc); this.show(t); return t; }
  // what "Open" offers
  files() { return this.docs.map(d => ({ label: d.title, icon: d.icon, do: () => this.find(d) })); }
  // changed since it was opened: a dot in the place of the close button
  mark(ed, dirty) { const t = this.open.find(t => t.ed === ed) ?? this.now; t.tab.classList.toggle("dirty", dirty); }
  // as wide as its name, until they no longer fit; then a share each
  sizes() { const s = this.strip; if (s.clientWidth < 24 || !this.open.length) return; for (const { tab } of this.open) tab.style.width = Math.min(MOST, Math.max(LEAST, Math.ceil(tab.firstChild.scrollWidth) + 46)) + "px"; this.edges(); }
  edges() { const s = this.strip; s.classList.toggle("more", s.scrollWidth > s.clientWidth + 1); }
  // along the bar it goes to another place; the ones it passes slide aside
  drag(t, e) {
    if (e.button || e.pointerType === "touch" || e.target.closest("b")) return; const x0 = e.clientX; let going; t.dragged = false;
    follow(ev => { if (!going) { if (Math.abs(ev.clientX - x0) < 6) return; going = t.dragged = true; this.show(t); t.tab.classList.add("held"); t.at = t.tab.offsetLeft; }
      const s = this.strip, k = s.getBoundingClientRect().width / s.offsetWidth || 1, all = this.open, w = t.tab.offsetWidth, x = Math.max(12, Math.min(s.scrollWidth - 12 - w, t.at + (ev.clientX - x0) / k)); let i = all.indexOf(t);
      for (const d of [-1, 1]) { const o = all[i + d]; if (!o || (d < 0 ? x > o.tab.offsetLeft + o.tab.offsetWidth - w / 2 && x > o.tab.offsetLeft : x + w < o.tab.offsetLeft + o.tab.offsetWidth / 2)) continue; const from = o.tab.offsetLeft; all.splice(i, 1); all.splice(i + d, 0, t); d < 0 ? o.tab.before(t.tab) : o.tab.after(t.tab); if (!calm()) o.tab.animate([{ translate: `${from - o.tab.offsetLeft}px` }, { translate: "0px" }], { duration: 100, easing: "cubic-bezier(.215, .61, .355, 1)" }); break; }
      t.tab.style.translate = x - t.tab.offsetLeft + "px";
    }, () => { if (!going) return; const x = t.tab.style.translate; t.tab.classList.remove("held"); t.tab.style.translate = ""; if (!calm()) t.tab.animate([{ translate: x }, { translate: "0px" }], { duration: 100, easing: "cubic-bezier(.215, .61, .355, 1)" }); setTimeout(() => t.dragged = false); });
  }
}
