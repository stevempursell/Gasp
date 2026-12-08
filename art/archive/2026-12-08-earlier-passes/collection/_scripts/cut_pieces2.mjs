// Pieces cut out of reference-1-vessel, second try (see cut2.mjs): the picture is cleaned, shrunk by exactly 2, and each
// piece is cut to its own 12-20 colours taken from the concept (not forced onto the old palette, which turned them dull).
// Coordinates: the same places as cut_pieces.mjs, written in its "ship space" and converted with s() / sr().
import { Canvas } from './lib.mjs';
import { R } from './style2.mjs';
import { snap, tidy, selout, despeckle, rgb, hex } from './cut.mjs';
import { rampOf } from './style2.mjs';
import { loadFull, s, sr, finish, tone, mergeSpecks, capColours, colourCount } from './cut2.mjs';
import { fillNearest } from './cut_pieces.mjs';

// fill holes smoothly: each hole pixel becomes the average of its known neighbours, working inward (no streaks)
export function fillSmooth(c, holes) { let todo = holes.filter(([x, y]) => !c.get(x, y));
  for (let pass = 0; pass < 60 && todo.length; pass++) { const set = [], next = [];
    for (const [x, y] of todo) { const ns = []; for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { if (!dx && !dy) continue; const k = c.get(x + dx, y + dy); if (k) ns.push(rgb(k)); }
      if (ns.length >= 3 || (ns.length && pass > 6)) { const m = [0, 0, 0]; ns.forEach(v => v.forEach((q, i) => m[i] += q / ns.length)); set.push([x, y, hex(m)]); } else next.push([x, y]); }
    for (const [x, y, k] of set) c.set(x, y, k); todo = next; } return c; }
export function load(refPng) { const full = loadFull(refPng); return { full, raw: full.raw }; }
const isBlueSky = k => { if (!k) return false; const [r, g, b] = rgb(k); return b > r + 12 && b >= g - 4; };
const fringe = k => { const [r, g, b] = rgb(k); return b > r - 6; };       // sky-tinted edge pixel
const bright = k => { const [r, g, b] = rgb(k); return r + g + b > 520 || (r > 200 && g > 150); };
const inRect = (x, y, [x0, y0, x1, y1]) => x >= x0 && x <= x1 && y >= y0 && y <= y1;
const dilate = (holes, w, h) => { const S = new Set(holes.map(([x, y]) => y * w + x)); for (const [x, y] of holes) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < w && Y < h) S.add(Y * w + X); } return [...S].map(i => [i % w, Math.floor(i / w)]); };
const WARMLIGHT = ['glow', 'amb', 'cloud', 'paper', 'skn'];
const edge = (cv, x, y) => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => !cv.get(x + dx, y + dy));
// take sky-tinted pixels off a cut-out's edge (two rounds)
function defringe(cv) { for (let r = 0; r < 2; r++) { const kill = []; for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) { const k = cv.get(x, y); if (k && edge(cv, x, y) && fringe(k)) kill.push([x, y]); } for (const [x, y] of kill) cv.set(x, y, null); } return cv; }
// shrink by majority vote (no blending), for small copies such as the valve's handwheel
export function shrinkMajority(cv, f) { const W = Math.max(1, Math.round(cv.w * f)), H = Math.max(1, Math.round(cv.h * f)), o = new Canvas(W, H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const cnt = new Map(); let n = 0, tot = 0;
    for (let sy = Math.floor(y / f); sy < Math.floor((y + 1) / f); sy++) for (let sx = Math.floor(x / f); sx < Math.floor((x + 1) / f); sx++) { tot++; const k = cv.get(sx, sy); if (!k) continue; n++; cnt.set(k, (cnt.get(k) || 0) + 1); }
    if (n * 2 >= tot && cnt.size) o.set(x, y, [...cnt].sort((a, b) => b[1] - a[1])[0][0]); }
  return o; }
// move a figure so its lowest pixel sits on the bottom row
function feetDown(cv) { let maxY = 0; for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) if (cv.get(x, y)) maxY = y; const o = new Canvas(cv.w, cv.h); o.draw(cv, 0, cv.h - 1 - maxY); return o; }
// remove opaque islands (any colours, 8-connected) smaller than n pixels
export function dropSmall(cv, n) { const seen = new Uint8Array(cv.w * cv.h);
  for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) { if (!cv.get(x, y) || seen[y * cv.w + x]) continue; const comp = [], st = [[x, y]]; seen[y * cv.w + x] = 1;
    while (st.length) { const [a, b] = st.pop(); comp.push([a, b]); for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const X = a + dx, Y = b + dy; if (X < 0 || Y < 0 || X >= cv.w || Y >= cv.h || seen[Y * cv.w + X] || !cv.get(X, Y)) continue; seen[Y * cv.w + X] = 1; st.push([X, Y]); } }
    if (comp.length < n) for (const [a, b] of comp) cv.set(a, b, null); }
  return cv; }
export function height(cv) { let a = 1e9, b = -1; for (let y = 0; y < cv.h; y++) for (let x = 0; x < cv.w; x++) if (cv.get(x, y)) { a = Math.min(a, y); b = Math.max(b, y); } return b - a + 1; }

// ---------------- the welder (player) ----------------
const FIG = [[188, 200, 213, 229], [201, 206, 211, 230], [207, 216, 209, 237], [217, 221, 210, 230], [222, 238, 212, 229]];
export function welder(A, fix = null) {
  const X0 = s(206) - 4, Y0 = s(188) - 2, c = new Canvas(48, 48);
  for (const [y0, y1, a, b] of FIG) for (let y = s(y0); y <= s(y1); y++) for (let x = s(a); x <= s(b); x++) {
    const kr = A.raw.get(x, y); if (!kr || isBlueSky(kr)) continue;
    if (x >= s(233) && bright(kr)) continue;                       // welding sparks at the torch
    if (x >= s(231) && y >= s(215)) continue;                      // the machine behind
    c.set(x - X0, y - Y0, kr); }
  defringe(c); despeckle(c);
  let q = finish(c, 14, 2); tidy(q, 1); despeckle(q);
  // put the feet one row above the bottom (the outline takes the last row), then the hand fixes, in final frame coordinates
  let maxY = 0; for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) if (q.get(x, y)) maxY = y; const dy = 46 - maxY; { const o = new Canvas(48, 48); o.draw(q, 0, dy); q = o; }
  if (fix) fix(q, 'weld');
  const weld = selout(q.clone(), { broken: 0.25 });
  // standing frame: take the reaching arm away and give them a hanging front arm, copied from their own back arm
  const st = q.clone(), ax = s(209) - X0, ay = s(205) - Y0 + dy, aw = s(216) - s(209) + 1, ah = s(221) - s(205) + 1;
  for (let y = 0; y < 48; y++) for (let x = s(229) - X0; x < 48; x++) if (y >= ay && y <= s(217) - Y0 + dy) st.set(x, y, null);
  const arm = q.crop(ax, ay, aw, ah), right = s(232) - X0;
  for (let y = 0; y < arm.h; y++) for (let x = 0; x < arm.w; x++) { const k = arm.get(x, y); if (k) st.set(right - x, ay + y, tone(k, 0.5)); }
  const st2 = capColours(mergeSpecks(st, 1), 20); tidy(st2, 1); despeckle(st2); if (fix) fix(st2, 'stand');
  return { weld, stand: selout(st2, { broken: 0.25 }), height: height(weld) };
}

// ---------------- engine-room wall panel ----------------
export let E_HOLES = []; export let K_ROOM = 20; export const setK = k => { K_ROOM = k; };
export const ENGINE = sr([252, 151, 497, 238]);
export function enginePanel(A, fix = null) {
  const [x0, y0, x1, y1] = ENGINE; const c = A.raw.crop(x0, y0, x1 - x0 + 1, y1 - y0 + 1), raw = c.clone();
  const gauges = [[326, 171, 336, 182], [348, 171, 358, 182], [304, 185, 312, 194], [479, 173, 491, 186]].map(sr);
  // in the panel's own coordinates: the spark cloud, the welding glow at the far left, the steam puff
  const SPARK = [62, 34, 100, 74], GLOW = [0, 26, 14, 58], STEAM = [96, 20, 120, 48]; const holes = [];
  const lum = (x, y) => { const k = raw.get(x, y); if (!k) return 0; const [r, g, b] = rgb(k); return r * 0.3 + g * 0.59 + b * 0.11; };
  for (let y = 0; y < c.h; y++) for (let x = 0; x < c.w; x++) { const X = x + x0, Y = y + y0, kr = raw.get(x, y); if (!kr) continue;
    if (gauges.some(g => inRect(X, Y, g))) continue;
    const [r, g, b] = rgb(kr), L = lum(x, y); let around = 0; for (const [dx, dy] of [[2, 0], [-2, 0], [0, 2], [0, -2]]) around += lum(x + dx, y + dy) / 4;
    const spark = (inRect(x, y, SPARK) || inRect(x, y, GLOW)) && (bright(kr) || L > around + 28 || (r > 170 && g > 110));
    const steam = inRect(x, y, STEAM) && (L > 105 || b > r - 8);
    if (spark || steam) { c.set(x, y, null); holes.push([x, y]); } }
  const hs = dilate(holes, c.w, c.h).filter(([x, y]) => !gauges.some(g => inRect(x + x0, y + y0, g))); E_HOLES = hs; for (const [x, y] of hs) c.set(x, y, null); fillSmooth(c, hs);
  let q = finish(c, K_ROOM, 3); if (fix) q = fix(q);
  return { wall: q };
}

// ---------------- hammock room ----------------
export const HAMMOCK = sr([161, 247, 237, 321]);
export function hammockRoom(A) {
  const [x0, y0, x1, y1] = HAMMOCK; const c = A.raw.crop(x0, y0, x1 - x0 + 1, y1 - y0 + 1);
  const props = new Canvas(c.w, c.h), glow = new Canvas(c.w, c.h), holes = [];
  const HM = sr([170, 276, 231, 306]), PICS = sr([180, 265, 206, 281]), LAMP = sr([194, 249, 215, 257]);
  for (let y = 0; y < c.h; y++) for (let x = 0; x < c.w; x++) { const X = x + x0, Y = y + y0, kr = c.get(x, y); if (!kr) continue;
    const [r, g, b] = rgb(kr), rr = rampOf(snap(kr));
    const hammock = inRect(X, Y, HM) && (r + g + b > 330 || ['cvs', 'paper', 'cloud'].includes(rr));
    const lamp = inRect(X, Y, LAMP) && r + g + b > 380;
    if (lamp) { glow.set(x, y, kr); c.set(x, y, null); holes.push([x, y]); }
    else if (hammock || inRect(X, Y, PICS)) { props.set(x, y, kr); c.set(x, y, null); holes.push([x, y]); } }
  for (const [x, y] of dilate(holes, c.w, c.h)) if (!props.get(x, y) && !glow.get(x, y) && inRect(x + x0, y + y0, HM)) { const k = c.get(x, y); if (!k) continue; const [r, g, b] = rgb(k); if (r + g + b > 300) { props.set(x, y, k); c.set(x, y, null); holes.push([x, y]); } }
  fillNearest(c, holes);
  const wall = finish(c, 18, 3), pr = dropSmall(finish(props, 12, 2), 12); despeckle(pr);
  return { wall, props: selout(pr, { broken: 0.4 }), lamp_glow: finish(glow, 5, 1) };
}

// ---------------- deck section with railing ----------------
export const DECK = sr([162, 216, 209, 246]);
export function deckSection(A) {
  const [x0, y0, x1, y1] = DECK; const W = x1 - x0 + 1, H = y1 - y0 + 1; const deck = new Canvas(W, H), rail = new Canvas(W, H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const kr = A.raw.get(x + x0, y + y0); if (!kr || isBlueSky(kr)) continue;
    if (y + y0 >= s(236)) deck.set(x, y, kr); else rail.set(x, y, kr); }
  defringe(rail); despeckle(rail);
  const r2 = finish(rail, 12, 2); despeckle(r2);
  return { deck: finish(deck, 12, 2), railing: selout(r2, { broken: 0.4 }) };
}

// ---------------- pipe: the concept pipe's own colours (the average across each row of it), swept along 48 px cells ----------------
export function pipeProfile(A) { const prof = [];
  for (let y = s(160); y <= s(169); y++) { const m = [0, 0, 0]; let n = 0; for (let x = s(386); x <= s(404); x++) { const v = rgb(A.raw.get(x, y)); for (let c = 0; c < 3; c++) m[c] += v[c]; n++; }
    prof.push(hex(m.map(v => v / n))); }
  return prof; }
export function pipeCut(A, kind) {
  const prof = pipeProfile(A), n = prof.length, half = n / 2, C = 23.5, c = new Canvas(48, 48);
  const geom = { h: (x, y) => [y - C, x], v: (x, y) => [x - C, y], lu: (x, y) => [Math.hypot(x, y) - 24, 0], ld: (x, y) => [-(Math.hypot(x, y - 48) - 24), 0],
    ru: (x, y) => [Math.hypot(x - 48, y) - 24, 0], rd: (x, y) => [-(Math.hypot(x - 48, y - 48) - 24), 0] }[kind];
  for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) { const [off] = geom(x + 0.5, y + 0.5); const i = Math.floor(off + half); if (i < 0 || i >= n) continue;
    let k = prof[i]; if (i === 1) k = tone(k, 1.2); else if (i === 2) k = tone(k, 0.6); c.set(x, y, k); }
  selout(c, { broken: 0.2 });
  const band = tone(prof[n - 2], -1);
  if (kind === 'h') for (const x of [0, 1, 46, 47]) for (let y = 0; y < 48; y++) if (c.get(x, y)) c.set(x, y, x === 0 || x === 46 ? tone(prof[n - 2], 0.6) : band);
  if (kind === 'v') for (const y of [0, 1, 46, 47]) for (let x = 0; x < 48; x++) if (c.get(x, y)) c.set(x, y, y === 0 || y === 46 ? tone(prof[n - 2], 0.6) : band);
  return c;
}

// ---------------- wheel (top half from the concept, lower half mirrored, it's hidden in the concept) ----------------
export function wheel(A, fix = null) {
  const x0 = s(304), y0 = s(80), W = s(36), HH = s(17), top = new Canvas(W, HH);
  for (let y = 0; y < HH; y++) for (let x = 0; x < W; x++) { const kr = A.raw.get(x + x0, y + y0); if (kr && !isBlueSky(kr)) top.set(x, y, kr); }
  defringe(top); despeckle(top);
  const t2 = finish(top, 14, 2); despeckle(t2);
  let c = new Canvas(W, HH * 2); c.draw(t2, 0, 0); for (let y = 0; y < HH; y++) for (let x = 0; x < W; x++) { const k = t2.get(x, y); if (k) c.set(x, HH * 2 - 1 - y, tone(k, -0.7)); }
  if (fix) { // redraw by hand in the cut's own wood colours: darkest, middle, light, lightest of the concept's wheel
    const L = k => { const [r, g, b] = rgb(k); return r * 0.3 + g * 0.59 + b * 0.11; }; const ws = t2.px.filter(k => k && rgb(k)[0] > rgb(k)[2] + 15).sort((a, b) => L(a) - L(b));
    const at = p => ws[Math.min(ws.length - 1, Math.floor(p * ws.length))]; c = fix(34, 34, [at(0.15), at(0.45), at(0.75), at(0.95)]); }
  selout(c, { broken: 0.3 });
  const in_use = new Canvas(c.w, c.h); const cx = (c.w - 1) / 2, cy = (c.h - 1) / 2, rim = fix ? 11.6 : 12.5 * W / 36;
  for (let y = 0; y < c.h; y++) for (let x = 0; x < c.w; x++) { const k = c.get(x, y); if (!k) continue; const d = Math.hypot(x - cx, y - cy); if (d > rim) { const e = R.ink.includes(k); in_use.set(x, y, e ? R.use[0] : R.use[Math.min(4, 2 + (y < cy ? 1 : 0) + (d > rim + 2.5 ? 1 : 0))]); } }
  return { wheel: c, in_use };
}

// ---------------- gauge (face and needle split) ----------------
export function gauge(A) {
  const x0 = s(325), y0 = s(170), N = 12, cc = 5.5, c = new Canvas(N, N);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) if (Math.hypot(x - cc, y - cc) <= 5.9) c.set(x, y, A.raw.get(x + x0, y + y0));
  const rim = finish(c, 6, 1);
  const face = rim.clone(), cols = []; for (let y = 2; y < N - 2; y++) for (let x = 2; x < N - 2; x++) { const k = c.get(x, y); const [r, g, b] = rgb(k); if (r + g + b > 420) cols.push(k); }
  const m = [0, 0, 0]; cols.forEach(k => rgb(k).forEach((v, i) => m[i] += v / cols.length)); const fc = cols.length ? hex(m) : R.paper[2];
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const d = Math.hypot(x - cc, y - cc); if (d <= 3.9) face.set(x, y, d > 3.2 && y > cc ? tone(fc, -0.8) : fc); }
  for (const [x, y] of [[5, 2], [6, 2], [2, 5], [9, 5], [3, 3], [8, 3]]) face.set(x, y, R.paper[0]);
  selout(face, { broken: 0.2 });
  const needle = new Canvas(N, N); needle.line(5, 6, 8, 3, R.red[1]); needle.line(6, 6, 8, 4, R.red[0]); needle.set(5, 6, R.ink[0]); needle.set(6, 5, R.red[1]);
  return { face, needle };
}

// ---------------- valve: a small handwheel (the ship's wheel, shrunk by majority vote) on a fitting ----------------
export function valve(A, wh) {
  const small = shrinkMajority(wh.wheel, 0.44); despeckle(small);
  const handle = new Canvas(24, 24); handle.draw(small, Math.round(12 - small.w / 2), 0); selout(handle, { broken: 0.2 });
  const iu = shrinkMajority(wh.in_use, 0.44); const in_use = new Canvas(24, 24); in_use.draw(iu, Math.round(12 - small.w / 2), 0);
  for (let y = 0; y < 24; y++) for (let x = 0; x < 24; x++) if (in_use.get(x, y) && !handle.get(x, y)) in_use.set(x, y, null);
  const prof = pipeProfile(A); const body = new Canvas(24, 24);
  for (let y = 0; y < prof.length; y++) for (let x = 0; x < 24; x++) body.set(x, 11 + y, y === 1 ? tone(prof[y], 1.2) : y === 2 ? tone(prof[y], 0.6) : prof[y]);
  for (let y = 9; y <= 21; y++) for (let x = 8; x <= 15; x++) body.set(x, y, R.brz[x === 8 ? 4 : x >= 14 ? 1 : y === 9 ? 4 : 2]);
  body.rect(11, 6, 2, 3, R.iron[3]); body.set(11, 6, R.iron[4]);
  for (const [x, y] of [[9, 11], [14, 11], [9, 19], [14, 19]]) body.set(x, y, R.iron[5]);
  selout(body, { broken: 0.2 });
  const shut = new Canvas(24, 24); for (let i = 0; i < 6; i++) { shut.set(17 + i, i, R.red[2]); shut.set(22 - i, i, R.red[2]); } selout(shut, { broken: 0 });
  return { body, handle, in_use, shut_mark: shut };
}
export { colourCount };
