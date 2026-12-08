// Build every staged piece in Aseprite through the aseprite-ai-artist tools, save .aseprite, export.
import fs from 'node:fs';
import { call } from './call.mjs';
import { STG } from './paths.mjs';
const MAN = process.env.MANIFEST || `${STG}/manifest.json`; const M = JSON.parse(fs.readFileSync(MAN, 'utf8'));
const only = process.argv[2] ? process.argv[2].split(',') : null;
const txt = r => (r.content || []).filter(c => c.type === 'text').map(c => c.text).join('\n');
const sc = r => r.structuredContent || {};
async function must(name, args) { const r = await call(name, args); if (r.isError) throw new Error(`${name} ${JSON.stringify(args).slice(0, 200)} -> ${txt(r).slice(0, 800)}`); return r; }

for (const p of M.pieces) {
  if (only && !only.some(o => p.file.includes(o))) continue;
  const dir = `${M.OUT}/${p.file.split('/').slice(0, -1).join('/')}`; fs.mkdirSync(dir, { recursive: true });
  const r = await must('sprite_manage', { op: 'new', width: p.w, height: p.h, colorMode: 'rgb' });
  let S = sc(r).sprite?.id ?? sc(r).id ?? (txt(r).match(/#\d+/) || [])[0]; if (typeof S === 'number') S = '#' + S; if (!S) throw new Error('no sprite id: ' + txt(r));
  await must('palette', { sprite: S, op: 'set', colors: M.palette, replace: true });
  // layers, bottom to top
  const info = sc(await must('sprite_info', { sprite: S, includePalette: false }));
  const first = info.layers[0].name;
  const batch = [{ op: 'rename', name: first, newName: p.layers[0].name }];
  for (let i = 1; i < p.layers.length; i++) batch.push({ op: 'create', name: p.layers[i].name });
  await must('layer', { sprite: S, batch });
  { const li = sc(await must('sprite_info', { sprite: S, includePalette: false })).layers.map(l => l.name); if (li.join() !== p.layers.map(l => l.name).join()) throw new Error('layer order ' + li.join()); }
  if (p.frames.length > 1) await must('frame', { sprite: S, op: 'add', count: p.frames.length - 1 });
  for (let f = 0; f < p.frames.length; f++) for (const [layer, path] of Object.entries(p.frames[f].cels))
    await must('draw', { sprite: S, layer, frame: f + 1, ops: [{ kind: 'image', path, x: 0, y: 0, transparent: 'skip' }] });
  await must('frame', { sprite: S, op: 'set_duration', durations: p.frames.map(f => f.dur) });
  for (const t of p.tags) await must('tag', { sprite: S, op: 'create', name: t.name, from: t.from, to: t.to });
  if (p.labels) await must('draw', { sprite: S, layer: 'labels', frame: 1, ops: p.labels.map(([x, y, text]) => ({ kind: 'text', x, y, text, color: '#f4ead2' })) });
  for (const e of p.exports) await must('export', { sprite: S, ...e, path: `${M.OUT}/${e.path}` });
  for (const l of p.layers) if (l.hidden) await must('layer', { sprite: S, op: 'set', name: l.name, visible: false });
  await must('sprite_manage', { sprite: S, op: 'save_as', path: `${M.OUT}/${p.file}.aseprite` });
  const v = await call('validate', { sprite: S }); fs.writeFileSync(`${MAN.replace(/[/][^/]*$/, "")}/validate_${p.file.replace(/\//g, '_')}.txt`, txt(v) + '\n' + JSON.stringify(sc(v), null, 1));
  await call('sprite_manage', { sprite: S, op: 'close' });
  console.log('done', p.file, S, '| validate:', txt(v).split('\n')[0].slice(0, 160));
}
