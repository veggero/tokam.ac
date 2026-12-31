// Example Settings: a few settings of this desktop, which the page around it shares.
import { state, set, setWall, on, WALLS, wallOf, thumbUrl } from "./state.js";
import { h, act, slider } from "./kit.js";
import { base, row, choose, slides } from "./app.js";
import { PAGES } from "./data.js";
const ACCENTS = [["Pink", 326], ["Red", 353], ["Orange", 14], ["Yellow", 48], ["Green", 120], ["Teal", 172], ["Blue", 201], ["Purple", 252], ["Violet", 279]], SPEED = [.35, .5, .7, 1, 1.5, 2.5, 60], SPEEDS = ["Very slow", "Slow", "A little slower", "Normal", "Fast", "Very fast", "Instant"];

// the rows of a card. Each is { el, sync }
const card = (...rows) => { const c = h(`<div class="x-card"></div>`); c.append(...rows.map(r => r.el ?? r)); return { el: c, sync: () => rows.forEach(r => r.sync?.()) }; }, title = t => { const el = h(`<div class="x-group"></div>`); return { el, sync: () => { el.textContent = typeof t === "function" ? t() : t; } }; }, split = () => h(`<div class="x-cut"></div>`);
const radio = (text, is, f) => { const el = act(h(`<div class="x-entry press"><span class="x-radio"></span><span>${text}</span></div>`), "", f, "radio"); return { el, sync() { el.firstElementChild.classList.toggle("on", is()); el.setAttribute("aria-checked", is()); } }; };
const toggle = (text, is, f) => { const el = act(h(`<div class="x-entry press"><span class="grow">${text}</span><span class="x-switch"></span></div>`), "", () => f(!is()), "switch"); return { el, sync() { el.children[1].classList.toggle("on", is()); el.setAttribute("aria-checked", is()); } }; };
const range = (text, [min, max, step], get, put, says) => { const el = h(`<div class="x-entry range"><span class="grow">${text}</span><span></span><span class="x-slider"></span></div>`), show = () => { el.children[1].textContent = says(get()); }, s = slider(el.lastElementChild, { value: get(), min, max, step, label: text, format: says, input: v => { put(v); show(); } }); return { el, sync() { s.set(get()); show(); } }; };
// a row for each of a list that changes
const every = (list, make) => { const el = h(`<div></div>`); let rows = [], was; return { el, sync() { const l = list(), k = l.join("\n"); if (k !== was) { was = k; rows = l.map(make); el.replaceChildren(...rows.map(r => r.el)); } rows.forEach(r => r.sync()); } }; };
const look = (text, key, lim, says) => range(text, lim, () => state[key], v => set({ [key]: v }), says);

const VIEW = {
  appearance() {
    const dots = h(`<div class="x-entry dots" role="radiogroup" aria-label="Accent color"></div>`), all = ACCENTS.map(([n, hue]) => { const d = act(h(`<span class="x-dot" style="background:hsl(${hue} 78% 58%)"></span>`), n, () => set({ accent: hue }, { smooth: true }), "radio"); dots.append(d); return [d, hue]; });
    const scheme = (n, s) => radio(n, () => state.scheme === s, () => set({ scheme: s }, { smooth: true }));
    return [title("Colors"), card(scheme("Light", "light"), scheme("Dark", "dark"), split(), toggle("Accent color from the wallpaper", () => state.accent == null, v => set({ accent: v ? null : 326 }, { smooth: true })), { el: dots, sync() { for (const [d, hue] of all) { d.classList.toggle("on", state.accent === hue); d.setAttribute("aria-checked", state.accent === hue); } } }),
      title("Shape"), card(look("Transparency", "transparency", [0, 40, 2], v => v + "%"), look("Round corners", "corners", [0, 16, 1], v => v + " px"), look("Space", "density", [-3, 3, 1], v => v < 0 ? "Compact" : v > 0 ? "Wide" : "Normal"))];
  },
  wallpaper(desk) {
    const g = h(`<div class="x-walls" role="radiogroup" aria-label="Wallpaper"></div>`), all = WALLS.filter(w => !w.photo).map(w => { const c = act(h(`<div class="x-wall"><img alt="" draggable="false"><span>${w.name}</span></div>`), w.name, () => setWall(w.id), "radio"); g.append(c); return [c, w]; });
    return [title(() => state.per ? `Wallpaper of ${desk.name(state.cur)}` : "Wallpaper"), card({ el: g, sync() { for (const [c, w] of all) { const o = wallOf() === w, u = thumbUrl(w); c.classList.toggle("picked", o); c.setAttribute("aria-checked", o); if (c.u !== u) c.firstElementChild.src = c.u = u; } } })];
  },
  desktops: desk => [title("Virtual Desktops"), card(every(() => state.walls.map((_, i) => desk.name(i)), (n, i) => radio(n, () => state.cur === i, () => desk.n > 1 ? desk.goto(i) : set({ cur: i }, { smooth: true }))), split(), toggle("A wallpaper for each desktop", () => state.per, v => set({ per: v }, { smooth: true })))],
  animations: () => [title("Animations"), card(range("Speed", [0, 6, 1], () => Math.max(0, SPEED.indexOf(state.speed)), v => set({ speed: SPEED[v] }), v => SPEEDS[v]))],
  // that of the panel
  sound(desk) { const p = desk.panel, now = () => p.sound.dev[p.sound.out][2]; return [title("Sound"), card(range("Volume", [0, 100, 1], () => Math.min(100, now()[0]), v => { now()[0] = v; now()[1] = false; p.status(); }, v => now()[1] ? "Muted" : v + "%"), split(), toggle("Mute", () => now()[1], v => { now()[1] = v; p.status(); }))]; },
};

export default { name: "Example Settings", about: "Change this desktop", icon: "example.settings", cat: "System", cls: "x-app plain settings", w: 740, h: 500, minW: 500, minH: 320, single: true, words: "preferences configure system",
  build(win, page = "appearance", desk) {
    const body = h(`<div class="x-panes"><div class="x-side"></div><i class="x-rule"></i><div class="x-pane"><div class="x-form"></div></div></div>`), [side, , pane] = body.children, form = pane.firstElementChild; let cur, parts = [];
    const rows = PAGES.map(p => row(p.name, p.icon, () => go(p.id))), list = choose(side, rows, i => PAGES[i].id === cur), sync = () => parts.forEach(p => p.sync()); side.append(...rows); win.body.append(body);
    const go = id => { const p = PAGES.find(p => p.id === id); if (!p || id === cur) return; cur = id; list.sync(); win.title(p.name + " — Example Settings"); parts = VIEW[id](desk); form.replaceChildren(...parts.map(p => p.el)); slides(pane); sync(); };
    win.take = go; const off = on(sync); desk.panel?.el.addEventListener("status", sync); win.gone = () => { off(); desk.panel?.el.removeEventListener("status", sync); }; win.focus = () => rows[PAGES.findIndex(p => p.id === cur)].focus({ preventScroll: true }); go(page); base(win, desk);
  } };
