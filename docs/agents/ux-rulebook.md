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
