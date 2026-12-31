// The page: wallpaper and scheme pickers, the desktop at the top, and the features' live pictures when they come near.
import { state, on, set, setWall, thumbUrl, wallOf, WALLS } from "./desk/state.js";
const $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)];

// whole pixels of the screen, at any zoom: sizes are rounded in page.css, and what is left of the place is taken away here
const desk0 = $("#desk"), snap = () => { const k = devicePixelRatio; document.documentElement.style.setProperty("--px", 1 / k + "px"); desk0.style.left = desk0.style.top = ""; const r = desk0.getBoundingClientRect(), off = v => Math.abs(Math.round(v * k) - v * k) < .02 ? "" : Math.round(v * k) / k - v + "px"; desk0.style.left = off(r.left); desk0.style.top = off(r.top + scrollY);
  // these lie on numbers that are whole in the page's pixels, too, where Chromium keeps them exactly
  const q = [1, 2, 3, 4, 5].find(q => Math.abs(Math.round(q * k) - q * k) < 1e-6) ?? 1 / k, to = v => Math.round(v / q) * q; for (const e of $$("main section, .demo.boxed")) { const s = e.style; s.left = s.top = s.width = s.height = ""; const r = e.getBoundingClientRect(); s.left = to(r.left) - r.left + "px"; s.top = to(r.top + scrollY) - r.top - scrollY + "px"; if (e.tagName !== "SECTION") { s.width = to(r.width) + "px"; s.height = to(r.height) + "px"; } } };
snap(); addEventListener("resize", snap); document.fonts?.ready.then(snap); new ResizeObserver(snap).observe(document.body);
// radio groups: arrows move, only the chosen one is a tab stop
const group = (el, chosen, pick) => { const all = [...el.children]; const show = () => all.forEach(b => { const o = chosen(b); b.setAttribute("aria-checked", o); b.tabIndex = o || (!all.some(chosen) && b === all[0]) ? 0 : -1; }); all.forEach(b => b.addEventListener("click", () => pick(b)));
  el.addEventListener("keydown", e => { const d = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key]; if (!d) return; e.preventDefault(); const b = all[(all.indexOf(document.activeElement) + d + all.length) % all.length]; pick(b); b.focus(); }); show(); on(show); return show; };
for (const p of $$(".papers")) group(p, b => b.dataset.w === wallOf().id, b => setWall(b.dataset.w));
group($("#scheme"), b => b.dataset.s === state.scheme, b => set({ scheme: b.dataset.s }, { smooth: true }));
const thumbs = () => $$(".papers img").forEach(i => { const u = thumbUrl(WALLS.find(w => w.id === i.parentElement.dataset.w)); if (i.getAttribute("src") !== u) i.src = u; }); thumbs(); on(thumbs);
import "./sum.js";

// the first time something blurs the graphics card has to get ready for it, which takes a tenth of a second or two. That happens
// here, while the page loads: the launcher opens once, under a picture of the desktop that lets almost nothing through
async function warm(desk) {
  if (document.documentElement.classList.contains("still-frost") || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const next = () => new Promise(r => requestAnimationFrame(r)), was = document.activeElement, top = desk.walls.cloneNode(true); top.removeAttribute("id"); top.inert = true; top.style.cssText = "position:absolute;inset:0;z-index:99;opacity:.999;pointer-events:none"; desk.root.append(top);
  try { desk.panel.show("kickoff", desk.panel.el.querySelector(".p-kickoff")); for (let i = 0; i < 6; i++) await next(); } finally { desk.panel.close(true); if (document.activeElement !== was) document.activeElement?.blur(); await next(); top.remove(); }
}
// the colors are there (see index.html)
{ const el = document.documentElement; el.style.background = ""; el.classList.remove("wait"); const save = () => requestAnimationFrame(() => { try { localStorage.setItem("tokamak-paper", JSON.stringify({ scheme: state.scheme, paper: getComputedStyle(document.body).backgroundColor })); } catch {} }); save(); on(save); }

const big = import("./desk/desk.js").then(({ start }) => { const desk = start($("#desk")); warm(desk); $("#reset").addEventListener("click", () => desk.reset()); return desk; });

const idle = f => window.requestIdleCallback ? requestIdleCallback(f, { timeout: 300 }) : setTimeout(f, 30);
// the live pictures are made one after another while nothing else happens, or when they come near;
// inert meanwhile, so that none of them takes the keyboard focus
const make = async el => { if (el.made) return; el.made = true; near.unobserve(el); const [{ DEMOS }, desk] = [await import("./desk/demos.js"), await big], t = performance.now(); const quiet = f => { el.inert = true; try { f(); } finally { el.inert = false; } }; quiet(() => DEMOS[el.dataset.demo](el, f => steps.push(() => quiet(f)), desk)); window.T?.push([el.dataset.demo, performance.now() - t]); if (steps.length) idle(step); };
const steps = [], step = () => { const t = performance.now(); steps.shift()?.(); window.T?.push(["step", performance.now() - t]); if (steps.length) idle(step); };
const near = new IntersectionObserver(es => es.forEach(e => e.isIntersecting && make(e.target)), { rootMargin: "300px 0px" }), demos = $$("[data-demo]"); demos.forEach(d => near.observe(d));
const next = async () => { if (steps.length) return idle(next); const d = demos.find(d => !d.made); if (d) { await make(d); idle(next); } }; addEventListener("load", () => setTimeout(() => idle(next), 700));

// the pictures of the design and of the features are made when they come near, once the desktop at the top is there
big.then(() => import("./desk/bento.js")).then(({ pictures, plate, FEATURES }) => { const later = f => { steps.push(f); if (steps.length === 1) idle(step); }; pictures($(".shelf"), FEATURES, later);
  const shot = $(".plate .shot"); new IntersectionObserver((es, io) => { if (!es.some(e => e.isIntersecting)) return; io.disconnect(); later(() => plate(shot, $$("[data-note]"))); }, { rootMargin: "500px 0px" }).observe(shot); });

{ const shot = $("#widgets .shot"); new IntersectionObserver(async (es, io) => { if (!es.some(e => e.isIntersecting)) return; io.disconnect(); await big; const { widgets } = await import("./desk/widgets.js"); steps.push(() => widgets(shot)); if (steps.length === 1) idle(step); }, { rootMargin: "500px 0px" }).observe(shot); }

// the launcher among the widgets leaves the wheel to the page
addEventListener("wheel", e => { if (e.target.closest?.(".wg-schede") && Math.abs(e.deltaY) > Math.abs(e.deltaX)) e.stopPropagation(); }, { capture: true, passive: true });
// until somebody clicks in a desktop, a list in it does not hold up the page that scrolls over it
let inside = null; addEventListener("pointerdown", e => { inside = e.target.closest?.(".tk-desk, .wgs") ?? null; }, true);
addEventListener("wheel", e => { const root = e.target.closest?.(".tk-desk, .wgs"); if (!root || root === inside || e.ctrlKey || !e.deltaY) return; for (let o = e.target; o !== root; o = o.parentElement) if (o.scrollHeight > o.clientHeight + 1 && /auto|scroll/.test(getComputedStyle(o).overflowY)) { e.preventDefault(); e.stopPropagation(); return scrollBy({ top: e.deltaY * [1, 34, innerHeight][e.deltaMode], behavior: "instant" }); } }, { passive: false, capture: true });

// the buttons are lit by the pointer, like the ones on the desktop; it reaches 110px
$$(".btn").forEach(b => { let raf = 0, p; const put = () => { raf = 0; const r = b.getBoundingClientRect(); b.style.setProperty("--x", p[0] - r.x + "px"); b.style.setProperty("--y", p[1] - r.y + "px"); };
  b.addEventListener("pointermove", e => { if (e.pointerType !== "mouse") return; p = [e.clientX, e.clientY]; raf ||= requestAnimationFrame(put); }, { passive: true }); b.addEventListener("pointerleave", () => { cancelAnimationFrame(raf); raf = 0; b.style.setProperty("--x", "-999px"); }); });

// the cross-section of a plasma in a tokamak: the curves of the mark, drawn large
{ const w = 210, h = 290, N = 11, A = w * .4, K = h * .47 / A, lines = Array.from({ length: N }, (_, k) => { const r = (k + 1) / N, kap = 1.25 + (K - 1.25) * r, del = .42 * r * r, s = A * .16 * (1 - r * r); let d = ""; for (let i = 0; i <= 96; i++) { const t = i / 48 * Math.PI; d += (i ? "L" : "M") + (w * .46 + s + A * r * Math.cos(t + Math.asin(del) * Math.sin(t))).toFixed(2) + " " + (h / 2 - kap * A * r * Math.sin(t)).toFixed(2); } return `<path d="${d}Z" fill="none" stroke="currentColor" stroke-width="var(--thin, .7)"/>`; }).join(""); for (const svg of $$(".flux")) { svg.setAttribute("viewBox", `0 0 ${w} ${h}`); svg.innerHTML = lines; } }
// Plasma Studio, the office suite and Merkuro are in the launcher at the top, too, once there is time to get them
big.then(desk => idle(async () => { const [{ APP }, office, pim] = await Promise.all(["studio", "office", "merkuro"].map(n => import(`./desk/${n}.js`))), { files, settings, editor, ...rest } = desk.apps; desk.apps = { files, studio: APP, ...office.APPS, ...pim.APPS, settings, editor, ...rest }; desk.favs = Object.keys(desk.apps).slice(0, 10); desk.panel.favs = [...desk.favs]; }));
// Plasma Studio comes when it is near
{ const el = $("#studio .demo"); new IntersectionObserver(async ([e], io) => { if (!e.isIntersecting) return; io.disconnect(); await big; (await import("./desk/studio.js")).start(el); }, { rootMargin: "700px 0px" }).observe(el); }
// and so does Merkuro. The program in front is the one that is chosen over it
{ const el = $("#merkuro .demo"), pick = $("#merkuro .scheme2"); let desk, now = "calendar"; const mark = group(pick, b => b.dataset.app === now, b => { now = b.dataset.app; mark(); desk?.open(now); });
  new IntersectionObserver(async ([e], io) => { if (!e.isIntersecting) return; io.disconnect(); await big; desk = (await import("./desk/merkuro.js")).start(el, k => { if (k && [...pick.children].some(b => b.dataset.app === k)) { now = k; mark(); } }); if (desk.active?.app !== now) desk.open(now); }, { rootMargin: "700px 0px" }).observe(el); }
// so does the office suite, one of its programs at a time: the one that is chosen here or on its desktop
{ const el = $("#office .demo"), n = b => b.textContent.toLowerCase(); let desk, now = "writer"; const show = group($("#office .scheme2"), b => n(b) === now, async b => (await desk)?.go(n(b)));
  new IntersectionObserver(([e], io) => { if (!e.isIntersecting) return; io.disconnect(); desk = big.then(() => import("./desk/office.js")).then(m => m.start(el, n => { now = n; show(); })); }, { rootMargin: "700px 0px" }).observe(el); }
import("./shelf.js");
