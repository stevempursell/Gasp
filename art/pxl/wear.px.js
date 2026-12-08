// GASP wear kit: stamps laid over hull, walls and decks to make the ship look patched and lived-in.
// All are separate sprites so the game (or a scene) can scatter them. Light from the top left.
//   plate_riveted_a 32 x 16, plate_riveted_b 16 x 16, plate_riveted_c 16 x 32   grey iron patch plates
//   hole_small 16 x 16, hole_big 32 x 24                                        splintered holes in planks
//   rust_streak_a 8 x 24, rust_streak_b 8 x 40                                  rust run-off below rivets and seams
//   moss_clump 16 x 8, moss_hang 16 x 16, moss_patch 32 x 8                     moss on old wood and wrecks
//   tarp_hang 32 x 32, canvas_torn 48 x 24                                      canvas hanging off an edge (top row = the edge)
//   rope_coil 16 x 16, rope_hang 8 x 32                                         rope
//   plank_odd_a 32 x 8, plank_odd_b 48 x 8, plank_odd_c 32 x 8                  mismatched planks nailed over gaps
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

// Riveted plate: grey iron, lit edge top and left, dark bottom and right, rivets with a bright dot.
function plate(c, w, h, seed) {
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let k
    if (x === 0 || y === 0) k = "K"
    else if (x === w - 1 || y === h - 1) k = "I"
    else if (x === w - 2 || y === h - 2) k = "I"
    else k = (hash((x / 6) | 0, (y / 5) | 0, seed) < 0.3) ? "I" : "J"                // a couple of dull tone patches, in blocks
    c.px(x, y, k)
  }
  const rv = (x, y) => { c.px(x, y, "K"); c.px(x + 1, y, "J"); c.px(x, y + 1, "J"); c.px(x + 1, y + 1, "I") }
  for (let x = 3; x < w - 3; x += 6) { rv(x, 2); rv(x, h - 4) }
  if (h > 16) for (let y = 8; y < h - 6; y += 6) { rv(2, y); rv(w - 4, y) }
  if (w >= 32) { c.px(w - 7, 5, "B"); c.vline(w - 7, 6, 3, "6") }                    // a little rust weeping from a rivet
}
sprite("plate_riveted_a", { w: 32, h: 16, selout: "k" }, (c) => plate(c, 32, 16, 1))
sprite("plate_riveted_b", { w: 16, h: 16, selout: "k" }, (c) => plate(c, 16, 16, 2))
sprite("plate_riveted_c", { w: 16, h: 32, selout: "k" }, (c) => plate(c, 16, 32, 3))

// Holes: dark hollow with a lit lower-right lip (we look into it), splintered plank ends round the edge.
function hole(c, w, h, seed) {
  const cx = w / 2, cy = h / 2, rx = w / 2 - 3, ry = h / 2 - 3
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const a = Math.atan2(y + 0.5 - cy, x + 0.5 - cx)
    const ai = (a + 4) * 1.6, i0 = Math.floor(ai), f = ai - i0
    const jag = 1 + ((hash(i0, 1, seed) * (1 - f) + hash(i0 + 1, 1, seed) * f) - 0.5) * 0.45   // ragged, splintered rim
    const d = Math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry) / jag
    if (d > 1.18) continue
    if (d > 1) { c.px(x, y, (x + 0.5 - cx) + (y + 0.5 - cy) > 0 ? "6" : "4"); continue }   // broken plank ends: pale fresh wood up-left
    c.px(x, y, d > 0.8 && y > cy ? "1" : "k")
  }
  // Splinters sticking out into the hole
  for (let i = 0; i < (w >= 32 ? 4 : 1); i++) {
    const a = hash(i, 4, seed) * Math.PI * 2, L = 2 + Math.round(hash(i, 5, seed) * 2)
    const x0 = Math.round(cx + Math.cos(a) * rx), y0 = Math.round(cy + Math.sin(a) * ry)
    c.line(x0, y0, Math.round(x0 - Math.cos(a) * L), Math.round(y0 - Math.sin(a) * L), Math.sin(a) < 0 ? "4" : "3")
  }
}
sprite("hole_small", { w: 16, h: 16 }, (c) => hole(c, 16, 16, 4))
sprite("hole_big", { w: 32, h: 24 }, (c) => hole(c, 32, 24, 9))

// Rust streaks: run down from the top, wide at the source, thinning and breaking into dither as they fade.
function streak(c, w, h, seed) {
  for (let y = 0; y < h; y++) {
    const t = y / h, half = (w / 2 - 1.5) * (1 - t * 0.6)
    const mid = w / 2 + Math.sin(y * 0.3 + seed) * 0.6
    for (let x = 0; x < w; x++) {
      const d = Math.abs(x + 0.5 - mid) / Math.max(0.6, half)
      if (d > 1) continue
      const s = (1 - t) * (1 - d * 0.6)
      if ((BAYER4[y % 4][x % 4] + 0.5) / 16 > s * 1.2) continue                         // fades into dither
      c.px(x, y, s > 0.7 ? "B" : s > 0.4 ? "3" : "6")
    }
  }
}
sprite("rust_streak_a", { w: 8, h: 24 }, (c) => streak(c, 8, 24, 1))
sprite("rust_streak_b", { w: 8, h: 40 }, (c) => streak(c, 8, 40, 3))

// Moss: lumpy clumps, lit top-left, the darkest green underneath; hanging strands drip from a clump.
function moss(c, w, h, seed, drips) {
  const top = (x) => 1 + Math.round((1 - Math.sin((x / w) * Math.PI)) * (h - 4) * 0.6 + hash(x >> 1, 1, seed) * 2)
  for (let x = 0; x < w; x++) {
    const t0 = top(x), y1 = drips ? Math.min(h - 1, t0 + 5) : h - 1
    for (let y = t0; y <= y1; y++) c.px(x, y, y === t0 ? (x < w * 0.6 ? "j" : "f") : y - t0 < 2 ? "f" : "e")
    if (drips && hash(x, 2, seed) < 0.3) {                                              // hanging strands
      const L = 3 + Math.round(hash(x, 3, seed) * (h - y1 - 2))
      for (let y = y1 + 1; y <= Math.min(h - 1, y1 + L); y++) c.px(x, y, y === y1 + L ? "f" : "e")
    }
  }
}
sprite("moss_clump", { w: 16, h: 8, selout: "k" }, (c) => moss(c, 16, 8, 2, false))
sprite("moss_patch", { w: 32, h: 8, selout: "k" }, (c) => moss(c, 32, 8, 5, false))
sprite("moss_hang", { w: 16, h: 16, selout: "k" }, (c) => moss(c, 16, 16, 7, true))

// Canvas hanging off an edge: the top row is pinned to the edge, the cloth sags in folds and ends in a torn hem.
function cloth(c, w, h, seed, torn, cols) {
  for (let x = 0; x < w; x++) {
    const fold = Math.sin((x / w) * Math.PI * (2 + seed % 2) + seed)                    // light and dark vertical folds
    const len = h - 2 - Math.round((torn ? hash(x >> 1, 1, seed) * h * 0.45 : 0) + Math.abs(Math.sin(x * 0.4 + seed)) * 2 + (x / w) * h * 0.2)
    for (let y = 0; y <= len; y++) {
      let b = 0.55 + fold * 0.3 - y / h * 0.25 - (x / w) * 0.1
      if (y === 0) b = 0.2                                                               // the pinned roll at the edge
      c.px(x, y, tone(cols, b))
    }
    if (torn && len < h - 3 && hash(x, 4, seed) < 0.25) c.px(x, len + 1, cols[1])          // loose threads
  }
  for (let x = 2; x < w; x += 10) c.px(x, 0, "g")                                         // brass grommets on the roll
}
sprite("tarp_hang", { w: 32, h: 32, selout: "k" }, (c) => cloth(c, 32, 32, 3, true, "hwvxsX"))
sprite("canvas_torn", { w: 48, h: 24, selout: "k" }, (c) => cloth(c, 48, 24, 6, true, "wvxsXW"))

// Rope: a flat coil seen from the side (stacked loops), and a hanging length with a knot.
sprite("rope_coil", { w: 16, h: 16, selout: "k" }, (c) => {
  for (let i = 0; i < 4; i++) {
    const y = 13 - i * 3, rx = 7 - i * 0.6
    for (let x = 0; x < 16; x++) {
      const d = Math.abs(x + 0.5 - 8) / rx
      if (d > 1) continue
      const yy = y - Math.round(Math.sqrt(1 - d * d) * 1.2)
      c.px(x, yy, x < 7 ? "X" : "s"); c.px(x, yy + 1, x < 7 ? "x" : "v"); c.px(x, yy + 2, "w")
    }
  }
  c.line(12, 3, 15, 1, "x")                                                               // loose end
})
sprite("rope_hang", { w: 8, h: 32, selout: "k" }, (c) => {
  for (let y = 0; y < 32; y++) {
    const x = 3 + Math.round(Math.sin(y * 0.18) * 1.2)
    c.px(x, y, (y >> 1) % 2 ? "x" : "s"); c.px(x + 1, y, (y >> 1) % 2 ? "v" : "x")        // twisted strands
  }
  c.rect(2, 22, 4, 3, "x"); c.hline(2, 22, 3, "X"); c.hline(3, 24, 3, "w")               // knot
})

// Mismatched planks: each its own wood, a grain line, nail heads, and the light top edge.
function plank(c, w, ramp, seed) {
  for (let x = 0; x < w; x++) for (let y = 0; y < 8; y++) {
    let k = y === 0 ? ramp[3] : y === 7 ? ramp[0] : y === 6 ? ramp[1] : ramp[2]
    if (y > 1 && y < 6 && Math.abs(y - (3.5 + Math.sin(x * 0.2 + seed) * 1.5)) < 0.5 && hash(x >> 2, 1, seed) < 0.7) k = ramp[1]   // grain
    c.px(x, y, k)
  }
  c.px(2, 3, "S"); c.px(w - 3, 3, "S"); c.px(2, 4, "p"); c.px(w - 3, 4, "p")            // nails
  if (hash(0, 2, seed) < 0.5) { c.px(w - 1, 0, ramp[1]); c.px(w - 1, 1, ramp[1]) }       // a chipped corner
}
sprite("plank_odd_a", { w: 32, h: 8, selout: "k" }, (c) => plank(c, 32, "2637", 1))     // dark, oiled
sprite("plank_odd_b", { w: 48, h: 8, selout: "k" }, (c) => plank(c, 48, "wvxs", 2))     // grey, sun-bleached
sprite("plank_odd_c", { w: 32, h: 8, selout: "k" }, (c) => plank(c, 32, "3745", 4))     // new, pale
}
