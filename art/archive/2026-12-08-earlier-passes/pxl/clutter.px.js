// GASP clutter kit: small lived-in props for the rooms. Light from the top left; outlines by selout.
//   hammock 64 x 24        canvas sling; hooks at (1,1) and (62,1)
//   tool_board 32 x 24     pegboard with a wrench, hammer and saw hanging
//   wrench 6 x 16, hammer 8 x 16  single tools to hang anywhere
//   wallpipe_h 16 x 6, wallpipe_v 6 x 16, wallpipe_corner 6 x 6   thin copper wall pipes (not the main pipe)
//   gauge_small 10 x 10    little dial for wall pipes
//   lamp_hanging 12 x 24   anim 2 frames (flicker); bulb centre (6,19); hang point (6,0)
//   lamp_glow 48 x 48      warm dithered glow to put behind/over the lamp, centred on the bulb
//   shelf 48 x 12          plank on two brackets; top face is row 0
//   jar 6 x 8, bottle 4 x 10, book_stack 12 x 8   shelf things
//   map_pinned 32 x 20, papers 16 x 12             paper on walls and tables
//   screen_teal 32 x 24    anim 4 frames: workshop screen, waveform scrolls
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

sprite("hammock", { w: 64, h: 24, selout: "k" }, (c) => {
  for (let x = 2; x < 62; x++) {
    const t = (x - 2) / 59, sag = Math.sin(t * Math.PI) * 14
    const y0 = 2 + Math.round(sag * 0.75), y1 = 5 + Math.round(sag)
    for (let y = y0; y <= y1; y++) c.px(x, y, y === y0 ? (t < 0.5 ? "X" : "s") : y === y1 ? "w" : y - y0 < 2 ? "x" : "v")
    if (x % 6 === 0) c.px(x, y0, "W")                                                   // weave
  }
  c.line(1, 1, 5, 3, "x"); c.line(62, 1, 58, 3, "x")                                    // rope ends to the hooks
  c.px(1, 1, "g"); c.px(62, 1, "g")
  c.hline(24, 16, 10, "R"); c.hline(25, 17, 8, "R")                                     // a red blanket draped in it
})

function wrench(c, x, y) { c.vline(x + 2, y + 4, 12, "S"); c.vline(x + 3, y + 4, 12, "q"); c.rect(x, y, 6, 4, "S"); c.rect(x + 2, y, 2, 2, "k"); c.hline(x, y, 6, "V") }
function hammer(c, x, y) { c.vline(x + 3, y + 4, 12, "4"); c.vline(x + 4, y + 4, 12, "3"); c.rect(x, y, 8, 4, "q"); c.hline(x, y, 8, "S"); c.hline(x, y + 3, 8, "M") }
sprite("wrench", { w: 6, h: 16, selout: "k" }, (c) => wrench(c, 0, 0))
sprite("hammer", { w: 8, h: 16, selout: "k" }, (c) => hammer(c, 0, 0))
sprite("tool_board", { w: 32, h: 24, selout: "k" }, (c) => {
  c.rect(0, 0, 32, 24, "6"); c.hline(0, 0, 32, "7"); c.hline(0, 23, 32, "2")
  for (let y = 3; y < 24; y += 5) for (let x = 3; x < 32; x += 5) c.px(x, y, "1")     // peg holes
  wrench(c, 3, 3); hammer(c, 11, 3)
  c.rect(21, 5, 9, 4, "V"); c.hline(21, 9, 9, "q"); for (let x = 21; x < 30; x += 2) c.px(x, 9, "M")   // saw blade, teeth
  c.rect(19, 4, 3, 6, "3"); c.px(19, 4, "4")                                            // saw handle
})

sprite("wallpipe_h", { w: 16, h: 6 }, (c) => { for (let x = 0; x < 16; x++) "knzbmk".split("").forEach((k, y) => c.px(x, y, k)); c.vline(7, 0, 6, "k"); c.vline(8, 1, 4, "g") })
sprite("wallpipe_v", { w: 6, h: 16 }, (c) => { for (let y = 0; y < 16; y++) "kgzbmk".split("").forEach((k, x) => c.px(x, y, k)); c.hline(0, 7, 6, "k"); c.hline(1, 8, 4, "o") })
sprite("wallpipe_corner", { w: 6, h: 6 }, (c) => { c.rect(0, 0, 6, 6, "k"); c.rect(1, 1, 4, 4, "z"); c.px(1, 1, "g"); c.px(4, 4, "m") })
sprite("gauge_small", { w: 10, h: 10 }, (c) => {
  c.circ(5, 5, 4.6, "k"); c.circ(5, 5, 3.6, "z"); c.circ(5, 5, 2.8, "W"); c.px(3, 3, "o")
  c.line(5, 5, 7, 3, "R"); c.px(5, 5, "k")
})

anim("lamp_hanging", { w: 12, h: 24, frames: 2, fps: 4, selout: "k" }, (c) => {
  c.vline(6, 0, 10, "i")                                                                // chain
  for (let y = 1; y < 10; y += 2) c.px(6, y, "b")
  c.rect(3, 10, 6, 3, "b"); c.hline(3, 10, 6, "g")                                     // cap
  c.rect(2, 13, 8, 8, c.frame ? "y" : "Y"); c.rect(4, 15, 4, 4, c.frame ? "Y" : "l")   // glass with the flame
  c.vline(2, 13, 8, "z"); c.vline(9, 13, 8, "m"); c.vline(5, 13, 8, "z")               // cage bars
  c.rect(3, 21, 6, 2, "m"); c.hline(3, 21, 6, "b")                                     // base
})
sprite("lamp_glow", { w: 48, h: 48 }, (c) => {
  for (let y = 0; y < 48; y++) for (let x = 0; x < 48; x++) {
    const d = Math.hypot(x + 0.5 - 24, y + 0.5 - 24) / 24
    if (d >= 1) continue
    const s = (1 - d) * (1 - d)
    if ((BAYER4[y % 4][x % 4] + 0.5) / 16 < s * 0.5) c.px(x, y, s > 0.6 ? "Y" : "y")
  }
})

sprite("shelf", { w: 48, h: 12, selout: "k" }, (c) => {
  c.rect(0, 0, 48, 4, "3"); c.hline(0, 0, 48, "5"); c.hline(0, 3, 48, "2")
  for (const x of [6, 38]) { c.vline(x, 4, 8, "m"); c.vline(x + 1, 4, 8, "c"); c.line(x + 2, 4, x + 5, 4, "m"); c.line(x + 2, 5, x + 2, 7, "c") }   // brackets
})
sprite("jar", { w: 6, h: 8, selout: "k" }, (c) => { c.rect(0, 2, 6, 6, "T"); c.rect(1, 3, 1, 3, "U"); c.rect(1, 0, 4, 2, "b"); c.hline(1, 0, 4, "g"); c.rect(1, 5, 4, 2, "f") })
sprite("bottle", { w: 4, h: 10, selout: "k" }, (c) => { c.rect(0, 4, 4, 6, "e"); c.rect(1, 0, 2, 4, "e"); c.vline(0, 5, 3, "j"); c.px(1, 0, "3") })
sprite("book_stack", { w: 12, h: 8, selout: "k" }, (c) => {
  [["R", "r", 0, 12], ["O", "p", 3, 10], ["2", "3", 6, 11]].forEach(([d, l, y, w], i) => { c.rect(i, y, w - i, 2, l); c.hline(i, y + 1, w - i, d); c.vline(w - 1, y, 2, "W") })
  c.rect(1, 6, 10, 2, "f"); c.hline(1, 6, 10, "j")
})
sprite("map_pinned", { w: 32, h: 20, selout: "k" }, (c) => {
  c.rect(0, 0, 32, 20, "X"); c.hline(0, 0, 32, "W"); c.vline(31, 1, 19, "x"); c.hline(0, 19, 32, "s")
  c.px(31, 0, "s"); c.px(30, 0, "s"); c.px(0, 19, "x")                                  // curled corners
  c.line(3, 14, 9, 8, "T"); c.line(9, 8, 15, 11, "T"); c.line(15, 11, 22, 4, "T")       // a coastline of clouds
  c.line(4, 5, 12, 5, "x"); c.line(18, 15, 27, 15, "x")
  for (const [x, y] of [[9, 8], [22, 4]]) c.px(x, y, "r")
  c.line(10, 12, 20, 6, "w"); c.px(26, 3, "R"); c.px(2, 2, "r")                         // the planned route, a pin
})
sprite("papers", { w: 16, h: 12, selout: "k" }, (c) => {
  c.rect(0, 2, 12, 10, "s"); c.rect(3, 0, 12, 10, "W"); c.hline(3, 0, 12, "W"); c.vline(14, 1, 9, "X")
  for (let y = 2; y < 9; y += 2) c.hline(5, y, 8 - (y % 4), "x")
})
anim("screen_teal", { w: 32, h: 24, frames: 4, fps: 6, selout: "k" }, (c) => {
  c.rect(0, 0, 32, 24, "m"); c.hline(0, 0, 32, "z"); c.vline(0, 0, 24, "z"); c.hline(0, 23, 32, "c")   // brass frame
  c.rect(2, 2, 28, 18, "t")
  for (let x = 3; x < 29; x += 4) c.vline(x, 3, 16, "T")                                // grid
  for (let x = 3; x < 29; x++) {
    const y = 11 + Math.round(Math.sin((x + c.frame * 3) * 0.45) * 4)
    c.px(x, y, "U"); c.px(x, y + 1, "u")
  }
  c.px(4 + c.frame, 4, "U"); c.rect(3, 21, 3, 1, "r"); c.rect(8, 21, 3, 1, c.frame % 2 ? "U" : "T")   // lamps under the glass
})
}
