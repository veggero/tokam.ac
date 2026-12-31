// Merkuro: Calendar, Mail and Contacts, three programs that share what they know (merkuro-data.js), on a desktop of their own.
import "./more-icons.js";
import { start as desktop } from "./desk.js";
import { calm } from "./state.js";
import { Calendar } from "./merkuro-calendar.js";
import { Mail } from "./merkuro-mail.js";
import { Contacts } from "./merkuro-contacts.js";
const app = (name, about, icon, Of, w, h) => ({ name: "Merkuro " + name, about, icon: "org.kde.merkuro." + icon, cat: "Office", cls: "x-app merkuro", w, h, minW: 340, minH: 380, single: true, build(win, arg, desk) { const it = win.it = new Of(win, desk); win.take = a => a && setTimeout(() => it.take?.(a)); win.take(arg); } });
export const APPS = { calendar: app("Calendar", "Your events and tasks", "calendar", Calendar, 1264, 760), mail: app("Mail", "Read and write messages", "mail", Mail, 1180, 720), contacts: app("Contact", "The people you know", "contact", Contacts, 1100, 700) };

// all three are open, Calendar is in front. told: (app) when another one comes to the front
export function start(root, told) {
  root.inert = true; root.classList.add("tk"); const desk = desktop(root, { desks: 1, begin: desk => {
    for (const [k, a] of Object.entries(APPS)) Object.defineProperty(desk.apps, k, { value: a }); desk.panel.pinned = ["files", "settings", ...Object.keys(APPS)];
    for (const k of ["contacts", "mail", "calendar"]) { const w = desk.open(k); w.morph.finish(); } const a = desk.area(), by = k => desk.wins.find(w => w.app === k);
    // the one in front in the middle, and of the other two a corner
    if (by("calendar").mode === "normal") { const w = Math.min(a.w - 24, Math.max(1140, Math.round(a.w * .82))), hh = Math.min(a.h - 16, Math.max(700, Math.round(a.h * .88))), sx = Math.min(64, Math.floor((a.w - w - 24) / 2)), sy = Math.min(34, Math.floor((a.h - hh - 16) / 2)); for (const [k, i] of [["calendar", 0], ["mail", 1], ["contacts", -1]]) { const win = by(k); win.w = w; win.h = hh; win.x = a.x + Math.round((a.w - w) / 2) + i * sx; win.y = a.y + Math.round((a.h - hh) / 2) + i * sy; desk.place(win); } root.classList.toggle("covered", by("contacts").x - a.x < 116); } else root.classList.add("covered");
    const all = root.querySelector(".deskicons")?.icons; if (all) { all.down = true; all.at.clear(); all.draw(); } desk.tell(); } });
  if (root.contains(document.activeElement)) document.activeElement.blur(); root.inert = false; root.desk = desk; let was; const say = () => { const k = desk.active?.app; if (k !== was) { was = k; told?.(k); } }; desk.changed.add(say); say(); return desk;
}
