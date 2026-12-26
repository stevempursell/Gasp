extends RefCounted
## What people in the street say as you walk past them: a line or two in a small bubble over their heads, and no names. The
## characters with names and portraits are in people.gd, and they talk in the big framed box.
##
## Each thing is said once in a voyage. "who" is which painted people can say it (city.gd's _people), and anybody grown up can if it's
## left out. "if" is what has to be true (main.gd's _passer_when): something aboard ("fire_ice", "crystal", "food"), "broken" for something
## that needs mending, "under" once you've been below the fire and "not_under" until then, "again" for a second visit.
## The ones with an "if" are said before the others, because they're about you.

const KIDS: Array[int] = [5, 13]

## Who's out in each street. 1 has a spanner, 5 a kite, 7 a crate, 8 a lamp on a pole, 10 a tray of bread and 13 a paper
## windmill. 9 has a flying cap and a satchel, 15 goggles, 16 a cooking pot, and 17 glasses and a pale robe.
## Nobody from Ember Reach who has a name is ever in any of them.
const OUT: Dictionary[String, Array] = {
	"high_low": [15, 7, 8, 13],
	"high_mid": [10, 16, 5, 1],
	"high_top": [8, 10, 13, 17],
	"cinder": [7, 10, 8, 5, 9],
	"elsewhere": [5, 1, 16, 7, 8],
}

const LINES: Dictionary[String, Array] = {
	"ember": [
		{"key": "em_lamp", "who": [8], "text": "I light this whole street by myself, and then the wind goes along behind me and blows it out."},
		{"key": "em_bread", "who": [10], "text": "Odile takes half my loaves before I've even got to the corner."},
		{"key": "em_mill", "who": [13], "text": "My windmill stops whenever your ship comes in. You take all the wind!"},
		{"key": "em_kite", "who": [5], "text": "When I've got enough string I'm going to find out what's above the moons."},
		{"key": "em_crate", "who": [7], "text": "Everything I carry goes to the yard. Greta says she'll stop when she runs out of ideas."},
		{"key": "em_pier", "who": [1], "text": "I work on the second pier. There isn't a second pier yet, but that's what I work on."}],
	"high_low": [
		{"key": "hl_goggles", "who": [15], "text": "The goggles are for the sparks. I've had them on so long that my face has grown round them."},
		{"key": "hl_ice", "if": "fire_ice", "text": "Is that fire ice you've got? The glass market will have it. Nothing gets a furnace going like it."},
		{"key": "hl_crystal", "if": "crystal", "text": "You want to take that crystal up to Sun Street. They'll pay twice what it's worth and thank you for it."},
		{"key": "hl_glass", "who": [15], "text": "We stand by that furnace all day blowing glass, and it all goes upstairs to people who've never had to sweat."},
		{"key": "hl_crate", "who": [7], "text": "I carry glass all day long, and everybody I pass tells me to be careful."},
		{"key": "hl_lamp", "who": [8], "text": "It's dark enough down here to keep me busy. My cousin does Sun Street, and he hasn't needed to light a lamp in years."},
		{"key": "hl_sun", "who": [13], "text": "My gran says the sun's up there all the time. I've seen it twice!"},
		{"key": "hl_hoist", "if": "hoist", "who": [15, 7], "text": "That hoist will lift a ship three times the size of yours. I wouldn't look at the chain, though."}],
	"high_mid": [
		{"key": "hm_pot", "who": [16], "text": "I'm not telling you what's in the pot. You'd only want some."},
		{"key": "hm_broken", "if": "broken", "text": "I heard you coming in, and something's rattling on that ship. The mender's just along there."},
		{"key": "hm_names", "who": [1], "text": "Sun Street calls us downstairs and Low Street calls us upstairs. We only live here."},
		{"key": "hm_bread", "who": [10], "text": "I send the bread up to Sun Street warm, and if it's gone cold on the way they send it back down again."},
		{"key": "hm_stairs", "who": [1, 16], "text": "The stairs are quicker than the hoist, but then you have to stop and talk to everybody who's on the stairs."},
		{"key": "hm_spit", "who": [5], "text": "I can spit all the way down to Low Street from here. Do you want to see?"},
		{"key": "hm_bath", "who": [1, 10], "text": "Don't stand too near the edge. That's where Sun Street's bathwater comes down."}],
	"high_top": [
		{"key": "ht_clouds", "who": [17], "text": "I count the clouds for the city. There were four hundred this morning, but some of them might've been the same one."},
		{"key": "ht_food", "if": "food", "text": "Is that food you've got aboard? Take it to the Sun market before somebody tries to buy it off you in the street."},
		{"key": "ht_lamp", "who": [8], "text": "It's broad daylight up here, and they still pay me to light the lamps. Don't tell my cousin."},
		{"key": "ht_flowers", "who": [17], "text": "All these gardens and it's nothing but flowers. You can't eat a flower. I've tried a few."},
		{"key": "ht_buns", "who": [10], "text": "I had a stall on Middle Street until somebody from up here tasted the buns."},
		{"key": "ht_drop", "who": [13], "text": "If you drop something off the end, you can count to nine before Low Street starts shouting."},
		{"key": "ht_gloom", "who": [8, 17], "text": "You do get tired of the sun. I go down to Low Street on my birthday for a bit of gloom."}],
	"cinder": [
		{"key": "ci_letter", "who": [9], "text": "I flew down here six years ago to deliver a letter, and it wasn't even for Cinder."},
		{"key": "ci_under", "if": "under", "text": "You've been underneath? And you came back up? Well, don't tell me what's there. I've got to sleep over it."},
		{"key": "ci_food", "if": "food", "text": "I can smell food on your ship. Would you mind walking past my house slowly?"},
		{"key": "ci_wrecks", "if": "not_under", "text": "Now and then a wreck sinks past us on its way down. We always wave. Nobody knows where they end up."},
		{"key": "ci_roof", "who": [7], "text": "My house used to be a captain's cabin. It's still got the hooks for all their hats."},
		{"key": "ci_flour", "who": [10], "text": "I could bake a loaf in four minutes down here, but this was the last of the flour. I just let people look at them now."},
		{"key": "ci_lamp", "who": [8], "text": "There's fire under us and fire all the way round, and they still want the lamps lit by six."},
		{"key": "ci_moons", "who": [5], "text": "Is it true you can see the moons from where you live? What do they do all night?"},
		{"key": "ci_air", "who": [7, 8], "text": "We've got all the heat in the world down here and hardly anything to breathe. If you can spare any air, they'll buy it."},
		{"key": "ci_lamps", "if": "c_air", "text": "Have you seen the lamps? I could have read by them last night. I've nothing to read, but I could have."},
		{"key": "ci_onions", "if": "c_cold", "text": "The new one's asked for onions at the cold counter four times now. Somebody ought to tell them."},
		{"key": "ci_home", "who": [7, 10], "text": "I only came down here because my tank ran dry. I've been meaning to go home for eleven years."}],
	"elsewhere": [
		{"key": "el_again", "if": "again", "text": "You found us twice! Most people decide they dreamt it the first time."},
		{"key": "el_kite_two", "if": "page_else", "who": [5], "text": "I've made another one. It's only a shopping list, but it goes just as high."},
		{"key": "el_sail", "if": "e_sail", "who": [1], "text": "Is it holding? Don't tell me if it isn't."},
		{"key": "el_kite", "who": [5], "text": "I never tie my kite to anything. That's what we did with the city, and look how well it's gone."},
		{"key": "el_crate", "who": [7], "text": "This is for somebody in another city. When I picked it up, they lived next door."},
		{"key": "el_lamp", "who": [8], "text": "I light the lamps so that people can find us, and then we move."},
		{"key": "el_sister", "who": [16], "text": "I've a sister in Ember Reach who keeps saying she'll visit. She only wants to know where."},
		{"key": "el_book", "who": [1], "text": "We did have a harbourmaster, but he would keep writing down where we were."},
		{"key": "el_west", "who": [1, 16], "text": "Don't ask me which way's west. It was over there at breakfast."}],
}


## The next thing this person has to say, or {}. "told" has "pass_<key>" for everything that's been said already.
static func line(pier: String, who: int, told: Dictionary, holds: Callable) -> Dictionary:
	for about_you: bool in [true, false]:
		for l: Dictionary in LINES.get(pier, []):
			if l.has("if") != about_you or told.has("pass_" + String(l["key"])):
				continue
			if l.has("who") and not who in l["who"] or not l.has("who") and who in KIDS:
				continue
			if not about_you or holds.call(String(l["if"])):
				return l
	return {}
