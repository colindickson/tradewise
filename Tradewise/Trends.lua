-- Price trends: Auctionator's own daily price history plus a finer-grained log this
-- addon keeps, analysed for "is today's price high or low" and weekday patterns.
-- The analysis functions take plain data and never call the WoW API, so they can be
-- tested outside the game.
--
-- Prices wobble from day to day, so every claim here is measured against that wobble:
--   today vs normal  a robust z-score: how many "usual daily swings" today sits from the
--                    median (the swing is 1.4826 x the median absolute deviation of log
--                    prices, which matches one standard deviation for normal noise)
--   weekday pattern  per-weekday medians, claimed only when a shuffle test says the
--                    weekdays differ more than random weekday labels make them 95% of
--                    the time (and the best and worst differ by at least 3%)
--   7-day trend      the same shuffle test on last week vs the week before
local _, ns = ...
ns = ns or {}
local Trends = {}
ns.Trends = Trends

local DAY = 86400
local WEEKDAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
Trends.WEEKDAYS = WEEKDAYS
Trends.MIN_DAYS_FOR_WEEKDAYS = 14   -- two weeks before any weekday claim
Trends.MIN_SAMPLES_PER_WEEKDAY = 2
Trends.MIN_DAYS_FOR_Z = 7           -- below this, today vs normal falls back to +-10%
Trends.Z_LEVEL = 1.5                -- |z| at or above this is "high" / "low"
Trends.MIN_SWING = 0.02             -- floor on the daily swing (log), so flat prices don't divide by 0
Trends.SHUFFLES = 200               -- permutations per shuffle test
Trends.ALPHA = 0.05                 -- claim a trend when fewer than 5% of shuffles beat it
-- Weekday claims use a stricter bar: dividing each day by the median of the 7 days around
-- it (to remove trends) makes neighbouring days slightly dependent, so a nominal 5% test
-- raised false alarms to 8-10% in simulation. At 2% they stay near 4%.
Trends.WEEKDAY_ALPHA = 0.02
Trends.MIN_WEEKDAY_SPREAD = 0.03    -- and the best and worst weekday differ by at least 3%
Trends.MIN_TREND = 0.05             -- a "last 7 days" move must also be at least 5%
Trends.LOG_KEEP_DAYS = 120

local function median(list)
  if #list == 0 then return nil end
  local s = {}
  for i, v in ipairs(list) do s[i] = v end
  table.sort(s)
  local n = #s
  if n % 2 == 1 then return s[(n + 1) / 2] end
  return (s[n / 2] + s[n / 2 + 1]) / 2
end
Trends.Median = median

-- Small deterministic random numbers (Park-Miller), so the shuffle test gives the same
-- answer every time it sees the same prices (no flicker between tooltips) and the
-- game's math.random state is left alone.
local function rng(seed)
  local s = math.floor(math.abs(seed or 1)) % 2147483646 + 1
  return function(n)
    s = (s * 16807) % 2147483647
    return s % n + 1
  end
end
Trends.Rng = rng

local function seedOf(values)
  local s = #values
  for i, v in ipairs(values) do s = (s * 31 + math.floor(v * 1000) + i) % 2147483646 end
  return s
end

-- Robust z-score of `current` against a list of prices: (ln p - ln m) / (1.4826 MAD).
-- Returns z, the daily swing (as a log ratio) and the median, or nil.
function Trends.RobustZ(prices, current)
  if not current or current <= 0 or #prices == 0 then return nil end
  local logs = {}
  for _, p in ipairs(prices) do if p > 0 then table.insert(logs, math.log(p)) end end
  if #logs == 0 then return nil end
  local lm = median(logs)
  local dev = {}
  for i, l in ipairs(logs) do dev[i] = math.abs(l - lm) end
  local swing = math.max(Trends.MIN_SWING, 1.4826 * median(dev))
  return (math.log(current) - lm) / swing, swing, math.exp(lm)
end

-- Spread between the highest and lowest per-weekday median of `ratios`
-- (labels[i] = weekday of ratios[i]). Returns spread, medians by weekday, best, worst.
local function weekdaySpread(ratios, labels)
  local groups = {}
  for i, r in ipairs(ratios) do
    local wd = labels[i]
    groups[wd] = groups[wd] or {}
    table.insert(groups[wd], r)
  end
  local meds, best, worst = {}, nil, nil
  for wd = 1, 7 do
    local g = groups[wd]
    if g and #g >= Trends.MIN_SAMPLES_PER_WEEKDAY then
      meds[wd] = { ratio = median(g), n = #g }
      if not best or meds[wd].ratio > meds[best].ratio then best = wd end
      if not worst or meds[wd].ratio < meds[worst].ratio then worst = wd end
    end
  end
  if not best or best == worst then return nil, meds end
  return meds[best].ratio - meds[worst].ratio, meds, best, worst
end

-- How strongly the weekday groups differ, for the shuffle test: the Kruskal-Wallis
-- statistic, sum over weekdays of n x (mean rank - overall mean rank)^2. It uses every
-- weekday rather than only the best and worst, and ranks keep one odd day from
-- dominating. ranks: rank of each ratio (ties averaged).
local function groupStat(ranks, labels)
  local sum, cnt = {}, {}
  for i, r in ipairs(ranks) do
    local wd = labels[i]
    sum[wd] = (sum[wd] or 0) + r
    cnt[wd] = (cnt[wd] or 0) + 1
  end
  local mid = (#ranks + 1) / 2
  local h = 0
  for wd, n in pairs(cnt) do h = h + n * (sum[wd] / n - mid) ^ 2 end
  return h
end

local function ranksOf(values)
  local idx = {}
  for i = 1, #values do idx[i] = i end
  table.sort(idx, function(a, b) return values[a] < values[b] end)
  local ranks, i = {}, 1
  while i <= #idx do
    local j = i
    while j < #idx and values[idx[j + 1]] == values[idx[i]] do j = j + 1 end
    for k = i, j do ranks[idx[k]] = (i + j) / 2 end
    i = j + 1
  end
  return ranks
end

-- Shuffle test: the share of random relabellings whose statistic is at least the real
-- one. stat(labels) -> number or nil. Returns a p-value in (0, 1].
local function shuffleTest(labels, real, stat, seed)
  local rand = rng(seed)
  local perm = {}
  for i, v in ipairs(labels) do perm[i] = v end
  local beats = 0
  for _ = 1, Trends.SHUFFLES do
    for i = #perm, 2, -1 do
      local j = rand(i)
      perm[i], perm[j] = perm[j], perm[i]
    end
    local s = stat(perm)
    if s and s >= real - 1e-12 then beats = beats + 1 end
  end
  return (beats + 1) / (Trends.SHUFFLES + 1)
end
Trends.ShuffleTest = shuffleTest

-- Change between the start and end of a short price series (the 7-day sparklines),
-- from the median of the first and last three points rather than two single noisy
-- days. values: prices in day order. Returns a ratio - 1, or nil.
function Trends.Change(values)
  local n = #values
  if n < 2 then return nil end
  local k = math.max(1, math.min(3, math.floor(n / 2)))
  local a, b = {}, {}
  for i = 1, k do a[i] = values[i]; b[i] = values[n - k + i] end
  local first, last = median(a), median(b)
  if not first or first <= 0 then return nil end
  return last / first - 1
end

-- points: list of { day = <integer day number>, weekday = 1..7 (1 = Sunday), price = copper }
-- one point per day (see ToDaily).
-- current: today's price (copper) or nil. Pass only an auction price: a typed price or a
-- vendor's buy-back price says nothing about where the market sits.
-- Returns {
--   days, median,
--   vsMedian (today / median - 1), z (robust z-score), swing (usual daily swing, log),
--   level ("high" | "low" | "normal"),
--   weekdays = {[1..7] = {ratio (median), n}}, best, worst, spread,
--   weekdayP (shuffle test), significant (a weekday pattern worth claiming),
--   trend (last 7 days vs the 7 before), trendP, trendSignificant }
function Trends.Analyze(points, current)
  local out = { days = #points }
  if #points == 0 then return out end
  local prices = {}
  for i, p in ipairs(points) do prices[i] = p.price end
  out.median = median(prices)
  if current and out.median and out.median > 0 then
    out.vsMedian = current / out.median - 1
    if #prices >= Trends.MIN_DAYS_FOR_Z then
      out.z, out.swing = Trends.RobustZ(prices, current)
    end
    if out.z then
      out.level = out.z >= Trends.Z_LEVEL and "high" or (out.z <= -Trends.Z_LEVEL and "low" or "normal")
    else
      out.level = out.vsMedian >= 0.1 and "high" or (out.vsMedian <= -0.1 and "low" or "normal")
    end
  end

  -- Trend: median of the last 7 days vs the 7 before that, kept only when it beats
  -- what shuffling the 14 days between the two weeks gives.
  local maxDay = -math.huge
  for _, p in ipairs(points) do if p.day > maxDay then maxDay = p.day end end
  local both, side = {}, {}
  for _, p in ipairs(points) do
    if p.day > maxDay - 7 then table.insert(both, p.price); table.insert(side, 1)
    elseif p.day > maxDay - 14 then table.insert(both, p.price); table.insert(side, 0) end
  end
  local function trendOf(labels)
    local r, b = {}, {}
    for i, v in ipairs(both) do if labels[i] == 1 then table.insert(r, v) else table.insert(b, v) end end
    if #r < 3 or #b < 3 then return nil end
    local mr, mb = median(r), median(b)
    if not mb or mb <= 0 then return nil end
    return mr / mb - 1
  end
  out.trend = trendOf(side)
  if out.trend then
    local real = math.abs(out.trend)
    out.trendP = shuffleTest(side, real, function(l) local t = trendOf(l); return t and math.abs(t) end, seedOf(both))
    out.trendSignificant = out.trendP < Trends.ALPHA and real >= Trends.MIN_TREND
  end

  -- Weekday pattern: each day's price relative to the median of the 7 days around it,
  -- so a steady rise or fall doesn't look like a weekday effect; then the median of
  -- those ratios per weekday, so one odd day can't make a weekday.
  if #points >= Trends.MIN_DAYS_FOR_WEEKDAYS then
    local byDay = {}
    for _, p in ipairs(points) do byDay[p.day] = p.price end
    local ratios, labels = {}, {}
    for _, p in ipairs(points) do
      local window = {}
      for d = p.day - 3, p.day + 3 do if byDay[d] then table.insert(window, byDay[d]) end end
      local m = median(window)
      if m and m > 0 and #window >= 4 then
        table.insert(ratios, p.price / m)
        table.insert(labels, p.weekday)
      end
    end
    local spread, meds, best, worst = weekdaySpread(ratios, labels)
    out.weekdays = meds
    if spread then
      out.best, out.worst, out.spread = best, worst, spread
      local ranks = ranksOf(ratios)
      out.weekdayP = shuffleTest(labels, groupStat(ranks, labels), function(l) return groupStat(ranks, l) end, seedOf(ratios))
      out.significant = out.weekdayP < Trends.WEEKDAY_ALPHA and spread >= Trends.MIN_WEEKDAY_SPREAD
    end
  end
  return out
end

-- Collapse price samples into one price per local day.
-- samples: { t = unix time, price, daily = true for a once-a-day lowest price (Auctionator's
-- history) }. A day's lowest price falls the more often you scan, so heavy-scan days would
-- look cheap: a day with logged samples uses their median instead, and a day's single
-- lowest price is used only when nothing else was logged that day.
-- dayOf(t) returns day number and weekday; injected so tests don't depend on time zones.
function Trends.ToDaily(samples, dayOf)
  local logged, lowest, weekday = {}, {}, {}
  for _, s in ipairs(samples) do
    local d, wd = dayOf(s.t)
    weekday[d] = weekday[d] or wd
    if s.daily then
      if not lowest[d] or s.price < lowest[d] then lowest[d] = s.price end
    else
      logged[d] = logged[d] or {}
      table.insert(logged[d], s.price)
    end
  end
  local points = {}
  for d, wd in pairs(weekday) do
    local price = logged[d] and median(logged[d]) or lowest[d]
    table.insert(points, { day = d, weekday = wd, price = price })
  end
  table.sort(points, function(a, b) return a.day < b.day end)
  return points
end

-- Mean reversion: fit ln p_t - ln m = phi (ln p_{t-1} - ln m) + e over consecutive days
-- and turn phi into a half-life in days. points: ToDaily output. Returns half-life, phi,
-- or nil when the series is too short, doesn't revert (phi <= 0 or >= 1), or has gaps.
function Trends.HalfLife(points)
  if #points < 10 then return nil end
  local prices = {}
  for i, p in ipairs(points) do prices[i] = p.price end
  local m = median(prices)
  if not m or m <= 0 then return nil end
  local lm = math.log(m)
  local sxy, sxx, n = 0, 0, 0
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    if b.day - a.day == 1 and a.price > 0 and b.price > 0 then
      local x, y = math.log(a.price) - lm, math.log(b.price) - lm
      sxy, sxx, n = sxy + x * y, sxx + x * x, n + 1
    end
  end
  if n < 8 or sxx <= 0 then return nil end
  local phi = sxy / sxx
  if phi <= 0 or phi >= 1 then return nil, phi end
  return -math.log(2) / math.log(phi), phi
end

-- Margin series summary for the chart: share of days profitable and margin / its
-- standard deviation (a Sharpe-style ratio). profits: list of copper. Returns
-- { days, paid, hitRate, mean, sd, ratio } or nil.
function Trends.MarginRisk(profits)
  local n = #profits
  if n == 0 then return nil end
  local sum, paid = 0, 0
  for _, p in ipairs(profits) do sum = sum + p; if p > 0 then paid = paid + 1 end end
  local mean = sum / n
  local ss = 0
  for _, p in ipairs(profits) do ss = ss + (p - mean) ^ 2 end
  local sd = n > 1 and math.sqrt(ss / (n - 1)) or 0
  return { days = n, paid = paid, hitRate = paid / n, mean = mean, sd = sd, ratio = sd > 0 and mean / sd or nil }
end

Trends.BUY_Z = -1.5           -- a reagent this far below normal...
Trends.BUY_HALF_LIFE = 7      -- ...that usually recovers within this many days is worth stocking up on

-- Short phrases for tooltips and the panel. Returns a list of { text, r, g, b }.
-- isReagent: the item is a material you craft with (adds the stock-up hint).
function Trends.Describe(a, isReagent)
  local lines = {}
  if not a or a.days == 0 then return lines end
  if a.vsMedian then
    local pct = math.floor(a.vsMedian * 100 + 0.5)
    local word = a.level or "normal"
    local color = word == "high" and { 0.24, 0.81, 0.42 } or (word == "low" and { 0.94, 0.35, 0.31 } or { 0.8, 0.8, 0.8 })
    local why = a.z and (", %.1fx its usual daily swing"):format(math.abs(a.z)) or ""
    table.insert(lines, { ("Today: %+d%% vs %d-day median (%s%s)"):format(pct, a.days, word, why), color[1], color[2], color[3] })
    if isReagent and a.z and a.z <= Trends.BUY_Z and a.halfLife and a.halfLife <= Trends.BUY_HALF_LIFE then
      table.insert(lines, { ("Cheap now, and it usually recovers within %d days: a good time to stock up"):format(
        math.max(1, math.floor(a.halfLife + 0.5))), 0.24, 0.81, 0.42 })
    end
  end
  if a.trend and a.trendSignificant then
    table.insert(lines, { ("Last 7 days %s %d%% vs the week before"):format(a.trend > 0 and "up" or "down",
      math.floor(math.abs(a.trend) * 100 + 0.5)), 0.8, 0.8, 0.8 })
  end
  if a.best and a.significant then
    table.insert(lines, { ("Usually highest %s (+%d%%), lowest %s (%d%%)"):format(
      WEEKDAYS[a.best], math.floor((a.weekdays[a.best].ratio - 1) * 100 + 0.5),
      WEEKDAYS[a.worst], math.floor((a.weekdays[a.worst].ratio - 1) * 100 + 0.5)), 0.8, 0.8, 0.8 })
  elseif a.days < Trends.MIN_DAYS_FOR_WEEKDAYS then
    table.insert(lines, { ("Weekday pattern: need %d+ days of prices, have %d"):format(Trends.MIN_DAYS_FOR_WEEKDAYS, a.days), 0.6, 0.6, 0.6 })
  elseif a.weekdays then
    table.insert(lines, { "No clear weekday pattern (day-to-day noise is bigger)", 0.6, 0.6, 0.6 })
  end
  return lines
end

-- The trend in a few words for the short tooltip ("Price high (+9%), best day Sat"),
-- with its colour, or nil when nothing stands out. Same tests as Describe.
function Trends.Short(a, isReagent)
  if not a or a.days == 0 then return nil end
  local parts, col = {}, { 0.8, 0.8, 0.8 }
  if a.vsMedian and (a.level == "high" or a.level == "low") then
    table.insert(parts, ("Price %s (%+d%%)"):format(a.level, math.floor(a.vsMedian * 100 + 0.5)))
    col = a.level == "high" and { 0.24, 0.81, 0.42 } or { 0.94, 0.35, 0.31 }
  end
  if isReagent and a.z and a.z <= Trends.BUY_Z and a.halfLife and a.halfLife <= Trends.BUY_HALF_LIFE then
    table.insert(parts, "good time to stock up")
    col = { 0.24, 0.81, 0.42 }
  end
  if a.best and a.significant then
    table.insert(parts, (#parts > 0 and "best day " or "Best day to sell: ") .. WEEKDAYS[a.best])
  end
  if #parts == 0 then return nil end
  return table.concat(parts, ", "), col
end

-- Daily candles for the chart window.
-- ranges: { [day] = { low, high, qty } } from Auctionator (one low/high per scanned day).
-- samples: { { t = unix time, price } } from this addon's log, in time order.
-- dayOf(t) -> day number. Returns a list sorted by day of
-- { day, o, h, l, c, qty, full }; o and c (open, close) are only known for days the
-- addon logged, so full = false marks a high/low-only day.
function Trends.Candles(ranges, samples, dayOf)
  local byDay = {}
  for day, r in pairs(ranges or {}) do
    byDay[day] = { day = day, l = r[1], h = r[2] or r[1], qty = r[3], full = false }
  end
  for _, s in ipairs(samples or {}) do
    local day = dayOf(s.t)
    local c = byDay[day] or { day = day, full = false }
    byDay[day] = c
    if not c.full then c.o, c.full = s.price, true end
    c.c = s.price
    c.h = math.max(c.h or s.price, s.price)
    c.l = math.min(c.l or s.price, s.price)
  end
  local out = {}
  for _, c in pairs(byDay) do if c.l then table.insert(out, c) end end
  table.sort(out, function(a, b) return a.day < b.day end)
  return out
end

if not CreateFrame then return Trends end -- loaded by the tests: stop before game code

---------------------------------------------------------------------------
-- In-game data sources
---------------------------------------------------------------------------
local SCAN_DAY_0 = time({ year = 2020, month = 1, day = 1, hour = 0 }) -- Auctionator's day 0

local function localDay(t)
  local d = date("*t", t)
  local midnight = time({ year = d.year, month = d.month, day = d.day, hour = 0 })
  return math.floor((midnight - SCAN_DAY_0) / DAY + 0.5), d.wday
end

-- Auctionator keeps the lowest and highest price it saw each day you scanned, for
-- 21 days by default. That isn't in its public API, so read it defensively.
local function auctionatorHistory(itemID)
  local db = Auctionator and Auctionator.Database
  if not (db and db.GetPriceHistory) then return {} end
  local ok, entries = pcall(db.GetPriceHistory, db, tostring(itemID))
  if not ok or type(entries) ~= "table" then return {} end
  local samples = {}
  for _, e in ipairs(entries) do
    local day = tonumber(e.rawDay)
    if day and e.minSeen then
      table.insert(samples, { t = SCAN_DAY_0 + day * DAY + 12 * 3600, price = e.minSeen, daily = true })
    end
  end
  return samples
end

-- This addon's own log: Auctionator's current price for every item your recipes use
-- or make, saved after each scan with the time, kept for 120 days.
local function trackedItems()
  local items = {}
  for _, r in pairs(ns.db.recipes) do
    if r.outItemID and not r.isEnchant then items[r.outItemID] = true end
    for _, rg in ipairs(r.reagents) do
      if not ns.Prices.IsVendorItem(rg.itemID) then items[rg.itemID] = true end
    end
  end
  -- everything you've gathered, so the gathering meter has a long-term average
  for itemID in pairs(ns.db.gatherSeen or {}) do items[itemID] = true end
  return items
end

function Trends.Record()
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not api then return end
  local now, cutoff = time(), time() - Trends.LOG_KEEP_DAYS * DAY
  ns.db.priceLog = ns.db.priceLog or {}
  for itemID in pairs(trackedItems()) do
    local ok, price = pcall(api.GetAuctionPriceByItemID, ns.callerID, itemID)
    local age = api.GetAuctionAgeByItemID and select(2, pcall(api.GetAuctionAgeByItemID, ns.callerID, itemID))
    if ok and price and (age == nil or age == 0) then
      local log = ns.db.priceLog[itemID] or {}
      local last = log[#log]
      if not last or now - last[1] >= 3600 or last[2] ~= price then
        table.insert(log, { now, price })
      end
      while log[1] and log[1][1] < cutoff do table.remove(log, 1) end
      ns.db.priceLog[itemID] = log
    end
  end
end

Trends.LocalDay = localDay

-- Every price sample we have for an item: Auctionator's daily lows plus our own log.
function Trends.Samples(itemID)
  local samples = auctionatorHistory(itemID)
  for _, e in ipairs((ns.db.priceLog or {})[itemID] or {}) do
    table.insert(samples, { t = e[1], price = e[2] })
  end
  return samples
end

function Trends.ForItem(itemID)
  local samples = Trends.Samples(itemID)
  -- only an auction price is compared with auction history (not a typed or vendor price)
  local current, source = ns.Prices.Get(itemID)
  if source ~= "ah" then current = nil end
  local points = Trends.ToDaily(samples, localDay)
  local a = Trends.Analyze(points, current)
  a.halfLife = Trends.HalfLife(points)
  return a
end

-- Candles for one item over the last `days` days (chart window).
function Trends.CandlesForItem(itemID, days)
  local ranges = {}
  local db = Auctionator and Auctionator.Database
  if db and db.GetPriceHistory then
    local ok, entries = pcall(db.GetPriceHistory, db, tostring(itemID))
    if ok and type(entries) == "table" then
      for _, e in ipairs(entries) do
        local day = tonumber(e.rawDay)
        if day and e.minSeen then ranges[day] = { e.minSeen, e.maxSeen or e.minSeen, e.available } end
      end
    end
  end
  local samples = {}
  for _, e in ipairs((ns.db.priceLog or {})[itemID] or {}) do table.insert(samples, { t = e[1], price = e[2] }) end
  local candles = Trends.Candles(ranges, samples, function(t) return (localDay(t)) end)
  if days then
    local first = localDay(time()) - days + 1
    local kept = {}
    for _, c in ipairs(candles) do if c.day >= first then table.insert(kept, c) end end
    candles = kept
  end
  return candles
end

ns.On("READY", function()
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if api and api.RegisterForDBUpdate then
    pcall(api.RegisterForDBUpdate, ns.callerID .. "Trends", function() Trends.Record() end)
  end
end)

return Trends
