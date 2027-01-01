extends RefCounted
## The ship's stores, in the hold. What's opened goes in here, and what you build comes out.
## Their weight counts at the middle of the ship, so they never tip it. The inventory screen shows them.

const T := preload("res://tuning.gd")

## The everyday cargo, in the same order as the crates' kinds, so a crate of apples unpacks into "apples".
const GOODS: Array[String] = ["apples", "bottles", "fish", "pumpkin"]
## Everything that can be in the stores, in the order they're shown.
const KINDS: Array[String] = ["scrap", "pipe", "part", "boiler", "plans", "drawing", "sample", "instrument", "tank", "propeller", "plates", "apples", "fish", "pumpkin", "bottles", "crystal", "fire_ice", "diamond"]
## How heavy one of each is, on the same scale as the cargo. The everyday cargo is added below.
const WEIGHT: Dictionary[String, float] = {
	"scrap": T.SCRAP_WEIGHT, "pipe": T.PIPE_WEIGHT, "part": T.PART_WEIGHT,
	"boiler": T.BOILER_WEIGHT / T.CARGO_WEIGHT, "plans": 0.0, "drawing": 0.0, "sample": 0.0, "instrument": 0.0,
	"tank": 9.0, "propeller": 5.0, "plates": 8.0, "crystal": 0.6, "fire_ice": 0.1, "diamond": 0.01,
}

## How much of the hold one of each takes up, counted in crates: a crate's worth of anything is about one. Papers
## take none. Everyday goods are worked out from how many come in a crate, below.
const BULK: Dictionary[String, float] = {
	"scrap": 1.0 / 6.0, "pipe": 0.2, "part": 0.25, "boiler": 2.0, "plans": 0.0, "drawing": 0.0, "sample": 0.0,
	"instrument": 0.25, "tank": 2.0, "propeller": 1.0, "plates": 1.0, "crystal": 0.5, "fire_ice": 0.1, "diamond": 0.05,
}

var count: Dictionary[String, int] = {}
## Anything else from a crate that isn't counted, such as the wood of the crate. It's only weight.
var supplies: float = 0.0


func _init() -> void:
	for k: String in KINDS:
		count[k] = 0


## How heavy one of these is.
static func each(k: String) -> float:
	var i: int = GOODS.find(k)
	if i >= 0:
		return T.CARGO_CRATE_WEIGHTS[i] / float(T.CARGO_COUNTS[i])
	return WEIGHT[k]


## What comes out of an everyday crate of this kind (its place in GOODS), such as {"apples": 6}.
static func goods_in(i: int) -> Dictionary[String, int]:
	return {GOODS[i]: T.CARGO_COUNTS[i]}


static func weight_of(things: Dictionary) -> float:
	var w: float = 0.0
	for k: String in things:
		w += each(k) * float(things[k])
	return w


func has(k: String, n: int = 1) -> bool:
	return count[k] >= n


func add(k: String, n: int = 1) -> void:
	count[k] += n


func take(k: String, n: int = 1) -> bool:
	if count[k] < n:
		return false
	count[k] -= n
	return true


func weight() -> float:
	return weight_of(count) + supplies


## How much of the hold one of these takes up, in crates.
static func bulk_each(k: String) -> float:
	var i: int = GOODS.find(k)
	if i >= 0:
		return 1.0 / float(T.CARGO_COUNTS[i])
	return float(BULK.get(k, 0.0))


## How much of the hold the stores take up, in crates.
func space() -> float:
	var s: float = 0.0
	for k: String in count:
		s += bulk_each(k) * float(count[k])
	return s


## How many of these make up one crate's worth of space, at least one: what throwing a crate's worth out takes.
static func crate_of(k: String) -> int:
	var b: float = bulk_each(k)
	return 1 if b <= 0.0 else maxi(1, int(round(1.0 / b)))


## Puts everything from a crate in the stores. Whatever isn't counted is supplies, so no weight goes missing.
func unpack(contents: Dictionary, crate_weight: float) -> void:
	for k: String in contents:
		count[k] += contents[k]
	supplies += maxf(0.0, crate_weight - weight_of(contents))


## A short list of what's here, for checks and pictures.
func describe() -> String:
	var out: PackedStringArray = PackedStringArray()
	for k: String in KINDS:
		if count[k] > 0:
			out.append("%s %d" % [k, count[k]])
	return ", ".join(out) if not out.is_empty() else "nothing"
