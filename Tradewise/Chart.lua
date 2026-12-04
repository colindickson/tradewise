-- Price chart side window: slides out from the panel's right edge.
-- Tabs for the crafted item and each reagent with an auction price: a summary strip,
-- line or candlestick view, today's price tagged on the right, high and low days
-- marked, quantity on sale as bars, and usual price by weekday.
-- The Margin tab is profit first: profit per craft today, daily profit bars, what
-- moved the margin, and the weekdays ranked for selling. 7, 21 or 90 days; hover a
-- day to read its numbers.
local _, ns = ...
local Chart = {}
ns.Chart = Chart

local UI = ns.UI
local C = ns.Calc
local WIDTH = 600
local PX, PY, PW, PH = 16, 138, 500, 176   -- price plot: x, y (from top), width, height
local VH = 44                              -- quantity bars height (below the plot)
local MY = PY + PH + VH + 46               -- top of the section under the chart
local HEIGHT = MY + 84                     -- item tabs
local HEIGHT_MARGIN = MY + 152             -- Margin tab (movers and ranked weekdays)
local UP = { 0.15, 0.76, 0.51 }
local DOWN = { 0.94, 0.35, 0.31 }
local AVG = { 0.94, 0.71, 0.23 }
local CRAFT = { 0.43, 0.92, 0.58 }
local TRIM = { 0.78, 0.62, 0.32 }
local DIM = "a69d86"
local WEEKDAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }

local win
local view = { tab = 1, recipeID = nil }

local function color(hex, s) return "|cff" .. hex .. s .. "|r" end
local function money(c) return C.FormatMoney(math.floor(c + 0.5)) end

---------------------------------------------------------------------------
-- texture/line/text pools, so redraws reuse widgets
---------------------------------------------------------------------------
local pools = {}
local function pool(name, make)
  local p = pools[name]
  if not p then p = { list = {}, used = 0, make = make }; pools[name] = p end
  return p
end
local function take(p)
  p.used = p.used + 1
  local w = p.list[p.used]
  if not w then w = p.make(); p.list[p.used] = w end
  w:Show()
  return w
end
local function resetPools()
  for _, p in pairs(pools) do
    for i = 1, #p.list do p.list[i]:Hide() end
    p.used = 0
  end
end

---------------------------------------------------------------------------
-- segmented buttons and tabs
---------------------------------------------------------------------------
local segButton = UI.Seg -- UI.lua: one look for every row of tabs

Chart.SegButton = segButton

local function tabWidth(fs, label)
  local w = fs.GetStringWidth and fs:GetStringWidth()
  if type(w) ~= "number" or w <= 0 then w = #label * 6 end
  return math.min(150, w + 30)
end

---------------------------------------------------------------------------
-- data for the selected tab
---------------------------------------------------------------------------
-- tabs: { kind = "item"|"margin", itemID, label }
local function buildTabs(r)
  local tabs = {}
  if r.outItemID and not r.isEnchant then table.insert(tabs, { kind = "item", itemID = r.outItemID }) end
  for _, rg in ipairs(r.reagents) do
    if not ns.Prices.IsVendorItem(rg.itemID) then table.insert(tabs, { kind = "item", itemID = rg.itemID }) end
  end
  if r.outItemID and not r.isEnchant then table.insert(tabs, { kind = "margin", label = "Margin" }) end
  return tabs
end

local function candles(itemID)
  local ok, cs = pcall(ns.Trends.CandlesForItem, itemID, ns.db.chartRange)
  return ok and cs or {}
end

-- Per-day craft value vs mats value for one craft, carrying each price forward over
-- days it wasn't scanned, for at most MAX_CARRY days: past that the day has no margin
-- rather than one set by a price from weeks ago.
local MAX_CARRY = 3
local function marginSeries(r)
  local keep = 1 - ns.db.cut
  local out = {}
  for _, c in ipairs(candles(r.outItemID)) do out[c.day] = c.l end
  local reagentDays, vendorCost = {}, 0
  for _, rg in ipairs(r.reagents) do
    if ns.Prices.IsVendorItem(rg.itemID) then
      vendorCost = vendorCost + rg.need * (ns.Prices.VendorBuy(rg.itemID) or 0)
    else
      local byDay = {}
      for _, c in ipairs(candles(rg.itemID)) do byDay[c.day] = c.l end
      table.insert(reagentDays, { need = rg.need, byDay = byDay, last = nil, lastDay = nil })
    end
  end
  local days = {}
  for d in pairs(out) do table.insert(days, d) end
  for _, rd in ipairs(reagentDays) do for d in pairs(rd.byDay) do if not out[d] then out[d] = false end end end
  days = {}
  for d in pairs(out) do table.insert(days, d) end
  table.sort(days)
  local series, lastOut, lastOutDay = {}, nil, nil
  for _, d in ipairs(days) do
    if out[d] then lastOut, lastOutDay = out[d], d end
    local mats, complete = 0, true
    for _, rd in ipairs(reagentDays) do
      if rd.byDay[d] then rd.last, rd.lastDay = rd.byDay[d], d end
      if rd.last and d - rd.lastDay <= MAX_CARRY then mats = mats + rd.need * rd.last else complete = false end
    end
    if lastOut and d - lastOutDay <= MAX_CARRY and complete then
      table.insert(series, { day = d, craft = lastOut * (r.yield or 1) * keep - vendorCost, mats = mats * keep })
    end
  end
  return series
end


---------------------------------------------------------------------------
-- drawing
---------------------------------------------------------------------------
local function today()
  local d = date("*t", time())
  local midnight = time({ year = d.year, month = d.month, day = d.day, hour = 0 })
  return math.floor((midnight - time({ year = 2020, month = 1, day = 1, hour = 0 })) / 86400 + 0.5)
end

local function dayLabel(day, long)
  local t = time({ year = 2020, month = 1, day = 1, hour = 12 }) + day * 86400
  return date(long and "%a %b %d" or "%b %d", t)
end

local function weekdayOf(day)
  return tonumber(date("%w", time({ year = 2020, month = 1, day = 1, hour = 12 }) + day * 86400)) + 1
end

local function signed(c) return (c >= 0 and "+" or "-") .. money(math.abs(c)) end
local function pctText(p)
  local n = p >= 0 and math.floor(p + 0.5) or -math.floor(-p + 0.5)
  return ("%+d%%"):format(n)
end

local function newTex(layer) return function() return win.plot:CreateTexture(nil, layer) end end
local function newLabel(template, justify) return function() return UI.Text(win, template, justify, 90) end end
local function newPlotLabel(template, justify) return function() return UI.Text(win.plot, template, justify, 90) end end

-- A step that lands gridlines on round numbers (1, 2, 2.5 or 5 times a power of ten).
local function niceStep(span, n)
  local raw = math.max(1, span / n)
  local mag = 10 ^ math.floor(math.log10(raw))
  for _, m in ipairs({ 1, 2, 2.5, 5, 10 }) do if m * mag >= raw then return m * mag end end
  return 10 * mag
end

-- Price tag on the right edge of the plot (today's value). Returns its y.
local function priceTag(y, col, label)
  local bg = take(pool("tagbg", newTex("OVERLAY")))
  bg:SetColorTexture(0.06, 0.045, 0.03, 0.95)
  bg:ClearAllPoints(); bg:SetPoint("LEFT", win.plot, "BOTTOMRIGHT", 3, y); bg:SetSize(60, 15)
  local stripe = take(pool("tagstripe", newTex("OVERLAY")))
  stripe:SetColorTexture(col[1], col[2], col[3], 1)
  stripe:ClearAllPoints(); stripe:SetPoint("LEFT", bg, "LEFT", 0, 0); stripe:SetSize(2, 15)
  local t = take(pool("tagtext", newPlotLabel("GameFontHighlightSmall", "CENTER")))
  t:ClearAllPoints(); t:SetPoint("CENTER", bg, "CENTER", 1, 0); t:SetWidth(60)
  t:SetText(color(("%02x%02x%02x"):format(col[1] * 255, col[2] * 255, col[3] * 255), label))
  return y
end

-- Gridlines on round numbers, date labels, weekend bands. The plot spans
-- y = bottom .. PH (bottom is 0 above the quantity bars, or -VH when there are none).
-- `avoid` lists y positions of price tags, so grid labels don't sit under them.
local function drawGrid(lo, hi, first, range, bottom, avoid)
  bottom = bottom or 0
  local yOf = function(v) return bottom + (v - lo) / (hi - lo) * (PH - bottom) end
  local step = niceStep(hi - lo, 4)
  local v = math.ceil(lo / step) * step
  while v <= hi do
    local y = yOf(v)
    local g = take(pool("grid", newTex("BACKGROUND")))
    if v == 0 and lo < 0 then g:SetColorTexture(TRIM[1], TRIM[2], TRIM[3], 0.8) else g:SetColorTexture(0.23, 0.18, 0.11, 0.55) end
    g:ClearAllPoints(); g:SetPoint("BOTTOMLEFT", win.plot, "BOTTOMLEFT", 0, y); g:SetSize(PW, 1)
    local clear = true
    for _, a in ipairs(avoid or {}) do if math.abs(a - y) < 13 then clear = false end end
    if clear then
      local l = take(pool("ylabels", newLabel("GameFontDisableSmall", "LEFT")))
      l:ClearAllPoints(); l:SetPoint("LEFT", win.plot, "BOTTOMRIGHT", 8, y)
      l:SetText(v == 0 and color(lo < 0 and "c79e52" or "7d735e", "0") or ((lo < 0 and v > 0) and "+" or "") .. money(v))
    end
    v = v + step
  end
  local slot = PW / range
  local every = range <= 7 and 1 or (range <= 21 and 5 or 14)
  for i = range - 1, 0, -every do
    local l = take(pool("xlabels", newLabel("GameFontDisableSmall", "CENTER")))
    l:ClearAllPoints(); l:SetPoint("TOP", win.plot, "BOTTOMLEFT", (i + 0.5) * slot, -VH - 6)
    l:SetWidth(60); l:SetText(i == range - 1 and color("ffd100", "today") or dayLabel(first + i))
  end
  -- weekends get a faint band
  for i = 0, range - 1 do
    local wd = weekdayOf(first + i)
    if wd == 1 or wd == 7 then
      local b = take(pool("weekend", newTex("BACKGROUND")))
      b:SetColorTexture(1, 0.82, 0, 0.03)
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", win.plot, "BOTTOMLEFT", i * slot, -VH); b:SetSize(slot, PH + VH)
    end
  end
  return yOf, slot
end

-- Pick the tag positions first (so the grid can avoid them), nudging them apart.
local function tagSpots(ys)
  local sorted = {}
  for _, t in ipairs(ys) do table.insert(sorted, t) end
  table.sort(sorted, function(a, b) return a.y > b.y end)
  for i = 2, #sorted do if sorted[i - 1].y - sorted[i].y < 16 then sorted[i].y = sorted[i - 1].y - 16 end end
  local out = {}
  for _, t in ipairs(ys) do table.insert(out, t.y) end
  return out -- same order as given
end

local function setReadout(s) win.readout:SetText(s) end

local function hoverColumns(first, range, slot, describe)
  for i = 0, range - 1 do
    local h = take(pool("hover", function()
      local f = CreateFrame("Frame", nil, win.plot)
      f:EnableMouse(true)
      return f
    end))
    h:ClearAllPoints(); h:SetPoint("BOTTOMLEFT", win.plot, "BOTTOMLEFT", i * slot, -VH); h:SetSize(slot, PH + VH)
    local day = first + i
    h:SetScript("OnEnter", function()
      win.cross:ClearAllPoints()
      win.cross:SetPoint("BOTTOMLEFT", win.plot, "BOTTOMLEFT", (i + 0.5) * slot, -VH)
      win.cross:SetSize(1, PH + VH)
      win.cross:Show()
      setReadout(describe(day))
    end)
    h:SetScript("OnLeave", function() win.cross:Hide(); setReadout(describe(nil)) end)
  end
end

-- A dot with a short label, kept inside the plot.
local function marker(x, y, col, label, below)
  local dot = take(pool("mark", newTex("OVERLAY")))
  dot:SetColorTexture(col[1], col[2], col[3], 1)
  dot:ClearAllPoints(); dot:SetPoint("CENTER", win.plot, "BOTTOMLEFT", x, y); dot:SetSize(6, 6)
  local ring = take(pool("markring", newTex("ARTWORK")))
  ring:SetColorTexture(0.06, 0.045, 0.03, 1)
  ring:ClearAllPoints(); ring:SetPoint("CENTER", dot, "CENTER", 0, 0); ring:SetSize(10, 10)
  local l = take(pool("marklabel", newPlotLabel("GameFontHighlightSmall", "CENTER")))
  l:SetWidth(110)
  local lx = math.max(55, math.min(PW - 55, x))
  local ly = below and (y - 12) or (y + 12)
  if not below and ly > PH - 4 then ly = y - 12 end
  l:ClearAllPoints(); l:SetPoint("CENTER", win.plot, "BOTTOMLEFT", lx, ly)
  l:SetText(label)
end

-- Summary strip for an item tab: { { key, value }, ... }
local function setStats(cells)
  for i, cell in ipairs(win.stats) do
    local c = cells[i]
    if c then cell.key:SetText(c[1]:upper()); cell.value:SetText(c[2]); cell:Show() else cell:Hide() end
  end
end

local function drawItem(itemID, mode, first, range)
  local cs = candles(itemID)
  if #cs == 0 then return false end
  local lo, hi, qmax = math.huge, -math.huge, 0
  local sum, hiC, loC = 0, nil, nil
  for _, c in ipairs(cs) do
    lo = math.min(lo, c.l); hi = math.max(hi, c.h or c.l); qmax = math.max(qmax, c.qty or 0)
    sum = sum + c.l
    if not hiC or (c.h or c.l) > (hiC.h or hiC.l) then hiC = c end
    if not loC or c.l < loC.l then loC = c end
  end
  local avg = sum / #cs
  local last = cs[#cs]
  local pad = math.max(1, (hi - lo) * 0.12)
  lo, hi = math.max(0, lo - pad), hi + pad

  -- 7-day average
  local avgVals = {}
  for i = 1, #cs do
    local s, n = 0, 0
    for j = math.max(1, i - 6), i do s = s + cs[j].l; n = n + 1 end
    avgVals[i] = s / n
  end

  local yRaw = function(v) return (v - lo) / (hi - lo) * PH end
  local lastCol = mode == "candles" and last.full and (last.c >= last.o and UP or DOWN) or CRAFT
  local lastVal = mode == "candles" and last.full and last.c or last.l
  local spots = tagSpots({ { y = yRaw(lastVal) }, { y = yRaw(avgVals[#cs]) } })
  local yOf, slot = drawGrid(lo, hi, first, range, 0, spots)
  local xOf = function(day) return (day - first + 0.5) * slot end
  local bodyW = math.max(2, math.min(14, slot * 0.6))
  local byDay, pts, avgPts = {}, {}, {}
  for i, c in ipairs(cs) do
    byDay[c.day] = c
    table.insert(pts, { xOf(c.day), yOf(c.l) })
    table.insert(avgPts, { xOf(c.day), yOf(avgVals[i]) })
    local up = not c.full or (c.c >= c.o)
    local col = c.full and (up and UP or DOWN) or { 0.6, 0.6, 0.65 }
    if mode == "candles" then
      local wick = take(pool("wick", newTex("ARTWORK")))
      wick:SetColorTexture(col[1], col[2], col[3], c.full and 1 or 0.45)
      wick:ClearAllPoints(); wick:SetPoint("BOTTOM", win.plot, "BOTTOMLEFT", xOf(c.day), yOf(c.l))
      wick:SetSize(c.full and 1.5 or math.max(2, bodyW * 0.3), math.max(1, yOf(c.h) - yOf(c.l)))
      if c.full then
        local body = take(pool("body", newTex("OVERLAY")))
        body:SetColorTexture(col[1], col[2], col[3], 0.95)
        body:ClearAllPoints(); body:SetPoint("BOTTOM", win.plot, "BOTTOMLEFT", xOf(c.day), yOf(math.min(c.o, c.c)))
        body:SetSize(bodyW, math.max(2, math.abs(yOf(c.o) - yOf(c.c))))
      end
    end
    if c.qty and qmax > 0 then
      local v = take(pool("vol", newTex("ARTWORK")))
      local vc = mode == "candles" and col or { 0.55, 0.43, 0.24 }
      v:SetColorTexture(vc[1], vc[2], vc[3], mode == "candles" and 0.3 or 0.55)
      v:ClearAllPoints(); v:SetPoint("BOTTOM", win.plot, "BOTTOMLEFT", xOf(c.day), -VH)
      v:SetSize(bodyW, math.max(1, c.qty / qmax * (VH - 8)))
    end
  end
  if mode == "line" then
    -- soft fill under the line, in thin strips
    for i = 2, #pts do
      local x0, y0, x1, y1 = pts[i - 1][1], pts[i - 1][2], pts[i][1], pts[i][2]
      local n = math.max(1, math.floor((x1 - x0) / 3))
      for k = 0, n - 1 do
        local t = (k + 0.5) / n
        local y = y0 + (y1 - y0) * t
        local s = take(pool("area", newTex("BORDER")))
        s:SetColorTexture(1, 1, 1, 1)
        UI.Gradient(s, { CRAFT[1], CRAFT[2], CRAFT[3], 0.24 }, { CRAFT[1], CRAFT[2], CRAFT[3], 0.02 })
        s:ClearAllPoints(); s:SetPoint("BOTTOMLEFT", win.plot, "BOTTOMLEFT", x0 + (x1 - x0) * k / n, 0)
        s:SetSize(math.max(1, (x1 - x0) / n + 0.5), math.max(1, y))
      end
    end
    win.priceLines = win.priceLines or {}
    UI.Polyline(win.plot, win.priceLines, pts, CRAFT[1], CRAFT[2], CRAFT[3], 1, 2.2)
  else
    for _, l in ipairs(win.priceLines or {}) do l:Hide() end
  end
  win.avgLines = win.avgLines or {}
  UI.Polyline(win.plot, win.avgLines, avgPts, AVG[1], AVG[2], AVG[3], 0.85, 1.3)

  -- today's price and average as tags on the right; highest and lowest days marked
  priceTag(spots[1], lastCol, money(lastVal))
  priceTag(spots[2], AVG, money(avgVals[#cs]))
  if #cs >= 3 and hiC ~= loC then
    local hv = mode == "candles" and (hiC.h or hiC.l) or hiC.l
    marker(xOf(hiC.day), yOf(hv), CRAFT, color("9fe8b8", "high " .. money(hv)), false)
    marker(xOf(loC.day), yOf(loC.l), DOWN, color("f39a92", "low " .. money(loC.l)), true)
  end

  local diff = (last.l / avg - 1) * 100
  setStats({
    { last.day == today() and "Today" or dayLabel(last.day), money(last.l) },
    { range .. "-day average", money(avg) },
    { "vs average", color(math.abs(diff) < 2 and "f1e6c8" or (diff > 0 and "4fdc85" or "ef5a4f"), pctText(diff)) },
    { "Range", money(loC.l) .. " - " .. money(hiC.h or hiC.l) },
    { "On sale", last.qty and tostring(last.qty) or color(DIM, "-") },
  })

  local describe = function(day)
    local c = byDay[day or last.day]
    if not c then return color(DIM, dayLabel(day, true) .. ": not scanned") end
    local s = color("f3ead2", dayLabel(c.day, true)) .. "   "
    if c.full then
      local col = c.c >= c.o and "26c281" or "ef5a4f"
      s = s .. ("Open %s  High %s  Low %s  Close %s"):format(money(c.o), money(c.h), money(c.l), color(col, money(c.c)))
    else
      s = s .. ("Low %s  High %s"):format(money(c.l), money(c.h))
    end
    if c.qty then s = s .. color(DIM, ("   %d on sale"):format(c.qty)) end
    return s
  end
  hoverColumns(first, range, slot, describe)
  setReadout(describe(nil))
  if mode == "candles" then
    win.legend:SetText(color("26c281", "up") .. " / " .. color("ef5a4f", "down") .. " day   " .. color("9a9aa6", "grey: low-high only") .. "   " .. color("f0b43a", "7-day average") .. "   " .. color(DIM, "bars: quantity on sale"))
  else
    win.legend:SetText(color("6dea93", "lowest price each day") .. "   " .. color("f0b43a", "7-day average") .. "   " .. color(DIM, "bars: quantity on sale"))
  end
  return true
end

-- Item tabs: usual price by weekday, as small bars around zero.
local function drawWeekdays(itemID)
  for _, cell in ipairs(win.week) do cell:Hide() end
  win.weekZero:Hide()
  win.weekNote:SetText("")
  if not itemID then return end
  local ok, a = pcall(ns.Trends.ForItem, itemID)
  if not ok or not a or not a.weekdays or not next(a.weekdays) then
    win.weekNote:SetText(color(DIM, ("Usual price by weekday: needs %d+ days of prices%s."):format(ns.Trends.MIN_DAYS_FOR_WEEKDAYS,
      a and a.days and (", have " .. a.days) or "")))
    return
  end
  win.weekNote:SetText(color("a58a55", "USUAL PRICE BY WEEKDAY") ..
    (a.significant and "" or color(DIM, "  (no clear pattern: within day-to-day noise)")))
  win.weekZero:Show()
  -- the best day is highlighted only when the shuffle test says the pattern is real
  local best = a.significant and a.best or nil
  for wd = 1, 7 do
    local cell, d = win.week[wd], a.weekdays[wd]
    if d then
      local pct = (d.ratio - 1) * 100
      local h = math.max(1.5, math.min(15, math.abs(pct) * 2))
      local col = pct >= 0 and UP or DOWN
      cell.bar:SetColorTexture(col[1], col[2], col[3], wd == best and 1 or 0.55)
      cell.bar:ClearAllPoints()
      cell.bar:SetPoint(pct >= 0 and "BOTTOM" or "TOP", cell, "TOP", 0, pct >= 0 and -16 or -16)
      cell.bar:SetSize(30, h)
      cell.text:SetText(wd == best and color("ffd100", WEEKDAYS[wd] .. " " .. pctText(pct)) or color("a69d86", WEEKDAYS[wd] .. " " .. pctText(pct)))
    else
      cell.bar:SetSize(30, 0.5)
      cell.text:SetText(color(DIM, WEEKDAYS[wd] .. " -"))
    end
    cell:Show()
  end
end

---------------------------------------------------------------------------
-- Margin tab: profit first
---------------------------------------------------------------------------
-- Small charts for the crafted item and each reagent: what moved the margin.
local function drawMovers(r, first)
  for _, m in ipairs(win.movers) do m:Hide() end
  local list = {}
  if r.outItemID then table.insert(list, { itemID = r.outItemID, need = r.yield or 1, isOut = true }) end
  for _, rg in ipairs(r.reagents) do
    if not ns.Prices.IsVendorItem(rg.itemID) then table.insert(list, { itemID = rg.itemID, need = rg.need }) end
  end
  local n = math.min(#list, #win.movers)
  if n == 0 then return end
  local gap = 8
  local w = (WIDTH - 36 - gap * (n - 1)) / n
  for i = 1, n do
    local e, m = list[i], win.movers[i]
    m:ClearAllPoints(); m:SetPoint("TOPLEFT", win, "TOPLEFT", 18 + (i - 1) * (w + gap), -(MY + 16)); m:SetSize(w, 52)
    local name, icon = UI.ItemInfo(e.itemID)
    m.icon:SetTexture(icon)
    m.name:SetWidth(w - 30)
    m.name:SetText((name or "?") .. (e.need > 1 and color(DIM, " x" .. e.need) or ""))
    local pts = {}
    for _, c in ipairs(candles(e.itemID)) do if c.day >= first then table.insert(pts, c) end end
    local sw, sh = w - 78, 22
    if #pts >= 2 then
      local lo, hi = math.huge, -math.huge
      for _, c in ipairs(pts) do lo = math.min(lo, c.l); hi = math.max(hi, c.l) end
      if hi - lo < 1 then hi = lo + 1 end
      local lows = {}
      for _, c in ipairs(pts) do table.insert(lows, c.l) end
      local ch = (ns.Trends.Change(lows) or 0) * 100
      local good = (e.isOut and ch > 0) or (not e.isOut and ch < 0)
      local flat = math.abs(ch) < 1
      local col = flat and { 0.65, 0.61, 0.53 } or (good and UP or DOWN)
      local line = {}
      for k, c in ipairs(pts) do
        table.insert(line, { (k - 1) / (#pts - 1) * sw, 2 + (c.l - lo) / (hi - lo) * (sh - 4) })
      end
      m.spark:SetSize(sw, sh)
      UI.Polyline(m.spark, m.sparkLines, line, col[1], col[2], col[3], 1, 1.5)
      local hex = flat and "c2bba8" or (good and "4fdc85" or "ef5a4f")
      m.value:SetText(money(pts[#pts].l))
      m.change:SetText(color(hex, pctText(ch)))
      m.foot:SetText(color("8f866f", flat and "steady" or (good and "helps your margin" or "hurts your margin")))
    else
      for _, l in ipairs(m.sparkLines) do l:Hide() end
      m.value:SetText(color(DIM, "-")); m.change:SetText("")
      m.foot:SetText(color(DIM, "not enough prices"))
    end
    m:Show()
  end
end

-- Weekdays ranked best first, for selling the crafted item.
local function drawRanked(itemID)
  for _, c in ipairs(win.rank) do c:Hide() end
  win.rankNote:SetText("")
  local ok, a = pcall(ns.Trends.ForItem, itemID)
  if not ok or not a or not a.weekdays or not next(a.weekdays) then
    win.rankNote:SetText(color(DIM, ("Needs %d+ days of prices%s."):format(ns.Trends.MIN_DAYS_FOR_WEEKDAYS,
      a and a.days and (", have " .. a.days) or "")))
    return
  end
  local order = {}
  for wd = 1, 7 do if a.weekdays[wd] then table.insert(order, wd) end end
  table.sort(order, function(x, y) return a.weekdays[x].ratio > a.weekdays[y].ratio end)
  for i, wd in ipairs(order) do
    local cell, pct = win.rank[i], (a.weekdays[wd].ratio - 1) * 100
    local isBest = i == 1 and a.significant
    cell.bg:SetColorTexture(isBest and 0.17 or 0.1, isBest and 0.29 or 0.08, isBest and 0.18 or 0.055, 1)
    cell:SetOutlineColor(isBest and UP[1] or 0.23, isBest and UP[2] or 0.18, isBest and UP[3] or 0.11, 1)
    cell.text:SetText((isBest and color("ffd100", i .. ". " .. WEEKDAYS[wd]) or color("d9ceb0", i .. ". " .. WEEKDAYS[wd])) ..
      "\n" .. color(pct >= 0 and "4fdc85" or "ef5a4f", pctText(pct)))
    cell:Show()
  end
  local best = order[1]
  if #order >= 2 and a.significant and a.best == best then
    local before = best == 1 and 7 or best - 1
    win.rankNote:SetText(color("8f866f", ("Prices peak on %s: post on %s evening to catch the %s buyers."):format(
      WEEKDAYS[best], WEEKDAYS[before], WEEKDAYS[best])))
  else
    win.rankNote:SetText(color("8f866f", "No strong weekday pattern: any day is fine."))
  end
end

local function drawMargin(r, first, range)
  local series = marginSeries(r)
  local inRange = {}
  for _, s in ipairs(series) do if s.day >= first then s.profit = s.craft - s.mats; table.insert(inRange, s) end end
  if #inRange == 0 then return false end
  local lo, hi, paid, sum = 0, 0, 0, 0
  for _, s in ipairs(inRange) do
    lo = math.min(lo, s.profit); hi = math.max(hi, s.profit)
    sum = sum + s.profit
    if s.profit > 0 then paid = paid + 1 end
  end
  local avg = sum / #inRange
  local pad = math.max(1, (hi - lo) * 0.12)
  lo, hi = lo < 0 and lo - pad or 0, hi > 0 and hi + pad or pad
  local bottom = -VH + 4
  local yOf, slot = drawGrid(lo, hi, first, range, bottom)
  local xOf = function(day) return (day - first + 0.5) * slot end
  local barW = math.max(2, math.min(18, slot * 0.7))
  local byDay, avgPts = {}, {}
  local last = inRange[#inRange]
  for i, s in ipairs(inRange) do
    byDay[s.day] = s
    local y0, y1 = yOf(0), yOf(s.profit)
    local b = take(pool("pbar", newTex("ARTWORK")))
    b:SetColorTexture(1, 1, 1, 1)
    if s.profit >= 0 then
      UI.Gradient(b, { 0.43, 0.94, 0.63, 1 }, { 0.18, 0.62, 0.36, 1 })
    else
      UI.Gradient(b, { 0.72, 0.21, 0.18, 1 }, { 0.94, 0.35, 0.31, 1 })
    end
    b:SetAlpha(s == last and 1 or 0.82)
    b:ClearAllPoints(); b:SetPoint("BOTTOM", win.plot, "BOTTOMLEFT", xOf(s.day), math.min(y0, y1))
    b:SetSize(barW, math.max(1, math.abs(y1 - y0)))
    local n, t = 0, 0
    for j = math.max(1, i - 6), i do t = t + inRange[j].profit; n = n + 1 end
    table.insert(avgPts, { xOf(s.day), yOf(t / n) })
  end
  -- frame around the latest day
  local hl = take(pool("hl", newTex("BACKGROUND")))
  hl:SetColorTexture(1, 0.82, 0, 0.09)
  hl:ClearAllPoints(); hl:SetPoint("BOTTOM", win.plot, "BOTTOMLEFT", xOf(last.day), bottom - 2); hl:SetSize(barW + 6, PH - bottom + 2)
  win.avgLines = win.avgLines or {}
  UI.Polyline(win.plot, win.avgLines, avgPts, AVG[1], AVG[2], AVG[3], 1, 2)

  -- the big number
  local p = last.profit
  win.hero:SetText(p >= 0 and color("4fdc85", "+" .. money(p) .. " per craft") or color("ef5a4f", "-" .. money(-p) .. " per craft"))
  local when = last.day == today() and "today" or ("on " .. dayLabel(last.day))
  local mood = ""
  if math.abs(avg) > 0 and math.abs(p - avg) > math.abs(avg) * 0.1 then
    mood = "   " .. (p > avg and color("4fdc85", "better than usual") or color("ef5a4f", "worse than usual"))
  end
  -- risk: a margin that swings by more than it earns (mean / standard deviation under
  -- 0.5) is profitable today mostly by luck
  local profits = {}
  for _, s in ipairs(inRange) do table.insert(profits, s.profit) end
  local risk = ns.Trends.MarginRisk(profits)
  local steadiness = ""
  if risk and risk.days >= 5 and risk.ratio then
    if risk.mean > 0 and risk.ratio < 0.5 then
      steadiness = "   " .. color("f0a43a", "risky: swings more than it earns")
    elseif risk.mean > 0 and risk.ratio >= 1 then
      steadiness = "   " .. color("4fdc85", "steady")
    end
  end
  win.heroSub:SetText(color("c2bba8", when .. "   paid off on ") .. color("f3ead2", ("%d of %d days"):format(paid, #inRange)) ..
    color("c2bba8", "   average " .. signed(avg)) .. mood .. steadiness)

  local describe = function(day)
    local s = byDay[day or last.day]
    if not s then return color(DIM, dayLabel(day, true) .. ": no prices") end
    local pct = s.mats > 0 and (s.profit / s.mats * 100) or 0
    return color("f3ead2", dayLabel(s.day, true)) .. "   " .. color("6dea93", "Craft sells for " .. money(s.craft)) .. "   " ..
      color("e0b440", "Mats " .. money(s.mats)) .. "   " .. color(s.profit >= 0 and "6dea93" or "ef5a4f", signed(s.profit) .. " (" .. pctText(pct) .. ")")
  end
  hoverColumns(first, range, slot, describe)
  setReadout(describe(nil))
  win.legend:SetText(color("4fdc85", "profit per craft that day") .. "   " .. color("ef5a4f", "loss") .. "   " ..
    color("f0b43a", "7-day average") .. "   " .. color(DIM, "after the auction cut, mats at today's sell price"))
  drawMovers(r, first)
  drawRanked(r.outItemID)
  return true
end

---------------------------------------------------------------------------
-- window
---------------------------------------------------------------------------
local function create()
  local panel = UI.panel
  win = CreateFrame("Frame", "TradewiseChart", panel, "BackdropTemplate")
  -- The chart is the panel's other view: it lies over the panel (and past its right
  -- edge, since it's wider), the window's full height. "<< Verdict" goes back.
  win:SetWidth(WIDTH)
  win:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
  win:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0)
  win.wantH = HEIGHT
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  win:SetBackdropColor(0.095, 0.074, 0.05, 1) -- opaque: it lies over the panel
  win:SetBackdropBorderColor(TRIM[1], TRIM[2], TRIM[3], 1)
  win:EnableMouse(true)
  -- above everything on the panel underneath (its buttons and rows are frames too)
  local level = panel.GetFrameLevel and panel:GetFrameLevel()
  if level then win:SetFrameLevel(level + 20) end
  -- and a stratum above it: buttons that raise their own level (ElvUI's skinned close
  -- button) could still draw through the chart otherwise
  win:SetFrameStrata("DIALOG")
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function() local fn = panel:GetScript("OnDragStart"); if fn then fn(panel) end end)
  win:SetScript("OnDragStop", function() local fn = panel:GetScript("OnDragStop"); if fn then fn(panel) end end)
  win:Hide()
  UI.SkinFrame(win)
  -- opaque under everything, whatever the look's backdrop alpha, so the panel it lies
  -- over doesn't show through
  local flat = UI.Theme().flat
  local cover = UI.Tex(win, "BACKGROUND", flat and 0.06 or 0.095, flat and 0.06 or 0.074, flat and 0.06 or 0.05, 1)
  cover:SetPoint("TOPLEFT", flat and 1 or 3, flat and -1 or -3)
  cover:SetPoint("BOTTOMRIGHT", flat and -1 or -3, flat and 1 or 3)
  if cover.SetDrawLayer then cover:SetDrawLayer("BACKGROUND", -7) end

  win.back = UI.Button(win, "<<  Verdict", 74, function() Chart.Toggle(false) end, 22, "link")
  win.back:SetPoint("TOPLEFT", 12, -14)
  UI.Hint(win.back, "Back to the verdict", "Shows the craft-or-sell verdict for this recipe again.")
  win.title = UI.Text(win, "GameFontNormalLarge", "LEFT", 236)
  win.title:SetPoint("TOPLEFT", 92, -16)
  -- the window's close button: closes the whole window, like the panel's
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  UI.SkinWidget("close", close)
  close:SetPoint("TOPRIGHT", -2, -2)
  close:SetScript("OnClick", function() panel:Hide() end)

  -- range and mode
  win.ranges = {}
  local x = -36
  for i, spec in ipairs({ { "Candles", "candles", 62 }, { "Line", "line", 44 } }) do
    local b = segButton(win, spec[1], spec[3], function() ns.db.chartMode = spec[2]; Chart.Refresh() end)
    b:SetPoint("TOPRIGHT", x, -14); x = x - spec[3] + 1
    b.mode = spec[2]
    win["mode" .. i] = b
  end
  x = x - 10
  for _, spec in ipairs({ { "90D", 90 }, { "21D", 21 }, { "7D", 7 } }) do
    local b = segButton(win, spec[1], 38, function() ns.db.chartRange = spec[2]; Chart.Refresh() end)
    b:SetPoint("TOPRIGHT", x, -14); x = x - 37
    b.range = spec[2]
    table.insert(win.ranges, b)
  end

  -- tabs
  win.tabs = {}
  for i = 1, 7 do
    local t = CreateFrame("Button", nil, win)
    t:SetHeight(22)
    t.bg = UI.Tex(t, "BACKGROUND", 0.11, 0.085, 0.06, 1)
    t.bg:SetAllPoints()
    UI.Outline(t, 0.3, 0.24, 0.14, 1)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(16, 16); t.icon:SetPoint("LEFT", 4, 0)
    t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    t.text = UI.Text(t, "GameFontHighlightSmall", "LEFT", 130)
    t.text:SetPoint("LEFT", 24, 0)
    t:SetScript("OnClick", function() view.tab = i; Chart.Refresh() end)
    t:Hide()
    win.tabs[i] = t
  end

  -- summary strip (item tabs)
  win.stats = {}
  local sw = (WIDTH - 36) / 5
  for i = 1, 5 do
    local c = CreateFrame("Frame", nil, win)
    c:SetSize(sw - (i < 5 and 0 or 0), 36)
    c:SetPoint("TOPLEFT", 18 + (i - 1) * sw, -76)
    c.bg = UI.Tex(c, "BACKGROUND", 0, 0, 0, 0.25); c.bg:SetAllPoints()
    UI.Outline(c, 0.23, 0.18, 0.11, 1)
    c.key = UI.Text(c, "GameFontNormalSmall", "LEFT", sw - 14)
    c.key:SetPoint("TOPLEFT", 8, -5); c.key:SetTextColor(0.65, 0.54, 0.33)
    c.value = UI.Text(c, "GameFontHighlight", "LEFT", sw - 14)
    c.value:SetPoint("TOPLEFT", 8, -19)
    c:Hide()
    win.stats[i] = c
  end

  -- the big number (Margin tab)
  win.hero = UI.Text(win, "GameFontNormalHuge", "LEFT")
  win.hero:SetPoint("TOPLEFT", 18, -80)
  win.heroSub = UI.Text(win, "GameFontHighlightSmall", "LEFT", 380)
  win.heroSub:SetPoint("BOTTOMLEFT", win.hero, "BOTTOMRIGHT", 14, 2)

  win.readout = UI.Text(win, "GameFontHighlightSmall", "LEFT", WIDTH - 36)
  win.readout:SetPoint("TOPLEFT", 18, -120)

  win.plot = CreateFrame("Frame", nil, win)
  win.plot:SetPoint("TOPLEFT", PX, -PY)
  win.plot:SetSize(PW, PH)
  win.cross = win.plot:CreateTexture(nil, "OVERLAY")
  win.cross:SetColorTexture(0.95, 0.92, 0.82, 0.35)
  win.cross:Hide()
  win.volLine = UI.Tex(win.plot, "BACKGROUND", 0.23, 0.18, 0.11, 0.7)
  win.volLine:SetPoint("TOPLEFT", win.plot, "BOTTOMLEFT", 0, -2); win.volLine:SetSize(PW, 1)
  win.empty = UI.Text(win.plot, "GameFontDisable", "CENTER", PW - 40)
  win.empty:SetPoint("CENTER", 0, 0)
  win.empty:SetWordWrap(true)

  win.legend = UI.Text(win, "GameFontDisableSmall", "LEFT", WIDTH - 36)
  win.legend:SetPoint("TOPLEFT", 18, -(PY + PH + VH + 26))

  -- item tabs: usual price by weekday, small bars around a zero line
  win.weekNote = UI.Text(win, "GameFontNormalSmall", "LEFT", WIDTH - 36)
  win.weekNote:SetPoint("TOPLEFT", 18, -(MY))
  win.weekZero = UI.Tex(win, "BORDER", 0.29, 0.23, 0.13, 1)
  win.weekZero:SetPoint("TOPLEFT", 18, -(MY + 32)); win.weekZero:SetSize(WIDTH - 36, 1)
  win.week = {}
  local cw = (WIDTH - 36) / 7
  for wd = 1, 7 do
    local cell = CreateFrame("Frame", nil, win)
    cell:SetSize(cw, 52)
    cell:SetPoint("TOPLEFT", 18 + (wd - 1) * cw, -(MY + 16))
    cell.bar = UI.Tex(cell, "ARTWORK", 1, 1, 1, 1)
    cell.text = UI.Text(cell, "GameFontHighlightSmall", "CENTER", cw)
    cell.text:SetPoint("TOP", 0, -36)
    cell:Hide()
    win.week[wd] = cell
  end

  -- Margin tab: what moved the margin, and the best day to sell
  win.moveNote = UI.Text(win, "GameFontNormalSmall", "LEFT", WIDTH - 36)
  win.moveNote:SetPoint("TOPLEFT", 18, -(MY))
  win.movers = {}
  for i = 1, 3 do
    local m = CreateFrame("Frame", nil, win)
    m.bg = UI.Tex(m, "BACKGROUND", 0, 0, 0, 0.28); m.bg:SetAllPoints()
    UI.Outline(m, 0.23, 0.18, 0.11, 1)
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(14, 14); m.icon:SetPoint("TOPLEFT", 8, -6)
    m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    m.name = UI.Text(m, "GameFontHighlightSmall", "LEFT", 120)
    m.name:SetPoint("LEFT", m.icon, "RIGHT", 6, 0)
    m.spark = CreateFrame("Frame", nil, m)
    m.spark:SetPoint("BOTTOMLEFT", 8, 6); m.spark:SetSize(100, 22)
    m.sparkLines = {}
    m.value = UI.Text(m, "GameFontHighlight", "RIGHT", 70)
    m.value:SetPoint("TOPRIGHT", -8, -22)
    m.change = UI.Text(m, "GameFontHighlightSmall", "RIGHT", 70)
    m.change:SetPoint("TOPRIGHT", -8, -36)
    m.foot = UI.Text(m, "GameFontDisableSmall", "RIGHT", 120)
    m.foot:SetPoint("TOPRIGHT", -8, -6)
    m:Hide()
    win.movers[i] = m
  end
  win.rankTitle = UI.Text(win, "GameFontNormalSmall", "LEFT", WIDTH - 36)
  win.rankTitle:SetPoint("TOPLEFT", 18, -(MY + 78))
  win.rank = {}
  local rw = (WIDTH - 36 - 6 * 6) / 7
  for i = 1, 7 do
    local c = CreateFrame("Frame", nil, win)
    c:SetSize(rw, 32)
    c:SetPoint("TOPLEFT", 18 + (i - 1) * (rw + 6), -(MY + 94))
    c.bg = UI.Tex(c, "BACKGROUND", 0.1, 0.08, 0.055, 1); c.bg:SetAllPoints()
    UI.Outline(c, 0.23, 0.18, 0.11, 1)
    c.text = UI.Text(c, "GameFontHighlightSmall", "CENTER", rw)
    c.text:SetPoint("CENTER", 0, 0)
    c.text:SetWordWrap(true)
    c:Hide()
    win.rank[i] = c
  end
  win.rankNote = UI.Text(win, "GameFontDisableSmall", "LEFT", WIDTH - 36)
  win.rankNote:SetPoint("TOPLEFT", 18, -(MY + 132))
end

-- Show the widgets of one tab kind: "item", "margin" or nil (nothing to chart).
local function layoutFor(kind)
  local isItem, isMargin = kind == "item", kind == "margin"
  for _, c in ipairs(win.stats) do if not isItem then c:Hide() end end
  win.volLine:SetShown(not isMargin)
  win.hero:SetShown(isMargin); win.heroSub:SetShown(isMargin)
  win.moveNote:SetText(isMargin and color("a58a55", "WHAT MOVED THE MARGIN") or "")
  win.rankTitle:SetText(isMargin and color("a58a55", "BEST DAY TO SELL") or "")
  if not isMargin then
    for _, m in ipairs(win.movers) do m:Hide() end
    for _, c in ipairs(win.rank) do c:Hide() end
    win.rankNote:SetText("")
  end
  if not isItem then
    for _, cell in ipairs(win.week) do cell:Hide() end
    win.weekZero:Hide(); win.weekNote:SetText("")
  end
  win.mode1:SetShown(not isMargin); win.mode2:SetShown(not isMargin)
  win.wantH = isMargin and HEIGHT_MARGIN or HEIGHT
  UI.Layout()
end

function Chart.Refresh()
  if not win or not win:IsShown() then return end
  resetPools()
  for _, l in ipairs(win.priceLines or {}) do l:Hide() end
  for _, l in ipairs(win.avgLines or {}) do l:Hide() end
  win.cross:Hide()
  win.empty:SetText("")
  win.legend:SetText("")
  win.hero:SetText(""); win.heroSub:SetText("")
  setReadout("")
  local range = ns.db.chartRange or 21
  local mode = ns.db.chartMode or "candles"
  for _, b in ipairs(win.ranges) do b:SetActive(b.range == range) end

  local recipeID = UI.state.recipeID
  local r = recipeID and ns.Recipes.Get(recipeID)
  local tabs = r and buildTabs(r) or {}
  -- a new recipe opens on the Margin tab (the last one) when it has one
  local default = 1
  for i, t in ipairs(tabs) do if t.kind == "margin" then default = i end end
  if view.recipeID ~= recipeID then view.tab = default; view.recipeID = recipeID end
  if view.tab > #tabs then view.tab = default end
  local x = 18
  for i, t in ipairs(win.tabs) do
    local spec = tabs[i]
    if spec then
      local label
      if spec.kind == "item" then
        local name, icon = UI.ItemInfo(spec.itemID)
        label = name
        t.icon:SetTexture(icon); t.icon:Show()
        t.text:SetPoint("LEFT", 24, 0)
      else
        label = spec.label
        t.icon:Hide()
        t.text:SetPoint("LEFT", 8, 0)
      end
      t.text:SetText(label)
      local w = tabWidth(t.text, label) + (spec.kind == "item" and 0 or -16)
      t:SetWidth(w)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", x, -46)
      x = x + w + 4
      local on = i == view.tab
      t.bg:SetColorTexture(on and 0.2 or 0.11, on and 0.15 or 0.085, on and 0.07 or 0.06, 1)
      t:SetOutlineColor(on and TRIM[1] or 0.3, on and TRIM[2] or 0.24, on and TRIM[3] or 0.14, 1)
      t.text:SetTextColor(on and 1 or 0.85, on and 0.82 or 0.8, on and 0 or 0.7)
      t:SetShown(x < WIDTH)
    else
      t:Hide()
    end
  end

  local spec = tabs[view.tab]
  if not spec then
    layoutFor(nil)
    win.title:SetText("Price history")
    win.empty:SetText(r and r.isEnchant and "Enchants have no auction price to chart." or "Pick a recipe to see its price history.")
    win.mode1:SetActive(mode == "candles"); win.mode2:SetActive(mode == "line")
    return
  end
  local first = today() - range + 1
  local drew
  layoutFor(spec.kind)
  if spec.kind == "margin" then
    win.title:SetText("Crafting margin")
    drew = drawMargin(r, first, range)
  else
    local name = UI.ItemInfo(spec.itemID)
    win.title:SetText(name)
    win.mode1:SetActive(mode == "candles"); win.mode2:SetActive(mode == "line")
    drew = drawItem(spec.itemID, mode, first, range)
    drawWeekdays(spec.itemID)
  end
  if not drew then
    for _, c in ipairs(win.stats) do c:Hide() end
    win.empty:SetText("No price history in the last " .. range .. " days.\nScan at the auction house with Auctionator, and the chart fills in day by day.")
  end
end

function Chart.Toggle(show)
  if not UI.panel then return end
  if not win then create() end
  if show == nil then show = not win:IsShown() end
  ns.db.chartShown = show
  win:SetShown(show)
  UI.Layout()
  Chart.Refresh()
end

function Chart.Hide()
  if win then win:Hide() end
end

function Chart.IsShown() return win and win:IsShown() end

-- How tall the chart needs the window to be (more on the Margin tab), and how wide it is.
function Chart.Height() return win and win.wantH or HEIGHT end
Chart.WIDTH = WIDTH

-- Reopen with the panel if it was open last time.
function Chart.PanelShown()
  if ns.db.chartShown and not (win and win:IsShown()) then Chart.Toggle(true) end
end
