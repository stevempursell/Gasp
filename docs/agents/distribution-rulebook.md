# Distribution rulebook

Read with `team-rulebook.md`. Entry format: the rule; **Why**; **How to apply**; **Source**.

### Throw away local edits before checking out a tag
- **Why:** Square One's Mac kept re-imported files that blocked checkouts.
- **How to apply:** `git restore .` first. If git refuses because untracked files are now tracked, clean only that
  folder.
- **Source:** Square One lessons, 2026-11.

### Never commit from the build folder
- **Why:** one source of truth: the PC's `main`.
- **How to apply:** the build folder only checks out and builds.
- **Source:** Square One lessons, 2026-11.

### Check the build before uploading
- **Why:** a wrong version or a missing plugin is hard to take back once players have it.
- **How to apply:** confirm the version number, that Steam integration is in the package, and that the credits screen
  shows the licences. Upload to a private branch first; Steve sets it live.
- **Source:** Square One lessons, 2026-11 (adapted for Steam).

### Steve signs in personally
- **Why:** sign-ins and approvals are Steve's.
- **How to apply:** ask Steve to sign in to SteamCMD and Steamworks; never type or store credentials.
- **Source:** PM brief, 2026-11-24.
