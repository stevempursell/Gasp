// Contact sheets for the concept-pass kits (preview scenes only, not game assets). Build: ... build kits.px.js
include("all.px.js")
scene("skyv", { w: 640, h: 400, bg: "N" },
  pattern("sky_back", 0, 0, 640, 400),
  stamp("sky_planet", -200, 300),
  stamp("cloud_far", 0, 120), stamp("cloud_far", 512, 120),
  stamp("cloud_storm", 200, 0), stamp("cloud_storm", -312, 0),
  stamp("sky_lightning", 380, 40, { frame: 1 }),
  stamp("cloud_mid", -100, 150), stamp("cloud_mid", 412, 150),
  stamp("sky_mist", 0, 300), stamp("sky_mist", 512, 300),
  stamp("cloud_near", 0, 250), stamp("cloud_near", 512, 250))
scene("wearv", { w: 192, h: 112, bg: "O" },
  pattern("wall_planks_a", 0, 0, 192, 80), pattern("deck_floor_a", 0, 80, 192, 32),
  stamp("plate_riveted_a", 6, 6), stamp("plate_riveted_b", 42, 6), stamp("plate_riveted_c", 62, 6),
  stamp("rust_streak_a", 18, 22), stamp("rust_streak_b", 66, 38),
  stamp("hole_small", 86, 8), stamp("hole_big", 108, 6),
  stamp("moss_clump", 146, 8), stamp("moss_patch", 146, 20), stamp("moss_hang", 170, 6),
  stamp("tarp_hang", 6, 44), stamp("canvas_torn", 86, 40),
  stamp("rope_coil", 140, 64), stamp("rope_hang", 180, 30),
  stamp("plank_odd_a", 40, 50), stamp("plank_odd_b", 40, 62), stamp("plank_odd_c", 140, 40))
scene("clutterv", { w: 192, h: 112, bg: "O" },
  pattern("wall_planks_a", 0, 0, 192, 80), pattern("deck_floor_a", 0, 80, 192, 32),
  stamp("lamp_glow", 2, 6), stamp("lamp_hanging", 20, 0),
  stamp("hammock", 40, 4), stamp("tool_board", 112, 4), stamp("wrench", 148, 6), stamp("hammer", 158, 6),
  stamp("wallpipe_h", 0, 40), stamp("wallpipe_h", 16, 40), stamp("wallpipe_corner", 32, 40), stamp("wallpipe_v", 32, 46), stamp("gauge_small", 20, 30),
  stamp("shelf", 48, 44), stamp("jar", 52, 36), stamp("bottle", 60, 34), stamp("book_stack", 66, 36),
  stamp("map_pinned", 104, 36), stamp("papers", 140, 40), stamp("screen_teal", 150, 52, { frame: 1 }))
scene("balloonv", { w: 820, h: 220, bg: "O" },
  ...[0, 1, 2, 3, 4].map((f) => stamp("balloon_envelope", f * 164, 0, { frame: f })),
  ...[0, 1, 2, 3, 4].map((f) => stamp("balloon_stripes", f * 164, 0, { frame: f })),
  ...[0, 1, 2, 3, 4].map((f) => stamp("balloon_ring", f * 164 + 64, 160)),
  stamp("burner", 64 + 164 * 3, 196), stamp("burner_flame", 64 + 164 * 3, 196 - 37, { frame: 2 }),
  ...[0, 1, 2, 3, 4, 5].map((f) => stamp("burner_flame", f * 50, 180, { frame: f })))
scene("sailsv", { w: 340, h: 180, bg: "O" },
  stamp("mast", 4, 10),
  ...["sail_full", "sail_slack", "sail_torn"].map((s, i) => stamp("spar", 18 + i * 84, 10)),
  ...["sail_full", "sail_slack", "sail_torn"].map((s, i) => stamp(s, 22 + i * 84, 14)),
  stamp("spar", 18 + 3 * 84 - 4, 10), stamp("sail_reefed", 18 + 3 * 84 , 15))
const P = ["player", "player_mask", "player_helmet"]
scene("playerv", { w: 34 * 12, h: 50 * 3, bg: "O" },
  ...P.flatMap((p, r) => [
    ...[0, 3].map((f, i) => stamp(`${p}_idle`, i * 34, r * 50, { frame: f })),
    ...[0, 2, 4, 6].map((f, i) => stamp(`${p}_walk`, (2 + i) * 34, r * 50, { frame: f })),
    ...[0, 2].map((f, i) => stamp(`${p}_climb`, (6 + i) * 34, r * 50, { frame: f })),
    stamp(`${p}_carry_idle`, 8 * 34, r * 50),
    ...[0, 4].map((f, i) => stamp(`${p}_carry_walk`, (9 + i) * 34, r * 50, { frame: f })),
  ]))
scene("fxv", { w: 260, h: 100, bg: "O" },
  ...[0, 1, 2, 3, 4, 5].map((f) => stamp("fx_sparks", f * 26, 2, { frame: f })),
  ...[0, 2, 4, 6].map((f, i) => stamp("fx_steam", i * 34, 32, { frame: f })),
  stamp("drone_light_cone", 170, 30), stamp("drone_hover", 187, 18), stamp("drone_lamp", 187, 18))
scene("extrasv", { w: 460, h: 250, bg: "O" },
  stamp("name_sign", 4, 4), stamp("window_frame", 4, 30), stamp("crane_post", 60, 60), stamp("crane_boom", 62, 0), stamp("wreck_hulk", 200, 5))
