// Stage the second cut (cut_pieces2.mjs + handfix.mjs), its test scene and the old / new / concept comparison, for push.mjs:
//   node stage_cut2.mjs && MANIFEST=<stage>-cut2/manifest.json node push.mjs
// Needs reference-1 as PNG at <stage>-cut/ref1.png (see stage_cut.mjs).
import fs from 'node:fs';
import { Canvas, savePNG } from './lib.mjs';
import { loadPNG } from './up.mjs';
import { P, R, stackAll } from './style2.mjs';
import * as C from './cut_pieces2.mjs';
import * as H from './handfix.mjs';
import { s, sr, colourCount } from './cut2.mjs';
import { OUT, STG as STG0 } from './paths.mjs';
const STG = STG0 + '-cut2'; fs.mkdirSync(STG, { recursive: true });
const A = C.load(`${STG0}-cut/ref1.png`);
fs.readdirSync(STG).filter(f => /^c\d+\.png$/.test(f)).forEach(f => fs.rmSync(`${STG}/${f}`));
let n = 0; const cel = cv => { if (!cv || cv.empty()) return null; const p = `${STG}/c${n++}.png`; savePNG(cv, p); return p; };
const pieces = [];
function piece(def) { def.frames = def.frames.map(f => ({ dur: f.dur || 100, cels: Object.fromEntries(Object.entries(f.cels).map(([k, v]) => [k, cel(v)]).filter(([, v]) => v)) })); pieces.push(def); return def; }
const tagsOf = names => names.map((k, i) => ({ name: k, from: i + 1, to: i + 1 }));

const g = C.gauge(A), gs = stackAll(12, 12, [g.face, g.needle]), gSmall = C.shrinkMajority(gs, 0.75);
const w = C.welder(A, H.welderFix), eng = C.enginePanel(A, q => H.engineFix(q, gs, gSmall)), ham = C.hammockRoom(A), dk = C.deckSection(A), wh = C.wheel(A, H.drawWheel), v = C.valve(A, wh);
const shapes = [['straight_across', 'h'], ['straight_up', 'v'], ['corner_left_up', 'lu'], ['corner_left_down', 'ld'], ['corner_right_up', 'ru'], ['corner_right_down', 'rd']];
const pipes = Object.fromEntries(shapes.map(([, k]) => [k, C.pipeCut(A, k)]));
const counts = { welder: colourCount(stackAll(48, 48, [w.weld])), engine_room: colourCount(eng.wall), hammock_wall: colourCount(ham.wall), hammock_props: colourCount(ham.props), deck: colourCount(dk.deck), railing: colourCount(dk.railing), wheel: colourCount(wh.wheel), pipe: colourCount(pipes.h), welder_height: w.height };
console.log(counts);

piece({ file: 'cut2/player/welder', w: 48, h: 48, layers: [{ name: 'welder' }], frames: [{ cels: { welder: w.stand } }, { cels: { welder: w.weld } }], tags: tagsOf(['stand', 'weld']),
  exports: [{ op: 'spritesheet', path: 'cut2/player/welder.png' }] });
piece({ file: 'cut2/rooms/engine_room', w: eng.wall.w, h: eng.wall.h, layers: [{ name: 'wall' }], frames: [{ cels: { wall: eng.wall } }], tags: [], exports: [{ op: 'png', path: 'cut2/rooms/engine_room.png' }] });
piece({ file: 'cut2/rooms/hammock_room', w: ham.wall.w, h: ham.wall.h, layers: [{ name: 'wall' }, { name: 'props' }, { name: 'lamp_glow' }], frames: [{ cels: ham }], tags: [],
  exports: ['wall', 'props', 'lamp_glow'].map(l => ({ op: 'png', path: `cut2/rooms/hammock_room_${l}.png`, layers: [l] })).concat([{ op: 'png', path: 'cut2/rooms/hammock_room.png' }]) });
piece({ file: 'cut2/rooms/deck_railing', w: dk.deck.w, h: dk.deck.h, layers: [{ name: 'deck' }, { name: 'railing' }], frames: [{ cels: dk }], tags: [],
  exports: [{ op: 'png', path: 'cut2/rooms/deck_railing.png' }, { op: 'png', path: 'cut2/rooms/deck.png', layers: ['deck'] }, { op: 'png', path: 'cut2/rooms/railing.png', layers: ['railing'] }] });
piece({ file: 'cut2/pipes/pipe', w: 48, h: 48, layers: [{ name: 'pipe' }], frames: shapes.map(([, k]) => ({ cels: { pipe: pipes[k] } })), tags: tagsOf(shapes.map(x => x[0])),
  exports: [{ op: 'spritesheet', path: 'cut2/pipes/pipe.png' }] });
piece({ file: 'cut2/controls/wheel', w: wh.wheel.w, h: wh.wheel.h, layers: [{ name: 'wheel' }, { name: 'in_use', hidden: true }], frames: [{ cels: wh }], tags: [],
  exports: [{ op: 'png', path: 'cut2/controls/wheel.png', layers: ['wheel'] }, { op: 'png', path: 'cut2/controls/wheel_in_use.png', layers: ['in_use'] }] });
piece({ file: 'cut2/controls/gauge', w: 12, h: 12, layers: [{ name: 'face' }, { name: 'needle' }], frames: [{ cels: g }], tags: [],
  exports: [{ op: 'png', path: 'cut2/controls/gauge_face.png', layers: ['face'] }, { op: 'png', path: 'cut2/controls/gauge_needle.png', layers: ['needle'] }] });
piece({ file: 'cut2/controls/valve', w: 24, h: 24, layers: [{ name: 'body' }, { name: 'handle' }, { name: 'in_use', hidden: true }, { name: 'shut_mark' }],
  frames: [{ cels: { body: v.body, handle: v.handle, in_use: v.in_use } }, { cels: v }], tags: tagsOf(['open', 'shut']),
  exports: ['body', 'handle', 'in_use', 'shut_mark'].map(l => ({ op: 'spritesheet', path: `cut2/controls/valve_${l}.png`, layers: [l] })) });

// ---- test scene: the same layout as test/scene-cut.png ----
const SW = 470, SH = 150, FY = 130;
const L = {};
const sky = new Canvas(SW, SH); for (let y = 0; y < SH; y++) for (let x = 0; x < SW; x++) sky.set(x, y, R.sky[Math.min(4, Math.floor(y / SH * 4 + ((x * 7 + y * 3) % 5) / 10))]); L['sky (test only)'] = sky;
const deckStrip = dk.deck.crop(0, s(20), dk.deck.w, dk.deck.h - s(20));
const deck = new Canvas(SW, SH); for (let x = 0; x < SW; x += deckStrip.w) deck.draw(deckStrip, x, FY); L.deck = deck;
const rooms = new Canvas(SW, SH); rooms.draw(ham.wall, 4, FY - ham.wall.h + 1); rooms.draw(eng.wall, 4 + ham.wall.w, FY - eng.wall.h + 1); L.room_walls = rooms;
const props = new Canvas(SW, SH); props.draw(ham.props, 4, FY - ham.wall.h + 1); L.room_props = props;
const glow = new Canvas(SW, SH); glow.draw(ham.lamp_glow, 4, FY - ham.wall.h + 1); L.lamp_glow = glow;
const PX = 4 + ham.wall.w + eng.wall.w, PY = FY - 48 + 2;
const pipe = new Canvas(SW, SH); pipe.draw(pipes.h, PX, PY); pipe.draw(pipes.lu, PX + 48, PY); pipe.draw(pipes.v, PX + 48, PY - 48);
pipe.draw(g.face, PX + 65, PY - 30); pipe.draw(g.needle, PX + 65, PY - 30); L.pipe_run = pipe;
const valve = new Canvas(SW, SH); const VX = PX + 14, VY = PY + 8; valve.draw(v.body, VX, VY); valve.draw(v.handle, VX, VY); L.valve = valve;
const vin = new Canvas(SW, SH); vin.draw(v.in_use, VX, VY); L['valve in_use'] = vin;
const rail = new Canvas(SW, SH); for (let x = PX; x < SW; x += dk.railing.w - 1) rail.draw(dk.railing, x, FY - s(20)); L.railing = rail;
const whl = new Canvas(SW, SH); const WX = SW - 44; for (let y = FY - 18; y < FY; y++) { whl.set(WX + 16, y, R.wood[4]); whl.set(WX + 17, y, R.wood[3]); whl.set(WX + 18, y, R.wood[2]); whl.set(WX + 19, y, R.wood[1]); }
whl.rect(WX + 12, FY - 3, 12, 3, R.wood[2]); whl.hline(WX + 12, WX + 23, FY - 3, R.wood[4]); whl.draw(wh.wheel, WX + 1, FY - 46); L.wheel = whl;
const pl = new Canvas(SW, SH); pl.draw(w.weld, VX - 31, FY - 47); pl.draw(w.stand, 4 + 20, FY - 47); L.players = pl;
const ORDER = ['sky (test only)', 'room_walls', 'room_props', 'lamp_glow', 'pipe_run', 'valve', 'valve in_use', 'wheel', 'deck', 'players', 'railing'];
const scene = stackAll(SW, SH, ORDER.map(k => L[k]));
piece({ file: 'test/scale-test-scene-cut2', w: SW, h: SH, layers: ORDER.map(name => ({ name })), frames: [{ cels: L }], tags: [],
  exports: [{ op: 'png', path: 'test/scene-cut2.png' }, { op: 'png', path: 'test/scene-cut2@3x.png', scale: 3 }] });

// ---- comparison: concept / old cut / new cut, at 1x and 3x ----
const oldScene = loadPNG(`${OUT}/test/scene-cut.png`), oldHam = loadPNG(`${OUT}/cut/rooms/hammock_room.png`), oldEng = loadPNG(`${OUT}/cut/rooms/engine_room.png`);
const TW = 960, lab = [], mk = () => new Canvas(TW, 1800); const bg = mk(); bg.rect(0, 0, TW, 1800, R.sky[0]); const con = mk(), old = mk(), neu = mk();
const fr = (cv, x, y, w2, h2) => cv.rect(x - 1, y - 1, w2 + 2, h2 + 2, R.iron[1]);
const put = (layer, img, x, y) => { fr(layer, x, y, img.w, img.h); layer.draw(img, x, y); };
lab.push([8, 4, `GASP cut test 2: cleaned, halved (no blending), 12-20 colours a piece, hand fixes. Welder ${w.height} px tall with outline.`]);
let y = 30;
// 1x: the whole test scene, old and new, and the concept at the same scale
lab.push([8, y - 12, 'concept, halved (1x)']); put(con, A.raw.crop(s(156), s(140), s(342), s(106)), 8, y); y += s(106) + 20;
lab.push([8, y - 12, 'OLD cut (1x)                                                                    NEW cut (1x)']); put(old, oldScene, 8, y); put(neu, scene, 482, y); y += SH + 22;
// 3x: the welder by the valve
const cw = 56, ch = 54, k3 = 3;
lab.push([8, y - 12, 'concept 3x                                    OLD cut 3x                                    NEW cut 3x']);
put(con, A.raw.crop(s(196) - 2, s(186) - 4, cw, ch).scaled(k3), 8, y); put(old, oldScene.crop(341 - 34, 130 - 54, cw, ch).scaled(k3), 8 + cw * k3 + 16, y); put(neu, scene.crop(VX - 34, FY - 54, cw, ch).scaled(k3), 8 + 2 * (cw * k3 + 16), y);
y += ch * k3 + 22;
// 3x: the hammock room
const [hx0, hy0, hx1, hy1] = C.HAMMOCK;
lab.push([8, y - 12, 'hammock room: concept 3x                       OLD cut 3x                                        NEW cut 3x']);
const hc = A.raw.crop(hx0, hy0, hx1 - hx0 + 1, hy1 - hy0 + 1).scaled(k3), hn = stackAll(ham.wall.w, ham.wall.h, [ham.wall, ham.props, ham.lamp_glow]).scaled(k3);
put(con, hc, 8, y); put(old, oldHam.scaled(k3), 8 + hc.w + 12, y); put(neu, hn, 8 + hc.w + 12 + oldHam.w * k3 + 12, y); y += Math.max(hc.h, oldHam.h * k3) + 22;
// 1x and 2x: the engine room
const [ex0, ey0] = C.ENGINE;
lab.push([8, y - 12, 'engine room: concept, OLD cut, NEW cut (1x)  -- the new one has gauges and the sparks/steam patches painted by hand']);
put(con, A.raw.crop(ex0, ey0, eng.wall.w, eng.wall.h), 8, y); put(old, oldEng, 8 + eng.wall.w + 10, y); put(neu, eng.wall, 8 + eng.wall.w + 10 + oldEng.w + 10, y); y += Math.max(eng.wall.h, oldEng.h) + 22;
lab.push([8, y - 12, 'NEW engine room 3x (left half)']); put(neu, eng.wall.crop(0, 0, 150, eng.wall.h).scaled(k3), 8, y); y += eng.wall.h * k3 + 22;
// the new pieces at 1x and 3x
lab.push([8, y - 12, 'NEW pieces 1x: welder stand, weld | wheel, in use | gauge | valve open, in use, shut | deck + railing | pipes']);
const box = (x, yy, w2, h2) => { neu.rect(x - 1, yy - 1, w2 + 2, h2 + 2, R.iron[1]); neu.rect(x, yy, w2, h2, R.sky[2]); };
const strip = [w.stand, w.weld, wh.wheel, stackAll(34, 34, [wh.wheel, wh.in_use]), gs, stackAll(24, 24, [v.body, v.handle]), stackAll(24, 24, [v.body, v.handle, v.in_use]), stackAll(24, 24, [v.body, v.handle, v.shut_mark]), stackAll(dk.deck.w, dk.deck.h, [dk.deck, dk.railing]), ...shapes.map(([, kk]) => pipes[kk])];
let x = 8; for (const p of strip) { box(x, y, p.w, p.h); neu.draw(p, x, y); x += p.w + 6; } y += 48 + 22;
lab.push([8, y - 12, 'NEW pieces 3x']); x = 8; for (const p of strip.slice(0, 8)) { const b = p.scaled(k3); box(x, y, b.w, b.h); neu.draw(b, x, y); x += b.w + 8; } y += 48 * k3 + 10;
const H2 = y; const crop = cv => cv.crop(0, 0, TW, H2);
piece({ file: 'test/scale-test-cut2', w: TW, h: H2, layers: ['background', 'concept_art (reference only)', 'old_cut', 'new_cut', 'labels'].map(name => ({ name })),
  frames: [{ cels: { background: crop(bg), 'concept_art (reference only)': crop(con), old_cut: crop(old), new_cut: crop(neu) } }], tags: [], labels: lab,
  exports: [{ op: 'png', path: 'test/scale-test-cut2.png' }] });

fs.writeFileSync(`${STG}/manifest.json`, JSON.stringify({ OUT, pieces, palette: [...new Set(Object.values(P))] }, null, 1));
fs.writeFileSync(`${STG}/counts.json`, JSON.stringify(counts, null, 1));
savePNG(stackAll(TW, H2, [crop(bg), crop(con), crop(old), crop(neu)]), `${STG}/sheet_preview.png`);
savePNG(scene, `${STG}/scene_preview.png`, 3);
console.log('staged', pieces.length, 'pieces,', n, 'cels ->', STG);
