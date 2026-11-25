# Releases

The PM owns this file and the release log at the bottom.

## Version rules

- Plain `MAJOR.MINOR.PATCH`.
- **Only store builds bump the version and get a `v` tag** (`v0.1.0`). Store builds are Steam releases: the demo,
  Early Access updates and later 1.0.
- **Test builds are dated dev builds** of the current `-dev` version (`0.1.0-dev, build 2026-12-14`). No tag.
- `main` runs ahead of every build. Nothing is pushed until Steve says "push".
- The current version is **0.1.0-dev**. No store release yet.

## Where builds go

| Build | Where | Who sees it |
|---|---|---|
| Dev build | Steve's PC; private test location (to decide: a password-protected Steam beta branch or the private itch.io page) | Steve and testers only. Never linked from the site, the store or social posts, and never called a demo or an alpha |
| Demo | The Steam demo app | Public, for Next Fest |
| Early Access | The Steam app, default branch | Public |

## Saves carry over

Every store release adds a saved game to `tests/saves/<version>/`. Every later version must load all of them, and a
test checks it. An update never wipes a player.

## Store release checklist

1. Set the version in the project settings and raise the build number.
2. Make that version's test save and add it to `tests/saves/`.
3. Run every test suite headless. All pass.
4. Check the licences list and the in-game credits screen against `docs/licenses.md`.
5. Write the release notes (player-facing, written like a person talking).
6. Commit "Release X.Y.Z", tag `vX.Y.Z`.
7. Push, only on Steve's word.
8. Distribution checks out the tag in its own build folder, builds, and uploads with Steve signed in to Steamworks.
9. Log the build below.
10. Start the next `-dev` version on `main`.

## Dev build checklist

1. Run every test suite headless.
2. Build from `main` with the date as the build label.
3. Log it below.

## Release log

| Date | Version | Build | Commit | Where | Notes |
|---|---|---|---|---|---|
| | | | | | No builds yet |
