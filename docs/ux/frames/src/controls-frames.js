// Controller layout pages: one each for walking, building and the helm. Runs after hud-lib.js and hud-frames.js.

// Controller drawing, 600 wide, centred on x = 640. Anchor points are where each leader line ends.
const PAD = {
  LT: [415, 206], LB: [415, 223], RT: [865, 206], RB: [865, 223],
  Lstick: [420, 300], Rstick: [850, 398], View: [455, 250], Menu: [825, 250],
  Dup: [380, 368], Ddown: [380, 402], Dleft: [363, 385], Dright: [397, 385], Dupdown: [380, 368],
  Y: [895, 306], X: [871, 330], B: [919, 330], A: [895, 354],
};

function drawController(capture, lit) {
  const ns = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('width', W); svg.setAttribute('height', H);
  svg.style.cssText = 'position:absolute;left:0;top:0';
  const add = (tag, a, parent) => { const e = document.createElementNS(ns, tag); for (const k in a) e.setAttribute(k, a[k]); (parent || svg).appendChild(e); return e; };
  const on = k => lit.includes(k);
  const body = '#2B2F36', edge = '#4A505A', dim = '#23262C', live = '#3A3F48', liveEdge = '#C9C4B8';
  // Shoulders sit behind the body's top edge.
  const sh = (x, y, w, h, k) => add('rect', { x, y, width: w, height: h, rx: 7, fill: on(k) ? live : dim, stroke: on(k) ? liveEdge : edge, 'stroke-width': 1.5 });
  sh(372, 196, 86, 22, 'LT'); sh(822, 196, 86, 22, 'RT'); sh(360, 214, 110, 22, 'LB'); sh(810, 214, 110, 22, 'RB');
  add('path', { d: 'M400 230 H880 A60 60 0 0 1 940 290 V460 A70 70 0 0 1 820 510 L790 488 H490 L460 510 A70 70 0 0 1 340 460 V290 A60 60 0 0 1 400 230 Z',
    fill: body, stroke: edge, 'stroke-width': 2 });
  // Screen, showing the mode's capture.
  add('rect', { x: 474, y: 256, width: 332, height: 212, rx: 6, fill: '#0B0C0E' });
  const img = add('image', { x: 480, y: 262, width: 320, height: 200, preserveAspectRatio: 'none' });
  img.setAttributeNS('http://www.w3.org/1999/xlink', 'href', capture);
  img.setAttribute('href', capture);
  // Sticks.
  for (const [k, [x, y]] of [['Lstick', PAD.Lstick], ['Rstick', PAD.Rstick]]) {
    add('circle', { cx: x, cy: y, r: 30, fill: dim, stroke: edge, 'stroke-width': 1.5 });
    add('circle', { cx: x, cy: y, r: 22, fill: on(k) ? live : '#30343B', stroke: on(k) ? liveEdge : edge, 'stroke-width': 1.5 });
  }
  // D-pad.
  const dl = { up: [371, 358, 18, 20], down: [371, 392, 18, 20], left: [353, 376, 20, 18], right: [389, 376, 20, 18] };
  add('rect', { x: 371, y: 376, width: 18, height: 18, fill: dim });
  for (const [a, r] of Object.entries(dl)) {
    const k = 'D' + a, lt = on(k) || (on('Dupdown') && (a === 'up' || a === 'down'));
    add('rect', { x: r[0], y: r[1], width: r[2], height: r[3], rx: 3, fill: lt ? live : dim, stroke: lt ? liveEdge : edge, 'stroke-width': 1.5 });
  }
  // Trackpads (not used yet).
  add('rect', { x: 393, y: 420, width: 64, height: 64, rx: 12, fill: dim, stroke: edge, 'stroke-width': 1.5 });
  add('rect', { x: 823, y: 420, width: 64, height: 64, rx: 12, fill: dim, stroke: edge, 'stroke-width': 1.5 });
  // View and Menu.
  for (const k of ['View', 'Menu']) { const [x, y] = PAD[k]; add('rect', { x: x - 11, y: y - 7, width: 22, height: 14, rx: 7, fill: on(k) ? live : dim, stroke: on(k) ? liveEdge : edge, 'stroke-width': 1.5 }); }
  // Face buttons.
  for (const k of ['Y', 'X', 'B', 'A']) {
    const [x, y] = PAD[k];
    add('circle', { cx: x, cy: y, r: 11, fill: on(k) ? live : dim, stroke: on(k) ? liveEdge : edge, 'stroke-width': 1.5 });
    const t = add('text', { x, y: y + 4.5, 'text-anchor': 'middle', 'font-family': FAM.bold, 'font-size': 13, fill: on(k) ? C.text : '#6B707A' });
    t.textContent = k;
  }
  root.appendChild(svg);
  shape('controller', 'drawing', 340, 196, 600, 314, body, `body ${body}, edge ${edge}; bound controls ${live} with ${liveEdge} edges, unbound ${dim}; screen 320 x 200 at (480, 262) shows the ${M.bg || 'mode'} capture`);
  return svg;
}

// Callouts. side 'L': text right-aligned, then the glyph at x 316; side 'R': glyph at x 964, then text.
function callouts(list, svg) {
  const ns = 'http://www.w3.org/2000/svg';
  const lh = LH[16];
  for (const c of list) {
    const gw = c.g[0] === 'shoulder' ? 38 : 26;
    const gy = c.y + (lh - 26) / 2;
    let gx, tx, slot, lineFrom;
    if (c.side === 'L') { gx = 316 - gw; slot = gx - 12 - 16; tx = 16; lineFrom = [316 + 4, c.y + lh / 2]; }
    else { gx = 964; tx = 964 + gw + 12; slot = 1264 - tx; lineFrom = [964 - 4, c.y + lh / 2]; }
    glyph(`${c.id}.glyph`, c.g[0], c.g[1], gx, gy, c.g[2] || {});
    text(`${c.id}.label`, c.text, tx, c.y, { size: 16, weight: 'medium', color: c.isNew ? C.amber : C.text, slotW: slot, align: c.side === 'L' ? 'right' : 'left', opaque: C.page });
    if (['Y', 'X', 'B', 'A'].includes(c.to)) continue; // the label's own glyph names a face button
    const [px, py] = PAD[c.to];
    const elbowX = c.side === 'L' ? 332 : 948;
    const line = document.createElementNS(ns, 'polyline');
    line.setAttribute('points', `${lineFrom[0]},${lineFrom[1]} ${elbowX},${lineFrom[1]} ${px},${py}`);
    line.setAttribute('fill', 'none'); line.setAttribute('stroke', c.isNew ? C.amber : '#8A8F98'); line.setAttribute('stroke-width', '1.5');
    svg.appendChild(line);
    const dot = document.createElementNS(ns, 'circle');
    dot.setAttribute('cx', px); dot.setAttribute('cy', py); dot.setAttribute('r', 3); dot.setAttribute('fill', c.isNew ? C.amber : C.text);
    svg.appendChild(dot);
  }
}

function controlsPage(title, sub, capture, list, notes) {
  text('title', title, 16, 16, { size: 26, weight: 'bold', opaque: C.page });
  text('subtitle', sub, 16, 16 + LH[26] + 12, { size: 16, weight: 'medium', color: C.text2, opaque: C.page });
  const svg = drawController(capture, list.map(c => c.to));
  callouts(list, svg);
  const lh = LH[16], h = 20 + notes.length * lh + (notes.length - 1) * 12;
  const y = H - 10 - h;
  const pl = plate('notes', 16, y, W - 32, h, { fill: [255, 255, 255, 0.05], anchor: 'bottom, full width less 16 px sides' });
  notes.forEach((n, i) => text(`note.${i + 1}`, n, 32, y + 10 + i * (lh + 12), { size: 16, weight: 'medium', color: C.text2, slotW: W - 64, plate: pl, layers: [[255, 255, 255, 0.05]], opaque: '#212328' }));
}

Object.assign(FRAMES, {
  'controls-walk': { bg: '', draw() {
    M.bg = 'deck';
    controlsPage('Controls on foot', 'Walking the deck, using things and opening the build wheel.', CAPS.deck, [
      { id: 'view', side: 'L', y: 236, to: 'View', g: ['view', ''], text: 'Hold to see the controls', isNew: true },
      { id: 'lstick', side: 'L', y: 300, to: 'Lstick', g: ['stick', 'L'], text: 'Move' },
      { id: 'y', side: 'R', y: 172, to: 'Y', g: ['face', 'Y'], text: 'Hold to open the build wheel' },
      { id: 'x', side: 'R', y: 236, to: 'X', g: ['face', 'X'], text: 'Use what you’re looking at' },
      { id: 'b', side: 'R', y: 300, to: 'B', g: ['face', 'B'], text: 'Crouch' },
      { id: 'a', side: 'R', y: 364, to: 'A', g: ['face', 'A'], text: 'Jump' },
      { id: 'rstick', side: 'R', y: 428, to: 'Rstick', g: ['stick', 'R'], text: 'Look around' },
    ], [
      'X uses whatever is under the crosshair: a valve first, then an oxygen canister, then the helm seat.',
      'Hold View (new, in amber) to see this page in the game. Everything else matches today’s build.',
      'The trackpads, back grip buttons and Menu aren’t used yet. Menu will pause the game later.',
    ]);
  } },
  'controls-build': { bg: '', draw() {
    M.bg = 'deck';
    controlsPage('Controls while building', 'With the build tool out: place, remove and turn pieces.', CAPS.deck, [
      { id: 'lt', side: 'L', y: 160, to: 'LT', g: ['shoulder', 'LT'], text: 'Remove the piece you’re looking at' },
      { id: 'lb', side: 'L', y: 204, to: 'LB', g: ['shoulder', 'LB'], text: 'Turn the piece left' },
      { id: 'view', side: 'L', y: 248, to: 'View', g: ['view', ''], text: 'Hold to see the controls', isNew: true },
      { id: 'lstick', side: 'L', y: 300, to: 'Lstick', g: ['stick', 'L'], text: 'Move' },
      { id: 'ddown', side: 'L', y: 404, to: 'Ddown', g: ['dpad', '', { arms: ['down'] }], text: 'Put the build tool away' },
      { id: 'rt', side: 'R', y: 160, to: 'RT', g: ['shoulder', 'RT'], text: 'Place the piece' },
      { id: 'rb', side: 'R', y: 204, to: 'RB', g: ['shoulder', 'RB'], text: 'Turn the piece right' },
      { id: 'y', side: 'R', y: 248, to: 'Y', g: ['face', 'Y'], text: 'Hold for the wheel, let go to pick' },
      { id: 'x', side: 'R', y: 292, to: 'X', g: ['face', 'X'], text: 'Open or close a valve' },
      { id: 'b', side: 'R', y: 336, to: 'B', g: ['face', 'B'], text: 'Crouch' },
      { id: 'a', side: 'R', y: 380, to: 'A', g: ['face', 'A'], text: 'Jump' },
      { id: 'rstick', side: 'R', y: 424, to: 'Rstick', g: ['stick', 'R'], text: 'Look, or pick on the wheel' },
    ], [
      'While Y is held the right stick picks a piece instead of looking. Letting go of Y takes that piece.',
      'Hold View (new, in amber) to see this page in the game. Everything else matches today’s build.',
    ]);
  } },
  'controls-helm': { bg: '', draw() {
    M.bg = 'sky';
    controlsPage('Controls at the helm', 'Seated, with the camera outside the rig.', CAPS.sky, [
      { id: 'lt', side: 'L', y: 160, to: 'LT', g: ['shoulder', 'LT'], text: 'Open the vent, more as you pull' },
      { id: 'lb', side: 'L', y: 204, to: 'LB', g: ['shoulder', 'LB'], text: 'Dump ballast while held' },
      { id: 'view', side: 'L', y: 248, to: 'View', g: ['view', ''], text: 'Hold to see the controls', isNew: true },
      { id: 'lstick', side: 'L', y: 300, to: 'Lstick', g: ['stick', 'L'], text: 'Raise or lower the hold target' },
      { id: 'dpad', side: 'L', y: 372, to: 'Dupdown', g: ['dpad', '', { arms: ['up', 'down'] }], text: 'Turn the reactor up or down' },
      { id: 'rt', side: 'R', y: 160, to: 'RT', g: ['shoulder', 'RT'], text: 'Burn, harder as you pull' },
      { id: 'rb', side: 'R', y: 204, to: 'RB', g: ['shoulder', 'RB'], text: 'Zoom the camera' },
      { id: 'y', side: 'R', y: 248, to: 'Y', g: ['face', 'Y'], text: 'Turn altitude hold on or off' },
      { id: 'x', side: 'R', y: 292, to: 'X', g: ['face', 'X'], text: 'Switch the hold mode' },
      { id: 'b', side: 'R', y: 336, to: 'B', g: ['face', 'B'], text: 'Stand up' },
      { id: 'rstick', side: 'R', y: 404, to: 'Rstick', g: ['stick', 'R'], text: 'Look around the rig' },
    ], [
      'Touching the reactor, burner or vent takes that one control back from altitude hold until you let go.',
      'Hold View (new, in amber) to see this page in the game. Everything else matches today’s build.',
    ]);
  } },
});
