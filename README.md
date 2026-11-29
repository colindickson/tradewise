# Tradewise (v0.18.0)

*Formerly Craft or Sell.* Coming from Craft or Sell: unzip both folders from Tradewise.zip into your AddOns folder (the small `CraftOrSell` folder replaces the old one) and restart the game fully. Tradewise takes over your old prices, recipes, queue and settings on first load and says so in chat; after that you can delete the `CraftOrSell` folder. The command is `/tw`.

Tells you whether to craft with the mats in your bags or sell the mats raw, using Auctionator's scan prices.

## Install

1. Unzip `Tradewise.zip` so you have a `Tradewise` folder.
2. Put that folder in your Forever AddOns folder. It's `World of Warcraft\_forever_\Interface\AddOns\`; if that folder doesn't exist, look for the folder your other Forever addons are in.
3. Install the Forever version of Auctionator too (optional, but without it you type prices in yourself).
4. In game: open the AH, let Auctionator do a full scan, then open Tailoring or Enchanting.

If the addon shows as "out of date" at the character screen, type `/dump select(4, GetBuildInfo())` in game and send me the number. The TOC says 16001, the beta's number.

## Use

- **Leveling guides (new in 0.17):** the Leveling view follows Wowhead's WoW Forever 1-300 guides for all eight crafting professions: Tailoring, Leatherworking, Enchanting, Alchemy, Blacksmithing, Engineering, Cooking and First Aid. They were read on 2026-11-27 and are built into the addon.
  - **Guide column:** "now" marks the recipe the guide uses at your current skill, and that recipe is listed first. "next" marks the guide's next two steps.
  - **Guide line:** pick a profession chip and the line under the title says what to do, for example "Guide at 128: craft about 4 Azure Silk Hood to 132, then Lesser Wizard's Robe". If you don't know the recipe yet, it says where to learn it: the trainer, or the vendor who sells the pattern. Hover the line for the route around your skill, with the vendors.
  - **Skill Road (0.18):** pick a profession chip in the Leveling view to see the guide's whole 1-300 route as one coloured strip, one colour per recipe. Steps you've passed are faded, the current one is outlined in gold, and a marker shows where you are. Gold pins mark trainer ranks (Journeyman 50, Expert 125, Artisan 200) and purple pins mark pattern vendors. Hover a segment for its recipe, crafts and where to learn it; click it to open the recipe. Below the strip are three cards for your next stops (Now, Next, Then), with mat costs or where to learn each one. The table below shows 8 rows while the road is shown.
  - **Coach in the profession window (0.18):** the guide's current recipe gets a gold GUIDE badge in the recipe list, and its next two recipes a NEXT badge. The guide's recipe is selected when you open the window. A bar under the window shows your progress through the step, "3 more Azure Silk Hood to reach 132", what comes after, and a **Create** button for as many as you need and can make. Each skill-up pops a toast ("Tailoring 129! 3 more Azure Silk Hood to 132"). Recipe tooltips say where the recipe sits in the guide. Options (Leveling guide): turn the coach off, or stop it selecting the recipe.
  - Craft counts are the guide's averages, scaled to the points you still need in that step. The cost columns still show what each recipe costs you at today's prices, so you can see when a cheaper recipe beats the guide's.

- **Gathering meter (new in 0.16):** shows what your gathering earns in gold per hour. Open it with `/tw gather`, or ctrl-click the minimap button. It also pops up by itself when you gather. If you close it, it stays closed until you log in again.
  - **In the background:** everything you gather is counted all day, and the meter shows **Today**. Gold per hour uses your gathering time only: gaps longer than 3 minutes count as breaks.
  - **Today and Farming tabs:** while a farming session runs, two tabs at the top switch between the session and everything you've gathered today. Today keeps counting whether you're farming or not.
  - **Minimized:** the **-** button shrinks the meter to a small bar with just your gold per hour (a green dot while farming, orange when paused). Click the bar to expand it, right-click to hide it, drag to move it. It remembers which size you used last.
  - **Farming sessions:** press **Start farming** (or `/tw farm`) to start a timed session, with **Pause** and **Stop** (`/tw farm pause`, `/tw farm stop`). Stopping prints a summary in chat and saves the session. Hover **History** to see your last sessions and the last 7 days of gathering. Logging out pauses a running session.
  - **What counts:** loot from Herb Gathering, Mining, Skinning and Fishing (stones, gems and other bonus items included), plus herbs, ore and leather looted without a cast. Disenchanting doesn't count. An option also counts cloth, meat and elementals from mobs.
  - **Prices:** by default each item is valued at its **long-term typical** auction price, the median of the last 30 days, so a few unusual days don't move it. It uses Auctionator's history plus Tradewise's own log. Click the prices line to switch to the **latest** price. Auction prices are shown after the auction house cut. Items with no auction price use the vendor price. Hover an item to see its price and where it came from.
  - New items you gather are added to Tradewise's price log from your next Auctionator scan, so their long-term price gets better over time.
  - Options (Gathering meter): background tracking, pop-up, latest vs typical prices, how many days the typical price covers, mobs' trade goods.

- **Used by (tooltips):** every crafting reagent gets a line like "Used by: Engineering, First Aid, Tailoring", listing each profession with any recipe that needs it, whether or not you know those recipes. Your own professions are green. The list comes from the Forever game data itself (593 reagents, including Forever's new recipes) and is built into the addon, so it needs no scanning. Turn it off in the options (Tooltips).
- **Bag markers:** reagents that one of this character's professions uses get a green glow and that profession's icon in the top-left corner. Works in the default bags, BetterBags, Baganator (as a corner widget you can move in its settings), Bagnon, AdiBags, ArkInventory, ElvUI and Tukui. Turn it off in the options (Tooltips).

- **Start page:** opening Tradewise with no recipe picked (or clicking **?** in the panel's corner, or `/tw start`) shows a short checklist: whether you have prices, which professions it has learned, and whether your bank is counted, each with what to do next. Three buttons below it go to your best crafts, a crafting session (the queue) and leveling. Hover **?** for a one-glance guide to the panel.
- **Best crafts window:** the **Best crafts** button beside the search box (or `/tw best`, or shift-click Tradewise in the minimap addon menu) opens a table of every recipe this character knows, with four views. A line under the title says what the current view shows.
  - **From my bags:** how many you can make, the total gain over selling those mats raw, the gain per craft and as a percentage, how many sell per day, and the gain per day.
  - **Buy & craft:** profit per craft if you buy every auction-house mat at today's price (no cut when buying) plus vendor supplies, what the mats cost, the margin, sales per day and profit per day.
  - **Queue:** see "Craft queue" below.
  - **Leveling:** see "Leveling planner" below.
  - Click a column header to sort, and again to reverse. Profession chips filter the list; **Only gains** hides recipes that lose money or that you can't make.
  - Recipes missing a price stay in the list, sorted below the rest, and name the item with no price. Enchants aren't in the money views, since their value is the tip.
  - Click a recipe to open it in the panel; scroll with the mouse wheel. Hover a row for the details behind its numbers.
  - The window opens on the panel's left when there's room. When the panel is docked beside the profession window or auction house, it opens on the right in place of the chart (opening the chart closes it).
- **Will it sell? (sales per day):**
  - The addon reads your auction house mail: sales, expired auctions and cancellations, each counted once. It also records each auction you post with its deposit, so it knows the deposit you lose when one expires or you cancel it.
  - With 3 or more of your own sales of an item in the last 14 days, **Sells / day** is your own rate: sales per day you had it listed, counting the wait before the first sale. Otherwise it's estimated from Auctionator's daily counts of how many were on sale (shown with `~`), and only your share of it counts: your part of what's listed, or an assumed share (25% by default, in Options) when you have none up. That estimate is rough, since it can't tell a sale from an expiry or see reposts, and it needs at least 4 days of scans.
  - Per-craft profit takes off the expected relisting cost: the deposits you lose to expiries per sale (or deposit x (1 - sell-through) / sell-through, before you've sold a few).
  - **Gain / day** and **Profit / day** = that per-unit profit x sales per day. From your bags, sales per day can't exceed what your mats make.
  - Once you've sold an item 3 times, its "sells for" price is the auction price times what your sales really fetched compared with the auction price when you posted them (the median; undercuts included). Turn it off in Options.
  - The Queue view's **Days left** is how long what you have and have listed takes to sell at that rate.
  - A recipe's notes in the panel show your sell-through ("You sold 7 of your last 9 listed that ran their course (78%)") and the deposits lost to expiries. Cancels aren't counted as failed sales, but their deposits are counted as lost.
- **Craft queue and restock:**
  - Queue crafts with the **+** beside any recipe in Best crafts (shift-click +5, right-click to remove), or with the **Queue** button in the panel, which queues the number of crafts shown.
  - **- buttons:** next to each **+** once something is queued or kept stocked. Left-click takes 1 off (shift: 5). Right-click takes it off the queue, or stops keeping it stocked.
  - **Keep stocked:** in the Queue view, set how many of an item to keep in your bags, bank and listed on the auction house. Whatever is short is added to the plan automatically.
  - The plan makes intermediates first when that's cheaper than buying them (for example, Bolts of Silk Cloth for hoods when 4 Silk Cloth cost less than a bolt), up to 3 steps deep.
  - **Shopping list** puts everything the queue still needs into one Auctionator list; vendor supplies are listed in chat.
  - **Craft next** crafts the first step you have the mats for in your bags (crafting needs the mats on you, not in the bank), in the open profession window. If the game doesn't let the addon start the craft, it selects the recipe and you press Create. Finished crafts count down the queue.
- **Leveling planner** (Best crafts > Leveling, or `/tw level`):
  - Lists every recipe that can still give a skill point, cheapest per point first, with your skill level on each profession chip.
  - Cost per point = (mats at today's prices + vendor supplies - what the result sells or disenchants for, after the cut) / expected points. A result with no price counts as worth nothing.
  - Expected points use the recipe's colour: orange 100%, yellow 75%, green 25% (the averages over each colour's range; your real chance depends on where your skill sits in it). Colours are read when you open the profession window, so open it again as you level.
  - A negative cost ("gain") means the skill-up pays for itself.
- **Recipe search:** type in the search box at the top of the panel to find any recipe you've learned. Results list recipes you can make now first, with the gain per craft and how many you can make; click one (or press Enter for the top result) to open it.
- **Panel:** click a recipe in your profession window and the panel opens beside it, clear of the window's side tabs. Drag it somewhere else beside the profession window and it opens there from then on; `/tw resetpos` puts it back.
- **Opens and closes with your windows:** the panel (and the chart and Best crafts windows, if you had them open) opens with the profession window and the auction house, and closes when they close. If you close the panel yourself while one of them is open, it stops opening with that window; open it again with the minimap button or `/tw` and it comes back next time. Both are also checkboxes in the options (Windows).
- **Profession window tab:** a silk-icon tab on the right edge of the profession window, under any side tabs already there (such as other addons'), shows or hides the panel. It lights up while the panel is open. Turn it off in the options (Windows).
- **Minimap button:** left-click shows or hides the panel, shift-click opens Best crafts, right-click opens the options. Drag it around the minimap edge. `/tw minimap` or the options hide it.
  - At the top: the crafted item's icon and name, then a verdict box ("CRAFT IT" or "SELL THE MATS", with the gold difference).
  - Bars compare selling the mats, crafting and selling, and crafting and disenchanting (greens).
  - Each reagent shows its icon, a have/need bar (orange when you're short, with how many to buy), a 7-day mini chart, the price each, and its change this week.
- **Price chart:** the **Chart >>** button slides out a chart window beside the panel. It reopens with the panel if you left it open.
  - Tabs: the crafted item, each reagent with an auction price, and **Margin**, which is where the chart opens for each recipe.
  - **Margin tab:** profit per craft today in big type, with how many days crafting paid off and the average. Below it, one bar per day (green profit, red loss) around a zero line with a 7-day average. **What moved the margin** shows a small chart for the crafted item and each reagent with its change and whether it helped or hurt. **Best day to sell** ranks the weekdays. The headline also says "steady" or "risky" when the daily margin swings by more than it earns on average.
  - **Item tabs:** a summary strip (today, average, change, range, on sale), gridlines on round prices, today's price and the 7-day average tagged on the right edge, and the highest and lowest days marked. Line view fills the area under the line.
  - **Candles** or **Line**, over **7, 21 or 90 days**. Quantity on sale shows as bars underneath, and an orange line is the 7-day average.
  - Hover any day to read its prices above the chart. Weekends are shaded, and on item tabs small bars at the bottom show each weekday's usual price, with the best day in gold when the pattern passes the noise test.
  - Candles need the opening and closing price, which only the addon's own log has (it saves every scan since v0.7). Days known only from Auctionator, which saves each day's low and high, show as grey low-to-high bars.
  - `-` / `+` change how many crafts to compare (defaults to the most your bags allow).
  - **Capital 5% / Goblin 15%** switches the auction house cut.
  - **Bags only / Bags + Bank** switches what counts as "have". The addon saves your bank's contents each time you open the bank, so bank mats count from anywhere. The panel and tooltips say how old that snapshot is ("bank seen 2h ago"). Bank counting is on by default; the account-wide bank isn't included.
  - Click a price, type your own (`1.5`, `30s`, `1g 20s`) and press Enter. Clear it and press Enter to go back to Auctionator.
  - Vendor reagents (thread, dye, vials and the like) always count as available, with a full green bar, and are charged at their fixed vendor price. Opening a vendor saves its real prices. Typing a price for one changes its price but it stays a vendor item.
  - Enchants cast on gear show a **minimum tip**: what the mats would sell for, plus vendor supplies.
- **Auctionator integration** (uses Auctionator's public API only, so Auctionator updates won't break it):
  - **Shopping list** button: puts the mats you're missing for the crafts shown into an Auctionator shopping list called "Tradewise" (Shopping tab), with quantities. Press `+` past what you can make to plan more crafts; missing mats show as "buy N".
  - **Check prices** button: with the auction house open, runs an exact Auctionator search for just this recipe's reagents and product, so you don't need a full scan.
  - The panel docks beside the auction house while it's open (and reopens on your last recipe, unless you closed it there).
  - Tradewise tooltip lines also appear when you hover items in Auctionator's Selling tab.
- **Tooltips:**
  - **Materials** (in your bags, bank, or a recipe's reagent slots): "sell raw" price, then your known recipes that use it, ranked by how much each unit earns when crafted instead of sold. Recipes you can make right now show "(can make N)"; greyed ones need other mats. Chains count too: Silk Cloth lists "Azure Silk Hood via Bolt of Silk Cloth", valued as if you craft the bolts yourself (up to 3 crafts deep), and "can make" counts the raw material plus intermediates you already hold (9 bolts count as 36 Silk Cloth). A `*` means another reagent has no price, so that gain is overstated.
  - **Recipes in the profession window list:** mats value, crafted value, what crafting adds per craft, and the total for what you can make now.
  - **Crafted items:** the same comparison for one craft.
- **Price trends** (for items your recipes use or make):
  - Tooltips get a "price trend" section: today's price against the usual (median) price, whether the last 7 days are up or down on the week before, and once there are 14+ days of prices, which weekday is usually highest and lowest ("Usually highest Sat (+12%), lowest Tue (-6%)").
  - "High" and "low" are measured in the item's own usual daily swing (a robust z-score: distance from the median over 1.4826 x the median absolute deviation, both on log prices). 1.5 swings or more is high or low. With under 7 days of prices it falls back to +-10%.
  - A weekday pattern or a weekly move is only claimed when a shuffle test says it beats the day-to-day noise: randomly relabelling the days 200 times must rarely produce as big a difference. Without the test, ordinary noise claimed a weekday pattern almost every time.
  - Reagent tooltips suggest stocking up when a reagent is 1.5 swings or more below normal and its history shows it usually recovers within a week.
  - The panel adds a note when the crafted item is high ("a good time to sell") or low (with the day it's usually highest, when there's a real pattern).
  - Data comes from two places. Auctionator keeps the lowest and highest price for each day you scanned, for 21 days. On top of that, this addon saves Auctionator's price after every scan for 120 days, so the history grows past Auctionator's limit.
  - Weekday patterns need at least two weeks of scans, with each weekday scanned at least twice. Scanning on different days and times makes them more reliable. Prices are compared with the week around them, so a steady rise or fall isn't mistaken for a weekday effect. Each day counts once, at the median of the prices logged that day, so scanning more on some days doesn't make them look cheap.
- **Options:** Esc > Options > AddOns > Tradewise, or type `/tw options`. You can set:
  - the auction house cut
  - whether bank items count
  - after how many days a price counts as old
  - whether tooltip lines show at all
  - how many recipes a material's tooltip lists
  - how deep crafting chains go (1 = direct uses only)
  - whether price trends show in tooltips and in the panel
  Changes apply right away. Tradewise is also in the addon menu by the minimap: left-click shows or hides the panel, right-click opens the options.
- **Commands:** `/tw` (show/hide panel), `/tw start` (start page), `/tw best`, `/tw queue`, `/tw level` (Best crafts views), `/tw options`, `/tw find <recipe name>`, `/tw goblin`, `/tw capital`, `/tw bank`, `/tw tooltips`, `/tw minimap` (show/hide the minimap button), `/tw clear` (forget typed prices), `/tw resetpos`, `/tw version`, `/tw debug` (prints what the addon can see, for bug reports).

The addon learns your recipes each time you open a profession window, so open each profession once per character.

## How the math works

For N crafts, with the auction house cut at 5% (capital) or 15% (goblin):

- **Sell the mats:** each auction-house reagent's price x how many N crafts use, minus the cut. Vendor reagents aren't in this, since you can't sell them for their buy price.
- **Craft and sell:** the crafted item's price x how many N crafts make (averaged when a recipe makes a range), minus the cut, minus what the vendor reagents cost.
- **Craft and disenchant:** the same with Auctionator's disenchant value instead of the item's price.
- The verdict takes the better of the two crafting routes and compares it with selling the mats. Each total is rounded to the copper once, at the end.
- A price that comes from what a vendor would pay you (an item with no auction price) has no auction cut taken off.
- If a reagent has no price at all, the verdict reads **NEEDS A PRICE** with the most crafting could gain, since the true gain is lower by whatever that reagent is worth. When crafting loses even so, it still says sell.
- Vendor prices come from, in order: vendors this character has opened (the cheapest, since reputation discounts differ between characters), vendors any of your characters opened, Auctionator's own record of vendor prices, then the addon's built-in list of the original game's prices (marked "estimate"). Only unlimited-stock items bought with gold are learned.
- The panel's verdict leaves deposits out (they're refunded when an item sells). The Best crafts columns take off the expected relisting cost per craft, from the deposits you've actually lost to expiries and cancellations per sale.

## What's tested and what isn't

- The profit math, money formatting and price parsing are tested outside the game (`lua5.1 tests/test_calc.lua`), with hand-worked cases and 20,000 random cases checked against a separately written formula, and so is the trend analysis (`lua5.1 tests/test_trends.lua`).
- `lua5.1 tests/render.lua out.html candles` (or `margin`, `line`) draws the real panel and chart code into an HTML page through a fake frame API that tracks anchors and sizes. The preview images come from it.
- Every file was loaded against a fake WoW API and the panel, tooltips, slash commands, vendor learning and Auctionator refresh were exercised (`lua5.1 tests/smoke.lua`).
- Not tested in the real Forever client. The parts most likely to need a fix:
  - Recipe-list tooltips hook the modern profession window's recipe buttons. If hovering a recipe shows nothing extra, the reagent and crafted-item tooltips still work.
  - Docking and following your recipe clicks assume Forever uses the modern profession window. If the panel doesn't appear when you click a recipe, use `/tw find <recipe>`.
  - Built-in vendor prices for thread and dye are the original game's. They're replaced by real ones once you visit a vendor.
  - The bank snapshot reads every bank container the client lists (main bank, bank bags or tabs, reagent bank). If bank mats don't show up after a bank visit, open the bank, type `/tw debug`, and send me what it prints.
  - Auctionator integration: if a shopping-list or search call fails, the addon prints Auctionator's error message. Send it to me.
  - Price trends read Auctionator's price history through an internal function (not its public API). If an Auctionator update changes it, trend lines fall back to the addon's own log; nothing else breaks.
  - The panel's verdict doesn't count auction deposits (they're refunded when an item sells); Best crafts does.

## Development

```
Tradewise/        the addon (Tradewise.toc lists the load order)
CraftOrSell/      stub that carries old Craft or Sell saved data over
tests/            Lua 5.1 tests against a fake WoW API
scripts/          test, version check and local packaging helpers
installer/        Windows installer for the release zip
price-share/      Auctionator price-sharing server (separate Node app)
.pkgmeta          release packaging (BigWigs packager)
.luacheckrc       lint config, including the WoW API globals the addon uses
```

- Tests: `scripts/test.sh` (needs `lua5.1`).
- Lint: `luacheck Tradewise CraftOrSell` (install with `luarocks install luacheck`).
- Build a zip: `scripts/package.sh`.
- Releasing: see [RELEASING.md](RELEASING.md) and [CHANGELOG.md](CHANGELOG.md).

Tests and lint run on every push and pull request in GitHub Actions.
