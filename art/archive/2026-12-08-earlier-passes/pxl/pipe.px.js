// GASP pipe on the 16 px grid. Copper pipe 8 px thick, centred in the cell (rows or columns 4-11),
// with a brass flange on every cell edge it leaves through, so laid pieces read as separate pieces.
// One small cylinder shader lights every piece the same way (light from the top left), quantised to the ramps.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

const L = (() => { const v = [-1, -1, 1.3]; const n = Math.hypot(...v); return v.map((a) => a / n) })()
const COPPER = ["2", "3", "4", "5"], BRASS = ["c", "b", "z", "g"]
// d = offset from the pipe's axis (px, signed vector), R = radius; returns a ramp key or k at the rim
function tone(dx, dy, R, ramp) {
  const r = Math.hypot(dx, dy) / R
  if (r > 0.86) return "k"
  const nz = Math.sqrt(Math.max(0, 1 - r * r))
  const b = (dx / R) * L[0] + (dy / R) * L[1] + nz * L[2]
  return b > 0.92 ? ramp[3] : b > 0.68 ? ramp[2] : b > 0.3 ? ramp[1] : ramp[0]
}
// Paint a cell: `axisOffset(x, y)` returns [dx, dy] from the pipe's axis, or null when off the pipe.
function paint(c, axisOffset, R, ramp) {
  for (let y = 0; y < 16; y++) for (let x = 0; x < 16; x++) {
    const d = axisOffset(x + 0.5, y + 0.5)
    if (d && Math.hypot(...d) <= R) c.px(x, y, tone(d[0], d[1], R, ramp))
  }
}
const horiz = (x, y) => [0, y - 8]
const vert = (x, y) => [x - 8, 0]
// elbow: a quarter ring around the corner the two joined edges share (radius 8 to the pipe axis)
const elbow = (cx, cy) => (x, y) => { const dx = x - cx, dy = y - cy, r = Math.hypot(dx, dy); return [(dx / r) * (r - 8), (dy / r) * (r - 8)] }
const FR = 5.6   // flange radius: 1 px proud of the pipe
const flangeL = (c, axis) => paint(c, (x, y) => (x < 2 ? axis(x, y) : null), FR, BRASS)
const flangeR = (c, axis) => paint(c, (x, y) => (x >= 14 ? axis(x, y) : null), FR, BRASS)
const flangeB = (c, axis) => paint(c, (x, y) => (y >= 14 ? axis(x, y) : null), FR, BRASS)
const flangeT = (c, axis) => paint(c, (x, y) => (y < 2 ? axis(x, y) : null), FR, BRASS)

sprite("pipe_straight_h", { w: 16, h: 16 }, (c) => { paint(c, horiz, 4.5, COPPER); flangeL(c, horiz); flangeR(c, horiz) })
sprite("pipe_straight_v", { w: 16, h: 16 }, (c) => { paint(c, vert, 4.5, COPPER); flangeT(c, vert); flangeB(c, vert) })
// corners, named by the two edges they join: l(eft) r(ight) t(op) b(ottom)
sprite("pipe_corner_lb", { w: 16, h: 16 }, (c) => { paint(c, elbow(0, 16), 4.5, COPPER); flangeL(c, horiz); flangeB(c, vert) })
sprite("pipe_corner_rb", { w: 16, h: 16 }, (c) => { paint(c, elbow(16, 16), 4.5, COPPER); flangeR(c, horiz); flangeB(c, vert) })
sprite("pipe_corner_lt", { w: 16, h: 16 }, (c) => { paint(c, elbow(0, 0), 4.5, COPPER); flangeL(c, horiz); flangeT(c, vert) })
sprite("pipe_corner_rt", { w: 16, h: 16 }, (c) => { paint(c, elbow(16, 0), 4.5, COPPER); flangeR(c, horiz); flangeT(c, vert) })

// Valve body: the straight pipe with a brass bonnet. The wheel is its own sprite, stamped on the same
// 16 x 16 origin and turned by the game about (8, 8).
sprite("valve_body", { w: 16, h: 16 }, (c) => {
  paint(c, horiz, 4.5, COPPER); flangeL(c, horiz); flangeR(c, horiz)
  c.rect(4, 2, 8, 12, "k"); c.rect(5, 3, 6, 10, "b"); c.vline(5, 3, 10, "z"); c.px(5, 3, "g"); c.vline(10, 3, 10, "c")
  c.hline(5, 8, 6, "c")
})
sprite("valve_wheel", { w: 16, h: 16 }, (c) => {
  for (let y = 0; y < 16; y++) for (let x = 0; x < 16; x++) {
    const dx = x + 0.5 - 8, dy = y + 0.5 - 8, r = Math.hypot(dx, dy)
    const spoke = (Math.abs(dx) < 1 || Math.abs(dy) < 1) && r < 5.5
    if (r <= 7.4 && r > 4.6) {                         // rim: 2 px of red, k inside and out
      if (r > 6.6 || r < 5.0) c.px(x, y, "k")
      else c.px(x, y, dx + dy < 0 ? "r" : "R")
    } else if (spoke) c.px(x, y, dx + dy < 0 ? "r" : "R")
  }
  c.rect(6, 6, 4, 4, "k"); c.rect(7, 7, 2, 2, "z"); c.px(7, 7, "g")    // hub
})

// ---- Burst pipe (16 x 16, same snap as pipe_straight_h): the pipe split open along the top, edges peeled up,
// scorched and rusty. pipe_burst_steam is the jet over it; pipe_patched_h is the same cell after a repair.
const split = (x) => x >= 5 && x <= 11
sprite("pipe_burst_h", { w: 16, h: 16 }, (c) => {
  paint(c, horiz, 4.5, COPPER); flangeL(c, horiz); flangeR(c, horiz)
  for (let x = 5; x <= 11; x++) { const t = Math.abs(x - 8); c.px(x, 4, "k"); if (t < 3) c.px(x, 5, "k"); if (t < 2) c.px(x, 6, "1") }   // the split, dark inside
  c.px(4, 3, "4"); c.px(5, 2, "5"); c.px(6, 3, "k")                                     // a peeled lip, lit
  c.px(12, 3, "3"); c.px(11, 2, "4"); c.px(10, 3, "k")
  c.px(7, 9, "6"); c.px(9, 10, "6"); c.px(6, 10, "B"); c.px(10, 9, "B")                // scorch and rust
})
anim("pipe_burst_steam", { w: 24, h: 32, frames: 4, fps: 12 }, (c) => {
  // origin: stamp at (pipe x - 4, pipe y - 28); the jet leaves the split at (12, 32)
  for (let y = 0; y < 32; y++) {
    const t = (31 - y) / 31, hw = 1 + t * 7
    for (let x = 0; x < 24; x++) {
      const dx = x + 0.5 - 12 - Math.sin(t * 6 + c.frame * 1.7) * t * 3
      if (Math.abs(dx) > hw) continue
      const dens = (1 - t * 0.8) * (1 - Math.abs(dx) / hw * 0.6)
      if ((BAYER4[(y + c.frame * 2) % 4][x % 4] + 0.5) / 16 > dens * 1.2) continue
      c.px(x, y, dx < -hw * 0.3 ? "l" : dens > 0.6 ? "V" : "S")
    }
  }
})
sprite("pipe_patched_h", { w: 16, h: 16 }, (c) => {
  paint(c, horiz, 4.5, COPPER); flangeL(c, horiz); flangeR(c, horiz)
  for (let x = 4; x <= 12; x++) for (let y = 3; y <= 12; y++) {                          // a canvas wrap over the split
    const d = Math.abs(y + 0.5 - 8)
    if (d > 4.8) continue
    c.px(x, y, d > 4 ? "k" : y < 6 ? "X" : y < 10 ? "x" : "w")
  }
  for (const x of [4, 12]) { c.vline(x, 2, 12, "k"); for (let y = 3; y <= 12; y++) c.px(x, y, y < 7 ? "J" : "I") }   // iron clamps
  c.px(4, 4, "K"); c.px(12, 4, "K")
})

// ---- Highlight samples on the valve wheel, for Steve to compare with the teal outline.
// valve_wheel_glow_outline: 18 x 18, a bright 1 px outline round the wheel. Stamp at the wheel's origin - (1, 1); pivot (9, 9).
// valve_wheel_sparkle: 24 x 24, 6 frames: little stars run round the rim. Stamp at the wheel's origin - (4, 4); pivot (12, 12).
const wheelIn = (x, y) => { const dx = x + 0.5 - 8, dy = y + 0.5 - 8, r = Math.hypot(dx, dy); return r <= 7.4 || ((Math.abs(dx) < 1 || Math.abs(dy) < 1) && r < 5.5) }
sprite("valve_wheel_glow_outline", { w: 18, h: 18 }, (c) => {
  for (let y = 0; y < 18; y++) for (let x = 0; x < 18; x++) {
    if (wheelIn(x - 1, y - 1)) continue
    const n4 = wheelIn(x - 2, y - 1) || wheelIn(x, y - 1) || wheelIn(x - 1, y - 2) || wheelIn(x - 1, y)
    if (n4) c.px(x, y, (x + y) < 17 ? "Y" : "y")                                         // brighter on the lit side
  }
})
anim("valve_wheel_sparkle", { w: 24, h: 24, frames: 6, fps: 10 }, (c) => {
  const star = (x, y, big) => {
    c.px(x, y, "l")
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) c.px(x + dx, y + dy, "Y")
    if (big) for (const [dx, dy] of [[2, 0], [-2, 0], [0, 2], [0, -2]]) c.px(x + dx, y + dy, "y")
  }
  for (let i = 0; i < 3; i++) {
    const a = ((c.frame / 6) + i / 3) * Math.PI * 2 - Math.PI * 0.75
    const big = (c.frame + i * 2) % 6 < 2
    star(Math.round(12 + Math.cos(a) * 8), Math.round(12 + Math.sin(a) * 8), big)
  }
})
}
