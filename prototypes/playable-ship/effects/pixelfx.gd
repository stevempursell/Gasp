extends RefCounted
## Chunky pixel effects drawn straight onto a canvas: fire, lightning bolts and bubbles.
## Ported from Sprite Fusion's MIT-licensed pixel-art VFX (fire, lightning, bubbles), Copyright (c) 2026 Hugo Duprez.
## The original recipes are kept in third_party/spritefusion-vfx; see docs/licenses.md.

const FIRE: Array[Color] = [Color("ffffff"), Color("fff3a6"), Color("ffe26b"), Color("ffc23d"), Color("ff8a2a"),
	Color("f2561d"), Color("c9281f"), Color("8a1f17"), Color("4a1712")]
const VOLT: Array[Color] = [Color("ffffff"), Color("e9f8ff"), Color("a3dcff"), Color("5eb0ff"), Color("5b6cff"),
	Color("4733c4"), Color("2a1b78")]
## Each layer of a tongue of flame: how wide, how tall, and which colour of the ramp.
const LAYERS: Array[Vector3] = [Vector3(1.0, 1.0, 6), Vector3(0.76, 0.86, 4), Vector3(0.54, 0.68, 2), Vector3(0.3, 0.42, 0)]


static func rnd(n: int, k: int = 0) -> float:
	return float((((n + 1 + k * 7919) * 2654435761) & 0xFFFFFFFF) % 100000) / 100000.0


static func noise(x: float, seed: int = 0) -> float:
	var i: int = floori(x)
	var f: float = x - float(i)
	var u: float = f * f * (3.0 - 2.0 * f)
	var a: float = rnd(i, seed) * 2.0 - 1.0
	return a + (rnd(i + 1, seed) * 2.0 - 1.0 - a) * u


static func flick(t: float) -> float:
	return 0.74 + 0.16 * noise(t * 7.3, 1) + 0.1 * noise(t * 19.0, 2)


## One tongue of flame, in whole pixels of size px, its foot at "at", h pixels tall and about w wide. sx leans it.
static func tongue(ci: CanvasItem, at: Vector2, px: float, h: float, w: float, sx: float, t: float, n: int) -> void:
	if h < 1.0:
		return
	for layer: Vector3 in LAYERS:
		var tall: float = h * layer.y
		var col: Color = FIRE[int(layer.z)]
		for r: int in int(tall) + 1:
			var u: float = float(r) / maxf(1.0, tall)
			var half: float = w * layer.x * pow(1.0 - u, 0.85) * minf(1.0, (float(r) + 1.5) / 3.5) + noise(t * 9.0 + float(r) * 0.45, n) * 0.5
			if half < 0.3:
				continue
			var cx: float = sx * u * u * layer.y + noise(t * 4.0 + float(r) * 0.2, n + 7) * u * 1.1
			var x0: float = roundf(cx - half)
			var x1: float = roundf(cx + half)
			ci.draw_rect(Rect2(at.x + x0 * px, at.y - float(r + 1) * px, (x1 - x0 + 1.0) * px, px), col)


## A burner's fire: three tongues, loose licks of flame coming off the top, and embers. "tall" is in the canvas's
## own units. Nothing is remembered between frames: it all comes from the time, so it costs nothing to keep.
static func fire(ci: CanvasItem, base: Vector2, tall: float, t: float, seed: int = 0, px: float = 1.5) -> void:
	var at: Vector2 = (base / px).round() * px
	var rows: float = tall / px
	var fl: float = 0.9 + 0.1 * flick(t + float(seed))
	var tips: Array[Vector2] = []
	for i: int in [1, 2, 0]:
		var n: int = 37 + seed * 11 + i
		var leap: float = maxf(0.0, noise(t * 2.6 + float(n) * 3.1, n + 70) - 0.55) * 1.6
		var share: float = [0.62, 1.0, 0.7][i]
		var h: float = rows * share * (1.0 + 0.25 * noise(t * 3.3 + float(n) * 1.7, n) + leap * 0.6) * fl
		var dx: float = float(i - 1) * 2.6
		var lean: float = noise(t * 2.2 + float(n), n + 40) * 2.0 - dx * 0.25
		tongue(ci, at + Vector2(dx * px, 0.0), px, h, 2.1 + 0.9 * share, lean, t, n * 13)
		tips.append(at + Vector2((dx + lean * 0.8) * px, -h * 0.9 * px))
	# Licks: small blobs of flame that break off the tips and rise.
	for k: int in 5:
		var life: float = 0.26 + 0.1 * rnd(k, seed + 3)
		var ph: float = fposmod(t + rnd(k, seed + 5) * life, life) / life
		var from: Vector2 = tips[k % 3]
		var p: Vector2 = from + Vector2((rnd(k, seed + 9) - 0.5) * 10.0 * ph, -ph * rows * 0.5) * px
		var r: float = (1.6 - ph) * px
		p = (p / px).round() * px
		ci.draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), FIRE[5] if ph < 0.5 else FIRE[6])
		if ph < 0.65:
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.5 + Vector2(0, -px * 0.3), Vector2(r, r)), FIRE[2] if ph < 0.3 else FIRE[4])
	# Embers: single hot pixels that wander up and go out.
	for k: int in 6:
		var life: float = 0.9 + 1.3 * rnd(k, seed + 21)
		var ph: float = fposmod(t + rnd(k, seed + 23) * life, life) / life
		var x: float = (rnd(k + int(t / life + rnd(k, seed + 23)), seed + 25) - 0.5) * 9.0 + sin(t * 3.0 + float(k)) * 2.5 * ph
		var p: Vector2 = at + Vector2(x, -rows * (0.5 + 1.2 * ph)) * px
		p = (p / px).round() * px
		var c: Color = (FIRE[2] if sin(t * 22.0 + float(k) * 3.0) > -0.2 else FIRE[4]) if ph < 0.5 else (FIRE[4] if ph < 0.8 else FIRE[6])
		ci.draw_rect(Rect2(p, Vector2(px, px)), c)
	# A soft warm glow behind it all.
	ci.draw_circle(at + Vector2(0, -rows * 0.4 * px), rows * 0.75 * px, Color(1.0, 0.69, 0.38, 0.07 * fl))


## The crooked paths of a bolt from a to b, in pixels: an array of {"pts": PackedVector2Array, "w": float}.
static func bolt(rng: RandomNumberGenerator, a: Vector2, b: Vector2, jag: float = 0.32, forks: float = 0.35, w: float = 1.0, depth: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var length: float = a.distance_to(b)
	var pts: PackedVector2Array = PackedVector2Array([a, b])
	var off: float = length * jag
	while float(pts.size()) < 2.0 + length / 3.0:
		var nxt: PackedVector2Array = PackedVector2Array([pts[0]])
		for i: int in pts.size() - 1:
			var d: Vector2 = pts[i + 1] - pts[i]
			var l: float = maxf(d.length(), 1.0)
			var o: float = rng.randf_range(-off, off)
			nxt.append((pts[i] + pts[i + 1]) * 0.5 + Vector2(-d.y, d.x) / l * o)
			nxt.append(pts[i + 1])
		pts = nxt
		off *= 0.52
	out.append({"pts": pts, "w": w})
	if depth < 2:
		for i: int in range(2, pts.size() - 3):
			if rng.randf() < forks / float(1 + depth) / maxf(4.0, float(pts.size()) / 6.0):
				var to: Vector2 = pts[mini(pts.size() - 1, i + 3)]
				var ang: float = (to - pts[i]).angle() + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.35, 0.9)
				var l: float = (length - float(i) / float(pts.size()) * length) * rng.randf_range(0.25, 0.55)
				out.append_array(bolt(rng, pts[i], pts[i] + Vector2.from_angle(ang) * l, jag * 1.1, forks, w * 0.55, depth + 1))
	return out


## Draws a bolt made by bolt(). k is how bright it is, from 1 down to 0. px is the size of one pixel.
static func draw_bolt(ci: CanvasItem, paths: Array[Dictionary], origin: Vector2, px: float, k: float) -> void:
	for p: Dictionary in paths:
		var pts: PackedVector2Array = p["pts"]
		var thick: bool = float(p["w"]) >= 1.0
		for i: int in pts.size() - 1:
			var q: Vector2 = origin + pts[i].floor() * px
			var d: Vector2 = pts[i + 1] - pts[i]
			var steps: int = maxi(1, ceili(maxf(absf(d.x), absf(d.y))))
			for s: int in steps:
				q = origin + (pts[i] + d * float(s) / float(steps)).floor() * px
				if k > 0.45 and thick:
					ci.draw_rect(Rect2(q - Vector2(px, px) * 1.5, Vector2(px, px) * 4.0), Color(VOLT[4], (k - 0.45) * 0.9))
				if k > 0.25 and (thick or float(p["w"]) > 0.4):
					ci.draw_rect(Rect2(q, Vector2(px, px) * 2.0), VOLT[2])
				ci.draw_rect(Rect2(q, Vector2(px, px)), VOLT[0] if thick and k > 0.3 else VOLT[2])


## The bubbles recipe's colours: highlight, lit, rim, shade.
const BUBBLE: Array[Color] = [Color("ffffff"), Color("c6f3ff"), Color("68bfe6"), Color("2f7fb6")]


## One bubble, r pixels across its radius, in whole pixels of size px: a rim, a bright glint up and to the left and a
## softer one opposite, with a faint glow round it. "a" fades the whole thing.
static func bubble(ci: CanvasItem, at: Vector2, r: float, px: float, a: float = 1.0) -> void:
	var c: Vector2 = (at / px).floor()
	ci.draw_circle(at, (r * 2.4 + 2.0) * px, Color(BUBBLE[2], 0.10 * a))
	if r < 1.0:
		ci.draw_rect(Rect2(c * px, Vector2(px, px)), Color(BUBBLE[1], a))
		return
	var step: float = 0.5 / r
	var ang: float = 0.0
	while ang < TAU:
		var q: Vector2 = (c + Vector2(cos(ang), sin(ang)) * r).round()
		ci.draw_rect(Rect2(q * px, Vector2(px, px)), Color(BUBBLE[2] if sin(ang) > -0.3 else BUBBLE[1], a))
		ang += step
	var hi: Vector2 = (c - Vector2(r, r) * 0.45).round()
	ci.draw_rect(Rect2(hi * px, Vector2(px, px)), Color(BUBBLE[0], a))
	if r >= 2.5:
		ci.draw_rect(Rect2((hi + Vector2(1, 0)) * px, Vector2(px, px)), Color(BUBBLE[1], a))
		ci.draw_rect(Rect2((hi + Vector2(0, 1)) * px, Vector2(px, px)), Color(BUBBLE[1], a))
	if r >= 2.0:
		ci.draw_rect(Rect2((c + Vector2(r, r) * 0.5).round() * px, Vector2(px, px)), Color(BUBBLE[1], a))


## A bubble bursting: a half ring opening outward with two flecks thrown up. k runs from 0 to 1.
static func pop(ci: CanvasItem, at: Vector2, r: float, px: float, k: float) -> void:
	var c: Vector2 = at / px
	var rr: float = r + 1.0 + k * 3.0
	var ang: float = 0.0
	while ang < TAU:
		if sin(ang) < 0.2:
			var q: Vector2 = (c + Vector2(cos(ang) * rr, sin(ang) * rr * 0.5)).round()
			ci.draw_rect(Rect2(q * px, Vector2(px, px)), Color(BUBBLE[0] if k < 0.5 else BUBBLE[1], 1.0 - k))
		ang += 0.5 / rr
	if r > 1.5:
		ci.draw_rect(Rect2((c + Vector2(-2, -2.0 - k * 4.0)).round() * px, Vector2(px, px)), Color(BUBBLE[1], 1.0 - k))
		ci.draw_rect(Rect2((c + Vector2(2, -3.0 - k * 5.0)).round() * px, Vector2(px, px)), Color(BUBBLE[1], 1.0 - k))
