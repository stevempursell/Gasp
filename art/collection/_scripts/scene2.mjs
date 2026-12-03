// Style 2 scale-test scene, 432 x 160, built only from the kit pieces: a living room (boards, lamp), an engine room
// (iron plates) and the open deck. Inside pipe runs high and wrapped; outside pipe is bare copper at waist height.
import { Canvas } from './lib.mjs';
import * as S from './style2.mjs';
import { IDLE, WALK, REACH, flat } from './player2.mjs';
const { R, hsh, bayer, step } = S;

export const SW = 432, SH = 160;
export const LAMPS = [[70, 96], [222, 96]];   // light centres (the lamp glass)
// lamp light: +1 near the lamp, falling off to -2 in the far corners, dithered at the edges
export function lightAt(x, y) { let best = -2;
  for (const [lx, ly] of LAMPS) { const d = Math.hypot(x - lx, (y - ly) * 1.15); const v = 1.4 - d / 24; if (v > best) best = v; }
  const f = Math.floor(best), frac = best - f; return Math.max(-2, Math.min(1, f + (frac > bayer(x, y) ? 1 : 0))); }
export function lightLayer(cv, x0, x1, cap = 1, floor = -2) { cv.map((k, x, y) => (x < x0 || x >= x1) ? k : step(k, Math.max(floor, Math.min(cap, lightAt(x, y))))); return cv; }

export function scene() {
  const L = {};
  const sky = new Canvas(SW, SH);
  for (let y = 0; y < SH; y++) for (let x = 0; x < SW; x++) { const t = y / SH * 4.2 + (bayer(x, y) - 0.5) * 0.9; let k = R.sky[Math.max(0, Math.min(4, Math.floor(t)))];
    const band = 134 + Math.sin(x / 23) * 4 + Math.sin(x / 9) * 2; if (y > band) { const u = (y - band) / 14 + (bayer(x, y) - 0.5) * 0.8; k = R.cloud[Math.max(0, Math.min(3, Math.floor(u)))]; }
    sky.set(x, y, k); }
  L['sky (test only)'] = sky;

  // back walls: living room boards x16..143 (iron skirting row), engine room iron plates x144..287
  const wall = new Canvas(SW, SH), B = S.wallBoards(), I = S.wallIron();
  const bk = ['boards_a', 'boards_b', 'boards_c', 'boards_d', 'boards_a', 'boards_stain', 'boards_c', 'boards_b', 'boards_patch'];
  for (let ty = 0; ty < 4; ty++) for (let tx = 0; tx < 8; tx++) wall.draw(B[bk[(tx * 5 + ty * 3) % bk.length]], 16 + tx * 16, 64 + ty * 16);
  for (let tx = 0; tx < 8; tx++) wall.draw(tx % 3 === 1 ? I.plate_vent : I.plate_rivet_row, 16 + tx * 16, 128);
  const ironMap = [['plate_big_tl', 'plate_big_tr', 'plate_small', 'plate_big_tl', 'plate_big_tr', 'plate_rivet_row', 'plate_sooty', 'plate_vent', 'plate_small'],
    ['plate_big_bl', 'plate_big_br', 'plate_rivet_row', 'plate_big_bl', 'plate_big_br', 'plate_small', 'plate_rivet_row', 'plate_big_tl', 'plate_big_tr'],
    ['plate_small', 'plate_vent', 'plate_big_tl', 'plate_big_tr', 'plate_repaired', 'plate_rivet_row', 'plate_small', 'plate_big_bl', 'plate_big_br'],
    ['plate_rivet_row', 'plate_small', 'plate_big_bl', 'plate_big_br', 'plate_vent', 'plate_small', 'plate_rivet_row', 'plate_small', 'plate_rivet_row'],
    ['plate_small', 'plate_rivet_row', 'plate_small', 'plate_rivet_row', 'plate_small', 'plate_vent', 'plate_small', 'plate_rivet_row', 'plate_small']];
  for (let ty = 0; ty < 5; ty++) for (let tx = 0; tx < 9; tx++) wall.draw(I[ironMap[ty][tx]], 144 + tx * 16, 64 + ty * 16);
  for (const [lx] of LAMPS) S.sootOn(wall, lx, 80, 13);   // lamp smoke has blackened the wall above each lamp
  S.sootOn(wall, 272, 64, 16);
  L.back_wall = lightLayer(wall, 0, 304);
  const D = S.wallDecals(), dec = new Canvas(SW, SH);
  dec.draw(D.paper, 112, 86); dec.draw(D.paper, 250, 92); dec.draw(D.gauge, 168, 88); dec.draw(D.gauge, 262, 70);
  dec.draw(D.grime_corner, 16, 128); const gr = new Canvas(16, 16); gr.draw(D.grime_corner, 0, 0, true); dec.draw(gr, 272, 128);
  L.wall_decals = lightLayer(dec, 0, 304);

  // pipe: inside (lagged) along the top of the living room, down into the engine room, along at waist height
  // to the valve, then outside onto the deck as bare copper: burst, corner and open end
  const pipe = new Canvas(SW, SH);
  for (const cx of [0, 1, 2]) pipe.draw(S.pipeS('h', 'lagged'), cx * 48, 48);
  pipe.draw(S.pipeS('ld', 'lagged'), 144, 48); pipe.draw(S.pipeS('ru', 'lagged'), 144, 96); pipe.draw(S.pipeS('h', 'lagged'), 192, 96); pipe.draw(S.pipeS('h', 'lagged'), 240, 96);
  pipe.draw(S.pipeS('h'), 288, 96); pipe.draw(S.pipeS('h'), 336, 96); pipe.draw(S.pipeBurstS(2), 336, 96);
  pipe.draw(S.pipeS('lu'), 384, 96); pipe.draw(S.pipeS('v'), 384, 48); pipe.draw(S.pipeOpenUpS(), 384, 0);
  L.pipe = lightLayer(pipe, 0, 288, 1, -1);
  // valve on the engine-room pipe, being turned by the player, so its in_use layer shows
  const v = S.valveS('open'), valve = new Canvas(SW, SH); valve.draw(v.body, 204, 104); valve.draw(v.handle, 204, 104); L.valve = lightLayer(valve, 0, 288, 1, -1);
  const iu = new Canvas(SW, SH); iu.draw(v.in_use, 204, 104); L['valve in_use'] = iu;

  // floor / deck y144..159 and the roof y48..63
  const deck = new Canvas(SW, SH), dk = ['a', 'b', 'a', 'c', 'scuffed', 'a', 'b', 'patched', 'c', 'a', 'b', 'scuffed', 'a', 'c', 'b', 'a', 'patched', 'a', 'c', 'ring', 'b', 'a', 'c', 'scuffed', 'a', 'b', 'a'];
  for (let tx = 0; tx < SW / 16; tx++) deck.draw(S.deckS(dk[tx]), tx * 16, 144);
  for (let tx = 0; tx < 19; tx++) deck.draw(tx === 18 ? S.deckS('end') : S.deckS(dk[(tx + 4) % dk.length]), tx * 16, 48);
  deck.draw(S.tieRingS(), 308, 137);
  L.deck_and_roof = lightLayer(deck, 0, 296, 1, -1);

  // railing along the open deck with a snapped gap
  const rail = new Canvas(SW, SH), r = S.railingS('whole'), sn = S.railingS('snapped');
  for (const x of [304, 320, 336]) rail.draw(r, x, 112);
  rail.draw(sn, 352, 112); rail.draw(sn, 384, 112, true); rail.draw(r, 400, 112); rail.draw(S.railingS('end'), 416, 112);
  L.railing = rail;

  // lamps (scene prop: the hanging lamp is a later piece)
  const lamp = new Canvas(SW, SH); for (const [lx] of LAMPS) { lamp.draw(S.lampS(), lx - 6, 79); for (let y = 64; y < 80; y++) lamp.set(lx - 1, y, y % 2 ? R.iron[1] : R.iron[3]); } L['lamps (test only)'] = lamp;

  // players: idle in the living room, turning the valve, walking on the deck
  const pl = new Canvas(SW, SH);
  pl.draw(flat(IDLE[0]), 54, 96); pl.draw(flat(REACH[0]), 175, 96); pl.draw(flat(WALK[2]), 318, 96);
  L.players = pl;

  // room posts in front: wood for the living room, iron for the engine room
  const posts = new Canvas(SW, SH); posts.draw(S.postS(80), 0, 64); posts.draw(S.postS(80, 'iron'), 144, 64); posts.draw(S.postS(80, 'iron'), 288, 64);
  L.room_posts = lightLayer(posts, 0, 288, 1, -1);
  return L;
}
export const SCENE_ORDER = ['sky (test only)', 'back_wall', 'wall_decals', 'pipe', 'valve', 'valve in_use', 'lamps (test only)', 'deck_and_roof', 'railing', 'players', 'room_posts'];
