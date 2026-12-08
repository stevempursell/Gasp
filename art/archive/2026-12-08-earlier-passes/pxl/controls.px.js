// GASP controls: ship's wheel, burner crank with dial, scoop (mouth, hose, lever). The part the player grabs is
// always its own sprite with its pivot written down, so the game can turn it and light it up.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

// ---------- Ship's wheel ----------
// helm_stand: 48 x 64, stands on the walk line. Hub (the wheel's pivot) at (24, 22).
// helm_wheel: 48 x 48, pivot (24, 24): stamp at (stand x, stand y - 2). One handle is brass-yellow, the marked spoke,
// so the turn reads.
sprite("helm_stand", { w: 48, h: 64 }, (c) => {
  c.rect(16, 56, 16, 8, "k"); c.rect(17, 57, 14, 6, "2"); c.hline(17, 57, 14, "3")              // plinth
  c.rect(12, 61, 24, 3, "k"); c.rect(13, 62, 22, 1, "1")
  c.rect(19, 20, 10, 37, "k"); c.rect(20, 20, 8, 37, "3"); c.vline(20, 20, 37, "4"); c.vline(21, 20, 37, "4"); c.vline(27, 20, 37, "2")
  c.vline(24, 30, 18, "2")                                                                        // grain
  c.rect(18, 46, 12, 4, "k"); c.rect(19, 47, 10, 2, "z"); c.hline(19, 47, 10, "g")               // brass collar
  c.rect(18, 17, 12, 10, "k"); c.rect(19, 18, 10, 8, "c"); c.rect(19, 18, 10, 2, "b")             // hub housing
})
sprite("helm_wheel", { w: 48, h: 48 }, (c) => {
  const cx = 24, cy = 24
  for (let i = 0; i < 8; i++) {                                                                  // spokes + handles
    const a = (i / 8) * Math.PI * 2 - Math.PI / 2, ex = cx + Math.cos(a) * 21, ey = cy + Math.sin(a) * 21
    c.line(cx, cy, Math.round(ex), Math.round(ey), "k", 3)
  }
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2 - Math.PI / 2, ex = cx + Math.cos(a) * 21, ey = cy + Math.sin(a) * 21
    c.line(cx, cy, Math.round(ex), Math.round(ey), Math.cos(a) + Math.sin(a) < 0 ? "4" : "3")
    c.circ(Math.round(ex), Math.round(ey), 2, "k"); c.px(Math.round(ex), Math.round(ey), i === 0 ? "y" : "4")
    c.px(Math.round(ex) - 1, Math.round(ey), i === 0 ? "y" : "3"); c.px(Math.round(ex), Math.round(ey) - 1, i === 0 ? "D" : "5")
  }
  for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) {                                   // rim, 3 px of wood
    const dx = x + 0.5 - cx, dy = y + 0.5 - cy, r = Math.hypot(dx, dy)
    if (r > 17.5 || r < 12.5) continue
    if (r > 16.6 || r < 13.4) c.px(x, y, "k")
    else c.px(x, y, (dx + dy) / r < -0.5 ? "4" : (dx + dy) / r < 0.6 ? "3" : "2")
  }
  c.circ(cx, cy, 4, "k"); c.circ(cx, cy, 3, "z"); c.px(cx - 1, cy - 1, "g"); c.px(cx, cy - 2, "g"); c.px(cx, cy, "c")   // hub
})

// ---------- Burner crank with dial ----------
// crank_post: 32 x 64 on the walk line. Dial face centre (16, 11); crank axle (16, 38).
// crank_handle: 32 x 32, pivot (16, 16) on the axle; drawn pointing up. Turned by the game (or use 5 positions).
// crank_needle: 11 x 11, pivot (5, 5) on the dial centre, pointing up: where the heat is set.
// crank_heat_arc: 32 x 64 on the post's origin, anim of 6 frames: how hot that balloon is now (0 cold to 5 hot).
sprite("crank_post", { w: 32, h: 64 }, (c) => {
  c.rect(8, 58, 16, 6, "k"); c.rect(9, 59, 14, 4, "c"); c.hline(9, 59, 14, "b")
  c.rect(12, 20, 8, 39, "k"); c.rect(13, 20, 6, 39, "M"); c.vline(13, 20, 39, "S"); c.vline(18, 20, 39, "O")
  c.rect(9, 31, 14, 14, "k"); c.rect(10, 32, 12, 12, "c"); c.hline(10, 32, 12, "z"); c.vline(10, 32, 12, "b")   // gear housing
  c.circ(16, 38, 3, "k"); c.circ(16, 38, 2, "i")
  c.circ(16, 11, 10, "k"); c.circ(16, 11, 9, "z"); c.circ(15, 10, 8, "g"); c.circ(16, 11, 8, "z"); c.circ(16, 11, 7, "D")  // dial
  for (let i = 0; i <= 4; i++) {                                                                  // ticks, low left to high right
    const a = Math.PI * (0.75 + i * 0.375), r0 = 5, r1 = 6.5
    c.line(Math.round(16 + Math.cos(a) * r0), Math.round(11 + Math.sin(a) * r0), Math.round(16 + Math.cos(a) * r1), Math.round(11 + Math.sin(a) * r1), "2")
  }
})
sprite("crank_handle", { w: 32, h: 32 }, (c) => {
  c.line(16, 16, 16, 4, "k", 3); c.vline(16, 5, 11, "z"); c.px(15, 6, "g")
  c.circ(16, 16, 3, "k"); c.circ(16, 16, 2, "b"); c.px(15, 15, "z")
  c.rect(17, 1, 9, 5, "k"); c.rect(18, 2, 7, 3, "r"); c.hline(18, 2, 7, "y"); c.hline(18, 4, 7, "R")   // grip, sticking out
})
sprite("crank_needle", { w: 11, h: 11 }, vline(5, 1, 5, "k"), px(5, 0, "R"), px(5, 5, "i"))
anim("crank_heat_arc", { w: 32, h: 64, frames: 6, fps: 2 }, (c) => {
  const steps = 24, n = Math.round((steps * c.frame) / 5)
  for (let i = 0; i < n; i++) {
    const a = Math.PI * (0.75 + (i / steps) * 1.5)
    const k = i < 8 ? "y" : i < 16 ? "5" : "r"
    c.px(Math.round(16 + Math.cos(a) * 4), Math.round(11 + Math.sin(a) * 4), k)
  }
})

// ---------- Scoop ----------
// scoop_mouth_*: 48 x 48. A brass horn; the hose joins at the left edge, axis y 24 (collar x 0-5). The mouth faces
// right and down. States: _open (lowered, gathering), _stowed (reeled in, flap folded), _shut (knocked shut, with a big
// cross readable far away), _broken (dented). scoop_mouth_glow: hot light in the open mouth.
// scoop_hose: 16 x 16 ribbed segment, axis y 8, repeats; the game bends a chain of them.
// scoop_lever_base: 24 x 48 on the walk line. scoop_lever: anim 3 frames (up = reeled in, middle, down = lowered),
// same origin; pivot (8, 38).
const horn = (c, dent) => {
  for (let x = 4; x < 46; x++) {
    const t = (x - 4) / 41, hw = 6 + Math.pow(t, 2.2) * 15, cy = 24 + Math.pow(t, 1.8) * 6
    for (let y = Math.floor(cy - hw); y <= Math.ceil(cy + hw); y++) {
      const v = (y + 0.5 - cy) / hw
      if (Math.abs(v) > 1) continue
      if (dent && x > 26 && x < 36 && v < -0.2 && v > -0.8) { c.px(x, y, v < -0.5 ? "c" : "b"); continue }
      c.px(x, y, Math.abs(v) > 0.86 ? "k" : v < -0.45 ? "g" : v < 0.05 ? "z" : v < 0.55 ? "b" : "c")
    }
  }
  c.rect(0, 17, 7, 15, "k"); c.rect(1, 18, 5, 13, "c"); c.vline(1, 18, 13, "b"); c.hline(1, 18, 5, "z")   // collar
  c.line(14, 16, 14, 32, "k"); c.line(28, 11, 28, 37, "k")                                                // rib bands
}
const mouthRim = (c, inside) => {
  for (let y = 9; y <= 42; y++) { c.px(44, y, "k"); c.px(45, y, "k"); c.px(43, y, inside) ; c.px(42, y, y < 25 ? "g" : "z") }
}
sprite("scoop_mouth_open", { w: 48, h: 48 }, (c) => { horn(c); mouthRim(c, "N"); c.rect(40, 14, 3, 24, "N") })
sprite("scoop_mouth_glow", { w: 48, h: 48 }, (c) => { c.rect(40, 14, 3, 24, "y"); c.vline(43, 10, 32, "5"); c.vline(39, 18, 16, "5") })
sprite("scoop_mouth_stowed", { w: 48, h: 48 }, (c) => {
  horn(c); mouthRim(c, "2")
  c.rect(36, 9, 7, 34, "k"); c.rect(37, 10, 5, 32, "c"); c.vline(37, 10, 32, "b"); c.hline(37, 10, 5, "z")   // flap folded across
  c.rect(38, 24, 3, 3, "k"); c.px(39, 25, "g")
})
sprite("scoop_mouth_shut", { w: 48, h: 48 }, (c) => {
  horn(c); mouthRim(c, "2")
  c.rect(36, 9, 7, 34, "k"); c.rect(37, 10, 5, 32, "c"); c.vline(37, 10, 32, "b")
  c.line(22, 6, 46, 42, "k", 5); c.line(46, 6, 22, 42, "k", 5); c.line(22, 6, 46, 42, "r", 3); c.line(46, 6, 22, 42, "r", 3)
})
sprite("scoop_mouth_broken", { w: 48, h: 48 }, (c) => {
  horn(c, true); mouthRim(c, "N"); c.rect(40, 14, 3, 24, "N")
  c.line(30, 30, 34, 36, "k"); c.line(34, 36, 33, 40, "k"); c.rect(18, 26, 5, 3, "h")            // crack and soot
  c.px(44, 9, "_"); c.px(45, 9, "_"); c.px(45, 10, "_"); c.px(44, 42, "_")                          // bent rim
})
sprite("scoop_hose", { w: 16, h: 16 }, (c) => {
  for (let x = 0; x < 16; x++) for (let y = 3; y <= 13; y++) {
    const v = (y + 0.5 - 8.5) / 5.5, rib = x % 4 === 3
    if (Math.abs(v) > 0.9) { c.px(x, y, "k"); continue }
    c.px(x, y, rib ? (v < -0.3 ? "v" : "h") : v < -0.45 ? "s" : v < 0.2 ? "v" : "h")
  }
})
sprite("scoop_lever_base", { w: 24, h: 48 }, (c) => {
  c.rect(4, 40, 16, 8, "k"); c.rect(5, 41, 14, 6, "c"); c.hline(5, 41, 14, "z"); c.px(7, 44, "g"); c.px(16, 44, "g")
  c.rect(3, 34, 10, 7, "k"); c.rect(4, 35, 8, 5, "b"); c.hline(4, 35, 8, "z")
})
anim("scoop_lever", { w: 24, h: 48, frames: 3, fps: 2, selout: "k" }, (c) => {
  const a = ([-90, -50, -12][c.frame] * Math.PI) / 180          // up (reeled in), middle, down (lowered): swings forward
  const ex = Math.round(8 + Math.cos(a) * 14), ey = Math.round(38 + Math.sin(a) * 14)
  c.line(8, 38, ex, ey, "b", 2); c.line(8, 38, ex, ey, "z")
  c.circ(ex, ey, 2, "r"); c.px(ex - 1, ey - 1, "y")                          // grip knob
  c.circ(8, 38, 2, "c"); c.px(8, 38, "g")
})
}
