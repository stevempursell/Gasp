// Hand fixes on the second cut (cut_pieces2.mjs): the places the automatic steps can't get right.
// Written out pixel by pixel, so they are repeatable when the pieces are rebuilt.
import { Canvas } from './lib.mjs';
import { R } from './style2.mjs';
import { rgb, hex, dist } from './cut.mjs';
import { tone } from './cut2.mjs';

// nearest colour already used in a canvas (so a fix adds no new colours)
export function near(cv, k) { const set = [...new Set(cv.px.filter(Boolean))]; let best = k, bd = 1e9; for (const m of set) { const d = dist(rgb(k), rgb(m)); if (d < bd) { bd = d; best = m; } } return best; }

// ---------------- welder: the head (cap with goggles, red hair, a face that reads at 1x) ----------------
const HEAD = { x: 12, y: 5, rows: [
  'c2 c2 c1 c1 c1 c1 c1 c1 c1 c2 c2 c2',
  'c2 c3 c3 c3 c2 gb gb g2 g1 g1 gb c2',
  'c3 c3 c3 c3 c3 gb g2 g1 g1 g2 gb c3',
  'H  H  c1 c1 c1 c1 c1 c1 c1 c1 c1 c1',
  'H  Hl H  sd s  s  s  s  s  sl s  s ',
  'H  H  Hl sd s  e  s  s  sl e  s  s ',
  'H  h  H  sd s  s  s  sl sl s  s  s ',
  'h  H  h  sd sd s  s  m  m  s  sd o ',
  'h  h  H  c1 sd sd sd sd sd sd o  . ',
] };
const HC = { c1: '#563924', c2: '#704c33', c3: '#88573a', g1: '#a9c0bc', g2: '#5f7a82', gb: '#412e22', H: '#7e3b27', Hl: '#a0502e', h: '#5a2a1e',
  s: '#ce9971', sl: '#e3b88c', sd: '#a8704f', e: '#2f1c15', m: '#8a4a3a', o: '#1f120e' };
export function welderFix(q) {
  // reuse a colour the welder already has when one is close (so the face adds as few colours as possible)
  const set = [...new Set(q.px.filter(Boolean))]; const pick = k => { let best = k, bd = 30; for (const m of set) { const d = dist(rgb(k), rgb(m)); if (d < bd) { bd = d; best = m; } } return best; };
  HEAD.rows.forEach((r, j) => r.trim().split(/\s+/).forEach((t, i) => { const X = HEAD.x + i, Y = HEAD.y + j; if (t === '.') q.set(X, Y, null); else q.set(X, Y, pick(HC[t])); }));
}

// ---------------- wheel: redrawn as a whole round ship's wheel in the concept's wood colours ----------------
// (the concept shows only its top; the cut half mirrored into a lemon shape)
export function drawWheel(W, H, cols) {
  const [dk, md, lt, hi] = cols, c = new Canvas(W, H), cx = (W - 1) / 2, cy = (H - 1) / 2;
  const lit = (x, y) => { const a = Math.atan2(y - cy, x - cx); return Math.cos(a + 2.36); }; // light from the top left
  // spokes and handles (8, one straight up)
  for (let k = 0; k < 8; k++) { const a = -Math.PI / 2 + k * Math.PI / 4, dx = Math.cos(a), dy = Math.sin(a);
    for (let r = 2.5; r <= 15.2; r += 0.25) { const x = cx + dx * r, y = cy + dy * r, wdt = r > 12.5 ? (r > 13.6 ? 1.15 : 0.8) : 0.6;
      for (let oy = -wdt; oy <= wdt; oy += 0.5) for (let ox = -wdt; ox <= wdt; ox += 0.5) { if (ox * ox + oy * oy > wdt * wdt + 0.1) continue; const X = Math.round(x + ox), Y = Math.round(y + oy); c.set(X, Y, (ox + oy < -0.3) ? lt : md); } } }
  // rim
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const d = Math.hypot(x - cx, y - cy); if (d >= 9.1 && d <= 11.4) { const l = lit(x, y); c.set(x, y, d > 10.7 ? (l > 0.3 ? md : dk) : d < 9.7 ? (l > 0 ? dk : md) : (l > 0.5 ? hi : l > -0.3 ? lt : md)); } }
  // hub: bronze cap
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const d = Math.hypot(x - cx, y - cy); if (d <= 3.2) c.set(x, y, d <= 1.3 ? R.brz[4] : (x + y < cx + cy ? R.brz[3] : R.brz[1])); }
  return c;
}

// ---------------- engine room: real gauges on the blank faces, and the patch behind the sparks repainted ----------------
// coordinates are the panel's own (228 x 82); colours are mapped onto the 20 the panel already uses
export function engineFix(q, g, small) {
  const P = k => near(q, k);
  const stamp = (pc, X, Y) => { for (let y = 0; y < pc.h; y++) for (let x = 0; x < pc.w; x++) { const k = pc.get(x, y); if (k) q.set(X + x, Y + y, P(k)); } };
  const panel = P('#3e3934'), panelL = P('#4b423a'), seam = P('#33271f'), rivet = P('#6b6358');
  const cu = [P('#653f30'), P('#794a37'), P('#91573c')];               // copper: shadow, body, light
  const fill = (x0, y0, x1, y1, k) => { for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) q.set(x, y, k); };
  const iron = [P('#40352d'), P('#544f47'), P('#6b6358')];
  // pipes 5 px thick like the concept's: light edge, body, body, shadow, then a dark line where it meets the wall
  const hpipe = (x0, x1, y, m = cu) => { for (let x = x0; x <= x1; x++) { q.set(x, y, m[2]); q.set(x, y + 1, m[2]); q.set(x, y + 2, m[1]); q.set(x, y + 3, m[1]); q.set(x, y + 4, m[0]); q.set(x, y + 5, seam); } };
  const vpipe = (x, y0, y1, m = cu) => { for (let y = y0; y <= y1; y++) { q.set(x - 1, y, seam); q.set(x, y, m[2]); q.set(x + 1, y, m[2]); q.set(x + 2, y, m[1]); q.set(x + 3, y, m[1]); q.set(x + 4, y, m[0]); q.set(x + 5, y, seam); } };
  const flange = (x, y, horiz, m = cu) => { if (horiz) { for (let j = -1; j <= 4; j++) { q.set(x, y + j, m[2]); q.set(x + 1, y + j, m[0]); } } else { for (let i = -1; i <= 4; i++) { q.set(x + i, y, m[2]); q.set(x + i, y + 1, m[0]); } } };
  // a wall plate: lit top edge, shadowed bottom edge, rivets in the corners
  const plate = (x0, y0, x1, y1) => { fill(x0, y0, x1, y1, panel); for (let x = x0; x <= x1; x++) { q.set(x, y0, panelL); q.set(x, y1, seam); } for (let y = y0; y <= y1; y++) { q.set(x0, y, panelL); q.set(x1, y, seam); }
    for (const [x, y] of [[x0 + 2, y0 + 2], [x1 - 2, y0 + 2], [x0 + 2, y1 - 2], [x1 - 2, y1 - 2]]) q.set(x, y, rivet); };
  // 1. behind the sparks: two riveted plates, the copper line from the gauges, and the drain pipe to the floor
  plate(64, 35, 81, 55); plate(82, 35, 98, 55); plate(64, 56, 81, 73); plate(82, 56, 98, 73);
  hpipe(64, 97, 40); vpipe(74, 45, 73); flange(73, 52, false); flange(73, 66, false); vpipe(92, 28, 39); flange(84, 40, true);
  // 2. the welding glow at the far left: plates and an iron pipe (the welding machine below stays)
  plate(0, 26, 13, 40); plate(0, 41, 13, 54); vpipe(5, 26, 54, iron);
  // 3. behind the steam: a plate and the two copper pipes coming down to the cylinder
  plate(99, 20, 120, 41); vpipe(104, 20, 41); vpipe(113, 20, 41); flange(103, 33, false); flange(112, 26, false);
  // 4. the gauges: the cut gauge, with its needle, on each blank face
  stamp(g, 67, 17); stamp(g, 88, 18); stamp(small, 47, 33);
  return q;
}
