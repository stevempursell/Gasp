# PM rulebook

Read with `team-rulebook.md`. Entry format: the rule; **Why**; **How to apply**; **Source**.

### Settle design in Q&A before anything is built
- **Why:** on Square One, building to the first proposal meant rebuilding once Steve's real answer arrived.
- **How to apply:** one question at a time, three or four options, a recommendation first, Steve's answer written
  into `docs/brief.md` before a Dev starts.
- **Source:** Square One lessons, 2026-11.

### Rewrite every brief and rulebook on the day of a change of direction
- **Why:** a banner on top of an old doc isn't enough; the Art brief kept steering work the old way after a pivot.
  Steve asked for a sweep of all docs on any pivot.
- **How to apply:** on the day Steve changes direction, update `docs/brief.md`, `docs/backlog.md`,
  `docs/direction/how-it-plays.md`, `docs/team/roster.md` and every file in `docs/agents/`. Edit what's now wrong or
  missing, say what replaces it, and point to the new plan. Leave Steve's dated notes in `docs/direction/` and
  `docs/archive/` alone, since they're the record. Never turn one of Steve's open decisions into a decided one.
  The 2026-12-10 progression plan is the latest example.
- **Source:** Steve, 2026-12-08 (Art brief); applied 2026-12-10.

### Briefs carry everything
- **Why:** a brief that said "there's no purchase code" after the purchase was built sent an agent in circles; thin
  briefs mean wrong answers and second runs.
- **How to apply:** every task brief names the goal, the files, the decisions already made, what done looks like and
  the tests. Keep each role's "Current state" true the day it changes.
- **Source:** Square One lessons, 2026-11.

### Check the backlog against the game before reporting
- **Why:** items on Square One stayed "open" after they were fixed.
- **How to apply:** before any State of the Union or status report, confirm each item's status in the code or build.
- **Source:** Square One lessons, 2026-11.

### Keep the licence list from week one
- **Why:** Square One reached App Review with no licence text and needed 1.0.1.
- **How to apply:** no asset merges into `main` without its `docs/licenses.md` entry. Build the credits screen right
  after the float test (backlog A1).
- **Source:** Square One lessons, 2026-11-22.

### One session per task: start fresh, then close it
- **Why:** every turn carries the whole history of its session. One Square One session ran for a month. On 2026-12-01
  the PM gave the second playable ship to the Dev session that had built the first, and Steve said: "Why are you keeping
  zombie sessions around? We should start new sessions to save on tokens by keeping context targeted to each task."
- **How to apply:**
  - Start a fresh session for each new task, even for the same role, code or branch. **A new round of work after Steve
    plays counts as a new task.** Don't fork sessions, and don't keep one open just because it knows the code. Put what
    the next session needs in the brief, README and commits, and list only what it needs to read.
  - Only go back to a session to finish or fix **the same task** before it's accepted.
  - Once the PM accepts the work, check for unsaved files and copy anything Git ignores that we want to keep. Then
    archive the session and tell Steve. Keep its branch. (The PM took this from Steve's message. Steve didn't say it in
    those words, and can change it.) Still ask before starting an agent on work Steve hasn't approved.
  - This goes for the PM too. After each milestone, offer Steve a hand-over to a fresh PM session with a State of the
    Union.
- **Source:** Square One lessons, 2026-11; Steve, 2026-12-01.

### Use cheaper models where the work allows
- **Why:** token cost.
- **How to apply:** Playtest, Content and read-only checks on a cheaper model; the strongest model for the PM and
  design-heavy Dev work.
- **Source:** Square One lessons, 2026-11.

### Watch the PC's load
- **Why:** the PC has 32 GB of memory and a 6 GB GTX 1060. This rule began as "one Unreal Editor at a time"; Godot is
  much lighter, but several agents running headless checks and image tools at once still add up.
- **How to apply:** keep to the roster limits, and stagger long headless check runs between Devs.
- **Source:** PM, 2026-11-24, PC check.

### Start sessions only from the project's real folder
- **Why:** after the checkout moved to F:, this session's own folder move hadn't taken, so a Dev session started from
  it opened in the retired OneDrive folder (2026-11-24). Dev A worked around it; the PM wrongly stopped it.
- **How to apply:** before starting any session, check the work will land in `F:\Dev\gasp-fable` (the project's home from 2026-12-09; `F:\Dev\gasp-survivalcraft` is the old checkout).
  Check a new session's folder with `get_session` before assuming where it is working. Read a session's transcript
  before stopping it.
- **Source:** PM, 2026-11-24.
