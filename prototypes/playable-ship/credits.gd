extends RefCounted
## The words on the credits and licences screen (Extras, on the title screen).
##
## Everything the game ships that somebody else made is named here, with the licence text where the licence asks for
## it. The same list is kept in docs/licenses.md; add to both when something new goes into the game. The engine's own
## notices come straight from Godot, so they always match the engine the game was built with.

## Who made the game, and what it was made with. Short lines, top of the screen.
const MADE := "GASP
A game about keeping a home aloft.

Designed and directed by stevemp.

The code was written with Claude, from Anthropic. The ship, the sailor, the little robot and the painted skies were made with Gemini, from Google, after the designer's concept art. The music was made with Lyria, from Google.

Thank you for playing."

## Things by other people that are in the game.
const BORROWED := "Sound effects
Recorded sounds come from the Sonniss GameAudioGDC bundles, used under the Sonniss GameAudioGDC bundle licence.

The Breath Bubble's shimmer
Adapted from the shield effect in Sprite Fusion's pixel-art VFX (spritefusion.com/pixel-art-vfx), MIT License, Copyright (c) 2026 Hugo Duprez.

The engine
This game uses Godot Engine, available under the following license:"

## The MIT licence, which the Sprite Fusion effect is under. Godot prints its own copy below.
const MIT := "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."


## The short part: who made it and what's borrowed.
static func short() -> String:
	return MADE + "\n\n\n" + BORROWED + "\n\n" + Engine.get_license_text()


## The long part: the notices of everything built into the engine, then each licence in full once.
static func notices() -> String:
	var out: String = "Godot Engine is built with these third-party parts:\n"
	var used: Dictionary = {}
	for part: Dictionary in Engine.get_copyright_info():
		out += "\n" + str(part.get("name", "")) + "\n"
		for piece: Dictionary in part.get("parts", []):
			for line: String in piece.get("copyright", []):
				out += "  (c) " + line + "\n"
			var licence: String = str(piece.get("license", ""))
			out += "  License: " + licence + "\n"
			for one: String in licence.replace(" and ", " or ").split(" or "):
				used[one.strip_edges()] = true
	var texts: Dictionary = Engine.get_license_info()
	for licence_name: String in texts:
		if used.has(licence_name):
			out += "\n\n" + licence_name + "\n\n" + str(texts[licence_name]) + "\n"
	return out


## Everything, in the order the screen shows it.
static func text() -> String:
	return short() + "\n\n\nSprite Fusion pixel-art VFX, MIT License:\n\n" + MIT + "\n\n\n" + notices()
