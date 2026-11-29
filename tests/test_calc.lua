-- Run: lua5.1 tests/test_calc.lua  (from the craft-or-sell folder)
local Calc = dofile("Tradewise/Calc.lua")
local fails = 0
local function eq(name, got, want)
  if got ~= want then fails = fails + 1; print("FAIL " .. name .. ": got " .. tostring(got) .. ", want " .. tostring(want))
  else print("ok   " .. name) end
end

-- 60 Silk Cloth -> 15 Bolts (worked example in the design doc)
local silk = { { itemID = 4306, need = 4, have = 60, price = 3000 } }
eq("max crafts bolts", Calc.MaxCrafts(silk), 15)
local r = Calc.Compare({ reagents = silk, crafts = 15, yield = 1, outPrice = 14000, cut = 0.05 })
eq("sell mats 17g10s", r.sellMats, 171000)
eq("craft 19g95s", r.craft, 199500)
eq("diff 2g85s", r.diff, 28500)
eq("pct 17%", math.floor(r.pct * 100 + 0.5), 17)

-- Limiting reagent and vendor cost
local hood = {
  { itemID = 1, need = 2, have = 9, price = 11500 },
  { itemID = 2, need = 2, have = 10, price = 50, isVendor = true },
  { itemID = 3, need = 1, have = 12, price = 20, isVendor = true },
}
eq("max crafts limited by bolts", Calc.MaxCrafts(hood), 4)
r = Calc.Compare({ reagents = hood, crafts = 4, yield = 1, outPrice = 39000, cut = 0.05 })
eq("vendor cost", r.vendorCost, 480)
eq("hood sell mats", r.sellMats, 87400)
eq("hood craft", r.craft, 148200 - 480)
eq("minimum tip", r.minimumTip, 87400 + 480)

-- Goblin cut and missing prices
r = Calc.Compare({ reagents = { { itemID = 9, need = 1 } }, crafts = 3, outPrice = 100, cut = 0.15 })
eq("missing price listed", r.missing[1], 9)
eq("goblin craft", r.craft, 255)
r = Calc.Compare({ reagents = silk, crafts = 15, cut = 0.05 })
eq("no output price -> no verdict", r.diff, nil)
eq("zero crafts", Calc.MaxCrafts({ { need = 4, have = 3 } }), 0)

-- Money formatting and parsing
eq("fmt 1g05s", Calc.FormatMoney(10500), "1g 05s")
eq("fmt 30s", Calc.FormatMoney(3000), "30s")
eq("fmt 12c", Calc.FormatMoney(12), "12c")
eq("fmt 1s 5c", Calc.FormatMoney(105), "1s 5c")
eq("fmt neg", Calc.FormatMoney(-28500), "-2g 85s")
eq("fmt 0", Calc.FormatMoney(0), "0c")
eq("parse 1.5", Calc.ParseMoney("1.5"), 15000)
eq("parse 1g 20s", Calc.ParseMoney("1g 20s"), 12000)
eq("parse 30s", Calc.ParseMoney("30s"), 3000)
eq("parse own format (copper dropped when gold shown)", Calc.ParseMoney(Calc.FormatMoney(123456)), 123400)
eq("parse empty", Calc.ParseMoney(""), nil)
eq("parse junk", Calc.ParseMoney("abc"), nil)

-- Best use of a material: gain per unit
local one = Calc.Compare({ reagents = silk, crafts = 1, yield = 1, outPrice = 14000, cut = 0.05 })
eq("per-unit gain bolt (4 silk)", Calc.PerUnitGain(one, 4), 1900 / 4)
eq("per-unit gain no output price", Calc.PerUnitGain(Calc.Compare({ reagents = silk, crafts = 1 }), 4), nil)
eq("per-unit gain zero need", Calc.PerUnitGain(one, 0), nil)

-- ===== Audit: every case worked out by hand =====
-- Vendor supplies: cost paid only when crafting, never limit crafts, never "sold"
do
  local rs = {
    { itemID = 1, need = 3, have = 7, price = 2000 },             -- AH mat
    { itemID = 2, need = 1, have = 0, price = 10, isVendor = true }, -- coarse thread, none held
  }
  eq("vendor item with 0 held doesn't limit", Calc.MaxCrafts({ rs[1] }), 2)
  local r = Calc.Compare({ reagents = rs, crafts = 2, yield = 1, outPrice = 9000, cut = 0.05 })
  -- mats: 2*3*2000 = 12000 * 0.95 = 11400; supplies: 2*1*10 = 20
  -- craft: 2*9000 = 18000 * 0.95 = 17100 - 20 = 17080; diff = 5680
  eq("audit sellMats", r.sellMats, 11400)
  eq("audit vendorCost", r.vendorCost, 20)
  eq("audit craft", r.craft, 17080)
  eq("audit diff", r.diff, 5680)
  eq("audit pct 49.8%", math.floor(r.pct * 1000 + 0.5), 498)
  eq("audit certain", r.certain, true)
  eq("audit enchant tip", r.minimumTip, 11420)
end
-- Fractional vendor price (stack of 5 for 1c each... e.g. 0.2c per unit)
do
  local r = Calc.Compare({ reagents = { { itemID = 2, need = 3, price = 0.2, isVendor = true } }, crafts = 7, outPrice = 100, cut = 0.05 })
  -- 21 units * 0.2 = 4.2c -> 4c; craft 7*100*0.95 = 665 - 4 = 661
  eq("fractional vendor cost rounds once", r.vendorCost, 4)
  eq("fractional vendor craft", r.craft, 661)
  eq("all-vendor mats: sellMats 0", r.sellMats, 0)
  eq("all-vendor mats: diff = craft", r.diff, 661)
  eq("all-vendor mats: no pct", r.pct, nil)
end
-- Mats with no AH price fall back to the vendor sell price: no AH cut on those
do
  local r = Calc.Compare({ reagents = {
      { itemID = 1, need = 1, price = 100 },
      { itemID = 3, need = 2, price = 25, noCut = true } }, crafts = 3, outPrice = 1000, cut = 0.05 })
  -- AH: 3*100*0.95 = 285; vendor-sell: 3*2*25 = 150 (no cut) -> 435
  eq("no cut on vendor-sell mats", r.sellMats, 435)
end
-- Crafted item with only a vendor sell price: no AH cut
do
  local r = Calc.Compare({ reagents = {}, crafts = 4, outPrice = 250, outNoCut = true, cut = 0.05 })
  eq("no cut on vendor-sell output", r.craft, 1000)
end
-- Yield: average of min and max (e.g. 1-2 per craft = 1.5)
do
  local r = Calc.Compare({ reagents = {}, crafts = 4, yield = 1.5, outPrice = 1000, cut = 0.05 })
  eq("yield 1.5 x 4 crafts = 6 items", r.craft, 5700)
end
-- Goblin AH 15%
do
  local r = Calc.Compare({ reagents = { { itemID = 1, need = 1, price = 1000 } }, crafts = 1, outPrice = 2000, cut = 0.15 })
  eq("goblin sellMats", r.sellMats, 850)
  eq("goblin craft", r.craft, 1700)
end
-- Disenchanting beats selling the crafted item: verdict uses the better route
do
  local r = Calc.Compare({ reagents = { { itemID = 1, need = 2, price = 500 } }, crafts = 1, outPrice = 800, dePrice = 1500, cut = 0.05 })
  -- sell mats 950; craft 760; DE 1425 -> best = DE, diff = 475
  eq("DE route chosen", r.bestRoute, "disenchant")
  eq("DE diff", r.diff, 475)
  eq("craft still reported", r.craft, 760)
  r = Calc.Compare({ reagents = { { itemID = 1, need = 2, price = 500 } }, crafts = 1, dePrice = 1500, cut = 0.05 })
  eq("DE only (no item price)", r.diff, 475)
end
-- A reagent without a price: selling the mats is worth MORE than shown
do
  local rs = { { itemID = 1, need = 1, price = 1000 }, { itemID = 9, need = 1 } }
  local r = Calc.Compare({ reagents = rs, crafts = 1, outPrice = 3000, cut = 0.05 })
  eq("missing: gain not certain", r.certain, false)
  eq("missing: upper bound", r.diff, 2850 - 950)
  r = Calc.Compare({ reagents = rs, crafts = 1, outPrice = 500, cut = 0.05 })
  eq("missing: a loss is still certain", r.certain, true)
  eq("missing: loss", r.diff, 475 - 950)
end
-- Zero crafts
do
  local r = Calc.Compare({ reagents = { { itemID = 1, need = 1, price = 1000 } }, crafts = 0, outPrice = 3000, cut = 0.05 })
  eq("zero crafts: all zero", r.sellMats + r.craft + r.diff, 0)
end
-- Randomised cross-check against a second, independent formula
do
  math.randomseed(42)
  local bad = 0
  for _ = 1, 20000 do
    local cut = math.random() < 0.5 and 0.05 or 0.15
    local rs, gross, net, vc, missing = {}, 0, 0, 0, false
    for k = 1, math.random(1, 5) do
      local need = math.random(1, 20)
      local kind = math.random(1, 10)
      local row = { itemID = k, need = need, have = math.random(0, 200) }
      if kind <= 2 then row.isVendor = true; row.price = math.random(1, 5000) / (math.random() < 0.3 and 20 or 1)
      elseif kind == 3 then missing = true
      elseif kind == 4 then row.price = math.random(1, 500); row.noCut = true
      else row.price = math.random(1, 500000) end
      table.insert(rs, row)
    end
    local crafts, yield = math.random(0, 50), ({ 1, 1, 1.5, 2, 3 })[math.random(1, 5)]
    local outP = math.random() < 0.9 and math.random(1, 2000000) or nil
    local deP = math.random() < 0.3 and math.random(1, 2000000) or nil
    local r = Calc.Compare({ reagents = rs, crafts = crafts, yield = yield, outPrice = outP, dePrice = deP, cut = cut })
    -- independent: whole-number copper sums, then cut, rounding half up
    for _, row in ipairs(rs) do
      if row.isVendor then vc = vc + crafts * row.need * row.price
      elseif row.price then
        if row.noCut then net = net + crafts * row.need * row.price
        else gross = gross + crafts * row.need * row.price end
      end
    end
    local sm = math.floor(gross * (1 - cut) + net + 0.5)
    vc = math.floor(vc + 0.5)
    local cr = outP and (math.floor(crafts * yield * outP * (1 - cut) + 0.5) - vc)
    local de = deP and (math.floor(crafts * yield * deP * (1 - cut) + 0.5) - vc)
    local best = cr and de and math.max(cr, de) or cr or de
    local diff = best and best - sm
    local certain = not missing or (diff ~= nil and diff < 0)
    local maxc
    for _, row in ipairs(rs) do
      if not row.isVendor then
        local n = math.floor(row.have / row.need)
        if not maxc or n < maxc then maxc = n end
      end
    end
    local limiting = {}
    for _, row in ipairs(rs) do if not row.isVendor then table.insert(limiting, row) end end
    if math.abs(r.sellMats - sm) > 1 or r.vendorCost ~= vc or r.craft ~= cr or r.disenchant ~= de
      or (diff and math.abs(r.diff - diff) > 1) or (diff == nil) ~= (r.diff == nil) or r.certain ~= certain
      or Calc.MaxCrafts(limiting) ~= (maxc or 0) then
      bad = bad + 1
      if bad < 4 then print("  mismatch", r.sellMats, sm, r.craft, cr, r.diff, diff) end
    end
  end
  eq("20,000 random cases agree with an independent formula (within 1c rounding)", bad, 0)
end

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
