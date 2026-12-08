// GASP player, style 2: the aviator at 48 px, grown-up proportions (head about 1/6 of the height, long legs),
// muted colours, coloured broken outline. Side view facing right. Named layers per frame.
import { Canvas } from './lib.mjs';
import { R, shade, selout, stackAll, hsh } from './style2.mjs';

const W = 48, H = 48;
function ik(hx, hy, ax, ay, l1, l2, bend) {
  let dx = ax - hx, dy = ay - hy, d = Math.hypot(dx, dy); const max = l1 + l2 - 0.05;
  if (d > max) { ax = hx + dx / d * max; ay = hy + dy / d * max; dx = ax - hx; dy = ay - hy; d = max; }
  const a = Math.atan2(dy, dx), c = Math.min(1, Math.max(-1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))), t = Math.acos(c) * bend;
  return { kx: hx + Math.cos(a + t) * l1, ky: hy + Math.sin(a + t) * l1, ax, ay };
}
const dk = (r, back) => back ? [r[0], ...r.slice(0, -1)] : r;   // back limbs one step darker

function leg(hx, hy, ax, ay, back) {
  const j = ik(hx, hy, ax, ay, 9.5, 9.5, -1);
  const m = new Canvas(W, H); m.thick(hx, hy, j.kx, j.ky, 1.5, 'x'); m.thick(j.kx, j.ky, j.ax, j.ay, 1.15, 'x');
  const out = shade(m, dk(R.olv, back), { base: 2, tex: 0.06, seed: 8 });
  // knee patch (worn)
  out.set(Math.round(j.kx), Math.round(j.ky), back ? R.lth[1] : R.lth[2]);   // knee pad
  // tall boot: shaft up the shin, foot pointing forward
  const bx = Math.round(j.ax), by = Math.round(j.ay); const b = new Canvas(W, H);
  for (let y = by - 5; y <= by; y++) { const t = (y - j.ky) / (j.ay - j.ky); const x = Math.round(j.kx + (j.ax - j.kx) * t); if (t > 0) b.rect(x - 1, y, 3, 1, 'x'); }
  b.rect(bx - 1, by, 4, 1, 'x'); b.rect(bx - 1, by + 1, 5, 1, 'x'); b.rect(bx - 1, by + 2, 5, 1, 'x');
  const bs = shade(b, dk(R.lth, back), { base: 1 });
  bs.hline(bx - 1, bx + 3, by + 2, R.lth[0]); bs.set(bx + 3, by + 1, back ? R.lth[1] : R.lth[2]);
  out.draw(bs); return selout(out, { broken: 0.35, seed: back ? 9 : 4 });
}
function arm(sx, sy, hx, hy, back) {
  const j = ik(sx, sy, hx, hy, 7, 6.5, 1);
  const sl = new Canvas(W, H); sl.thick(sx, sy, j.kx, j.ky, 1.2, 'x'); sl.thick(j.kx, j.ky, j.ax, j.ay, 0.95, 'x');
  const s = shade(sl, dk(R.olv, back), { base: 3 });
  // rolled cuff and hand (gloved fingertips)
  const cx = j.kx + (j.ax - j.kx) * 0.78, cy = j.ky + (j.ay - j.ky) * 0.78; s.set(Math.round(cx), Math.round(cy), back ? R.lth[1] : R.lth[2]);
  const hd = new Canvas(W, H); hd.disc(j.ax + (j.ax - j.kx) * 0.12, j.ay + (j.ay - j.ky) * 0.12, 1.1, 'x');
  s.draw(shade(hd, dk(R.lth, back), { base: 2 }));
  return selout(s, { broken: 0.35, seed: back ? 7 : 3 });
}
function torso(ox, oy) {
  const m = new Canvas(W, H);
  const rows = { 11: [21, 25], 12: [20, 26], 13: [20, 26], 14: [20, 27], 15: [20, 27], 16: [20, 27], 17: [20, 26], 18: [20, 26], 19: [20, 26], 20: [21, 26], 21: [21, 26], 22: [21, 26], 23: [20, 26], 24: [20, 26], 25: [20, 26] };
  for (const [y, [a, b]] of Object.entries(rows)) m.hline(a + ox, b + ox, +y + oy, 'x');
  const v = shade(m, R.olv, { base: 3, sh2: true, tex: 0.08, seed: 12 });
  // open front of the jacket: khaki shirt
  for (let y = 12; y <= 21; y++) v.set(26 + ox, y + oy, R.olv[y < 14 ? 4 : 3]);
  v.vline(25 + ox, 13 + oy, 21 + oy, R.olv[2]);                         // front seam
  for (let y = 12; y <= 21; y++) v.set(Math.round(21 + (y - 12) * 0.45) + ox, y + oy, R.lth[y === 12 ? 3 : 2]);   // leather strap across the chest
  v.set(24 + ox, 15 + oy, R.brs[3]); v.set(24 + ox, 18 + oy, R.brs[2]); // buttons
  // belt with a buckle, and a tool pouch on the hip
  v.hline(20 + ox, 26 + ox, 22 + oy, R.lth[0]); v.set(25 + ox, 22 + oy, R.brs[3]); v.set(26 + ox, 22 + oy, R.brs[1]);
  for (let y = 22; y <= 25; y++) for (let x = 19; x <= 21; x++) v.set(x + ox, y + oy, y === 22 ? R.lth[3] : x === 19 ? R.lth[1] : R.lth[2]);
  v.set(20 + ox, 23 + oy, R.brs[2]);
  // shoulder seam and back crease
  v.set(22 + ox, 12 + oy, R.lth[3]); v.set(21 + ox, 17 + oy, R.lth[1]); v.set(21 + ox, 18 + oy, R.lth[1]);
  return v;
}
function head(ox, oy, blink) {
  const f = new Canvas(W, H); f.ellipse(24.6 + ox, 6 + oy, 3.1, 3.7, 'x'); f.rect(23 + ox, 9 + oy, 2, 2, 'x'); f.set(28 + ox, 6 + oy, 'x');   // face, neck, nose
  const s = shade(f, R.skn, { base: 2 });
  s.set(28 + ox, 6 + oy, R.skn[2]); s.set(28 + ox, 7 + oy, R.skn[1]);
  if (blink) s.set(26 + ox, 5 + oy, R.skn[0]); else { s.set(26 + ox, 5 + oy, R.ink[0]); s.set(27 + ox, 5 + oy, R.skn[3]); }
  s.set(26 + ox, 8 + oy, R.skn[1]); s.set(25 + ox, 6 + oy, R.scf[3]);  // mouth, cheek
  s.set(23 + ox, 10 + oy, R.skn[0]); s.set(24 + ox, 10 + oy, R.skn[1]);
  return s;
}
function hair(ox, oy, phase) {
  // long auburn hair from under the cap down the back
  const m = new Canvas(W, H); const sway = [0, 0, 1, 1][phase % 4];
  m.rect(20 + ox, 4 + oy, 3, 5, 'x'); m.rect(19 + ox, 6 + oy, 3, 5, 'x'); m.rect(19 + ox - sway, 10 + oy, 3, 3, 'x'); m.set(20 + ox - sway, 13 + oy, 'x'); m.rect(22 + ox, 4 + oy, 2, 2, 'x');
  const h = shade(m, R.hair, { base: 2, tex: 0.2, seed: 4 });
  h.set(21 + ox, 7 + oy, R.hair[3]); h.set(20 + ox, 9 + oy, R.hair[1]);
  return selout(h, { broken: 0.5 });
}
function cap(ox, oy) {
  const m = new Canvas(W, H); m.ellipse(23.8 + ox, 4.6 + oy, 3.9, 3.2, 'x');
  for (let y = 4 + oy; y < H; y++) for (let x = 0; x < W; x++) m.set(x, y, null);   // dome stops at the brow
  m.rect(21 + ox, 4 + oy, 2, 3, 'x');                                                        // ear flap
  const c = shade(m, R.lth, { base: 3 });
  c.hline(24 + ox, 28 + ox, 3 + oy, R.lth[3]); c.hline(25 + ox, 28 + ox, 4 + oy, R.lth[1]);           // short brim
  c.set(22 + ox, 2 + oy, R.lth[1]); c.set(21 + ox, 3 + oy, R.lth[1]);                       // seam
  // goggles pushed up on the cap: strap round the back, round brass rim, lens
  c.hline(20 + ox, 24 + ox, 3 + oy, R.lth[0]);
  for (const [x, y, k] of [[25, 1, R.brs[2]], [26, 1, R.brs[3]], [24, 2, R.brs[2]], [27, 2, R.brs[3]], [24, 3, R.brs[1]], [27, 3, R.brs[1]], [25, 4, R.brs[0]], [26, 4, R.brs[1]],
    [25, 2, R.lens[2]], [26, 2, R.lens[1]], [25, 3, R.lens[1]], [26, 3, R.lens[0]]]) c.set(x + ox, y + oy, k);
  c.set(22 + ox, 6 + oy, R.brs[1]);                                                          // flap buckle
  return selout(c, { broken: 0.3, seed: 2 });
}
function scarf(ox, oy, phase) {
  const m = new Canvas(W, H); const wave = [0, 1, 1, 0][phase % 4];
  m.hline(22 + ox, 26 + ox, 10 + oy, 'x'); m.hline(21 + ox, 26 + ox, 11 + oy, 'x');
  m.rect(19 + ox, 11 + oy, 2, 2, 'x'); m.rect(17 + ox, 12 + oy + wave, 2, 2, 'x'); m.set(16 + ox, 13 + oy + wave, 'x'); m.set(15 + ox, 14 + oy + wave, 'x');
  const s = shade(m, R.scf, { base: 2 }); s.set(26 + ox, 12 + oy, R.scf[1]); s.set(26 + ox, 13 + oy, R.scf[0]);
  return selout(s, { broken: 0.4 });
}

// breathing gear (the air isn't breathable): mask over nose and mouth with a bronze filter, a ribbed tube
// over the shoulder to a small bronze air tank on the back. Its own layer, so the game can choose when it's worn.
function breather(ox, oy) {
  const c = new Canvas(W, H);
  const tank = new Canvas(W, H); tank.rect(17 + ox, 13 + oy, 3, 8, 'x'); tank.rect(18 + ox, 12 + oy, 1, 1, 'x');
  const t = shade(tank, R.brz, { base: 2 }); t.hline(17 + ox, 19 + ox, 15 + oy, R.brz[1]); t.hline(17 + ox, 19 + ox, 19 + oy, R.brz[1]); t.set(18 + ox, 12 + oy, R.iron[4]);
  t.set(17 + ox, 17 + oy, R.verd[1]); c.draw(t);
  [[25, 10], [24, 11], [23, 11], [22, 12], [21, 12], [20, 12], [19, 12]].forEach(([x, y], i) => c.set(x + ox, y + oy, i % 2 ? R.lth[0] : R.lth[2]));
  const m = new Canvas(W, H); m.rect(26 + ox, 7 + oy, 3, 3, 'x'); m.set(25 + ox, 8 + oy, 'x'); m.set(25 + ox, 9 + oy, 'x');
  const ms = shade(m, R.iron, { base: 3 }); ms.set(27 + ox, 8 + oy, R.iron[1]); ms.set(26 + ox, 9 + oy, R.iron[2]); c.draw(ms);
  c.set(29 + ox, 7 + oy, R.brz[4]); c.set(29 + ox, 8 + oy, R.brz[3]); c.set(30 + ox, 8 + oy, R.brz[1]); c.set(29 + ox, 9 + oy, R.brz[1]); c.set(28 + ox, 10 + oy, R.brz[2]);   // filter can
  return selout(c, { broken: 0.3, seed: 11 });
}

// hips at y 26 (+bob); ankles land at y 44, boots to y 47
export function pose(p) {
  const bob = p.bob || 0, lean = p.lean || 0, hipY = 25.5 + bob, L = {};
  L.back_arm = arm(22 + lean, 12.5 + bob, p.backHand[0], p.backHand[1] + bob, true);
  const legs = new Canvas(W, H);
  legs.draw(leg(22.5, hipY, p.backFoot[0], p.backFoot[1], true)); legs.draw(leg(23.5, hipY, p.frontFoot[0], p.frontFoot[1], false));
  const hip = new Canvas(W, H); hip.rect(20, Math.round(hipY) - 1, 6, 3, 'x'); legs.draw(selout(shade(hip, R.olv, { base: 2 }), { broken: 0.4 }));
  L.legs = legs;
  const body = new Canvas(W, H); body.draw(torso(lean, bob)); body.draw(head(lean, bob, p.blink)); selout(body, { broken: 0.35, seed: 6 });
  L.hair = hair(lean, bob, p.scarf || 0);
  L.body = body;
  L.scarf = scarf(lean, bob, p.scarf || 0);
  L.breather = breather(lean, bob);
  L.hat = cap(lean, bob);
  L.front_arm = arm(24 + lean, 12.5 + bob, p.frontHand[0], p.frontHand[1] + bob, false);
  return L;
}
export const ORDER = ['back_arm', 'hair', 'legs', 'body', 'scarf', 'breather', 'hat', 'front_arm'];
export const flat = L => stackAll(W, H, ORDER.map(k => L[k]));

const G = 44;
export const IDLE = [0, 1, 2, 3].map(i => pose({ bob: i >= 2 ? 1 : 0, blink: i === 3, scarf: i, backFoot: [21.5, G], frontFoot: [25, G], backHand: [21, 25], frontHand: [25, 25] }));
const A = [[10, 0], [6, 0], [2, 0], [-4, 0], [-9, 0], [-8, -4], [0, -6], [8, -4]];
const BOB = [0, 1, 0, -1, 0, 1, 0, -1].map(b => Math.max(0, b));
export const WALK = [0, 1, 2, 3, 4, 5, 6, 7].map(i => { const a = A[i], b = A[(i + 4) % 8], sw = -a[0] * 0.55;
  return pose({ bob: BOB[i], scarf: i, frontFoot: [23 + a[0], G + a[1]], backFoot: [23 + b[0], G + b[1]],
    frontHand: [24 + sw, 25 - Math.abs(sw) * 0.25], backHand: [22 - sw, 25 - Math.abs(sw) * 0.25] }); });
export const REACH = [pose({ bob: 0, lean: 1, scarf: 1, backFoot: [20, G], frontFoot: [27, G], backHand: [20, 24], frontHand: [36, 14] })];
