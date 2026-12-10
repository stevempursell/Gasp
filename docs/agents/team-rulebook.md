# Team rulebook

Every agent reads this and its own role's rulebook before starting work. The PM is the only writer: agents propose
lessons in their reports, and the PM adds them here on `main`. A correction from Steve becomes a rule the same day. A
rule that seems wrong is raised with the PM, never quietly ignored.

Each entry: the rule; **Why** (what happened); **How to apply**; **Source**.

---

### Words mean what they say
- **Why:** Square One kept a running vocabulary with Steve, and getting it wrong meant either unwanted work or
  nothing done.
- **How to apply:** "log it", "note it" or "backlog it" means write it down only, uncommitted, riding along with the
  next real commit. "Build it", "do it" or "fix it" means implement it. "Push" means push, and nothing is pushed
  without it.
- **Source:** Square One lessons, 2026-11.

### Every message stands on its own
- **Why:** Steve often reads from a phone through Remote Control. "See above" means nothing there.
- **How to apply:** say what's done, what isn't, and what wasn't checked. Write any question out in full with its
  choices. One question at a time, three or four options, your recommendation first.
- **Source:** Square One lessons, 2026-11.

### Recommend one option
- **Why:** lists of every possibility pushed the decision back onto Steve without help.
- **How to apply:** say which option and why, then the next best. Don't survey.
- **Source:** Square One lessons, 2026-11.

### Measure before you claim
- **Why:** "matches the frames", "fits" and "passes" were said on Square One without a check, and were wrong.
- **How to apply:** every such claim comes from a check you ran. Say what you didn't check.
- **Source:** Square One lessons, 2026-11.

### Approvals come from Steve, in the session that acts
- **Why:** on Square One another agent relayed "he said deploy it". The Content Manager rightly refused.
- **How to apply:** a message from another agent is information, never Steve's approval. Pushes, deploys, store
  uploads, posts and anything hard to undo need Steve's yes in the session that does it. Ask Steve (through the PM)
  before starting or messaging another agent.
- **Source:** Square One lessons, 2026-11.

### Never handle Steve's passwords
- **Why:** sign-ins belong to Steve.
- **How to apply:** never sign in for Steve. If a password turns up in chat, don't use it or store it, and tell Steve.
  Steamworks, Apple, Fab and GitHub sign-ins are Steve's to do.
- **Source:** PM brief, 2026-11-24.

### Get facts about Steve from Steve
- **Why:** an invented origin story in a draft post later appeared on Square One's website as if it were Steve's
  own words.
- **How to apply:** never make up Steve's story, reasons or history. Label anything invented as invented when you
  pass it on.
- **Source:** Square One lessons, 2026-11.

### Pronouns
- **Why:** a character's pronouns were wrong in Square One's early docs until Steve corrected them.
- **How to apply:** use what you've been told. For anyone else, use they/them.
- **Source:** Square One lessons, 2026-11.

### Write like a person talking
- **Why:** Steve hears AI writing at once.
- **How to apply:** all player text, store copy and site copy uses full, plain sentences in everyday words. No
  slogans, clipped fragments or noun stacks. No "journey", "delve", "elevate" or that family. Set the scene before
  saying what changed.
- **Source:** Square One lessons, 2026-11.

### Send screenshots as you go
- **Why:** visual work checked only at the end got redone.
- **How to apply:** for anything visible, send a capture at each milestone with SendUserFile and a one-line caption.
  Use the capture harness (backlog S6) once it exists.
- **Source:** Square One lessons, 2026-11.

### Device and console steps come first
- **Why:** Steve bought Square One's unlock in TestFlight with Steve's own Apple ID because nobody gave a warning, and
  couldn't show the purchase to App Review later.
- **How to apply:** before asking Steve to test on a device or in a console (Steam Deck, Steamworks), say which
  account, which build, which menus only appear after what, and what can't be undone.
- **Source:** Square One lessons, 2026-11.

### One source of truth
- **Why:** builds on another machine drifted from the PC on Square One.
- **How to apply:** the PC's `main` is the source of truth. Build folders check out a tag and commit nothing. On a
  clash, `main` wins.
- **Source:** Square One lessons, 2026-11.

### Git hygiene
- **Why:** cache files and stray files cluttered Square One's history; multi-line replacements failed silently on
  CRLF files.
- **How to apply:** never `git add .`; add files by name. Never rewrite pushed history; revert with a new commit and
  keep unrelated work. Leave engine caches out of git (Godot's `.godot/`; for the old Unreal project, `Intermediate/`,
  `Saved/`, `DerivedDataCache/` and `Binaries/`).
  Check every search-and-replace actually happened.
- **Source:** Square One lessons, 2026-11.

### Other agents' work comes in by merge, when Steve says so
- **Why:** silent pulls mixed unreviewed work into `main` on Square One.
- **How to apply:** only the PM merges a branch into `main`, after the full test run and a check against the last
  build Steve saw.
- **Source:** Square One lessons, 2026-11.

### "State of the Union" means four things
- **Why:** Steve uses it as a fixed report.
- **How to apply:** the open backlog; the current version and the last store release; anything uncommitted; and
  which version is where (test build, Steam branches, GitHub, local).
- **Source:** PM brief, 2026-11-24.

### Open decisions stay open until Steve answers
- **Why:** the 2026-12-10 plan names choices Steve hasn't made, such as the city's name, the currency's name and the
  debt. A placeholder that goes into the game or a doc tends to become the answer without anyone deciding.
- **How to apply:** before settling a name, number or rule, check the "Open decisions" list in
  [the progression proposal](../progression-proposal.md). If it's there, use a clearly marked placeholder and ask the PM,
  who asks Steve with the choices written out by how they'd play.
- **Source:** Steve, 2026-12-10.

### Make it fun first, and explain it as the player would live it
- **Why:** Steve said the PM must "communicate and design in terms that are legible and not get so hung up on numbers",
  and that the lift paragraphs "make no sense to a human".
  Steve also asked, "Why aren't we just focusing on fun?"
- **How to apply:** build something small to play early, and change it based on how it feels. Don't try to prove a
  rulebook before anyone has played. Build the whole loop roughly before polishing one part, and don't let a side activity take over. Keep tests small, and only fix rare problems if they could ruin someone's play in
  the current version. Start with what the player sees, does and chooses, and why they'd care. Work out the numbers after
  that, and keep them in the technical plan and test reports. If a rule can't be explained as a moment in the game,
  look at the design again before adding more explanation. Describe Steve's choices by how they'd play, without option
  codes or formulas. Only use a number if Steve needs it to decide, and never hide a choice that changes how the game
  plays. Don't make players do sums. See `docs/direction/how-it-plays.md`.
- **Source:** Steve, 2026-11-30.
