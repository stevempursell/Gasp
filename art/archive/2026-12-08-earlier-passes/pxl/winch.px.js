// GASP winch, hook and rope; drone.
// winch_base: 48 x 48 on the walk line: iron frame with the drum's axle at (24, 26).
// winch_drum: anim 4 frames (turning), 48 x 48 on the base's origin. The rope leaves the drum's top at (24, 15)
//   and goes up to the beam (the game draws it with rope_v).
// winch_crank: 48 x 48 on the base's origin; the handle players grab, pivot (24, 26). Turned by the game.
// rope_v: 4 x 8 tile, repeats down; the rope's centre is x 1.5.
// hook: 16 x 24; the rope ties on at (8, 0); a crate's rope point hangs at (8, 21), inside the hook's bend.
// drone_hover: 16 x 16 anim (4 frames: rotor spins, body bobs); drone_lamp: its eye lit, same origin.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)
sprite("winch_base", { w: 48, h: 48 }, (c) => {
  c.rect(2, 42, 44, 6, "k"); c.rect(3, 43, 42, 4, "2"); c.hline(3, 43, 42, "3"); c.px(6, 45, "c"); c.px(41, 45, "c")   // timber sill
  for (const x of [6, 36]) {                                                                                         // A-frame sides
    c.poly([x, 42, x + 3, 16, x + 7, 16, x + 10, 42], "k")
    c.poly([x + 1, 42, x + 4, 17, x + 6, 17, x + 9, 42], "M"); c.line(x + 1, 41, x + 4, 17, "S"); c.line(x + 8, 41, x + 6, 18, "O")
    c.circ(x + 5, 26, 2, "k"); c.px(x + 5, 26, "z")
  }
  c.rect(8, 36, 32, 3, "k"); c.hline(9, 37, 30, "O")                                                                 // cross brace
})
anim("winch_drum", { w: 48, h: 48, frames: 4, fps: 8 }, (c) => {
  c.rect(14, 15, 20, 23, "k"); c.rect(15, 16, 18, 21, "3")                                                         // drum
  c.vline(15, 16, 21, "4"); c.vline(16, 16, 21, "4"); c.vline(32, 16, 21, "2"); c.vline(31, 16, 21, "2")
  for (let y = 17 + (c.frame % 2); y < 36; y += 2) c.hline(17, y, 14, (y + c.frame) % 4 < 2 ? "s" : "v")             // rope coils
  c.rect(14, 15, 20, 2, "k"); c.rect(14, 36, 20, 2, "k")
  c.rect(12, 14, 3, 25, "k"); c.rect(33, 14, 3, 25, "k"); c.vline(13, 15, 23, "c"); c.vline(34, 15, 23, "c")       // flanges
  c.px(13, 16 + c.frame * 5, "g"); c.px(34, 16 + ((c.frame + 2) % 4) * 5, "g")                                      // bolts that travel round
  c.rect(23, 0, 3, 16, "k"); c.vline(24, 0, 16, "s")                                                               // rope up
})
sprite("winch_crank", { w: 48, h: 48 }, (c) => {
  c.line(24, 26, 24 + 13, 26 - 9, "k", 3); c.line(24, 26, 37, 17, "z")
  c.rect(36, 10, 5, 9, "k"); c.rect(37, 11, 3, 7, "r"); c.vline(37, 11, 7, "y"); c.vline(39, 12, 6, "R")             // grip
  c.circ(24, 26, 3, "k"); c.circ(24, 26, 2, "b"); c.px(23, 25, "g")
})
sprite("rope_v", { w: 4, h: 8 }, vline(0, 0, 8, "k"), vline(3, 0, 8, "k"), vline(1, 0, 8, "s"), vline(2, 0, 8, "v"),
  px(1, 2, "v"), px(2, 3, "h"), px(1, 6, "v"), px(2, 7, "h"))
sprite("hook", { w: 16, h: 24 }, (c) => {
  c.rect(5, 0, 6, 6, "k"); c.rect(6, 1, 4, 4, "c"); c.rect(7, 2, 2, 2, "k"); c.px(6, 1, "z")                       // eye
  c.rect(6, 5, 4, 8, "k"); c.rect(7, 5, 2, 8, "M"); c.vline(7, 5, 8, "S")                                          // shank
  // the curve: a thick arc opening up and to the left
  for (let y = 10; y < 24; y++) for (let x = 0; x < 16; x++) {
    const r = Math.hypot(x + 0.5 - 8, y + 0.5 - 16), a = Math.atan2(y + 0.5 - 16, x + 0.5 - 8)
    if (r > 7.5 || r < 3.5 || (a < -1.2 && a > -Math.PI + 0.25 && y < 16) || (x < 8 && y < 13)) continue
    c.px(x, y, r > 6.6 || r < 4.4 ? "k" : a < 0 ? "S" : a < 1.6 ? "M" : "O")
  }
  c.px(1, 13, "k"); c.px(2, 12, "k"); c.px(2, 13, "S")                                                             // point
})

// ---------- Drone (about 16 x 16) ----------
anim("drone_hover", { w: 14, h: 14, frames: 4, fps: 10, selout: "k" }, (c) => {
  const b = c.frame === 1 || c.frame === 2 ? 1 : 0
  // rotor on top: a blur that changes length
  c.hline([1, 3, 5, 3][c.frame], 0, [12, 8, 4, 8][c.frame], "S")
  c.vline(7, 1, 2, "O")
  // round body: slate shell lit top-left, brass band, eye on the front (right)
  c.circ(7, 8 + b, 5, "M"); c.circ(6, 7 + b, 3, "S"); c.px(5, 5 + b, "D")
  for (let x = 2; x < 13; x++) if (c.is(x, 10 + b, "MS")) c.px(x, 10 + b, "z")
  c.px(3, 11 + b, "O"); c.px(4, 12 + b, "O"); c.px(10, 12 + b, "O"); c.px(11, 11 + b, "O")
  c.circ(10, 7 + b, 2, "k"); c.px(10, 7 + b, "y"); c.px(11, 7 + b, "D")                                              // eye
  c.px(2, 13, b ? "." : "c"); c.px(12, 13, b ? "." : "c")                                                         // feet
})
anim("drone_lamp", { w: 14, h: 14, frames: 4, fps: 10 }, (c) => {
  const b = c.frame === 1 || c.frame === 2 ? 1 : 0
  c.px(10, 7 + b, "D"); c.px(11, 7 + b, "y"); c.px(12, 7 + b, "y"); c.px(13, 6 + b, "y"); c.px(13, 8 + b, "y")
})
}
