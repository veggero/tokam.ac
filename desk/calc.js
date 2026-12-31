// What the calculator knows; the page's and the real one (apps/) both use this file.
export const KEYS = ["C", "(", ")", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "0", ".", "⌫", "="];
// + − × ÷, brackets and percent, with the usual order
export function value(s) {
  const k = s.match(/\d+\.?\d*(?:e[+−]?\d+)?|\.\d+|[+−×÷()]/g) ?? []; let i = 0;
  function atom() { if (k[i] === "−") { i++; return -atom(); } let v; if (k[i] === "(") { i++; v = sum(); if (k[i] === ")") i++; } else v = parseFloat(k[i++]?.replace("−", "-")); return v; }
  function prod() { let v = atom(); for (;;) { if (k[i] === "×") { i++; v *= atom(); } else if (k[i] === "÷") { i++; v /= atom(); } else if (/^[\d.(]/.test(k[i] ?? "")) v *= atom(); else return v; } }
  function sum() { let v = prod(); for (;;) { if (k[i] === "+") { i++; v += prod(); } else if (k[i] === "−") { i++; v -= prod(); } else return v; } }
  const v = sum(); return i < k.length ? NaN : v;
}
export const text = v => Number.isFinite(v) ? String(+v.toPrecision(12)).replaceAll("-", "−") : "Error";
// one key: s is { sum, result }, what is typed and what came out of it
export function press(s, k) {
  let { sum, result } = s; const done = result !== "";
  if (k === "C") return { sum: "", result: "" }; if (k === "=") return sum && !done ? { sum, result: text(value(sum)) } : s;
  if (k === "⌫") return { sum: done ? sum : sum.slice(0, -1), result: "" };
  // after a result a number begins anew, a sign goes on with it
  if (done) { sum = /[\d.(]/.test(k) || result === "Error" ? "" : result; result = ""; }
  if (k === ".") { if (/\.\d*$/.test(sum)) return s; if (!/\d$/.test(sum)) sum += "0"; }
  if (/\d/.test(k)) sum = sum.replace(/(^|[^\d.])0$/, "$1"); if (/[+×÷)]/.test(k) && /\($/.test(sum)) return s; if (k === ")" && (sum.match(/\(/g) ?? []).length <= (sum.match(/\)/g) ?? []).length) return s;
  if (/[+×÷)]/.test(k)) sum = sum.replace(/[+−×÷]+$/, ""); else if (k === "−") sum = sum.replace(/[+−]$/, ""); if (!sum && /[+×÷]/.test(k)) sum = "0";
  return sum.length < 24 ? { sum: sum + k, result } : s;
}
