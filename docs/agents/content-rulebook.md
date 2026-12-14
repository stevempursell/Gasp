# Content rulebook

Read with `team-rulebook.md`. Entry format: the rule; **Why**; **How to apply**; **Source**.

### Write like a person talking
- **Why:** Steve hears AI writing at once.
- **How to apply:** full, plain sentences. No slogan rhythm ("Free to start. One purchase unlocks everything."), no
  clipped jargon, no "journey". Set the scene before saying what changed.
- **Characters don't all talk in the same shape** (Steve, 2026-12-13: "why does every single line of dialogue seem to have a
  comma?"). Avoiding short slogans had turned every line into two halves joined by a comma. In speech, people stop and start.
  Let them use short sentences, questions and half-finished ones, vary the shape from one line to the next, and keep commas
  for the people who'd use them, like Marlow. Count them before showing Steve a draft.
- **Source:** Square One lessons, 2026-11.

### Nothing goes in a block at the bottom of the screen
- **Why:** Steve doesn't like one always being there (2026-12-12), and didn't like one box with "like a million things in
  it" either (2026-12-13).
- **How to apply:** in the Godot game, every message is one of these. Something you can't do is `hud.no("The tank's full")`,
  a few words with no full stop, beside the thing. The answer to something you just used, like the sonar, is `hud.tell()`,
  beside the thing. Something you just did is `"done"`, which isn't shown because you saw it happen. Everything else is
  `hud.say()`, which only goes in the logbook, so anything the player can't do without has to show on the ship, on a gauge
  (`hud.warn()`) or in the "what's next" box as well.
- **P4.RR.0T has his own small bubble, beside him, and only six things to say** (agreed with Steve, 2026-12-13): the first
  thing that breaks and how to mend it, lightning about to strike, the oxygen getting low, not enough heat to get home, your
  mask nearly empty, and the first time the forge or boiler starves the burners. Each is one short line. Ask Steve before
  adding another. He mustn't be a nuisance, and he never leaves the ship.
- **The big framed box is for character dialogue** (Steve's HUD picture, 2026-12-13), and nobody else uses it. The lines
  are in `people.gd`, from the drafts in `docs/story`. The box, the key for the next one and the Who's who page in the logbook
  start by themselves the first time each one matters (Steve said the first stretch could go in, 2026-12-13).
  P4.RR.0T doesn't use it. It should only be there while somebody's talking.
- **How things work will probably be taught by characters talking, not by text on the HUD** (Steve, 2026-12-13: "I think the
  'how things work' will end up as speech but from characters not just hud text"). Don't add new teaching text to the HUD.
  The tips that only go in the logbook now (`_tell(...)` in `main.gd`) are the list of what the characters will need to cover.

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
