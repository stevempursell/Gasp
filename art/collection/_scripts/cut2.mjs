// Cut, second try (after Steve's "grainy and low quality"): no blending.
// 1. Clean the JPEG noise: a 3x3 median on the full-size picture.
// 2. Per piece, cut the colours down to a few (k-means on the full-size pixels), so each pixel is one of 12-20 colours.
// 3. Shrink by exactly 2 (each game pixel = one 2x2 block of the concept), taking the MAJORITY colour of the block
//    (with a little weight from the ring around it), never an average. Then snap those few colours to the palette.
// 4. Merge specks of 1-3 pixels into what's around them, and cap the colour count.
// The concept isn't on a clean pixel grid (it's painted, not true pixel art), so 2 is used: the closest whole number to
// its blocky look. The welder (89 px tall in the concept) comes out 45 px.
import { Canvas } from './lib.mjs';
import { loadPNG } from './up.mjs';
import { P } from './style2.mjs';
import { dist, rgb, hex, SCALE } from './cut.mjs';

export const CELL = 2;
export const SHIP = { x: 260, y: 0, w: 1030, h: 700 };
export const F = (1 / CELL) / SCALE;            // old ship-space coordinate -> new grid coordinate
export const s = v => Math.round(v * F);
export const sr = r => r.map(s);                 // a rect [x0,y0,x1,y1]

const PALS = Object.values(P).filter((c, i, a) => a.indexOf(c) === i), PAL_RGB = PALS.map(rgb);
const snapRGB = v => { let bi = 0, bd = 1e9; for (let i = 0; i < PAL_RGB.length; i++) { const d = dist(v, PAL_RGB[i]); if (d < bd) { bd = d; bi = i; } } return PALS[bi]; };

// --- full-size picture, ship region, as RGB arrays, median-filtered ---
export function loadFull(refPng) {
  const src = loadPNG(refPng), W = SHIP.w, H = SHIP.h, ch = [0, 1, 2].map(() => new Uint8Array(W * H));
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const v = rgb(src.get(x + SHIP.x, y + SHIP.y) || '#000000'); for (let c = 0; c < 3; c++) ch[c][y * W + x] = v[c]; }
  const med = ch.map(a => { const o = new Uint8Array(W * H), t = new Array(9);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { let n = 0; for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const X = Math.min(W - 1, Math.max(0, x + dx)), Y = Math.min(H - 1, Math.max(0, y + dy)); t[n++] = a[Y * W + X]; }
      t.sort((p, q) => p - q); o[y * W + x] = t[4]; } return o; });
  const px = (x, y) => { x = Math.min(W - 1, Math.max(0, x)); y = Math.min(H - 1, Math.max(0, y)); const i = y * W + x; return [med[0][i], med[1][i], med[2][i]]; };
  // "raw" at grid scale: the cleaned colour averaged per block, used only for tests (is this sky? is this a spark?)
  const GW = Math.floor(W / CELL), GH = Math.floor(H / CELL), raw = new Canvas(GW, GH);
  for (let gy = 0; gy < GH; gy++) for (let gx = 0; gx < GW; gx++) { const m = [0, 0, 0]; for (let j = 0; j < CELL; j++) for (let i = 0; i < CELL; i++) { const v = px(gx * CELL + i, gy * CELL + j); for (let c = 0; c < 3; c++) m[c] += v[c] / (CELL * CELL); } raw.set(gx, gy, hex(m)); }
  return { W, H, GW, GH, px, raw };
}

// --- colour distance in Lab (as the eye sees it), used for grouping colours ---
const lin = v => { v /= 255; return v > 0.04045 ? ((v + 0.055) / 1.055) ** 2.4 : v / 12.92; };
export function lab([r, g, b]) { const R = lin(r), G = lin(g), B = lin(b); const X = (R * 0.4124 + G * 0.3576 + B * 0.1805) / 0.9505, Y = R * 0.2126 + G * 0.7152 + B * 0.0722, Z = (R * 0.0193 + G * 0.1192 + B * 0.9505) / 1.089;
  const f = t => t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116; return [116 * f(Y) - 16, 500 * (f(X) - f(Y)), 200 * (f(Y) - f(Z))]; }
const dl = (a, b) => Math.hypot(a[0] - b[0], 1.3 * (a[1] - b[1]), 1.3 * (a[2] - b[2]));   // a bit of extra weight on hue, so red hair stays red
// --- k-means (points are [r,g,b]; grouping is done in Lab, results are the mean RGB of each group) ---
function kmeans(pts, k) { const L = pts.map(lab); const D = (i, c) => dl(L[i], c);
  // deterministic start: farthest-point picking from the most common-ish colour
  const C = [L[Math.floor(pts.length / 2)].slice()]; const dmin = new Float64Array(pts.length).fill(1e9);
  while (C.length < k) { let bi = 0, bd = -1; for (let i = 0; i < pts.length; i++) { const d = D(i, C[C.length - 1]); if (d < dmin[i]) dmin[i] = d; if (dmin[i] > bd) { bd = dmin[i]; bi = i; } } if (bd < 2) break; C.push(L[bi].slice()); }
  const lb = new Uint8Array(pts.length), RGB = [];
  for (let it = 0; it < 16; it++) { const sum = C.map(() => [0, 0, 0, 0]), rs = C.map(() => [0, 0, 0]);
    for (let i = 0; i < pts.length; i++) { let bi = 0, bd = 1e9; for (let c = 0; c < C.length; c++) { const d = D(i, C[c]); if (d < bd) { bd = d; bi = c; } } lb[i] = bi; const S = sum[bi]; S[0] += L[i][0]; S[1] += L[i][1]; S[2] += L[i][2]; S[3]++; for (let q = 0; q < 3; q++) rs[bi][q] += pts[i][q]; }
    for (let c = 0; c < C.length; c++) if (sum[c][3]) { C[c] = [sum[c][0] / sum[c][3], sum[c][1] / sum[c][3], sum[c][2] / sum[c][3]]; RGB[c] = rs[c].map(v => v / sum[c][3]); } }
  return { C: RGB, lab: lb };
}
// quantise a grid rect [gx0,gy0,gx1,gy1] (inclusive) to k colours and shrink by majority vote. Returns a canvas.
export function quant(full, [gx0, gy0, gx1, gy1], k = 16) {
  const gw = gx1 - gx0 + 1, gh = gy1 - gy0 + 1, fx0 = gx0 * CELL - 1, fy0 = gy0 * CELL - 1, fw = gw * CELL + 2, fh = gh * CELL + 2;
  const pts = []; for (let y = 0; y < fh; y++) for (let x = 0; x < fw; x++) pts.push(full.px(fx0 + x, fy0 + y));
  const { C, lab } = kmeans(pts, k); const col = C.map(c => snapRGB(c)); const out = new Canvas(gw, gh);
  for (let gy = 0; gy < gh; gy++) for (let gx = 0; gx < gw; gx++) { const votes = new Map();
    for (let j = -1; j <= CELL; j++) for (let i = -1; i <= CELL; i++) { const inner = i >= 0 && j >= 0 && i < CELL && j < CELL; const L = lab[(gy * CELL + 1 + j) * fw + gx * CELL + 1 + i]; const kk = col[L]; votes.set(kk, (votes.get(kk) || 0) + (inner ? 3 : 1)); }
    out.set(gx, gy, [...votes].sort((a, b) => b[1] - a[1])[0][0]); }
  return out;
}

// --- merge specks: same-colour patches of <= n pixels take the commonest colour around them ---
export function mergeSpecks(cv, n = 2, keepFn = null) {
  for (let pass = 0; pass < 2; pass++) { const seen = new Uint8Array(cv.w * cv.h);
    for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) { const k = cv.get(x, y); if (!k || seen[y * cv.w + x]) continue;
      const comp = [], st = [[x, y]]; seen[y * cv.w + x] = 1;
      while (st.length) { const [a, b] = st.pop(); comp.push([a, b]); for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = a + dx, Y = b + dy; if (X < 0 || Y < 0 || X >= cv.w || Y >= cv.h || seen[Y * cv.w + X] || cv.get(X, Y) !== k) continue; seen[Y * cv.w + X] = 1; st.push([X, Y]); } }
      if (comp.length > n || (keepFn && keepFn(k, comp))) continue;
      const cnt = new Map(); for (const [a, b] of comp) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const m = cv.get(a + dx, b + dy); if (m && m !== k) cnt.set(m, (cnt.get(m) || 0) + 1); }
      if (!cnt.size) continue; const to = [...cnt].sort((p, q) => q[1] - p[1])[0][0]; for (const [a, b] of comp) cv.set(a, b, to); } }
  return cv;
}
// --- cap the number of colours: fold the least-used colour into its nearest remaining one ---
export function capColours(cv, max = 20) {
  for (;;) { const cnt = new Map(); for (const k of cv.px) if (k) cnt.set(k, (cnt.get(k) || 0) + 1); if (cnt.size <= max) return cv;
    const order = [...cnt].sort((a, b) => a[1] - b[1]); const [k] = order[0]; let to = null, bd = 1e9; for (const [m] of order.slice(1)) { const d = dist(rgb(k), rgb(m)); if (d < bd) { bd = d; to = m; } } cv.replace(k, to); }
}
export const colourCount = cv => new Set(cv.px.filter(Boolean)).size;

// --- approach B: shrink by 2 first (cleaned picture, block mean), then cut the colours of just the piece's own pixels ---
// cv: a grid-scale canvas of cleaned colours (transparent outside the piece). k colours from k-means on those pixels,
// each centroid snapped to the palette when snapPal is true.
export function quantCanvas(cv, k = 16, snapPal = true) {
  const pts = [], idx = []; for (let i = 0; i < cv.px.length; i++) if (cv.px[i]) { pts.push(rgb(cv.px[i])); idx.push(i); }
  if (!pts.length) return cv.clone();
  const { C, lab } = kmeans(pts, Math.min(k, pts.length)); const col = C.map(c => snapPal ? snapRGB(c) : hex(c)); const o = new Canvas(cv.w, cv.h);
  idx.forEach((i, n) => { o.px[i] = col[lab[n]]; }); return o;
}

// lighter (d > 0) or darker (d < 0) version of any colour, darks leaning warm (never toward black-blue)
export function tone(k, d) { const v = rgb(k); const f = 1 + 0.16 * d; const o = v.map(c => c * f); if (d < 0) { o[0] += 4 * -d; o[2] -= 3 * -d; } return hex(o); }
// a piece's final colour pass: cut to k colours from its own pixels, merge specks, cap the count
export function finish(cv, k = 18, speck = 2, keepFn = null, cap = 20) { const q = quantCanvas(cv, k, false); mergeSpecks(q, speck, keepFn); return capColours(q, Math.max(cap, k)); }
