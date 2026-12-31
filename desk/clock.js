// the analog clock's face, for the widget and for the lock screen: widgets/clock of Tokamak
import { h } from "./kit.js";
let file;
export function dial() {
  const el = h(`<div class="dial2"></div>`); (file ??= fetch(new URL("clock.svg", import.meta.url)).then(r => r.text())).then(t => { el.innerHTML = t; const all = c => el.querySelectorAll(c), turn = (c, a) => all(c).forEach((g, i, l) => g.setAttribute("transform", `translate(100 ${i < l.length - 1 ? 102 : 100}) rotate(${a})`)); /* the shadow of the hands lies so far below them */ for (const g of all(".h, .m")) { const s = g.cloneNode(true); s.setAttribute("fill", "#0a101c"); s.setAttribute("opacity", ".14"); g.before(s); } const tick = () => { const d = new Date(), m = d.getMinutes(); turn(".m", m * 6); turn(".h", d.getHours() * 30 + m / 2); }; tick(); const id = setInterval(() => el.isConnected ? tick() : clearInterval(id), 5000); }); return el;
}
