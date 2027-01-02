# Releases

The PM owns this file and the release log at the bottom.

## Version rules

Changed 2026-12-09 on Steve's word: playtest builds are numbered, starting at 0.0.1.

- Plain `MAJOR.MINOR.PATCH`.
- **Every build that goes to playtesters or into Steve's playable copy gets the next number and a `v` tag** (`v0.0.1`, `v0.0.2`).
  The last number goes up by one each time. The playable copy was added on 2026-12-23, so itch may skip some numbers.
- The middle number is for store builds (the Steam demo, Early Access updates). The first is for 1.0.
- The version lives in `prototypes/playable-ship/project.godot` (`config/version`). The title screen shows it.
- `CHANGELOG.md` has an entry for every numbered build: what's in it, what changed, and what's known to be wrong.
- `main` runs ahead of every build. Nothing is pushed to a git remote until Steve says "push".
- The current version is **0.0.19**, which gives Gran a ship of her own and Ember Reach a landing pad.

## Where builds go

| Build | Where | Who sees it |
|---|---|---|
| Dev build | Steve's PC; private test location (to decide: a password-protected Steam beta branch or the private itch.io page) | Steve and testers only. Never linked from the site, the store or social posts, and never called a demo or an alpha |
| Demo | The Steam demo app | Public, for Next Fest |
| Early Access | The Steam app, default branch | Public |

## Saves carry over

Every store release adds a saved game to `tests/saves/<version>/`. Every later version must load all of them, and a
test checks it. An update never wipes a player.

## Store release checklist

1. Set the version in the project settings and raise the build number.
2. Make that version's test save and add it to `tests/saves/`.
3. Run every test suite headless. All pass.
4. Check the licences list and the in-game credits screen against `docs/licenses.md`.
5. Write the release notes (player-facing, written like a person talking).
6. Commit "Release X.Y.Z", tag `vX.Y.Z`.
7. Push, only on Steve's word.
8. Distribution checks out the tag in its own build folder, builds, and uploads with Steve signed in to Steamworks.
9. Log the build below.
10. Start the next `-dev` version on `main`.

## Playtest build checklist

1. Raise `config/version` and write the build's entry in `CHANGELOG.md`.
2. Run the whole check (`tools/check_all.sh`). All pass.
3. Run `tools/export_release.sh`. It exports Windows, Linux, Windows with checks and Web, and runs eight parts of the check on the exported Windows build.
   Name other parts after it to run those instead.
4. Commit "Playtest X.Y.Z" and tag `vX.Y.Z`.
5. Copy the Windows export to `F:\Dev\gasp-playtest\windows` and the Web export to `F:\Dev\gasp-playtest\html5`, and push each with butler
   (channels `windows` and `html5`), and the Linux export to `F:\Dev\gasp-playtest\linux` (channel `linux`, from 0.0.6), with `--userversion X.Y.Z --ignore 'GASP.*'`, so the old 0.0.8 files in those folders stay out. Look at `butler push --dry-run` first: Windows and Linux are two files each. On the itch page the `html5` file is the one marked to play in the browser.
6. Log it below and in `F:\Dev\gasp-playtest\RELEASES.md`.

## Release log

| Date | Version | Build | Commit | Where | Notes |
|---|---|---|---|---|---|
| 2026-12-09 | 0.1.0-dev.2026-12-09 | Windows, 08:24 | `7fd9758` plus uncommitted work | itch `neon-arterial/skyship-project:windows` | Unnumbered build, pushed by the distribution session before numbering began |
| 2026-12-09 | 0.0.1 | Windows, 08:35 | `7badc51`, tag `v0.0.1` | itch `neon-arterial/skyship-project:windows`, build #2651556 | First numbered playtest build. See `CHANGELOG.md` |
| 2026-12-09 | 0.0.2 | Web and Windows, 10:15 | `772ad75`, tag `v0.0.2` | itch `neon-arterial/skyship-project:html5`, build #2652592; `:windows`, build #2652594 | First browser build. Same game as 0.0.1. See `CHANGELOG.md` |
| 2026-12-11 | 0.0.6 | Web, Windows and Linux, 08:08 | `5380f06`, tag `v0.0.6` | itch `neon-arterial/skyship-project:html5`, build #2674591; `:windows`, build #2674589; `:linux`, build #2674621 (first Linux build, not run on Linux before the upload) | Hold space, fittings, the Pneuma Horizon's bays, the ember tank, island caches, rougher weather far out. See `CHANGELOG.md` |
| 2026-12-09 | 0.0.3 | Web and Windows, 18:57 | `a5eaf60`, tag `v0.0.3` | itch `neon-arterial/skyship-project:html5`, build #2657172; `:windows`, build #2657173 | The ship grows, oxygen, lightning, built-in pipe. Pushed to GitHub the same hour. See `CHANGELOG.md` |
| 2026-12-10 | 0.0.4 | Web and Windows, 06:02 | `230e02e`, tag `v0.0.4` | itch `neon-arterial/skyship-project:html5`, build #2661663; `:windows`, build #2661661 | A city to tie up at, line docking, one look for the menus. Not pushed to GitHub. See `CHANGELOG.md` |
| 2026-12-10 | 0.0.5 | Web and Windows, 12:08 | `8b1f570`, tag `v0.0.5` | itch `neon-arterial/skyship-project:html5`, build #2664755; `:windows`, build #2664753 | The open sky: city start on credit, jobs, sinking wrecks, rooms, air grid, trade, islands. See `CHANGELOG.md` |
| 2026-12-12 | 0.0.7 | Web, Windows and Linux, 23:22 | `974864f`, tag `v0.0.7` | itch `neon-arterial/skyship-project:html5`, build #2694116; `:windows`, build #2694117; `:linux`, build #2694118 (not run on Linux before the upload) | Build your own ship, wrecks in all shapes, P4.RR.0T. Pushed to GitHub's main the same hour. The long check "worst" fails, as it did before this build. See `CHANGELOG.md` |
| 2026-12-18 | 0.0.8 | Web, Windows and Linux, 20:14 | `0cc018b`, tag `v0.0.8` | itch `neon-arterial/skyship-project:html5`, build #2772486; `:windows`, build #2772487; `:linux`, build #2772488 (not run on Linux before the upload) | People to meet, a gentler start, the new controls, Skies of Hesper and the KnotTheory splash. Whole check 1827 of 1827; six checks on the exported Windows build passed (firstroom, credits, controls, mate, opensky, save). See `CHANGELOG.md` |
| 2026-12-22 | 0.0.9 | Web, Windows and Linux, 12:14 | `90bac3f`, tag `v0.0.9` | itch `neon-arterial/skyship-project:html5`, build #2825157; `:windows`, build #2825159; `:linux`, build #2825161 (not run on Linux before the upload) | Three more cities, Highstair with its own painting, six skies, the dark under the fire, fittings painted by class. Whole check 1999 of 1999; six checks on the exported Windows build passed (cities, skies, under, opensky, save, firstroom); the web build opened to its title screen. See `CHANGELOG.md` |
| 2026-12-22 | 0.0.10 | Web, Windows and Linux, 15:54 | `63d0c0c`, tag `v0.0.10` | itch `neon-arterial/skyship-project:html5`, build #2828814; `:windows`, build #2828815; `:linux`, build #2828817 (not run on Linux before the upload) | Cinder's own painting, and Highstair and Cinder sized to the people. Whole check 2005 of 2005; six checks on the exported Windows build passed (cities, skies, under, opensky, save, firstroom); the web build opened to its title screen. See `CHANGELOG.md` |
| 2026-12-23 | 0.0.11 | Web, Windows and Linux, 10:53 | `4e663bf`, tag `v0.0.11` | itch `neon-arterial/skyship-project:html5`, build #2843769; `:windows`, build #2843770; `:linux`, build #2843771 (this build not yet played from itch) | The Highstair chapter, the great lamp and the black clouds. See `CHANGELOG.md` |
| 2026-12-24 | 0.0.12 | None exported | tag `v0.0.12` | GitHub main and the playable copy only; not uploaded to itch | The Cinder chapter and the earned sinking weight. See `CHANGELOG.md` |
| 2026-12-25 | 0.0.13 | Web, Windows and Linux, 10:03 | `095fb91`, tag `v0.0.13` | GitHub main, the playable copy, and itch `neon-arterial/skyship-project:html5`, build #2879592; `:windows`, build #2879594; `:linux`, build #2879593 (not run on Linux, and not yet played from itch) | The Cinder chapter and its lightning rod, the Needle. Whole check 2260 of 2260 before the version change; eight checks on the exported Windows build passed (menu, credits, save, cities, errands, highstair, cinder, firstroom). See `CHANGELOG.md` |
| 2026-12-25 | 0.0.14 | Web, Windows and Linux, 13:59 | `a52c128`, tag `v0.0.14` | GitHub main, the playable copy, and itch `neon-arterial/skyship-project:html5`, build #2883138; `:windows`, build #2883140; `:linux`, build #2883139 (not run on Linux, and not yet played from itch) | New gear is earned with jobs. Whole check 2344 of 2344 on this version; eight checks on the exported Windows build passed (menu, credits, save, cities, highstair, cinder, cinderdeep, firstroom). See `CHANGELOG.md` |
| 2026-12-26 | 0.0.15 | Web, Windows and Linux, 13:46 | `02ac977`, tag `v0.0.15` | GitHub main, the playable copy, and itch `neon-arterial/skyship-project:html5`, build #2901802; `:windows`, build #2901804; `:linux`, build #2901806 (not run on Linux, and not yet played from itch) | The Elsewhere chapter, the sail and the fast winds. Whole check 2433 of 2433 on this version; eight checks on the exported Windows build passed (menu, credits, save, cities, highstair, cinderdeep, elsewhere, kite). See `CHANGELOG.md` |
| 2026-12-28 | 0.0.16 | Web, Windows and Linux, 15:02 | `3f4c0f2`, tag `v0.0.16` | GitHub main, the playable copy, and itch `neon-arterial/skyship-project:html5`, build #2944389; `:windows`, build #2944391; `:linux`, build #2944390 (not run on Linux, and not yet played from itch) | The opening, a first scene for each city, P4.RR.0T's hints, Elsewhere's own street, and the fix for being stuck when she's too full. Whole check 2559 of 2559 on this version; eight checks on the exported Windows build passed (menu, credits, save, guide, firstdock, scenes, kite, elsewhere). See `CHANGELOG.md` |
| 2026-12-30 | 0.0.17 | Web, Windows and Linux, 22:44 | tag `v0.0.17` | GitHub main, the playable copy, and itch `neon-arterial/skyship-project:html5`, build #2995045; `:windows`, build #2995046; `:linux`, build #2995047 (not run on Linux, and not yet played from itch) | The night the storm opens and the race down to the core, which stops at the core for now. The opening starts in the clouds, and crates tie down only on your own ship. Whole check 2596 of 2596 on this version; eight checks on the exported Windows build passed (night, nightrace, scenes, firstdock, guide, save, menu, credits). First build made with `tools/export_release.sh`. The 0.0.16 Windows and Linux uploads had the old 0.0.8 `GASP` files in them as well; these don't. See `CHANGELOG.md` |
| 2027-01-01 | 0.0.18 | Web, Windows and Linux, 10:34 | tag `v0.0.18` | GitHub main, the playable copy, and itch `neon-arterial/skyship-project:html5`, build #3025645; `:windows`, build #3025647; `:linux`, build #3025646 (not run on Linux, and not yet played from itch) | The end of the story: the core, his parents, the way out, home and the credits. Stand-in pictures for his parents and Gran, and Gran's own ship isn't painted yet. Whole check 2725 of 2725 on this version; eight checks on the exported Windows build passed (homecore, wayout, homecoming, goingdown, nightrace, save, menu, credits). See `CHANGELOG.md` |
| 2027-01-01 | 0.0.19 | Web, Windows and Linux, 23:01 | tag `v0.0.19` | GitHub main, the playable copy, and itch `neon-arterial/skyship-project:html5`, build #3039363; `:windows`, build #3039365; `:linux`, build #3039364 (not run on Linux, and not yet played from itch) | Gran's own ship lands at the end of the story, and Ember Reach has a landing pad from the first day. Whole check 2739 of 2739 on this version; eight checks on the exported Windows build passed (landingpad, homecoming, goingdown, cities, firstdock, save, menu, credits). The tags `v0.0.2`, `v0.0.4` and `v0.0.5` went to GitHub with it. See `CHANGELOG.md` |
