<!-- PM's note: Steve's words are saved exactly as written. If Steve changes any of this, add a new dated file. -->

# Steve's thoughts on version 6

After playing version 6 (`4948385` on `claude/playable-ship-v6-2aad30`), Steve wrote:

> Okay so the controls feel better. In the long run the teal outline should be replaced with a brighter asset or I'm thinking a sparkle? TBD. But the interactions are clearer now. I think the scoop should be deploy just extends to the full length and retract brings it in all the way. Allowing me to move it up down makes it so I don't have to move my ship.

**What this means:**
- **The one-key controls work.** Using things is clearer now.
- **The teal outline is for now.** Later it becomes something brighter: a brighter outline piece, or a sparkle on the
  thing you're about to use. Steve hasn't decided; the art list asks for a sample of each.
- **The scoop goes all the way out or all the way in.**
  - Using it lowers it to its full length, and using it again reels it all the way back.
  - There's no stopping it part-way and no up and down control.
  - **Why:** being able to set its depth means you don't have to fly the ship down to the heat. Flying to the heat is
    the best part of the game, so the scoop shouldn't replace it.
- **Not built yet.**

## More notes (2026-12-04)

After playing version 6 on the PC, Steve wrote:

> I'd like anything to be able to be set down anywhere, the crates keep telling me "no room". I also don't like that I can open a crate for food to do, what, just make me heavier? Crate items should be useful and I should be able to see what I have in the hold. I continue to advocate for a screen inventory screen. Build is semi awkward because I started from anywhere which means it didn't line up with the existing pipes. We need some sort of overall grid that things like pipes and rooms can align to so that we don't have a pipe be just a hair short.

**What this means:**
- **Anything can be set down anywhere.** Putting a crate down keeps saying "no room", and that has to stop. Steve
  later clarified this (below): you let go, and the physics drops it where it falls.
- **Every item in a crate must be useful.** Unpacking a food crate today only adds weight. Food, and everything else
  that comes out of crates, needs a real use in play.
- **You can see what's in the hold.**
- **Steve wants an inventory screen.** See the open question below.
- **One grid for building.** Pipes, rooms and other built things all snap to one shared grid across the ship. Then a
  pipe started anywhere still lines up with the pipes already there, and is never "a hair short". This also sets the
  size of the art pieces, so Art follows the same grid.
- **Not built yet.** Steve said more notes are coming.

**The PM's question:** [screens are rooms you walk to](2026-12-02-rooms-not-menus.md) said the stores screen belongs
to the store room, so should the inventory screen open from anywhere with a key, or only at the store room?

## Steve's answers (2026-12-04)

> It doesn't "find a spot" but we use the physics engine to just drop it down. Building things is allowed to be slightly different.
>
> For the question: 1 for now.

**What this means:**
- **Setting things down uses the physics.** When you let go of a crate or anything you're carrying, it simply drops
  where you are and lands wherever it falls: on the deck, on another crate, or rolling into a corner. There's no "no
  room" and no searching for a spot.
- **Building can work differently.** Built things, like pipes, rooms and machines, snap to the shared grid and may
  still refuse a spot that doesn't fit.
- **The inventory screen opens from anywhere with a key** (and a controller button), for now. It shows what you carry,
  the stores and the hold. Other screens, like the map, stay as rooms you walk to.

## Crate item uses (2026-12-08)

Dev E proposed: food (apples, fish, pumpkin) makes you "well fed" (faster, steadier, crates barely slow you); bottles
are lamp oil, a burst of heat for the tank; books are ship's manuals that speed up the forge. Steve wrote:

> 2: Drop books for now.

**What this means:** food and lamp oil are built as proposed. Books come out of the game for now, so no crate item is
left without a use.
