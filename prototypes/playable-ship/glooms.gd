extends RefCounted
## The dark places: great black banks of cloud that hang in the storm and never move. Fly into one without a great lamp and you can't see a
## thing. With one (it's what Highstair's glassblower gives you, chapters.gd) you can find the old ship that's lost inside.
##
##   at     the middle of it, and "size" is how far it reaches, across and up
##   ship   who's lost in there: her name, what you see, her log, and what's left aboard. The first row is the best of it.

const GLOOMS: Array[Dictionary] = [
	{"key": "near", "at": [-215.0, 4.0], "size": [92.0, 44.0], "ship": {"name": "the Night Heron",
		"found": "She's a survey ship, tied to nothing, with all her lamps burned out. She must have gone round and round in here.",
		"log": "Survey ship Night Heron. Can't see the bow from the wheel. We've been turning left for two days, to be on the safe side.",
		"salvage": [["module", -150.0, "sonar", "c"], ["crystal", -60.0], ["junk", 20.0], ["bottles", 100.0]]}},
	{"key": "west", "at": [-650.0, -2.0], "size": [100.0, 46.0], "ship": {"name": "the Candle Row",
		"found": "There are candles stuck along both her rails, hundreds of them, all burned down to nothing.",
		"log": "Trader Candle Row. We had a hold full of candles and thought we'd be all right.",
		"salvage": [["module", -150.0, "tank", "b"], ["crystal", -60.0], ["crystal", 20.0], ["junk", 100.0], ["fish", 180.0]]}},
	{"key": "rattles", "at": [320.0, -14.0], "size": [92.0, 44.0], "ship": {"name": "the Second Guess",
		"found": "She's facing back the way she came. They'd nearly got out.",
		"log": "Hauler Second Guess. The mate says left and the cook says right. I'm going with the cook.",
		"salvage": [["module", -150.0, "propeller", "b"], ["junk", -60.0], ["crystal", 20.0], ["junk", 100.0], ["apples", 180.0]]}},
	{"key": "calm", "at": [915.0, -14.0], "size": [108.0, 48.0], "ship": {"name": "the Evening All",
		"found": "She's bigger than anything at the pier, and there's a table on her deck still laid for supper.",
		"log": "Liner Evening All. The passengers have been told it's a planned stop.",
		"salvage": [["module", -150.0, "forge", "a"], ["crystal", -60.0], ["crystal", 20.0], ["bottles", 100.0], ["pumpkin", 180.0], ["junk", 260.0]]}},
]
## How near you have to be for her to be put there.
const NEAR := 160.0


## How deep into a dark place somewhere is: 1 in the thick of it, 0 at its edge and outside.
static func inside(at: Vector2) -> float:
	var most: float = 0.0
	for g: Dictionary in GLOOMS:
		var off: Vector2 = (at - Vector2(g["at"][0], g["at"][1])) / Vector2(g["size"][0], g["size"][1])
		most = maxf(most, clampf((1.0 - off.length()) / 0.35, 0.0, 1.0))
	return most
