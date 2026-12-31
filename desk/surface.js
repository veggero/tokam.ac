// Tokamak's surfaces: the frost (B) frame, the pastel (A) body and the tabs cut from it.
// Taken from the mockup kit (plasma-mockups/kit/kit.js, tokamakSurfaces), for one surface at a time.
const TK_SURFACE = ".k-window, .p-popup:not(.osd, .krunner), .k-card:has(> .card-footer), [data-tk-surface]";
const TK_HEAD = ".cs-header, .k-toolbar, .k-menubar, .k-pageheader, .k-navtabbar, .k-tabbar.document, .elisa .headerbar, .p-heading:not(.footer), .notification > .head, [data-tk-head]";
const TK_FOOT = ".k-statusbar, .footer, .bottom:not(.kdenlive .bottom), .ss-footer, .p-heading.footer, .card-footer, .gwenview :is(.gw-status, .gw-tabs), [data-tk-foot]";
const TK_SEL = ".k-tabbar > .k-tab, .k-qtabbar > .k-qtab, .k-navtabbar > .k-navtab, .p-tab, [data-select]";
const TK_ON = ".active, .checked, .on, [data-select=on]";
const TK_STRIP = ".tabrow, [data-tk-strip]";
export function paint(surf) {
  // repaint: undo what the last run left
  surf.querySelectorAll(":scope > .tk-layer").forEach(l => l.remove());
  for (const it of surf.querySelectorAll(TK_SEL)) {
    if (it.closest(TK_SURFACE) !== surf) continue;
    it.classList.add("tk-sel"); it.classList.toggle("tk-sel-on", it.matches(TK_ON));
  }
  {
    const sr = surf.getBoundingClientRect();
    if (!sr.width || !sr.height) return;
    const kx = sr.width / surf.offsetWidth || 1, ky = sr.height / surf.offsetHeight || 1, W = surf.offsetWidth, H = surf.offsetHeight, isWin = surf.matches(".k-window");
    const own = el => el.closest(TK_SURFACE) === surf && !el.closest(".k-menu, .k-tooltip, .tk-layer, [data-tk-skip]");
    const rel = el => { const r = el.getBoundingClientRect(); return { l: (r.left - sr.left) / kx, t: (r.top - sr.top) / ky, r: (r.right - sr.left) / kx, b: (r.bottom - sr.top) / ky, w: r.width / kx, h: r.height / ky }; };
    const rects = sel => [...surf.querySelectorAll(sel)].filter(own).map(rel).filter(r => r.w > 0 && r.h > 0);
    const covers = band => {
      const xs = band.map(r => [Math.max(r.l, 0), Math.min(r.r, W)]).sort((a, b) => a[0] - b[0]);
      let total = 0, end = -Infinity;
      for (const [l, r] of xs) { if (r <= end) continue; total += r - Math.max(l, end); end = r; }
      return total >= W * 0.9;
    };
    // ---- header and footer
    const tb = surf.querySelector(":scope > .k-titlebar");
    let head = tb ? (tb.getBoundingClientRect().bottom - sr.top) / ky : 0, tol = isWin ? 1.5 : 10;
    const heads = rects(TK_HEAD);
    for (let grew = true; grew;) {
      grew = false;
      const band = heads.filter(r => r.t <= head + tol && r.b > head + .5);
      if (band.length && covers(band)) {
        const next = Math.max(...band.map(r => r.b));
        if (next > head + .5) { head = next; grew = true; tol = 1.5; }
      }
    }
    let foot = 0; tol = isWin ? 1.5 : 10;
    const foots = rects(TK_FOOT);
    for (let grew = true; grew;) {
      grew = false;
      const band = foots.filter(r => H - r.b <= foot + tol && H - r.t > foot + .5);
      if (band.length && covers(band)) {
        const next = Math.max(...band.map(r => H - r.t));
        if (next > foot + .5) { foot = next; grew = true; tol = 1.5; }
      }
    }
    head = Math.round(head); foot = Math.round(foot);
    const top = head, bot = H - foot;
    // ---- selectors: strips of B for the ones in the body, a notch for each current item
    // one group per parent element, or per data-select-group name where unrelated selectors share a parent
    const groups = new Map();
    for (const it of surf.querySelectorAll(".tk-sel")) if (own(it)) {
      const key = it.dataset.selectGroup || it.parentElement;
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(it);
    }
    const holes = [], sels = [];
    for (const items of groups.values()) {
      const g = items[0].parentElement;
      const ir = items.map(rel), gr = { t: Math.min(...ir.map(r => r.t)), b: Math.max(...ir.map(r => r.b)) };
      const sel = { ons: items.filter(i => i.classList.contains("tk-sel-on")) };
      if (gr.b <= top + 2) Object.assign(sel, { side: "down", edge: top });
      else if (gr.t >= bot - 2) Object.assign(sel, { side: "up", edge: bot });
      else {
        const strip = g.closest(TK_STRIP) || g, s = rel(strip), p = rel(strip.parentElement);
        const snap = (v, ts) => { for (const t of ts) if (Math.abs(v - t) < 10) return t; return v; };
        const hole = { l: snap(s.l, [0, p.l]), r: snap(s.r, [W, p.r]), t: snap(s.t, [top, p.t]), b: snap(s.b, [bot, p.b]), parent: p, el: strip };
        if (holes.some(h => h.el === strip)) continue;
        holes.push(hole); sel.hole = hole;
      }
      sels.push(sel);
    }
    const inA = (x, y) => x > 0 && x < W && y > top && y < bot && !holes.some(h => x > h.l && x < h.r && y > h.t && y < h.b);
    for (const sel of sels) if (sel.hole) {
      const h = sel.hole, p = h.parent, mx = (h.l + h.r) / 2, my = (h.t + h.b) / 2;
      const probes = { down: [mx, h.b + 6, h.b], up: [mx, h.t - 6, h.t], right: [h.r + 6, my, h.r], left: [h.l - 6, my, h.l] };
      for (const [side, [x, y, edge]] of Object.entries(probes))
        if (inA(x, y) && x > p.l && x < p.r && y > p.t && y < p.b) { Object.assign(sel, { side, edge }); break; }
    }
    // ---- the A region: the body minus the strips, cut on a grid of their edges
    const xs = [...new Set([0, W, ...holes.flatMap(h => [h.l, h.r])].map(Math.round))].filter(v => v >= 0 && v <= W).sort((a, b) => a - b);
    const ys = [...new Set([top, bot, ...holes.flatMap(h => [h.t, h.b])].map(Math.round))].filter(v => v >= top && v <= bot).sort((a, b) => a - b);
    const filled = (i, j) => i >= 0 && j >= 0 && i < xs.length - 1 && j < ys.length - 1 && inA((xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2);
    let fill = "", line = "";
    for (let j = 0; j < ys.length - 1; j++) for (let i = 0; i < xs.length - 1; i++) {
      const [x0, x1, y0, y1] = [xs[i], xs[i + 1], ys[j], ys[j + 1]];
      if (!filled(i, j)) continue;
      fill += `M${x0} ${y0}H${x1}V${y1}H${x0}Z`;
      // an edge between A and B inside the surface gets a divider (not the surface's own outline)
      if (!filled(i, j - 1) && y0 > 0) line += `M${x0} ${y0}H${x1}`;
      if (!filled(i, j + 1) && y1 < H) line += `M${x0} ${y1}H${x1}`;
      if (!filled(i - 1, j) && x0 > 0) line += `M${x0} ${y0}V${y1}`;
      if (!filled(i + 1, j) && x1 < W) line += `M${x1} ${y0}V${y1}`;
    }
    // ---- notches: the current item, cut from A, from its far end to the edge it reaches into
    let nfill = "", nline = "";
    const K = .5523, n2 = v => Math.round(v * 100) / 100;
    for (const sel of sels) for (const on of sel.ons) {
      if (!sel.side) continue;
      const r = rel(on), vert = sel.side === "left" || sel.side === "right";
      const P = (u, v) => vert ? `${n2(v)} ${n2(u)}` : `${n2(u)} ${n2(v)}`;
      let [a, b] = vert ? [r.t, r.b] : [r.l, r.r];
      // the tab reaches a few pixels past its item, so its content doesn't touch the tab's end
      const A = sel.edge, F0 = { down: r.t, up: r.b, right: r.l, left: r.r }[sel.side], s = Math.sign(A - F0) || 1;
      const F = Math.max(0, Math.min(vert ? W : H, F0 - s * 3));
      const span = vert ? H : W, c = Math.min(8, (b - a) / 2, Math.abs(A - F) / 2);
      // no fillet past the end of the surface, or of the strip the selector sits in; both feet alike, so a tab
      // near an end gets smaller fillets on both sides rather than a round one and a flat one
      const [lo, hi] = sel.hole ? (vert ? [sel.hole.t, sel.hole.b] : [sel.hole.l, sel.hole.r]) : [0, span];
      const fa = Math.max(0, Math.min(8, a - lo - 1, hi - 1 - b)), fb = fa;
      const arc = (p0, k, p3) => `C${P(p0[0] + (k[0] - p0[0]) * K, p0[1] + (k[1] - p0[1]) * K)} ${P(p3[0] + (k[0] - p3[0]) * K, p3[1] + (k[1] - p3[1]) * K)} ${P(...p3)}`;
      const outline = `M${P(a - fa, A)}${fa ? arc([a - fa, A], [a, A], [a, A - s * fa]) : ""}L${P(a, F + s * c)}${arc([a, F + s * c], [a, F], [a + c, F])}`
        + `L${P(b - c, F)}${arc([b - c, F], [b, F], [b, F + s * c])}L${P(b, A - s * fb)}${fb ? arc([b, A - s * fb], [b, A], [b + fb, A]) : ""}`;
      nline += outline;
      nfill += outline + `L${P(b + fb, A + s * 2)}L${P(a - fa, A + s * 2)}Z`;
    }
    // the notches are a path of their own: a notch pointing up winds against the body's cells, and in one path
    // their 2px overlap would cancel out into a gap
    // the divider is drawn over a stroke of A, so where it lies on the frost it is the same solid line as over A
    // (translucent on the frost it took the wallpaper's colours, like a shadow)
    const svg = (l, ...fs) => `<svg width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">`
      + `<path d="${l}" fill="none" style="stroke: var(--tk-a)" stroke-width="2"/>`
      + `<path d="${l}" fill="none" style="stroke: var(--tk-divider)" stroke-width="2"/>`
      + fs.filter(Boolean).map(f => `<path d="${f}" style="fill: var(--tk-a)"/>`).join("") + `</svg>`;
    const layer = document.createElement("div");
    layer.className = "tk-layer";
    // A surface whose header or footer is an opaque bar over its content (Plasma Studio's footer covers the last
    // timeline lane) sets --tk-notch-z: the notches then go in a layer of their own, stacked at that z-index
    // just before the first selector item, above the bar and under the items.
    const nz = getComputedStyle(surf).getPropertyValue("--tk-notch-z").trim(), first = surf.querySelector(".tk-sel");
    if (nz && nfill && first) {
      layer.innerHTML = svg(line, fill);
      const host = first.parentElement, hr = host.getBoundingClientRect(), nl = document.createElement("div");
      nl.className = "tk-layer tk-notches";
      nl.style.cssText = `inset:auto; left:${sr.left - hr.left - host.clientLeft}px; top:${sr.top - hr.top - host.clientTop}px; width:${W}px; height:${H}px; z-index:${nz}; border-radius:0`;
      nl.innerHTML = svg(nline, nfill);
      host.insertBefore(nl, first);
    } else layer.innerHTML = svg(line + nline, fill, nfill);
    // Opaque boxes that run into the B (a side bar up into the header, a pane under a strip) would hide it:
    // where they repeat A they go transparent, otherwise their paint stops at the header and footer.
    const nonA = [{ l: 0, r: W, t: 0, b: top }, { l: 0, r: W, t: bot, b: H }, ...holes];
    for (const el of surf.querySelectorAll("*")) {
      if (!own(el) || el.closest(".k-titlebar, .tk-sel")) continue;
      const r = rel(el);
      if (r.w < 60 || r.h < 4) continue;
      Object.assign(r, { l: Math.max(r.l, 0), r: Math.min(r.r, W), t: Math.max(r.t, 0), b: Math.min(r.b, H) });
      const hit = nonA.filter(z => z.b > z.t && Math.min(r.r, z.r) - Math.max(r.l, z.l) > 2 && Math.min(r.b, z.b) - Math.max(r.t, z.t) > 2);
      if (!hit.length) continue;
      const cs = getComputedStyle(el), m = cs.backgroundColor.match(/[\d.]+/g);
      if (!m || (m.length > 3 && +m[3] < .5) || cs.backgroundImage !== "none") continue;
      const within = z => r.l >= z.l - 1 && r.r <= z.r + 1 && r.t >= z.t - 1 && r.b <= z.b + 1;
      const isA = sameColor(cs.backgroundColor, surf);
      if (!isA && hit.some(z => !z.el && within(z))) continue;   // a box of its own inside the header or footer keeps its color
      if (isA || hit.some(z => z.el)) { el.style.setProperty("background", "transparent", "important"); continue; }
      const a = r.t < top - 1 ? top - r.t : 0, b2 = foot && r.b > bot + 1 ? bot - r.t : r.h;
      el.style.setProperty("background", `linear-gradient(to bottom, transparent ${a}px, ${cs.backgroundColor} ${a}px ${b2}px, transparent ${b2}px)`, "important");
    }
    surf.prepend(layer);
    surf.style.setProperty("--tk-head", head + "px");
    surf.style.setProperty("--tk-foot", foot + "px");
  }
}

// is this color the A the surface's layer paints?
function sameColor(c, surf) {
  const probe = document.createElement("span");
  probe.style.cssText = "position:absolute;width:0;height:0;background:var(--tk-a)";
  surf.appendChild(probe);
  const a = getComputedStyle(probe).backgroundColor; probe.remove();
  const p = s => s.match(/[\d.]+/g).slice(0, 3).map(Number), [x, y] = [p(c), p(a)];
  return x.every((v, i) => Math.abs(v - y[i]) <= 3);
}

