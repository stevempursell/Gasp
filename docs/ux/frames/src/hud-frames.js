// The F12 HUD pieces and the frames built from them. Runs in headless Chrome after hud-lib.js.

const STATE_COLOR = { ok: C.text, caution: C.amber, danger: C.dangerText };
const BAR_COLOR = { ok: C.text, caution: C.amber, danger: C.dangerFill };

// ---- First-person instrument: altimeter and attitude, top centre --------------------------------------------
// [arrow 12][8][altitude slot 117][16][divider 1][16][attitude 64], 16 px sides: 266 wide, 52 tall.
function fpInstrument(st) {
  const w = 266, h = 52, x = CX - w / 2, y = 10;
  const fill = st.state === 'danger' ? C.redPlate : C.plate;
  const border = st.state === 'caution' ? [2, C.amber] : null;
  const pl = plate('instrument', x, y, w, h, { fill, border, centred: true, anchor: 'top centre, 10 px down',
    note: 'caution: 2 px amber border; danger: red plate' });
  // Climb arrow: shown when the rig climbs or sinks faster than 0.05 m/s.
  const ax = x + 16, ay = y + 21;
  if (st.trend) {
    const up = st.trend === 'up';
    div({ left: ax + 'px', top: ay + 'px', width: 0, height: 0, borderLeft: '6px solid transparent', borderRight: '6px solid transparent',
      [up ? 'borderBottom' : 'borderTop']: `10px solid ${st.state === 'danger' ? C.text : STATE_COLOR[st.state]}` });
    shape('instrument.arrow', 'triangle', ax, ay, 12, 10, STATE_COLOR[st.state], `points ${up ? 'up' : 'down'}; hidden when |climb| < 0.05 m/s`);
  }
  text('instrument.altitude', st.alt, x + 16 + 12 + 8, y + 10, { size: 26, weight: 'bold', slotW: 117, align: 'right',
    color: st.state === 'danger' ? C.text : STATE_COLOR[st.state], plate: pl, longest: '−2,500 m', note: 'game altitude, whole metres, signed, thousands comma' });
  const dx = x + 16 + 12 + 8 + 117 + 16;
  div({ left: dx + 'px', top: y + 12 + 'px', width: '1px', height: h - 24 + 'px', background: 'rgba(242,238,228,0.25)' });
  shape('instrument.divider', 'line', dx, y + 12, 1, h - 24, [242, 238, 228, 0.25]);
  attitudeGlyph('instrument.attitude', dx + 17, y + 10, st.roll, st.pitch, st.state === 'danger');
  return pl;
}

// Attitude: grey reference wings fixed to the screen; a white bar for the deck, rotated by roll x3 and raised by
// pitch x2 px per degree, both clamped at 10 degrees. 64 x 31.
function attitudeGlyph(id, x, y, roll, pitch, onRed) {
  const ns = 'http://www.w3.org/2000/svg', w = 64, h = 31, cx = 32, cy = 15.5;
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('width', w); svg.setAttribute('height', h);
  svg.style.cssText = `position:absolute;left:${x}px;top:${y}px;overflow:visible`;
  const add = (tag, a) => { const e = document.createElementNS(ns, tag); for (const k in a) e.setAttribute(k, a[k]); svg.appendChild(e); };
  const ref = onRed ? 'rgba(242,238,228,0.7)' : C.text2;
  add('line', { x1: 0, y1: cy, x2: 14, y2: cy, stroke: ref, 'stroke-width': 2, 'stroke-linecap': 'round' });
  add('line', { x1: 50, y1: cy, x2: 64, y2: cy, stroke: ref, 'stroke-width': 2, 'stroke-linecap': 'round' });
  add('circle', { cx, cy, r: 2, fill: ref });
  const r = Math.max(-10, Math.min(10, roll)) * 3, p = Math.max(-10, Math.min(10, pitch)) * 2;
  add('line', { x1: cx - 22, y1: cy - p, x2: cx + 22, y2: cy - p, stroke: C.text, 'stroke-width': 3, 'stroke-linecap': 'round',
    transform: `rotate(${-r} ${cx} ${cy - p})` });
  add('line', { x1: cx, y1: cy - p, x2: cx, y2: cy - p - 6, stroke: C.text, 'stroke-width': 2, 'stroke-linecap': 'round',
    transform: `rotate(${-r} ${cx} ${cy - p})` });
  root.appendChild(svg);
  shape(id, 'attitude', x, y, w, h, C.text, `wings ${hex(C.text2)} 2 px at 0-14 and 50-64; deck bar ${hex(C.text)} 3 px, 44 long, roll x3, pitch 2 px/deg, clamp 10 deg; shown here: roll ${roll} deg, pitch ${pitch} deg`);
}

// ---- Warnings: centred plates stacked under the instrument, 8 px apart ------------------------------------------
function warnings(list, top) {
  let y = top;
  list.forEach((wn, i) => {
    const danger = wn.level === 'danger';
    const pl = sentencePlate(`warning.${i + 1}`, [{ text: wn.text, size: 18, color: danger ? C.text : C.amber, layers: [danger ? C.redPlate : C.plate] }], y,
      { size: 18, fill: danger ? C.redPlate : C.plate, stripe: danger ? null : C.amber, anchor: i ? 'top centre, 8 px under the warning above' : 'top centre, 8 px under the instrument',
        note: danger ? 'danger: red plate, white text, pulses' : 'caution: dark plate, amber text and edge' });
    y = pl.y + pl.h + 8;
  });
  return y;
}

// ---- Use prompt: bottom centre ----------------------------------------------------------------------------------
function prompt(str, bottom, longest) {
  const items = [{ glyph: ['face', 'X'] }, { gap: 12 }, { text: str, size: 18, layers: [C.plate], longest }];
  const h = LH[18] + 20;
  return sentencePlate('prompt', items, bottom - h, { size: 18, anchor: 'bottom centre', note: 'one line; shows while something usable is under the crosshair' });
}

function crosshair(live) {
  const s = live ? 8 : 4;
  div({ left: CX - s / 2 + 'px', top: 400 - s / 2 + 'px', width: s + 'px', height: s + 'px', borderRadius: '50%',
    background: live ? 'transparent' : C.text, border: live ? `2px solid ${C.text}` : 'none', boxSizing: 'border-box',
    boxShadow: '0 0 0 1px rgba(10,12,15,0.6)' });
  shape('crosshair', live ? 'ring' : 'dot', CX - s / 2, 400 - s / 2, s, s, C.text, live ? '8 px ring, 2 px, when something usable is under it' : '4 px dot; 1 px dark outline at 60%');
}

// ---- Vitals: bottom left, one row per need ----------------------------------------------------------------------
// [label 64][12][bar 112][12][value 60], 16 px sides: 296 wide. Rows 19 tall, 12 apart.
function vitals(rows) {
  const w = 296, rowH = LH[16], h = 20 + rows.length * rowH + (rows.length - 1) * 12;
  const x = 16, y = H - 10 - h;
  const pl = plate('vitals', x, y, w, h, { anchor: 'bottom left, 16 px in, 10 px up' });
  rows.forEach((r, i) => {
    const ry = y + 10 + i * (rowH + 12), col = STATE_COLOR[r.state];
    text(`vitals.${r.key}.label`, r.label, x + 16, ry, { size: 16, weight: 'medium', color: r.state === 'ok' ? C.text2 : col, slotW: 64, plate: pl, longest: 'Battery' });
    const bx = x + 16 + 64 + 12, by = ry + 7;
    if (r.kind === 'temp') tempBar(`vitals.${r.key}.bar`, bx, by, r.celsius, r.state);
    else bar(`vitals.${r.key}.bar`, bx, by, 112, 6, r.frac, BAR_COLOR[r.state]);
    text(`vitals.${r.key}.value`, r.value, bx + 112 + 12, ry, { size: 16, weight: 'bold', color: col, slotW: 60, align: 'right', plate: pl, longest: r.longest });
  });
  return pl;
}
// Suit temperature: a 0-50 C scale; the 10-40 C span where the suit does no harm is a lighter track; a 2 x 12 tick
// marks the temperature.
function tempBar(id, x, y, c, state) {
  const w = 112, h = 6, toX = v => x + Math.round(w * Math.max(0, Math.min(50, v)) / 50);
  div({ left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px', background: css(C.track), borderRadius: '3px' });
  div({ left: toX(10) + 'px', top: y + 'px', width: toX(40) - toX(10) + 'px', height: h + 'px', background: 'rgba(242,238,228,0.42)' });
  const tx = toX(c) - 1;
  div({ left: tx + 'px', top: y - 3 + 'px', width: '2px', height: '12px', background: BAR_COLOR[state], borderRadius: '1px' });
  shape(id, 'temperature scale', x, y, w, h, BAR_COLOR[state], `0-50 C; 10-40 C band ${hex([242, 238, 228, 0.42])}; tick 2 x 12 at ${c} C`);
}

const VITALS_OK = [
  { key: 'oxygen', label: 'Oxygen', frac: 0.82, value: '82%', longest: '100%', state: 'ok' },
  { key: 'warmth', label: 'Warmth', kind: 'temp', celsius: 22, value: '22 °C', longest: '−40 °C', state: 'ok' },
  { key: 'water', label: 'Water', frac: 0.64, value: '64%', longest: '100%', state: 'ok' },
  { key: 'battery', label: 'Battery', frac: 0.71, value: '71%', longest: '100%', state: 'ok' },
];

// ---- Build wheel ------------------------------------------------------------------------------------------------
const PIECES = [['Floor frame', 240], ['Straight pipe', 9], ['Elbow', 8], ['Tee', 12], ['Valve', 22], ['Tank', 380], ['Scoop', 450], ['Condenser', 350], ['Burner', 300], ['Reactor', 1200]];
function wheel(lit) {
  const rx = 260, ry = 210, chipH = LH[16] + 20;
  // Guide ellipse through the chip centres.
  div({ left: CX - rx + 'px', top: 400 - ry + 'px', width: rx * 2 + 'px', height: ry * 2 + 'px', borderRadius: '50%',
    border: '2px solid rgba(242,238,228,0.22)', boxSizing: 'border-box' });
  shape('wheel.guide', 'ellipse', CX - rx, 400 - ry, rx * 2, ry * 2, [242, 238, 228, 0.22], '2 px outline through the chip centres');
  PIECES.forEach(([name], i) => {
    const a = i * 2 * Math.PI / PIECES.length;
    const cx = Math.round(CX + rx * Math.sin(a)), cy = Math.round(400 - ry * Math.cos(a));
    const tw = Math.ceil(measureW(name, 16, 'bold')); // sized for the lit (bold) label
    let w = tw + 32; if (w % 2) w++;
    const on = i === lit;
    const pl = plate(`wheel.chip${i}`, cx - w / 2, cy - 20, w, chipH, { fill: on ? C.amber : C.plate, anchor: `centre at (${cx}, ${cy}): ${i * 36} deg clockwise from the top on the 260 x 210 ellipse` });
    text(`wheel.chip${i}.label`, name, cx - w / 2 + 16, cy - 20 + 10, { size: 16, weight: on ? 'bold' : 'medium', color: on ? C.dark : C.text, slotW: w - 32, align: 'center', plate: pl, longest: on ? name : name });
  });
  // Centre: the lit piece's name and dry mass, in a plate with a pointer ring around it.
  const [name, kg] = PIECES[lit];
  const n = measureW(name, 20, 'bold'), m = measureW(`${kg} kg`, 16, 'medium');
  const longW = Math.ceil(Math.max(measureW('Straight pipe', 20, 'bold'), measureW('1,200 kg', 16, 'medium')));
  let w = longW + 32; if (w % 2) w++;
  const h = 10 + LH[20] + 12 + LH[16] + 10;
  const pl = plate('wheel.centre', CX - w / 2, 400 - Math.round(h / 2), w, h, { centred: true, anchor: 'screen centre', note: 'sized for the longest name' });
  text('wheel.centre.name', name, CX - w / 2 + 16, pl.y + 10, { size: 20, weight: 'bold', slotW: w - 32, align: 'center', plate: pl, longest: 'Straight pipe' });
  text('wheel.centre.mass', `${kg} kg`, CX - w / 2 + 16, pl.y + 10 + LH[20] + 12, { size: 16, weight: 'medium', color: C.text2, slotW: w - 32, align: 'center', plate: pl, longest: '1,200 kg' });
  const R = Math.ceil(Math.hypot(w / 2, h / 2)) + 10;
  div({ left: CX - R + 'px', top: 400 - R + 'px', width: 2 * R + 'px', height: 2 * R + 'px', borderRadius: '50%', border: '2px solid rgba(242,238,228,0.3)', boxSizing: 'border-box' });
  shape('wheel.ring', 'circle', CX - R, 400 - R, 2 * R, 2 * R, [242, 238, 228, 0.3], `2 px ring, radius ${R}`);
  const a = lit * 36;
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('width', W); svg.setAttribute('height', H);
  svg.style.cssText = 'position:absolute;left:0;top:0';
  const tri = document.createElementNS(ns, 'path');
  tri.setAttribute('d', `M${CX} ${400 - R - 14} l9 12 h-18 z`);
  tri.setAttribute('fill', C.amber);
  tri.setAttribute('transform', `rotate(${a} ${CX} 400)`);
  svg.appendChild(tri); root.appendChild(svg);
  shape('wheel.pointer', 'triangle', CX - 9, 400 - R - 14, 18, 12, C.amber, `on the ring, turned toward the lit piece (${a} deg)`);
}

// ---- Build hint: bottom centre, a status sentence over a row of button legends ----------------------------------
function buildHint(status, legends, statusColor, longest) {
  const lh = LH[16];
  const legendItems = [];
  legends.forEach(([g, label], i) => {
    if (i) legendItems.push({ gap: 16 });
    for (const [j, gg] of g.entries()) { if (j) legendItems.push({ gap: 12 }); legendItems.push({ glyph: gg }); }
    legendItems.push({ gap: 12 }, { text: label, size: 16, layers: [C.plate] });
  });
  const sw = Math.ceil(measureW(status, 16, 'medium'));
  const swLong = Math.ceil(Math.max(sw, longest ? measureW(longest, 16, 'medium') : 0));
  const lw = runWidth(legendItems);
  const inner = Math.max(swLong, lw);
  let w = inner + 32; if (w % 2) w++;
  const rowH = 26;
  const h = legends.length ? 10 + lh + 12 + rowH + 10 : 10 + lh + 10;
  const x = CX - w / 2, y = H - 10 - h;
  const pl = plate('hint', x, y, w, h, { centred: true, anchor: 'bottom centre, 10 px up', note: 'width follows the longer line' });
  text('hint.status', status, CX - swLong / 2, y + 10, { size: 16, weight: 'medium', color: statusColor || C.text, plate: pl, slotW: swLong, align: 'center', longest: longest || status });
  if (legends.length) drawRun('hint.legend', legendItems, CX - lw / 2, y + 10 + lh + 12 + (rowH - lh) / 2, lh, pl);
  return pl;
}
const BUILD_LEGENDS = [
  [[['shoulder', 'RT']], 'Place'],
  [[['shoulder', 'LT']], 'Remove'],
  [[['shoulder', 'LB'], ['shoulder', 'RB']], 'Turn'],
  [[['face', 'Y']], 'Pieces'],
  [[['dpad', '', { arms: ['down'] }]], 'Put away'],
];

// ---- Helm instrument: top centre --------------------------------------------------------------------------------
function helmInstrument(st) {
  const cols = [['Altitude', st.alt, 140, '−2,500.0 m'], ['Climb', st.climb, 132, '−9.99 m/s'], ['Hold target', st.target, 140, '−2,500.0 m']];
  const w = 16 + 140 + 24 + 132 + 24 + 140 + 24 + 64 + 16, x = CX - w / 2, y = 10;
  const capY = y + 10, valY = capY + LH[14] + 12, senY = valY + LH[26] + 12, h = senY + LH[16] + 10 - y;
  const fill = st.state === 'danger' ? C.redPlate : C.plate;
  const pl = plate('helm.instrument', x, y, w, h, { fill, border: st.state === 'caution' ? [2, C.amber] : null, centred: true, anchor: 'top centre, 10 px down',
    note: 'caution: 2 px amber border; danger: red plate' });
  let cx = x + 16;
  cols.forEach(([cap, val, sw, longest], i) => {
    const key = ['altitude', 'climb', 'target'][i];
    const valCol = st.state === 'danger' ? C.text : i === 0 ? STATE_COLOR[st.state] : i === 2 && !st.holdOn ? C.text2 : C.text;
    text(`helm.${key}.caption`, cap, cx, capY, { size: 14, weight: 'medium', color: st.state === 'danger' ? C.text : C.text2, slotW: sw, plate: pl });
    text(`helm.${key}.value`, val, cx, valY, { size: 26, weight: 'bold', color: valCol, slotW: sw, plate: pl, longest });
    cx += sw + 24;
  });
  text('helm.attitude.caption', 'Attitude', cx, capY, { size: 14, weight: 'medium', color: st.state === 'danger' ? C.text : C.text2, slotW: 64, plate: pl });
  attitudeGlyph('helm.attitude', cx, valY, st.roll, st.pitch, st.state === 'danger');
  text('helm.hold.sentence', st.sentence, x + 16, senY, { size: 16, weight: 'medium', color: st.state === 'danger' ? C.text : st.holdOn ? C.cyan : C.text, slotW: w - 32, plate: pl,
    longest: 'Altitude hold is on in economy mode and descending to the target.' });
  return pl;
}

// ---- Helm systems: bottom right ---------------------------------------------------------------------------------
// [label 112][12][bar 112][12][value 72][12][owner 32], 16 px sides: 396 wide.
function helmSystems(rows) {
  const w = 396, rowH = LH[16], h = 20 + rows.length * rowH + (rows.length - 1) * 12;
  const x = W - 16 - w, y = H - 10 - h;
  const pl = plate('helm.systems', x, y, w, h, { anchor: 'bottom right, 16 px in, 10 px up' });
  rows.forEach((r, i) => {
    const ry = y + 10 + i * (rowH + 12), col = STATE_COLOR[r.state || 'ok'];
    text(`helm.${r.key}.label`, r.label, x + 16, ry, { size: 16, weight: 'medium', color: r.state && r.state !== 'ok' ? col : C.text2, slotW: 112, plate: pl, longest: 'Burner oxygen' });
    const bx = x + 16 + 112 + 12;
    if (r.frac !== undefined) bar(`helm.${r.key}.bar`, bx, ry + 7, 112, 6, r.frac, r.auto ? C.cyan : BAR_COLOR[r.state || 'ok']);
    text(`helm.${r.key}.value`, r.value, bx + 112 + 12, ry, { size: 16, weight: 'bold', color: r.state && r.state !== 'ok' ? col : C.text, slotW: 72, align: 'right', plate: pl, longest: r.longest });
    if (r.owner) text(`helm.${r.key}.owner`, r.owner, bx + 112 + 12 + 72 + 12, ry + 1, { size: 14, weight: 'medium', color: r.owner === 'auto' ? C.cyan : C.text2, slotW: 32, plate: pl, longest: 'auto' });
  });
  return pl;
}

// ---- Helm control card: under the instrument for 10 s after sitting, and while View is held ---------------------
function helmCard(top) {
  const rows = [
    [[[['dpad', '', { arms: ['up', 'down'] }]], 'Reactor'], [[['shoulder', 'RT']], 'Burner'], [[['shoulder', 'LT']], 'Vent'], [[['shoulder', 'LB']], 'Dump ballast']],
    [[[['face', 'Y']], 'Altitude hold'], [[['face', 'X']], 'Hold mode'], [[['stick', 'L']], 'Hold target']],
    [[[['stick', 'R']], 'Look'], [[['shoulder', 'RB']], 'Zoom'], [[['face', 'B']], 'Stand up']],
  ];
  const title = 'These are the helm controls. Hold View to see them again.';
  const runs = rows.map(r => { const it = []; r.forEach(([g, label], i) => { if (i) it.push({ gap: 24 }); for (const [j, gg] of g.entries()) { if (j) it.push({ gap: 12 }); it.push({ glyph: gg }); } it.push({ gap: 12 }, { text: label, size: 16, layers: [C.plate] }); }); return it; });
  const tw = Math.ceil(measureW(title, 16, 'medium'));
  const inner = Math.max(tw, ...runs.map(runWidth));
  let w = inner + 32; if (w % 2) w++;
  const rowH = 26, h = 10 + LH[16] + runs.length * (12 + rowH) + 10;
  const x = CX - w / 2;
  const pl = plate('helm.card', x, top, w, h, { centred: true, anchor: 'top centre, 8 px under the instrument', note: 'shows for 10 s after sitting down and while View is held' });
  text('helm.card.title', title, CX - tw / 2, top + 10, { size: 16, weight: 'medium', color: C.text2, plate: pl });
  runs.forEach((it, i) => drawRun(`helm.card.row${i + 1}`, it, x + 16, top + 10 + LH[16] + 12 + i * (rowH + 12) + (rowH - LH[16]) / 2, LH[16], pl));
  return pl;
}

// ---- Every player sentence, by where it shows -------------------------------------------------------------------
const WARNINGS = [
  'Your oxygen is low. It will last about 4 minutes at this pace.',
  'You’re almost out of oxygen. Take a canister now.',
  'You’re out of oxygen and will black out in 10 seconds.',
  'Your suit is getting cold.',
  'You’re too cold, and it’s hurting you.',
  'Your suit is getting too hot.',
  'You’re too hot, and it’s hurting you.',
  'Your suit battery is low. The heater stops when it runs out.',
  'Your suit battery is flat, so the heater is off.',
  'You’re getting thirsty.',
  'You’re out of water, so you move slowly.',
  'Crush depth is 264 m below you.',
  'Crush depth is 59 m below you. Climb now.',
  'The burner’s oxygen is running low.',
  'The burner is out of oxygen.',
  'The tow line is under heavy strain.',
  'The tow line is about to snap.',
];
const PROMPTS = ['Take oxygen from the canister. It has 0.25 kg in it.', 'Sit at the helm.', 'Open the valve.', 'Close the valve.'];
const PIECE_REASONS = ['It fits here.', 'That spot is off the rig.', 'The deck is already floor there.', 'It has to touch the deck or another frame.',
  'It overlaps another piece.', 'The railing, cabin or canisters are in the way.', 'You’re standing in the way.', 'The rig can only have one of these.'];
const BUILD_STATUS = [...PIECE_REASONS.map(r => `Straight pipe, turned 270°. ${r}`), 'Look at the floor within reach to place the straight pipe.',
  'Push the right stick toward a piece, then let go of Y to pick it.'];
const BUILD_STATUS_LONGEST = 'Straight pipe, turned 270°. The railing, cabin or canisters are in the way.';
const HOLD_SENTENCES = ['Altitude hold is off, so you’re flying by hand.', 'Altitude hold is on in normal mode and holding the target.',
  'Altitude hold is on in normal mode and climbing to the target.', 'Altitude hold is on in normal mode and descending to the target.',
  'Altitude hold is on in economy mode and holding the target.', 'Altitude hold is on in economy mode and climbing to the target.',
  'Altitude hold is on in economy mode and descending to the target.'];

// ---- Frames -----------------------------------------------------------------------------------------------------
const FRAMES = {
  '01-walk': { bg: 'deck', draw() {
    fpInstrument({ alt: '+7 m', trend: null, roll: 1.2, pitch: -0.4, state: 'ok' });
    crosshair(true);
    vitals(VITALS_OK);
    prompt('Take oxygen from the canister. It has 0.25 kg in it.', H - 10, 'Take oxygen from the canister. It has 0.25 kg in it.');
  } },
  '02-walk-warnings': { bg: 'deck', draw() {
    const ins = fpInstrument({ alt: '−2,236 m', trend: 'down', roll: 3.5, pitch: 1.5, state: 'caution' });
    warnings([
      { level: 'danger', text: 'You’re almost out of oxygen. Take a canister now.' },
      { level: 'caution', text: 'Crush depth is 264 m below you.' },
      { level: 'caution', text: 'Your suit battery is flat, so the heater is off.' },
    ], ins.y + ins.h + 8);
    catalogue('Warnings (18 px Medium); space: 608 px of text in a plate no wider than 640', 608, 18, 'medium', WARNINGS);
    catalogue('Use prompts (18 px Medium); space: 570 px of text after the 26 px glyph and 12 px gap', 570, 18, 'medium', PROMPTS);
    crosshair(false);
    vitals([
      { key: 'oxygen', label: 'Oxygen', frac: 0.08, value: '8%', longest: '100%', state: 'danger' },
      { key: 'warmth', label: 'Warmth', kind: 'temp', celsius: 13, value: '13 °C', longest: '−40 °C', state: 'caution' },
      { key: 'water', label: 'Water', frac: 0.64, value: '64%', longest: '100%', state: 'ok' },
      { key: 'battery', label: 'Battery', frac: 0, value: '0%', longest: '100%', state: 'danger' },
    ]);
  } },
  '03-build-wheel': { bg: 'deck', draw() {
    fpInstrument({ alt: '+7 m', trend: null, roll: 1.2, pitch: -0.4, state: 'ok' });
    wheel(3);
    vitals(VITALS_OK);
    buildHint('Push the right stick toward a piece, then let go of Y to pick it.', [], null, BUILD_STATUS_LONGEST);
  } },
  '04-build-place': { bg: 'deck', draw() {
    fpInstrument({ alt: '+7 m', trend: null, roll: 1.2, pitch: -0.4, state: 'ok' });
    crosshair(true);
    vitals(VITALS_OK);
    const hint = buildHint('Tee, turned 90°. The railing, cabin or canisters are in the way.', BUILD_LEGENDS, C.amber, BUILD_STATUS_LONGEST);
    catalogue('Build hint status (16 px Medium); space: the hint plate’s text width when no wider than 608 px', 608, 16, 'medium', BUILD_STATUS);
    prompt('Open the valve.', hint.y - 8, 'Close the valve.');
  } },
  '05-helm-sky': { bg: 'sky', draw() {
    const ins = helmInstrument({ alt: '+7.1 m', climb: '+0.00 m/s', target: '+7.1 m', roll: 0.6, pitch: 0.2, holdOn: true, state: 'ok',
      sentence: 'Altitude hold is on in normal mode and holding the target.' });
    helmCard(ins.y + ins.h + 8);
    catalogue('Altitude hold sentence (16 px Medium); space: the 548 px slot in the helm instrument', 548, 16, 'medium', HOLD_SENTENCES);
    vitals(VITALS_OK);
    helmSystems([
      { key: 'reactor', label: 'Reactor', frac: 0.8, value: '80%', longest: '100%', owner: 'auto', auto: true },
      { key: 'burner', label: 'Burner', frac: 0, value: '0%', longest: '100%', owner: 'auto', auto: true },
      { key: 'vent', label: 'Vent', frac: 0, value: '0%', longest: '100%', owner: 'auto', auto: true },
      { key: 'ballast', label: 'Ballast', value: 'Shut', longest: 'Dumping' },
      { key: 'oxygen', label: 'Burner oxygen', frac: 0.84, value: '168 kg', longest: '9,999 kg' },
    ]);
  } },
  '06-helm-dive': { bg: 'dive', draw() {
    const ins = helmInstrument({ alt: '−2,441.3 m', climb: '−0.08 m/s', target: '−2,300.0 m', roll: -2.4, pitch: 1.1, holdOn: true, state: 'danger',
      sentence: 'Altitude hold is on in economy mode and climbing to the target.' });
    warnings([
      { level: 'danger', text: 'Crush depth is 59 m below you. Climb now.' },
      { level: 'caution', text: 'The tow line is under heavy strain.' },
    ], ins.y + ins.h + 8);
    vitals([
      { key: 'oxygen', label: 'Oxygen', frac: 0.57, value: '57%', longest: '100%', state: 'ok' },
      { key: 'warmth', label: 'Warmth', kind: 'temp', celsius: 34, value: '34 °C', longest: '−40 °C', state: 'ok' },
      { key: 'water', label: 'Water', frac: 0.41, value: '41%', longest: '100%', state: 'ok' },
      { key: 'battery', label: 'Battery', frac: 0.55, value: '55%', longest: '100%', state: 'ok' },
    ]);
    helmSystems([
      { key: 'reactor', label: 'Reactor', frac: 1, value: '100%', longest: '100%', owner: 'auto', auto: true },
      { key: 'burner', label: 'Burner', frac: 0.65, value: '65%', longest: '100%', owner: 'you' },
      { key: 'vent', label: 'Vent', frac: 0, value: '0%', longest: '100%', owner: 'auto', auto: true },
      { key: 'ballast', label: 'Ballast', value: 'Shut', longest: 'Dumping' },
      { key: 'oxygen', label: 'Burner oxygen', frac: 0.21, value: '42 kg', longest: '9,999 kg', state: 'caution' },
      { key: 'tow', label: 'Tow line', frac: 0.82, value: '82%', longest: '100%', state: 'caution' },
    ]);
  } },
};
