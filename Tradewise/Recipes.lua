-- Reads recipes from the profession window and caches them so the panel and
-- tooltips work after the window is closed.
local _, ns = ...
local Recipes = {}
ns.Recipes = Recipes

local byReagent -- [itemID] = { recipeID, ... }, rebuilt lazily

local function basicReagentType()
  return Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
end

local function isEnchantRecipe(schematic)
  local t = Enum and Enum.TradeskillRecipeType
  return t and t.Enchant and schematic.recipeType == t.Enchant
end

-- Read one recipe into a plain table. Returns nil if it can't be read yet.
function Recipes.Read(recipeID)
  if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
  local ok, s = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
  if not ok or not s then return nil end
  local basic = basicReagentType()
  local reagents = {}
  for _, slot in ipairs(s.reagentSlotSchematics or {}) do
    local isBasic = (basic == nil) or (slot.reagentType == basic) or (slot.reagentType == nil)
    local first = slot.reagents and slot.reagents[1]
    if isBasic and first and first.itemID and (slot.quantityRequired or 0) > 0 then
      table.insert(reagents, { itemID = first.itemID, need = slot.quantityRequired })
    end
  end
  local outItemID = s.outputItemID
  if not outItemID and C_TradeSkillUI.GetRecipeOutputItemData then
    local ok2, out = pcall(C_TradeSkillUI.GetRecipeOutputItemData, recipeID)
    if ok2 and out then outItemID = out.itemID end
  end
  local yieldMin, yieldMax = s.quantityMin or 1, s.quantityMax or s.quantityMin or 1
  if yieldMin < 1 then yieldMin = 1 end
  if yieldMax < yieldMin then yieldMax = yieldMin end
  return {
    name = s.name,
    icon = s.icon,
    outItemID = outItemID,
    yield = (yieldMin + yieldMax) / 2,
    yieldMin = yieldMin,               -- the craft queue plans on this, so it never makes too few
    isEnchant = isEnchantRecipe(s) or (outItemID == nil),
    reagents = reagents,
  }
end

function Recipes.Get(recipeID)
  local r = ns.db.recipes[recipeID]
  if not r then
    r = Recipes.Read(recipeID)
    if r then ns.db.recipes[recipeID] = r; byReagent = nil end
  end
  return r
end

-- Which recipes this character knows (the recipe cache is shared by all your characters).
local function charKey()
  local name, realm = UnitName and UnitName("player"), GetRealmName and GetRealmName() or ""
  return (name or "?") .. "-" .. realm
end
function Recipes.KnownHere()
  ns.db.known = ns.db.known or {}
  return ns.db.known[charKey()]
end

-- Cache every learned recipe in the open profession.
-- The profession a recipe belongs to, from the game's own data (ReagentUses.lua),
-- for when the profession window didn't say (or the recipe was saved before it did).
local byspell
function Recipes.ProfessionOf(recipeID)
  local d = ns.ReagentUses
  if not (d and d.spells and recipeID) then return nil end
  if not byspell then
    byspell = {}
    for _, p in ipairs(d.PROFS) do
      local name = p.name
      if C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName then
        local ok, n = pcall(C_TradeSkillUI.GetTradeSkillDisplayName, p.skillLine)
        if ok and type(n) == "string" and n ~= "" then name = n end
      end
      for id in (d.spells[p.skillLine] or ""):gmatch("%d+") do byspell[tonumber(id)] = name end
    end
  end
  return byspell[recipeID]
end

function Recipes.ScanOpenProfession()
  if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
  ns.db.known = ns.db.known or {}
  local key = charKey()
  ns.db.known[key] = ns.db.known[key] or {}
  local known = ns.db.known[key]
  local profession, level, maxLevel
  for _, fn in ipairs({ "GetChildProfessionInfo", "GetBaseProfessionInfo" }) do
    if C_TradeSkillUI[fn] then
      local ok, info = pcall(C_TradeSkillUI[fn])
      if ok and type(info) == "table" then
        profession = profession or info.parentProfessionName or info.professionName
        if not level and info.skillLevel and (info.maxSkillLevel or 0) > 0 then
          level, maxLevel = info.skillLevel, info.maxSkillLevel
        end
      end
    end
  end
  if (not profession or profession == "") and GetTradeSkillLine then
    local name, rank, maxRank = GetTradeSkillLine()
    profession = name
    if not level and rank then level, maxLevel = rank, maxRank end
  end
  if profession == "" or profession == "UNKNOWN" then profession = nil end
  if not profession then
    -- the window didn't name itself: go by its first learned recipe
    for _, id in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
      profession = Recipes.ProfessionOf(id)
      if profession then break end
    end
  end
  if profession and level then ns.CharTable("skill")[profession] = { level = level, max = maxLevel, t = time() } end
  -- recipe colours, for the leveling planner: 0 orange, 1 yellow, 2 green, 3 grey
  local diffs = ns.CharTable("difficulty")
  local NAMED = { optimal = 0, medium = 1, easy = 2, trivial = 3 }
  local count = 0
  for _, id in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
    local info = C_TradeSkillUI.GetRecipeInfo(id)
    if info and info.learned then
      local r = Recipes.Read(id)
      if r and #r.reagents > 0 then
        r.profession = Recipes.ProfessionOf(id) or profession
        ns.db.recipes[id] = r
        known[id] = true
        local d = info.relativeDifficulty
        if type(d) ~= "number" and type(info.difficulty) == "string" then d = NAMED[info.difficulty] end
        diffs[id] = type(d) == "number" and { d = d, ups = info.numSkillUps or 1 } or nil
        count = count + 1
      end
    end
  end
  byReagent = nil
  return count
end

function Recipes.UsingReagent(itemID)
  if not byReagent then
    byReagent = {}
    for id, r in pairs(ns.db.recipes) do
      for _, rg in ipairs(r.reagents) do
        byReagent[rg.itemID] = byReagent[rg.itemID] or {}
        table.insert(byReagent[rg.itemID], id)
      end
    end
  end
  return byReagent[itemID]
end

function Recipes.FindByName(text)
  text = text:lower()
  local best
  for id, r in pairs(ns.db.recipes) do
    local n = (r.name or ""):lower()
    if n == text then return id end
    if not best and n:find(text, 1, true) then best = id end
  end
  return best
end

-- Build the inputs for Calc from a cached recipe and current bags/prices.
-- exact = true compares exactly `crafts` crafts even if your bags can't cover them.
function Recipes.Evaluate(recipeID, crafts, exact)
  local r = Recipes.Get(recipeID)
  if not r then return nil end
  return Recipes.EvaluateRecipe(r, crafts, exact)
end

-- Same, for any recipe-shaped table { reagents, outItemID, yield, isEnchant }.
-- Used for real recipes and for crafting chains flattened into one "recipe".
function Recipes.EvaluateRecipe(r, crafts, exact)
  local rows = {}
  for _, rg in ipairs(r.reagents) do
    -- Vendor supplies stay vendor supplies even with a typed price: the typed
    -- price only replaces the vendor's.
    local vendor, vendorKind = ns.Prices.VendorBuy(rg.itemID)
    local override = ns.db.overrides[rg.itemID]
    local price, source, age
    if vendor then
      price, source = override or vendor, override and "you" or "vendor"
    else
      price, source, age = ns.Prices.Get(rg.itemID)
    end
    table.insert(rows, {
      itemID = rg.itemID, need = rg.need,
      have = ns.Inventory.Count(rg.itemID) + (r.haveBonus and r.haveBonus[rg.itemID] or 0),
      price = price, source = source, age = age, isVendor = vendor ~= nil,
      estimate = vendor ~= nil and not override and vendorKind == "estimate",
      noCut = (source == "vendorsell"),
    })
  end
  -- Vendor supplies (thread, dye) never limit you: you can always buy more.
  local limiting = {}
  for _, row in ipairs(rows) do
    if not row.isVendor then table.insert(limiting, row) end
  end
  local max = #limiting > 0 and ns.Calc.MaxCrafts(limiting) or 0
  for _, row in ipairs(rows) do
    if row.isVendor then row.toBuy = 0 end
  end
  if r.isEnchant then
    -- An enchant's tip is per cast, whether or not you hold the mats.
    crafts = crafts or 1
  elseif crafts == nil or (crafts > max and not exact) then
    crafts = max
  end
  if crafts < 0 then crafts = 0 end
  local outPrice, outSource, outAge, dePrice
  local realized, realizedN
  if r.outItemID then
    outPrice, outSource, outAge = ns.Prices.Get(r.outItemID)
    -- What your own sales actually fetched against the auction price when you posted
    -- them (undercuts and all) corrects the auction price, once you've sold a few.
    if outPrice and outSource == "ah" and ns.db.realizedPrices ~= false and ns.Sales and ns.Sales.Realized then
      local ok, ratio, n = pcall(ns.Sales.Realized, r.outItemID)
      if ok and ratio then realized, realizedN, outPrice = ratio, n, outPrice * ratio end
    end
    local quality = select(3, C_Item.GetItemInfo(r.outItemID))
    if quality and quality >= 2 then dePrice = ns.Prices.Disenchant(r.outItemID) end
  end
  local result = ns.Calc.Compare({
    reagents = rows, crafts = crafts, yield = r.yield,
    outPrice = (not r.isEnchant) and outPrice or nil, outNoCut = (outSource == "vendorsell"),
    dePrice = (not r.isEnchant) and dePrice or nil, cut = ns.db.cut,
  })
  for _, row in ipairs(rows) do
    if row.isVendor then row.toBuy = math.max(0, crafts * row.need - row.have) end
  end
  result.recipe, result.rows, result.max = r, rows, max
  result.outPrice, result.outSource, result.outAge = outPrice, outSource, outAge
  result.realized, result.realizedN = realized, realizedN
  return result
end

-- Crafting chains. For a material M, an item X is "reachable" if M can be
-- crafted into X through your known recipes (M -> Bolt -> ...). base[X] says how
-- much of each raw reagent one X costs when you craft it all yourself.
local function maxChain() return (ns.db and ns.db.chainDepth) or 3 end -- set in Options

local function addScaled(into, from, factor)
  for itemID, qty in pairs(from) do into[itemID] = (into[itemID] or 0) + qty * factor end
end

-- Returns base = { [itemX] = { [rawItemID] = qtyPerOneX } }, via = { [itemX] = { recipe names } }
local function reachable(materialID)
  local base, via, viaIDs = { [materialID] = { [materialID] = 1 } }, { [materialID] = {} }, { [materialID] = {} }
  local frontier = { materialID }
  for _ = 1, maxChain() - 1 do
    local nextFrontier = {}
    for _, item in ipairs(frontier) do
      for _, id in ipairs(Recipes.UsingReagent(item) or {}) do
        local r = ns.db.recipes[id]
        local out = r and r.outItemID
        if out and not r.isEnchant and not base[out] then
          -- One X = (1 / yield) crafts of r; expand any reagent we already reach.
          local b = {}
          for _, rg in ipairs(r.reagents) do
            addScaled(b, base[rg.itemID] or { [rg.itemID] = 1 }, rg.need / r.yield)
          end
          base[out] = b
          local names = {}
          for _, n in ipairs(via[item]) do table.insert(names, n) end
          table.insert(names, (C_Item.GetItemInfo(out)) or r.name or "?")
          via[out] = names
          local idList = {}
          for _, x in ipairs(viaIDs[item]) do table.insert(idList, x) end
          table.insert(idList, out)
          viaIDs[out] = idList
          table.insert(nextFrontier, out)
        end
      end
    end
    frontier = nextFrontier
    if #frontier == 0 then break end
  end
  return base, via, viaIDs
end

-- Flatten one recipe so every reagent reachable from the material is replaced by
-- the raw mats it's made from. Returns the flattened recipe and the chain names.
local function flatten(recipe, base, via, viaIDs, materialID)
  local totals, chain, chainIDs = {}, nil, {}
  for _, rg in ipairs(recipe.reagents) do
    if base[rg.itemID] and rg.itemID ~= materialID then
      addScaled(totals, base[rg.itemID], rg.need)
      if not chain or #via[rg.itemID] > #chain then chain = via[rg.itemID] end
      for _, x in ipairs(viaIDs[rg.itemID]) do chainIDs[x] = true end
    else
      totals[rg.itemID] = (totals[rg.itemID] or 0) + rg.need
    end
  end
  local reagents = {}
  for itemID, need in pairs(totals) do table.insert(reagents, { itemID = itemID, need = need }) end
  table.sort(reagents, function(a, b) return a.itemID < b.itemID end)
  -- Intermediates you already hold (e.g. bolts) count as the raw mats they were
  -- made from, so "can make" includes them.
  local bonus = {}
  for x in pairs(chainIDs) do
    local held = ns.Inventory.Count(x)
    if held > 0 then addScaled(bonus, base[x], held) end
  end
  return { name = recipe.name, outItemID = recipe.outItemID, yield = recipe.yield,
    isEnchant = recipe.isEnchant, reagents = reagents, haveBonus = bonus }, chain
end

-- Every known recipe the material can end up in (directly or through up to
-- chainDepth crafts), ranked by how much each unit of it earns compared with
-- selling it and the other mats raw. Enchants are counted separately.
function Recipes.BestUses(itemID)
  local base, via, viaIDs = reachable(itemID)
  local seen, uses, enchants = {}, {}, 0
  for item in pairs(base) do
    for _, id in ipairs(Recipes.UsingReagent(item) or {}) do
      if not seen[id] then
        seen[id] = true
        local recipe = ns.db.recipes[id]
        if recipe.isEnchant then
          enchants = enchants + 1
        else
          local flat, chain = flatten(recipe, base, via, viaIDs, itemID)
          local res = Recipes.EvaluateRecipe(flat, 1, true)
          local need = 0
          for _, row in ipairs(res.rows) do
            if row.itemID == itemID then need = need + row.need end
          end
          table.insert(uses, {
            recipeID = id, recipe = recipe, perUnit = ns.Calc.PerUnitGain(res, need),
            perCraft = res.diff, canMake = res.max, incomplete = #res.missing > 0,
            via = chain, -- names of intermediates made along the way, or nil if direct
          })
        end
      end
    end
  end
  table.sort(uses, function(a, b)
    if a.perUnit == nil then return false end
    if b.perUnit == nil then return true end
    return a.perUnit > b.perUnit
  end)
  return uses, enchants
end

-- Learned recipes whose name contains `text` (any case), for the panel's search box.
-- Recipes you can make now come first, best gain first; the rest follow by name.
function Recipes.Search(text)
  text = (text or ""):lower()
  local out = {}
  for id, r in pairs(ns.db.recipes) do
    local name = (r.outItemID and C_Item.GetItemInfo(r.outItemID)) or r.name or "?"
    if text == "" or name:lower():find(text, 1, true) or (r.name or ""):lower():find(text, 1, true) then
      local res = Recipes.Evaluate(id, 1, true)
      table.insert(out, { recipeID = id, name = name, isEnchant = r.isEnchant,
        canMake = res and res.max or 0, diff = res and res.diff, certain = res and res.certain })
    end
  end
  table.sort(out, function(a, b)
    local am, bm = a.canMake > 0, b.canMake > 0
    if am ~= bm then return am end
    if am and (a.diff or -math.huge) ~= (b.diff or -math.huge) then
      return (a.diff or -math.huge) > (b.diff or -math.huge)
    end
    return a.name < b.name
  end)
  return out
end

-- Every recipe this character knows, valued two ways:
--   bags: with the mats you hold. total = gain over selling those mats, for as many crafts
--         as you can make; per = that gain per craft; pct = gain / what the mats sell for.
--   buy:  buying every auction-house mat at its current price (no cut on buying) plus vendor
--         supplies. per = profit per craft; spend = what one craft's mats cost; pct = per / spend.
-- Each side has a status: "ok", "missing" (a price is missing: `missingName` says which),
-- "nomats" (bags: you can't make one), "nobuy" (buy: a mat isn't sold on the AH).
-- Enchants are left out: their value is the tip.
local function nameOf(itemID) return (C_Item.GetItemInfo(itemID)) or ("item " .. itemID) end

function Recipes.Opportunities()
  local known = Recipes.KnownHere()
  local out = {}
  for id, r in pairs(ns.db.recipes) do
    if (not known or known[id]) and r.outItemID and not r.isEnchant then
      local e = { recipeID = id, outItemID = r.outItemID, name = nameOf(r.outItemID),
        profession = r.profession or Recipes.ProfessionOf(id) or "Other", yield = r.yield or 1 }
      local all = Recipes.EvaluateRecipe(r)
      e.canMake = all.max
      local outMissing = all.best == nil
      local function missingName(res)
        if outMissing then return e.name end
        return res.missing[1] and nameOf(res.missing[1]) or nil
      end
      -- with the mats you have
      local b = { status = "ok", route = all.bestRoute }
      if all.max == 0 then
        b.status = "nomats"
      elseif outMissing or #all.missing > 0 then
        b.status, b.missingName = "missing", missingName(all)
        if all.diff then b.atMost = all.diff end
      else
        b.total, b.per = all.diff, all.diff / all.max
        b.sellMats = all.sellMats
        b.pct = all.sellMats > 0 and all.diff / all.sellMats or nil
      end
      e.bags = b
      -- buying the mats
      local one = Recipes.EvaluateRecipe(r, 1, true)
      local u = { status = "ok", route = one.bestRoute }
      local cost = 0
      for _, row in ipairs(one.rows) do
        if not row.isVendor then
          if not row.price then
            u.status, u.missingName = "missing", nameOf(row.itemID)
          elseif row.source == "vendorsell" and u.status == "ok" then
            u.status, u.missingName = "nobuy", nameOf(row.itemID)
          else
            cost = cost + row.price * row.need
          end
        end
      end
      if u.status == "ok" and outMissing then u.status, u.missingName = "missing", e.name end
      if u.status == "ok" then
        cost = math.floor(cost + 0.5)
        u.per = one.best - cost
        u.spend = cost + one.vendorCost
        u.pct = u.spend > 0 and u.per / u.spend or nil
      end
      e.buy = u
      table.insert(out, e)
    end
  end
  return out, known == nil
end

-- Top picks for the chat command: the best few with your mats, and if you buy them.
function Recipes.Best(limit)
  limit = limit or 5
  local all, allChars = Recipes.Opportunities()
  local have, buy, skipped = {}, {}, 0
  for _, e in ipairs(all) do
    if e.bags.status == "ok" and e.bags.total > 0 then
      table.insert(have, { recipeID = e.recipeID, name = e.name, crafts = e.canMake, total = e.bags.total,
        per = e.bags.per, route = e.bags.route })
    elseif e.bags.status == "missing" then
      skipped = skipped + 1
    end
    if e.buy.status == "ok" and e.buy.per > 0 then
      table.insert(buy, { recipeID = e.recipeID, name = e.name, per = e.buy.per, spend = e.buy.spend, route = e.buy.route })
    end
  end
  table.sort(have, function(a, b) if a.total ~= b.total then return a.total > b.total end return a.name < b.name end)
  table.sort(buy, function(a, b) if a.per ~= b.per then return a.per > b.per end return a.name < b.name end)
  for i = #have, limit + 1, -1 do have[i] = nil end
  for i = #buy, limit + 1, -1 do buy[i] = nil end
  return { have = have, buy = buy, skipped = skipped, allChars = allChars }
end

-- Events: learn recipes when the profession window opens or changes.
local f = CreateFrame("Frame")
ns.SafeRegister(f, "TRADE_SKILL_SHOW")
ns.SafeRegister(f, "TRADE_SKILL_LIST_UPDATE")
local pending = false
f:SetScript("OnEvent", function()
  if pending then return end
  pending = true
  C_Timer.After(0.5, function()
    pending = false
    Recipes.ScanOpenProfession()
    ns.Fire("RECIPES_UPDATED")
  end)
end)
