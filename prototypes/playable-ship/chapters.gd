extends RefCounted
## The story's chapters away from Ember Reach. Each city has trouble of its own, and once you've helped, somebody there trusts you with what
## you came for. You can do Highstair and Cinder in either order, and Elsewhere comes after both. main.gd's "Chapters" part plays them.
##
## Each job goes through its steps in order. The one you're on is in flight.chapter, by the job's key.
##   kind    "talk" to somebody in the street, "joints" to mend on the big rail from your bow, or "rescue": tie up to the job's wreck
##           (open_sky.gd's STORY has it) and whoever's aboard comes across. "rider" is which painted person, and "says" what they say
##   pier    the street it's in, "who" is which painted person (passers.gd says who's who), and "x" is where they wait for you
##   lines   what they say, one bubble after another
##   give    what they need from you first, and "short" is what they say if you haven't got it
##   bring   they want what's aboard the job's wreck (its "crate" in open_sky.gd). The wreck's put in the sky for this step. "todo" is
##           what to do until you've got it, "then" is what to do once it's aboard, and "short" is what they say if you come without it
##   lend    what they hand you to do it with
##   fit     a deck fitting they bolt on for you. "full" is what they say if there's no clear deck for it, "heavy" if she
##           couldn't lift it, and "had" is what they say if she has one already
##   kit     something they fit to her that can't come off again, like a lightning rod
##   crate   a room they pack in a crate and stand on the pier beside you, for a shipyard to fit
##   todo    what to do about this step, for the corner of the screen, and "dark" is that when it needs a great lamp and you've none
## Elsewhere has two more kinds: "raft" is something to pass across to a raft ("raft" is which, and "says" what happens), and "kite" is the
## race to catch one (chase.gd).
## The page from Cinder has a wreck you go to once the steps are done, and take home to Josie. "then" is what to do about it.
##
## Nothing new for your ship is ever handed over for a chat (Steve, 2026-12-25). It's what you get for one to three jobs done for the
## person who gives it: the glassblower's furnace and a lens for the lamp, the lamplighter's air and copper for the rod, and the ice
## fisher's drum and chain for the weight, and then jars for the battery. In Elsewhere it's a parcel, a mast and some canvas for the sail.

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
	# What Highstair does for your ship. You've lit the glassblower's furnace, and the lens for this has to be fetched too.
	"h_lamp": {"town": "highstair", "after": "h_glasses", "steps": [
		{"kind": "talk", "pier": "high_low", "who": 15, "x": 380.0, "todo": "The one in goggles on Low Street has an idea for your ship.", "lines": [
			"The cloud counter's told everybody about those lenses, and now I want to make a bigger one. A great lamp, for your bow.",
			"I can blow the glass for it but I can't grind a lens that size. The old lightship had one, and she sank out west of here.",
			"She's called the Steady Light. Bring me that lens in one piece and I'll build you the lamp to go round it."]},
		{"kind": "talk", "pier": "high_low", "who": 15, "x": 380.0, "bring": true, "short": "I can't start on your lamp without that lens. The Steady Light's out to the west of here.",
			"todo": "An old lightship, the Steady Light, sank out west of Highstair. Tie up to her and bring back her big lens.",
			"then": "Take the lens to the one in goggles on Low Street in Highstair.", "lines": [
			"Look at the size of it! Don't breathe on it. There, that's it in, and that's your great lamp on your bow.",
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
	# Lightning hits you all the way down to Cinder, and then you see the Needle taking it for the whole town. The lamplighter would
	# put a rod on your ship for the air you brought, but you have to go out in the worst of it for the copper.
	"c_rod": {"town": "cinder", "after": "c_cold", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 5, "x": 380.0, "todo": "Lightning keeps hitting the top of Cinder's tower and nobody minds. Ask the child with the kite.", "lines": [
			"That's the Needle. The lightning likes it better than it likes us, so it goes there and leaves the houses alone.",
			"I'm not allowed to fly my kite near it. Ask the lamplighter, they're the one who climbs it."]},
		{"kind": "talk", "pier": "cinder", "who": 8, "x": 430.0, "todo": "Ask the lamplighter in Cinder about the Needle.", "lines": [
			"The Needle? It's an old ship's stem with a copper strip all the way down. Lightning wants the tallest thing, so we gave it one.",
			"I'd put one on your stern for what you did with the bottles, but I used the last of my copper on this.",
			"There's a wreck called the Tall Order with copper all over her. She's up in the storm to the east, and it's hit her so often she glows."]},
		{"kind": "talk", "pier": "cinder", "who": 8, "x": 430.0, "bring": true, "kit": "rod", "short": "I can't make you a rod without copper. The Tall Order's up in the storm, to the east.",
			"todo": "The Tall Order's up in the storm east of Cinder, where the lightning's worst. Tie up to her and bring back her copper.",
			"then": "Take the copper to the lamplighter in Cinder.", "lines": [
			"That's good thick copper, and you went and stood in that for it. Hold the end while I climb up.",
			"There, it's on your stern. It'll take every strike from now on and do you no harm.",
			"Keeping what it catches is another thing, and that wants jars. The one with the crate knows about jars."]}]},
	# The ice fisher's two jobs. First the drum that winds their own chain, and then the chain for yours.
	"c_drum": {"town": "cinder", "after": "c_cold", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "todo": "The one with the crate in Cinder has stopped work. Ask what's wrong.", "lines": [
			"Do you know how we get fire ice? I let an iron weight down through the fire on a chain, and haul up whatever's landed on it.",
			"Only the drum that winds the chain has worn right through, and it's the ice that keeps the cold counter cold.",
			"A salvage tug came down cold to the west of here, the Big Nora, with a good drum on her deck. Would you unbolt it for me?"]},
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "bring": true, "short": "It's the drum off the Big Nora I'm after. She's lying in the fire, to the west.",
			"todo": "A salvage tug, the Big Nora, came down cold west of Cinder. Rest in the fire beside her, tie up and bring back her drum.",
			"then": "Take the drum to the one with the crate in Cinder.", "lines": [
			"That's a lovely drum. Let me get the chain on it. There, it turns!",
			"That's the cold counter saved, and here's your money. Don't go off yet, because I've been looking at your ship."]}]},
	# And what it was all for: a sinking weight, bolted to her deck there and then.
	"c_weight": {"town": "cinder", "after": "c_drum", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "todo": "The ice fisher in Cinder has had an idea about your ship.", "lines": [
			"Things go down through the fire and they don't come back. You could, with a weight like mine and a drum to wind it in.",
			"I'll cast you the weight and build the drum, but I haven't any chain that'll reach. The Deep Breath had plenty.",
			"She was a diving ship, and she sank up in the storm to the west. It's in her bottom locker, so go with your oxygen full."]},
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "bring": true, "fit": "sinker",
			"todo": "The Deep Breath's in the storm west of Cinder, three decks deep. Go down through her on your mask and bring up her chain.",
			"then": "Take the chain to the ice fisher in Cinder.",
			"short": "The weight's cast and the drum's built, so all I want now is the chain. It's right at the bottom of the Deep Breath.",
			"full": "It's all ready for you, but the drum wants a clear bit of deck and yours is full. Take something off or make her longer, and come back.",
			"heavy": "It's all ready for you, but she'd never lift it with that balloon. Get her a bigger one and come back.",
			"had": ["I was going to make you a sinking weight, and I see she's got one of ours already.", "I'd love to know who's been copying me."],
			"lines": [
			"All that way down for it, on one mask! Right, I'll wind it on, and that's it bolted to your deck.",
			"No ship that let a weight out could ever get back up before. This one winds in, and you'll float up after it.",
			"Come to rest in the fire with your balloons cold, then press down again and it'll take you through."]}]},
	# The page. Josie puts it on the board at home, like Highstair's, and it's the tin from the wreck that you take her.
	"page_cinder": {"town": "cinder", "after": "", "needs": "c_weight", "board": true,
		"then": "The Slow Morning's lying straight down under Cinder. Cast off, let her rest in the fire with cold balloons, then press down again to let the weight out.",
		"steps": [
		{"kind": "talk", "pier": "cinder", "who": 10, "x": 500.0, "todo": "Ask round Cinder about your dad's page. Try the one with the bread.", "lines": [
			"A page? Then you're theirs, and you look like both of them. They stopped here one night and I baked for them. We had flour then.",
			"They left a page with the captain of the Slow Morning, who had the only safe in town. Four winters ago her chain parted, and down she went.",
			"We all stood on the pier and waved. She'll be lying straight down under the street, and you've got the weight to go and look."]}]},
	# And later, somewhere to keep the lightning: a storm battery, for your shipwright to fit. It's a dive under the fire.
	"c_battery": {"town": "cinder", "after": "c_weight", "steps": [
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "todo": "Ask the ice fisher in Cinder where the Needle's lightning goes.", "lines": [
			"Where does it go? Into jars under the street. That's what winds my chain in, and keeps the cold counter cold.",
			"I could build you a set to go behind that rod of yours, but I'd want three lumps of fire ice, and I'd want the jars.",
			"The Sour Grapes had the best jars in the sky. She was a pickle boat, and she went down through the fire. I still miss the pickles."]},
		{"kind": "talk", "pier": "cinder", "who": 7, "x": 300.0, "bring": true, "give": {"fire_ice": 3}, "crate": "storm",
			"short": "I want the jars off the Sour Grapes and three lumps of fire ice. They're all under the fire, so you could do it in one go.",
			"todo": "The Sour Grapes is under the fire near Cinder. Bring back her jars, and three lumps of fire ice from the streams down there.",
			"then": "Take the jars and three lumps of fire ice to the ice fisher in Cinder. Your scoop catches the ice in the streams under the fire.", "lines": [
			"Three lumps and all the jars, and you've left me a pickle. Mind your feet while I pack it. There, it's in that crate.",
			"Carry it aboard and take it to your shipwright. With that behind your rod, every strike is heat in your tank."]}]},
	# Chapter four, Elsewhere. It's never where you left it, so nobody there expects to see a visitor twice. Coming back is what counts.
	"e_post": {"town": "elsewhere", "after": "", "steps": [
		{"kind": "talk", "pier": "elsewhere", "who": 7, "x": 300.0, "todo": "Somebody in Elsewhere has a crate and nowhere to put it down. Ask them about it.", "lines": [
			"We're all very nice to visitors, but nobody tells them anything. You only ever get the one visit, you see.",
			"This is for my neighbour. They got off at the Holloway raft to buy a pumpkin, and we drifted away while they were choosing.",
			"Would you take it to them, and then come back and tell me you did? Nobody's ever managed the second part."]},
		{"kind": "raft", "pier": "elsewhere", "raft": "holloway", "gives": "parcel", "todo": "Take the parcel to the Holloway raft, stop beside them and pass it across from the bow.",
			"says": "It's their own slippers, and they've put them straight on."},
		{"kind": "talk", "pier": "elsewhere", "who": 7, "x": 300.0, "todo": "Go back to Elsewhere and tell the one with the crate that the parcel got there.", "lines": [
			"You came back! Everybody, look, they came back!",
			"The slippers! Did they fit? Of course they fit, they're theirs.",
			"Here's your money. From now on we'll always send word to you when we move, so you'll know where to find us.",
			"The one with the spanner wants to see you. They've been walking round your ship and shaking their head."]}]},
	# The sail, in two jobs. The mast's under the fire and the canvas is in the dark, so they want what Cinder and Highstair gave you.
	"e_mast": {"town": "elsewhere", "after": "e_post", "needs": "c_weight", "steps": [
		{"kind": "talk", "pier": "elsewhere", "who": 1, "x": 420.0, "todo": "The one with the spanner in Elsewhere has been looking at your ship. Ask why.", "lines": [
			"You go everywhere on that propeller? There's a wind up there that would take you right across the sky for nothing.",
			"We've never used anything else. You want a sail, and I'll build you one if you can find me the bits.",
			"I'll need a mast first. The Quick Sister had the best there was, and she went down through the fire west of Cinder."]},
		{"kind": "talk", "pier": "elsewhere", "who": 1, "x": 420.0, "bring": true, "short": "It's the Quick Sister's mast I want. She's down under the fire, a good way west of Cinder.",
			"todo": "The Quick Sister's under the fire, west of Cinder. Let your weight out, tie up to her and bring back her mast.",
			"then": "Take the mast to the one with the spanner in Elsewhere.", "lines": [
			"There isn't a crack in it! I've wanted to get my hands on this since I was small.",
			"Here's something for your trouble. A mast's no good with nothing on it, though, so don't go far."]}]},
	"e_sail": {"town": "elsewhere", "after": "e_mast", "steps": [
		{"kind": "talk", "pier": "elsewhere", "who": 1, "x": 420.0, "todo": "Your mast's ready in Elsewhere. Ask the one with the spanner what's next.", "lines": [
			"Now I need canvas, and it has to be old, because new canvas tears the first time the wind leans on it.",
			"The Paper Moon had a whole set. She flew into the black cloud east of Ember Reach, and she's never flown out.",
			"You'd want a good light to go in after her. Mind how you go."]},
		{"kind": "talk", "pier": "elsewhere", "who": 1, "x": 420.0, "bring": true, "fit": "sail",
			"todo": "The Paper Moon's inside the black cloud east of Ember Reach. Find her with your great lamp and bring back her canvas.",
			"dark": "The Paper Moon's inside a black cloud, and you've no light that would show her. The glassblower in Highstair might make you one.",
			"then": "Take the canvas to the one with the spanner in Elsewhere.",
			"short": "I've got the mast all ready, so I only want the canvas now. The Paper Moon's in the black cloud east of Ember Reach.",
			"full": "It's all ready for you, but a mast wants a clear bit of deck and yours is full. Take something off or make her longer, and come back.",
			"heavy": "It's all ready for you, but she'd never lift it with that balloon. Get her a bigger one and come back.",
			"had": ["I was going to build you a sail, and I see you've got one already.", "It's a good one, too. I'm trying not to mind."],
			"lines": [
			"Hold this end. No, the other end. There, that's it up, and you've got a sail!",
			"The fast wind's up at about six thousand feet. Get into it, let the sail out at the mast, and hold on to your hat.",
			"That one blows east. There's another on top of it that blows west, so you can always get home again.",
			"Take it in before you go down in the weather, or the weather will do it for you."]}]},
	# The last page. It's been a kite for years, and somebody else has come for it.
	"page_else": {"town": "elsewhere", "after": "", "needs": "e_sail", "board": true, "steps": [
		{"kind": "talk", "pier": "elsewhere", "who": 5, "x": 520.0, "todo": "Ask round Elsewhere about the last page. Try the child with the kite.", "lines": [
			"You're the one who comes back! Are you looking for something? Everybody's looking for something today.",
			"A page? A lady gave my gran one to look after. Gran said paper that good ought to fly, so we made this.",
			"There's a captain who wants it as well. He's bought everybody supper, but I don't like him.",
			"I never tie it to anything, so when I let go, it goes. You can have it if you catch it first. Ready?"]},
		{"kind": "kite", "pier": "elsewhere", "todo": "The kite's gone up into the fast wind. Cast off and go after it, before Vender gets it."}]},
}
## What to do about a town's page before you've been there, once Fig's said where it is.
const WAYS: Dictionary[String, String] = {
	"highstair": "Follow the beacon to Highstair, and tie up at the bottom street.",
	"cinder": "Follow the beacon to Cinder. It's down in the fire, so let her go cold over it and she'll come to rest by the pier.",
	"elsewhere": "Follow the beacon to Elsewhere. If it's drifted off by the time you get there, somebody at a pier or a raft will know where it went.",
}
## The clues in the notebook that only make sense if you grew up on Fig's stories: what he says, and where it sends you.
const CLUES: Dictionary[String, Dictionary] = {
	"page_high": {"talk": "fig_stairs", "town": "highstair", "whose": "mum's"},
	"page_cinder": {"talk": "fig_cold", "town": "cinder", "whose": "dad's"},
	"page_else": {"talk": "fig_drift", "town": "elsewhere", "whose": "parents'"},
}
## Where the big rail's joints have jumped, as heights, and how far along from the pier's end the rail is.
const JOINTS: Array[float] = [15.0, 26.0, 47.0]
const RAIL_X := 77.0
## How near your bow has to be to one to reach it, across and up.
const REACH := Vector2(250.0, 95.0)


static func step(key: String, at: int) -> Dictionary:
	var steps: Array = JOBS[key]["steps"]
	return steps[at] if at < steps.size() else {}
