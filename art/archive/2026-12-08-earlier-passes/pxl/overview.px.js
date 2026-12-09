// GASP overview, concept pass (towards references 9 and 6): the whole ship in cutaway in front of the storm sky.
// Wheelhouse on top (wheel, maps, windows); engine room (boiler, tank, pipe, valve); below deck a bedroom (hammock),
// the hold (crates) and a workshop (teal screens). Balloons and sails together. Wear and clutter laid on.
// Every piece is a separate sprite placed here, on the 16 px grid, with 96 px storeys (16 floor + 80 headroom).
// Also scene "salvage" (like reference 6): the crane lowers the hook to a mossy wreck, tow lines between. Not game assets.
include("palette.px.js")
include("player.px.js")
include("deck.px.js")
include("pipe.px.js")
include("hull.px.js")
include("tank.px.js")
include("boiler.px.js")
include("balloon.px.js")
include("crates.px.js")
include("controls.px.js")
include("winch.px.js")
include("sky.px.js")
include("wear.px.js")
include("clutter.px.js")
include("sails.px.js")
include("effects.px.js")
include("extras.px.js")
{
const W = 720, H = 680, T = 16
const ROOF = 248                     // wheelhouse roof slab
const WH = ROOF + 96                 // wheelhouse walk line (its floor slab is the engine room's ceiling)
const DECK = WH + 96                 // main deck and engine room walk line
const HULL = DECK + 16               // hull pieces hang from here; lower rooms' walk line is HULL + 80
const LOW = HULL + 80
const STERN = 48, BAY0 = 128, BOW = BAY0 + 7 * 48         // stern 48-127, seven bays 128-463, bow 464-559
const ER0 = 128, ER1 = 400                                // engine room x span
const WH0 = 176, WH1 = 368                                // wheelhouse x span
const PIPE_Y = DECK - 48

const crate = (s, x, y, it) => [stamp(`crate_${s}_back`, x, y), ...(it ? [stamp(it, x + 8, y + 12)] : []), stamp(`crate_${s}_front`, x, y),
  stamp(`crate_${s}_lid`, x, y), stamp(`crate_${s}_handle`, x, y)]
const balloon = (x, y, f, swap) => [stamp("balloon_envelope", x, y, { frame: f }), stamp("balloon_stripes", x, y, { frame: f, ...(swap ? { swap } : {}) }),
  stamp("balloon_ring", x + 64, y + 160)]
const walls = (c, x0, x1, y0, y1, skip) => {
  for (let y = y0; y < y1; y += T) for (let x = x0; x < x1; x += T)
    if (!skip || !skip(x, y)) c.stamp(["wall_planks_c", "wall_planks_a", "wall_planks_c", "wall_planks_b", "wall_planks_a"][(Math.floor(x / T) * 3 + Math.floor(y / T) * 2) % 5], x, y)
}
const floor = (c, x0, x1, y) => { for (let x = x0; x < x1; x += T) c.stamp(x % 48 ? "deck_floor_a" : "deck_floor_b", x, y) }
const rope = (c, x0, y0, x1, y1, sag, k) => {               // a sagging line
  let px = x0, py = y0
  for (let i = 1; i <= 24; i++) { const t = i / 24, x = x0 + (x1 - x0) * t, y = y0 + (y1 - y0) * t + Math.sin(t * Math.PI) * sag; c.line(Math.round(px), Math.round(py), Math.round(x), Math.round(y), k); px = x; py = y }
}
const WIN = [[WH0 + 24, WH0 + 104], [WH0 + 120, WH0 + 168]]   // wheelhouse windows (x ranges), y WH-72 .. WH-32

scene("overview", { w: W, h: H, bg: "N" },
  // ---- storm sky, back to front
  layer("sky", pattern("sky_back", 0, 0, W, H)),
  layer("planet", stamp("sky_planet", -200, 560)),
  layer("clouds_far", stamp("cloud_far", -100, 300), stamp("cloud_far", 412, 300)),
  layer("storm", stamp("cloud_storm", 330, -30), stamp("cloud_storm", -182, -60), stamp("sky_lightning", 600, 20, { frame: 1 }), stamp("sky_lightning", 90, 120, { frame: 3 })),
  layer("clouds_warm", stamp("cloud_mid", -330, 190), stamp("cloud_mid", 182, 190), stamp("cloud_mid", 694, 190)),
  layer("clouds_mid", stamp("cloud_mid", -150, 420), stamp("cloud_mid", 362, 430)),
  layer("mist", stamp("sky_mist", 0, 560), stamp("sky_mist", 512, 560)),
  layer("clouds_near", stamp("cloud_near", -260, 540), stamp("cloud_near", 252, 550)),

  // ---- masts, sails and balloon rigging behind the ship
  layer("masts", stamp("mast", 84, DECK - 160), stamp("spar", 48, DECK - 146), stamp("sail_torn", 52, DECK - 142),
    stamp("mast", 532, DECK - 160), stamp("spar", 496, DECK - 146), stamp("sail_full", 500, DECK - 142)),
  layer("rigging", (c) => {
    rope(c, 88, DECK - 158, WH0, ROOF + 2, 6, "2"); rope(c, 536, DECK - 158, WH1, ROOF + 2, 6, "2")
    rope(c, 88, DECK - 158, STERN, DECK - 2, 3, "1"); rope(c, 536, DECK - 158, BOW + 92, DECK + 4, 4, "1")
    for (const [rx, tx] of [[150 + 66, WH0 + 4], [150 + 94, WH0 + 60], [262 + 66, WH1 - 60], [262 + 94, WH1 - 4]]) c.line(rx, ROOF - 40, tx, ROOF, "2")
  }),
  layer("balloons", ...balloon(262, ROOF - 216, 2, { 5: "S", 4: "M", 3: "O", 2: "N", 6: "p", 7: "q", 1: "N" }),
    stamp("burner", 318, ROOF - 24), stamp("burner_flame", 318, ROOF - 61, { frame: 4 }),
    ...balloon(150, ROOF - 208, 3), stamp("burner", 206, ROOF - 24), stamp("burner_flame", 206, ROOF - 61, { frame: 1 }), stamp("burner_glow", 206, ROOF - 24)),

  // ---- hull: stern, seven open bays (the lower rooms), bow
  layer("hull", stamp("hull_stern", STERN, HULL), ...[0, 1, 2, 3, 4, 5, 6].map((i) => stamp("hull_bay_open", BAY0 + i * 48, HULL)), stamp("hull_bow", BOW, HULL)),
  layer("lower_walls", (c) => { walls(c, BAY0 + 6, 224, HULL, LOW); walls(c, 384, BOW, HULL, LOW) }),
  layer("lower_posts", stamp("room_post", 224, HULL), stamp("room_post", 368, HULL)),
  layer("hold_light", { light: true }, poly([280, HULL, 304, HULL, 320, LOW, 264, LOW], "k")),
  // bedroom
  layer("bedroom", stamp("lamp_glow", 180, HULL + 4), stamp("lamp_hanging", 198, HULL, { frame: 0 }), stamp("shelf", 140, HULL + 20), stamp("jar", 146, HULL + 12),
    stamp("book_stack", 156, HULL + 12), stamp("bottle", 172, HULL + 10), stamp("map_pinned", 186, HULL + 30), stamp("hammock", 140, HULL + 40),
    ...crate("small", 150, LOW - 32, "item_books"), stamp("papers", 196, LOW - 12)),
  // hold
  layer("hold", ...crate("big", 244, LOW - 48), ...crate("wide", 296, LOW - 32, "item_bottles"), ...crate("small", 254, LOW - 80, "item_apples"),
    ...crate("small", 332, LOW - 32, "item_scrap"), ...crate("small", 306, LOW - 64, "item_fish"), stamp("rope_coil", 350, LOW - 16)),
  // workshop
  layer("workshop", stamp("lamp_glow", 400, HULL + 4), stamp("lamp_hanging", 418, HULL, { frame: 0 }), stamp("screen_teal", 392, HULL + 28, { frame: 2 }),
    stamp("tool_board", 428, HULL + 16), stamp("papers", 440, HULL + 44), stamp("shelf", 392, LOW - 24), stamp("jar", 398, LOW - 32),
    stamp("gauge_small", 412, LOW - 34), stamp("wrench", 430, LOW - 40), stamp("fx_sparks", 404, LOW - 44, { frame: 2 })),
  layer("hull_wear", stamp("plate_riveted_a", 60, HULL + 20), stamp("rust_streak_b", 76, HULL + 36), stamp("hole_small", 100, HULL + 60),
    stamp("moss_hang", 64, HULL + 88), stamp("moss_patch", 220, HULL + 96), stamp("plate_riveted_a", 300, HULL + 92), stamp("plank_odd_b", 400, HULL + 90),
    stamp("plate_riveted_c", BOW + 6, HULL + 36), stamp("rust_streak_a", BOW + 10, HULL + 68), stamp("hole_big", BOW + 30, HULL + 44),
    stamp("canvas_torn", STERN + 4, HULL + 2), stamp("moss_hang", BOW + 30, HULL + 96), stamp("moss_hang", 170, HULL + 100), stamp("name_sign", BOW + 28, HULL + 10)),
  // scoop: hose from the bow collar down to the lowered mouth
  layer("scoop", (c) => { for (let i = 0; i < 5; i++) c.stamp("scoop_hose", BOW + 64 + i * 12, HULL + 64 + i * 9, { rot: 37 }) },
    stamp("scoop_mouth_open", BOW + 120, HULL + 92), stamp("scoop_mouth_glow", BOW + 120, HULL + 92)),

  // ---- engine room: back wall, wall pipes, boiler, tank, main pipe and valve
  layer("engine_wall", (c) => walls(c, ER0, ER1, WH + T, DECK)),
  layer("engine_clutter", stamp("lamp_glow", 336, WH + 14), stamp("lamp_hanging", 354, WH + 16, { frame: 0 }),
    ...[0, 1, 2, 3, 4, 5].map((i) => stamp("wallpipe_h", 290 + i * 16, WH + 30)), stamp("wallpipe_corner", 386, WH + 30), stamp("wallpipe_v", 386, WH + 36),
    stamp("gauge_small", 300, WH + 38), stamp("gauge_small", 316, WH + 38), stamp("gauge_small", 372, WH + 40), stamp("plate_riveted_b", 280, DECK - 32),
    stamp("tool_board", 340, DECK - 34), stamp("rust_streak_a", 196, WH + 40)),
  layer("pipe", stamp("valve_body", 272, PIPE_Y),
    stamp("pipe_straight_h", 288, PIPE_Y), stamp("pipe_straight_h", 304, PIPE_Y), stamp("pipe_straight_h", 320, PIPE_Y),
    stamp("pipe_corner_lt", 336, PIPE_Y), stamp("pipe_straight_v", 336, PIPE_Y - 16), stamp("pipe_straight_v", 336, PIPE_Y - 32)),
  layer("boiler", stamp("boiler_firebox", 144, DECK - 64), stamp("boiler_fire", 144, DECK - 64), stamp("boiler_body", 144, DECK - 64),
    stamp("boiler_door_open", 144, DECK - 64), stamp("boiler_glow", 144, DECK - 64)),
  layer("tank", stamp("tank_back", 200, DECK - 80), stamp("tank_fill_levels", 200, DECK - 80, { frame: 3 }), stamp("tank_shell", 200, DECK - 80), stamp("tank_glow", 200, DECK - 80)),
  layer("handles", stamp("valve_wheel", 272, PIPE_Y)),
  layer("steam", stamp("fx_steam", 324, WH + 18, { frame: 3 })),
  layer("engine_frame", stamp("room_post", ER0, WH + T), stamp("room_post", ER1 - T, WH + T), (c) => floor(c, ER0, ER1, WH)),

  // ---- wheelhouse: windows on the sky, helm, maps, screen
  layer("wh_wall", (c) => walls(c, WH0, WH1, ROOF + T, WH, (x, y) => WIN.some(([a, b]) => x >= a && x < b && y >= WH - 72 && y < WH - 32))),
  layer("wh_windows", stamp("window_frame", WIN[0][0], WH - 76), stamp("window_frame", WIN[0][0] + 32, WH - 76), stamp("window_frame", WIN[1][0], WH - 76)),
  layer("wh_clutter", stamp("papers", 330, WH - 50), stamp("screen_teal", 322, WH - 32, { frame: 0 }),
    stamp("lamp_glow", 270, ROOF + 10), stamp("lamp_hanging", 288, ROOF + 16, { frame: 0 }), stamp("shelf", 190, WH - 24), stamp("book_stack", 194, WH - 32), stamp("map_pinned", 200, ROOF + 18)),
  layer("wh_helm", stamp("helm_stand", 264, WH - 64), stamp("helm_wheel", 264, WH - 66)),
  layer("wh_frame", stamp("room_post", WH0, ROOF + T), stamp("room_post", WH1 - T, ROOF + T), (c) => floor(c, WH0, WH1, ROOF)),
  layer("roof_wear", stamp("moss_clump", WH0 + 6, ROOF - 8), stamp("tarp_hang", WH1 - 8, ROOF + 8), stamp("plank_odd_a", WH0 + 50, ROOF - 2),
    stamp("rail", ER0, WH - 32), stamp("rail", ER0 + 16, WH - 32), stamp("rail", WH1, WH - 32), stamp("rail_end", WH1 + 16, WH - 32), stamp("rope_coil", ER0 + 8, WH - 16)),

  // ---- main deck: across the ship; controls on the open foredeck and the stern
  layer("deck", (c) => floor(c, STERN, BOW + 80, DECK)),
  layer("controls", stamp("crank_post", 408, DECK - 64), stamp("crank_heat_arc", 408, DECK - 64, { frame: 4 }), stamp("crank_needle", 408 + 11, DECK - 64 + 6, { rot: 60 }),
    stamp("crank_handle", 408, DECK - 64 + 22),
    stamp("winch_base", 448, DECK - 48), stamp("winch_drum", 448, DECK - 48, { frame: 0 }), stamp("winch_crank", 448, DECK - 48),
    stamp("scoop_lever_base", 560, DECK - 48), stamp("scoop_lever", 560, DECK - 48, { frame: 2 })),
  layer("rail", ...[496, 512, 528, 544, 576].map((x) => stamp("rail", x, DECK - 32)), stamp("rail_end", 592, DECK - 32),
    ...[STERN, STERN + 16, STERN + 32].map((x) => stamp("rail", x, DECK - 32))),
  layer("deck_wear", stamp("rope_coil", 500, DECK - 16), stamp("rope_hang", 516, DECK - 40), stamp("plank_odd_c", 470, DECK), stamp("moss_clump", STERN + 50, DECK - 8),
    ...crate("small", 96, DECK - 32, "item_scrap")),

  // ---- crew: three heads on one body - helmet at the helm, bare on deck, mask hauling in the hold
  layer("player", stamp("player_helmet_idle", 236, WH - 48, { frame: 0 }), stamp("player_walk", 470, DECK - 48, { frame: 2 }), stamp("player_mask_carry_idle", 268, LOW - 48, { frame: 0 }),
    stamp("fx_sparks", 186, DECK - 40, { frame: 3 })),
  layer("drone", stamp("drone_light_cone", 616, DECK - 50), stamp("drone_hover", 633, DECK - 66, { frame: 0 }), stamp("drone_lamp", 633, DECK - 66, { frame: 0 })))

// ---- Salvage scene, like reference 6: the crane lowers the hook to a mossy wreck, tow lines between.
const SX = -40, SY = 40                                         // ship offset in this scene
scene("salvage", { w: 720, h: 480, bg: "N" },
  layer("sky", pattern("sky_back", 0, 0, 720, 480)),
  layer("planet", stamp("sky_planet", -100, 380)),
  layer("clouds_far", stamp("cloud_far", 0, 180), stamp("cloud_far", 512, 180)),
  layer("storm", stamp("cloud_storm", 220, -40), stamp("cloud_storm", -292, -40), stamp("sky_lightning", 380, 20, { frame: 1 })),
  layer("clouds_warm", stamp("cloud_mid", -300, 250), stamp("cloud_mid", 212, 250)),
  layer("mist", stamp("sky_mist", 0, 400), stamp("sky_mist", 512, 400), stamp("sky_mist", 300, 330)),
  layer("wreck", stamp("wreck_hulk", 440, 150)),
  layer("ship_masts", stamp("mast", SX + 132, SY + 88), stamp("spar", SX + 96, SY + 102), stamp("sail_full", SX + 100, SY + 106)),
  layer("ship_balloon", ...balloon(SX + 130, SY - 120, 3), stamp("burner", SX + 186, SY + 64), stamp("burner_flame", SX + 186, SY + 27, { frame: 3 })),
  layer("ship_hull", stamp("hull_stern", SX + 80, SY + 264), ...[0, 1, 2, 3].map((i) => stamp(i === 1 ? "hull_bay_porthole" : i === 2 ? "hull_bay_patch" : "hull_bay", SX + 160 + i * 48, SY + 264)),
    stamp("hull_bow", SX + 352, SY + 264), stamp("name_sign", SX + 382, SY + 276), stamp("moss_hang", SX + 120, SY + 352), stamp("canvas_torn", SX + 300, SY + 264)),
  layer("ship_cabin", (c) => { walls(c, SX + 144, SX + 320, SY + 168, SY + 248) },
    stamp("boiler_body", SX + 160, SY + 184), stamp("boiler_glow", SX + 160, SY + 184), stamp("tank_shell", SX + 224, SY + 168),
    stamp("lamp_glow", SX + 270, SY + 170), stamp("lamp_hanging", SX + 288, SY + 172, { frame: 0 }), stamp("fx_steam", SX + 280, SY + 150, { frame: 5 }),
    stamp("room_post", SX + 144, SY + 168), stamp("room_post", SX + 304, SY + 168), (c) => floor(c, SX + 144, SX + 320, SY + 152)),
  layer("ship_deck", (c) => floor(c, SX + 80, SX + 448, SY + 248), ...[352, 368].map((x) => stamp("rail", SX + x, SY + 216))),
  layer("crane", stamp("crane_post", SX + 400, SY + 200), stamp("crane_boom", SX + 402, SY + 133),
    stamp("winch_base", SX + 336, SY + 200), stamp("winch_drum", SX + 336, SY + 200, { frame: 0 }), stamp("winch_crank", SX + 336, SY + 200)),
  layer("lines", (c) => {
    const tip = [SX + 474, SY + 140]
    rope(c, SX + 360, SY + 214, tip[0], tip[1], -4, "1")                                    // winch line up the boom
    for (let y = tip[1] + 6; y < SY + 316; y += 8) c.stamp("rope_v", tip[0] - 2, y)          // hook line straight down
    for (const [y0, x1, y1, sag] of [[SY + 250, 470, 300, 22], [SY + 254, 500, 330, 30], [SY + 258, 470, 360, 36]])
      rope(c, SX + 440, y0, x1 + 20, y1, sag, "1")                                          // tow lines to the wreck
  }),
  layer("hook", stamp("hook", SX + 466, SY + 316), ...crate("small", SX + 458, SY + 338, "item_scrap")),
  layer("crew", stamp("player_walk", SX + 372, SY + 200, { frame: 1 }), stamp("drone_light_cone", SX + 470, SY + 170), stamp("drone_hover", SX + 487, SY + 154, { frame: 0 }), stamp("drone_lamp", SX + 487, SY + 154, { frame: 0 })),
  layer("clouds_near", stamp("cloud_near", -100, 400), stamp("cloud_near", 412, 400)))
}
