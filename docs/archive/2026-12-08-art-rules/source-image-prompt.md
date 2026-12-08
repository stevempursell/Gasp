# The prompt for Steve's source image

Written by the PM on 2026-12-08 for Steve's own image tool (see [the art restart](../direction/2026-12-08-art-restart.md)).
Steve pastes the prompt below, attaching the gameplay mock (reference 9) and the character guide (reference 11) as
image references if the tool takes them. Agents then redraw every piece of the game to match the result.

## The prompt

```text
2D side-view cutaway pixel art, a single game screenshot with no HUD and no text. A small, patched-up airship in disrepair drifts through the clouds of a gas giant. Sci-fi with a hand-crafted Studio Ghibli feel: tactile, lived-in engineering, weathered and warm.

THE SHIP, cut open like a dollhouse so every room is visible, centred and filling about two thirds of the frame, the whole ship in view, nose to tail:
- Three decks stacked inside a riveted iron and wooden hull, each deck the same height, with ladders between them and a hatch in each floor.
- Top deck: the wheelhouse at the front with a big wooden ship's wheel and brass gauges; a sleeping nook with a hammock.
- Middle deck: the engine room with a round iron boiler, a glowing firebox and a pressure gauge; copper pipes running along the walls on a tidy grid, with red valve wheels; a workshop with a brick forge, an anvil and bellows.
- Bottom deck: the cargo hold with stacked wooden crates, rope and sacks; a stores lectern with an open ledger book.
- Outside: patched gas balloons with rope nets above the hull, with canvas sails on masts between them; a propeller at the stern; a small crane arm with a winch, a cable and a hook over the side; a scoop on a hose hanging below the hull.
- One burst pipe leaking steam, one canvas patch on the hull, a little moss and rust streaks.
- A blank wooden name sign with no letters on it. No glass dome.

THE CHARACTER, standing on the middle deck, side view facing right: one young adventurer exactly half as tall as a deck, floor to ceiling. Spiky brown hair with a brass hair clip, a tan coat with a stand-up collar and brass buckles, grey patched trousers, tall buckled boots, chunky gloves, and a big backpack with pouches and a rolled orange bedroll. A small round hovering drone with a lamp floats nearby.

THE SKY: warm ochre and terracotta cumulus clouds near the ship, giving way to deep slate-indigo storm clouds in the distance, with a muted teal haze and the curve of the giant planet far below. Light comes from the top left.

STYLE RULES:
- Clean, crisp pixel art with one consistent pixel size across the whole image: no blur, no noise, no grain, no soft gradients, no anti-aliased edges and no painterly texture.
- Every object has a 1-pixel dark warm brown outline (#211717), never pure black.
- Limited palette only:
  - wood: #3B2421 #5D3A29 #8C5333 #B8784E #D99B6A;
  - metal: #2B231D #4E3B2C #7A5C3D #A8814F #CFA668;
  - sky: #1A2238 #2D3D5A #4A637A #8E9BA8 #C79E83 #E8B48D;
  - canvas: #40362C #78644A #A68F70;
  - accents: red #E85040 and steam yellow #F2A83B.
- Objects are clearly separated, readable shapes, not a busy texture. The hull and rooms are built from even, square, repeating blocks, like a tile grid.
- Wide 16:10 frame.
```

## What the agents need from the image, and why

- **The whole ship in cutaway, with every room:** each room and machine becomes its own piece.
- **The player beside the rooms, at half a deck's height:** this fixes the scale. In the game, the player is 48 px
  and a deck is 96 px.
- **One pixel size, crisp, with no grain:** earlier concept art was too soft to match exactly.
- **The fixed palette and the dark warm outline:** the hex codes are from Steve's style sheet (reference 8).
- **A tidy grid:** rooms and pipe snap to one 16 px grid in the game.
- **No HUD, no name, no glass dome:** these aren't decided yet.

**If one image can't hold it all:** make the ship scene first. The character on their own, and the sky on its own,
can follow as two more images in the same style.
