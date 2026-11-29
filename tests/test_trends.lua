-- Run: lua5.1 tests/test_trends.lua (from the craft-or-sell folder)
local T = dofile("Tradewise/Trends.lua")
local fails = 0
local function ok(name, cond, extra)
  if cond then print("ok   " .. name) else fails = fails + 1; print("FAIL " .. name .. " " .. tostring(extra or "")) end
end

-- 28 days, flat 1g except Saturdays and Sundays at 1g 20s (weekday 1 = Sun, 7 = Sat)
local points = {}
for d = 1, 28 do
  local wd = (d % 7) + 1
  local price = (wd == 1 or wd == 7) and 12000 or 10000
  table.insert(points, { day = 1000 + d, weekday = wd, price = price })
end
local a = T.Analyze(points, 12000)
ok("28 days counted", a.days == 28, a.days)
ok("median 1g", a.median == 10000, a.median)
ok("today +20%", math.abs(a.vsMedian - 0.2) < 1e-9, a.vsMedian)
ok("best day is Sat or Sun", a.best == 1 or a.best == 7, a.best)
ok("worst day is a weekday", a.worst >= 2 and a.worst <= 6, a.worst)
ok("spread about 20%", a.spread > 0.15 and a.spread < 0.25, a.spread)
for _, l in ipairs(T.Describe(a)) do print("     " .. l[1]) end

-- Steady rise of 1% a day: no weekday effect should be claimed
points = {}
for d = 1, 28 do table.insert(points, { day = d, weekday = (d % 7) + 1, price = math.floor(10000 * (1.01 ^ d)) }) end
a = T.Analyze(points, nil)
ok("rising trend detected", a.trend and a.trend > 0.05, a.trend)
ok("rise is not a weekday pattern", (a.spread or 0) < 0.05, a.spread)
for _, l in ipairs(T.Describe(a)) do print("     " .. l[1]) end

-- Too little data
a = T.Analyze({ { day = 1, weekday = 2, price = 100 }, { day = 2, weekday = 3, price = 120 } }, 90)
ok("no weekday claim with 2 days", a.best == nil)
local d = T.Describe(a)
ok("says it needs more days", d[#d][1]:find("need 14%+ days"), d[#d][1])

-- ToDaily keeps the lowest price per day
local daily = T.ToDaily({ { t = 10, price = 50 }, { t = 20, price = 40 }, { t = 90000, price = 70 } },
  function(t) return math.floor(t / 86400), 1 end)
ok("two days", #daily == 2)
ok("lowest of the day", daily[1].price == 40)

-- Candles: Auctionator ranges plus the addon's own log
do
  local dayOf = function(t) return math.floor(t / 100) end
  local cs = T.Candles({ [1] = { 90, 120, 30 }, [2] = { 100, 100, 12 } },
    { { t = 200, price = 110 }, { t = 250, price = 95 }, { t = 290, price = 105 }, { t = 310, price = 80 } }, dayOf)
  ok("three days of candles", #cs == 3)
  ok("range-only day", cs[1].day == 1 and not cs[1].full and cs[1].l == 90 and cs[1].h == 120 and cs[1].qty == 30)
  ok("open and close from the log", cs[2].full and cs[2].o == 110 and cs[2].c == 105)
  ok("high/low merge log and Auctionator", cs[2].l == 95 and cs[2].h == 110 and cs[2].qty == 12)
  ok("log-only day", cs[3].full and cs[3].o == 80 and cs[3].c == 80 and not cs[3].qty)
end

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
