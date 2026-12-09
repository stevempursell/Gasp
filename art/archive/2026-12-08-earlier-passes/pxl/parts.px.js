// GASP parts Dev D found missing: ladders, crane beam/trolley/pulley, propeller and engine, forge, stores ledger.
// 16 px grid, 96 px storeys, light from the top left. Usable handles are signal red (r/R), like the valve wheel.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

// ---- Ladders. Climbing from a lower walk line (Y + 96) to an upper one (Y):
//   ladder_top    16 x 32 at (x, Y - 16): hand grips curl above the upper floor, rows 16-31 pass through the floor slab
//   ladder_mid    16 x 16, repeat at Y + 16, Y + 32, Y + 48, Y + 64
//   ladder_bottom 16 x 16 at (x, Y + 80): feet on the lower walk line (bottom row)
//   deck_hatch    16 x 16: a floor tile with the opening the ladder passes through (use in place of deck_floor_*)
// Rails at x 2-4 and 11-13, rungs every 8 px. The player's climb anim lines up with the ladder at the frame's x 8.
const rail = (c, y0, y1) => { for (let y = y0; y <= y1; y++) { c.px(2, y, "4"); c.px(3, y, "3"); c.px(4, y, "2"); c.px(11, y, "4"); c.px(12, y, "3"); c.px(13, y, "2") } }
const rung = (c, y) => { c.hline(5, y, 6, "3"); c.hline(5, y + 1, 6, "1") }
sprite("ladder_mid", { w: 16, h: 16 }, (c) => { rail(c, 0, 15); rung(c, 3); rung(c, 11) })
sprite("ladder_bottom", { w: 16, h: 16 }, (c) => {
  rail(c, 0, 13); rung(c, 3); rung(c, 11)
  for (const x of [1, 10]) { c.rect(x, 14, 5, 2, "1"); c.hline(x, 14, 5, "2") }             // feet
})
sprite("ladder_top", { w: 16, h: 32 }, (c) => {
  rail(c, 4, 31); rung(c, 19); rung(c, 27); rung(c, 11)
  for (const x of [2, 11]) { c.px(x + 1, 2, "4"); c.px(x + 2, 3, "3"); c.px(x, 3, "4"); c.px(x + 1, 1, "4"); c.px(x + 2, 1, "3"); c.px(x + 3, 2, "2") }   // curled grips
  c.px(3, 0, "g"); c.px(12, 0, "g")                                                       // brass caps
})
sprite("deck_hatch", { w: 16, h: 16 }, (c) => {
  c.rect(0, 0, 16, 16, "k"); c.hline(0, 0, 16, "4"); c.hline(0, 1, 16, "3")              // lip of the floor
  c.rect(1, 2, 14, 13, "i"); c.hline(1, 2, 14, "1")                                        // the dark opening
  c.vline(0, 0, 16, "2"); c.vline(15, 0, 16, "2"); c.hline(0, 15, 16, "1")
})

// ---- Crane: a riveted iron beam (tiles sideways), a trolley that runs on its lower flange, a pulley block.
//   crane_beam 16 x 16 repeats; crane_beam_end 16 x 16 (right-handed; flip x for a left end), bracket to the wall
//   crane_trolley 32 x 16: stamp at (beam x, beam y + 6); its wheels ride the beam's lower flange; rope drops from (16, 15)
//   crane_pulley 16 x 16: rope ties on at (8, 0); hook hangs from (8, 15); sheave centre (8, 7) turns
const beamRows = (c, x0, x1) => {
  for (let x = x0; x < x1; x++) {
    c.px(x, 0, "S"); c.px(x, 1, "q"); c.px(x, 2, "O")                                    // top flange
    c.px(x, 7, "q"); c.px(x, 8, "M"); c.px(x, 9, "O")                                    // bottom flange
    for (let y = 3; y < 7; y++) c.px(x, y, "N")                                           // web, in shadow
  }
  for (let x = x0; x < x1; x += 8) { c.line(x, 3, x + 3, 6, "M"); c.line(x + 4, 6, x + 7, 3, "M") }   // lattice
  for (let x = x0 + 2; x < x1; x += 4) { c.px(x, 1, "V"); c.px(x, 8, "q") }             // rivets
}
sprite("crane_beam", { w: 16, h: 16 }, (c) => beamRows(c, 0, 16))
sprite("crane_beam_end", { w: 16, h: 16 }, (c) => {
  beamRows(c, 0, 12)
  c.rect(12, 0, 4, 16, "M"); c.vline(12, 0, 16, "q"); c.vline(15, 0, 16, "O")             // wall plate
  c.line(4, 10, 12, 15, "O"); c.line(4, 9, 12, 14, "q")                                  // brace under the beam
  c.px(13, 2, "V"); c.px(13, 13, "V")
})
sprite("crane_trolley", { w: 32, h: 16, selout: "k" }, (c) => {
  for (const x of [6, 22]) { c.circ(x, 3, 3, "i"); c.circ(x, 3, 2, "b"); c.px(x - 1, 2, "z"); c.px(x, 3, "k") }   // wheels on the flange
  c.rect(3, 6, 26, 6, "M"); c.hline(3, 6, 26, "q"); c.hline(3, 11, 26, "O"); c.vline(3, 6, 6, "q")   // carriage
  for (let x = 6; x < 28; x += 5) c.px(x, 8, "S")
  c.rect(13, 12, 6, 3, "O"); c.hline(13, 12, 6, "M"); c.px(16, 14, "k")                   // rope eye
})
sprite("crane_pulley", { w: 16, h: 16, selout: "k" }, (c) => {
  c.rect(2, 2, 12, 11, "O"); c.vline(2, 2, 11, "q"); c.hline(2, 2, 12, "M")               // cheeks
  c.circ(8, 7, 4, "b"); c.circ(8, 7, 3, "z"); c.circ(8, 7, 1, "k"); c.px(6, 5, "g")        // sheave
  c.vline(8, 0, 2, "x"); c.rect(6, 13, 4, 3, "M"); c.px(8, 15, "k")                       // rope in, eye out
})

// ---- Propeller and engine.
//   propeller 32 x 48, anim 4 frames (spinning): hub centre (16, 24) = the stern's propeller mount (44, 100),
//     so stamp it at (stern x + 28, stern y + 76). propeller_broken: same size and hub, one blade snapped.
//   engine_housing 48 x 64: stands on the walk line; drive shaft leaves the left side, axis y 48; exhaust stack on top.
//   engine_glow 48 x 64: the furnace grille lit (same origin); engine_smoke 16 x 24 anim 4 frames at (30, -24).
// Seen from the side, the blades turn about the shaft: frame 0 face-on (long), 1 and 3 at an angle, 2 edge-on.
const blade = (c, len, wide, up, broken) => {
  const dir = up ? -1 : 1
  for (let i = 3; i <= len; i++) {
    const w = Math.max(1, Math.round(wide * Math.sin(Math.min(1, i / len) * Math.PI) + 1))
    if (broken && i > len * 0.45) { if (i < len * 0.45 + 3) c.px(16 + (i % 2), 24 + dir * i, "1"); continue }
    for (let d = -w; d <= w; d++) c.px(16 + d, 24 + dir * i, d < -w / 2 ? "z" : d > w / 2 ? "c" : "b")
  }
}
const hub = (c) => { c.circ(16, 24, 4, "i"); c.circ(16, 24, 3, "c"); c.px(15, 23, "z"); c.px(16, 24, "k"); c.hline(0, 24, 12, "M"); c.hline(0, 25, 12, "O") }
const BLADES = [[20, 3], [14, 2], [6, 1], [14, 2]]
anim("propeller", { w: 32, h: 48, frames: 4, fps: 16, selout: "k" }, (c) => {
  const [len, wide] = BLADES[c.frame]
  blade(c, len, wide, true); blade(c, len, wide, false)
  if (c.frame % 2) for (let i = 6; i < len; i += 3) { c.px(19, 24 - i, "s"); c.px(13, 24 + i, "s") }   // motion streaks
  hub(c)
})
sprite("propeller_broken", { w: 32, h: 48, selout: "k" }, (c) => {
  blade(c, 20, 3, true, true); blade(c, 20, 3, false)
  c.px(18, 40, "B"); c.px(15, 36, "6")                                                    // rust on the bent blade
  hub(c)
})
const housing = (c) => {
  c.rect(3, 15, 42, 49, "k"); c.rect(28, 0, 12, 16, "k")                                   // outline
  c.rect(4, 16, 40, 47, "M"); c.hline(4, 16, 40, "S"); c.vline(4, 16, 48, "q"); c.vline(43, 16, 48, "O"); c.hline(4, 62, 40, "O")
  for (let x = 8; x < 42; x += 6) { c.px(x, 18, "V"); c.px(x, 61, "p") }
  c.rect(10, 26, 20, 16, "k"); c.rect(11, 27, 18, 14, "i")                                  // furnace grille
  for (let x = 13; x < 29; x += 3) c.vline(x, 27, 14, "O")
  c.circ(37, 30, 4, "k"); c.circ(37, 30, 3, "W"); c.line(37, 30, 39, 28, "R"); c.px(36, 28, "o")   // gauge
  c.rect(0, 44, 6, 8, "k"); c.rect(1, 45, 5, 6, "b"); c.hline(1, 45, 5, "z")                // shaft collar, axis y 48
  c.rect(30, 0, 8, 16, "k"); c.rect(31, 0, 6, 16, "O"); c.vline(31, 0, 16, "q"); c.rect(29, 0, 10, 3, "M"); c.hline(29, 0, 10, "S")   // exhaust stack
  c.rect(8, 48, 32, 12, "O"); for (let x = 10; x < 38; x += 4) c.vline(x, 50, 8, "N")      // cooling fins
}
sprite("engine_housing", { w: 48, h: 64 }, housing)
sprite("engine_glow", { w: 48, h: 64 }, (c) => { for (let x = 12; x < 29; x++) if ((x - 13) % 3) c.vline(x, 30, 10, x % 2 ? "C" : "y"); c.hline(12, 39, 17, "B") })
anim("engine_smoke", { w: 16, h: 24, frames: 4, fps: 6 }, (c) => {
  for (let i = 0; i < 3; i++) {
    const t = ((c.frame + i * 1.33) % 4) / 4, cx = 8 + Math.sin(t * 4 + i) * 2, cy = 22 - t * 20, r = 2 + t * 4
    for (let y = Math.floor(cy - r); y <= cy + r; y++) for (let x = Math.floor(cx - r); x <= cx + r; x++) {
      if (x < 0 || y < 0 || x > 15 || y > 23 || Math.hypot(x + 0.5 - cx, y + 0.5 - cy) > r) continue
      if ((BAYER4[y % 4][x % 4] + 0.5) / 16 > (1 - t) * 1.3) continue
      c.px(x, y, x + y < cx + cy - 1 ? "q" : "p")
    }
  }
})

// ---- Forge.
//   forge_hearth 48 x 64: stone hearth with a hood and flue; stands on the walk line. Fire pit opening x 10-37, y 36-49.
//   forge_fire 48 x 64 anim 4 frames, forge_glow 48 x 64: same origin as the hearth.
//   anvil 32 x 24: stands on the walk line; the work face is row 4, x 4-27.
//   hot_metal 16 x 8 anim 3 frames: a bar cooling, white-hot -> orange -> dull red. Lay it on the anvil at (8, -4) from its origin.
//   forge_bellows 32 x 16 (stands on the walk line beside the hearth) + forge_bellows_handle 24 x 8, the part the player
//     uses: red grip at its free end; pivot (2, 4) on the bellows' hinge at (28, 4); the game rocks it.
sprite("forge_hearth", { w: 48, h: 64, selout: "k" }, (c) => {
  for (let y = 30; y < 64; y++) for (let x = 2; x < 46; x++) {                                // stone body
    const row = Math.floor((y - 30) / 6), off = row % 2 ? 6 : 0, joint = (x + off) % 12 === 0 || (y - 30) % 6 === 0
    c.px(x, y, joint ? "I" : y < 34 ? "K" : x < 8 ? "K" : "J")
  }
  c.rect(10, 36, 28, 14, "k"); c.rect(11, 37, 26, 12, "1"); c.hline(11, 48, 26, "2")       // fire pit
  c.poly([6, 30, 42, 30, 34, 12, 14, 12], "M")                                             // hood
  c.line(6, 30, 14, 12, "q"); c.line(42, 30, 34, 12, "O"); c.hline(6, 29, 37, "O")
  for (let x = 12; x < 38; x += 6) c.px(x, 27, "S")
  c.rect(18, 0, 12, 12, "O"); c.vline(18, 0, 12, "q"); c.vline(29, 0, 12, "N")              // flue
  c.rect(16, 0, 16, 3, "M"); c.hline(16, 0, 16, "S")
  c.px(9, 58, "f"); c.px(10, 59, "e"); c.px(40, 34, "6")                                    // moss and a rust mark
})
anim("forge_fire", { w: 48, h: 64, frames: 4, fps: 8 }, (c) => {
  for (let x = 12; x < 36; x++) {
    const h = 4 + Math.round(4 * Math.abs(Math.sin(x * 0.7 + c.frame * 1.9)) + 2 * Math.sin(x * 0.3 - c.frame))
    for (let i = 0; i < h; i++) c.px(x, 47 - i, i === h - 1 ? "B" : i > h * 0.6 ? "C" : i > 1 ? "y" : "Y")
  }
  for (let x = 12; x < 36; x += 3) c.px(x, 48, (x + c.frame) % 2 ? "C" : "B")                // coals
})
sprite("forge_glow", { w: 48, h: 64 }, (c) => {
  for (let y = 30; y < 62; y++) for (let x = 0; x < 48; x++) {
    const d = Math.hypot((x + 0.5 - 24) / 26, (y + 0.5 - 44) / 16)
    if (d < 1 && d > 0.55 && (BAYER4[y % 4][x % 4] + 0.5) / 16 < (1 - d) * 0.8) c.px(x, y, "C")
  }
})
sprite("anvil", { w: 32, h: 24, selout: "k" }, (c) => {
  c.rect(4, 4, 24, 5, "M"); c.hline(4, 4, 24, "V"); c.hline(4, 5, 24, "S"); c.hline(4, 8, 24, "O")   // face
  c.poly([0, 4, 4, 4, 4, 8], "M"); c.line(0, 4, 4, 4, "S")                                  // horn
  c.rect(10, 9, 12, 7, "O"); c.vline(10, 9, 7, "M"); c.vline(21, 9, 7, "N")                // waist
  c.rect(6, 16, 20, 4, "M"); c.hline(6, 16, 20, "q"); c.hline(6, 19, 20, "O")              // foot
  c.rect(4, 20, 24, 4, "6"); c.hline(4, 20, 24, "7"); c.hline(4, 23, 24, "2")              // wooden block
})
anim("hot_metal", { w: 16, h: 8, frames: 3, fps: 1 }, (c) => {
  const [a, b, d] = [["l", "Y", "y"], ["Y", "y", "C"], ["C", "B", "R"]][c.frame]
  c.rect(1, 3, 14, 3, b); c.hline(1, 3, 14, a); c.hline(1, 5, 14, d); c.px(0, 4, d); c.px(15, 4, d)
  if (c.frame === 0) { c.px(4, 1, "Y"); c.px(10, 0, "y") }                                   // a spark or two while white-hot
})
sprite("forge_bellows", { w: 32, h: 16, selout: "k" }, (c) => {
  c.poly([2, 14, 28, 6, 28, 15, 2, 15], "w")                                               // leather folds
  for (let x = 6; x < 27; x += 5) c.line(x, 15, x, 15 - Math.round((x - 2) * 0.33), "h")
  c.rect(0, 13, 30, 3, "6"); c.hline(0, 13, 30, "7")                                       // base board
  c.rect(26, 3, 4, 3, "b"); c.px(27, 4, "g")                                                // hinge
  c.line(0, 12, 0, 8, "M"); c.px(0, 7, "q")                                                // nozzle to the hearth
})
sprite("forge_bellows_handle", { w: 24, h: 8 }, (c) => {
  c.rect(0, 2, 4, 4, "k"); c.rect(1, 3, 2, 2, "z")                                          // pivot eye
  c.hline(3, 3, 14, "4"); c.hline(3, 4, 14, "2"); c.hline(3, 2, 14, "k"); c.hline(3, 5, 14, "k")
  c.rect(17, 1, 7, 6, "k"); c.rect(18, 2, 5, 4, "R"); c.hline(18, 2, 5, "r"); c.px(18, 2, "Y")   // red grip
})

// ---- Stores ledger.
//   ledger_desk 32 x 48: a lectern standing on the walk line, its sloped top from (4, 8) to (28, 14).
//   ledger_book 24 x 12: the open ledger; stamp at desk + (4, 2).
//   ledger_ribbon 6 x 12: the red ribbon marker hanging from the book, the part the player uses (lights up);
//     stamp at desk + (20, 10). ledger_ribbon_hilite 8 x 14 is its bright outline, at desk + (19, 9).
sprite("ledger_desk", { w: 32, h: 48, selout: "k" }, (c) => {
  c.poly([2, 8, 30, 14, 30, 18, 2, 12], "3"); c.line(2, 8, 30, 14, "5"); c.line(2, 12, 30, 18, "2")   // sloped top
  c.rect(12, 18, 8, 26, "6"); c.vline(12, 18, 26, "7"); c.vline(19, 18, 26, "2")            // post
  c.rect(4, 44, 24, 4, "6"); c.hline(4, 44, 24, "7"); c.hline(4, 47, 24, "1")              // foot
  c.rect(13, 28, 6, 4, "b"); c.hline(13, 28, 6, "z"); c.px(15, 29, "k")                    // little drawer pull
})
sprite("ledger_book", { w: 24, h: 12, selout: "k" }, (c) => {
  for (let x = 0; x < 24; x++) {
    const y0 = Math.round(x * 0.25) + (x === 11 || x === 12 ? 1 : 0)                        // follows the desk's slope; sags at the spine
    for (let y = y0; y < y0 + 5; y++) c.px(x, y, x === 11 || x === 12 ? "x" : y === y0 ? "W" : "X")
    if (x % 2 === 0 && x !== 12 && x > 1 && x < 22) c.px(x, y0 + 2, "v")                    // lines of entries
  }
  for (let x = 0; x < 24; x++) c.px(x, Math.round(x * 0.25) + 5, "R")                       // red leather cover under the pages
})
sprite("ledger_ribbon", { w: 6, h: 12 }, (c) => {
  c.vline(2, 0, 9, "r"); c.vline(3, 0, 9, "R"); c.px(1, 9, "r"); c.px(4, 9, "R"); c.px(1, 10, "R"); c.px(4, 10, "R"); c.px(0, 11, "R"); c.px(5, 11, "R")
  c.px(2, 0, "Y")
})
sprite("ledger_ribbon_hilite", { w: 8, h: 14 }, (c) => {
  const ribIn = (x, y) => (x === 2 || x === 3) && y >= 0 && y < 10 || (y === 9 && (x === 1 || x === 4)) || (y === 10 && (x === 1 || x === 4)) || (y === 11 && (x === 0 || x === 5))
  for (let y = 0; y < 14; y++) for (let x = 0; x < 8; x++) {
    if (ribIn(x - 1, y - 1)) continue
    if (ribIn(x - 2, y - 1) || ribIn(x, y - 1) || ribIn(x - 1, y - 2) || ribIn(x - 1, y)) c.px(x, y, "Y")
  }
})
}
