# Effects at a glance

One line per effect: what the player sees, then the main options taken from each file's `Options` type.
Every effect also takes `seed` (same seed, same animation). Options in the last group of a line are
hooks the effect calls on the game (screen shake, flash and so on), not settings.

Options that turn up in many effects:

- `x`, `y`: where the effect happens. `actor`: the character it wraps or follows (its feet and outline).
- `area`: the rectangle a weather-style effect fills. `ground`: the floor height, a number or a function of x.
- `size`, `density`: overall scale and how much of it there is.
- `ramp`, `colors`, `palette`: the colour set, so one recipe can be re-tinted.
- Hooks: `shake`, `flash`, `ripple`, `darken`, `kick`, `cue`, `lens`.

| Effect | What it looks like | Main options |
| --- | --- | --- |
| black-hole | A dark sphere with a bent ring of light round it that drags in and swallows what is nearby. | `x`, `y`, `radius`, `life`, `tilt`, `pull`, `ground`, `groundColor`, `sample`; hooks `shake`, `flash`, `darken`, `ripple`, `lens` |
| blood | A spray from a hit: strands, mist and droplets that land and leave stains which dry out. | `x`, `y`, `angle`, `amount`, `size`, `ramp`, `stainLife`, `ground`, `actor`; hooks `shake`, `cue` |
| bubbles | Underwater bubbles rising from vents on the floor up to a shimmering surface, with light patterns and drifting specks. | `area`, `ground`, `vents`, `density`, `surface`, `caustics`, `tint`, `specks`, `colors` |
| embers | Sparks, glowing cinders and flakes of ash rising off a fire below, with a heat glow along the bottom. | `area`, `density`, `heat` |
| energy | Four kinds: a gathering charge, a beam, a plasma orb, or a fired bolt. | `kind` (charge, beam, orb, bolt), `actor`, `x`, `y`, `to`, `colors`, `charge`, `hold`, `width`, `radius`, `every`, `speed`, `ground`; hooks `shake`, `kick`, `flash`, `ripple` |
| explosion | A blast that rips up the ground: fireball, thrown earth and chunks, a scorch mark and a shockwave. | `x`, `y`, `size`, `ground`, `surface`, `fire`, `earth`, `chunks`, `scorch`, `shockwave`; hooks `shake`, `ripple` |
| falling-leaves | Leaves swinging down and gathering as litter on the ground. | `area`, `ground`, `leaves`, `colors`, `drift`, `litter` |
| fire | Flames licking up the outline of whatever is burning, with smoke above. | `actor` or `box`, `size`, `ramp`, `wind`, `duration` |
| fireflies | Fireflies drifting and blinking over swaying grass. | `area`, `ground`, `density`, `close`, `grass` |
| fog | Low fog drifting sideways in layers, passing in front of characters. | `area`, `density`, `colors`, `wind`, `layers` |
| heal | Green crosses, or blue mana drops with a spiral and bubbles, rising round the character while a bright band sweeps up their body. | `kind` (heal, mana), `x`, `y`, `actor`, `palette`, `count` |
| holy-light | A golden pillar of light slamming down from the sky, or a quick smite when the hold is short. | `x`, `y`, `ground`, `hold`, `width`, `colors`; hooks `shake`, `flash`, `ripple`, `darken` |
| ice | Five kinds: a row of spikes, a frost ring bursting outward, growing crystals, a block that shatters, or a character frozen solid. | `kind` (spikes, nova, crystals, shatter, freeze), `x`, `ground`, `actor`, `size`, `palette`, `dir`, `count`, `spacing`, `reach`, `charge`, `hold`, `end` (melt, shatter), `angle`, `crack`; hooks `shake`, `flash`, `ripple`, `cue` |
| impact | A bullet hit or a ricochet: sparks, shards, chips and a puff of dust off the surface. | `kind` (hit, ricochet), `x`, `y`, `angle`, `normal`, `size`, `ramp`, `surface`, `ground`; hook `shake` |
| lightning | A forked bolt from the sky, a ground impact, arcs chaining between points, or crackle over a character. | `kind` (strike, impact, arc, crackle), `x`, `y`, `ground`, `colors`, `top`, `strokes`, `clouds`, `size`, `sparks`, `actor`, `from`, `to`, `duration`, `radius`; hooks `shake`, `flash`, `ripple`, `darken`, `cue` |
| movement | A dash that leaves afterimages, or a blink where the character comes apart in light and reappears. | `kind` (dash, blink), `actor`, `x`, `y`, `facing`, `distance`, `time`, `to`, `colors`, `groundColor`, `ground`; hooks `shake`, `flash`, `ripple`, `cue` |
| muzzle-flash | A gun flash with hot sparks, smoke off the barrel and a casing tumbling to the ground. | `x`, `y`, `angle`, `size`, `sparks`, `casing`, `smoke`, `actor`, `ground`; hook `kick` |
| pickup | A gem, coin or orb that waits, then is pulled to the character or pops, with sparkles homing in. | `x`, `y`, `item` (gem, orb, coin, or a sprite), `palette`, `actor`, `magnet`, `wait`, `ground`; hook `shake` |
| poison | Three kinds: a toxic cloud, a bubbling puddle on the ground, or a sickly aura on a poisoned character. | `kind` (cloud, puddle, aura), `x`, `ground`, `from`, `actor`, `size`, `colors`; hook `shake` |
| power-up | A buff aura that grips the character's own outline. | `actor`, `x`, `y`, `palette`, `size`; hooks `shake`, `flash` |
| rain | Slanted rain with splashes and ripples where it lands, and mist. | `area`, `ground`, `density`, `slant` |
| shield | A dome of hexagon cells that forms, flares where it is hit, and breaks. | `actor`, `x`, `y`, `radius`, `hold`, `colors`, `hits`, `ground`; hook `shake` |
| slash | A blade's arc drawn as light, white-hot at the leading edge and fading along its tail, with sparks. | `x`, `y`, `size`, `radius`, `squash`, `tilt`, `from`, `to`, `width`, `facing`, `sweep`, `hold`, `trail`, `sparks`, `ramp`, `sparkRamp`, `ground`; hook `shake` |
| snow | Snow falling on a shifting breeze and settling into a drift. | `area`, `ground`, `density`, `wind`, `drift` |
| sparkle | A large four-point glint that pops and pulses, with smaller warm and icy glints twinkling round it. | `x`, `y`, `size`, `warm`, `cool`, `flares` |

Poison and sparkle were the two asked for first. Poison defaults to the `cloud` kind, which starts from
`from` or from the actor's hand. Sparkle needs only a position and runs for about two and a half seconds.
