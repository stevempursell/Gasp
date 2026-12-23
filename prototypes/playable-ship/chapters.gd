extends RefCounted
## The story's chapters away from Ember Reach. Each city has trouble of its own, and once you've helped, somebody there trusts you with what
## you came for. This is the first of them, Highstair. main.gd's "Chapters" part plays them.
##
## Each job goes through its steps in order. The one you're on is in flight.chapter, by the job's key.
##   kind    "talk" to somebody in the street, or "joints" to mend on the big rail from your bow
##   pier    the street it's in, "who" is which painted person (passers.gd says who's who), and "x" is where they wait for you
##   lines   what they say, one bubble after another
##   give    what they need from you first, and "short" is what they say if you haven't got it
##   lend    what they hand you to do it with
##   todo    what to do about this step, for the corner of the screen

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
}
## The clues in the notebook that only make sense if you grew up on Fig's stories: what he says, and where it sends you.
const CLUES: Dictionary[String, Dictionary] = {"page_high": {"talk": "fig_stairs", "town": "highstair"}}
## Where the big rail's joints have jumped, as heights, and how far along from the pier's end the rail is.
const JOINTS: Array[float] = [15.0, 26.0, 47.0]
const RAIL_X := 77.0
## How near your bow has to be to one to reach it, across and up.
const REACH := Vector2(250.0, 95.0)


static func step(key: String, at: int) -> Dictionary:
	var steps: Array = JOBS[key]["steps"]
	return steps[at] if at < steps.size() else {}
