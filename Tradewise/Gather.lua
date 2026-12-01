-- Gathering meter: what your herbs, ore, leather and fish are worth, and your gold
-- per hour. It runs quietly in the background (today's totals), or you start a
-- farming session with a timer. Loot is valued at each item's long-term typical (median)
-- auction price by default, or at the latest price.
-- The top half is plain logic with no WoW API calls, so the tests can load it.
local _, ns = ...
ns = ns or {}
local Gather = {}
ns.Gather = Gather

Gather.IDLE_GAP = 180   -- background: a gap longer than this between gathers is a break
Gather.FIRST = 30       -- background: the first gather after a break counts as 30s of work
Gather.NODE_GAP = 2     -- loot lines this close together are one node (no cast seen)
Gather.KEEP_DAYS = 31   -- background days kept
Gather.KEEP_SESSIONS = 30

-- Gathering professions, with their skill line (for the localized name) and icon.
Gather.PROFS = {
  Herbalism = { 182, "Interface\\Icons\\Trade_Herbalism" },
  Mining = { 186, "Interface\\Icons\\Trade_Mining" },
  Skinning = { 393, "Interface\\Icons\\INV_Misc_Pelt_Wolf_01" },
  Fishing = { 356, "Interface\\Icons\\Trade_Fishing" },
  Mobs = { nil, "Interface\\Icons\\INV_Fabric_Linen_01" },
}

-- Casts that open gathering loot, and casts whose loot is not gathering.
Gather.SPELLS = { [2366] = "Herbalism", [2575] = "Mining", [8613] = "Skinning", [7620] = "Fishing" }
Gather.NOT_GATHERING = { [13262] = true, [31252] = true, [51005] = true } -- Disenchant, Prospecting, Milling

-- Trade goods (item class 7) subclasses: what each is when no gathering cast was seen.
local BY_SUBCLASS = { [9] = "Herbalism", [7] = "Mining", [6] = "Skinning" }
local MOB_SUBCLASS = { [5] = true, [8] = true, [10] = true } -- cloth, meat, elemental

-- Which profession a looted item counts for, or nil if it isn't gathering loot.
-- ctxProf: the gathering cast just before this loot (false: a Disenchant-like cast).
function Gather.Classify(classID, subclassID, ctxProf, mobMats)
  if ctxProf then return ctxProf end
  if ctxProf == false then return nil end
  if classID ~= 7 then return nil end
  if BY_SUBCLASS[subclassID] then return BY_SUBCLASS[subclassID] end
  if mobMats and MOB_SUBCLASS[subclassID] then return "Mobs" end
  return nil
end

-- Turns the client's "You receive loot: %s." strings into a parser for loot lines.
local function toPattern(fmt)
  local p = fmt:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
  p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end
function Gather.LootParser(single, multiple)
  local pm = multiple and toPattern(multiple)
  local ps = single and toPattern(single)
  return function(msg)
    if type(msg) ~= "string" then return nil end
    if pm then
      local link, n = msg:match(pm)
      if link then return tonumber(link:match("item:(%d+)")), tonumber(n) end
    end
    if ps then
      local link = msg:match(ps)
      if link then return tonumber(link:match("item:(%d+)")), 1 end
    end
    return nil
  end
end

function Gather.NewSession(now)
  return { start = now, items = {}, nodes = 0, byProf = {}, active = 0, paused = 0 }
end

-- Adds loot to a session. newNode: this loot opened a new node / skin / catch.
function Gather.Add(s, itemID, count, prof, newNode, now)
  s.items[itemID] = (s.items[itemID] or 0) + count
  if newNode then
    s.nodes = s.nodes + 1
    s.byProf[prof] = (s.byProf[prof] or 0) + 1
    -- background time: gaps between nodes, a break resets
    if s.last and now - s.last <= Gather.IDLE_GAP then s.active = s.active + (now - s.last)
    else s.active = s.active + Gather.FIRST end
    s.last = now
  end
end

-- Seconds a session has run: wall clock minus pauses (farming), or active time (background).
function Gather.Elapsed(s, now)
  if s.kind == "farm" then
    local stop = s.pausedAt or s.stop or now
    return math.max(0, stop - s.start - (s.paused or 0))
  end
  return s.active or 0
end

-- Typical daily price over the last `days` days: the median. A mean with an outlier
-- filter ran about 13% high when a few odd days at 2-3x slipped under the filter; the
-- median ignores them without needing a cut-off.
-- points: { day = n, price = copper } (Trends.ToDaily). Returns median, days used.
function Gather.Average(points, days, today)
  local list = {}
  for _, p in ipairs(points) do
    if p.price and p.price > 0 and (not today or p.day > today - days) then table.insert(list, p.price) end
  end
  if #list == 0 then return nil, 0 end
  table.sort(list)
  local n = #list
  local med = n % 2 == 1 and list[(n + 1) / 2] or (list[n / 2] + list[n / 2 + 1]) / 2
  return med, n
end

-- Values a session's items. priceOf(itemID) -> unit copper, source ("avg" | "ah" |
-- "vendorsell"), days. Auction prices lose the auction cut; vendor prices don't.
-- Returns total, rows sorted by value: { itemID, count, unit, value, source, days }.
function Gather.Value(items, priceOf, cut)
  local total, rows = 0, {}
  for itemID, count in pairs(items) do
    local unit, source, days = priceOf(itemID)
    local net = 0
    if unit then net = source == "vendorsell" and unit or unit * (1 - (cut or 0)) end
    local value = net * count
    total = total + value
    table.insert(rows, { itemID = itemID, count = count, unit = net, value = value, source = source, days = days })
  end
  table.sort(rows, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return a.itemID < b.itemID
  end)
  return total, rows
end

function Gather.PerHour(value, seconds)
  if not seconds or seconds < 60 then return nil end
  return value * 3600 / seconds
end

function Gather.Duration(sec)
  sec = math.floor(sec or 0)
  local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
  if h > 0 then return ("%dh %02dm"):format(h, m) end
  if m > 0 then return ("%dm %02ds"):format(m, s) end
  return ("%ds"):format(s)
end

if not CreateFrame then return Gather end -- loaded by the tests: stop before game code

---------------------------------------------------------------------------
-- Data (per character)
---------------------------------------------------------------------------
local function todayKey() return date("%Y-%m-%d") end

function Gather.Data()
  local d = ns.CharTable("gather")
  d.days = d.days or {}
  d.history = d.history or {}
  return d
end

function Gather.Today()
  local d = Gather.Data()
  local key = todayKey()
  if not d.days[key] then
    d.days[key] = Gather.NewSession(time())
    -- keep a month of days
    local keys = {}
    for k in pairs(d.days) do table.insert(keys, k) end
    table.sort(keys)
    for i = 1, #keys - Gather.KEEP_DAYS do d.days[keys[i]] = nil end
  end
  return d.days[key]
end

function Gather.Farm() return Gather.Data().farm end

-- What the meter shows: today (always tracked), or the farming session while one
-- runs and you have its tab picked.
function Gather.Current()
  local farm = Gather.Farm()
  if farm and ns.db.gatherView ~= "today" then return farm, "farm" end
  return Gather.Today(), "today"
end

function Gather.SetView(view)
  ns.db.gatherView = view
  Gather.Refresh()
end

---------------------------------------------------------------------------
-- Prices
---------------------------------------------------------------------------
local cache, CACHE_SECS = {}, 60

function Gather.Basis() return ns.db.gatherPrice == "latest" and "latest" or "avg" end

local function longTerm(itemID)
  local T = ns.Trends
  if not (T and T.Samples and T.LocalDay) then return nil end
  local points = T.ToDaily(T.Samples(itemID), T.LocalDay)
  local avg, used = Gather.Average(points, ns.db.gatherAvgDays or 30, (T.LocalDay(time())))
  if avg and used >= 3 then return avg, used end
  return nil
end

-- Unit price for gathered loot: copper, source, days of history used.
function Gather.PriceOf(itemID)
  local basis = Gather.Basis()
  local key = basis .. itemID
  local c = cache[key]
  local now = GetTime and GetTime() or time()
  if c and now - c.t < CACHE_SECS then return c.p, c.s, c.d end
  local p, s, d
  local o = ns.db.overrides[itemID]
  if o then p, s = o, "you"
  else
    if basis == "avg" then
      p, d = longTerm(itemID)
      if p then s = "avg" end
    end
    if not p then p, s = ns.Prices.Get(itemID) end
  end
  cache[key] = { t = now, p = p, s = s, d = d }
  return p, s, d
end

function Gather.ClearCache() wipe(cache) end

function Gather.ValueOf(s)
  return Gather.Value(s.items, Gather.PriceOf, ns.db.cut)
end

---------------------------------------------------------------------------
-- Watching loot
---------------------------------------------------------------------------
local ctx -- { prof = name or false, untilT = GetTime(), node = counted yet }
local lastFallback -- { t, prof } for loot with no cast seen
local profByName

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function castProf(spellID)
  if Gather.SPELLS[spellID] then return Gather.SPELLS[spellID] end
  if Gather.NOT_GATHERING[spellID] then return false end
  if not profByName then
    profByName = {}
    for id, prof in pairs(Gather.SPELLS) do local n = spellName(id); if n then profByName[n] = prof end end
    for id in pairs(Gather.NOT_GATHERING) do local n = spellName(id); if n then profByName[n] = false end end
  end
  local n = spellName(spellID)
  if n then return profByName[n] end
  return nil
end

local function clock() return GetTime and GetTime() or time() end

function Gather.OnCast(spellID, channel)
  local prof = castProf(spellID)
  if prof == nil then return end
  -- Fishing channels for up to 30s before the catch; other casts loot right away.
  ctx = { prof = prof, untilT = clock() + (channel and 32 or 8) }
end

function Gather.OnLootClosed()
  if ctx then ctx.untilT = math.min(ctx.untilT, clock() + 1.5) end
end

local parse
function Gather.OnLootLine(msg)
  parse = parse or Gather.LootParser(LOOT_ITEM_SELF or "You receive loot: %s.",
    LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
  local itemID, count = parse(msg)
  if not itemID then return end
  local now = clock()
  local active = ctx and now <= ctx.untilT and ctx or nil
  local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local classID, subclassID
  if getInstant then classID, subclassID = select(6, getInstant(itemID)) end
  local prof = Gather.Classify(classID, subclassID, active and active.prof, ns.db.gatherMobMats)
  if not prof then return end
  local newNode
  if active then
    newNode = not active.node
    active.node = true
  else
    newNode = not (lastFallback and now - lastFallback.t <= Gather.NODE_GAP and lastFallback.prof == prof)
    lastFallback = { t = now, prof = prof }
  end
  Gather.Record(itemID, count or 1, prof, newNode)
end

function Gather.Record(itemID, count, prof, newNode)
  local now = time()
  ns.db.gatherSeen[itemID] = true
  if ns.db.gatherIdle ~= false then Gather.Add(Gather.Today(), itemID, count, prof, newNode, now) end
  local farm = Gather.Farm()
  if farm and not farm.pausedAt then Gather.Add(farm, itemID, count, prof, newNode, now) end
  if (ns.db.gatherIdle ~= false or farm) and Gather.AutoShow then Gather.AutoShow() end
  Gather.Refresh()
end

---------------------------------------------------------------------------
-- Farming sessions
---------------------------------------------------------------------------
local function zone() return (GetRealZoneText and GetRealZoneText()) or nil end

function Gather.Start()
  local d = Gather.Data()
  if d.farm then return end
  d.farm = Gather.NewSession(time())
  d.farm.kind = "farm"
  d.farm.zone = zone()
  ns.db.gatherView = "farm"
  ns.Print("farming started. Everything you gather now counts toward this session.")
  Gather.Show()
  Gather.Refresh()
end

function Gather.Pause()
  local farm = Gather.Farm()
  if not farm then return end
  local now = time()
  if farm.pausedAt then
    farm.paused = farm.paused + (now - farm.pausedAt); farm.pausedAt = nil
  else
    farm.pausedAt = now
  end
  Gather.Refresh()
end

function Gather.Stop()
  local d = Gather.Data()
  local farm = d.farm
  if not farm then return end
  local now = time()
  if farm.pausedAt then farm.paused = farm.paused + (now - farm.pausedAt); farm.pausedAt = nil end
  farm.stop = now
  local value = Gather.ValueOf(farm)
  local secs = Gather.Elapsed(farm, now)
  farm.value, farm.basis = value, Gather.Basis()
  table.insert(d.history, 1, farm)
  while #d.history > Gather.KEEP_SESSIONS do table.remove(d.history) end
  d.farm = nil
  local ph = Gather.PerHour(value, secs)
  ns.Print(("farming done: %s, %s%s (%d node%s)."):format(Gather.Duration(secs), ns.Calc.FormatMoney(math.floor(value + 0.5)),
    ph and (", " .. ns.Calc.FormatMoney(math.floor(ph + 0.5)) .. " per hour") or "", farm.nodes, farm.nodes == 1 and "" or "s"))
  Gather.Refresh()
end

---------------------------------------------------------------------------
-- The meter window
---------------------------------------------------------------------------
local UI = ns.UI
local W, NROWS, ROW_H = 264, 6, 18
local TRIM = { 0.78, 0.62, 0.32 }
local GOLD, DIM, WIN = "ffd100", "a69d86", "3ecf6a"
local meter
local closedThisLogin

local function color(hex, s) return "|cff" .. hex .. s .. "|r" end
local function money(c) return ns.Calc.FormatMoney(math.floor((c or 0) + 0.5)) end

local function profName(prof)
  local p = Gather.PROFS[prof]
  if prof == "Mobs" then return "From mobs" end
  local n = p and p[1] and C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(p[1])
  return (n and n ~= "") and n or prof
end
Gather.ProfName = profName

-- Both the full meter and the small one sit at the same top-left corner.
local mini
local function place(f)
  f:ClearAllPoints()
  local pt = ns.db.gatherPoint
  if pt and pt.left then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pt.left, pt.top)
  elseif pt and pt[1] then f:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
  else f:SetPoint("TOPRIGHT", UIParent, "RIGHT", -230, 200) end
end
local function savePlace(f)
  f:StopMovingOrSizing()
  local l, t = f:GetLeft(), f:GetTop()
  if l and t then
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    ns.db.gatherPoint = { left = l * k, top = t * k }
  end
  place(f)
end

local function basisLabel()
  if Gather.Basis() == "latest" then return "Latest prices" end
  return ("%d-day typical prices"):format(ns.db.gatherAvgDays or 30)
end

local function create()
  local f = CreateFrame("Frame", "TradewiseGather", UIParent, "BackdropTemplate")
  if f.SetScale then f:SetScale(math.max(0.5, math.min(1.5, (ns.db.uiScale or 100) / 100))) end
  meter = f
  f:SetSize(W, 100)
  f:SetFrameStrata("MEDIUM")
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  f:SetBackdropColor(0.095, 0.074, 0.05, 0.94)
  f:SetBackdropBorderColor(TRIM[1], TRIM[2], TRIM[3], 1)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", savePlace)
  place(f)

  -- header
  local band = UI.Tex(f, "BACKGROUND", 0.2, 0.155, 0.1, 1)
  band:SetPoint("TOPLEFT", 3, -3); band:SetPoint("TOPRIGHT", -3, -3); band:SetHeight(26)
  UI.Gradient(band, { 0.23, 0.18, 0.11, 1 }, { 0.15, 0.115, 0.075, 1 })
  UI.SkinFrame(f, band)
  f.icon = UI.IconBox(f, 18)
  f.icon:SetPoint("TOPLEFT", 9, -7)
  f.icon:SetItem("Interface\\Icons\\Trade_Herbalism")
  f.title = UI.Text(f, "GameFontNormal", "LEFT", 150)
  f.title:SetPoint("TOPLEFT", 32, -10)
  f.title:SetText("Gathering")
  f.mode = UI.Text(f, "GameFontDisableSmall", "RIGHT", 90)
  f.mode:SetPoint("TOPRIGHT", -50, -11)
  -- Today / Farming tabs while a farming session runs
  local function tab(label, view, w)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(w, 18)
    b.label = UI.Text(b, "GameFontNormalSmall", "CENTER", w)
    b.label:SetPoint("CENTER")
    b.line = UI.Tex(b, "ARTWORK", 1, 0.82, 0, 1)
    b.line:SetPoint("BOTTOMLEFT", 4, 0); b.line:SetPoint("BOTTOMRIGHT", -4, 0); b.line:SetHeight(1)
    b:SetScript("OnClick", function() Gather.SetView(view) end)
    return b
  end
  f.tabFarm = tab("Farming", "farm", 54)
  f.tabFarm:SetPoint("TOPRIGHT", -48, -7)
  f.tabToday = tab("Today", "today", 44)
  f.tabToday:SetPoint("RIGHT", f.tabFarm, "LEFT", -2, 0)
  UI.Hint(f.tabToday, "Today", "Everything you've gathered today, farming or not. Always tracked.")
  UI.Hint(f.tabFarm, "Farming session", "Only what you've gathered since you pressed Start farming.")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  UI.SkinWidget("close", close)
  close:SetPoint("TOPRIGHT", 0, 0)
  close:SetSize(24, 24)
  close:SetScript("OnClick", function() closedThisLogin = true; f:Hide() end)
  -- minimize to the small gold-per-hour bar
  local min = CreateFrame("Button", nil, f)
  min:SetSize(20, 20)
  min:SetPoint("RIGHT", close, "LEFT", 0, 0)
  min.label = UI.Text(min, "GameFontNormalLarge", "CENTER", 20)
  min.label:SetPoint("CENTER", 0, 1)
  min.label:SetText("-")
  min:SetScript("OnClick", function() Gather.SetMini(true) end)
  UI.Hint(min, "Minimize", "Shrink to a small bar with just your gold per hour. Click the bar to expand it again.")
  f.minBtn = min

  -- gold per hour
  f.rate = UI.Text(f, "GameFontNormalHuge", "LEFT")
  f.rate:SetPoint("TOPLEFT", 12, -38)
  f.rateUnit = UI.Text(f, "GameFontDisableSmall", "LEFT")
  f.rateUnit:SetPoint("BOTTOMLEFT", f.rate, "BOTTOMRIGHT", 6, 2)
  f.timer = UI.Text(f, "GameFontHighlight", "RIGHT", 80)
  f.timer:SetPoint("TOPRIGHT", -12, -42)
  f.summary = UI.Text(f, "GameFontHighlightSmall", "LEFT", W - 24)
  f.summary:SetPoint("TOPLEFT", 12, -66)
  f.profs = UI.Text(f, "GameFontDisableSmall", "LEFT", W - 24)
  f.profs:SetPoint("TOPLEFT", 12, -82)

  local line = UI.Tex(f, "BORDER", 0.35, 0.27, 0.16, 1)
  line:SetPoint("TOPLEFT", 10, -100); line:SetPoint("TOPRIGHT", -10, -100); line:SetHeight(1)

  -- top items
  f.rows = {}
  for i = 1, NROWS do
    local r = CreateFrame("Frame", nil, f)
    r:SetSize(W - 20, ROW_H)
    r:SetPoint("TOPLEFT", 10, -106 - (i - 1) * ROW_H)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(14, 14); r.icon:SetPoint("LEFT", 2, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = UI.Text(r, "GameFontHighlightSmall", "LEFT", 148)
    r.name:SetPoint("LEFT", 22, 0)
    r.value = UI.Text(r, "GameFontHighlightSmall", "RIGHT", 82)
    r.value:SetPoint("RIGHT", -2, 0)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
      if not self.row then return end
      local row = self.row
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      if GameTooltip.SetItemByID then GameTooltip:SetItemByID(row.itemID) else GameTooltip:AddLine(UI.ItemInfo(row.itemID)) end
      GameTooltip:AddLine(" ")
      local how = ({ avg = ("typical (median) price over %d days"):format(row.days or 0), ah = "latest auction price",
        vendorsell = "vendor price (no auction price)", you = "your typed-in price" })[row.source or ""] or "no price yet"
      GameTooltip:AddDoubleLine("Each, after the auction cut", money(row.unit), 1, 0.82, 0, 1, 1, 1)
      GameTooltip:AddLine(how, 0.65, 0.6, 0.5)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.rows[i] = r
  end
  f.empty = UI.Text(f, "GameFontDisableSmall", "LEFT", W - 24)
  f.empty:SetWordWrap(true)
  f.empty:SetPoint("TOPLEFT", 12, -110)

  -- footer
  f.basis = CreateFrame("Button", nil, f)
  f.basis:SetSize(W - 24, 16)
  f.basis.label = UI.Text(f.basis, "GameFontDisableSmall", "LEFT", W - 24)
  f.basis.label:SetPoint("LEFT")
  f.basis:SetScript("OnClick", function()
    ns.db.gatherPrice = Gather.Basis() == "latest" and "avg" or "latest"
    Gather.ClearCache(); Gather.Refresh()
  end)
  UI.Hint(f.basis, "Prices",
    "Click to switch between each item's long-term typical auction price (the median: steadier, and the default) and its latest price. The typical price uses Auctionator's price history plus Tradewise's own log. Auction prices are shown after the auction house cut.")

  f.startBtn = UI.Button(f, "Start farming", 100, function() if Gather.Farm() then Gather.Stop() else Gather.Start() end end, 22, "primary")
  f.pauseBtn = UI.Button(f, "Pause", 72, function() Gather.Pause() end)
  f.histBtn = UI.Button(f, "History", 66, function() end)
  f.histBtn:SetScript("OnEnter", function(self) Gather.HistoryTooltip(self) end)
  f.histBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local tick = 0
  f:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + elapsed
    if tick >= 1 then tick = 0; if Gather.Farm() then Gather.Refresh() end end
  end)
  f:Hide()
  return f
end

-- The minimized meter: a small bar with the gold per hour. Click to expand.
local function createMini()
  local b = CreateFrame("Button", "TradewiseGatherMini", UIParent, "BackdropTemplate")
  mini = b
  b:SetSize(150, 26)
  b:SetFrameStrata("MEDIUM")
  b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  b:SetBackdropColor(0.095, 0.074, 0.05, 0.94)
  b:SetBackdropBorderColor(TRIM[1], TRIM[2], TRIM[3], 1)
  UI.SkinFrame(b)
  b:SetClampedToScreen(true)
  b:SetMovable(true)
  b:RegisterForDrag("LeftButton")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnDragStart", b.StartMoving)
  b:SetScript("OnDragStop", savePlace)
  place(b)
  b.icon = UI.IconBox(b, 18)
  b.icon:SetPoint("LEFT", 5, 0)
  b.icon:SetItem("Interface\\Icons\\Trade_Herbalism")
  b.rate = UI.Text(b, "GameFontNormal", "LEFT")
  b.rate:SetPoint("LEFT", 28, 0)
  b.unit = UI.Text(b, "GameFontDisableSmall", "LEFT")
  b.unit:SetPoint("LEFT", b.rate, "RIGHT", 3, 0)
  b.unit:SetText("/ h")
  b.dot = UI.Tex(b, "OVERLAY", 0.24, 0.81, 0.42, 1)
  b.dot:SetSize(6, 6)
  b.dot:SetPoint("RIGHT", -8, 0)
  b:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then closedThisLogin = true; b:Hide(); GameTooltip:Hide()
    else Gather.SetMini(false) end
  end)
  b:SetScript("OnEnter", function(self)
    local s, kind = Gather.Current()
    local total = Gather.ValueOf(s)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(kind == "farm" and "Gathering: farming session" or "Gathering: today")
    GameTooltip:AddDoubleLine("Earned", money(total), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Time", Gather.Duration(Gather.Elapsed(s, time())), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Nodes", tostring(s.nodes), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddLine("Click: expand.  Right-click: hide.  Drag: move.", 0.65, 0.6, 0.5)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local tick = 0
  b:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + elapsed
    if tick >= 1 then tick = 0; if Gather.Farm() then Gather.Refresh() end end
  end)
  b:Hide()
  return b
end

local function refreshMini(s, kind, ph, biggest)
  local b = mini
  b.rate:SetText(ph and money(ph) or color(DIM, "--"))
  b.icon:SetItem(Gather.PROFS[biggest or "Herbalism"][2])
  -- green dot: farming; orange: paused; none: today
  if kind == "farm" then
    b.dot:Show()
    if s.pausedAt then b.dot:SetColorTexture(0.94, 0.64, 0.23, 1) else b.dot:SetColorTexture(0.24, 0.81, 0.42, 1) end
  else
    b.dot:Hide()
  end
  local w = (b.rate:GetStringWidth() or 60) + (b.unit:GetStringWidth() or 16) + 52
  b:SetWidth(math.max(110, w))
end

function Gather.HistoryTooltip(owner)
  local d = Gather.Data()
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:AddLine("Farming sessions")
  if #d.history == 0 then
    GameTooltip:AddLine("None yet. Press Start farming, gather, then Stop.", 1, 1, 1, true)
  end
  for i = 1, math.min(10, #d.history) do
    local s = d.history[i]
    local secs = Gather.Elapsed(s)
    local ph = Gather.PerHour(s.value or 0, secs)
    GameTooltip:AddDoubleLine(("%s  %s  %s"):format(date("%b %d", s.start), s.zone or "", Gather.Duration(secs)),
      (ph and (money(ph) .. "/h") or money(s.value)), 0.8, 0.8, 0.8, 1, 1, 1)
  end
  -- the last week of background gathering
  local total, secs, from = 0, 0, date("%Y-%m-%d", time() - 6 * 86400)
  for key, s in pairs(d.days) do
    if key >= from then total = total + Gather.ValueOf(s); secs = secs + Gather.Elapsed(s) end
  end
  if secs > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Last 7 days, all gathering", money(total), 1, 0.82, 0, 1, 1, 1)
    local ph = Gather.PerHour(total, secs)
    if ph then GameTooltip:AddDoubleLine(Gather.Duration(secs) .. " gathering", money(ph) .. "/h", 0.65, 0.6, 0.5, 1, 1, 1) end
  end
  GameTooltip:Show()
end

local function biggestProf(s)
  local biggest, bigN = nil, 0
  for p, n in pairs(s.byProf) do if n > bigN or (n == bigN and biggest and p < biggest) then biggest, bigN = p, n end end
  return biggest
end

function Gather.Refresh()
  local fullShown = meter and meter:IsShown()
  local miniShown = mini and mini:IsShown()
  if not (fullShown or miniShown) then return end
  local s, kind = Gather.Current()
  local now = time()
  local secs = Gather.Elapsed(s, now)
  local total, rows = Gather.ValueOf(s)
  local ph = Gather.PerHour(total, secs)
  if miniShown then refreshMini(s, kind, ph, biggestProf(s)) end
  if not fullShown then return end
  local f = meter

  local farm = Gather.Farm()
  f.tabToday:SetShown(farm ~= nil); f.tabFarm:SetShown(farm ~= nil)
  f.mode:SetShown(farm == nil)
  if farm then
    local farmLabel = farm.pausedAt and "Paused" or "Farming"
    f.tabFarm.label:SetText(kind == "farm" and color(farm.pausedAt and "f0a43a" or WIN, farmLabel) or color(DIM, farmLabel))
    f.tabToday.label:SetText(kind == "today" and color(GOLD, "Today") or color(DIM, "Today"))
    f.tabFarm.line:SetShown(kind == "farm"); f.tabToday.line:SetShown(kind == "today")
  else
    f.mode:SetText("Today")
  end
  if kind == "farm" then
    f.timer:SetText(Gather.Duration(secs))
  else
    f.timer:SetText(secs > 0 and color(DIM, Gather.Duration(secs)) or "")
  end
  f.rate:SetText(ph and money(ph) or color(DIM, "--"))
  f.rateUnit:SetText("per hour")
  f.summary:SetText(("%s  %s"):format(color(GOLD, money(total)),
    color(DIM, ("from %d node%s"):format(s.nodes, s.nodes == 1 and "" or "s"))))

  -- nodes per profession, with its icon
  local parts, biggest = {}, biggestProf(s)
  local order = { "Herbalism", "Mining", "Skinning", "Fishing", "Mobs" }
  for _, p in ipairs(order) do
    local n = s.byProf[p]
    if n and n > 0 then
      table.insert(parts, ("|T%s:12:12:0:0:64:64:5:59:5:59|t %s %d"):format(Gather.PROFS[p][2], profName(p), n))
    end
  end
  f.profs:SetText(#parts > 0 and table.concat(parts, "   ") or (kind == "farm" and "Go gather something." or ""))
  f.icon:SetItem(Gather.PROFS[biggest or "Herbalism"][2])

  local shown = 0
  for i, r in ipairs(f.rows) do
    local row = rows[i]
    r.row = row
    if row then
      shown = i
      local name, icon, q = UI.ItemInfo(row.itemID)
      r.icon:SetTexture(icon)
      local nm = q and q.hex and (q.hex .. name .. "|r") or name
      r.name:SetText(nm .. color(DIM, " x" .. row.count))
      r.value:SetText(row.unit > 0 and money(row.value) or color(DIM, "no price"))
      r:Show()
    else
      r:Hide()
    end
  end
  if #rows > NROWS then
    local rest = 0
    for i = NROWS + 1, #rows do rest = rest + rows[i].value end
    f.more = f.more or UI.Text(f, "GameFontDisableSmall", "LEFT", W - 24)
    f.more:SetText(("+%d more items, %s"):format(#rows - NROWS, money(rest)))
    f.more:Show()
  elseif f.more then f.more:Hide() end
  f.empty:SetShown(shown == 0)
  if shown == 0 then
    f.empty:SetText(kind == "farm" and "Nothing gathered yet this session."
      or (ns.db.gatherIdle == false and "Background tracking is off. Start farming to track a session, or turn it on in the options."
      or "Nothing gathered today. Herbs, ore, leather and fish you loot show up here, farming or not."))
  end

  -- footer below the rows
  local y = -106 - math.max(shown, 2) * ROW_H - 4
  if f.more and f.more:IsShown() then
    f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", 12, y); y = y - 16
  end
  f.basis:ClearAllPoints(); f.basis:SetPoint("TOPLEFT", 12, y)
  f.basis.label:SetText(color(DIM, "Values: ") .. basisLabel() .. color(DIM, "  (click to switch)"))
  y = y - 22
  f.startBtn:ClearAllPoints(); f.startBtn:SetPoint("TOPLEFT", 10, y)
  f.startBtn:SetText(kind == "farm" and "Stop" or "Start farming")
  f.pauseBtn:ClearAllPoints(); f.pauseBtn:SetPoint("LEFT", f.startBtn, "RIGHT", 4, 0)
  f.pauseBtn:SetShown(kind == "farm")
  f.pauseBtn:SetText(s.pausedAt and "Resume" or "Pause")
  f.histBtn:ClearAllPoints(); f.histBtn:SetPoint("TOPRIGHT", -10, y)
  f:SetHeight(-y + 32)
end

local function shown() return (meter and meter:IsShown()) or (mini and mini:IsShown()) end
Gather.IsShown = function() return shown() and true or false end

-- Shows the meter, full or minimized (whichever you used last).
function Gather.Show()
  if ns.db.gatherMini then
    if not mini then createMini() end
    if meter then meter:Hide() end
    place(mini); mini:Show()
  else
    if not meter then create() end
    if mini then mini:Hide() end
    place(meter); meter:Show()
  end
  Gather.Refresh()
end

function Gather.SetMini(on)
  ns.db.gatherMini = on and true or false
  GameTooltip:Hide()
  Gather.Show()
end

function Gather.Hide()
  if meter then meter:Hide() end
  if mini then mini:Hide() end
end

function Gather.Toggle()
  if shown() then closedThisLogin = true; Gather.Hide()
  else closedThisLogin = false; Gather.Show() end
end

-- Pops the meter up when you gather, unless you closed it since logging in.
function Gather.AutoShow()
  if ns.db.gatherAutoShow == false or closedThisLogin then return end
  if not shown() then Gather.Show() end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ns.SafeRegister(ev, "CHAT_MSG_LOOT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_START",
  "UNIT_SPELLCAST_CHANNEL_STOP", "LOOT_CLOSED", "PLAYER_LOGOUT")
ev:SetScript("OnEvent", function(_, event, a1, a2, a3)
  if not ns.db then return end
  if event == "CHAT_MSG_LOOT" then
    Gather.OnLootLine(a1)
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" and a1 == "player" then
    Gather.OnCast(a3, false)
  elseif event == "UNIT_SPELLCAST_CHANNEL_START" and a1 == "player" then
    Gather.OnCast(a3, true)
  elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" and a1 == "player" then
    if ctx then ctx.untilT = math.min(ctx.untilT, clock() + 3) end
  elseif event == "LOOT_CLOSED" then
    Gather.OnLootClosed()
  elseif event == "PLAYER_LOGOUT" then
    -- logging out mid-session pauses it, so offline time doesn't count
    local farm = Gather.Farm()
    if farm and not farm.pausedAt then farm.pausedAt = time() end
  end
end)

ns.On("READY", function()
  ns.db.gatherSeen = ns.db.gatherSeen or {}
  local farm = Gather.Farm()
  if farm and farm.pausedAt then
    C_Timer.After(5, function() ns.Print("your farming session is paused. Resume or stop it on the gathering meter (/tw gather).") end)
  end
end)
ns.On("REFRESH", function() Gather.ClearCache(); Gather.Refresh() end)

return Gather
