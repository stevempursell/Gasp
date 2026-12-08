<!-- PM's note: Steve's words are saved exactly as written. If Steve changes any of this, add a new dated file. -->

# Steve's thoughts on version 4

After playing version 4 (`598cfea` on `claude/playable-ship-v4-4fb0be`), Steve wrote:

> v4 is in the right direction. Things I find clunky are that I can't just walk up/down a ladder and that I have to interact. I also don't think it's clear WHAT I can interact with, I think we need a glow or something or a certain color motif in all intractable items like valves and wheels etc. They blend in with the non interactive rigging. I think we've lost a little bit of the open/close things to manage the heat resource. I also dislike the flow of hitting E to get the workshop and then W and D to go through the options. I think I'd like anytime I interact with an item, it's a menu/overlay on the screen centered that I can navigate and interact with. And the game is running behind it or I can pause from the corner of any menu/inventory/popup screen. The strongest loop is still flying/getting heat. The scoop on a rope is interesting; I'd originally though maybe a scoop would be on the front of a ship and I'd fly into the heat, but your storms prevent that. At this point I think the gameplay fundamentals are on their way and we can dispatch Art to generate your asset list, dispatch a dev on the above feedback and another on integrating the artwork when the art is finished.

**What this means:**
- **Version 4 is going the right way.** The gameplay basics are getting there.
- **Ladders:** walk up and down a ladder just by pressing up or down. You shouldn't have to use the ladder first.
- **Make it clear what you can use.** Everything you can use, like valves and wheels, needs the same glow or colour so
  it stands out from the rigging, which you can't use. Right now they blend in.
- **Bring back opening and closing things to manage heat.** Some of that has been lost.
- **Using something opens a menu in the middle of the screen.** You move through it and choose from it. That replaces
  E for the workshop and then W and D to go through the choices.
  - The game keeps running behind any menu, stores screen or pop-up.
  - Each one has a pause button in its corner.
  - This fits [screens are rooms you walk to](2026-12-02-rooms-not-menus.md): you walk to the room, then use its
    feature to open the menu.
- **Flying and gathering heat is still the best part.**
- **The scoop on a rope is interesting.** Steve first imagined a scoop on the ship's front that you fly into the heat,
  but the storms prevent that. This is an observation, not a change to make.
- **Next:**
  - Art makes the pieces on [the art list](../archive/2026-12-08-art-rules/asset-list.md).
  - A Dev builds version 5 from this feedback.
  - Once the art is finished, another Dev puts it into the game. That replaces the earlier plan to put the first-pass
    art in after this play.
