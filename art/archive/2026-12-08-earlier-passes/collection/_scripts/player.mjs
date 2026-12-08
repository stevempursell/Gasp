// GASP player: 48 px aviator, side view facing right. Builds named layers per frame.
import { Canvas, PAL as P, stack } from './lib.mjs';
import { shadeMask } from './shade.mjs';

const W = 48, H = 48;
const LEATHER_CAP = [P.cop1, P.wood3, P.wood4, P.wood5];
const VEST = [P.wood0, P.wood1, P.wood2, P.wood3];
const SHIRT = [P.cvs0, P.cvs1, P.cvs2, P.cvs3];
const SKIN = [P.skn0, P.skn1, P.skn2, P.skn3];
const TROUS = [P.trs0, P.trs1, P.trs2];
const BOOT = [P.wood0, P.wood1, P.wood2, P.wood3];
const SCARF = [P.red0, P.red1, P.red2, P.red3];

function ik(hx, hy, ax, ay, l1, l2, bendSign) {
  let dx = ax - hx, dy = ay - hy; let d = Math.hypot(dx, dy); const max = l1 + l2 - 0.05;
  if (d > max) { ax = hx + dx / d * max; ay = hy + dy / d * max; dx = ax - hx; dy = ay - hy; d = max; }
  const a = Math.atan2(dy, dx); const c = Math.min(1, Math.max(-1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)));
  const t = Math.acos(c) * bendSign; return { kx: hx + Math.cos(a + t) * l1, ky: hy + Math.sin(a + t) * l1, ax, ay };
}
function finish(cv, ramp, opts) { return shadeMask(cv, ramp, opts); }
function withOutline(cv) { cv.outline(P.ink); return cv; }

function leg(hx, hy, ax, ay, dark) {
  const m = new Canvas(W, H); const j = ik(hx, hy, ax, ay, 6, 6.5, -1); // knee forward (+x)
  m.thick(hx, hy, j.kx, j.ky, 2.2, 'x'); m.thick(j.kx, j.ky, j.ax, j.ay, 1.8, 'x');
  const leg = finish(m, dark ? [P.trs0, P.trs0, P.trs1] : TROUS, { hi: 1 });
  // boot
  const bx = Math.round(j.ax), by = Math.round(j.ay); const b = new Canvas(W, H);
  b.rect(bx - 2, by - 1, 5, 1, 'x'); b.rect(bx - 2, by, 6, 1, 'x'); b.rect(bx - 2, by + 1, 7, 1, 'x'); b.rect(bx - 2, by + 2, 7, 1, 'x');
  const bs = finish(b, dark ? [P.wood0, P.wood0, P.wood1, P.wood2] : BOOT, { hi: 1 });
  bs.hline(bx - 2, bx + 4, by + 2, P.wood0); // sole
  bs.set(bx - 2, by - 1, dark ? P.wood1 : P.wood2); // cuff
  leg.draw(bs); return leg;
}

function arm(sx, sy, hx, hy, dark, glove = false) {
  const m = new Canvas(W, H); const j = ik(sx, sy, hx, hy, 5, 5.5, 1); // elbow back
  const sl = new Canvas(W, H); sl.thick(sx, sy, j.kx, j.ky, 1.5, 'x');
  const fa = new Canvas(W, H); fa.thick(j.kx, j.ky, j.ax, j.ay, 1.2, 'x'); fa.disc(j.ax, j.ay, 1.6, 'x');
  const sk = finish(fa, dark ? [P.skn0, P.skn0, P.skn1, P.skn1] : SKIN, {});
  const sv = finish(sl, dark ? [P.cvs0, P.cvs0, P.cvs1, P.cvs1] : SHIRT, {});
  // rolled cuff at elbow
  const cuff = new Canvas(W, H); cuff.disc(j.kx, j.ky, 1.6, dark ? P.cvs0 : P.cvs1);
  m.draw(sk); m.draw(sv); m.draw(cuff); return m;
}

function torso(ox, oy) {
  const m = new Canvas(W, H);
  m.hline(21 + ox, 26 + ox, 19 + oy, 'x'); m.hline(20 + ox, 27 + ox, 20 + oy, 'x');
  for (let y = 21; y <= 31; y++) m.hline(19 + ox, 28 + ox, y + oy, 'x');
  const v = finish(m, VEST, { hi: 1, sh: 1, sh2: 2 });
  // shirt showing at the open front of the vest
  for (let y = 20; y <= 28; y++) { v.set(27 + ox, y + oy, y < 22 ? P.cvs3 : P.cvs2); v.set(28 + ox, y + oy, P.cvs1); }
  v.set(26 + ox, 21 + oy, P.wood0); for (let y = 22; y <= 29; y++) v.set(26 + ox, y + oy, P.wood1); // vest edge
  v.set(25 + ox, 24 + oy, P.brs2); v.set(25 + ox, 27 + oy, P.brs2); // vest buttons
  // belt
  v.hline(19 + ox, 28 + ox, 30 + oy, P.wood0); v.hline(19 + ox, 28 + ox, 31 + oy, P.wood1);
  v.set(27 + ox, 30 + oy, P.brs3); v.set(28 + ox, 30 + oy, P.brs2); v.set(27 + ox, 31 + oy, P.brs2); v.set(28 + ox, 31 + oy, P.brs1);
  // seam on back
  v.set(20 + ox, 24 + oy, P.wood1); v.set(20 + ox, 25 + oy, P.wood1);
  return v;
}

function head(ox, oy, blink) {
  const f = new Canvas(W, H); f.ellipse(26 + ox, 12.5 + oy, 5, 5.6, 'x'); f.rect(23 + ox, 17 + oy, 3, 2, 'x'); // neck
  const s = finish(f, SKIN, { hi: 1, sh: 1, sh2: 2 });
  // features (facing right)
  s.set(31 + ox, 13 + oy, P.skn2); s.set(32 + ox, 13 + oy, P.skn1); s.set(31 + ox, 14 + oy, P.skn1); // nose
  if (blink) { s.set(28 + ox, 13 + oy, P.ink); s.set(29 + ox, 13 + oy, P.skn0); }
  else { s.set(28 + ox, 12 + oy, P.ink); s.set(28 + ox, 13 + oy, P.ink); s.set(29 + ox, 12 + oy, P.white); s.set(29 + ox, 13 + oy, P.skn1); }
  s.set(28 + ox, 10 + oy, P.hair0); s.set(29 + ox, 10 + oy, P.hair0); // brow
  s.set(30 + ox, 16 + oy, P.skn0); s.set(29 + ox, 16 + oy, P.skn1); // mouth
  s.set(27 + ox, 15 + oy, P.red3); // cheek
  // hair: fringe under brim and tuft behind the ear flap
  for (const [x, y, c] of [[27, 9, P.hair1], [28, 9, P.hair2], [29, 9, P.hair1], [26, 9, P.hair0], [26, 10, P.hair1],
    [18, 12, P.hair1], [18, 13, P.hair2], [17, 13, P.hair1], [18, 14, P.hair1], [17, 14, P.hair0], [18, 15, P.hair0]]) s.set(x + ox, y + oy, c);
  return s;
}

function hat(ox, oy) {
  const m = new Canvas(W, H); m.ellipse(22 + ox, 9 + oy, 7.4, 6.8, 'x');
  for (let y = 10 + oy; y < H; y++) m.hline(0, W - 1, y, null); // cut dome at brow line
  m.rect(20 + ox, 10 + oy, 4, 5, 'x'); m.rect(21 + ox, 15 + oy, 2, 1, 'x'); // ear flap
  m.rect(17 + ox, 10 + oy, 2, 2, 'x');
  const c = finish(m, LEATHER_CAP, { hi: 1, sh: 1, sh2: 2 });
  // brim
  c.hline(25 + ox, 31 + ox, 9 + oy, P.wood4); c.hline(26 + ox, 32 + ox, 10 + oy, P.cop1); c.set(32 + ox, 9 + oy, P.cop1);
  // ear flap stitching and buckle
  c.vline(22 + ox, 11 + oy, 14 + oy, P.wood3); c.set(21 + ox, 15 + oy, P.cop1); c.set(22 + ox, 15 + oy, P.cop1);
  // seam over the dome
  c.set(21 + ox, 3 + oy, P.cop1); c.set(20 + ox, 4 + oy, P.cop1); c.set(19 + ox, 6 + oy, P.cop1); c.set(19 + ox, 5 + oy, P.cop1);
  // goggles pushed up on the cap: strap + lens
  c.hline(16 + ox, 25 + ox, 6 + oy, P.wood0); c.hline(16 + ox, 25 + ox, 7 + oy, P.wood1);
  for (const [x, y, k] of [[26, 4, P.brs1], [27, 4, P.brs2], [28, 4, P.brs2], [25, 5, P.brs1], [29, 5, P.brs3], [25, 6, P.brs1], [29, 6, P.brs2],
    [25, 7, P.brs0], [29, 7, P.brs1], [26, 8, P.brs0], [27, 8, P.brs1], [28, 8, P.brs1],
    [26, 5, P.gls], [27, 5, P.white], [28, 5, P.sky3], [26, 6, P.sky2], [27, 6, P.sky3], [28, 6, P.sky3], [26, 7, P.sky1], [27, 7, P.sky2], [28, 7, P.sky2]]) c.set(x + ox, y + oy, k);
  return c;
}

function scarf(ox, oy, phase) {
  const m = new Canvas(W, H);
  m.hline(21 + ox, 27 + ox, 18 + oy, 'x'); m.hline(20 + ox, 28 + ox, 19 + oy, 'x'); m.hline(22 + ox, 27 + ox, 20 + oy, 'x');
  // tail trailing behind, wavy by phase
  const wave = [0, 1, 1, 0][phase % 4];
  m.rect(17 + ox, 19 + oy, 4, 2, 'x'); m.rect(15 + ox, 20 + oy + wave, 3, 2, 'x'); m.rect(14 + ox, 21 + oy + wave, 2, 2, 'x');
  m.set(13 + ox, 22 + oy + wave * 2, 'x');
  const s = finish(m, SCARF, { hi: 1, sh: 1, sh2: 2 });
  s.set(26 + ox, 20 + oy, P.red1); s.set(27 + ox, 20 + oy, P.red0); // knot
  s.set(14 + ox, 22 + oy + wave, P.red3);
  return s;
}

// pose -> layers. hip at (23, 32+bob).
export function pose(p) {
  const bob = p.bob || 0, lean = p.lean || 0; const hipY = 32 + bob;
  const L = {};
  L.back_arm = withOutline(arm(22 + lean, 21 + bob, p.backHand[0], p.backHand[1] + bob, true));
  const legs = new Canvas(W, H);
  const back = withOutline(leg(23, hipY, p.backFoot[0], p.backFoot[1], true));
  const front = withOutline(leg(24, hipY, p.frontFoot[0], p.frontFoot[1], false));
  legs.draw(back); legs.draw(front);
  // hips / seat of the trousers
  const hip = new Canvas(W, H); hip.rect(20, hipY - 1, 8, 3, 'x'); const hs = shadeMask(hip, TROUS, {}); hs.outline(P.ink);
  legs.draw(hs);
  L.legs = legs;
  const body = new Canvas(W, H); body.draw(torso(lean, bob)); body.draw(head(lean, bob, p.blink)); body.outline(P.ink);
  L.body = body;
  L.scarf = withOutline(scarf(lean, bob, p.scarf || 0));
  L.hat = withOutline(hat(lean, bob));
  L.front_arm = withOutline(arm(24 + lean, 21 + bob, p.frontHand[0], p.frontHand[1] + bob, false));
  return L;
}
export const ORDER = ['back_arm', 'legs', 'body', 'scarf', 'hat', 'front_arm'];
export const flat = L => stack(W, H, ORDER.map(k => L[k]));

const G = 44; // ankle y on ground
export const IDLE = [0, 1, 2, 3].map(i => pose({ bob: i >= 2 ? 1 : 0, blink: i === 3, scarf: i,
  backFoot: [21, G], frontFoot: [25, G], backHand: [21, 30], frontHand: [25, 30] }));
const A = [[7, 0], [4, 0], [1, 0], [-3, 0], [-7, 0], [-6, -3], [0, -5], [6, -3]];
const BOB = [0, 1, 0, -1, 0, 1, 0, -1];
export const WALK = [0, 1, 2, 3, 4, 5, 6, 7].map(i => { const a = A[i], b = A[(i + 4) % 8];
  const sw = -a[0] * 0.6; return pose({ bob: BOB[i], scarf: i,
    frontFoot: [23.5 + a[0], G + a[1]], backFoot: [23.5 + b[0], G + b[1]],
    frontHand: [25 + sw, 30 - Math.abs(sw) * 0.3], backHand: [21 - sw, 30 - Math.abs(sw) * 0.3] }); });
export const REACH = [pose({ bob: 0, lean: 1, scarf: 1, backFoot: [20, G], frontFoot: [27, G], backHand: [19, 29], frontHand: [35, 12] })];
