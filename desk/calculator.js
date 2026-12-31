// Example Calculator: numbers. calc.js does them, here and in the real one.
import { h, icon, act } from "./kit.js";
import { base } from "./app.js";
import { KEYS, press } from "./calc.js";
const NAMES = { C: "Clear", "⌫": "Delete", "÷": "Divide", "×": "Multiply", "−": "Subtract", "+": "Add", "=": "Equals" }, FROM = { "*": "×", "/": "÷", "-": "−", ",": ".", Enter: "=", Backspace: "⌫", Delete: "C", Escape: "C" };

export default { name: "Example Calculator", about: "Numbers", icon: "example.calculator", cat: "Utilities", cls: "x-app plain calculator", w: 300, h: 400, minW: 240, minH: 320, words: "calculate math",
  build(win, _, desk) {
    const all = h(`<div class="x-calc"><div class="x-frame"><div class="sum"></div><div class="result" aria-live="polite"></div></div><div class="keys"></div></div>`), [sum, result] = all.firstElementChild.children; let now = { sum: "", result: "" };
    const show = () => { sum.textContent = now.result ? now.sum : " "; result.textContent = now.result || now.sum || "0"; }, key = k => { now = press(now, k); show(); };
    // columns and rows in whole pixels, where Qt puts them
    const keys = all.lastElementChild, cut = (size, n) => { const one = (size + 6) / n; return Array.from({ length: n }, (_, i) => Math.round(i * one + one - 6) - Math.round(i * one)).map(w => w + "px ").join(""); }, lay = () => { keys.style.gridTemplate = cut(keys.clientHeight, 5) + "/" + cut(keys.clientWidth, 4); }; new ResizeObserver(lay).observe(keys);
    keys.append(...KEYS.map(k => act(h(`<span class="x-button ${k === "=" ? "set" : ""}">${k === "⌫" ? icon("edit-clear-locationbar-rtl", 16) : k}</span>`), NAMES[k] ?? "", () => key(k)))); win.body.append(all); lay();
    // the mouse leaves the keyboard with the window, so Enter stays "="
    all.addEventListener("mousedown", e => { e.preventDefault(); win.focus(); });
    win.box.addEventListener("keydown", e => { if (e.ctrlKey || e.altKey || e.metaKey || e.key === " " || (e.key === "Enter" && e.target.matches("[role=button]"))) return; const k = FROM[e.key] ?? e.key; if (KEYS.includes(k)) { e.preventDefault(); key(k); } });
    win.paste = t => { for (const c of t.replace(/[*/-]/g, c => FROM[c])) if (KEYS.includes(c) && !/[C⌫]/.test(c)) key(c); }; win.focus = () => win.box.focus({ preventScroll: true }); win.title("Example Calculator"); show(); base(win, desk);
  } };
