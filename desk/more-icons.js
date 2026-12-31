// The icons of the programs (studio-icons.js), next to those of the desktop.
import { MAP, SVG } from "./icons.js";
import * as ICONS from "./studio-icons.js";
for (const [n, all] of Object.entries(ICONS.MAP)) for (const [z, i] of Object.entries(all)) if (MAP[n]?.[z] === undefined) { const s = ICONS.SVG[i]; let k = SVG.lastIndexOf(s); if (k < 0) k = SVG.push(s) - 1; (MAP[n] ??= {})[z] = k; }
