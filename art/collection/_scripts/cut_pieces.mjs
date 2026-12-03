// Pieces cut out of reference-1-vessel (Steve's concept art). Coordinates are in the shrunken picture
// ("ship space": the region x 260..1290, y 0..700 of the original, scaled by SCALE so the welder is 48 px).
import { Canvas } from './lib.mjs';
import { loadPNG } from './up.mjs';
import { shrink } from './concept_crop.mjs';
import { SCALE, snapAll, snap, tidy, fillFrom, keep, selout, despeckle, R, rgb, dist } from './cut.mjs';
import { rampOf, step, hsh } from './style2.mjs';

export const SHIP = { x: 260, y: 0, w: 1030, h: 700 };
export function load(refPng) {
  const raw = shrink(loadPNG(refPng), SHIP.x, SHIP.y, SHIP.w, SHIP.h, SCALE);
  return { raw, snap: snapAll(raw) };
}
const isBlueSky = k => { if (!k) return false; const [r, g, b] = rgb(k); return b > r + 12 && b >= g - 4; };
const bright = k => { const [r, g, b] = rgb(k); return r + g + b > 520 || (r > 200 && g > 150); };
const inRect = (x, y, [x0, y0, x1, y1]) => x >= x0 && x <= x1 && y >= y0 && y <= y1;
export function fillNearest(c, holes) { const H = new Set(holes.map(([x, y]) => y * c.w + x)); const out = [];
  for (const [x, y] of holes) { let best = null, bd = 99; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) for (let t = 1; t < 30; t++) { const X = x + dx * t, Y = y + dy * t; if (X < 0 || Y < 0 || X >= c.w || Y >= c.h) break; if (H.has(Y * c.w + X)) continue; const k = c.get(X, Y); if (k && t < bd) { bd = t; best = k; } break; }
    out.push([x, y, best]); } for (const [x, y, k] of out) if (k) c.set(x, y, k); return c; }
const dilate = (holes, w, h) => { const S = new Set(holes.map(([x, y]) => y * w + x)); for (const [x, y] of holes) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const X = x + dx, Y = y + dy; if (X >= 0 && Y >= 0 && X < w && Y < h) S.add(Y * w + X); } return [...S].map(i => [i % w, Math.floor(i / w)]); };
const WARMLIGHT = ['glow', 'amb', 'cloud', 'paper', 'skn'];
const offset = (cv, dx, dy, w, h) => { const o = new Canvas(w, h); o.draw(cv, dx, dy); return o; };

// ---------------- the welder (player) ----------------
// rows: [y0, y1, xmin, xmax] of the figure in ship space, so railing and machine behind are left out
const FIG = [[188, 200, 213, 229], [201, 206, 211, 230], [207, 216, 209, 237], [217, 221, 210, 230], [222, 238, 212, 229]];
export function welder(A) {
  const X0 = 206, Y0 = 188, W = 48, H = 48; const c = new Canvas(W, H);
  for (const [y0, y1, a, b] of FIG) for (let y = y0; y <= y1; y++) for (let x = a; x <= b; x++) {
    const k = A.snap.get(x, y), kr = A.raw.get(x, y); if (!k || isBlueSky(kr)) continue;
    if (x >= 233 && bright(kr)) continue;                        // welding sparks at the torch
    if (x >= 231 && y >= 215) continue;                          // the machine behind
    c.set(x - X0 + 4, y - Y0 + 0, k); }
  tidy(c, 2); despeckle(c);
  const weld = selout(c.clone(), { broken: 0.25 });
  // standing frame: take the reaching arm away and give them a hanging front arm, painted from their own back arm
  const st = c.clone(); for (let y = 0; y < H; y++) for (let x = 27; x < W; x++) if (y >= 17 && y <= 29) st.set(x, y, null);
  const arm = c.crop(7, 17, 8, 17);                             // back arm: ship x 209..216, y 205..221
  for (let y = 0; y < arm.h; y++) for (let x = 0; x < arm.w; x++) { const k = arm.get(x, y); if (k) st.set(30 - x, 17 + y, step(k, 1)); }
  tidy(st, 1); despeckle(st);
  return { weld, stand: selout(st, { broken: 0.25 }) };
}

// ---------------- engine-room wall panel (with its pipes and gauges) ----------------
export const ENGINE = [252, 151, 497, 238];
export function enginePanel(A) {
  const [x0, y0, x1, y1] = ENGINE; const c = A.snap.crop(x0, y0, x1 - x0 + 1, y1 - y0 + 1), raw = A.raw.crop(x0, y0, x1 - x0 + 1, y1 - y0 + 1);
  // take out the baked-in sparks and steam (but not the gauge faces), then paint the gap from what's around it
  const gauges = [[326, 171, 336, 182], [348, 171, 358, 182], [304, 185, 312, 194], [479, 173, 491, 186]];
  const holes = [];
  for (let y = 0; y < c.h; y++) for (let x = 0; x < c.w; x++) { const X = x + x0, Y = y + y0, kr = raw.get(x, y); if (!kr) continue;
    if (gauges.some(g => inRect(X, Y, g))) continue;
    const kk = c.get(x, y), rr = rampOf(kk), [r, g, b] = rgb(kr);
    const spark = inRect(X, Y, [252, 172, 392, 236]) && (bright(kr) || WARMLIGHT.includes(rr) || (r > 150 && r > b + 50));
    const steam = inRect(X, Y, [350, 170, 395, 208]) && ((r + g + b) > 300 || ['sky', 'lens', 'verd', 'cvs'].includes(rr));
    if (spark || steam) { c.set(x, y, null); holes.push([x, y]); } }
  fillNearest(c, dilate(holes, c.w, c.h).filter(([x, y]) => !gauges.some(g => inRect(x + x0, y + y0, g)))); tidy(c, 2);
  // the welding machine pokes in at the bottom left: keep it, it's part of the room
  return { wall: c };
}

// ---------------- hammock room (living room) ----------------
export const HAMMOCK = [161, 247, 237, 321];
export function hammockRoom(A) {
  const [x0, y0, x1, y1] = HAMMOCK; const c = A.snap.crop(x0, y0, x1 - x0 + 1, y1 - y0 + 1), raw = A.raw.crop(x0, y0, x1 - x0 + 1, y1 - y0 + 1);
  // split out the hammock (cream canvas and its ropes), the two pictures and the lamp's light, and paint the wall behind
  const props = new Canvas(c.w, c.h), glow = new Canvas(c.w, c.h), holes = [];
  for (let y = 0; y < c.h; y++) for (let x = 0; x < c.w; x++) { const X = x + x0, Y = y + y0, k = c.get(x, y), kr = raw.get(x, y); if (!k) continue;
    const [r, g, b] = rgb(kr);
    const rr = rampOf(k); const hammock = inRect(X, Y, [170, 276, 231, 306]) && (r + g + b > 330 || ['cvs', 'paper', 'cloud'].includes(rr));
    const pics = inRect(X, Y, [180, 265, 206, 281]);
    const lamp = inRect(X, Y, [194, 249, 215, 257]) && r + g + b > 380;
    if (lamp) { glow.set(x, y, k); c.set(x, y, null); holes.push([x, y]); }
    else if (hammock || pics) { props.set(x, y, k); c.set(x, y, null); holes.push([x, y]); } }
  for (const [x, y] of dilate(holes, c.w, c.h)) if (!props.get(x, y) && !glow.get(x, y) && inRect(x + x0, y + y0, [170, 276, 231, 306])) { const k = c.get(x, y); const [r, g, b] = rgb(k); if (r + g + b > 300) { props.set(x, y, k); c.set(x, y, null); holes.push([x, y]); } }
  fillNearest(c, holes); tidy(c, 2); tidy(props, 1); despeckle(props);
  return { wall: c, props: selout(props, { broken: 0.4 }), lamp_glow: glow };
}

// ---------------- deck section with railing ----------------
export const DECK = [162, 216, 209, 246];
export function deckSection(A) {
  const [x0, y0, x1, y1] = DECK; const W = x1 - x0 + 1, H = y1 - y0 + 1; const deck = new Canvas(W, H), rail = new Canvas(W, H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const k = A.snap.get(x + x0, y + y0), kr = A.raw.get(x + x0, y + y0); if (!k || isBlueSky(kr)) continue;
    if (y + y0 >= 236) deck.set(x, y, k); else rail.set(x, y, k); }
  tidy(rail, 1); despeckle(rail);
  return { deck, railing: selout(rail, { broken: 0.4 }) };
}

// ---------------- pipe: the concept pipe's own colours, swept along 48 px cells ----------------
// profile = the column of pixels across the copper pipe at ship x 392..402, y 159..170, most common colour per row
export function pipeProfile(A) { const prof = [];
  for (let y = 160; y <= 169; y++) { const cnt = new Map(); for (let x = 386; x <= 404; x++) { const k = A.snap.get(x, y); cnt.set(k, (cnt.get(k) || 0) + 1); }
    prof.push([...cnt].sort((a, b) => b[1] - a[1])[0][0]); }
  return prof; }
export function pipeCut(A, kind) {
  const prof = pipeProfile(A), n = prof.length, half = n / 2, C = 23.5, c = new Canvas(48, 48);
  const geom = { h: (x, y) => [y - C, x], v: (x, y) => [x - C, y], lu: (x, y) => [Math.hypot(x, y) - 24, Math.atan2(y, x) * 24], ld: (x, y) => [-(Math.hypot(x, y - 48) - 24), Math.atan2(y - 48, x) * 24],
    ru: (x, y) => [Math.hypot(x - 48, y) - 24, Math.atan2(y, x - 48) * 24], rd: (x, y) => [-(Math.hypot(x - 48, y - 48) - 24), Math.atan2(y - 48, x - 48) * 24] }[kind];
  for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) { const [off, al] = geom(x + 0.5, y + 0.5); const i = Math.floor(off + half); if (i < 0 || i >= n) continue;
    let k = prof[i]; if (i === 2 || i === 3) k = step(k, 1); if (i === 1) k = step(k, 2); if (hsh(Math.floor(al), i, 3) < 0.08) k = step(k, -1); c.set(x, y, k); }
  selout(c, { broken: 0.2 });
  // joint collars every cell edge, from the concept's darker band colour
  const band = prof[n - 2];
  if (kind === 'h') for (const x of [0, 1, 46, 47]) for (let y = 0; y < 48; y++) if (c.get(x, y)) c.set(x, y, x === 0 || x === 46 ? step(band, 2) : band);
  if (kind === 'v') for (const y of [0, 1, 46, 47]) for (let x = 0; x < 48; x++) if (c.get(x, y)) c.set(x, y, y === 0 || y === 46 ? step(band, 2) : band);
  return c;
}

// ---------------- wheel (top half from the concept, lower half mirrored: it's hidden behind the console) ----------------
export function wheel(A) {
  const x0 = 304, y0 = 80, W = 36, top = new Canvas(W, 17);
  for (let y = 0; y < 17; y++) for (let x = 0; x < W; x++) { const k = A.snap.get(x + x0, y + y0), kr = A.raw.get(x + x0, y + y0); if (k && !isBlueSky(kr)) top.set(x, y, k); }
  const c = new Canvas(W, 34); c.draw(top, 0, 0); for (let y = 0; y < 17; y++) for (let x = 0; x < W; x++) { const k = top.get(x, y); if (k) c.set(x, 33 - y, step(k, -1)); }
  tidy(c, 1); despeckle(c); selout(c, { broken: 0.3 });
  // in use: teal enamel on the handle pegs (the pixels outside the rim circle)
  const in_use = new Canvas(W, 34); const cx = 17.5, cy = 16.5;
  for (let y = 0; y < 34; y++) for (let x = 0; x < W; x++) { const k = c.get(x, y); if (!k) continue; const d = Math.hypot(x - cx, y - cy); if (d > 12.5) { const e = R.ink.includes(k); in_use.set(x, y, e ? R.use[0] : R.use[Math.min(4, 2 + (y < cy ? 1 : 0) + (d > 15 ? 1 : 0))]); } }
  return { wheel: c, in_use };
}

// ---------------- gauge (face and needle split) ----------------
export function gauge(A) {
  const x0 = 325, y0 = 170, c = new Canvas(13, 13);
  for (let y = 0; y < 13; y++) for (let x = 0; x < 13; x++) if (Math.hypot(x - 6, y - 6) <= 6.2) c.set(x, y, A.snap.get(x + x0, y + y0));
  // repaint the face without its baked needle, then draw the needle on its own layer
  const face = c.clone(), faceCols = []; for (let y = 2; y < 11; y++) for (let x = 2; x < 11; x++) { const k = c.get(x, y); const [r, g, b] = rgb(k); if (r + g + b > 420) faceCols.push(k); }
  const fc = faceCols.sort((a, b) => faceCols.filter(v => v === b).length - faceCols.filter(v => v === a).length)[0] || R.paper[2];
  for (let y = 0; y < 13; y++) for (let x = 0; x < 13; x++) { const d = Math.hypot(x - 6, y - 6); if (d <= 4.2) face.set(x, y, d > 3.6 && y > 6 ? step(fc, -1) : fc); }
  for (const [x, y] of [[6, 3], [3, 6], [9, 6], [4, 4], [8, 4]]) face.set(x, y, R.paper[0]);
  selout(face, { broken: 0.2 });
  const needle = new Canvas(13, 13); needle.line(6, 6, 9, 3, R.red[1]); needle.line(7, 6, 9, 4, R.red[0]); needle.set(6, 6, R.ink[0]); needle.set(6, 5, R.red[1]);
  return { face, needle };
}

// ---------------- valve: a small handwheel (the ship's wheel, shrunk) on a fitting in the concept pipe's colours ----------------
export function valve(A, wh) {
  const small = snapAll(shrink(wh.wheel, 0, 0, 36, 34, 0.42)); tidy(small, 1); despeckle(small);
  const handle = new Canvas(24, 24); handle.draw(small, Math.round(12 - small.w / 2), 0); selout(handle, { broken: 0.2 });
  const iu = snapAll(shrink(wh.in_use, 0, 0, 36, 34, 0.42)); const in_use = new Canvas(24, 24); in_use.draw(iu, Math.round(12 - small.w / 2), 0);
  // keep teal only where the handle is
  for (let y = 0; y < 24; y++) for (let x = 0; x < 24; x++) if (in_use.get(x, y) && !handle.get(x, y)) in_use.set(x, y, null);
  const prof = pipeProfile(A); const body = new Canvas(24, 24);
  for (let y = 0; y < prof.length; y++) for (let x = 0; x < 24; x++) body.set(x, 10 + y, step(prof[y], y === 1 ? 2 : (y === 2 || y === 3) ? 1 : 0));   // the pipe stub
  for (let y = 9; y <= 21; y++) for (let x = 8; x <= 15; x++) body.set(x, y, R.brz[x === 8 ? 4 : x >= 14 ? 1 : y === 9 ? 4 : 2]);              // bronze collar
  body.rect(11, 6, 2, 3, R.iron[3]); body.set(11, 6, R.iron[4]);                                                                                   // stem
  for (const [x, y] of [[9, 11], [14, 11], [9, 19], [14, 19]]) body.set(x, y, R.iron[5]);
  selout(body, { broken: 0.2 });
  const shut = new Canvas(24, 24); for (let i = 0; i < 6; i++) { shut.set(17 + i, i, R.red[2]); shut.set(22 - i, i, R.red[2]); } selout(shut, { broken: 0 });
  return { body, handle, in_use, shut_mark: shut };
}
