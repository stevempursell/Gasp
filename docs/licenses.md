# Licences

Every engine, plugin, font, sound, music track, model, texture and art pack in GASP is listed here before it lands in
the project, with its licence, what that licence asks of us, and how the asset was made. The in-game credits and
licences screen (title screen, Extras; its words are in `prototypes/playable-ship/credits.gd`) carries the same
list, so add to both. The `credits` check fails if the screen stops naming any of them.

Square One went to Apple with no licence text at all and had to ship 1.0.1. Don't repeat it.

**Rules**
- Add the entry in the same commit that adds the asset.
- For AI-generated art, sound or music, record the tool and its terms: the licence sits in the maker's terms.
- Text files in the project don't count as "made available to players": exported builds can leave them out. The text
  must be on the credits screen.
- Anything that says "check" is unverified. The PM checks it before the demo.

## Engine and tools

| Item | Licence | What it asks of us | Status |
|---|---|---|---|
| Godot Engine 4.7.2 | MIT, plus the licences of the third-party parts built into it (FreeType, mbedTLS and others) | Ship the engine's licence text and its third-party notices with the game | In the game. The credits screen prints them from the engine itself (`Engine.get_license_text`, `get_copyright_info`, `get_license_info`), so they match the engine the build was made with |
| Sprite Fusion pixel-art VFX (Hugo Duprez): the shield effect, ported to a Godot shader in `effects/shield.gdshader`; fire and lightning, ported in `effects/pixelfx.gd`; rain and embers, ported in `weather.gd` | MIT, Copyright (c) 2026 Hugo Duprez | Keep the copyright notice and the MIT text with the game | In the game (the Breath Bubble). Notice and MIT text are on the credits screen. The original recipes in `third_party/spritefusion-vfx/` are reference copies and aren't shipped |
| Unreal Engine 5.8 (Epic Games) | Unreal Engine EULA | Royalty on gross revenue over a lifetime threshold per product (check the current EULA terms). A credit notice naming Unreal Engine and Epic Games' copyright in the credits or documentation (check the exact wording in the current EULA). Engine third-party components carry their own notices (check Epic's list for what ships in a packaged game) | Not in the Godot game. Only the old Unreal project on `main`, kept as a record |
| Blender | GPL | Nothing for what we make with it: models and renders are ours. Blender itself is never shipped | Not in use since the Godot move |
| Visual Studio 2022 Community | Microsoft licence terms | Check the terms for commercial use by an individual developer | To install |
| Steamworks SDK | Steamworks SDK Access Agreement | Steam integration terms; check for credit requirements | Not yet used |

## Plugins

| Item | Licence | What it asks of us | Status |
|---|---|---|---|
| | | | None yet |

## Fonts

| Font | Licence | What it asks of us | Status |
|---|---|---|---|
| Godot's built-in font (Open Sans) | SIL Open Font License 1.1 | Keep the notice with the game | In the game: it's the only font. Covered by the engine's third-party notices on the credits screen |
| Roboto (Regular, Medium, Bold), Google, the copy that ships with Unreal in `Engine/Content/Slate/Fonts` | Apache License 2.0 | Keep the licence notice with the shipped fonts and credit it on the credits screen | Old Unreal HUD only (F12, 2026-11-26); not in the Godot game |

## Art, models and textures

| Item | Source and how it was made | Licence | Status |
|---|---|---|---|
| The ship, sailor, wreck, raft, flagship, boiler, props, HUD pieces and painted sky layers in `prototypes/playable-ship/pictures/` and `sky/` | Generated with Google's Gemini image model through Steve's API key, after Steve's concept art, then cut and fitted by script | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Named on the credits screen |
| The ship pieces in `prototypes/playable-ship/pictures/parts/` (hull planks, beams, deck, rails, ladder, balloons, deck parts, and the holes, mast and other wreckage on wrecks) | Generated with Google's Gemini image model through Steve's API key, then cut and fitted by script (`prototypes/ship-builder/cut_parts.py` and `cut_wreck.py`) | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Covered by the same line on the credits screen |
| The city, its townsfolk and its signs in `prototypes/playable-ship/pictures/city/`, with the building tops and the east end of the street (`tops.png`, `east.png`, 2026-12-13) | Generated with Google's Gemini image model through Steve's API key, then cut and fitted by script | Google's Gemini API terms for generated output. **Check** them before release | In the game |
| The little robot in `prototypes/playable-ship/pictures/mate/` | Generated with Google's Gemini image model through Steve's API key, after the robot in Steve's gameplay mock, then cut by script (`tools/cut_mate.py`, from `prototypes/ship-builder/source/mate1.png`) | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Covered by the same line on the credits screen |
| Elias, Odile, Doctor Sen and Pell standing in the street, `prototypes/playable-ship/pictures/city/person_2`, `_3`, `_6` and `_14` (2026-12-13) | Generated with Google's Gemini image model through Steve's API key, from their portraits and the game's own townsfolk, and cut out by `tools/cut_folk.py` | Same terms as the portraits below |
| The people's portraits, faces and sketches in `prototypes/playable-ship/pictures/people/` (2026-12-13) | Generated with Google's Gemini image model through Steve's API key, starting from the game's own townsfolk and, for Elias, from the character card Steve sent, then cut by script (`tools/cut_people.py`, from `art/people/`). Uncle Fig and Captain Vender were added on 2026-12-14 the same way, from Old Tam's and Marlow's portraits, and Grandma Nora on 2026-12-15 from Old Tam's and Fig's | Google's Gemini API terms for generated output. **Check** them before release. Steve's card picture of Elias was made with Gemini as well (Steve, 2026-12-15) | In the game, on the logbook's Who's who page |
| The HUD's frames, dials, scope, depth gauge and icons in `prototypes/playable-ship/pictures/hud/` (2026-12-13) | Generated with Google's Gemini image model through Steve's API key, after Steve's own HUD picture, then cut by script (`tools/cut_hud.py`, from `prototypes/ship-builder/source/hud_a.png`, `hud_b.png` and `hud_c.png`) | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Covered by the same line on the credits screen |
| The wreck doors, shut and forced, `prototypes/playable-ship/pictures/parts/door_shut.png` and `door_forced.png` (2026-12-15) | Generated with Google's Gemini image model through Steve's API key, with two of the game's room pictures and its ladder as a reference (`art/wreck/doors.png`), then cut by script (`tools/cut_doors.py`) | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Covered by the same line on the credits screen |
| The breathing mask and heart icons, `prototypes/playable-ship/pictures/hud/mask.png` and `heart.png` (2026-12-15) | Generated with Google's Gemini image model through Steve's API key, with the HUD's own icons as a reference (`art/hud/vital-icons.png`), then cut by script (`tools/cut_vital_icons.py`) | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Covered by the same line on the credits screen |
| The two moons, `prototypes/playable-ship/pictures/sky/moon-solid.png` and `moon-seeker.png` (2026-12-15) | Generated with Google's Gemini image model through Steve's API key, on magenta with the game's planet painting as a reference (`art/sky/moons.png`), then cut by script (`tools/cut_moons.py`) | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Covered by the same line on the credits screen |
| The open logbook on the title screen, `prototypes/playable-ship/pictures/hud/logbook_open.png` (2026-12-17) | Generated with Google's Gemini image model through Steve's API key, with Steve's own title screen concept as the style reference, then levelled and cut out by script. The original and the script are kept in `.claude/pics/logbook/` | Google's Gemini API terms for generated output. **Check** them for commercial use before a store release | In the game: the title screen |
| Class C, B and A balloons, propellers and hull plates, `prototypes/playable-ship/pictures/parts/balloon_*_c.png`, `_b`, `_a`, `propeller_*.png` and `plate_*.png` (2026-12-18) | Generated with Google's Gemini image model through Steve's API key, each with the game's own class D piece as the reference, then cut out and sized by `tools/cut_classes.py`. The originals are kept in `art/classes/` | Google's Gemini API terms for generated output. **Check** them for commercial use before a store release | In the game: on the ship you build, by the class of each fitting |
| Burners in classes D to A and scoop bells in classes C to A, `prototypes/playable-ship/pictures/parts/burner*.png` and `pictures/props/scoop_*.png` (2026-12-20) | Generated with Google's Gemini image model through Steve's API key, each with the game's own class D piece as the reference, then cut out and sized by `tools/cut_burners.py`, which also takes the painted-in burner out of each balloon. The originals are kept in `art/classes/` | Google's Gemini API terms for generated output. **Check** them for commercial use before a store release | In the game: on the ship you build, by the class of each fitting |
| Hull planking, deck rails and rope fences in classes C to A, `prototypes/playable-ship/pictures/parts/planks_*.png`, `far_rail_*.png` and `fence_*.png` (2026-12-21) | Generated with Google's Gemini image model through Steve's API key, each with the game's own class D piece as the reference, then made to repeat, cut out and sized by `tools/make_planks.py` and `tools/cut_rails.py`; the class C rail and rope fence are recoloured from class B there. The originals are kept in `art/classes/` | Google's Gemini API terms for generated output. **Check** them for commercial use before a store release | In the game: on the ship you build, by the class of each fitting |
| Bow boom the scoop hangs from, `prototypes/playable-ship/pictures/props/bow_boom.png` (2026-12-21) | Generated with Google's Gemini image model through Steve's API key, with a capture of the game's own bow as the style reference, then cut out and sized by `tools/cut_boom.py`. The original is kept in `art/bow/boom.png` | Google's Gemini API terms for generated output. **Check** them for commercial use before a store release | In the game: at the bow of the ship you build |
| Rudder on the stern post, `prototypes/playable-ship/pictures/parts/rudder_hung.png` (2026-12-21) | Generated with Google's Gemini image model through Steve's API key, with a capture of the game's own stern as the style reference, then cut out and sized by `tools/cut_rudder.py`. The original is kept in `art/bow/rudder.png` | Google's Gemini API terms for generated output. **Check** them for commercial use before a store release | In the game: at the stern of the ship you build |
| Grappling line on its post, `prototypes/playable-ship/pictures/props/line_coil.png` (2026-12-21) | Generated with Google's Gemini image model through Steve's API key, with our own bow boom painting (the row above but one) as the style reference, then cut out and sized by `tools/cut_line.py`. The original is kept in `art/bow/line_coil.png` | Google's Gemini API terms for generated output. **Check** them for commercial use before a store release | In the game: on the bow deck of the ship you build |
| The game's name, icon and splash, `prototypes/playable-ship/pictures/brand/` (2026-12-17) | The painted sky and cloud emblem were generated with Google's Gemini image model through Steve's API key, with crops of the game's own sky as the reference. The name is set in Alegreya (SIL Open Font License 1.1) and drawn into the pictures by script, so no font file ships with them. Full-size files, prompts and scripts are kept with the name and logo work in `.claude/pics/name-logo/` | Google's Gemini API terms for generated output; Alegreya under the SIL OFL 1.1, as for the lettering below. **Check** the Gemini terms for commercial use before a store release | In the game: the title screen, the window icon and the splash. Also on the itch page, the studio site and the wiki |
| The studio's splash and logo, `prototypes/playable-ship/pictures/brand/studio_splash.png` and `studio_logo.png` (2026-12-18) | KnotTheory Games' own brand art, from the shared in-game asset pack in `F:/Dev/_rebrand/knottheory-ingame-assets/` (the 1920x1080 splash; the logo is cut from it). The pack's crops are soft at 4K, so swap in the high-res or vector logo when it exists; the file names stay the same | The studio's own | In the game: the boot splash and the top of the credits |
| The lettering, `prototypes/playable-ship/fonts/airship.ttf` | Alegreya by the Alegreya Project Authors, one weight, resized and with taller numbers (`tools/fit_font.py`) | SIL Open Font License 1.1, no reserved font name. May be sold as part of a game, not on its own; the licence has to come with it (`fonts/OFL-Alegreya.txt`) | In the game. Named on the credits screen, with the licence in full |
| Pirate Cove v1.0 by bubbabba (16 px side-scroller pack, with day, sunset, night and cursed palettes) | Bought or downloaded by Steve. Zips kept in `art/third-party/pirate-cove/`, which Git ignores | Pack licence: use and edit in free and commercial games. You may not resell or redistribute the assets themselves (edited or not) as, or inside, another asset pack, tileset or template, use them to train AI models, or mint them as NFTs. Credit (bubbabba) appreciated but not required. Keep the pack out of any public repo | Kept in case it is useful, not used in the game yet |

## Sound and music

| Item | Source and how it was made | Licence | Status |
|---|---|---|---|
| Recorded sound effects in `prototypes/playable-ship/sfx/` | Cut from the Sonniss #GameAudioGDC bundles with `tools/sfx_cut.py`. The bundle's licence PDF is kept beside them | Sonniss #GameAudioGDC Bundle Licensing Agreement: royalty-free, commercial use, modification allowed, no attribution needed. The sounds may not be resold or passed on as sounds | In the game. Credited on the credits screen anyway |
| Music in `prototypes/playable-ship/music/` (title, calm, storm, wreck) | Generated with Google's Lyria through Steve's Gemini API key, then trimmed, looped and levelled by script | Google's Gemini API terms for generated output. **Check** the current terms for commercial use before a store release | In the game. Named on the credits screen |
| A few sounds still made in code (footsteps, flowing heat, rolling cargo) | Synthesised by `sounds.gd` | Ours | In the game, to be replaced with recordings |

## The repo itself

The repo carries an MIT `LICENSE` file from GitHub's template. The repo is private, but if it is ever made public,
MIT lets anyone reuse the game's code and assets. Steve to decide whether to keep it or replace it with "all rights
reserved".
