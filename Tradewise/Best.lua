-- "Best crafts" window: every recipe this character knows in one sortable table.
-- Four views:
--   From my bags  what crafting the mats you have earns over selling them raw
--   Buy & craft   profit per craft when you buy the mats at today's prices
--   Queue         your craft queue and restock targets, with one shopping list
--   Leveling      the cheapest recipes per skill point
-- The left half of the Tradewise window: it folds away beside the profession window,
-- which is a recipe list already, and unfolds at the auction house and on its own.
local _, ns = ...
local Best = {}
ns.Best = Best

local UI = ns.UI
local C = ns.Calc
local WIDTH, ROW_H, NROWS = 892, 28, 12
local TOP = 132                          -- first row, from the window's top
local HEIGHT = TOP + NROWS * ROW_H + 48
local ROAD_H = 4 * ROW_H                 -- the Skill Road (Leveling view) takes four rows' space
local ROAD_L, ROAD_R = 34, WIDTH - 40    -- its track, from the window's left
local TRIM = { 0.78, 0.62, 0.32 }
local GOLD, DIM, WIN, LOSE, WARN = "ffd100", "a69d86", "3ecf6a", "ef5a4f", "f0a43a"
local MAX_CHIPS = 6
local MAX_COLS = 8

local win
local offset = 0                         -- scroll position, in rows
local filter = ""                        -- the search box's text, lower case (not saved)

local function color(hex, s) return "|cff" .. hex .. s .. "|r" end
local function money(c) return C.FormatMoney(math.floor(c + 0.5)) end
local function signed(c) return (c >= 0 and "+" or "-") .. money(math.abs(c)) end
local function pctText(p) return ("%+d%%"):format(math.floor(p * 100 + (p >= 0 and 0.5 or -0.5))) end
-- An empty cell: a grey dash. Hover the row for why it's empty.
local BLANK = color(DIM, "-")
local function rateText(r)
  if not r or not r.perDay then return BLANK end
  local n = r.perDay
  local s = n >= 10 and ("%d"):format(math.floor(n + 0.5)) or ("%.1f"):format(n)
  return r.source == "market" and color(DIM, "~") .. s or s
end

---------------------------------------------------------------------------
-- views: columns are { key, label, w, kind } after the recipe column
-- kinds: money (signed, coloured, with a bar if `bar`), cost (plain money),
-- int, pct, rate, days, trend, text
---------------------------------------------------------------------------
local VIEWS = {
  bags = { label = "From my bags", default = "main",
    desc = "What crafting the mats you already have earns, compared with selling those mats raw.", cols = {
    { key = "canMake", label = "Can make", w = 62, kind = "int" },
    { key = "main", label = "Total gain", w = 124, kind = "money", bar = true },
    { key = "second", label = "Per craft", w = 78, kind = "money" },
    { key = "pct", label = "vs selling", w = 62, kind = "pct" },
    { key = "rate", label = "Sells / day", w = 70, kind = "rate" },
    { key = "perDay", label = "Gain / day", w = 82, kind = "money" },
    { key = "trend", label = "Price, 7 days", w = 112, kind = "trend" },
  } },
  buy = { label = "Buy & craft", default = "main",
    desc = "Profit per craft if you buy every mat at today's auction price, then craft and sell.", cols = {
    { key = "canMake", label = "Can make", w = 62, kind = "int" },
    { key = "main", label = "Profit / craft", w = 124, kind = "money", bar = true },
    { key = "second", label = "Mats cost", w = 78, kind = "cost" },
    { key = "pct", label = "Margin", w = 62, kind = "pct" },
    { key = "rate", label = "Sells / day", w = 70, kind = "rate" },
    { key = "perDay", label = "Profit / day", w = 82, kind = "money" },
    { key = "trend", label = "Price, 7 days", w = 112, kind = "trend" },
  } },
  queue = { label = "Queue", default = "planned",
    desc = "Your crafting session: queued crafts and items you keep stocked. Shop once, then Craft next.", cols = {
    { key = "queued", label = "Queued", w = 70, kind = "queue" },
    { key = "target", label = "Keep stocked", w = 84, kind = "target" },
    { key = "stock", label = "Have + listed", w = 80, kind = "int" },
    { key = "planned", label = "To craft", w = 56, kind = "int" },
    { key = "canNow", label = "Craftable now", w = 82, kind = "int" },
    { key = "main", label = "Profit", w = 104, kind = "money", bar = true },
    { key = "rate", label = "Sells / day", w = 66, kind = "rate" },
    { key = "daysToSell", label = "Days left", w = 56, kind = "days" },
  } },
  level = { label = "Leveling", default = "perPoint", asc = true,
    desc = "The cheapest recipes for your next skill points. Lowest cost per point first.", cols = {
    { key = "guide", label = "Guide", w = 56, kind = "text" },
    { key = "chance", label = "Colour", w = 90, kind = "text" },
    { key = "points", label = "Points / craft", w = 84, kind = "text" },
    { key = "matsCost", label = "Mats cost", w = 84, kind = "cost" },
    { key = "value", label = "Result sells for", w = 90, kind = "cost" },
    { key = "perPoint", label = "Cost / point", w = 100, kind = "cost" },
    { key = "canMake", label = "Craftable now", w = 86, kind = "int" },
  } },
}
local VIEW_ORDER = { "bags", "buy", "queue", "level" }
local NAME_X, NAME_W = 14, 214

local function modeOf() local m = ns.db.bestMode or "bags"; return VIEWS[m] and m or "bags" end

-- Does a recipe match the search text? Its crafted item's name, the recipe's own name
-- and its reagents' names all count, so "silk" finds everything made from silk.
function Best.Matches(e, text)
  if not text or text == "" then return true end
  local function has(s) return s and s:lower():find(text, 1, true) ~= nil end
  if has(e.name) then return true end
  local r = ns.db.recipes[e.recipeID]
  if not r then return false end
  if has(r.name) then return true end
  for _, rg in ipairs(r.reagents or {}) do
    if has((C_Item.GetItemInfo(rg.itemID))) then return true end
  end
  return false
end

function Best.SetFilter(text)
  filter = strtrim((text or "")):lower()
  offset = 0
  Best.Refresh()
end

---------------------------------------------------------------------------
-- data
---------------------------------------------------------------------------
local function trendFor(itemID)
  if not (itemID and ns.Trends and ns.Trends.CandlesForItem) then return nil end
  local ok, cs = pcall(ns.Trends.CandlesForItem, itemID, 7)
  if not ok or not cs or #cs < 2 or not cs[1].l or cs[1].l <= 0 then return nil end
  -- start vs end from the median of three days at each end, not two single noisy days
  local lows = {}
  for _, c in ipairs(cs) do table.insert(lows, c.l) end
  local change = ns.Trends.Change(lows)
  if not change then return nil end
  return { candles = cs, change = change }
end

local rateCache = {}
local function rateFor(itemID)
  if not (itemID and ns.Sales) then return nil end
  if rateCache[itemID] == nil then
    local ok, r = pcall(ns.Sales.Rate, itemID)
    rateCache[itemID] = ok and r or false
  end
  return rateCache[itemID] or nil
end

-- Expected relisting cost per craft: the deposits you typically lose to expiries for
-- each unit sold (Sales.RelistCost), times the units a craft makes. It's taken off the
-- per-craft numbers, so profit per craft and gold per day agree.
local function relistPerCraft(e)
  return (e.rate and e.rate.relist or 0) * (e.yield or 1)
end

-- Units you can expect to sell per day. From your bags you can't sell more than the
-- crafts your mats allow, so that caps it there.
local function unitsPerDay(e, mode)
  local r = e.rate
  if not (r and r.perDay) then return nil end
  if mode == "bags" and e.canMake then return math.min(r.perDay, e.canMake * (e.yield or 1)) end
  return r.perDay
end

-- Gold per day from a per-craft amount (relisting cost already taken off).
local function perDay(amount, e, mode)
  local units = unitsPerDay(e, mode)
  if not (units and amount) then return nil end
  return amount / (e.yield or 1) * units
end

local function values(e, mode)
  local v = { name = e.name, canMake = e.canMake, trend = e.trend and e.trend.change or nil,
    rate = e.rate and e.rate.perDay or nil }
  local relist = relistPerCraft(e)
  if mode == "bags" or mode == "buy" then
    local s = e[mode]
    if s.status == "ok" then
      if mode == "bags" then
        local per = s.per - relist
        v.main, v.second = per * e.canMake, per
        v.pct = (s.sellMats and s.sellMats > 0) and v.main / s.sellMats or s.pct
        v.perDay = perDay(per, e, mode)
      else
        local per = s.per - relist
        v.main, v.second = per, s.spend
        v.pct = (s.spend and s.spend > 0) and per / s.spend or s.pct
        v.perDay = perDay(per, e, mode)
      end
    end
  elseif mode == "queue" then
    v.queued, v.target, v.stock, v.planned, v.canNow = e.queued, e.target, e.stock, e.planned, e.canNow
    if e.buy.status == "ok" then v.main = (e.buy.per - relist) * e.planned end
    -- how long what you have and have listed takes to sell at your expected rate
    if e.rate and e.rate.perDay and e.rate.perDay > 0 and e.stock then v.daysToSell = e.stock / e.rate.perDay end
  elseif mode == "level" then
    v.perPoint, v.matsCost, v.value, v.points, v.chance = e.perPoint, e.matsCost, e.value, e.points, e.diff
    v.guide = e.guide == "now" and 1 or (e.guide == "next" and 2 or nil)
  end
  return v
end

local function statusOf(e, mode)
  if mode == "bags" or mode == "buy" then return e[mode].status end
  if mode == "queue" then return e.buy.status == "ok" and "ok" or e.buy.status end
  return e.status
end

-- Sorted, filtered rows for the current settings.
function Best.Rows()
  local db = ns.db
  local mode = modeOf()
  local view = VIEWS[mode]
  rateCache = {}
  local all, allChars
  if mode == "level" then
    all, allChars = ns.Leveling.Rows(), ns.Recipes.KnownHere() == nil
  else
    all, allChars = ns.Recipes.Opportunities()
  end
  local profs, seen = {}, {}
  local rows = {}
  local unfiltered = 0                   -- rows the search box hid
  for _, e in ipairs(all) do
    if not seen[e.profession] then seen[e.profession] = true; table.insert(profs, e.profession) end
    local keep = not db.bestProf or db.bestProf == e.profession
    if keep and mode == "queue" then
      e.queued, e.target = ns.Queue.Count(e.recipeID), ns.Queue.Target(e.recipeID)
      e.planned = ns.Queue.Planned(e.recipeID)
      keep = e.queued > 0 or e.target ~= nil
      if keep then
        e.stock = ns.Queue.Stock(e.outItemID)
        e.canNow = ns.Queue.CanCraftNow(e.recipeID)
      end
    end
    if keep and db.bestOnlyGains and mode ~= "queue" then
      local st = statusOf(e, mode)
      if mode == "level" then keep = st ~= "nodata"
      else
        local s = e[mode]
        local main = s.status == "ok" and (mode == "bags" and s.total or s.per)
        keep = st == "missing" or (main and main > 0)
      end
    end
    if keep and filter ~= "" and not Best.Matches(e, filter) then keep = false; unfiltered = unfiltered + 1 end
    if keep then table.insert(rows, e) end
  end
  table.sort(profs)
  local key = db.bestSortBy and db.bestSortBy[mode] or view.default
  local desc
  if db.bestDescBy and db.bestDescBy[mode] ~= nil then desc = db.bestDescBy[mode] else desc = not view.asc end
  for _, e in ipairs(rows) do
    if e.outItemID and mode ~= "level" then e.rate = rateFor(e.outItemID) end
    if key == "trend" and e.trend == nil then e.trend = trendFor(e.outItemID) or false end
    e.v = values(e, mode)
  end
  table.sort(rows, function(a, b)
    local function rank(e)
      if mode == "level" and e.guide == "now" then return -1 end -- the guide's recipe first
      local st = statusOf(e, mode)
      return st == "ok" and 0 or (st == "missing" and 1 or 2)
    end
    local ra, rb = rank(a), rank(b)
    if ra ~= rb then return ra < rb end
    local va, vb = a.v[key], b.v[key]
    if va == false then va = nil end
    if vb == false then vb = nil end
    if va ~= nil and vb ~= nil and va ~= vb then
      if desc then return va > vb else return va < vb end
    end
    if (va == nil) ~= (vb == nil) then return va ~= nil end
    return a.name < b.name
  end)
  return rows, profs, allChars, #all, key, desc, unfiltered
end

---------------------------------------------------------------------------
-- window
---------------------------------------------------------------------------
local function setChip(b, label, on)
  b.text:SetText(label)
  local w = b.text.GetStringWidth and b.text:GetStringWidth()
  if type(w) ~= "number" or w <= 0 then w = #label * 6 end
  b.w = math.min(150, w + 18)
  b:SetWidth(b.w); b.text:SetWidth(b.w)
  b:SetActive(on)
end

-- Column x positions for a view (relative to the window).
local function layout(view)
  local xs, x = {}, NAME_X + NAME_W + 4
  for i, col in ipairs(view.cols) do xs[i] = x; x = x + col.w + 4 end
  return xs
end

-- A small button. "+": left-click +1, shift-click +5, right-click -1 (-5 with shift).
-- "-" (sign -1): left-click -1, shift-click -5, right-click: all the way to 0.
local function stepper(parent, onStep, sign)
  sign = sign or 1
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(18, 18)
  b.bg = UI.Tex(b, "BACKGROUND", 0.29, 0.22, 0.09, 1)
  b.bg:SetAllPoints()
  UI.Outline(b, 0.6, 0.48, 0.25, 1)
  b.text = UI.Text(b, "GameFontNormalSmall", "CENTER", 18)
  b.text:SetPoint("CENTER", 0, 0)
  b.text:SetText(sign > 0 and "+" or "-")
  b:RegisterForClicks("AnyUp")
  b:SetScript("OnClick", function(self, button)
    local n = ((IsShiftKeyDown and IsShiftKeyDown()) and 5 or 1) * sign
    if button == "RightButton" then n = sign > 0 and -n or "all" end
    onStep(self, n)
  end)
  return b
end

local function newRow(i)
  local r = CreateFrame("Button", nil, win)
  r:SetSize(WIDTH - 20, ROW_H)
  r:SetPoint("TOPLEFT", 10, -(TOP + (i - 1) * ROW_H))
  r.bg = UI.Tex(r, "BACKGROUND", 0.24, 0.81, 0.42, 0)
  r.bg:SetAllPoints()
  r.sep = UI.Tex(r, "BORDER", 0.18, 0.14, 0.09, 1)
  r.sep:SetPoint("BOTTOMLEFT"); r.sep:SetPoint("BOTTOMRIGHT"); r.sep:SetHeight(1)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  r.icon = UI.IconBox(r, 22)
  r.icon:SetPoint("LEFT", 4, 0)
  r.name = UI.Text(r, "GameFontHighlight", "LEFT", 158)
  r.name:SetPoint("TOPLEFT", 32, -3)
  r.prof = UI.Text(r, "GameFontDisableSmall", "LEFT", 158)
  r.prof:SetPoint("TOPLEFT", 32, -16)
  -- queue button beside the name (every view but Leveling)
  r.qbtn = stepper(r, function(self, n) if r.recipeID then ns.Queue.Add(r.recipeID, n) end end)
  r.qbtn:SetPoint("LEFT", NAME_X - 10 + NAME_W - 20, 0)
  UI.Hint(r.qbtn, "Queue", "Left-click: queue 1 more craft. Shift-click: 5 more. Right-click: 1 fewer (shift: 5).")
  r.qmbtn = stepper(r, function(self, n)
    if not r.recipeID then return end
    ns.Queue.Add(r.recipeID, n == "all" and -ns.Queue.Count(r.recipeID) or n)
  end, -1)
  r.qmbtn:SetPoint("RIGHT", r.qbtn, "LEFT", -3, 0)
  UI.Hint(r.qmbtn, "Queue", "Left-click: 1 fewer craft. Shift-click: 5 fewer. Right-click: take it off the queue.")
  r.cells, r.bars = {}, {}
  for c = 1, MAX_COLS do
    r.cells[c] = UI.Text(r, "GameFontHighlight", "RIGHT", 80)
    r.bars[c] = UI.Tex(r, "ARTWORK", 0.24, 0.81, 0.42, 1)
    r.bars[c]:SetHeight(6); r.bars[c]:Hide()
  end
  -- restock stepper (Queue view, "Keep stocked" column)
  r.tbtn = stepper(r, function(self, n)
    if not r.recipeID then return end
    ns.Queue.SetTarget(r.recipeID, math.max(0, (ns.Queue.Target(r.recipeID) or 0) + n))
  end)
  UI.Hint(r.tbtn, "Keep stocked", "How many to keep in your bags, bank and listed on the auction house. Whatever is short gets added to the plan. Left-click +1, shift +5, right-click -1.")
  r.tmbtn = stepper(r, function(self, n)
    if not r.recipeID then return end
    ns.Queue.SetTarget(r.recipeID, n == "all" and 0 or math.max(0, (ns.Queue.Target(r.recipeID) or 0) + n))
  end, -1)
  r.tmbtn:SetPoint("RIGHT", r.tbtn, "LEFT", -3, 0)
  UI.Hint(r.tmbtn, "Keep stocked", "Left-click -1, shift -5. Right-click: stop keeping it stocked.")
  r.spark = CreateFrame("Frame", nil, r)
  r.spark:SetSize(60, 18)
  r.sparkLines = {}
  r.trend = UI.Text(r, "GameFontHighlightSmall", "RIGHT", 44)
  r.wide = UI.Text(r, "GameFontHighlightSmall", "RIGHT", 420)  -- spans columns for notes
  r.wide:SetPoint("RIGHT", -10, 0)
  r:RegisterForClicks("AnyUp")
  r:SetScript("OnClick", function(self)
    if self.recipeID then UI.ShowRecipe(self.recipeID); Best.Refresh() end
  end)
  r:SetScript("OnEnter", function(self) Best.RowTooltip(self) end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return r
end

---------------------------------------------------------------------------
-- The Skill Road: the guide's whole 1-300 route as one strip, with you on it,
-- pins for trips (trainer ranks, pattern vendors) and cards for the next stops.
---------------------------------------------------------------------------
local ROAD_COLOURS = {
  { 0.30, 0.50, 0.78 }, { 0.62, 0.44, 0.28 }, { 0.42, 0.60, 0.46 }, { 0.56, 0.42, 0.66 }, { 0.78, 0.52, 0.22 },
  { 0.62, 0.30, 0.42 }, { 0.36, 0.62, 0.66 }, { 0.70, 0.66, 0.36 }, { 0.46, 0.40, 0.74 }, { 0.50, 0.56, 0.62 },
}
local RANKS = { { 50, "Journeyman" }, { 125, "Expert" }, { 200, "Artisan" } }

-- Where a step's pattern is sold, as a short pin label ("Darnall"), or nil for trainer steps.
function Best.ErrandOf(step)
  local how = step[5] or ""
  if how:find("^Trainer") or how:find("^Known") then return nil end
  if how:find("^Questline") then return "Quest" end
  local npc = how:match("from ([^%(%.,]+)")
  return npc and (npc:gsub("%s+$", "")) or nil
end

local function roadX(skill) return (skill - 1) / 299 * (ROAD_R - ROAD_L) end

local function createRoad()
  local road = CreateFrame("Frame", nil, win)
  win.road = road
  road:SetPoint("TOPLEFT", 0, -98)
  road:SetSize(WIDTH, ROAD_H)
  local track = CreateFrame("Frame", nil, road)
  track:SetPoint("TOPLEFT", ROAD_L, -20)
  track:SetSize(ROAD_R - ROAD_L, 12)
  road.track = track
  local back = UI.Tex(track, "BACKGROUND", 0, 0, 0, 1)
  back:SetPoint("TOPLEFT", -1, 1); back:SetPoint("BOTTOMRIGHT", 1, -1)
  UI.Outline(CreateFrame("Frame", nil, track), 0.35, 0.27, 0.16, 1)
  road.lo = UI.Text(road, "GameFontDisableSmall", "RIGHT", 24)
  road.lo:SetPoint("RIGHT", track, "LEFT", -5, 0); road.lo:SetText("1")
  road.hi = UI.Text(road, "GameFontDisableSmall", "LEFT", 30)
  road.hi:SetPoint("LEFT", track, "RIGHT", 5, 0); road.hi:SetText("300")
  road.segs, road.pins = {}, {}
  -- current step outline and "you" marker
  road.cur = CreateFrame("Frame", nil, track)
  road.cur:SetFrameLevel((track:GetFrameLevel() or 1) + 5)
  UI.Outline(road.cur, 1, 0.82, 0, 1)
  road.you = UI.Tex(track, "OVERLAY", 1, 1, 1, 1)
  road.you:SetSize(2, 26)
  road.youLabel = UI.Text(road, "GameFontNormalSmall", "CENTER", 80)
  -- next-stop cards
  road.cards = {}
  local cw = (ROAD_R - ROAD_L + 40 - 16) / 3
  for i = 1, 3 do
    local c = CreateFrame("Button", nil, road)
    c:SetSize(cw, 50)
    c:SetPoint("TOPLEFT", ROAD_L - 20 + (i - 1) * (cw + 8), -58)
    c.bg = UI.Tex(c, "BACKGROUND", 0.08, 0.06, 0.04, 1)
    c.bg:SetAllPoints()
    UI.Outline(c, 0.29, 0.23, 0.13, 1)
    c.k = UI.Text(c, "GameFontNormalSmall", "LEFT", cw - 16)
    c.k:SetPoint("TOPLEFT", 8, -5)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(14, 14); c.icon:SetPoint("TOPLEFT", 8, -18)
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.name = UI.Text(c, "GameFontHighlight", "LEFT", cw - 34)
    c.name:SetPoint("TOPLEFT", 27, -18)
    c.info = UI.Text(c, "GameFontDisableSmall", "LEFT", cw - 16)
    c.info:SetPoint("TOPLEFT", 8, -34)
    c:SetScript("OnClick", function(self) if self.recipeID then UI.ShowRecipe(self.recipeID); Best.Refresh() end end)
    c:SetScript("OnEnter", function(self) Best.StepTooltip(self, self.step, self.recipeID) end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    road.cards[i] = c
  end
  return road
end

function Best.StepTooltip(owner, st, recipeID, entry)
  if not st then return end
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
  GameTooltip:AddLine(st[4])
  GameTooltip:AddDoubleLine(("Skill %d to %d"):format(st[1], st[2]), st[3] and ("about " .. st[3] .. " crafts") or "", 1, 0.82, 0, 1, 1, 1)
  GameTooltip:AddLine(st[5], 0.8, 0.8, 0.8, true)
  if entry and entry.matsCost then
    GameTooltip:AddDoubleLine("Mats per craft today", money(entry.matsCost), 0.65, 0.6, 0.5, 1, 1, 1)
  end
  if not recipeID and st[4] ~= "Disenchant" then GameTooltip:AddLine("You don't know this recipe yet.", 0.94, 0.64, 0.23) end
  if recipeID then GameTooltip:AddLine("Click to open it in the panel.", 0.65, 0.6, 0.5) end
  GameTooltip:Show()
end

local function knownByName(rows)
  local byName = {}
  for _, e in ipairs(rows or {}) do
    byName[ns.Guides.Norm(e.name)] = e
    local r = ns.db.recipes[e.recipeID]
    if r and r.name then byName[ns.Guides.Norm(r.name)] = e end
  end
  return byName
end

function Best.FillRoad(adv, rows)
  local road = win.road or createRoad()
  road:Show()
  local steps, skill, cur = adv.steps, adv.skill, adv.index
  local byName = knownByName(rows)
  local function stepEntry(st) return byName[ns.Guides.Norm(st[4])] end
  local function stepRecipe(st) local e = stepEntry(st); return e and e.recipeID or ns.Guides.KnownRecipe(st) end

  -- segments, one colour per recipe
  local colourOf, nextColour = {}, 1
  for i, st in ipairs(steps) do
    local seg = road.segs[i]
    if not seg then
      seg = CreateFrame("Button", nil, road.track)
      seg.tex = seg:CreateTexture(nil, "ARTWORK")
      seg.tex:SetAllPoints()
      seg:SetScript("OnEnter", function(self) Best.StepTooltip(self, self.step, self.recipeID, self.entry) end)
      seg:SetScript("OnLeave", function() GameTooltip:Hide() end)
      seg:SetScript("OnClick", function(self) if self.recipeID then UI.ShowRecipe(self.recipeID); Best.Refresh() end end)
      road.segs[i] = seg
    end
    local key = ns.Guides.Norm(st[4])
    if not colourOf[key] then colourOf[key] = ROAD_COLOURS[(nextColour - 1) % #ROAD_COLOURS + 1]; nextColour = nextColour + 1 end
    local c = colourOf[key]
    local x0, x1 = roadX(st[1]), roadX(st[2])
    seg:ClearAllPoints(); seg:SetPoint("TOPLEFT", road.track, "TOPLEFT", x0, 0)
    seg:SetSize(math.max(1, x1 - x0 - 1), 12)
    if i < cur then seg.tex:SetColorTexture(c[1] * 0.35 + 0.08, c[2] * 0.35 + 0.08, c[3] * 0.35 + 0.08, 1)
    elseif i == cur then seg.tex:SetColorTexture(math.min(1, c[1] * 1.25), math.min(1, c[2] * 1.25), math.min(1, c[3] * 1.25), 1)
    else seg.tex:SetColorTexture(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8, 1) end
    seg.step, seg.entry, seg.recipeID = st, stepEntry(st), stepRecipe(st)
    seg:Show()
  end
  for i = #steps + 1, #road.segs do road.segs[i]:Hide() end
  local st = steps[cur]
  road.cur:ClearAllPoints()
  road.cur:SetPoint("TOPLEFT", road.track, "TOPLEFT", roadX(st[1]) - 1, 1)
  road.cur:SetSize(math.max(3, roadX(st[2]) - roadX(st[1]) + 1), 14)
  road.you:ClearAllPoints(); road.you:SetPoint("CENTER", road.track, "LEFT", roadX(skill), 0)
  road.youLabel:ClearAllPoints(); road.youLabel:SetPoint("BOTTOM", road.track, "TOPLEFT", roadX(skill), 6)
  road.youLabel:SetText("|cffffffffYOU " .. skill .. "|r")

  -- pins: trainer ranks and pattern vendors (each vendor once)
  local pins, seen = {}, {}
  for _, r in ipairs(RANKS) do table.insert(pins, { at = r[1], label = r[2], rank = true }) end
  for _, s in ipairs(steps) do
    local who = Best.ErrandOf(s)
    if who and not seen[who] then seen[who] = true; table.insert(pins, { at = s[1], label = who }) end
  end
  table.sort(pins, function(a, b) return a.at < b.at end)
  local lastLabelX = -100
  for i, p in ipairs(pins) do
    local pin = road.pins[i]
    if not pin then
      pin = CreateFrame("Frame", nil, road)
      pin:SetSize(9, 9)
      pin.tex = pin:CreateTexture(nil, "OVERLAY")
      pin.tex:SetSize(7, 7); pin.tex:SetPoint("CENTER")
      if pin.tex.SetRotation then pcall(pin.tex.SetRotation, pin.tex, math.pi / 4) end
      pin.label = UI.Text(road, "GameFontDisableSmall", "CENTER", 90)
      road.pins[i] = pin
    end
    local x = ROAD_L + roadX(p.at)
    pin:ClearAllPoints(); pin:SetPoint("CENTER", road, "TOPLEFT", x, -39)
    local passed = p.at <= skill
    if p.rank then pin.tex:SetColorTexture(0.85, 0.66, 0.29, passed and 0.4 or 1)
    else pin.tex:SetColorTexture(0.64, 0.21, 0.93, passed and 0.4 or 1) end
    pin.label:ClearAllPoints(); pin.label:SetPoint("TOP", road, "TOPLEFT", x, -45)
    if x - lastLabelX >= 64 then
      pin.label:SetText(passed and color("6b6455", p.label) or p.label); pin.label:Show(); lastLabelX = x
    else pin.label:Hide() end
    pin:Show()
  end
  for i = #pins + 1, #road.pins do road.pins[i]:Hide(); road.pins[i].label:Hide() end

  -- next stops
  local tags = { "Now", "Next", "Then" }
  for i, c in ipairs(road.cards) do
    local s = steps[cur + i - 1]
    c.step = s
    if s then
      local e = stepEntry(s)
      local id = stepRecipe(s)
      c.recipeID = id
      local n = i == 1 and adv.left or s[3]
      c.k:SetText(color(i == 1 and GOLD or "a58a55", ("%s  %d-%d"):format(tags[i]:upper(), s[1], s[2])))
      local icon = e and e.outItemID and select(2, UI.ItemInfo(e.outItemID)) or "Interface\\Icons\\INV_Misc_Note_01"
      c.icon:SetTexture(icon)
      c.name:SetText(s[4] .. (n and color(DIM, "  x" .. n) or ""))
      local info
      if s[4] == "Disenchant" then info = "disenchant green items"
      elseif not id then info = color(WARN, "Learn: " .. (s[5]:gsub("%..*$", ""):gsub(" %(.*$", "")))
      elseif e and e.matsCost then
        info = i == 1 and (money(e.matsCost) .. " each" .. ((e.canMake or 0) > 0 and (" · you can make " .. e.canMake) or ""))
          or ("about " .. money(e.matsCost * (n or 1)) .. " of mats")
      else info = "price unknown" end
      c.info:SetText(info)
      if i == 1 then c.bg:SetColorTexture(0.17, 0.13, 0.06, 1); c:SetOutlineColor(1, 0.82, 0, 1)
      else c.bg:SetColorTexture(0.08, 0.06, 0.04, 1); c:SetOutlineColor(0.29, 0.23, 0.13, 1) end
      c:Show()
    else
      c:Hide()
    end
  end
end

-- The leveling guide line under the title, for the picked profession.
function Best.GuideLine(prof, profs)
  local G = ns.Guides
  if not prof then
    for _, p in ipairs(profs or {}) do
      if G.SkillLineOf(p) and ns.Leveling.Skill(p) then
        return "The Guide column marks the recipes " .. G.SOURCE .. " uses at your skill. Pick a profession above for its next step."
      end
    end
    return nil
  end
  local adv = G.Advice(prof)
  if not adv then return nil end
  if adv.done then return ("%s is at %d: the guide is done."):format(prof, adv.skill), nil end
  local st = adv.step
  local nextStep = adv.steps[adv.index + 1]
  local count = adv.left and ("about " .. adv.left .. " ") or ""
  local what = st[4] == "Disenchant" and ("disenchant green items to " .. st[2])
    or (("craft %s%s|r to %d"):format(count .. "|cffffffff", st[4], st[2]))
  local text = ("Guide at %d: %s"):format(adv.skill, what)
  if not adv.recipeID and st[4] ~= "Disenchant" then
    text = text .. color(WARN, "  (learn it: " .. st[5]:gsub("%..*$", "") .. ")")
  elseif nextStep then
    text = text .. ", then " .. nextStep[4]
  end
  return text .. color(DIM, "  (hover: full route)"), adv
end

function Best.GuideTooltip(owner)
  local adv = win and win.guideAdvice
  if not adv then return end
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMLEFT")
  GameTooltip:AddLine(adv.profession .. " leveling guide")
  GameTooltip:AddLine(ns.Guides.SOURCE .. ", Nov 2026. Crafts are averages.", 0.65, 0.6, 0.5)
  if not adv.done then
    for i, st in ipairs(adv.steps) do
      if i >= adv.index - 1 and i <= adv.index + 7 then
        local cur = i == adv.index
        local r, g, b = 0.75, 0.75, 0.75
        if cur then r, g, b = 1, 0.82, 0 elseif i < adv.index then r, g, b = 0.45, 0.45, 0.45 end
        GameTooltip:AddDoubleLine(("%d-%d  %s"):format(st[1], st[2], st[4]), st[3] and ("x" .. st[3]) or "", r, g, b, r, g, b)
        if cur or st[5] ~= "Trainer" then GameTooltip:AddLine("      " .. st[5], 0.6, 0.6, 0.6, true) end
      end
    end
    if adv.index + 7 < #adv.steps then GameTooltip:AddLine(("... %d more steps to 300"):format(#adv.steps - adv.index - 7), 0.6, 0.6, 0.6) end
  end
  GameTooltip:Show()
end

function Best.RowTooltip(self)
  local e = self.entry
  if not e then return end
  local mode = modeOf()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(e.name)
  GameTooltip:AddLine(e.profession, 0.65, 0.62, 0.53)
  local function line(t, r, g, b) GameTooltip:AddLine(t, r or 1, g or 1, b or 1, true) end
  if mode == "level" then
    if e.guide and e.guideStep then
      local st = e.guideStep
      line(("%s: %s uses this recipe from %d to %d%s."):format(e.guide == "now" and "Guide, now" or "Guide, coming up",
        ns.Guides.SOURCE, st[1], st[2], st[3] and (" (about " .. (e.guideLeft or st[3]) .. " crafts" .. (e.guide == "now" and " left" or "") .. ")") or ""), 1, 0.82, 0)
    end
    if e.status == "nodata" then line("Open this profession's window once so I can see the recipe's colour.")
    elseif e.status == "missing" then line((e.missingName or "A reagent") .. " has no price.", 0.94, 0.64, 0.23)
    else
      local colour = (ns.Leveling.COLOUR[e.diff] or "?"):gsub("^%l", string.upper)
      line(("%s recipe: about a %d%% chance of a skill point per craft, so %.2f points on average. The real chance depends on where your skill sits in the colour's range."):format(
        colour, math.floor(ns.Leveling.CHANCE[e.diff] * 100 + 0.5), e.points))
      local netText = e.net >= 0 and ("costs " .. money(e.net)) or ("earns " .. money(-e.net))
      line(("Mats cost %s, and the result sells for %s. Each craft %s, about %s per skill point."):format(
        money(e.matsCost), e.value and money(e.value) or "nothing (no price)", netText,
        e.perPoint >= 0 and money(e.perPoint) or ("a gain of " .. money(-e.perPoint))))
    end
  else
    local s = mode == "queue" and e.buy or e[mode]
    if s.status == "ok" then
      if mode == "bags" then
        line(("Crafting %d and selling them earns %s more than selling the mats they use."):format(e.canMake, money(s.total)))
      else
        line(("Buying the mats for one craft costs %s. Crafting and selling it then earns %s %s."):format(
          money(s.spend), money(math.abs(s.per)), s.per >= 0 and "profit" or "less than the mats cost"))
      end
      if s.route == "disenchant" then line("Disenchanting the result pays more than selling it.", 0.64, 0.21, 0.93) end
    elseif s.status == "missing" then
      line((s.missingName or "A reagent") .. " has no price. Scan the auction house or type a price for it in the panel.", 0.94, 0.64, 0.23)
    elseif s.status == "nomats" then
      line("You don't have the mats for one craft. Switch to \"Buy & craft\" to see what it earns if you buy them.")
    elseif s.status == "nobuy" then
      line((s.missingName or "A reagent") .. " isn't on the auction house, so it can't be bought there.")
    end
    local r = e.rate
    if r and r.perDay then
      if r.source == "you" then
        if r.mine.listedDays then
          line(("You sold %d over the %.1f days you had it listed (%.1f a day)."):format(r.mine.sold, r.mine.listedDays, r.perDay), 0.8, 0.8, 0.8)
        else
          line(("You sold %d in the last 14 days (%.1f a day)."):format(r.mine.sold, r.perDay), 0.8, 0.8, 0.8)
        end
      else
        line(("About %.1f a day leave the auction house (from Auctionator's daily counts: a rough guide, it can't tell sales from expiries or see reposts). Your share, %d%% %s, is about %.1f a day."):format(
          r.marketPerDay or r.perDay, math.floor((r.share or 1) * 100 + 0.5),
          r.shareAssumed and "(assumed: you have none listed; see Options)" or "of what's listed", r.perDay), 0.8, 0.8, 0.8)
      end
      if mode == "bags" and e.canMake and r.perDay > e.canMake * (e.yield or 1) then
        line(("Gain / day counts only the %d your bags can make."):format(math.floor(e.canMake * (e.yield or 1) + 0.5)), 0.8, 0.8, 0.8)
      end
      if mode == "queue" and e.v and e.v.daysToSell then
        line(("What you have and have listed (%d) takes about %.1f days to sell."):format(e.stock or 0, e.v.daysToSell), 0.8, 0.8, 0.8)
      end
    else
      line("Sale rate unknown: needs a few days of Auctionator scans or your own sales.", 0.65, 0.62, 0.53)
    end
    local m = r and r.mine
    if m and m.outcomes > 0 then
      line(("Your auctions: %d sold, %d expired, %d cancelled (%d%% of those that ran their course sold)."):format(m.sold, m.expired, m.cancelled,
        math.floor((m.sellThrough or 0) * 100 + 0.5)), 0.8, 0.8, 0.8)
      if m.depositLost > 0 then
        line(("Deposits lost: %s%s."):format(money(m.depositLost), m.lossPerSale and (", about " .. money(m.lossPerSale) .. " per sale") or ""), 0.94, 0.64, 0.23)
      end
    end
    if r and r.relist and r.relist > 0 and mode ~= "level" then
      line(("Profit here already takes off about %s per craft for relisting (deposits lost to expiries)."):format(money(relistPerCraft(e))), 0.94, 0.64, 0.23)
    end
  end
  GameTooltip:AddLine("Click to open it in the panel.", 0.65, 0.62, 0.53)
  GameTooltip:Show()
end

local function create()
  local panel = UI.panel
  win = CreateFrame("Frame", "TradewiseBest", panel, "BackdropTemplate")
  win:SetSize(WIDTH, HEIGHT)
  win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  win:SetBackdropColor(0.095, 0.074, 0.05, 0.97) -- the panel's colour: one window
  win:SetBackdropBorderColor(TRIM[1], TRIM[2], TRIM[3], 1)
  win:EnableMouse(true)
  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, delta)
    offset = math.max(0, offset - delta * 3)
    Best.Refresh()
  end)
  win:Hide()

  local band = UI.Tex(win, "BACKGROUND", 0.2, 0.155, 0.1, 1)
  band:SetPoint("TOPLEFT", 3, -3); band:SetPoint("TOPRIGHT", -3, -3); band:SetHeight(62)
  UI.Gradient(band, { 0.23, 0.18, 0.11, 1 }, { 0.15, 0.115, 0.075, 1 })
  local bandLine = UI.Tex(win, "BORDER", 0.35, 0.27, 0.16, 1)
  bandLine:SetPoint("TOPLEFT", 3, -65); bandLine:SetPoint("TOPRIGHT", -3, -65); bandLine:SetHeight(1)
  UI.SkinFrame(win, band)
  if UI.Theme().flat then bandLine:SetColorTexture(0, 0, 0, 1) end

  win.title = UI.Text(win, "GameFontNormalLarge", "LEFT", 300)
  win.title:SetPoint("TOPLEFT", 16, -14)
  win.title:SetText("Best crafts")
  -- The line under the title gets the window's whole width, below the view tabs: the
  -- leveling guide's line is long, and at 520 px beside the tabs it was cut off.
  win.sub = UI.Text(win, "GameFontDisableSmall", "LEFT", WIDTH - 32)
  win.sub:SetPoint("TOPLEFT", 16, -42)
  -- hover the guide line for the whole route
  win.subHover = CreateFrame("Frame", nil, win)
  win.subHover:SetPoint("TOPLEFT", win.sub, "TOPLEFT", -2, 3)
  win.subHover:SetSize(WIDTH - 28, 16)
  win.subHover:EnableMouse(true)
  win.subHover:SetScript("OnEnter", function(self) Best.GuideTooltip(self) end)
  win.subHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  win.subHover:Hide()
  -- One window with the panel: this list is its left half, so it has no close button
  -- of its own (the panel's X closes both, "Hide list" folds this half away), and
  -- dragging it moves the whole window.
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", function() local fn = panel:GetScript("OnDragStart"); if fn then fn(panel) end end)
  win:SetScript("OnDragStop", function() local fn = panel:GetScript("OnDragStop"); if fn then fn(panel) end end)

  -- view switch
  win.modes = {}
  local x = -14
  local hints = {
    bags = "Ranks recipes by what crafting the mats you have earns over selling those mats raw.",
    buy = "Ranks recipes by profit per craft if you buy every auction-house mat at today's price, plus vendor supplies.",
    queue = "Your craft queue and restock targets. Queue crafts with the + beside any recipe.",
    level = "The cheapest recipes for your next skill points, from each recipe's colour and today's prices.",
  }
  for i = #VIEW_ORDER, 1, -1 do
    local m = VIEW_ORDER[i]
    local w = ({ bags = 96, buy = 84, queue = 60, level = 70 })[m]
    local b = ns.Chart.SegButton(win, VIEWS[m].label, w, function()
      ns.db.bestMode = m; offset = 0; Best.Refresh()
    end)
    b:SetPoint("TOPRIGHT", x, -14); x = x - w + 1
    b.mode = m
    UI.Hint(b, VIEWS[m].label, hints[m])
    table.insert(win.modes, b)
  end

  -- search, between the title and the view tabs: filters every view
  local search = CreateFrame("EditBox", "TradewiseBestSearch", win, "SearchBoxTemplate")
  UI.SkinWidget("edit", search)
  search:SetSize(180, 20)
  search:SetPoint("TOPRIGHT", win, "TOPRIGHT", x - 12, -14)
  search:SetAutoFocus(false)
  if type(search.Instructions) == "table" then search.Instructions:SetText("Find a recipe or mat") end
  search:HookScript("OnTextChanged", function(self) Best.SetFilter(self:GetText()) end)
  search:HookScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); Best.SetFilter("") end)
  search:HookScript("OnEnterPressed", function(self) self:ClearFocus() end)
  UI.Hint(search, "Find a recipe or mat", "Shows only recipes whose name, crafted item or reagents match. \"silk\" finds everything made from silk.")
  win.search = search

  -- profession chips and the gains-only switch
  win.chips = {}
  for i = 1, MAX_CHIPS do
    win.chips[i] = ns.Chart.SegButton(win, "", 60, function(self)
      ns.db.bestProf = self.prof; offset = 0; Best.Refresh()
    end)
    win.chips[i]:Hide()
  end
  win.gainsOnly = ns.Chart.SegButton(win, "", 60, function()
    ns.db.bestOnlyGains = not ns.db.bestOnlyGains; offset = 0; Best.Refresh()
  end)
  win.gainsOnly:SetPoint("TOPRIGHT", -14, -74)
  UI.Hint(win.gainsOnly, "Only gains", "Hides recipes that lose money or that you can't make (in Leveling: recipes whose colour isn't known yet). Recipes missing a price stay, so you can fix them.")

  -- column headers
  win.heads = {}
  for i = 0, MAX_COLS do
    local h = CreateFrame("Button", nil, win)
    h:SetHeight(18)
    h.text = UI.Text(h, "GameFontNormalSmall", i == 0 and "LEFT" or "RIGHT", 120)
    h.text:SetPoint(i == 0 and "LEFT" or "RIGHT", 0, 0)
    h:SetScript("OnClick", function(self)
      local mode = modeOf()
      ns.db.bestSortBy = ns.db.bestSortBy or {}
      ns.db.bestDescBy = ns.db.bestDescBy or {}
      local cur = ns.db.bestSortBy[mode] or VIEWS[mode].default
      if cur == self.key then
        local d = ns.db.bestDescBy[mode]
        if d == nil then d = not VIEWS[mode].asc end
        ns.db.bestDescBy[mode] = not d
      else
        ns.db.bestSortBy[mode] = self.key
        ns.db.bestDescBy[mode] = self.key ~= "name" and self.key ~= "perPoint" and self.key ~= "matsCost"
      end
      offset = 0; Best.Refresh()
    end)
    win.heads[i] = h
  end
  local headLine = UI.Tex(win, "BORDER", 0.35, 0.27, 0.16, 1)
  headLine:SetPoint("TOPLEFT", 10, -TOP + 2); headLine:SetPoint("TOPRIGHT", -10, -TOP + 2); headLine:SetHeight(1)
  win.headLine = headLine

  win.rows = {}
  for i = 1, NROWS do win.rows[i] = newRow(i) end
  win.empty = UI.Text(win, "GameFontDisable", "CENTER", WIDTH - 60)
  win.empty:SetPoint("TOP", 0, -(TOP + 40))

  local footLine = UI.Tex(win, "BORDER", 0.35, 0.27, 0.16, 1)
  footLine:SetPoint("BOTTOMLEFT", 3, 44); footLine:SetPoint("BOTTOMRIGHT", -3, 44); footLine:SetHeight(1)
  win.foot = UI.Text(win, "GameFontDisableSmall", "LEFT", WIDTH - 220)
  win.foot:SetPoint("BOTTOMLEFT", 16, 18)
  win.scroll = UI.Text(win, "GameFontDisableSmall", "RIGHT", 160)
  win.scroll:SetPoint("BOTTOMRIGHT", -16, 18)
  -- queue buttons
  win.craftBtn = UI.Button(win, "Craft next", 92, function() ns.Queue.CraftNext() end, 22, "primary")
  win.craftBtn:SetPoint("BOTTOMRIGHT", -14, 12)
  UI.Hint(win.craftBtn, "Craft next", "Crafts the first step you have the mats for in your bags (intermediates first), in the open profession window.")
  win.shopBtn = UI.Button(win, "Shopping list", 104, function() ns.Queue.ShoppingList() end)
  win.shopBtn:SetPoint("RIGHT", win.craftBtn, "LEFT", -6, 0)
  UI.Hint(win.shopBtn, "Shopping list", "Everything the queue still needs, as one Auctionator shopping list. Vendor supplies are printed in chat instead.")
  win.clearBtn = UI.Button(win, "Clear", 60, function() ns.Queue.Clear() end)
  win.clearBtn:SetPoint("RIGHT", win.shopBtn, "LEFT", -6, 0)
  UI.Hint(win.clearBtn, "Clear the queue", "Removes queued crafts. Restock targets stay.")
end

-- Left of the panel when there's room and nothing is docked there; otherwise
-- in the chart's place on the right (and the chart closes).
-- The list is the window's left half: flush against the panel, the same height, with
-- its right edge over the panel's left edge so the two borders draw as one divider.
local function place()
  local panel = UI.panel
  win:ClearAllPoints()
  win:SetPoint("TOPRIGHT", panel, "TOPLEFT", Best.Overlap(), 0)
  win:SetPoint("BOTTOMRIGHT", panel, "BOTTOMLEFT", Best.Overlap(), 0)
  win:SetWidth(WIDTH)
end

local function drawSpark(r, trend)
  for _, l in ipairs(r.sparkLines) do l:Hide() end
  r.trend:SetText("")
  if not trend then return end
  local cs = trend.candles
  local lo, hi = math.huge, -math.huge
  for _, c in ipairs(cs) do lo = math.min(lo, c.l); hi = math.max(hi, c.l) end
  if hi == lo then hi = lo + 1 end
  local first, last = cs[1].day, cs[#cs].day
  local pts = {}
  for _, c in ipairs(cs) do
    table.insert(pts, { (c.day - first) / math.max(1, last - first) * 60, 2 + (c.l - lo) / (hi - lo) * 14 })
  end
  local pct = math.floor(trend.change * 100 + 0.5)
  local up, flat = pct > 0, math.abs(pct) < 3
  local rgb = flat and { 0.65, 0.62, 0.53 } or (up and { 0.43, 0.92, 0.58 } or { 0.94, 0.48, 0.42 })
  UI.Polyline(r.spark, r.sparkLines, pts, rgb[1], rgb[2], rgb[3], 1, 1.5)
  r.trend:SetText(color(flat and DIM or (up and WIN or LOSE), ("%+d%%"):format(pct)))
end

local function fillRow(r, e, mode, view, xs, maxBar, first, selected)
  local name, icon, q = UI.ItemInfo(e.outItemID or 0)
  if not e.outItemID then name = e.name end
  local st = statusOf(e, mode)
  local ok = st == "ok"
  r.icon:SetItem(icon, q)
  r.name:SetText((ok or st == "missing") and name or color(DIM, name))
  local sub = e.profession
  if (mode == "bags" or mode == "buy") and ok and e[mode].route == "disenchant" then sub = sub .. "  |cffa335ee(disenchant)|r" end
  if mode ~= "queue" and mode ~= "level" and e.queued == nil then
    local n = ns.Queue.Count(e.recipeID)
    if n > 0 then sub = sub .. color(GOLD, "  queued " .. n) end
  end
  r.prof:SetText(sub)
  r.qbtn:SetShown(mode ~= "level" and not e.isEnchant)
  local queued = ns.Queue.Count(e.recipeID)
  r.qmbtn:SetShown(r.qbtn:IsShown() and queued > 0)
  r.name:SetWidth(r.qmbtn:IsShown() and 136 or 158)
  r.prof:SetWidth(r.qmbtn:IsShown() and 136 or 158)
  r.tbtn:Hide(); r.tmbtn:Hide()
  r.wide:SetText("")
  drawSpark(r, nil)
  local good = false
  for c = 1, MAX_COLS do r.cells[c]:SetText(""); r.cells[c]:Hide(); r.bars[c]:Hide() end
  for c, col in ipairs(view.cols) do
    local cell, x = r.cells[c], xs[c] - 10
    local w = col.bar and (col.w - 40) or col.w
    cell:ClearAllPoints(); cell:SetPoint("LEFT", x, 0); cell:SetWidth(w); cell:Show()
    local v = e.v[col.key]
    local kind = col.kind
    if kind == "int" then
      cell:SetText(v and v > 0 and tostring(v) or color(DIM, v and "0" or "-"))
    elseif kind == "money" then
      if v then
        local tone = v > 0 and WIN or (v < 0 and LOSE or DIM)
        cell:SetText(color(tone, signed(v)))
        if col.key == "main" then good = v > 0 end
        if col.bar and v > 0 and maxBar > 0 then
          local b = r.bars[c]
          b:ClearAllPoints(); b:SetPoint("LEFT", x + col.w - 36, 0)
          b:SetWidth(math.max(2, 34 * v / maxBar)); b:Show()
        end
      elseif ok then cell:SetText(BLANK) end
    elseif kind == "cost" then
      if v then cell:SetText((v < 0 and color(WIN, "gain ") or "") .. money(math.abs(v))) end
    elseif kind == "pct" then
      if v then cell:SetText(color(v > 0 and WIN or LOSE, pctText(v))) end
    elseif kind == "rate" then
      if ok or mode == "queue" then cell:SetText(rateText(e.rate)) end
    elseif kind == "days" then
      if v then cell:SetText(v < 0.95 and color(WIN, "< 1") or (v >= 99.5 and color(LOSE, "99+") or
        color(v > 14 and WARN or "ffffff", ("%d"):format(math.floor(v + 0.5)))))
      elseif (e.stock or 0) > 0 then cell:SetText(BLANK) end
    elseif kind == "trend" then
      cell:SetText("")
      if ok then
        if e.trend == nil then e.trend = trendFor(e.outItemID) or false end
        r.spark:ClearAllPoints(); r.spark:SetPoint("LEFT", x, 0)
        r.trend:ClearAllPoints(); r.trend:SetPoint("LEFT", x + 62, 0)
        drawSpark(r, e.trend or nil)
      end
    elseif kind == "queue" then
      r.qbtn:Show(); r.qmbtn:SetShown(queued > 0)
      cell:SetText(v and v > 0 and color(GOLD, tostring(v)) or color(DIM, "0"))
    elseif kind == "target" then
      r.tbtn:ClearAllPoints(); r.tbtn:SetPoint("LEFT", x + col.w - 18, 0); r.tbtn:Show()
      r.tmbtn:SetShown(v ~= nil)
      cell:SetWidth(col.w - 45)
      cell:SetText(v and tostring(v) or color(DIM, "off"))
    elseif kind == "text" then
      if col.key == "guide" then
        cell:SetText(e.guide == "now" and color(GOLD, "now") or (e.guide == "next" and color(DIM, "next") or ""))
      elseif col.key == "chance" and e.diff then
        cell:SetText(color(ns.Leveling.HEX[e.diff], ns.Leveling.COLOUR[e.diff]) ..
          color(DIM, (" %d%%"):format(math.floor(ns.Leveling.CHANCE[e.diff] * 100 + 0.5))))
      elseif col.key == "points" and e.points then
        cell:SetText(("%.2f"):format(e.points))
      end
    end
  end
  if mode == "bags" or mode == "buy" then
    local s = e[mode]
    if s.status == "missing" then
      r.wide:SetText(color(WARN, (s.missingName or "a reagent") .. " has no price")
        .. (s.atMost and color(DIM, ", at most " .. signed(s.atMost)) or ""))
    elseif s.status == "nomats" then r.wide:SetText(color(DIM, "not enough mats for one craft"))
    elseif s.status == "nobuy" then r.wide:SetText(color(DIM, (s.missingName or "a reagent") .. " isn't sold on the auction house")) end
    if not ok then for c = 2, #view.cols do r.cells[c]:SetText("") end end
  elseif mode == "level" then
    if e.status == "missing" then r.wide:SetText(color(WARN, (e.missingName or "a reagent") .. " has no price"))
    elseif e.status == "nodata" then r.wide:SetText(color(DIM, "open this profession once to see the recipe's colour")) end
    if e.status ~= "ok" then for c = 2, #view.cols do r.cells[c]:SetText("") end end
    if e.perPoint then good = e.perPoint <= 0 end
  elseif mode == "queue" and e.buy.status == "missing" then
    r.cells[6]:SetText(color(WARN, "no price"))
  end
  r.bg:SetColorTexture(0.24, 0.81, 0.42, (e.recipeID == selected) and 0.16 or ((first and (good or (mode == "level" and ok))) and 0.08 or 0))
end

function Best.Refresh()
  if not win or not win:IsShown() then return end
  local db = ns.db
  local mode = modeOf()
  local view = VIEWS[mode]
  for _, b in ipairs(win.modes) do b:SetActive(b.mode == mode) end
  local rows, profs, allChars, total, key, desc, hidden = Best.Rows()
  if db.bestProf then
    local found = false
    for _, p in ipairs(profs) do if p == db.bestProf then found = true end end
    if not found then db.bestProf = nil; rows, profs, allChars, total, key, desc, hidden = Best.Rows() end
  end

  -- chips (with skill levels in Leveling)
  local x = 14
  for i, b in ipairs(win.chips) do
    local prof = (i == 1) and nil or profs[i - 1]
    if i == 1 or prof then
      b.prof = prof
      local label = prof or "All"
      if prof and mode == "level" then
        local sk = ns.Leveling.Skill(prof)
        if sk then label = ("%s %d/%d"):format(prof, sk.level, sk.max or 0) end
      end
      setChip(b, label, db.bestProf == prof)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -74)
      x = x + b.w + 4
      b:Show()
    else
      b:Hide()
    end
  end
  setChip(win.gainsOnly, mode == "level" and "Known colours" or "Only gains", db.bestOnlyGains)
  win.gainsOnly:SetShown(mode ~= "queue")

  -- the Skill Road above the table (Leveling, one profession picked)
  local adv = mode == "level" and ns.Guides and db.bestProf and ns.Guides.Advice(db.bestProf) or nil
  local showRoad = adv ~= nil and not adv.done
  local dy = showRoad and ROAD_H or 0
  local visible = NROWS - (showRoad and 4 or 0)
  if showRoad then Best.FillRoad(adv, rows) elseif win.road then win.road:Hide() end
  win.headLine:ClearAllPoints()
  win.headLine:SetPoint("TOPLEFT", 10, -TOP - dy + 2); win.headLine:SetPoint("TOPRIGHT", -10, -TOP - dy + 2)
  win.empty:ClearAllPoints(); win.empty:SetPoint("TOP", 0, -(TOP + dy + 40))

  -- headers
  local xs = layout(view)
  local function head(h, k, label, hx, w, left)
    h.key = k
    if k == key then label = label .. (desc and " v" or " ^") end
    h.text:SetText(k == key and color(GOLD, label) or color("c9a64a", label))
    h.text:SetWidth(w); h:SetWidth(w)
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", hx, -108 - dy)
    h:Show()
  end
  head(win.heads[0], "name", "Recipe", NAME_X, NAME_W - 24, true)
  for i = 1, MAX_COLS do
    local col = view.cols[i]
    if col then head(win.heads[i], col.key, col.label, xs[i], col.w) else win.heads[i]:Hide() end
  end

  -- rows
  local maxBar = 0
  for _, e in ipairs(rows) do if e.v.main and e.v.main > maxBar then maxBar = e.v.main end end
  offset = math.max(0, math.min(offset, #rows - visible))
  local selected = UI.state and UI.state.recipeID
  for i, r in ipairs(win.rows) do
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, -(TOP + dy + (i - 1) * ROW_H))
    local e = i <= visible and rows[offset + i] or nil
    r.entry, r.recipeID = e, e and e.recipeID
    if e then
      fillRow(r, e, mode, view, xs, maxBar, offset + i == 1, selected)
      r:Show()
    else
      r:Hide()
    end
  end

  local empty = ""
  if #rows == 0 then
    if total == 0 then empty = "Open each of your profession windows once so I can learn your recipes."
    elseif filter ~= "" and hidden > 0 then empty = ("Nothing matches \"%s\". Clear the search box to see everything."):format(filter)
    elseif mode == "queue" then empty = "Nothing queued. Use the + beside a recipe in the other views to queue crafts."
    else empty = "Nothing to show with these filters." end
  end
  win.empty:SetText(empty)

  win.title:SetText("Best crafts  " .. color(DIM, "· " .. view.label))
  win.sub:SetText(view.desc)
  win.guideAdvice = nil
  if mode == "level" and ns.Guides then
    local text, adv = Best.GuideLine(db.bestProf, profs)
    if text then win.sub:SetText(text) end
    win.guideAdvice = adv
  end
  win.subHover:SetShown(win.guideAdvice ~= nil)
  local who = UnitName and UnitName("player") or ""
  local nprof = #profs
  local counts = ("%s%d recipes, %d profession%s, %s cut. "):format(who ~= "" and (who .. ": ") or "", total, nprof,
    nprof == 1 and "" or "s", (db.cut or 0.05) >= 0.1 and "goblin 15%" or "capital 5%")

  local isQueue = mode == "queue"
  win.craftBtn:SetShown(isQueue); win.shopBtn:SetShown(isQueue); win.clearBtn:SetShown(isQueue)
  local foot
  if isQueue then
    local steps, _, cost, unpriced = ns.Queue.Plan()
    local inter = 0
    for _, s in ipairs(steps) do if s.intermediate then inter = inter + 1 end end
    if #steps == 0 then foot = "Queue crafts with the + beside any recipe, or set a Keep stocked target."
    else
      foot = ("%d craft step%s%s. Mats to buy: %s%s."):format(#steps, #steps == 1 and "" or "s",
        inter > 0 and (" (" .. inter .. " to make intermediates first)") or "", money(cost),
        unpriced > 0 and (", plus " .. unpriced .. " item" .. (unpriced == 1 and "" or "s") .. " with no price") or "")
    end
    win.scroll:ClearAllPoints(); win.scroll:SetPoint("BOTTOMRIGHT", win.clearBtn, "BOTTOMLEFT", -10, 6)
  elseif mode == "level" then
    foot = counts .. "Cost per point = (mats - what the result sells for) / expected points. Hover a row for details."
    win.scroll:ClearAllPoints(); win.scroll:SetPoint("BOTTOMRIGHT", -16, 18)
  else
    foot = counts .. "Click a recipe to open it, + to queue it. ~ = sale rate estimated from the market."
    win.scroll:ClearAllPoints(); win.scroll:SetPoint("BOTTOMRIGHT", -16, 18)
  end
  if allChars then foot = "Open each profession window once on this character so only its recipes show." end
  if filter ~= "" then
    foot = ("%d of %d match \"%s\". "):format(#rows, #rows + hidden, filter) .. foot
  end
  win.foot:SetText(foot)
  win.foot:SetWidth(isQueue and (WIDTH - 320) or (WIDTH - 200))
  win.scroll:SetText(#rows > visible and ("%d-%d of %d (scroll)"):format(offset + 1, math.min(#rows, offset + visible), #rows) or "")
end

-- Unfold (show) or fold (hide) the list half of the window. Remembered for where the
-- window is: beside the profession window, at the auction house, or on its own.
-- `remember` false applies a remembered state without changing it.
function Best.Toggle(show, remember)
  if not UI.panel then return end
  if not win then create() end
  if show == nil then show = not win:IsShown() end
  if remember ~= false then UI.SetListOpen(show) end
  if show then
    if not UI.panel:IsShown() then UI.Toggle() end
    place()
    if not win:IsShown() then offset = 0 end
  end
  win:SetShown(show)
  UI.Layout()
  Best.Refresh()
end

function Best.SetMode(mode)
  if VIEWS[mode] then ns.db.bestMode = mode end
end

function Best.IsShown() return win and win:IsShown() end
function Best.Hide() if win then win:Hide() end end

-- The chart took the right side: move out of its way.
-- How tall the list half needs the window to be, and how wide it is.
function Best.MinHeight() return HEIGHT end
Best.WIDTH = WIDTH
-- the list's right border sits on the panel's left border (ElvUI's edge is 1px)
function Best.Overlap() return UI.Theme().flat and 1 or 4 end

ns.On("REFRESH", function() Best.Refresh() end)
