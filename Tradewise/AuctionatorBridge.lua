-- Auctionator integration, using only Auctionator's public API (Auctionator.API.v1),
-- so Auctionator updates don't break it:
--  * Shopping list: puts the mats you're missing for the planned crafts into an
--    Auctionator shopping list called "Tradewise".
--  * Price check: runs an exact Auctionator search for this recipe's reagents and
--    product, so their prices are fresh without a full scan.
--  * The panel docks beside the auction house while it's open.
local _, ns = ...
local Bridge = {}
ns.Bridge = Bridge

Bridge.LIST_NAME = "Tradewise"

local function api()
  return Auctionator and Auctionator.API and Auctionator.API.v1
end

function Bridge.Available()
  return api() ~= nil
end

function Bridge.IsAuctionHouseOpen()
  return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) or false
end

local function itemName(itemID)
  local name = C_Item.GetItemInfo(itemID)
  return name
end

-- Exact search string for one item, with an optional quantity to buy.
local function searchString(name, quantity)
  local a = api()
  if a.ConvertToSearchString then
    local ok, s = pcall(a.ConvertToSearchString, ns.callerID,
      { searchString = name, isExact = true, quantity = (quantity and quantity > 0) and quantity or nil })
    if ok and s then return s end
  end
  return '"' .. name .. '"' -- Auctionator treats a quoted name as an exact match
end

-- Mats you still need to buy for `crafts` crafts of a recipe (vendor supplies left out).
function Bridge.MissingMats(recipeID, crafts)
  local res = ns.Recipes.Evaluate(recipeID, crafts, true)
  local missing = {}
  if not res then return missing, nil end
  for _, row in ipairs(res.rows) do
    local short = res.crafts * row.need - row.have
    if short > 0 and not row.isVendor then
      table.insert(missing, { itemID = row.itemID, quantity = math.ceil(short) })
    end
  end
  return missing, res
end

-- Replace the "Tradewise" shopping list with these items: { { itemID, quantity } }.
function Bridge.CreateList(missing)
  local a = api()
  if not a or not a.CreateShoppingList then
    ns.Print("Auctionator's shopping list API isn't available. Is Auctionator installed and enabled?")
    return false
  end
  local terms, names = {}, {}
  for _, m in ipairs(missing) do
    local name = itemName(m.itemID)
    if not name then
      ns.Print("item names are still loading; try again in a second.")
      return false
    end
    table.insert(terms, searchString(name, m.quantity))
    table.insert(names, m.quantity .. " " .. name)
  end
  -- Replace the previous list rather than piling up duplicates.
  if a.DeleteShoppingList then pcall(a.DeleteShoppingList, ns.callerID, Bridge.LIST_NAME) end
  local ok, err = pcall(a.CreateShoppingList, ns.callerID, Bridge.LIST_NAME, terms)
  if not ok then
    ns.Print("Auctionator refused the shopping list: " .. tostring(err))
    return false
  end
  ns.Print(("shopping list \"%s\" ready in Auctionator's Shopping tab: %s"):format(Bridge.LIST_NAME, table.concat(names, ", ")))
  return true
end

function Bridge.MakeShoppingList(recipeID, crafts)
  if not (api() and api().CreateShoppingList) then
    ns.Print("Auctionator's shopping list API isn't available. Is Auctionator installed and enabled?")
    return false
  end
  local missing = Bridge.MissingMats(recipeID, crafts)
  if #missing == 0 then
    ns.Print(("you already have every reagent for %d craft%s. Use + on the panel to plan more."):format(crafts, crafts == 1 and "" or "s"))
    return false
  end
  return Bridge.CreateList(missing)
end

-- Exact Auctionator search for a list of items (vendor items left out), to refresh
-- their prices. `what` names the button for the "open the auction house" message.
function Bridge.SearchItems(itemIDs, what)
  local a = api()
  if not a or not (a.MultiSearchExact or a.MultiSearch) then
    ns.Print("Auctionator's search API isn't available. Is Auctionator installed and enabled?")
    return false
  end
  if not Bridge.IsAuctionHouseOpen() then
    ns.Print(("open the auction house first, then press %s."):format(what or "Check prices"))
    return false
  end
  local names, seen = {}, {}
  for _, itemID in ipairs(itemIDs) do
    if itemID and not seen[itemID] and not ns.Prices.IsVendorItem(itemID) then
      seen[itemID] = true
      local n = itemName(itemID)
      if n then table.insert(names, n) end
    end
  end
  if #names == 0 then return false end
  local fn = a.MultiSearchExact or a.MultiSearch
  local ok, err = pcall(fn, ns.callerID, names)
  if not ok then
    ns.Print("Auctionator search failed: " .. tostring(err))
    return false
  end
  ns.Print("searching Auctionator for " .. table.concat(names, ", ") .. ". The panel updates when results come in.")
  return true
end

-- Exact search for every reagent and the product, to refresh their prices.
function Bridge.CheckPrices(recipeID)
  local r = ns.Recipes.Get(recipeID)
  if not r then return false end
  local ids = {}
  for _, rg in ipairs(r.reagents) do table.insert(ids, rg.itemID) end
  if not r.isEnchant then table.insert(ids, r.outItemID) end
  return Bridge.SearchItems(ids, "Check prices")
end

-- Dock the panel beside the auction house and show it there.
local f = CreateFrame("Frame")
ns.SafeRegister(f, "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
f:SetScript("OnEvent", function(_, event, kind)
  local AH = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Auctioneer
  if event:find("PLAYER_INTERACTION") and kind ~= AH then return end
  -- The auction house frame finishes showing a moment after the event.
  C_Timer.After(0.1, function() ns.Fire("AUCTION_HOUSE_CHANGED") end)
end)
