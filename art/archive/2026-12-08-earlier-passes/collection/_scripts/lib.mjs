// Tiny pixel canvas + PNG writer + GASP shared palette.
import zlib from 'node:zlib';
import fs from 'node:fs';

// ---- Shared palette (named) ----
export const PAL = {
  ink: '#1a1420',          // outline / darkest
  // wood (warm brown)
  wood0: '#2e1d17', wood1: '#4a2c1f', wood2: '#6b4027', wood3: '#8f5a32', wood4: '#b57a43', wood5: '#d49c5e',
  // wood, cold (unlit room)
  cwood1: '#2a2226', cwood2: '#3c3036', cwood3: '#52434a', cwood4: '#6a585c',
  // iron (cool grey)
  iron0: '#22252e', iron1: '#363a46', iron2: '#50566a', iron3: '#747c8f', iron4: '#a0a8b8',
  // copper
  cop0: '#4f2318', cop1: '#7e3a22', cop2: '#b0582e', cop3: '#d97f45', cop4: '#f0aa6e',
  // brass
  brs0: '#5c4316', brs1: '#8f6b22', brs2: '#c49a34', brs3: '#e8c55a', brs4: '#fbe9a0',
  // canvas / cloth cream
  cvs0: '#8a7a62', cvs1: '#b8a684', cvs2: '#ded0ae', cvs3: '#f4ead2',
  // red (scarf, warning)
  red0: '#5a1c1c', red1: '#8e2a24', red2: '#c2412f', red3: '#e06a4a',
  // skin
  skn0: '#6e3d2c', skn1: '#a8644a', skn2: '#d8936c', skn3: '#f0bd94',
  // hair auburn
  hair0: '#4a1f14', hair1: '#7a3420', hair2: '#a5502b',
  // trousers (dark slate)
  trs0: '#24222c', trs1: '#3a3644', trs2: '#55505e',
  // lamp glow
  glow0: '#ff9a3c', glow1: '#ffcf6b', glow2: '#fff2b8',
  // usable marker (teal enamel)
  use0: '#0f3f45', use1: '#12737a', use2: '#22b5b0', use3: '#6ef0d8', use4: '#c8fff2',
  // sky (test background only)
  sky0: '#24304f', sky1: '#3a5680', sky2: '#5b86b5', sky3: '#8fb7d9', sky4: '#c9e0ef',
  // warning yellow (snapped railing stripe)
  warn: '#f2c230',
  // glass
  gls: '#8fb7d9',
  white: '#fff8ea',
};

export class Canvas {
  constructor(w, h) { this.w = w; this.h = h; this.px = new Array(w * h).fill(null); }
  get(x, y) { return (x < 0 || y < 0 || x >= this.w || y >= this.h) ? null : this.px[y * this.w + x]; }
  set(x, y, c) { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x >= this.w || y >= this.h) return; this.px[y * this.w + x] = c; }
  rect(x, y, w, h, c) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) this.set(x + i, y + j, c); }
  hline(x0, x1, y, c) { for (let x = Math.min(x0, x1); x <= Math.max(x0, x1); x++) this.set(x, y, c); }
  vline(x, y0, y1, c) { for (let y = Math.min(y0, y1); y <= Math.max(y0, y1); y++) this.set(x, y, c); }
  line(x0, y0, x1, y1, c) { x0 = Math.round(x0); y0 = Math.round(y0); x1 = Math.round(x1); y1 = Math.round(y1);
    const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1; let e = dx + dy;
    for (;;) { this.set(x0, y0, c); if (x0 === x1 && y0 === y1) break; const e2 = 2 * e; if (e2 >= dy) { e += dy; x0 += sx; } if (e2 <= dx) { e += dx; y0 += sy; } } }
  disc(cx, cy, r, c) { for (let y = Math.floor(cy - r); y <= Math.ceil(cy + r); y++) for (let x = Math.floor(cx - r); x <= Math.ceil(cx + r); x++) if ((x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.01) this.set(x, y, c); }
  thick(x0, y0, x1, y1, r, c) { const n = Math.max(1, Math.ceil(Math.hypot(x1 - x0, y1 - y0) * 2)); for (let i = 0; i <= n; i++) { const t = i / n; this.disc(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r, c); } }
  ellipse(cx, cy, rx, ry, c) { for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) if (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0) this.set(x, y, c); }
  // outline every transparent pixel that touches an opaque one (4-neighbour) with colour c
  outline(c, diag = false) { const add = []; for (let y = 0; y < this.h; y++) for (let x = 0; x < this.w; x++) { if (this.get(x, y)) continue;
      const n = [[1,0],[-1,0],[0,1],[0,-1]].concat(diag ? [[1,1],[1,-1],[-1,1],[-1,-1]] : []);
      if (n.some(([dx, dy]) => this.get(x + dx, y + dy) && this.get(x + dx, y + dy) !== c)) add.push([x, y]); }
    for (const [x, y] of add) this.set(x, y, c); }
  // recolour opaque pixels on the silhouette edge (inside outline)
  inline(c) { const add = []; for (let y = 0; y < this.h; y++) for (let x = 0; x < this.w; x++) { if (!this.get(x, y)) continue;
      if ([[1,0],[-1,0],[0,1],[0,-1]].some(([dx, dy]) => !this.get(x + dx, y + dy))) add.push([x, y]); } for (const [x, y] of add) this.set(x, y, c); }
  replace(a, b) { for (let i = 0; i < this.px.length; i++) if (this.px[i] === a) this.px[i] = b; }
  map(fn) { for (let i = 0; i < this.px.length; i++) if (this.px[i]) this.px[i] = fn(this.px[i], i % this.w, Math.floor(i / this.w)); }
  draw(src, ox = 0, oy = 0, flip = false) { for (let y = 0; y < src.h; y++) for (let x = 0; x < src.w; x++) { const c = src.get(x, y); if (c) this.set(ox + (flip ? src.w - 1 - x : x), oy + y, c); } }
  clone() { const c = new Canvas(this.w, this.h); c.px = this.px.slice(); return c; }
  crop(x, y, w, h) { const c = new Canvas(w, h); for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) c.px[j * w + i] = this.get(x + i, y + j); return c; }
  scaled(k) { const c = new Canvas(this.w * k, this.h * k); for (let y = 0; y < c.h; y++) for (let x = 0; x < c.w; x++) c.px[y * c.w + x] = this.px[Math.floor(y / k) * this.w + Math.floor(x / k)]; return c; }
  points() { const out = []; for (let y = 0; y < this.h; y++) for (let x = 0; x < this.w; x++) { const c = this.get(x, y); if (c) out.push({ x, y, color: c }); } return out; }
  empty() { return this.px.every(p => !p); }
}

export function stack(w, h, layers) { const c = new Canvas(w, h); for (const l of layers) if (l) c.draw(l); return c; }

const crcT = (() => { const t = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function crc(b) { let c = 0xffffffff; for (const x of b) c = crcT[(c ^ x) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
function chunk(type, data) { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const cr = Buffer.alloc(4); cr.writeUInt32BE(crc(td)); return Buffer.concat([len, td, cr]); }
export function savePNG(cv, path, scale = 1, bg = null) {
  const c = scale > 1 ? cv.scaled(scale) : cv; const raw = Buffer.alloc((c.w * 4 + 1) * c.h);
  for (let y = 0; y < c.h; y++) { raw[y * (c.w * 4 + 1)] = 0; for (let x = 0; x < c.w; x++) { let col = c.get(x, y) || bg; const o = y * (c.w * 4 + 1) + 1 + x * 4;
      if (col) { raw[o] = parseInt(col.slice(1, 3), 16); raw[o + 1] = parseInt(col.slice(3, 5), 16); raw[o + 2] = parseInt(col.slice(5, 7), 16); raw[o + 3] = 255; } } }
  const ih = Buffer.alloc(13); ih.writeUInt32BE(c.w, 0); ih.writeUInt32BE(c.h, 4); ih[8] = 8; ih[9] = 6;
  fs.writeFileSync(path, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
}
