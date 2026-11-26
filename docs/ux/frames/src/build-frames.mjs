// Renders the F12 HUD and controls frames to PNG at 1280x800 with headless Chrome, measures every text box, and
// writes the measurement tables into docs/ux/hud-spec.md and docs/ux/controls.md between the table markers.
//
//   node docs/ux/frames/src/build-frames.mjs [frame ...]
//
// Needs Chrome (GASP_CHROME overrides the path), the engine's Roboto (GASP_UE_ROOT overrides the engine root) and
// the game captures in <main checkout>/captures (GASP_CAPTURES overrides). Captures are git-ignored; the frames
// were drawn over the captures of 2026-11-25.

import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const ux = path.resolve(here, '..', '..');
const out = path.resolve(here, '..');
const chrome = process.env.GASP_CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const ueRoot = process.env.GASP_UE_ROOT || 'C:/Program Files/Epic Games/UE_5.8';
const captures = process.env.GASP_CAPTURES || 'F:/Dev/gasp-survivalcraft/captures';
const fontDir = path.join(ueRoot, 'Engine/Content/Slate/Fonts');

const b64 = f => fs.readFileSync(f).toString('base64');
const fonts = { GaspRobotoR: 'Roboto-Regular.ttf', GaspRobotoM: 'Roboto-Medium.ttf', GaspRobotoB: 'Roboto-Bold.ttf' };
const fontCss = Object.entries(fonts).map(([fam, file]) => `@font-face{font-family:${fam};src:url(data:font/ttf;base64,${b64(path.join(fontDir, file))})}`).join('\n');
const png = name => `data:image/png;base64,${b64(path.join(captures, name + '.png'))}`;
const caps = { deck: png('deck'), sky: png('sky'), dive: png('dive') };

const lib = fs.readFileSync(path.join(here, 'hud-lib.js'), 'utf8');
const hud = fs.readFileSync(path.join(here, 'hud-frames.js'), 'utf8');
const ctl = fs.readFileSync(path.join(here, 'controls-frames.js'), 'utf8');

const hudFrames = ['01-walk', '02-walk-warnings', '03-build-wheel', '04-build-place', '05-helm-sky', '06-helm-dive'];
const ctlFrames = ['controls-walk', 'controls-build', 'controls-helm'];
const wanted = process.argv.slice(2);
const all = [...hudFrames, ...ctlFrames].filter(f => !wanted.length || wanted.includes(f));

function page(name) {
  return `<!doctype html><html><head><meta charset="utf-8"><style>${fontCss}
html,body{margin:0;width:1280px;height:800px;overflow:hidden;background:#000}
#root{position:absolute;left:0;top:0;width:1280px;height:800px;overflow:hidden}
#measure{display:none}</style></head><body><div id="root"></div><pre id="measure"></pre>
<script>window.onerror=(m,s,l,c,e)=>{document.getElementById("measure").textContent="ERR "+m+" line "+l+" "+(e&&e.stack);};window.onunhandledrejection=e=>{document.getElementById("measure").textContent="ERR "+(e.reason&&e.reason.stack);};</script><script>const CAPS=${JSON.stringify(caps)};</script>
<script>${lib}</script><script>${hud}</script><script>${ctl}</script>
<script>
(async () => {
  await Promise.all(['GaspRobotoR','GaspRobotoM','GaspRobotoB'].map(f => document.fonts.load('16px ' + f)));
  await document.fonts.ready;
  root = document.getElementById('root');
  const f = FRAMES[${JSON.stringify(name)}];
  M.frame = ${JSON.stringify(name)}; M.bg = f.bg || '';
  if (f.bg) { root.style.background = 'url(' + CAPS[f.bg] + ') 0 0 / 1280px 800px'; }
  else root.style.background = C.page;
  f.draw();
  await finish(f.bg ? CAPS[f.bg] : null, CAPS.sky, CAPS.dive);
  document.title = 'done';
})();
</script></body></html>`;
}

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'gasp-frames-'));
const port = 9333 + Math.floor(Math.random() * 500);
const proc = spawn(chrome, ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=1',
  `--user-data-dir=${path.join(tmp, 'profile')}`, '--window-size=1280,800', `--remote-debugging-port=${port}`, 'about:blank'], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let target;
for (let i = 0; i < 100 && !target; i++) {
  await sleep(200);
  try { target = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find(t => t.type === 'page'); } catch { }
}
if (!target) throw new Error('Chrome did not start');
const ws = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((ok, bad) => { ws.onopen = ok; ws.onerror = bad; });
let nextId = 1; const waiting = new Map();
ws.onmessage = ev => { const m = JSON.parse(ev.data); if (m.id && waiting.has(m.id)) { const [ok, bad] = waiting.get(m.id); waiting.delete(m.id); m.error ? bad(new Error(JSON.stringify(m.error))) : ok(m.result); } };
const cdp = (method, params = {}) => new Promise((ok, bad) => { const id = nextId++; waiting.set(id, [ok, bad]); ws.send(JSON.stringify({ id, method, params })); });
const evaluate = async expr => (await cdp('Runtime.evaluate', { expression: expr, returnByValue: true })).result.value;
await cdp('Emulation.setDeviceMetricsOverride', { width: 1280, height: 800, deviceScaleFactor: 1, mobile: false });
const results = {};
try {
  for (const name of all) {
    const html = path.join(tmp, name + '.html');
    fs.writeFileSync(html, page(name));
    await cdp('Page.navigate', { url: 'file:///' + html.split(path.sep).join('/') });
    let state = '';
    for (let i = 0; i < 300; i++) {
      await sleep(100);
      state = await evaluate("document.title === 'done' ? 'done' : (document.getElementById('measure') || {}).textContent || ''");
      if (state === 'done' || (state && state.startsWith('ERR'))) break;
    }
    if (state !== 'done') throw new Error(`${name}: ${state || 'timed out'}`);
    await sleep(150);
    const data = JSON.parse(await evaluate("document.getElementById('measure').textContent"));
    const shot = await cdp('Page.captureScreenshot', { format: 'png', clip: { x: 0, y: 0, width: 1280, height: 800, scale: 1 } });
    const buf = Buffer.from(shot.data, 'base64');
    fs.writeFileSync(path.join(out, name + '.png'), buf);
    data.png = { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) };
    results[name] = data;
    const bad = data.catalogue.filter(c => !c.ok).length + data.texts.filter(t => !t.fits || !t.padOk || !t.gapOk).length + data.plates.filter(p => !p.edgeOk || !p.centreOk || !p.gapOk).length;
    console.log(`${name}: ${data.png.w}x${data.png.h}, ${data.texts.length} texts, ${data.plates.length} plates, ${bad} failing`);
  }
} finally {
  ws.close(); proc.kill();
  await sleep(500);
  if (!process.env.GASP_KEEP) try { fs.rmSync(tmp, { recursive: true, force: true }); } catch { }
}

// ---- Tables ------------------------------------------------------------------------------------------------------
const FACE = { regular: 'Roboto Regular', medium: 'Roboto Medium', bold: 'Roboto Bold' };
const f1 = v => (v === null || v === undefined) ? '' : (Math.round(v * 10) / 10).toString();
const hex = c => {
  if (!Array.isArray(c)) return c.toUpperCase();
  return '#' + c.slice(0, 3).map(v => v.toString(16).padStart(2, '0')).join('').toUpperCase() + ` ${Math.round(c[3] * 100)}%`;
};
const esc = s => String(s).replace(/\|/g, '\\|');
function tables(name) {
  const d = results[name];
  const L = [];
  L.push(`#### Frame \`${name}.png\` (${d.png.w}×${d.png.h}${d.bg ? `, over the \`${d.bg}\` capture` : ', plain background'})`, '');
  L.push('Plates and shapes:', '');
  L.push('| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |', '|---|---|---|---|---|---|---|---|---|---|');
  for (const p of d.plates) {
    L.push(`| ${p.id} | ${f1(p.x)} | ${f1(p.y)} | ${f1(p.w)} | ${f1(p.h)} | ${hex(p.fill)}${p.border ? `, border ${p.border[0]} px ${hex(p.border[1])}` : ''}, radius ${p.radius} | ${esc([p.anchor, p.note].filter(Boolean).join('; '))} | ${p.edgeCheck ? (p.edgeOk ? 'ok' : '**FAIL**') : 'n/a'} | ${p.centred ? `${f1(p.centreX)} ${p.centreOk ? 'ok' : '**FAIL**'}` : ''} | ${p.gap === Infinity ? '' : `${f1(p.gap)} (${p.gapTo}) ${p.gapOk ? 'ok' : '**FAIL**'}`} |`);
  }
  for (const s of d.shapes) L.push(`| ${s.id} | ${f1(s.x)} | ${f1(s.y)} | ${f1(s.w)} | ${f1(s.h)} | ${hex(s.color)} | ${esc(s.kind + (s.note ? ': ' + s.note : ''))} | | | |`);
  L.push('', 'Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame\'s background, the bright `sky` capture and the dark `dive` capture):', '');
  L.push('| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |', '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|');
  for (const t of d.texts) {
    const ok = t.fits && t.padOk && t.gapOk;
    const pad = t.padL === undefined ? (t.icon ? 'icon' : '') : `${f1(t.padL)}/${f1(t.padR)}/${f1(t.padT)}/${f1(t.padB)}`;
    const gap = t.gap === Infinity ? '' : `${f1(t.gap)} (${t.gapTo})`;
    L.push(`| ${t.id} | ${esc(t.str)} | ${t.longest === t.str ? '=' : esc(t.longest)} | ${FACE[t.weight]} | ${t.size} (${f1(t.size * 0.75)}) | ${hex(t.color)} | ${f1(t.x)}, ${f1(t.y)}, ${f1(t.slotW)} × ${t.h} | ${f1(t.tw)} | ${f1(t.lw)} | ${f1(t.spare)} | ${pad} | ${gap} | ${f1(t.cFrame)} / ${f1(t.cSky)} / ${f1(t.cDive)} | ${ok ? 'ok' : '**FAIL**'} |`);
  }
  let group = '';
  for (const c of d.catalogue || []) {
    if (c.group !== group) { group = c.group; L.push('', `Sentence catalogue: ${group}`, '', '| sentence | width | space | spare | ok |', '|---|---|---|---|---|'); }
    L.push(`| ${esc(c.str)} | ${f1(c.w)} | ${c.space} | ${f1(c.space - c.w)} | ${c.ok ? 'ok' : '**FAIL**'} |`);
  }
  L.push('');
  return L.join('\n');
}
function inject(file, names) {
  const p = path.join(ux, file);
  if (!fs.existsSync(p)) return;
  const doc = fs.readFileSync(p, 'utf8');
  const begin = '<!-- tables:begin (generated by docs/ux/frames/src/build-frames.mjs; do not edit by hand) -->', end = '<!-- tables:end -->';
  const i = doc.indexOf(begin), j = doc.indexOf(end);
  if (i < 0 || j < 0) return;
  const have = names.filter(n => results[n]);
  if (have.length !== names.length) { console.log(`${file}: tables not rewritten (only some frames were built)`); return; }
  fs.writeFileSync(p, doc.slice(0, i + begin.length) + '\n\n' + names.map(tables).join('\n') + '\n' + doc.slice(j));
  console.log(`${file}: tables rewritten`);
}
fs.writeFileSync(path.join(out, 'measurements.json'), JSON.stringify(results, null, 1));
inject('hud-spec.md', hudFrames);
inject('controls.md', ctlFrames);
