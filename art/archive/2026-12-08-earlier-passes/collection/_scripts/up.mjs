// upscale a png by k for viewing (nearest), with bg
import zlib from 'node:zlib'; import fs from 'node:fs';
import { Canvas, savePNG } from './lib.mjs';
export function loadPNG(p) { const b = fs.readFileSync(p); let o = 8, w, h, ct, idat = [];
  while (o < b.length) { const len = b.readUInt32BE(o), t = b.toString('ascii', o + 4, o + 8), d = b.slice(o + 8, o + 8 + len);
    if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); ct = d[9]; } if (t === 'IDAT') idat.push(d); o += 12 + len; }
  const raw = zlib.inflateSync(Buffer.concat(idat)); const bpp = ct === 6 ? 4 : 3; const stride = w * bpp; const out = Buffer.alloc(h * stride); let prev = Buffer.alloc(stride);
  for (let y = 0; y < h; y++) { const f = raw[y * (stride + 1)]; const line = raw.slice(y * (stride + 1) + 1, (y + 1) * (stride + 1)); const cur = Buffer.alloc(stride);
    for (let i = 0; i < stride; i++) { const a = i >= bpp ? cur[i - bpp] : 0, bb = prev[i], c = i >= bpp ? prev[i - bpp] : 0; let v = line[i];
      if (f === 1) v += a; else if (f === 2) v += bb; else if (f === 3) v += (a + bb) >> 1; else if (f === 4) { const p = a + bb - c, pa = Math.abs(p - a), pb = Math.abs(p - bb), pc = Math.abs(p - c); v += (pa <= pb && pa <= pc) ? a : pb <= pc ? bb : c; } cur[i] = v & 255; }
    cur.copy(out, y * stride); prev = cur; }
  const cv = new Canvas(w, h); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = y * stride + x * bpp; if (bpp === 4 && out[i + 3] < 128) continue; cv.set(x, y, '#' + [out[i], out[i + 1], out[i + 2]].map(v => v.toString(16).padStart(2, '0')).join('')); } return cv; }
if ((process.argv[1] || '').endsWith('up.mjs')) savePNG(loadPNG(process.argv[2]), process.argv[3], +process.argv[4] || 6, process.argv[5] || '#2a2f45');
