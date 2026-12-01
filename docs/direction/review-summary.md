# What the pivot reviews say

By the PM, 2026-11-30. This compares the independent Game Design review (branch `claude/review-game-design-f9724b`,
commits `a017aeb` and `f4852b9`), the independent Engineering review (branch `claude/review-engineering-c1b91f`,
commits `9d7cf4f` and `bffdad2`) and the PM's [earlier assessment](pivot-assessment.md). Steve approved
merging both reviews. **Nothing has been built or played.**

> **Steve's answers (2026-11-30)** are [saved word for word](2026-11-30-heat-and-lean.md). Where they differ from
> this page, **follow Steve's answers**:
> - **Heat:** players gather it from hotter air lower down, or make it later. They use it up, and pipes decide how to
>   share it between lift, the workshop, tools and engines. Pipes stay simple. **Steve still needs to confirm this
>   reading.**
> - **Lean:** the ship really leans. That can affect walking and the winch. Loose things slide, and cargo can go
>   overboard. This replaces the PM's picks below to keep floors level and only make cargo look like it's sliding.
> - **Next:** the [rules and pass marks](rules-plan.md) replace this page's plan and time estimates. Steve
>   has approved them, but **only test 1 can be built,** after Dev A checks the updated plan again.

## What the PM now recommends
**Make pipes, lift and weight the heart of the game.** Building and salvage decide where the weight is. Pipes send
limited warm gas to gas bags, which decide where the lift is. Too much weight makes the home sink lower. If weight
and lift don't line up, it leans. This fits Steve's decision better than the PM's earlier idea of building the game
around a bubble. The bubble could be an upgrade later, if Steve wants it.

## What all three agree on
- Don't bring the old physics simulation over. Use only simple rules that help the game.
- Each pipe line carries one named thing, and players can see where it goes.
- Show changes before players commit to them. Let players recover from mistakes.
- Start with one character, limited air on trips and a safety line. The skiff comes later.
- Run small throwaway tests, try them with new players, and don't let Next Fest rush the work.

**The PM and Engineering also agree** on Godot 4.7.2 and typed GDScript. One set of vessel data should control rooms,
pipes, weight and saves. Game Design didn't review the technology.

## Where they disagree

| Topic | Game Design | Engineering | PM now |
|---|---|---|---|
| **What pipes do first** | Share whole units of warm gas between bags and machines. Pipes and gas don't add weight | Move measured amounts over time. Pipes have no contents or a small fixed amount. Tank contents add weight | **Use Game Design's shared flow.** Leave room in the data for moving amounts, and test water and other heavy contents later |
| **What decides the lean** | How far apart the centres of weight and lift are, with three clear states | Total weight × that distance, or a richer rule | **Start with the distance between the centres,** because it's easier to show. With the same gap, a heavier home leans the same amount, so test whether that feels right |
| **What the lean does** | Slows the winch, then stops it. Loose cargo slides once | The whole inside view leans while floors stay level. Compare that with a gauge and real sloped floors. Start with cargo that only looks like it's sliding | **Lean the whole inside view, keep floors level, and slow or stop the winch.** Don't let cargo really move at first, because its weight could make the lean worse |
| **First test** | A simple playable version with eight new players | A rules test with no art, including damage and saves, then a tilt test | **A shorter rules test, then one simple playable version that includes the tilt test.** Test saves and damage before starting the real game |
| **When the home can move** | Tied up at first. Players earn short drifts, then steering | Leaves this to Steve and Game Design | **Earn short drifts early.** That fits Steve's 27 November decision better than the PM's earlier idea. It isn't needed in the first test |
| **The bubble** | Not at first. Could be an upgrade | A design choice for Steve | **Not at first** |
| **After a failed trip** | Keep small finds. Heavy ones wait at a marked spot | Not covered | **Use Game Design's idea, then test it** |

## Settle before building
- **Does the emergency bag count when working out the lean?** In Game Design's storm example, counting a bag at the
  middle changes the worst gap from **1.05 to 0.89**. That means the home leans but **doesn't strain**, so the rule
  decides whether the winch still works. The PM redid all the sums in the three examples. The others match, but for
  the burst pipe, the gaps 0.83 and 1.05 are only right if the emergency bag **isn't** counted.
- **How should flow work?** Decide who gets gas first, what happens when there isn't enough, and how quickly bags fill
  and empty.
- **Do pipes matter enough?** Three of the six choices in the boiler example meet the test's goal: level, and at
  height 0 or higher. They are leaving the scrap, stripping the boiler, or sending gas to the right bag. **Only the
  last one uses pipes.** The test needs just one of the eight players to change a flow, so **it could pass even if
  pipes rarely matter.** Set a separate, higher pass mark for pipes before testing.
- **Does it work without smooth shared flow?** If the simple rule works and pipes matter, don't add detail just
  because the data allows it.

## Code findings
The PM checked these in the code, but didn't run the game:
- **Connecting pipes can move weight instantly.** Contents are shared by how much each part can hold. The 400 kg tank
  example works if both tanks hold the same amount and nothing else is connected.
- **A top-heavy vessel can tip over.** When its weight is above its lift, the code removes all damping. Nothing
  limits the angle in that part of the code.
- **Pipe placement only works at one height,** and pipe ends connect without checking what they carry.
- **The player's weight updates once per frame and disappears when they leave the deck area.**
- **Removing a piece doesn't return its contents.** They go into a record that only a test reads. Returning them would
  be a new feature. The PM's assessment got this wrong, and it's now corrected.

The PM read the relevant code for each finding, but **not all the code around it**. The duplicate weight lists,
salvage changes, missing save system and other findings come from Engineering's review and weren't checked again.

**Also corrected in the assessment:** the gameplay code has **10,888** lines, not 10,864. The link about C++ now goes
to Godot's FAQ, which says C++ is "less easy to use" than GDScript or C#. The old page didn't say that.

## Suggested plan
**Steve needs to approve each step.** The times are guesses. They don't include decisions, holidays or waiting. They
combine the reviewers' estimates, and nobody who'd do the work has checked this version.

1. **Agree the rules on paper (3 to 5 days).** Steve decides the main rules. Game Design and Engineering settle the
   points above and agree pass marks, including one for pipes. UI/UX and Art check that everything can be shown clearly.
2. **Rules test, with no art (about 3 to 4 days).** Check building, undo, pipes, flow, weight, lift, lean and recovery.
   Run many random changes, plus mirrored, very long and top-heavy vessels. No weight may jump, be lost or be counted
   twice. **Leave saves and broken rooms for step 5.**
3. **Simple playable test (1 to 2 weeks).** Use Game Design's five-bay home and plain shapes. Lean the whole view,
   keep floors level, and include an option to reduce the lean. Test edges, ladders, aiming, gamepad and comfort.
   Compare it with a gauge. Try sloped floors only if the lean looks fake or Steve wants slopes to affect play.
   Docking comes later. This test uses a nearby wreck and a winch.
4. **Eight new players (3 to 5 days).** Run the test without explaining the game, then ask questions. If the result is
   "change", fix the weakest part and try eight new people. That takes about another week. If it still doesn't pass,
   go back to Steve with a different design. **That wouldn't remove the core mechanics.**
5. **If it works, plan the next tests:** saves and damage, the art on a Deck, then one short trip with two places to
   choose from. Agree exact limits and get approval for each one first. Art sketches can start earlier if Steve agrees.

Steps 1 to 4 come to about **3 to 5 weeks**, or **4 to 6** with a second round of players. The 10-week estimate in
the PM's earlier assessment covered a bigger first playable version, so **it doesn't apply to this plan**. This plan
doesn't include the demo, and there isn't a new estimate for one. **Don't use these times to commit to Next Fest.**

## What wasn't checked
- Nobody has tested how these rules feel, the leaning view in Godot or Deck speed.
- The reviewers wrote independently, but they may share the same blind spots. Their session notes say neither read
  the PM's assessment before committing its own review. The commit history fits that, but can't prove it.
- The PM checked the findings listed above and the C++ correction, not every code reference, Godot or Steam claim, or
  time estimate. No tests were rerun.
