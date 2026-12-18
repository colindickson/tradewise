# Changelog

All notable changes to Tradewise are written down here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow
[Semantic Versioning](https://semver.org/).

To release, see [RELEASING.md](RELEASING.md). The section for a version becomes its
GitHub release notes.

## [Unreleased]

## [0.24.0] - 2026-12-18

### Added
- **ForeverForge Training's profession window:** Tradewise now works with it. That
  window opens in place of Blizzard's, which ForeverForge keeps open but hidden off
  screen, so Tradewise used to dock beside the hidden window and the panel ended up off
  screen too.
  - The panel opens and docks beside ForeverForge's window and follows the recipe you
    pick there.
  - The Tradewise tab sits on that window's right edge, under ForeverForge's profession
    tabs, and the leveling and queue bar sits under it.
  - The leveling guide picks its next recipe in ForeverForge's window.
  - Switching windows with ForeverForge's WOW UI button, or Blizzard's ForeverForge
    button, moves the panel, the tab and the bar to the window you switched to.
  - Tradewise's profit numbers, GUIDE and NEXT badges and recipe tooltips stay in
    Blizzard's recipe list only; ForeverForge's list shows its own profit and colours.
- **ForeverForge Bags:** bag markers in its bag and bank windows. The icon goes in the
  top-right corner, clear of ForeverForge's upgrade arrow. `/tw debug` lists it with the
  other bag addons, and says which profession window is showing when ForeverForge
  Training is loaded.

### Fixed
- **Two prices printed over each other in the recipe list with TrainerSpells:**
  TrainerSpells puts its skill-up chance and profit at the right edge of each recipe in
  the profession window, where Tradewise's profit and GUIDE / NEXT badge went too.
  Tradewise's now sit just left of TrainerSpells' text, and the recipe name makes room
  for both.

## [0.23.0] - 2026-12-18

### Removed
- **Gathering meter:** the gold-per-hour window for herbs, ore, leather and fish, its
  farming sessions, `/tw gather` and `/tw farm`, ctrl-click on the minimap button, and its
  options are gone. Its saved settings and gathering history are cleared on your next login.
- **price-share server:** the optional Node server for pooling `Auctionator.lua` price
  data between players is no longer part of the project.

## [0.22.3] - 2026-12-05

### Fixed
- **Opening Tradewise from the profession window's tab put it over that window:** it
  could open with the Best crafts list unfolded, at an old position, on top of the
  profession window.
  - Opening it while the profession window or auction house is up now always docks it
    beside that window, even if you dragged it somewhere else before.
  - Beside the profession window it always opens with the list folded. You can still
    unfold the list there, but it isn't remembered for next time, since both halves rarely
    fit beside that window.
  - A position you dragged it to beside the profession window can't be over the window
    itself any more.

## [0.22.2] - 2026-12-05

### Fixed
- **Window position after opening windows in a different order:** the Tradewise window
  could end up over the profession window with the Best crafts list unfolded.
  - After you dragged the window at the auction house, it stayed undocked for the rest of
    the session, so opening the profession window left it wherever it was. Opening the
    profession window or the auction house now docks it beside that window again.
  - Opening the profession window with Tradewise already open decided where it was before
    the profession window had shown, so the list unfolded as if the window was on its own.
    It now waits until the profession window is open, then docks and folds the list.

## [0.22.1] - 2026-12-04

### Fixed
- **One close button with the chart open:** the panel's own X (and its `?` and `-`
  buttons) showed through the middle of the chart's header, so there were two X's. They
  now hide while the chart shows, and the chart draws above everything on the panel.

## [0.22.0] - 2026-12-04

### Changed
- **One window:** the panel, the price chart and Best crafts are now one Tradewise window
  instead of three that opened beside each other.
  - **Best crafts is the window's left half.** It folds away with **Hide list** and comes
    back with **<< Best crafts** (or `/tw best`, or shift-click on the minimap button).
    Clicking a recipe there shows it in the panel right beside it.
  - **Folded or not, by place:** beside the profession window the list starts folded, so
    the window is the size of the panel, as before. At the auction house and on its own it
    starts unfolded, and at the auction house it opens on your queue when you have
    something to shop for. Your choice is remembered for each of the three.
  - **The chart shows in the panel's place:** **Chart >>** swaps the verdict for the price
    chart and **<< Verdict** goes back. The list stays beside it.
  - The window stays on screen as a whole, moving over the profession window or auction
    house if there isn't room beside them. Dragging the list or the chart moves the window.

## [0.21.2] - 2026-12-03

### Fixed
- **Tradewise tab on the profession window with ElvUI:** the tab sometimes didn't show.
  ElvUI moves the window's own side tabs into its column after the window opens, and one
  of them could land on top of the Tradewise tab. The tab now moves out of their way
  whenever the side tabs are laid out again, and sits above them.

## [0.21.1] - 2026-12-03

### Changed
- Patch release of 0.21.0 with no changes to the addon.

## [0.21.0] - 2026-12-01

### Added
- **Profit in the profession window:** each recipe in the recipe list shows what one craft
  earns over selling its mats ("+1g 20s"), left of the GUIDE / NEXT badge. Orange with a `?`
  when a reagent has no price. Option: "Show profit per craft in the profession window".
- **Queue bar under the profession window:** when you've queued crafts for the open
  profession, the bar shows how many are left, the next one you can make and what you're
  short for it, the steps after it, what the queue still needs you to buy, and a Craft
  button. With the leveling guide on too, a link switches between the queue and the guide.
- **Craft, sell or vendor bag markers (optional):** turn on "Bag markers say what to do"
  and each marker says what to do with the item: craft it (profession icon, green border),
  sell it on the auction house (coin, gold border), or sell it to a vendor because a vendor
  pays at least what the auction house would after its cut (vendor icon, grey border). A
  separate Baganator corner widget too.
- **"Sell to a vendor" tooltip line** on any item a vendor pays more for than the auction
  house after the cut, with both prices.
- **Best crafts search:** a box at the top finds recipes by the crafted item, the recipe or
  any of its mats.
- **Compact panel:** the `-` button beside `?` puts the verdict in the line under the title
  and each reagent on one line, without the bars, mini charts and notes.
- **Window size:** an option from 70% to 130% for the panel, Best crafts, the chart and the
  gathering meter.
- **ElvUI look:** with ElvUI loaded, Tradewise's windows, buttons and boxes take ElvUI's flat
  dark style. Option: "Match ElvUI's look" (takes effect after a /reload).

### Changed
- **Shorter item tooltips:** by default a tooltip shows the sell-raw price, the best recipe
  and what each unit earns there, what crafting adds, the price trend in a few words and
  the Used by line. Hold Shift for the full details, or turn on "Always show the full
  details". Linked items and recipes in the profession window always show everything.
- **Panel controls:** the auction house cut and bags/bank choices are two-way switches, and
  the gold **Queue N** button is the one main action. Other buttons are quieter.
- **Start page:** each step shows whether it's done, needs a look or is optional, names the
  items still missing a price, and has a button for the next action ("Search it" searches
  those items at the auction house).
- **Best crafts:** empty cells show a dash instead of a blank, and the line under the title
  uses the full width instead of being cut short.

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

Versions before 0.16.0 were not recorded here.

[Unreleased]: https://github.com/colindickson/tradewise/compare/v0.24.0...HEAD
[0.24.0]: https://github.com/colindickson/tradewise/compare/v0.23.0...v0.24.0
[0.23.0]: https://github.com/colindickson/tradewise/compare/v0.22.3...v0.23.0
[0.22.3]: https://github.com/colindickson/tradewise/compare/v0.22.2...v0.22.3
[0.22.2]: https://github.com/colindickson/tradewise/compare/v0.22.1...v0.22.2
[0.22.1]: https://github.com/colindickson/tradewise/compare/v0.22.0...v0.22.1
[0.22.0]: https://github.com/colindickson/tradewise/compare/v0.21.2...v0.22.0
[0.21.2]: https://github.com/colindickson/tradewise/compare/v0.21.1...v0.21.2
[0.21.1]: https://github.com/colindickson/tradewise/compare/v0.21.0...v0.21.1
[0.21.0]: https://github.com/colindickson/tradewise/compare/v0.20.1...v0.21.0
[0.20.1]: https://github.com/colindickson/tradewise/compare/v0.20.0...v0.20.1
[0.20.0]: https://github.com/colindickson/tradewise/compare/v0.18.0...v0.20.0
[0.18.0]: https://github.com/colindickson/tradewise/releases/tag/v0.18.0
