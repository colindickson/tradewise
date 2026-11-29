-- Pure math, no WoW API calls, so it can be tested outside the game.
-- All money is in copper.
local _, ns = ...
ns = ns or {}
local Calc = {}
ns.Calc = Calc

-- How many crafts the materials allow.
-- reagents: list of { itemID, need, have }
function Calc.MaxCrafts(reagents)
  local max
  for _, r in ipairs(reagents) do
    if r.need and r.need > 0 then
      local n = math.floor((r.have or 0) / r.need)
      if not max or n < max then max = n end
    end
  end
  return max or 0
end

-- Compare selling the raw mats with crafting (and selling or disenchanting).
-- args:
--   reagents: list of { itemID, need, price, isVendor, noCut }
--     price: AH price per unit, or the vendor BUY price when isVendor
--     isVendor: bought from a vendor with unlimited stock; never sold, always available,
--       and its cost is paid only when you craft
--     noCut: price is what a vendor pays (no AH price), so selling it has no AH cut
--   crafts: number of crafts
--   yield: items made per craft (average of min and max)
--   outPrice: price of one crafted item (nil if unknown)
--   outNoCut: outPrice is a vendor sell price, so no AH cut
--   dePrice: disenchant value of one crafted item (Auctionator's estimate; optional)
--   cut: AH cut, e.g. 0.05
-- returns:
--   sellMats: what the non-vendor mats sell for, after the cut
--   vendorCost: vendor supplies the crafts use up
--   craft / disenchant: crafting and selling / disenchanting, after the cut, minus vendorCost
--   best, bestRoute ("craft" | "disenchant"), diff = best - sellMats, pct = diff / sellMats
--   missing: reagents with no price. Then sellMats is too low, so diff is an upper bound:
--   a negative diff is still certain, a positive one is not (certain = false). With no
--   price for the result there is no diff, and certain is false.
--   minimumTip (enchants): sellMats + vendorCost
function Calc.Compare(args)
  local crafts, cut = args.crafts or 0, args.cut or 0.05
  local keep = 1 - cut
  local matsGross, matsNet, vendorCost, missing = 0, 0, 0, {}
  for _, r in ipairs(args.reagents or {}) do
    local used = crafts * (r.need or 0)
    if r.isVendor then
      vendorCost = vendorCost + used * (r.price or 0)
    elseif r.price then
      matsGross = matsGross + used * r.price
      matsNet = matsNet + used * r.price * (r.noCut and 1 or keep)
    else
      table.insert(missing, r.itemID)
    end
  end
  vendorCost = math.floor(vendorCost + 0.5)
  local out = {
    crafts = crafts,
    matsGross = matsGross,
    vendorCost = vendorCost,
    sellMats = math.floor(matsNet + 0.5),
    missing = missing,
  }
  local made = crafts * (args.yield or 1)
  if args.outPrice then
    out.craft = math.floor(made * args.outPrice * (args.outNoCut and 1 or keep) + 0.5) - vendorCost
  end
  if args.dePrice then
    out.disenchant = math.floor(made * args.dePrice * keep + 0.5) - vendorCost
  end
  if out.craft and (not out.disenchant or out.craft >= out.disenchant) then
    out.best, out.bestRoute = out.craft, "craft"
  elseif out.disenchant then
    out.best, out.bestRoute = out.disenchant, "disenchant"
  end
  if out.best then
    out.diff = out.best - out.sellMats
    if out.sellMats > 0 then out.pct = out.diff / out.sellMats end
  end
  -- no price for the result at all means there is no answer to be certain of
  out.certain = out.diff ~= nil and (#missing == 0 or out.diff < 0)
  -- Enchants cast on gear: the least you should charge is what the mats would fetch,
  -- plus anything you paid a vendor for.
  out.minimumTip = out.sellMats + vendorCost
  return out
end

-- Gain per unit of one material: how much more one unit earns when it goes into
-- this craft instead of being sold raw (the other mats are also valued as sold raw).
-- oneCraft: Calc.Compare result for crafts = 1. need: units of the material per craft.
function Calc.PerUnitGain(oneCraft, need)
  if not oneCraft or oneCraft.diff == nil or not need or need <= 0 then return nil end
  return oneCraft.diff / need
end

-- Format copper as "1g 05s 20c" (drops zero parts). Plain text, no colour codes.
function Calc.FormatMoney(copper)
  if copper == nil then return "?" end
  local neg = copper < 0
  copper = math.abs(math.floor(copper + 0.5))
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  local parts = {}
  if g > 0 then table.insert(parts, g .. "g") end
  if s > 0 or (g > 0 and c > 0) then table.insert(parts, (g > 0 and string.format("%02d", s) or s) .. "s") end
  if c > 0 and g == 0 then table.insert(parts, c .. "c") end
  if #parts == 0 then parts[1] = "0c" end
  return (neg and "-" or "") .. table.concat(parts, " ")
end

-- Parse a typed price: "1.5" or "1.5g" = gold, "30s", "12c", "1g 20s". Returns copper or nil.
function Calc.ParseMoney(text)
  if not text then return nil end
  text = text:lower():gsub("%s+", "")
  if text == "" then return nil end
  local total, matched = 0, false
  for num, unit in text:gmatch("([%d%.]+)([gsc])") do
    local v = tonumber(num)
    if not v then return nil end
    matched = true
    if unit == "g" then total = total + v * 10000
    elseif unit == "s" then total = total + v * 100
    else total = total + v end
  end
  if not matched then
    local v = tonumber(text)
    if not v then return nil end
    total = v * 10000
  end
  return math.floor(total + 0.5)
end

return Calc
