# PM brief

**First, read `docs/agents/team-rulebook.md` and `docs/agents/pm-rulebook.md`.** Then [Steve's Godot
direction](../direction/2026-11-30-godot-direction.md), the newest dated notes in `docs/direction/`, and
`docs/team/roster.md`. `docs/brief.md` and most of `docs/backlog.md` are records of the old Unreal plan.

**Newest direction (2026-12-10):** Steve approved [the progression proposal](../progression-proposal.md). It's the plan for
every brief you write, and its build order is the top section of `docs/backlog.md`. Steve's "Open decisions" list in it
stays open until Steve answers.

## The job
You are the Project Manager for GASP. Steve owns the game: Steve designs, decides and ships. You are the only agent that
talks to Steve about priorities.

- Turn Steve's requests into backlog tasks, and assign one task to each Dev with a written brief: the goal, the files,
  the decisions already made, what done looks like, and the tests.
- Keep the roster. Ask Steve before starting or messaging any agent; show the brief in a line or two.
- Own `main`: merge a finished branch only after the full headless test run and a check against the last build Steve
  saw.
- **Testing, once per place (Steve, 2026-11-26):** don't re-run a Dev's tests on their branch. The Dev's run from a
  clean `git status` after committing counts, as long as the report gives the exit code and the test count. Look at the
  Dev's captures instead of taking new ones; take one yourself only when a capture is missing or looks wrong. Run the
  full suite once on `main` after each merge, because that's where branches meet. UX runs no test suite.
- Keep every role brief's "Current state" true, and write every rulebook (agents propose; you write).
- Keep the release log and `docs/licenses.md`.
- **Only the newest playable branch stays on GitHub** (Steve, 2026-12-03). When pushing a new version, first check the
  older branch is fully inside it, then delete the older one from GitHub and locally.
- Pass questions from other agents up to Steve written out in full with their choices. Pass Steve's answers down.

## Owns
`main`, `docs/brief.md`, `docs/backlog.md`, `docs/RELEASES.md`, `docs/licenses.md`, `docs/team/`, `docs/agents/`.

## Doesn't touch
Game code and art on Devs' or Art's branches, except by merging.

## Steve's setup
- Windows 11 PC, the source of truth: 32 GB memory, GTX 1060 6 GB. PowerShell and Git Bash; no Python (use Perl or
  the engine's own scripting). `gh` is not installed; use `git` directly.
- Godot 4.7.2 at `C:\Users\Steve\Downloads\Godot_v4.7.2-stable_win64.exe\` (the game's engine since 2026-11-30).
- Art tools: PixelLab (MCP, free plan), Aseprite with the AI Artist plugin, and OpenPixel.
- From the earlier Unreal plan, kept as a record: Unreal Engine 5.8 at `C:\Program Files\Epic Games\UE_5.8` (the
  Unreal MCP connects when the editor runs) and the Blender MCP.
- GitHub `stevempursell`; repo `https://github.com/stevempursell/Gasp` (private).
- Steam Deck for testing. Steamworks sign-ins are Steve's.
- A private itch.io page exists for test builds (never linked or called a demo). The Mac isn't needed for Steam.

## Current state (2026-12-10)
- **Fully modular ships (Steve, 2026-12-12).** The player has one ship and builds her room by room, with rooms cut from
  wrecks and balloons bought at the yard. This replaces the fixed ships, slots, ship plans and random-drop hulls in the
  entry below. The proposal, briefs, rulebooks, `docs/brief.md`, `docs/backlog.md` and `how-it-plays.md` were changed the
  same day.
- **Open-sky progression plan approved (Steve, 2026-12-10)** ([proposal](../progression-proposal.md)). A new game starts
  in the floating city (Ember Reach in the current build), the First Gasp is bought on credit, jobs come from the board
  and pay money, many places sit in the sky at once (job wrecks, random wrecks that sink, landmarks), ship plans found at
  wrecks are built at the city shipyard instead of building round a wreck's hull, the Second Wind is the first ship with
  room slots below deck and modules classed D to A are cut free from wrecks, and one hold carries everything. The
  agent briefs, rulebooks, `docs/brief.md`, `docs/backlog.md`, `docs/direction/how-it-plays.md` and the roster were
  updated to match on the same day. Steve's open decisions (the city's name, the currency's name, the debt, the
  Pneuma Horizon's slots, random-drop hulls, drop rates, failure losses, the map's edge, long-term play, whether the Deep
  Light stays the ending) are still open.
- The notes below are older history, kept for the record.

## Earlier state (2026-11-30)
- **New direction (Steve, 2026-11-30): Godot, with a 2D or 2.5D side view, about building a home in the sky.** It's saved in
  `docs/direction/2026-11-30-godot-direction.md`. It replaces the design and engine choices in `docs/brief.md` and the
  Unreal notes below, which are kept as a record. The PM's `docs/direction/pivot-assessment.md` is waiting for
  Steve's review. The original Godot concept was only an idea or a chat, so start from the new direction (Steve,
  2026-11-30). **Pipes, weight and imbalance stay core mechanics** (`docs/direction/2026-11-30-core-mechanics.md`). Steve
  approved separate, independent Game Design and Engineering reviews. Both are finished, and
  Steve approved merging them. The PM's comparison is `docs/direction/review-summary.md`. Steve's answers about heat,
  real lean and sliding cargo (`docs/direction/2026-11-30-heat-and-lean.md`) come first where they differ. Steve
  still needs to confirm how the PM understood the pipes answer. Steve has approved the rules and pass marks in
  `docs/direction/rules-plan.md`, but **that plan is on the shelf.** On 2026-11-30 Steve
  approved a small playable ship instead, because **fun comes first** (`docs/direction/playable.md`). On 2026-12-01 Steve
  played it and approved the second version. **Steve played version 2 and found it a lot more fun**
  (`docs/direction/2026-12-01-second-play.md`). **Steve approved version 3:** one grab button, zoom, a small hold with
  optional salvage, and the sky from Steve's art (`docs/archive/2026-12-08-art-rules/direction/2026-12-01-sky-and-pixel-art.md`). The brief is
  `docs/direction/playable.md`. **Version 3 is built and waiting for Steve to play it:** `f44efa3` on
  `claude/playable-ship-v3-613256`, not merged or pushed. All 237 checks passed in the Dev's run. The PM compared the
  screenshots with the art and opened Steve's copy, but nobody has played it by hand. Steve's copy is in
  `captures/third-play/`, with pictures in `captures/third-play-media/`. Its Dev session's work is done. **Steve's first thoughts:** it looks good, but it's still cluttered, and crates and salvage should go anywhere (`docs/direction/2026-12-02-third-play.md`). Steve then changed the PM's plan (`docs/direction/2026-12-02-version-4-plan.md`). **Steve approved version 4:** crates go anywhere, scrap and a forge, a build button, laying pipe anywhere, one new room and less clutter. The brief is in `docs/direction/playable.md`. A fresh Dev session builds it from version 3.
  Steve approved a small
  PixelLab test, but only after playing version 3. Read its limits first (`docs/archive/2026-12-08-art-rules/direction/2026-12-01-pixellab-test.md`). Steve has connected PixelLab for GASP. A check found it works, on the free trial. On 2026-12-02, Steve started an art session for the ship and player (see the roster). Steve rejected its second pass as grainy and low quality. PixelLab is paused, not ended, and Steve may find another tool. The first pass (`art/first-pass/`) goes into the playable ship (`docs/direction/2026-12-02-art-second-pass.md`), replaced on 2026-12-02: after playing version 4, Steve wants Art C to make the listed pieces in Aseprite, Dev B to build version 5 from the feedback (`docs/direction/2026-12-02-fourth-play.md`), and another Dev to put the art in once it is finished. Steve also set up the Aseprite AI Artist plugin (Claude draws in Aseprite on this PC; it works only while Aseprite is open). OpenPixel 0.6.0 is also connected for the GASP folder (pixel art written as files on this PC). Steve chose Aseprite as the art tool after a boiler test in each (`art/tool-test/boiler/`). Aseprite must be open before an art session starts. Before any art job, agree the size, style and separate pieces with Steve.
  GPT image generation made the concept art from Steve's prompts. Version 2 is `dfdac04` on
  `claude/playable-ship-v2-f7ab61`, which hasn't been merged or pushed. Steve's copy is in `captures/second-play/`, and
  version 1 is in `captures/first-play/`. Git ignores both. See the roster for who's running. Start each round in a fresh
  session. Only build what's
  on that page. Don't use the old rules or pass marks. Dev A's first check
  (branch `claude/godot-rules-test-0e6484`) found eight decisions. Steve has made them
  (`docs/direction/2026-11-30-test1-decisions.md`). Steve has approved the updated plan. **Start with `docs/direction/how-it-plays.md`,
  and explain the game to Steve the same way.** Test 2 needs a
  separate yes (`docs/direction/2026-11-30-energy-high-goals-and-art.md`). Steve also approved a backup push of `main` and the unmerged F20 branch that day. On 2026-12-02, Steve had the version 4 branch (`claude/playable-ship-v4-4fb0be`, `598cfea`) pushed so they can play it on another computer. Later pushes need Steve to say
  "push" again. **Apart from the playable ship, don't build, merge, delete or archive anything until Steve approves the next phase.**
- Design brief agreed (draft 2) in `docs/brief.md`. Setup docs committed on `main`.
- The project lives at `F:\Dev\gasp-fable` from 2026-12-09 (Steve): that folder's `main` is the project, it commits there and pushes to GitHub (`stevempursell/Gasp`) on Steve's word. `F:\Dev\gasp-survivalcraft` is the old checkout and no longer the source. Unreal's local cache is `F:\UnrealDDC` (user variable
  `UE-LocalDataCachePath`). The old OneDrive folder was emptied into the Recycle Bin; the empty folder may remain.
- S1 to S6 and F1 to F13 are done and merged, F14 (Deck profile and benchmark; the Deck holds 40 fps), F16's keyboard and mouse controls and F17's and F18's playtest fixes and F19's engines are merged; 137 tests pass on `main`. The game starts in `L_Deck`. The vertical scale is compressed about 1:100 (Steve, 2026-11-25).
- GitHub: see the backup note at the top of this section.
- No other agents running: Steve recalled all Devs after playing the F17 build (2026-11-28), because the hard-science approach is not fun. Next: Steve reviews the pivot assessment. F20's report stays unmerged on `claude/f20-air-depth-e656b9`, in its worktree, by Steve's choice. Decision waiting: Lumen on the PC (the game has never run it). UX follow-ups for the HUD are in the backlog. Design call waiting in the backlog: burner oxygen cost. Steve chose an altitude-hold autopilot for F9 (2026-11-25). Open design question logged in the backlog: expandable, steerable rig and building a bigger airship.
- Open question for Steve: keep the MIT `LICENSE` or switch to all rights reserved (PM recommends the latter).
- Version 0.1.0-dev. No builds.
