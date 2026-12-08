// GASP heat tank: 64 x 80 (4 x 5 tiles), standing on the walk line (its bottom row is the row above the floor).
// Every layer is its own sprite on the same 64 x 80 origin, drawn back to front:
//   tank_back (dark inside of the window) -> tank_fill (hot gas; the game crops it from the top for the fill level,
//   or uses tank_fill_levels) -> tank_shell (body, with the window open) -> tank_glow (lit when there's heat).
//   tank_vent_shut / tank_vent_open sit on top of the shell.
// Pipe ports: both sides, axis at y 40 (40 px above the walk line, the standard pipe height), so a 16 px pipe
// cell placed at x -16 or x 64, y 32 joins them.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

const TW = 64, TH = 80, CX = 31.5, R = 24          // body x 8-55
const WIN = { x: 26, y: 18, w: 12, h: 44 }          // glass, inside the frame
const inBody = (x, y) => {
  if (y >= 72) return false
  const dx = x + 0.5 - (CX + 0.5)
  if (Math.abs(dx) > R) return false
  if (y < 12) { const dy = (12 - y) / 10; return dx * dx / (R * R) + dy * dy <= 1 }       // domed top
  return true
}
const L = [-0.75, -0.35, 0.56]
function shell(x, y, ramp) {                         // vertical cylinder, lit from the top left
  const nx = (x + 0.5 - (CX + 0.5)) / R, ny = y < 12 ? -(12 - y) / 12 : 0
  const nz = Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny))
  const b = nx * L[0] + ny * L[1] + nz * L[2]
  return b > 0.9 ? ramp[3] : b > 0.66 ? ramp[2] : b > 0.28 ? ramp[1] : ramp[0]
}
const inWin = (x, y) => x >= WIN.x && x < WIN.x + WIN.w && y >= WIN.y && y < WIN.y + WIN.h

sprite("tank_shell", { w: TW, h: TH }, (c) => {
  // legs
  for (const lx of [12, 45]) { c.rect(lx - 1, 70, 9, 10, "k"); c.rect(lx, 70, 7, 9, "c"); c.vline(lx, 70, 9, "b"); c.hline(lx - 1, 78, 9, "k") }
  // body
  for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++) if (inBody(x, y)) c.px(x, y, shell(x, y, ["c", "b", "z", "g"]))
  // outline
  for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++)
    if (inBody(x, y) && (!inBody(x - 1, y) || !inBody(x + 1, y) || !inBody(x, y - 1) || !inBody(x, y + 1))) c.px(x, y, "k")
  // iron hoops with rivets
  for (const hy of [14, 46, 66]) for (let x = 0; x < TW; x++) if (inBody(x, hy) && inBody(x - 1, hy) && inBody(x + 1, hy)) {
    c.px(x, hy - 1, "k"); c.px(x, hy, shell(x, hy, ["i", "c", "b", "z"])); c.px(x, hy + 1, shell(x, hy, ["i", "i", "c", "b"])); c.px(x, hy + 2, "k")
    if (x % 6 === 2) c.px(x, hy, shell(x, hy, ["c", "z", "g", "g"]))
  }
  // window frame (brass), then cut the glass out
  c.rect(WIN.x - 3, WIN.y - 3, WIN.w + 6, WIN.h + 6, "k")
  c.rect(WIN.x - 2, WIN.y - 2, WIN.w + 4, WIN.h + 4, "z"); c.hline(WIN.x - 2, WIN.y - 2, WIN.w + 4, "g"); c.vline(WIN.x - 2, WIN.y - 2, WIN.h + 4, "g")
  c.hline(WIN.x - 1, WIN.y + WIN.h + 1, WIN.w + 3, "b"); c.vline(WIN.x + WIN.w + 1, WIN.y - 1, WIN.h + 3, "b")
  for (const ry of [WIN.y - 2, WIN.y + WIN.h + 1]) { c.px(WIN.x - 2, ry, "k"); c.px(WIN.x + WIN.w + 1, ry, "k") }
  c.rect(WIN.x - 1, WIN.y - 1, WIN.w + 2, WIN.h + 2, "k")
  c.rect(WIN.x, WIN.y, WIN.w, WIN.h, "_")
  // glass glints over the opening (kept: they read as glass in front of the gas)
  c.line(WIN.x + 1, WIN.y + 3, WIN.x + 3, WIN.y + 1, "S"); c.vline(WIN.x + 1, WIN.y + 8, 5, "S")
  // pipe ports: stubs out to the edges, brass flange at each edge
  for (const [x0, x1] of [[0, 9], [55, 64]]) {
    for (let x = x0; x < x1; x++) for (let y = 35; y <= 45; y++) {
      const d = Math.abs(y + 0.5 - 40.5)
      const flange = x < 2 || x >= 62
      const rad = flange ? 5.6 : 4.5
      if (d > rad) continue
      if (d > rad - 1) { c.px(x, y, "k"); continue }
      const t = (y + 0.5 - 40.5) / rad
      c.px(x, y, flange ? (t < -0.4 ? "g" : t < 0.1 ? "z" : t < 0.5 ? "b" : "c") : (t < -0.4 ? "5" : t < 0 ? "4" : t < 0.45 ? "3" : "2"))
    }
  }
  // vent stack seat on the dome
  c.rect(28, 0, 8, 3, "k"); c.rect(29, 0, 6, 2, "b"); c.hline(29, 0, 6, "z")
  // a maker's plate under the window
  c.rect(27, 67, 10, 4, "k"); c.rect(28, 68, 8, 2, "z"); c.hline(28, 68, 8, "g")
})
sprite("tank_back", { w: TW, h: TH }, rect(WIN.x, WIN.y, WIN.w, WIN.h, "N"), vline(WIN.x, WIN.y, WIN.h, "O"))

// Hot gas: full window. Brighter at the top of the column and on the lit side; a surface line along the top.
sprite("tank_fill", { w: TW, h: TH }, (c) => {
  for (let y = WIN.y; y < WIN.y + WIN.h; y++) for (let x = WIN.x; x < WIN.x + WIN.w; x++) {
    const t = (y - WIN.y) / WIN.h, side = x - WIN.x
    c.px(x, y, side >= WIN.w - 2 ? "3" : side >= WIN.w - 4 ? "4" : (side === 2 || side === 3) && t < 0.6 ? "D" : "y")
  }
  c.hline(WIN.x, WIN.y, WIN.w, "D")
})
// The same fill at 6 levels, empty to full (frame n = n fifths full), for games that would rather not crop.
anim("tank_fill_levels", { w: TW, h: TH, frames: 6, fps: 1 }, (c) => {
  const h = Math.round((WIN.h * c.frame) / 5)
  if (!h) return
  const top = WIN.y + WIN.h - h
  for (let y = top; y < WIN.y + WIN.h; y++) for (let x = WIN.x; x < WIN.x + WIN.w; x++) {
    const side = x - WIN.x
    c.px(x, y, y === top ? "D" : side >= WIN.w - 2 ? "3" : side >= WIN.w - 4 ? "4" : "y")
  }
})
// Glow: the frame lit hot and the brass round the window brightened. The game fades it with heat.
sprite("tank_glow", { w: TW, h: TH }, (c) => {
  for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++) {
    if (!inBody(x, y) || inWin(x, y)) continue
    const dx = Math.max(WIN.x - 1 - x, x - (WIN.x + WIN.w), 0), dy = Math.max(WIN.y - 1 - y, y - (WIN.y + WIN.h), 0)
    const d = Math.hypot(dx, dy)
    if (d <= 1) c.px(x, y, "y")
    else if (d <= 3.2) c.px(x, y, "g")
  }
})
// Vent on the dome: a flap the game swaps when the tank is full and venting.
sprite("tank_vent_shut", { w: 16, h: 8 }, rect(4, 2, 8, 6, "k"), rect(5, 3, 6, 5, "c"), vline(5, 3, 5, "b"),
  rect(2, 0, 12, 3, "k"), rect(3, 1, 10, 1, "z"))
sprite("tank_vent_open", { w: 16, h: 8 }, rect(4, 2, 8, 6, "k"), rect(5, 3, 6, 5, "c"), vline(5, 3, 5, "b"),
  line(11, 2, 14, 0, "k", 2), px(12, 1, "z"), rect(6, 2, 4, 1, "N"))
}
