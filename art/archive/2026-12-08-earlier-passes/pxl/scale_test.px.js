// GASP scale test (step 1): the player, a deck strip, a room corner and pipe, together on the 16 px grid.
// 192 x 112 = 12 x 7 tiles. Roof row y 0-15, room headroom y 16-95 (80 px), deck y 96-111.
include("palette.px.js")
include("player.px.js")
include("deck.px.js")
include("pipe.px.js")

const T = 16
scene("scale_test", { w: 192, h: 112, bg: "O" },
  layer("sky", grad(0, 0, 192, 112, "NOM", "v", 0.6)),
  layer("clouds", (c) => {                            // warm cloud bank behind the deck, lit from the top left
    const puffs = [[122, 84, 10], [138, 76, 12], [154, 72, 9], [168, 78, 12], [184, 70, 10], [198, 80, 12], [106, 92, 9], [150, 92, 16], [186, 96, 14]]
    const inside = (x, y) => puffs.some(([px, py, r]) => Math.hypot(x - px, y - py) <= r)
    for (let y = 40; y < 112; y++) for (let x = 90; x < 192; x++) {
      if (!inside(x, y)) continue
      const k = !inside(x - 2, y - 3) ? "D" : "E"
      c.px(x, y, k)
    }
  }),
  layer("room", (c) => {
    for (let ty = 1; ty <= 5; ty++) for (let tx = 0; tx < 6; tx++)
      c.stamp(["wall_planks_c", "wall_planks_a", "wall_planks_c", "wall_planks_b", "wall_planks_c"][(tx * 3 + ty * 2) % 5], tx * T, ty * T)
  }),
  layer("pipe", stamp("pipe_straight_h", 0, 48), stamp("pipe_straight_h", 16, 48), stamp("valve_body", 32, 48),
    stamp("pipe_straight_h", 48, 48), stamp("pipe_straight_h", 64, 48), stamp("pipe_corner_lb", 80, 48),
    stamp("pipe_straight_v", 80, 64), stamp("pipe_straight_v", 80, 80)),
  layer("handles", stamp("valve_wheel", 32, 48)),
  layer("frame", stamp("room_post", 0, 16), stamp("room_post", 96, 16), (c) => {
    for (let tx = 0; tx < 7; tx++) c.stamp(tx % 3 === 1 ? "deck_floor_b" : "deck_floor_a", tx * T, 0)   // walkable roof
  }),
  layer("deck", (c) => { for (let tx = 0; tx < 12; tx++) c.stamp(tx % 3 === 2 ? "deck_floor_b" : "deck_floor_a", tx * T, 96) }),
  layer("rail", stamp("rail", 112, 64), stamp("rail", 128, 64), stamp("rail", 144, 64), stamp("rail", 160, 64), stamp("rail_end", 176, 64)),
  layer("player", stamp("player_idle", 128, 48)))
