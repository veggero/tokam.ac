// What Tokamak is made of, as a written sum. The rule under each row goes on past the text, bends up and gets broader: together they
// are the plasma in a tokamak cut in half, KDE Plasma in the middle and one surface around it for each part.
import { calm } from "./desk/state.js";
const sum = document.querySelector("#sum"), ul = sum.querySelector("ul"), rules = sum.querySelector(".rules"), rows = [...ul.children].slice(0, -1);

// a quarter of a superellipse from [x - a, y] up to [x, 0]: it leaves the straight rule without a jump in its curve, as an ellipse would have
const N = 2.3, STEPS = 96, bend = (x, y, a) => Array.from({ length: STEPS + 1 }, (_, i) => { const t = i / STEPS * Math.PI / 2; return [x - a + a * Math.sin(t) ** (2 / N), y * Math.cos(t) ** (2 / N)]; });

let key = "";
function draw() {
  // everything lies on whole pixels of the screen, like the edges of the pictures below
  const k = devicePixelRatio, box = ul.getBoundingClientRect(), W = box.width, on = (v, from) => Math.round((from + v) * k) / k - from, ends = rows.map(li => on(li.getBoundingClientRect().bottom - box.top, 0)), now = [box.left, W, k, ...ends].join(); if (!W || now === key) return; key = now;
  // from a hairline to stripes as broad as the gaps between them
  const css = getComputedStyle(sum), step = Math.round(W * css.getPropertyValue("--step") * k) / k, broad = Math.round(step * k / 2) / k, thin = Math.max(1, Math.round(1.25 * k) / k), left = on(0, box.left), right = on(W, box.left), wide = y => Math.min(y * 1.05, W * css.getPropertyValue("--bend"));
  rules.firstChild.innerHTML = ends.map((y, i) => {
    const out = bend(right - (ends.length - 1 - i) * step, y, wide(y)), far = [0]; for (let j = 1; j <= STEPS; j++) far.push(far[j - 1] + Math.hypot(out[j][0] - out[j - 1][0], out[j][1] - out[j - 1][1]));
    const inner = out.map(([x, y], j) => { if (!j) return [x, y - thin]; if (j === STEPS) return [x - broad, 0]; const [a, b] = [out[j - 1], out[j + 1]], l = Math.hypot(b[0] - a[0], b[1] - a[1]), t = Math.min(1, far[j] / far[STEPS] / .9), w = thin + (broad - thin) * t * t * (3 - 2 * t); return [x + (b[1] - a[1]) / l * w, y - (b[0] - a[0]) / l * w]; });
    return `<path d="M${left} ${y - thin}V${y}L${[...out, ...inner.reverse()].map(p => p.map(v => v.toFixed(2)).join(" ")).join("L")}Z"/>`;
  }).join(""); sum.style.setProperty("--turn", right - wide(ends.at(-1)) + "px");
}
rules.innerHTML = "<svg></svg>"; draw(); new ResizeObserver(draw).observe(ul);

// the first time they are seen the rules run to the right and up. They are drawn once: what moves is a sheet that lies over them, and
// that turns where they do
if (!calm()) {
  const sheet = document.createElement("i"), near = new IntersectionObserver(([e]) => { if (!e.isIntersecting) return; near.disconnect(); const from = getComputedStyle(sheet).transform;
    sheet.animate([{ transform: from, easing: "linear" }, { transform: "none", offset: .35, easing: "cubic-bezier(.2, .6, .3, 1)" }, { transform: "rotate(-90deg)" }], 1300).finished.finally(() => sheet.remove()); }, { threshold: .4 }); rules.append(sheet); near.observe(ul);
}
