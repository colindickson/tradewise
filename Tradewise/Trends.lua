-- Price trends: Auctionator's own daily price history plus a finer-grained log this
-- addon keeps, analysed for "is today's price high or low" and weekday patterns.
-- The analysis functions take plain data and never call the WoW API, so they can be
-- tested outside the game.
local _, ns = ...
ns = ns or {}
local Trends = {}
ns.Trends = Trends

local DAY = 86400
local WEEKDAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
Trends.WEEKDAYS = WEEKDAYS
Trends.MIN_DAYS_FOR_WEEKDAYS = 14   -- two weeks before any weekday claim
Trends.MIN_SAMPLES_PER_WEEKDAY = 2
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

-- points: list of { day = <integer day number>, weekday = 1..7 (1 = Sunday), price = copper }
-- one point per day (callers collapse to the day's lowest price).
-- current: today's price (copper) or nil.
-- Returns { days, median, vsMedian, weekdays = {[1..7] = {avg ratio, n}}, best, worst, spread, trend }
function Trends.Analyze(points, current)
  local out = { days = #points }
  if #points == 0 then return out end
  local prices = {}
  for i, p in ipairs(points) do prices[i] = p.price end
  out.median = median(prices)
  if current and out.median and out.median > 0 then
    out.vsMedian = current / out.median - 1
  end

  -- Trend: median of the last 7 days vs the 7 before that.
  local maxDay = -math.huge
  for _, p in ipairs(points) do if p.day > maxDay then maxDay = p.day end end
  local recent, before = {}, {}
  for _, p in ipairs(points) do
    if p.day > maxDay - 7 then table.insert(recent, p.price)
    elseif p.day > maxDay - 14 then table.insert(before, p.price) end
  end
  if #recent >= 3 and #before >= 3 then
    local r, b = median(recent), median(before)
    if b and b > 0 then out.trend = r / b - 1 end
  end

  -- Weekday pattern: each day's price relative to the median of the 7 days around it,
  -- so a steady rise or fall doesn't look like a weekday effect.
  if #points >= Trends.MIN_DAYS_FOR_WEEKDAYS then
    local byDay = {}
    for _, p in ipairs(points) do byDay[p.day] = p.price end
    local sums, counts = {}, {}
    for _, p in ipairs(points) do
      local window = {}
      for d = p.day - 3, p.day + 3 do if byDay[d] then table.insert(window, byDay[d]) end end
      local m = median(window)
      if m and m > 0 and #window >= 4 then
        sums[p.weekday] = (sums[p.weekday] or 0) + p.price / m
        counts[p.weekday] = (counts[p.weekday] or 0) + 1
      end
    end
    out.weekdays = {}
    local best, worst
    for wd = 1, 7 do
      local n = counts[wd] or 0
      if n >= Trends.MIN_SAMPLES_PER_WEEKDAY then
        local avg = sums[wd] / n
        out.weekdays[wd] = { ratio = avg, n = n }
        if not best or avg > out.weekdays[best].ratio then best = wd end
        if not worst or avg < out.weekdays[worst].ratio then worst = wd end
      end
    end
    if best and worst and best ~= worst then
      out.best, out.worst = best, worst
      out.spread = out.weekdays[best].ratio - out.weekdays[worst].ratio
    end
  end
  return out
end

-- Collapse a list of { t = unix time, price } into one point per local day (lowest price).
-- dayOf(t) returns day number and weekday; injected so tests don't depend on time zones.
function Trends.ToDaily(samples, dayOf)
  local lowest, weekday = {}, {}
  for _, s in ipairs(samples) do
    local d, wd = dayOf(s.t)
    if not lowest[d] or s.price < lowest[d] then lowest[d] = s.price; weekday[d] = wd end
  end
  local points = {}
  for d, price in pairs(lowest) do table.insert(points, { day = d, weekday = weekday[d], price = price }) end
  table.sort(points, function(a, b) return a.day < b.day end)
  return points
end

-- Short phrases for tooltips and the panel. Returns a list of { text, r, g, b }.
function Trends.Describe(a)
  local lines = {}
  if not a or a.days == 0 then return lines end
  if a.vsMedian then
    local pct = math.floor(a.vsMedian * 100 + 0.5)
    local word = pct >= 10 and "high" or (pct <= -10 and "low" or "normal")
    local color = pct >= 10 and { 0.24, 0.81, 0.42 } or (pct <= -10 and { 0.94, 0.35, 0.31 } or { 0.8, 0.8, 0.8 })
    table.insert(lines, { ("Today: %+d%% vs %d-day median (%s)"):format(pct, a.days, word), color[1], color[2], color[3] })
  end
  if a.trend and math.abs(a.trend) >= 0.05 then
    table.insert(lines, { ("Last 7 days %s %d%% vs the week before"):format(a.trend > 0 and "up" or "down",
      math.floor(math.abs(a.trend) * 100 + 0.5)), 0.8, 0.8, 0.8 })
  end
  if a.best and a.spread and a.spread >= 0.05 then
    table.insert(lines, { ("Usually highest %s (+%d%%), lowest %s (%d%%)"):format(
      WEEKDAYS[a.best], math.floor((a.weekdays[a.best].ratio - 1) * 100 + 0.5),
      WEEKDAYS[a.worst], math.floor((a.weekdays[a.worst].ratio - 1) * 100 + 0.5)), 0.8, 0.8, 0.8 })
  elseif a.days < Trends.MIN_DAYS_FOR_WEEKDAYS then
    table.insert(lines, { ("Weekday pattern: need %d+ days of prices, have %d"):format(Trends.MIN_DAYS_FOR_WEEKDAYS, a.days), 0.6, 0.6, 0.6 })
  elseif a.weekdays then
    table.insert(lines, { "No clear weekday pattern", 0.6, 0.6, 0.6 })
  end
  return lines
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
      table.insert(samples, { t = SCAN_DAY_0 + day * DAY + 12 * 3600, price = e.minSeen })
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
  local current = ns.Prices.Get(itemID)
  return Trends.Analyze(Trends.ToDaily(samples, localDay), current)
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
