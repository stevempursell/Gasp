// Drawing and measuring helpers for the F12 HUD frames. Runs inside headless Chrome; build-frames.mjs inlines it.
// Every rect, font and colour drawn here is recorded in M, which the build script turns into the spec's tables.

const W = 1280, H = 800, CX = 640;

// Colour tokens. Arrays are [r, g, b, a]; strings are opaque.
const C = {
  text: '#F2EEE4',        // primary text and gauge fills
  text2: '#B9B3A7',       // captions and labels
  plate: [10, 12, 15, 0.72],
  amber: '#F5B841',       // caution
  dangerText: '#FF8C7F',  // danger text on a dark plate
  dangerFill: '#E5483B',  // danger bar fill
  redPlate: [178, 34, 26, 0.92], // danger sentence plate
  cyan: '#7FD3EA',        // controlled by altitude hold
  track: [255, 255, 255, 0.18],
  glyphFill: '#2A2D33',
  glyphEdge: [255, 255, 255, 0.55],
  dark: '#15120C',        // text on amber
  page: '#16181C',        // controls page background
};
const FAM = { regular: 'GaspRobotoR', medium: 'GaspRobotoM', bold: 'GaspRobotoB' };
const FACE = { regular: 'Roboto Regular', medium: 'Roboto Medium', bold: 'Roboto Bold' };
// Line box heights, px: ceil(size x 1.172), Roboto's ascent plus descent.
const LH = { 14: 17, 16: 19, 18: 22, 20: 24, 22: 26, 26: 31, 30: 36 };

const M = { frame: '', bg: '', plates: [], texts: [], shapes: [], catalogue: [] };

// Every sentence a piece of the HUD can show, measured against the width it may use.
function catalogue(group, space, size, weight, strings) {
  for (const s of strings) { const w = measureW(s, size, weight); M.catalogue.push({ group, str: s, size, weight, w, space, ok: w <= space }); }
}
let root;

function css(c) { return Array.isArray(c) ? `rgba(${c[0]},${c[1]},${c[2]},${c[3]})` : c; }
function hex(c) {
  if (!Array.isArray(c)) return c.toUpperCase();
  const h = c.slice(0, 3).map(v => v.toString(16).padStart(2, '0')).join('').toUpperCase();
  return `#${h} at ${Math.round(c[3] * 100)}%`;
}
function div(style, parent) {
  const d = document.createElement('div');
  d.style.position = 'absolute';
  Object.assign(d.style, style);
  (parent || root).appendChild(d);
  return d;
}
function measureW(str, size, weight) {
  const s = document.createElement('span');
  s.style.cssText = `position:absolute;visibility:hidden;white-space:pre;font-family:${FAM[weight]};font-size:${size}px;`;
  s.textContent = str;
  document.body.appendChild(s);
  const w = s.getBoundingClientRect().width;
  s.remove();
  return w;
}

// A plate: the dark backing behind HUD text. Records its rect for the tables.
function plate(id, x, y, w, h, o = {}) {
  const fill = o.fill || C.plate;
  const d = div({ left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px', background: css(fill),
    borderRadius: (o.radius ?? 6) + 'px', boxSizing: 'border-box' });
  if (o.border) d.style.border = `${o.border[0]}px solid ${css(o.border[1])}`;
  const p = { id, x, y, w, h, fill, radius: o.radius ?? 6, border: o.border, anchor: o.anchor || '', centred: !!o.centred,
    edgeCheck: o.edgeCheck !== false, note: o.note || '' };
  M.plates.push(p);
  return p;
}

// A text in a fixed slot. align 'left' | 'right' | 'center' within the slot. longest: the longest string the slot
// must hold in play. layers: fills under the text, bottom first (plates), for contrast.
function text(id, str, x, y, o) {
  const size = o.size, weight = o.weight || 'medium', color = o.color || C.text, lh = LH[size];
  const tw = measureW(str, size, weight);
  const longest = o.longest || str;
  const lw = measureW(longest, size, weight);
  const slotW = o.slotW ?? Math.ceil(Math.max(tw, lw));
  let tx = x;
  if (o.align === 'right') tx = x + slotW - tw;
  else if (o.align === 'center') tx = x + (slotW - tw) / 2;
  const s = div({ left: tx + 'px', top: y + 'px', height: lh + 'px', lineHeight: lh + 'px', whiteSpace: 'pre',
    fontFamily: FAM[weight], fontSize: size + 'px', color: css(color) });
  if (o.pulse) s.dataset.pulse = '1';
  s.textContent = str;
  const t = { id, str, longest, size, weight, color, x, y, slotW, h: lh, tx, tw, lw, align: o.align || 'left',
    plate: o.plate ? o.plate.id : '', layers: o.layers || (o.plate ? [o.plate.fill] : []), opaque: o.opaque || '',
    icon: !!o.icon, note: o.note || '' };
  M.texts.push(t);
  return t;
}

function shape(id, kind, x, y, w, h, color, note) {
  M.shapes.push({ id, kind, x, y, w, h, color, note: note || '' });
}

function bar(id, x, y, w, h, frac, fill, o = {}) {
  div({ left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px', background: css(C.track), borderRadius: h / 2 + 'px' });
  if (frac > 0) div({ left: x + 'px', top: y + 'px', width: Math.round(w * frac) + 'px', height: h + 'px', background: css(fill), borderRadius: h / 2 + 'px' });
  shape(id, 'bar', x, y, w, h, fill, o.note || `track ${hex(C.track)}, fill ${hex(fill)} from the left`);
}

// Button glyphs. kind: face (A B X Y), stick (L R), shoulder (LB RB LT RT), dpad (arm: up/down/left/right/updown),
// view, menu. Glyphs are icons: their letters are checked for gaps and contrast, not for the 16 px plate padding.
function glyph(id, kind, label, x, y, o = {}) {
  const sz = 26;
  const ns = 'http://www.w3.org/2000/svg';
  let w = kind === 'shoulder' ? 38 : sz;
  const svg = document.createElementNS(ns, 'svg');
  svg.setAttribute('width', w); svg.setAttribute('height', sz);
  svg.style.cssText = `position:absolute;left:${x}px;top:${y}px;overflow:visible`;
  const edge = css(C.glyphEdge);
  const add = (tag, attrs) => { const e = document.createElementNS(ns, tag); for (const k in attrs) e.setAttribute(k, attrs[k]); svg.appendChild(e); return e; };
  if (kind === 'face' || kind === 'stick') {
    add('circle', { cx: 13, cy: 13, r: 12.25, fill: C.glyphFill, stroke: edge, 'stroke-width': 1.5 });
    if (kind === 'stick') add('circle', { cx: 13, cy: 13, r: 8.5, fill: 'none', stroke: 'rgba(255,255,255,0.28)', 'stroke-width': 1 });
  } else if (kind === 'shoulder') {
    add('rect', { x: 0.75, y: 0.75, width: w - 1.5, height: sz - 1.5, rx: 7, fill: C.glyphFill, stroke: edge, 'stroke-width': 1.5 });
  } else if (kind === 'dpad') {
    const arms = { up: [9, 1, 8, 9], down: [9, 16, 8, 9], left: [1, 9, 9, 8], right: [16, 9, 9, 8] };
    const lit = o.arms || [];
    add('path', { d: 'M9 1h8v8h8v8h-8v8h-8v-8h-8v-8h8z', fill: C.glyphFill, stroke: edge, 'stroke-width': 1.5, 'stroke-linejoin': 'round' });
    for (const a of lit) { const r = arms[a]; add('rect', { x: r[0] + 1, y: r[1] + 1, width: r[2] - 2, height: r[3] - 2, fill: C.text, rx: 1 }); }
  } else if (kind === 'view' || kind === 'menu') {
    add('rect', { x: 0.75, y: 3.75, width: 24.5, height: 18.5, rx: 6, fill: C.glyphFill, stroke: edge, 'stroke-width': 1.5 });
    if (kind === 'view') { add('rect', { x: 6.5, y: 8, width: 8, height: 6, fill: 'none', stroke: C.text, 'stroke-width': 1.3 }); add('rect', { x: 10.5, y: 11.5, width: 8, height: 6, fill: C.glyphFill, stroke: C.text, 'stroke-width': 1.3 }); }
    else { for (const yy of [9, 13, 17]) add('rect', { x: 7, y: yy - 0.6, width: 12, height: 1.4, fill: C.text }); }
  }
  root.appendChild(svg);
  shape(id, 'glyph', x, y, w, sz, C.glyphFill, `${kind}${label ? ' ' + label : ''}; edge ${hex(C.glyphEdge)} 1.5 px`);
  if (label) {
    const size = 14, lw = measureW(label, size, 'bold');
    text(id + '.letter', label, x, y + (sz - LH[size]) / 2, { size, weight: 'bold', color: C.text, slotW: w, align: 'center', opaque: C.glyphFill, icon: true });
  }
  return w;
}

// A row of glyphs and texts laid out left to right. items: {glyph:[kind,label,opts]} | {text, size, weight, color}
// | {gap}. Returns the total width; with draw=false only measures.
function runWidth(items) {
  let w = 0;
  for (const it of items) {
    if (it.gap) w += it.gap;
    else if (it.glyph) w += it.glyph[0] === 'shoulder' ? 38 : 26;
    else w += Math.ceil(Math.max(measureW(it.text, it.size, it.weight || 'medium'), it.longest ? measureW(it.longest, it.size, it.weight || 'medium') : 0));
  }
  return w;
}
function drawRun(idBase, items, x, y, lh, pl) {
  let cx = x, n = 0;
  for (const it of items) {
    if (it.gap) { cx += it.gap; continue; }
    const id = `${idBase}.${n++}`;
    if (it.glyph) cx += glyph(id, it.glyph[0], it.glyph[1], cx, y + (lh - 26) / 2, it.glyph[2] || {});
    else { const t = text(id, it.text, cx, y, { size: it.size, weight: it.weight || 'medium', color: it.color || C.text, plate: pl, layers: it.layers, longest: it.longest });
      cx += Math.ceil(Math.max(t.tw, t.slotW)); }
  }
  return cx - x;
}

// A centred sentence plate: optional leading glyph, 16 px sides, 10 px top and bottom. Width rounds up to even so
// the plate centres on x = 640 exactly.
function sentencePlate(id, items, y, o = {}) {
  const size = o.size || 18, lh = LH[size];
  const inner = runWidth(items);
  let w = inner + 32; if (w % 2) w++;
  const h = lh + 20;
  const x = CX - w / 2;
  const pl = plate(id, x, y, w, h, { fill: o.fill, centred: true, anchor: o.anchor, border: o.border, note: o.note });
  if (o.stripe) { div({ left: x + 'px', top: y + 'px', width: '4px', height: h + 'px', background: o.stripe, borderRadius: '6px 0 0 6px' }); shape(id + '.stripe', 'stripe', x, y, 4, h, o.stripe, 'caution marker on the plate\'s left edge'); }
  drawRun(id, items, x + 16 + (w - 32 - inner) / 2, y + 10, lh, pl);
  return pl;
}

// --- Contrast -------------------------------------------------------------------------------------------------
function lum(r, g, b) {
  const f = v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
  return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b);
}
function parse(c) {
  if (Array.isArray(c)) return c;
  const h = c.replace('#', '');
  return [parseInt(h.slice(0, 2), 16), parseInt(h.slice(2, 4), 16), parseInt(h.slice(4, 6), 16), 1];
}
function over(top, under) { const a = top[3]; return [top[0] * a + under[0] * (1 - a), top[1] * a + under[1] * (1 - a), top[2] * a + under[2] * (1 - a)]; }
function ratio(a, b) { const la = lum(...a), lb = lum(...b); return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05); }

async function loadPixels(src) {
  const img = new Image(); img.src = src; await img.decode();
  const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
  const g = cv.getContext('2d'); g.drawImage(img, 0, 0, W, H);
  return g.getImageData(0, 0, W, H).data;
}
// Lowest contrast of the text over every 2nd pixel under its box, after compositing its layers.
function minContrast(t, px) {
  const fg = parse(t.color).slice(0, 3);
  if (t.opaque) return ratio(fg, parse(t.opaque).slice(0, 3));
  if (!px) return null;
  let worst = 99;
  const x0 = Math.max(0, Math.floor(t.tx)), x1 = Math.min(W, Math.ceil(t.tx + t.tw));
  const y0 = Math.max(0, Math.floor(t.y)), y1 = Math.min(H, Math.ceil(t.y + t.h));
  for (let y = y0; y < y1; y += 2) for (let x = x0; x < x1; x += 2) {
    const i = (y * W + x) * 4;
    let c = [px[i], px[i + 1], px[i + 2]];
    for (const l of t.layers) c = over(parse(l), c);
    const r = ratio(fg, c);
    if (r < worst) worst = r;
  }
  return worst;
}

// --- Checks -------------------------------------------------------------------------------------------------
function runChecks() {
  const plates = Object.fromEntries(M.plates.map(p => [p.id, p]));
  for (const t of M.texts) {
    t.fits = Math.max(t.tw, t.lw) <= t.slotW + 0.01;
    t.spare = t.slotW - Math.max(t.tw, t.lw);
    const p = plates[t.plate];
    if (p && !t.icon) {
      t.padL = t.x - p.x; t.padR = p.x + p.w - (t.x + t.slotW); t.padT = t.y - p.y; t.padB = p.y + p.h - (t.y + t.h);
      t.padOk = t.padL >= 16 && t.padR >= 16 && t.padT >= 10 && t.padB >= 10;
    } else { t.padOk = true; }
    // Nearest other text, measured between slots: side by side needs 12 px across, stacked needs 12 px down.
    let gap = Infinity, gapTo = '';
    for (const u of M.texts) {
      if (u === t) continue;
      const a = { l: t.x, r: t.x + t.slotW, t: t.y, b: t.y + t.h }, b = { l: u.x, r: u.x + u.slotW, t: u.y, b: u.y + u.h };
      const vOver = a.t < b.b && b.t < a.b, hOver = a.l < b.r && b.l < a.r;
      let g = Infinity;
      if (vOver && hOver) g = -1;
      else if (vOver) g = Math.max(b.l - a.r, a.l - b.r);
      else if (hOver) g = Math.max(b.t - a.b, a.t - b.b);
      if (g < gap) { gap = g; gapTo = u.id; }
    }
    t.gap = gap; t.gapTo = gapTo; t.gapOk = gap >= 12;
  }
  for (const p of M.plates) {
    p.edgeOk = !p.edgeCheck || (p.x >= 16 && p.x + p.w <= W - 16 && p.y >= 10 && p.y + p.h <= H - 10);
    p.centreX = p.x + p.w / 2;
    p.centreOk = !p.centred || Math.abs(p.centreX - CX) < 0.01;
    // Nearest other plate: at least 8 px apart, never overlapping.
    let gap = Infinity, gapTo = '';
    for (const q of M.plates) {
      if (q === p) continue;
      const hg = Math.max(q.x - (p.x + p.w), p.x - (q.x + q.w)), vg = Math.max(q.y - (p.y + p.h), p.y - (q.y + q.h));
      const g = hg < 0 && vg < 0 ? -1 : Math.max(hg, vg);
      if (g < gap) { gap = g; gapTo = q.id; }
    }
    p.gap = gap; p.gapTo = gapTo; p.gapOk = gap >= 8;
  }
}

async function finish(bgSrc, skySrc, diveSrc) {
  const [bg, sky, dive] = await Promise.all([bgSrc ? loadPixels(bgSrc) : null, loadPixels(skySrc), loadPixels(diveSrc)]);
  for (const t of M.texts) {
    t.cFrame = minContrast(t, bg); t.cSky = minContrast(t, sky); t.cDive = minContrast(t, dive);
    if (!bg && !t.opaque && !t.layers.length) t.cFrame = ratio(parse(t.color).slice(0, 3), parse(C.page).slice(0, 3));
  }
  runChecks();
  const out = document.getElementById('measure');
  out.textContent = JSON.stringify(M);
}
