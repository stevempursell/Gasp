// Scale-test scene, 432 x 160, built only from the kit pieces. Returns ordered named layers.
import { Canvas, PAL as P } from './lib.mjs';
import * as K from './kit.mjs';
import { IDLE, WALK, REACH, flat } from './player.mjs';

export const SW = 432, SH = 160;
export function scene() {
  const L = {};
  const sky = new Canvas(SW, SH);
  for (let y = 0; y < SH; y++) { const k = y < 30 ? P.sky1 : y < 70 ? P.sky2 : y < 120 ? P.sky3 : P.sky4; sky.hline(0, SW - 1, y, k);
    if (y === 30 || y === 70 || y === 120) for (let x = 0; x < SW; x += 2) sky.set(x + (y % 4 ? 1 : 0), y, y === 30 ? P.sky1 : y === 70 ? P.sky2 : P.sky3); }
  L['sky (test only)'] = sky;

  // back wall: warm planks, iron wainscot along the bottom row
  const wall = new Canvas(SW, SH); const plank = K.wallWarm(K.wallPlank()), seam = K.wallWarm(K.wallPlankSeam()), iron = K.wallWarm(K.wallIron());
  for (let ty = 0; ty < 5; ty++) for (let tx = 1; tx <= 8; tx++) wall.draw(ty === 4 ? iron : ((tx * 3 + ty * 5) % 7 === 0 ? seam : plank), tx * 16, 64 + ty * 16);
  L.back_wall = wall;

  // pipe run on the pipe grid (48 px cells): row r2 = y 96..143
  const pipe = new Canvas(SW, SH); const st = K.pipeStraightH();
  for (const cx of [0, 1, 2, 3]) pipe.draw(st, cx * 48, 96);
  pipe.draw(st, 192, 96); pipe.draw(K.pipeBurst(2), 192, 96);
  pipe.draw(K.pipeCornerLU(), 240, 96); pipe.draw(K.pipeStraightV(), 240, 48); pipe.draw(K.pipeOpenUp(), 240, 0);
  L.pipe = pipe;
  const ring = new Canvas(SW, SH); ring.draw(K.startRing(), 240, 0); L.start_ring = ring;

  // valve (usable) on the second straight, centred on the cell
  const v = K.valve(true, 'open'); const valve = new Canvas(SW, SH); valve.draw(v.body, 60, 104); valve.draw(v.handle, 60, 104); L.valve = valve;

  // posts (drawn in front)
  const posts = new Canvas(SW, SH); const pst = K.post(80); posts.draw(pst, 0, 64); posts.draw(pst, 144, 64); L.room_posts = posts;

  // floor / deck slab y 144..159 and roof slab y 48..63
  const deck = new Canvas(SW, SH); const d = K.deck(), dr = K.deck('ring'), ds = K.deck('scuffed');
  for (let tx = 0; tx < SW / 16; tx++) deck.draw(tx === 19 ? dr : tx % 5 === 3 ? ds : tx % 2 ? K.deck('plain_b') : d, tx * 16, 144);
  for (let tx = 0; tx < 10; tx++) deck.draw(tx === 9 ? K.deckEnd() : d, tx * 16, 48);
  deck.draw(K.tieRing(), 308, 137);
  L.deck_and_roof = deck;

  // railing along the open deck, with a snapped gap
  const rail = new Canvas(SW, SH); const r = K.railing(), sn = K.railSnapped();
  for (const x of [288, 304, 320]) rail.draw(r, x, 112);
  rail.draw(sn, 336, 112); rail.draw(sn, 384, 112, true); rail.draw(r, 400, 112); rail.draw(K.railEnd(), 416, 112);
  L.railing = rail;

  // plain rigging: cleat on the deck with a rope going up
  const rig = new Canvas(SW, SH); rig.draw(K.rope(140, 18), 360, 0); rig.draw(K.cleat(), 356, 136); L.rigging = rig;
  // fix rope: start at cleat, go up-right
  rig.px.fill(null); const rp = K.rope(138, 24); rig.draw(rp, 362, 0); rig.draw(K.cleat(), 352, 137);

  // players: reaching for the valve, idle in the room, walking on the deck
  const pl = new Canvas(SW, SH);
  pl.draw(flat(REACH[0]), 26, 96); pl.draw(flat(IDLE[0]), 98, 96); pl.draw(flat(WALK[2]), 300, 96);
  L.players = pl;
  return L;
}
export const SCENE_ORDER = ['sky (test only)', 'back_wall', 'pipe', 'valve', 'deck_and_roof', 'railing', 'rigging', 'players', 'room_posts', 'start_ring'];
