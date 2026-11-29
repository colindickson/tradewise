# Changelog

All notable changes to Tradewise are written down here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow
[Semantic Versioning](https://semver.org/).

To release, see [RELEASING.md](RELEASING.md). The section for a version becomes its
GitHub release notes.

## [Unreleased]

### Added
- GitHub Actions: lint (luacheck) and tests on every push and pull request, and a
  release workflow that builds `Tradewise-<version>.zip` and publishes a GitHub Release
  when a `v*` tag is pushed.
- The `CraftOrSell` stub addon is now kept in the repository and packaged with every release.
- Standard WoW addon repo files: `.pkgmeta` (BigWigs packager), `.luacheckrc`,
  `.editorconfig`, `.gitattributes`, and an `X-Website` line in the TOC files.

## [0.18.0] - 2026-11-29

### Added
- **Skill Road:** the Leveling view shows a profession guide's whole 1-300 route as one
  coloured strip, with trainer and pattern-vendor pins and Now / Next / Then cards.
- **Coach in the profession window:** GUIDE and NEXT badges in the recipe list, a progress
  bar with a Create button for the crafts you still need, skill-up toasts, and guide
  info on recipe tooltips. It can be turned off in Options.

## [0.17.0]

### Added
- **Leveling guides:** the Leveling view follows Wowhead's WoW Forever 1-300 guides for
  Tailoring, Leatherworking, Enchanting, Alchemy, Blacksmithing, Engineering, Cooking
  and First Aid, with a Guide column and a guide line that says what to craft next.

## [0.16.0]

### Added
- **Gathering meter:** gold per hour for your gathering, with Today and Farming tabs.
  Open it with `/tw gather` or ctrl-click the minimap button.

## Earlier versions

Versions before 0.16.0 (including the Craft or Sell releases) were not recorded here.

[Unreleased]: https://github.com/colindickson/tradewise/compare/v0.18.0...HEAD
[0.18.0]: https://github.com/colindickson/tradewise/releases/tag/v0.18.0
