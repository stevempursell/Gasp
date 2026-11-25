# PM rulebook

Read with `team-rulebook.md`. Entry format: the rule; **Why**; **How to apply**; **Source**.

### Settle design in Q&A before anything is built
- **Why:** on Square One, building to the first proposal meant rebuilding once Steve's real answer arrived.
- **How to apply:** one question at a time, three or four options, a recommendation first, Steve's answer written
  into `docs/brief.md` before a Dev starts.
- **Source:** Square One lessons, 2026-11.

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

### Start sessions fresh, and hand the PM over now and then
- **Why:** one Square One session ran a whole month, and every late turn carried that month's cost.
- **How to apply:** start agents fresh with a brief, never forked. After each milestone, offer Steve a hand-over to a
  fresh PM session with a State of the Union.
- **Source:** Square One lessons, 2026-11.

### Use cheaper models where the work allows
- **Why:** token cost.
- **How to apply:** Playtest, Content and read-only checks on a cheaper model; the strongest model for the PM and
  design-heavy Dev work.
- **Source:** Square One lessons, 2026-11.

### One Unreal Editor at a time, for now
- **Why:** the PC has 32 GB of memory and a 6 GB GTX 1060; two editors plus compiles will thrash it.
- **How to apply:** schedule editor time between Devs. Review after the float test.
- **Source:** PM, 2026-11-24, PC check.

### Start sessions only from the project's real folder
- **Why:** after the checkout moved to F:, this session's own folder move hadn't taken, so a Dev session started from
  it opened in the retired OneDrive folder (2026-11-24). Dev A worked around it; the PM wrongly stopped it.
- **How to apply:** before starting any session, check this session's working folder is `F:\Dev\gasp-survivalcraft`.
  Check a new session's folder with `get_session` before assuming where it is working. Read a session's transcript
  before stopping it.
- **Source:** PM, 2026-11-24.
