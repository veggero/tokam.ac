const $ = (s, e = document) => e.querySelector(s), $$ = (s, e = document) => [...e.querySelectorAll(s)];
const root = document.documentElement.dataset.root;
const make = (tag, cls = "", text = "") => { const e = document.createElement(tag); if (cls) e.className = cls; e.textContent = text; return e; };
const keep = { get(k) { try { return localStorage.getItem(k); } catch { return null; } }, set(k, v) { try { localStorage.setItem(k, v); } catch { /* private window */ } } };
const json = async u => (await fetch(u)).json();
const typing = () => /^(INPUT|SELECT|TEXTAREA)$/.test(document.activeElement?.tagName);

$(".scheme").onclick = () => {
  const dark = document.documentElement.dataset.scheme !== "dark";
  if (dark) document.documentElement.dataset.scheme = "dark"; else delete document.documentElement.dataset.scheme;
  keep.set("tokamak-source-scheme", dark ? "dark" : "light");
};
for (const b of $$("[data-copy]")) b.onclick = async () => {
  const c = b.previousElementSibling;
  try { await navigator.clipboard.writeText(c.textContent); b.textContent = "Copied"; setTimeout(() => b.textContent = "Copy", 1500); } catch { getSelection().selectAllChildren(c); }
};

/* The list of changes */
const box = $(".find input");
if ($("#changes")) {
  const D = await json(`${root}data/index.json`), q = new URLSearchParams(location.search);
  const X = D.x.map((a, i) => ({ id: String(a[0]), title: a[1], cat: a[2], area: a[3], repos: a[4].map(n => D.repos[n]), add: a[5], del: a[6], date: a[7], perf: a[8], n: a[9] ? String(a[0]) : "", i, low: a[1].toLowerCase() }));
  const S = { in: q.get("in") || "", repo: q.get("repo") || "", sort: q.get("sort") || "", q: q.get("q") || "" };
  let text, list = [], shown = 0, on = -1;
  const within = (x, k) => { const [c, a] = k.split("."); return !c || (c === "ram" ? x.perf === 2 : c === "perf" ? x.perf === 1 : x.cat === c && (!a || x.area === a)); };
  const name = k => { const [c, a] = k.split("."), t = D.cats.find(x => x[0] === c); return !t ? "All changes" : a ? t[2].find(x => x[0] === a)?.[1] : t[1]; };

  const kinds = $("#kinds"), ul = make("ul");
  const button = k => { const b = make("button", "", name(k)); b.type = "button"; b.dataset.in = k; b.append(make("span")); b.onclick = () => { S.in = k; update(true); scrollTo(0, 0); }; return b; };
  kinds.append(button(""), ul);
  for (const [c, , subs] of D.cats) { const li = make("li"); li.append(button(c)); if (subs.length) { const u = make("ul"); for (const [a] of subs) { const l = make("li"); l.append(button(`${c}.${a}`)); u.append(l); } li.append(u); } ul.append(li); }
  $("#repo").append(...D.repos.map(r => new Option(r, r)));
  $("#repo").value = S.repo; $("#sort").value = S.sort; box.value = S.q;

  const marked = (el, s, words) => {
    if (!words.length) { el.textContent = s; return el; }
    const re = new RegExp(`(${words.map(w => w.replace(/[^\p{L}\p{N}\s]/gu, "\\$&")).join("|")})`, "giu");
    s.split(re).forEach((p, i) => p && el.append(i % 2 ? make("mark", "", p) : p)); return el;
  };
  const row = (x, words) => {
    const li = make("li"), a = make("a"); a.href = `change/${x.id}.html`;
    const st = make("span", "stat"); if (x.add) st.append(make("ins", "", `+${x.add}`), " "); if (x.del) st.append(make("del", "", `−${x.del}`));
    a.append(marked(make("span", "n"), x.n, words), marked(make("span", "t"), x.title, words), marked(make("span", "r"), x.repos.length > 3 ? `${x.repos.slice(0, 2).join(", ")} and ${x.repos.length - 2} more` : x.repos.join(", "), words), st);
    if (words.length && text) {
      const missing = words.filter(w => !x.low.includes(w) && !x.id.toLowerCase().includes(w) && !x.repos.some(r => r.includes(w)));
      const f = missing.length && text[x.id]?.split(" ").find(p => p.includes("/") && p.toLowerCase().includes(missing[0]));
      if (f) a.append(marked(make("span", "hit"), f, words));
    }
    li.append(a); return li;
  };
  const heads = () => !S.in.includes(".") && S.in !== "perf" && S.in !== "ram" && !S.sort && !words().length;
  const words = () => S.q.toLowerCase().trim().split(/\s+/).filter(Boolean).map(w => w.replace(/^#(?=\d)/, ""));
  const more = n => {
    const w = words(), out = $("#rows"), group = heads(); let u = out.lastElementChild;
    for (const x of list.slice(shown, shown + n)) {
      const k = group ? `${x.cat}.${x.area}` : "";
      if (!u || u.dataset?.k !== k) {
        if (group) out.append(make("h2", "", x.cat === "kde" ? `KDE ${name(k).toLowerCase()}` : x.area ? `${name(x.cat)}: ${name(k).toLowerCase()}` : name(x.cat)));
        u = make("ul", "rows"); u.dataset.k = k; out.append(u);
      }
      u.append(row(x, w));
    }
    shown += n;
  };
  const update = (push, first) => {
    const w = words(), rank = new Map();
    let base = X.filter(x => !S.repo || x.repos.includes(S.repo));
    if (w.length) base = base.filter(x => {
      let r = 0;
      for (const p of w) {
        if (x.id.toLowerCase() === p) r += 9; else if (x.n.toLowerCase().startsWith(p)) r += 5; else if (x.low.includes(p)) r += x.low.split(/[^\p{L}\p{N}]+/u).includes(p) ? 4 : 3;
        else if (x.repos.some(y => y.includes(p))) r += 2; else if (text?.[x.id]?.toLowerCase().includes(p)) r += 1; else return false;
      }
      rank.set(x, r); return true;
    });
    for (const b of $$("button", kinds)) {
      const n = base.filter(x => within(x, b.dataset.in)).length; b.lastChild.textContent = n.toLocaleString("en"); b.setAttribute("aria-pressed", S.in === b.dataset.in);
      b.parentElement.querySelector(":scope > ul")?.classList.toggle("open", S.in.split(".")[0] === b.dataset.in);
    }
    const p = $("[aria-pressed=true]", kinds); if (kinds.scrollWidth > kinds.clientWidth) kinds.scrollLeft = p.getBoundingClientRect().left - kinds.getBoundingClientRect().left + kinds.scrollLeft - 60;
    list = base.filter(x => within(x, S.in));
    const len = x => x.add + x.del;
    if (S.sort === "big") list.sort((a, b) => len(b) - len(a)); else if (S.sort === "new") list.sort((a, b) => b.date.localeCompare(a.date)); else if (S.sort === "id") list.sort((a, b) => !a.n - !b.n || (Number(b.n) || 0) - (Number(a.n) || 0));
    else if (w.length) list.sort((a, b) => rank.get(b) - rank.get(a) || len(a) - len(b)); else if (S.in === "perf" || S.in === "ram") list.sort((a, b) => len(a) - len(b));
    $("#what").textContent = S.in.startsWith("kde.") ? `KDE ${name(S.in).toLowerCase()}` : name(S.in); shown = 0; on = -1; const out = $("#rows"); out.replaceChildren();
    if (list.length) more(first ? 400 : 120); else { const p = make("p", "empty", "Nothing found. "); if (S.in || S.repo) { const b = make("button", "btn plain", "Search all changes"); b.onclick = () => { S.in = S.repo = $("#repo").value = ""; update(true); }; p.append(b); } out.append(p); }
    const u = new URLSearchParams(Object.entries(S).filter(([, v]) => v)).toString(), to = u ? `?${u}` : location.pathname;
    if (!first) history[push ? "pushState" : "replaceState"](null, "", to);
    if (w.length && !text) json(`${root}data/text.json`).then(t => { text = t; update(); });
  };
  $("#repo").onchange = e => { S.repo = e.target.value; update(true); }; $("#sort").onchange = e => { S.sort = e.target.value; update(true); };
  box.oninput = () => { S.q = box.value; update(); }; box.form.onsubmit = e => { e.preventDefault(); $("#rows a")?.focus(); };
  onpopstate = () => { const p = new URLSearchParams(location.search); for (const k in S) S[k] = p.get(k) || ""; $("#repo").value = S.repo; $("#sort").value = S.sort; box.value = S.q; update(false, true); };
  update(false, true);
  const y = history.state?.y; if (y) { while (shown < list.length && document.body.scrollHeight < y + innerHeight) more(400); scrollTo(0, y); }
  addEventListener("pagehide", () => history.replaceState({ y: scrollY }, ""));
  addEventListener("scroll", () => { if (shown < list.length && document.body.scrollHeight - scrollY - innerHeight < 1600) more(200); }, { passive: true });
  addEventListener("keydown", e => {
    if (e.ctrlKey || e.metaKey || e.altKey) return;
    const step = e.key === "ArrowDown" ? 1 : e.key === "ArrowUp" ? -1 : typing() ? 0 : e.key === "j" ? 1 : e.key === "k" ? -1 : 0;
    if (!step || document.activeElement?.tagName === "SELECT") return;
    const A = $$("#rows a"), now = A.indexOf(document.activeElement);
    if (now < 0 && step < 0) return;
    e.preventDefault(); if (now === 0 && step < 0) { box.focus(); return; }
    A[Math.min(now + step, A.length - 1)]?.focus();
  });
}
addEventListener("keydown", e => {
  if (e.ctrlKey || e.metaKey || e.altKey) return;
  if (e.key === "/" && !typing()) { e.preventDefault(); box.focus(); box.select(); }
  else if (e.key === "Escape" && document.activeElement === box) box.blur();
  else if (!typing() && !$("#changes")) {
    if (e.key === "p" || e.key === "n") $(e.key === "p" ? "[rel=prev]" : "[rel=next]")?.click();
    if (e.key === "s") $("[data-split][aria-pressed=false]")?.click();
    if (e.key === "j" || e.key === "k") {
      const F = $$(".file"), i = F.findIndex(f => f.getBoundingClientRect().top > 70), at = e.key === "j" ? (i < 0 ? F.length - 1 : i) : Math.max((i < 0 ? F.length : i) - 2, 0); F[at]?.scrollIntoView();
    }
  }
});

/* Diffs: side by side */
const side = t => {
  const n = make("table", "d split"), g = make("colgroup"); for (const c of ["c1", "", "c1", ""]) g.append(make("col", c)); n.append(g);
  const b = make("tbody"); n.append(b); let del = [], add = [];
  const cell = (r, i, cls) => {
    if (!r) return [make("td", "no"), make("td", "no")];
    const x = make("td", cls), c = r.cells[i].cloneNode(); c.className = cls; const t = r.cells[r.cells.length - 1].cloneNode(true); x.className = `x ${cls}`; x.append(...t.childNodes); return [c, x];
  };
  const flush = () => { for (let i = 0; i < Math.max(del.length, add.length); i++) { const r = make("tr"); r.append(...cell(del[i], del[i]?.cells.length - 3, "d"), ...cell(add[i], add[i]?.cells.length - 2, "a")); b.append(r); } del = []; add = []; };
  for (const r of t.rows) {
    r.classList.remove("lit");
    if (r.className === "d") del.push(r); else if (r.className === "a") add.push(r);
    else {
      flush(); const l = r.cells.length;
      if (r.className) { const e = r.cloneNode(), c = make("td"); if (r.className === "e") continue; c.colSpan = 4; c.className = "x"; c.append(...r.cells[l - 1].cloneNode(true).childNodes); e.append(c); b.append(e); }
      else { const e = make("tr"); e.append(...cell(r, l - 3, ""), ...cell(r, l - 2, "")); b.append(e); }
    }
  }
  flush(); return n;
};
const tables = $$("table.d:not(.whole):not(.src)"), other = new WeakMap();
const swap = t => { let o = other.get(t); if (!o) { o = side(t); other.set(t, o); other.set(o, t); } t.replaceWith(o); return o; };
let split = false, watch;
const setSplit = s => {
  split = s; watch?.disconnect(); for (const b of $$("[data-split]")) b.setAttribute("aria-pressed", (b.dataset.split === "1") === s);
  const F = [...new Set(tables.map(t => (t.isConnected ? t : other.get(t)).closest(".file")))];
  watch = new IntersectionObserver(es => { for (const e of es) if (e.isIntersecting) { watch.unobserve(e.target); for (const t of $$("table.d:not(.whole)", e.target)) if (t.classList.contains("split") !== split) { swap(t); lines(false); } } }, { rootMargin: "1200px" });
  for (const f of F) watch.observe(f);
};
if ($("[data-split]")) {
  for (const b of $$("[data-split]")) b.onclick = () => { setSplit(b.dataset.split === "1"); keep.set("tokamak-source-split", b.dataset.split); };
  if (keep.get("tokamak-source-split") === "1" && innerWidth > 1000) setSplit(true);
}
$("#jump")?.addEventListener("change", e => { if (e.target.value) location.hash = `#${encodeURI(e.target.value)}`; });

/* Links to lines: #L12, #R12-R20, #<file>:R12 */
const rowOf = (file, s, n) => {
  if (file.querySelector("table.src")) return document.getElementById(`L${n}`);
  for (const t of $$("table.d", file)) for (const r of t.rows) {
    const c = r.cells, l = c.length; if (t.classList.contains("split") ? c[s === "L" ? 0 : 2]?.dataset.n === String(n) : c[l - (s === "L" ? 3 : 2)]?.dataset.n === String(n)) return r;
  }
};
const lines = scroll => {
  for (const r of $$(".lit")) r.classList.remove("lit");
  let h; try { h = decodeURIComponent(location.hash.slice(1)); } catch { return; }
  const m = h.match(/^(?:(.*):)?([LR])(\d+)(?:-[LR]?(\d+))?$/); if (!m) return;
  const file = m[1] ? document.getElementById(m[1]) : $(".file"); if (!file) return;
  let first; for (let n = +m[3]; n <= Math.min(+(m[4] || m[3]), +m[3] + 3000); n++) { const r = rowOf(file, m[2], n); r?.classList.add("lit"); first ??= r; }
  if (scroll) { file.style.contentVisibility = "visible"; first?.scrollIntoView({ block: "center" }); }
};
if ($(".file")) {
  lines(true); addEventListener("hashchange", () => lines(true));
  document.addEventListener("click", e => {
    const c = e.target.closest?.("td[data-n]"); if (!c) return;
    const t = c.closest("table"), f = c.closest(".file"), src = t.classList.contains("src");
    const s = src ? "L" : t.classList.contains("split") ? (c.cellIndex ? "R" : "L") : c.cellIndex === c.parentElement.cells.length - 3 ? "L" : "R";
    const many = $$(".file").length > 1, pre = many ? `${encodeURI(f.id)}:` : "", old = location.hash.match(/([LR])(\d+)(?:-[LR]?\d+)?$/);
    let to = `${s}${c.dataset.n}`; if (e.shiftKey && old?.[1] === s && $(".lit")?.closest(".file") === f) { const [a, b] = [+old[2], +c.dataset.n].sort((x, y) => x - y); to = `${s}${a}-${b}`; }
    history.replaceState(null, "", `#${pre}${to}`); lines(false); getSelection().removeAllRanges();
  });
}

/* The files beside a file */
const nav = $("[data-tree]");
if (nav && matchMedia("(min-width: 1001px)").matches) {
  const files = await json(nav.dataset.tree), here = nav.dataset.here, up = nav.dataset.tree.replace(/tree\.json$/, ""), base = up.endsWith("files/") ? up : `${up}tree/`;
  const T = {}; for (const f of files) { let d = T; const p = f.split("/"), n = p.pop(); for (const x of p) d = d[`${x}/`] ??= {}; d[n] = f; }
  const go = (d, pre) => {
    const u = make("ul");
    for (let k of Object.keys(d).sort((a, b) => b.endsWith("/") - a.endsWith("/") || a.localeCompare(b))) {
      const li = make("li"); let v = d[k];
      if (typeof v === "string") { const a = make("a", "", k); a.href = `${base}${encodeURI(v).replace(/[?#]/g, encodeURIComponent)}.html`; if (v === here) a.setAttribute("aria-current", "page"); li.append(a); }
      else {
        for (let c; (c = Object.keys(v)).length === 1 && c[0].endsWith("/");) { k += c[0]; v = v[c[0]]; }
        const e = make("details"), s = make("summary", "", k.slice(0, -1).replaceAll("/", "/\u200b")), p = pre + k; e.append(s); const fill = () => { if (e.children.length < 2) e.append(go(v, p)); };
        if (here.startsWith(p)) { e.open = true; fill(); } else e.addEventListener("toggle", fill); li.append(e);
      }
      u.append(li);
    }
    return u;
  };
  const a = $("aside", nav), t = go(T, ""); t.className = "tree"; a.append(t); const c = $("[aria-current]", a); if (c) a.scrollTop = c.offsetTop - a.clientHeight / 2;
}

/* Icons */
const icons = $("[data-icons]");
if (icons) {
  const I = await json(icons.dataset.icons), of = n => { let s = I[n], k = 0; while (s?.[0] === ">" && k++ < 9) s = I[s.slice(1)]; return s?.[0] === ">" ? undefined : s; };
  const src = s => `data:image/svg+xml,${encodeURIComponent(s)}`, dlg = make("dialog"); document.body.append(dlg);
  const open = n => {
    const s = of(n), h = make("header"), a = make("a", "btn plain", "Download"), x = make("button", "", "Close"), l = I[n][0] === ">" ? make("p", "", `Link to ${I[n].slice(1)}`) : "", im = make("img");
    im.src = src(s); im.width = 96; im.alt = ""; a.href = src(s); a.download = `${n}.svg`; x.onclick = () => dlg.close(); h.append(im, make("h2", "", n), a, x); dlg.replaceChildren(h, l, make("pre", "", s)); dlg.showModal(); history.replaceState(null, "", `#${n}`);
  };
  dlg.onclick = e => { if (e.target === dlg) dlg.close(); }; dlg.onclose = () => history.replaceState(null, "", location.pathname);
  let names, at; const add = n => { for (const k of names.slice(at, at + n)) { const b = make("button"), p = make("span", "pic"), i = make("img"); b.type = "button"; i.alt = ""; i.src = src(of(k)); p.append(i); b.append(p, make("small", "", k)); b.onclick = () => open(k); icons.append(b); } at += n; };
  const list = () => { const q = $("#filter").value.toLowerCase(); names = Object.keys(I).filter(n => of(n) && n.toLowerCase().includes(q)); at = 0; icons.replaceChildren(); add(240); };
  list(); $("#filter").oninput = list; addEventListener("scroll", () => { if (at < names.length && document.body.scrollHeight - scrollY - innerHeight < 900) add(240); }, { passive: true });
  const h = decodeURIComponent(location.hash.slice(1)); if (of(h)) open(h);
}
