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
// Cumulus built like cauliflower: each tower is a few big body balls, and every ball sprouts smaller billows round
// its upper edge, two levels down, so a mass reads as many billows, not one blob. Each billow is lit on its own: a crisp
// sunlit rim on the top-left edge, mid tones inside, a darker crease where it sits on the ball behind. Height in the
// layer warms the tops and cools the belly, and the underside dithers away into nothing (mist) instead of a flat base.
function billows(c, w, h, { seed, towers, rmin, rmax, top, base, ramp, bias = 0, squash = 0.82, fade = 28, spread = 1 }) {
  const balls = []
  const sprout = (cx, cy, r, lvl, sd) => {
    balls.push([cx, cy, r, lvl])
    if (lvl >= 2 || r < (lvl === 1 ? 14 : 9)) return
    const n = 3 + Math.floor(hash(sd, 1, seed) * 3) + (lvl === 0 ? 2 : 0)
    for (let i = 0; i < n; i++) {
      const a = Math.PI * (1.05 + 0.9 * (i + 0.2 + hash(sd, i + 2, seed) * 0.6) / n)          // round the upper half
      const rr = r * (0.42 + hash(sd, i + 9, seed) * 0.26)
      const d = r * (0.78 + hash(sd, i + 19, seed) * 0.12)
      sprout(cx + Math.cos(a) * d, cy + Math.sin(a) * d * squash, rr, lvl + 1, sd * 7 + i + 1)
    }
  }
  for (let k = 0; k < towers; k++) {
    const tx = (k + 0.15 + hash(k, 5, seed) * 0.7) * (w / towers)
    const big = rmin + hash(k, 6, seed) * (rmax - rmin)                                     // towers vary a lot in size
    const ty = top + big * squash + hash(k, 4, seed) * Math.max(0, (base - top) * 0.55 - big)
    const parts = 2 + Math.floor(hash(k, 7, seed) * 3)
    for (let p = 0; p < parts; p++) {
      const u = parts === 1 ? 0 : p / (parts - 1) - 0.5
      const r = big * (1 - Math.abs(u) * 0.55) * (0.85 + hash(k, p + 30, seed) * 0.3)
      sprout(tx + u * big * 1.9 * spread, ty + Math.abs(u) * big * 0.7, r, 0, k * 31 + p + 1)
    }
    // a wide, low skirt under each tower so the mass has a body below its heads
    for (let p = 0; p < 4; p++) balls.push([tx + (p - 1.5) * big * 0.8 * spread + (hash(k, p + 40, seed) - 0.5) * big * 0.4, ty + big * (0.7 + hash(k, p + 50, seed) * 0.3), big * (0.6 + hash(k, p + 60, seed) * 0.3), -1])
  }
  // paint back to front: big body balls first, small billows on top
  balls.sort((p, q) => p[3] - q[3] || p[1] - q[1])
  const MAXR = Math.max(...balls.map((b) => b[2]))
  for (const [cx0, cy, r, lvl] of balls) for (const cx of [cx0 - w, cx0, cx0 + w]) {
    if (cx + r < 0 || cx - r > w) continue
    for (let y = Math.max(0, Math.floor(cy - r * squash)); y <= Math.min(h - 1, Math.ceil(cy + r * squash)); y++) {
      for (let x = Math.max(0, Math.floor(cx - r)); x <= Math.min(w - 1, Math.ceil(cx + r)); x++) {
        const nx = (x + 0.5 - cx) / r, ny = (y + 0.5 - cy) / (r * squash), d2 = nx * nx + ny * ny
        if (d2 > 1) continue
        const under = (y - (base - fade)) / fade                                            // 0..1 through the fading belly
        const soft = lvl <= 0 ? Math.max(0, (ny - 0.05) / 0.95) * 1.1 : 0                    // body balls melt away underneath
        if ((under > 0 || soft > 0) && (BAYER4[y % 4][x % 4] + 0.5) / 16 < Math.max(under, soft)) continue
        const d = Math.sqrt(d2), nz = Math.sqrt(1 - d2)
        const toward = -(nx * 0.62 + ny * 0.78) / Math.max(0.001, d)                        // facing the top-left light
        const high = 1 - (y - top) / Math.max(1, base - top)
        let b = 0.32 + high * 0.38 + lit(nx, ny, nz) * 0.25 + bias - (lvl === 0 ? 0.06 : 0)
        if (lvl >= 0 && d > 0.8 && toward > 0.25) b += 0.22 + (d - 0.8) * 0.8                          // crisp sunlit rim
        if (lvl > 0 && d > 0.72 && toward < -0.35) b -= 0.14                                // crease where a billow sits on the mass
        if (lvl <= 0) b -= Math.max(0, ny) * 0.25 + (lvl < 0 ? 0.12 : 0)                                          // the body darkens towards its belly
        if (under > -0.4) b -= (under + 0.4) * 0.35                                         // the belly darkens as it fades
        c.px(x, y, tone(ramp, b, x, y, 0.45))
      }
    }
  }
}
sprite("cloud_far", { w: 512, h: 192 }, (c) => billows(c, 512, 192, { seed: 11, towers: 9, rmin: 10, rmax: 22, top: 70, base: 190, ramp: "OptTq", bias: -0.08, fade: 30 }))
sprite("cloud_storm", { w: 512, h: 256 }, (c) => billows(c, 512, 256, { seed: 23, towers: 3, rmin: 34, rmax: 52, top: 8, base: 254, ramp: "NOQpTq", bias: -0.16, fade: 50, spread: 1.2 }))
sprite("cloud_mid", { w: 512, h: 224 }, (c) => billows(c, 512, 224, { seed: 37, towers: 5, rmin: 16, rmax: 38, top: 24, base: 222, ramp: "QPGEFDH", bias: 0.0, fade: 40 }))
sprite("cloud_near", { w: 512, h: 160 }, (c) => billows(c, 512, 160, { seed: 53, towers: 5, rmin: 18, rmax: 34, top: 16, base: 159, ramp: "PGEFDH", bias: 0.06, fade: 26 }))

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
