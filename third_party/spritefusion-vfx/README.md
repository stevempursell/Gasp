# Sprite Fusion pixel-art VFX (reference copies)

Source: https://www.spritefusion.com/pixel-art-vfx — MIT License, Copyright (c) 2026 Hugo Duprez.
These TypeScript files are the original recipes, kept for reference. The game does not run them.
Ports for Godot live in `prototypes/playable-ship/effects/` and carry the same notice.

Every file keeps its three-line header (Sprite Fusion credit, MIT License, copyright) exactly as published.
[EFFECTS.md](EFFECTS.md) says what each effect looks like and lists its main options.

## Effects (25, the full catalogue as of 2026-12-09)

| Effect | File | Category | Added |
| --- | --- | --- | --- |
| Black hole | `black-hole/black-hole.ts` | Magic | 2026-12-09 |
| Blood | `blood/blood.ts` | Combat | 2026-12-09 |
| Bubbles | `bubbles/bubbles.ts` | Environment | 2026-12-09 |
| Embers | `embers/embers.ts` | Environment | earlier |
| Energy | `energy/energy.ts` | Magic | 2026-12-09 |
| Explosion | `explosion/explosion.ts` | Combat | 2026-12-09 |
| Falling leaves | `falling-leaves/falling-leaves.ts` | Environment | 2026-12-09 |
| Fire | `fire/fire.ts` | Elements | earlier |
| Fireflies | `fireflies/fireflies.ts` | Environment | 2026-12-09 |
| Fog | `fog/fog.ts` | Environment | 2026-12-09 |
| Heal | `heal/heal.ts` | Magic | 2026-12-09 |
| Holy light | `holy-light/holy-light.ts` | Magic | 2026-12-09 |
| Ice | `ice/ice.ts` | Elements | 2026-12-09 |
| Impact | `impact/impact.ts` | Combat | 2026-12-09 |
| Lightning | `lightning/lightning.ts` | Elements | earlier |
| Movement | `movement/movement.ts` | Feedback | 2026-12-09 |
| Muzzle flash | `muzzle-flash/muzzle-flash.ts` | Combat | 2026-12-09 |
| Pickup | `pickup/pickup.ts` | Feedback | earlier |
| Poison | `poison/poison.ts` | Elements | 2026-12-09 |
| Power-up | `power-up/power-up.ts` | Feedback | 2026-12-09 |
| Rain | `rain/rain.ts` | Environment | earlier |
| Shield | `shield/shield.ts` | Magic | earlier |
| Slash | `slash/slash.ts` | Combat | 2026-12-09 |
| Snow | `snow/snow.ts` | Environment | 2026-12-09 |
| Sparkle | `sparkle/sparkle.ts` | Feedback | 2026-12-09 |

The Category column is a best guess from what each effect does. The site sorts them into the same five
groups, but its per-effect grouping was not read when these were saved.

## Where the files came from

The 19 added on 2026-12-09 are the unmodified `<name>.ts` from the site's public per-effect download,
`https://www.spritefusion.com/downloads/pixel-art-vfx/<name>.zip`. Each ZIP holds that one file.
The site's MCP server (`https://www.spritefusion.com/mcp`) needs a Sprite Fusion account and was not used.
