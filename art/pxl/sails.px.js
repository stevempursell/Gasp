// GASP mast and sails. They sit with the balloons (Steve: "balloons and sails together"): the balloons lift, the sails catch
// the wind to steer and push. Side view, light from the top left.
//   mast 8 x 160          wooden pole with iron bands; foot at the bottom row, top cap at row 0
//   spar 80 x 6           yard the sail hangs from; centre (40, 3) lashes to the mast
//   sail_full 72 x 96     canvas full of wind; top row ties to the spar (x 4-67), foot corners at (2, 92) and (69, 92)
//   sail_slack 72 x 96    same hang points, canvas hanging in folds
//   sail_torn 72 x 96     same hang points, ripped, a strip flapping loose
//   sail_reefed 72 x 24   furled up under the spar
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

sprite("mast", { w: 8, h: 160, selout: "k" }, (c) => {
  for (let y = 4; y < 160; y++) { c.hline(1, y, 6, "3"); c.px(1, y, "5"); c.px(2, y, "4"); c.px(5, y, "6"); c.px(6, y, "2") }
  for (let y = 20; y < 160; y += 34) { c.hline(0, y, 8, "q"); c.hline(0, y + 1, 8, "M"); c.px(0, y, "S") }   // iron bands
  c.rect(1, 0, 6, 4, "b"); c.hline(1, 0, 6, "g"); c.px(6, 3, "c")                                            // brass cap
  for (let y = 40; y < 150; y += 22) c.px(3, y, "2")                                                         // knots in the wood
})
sprite("spar", { w: 80, h: 6, selout: "k" }, (c) => {
  for (let x = 0; x < 80; x++) { const th = x < 6 || x > 73 ? 1 : 0; for (let y = th; y < 6 - th; y++) c.px(x, y, y === th ? "5" : y === 5 - th ? "2" : y === th + 1 ? "4" : "3") }
  for (const x of [36, 43]) { c.vline(x, 0, 6, "x"); c.vline(x + 1, 0, 6, "w") }                              // lashing to the mast
})

// Canvas: vertical cloth panels with seams, a reef band, shaded by how the cloth bulges.
const SW = 72, SH = 96
function sail(c, mode) {
  const holes = mode === "torn" ? [[22, 40, 9, 12], [48, 62, 7, 9], [36, 20, 5, 6]] : []
  for (let y = 0; y < SH; y++) {
    const t = y / (SH - 1)
    // edges: full bows out, slack falls in folds and hangs short at the corners
    const bow = mode === "slack" ? -Math.sin(t * Math.PI) * 4 : Math.sin(t * Math.PI) * 5
    const xl = Math.round(4 - 2 * t - bow), xr = Math.round(67 + 2 * t + bow)
    for (let x = xl; x <= xr; x++) {
      const u = (x - xl) / Math.max(1, xr - xl)
      let foot = SH - 4 - Math.round(Math.sin(u * Math.PI) * (mode === "slack" ? -2 : 6))       // the foot curves up when full
      if (mode === "slack") foot -= Math.round((1 - Math.sin(u * Math.PI)) * 8)
      if (mode === "torn") foot -= Math.round(hash(x >> 1, 1, 4) * 10 * (u > 0.55 ? 1 : 0.2))     // ragged hem
      if (y > foot) continue
      const inHole = (x, y) => holes.some(([hx, hy, hw, hh]) => ((x - hx) / hw) ** 2 + ((y - hy) / hh) ** 2 < 1 + (hash(x >> 1, y >> 1, 2) - 0.5) * 0.5)
      if (inHole(x, y)) continue
      const rim = inHole(x + 1, y) || inHole(x - 1, y) || inHole(x, y + 1) || inHole(x, y - 1)
      let b
      if (mode === "slack") b = 0.5 + Math.sin(x * 0.55 + y * 0.03) * 0.3 - t * 0.2                       // hanging folds
      else b = 0.85 - u * 0.55 - Math.abs(t - 0.45) * 0.35                                               // bellied: lit left, darker toward the foot
      let k = tone("hwvxsXW", b, x, y, 0.5)
      if ((x - xl) % 12 === 0 && x > xl) k = tone("hwvxsXW", b - 0.2)                                   // panel seams
      if (y === 30 || y === 31) k = y === 30 ? "x" : "w"                                                   // reef band
      if ((y === 30) && (x % 6 === 2)) k = "s"                                                             // reef points
      if (x === xl || x === xr || y === foot || y === 0 || rim) k = "k"
      else if (y === 1) k = "s"                                                                            // head bolt-rope
      c.px(x, y, k)
    }
  }
  // patches on the old cloth
  if (mode !== "slack") { c.rect(14, 54, 10, 8, "k"); c.rect(15, 55, 8, 6, "P"); c.hline(15, 55, 8, "G") }
  c.rect(50, 12, 8, 10, "k"); c.rect(51, 13, 6, 8, mode === "torn" ? "e" : "t"); c.vline(51, 13, 8, mode === "torn" ? "f" : "T")
  if (mode === "torn") {                                                                                   // a loose strip flapping off the leech
    for (let i = 0; i < 14; i++) { const y = 78 + i, x = 58 + Math.round(Math.sin(i * 0.5) * 2); c.px(x - 1, y, "k"); c.px(x, y, "s"); c.px(x + 1, y, "w"); c.px(x + 2, y, "k") }
    c.hline(57, 92, 4, "k")
  }
}
sprite("sail_full", { w: SW, h: SH }, (c) => sail(c, "full"))
sprite("sail_slack", { w: SW, h: SH }, (c) => sail(c, "slack"))
sprite("sail_torn", { w: SW, h: SH }, (c) => sail(c, "torn"))
sprite("sail_reefed", { w: SW, h: 24, selout: "k" }, (c) => {
  for (let x = 4; x < 68; x++) {
    const h = 10 + Math.round(Math.sin(x * 0.3) * 2 + Math.sin(x * 0.11) * 2)
    for (let y = 0; y < h; y++) c.px(x, y, tone("wvxsX", 0.9 - y / h * 0.7 + Math.sin(x * 0.6) * 0.15))
  }
  for (let x = 10; x < 64; x += 13) { c.vline(x, 0, 14, "2"); c.vline(x + 1, 0, 14, "6") }                  // gaskets tying it up
})
}
