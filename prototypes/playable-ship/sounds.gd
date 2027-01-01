extends Node
## Sounds. A recording in res://sfx wins: step.ogg, or step-1.ogg, step-2.ogg for takes picked at random, and
## wind.ogg for a loop. Any sound without a recording is made here in code when the game starts.

const RATE := 22050

var _bank: Dictionary[String, AudioStreamWAV] = {}
## Recordings found in res://sfx, by sound name.
var _takes: Dictionary[String, Array] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _loops: Dictionary[String, AudioStreamPlayer] = {}
var _wanted: Dictionary[String, float] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 7
	_bank["thump"] = _wav(_thump(0.32, 92.0, 0.5))
	_bank["boom"] = _wav(_thump(0.95, 44.0, 0.45))
	_bank["thunder"] = _wav(_noise_swell(2.6, 0.018))
	_bank["knock"] = _wav(_thump(0.16, 190.0, 0.55))
	_bank["step"] = _wav(_thump(0.07, 150.0, 0.35))
	_bank["clang"] = _wav(_ring([311.0, 742.0, 1180.0, 1893.0], 0.8, 6.0))
	_bank["clunk"] = _wav(_ring([128.0, 251.0, 560.0], 0.3, 17.0))
	_bank["click"] = _wav(_ring([420.0, 880.0], 0.14, 26.0))
	_bank["clink"] = _wav(_ring([2310.0, 3480.0, 5120.0], 0.3, 15.0))
	_bank["bell"] = _wav(_ring([659.0, 1318.0, 1976.0], 1.1, 4.0))
	_bank["creak"] = _wav(_creak(0.9, 85.0, 150.0))
	_bank["creak2"] = _wav(_creak(0.6, 150.0, 95.0))
	_bank["rope"] = _wav(_zip(0.2, 500.0, 1500.0))
	_bank["unrope"] = _wav(_zip(0.18, 1400.0, 500.0))
	_bank["whoosh"] = _wav(_noise_swell(0.5, 0.12))
	_bank["pop"] = _wav(_zip(0.1, 700.0, 260.0))
	_bank["zap"] = _wav(_zap(0.24))
	_bank["chirp"] = _wav(_chirp(0.085, 760.0, 1350.0))
	_bank["chime"] = _wav(_ring([2093.0, 4186.0, 6279.0], 1.3, 3.6))
	_find_recordings()
	preload("res://settings.gd").make_buses()
	for i: int in 14:
		var v: AudioStreamPlayer = AudioStreamPlayer.new()
		v.bus = "Effects"
		add_child(v)
		_voices.append(v)
	_add_loop("flow", _scrape(1.1))
	_add_loop("wind", _wind(3.0))
	_add_loop("scrape", _scrape(1.4))
	_add_loop("roll", _roll(1.2))
	_add_loop("rattle", _rattle(0.8))


## Everything comes out a little different each time, except what has to be in tune.
func play(sound: String, volume: float = 1.0, pitch: float = 1.0, in_tune: bool = false) -> void:
	var v: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % _voices.size()
	var takes: Array = _takes.get(sound, [])
	if takes.is_empty() and not _bank.has(sound):
		return
	v.stream = takes[_rng.randi() % takes.size()] if not takes.is_empty() else _bank[sound]
	v.volume_db = linear_to_db(clampf(volume, 0.001, 1.0)) - 4.0
	v.pitch_scale = maxf(0.1, pitch) * (1.0 if in_tune else _rng.randf_range(0.94, 1.06))
	v.play()


func set_loop(sound: String, volume: float, pitch: float = 1.0) -> void:
	_wanted[sound] = volume
	_loops[sound].pitch_scale = maxf(0.05, pitch)


func _process(dt: float) -> void:
	for k: String in _loops:
		var p: AudioStreamPlayer = _loops[k]
		var to: float = 0.0 if get_tree().paused else _wanted[k]
		var now: float = lerpf(db_to_linear(p.volume_db), to, 1.0 - exp(-12.0 * dt))
		p.volume_db = linear_to_db(maxf(0.0005, now))


func recorded(sound: String) -> int:
	return (_takes.get(sound, []) as Array).size()


func _find_recordings() -> void:
	# In an exported game the folder lists "name.ogg.import", so both spellings are read.
	for file: String in DirAccess.get_files_at("res://sfx"):
		var name: String = file.trim_suffix(".import")
		if not (name.ends_with(".ogg") or name.ends_with(".wav") or name.ends_with(".mp3")):
			continue
		var key: String = name.get_basename()
		var dash: int = key.rfind("-")
		if dash > 0 and key.substr(dash + 1).is_valid_int():
			key = key.substr(0, dash)
		var stream: AudioStream = load("res://sfx/" + name) as AudioStream
		if stream == null:
			continue
		if not _takes.has(key):
			_takes[key] = []
		if not _takes[key].has(stream):
			_takes[key].append(stream)


func _add_loop(sound: String, data: PackedFloat32Array) -> void:
	# Blend the end into the start so you can't hear the join.
	var n: int = data.size()
	var fade: int = int(n / 5.0)
	for i: int in fade:
		var k: float = float(i) / float(fade)
		data[i] = data[i] * sqrt(k) + data[n - fade + i] * sqrt(1.0 - k)
	data.resize(n - fade)
	var w: AudioStreamWAV = _wav(data, false)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = data.size()
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = "Ambience"
	p.stream = (_takes[sound][0] as AudioStream) if _takes.has(sound) else w
	p.volume_db = -60.0
	add_child(p)
	p.play()
	_loops[sound] = p
	_wanted[sound] = 0.0


func _wav(data: PackedFloat32Array, soften_end: bool = true) -> AudioStreamWAV:
	var peak: float = 0.001
	for s: float in data:
		peak = maxf(peak, absf(s))
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(data.size() * 2)
	var n: int = data.size()
	for i: int in n:
		var edge: float = minf(1.0, float(n - i) / 300.0) if soften_end else 1.0
		bytes.encode_s16(i * 2, int(data[i] / peak * edge * 27000.0))
	var w: AudioStreamWAV = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w


func _blank(seconds: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a


func _thump(seconds: float, hz: float, grit: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var phase: float = 0.0
	var low: float = 0.0
	for i: int in a.size():
		var t: float = float(i) / RATE
		var k: float = t / seconds
		phase += TAU * hz * (1.0 + 1.2 * exp(-t * 38.0)) / RATE
		low = lerpf(low, _rng.randf_range(-1, 1), 0.22)
		a[i] = sin(phase) * exp(-k * 5.0) + low * grit * exp(-t * 42.0) * 2.0
	return a


func _ring(parts: Array[float], seconds: float, fade: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	for i: int in a.size():
		var t: float = float(i) / RATE
		var s: float = 0.0
		for j: int in parts.size():
			s += sin(TAU * parts[j] * t) * exp(-t * fade * (1.0 + 0.6 * j)) / float(j + 1)
		a[i] = s + _rng.randf_range(-1, 1) * 0.5 * exp(-t * 160.0)
	return a


func _creak(seconds: float, from_hz: float, to_hz: float) -> PackedFloat32Array:
	# Wood sticks and slips: lots of small clicks ringing through a hollow plank.
	var a: PackedFloat32Array = _blank(seconds)
	var phase: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	var w: float = TAU * 430.0 / RATE
	var r: float = 0.982
	for i: int in a.size():
		var k: float = float(i) / float(a.size())
		phase += lerpf(from_hz, to_hz, k) * (1.0 + 0.2 * sin(k * 23.0)) / RATE
		var click: float = 0.0
		if phase >= 1.0:
			phase -= 1.0
			click = _rng.randf_range(0.5, 1.0)
		var y: float = click + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		a[i] = y * sin(k * PI)
	return a


func _zip(seconds: float, from_hz: float, to_hz: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var phase: float = 0.0
	for i: int in a.size():
		var k: float = float(i) / float(a.size())
		phase += TAU * lerpf(from_hz, to_hz, k) / RATE
		a[i] = (sin(phase) * 0.5 + _rng.randf_range(-1, 1) * 0.5) * sin(k * PI)
	return a


## A little whistle that slides up: the robot's voice.
func _chirp(seconds: float, from_hz: float, to_hz: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var phase: float = 0.0
	for i: int in a.size():
		var k: float = float(i) / float(a.size())
		phase += TAU * lerpf(from_hz, to_hz, k * k) / RATE
		a[i] = (sin(phase) * 0.75 + sin(phase * 2.0) * 0.2 + sin(phase * 3.0) * 0.08) * sin(k * PI)
	return a


## Electricity jumping: a handful of sharp little snaps, close together and dying away.
func _zap(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * RATE))
	var loud: float = 0.0
	var was: float = 0.0
	for i: int in out.size():
		var q: float = float(i) / float(out.size())
		if _rng.randf() < 130.0 / RATE:
			loud = _rng.randf_range(0.4, 1.0)
		loud *= 0.985
		var now: float = _rng.randf_range(-1.0, 1.0)
		out[i] = (now - was) * 0.5 * loud * (1.0 - q) * 0.6
		was = now
	return out


func _noise_swell(seconds: float, smooth: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var low: float = 0.0
	for i: int in a.size():
		low = lerpf(low, _rng.randf_range(-1, 1), smooth)
		a[i] = low * sin(float(i) / float(a.size()) * PI)
	return a


func _wind(seconds: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var l1: float = 0.0
	var l2: float = 0.0
	for i: int in a.size():
		l1 = lerpf(l1, _rng.randf_range(-1, 1), 0.06)
		l2 = lerpf(l2, l1, 0.08)
		a[i] = l2
	return a


func _scrape(seconds: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var low: float = 0.0
	for i: int in a.size():
		low = lerpf(low, _rng.randf_range(-1, 1), 0.28)
		a[i] = low * (0.65 + 0.35 * signf(sin(TAU * 31.0 * float(i) / RATE)))
	return a


func _roll(seconds: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var low: float = 0.0
	for i: int in a.size():
		var t: float = float(i) / RATE
		low = lerpf(low, _rng.randf_range(-1, 1), 0.05)
		a[i] = low * 2.2 + sin(TAU * 52.0 * t) * 0.35 * (0.6 + 0.4 * sin(TAU * 9.0 * t))
	return a


func _rattle(seconds: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = _blank(seconds)
	var ring: float = 0.0
	for i: int in a.size():
		if _rng.randf() < 22.0 / RATE:
			ring = 1.0
		ring *= 0.994
		a[i] = ring * sin(TAU * 240.0 * float(i) / RATE) + ring * _rng.randf_range(-0.3, 0.3)
	return a
