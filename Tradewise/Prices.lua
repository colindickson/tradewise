-- Prices: Auctionator scan data, typed-in overrides, and vendor prices.
local _, ns = ...
local Prices = {}
ns.Prices = Prices

-- Vendor BUY prices (copper) for common crafting supplies, used until you open a
-- vendor that sells them (then the real price is saved). These are the original
-- game's prices and item IDs; Forever may differ, so treat them as estimates.
local BUILTIN_VENDOR = {
  [2320] = 10,    -- Coarse Thread
  [2321] = 100,   -- Fine Thread
  [4291] = 500,   -- Silken Thread
  [8343] = 2000,  -- Heavy Silken Thread
  [14341] = 5000, -- Rune Thread
  [2324] = 25,    -- Bleach
  [2604] = 50,    -- Red Dye
  [2605] = 100,   -- Green Dye
  [6260] = 50,    -- Blue Dye
  [6261] = 1000,  -- Orange Dye
  [2325] = 1000,  -- Black Mageweave Dye
  [4340] = 350,   -- Gray Dye
  [4341] = 500,   -- Yellow Dye
  [4342] = 2500,  -- Purple Dye
  [10290] = 2500, -- Pink Dye
  [6217] = 124,   -- Copper Rod
  [4470] = 38,    -- Simple Wood
  [10940] = nil,  -- Strange Dust is not sold by vendors
}

local function auctionator()
  return Auctionator and Auctionator.API and Auctionator.API.v1
end

function Prices.HasAuctionator()
  return auctionator() ~= nil
end

-- Vendor BUY price per unit (copper) for items a vendor sells with unlimited stock,
-- or nil. Second value: "seen" (a vendor you opened, or Auctionator saw one) or
-- "estimate" (the built-in list, until you open a vendor that sells it).
--
-- Vendor prices depend on your reputation with the vendor's faction, so each character
-- keeps its own (the cheapest vendor it has seen). The account-wide price, from whichever
-- character last opened a vendor, is only a fallback for characters that haven't.
function Prices.VendorBuy(itemID)
  local mine = ns.CharTable("vendorBuyBy")[itemID]
  if mine then return mine, "seen" end
  local seen = ns.db.vendorBuy[itemID]
  if seen then return seen, "seen" end
  local api = auctionator()
  if api and api.GetVendorPriceByItemID then
    local ok, v = pcall(api.GetVendorPriceByItemID, ns.callerID, itemID)
    if ok and type(v) == "number" and v > 0 then return v, "seen" end
  end
  if BUILTIN_VENDOR[itemID] then return BUILTIN_VENDOR[itemID], "estimate" end
  return nil
end

function Prices.IsVendorItem(itemID)
  return Prices.VendorBuy(itemID) ~= nil
end

-- Returns price (copper or nil), source ("you" | "ah" | "vendorsell" | nil), ageDays (or nil)
function Prices.Get(itemID)
  local o = ns.db.overrides[itemID]
  if o then return o, "you", nil end
  local api = auctionator()
  if api then
    local ok, price = pcall(api.GetAuctionPriceByItemID, ns.callerID, itemID)
    if ok and price then
      local age
      if api.GetAuctionAgeByItemID then
        local ok2, a = pcall(api.GetAuctionAgeByItemID, ns.callerID, itemID)
        if ok2 then age = a end
      end
      return price, "ah", age
    end
  end
  -- Fall back to what a vendor would pay you, flagged so you know it's a floor.
  local sell = select(11, C_Item.GetItemInfo(itemID))
  if sell and sell > 0 then return sell, "vendorsell", nil end
  return nil, nil, nil
end

function Prices.Disenchant(itemID)
  local api = auctionator()
  if api and api.GetDisenchantPriceByItemID then
    local ok, v = pcall(api.GetDisenchantPriceByItemID, ns.callerID, itemID)
    if ok and v and v > 0 then return v end
  end
  return nil
end

function Prices.SetOverride(itemID, copper)
  ns.db.overrides[itemID] = copper
  ns.Fire("REFRESH")
end

function Prices.IsStale(source, age)
  return source == "ah" and age ~= nil and age > (ns.db.staleDays or 2)
end

-- Learn vendor buy prices whenever a merchant window opens.
local f = CreateFrame("Frame")
ns.SafeRegister(f, "MERCHANT_SHOW")
-- Only items with unlimited stock sold for plain money count: limited-stock items
-- can't be "always available", and items that cost tokens or other items aren't
-- priced in copper. The price is per unit (stacks are divided), at your own price
-- (reputation discounts included), saved for this character (cheapest seen) and as the
-- account-wide fallback. Fractions of a copper are kept.
function Prices.LearnMerchant()
  local mine = ns.CharTable("vendorBuyBy")
  for i = 1, GetMerchantNumItems() do
    local itemID = GetMerchantItemID and GetMerchantItemID(i)
    local price, quantity, numAvailable, extended
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local info = C_MerchantFrame.GetItemInfo(i)
      if info then price, quantity, numAvailable, extended = info.price, info.stackCount, info.numAvailable, info.hasExtendedCost end
    elseif GetMerchantItemInfo then
      local _
      _, _, price, quantity, numAvailable, _, _, extended = GetMerchantItemInfo(i)
    end
    if itemID then
      if price and price > 0 and (quantity or 1) > 0 and (numAvailable == nil or numAvailable == -1) and not extended then
        local unit = price / (quantity or 1)
        ns.db.vendorBuy[itemID] = unit
        if not mine[itemID] or unit < mine[itemID] then mine[itemID] = unit end -- this character: cheapest vendor
      elseif numAvailable ~= nil and numAvailable ~= -1 and (ns.db.vendorBuy[itemID] or mine[itemID]) then
        -- limited stock here: don't treat it as always available
        ns.db.vendorBuy[itemID], mine[itemID] = nil, nil
      end
    end
  end
  ns.Fire("REFRESH")
end
f:SetScript("OnEvent", Prices.LearnMerchant)

-- Refresh the panel when Auctionator finishes a scan.
ns.On("READY", function()
  local api = auctionator()
  if api and api.RegisterForDBUpdate then
    pcall(api.RegisterForDBUpdate, ns.callerID, function() ns.Fire("REFRESH") end)
  end
end)
