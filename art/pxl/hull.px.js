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
// A riveted patch plate (repairs): slate iron, lit top-left.
function patch(c, x, y, w, h) {
  c.rect(x, y, w, h, "k"); c.rect(x + 1, y + 1, w - 2, h - 2, "M")
  c.hline(x + 1, y + 1, w - 2, "S"); c.vline(x + 1, y + 1, h - 2, "S"); c.hline(x + 1, y + h - 2, w - 2, "O"); c.vline(x + w - 2, y + 2, h - 3, "O")
  c.px(x + 2, y + 2, "k"); c.px(x + w - 3, y + 2, "k"); c.px(x + 2, y + h - 3, "k"); c.px(x + w - 3, y + h - 3, "k")
}
function porthole(c, cx, cy) {
  c.circ(cx, cy, 5, "k"); c.circ(cx, cy, 4, "z"); c.circ(cx, cy, 3, "k"); c.circ(cx, cy, 2, "O")
  c.px(cx - 4, cy - 1, "g"); c.px(cx - 3, cy - 3, "g"); c.px(cx - 1, cy - 4, "g")   // lit rim
  c.px(cx - 1, cy - 1, "S")                                                           // glint
}

// ---- Middle bay, closed: 48 x 112. Variants keep a long hull from repeating.
sprite("hull_bay", { w: 48, h: HH }, (c) => hull(c, 48, () => true, 0, true, true))
sprite("hull_bay_porthole", { w: 48, h: HH }, (c) => { hull(c, 48, () => true, 1, true, true); porthole(c, 24, 62) })
sprite("hull_bay_patch", { w: 48, h: HH }, (c) => { hull(c, 48, () => true, 2, true, true); patch(c, 8, 50, 18, 14) })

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
  porthole(c, 50, 54)
  // propeller mount: an iron bearing under the stern
  c.circ(44, 100, 6, "k"); c.circ(44, 100, 5, "c"); c.circ(43, 99, 3, "b"); c.circ(44, 100, 1, "k"); c.px(42, 97, "z")
})

// ---- Bow (right end): 96 x 112. Rises to a prow; the scoop hose socket sits low on its face.
// Scoop hose socket: (70, 72), the collar's centre.
const bowEdge = (y) => 95 - Math.round(62 * Math.pow(y / 111, 1.6))
sprite("hull_bow", { w: 96, h: HH }, (c) => {
  hull(c, 96, (x, y) => x <= bowEdge(y), 4, true, false)
  patch(c, 30, 40, 16, 12)
  // hose collar on the bow
  c.circ(70, 72, 6, "k"); c.circ(70, 72, 5, "b"); c.circ(69, 71, 3, "z"); c.circ(70, 72, 2, "k"); c.px(67, 69, "g")
  // a brass prow cap
  c.rect(84, 0, 12, 5, "k"); c.rect(85, 1, 10, 3, "z"); c.hline(85, 1, 10, "g")
})
}
