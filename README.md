# Tradewise

**Your crafting advisor for World of Warcraft: Forever.** Tradewise tells you whether to craft with the mats in your bags or sell them raw, ranks every recipe you know by profit, plans a crafting session with a shopping list, works out the cheapest way to level a profession, follows built-in 1-300 leveling guides, measures what your gathering earns per hour, and learns from your own auction sales. Prices come from [Auctionator](#auctionator-integration) scans.

The slash command is `/tw`.

## Contents

- [Requirements](#requirements)
- [Installation](#installation)
- [Getting started](#getting-started)
- [Opening Tradewise](#opening-tradewise)
- [The panel: craft it or sell the mats?](#the-panel-craft-it-or-sell-the-mats)
- [Price chart](#price-chart)
- [Best crafts list](#best-crafts-list)
- [Craft queue and restock](#craft-queue-and-restock)
- [Leveling planner, guides and coach](#leveling-planner-guides-and-coach)
- [Will it sell? Sales tracking](#will-it-sell-sales-tracking)
- [Gathering meter](#gathering-meter)
- [Tooltips and bag markers](#tooltips-and-bag-markers)
- [Price trends](#price-trends)
- [Where prices come from](#where-prices-come-from)
- [Auctionator integration](#auctionator-integration)
- [Options](#options)
- [Slash commands](#slash-commands)
- [How the math works](#how-the-math-works)
- [Saved data](#saved-data)
- [Troubleshooting and known limits](#troubleshooting-and-known-limits)
- [Shared auction house prices (price-share)](#shared-auction-house-prices-price-share)
- [Development](#development)

## Requirements

| What | Needed? | Why |
|---|---|---|
| World of Warcraft: Forever client | Yes | The TOC targets interface `16001`. |
| [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (the Forever build) | Strongly recommended | Supplies every auction price, the daily price history behind the charts and trends, disenchant values, shopping lists and price searches. Without it Tradewise still works, but you type prices in yourself. |
| A bag addon | No | Bag markers work with the default bags and with BetterBags, Baganator, Bagnon, AdiBags, ArkInventory, ElvUI and Tukui. |
| ElvUI | No | Supported: tooltips, the profession window panel, ElvUI's bags and its square minimap all work with it, and Tradewise's windows take ElvUI's look. |

Tradewise talks to Auctionator only through its public API, so Auctionator updates don't break it. The one exception is reading price history, which falls back to Tradewise's own price log if Auctionator ever changes it (see [Troubleshooting](#troubleshooting-and-known-limits)).

## Installation

### From the release zip

1. Download `Tradewise-vX.Y.Z.zip` from the [Releases page](https://github.com/colindickson/tradewise/releases).
2. Unzip it. It holds the `Tradewise` folder.
3. Put that folder in your Forever AddOns folder: `World of Warcraft\_forever_\Interface\AddOns\`. If that folder doesn't exist, use the folder your other Forever addons are in.
4. Install the Forever build of Auctionator too.
5. Restart the game fully (a `/reload` doesn't pick up new addon files).

### With the Windows installer

`installer/Install Tradewise.bat` (with `install-tradewise.ps1` beside it) finds the newest `Tradewise*.zip` in your Downloads folder, so `Tradewise (1).zip` from a repeat download works too. It checks the zip and replaces the `Tradewise` folder in your AddOns folder. Your saved data lives in the `WTF` folder and is never touched.

The script has a default AddOns path; point it at yours with parameters:

```powershell
.\install-tradewise.ps1 -AddOns "E:\Games\World of Warcraft\_forever_\Interface\AddOns"
.\install-tradewise.ps1 -Zip D:\x\Tradewise.zip
```

### "Out of date" at the character screen

The TOC says interface `16001`, Forever's beta build. If the addon shows as out of date, type `/dump select(4, GetBuildInfo())` in game and report the number in a GitHub issue. Meanwhile you can tick "Load out of date AddOns".

## Getting started

1. Open the auction house and let Auctionator do a full scan.
2. Open each of your professions once per character. Tradewise learns your recipes, their reagents and their skill-up colours from the profession window.
3. Visit your bank once so your banked mats count.
4. Click any recipe in the profession window. The panel opens beside it with a verdict.

Opening Tradewise with no recipe picked (or clicking **?** in the panel's corner, or `/tw start`) shows the **start page**: a short checklist of whether you have prices, which professions it has learned and whether your bank is counted, each with what to do next. Each step is green when it's done, amber when it needs a look and grey when it's optional, and the corner counts how many are done. Items with no price are named, and with the auction house open a **Search it** button searches Auctionator for them. Three buttons below it go to your best crafts, a crafting session (the queue) and leveling. Hover **?** for a one-glance guide to the panel.

## Opening Tradewise

Tradewise is one window. Its right half is the panel (a recipe's verdict, or its price chart), and its left half is the [Best crafts list](#best-crafts-list), which folds away when you don't need it.

- **With your windows:** the window opens with the profession window and the auction house, and closes when they close. If you close the panel yourself while one of them is open, it stops opening with that window. Open it again with the minimap button or `/tw` and it comes back next time. Both are checkboxes in [Options](#options) (Windows).
- **Profession window tab:** a silk-icon tab on the right edge of the profession window, under any side tabs already there (such as other addons'), shows or hides the panel. It lights up while the panel is open.
- **Minimap button:** left-click shows or hides the panel, shift-click opens Best crafts, ctrl-click opens the gathering meter, right-click opens the options. Drag it around the minimap edge. `/tw minimap` or the options hide it.
- **Addon menu by the minimap** (the addon compartment): the same clicks as the minimap button.
- **Slash commands:** `/tw` and friends, see [Slash commands](#slash-commands).

**Placement:** the window opens beside the profession window, clear of its side tabs, or docks beside the auction house while that's open (reopening on your last recipe). Drag it somewhere else beside the profession window and it opens there from then on. `/tw resetpos` puts it back. It always stays on screen: if it's too wide for the space beside the profession window or auction house, it moves over them.

**The list half:** beside the profession window it always starts folded, since that window already lists your recipes, so the window is just the panel. You can unfold it there for the moment, but it opens folded again next time. At the auction house and on its own it starts unfolded, and at the auction house it opens on your queue when there's something to shop for. Fold or unfold it with **Hide list** / **<< Best crafts**, and Tradewise remembers that for the auction house and for the window on its own.

## The panel: craft it or sell the mats?

The panel compares three things you can do with the mats for a recipe.

- **Header:** the crafted item's icon and name, then a verdict box: **CRAFT IT** or **SELL THE MATS**, with the gold difference. If a reagent has no price it reads **NEEDS A PRICE** (see [How the math works](#how-the-math-works)).
- **Bars:** selling the mats, crafting and selling, and crafting and disenchanting, side by side.
- **Reagents:** each reagent shows its icon, a have/need bar (orange when you're short, with how many to buy), a 7-day mini chart, the price each, and its change this week.
- **Notes:** your sell-through for the item ("You sold 7 of your last 9 listed that ran their course (78%)"), the deposits lost to expiries, how old your bank snapshot is ("bank seen 2h ago"), and a price-trend note when the crafted item is unusually high ("a good time to sell") or low (with the weekday it's usually highest, when there's a real pattern).
- **Compact panel:** the `-` button beside `?` switches to a compact panel: the verdict and gold difference move into the line under the title, each reagent takes one line, and the bars, mini charts and notes are left out. `+` switches back. The Options page can start it compact, and can make all Tradewise windows bigger or smaller (Window size, 70-130%).
- **Recipe search:** type in the box at the top to find any recipe you've learned. Recipes you can make now come first, with the gain per craft and how many you can make. Click one, or press Enter for the top result, to open it.

### Panel controls

| Control | What it does |
|---|---|
| `-` / `+` | How many crafts to compare. Defaults to the most your bags allow. Going past that plans extra crafts, and missing mats show as "buy N". |
| **Capital 5% \| Goblin 15%** | The auction house cut. Both choices show; the lit one is in use. |
| **Bags \| Bags + Bank** | What counts as "have". |
| **<< Best crafts** / **Hide list** | Unfolds or folds the window's [Best crafts list](#best-crafts-list) half. |
| **Queue N** (gold) | Adds the N crafts shown to the [craft queue](#craft-queue-and-restock). |
| **Shopping list** | Puts the mats you're missing for the crafts shown into an Auctionator shopping list called "Tradewise", with quantities. |
| **Check prices** | With the auction house open, runs an exact Auctionator search for just this recipe's reagents and product, so you don't need a full scan. |
| **Chart >>** | Shows the [price chart](#price-chart) in place of the verdict. |
| A price | Click it, type your own (`1.5`, `30s`, `1g 20s`) and press Enter. Clear it and press Enter to go back to Auctionator. `/tw clear` forgets every typed price. |

**Bank:** Tradewise saves your bank's contents each time you open the bank, so banked mats count from anywhere. Bank counting is on by default. The account-wide bank isn't included.

**Vendor reagents** (thread, dye, vials and the like) always count as available, with a full green bar, and are charged at their vendor price. Typing a price for one changes its price but it stays a vendor item.

**Enchants** cast on gear show a **minimum tip** instead of a verdict: what the mats would sell for, plus vendor supplies. Charge at least that if the customer supplies the mats.

## Price chart

**Chart >>** shows the price chart in the panel's place (it's a little wider than the panel, so the window grows to the right). **<< Verdict** goes back. The window opens on the chart if you left it there.

- **Tabs:** the crafted item, each reagent with an auction price, and **Margin**, where the chart opens for each recipe.
- **Margin tab:** today's profit per craft in large type, how many days crafting paid off, and the average. Below it, one bar per day (green profit, red loss) around a zero line with a 7-day average. **What moved the margin** shows a small chart for the crafted item and each reagent, with its change and whether it helped or hurt. **Best day to sell** ranks the weekdays. The headline also says "steady" or "risky" when the daily margin swings by more than it earns on average.
- **Item tabs:** a summary strip (today, average, change, range, on sale), gridlines on round prices, today's price and the 7-day average tagged on the right edge, and the highest and lowest days marked. Quantity on sale shows as bars underneath and the orange line is the 7-day average. Weekends are shaded, and small bars at the bottom show each weekday's usual price, with the best day in gold when the pattern passes the [noise test](#price-trends).
- **Candles** or **Line** (line view fills the area under the line), over **7, 21 or 90 days**.
- Hover any day to read its prices above the chart.
- Candles need each day's opening and closing price, which only Tradewise's own log has (it saves every scan since v0.7). Days known only from Auctionator, which saves each day's low and high, show as grey low-to-high bars.

## Best crafts list

The window's left half. Unfold it with the **<< Best crafts** button beside the search box, `/tw best`, or shift-click on the minimap button. It lists every recipe this character knows, in four views. A line under the title says what the current view shows.

Common controls:

- **Search:** type in the box beside the title to show only recipes whose name, crafted item or reagents match ("silk" finds everything made from silk). It filters every view; the footer says how many match. Escape clears it.
- Click a column header to sort, and again to reverse.
- **Profession chips** filter the list (in Leveling they show your skill, e.g. "Tailoring 128/150").
- **Only gains** hides recipes that lose money or that you can't make. In Leveling it becomes **Known colours** and hides recipes whose colour isn't known yet.
- Recipes missing a price stay in the list, sorted below the rest, and name the item with no price, so you can fix it.
- A grey dash is an empty cell, such as a sale rate with no sales or scans yet. Hover the row for why.
- Enchants aren't in the money views, since their value is the tip.
- Click a recipe to open it in the panel. Hover a row for the details behind its numbers. Scroll with the mouse wheel.
- Clicking a recipe shows it in the panel beside the list, so you can go down the list and read each verdict. Drag the list's header to move the whole window.

### From my bags

What crafting the mats you already have earns, compared with selling those mats raw.

| Column | Meaning |
|---|---|
| Can make | How many crafts your mats allow. |
| Total gain | Gain over selling the mats raw, for everything you can make. |
| Per craft | Gain per craft, after the expected relisting cost. |
| vs selling | The gain as a percentage of the mats' raw value. |
| Sells / day | How many sell per day (see [sales tracking](#will-it-sell-sales-tracking)). `~` marks a market estimate. |
| Gain / day | Per-craft gain x sales per day, capped by what your mats can make. |
| Price, 7 days | A sparkline of the crafted item's price. |

### Buy & craft

Profit per craft if you buy every auction-house mat at today's price (no cut when buying) plus vendor supplies, then craft and sell.

| Column | Meaning |
|---|---|
| Can make | How many crafts your mats allow now. |
| Profit / craft | Sale value after the cut and relisting cost, minus what the mats cost. |
| Mats cost | What buying every mat costs. |
| Margin | Profit as a percentage of the mats' cost. |
| Sells / day | As above. |
| Profit / day | Profit per craft x sales per day. |
| Price, 7 days | A sparkline of the crafted item's price. |

### Queue

Your crafting session: queued crafts and items you keep stocked. See [Craft queue and restock](#craft-queue-and-restock).

| Column | Meaning |
|---|---|
| Queued | Crafts you've queued, with `+` / `-` buttons. |
| Keep stocked | How many to keep in bags, bank and listed, with its own `+` / `-`. |
| Have + listed | What you hold plus what you have up on the auction house. |
| To craft | What the plan will craft (queued plus restock shortfall). |
| Craftable now | How many of those your mats allow now. |
| Profit | Profit from the planned crafts. |
| Sells / day | As above. |
| Days left | How long what you have and have listed takes to sell at that rate. |

Buttons: **Craft next**, **Shopping list** and **Clear** (removes queued crafts; restock targets stay).

### Leveling

The cheapest recipes for your next skill points, lowest cost per point first. See [Leveling planner](#leveling-planner-guides-and-coach).

| Column | Meaning |
|---|---|
| Guide | "now" for the guide's recipe at your skill (listed first), "next" for its next two steps. |
| Colour | The recipe's skill-up colour and chance. |
| Points / craft | Expected skill points per craft. |
| Mats cost | Mats at today's prices plus vendor supplies. |
| Result sells for | What the result sells or disenchants for, after the cut. |
| Cost / point | (Mats cost - result value) / expected points. Negative means the skill-up pays for itself. |
| Craftable now | How many your mats allow. |

## Craft queue and restock

- **Queue crafts** with the `+` beside any recipe in Best crafts (left-click +1, shift-click +5, right-click -1), or with the **Queue** button in the panel.
- **`-` buttons** appear next to each `+` once something is queued or kept stocked. Left-click takes 1 off (shift: 5). Right-click takes it off the queue, or stops keeping it stocked.
- **Keep stocked:** in the Queue view, set how many of an item to keep in your bags, bank and listed on the auction house. Whatever is short is added to the plan automatically.
- **Intermediates:** the plan crafts intermediates first when that's cheaper than buying them (for example Bolts of Silk Cloth for hoods, when 4 Silk Cloth cost less than a bolt), up to 3 steps deep.
- **Shopping list** puts everything the queue still needs into one Auctionator list. Vendor supplies are listed in chat.
- **Craft next** crafts the first step you have the mats for in your bags (crafting needs the mats on you, not in the bank), in the open profession window. If the game doesn't let the addon start the craft, it selects the recipe and you press Create. Finished crafts count down the queue.
- **Queue bar:** when you open a profession you have queued crafts for, a bar under its window shows how many crafts are left, the next one you can make (and what you're short for it), the steps after it, what the queue still needs you to buy, and a **Craft** button for the next step. If the leveling guide is on for that profession too, a link on the bar switches between your queue and the guide. Hover the bar for the whole list.

The queue and restock targets are saved per character.

## Leveling planner, guides and coach

### Leveling planner

Best crafts > **Leveling**, or `/tw level`.

- Lists every recipe that can still give a skill point, cheapest per point first, with your skill on each profession chip.
- **Cost per point** = (mats at today's prices + vendor supplies - what the result sells or disenchants for, after the cut) / expected points. A result with no price counts as worth nothing.
- **Expected points** come from the recipe's colour: orange 100%, yellow 75%, green 25% (averages over each colour's range; your real chance depends on where your skill sits in it). Colours are read when you open the profession window, so open it again as you level.
- The cost columns show today's prices, so you can see when a cheaper recipe beats the guide's.

### Leveling guides

Built-in 1-300 routes for all eight crafting professions, following Wowhead's WoW Forever guides (read on 2026-11-27): Tailoring, Leatherworking, Enchanting, Alchemy, Blacksmithing, Engineering, Cooking and First Aid.

- **Guide column:** "now" marks the recipe the guide uses at your current skill, listed first. "next" marks the guide's next two steps.
- **Guide line:** pick a profession chip and the line under the title says what to do, for example "Guide at 128: craft about 4 Azure Silk Hood to 132, then Lesser Wizard's Robe". If you don't know the recipe yet, it says where to learn it: the trainer, or the vendor who sells the pattern. Hover the line for the route around your skill, with the vendors.
- **Craft counts** are the guide's averages, scaled to the points you still need in that step.

### Skill Road

Pick a profession chip in the Leveling view to see the guide's whole 1-300 route as one coloured strip, one colour per recipe.

- Steps you've passed are faded, the current one is outlined in gold, and a marker shows where you are.
- Gold pins mark trainer ranks (Journeyman 50, Expert 125, Artisan 200) and purple pins mark pattern vendors.
- Hover a segment for its recipe, crafts and where to learn it. Click it to open the recipe.
- Three cards below the strip show your next stops (**Now**, **Next**, **Then**), with mat costs or where to learn each one.
- The table shows 8 rows while the road is shown.

### Coach in the profession window

- The guide's current recipe gets a gold **GUIDE** badge in the recipe list, and its next two recipes a **NEXT** badge.
- The guide's recipe is selected when you open the window (can be turned off).
- A bar under the window shows your progress through the step ("3 more Azure Silk Hood to reach 132"), what comes after, and a **Create** button for as many as you need and can make.
- Each skill-up pops a toast ("Tailoring 129! 3 more Azure Silk Hood to 132").
- Recipe tooltips say where the recipe sits in the guide.

Turn the coach off, or stop it selecting the recipe, in [Options](#options) (Leveling guide).

## Will it sell? Sales tracking

Tradewise keeps a per-character log of your auctions so profit numbers reflect what actually sells.

- **What it records:** your auction house mail (sales, expired auctions and cancellations, each counted once) and every auction you post, with its deposit. So it knows the deposit you lose when one expires or you cancel it. Mail lasts 30 days, so open your mailbox regularly. The log keeps 120 days.
- **Sells / day, from your own sales:** with 3 or more of your own sales of an item in the last 14 days, it's your rate: sales per day **you had it listed**, counting the wait before the first sale.
- **Sells / day, from the market** (shown with `~`): otherwise it's estimated from Auctionator's daily counts of how many were on sale, and only your share counts: your part of what's listed, or an assumed share (25% by default, set in Options) when you have none up. It's rough, since it can't tell a sale from an expiry or see reposts, and it needs at least 4 days of scans.
- **Relisting cost:** per-craft profit takes off the deposits you can expect to lose to expiries per sale (or deposit x (1 - sell-through) / sell-through, before you've sold a few).
- **Realized price:** once you've sold an item 3 times, its "sells for" price is the auction price times what your sales really fetched compared with the auction price when you posted them (the median ratio, undercuts included, kept between 0.5 and 1.5). Turn it off in Options.
- **Gain / day** and **Profit / day** = per-unit profit x sales per day. From your bags, sales per day can't exceed what your mats make.
- **Days left** (Queue view) is how long what you have and have listed takes to sell at that rate.
- **Sell-through** in the panel's notes counts sales against expiries. Cancels aren't counted as failed sales (cancelling to repost is normal), but their deposits are counted as lost.

## Gathering meter

Shows what your gathering earns in gold per hour. Open it with `/tw gather` or ctrl-click on the minimap button. It also pops up by itself when you gather. If you close it, it stays closed until you log in again.

- **Background tracking:** everything you gather is counted all day, and the meter shows **Today**. Gold per hour uses your gathering time only: gaps longer than 3 minutes count as breaks.
- **Farming sessions:** **Start farming** (or `/tw farm`) starts a timed session, with **Pause** and **Stop** (`/tw farm pause`, `/tw farm stop`; plain `/tw farm` while farming also stops). Stopping prints a summary in chat and saves the session. Logging out pauses a running session.
- **Today and Farming tabs:** while a session runs, two tabs switch between the session and everything you've gathered today. Today keeps counting whether you're farming or not.
- **History:** hover it to see your last sessions and the last 7 days of gathering.
- **Minimized:** the **-** button shrinks the meter to a small bar with just your gold per hour (a green dot while farming, orange when paused). Click the bar to expand it, right-click to hide it, drag to move it. It remembers which size you used last.
- **What counts:** loot from Herb Gathering, Mining, Skinning and Fishing (stones, gems and other bonus items included), plus herbs, ore and leather looted without a cast. Disenchanting doesn't count. An option also counts cloth, meat and elementals from mobs.
- **Prices:** by default each item is valued at its **long-term typical** auction price, the median of the last 30 days, so a few unusual days don't move it. It uses Auctionator's history plus Tradewise's own log. Click the prices line to switch to the **latest** price. Auction prices are shown after the auction house cut. Items with no auction price use the vendor price. Hover an item to see its price and where it came from.
- New items you gather are added to Tradewise's price log from your next Auctionator scan, so their long-term price gets better over time.

## Tooltips and bag markers

Item tooltips are short by default: the sell-raw price, the best recipe for a material and what each unit earns there, what crafting adds for a crafted item, the price trend in a few words, and the Used by line. **Hold Shift** to see the full details below. Linked items (the tooltip that stays open when you click a link) and recipes in the profession window always show the full details, and an option shows them everywhere.

- **Materials** (in your bags, bank, or a recipe's reagent slots): the "sell raw" price, then your known recipes that use it, ranked by how much each unit earns when crafted instead of sold. Recipes you can make right now show "(can make N)"; greyed ones need other mats.
  - **Chains:** Silk Cloth lists "Azure Silk Hood via Bolt of Silk Cloth", valued as if you craft the bolts yourself (up to 3 crafts deep by default), and "can make" counts the raw material plus intermediates you already hold (9 bolts count as 36 Silk Cloth).
  - A `*` means another reagent has no price, so that gain is overstated.
- **Recipes in the profession window list:** mats value, crafted value, what crafting adds per craft, and the total for what you can make now. Guide recipes also say where they sit in the leveling guide.
- **Profit in the recipe list:** each recipe in the profession window's list shows what one craft earns over selling its mats ("+1g 20s", green or red), left of any GUIDE or NEXT badge. Orange with a `?` means a reagent has no price; "no price" means the crafted item has none.
- **Crafted items:** the same comparison for one craft.
- **Used by:** every crafting reagent gets a line like "Used by: Engineering, First Aid, Tailoring", listing each profession with any recipe that needs it, whether or not you know those recipes. Your own professions are green. The list comes from the Forever game data (593 reagents, including Forever's new recipes) and is built into the addon, so it needs no scanning.
- **Price trends:** see [Price trends](#price-trends).
- **Auctionator:** Tradewise lines also appear when you hover items in Auctionator's Selling tab.
- **Bag markers:** reagents that one of this character's professions uses get a green glow and that profession's icon in the top-left corner. Works in the default bags, BetterBags, Baganator (as a corner widget you can move or turn off in its settings, under the item icon corners), Bagnon, AdiBags, ArkInventory, ElvUI and Tukui. `/tw debug` says which of them Tradewise hooked into.
- **Craft, sell or vendor markers (optional):** turn on "Bag markers say what to do" in Options and each marker says what to do with the item instead. The profession's icon with a green border: one of your recipes earns more than selling it, and you have the mats to make it now. A coin with a gold border: a reagent you'd best sell on the auction house. A vendor icon with a grey border: a vendor pays at least what the auction house would after its cut, so skip the auction house. Grey (junk) items are left alone. In Baganator this is its own corner widget, "Tradewise: craft, sell or vendor".
- **Sell to a vendor:** the tooltip of any item a vendor pays more for than the auction house (after the cut) says so, with both prices.

Each of these can be turned off or tuned in [Options](#options) (Tooltips).

## Price trends

For items your recipes use or make.

- **Tooltip section:** today's price against the usual (median) price, whether the last 7 days are up or down on the week before, and, once there are 14+ days of prices, which weekday is usually highest and lowest ("Usually highest Sat (+12%), lowest Tue (-6%)").
- **High and low** are measured in the item's own usual daily swing: a robust z-score (distance from the median over 1.4826 x the median absolute deviation, both on log prices). 1.5 swings or more is high or low. With under 7 days of prices it falls back to +-10%.
- **Only real patterns are claimed.** A weekday pattern or a weekly move is shown only when a shuffle test says it beats day-to-day noise: randomly relabelling the days 200 times must rarely produce as big a difference, and the best and worst weekday must differ by at least 3%. The chart's best-day highlight and "Best day to sell" follow the same test.
- **Stock-up hints:** reagent tooltips suggest stocking up when a reagent is 1.5 swings or more below normal and its history shows it usually recovers within a week.
- **Panel notes** when the crafted item is high or low (Options: Price trends).
- **Data:** Auctionator keeps the lowest and highest price for each day you scanned, for 21 days by default. Tradewise also saves Auctionator's price after every scan for 120 days, so the history grows past Auctionator's limit. Each day counts once, at the median of the prices logged that day, so scanning more on some days doesn't make them look cheap.
- **Getting good patterns:** weekday patterns need at least two weeks of scans, with each weekday scanned at least twice. Scanning on different days and times helps. Prices are compared with the week around them, so a steady rise or fall isn't mistaken for a weekday effect.

## Where prices come from

- **Auction prices:** Auctionator's latest scan price. Prices older than 2 days (configurable) are shown in orange.
- **Typed prices** override everything for that item until you clear them.
- **Disenchant values:** Auctionator's disenchant estimate.
- **Vendor prices,** in order:
  1. vendors this character has opened (the cheapest seen, since reputation discounts differ between characters),
  2. vendors any of your characters opened,
  3. Auctionator's own record of vendor prices,
  4. the addon's built-in list of the original game's prices (marked "estimate").

  Opening a vendor saves its real prices. Only unlimited-stock items bought with gold are learned.
- **Price history:** Auctionator's daily low/high plus Tradewise's own per-scan log (see [Price trends](#price-trends)).

## Auctionator integration

- **Prices and history** for every view, chart and tooltip. Tradewise refreshes after each Auctionator scan.
- **Shopping lists:** the panel's and the queue's **Shopping list** buttons fill an Auctionator list called "Tradewise" (Shopping tab), with quantities.
- **Check prices:** an exact Auctionator search for one recipe's reagents and product.
- **Selling tab tooltips** show Tradewise's lines.
- If a shopping-list or search call fails, the addon prints Auctionator's error message.

## Options

Esc > Options > AddOns > Tradewise, or `/tw options`. Changes apply right away.

| Section | Setting | Default |
|---|---|---|
| Prices | Goblin auction house (15% cut) instead of capital (5%) | Off |
| | Count bank items | On |
| | Flag prices older than (days), 1-14 | 2 |
| | My share of market sales when I have none listed (%), 5-100 | 25 |
| | Use what my sales actually fetched (realized price) | On |
| Windows | Open with the profession window | On |
| | Open with the auction house | On |
| | Show a tab on the profession window | On |
| | Show minimap button | On |
| | Show my queue under the profession window | On |
| | Window size (%), 70-130 | 100 |
| | Compact panel | Off |
| | Match ElvUI's look (when ElvUI is loaded) | On |
| Leveling guide | Coach in the profession window | On |
| | Select the guide's recipe when I open a profession | On |
| Gathering meter | Track gathering in the background | On |
| | Show the meter when I gather | On |
| | Value gathering at latest prices (off = long-term typical) | Off |
| | Days in the long-term price, 7-90 | 30 |
| | Also count cloth, meat and elementals from mobs | Off |
| Tooltips | Add Tradewise lines to item tooltips | On |
| | Always show the full details (off = short, Shift for more) | Off |
| | Show which professions use a reagent | On |
| | Show profit per craft in the profession window | On |
| | Mark reagents for your professions in your bags | On |
| | Bag markers say what to do: craft, sell or vendor | Off |
| | Recipes listed for a material, 1-10 | 5 |
| | Crafting chain depth, 1-4 (1 = direct uses only) | 3 |
| Price trends | Show price trends in tooltips | On |
| | Show "good time to sell" notes in the panel | On |

## Slash commands

| Command | What it does |
|---|---|
| `/tw` | Show or hide the panel. |
| `/tw start` (or `home`) | The start page. |
| `/tw best` | Open Best crafts. |
| `/tw queue` | Open Best crafts on the Queue view. |
| `/tw level` (or `leveling`) | Open Best crafts on the Leveling view. |
| `/tw find <recipe name>` | Open a learned recipe in the panel. |
| `/tw gather` (or `meter`) | Show or hide the gathering meter. |
| `/tw farm` | Start a farming session (stops it if one is running). |
| `/tw farm pause` (or `resume`) | Pause or resume the session. |
| `/tw farm stop` | Stop the session and print a summary. |
| `/tw options` (or `config`, `settings`) | Open the options. |
| `/tw capital` / `/tw goblin` | Use the 5% or 15% auction house cut. |
| `/tw bank` | Toggle counting bank items (and say how old the snapshot is). |
| `/tw tooltips` | Toggle Tradewise's tooltip lines. |
| `/tw minimap` | Show or hide the minimap button. |
| `/tw clear` | Forget every typed-in price. |
| `/tw resetpos` (or `reset`) | Put the panel back in its default place. |
| `/tw version` | Print the version, and warn if the Auctionator part didn't load. |
| `/tw debug` | Print what the addon can see (version, whether the Auctionator part loaded, events the client rejected, bank containers), for bug reports. |

## How the math works

For N crafts, with the auction house cut at 5% (capital) or 15% (goblin):

- **Sell the mats:** each auction-house reagent's price x how many N crafts use, minus the cut. Vendor reagents aren't in this, since you can't sell them for their buy price.
- **Craft and sell:** the crafted item's price x how many N crafts make (averaged when a recipe makes a range), minus the cut, minus what the vendor reagents cost.
- **Craft and disenchant:** the same with Auctionator's disenchant value instead of the item's price.
- The **verdict** takes the better crafting route and compares it with selling the mats. Each total is rounded to the copper once, at the end.
- A price that comes from what a vendor would pay you (an item with no auction price) has no auction cut taken off.
- If a reagent has no price, the verdict reads **NEEDS A PRICE** with the most crafting could gain, since the true gain is lower by whatever that reagent is worth. When crafting loses even so, it still says sell.
- **Deposits:** the panel's verdict leaves them out (they're refunded when an item sells). The Best crafts columns take off the expected relisting cost per craft, from the deposits you've actually lost to expiries and cancellations per sale.
- **Sales per day, realized price and market share:** see [sales tracking](#will-it-sell-sales-tracking).
- **Cost per skill point:** see [Leveling planner](#leveling-planner).

## Saved data

Everything is saved in one saved variable, `TradewiseDB`, in your `WTF` folder. Updating or reinstalling the addon never touches it.

- **Account-wide:** settings, learned recipes, typed prices, vendor prices seen by any character, Tradewise's price log and the list of gathered items.
- **Per character:** bank snapshot, cheapest vendor prices, auction log, craft queue, restock targets, profession skill levels and gathering history.

## Troubleshooting and known limits

Tradewise is tested outside the game against a fake WoW API (see [Development](#development)) but not every part has been checked in the real Forever client. The parts most likely to need a fix:

- **Recipe-list tooltips** hook the modern profession window's recipe buttons. If hovering a recipe shows nothing extra, the reagent and crafted-item tooltips still work.
- **Docking and following your recipe clicks** assume Forever uses the modern profession window. If the panel doesn't appear when you click a recipe, use `/tw find <recipe>`.
- **Built-in vendor prices** for thread and dye are the original game's. They're replaced by real ones once you visit a vendor.
- **Bank snapshot:** it reads every bank container the client lists. If bank mats don't show up after a bank visit, open the bank, type `/tw debug`, and include what it prints in a bug report.
- **Price trends** read Auctionator's price history through an internal function. If an Auctionator update changes it, trend lines fall back to Tradewise's own log; nothing else breaks.
- **"The Auctionator part didn't load"** from `/tw version` means a new file was added to the addon: quit and restart the game, not just `/reload`.
- **Recipes or colours missing:** open the profession window again; recipes and skill-up colours are read from it.

- **Bag markers missing in your bag addon:** type `/tw debug`. The "bag addons" line says which bag addons are loaded and whether the markers hooked into each. "loaded but NOT hooked" means that addon changed how it draws its buttons; please report it with the addon's version. Tooltips work in every bag addon regardless, since they all use the game's own tooltip.
- **ElvUI:** with ElvUI loaded, Tradewise's windows, buttons and boxes take ElvUI's flat dark look (ElvUI's own skinning for edit boxes and close buttons). Turn off "Match ElvUI's look" in Options to keep Tradewise's own look; the change takes effect after a /reload. Tooltips, the profession window panel and tab, the bag markers in ElvUI's bags, and the minimap button on ElvUI's square minimap are all supported.

Report bugs at [GitHub issues](https://github.com/colindickson/tradewise/issues), with the output of `/tw debug` where it helps.

## Shared auction house prices (price-share)

`price-share/` is a separate, optional Node server (no dependencies) where players upload their `Auctionator.lua` and get it back with prices and price history merged across everyone on the same ruleset and faction. More shared history means better charts and trends in Tradewise. See [price-share/README.md](price-share/README.md) to run it.

## Development

```
Tradewise/        the addon (Tradewise.toc lists the load order)
tests/            Lua 5.1 tests against a fake WoW API
scripts/          test, version check, changelog and local packaging helpers
installer/        Windows installer for the release zip
price-share/      Auctionator price-sharing server (separate Node app)
.pkgmeta          release packaging (BigWigs packager)
.luacheckrc       lint config, including the WoW API globals the addon uses
```

### Tests and lint

- **All tests:** `scripts/test.sh` (needs `lua5.1`). It runs every `tests/test_*.lua`, the smoke test and the renderer.
- **Unit tests:** the profit math, money formatting and price parsing (`tests/test_calc.lua`, hand-worked cases plus 20,000 random cases checked against a separately written formula), price trends (`test_trends.lua`), sales tracking (`test_sales.lua`), the gathering meter (`test_gather.lua`) and leveling guides (`test_guides.lua`).
- **Smoke test:** `lua5.1 tests/smoke.lua` loads every file against a fake WoW API and exercises the panel, tooltips, slash commands, vendor learning and the Auctionator refresh.
- **Renderer:** `lua5.1 tests/render.lua out.html <scene>` draws the real panel and chart code into an HTML page through a fake frame API that tracks anchors and sizes. Scenes: `candles`, `margin`, `line`, `empty`, `best`, `queue`, `level`, `home`.
- **Lint:** `luacheck Tradewise` (install with `luarocks install luacheck`).

### CI

GitHub Actions runs on every push to `main` and every pull request: luacheck, the version check (`scripts/version.sh`) and tests, a syntax check of the price-share server, and a zip build with both the BigWigs packager and `scripts/package.sh`, which must hold the same files. The rendered panels and the zip are uploaded as build artifacts.

### Releasing

Pushing a tag such as `v0.19.0` builds `Tradewise-v0.19.0.zip` and publishes a GitHub Release with the changelog notes. The version lives in two places that CI checks agree: `Tradewise/Tradewise.toc` and `CHANGELOG.md`. See [RELEASING.md](RELEASING.md) and [CHANGELOG.md](CHANGELOG.md). Build a zip locally with `scripts/package.sh`.
