// GASP crate kit. Three bodies on the 16 px grid: small 32 x 32 (light), wide 48 x 32, big 48 x 48 (heavy, iron
// banded). Each crate is stacked from sprites on one origin, back to front:
//   crate_<size>_back (inside boards) -> contents (item_* sprites, 16 x 16, placed inside by the game)
//   -> crate_<size>_front (corner posts, rails, slats with gaps you can see the contents through)
//   -> crate_<size>_lid (closed) or crate_<size>_lid_open (anim: prise, lift, lean)
//   -> crate_<size>_handle (rope grips on both sides; its own sprite so the game can highlight it).
// The bottom row sits on the floor. Rope point for the hook: top middle (w/2, 0).
include("palette.px.js")
{ // (block scope: files that include each other share one scope)
const SIZES = { small: [32, 32, false], wide: [48, 32, false], big: [48, 48, true] }

for (const [size, [w, h, heavy]] of Object.entries(SIZES)) {
  // inside: dark boards
  sprite(`crate_${size}_back`, { w, h }, (c) => {
    c.rect(0, 4, w, h - 4, "k"); c.rect(1, 5, w - 2, h - 6, "1")
    for (let y = 9; y < h - 1; y += 6) c.hline(1, y, w - 2, "k")
    c.hline(1, 5, w - 2, "2")
  })
  // front: posts, rails, slats with gaps. Lit from the top left.
  sprite(`crate_${size}_front`, { w, h }, (c) => {
    const slat = (y, hgt) => {
      c.rect(0, y, w, hgt, "k"); c.rect(1, y + 1, w - 2, hgt - 2, "3"); c.hline(1, y + 1, w - 2, "4"); c.hline(1, y + hgt - 2, w - 2, "2")
    }
    slat(4, 6); slat(h - 6, 6)                                            // top and bottom rails
    for (let y = 14; y < h - 10; y += 10) slat(y, 5)                       // slats, 5 px gaps between
    for (const px0 of [0, w - 5]) {                                       // corner posts
      c.rect(px0, 4, 5, h - 4, "k"); c.rect(px0 + 1, 5, 3, h - 6, "3"); c.vline(px0 + 1, 5, h - 6, "4"); c.vline(px0 + 3, 5, h - 6, "2")
      c.px(px0 + 2, 7, "c"); c.px(px0 + 2, h - 4, "c")                    // nails
    }
    // stencil mark on the top rail: a small arrow (this way up)
    c.vline(w / 2, 5, 4, "1"); c.px(w / 2 - 1, 6, "1"); c.px(w / 2 + 1, 6, "1")
    if (heavy) for (const by of [9, h - 11]) {                             // iron bands on the heavy crate
      c.rect(0, by, w, 4, "k"); c.rect(1, by + 1, w - 2, 2, "c"); c.hline(1, by + 1, w - 2, "M")
      for (let x = 3; x < w - 2; x += 8) c.px(x, by + 2, "S")
    }
  })
  // lid: one plank across the top, 1 px proud on each side
  const lid = (c) => { c.rect(0, 0, w, 5, "k"); c.rect(1, 1, w - 2, 3, "3"); c.hline(1, 1, w - 2, "4"); c.hline(1, 3, w - 2, "2"); c.px(3, 2, "c"); c.px(w - 4, 2, "c") }
  sprite(`_crate_${size}_lid_plank`, { w, h: 5 }, lid)
  sprite(`crate_${size}_lid`, { w, h }, lid)
  // lid coming off: prised up at the right, lifted clear, then leaning against the left side on the floor.
  // This anim is (w + 12) x (h + 12); its origin is 12 px left of and 12 px above the crate's origin.
  anim(`crate_${size}_lid_open`, { w: w + 12, h: h + 12, frames: 3, fps: 4, loop: false, selout: "k" }, (c) => {
    const [x0, y0, x1, y1] = [[13, 14, 10 + w, 9], [13, 6, 10 + w, 4], [4, 10 + h, 9, 16 + h - w]][c.frame]
    c.line(x0, y0, x1, y1, "3", 3); c.line(x0, y0 - 1, x1, y1 - 1, "4")
  })
  // rope grips, both sides at mid height
  sprite(`crate_${size}_handle`, { w, h }, (c) => {
    const y = Math.round(h / 2) - 2
    for (const x of [-1, w - 5]) {
      c.rect(x + 1, y - 1, 5, 7, "k"); c.rect(x + 2, y, 3, 5, "s"); c.rect(x + 3, y + 1, 1, 3, "k")
      c.vline(x + 4, y, 5, "v"); c.hline(x + 2, y + 4, 3, "v"); c.px(x + 2, y, "E")
    }
  })
}

// ---- Loose items, 16 x 16, outlined. Contents shown inside crates, and what spills when one opens.
const ITEM = (name, ...items) => sprite(name, { w: 14, h: 14, selout: "k" }, ...items)    // 16 x 16 with the outline
ITEM("item_apples",
  circ(7, 5, 3, "R"), circ(4, 9, 3, "k"), circ(10, 9, 3, "k"), circ(4, 9, 2, "r"), circ(10, 9, 2, "r"), px(3, 7, "y"), px(9, 7, "y"),
  px(3, 8, "y"), px(6, 4, "y"), px(9, 8, "r"), vline(7, 1, 2, "2"), px(8, 1, "v"), px(11, 11, "k"), px(5, 12, "R"))
ITEM("item_bottles",
  rect(1, 5, 4, 9, "O"), rect(2, 2, 2, 3, "O"), px(2, 1, "c"), px(3, 1, "c"), vline(1, 6, 6, "M"), px(1, 6, "S"),
  rect(6, 4, 4, 10, "3"), rect(7, 1, 2, 3, "3"), px(7, 0, "c"), px(8, 0, "c"), vline(6, 5, 7, "4"), px(6, 5, "5"),
  rect(11, 6, 3, 8, "v"), px(12, 4, "v"), px(12, 5, "v"), px(12, 3, "c"), vline(11, 7, 5, "s"), rect(7, 8, 2, 3, "D"))
ITEM("item_books",
  rect(0, 9, 14, 5, "R"), hline(0, 9, 14, "r"), hline(1, 11, 12, "D"),
  rect(1, 4, 12, 5, "M"), hline(1, 4, 12, "S"), hline(2, 6, 10, "D"),
  rect(2, 0, 10, 4, "4"), hline(2, 0, 10, "5"), hline(3, 2, 8, "D"))
ITEM("item_fish",
  ellipse(6, 7, 6, 3, "S"), ellipse(6, 8, 5, 2, "M"), poly([11, 7, 14, 3, 14, 12], "M"), px(12, 6, "S"),
  px(2, 6, "k"), px(3, 6, "N"), hline(4, 5, 5, "D"), line(5, 9, 9, 9, "O"))
ITEM("item_scrap",
  poly([0, 10, 7, 6, 9, 9, 3, 14], "M"), line(1, 10, 6, 7, "S"),
  rect(8, 2, 4, 9, "c"), vline(8, 2, 9, "b"), px(10, 4, "k"), px(10, 8, "k"),
  circ(11, 12, 2, "z"), px(11, 12, "k"), px(10, 11, "g"), line(2, 3, 6, 1, "2", 2))
}
