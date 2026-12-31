extends Node
## The music. Four pieces, each going round without a join: the title, calm skies, into the storm, and aboard a
## wreck. The
## game says which mood it's in, and one piece fades into the next.

const PIECES: Array[String] = ["title", "calm", "storm", "wreck"]
const FADE := 3.0

var _players: Dictionary[String, AudioStreamPlayer] = {}
var _level: Dictionary[String, float] = {}
## The piece that's wanted now. "" is silence.
var mood: String = "calm"
## Whether the title screen is showing. main.gd sets it.
var is_title: Callable = func() -> bool: return false
## The storm piece stays a while after you climb out, so it doesn't flicker at the storm's edge.
var _storm_hold: float = 0.0
var _on_wreck: bool = false
## Everything stops when the storm opens.
var quiet: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	preload("res://settings.gd").make_buses()
	for piece: String in PIECES:
		var stream: AudioStreamOggVorbis = load("res://music/%s.ogg" % piece) as AudioStreamOggVorbis
		if stream == null:
			continue
		stream.loop = true
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Music"
		p.stream = stream
		p.volume_db = -60.0
		add_child(p)
		_players[piece] = p
		_level[piece] = 0.0


## Chooses the piece from what's happening: aboard a wreck, down in the storm, or neither.
func choose(on_wreck: bool, storm: float) -> void:
	_on_wreck = on_wreck
	if storm > 0.04:
		_storm_hold = 6.0


func _process(dt: float) -> void:
	if not get_tree().paused:
		_storm_hold = maxf(0.0, _storm_hold - dt)
	mood = "wreck" if _on_wreck else ("storm" if _storm_hold > 0.0 else "calm")
	if is_title.call():
		mood = "title"
	for piece: String in _players:
		var p: AudioStreamPlayer = _players[piece]
		var want: float = 1.0 if piece == mood and not (quiet and mood != "title") else 0.0
		_level[piece] = move_toward(_level[piece], want, dt / FADE)
		var level: float = _level[piece]
		if level > 0.0 and not p.playing:
			p.play()
		elif level <= 0.0 and p.playing:
			p.stop()
		# An equal-power fade, a little under the sounds of the ship.
		p.volume_db = linear_to_db(maxf(0.0005, sin(level * PI * 0.5))) - 7.0


## How loud a piece is now, from 0 to 1. For the checks.
func level_of(piece: String) -> float:
	return _level.get(piece, 0.0)
