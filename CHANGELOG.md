# Changelog

All notable changes to Tradewise are written down here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow
[Semantic Versioning](https://semver.org/).

To release, see [RELEASING.md](RELEASING.md). The section for a version becomes its
GitHub release notes.

## [Unreleased]

## [0.20.1] - 2026-11-30

### Fixed
- **Baganator: bag markers no longer linger on empty slots.** Baganator hides its corner
  widgets on every redraw and skips empty slots, but the green glow was drawn on the item
  button, so it stayed after you sold or moved the reagent (and when you turned the widget
  off). The glow now lives inside the corner widget and comes and goes with it.
- **BetterBags: marks are cleared when a button goes back to BetterBags' pool**
  (`item/Clearing`), so a reused button never shows an old mark.
- **Square minimaps (ElvUI's default, and other minimap addons):** the minimap button now
  follows the minimap's shape (`GetMinimapShape`, the convention LibDBIcon uses) instead of
  floating inside a square minimap's corners.
- **Bag marker glow fits the button size** of addons that let you resize slots (ElvUI,
  Bagnon), instead of keeping the size the button had the first time.

### Added
- `/tw debug` lists the bag addons that are loaded and whether Tradewise's markers hooked
  into each one, and says when ElvUI is loaded and which minimap shape it reports.

## [0.20.0] - 2026-11-30

### Changed
- **Weekday patterns are only claimed when they beat the noise.** Each weekday now uses the
  median of its days, and a shuffle test (200 random relabellings) must say the weekdays
  differ more than chance would make them; the best and worst must also differ by 3%. In
  simulation with no real pattern, false claims fell from about 99% to about 4%. The chart's
  "Prices peak on..." note and best-day highlight follow the same test.
- **"High" and "low" are measured against each item's own wobble.** Today's price is scored
  as a robust z-score (distance from the median in usual daily swings) instead of a fixed
  +-10%, so items with big swings stop crying wolf and steady ones get flagged on small moves.
- **One price per day no longer depends on how often you scan.** A day with logged prices
  uses their median, not the lowest, which made heavily scanned days look cheap.
- "Last 7 days up/down" is shown only when the move passes a shuffle test, and the 7-day
  sparkline change compares three days at each end instead of two single days.
- The gathering meter values loot at each item's median price over the window (the old
  filtered mean ran about 13% high when a few odd days slipped under its 3x filter).
- **Sale rates are per day listed.** Your own rate counts the days you had the item up,
  including the wait before your first sale, so it no longer reads high.
- **Market sales are split by your share.** A rate from Auctionator's counts is your share
  of the market (your part of what's listed, or an assumed share you can set in Options,
  25% by default). From your bags, gold per day is also capped by what your mats can make.
- **Profit per craft includes the expected relisting cost** (deposits lost to expiries per
  sale), so the per-craft and gold-per-day columns agree.
- **"Sells for" uses what your sales actually fetched** once you've sold an item 3 times:
  the auction price times the median of sale price / auction price when you posted
  (undercuts included). It can be turned off in Options.
- Sell-through no longer counts a cancel as a failed sale (cancelling to repost is normal);
  the cancel's deposit still counts as lost.
- Vendor prices are saved per character, keeping the cheapest vendor seen, so a reputation
  discount isn't overwritten by a full-price vendor and doesn't leak to alts.

### Added
- **Days left** column in the Queue view: how long what you have and have listed takes to
  sell at your expected rate.
- Margin chart: "steady" or "risky: swings more than it earns", from the margin's mean
  over its standard deviation.
- Reagent tooltips suggest stocking up when a reagent is well below normal (z of -1.5 or
  less) and its price history shows it usually recovers within a week.
- GitHub Actions: lint (luacheck) and tests on every push and pull request, and a
  release workflow that builds `Tradewise-<version>.zip` and publishes a GitHub Release
  when a `v*` tag is pushed.
- The `CraftOrSell` stub addon is now kept in the repository and packaged with every release.
- Standard WoW addon repo files: `.pkgmeta` (BigWigs packager), `.luacheckrc`,
  `.editorconfig`, `.gitattributes`, and an `X-Website` line in the TOC files.

### Fixed
- The margin chart no longer carries a reagent or crafted-item price forward for more
  than 3 days, so a price from weeks ago can't set today's margin.
- The craft queue no longer treats what a vendor pays you as a price you can buy at,
  honours a typed price on a vendor item like the rest of the addon, and plans random-yield
  intermediates on the minimum yield so it never makes too few.
- Today vs normal compares only an auction price with auction history (not a typed or
  vendor price).
- A craft whose result has no price is no longer marked "certain".
- Sale mails: the item count is read from the right field of the invoice, and the sale
  price is saved for the realised-price calculation. Postings now record how long they run.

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

[Unreleased]: https://github.com/colindickson/tradewise/compare/v0.20.1...HEAD
[0.20.1]: https://github.com/colindickson/tradewise/compare/v0.20.0...v0.20.1
[0.20.0]: https://github.com/colindickson/tradewise/compare/v0.18.0...v0.20.0
[0.18.0]: https://github.com/colindickson/tradewise/releases/tag/v0.18.0
