extends RefCounted
## The words on the credits and licences screen (Extras, on the title screen).
##
## Everything the game ships that somebody else made is named here, with the licence text where the licence asks for
## it. The same list is kept in docs/licenses.md; add to both when something new goes into the game. The engine's own
## notices come straight from Godot, so they always match the engine the game was built with.

## Who made the game, and what it was made with. Short lines, top of the screen.
const MADE := "Skies of Hesper
A game about keeping a home aloft, from KnotTheory Games.

Designed and directed by stevemp.

The code was written with Claude, from Anthropic. The ship, the sailor, the little robot and the painted skies were made with Gemini, from Google, after the designer's concept art. The music was made with Lyria, from Google.

Thank you for playing.

© 2026 KnotTheory Games"

## What goes up the screen at the end of the story, a row at a time. A row that starts with "#" is a bigger one.
const ROLL: Array[String] = [
	"#A game about keeping a home aloft", "", "",
	"KnotTheory Games", "", "",
	"Designed and directed by", "#stevemp", "", "",
	"The code was written with", "#Claude, from Anthropic", "", "",
	"The ships, the people and the skies were painted with", "#Gemini, from Google", "after the designer's concept art", "", "",
	"The music was made with", "#Lyria, from Google", "", "",
	"Recorded sounds", "#The Sonniss GameAudioGDC bundles", "", "",
	"The Breath Bubble's shimmer", "#Hugo Duprez, Sprite Fusion", "", "",
	"The lettering", "#The Alegreya Project Authors", "", "",
	"Made in", "#Godot Engine", "", "", "", "",
	"#Thank you for playing",
]

## Things by other people that are in the game.
const BORROWED := "Sound effects
Recorded sounds come from the Sonniss GameAudioGDC bundles, used under the Sonniss GameAudioGDC bundle licence.

The Breath Bubble's shimmer
Adapted from the shield effect in Sprite Fusion's pixel-art VFX (spritefusion.com/pixel-art-vfx), MIT License, Copyright (c) 2026 Hugo Duprez.

The lettering
Alegreya, made a little larger in its box and with taller numbers. Copyright 2011 The Alegreya Project Authors (github.com/huertatipografica/Alegreya), SIL Open Font License 1.1.

The engine
This game uses Godot Engine, available under the following license:"

## The MIT licence, which the Sprite Fusion effect is under. Godot prints its own copy below.
const MIT := "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE."


## The licence the lettering is under, which has to come with it.
const LETTERING := "Copyright 2011 The Alegreya Project Authors (https://github.com/huertatipografica/Alegreya)

This Font Software is licensed under the SIL Open Font License, Version 1.1.
This license is copied below, and is also available with a FAQ at:
http://scripts.sil.org/OFL


-----------------------------------------------------------
SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007
-----------------------------------------------------------

PREAMBLE
The goals of the Open Font License (OFL) are to stimulate worldwide
development of collaborative font projects, to support the font creation
efforts of academic and linguistic communities, and to provide a free and
open framework in which fonts may be shared and improved in partnership
with others.

The OFL allows the licensed fonts to be used, studied, modified and
redistributed freely as long as they are not sold by themselves. The
fonts, including any derivative works, can be bundled, embedded, 
redistributed and/or sold with any software provided that any reserved
names are not used by derivative works. The fonts and derivatives,
however, cannot be released under any other type of license. The
requirement for fonts to remain under this license does not apply
to any document created using the fonts or their derivatives.

DEFINITIONS
\"Font Software\" refers to the set of files released by the Copyright
Holder(s) under this license and clearly marked as such. This may
include source files, build scripts and documentation.

\"Reserved Font Name\" refers to any names specified as such after the
copyright statement(s).

\"Original Version\" refers to the collection of Font Software components as
distributed by the Copyright Holder(s).

\"Modified Version\" refers to any derivative made by adding to, deleting,
or substituting -- in part or in whole -- any of the components of the
Original Version, by changing formats or by porting the Font Software to a
new environment.

\"Author\" refers to any designer, engineer, programmer, technical
writer or other person who contributed to the Font Software.

PERMISSION & CONDITIONS
Permission is hereby granted, free of charge, to any person obtaining
a copy of the Font Software, to use, study, copy, merge, embed, modify,
redistribute, and sell modified and unmodified copies of the Font
Software, subject to the following conditions:

1) Neither the Font Software nor any of its individual components,
in Original or Modified Versions, may be sold by itself.

2) Original or Modified Versions of the Font Software may be bundled,
redistributed and/or sold with any software, provided that each copy
contains the above copyright notice and this license. These can be
included either as stand-alone text files, human-readable headers or
in the appropriate machine-readable metadata fields within text or
binary files as long as those fields can be easily viewed by the user.

3) No Modified Version of the Font Software may use the Reserved Font
Name(s) unless explicit written permission is granted by the corresponding
Copyright Holder. This restriction only applies to the primary font name as
presented to the users.

4) The name(s) of the Copyright Holder(s) or the Author(s) of the Font
Software shall not be used to promote, endorse or advertise any
Modified Version, except to acknowledge the contribution(s) of the
Copyright Holder(s) and the Author(s) or with their explicit written
permission.

5) The Font Software, modified or unmodified, in part or in whole,
must be distributed entirely under this license, and must not be
distributed under any other license. The requirement for fonts to
remain under this license does not apply to any document created
using the Font Software.

TERMINATION
This license becomes null and void if any of the above conditions are
not met.

DISCLAIMER
THE FONT SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO ANY WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT
OF COPYRIGHT, PATENT, TRADEMARK, OR OTHER RIGHT. IN NO EVENT SHALL THE
COPYRIGHT HOLDER BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
INCLUDING ANY GENERAL, SPECIAL, INDIRECT, INCIDENTAL, OR CONSEQUENTIAL
DAMAGES, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
FROM, OUT OF THE USE OR INABILITY TO USE THE FONT SOFTWARE OR FROM
OTHER DEALINGS IN THE FONT SOFTWARE."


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
	return out + "\n\nAlegreya\n\n" + LETTERING + "\n"


## Everything, in the order the screen shows it.
static func text() -> String:
	return short() + "\n\n\nSprite Fusion pixel-art VFX, MIT License:\n\n" + MIT + "\n\n\n" + notices()
