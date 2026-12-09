// Stage every piece as PNG cels + a manifest the push script feeds to Aseprite.
import fs from 'node:fs';
import { Canvas, PAL as P, savePNG, stack } from './lib.mjs';
import * as K from './kit.mjs';
import { IDLE, WALK, REACH, ORDER, flat } from './player.mjs';
import { scene, SCENE_ORDER, SW, SH } from './scene.mjs';

import { OUT, STG } from './paths.mjs';
fs.rmSync(STG, { recursive: true, force: true }); fs.mkdirSync(STG, { recursive: true });
let n = 0; const cel = cv => { if (!cv || cv.empty()) return null; const p = `${STG}/c${n++}.png`; savePNG(cv, p); return p; };

const pieces = [];
// piece: { file, w, h, layers:[{name, hidden}], frames:[{dur, cels:{layer: Canvas}}], tags:[{name, from, to}], exports:[...] }
function piece(def) { def.frames = def.frames.map(f => ({ dur: f.dur || 100, cels: Object.fromEntries(Object.entries(f.cels).map(([k, v]) => [k, cel(v)]).filter(([, v]) => v)) })); pieces.push(def); return def; }

// ---- player ----
const pf = []; const ptag = [];
const addP = (name, list, durs) => { const from = pf.length + 1; list.forEach((L, i) => pf.push({ dur: durs[i % durs.length], cels: Object.fromEntries(ORDER.map(k => [k, L[k]])) })); ptag.push({ name, from, to: pf.length }); };
addP('idle', IDLE, [400, 300, 400, 160]);
addP('walk', WALK, [110, 90, 100, 90, 110, 90, 100, 90]);
addP('reach_forward', REACH, [200]);
piece({ file: 'player/player', w: 48, h: 48, layers: ORDER.map(name => ({ name })), frames: pf, tags: ptag,
  exports: [{ op: 'spritesheet', path: 'player/player_sheet.png', sheetType: 'horizontal' }, { op: 'gif', path: 'player/player_preview.gif', scale: 4 }] });

// ---- back wall tiles: frames = kinds, layers cold / warm ----
const kinds = [['plank', K.wallPlank()], ['plank_seam', K.wallPlankSeam()], ['iron_plate', K.wallIron()]];
piece({ file: 'rooms/back_wall', w: 16, h: 16, layers: [{ name: 'cold' }, { name: 'warm' }],
  frames: kinds.map(([, c]) => ({ dur: 100, cels: { cold: K.toCold(c), warm: K.wallWarm(c) } })), tags: kinds.map(([k], i) => ({ name: k, from: i + 1, to: i + 1 })),
  exports: [{ op: 'spritesheet', path: 'rooms/back_wall_cold.png', layers: ['cold'] }, { op: 'spritesheet', path: 'rooms/back_wall_warm.png', layers: ['warm'] }] });

// ---- deck / floor tiles ----
const dk = [['plain', K.deck()], ['plain_b', K.deck('plain_b')], ['scuffed', K.deck('scuffed')], ['ring_socket', K.deck('ring')], ['end_cap', K.deckEnd()]];
piece({ file: 'rooms/deck', w: 16, h: 16, layers: [{ name: 'deck' }], frames: dk.map(([, c]) => ({ cels: { deck: c } })), tags: dk.map(([k], i) => ({ name: k, from: i + 1, to: i + 1 })),
  exports: [{ op: 'spritesheet', path: 'rooms/deck.png' }] });
piece({ file: 'rooms/tie_ring', w: 8, h: 8, layers: [{ name: 'ring_free' }], frames: [{ cels: { ring_free: K.tieRing() } }], tags: [],
  exports: [{ op: 'png', path: 'rooms/tie_ring.png' }] });

// ---- room post ----
piece({ file: 'rooms/room_post', w: 16, h: 80, layers: [{ name: 'post' }], frames: [{ cels: { post: K.post(80) } }], tags: [],
  exports: [{ op: 'png', path: 'rooms/room_post.png' }] });

// ---- railing ----
const snapR = new Canvas(16, 32); snapR.draw(K.railSnapped(), 0, 0, true);
const rl = [['whole', K.railing()], ['end_post', K.railEnd()], ['snapped_left_side', K.railSnapped()], ['snapped_right_side', snapR]];
piece({ file: 'rooms/railing', w: 16, h: 32, layers: [{ name: 'railing' }], frames: rl.map(([, c]) => ({ cels: { railing: c } })), tags: rl.map(([k], i) => ({ name: k, from: i + 1, to: i + 1 })),
  exports: [{ op: 'spritesheet', path: 'rooms/railing.png' }] });

// ---- pipe ----
const SH_ = K.pipeStraightH();
const pfr = [
  { name: 'straight_across', cels: { pipe: SH_, laid_stripe: K.laidStripeH(), lay_outline: K.layOutline(SH_) } },
  { name: 'straight_up', cels: { pipe: K.pipeStraightV(), lay_outline: K.layOutline(K.pipeStraightV()) } },
  { name: 'corner_left_up', cels: { pipe: K.pipeCornerLU(), lay_outline: K.layOutline(K.pipeCornerLU()) } },
  { name: 'open_end_up', cels: { pipe: K.pipeOpenUp(), start_ring: K.startRing(), lay_outline: K.layOutline(K.pipeOpenUp()) } },
  { name: 'burst', dur: 90, cels: { pipe: SH_, burst: K.pipeBurst(0) } }, { dur: 90, cels: { pipe: SH_, burst: K.pipeBurst(1) } }, { dur: 400, cels: { pipe: SH_, burst: K.pipeBurst(2) } },
];
piece({ file: 'pipes/pipe', w: 48, h: 48, layers: [{ name: 'pipe' }, { name: 'burst' }, { name: 'laid_stripe' }, { name: 'start_ring' }, { name: 'lay_outline', hidden: true }],
  frames: pfr, tags: [{ name: 'straight_across', from: 1, to: 1 }, { name: 'straight_up', from: 2, to: 2 }, { name: 'corner_left_up', from: 3, to: 3 }, { name: 'open_end_up', from: 4, to: 4 }, { name: 'burst', from: 5, to: 7 }],
  exports: [{ op: 'spritesheet', path: 'pipes/pipe.png', layers: ['pipe', 'burst'] }, { op: 'spritesheet', path: 'pipes/pipe_laid_stripe.png', layers: ['laid_stripe'] },
    { op: 'spritesheet', path: 'pipes/pipe_start_ring.png', layers: ['start_ring'] }, { op: 'spritesheet', path: 'pipes/pipe_lay_outline.png', layers: ['lay_outline'] }] });

// ---- valve (usable look) ----
const vo = K.valve(true, 'open'), vs = K.valve(true, 'shut'), po = K.valve(false, 'open'), ps = K.valve(false, 'shut');
piece({ file: 'controls/valve', w: 24, h: 24, layers: [{ name: 'body' }, { name: 'handle_plain', hidden: true }, { name: 'handle' }, { name: 'shut_mark' }],
  frames: [{ cels: { body: vo.body, handle: vo.handle, handle_plain: po.handle } }, { cels: { body: vs.body, handle: vs.handle, handle_plain: ps.handle, shut_mark: vs.shut_mark } }],
  tags: [{ name: 'open', from: 1, to: 1 }, { name: 'shut', from: 2, to: 2 }],
  exports: [{ op: 'spritesheet', path: 'controls/valve_body.png', layers: ['body'] }, { op: 'spritesheet', path: 'controls/valve_handle.png', layers: ['handle'] },
    { op: 'spritesheet', path: 'controls/valve_shut_mark.png', layers: ['shut_mark'] }, { op: 'spritesheet', path: 'controls/valve_handle_plain.png', layers: ['handle_plain'] }] });

// ---- plain rigging ----
const ropeTile = new Canvas(4, 8); for (let y = 0; y < 8; y++) { ropeTile.set(1, y, y % 3 === 0 ? P.cvs0 : P.cvs1); ropeTile.set(2, y, y % 3 === 1 ? P.cvs2 : P.cvs0); }
piece({ file: 'rigging/cleat', w: 16, h: 8, layers: [{ name: 'cleat' }], frames: [{ cels: { cleat: K.cleat() } }], tags: [], exports: [{ op: 'png', path: 'rigging/cleat.png' }] });
piece({ file: 'rigging/rope', w: 4, h: 8, layers: [{ name: 'rope' }], frames: [{ cels: { rope: ropeTile } }], tags: [], exports: [{ op: 'png', path: 'rigging/rope.png' }] });

// ---- palette swatch ----
const names = Object.keys(P); const sw = new Canvas(8 * 12, 8 * Math.ceil(names.length / 12));
names.forEach((k, i) => sw.rect((i % 12) * 8, Math.floor(i / 12) * 8, 8, 8, P[k]));
piece({ file: 'palette/palette', w: sw.w, h: sw.h, layers: [{ name: 'swatches' }], frames: [{ cels: { swatches: sw } }], tags: [], exports: [{ op: 'png', path: 'palette/gasp-palette.png' }, { op: 'png', path: 'palette/gasp-palette@4x.png', scale: 4 }] });

// ---- the test sheet ----
const TW = 816, TH = 812; const sheet = {};
const bg = new Canvas(TW, TH); bg.rect(0, 0, TW, TH, P.sky0); sheet.background = bg;
const L = scene(); const sc = stack(SW, SH, SCENE_ORDER.map(k => L[k]));
const sceneLayer = new Canvas(TW, TH); sceneLayer.draw(sc, 8, 20); sheet.scene = sceneLayer;
const parts = new Canvas(TW, TH);
const box = (x, y, w, h) => { parts.rect(x - 1, y - 1, w + 2, h + 2, P.iron1); parts.rect(x, y, w, h, P.sky1); };
// palette next to the scene
parts.draw(sw.scaled(2), 456, 20);
// player row
const allP = [...IDLE, ...WALK, ...REACH]; allP.forEach((Lp, i) => { box(8 + i * 52, 204, 48, 48); parts.draw(flat(Lp), 8 + i * 52, 204); });
// tiles row (y 276)
let x = 8; const ty = 280;
for (const t of [K.deck(), K.deck('plain_b'), K.deck('scuffed'), K.deck('ring'), K.deckEnd()]) { box(x, ty, 16, 16); parts.draw(t, x, ty); x += 22; }
x += 8; for (const [, t] of kinds) { box(x, ty, 16, 16); parts.draw(K.toCold(t), x, ty); box(x, ty + 22, 16, 16); parts.draw(K.wallWarm(t), x, ty + 22); x += 22; }
x += 8; box(x, ty, 8, 8); parts.draw(K.tieRing(), x, ty); x += 16;
box(x, ty, 16, 80); parts.draw(K.post(80), x, ty); x += 28;
for (const [, t] of rl) { box(x, ty, 16, 32); parts.draw(t, x, ty); x += 22; }
x += 8; box(x, ty, 16, 8); parts.draw(K.cleat(), x, ty); box(x + 22, ty, 4, 24); for (let i = 0; i < 3; i++) parts.draw(ropeTile, x + 22, ty + i * 8);
// pipe row (y 380)
x = 8; const py = 380;
const pipeCells = [SH_, K.pipeStraightV(), K.pipeCornerLU(), stack(48, 48, [SH_, K.pipeBurst(0)]), stack(48, 48, [SH_, K.pipeBurst(1)]), stack(48, 48, [SH_, K.pipeBurst(2)]),
  stack(48, 48, [K.pipeOpenUp(), K.startRing()]), stack(48, 48, [SH_, K.laidStripeH()]), K.layOutline(SH_)];
for (const c of pipeCells) { box(x, py, 48, 48); parts.draw(c, x, py); x += 54; }
// valves: usable open, usable shut | plain open, plain shut
x += 10; for (const v of [vo, vs]) { box(x, py + 12, 24, 24); parts.draw(stack(24, 24, [v.body, v.handle, v.shut_mark]), x, py + 12); x += 30; }
x += 8; for (const v of [po, ps]) { box(x, py + 12, 24, 24); parts.draw(stack(24, 24, [v.body, v.handle, v.shut_mark]), x, py + 12); x += 30; }
sheet.parts = parts;
// scale compare: player against room and pipe at 1x, 2x, 3x
const crop = sc.crop(16, 56, 120, 104); const cmp = new Canvas(TW, TH); let cx = 8; const cy = 476;
for (const k of [1, 2, 3]) { const s = crop.scaled(k); cmp.draw(s, cx, cy + 12); cx += s.w + 12; }
sheet.scale_compare = cmp;
piece({ file: 'test/scale-test', w: TW, h: TH, layers: [{ name: 'background' }, { name: 'scene' }, { name: 'parts' }, { name: 'scale_compare' }, { name: 'labels' }],
  frames: [{ cels: sheet }], tags: [], labels: [
    [8, 4, 'GASP scale test - player 48 px, 16 px tiles, 48 px pipe cells, 96 px storey'],
    [456, 6, 'shared palette'],
    [8, 190, 'player: idle x4, walk x8, reach forward'],
    [8, 266, 'deck tiles     back wall cold / warm     ring  post     railing: whole, end, snapped L, snapped R      cleat rope'],
    [8, 366, 'pipe: across, up, corner, burst x3, open end + start ring, laid stripe, being-laid outline         valve: usable (teal)        valve: plain'],
    [8, 476, 'the same room and pipe at 1x, 2x and 3x'],
  ],
  exports: [{ op: 'png', path: 'test/scale-test.png' }, { op: 'png', path: 'test/scale-test@2x.png', scale: 2 }] });
// standalone scene at 1x/2x/3x
piece({ file: 'test/scale-test-scene', w: SW, h: SH, layers: SCENE_ORDER.map(name => ({ name })), frames: [{ cels: L }], tags: [],
  exports: [{ op: 'png', path: 'test/scene.png' }, { op: 'png', path: 'test/scene@2x.png', scale: 2 }, { op: 'png', path: 'test/scene@3x.png', scale: 3 }] });

fs.writeFileSync(`${STG}/manifest.json`, JSON.stringify({ OUT, pieces, palette: Object.values(P) }, null, 1));
// local preview of the sheet (no labels)
savePNG(stack(TW, TH, [bg, sceneLayer, parts, cmp]), 'sheet_preview.png');
console.log('staged', pieces.length, 'pieces,', n, 'cels');
