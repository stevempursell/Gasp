// Stage the pieces cut from Steve's concept art, a test scene and the comparison sheet, for push.mjs.
// Needs reference-1 as PNG at <stage>-cut/ref1.png:  Aseprite -b docs/direction/reference-1-vessel.jpg --save-as <stage>-cut/ref1.png
import fs from 'node:fs';
import { Canvas, savePNG } from './lib.mjs';
import { P, R, stackAll } from './style2.mjs';
import * as C from './cut_pieces.mjs';
import { OUT, STG as STG0 } from './paths.mjs';
const STG = STG0 + '-cut';
const A = C.load(`${STG}/ref1.png`);
fs.readdirSync(STG).filter(f => /^c\d+\.png$/.test(f)).forEach(f => fs.rmSync(`${STG}/${f}`));
let n = 0; const cel = cv => { if (!cv || cv.empty()) return null; const p = `${STG}/c${n++}.png`; savePNG(cv, p); return p; };
const pieces = [];
function piece(def) { def.frames = def.frames.map(f => ({ dur: f.dur || 100, cels: Object.fromEntries(Object.entries(f.cels).map(([k, v]) => [k, cel(v)]).filter(([, v]) => v)) })); pieces.push(def); return def; }
const tagsOf = names => names.map((k, i) => ({ name: k, from: i + 1, to: i + 1 }));

const w = C.welder(A), eng = C.enginePanel(A), ham = C.hammockRoom(A), dk = C.deckSection(A), wh = C.wheel(A), g = C.gauge(A), v = C.valve(A, wh);
const shapes = [['straight_across', 'h'], ['straight_up', 'v'], ['corner_left_up', 'lu'], ['corner_left_down', 'ld'], ['corner_right_up', 'ru'], ['corner_right_down', 'rd']];
const pipes = Object.fromEntries(shapes.map(([, k]) => [k, C.pipeCut(A, k)]));

piece({ file: 'cut/player/welder', w: 48, h: 48, layers: [{ name: 'welder' }], frames: [{ cels: { welder: w.stand } }, { cels: { welder: w.weld } }], tags: tagsOf(['stand', 'weld']),
  exports: [{ op: 'spritesheet', path: 'cut/player/welder.png' }] });
piece({ file: 'cut/rooms/engine_room', w: eng.wall.w, h: eng.wall.h, layers: [{ name: 'wall' }], frames: [{ cels: { wall: eng.wall } }], tags: [], exports: [{ op: 'png', path: 'cut/rooms/engine_room.png' }] });
piece({ file: 'cut/rooms/hammock_room', w: ham.wall.w, h: ham.wall.h, layers: [{ name: 'wall' }, { name: 'props' }, { name: 'lamp_glow' }], frames: [{ cels: ham }], tags: [],
  exports: ['wall', 'props', 'lamp_glow'].map(l => ({ op: 'png', path: `cut/rooms/hammock_room_${l}.png`, layers: [l] })).concat([{ op: 'png', path: 'cut/rooms/hammock_room.png' }]) });
piece({ file: 'cut/rooms/deck_railing', w: dk.deck.w, h: dk.deck.h, layers: [{ name: 'deck' }, { name: 'railing' }], frames: [{ cels: dk }], tags: [],
  exports: [{ op: 'png', path: 'cut/rooms/deck_railing.png' }, { op: 'png', path: 'cut/rooms/deck.png', layers: ['deck'] }, { op: 'png', path: 'cut/rooms/railing.png', layers: ['railing'] }] });
piece({ file: 'cut/pipes/pipe', w: 48, h: 48, layers: [{ name: 'pipe' }], frames: shapes.map(([, k]) => ({ cels: { pipe: pipes[k] } })), tags: tagsOf(shapes.map(s => s[0])),
  exports: [{ op: 'spritesheet', path: 'cut/pipes/pipe.png' }] });
piece({ file: 'cut/controls/wheel', w: wh.wheel.w, h: wh.wheel.h, layers: [{ name: 'wheel' }, { name: 'in_use', hidden: true }], frames: [{ cels: wh }], tags: [],
  exports: [{ op: 'png', path: 'cut/controls/wheel.png', layers: ['wheel'] }, { op: 'png', path: 'cut/controls/wheel_in_use.png', layers: ['in_use'] }] });
piece({ file: 'cut/controls/gauge', w: 13, h: 13, layers: [{ name: 'face' }, { name: 'needle' }], frames: [{ cels: g }], tags: [],
  exports: [{ op: 'png', path: 'cut/controls/gauge_face.png', layers: ['face'] }, { op: 'png', path: 'cut/controls/gauge_needle.png', layers: ['needle'] }] });
piece({ file: 'cut/controls/valve', w: 24, h: 24, layers: [{ name: 'body' }, { name: 'handle' }, { name: 'in_use', hidden: true }, { name: 'shut_mark' }],
  frames: [{ cels: { body: v.body, handle: v.handle, in_use: v.in_use } }, { cels: v }], tags: tagsOf(['open', 'shut']),
  exports: ['body', 'handle', 'in_use', 'shut_mark'].map(l => ({ op: 'spritesheet', path: `cut/controls/valve_${l}.png`, layers: [l] })) });

// ---- test scene: hammock room and engine room side by side on one floor, the deck outside with the pipe run ----
const SW = 470, SH = 150, FY = 130;   // FY: top of the deck planks
const L = {};
const sky = new Canvas(SW, SH); for (let y = 0; y < SH; y++) for (let x = 0; x < SW; x++) sky.set(x, y, R.sky[Math.min(4, Math.floor(y / SH * 4 + ((x * 7 + y * 3) % 5) / 10))]); L['sky (test only)'] = sky;
const deckStrip = dk.deck.crop(0, 20, dk.deck.w, dk.deck.h - 20);
const deck = new Canvas(SW, SH); for (let x = 0; x < SW; x += deckStrip.w) deck.draw(deckStrip, x, FY); L.deck = deck;
const rooms = new Canvas(SW, SH); rooms.draw(ham.wall, 4, FY - ham.wall.h + 1); rooms.draw(eng.wall, 4 + ham.wall.w, FY - eng.wall.h + 1); L.room_walls = rooms;
const props = new Canvas(SW, SH); props.draw(ham.props, 4, FY - ham.wall.h + 1); L.room_props = props;
const glow = new Canvas(SW, SH); glow.draw(ham.lamp_glow, 4, FY - ham.wall.h + 1); L.lamp_glow = glow;
const PX = 4 + ham.wall.w + eng.wall.w;   // the deck starts here
const pipe = new Canvas(SW, SH); const PY = FY - 48 + 2;
pipe.draw(pipes.h, PX, PY); pipe.draw(pipes.lu, PX + 48, PY); pipe.draw(pipes.v, PX + 48, PY - 48);
pipe.draw(g.face, PX + 65, PY - 30); pipe.draw(g.needle, PX + 65, PY - 30); L.pipe_run = pipe;
const valve = new Canvas(SW, SH); const VX = PX + 14, VY = PY + 24 - 15; valve.draw(v.body, VX, VY); valve.draw(v.handle, VX, VY); L.valve = valve;
const vin = new Canvas(SW, SH); vin.draw(v.in_use, VX, VY); L['valve in_use'] = vin;
const rail = new Canvas(SW, SH); for (let x = PX; x < SW; x += dk.railing.w - 1) rail.draw(dk.railing, x, FY - 20); L.railing = rail;
// wheel on a stand (the concept hides the wheel's stand, so this stand is made from the railing's wood)
const whl = new Canvas(SW, SH); const WX = SW - 44; for (let y = FY - 18; y < FY; y++) { whl.set(WX + 16, y, R.wood[4]); whl.set(WX + 17, y, R.wood[3]); whl.set(WX + 18, y, R.wood[2]); whl.set(WX + 19, y, R.wood[1]); }
whl.rect(WX + 12, FY - 3, 12, 3, R.wood[2]); whl.hline(WX + 12, WX + 23, FY - 3, R.wood[4]); whl.draw(wh.wheel, WX, FY - 46); L.wheel = whl;
const pl = new Canvas(SW, SH); pl.draw(w.weld, VX - 31, FY - 47); pl.draw(w.stand, 4 + 22, FY - 47); L.players = pl;
const ORDER = ['sky (test only)', 'room_walls', 'room_props', 'lamp_glow', 'pipe_run', 'valve', 'valve in_use', 'wheel', 'deck', 'players', 'railing'];
const scene = stackAll(SW, SH, ORDER.map(k => L[k]));
piece({ file: 'test/scale-test-scene-cut', w: SW, h: SH, layers: ORDER.map(name => ({ name })), frames: [{ cels: L }], tags: [],
  exports: [{ op: 'png', path: 'test/scene-cut.png' }, { op: 'png', path: 'test/scene-cut@2x.png', scale: 2 }, { op: 'png', path: 'test/scene-cut@3x.png', scale: 3 }] });

// ---- comparison sheet: concept crops (shrunk, not snapped) next to the cut test, then every piece ----
const TW = 960; const lab = []; const sheet = {}; const mk = () => new Canvas(TW, 1400);
const bg = mk(); bg.rect(0, 0, TW, 1400, R.sky[0]); const con = mk(), aft = mk(), parts = mk();
const fr = (cv, x, y, w, h) => cv.rect(x - 1, y - 1, w + 2, h + 2, R.iron[1]);
lab.push([8, 4, 'GASP scale test, cut from the concept art: pieces taken from reference-1 at the welder = 48 px scale, snapped to the palette, cleaned']);
const c1 = A.raw.crop(156, 140, 342, 106), c2 = A.raw.crop(156, 240, 86, 86);
lab.push([8, 20, 'concept art at the same scale (shrunk only)']); fr(con, 8, 32, c1.w, c1.h); con.draw(c1, 8, 32); fr(con, 362, 32, c2.w, c2.h); con.draw(c2, 362, 32);
let y = 32 + 106 + 20; lab.push([8, y - 12, 'test scene built from the cut pieces, 1x']); fr(aft, 8, y, SW, SH); aft.draw(scene, 8, y);
y += SH + 20; lab.push([8, y - 12, 'test scene, 2x (3x: scene-cut@3x.png)']); const s2 = scene.scaled(2).crop(0, 0, Math.min(SW * 2, TW - 16), SH * 2); fr(aft, 8, y, s2.w, s2.h); aft.draw(s2, 8, y);
y += SH * 2 + 20; lab.push([8, y - 12, 'concept close-up 2x                       cut close-up 2x']);
const cc = A.raw.crop(196, 186, 60, 56).scaled(2), cut = scene.crop(VX - 34, FY - 54, 60, 56).scaled(2); fr(con, 8, y, cc.w, cc.h); con.draw(cc, 8, y); fr(aft, 140, y, cut.w, cut.h); aft.draw(cut, 140, y);
y += 112 + 20; lab.push([8, y - 12, 'pieces: welder stand, weld | wheel, wheel in use | gauge | valve open, open in use, shut | deck + railing | pipe x6']);
const box = (x, yy, w2, h2) => { parts.rect(x - 1, yy - 1, w2 + 2, h2 + 2, R.iron[1]); parts.rect(x, yy, w2, h2, R.sky[2]); };
let x = 8; for (const f of [w.stand, w.weld]) { box(x, y, 48, 48); parts.draw(f, x, y); x += 52; }
x += 6; box(x, y, 36, 34); parts.draw(wh.wheel, x, y); x += 40; box(x, y, 36, 34); parts.draw(stackAll(36, 34, [wh.wheel, wh.in_use]), x, y); x += 46;
box(x, y, 13, 13); parts.draw(stackAll(13, 13, [g.face, g.needle]), x, y); x += 20;
for (const st of [[v.body, v.handle], [v.body, v.handle, v.in_use], [v.body, v.handle, v.shut_mark]]) { box(x, y, 24, 24); parts.draw(stackAll(24, 24, st), x, y); x += 28; }
x += 6; box(x, y, dk.deck.w, dk.deck.h); parts.draw(stackAll(dk.deck.w, dk.deck.h, [dk.deck, dk.railing]), x, y); x += dk.deck.w + 8;
for (const [, k] of shapes) { box(x, y, 48, 48); parts.draw(pipes[k], x, y); x += 52; }
y += 64; lab.push([8, y - 12, 'engine room wall (sparks and steam taken out)                                             hammock room: wall, props, lamp glow, all together']);
box(8, y, eng.wall.w, eng.wall.h); parts.draw(eng.wall, 8, y); x = 8 + eng.wall.w + 12;
for (const l of [ham.wall, ham.props, ham.lamp_glow, stackAll(ham.wall.w, ham.wall.h, [ham.wall, ham.props, ham.lamp_glow])]) { box(x, y, ham.wall.w, ham.wall.h); parts.draw(l, x, y); x += ham.wall.w + 6; }
const H2 = y + eng.wall.h + 8; const crop = cv => cv.crop(0, 0, TW, H2);
piece({ file: 'test/scale-test-cut', w: TW, h: H2, layers: ['background', 'concept_art (reference only)', 'cut', 'pieces', 'labels'].map(name => ({ name })),
  frames: [{ cels: { background: crop(bg), 'concept_art (reference only)': crop(con), cut: crop(aft), pieces: crop(parts) } }], tags: [], labels: lab,
  exports: [{ op: 'png', path: 'test/scale-test-cut.png' }, { op: 'png', path: 'test/scale-test-cut@2x.png', scale: 2 }] });

fs.writeFileSync(`${STG}/manifest.json`, JSON.stringify({ OUT, pieces, palette: [...new Set(Object.values(P))] }, null, 1));
savePNG(stackAll(TW, H2, [crop(bg), crop(con), crop(aft), crop(parts)]), `${STG}/sheet_preview.png`);
savePNG(scene, `${STG}/scene_preview.png`, 3);
console.log('staged', pieces.length, 'pieces,', n, 'cels ->', STG);
