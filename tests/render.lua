-- Renders the addon's real panel and chart window to HTML, using a small fake of
-- the WoW frame API that tracks anchors, sizes, colors and text.
-- usage: lua5.1 tests/render.lua <out.html> <scene>
--   scene: candles | margin | line | empty | best | queue | level | home
local OUT, SCENE = arg[1] or "render.html", arg[2] or "candles"

---------------------------------------------------------------------------
-- fake regions
---------------------------------------------------------------------------
local all, seq = {}, 0
local Region = {}
Region.__index = function(t, k)
  local v = rawget(Region, k)
  if v ~= nil then return v end
  if type(k) == "string" and k:match("^%u") then return function() end end -- other methods: no-op
  return nil
end

local function new(kind, parent, template, layer)
  seq = seq + 1
  local r = setmetatable({ kind = kind, parent = parent, template = template, layer = layer, points = {}, shown = true,
    seq = seq, scripts = {}, children = {}, alpha = 1 }, Region)
  if parent then table.insert(parent.children, r) end
  table.insert(all, r)
  return r
end

local ANCHOR = { TOPLEFT = { 0, 0 }, TOP = { .5, 0 }, TOPRIGHT = { 1, 0 }, LEFT = { 0, .5 }, CENTER = { .5, .5 },
  RIGHT = { 1, .5 }, BOTTOMLEFT = { 0, 1 }, BOTTOM = { .5, 1 }, BOTTOMRIGHT = { 1, 1 } }

function Region:SetPoint(point, a, b, c, d)
  local rel, relPoint, x, y
  if type(a) == "table" then rel, relPoint, x, y = a, b, c, d
    if type(relPoint) == "number" then relPoint, x, y = point, b, c end
  elseif type(a) == "string" and ANCHOR[a] then relPoint, x, y = a, b, c
  else x, y = a, b end
  rel = rel or self.parent
  relPoint = relPoint or point
  for i, p in ipairs(self.points) do if p[1] == point then table.remove(self.points, i) break end end
  table.insert(self.points, { point, rel, relPoint, x or 0, y or 0 })
end
function Region:SetAllPoints(rel) self.points = {}; self:SetPoint("TOPLEFT", rel or self.parent, "TOPLEFT", 0, 0); self:SetPoint("BOTTOMRIGHT", rel or self.parent, "BOTTOMRIGHT", 0, 0) end
function Region:ClearAllPoints() self.points = {} end
function Region:GetPoint() local p = self.points[1]; if p then return p[1], p[2], p[3], p[4], p[5] end end
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetFrameLevel(v) self.level = v end
function Region:GetFrameLevel()
  if self.level then return self.level end
  local d, p = 0, self.parent
  while p do d = d + 1; p = p.parent end
  return d
end
function Region:SetWidth(w) self.w = w end
function Region:SetHeight(h) self.h = h end
function Region:GetWidth() return self.w or 0 end
function Region:GetHeight() return self.h or 0 end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
function Region:SetShown(v) if v then self:Show() else self.shown = false end end
function Region:IsShown() return self.shown end
function Region:SetScript(k, fn) self.scripts[k] = fn end
function Region:GetScript(k) return self.scripts[k] end
function Region:HookScript(k, fn) local old = self.scripts[k]; self.scripts[k] = function(...) if old then old(...) end fn(...) end end
function Region:CreateTexture(_, layer) return new("Texture", self, nil, layer) end
function Region:CreateFontString(_, layer, template) return new("FontString", self, template, layer) end
function Region:CreateLine(_, layer) return new("Line", self, nil, layer) end
function Region:SetColorTexture(r, g, b, a) self.color = { r, g, b, a or 1 }; self.file = nil; self.grad = nil end
function Region:SetTexture(f) self.file = f end
function Region:SetGradient(_, bottom, top) self.grad = { top, bottom } end
function Region:SetText(t) self.text = t ~= nil and tostring(t) or "" end
function Region:GetText() return self.text or "" end
function Region:SetTextColor(r, g, b) self.tcolor = { r, g, b } end
function Region:SetJustifyH(j) self.justify = j end
function Region:SetWordWrap(w) self.wrap = w end
function Region:SetFontObject(f) self.fontObj = f end
function Region:GetStringWidth() return self.text and #self.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 6.2 or 0 end
function Region:SetBackdrop(b) self.backdrop = b end
function Region:SetBackdropColor(r, g, b, a) self.bd = { r, g, b, a or 1 } end
function Region:SetBackdropBorderColor(r, g, b, a) self.bdb = { r, g, b, a or 1 } end
function Region:SetThickness(t) self.thick = t end
function Region:SetStartPoint(p, rel, x, y) self.sp = { p, rel, x, y } end
function Region:SetEndPoint(p, rel, x, y) self.ep = { p, rel, x, y } end
function Region:HasFocus() return false end
function Region:GetChecked() return self.checked end
function Region:SetChecked(v) self.checked = v end
function Region:SetAlpha(a) self.alpha = a end
function Region:SetFrameStrata(s) self.strata = s end
function Region:GetObjectType() return self.kind end
function Region:Click() if self.scripts.OnClick then self.scripts.OnClick(self) end end
function Region:SetEnabled(v) self.disabled = not v end

UIParent = new("Frame", nil)
UIParent.w, UIParent.h = 1160, 720
UIParent.points = {}
UIParent.root = true

function CreateFrame(kind, name, parent, template)
  local f = new(kind, parent, template)
  f.name = name
  if name then _G[name] = f end
  if template == "UIPanelButtonTemplate" then f.Text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.Text:SetPoint("CENTER") end
  if template == "SearchBoxTemplate" then f.Instructions = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); f.Instructions:SetPoint("LEFT", 20, 0) end
  if template == "UIPanelCloseButton" then f:SetSize(24, 24) end
  return f
end
-- button text goes through SetText
local baseSetText = Region.SetText
function Region:SetText(t)
  if self.kind == "Button" and self.Text then self.Text:SetText(t) else baseSetText(self, t) end
end

---------------------------------------------------------------------------
-- fake game API and data
---------------------------------------------------------------------------
local NOW = os.time({ year = 2026, month = 11, day = 25, hour = 18 })
time = function(t) if t then return os.time(t) end return NOW end
date = os.date
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
hooksecurefunc = function(t, k, fn) if type(t) == "string" then return end local old = t[k]; t[k] = function(...) if old then old(...) end fn(...) end end
C_Timer = { After = function(_, fn) fn() end }
C_AddOns = { GetAddOnMetadata = function() return (io.open("Tradewise/Tradewise.toc"):read("*a"):match("Version: (%S+)")) end }
GetBuildInfo = function() return "1.60.1", "70425", "Nov 2026", 16001 end
UnitName = function() return "Colin" end
GetRealmName = function() return "Forever" end
SlashCmdList = {}
UISpecialFrames = {}
GameTooltip = new("Frame", nil); ItemRefTooltip = new("Frame", nil)
EventRegistry = { RegisterCallback = function() end }
Enum = { BagIndex = { Backpack = 0 } }
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }
CreateColor = function(r, g, b, a) return { r, g, b, a } end

ITEM_QUALITY_COLORS = { [1] = { r = 1, g = 1, b = 1, hex = "|cffffffff" }, [2] = { r = 0.12, g = 1, b = 0, hex = "|cff1eff00" } }
local ITEMS = {
  [7048] = { "Azure Silk Hood", 2, 3 }, [4305] = { "Bolt of Silk Cloth", 1, 30 },
  [6260] = { "Blue Dye", 1, 10 }, [2321] = { "Fine Thread", 1, 12 },
}
C_Item = {
  GetItemInfo = function(id) local i = ITEMS[id]; if i then return i[1], "link", i[2] end end,
  GetItemIconByID = function(id) return "icon:" .. id end,
  GetItemCount = function(id) return ITEMS[id] and ITEMS[id][3] or 0 end,
}
local DAY0 = os.time({ year = 2020, month = 1, day = 1, hour = 0 })
local today = math.floor((os.time({ year = 2026, month = 11, day = 25, hour = 0 }) - DAY0) / 86400 + 0.5)
local seed = 7
local function rnd() seed = (seed * 9301 + 49297) % 233280; return seed / 233280 end
local function wday(d) return tonumber(os.date("%w", DAY0 + d * 86400 + 43200)) end
local history = { [7048] = {}, [4305] = {} }
local base = { [7048] = 36000, [4305] = 10200 }
for d = today - 20, today do
  for id, b in pairs(base) do
    local wk = wday(d)
    local weekend = (wk == 0 or wk == 6) and (id == 7048 and 4500 or 600) or 0
    local p = math.floor(b + (d - today + 20) * (id == 7048 and 60 or 80) + weekend + (rnd() - 0.5) * b * 0.06)
    history[id][d] = { low = p, high = math.floor(p * (1.03 + rnd() * 0.05)), qty = 40 + math.floor(rnd() * 90) + (weekend > 0 and 50 or 0) }
  end
end
local current = { [7048] = history[7048][today].low, [4305] = history[4305][today].low }
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(_, id) return current[id] end,
  GetAuctionAgeByItemID = function() return 0 end,
  GetDisenchantPriceByItemID = function(_, id) return id == 7048 and 17500 or nil end,
  RegisterForDBUpdate = function() end,
} }, Database = { GetPriceHistory = function(_, key)
  local h = history[tonumber(key)]
  if not h then return {} end
  local out = {}
  for d, e in pairs(h) do table.insert(out, { rawDay = tostring(d), minSeen = e.low, maxSeen = e.high, available = e.qty }) end
  return out
end } }

---------------------------------------------------------------------------
-- load the addon
---------------------------------------------------------------------------
local ns = {}
local handlers = {}
local baseRegister = Region.RegisterEvent
function Region:RegisterEvent(ev) handlers[ev] = handlers[ev] or {}; table.insert(handlers[ev], self) end
if SCENE == "elvui" then ElvUI = { {} } end -- ElvUI loaded (no Skins module: the flat stand-in)
local toc = io.open("Tradewise/Tradewise.toc"):read("*a")
for file in toc:gmatch("\n([%w_]+)%.lua") do
  assert(loadfile("Tradewise/" .. file .. ".lua"))("Tradewise", ns)
end
local function fire(ev, ...) for _, f in ipairs(handlers[ev] or {}) do f.scripts.OnEvent(f, ev, ...) end end
fire("ADDON_LOADED", "Tradewise")
ns.db.point = { "TOPLEFT", "TOPLEFT", 16, -16 }
ns.db.recipes[8786] = { name = "Azure Silk Hood", outItemID = 7048, yield = 1,
  reagents = { { itemID = 4305, need = 2 }, { itemID = 6260, need = 2 }, { itemID = 2321, need = 1 } } }
-- the addon's own log for the last 8 days: several scans a day give real candles
ns.db.priceLog = { [7048] = {}, [4305] = {} }
for d = today - 7, today do
  for id, h in pairs(history) do
    local e = h[d]
    local n = (d == today) and 2 or 4
    for k = 1, n do
      local t = DAY0 + d * 86400 + (8 + k * 3) * 3600
      local p = (k == 1 or k == n) and math.floor(e.low + (e.high - e.low) * rnd()) or e.low
      if k == 2 then p = e.low end
      table.insert(ns.db.priceLog[id], { t, p })
    end
  end
end

if SCENE == "gather" or SCENE == "gathermini" then
  -- a farming session in progress: herbs and ore, 45 minutes in
  local G = ns.Gather
  local gathered = {
    { 2447, "Peacebloom", 52, 38 }, { 765, "Silverleaf", 41, 30 }, { 785, "Mageroyal", 22, 145 },
    { 2449, "Earthroot", 18, 60 }, { 2770, "Copper Ore", 24, 70 }, { 2835, "Rough Stone", 30, 12 },
    { 2771, "Tin Ore", 6, 160 }, { 774, "Malachite", 2, 90 },
  }
  local farm = G.NewSession(NOW - 2712); farm.kind = "farm"; farm.zone = "The Barrens"
  for _, g in ipairs(gathered) do
    ITEMS[g[1]] = { g[2], 1, 0 }; g[4] = g[4] * 6; current[g[1]] = math.floor(g[4] * 1.12)
    history[g[1]] = {}
    for d = today - 20, today do history[g[1]][d] = { low = g[4] + ((d * 7) % 5) - 2, high = g[4] + 6, qty = 50 } end
    farm.items[g[1]] = g[3]
  end
  farm.nodes, farm.byProf = 47, { Herbalism = 36, Mining = 11 }
  G.Data().farm = farm
  ns.db.gatherPoint = { "TOPLEFT", "TOPLEFT", 16, -16 }
  ns.db.gatherMini = SCENE == "gathermini"
  G.Show()
  UIParent.w, UIParent.h = 300, 360
end
local BOOK = SCENE == "best" or SCENE == "queue" or SCENE == "level" or SCENE == "home" or SCENE == "guide"
if BOOK then
  UIParent.w = 1400
  -- a fuller recipe book across a few professions
  local extra = {
    -- itemID, name, quality, held, price
    { 4234, "Light Leather", 1, 222, 35 }, { 4470, "Simple Wood", 1, 0, nil }, { 7049, "Camp Chair", 1, 0, 160 },
    { 6290, "Brilliant Smallfish", 1, 34, 19 }, { 3371, "Empty Vial", 1, 0, nil }, { 7050, "Fish Bowl", 1, 0, 59 },
    { 4306, "Silk Cloth", 1, 60, 300 }, { 7051, "Silk Headband", 2, 0, 800 }, { 2592, "Wool Cloth", 1, 40, 110 },
    { 3530, "Wool Bandage", 1, 0, 95 }, { 4237, "Handstitched Leather Belt", 1, 0, 140 }, { 2318, "Light Leather", 1, 0, nil },
    { 4239, "Embossed Leather Gloves", 2, 0, 420 }, { 4304, "Thick Leather", 1, 0, nil },
  }
  for _, e in ipairs(extra) do ITEMS[e[1]] = { e[2], e[3], e[4] }; current[e[1]] = e[5] end
  ns.db.vendorBuy[4470], ns.db.vendorBuy[3371] = 38, 4
  local function add(id, out, prof, reagents, yield)
    local rs = {}
    for _, r in ipairs(reagents) do table.insert(rs, { itemID = r[1], need = r[2] }) end
    ns.db.recipes[id] = { name = ITEMS[out][1], outItemID = out, yield = yield or 1, reagents = rs, profession = prof }
  end
  ns.db.recipes[8786].profession = "Tailoring"
  add(9001, 7049, "Leatherworking", { { 4234, 3 }, { 4470, 2 } })
  add(9002, 7050, "Cooking", { { 6290, 1 }, { 3371, 1 } })
  add(9003, 4305, "Tailoring", { { 4306, 4 } })
  add(9004, 7051, "Tailoring", { { 4306, 3 }, { 2321, 2 } })
  add(9005, 3530, "First Aid", { { 2592, 1 } })
  add(9006, 4237, "Leatherworking", { { 4234, 4 }, { 2321, 1 } })
  add(9007, 4239, "Leatherworking", { { 4304, 2 }, { 2321, 2 } })
  ns.db.known = { ["Colin-Forever"] = {} }
  for id in pairs(ns.db.recipes) do ns.db.known["Colin-Forever"][id] = true end
  ns.db.point = { "TOPLEFT", "TOPLEFT", 936, -16 }
  -- colours and skill for the leveling view
  local diffs = ns.CharTable("difficulty")
  for id, d in pairs({ [8786] = 1, [9001] = 0, [9002] = 2, [9003] = 0, [9004] = 1, [9005] = 2, [9006] = 0, [9007] = 0 }) do
    diffs[id] = { d = d, ups = 1 }
  end
  ns.CharTable("skill")["Tailoring"] = { level = 128, max = 150 }
  ns.CharTable("skill")["Leatherworking"] = { level = 88, max = 150 }
  -- a few of your own sales
  local ev = ns.Sales.Log().events
  for k = 1, 9 do table.insert(ev, { t = NOW - k * 36000, kind = "sold", itemID = 7049, qty = 2, money = 300 }) end
  table.insert(ev, { t = NOW - 86400, kind = "expired", itemID = 7049, qty = 2, deposit = 40 })
  -- a queue
  ns.CharTable("queue")[8786] = 6
  ns.CharTable("restock")[9001] = 20
end
local COACH = SCENE == "coach" or SCENE == "coachqueue"
if SCENE == "compact" then ns.db.compact = true end
if COACH then
  if SCENE == "coachqueue" then ns.CharTable("queue")[3865] = 4; ns.CharTable("queue")[8786] = 3 end
  -- a stand-in profession window with the coach under it
  ns.CharTable("skill")["Tailoring"] = { level = 128, max = 150 }
  local pf = CreateFrame("Frame", "ProfessionsFrame", UIParent, "BackdropTemplate")
  pf:SetSize(640, 300); pf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20)
  pf:SetBackdrop({}); pf:SetBackdropColor(0.16, 0.17, 0.19, 1); pf:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
  local hdr = pf:CreateFontString(nil, "OVERLAY", "GameFontNormal"); hdr:SetPoint("TOPLEFT", 14, -10); hdr:SetText("Tailoring  |cffaaaaaa128 / 150|r")
  local listBg = pf:CreateTexture(nil, "BACKGROUND"); listBg:SetColorTexture(0.1, 0.105, 0.12, 1)
  listBg:SetPoint("TOPLEFT", 6, -34); listBg:SetSize(250, 258)
  local names = { { "Azure Silk Hood", "ffff00", 8786 }, { "Silk Headband", "ffff00", 8762 }, { "Green Silk Armor", "40bf40" },
    { "Lesser Wizard's Robe", "ff8040" }, { "Earthen Vest", "40bf40" }, { "Bolt of Silk Cloth", "ff8040", 3865 }, { "Formal White Shirt", "ff8040" } }
  for i, n in ipairs(names) do
    local b = CreateFrame("Button", nil, pf); b:SetSize(240, 22); b:SetPoint("TOPLEFT", 10, -40 - (i - 1) * 24)
    local t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); t:SetPoint("LEFT", 6, 0); t:SetText("|cff" .. n[2] .. n[1] .. "|r")
    if i == 1 then local sel = b:CreateTexture(nil, "BACKGROUND"); sel:SetColorTexture(1, 0.82, 0, 0.12); sel:SetAllPoints() end
    b.node = { GetData = function() return { recipeInfo = { name = n[1], recipeID = n[3] } } end }
  end
  local d = pf:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); d:SetPoint("TOPLEFT", 280, -46); d:SetText("|cff1eff00Azure Silk Hood|r")
  local d2 = pf:CreateFontString(nil, "OVERLAY", "GameFontDisable"); d2:SetPoint("TOPLEFT", 280, -76); d2:SetText("(the profession window as usual)")
  C_TradeSkillUI = { GetBaseProfessionInfo = function() return { professionName = "Tailoring", skillLevel = 128, maxSkillLevel = 150 } end,
    GetTradeSkillDisplayName = function() return nil end }
  ns.Guides.Coach.Refresh()   -- first look (no toast)
  C_Timer.After = function() end -- keep the toast up for the picture
  C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionName = "Tailoring", skillLevel = 129, maxSkillLevel = 150 } end
  ns.CharTable("skill")["Tailoring"] = { level = 129, max = 150 }
  ns.Guides.Coach.Refresh()
  -- badges for the list, now that the coach knows the profession
  for _, child in ipairs(pf.children) do
    if child.node then ns.Guides.BadgeButton(child, child.node); ns.Tooltip.ProfitButton(child, child.node, true) end
  end
  UIParent.w, UIParent.h = 700, 420
end
if COACH then
elseif SCENE == "home" then ns.UI.Toggle() elseif SCENE ~= "gather" and SCENE ~= "gathermini" then ns.UI.ShowRecipe(8786) end
if SCENE ~= "panel" and SCENE ~= "gather" and SCENE ~= "gathermini" and not COACH and SCENE ~= "compact" and not BOOK then ns.Chart.Toggle(true) end
if SCENE == "line" then ns.db.chartMode = "line"; ns.Chart.Refresh() end
if SCENE == "candles" or SCENE == "line" then
  -- the Bolt of Silk Cloth tab
  local chart = TradewiseChart
  chart.tabs[SCENE == "line" and 1 or 2]:Click()
end
if SCENE == "margin" then TradewiseChart.tabs[3]:Click() end
if SCENE == "queue" or SCENE == "level" then ns.Best.SetMode(SCENE) end
if SCENE == "guide" then ns.Best.SetMode("level"); ns.db.bestProf = "Tailoring" end
if SCENE == "best" or SCENE == "queue" or SCENE == "level" or SCENE == "guide" then
  ns.UI.panel.GetLeft = function() return 936 end
  ns.UI.panel.GetEffectiveScale = function() return 1 end
  ns.Best.Toggle(true)
end
-- hover a day
if TradewiseChart then
  local cols = {}
  for _, r in ipairs(all) do if r.parent == TradewiseChart.plot and r.kind == "Frame" and r.scripts.OnEnter and r.shown then table.insert(cols, r) end end
  if #cols > 4 then cols[#cols - 3].scripts.OnEnter(cols[#cols - 3]) end
end

---------------------------------------------------------------------------
-- layout
---------------------------------------------------------------------------
local FONTS = {
  GameFontNormalHuge = { 22, { 1, .82, 0 } }, GameFontNormalLarge = { 17, { 1, .82, 0 } },
  GameFontNormal = { 13, { 1, .82, 0 } }, GameFontHighlight = { 13, { 1, 1, 1 } },
  GameFontHighlightSmall = { 11.5, { 1, 1, 1 } }, GameFontNormalSmall = { 11.5, { 1, .82, 0 } },
  GameFontDisableSmall = { 11.5, { .55, .55, .55 } }, GameFontDisable = { 13, { .55, .55, .55 } },
}
local function font(r) return FONTS[r.fontObj or r.template] or FONTS.GameFontHighlightSmall end
local function plain(t) return (t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
local function textW(r)
  local sz = font(r)[1]
  local longest = 0
  for line in (plain(r.text) .. "\n"):gmatch("(.-)\n") do longest = math.max(longest, #line) end
  return longest * sz * 0.48
end

local rects = {}
local function rect(r)
  if r.root then return { l = 0, t = 0, r = r.w, b = r.h } end
  if rects[r] then return rects[r] end
  rects[r] = false -- cycle guard
  local L, R, T, B, CX, CY
  for _, p in ipairs(r.points) do
    local rr = p[2] and rect(p[2])
    if rr then
      local a = ANCHOR[p[3]]
      local X = rr.l + (rr.r - rr.l) * a[1] + p[4]
      local Y = rr.t + (rr.b - rr.t) * a[2] - p[5]
      local s = ANCHOR[p[1]]
      if s[1] == 0 then L = X elseif s[1] == 1 then R = X else CX = X end
      if s[2] == 0 then T = Y elseif s[2] == 1 then B = Y else CY = Y end
    end
  end
  local w = r.w
  local h = r.h
  if r.kind == "FontString" then
    w = w or textW(r)
    local lines = 1
    for _ in plain(r.text):gmatch("\n") do lines = lines + 1 end
    if r.wrap and r.w then lines = math.max(lines, math.ceil(textW(r) / r.w)) end
    h = h or (font(r)[1] + 3) * lines
  end
  w, h = w or 0, h or 0
  if not L and not R and CX then L = CX - w / 2 end
  if L and not R then R = L + w elseif R and not L then L = R - w end
  if not T and not B and CY then T = CY - h / 2 end
  if T and not B then B = T + h elseif B and not T then T = B - h end
  if not (L and T) then rects[r] = nil; return nil end
  local out = { l = L, t = T, r = R, b = B }
  rects[r] = out
  return out
end

local function visible(r)
  while r do
    if not r.shown then return false end
    if r.root then return true end
    r = r.parent
  end
  return false
end
-- How deep a region draws: its frame level (one more than its parent's unless set with
-- SetFrameLevel), like the game. Textures and text draw at their frame's level.
local function depth(r)
  if (r.kind == "Texture" or r.kind == "FontString" or r.kind == "Line") and r.parent then
    return depth(r.parent) + 1
  end
  if r.level then return r.level end
  if not r.parent then return 0 end
  return depth(r.parent) + 1
end

local function rgba(c, a) return ("rgba(%d,%d,%d,%.3f)"):format(c[1] * 255, c[2] * 255, c[3] * 255, (c[4] or 1) * (a or 1)) end
local function esc(s) return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function wowText(t, base)
  t = esc(t or "")
  t = t:gsub("|T[^|]*|t", '<span style="display:inline-block;width:11px;height:11px;margin-right:2px;vertical-align:-1px;border-radius:2px;background:linear-gradient(135deg,#7bbf5a,#2e5d25)"></span>')
  t = t:gsub("|c%x%x(%x%x%x%x%x%x)(.-)|r", function(hex, inner) return '<span style="color:#' .. hex .. '">' .. inner .. "</span>" end)
  t = t:gsub("|c%x%x(%x%x%x%x%x%x)", function(hex) return '<span style="color:#' .. hex .. '">' end)
  return (t:gsub("\n", "<br>"))
end
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
local ICONS = {
  ["icon:2447"] = "radial-gradient(circle at 50% 45%,#f4f0a0 0 18%,#7fbf4a 20% 55%,#24481c 100%)",
  ["icon:765"] = "radial-gradient(circle at 50% 45%,#e8f0f4 0 20%,#8fb0a8 22% 55%,#2b3d38 100%)",
  ["icon:785"] = "radial-gradient(circle at 50% 45%,#ffd36b 0 18%,#c46b2c 20% 55%,#3e2010 100%)",
  ["icon:2449"] = "radial-gradient(circle at 50% 55%,#c79a6a 0 30%,#6e4a2b 32% 60%,#2a1a0e 100%)",
  ["icon:2770"] = "radial-gradient(circle at 40% 40%,#f0a060 0 20%,#a4572a 25% 55%,#3a2214 100%)",
  ["icon:2835"] = "radial-gradient(circle at 40% 40%,#bdb6aa 0 25%,#6f6a62 30% 60%,#2a2824 100%)",
  ["icon:2771"] = "radial-gradient(circle at 40% 40%,#e6e2d6 0 20%,#8c887c 25% 55%,#33312c 100%)",
  ["icon:774"] = "radial-gradient(circle at 50% 45%,#7ff0a0 0 20%,#1f9a55 25% 55%,#0b3a20 100%)",
  ["icon:7048"] = "radial-gradient(circle at 50% 40%,#5aa0ff 0,#2155a8 45%,#0d2147 100%)",
  ["icon:4305"] = "repeating-linear-gradient(135deg,#d8d2e8 0 4px,#a89cc8 4px 8px)",
  ["icon:6260"] = "radial-gradient(circle at 50% 60%,#3d7bff 0,#1a3b8f 60%,#0a1a40 100%)",
  ["icon:2321"] = "radial-gradient(circle,#efe6cf 0 30%,#a08d63 32% 60%,#3d3222 62%)",
  -- the start page's ready-check marks
  ["Interface\\RaidFrame\\ReadyCheck-Ready"] = "radial-gradient(circle,#5fe07a 0 45%,#1c6b2c 50% 62%,transparent 66%)",
  ["Interface\\RaidFrame\\ReadyCheck-Waiting"] = "radial-gradient(circle,#ffd36b 0 45%,#8a5d0c 50% 62%,transparent 66%)",
  ["Interface\\RaidFrame\\ReadyCheck-NotReady"] = "radial-gradient(circle,#ff6a5a 0 45%,#7a160c 50% 62%,transparent 66%)",
}

local html = {}
local svg = {}
local function z(r)
  local zz = depth(r) * 10 + (LAYER[r.layer] or 3)
  local p = r
  while p do if p.strata == "DIALOG" then zz = zz + 1000 end p = p.parent end
  return zz
end
table.sort(all, function(a, b) return a.seq < b.seq end)
for _, r in ipairs(all) do
  if visible(r) and not r.root then
    local box = r.kind ~= "Line" and rect(r)
    if r.kind == "Line" and r.sp and r.ep then
      local function pt(p)
        local rr = rect(p[2]); if not rr then return end
        local a = ANCHOR[p[1]]
        return rr.l + (rr.r - rr.l) * a[1] + p[3], rr.t + (rr.b - rr.t) * a[2] - p[4]
      end
      local x1, y1 = pt(r.sp); local x2, y2 = pt(r.ep)
      if x1 and x2 and r.color then
        table.insert(svg, ('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%.1f" stroke-linecap="round"/>'):format(x1, y1, x2, y2, rgba(r.color), r.thick or 1))
      end
    elseif box then
      local st = ("left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;z-index:%d;"):format(box.l, box.t, box.r - box.l, box.b - box.t, z(r))
      if r.kind == "Texture" then
        if r.file and ICONS[r.file] then st = st .. "background:" .. ICONS[r.file] .. ";"
        elseif r.grad then st = st .. ("background:linear-gradient(%s,%s);"):format(rgba(r.grad[1]), rgba(r.grad[2]))
        elseif r.color then st = st .. "background:" .. rgba(r.color) .. ";"
        elseif r.file then st = st .. "background:#444;" end
        table.insert(html, ('<div class="t" style="%s"></div>'):format(st))
      elseif r.kind == "FontString" and r.text and r.text ~= "" then
        local f = font(r)
        local c = r.tcolor or f[2]
        st = st .. ("font-size:%.1fpx;color:%s;text-align:%s;white-space:%s;"):format(f[1], rgba(c), (r.justify or "CENTER"):lower(), r.wrap and "pre-wrap" or "pre")
        if not r.w then st = st .. "width:auto;" end
        local p = r.parent
        if p and p.kind == "Button" and p.template == "UIPanelButtonTemplate" then st = st .. "text-align:center;" end
        table.insert(html, ('<div class="fs" style="%s">%s</div>'):format(st, wowText(r.text)))
      elseif r.backdrop then
        st = st .. ("background:%s;border:2px solid %s;border-radius:5px;"):format(r.bd and rgba(r.bd) or "#111", r.bdb and rgba(r.bdb) or "#888")
        table.insert(html, ('<div class="t" style="%s;box-shadow:0 0 0 1px #000,0 14px 30px rgba(0,0,0,.6)"></div>'):format(st))
      elseif r.template == "UIPanelButtonTemplate" then
        table.insert(html, ('<div class="btn" style="%s"></div>'):format(st))
      elseif r.template == "UIPanelCloseButton" then
        table.insert(html, ('<div class="close" style="%s">&#x2715;</div>'):format(st))
      elseif r.template == "InputBoxTemplate" then
        table.insert(html, ('<div class="input" style="%s;text-align:right;z-index:%d">%s</div>'):format(st, z(r) + 6, esc(r.text or "")))
      elseif r.template == "SearchBoxTemplate" then
        table.insert(html, ('<div class="search" style="%s">&#x1F50D;</div>'):format(st))
      end
    end
  end
end

local f = io.open(OUT, "w")
f:write([[<!doctype html><meta charset="utf-8"><style>
body{margin:0;background:radial-gradient(ellipse at 30% 20%,#2a2f3a 0,#12141a 55%,#0b0c0f 100%);width:1160px;height:720px;overflow:hidden;position:relative;font-family:"Friz Quadrata TT",Georgia,serif}
.t,.fs,.btn,.close,.input,.search{position:absolute;box-sizing:border-box}
.fs{white-space:pre;line-height:1.15;overflow:visible;text-shadow:1px 1px 0 #000}
.btn{background:linear-gradient(#a3241a,#5a0e08);border:1px solid #c8a35a;border-radius:3px;box-shadow:inset 0 1px 0 rgba(255,255,255,.15)}
.close{background:linear-gradient(#8b1a10,#4a0b06);border:1px solid #c8a35a;border-radius:4px;color:#ffd100;font:13px Arial;display:flex;align-items:center;justify-content:center;transform:scale(.8)}
.input{background:#0b0906;border:1px solid #5b4a30;border-radius:3px;color:#fff;font:12px Arial;padding:1px 5px}
.search{background:#0b0906;border:1px solid #5b4a30;border-radius:10px;color:#8a7a5a;font:11px Arial;padding:2px 7px}
svg{position:absolute;left:0;top:0;z-index:500;pointer-events:none}
</style>]])
f:write(table.concat(html, "\n"))
f:write('<svg width="1160" height="720">' .. table.concat(svg, "") .. "</svg>")
f:close()
print("rendered " .. SCENE .. " to " .. OUT)
