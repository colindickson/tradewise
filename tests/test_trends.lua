-- Run: lua5.1 tests/test_trends.lua (from the repo root)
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
ok("a clean weekend effect passes the shuffle test", a.significant, a.weekdayP)
for _, l in ipairs(T.Describe(a)) do print("     " .. l[1]) end

local short = T.Short(a)
ok("short line: weekend pattern", short and short:find("best day", 1, true), short)
print("     short: " .. tostring(short))

-- Steady rise of 1% a day: no weekday effect should be claimed
points = {}
for d = 1, 28 do table.insert(points, { day = d, weekday = (d % 7) + 1, price = math.floor(10000 * (1.01 ^ d)) }) end
a = T.Analyze(points, nil)
ok("rising trend detected", a.trend and a.trend > 0.05 and a.trendSignificant, a.trend)
ok("rise is not a weekday pattern", not a.significant, a.spread)
for _, l in ipairs(T.Describe(a)) do print("     " .. l[1]) end

-- Too little data
a = T.Analyze({ { day = 1, weekday = 2, price = 100 }, { day = 2, weekday = 3, price = 120 } }, 90)
ok("no weekday claim with 2 days", a.best == nil)
local d = T.Describe(a)
ok("says it needs more days", d[#d][1]:find("need 14%+ days"), d[#d][1])
ok("nothing stands out: no short line", T.Short({ days = 2, vsMedian = 0.01, level = "normal" }) == nil)
ok("no data: no short line", T.Short(nil) == nil and T.Short({ days = 0 }) == nil)
local s2, c2 = T.Short({ days = 10, vsMedian = -0.12, level = "low" })
ok("low price in a few words, red", s2 == "Price low (-12%)" and c2[1] > 0.9, s2)

-- ToDaily: the median of a day's logged samples (so scanning more often doesn't make a day
-- look cheap); a once-a-day lowest price only when nothing was logged that day
local dayOf = function(t) return math.floor(t / 86400), 1 end
local daily = T.ToDaily({ { t = 10, price = 50 }, { t = 20, price = 40 }, { t = 30, price = 90 },
  { t = 40, price = 10, daily = true }, { t = 90000, price = 70, daily = true }, { t = 90001, price = 60, daily = true } }, dayOf)
ok("two days", #daily == 2)
ok("median of the day's logged samples", daily[1].price == 50, daily[1].price)
ok("lowest daily price when nothing was logged", daily[2].price == 60, daily[2].price)

-- Robust z-score: distance from the median in usual daily swings
do
  local prices = {}
  for i = 1, 20 do prices[i] = (i % 2 == 0) and 11000 or 9000 end -- swings of about 10%
  local z = T.RobustZ(prices, 12000)
  ok("z of a price 20% up with +-10% swings is about 1.3 (swing = 1.48 x MAD)", z and z > 1.15 and z < 1.4, z)
  z = T.RobustZ({ 100, 100, 100, 100, 100, 100, 100 }, 103)
  ok("flat prices use the 2% swing floor", z and math.abs(z - math.log(1.03) / 0.02) < 1e-9, z)
  local a = T.Analyze((function()
    local pts = {}
    for d = 1, 20 do pts[d] = { day = d, weekday = (d % 7) + 1, price = prices[d] } end
    return pts
  end)(), 10500)
  ok("+5% with 10% swings is normal, not high", a.level == "normal", a.level)
end

-- Sparkline change uses three days at each end, so one odd endpoint doesn't swing it
ok("change ignores a single odd last day", math.abs(T.Change({ 100, 100, 100, 100, 100, 100, 150 })) < 1e-9)
ok("change sees a real move", math.abs(T.Change({ 100, 100, 100, 110, 120, 120, 120 }) - 0.2) < 1e-9)

-- Margin risk
do
  local r = T.MarginRisk({ 100, -50, 200, 150 })
  ok("hit rate 3 of 4", r.paid == 3 and math.abs(r.hitRate - 0.75) < 1e-9)
  ok("mean and ratio", math.abs(r.mean - 100) < 1e-9 and r.ratio and r.ratio > 0)
end

-- Half-life of mean reversion: a series that halves its distance from normal each day
do
  local pts, dev = {}, 0.4
  for d = 1, 30 do
    if d % 6 == 1 then dev = (d % 12 == 1) and 0.4 or -0.4 end
    table.insert(pts, { day = d, price = 10000 * math.exp(dev) })
    dev = dev * 0.5
  end
  local hl, phi = T.HalfLife(pts)
  ok("half-life about 1 day", hl and hl > 0.7 and hl < 1.4, tostring(hl) .. " " .. tostring(phi))
  local trend = {}
  for d = 1, 30 do trend[d] = { day = d, price = 10000 * 1.05 ^ d } end
  local slow = T.HalfLife(trend)
  ok("a steady climb is not a quick reversion", slow == nil or slow > T.BUY_HALF_LIFE, slow)
end

-- Simulated noise with no real pattern: claims must be rare (the old fixed 5% bar
-- claimed a weekday pattern in about 99% of runs and a weekly move in about 45%)
do
  local rand = T.Rng(12345)
  local function unif() return (rand(1073741823) - 0.5) / 1073741823 end
  local function gauss() return math.sqrt(-2 * math.log(unif())) * math.cos(2 * math.pi * unif()) end
  local function sim(noise, weekend, scansOnTuesday)
    local samples = {}
    for d = 1, 28 do
      local wd = (d % 7) + 1
      local base = 10000 * ((weekend and (wd == 1 or wd == 7)) and 1.2 or 1)
      for _ = 1, (scansOnTuesday and wd == 3) and 4 or 1 do
        table.insert(samples, { t = d, wd = wd, price = base * math.exp(noise * gauss()) })
      end
    end
    return T.Analyze(T.ToDaily(samples, function(t) return t, (t % 7) + 1 end), nil)
  end
  local RUNS = 200
  local weekday, trend, tuesday, found = 0, 0, 0, 0
  for _ = 1, RUNS do
    local a = sim(0.10)
    if a.significant then weekday = weekday + 1 end
    if a.trendSignificant then trend = trend + 1 end
    a = sim(0.10, false, true)
    if a.significant and a.worst == 3 then tuesday = tuesday + 1 end
    a = sim(0.05, true)
    if a.significant and (a.best == 1 or a.best == 7) then found = found + 1 end
  end
  ok("no real weekday effect: claimed in under 10% of runs", weekday / RUNS < 0.10, weekday / RUNS)
  ok("no real trend: claimed in under 10% of runs", trend / RUNS < 0.10, trend / RUNS)
  ok("Tuesday scanned 4x: not called cheapest in over 10% of runs", tuesday / RUNS < 0.10, tuesday / RUNS)
  ok("a real +20% weekend with 5% noise is found in over 80% of runs", found / RUNS > 0.80, found / RUNS)
  print(("     false alarms: weekday %.1f%%, trend %.1f%%, Tuesday %.1f%%; weekend found %.1f%%"):format(
    weekday / RUNS * 100, trend / RUNS * 100, tuesday / RUNS * 100, found / RUNS * 100))
end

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
