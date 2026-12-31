// Plasma's colors for a scheme and an accent, computed as its applyScheme does it (kcms/colors/colorsapplicator.cpp): backgrounds and texts lean
// towards the accent in OKLab, the accent itself is darkened or lightened until it can be read as text.
import { SCHEME } from "./scheme.js";
const mul = (m, v) => m.map(r => r[0] * v[0] + r[1] * v[1] + r[2] * v[2]), clip = x => Math.max(0, Math.min(1, x));
const RGB_LMS = [[.4122214708, .5363325363, .0514459929], [.2119034982, .6806995451, .1073969566], [.0883024619, .2817188376, .6299787005]];
const LMS_LAB = [[.2104542553, .793617785, -.0040720468], [1.9779984951, -2.428592205, .4505937099], [.0259040371, .7827717662, -.808675766]];
const LAB_LMS = [[1, .3963377774, .2158037573], [1, -.1055613458, -.0638541728], [1, -.0894841775, -1.291485548]];
const LMS_RGB = [[4.0767416621, -3.3077115913, .2309699292], [-1.2684380046, 2.6097574011, -.3413193965], [-.0041960863, -.7034186147, 1.707614701]];
const lab = c => mul(LMS_LAB, mul(RGB_LMS, c.map(v => (v /= 255) <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4)).map(Math.cbrt));
export function tint([r, g, b, a], accent, k) {
  const [L, ...x] = lab([r, g, b]), y = lab(accent), c = mul(LMS_RGB, mul(LAB_LMS, [L, x[0] + (y[1] - x[0]) * k, x[1] + (y[2] - x[1]) * k]).map(v => v ** 3));
  const o = c.map(clip).map(v => Math.round(255 * (v <= .0031308 ? 12.92 * v : 1.055 * v ** (1 / 2.4) - .055))); return a == null ? o : [...o, a];
}
// KColorUtils: luma, contrast, darken and lighten by half, in KHCY
const Y = [.2126, .7152, .0722], lin = c => c.map(v => (v / 255) ** 2.2), lumag = c => c[0] * Y[0] + c[1] * Y[1] + c[2] * Y[2];
const luma = c => lumag(lin(c));
export const contrast = (a, b) => { const [x, y] = [luma(a), luma(b)].sort((p, q) => q - p); return (x + .05) / (y + .05); };
function shade(color, dark) {
  const c = lin(color), y = lumag(c), n = Math.min(...c), p = Math.max(...c), chroma = p === n ? 0 : Math.max((y - n) / y, (p - y) / (1 - y)), w = dark ? y / 2 : 1 - (1 - y) / 2;
  const t = c.map(v => p === n ? 0 : (v - n) / (p - n)), tm = lumag(t); // the hue: the color with nothing of its lowest and all of its highest channel
  return t.map(v => tm >= w ? w + w * chroma * (v - tm) / tm : w + (1 - w) * chroma * (v - tm) / (1 - tm)).map(v => Math.round(255 * clip(v) ** (1 / 2.2)));
}
const WHITE = [255, 255, 255], BLACK = [0, 0, 0];
function readable(on, c, want) { const dark = contrast(on, WHITE) <= contrast(on, BLACK); for (let i = 0; i < 5 && contrast(on, c) < want; i++) c = shade(c, dark); return c; }
export function colors(scheme, accent) {
  const S = SCHEME[scheme], out = {};
  for (const set in S) if (set !== "General") {
    const { TintFactor: k = S.General.TintFactor, ...src } = S[set], o = out[set] = {}, bg = tint(src.BackgroundNormal, accent, k);
    for (const e in src) o[e] = e.startsWith("Decoration") ? accent : /ForegroundActive|ForegroundLink/.test(e) ? readable(bg, accent, e === "ForegroundLink" ? 5 : 3) : tint(src[e], accent, k);
    if (set === "Selection") for (const e in src) if (e.startsWith("Background")) o[e] = accent; else if (e.startsWith("Foreground")) o[e] = contrast(accent, src[e]) >= 3 ? src[e] : contrast(accent, WHITE) < 4.5 ? BLACK : WHITE;
    if (set === "Button") o.BackgroundAlternate = src.BackgroundNormal.map((v, i) => Math.round(v + (accent[i] - v) * .7));
  }
  return out;
}
