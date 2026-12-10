# UX rulebook

Read with `team-rulebook.md`. Entry format: the rule; **Why**; **How to apply**; **Source**.

### Mocks are finished work
- **Why:** on Square One, whatever was simple in a mock shipped simple.
- **How to apply:** no placeholders, stand-ins or clip art in a frame. If code can't draw it, write Steve a precise
  image prompt.
- **Source:** Square One lessons, 2026-11.

### Text fits its shape, measured
- **Why:** a Square One spec claimed 16 px clear around a word; it had 2.
- **How to apply:** at least 16 px clear at the sides, 10 px top and bottom, and 12 px between pieces of text,
  measured from the frame, at 1280×800. If it doesn't fit, cut words; never shrink the padding. Don't trust a spec's
  own fit claims, including your own: measure.
- **Source:** Square One lessons, 2026-11.

### Warn before anything that can't be undone, and say what comes back
- **Why:** building a ship from plans scraps the current one, and a player who doesn't see that has lost a ship by
  accident (the 2026-12-10 progression plan).
- **How to apply:** the screen says what will be lost and what is kept or returned, in plain words, before the confirm
  button, and Cancel leaves everything as it was.
- **Source:** PM, 2026-12-10.

### Specs carry exact numbers from the frame
- **Why:** Dev builds from numbers and doesn't redraw.
- **How to apply:** every rect, size, font and colour in the spec comes from the frame's script or file.
- **Source:** Square One lessons, 2026-11.

### Check against the shipped build and the centre line
- **Why:** Square One's console v2 matched UX's frames perfectly and both were 12 px off centre.
- **How to apply:** compare every layout change with the last build Steve saw, side by side, and check centred things
  against x = 640.
- **Source:** Square One lessons, 2026-11.

### Direct manipulation over menus
- **Why:** Steve rejected popups listing choices more than once on Square One.
- **How to apply:** act on the thing itself; radial wheels for building; no tab bars, no nested sub-menus.
- **Source:** Square One lessons, 2026-11; GASP brief, 2026-11-24.

### Check id conventions with other agents' data
- **Why:** Square One's map data counted from 1 and the game counted from 0.
- **How to apply:** agree id bases with the Dev before handing over data.
- **Source:** Square One lessons, 2026-11.

### The frame script measures its own frames
- **Why:** a spec whose tables are typed by hand drifts from its pictures.
- **How to apply:** `node docs/ux/frames/src/build-frames.mjs` draws every frame, measures it and rewrites the spec's
  tables. Re-run it after any change and commit the frames and tables together.
- **Source:** UX, 2026-11-25, F12.

### Size each text box for the longest string it can ever show
- **Why:** values such as "-2,441.3 m" and every warning sentence must fit at their worst, not their typical length.
- **How to apply:** keep a list of every player sentence and value at its longest, measured against its space.
- **Source:** UX, 2026-11-25, F12.

### Draw over clean captures, and set the HUD scale for 800 px
- **Why:** the `build`, `helm` and `vitals` captures have debug text baked in, and Unreal's default UI scaling would
  shrink this HUD to about 0.74 at 1280×800.
- **How to apply:** ask for captures with the debug text off, and the spec sets the DPI curve so 800 px high is 1.0.
- **Source:** UX, 2026-11-25, F12.
