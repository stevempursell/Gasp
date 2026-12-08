// GASP player after Steve's character guide (reference 11), facing right (flip for left). Drawn fresh in pxl.
// One body, three swappable heads: bare (spiky brown hair, brass clip), mask (iron, glowing orange eye),
// helmet (round steel, square brass faceplate). Body: tan coat with a stand-up collar and brass buckles, grey patched
// trousers, tall buckled boots, chunky gloves, a big pack with pouches and an orange bedroll on top.
// Every frame is 32 x 48 with the outline; boot soles on the bottom row.
//   player_<move>          bare head      sheet "player"
//   player_mask_<move>     iron mask      sheet "player_mask"
//   player_helmet_<move>   steel helmet   sheet "player_helmet"
//   moves: idle (4), walk (8), climb (4), carry_idle (2), carry_walk (8); same frames and timing in all three sheets,
//   so swapping the head = swapping the SpriteFrames (or the animation prefix) mid-animation.
//   head_bare / head_mask / head_helmet: the heads alone (16 x 16), for menus and the wardrobe.
// Carry hand point (the crate's bottom-front rests here): (29, 21) in the frame, one row lower on dipped frames.
include("palette.px.js")
{ // (block scope: files that include each other share one scope)

const W = 30, H = 46           // body; selout grows it to 32 x 48

function grid(c, rows, ox, oy) {
  rows.forEach((r, y) => [...r].forEach((k, x) => { if (k !== ".") c.px(ox + x, oy + y, k) }))
}

// ---- Heads, drawn at (13, 0) + bob. Face to the right.
const HEADS = {
  bare: [
    "....n..n",
    "..nmm.nmn",
    ".nmmbbmbmn",
    "mmmbbbbbmmn",
    "cmmbgo bbmmm".replace(" ", "b"),
    "cmmmgommmmmm",
    "cmmm885888m",
    "cmmm458k858",
    "cmm4588888885",
    ".cm458888888",
    ".cc4558888k5".replace("k", "4"),
    "..c445555554",
    "...44444",
  ],
  mask: [
    "...icccci",
    ".icmmmmmmci",
    "icmbbmmmmmci",
    "icmbmmmmmmmci",
    "icmgzzgmmcccci",
    "icgiiigmc1CYc",
    "icgiiigmc1yCc",
    "icmgzzgmc111c",
    "icmmmmmmmmmmc",
    ".icmmmmcSkSkc",
    ".iccmmmcSkSk",
    "..iiccccii",
  ],
  helmet: [
    "....MqqqM",
    "..MqSVVVSqM",
    ".MqSVVSSSSqM",
    "MqSVSSSSSzggz",
    "MqSSSSSSSgtTtg",
    "MqSSSSSSSgtUtg",
    "MqSSCSSSSgttTg",
    "MpqSSSSSSgtttg",
    ".MpqSSSSSzggz",
    ".MppqqSSqqM",
    "..MMppppM",
    "...bzzb",
  ],
}

// ---- Pack (h w v x canvas-leather, brass buckles) with the orange bedroll on top. Origin (1, 6).
const PACK = [
  "...BCCCCCCCB",
  "..BCyyCCCCCCB",
  "..CyCCCCCCCCB",
  "..CBCCCCCCCRB",
  "...BBBBBBBBR",
  "..wxxxxxxxxw",
  ".hwvvvvvvvvvw",
  ".hwwgzwvvvvvw",
  ".hwvwwvvvvvvw",
  "hvvvvvvvvvvvw",
  "hvxxxxxvvvvvw",
  "hvxsgsxvvvvvw",
  "hvxsssxvvvvvw",
  "hvxxxxxvvvvvw",
  "hvvvvvvvvvvw",
  "hhvvvvvvvvvw",
  ".hwwgwwwvvw",
  ".hhwwwwwwww",
  "..hhhhhhhh",
]
const BOOT_FRONT = ["12663.", "12663.", "1gzgz.", "126633", "1266733", "12663333", "11111111"]
const BOOT_BACK  = ["1226..", "1226..", "1czc..", "12226.", "122266.", "1222226.", "1111111."]

// A leg from the hip (under the coat) to the boot top. footX = boot's heel column, lift = px off the ground.
function leg(c, hipX, footX, lift, front) {
  const ay = 38 - lift, ax = footX + 2
  const bend = lift > 0 ? Math.ceil(lift / 2) + 1 : 0
  const kx = Math.round((hipX + ax) / 2) + bend, ky = Math.round((30 + ay) / 2) - Math.floor(bend / 2)
  const [d, m, l] = front ? ["p", "M", "q"] : ["N", "O", "p"]
  const seg = (x0, y0, x1, y1) => {
    for (let y = y0; y <= y1; y++) {
      const t = y1 === y0 ? 0 : (y - y0) / (y1 - y0), cx = Math.round(x0 + (x1 - x0) * t)
      c.px(cx - 2, y, l); c.px(cx - 1, y, m); c.px(cx, y, m); c.px(cx + 1, y, d)
    }
  }
  seg(hipX, 29, kx, ky); seg(kx, ky, ax, ay)
  if (front) { c.px(kx - 1, ky, "S"); c.px(kx, ky, "S"); c.px(kx - 1, ky + 1, "q") }       // knee patch
  grid(c, front ? BOOT_FRONT : BOOT_BACK, footX, ay + 1)
}

// The coat, tan (wood ramp 6 3 7 4 5): stand-up collar, brass buckles down the front, belt, skirt to the knee.
function coat(c, b, hem) {
  c.poly([13, 12 + b, 24, 12 + b, 26, 15 + b, 26, 22 + b, 28 + hem, 31, 10 + hem, 31, 12, 22 + b], "4")
  const edge = (y) => (y <= 22 + b ? 24 : 24 + Math.round((y - 22 - b) * 0.35))
  for (let y = 12 + b; y < 32; y++) {
    for (let x = edge(y) + 1; x < 29; x++) if (c.is(x, y, "4")) c.px(x, y, "7")       // front panel in shade
    if (c.is(edge(y), y, "47")) c.px(edge(y), y, "3")                                    // the coat's front edge
  }
  c.line(16, 23 + b, 14 + hem, 30, "7"); c.line(17, 24 + b, 15 + hem, 30, "5")           // back fold, lit side
  c.line(21, 23 + b, 21, 30, "7"); c.line(20, 25 + b, 20, 29, "5")                       // middle fold
  c.hline(10 + hem, 30, 19, "7"); c.hline(11 + hem, 31, 17, "3")                         // hem, turned up
  c.hline(12, 21 + b, 14, "2"); c.hline(12, 20 + b, 14, "6"); c.px(25, 20 + b, "g"); c.px(25, 21 + b, "z")   // belt
  c.hline(14, 12 + b, 5, "5"); c.px(13, 13 + b, "5"); c.px(14, 13 + b, "8")              // lit shoulder
  for (const y of [15, 18, 24]) { c.px(edge(y + b) + 1, y + b, "g"); c.px(edge(y + b) + 2, y + b, "z") }   // brass buckles
  c.px(13, 27, "7"); c.px(14, 28, "7")                                                    // wear on the skirt
  // stand-up collar round the neck, up to the jaw
  c.rect(19, 10 + b, 6, 3, "7"); c.vline(19, 9 + b, 3, "5"); c.vline(24, 10 + b, 3, "3"); c.px(20, 10 + b, "8")
}

// Sleeve from the shoulder through an elbow to the hand, 4 px wide, lit on the left. Chunky glove at the end.
function arm(c, pts, back) {
  const [L, M, D] = back ? ["7", "3", "6"] : ["5", "4", "7"]
  for (let s = 0; s + 1 < pts.length; s++) {
    const [sx, sy] = pts[s], [hx, hy] = pts[s + 1], n = Math.max(Math.abs(hx - sx), Math.abs(hy - sy))
    for (let i = 0; i <= n; i++) {
      const t = n ? i / n : 0, x = Math.round(sx + (hx - sx) * t), y = Math.round(sy + (hy - sy) * t)
      c.px(x - 1, y, L); c.px(x, y, M); c.px(x + 1, y, M); c.px(x + 2, y, D)
    }
  }
  const [px, py] = pts[pts.length - 2], [hx, hy] = pts[pts.length - 1]
  const horiz = Math.abs(hx - px) > Math.abs(hy - py)
  const gx = horiz ? hx + Math.sign(hx - px) * 2 : hx, gy = horiz ? hy : hy + (hy > py ? 2 : -3)
  c.rect(gx - 1, gy, 5, 4, back ? "1" : "2"); c.hline(gx - 1, gy, 5, back ? "2" : "6"); c.px(gx + 3, gy + 3, "1")
  c.hline(gx - 1, horiz ? gy : (hy > py ? gy - 1 : gy + 4), 5, "6")                     // cuff
}

// pose: { b, back: [footX, lift], front: [footX, lift], hem, arm: "side" | "carry" | "up", swing, reach, reachBack, blink }
function player(c, p, head) {
  const b = p.b || 0
  if (p.arm === "up") arm(c, [[17, 14 + b], [23, 10 + b], [24, 1 + (p.reachBack || 0)]], true)   // far arm, climbing
  grid(c, PACK, 1, 6 + b)
  leg(c, 15, p.back[0], p.back[1], false)
  leg(c, 20, p.front[0], p.front[1], true)
  coat(c, b, p.hem || 0)
  c.line(14, 12 + b, 19, 16 + b, "1"); c.px(17, 14 + b, "g"); c.hline(12, 22 + b, 3, "1")   // pack straps, buckle
  grid(c, HEADS[head], 13, b - 1)
  if (head === "bare" && p.blink) c.px(21, 6 + b, "5")
  if (p.arm === "carry") arm(c, [[21, 14 + b], [24, 18 + b], [27, 18 + b]])
  // climbing: the elbow swings out in front and the hand goes up past the face, never across it
  else if (p.arm === "up") arm(c, [[22, 14 + b], [27, 12 + b], [27, 1 + (p.reach || 0)]])
  else arm(c, [[21, 13 + b], [21 + Math.round((p.swing || 0) / 2), 18 + b], [21 + (p.swing || 0), 23 + b]])
}

const STAND = { back: [10, 0], front: [18, 0] }
const stride = (f) => {
  const a = (f / 8) * Math.PI * 2, cs = Math.cos(a), sn = Math.sin(a)
  return {
    front: [14 + Math.round(5 * cs), Math.round(2 * Math.max(0, -sn))],
    back: [14 - Math.round(5 * cs), Math.round(2 * Math.max(0, sn))],
    b: Math.abs(cs) > 0.7 ? 1 : 0, swing: -Math.round(2 * cs), hem: Math.round(cs * 0.6),
  }
}
const CLIMB = [
  { front: [19, 6], back: [12, 0], reach: 0, reachBack: 5 },
  { front: [18, 3], back: [13, 3], reach: 3, reachBack: 3, b: 1 },
  { front: [18, 0], back: [12, 6], reach: 5, reachBack: 0 },
  { front: [18, 3], back: [13, 3], reach: 3, reachBack: 3, b: 1 },
]

for (const [head, pre] of [["bare", "player"], ["mask", "player_mask"], ["helmet", "player_helmet"]]) {
  anim(`${pre}_idle`, { w: W, h: H, selout: "k", frames: 4, fps: 3 }, (c) => player(c, { ...STAND, b: c.frame >= 2 ? 1 : 0, blink: c.frame === 3 }, head))
  anim(`${pre}_walk`, { w: W, h: H, selout: "k", frames: 8, fps: 10 }, (c) => player(c, stride(c.frame), head))
  anim(`${pre}_climb`, { w: W, h: H, selout: "k", frames: 4, fps: 6 }, (c) => player(c, { ...CLIMB[c.frame], arm: "up" }, head))
  anim(`${pre}_carry_idle`, { w: W, h: H, selout: "k", frames: 2, fps: 2 }, (c) => player(c, { ...STAND, arm: "carry", b: c.frame }, head))
  anim(`${pre}_carry_walk`, { w: W, h: H, selout: "k", frames: 8, fps: 9 }, (c) => player(c, { ...stride(c.frame), arm: "carry" }, head))
  sheet(pre, [`${pre}_idle`, `${pre}_walk`, `${pre}_climb`, `${pre}_carry_idle`, `${pre}_carry_walk`], { pad: 1 })
  sprite(`head_${head}`, { w: 14, h: 14, selout: "k" }, (c) => grid(c, HEADS[head], 0, 0))
}
}
