// The office suite: Writer, Calc and Impress. Each is loaded when its window opens; what they share is in office-shell.js. In
// its section one of them is there at a time.
import { MAP, SVG } from "./icons.js";
import * as ICONS from "./office-icons.js";
for (const [n, all] of Object.entries(ICONS.MAP)) for (const [z, i] of Object.entries(all)) if (MAP[n]?.[z] === undefined) { const s = ICONS.SVG[i]; let k = SVG.lastIndexOf(s); if (k < 0) k = SVG.push(s) - 1; (MAP[n] ??= {})[z] = k; }
import { start as desktop } from "./desk.js";
const fresh = f => () => f(), S = {
  writer: { name: "Writer", about: "Text documents", icon: "x-office-document", fresh: "Text Document", load: () => Promise.all([import("./office-writer.js"), import("./office-writer-doc.js")]).then(([a, d]) => [a.Writer, [["Library Report", fresh(d.REPORT)], ["Letter to Readers", fresh(d.LETTER)]]]) },
  calc: { name: "Calc", about: "Spreadsheets", icon: "x-office-spreadsheet", fresh: "Spreadsheet", load: () => Promise.all([import("./office-calc.js"), import("./office-calc-doc.js")]).then(([a, d]) => [a.Calc, [["Library Budget", fresh(d.BOOK)], ["Opening Hours", fresh(d.HOURS)]]]) },
  impress: { name: "Impress", about: "Presentations", icon: "x-office-presentation", fresh: "Presentation", load: () => Promise.all([import("./office-impress.js"), import("./office-impress-deck.js")]).then(([a, d]) => [a.Impress, [["Council Presentation", fresh(d.DECK)], ["Summer Reading", fresh(d.TALK)]]]) },
};
const suite = desk => Object.entries(S).map(([id, a]) => ({ ...a, get docs() { return a.docs ?? []; }, go: i => { const w = desk.open(id); (w.ready ?? Promise.resolve()).then(() => w.office?.show(i)); } }));
export const load = id => S[id].got ??= S[id].load().then(([C, docs]) => { S[id].C = C; S[id].docs = docs.map(([title, s]) => ({ title, s })); });
export const APPS = Object.fromEntries(Object.entries(S).map(([id, a]) => [id, { name: a.name, about: a.about, icon: a.icon, cat: "Office", cls: "x-app office", w: 1264, h: 760, minW: 360, minH: 420, single: true, build(win, _, desk) { const make = () => { if (!win.box.isConnected) return; const o = win.office = new a.C(win, desk, suite(desk), a), gone = win.gone; win.gone = () => { o.settle?.(); Object.assign(o.doc, { s: o.snap(), back: o.back, ahead: o.ahead }); gone(); }; }; a.C ? make() : win.ready = load(id).then(make); } }]));
const NAMES = Object.keys(S);
// a desktop with one of them on it. Until somebody comes in, nothing of it takes the keyboard. tell: which one is there now
export async function start(root, tell) {
  await load("writer"); root.inert = true; root.classList.add("tk"); const size = (desk, w) => { const a = desk.area(); w.morph.finish(); if (w.mode !== "normal") return; w.w = Math.round(Math.min(a.w - 24, Math.max(1440, a.w * .84))); w.h = Math.round(Math.min(a.h - 16, Math.max(932, a.h * .9))); w.x = a.x + Math.round((a.w - w.w) / 2); w.y = a.y + Math.round((a.h - w.h) / 2); desk.place(w); };
  const desk = desktop(root, { desks: 1, begin: desk => { for (const id of NAMES) Object.defineProperty(desk.apps, id, { value: APPS[id], enumerable: true }); desk.panel.pinned = ["files", ...NAMES]; const w = desk.open("writer"); size(desk, w); root.classList.toggle("covered", w.x - desk.area().x < 116); const all = root.querySelector(".deskicons")?.icons; if (all) { all.down = true; all.at.clear(); all.draw(); } desk.tell(); } });
  let now = "writer"; const id = w => NAMES.includes(w?.app) && w.app, hide = (w, off) => { w.morph.finish(); w.min = w.el.inert = off; w.under.style.visibility = w.el.style.visibility = off ? "hidden" : ""; };
  // each is where the one before was, and they are all made while nobody does anything
  desk.go = n => { let w = desk.wins.find(w => id(w) === n); if (!w) { w = desk.open(n); size(desk, w); } else if (w.min) hide(w, false); for (const o of desk.wins) if (o !== w && id(o) && !o.min) hide(o, true); desk.activate(w); desk.tune(); desk.tell(); return w; };
  const ahead = async () => { for (const n of NAMES) { await load(n); await new Promise(r => (window.requestIdleCallback ?? setTimeout)(r)); if (desk.wins.some(w => id(w) === n)) continue; const was = desk.active; desk.hush = true; const w = desk.open(n); size(desk, w); w.focus = w.focus && (f => () => desk.active === w && f())(w.focus); hide(w, true); desk.hush = false; desk.activate(was, false); desk.tune(); desk.tell(); } };
  const one = () => { const w = desk.active, n = id(w); if (!n || n === now && desk.wins.every(o => o === w || !id(o) || o.min)) return; now = n; for (const o of desk.wins) if (o !== w && id(o) && !o.min) desk.minimize(o); tell?.(n); }; desk.changed.add(() => queueMicrotask(one));   // (a window that opens is active a moment after it is there)
  if (root.contains(document.activeElement)) document.activeElement.blur(); root.inert = false; root.desk = desk; ahead(); return desk;
}
