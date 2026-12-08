// GASP extras for the end-goal scenes: the ship's blank name sign, a wheelhouse window, the salvage crane, and a wreck.
//   name_sign 48 x 20          blank board on brass corners (the name is left to the player)
//   window_frame 48 x 40       wooden window frame with cross bars; the panes are empty, so the sky shows through
//   crane_post 16 x 48         the crane's foot on the deck; boom pivot at (8, 6)
//   crane_boom 80 x 80         lattice boom raised at 45 degrees; its foot (pivot) at (6, 73), sheave (pulley) at (72, 7)
//   wreck_hulk 256 x 240       a tilted, broken, mossy wreck drifting in the cloud (salvage scenes)
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

sprite("name_sign", { w: 48, h: 20, selout: "k" }, (c) => {
  c.rect(0, 0, 48, 20, "7"); c.hline(0, 0, 48, "5"); c.vline(0, 0, 20, "4"); c.hline(0, 19, 48, "6"); c.vline(47, 1, 19, "3")
  for (const y of [6, 13]) c.hline(1, y, 46, "3")                                       // three boards
  for (const [x, y] of [[0, 0], [44, 0], [0, 16], [44, 16]]) { c.rect(x, y, 4, 4, "z"); c.px(x + 1, y + 1, "o"); c.px(x + 2, y + 2, "b") }
  c.px(30, 9, "6"); c.px(31, 9, "6"); c.px(12, 16, "6")                                  // knots
})

sprite("window_frame", { w: 48, h: 40, selout: "k" }, (c) => {
  const bar = (x, y, w, h) => { c.rect(x, y, w, h, "3"); c.hline(x, y, w, "4"); c.vline(x, y, h, "4"); c.hline(x, y + h - 1, w, "2") }
  bar(0, 0, 48, 4); bar(0, 36, 48, 4); bar(0, 0, 4, 40); bar(44, 0, 4, 40)             // frame
  bar(22, 4, 4, 32); bar(4, 18, 40, 3)                                                    // cross bars
  c.hline(4, 37, 40, "5")                                                                 // sill catches the light
  c.line(6, 6, 10, 6, "V"); c.line(6, 7, 7, 7, "V"); c.line(28, 6, 31, 6, "V")            // glints on the glass edge
})

sprite("crane_post", { w: 16, h: 48, selout: "k" }, (c) => {
  c.rect(4, 4, 8, 40, "q"); c.vline(4, 4, 40, "S"); c.vline(11, 4, 40, "M")
  for (let y = 10; y < 44; y += 8) { c.hline(4, y, 8, "M"); c.px(5, y + 1, "V") }
  c.rect(0, 42, 16, 6, "M"); c.hline(0, 42, 16, "S"); c.hline(0, 47, 16, "p")            // foot plate
  c.circ(8, 6, 5, "z"); c.circ(8, 6, 3, "b"); c.px(6, 4, "o"); c.px(8, 6, "k")           // pivot boss
})
sprite("crane_boom", { w: 80, h: 80, selout: "k" }, (c) => {
  // two chords 6 px apart along the diagonal, lattice zigzag between them, a sheave at the tip
  const P = (t, off) => [Math.round(6 + 66 * t + off * 0.7), Math.round(73 - 66 * t + off * 0.7)]
  for (let i = 0; i <= 100; i++) {
    const t = i / 100, [ax, ay] = P(t, -3), [bx, by] = P(t, 3)
    c.px(ax, ay, "S"); c.px(ax + 1, ay, "q"); c.px(bx, by, "M"); c.px(bx + 1, by, "p")
  }
  for (let k = 0; k < 11; k++) { const [ax, ay] = P(k / 11, -3), [bx, by] = P((k + 0.5) / 11, 3); c.line(ax, ay, bx, by, "q"); const [cx, cy] = P((k + 1) / 11, -3); c.line(bx, by, cx, cy, "M") }
  c.circ(72, 7, 5, "i"); c.circ(72, 7, 4, "b"); c.circ(72, 7, 2, "z"); c.px(71, 6, "o"); c.px(72, 7, "k")   // sheave
  c.circ(6, 73, 4, "b"); c.px(5, 72, "g")                                                 // foot pin
})

// The wreck: a hull lying at a slant (bow up to the right), broken off at the stern. The side is torn open low down, so
// you see into it: a dark inside, the ribs, a sagging inner deck with a crate, and broken beams across the gap and
// sticking out of the broken stern. Moss along the top planks and hanging in strands. Lit from the top left; the belly
// and the far end sink into shadow.
sprite("wreck_hulk", { w: 256, h: 240, selout: "k" }, (c) => {
  const A = -0.5, ca = Math.cos(A), sa = Math.sin(A), ox = 14, oy = 150           // u along the hull, v down from the deck
  const L = 240, D = 76
  const toUV = (x, y) => { const dx = x - ox, dy = y - oy; return [dx * ca + dy * sa, -dx * sa + dy * ca] }
  const toXY = (u, v) => [Math.round(ox + u * ca - v * sa), Math.round(oy + u * sa + v * ca)]
  const holes = [[170, 24, 10, 8], [205, 46, 11, 8], [140, 58, 9, 6]]
  // the torn-open side: a ragged cave from the broken stern into the middle
  const cave = (u, v) => {
    const top = 20 + Math.sin(u * 0.09) * 4 + hash(Math.floor(u / 5), 1, 31) * 6
    const bot = 66 - hash(Math.floor(u / 6), 2, 31) * 8
    const end = 112 + hash(Math.floor(v / 5), 3, 31) * 16 - Math.abs(v - 42) * 0.5
    return u < end && v > top && v < bot
  }
  const bowCut = (u) => (u > L - 40 ? (u - (L - 40)) * 1.4 : 0)
  const sternRag = (u, v) => u < 14 + hash(Math.floor(v / 5), 2, 5) * 18
  for (let y = 0; y < 240; y++) for (let x = 0; x < 256; x++) {
    const [u, v] = toUV(x + 0.5, y + 0.5)
    // deckhouse on top
    if (u > 120 && u < 176 && v > -34 && v < 0) {
      const wu = (u - 124) % 16, wv = v + 26
      let k = v < -32 ? "6" : wv > 0 && wv < 12 && wu > 2 && wu < 11 && u < 170 ? "k" : ((v | 0) % 8 === 0 ? "1" : u < 130 ? "6" : "2")
      if (k !== "k" && hash(u >> 3, v >> 2, 3) < 0.25) k = v < -20 ? "j" : "f"
      c.px(x, y, k); continue
    }
    if (u > 100 && u < 106 && v > -26 && v < 0) { c.px(x, y, u < 102 ? "6" : "1"); continue }     // a stump of a mast
    if (v < -8 && v > -14 && u > 8 && u < L - 8 && (Math.floor(u) % 14 < 2 || v < -12) && hash(u >> 4, 1, 9) > 0.25) { c.px(x, y, v < -12 ? "2" : "1"); continue }  // broken rail
    if (u < 0 || u > L || v < 0 || v > D - bowCut(u) || sternRag(u, v)) continue
    // inside the torn side: dark, with ribs and an inner deck
    if (cave(u, v)) {
      let k = v < 34 ? "1" : "k"
      const ru = Math.floor(u) % 16
      if (ru < 3) k = ru === 0 ? "6" : "2"                                                   // ribs, lit on their left
      if (Math.abs(v - (44 + Math.sin(u * 0.05) * 3)) < 2) k = v < 44 + Math.sin(u * 0.05) * 3 ? "3" : "2"   // sagging inner deck
      c.px(x, y, k); continue
    }
    const inHole = holes.some(([hu, hv, hw, hh]) => ((u - hu) / hw) ** 2 + ((v - hv) / hh) ** 2 < 1 + (hash(u >> 2, v >> 2, 4) - 0.5) * 0.6)
    if (inHole) { c.px(x, y, Math.floor(u) % 18 < 3 ? "2" : "k"); continue }
    // outer planks: light at the top, darker down the belly and towards the far end
    const r = Math.floor(v) % 8, depth = v / D + Math.max(0, u - 150) / 300
    let k = r === 7 ? "1" : r === 0 ? (depth < 0.4 ? "7" : "6") : depth < 0.25 ? "3" : depth < 0.5 ? "6" : depth < 0.75 ? "2" : "1"
    if (Math.floor(u + Math.floor(v / 8) * 23) % 37 === 0) k = "1"                        // plank butt joints
    if (v < 14 && hash(u >> 2, v >> 1, 6) < 0.55 - v * 0.03) k = hash(u, v, 7) < 0.4 ? "j" : "f"   // moss on the top planks
    else if (hash(u >> 4, v >> 4, 8) < 0.12) k = r === 0 ? "J" : r === 7 ? "I" : depth < 0.5 ? "J" : "I"   // old iron patches
    else if (v > 30 && hash(u >> 2, 1, 9) < 0.12 && (Math.floor(u) & 3) === 1 && (Math.floor(v) & 1)) k = "6"   // rust weeping down the planks
    // the cave's lip: broken plank ends catch the light above it, sit in shadow below
    if (cave(u, v + 2) || cave(u + 2, v)) k = "4"
    if (cave(u, v - 2)) k = "1"
    if (v > D - bowCut(u) - 3) k = "k"
    c.px(x, y, k)
  }
  // a crate on the inner deck, tipped with the hull
  for (let du = 0; du < 12; du++) for (let dv = 0; dv < 10; dv++) {
    const [x, y] = toXY(70 + du, 33 + dv)
    c.px(x, y, du === 0 || dv === 0 ? "4" : du === 11 || dv === 9 ? "2" : dv === 4 ? "6" : "3")
  }
  // broken beams: across the gap, and splintered ends poking out of the broken stern
  const beam = (u0, v0, u1, v1) => {
    const [x0, y0] = toXY(u0, v0), [x1, y1] = toXY(u1, v1)
    c.line(x0, y0, x1, y1, "3"); c.line(x0, y0 + 1, x1, y1 + 1, "2")
  }
  beam(30, 24, 62, 60); beam(84, 22, 104, 50); beam(48, 64, 70, 40)
  for (const [v0, len] of [[10, 16], [28, 22], [48, 12], [62, 18]]) {
    const u0 = 16 + hash(Math.floor(v0 / 5), 2, 5) * 18
    beam(u0, v0, u0 - len, v0 + len * 0.15)
    const [tx, ty] = toXY(u0 - len, v0 + len * 0.15); c.px(tx, ty, "5")                // pale splintered tip
  }
  // moss hanging in strands: off the deck edge, off the cave's top, and off the keel
  const strands = []
  for (let u = 20; u < 220; u += 7) strands.push([u, 0.5, 4 + Math.floor(hash(u, 1, 12) * 8)])
  for (let u = 20; u < 110; u += 6) strands.push([u, 20 + Math.sin(u * 0.09) * 4 + hash(Math.floor(u / 5), 1, 31) * 6 + 1, 5 + Math.floor(hash(u, 2, 12) * 12)])
  for (let u = 34; u < 200; u += 13) strands.push([u + Math.floor(hash(u, 4, 12) * 6), D - bowCut(u), 3 + Math.floor(hash(u, 3, 12) * 12)])
  for (const [u, v, n] of strands) {
    if (hash(u, Math.floor(v), 13) < 0.35) continue
    const [x, y] = toXY(u, v)
    for (let i = 0; i < n; i++) c.px(x + (i > n / 2 && hash(u, i, 14) < 0.3 ? 1 : 0), y + i, i === n - 1 ? "j" : i % 3 === 0 ? "f" : "e")
  }
})
}
