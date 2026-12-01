<!-- PM's note: Steve's words are saved exactly as written. If Steve changes any of this, add a new dated file. -->

# Steve's eight decisions for test 1

After Dev A's plan check, the PM asked Steve to make eight decisions. Dev A's check is in
`prototypes/godot-rules-test/PLAN-CHECK.md`, on the unmerged branch `claude/godot-rules-test-0e6484`, in commit
`ff339a9`. The PM's picks were 1C, 2A, 3A, 4A, 5A, 6A, 7A and 8A, plus an extra solar example. Steve replied:

> Your picks but 6C

## What Steve chose

| | Choice |
|---|---|
| **1C: dives** | A dive only takes heat from bags connected to the store by pipes with open valves. Each of those bags loses the same percentage. The bags don't refill until the player presses **Rise**. Then they only refill through connected pipes and open valves |
| **2A: thick air at −5** | It adds only enough lift to stop the home at −5, acting at the middle of its current width. It counts as soon as the home is heading for −5 or lower. The starter home's weight of 10 can't be removed |
| **3A: sliding (test 1)** | Walls, railings and racks stop loose things, but other crates, machines and tied-down items don't. Dropping below 5° cancels a warning. At 10°, time already spent trembling counts towards a 1-second total. Dropping below 3° stops anything already sliding. **Decide whether crates block each other, and whether machines block them, before test 2** |
| **4A: speeds** | Height changes by up to 1 a second. Crates slide at 0.5 bays a second when leaning and 1 when straining. Test homes have up to 15 bays |
| **5A: pipes (test 1)** | Heat flows outwards from one store. Loops, branches that join back together and a second store aren't allowed, and the game says why. Test 1 only uses the built-in scoop |
| **6C: removing a bag** | Its heat goes into the store. **Any that won't fit is lost, after a warning.** Removing a bag still isn't allowed if it would overload the home. Players can't remove the store. Undo doesn't bring back lost heat or cargo, or reverse a dive. If it brings back a bag, the bag is empty. Undoing a new bag also removes it, so the same rules apply |
| **7A: recovery** | The 5-minute mark only covers homes with two bags, the built-in scoop and a weight from 10 to under 13. **Decide how extra bags and scoops work before test 2** |
| **8A: solar** | Correct the page and keep the numbers. Add the example with three boilers and two workshops, and have Dev A check it. Use sums only, without adding working solar parts. Also correct what the page says about running both machines |

## Later the same day: the updated plan is approved
Steve replied:

> Yes 1. But you gotta take a pause and find a way to communicate and design in terms that are legible and not get so
> hung up on numbers. For example the paragraphs about lift make no sense to a human: [Steve quoted the PM's paragraph
> about climbing into the sun.]

**This approves the updated plan, including the PM details.** Dev A checks it again. If there's nothing else for Steve
to decide, it builds **only test 1**. Its branch won't be merged, and nothing will be pushed. Test 2 needs a separate
yes. The PM paused to write [How it plays](how-it-plays.md) before giving Dev A the go-ahead. **It explains the game and
how to design it. It doesn't change test 1's approved rules.**

## What was approved before that
Steve chose these eight rules, but didn't answer the PM's second question about what happens next. The PM had said
that if Steve changed a pick, **Steve would see the updated plan before anyone built anything.** So **test 1 stays on
hold** until Steve approves [the updated plan](rules-plan.md) and Dev A checks it again. Test 2, merging and another
push still aren't approved.
