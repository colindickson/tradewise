-- Pure sales math: deposits, sell-through, rates, mail subject patterns, and the
-- leveling planner's cost per point. Run from the craft-or-sell folder: lua5.1 tests/test_sales.lua
local DAY = 86400
local NOW = os.time({ year = 2026, month = 11, day = 25, hour = 12 })
time = function(t) if t then return os.time(t) end return NOW end
CreateFrame = function() return { SetScript = function() end, RegisterEvent = function() end } end
local ns = { SafeRegister = function() end, On = function() end }
assert(loadfile("Tradewise/Sales.lua"))("Tradewise", ns)
assert(loadfile("Tradewise/Leveling.lua"))("Tradewise", ns)
local S, L = ns.Sales, ns.Leveling

local fails = 0
local function check(name, cond)
  print((cond and "ok   " or "FAIL ") .. name)
  if not cond then fails = fails + 1 end
end
local function near(a, b) return a and b and math.abs(a - b) < 1e-9 end

-- Deposits: two postings of 5 (deposit 100 each post = 20 per unit) and 3 (deposit 90 = 30/unit)
local posts = {
  { t = NOW - 5 * DAY, itemID = 1, qty = 5, left = 5, deposit = 100 },
  { t = NOW - 4 * DAY, itemID = 2, qty = 4, left = 4, deposit = 40 },
  { t = NOW - 3 * DAY, itemID = 1, qty = 3, left = 3, deposit = 90 },
}
S.Consume(posts, 1, 4)                        -- 4 sold from the oldest posting
check("sale uses the oldest posting first", posts[1].left == 1 and posts[3].left == 3)
local lost, matched = S.Resolve(posts, 1, 3)  -- 3 expire: 1 from post 1 (20), 2 from post 3 (60)
check("expiry deposit = 1x20 + 2x30 = 80", near(lost, 80) and matched == 3)
check("other items untouched", posts[2].left == 4)
lost, matched = S.Resolve(posts, 1, 5)        -- only 1 unit left open
check("expiry beyond open postings only charges what was posted", near(lost, 30) and matched == 1)
lost = S.Resolve(posts, 9, 2)
check("unknown item loses no recorded deposit", lost == 0)

-- Stats over 14 days
local ev = {
  { t = NOW - 10 * DAY, kind = "sold", itemID = 1, qty = 4, money = 4000 },
  { t = NOW - 6 * DAY, kind = "expired", itemID = 1, qty = 2, deposit = 60 },
  { t = NOW - 2 * DAY, kind = "sold", itemID = 1, qty = 3, money = 3000 },
  { t = NOW - 1 * DAY, kind = "cancelled", itemID = 1, qty = 1, deposit = 20 },
  { t = NOW - 20 * DAY, kind = "sold", itemID = 1, qty = 50, money = 1 },  -- outside the window
  { t = NOW - 1 * DAY, kind = "sold", itemID = 2, qty = 9, money = 9 },    -- another item
}
local st = S.Stats(ev, 1, NOW, 14)
check("sold 7, expired 2, cancelled 1", st.sold == 7 and st.expired == 2 and st.cancelled == 1)
check("sell-through 7/9: a cancel is not a failed sale", near(st.sellThrough, 7 / 9) and st.ran == 9 and st.outcomes == 10)
check("deposits lost 80, 80/7 per sale", st.depositLost == 80 and near(st.lossPerSale, 80 / 7))
check("rate over the 10 days since the first result: 0.7/day", near(st.perDay, 0.7))
check("gross from sales 7000", st.gross == 7000)
st = S.Stats({ { t = NOW - 3600, kind = "sold", itemID = 3, qty = 2, money = 1 } }, 3, NOW, 14)
check("one sale this morning counts over at least a day: 2/day", near(st.perDay, 2))
st = S.Stats({}, 3, NOW, 14)
check("no history: 0/day, no sell-through", st.perDay == 0 and st.sellThrough == nil and st.lossPerSale == nil)

-- Time listed: the wait before the first sale counts, days with nothing listed don't
do
  local P = {
    { t = NOW - 10 * DAY, itemID = 5, qty = 3, left = 0, dur = 2 * DAY, closed = NOW - 9 * DAY },
    { t = NOW - 6 * DAY, itemID = 5, qty = 3, left = 0, dur = 2 * DAY },          -- ran its full 2 days
    { t = NOW - 5 * DAY, itemID = 5, qty = 2, left = 2, dur = 2 * DAY },          -- overlaps the one before
    { t = NOW - 20 * DAY, itemID = 5, qty = 1, left = 0, dur = 2 * DAY },         -- outside the window
    { t = NOW - 3 * DAY, itemID = 6, qty = 1, left = 1 },                         -- another item
  }
  check("listed days: 1 + (6 to 3 days ago) = 4", near(S.Exposure(P, 5, NOW, 14), 4))
  check("a posting with no duration runs 2 days", near(S.Exposure(P, 6, NOW, 14), 2))
  local E = {
    { t = NOW - 9 * DAY, kind = "sold", itemID = 5, qty = 3 },
    { t = NOW - 4 * DAY, kind = "sold", itemID = 5, qty = 3 },
  }
  local s5 = S.Stats(E, 5, NOW, 14, P)
  check("6 sold over 4 days listed: 1.5 a day", near(s5.perDay, 1.5) and near(s5.listedDays, 4))
  -- the analysis's example: 6 sales in 10 days listed read 1.0/day from the first sale; really 0.6/day
  local P2 = { { t = NOW - 10 * DAY, itemID = 7, qty = 6, left = 0, dur = 10 * DAY } }
  local E2 = {}
  for i = 1, 6 do E2[i] = { t = NOW - (7 - i) * DAY, kind = "sold", itemID = 7, qty = 1 } end
  check("old rate from the first sale: 1.0/day", near(S.Stats(E2, 7, NOW, 14).perDay, 1.0))
  check("rate per day listed: 0.6/day", near(S.Stats(E2, 7, NOW, 14, P2).perDay, 0.6))
end

-- Sales close their postings and carry the asking price for the realised price
do
  local P = { { t = NOW - 2 * DAY, itemID = 8, qty = 2, left = 2, ask = 1000 },
              { t = NOW - DAY, itemID = 8, qty = 2, left = 2, ask = 900 } }
  local ask, matched = S.Consume(P, 8, 3, NOW)
  check("ask is the matched units' average: (2x1000 + 900) / 3", near(ask, 2900 / 3) and matched == 3)
  check("emptied posting is closed at the sale", P[1].closed == NOW and P[2].closed == nil)
  local Pn = { { t = NOW, itemID = 8, qty = 1, left = 1 } }
  check("no ask recorded: no ask", S.Consume(Pn, 8, 1, NOW) == nil)
  local E = {
    { t = NOW - DAY, kind = "sold", itemID = 8, qty = 2, bid = 1860, ask = 1000 },  -- 0.93
    { t = NOW - DAY, kind = "sold", itemID = 8, qty = 1, bid = 950, ask = 1000 },   -- 0.95
    { t = NOW - DAY, kind = "sold", itemID = 8, qty = 1, bid = 900, ask = 1000 },   -- 0.90
    { t = NOW - DAY, kind = "sold", itemID = 8, qty = 1, bid = 900 },               -- no ask: skipped
  }
  local ratio, n = S.Realization(E, 8, NOW, 30)
  check("realised price: median 0.93 of 3 sales", near(ratio, 0.93) and n == 3)
  check("fewer than 3 sales: no ratio", S.Realization({ E[1], E[2] }, 8, NOW, 30) == nil)
  E[1].bid, E[2].bid, E[3].bid = 200, 100, 100
  check("ratio kept within 0.5-1.5", S.Realization(E, 8, NOW, 30) == 0.5)
end

-- Expected relisting cost per sale: deposit x (1 - p) / p
do
  check("own losses once you've sold 3", S.RelistCost({ sold = 4, lossPerSale = 25, ran = 5, sellThrough = 0.8 }, 100) == 25)
  check("from sell-through: 100 x (1 - 0.5) / 0.5 = 100", near(S.RelistCost({ sold = 2, ran = 4, sellThrough = 0.5 }, 100), 100))
  check("too little data: nil", S.RelistCost({ sold = 1, ran = 2, sellThrough = 0.5 }, 100) == nil)
  check("never sold: nil", S.RelistCost({ sold = 0, ran = 5, sellThrough = 0 }, 100) == nil)
end

-- Your share of market sales
do
  local sh, assumed = S.Share(5, 20, 0.25)
  check("5 of 20 listed: 25%", near(sh, 0.25) and not assumed)
  sh, assumed = S.Share(0, 20, 0.3)
  check("nothing listed: the assumed share", sh == 0.3 and assumed)
  check("listed more than the last scan saw: 100%", S.Share(8, 5) == 1)
end

-- Auction durations
check("durations: enum, hours and minutes", S.DurationOf(1) == 12 * 3600 and S.DurationOf(3) == 48 * 3600
  and S.DurationOf(24) == 24 * 3600 and S.DurationOf(2880) == 48 * 3600 and S.DurationOf(nil) == nil)

-- Market rate from daily quantities
local pts = {}
for d = 100, 107 do table.insert(pts, { day = d, qty = 50 - (d - 100) * 3 }) end -- drops 3 a day
check("steady 3/day drop", near(S.MarketRate(pts, 107, 14), 3))
pts = { { day = 100, qty = 10 }, { day = 101, qty = 30 }, { day = 102, qty = 25 }, { day = 103, qty = 25 }, { day = 104, qty = 20 } }
check("restocks don't count as negative sales: (0+5+0+5)/4", near(S.MarketRate(pts, 104, 14), 2.5))
pts = { { day = 100, qty = 10 }, { day = 102, qty = 4 }, { day = 103, qty = 4 }, { day = 104, qty = 4 }, { day = 105, qty = 2 } }
check("a 2-day gap is spread over its days: (3+0+0+2)/4", near(S.MarketRate(pts, 105, 14), 1.25))
pts = { { day = 100, qty = 10 }, { day = 101, qty = 8 }, { day = 102, qty = 6 } }
check("too few scan days: no estimate", S.MarketRate(pts, 102, 14) == nil)
pts = { { day = 80, qty = 90 }, { day = 81, qty = 10 }, { day = 100, qty = 5 }, { day = 101, qty = 4 }, { day = 102, qty = 3 }, { day = 103, qty = 2 }, { day = 104, qty = 1 } }
check("old days and long gaps ignored: 1/day", near(S.MarketRate(pts, 104, 14), 1))

-- Mail subjects
local p = S.PatternFrom("Auction successful: %s")
check("sold pattern", ("Auction successful: Camp Chair"):match(p) == "Camp Chair")
p = S.PatternFrom("Auction expired: %s")
check("expired pattern keeps (5)", ("Auction expired: Silk Cloth (5)"):match(p) == "Silk Cloth (5)")
p = S.PatternFrom("Auction cancelled: %s")
check("pattern doesn't match other mail", ("Re: Auction cancelled: x"):match(p) == nil)
p = S.PatternFrom("Vente aux enchères réussie : %s")
check("localised subject with special characters", ("Vente aux enchères réussie : Bol à poisson"):match(p) == "Bol à poisson")

-- Leveling: cost per point
local per, net, pts2 = L.CostPerPoint(0, 1, 1000, 100, 300)
check("orange: (1000 + 100 - 300) / 1 = 800", per == 800 and net == 800 and pts2 == 1)
per = L.CostPerPoint(1, 1, 1000, 0, nil)
check("yellow 75%: 1000 / 0.75", near(per, 1000 / 0.75))
per = L.CostPerPoint(2, 1, 100, 0, 0)
check("green 25%: 400", near(per, 400))
per, net, pts2 = L.CostPerPoint(3, 1, 100, 0, 0)
check("grey: no points, no cost per point", per == nil and pts2 == 0)
per = L.CostPerPoint(0, 2, 1000, 0, 0)
check("a recipe worth 2 points halves the cost", per == 500)
per = L.CostPerPoint(0, 1, 100, 0, 400)
check("a craft that sells for more than its mats is a gain per point", per == -300)

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
