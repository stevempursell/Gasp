// GASP effects: kept simple, a few frames each, no outline (they glow). Light from the top left where it matters.
//   fx_sparks 24 x 24       anim 6 frames, no loop: a burst from the centre (12, 12) - welding, grinding, a pipe bursting
//   fx_steam 32 x 32        anim 8 frames, loop: a puff rising from the bottom centre (16, 31) and thinning out
//   drone_light_cone 48 x 64  the drone's lamp beam, apex at (24, 0), dithered so the scene shows through;
//                             also usable as a Godot light texture (one-colour version: drone_light_cone_mask)
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

const SPARKS = Array.from({ length: 9 }, (_, i) => [(i / 9) * Math.PI * 2 + hash(i, 1, 7) * 0.6, 0.6 + hash(i, 2, 7) * 0.6])
anim("fx_sparks", { w: 24, h: 24, frames: 6, fps: 16, loop: false }, (c) => {
  const f = c.frame
  if (f === 0) { c.rect(10, 10, 4, 4, "y"); c.rect(11, 11, 2, 2, "l"); return }           // flash
  for (const [a, sp] of SPARKS) {
    const r0 = f * 2.2 * sp, r1 = r0 + 3 - f * 0.4, g = f * f * 0.12                       // streaks fly out and fall
    const x0 = 12 + Math.cos(a) * r0, y0 = 12 + Math.sin(a) * r0 + g, x1 = 12 + Math.cos(a) * r1, y1 = 12 + Math.sin(a) * r1 + g
    if (f > 4 && sp < 0.9) continue
    c.line(Math.round(x0), Math.round(y0), Math.round(x1), Math.round(y1), f < 3 ? "y" : "C")
    c.px(Math.round(x1), Math.round(y1), f < 3 ? "Y" : f < 5 ? "y" : "B")                    // hot tip
  }
  if (f < 3) { c.px(11, 11, "Y"); c.px(12, 12, "y") }
})

// Steam puff: three balls that rise, swell and thin into dither. Lit top-left (V), shaded bottom-right (q).
anim("fx_steam", { w: 32, h: 32, frames: 8, fps: 10 }, (c) => {
  const f = c.frame
  for (let i = 0; i < 3; i++) {
    const t = ((f + i * 2.7) % 8) / 8                                                        // each ball's own age
    const cx = 16 + Math.sin(t * 5 + i) * 3, cy = 30 - t * 24, r = 2 + t * 6, dens = 1 - t
    for (let y = Math.floor(cy - r); y <= cy + r; y++) for (let x = Math.floor(cx - r); x <= cx + r; x++) {
      if (x < 0 || y < 0 || x > 31 || y > 31) continue
      const dx = (x + 0.5 - cx) / r, dy = (y + 0.5 - cy) / r, d = dx * dx + dy * dy
      if (d > 1) continue
      if ((BAYER4[y % 4][x % 4] + 0.5) / 16 > dens * 2.0 - d * 0.6) continue                  // thins out as it ages
      c.px(x, y, dx + dy < -0.5 ? "l" : dx + dy < 0.3 ? "V" : "S")
    }
  }
})

// Drone light cone: a soft beam widening downward, brightest near the lamp and along the middle.
const cone = (c, mask) => {
  for (let y = 0; y < 64; y++) {
    const hw = 3 + y * 0.32, t = y / 63
    for (let x = 0; x < 48; x++) {
      const d = Math.abs(x + 0.5 - 24) / hw
      if (d > 1) continue
      if (mask) { c.px(x, y, "Y"); continue }
      const s = Math.pow(1 - t, 1.4) * (1 - d * d * 0.8)
      if ((BAYER4[y % 4][x % 4] + 0.5) / 16 < s * 0.5) c.px(x, y, s > 0.8 ? "l" : "Y")
    }
  }
}
sprite("drone_light_cone", { w: 48, h: 64 }, (c) => cone(c, false))
sprite("drone_light_cone_mask", { w: 48, h: 64 }, (c) => cone(c, true))
}
