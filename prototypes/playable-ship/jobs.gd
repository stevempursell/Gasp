extends RefCounted
## Jobs from the convoy's rafts: families who stayed up here and moored together. You take a job at a raft and hand
## it in at any raft, because they pass word to each other by lamp. A job pays in findings or parts, and every one
## you finish is remembered.

const Flight := preload("res://flight.gd")
const World := preload("res://world.gd")

## Each job: who asks, what they say, what you hand over ("heat" comes out of the tank, the rest out of the stores),
## a logbook page you must have found if it needs one, and what they give you.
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
]
const WORDS: Dictionary[String, String] = {"heat": "heat", "scrap": "scrap", "fish": "fish", "drawing": "ship drawings",
	"sample": "air samples", "instrument": "instruments", "part": "repair parts"}
const ONE: Dictionary[String, String] = {"drawing": "ship drawing", "sample": "air sample", "instrument": "instrument", "part": "repair part"}
const NEW := 0
const TAKEN := 1
const DONE := 2


static func job(key: String) -> Dictionary:
	for j: Dictionary in JOBS:
		if j["key"] == key:
			return j
	return {}


static func state(f: Flight, key: String) -> int:
	return int(f.jobs.get(key, NEW))


static func have(f: Flight, what: String) -> int:
	return int(f.tank) if what == "heat" else int(f.stores.count[what])


## What's still missing for a job you've taken, in words, or "" if you could hand it in now.
static func missing(f: Flight, key: String) -> String:
	var j: Dictionary = job(key)
	var bits: PackedStringArray = PackedStringArray()
	var give: Dictionary = j.get("give", {})
	for k: String in give:
		if have(f, k) < int(give[k]):
			bits.append("%d more %s" % [int(give[k]) - have(f, k), WORDS[k]])
	if j.has("page") and not World.pages.has(int(j["page"])):
		bits.append("the page from the Tin Canary's logbook")
	return " and ".join(bits)


static func take(f: Flight, key: String) -> bool:
	if state(f, key) != NEW:
		return false
	f.jobs[key] = TAKEN
	return true


static func hand_in(f: Flight, key: String) -> bool:
	if state(f, key) != TAKEN or missing(f, key) != "":
		return false
	var j: Dictionary = job(key)
	var give: Dictionary = j.get("give", {})
	for k: String in give:
		if k == "heat":
			f.tank -= float(give[k])
		else:
			f.stores.take(k, int(give[k]))
	var reward: Dictionary = j["reward"]
	for k: String in reward:
		f.stores.add(k, int(reward[k]))
	f.jobs[key] = DONE
	f.standing += 1
	return true


static func reward_words(j: Dictionary) -> String:
	var bits: PackedStringArray = PackedStringArray()
	for k: String in j["reward"]:
		var n: int = int(j["reward"][k])
		bits.append("%s %s" % ["a" if n == 1 and k != "instrument" else ("an" if n == 1 else str(n)), ONE[k] if n == 1 else WORDS[k]])
	return " and ".join(bits)


## One line for the screen about the jobs you've taken, or "".
static func line(f: Flight) -> String:
	var open: PackedStringArray = PackedStringArray()
	for j: Dictionary in JOBS:
		if state(f, j["key"]) == TAKEN:
			open.append(String(j["title"]))
	if open.is_empty():
		return ""
	return "You've promised the rafts: %s." % ", ".join(open).to_lower()
