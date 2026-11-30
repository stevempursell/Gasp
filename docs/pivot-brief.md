# GASP: pivot brief

> **Out of date (Steve, 2026-11-30).** GASP is moving to Godot, with a 2D or 2.5D side view. Follow
> [Steve's new direction](direction/2026-11-30-godot-direction.md). This page is kept as a record.

For the **redesign agent** and the **concept art agent**. Written by the PM on 2026-11-28, for Steve to hand over.
Everyone reads sections 1 to 6. Then read your own job: section 7 (redesign) or section 8 (concept art).

**Steve owns the design and makes every final choice.** You suggest, and Steve decides. No new game loop has been chosen.

This page stands on its own. Where it disagrees with `docs/brief.md`, follow this page: `docs/brief.md` still
describes the old design, and it stays as it is until Steve approves a new one.

---

## 1. Why we're changing direction

GASP is a first-person survival and building game. You live on a platform hanging under a giant balloon, in the clouds
of a gas giant. GASP is a code name, and the final title isn't chosen.

The old design made real physics the game. Players managed lift, weight, heat, gas pressure and condensing gases.
The plan was to salvage, refine, dive deeper and climb out before the weight of the haul sank them.

We built a rough test version, all plain shapes with no finished art, to answer one question: **is balancing a
platform over a bottomless sky fun?** Steve played it and answered: **"This hard science approach is not fun."** Steve
wants a new loop.

### What Steve said after playing (2026-11-27)

| What happened | What Steve said |
|---|---|
| **Worked** | Placing pipes "is great" |
| **No clear goal** | It seemed to be only about moving up and down. With controls all about manoeuvring, Steve expected more of a "go from A to B" challenge |
| **No sense of motion** | The background made it look like sitting perfectly still, whatever the altitude did |
| **Unclear systems** | It wasn't clear how heavy the ship was, what the reactor and valve switches changed, or what the pipes carried and where |
| **Controls** | The gamepad camera and build wheel felt inverted. Tests found no inverted direction, but they did find and fix a helm camera fault. We don't know if that's what Steve felt |

**How far this evidence goes:**
- It's one person's play of one early build (F17).
- Later work added drifting clouds, a weight display, clearer labels (F18) and an engine (F19). **Steve hasn't played
  F18 or F19.** They may make the game clearer, but they don't add a new loop.
- There's no record of anyone outside the project playing it.
- The PM's view, not a tested finding: players had to understand the physics before anything exciting could happen.

## 2. What's decided and what's open

**Decided by Steve:**
- The hard-science approach isn't fun, and the game needs a new loop.
- All Devs are recalled. (The PM has also paused all feature work until Steve picks a loop.)
- If the current physics stays, the platform stays at its current level in the atmosphere (1 bar). Don't reopen this.

**Steve's idea, from before the verdict. Use it as a strong lead, but it isn't the chosen loop:**
- Early on, the player flies a small **skiff** to a wreck and hooks it: high risk, high reward.
- Players later **earn** the ability to move the platform like a ship.

**Still in place unless Steve changes them.** If your idea needs one changed, say so and explain why:
- Unreal 5.8, for PC (Steam) and Steam Deck.
- Gamepad first: everything works without a mouse and is easy to read at 1280×800. Keyboard and mouse work too.
- 40 fps on the Deck, with Unreal's Lumen lighting off there.
- Sold at one upfront price, with no ads or in-game purchases. There's a free demo, then Early Access.
- The demo is aimed at the June 2027 Steam Next Fest. The dates haven't been checked, and the pivot may move this target.
- A small team. Favour ideas we can test quickly over ones that need lots of content.

**Open:**
- The loop, what players do from minute to minute, and how they progress.
- How much science stays: as flavour, as an optional mode or not at all. Even the gas giant setting could go.
- First-person view, survival needs, what happens when you fail, whether there's an ending, and how much building
  matters.
- The art style, mood and name.

## 3. What exists today

On `main`, the F19 version passes all 137 automated tests. That shows the code does what the tests expect, not that
the game is fun. It's all rough: one playable map, plain shapes, a simple sky and no finished models.

| Area | What's there |
|---|---|
| **On foot** | First-person walking on a moving, tilting deck, with a safety line that pulls you back if you fall |
| **Building** | A radial wheel with 12 snap-together pieces: floor frame, straight pipe, elbow, tee, valve, tank, scoop, condenser, burner, reactor, engine and methane separator. Pieces can be removed. Frames sit only at deck level, and pipes can't run vertically |
| **Flying** | Sitting at the helm switches to an outside camera. There's altitude hold, plus reactor, burner and vent controls. There's a ballast-dump control, but nothing to dump yet |
| **Engine** | Pushes the platform sideways, up to 6.4 m/s. The engine and its equipment weigh about 2 t, too much for the starter platform to carry. That was deliberate: players would earn it later |
| **Salvage** | One wreck. You can grapple it, tow it, reel it in and keep part of it |
| **Survival** | Oxygen, body warmth, water and suit battery. Canisters refill oxygen |
| **Danger** | Pressure warnings start 2,100 m below the reference level (altitude zero). At 2,500 m below it, the platform is lost and you restart |
| **Sky** | Two visible cloud layers, haze, darkness at depth, and drifting wisps and layers |
| **On screen** | HUD, build wheel, controls cards and prompts that switch between gamepad and keyboard |
| **Tools** | Automated tests, screenshots, speed tests and Windows builds |

**Not in the game:** weather or storms, sound or music, saving, a tutorial, missions, enemies, other characters, trade,
upgrades, a skiff, more than one wreck or any finished art.

**Speed:** before F18 and F19, a Steam Deck averaged 40 fps in all five test scenes. One scene had a brief dip in one
of two runs. The heaviest scene used 11.5 of the 25 milliseconds available to the graphics chip for each frame. The
Deck hasn't been tested since F18 added cloud effects and F19 added the engine. The current scenes are nearly empty,
so finished art will use more of that time.

**Builds:** the latest packaged build is F17, in `F:\Builds\gasp-f17\`. There isn't one with F18 and F19 yet.

## 4. What we could reuse

This is the PM's estimate from the code's structure and which parts use the physics. Nobody has tried separating them.
A Dev must check before we rely on it.

| Likely to be reused | Needs reworking | May go, depending on the loop |
|---|---|---|
| Walking on a moving deck, the safety line and input | **Building and pipes:** the placement is worth keeping, but the pieces are tied to the gas and heat rules | Detailed gas mixing, condensing and heat |
| HUD drawing, prompts and controls cards, with new content | **Helm and platform movement:** both rely on the lift physics | Balancing the platform by hand |
| Test, screenshot, speed-test and build tools | **Tow line and wreck:** the line has its own physics, and it also pulls on the platform | The reactor, burner and methane systems |
| How the cloud layers and wisps are drawn | **Sky, survival and danger:** all use the air model for things like colour, cold or depth | The realistic air model, if simpler depth rules replace it |

**Work already done isn't a reason to keep something.** Reuse is only a bonus if it helps the new game.

## 5. Loops suggested so far

The PM suggested these on 2026-11-28. **Steve hasn't chosen one, and none has been tested.** The redesign agent should
challenge them and can replace them.

1. **Skiff salvage runs (the PM's pick, built on Steve's skiff idea).** Take the skiff down to a wreck and hook it.
   Air is running out, a storm is closing in, and each piece you take slows you down. Grab one more, or leave? If you
   don't get back, you lose the haul. If you do, upgrade the skiff and platform to go deeper, and eventually move the
   platform. The PM's untested target is about 10 minutes a run.
   *Risks:* flying has to feel good, and runs mustn't become repetitive.
2. **Platform voyage.** The platform is your ship. Choose a route, repair damage and ride out storms. It's closest to
   "go from A to B".
   *Risks:* it needs lots of places and events, and it conflicts with Steve's idea of earning a moving platform.
3. **Sky factory.** Use pipes to make goods, fill orders and expand. It builds on the part Steve liked most.
   *Risks:* it has the least danger, and could bring back the complexity Steve didn't enjoy.

The PM also suggests keeping the science as **flavour**: depth and danger feel believable, but the rules are simple,
and fun wins when the two clash. Steve hasn't decided this either.

## 6. Rules for both agents

- **Make something original.** Similar genres and mechanics are fine. Don't recreate a particular game, film or
  artist's work, including its characters, setting, interface or look. Any references should be broad, such as real
  machinery, weather or planetary photos. Say what you took from each one and what you changed.
- **Separate facts from guesses.** Label assumptions, and don't call an idea fun until people have played it. If you
  make claims about other games or the market, give your source and the date.
- **Use plain words.** Steve isn't an engineer. Every message should make sense on its own, with your recommendation
  first. Ask Steve one question at a time, with three or four choices.
- **Stick to design and art.** Don't change game code, `docs/brief.md`, the backlog or `main`. Don't merge, push,
  publish, buy anything or start other agents. If you want to work in the project folder, ask Steve where to save your
  files first.
- **Only Steve can approve something.** Another agent passing on a "yes" doesn't count.
- **Keep the project private.** It hasn't been announced. Ask Steve before putting any of this, including the
  screenshots, into an outside tool or website.

---

## 7. Redesign agent: your job

**Find a loop that's easy to understand, exciting early on and worth repeating, and that a small team can test
quickly.** Start with what the player does and feels. Choose the systems afterwards.

### Round 1: choose a direction
Give Steve **three clearly different directions**, each on one page. At least one should build on the skiff idea. At
least one should be new, not a version of the three in section 5. Recommend one. For each direction, include:
1. **The pitch:** one sentence a friend would understand.
2. **The first five minutes,** step by step: what players see, what they do and when it first gets exciting.
3. **The loop:** what happens from moment to moment, on each trip and over the whole game. Include the goal, the risk,
   the reward and why players would go again.
4. **The main choice:** the hard decision players keep facing, and what they need to know to make it.
5. **Failure:** what players lose, what they keep and how quickly they can try again.
6. **Building:** why players build, and whether the pipe placement Steve liked has a real purpose. If it doesn't, say so.
7. **Science:** what stays, what gets simpler and what goes.
8. **Fit:** what it reuses, what's new, how it works on a gamepad and the Deck, and its biggest risk.
9. **The art it needs:** the places, vehicles and moments to draw, for the concept art agent.

Compare the three on how clear they are, how early they get exciting, how well they repeat, how much content they need
and how hard they are to test. Give your reasons. Don't present made-up scores as evidence.

**Stop there and wait for Steve to choose.**

### Round 2: plan the chosen direction
- A **two-page draft of the new design brief**. Include a list of what to keep, rework, cut and add.
- A plan for the **smallest playable test**. Include:
  - the one question it answers, and what's in and out;
  - what players should do, and what to watch and ask;
  - what results would make us continue, change it or stop. Set these before anyone plays;
  - at least one player who hasn't worked on the game, as well as Steve.
- **Questions for a Dev** about effort and reuse. Don't give dates or estimates as if a Dev had checked them.
- A **final list of art to draw**.

**Check your work:** could someone with no science background explain the goal, the danger and the next thing to do
after the first minute? If not, make it simpler.

---

## 8. Concept art agent: your job

**Explore how the new game could look and feel.** This is concept art to help Steve choose a direction, not finished
game art. The current models are placeholders, so **don't treat their shapes or colours as the style to follow.**

### How it looks now
These sizes come from the game. Use them for scale only, because the redesign may change them.

| Item | Size |
|---|---|
| Deck | 20 × 12 m, with yellow railings |
| Cabin | 4 × 3.5 m, and 2.6 m tall |
| Balloon | 57.6 m across, a plain beige ball. Its bottom is 1.2 m above the deck, so it cuts through the cabin roof. It's only visible from the helm camera |
| Skiff | Doesn't exist, so it has no set size or shape. The sizes in an unmerged F20 study are estimates for the old physics, not design targets |

The sky is mostly beige and brown. It becomes dark and red-brown at depth.

**What we see in the screenshots (the PM's opinion):**
- The balloon fills the view and hides the platform.
- Tan on tan makes it hard to see shapes, distances and movement.
- Nothing stands out as a place to go.
- The depths look dark, but not dangerous in an interesting way.
- The equipment doesn't show what it does.

**The old style, as background:** believable industrial equipment against a dramatic sky, with clean painted metal.
It had banded clouds, a small sun and distant lightning. You can keep, change or drop any of it.

### Round 1: explore the look
You can start now, alongside the redesign. Don't assume which loop Steve will choose. Give Steve **three clearly
different looks**, and recommend one. For each, include:
1. **One wide scene** showing the platform, the sky and the sense of scale.
2. **Three depths:** small colour sketches of the same view up high, in the middle and deep down. Each should look like
   a different place, and deeper should look more dangerous.
3. **Platform shapes:** four to six simple outlines. The balloon or other lift shouldn't hide the deck. Include a
   person for scale.
4. **One close-up** of a pipe or machine. Players should be able to tell what it does without reading a label.
5. **A short note** with the colours, materials, lighting and mood, plus what makes the look original.

Wrecks and a skiff can appear as quick sketches. Mark them **"exploring only"** until Steve chooses a loop.

**Stop there and wait for Steve to choose a look.**

### Round 2: draw the chosen game
Wait until Steve has chosen **both** a loop and a look. Then use the redesign agent's final list. Draw the key moments:
the goal, the danger, the main choice, the reward and coming home. Also draw the main vehicle or platform from several
angles, with a person for scale. Finish with the main places and objects, and a one-page style guide.

### Check every image
- Make scenes at **1280×800** or larger in the same 16:10 shape. Check them at 1280×800. Outlines and design sheets can
  be any shape.
- Shrink each scene to 320×200. The main subject, the danger and the place to go should still stand out where the
  scene includes them.
- Check it in greyscale too. **Never use colour alone** to show danger or what something does.
- Movement should be clear through things like passing clouds, trailing cables or nearby objects. A still can only
  suggest movement, so say how it would work in the game.
- Leave the edges clear for the HUD, but don't add a HUD or lettering unless Steve asks.
- Show how it could work on the Deck with **simple shapes, reused materials and Lumen off**. Point out anything that
  looks costly, such as thick fog, lots of see-through layers or lots of small lights. Only a test in the game can show
  the real cost.
- Label each image as concept art, not a game screenshot.

**Keep a record for each image:** the file name, date, tool and version, prompt or method, any source images and their
licences, and the tool's terms. This matters most for AI-made images. If you haven't checked something, say so. Don't
use anything in the game or on the store page until the PM has checked the licences and added it to
`docs/licenses.md`. No art or sound has been added there yet.

---

## 9. How the work fits together

1. Both agents do Round 1 at the same time. Steve can pass ideas between them.
2. Steve chooses a **loop**, then a **look** that suits it.
3. The redesign agent writes the draft brief, test plan and final art list. **Steve approves them.**
4. The concept art agent draws the approved list.
5. The PM updates `docs/brief.md` and the backlog. If Steve says yes, a Dev checks the estimates and builds the
   smallest test with plain shapes. **The test doesn't wait for finished art.**
6. People play it, and Steve decides whether to continue, change it or stop.

**Each round, send Steve:** your recommendation, the work itself, what you assumed, what you didn't check and one
question with its choices.

## 10. Questions for Steve

Nobody needs these answers to start Round 1. Agents should **keep them open, not answer them for Steve.** When one
matters, ask Steve that question by itself, with choices.

1. What moment should players tell their friends about?
2. Should it feel mostly tense, adventurous, cosy or lonely?
3. Must it stay on a gas giant, or just somewhere in the sky?
4. Should players fly the main vehicle in first person, from outside or both?
5. How much should failure cost?
6. Should building be the main activity, or support the trips?
7. Is it a solo game? Multiplayer isn't in the old brief or the game. Adding it would be a big increase in work.

## 11. Screenshots and files

The screenshots are in the pack's `images/` folder. All are 1280×800. They're from different versions, so check the
notes before using one as a reference.

| Image | What it shows | Watch out for |
|---|---|---|
| `01-platform-sky.png` | The whole platform and sky | From 25 Nov, before the moving clouds. The balloon isn't shown |
| `02-on-deck.png` | The view on foot, with cloud wisps (F18) | The starter platform, with placeholder art |
| `03-build-wheel.png` | Building and pipes (F18) | Shows 10 pieces. There are now 12 |
| `04-pipe-label.png` | What's in a pipe and where it's going (F18) | Steve hasn't played this version |
| `05-helm-engine.png` | The helm and engine (F19) | The finished F19 engine panel, on a demo platform that's too heavy to stay up. That's why it's sinking |
| `06-engine.png` | The engine's propeller (F19) | Placeholder art |
| `07-towing.png` | Towing the wreck | From 25 Nov. The text is an old debug display |
| `08-near-crush-depth.png` | Just above crush depth | From 25 Nov. The text is an old debug display |

**If you have access to the project** (`F:\Dev\gasp-survivalcraft`), read these only when you need more detail:
- **Design and status:** `docs/brief.md` (the old design), `docs/backlog.md` (full history, some entries out of date)
  and `docs/agents/team-rulebook.md`.
- **Screen and controls:** `docs/ux/hud-spec.md` and `docs/ux/controls.md`. Both describe the earlier design and don't
  cover all the latest changes.
- **Deck speed:** `docs/perf.md`. Its Deck results are from before F18 and F19.
- **Art:** `docs/agents/art.md`, `docs/agents/art-rulebook.md` and `docs/licenses.md`. The first two are for making 3D
  models in the old style. For this job, section 8 comes first.

Don't use the unmerged F20 air study as a design goal. Steve chose not to merge it.
