# Who's who, in the logbook

**First draft for Steve, 2026-12-13.** The cards themselves are written in [characters.md](characters.md).

## How it works for the player

The logbook gets a second page called **Who's who**. It starts with one card in it, the robot's, because he's the only one
you've met. The first time somebody talks to you, their card goes in. Nothing pops up and nothing stops you. The logbook
just shows there's something new in it, and it's there when you feel like looking.

You see the people you know as a row of faces, and picking one opens their card. People you haven't met aren't shown at
all, not even as a question mark, so it never looks like a list to finish.

## What's on a card

It follows the picture Steve sent: the person on the left, and on the right a dark slate card with a brass edge.

1. Their name, and their job under it
2. A short paragraph about them, 45 to 70 words
3. A little drawing on a scrap of paper of the one thing they're never without, with its name under it
4. **Good at** and **Afraid of**, one line each
5. **What they've told you**, which is everything they've said so far, newest first

The last one matters most for play, because it's where the lessons live from now on. If you skipped Josie explaining the
lever, it's on Josie's card, in her words. The "What you've been told lately" list on the front page can go back to being
news.

## What changes as you get to know them

One new sentence is added under the paragraph, at most twice for each person, and the old words stay. It should feel as if
somebody's written a bit more in. These are the first ones to do. The game already counts all of them except Odile's.

| Person | What has to happen | The new sentence |
|---|---|---|
| Greta | You've fitted your first room | She's started telling people which ship is yours. |
| Greta | The debt's paid (`flight.debt` is 0) | You don't owe her anything now, and she charges you less for it. |
| Marlow | First job handed in (`flight.standing` is 1) | Your name's in his book in ink. |
| Josie | You've been down to the second band (`flight.band_reached` is 2) | The blank bit on her chart's a little smaller than it was. |
| Josie | And the third (`flight.band_reached` is 3) | She's had to glue more paper on the bottom. |
| Elias | You've been struck and come home (`_told` has `struck`) | He asks you what the weather's doing now, and he listens. |
| Odile | You've sold her fish. This needs a small new count | There's a stool at the Kettle that's yours. |
| Doctor Sen | The job `first_filter` is done | She got your name right, and wrote it on a jar. |
| Old Tam | You've stopped at the raft after the third band (`flight.band_reached` is 3) | He says he taught you everything you know. |

Pell and Bess can wait until there's more for them to do.

## What would need painting, most needed first

Each person needs two pictures from one painting: the head and shoulders for the card, and the face cut from it for the cog
in the talking box, where it's only 64 pixels high. So the faces need to be clear, and different from each other, at that
size.

**Portraits**

1. **Josie Tuck.** She talks more than anybody, and she's the face in Steve's HUD picture. Red hair, goggles up, cream jacket
2. **Greta Hobb.** First person you meet. Start from person_12
3. **Elias Scrubbar.** Start from Steve's card. He needs a little standing figure as well, because nobody in the street fits
4. **Marlow.** Start from person_0
5. **Pell.** No picture to start from, so he needs a portrait and later a standing figure
6. **Odile.** Start from person_3
7. **Doctor Sen.** Start from person_6
8. **Bess Holloway.** Start from person_4
9. **Old Tam.** Start from person_11
10. **P4.RR.0T.** Already painted. He only needs placing on a card

With the first four done, everybody who speaks before you leave, and everything in the air, has a face.

**Objects**, as pencil drawings on a scrap of paper, so one style does for all of them

1. Josie: the chart with the blank bottom and the teacup ring
2. Greta: the folding rule with ships' names on it
3. Elias: the Iron Finch, his grabbing claw
4. Marlow: the ledger and the chewed pencil on a string
5. Pell: hand scales with a boiled sweet in one pan
6. Odile: the dented ladle
7. Doctor Sen: the jar with the crossed-out label
8. Bess: the child's mask with the apple patch
9. Old Tam: the height gauge with the stuck needle
10. P4.RR.0T: his lamp

**Later:** a light in the Watchtower's top window, and Bess and Tam on the raft.
