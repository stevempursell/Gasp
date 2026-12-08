// GASP room kit, railing, pipes, valve, cleat. All functions return Canvas (or {layer: Canvas}).
import { Canvas, PAL as P } from './lib.mjs';

// ---------- colour variants ----------
const COLD = { [P.wood0]: P.cwood1, [P.wood1]: P.cwood2, [P.wood2]: P.cwood3, [P.wood3]: P.cwood4, [P.wood4]: P.cwood4,
  [P.iron2]: P.iron1, [P.iron3]: P.iron2, [P.iron4]: P.iron3, [P.brs2]: P.brs1, [P.brs3]: P.brs2 };
const WARM = { [P.wood1]: P.wood2, [P.wood2]: P.wood3, [P.wood3]: P.wood4, [P.wood4]: P.wood5, [P.iron1]: P.iron2, [P.iron2]: P.iron3,
  [P.iron3]: P.iron4, [P.brs1]: P.brs2, [P.brs2]: P.brs3 };
export const toCold = cv => { const c = cv.clone(); c.map(k => COLD[k] || k); return c; };
export const toWarm = cv => { const c = cv.clone(); c.map(k => WARM[k] || k); return c; };
// back walls: warm = the base boards (kept darker than anything in front of them), cold = greyer and darker still
export const wallWarm = cv => { const c = cv.clone(); c.map(k => k === P.iron2 ? P.iron2 : k); return c; };

// ---------- back wall: wood planks (base look; warm/cold made from it) ----------
export function wallPlank() {
  // two horizontal boards per tile, 8 px each: top edge lit, bottom edge in shadow; butt joints staggered
  const c = new Canvas(16, 16);
  for (let y = 0; y < 16; y++) { const py = y % 8; const k = py === 0 ? P.wood2 : py === 7 ? P.wood0 : py === 6 ? P.wood1 : P.wood1; c.hline(0, 15, y, k); }
  c.hline(11, 13, 4, P.wood2); // faint grain
  for (const [x, y] of [[3, 2], [11, 2], [7, 10], [15, 10]]) c.set(x, y, P.wood0); // nail heads
  return c;
}
// ---------- back wall: riveted iron plate ----------
// variant: same boards with a butt joint (use now and then so long walls don't stripe)
export function wallPlankSeam() { const c = wallPlank(); c.vline(5, 8, 14, P.wood0); c.set(6, 8, P.wood2); c.vline(12, 0, 6, P.wood0); c.set(13, 0, P.wood2); return c; }
export function wallIron() {
  const c = new Canvas(16, 16); c.rect(0, 0, 16, 16, P.iron1);
  c.rect(1, 1, 14, 14, P.iron2); c.hline(1, 14, 1, P.iron3); c.vline(1, 1, 14, P.iron3);
  c.hline(0, 15, 15, P.iron0); c.vline(15, 0, 15, P.iron0);
  for (const [x, y] of [[3, 3], [12, 3], [3, 12], [12, 12], [7, 3], [7, 12]]) { c.set(x, y, P.iron4); c.set(x + 1, y, P.iron1); c.set(x, y + 1, P.iron1); c.set(x + 1, y + 1, P.iron0); }
  return c;
}
// ---------- floor / deck tile (side view: walk surface on top, slab face below) ----------
export function deck(variant = 'plain') {
  const c = new Canvas(16, 16);
  c.hline(0, 15, 0, P.wood5); c.hline(0, 15, 1, P.wood4); c.hline(0, 15, 2, P.wood3); c.hline(0, 15, 3, P.wood0);
  for (let y = 4; y <= 12; y++) c.hline(0, 15, y, P.wood2);
  c.hline(0, 15, 4, P.wood3); c.hline(0, 15, 8, P.wood1); c.hline(0, 15, 9, P.wood3);
  c.hline(0, 15, 13, P.wood1); c.hline(0, 15, 14, P.wood0); c.hline(0, 15, 15, P.ink);
  c.vline(0, 4, 7, P.wood1); c.vline(8, 9, 12, P.wood1); // butt joints
  const nails = variant === 'plain_b' ? [[6, 6], [9, 11]] : [[2, 6], [13, 6], [5, 11], [11, 11]];
  for (const [x, y] of nails) { c.set(x, y, P.wood0); c.set(x, y - 1, P.wood4); }
  if (variant === 'plain_b') { c.vline(0, 4, 7, P.wood2); c.vline(11, 4, 7, P.wood1); c.vline(8, 9, 12, P.wood2); c.vline(3, 9, 12, P.wood1); }
  c.set(6, 1, P.wood3); c.set(7, 1, P.wood3); c.set(12, 2, P.wood2); // board grain on the walk surface
  if (variant === 'ring') { // tie-down ring socket: iron plate + ring standing on the deck
    c.hline(5, 10, 3, P.iron1); c.hline(5, 10, 4, P.iron2); c.set(6, 4, P.iron4); c.set(9, 4, P.iron4);
  }
  if (variant === 'scuffed') { c.hline(3, 6, 1, P.wood3); c.hline(10, 12, 0, P.wood4); c.set(9, 1, P.wood2); }
  return c;
}
// ring that stands on the socket (8x8), drawn above the deck top
export function tieRing() { const c = new Canvas(8, 8);
  c.hline(2, 5, 0, P.iron3); c.set(1, 1, P.iron3); c.set(2, 1, P.iron4); c.set(5, 1, P.iron2); c.set(6, 1, P.iron2);
  c.set(1, 2, P.iron3); c.set(6, 2, P.iron1); c.set(1, 3, P.iron2); c.set(2, 3, P.iron2); c.set(5, 3, P.iron1); c.set(6, 3, P.iron1); c.hline(2, 5, 4, P.iron1);
  c.hline(1, 6, 5, P.iron2); c.hline(0, 7, 6, P.iron3); c.hline(0, 7, 7, P.iron0); c.set(0, 6, P.iron4);
  return c; }
// deck slab end cap (where a deck stops at a post or railing end)
export function deckEnd() {
  const c = deck(); for (let y = 3; y <= 14; y++) { c.set(13, y, P.iron1); c.set(14, y, P.iron2); c.set(15, y, P.iron0); }
  c.hline(12, 15, 0, P.wood4); c.set(14, 5, P.iron4); c.set(14, 11, P.iron4); c.vline(12, 4, 13, P.wood1); return c; }

// ---------- room post: thin timber, 16 wide x 80 tall (between floor slab and roof slab) ----------
export function post(h = 80) {
  const c = new Canvas(16, h);
  for (let y = 0; y < h; y++) { c.set(4, y, P.ink); c.set(5, y, P.wood4); c.set(6, y, P.wood3); c.set(7, y, P.wood3); c.set(8, y, P.wood2); c.set(9, y, P.wood1); c.set(10, y, P.wood0); c.set(11, y, P.ink); }
  for (const [y0, y1] of [[18, 24], [50, 53]]) for (let y = y0; y <= y1; y++) c.set(7, y, P.wood2); // grain
  const bracket = (y0) => { // iron band, 10 wide, 6 tall
    c.rect(3, y0, 10, 6, P.iron2); c.hline(3, 12, y0, P.iron3); c.hline(3, 12, y0 + 5, P.iron0); c.vline(3, y0, y0 + 5, P.ink); c.vline(12, y0, y0 + 5, P.ink);
    c.hline(4, 11, y0 - 1 < 0 ? y0 : y0 - 1, y0 - 1 < 0 ? P.iron3 : P.ink); c.hline(4, 11, y0 + 6 < h ? y0 + 6 : y0 + 5, P.ink);
    c.set(5, y0 + 2, P.iron4); c.set(10, y0 + 2, P.iron4); c.set(5, y0 + 3, P.iron0); c.set(10, y0 + 3, P.iron0); };
  bracket(0); bracket(Math.floor(h / 2) - 3); bracket(h - 6);
  // corner knee braces into the roof (little diagonal struts) left to the game as separate pieces
  return c;
}

// ---------- railing: 16 x 32 tile, end post, snapped ends ----------
function railTop(c, x0, x1) { c.hline(x0, x1, 0, P.ink); c.hline(x0, x1, 1, P.wood5); c.hline(x0, x1, 2, P.wood3); c.hline(x0, x1, 3, P.wood1); c.hline(x0, x1, 4, P.ink); }
function railLow(c, x0, x1) { c.hline(x0, x1, 25, P.ink); c.hline(x0, x1, 26, P.wood3); c.hline(x0, x1, 27, P.wood1); c.hline(x0, x1, 28, P.ink); }
function baluster(c, x, broken = 0) { // 3 wide turned spindle from y5 to y24, centre column x+1
  for (let y = 5 + broken; y <= 24; y++) { const bulge = (y >= 11 && y <= 17) ? 1 : 0;
    c.set(x - bulge, y, P.ink); c.set(x + 1 - bulge + bulge, y, null);
    c.set(x - bulge, y, P.ink); for (let i = 1; i <= 2 + bulge * 2; i++) c.set(x - bulge + i, y, i === 1 ? P.wood4 : (i === 2 + bulge * 2 ? P.wood1 : P.wood3));
    c.set(x + 3 + bulge, y, P.ink); }
  for (const y of [10, 18]) { c.hline(x, x + 2, y, P.wood1); }
  for (let y = 29; y <= 31; y++) { c.set(x, y, P.ink); c.set(x + 1, y, P.wood2); c.set(x + 2, y, P.wood1); c.set(x + 3, y, P.ink); } // foot below low rail
}
export function railing() { const c = new Canvas(16, 32); baluster(c, 2); baluster(c, 10); railTop(c, 0, 15); railLow(c, 0, 15); return c; }
export function railEnd() { const c = new Canvas(16, 32); baluster(c, 2); railTop(c, 0, 9); railLow(c, 0, 9);
  // newel post
  for (let y = 0; y < 32; y++) { c.set(9, y, P.ink); c.set(10, y, P.wood4); c.set(11, y, P.wood3); c.set(12, y, P.wood2); c.set(13, y, P.wood1); c.set(14, y, P.ink); }
  c.rect(8, 0, 8, 3, P.wood3); c.hline(8, 15, 0, P.ink); c.hline(9, 14, 1, P.wood5); c.hline(8, 15, 3, P.ink); c.vline(8, 0, 3, P.ink); c.vline(15, 0, 3, P.ink); c.set(14, 2, P.wood1);
  c.hline(9, 14, 31, P.ink); return c; }
// snapped end (rail broken off on the right side; mirror for the other side). Warning stripes on the broken ends.
export function railSnapped() { const c = new Canvas(16, 32); baluster(c, 2);
  railTop(c, 0, 9); railLow(c, 0, 6);
  // jagged break on top rail
  c.set(10, 1, P.wood4); c.set(10, 2, P.wood3); c.set(11, 2, P.wood3); c.set(10, 3, P.wood1); c.set(10, 0, null); c.set(11, 1, P.ink); c.set(12, 2, P.ink); c.set(11, 3, P.ink); c.set(10, 4, P.ink);
  c.set(7, 26, P.wood3); c.set(8, 26, P.ink); c.set(7, 27, P.ink);
  // warning stripes wrapped round the broken top rail (yellow/ink diagonal), shape + colour
  for (let x = 5; x <= 9; x++) for (let y = 1; y <= 3; y++) c.set(x, y, ((x + y) % 3 === 0) ? P.ink : P.warn);
  // snapped baluster stub
  for (let y = 20; y <= 24; y++) { c.set(10, y, P.ink); c.set(11, y, P.wood3); c.set(12, y, P.wood1); c.set(13, y, P.ink); } c.set(11, 19, P.ink); c.set(12, 19, P.ink); c.set(12, 18, P.ink);
  for (let y = 29; y <= 31; y++) { c.set(10, y, P.ink); c.set(11, y, P.wood2); c.set(12, y, P.wood1); c.set(13, y, P.ink); }
  c.hline(10, 13, 25, P.ink);
  return c; }

// ---------- pipes: 48 x 48 cells, pipe 10 px thick centred on the cell (rows 19..28) ----------
const XS = [P.cop2, P.cop4, P.cop3, P.cop3, P.cop2, P.cop2, P.cop1, P.cop1, P.cop0, P.cop0];
const C = 23.5;
function pipeColour(off) { const i = Math.floor(off + 5); return (i < 0 || i > 9) ? null : XS[i]; }
// draw pipe with offset function: f(x,y) -> {off, along} or null
function pipeFill(c, f) { for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) { const r = f(x + 0.5, y + 0.5); if (r == null) continue; const k = pipeColour(r); if (k) c.set(x, y, k); } }
function flangeH(c, x0) { // vertical flange plate across a horizontal pipe at the cell edge, 3 wide
  for (let y = 15; y <= 32; y++) for (let x = x0; x < x0 + 3; x++) c.set(x, y, x === x0 ? P.brs3 : (x === x0 + 2 ? P.brs0 : P.brs1));
  c.hline(x0, x0 + 2, 15, P.brs4); c.hline(x0, x0 + 2, 32, P.brs0);
  for (const y of [17, 30]) { c.set(x0 + 1, y, P.iron4); c.set(x0 + 1, y + 1, P.iron1); } }
function flangeV(c, y0) { for (let x = 15; x <= 32; x++) for (let y = y0; y < y0 + 3; y++) c.set(x, y, y === y0 ? P.brs3 : (y === y0 + 2 ? P.brs0 : P.brs1));
  c.vline(15, y0, y0 + 2, P.brs4); c.vline(32, y0, y0 + 2, P.brs0);
  for (const x of [17, 30]) { c.set(x, y0 + 1, P.iron4); c.set(x + 1, y0 + 1, P.iron1); } }
const outl = c => { c.outline(P.ink); return c; };

export function pipeStraightH() { const c = new Canvas(48, 48); pipeFill(c, (x, y) => (y - C)); c.outline(P.ink);
  flangeH(c, 0); flangeH(c, 45); c.vline(0, 14, 33, P.ink); c.vline(47, 14, 33, P.ink); c.hline(0, 2, 14, P.ink); c.hline(45, 47, 14, P.ink); c.hline(0, 2, 33, P.ink); c.hline(45, 47, 33, P.ink);
  // a weld seam in the middle of the run
  for (let y = 19; y <= 28; y++) c.set(24, y, y < 22 ? P.cop3 : P.cop1);
  return c; }
export function pipeStraightV() { const c = new Canvas(48, 48); pipeFill(c, (x, y) => (x - C)); c.outline(P.ink);
  flangeV(c, 0); flangeV(c, 45); c.hline(14, 33, 0, P.ink); c.hline(14, 33, 47, P.ink); c.vline(14, 0, 2, P.ink); c.vline(14, 45, 47, P.ink); c.vline(33, 0, 2, P.ink); c.vline(33, 45, 47, P.ink);
  for (let x = 19; x <= 28; x++) c.set(x, 24, x < 22 ? P.cop3 : P.cop1);
  return c; }
// corner joining the LEFT edge and the TOP edge
export function pipeCornerLU() { const c = new Canvas(48, 48); pipeFill(c, (x, y) => { const r = Math.hypot(x, y); return r - C; }); c.outline(P.ink);
  flangeH(c, 0); flangeV(c, 0);
  c.vline(0, 14, 33, P.ink); c.hline(0, 2, 33, P.ink); c.hline(14, 33, 0, P.ink); c.vline(33, 0, 2, P.ink);
  return c; }
// burst overlay frames (drawn on top of the straight). 0 bulge, 1 split, 2 peeled open
export function pipeBurst(frame) { const c = new Canvas(48, 48);
  const bulge = [2, 3, 3][frame];
  pipeFill(c, (x, y) => { if (x < 16 || x > 32) return null; const t = Math.cos((x - 24) / 8 * Math.PI / 2); const r = 5 + bulge * Math.max(0, t); const off = (y - C) / r * 5; return Math.abs(y - C) < r ? off : null; });
  c.outline(P.ink);
  if (frame >= 1) { // split along the top
    for (const [x, y] of [[20, 18], [21, 19], [22, 18], [23, 19], [24, 20], [25, 19], [26, 18], [27, 19], [28, 18]]) c.set(x, y, P.ink); }
  if (frame === 2) { // peeled open: dark hole, curled flaps
    for (let x = 19; x <= 29; x++) for (let y = 17; y <= 22; y++) { const d = Math.abs(x - 24) / 5.5 + Math.abs(y - 20) / 3.5; if (d < 1) c.set(x, y, d < 0.6 ? P.ink : P.cop0); }
    for (const [x, y, k] of [[17, 15, P.cop3], [18, 14, P.cop4], [16, 14, P.ink], [17, 13, P.ink], [18, 13, P.ink], [19, 14, P.ink], [18, 15, P.cop2], [19, 16, P.cop2], [16, 15, P.ink], [17, 16, P.ink],
      [30, 14, P.cop3], [31, 13, P.cop4], [32, 13, P.ink], [31, 12, P.ink], [30, 12, P.ink], [30, 15, P.cop2], [29, 16, P.cop2], [32, 14, P.ink], [31, 15, P.ink],
      [22, 16, P.cop1], [23, 15, P.cop2], [25, 15, P.cop2], [26, 16, P.cop1], [24, 15, P.ink], [22, 15, P.ink], [26, 15, P.ink], [23, 14, P.ink], [25, 14, P.ink]]) c.set(x, y, k); }
  return c; }
// open end: pipe from the BOTTOM edge, ending in a flared mouth facing up
export function pipeOpenUp() { const c = new Canvas(48, 48);
  pipeFill(c, (x, y) => y > 16 ? (x - C) : null); c.outline(P.ink); flangeV(c, 45); c.hline(14, 33, 47, P.ink); c.vline(14, 45, 47, P.ink); c.vline(33, 45, 47, P.ink);
  // bell mouth
  for (let y = 11; y <= 17; y++) { const w = 7 + Math.round((17 - y) * 0.5); for (let x = 24 - w; x <= 23 + w; x++) { const off = (x - C) / w * 5; c.set(x, y, pipeColour(off)); } c.set(23 - w, y, P.ink); c.set(24 + w, y, P.ink); }
  c.hline(13, 34, 10, P.ink); c.hline(14, 33, 11, P.cop4);
  for (let x = 17; x <= 30; x++) c.set(x, 12, P.ink); for (let x = 19; x <= 28; x++) c.set(x, 13, P.cop0); // dark mouth
  c.hline(16, 31, 18, P.cop1);
  return c; }
// "you can start here" ring (usable colour), separate layer
export function startRing() { const c = new Canvas(48, 48);
  for (let a = 0; a < 360; a += 3) { for (const r of [14, 15]) { const x = Math.round(24 + Math.cos(a * Math.PI / 180) * r), y = Math.round(10 + Math.sin(a * Math.PI / 180) * r * 0.5);
    const seg = Math.floor(a / 30) % 3 !== 2; if (seg) c.set(x, y, r === 14 ? P.use3 : P.use1); } }
  return c; }
// single-colour outline version for "being laid"
export function layOutline(piece) { const m = new Canvas(48, 48); m.px = piece.px.map(p => p ? 'x' : null);
  const o = new Canvas(48, 48); for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) { if (!m.get(x, y)) continue;
    if ([[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => !m.get(x + dx, y + dy))) o.set(x, y, P.cvs3); else if ((x + y) % 4 === 0) o.set(x, y, P.cvs3); }
  return o; }
// brass stripe along a horizontal pipe (laid by the player)
export function laidStripeH() { const c = new Canvas(48, 48); for (let x = 3; x <= 44; x++) { c.set(x, 25, P.brs3); c.set(x, 26, P.brs1); } return c; }

// ---------- valve 24 x 24 (pipe centre at y 15) ----------
export function valve(usable, state = 'open') {
  const body = new Canvas(24, 24);
  // brass body round the pipe: a round-shouldered box, 10 wide
  for (let y = 8; y <= 21; y++) for (let x = 7; x <= 16; x++) { if ((y === 8 || y === 21) && (x === 7 || x === 16)) continue;
    const k = x <= 8 ? P.brs3 : x >= 15 ? P.brs0 : x >= 13 ? P.brs1 : P.brs2; body.set(x, y, k); }
  body.hline(8, 15, 8, P.brs4); body.hline(8, 15, 21, P.brs0);
  body.hline(6, 17, 14, P.brs1); body.hline(6, 17, 15, P.brs1); body.set(6, 14, P.brs2); // band where the pipe enters
  for (const [x, y] of [[9, 10], [14, 10], [9, 19], [14, 19]]) body.set(x, y, P.iron4);
  body.rect(10, 6, 4, 2, P.iron2); body.set(10, 6, P.iron3); // stem
  outl(body);
  const handle = new Canvas(24, 24);
  const [h0, h1, h2, h3, h4] = usable ? [P.use0, P.use1, P.use2, P.use3, P.use4] : [P.iron0, P.iron1, P.iron2, P.iron3, P.iron4];
  if (state === 'open') { // lever along the pipe
    for (let x = 2; x <= 21; x++) { handle.set(x, 3, h3); handle.set(x, 4, h2); handle.set(x, 5, h1); }
    handle.rect(1, 2, 3, 5, h2); handle.set(1, 2, h4); handle.set(2, 2, h3); handle.rect(20, 2, 3, 5, h2); handle.set(20, 2, h4); handle.set(22, 6, h0);
    handle.rect(10, 2, 4, 5, h1); handle.set(11, 3, P.iron4); handle.set(12, 3, P.iron3); // pivot nut
  } else { // lever across the pipe (points up)
    for (let y = 0; y <= 6; y++) { handle.set(10, y, h3); handle.set(11, y, h2); handle.set(12, y, h1); }
    handle.rect(9, 0, 5, 2, h2); handle.set(9, 0, h4);
  }
  outl(handle);
  const L = { body, handle };
  if (state === 'shut') { const m = new Canvas(24, 24); for (let i = 0; i < 6; i++) { m.set(16 + i, 0 + i, P.red2); m.set(17 + i, 0 + i, P.red3); m.set(21 - i, 0 + i, P.red2); m.set(22 - i, 0 + i, P.red1); } outl(m); L.shut_mark = m; }
  return L;
}

// ---------- plain rigging: cleat with rope ----------
export function cleat() { const c = new Canvas(16, 8);
  c.hline(2, 13, 3, P.iron3); c.hline(2, 13, 4, P.iron1); c.set(1, 2, P.iron3); c.set(14, 2, P.iron2); // horns
  c.rect(6, 5, 4, 2, P.iron1); c.hline(5, 10, 7, P.iron0); // foot
  for (const [x, y] of [[5, 2], [6, 3], [7, 4], [8, 2], [9, 3], [10, 4]]) c.set(x, y, P.cvs1); c.set(6, 2, P.cvs2); c.set(9, 2, P.cvs2); // rope turns
  outl(c); return c; }
export function rope(len, dx = 0) { const c = new Canvas(Math.abs(dx) + 3, len); // 2 px rope, twisted
  for (let i = 0; i < len; i++) { const x = Math.round((dx < 0 ? -dx : 0) + dx * i / len); c.set(x, len - 1 - i, i % 3 === 0 ? P.wood2 : P.cvs0); c.set(x + 1, len - 1 - i, i % 3 === 1 ? P.cvs1 : P.wood3); }
  return c; }
