// GASP sky set: separate layers for parallax, back to front. Every cloud layer is 512 wide and tiles sideways
// (its billows wrap round the left and right edges), so the game can scroll each at its own speed.
//   sky_back        32 x 480   deep gradient, tile sideways
//   sky_planet      1024 x 160 the gas giant's curve far below (one piece, not tiled)
//   cloud_far       512 x 192  small cool billows, far off
//   cloud_storm     512 x 256  the dark storm mass, rim-lit
//   sky_lightning   48 x 160   anim 4 frames: flicker, strike, fade, afterglow
//   cloud_mid       512 x 224  big billows, warm peach sunlit sides, cool mauve and teal shadows
//   sky_mist        512 x 48   a thin dithered band of haze
//   cloud_near      512 x 160  the big warm bank in front, flat-bottomed so it can sit at the screen's foot
// Light comes from the top left, as on the ship.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

sprite("sky_back", { w: 32, h: 480 }, (c) => {
  for (let y = 0; y < 480; y++) for (let x = 0; x < 32; x++) c.px(x, y, tone("NOpt", y / 480, x, y, 0.9))
})

// Billowing cloud layer: circles placed from a seed (wrapping at the edges), drawn back (high) to front (low), each lit
// as a ball so every billow shows. `base` flattens the underside; the last rows above it take the darkest step.
// The billows are merged into one height field (the highest ball wins at each pixel), so they read as one
// cloud mass with soft creases, not as separate bubbles. Light = the field's surface normal, mixed with height in the
// layer (tops catch the sun, the belly sinks into shadow).
function billows(c, w, h, { seed, count, rmin, rmax, top, base, ramp, bias = 0, squash = 0.8, crown = 0.5, towers = 5, soften = 4, rim = 0.25 }) {
  // Balls are grouped into towers: each a dome, big round heads on top, smaller lumps down its flanks.
  const balls = []
  for (let k = 0; k < towers; k++) {
    const tx = (k + hash(k, 5, seed) * 0.6) * (w / towers), half = (w / towers) * (0.6 + hash(k, 6, seed) * 0.5)
    const ttop = top + hash(k, 4, seed) * (base - top) * 0.45
    const n = Math.round(count / towers)
    for (let i = 0; i < n; i++) {
      const u = hash(i, 2, seed + k * 17) * 2 - 1, t = hash(i, 3, seed + k * 17)
      const domeY = ttop + (base - ttop) * u * u * 0.85                            // the dome's top edge at this x
      const r = (rmin + hash(i, 1, seed + k * 17) * (rmax - rmin)) * (1 - Math.abs(u) * 0.45) * (1 - t * 0.3)
      const cy = domeY + r * squash + t * Math.max(0, base - domeY - r * squash * 1.6)
      balls.push([tx + u * half, cy, r])
    }
  }
  const H = new Float32Array(w * h).fill(-1)
  for (const [cx0, cy, r] of balls) for (const cx of [cx0 - w, cx0, cx0 + w]) {
    const x0 = Math.max(0, Math.floor(cx - r)), x1 = Math.min(w - 1, Math.ceil(cx + r))
    for (let y = Math.max(0, Math.floor(cy - r * squash)); y <= Math.min(h - 1, base); y++) for (let x = x0; x <= x1; x++) {
      const nx = (x + 0.5 - cx) / r, ny = (y + 0.5 - cy) / (r * squash), d = nx * nx + ny * ny
      if (d > 1) continue
      const z = Math.sqrt(1 - d) * r + cy * 0.02                                   // lower balls sit a little in front
      if (z > H[y * w + x]) H[y * w + x] = z
    }
  }
  // Blur the height field (empty = 0) so the lumps melt into one soft mass; the silhouette keeps its billows.
  const B = new Float32Array(w * h), T = new Float32Array(w * h), R = soften
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let a = 0; for (let d = -R; d <= R; d++) a += Math.max(0, H[y * w + (((x + d) % w) + w) % w]); T[y * w + x] = a / (2 * R + 1) }
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let a = 0; for (let d = -R; d <= R; d++) { const yy = Math.max(0, Math.min(h - 1, y + d)); a += T[yy * w + x] } B[y * w + x] = H[y * w + x] < 0 ? -1 : a / (2 * R + 1) }
  const at = (x, y) => { x = ((x % w) + w) % w; return y < 0 || y >= h ? -1 : B[y * w + x] }
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const z = B[y * w + x]
    if (z < 0) continue
    const zl = at(x - 3, y), zr = at(x + 3, y), zu = at(x, y - 3), zd = at(x, y + 3)
    let gx = ((zr < 0 ? z - 2 : zr) - (zl < 0 ? z - 2 : zl)) / 6, gy = ((zd < 0 ? z - 2 : zd) - (zu < 0 ? z - 2 : zu)) / 6
    const m = Math.hypot(gx, gy, 1), nx = -gx / m, ny = -gy / m, nz = 1 / m
    const high = 1 - (y - top) / Math.max(1, base - top)
    let b = lit(nx, ny, nz) * (1 - crown) * 1.2 + high * crown + bias - 0.08
    if (at(x - 2, y - 2) < 0 || at(x - 1, y - 3) < 0 || at(x - 3, y - 1) < 0) b += rim                      // sunlit rim
    if (base - y < 3) b = Math.min(b, 0.1)                                          // flat, shadowed underside
    c.px(x, y, tone(ramp, b, x, y, 0.6))
  }
}
sprite("cloud_far", { w: 512, h: 192 }, (c) => billows(c, 512, 192, { seed: 11, count: 90, rmin: 8, rmax: 22, top: 80, base: 186, ramp: "OptTq", bias: -0.05, towers: 7 }))
sprite("cloud_storm", { w: 512, h: 256 }, (c) => billows(c, 512, 256, { seed: 23, count: 70, rmin: 20, rmax: 52, top: 6, base: 250, ramp: "NOQpTq", bias: -0.12, towers: 3, crown: 0.35 }))
sprite("cloud_mid", { w: 512, h: 224 }, (c) => billows(c, 512, 224, { seed: 37, count: 90, rmin: 12, rmax: 36, top: 30, base: 218, ramp: "QPGEFDH", bias: 0.02, towers: 4 }))
sprite("cloud_near", { w: 512, h: 160 }, (c) => billows(c, 512, 160, { seed: 53, count: 80, rmin: 14, rmax: 38, top: 24, base: 159, ramp: "PGEFDH", bias: 0.08, towers: 4 }))

sprite("sky_mist", { w: 512, h: 48 }, (c) => {
  for (let y = 0; y < 48; y++) for (let x = 0; x < 512; x++) {
    const wave = Math.sin((x / 512) * Math.PI * 2 * 3) * 5 + Math.sin((x / 512) * Math.PI * 2 * 7 + 1) * 2
    const d = 1 - Math.abs(y - 24 - wave) / 18                                // densest along the wavy middle
    if (d <= 0) continue
    if ((BAYER4[y % 4][x % 4] + 0.5) / 16 < d * 0.55) c.px(x, y, d > 0.75 ? "V" : "S")
  }
})

// Lightning: a jagged bolt with two branches. Frames: flicker, strike, fade, afterglow.
const bolt = []
{
  let x = 24, y = 0
  while (y < 158) { const nx = Math.round(x + (hash(y, 7, 3) - 0.5) * 10), ny = y + 6 + Math.round(hash(y, 8, 3) * 8); bolt.push([x, y, nx, Math.min(159, ny)]); x = Math.max(4, Math.min(44, nx)); y = ny }
}
const branches = [[bolt[4], 1], [bolt[9], -1]].map(([[, , bx, by], dir]) => {
  const segs = []; let x = bx, y = by
  for (let i = 0; i < 4; i++) { const nx = x + dir * (3 + Math.round(hash(i, 9, dir + 5) * 4)), ny = y + 5 + i; segs.push([x, y, nx, ny]); x = nx; y = ny }
  return segs
})
anim("sky_lightning", { w: 48, h: 160, frames: 4, fps: 12, loop: false }, (c) => {
  const f = c.frame
  if (f === 3) { for (const [x0, y0] of bolt.filter((_, i) => i % 3 === 0)) c.px(x0, y0, "L"); return }
  for (const [x0, y0, x1, y1] of bolt) {
    if (f === 1) c.line(x0 + 1, y0, x1 + 1, y1, "L")
    c.line(x0, y0, x1, y1, f === 1 ? "l" : "L")
  }
  if (f !== 0) for (const segs of branches) for (const [x0, y0, x1, y1] of segs) c.line(x0, y0, x1, y1, f === 1 ? "l" : "L")
})

// The gas giant far below: a huge curve with banded weather, lit from the left, a bright limb and a haze above it.
sprite("sky_planet", { w: 1024, h: 160 }, (c) => {
  const R = 2400, cx = 512, cy = 40 + R
  const bands = "tPGEGPtTPEtGP"
  for (let y = 0; y < 160; y++) for (let x = 0; x < 1024; x++) {
    const d = Math.hypot(x + 0.5 - cx, y + 0.5 - cy), depth = R - d
    if (depth < -6) continue
    if (depth < 0) { if ((BAYER4[y % 4][x % 4] + 0.5) / 16 < (6 + depth) / 12) c.px(x, y, "q"); continue }   // haze
    if (depth < 1.5) { c.px(x, y, "H"); continue }                                                           // limb
    const wave = Math.sin(x * 0.012 + depth * 0.05) * 4 + Math.sin(x * 0.031) * 1.5
    let k = bands[((Math.floor((depth + wave) / 9) % bands.length) + bands.length) % bands.length]
    const shadeR = x / 1024 + depth / 300                                                  // darker to the right and lower
    if (shadeR > 0.85) k = { E: "G", G: "P", P: "Q", t: "O", T: "t" }[k] || k
    if (shadeR > 1.1) k = { G: "P", P: "Q", Q: "N", O: "N", t: "O" }[k] || k
    c.px(x, y, k)
  }
})
}
