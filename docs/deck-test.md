# Running the F14 test build on the Steam Deck

> **Out of date (2026-11-30).** This is from the old Unreal first-person game, kept as a record. GASP is now a Godot
> side-view game: follow [Steve's Godot direction](direction/2026-11-30-godot-direction.md) and the newest notes in
> `docs/direction/`.

This is for Steve. It takes about 20 minutes, most of it copying. The game plays a fixed two-minute route by itself
and writes its frame times to a file, which you bring back to the PC.

## Before you start

- **Account:** your own Steam account on the Deck. Nothing is bought, uploaded or signed into: the game is added as a
  "non-Steam game", which is a shortcut on the Deck only. You can remove it afterwards (it can be undone completely).
- **Build:** the folder `F:\Builds\gasp-f16-deck\Windows\` on the PC (about 1 GB). It is a Development build of
  main with F16, Windows only, with the Visual C++ runtime included; the Deck runs it through Proton.
- **Desktop Mode** is needed to copy the folder and to add the game. Hold the power button, choose **Switch to
  Desktop**. To go back, double-click **Return to Gaming Mode** on the desktop.
- **Nothing in these steps can't be undone.** Deleting the folder and the shortcut removes everything.

## 1. Copy the folder to the Deck

Recommended: **a USB stick**. It needs a USB-C plug (or a USB-C adapter) and the exFAT format, which both Windows and
the Deck read.

1. On the PC, copy the whole `F:\Builds\gasp-f16-deck\Windows` folder onto the stick.
2. On the Deck, in Desktop Mode, plug in the stick. Open **Dolphin** (the file manager: the folder icon on the task
   bar) and click the stick in the left-hand list.
3. Copy the `Windows` folder into your home folder under `Games`, so it ends up as
   `/home/deck/Games/gasp-f16-deck/Windows/`. (Make the `Games` and `gasp-f16-deck` folders with right-click → **Create New** →
   **Folder** if they don't exist.)

If you'd rather use the network: share `F:\Builds\gasp-f16-deck` from Windows (right-click → Properties → Sharing), then on
the Deck in Dolphin type `smb://<your PC's name>/gasp-f16-deck` in the address bar and sign in with your Windows account
there yourself. Copy the `Windows` folder to the same place as above.

## 2. Add it to Steam as a non-Steam game

Still in Desktop Mode:

1. Open **Steam** (the icon on the desktop). Choose **Games** → **Add a Non-Steam Game to My Library…**
2. Click **Browse…**. Change **File type** at the bottom to **All Files**, then go to
   `/home/deck/Games/gasp-f16-deck/Windows/` and pick **`Gasp.exe`**. Click **Add Selected Programs**.
3. In the library, right-click **Gasp** → **Properties…**
   - **Compatibility:** tick **Force the use of a specific Steam Play compatibility tool** and pick
     **Proton Experimental** (or the newest numbered Proton). This menu only appears once the game is in the library.
   - **Launch options:** type `-GaspBench`
4. Close the window and return to Gaming Mode.

## 3. Run the benchmark

In Gaming Mode:

1. Press **…** (Quick Access) → **Performance** (the battery icon). Leave **Framerate Limit** off. Set **Refresh
   Rate** to **40 Hz** if you want, or leave it at 60. Either way the game caps itself at 40.
2. Find **Gasp** in the library (under **Non-Steam**) and press **Play**.
3. Leave the Deck alone for about two minutes. You'll see the deck, the helm view, a dive, a tow and the build wheel,
   each for about 20 seconds, then the game quits by itself back to the library. The first launch takes a minute
   longer while Proton sets up.
4. Run it **a second time** the same way. The first run on Proton includes shader compiling; the second shows the
   steady state.
5. Optional, for headroom: change the launch options to `-GaspBench -BenchUncapped` and run once more. This removes
   the frame cap so we can see how much spare time each frame has. Put the launch options back to `-GaspBench`
   afterwards (or to nothing to play normally).

If the game shows a black screen or closes at once, add `-dx11` to the launch options (`-GaspBench -dx11`) and try
again, and tell us it was needed.

## 4. Where the results are

In Desktop Mode, in Dolphin, the results are in:

`/home/deck/Games/gasp-f16-deck/Windows/Gasp/Saved/Benchmark/`

Each run writes two files with the date in the name: `bench-<date>-deck.csv` (the numbers) and
`bench-<date>-deck.txt` (a short summary you can read). The `-BenchUncapped` run ends in `-deck-uncapped`.

The game's log is `/home/deck/Games/gasp-f16-deck/Windows/Gasp/Saved/Logs/Gasp.log`.

The summary's first lines should say `Profile: deck (SteamDeck=1 in the environment …)` and `Under Proton: yes`. If it
says `normal`, the Deck wasn't detected; tell us.

## 5. Send them back

Copy the whole `Benchmark` folder and `Gasp.log` onto the USB stick (or through the network share), and put them on
the PC in `F:\Builds\gasp-f14-results\`. Then tell the PM they're there. The PM passes them to a Dev, who adds the
Deck's numbers to `docs/perf.md`.

## Afterwards

To remove everything: in Steam, right-click **Gasp** → **Manage** → **Remove non-Steam game from your library**, then
delete `/home/deck/Games/gasp-f16-deck` in Dolphin.

## Playing it by hand

With no launch options the build starts in the float test on the deck, with the Deck graphics profile on. It's a
Development build: the console opens with the `~` key on a keyboard, and `gasp.Deck` there tells you which profile is
on.
