extends RefCounted
## Jobs from the convoy's rafts: families who stayed up here and moored together. You take a job at a raft and hand
## it in at any raft, because they pass word to each other by lamp. A job pays in findings or parts, and every one
## you finish is remembered.

const Flight := preload("res://flight.gd")
const World := preload("res://world.gd")
const OpenSky := preload("res://open_sky.gd")
const Errands := preload("res://errands.gd")
const Chapters := preload("res://chapters.gd")

## Each job: who asks, what they say, what you hand over ("heat" comes out of the tank, "air" out of the oxygen tank,
## the rest out of the stores), a logbook page you must have found if it needs one, and what they give you.
## "proof" is something you must have done: "depth" is how far down the ship has been (a height, lower is deeper),
## "caught" is how many lightning strikes the storm battery has kept. "after" keeps a job off the board until
## another is done, so the board asks for more as the rafts come to trust you, and sends you further down.
const JOBS: Array[Dictionary] = [
	{"key": "heat", "from": "Bess Holloway", "title": "Heat for the raft",
		"ask": "Our burner has been out for two days and the little ones are cold. If you can spare forty heat from your tank, we'd be so glad of it.",
		"give": {"heat": 40}, "reward": {"sample": 2},
		"thanks": "Bess has the burner going again, and she's sent over two jars of air her brother collected."},
	{"key": "scrap", "from": "Old Tam", "title": "Iron for the keel",
		"ask": "There's a split in the raft's keel and I've nothing left to patch it with. Six pieces of scrap would see it mended before the next blow.",
		"give": {"scrap": 6}, "reward": {"drawing": 1, "instrument": 1},
		"thanks": "Tam's patching the keel already, and he's given you a drawing and a brass level he says he's too old to read."},
	{"key": "canary", "from": "Bess Holloway", "title": "Word of the Tin Canary",
		"ask": "My brother Will flew the Tin Canary, a little yellow air-tester, and she went quiet somewhere past the Wren's Errand. If you find her, would you bring me the page from her logbook, so I know what became of him?",
		"page": 101, "reward": {"drawing": 2},
		"thanks": "Bess read the page twice and thanked you. She's given you Will's drawings, because he'd have wanted them used."},
	{"key": "fish", "from": "Old Tam", "title": "Something for the pot",
		"ask": "We've had nothing but pumpkin since the convoy went down. Three fish would make a proper supper for the whole raft.",
		"give": {"fish": 3}, "reward": {"part": 2},
		"thanks": "Supper's on, and Tam has turned you two repair parts on his lathe by way of thanks."},
	{"key": "air", "from": "Bess Holloway", "title": "Air for the little ones", "after": "heat",
		"ask": "The children's masks are nearly spent and our bottles with them. There's good air in the pale pockets down in the storm, if your scoop can catch it. Two minutes of it from your oxygen tank would see us through.",
		"give": {"air": 120}, "reward": {"instrument": 2},
		"thanks": "Bess filled every bottle on the raft, and pressed two of her husband's instruments into your hands."},
	{"key": "deep", "from": "Old Tam", "title": "How hot does it run?", "after": "scrap",
		"ask": "I flew the second band for thirty years and never dared the third. Take her down where the currents run white and come back to tell me it's true what they say. Your gauges will remember it.",
		"proof": {"depth": -45.0}, "reward": {"drawing": 2, "part": 1},
		"thanks": "Tam listened to every word, then fetched his old drawings from under the bunk. He says they're wasted on a man who never went."},
	{"key": "bolt", "from": "Old Tam", "title": "Lightning in a jar", "after": "deep",
		"ask": "They say a ship with a storm battery can drink lightning. Catch three strikes in yours and come and tell me how it sounded, and I'll show you what I've been saving.",
		"proof": {"caught": 3}, "reward": {"drawing": 2, "instrument": 2},
		"thanks": "Tam laughed until he coughed. Then he gave you the drawings and instruments off the ship he lost, because you've a better use for them."},
	# Ember Reach's mission office. The city wants what only a ship that dives can bring it.
	{"key": "city_iron", "at": "city", "from": "Harbourmaster Marlow", "title": "Iron for the second pier",
		"ask": "We're building a second pier so more than one ship can tie up, and the foundry's short of iron. Ten pieces of scrap off the wrecks would see the frame up.",
		"give": {"scrap": 10}, "reward": {"drawing": 2, "part": 1},
		"thanks": "Marlow had the scrap carted off to the foundry before you'd finished counting it, and sent back two ship drawings and a repair part."},
	{"key": "city_fish", "at": "city", "from": "Odile at the Kettle", "title": "Fish for the Kettle",
		"ask": "Half the city eats at my counter and I've had no fresh fish in a week. Bring me four and I'll see you're looked after.",
		"give": {"fish": 4}, "reward": {"part": 2},
		"thanks": "Odile has the fish in the pan already, and she's had two repair parts sent down from her brother's shop."},
	{"key": "city_air", "at": "city", "from": "Doctor Sen", "title": "Good air for the bubble", "after": "city_iron",
		"ask": "The bubble over the city is fed from the pale pockets down in the storm, and our own scoops can't keep up with it. A minute and a half of good air from your oxygen tank would help more than you'd think.",
		"give": {"air": 90}, "reward": {"instrument": 2, "sample": 1},
		"thanks": "Doctor Sen piped your air straight into the works, and gave you two instruments and a sample she's finished with."},
	{"key": "city_sound", "at": "city", "from": "Doctor Sen", "title": "A reading from the third band", "after": "city_iron",
		"ask": "Nobody knows how far down the Deep Flue goes, and I'd like to. Take your ship down to the third band, where the currents run white, and your gauges will bring me back the reading.",
		"proof": {"depth": -45.0}, "reward": {"drawing": 3},
		"thanks": "Doctor Sen copied the reading off your gauges twice over. She says the Flue goes deeper still, and gave you three ship drawings from the city's own yard."},
]


## Whose board is up: "raft" for the rafts, "city" for Ember Reach's mission office.
static var where: String = "raft"
## The tags of the kept-whole crates you have with you ("job:<key>", "ship:<mark>"). The game keeps this up to date,
## so a job can tell whether its crate's come home.
static var aboard: Array[String] = []
## The raft you've stopped beside, by its key, or "". Something promised to a raft can only be handed over there.
static var beside: String = ""
## The street you're tied up at, by its key in cities.gd, or "".
static var pier: String = ""


## The jobs on the board now: the ones asked for here, and any you've taken elsewhere and could hand in. Those
## still waiting for an earlier one to be done are left off.
static func listed(f: Flight) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if World.open:
		# In the open sky the city's board is made up fresh each time you come home, and only it has work.
		for key: String in World.board:
			out.append(job(key))
		for key: String in f.jobs:
			if state(f, key) == TAKEN and not World.board.has(key) and not job(key).is_empty():
				out.append(job(key))
		return out
	for j: Dictionary in JOBS:
		if String(j.get("at", "raft")) != where and state(f, j["key"]) != TAKEN:
			continue
		if not j.has("after") or state(f, String(j["after"])) == DONE or state(f, j["key"]) != NEW:
			out.append(j)
	return out
const WORDS: Dictionary[String, String] = {"air": "seconds of air", "heat": "heat", "scrap": "scrap", "fish": "fish", "drawing": "ship drawings",
	"sample": "air samples", "instrument": "instruments", "part": "repair parts", "crystal": "amber crystals", "fire_ice": "fire ice"}
const ONE: Dictionary[String, String] = {"drawing": "ship drawing", "sample": "air sample", "instrument": "instrument", "part": "repair part", "crystal": "amber crystal", "fire_ice": "lump of fire ice"}
const NEW := 0
const TAKEN := 1
const DONE := 2


static func job(key: String) -> Dictionary:
	for j: Dictionary in JOBS:
		if j["key"] == key:
			return j
	return World.made.get(key, OpenSky.story(key))


static func state(f: Flight, key: String) -> int:
	return int(f.jobs.get(key, NEW))


static func have(f: Flight, what: String) -> int:
	if what == "air":
		return int(f.air_tank)
	return int(f.tank) if what == "heat" else int(f.stores.count[what])


## What's still missing for a job you've taken, in words, or "" if you could hand it in now.
static func missing(f: Flight, key: String) -> String:
	var j: Dictionary = job(key)
	var bits: PackedStringArray = PackedStringArray()
	var give: Dictionary = j.get("give", {})
	if j.has("patches") and f.patched < int(j["patches"]):
		var left: int = int(j["patches"]) - f.patched
		return "%s fitted to the keel at %s" % ["a repair part" if left == 1 else "%d repair parts" % left, World.raft_name(String(j["raft"]))]
	# A chapter job's steps come first. One with a wreck goes on to that.
	if Chapters.JOBS.has(key) and int(f.chapter.get(key, 0)) < Chapters.JOBS[key]["steps"].size():
		var town: String = preload("res://cities.gd").city(String(Chapters.JOBS[key]["town"]))["name"]
		return ("the page from %s" if Chapters.JOBS[key].get("board", false) else "a bit more doing in %s") % town
	if j.has("city"):
		return "" if pier == String(j["city"]) else "the %s to get to %s" % [j["carry"], Errands.street(String(j["city"]))]
	if j.has("carry") and beside != String(j["raft"]):
		return "the %s to get to %s" % [j["carry"], World.raft_name(String(j["raft"]))]
	if j.has("raft") and beside != String(j["raft"]):
		for k: String in give:
			bits.append("%d %s" % [int(give[k]), WORDS[k]])
		return "%s brought out to %s" % [" and ".join(bits), World.raft_name(String(j["raft"]))]
	for k: String in give:
		if have(f, k) < int(give[k]):
			bits.append("%d more %s" % [int(give[k]) - have(f, k), WORDS[k]])
	var proof: Dictionary = j.get("proof", {})
	if proof.has("depth") and f.deepest > float(proof["depth"]):
		bits.append(String(proof.get("depth_words", "a dive down to the third band, where the currents run white")))
	if proof.has("full") and f.fullest < float(proof["full"]):
		bits.append("a tank filled out in the storm")
	if proof.has("sold") and f.sold < int(proof["sold"]):
		bits.append("%s more from selling goods at a market" % OpenSky.money(int(proof["sold"]) - f.sold))
	if proof.has("far") and f.high_out < float(proof["high"]):
		bits.append("a call home from high over the weather, out east past the Long Table")
	elif proof.has("high") and not proof.has("far") and f.highest < float(proof["high"]):
		bits.append("a call home from high over the weather")
	for room: String in proof.get("rooms", []):
		if not has_room(f, room):
			bits.append("a %s fitted on your ship" % String(preload("res://modules.gd").ROOMS[room]["name"]).to_lower())
	var strikes: int = strikes_left(f, j)
	if strikes > 0:
		bits.append("%d more lightning %s caught in a storm battery" % [strikes, "strike" if strikes == 1 else "strikes"])
	if j.has("page") and not World.pages.has(int(j["page"])):
		bits.append("the page from the Tin Canary's logbook")
	if j.get("fetch", false) and not aboard.has("job:" + key):
		bits.append("%s from %s" % [String(j.get("crate", "the sealed crate")), String(j["wreck"]["name"])])
	if j.get("type", "") == "plans" and not aboard.has("ship:%d" % int(j.get("plans", 0))):
		bits.append("the plans from %s" % String(j["wreck"]["name"]))
	if j.get("type", "") == "module" and not has_room(f, String(j["room"][0])):
		bits.append("the %s from %s, fitted on your ship" % [String(preload("res://modules.gd").ROOMS[j["room"][0]]["name"]).to_lower(), String(j["wreck"]["name"])])
	return " and ".join(bits)


## How many more lightning strikes a job wants caught. "from" is how many you'd caught when you took it.
static func strikes_left(f: Flight, j: Dictionary) -> int:
	var want: int = int((j.get("proof", {}) as Dictionary).get("caught", 0))
	return maxi(0, want - (f.caught - int(j.get("from_caught", 0)))) if want > 0 else 0


## How the soup is: 0 hot, 1 warm, 2 cold.
static func soup_is(f: Flight) -> int:
	return 0 if f.soup >= OpenSky.SOUP_IS[0] else 1 if f.soup >= OpenSky.SOUP_IS[1] else 2


## What a job pays if you hand it in now. Soup's worth less to them once it's gone cold.
static func pays(f: Flight, j: Dictionary) -> int:
	var pay: int = int(j.get("pay", 0))
	if j.has("errand"):
		return int(round(pay * Errands.PAYS[errand_is(f, String(j["key"]))] / 5.0)) * 5
	return int(round(pay * OpenSky.SOUP_PAYS[soup_is(f)] / 5.0)) * 5 if j.get("carry", "") == "soup" else pay


## How something you're carrying between the cities is keeping: 0 good, 1 not so good, 2 bad.
static func errand_is(f: Flight, key: String) -> int:
	return Errands.how(float(f.kept.get(key, 1.0)))


## The jobs you've taken from the other cities' markets, by their keys.
static func errands(f: Flight) -> Array[String]:
	var out: Array[String] = []
	for key: String in f.jobs:
		if state(f, key) == TAKEN and job(key).has("errand"):
			out.append(key)
	return out


## How many of one of those you've done.
static func errands_done(f: Flight, what: String) -> int:
	var n: int = 0
	for key: String in f.jobs:
		if state(f, key) == DONE and key.begins_with(what) and key.trim_prefix(what).is_valid_int():
			n += 1
	return n


## The job of one of the kinds in OpenSky.TRIPS that you've taken, or "".
static func trip_taken(f: Flight, trip: String) -> String:
	for key: String in f.jobs:
		if state(f, key) == TAKEN and OpenSky.trip_of(key) == trip and not job(key).is_empty():
			return key
	return ""


## How many of one of those kinds you've done.
static func trips_done(f: Flight, trip: String) -> int:
	var n: int = 0
	for key: String in f.jobs:
		if state(f, key) == DONE and OpenSky.trip_of(key) == trip:
			n += 1
	return n


## Whether there's other work than wrecks yet: once she has her hold, or you've got by without one.
static func _trips_open(f: Flight) -> bool:
	return World.open and not learning(f) and (state(f, "first_room") == DONE or f.standing >= 4)


## Picks which kind goes up next. One you've never done is likelier, and the one you've just done has a rest.
static func _pick_trip(f: Flight, rng: RandomNumberGenerator) -> Dictionary:
	var last: String = ""
	for key: String in f.jobs:
		if state(f, key) == DONE and OpenSky.trip_of(key) != "":
			last = OpenSky.trip_of(key)
	var hat: Array[Dictionary] = []
	for t: Dictionary in OpenSky.TRIPS:
		if f.band_reached < int(t.get("band", 0)) or t.has("needs") and not has_room(f, t["needs"]) or t.has("part") and not Flight.HAS_SINKER or trip_taken(f, t["trip"]) != "" or t["trip"] == last:
			continue
		for i: int in 3 if trips_done(f, t["trip"]) == 0 else 1:
			hat.append(t)
	return {} if hat.is_empty() else hat[rng.randi() % hat.size()]


## Whether there's still something out there to bring back for a job. A room you've got crated aboard is only waiting
## for the yard, so the beacon can turn for home.
static func to_fetch(f: Flight, key: String) -> bool:
	if missing(f, key) == "":
		return false
	var j: Dictionary = job(key)
	if j.get("type", "") == "module":
		for t: String in aboard:
			if t.begins_with("room:%s:" % String(j["room"][0])):
				return false
	return true


## Whether a room of that kind is fitted below deck, of any class.
static func has_room(f: Flight, room: String) -> bool:
	for r: Dictionary in f.rooms:
		if String(r.get("room", "")) == room:
			return true
	return false


static func take(f: Flight, key: String) -> bool:
	if state(f, key) != NEW:
		return false
	f.jobs[key] = TAKEN
	if job(key).get("proof", {}).has("full"):
		f.fullest = 0.0
	if job(key).get("proof", {}).has("high"):
		f.highest = -999.0
	if job(key).get("proof", {}).has("far"):
		f.far_line = float(job(key)["proof"]["far"])
		f.high_out = -999.0
	if job(key).get("fresh", false):
		# What you did before anybody asked doesn't count.
		f.deepest = 999.0
		job(key)["from_caught"] = f.caught
	if job(key).get("carry", "") == "soup":
		f.soup = 1.0
	# What they give you to do it with.
	for k: String in job(key).get("lend", {}):
		f.stores.add(k, int(job(key)["lend"][k]))
	if job(key).has("patches"):
		f.patched = 0
	if job(key).get("proof", {}).has("sold"):
		f.sold = 0
	return true


static func hand_in(f: Flight, key: String) -> bool:
	if state(f, key) != TAKEN or missing(f, key) != "":
		return false
	var j: Dictionary = job(key)
	var give: Dictionary = j.get("give", {})
	for k: String in give:
		if k == "air":
			f.air_tank -= float(give[k])
		elif k == "heat":
			f.tank -= float(give[k])
		else:
			f.stores.take(k, int(give[k]))
	var reward: Dictionary = j.get("reward", {})
	for k: String in reward:
		f.stores.add(k, int(reward[k]))
	f.money += pays(f, j)
	f.jobs[key] = DONE
	f.standing += 1
	return true


static func reward_words(j: Dictionary, with_pay: bool = true) -> String:
	var bits: PackedStringArray = PackedStringArray()
	if with_pay and int(j.get("pay", 0)) > 0:
		bits.append(OpenSky.money(int(j["pay"])))
	for k: String in j.get("reward", {}):
		var n: int = int(j["reward"][k])
		bits.append("%s %s" % ["a" if n == 1 and k != "instrument" else ("an" if n == 1 else str(n)), ONE[k] if n == 1 else WORDS[k]])
	return " and ".join(bits)


## One line for the screen about the jobs you've taken, or "".
static func line(f: Flight) -> String:
	var open: PackedStringArray = PackedStringArray()
	for key: String in f.jobs:
		if state(f, key) == TAKEN and not job(key).is_empty():
			open.append(String(job(key)["title"]))
	if open.is_empty():
		return ""
	return "You've promised: %s." % ", ".join(open).to_lower()


## Whether a story job's turn has come.
static func _due(f: Flight, s: Dictionary) -> bool:
	var key: String = s["key"]
	var built: bool = World.mark == 4
	if s.has("town") or s.has("before") and state(f, String(s["before"])) != NEW:
		return false
	if state(f, key) != NEW or World.mark < int(s.get("mark", 0)) or s.has("plans") and built:
		return false
	# One job, or several that all have to be done.
	var afters: Array = []
	if s.has("story_after"):
		afters = s["story_after"] if s["story_after"] is Array else [s["story_after"]]
	for k: Variant in afters:
		if state(f, String(k)) != DONE:
			return false
	if s.get("lesson", false):
		# One at a time, and only for somebody who's starting out: a voyage from before they were written goes on without.
		return built and f.standing == int(s["after"]) and state(f, "first_room") == NEW and (f.standing == 0 or state(f, "test_flight") == DONE)
	var old: bool = f.standing > 0 and state(f, "test_flight") == NEW
	return f.standing >= (int(s.get("built", s["after"])) if built and not old else int(s["after"]))


## Whether something's waiting to go up on the board that isn't there yet, because you've only just handed a job in.
static func board_behind(f: Flight) -> bool:
	if _trips_open(f) and not World.board.any(func(k: String) -> bool: return OpenSky.trip_of(k) != ""):
		return true
	return OpenSky.STORY.any(func(s: Dictionary) -> bool: return _due(f, s) and not World.board.has(String(s["key"])))


## How near the moons are to lining up, from 0 to 1, by how far into the story you are.
static func moons_near(f: Flight) -> float:
	# A voyage that went past a step before it was written counts it as done.
	var done: int = OpenSky.STORY_STEPS.filter(func(k: String) -> bool:
		var before: String = String(OpenSky.story(k).get("before", ""))
		return state(f, k) == DONE or before != "" and state(f, before) != NEW).size()
	return float(done) / float(OpenSky.STORY_STEPS.size() + 1)


## Whether you're still on the first trips, when there's one job at a time.
static func learning(f: Flight) -> bool:
	return OpenSky.STORY.any(func(s: Dictionary) -> bool: return s.get("lesson", false) and (state(f, s["key"]) == TAKEN or _due(f, s)))


## Whether Greta's still waiting to see you fill the tank yourself.
static func first_flight(f: Flight) -> bool:
	return state(f, "test_flight") == TAKEN or _due(f, OpenSky.story("test_flight"))


## Makes the city's board up fresh: what's done comes off, along with any job nobody took, and new ones go up in
## their place. The jobs the game's growth hangs on go up once you've done enough to be trusted with them.
static func refresh_board(f: Flight, rng: RandomNumberGenerator) -> void:
	var kept: Array[String] = []
	for key: String in World.board:
		# Calling home goes back to waiting on a voyage that had it up before Elsewhere's page was written.
		if state(f, key) == TAKEN or (state(f, key) == NEW and OpenSky.story(key).size() > 0 and (key != "call_home" or _due(f, OpenSky.story(key)))):
			kept.append(key)
	for s: Dictionary in OpenSky.STORY:
		var key: String = s["key"]
		if not kept.has(key) and _due(f, s):
			World.made[key] = s.duplicate(true)
			kept.push_front(key)
	var fresh: int = 0
	for key: String in kept:
		if state(f, key) == NEW:
			fresh += 1
	if _trips_open(f) and fresh < OpenSky.BOARD_SIZE:
		var t: Dictionary = _pick_trip(f, rng)
		if not t.is_empty():
			World.made_count += 1
			var trip: Dictionary = OpenSky.make_trip(t, World.made_count, trips_done(f, t["trip"]))
			World.made[trip["key"]] = trip
			kept.append(trip["key"])
			fresh += 1
	var i: int = 0
	# The first trips don't count towards how far out the work is.
	var known: int = f.standing - (3 if state(f, "test_flight") == DONE else 0)
	while fresh < OpenSky.BOARD_SIZE and not learning(f):
		World.made_count += 1
		var ring: int = clampi(known - i, 0, OpenSky.RINGS.size() - 1)
		var j: Dictionary = OpenSky.make_job(World.made_count, ring, rng)
		# No two jobs on the board send you to a wreck of the same name.
		var names: Array = kept.map(func(k: String) -> String: return String(job(k).get("wreck", {}).get("name", "")))
		while String(j["wreck"]["name"]) in names:
			j = OpenSky.make_job(World.made_count, ring, rng)
		World.made[j["key"]] = j
		kept.append(j["key"])
		fresh += 1
		i += 1
	# What's done or let go is forgotten, so the save doesn't grow without end.
	for key: Variant in World.made.keys():
		if not kept.has(String(key)) and state(f, String(key)) != TAKEN:
			World.made.erase(key)
	World.board = kept
