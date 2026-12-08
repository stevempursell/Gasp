// GASP hull, on the 16 px grid. Every hull piece is 112 tall and hangs from the deck: its row 0 is the row just under
// the deck floor tiles. Rows 0-95 are one storey below deck (the hold's height); rows 96-111 are the keel band.
// Pieces join left to right: stern (80) + any number of bays (48, closed or open) + bow (96).
// The plank pattern is worked out from the piece's own columns, so seams match wherever bays meet.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

const HH = 112
const SHADE = { 1: "k", 2: "1", 3: "2", 4: "3", 5: "4", c: "i", b: "c", z: "b", g: "z", M: "O", S: "M", O: "N" }

// Outer skin at (x, y): planked strakes 8 px tall, iron bands, rivets, and a darker belly. x is piece-local.
function skin(x, y, seed) {
  if (y < 4) return y === 0 ? "4" : y === 3 ? "k" : "3"                    // gunwale rail under the deck
  if (y >= 32 && y < 36) return y === 32 ? "z" : y === 35 ? "i" : (x % 8 === 4 ? "g" : "c")   // iron band
  if (y >= 92 && y < 96) return y === 92 ? "z" : y === 95 ? "i" : (x % 8 === 4 ? "g" : "c")
  if (y >= 96) return y === 96 ? "2" : (y + Math.floor(x / 4)) % 9 === 0 ? "i" : "1"         // keel band
  const strake = Math.floor((y - 4) / 8), r = (y - 4) % 8
  if (r === 7) return "1"                                                  // seam
  const joint = (strake * 19 + seed * 7) % 48
  if (x % 48 === joint) return "1"                                         // butt joint
  if (x % 48 === (joint + 1) % 48) return r === 0 ? "4" : "3"
  return r === 0 ? "3" : y > 60 ? "2" : r === 1 && x % 13 < 6 ? "3" : "2"   // lit top edge; lower strakes darker
}
// Draw a hull piece: inside(x, y) says what is hull; edges facing out get the outline (left/right joins don't).
function hull(c, w, inside, seed, joinL, joinR) {
  for (let y = 0; y < HH; y++) for (let x = 0; x < w; x++) {
    if (!inside(x, y)) continue
    const out = (dx, dy) => {
      const nx = x + dx, ny = y + dy
      if (nx < 0 && joinL) return false
      if (nx >= w && joinR) return false
      if (ny < 0) return false
      return nx < 0 || nx >= w || ny >= HH || !inside(nx, ny)
    }
    if (out(1, 0) || out(-1, 0) || out(0, 1)) { c.px(x, y, "k"); continue }
    let k = skin(x, y, seed)
    if (out(1, 1) || out(0, 2) || out(1, 2)) k = SHADE[k] || k               // the curve's underside turns away from the light
    c.px(x, y, k)
  }
}
// A riveted patch plate (repairs): dull grey iron, lit top-left, rivets round the edge, a rust run under it.
function patch(c, x, y, w, h, seed = 0, inside) {
  const ok = (px, py) => !inside || inside(px, py)
  const P = (px, py, k) => { if (ok(px, py)) c.px(px, py, k) }
  for (let py = y; py < y + h; py++) for (let px = x; px < x + w; px++) {
    let k = px === x || py === y || px === x + w - 1 || py === y + h - 1 ? "k"
      : py === y + 1 || px === x + 1 ? "K" : py === y + h - 2 || px === x + w - 2 ? "I" : "J"
    if (k === "J" && hash((px - x) >> 2, (py - y) >> 2, seed + 5) < 0.2) k = hash(px >> 2, py, seed) < 0.5 ? "I" : "x"   // dents and grime
    P(px, py, k)
  }
  for (let px = x + 3; px < x + w - 2; px += 4) { P(px, y + 2, "K"); P(px, y + h - 3, "I") }   // rivets
  for (let py = y + 6; py < y + h - 4; py += 4) { P(x + 2, py, "K"); P(x + w - 3, py, "I") }
  if (hash(seed, 3, 9) < 0.7) { const rx = x + 3 + Math.floor(hash(seed, 4, 9) * (w - 6)); for (let i = 0; i < 6; i++) if (i % 2 === 0 || i < 3) P(rx, y + h + i, i < 2 ? "B" : "6") }
}
// Old, repaired planking laid over a hull piece: grey plates, a sun-bleached or dark replacement plank, a small hole,
// rust running from the iron bands, moss at the keel. Placed from a seed, kept 3 px off the joining edges so bays tile.
function wearHull(c, w, seed, inside, rows = [4, 92]) {
  const ok = (x, y) => x >= 3 && x < w - 3 && y >= rows[0] && y < rows[1] && inside(x, y) && inside(x + 2, y) && inside(x - 2, y) && inside(x, y + 2)
  // mismatched planks: a strake section in a different wood
  for (let i = 0; i < 2; i++) {
    const st = Math.floor(hash(i, 1, seed) * 10), y0 = 4 + st * 8, x0 = 3 + Math.floor(hash(i, 2, seed) * (w - 20)), len = 12 + Math.floor(hash(i, 3, seed) * 14)
    const pal = hash(i, 4, seed) < 0.5 ? ["x", "v", "w"] : ["6", "2", "1"]
    if (y0 >= 32 && y0 < 36) continue
    for (let y = y0; y < y0 + 7; y++) for (let x = x0; x < Math.min(w - 3, x0 + len); x++) if (ok(x, y)) c.px(x, y, y === y0 ? pal[0] : y === y0 + 6 ? pal[2] : pal[1])
    if (ok(x0 + 1, y0 + 3)) { c.px(x0 + 1, y0 + 3, "S"); c.px(Math.min(w - 4, x0 + len - 2), y0 + 3, "S") }   // nails
  }
  // grey riveted plates
  const n = 1 + Math.floor(hash(0, 5, seed) * 1.8) + (w > 48 ? 1 : 0)
  for (let i = 0; i < n; i++) {
    const pw = 18 + Math.floor(hash(i, 6, seed) * 14), ph = 14 + Math.floor(hash(i, 7, seed) * 8)
    const px = 3 + Math.floor(hash(i, 8, seed) * Math.max(1, w - pw - 6)), py = 8 + Math.floor(hash(i, 9, seed) * 60)
    if (ok(px, py) && ok(px + pw - 1, py + ph - 1) && ok(px, py + ph - 1) && ok(px + pw - 1, py)) patch(c, px, py, pw, ph, seed * 3 + i, ok)
  }
  // rust running down from the iron bands
  for (const by of [36, 96]) for (let x = 4; x < w - 4; x += 8) {
    if (hash(x, by, seed) > 0.35) continue
    const L = 3 + Math.floor(hash(x, by + 1, seed) * 7)
    for (let i = 0; i < L; i++) if (ok(x, by + i) && (i < 3 || i % 2 === 0)) c.px(x, by + i, i < 2 ? "B" : "6")
  }
  // a small hole, patched with nothing yet
  if (hash(1, 11, seed) < 0.5) {
    const hx = 6 + Math.floor(hash(1, 12, seed) * (w - 14)), hy = 44 + Math.floor(hash(1, 13, seed) * 36)
    if (ok(hx, hy) && ok(hx + 4, hy + 3)) { c.rect(hx, hy, 5, 3, "k"); c.px(hx + 1, hy + 3, "k"); c.px(hx + 3, hy - 1, "k"); c.hline(hx, hy - 1, 2, "4"); c.px(hx + 4, hy + 3, "4") }
  }
  // moss at the keel band
  for (let x = 3; x < w - 3; x++) if (hash(x >> 1, 14, seed) < 0.3 && inside(x, 97)) { c.px(x, 97, "f"); if (hash(x, 15, seed) < 0.5 && inside(x, 98)) c.px(x, 98, "e") }
}
function porthole(c, cx, cy) {
  c.circ(cx, cy, 5, "k"); c.circ(cx, cy, 4, "z"); c.circ(cx, cy, 3, "k"); c.circ(cx, cy, 2, "O")
  c.px(cx - 4, cy - 1, "g"); c.px(cx - 3, cy - 3, "g"); c.px(cx - 1, cy - 4, "g")   // lit rim
  c.px(cx - 1, cy - 1, "S")                                                           // glint
}

// ---- Middle bay, closed: 48 x 112. Variants keep a long hull from repeating.
const ALL = () => true
sprite("hull_bay", { w: 48, h: HH }, (c) => { hull(c, 48, ALL, 0, true, true); wearHull(c, 48, 21, ALL) })
sprite("hull_bay_porthole", { w: 48, h: HH }, (c) => { hull(c, 48, ALL, 1, true, true); wearHull(c, 48, 22, (x, y) => Math.hypot(x - 24, y - 62) > 9); porthole(c, 24, 62) })
sprite("hull_bay_patch", { w: 48, h: HH }, (c) => { hull(c, 48, ALL, 2, true, true); wearHull(c, 48, 23, ALL); patch(c, 8, 50, 18, 14, 7); patch(c, 26, 14, 16, 12, 8) })

// ---- Middle bay, open (the cutaway): 48 x 112. Rows 0-79 show the hold's inside, the hold floor's walk line is
// row 80, and rows 96-111 are the same keel band as a closed bay, so open and closed bays line up.
sprite("hull_bay_open", { w: 48, h: HH }, (c) => {
  hull(c, 48, () => true, 0, true, true)
  // inside wall: dark planks, darker than any room's back wall
  for (let y = 0; y < 80; y++) for (let x = 0; x < 48; x++) {
    const r = y % 8
    c.px(x, y, r === 0 ? "k" : r === 1 ? "c" : (x + Math.floor(y / 8) * 17) % 48 === 0 ? "k" : "i")
  }
  // a rib (the hull's frame) on the bay's left edge, so open bays side by side show one rib every 48 px
  c.rect(0, 0, 6, 80, "k"); c.rect(0, 0, 5, 80, "2"); c.vline(0, 0, 80, "3"); c.vline(4, 0, 80, "1")
  // hold floor: planks on the bottom plating, walk line at row 80
  c.hline(0, 80, 48, "4"); c.rect(0, 81, 48, 4, "3"); c.hline(0, 85, 48, "2"); c.hline(0, 86, 48, "k")
  c.rect(0, 87, 48, 5, "1"); c.hline(0, 87, 48, "2")
  for (let x = 13; x < 48; x += 24) { c.vline(x, 81, 4, "k"); c.vline(x + 1, 81, 4, "4") }
  for (let x = 4; x < 44; x += 8) if (hash(x, 96, 26) < 0.35) for (let i = 0; i < 5; i++) if (i < 3 || i % 2 === 0) c.px(x, 96 + i, i < 2 ? "B" : "6")
  for (let x = 3; x < 45; x++) if (hash(x >> 1, 14, 26) < 0.3) c.px(x, 97, "f")
})
// Daylight from a hatch: a solid trapezoid 48 x 80 in one colour, to use as a Godot light texture or an additive
// overlay at low strength. The overview shows it as a light layer (the wall stepped one shade lighter).
const shaftIn = (x, y) => Math.abs(x + 0.5 - 24) < 9 + y * 0.15
sprite("hold_light_shaft", { w: 48, h: 80 }, (c) => { for (let y = 0; y < 80; y++) for (let x = 0; x < 48; x++) if (shaftIn(x, y)) c.px(x, y, "D") })

// ---- Stern (left end): 80 x 112. Curves up from the keel; a porthole and the propeller mount.
// Propeller mount socket: (44, 100), the hub's centre.
const sternIn = (x, y) => x >= Math.round(52 * Math.pow(Math.max(0, y - 20) / 91, 1.7)) - (y < 4 ? 4 : 0)
sprite("hull_stern", { w: 80, h: HH }, (c) => {
  hull(c, 80, (x, y) => sternIn(x, y) && y < HH, 3, false, true)
  wearHull(c, 80, 24, (x, y) => sternIn(x - 2, y) && Math.hypot(x - 50, y - 54) > 8 && Math.hypot(x - 44, y - 100) > 8)
  porthole(c, 50, 54)
  // propeller mount: an iron bearing under the stern
  c.circ(44, 100, 6, "k"); c.circ(44, 100, 5, "c"); c.circ(43, 99, 3, "b"); c.circ(44, 100, 1, "k"); c.px(42, 97, "z")
})

// ---- Bow (right end): 96 x 112. Rises to a prow; the scoop hose socket sits low on its face.
// Scoop hose socket: (70, 72), the collar's centre.
const bowEdge = (y) => 95 - Math.round(62 * Math.pow(y / 111, 1.6))
sprite("hull_bow", { w: 96, h: HH }, (c) => {
  hull(c, 96, (x, y) => x <= bowEdge(y), 4, true, false)
  wearHull(c, 96, 25, (x, y) => x <= bowEdge(y) - 3 && Math.hypot(x - 70, y - 72) > 9)
  patch(c, 30, 40, 16, 12, 9)
  // hose collar on the bow
  c.circ(70, 72, 6, "k"); c.circ(70, 72, 5, "b"); c.circ(69, 71, 3, "z"); c.circ(70, 72, 2, "k"); c.px(67, 69, "g")
  // a brass prow cap
  c.rect(84, 0, 12, 5, "k"); c.rect(85, 1, 10, 3, "z"); c.hline(85, 1, 10, "g")
})
}
