// The project "Slow Radio": the design of a radio app, 2880 × 1800, with its screens, its variables and what its elements do.
// el: { id, kind, name, on: the screen it is on (none: on all of them), p: settings, t: its Transform, f: { setting: formula }, rules, acts }
export const PLACE = () => ({ pos: [0, 0], turn: 0, shear: [0, 0], scale: [1, 1] });
const ACC = "#ff6a5b", BG = "#1a1638", SIDE = "#120f2a", INK = "#ffffff", DIM = "#a9a2d6", TRACK = "#4a4287";
const set = (variable, value) => ({ do: "set", variable, value }), go = screen => ({ do: "goToScreen", screen }), when = (on, acts, o) => ({ on, opt: {}, if: "", acts, ...o }), clicked = (...acts) => when("clicked", acts);
export const box = (w, h, r = 0) => { const k = +(r * .4477).toFixed(3), a = w - r, b = h - r; return r ? `M ${r} 0 L ${a} 0 C ${w - k} 0 ${w} ${k} ${w} ${r} L ${w} ${b} C ${w} ${h - k} ${w - k} ${h} ${a} ${h} L ${r} ${h} C ${k} ${h} 0 ${h - k} 0 ${b} L 0 ${r} C 0 ${k} ${k} 0 ${r} 0 Z` : `M 0 0 L ${w} 0 L ${w} ${h} L 0 ${h} Z`; };
export const UI = { accent: "#2b7fd4", ink: "#1f2328", ground: "#ffffff", radius: 8, size: 16 };
const CLOCK = v => `floor(${v} / 60) + ":" + (${v} % 60 < 10 ? "0" : "") + floor(${v} % 60)`;

// (written at half its size, as it is drawn on a screen of 1440 × 900)
export function FILE() {
  const els = [], n = {}; let on = null;
  const add = (kind, name, x, y, p, more = {}) => { const { scale, ...o } = more; n[kind] = (n[kind] ?? 0) + 1; const e = { id: kind + n[kind], kind, name, on, p, t: { ...PLACE(), pos: [x, y], ...scale && { scale: [scale, scale] } }, f: {}, rules: [], acts: [], ...o }; els.push(e); return e; };
  const shape = (x, y, w, h, r, fill, name, o) => add("path", name, x * 2, y * 2, { fill, path: box(w * 2, h * 2, r * 2) }, o);
  const text = (x, y, s, size, weight = 500, fill = INK, o = {}) => { const { name = s, ...m } = o; return add("text", name, x * 2, y * 2, { fill, text: s, weight, font: size * 2, wrap: Math.floor(s.length * size * 1.5 + 30) }, m); };
  const image = (x, y, w, pw, ph, file, name = file, o = {}) => { const k = w * 2 / pw; return add("image", name, x * 2 - pw * (1 - k) / 2, y * 2 - ph * (1 - k) / 2, { file, w: pw, h: ph }, { scale: k === 1 ? 0 : k, ...o }); };
  const button = (x, y, w, h, label, icon, style, o = {}) => { const { acc = ACC, ink = INK, r = h / 2, fs = 16, ground = BG, name = label, ...m } = o; return add("button", name, x * 2, y * 2, { label, icon, style, enabled: true, size: [w * 2, h * 2], accent: acc, ink, ground, radius: r * 2, font: fs * 2 }, { ...m, f: { ...acc === ACC && { accent: "accent" }, ...m.f } }); };
  const slider = (x, y, w, name, value, max, f, rules) => add("slider", name, x * 2, y * 2, { value, min: 0, max, step: 1, enabled: true, size: [w * 2, 48], accent: ACC, ink: UI.ink, ground: TRACK, font: 16 }, { f: { accent: "accent", ...f }, rules });
  const toggle = clicked(set("playing", "!playing")), icon = { icon: 'playing ? "Pause" : "Play"' }, swell = when("hovered", [{ do: "set", property: "scale", value: "1.05", ease: 150 }]);
  const seek = when("edited", [set("position", "self.value")]), loud = when("edited", [set("volume", "self.value")]), back = clicked(set("position", "max(0, position - 15)")), ahead = clicked(set("position", "min(length, position + 15)"));
  const position = (x, y, w, more = []) => slider(x, y, w, "Position", 108, 252, { value: "position", max: "length" }, [seek, ...more]), save = (x, y) => button(x, y, 130, 54, "Save", "Heart", "Tonal", { acc: INK, fs: 18, f: { label: 'liked ? "Saved" : "Save"', accent: 'liked ? accent : "#ffffff"' }, rules: [clicked(set("liked", "!liked"))] });

  shape(0, 0, 232, 900, 0, SIDE, "Sidebar"); shape(28, 34, 36, 36, 18, ACC, "Logo", { f: { fill: "accent" } }); shape(40, 46, 12, 12, 6, SIDE, "Logo eye"); text(76, 40, "Slow Radio", 21, 700);
  const menu = (y, label, icon, style, o) => button(20, y, 192, 46, label, icon, style, { r: 14, ...o }); menu(112, "Listen", "Home", "Tonal", { ground: SIDE, rules: [clicked(go("Listen"))] }); menu(164, "Search", "Search", "Text", { acc: DIM }); menu(216, "Favorites", "Heart", "Text", { acc: DIM }); menu(268, "Downloads", "Download", "Text", { acc: DIM });
  text(36, 352, "YOUR MIXES", 12, 700, "#6f68a3"); ["Sunday kitchen", "Long drive home", "Rain on the roof", "Deep focus"].forEach((s, i) => text(36, 386 + 38 * i, s, 16, 500, DIM));
  button(1296, 28, 48, 48, "", "Bell", "Tonal", { acc: INK, name: "News" }); button(1360, 28, 48, 48, "", "User", "Tonal", { acc: INK, name: "Profile", rules: [clicked(go("Settings"))] });
  shape(0, 792, 1440, 108, 0, "#241e4d", "Player bar"); image(28, 810, 72, 416, 416, "neon", "Cover, small"); text(118, 822, "Glass Harbor", 17, 700, INK, { name: "Song", f: { text: "song" } }); text(118, 850, "The Night Ferries", 14, 500, DIM);
  button(560, 820, 52, 52, "", "Arrow left", "Text", { acc: INK, name: "Previous", rules: [back] }); button(622, 816, 60, 60, "", "Pause", "Filled", { name: "Play or pause", f: icon, rules: [toggle] }); button(692, 820, 52, 52, "", "Arrow right", "Text", { acc: INK, name: "Next", rules: [ahead] });
  text(792, 838, "1:48", 14, 500, DIM, { name: "Elapsed", f: { text: CLOCK("position") } }); position(838, 835, 300, [when("every", [set("position", "position < length ? position + 1 : 0")], { opt: { seconds: 1 }, if: "playing" })]); text(1152, 838, "4:12", 14, 500, DIM, { name: "Length", f: { text: CLOCK("length") } }); slider(1240, 835, 160, "Volume", 70, 100, { value: "volume" }, [loud]);

  on = "Listen"; image(264, 104, 1144, 2288, 680, "hero", "Hero"); add("field", "Search field", 528, 56, { text: "", hint: "Songs, artists, moods", enabled: true, size: [840, 96], accent: ACC, ink: INK, ground: "#282252", radius: 48, font: 32 }, { f: { accent: "accent" } });
  text(308, 148, "TONIGHT", 14, 700, "#ffd9d2"); text(306, 172, "Neon Drift", 76, 800); text(308, 282, "Synths, warm bass and city lights", 18, 500, "#e6e0ff");
  button(308, 358, 150, 54, "Play", "Play", "Filled", { fs: 18, name: "Play the mix", rules: [clicked(set("playing", "true"), go("Now playing"))] }).id = "playMix"; save(472, 358); text(264, 460, "Made for slow evenings", 22, 700);
  [["rocket", "Paper rocket", "Tin Astronauts"], ["staircase", "Blue staircase", "Marlow Finch"], ["orchard", "Orchard", "Red August"], ["fold", "Fold", "Parallel Rooms"], ["coastline", "Coastline", "Saltwater Club"]].forEach(([f, a, b], k) => { const x = 264 + k * 234; image(x, 500, 208, 416, 416, f, a, { rules: k % 3 ? [swell] : [clicked(go("Album")), swell] }); text(x + 2, 720, a, 17, 700, INK, { name: a + ", title" }); text(x + 2, 746, b, 14, 500, DIM); });

  on = "Album"; image(264, 96, 420, 840, 840, "large", "Neon drift large"); text(264, 540, "Neon Drift", 44, 800); text(266, 600, "The Night Ferries  ·  2026", 17, 500, DIM); button(264, 650, 150, 54, "Play", "Play", "Filled", { fs: 18, rules: [clicked(set("playing", "true"), go("Now playing"))] }); save(428, 650);
  [["Glass Harbor", "4:12"], ["Halogen", "3:38"], ["Last Tram West", "5:01"], ["Copper Rain", "3:55"], ["Paper Moons", "4:27"], ["Low Season", "3:09"], ["Overnight", "6:14"]].forEach(([s, t], k) => { const y = 100 + k * 90, is = `song == "${s}"`, [m, c] = t.split(":"); text(764, y + 25, String(k + 1), 18, 600, DIM, { name: `Number ${k + 1}`, f: { fill: `${is} ? accent : "${DIM}"` } }); text(812, y + 24, s, 19, 600); text(1344, y + 26, t, 16, 500, DIM);
    shape(740, y, 668, 74, 16, "#231d4a", `Row ${k + 1}`, { f: { fill: `${is} ? "#24ffffff" : "#0effffff"` }, rules: [clicked(set("song", `"${s}"`), set("length", String(m * 60 + +c)), set("position", "0"), set("playing", "true"))] }); });

  on = "Now playing"; shape(0, 0, 1440, 900, 0, "#2b1b63", "Now playing page"); image(180, 150, 560, 840, 840, "large", "Neon drift large"); button(40, 36, 120, 48, "Back", "Arrow left", "Tonal", { acc: INK, rules: [clicked(go("Listen"))] });
  text(820, 250, "NOW PLAYING", 15, 700, "#ffb3a8"); text(818, 282, "Glass Harbor", 64, 800, INK, { name: "Song", f: { text: "song" } }); text(820, 370, "The Night Ferries", 24, 500, DIM); position(820, 450, 460); text(820, 484, "1:48", 15, 500, DIM, { name: "Elapsed", f: { text: CLOCK("position") } }); text(1248, 484, "4:12", 15, 500, DIM, { name: "Length", f: { text: CLOCK("length") } });
  button(890, 550, 64, 64, "", "Arrow left", "Text", { acc: INK, name: "Previous", rules: [back] }); button(1002, 538, 88, 88, "", "Pause", "Filled", { name: "Play or pause", f: icon, rules: [toggle] }); button(1138, 550, 64, 64, "", "Arrow right", "Text", { acc: INK, name: "Next", rules: [ahead] });

  on = "Settings"; text(264, 60, "Settings", 44, 800); [["Fade between songs", true], ["Same loudness for every song", true], ["Download on Wi-Fi only", false], ["Sleep timer at midnight", true]].forEach(([label, checked], k) => { const y = 150 + 90 * k; shape(264, y, 800, 76, 18, "#231d4a", "Row"); add("toggle", label, 580, (y + 18) * 2, { label, checked, style: "Switch", enabled: true, size: [1500, 80], accent: ACC, ink: INK, ground: TRACK, radius: 8, font: 36 }, { f: { accent: "accent" } }); });
  text(264, 540, "Volume", 18, 600); slider(264, 576, 800, "Volume", 70, 100, { value: "volume" }, [loud]);
  // (rules that are the same were written once)
  return { page: { id: "canvas", kind: "canvas", p: { size: [2880, 1800], fill: BG }, f: {}, rules: [], acts: [] }, screens: ["Listen", "Album", "Now playing", "Settings"], els: structuredClone(els).map(e => (e.rules = JSON.parse(JSON.stringify(e.rules)), e)),
    vars: [["playing", "bool", true], ["accent", "color", ACC], ["volume", "number", 70], ["liked", "bool", false], ["song", "text", "Glass Harbor"], ["length", "number", 252], ["position", "number", 108]].map(([name, type, value]) => ({ name, type, value })) };
}
