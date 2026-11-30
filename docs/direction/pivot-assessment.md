# GASP: pivot assessment

2026-11-30, for Steve to review. It responds to [the new direction](2026-11-30-godot-direction.md) and
[reference 1](reference-1-vessel.jpg) and [reference 2](reference-2-seal.jpg).

**This is one review, not five independent ones.** The PM looked at each area in turn and wrote the whole document. No
agents were started, because Steve approves each one first. Section 9 suggests where a separate review would help most.

**Only documents and reference images were added or changed.** No code, builds or Godot project were started, and
nothing was deleted, archived, merged or committed. Everything recommended here is a proposal until Steve approves it.
Facts come from the repo, the two images or a linked source. **Game ideas are untested, and estimates are the PM's.**

> **Steve's answers (2026-11-30).** The rest of this page is the original assessment, so some of it is now out of date.
> - **Original Godot concept:** it was only an idea or a chat, so there's nothing to find. **Start from the new
>   direction.** This answers the missing-concept risk and that part of step 0.
> - **Backup:** Steve approved committing these documents and images, and pushing `main` and the F20 branch to the
>   private GitHub repo. F20 stays unmerged. Before the push, signed-out visitors couldn't see the repo, GitHub had
>   nothing newer, and scans found no passwords or keys.
> - **Separate reviews:** Steve approved independent Game Design and Engineering reviews later the same day.
> - **Core mechanics:** [pipes, weight and imbalance stay](2026-11-30-core-mechanics.md). This overrules the suggestion
>   in section 3 to leave out balancing the vessel. The single "lift" number there doesn't cover left-right balance.
>   Section 4's idea of keeping the vessel still and only swaying the artwork **also needs another look**, because
>   imbalance may need to affect play. The test plans in section 8 need to cover balance too.
> - **Reviews:** both are finished. See [the PM's comparison and new plan](review-summary.md), which replaces this
>   page's main game idea and suggested order. Three mistakes found by Engineering are corrected below: the gameplay
>   line count, the C++ link, and the claim that removing a piece returns its contents.
> - **Heat and lean:** [Steve's later answers](2026-11-30-heat-and-lean.md) add a heat loop and a ship that really
>   leans, with sliding cargo. They replace anything on this page that says otherwise.
> - **Still open:** everything else. Steve hasn't approved any building or agreed to the other recommendations.
> - **Images:** their hidden data has no location and says they were last saved by Picasa. That doesn't show who made
>   them or what licence they have.

---

## 1. Summary

**The new direction fits what Steve enjoyed and gives the game the goal it was missing.** Steve liked placing pipes,
wanted somewhere to go, and suggested risky trips to bring things back. All three fit a home that players improve with
what they find. The hard simulation doesn't need to come along.

**Main recommendations:**
1. **Make the breathable bubble the heart of the game.** Inside is warm, safe home. Outside, your air runs down.
   Growing the home means keeping a bigger bubble sealed. This links survival, building and exploring, and fits the
   name GASP. It's only in reference 2, so **Steve needs to confirm it.**
2. **Start fresh in Godot, next to the Unreal project.** Use typed GDScript. Rebuild the few rules the new game needs
   as simple ones, and don't bring over the physics simulation. Leave the Unreal work where it is.
3. **Keep the vessel still in the game's world and move the world past it.** Draw the swaying separately. This should
   make walking, building and collisions much simpler, and the test in section 8 will check it.
4. **Choose the art style using a small side-by-side test.** The direction asks for painterly storybook art, but the
   vessel in the references looks like pixel art. This choice affects nearly all the art, so make it early.
5. **Run two small, throwaway tests before building the game:** one for changing and walking through the vessel, and
   one for the art on a Steam Deck.

**The biggest risks:**
- **The project isn't backed up on GitHub.** In the copy of GitHub's history on this PC, GitHub has only the first
  commit. It wasn't refreshed for this check. The other **74 commits on `main`** exist only here, as far as we know,
  along with F20's 2 unmerged commits and the recent uncommitted documents. **Back these up before the pivot starts.**
- **We can't find the original Godot concept.** It isn't mentioned in the project files or commit messages. Nor are
  there any Godot project, script or scene files in any local branch's history. Searching past sessions for
  "Aetherdrift" and "gas giant" found nothing older that described it, though the search only returned a limited
  number of results. A search of the usual folders found one Godot project, and it was for Square One. If the original
  is somewhere else, it may change these recommendations.
- **Too much art.** A detailed home that keeps growing could need far more art than a small team can make.
- **Too many chores.** Adding systems one by one could bring back the complexity that wasn't fun.

### Where the direction needs a decision

| Question | Why it matters | Suggestion |
|---|---|---|
| **Is the bubble part of the game?** | Only reference 2 shows one. It decides where players can breathe | Yes, make it the main rule |
| **Painted or pixel art?** | The text says painterly, but the references' vessel and character look like pixel art | Test both. The PM expects painted to win (see Art) |
| **Can the vessel travel from the start?** | Steve said on 27 Nov that a moving platform should be **earned**. The new direction calls the vessel the player's transport, but doesn't say when it can travel | A slow, short-range vessel from the start. Players earn speed, range and depth |
| **One player or a crew?** | The direction says "crew **or** player" | One player for the first playable version |
| **How do players leave the vessel?** | On foot, on a line or in a skiff. Each needs different controls and art | Start on foot with a safety line. Steve's skiff could be the first big upgrade |
| **Do the old limits still apply?** | The old brief has Steam, the Steam Deck at 40 fps, gamepad first and one upfront price. Only the engine and view have changed for certain | Keep them, and drop the Unreal-specific parts |

"Ghibli-inspired" describes a feeling. For art instructions and public text, describe what we want, such as warm
light, everyday details and huge skies. Don't name the studio or copy its work. Don't reuse the references' ship name
(*The Pneuma Horizon*), drone, character, room layout, dome pattern, sails or HUD either.

---

## 2. What we have now

Checked in the repo on 30 November:

| Item | What's there |
|---|---|
| **Unreal game** | Everything up to F19 is on `main`. All 137 automated tests passed after F19 was merged. They weren't run again, because only documents have changed since |
| **Physics rules** | 5,411 lines, including headers. They don't use Unreal's game objects, but do use its basic maths, list and text types. F20 ran most of them outside Unreal using small stand-ins for those types. The towing rules weren't part of that test |
| **Gameplay code** | 10,888 lines of `.cpp` files for building, controls, the helm, sky, HUD and more. Headers aren't counted. Much of it is closely tied to Unreal's characters, 3D world, input or drawing |
| **Art and sound** | One playable 3D map, one capture map and one sky material. There's no finished art, and no sound |
| **Other work** | UX documents, 117 rulebook lessons, Deck results, the licence list and the backlog |
| **Not in the game** | Saving, storms, a skiff, crafting, inventory, rooms or progression |
| **Godot experience** | Square One uses Godot 4.7, has 114 GDScript files and no C#, and has Godot tests. It's separate from GASP. Only its settings and file names were checked. **Don't copy its code or art without Steve's OK** |
| **Godot on this PC** | Godot 4.7.2 is in the Downloads folder. It wasn't opened for this review |

---

## 3. Game Design

### 1. Understanding
The job changes from explaining physics to **making players care about a home**. Each system needs to make the home
feel more alive, make a trip more exciting, or make the next choice more interesting.

### 2. Reuse
**Keep these ideas, but rebuild them:**
- Placing pipes, with fewer rules.
- Bringing back salvage, air that runs down, deeper areas with more danger and reward, and changing weather.
- Removing a piece, a safety line and a clear way to restart. Getting back what a removed piece holds would be new:
  today it only goes into a record.

**Judge these once the loop is chosen:** the skiff, towing, and needs such as warmth, water and food.

**The PM suggests leaving these out of the first playable version:** gas mixtures, condensing, heat flow, balancing
the platform, altitude hold, the methane engine and realistic atmosphere numbers. Leaving them out of that test isn't
a final decision to remove them, and nothing gets deleted. They can stay as flavour, such as how a machine looks.

### 3. Changes
**Suggested loop:**

> **Spot** something → **sail** closer → **leave the bubble** and choose how much to risk → **bring it home** →
> **repair or build** → the home looks different, and you can **go further**.

| Pillar | How it supports the others |
|---|---|
| **Survival** | The bubble makes home feel safe. When something breaks, players need to repair it or go and find a part |
| **Building** | New rooms let players do more, but need a bigger bubble, power and lift. Growth is a choice, not just a reward |
| **Exploration** | The best parts are outside the bubble. Each trip has its own air limit, danger and haul |
| **Progress** | Finds become visible changes to the home. Those changes open new places, not just bigger numbers |

**Start with three simple needs for the vessel:**
- **Seal:** how big a bubble you can keep up.
- **Power:** what you can run at once.
- **Lift:** how much the vessel can carry.

Give the player one main need, **air**, and only use it up outside the bubble. Add another need only if testing shows
it creates interesting choices.

**Pipes:** each line carries **one thing**, starting with air or power. Players can see where it goes, and the machine
visibly turns on. There's no pressure or mixing. A broken pipe or bad layout should be something players can see and
fix.

### The first 30 minutes (untested)

| Time | What the player does | What they learn or feel |
|---|---|---|
| **0–3** | Wakes as the bubble flickers, patches a leak and sees the lights come back on | "This is my home, and I can save it" |
| **3–8** | Connects two pipes to restart an engine | Pipes make things happen |
| **8–12** | Sees two places to go: a nearby wreck, or one further away near a storm. Picks one and sails there | Somewhere to go, and a choice |
| **12–20** | Leaves the bubble on a safety line. Air runs down as the storm gets closer. Takes one more part, or goes home? | The main risk, and the first story to tell |
| **20–26** | Uses the finds to add a room. The vessel visibly changes | Trips make home better |
| **26–30** | The new room picks up a signal from deeper down. A repair needs a part from there | A reason to keep playing |

If players fail outside, they wake up at home without **that trip's haul**. They never lose the vessel or permanent
upgrades. This makes trips risky while keeping home a comforting place.

### 4. Risks
- **Upkeep feels like chores.** Problems should come from choices or events, not from bars that are always going down.
- **Cosy and dangerous pull against each other.** The bubble should make that contrast clear, but only testing will show.
- **Bigger homes become a nuisance.** Walking and repairs could take longer and longer.
- **Trips feel the same.** More rewards won't fix that. Each trip needs a different choice.

**Still open:** can damage to the bubble put the home in danger? Can players remove rooms safely? How much do they
craft by hand? Is there an ending?

### 5. Recommendations
Use the bubble, one player, three vessel needs and one main player need in the first test. **Continue if new players
can explain what to do next and choose to make a second trip without being asked.** The PM suggests five new players,
with at least four doing both. Five is only enough to spot obvious problems, so agree the target before anyone plays.

### 6. Dependencies
- **From Steve:** the bubble, how the vessel travels, how players leave it, and one player or a crew.
- **From Engineering:** what the vessel test shows about adding rooms.
- **From Art and UX:** whether problems are clear without lots of bars.

---

## 4. Engineering

### 1. Understanding
The job changes from simulating physics in 3D to building **a side-view home that can change, be lived in and be
saved**. The difficult part is making the rooms, walls, doors, pipes, walkable areas, art and saves all agree.

### 2. Reuse
| Can guide the new work | Would need a new version | Reconsider |
|---|---|---|
| Building rules: snapping, rotating, checking for overlaps, matching pipe ends, and choosing from a wheel with the stick | Walking, using things, saving, input, the HUD, the helm and drawing the sky. These rely on Unreal or 3D, or don't exist yet | Gas, heat, lift, altitude hold, engine and atmosphere simulation |
| Tested ideas, such as not losing resources, working at different frame rates and adjustable survival values | Pipe connections, rebuilt with one resource per line | The old rule that all gameplay must be in C++ |
| Ways of working: automated tests, repeatable screenshots, speed test routes and packaging checks | All scripts that run Unreal | The Unreal scenes and material, because Godot can't use them directly |

**The physics code could be moved, but that's no reason to do it.** Its core rules don't depend on Unreal's game
objects, so a Godot C++ add-on (GDExtension) is possible. Square One has no C# to share, and Godot's docs say working
this way is [less easy to use than GDScript or C#](https://docs.godotengine.org/en/4.7/about/faq.html).
Use C++ only if a measured speed problem needs it, or if we decide a tested rule is worth moving.

### 3. Changes: suggested Godot approach
1. **Setup:** put the Godot project in a new `godot/` folder in the same repo, alongside the Unreal files. Godot opens
   that folder as its own project, so it doesn't scan the Unreal project. This is easy to undo.
2. **Version:** plan around **Godot 4.7.2**, the latest stable version we found. It's from
   [18 August 2026](https://godotengine.org/download/archive/4.7.2-stable/). Version 4.8 is still being tested: its
   [first release candidate](https://godotengine.org/download/archive/) came out on 27 November. Check again when work
   is approved, then stick to one version for each milestone.
3. **Language:** typed GDScript, which also fits Square One's experience.
4. **Separate the vessel's data from how it looks:**
   - **Data:** rooms, equipment, pipe connections, condition and stored items. Give each item a permanent ID. Keep
     game rules here so they can be tested without opening a scene.
   - **View:** Godot scenes draw that data. They don't keep their own version of it.
   - **Changes:** check each change, then apply all of it or none of it. This should help prevent half-built rooms and
     lost items.
5. **Rooms:** place ready-made rooms on a grid, with marked places for doors, ladders, pipes and equipment. Generate
   the outer walls from the room edges, then add decoration. **Don't start with freehand building.** Decoration can
   hide the grid, so the vessel looks home-made.
6. **Movement:** keep the vessel and its collisions still. Move the clouds and places to visit past it. Sway the
   **artwork only**, with a way to turn swaying off. A nearby wreck slides in, then stops before players step across.
   This avoids carrying the player and equipment on a moving platform. Godot supports
   [moving platforms](https://docs.godotengine.org/en/stable/classes/class_animatablebody2d.html), so there's another
   option if the test fails. Check that swaying artwork doesn't look wrong against the still floors and the player's
   feet.
7. **2D or 2.5D:** start with layered 2D. Add depth using cloud layers, objects in front, lighting and small changes
   in scale. Don't use real 3D unless the art test shows we need it. Godot recommends
   [Parallax2D](https://docs.godotengine.org/en/stable/tutorials/2d/2d_parallax.html) for backgrounds that move at
   different speeds.
8. **Inside and outside:** use one scene with layers. Fade or cut away the outer wall, instead of loading a separate
   inside scene. Collisions stay the same.
9. **Camera:** close when walking, wide when building, and wider for the whole vessel. Set limits for each view, and
   don't let the camera jump when a room is added.
10. **Saving:** include version numbers from the first save. Store the vessel's data, not copies of Godot scenes.
    Keep an example of each shared save format, and test that newer builds can open it.
11. **Performance and controls:** aim for the old target of 40 fps at 1280×800 on the Deck, with full gamepad support,
    unless Steve changes it. Test the Windows version through Proton and a Linux version before choosing one. Compare
    Godot's ways of drawing 2D using the real art. Don't assume Square One's choice is right for GASP.

### 4. Risks

| Risk | What could go wrong | How to test it |
|---|---|---|
| **Changing rooms** | The player could be trapped, items lost or paths blocked | Add and remove rooms many times while things are in use |
| **Pipes** | Connections could differ from what players see | Break, move, save and reload. Compare the pipes shown with the saved connections |
| **Big art layers** | Large see-through clouds and big textures could slow the Deck or use too much memory | Use realistic art in the art test, and measure frame time and memory |
| **Lights** | [Larger lights cost more](https://docs.godotengine.org/en/latest/tutorials/2d/2d_lights_and_shadows.html). We haven't checked how many the Deck can handle | Add lights until frame time goes over the limit |
| **The bubble** | A large see-through effect could be slow or hide important things | Include it in the art test |
| **A large home** | More rooms mean more things to draw and update, and more complicated routes | Test a small, medium and deliberately oversized vessel |

### 5. Recommendations
Don't rewrite the Unreal game. After approval, run the **vessel test** in section 8. If it works, plan a small new
Godot version. Set a fixed size for the test, and **don't turn its throwaway code into the game by accident.**

### 6. Dependencies
- **From Game Design:** resource types, room rules and what players can do outside.
- **From Art:** one room size, wall shapes, texture sizes and how the bubble looks.
- **From UX:** camera distances, building controls and how to show problems.
- **From Steve:** the original Godot concept, if it exists, and approval to start the tests.

---

## 5. Art and Visual Design

### 1. Understanding
Art changes from making believable 3D equipment to **showing a home's story**. The vessel is the main character. It
needs to look good and clearly show rooms, routes, damage and progress.

### 2. Reuse
- **Use:** visible pipes, patched repairs, equipment whose job is easy to recognise, the size of the sky, and making
  depths look different. Keep the licence rules too.
- **For history only:** the Unreal shapes, beige sky and 3D scene. They don't set the new style.
- **Blender may help** with rough layouts or perspective. That doesn't mean the finished art should look like 3D
  renders.

### 3. Changes: suggested style
**What to learn from the references:**
- Warm rooms against a huge, cool and dangerous sky.
- Each room has its own colour and purpose.
- The machinery is detailed, but the character stands out against it.
- Wear, repairs and belongings show that people live there.

**How to make it GASP's own:** the references show a ship with sails and a wheel. Instead, try an uneven **home grown
from salvage**. It could be a small core hanging from mismatched lift cells, with rooms added in different directions.
Avoid the references' pointed ship shape, sails, glowing six-sided dome and room order. The bubble could be a thin
film that ripples and catches the light, held up by machines players can see. These are ideas to explore, not final
designs.

| Part | What to aim for |
|---|---|
| **Vessel** | Clear shapes first, then patched metal, timber and canvas. New additions look new, then pick up signs of use |
| **Rooms** | Each has a clear shape, a main light and one object that shows its purpose. Save fine detail for where players look most |
| **Characters** | Clear shape, hands and tools. Walking, repairing, carrying and struggling outside each look different |
| **Machines** | Each has a visible input, working part and output. Show off, on and broken with movement, shape and light |
| **Clouds and weather** | Big painted shapes in separate layers. Calm, changing and stormy skies use different shapes as well as colours |
| **Places to visit** | Recognisable from far away. Objects show who lived there and what went wrong |

**Painted or pixel art?** The PM expects **painted art with movable parts** to suit this game. The camera moves in and
out, the vessel sways and parts can be reused in movement, all of which can be awkward with pixel art. Painted art can
also look blurry up close or use a lot of memory. Pixel art may be crisper and closer to the references. **Make the
same small scene in both styles, then decide from the results.**

**Keep the amount of art manageable:**
- Use **one room grid**, shared walls and floors, and separate outside edges and corners.
- Build equipment from reusable parts, with variations in colour, wear, light and patches.
- Use separate body parts for most character movement. Draw special movements frame by frame only when needed.
- Build skies from a small set of cloud layers, with changes in colour, speed, light and weather.
- Save one-off details for places that tell a story or mark a big upgrade.

**Suggested limits for the first playable version:** 1 character, 4 room types, about 20 outside pieces, 30 props, 1
wreck and 1 sky in calm and stormy versions. **These are limits for planning, not time estimates.** Time one finished
example of each before agreeing to the full set.

**Movement, light and depth:** use passing clouds, loose cloth, cables and light to suggest movement while the vessel
stays still. Keep important paths clear of objects in front. Godot's 2D lights can use
[extra texture maps to suggest depth](https://docs.godotengine.org/en/latest/tutorials/2d/2d_lights_and_shadows.html),
but each map means more art. Use them only if the art test shows a clear benefit.

### 4. Risks
- **Every room combination needs its own art.** Reused walls and parts must work together without special versions.
- **Detail hides the game.** Too much of it could hide the character, paths, pipes and damage.
- **The rooms, characters and sky don't match.** Agree how they fit together before making lots of art.
- **It ends up too close to the references or another creator's work.** Compare designs with them at each review.
- **We don't know where the references came from.** Some HUD text is garbled, which can happen with AI-made images,
  but doesn't prove it. Find out who or what made them, and their terms, before sharing them publicly or using them in
  an outside tool.

### 5. Recommendations
Start with small outline sketches of the vessel, then a one-page style guide. If Steve approves, make the side-by-side
art test. Choose the style by **how it looks, how easy it is to read, how long it takes to make and how well it runs on
the Deck**, not by a still image alone.

### 6. Dependencies
- **From Steve:** the bubble, the overall feel and where the references came from.
- **From Game Design:** the first four rooms and the first trip.
- **From Engineering and UX:** grid size, camera distances, layer order and texture limits.

---

## 6. UI/UX

### 1. Understanding
UX changes from explaining numbers at a helm to **letting the home show players what's happening**. Players should
notice a problem, find it and know how to respond.

### 2. Reuse
- **Keep the rules:** gamepad first, prompts that match the device in use, plain words, text that fits and warnings
  in priority order. Don't rely on colour alone.
- **Adapt:** the build wheel, controls card, pipe descriptions and end screen.
- **Don't carry over:** the 3D crosshair, helm gauges and first-person layouts.

### 3. Changes

| Information | Where it appears |
|---|---|
| **Vessel** | In the home first: lights, sound, leaks, machine movement and the bubble's edge. A whole-vessel view marks problems with icons |
| **Air** | Hidden indoors. Large and clear as soon as players go outside, with "head back" warnings that take the distance home into account |
| **Using things** | One short prompt for the chosen object. The game picks objects by distance and direction, and players can switch between ones close together |
| **Inventory** | What players carry shows in their hands or pack. A full list opens at storage. During trips, show how full the pack is |
| **Crafting** | At a workbench, show what it makes, what's missing and where players might find it |
| **Building** | Pause dangers in the first test. Show valid spaces, snapping, costs, and the effect on seal, power and lift before players confirm |
| **Navigation** | Visible landmarks first, with a map room or chart when needed. Don't keep a minimap on screen in the first test |

**Choose room pieces with the build wheel if it still suits the number of choices.** On a gamepad, the stick moves
between valid places, not a free mouse pointer. The bumpers can turn a piece if turning is useful, and the game should
explain why a piece doesn't fit. Keyboard and mouse must be able to do everything too, but don't have to use the same
buttons.

**Camera:** a detailed home and a small character both need to be readable at 1280×800. Use the close, building and
whole-vessel views. Important choices must never depend on tiny details. Include options to turn off vessel swaying,
camera shake and lightning flashes.

### 4. Risks
- **The character or prompts get lost against the detailed rooms.**
- **The art alone doesn't make warnings clear.** Add an icon, sound or short message to anything urgent.
- **Several objects overlap,** so the game picks the wrong one.
- **Building on a gamepad gets slow** as the home grows.
- **Pausing for building takes away the tension.** Test this before making it a permanent rule.

### 5. Recommendations
Plan four moments first: **fixing a leak, placing a room, deciding to head home, and finding a problem in the
whole-vessel view.** Sketch each one at 1280×800, with and without extra UI. Check text at its real size, using the
project's margin rules: 16 px at the sides, 10 px at the top and bottom, and 12 px between pieces of text. Ask new
players what they'd do **before** explaining anything.

### 6. Dependencies
- **From Game Design:** actions, resources, failure rules and building rules.
- **From Art:** the character's size, what stands out and how damage looks.
- **From Engineering:** camera distances, how objects are chosen and which input devices it supports.

---

## 7. QA and Production

### 1. Understanding
QA changes from checking physics numbers to checking that **the home always works and players understand it**. Testing
must cover many vessel layouts, saves, controls and art performance. It also needs to find out whether the game is fun.

### 2. Reuse
**No current test can run in Godot as it is.** The tests run in Unreal's test system. Keep them with the Unreal
project, and use them as a guide to what's worth checking. This is a first sort **by test group**. It doesn't replace
checking each test.

| Tests | How they help |
|---|---|
| **50 to review first** | Building (9), input (8), HUD (12), survival (9), failure (4), screenshots (3) and performance (5). Only write new versions of the checks the new game needs |
| **28 that depend on the new design** | Towing (9), sky (6), player (4), engine play (4), helm (2), rig (2) and safety line (1). Some ideas may stay, but not the old 3D expectations |
| **58 physics tests to keep for reference** | 49 simulation tests and 9 that check systems together. Some ideas, such as never losing resources, are still useful. The old physics numbers shouldn't set the new game's rules |
| **1 start-up test** | Replace with a simple check that the Godot project starts |

That covers all 137. The licence checks, "once per place" testing rule, plain-language rules and useful lessons still
apply. Unreal-only lessons stay for the Unreal project, but shouldn't be used as Godot rules.

### 3. Changes
**Milestones:**
- **The Unreal float test has answered its question:** Steve said no. That also settles F15's main question, but the
  backlog still shows F15 as open. Change that only once the new plan is agreed. F20 has finished, isn't merged, and
  shouldn't affect this plan.
- **Review the old plans.** They cover saving and credits, the demo, Early Access and team sizes. Don't assume they
  still apply.
- **Recheck in the new game:** movement, using things, gamepad and keyboard, text at 1280×800, saving, failure,
  accessibility, Deck performance, long play sessions and packaged builds. Old Unreal results can't answer these.

**Next Fest:** [Valve lists](https://partner.steamgames.com/doc/marketing/upcoming_events/nextfest/june_2027) **14–21
June 2027**, and registration closes on **25 April at 11:59 pm Pacific**. That's about 21 weeks away. Each game can
only take part **once**. Everything required must be sent for review by **24 May**. To have the demo live when the
press preview starts, send the demo and store page by **10 May**. The store page must be public and the demo playable
when the event begins. The full game can't release until after the event ends. Valve plans another Next Fest in
October 2027. The PM checked these details on Valve's English page on 30 November. Check again before registering, in
case they change.

### 4. Risks
- **There's no GitHub backup of the Unreal work.** See section 1.
- **The June date puts pressure on the team to settle for a weak demo.** Treat June as a choice, not a promise.
- **Tests can pass when the game isn't fun.** Keep the results for "it works" and "players want another trip" separate.
- **Room layouts multiply.** Test a planned set and many random layouts. If one fails, save it so we can repeat it.
- **Old documents disagree.** Agents could follow the old Unreal brief by mistake. The old brief and the first pivot
  brief now have a warning at the top. **Update the role guides before any team uses them.**
- **Licences:** record where all art came from. Godot's licence text, or an accepted link to it, must be
  [included with the game](https://godotengine.org/license/). Some of the other software included with Godot needs its
  own credits. Check the exact list for the version and build we use.

### 5. Recommendations
Back up first. Review the plan at each checkpoint in section 8. Choose a Next Fest only after new players have tested
the first playable version, and **don't register before then.** For each playable version, record the commit, build,
Godot version, device, controls, results and anything not checked. Test once per place: the Dev's clean test run on
the branch, then the full tests after each approved merge. If Steve agrees, use a small set of fast tests on every
change, and save longer layout, play and Deck tests for the checkpoints.

### 6. Dependencies
- **From Steve:** a backup decision, checkpoint decisions and permission to change the milestones.
- **From every area:** a short list of what "done" means, how it will be tested and what isn't included.

---

## 8. Suggested order of work

**Nothing here is approved.** Steve decides at each checkpoint. The time limits are the PM's **maximums for planning**.
They haven't been checked by the people doing the work, and don't include waiting or holidays.

| Step | Work | Needs first | Steve decides |
|---|---|---|---|
| **0. Protect the work** (about a day) | Back up `main` and F20 without merging F20. Find the original Godot concept. Decide what to do with the uncommitted documents | Steve's OK for the backup | Is everything safe, and have we found the original? |
| **1. Agree the plan** (up to 1 week) | **Game Design:** the loop and first 30 minutes. **Art:** vessel outlines. **UX:** the four key moments. **Engineering:** a plan for the vessel's data and the tests. **QA:** what counts as a pass. All on paper | Step 0 and answers to the main questions | Approve the plan, the question each test answers and who does the work |
| **2. Two small tests** (up to 2 weeks) | **Vessel test:** walk inside, add and remove a room, connect a pipe, save and reload, and have a wreck come alongside. Use plain shapes. **Art test:** one small scene in both styles, with a bubble, layered clouds, storm light and a character, tested on the Deck | Step 1 approval. Art and Engineering agree the room size, camera distances and layers before either test starts | Choose the art style. Go ahead, change the approach or stop |
| **3. First playable version** (up to 6 weeks) | One short trip: fix the bubble, go out, choose when to come back, and add a room. It covers the first 30 minutes, but may play faster. No extra systems | Both tests, and a fixed list of features and art | Is it ready for new players to try? |
| **4. Test with new players** (about 1 week) | Watch at least five people play without explaining the game. Check Deck speed, gamepad, saves and text | A stable step 3 build, and pass marks agreed in step 1 | Continue, change it or stop. Also decide whether either Next Fest is realistic |
| **5. Plan the demo** | Use the test results and real art times to set the demo's size and the next plan | Approval at step 4 | Approve the next phase |

Added together, the limits for steps 0 to 4 come to **just over 10 weeks of work**. If it started straight away with
no waiting or breaks, it would finish in **early to mid-February**. That's before Next Fest registration closes, but
it doesn't prove there'd be enough time to make the demo.

**How the areas depend on each other:**
- **Game Design** decides which rooms, resources and dangers the other areas need.
- **Engineering, Art and UX** agree one **room guide** before step 2. It covers room size, doors, pipe points, the
  character's size, camera distances and layer order. Without it, their work won't fit together.
- **Art** needs the vessel test results before making lots of outside pieces. **Engineering** needs realistic art
  before making performance claims.
- **QA** helps set the pass marks before each test, not after.

### What each test needs to show

**Vessel test:** agree the exact numbers in step 1. The PM suggests:
- 200 random building and removing changes cause no trapped player, lost items, broken path or wrong pipe.
- Saving and reloading brings back exactly the same vessel each time.
- All actions work on both gamepad and keyboard and mouse.

**Art test:**
- The same scene is made in both styles, using comparable detail and camera distances.
- The time to make each piece is recorded, including a small change made after the first version.
- On the Deck, the scene holds 40 fps at 1280×800. Use a planned route, and record its slowest frames and its memory use.
- People can find the character, the way home and the damaged machine without being told.

---

## 9. Should other teams review this?

Steve asked for independent reviews, and this document doesn't replace them. **The PM suggests reviewing this version
first, then starting two separate read-only reviews, if Steve agrees:**
1. **Game Design:** challenge the bubble, the first 30 minutes and whether the loop is fun enough to repeat.
2. **Engineering:** challenge the plan for rooms and movement, and check what can be reused.

They should read Steve's direction and the project files, and write down their own conclusions, **before reading this
assessment**. Otherwise they may just agree with it. Art, UX and QA could follow once the main game rules are agreed.
Starting all five now would cost more, and three would be guessing at answers that depend on the first two. If Steve
wants all five independent reviews at once, we can still do that.

---

## 10. What wasn't checked
- **Nothing was built, run or played.** We haven't proved that the Godot approach works, the Deck can handle this art,
  the game is fun or the time estimates are realistic.
- **Code:** it wasn't reviewed line by line. The reuse advice is based on its structure, its links to Unreal, its size
  and earlier results. Each test group was sorted by name, not by reading every test.
- **Searches:** the search for the original concept covered this repo's local branches, past sessions, and Godot
  projects and game names in the usual folders. It didn't cover every drive, cloud account, device or private chat.
- **GitHub:** the backup warning uses the copy of GitHub's history on this PC. It wasn't refreshed.
- **Godot:** the facts come from search results that summarised official pages. The PM didn't open those pages or try
  the features. Only the Next Fest dates were checked on the official page. The search didn't find light limits, which 2D drawing method to use, or Linux and Deck export
  advice. **Check those before relying on them.**
- **References and names:** where the images came from, who owns them and whether they're similar to other work
  weren't checked. Nor were possible title clashes.
