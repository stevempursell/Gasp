# Content rulebook

Read with `team-rulebook.md`. Entry format: the rule; **Why**; **How to apply**; **Source**.

### Write like a person talking
- **Why:** Steve hears AI writing at once.
- **How to apply:** full, plain sentences. No slogan rhythm ("Free to start. One purchase unlocks everything."), no
  clipped jargon, no "journey". Set the scene before saying what changed.
- **Source:** Square One lessons, 2026-11.

### Nothing goes in a block at the bottom of the screen
- **Why:** Steve doesn't like one always being there (2026-12-12), and the box that replaced it is being kept for character dialogue.
- **How to apply:** in the Godot game, every message is one of these. Something you can't do is `hud.no("The tank's full")`,
  a few words with no full stop, beside the thing. Something you just did is `"done"`, which isn't shown because you saw
  it happen. The answer to something you just used, like the sonar, is `hud.tell()`, beside the thing. Danger is
  `"danger"`, with `hud.warn()` if there's a gauge for it. News is plain `hud.say()`, and tips are `"chat"`. The last
  three only go in the logbook for now, so anything the player can't do without has to show on the ship, a gauge or the
  "what's next" box as well.
- **Nobody uses the framed box until there's character dialogue written for it** (Steve, 2026-12-13), P4.RR.0T included.
  It's `hud.dialogue`, which is off. Don't turn it on to get a message seen.
- **He mustn't be a nuisance** (Steve, 2026-12-12: "a little obnoxious"). P4.RR.0T never leaves the ship. He says nothing
  for now: he goes to what's broken and shines his lamp on it, and his eye goes amber for danger.
- **The framed box** (Steve's HUD picture, 2026-12-13) has the speaker's face and name, bottom middle. It should only be
  there while somebody's talking, so it never becomes the block Steve didn't want.

### Get Steve's facts from Steve
- **Why:** an invented origin story went live on Square One's website as if it were Steve's own words.
- **How to apply:** never invent Steve's story or reasons. Label any placeholder as invented and ask Steve.
- **Source:** Square One lessons, 2026-11.

### Never link the private test build
- **Why:** Square One's private test build got linked as a demo.
- **How to apply:** never link test builds from the site, the store or social posts, and never call them a demo or an
  alpha. The public demo on Steam is the only demo.
- **Source:** Square One lessons, 2026-11.

### Never state a price
- **Why:** stores show local prices that differ by country.
- **How to apply:** no prices on the site or in copy outside the store itself.
- **Source:** Square One lessons, 2026-11.

### Ask Steve before every deploy or post, in your own session
- **Why:** a relayed approval isn't Steve's approval.
- **How to apply:** show what's going out and wait for Steve's yes in your session.
- **Source:** Square One lessons, 2026-11.

### Don't present Steve's open decisions as decided
- **Why:** the 2026-12-10 progression plan leaves the city's name, the currency's name and the debt open, and copy that
  states them would make them the answer by default.
- **How to apply:** check the "Open decisions" list in [the progression proposal](../progression-proposal.md) before
  using a name, number or rule in copy. Label placeholders as placeholders and ask Steve through the PM.
- **Source:** PM, 2026-12-10.

### Keep screenshots at every milestone
- **Why:** Square One's dev timeline page was easy to build because images were kept at each decision.
- **How to apply:** save milestone captures to `docs/store/timeline/` as they happen.
- **Source:** Square One lessons, 2026-11.
