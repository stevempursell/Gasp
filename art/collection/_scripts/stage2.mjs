// Stage the style 2 pieces (as PNG cels + a manifest) for push.mjs to build in Aseprite.
// Run: node stage2.mjs  then  MANIFEST=<STG>-style2/manifest.json node push.mjs
// Needs the concept art as PNG in <STG>-style2/ref1.png (see README: Aseprite -b reference-1-vessel.jpg --save-as ...).
import fs from 'node:fs';
import { Canvas, savePNG } from './lib.mjs';
import { loadPNG } from './up.mjs';
import * as S from './style2.mjs';
import { IDLE, WALK, REACH, ORDER, flat } from './player2.mjs';
import { scene, SCENE_ORDER, SW, SH } from './scene2.mjs';
import { shrink, CONCEPT_SCALE } from './concept_crop.mjs';
import { OUT, STG as STG0, REPO } from './paths.mjs';
const { R, P, stackAll, toColdS } = S;
const STG = STG0 + '-style2';
const refs = {}; for (const k of ['ref1', 'ref5']) refs[k] = loadPNG(`${STG}/${k}.png`);   // read before the folder is cleared
fs.readdirSync(STG).filter(f => /^c\d+\.png$/.test(f)).forEach(f => fs.rmSync(`${STG}/${f}`));
let n = 0; const cel = cv => { if (!cv || cv.empty()) return null; const p = `${STG}/c${n++}.png`; savePNG(cv, p); return p; };
const pieces = [];
function piece(def) { def.frames = def.frames.map(f => ({ dur: f.dur || 100, cels: Object.fromEntries(Object.entries(f.cels).map(([k, v]) => [k, cel(v)]).filter(([, v]) => v)) })); pieces.push(def); return def; }
const tagsOf = names => names.map((k, i) => ({ name: k, from: i + 1, to: i + 1 }));

// ---- player ----
const pf = [], ptag = [];
const addP = (name, list, durs) => { const from = pf.length + 1; list.forEach((L, i) => pf.push({ dur: durs[i % durs.length], cels: Object.fromEntries(ORDER.map(k => [k, L[k]])) })); ptag.push({ name, from, to: pf.length }); };
addP('idle', IDLE, [400, 300, 400, 160]); addP('walk', WALK, [110, 90, 100, 90, 110, 90, 100, 90]); addP('reach_forward', REACH, [200]);
piece({ file: 'style2/player/player', w: 48, h: 48, layers: ORDER.map(name => ({ name })), frames: pf, tags: ptag,
  exports: [{ op: 'spritesheet', path: 'style2/player/player_sheet.png', sheetType: 'horizontal' }, { op: 'gif', path: 'style2/player/player_preview.gif', scale: 4 }] });

// ---- walls ----
const B = S.wallBoards(), I = S.wallIron(), D = S.wallDecals();
const wallPiece = (file, set) => piece({ file, w: 16, h: 16, layers: [{ name: 'cold' }, { name: 'warm' }],
  frames: Object.values(set).map(c => ({ cels: { cold: toColdS(c), warm: c } })), tags: tagsOf(Object.keys(set)),
  exports: [{ op: 'spritesheet', path: file + '_cold.png', layers: ['cold'] }, { op: 'spritesheet', path: file + '_warm.png', layers: ['warm'] }] });
wallPiece('style2/rooms/back_wall_boards', B); wallPiece('style2/rooms/back_wall_iron', I);
const pad = c => { const o = new Canvas(16, 16); o.draw(c, 0, 0); return o; };
piece({ file: 'style2/rooms/wall_decals', w: 16, h: 16, layers: [{ name: 'decal' }], frames: Object.values(D).map(c => ({ cels: { decal: pad(c) } })), tags: tagsOf(Object.keys(D)),
  exports: [{ op: 'spritesheet', path: 'style2/rooms/wall_decals.png' }] });

// ---- deck, ring, posts, railing ----
const dk = [['plain_a', 'a'], ['plain_b', 'b'], ['plain_c', 'c'], ['scuffed', 'scuffed'], ['patched', 'patched'], ['ring_socket', 'ring'], ['end_cap', 'end']];
piece({ file: 'style2/rooms/deck', w: 16, h: 16, layers: [{ name: 'deck' }], frames: dk.map(([, k]) => ({ cels: { deck: S.deckS(k) } })), tags: tagsOf(dk.map(d => d[0])),
  exports: [{ op: 'spritesheet', path: 'style2/rooms/deck.png' }] });
piece({ file: 'style2/rooms/tie_ring', w: 8, h: 8, layers: [{ name: 'ring_free' }], frames: [{ cels: { ring_free: S.tieRingS() } }], tags: [], exports: [{ op: 'png', path: 'style2/rooms/tie_ring.png' }] });
piece({ file: 'style2/rooms/room_post', w: 16, h: 80, layers: [{ name: 'post' }], frames: [{ cels: { post: S.postS(80) } }, { cels: { post: S.postS(80, 'iron') } }], tags: tagsOf(['wood', 'iron']),
  exports: [{ op: 'spritesheet', path: 'style2/rooms/room_post.png' }] });
const snapR = new Canvas(16, 32); snapR.draw(S.railingS('snapped'), 0, 0, true);
const rl = [['whole', S.railingS('whole')], ['end_post', S.railingS('end')], ['snapped_left_side', S.railingS('snapped')], ['snapped_right_side', snapR]];
piece({ file: 'style2/rooms/railing', w: 16, h: 32, layers: [{ name: 'railing' }], frames: rl.map(([, c]) => ({ cels: { railing: c } })), tags: tagsOf(rl.map(r => r[0])),
  exports: [{ op: 'spritesheet', path: 'style2/rooms/railing.png' }] });

// ---- pipes: outside (bare copper) and inside (lagged) ----
const shapes = [['straight_across', 'h'], ['straight_up', 'v'], ['corner_left_up', 'lu'], ['corner_left_down', 'ld'], ['corner_right_up', 'ru'], ['corner_right_down', 'rd']];
const outF = shapes.map(([name, k]) => ({ name, cels: { pipe: S.pipeS(k), laid_stripe: k === 'h' || k === 'v' ? S.laidStripeS(k) : null, lay_outline: S.layOutlineS(S.pipeS(k)) } }));
outF.push({ name: 'open_end_up', cels: { pipe: S.pipeOpenUpS(), start_ring: S.startRingS(), lay_outline: S.layOutlineS(S.pipeOpenUpS()) } });
const SHc = S.pipeS('h'); [0, 1, 2].forEach(f => outF.push({ name: f === 0 ? 'burst' : null, dur: f === 2 ? 400 : 90, cels: { pipe: SHc, burst: S.pipeBurstS(f) } }));
const outTags = outF.map((f, i) => f.name && f.name !== 'burst' ? { name: f.name, from: i + 1, to: i + 1 } : null).filter(Boolean); outTags.push({ name: 'burst', from: outF.length - 2, to: outF.length });
piece({ file: 'style2/pipes/pipe_outside', w: 48, h: 48, layers: [{ name: 'pipe' }, { name: 'burst' }, { name: 'laid_stripe' }, { name: 'start_ring', hidden: true }, { name: 'lay_outline', hidden: true }],
  frames: outF, tags: outTags,
  exports: [{ op: 'spritesheet', path: 'style2/pipes/pipe_outside.png', layers: ['pipe', 'burst'] }, { op: 'spritesheet', path: 'style2/pipes/pipe_outside_laid_stripe.png', layers: ['laid_stripe'] },
    { op: 'spritesheet', path: 'style2/pipes/pipe_outside_start_ring.png', layers: ['start_ring'] }, { op: 'spritesheet', path: 'style2/pipes/pipe_outside_lay_outline.png', layers: ['lay_outline'] }] });
const inF = shapes.map(([name, k]) => ({ cels: { pipe: S.pipeS(k, 'lagged'), laid_stripe: k === 'h' || k === 'v' ? S.laidStripeS(k) : null, lay_outline: S.layOutlineS(S.pipeS(k, 'lagged')) } }));
piece({ file: 'style2/pipes/pipe_inside', w: 48, h: 48, layers: [{ name: 'pipe' }, { name: 'laid_stripe' }, { name: 'lay_outline', hidden: true }], frames: inF, tags: tagsOf(shapes.map(s => s[0])),
  exports: [{ op: 'spritesheet', path: 'style2/pipes/pipe_inside.png', layers: ['pipe'] }, { op: 'spritesheet', path: 'style2/pipes/pipe_inside_laid_stripe.png', layers: ['laid_stripe'] },
    { op: 'spritesheet', path: 'style2/pipes/pipe_inside_lay_outline.png', layers: ['lay_outline'] }] });

// ---- valve: normal look at rest, teal in_use overlay only while turned ----
const vo = S.valveS('open'), vs = S.valveS('shut');
piece({ file: 'style2/controls/valve', w: 24, h: 24, layers: [{ name: 'body' }, { name: 'handle' }, { name: 'in_use', hidden: true }, { name: 'shut_mark' }],
  frames: [{ cels: vo }, { cels: vs }], tags: tagsOf(['open', 'shut']),
  exports: ['body', 'handle', 'in_use', 'shut_mark'].map(l => ({ op: 'spritesheet', path: `style2/controls/valve_${l}.png`, layers: [l] })) });

// ---- palette ----
const names = Object.keys(P); const sw = new Canvas(8 * 12, 8 * Math.ceil(names.length / 12));
names.forEach((k, i) => sw.rect((i % 12) * 8, Math.floor(i / 12) * 8, 8, 8, P[k]));
piece({ file: 'style2/palette/palette', w: sw.w, h: sw.h, layers: [{ name: 'swatches' }], frames: [{ cels: { swatches: sw } }], tags: [],
  exports: [{ op: 'png', path: 'style2/palette/gasp-style2-palette.png' }, { op: 'png', path: 'style2/palette/gasp-style2-palette@4x.png', scale: 4 }] });
fs.mkdirSync(`${OUT}/style2/palette`, { recursive: true });
fs.writeFileSync(`${OUT}/style2/palette/gasp-style2.gpl`, 'GIMP Palette\nName: GASP style 2\nColumns: 12\n#\n' + names.map(k => { const c = P[k]; return `${parseInt(c.slice(1, 3), 16)} ${parseInt(c.slice(3, 5), 16)} ${parseInt(c.slice(5, 7), 16)}\t${k}`; }).join('\n') + '\n');

// ---- scene ----
const L = scene(), sc = stackAll(SW, SH, SCENE_ORDER.map(k => L[k]));
piece({ file: 'test/scale-test-scene-style2', w: SW, h: SH, layers: SCENE_ORDER.map(name => ({ name })), frames: [{ cels: L }], tags: [],
  exports: [{ op: 'png', path: 'test/scene-style2.png' }, { op: 'png', path: 'test/scene-style2@2x.png', scale: 2 }, { op: 'png', path: 'test/scene-style2@3x.png', scale: 3 }] });

// ---- the comparison sheet ----
const TW = 900; const old = loadPNG(`${OUT}/test/scene.png`);
const c1 = shrink(refs.ref1, 540, 250, 660, 200, CONCEPT_SCALE), c5 = shrink(refs.ref5, 530, 440, 580, 170, CONCEPT_SCALE);
const cClose = shrink(refs.ref1, 590, 300, 260, 193, CONCEPT_SCALE).crop(0, 0, 140, 104);
const oldClose = old.crop(8, 56, 140, 104), newClose = sc.crop(140, 56, 140, 104);
const layout = {}; const lab = [];
const TH = 900; const bg = new Canvas(TW, TH); bg.rect(0, 0, TW, TH, R.sky[0]);
const concept = new Canvas(TW, TH), before = new Canvas(TW, TH), after = new Canvas(TW, TH), parts = new Canvas(TW, TH);
const frame = (cv, x, y, w, h) => { cv.rect(x - 1, y - 1, w + 2, h + 2, R.iron[1]); };
lab.push([8, 4, "GASP scale test, style 2: Ghibli-inspired sci-fi - warm dark outlines, rust, bronze, soot, breathing gear"]);
lab.push([8, 20, "Steve's concept art, shrunk so its figure is 48 px tall (averaged, so not real pixels)"]);
frame(concept, 8, 32, c1.w, c1.h); concept.draw(c1, 8, 32); frame(concept, 380, 32, c5.w, c5.h); concept.draw(c5, 380, 32);
const y2 = 32 + Math.max(c1.h, c5.h) + 18;
lab.push([8, y2 - 12, 'before (style 1)']); lab.push([452, y2 - 12, 'after (style 2)']);
frame(before, 8, y2, SW, SH); before.draw(old, 8, y2); frame(after, 452, y2, SW, SH); after.draw(sc, 452, y2);
const y3 = y2 + SH + 18; lab.push([8, y3 - 12, 'close-up at 2x:   concept                                     before                                       after']);
[[cClose, concept], [oldClose, before], [newClose, after]].forEach(([c, layer], i) => { const s = c.scaled(2); frame(layer, 8 + i * 292, y3, s.w, s.h); layer.draw(s, 8 + i * 292, y3); });
let y4 = y3 + 208 + 20; lab.push([8, y4 - 12, 'style 2 pieces at 1x: player idle x4, walk x8, reach forward']);
const box = (x, y, w, h) => { parts.rect(x - 1, y - 1, w + 2, h + 2, R.iron[1]); parts.rect(x, y, w, h, R.sky[2]); };
[...IDLE, ...WALK, ...REACH].forEach((Lp, i) => { box(8 + i * 52, y4, 48, 48); parts.draw(flat(Lp), 8 + i * 52, y4); });
let y5 = y4 + 64; for (const [lx, t] of [[8, 'living-room boards'], [130, 'engine-room iron (cold over warm)'], [309, 'decals'], [393, 'deck tiles'], [534, 'posts'], [578, 'railing']]) lab.push([lx, y5 - 12, t]);
let x = 8; for (const t of Object.values(B)) { box(x, y5, 16, 16); parts.draw(toColdS(t), x, y5); box(x, y5 + 20, 16, 16); parts.draw(t, x, y5 + 20); x += 19; }
x += 8; for (const t of Object.values(I)) { box(x, y5, 16, 16); parts.draw(toColdS(t), x, y5); box(x, y5 + 20, 16, 16); parts.draw(t, x, y5 + 20); x += 19; }
x += 8; for (const t of Object.values(D)) { box(x, y5, 16, 16); parts.draw(t, x, y5); x += 19; }
x += 8; for (const [, k] of dk) { box(x, y5, 16, 16); parts.draw(S.deckS(k), x, y5); x += 19; }
x += 8; box(x, y5, 16, 80); parts.draw(S.postS(80), x, y5); x += 20; box(x, y5, 16, 80); parts.draw(S.postS(80, 'iron'), x, y5); x += 24;
for (const [, t] of rl) { box(x, y5, 16, 32); parts.draw(t, x, y5); x += 19; }
let y6 = y5 + 96; lab.push([8, y6 - 12, 'outside pipe (bare copper): across, up, 4 corners, open end + start ring, burst x3']);
x = 8; for (const f of outF) { box(x, y6, 48, 48); parts.draw(stackAll(48, 48, [f.cels.pipe, f.cels.burst, f.cels.start_ring]), x, y6); x += 52; }
let y7 = y6 + 64; lab.push([8, y7 - 12, 'inside pipe (wrapped): across, up, 4 corners, laid stripe            valve: open, open in use (teal), shut, shut in use']);
x = 8; for (const f of inF) { box(x, y7, 48, 48); parts.draw(f.cels.pipe, x, y7); x += 52; } box(x, y7, 48, 48); parts.draw(stackAll(48, 48, [inF[0].cels.pipe, inF[0].cels.laid_stripe]), x, y7); x += 64;
for (const [v, use] of [[vo, 0], [vo, 1], [vs, 0], [vs, 1]]) { box(x, y7 + 12, 24, 24); parts.draw(stackAll(24, 24, [v.body, v.handle, use ? v.in_use : null, v.shut_mark]), x, y7 + 12); x += 30; }
x += 10; parts.draw(sw.scaled(2), x, y7 - 4);
const H2 = y7 + 60; const crop = cv => cv.crop(0, 0, TW, H2);
piece({ file: 'test/scale-test-style2', w: TW, h: H2, layers: ['background', 'concept_art (reference only)', 'before', 'after', 'parts', 'labels'].map(name => ({ name })),
  frames: [{ cels: { background: crop(bg), 'concept_art (reference only)': crop(concept), before: crop(before), after: crop(after), parts: crop(parts) } }], tags: [], labels: lab,
  exports: [{ op: 'png', path: 'test/scale-test-style2.png' }, { op: 'png', path: 'test/scale-test-style2@2x.png', scale: 2 }] });

fs.writeFileSync(`${STG}/manifest.json`, JSON.stringify({ OUT, pieces, palette: Object.values(P) }, null, 1));
savePNG(stackAll(TW, H2, [crop(bg), crop(concept), crop(before), crop(after), crop(parts)]), `${STG}/sheet_preview.png`);
console.log('staged', pieces.length, 'pieces,', n, 'cels ->', STG);
