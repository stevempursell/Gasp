// Cutting pieces out of Steve's concept art (docs/direction/reference-*.jpg, converted to PNG with Aseprite).
// Shrink by area-averaging so the welder is about 48 px tall, snap every pixel to the shared palette, then
// tidy: cut out on transparency, add a dark warm edge, remove stray pixels, fill small holes.
import { Canvas } from './lib.mjs';
import { R, P, rampOf, step, selout, despeckle } from './style2.mjs';
import { shrink } from './concept_crop.mjs';

export const WELDER_PX = 89;                  // welder's height in reference-1 at full size (cap to boot sole)
export const SCALE = 48 / WELDER_PX;

const rgb = c => [parseInt(c.slice(1, 3), 16), parseInt(c.slice(3, 5), 16), parseInt(c.slice(5, 7), 16)];
const hex = a => '#' + a.map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, '0')).join('');
// perceptual-ish distance ("redmean")
export function dist(a, b) { const rm = (a[0] + b[0]) / 2, dr = a[0] - b[0], dg = a[1] - b[1], db = a[2] - b[2]; return Math.sqrt((2 + rm / 256) * dr * dr + 4 * dg * dg + (2 + (255 - rm) / 256) * db * db); }
const PALS = Object.values(P).filter((c, i, a) => a.indexOf(c) === i);
const PAL_RGB = PALS.map(rgb);
const cache = new Map();
export function snap(c, pal = PALS) { if (!c) return c; const k = c + pal.length; if (cache.has(k)) return cache.get(k); const v = rgb(c); let best = pal[0], bd = 1e9;
  for (let i = 0; i < pal.length; i++) { const d = dist(v, pal === PALS ? PAL_RGB[i] : rgb(pal[i])); if (d < bd) { bd = d; best = pal[i]; } } cache.set(k, best); return best; }
export function snapAll(cv, pal) { const o = cv.clone(); o.map(k => snap(k, pal)); return o; }
// shrink a full-size region (x, y, w, h in the original picture) to game scale and snap it
export function cutRegion(src, x, y, w, h, s = SCALE) { return snapAll(shrink(src, x, y, w, h, s)); }

// --- tidying ---
// majority filter: a pixel that matches none of its 8 neighbours takes the most common neighbour colour
export function tidy(cv, passes = 1) { for (let p = 0; p < passes; p++) { const o = cv.clone();
  for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) { const k = cv.get(x, y); if (!k) continue; const cnt = new Map(); let same = 0;
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { if (!dx && !dy) continue; const n = cv.get(x + dx, y + dy); if (!n) continue; if (n === k) same++; cnt.set(n, (cnt.get(n) || 0) + 1); }
    if (same === 0 && cnt.size) o.set(x, y, [...cnt].sort((a, b) => b[1] - a[1])[0][0]); }
  cv.px = o.px; } return cv; }
// remove pixels for which keep(colour, x, y) is false (e.g. sky behind a figure), flood-filling only from given seeds
export function floodRemove(cv, seeds, isBg) { const seen = new Uint8Array(cv.w * cv.h), st = [...seeds];
  while (st.length) { const [x, y] = st.pop(); if (x < 0 || y < 0 || x >= cv.w || y >= cv.h) continue; const i = y * cv.w + x; if (seen[i]) continue; seen[i] = 1;
    const k = cv.get(x, y); if (!k || !isBg(k, x, y)) continue; cv.set(x, y, null); st.push([x + 1, y], [x - 1, y], [x, y + 1], [x, y - 1]); }
  return cv; }
// fill transparent holes inside a mask from their neighbours (paint hidden parts in the surrounding colours)
export function fillFrom(cv, holes) { // holes: array of [x,y]; fills inward over a few passes
  let todo = holes.filter(([x, y]) => !cv.get(x, y));
  for (let pass = 0; pass < 40 && todo.length; pass++) { const next = [], set = [];
    for (const [x, y] of todo) { const ns = [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([dx, dy]) => cv.get(x + dx, y + dy)).filter(Boolean); if (ns.length >= 2 || (ns.length && pass > 3)) set.push([x, y, ns[(x * 7 + y * 3) % ns.length]]); else next.push([x, y]); }
    for (const [x, y, k] of set) cv.set(x, y, k); todo = next; }
  return cv; }
export const isSky = k => { const r = rampOf(k); return r === 'sky' || r === 'lens'; };
export { selout, despeckle, step, R, rgb, hex };
export const keep = (cv, fn) => { const o = new Canvas(cv.w, cv.h); for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) { const k = cv.get(x, y); if (k && fn(k, x, y)) o.set(x, y, k); } return o; };
