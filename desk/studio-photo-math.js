// The numbers behind a raw photo, as the program has them: the light of a white balance (GradeMath), the curves
// (PCHIP), what a crop keeps (CropMath, DragConstraints), and the size of the photo.
export const W = 1600, H = 1067, clampTo = (v, a, b) => Math.min(b, Math.max(a, v));
const inv = m => { const [a, b, c, d, e, f, g, h, i] = m, t = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g); return [e * i - f * h, c * h - b * i, b * f - c * e, f * g - d * i, a * i - c * g, c * d - a * f, d * h - e * g, b * g - a * h, a * e - b * d].map(v => v / t); };
const mul = (m, n) => m.map((_, k) => { const r = k - k % 3, c = k % 3; return m[r] * n[c] + m[r + 1] * n[c + 3] + m[r + 2] * n[c + 6]; }), on = (m, v) => [0, 3, 6].map(r => m[r] * v[0] + m[r + 1] * v[1] + m[r + 2] * v[2]);

// the camera: XYZ to its colors, and from its colors to linear sRGB
const CAM = [1.0405, -.3755, -.127, -.5461, 1.3787, .1793, -.104, .2015, .6785], XYZ = [.4124564, .3575761, .1804375, .2126729, .7151522, .072175, .0193339, .119192, .9503041];
const seen = mul(CAM, XYZ); for (let r = 0; r < 9; r += 3) { const s = seen[r] + seen[r + 1] + seen[r + 2]; for (let c = 0; c < 3; c++) seen[r + c] /= s; } export const TO_RGB = inv(seen);

// Robertson's isotherms: mireds, u, v, slope
const ISO = [[0, .18006, .26352, -.24341], [10, .18066, .26589, -.25479], [20, .18133, .26846, -.26876], [30, .18208, .27119, -.28539], [40, .18293, .27407, -.3047], [50, .18388, .27709, -.32675], [60, .18494, .28021, -.35156], [70, .18611, .28342, -.37915], [80, .1874, .28668, -.40955], [90, .1888, .28997, -.44278], [100, .19032, .29326, -.47888], [125, .19462, .30141, -.58204], [150, .19962, .30921, -.70471], [175, .20525, .31647, -.84901], [200, .21142, .32312, -1.0182], [225, .21807, .32909, -1.2168], [250, .22511, .33439, -1.4512], [275, .23247, .33904, -1.7298], [300, .2401, .34308, -2.0637], [325, .24792, .34655, -2.4681], [350, .25591, .34951, -2.9641], [375, .264, .352, -3.5814], [400, .27218, .35407, -4.3633], [425, .28039, .35577, -5.3762], [450, .28863, .35714, -6.7262], [475, .29685, .35823, -8.5955], [500, .30505, .35907, -11.324], [525, .3132, .35968, -15.628], [550, .32129, .36011, -23.325], [575, .32931, .36038, -40.77], [600, .33724, .36051, -116.45]], LAST = ISO.length - 1;
const across = i => { const l = Math.hypot(1, i[3]); return [1 / l, i[3] / l]; }, between = (p, q, f) => { const x = p[0] * f + q[0] * (1 - f), y = p[1] * f + q[1] * (1 - f), l = Math.hypot(x, y); return [x / l, y / l]; };
// what the sensor's colors are multiplied by, for a light of so many kelvin
export function multipliers(kelvin, tint) { const r = clampTo(1e6 / kelvin, 0, 600); let i = 0; while (i < LAST - 1 && r >= ISO[i + 1][0]) i++; const a = ISO[i], b = ISO[i + 1], f = (b[0] - r) / (b[0] - a[0]), d = between(across(a), across(b), f), u = a[1] * f + b[1] * (1 - f) - d[0] * tint / 3000, v = a[2] * f + b[2] * (1 - f) - d[1] * tint / 3000, x = 1.5 * u / (u - 4 * v + 2), y = v / (u - 4 * v + 2), c = on(CAM, [x / y, 1, (1 - x - y) / y]); return c.map(k => Math.max(c[1], 1e-6) / Math.max(k, 1e-6)); }
export function lightOf(m) {
  const [X, Y, Z] = on(inv(CAM), [m[1] / m[0], 1, m[1] / m[2]]), s = X + Y + Z, x = X / s, y = Y / s, u = 2 * x / (1.5 - x + 6 * y), v = 3 * y / (1.5 - x + 6 * y); let far = 0, dir = [0, 0];
  for (let i = 1; i <= LAST; i++) { const b = ISO[i], d = across(b), away = -(u - b[1]) * d[1] + (v - b[2]) * d[0]; if (away > 0 && i < LAST) { far = away; dir = d; continue; } const a = ISO[i - 1], past = -Math.min(away, 0), f = i === 1 ? 0 : past / (far + past), e = between(dir, d, f); return { temp: clampTo(Math.round(1e5 / (a[0] * f + b[0] * (1 - f))) * 10, 2e3, 12e3), tint: clampTo(Math.round(((u - a[1] * f - b[1] * (1 - f)) * e[0] + (v - a[2] * f - b[2] * (1 - f)) * e[1]) * -3000), -150, 150) }; }
}
export const SHOT = { temp: 5300, tint: 8 };

// a curve through its points that never overshoots
export function curve(pts) {
  const n = pts.length, d = [], w = []; for (let i = 0; i < n - 1; i++) { w[i] = Math.max(1e-6, pts[i + 1][0] - pts[i][0]); d[i] = (pts[i + 1][1] - pts[i][1]) / w[i]; }
  const end = (a, b, p, q) => { const m = ((2 * a + b) * p - a * q) / (a + b); return m * p <= 0 ? 0 : p * q <= 0 && Math.abs(m) > 3 * Math.abs(p) ? 3 * p : m; }, m = pts.map((_, i) => n < 3 ? d[0] : i === 0 ? end(w[0], w[1], d[0], d[1]) : i === n - 1 ? end(w[n - 2], w[n - 3], d[n - 2], d[n - 3]) : d[i - 1] * d[i] <= 0 ? 0 : (a => { const b = w[i] + 2 * w[i - 1]; return (a + b) / (a / d[i - 1] + b / d[i]); })(2 * w[i] + w[i - 1]));
  return x => { if (x <= pts[0][0]) return pts[0][1]; if (x >= pts[n - 1][0]) return pts[n - 1][1]; let i = 0; while (x > pts[i + 1][0]) i++; const t = (x - pts[i][0]) / w[i], s = 1 - t; return (1 + 2 * t) * s * s * pts[i][1] + t * s * s * w[i] * m[i] + t * t * (3 - 2 * t) * pts[i + 1][1] - t * t * s * w[i] * m[i + 1]; };
}
export const straight = pts => pts.every(([x, y]) => Math.abs(x - y) < 1e-6);

// ---- crop. Boxes are { x, y, w, h } in pixels of the photo
export const ratio = (a, w = W, hh = H) => { if (a === "Original") return w / hh; const [p, q] = a.split(":").map(Number); return p > 0 && q > 0 ? p / q : 0; };
export function unturned([x, y], a) { const r = -a * Math.PI / 180, c = Math.cos(r), s = Math.sin(r), X = x - W / 2, Y = y - H / 2; return [W / 2 + X * c - Y * s, H / 2 + X * s + Y * c]; }
const corners = b => [[b.x, b.y], [b.x + b.w, b.y], [b.x + b.w, b.y + b.h], [b.x, b.y + b.h]], mid = b => [b.x + b.w / 2, b.y + b.h / 2];
export function fitTurned(b, a, [ox, oy]) { if (!a) return b; const [fx, fy] = unturned([ox, oy], a); let s = 1; const room = (at, d, end) => { if (d > 1e-12) s = Math.min(s, (end - at) / d); else if (d < -1e-12) s = Math.min(s, at / -d); }; for (const c of corners(b)) { const [x, y] = unturned(c, a); room(fx, x - fx, W); room(fy, y - fy, H); } s = Math.max(0, s); return { x: ox + (b.x - ox) * s, y: oy + (b.y - oy) * s, w: b.w * s, h: b.h * s }; }
// what a Crop keeps of the photo
export function kept(p) { const w0 = clampTo(p.size[0], 1, W), h0 = clampTo(p.size[1], 1, H); let b = { x: clampTo(p.at[0], 0, W - w0), y: clampTo(p.at[1], 0, H - h0), w: w0, h: h0 }; const r = ratio(p.aspect), a = p.straighten; if (r && Math.abs(b.w - b.h * r) > 1 + r) { const w = Math.min(b.w, b.h * r), h = w / r, [x, y] = mid(b); b = { x: x - w / 2, y: y - h / 2, w, h }; } if (!a) return b; const [x, y] = unturned(mid(b), a), [mx, my] = unturned([clampTo(x, 0, W), clampTo(y, 0, H)], -a); b.x = mx - b.w / 2; b.y = my - b.h / 2; return fitTurned(b, a, [mx, my]); }
// a grip of the box (0, .5 or 1 on each axis) taken to x, y. ctrl: in proportion, shift: about the middle
export function grip(s, ax, ay, x, y, r, a, { ctrl, shift } = {}) {
  const corner = ax !== .5 && ay !== .5, [mx, my] = mid(s), hx = shift || r && ax === .5 ? mx : ax === 0 ? s.x + s.w : s.x, hy = shift || r && ay === .5 ? my : ay === 0 ? s.y + s.h : s.y; if (!r && corner && ctrl) r = s.w / s.h; let b;
  if (!r) { const span = (free, k, h0, len, v, o, end) => { if (!free) return [o, len]; v = clampTo(v, 0, end); const d = Math.max(1, k ? v - h0 : h0 - v); if (shift) { const half = Math.min(d, h0, end - h0); return [h0 - half, half * 2]; } return k ? [h0, Math.min(d, end - h0)] : [h0 - d, d]; }; const [bx, bw] = span(ax !== .5, ax, hx, s.w, x, s.x, W), [by, bh] = span(ay !== .5, ay, hy, s.h, y, s.y, H); b = { x: bx, y: by, w: bw, h: bh }; }
  else { const k = shift ? 2 : 1, aw = ax === .5 ? 0 : Math.max(1, (ax ? x - hx : hx - x) * k), ah = ay === .5 ? 0 : Math.max(1, (ay ? y - hy : hy - y) * k); let w = !corner ? (ay === .5 ? aw : ah * r) : Math.abs(aw - s.w) >= Math.abs(ah * r - s.w) ? aw : ah * r; const mx = shift || ax === .5, my = shift || ay === .5, most = Math.min(mx ? 2 * Math.min(hx, W - hx) : ax ? W - hx : hx, r * (my ? 2 * Math.min(hy, H - hy) : ay ? H - hy : hy)); w = Math.min(w, most); const h = w / r; b = { x: mx ? hx - w / 2 : ax ? hx : hx - w, y: my ? hy - h / 2 : ay ? hy : hy - h, w, h }; }
  return fitTurned(b, a, [hx, hy]);
}
