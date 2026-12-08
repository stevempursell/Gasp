# Tool test: one boiler, made twice

The same deck prop, a small steam boiler, made once with **Aseprite AI Artist** and once with **OpenPixel**, so Steve can
compare the tools. Both are 48 × 48 px, side view, on a transparent background, and are one separate piece. No PixelLab,
and nothing was uploaded anywhere.

![comparison](compare.png)

`compare.png` shows both at 4× on a dark background and on a sky-coloured one.

## What's here
- `aseprite/boiler.aseprite`: the Aseprite file. It has four layers: `pipes` (back), `body`, `fire_glow` and `door_grille`.
  Plus `boiler.png` (1×) and `boiler@4x.png`, both exported by Aseprite itself.
- `openpixel/boiler.json`: the OpenPixel file (revision 2). It has three layers: `boiler`, `fire_glow` and `door_grille`.
  `boiler.r1.json` is the first try. `concept-draft.svg` is the rough sketch OpenPixel's guide asks for first. I approved
  it myself against the brief. Plus `boiler.png` (1×) and `boiler@4x.png`.
- In both, the fire glow is its own layer, so the game can flicker it without redrawing the boiler.

## How the boiler is designed
Warm brass belly lit from the top left, dark iron bands with rivets, a chimney stub, a pressure gauge sticking up at the
top right, a firebox door with embers behind a grate, copper pipe stubs with iron flanges at the same height on both
sides (for laid pipe to meet), and an iron base with two feet. There's a little rust on the shadow side. The look comes
from the concept art's engine room, but it's simplified so it reads at 48 px. The base sits on the bottom row, so it
stands on the deck.

## Aseprite AI Artist
- **Time:** about 5 minutes of drawing once it was connected, plus about 5 minutes getting it connected (computer clock).
- **Tries:** 1 drawing, with 2 fix-up passes (repaint the glow, deepen the shadow and close an outline gap).
- **Easy:**
  - It draws straight into the open Aseprite window, so you can watch it.
  - It has real drawing tools: shapes, lines, flood fill, and an "outline this layer" button.
  - It has colour-ramp help and a checker that found a gap in the outline.
  - It saves a normal `.aseprite` file with named layers, and exports PNGs at any size itself.
- **Awkward:**
  - Connecting was fiddly. The app's tool link had failed before Aseprite's add-on had connected, and the app won't
    retry for 15 minutes. The add-on only connected after I brought the Aseprite window to the front. To avoid waiting,
    I ran the same Aseprite AI Artist tool server myself from a small script. They're the same tools, just reached
    another way.
  - Aseprite was already open. I did **not** start it headless.
- **Did badly:**
  - The colour-ramp maker gave the dark iron a pink tint and made its darkest step pure black. I swapped in neutral greys
    by hand.
  - The colour lock quietly turned one fire colour into brass, so the first glow looked like a pale window. I repainted it.
  - The checker still flags one dark pixel on the outline (lower right) and the door handle's highlight. Both were left
    on purpose.

## OpenPixel
- **Time:** about 3 minutes from sketch to finished file (computer clock).
- **Tries:** 2 (revision 1, then revision 2 with an iron rim on the gauge and a smaller shine).
- **Easy:**
  - The file format is plain and simple (one colour per pixel, per layer).
  - Its checker confirms the file is valid.
  - Its before-and-after window (side by side, overlay and pixel differences) is nice for reviewing revisions.
- **Awkward:**
  - It has no drawing tools beyond setting one pixel at a time. To make a 48 × 48 picture, I wrote a script that fills in
    every pixel and writes the file. In practice, OpenPixel is a file format plus a checker and a viewer, not a drawing tool.
  - It only renders SVG, not PNG. I made the PNGs straight from its file's pixels with a small Python script.
    `make_boiler.js` is the script that writes the OpenPixel file (`node make_boiler.js boiler.json`).
  - Its guide asks you to make and approve an SVG sketch before drawing. That's useful for a new design, but it's an extra
    step for a simple prop.
- **Did badly:**
  - There's no outline helper, palette help or pixel-art checker, so every quality check was on me.
  - The rounded shading came from my script's maths, not the tool. It reads as rounder, but a bit busier.

## Which I'd recommend for the ship's pieces: Aseprite AI Artist
- It makes real `.aseprite` files with named layers. Steve, or any pixel artist, can open them and fix them by hand.
- It also handles the jobs the ship will need next: animation frames and tags, sprite sheets for Godot, and palettes
  shared across pieces.
- It sees and checks its own work: a preview, a pixel-exact grid, and a checker for broken outlines and stray pixels.
- OpenPixel's results depend entirely on whatever script feeds it, and it leaves no file an artist would want to edit.

The catch with Aseprite AI Artist: Aseprite must be open, and the link needs to be up before the session starts.
Bring the Aseprite window to the front once if it hasn't connected.

Honestly, the two boilers look alike because in both cases I placed the shapes and colours. Neither tool draws from a
description the way PixelLab does. The difference is in the workflow and the files you end up with, not in how good the
art can be.

## Not done or not checked
- Neither boiler has been tried in the game or the Godot preview, next to the ship or the player.
- No animation (for example, a flickering glow) was made. The glow layer is ready for it.
- Aseprite AI Artist was driven through my own script, not the app's built-in tool link, because the app wouldn't retry
  the link for 15 minutes.
