// The redesigned widgets, on a desktop with nothing else on it: at the sizes they have there, 16 px apart on Plasma's grid,
// and working. What the page around them does (wallpaper, scheme, frost) they follow as every desktop on it does.
import { MAP, SVG } from "./icons.js";
import * as MORE from "./widgets-icons.js";
import { state, on, wallOf, wallUrl, midUrl, calm } from "./state.js";
import { h, icon, act, keys, glaze, slider } from "./kit.js";
import { tool, says, whole } from "./app.js";
import { calendar, kickoff, level } from "./popups.js";
import { tray, hours } from "./tray.js";
import { Desk } from "./wm.js";
import { Panel } from "./panel.js";
import { bake } from "./frost.js";
for (const [n, all] of Object.entries(MORE.MAP)) for (const [z, i] of Object.entries(all)) if (MAP[n]?.[z] === undefined) { const s = MORE.SVG[i]; let k = SVG.lastIndexOf(s); if (k < 0) k = SVG.push(s) - 1; (MAP[n] ??= {})[z] = k; }

// where each is, by the room there is: [x, y, width, height]. `air` is around them. Which of these it is, and about how high, the CSS says
const SETS = {
  four: { size: [1584, 880], air: 88, at: { schede: [0, 0, 640, 512], tray: [656, 0, 408, 512], media: [1080, 0, 504, 192], puzzle: [1080, 208, 312, 304], clock: [1408, 208, 176, 176], binary: [1408, 400, 176, 112], calendar: [0, 528, 352, 352], weather: [368, 528, 304, 192], cpu: [368, 736, 304, 144], net: [688, 528, 400, 192], battery: [688, 736, 400, 144], volume: [1104, 528, 480, 144], notes: [1104, 688, 208, 192], photo: [1328, 688, 256, 192] } },
  three: { size: [1168, 880], air: 72, at: { schede: [0, 0, 744, 512], tray: [760, 0, 408, 512], calendar: [0, 528, 352, 352], weather: [368, 528, 304, 192], cpu: [368, 736, 304, 144], media: [688, 528, 480, 192], volume: [688, 736, 304, 144], binary: [1008, 736, 160, 144] } },
  narrow: { size: [864, 1040], air: 64, at: { tray: [0, 0, 408, 512], media: [424, 0, 440, 192], puzzle: [424, 208, 264, 304], photo: [704, 208, 160, 304], schede: [0, 528, 640, 512], clock: [656, 528, 208, 208], notes: [656, 752, 208, 288] } },
  two: { size: [672, 1408], air: 40, at: { schede: [0, 0, 672, 512], tray: [0, 528, 408, 512], puzzle: [424, 528, 248, 304], notes: [424, 848, 248, 192], calendar: [0, 1056, 352, 352], weather: [368, 1056, 304, 192], cpu: [368, 1264, 304, 144] } },
  one: { size: [352, 1824], air: 19, at: { schede: [0, 0, 352, 512], tray: [0, 528, 352, 512], media: [0, 1056, 352, 192], weather: [0, 1264, 352, 192], calendar: [0, 1472, 352, 352] } },
};
let FW = 1920, FH = 1200;   // the screen that the wallpaper fills, of which this is the middle

const card = (cls, ...x) => { const e = h(`<div class="p-popup p-surface pp sf wg wg-${cls}"><div class="fr"><i></i></div></div>`); e.append(...x.flat().map(x => typeof x === "string" ? h(x) : x)); return e; };
// one that nothing is seen through
const solid = (...a) => { const e = card(...a); e.classList.remove("sf"); return e; };
const title = t => `<b class="t">${t}</b>`, pairs = l => `<dl>${l.map(([k, v]) => `<div><dt>${k}</dt><dd>${v}</dd></div>`).join("")}</dl>`, two = n => String(n).padStart(2, "0");
// f(now) every `ms` while the widgets are seen; soft: only for those who like things to move
const beats = [], every = (ms, f, soft) => beats.push({ ms, f, soft, next: 0 });

// ---- the launcher and the system tray are those of the desktops, on a panel and a desktop that are not there
const APPS = Object.fromEntries([["dolphin", "Dolphin", "Files and folders", "org.kde.dolphin", "System"], ["konsole", "Konsole", "Terminal", "utilities-terminal", "System"], ["settings", "System Settings", "Change this computer", "systemsettings", "System"], ["discover", "Discover", "Software", "plasmadiscover", "System"], ["monitor", "System Monitor", "Memory and processes", "utilities-system-monitor", "System"], ["studio", "Plasma Studio", "Video, images and vector graphics", "love.nicco.plasmastudio", "Graphics"], ["gwenview", "Gwenview", "Pictures", "org.kde.gwenview", "Graphics"], ["elisa", "Elisa", "Music", "elisa", "AudioVideo"], ["okular", "Okular", "Documents", "okular", "Office"], ["writer", "Writer", "Text documents", "x-office-document", "Office"], ["calc", "Calc", "Spreadsheets", "x-office-spreadsheet", "Office"], ["impress", "Impress", "Presentations", "x-office-presentation", "Office"], ["kate", "Kate", "Texts and code", "kate", "Utilities"], ["kcalc", "KCalc", "Calculator", "accessories-calculator", "Utilities"], ["spectacle", "Spectacle", "Screenshots", "spectacle", "Utilities"], ["ark", "Ark", "Archives", "org.kde.ark", "Utilities"]].map(([id, name, about, icon, cat]) => [id, { name, about, icon, cat }]));
const nothing = () => {}, home = { made: null, get() { return this.made ??= (() => { const st = h("<div></div>"), layer = c => { const e = h(`<div class="${c}"></div>`); st.append(e); return e; }, desk = Object.assign(Object.create(Desk.prototype), { root: st, wins: [], vds: [], apps: APPS, below: layer("below"), over: layer("over"), open: nothing, openFile: nothing, refocus: nothing, area() { return { x: 0, y: 0, w: this.W, h: this.H }; } }), P = Object.assign(Object.create(Panel.prototype), { desk, status: nothing, draw: nothing, lit: nothing, note: nothing, leave: nothing, close: nothing });
  document.addEventListener("pointerdown", e => { if (desk.menus?.length && !e.target.closest?.(".k-menu")) desk.closeMenus(); }, true); P.fresh(["dolphin", "studio"]); P.favs = ["dolphin", "studio", "writer", "gwenview", "discover", "settings", "konsole", "elisa", "calc", "okular"]; P.clips = ["Dinner on Friday at 8", "nora.vale@example.org", "Via Garibaldi 14, Turin", "https://kde.org/plasma-desktop/", "+39 011 555 0142"]; const now = Date.now(); P.unread = 2; P.notes = [{ app: "Weather Report", icon: "weather-showers-scattered-symbolic", title: "Rain tonight", text: "From 9 PM until midnight in Turin", at: now - 4 * 6e4 }, { app: "Disks & Devices", icon: "media-flash-sd-mmc-symbolic", title: "Holiday Photos is connected", text: "18.4 GiB free of 59.5 GiB", at: now - 35 * 6e4 }];
  P.pops = new Set(); P.popup = { get at() { return P.tray2?.at; }, redraw: () => P.pops.forEach(p => p.redraw?.()) }; return P; })(); } };
const applet = (make, name, o = {}) => { const P = home.get(), el = card(name), p = { el, widget: true, ...o }; P.pops.add(p); if (o.at) P.tray2 = p; make(P, p); el.tabIndex = -1; return el; };

const WIDGETS = {
  schede: () => applet(kickoff, "schede"),
  tray: () => applet(tray, "tray", { at: "hidden", all: true }),
  weather() {
    const all = hours(5); return card("weather", title("Turin"), `<div class="now">${icon(all[0].icon, 32)}<span class="deg">${all[0].t}°</span><p><b>Partly Cloudy</b><span>Feels like 10°</span></p></div>`, `<div class="hours">${all.map(c => `<div><span>${c.says}</span>${icon(c.icon, 22)}<b>${c.t}°</b></div>`).join("")}</div>`);
  },
  // (the same volume and the same music as in the system tray)
  volume() {
    const P = home.get(), s = P.sound, all = [["Speakers", "audio-volume-", s.dev.speakers[2]], ["Microphone", "microphone-sensitivity-", s.mic]].map(([n, i, d]) => { const e = h(`<div class="dev2"><span>${n}</span><k-icon size="22"></k-icon><div class="x-slider"></div><b></b></div>`), bar = slider(e.children[2], { value: d[0], label: `Volume of the ${n.toLowerCase()}`, input: v => { d[0] = v; d[1] = false; P.popup.redraw(); }, format: v => v + "%" }); e.put = () => { e.lastElementChild.textContent = d[0] + "%"; e.children[1].setAttribute("name", `${i}${level(d)}-symbolic`); bar.set(d[0], Math.max(100, d[0])); }; return e; }), draw = () => all.forEach(e => e.put()); draw(); P.pops.add({ redraw: draw }); P.status = draw; return card("volume", all);
  },
  cpu() {
    const e = card("cpu", title("Total CPU Use"), `<svg viewBox="0 0 92 92"><circle cx="46" cy="46" r="43"/><circle cx="46" cy="46" r="43" pathLength="100"/></svg>`, `<b class="big"></b>`, pairs([["Usage", ""], ["CPUs", 1], ["Logical Cores", 16]])); let v = 38.4;
    const show = () => { e.querySelector("circle + circle").style.strokeDasharray = `${v} 100`; e.querySelector(".big").textContent = Math.round(v) + "%"; e.querySelector("dd").textContent = v.toFixed(1) + "%"; }; show();
    every(2000, () => { v = Math.min(72, Math.max(16, v + (Math.random() - .5) * 22 + (40 - v) * .2)); show(); }, true); return e;
  },
  calendar() { const el = card("cal"); calendar(null, { el, widget: true }); return el; },
  battery: () => card("battery", title("Power &amp; Battery"), icon("battery-080-symbolic", 22), `<div class="lvl"><span>Battery</span><b>78%</b></div>`, `<i class="bar3"></i>`, `<small>Discharging</small>`, pairs([["Remaining Time", "4:53"], ["Battery Health", "94%"]])),
  media() {
    const s = home.get().song, e = card("media", `<div class="art"></div>`, `<b class="song"></b>`, `<span class="by"></span>`, `<div class="seek"><span></span><div class="x-slider"></div><span></span></div>`, `<div class="ctl"></div>`), [a, bar, b] = e.querySelector(".seek").children, line = slider(bar, { value: 0, max: s.song.long, label: "Position", input: v => s.seek(v), format: s.text });
    const tick = () => { const t = Math.floor(s.at); a.textContent = s.text(t); b.textContent = "−" + s.text(s.song.long - t); if (!bar.dragging) line.set(t, s.song.long); }, play = act(h(`<span class="play lit">${icon("media-playback-pause", 16)}</span>`), "Pause", () => s.flip());
    const draw = () => { const { name, by, album, art } = s.song; e.querySelector(".art").style.backgroundImage = art; e.querySelector(".song").textContent = name; e.querySelector(".by").textContent = `${by} · ${album}`; play.firstElementChild.setAttribute("name", s.plays ? "media-playback-pause" : "media-playback-start"); play.setAttribute("aria-label", s.plays ? "Pause" : "Play"); tick(); };
    const flip = (n, l) => { const t = tool(n, l, () => t.setAttribute("aria-pressed", t.classList.toggle("checked"))); return t; };
    e.querySelector(".ctl").append(flip("media-playlist-shuffle", "Shuffle"), tool("media-skip-backward", "Previous Track", () => s.skip(-1)), play, tool("media-skip-forward", "Next Track", () => s.skip(1)), flip("media-playlist-repeat", "Repeat")); draw(); s.on(draw); every(1000, tick); return e;
  },
  puzzle() {
    const e = card("puzzle", `<div class="board"></div>`, `<div class="foot3"><span></span></div>`), board = e.querySelector(".board"), said = e.querySelector(".foot3 > span"), N = 4; let cells, gap, time = 0, moves = 0;
    const tiles = Array.from({ length: 15 }, (_, i) => act(h(`<span class="tile lit" style="--px:${i % N};--py:${i >> 2}"><b>${i + 1}</b></span>`), "Tile " + (i + 1), () => push(i))); board.append(...tiles);
    const near = i => (Math.abs(i - gap) === 1 && i >> 2 === gap >> 2) || Math.abs(i - gap) === N, put = () => cells.forEach((t, i) => { if (t < 0) return; tiles[t].style.setProperty("--cx", i % N); tiles[t].style.setProperty("--cy", i >> 2); }), say = () => { said.textContent = `Time: ${Math.floor(time / 60)}:${two(time % 60)}\u2002\u2006Moves: ${moves}`; };
    const swap = i => { cells[gap] = cells[i]; cells[i] = -1; gap = i; }, done = () => cells.every((t, i) => t === i || t < 0 && i === 15);
    // as in the real one, all between the tile and the gap move with it
    const push = t => { const i = cells.indexOf(t), row = i >> 2 === gap >> 2, col = i % N === gap % N; if (!row && !col) return; const d = row ? Math.sign(i - gap) : Math.sign(i - gap) * N; while (gap !== i) { swap(gap + d); moves++; } put(); say(); };
    // (always one that can be solved: it is made from the whole picture, by moving tiles)
    const mix = (n, rnd) => { cells = [...tiles.keys(), -1]; gap = 15; for (let last = -1; n--;) { const all = [...cells.keys()].filter(i => near(i) && i !== last), i = all[Math.floor(rnd() * all.length)]; last = gap; swap(i); } time = moves = 0; put(); say(); };
    let seed = 11; mix(26, () => (seed = seed * 16807 % 2147483647) / 2147483647); e.querySelector(".foot3").append(tool("media-playlist-shuffle", "Shuffle", () => mix(200, Math.random)));
    every(1000, () => { if (moves && !done()) { time++; say(); } }); return e;
  },
  clock() {
    const e = card("clock", `<svg viewBox="-88 -88 176 176">${Array.from({ length: 60 }, (_, i) => `<path class="m" d="M0 -80V${i % 5 ? -75.2 : -72.4}" transform="rotate(${i * 6})"${i % 5 ? "" : ` stroke-width="1.6"`}/>`).join("")}${[[12, 0, -59], [3, 60, 0], [6, 0, 60], [9, -60, 0]].map(([n, x, y]) => `<text x="${x}" y="${y + 5.7}">${n}</text>`).join("")}<path class="hour" d="M0 0V-38.6"/><path class="min" d="M0 0V-63"/><circle r="3.3"/></svg>`); let was = -1;
    e.setAttribute("role", "img"); e.setAttribute("aria-label", "Analog clock");
    every(1000, now => { const m = now.getHours() * 60 + now.getMinutes(); if (m === was) return; was = m; e.querySelector(".hour").setAttribute("transform", `rotate(${m / 2 % 360})`); e.querySelector(".min").setAttribute("transform", `rotate(${m % 60 * 6})`); }); return e;
  },
  binary() {
    // hours, minutes and seconds, each digit from its 8 down to its 1
    const e = card("binary", `<svg viewBox="0 0 142 82">${[0, 1, 2, 3, 4, 5].map(x => [0, 1, 2, 3].map(y => `<circle cx="${8 + 22 * x + 8 * (x >> 1)}" cy="${8 + 22 * y}" r="8"/>`).join("")).join("")}</svg>`), all = e.querySelectorAll("circle"); e.setAttribute("role", "img"); e.setAttribute("aria-label", "Binary clock");
    every(1000, now => [now.getHours(), now.getMinutes(), now.getSeconds()].map(two).join("").split("").forEach((d, x) => { for (let y = 0; y < 4; y++) all[x * 4 + y].classList.toggle("lit3", !!(+d & 8 >> y)); })); return e;
  },
  net() {
    const N = 121, W = 316.7, rnd = Math.random, unit = v => `${v.toFixed(1)}\u2009KiB/s`, e = card("net", title("Network Speed"), `<svg viewBox="0 0 317 114"><path class="grid" d="M0 49.5H317"/><path class="fill"/><path class="up"/><path class="down"/></svg>`, `<span class="unit">500\u2009KiB/s</span>`, `<div class="key3"><i></i><span>Download</span><b></b><i></i><span>Upload</span><b></b></div>`), [fill, up, down] = ["fill", "up", "down"].map(c => e.querySelector("." + c)), said = e.querySelectorAll(".key3 b");
    // now and then something is loaded, for a while
    const line = (big, often) => { let left = 0, top = 0, v = 0; return () => { if (left-- <= 0 && rnd() < often) { left = rnd() * 5; top = big * (.3 + .7 * rnd()); } return v = left > 0 ? top * (.35 + .65 * rnd()) : v * .2 + rnd() * 12; }; }, D = line(820, .06), U = line(420, .04), d = Array.from({ length: N }, D), u = Array.from({ length: N }, U);
    const path = l => l.map((v, i) => `${i ? "L" : "M"}${(i * W / (N - 1)).toFixed(1)} ${(113 - v * .127).toFixed(1)}`).join(""), show = () => { const p = path(d); fill.setAttribute("d", p + `L${W} 113L0 113Z`); down.setAttribute("d", p); up.setAttribute("d", path(u)); said[0].textContent = unit(d.at(-1)); said[1].textContent = unit(u.at(-1)); }; show();
    every(1000, () => { d.shift(); d.push(D()); u.shift(); u.push(U()); show(); }, true); return e;
  },
  notes: () => solid("notes", `<div><b>This week</b><ul><li><s>Water the plants</s></li><li>Book train tickets</li><li>Call the dentist</li></ul></div>`),
  photo: () => { const e = solid("photo"); e.setAttribute("role", "img"); e.setAttribute("aria-label", "A picture in a frame"); return e; },
};

// one of them alone, for a picture
export const widget = n => { const i = beats.length, e = WIDGETS[n](); beats.slice(i).forEach(b => b.f(new Date())); return e; };

export function widgets(host) {
  const P = home.get(), { desk } = P, st = desk.root, made = {}, paper = h(`<i class="paper"></i>`); st.className = "tk scene wgs"; st.prepend(paper); let set, W, key = ""; host.append(st);
  const fit = () => {
    const w = host.clientWidth; if (!w || w === W) return; W = w; set = SETS[getComputedStyle(host).getPropertyValue("--set").trim()] ?? SETS.three;
    // at their own size wherever that nearly fits, on whole pixels of the screen, and as far from the top as from the sides
    const px = v => Math.round(v * devicePixelRatio) / devicePixelRatio, [sw, sh] = set.size, k0 = set === SETS.one && w > 480 ? 480 / 390 : w / (sw + 2 * set.air), k = k0 > .96 && k0 < 1.06 && w - sw >= 32 ? 1 : k0, side = px((w - sw * k) / 2), top = Math.min(side, px(set.air * k * 1.2)), hh = px(sh * k + 2 * top), x0 = side / k, y0 = top / k; FH = Math.max(1200, Math.ceil(hh / k / 100) * 100); FW = FH * 1.6; st.style.setProperty("--fw", FW + "px"); st.style.setProperty("--fh", FH + "px"); const ox = (w / k - FW) / 2, oy = (hh / k - FH) / 2; host.style.height = hh + "px"; host.style.aspectRatio = "auto";
    Object.assign(st.style, { width: w / k + "px", height: hh / k + "px", transform: k === 1 ? "" : `scale(${k})` }); st.style.setProperty("--ox", ox + "px"); st.style.setProperty("--oy", oy + "px");
    for (const n of new Set([...Object.keys(set.at), ...Object.keys(made)])) { const at = set.at[n]; if (at && !made[n]) made[n] = WIDGETS[n](); const e = made[n]; e.under ??= h(`<i class="under ${n === "clock" ? "round" : ""}"></i>`); if (!at) { e.remove(); e.under.remove(); continue; } const [x, y, ww, wh] = at; for (const o of [e, e.under]) Object.assign(o.style, { left: x0 + x + "px", top: y0 + y + "px", width: ww + "px", height: wh + "px" }); paper.after(e.under); e.querySelector(".fr > i").style.transform = `translate(${ox - x0 - x}px,${oy - y0 - y}px)`; desk.below.before(e); }
    whole(st); beat(); frost();
  };
  const frost = () => { const u = wallUrl(wallOf()), k = u + state.scheme + state.transparency + FH; st.style.setProperty("--wall", `url(${u})`); if (k === key) return; key = k; bake(paper, midUrl(wallOf()), FW, FH, getComputedStyle(st).getPropertyValue("--tk-b-filter").trim()).then(d => { if (key === k) st.style.setProperty("--fr", `url("${d}")`); }, () => {}); };
  // one clock for all of them, that only goes while they are seen
  let timer = 0; const beat = () => { const now = new Date(), t = performance.now(); for (const b of beats) if (t >= b.next && !(b.soft && calm())) { b.f(now); b.next = t + b.ms - 100; } };
  const go = () => { beat(); timer = setTimeout(go, 1010 - Date.now() % 1000); };
  new IntersectionObserver(es => { clearTimeout(timer); if (es.at(-1).isIntersecting) go(); }).observe(host);
  fit(); on(frost); desk.light = glaze(st); keys(st); desk.tip = says(st, desk); new ResizeObserver(fit).observe(host);
}
