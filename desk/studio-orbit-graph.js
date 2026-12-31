// The nodes of the poster: wires of the scene in the color of 3D, the frames behind the cards, and small pictures on more of them.
import { h, esc } from "./kit.js";
import { KINDS } from "./studio-doc.js";
import { Graph } from "./studio-graph.js";
import { FRAMES } from "./studio-orbit-doc.js";

export class Nodes extends Graph {
  constructor(app) {
    super(app); this.frames = FRAMES.map(([name, col, x, y, w, hh]) => { const el = h(`<div class="o-frame" style="--c:${col};width:${w}px;height:${hh}px"><b>${esc(name)}</b></div>`); return { el, x, y }; }); this.back.after(...this.frames.map(f => f.el)); this.el.querySelectorAll(".s-top > .x-tool")[1].hidden = true;
  }
  pic(n) { return this.app.pics && !n.folded && (KINDS[n.kind].pic || n.kind === "canvas" || n.kind === "aberration" || n.kind === "vignette"); }
  rows(n) { const r = super.rows(n), k = KINDS[n.kind]; if (k.takes && !k.many && r.into[0]) r.into[0].says = k.takes[0]; if (k.sink) r.out = ""; if (k.many && k.takes) r.into.forEach(i => { if (!i.link) i.says = k.takes[0]; }); if (KINDS[n.kind].flow === "3D") r.out = "Object"; return r; }
  draw() {
    super.draw(); for (const [id, c] of this.cards) { const n = this.doc.node(id), k = KINDS[n.kind]; c.querySelectorAll(".s-dot").forEach(d => { const three = d.dataset.dot === "out" ? k.flow === "3D" : k.takes?.[1] === "3D"; d.classList.toggle("three", three); d.hidden = !!k.sink && d.dataset.dot === "out"; if (three) d.dataset.says = d.dataset.dot === "out" ? "3D output" : "3D input"; }); c.querySelector(".rows > .out").textContent = k.sink ? "" : k.flow === "3D" ? "Object" : "Output"; }
    this.app.copies?.();
  }
  put() { super.put(); const { z } = this.cam; for (const f of this.frames ?? []) { const p = this.view(f); f.el.style.transform = `translate(${p.x}px,${p.y}px) scale(${z})`; } }
  wire() { super.wire(); for (const l of this.doc.links) this.wires.get(l.id)?.classList.toggle("three", KINDS[this.doc.node(l.from).kind].flow === "3D"); }
  twice(e) { const n = this.doc.node(e.target.closest(".s-card")?.dataset.id); if (n && !e.target.closest(".s-dot, .fold") && (n.kind === "canvas" || n.kind === "orbCamera")) { this.app.enter(n.kind === "orbCamera" ? n.id : null); return this.app.show("preview"); } super.twice(e); }
  tidy() {}
}
