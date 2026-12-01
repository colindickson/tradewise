-- Craft queue and restock targets.
--   queue:   [recipeID] = crafts you queued (counts down as you craft them)
--   restock: [recipeID] = how many of the crafted item to keep in bags, bank and listed;
--            the shortfall is added to the plan automatically
-- Queue.Plan() turns that into ordered craft steps (intermediates first, when making
-- them is cheaper than buying) and one shopping list for everything that's short.
local _, ns = ...
local Queue = {}
ns.Queue = Queue

local MAX_DEPTH = 3

local function q() return ns.CharTable("queue") end
local function rs() return ns.CharTable("restock") end

function Queue.Count(id) return q()[id] or 0 end
function Queue.Target(id) return rs()[id] end

function Queue.Add(id, n)
  local v = math.max(0, (q()[id] or 0) + n)
  q()[id] = v > 0 and v or nil
  ns.Fire("REFRESH")
end

function Queue.SetTarget(id, n)
  rs()[id] = (n and n > 0) and n or nil
  ns.Fire("REFRESH")
end

function Queue.Clear()
  wipe(q())
  ns.Fire("REFRESH")
end

-- Items a craft is sure to make. A recipe that makes 1-2 averages 1.5, but planning on
-- 1.5 can leave you short; plan on the minimum (recipes saved before this was recorded
-- fall back to the average).
function Queue.SureYield(r)
  return r.yieldMin or r.yield or 1
end

local function stockOf(itemID)
  return ns.Inventory.Count(itemID) + ((ns.Sales and ns.Sales.Listed(itemID)) or 0)
end
Queue.Stock = stockOf

-- Crafts needed to bring an item back up to its restock target.
function Queue.RestockNeed(id)
  local target = rs()[id]
  local r = target and ns.Recipes.Get(id)
  if not (r and r.outItemID) then return 0 end
  local short = target - stockOf(r.outItemID)
  if short <= 0 then return 0 end
  return math.ceil(short / Queue.SureYield(r))
end

function Queue.Planned(id) return Queue.Count(id) + Queue.RestockNeed(id) end

-- Known recipe (this character) that makes an item.
local function recipeFor(itemID)
  local known = ns.Recipes.KnownHere()
  for id, r in pairs(ns.db.recipes) do
    if r.outItemID == itemID and not r.isEnchant and (not known or known[id]) then return id, r end
  end
end

-- What one unit costs to buy: a vendor's price (or the price you typed for it, as
-- everywhere else), else the auction price. What a vendor pays you for an item is a
-- floor on its value, not something you can buy it for, so that counts as no price.
function Queue.BuyPrice(itemID)
  local vendor = ns.Prices.VendorBuy(itemID)
  if vendor then return ns.db.overrides[itemID] or vendor end
  local price, source = ns.Prices.Get(itemID)
  if source == "vendorsell" then return nil end
  return price
end

-- Cost to make one of an item by buying its mats, or nil when a price is missing.
local function makeCost(r)
  local cost = 0
  for _, rg in ipairs(r.reagents) do
    local p = Queue.BuyPrice(rg.itemID)
    if not p then return nil end
    cost = cost + p * rg.need
  end
  return cost / (r.yield or 1)
end

-- The plan. Returns:
--   steps: { { recipeID, crafts, intermediate } } in crafting order
--   shop:  { { itemID, qty, vendor, price } } what to buy, and
--   cost:  total copper for the shop list (nil part counted in `unpriced`)
function Queue.Plan()
  local avail = {}
  local function have(itemID)
    if avail[itemID] == nil then avail[itemID] = ns.Inventory.Count(itemID) end
    return avail[itemID]
  end
  local steps, stepOf, shop, shopOf = {}, {}, {}, {}
  local function addStep(id, n, intermediate)
    if n <= 0 then return end
    if stepOf[id] then stepOf[id].crafts = stepOf[id].crafts + n
    else
      stepOf[id] = { recipeID = id, crafts = n, intermediate = intermediate }
      table.insert(steps, stepOf[id])
    end
  end
  local function buy(itemID, n, vendor)
    if not shopOf[itemID] then
      shopOf[itemID] = { itemID = itemID, qty = 0, vendor = vendor }
      table.insert(shop, shopOf[itemID])
    end
    shopOf[itemID].qty = shopOf[itemID].qty + n
  end
  local need
  local function craft(id, r, n, depth, intermediate)
    for _, rg in ipairs(r.reagents) do need(rg.itemID, rg.need * n, depth + 1) end
    addStep(id, n, intermediate)
  end
  need = function(itemID, qty, depth)
    local take = math.min(have(itemID), qty)
    avail[itemID] = have(itemID) - take
    local short = qty - take
    if short <= 0 then return end
    if ns.Prices.VendorBuy(itemID) then buy(itemID, short, true); return end
    if depth < MAX_DEPTH then
      local id, r = recipeFor(itemID)
      if id then
        local price = Queue.BuyPrice(itemID)
        local mc = makeCost(r)
        if (price == nil and mc ~= nil) or (mc ~= nil and price ~= nil and mc < price) then
          local n = math.ceil(short / Queue.SureYield(r))
          craft(id, r, n, depth, true)
          avail[itemID] = have(itemID) + n * Queue.SureYield(r) - short -- leftovers from the yield
          return
        end
      end
    end
    buy(itemID, short, false)
  end

  local ids = {}
  for id in pairs(q()) do ids[id] = true end
  for id in pairs(rs()) do ids[id] = true end
  local order = {}
  for id in pairs(ids) do if Queue.Planned(id) > 0 and ns.Recipes.Get(id) then table.insert(order, id) end end
  table.sort(order, function(a, b) return (ns.Recipes.Get(a).name or "") < (ns.Recipes.Get(b).name or "") end)
  for _, id in ipairs(order) do
    -- the queued item itself is not taken from your bags: you asked to make more
    craft(id, ns.Recipes.Get(id), Queue.Planned(id), 0, false)
  end
  -- intermediates go before the crafts that use them
  local sorted = {}
  for _, s in ipairs(steps) do if s.intermediate then table.insert(sorted, s) end end
  for _, s in ipairs(steps) do if not s.intermediate then table.insert(sorted, s) end end

  local cost, unpriced = 0, 0
  for _, b in ipairs(shop) do
    b.price = Queue.BuyPrice(b.itemID)
    if b.price then cost = cost + b.price * b.qty else unpriced = unpriced + 1 end
  end
  return sorted, shop, math.floor(cost + 0.5), unpriced
end

-- How many of a step you can craft right now from your bags (the bank doesn't count:
-- crafting needs the mats on you).
function Queue.CanCraftNow(id)
  local r = ns.Recipes.Get(id)
  if not r then return 0 end
  local n = math.huge
  for _, rg in ipairs(r.reagents) do
    n = math.min(n, math.floor(ns.Inventory.BagCount(rg.itemID) / rg.need))
  end
  return n == math.huge and 0 or n
end

-- Auctionator shopping list for everything short (vendor items left out).
function Queue.ShoppingList()
  local _, shop = Queue.Plan()
  local items = {}
  for _, b in ipairs(shop) do
    if not b.vendor then table.insert(items, { itemID = b.itemID, quantity = b.qty }) end
  end
  local vendor = {}
  for _, b in ipairs(shop) do
    if b.vendor then table.insert(vendor, b.qty .. " " .. ((C_Item.GetItemInfo(b.itemID)) or ("item " .. b.itemID))) end
  end
  if #vendor > 0 then ns.Print("from a vendor: " .. table.concat(vendor, ", ")) end
  if #items == 0 then
    ns.Print(#vendor > 0 and "nothing to buy on the auction house." or "you have everything the queue needs.")
    return false
  end
  return ns.Bridge.CreateList(items)
end

-- The plan's steps for one profession ("Tailoring"), in crafting order.
function Queue.StepsFor(profession)
  local out = {}
  for _, s in ipairs((Queue.Plan())) do
    local r = ns.Recipes.Get(s.recipeID)
    if r and (r.profession or ns.Recipes.ProfessionOf(s.recipeID)) == profession then table.insert(out, s) end
  end
  return out
end

-- What a step is short of in your bags: { { itemID, qty } }.
function Queue.Shortfall(step)
  local r = ns.Recipes.Get(step.recipeID)
  local out = {}
  if not r then return out end
  for _, rg in ipairs(r.reagents) do
    local short = rg.need * step.crafts - ns.Inventory.BagCount(rg.itemID)
    if short > 0 then table.insert(out, { itemID = rg.itemID, qty = short }) end
  end
  return out
end

-- Craft the next step you have mats for, in the open profession window.
-- profession: only that profession's steps (the bar under its window).
function Queue.CraftNext(profession)
  local steps = profession and Queue.StepsFor(profession) or Queue.Plan()
  if #steps == 0 then ns.Print("the queue is empty."); return false end
  for _, s in ipairs(steps) do
    local n = math.min(s.crafts, Queue.CanCraftNow(s.recipeID))
    if n > 0 then
      local r = ns.Recipes.Get(s.recipeID)
      local name = (r.outItemID and C_Item.GetItemInfo(r.outItemID)) or r.name or "?"
      local open = ProfessionsFrame and ProfessionsFrame:IsShown()
      local ok = false
      if open and C_TradeSkillUI then
        if C_TradeSkillUI.OpenRecipe then pcall(C_TradeSkillUI.OpenRecipe, s.recipeID) end
        if C_TradeSkillUI.CraftRecipe then ok = pcall(C_TradeSkillUI.CraftRecipe, s.recipeID, n) end
      end
      if ok then
        ns.Print(("crafting %d %s."):format(n, name))
      elseif open then
        ns.Print(("selected %s: press Create (x%d)."):format(name, n))
      else
        ns.Print(("open your %s window to craft %d %s."):format(r.profession or "profession", n, name))
      end
      return true
    end
  end
  ns.Print("you don't have the mats for any queued craft in your bags. Use Shopping list, or take mats out of the bank.")
  return false
end

-- Count down queued crafts as you make them (a recipe's ID is its spell ID).
local f = CreateFrame("Frame")
ns.SafeRegister(f, "UNIT_SPELLCAST_SUCCEEDED")
f:SetScript("OnEvent", function(_, _, unit, _, spellID)
  if unit ~= "player" or not ns.db then return end
  local queued = q()
  if spellID and queued[spellID] then
    queued[spellID] = queued[spellID] > 1 and queued[spellID] - 1 or nil
    ns.Fire("REFRESH")
  end
end)
