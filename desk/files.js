// A small home folder, kept in memory. Changes are heard by every view; undo takes back the last one.
import { WALLS, thumbUrl } from "./state.js";
const heard = new Set(); export const listen = f => { heard.add(f); return () => heard.delete(f); };
export const tell = () => heard.forEach(f => f());
const now = Date.now(), H = 36e5, D = 24 * H;
class Node {
  constructor(name, o = {}) { this.name = name; const ago = o.ago ?? 40 * D, day = new Date(now - ago); if (ago >= D) { const k = [...name].reduce((a, c) => a + c.charCodeAt(0), 0); day.setHours(9 + k % 12, k * 7 % 60); } this.time = +day; this.kids = o.kids ?? null; this.kids?.forEach(k => k.up = this); this.text = o.text; this.wall = o.wall; this.look = o.look; this.size = o.size; }
  icon() { return this.look ?? (this.kids ? "folder" : this.wall ? "image-x-generic" : "text-plain"); }
  get bytes() { return this.text !== undefined ? new Blob([this.text]).size : this.size ?? 0; }
  get type() { return this.kids ? 0 : 1; }
  get path() { return this === root ? "" : this.up === root || !this.up ? "/" + this.name : this.up.path + "/" + this.name; }
}
const f = (name, look, kids = [], ago) => new Node(name, { look, kids, ago }), t = (name, text, ago) => new Node(name, { text, ago }), p = (id, name, size, ago) => new Node(name, { wall: id, size, ago });
let root, trash; const undo = [];
export function build() {
  undo.length = 0; trash = new Node("Trash", { kids: [], look: "user-trash" });
  root = new Node("Home", { look: "user-home", kids: [
    f("Desktop", "user-desktop", [p("mountain", "Ridge.png", 545343, 3 * D), t("Shopping.txt", "Bread\nCoffee\nLemons\nOlive oil\nPrinter paper\n", 5 * H)], 5 * H),
    f("Documents", "folder-documents", [f("Letters", null, [t("Landlord.txt", "Dear Mr Rossi,\n\nthe kitchen window doesn't close since Tuesday.\nCould somebody have a look at it this week?\n\nThank you,\nNora Vale\n", 12 * D)], 12 * D), f("Recipes", null, [t("Focaccia.txt", "Flour 500 g\nWater 400 g\nYeast 5 g\nSalt 10 g\n\nMix, rest 12 hours, fold twice.\n220 °C for 22 minutes.\n", 60 * D), t("Pesto.txt", "Basil, two bunches\nPine nuts 30 g\nParmesan 60 g\nHalf a clove of garlic\nOlive oil\n", 72 * D)], 60 * D), t("Trip to Genoa.txt", "Train at 8:12, platform 4.\n\nSaturday\n  Aquarium\n  Lunch near the harbour\n\nSunday\n  Boccadasse\n  Train back at 18:40\n", D), t("Message to Marta.txt", "Hi Marta,\n\nthe flat is easy to find,\nhere is the address:\n\n\nSee you there!\nNora\n", 7 * H), t("Notes.txt", "Call Marta about the keys.\nReturn the library books by Friday.\n", 2 * D)], D),
    f("Downloads", "folder-download", [p("flow", "Hexagons.png", 865497, 6 * D), t("Read me.txt", "Move what you want to keep out of this folder.\n", 9 * D)], 6 * D),
    f("Music", "folder-music"), f("Pictures", "folder-pictures", [["next", "Fireworks", 826522], ["mountain", "Mountain", 545343], ["scarlettree", "Scarlet tree", 1224091], ["path", "Forest path", 3604067], ["nuvole", "Clouds", 594596], ["milkyway", "Milky Way", 1288910], ["onestandsout", "One stands out", 3437981], ["kay", "Kay", 1446384]].map(([id, n, size], i) => p(id, n + ".png", size, (i + 8) * D)), 8 * D),
    f("Videos", "folder-videos") ] });
}
build();
export const reset = () => { build(); tell(); };
export const PLACES = [["Home", "user-home", ""], ["Desktop", "user-desktop", "/Desktop"], ["Documents", "folder-documents", "/Documents"], ["Downloads", "folder-download", "/Downloads"], ["Music", "folder-music", "/Music"], ["Pictures", "folder-pictures", "/Pictures"], ["Videos", "folder-videos", "/Videos"], ["Trash", "user-trash", "trash:"]];
export const bin = () => trash; const held = n => { while (n?.up) n = n.up; return n === root; };
// where a folder is now, after it or one around it was renamed or moved; the nearest that is left if it is gone
export function follow(n, path) { if (n === trash) return "trash:"; if (held(n)) return n.path; while (path && !node(path)) path = path.replace(/\/[^/]*$/, ""); return path; }
export const inside = n => n.kids.flatMap(k => k.kids ? [k, ...inside(k)] : [k]);
export function node(path) { if (path === "trash:") return trash; let n = root; for (const s of (path ?? "").split("/").filter(Boolean)) n = n?.kids?.find(k => k.name === s); return n; }
const free = (dir, name, but) => { const m = /^(.*?)(\.[^.]*)?$/.exec(name); let n = name, i = 1; while (dir.kids.some(k => k !== but && k.name === n)) n = `${m[1]} (${i++})${m[2] ?? ""}`; return n; };
const step = (label, f, still = () => true) => { undo.push([label, f, still]); if (undo.length > 30) undo.shift(); tell(); };
// a step whose files are gone for good can't be taken back
export const canUndo = () => { while (undo.length && !undo.at(-1)[2]()) undo.pop(); return undo.at(-1)?.[0]; }; export const undoLast = () => { canUndo(); undo.pop()?.[1](); tell(); };
const cut = n => { n.up.kids = n.up.kids.filter(k => k !== n); };
export function create(dir, name, text) { const n = new Node(free(dir, name), text === undefined ? { kids: [], ago: 0 } : { text, ago: 0 }); n.time = Date.now(); n.up = dir; dir.kids.push(n); step(n.kids ? "Create Folder" : "Create File", () => cut(n)); return n; }
export function rename(n, name) { name = name.trim(); if (!name || name === n.name || name.includes("/")) return; const old = n.name; n.name = free(n.up, name, n); step("Rename", () => { n.name = old; }); }
export function toTrash(list) { const from = list.map(n => [n, n.up]); for (const n of list) { cut(n); n.from = n.up; n.up = trash; trash.kids.push(n); } const there = () => from.filter(([n]) => n.up === trash && trash.kids.includes(n)); step("Move to Trash", () => there().forEach(([n, up]) => { cut(n); n.up = up; up.kids.push(n); }), () => there().length); }
export function restore(list) { for (const n of list) { cut(n); n.up = held(n.from) ? n.from : root; n.name = free(n.up, n.name); n.up.kids.push(n); } tell(); }
export function empty(list = trash.kids) { trash.kids = trash.kids.filter(k => !list.includes(k)); tell(); }
export function duplicate(list, dir) { const made = list.map(n => { const c = copy(n); c.name = free(dir, n.name); c.up = dir; dir.kids.push(c); return c; }); step("Paste", () => made.forEach(cut)); return made; }
export function move(list, dir) { const from = []; for (const n of list) { let u = dir; while (u && u !== n) u = u.up; if (u === n || n.up === dir) continue; from.push([n, n.up, n.name]); cut(n); n.up = dir; n.name = free(dir, n.name, n); dir.kids.push(n); } if (from.length) step("Move", () => from.forEach(([n, up, nm]) => { cut(n); n.up = up; n.name = nm; up.kids.push(n); })); }
const copy = n => { const c = new Node(n.name, { text: n.text, wall: n.wall, look: /^user|^folder-/.test(n.look) ? null : n.look, size: n.size, kids: n.kids?.map(copy) }); c.time = n.time; return c; };
export function write(n, text) { n.text = text; n.time = Date.now(); tell(); }
export const size = n => n.kids ? `${n.kids.length} item${n.kids.length === 1 ? "" : "s"}` : n.bytes < 1000 ? `${n.bytes} B` : n.bytes < 1024 * 1000 ? `${(n.bytes / 1024).toFixed(1)} KiB` : `${(n.bytes / 1048576).toFixed(1)} MiB`;
export const when = n => { const d = new Date(n.time), day = new Date(); day.setHours(0, 0, 0, 0); return d >= day ? d.toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit" }) : d >= day - D ? "Yesterday" : d.toLocaleDateString("en-US", { month: "short", day: "numeric" }); };
// as the desktop sorts: what is smaller or older comes first
export const ordered = (kids, by = "name", { desc, mixed } = {}) => { const kind = n => n.kids ? "folder" : n.wall ? "PNG image" : "plain text document", s = desc ? -1 : 1, K = { size: (a, b) => (a.kids?.length ?? a.bytes) - (b.kids?.length ?? b.bytes), time: (a, b) => a.time - b.time, type: (a, b) => kind(a).localeCompare(kind(b), "en") }[by]; return [...kids].sort((a, b) => (mixed ? 0 : a.type - b.type) || s * ((K?.(a, b) ?? 0) || a.name.localeCompare(b.name, "en", { numeric: true }))); };
// folders first; what is larger or newer comes first
export const sorted = (kids, by = "name") => [...kids].sort((a, b) => a.type - b.type || (by === "size" ? (b.kids?.length ?? b.bytes) - (a.kids?.length ?? a.bytes) : by === "time" ? b.time - a.time : 0) || a.name.localeCompare(b.name, "en", { numeric: true }));
export const picture = (n, s, art) => n.wall ? `<span class="x-pic" style="--s:${s}px"><img src="${thumbUrl(WALLS.find(w => w.id === n.wall), "light")}" alt="" draggable="false"></span>` : `<k-icon name="${n === trash && trash.kids.length ? "user-trash-full" : n.icon()}" size="${s}"${art ? ` art="${art}"` : ""}></k-icon>`;
