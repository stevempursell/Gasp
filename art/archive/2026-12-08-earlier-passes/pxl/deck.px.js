// GASP deck and room kit on the 16 px grid. Tiles have no automatic outline (they join edge to edge);
// their dark lines are drawn in, in the outline colour k. Light from the top left.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

// ---- Floor / deck: 16 x 16. Plank (rows 0-5) on an iron-strapped joist (rows 6-15). Walk line = row 0.
const floorBase = [
  rect(0, 0, 16, 1, "4"),            // lit top edge, the walk line
  rect(0, 1, 16, 4, "3"),
  hline(0, 2, 5, "4"), hline(9, 3, 4, "2"),   // grain that follows the plank
  rect(0, 5, 16, 1, "2"),
  rect(0, 6, 16, 1, "k"),            // gap under the plank
  rect(0, 7, 16, 9, "2"),            // joist face
  rect(0, 7, 16, 1, "3"),
  rect(0, 10, 16, 3, "c"), hline(0, 10, 16, "b"), hline(0, 12, 16, "i"),  // iron strap
  px(3, 11, "g"), px(11, 11, "g"),   // rivets
  rect(0, 15, 16, 1, "1"),
]
sprite("deck_floor_a", { w: 16, h: 16 }, ...floorBase)
sprite("deck_floor_b", { w: 16, h: 16 }, ...floorBase,   // plank butt joint
  vline(9, 1, 4, "k"), vline(10, 1, 4, "4"), px(10, 4, "3"))

// ---- Back wall: 16 x 16, two long dark planks (8 px each). Darker and flatter than anything you walk on
// or use. Three variants, so a wall of them doesn't read as bricks: mix them (mostly c).
const wallBase = [
  rect(0, 0, 16, 16, "1"),
  hline(0, 0, 16, "k"), hline(0, 1, 16, "2"),
  hline(0, 8, 16, "k"), hline(0, 9, 16, "2"),
]
const joint = (x, y) => [vline(x, y + 1, 7, "k"), vline(x + 1, y + 1, 7, "2"), px(x + 1, y + 1, "3")]
sprite("wall_planks_a", { w: 16, h: 16 }, ...wallBase, ...joint(5, 0), hline(8, 5, 7, "2"), px(9, 3, "c"))
sprite("wall_planks_b", { w: 16, h: 16 }, ...wallBase, ...joint(11, 8), hline(1, 13, 8, "2"), px(3, 11, "c"))
sprite("wall_planks_c", { w: 16, h: 16 }, ...wallBase, hline(3, 4, 9, "2"), hline(6, 13, 10, "2"))

// ---- Room post: 16 x 80 (one storey of headroom). Post body x 4-11; snaps between floor tiles.
sprite("room_post", { w: 16, h: 80 },
  rect(3, 0, 10, 80, "k"),
  rect(4, 0, 8, 80, "3"), vline(4, 0, 80, "4"), vline(5, 0, 80, "4"), vline(10, 0, 80, "2"),
  vline(7, 10, 22, "2"), vline(8, 44, 18, "4"),               // grain runs
  // iron collars top and bottom
  rect(2, 3, 12, 5, "k"), rect(3, 4, 10, 3, "c"), hline(3, 4, 10, "z"), hline(3, 6, 10, "i"), px(5, 5, "g"), px(10, 5, "g"),
  rect(2, 72, 12, 5, "k"), rect(3, 73, 10, 3, "c"), hline(3, 73, 10, "z"), hline(3, 75, 10, "i"), px(5, 74, "g"), px(10, 74, "g"))

// ---- Railing: 16 x 32, repeats. Sits on the floor's walk line (its bottom row is just above row 0).
sprite("rail", { w: 16, h: 32 },
  // top rail
  rect(0, 0, 16, 5, "k"), rect(0, 1, 16, 3, "3"), hline(0, 1, 16, "4"), hline(0, 3, 16, "2"),
  // mid rail
  rect(0, 17, 16, 4, "k"), rect(0, 18, 16, 2, "2"), hline(0, 18, 16, "3"),
  // baluster, x 6-9
  rect(5, 5, 5, 27, "k"), rect(6, 5, 3, 27, "3"), vline(6, 5, 27, "4"), vline(8, 5, 27, "2"),
  hline(4, 31, 7, "k"))
sprite("rail_end", { w: 16, h: 32 },
  rect(0, 0, 8, 5, "k"), rect(0, 1, 8, 3, "3"), hline(0, 1, 8, "4"), hline(0, 3, 8, "2"),
  rect(0, 17, 8, 4, "k"), rect(0, 18, 8, 2, "2"), hline(0, 18, 8, "3"),
  // thick end post with a brass cap
  rect(6, 2, 8, 30, "k"), rect(7, 3, 6, 29, "3"), vline(7, 3, 29, "4"), vline(8, 3, 29, "4"), vline(11, 3, 29, "2"),
  rect(5, 0, 10, 5, "k"), rect(6, 1, 8, 3, "z"), hline(6, 1, 8, "g"), hline(6, 3, 8, "b"))
}
