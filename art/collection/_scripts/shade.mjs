import { Canvas } from './lib.mjs';
// Shade a single-colour mask with a ramp [dark2, dark1, mid, light], light from top-left.
// ramp: array from darkest to lightest. opts.lx, ly light dir (default -1,-1).
export function shadeMask(mask, ramp, opts = {}) {
  const lx = opts.lx ?? -1, ly = opts.ly ?? -1; const out = new Canvas(mask.w, mask.h);
  const hiDepth = opts.hi ?? 1, shDepth = opts.sh ?? 1, sh2 = opts.sh2 ?? 2;
  const run = (x, y, dx, dy, cap) => { let n = 0; while (n < cap && mask.get(x + dx * (n + 1), y + dy * (n + 1))) n++; return n; };
  for (let y = 0; y < mask.h; y++) for (let x = 0; x < mask.w; x++) { if (!mask.get(x, y)) continue;
    const toL = run(x, y, lx, ly, 6), toD = run(x, y, -lx, -ly, 6);
    // also straight down/right edge for cylinders
    let idx = ramp.length - 2; // mid
    if (toL < hiDepth) idx = ramp.length - 1;
    if (toD < shDepth) idx = 0; else if (toD < sh2 && ramp.length > 3) idx = 1;
    out.set(x, y, ramp[idx]); }
  return out;
}
export function mask(w, h, fn) { const m = new Canvas(w, h); fn(m); return m; }
