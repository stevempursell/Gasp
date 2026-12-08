// Shrink a region of Steve's concept art (converted to PNG) by area-averaging, so its figure is about 48 px tall,
// for side-by-side comparison only. Not game art.
import { Canvas } from './lib.mjs';
import { loadPNG } from './up.mjs';
export function shrink(png, x0, y0, w0, h0, s) {
  const src = typeof png === 'string' ? loadPNG(png) : png; const W = Math.floor(w0 * s), H = Math.floor(h0 * s); const out = new Canvas(W, H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { let r = 0, g = 0, b = 0, n = 0;
    for (let sy = Math.floor(y0 + y / s); sy < Math.floor(y0 + (y + 1) / s); sy++) for (let sx = Math.floor(x0 + x / s); sx < Math.floor(x0 + (x + 1) / s); sx++) {
      const c = src.get(sx, sy); if (!c) continue; r += parseInt(c.slice(1, 3), 16); g += parseInt(c.slice(3, 5), 16); b += parseInt(c.slice(5, 7), 16); n++; }
    if (n) out.set(x, y, '#' + [r, g, b].map(v => Math.round(v / n).toString(16).padStart(2, '0')).join('')); }
  return out;
}
export const CONCEPT_SCALE = 48 / 89; // the concept figure is about 89 px tall in the 1408 px picture
