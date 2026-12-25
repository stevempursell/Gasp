extends RefCounted
## The story's chapters away from Ember Reach. Each city has trouble of its own, and once you've helped, somebody there trusts you with what
## you came for. Highstair came first and Cinder second, and you can do them in either order. main.gd's "Chapters" part plays them.
##
## Each job goes through its steps in order. The one you're on is in flight.chapter, by the job's key.
##   kind    "talk" to somebody in the street, "joints" to mend on the big rail from your bow, or "rescue": tie up to the job's wreck
##           (open_sky.gd's STORY has it) and whoever's aboard comes across. "rider" is which painted person, and "says" what they say
##   pier    the street it's in, "who" is which painted person (passers.gd says who's who), and "x" is where they wait for you
##   lines   what they say, one bubble after another
##   give    what they need from you first, and "short" is what they say if you haven't got it
##   lend    what they hand you to do it with
##   fit     a deck fitting they bolt on for you. "short" is what they say if there's no clear deck for it, "heavy" if she
##           couldn't lift it, and "had" is what they say if she has one already
##   kit     something they fit to her that can't come off again, like a lightning rod
##   crate   a room they pack in a crate and stand on the pier beside you, for a shipyard to fit
##   todo    what to do about this step, for the corner of the screen
## A job with "fetch" in open_sky.gd has a wreck too, and it's put in the sky once the steps are done. "then" is what to do about it.

const JOBS: Dictionary[String, Dictionary] = {
	"h_furnace": {"town": "highstair", "after": "", "steps": [
		{"kind": "talk", "pier": "high_low", "who": 15, "x": 380.0, "todo": "Somebody on Low Street needs a hand. Look for the goggles.", "lines": [
			"Don't bother with the heat pump. The furnace went out in the night, and everything on this street runs off it.",
			"It won't catch again without a lot of heat all at once. There's plenty in the storm round here, and you've got a scoop.",
			"Bring me forty heat in your tank and I'll do the rest. I'll be stood here looking at it."]},
		{"kind": "talk", "pier": "high_low", "who": 15, "x": 380.0, "give": {"heat": 40}, "short": "It'll need forty heat to catch, and you haven't got that much in your tank yet.",
			"todo": "Scoop forty heat out of the storm and take it to Low Street in Highstair.", "lines": [
			"Stand back a bit. A bit more. There she goes!",
			"That's the furnace, and the heat pump, and everybody's supper. This is from all of us.",
			"You should talk to the one with the crate. The hoist hasn't moved for a fortnight, and it's driving everybody up the wall."]}]},
	"h_hoist": {"town": "highstair", "after": "h_furnace", "steps": [
		{"kind": "talk", "pier": "high_low", "who": 7, "x": 240.0, "todo": "The hoist's stuck. Talk to the one with the crate on Low Street.", "lend": {"part": 3}, "lines": [
			"This crate's for Sun Street, and so were the last eleven. The hoist's been stuck for a fortnight and nobody up there's had a thing.",
			"Three joints have jumped on the big rail that goes up the side. We can't reach them from here, but you could from a ship.",
			"Here are three repair parts. Bring your bow in close to each one, hold her steady and fit it. They're spitting sparks, so you'll see them."]},
		{"kind": "joints", "pier": "high_low", "todo": "Bring your bow up to a sparking joint on Highstair's big rail, and hold %s to fit a part (%d to go)."},
		{"kind": "talk", "pier": "high_low", "who": 7, "x": 240.0, "todo": "The rail's mended. Tell the one with the crate on Low Street.", "lines": [
			"It's moving! It isn't supposed to make that noise, but it's moving!",
			"Stay at your wheel and press up, and it'll lift the whole ship. Go and see Sun Street. They've had nobody up there for a fortnight."]}]},
	"h_glasses": {"town": "highstair", "after": "h_hoist", "steps": [
		{"kind": "talk", "pier": "high_top", "who": 17, "x": 640.0, "todo": "Ride the hoist up to Sun Street, and find the one in the pale robe.", "lines": [
			"Hello! Are you a cloud? No. Sorry. I count the clouds for the city, and I sat on my glasses.",
			"The lenses come from Low Street and the frames come from Middle Street, and with the hoist stuck I've been guessing.",
			"Would you get me a new pair? I'd go myself, but I can't tell where the edge is."]},
		{"kind": "talk", "pier": "high_low", "who": 15, "x": 380.0, "give": {"crystal": 2}, "short": "Lenses for the cloud counter? I can grind them out of two amber crystals. The glass market sells it.",
			"todo": "Get two amber crystals and take them to the one in goggles on Low Street, for the lenses.", "lines": [
			"Two crystals, two lenses. I've made them strong, so tell them not to look at the sun."]},
		{"kind": "talk", "pier": "high_mid", "who": 1, "x": 420.0, "give": {"scrap": 3}, "short": "I can bend some frames out of three bits of scrap, if you've got them.",
			"todo": "Take the lenses and three scrap to the one with the spanner on Middle Street, for the frames.", "lines": [
			"There you go. They're a bit heavy, so if they fall off, tell them to mind their feet."]},
		{"kind": "talk", "pier": "high_top", "who": 17, "x": 640.0, "todo": "Take the new glasses up to the cloud counter on Sun Street.", "lines": [
			"Oh, that's better. Four hundred and twelve! I've been missing twelve of them.",
			"And that's what you look like! I know that chin. There was a lady up here with it once, counting the moons."]}]},
	# The page itself. Josie puts this one on the board at home (open_sky.gd's STORY), and it's handed in to her.
	"page_high": {"town": "highstair", "after": "", "needs": "h_glasses", "board": true, "steps": [
		{"kind": "talk", "pier": "high_top", "who": 17, "x": 640.0, "todo": "Ask the cloud counter on Sun Street about your mum's page.", "lines": [
			"You've come for the page! She said it'd be somebody who knew where the top of the stairs was.",
			"They were up here three nights, the two of them, looking at the moons. They laughed so much that I lost count and had to start again.",
			"Here it is. I've kept it flat under last year's clouds. I'm glad it's you."]}]},
	# What Highstair does for your ship. It comes after the page if you're there for that.
	"h_lamp": {"town": "highstair", "after": "h_glasses", "steps": [
		{"kind": "talk", "pier": "high_low", "who": 15, "x": 380.0, "todo": "The one in goggles on Low Street has made you something.", "lines": [
			"The cloud counter's told everybody about those lenses, so I've made you a bigger one. It's a great lamp, and it's going on your bow.",
			"You know those black clouds that never move? This'll show you what's inside. Nobody's ever had a light that could.",
			"There's one a bit to the west of Ember Reach. If there's anything good in it, come back and tell us."]}]},
	# Chapter three, Cinder. They've all the heat there is and hardly any air.
	"c_air": {"town": "cinder", "after": "", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 8, "x": 430.0, "todo": "Cinder's lamps are burning low. Ask the lamplighter why.", "lines": [
			"Don't mind the lamps. There isn't the air down here to keep a flame up, and we're breathing what's left of it.",
			"We keep good air in bottles at the cold counter, and we're on the last one.",
			"Sixty seconds of air out of your oxygen tank would fill the lot. Keep enough to get home on, mind."]},
		{"kind": "talk", "pier": "cinder", "who": 8, "x": 430.0, "give": {"air": 60},
			"short": "The bottles want sixty seconds of air and your tank hasn't got it. You can't fill it down here, so it'll have to come from up top.",
			"todo": "Bring sixty seconds of air in your oxygen tank to the lamplighter in Cinder. Keep some back to breathe on the way up.", "lines": [
			"That's it going in. Listen to that! I haven't heard those bottles ring for a year.",
			"And there go the lamps. I'd forgotten they were that colour.",
			"The one in the flying cap has been watching the east all morning. Go and ask, if you've a minute."]}]},
	"c_cold": {"town": "cinder", "after": "c_air", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 9, "x": 560.0, "todo": "The one in the flying cap in Cinder keeps watching the east. Ask what's out there.", "lines": [
			"A ship came down cold in the night. She's lying in the fire a little way east, and there's somebody aboard, because I saw their lamp.",
			"That's how we all got here, only we drifted close enough to be pulled in. She's too far out, and nothing here has flown for years.",
			"They'll be on the last of their air by now. Would you tie up to her and bring them in?"]},
		{"kind": "rescue", "pier": "cinder", "rider": 16, "says": "Oh, thank goodness, a ship that goes up as well as down. I only went out for onions.",
			"todo": "A ship's come down cold, east of Cinder. Tie up to her, and whoever's aboard will come across."},
		{"kind": "talk", "pier": "cinder", "who": 9, "x": 560.0, "todo": "Take them in to Cinder. The one in the flying cap is waiting on the pier.", "lines": [
			"You've got them! Come on, mind the gap, that's it.",
			"That's one more of us, then. I'll show them where the bottles are, now there's something in them.",
			"I haven't flown in six years, and I'd forgotten how a ship looks coming in. Thank you."]}]},
	# Lightning hits you all the way down to Cinder, and then you see the Needle taking it for the whole town.
	"c_rod": {"town": "cinder", "after": "c_cold", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 5, "x": 380.0, "todo": "Lightning keeps hitting the top of Cinder's tower and nobody minds. Ask the child with the kite.", "lines": [
			"That's the Needle. The lightning likes it better than it likes us, so it goes there and leaves the houses alone.",
			"I'm not allowed to fly my kite near it. Ask the lamplighter, they're the one who climbs it."]},
		{"kind": "talk", "pier": "cinder", "who": 8, "x": 430.0, "kit": "rod", "todo": "Ask the lamplighter in Cinder about the Needle.", "lines": [
			"The Needle? It's an old ship's stem with a copper strip all the way down. Lightning wants the tallest thing, so we gave it one.",
			"You were hit on your way down, weren't you? Everybody is. I've put a length of the same copper up at your stern.",
			"It'll take every strike and do you no harm. Keeping what it catches is another thing, and that wants jars."]}]},
	# What Cinder does for your ship: the sinking weight, bolted to her deck there and then.
	"c_weight": {"town": "cinder", "after": "c_cold", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "fit": "sinker", "todo": "The one with the crate in Cinder wants a word about your ship.",
			"short": "I've made you something, but its drum wants a clear bit of deck and yours is full. Take something off or make her longer, and come back.",
			"heavy": "I've made you something, but she'd never lift it with that balloon. Get her a bigger one and come back.",
			"had": ["I was going to make you a sinking weight, and I see she's got one of ours already.", "I'd love to know who's been copying me."],
			"lines": [
			"Do you know how we get fire ice? I let an iron weight down through the fire on a chain, and haul up whatever's landed on it.",
			"I've made you a bigger one, with a drum to wind it on, and bolted it to your deck. No ship that had one could ever get back up before.",
			"Come to rest in the fire with your balloons cold, then press down again and it'll take you through. Wind it in and you'll float back up."]}]},
	# The page. Josie puts it on the board at home, like Highstair's, and it's the tin from the wreck that you take her.
	"page_cinder": {"town": "cinder", "after": "", "needs": "c_weight", "board": true,
		"then": "The Slow Morning's lying straight down under Cinder. Cast off, let her rest in the fire with cold balloons, then press down again to let the weight out.",
		"steps": [
		{"kind": "talk", "pier": "cinder", "who": 10, "x": 500.0, "todo": "Ask round Cinder about your dad's page. Try the one with the bread.", "lines": [
			"A page? Then you're theirs, and you look like both of them. They stopped here one night and I baked for them. We had flour then.",
			"They left a page with the captain of the Slow Morning, who had the only safe in town. Four winters ago her chain parted, and down she went.",
			"We all stood on the pier and waved. She'll be lying straight down under the street, and you've got the weight to go and look."]}]},
	# And later, somewhere to keep the lightning: a storm battery, for your shipwright to fit.
	"c_battery": {"town": "cinder", "after": "c_weight", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "todo": "Ask the ice fisher in Cinder where the Needle's lightning goes.", "lines": [
			"Where does it go? Into jars under the street. That's what winds my chain in, and keeps the cold counter cold.",
			"I could build you a set to go behind that rod of yours, but the jars want fire ice. Bring me three lumps and I'll crate one up."]},
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "give": {"fire_ice": 3}, "crate": "storm",
			"short": "The jars want three lumps of fire ice. It falls in streams under the fire, so let your scoop down in one.",
			"todo": "Bring three lumps of fire ice to the ice fisher in Cinder. It falls in streams under the fire, and your scoop catches it.", "lines": [
			"Three lumps, that'll do. Mind your feet. There, it's in the crate beside you.",
			"Carry it aboard and take it to your shipwright. With that behind your rod, every strike is heat in your tank."]}]},
}
## What to do about a town's page before you've been there, once Fig's said where it is.
const WAYS: Dictionary[String, String] = {
	"highstair": "Follow the beacon to Highstair, and tie up at the bottom street.",
	"cinder": "Follow the beacon to Cinder. It's down in the fire, so let her go cold over it and she'll come to rest by the pier.",
}
## The clues in the notebook that only make sense if you grew up on Fig's stories: what he says, and where it sends you.
const CLUES: Dictionary[String, Dictionary] = {
	"page_high": {"talk": "fig_stairs", "town": "highstair", "whose": "mum"},
	"page_cinder": {"talk": "fig_cold", "town": "cinder", "whose": "dad"},
}
## Where the big rail's joints have jumped, as heights, and how far along from the pier's end the rail is.
const JOINTS: Array[float] = [15.0, 26.0, 47.0]
const RAIL_X := 77.0
## How near your bow has to be to one to reach it, across and up.
const REACH := Vector2(250.0, 95.0)


static func step(key: String, at: int) -> Dictionary:
	var steps: Array = JOBS[key]["steps"]
	return steps[at] if at < steps.size() else {}
