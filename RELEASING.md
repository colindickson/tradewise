# Releasing Tradewise

Releases are built by GitHub Actions. Merging a version bump to `main` (or pushing a tag
such as `v0.19.0`) runs the lint
and tests, builds `Tradewise-v0.19.0.zip` (the `Tradewise` and `CraftOrSell` folders)
with the [BigWigs packager](https://github.com/BigWigsMods/packager) from `.pkgmeta`,
and publishes a GitHub Release with that zip and the changelog notes.

## Steps

1. Bump the version in all three places (CI checks they agree):
   - `Tradewise/Tradewise.toc`: `## Version: 0.19.0`
   - `CraftOrSell/CraftOrSell.toc`: `## Version: 0.19.0`
   - `CHANGELOG.md`: rename `## [Unreleased]` to `## [0.19.0] - YYYY-MM-DD`, add a new
     empty `## [Unreleased]` above it, and update the compare links at the bottom.
2. Check it locally (optional): `scripts/version.sh`, `scripts/test.sh`, `scripts/package.sh`.
3. Merge to `main`. The **Release** workflow sees that `v0.19.0` doesn't exist yet,
   runs the checks, creates the tag on that commit and publishes the release. Nobody
   needs to push a tag. (Pushing a tag by hand still works, and so does running the
   workflow from the Actions tab.)
4. Watch the **Release** workflow in the Actions tab. The zip appears on the
   [Releases page](https://github.com/colindickson/tradewise/releases).

A tag with a suffix, such as `v0.19.0-beta.1`, is published as a pre-release; its TOC
version must be `0.19.0`.

If the tag doesn't match the TOC version, or the changelog has no section for it, the
workflow fails before anything is published. Fix it on `main`; if a tag was already
pushed, delete it (`git push --delete origin v0.19.0 && git tag -d v0.19.0`) first.
A push to `main` that doesn't change the version does nothing, because its tag exists.

## Version numbers

- **Patch** (0.18.1): bug fixes only.
- **Minor** (0.19.0): new features, or a new file in the TOC (players must restart the
  game, not just `/reload`).
- **Major** (1.0.0): saved-variable changes that can't be migrated, or leaving beta.

When Forever's client build changes, update `## Interface:` in both TOC files.

## Building a zip by hand

`scripts/package.sh` writes `.release/Tradewise-<version>.zip` with nothing but bash and
zip. CI checks it holds exactly the same files as the packager's zip, so a file added
to a TOC but left out of `.pkgmeta` (or the other way round) fails the build. The Windows installer in
`installer/` installs the newest `Tradewise*.zip` from Downloads, so the release zip
works with it as is.

## Publishing to CurseForge, Wago or WoWInterface later

`.pkgmeta` is the standard config those sites' uploads use. Add the project ID to
`Tradewise/Tradewise.toc` (`## X-Curse-Project-ID:`, `## X-Wago-ID:` or
`## X-WoWI-ID:`), add the matching API key as a repository secret (`CF_API_KEY`,
`WAGO_API_TOKEN` or `WOWI_API_TOKEN`), pass it to the packager step in
`.github/workflows/release.yml`, and drop `-d` from its args.
