// GASP balloon and burner.
// balloon_envelope: 160 x 176, anim of 5 fullness frames: 0 limp, 1 sagging, 2 half, 3 full, 4 over-full.
//   The load ring's centre stays at (80, 168) in every frame, so ropes and the burner never move.
// balloon_stripes: same 5 frames, the painted panels only; lay it over the envelope. Recolour it per side
//   (stamp/swap, or Godot modulate) so the left and right balloons read apart.
// balloon_ring: 32 x 16 load ring; place at (64, 160) on the envelope's origin. Ropes tie to its corners.
// burner_*: 48 x 24, sits on the beam under the ring.
// burner_flame: 48 x 40 anim, 6 frames; place at (burner x, burner y - 37): the flame's base row 39 sits on the burner mouth (row 2).
// balloon_envelope now: canvas gores in mixed tones, mended patches (stitched), a rope net; stripes follow the gores.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)
const BWD = 160, BHT = 176, CX = 80, RING_Y = 162
const STATES = [                                   // rx: half width, top: top row, belly: widest row, sag: droop
  { rx: 40, top: 100, belly: 138, sag: 1.0 },      // limp
  { rx: 52, top: 66, belly: 118, sag: 0.7 },       // sagging
  { rx: 60, top: 38, belly: 92, sag: 0.4 },        // half
  { rx: 70, top: 10, belly: 72, sag: 0.1 },        // full
  { rx: 74, top: 4, belly: 70, sag: 0 },           // over-full, taut
]
const SKIRT = 150, SKIRT_W = 13
function halfWidth(s, y) {
  if (y < s.top || y > SKIRT) return -1
  if (y <= s.belly) { const t = (s.belly - y) / (s.belly - s.top); return s.rx * Math.sqrt(Math.max(0, 1 - t * t)) }
  const t = (y - s.belly) / (SKIRT - s.belly)                       // taper to the skirt; a limp bag bulges low
  return SKIRT_W + (s.rx - SKIRT_W) * Math.pow(Math.cos((t * Math.PI) / 2), 1 - s.sag * 0.6)
}
const Lt = [-0.7, -0.45, 0.55]
const CANVAS = "hwvxsXW", STRIPE = "1263745"           // stripes swap each canvas step for the same step of red-brown
// Light level and gore panel for a pixel of state s, or null outside. 8 gore panels across the front.
function envAt(s, x, y, si) {
  const hw = halfWidth(s, y + 0.5)
  const dx = x + 0.5 - CX
  if (hw < 0 || Math.abs(dx) > hw) return null
  const dent = (yy) => yy < s.top + s.sag * 14 * Math.cos((dx / s.rx) * Math.PI * 0.5)   // a slack bag caves in on top
  if (dent(y)) return null
  const edge = Math.abs(dx) > hw - 1 || y === s.top || dent(y - 1) || halfWidth(s, y - 0.5) < Math.abs(dx)
  const u = dx / hw, vy = (y - (s.top + s.belly) / 2) / ((s.belly - s.top) / 2 + 30)
  const nz = Math.sqrt(Math.max(0, 1 - u * u * 0.9 - vy * vy * 0.4))
  let b = u * Lt[0] + vy * Lt[1] + nz * Lt[2]
  if (s.sag > 0.3) b += 0.24 * s.sag * Math.sin(x * 0.42 + Math.sin(y * 0.09) * 1.5 + si)   // creases on a slack bag
  const ang = Math.asin(Math.max(-1, Math.min(1, u))), g = (ang / Math.PI) * 8 + 8
  return { edge, b, panel: Math.floor(g) % 8, seam: g % 1 < 0.09 && y > s.top + 2, ang, u }
}
// Index 0..6 into the canvas ramp. Each gore panel is a slightly different old canvas; mended patches are
// another cloth again; the rope net crosses everything in a diamond mesh.
function envIdx(s, x, y, si) {
  const e = envAt(s, x, y, si)
  if (!e) return null
  if (e.edge) return -1
  let i = Math.floor(Math.max(0, Math.min(0.999, e.b * 0.95 + 0.05)) * 7)
  i += [0, 0, 1, 0, -1, 0, 1, 0][e.panel]                                              // panel-to-panel tone shifts
  const ny = (y - s.top) / Math.max(1, SKIRT - s.top)
  const m1 = (e.ang * 3.2 + ny * 5.5) % 1, m2 = (e.ang * 3.2 - ny * 5.5 + 10) % 1          // rope net
  const net = (Math.abs(m1) < 0.05 || Math.abs(m2) < 0.05) && y > s.top + 3
  if (e.seam) i -= 2
  return { i: Math.max(0, Math.min(6, i)), net, panel: e.panel }
}
const PATCHES = [[-0.55, 0.42, 14, 11, "QPG"], [0.12, 0.28, 12, 13, "wvxs"], [0.5, 0.62, 15, 10, "tTu"], [-0.22, 0.78, 12, 9, "efj"]]
function patches(c, s) {
  for (const [ux, vy, pw, ph, ramp] of PATCHES) {
    const py = Math.round(s.top + (s.belly - s.top) * vy + (SKIRT - s.belly) * vy * 0.3)
    const hw = halfWidth(s, py)
    if (hw < pw) continue
    const px0 = Math.round(CX + ux * hw - pw / 2)
    for (let y = py; y < py + ph; y++) for (let x = px0; x < px0 + pw; x++) {
      const e = envAt(s, x, y, 0)
      if (!e || e.edge) continue
      const k = tone(ramp, e.b * 0.9 + 0.1)
      const rim = x === px0 || x === px0 + pw - 1 || y === py || y === py + ph - 1
      c.px(x, y, rim ? ((x + y) % 2 ? "k" : ramp[0]) : k)                                     // stitched edge
    }
  }
}

anim("balloon_envelope", { w: BWD, h: BHT, frames: 5, fps: 2 }, (c) => {
  const s = STATES[c.frame]
  for (let y = 0; y < BHT; y++) for (let x = 0; x < BWD; x++) {
    const r = envIdx(s, x, y, c.frame)
    if (r) c.px(x, y, r === -1 ? "k" : CANVAS[r.i])
  }
  patches(c, s)
  for (let y = 0; y < BHT; y++) for (let x = 0; x < BWD; x++) {                            // the rope net over the patches too
    const r = envIdx(s, x, y, c.frame)
    if (r && r !== -1 && r.net) c.px(x, y, r.i > 3 ? "2" : "1")
  }
  // skirt band and the load lines down to the ring
  c.rect(CX - SKIRT_W, SKIRT - 2, SKIRT_W * 2, 4, "k"); c.rect(CX - SKIRT_W + 1, SKIRT - 1, SKIRT_W * 2 - 2, 2, "b"); c.hline(CX - SKIRT_W + 1, SKIRT - 1, SKIRT_W * 2 - 2, "z")
  for (const sx of [-12, -5, 4, 11]) c.line(CX + sx, SKIRT + 2, CX + Math.sign(sx) * 12, RING_Y, "2")
})
anim("balloon_stripes", { w: BWD, h: BHT, frames: 5, fps: 2 }, (c) => {
  const s = STATES[c.frame]
  for (let y = 0; y < BHT; y++) for (let x = 0; x < BWD; x++) {
    const r = envIdx(s, x, y, c.frame)
    if (r && r !== -1 && !r.net && r.panel % 2 === 1 && y > s.top + 3) c.px(x, y, STRIPE[r.i])
  }
  patches(c, s)                                                                            // patches and net stay on top of the stripes
  for (let y = 0; y < BHT; y++) for (let x = 0; x < BWD; x++) {
    const r = envIdx(s, x, y, c.frame)
    if (r && r !== -1 && r.net) c.px(x, y, r.i > 3 ? "2" : "1")
  }
})
sprite("balloon_ring", { w: 32, h: 16 },
  rect(2, 2, 28, 6, "k"), rect(3, 3, 26, 4, "c"), hline(3, 3, 26, "z"), hline(3, 6, 26, "i"),
  px(6, 4, "g"), px(16, 4, "g"), px(25, 4, "g"),
  rect(0, 1, 4, 4, "k"), px(1, 2, "z"), rect(28, 1, 4, 4, "k"), px(30, 2, "z"),            // rope eyes, corners
  rect(10, 8, 12, 6, "k"), rect(11, 8, 10, 5, "i"), hline(11, 9, 10, "c"))                 // collar the burner's heat rises through

// Burner: 48 x 24 brass cup on an iron cradle; pipe socket on its left side, axis y 16.
const burnerBase = (c) => {
  c.rect(4, 16, 40, 8, "k"); c.rect(5, 17, 38, 6, "i"); c.hline(5, 17, 38, "c")               // cradle on the beam
  for (let y = 4; y < 18; y++) {                                                                 // cup, widening upward
    const hw = 12 + Math.round((18 - y) * 0.6)
    for (let x = 24 - hw; x < 24 + hw; x++) {
      const edge = x === 24 - hw || x === 24 + hw - 1
      const t = (x - (24 - hw)) / (2 * hw)
      c.px(x, y, edge ? "k" : t < 0.18 ? "g" : t < 0.45 ? "z" : t < 0.78 ? "b" : "c")
    }
  }
  c.rect(8, 2, 32, 3, "k"); c.rect(9, 3, 30, 1, "N")                                             // mouth, dark inside
  c.hline(9, 2, 30, "k"); for (let x = 11; x < 38; x += 4) c.px(x, 3, "c")                       // grate
  c.hline(6, 10, 36, "k"); c.hline(7, 11, 34, "c")                                               // band
  c.rect(0, 11, 6, 10, "k"); c.rect(1, 12, 5, 8, "3"); c.hline(1, 12, 5, "4"); c.hline(1, 19, 5, "2")   // pipe socket stub
}
sprite("burner", { w: 48, h: 24 }, burnerBase)
sprite("burner_broken", { w: 48, h: 24 }, (c) => {
  burnerBase(c)
  c.line(30, 4, 27, 9, "k"); c.line(27, 9, 29, 15, "k"); c.line(31, 4, 28, 9, "g")                 // crack
  c.rect(12, 5, 6, 3, "h"); c.px(13, 4, "h"); c.rect(33, 6, 4, 2, "h")                             // soot
  c.line(38, 4, 41, 1, "k"); c.px(41, 0, "b")                                                       // bent grate bar
})
sprite("burner_glow", { w: 48, h: 24 }, hline(9, 3, 30, "y"), hline(10, 2, 28, "r"), hline(8, 4, 2, "5"), hline(38, 4, 2, "5"))
// Burner flame: a roaring blue-cored jet that licks up and flickers. Base on row 18 (burner mouth at burner y 2).
anim("burner_flame", { w: 48, h: 40, frames: 6, fps: 12 }, (c) => {
  const f = c.frame, tall = 30 + [0, 4, 7, 3, 6, 1][f]
  for (let y = 0; y < tall; y++) {
    const t = y / tall                                                                   // 0 at the mouth, 1 at the tip
    const sway = Math.sin(t * 5 + f * 1.3) * t * 2.5
    const hw = 7 * Math.sqrt(1 - t) * (0.55 + 0.45 * Math.sin(Math.min(1, t * 4 + 0.2) * Math.PI / 2)) + (Math.sin(f * 2.1 + y * 0.9) > 0.7 ? 1 : 0)
    if (hw < 0.6) continue
    for (let x = Math.round(24 + sway - hw); x <= Math.round(24 + sway + hw); x++) {
      const d = Math.abs(x + 0.5 - 24 - sway) / hw
      const k = d > 0.78 ? "B" : d > 0.5 ? "C" : t < 0.22 && d < 0.4 ? "U" : t < 0.3 && d < 0.55 ? "u" : d > 0.25 || t > 0.7 ? "y" : "Y"
      c.px(x, 39 - y, k)
    }
  }
  for (let i = 0; i < 3; i++) {                                                           // licks breaking off the tip
    const y = 39 - tall - ((f * 2 + i * 3) % 7), x = 24 + Math.round(Math.sin(i * 2 + f) * 3)
    if (y >= 0) { c.px(x, y, i % 2 ? "C" : "y"); c.px(x, y + 1, "B") }
  }
})
}
