-- Loads every addon file against a fake WoW API and drives the panel and tooltips,
-- to catch Lua errors before you try it in game. Run from the repo root.
local frames, handlers = {}, {}
local function widget()
  local w = { shown = false, text = "", points = {} }
  return setmetatable(w, { __index = function(t, k)
    if k == "Show" then return function(self) self.shown = true end end
    if k == "Hide" then return function(self) self.shown = false end end
    if k == "IsShown" then return function(self) return self.shown end end
    if k == "SetShown" then return function(self, v) self.shown = v and true or false end end
    if k == "SetText" then return function(self, v) self.text = v end end
    if k == "GetText" then return function(self) return self.text end end
    if k == "HasFocus" then return function() return false end end
    if k == "GetPoint" then return function(self) return self.points[1] and unpack(self.points[1]) end end
    if k == "SetPoint" then return function(self, ...) table.insert(self.points, { ... }) end end
    if k == "SetFrameLevel" then return function(self, v) rawset(self, "level", v) end end
    if k == "GetFrameLevel" then return function(self) return rawget(self, "level") end end
    if k == "ClearAllPoints" then return function(self) self.points = {} end end
    if k == "SetScript" then return function(self, ev, fn) local s = rawget(self, "scripts") or {}; rawset(self, "scripts", s); s[ev] = fn end end
    if k == "RegisterEvent" then return function(self, ev)
      if ev == "PLAYERREAGENTBANKSLOTS_CHANGED" or ev == "BANKFRAME_OPENED" then
        error("Attempt to register unknown event \"" .. ev .. "\"") -- like Forever
      end
      handlers[ev] = handlers[ev] or {}; table.insert(handlers[ev], self) end end
    if k == "CreateFontString" or k == "CreateTexture" or k == "CreateLine" then return function() return widget() end end
    if k == "GetStringWidth" then return function() return 60 end end
    if type(k) == "string" and not k:match("^%u") then return nil end
    return function() end
  end })
end
function CreateFrame(_, name) local f = widget(); table.insert(frames, f); if name then _G[name] = f end; return f end
UIParent = widget(); UISpecialFrames = {}; GameTooltip = widget(); ItemRefTooltip = widget()
Minimap = widget()
SlashCmdList = {}
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
C_Timer = { After = function(_, fn) fn() end }
C_AddOns = { GetAddOnMetadata = function() return "0.5.1" end }
GetBuildInfo = function() return "1.60.1", "70425", "Nov 2026", 16001 end
UnitName = function() return "Colintest" end
GetRealmName = function() return "Forever" end
local now = os.time({ year = 2026, month = 11, day = 24, hour = 12 })
time = function(t) if t then return os.time(t) end return now end
date = os.date
Enum_BagIndex = { Backpack = 0, Bank = -1, Reagentbank = -3, BankBag_1 = 6, AccountBankTab_1 = 13 }
local bankBags = { [-1] = { { 4306, 20 }, { 4306, 20 }, { 2589, 5 } }, [-3] = {}, [6] = {}, [13] = { { 4306, 200 } } }
C_Container = {
  GetContainerNumSlots = function(bag) return bankBags[bag] and #bankBags[bag] or 0 end,
  GetContainerItemInfo = function(bag, slot) local e = bankBags[bag] and bankBags[bag][slot]
    if e then return { itemID = e[1], stackCount = e[2] } end end,
}
local printed = {}
print = (function(p) return function(...) table.insert(printed, table.concat({ ... }, " ")) end end)(print)

local items = {
  [4305] = { "Bolt of Silk Cloth", 1, 300 }, [6260] = { "Blue Dye", 1, 12 }, [2321] = { "Fine Thread", 1, 25 },
  [7048] = { "Azure Silk Hood", 2, 1100 }, [4306] = { "Silk Cloth", 1, 150 }, [7050] = { "Silk Headband", 2, 300 },
}
local bags = { [4305] = 9, [6260] = 10, [2321] = 12, [4306] = 60 }
C_Item = {
  GetItemInfo = function(id) local i = items[id]; if not i then return nil end
    return i[1], "link", i[2], 1, 1, "", "", 1, "", 0, i[3] end,
  GetItemCount = function(id) return bags[id] or 0 end,
  RequestLoadItemDataByID = function() end,
}
ITEM_QUALITY_COLORS = { [1] = { hex = "|cffffffff" }, [2] = { hex = "|cff1eff00" } }
Enum = { PlayerInteractionType = { Merchant = 5, Banker = 8 }, BagIndex = Enum_BagIndex, CraftingReagentType = { Basic = 1 }, TradeskillRecipeType = { Item = 1, Enchant = 3 }, TooltipDataType = { Item = 0 } }
local schematics = {
  [8786] = { name = "Azure Silk Hood", recipeType = 1, outputItemID = 7048, quantityMin = 1, quantityMax = 1,
    reagentSlotSchematics = {
      { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 4305 } } },
      { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 6260 } } },
      { reagentType = 1, quantityRequired = 1, reagents = { { itemID = 2321 } } } } },
  [3865] = { name = "Bolt of Silk Cloth", recipeType = 1, outputItemID = 4305, quantityMin = 1, quantityMax = 1,
    reagentSlotSchematics = { { reagentType = 1, quantityRequired = 4, reagents = { { itemID = 4306 } } } } },
  [8762] = { name = "Silk Headband", recipeType = 1, outputItemID = 7050, quantityMin = 1, quantityMax = 1,
    reagentSlotSchematics = { { reagentType = 1, quantityRequired = 3, reagents = { { itemID = 4306 } } },
      { reagentType = 1, quantityRequired = 2, reagents = { { itemID = 2321 } } } } },
  [7418] = { name = "Enchant Bracer - Minor Health", recipeType = 3, quantityMin = 1, quantityMax = 1,
    reagentSlotSchematics = { { reagentType = 1, quantityRequired = 1, reagents = { { itemID = 4306 } } } } },
}
C_TradeSkillUI = {
  GetRecipeSchematic = function(id) return schematics[id] end,
  GetAllRecipeIDs = function() return { 8786, 3865, 8762, 7418 } end,
  GetRecipeInfo = function(id) return { recipeID = id, learned = true,
    relativeDifficulty = ({ [8786] = 0, [3865] = 1, [8762] = 2, [7418] = 3 })[id], numSkillUps = 1 } end,
  GetChildProfessionInfo = function() return { professionName = "Tailoring", skillLevel = 120, maxSkillLevel = 150 } end,
}
local ahPrices = { [4305] = 11500, [4306] = 3000, [7048] = 39000, [7050] = 8000 }
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(_, id) return ahPrices[id] end,
  GetAuctionAgeByItemID = function(_, id) return id == 4306 and 3 or 0 end,
  GetDisenchantPriceByItemID = function(_, id) return id == 7048 and 17500 or nil end,
  RegisterForDBUpdate = function(_, fn) Auctionator.cb = fn end,
  ConvertToSearchString = function(_, t) return '"' .. t.searchString .. '";;' .. (t.quantity or "") end,
  DeleteShoppingList = function(_, name) Auctionator.lists = Auctionator.lists or {}; if not Auctionator.lists[name] then error("no list") end; Auctionator.lists[name] = nil end,
  CreateShoppingList = function(_, name, terms) Auctionator.lists = Auctionator.lists or {}; if Auctionator.lists[name] then error("exists") end; Auctionator.lists[name] = terms end,
  MultiSearchExact = function(_, names) Auctionator.searched = names end,
} } }
do
  local day0 = os.time({ year = 2020, month = 1, day = 1, hour = 0 })
  local today = math.floor((os.time({ year = 2026, month = 11, day = 24, hour = 0 }) - day0) / 86400 + 0.5)
  Auctionator.Database = { GetPriceHistory = function(_, key)
    if key ~= "4305" then return {} end
    local out = {}
    for d = today - 20, today do
      local wday = os.date("*t", day0 + d * 86400 + 43200).wday
      local p = (wday == 1 or wday == 7) and 13800 or 11500
      table.insert(out, { rawDay = d, minSeen = p, maxSeen = p + 500 })
    end
    return out
  end }
end
local proxies, opened = {}, nil
Settings = {
  VarType = { Boolean = "boolean", Number = "number" },
  RegisterVerticalLayoutCategory = function(name) local c = { name = name, GetID = function() return 77 end }; return c, { AddInitializer = function() end } end,
  RegisterProxySetting = function(cat, var, typ, name, default, get, set) local st = { var = var, get = get, set = set, typ = typ }; proxies[var] = st; return st end,
  CreateCheckbox = function() end,
  CreateSliderOptions = function(a, b, c) return { min = a, max = b, step = c } end,
  CreateSlider = function() end,
  RegisterAddOnCategory = function(c) Settings.registered = c end,
  OpenToCategory = function(id) opened = id end,
}
local tooltipCalls = {}
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) TooltipDataProcessor.fn = fn end }
hooksecurefunc = function(t, k, fn) local old = t[k]; t[k] = function(...) old(...); fn(...) end end
ProfessionsRecipeListRecipeMixin = { OnEnter = function() end, OnLeave = function() end }
EventRegistry = { RegisterCallback = function(_, ev, fn) EventRegistry[ev] = fn end }

local ns = {}
local tocFiles = {}
for file in io.open("Tradewise/Tradewise.toc"):read("*a"):gmatch("\n([%w_]+)%.lua") do table.insert(tocFiles, file) end
assert(#tocFiles >= 17, "files listed in the TOC")
for _, file in ipairs(tocFiles) do
  local chunk = assert(loadfile("Tradewise/" .. file .. ".lua"))
  chunk("Tradewise", ns)
end
local function fire(ev, ...) for _, f in ipairs(handlers[ev] or {}) do rawget(f, "scripts").OnEvent(f, ev, ...) end end

fire("ADDON_LOADED", "Tradewise")
assert(ns.db and ns.db.cut == 0.05, "db not initialised")
fire("TRADE_SKILL_SHOW")
local n = 0; for _ in pairs(ns.db.recipes) do n = n + 1 end
assert(n == 4, "expected 4 cached recipes, got " .. n)

-- Panel: select the hood via the profession list callback
EventRegistry["ProfessionsRecipeListMixin.Event.OnRecipeSelected"](nil, { recipeID = 8786 })
local res = ns.Recipes.Evaluate(8786)
assert(res.max == 4, "hood max should be 4 (bolts limit), got " .. res.max)
assert(res.rows[2].isVendor and res.rows[3].isVendor, "dye and thread should be vendor items")
print("hood: sell mats", ns.Calc.FormatMoney(res.sellMats), "craft", ns.Calc.FormatMoney(res.craft), "diff", ns.Calc.FormatMoney(res.diff), "DE", ns.Calc.FormatMoney(res.disenchant))
assert(res.diff > 0)
local panel = TradewisePanel or nil
-- Enchant shows minimum tip
EventRegistry["ProfessionsRecipeListMixin.Event.OnRecipeSelected"](nil, { recipeID = 7418 })
local e = ns.Recipes.Evaluate(7418)
assert(e.recipe.isEnchant and e.diff == nil and e.minimumTip == math.floor(3000 * 0.95 + 0.5), "enchant minimum tip wrong")
-- Slash commands
SlashCmdList.TRADEWISE("goblin"); assert(ns.db.cut == 0.15)
SlashCmdList.TRADEWISE("find bolt")
SlashCmdList.TRADEWISE("bank")
SlashCmdList.TRADEWISE("capital"); assert(ns.db.cut == 0.05)
SlashCmdList.TRADEWISE("")
SlashCmdList.TRADEWISE("help")
-- Override a price, then Auctionator scan callback
ns.Prices.SetOverride(4305, 10000)
assert(ns.Recipes.Evaluate(8786).rows[1].source == "you")
Auctionator.cb()
-- Merchant learning
GetMerchantNumItems = function() return 1 end
GetMerchantItemID = function() return 6260 end
GetMerchantItemInfo = function() return "Blue Dye", nil, 60, 1 end
fire("MERCHANT_SHOW"); assert(ns.db.vendorBuy[6260] == 60, "vendor price not learned")
-- Accuracy audit: vendor reagents are fixed-price and always available
do
  bags[6260], bags[2321] = 0, 0           -- hold no dye or thread at all
  local r = ns.Recipes.Evaluate(8786)
  assert(r.max == 4, "vendor mats must never limit crafts, got max " .. r.max)
  assert(r.rows[2].isVendor and r.rows[3].isVendor, "vendor rows lost their vendor flag")
  ns.Prices.SetOverride(6260, 75)          -- a typed price changes the price, not the kind
  r = ns.Recipes.Evaluate(8786)
  assert(r.rows[2].isVendor and r.rows[2].price == 75, "override turned a vendor item into an AH mat")
  ns.Prices.SetOverride(6260, nil)
  bags[6260], bags[2321] = 10, 12
  -- merchant learning: limited stock and token-cost items are ignored, stacks are divided
  local saved = ns.db.vendorBuy[6260]
  GetMerchantNumItems = function() return 3 end
  GetMerchantItemID = function(i) return ({ 6260, 9001, 9002 })[i] end
  C_MerchantFrame = { GetItemInfo = function(i)
    return ({ { price = 60, stackCount = 1, numAvailable = 5 },          -- limited stock
              { price = 100, stackCount = 1, numAvailable = -1, hasExtendedCost = true },
              { price = 37, stackCount = 5, numAvailable = -1 } })[i] end }
  fire("MERCHANT_SHOW")
  assert(ns.db.vendorBuy[6260] == nil, "limited-stock entry should be dropped")
  assert(ns.db.vendorBuy[9001] == nil, "token-cost item should be ignored")
  assert(ns.db.vendorBuy[9002] == 37 / 5, "stack price should be divided without rounding")
  local p, kind = ns.Prices.VendorBuy(6260)
  assert(p == 50 and kind == "estimate", "built-in Blue Dye price should apply, got " .. tostring(p) .. " " .. tostring(kind))
  -- Auctionator's vendor cache is used when we have not seen the vendor ourselves
  Auctionator.API.v1.GetVendorPriceByItemID = function(_, id) return id == 9003 and 15 or nil end
  p, kind = ns.Prices.VendorBuy(9003)
  assert(p == 15 and kind == "seen", "Auctionator vendor price not used")
  Auctionator.API.v1.GetVendorPriceByItemID = nil
  C_MerchantFrame = nil
  ns.db.vendorBuy[6260], ns.db.vendorBuy[9002] = saved, nil
  print("vendor accuracy checks passed")
end
-- Vendor prices are per character, cheapest vendor kept: a reputation discount survives a
-- full-price vendor, and doesn't leak to alts
do
  local mine = ns.CharTable("vendorBuyBy")
  local before = ns.db.vendorBuy[6260]
  GetMerchantNumItems = function() return 1 end
  GetMerchantItemID = function() return 6260 end
  C_MerchantFrame = { GetItemInfo = function() return { price = 48, stackCount = 1, numAvailable = -1 } end }
  fire("MERCHANT_SHOW")
  C_MerchantFrame = { GetItemInfo = function() return { price = 60, stackCount = 1, numAvailable = -1 } end }
  fire("MERCHANT_SHOW")
  assert(ns.Prices.VendorBuy(6260) == 48, "this character keeps its cheaper vendor, got " .. tostring(ns.Prices.VendorBuy(6260)))
  assert(ns.db.vendorBuy[6260] == 60, "account-wide fallback is the last vendor seen")
  local realKey = ns.CharKey
  ns.CharKey = function() return "Alt-Realm" end
  assert(ns.Prices.VendorBuy(6260) == 60, "an alt doesn't get this character's discount")
  ns.CharKey = realKey
  C_MerchantFrame = nil
  mine[6260], mine[9002] = nil, nil
  ns.db.vendorBuy[6260] = before
  print("per-character vendor prices passed")
end
-- Tooltips
local tip = widget(); local lines = {}
tip.AddLine = function(_, t) table.insert(lines, t) end
tip.AddDoubleLine = function(_, a, b) table.insert(lines, a .. " | " .. b) end
GameTooltip = tip
-- Shift held: the full tooltip (the short one is tested further down)
local shiftDown = true
IsShiftKeyDown = function() return shiftDown end
TooltipDataProcessor.fn(tip, { id = 4306 })
TooltipDataProcessor.fn(tip, { id = 7048 })
for _, l in ipairs(lines) do print("  tip:", l) end
assert(#lines > 4, "tooltip lines missing")
-- Best-use ranking for Silk Cloth: bolts and headbands use it, plus one enchant
local uses, enchants = ns.Recipes.BestUses(4306)
assert(#uses == 3 and enchants == 1, "expected 3 uses (incl. hood via bolt) + 1 enchant, got " .. #uses)
local hoodUse
for _, u in ipairs(uses) do
  io.stderr:write(("  use: %s via=%s perUnit=%s canMake=%s\n"):format(u.recipe.name, u.via and table.concat(u.via, ">") or "-", tostring(u.perUnit), tostring(u.canMake)))
  if u.recipeID == 8786 then hoodUse = u end
end
assert(hoodUse and hoodUse.via and hoodUse.via[1] == "Bolt of Silk Cloth", "hood should be reached via bolt")
assert(hoodUse.canMake == 12, "(60 silk + 9 held bolts x 4) / 8 per hood = 12, got " .. tostring(hoodUse.canMake))
-- hood via bolts: 1 hood = 8 silk (raw 8 x 3000 x .95 = 22800) -> 39000 x .95 = 37050 minus vendor dye/thread
-- (dye learned at 60 each x2, Fine Thread built-in 1s) = 36830; gain 14030 over 8 silk
assert(math.abs(hoodUse.perUnit - 14030 / 8) < 0.01, "hood per-unit gain wrong: " .. tostring(hoodUse.perUnit))
assert(uses[1].perUnit >= uses[2].perUnit, "uses not sorted best first")
-- Profession window recipe-list hover
lines = {}
tip.GetOwner = function() return nil end
tip.SetOwner = function() end
tip.SetText = function(_, t) table.insert(lines, "[title] " .. t) end
fire("ADDON_LOADED", "Blizzard_Professions")
local button = { GetElementData = function() return { data = { recipeInfo = { recipeID = 8786, name = "Azure Silk Hood" } } } end }
ProfessionsRecipeListRecipeMixin.OnEnter(button)
ProfessionsRecipeListRecipeMixin.OnLeave(button)
for _, l in ipairs(lines) do print("  recipe tip:", l) end
assert(#lines >= 4, "recipe list tooltip missing")
-- Bank snapshot: 40 Silk Cloth in the bank (account bank tab ignored)
ns.db.includeBank = true
assert(ns.Inventory.BankAge() == nil, "no bank snapshot expected yet")
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5) -- a merchant, not the bank
assert(ns.Inventory.BankAge() == nil, "merchant must not count as bank")
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
local savedBags = bankBags
bankBags = {} -- after closing, the client no longer lists bank slots
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
fire("BAG_UPDATE_DELAYED")
bankBags = savedBags
assert(ns.Inventory.BankCount(4306) == 40, "bank should hold 40 silk, got " .. ns.Inventory.BankCount(4306))
assert(ns.Inventory.Count(4306) == 100, "bags 60 + bank 40")
now = now + 7200
assert(ns.Inventory.BankAge() == "2h ago", "bank age: " .. tostring(ns.Inventory.BankAge()))
local uses2 = ns.Recipes.BestUses(4306)
for _, u in ipairs(uses2) do if u.recipeID == 8786 then
  assert(u.canMake == 17, "(100 silk + 36 from bolts) / 8 = 17, got " .. u.canMake) end end
lines = {}
GameTooltip = tip; tip.__cosItem = nil
TooltipDataProcessor.fn(tip, { id = 4306 })
print("  bank tip:", lines[4])
assert(lines[4]:find("40 in bank, seen 2h ago"), "tooltip should mention bank")
fire("BAG_UPDATE_DELAYED"); fire("ITEM_DATA_LOAD_RESULT"); fire("TRADE_SKILL_CLOSE")
-- Forever case: the known bank IDs have no slots; the bank lives at another ID (20).
bankBags = { [-1] = {}, [-3] = {}, [6] = {}, [13] = { { 4306, 200 } }, [3] = { { 4306, 1 } },
  [20] = { { 4306, 70 }, { 2589, 1 } } }
fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
assert(ns.Inventory.BankCount(4306) == 70, "probed bank should hold 70 silk, got " .. ns.Inventory.BankCount(4306))
assert(ns.db.bankIDs and ns.db.bankIDs[1] == 20, "bank ID 20 should be remembered")
-- Auctionator integration
ns.db.includeBank = false
local ok = ns.Bridge.MakeShoppingList(8786, 10) -- 10 hoods: need 20 bolts, have 9
local list = Auctionator.lists and Auctionator.lists["Tradewise"]
assert(ok and list and #list == 1 and list[1] == '"Bolt of Silk Cloth";;11', "shopping list wrong: " .. tostring(list and list[1]))
assert(ns.Bridge.MakeShoppingList(8786, 10), "second list should replace the first")
assert(not ns.Bridge.MakeShoppingList(8786, 1), "nothing missing for 1 hood")
assert(not ns.Bridge.CheckPrices(8786), "needs AH open")
AuctionHouseFrame = widget(); AuctionHouseFrame:Show()
assert(ns.Bridge.CheckPrices(8786), "check prices failed")
assert(#Auctionator.searched == 2, "should search bolt + hood (dye/thread are vendor), got " .. #Auctionator.searched)
fire("AUCTION_HOUSE_SHOW")
local planned = ns.Recipes.Evaluate(8786, 10, true)
assert(planned.crafts == 10 and planned.max == 4, "planning beyond mats")
AuctionHouseFrame:Hide(); fire("AUCTION_HOUSE_CLOSED")
-- Recipe search
local found = ns.Recipes.Search("silk")
assert(#found == 3, "silk should match hood, bolt, headband; got " .. #found)
assert(found[1].canMake > 0, "craftable recipes first")
assert(#ns.Recipes.Search("") == 4, "empty search lists every recipe")
assert(#ns.Recipes.Search("zzz") == 0)
for _, r in ipairs(found) do io.stderr:write(("  search: %s x%d %s\n"):format(r.name, r.canMake, tostring(r.diff))) end
-- Price trends
ns.Trends.Record()
assert(ns.db.priceLog and ns.db.priceLog[4305] and ns.db.priceLog[4305][1][2] == 11500, "Record should log fresh bolt price")
assert(not ns.db.priceLog[4306], "silk price is 3 days old, should not be logged")
local before = #ns.db.priceLog[4305]
ns.Trends.Record()
assert(#ns.db.priceLog[4305] == before, "same price within an hour is not logged twice")
local a = ns.Trends.ForItem(4305)
assert(a and a.days >= 21, "trend should see 21+ days")
assert(a.best == 1 or a.best == 7, "weekend should be best, got " .. tostring(a.best))
lines = {}; GameTooltip = tip; tip.__cosItem = nil
TooltipDataProcessor.fn(tip, { id = 4305 })
local all = table.concat(lines, "\n")
io.stderr:write("  trend tip:\n", all, "\n")
assert(all:find("price trend"), "bolt tooltip should show price trend")
-- Short tooltip (Shift not held): a few lines and a hint
do
  shiftDown = false
  lines = {}; tip.__cosItem = nil
  TooltipDataProcessor.fn(tip, { id = 4306 })
  local short = table.concat(lines, "\n")
  io.stderr:write("  short tip:\n", short, "\n")
  assert(short:find("Tradewise: sell raw"), "short tip names the raw price")
  assert(short:find("Best: "), "short tip names the best recipe")
  assert(short:find("Used by:"), "short tip keeps the Used by line")
  assert(short:find("Hold Shift"), "short tip hints at Shift")
  assert(not short:find("more recipes") and not short:find("2%. "), "short tip lists one recipe")
  assert(#lines < 8, "short tip is short: " .. #lines)
  lines = {}; tip.__cosItem = nil
  TooltipDataProcessor.fn(tip, { id = 7048 }) -- crafted hood
  short = table.concat(lines, "\n")
  assert(short:find("Crafting adds") or short:find("Crafting loses"), "short tip for a crafted item: " .. short)
  ns.db.tooltipFull = true
  lines = {}; tip.__cosItem = nil
  TooltipDataProcessor.fn(tip, { id = 4306 })
  assert(table.concat(lines, "\n"):find("best use") and not table.concat(lines, "\n"):find("Hold Shift"), "option shows the full tip")
  -- later tests check the full lines; Shift stays up so clicks aren't shift-clicks
  print("short tooltips passed")
end
local cs = ns.Trends.CandlesForItem(4305, 21)
assert(#cs >= 21 and cs[#cs].full, "21 days of candles, today's from the log: " .. #cs)
-- Best crafts
do
  local b = ns.Recipes.Best(5)
  assert(not b.allChars, "known recipes should be tracked per character")
  assert(#b.have == 1 and b.have[1].recipeID == 8786, "only the hood beats selling its mats, got " .. #b.have)
  local hood = ns.Recipes.Evaluate(8786)
  assert(b.have[1].total == hood.diff and b.have[1].crafts == hood.max, "have-list total should match the panel")
  -- buying: 1 hood sells for 39000 x .95 = 37050, minus 2 dye at 60 and 1 Fine Thread at 100,
  -- minus 2 bolts at the bolt's auction price
  local bolt = ns.Prices.Get(4305)
  local hoodBuy
  for _, e in ipairs(b.buy) do if e.recipeID == 8786 then hoodBuy = e end end
  assert(hoodBuy and hoodBuy.per == 37050 - 220 - 2 * bolt, "hood buy profit wrong: " .. tostring(hoodBuy and hoodBuy.per))
  assert(hoodBuy.spend == 2 * bolt + 220, "hood mat cost wrong")
  for i = 2, #b.buy do assert(b.buy[i - 1].per >= b.buy[i].per, "buy list not sorted") end
  for _, e in ipairs(b.buy) do assert(e.recipeID ~= 7418, "enchants are not listed") end
  -- the Best crafts window
  ns.UI.panel.GetLeft = function() return 900 end
  ns.UI.panel.GetEffectiveScale = function() return 1 end
  ns.UI.panel.SetHeight = function(self, h) rawset(self, "h", h) end
  ns.UI.panel.GetHeight = function(self) return rawget(self, "h") end
  ns.Best.Toggle(false)
  rawget(ns.UI.panel.bestBtn, "scripts").OnClick(ns.UI.panel.bestBtn)
  assert(ns.Best.IsShown(), "Best crafts button unfolds the list")
  do -- the list is the window's left half: flush with the panel, the same height
    local p1 = TradewiseBest.points[1]
    assert(p1[1] == "TOPRIGHT" and p1[2] == ns.UI.panel and p1[3] == "TOPLEFT", "list sits on the panel's left")
    assert(ns.UI.panel:GetHeight() >= ns.Best.MinHeight(), "window is tall enough for the list")
    assert(ns.UI.panel.bestBtn:GetText() == "Hide list", "button says how to fold it: " .. tostring(ns.UI.panel.bestBtn:GetText()))
    assert(ns.db.listOpen[ns.UI.Context()] == true, "unfolding is remembered for where the window is")
  end
  local rows = ns.Best.Rows()
  assert(rows[1].recipeID == 8786, "hood should top the bags list")
  for i = 2, #rows do
    local a, b = rows[i - 1], rows[i]
    if a.bags.status == "ok" and b.bags.status == "ok" then assert(a.bags.total >= b.bags.total, "bags list not sorted") end
  end
  for _, e in ipairs(rows) do
    assert(e.recipeID ~= 7418, "enchants are not listed")
    if e.recipeID == 3865 then assert(e.bags.status == "ok" and e.bags.total < 0, "bolts lose money") end
  end
  ns.db.bestOnlyGains = true; rows = ns.Best.Rows(); ns.db.bestOnlyGains = nil
  for _, e in ipairs(rows) do assert(e.bags.status == "missing" or e.bags.total > 0, "only gains filter") end
  ns.db.bestMode = "buy"; ns.Best.Refresh(); rows = ns.Best.Rows()
  assert(rows[1].recipeID == 8786 and rows[1].buy.per == hoodBuy.per and rows[1].buy.spend == hoodBuy.spend, "buy mode matches")
  -- sort by each column both ways, filter by profession, scroll
  for _, key in ipairs({ "name", "canMake", "main", "second", "pct", "trend" }) do
    ns.db.bestSortBy = { buy = key }
    for _, d in ipairs({ true, false }) do ns.db.bestDescBy = { buy = d }; ns.Best.Refresh() end
  end
  for i, h in ipairs(TradewiseBest.heads) do rawget(h, "scripts").OnClick(h) end
  ns.db.bestProf = "Tailoring"; ns.Best.Refresh(); ns.db.bestProf = nil
  rawget(TradewiseBest, "scripts").OnMouseWheel(TradewiseBest, -1)
  ns.db.bestMode, ns.db.bestSortBy, ns.db.bestDescBy = nil, nil, nil; ns.Best.Refresh()
  rawget(TradewiseBest.rows[1], "scripts").OnClick(TradewiseBest.rows[1])
  assert(ns.UI.state.recipeID == 8786, "clicking a row opens the recipe")
  rawget(TradewiseBest.rows[1], "scripts").OnEnter(TradewiseBest.rows[1])
  -- the search box: recipe, crafted item or reagent names
  ns.Best.SetFilter("Silk Cloth")
  rows = ns.Best.Rows()
  local found = {}
  for _, e in ipairs(rows) do found[e.recipeID] = true end
  assert(found[3865] and found[8762] and found[8786], "\"Silk Cloth\" finds the bolt, the headband and the hood (made from Bolts of Silk Cloth)")
  assert(TradewiseBest.foot.text:find("match \"silk cloth\"", 1, true), "the footer counts the matches: " .. tostring(TradewiseBest.foot.text))
  ns.Best.SetFilter("headband")
  rows = ns.Best.Rows(); assert(#rows == 1 and rows[1].recipeID == 8762, "a crafted item's name finds its recipe")
  ns.Best.SetFilter("BLUE DYE")
  rows = ns.Best.Rows(); assert(#rows == 1 and rows[1].recipeID == 8786, "a reagent's name finds its recipes, any case")
  ns.Best.SetFilter("nothing like this")
  assert(#ns.Best.Rows() == 0 and TradewiseBest.empty.text:find("Clear the search box", 1, true), "no match says how to get back")
  ns.Best.SetFilter("")
  assert(#ns.Best.Rows() >= 3, "clearing the search shows everything again")
  -- the chart lies over the panel, with the list still beside it
  ns.Chart.Toggle(true)
  assert(ns.Best.IsShown() and ns.Chart.IsShown(), "list and chart show together in one window")
  local cp = TradewiseChart.points[1]
  assert(cp[1] == "TOPLEFT" and cp[2] == ns.UI.panel and cp[3] == "TOPLEFT", "chart lies over the panel")
  assert(ns.UI.panel:GetHeight() >= ns.Chart.Height(), "window is tall enough for the chart")
  assert(not ns.UI.panel.closeBtn:IsShown() and not ns.UI.panel.help:IsShown(), "one X with the chart showing: the panel's corner buttons hide")
  rawget(TradewiseChart.back, "scripts").OnClick(TradewiseChart.back)
  assert(not ns.Chart.IsShown() and ns.Best.IsShown(), "<< Verdict goes back to the panel")
  assert(ns.UI.panel.closeBtn:IsShown() and ns.UI.panel.compactBtn:IsShown(), "the panel's corner buttons come back with the verdict")
  ns.Best.Toggle(false)
  assert(ns.db.listOpen[ns.UI.Context()] == false and ns.UI.panel.bestBtn:GetText():find("Best crafts", 1, true), "folding is remembered")
  ns.UI.ApplyListState(true)
  assert(not ns.Best.IsShown(), "a folded list stays folded when the window opens there again")
  SlashCmdList.TRADEWISE("best"); assert(ns.Best.IsShown(), "/tw best opens the window")
  ns.Best.Toggle(false)
  ns.UI.panel.GetLeft, ns.UI.panel.GetEffectiveScale = nil, nil
  ns.UI.panel.SetHeight, ns.UI.panel.GetHeight = nil, nil
end
-- Sales log: postings, sale and expiry mails, deposits
do
  local S = ns.Sales
  S.RecordPost(7048, 2, 60)
  S.RecordPost(7048, 1, 30)
  local inbox = {
    { subject = "Auction successful: Azure Silk Hood", money = 37050, daysLeft = 29.9, invoice = { "seller", "Azure Silk Hood" } },
    { subject = "Auction successful: Azure Silk Hood", money = 37050, daysLeft = 29.95, invoice = { "seller", "Azure Silk Hood" } },
    { subject = "Auction expired: Azure Silk Hood", money = 0, daysLeft = 29.5, item = { "Azure Silk Hood", 7048, nil, 1 } },
    { subject = "Hello from a friend", money = 100, daysLeft = 3 },
  }
  GetInboxNumItems = function() return #inbox end
  GetInboxHeaderInfo = function(i) local m = inbox[i]; return nil, nil, "Auction House", m.subject, m.money, 0, m.daysLeft end
  GetInboxInvoiceInfo = function(i) local m = inbox[i]; if m.invoice then return unpack(m.invoice) end end
  GetInboxItem = function(i) local m = inbox[i]; if m.item then return unpack(m.item) end end
  fire("MAIL_SHOW")
  local log = S.Log()
  assert(#log.events == 3, "2 sales + 1 expiry recorded, got " .. #log.events)
  fire("MAIL_INBOX_UPDATE"); fire("MAIL_SHOW")
  assert(#log.events == 3, "mails are counted once, got " .. #log.events)
  local st = S.Stats(log.events, 7048, time())
  assert(st.sold == 2 and st.expired == 1 and st.depositLost == 30, "deposit lost on the expiry should be 30, got " .. st.depositLost)
  local r = S.Rate(7048)
  assert(r.source == nil, "2 sales are too few for a rate, and there's no market data")
  table.insert(inbox, { subject = "Auction successful: Azure Silk Hood", money = 37050, daysLeft = 29, invoice = { "seller", "Azure Silk Hood" } })
  fire("MAIL_INBOX_UPDATE")
  r = S.Rate(7048)
  assert(r.source == "you" and r.mine.sold == 3, "own sales rate after 3 sales")
  assert(S.Listed(7048) == 0, "everything posted has sold or expired")
  S.RecordPost(7048, 4, 80)
  assert(S.Listed(7048) == 4, "4 listed from the open posting")
  -- the sale invoice's bid (what the buyer paid) is saved with the sale
  table.insert(inbox, { subject = "Auction successful: Azure Silk Hood", money = 30000, daysLeft = 28,
    invoice = { "seller", "Azure Silk Hood", "Buyer", 31000, 0, 0, 1550, 0, 0, 0, 1 } })
  fire("MAIL_INBOX_UPDATE")
  local last = log.events[#log.events]
  assert(last.kind == "sold" and last.bid == 31000 and last.qty == 1, "invoice bid and count read from the right places")
  -- realised price: three sales that fetched 90% of the auction price at posting time
  local base = ns.Recipes.Evaluate(8786).outPrice
  local n0 = #log.events
  for _ = 1, 3 do table.insert(log.events, { t = time(), kind = "sold", itemID = 7048, qty = 1, bid = 900, ask = 1000 }) end
  local res = ns.Recipes.Evaluate(8786)
  if res.outSource == "ah" then
    assert(res.realized == 0.9 and math.abs(res.outPrice - base * 0.9) < 1e-6, "sells-for uses the realised price")
    ns.db.realizedPrices = false
    assert(ns.Recipes.Evaluate(8786).outPrice == base, "realised price can be turned off")
    ns.db.realizedPrices = true
  end
  for i = #log.events, n0 + 1, -1 do table.remove(log.events, i) end
  GetInboxNumItems = function() return 0 end
end

-- Buying for the queue: a vendor's buy-back price isn't a buy price; a typed price on a
-- vendor item is honoured, as everywhere else; random yields plan on the minimum
do
  local Q, P = ns.Queue, ns.Prices
  local realGet = P.Get
  P.Get = function(id) if id == 99001 then return 500, "vendorsell" end return realGet(id) end
  assert(Q.BuyPrice(99001) == nil, "vendor buy-back price is not something you can buy at")
  P.Get = realGet
  local saved = ns.db.overrides[6260]
  ns.db.overrides[6260] = 77
  assert(Q.BuyPrice(6260) == 77, "typed price on a vendor item is used")
  ns.db.overrides[6260] = saved
  assert(Q.SureYield({ yield = 1.5, yieldMin = 1 }) == 1 and Q.SureYield({ yield = 1.5 }) == 1.5, "plan on the minimum yield")
end

-- Craft queue: 10 hoods need 20 bolts; with bolts dearer to buy than to make, the plan
-- makes the missing bolts from silk first
do
  local Q = ns.Queue
  Q.Clear()
  local saved = ns.db.overrides[4305]
  ns.Prices.SetOverride(4305, 13000) -- buying a bolt (13000) now costs more than 4 silk (12000)
  Q.Add(8786, 10)
  local bolts = ns.Inventory.Count(4305)
  local steps, shop, cost = Q.Plan()
  assert(steps[1].recipeID == 3865 and steps[1].intermediate and steps[1].crafts == 20 - bolts,
    "bolts first: expected " .. (20 - bolts) .. ", got " .. tostring(steps[1] and steps[1].crafts))
  assert(steps[2].recipeID == 8786 and steps[2].crafts == 10, "then 10 hoods")
  local dye
  for _, b in ipairs(shop) do if b.itemID == 6260 then dye = b end end
  assert(dye and dye.vendor and dye.qty == 20 - ns.Inventory.Count(6260), "short dye comes from a vendor")
  ns.Prices.SetOverride(4305, 10000) -- cheaper to buy bolts again
  steps, shop = Q.Plan()
  assert(#steps == 1 and steps[1].recipeID == 8786, "no intermediate when buying is cheaper")
  local boltBuy
  for _, b in ipairs(shop) do if b.itemID == 4305 then boltBuy = b end end
  assert(boltBuy and boltBuy.qty == 20 - bolts and not boltBuy.vendor, "bolts on the shopping list")
  Q.ShoppingList()
  assert(Auctionator.lists["Tradewise"] and #Auctionator.lists["Tradewise"] == 1, "Auctionator list has the bolts only")
  ns.Prices.SetOverride(4305, saved)
  -- craft next: selects the first step you can make from your bags and crafts it
  local crafted
  ProfessionsFrame = { IsShown = function() return true end }
  C_TradeSkillUI.OpenRecipe = function() end
  C_TradeSkillUI.CraftRecipe = function(id, n) crafted = { id, n } end
  Q.CraftNext()
  assert(crafted and crafted[1] == 8786 and crafted[2] == math.min(10, math.floor(ns.Inventory.BagCount(4305) / 2)), "craft next")
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 8786)
  assert(Q.Count(8786) == 9, "a finished craft counts down the queue")
  -- restock: keep 5 headbands; you have none, so 5 are planned
  Q.SetTarget(8762, 5)
  assert(Q.Planned(8762) == 5, "restock adds the shortfall")
  ProfessionsFrame = nil
  -- the Queue view
  ns.Best.Toggle(true); ns.db.bestMode = "queue"; ns.Best.Refresh()
  local rows = ns.Best.Rows()
  assert(#rows == 2, "queue view lists the queued hood and the restocked headband, got " .. #rows)
  rawget(TradewiseBest.rows[1].qbtn, "scripts").OnClick(TradewiseBest.rows[1].qbtn, "RightButton")
  rawget(TradewiseBest.rows[1].tbtn, "scripts").OnClick(TradewiseBest.rows[1].tbtn, "LeftButton")
  rawget(TradewiseBest.shopBtn, "scripts").OnClick(TradewiseBest.shopBtn)
  Q.Clear(); Q.SetTarget(8762, nil); Q.SetTarget(8786, nil)
  assert(#ns.Best.Rows() == 0, "queue empties")
  ns.Best.Refresh()
end

-- Leveling planner
do
  local rows = ns.Leveling.Rows()
  local byID = {}
  for _, e in ipairs(rows) do byID[e.recipeID] = e end
  assert(byID[7418] == nil, "grey recipes are left out")
  local hood = byID[8786]
  local one = ns.Recipes.Evaluate(8786, 1, true)
  local mats = 2 * ns.Prices.Get(4305)
  local expected = mats + one.vendorCost - (one.best + one.vendorCost)
  assert(hood.diff == 0 and hood.points == 1 and math.abs(hood.perPoint - expected) < 1e-6, "hood cost per point")
  local band = byID[8762]
  assert(band.diff == 2 and math.abs(band.points - 0.25) < 1e-9, "green headband: 0.25 points")
  assert(ns.Leveling.Skill("Tailoring").level == 120, "skill level saved")
  ns.db.bestMode = "level"; ns.Best.Refresh()
  rows = ns.Best.Rows()
  for i = 2, #rows do
    if rows[i - 1].perPoint and rows[i].perPoint then assert(rows[i - 1].perPoint <= rows[i].perPoint, "cheapest first") end
  end
  rawget(TradewiseBest.rows[1], "scripts").OnEnter(TradewiseBest.rows[1])
  ns.db.bestMode = "bags"; ns.Best.Refresh()
  rawget(TradewiseBest.rows[1], "scripts").OnEnter(TradewiseBest.rows[1])
  ns.Best.Toggle(false)
end

-- Start page: ? shows it, the back button returns to the recipe
do
  local panel = ns.UI.panel
  rawget(panel.help, "scripts").OnClick(panel.help)
  assert(panel.home.shown and not panel.verdictBox.shown, "? opens the start page")
  local st = ns.UI.HomeStatus()
  assert(#st == 3 and st[2][2]:find("recipes learned in 2 professions"), "recipe step shows learned recipes: " .. st[2][2])
  assert(st[2][4] == "done", "a finished step is marked done")
  for _, x in ipairs(st) do assert(({ done = 1, todo = 1, blocked = 1, optional = 1 })[x[4]], "every step has a state") end
  assert(panel.home.done.text:find("of 3 done", 1, true), "the start page counts finished steps: " .. tostring(panel.home.done.text))
  -- an item with no price is named, and with the auction house open there's a button to search it
  local saved = ahPrices[7050]; ahPrices[7050] = nil
  local oldSell = items[7050][3]; items[7050][3] = 0
  st = ns.UI.HomeStatus()
  assert(st[1][4] == "todo" and st[1][3]:find("Silk Headband", 1, true), "the missing price is named: " .. st[1][3])
  local isOpen = ns.Bridge.IsAuctionHouseOpen
  ns.Bridge.IsAuctionHouseOpen = function() return true end
  st = ns.UI.HomeStatus()
  assert(st[1][5] and st[1][5][1] == "Search it", "AH open: a Search it button")
  st[1][5][2]()
  assert(Auctionator.searched and Auctionator.searched[1] == "Silk Headband", "Search it searches the item with no price")
  ns.Bridge.IsAuctionHouseOpen = isOpen
  ahPrices[7050], items[7050][3] = saved, oldSell
  rawget(panel.help, "scripts").OnEnter(panel.help)
  rawget(panel.home.buttons[3], "scripts").OnClick(panel.home.buttons[3])
  assert(ns.Best.IsShown() and ns.db.bestMode == "level", "start page opens the leveling view")
  ns.Best.Toggle(false); ns.db.bestMode = nil
  rawget(panel.home.back, "scripts").OnClick(panel.home.back)
  assert(not panel.home.shown and panel.verdictBox.shown, "back to the recipe")
  -- compact panel
  do
    local fullH = panel.height
    rawget(panel.compactBtn, "scripts").OnClick(panel.compactBtn)
    assert(ns.db.compact and not panel.verdictBox.shown and not panel.bars[1].label.shown, "compact hides the verdict box and bars")
    assert(panel.sub.text:find("CRAFT") or panel.sub.text:find("SELL") or panel.sub.text:find("PRICE"), "verdict under the title: " .. panel.sub.text)
    assert(panel.sub.text:find("can make"), panel.sub.text)
    assert(panel.foot.text == "", "no notes in compact")
    io.stderr:write("  compact sub: " .. panel.sub.text .. "\n")
    rawget(panel.compactBtn, "scripts").OnClick(panel.compactBtn)
    assert(not ns.db.compact and panel.verdictBox.shown, "and back")
    ns.Options.Set("uiScale", 120)
    print("compact panel passed")
    ns.Options.Set("uiScale", 100)
  end
  -- ElvUI look
  do
    local U = ns.UI
    assert(U.themeName == "classic", "no ElvUI: Tradewise's own look")
    local handled = {}
    ElvUI = { { GetModule = function(_, m) return m == "Skins" and {
      HandleEditBox = function(_, w) handled[#handled + 1] = "edit" end,
      HandleCloseButton = function(_, w) handled[#handled + 1] = "close" end } or nil end } }
    U.themeName = nil
    assert(U.Theme().flat and U.themeName == "elvui", "ElvUI loaded: its look")
    local fr = widget(); local templ
    fr.SetTemplate = function(_, t) templ = t end
    U.SkinFrame(fr); U.SkinWidget("edit", widget()); U.SkinWidget("close", widget())
    assert(templ == "Transparent" and handled[1] == "edit" and handled[2] == "close", "ElvUI skins the frame and widgets")
    ns.db.elvuiLook = false; U.themeName = nil
    assert(not U.Theme().flat, "option off: Tradewise's own look")
    ns.db.elvuiLook = nil; ElvUI = nil; U.themeName = nil; U.Theme()
    print("elvui look passed")
  end
  rawget(panel.queueBtn, "scripts").OnClick(panel.queueBtn)
  assert(ns.Queue.Count(ns.UI.state.recipeID) > 0, "panel Queue button queues the crafts shown")
  ns.Queue.Clear()
  SlashCmdList.TRADEWISE("queue"); assert(ns.Best.IsShown() and ns.db.bestMode == "queue", "/tw queue")
  SlashCmdList.TRADEWISE("level"); assert(ns.db.bestMode == "level", "/tw level")
  ns.Best.Toggle(false); ns.db.bestMode = nil
  SlashCmdList.TRADEWISE("start"); assert(panel.home.shown, "/tw start shows the start page")
  ns.UI.ShowRecipe(8786); assert(not panel.home.shown, "picking a recipe leaves the start page")
end
-- Docking beside the profession window clears its side tabs
do
  local function box(l, r, t, children)
    return { IsShown = function() return true end, GetLeft = function() return l end, GetRight = function() return r end,
      GetTop = function() return t end, GetEffectiveScale = function() return 1 end,
      GetChildren = function() return unpack(children or {}) end }
  end
  local tab = box(700, 733, 500)            -- side tab hanging 33px past the edge
  local bigWin = box(705, 1200, 500)        -- a whole window docked beside it: ignored
  ProfessionsFrame = box(100, 700, 600, { box(120, 690, 580, { tab }), bigWin })
  local panel = ns.UI.panel
  panel.GetEffectiveScale = function() return 1 end
  ns.UI.ShowRecipe(8786)
  local pt = panel.points[1]
  assert(pt[2] == ProfessionsFrame and pt[4] == 37 and pt[5] == 0, "panel should sit 4px past the tabs, got x=" .. tostring(pt[4]))
  -- dragging it while docked remembers the spot relative to the profession window
  panel.GetLeft = function() return 760 end; panel.GetTop = function() return 590 end
  panel.StopMovingOrSizing = function() end
  rawget(panel, "scripts").OnDragStart(panel); rawget(panel, "scripts").OnDragStop(panel)
  assert(ns.db.profOffset.x == 60 and ns.db.profOffset.y == -10 and not panel.undocked, "drag offset not kept")
  ns.UI.ShowRecipe(8786); pt = panel.points[1]
  assert(pt[4] == 60 and pt[5] == -10, "saved spot not reused")
  SlashCmdList.TRADEWISE("resetpos"); assert(ns.db.profOffset == nil)
  ProfessionsFrame = nil
  panel.GetEffectiveScale, panel.GetLeft, panel.GetTop = nil, nil, nil
end
-- Chart window
ns.UI.ShowRecipe(8786)
ns.Chart.Toggle(true)
assert(ns.Chart.IsShown() and ns.db.chartShown, "chart opens")
do -- opens on the Margin tab
  local shown; TradewiseChart.title.SetText = function(_, t) shown = t end
  ns.UI.ShowRecipe(3865); ns.Chart.Refresh()
  assert(shown == "Crafting margin", "chart should open on Margin, showed " .. tostring(shown))
  ns.UI.ShowRecipe(8786); ns.Chart.Refresh()
  assert(shown == "Crafting margin", "new recipe should open on Margin, showed " .. tostring(shown))
end
for _, mode in ipairs({ "candles", "line" }) do
  for _, range in ipairs({ 7, 21, 90 }) do
    ns.db.chartMode, ns.db.chartRange = mode, range
    for i = 1, 4 do rawget(TradewiseChart.tabs[i], "scripts").OnClick(); ns.Chart.Refresh() end
  end
end
ns.UI.ShowRecipe(7418) -- enchant: nothing to chart
ns.UI.ShowRecipe(8786)
ns.Chart.Toggle(false)
assert(not ns.db.chartShown)
-- In-game options
assert(Settings.registered and Settings.registered.name == "Tradewise", "options category registered")
local gob = proxies.TRADEWISE_GOBLIN
assert(gob and gob.get() == false, "goblin starts off")
gob.set(true); assert(ns.db.cut == 0.15, "goblin option sets 15% cut")
gob.set(false); assert(ns.db.cut == 0.05)
proxies.TRADEWISE_CHAINDEPTH.set(1)
assert(ns.db.chainDepth == 1)
local direct = ns.Recipes.BestUses(4306)
for _, u in ipairs(direct) do assert(not (u.via and #u.via > 0), "depth 1 means no chains") end
proxies.TRADEWISE_CHAINDEPTH.set(9); assert(ns.db.chainDepth == 4, "clamped to max")
proxies.TRADEWISE_CHAINDEPTH.set(3)
proxies.TRADEWISE_TOOLTIPUSES.set(1)
lines = {}; GameTooltip = tip; tip.__cosItem = nil
TooltipDataProcessor.fn(tip, { id = 4306 })
assert(table.concat(lines, "\n"):find("more recipes"), "1 use shown, rest summarised")
proxies.TRADEWISE_TOOLTIPUSES.set(5)
proxies.TRADEWISE_TRENDTOOLTIPS.set(false)
lines = {}; tip.__cosItem = nil
TooltipDataProcessor.fn(tip, { id = 4305 })
assert(not table.concat(lines, "\n"):find("price trend"), "trend lines can be turned off")
proxies.TRADEWISE_TRENDTOOLTIPS.set(true)
SlashCmdList.TRADEWISE("options"); assert(opened == 77, "/tw options opens the page")
Tradewise_OnAddonCompartmentClick("Tradewise", { buttonName = "RightButton" })
-- Fallback panel when the settings list API is missing
local saved = Settings; Settings = { RegisterCanvasLayoutCategory = function(p, n) return { panel = p, GetID = function() return 88 end } end,
  RegisterAddOnCategory = function(c) saved.fallback = c end, OpenToCategory = function(id) opened = id end }
ns.Options.category = nil; ns.Options.Register()
assert(saved.fallback and saved.fallback.panel, "fallback panel registered: " .. tostring(ns.optionsError))
saved.fallback.panel.Sync()
ns.Options.Open(); assert(opened == 88)
Settings = saved
printed = {}
SlashCmdList.TRADEWISE("debug")
fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
io.stderr:write(table.concat(printed, "\n"), "\n")
assert(table.concat(printed, "\n"):find("PLAYERREAGENTBANKSLOTS_CHANGED"), "debug should list rejected events")
printed = {}
-- Opening and closing with the profession window and auction house
do
  local UI, panel = ns.UI, ns.UI.panel
  local function hide() panel:Hide(); rawget(panel, "scripts").OnHide(panel) end
  local profOpen = true
  ProfessionsFrame = { IsShown = function() return profOpen end }
  AuctionHouseFrame = widget()
  ns.db.showAtProf, ns.db.showAtAH = true, true
  hide()
  ns.db.showAtProf = true
  fire("TRADE_SKILL_SHOW")
  assert(panel:IsShown(), "panel should open with the profession window")
  assert(not ns.Best.IsShown(), "beside the profession window the list starts folded")
  profOpen = false; fire("TRADE_SKILL_CLOSE")
  assert(not panel:IsShown(), "panel should close with the profession window")
  assert(ns.db.showAtProf == true, "closing with the window must not turn auto-open off")
  profOpen = true; fire("TRADE_SKILL_SHOW")
  assert(panel:IsShown(), "panel should open again next time")
  hide() -- you close it with X while the profession window is open
  assert(ns.db.showAtProf == false, "closing it by hand should stop auto-open")
  fire("TRADE_SKILL_SHOW")
  EventRegistry["ProfessionsRecipeListMixin.Event.OnRecipeSelected"](nil, { recipeID = 7418 })
  assert(not panel:IsShown(), "should stay closed after you closed it")
  assert(UI.state.recipeID == 7418, "still follows the selected recipe while hidden")
  SlashCmdList.TRADEWISE("") -- open by hand
  assert(panel:IsShown() and ns.db.showAtProf == true, "opening by hand turns auto-open back on")
  profOpen = false; fire("TRADE_SKILL_CLOSE")
  -- auction house
  AuctionHouseFrame:Show(); ns.Fire("AUCTION_HOUSE_CHANGED")
  assert(panel:IsShown(), "panel should open with the auction house")
  hide()
  assert(ns.db.showAtAH == false and ns.db.showAtProf == true, "only the open window is remembered")
  AuctionHouseFrame:Hide(); ns.Fire("AUCTION_HOUSE_CHANGED")
  AuctionHouseFrame:Show(); ns.Fire("AUCTION_HOUSE_CHANGED")
  assert(not panel:IsShown(), "AH: stays closed after you closed it")
  ns.Options.Set("showAtAH", true)
  AuctionHouseFrame:Hide(); ns.Fire("AUCTION_HOUSE_CHANGED")
  AuctionHouseFrame:Show(); ns.Fire("AUCTION_HOUSE_CHANGED")
  assert(panel:IsShown(), "AH: option turns it back on")
  assert(UI.Context() == "ah" and ns.Best.IsShown(), "at the auction house the list starts unfolded")
  -- both open: closing the AH keeps it open for the profession window
  profOpen = true
  AuctionHouseFrame:Hide(); ns.Fire("AUCTION_HOUSE_CHANGED")
  assert(panel:IsShown(), "still open for the profession window")
  assert(UI.Context() == "prof" and not ns.Best.IsShown(), "back beside the profession window, the list folds again")
  profOpen = false; fire("TRADE_SKILL_CLOSE")
  assert(not panel:IsShown(), "closed with the last window")
  -- The order that misplaced it: at the auction house, drag the window away, then open the
  -- profession window (which shows a frame after its event). It must dock beside the
  -- profession window with the list folded, not float on top of it with the list unfolded.
  AuctionHouseFrame:Show(); ns.Fire("AUCTION_HOUSE_CHANGED")
  assert(panel:IsShown() and UI.Context() == "ah" and ns.Best.IsShown(), "AH: open, list unfolded")
  rawget(panel, "scripts").OnDragStart(panel); rawget(panel, "scripts").OnDragStop(panel)
  assert(panel.undocked and UI.Context() == "free", "dragged away from the auction house")
  local queued, after = {}, C_Timer.After
  C_Timer.After = function(_, fn) table.insert(queued, fn) end
  fire("TRADE_SKILL_SHOW") -- the window isn't shown yet at its event
  profOpen = true
  local i = 1
  while queued[i] do queued[i](); i = i + 1 end
  C_Timer.After = after
  assert(not panel.undocked and UI.Context() == "prof", "docks beside the profession window it opened")
  assert(not ns.Best.IsShown(), "and folds the list there")
  assert(panel.points[1][2] == ProfessionsFrame, "anchored to the profession window")
  -- closing the profession window with the AH still open docks back at the AH
  profOpen = false; fire("TRADE_SKILL_CLOSE")
  assert(panel:IsShown() and UI.Context() == "ah" and ns.Best.IsShown(), "back at the AH, list unfolded")
  AuctionHouseFrame:Hide(); ns.Fire("AUCTION_HOUSE_CHANGED")
  assert(not panel:IsShown(), "closed with the auction house")
  -- Colin's next report: profession window open, then the TW tab, with leftovers from
  -- earlier sessions (list unfolded there, a drag elsewhere, an offset over the window).
  -- It must open beside the profession window, folded, not over it.
  ns.db.listOpen = { prof = true, free = true }
  ns.db.profOffset = { x = -500, y = -40 }
  profOpen = true; fire("TRADE_SKILL_SHOW")
  if panel:IsShown() then hide() end
  panel.undocked = true
  UI.Toggle() -- the profession window tab
  assert(panel:IsShown() and UI.Context() == "prof", "opens docked beside the profession window")
  assert(not ns.Best.IsShown(), "with the list folded, even if it was unfolded there before")
  local pt = panel.points[1]
  assert(pt[2] == ProfessionsFrame and pt[3] == "TOPRIGHT" and pt[4] >= 4 and pt[5] == -40,
    "beside it, never over it (x " .. tostring(pt[4]) .. ")")
  ns.Best.Toggle(true)
  assert(ns.db.listOpen.prof == true and UI.ListOpenFor("prof") == false, "unfolding there isn't remembered")
  ns.Best.Toggle(false)
  ns.db.profOffset = nil
  profOpen = false; fire("TRADE_SKILL_CLOSE")
  ProfessionsFrame = nil
  -- minimap button
  local b = _G.TradewiseMinimapButton
  assert(b and b:IsShown(), "minimap button should exist and show")
  rawget(b, "scripts").OnClick(b, "LeftButton")
  assert(panel:IsShown(), "minimap click opens the panel")
  rawget(b, "scripts").OnClick(b, "LeftButton")
  assert(not panel:IsShown(), "second click closes it")
  SlashCmdList.TRADEWISE("minimap")
  assert(not b:IsShown() and ns.db.minimap.hide, "/tw minimap hides the button")
  ns.Options.Set("minimapButton", true)
  assert(b:IsShown(), "option shows it again")
  -- square minimaps (ElvUI's default): the button sits on the edge, out at the corner, not inside
  local O = ns.Options
  local x, y = O.MinimapOffset(45, 140, 140, "ROUND")
  assert(math.abs(x - 75 * math.cos(math.rad(45))) < 0.01 and math.abs(y - x) < 0.01, "round: on the circle")
  x, y = O.MinimapOffset(45, 140, 140, "SQUARE")
  local corner = (math.sqrt(2 * 75 * 75) - 10) * math.cos(math.rad(45)) -- LibDBIcon's corner spot
  assert(math.abs(x - corner) < 0.01 and math.abs(y - corner) < 0.01 and x > 75 * math.cos(math.rad(45)) + 10,
    "square: out in the corner, got " .. x .. ", " .. y)
  x, y = O.MinimapOffset(0, 140, 140, "SQUARE")
  assert(math.abs(x - 75) < 0.01 and math.abs(y) < 0.01, "square: middle of the right edge")
  x, y = O.MinimapOffset(225, 140, 140, "CORNER-TOPRIGHT") -- bottom-left quarter is square there
  assert(math.abs(x + corner) < 0.01 and math.abs(y + corner) < 0.01, "corner shapes use the square rule off the round corner")
  x = O.MinimapOffset(45, 140, 140, "CORNER-TOPRIGHT")
  assert(math.abs(x - 75 * math.cos(math.rad(45))) < 0.01, "the round corner stays round")
  assert(O.MinimapOffset(45, 140, 140, "UNKNOWN") == O.MinimapOffset(45, 140, 140, "ROUND"), "unknown shapes count as round")
  GetMinimapShape = function() return "SQUARE" end
  ns.db.minimap.angle = 45; ns.Options.Set("minimapButton", true)
  b.points = {}; rawget(b, "scripts").OnDragStop(b) -- no-op, then re-place through the public path
  GetCursorPosition = function() return 1000, 1000 end
  Minimap.GetCenter = function() return 0, 0 end
  Minimap.GetEffectiveScale = function() return 1 end
  rawget(b, "scripts").OnDragStart(b); rawget(b, "scripts").OnUpdate(b)
  local p = b.points[#b.points]
  assert(p and math.abs(p[4] - corner) < 0.01 and math.abs(p[5] - corner) < 0.01, "dragging on a square minimap follows its edge")
  GetMinimapShape, GetCursorPosition, Minimap.GetCenter, Minimap.GetEffectiveScale = nil, nil, nil, nil
end
-- Tab on the profession window
do
  local panel = ns.UI.panel
  local pf = widget(); pf.shown = true
  pf.GetRight = function() return 700 end; pf.GetTop = function() return 600 end
  pf.GetLeft = function() return 100 end; pf.GetEffectiveScale = function() return 1 end
  local panel_ = ns.UI.panel; panel_.GetEffectiveScale = function() return 1 end
  local side = widget(); side.shown = true
  side.GetRight = function() return 735 end; side.GetLeft = function() return 703 end; side.GetBottom = function() return 480 end; side.GetTop = function() return 552 end; side.GetEffectiveScale = function() return 1 end
  pf.GetChildren = function() return side end
  pf.GetFrameLevel = function() return 5 end
  local relaid = 0
  pf.RefreshRightTabs = function() relaid = relaid + 1 end
  ProfessionsFrame = pf
  ns.db.showAtProf = false
  -- ElvUI moves the side tabs after the window has opened: the tab moves out of their way
  side.shown = false
  fire("TRADE_SKILL_SHOW")
  local b = _G.TradewiseProfTab
  side.shown = true
  pf:RefreshRightTabs()
  assert(relaid == 1, "the window's own RefreshRightTabs still runs")
  assert(b and b:IsShown(), "profession tab should show")
  assert(b:GetFrameLevel() == 15, "tab sits above the window's side tabs")
  local pt = b.points[1]
  assert(pt[2] == pf and pt[4] == 3 and pt[5] == 480 - 600 - 17, "tab should sit under the side tab, got " .. tostring(pt[4]) .. "," .. tostring(pt[5]))
  -- another addon's tab that moved under ours doesn't push ours down (they used to
  -- leapfrog each other further down every time the window opened)
  side.GetTop = function() return 440 end; side.GetBottom = function() return 408 end
  for _ = 1, 3 do ns.UI.ProfTab() end
  pt = b.points[1]
  assert(pt[4] == 0 and pt[5] == -48, "tab stays in the top slot, got " .. tostring(pt[5]))
  pf.GetBottom = function() return 300 end
  side.GetTop = function() return 552 end; side.GetBottom = function() return 320 end
  ns.UI.ProfTab()
  assert(b.points[1][5] == -48, "never placed below the window")
  pf.GetBottom = nil
  assert(not panel:IsShown(), "panel stays closed")
  rawget(b, "scripts").OnClick(b)
  assert(panel:IsShown(), "tab opens the panel")
  rawget(b, "scripts").OnClick(b)
  assert(not panel:IsShown(), "tab closes the panel")
  ns.Options.Set("profTab", false)
  assert(not b:IsShown(), "option hides the tab")
  ns.Options.Set("profTab", true)
  ns.db.showAtProf = true
  ProfessionsFrame = nil
end
-- "-" buttons in the Best crafts window
do
  ns.Queue.Clear()
  ns.Queue.Add(8786, 7)
  ns.Best.SetMode("queue"); ns.Best.Toggle(true); ns.Best.Refresh()
  local row
  for _, f in ipairs(frames) do if rawget(f, "qmbtn") and f.recipeID == 8786 and f:IsShown() then row = f end end
  assert(row and row.qmbtn:IsShown(), "minus button shows for a queued recipe")
  rawget(row.qmbtn, "scripts").OnClick(row.qmbtn, "LeftButton")
  assert(ns.Queue.Count(8786) == 6, "minus takes one off")
  rawget(row.qmbtn, "scripts").OnClick(row.qmbtn, "RightButton")
  assert(ns.Queue.Count(8786) == 0, "right-click on minus clears it")
  ns.Queue.SetTarget(8786, 4)
  rawget(row.tmbtn, "scripts").OnClick(row.tmbtn, "LeftButton")
  assert(ns.Queue.Target(8786) == 3, "minus lowers keep stocked")
  rawget(row.tmbtn, "scripts").OnClick(row.tmbtn, "RightButton")
  assert(ns.Queue.Target(8786) == nil, "right-click turns keep stocked off")
  ns.Best.Toggle(false)
end
-- "Used by" professions on reagents
do
  local used = ns.Tooltip.UsedBy(4306) -- Silk Cloth
  local names = {}
  for _, p in ipairs(used) do names[#names + 1] = p.name end
  assert(table.concat(names, ",") == "Engineering,First Aid,Tailoring", "silk cloth used by: " .. table.concat(names, ","))
  assert(ns.Tooltip.UsedBy(7048) == nil, "a hood is no reagent")
  ns.CharTable("skill")["Tailoring"] = { level = 150, max = 225 }
  local lines = {}
  local tip = { AddLine = function(_, t) lines[#lines + 1] = t end }
  ns.Tooltip.AddUsedByLine(tip, 4306)
  assert(lines[2]:find("Used by:") and lines[2]:find("|cff40bf40Tailoring"), "your profession should be green: " .. tostring(lines[2]))
  io.stderr:write("  " .. lines[2] .. "\n")
end
-- Bag markers
do
  local bf = widget(); bf.shown = true
  local function btn(slot) local b = widget(); b.shown = true; b.GetBagID = function() return 0 end; b.GetID = function() return slot end; return b end
  local b1, b2 = btn(1), btn(2)
  bf.EnumerateValidItems = function() local t = { b1, b2 }; local i = 0; return function() i = i + 1; if t[i] then return i, t[i] end end end
  ContainerFrame1 = bf
  local oldInfo = C_Container.GetContainerItemInfo
  C_Container.GetContainerItemInfo = function(bag, slot)
    if bag == 0 then return ({ { itemID = 4306 }, { itemID = 7048 } })[slot] end
    return oldInfo(bag, slot)
  end
  ns.CharTable("skill")["Tailoring"] = { level = 150, max = 225 }
  ns.Tooltip.UpdateBagMarks()
  assert(b1.cosMark and b1.cosMark.icon:IsShown(), "silk cloth should be marked for a tailor")
  assert(not b2.cosMark, "a hood is no reagent")
  ns.Options.Set("bagMarks", false)
  assert(not b1.cosMark.icon:IsShown(), "option turns marks off")
  ns.Options.Set("bagMarks", true)
  -- craft / sell / vendor style
  local T = ns.Tooltip
  assert(T.Verdict(4306) == "craft", "silk cloth: craft it (can make hoods)")
  ns.db.overrides[7050] = 300 -- a vendor pays 300 for a headband; the AH 285 after the cut
  T.ClearVerdicts()
  assert(T.Verdict(7050) == "vendor", "headband: vendor it, got " .. tostring(T.Verdict(7050)))
  local vlines = {}
  local vtip = { AddLine = function() end, AddDoubleLine = function(_, a, b) vlines[#vlines + 1] = a .. " " .. b end }
  assert(T.AddVendorLine(vtip, 7050) and vlines[1]:find("Sell to a vendor 3s each"), tostring(vlines[1]))
  ns.db.overrides[7050] = 5000
  T.ClearVerdicts()
  assert(T.Verdict(7050) ~= "vendor", "AH pays more: no vendor marker")
  assert(not T.AddVendorLine(vtip, 7050), "and no vendor line")
  ns.db.overrides[7050] = nil
  ns.Options.Set("bagVerdict", true)
  local _, vicon = T.Verdict(4306)
  assert(b1.cosMark.icon:IsShown() and vicon == "Interface\\Icons\\Trade_Tailoring", "craft marker: " .. tostring(vicon))
  assert(not b1.cosMark.glow:IsShown(), "no glow in this style")
  ns.Options.Set("bagVerdict", false)
  assert(b1.cosMark.glow:IsShown(), "glow back with the reagent style")
  print("craft/sell/vendor markers passed")
  C_Container.GetContainerItemInfo = oldInfo
  ContainerFrame1 = nil
end
-- Bag addons
do
  ns.CharTable("skill")["Tailoring"] = { level = 150, max = 225 }
  local function btn() local b = widget(); b.shown = true; return b end
  -- Baganator
  local widgetSpec, verdictSpec
  Baganator = { API = { RegisterCornerWidget = function(label, id, onUpdate, onInit, pos, fast)
      local spec = { onUpdate = onUpdate, onInit = onInit, pos = pos }
      if id == "tradewise_verdict" then verdictSpec = spec else widgetSpec = spec end
    end,
    RequestItemButtonsRefresh = function() end } }
  -- BetterBags (AceAddon) and AdiBags (AceEvent)
  local bbHandlers, adiHandler = {}, nil
  local bbEvents = { RegisterMessage = function(_, ev, fn) bbHandlers[ev] = fn end }
  local addons = { BetterBags = { GetModule = function(_, name) return name == "Events" and bbEvents or nil end }, AdiBags = {} }
  local libs = {
    ["AceAddon-3.0"] = { GetAddon = function(_, name) return addons[name] end },
    ["AceEvent-3.0"] = { Embed = function(_, t) t.RegisterMessage = function(_, ev, fn) adiHandler = fn end end },
  }
  LibStub = function(name) return libs[name] end
  -- Bagnon
  -- Item.Update, and ContainerItem.Update calling it through Poncho's Super (looked up at call time)
  BagBrother = { Item = { Update = function(self, info) self.info = info or self.info end } }
  BagBrother.ContainerItem = { Update = function(self, ...) BagBrother.Item.Update(self, ...); self.cooldownDone = true end }
  -- ArkInventory
  ArkInventory = { Frame_Item_Update_Overlays = function() end, Frame_Item_GetDB = function(f) return { h = f.link } end }
  C_Item.GetItemInfoInstant = function(link) return tonumber(link:match("item:(%d+)")) end
  -- ElvUI and Tukui
  local elvBags = { UpdateSlot = function() end }
  ElvUI = { { GetModule = function(_, name) return name == "Bags" and elvBags or nil end } }
  local tukBags = { SlotUpdate = function() end }
  Tukui = { { Inventory = { Bags = tukBags } } }
  local oldInfo = C_Container.GetContainerItemInfo
  C_Container.GetContainerItemInfo = function(bag, slot) if bag == 5 then return { itemID = 4306 } end return oldInfo(bag, slot) end

  ns.Tooltip.HookBagAddons()
  for _, k in ipairs({ "Baganator", "BetterBags", "Bagnon", "AdiBags", "ArkInventory", "ElvUI", "Tukui" }) do
    assert(ns.Tooltip.BagHooks[k], k .. " should be hooked")
  end
  -- Baganator corner widget. Baganator hides every widget before a redraw, calls onUpdate
  -- only for slots with an item, and shows the widget when it returns true. The glow must
  -- belong to the widget, so hiding the widget (empty slot, widget turned off) hides it too.
  local ib = btn()
  local realCreateFrame = CreateFrame
  CreateFrame = function(...)
    local f = realCreateFrame(...)
    f.CreateTexture = function(self) local t = widget(); t.owner = self; return t end
    return f
  end
  local w = widgetSpec.onInit(ib)
  CreateFrame = realCreateFrame
  assert(w.icon and w.glow and w.glow.owner == w, "Baganator: the glow belongs to the corner widget")
  assert(not ib.cosMark, "Baganator: nothing drawn on the item button itself")
  -- the craft / sell / vendor widget only shows with that option on
  local vw = verdictSpec.onInit(btn())
  assert(not verdictSpec.onUpdate(vw, { itemID = 4306 }), "verdict widget off by default")
  ns.db.bagVerdict = true
  assert(verdictSpec.onUpdate(vw, { itemID = 4306 }), "verdict widget: craft silk cloth")
  assert(not widgetSpec.onUpdate(w, { itemID = 4306 }), "profession widget steps aside")
  ns.db.bagVerdict = false
  local function baganatorDraw(details)
    w:Hide()
    if details.itemID and widgetSpec.onUpdate(w, details) then w:Show() end
  end
  baganatorDraw({ itemID = 4306 })
  assert(w:IsShown(), "Baganator: silk marked")
  baganatorDraw({ itemID = 7048 })
  assert(not w:IsShown(), "Baganator: hood not marked")
  baganatorDraw({ itemID = 4306 }); baganatorDraw({})
  assert(not w:IsShown(), "Baganator: an emptied slot loses its mark (glow included)")
  assert(widgetSpec.pos.corner == "top_left" and widgetSpec.pos.priority == 1, "Baganator: {corner, priority} default position")
  -- BetterBags
  local deco = btn()
  bbHandlers["item/Updated"](nil, { GetItemData = function() return { itemInfo = { itemID = 4306 } } end }, deco)
  assert(deco.cosMark and deco.cosMark.icon:IsShown(), "BetterBags: silk marked")
  bbHandlers["item/Updated"](nil, { isFreeSlot = true, GetItemData = function() return {} end }, deco)
  assert(not deco.cosMark.icon:IsShown(), "BetterBags: empty slot unmarked")
  bbHandlers["item/Updated"](nil, { GetItemData = function() return { itemInfo = { itemID = 4306 } } end }, deco)
  bbHandlers["item/Clearing"](nil, {}, deco)
  assert(not deco.cosMark.icon:IsShown(), "BetterBags: a button returned to the pool is unmarked")
  -- Bagnon
  local bn = btn(); bn.info = { itemID = 4306 }
  BagBrother.Item.Update(bn)
  assert(bn.cosMark and bn.cosMark.icon:IsShown(), "Bagnon: silk marked")
  local bc = btn()
  BagBrother.ContainerItem.Update(bc, { itemID = 4306 })
  assert(bc.cosMark and bc.cosMark.icon:IsShown(), "Bagnon: bag slots (ContainerItem) marked through Item.Update")
  BagBrother.ContainerItem.Update(bc, {})
  assert(not bc.cosMark.icon:IsShown(), "Bagnon: emptied slot unmarked")
  -- AdiBags
  local ad = btn(); ad.itemId = 4306
  adiHandler("AdiBags_UpdateButton", ad)
  assert(ad.cosMark and ad.cosMark.icon:IsShown(), "AdiBags: silk marked")
  -- ArkInventory
  local ark = btn(); ark.link = "|Hitem:4306::|h[Silk Cloth]|h"
  ArkInventory.Frame_Item_Update_Overlays(ark)
  assert(ark.cosMark and ark.cosMark.icon:IsShown(), "ArkInventory: silk marked")
  -- ElvUI
  local es = btn(); es.itemID = 4306
  elvBags.UpdateSlot(elvBags, { Bags = { [0] = { [3] = es } } }, 0, 3)
  assert(es.cosMark and es.cosMark.icon:IsShown(), "ElvUI: silk marked")
  -- Tukui
  local tb = btn(); tb.GetID = function() return 2 end
  tukBags.SlotUpdate(tukBags, 5, tb)
  assert(tb.cosMark and tb.cosMark.icon:IsShown(), "Tukui: silk marked")
  -- the option turns every mark off, and back on
  ns.Options.Set("bagMarks", false)
  assert(not bn.cosMark.icon:IsShown() and not es.cosMark.icon:IsShown(), "option clears marks everywhere")
  ns.Options.Set("bagMarks", true)
  assert(bn.cosMark.icon:IsShown(), "option brings marks back")
  -- /tw debug names what got hooked, and a bag addon that loaded but couldn't be hooked
  C_AddOns.IsAddOnLoaded = function(name) return name == "Baganator" or name == "Bagnon" end
  local status = ns.Tooltip.BagStatus()
  assert(status:find("Baganator hooked") and status:find("ElvUI bags hooked"), status)
  ns.Tooltip.BagHooks.Bagnon = nil
  assert(ns.Tooltip.BagStatus():find("Bagnon loaded but NOT hooked"), ns.Tooltip.BagStatus())
  ns.Tooltip.BagHooks.Bagnon = true
  C_AddOns.IsAddOnLoaded = nil
  C_Container.GetContainerItemInfo = oldInfo
  Baganator, BagBrother, ArkInventory, ElvUI, Tukui, LibStub = nil, nil, nil, nil, nil, nil
end
-- Recipe professions from the game data, and the Leveling profession filter
do
  assert(ns.Recipes.ProfessionOf(8786) == "Tailoring", "Azure Silk Hood is Tailoring")
  assert(ns.Recipes.ProfessionOf(2963) == "Tailoring", "Bolt of Linen Cloth is Tailoring")
  assert(ns.Recipes.ProfessionOf(1) == nil)
  local r = ns.db.recipes[8786]; local saved = r.profession; r.profession = nil
  local found
  for _, e in ipairs(ns.Leveling.Rows()) do if e.recipeID == 8786 then found = e end end
  assert(found and found.profession == "Tailoring", "an untagged recipe gets its profession from the game data")
  r.profession = saved
  ns.Best.SetMode("level"); ns.Best.Toggle(true)
  ns.db.bestProf = "Tailoring"; ns.Best.Refresh()
  local rows = ns.Best.Rows()
  for _, e in ipairs(rows) do assert(e.profession == "Tailoring", "Leveling filtered to Tailoring, got " .. tostring(e.profession)) end
  -- the leveling guide: Azure Silk Hood is Wowhead's recipe for Tailoring 125-132
  ns.CharTable("skill")["Tailoring"] = { level = 128, max = 150 }
  ns.Best.Refresh()
  rows = ns.Best.Rows()
  assert(rows[1].recipeID == 8786 and rows[1].guide == "now", "guide recipe listed first, got " .. tostring(rows[1].recipeID))
  assert(rows[1].guideLeft == 4, "about 4 crafts left at 128, got " .. tostring(rows[1].guideLeft))
  local text, adv = ns.Best.GuideLine("Tailoring", { "Tailoring" })
  assert(text:find("Azure Silk Hood") and text:find("then Lesser Wizard's Robe"), text)
  ns.Best.GuideTooltip(TradewiseBest)
  ns.CharTable("skill")["Tailoring"] = { level = 133, max = 150 }
  text = ns.Best.GuideLine("Tailoring", { "Tailoring" })
  assert(text:find("Lesser Wizard's Robe") and text:find("learn it: Trainer"), text)
  assert(ns.Best.GuideLine(nil, { "Tailoring" }):find("Pick a profession"), "All: points to the chips")
  ns.CharTable("skill")["Tailoring"] = nil
  ns.db.bestProf = nil; ns.Best.Toggle(false)
  assert(SlashCmdList.TRADEWISE and SLASH_TRADEWISE1 == "/tw" and SLASH_TRADEWISE2 == nil, "only /tw")
end
-- Gathering meter: background tracking, a farming session, prices, the window
do
  local G = ns.Gather
  local clockT = 500
  GetTime = function() return clockT end
  local oldInstant = C_Item.GetItemInfoInstant
  local CLASS = { [2447] = { 7, 9 }, [2770] = { 7, 7 }, [6303] = { 7, 8 }, [4306] = { 7, 5 }, [2589] = { 7, 5 } }
  C_Item.GetItemInfoInstant = function(id)
    local c = CLASS[id] or { 4, 1 }
    return id, "", "", "", "", c[1], c[2]
  end
  items[2447] = { "Peacebloom", 1, 0 }; items[2770] = { "Copper Ore", 1, 0 }
  local function loot(id, n)
    fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:" .. id .. "::::|h[x]|h|r" .. (n and n > 1 and ("x" .. n) or "") .. ".")
  end
  ns.db.overrides[2447] = 100; ns.db.overrides[2770] = 400
  G.ClearCache()
  -- herb node with a cast: one node, meter pops up
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 2366)
  loot(2447, 3); loot(2447, 1)
  local today = G.Today()
  assert(today.nodes == 1 and today.items[2447] == 4, "herb node counted once, " .. today.nodes)
  assert(TradewiseGather and TradewiseGather:IsShown(), "meter shows when you gather")
  assert(ns.db.gatherSeen[2447], "gathered items get their prices logged")
  -- fishing: the catch comes during the channel; a raw fish is cooking meat
  fire("LOOT_CLOSED"); clockT = clockT + 10
  fire("UNIT_SPELLCAST_CHANNEL_START", "player", "cast-2", 7620)
  clockT = clockT + 12; loot(6303)
  assert(today.byProf.Fishing == 1 and today.items[6303] == 1, "fish counted as Fishing")
  -- disenchanting is not gathering
  fire("LOOT_CLOSED"); clockT = clockT + 10
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 13262)
  loot(2770, 2)
  assert(not today.items[2770], "disenchant loot ignored")
  -- ore with no cast seen still counts; mob cloth only with the option
  clockT = clockT + 20
  loot(2770, 2)
  assert(today.items[2770] == 2 and today.byProf.Mining == 1, "ore counted without a cast")
  loot(4306, 2)
  assert(not today.items[4306], "mob cloth ignored by default")
  ns.Options.Set("gatherMobMats", true); clockT = clockT + 20; loot(4306, 2)
  assert(today.items[4306] == 2, "mob cloth counted with the option")
  ns.Options.Set("gatherMobMats", false)
  -- value: overrides are "you" prices, after the auction cut
  local total = G.ValueOf(today)
  assert(total > 0, "today has a value")
  -- farming session
  SlashCmdList.TRADEWISE("farm")
  assert(G.Farm(), "/tw farm starts a session")
  assert(TradewiseGather.startBtn:GetText() == "Stop", "button says Stop while farming")
  now = now + 600; clockT = clockT + 600
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-4", 2575); loot(2770, 5)
  local farm = G.Farm()
  assert(farm.items[2770] == 5 and farm.nodes == 1, "farm counts the node")
  assert(today.items[2770] == 7, "background keeps counting too")
  -- Today / Farming tabs while farming
  assert(TradewiseGather.tabToday.shown and TradewiseGather.tabFarm.shown, "tabs show while farming")
  TradewiseGather.tabToday.scripts.OnClick()
  assert(select(2, G.Current()) == "today", "Today tab shows all gathering")
  TradewiseGather.tabFarm.scripts.OnClick()
  assert(select(2, G.Current()) == "farm", "Farming tab shows the session")
  -- minimized bar
  TradewiseGather.minBtn.scripts.OnClick()
  assert(TradewiseGatherMini:IsShown() and not TradewiseGather:IsShown(), "minimized")
  assert(TradewiseGatherMini.rate.text ~= "", "small bar shows gold per hour")
  assert(TradewiseGatherMini.dot.shown, "green dot while farming")
  G.Toggle(); assert(not G.IsShown(), "/tw gather hides the small bar")
  G.Toggle(); assert(TradewiseGatherMini:IsShown(), "and brings back the small one")
  TradewiseGatherMini.scripts.OnClick(TradewiseGatherMini, "LeftButton")
  assert(TradewiseGather:IsShown() and not TradewiseGatherMini:IsShown(), "click expands")
  SlashCmdList.TRADEWISE("farm pause")
  assert(farm.pausedAt, "paused")
  now = now + 600; clockT = clockT + 600
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-5", 2575); loot(2770, 5)
  assert(farm.items[2770] == 5, "paused sessions don't count")
  SlashCmdList.TRADEWISE("farm resume")
  now = now + 600
  assert(G.Elapsed(farm, now) == 1200, "elapsed skips the pause: " .. G.Elapsed(farm, now))
  SlashCmdList.TRADEWISE("farm stop")
  assert(not G.Farm() and G.Data().history[1] == farm and farm.value > 0, "stopped and saved")
  assert(printed[#printed]:find("farming done: 20m 00s"), printed[#printed])
  -- price basis switch
  ns.db.overrides[2447], ns.db.overrides[2770] = nil, nil
  ns.db.gatherPrice = "avg"; G.ClearCache()
  local p, src = G.PriceOf(4306)
  assert(p, "a price for silk")
  TradewiseGather.basis.scripts.OnClick()
  assert(ns.db.gatherPrice == "latest", "clicking the prices line switches to latest")
  TradewiseGather.basis.scripts.OnClick()
  G.HistoryTooltip(TradewiseGather.histBtn)
  -- closing it keeps it closed when you gather again this login
  SlashCmdList.TRADEWISE("gather")
  assert(not TradewiseGather:IsShown(), "/tw gather hides it")
  loot(2447)
  assert(not TradewiseGather:IsShown(), "stays closed after you closed it")
  -- logout pauses a running session
  G.Start(); fire("PLAYER_LOGOUT")
  assert(G.Farm().pausedAt, "logout pauses farming")
  G.Stop()
  C_Item.GetItemInfoInstant = oldInstant
end
-- The Coach in the profession window
do
  local G = ns.Guides
  local oldTS = C_TradeSkillUI
  local crafted
  local level = 128
  C_TradeSkillUI = setmetatable({
    GetBaseProfessionInfo = function() return { professionName = "Tailoring", skillLevel = level, maxSkillLevel = 150 } end,
    GetChildProfessionInfo = function() return nil end,
    GetRecipeInfo = function(id) return { recipeID = id, name = "Azure Silk Hood" } end,
    CraftRecipe = function(id, n) crafted = { id, n } end,
  }, { __index = oldTS })
  local pf = widget(); pf.shown = true
  ProfessionsFrame = pf
  G.Coach.Refresh()
  local bar = _G.TradewiseCoach
  assert(bar and bar:IsShown(), "coach bar shows under the profession window")
  assert(bar.main.text:find("Azure Silk Hood") and bar.main.text:find("132"), bar.main.text)
  assert(bar.sub.text:find("Lesser Wizard's Robe"), bar.sub.text)
  assert(bar.count.text == "3/7", "progress " .. tostring(bar.count.text))
  assert(bar.create.recipeID == 8786 and bar.create.n >= 1, "Create button set up")
  rawget(bar.create, "scripts").OnClick(bar.create)
  assert(crafted and crafted[1] == 8786, "Create crafts the guide recipe")
  -- skill-up toast
  level = 129; G.Coach.Refresh()
  assert(bar.toast.title.text == "Tailoring 129!", tostring(bar.toast.title.text))
  assert(bar.toast.sub.text:find("more Azure Silk Hood to 132"), bar.toast.sub.text)
  -- reaching the next step
  level = 132; G.Coach.Refresh()
  assert(bar.toast.sub.text:find("Next: Lesser Wizard's Robe"), bar.toast.sub.text)
  assert(bar.main.text:find("Learn"), "unknown next recipe: says to learn it")
  assert(not bar.create:IsShown(), "no Create for a recipe you don't know")
  -- badges on recipe buttons
  level = 128; G.Coach.Refresh()
  local btn = widget()
  G.BadgeButton(btn, { GetData = function() return { recipeInfo = { recipeID = 8786, name = "Azure Silk Hood" } } end })
  assert(btn.twGuide and btn.twGuide.text.text:find("GUIDE"), "GUIDE badge")
  local btn2 = widget()
  G.BadgeButton(btn2, { GetData = function() return { recipeInfo = { recipeID = 1, name = "Lesser Wizard's Robe" } } end })
  assert(btn2.twGuide and btn2.twGuide.text.text:find("NEXT"), "NEXT badge")
  local btn3 = widget()
  G.BadgeButton(btn3, { GetData = function() return { recipeInfo = { recipeID = 2, name = "Linen Belt" } } end })
  assert(not btn3.twGuide, "no badge off the guide")
  -- profit per craft on recipe buttons
  local T = ns.Tooltip
  local pt = T.ProfitText(8786)
  assert(pt and pt:find("^[+-]"), "profit text for the hood: " .. tostring(pt))
  T.ProfitButton(btn, { GetData = function() return { recipeInfo = { recipeID = 8786, name = "Azure Silk Hood" } } end }, true)
  assert(btn.twProfit and btn.twProfit:IsShown() and btn.twProfit.text == pt, "profit shown on the button")
  T.ProfitButton(btn3, { GetData = function() return { recipeInfo = { recipeID = 999999, name = "Unknown" } } end }, true)
  assert(not btn3.twProfit, "no profit for a recipe Tradewise doesn't know")
  ns.Options.Set("recipeProfit", false)
  T.ProfitButton(btn, { GetData = function() return { recipeInfo = { recipeID = 8786, name = "Azure Silk Hood" } } end })
  assert(not btn.twProfit:IsShown(), "option hides the profit")
  ns.Options.Set("recipeProfit", true)
  -- queue view: your queued crafts for this profession
  do
    local Q = ns.Queue
    Q.Clear(); Q.Add(8786, 2)
    G.Coach.Refresh()
    assert(bar.mode == "queue", "queued crafts show the queue view")
    assert(bar.main.text:find("Next: ") and bar.main.text:find("x2"), bar.main.text)
    assert(bar.count.text == "2", "crafts left: " .. tostring(bar.count.text))
    assert(bar.modeBtn:IsShown() and bar.modeBtn:GetText() == "Guide", "switch back to the guide")
    crafted = nil
    rawget(bar.create, "scripts").OnClick(bar.create)
    assert(crafted and crafted[1] == 8786, "Craft crafts the queued recipe")
    rawget(bar.modeBtn, "scripts").OnClick(bar.modeBtn)
    assert(bar.mode == "guide" and bar.modeBtn:GetText() == "Queue (1)", "switched to the guide")
    assert(bar.main.text:find("132"), bar.main.text)
    ns.db.coachMode = nil
    -- with the guide off, the queue still shows
    ns.Options.Set("coach", false)
    assert(bar:IsShown() and bar.mode == "queue" and not bar.modeBtn:IsShown(), "queue bar without the guide")
    ns.Options.Set("coach", true)
    Q.Clear()
    G.Coach.Refresh()
    assert(bar.mode == "guide", "empty queue: back to the guide")
    print("queue bar passed")
  end
  -- the option turns it all off
  ns.Options.Set("coach", false)
  assert(not bar:IsShown(), "option hides the bar")
  G.BadgeButton(btn, { GetData = function() return { recipeInfo = { recipeID = 8786, name = "Azure Silk Hood" } } end })
  assert(not btn.twGuide:IsShown(), "and the badges")
  ns.Options.Set("coach", true)
  -- tooltip line
  ns.CharTable("skill")["Tailoring"] = { level = 128, max = 150 }
  local lines = {}
  local tip = { AddDoubleLine = function(_, a, b) table.insert(lines, a .. " " .. b) end }
  G.AddTooltipLine(tip, 8786)
  assert(lines[1] and lines[1]:find("125%-132") and lines[1]:find("use it now"), tostring(lines[1]))
  ns.CharTable("skill")["Tailoring"] = nil
  fire("TRADE_SKILL_CLOSE")
  ProfessionsFrame = nil
  C_TradeSkillUI = oldTS
end
io.write(table.concat(printed, "\n"), "\nSMOKE TEST PASSED\n")
