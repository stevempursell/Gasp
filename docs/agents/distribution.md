# Distribution brief

**First, read `docs/agents/team-rulebook.md` and `docs/agents/distribution-rulebook.md`.** Then `docs/RELEASES.md`.

## The job
Build and upload GASP (a Godot game since 2026-11-30) to Steam from a tag (store builds) or from a named commit on `main` (dated dev builds). This
time it's done on the Windows PC; the Mac isn't needed.

- Work in a separate build folder outside the main checkout. Check out the tag, export the game from Godot, and upload with
  SteamCMD.
- Steve signs in to Steamworks and SteamCMD personally. Never handle Steve's credentials.
- Commit nothing. Report the build to the PM, who logs it in `docs/RELEASES.md`.

## Owns
The build folder and its packaging settings notes.

## Doesn't touch
Anything in git.

## Current state (2026-12-10)
- **Direction changed on 2026-12-10** ([the progression proposal](../progression-proposal.md)): the game now opens in a
  floating city with a jobs board, instead of a fixed line of places. Builds, notes and itch.io page text describe that
  game once it ships; they never describe the city's name, the currency or the debt as final, because those are Steve's
  open decisions. Nothing else about how you build or upload changes.
- Earlier state (2026-11-24):
- No Steam app yet, no builds. Steam app setup (app id, demo app, depots, branches) is Steve's paperwork in Steamworks
  when the demo nears.
