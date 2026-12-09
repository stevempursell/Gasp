# Licences

Every engine, plugin, font, sound, music track, model, texture and art pack in GASP is listed here before it lands in
the project, with its licence, what that licence asks of us, and how the asset was made. The in-game Credits and
licences screen (backlog A1) is built from this list, and a test fails when a font or asset is added without an entry.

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
| Roboto (Regular, Medium, Bold), Google, the copy that ships with Unreal in `Engine/Content/Slate/Fonts` | Apache License 2.0 | Keep the licence notice with the shipped fonts and credit it on the credits screen | Old Unreal HUD only (F12, 2026-11-26); not in the Godot game |

## Art, models and textures

| Item | Source and how it was made | Licence | Status |
|---|---|---|---|
| Pirate Cove v1.0 by bubbabba (16 px side-scroller pack, with day, sunset, night and cursed palettes) | Bought or downloaded by Steve. Zips kept in `art/third-party/pirate-cove/`, which Git ignores | Pack licence: use and edit in free and commercial games. You may not resell or redistribute the assets themselves (edited or not) as, or inside, another asset pack, tileset or template, use them to train AI models, or mint them as NFTs. Credit (bubbabba) appreciated but not required. Keep the pack out of any public repo | Kept in case it is useful, not used in the game yet |

## Sound and music

| Item | Source and how it was made | Licence | Status |
|---|---|---|---|
| | | | None yet |

## The repo itself

The repo carries an MIT `LICENSE` file from GitHub's template. The repo is private, but if it is ever made public,
MIT lets anyone reuse the game's code and assets. Steve to decide whether to keep it or replace it with "all rights
reserved".
