# Controller layout: walking, building and the helm

> **Out of date (2026-11-30).** This is from the old Unreal first-person game, kept as a record. GASP is now a Godot
> side-view game: follow [Steve's Godot direction](../direction/2026-11-30-godot-direction.md) and the newest notes in
> `docs/direction/`.

UX spec, 2026-11-25, draft for Steve's review. Gamepad only; Steam Deck first. The HUD is in `hud-spec.md`.

The bindings below were read from `Source/Gasp/Private/Play/Player/GaspPlayerInput.cpp` and
`GaspPlayerCharacter.cpp` on `main` at 14b2971. They match `docs/agents/dev.md`. One change is proposed: hold View
to see the controls in the game. Everything else stays as built.

## Frames

| Frame | Mode |
|---|---|
| `frames/controls-walk.png` | On foot |
| `frames/controls-build.png` | Build tool out |
| `frames/controls-helm.png` | Seated at the helm |

Each page is 1280×800 on a plain `#16181C` background: a title (Roboto Bold 26 at x 16, y 16), a one-line subtitle
(Roboto Medium 16, `#B9B3A7`, at x 16, y 59), a drawing of a Deck-shaped controller 600 wide centred on x = 640 (its
screen shows the mode's own capture), callouts on both sides, and notes in a plate along the bottom. Bound controls
are drawn lighter (`#3A3F48` with `#C9C4B8` edges) than unbound ones (`#23262C`). The new View binding is in amber.
Left callouts are right-aligned text ending 12 px before a glyph that ends at x 316; right callouts start with a glyph
at x 964 and text 12 px after it. Leader lines (1.5 px, `#8A8F98`, amber for new) run from the callout to the control;
face buttons have no leader, because the callout's own glyph names the button. These pages are for the docs and for
an in-game controls screen later; the in-game card while seated is element 10 of `hud-spec.md`.

## On foot

| Control | Action | Code |
|---|---|---|
| Left stick | Move | `IA_Move` |
| Right stick | Look around | `IA_Look` |
| A | Jump | `IA_Jump` |
| B | Crouch | `IA_Crouch` |
| X | Use what you're looking at: a valve first, then an oxygen canister, then the helm seat | `IA_Use` |
| Y (hold) | Open the build wheel; let go to take the piece | `IA_BuildWheel` |
| **View (hold)** | **New: show the controls for the current mode** | proposed |
| Menu | Not used yet; pause later | |
| Trackpads, L4, L5, R4, R5 | Not used | |

## Building (build tool out)

Everything on foot still works, plus:

| Control | Action | Code |
|---|---|---|
| RT | Place the piece | `IA_BuildPlace` |
| LT | Remove the piece you're looking at | `IA_BuildRemove` |
| LB / RB | Turn the piece left or right by 90° | `IA_BuildRotateLeft`, `IA_BuildRotateRight` |
| Y (hold) | Open the wheel; the right stick picks a piece instead of looking; let go of Y to take it | `IA_BuildWheel` |
| X | Open or close the valve under the crosshair | `IA_Use` |
| D-pad down | Put the build tool away | `IA_BuildPutAway` |

## At the helm (seated, outside camera)

| Control | Action | Code |
|---|---|---|
| D-pad up / down | Turn the reactor up or down | `IA_HelmReactor` |
| RT (analogue) | Burn; the harder you pull, the harder it burns | `IA_HelmBurner` |
| LT (analogue) | Open the vent; the harder you pull, the wider | `IA_HelmVent` |
| LB (hold) | Dump ballast while held | `IA_HelmBallast` |
| Y | Turn altitude hold on or off | `IA_HelmHold` |
| X | Switch the hold mode (normal, economy) | `IA_HelmMode` |
| Left stick up / down | Raise or lower the hold target | `IA_HelmTarget` |
| Right stick | Look around the rig | `IA_Look` |
| RB | Zoom the camera | `IA_HelmZoom` |
| B | Stand up | `IA_HelmStand` |
| **View (hold)** | **New: show the helm control card** | proposed |

Touching the reactor, burner or vent takes that one control back from altitude hold until you let go (the hold's
`SetHeld` in `Sim/GaspAltitudeHold.h`); the helm panel shows it as "you" instead of "auto".

## Proposed change, with reasons

1. **View (hold) shows the controls for the current mode.** Today the helm draws a 776 px hint line all the time and
   the build tool draws its keys in its hint. The new HUD keeps a short legend under the build hint, and shows the
   helm card for 10 s after sitting down (`hud-spec.md` element 10). A player who forgets needs a way back to them
   without a menu, and View is free in every mode. It is a new Enhanced Input action mapped to
   `Gamepad_Special_Left` in both mapping contexts.

Checked and left alone:
- **Ballast on LB** already dumps only while held, so a tap can't empty the ballast. No hold-to-confirm needed.
- **B** crouches on foot and stands up at the helm. Both mean "get lower or get out", so they don't clash.
- **X** has three uses on foot (valve, canister, helm), in that order. The prompt always says which one will happen.
- **D-pad down** puts the build tool away. B would be more usual for "back", but B is crouch while building.

## Button names

The frames use the names in the code and today's hints: A, B, X, Y, LB, RB, LT, RT, View, Menu. On a Steam Deck the
bumpers and triggers are printed L1, R1, L2, R2. Before the demo, prompts should use Steam Input's glyphs for the pad
that's connected; that is one of Steve's choices in `hud-spec.md`.

## Measurement tables

<!-- tables:begin (generated by docs/ux/frames/src/build-frames.mjs; do not edit by hand) -->

#### Frame `controls-walk.png` (1280×800, over the `deck` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| notes | 16 | 689 | 1248 | 101 | #FFFFFF 5%, radius 6 | bottom, full width less 16 px sides | ok |  |  () ok |
| controller | 340 | 196 | 600 | 314 | #2B2F36 | drawing: body #2B2F36, edge #4A505A; bound controls #3A3F48 with #C9C4B8 edges, unbound #23262C; screen 320 x 200 at (480, 262) shows the deck capture | | | |
| view.glyph | 290 | 232.5 | 26 | 26 | #2A2D33 | glyph: view; edge #FFFFFF at 55% 1.5 px | | | |
| lstick.glyph | 290 | 296.5 | 26 | 26 | #2A2D33 | glyph: stick L; edge #FFFFFF at 55% 1.5 px | | | |
| y.glyph | 964 | 168.5 | 26 | 26 | #2A2D33 | glyph: face Y; edge #FFFFFF at 55% 1.5 px | | | |
| x.glyph | 964 | 232.5 | 26 | 26 | #2A2D33 | glyph: face X; edge #FFFFFF at 55% 1.5 px | | | |
| b.glyph | 964 | 296.5 | 26 | 26 | #2A2D33 | glyph: face B; edge #FFFFFF at 55% 1.5 px | | | |
| a.glyph | 964 | 360.5 | 26 | 26 | #2A2D33 | glyph: face A; edge #FFFFFF at 55% 1.5 px | | | |
| rstick.glyph | 964 | 424.5 | 26 | 26 | #2A2D33 | glyph: stick R; edge #FFFFFF at 55% 1.5 px | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | Controls on foot | = | Roboto Bold | 26 (19.5) | #F2EEE4 | 16, 16, 189 × 31 | 188.6 | 188.6 | 0.4 |  | 12 (subtitle) | 15.3 / 15.3 / 15.3 | ok |
| subtitle | Walking the deck, using things and opening the build wheel. | = | Roboto Medium | 16 (12) | #B9B3A7 | 16, 59, 426 × 19 | 425.8 | 425.8 | 0.2 |  | 12 (title) | 8.5 / 8.5 / 8.5 | ok |
| view.label | Hold to see the controls | = | Roboto Medium | 16 (12) | #F5B841 | 16, 236, 262 × 19 | 170.5 | 170.5 | 91.5 |  | 45 (lstick.label) | 10 / 10 / 10 | ok |
| lstick.glyph.letter | L | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 290, 301, 26 × 17 | 7.8 | 7.8 | 18.2 | icon | 12 (lstick.label) | 11.9 / 11.9 / 11.9 | ok |
| lstick.label | Move | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 300, 262 × 19 | 39.4 | 39.4 | 222.6 |  | 12 (lstick.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| y.glyph.letter | Y | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 173, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (y.label) | 11.9 / 11.9 / 11.9 | ok |
| y.label | Hold to open the build wheel | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 172, 262 × 19 | 203.2 | 203.2 | 58.8 |  | 12 (y.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| x.glyph.letter | X | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 237, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (x.label) | 11.9 / 11.9 / 11.9 | ok |
| x.label | Use what you’re looking at | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 236, 262 × 19 | 187.9 | 187.9 | 74.1 |  | 12 (x.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| b.glyph.letter | B | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 301, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (b.label) | 11.9 / 11.9 / 11.9 | ok |
| b.label | Crouch | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 300, 262 × 19 | 51 | 51 | 211 |  | 12 (b.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| a.glyph.letter | A | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 365, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (a.label) | 11.9 / 11.9 / 11.9 | ok |
| a.label | Jump | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 364, 262 × 19 | 40.7 | 40.7 | 221.3 |  | 12 (a.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| rstick.glyph.letter | R | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 429, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (rstick.label) | 11.9 / 11.9 / 11.9 | ok |
| rstick.label | Look around | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 428, 262 × 19 | 89.1 | 89.1 | 172.9 |  | 12 (rstick.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| note.1 | X uses whatever is under the crosshair: a valve first, then an oxygen canister, then the helm seat. | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 699, 1216 × 19 | 687.4 | 687.4 | 528.6 | 16/16/10/72 | 12 (note.2) | 7.5 / 7.5 / 7.5 | ok |
| note.2 | Hold View (new, in amber) to see this page in the game. Everything else matches today’s build. | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 1216 × 19 | 671.9 | 671.9 | 544.1 | 16/16/41/41 | 12 (note.1) | 7.5 / 7.5 / 7.5 | ok |
| note.3 | The trackpads, back grip buttons and Menu aren’t used yet. Menu will pause the game later. | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 1216 × 19 | 651.9 | 651.9 | 564.1 | 16/16/72/10 | 12 (note.2) | 7.5 / 7.5 / 7.5 | ok |

#### Frame `controls-build.png` (1280×800, over the `deck` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| notes | 16 | 720 | 1248 | 70 | #FFFFFF 5%, radius 6 | bottom, full width less 16 px sides | ok |  |  () ok |
| controller | 340 | 196 | 600 | 314 | #2B2F36 | drawing: body #2B2F36, edge #4A505A; bound controls #3A3F48 with #C9C4B8 edges, unbound #23262C; screen 320 x 200 at (480, 262) shows the deck capture | | | |
| lt.glyph | 278 | 156.5 | 38 | 26 | #2A2D33 | glyph: shoulder LT; edge #FFFFFF at 55% 1.5 px | | | |
| lb.glyph | 278 | 200.5 | 38 | 26 | #2A2D33 | glyph: shoulder LB; edge #FFFFFF at 55% 1.5 px | | | |
| view.glyph | 290 | 244.5 | 26 | 26 | #2A2D33 | glyph: view; edge #FFFFFF at 55% 1.5 px | | | |
| lstick.glyph | 290 | 296.5 | 26 | 26 | #2A2D33 | glyph: stick L; edge #FFFFFF at 55% 1.5 px | | | |
| ddown.glyph | 290 | 400.5 | 26 | 26 | #2A2D33 | glyph: dpad; edge #FFFFFF at 55% 1.5 px | | | |
| rt.glyph | 964 | 156.5 | 38 | 26 | #2A2D33 | glyph: shoulder RT; edge #FFFFFF at 55% 1.5 px | | | |
| rb.glyph | 964 | 200.5 | 38 | 26 | #2A2D33 | glyph: shoulder RB; edge #FFFFFF at 55% 1.5 px | | | |
| y.glyph | 964 | 244.5 | 26 | 26 | #2A2D33 | glyph: face Y; edge #FFFFFF at 55% 1.5 px | | | |
| x.glyph | 964 | 288.5 | 26 | 26 | #2A2D33 | glyph: face X; edge #FFFFFF at 55% 1.5 px | | | |
| b.glyph | 964 | 332.5 | 26 | 26 | #2A2D33 | glyph: face B; edge #FFFFFF at 55% 1.5 px | | | |
| a.glyph | 964 | 376.5 | 26 | 26 | #2A2D33 | glyph: face A; edge #FFFFFF at 55% 1.5 px | | | |
| rstick.glyph | 964 | 420.5 | 26 | 26 | #2A2D33 | glyph: stick R; edge #FFFFFF at 55% 1.5 px | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | Controls while building | = | Roboto Bold | 26 (19.5) | #F2EEE4 | 16, 16, 268 × 31 | 267.3 | 267.3 | 0.7 |  | 12 (subtitle) | 15.3 / 15.3 / 15.3 | ok |
| subtitle | With the build tool out: place, remove and turn pieces. | = | Roboto Medium | 16 (12) | #B9B3A7 | 16, 59, 384 × 19 | 383.4 | 383.4 | 0.6 |  | 12 (title) | 8.5 / 8.5 / 8.5 | ok |
| lt.glyph.letter | LT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 278, 161, 38 × 17 | 14.4 | 14.4 | 23.6 | icon | 12 (lt.label) | 11.9 / 11.9 / 11.9 | ok |
| lt.label | Remove the piece you’re looking at | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 160, 250 × 19 | 249.1 | 249.1 | 0.9 |  | 12 (lt.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| lb.glyph.letter | LB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 278, 205, 38 × 17 | 16.7 | 16.7 | 21.3 | icon | 12 (lb.label) | 11.9 / 11.9 / 11.9 | ok |
| lb.label | Turn the piece left | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 204, 250 × 19 | 129.7 | 129.7 | 120.3 |  | 12 (lb.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| view.label | Hold to see the controls | = | Roboto Medium | 16 (12) | #F5B841 | 16, 248, 262 × 19 | 170.5 | 170.5 | 91.5 |  | 25 (lb.label) | 10 / 10 / 10 | ok |
| lstick.glyph.letter | L | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 290, 301, 26 × 17 | 7.8 | 7.8 | 18.2 | icon | 12 (lstick.label) | 11.9 / 11.9 / 11.9 | ok |
| lstick.label | Move | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 300, 262 × 19 | 39.4 | 39.4 | 222.6 |  | 12 (lstick.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| ddown.label | Put the build tool away | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 404, 262 × 19 | 162.5 | 162.5 | 99.5 |  | 85 (lstick.label) | 15.3 / 15.3 / 15.3 | ok |
| rt.glyph.letter | RT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 161, 38 × 17 | 16.6 | 16.6 | 21.4 | icon | 12 (rt.label) | 11.9 / 11.9 / 11.9 | ok |
| rt.label | Place the piece | = | Roboto Medium | 16 (12) | #F2EEE4 | 1014, 160, 250 × 19 | 109.3 | 109.3 | 140.7 |  | 12 (rt.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| rb.glyph.letter | RB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 205, 38 × 17 | 17.8 | 17.8 | 20.2 | icon | 12 (rb.label) | 11.9 / 11.9 / 11.9 | ok |
| rb.label | Turn the piece right | = | Roboto Medium | 16 (12) | #F2EEE4 | 1014, 204, 250 × 19 | 139 | 139 | 111 |  | 12 (rb.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| y.glyph.letter | Y | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 249, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (y.label) | 11.9 / 11.9 / 11.9 | ok |
| y.label | Hold for the wheel, let go to pick | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 248, 262 × 19 | 230.4 | 230.4 | 31.6 |  | 12 (y.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| x.glyph.letter | X | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 293, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (x.label) | 11.9 / 11.9 / 11.9 | ok |
| x.label | Open or close a valve | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 292, 262 × 19 | 152.2 | 152.2 | 109.8 |  | 12 (x.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| b.glyph.letter | B | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 337, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (b.label) | 11.9 / 11.9 / 11.9 | ok |
| b.label | Crouch | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 336, 262 × 19 | 51 | 51 | 211 |  | 12 (b.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| a.glyph.letter | A | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 381, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (a.label) | 11.9 / 11.9 / 11.9 | ok |
| a.label | Jump | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 380, 262 × 19 | 40.7 | 40.7 | 221.3 |  | 12 (a.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| rstick.glyph.letter | R | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 425, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (rstick.label) | 11.9 / 11.9 / 11.9 | ok |
| rstick.label | Look, or pick on the wheel | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 424, 262 × 19 | 186 | 186 | 76 |  | 12 (rstick.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| note.1 | While Y is held the right stick picks a piece instead of looking. Letting go of Y takes that piece. | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 1216 × 19 | 671.4 | 671.4 | 544.6 | 16/16/10/41 | 12 (note.2) | 7.5 / 7.5 / 7.5 | ok |
| note.2 | Hold View (new, in amber) to see this page in the game. Everything else matches today’s build. | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 1216 × 19 | 671.9 | 671.9 | 544.1 | 16/16/41/10 | 12 (note.1) | 7.5 / 7.5 / 7.5 | ok |

#### Frame `controls-helm.png` (1280×800, over the `sky` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| notes | 16 | 720 | 1248 | 70 | #FFFFFF 5%, radius 6 | bottom, full width less 16 px sides | ok |  |  () ok |
| controller | 340 | 196 | 600 | 314 | #2B2F36 | drawing: body #2B2F36, edge #4A505A; bound controls #3A3F48 with #C9C4B8 edges, unbound #23262C; screen 320 x 200 at (480, 262) shows the sky capture | | | |
| lt.glyph | 278 | 156.5 | 38 | 26 | #2A2D33 | glyph: shoulder LT; edge #FFFFFF at 55% 1.5 px | | | |
| lb.glyph | 278 | 200.5 | 38 | 26 | #2A2D33 | glyph: shoulder LB; edge #FFFFFF at 55% 1.5 px | | | |
| view.glyph | 290 | 244.5 | 26 | 26 | #2A2D33 | glyph: view; edge #FFFFFF at 55% 1.5 px | | | |
| lstick.glyph | 290 | 296.5 | 26 | 26 | #2A2D33 | glyph: stick L; edge #FFFFFF at 55% 1.5 px | | | |
| dpad.glyph | 290 | 368.5 | 26 | 26 | #2A2D33 | glyph: dpad; edge #FFFFFF at 55% 1.5 px | | | |
| rt.glyph | 964 | 156.5 | 38 | 26 | #2A2D33 | glyph: shoulder RT; edge #FFFFFF at 55% 1.5 px | | | |
| rb.glyph | 964 | 200.5 | 38 | 26 | #2A2D33 | glyph: shoulder RB; edge #FFFFFF at 55% 1.5 px | | | |
| y.glyph | 964 | 244.5 | 26 | 26 | #2A2D33 | glyph: face Y; edge #FFFFFF at 55% 1.5 px | | | |
| x.glyph | 964 | 288.5 | 26 | 26 | #2A2D33 | glyph: face X; edge #FFFFFF at 55% 1.5 px | | | |
| b.glyph | 964 | 332.5 | 26 | 26 | #2A2D33 | glyph: face B; edge #FFFFFF at 55% 1.5 px | | | |
| rstick.glyph | 964 | 400.5 | 26 | 26 | #2A2D33 | glyph: stick R; edge #FFFFFF at 55% 1.5 px | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| title | Controls at the helm | = | Roboto Bold | 26 (19.5) | #F2EEE4 | 16, 16, 237 × 31 | 236.4 | 236.4 | 0.6 |  | 12 (subtitle) | 15.3 / 15.3 / 15.3 | ok |
| subtitle | Seated, with the camera outside the rig. | = | Roboto Medium | 16 (12) | #B9B3A7 | 16, 59, 284 × 19 | 283.1 | 283.1 | 0.9 |  | 12 (title) | 8.5 / 8.5 / 8.5 | ok |
| lt.glyph.letter | LT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 278, 161, 38 × 17 | 14.4 | 14.4 | 23.6 | icon | 12 (lt.label) | 11.9 / 11.9 / 11.9 | ok |
| lt.label | Open the vent, more as you pull | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 160, 250 × 19 | 224.1 | 224.1 | 25.9 |  | 12 (lt.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| lb.glyph.letter | LB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 278, 205, 38 × 17 | 16.7 | 16.7 | 21.3 | icon | 12 (lb.label) | 11.9 / 11.9 / 11.9 | ok |
| lb.label | Dump ballast while held | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 204, 250 × 19 | 170.4 | 170.4 | 79.6 |  | 12 (lb.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| view.label | Hold to see the controls | = | Roboto Medium | 16 (12) | #F5B841 | 16, 248, 262 × 19 | 170.5 | 170.5 | 91.5 |  | 25 (lb.label) | 10 / 10 / 10 | ok |
| lstick.glyph.letter | L | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 290, 301, 26 × 17 | 7.8 | 7.8 | 18.2 | icon | 12 (lstick.label) | 11.9 / 11.9 / 11.9 | ok |
| lstick.label | Raise or lower the hold target | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 300, 262 × 19 | 209.9 | 209.9 | 52.1 |  | 12 (lstick.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| dpad.label | Turn the reactor up or down | = | Roboto Medium | 16 (12) | #F2EEE4 | 16, 372, 262 × 19 | 197.8 | 197.8 | 64.2 |  | 53 (lstick.label) | 15.3 / 15.3 / 15.3 | ok |
| rt.glyph.letter | RT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 161, 38 × 17 | 16.6 | 16.6 | 21.4 | icon | 12 (rt.label) | 11.9 / 11.9 / 11.9 | ok |
| rt.label | Burn, harder as you pull | = | Roboto Medium | 16 (12) | #F2EEE4 | 1014, 160, 250 × 19 | 167.9 | 167.9 | 82.1 |  | 12 (rt.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| rb.glyph.letter | RB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 205, 38 × 17 | 17.8 | 17.8 | 20.2 | icon | 12 (rb.label) | 11.9 / 11.9 / 11.9 | ok |
| rb.label | Zoom the camera | = | Roboto Medium | 16 (12) | #F2EEE4 | 1014, 204, 250 × 19 | 126 | 126 | 124 |  | 12 (rb.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| y.glyph.letter | Y | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 249, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (y.label) | 11.9 / 11.9 / 11.9 | ok |
| y.label | Turn altitude hold on or off | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 248, 262 × 19 | 190.8 | 190.8 | 71.2 |  | 12 (y.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| x.glyph.letter | X | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 293, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (x.label) | 11.9 / 11.9 / 11.9 | ok |
| x.label | Switch the hold mode | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 292, 262 × 19 | 154.7 | 154.7 | 107.3 |  | 12 (x.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| b.glyph.letter | B | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 337, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (b.label) | 11.9 / 11.9 / 11.9 | ok |
| b.label | Stand up | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 336, 262 × 19 | 63.5 | 63.5 | 198.5 |  | 12 (b.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| rstick.glyph.letter | R | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 964, 405, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (rstick.label) | 11.9 / 11.9 / 11.9 | ok |
| rstick.label | Look around the rig | = | Roboto Medium | 16 (12) | #F2EEE4 | 1002, 404, 262 × 19 | 138.7 | 138.7 | 123.3 |  | 12 (rstick.glyph.letter) | 15.3 / 15.3 / 15.3 | ok |
| note.1 | Touching the reactor, burner or vent takes that one control back from altitude hold until you let go. | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 1216 × 19 | 696.1 | 696.1 | 519.9 | 16/16/10/41 | 12 (note.2) | 7.5 / 7.5 / 7.5 | ok |
| note.2 | Hold View (new, in amber) to see this page in the game. Everything else matches today’s build. | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 1216 × 19 | 671.9 | 671.9 | 544.1 | 16/16/41/10 | 12 (note.1) | 7.5 / 7.5 / 7.5 | ok |

<!-- tables:end -->
