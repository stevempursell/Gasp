// GASP style 2: muted, earthy palette from Steve's concept art; dark-coloured broken outlines on the silhouette only;
// worn, varied surfaces. Everything returns Canvas objects (or {layer: Canvas}).
import { Canvas } from './lib.mjs';

// ---------------- palette: named ramps, darkest first ----------------
export const R = {
  ink:   ['#1f120e', '#2f1c15'],                                              // dark WARM outline, never black
  brz:   ['#33200f', '#553519', '#7a5126', '#9d6c35', '#bd8c4f'],              // weathered bronze
  soot:  ['#241a16', '#33261f'],
  ironW: ['#29221d', '#3b3129', '#524436', '#6c5a46', '#887259', '#a38b6e'],  // iron in warm lamp light (style 3)
  coat:  ['#2a1b12', '#45301f', '#634629', '#815e37', '#9e784a'],              // padded flight jacket (style 3)
  flsk:  ['#2f3a2a', '#4d6040', '#78905a', '#b5c48c'],                         // muted green glass (style 3)
  amb:   ['#4a2a10', '#7d4a17', '#b07425', '#e0a845'],                         // amber liquid (style 3)
  cloud: ['#7a4a35', '#a3664a', '#c78d62', '#e0b483'],                         // terracotta / ochre / peach (test sky only)
  wood:  ['#271b17', '#3a2a22', '#4f392c', '#664a37', '#7f5d44', '#9a7556'],
  woodG: ['#241e1b', '#352d28', '#4a3f37', '#605247', '#786858'],            // grey, older boards
  woodR: ['#2b1915', '#42271e', '#5a3628', '#744634', '#8e5a42'],            // redder boards
  iron:  ['#1d1f1d', '#2b2f2b', '#3d423b', '#525a50', '#6b7366', '#878d7d'],  // grey-green iron
  rust:  ['#3a1f16', '#57301e', '#764327', '#935a33'],
  cop:   ['#331b15', '#52291e', '#723b27', '#925034', '#ad6a45', '#c78a62'],  // muted copper
  verd:  ['#3e5248', '#587060'],                                                // patina
  brs:   ['#382d1a', '#574627', '#776137', '#967d4c', '#b39b68'],              // dull brass
  cvs:   ['#4e473b', '#6b634f', '#8a8167', '#a99f80', '#c1b898'],              // faded canvas / lagging
  olv:   ['#25241c', '#363428', '#4c4936', '#646048', '#7e795c'],              // khaki trousers
  lth:   ['#24170f', '#3a2418', '#553522', '#714a30', '#8c6240'],              // leather
  scf:   ['#3a1814', '#57231c', '#773327', '#934836'],                         // scarf, faded red
  skn:   ['#4a2c22', '#764a38', '#9c6a4f', '#bb8c6a'],
  hair:  ['#30160e', '#4f2417', '#703821', '#8e4e2d'],
  glow:  ['#b8652a', '#d98e42', '#efbd72', '#fae3ad'],                         // lamp light
  use:   ['#0c4a45', '#0f8077', '#16b8a5', '#4eeacf', '#c2fff0'],              // teal enamel: ONLY while in use; cleaner than the sky's teal
  warn:  ['#2f281b', '#5e5232', '#7a6b40'],                                    // dull warning ochre
  red:   ['#4a1c17', '#7a2e24', '#a1453a'],                                    // shut cross
  lens:  ['#3c5058', '#5f7a82', '#9fb6b6'],
  paper: ['#7c735a', '#a39978', '#c2b893'],
  sky:   ['#1f2236', '#2a3146', '#33495a', '#476668', '#5f7f7a'],              // slate-indigo to muted teal (test background only)
};
export const P = {}; for (const [k, r] of Object.entries(R)) r.forEach((c, i) => { P[k + i] = c; });
const REV = new Map(); for (const [k, r] of Object.entries(R)) r.forEach((c, i) => REV.set(c, [k, i]));
export const step = (c, d) => { const e = REV.get(c); if (!e) return c; const r = R[e[0]]; return r[Math.max(0, Math.min(r.length - 1, e[1] + d))]; };
export const rampOf = c => (REV.get(c) || [null])[0];

// deterministic noise 0..1
export const hsh = (x, y, s = 0) => { let h = (x * 374761393 + y * 668265263 + s * 982451653) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
const BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];
export const bayer = (x, y) => (BAYER[y & 3][x & 3] + 0.5) / 16;

// soot: blacken a plume rising from (cx, cy), r wide
export function sootOn(cv, cx, cy, r) { cv.map((k, x, y) => { const d = Math.hypot((x - cx) * 1.3, (y - cy) * 0.55); if (d > r) return k; const t = 1 - d / r; return (t > 0.55 || t > bayer(x >> 1, y >> 1)) ? step(k, t > 0.5 ? -2 : -1) : k; }); return cv; }

// ---------------- shading and outlines ----------------
// fill a mask from a ramp: base index, one step up on the top/left edge, down on the bottom/right
export function shade(mask, ramp, o = {}) {
  const base = o.base ?? Math.floor(ramp.length / 2), out = new Canvas(mask.w, mask.h);
  const on = (x, y) => !!mask.get(x, y);
  for (let y = 0; y < mask.h; y++) for (let x = 0; x < mask.w; x++) { if (!on(x, y)) continue; let i = base;
    if (!on(x, y - 1) || (!on(x - 1, y) && o.leftLit !== false)) i = base + 1;
    if (!on(x, y + 1) || !on(x + 1, y)) i = base - 1;
    if (o.sh2 && (!on(x, y + 2) || !on(x + 2, y)) && i === base) i = base - (hsh(x, y, 7) < 0.5 ? 1 : 0);
    if (o.tex && hsh(x, y, o.seed || 1) < o.tex) i += hsh(x, y, 3) < 0.5 ? -1 : 1;
    out.set(x, y, ramp[Math.max(0, Math.min(ramp.length - 1, i))]); }
  return out;
}
// selective outline: 1 px round the silhouette in the darkest shade of the colour it touches; on the lit
// (top/left) side a step lighter and broken in places, so shapes read by colour, not black lines
export function selout(cv, o = {}) {
  const broken = o.broken ?? 0.3, add = [];
  for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) { if (cv.get(x, y)) continue;
    const below = cv.get(x, y + 1), right = cv.get(x + 1, y), above = cv.get(x, y - 1), left = cv.get(x - 1, y);
    const n = above || left || below || right; if (!n) continue;
    const lit = (below || right) && !(above || left);
    const COOL = ['iron', 'olv', 'verd', 'lens', 'use', 'sky', 'cvs', 'soot']; const rn = rampOf(n);
    const r = (!rn || COOL.includes(rn)) ? R.ink : R[rn]; let k = r[0];
    if (lit) { if (hsh(x, y, o.seed || 5) < broken) continue; k = r[Math.min(1, r.length - 1)]; }
    else if (k !== R.ink[0] && REV.get(k)?.[1] === 0 && o.deep !== false) k = mixDark(k);
    add.push([x, y, k]); }
  for (const [x, y, k] of add) cv.set(x, y, k); return cv;
}
// darkest shades already sit near the ink; keep the hue (no pure black)
const mixDark = k => k;
// remove pixels that touch no other opaque pixel (they read as noise at 1x)
export function despeckle(cv) { const kill = []; for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) if (cv.get(x, y) && ![[1,0],[-1,0],[0,1],[0,-1]].some(([dx, dy]) => cv.get(x + dx, y + dy))) kill.push([x, y]); for (const [x, y] of kill) cv.set(x, y, null); return cv; }
export const stackAll = (w, h, list) => { const c = new Canvas(w, h); for (const l of list) if (l) c.draw(l); return c; };
const recolour = (cv, fn) => { const c = cv.clone(); c.map(fn); return c; };
export const shift = (cv, d) => recolour(cv, k => step(k, d));

// ===================================================================== WALLS =====
// living-room boards: 3 boards per tile (5, 5, 6 px), each board its own tone and grain
const BOARD_ROWS = [[0, 5], [5, 5], [10, 6]];
function boards(tones, seed, o = {}) {
  const c = new Canvas(16, 16);
  BOARD_ROWS.forEach(([y0, h], bi) => { const r = R[tones[bi]]; const b = r.length >= 6 ? 3 : 2;
    for (let y = y0; y < y0 + h; y++) for (let x = 0; x < 16; x++) { let i = b;
      if (y === y0) i = b + 1; if (y === y0 + h - 1) i = 0; else if (y === y0 + h - 2) i = b - 1;
      const g = hsh(x >> 1, y, seed + bi); if (i === b && g < 0.18) i = b - 1; if (i === b && g > 0.93) i = b + 1;   // grain
      c.set(x, y, r[i]); }
    // butt joint somewhere along the board (not every board)
    const jx = Math.floor(hsh(bi, 1, seed) * 14) + 1; if (hsh(bi, 2, seed) < (o.joints ?? 0.5)) { for (let y = y0; y < y0 + h - 1; y++) c.set(jx, y, r[0]); c.set(jx + 1, y0, r[b + 1]); }
    // nails
    for (const nx of [Math.floor(hsh(bi, 3, seed) * 3) + 1, Math.floor(hsh(bi, 4, seed) * 3) + 12]) { c.set(nx, y0 + 2, R.rust[1]); if (hsh(nx, bi, seed) < 0.5) c.set(nx, y0 + 3, R.rust[2]); }
  });
  return c;
}
export function wallBoards() {
  const v = {
    boards_a: boards(['wood', 'wood', 'woodG'], 11),
    boards_b: boards(['woodR', 'wood', 'wood'], 23),
    boards_c: boards(['wood', 'woodG', 'woodR'], 37),
    boards_d: boards(['woodG', 'wood', 'wood'], 41, { joints: 1 }),
  };
  // water stain running down
  const st = boards(['wood', 'wood', 'woodR'], 53); for (let y = 2; y < 16; y++) for (let x = 6; x < 11; x++) if (hsh(x, y, 9) < 0.55 - (y / 40) && Math.abs(x - 8 + (y % 3 === 0 ? 1 : 0)) < 3) st.set(x, y, step(st.get(x, y), -1));
  v.boards_stain = st;
  // tin patch nailed over a split board
  const pt = boards(['wood', 'woodG', 'wood'], 67); for (let y = 6; y < 12; y++) for (let x = 3; x < 11; x++) pt.set(x, y, (y === 6 || x === 3) ? R.iron[4] : (y === 11 || x === 10) ? R.iron[1] : (hsh(x, y, 4) < 0.25 ? R.rust[2] : R.iron[3]));
  for (const [x, y] of [[4, 7], [9, 7], [4, 10], [9, 10]]) pt.set(x, y, R.iron[0]);
  v.boards_patch = pt;
  return v;
}
// engine-room iron: riveted plates of different sizes, rust streaks, grime in the corners
function plateFill(c, x0, y0, w, h, seed, o = {}) {
  for (let y = y0; y < y0 + h; y++) for (let x = x0; x < x0 + w; x++) { let i = o.base ?? 2;
    const g = hsh(x, y, seed); if (g < 0.12) i--; else if (g > 0.95) i++;
    // grime: darker towards the plate's bottom corners
    const dc = Math.min(Math.hypot(x - x0, y - (y0 + h - 1)), Math.hypot(x - (x0 + w - 1), y - (y0 + h - 1)));
    if (dc < 4 && hsh(x, y, seed + 1) < 0.6 - dc * 0.12) i--;
    c.set(x, y, R.iron[Math.max(0, i)]); }
  // seams: lit top/left edge, dark bottom/right edge (only where the plate edge lies inside this tile)
  if (o.top !== false) c.hline(x0, x0 + w - 1, y0, R.iron[3]);
  if (o.left !== false) c.vline(x0, y0, y0 + h - 1, R.iron[3]);
  if (o.bottom !== false) c.hline(x0, x0 + w - 1, y0 + h - 1, R.iron[0]);
  if (o.right !== false) c.vline(x0 + w - 1, y0, y0 + h - 1, R.iron[0]);
}
const rivet = (c, x, y) => { c.set(x, y, R.iron[5]); c.set(x + 1, y, R.iron[3]); c.set(x, y + 1, R.iron[2]); c.set(x + 1, y + 1, R.iron[0]); };
function rustStreak(c, x, y0, len, seed) { for (let y = y0; y < Math.min(16, y0 + len); y++) { const f = (y - y0) / len; if (hsh(x, y, seed) < 1 - f * 0.7) c.set(x, y, R.rust[f < 0.4 ? 2 : 1]); if (f < 0.3 && hsh(x + 1, y, seed) < 0.5) c.set(x + 1, y, R.rust[1]); } }
export function wallIron() {
  const v = {};
  // one big 32 x 32 plate cut into 4 tiles
  const big = new Canvas(32, 32); plateFill(big, 0, 0, 32, 32, 101);
  for (const x of [2, 9, 16, 23, 29]) { rivet(big, x, 2); rivet(big, x, 28); } for (const y of [9, 16, 22]) { rivet(big, 2, y); rivet(big, 28, y); }
  rustStreak(big, 9, 4, 9, 3); rustStreak(big, 23, 4, 6, 4); rustStreak(big, 3, 18, 8, 5);
  for (let x = 6; x < 26; x++) if (hsh(x, 1, 8) < 0.3) big.set(x, 30, R.rust[1]);
  v.plate_big_tl = big.crop(0, 0, 16, 16); v.plate_big_tr = big.crop(16, 0, 16, 16); v.plate_big_bl = big.crop(0, 16, 16, 16); v.plate_big_br = big.crop(16, 16, 16, 16);
  // small plate, rivets in the corners
  const sm = new Canvas(16, 16); plateFill(sm, 0, 0, 16, 16, 131, { base: 3 }); for (const [x, y] of [[2, 2], [12, 2], [2, 12], [12, 12]]) rivet(sm, x, y); rustStreak(sm, 12, 4, 7, 6); v.plate_small = sm;
  // two half-height plates (16 x 8), rivet row along the seam
  const hp = new Canvas(16, 16); plateFill(hp, 0, 0, 16, 8, 141); plateFill(hp, 0, 8, 16, 8, 151, { base: 1 }); for (const x of [1, 6, 11]) rivet(hp, x, 6); rustStreak(hp, 6, 9, 6, 7); v.plate_rivet_row = hp;
  // vent grille
  const vg = new Canvas(16, 16); plateFill(vg, 0, 0, 16, 16, 161); for (let y = 4; y <= 11; y += 2) { vg.hline(3, 12, y, R.iron[0]); vg.hline(3, 12, y + 1, R.iron[4]); } vg.hline(3, 12, 3, R.iron[1]);
  rivet(vg, 1, 1); rivet(vg, 13, 1); rivet(vg, 1, 13); rivet(vg, 13, 13); rustStreak(vg, 5, 12, 4, 8); v.plate_vent = vg;
  const rp = new Canvas(16, 16); plateFill(rp, 0, 0, 16, 16, 171, { base: 1 });
  for (let y = 3; y <= 12; y++) for (let x = 2; x <= 12; x++) rp.set(x, y, (y === 3 || x === 2) ? R.rust[3] : (y === 12 || x === 12) ? R.rust[0] : (hsh(x, y, 5) < 0.2 ? R.rust[1] : R.rust[2]));
  for (let x = 2; x <= 12; x++) if (x % 2 === 0) { rp.set(x, 2, R.brz[3]); rp.set(x, 13, R.brz[2]); } for (let y = 3; y <= 12; y += 2) { rp.set(1, y, R.brz[3]); rp.set(13, y, R.brz[2]); }
  rivet(rp, 4, 5); rivet(rp, 9, 9); v.plate_repaired = rp;
  // soot-blackened plate (above a lamp or a hot pipe)
  const so = new Canvas(16, 16); plateFill(so, 0, 0, 16, 16, 181); sootOn(so, 8, 16, 11); rivet(so, 2, 2); rivet(so, 12, 2); v.plate_sooty = so;
  return v;
}
// decals for walls (stand on their own layer)
export function wallDecals() {
  const paper = new Canvas(10, 12); for (let y = 1; y < 12; y++) for (let x = 0; x < 9; x++) paper.set(x + (y > 8 ? 1 : 0), y, R.paper[x < 1 ? 1 : 2]);
  for (const y of [4, 6, 8]) paper.hline(2, 6 - (y === 8 ? 2 : 0), y, R.paper[0]); paper.set(4, 0, R.red[1]); paper.set(4, 1, R.red[2]); paper.set(8, 11, R.paper[1]); paper.set(9, 10, R.paper[0]);
  selout(paper, { broken: 0.6 });
  const gauge = new Canvas(12, 12); gauge.disc(5.5, 5.5, 5, R.brs[1]); gauge.disc(5.5, 5.5, 4, R.paper[2]); gauge.disc(5.5, 5.5, 4, null); gauge.disc(5.5, 5.5, 3.6, R.paper[2]);
  gauge.set(2, 3, R.brs[4]); gauge.set(3, 2, R.brs[3]); gauge.line(5, 6, 8, 3, R.red[1]); gauge.set(5, 6, R.ink[0]); gauge.set(3, 7, R.paper[0]); gauge.set(8, 7, R.paper[0]); gauge.set(5, 2, R.paper[0]);
  selout(gauge, { broken: 0.2 });
  const grime = new Canvas(16, 16); for (let y = 0; y < 16; y++) for (let x = 0; x < 16; x++) if (hsh(x, y, 77) < 0.5 - (x + 16 - y) / 30) grime.set(x, y, R.ink[1]);
  const soot = new Canvas(16, 16); for (let y = 0; y < 16; y += 2) for (let x = 0; x < 16; x += 2) { const d = Math.hypot(x - 7, (y - 16) * 0.7); if (hsh(x, y, 91) < 1.1 - d / 9) soot.rect(x, y, 2, 2, d < 5 ? R.soot[0] : R.soot[1]); }
  return { paper, gauge, grime_corner: despeckle(grime), soot };
}
// cold room = one step darker and greyer than the base; warm = base (the lamps do the rest)
export const toColdS = cv => recolour(cv, k => { const e = REV.get(k); if (!e) return k; const d = step(k, -1); return e[0] === 'wood' || e[0] === 'woodR' ? R.woodG[Math.max(0, Math.min(4, REV.get(d)[1]))] : d; });

// ===================================================================== DECK =====
// walk surface (top 3 px) and the slab face below, planks of different tones, iron strip along the bottom
export function deckS(kind = 'a') {
  const seed = { a: 3, b: 9, c: 17, scuffed: 23, patched: 29, ring: 31, end: 37 }[kind] || 3;
  const c = new Canvas(16, 16);
  const tone = ['wood', 'woodG', 'woodR'][Math.floor(hsh(1, 1, seed) * 3)];
  const r = R[tone], r2 = R[kind === 'b' ? 'woodR' : kind === 'c' ? 'woodG' : 'wood'];
  for (let x = 0; x < 16; x++) { c.set(x, 0, r[r.length >= 6 ? 4 : 4]); c.set(x, 1, r[3]); c.set(x, 2, r[2]); c.set(x, 3, r[0]); }
  for (let x = 0; x < 16; x++) if (hsh(x, 0, seed) < 0.15) c.set(x, 0, r[3]);                       // worn top
  // slab face: two planks (y4-8, y9-12), iron strip y13-15
  for (let y = 4; y <= 12; y++) for (let x = 0; x < 16; x++) { const rr = y < 9 ? r2 : r; let i = 2; if (y === 4 || y === 9) i = 3; if (y === 8 || y === 12) i = 1;
    if (i === 2 && hsh(x >> 1, y, seed) < 0.2) i = 1; c.set(x, y, rr[i]); }
  c.vline(Math.floor(hsh(2, 2, seed) * 12) + 2, 4, 8, r2[0]); c.vline(Math.floor(hsh(3, 3, seed) * 12) + 2, 9, 12, r[0]);
  for (let x = 0; x < 16; x++) { c.set(x, 13, R.iron[3]); c.set(x, 14, R.iron[2]); c.set(x, 15, R.iron[0]); if (hsh(x, 14, seed) < 0.2) c.set(x, 14, R.rust[1]); }
  rivet(c, 3, 13); rivet(c, 11, 13); c.set(3, 15, R.iron[0]); c.set(11, 15, R.iron[0]);
  for (const x of [5, 13]) { c.set(x, 6, R.rust[1]); c.set(x - 3, 10, R.rust[1]); }                // rusty nails
  if (kind === 'scuffed') { c.hline(3, 7, 1, r[4]); c.hline(9, 12, 0, r[3]); c.set(10, 1, r[2]); c.set(4, 6, r2[4] || r2[3]); }
  if (kind === 'patched') { for (let y = 5; y <= 11; y++) for (let x = 4; x <= 12; x++) c.set(x, y, y === 5 ? R.iron[4] : y === 11 ? R.iron[1] : (hsh(x, y, 2) < 0.2 ? R.rust[2] : R.iron[3])); rivet(c, 5, 6); rivet(c, 10, 6); rivet(c, 5, 9); rivet(c, 10, 9); }
  if (kind === 'ring') { c.hline(5, 10, 2, R.iron[2]); c.hline(5, 10, 3, R.iron[1]); c.set(6, 2, R.iron[4]); c.set(9, 2, R.iron[4]); }
  if (kind === 'end') { for (let y = 0; y < 16; y++) { c.set(13, y, R.iron[3]); c.set(14, y, R.iron[2]); c.set(15, y, R.iron[0]); } rivet(c, 13, 5); rivet(c, 13, 10); c.vline(12, 4, 12, r[0]); }
  return c;
}
export function tieRingS() { const c = new Canvas(8, 8); c.disc(3.5, 3, 3, R.iron[3]); c.disc(3.5, 3, 1.6, null); c.set(1, 1, R.iron[5]); c.set(2, 0, R.iron[4]); c.set(6, 4, R.iron[1]); c.set(5, 5, R.iron[1]);
  c.hline(1, 6, 6, R.iron[2]); c.hline(0, 7, 7, R.iron[1]); c.set(1, 6, R.iron[4]); selout(c, { broken: 0.5 }); return c; }

// ===================================================================== POSTS =====
// timber post, 6 px of wood, iron straps with rivets, worn edges, coloured outline
export function postS(h = 80, kind = 'wood') {
  const c = new Canvas(16, h);
  if (kind === 'iron') { // riveted iron upright for engine rooms (an H section seen side on)
    for (let y = 0; y < h; y++) { const g = hsh(1, y, 5); c.set(4, y, R.iron[1]); c.set(5, y, R.iron[4]); c.set(6, y, R.iron[3]); c.set(7, y, g < 0.1 ? R.rust[2] : R.iron[3]); c.set(8, y, R.iron[2]); c.set(9, y, R.iron[2]); c.set(10, y, R.iron[1]); c.set(11, y, R.iron[0]); }
    for (let y = 3; y < h; y += 7) { c.set(6, y, R.iron[5]); c.set(6, y + 1, R.iron[1]); c.set(9, y + 3, R.iron[4]); c.set(9, y + 4, R.iron[0]); }
    for (let y = h - 10; y < h; y++) if (hsh(8, y, 3) < 0.5) c.set(8, y, R.rust[1]);
    selout(c, { broken: 0.4 }); return c; }
  for (let y = 0; y < h; y++) { const g = hsh(0, y >> 2, 9), g2 = hsh(1, y, 9);
    c.set(5, y, g2 < 0.15 ? R.wood[3] : R.wood[4]); c.set(6, y, R.wood[3]); c.set(7, y, g < 0.3 ? R.wood[2] : R.wood[3]); c.set(8, y, R.wood[2]); c.set(9, y, R.wood[2]); c.set(10, y, R.wood[1]); }
  for (const [y0, y1] of [[14, 22], [44, 51], [61, 66]]) for (let y = y0; y <= y1 && y < h; y++) c.set(8, y, R.wood[1]);  // grain checks
  const strap = y0 => { for (let y = y0; y < y0 + 5; y++) for (let x = 4; x <= 11; x++) c.set(x, y, y === y0 ? R.iron[4] : y === y0 + 4 ? R.iron[1] : R.iron[2]);
    c.set(5, y0 + 2, R.iron[5]); c.set(10, y0 + 2, R.iron[5]); c.set(5, y0 + 3, R.iron[0]); c.set(10, y0 + 3, R.iron[0]);
    if (y0 + 5 < h) { c.set(6, y0 + 5, R.rust[2]); c.set(6, y0 + 6, R.rust[1]); } };
  strap(1); strap(Math.floor(h / 2) - 2); strap(h - 6);
  selout(c, { broken: 0.4 }); return c;
}

// ===================================================================== RAILING =====
function railBar(c, x0, x1, y, seed) { for (let x = x0; x <= x1; x++) { c.set(x, y, R.wood[4]); c.set(x, y + 1, hsh(x, y, seed) < 0.2 ? R.woodG[3] : R.wood[3]); c.set(x, y + 2, R.wood[1]); } }
function spindle(c, x, y0 = 4, seed = 1) { for (let y = y0; y <= 26; y++) { c.set(x, y, R.wood[3]); c.set(x + 1, y, hsh(x, y, seed) < 0.2 ? R.wood[1] : R.wood[2]); } c.set(x, 13, R.wood[4]); c.set(x + 1, 13, R.wood[2]); }
function railFoot(c, x) { c.rect(x - 1, 27, 4, 2, R.iron[2]); c.hline(x - 1, x + 2, 27, R.iron[4]); c.set(x - 1, 29, R.iron[1]); c.hline(x - 1, x + 2, 29, R.iron[1]); }
export function railingS(kind = 'whole') {
  const c = new Canvas(16, 32);
  if (kind === 'whole') { spindle(c, 3, 4, 2); spindle(c, 11, 4, 3); railBar(c, 0, 15, 1, 4); railBar(c, 0, 15, 20, 5); railFoot(c, 3); railFoot(c, 11); }
  if (kind === 'end') { spindle(c, 3, 4, 2); railBar(c, 0, 10, 1, 4); railBar(c, 0, 10, 20, 5);
    for (let y = 0; y < 30; y++) { c.set(10, y, R.wood[4]); c.set(11, y, R.wood[3]); c.set(12, y, R.wood[2]); c.set(13, y, R.wood[1]); }
    c.rect(9, 0, 6, 2, R.wood[3]); c.hline(9, 14, 0, R.wood[5]); c.set(11, 9, R.iron[4]); c.set(11, 22, R.iron[4]); railFoot(c, 3); c.rect(9, 28, 6, 2, R.iron[2]); c.hline(9, 14, 28, R.iron[4]); }
  if (kind === 'snapped') { spindle(c, 3, 4, 2); railBar(c, 0, 9, 1, 4); railBar(c, 0, 6, 20, 5); railFoot(c, 3);
    // jagged splintered ends
    for (const [x, y, k] of [[10, 1, R.wood[4]], [10, 2, R.wood[3]], [11, 2, R.wood[4]], [10, 3, R.wood[1]], [12, 3, R.wood[2]], [7, 21, R.wood[3]], [8, 22, R.wood[1]], [7, 22, R.wood[2]]]) c.set(x, y, k);
    // dull warning paint wrapped round the broken top rail, diagonal bands
    for (let x = 5; x <= 9; x++) for (let y = 1; y <= 3; y++) c.set(x, y, ((x + y) % 3 === 0) ? R.warn[0] : (y === 1 ? R.warn[2] : R.warn[1]));
    // snapped spindle stub
    for (let y = 18; y <= 26; y++) { c.set(11, y, R.wood[3]); c.set(12, y, R.wood[2]); } c.set(12, 17, R.wood[3]); railFoot(c, 11); }
  selout(c, { broken: 0.35 }); return c;
}

// ===================================================================== PIPES =====
// 48 x 48 cells; copper outside pipe 10 px thick; lagged (wrapped) inside pipe 12 px thick.
const CC = 23.5;
const COP_X = [3, 5, 4, 4, 3, 3, 2, 2, 1, 1];   // ramp index across the pipe, lit side first
const LAG_X = [2, 3, 3, 2, 2, 2, 1, 1, 1, 1, 0, 0];
// offset fn for a piece: returns offset across the pipe (negative = lit side) and position along it
function geom(kind) {
  if (kind === 'h') return (x, y) => [y - CC, x];
  if (kind === 'v') return (x, y) => [x - CC, y];
  const corners = { lu: [0, 0, 1], ld: [0, 48, -1], ru: [48, 0, 1], rd: [48, 48, -1] }; const [cx, cy, sg] = corners[kind];
  return (x, y) => { const r = Math.hypot(x - cx, y - cy); return [(r - 24) * sg, Math.atan2(y - cy, x - cx) * 24]; };
}
// which cell edges a piece touches
const EDGES = { h: ['l', 'r'], v: ['u', 'd'], lu: ['l', 'u'], ld: ['l', 'd'], ru: ['r', 'u'], rd: ['r', 'd'] };
function bandAt(c, edge, half, ramp, w = 3) { // flange or clamp across the pipe at a cell edge
  const lo = Math.round(CC - half), hi = Math.round(CC + half);
  for (let t = 0; t < w; t++) { const p = edge === 'l' || edge === 'u' ? t : 47 - t;
    for (let s = lo; s <= hi; s++) { const lit = t === 0 ? 1 : t === w - 1 ? -1 : 0; const k = ramp[Math.max(0, Math.min(ramp.length - 1, (s === lo ? 3 : s === hi ? 0 : 2) + lit))];
      if (edge === 'l' || edge === 'r') c.set(p, s, k); else c.set(s, p, k); } }
  return [lo, hi];
}
export function pipeS(kind, look = 'copper') {
  const c = new Canvas(48, 48), g = geom(kind), lag = look === 'lagged';
  const half = lag ? 6 : 5, X = lag ? LAG_X : COP_X, ramp = lag ? R.cvs : R.cop;
  for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) { const [off, al] = g(x + 0.5, y + 0.5); const i = Math.floor(off + half); if (i < 0 || i >= X.length) continue;
    let k = ramp[X[i]];
    if (lag) { // wrapping: a darker slanted seam every 4 px along the pipe, plus grime spots
      if (((Math.floor(al) + i) % 4 + 4) % 4 === 0) k = step(k, -1); if (hsh(x, y, 21) < 0.04) k = step(k, -1);
    } else { if (hsh(x, y, 13) < 0.035 && i > 1 && i < 8) k = R.verd[hsh(x, y, 14) < 0.5 ? 0 : 1]; if (hsh(x, y, 15) < 0.03) k = step(k, -1); }
    c.set(x, y, k); }
  selout(c, { broken: 0.25 });
  for (const e of EDGES[kind]) { const [lo, hi] = bandAt(c, e, half + 3, lag ? R.iron : R.brz, lag ? 2 : 3);
    // bolts on flanges / clamp screws
    const p = e === 'l' || e === 'u' ? 1 : 46; for (const s of [lo + 1, hi - 1]) { if (e === 'l' || e === 'r') { c.set(p, s, R.iron[5]); } else { c.set(s, p, R.iron[5]); } } }
  if (!lag && (kind === 'h')) for (let y = Math.round(CC - 4); y <= Math.round(CC + 4); y++) c.set(24, y, y < CC - 1 ? R.cop[4] : R.cop[1]); // weld seam
  if (!lag && kind === 'v') for (let x = Math.round(CC - 4); x <= Math.round(CC + 4); x++) c.set(x, 24, x < CC - 1 ? R.cop[4] : R.cop[1]);
  return c;
}
// open end: copper pipe from the bottom edge to a flared mouth facing up
export function pipeOpenUpS() {
  const c = new Canvas(48, 48);
  for (let y = 17; y < 48; y++) for (let x = 0; x < 48; x++) { const i = Math.floor(x + 0.5 - CC + 5); if (i < 0 || i > 9) continue; c.set(x, y, hsh(x, y, 13) < 0.04 && i > 1 && i < 8 ? R.verd[0] : R.cop[COP_X[i]]); }
  for (let y = 10; y <= 17; y++) { const w = 6 + Math.round((17 - y) * 0.55); for (let x = 24 - w; x <= 23 + w; x++) { const i = Math.floor((x - CC) / w * 5 + 5); c.set(x, y, R.cop[COP_X[Math.max(0, Math.min(9, i))]]); } }
  c.hline(14, 33, 10, R.cop[5]); for (let x = 17; x <= 30; x++) c.set(x, 11, R.cop[0]); for (let x = 19; x <= 28; x++) c.set(x, 12, R.ink[0]);
  selout(c, { broken: 0.25 }); bandAt(c, 'd', 8, R.brz, 3); c.set(20, 46, R.iron[5]); c.set(27, 46, R.iron[5]);
  return c;
}
// burst overlay (outside copper only: inside pipe is safe from storms). 0 bulge, 1 split, 2 peeled open
export function pipeBurstS(frame) {
  const c = new Canvas(48, 48), bulge = [2, 3, 3][frame];
  for (let y = 0; y < 48; y++) for (let x = 16; x <= 32; x++) { const t = Math.max(0, Math.cos((x + 0.5 - 24) / 8 * Math.PI / 2)), r = 5 + bulge * t, off = (y + 0.5 - CC);
    if (Math.abs(off) < r) { const i = Math.floor(off / r * 5 + 5); c.set(x, y, R.cop[COP_X[Math.max(0, Math.min(9, i))]]); } }
  selout(c, { broken: 0.1 });
  if (frame >= 1) for (const [x, y] of [[20, 18], [21, 19], [22, 18], [23, 19], [24, 20], [25, 19], [26, 18], [27, 19], [28, 18]]) c.set(x, y, R.cop[0]);
  if (frame === 2) { for (let x = 19; x <= 29; x++) for (let y = 16; y <= 22; y++) { const d = Math.abs(x - 24) / 5.5 + Math.abs(y - 19.5) / 3.5; if (d < 1) c.set(x, y, d < 0.6 ? R.ink[0] : R.cop[0]); }
    for (const [x, y, k] of [[17, 15, R.cop[4]], [18, 14, R.cop[5]], [17, 13, R.cop[0]], [18, 13, R.cop[1]], [19, 14, R.cop[1]], [18, 15, R.cop[3]],
      [30, 14, R.cop[4]], [31, 13, R.cop[5]], [32, 13, R.cop[0]], [31, 12, R.cop[0]], [30, 12, R.cop[1]], [30, 15, R.cop[3]], [22, 15, R.cop[2]], [26, 15, R.cop[2]], [24, 15, R.cop[0]]]) c.set(x, y, k); }
  return c;
}
export function laidStripeS(kind = 'h') { const c = new Canvas(48, 48); for (let t = 4; t <= 43; t++) { if (kind === 'h') { c.set(t, 25, R.brs[3]); c.set(t, 26, R.brs[1]); } else { c.set(25, t, R.brs[3]); c.set(26, t, R.brs[1]); } } return c; }
export function layOutlineS(piece) { const o = new Canvas(48, 48); for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) { if (!piece.get(x, y)) continue;
  if ([[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => !piece.get(x + dx, y + dy)) || (x + y) % 4 === 0) o.set(x, y, R.cvs[4]); } return o; }
export function startRingS() { const c = new Canvas(48, 48);
  for (let a = 0; a < 360; a += 3) for (const r of [14, 15]) { const x = Math.round(24 + Math.cos(a * Math.PI / 180) * r), y = Math.round(10 + Math.sin(a * Math.PI / 180) * r * 0.5); if (Math.floor(a / 30) % 3 !== 2) c.set(x, y, r === 14 ? R.use[3] : R.use[1]); }
  return c; }

// ===================================================================== VALVE =====
// 24 x 24, pipe centre at y 15. Layers: body, handle (normal look), in_use (teal enamel on the grip,
// shown only while the player is turning it), shut_mark.
export function valveS(state = 'open') {
  const body = new Canvas(24, 24);
  for (let y = 8; y <= 21; y++) for (let x = 7; x <= 16; x++) { if ((y === 8 || y === 21) && (x === 7 || x === 16)) continue;
    let i = x <= 8 ? 3 : x >= 15 ? 0 : x >= 13 ? 1 : 2; if (hsh(x, y, 31) < 0.08) i = Math.max(0, i - 1); body.set(x, y, R.brz[i]); }
  body.hline(8, 15, 8, R.brz[4]); body.hline(5, 18, 14, R.iron[3]); body.hline(5, 18, 15, R.iron[2]); body.hline(5, 18, 16, R.iron[1]); // band where the pipe enters
  for (const [x, y] of [[9, 10], [14, 10], [9, 19], [14, 19]]) { body.set(x, y, R.iron[5]); body.set(x + 1, y + 1, R.brz[0]); }
  body.rect(10, 5, 4, 3, R.iron[2]); body.hline(10, 13, 5, R.iron[4]); body.set(13, 6, R.iron[0]); // stem
  body.set(15, 20, R.verd[0]); body.set(8, 18, R.verd[1]);
  selout(body, { broken: 0.25 });
  // handle: plain iron lever with a worn wooden grip at each end
  const handle = new Canvas(24, 24), grip = [];
  if (state === 'open') { for (let x = 3; x <= 20; x++) { handle.set(x, 3, R.iron[4]); handle.set(x, 4, R.iron[3]); handle.set(x, 5, R.iron[1]); }
    for (const gx of [0, 19]) for (let y = 2; y <= 6; y++) for (let x = gx; x < gx + 5; x++) { const i = y === 2 ? 4 : y === 6 ? 1 : x === gx ? 3 : 2; handle.set(x, y, R.lth[i]); grip.push([x, y, i]); }
    handle.rect(10, 2, 4, 5, R.brs[2]); handle.hline(10, 13, 2, R.brs[4]); handle.set(11, 4, R.iron[0]); }
  else { for (let y = 0; y <= 6; y++) { handle.set(11, y, R.iron[4]); handle.set(12, y, R.iron[2]); }
    for (let y = 0; y <= 3; y++) for (let x = 9; x <= 14; x++) { const i = y === 0 ? 4 : y === 3 ? 1 : x === 9 ? 3 : 2; handle.set(x, y, R.lth[i]); grip.push([x, y, i]); }
    handle.rect(10, 5, 4, 2, R.brs[2]); }
  selout(handle, { broken: 0.2 });
  // in use: the same grip in teal enamel, with a bright top edge, and a teal rim on the outline round it
  const in_use = new Canvas(24, 24); for (const [x, y, i] of grip) in_use.set(x, y, R.use[i]);
  for (const [x, y] of grip) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (!in_use.get(x + dx, y + dy) && handle.get(x + dx, y + dy) && !grip.some(([a, b]) => a === x + dx && b === y + dy)) in_use.set(x + dx, y + dy, R.use[0]);
  const L = { body, handle, in_use };
  if (state === 'shut') { const m = new Canvas(24, 24); for (let i = 0; i < 6; i++) { m.set(17 + i, i, R.red[2]); m.set(18 + i, i, R.red[1]); m.set(22 - i, i, R.red[2]); m.set(23 - i, i, R.red[1]); } selout(m, { broken: 0 }); L.shut_mark = m; }
  return L;
}

// ===================================================================== LAMP (scene prop only) =====
export function lampS() { const c = new Canvas(12, 22); c.vline(5, 0, 7, R.iron[1]); for (let y = 0; y < 8; y += 2) c.set(6, y, R.iron[3]);
  c.rect(3, 8, 6, 2, R.brs[2]); c.hline(3, 8, 8, R.brs[4]); for (let y = 10; y <= 17; y++) { c.set(2, y, R.brs[1]); c.set(9, y, R.brs[0]); for (let x = 3; x <= 8; x++) c.set(x, y, R.glow[x < 5 ? 3 : y > 15 ? 1 : 2]); }
  c.rect(2, 18, 8, 2, R.brs[2]); c.hline(2, 9, 19, R.brs[0]); c.set(5, 20, R.brs[1]); selout(c, { broken: 0.2 }); return c; }
