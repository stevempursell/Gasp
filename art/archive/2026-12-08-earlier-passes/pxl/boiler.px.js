// GASP boiler: 48 x 64 (3 x 4 tiles), standing on the walk line. A squat iron boiler with a brass-banded firebox.
// Layers, each its own sprite on the same 48 x 64 origin, back to front:
//   boiler_firebox (cold, dark inside) -> boiler_fire (lit: the fire seen through the door; game flickers it)
//   -> boiler_body (the firebox opening is left open) -> boiler_cracks (3 frames: worst to nearly mended; no layer
//   once mended) -> boiler_door_shut | boiler_door_open -> boiler_glow (warm light on the iron when lit)
//   -> boiler_needle (11 x 11, pivot (5, 5), points up; place its centre on the gauge at (24, 17)).
// Pipe stubs on both sides, axis at y 24 (40 px above the walk line, the standard pipe height): a pipe cell at
// x -16 or x 48, y 16 joins them.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)
const BW = 48, BH = 64, CX = 23.5, R = 17
const FIRE = { x: 15, y: 36, w: 18, h: 16 }             // firebox opening
const inBody = (x, y) => {
  if (y < 8 || y >= 58) return false
  const dx = x + 0.5 - (CX + 0.5)
  if (Math.abs(dx) > R) return false
  if (y < 14) { const dy = (14 - y) / 7; return dx * dx / (R * R) + dy * dy <= 1 }
  return true
}
const L = [-0.75, -0.35, 0.56]
const lit = (x, y, ramp) => {
  const nx = (x + 0.5 - (CX + 0.5)) / R, ny = y < 14 ? -(14 - y) / 8 : 0
  const nz = Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny)), b = nx * L[0] + ny * L[1] + nz * L[2]
  return b > 0.9 ? ramp[3] : b > 0.62 ? ramp[2] : b > 0.22 ? ramp[1] : ramp[0]
}
const inFire = (x, y) => x >= FIRE.x && x < FIRE.x + FIRE.w && y >= FIRE.y && y < FIRE.y + FIRE.h

sprite("boiler_body", { w: BW, h: BH }, (c) => {
  // stack
  c.rect(28, 0, 8, 10, "k"); for (let y = 1; y < 10; y++) { c.px(29, y, "M"); c.px(30, y, "M"); c.px(31, y, "O"); c.px(32, y, "O"); c.px(33, y, "N"); c.px(34, y, "N") }
  c.rect(27, 0, 10, 3, "k"); c.rect(28, 1, 8, 1, "z")
  // feet
  for (const fx of [9, 33]) { c.rect(fx, 56, 7, 8, "k"); c.rect(fx + 1, 56, 5, 7, "c"); c.vline(fx + 1, 56, 7, "b") }
  // body: iron, one light from the top left
  for (let y = 0; y < BH; y++) for (let x = 0; x < BW; x++) if (inBody(x, y)) c.px(x, y, lit(x, y, ["N", "O", "M", "S"]))
  for (let y = 0; y < BH; y++) for (let x = 0; x < BW; x++)
    if (inBody(x, y) && (!inBody(x - 1, y) || !inBody(x + 1, y) || !inBody(x, y - 1) || !inBody(x, y + 1))) c.px(x, y, "k")
  // brass bands with rivets
  for (const hy of [26, 54]) for (let x = 0; x < BW; x++) if (inBody(x - 1, hy) && inBody(x + 1, hy)) {
    c.px(x, hy - 1, "k"); c.px(x, hy, lit(x, hy, ["c", "b", "z", "g"])); c.px(x, hy + 1, lit(x, hy, ["i", "c", "b", "z"])); c.px(x, hy + 2, "k")
  }
  for (let x = 9; x < 40; x += 5) c.px(x, 30, lit(x, 30, ["k", "N", "O", "M"]))           // rivet row on the iron
  // pressure gauge: brass ring, pale face; the needle is its own sprite
  c.circ(24, 17, 6, "k"); c.circ(24, 17, 5, "z"); c.circ(23, 16, 4, "g"); c.circ(24, 17, 4, "z"); c.circ(24, 17, 3, "D")
  c.px(21, 15, "5"); c.px(27, 15, "r"); c.px(26, 14, "r")                                  // dial marks; red zone top right
  // firebox frame: brass, then the opening is cut out for the firebox layers
  c.rect(FIRE.x - 3, FIRE.y - 3, FIRE.w + 6, FIRE.h + 5, "k")
  c.rect(FIRE.x - 2, FIRE.y - 2, FIRE.w + 4, FIRE.h + 3, "b"); c.hline(FIRE.x - 2, FIRE.y - 2, FIRE.w + 4, "g"); c.vline(FIRE.x - 2, FIRE.y - 2, FIRE.h + 3, "z")
  c.rect(FIRE.x - 1, FIRE.y - 1, FIRE.w + 2, FIRE.h + 1, "k")
  c.rect(FIRE.x, FIRE.y, FIRE.w, FIRE.h, "_")
  // pipe stubs, axis y 24
  for (const [x0, x1] of [[0, 8], [40, 48]]) for (let x = x0; x < x1; x++) for (let y = 18; y <= 30; y++) {
    const fl = x < 2 || x >= 46, rad = fl ? 5.6 : 4.5, d = y + 0.5 - 24.5
    if (Math.abs(d) > rad || inBody(x, y)) continue
    if (Math.abs(d) > rad - 1) { c.px(x, y, "k"); continue }
    const t = d / rad
    c.px(x, y, fl ? (t < -0.4 ? "g" : t < 0.1 ? "z" : t < 0.5 ? "b" : "c") : (t < -0.4 ? "5" : t < 0 ? "4" : t < 0.45 ? "3" : "2"))
  }
})
sprite("boiler_firebox", { w: BW, h: BH }, rect(FIRE.x, FIRE.y, FIRE.w, FIRE.h, "i"), hline(FIRE.x, FIRE.y + FIRE.h - 3, FIRE.w, "c"),
  hline(FIRE.x, FIRE.y + FIRE.h - 2, FIRE.w, "h"), px(FIRE.x + 4, FIRE.y + FIRE.h - 3, "b"), px(FIRE.x + 11, FIRE.y + FIRE.h - 3, "b"))
// Lit fire: coals along the bottom, flames licking up, brightest in the middle.
sprite("boiler_fire", { w: BW, h: BH }, (c) => {
  const fx = FIRE.x, fy = FIRE.y, fw = FIRE.w, fh = FIRE.h
  c.rect(fx, fy, fw, fh, "2")
  const flame = (x) => fh - 3 - Math.round(7 + 3 * Math.sin(x * 0.9) + 2 * Math.sin(x * 2.3) - Math.abs(x - fw / 2) * 0.5)
  for (let x = 0; x < fw; x++) for (let y = 0; y < fh; y++) {
    const top = flame(x)
    if (y >= fh - 3) c.px(fx + x, fy + y, (x + y) % 3 ? "3" : "y")                    // coals
    else if (y >= top) c.px(fx + x, fy + y, y - top < 2 ? "r" : y - top < 5 ? "y" : "D")
  }
})
// Cracks: 3 frames, worst first. Dark seams on the iron with a lighter lip on their lit side.
const CRACKS = [
  [[10, 16, 13, 20, 12, 24], [35, 32, 32, 37, 34, 42, 31, 47], [20, 28, 24, 31, 27, 29]],
  [[11, 17, 13, 21], [35, 33, 32, 38, 34, 42]],
  [[34, 35, 33, 39]],
]
anim("boiler_cracks", { w: BW, h: BH, frames: 3, fps: 1 }, (c) => {
  for (const pts of CRACKS[c.frame]) for (let i = 0; i + 3 < pts.length; i += 2) {
    c.line(pts[i], pts[i + 1], pts[i + 2], pts[i + 3], "k")
    c.line(pts[i] - 1, pts[i + 1], pts[i + 2] - 1, pts[i + 3], "S")
  }
})
// Door: iron plate with grille slots (the fire shows through) and a brass latch handle on its own colours.
sprite("boiler_door_shut", { w: BW, h: BH }, (c) => {
  const { x, y, w, h } = FIRE
  c.rect(x, y, w, h, "k"); c.rect(x + 1, y + 1, w - 2, h - 2, "M"); c.hline(x + 1, y + 1, w - 2, "S"); c.vline(x + 1, y + 1, h - 2, "S")
  c.vline(x + w - 2, y + 2, h - 3, "O"); c.hline(x + 2, y + h - 2, w - 3, "O")
  for (let sx = x + 4; sx < x + w - 4; sx += 3) c.rect(sx, y + 4, 1, 6, "_")                     // grille slots
  c.rect(x + w - 6, y + 11, 5, 3, "k"); c.rect(x + w - 5, y + 12, 3, 1, "g")                       // latch handle
  for (const [hx, hy] of [[x + 1, y + 3], [x + 1, y + h - 4]]) { c.rect(hx - 1, hy, 3, 2, "k"); c.px(hx, hy, "z") }  // hinges
})
sprite("boiler_door_open", { w: BW, h: BH }, (c) => {             // swung open to the left, seen edge-on
  const { x, y, h } = FIRE
  c.rect(x - 6, y - 1, 5, h + 2, "k"); c.rect(x - 5, y, 3, h, "O"); c.vline(x - 5, y, h, "M")
  c.rect(x - 7, y + 7, 2, 3, "k"); c.px(x - 7, y + 8, "g")
})
// Glow: hot rim on the firebox frame and brightened iron round it.
sprite("boiler_glow", { w: BW, h: BH }, (c) => {
  for (let y = 0; y < BH; y++) for (let x = 0; x < BW; x++) {
    if (!inBody(x, y) || inFire(x, y)) continue
    const dx = Math.max(FIRE.x - 1 - x, x - (FIRE.x + FIRE.w), 0), dy = Math.max(FIRE.y - 1 - y, y - (FIRE.y + FIRE.h), 0)
    const d = Math.hypot(dx, dy)
    if (d <= 1) c.px(x, y, "y"); else if (d <= 3.5 && y > FIRE.y - 6) c.px(x, y, "4")
  }
})
// Gauge needle: 11 x 11, pivot (5, 5), pointing straight up. The game turns it.
sprite("boiler_needle", { w: 11, h: 11 }, vline(5, 2, 4, "r"), px(5, 1, "R"), px(5, 5, "k"), px(4, 5, "i"), px(6, 5, "i"))
}
