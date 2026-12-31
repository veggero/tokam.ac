// The document of Writer on the screen: paragraphs on pages, and the hand that writes in them. The browser only breaks the lines;
// what is typed changes the document (office-writer-doc.js), and what changed is drawn again. Two rows of floats before the
// text keep its lines out of the gaps between the pages.
import { h, esc } from "./kit.js";
import { FONTS } from "./office-shell.js";
import { plan } from "./office-plan.js";
import { textOf, len, cut, put, lookAt, paint, tidy, para, before, id, strike, said } from "./office-writer-doc.js";
export const SIZES = { A4: [794, 1123], A5: [559, 794], Letter: [816, 1056], Legal: [816, 1344] }, MARGINS = { Narrow: [48, 76, 48], Normal: [91, 119, 91], Wide: [144, 144, 130] }, GAP = 24, INCH = 96;
const css = (s, k = {}) => [s.f && `font-family:${FONTS[s.f] ?? s.f}`, s.z && `font-size:${s.z * (k.v ? .62 : 1)}pt`, s.b !== undefined && `font-weight:${s.b ? 700 : 400}`, s.i !== undefined && `font-style:${s.i ? "italic" : "normal"}`, s.c && `color:${s.c}`].filter(Boolean).join(";").replaceAll('"', "'");
const block = s => [s.align && `text-align:${s.align}`, s.line && `line-height:${s.line}`, ...["above", "below", "left", "right", "first"].map(k => s[k] !== undefined && `--${k}:${s[k] * INCH}px`), s.hyph !== undefined && `hyphens:${s.hyph ? "auto" : "manual"}`].filter(Boolean).join(";");
export const styleName = n => "st-" + n.replace(/\W/g, "_");
const span = (r, st) => { const d = [r.u && "underline", r.s && "line-through"].filter(Boolean).join(" "), z = r.z ?? st.z; return `<span${r.x ? ` data-x="${r.x}"` : ""}${r.k ? ` data-k="${r.k}"` : ""}${r.l ? ` data-l="${esc(r.l)}"` : ""} style="${[css({ f: r.f, z: r.v ? z : r.z, b: r.b, i: r.i, c: r.c }, r), d && `text-decoration-line:${d}`, r.hl && `background:${r.hl}`, r.v && `vertical-align:${r.v > 0 ? "super" : "sub"};line-height:0`].filter(Boolean).join(";")}">${esc(r.t)}</span>`; };

export class View {
  constructor(app) {
    this.app = app; this.mode = "page"; this.sel = [[0, 0], [0, 0]]; this.look = null; this.top = 0;
    this.el = h(`<div class="ow-view"><div class="ow-desk"><div class="ow-sheet"><div class="ow-pages" aria-hidden="true"></div><div class="ow-floats" aria-hidden="true"></div><div class="ow-flow" contenteditable="true" spellcheck="false" role="textbox" aria-multiline="true" aria-label="Document" lang="en"></div></div><div class="ow-notes"></div></div></div>`);
    this.desk = this.el.firstChild; [this.sheet, this.notes] = this.desk.children;[this.pages, this.floats, this.flow] = this.sheet.children; this.css = document.createElement("style"); this.el.prepend(this.css);
    const f = this.flow; f.addEventListener("beforeinput", e => this.input(e)); f.addEventListener("input", () => this.absorb()); f.addEventListener("compositionstart", () => { if (!this.empty) this.remove(); this.composing = true; }); f.addEventListener("compositionend", () => { this.composing = false; this.absorb(true); });
    for (const n of ["copy", "cut", "paste"]) f.addEventListener(n, e => this[n](e)); f.addEventListener("dragstart", e => e.preventDefault()); f.addEventListener("drop", e => e.preventDefault()); f.addEventListener("keydown", e => this.key(e));
    f.addEventListener("mousedown", () => { this.down = true; setTimeout(() => this.down = false); }); f.addEventListener("focus", () => { if (!this.down) this.show(); this.kept(); }); f.addEventListener("blur", () => setTimeout(() => this.kept()));
    f.addEventListener("click", e => { const a = e.target.closest("[data-l]"); if (a && (e.ctrlKey || e.metaKey)) open(a.dataset.l, "_blank", "noopener"); const g = e.target.closest(".ow-fig"); if (g) { this.pick(f.contains(g) ? this.index(g) : -1); } else this.pick(-1); });
    this.onsel = () => this.read(); document.addEventListener("selectionchange", this.onsel); this.el.addEventListener("scroll", () => app.scrolled(), { passive: true });
  }
  gone() { document.removeEventListener("selectionchange", this.onsel); for (const n of ["ow-kept", "ow-find", "ow-found"]) CSS.highlights?.delete(n); }
  get doc() { return this.app.text; }
  get blocks() { return this.doc.blocks; }
  style(b) { return this.doc.styles[b.s] ?? this.doc.styles["Default Paragraph Style"]; }
  // ---- the selection, in order
  get range() { const [a, b] = this.sel; return before(a, b) ? [a, b] : [b, a]; }
  get empty() { const [a, b] = this.sel; return a[0] === b[0] && a[1] === b[1]; }
  clamp() { const n = this.blocks.length; this.sel = this.sel.map(([i, o]) => { i = Math.min(Math.max(0, i), n - 1); return [i, Math.min(o, len(this.blocks[i]))]; }); }
  index(el) { return [...this.flow.children].indexOf(el); }
  place(node, off) {
    const f = this.flow; if (node === f) { const c = f.children[Math.min(off, f.children.length - 1)]; return off >= f.children.length ? [f.children.length - 1, len(this.blocks.at(-1))] : [this.index(c), 0]; }
    const p = (node.nodeType === 1 ? node : node.parentElement).closest(".ow-flow > *"); if (!p) return null; if (p.matches(".ow-fig")) return [this.index(p), 0]; const r = document.createRange(); r.setStart(p, 0); r.setEnd(node, off); return [this.index(p), Math.min(r.toString().length, len(this.blocks[this.index(p)] ?? { r: [] }))];
  }
  read() { if (this.drawing || this.composing) return; const s = getSelection(); if (!s.rangeCount || !this.flow.contains(s.anchorNode) || !this.flow.contains(s.focusNode)) return; const a = this.place(s.anchorNode, s.anchorOffset), b = this.place(s.focusNode, s.focusOffset); if (!a || !b) return; const was = this.sel.join(); this.sel = [a, b]; if (was !== this.sel.join()) { this.look = null; this.app.key = null; this.app.sync(); } }
  spot([i, o]) { const p = this.flow.children[i]; if (!p) return null; if (p.matches(".ow-fig")) return [p, 0]; const w = document.createTreeWalker(p, NodeFilter.SHOW_TEXT); let t, last; while (t = w.nextNode()) { if (o <= t.length) return [t, o]; o -= t.length; last = t; } return last ? [last, last.length] : [p, 0]; }
  ranges([i, a], [j, b]) { const r = document.createRange(), s = this.spot([i, a]), e = this.spot([j, b]); if (!s || !e) return null; r.setStart(...s); r.setEnd(...e); return r; }
  // it goes to the browser when the text has the keyboard; otherwise it is only marked
  show() { if (document.activeElement !== this.flow) return this.kept(); const a = this.spot(this.sel[0]), b = this.spot(this.sel[1]), s = getSelection(); if (!a || !b) return; if (s.anchorNode !== a[0] || s.anchorOffset !== a[1] || s.focusNode !== b[0] || s.focusOffset !== b[1]) s.setBaseAndExtent(...a, ...b); }
  kept() { const H = CSS.highlights; if (!H) return; if (document.activeElement === this.flow || this.empty) return H.delete("ow-kept"); const r = this.ranges(...this.range); r && H.set("ow-kept", new Highlight(r)); }
  focus() { this.flow.focus({ preventScroll: true }); this.show(); }
  pick(i) { this.fig = i; [...this.flow.querySelectorAll(".ow-fig")].forEach(g => g.classList.toggle("sel", this.index(g) === i)); if (i >= 0) this.sel = [[i, 0], [i, 0]]; this.app.sync(); }

  // ---- drawing
  styles() { this.css.textContent = Object.entries(this.doc.styles).map(([n, s]) => `.ow-flow > .${styleName(n)}{--above:0px;--below:0px;--left:0px;--right:0px;--first:0px;${block(s)};${css(s)}}`).join("\n").replaceAll("'", '"'); }
  html(b) { if (b.fig) return ""; const st = this.style(b), t = b.r.map(r => span(r, st)).join(""); return t ? t + (textOf(b).endsWith("\n") ? "<br>" : "") : "<br>"; }
  draw() {
    this.drawing = true; const { flow, blocks } = this, st = JSON.stringify(this.doc.styles); if (st !== this.st) { this.st = st; this.styles(); } const old = new Map([...flow.children].map(e => [e.dataset.id, e])); let at = flow.firstChild;
    for (const b of blocks) {
      const j = JSON.stringify(b) + (b.fig ? "" : [this.style(b).z, this.style(b).whole]); let el = old.get(b.id); old.delete(b.id); const fig = !!b.fig; if (!el || el.matches(".ow-fig") !== fig) { el?.remove(); el = h(fig ? `<figure class="ow-fig" contenteditable="false"></figure>` : "<p></p>"); el.dataset.id = b.id; el.j = null; }
      if (el.j !== j) { el.j = j; if (fig) { el.innerHTML = b.fig === "plan" ? plan() : b.fig === "toc" ? `<nav></nav>` : `<img alt="" src="${b.fig}">`; el.style.setProperty("--w", b.w ?? 1); el.classList.toggle("toc", b.fig === "toc"); el.querySelector("img")?.addEventListener("load", () => this.layout(), { once: true }); } else { el.className = `ow-p ${styleName(b.s)}`; el.style.cssText = block(b.a); el.innerHTML = this.html(b); if (b.a.list) el.dataset.list = b.a.list; else delete el.dataset.list; el.style.setProperty("--level", b.a.level ?? 0); el.classList.toggle("whole", !!(b.a.whole ?? this.style(b).whole)); } }
      if (el !== at) flow.insertBefore(el, at); else at = at.nextSibling;
    }
    for (const e of old.values()) e.remove(); this.number(); this.layout(); this.drawing = false; this.show(); this.seek();
  }
  // the numbers of the headings and of the lists
  number() { const c = [0, 0, 0], L = []; let was = false; this.blocks.forEach((b, i) => { const el = this.flow.children[i], lv = !b.fig && this.style(b).level; let n = ""; if (lv && said(b)) { c[lv - 1]++; c.fill(0, lv); n = c.slice(0, lv).join("."); b.n = n; } else delete b.n; if (b.a?.list) { const k = b.a.level ?? 0; if (!was) L.length = 0; L.length = k + 1; L[k] = (L[k] ?? 0) + 1; n = b.a.list === "1." ? L[k] + "." : b.a.list === "a." ? String.fromCharCode(96 + (L[k] - 1) % 26 + 1) + "." : ["•", "◦", "▪"][k % 3]; was = true; } else was = false; if (el.dataset.n !== n) n ? el.dataset.n = n : delete el.dataset.n; }); }
  get geo() { const p = this.doc.page; let [W, H] = SIZES[p.size] ?? SIZES.A4; if (p.land) [W, H] = [H, W]; const [side, top, low] = MARGINS[p.margin] ?? MARGINS.Normal; return { W, H, side, top, body: H - top - low, S: H + GAP }; }
  // which page something is on, and where the first line of a paragraph is
  first(el) { if (el.matches(".ow-fig")) return el.offsetTop; const s = this.spot([this.index(el), 0]), r = document.createRange(); if (s[0].nodeType !== 3) return el.offsetTop + this.pad(el); r.setStart(s[0], 0); r.setEnd(s[0], Math.min(1, s[0].length)); return (r.getBoundingClientRect().top - this.flow.getBoundingClientRect().top) / this.scale; }
  pad(el) { return parseFloat(getComputedStyle(el).paddingTop); }
  get scale() { return this.sheet.getBoundingClientRect().width / this.sheet.offsetWidth || 1; }
  layout() {
    const { mode, sheet, flow, blocks, floats } = this, els = [...flow.children], z = this.app.zoom; if (!els.length || !this.el.clientWidth) return; for (const e of els) { if (e.push) { e.style.removeProperty("--push"); e.push = 0; } if (e.style.translate) e.style.translate = ""; } sheet.dataset.mode = mode;
    if (mode === "none") { const W = this.app.phone ? this.el.clientWidth / z : Math.min(880, this.el.clientWidth / z); sheet.style.cssText = `width:${W}px;--side:${this.app.phone ? 18 : 60}px;--top:${this.app.phone ? 18 : 40}px`; flow.style.width = ""; this.count = 1; this.pages.replaceChildren(h(`<div class="ow-page" style="inset:0"></div>`)); this.on = els.map(() => 1); this.tocs(); sheet.style.height = flow.offsetHeight + (this.app.phone ? 36 : 80) + "px"; return this.fitted(W, sheet.offsetHeight); }
    const g = this.geo, { W, H, S, body } = g, two = mode === "facing"; sheet.style.cssText = `width:${W}px;--side:${g.side}px;--top:${g.top}px;--body:${body}px`; flow.style.width = W - 2 * g.side + "px"; const need = n => { while (floats.children.length < 2 * n) floats.append(h("<i></i>"), h("<b></b>")); }; floats.style.cssText = `--body:${body}px;--gap:${S - body}px`; need(blocks.length > 60 ? 12 : 4); this.tocs(); for (const e of els) if (two || e.classList.contains("whole") || e.classList.contains("long")) e.classList.toggle("long", !e.matches(".ow-fig") && e.offsetHeight > body - 4);   // (what is longer than a page has to be split)
    const page = y => Math.max(0, Math.floor((y + 4) / S)), push = (i, p) => { const e = els[i], top = e.offsetTop + this.pad(e); e.push = Math.max(0, p * S - top); e.style.setProperty("--push", e.push + "px"); };
    // a heading goes with what follows it, and what has a page break before it starts a page
    blocks.forEach((b, i) => { if (b.a?.brk) push(i, page(this.first(els[i])) + (this.first(els[i]) % S > 1 ? 1 : 0)); else if (i && i < els.length - 1 && !b.fig && (b.a.keep ?? this.style(b).keep) && !(blocks[i - 1].a?.keep ?? (!blocks[i - 1].fig && this.style(blocks[i - 1]).keep))) { let j = i + 1; while (j < els.length - 1 && !blocks[j].fig && this.style(blocks[j]).keep) j++; const p = page(this.first(els[j])); if (page(this.first(els[i])) < p) push(i, p); } });
    const tall = flow.offsetHeight, last = els.at(-1), end = last.offsetTop + last.offsetHeight - parseFloat(getComputedStyle(last).paddingBottom); this.count = page(end - 2) + 1; if (this.count * 2 > floats.children.length - 2 && this.count < 600) { need(this.count + 4); return this.layout(); }
    const tops = els.map(e => e.offsetTop + this.pad(e)); this.on = els.map((e, i) => { let p = page(tops[i]); if (tops[i] % S >= body - 8) p++; return p + 1; });
    if (two) els.forEach((e, i) => { const k = this.on[i] - 1; if (k) e.style.translate = `${k % 2 * (W + GAP)}px ${((k >> 1) - k) * S}px`; });
    const all = [...this.pages.children].slice(0, this.count); while (all.length < this.count) all.push(h(`<div class="ow-page"><span></span></div>`)); if (!all[0]?.firstChild) all[0] = h(`<div class="ow-page"><span></span></div>`);
    all.forEach((p, k) => { p.style.cssText = `left:${two ? k % 2 * (W + GAP) : 0}px;top:${(two ? k >> 1 : k) * S}px;width:${W}px;height:${H}px`; const t = this.doc.page.header; p.firstChild.textContent = t ? `${t} ${k + 1}` : ""; }); this.pages.replaceChildren(...all);
    const rows = two ? Math.ceil(this.count / 2) : this.count, HH = rows * S - GAP; sheet.style.height = HH + "px"; this.fitted(two ? 2 * W + GAP : W, HH);
  }
  tocs() { for (const [i, e] of [...this.flow.children].entries()) if (e.matches(".toc")) { const rows = this.heads().map(({ b, i: k, lv }) => `<div style="--l:${lv - 1}"><span>${esc(b.n + "  " + said(b))}</span><i></i><span>${this.on?.[k] ?? 1}</span></div>`).join(""); if (e.firstChild.innerHTML !== rows) { e.firstChild.innerHTML = rows; if (this.on) requestAnimationFrame(() => this.layout()); } } }
  heads() { return this.blocks.map((b, i) => ({ b, i, lv: b.fig ? 0 : this.style(b).level })).filter(x => x.lv && said(x.b)); }
  fitted(W, H) { const z = this.app.zoom, d = this.desk.style, x = this.app.left0(W * z); d.setProperty("--z", z); d.setProperty("--x", x + "px"); d.width = W * z + "px"; d.height = H * z + "px"; this.wide = W; this.high = H; this.app.laid(); }
  // where a place is on the screen, in pixels of the view as it scrolls
  box(at) { const r = this.ranges(at, at); if (!r) return null; let b = r.getClientRects()[0]; if (!b || !b.height) { const e = this.flow.children[at[0]]; if (!e) return null; b = e.getBoundingClientRect(); b = { left: b.left, top: b.top + this.pad(e) * this.scale, height: 18 * this.scale }; } const v = this.el.getBoundingClientRect(), k = v.width / this.el.offsetWidth || 1; return { x: (b.left - v.left) / k + this.el.scrollLeft, y: (b.top - v.top) / k + this.el.scrollTop, h: b.height / k }; }
  seek() { if (document.activeElement !== this.flow || this.still) return; const b = this.box(this.sel[1]), v = this.el; if (!b) return; if (b.y < v.scrollTop + 6) v.scrollTop = b.y - 30; else if (b.y + b.h > v.scrollTop + v.clientHeight - 6) v.scrollTop = b.y + b.h - v.clientHeight + 40; }

  // ---- changes. change(name, key, f): f works on the document, and what it returns is the new place
  change(label, key, f) { this.app.mark(label, key); const at = f(); if (at) this.sel = Array.isArray(at[0]) ? at : [at, at]; this.clamp(); this.draw(); this.app.changed(); }
  // without what is between two places
  cutOut([i, a], [j, b]) { const B = this.blocks; if (i === j) { if (!B[i].fig) put(B[i], a, b, []); return [i, a]; } const s = B[i], e = B[j], tail = e.fig ? [] : cut(e, b, len(e)); if (s.fig) { B.splice(i, j - i + (e.fig ? 1 : 0), ...e.fig ? [para("Body Text")] : []); if (!e.fig) { put(B[i], 0, b, []); } return [i, 0]; } s.r = tidy([...cut(s, 0, a), ...tail]); B.splice(i + 1, j - i); return [i, a]; }
  // the same while changes are recorded: it stays, crossed out. What comes back is the place before it, or after it
  take([i, a], [j, b], after) { if (!this.app.rec) return this.cutOut([i, a], [j, b]); let at = [i, a]; for (let k = i; k <= j; k++) { const B = this.blocks[k]; if (B.fig) continue; const x = k === i ? a : 0, z = k === j ? b : len(B), r = strike(cut(B, x, z)); put(B, x, z, r); if (after) at = [k, x + r.reduce((n, y) => n + y.t.length, 0)]; } return at; }
  add(b, o, runs) { put(b, o, o, this.app.rec ? runs.map(r => ({ ...r, x: "+" })) : runs); }
  swap(b, a, z, runs) { const gone = this.app.rec ? strike(cut(b, a, z)) : [], at = a + len({ r: gone }); put(b, a, z, gone); this.add(b, at, runs); return at + len({ r: runs }); }
  remove(after) { this.change("Delete", null, () => this.take(...this.range, after)); }
  type(t, key = "type") { this.change("Typing", key, () => { const [a, b] = this.range; let [i, o] = this.empty ? a : this.take(a, b, true); if (this.blocks[i].fig) { this.blocks.splice(i + 1, 0, para("Body Text")); i++; o = 0; } const B = this.blocks[i]; this.add(B, o, [{ ...lookAt(B, o), ...this.look, t }]); if (this.look) for (const r of B.r) for (const k in r) if (r[k] == null) delete r[k]; return [i, o + t.length]; }); this.auto(t); }
  // "- " and "1. " at the start make a list
  auto(t) { if (t !== " ") return; const [i, o] = this.sel[0], b = this.blocks[i], m = !b.a.list && !this.style(b).level && /^(-|\*|1\.) $/.exec(textOf(b).slice(0, o)); if (m) this.change("List", null, () => { put(b, 0, o, []); b.a.list = m[1] === "1." ? "1." : "•"; return [i, 0]; }); }
  enter() { this.change("New Paragraph", null, () => { let [i, o] = this.empty ? this.sel[0] : this.take(...this.range, true); const b = this.blocks[i]; if (b.fig) { this.blocks.splice(i + 1, 0, para("Body Text")); return [i + 1, 0]; } if (b.a.list && !len(b)) { delete b.a.list; delete b.a.level; return [i, 0]; } const end = o === len(b), { brk, ...a } = b.a, n = { id: id(), s: end && this.style(b).next || b.s, a: end && this.style(b).next ? {} : a, r: cut(b, o, len(b)) }; b.r = cut(b, 0, o); if (!o && !end) { n.s = b.s; } this.blocks.splice(i + 1, 0, n); return [i + 1, 0]; }); }
  input(e) {
    if (this.composing || e.inputType === "insertCompositionText") return; e.preventDefault(); this.read(); const t = e.inputType;
    if (t === "insertText" && e.data) return this.type(e.data); if (t === "insertReplacementText") { const d = e.data ?? e.dataTransfer?.getData("text/plain"), r = e.getTargetRanges()[0]; if (d && r) { this.sel = [this.place(r.startContainer, r.startOffset), this.place(r.endContainer, r.endOffset)]; this.type(d, null); } return; }
    if (t === "insertParagraph") return this.enter(); if (t === "insertLineBreak") return this.type("\n", null); if (t === "historyUndo") return this.app.step(-1); if (t === "historyRedo") return this.app.step(1); const f = { formatBold: "b", formatItalic: "i", formatUnderline: "u" }[t]; if (f) return this.app.flip(f); if (!t.startsWith("delete")) return;
    if (this.fig >= 0) return this.unfig(); const back = !t.includes("Forward"); if (!this.empty) return this.remove(!back); const [i, o] = this.sel[0], b = this.blocks[i];
    if (back && !o) { if (b.a?.list) return this.change("No List", null, () => { if (b.a.level) b.a.level--; else delete b.a.list; }); if (b.a?.brk) return this.change("Delete Page Break", null, () => { delete b.a.brk; }); if (!i) return; if (this.blocks[i - 1].fig) return this.pick(i - 1); return this.change("Delete", null, () => { const n = len(this.blocks[i - 1]); if (!n) { this.blocks.splice(i - 1, 1); return [i - 1, 0]; } return this.cutOut([i - 1, n], [i, 0]); }); }
    if (!back && o === len(b)) { if (i === this.blocks.length - 1) return; if (this.blocks[i + 1].fig) return this.pick(i + 1); return this.change("Delete", null, () => { this.blocks[i + 1].a.brk = undefined; return this.cutOut([i, o], [i + 1, 0]); }); }
    const r = e.getTargetRanges()[0]; let a = r && this.place(r.startContainer, r.startOffset), z = r && this.place(r.endContainer, r.endOffset); if (!a || !z || a.join() === z.join()) { a = [i, back ? o - 1 : o]; z = [i, back ? o : o + 1]; } if (a[0] !== i) a = [i, 0]; if (z[0] !== i) z = [i, len(b)]; this.change("Delete", "delete", () => this.take(a, z, !back));
  }
  unfig() { const i = this.fig; if (!(i >= 0)) return; this.fig = -1; this.change("Delete Picture", null, () => { this.blocks.splice(i, 1); if (!this.blocks.length) this.blocks.push(para("Body Text")); return [Math.max(0, i - 1), 1e9]; }); }
  // what the browser wrote itself, as the keyboard of a phone does
  absorb(end) {
    const s = getSelection(), p = s.anchorNode && (s.anchorNode.nodeType === 1 ? s.anchorNode : s.anchorNode.parentElement).closest(".ow-flow > *"); if (!p) return end && this.draw(); const i = this.index(p), b = this.blocks[i]; if (!b || b.fig) return; const was = textOf(b), now = p.textContent; if (was === now) { if (end) { p.j = null; this.draw(); } return; }
    let a = 0, z = 0; while (a < was.length && a < now.length && was[a] === now[a]) a++; while (z < was.length - a && z < now.length - a && was.at(-1 - z) === now.at(-1 - z)) z++; const at = this.place(s.anchorNode, s.anchorOffset); this.app.mark("Typing", "type"); const add = [{ ...lookAt(b, a), ...this.look, t: now.slice(a, now.length - z) }], held = this.swap(b, a, was.length - z, add) - a - len({ r: add }); if (!this.composing || end) { const r = document.createRange(); r.setStart(p, 0); r.setEnd(s.anchorNode, s.anchorOffset); const o = r.toString().length + held; this.sel = [[i, o], [i, o]]; p.j = null; this.draw(); } this.app.changed();
  }
  key(e) {
    if (e.key === "Tab" && !e.ctrlKey && !e.altKey) { e.preventDefault(); const b = this.blocks[this.range[0][0]]; if (b.a?.list) this.app.indent(e.shiftKey ? -1 : 1); else if (!e.shiftKey) this.type("\t", null); return; }
    if (this.fig >= 0 && ["Backspace", "Delete"].includes(e.key)) { e.preventDefault(); return this.unfig(); } if (this.fig >= 0 && e.key.length === 1 || e.key.startsWith("Arrow")) this.fig >= 0 && this.pick(-1);
    if ((e.ctrlKey || e.metaKey) && e.key === "Enter") { e.preventDefault(); e.stopPropagation(); this.app.run("break"); }
  }

  // ---- the clipboard
  pieces() { const [a, b] = this.range, B = this.blocks; return B.slice(a[0], b[0] + 1).map((x, k, all) => x.fig ? x : { ...x, r: cut(x, k ? 0 : a[1], k === all.length - 1 ? b[1] : len(x)).filter(r => r.x !== "-").map(({ x: _, ...r }) => r) }); }
  copy(e) { e.preventDefault(); if (this.empty && !(this.fig >= 0)) return; const p = this.fig >= 0 ? [this.blocks[this.fig]] : this.pieces(), t = p.map(textOf).join("\n"); this.app.clip = { t, p: structuredClone(p) }; e.clipboardData.setData("text/plain", t); e.clipboardData.setData("text/html", p.map(b => `<p>${this.html(b)}</p>`).join("")); }
  cut(e) { this.copy(e); this.fig >= 0 ? this.unfig() : this.empty || this.remove(); }
  paste(e) { e.preventDefault(); const f = [...e.clipboardData.files].find(f => f.type.startsWith("image/")); if (f) return this.app.picture(f); this.put(e.clipboardData.getData("text/plain")); }
  put(t, plain) {
    const c = this.app.clip; if (!t && !c) return; const p = c && !plain && (!t || t === c.t) ? structuredClone(c.p).map(b => ({ ...b, id: id() })) : (t || c.t).replace(/\r/g, "").split("\n").map(x => ({ x })), look = lookAt(this.blocks[this.range[0][0]], this.range[0][1]); if (p[0].x !== undefined && p.length === 1) return this.type(p[0].x, null);
    this.change("Paste", null, () => { let [i, o] = this.empty ? this.range[0] : this.take(...this.range, true); const B = this.blocks; let b = B[i]; if (b.fig) { B.splice(++i, 0, b = para("Body Text")); o = 0; } const all = p.map(q => q.x === undefined ? q : { id: id(), s: b.s, a: {}, r: q.x ? [{ ...look, t: q.x }] : [] }).map(q => q.fig || !this.app.rec ? q : { ...q, r: q.r.map(r => ({ ...r, x: "+" })) }), tail = cut(b, o, len(b));
      if (all.length === 1 && !all[0].fig) { put(b, o, o, all[0].r); return [i, o + len(all[0])]; } b.r = cut(b, 0, o); const one = all[0]; if (!one.fig) { if (!len(b)) { b.s = one.s; b.a = one.a; } b.r = tidy([...b.r, ...one.r]); all.shift(); } const last = all.at(-1), n = last.fig ? 0 : len(last); if (last.fig) { if (tail.length) all.push({ id: id(), s: b.s, a: {}, r: tail }); } else last.r = tidy([...last.r, ...tail]); B.splice(i + 1, 0, ...all); return [i + all.length, n]; });
  }
}
