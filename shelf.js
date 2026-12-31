// The shelf of new features: it is a list that scrolls sideways, the arrows turn it by as many kinds as are seen, and the names of
// the kinds under it go to theirs and say which ones are seen. (At an end an arrow is not `disabled`: it would lose the focus.)
const shelf = document.querySelector(".shelf"), kinds = [...shelf.children], names = [...document.querySelectorAll(".kinds a")], [back, forth] = document.querySelectorAll(".turn button");
const step = () => kinds[1].offsetLeft - kinds[0].offsetLeft, seen = () => Math.max(1, Math.round((shelf.clientWidth + 1) / step() - .3)), at = () => Math.round(shelf.scrollLeft / step());
const go = i => shelf.scrollTo({ left: i * step(), behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth" });
const mark = () => { const i = at(), n = seen(); names.forEach((a, k) => k >= i && k < i + n ? a.setAttribute("aria-current", "true") : a.removeAttribute("aria-current")); back.ariaDisabled = shelf.scrollLeft < 2; forth.ariaDisabled = shelf.scrollLeft > shelf.scrollWidth - shelf.clientWidth - 2; };
let to = null; const turn = d => { to = Math.max(0, Math.min(kinds.length - seen(), (to ?? at()) + d * seen())); go(to); };
back.addEventListener("click", () => turn(-1)); forth.addEventListener("click", () => turn(1)); shelf.addEventListener("scrollend", () => { to = null; });
names.forEach((a, i) => a.addEventListener("click", e => { e.preventDefault(); to = null; go(i); }));
let raf = 0; shelf.addEventListener("scroll", () => { raf ||= requestAnimationFrame(() => { raf = 0; mark(); }); }, { passive: true }); new ResizeObserver(mark).observe(shelf); mark();
