// GASP shared palette: Steve's style sheet (reference 8), plus in-between shades for richer ramps (concept pass,
// 2026-12-07). Every art file starts with include("palette.px.js"). use([...]) first so pxl's default pico8 keys are
// gone and only these keys exist. Added shades are blended between the sheet's colours and hue-shifted (cool, darker
// shadows; warm, lighter lights) so everything stays one family. Each is listed in the README.
use(["#211717"])                  // key 0 = outline, the same colour as k
pal({
  k: "#211717",                   // outline (style sheet), never black
  // Rust and wood (sheet: 1 2 3 4 5)        + 6 7 8
  1: "#3B2421", 2: "#5D3A29", 6: "#74462D", 3: "#8C5333", 7: "#A2663F", 4: "#B8784E", 5: "#D99B6A", 8: "#EDB98A",
  // Brass and copper (sheet: i c b z g)     + m n o
  i: "#2B231D", c: "#4E3B2C", m: "#644B33", b: "#7A5C3D", n: "#916F46", z: "#A8814F", g: "#CFA668", o: "#E8C887",
  // Iron and slate sky (sheet: N O M S)     + p q V
  N: "#1A2238", O: "#2D3D5A", p: "#3B506A", M: "#4A637A", q: "#6B7F91", S: "#8E9BA8", V: "#B4BCC2",
  // Teal depth (cloud shadow, glass, workshop screens) — the screens' U stays brighter than any sky teal
  t: "#34586A", T: "#4F8288", u: "#73AAA4", U: "#9FE0CF",
  // Warm clouds and sunset (sheet: E D)     + Q P G F H
  Q: "#4B3A55", P: "#7A5260", G: "#A9665A", E: "#C79E83", F: "#E3946A", D: "#E8B48D", H: "#F6D3AA",
  // Canvas and salvage (sheet: h v s)       + w x X W
  h: "#40362C", w: "#5B4C3B", v: "#78644A", x: "#8F7A5C", s: "#A68F70", X: "#C2AD89", W: "#DDCDA9",
  // Signals and fire (sheet: r y)           + R B C Y
  R: "#A3392E", B: "#B04E2B", r: "#E85040", C: "#E0783A", y: "#F2A83B", Y: "#FFE3A3",
  // Moss (wrecks, old wood)
  e: "#3E4A2E", f: "#5E6B36", j: "#8A9250",
  // Old iron: warm, dull greys for patch plates (Art E polish) — less blue than the slate ramp
  I: "#4B4845", J: "#74706A", K: "#A39E94",
  // Lightning
  L: "#A99AD6", l: "#F2EEFF",
})
ramps("k12637458", "kicmbnzgo", "NOpMqSV", "OtTuU", "QPGEFDH", "khwvxsXW", "kRrCyY", "iefj", "QLl", "kIJK")

// Shared helpers (var, so including this file twice is harmless).
// tone(ramp, t, x, y): pick a key from a dark->light ramp string for light level t (0..1), with an ordered dither
// across each step when x, y are given, so shaded round things get clean bands with a 1 px dithered seam.
var BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
var tone = function (ramp, t, x, y, soft) {
  const n = ramp.length
  let v = Math.max(0, Math.min(0.9999, t)) * n
  if (x !== undefined && soft !== 0) v += ((BAYER4[((y % 4) + 4) % 4][((x % 4) + 4) % 4] + 0.5) / 16 - 0.5) * (soft || 0.5)
  return ramp[Math.max(0, Math.min(n - 1, Math.floor(v)))]
}
// light(nx, ny, nz): brightness 0..1 of a surface normal under the one light (top left, a little towards the viewer)
var LIGHT = (() => { const v = [-0.62, -0.55, 0.56], m = Math.hypot(...v); return v.map((a) => a / m) })()
var lit = function (nx, ny, nz) { return Math.max(0, nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]) }
// hash(x, y, seed): steady pseudo-random 0..1, for placing wear and clutter without noise.
var hash = function (x, y, s) { let h = (x * 374761393 + y * 668265263 + (s || 0) * 2246822519) | 0; h = (h ^ (h >>> 13)) * 1274126177; return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
