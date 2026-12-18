-- The Tradewise panel ("Artisan's Ledger" look): docks beside the profession
-- window or the auction house. The price chart lives in Chart.lua and slides out
-- from the panel's right edge.
local _, ns = ...
local UI = {}
ns.UI = UI

local C = ns.Calc
local MAX_ROWS = 8
local W = 440
local ROW_H, ROWS_TOP = 34, 292
local GOLD, DIM, WIN, LOSE, WARN = "ffd100", "a69d86", "3ecf6a", "ef5a4f", "f0a43a"
local SECTION = { 0.65, 0.54, 0.33 }
local TRIM = { 0.78, 0.62, 0.32 }

local panel, rows, state = nil, {}, { recipeID = nil, crafts = nil }
UI.state = state

local function color(hex, text) return "|cff" .. hex .. text .. "|r" end
local function money(copper) return C.FormatMoney(copper) end

local function itemInfo(itemID)
  local name, _, quality = C_Item.GetItemInfo(itemID)
  if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
  local icon = (C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)) or (GetItemIcon and GetItemIcon(itemID))
  local q = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  return name or ("item " .. itemID), icon or "Interface\\Icons\\INV_Misc_QuestionMark", q, quality
end
UI.ItemInfo = itemInfo

local function itemName(itemID)
  local name, _, q = itemInfo(itemID)
  return q and q.hex and (q.hex .. name .. "|r") or name
end

---------------------------------------------------------------------------
-- small widget helpers
---------------------------------------------------------------------------
local function tex(parent, layer, r, g, b, a)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  t:SetColorTexture(r, g, b, a or 1)
  return t
end
UI.Tex = tex

local function gradient(t, top, bottom)
  if t.SetGradient and CreateColor then
    pcall(t.SetGradient, t, "VERTICAL", CreateColor(unpack(bottom)), CreateColor(unpack(top)))
  end
end
UI.Gradient = gradient

local function text(parent, template, justify, width)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  if width then fs:SetWidth(width) end
  return fs
end
UI.Text = text

local function hint(widget, title, body)
  widget:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(title)
    if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
UI.Hint = hint

---------------------------------------------------------------------------
-- The look: colours for Tradewise's own buttons and switches.
---------------------------------------------------------------------------
local THEMES = {
  classic = {
    quiet = { 0.17, 0.13, 0.085, 1 }, quietTop = { 0.24, 0.19, 0.12, 1 }, quietEdge = { 0.6, 0.48, 0.25, 1 },
    quietText = { 0.93, 0.86, 0.7 },
    primary = { 0.55, 0.37, 0.05, 1 }, primaryTop = { 0.93, 0.73, 0.24, 1 }, primaryEdge = { 1, 0.88, 0.54, 1 },
    primaryText = { 0.1, 0.06, 0 },
    linkText = { 0.85, 0.76, 0.56 },
    seg = { 0.11, 0.085, 0.06, 1 }, segOn = { 0.29, 0.22, 0.09, 1 }, segEdge = { 0.42, 0.33, 0.19, 1 },
    segText = { 0.79, 0.71, 0.51 }, segTextOn = { 1, 0.82, 0 },
  },
}
-- ElvUI's look: flat dark greys, black 1px edges, ElvUI's gold for the main button.
THEMES.elvui = {
  quiet = { 0.1, 0.1, 0.1, 1 }, quietTop = { 0.13, 0.13, 0.13, 1 }, quietEdge = { 0, 0, 0, 1 },
  quietText = { 0.9, 0.9, 0.9 },
  primary = { 0.8, 0.6, 0.02, 1 }, primaryTop = { 0.996, 0.769, 0, 1 }, primaryEdge = { 0, 0, 0, 1 },
  primaryText = { 0.06, 0.05, 0.02 },
  linkText = { 0.996, 0.769, 0 },
  seg = { 0.08, 0.08, 0.08, 1 }, segOn = { 0.24, 0.24, 0.24, 1 }, segEdge = { 0, 0, 0, 1 },
  segText = { 0.65, 0.65, 0.65 }, segTextOn = { 0.996, 0.769, 0 },
  flat = true,
}
UI.THEMES = THEMES

-- With ElvUI loaded (and the option on), Tradewise's windows take ElvUI's look.
-- Decided once per login, before any window is built (changing it needs a /reload).
function UI.PickTheme()
  local want = ElvUI and ns.db and ns.db.elvuiLook ~= false
  UI.themeName = want and "elvui" or "classic"
  return UI.themeName
end

-- The look is picked the first time a window asks, once saved settings are loaded.
function UI.Theme()
  if not UI.themeName and ns.db then UI.PickTheme() end
  return THEMES[UI.themeName or "classic"] or THEMES.classic
end

local function elvSkins()
  local E = type(ElvUI) == "table" and ElvUI[1]
  if not (E and E.GetModule) then return nil end
  local ok, S = pcall(E.GetModule, E, "Skins")
  return ok and S or nil
end

-- A window's frame (and its header band, if any) in the current look. Classic leaves
-- them as built; ElvUI gets its "Transparent" template or a flat stand-in.
function UI.SkinFrame(frame, band)
  if not UI.Theme().flat or not frame then return end
  local done = false
  -- ElvUI adds SetTemplate to every frame; only trust it when ElvUI itself is there
  if elvSkins() and frame.SetTemplate then done = pcall(frame.SetTemplate, frame, "Transparent") end
  if not done and frame.SetBackdrop then
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    frame:SetBackdropColor(0.06, 0.06, 0.06, 0.9)
    frame:SetBackdropBorderColor(0, 0, 0, 1)
  end
  if band then
    band:SetColorTexture(0.1, 0.1, 0.1, 1)
    gradient(band, { 0.12, 0.12, 0.12, 1 }, { 0.09, 0.09, 0.09, 1 })
  end
end

-- Edit boxes and close buttons through ElvUI's own skinning, when it's there.
function UI.SkinWidget(kind, widget)
  if not UI.Theme().flat or not widget then return end
  local S = elvSkins()
  local fn = S and ({ edit = "HandleEditBox", close = "HandleCloseButton" })[kind]
  if fn and S[fn] then pcall(S[fn], S, widget) end
end

-- An icon with a quality-colored frame around it.
local function iconBox(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  f.border = tex(f, "BACKGROUND", 0.3, 0.3, 0.3, 1)
  f.border:SetAllPoints()
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetPoint("TOPLEFT", 2, -2)
  f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  function f:SetItem(icon, q)
    self.icon:SetTexture(icon)
    if q then self.border:SetColorTexture(q.r, q.g, q.b, 1) else self.border:SetColorTexture(0.35, 0.35, 0.35, 1) end
  end
  return f
end
UI.IconBox = iconBox

-- A thin 1px outline around a frame.
local function outline(f, r, g, b, a)
  local edges = {}
  for i, spec in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
    { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local e = tex(f, "BORDER", r, g, b, a)
    e:SetPoint(spec[1]); e:SetPoint(spec[2])
    if spec[3] then e:SetWidth(spec[3]) else e:SetHeight(spec[4]) end
    edges[i] = e
  end
  function f:SetOutlineColor(...) for _, e in ipairs(edges) do e:SetColorTexture(...) end end
  return edges
end
UI.Outline = outline

-- A button Tradewise draws itself. style: "primary" (gold: the one main action on a
-- window), "quiet" (dark: everything else) or "link" (just text).
local function styleButton(b, style)
  local th = UI.Theme()
  b.style = style or b.style or "quiet"
  if b.style == "primary" then
    b.bg:SetColorTexture(th.primary[1], th.primary[2], th.primary[3], th.primary[4])
    gradient(b.bg, th.primaryTop, th.primary)
    b:SetOutlineColor(unpack(th.primaryEdge))
    b.label:SetTextColor(unpack(th.primaryText))
    b.label:SetShadowOffset(0, 0)
  elseif b.style == "link" then
    b.bg:SetColorTexture(0, 0, 0, 0)
    b:SetOutlineColor(0, 0, 0, 0)
    b.label:SetTextColor(unpack(th.linkText))
  else
    b.bg:SetColorTexture(th.quiet[1], th.quiet[2], th.quiet[3], th.quiet[4])
    gradient(b.bg, th.quietTop, th.quiet)
    b:SetOutlineColor(unpack(th.quietEdge))
    b.label:SetTextColor(unpack(th.quietText))
  end
end
UI.StyleButton = styleButton

local function flatButton(parent, label, width, onClick, height, style)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, height or 22)
  b.bg = tex(b, "BACKGROUND", 1, 1, 1, 1)
  b.bg:SetAllPoints()
  outline(b, 1, 1, 1, 1)
  b.label = text(b, "GameFontNormal", "CENTER", width - 4)
  b.label:SetPoint("CENTER", 0, 0)
  b:SetHighlightTexture("Interface\\Buttons\\WHITE8x8", "ADD")
  local hl = b.GetHighlightTexture and b:GetHighlightTexture()
  if hl and hl.SetVertexColor then hl:SetVertexColor(1, 1, 1, 0.1) end
  function b:SetText(t) self.label:SetText(t) end
  function b:GetText() return self.label:GetText() end
  local setEnabled = b.SetEnabled
  function b:SetEnabled(on)
    if setEnabled then setEnabled(self, on) end
    self.label:SetAlpha(on and 1 or 0.45)
  end
  b:SetText(label)
  b:SetScript("OnClick", onClick)
  styleButton(b, style)
  return b
end
UI.FlatButton = flatButton
UI.Button = flatButton -- (parent, label, width, onClick, height, style)

-- One segment of a row of tabs or a switch.
local function segButton(parent, label, width, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, 20)
  b.bg = tex(b, "BACKGROUND", 0.11, 0.085, 0.06, 1)
  b.bg:SetAllPoints()
  outline(b, unpack(UI.Theme().segEdge))
  b.text = text(b, "GameFontNormalSmall", "CENTER", width)
  b.text:SetPoint("CENTER", 0, 0)
  b.text:SetText(label)
  b:SetScript("OnClick", onClick)
  function b:SetActive(on)
    local th = UI.Theme()
    local c = on and th.segOn or th.seg
    self.bg:SetColorTexture(c[1], c[2], c[3], c[4])
    self.text:SetTextColor(unpack(on and th.segTextOn or th.segText))
    self.active = on and true or false
  end
  b:SetActive(false)
  return b
end
UI.Seg = segButton

-- A switch that shows every choice, with the current one lit.
-- choices: { { label, width, value, hintTitle, hintBody }, ... }
-- get() returns the current value; pick(value) sets it.
function UI.Switch(parent, choices, get, pick)
  local f = CreateFrame("Frame", nil, parent)
  f.buttons = {}
  local x = 0
  for i, c in ipairs(choices) do
    local b = segButton(f, c[1], c[2], function() pick(c[3]); f:Sync() end)
    b:SetPoint("TOPLEFT", x, 0)
    x = x + c[2] - 1
    b.value = c[3]
    if c[4] then UI.Hint(b, c[4], c[5]) end
    f.buttons[i] = b
  end
  f:SetSize(x + 1, 20)
  function f:Sync()
    local v = get()
    for _, b in ipairs(self.buttons) do b:SetActive(b.value == v) end
  end
  f:Sync()
  return f
end

-- Draws a polyline in `frame` from points {x, y} (frame-relative, from BOTTOMLEFT).
-- Reuses the lines in `pool`. Returns how many were used.
local function polyline(frame, pool, pts, r, g, b, a, thickness)
  local n = 0
  if not frame.CreateLine then return 0 end
  for i = 2, #pts do
    n = n + 1
    local l = pool[n]
    if not l then l = frame:CreateLine(nil, "ARTWORK"); pool[n] = l end
    l:SetThickness(thickness or 1.5)
    l:SetColorTexture(r, g, b, a or 1)
    l:SetStartPoint("BOTTOMLEFT", frame, pts[i - 1][1], pts[i - 1][2])
    l:SetEndPoint("BOTTOMLEFT", frame, pts[i][1], pts[i][2])
    l:Show()
  end
  for i = n + 1, #pool do pool[i]:Hide() end
  return n
end
UI.Polyline = polyline

---------------------------------------------------------------------------
-- reagent rows
---------------------------------------------------------------------------
local function buildRow(i)
  local row = {}
  local y = -ROWS_TOP - (i - 1) * ROW_H
  local f = CreateFrame("Frame", nil, panel)
  f:SetPoint("TOPLEFT", 0, y)
  f:SetSize(W, ROW_H)
  row.frame = f
  row.sep = tex(f, "BACKGROUND", 0.24, 0.19, 0.12, 0.8)
  row.sep:SetPoint("TOPLEFT", 14, 0); row.sep:SetPoint("TOPRIGHT", -14, 0); row.sep:SetHeight(1)
  row.icon = iconBox(f, 26)
  row.icon:SetPoint("TOPLEFT", 14, -4)
  row.name = text(f, "GameFontHighlight", "LEFT", 196)
  row.name:SetPoint("TOPLEFT", 48, -4)
  row.track = tex(f, "ARTWORK", 0.07, 0.055, 0.035, 1)
  row.track:SetPoint("TOPLEFT", 48, -22); row.track:SetSize(56, 5)
  row.fill = tex(f, "OVERLAY", 0.24, 0.81, 0.42, 1)
  row.fill:SetPoint("TOPLEFT", row.track, "TOPLEFT"); row.fill:SetSize(56, 5)
  row.have = text(f, "GameFontDisableSmall", "LEFT", 140)
  row.have:SetPoint("TOPLEFT", 110, -19)
  row.spark = CreateFrame("Frame", nil, f)
  row.spark:SetPoint("TOPLEFT", 256, -6); row.spark:SetSize(70, 22)
  row.sparkLines = {}
  row.sparkFlat = tex(row.spark, "ARTWORK", 0.42, 0.36, 0.26, 1)
  row.sparkFlat:SetPoint("LEFT", 0, 0); row.sparkFlat:SetSize(70, 1)
  local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  eb:SetSize(76, 16)
  eb:SetPoint("TOPRIGHT", -14, -3)
  UI.SkinWidget("edit", eb)
  eb:SetAutoFocus(false)
  eb:SetFontObject("GameFontHighlight")
  eb:SetJustifyH("RIGHT")
  eb:SetScript("OnEnterPressed", function(self)
    local copper = C.ParseMoney(self:GetText())
    if row.itemID then ns.Prices.SetOverride(row.itemID, copper) end
    self:ClearFocus()
  end)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); UI.Refresh() end)
  hint(eb, "Type a price and press Enter", "e.g. 1.5 (gold), 30s, 1g 20s. Clear it to go back to Auctionator.")
  row.price = eb
  row.change = text(f, "GameFontDisableSmall", "RIGHT", 90)
  row.change:SetPoint("TOPRIGHT", -14, -21)
  return row
end

local function drawSpark(row, itemID, isVendor)
  for _, l in ipairs(row.sparkLines) do l:Hide() end
  row.sparkFlat:Show()
  if isVendor or not (ns.Trends and ns.Trends.CandlesForItem) then return nil end
  local ok, cs = pcall(ns.Trends.CandlesForItem, itemID, 7)
  if not ok or not cs or #cs < 2 then return nil end
  local lo, hi = math.huge, -math.huge
  for _, c in ipairs(cs) do lo = math.min(lo, c.l); hi = math.max(hi, c.l) end
  if hi == lo then hi = lo + 1 end
  local first, last = cs[1].day, cs[#cs].day
  local pts = {}
  for _, c in ipairs(cs) do
    table.insert(pts, { (c.day - first) / math.max(1, last - first) * 70, 2 + (c.l - lo) / (hi - lo) * 18 })
  end
  local lows = {}
  for _, c in ipairs(cs) do table.insert(lows, c.l) end
  local change = ns.Trends.Change(lows) or 0
  local up = change >= 0
  if polyline(row.spark, row.sparkLines, pts, up and 0.43 or 0.94, up and 0.92 or 0.48, up and 0.58 or 0.42, 1, 1.5) > 0 then
    row.sparkFlat:Hide()
  end
  return change
end

---------------------------------------------------------------------------
-- the panel
---------------------------------------------------------------------------
local function create()
  panel = CreateFrame("Frame", "TradewisePanel", UIParent, "BackdropTemplate")
  panel:SetSize(W, 480)
  panel:SetFrameStrata("HIGH")
  panel:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  panel:SetBackdropColor(0.095, 0.074, 0.05, 0.97)
  panel:SetBackdropBorderColor(TRIM[1], TRIM[2], TRIM[3], 1)
  panel:SetMovable(true)
  if panel.SetClampedToScreen then panel:SetClampedToScreen(true) end
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", function(self)
    self.dragFromProf = UI.ProfDocked()
    self.undocked = true; self:StartMoving()
  end)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if self.dragFromProf then
      -- moved while beside the profession window: remember where, relative to it, and stay docked
      local pf = ns.ProfFrame() or ProfessionsFrame
      local k = pf:GetEffectiveScale() / self:GetEffectiveScale()
      ns.db.profOffset = { x = self:GetLeft() - pf:GetRight() * k - UI.ListOffset(), y = self:GetTop() - pf:GetTop() * k }
      self.undocked = false
      UI.Place()
      return
    end
    local p, _, rp, x, y = self:GetPoint()
    ns.db.point = { p, rp, x, y }
  end)
  panel:SetScript("OnHide", function()
    if ns.Chart then ns.Chart.Hide() end
    if ns.Best then ns.Best.Hide() end
    UI.SyncProfTab()
    if panel.hostHide then panel.hostHide = nil; return end
    -- You closed it (X, Escape, minimap). If the window it opens with is still open a
    -- moment later, don't open with that window next time. (Escape closes both at once,
    -- so that doesn't count.)
    local function check()
      if panel:IsShown() then return end
      UI.RememberOpen(false)
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.1, check) else check() end
  end)
  panel:Hide()
  tinsert(UISpecialFrames, "TradewisePanel") -- Escape closes it
  UI.panel = panel
  if panel.SetScale then panel:SetScale(math.max(0.5, math.min(1.5, (ns.db.uiScale or 100) / 100))) end

  -- header band
  local band = tex(panel, "BACKGROUND", 1, 1, 1, 1)
  band:SetPoint("TOPLEFT", 3, -3); band:SetPoint("TOPRIGHT", -3, -3); band:SetHeight(62)
  band:SetColorTexture(0.2, 0.155, 0.1, 1)
  gradient(band, { 0.23, 0.18, 0.11, 1 }, { 0.15, 0.115, 0.075, 1 })
  local bandLine = tex(panel, "BORDER", 0.35, 0.27, 0.16, 1)
  bandLine:SetPoint("TOPLEFT", 3, -65); bandLine:SetPoint("TOPRIGHT", -3, -65); bandLine:SetHeight(1)
  UI.SkinFrame(panel, band)
  if UI.Theme().flat then bandLine:SetColorTexture(0, 0, 0, 1) end

  panel.icon = iconBox(panel, 44)
  panel.icon:SetPoint("TOPLEFT", 14, -12)
  panel.icon:SetItem("Interface\\Icons\\INV_Fabric_Silk_02")
  panel.recipe = text(panel, "GameFontNormalLarge", "LEFT", 320)
  panel.recipe:SetPoint("TOPLEFT", 68, -16)
  panel.sub = text(panel, "GameFontDisableSmall", "LEFT", 320)
  panel.sub:SetPoint("TOPLEFT", 68, -39)

  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  panel.closeBtn = close
  close:SetPoint("TOPRIGHT", -2, -2)
  UI.SkinWidget("close", close)

  -- Recipe search: type part of a name, pick from the list.
  local MAX_RESULTS = 12
  local search = CreateFrame("EditBox", "TradewiseSearch", panel, "SearchBoxTemplate")
  search:SetSize(W - 36 - 92, 20)
  search:SetPoint("TOPLEFT", 20, -73)
  search:SetAutoFocus(false)
  if type(search.Instructions) == "table" then search.Instructions:SetText("Search your recipes") end
  UI.SkinWidget("edit", search)
  panel.search = search

  local drop = CreateFrame("Frame", nil, panel, "BackdropTemplate")
  drop:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -6, -2)
  drop:SetSize(W - 28, 20)
  drop:SetFrameStrata("DIALOG")
  drop:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  drop:SetBackdropColor(0.06, 0.045, 0.03, 0.98)
  drop:SetBackdropBorderColor(TRIM[1], TRIM[2], TRIM[3], 1)
  UI.SkinFrame(drop)
  drop:Hide()
  panel.drop = drop
  drop.buttons = {}
  for i = 1, MAX_RESULTS + 1 do
    local b = CreateFrame("Button", nil, drop)
    b:SetSize(W - 40, 18)
    b:SetPoint("TOPLEFT", 6, -5 - (i - 1) * 18)
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    b.left = text(b, "GameFontHighlightSmall", "LEFT", 220)
    b.left:SetPoint("LEFT", 2, 0)
    b.right = text(b, "GameFontHighlightSmall", "RIGHT", 176)
    b.right:SetPoint("RIGHT", -2, 0)
    b:SetScript("OnClick", function(self)
      if self.recipeID then
        drop:Hide()
        search:SetText("")
        search:ClearFocus()
        UI.ShowRecipe(self.recipeID)
      end
    end)
    drop.buttons[i] = b
  end

  panel.bestBtn = flatButton(panel, "<<  Best crafts", 86, function() if ns.Best then ns.Best.Toggle() end end, 22)
  panel.bestBtn:SetPoint("TOPRIGHT", -14, -71)
  hint(panel.bestBtn, "Best crafts list",
    "Unfolds the window's left half: every recipe this character knows, ranked by what it earns, plus your queue and leveling. Click a recipe there to open it here. Click again to fold it away; the window remembers this beside the profession window, at the auction house and on its own.")

  local function fill()
    local results = ns.Recipes.Search(search:GetText())
    local shown = 0
    for i, b in ipairs(drop.buttons) do
      local r = results[i]
      if i <= MAX_RESULTS and r then
        b.recipeID = r.recipeID
        b.left:SetText(r.canMake > 0 and r.name or color(DIM, r.name))
        if r.isEnchant then
          b.right:SetText(color(DIM, "enchant"))
        elseif r.canMake > 0 and r.diff then
          b.right:SetText(color(r.certain and (r.diff >= 0 and WIN or LOSE) or WARN, (r.certain and "" or "? ") .. (r.diff >= 0 and "+" or "") .. money(r.diff)) .. color(DIM, " x" .. r.canMake))
        elseif r.canMake > 0 then
          b.right:SetText(color(DIM, "x" .. r.canMake))
        else
          b.right:SetText(color(DIM, "no mats"))
        end
        b:Show(); shown = i
      elseif i == shown + 1 and #results == 0 then
        b.recipeID = nil
        local n = 0
        for _ in pairs(ns.db.recipes) do n = n + 1 end
        b.left:SetText(color(DIM, n == 0 and "Open a profession window once to learn your recipes" or "No recipe matches"))
        b.right:SetText("")
        b:Show(); shown = i
      elseif i == MAX_RESULTS + 1 and #results > MAX_RESULTS then
        b.recipeID = nil
        b.left:SetText(color(DIM, ("+%d more: keep typing"):format(#results - MAX_RESULTS)))
        b.right:SetText("")
        b:Show(); shown = i
      else
        b:Hide()
      end
    end
    drop:SetHeight(10 + shown * 18)
    drop:SetShown(shown > 0)
  end
  search:HookScript("OnTextChanged", function(self) if self:HasFocus() then fill() end end)
  search:HookScript("OnEditFocusGained", fill)
  search:HookScript("OnEditFocusLost", function() C_Timer.After(0.2, function()
    if not search:HasFocus() then drop:Hide() end end) end)
  search:HookScript("OnEnterPressed", function(self)
    local first = drop.buttons[1]
    if drop:IsShown() and first.recipeID then first:Click() else self:ClearFocus() end
  end)
  search:HookScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); drop:Hide() end)

  -- settings, as switches that show both choices: AH cut, bank; then the craft count
  panel.cutBtn = UI.Switch(panel, {
    { "Capital 5%", 70, 0.05, "Auction house cut", "Your capital's auction house takes 5%." },
    { "Goblin 15%", 72, 0.15, "Auction house cut", "The goblin auction houses take 15%." },
  }, function() return (ns.db.cut or 0.05) >= 0.1 and 0.15 or 0.05 end,
  function(v) ns.db.cut = v; ns.Fire("REFRESH") end)
  panel.cutBtn:SetPoint("TOPLEFT", 14, -103)
  panel.bankBtn = UI.Switch(panel, {
    { "Bags", 44, false, "Count your bags only", "Mats in your bank don't count as mats you have." },
    { "Bags + Bank", 80, true, "Count your bank too", "Your bank's contents are saved each time you visit it, so banked mats count from anywhere." },
  }, function() return ns.db.includeBank and true or false end,
  function(v) ns.db.includeBank = v; state.crafts = nil; ns.Fire("REFRESH") end)
  panel.bankBtn:SetPoint("TOPLEFT", panel.cutBtn, "TOPRIGHT", 6, 0)

  panel.plus = flatButton(panel, "+", 22, function() state.crafts = (state.crafts or 0) + 1; UI.Refresh() end, 20)
  panel.plus:SetPoint("TOPRIGHT", -14, -103)
  panel.count = text(panel, "GameFontNormalLarge", "CENTER", 36)
  panel.count:SetPoint("RIGHT", panel.plus, "LEFT", -2, 0)
  panel.minus = flatButton(panel, "-", 22, function() state.crafts = math.max(0, (state.crafts or 0) - 1); UI.Refresh() end, 20)
  panel.minus:SetPoint("RIGHT", panel.count, "LEFT", -2, 0)
  panel.crafts = text(panel, "GameFontDisableSmall", "RIGHT", 40)
  panel.crafts:SetPoint("RIGHT", panel.minus, "LEFT", -6, 0)
  panel.crafts:SetText("crafts")
  panel.maxText = text(panel, "GameFontDisableSmall", "RIGHT", W - 28)
  panel.maxText:SetPoint("TOPRIGHT", -14, -128)

  -- verdict box
  local v = CreateFrame("Frame", nil, panel)
  v:SetPoint("TOPLEFT", 14, -144); v:SetSize(W - 28, 56)
  v.bg = tex(v, "BACKGROUND", 0.24, 0.81, 0.42, 0.12)
  v.bg:SetAllPoints()
  outline(v, 0.24, 0.81, 0.42, 0.45)
  panel.verdictBox = v
  panel.verdict = text(v, "GameFontNormalHuge", "LEFT", 220)
  panel.verdict:SetPoint("TOPLEFT", 12, -9)
  panel.verdictSub = text(v, "GameFontHighlightSmall", "LEFT", 240)
  panel.verdictSub:SetPoint("TOPLEFT", 12, -35)
  panel.verdictValue = text(v, "GameFontNormalLarge", "RIGHT", 170)
  panel.verdictValue:SetPoint("TOPRIGHT", -12, -11)
  panel.verdictValueSub = text(v, "GameFontHighlightSmall", "RIGHT", 170)
  panel.verdictValueSub:SetPoint("TOPRIGHT", -12, -35)

  -- comparison bars
  panel.bars = {}
  local BAR_X, BAR_W = 140, W - 140 - 104
  for i, spec in ipairs({ { "Sell the mats", { 0.49, 0.42, 0.27 }, { 0.70, 0.60, 0.38 } },
    { "Craft and sell", { 0.18, 0.54, 0.32 }, { 0.43, 0.92, 0.58 } },
    { "Craft, disenchant", { 0.36, 0.23, 0.54 }, { 0.64, 0.21, 0.93 } } }) do
    local y = -210 - (i - 1) * 20
    local bar = {}
    bar.label = text(panel, "GameFontHighlightSmall", "LEFT", 120)
    bar.label:SetPoint("TOPLEFT", 16, y)
    bar.label:SetText(color("cbbf9f", spec[1]))
    bar.track = tex(panel, "ARTWORK", 0.07, 0.055, 0.035, 1)
    bar.track:SetPoint("TOPLEFT", BAR_X, y + 1); bar.track:SetSize(BAR_W, 11)
    bar.fill = tex(panel, "OVERLAY", 1, 1, 1, 1)
    bar.fill:SetPoint("TOPLEFT", bar.track, "TOPLEFT"); bar.fill:SetSize(BAR_W, 11)
    bar.fill:SetColorTexture(spec[3][1], spec[3][2], spec[3][3], 1)
    gradient(bar.fill, spec[3], spec[2])
    bar.value = text(panel, "GameFontHighlight", "RIGHT", 96)
    bar.value:SetPoint("TOPRIGHT", -14, y + 1)
    bar.width = BAR_W
    panel.bars[i] = bar
  end

  -- reagent section
  panel.section = text(panel, "GameFontNormalSmall", "LEFT", 200)
  panel.section:SetPoint("TOPLEFT", 16, -276)
  panel.section:SetTextColor(SECTION[1], SECTION[2], SECTION[3])
  panel.sectionRight = text(panel, "GameFontNormalSmall", "RIGHT", 200)
  panel.sectionRight:SetPoint("TOPRIGHT", -16, -276)
  panel.sectionRight:SetTextColor(SECTION[1], SECTION[2], SECTION[3])
  panel.sectionRight:SetText("7 DAYS          PRICE EACH")
  for i = 1, MAX_ROWS do rows[i] = buildRow(i) end

  panel.foot = text(panel, "GameFontDisableSmall", "LEFT", W - 30)
  panel.foot:SetWordWrap(true)

  -- footer
  local footBg = tex(panel, "BACKGROUND", 0.075, 0.058, 0.04, 1)
  footBg:SetPoint("BOTTOMLEFT", 3, 3); footBg:SetPoint("BOTTOMRIGHT", -3, 3); footBg:SetHeight(40)
  local footLine = tex(panel, "BORDER", 0.35, 0.27, 0.16, 1)
  footLine:SetPoint("BOTTOMLEFT", 3, 43); footLine:SetPoint("BOTTOMRIGHT", -3, 43); footLine:SetHeight(1)
  if UI.Theme().flat then footBg:SetColorTexture(0.08, 0.08, 0.08, 1); footLine:SetColorTexture(0, 0, 0, 1) end
  panel.shopBtn = flatButton(panel, "Shopping list", 104, function()
    if state.recipeID then ns.Bridge.MakeShoppingList(state.recipeID, math.max(1, state.crafts or 1)) end
  end)
  panel.shopBtn:SetPoint("BOTTOMLEFT", 14, 12)
  panel.scanBtn = flatButton(panel, "Check prices", 104, function()
    if state.recipeID then ns.Bridge.CheckPrices(state.recipeID) end
  end)
  panel.scanBtn:SetPoint("LEFT", panel.shopBtn, "RIGHT", 6, 0)
  hint(panel.shopBtn, "Auctionator shopping list",
    "Puts the mats you're missing for the crafts shown above into a shopping list called \"Tradewise\". Use + to plan more crafts than you have mats for.")
  hint(panel.scanBtn, "Check prices in Auctionator",
    "With the auction house open, searches just this recipe's reagents and product so their prices are up to date.")
  panel.chartBtn = flatButton(panel, "Chart  >>", 70, function() if ns.Chart then ns.Chart.Toggle() end end, 22, "link")
  panel.chartBtn:SetPoint("BOTTOMRIGHT", -14, 12)
  -- the one main action: gold, with the number of crafts it queues
  panel.queueBtn = flatButton(panel, "Queue", 84, function()
    if not (state.recipeID and ns.Queue) then return end
    local n = math.max(1, state.crafts or 1)
    ns.Queue.Add(state.recipeID, n)
    ns.Print(("queued %d. Open Best crafts > Queue to shop for and craft your queue."):format(n))
  end, 22, "primary")
  panel.queueBtn:SetPoint("RIGHT", panel.chartBtn, "LEFT", -6, 0)
  hint(panel.queueBtn, "Add to the craft queue", "Queues the number of crafts shown above. Best crafts > Queue gives one shopping list for everything queued and crafts it step by step.")
  hint(panel.chartBtn, "Price chart", "Shows the price history of this item and its reagents in place of the verdict. \"<< Verdict\" comes back.")

  -- help: hover for a quick guide, click for the start page
  local help = CreateFrame("Button", nil, panel)
  help:SetSize(22, 22)
  help:SetPoint("RIGHT", close, "LEFT", -2, 0)
  help.bg = tex(help, "BACKGROUND", 0.29, 0.22, 0.09, 1)
  help.bg:SetAllPoints()
  outline(help, TRIM[1], TRIM[2], TRIM[3], 1)
  help.text = text(help, "GameFontNormal", "CENTER", 22)
  help.text:SetPoint("CENTER", 0, 0)
  help.text:SetText("?")
  help:SetScript("OnClick", function()
    state.home = not (state.home or not state.recipeID)
    if not state.recipeID then state.home = true end
    UI.Refresh()
  end)
  help:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Tradewise: quick guide")
    local function l(a, b) GameTooltip:AddDoubleLine(a, b, 1, 0.82, 0, 1, 1, 1) end
    l("Verdict box", "craft it, or sell the mats, and by how much")
    l("Bars", "selling the mats vs crafting (and disenchanting)")
    l("- 15 +", "how many crafts to compare")
    l("Price boxes", "click to type your own price")
    l("Best crafts", "every recipe ranked, the queue, leveling")
    l("Queue", "add the crafts shown to your craft queue")
    l("Chart >>", "price history and the crafting margin")
    GameTooltip:AddLine("Click ? for the start page. Esc closes the panel.", 0.65, 0.62, 0.53, true)
    GameTooltip:Show()
  end)
  help:SetScript("OnLeave", function() GameTooltip:Hide() end)
  panel.help = help
  if UI.Theme().flat then help.bg:SetColorTexture(0.1, 0.1, 0.1, 1); help:SetOutlineColor(0, 0, 0, 1) end

  -- compact: one line per reagent, the verdict in the line under the title
  local cbtn = CreateFrame("Button", nil, panel)
  cbtn:SetSize(22, 22)
  cbtn:SetPoint("RIGHT", help, "LEFT", -4, 0)
  cbtn.bg = tex(cbtn, "BACKGROUND", 0.29, 0.22, 0.09, 1)
  cbtn.bg:SetAllPoints()
  outline(cbtn, TRIM[1], TRIM[2], TRIM[3], 1)
  cbtn.text = text(cbtn, "GameFontNormal", "CENTER", 22)
  cbtn.text:SetPoint("CENTER", 0, 1)
  cbtn:SetScript("OnClick", function()
    ns.db.compact = not ns.db.compact
    UI.Refresh()
  end)
  hint(cbtn, "Compact panel", "Switches between the full panel and a compact one: the verdict goes in the line under the title, and each reagent takes one line. The bars, sparklines and notes are left out.")
  panel.compactBtn = cbtn
  if UI.Theme().flat then cbtn.bg:SetColorTexture(0.1, 0.1, 0.1, 1); cbtn:SetOutlineColor(0, 0, 0, 1) end

  -- start page, shown when no recipe is picked (or from ?)
  local home = CreateFrame("Frame", nil, panel)
  home:SetPoint("TOPLEFT", 14, -102)
  home:SetSize(W - 28, 300)
  home:Hide()
  panel.home = home
  home.title = text(home, "GameFontNormalSmall", "LEFT", W - 28)
  home.title:SetPoint("TOPLEFT", 2, 0)
  home.title:SetTextColor(SECTION[1], SECTION[2], SECTION[3])
  home.title:SetText("GETTING STARTED")
  home.done = text(home, "GameFontDisableSmall", "RIGHT", 160)
  home.done:SetPoint("TOPRIGHT", -2, 0)
  home.steps = {}
  for i = 1, 3 do
    local st = CreateFrame("Frame", nil, home)
    st:SetSize(W - 28, 46)
    st:SetPoint("TOPLEFT", 0, -18 - (i - 1) * 50)
    st.bg = tex(st, "BACKGROUND", 0.12, 0.095, 0.065, 1)
    st.bg:SetAllPoints()
    outline(st, 0.3, 0.24, 0.14, 1)
    st.mark = st:CreateTexture(nil, "ARTWORK")
    st.mark:SetSize(18, 18); st.mark:SetPoint("LEFT", 10, 0)
    st.head = text(st, "GameFontHighlight", "LEFT", W - 80)
    st.head:SetPoint("TOPLEFT", 36, -7)
    st.body = text(st, "GameFontDisableSmall", "LEFT", W - 80)
    st.body:SetPoint("TOPLEFT", 36, -25)
    -- a one-click fix, when there is one (e.g. search the items with no price)
    st.action = flatButton(st, "", 92, function(self) if self.run then self.run() end end, 20)
    st.action:SetPoint("RIGHT", -8, 0)
    st.action:Hide()
    home.steps[i] = st
  end
  home.actions = text(home, "GameFontNormalSmall", "LEFT", W - 28)
  home.actions:SetPoint("TOPLEFT", 2, -176)
  home.actions:SetTextColor(SECTION[1], SECTION[2], SECTION[3])
  home.actions:SetText("WHAT DO YOU WANT TO DO?")
  home.buttons = {}
  local actions = {
    { "Find my best crafts", "bags", "Every recipe you know, ranked by what it earns with the mats you have, or if you buy them." },
    { "Plan a crafting session", "queue", "Queue crafts or keep items stocked, then get one shopping list and craft step by step." },
    { "Level a profession cheaply", "level", "The cheapest recipes for your next skill points." },
  }
  for i, a in ipairs(actions) do
    local b = flatButton(home, a[1], W - 28, function()
      if ns.Best then ns.Best.SetMode(a[2]); ns.Best.Toggle(true) end
    end, 26, i == 1 and "primary" or "quiet")
    b:SetPoint("TOPLEFT", 0, -194 - (i - 1) * 30)
    hint(b, a[1], a[3])
    home.buttons[i] = b
  end
  home.back = flatButton(home, "", W - 28, function() state.home = false; UI.Refresh() end, 22)
  home.back:SetPoint("TOPLEFT", 0, -290)
  home.tip = text(home, "GameFontDisableSmall", "LEFT", W - 28)
  home.tip:SetWordWrap(true)
  home.tip:SetPoint("TOPLEFT", 2, -292)
  panel.homeVersion = text(panel, "GameFontDisableSmall", "LEFT", W - 40)
  panel.homeVersion:SetPoint("BOTTOMLEFT", 16, 18)
  panel.homeVersion:Hide()
end

-- Hide the recipe view's parts while the start page shows, and the other way round.
function UI.ShowHome(on)
  if not panel then return end
  panel.home:SetShown(on)
  panel.homeVersion:SetShown(on)
  for _, w in ipairs({ panel.cutBtn, panel.bankBtn, panel.plus, panel.minus, panel.count, panel.crafts, panel.maxText,
    panel.verdictBox, panel.section, panel.sectionRight, panel.shopBtn, panel.scanBtn, panel.chartBtn, panel.queueBtn }) do
    w:SetShown(not on)
  end
  for _, bar in ipairs(panel.bars) do
    for _, k in ipairs({ "label", "track", "fill", "value" }) do bar[k]:SetShown(not on) end
  end
  if on and ns.Chart then ns.Chart.Hide() end
end

local READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
local WAITING = "Interface\\RaidFrame\\ReadyCheck-Waiting"
local NOTREADY = "Interface\\RaidFrame\\ReadyCheck-NotReady"

-- "Thick Leather", "Thick Leather and Silk Cloth", "Thick Leather, Silk Cloth and 3 more"
local function nameList(ids)
  local names = {}
  for i = 1, math.min(2, #ids) do names[i] = (itemInfo(ids[i])) end
  if #ids <= 2 then return table.concat(names, " and ") end
  return table.concat(names, ", ") .. (" and %d more"):format(#ids - 2)
end

-- Live status for the three setup steps: { icon, head, body, state, action }.
-- state: "done", "todo" (needs a look), "blocked" (can't work yet) or "optional".
-- action (or nil): { label, run } for a one-click fix.
function UI.HomeStatus()
  local out = {}
  -- 1. prices
  local items, priced, total, missing = {}, 0, 0, {}
  for _, r in pairs(ns.db.recipes) do
    if r.outItemID and not r.isEnchant then items[r.outItemID] = true end
    for _, rg in ipairs(r.reagents) do if not ns.Prices.IsVendorItem(rg.itemID) then items[rg.itemID] = true end end
  end
  for id in pairs(items) do
    total = total + 1
    if ns.Prices.Get(id) then priced = priced + 1 else table.insert(missing, id) end
  end
  table.sort(missing, function(a, b) return (itemInfo(a)) < (itemInfo(b)) end)
  if not ns.Prices.HasAuctionator() then
    out[1] = { NOTREADY, "Install Auctionator for prices", "Without it, click any price box in a recipe and type a price in.", "blocked" }
  elseif total == 0 then
    out[1] = { WAITING, "Prices: Auctionator is ready", "Open the auction house and run a full scan from Auctionator's tab.", "todo" }
  elseif priced < total then
    local ahOpen = ns.Bridge and ns.Bridge.IsAuctionHouseOpen() or false
    out[1] = { WAITING, ("Prices for %d of %d items"):format(priced, total),
      "No price: " .. color(WARN, nameList(missing)) .. (ahOpen and "" or color(DIM, ". Search at the auction house.")), "todo",
      ahOpen and { #missing == 1 and "Search it" or "Search them", function() ns.Bridge.SearchItems(missing, "Search") end } or nil }
  else
    out[1] = { READY, ("Prices for all %d items"):format(total), "Scan again every day or two to keep them fresh.", "done" }
  end
  -- 2. recipes
  local known = ns.Recipes.KnownHere and ns.Recipes.KnownHere()
  local n, profs, seen = 0, {}, {}
  for id, r in pairs(ns.db.recipes) do
    if not known or known[id] then
      n = n + 1
      if r.profession and not seen[r.profession] then seen[r.profession] = true; table.insert(profs, r.profession) end
    end
  end
  table.sort(profs)
  if n == 0 or not known then
    out[2] = { WAITING, "Open each of your profession windows once", "That's how Tradewise learns this character's recipes.", "todo" }
  else
    out[2] = { READY, ("%d recipes learned in %d profession%s"):format(n, #profs, #profs == 1 and "" or "s"),
      #profs > 0 and table.concat(profs, ", ") or "Open a profession again after learning new recipes.", "done" }
  end
  -- 3. bank
  local age = ns.Inventory.BankAge()
  if not ns.db.includeBank then
    out[3] = { READY, "Counting your bags only", "Turn on Bags + Bank in a recipe to count bank mats too.", "done" }
  elseif age then
    out[3] = { READY, "Bank mats count too", "Your bank was saved " .. age .. ". It updates each visit.", "done" }
  else
    out[3] = { WAITING, "Visit your bank once " .. color(DIM, "(optional)"), "Then mats in the bank count as mats you have.", "optional" }
  end
  return out
end

-- Row colours by state: background, outline.
local STEP_LOOK = {
  done = { { 0.24, 0.81, 0.42, 0.09 }, { 0.24, 0.81, 0.42, 0.45 } },
  todo = { { 0.94, 0.64, 0.23, 0.1 }, { 0.94, 0.64, 0.23, 0.5 } },
  blocked = { { 0.94, 0.35, 0.31, 0.1 }, { 0.94, 0.35, 0.31, 0.5 } },
  optional = { { 0.12, 0.095, 0.065, 1 }, { 0.3, 0.24, 0.14, 1 } },
}

function UI.FillHome()
  local home = panel.home
  local done, all = 0, 0
  for i, st in ipairs(UI.HomeStatus()) do
    local row = home.steps[i]
    local look = STEP_LOOK[st[4]] or STEP_LOOK.optional
    row.mark:SetTexture(st[1])
    if row.mark.SetDesaturated then row.mark:SetDesaturated(st[4] == "optional") end
    row.bg:SetColorTexture(unpack(look[1]))
    row:SetOutlineColor(unpack(look[2]))
    row.head:SetText(st[2])
    row.body:SetText(st[3])
    local a = st[5]
    row.action.run = a and a[2] or nil
    if a then row.action:SetText(a[1]) end
    row.action:SetShown(a ~= nil)
    row.head:SetWidth(a and W - 180 or W - 80); row.body:SetWidth(a and W - 180 or W - 80)
    all = all + 1
    if st[4] == "done" then done = done + 1 end
  end
  home.done:SetText(("%d of %d done"):format(done, all))
  local r = state.recipeID and ns.Recipes.Get(state.recipeID)
  if r then
    local name = (r.outItemID and C_Item.GetItemInfo(r.outItemID)) or r.name or "recipe"
    home.back:SetText("Back to " .. name)
    home.back:Show(); home.tip:Hide()
  else
    home.back:Hide(); home.tip:Show()
    home.tip:SetText("Or click any recipe in your profession window to see whether it's worth crafting.")
  end
  panel.homeVersion:SetText(color(DIM, "v" .. ns.Version() .. "   ·   /tw options for settings   ·   hover ? for a quick guide"))
end

-- How far anything shown on the profession window (side tabs and the like)
-- sticks out past its right edge, in the panel's units.
function UI.ProfOverhang()
  local pf = ns.ProfFrame()
  if not (pf and pf.GetRight and pf:GetRight()) then return 0 end
  local ps = panel and panel:GetEffectiveScale() or 1
  local edge = pf:GetRight() * pf:GetEffectiveScale()
  local most = 0
  local function scan(f, depth)
    if depth > 3 or not f.GetChildren then return end
    for _, c in ipairs({ f:GetChildren() }) do
      if c ~= panel and c.IsShown and c:IsShown() and c.GetRight and c:GetRight() and c:GetLeft() then
        local sc = c:GetEffectiveScale()
        local right, left = c:GetRight() * sc, c:GetLeft() * sc
        -- only small things hanging off the right edge, not whole windows docked beside it
        if right > edge and right - edge < 120 * ps and right - left < 120 * ps then
          most = math.max(most, right - edge)
        end
        scan(c, depth + 1)
      end
    end
  end
  pcall(scan, pf, 1)
  return most / ps
end

---------------------------------------------------------------------------
-- A tab on the profession window's right edge that shows or hides the panel,
-- under any side tabs already there (from the game or other addons).
---------------------------------------------------------------------------
-- Place the tab again once the window's own side tabs have settled: the game lays them
-- out when the window shows and again when it refreshes them, and ElvUI then moves them
-- into its own column, sometimes after the window is already open. Placed before that,
-- our tab ended up under one of them, so it only showed some of the time.
local profHooked
local function profTabLater()
  if C_Timer and C_Timer.After then
    C_Timer.After(0, function()
      UI.ProfTab()
      if UI.OpenForProf then UI.OpenForProf() end
      if UI.Redock then UI.Redock() end
    end)
  else
    UI.ProfTab()
  end
end
function UI.HookProfWindow()
  UI.HookFFProfWindow()
  local pf = ProfessionsFrame
  if profHooked or not pf then return end
  profHooked = true
  if pf.HookScript then pf:HookScript("OnShow", profTabLater) end
  if type(pf.RefreshRightTabs) == "function" and hooksecurefunc then
    hooksecurefunc(pf, "RefreshRightTabs", profTabLater)
  end
end

-- ForeverForge Training's profession window. It opens in place of Blizzard's (which it
-- keeps open but parked off screen), and its WOW UI / ForeverForge buttons swap between
-- the two without either one showing or hiding, so dock again after each of those.
-- Its recipe picks don't go through Blizzard's recipe list, so follow them here.
local ffHooked, ffRecipe
function UI.HookFFProfWindow()
  local pw = ns.FFProfessionWindow()
  if ffHooked or not pw or not hooksecurefunc then return end
  ffHooked = true
  for _, fn in ipairs({ "Show", "HideWindow", "UseBlizzard", "UseOurs" }) do
    if type(pw[fn]) == "function" then hooksecurefunc(pw, fn, profTabLater) end
  end
  if type(pw.ShowRecipe) == "function" then
    hooksecurefunc(pw, "ShowRecipe", function(self)
      -- (an alt's recipe book is read only: not this character's recipe)
      local id = type(self) == "table" and not self.view and tonumber(self.selected)
      if id and id ~= ffRecipe then
        ffRecipe = id
        UI.FollowRecipe(id)
      end
    end)
  end
end
function UI.ForgetFFRecipe() ffRecipe = nil end

function UI.ProfTab()
  local pf = ns.ProfFrame()
  if not (pf and pf.GetRight and pf.GetChildren) or ns.db.profTab == false then
    if UI.profTab then UI.profTab:Hide() end
    return
  end
  UI.HookProfWindow()
  local b = UI.profTab
  if not b then
    b = CreateFrame("CheckButton", "TradewiseProfTab", pf)
    UI.profTab = b
    b:SetSize(32, 32)
    b:SetFrameStrata(pf:GetFrameStrata() or "MEDIUM")
    local frame = b:CreateTexture(nil, "BACKGROUND")
    frame:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
    frame:SetSize(64, 64); frame:SetPoint("TOPLEFT", -3, 11)
    b:SetNormalTexture("Interface\\Icons\\INV_Fabric_Silk_02")
    local n = b:GetNormalTexture()
    if n then n:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight", "ADD")
    b:SetScript("OnClick", function(self)
      UI.Toggle()
      self:SetChecked(panel and panel:IsShown() or false)
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Tradewise")
      GameTooltip:AddLine("Show or hide the Tradewise panel.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  -- Blizzard's window or ForeverForge Training's: the tab goes on whichever is showing
  -- (on the other it would be hidden, or parked off screen with it).
  if b.host ~= pf then
    b.host = pf
    if b.SetParent then b:SetParent(pf) end
    b:SetFrameStrata(pf:GetFrameStrata() or "MEDIUM")
  end
  -- The first free spot on the window's right edge, from the top down: start where the
  -- first tab goes and step below any other addon's tab in the way. (v0.12 put it below
  -- the lowest tab instead; with Trainer Spells doing the same, the two pushed each
  -- other further down every time the window opened.)
  local edge, top, bottom = pf:GetRight(), pf:GetTop(), pf:GetBottom()
  local others = {}
  if edge and top then
    for _, c in ipairs({ pf:GetChildren() }) do
      if c ~= b and c ~= panel and c.IsShown and c:IsShown() and c.GetRight and c:GetRight() and c:GetLeft() and c:GetBottom() and c:GetTop() then
        local r, l = c:GetRight(), c:GetLeft()
        if r > edge + 4 and r - edge < 120 and r - l < 120 and l >= edge - 30 then
          table.insert(others, { t = c:GetTop(), b = c:GetBottom(), l = l })
        end
      end
    end
  end
  local y, x = -48, 0 -- offset of our top from the window's top
  for _ = 1, 12 do
    local moved
    for _, o in ipairs(others) do
      local ourTop, ourBottom = top + y, top + y - 32
      if o.b < ourTop and o.t > ourBottom then -- overlaps our spot
        y, x, moved = o.b - top - 17, math.max(0, o.l - edge), true
      end
    end
    if not moved then break end
  end
  if bottom and top + y - 32 < bottom then y = -48 end -- never hang below the window
  -- above the window's own side tabs, so it can't end up hidden behind one
  local level = pf.GetFrameLevel and pf:GetFrameLevel()
  if level then b:SetFrameLevel(level + 10) end
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", pf, "TOPRIGHT", x, y)
  b:SetChecked(panel and panel:IsShown() or false)
  b:Show()
end

function UI.SyncProfTab()
  if UI.profTab then UI.profTab:SetChecked(panel and panel:IsShown() or false) end
end

function UI.ProfDocked()
  local pf = ns.ProfFrame()
  return pf and pf:IsShown() and not panel.undocked and true or false
end

---------------------------------------------------------------------------
-- One window: the panel is its right half (and its anchor), the Best crafts list
-- its left half when unfolded, and the chart lies over the panel when it's showing.
---------------------------------------------------------------------------
-- How far the list sticks out past the panel's left edge (0 when folded).
function UI.ListOffset()
  if not (ns.Best and ns.Best.IsShown()) then return 0 end
  return ns.Best.WIDTH - ns.Best.Overlap()
end

-- The panel's own content height; the window is at least as tall as whichever
-- half needs more room, so both halves end together.
local contentH = 480
local placedList
function UI.SetContentHeight(h) contentH = h; UI.Layout() end
function UI.Layout()
  if not panel then return end
  local list = ns.Best and ns.Best.IsShown() or false
  local chart = ns.Chart and ns.Chart.IsShown() or false
  local h = contentH
  if list then h = math.max(h, ns.Best.MinHeight()) end
  if chart then h = math.max(h, ns.Chart.Height()) end
  panel:SetHeight(h)
  -- keep the whole window on screen, not just the panel
  if panel.SetClampRectInsets then
    panel:SetClampRectInsets(-UI.ListOffset(), chart and (ns.Chart.WIDTH - W) or 0, 0, 0)
  end
  if panel.bestBtn then panel.bestBtn:SetText(list and "Hide list" or "<<  Best crafts") end
  -- With the chart over the panel, the panel's own corner buttons sit in the middle of
  -- the chart's header: hide them, so the window has one X (the chart's), not two.
  for _, b in ipairs({ panel.closeBtn, panel.help, panel.compactBtn }) do if b then b:SetShown(not chart) end end
  -- docked beside a window, the list unfolds to the right of it, so move over
  if placedList ~= list then placedList = list; if UI.Place then UI.Place() end end
end

local function place()
  local pf = ns.ProfFrame()
  local listX = UI.ListOffset()
  if pf and pf:IsShown() and not panel.undocked then
    panel:ClearAllPoints()
    local o = ns.db.profOffset
    local x0 = 4 + math.ceil(UI.ProfOverhang())
    if o then
      -- a spot you dragged it to, but never over the profession window itself
      panel:SetPoint("TOPLEFT", pf, "TOPRIGHT", math.max(o.x or 0, x0) + listX, o.y or 0)
    else
      panel:SetPoint("TOPLEFT", pf, "TOPRIGHT", x0 + listX, 0)
    end
  elseif ns.Bridge and ns.Bridge.IsAuctionHouseOpen() and not panel.undocked then
    local ah = AuctionHouseFrame or AuctionFrame
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", ah, "TOPRIGHT", 4 + listX, 0)
  elseif ns.db.point and not panel:GetPoint() then
    local p = ns.db.point
    panel:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  elseif not panel:GetPoint() then
    panel:SetPoint("CENTER")
  end
end
UI.Place = place

local function setVerdictColor(r, g, b)
  panel.verdictBox.bg:SetColorTexture(r, g, b, 0.13)
  panel.verdictBox:SetOutlineColor(r, g, b, 0.5)
end

local function setBar(i, value, maxValue)
  local bar = panel.bars[i]
  local show = value ~= nil
  bar.label:SetShown(show); bar.track:SetShown(show); bar.value:SetShown(show)
  bar.fill:SetShown(show and value > 0 and maxValue > 0)
  if not show then return end
  bar.value:SetText(money(value))
  if value > 0 and maxValue > 0 then bar.fill:SetWidth(math.max(2, bar.width * math.min(1, value / maxValue))) end
end

local HOME_H = 452
function UI.IsCompact() return ns.db and ns.db.compact and true or false end

-- Puts the reagent rows and their header where the full or compact panel has them.
local function placeRows()
  local c = UI.IsCompact()
  ROW_H, ROWS_TOP = c and 22 or 34, c and 156 or 292
  panel.section:ClearAllPoints(); panel.section:SetPoint("TOPLEFT", 16, c and -140 or -276)
  panel.sectionRight:ClearAllPoints(); panel.sectionRight:SetPoint("TOPRIGHT", -16, c and -140 or -276)
  panel.sectionRight:SetText(c and "PRICE EACH" or "7 DAYS          PRICE EACH")
  for i, row in ipairs(rows) do
    local f = row.frame
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", 0, -ROWS_TOP - (i - 1) * ROW_H); f:SetHeight(ROW_H)
    local size = c and 18 or 26
    row.icon:SetSize(size, size)
    row.icon:ClearAllPoints(); row.icon:SetPoint("TOPLEFT", 14, c and -2 or -4)
    row.name:ClearAllPoints(); row.name:SetPoint("TOPLEFT", c and 40 or 48, c and -5 or -4)
    row.name:SetWidth(c and 150 or 196)
    row.have:ClearAllPoints(); row.have:SetPoint("TOPLEFT", c and 196 or 110, c and -6 or -19)
    row.price:ClearAllPoints(); row.price:SetPoint("TOPRIGHT", -14, c and -3 or -3)
    row.track:SetShown(not c); row.fill:SetShown(not c); row.spark:SetShown(not c); row.change:SetShown(not c)
  end
  panel.compactBtn.text:SetText(c and "+" or "-")
end

-- Compact panel: no verdict box, bars or notes; the verdict goes under the title.
local function compactLook(home)
  local c = UI.IsCompact() and not home
  if not c then return end
  panel.verdictBox:Hide()
  for _, bar in ipairs(panel.bars) do
    for _, k in ipairs({ "label", "track", "fill", "value" }) do bar[k]:Hide() end
  end
  local v, val = panel.verdict:GetText() or "", panel.verdictValue:GetText() or ""
  local line = v .. ((val ~= "") and ("  " .. val) or "")
  if panel.subShort and panel.subShort ~= "" then
    line = line .. ((line ~= "") and color(DIM, "  ·  ") or "") .. color(DIM, panel.subShort)
  end
  panel.sub:SetText(line)
  panel.foot:SetText("")
end

local function layout(nRows)
  if nRows < 0 then UI.SetContentHeight(HOME_H); return end
  local y = -ROWS_TOP - nRows * ROW_H - 6
  panel.foot:ClearAllPoints()
  panel.foot:SetPoint("TOPLEFT", 16, y)
  local notes = panel.foot:GetText()
  UI.SetContentHeight(-y + ((notes and notes ~= "") and 38 or 6) + 46)
end

-- Window scale (Options): the panel, and Best crafts and the chart with it.
function UI.ApplyScale()
  local s = math.max(0.5, math.min(1.5, ((ns.db and ns.db.uiScale) or 100) / 100))
  if panel and panel.SetScale then panel:SetScale(s) end
end

local refresh
function UI.Refresh()
  if not panel or not panel:IsShown() then return end
  placeRows()
  local n = refresh() or 0
  compactLook(n < 0)
  layout(n)
  if ns.Chart then ns.Chart.Refresh() end
end

-- Fills the panel; returns how many reagent rows it shows.
refresh = function()
  panel.cutBtn:Sync()
  panel.bankBtn:Sync()
  for _, row in ipairs(rows) do row.frame:Hide(); row.itemID = nil end
  for i = 1, 3 do setBar(i, nil) end
  panel.verdict:SetText(""); panel.verdictSub:SetText(""); panel.verdictValue:SetText(""); panel.verdictValueSub:SetText("")
  panel.foot:SetText("")
  panel.subShort = nil
  panel.section:SetText("")
  setVerdictColor(0.6, 0.6, 0.6)

  local home = state.home or not state.recipeID
  UI.ShowHome(home)
  if home then
    panel.icon:SetItem("Interface\\Icons\\INV_Misc_Coin_02")
    panel.recipe:SetText(color(GOLD, "Tradewise"))
    panel.sub:SetText("Should you craft it, or sell the mats?")
    UI.FillHome()
    return -1
  end
  -- Crafts above what you can make now are a plan: show what you'd need to buy.
  local res = ns.Recipes.Evaluate(state.recipeID, state.crafts, state.crafts ~= nil)
  if not res then
    panel.recipe:SetText(color(DIM, "Recipe data not loaded yet"))
    return 0
  end
  state.crafts = res.crafts
  local r = res.recipe
  if r.outItemID then
    local _, icon, q = itemInfo(r.outItemID)
    panel.icon:SetItem(icon, q)
    panel.recipe:SetText(itemName(r.outItemID))
  else
    panel.icon:SetItem(r.icon or "Interface\\Icons\\Trade_Engraving")
    panel.recipe:SetText(color(GOLD, r.name or "?"))
  end
  local yieldText = (r.yield and r.yield > 1) and (("makes %s each, "):format(r.yield)) or ""
  panel.sub:SetText(yieldText .. (r.isEnchant and "enchant" or ("you can make %d with what you have"):format(res.max)))
  panel.subShort = r.isEnchant and "enchant" or ("can make %d"):format(res.max)
  panel.count:SetText(res.crafts)
  panel.queueBtn:SetText(("Queue %d"):format(math.max(1, res.crafts)))
  local bankNote = ""
  if ns.db.includeBank then
    local age = ns.Inventory.BankAge()
    bankNote = age and ("bank seen " .. age) or "bank not seen yet"
  end
  if res.crafts > res.max and not r.isEnchant then
    panel.maxText:SetText(color(WARN, ("planning %d, you have mats for %d"):format(res.crafts, res.max)) .. (bankNote ~= "" and (", " .. bankNote) or ""))
  else
    panel.maxText:SetText(bankNote)
  end

  -- reagents
  local stale = false
  panel.section:SetText(("REAGENTS FOR %d"):format(res.crafts))
  for i, row in ipairs(res.rows) do
    local w = rows[i]
    if not w then break end
    w.itemID = row.itemID
    local _, icon, q = itemInfo(row.itemID)
    w.icon:SetItem(icon, q)
    w.name:SetText(itemName(row.itemID))
    local use = res.crafts * row.need
    -- Vendor supplies always count as available: their cost is already in the sums.
    local frac = (row.isVendor or use <= 0) and 1 or math.min(1, row.have / use)
    w.fill:SetWidth(math.max(1, 56 * frac))
    local short = row.isVendor and 0 or (use - row.have)
    if short > 0 then w.fill:SetColorTexture(0.94, 0.64, 0.23, 1) else w.fill:SetColorTexture(0.24, 0.81, 0.42, 1) end
    local haveText = row.isVendor and ("%s used"):format(use) or ("%d / %d"):format(row.have, use)
    if row.isVendor then
      haveText = haveText .. color(DIM, ", from a vendor")
    elseif short > 0 then
      haveText = haveText .. color(WARN, ", buy " .. math.ceil(short))
    end
    w.have:SetText(haveText)
    if not w.price:HasFocus() then
      w.price:SetText(row.price and C.FormatMoney(row.price) or "")
    end
    local change = drawSpark(w, row.itemID, row.isVendor)
    local note
    if row.source == "vendor" then note = color(DIM, row.estimate and "vendor (estimate)" or "vendor price")
    elseif row.source == "you" then note = color(GOLD, row.isVendor and "your vendor price" or "your price")
    elseif row.source == "vendorsell" then note = color(WARN, "no AH price")
    elseif not row.price then note = color(WARN, "no price")
    elseif ns.Prices.IsStale(row.source, row.age) then note = color(WARN, row.age .. " days old"); stale = true
    elseif change then
      local pct = math.floor(change * 100 + 0.5)
      note = color(pct > 0 and WIN or (pct < 0 and LOSE or DIM), ("%+d%% this week"):format(pct))
    else note = color(DIM, row.age and row.age > 0 and (row.age .. "d ago") or "today") end
    w.change:SetText(note)
    w.frame:Show()
  end
  local nRows = math.min(#res.rows, MAX_ROWS)

  -- comparison and verdict
  local pctCut = math.floor(ns.db.cut * 100 + 0.5)
  if r.isEnchant then
    setBar(1, res.sellMats, res.sellMats)
    panel.verdict:SetText(color(GOLD, "MINIMUM TIP"))
    panel.verdictSub:SetText(color("e0d0a0", "enchants can't be sold on the AH"))
    panel.verdictValue:SetText(color(GOLD, money(res.minimumTip)))
    panel.verdictValueSub:SetText(color("e0d0a0", res.crafts == 1 and "per cast" or ("for %d casts"):format(res.crafts)))
    setVerdictColor(1, 0.82, 0)
    panel.foot:SetText("What your mats would sell for, plus vendor supplies. Charge at least this if you supply the mats.")
    return nRows
  end
  local top = math.max(res.sellMats or 0, res.craft or 0, res.disenchant or 0)
  setBar(1, res.sellMats, top)
  setBar(2, res.craft or 0, top)
  if not res.craft then panel.bars[2].value:SetText(color(WARN, "no price")) end
  setBar(3, res.disenchant, top)

  if res.crafts == 0 then
    panel.verdict:SetText(color(DIM, "NOT ENOUGH MATS"))
    panel.verdictSub:SetText(color(DIM, "press + to plan crafts anyway"))
  elseif res.diff and not res.certain then
    -- A reagent has no price, so selling the mats is worth more than shown: a
    -- positive gain can't be trusted.
    panel.verdict:SetText(color(WARN, "NEEDS A PRICE"))
    panel.verdictSub:SetText(color(DIM, "type a price for the reagent marked \"no price\""))
    panel.verdictValue:SetText(color(WARN, "at most +" .. money(res.diff)))
    panel.verdictValueSub:SetText(color(DIM, "until every reagent has a price"))
    setVerdictColor(0.94, 0.64, 0.23)
  elseif res.diff then
    local win = res.diff >= 0
    local de = res.bestRoute == "disenchant"
    local pct = res.pct and math.floor(math.abs(res.pct) * 100 + 0.5)
    panel.verdict:SetText(color(win and "6dea93" or "ff7a6c", win and (de and "CRAFT, DISENCHANT" or "CRAFT IT") or "SELL THE MATS"))
    panel.verdictSub:SetText(color(win and "9fd8ae" or "f3b0a8", pct and (win and ("beats selling the mats by %d%%") or ("crafting loses %d%%")):format(pct)
      or (win and "the mats have no sale value" or "")))
    panel.verdictValue:SetText(color(win and "6dea93" or "ff7a6c", (win and "+" or "-") .. money(math.abs(res.diff))))
    panel.verdictValueSub:SetText(color(win and "9fd8ae" or "f3b0a8", res.crafts == 1 and ("1 craft, %d%% cut"):format(pctCut) or ("%d crafts, %d%% cut"):format(res.crafts, pctCut)))
    if win then setVerdictColor(0.24, 0.81, 0.42) else setVerdictColor(0.94, 0.35, 0.31) end
  else
    panel.verdict:SetText(color(WARN, "NEEDS A PRICE"))
    panel.verdictSub:SetText(color(DIM, "the crafted item has no price yet"))
    setVerdictColor(0.94, 0.64, 0.23)
  end
  local notes = {}
  if not ns.Prices.HasAuctionator() then table.insert(notes, "Auctionator not loaded: type prices in.") end
  if #res.missing > 0 then table.insert(notes, color(WARN, "A reagent has no price: type one in (click its price box).")) end
  if stale or ns.Prices.IsStale(res.outSource, res.outAge) then table.insert(notes, "Orange prices are over " .. ns.db.staleDays .. " days old.") end
  if res.outSource == "vendorsell" then table.insert(notes, "Crafted item has no AH price: using what a vendor pays (no AH cut).") end
  if res.realized then
    table.insert(notes, ("Sells for = %d%% of the auction price: what your last %d sales actually fetched."):format(
      math.floor(res.realized * 100 + 0.5), res.realizedN or 0))
  end
  local est = false
  for _, row in ipairs(res.rows) do if row.estimate then est = true end end
  if est then table.insert(notes, "Vendor prices marked \"estimate\" are replaced by real ones when you open a vendor that sells them.") end
  if r.outItemID and ns.Trends and ns.Trends.ForItem and ns.db.trendNotes then
    local ok, a = pcall(ns.Trends.ForItem, r.outItemID)
    if ok and a and a.vsMedian then
      -- "high" / "low" means further from the median than the item's usual daily swing
      -- allows (Trends.Analyze), not a fixed +-10%
      local pct = math.floor(a.vsMedian * 100 + 0.5)
      if a.level == "high" then
        table.insert(notes, color(WIN, ("Crafted item is %d%% above its usual price: a good time to sell."):format(pct)))
      elseif a.level == "low" then
        local tip = (a.best and a.significant) and (" It's usually highest on " .. ns.Trends.WEEKDAYS[a.best] .. ".") or ""
        table.insert(notes, color(WARN, ("Crafted item is %d%% below its usual price.%s"):format(-pct, tip)))
      end
    end
  end
  if r.outItemID and ns.Sales then
    local ok, rate = pcall(ns.Sales.Rate, r.outItemID)
    local m = ok and rate and rate.mine
    if m and m.outcomes > 0 then
      local t
      if m.ran > 0 then
        t = ("You sold %d of your last %d listed that ran their course (%d%%)%s."):format(m.sold, m.ran, math.floor((m.sellThrough or 0) * 100 + 0.5),
          m.cancelled > 0 and (", and cancelled " .. m.cancelled) or "")
      else
        t = ("You cancelled your last %d listed."):format(m.cancelled)
      end
      if m.depositLost > 0 then t = t .. (" Expired auctions cost %s in deposits."):format(money(m.depositLost)) end
      table.insert(notes, color(m.sellThrough and m.sellThrough < 0.5 and WARN or DIM, t))
    end
  end
  panel.foot:SetText(table.concat(notes, " "))
  return nRows
end

---------------------------------------------------------------------------
-- Opening and closing with the profession window and the auction house.
-- The panel opens with each of them unless you closed it while that window was
-- open (db.showAtProf / db.showAtAH, also in the options), and closes when they close.
---------------------------------------------------------------------------
local HOSTS = { prof = "showAtProf", ah = "showAtAH" }

local function hostOpen(host)
  if host == "prof" then return ns.ProfFrame() ~= nil end
  return ns.Bridge and ns.Bridge.IsAuctionHouseOpen() or false
end
UI.HostOpen = hostOpen

function UI.AutoOpen(host) return ns.db[HOSTS[host]] ~= false end

-- Remember "open with this window" for every host window that is open now.
function UI.RememberOpen(on)
  for host, key in pairs(HOSTS) do
    if hostOpen(host) and ns.db[key] ~= on then
      ns.db[key] = on
      if on == false then
        ns.Print(("closed. It won't open with the %s until you open it again (minimap button or /tw)."):format(
          host == "prof" and "profession window" or "auction house"))
      end
    end
  end
end

-- Where the window is: beside the profession window, at the auction house, or on its own.
-- The list half is folded or unfolded for each separately (beside the profession window
-- it starts folded: that window is a recipe list already).
local function context()
  if UI.ProfDocked() then return "prof" end
  if not panel.undocked and hostOpen("ah") then return "ah" end
  return "free"
end
UI.Context = context

-- Beside the profession window the list always starts folded: that window is a recipe
-- list already, and the two halves together don't fit beside it on most screens (the
-- window then got pushed back over it). Unfolding it there lasts until it closes.
function UI.ListOpenFor(ctx)
  if ctx == "prof" then return false end
  local v = ns.db.listOpen and ns.db.listOpen[ctx]
  if v == nil then return true end
  return v
end

function UI.SetListOpen(on)
  local ctx = context()
  if ctx == "prof" then return end
  ns.db.listOpen = ns.db.listOpen or {}
  ns.db.listOpen[ctx] = on and true or false
end

-- Fold or unfold the list for where the window is now, when that changed (or `force`).
-- At the auction house it opens on your queue, if there's one to shop for.
local listCtx
function UI.ApplyListState(force)
  if not (panel and ns.Best) then return end
  local ctx = context()
  if ctx == listCtx and not force then return end
  listCtx = ctx
  local on = UI.ListOpenFor(ctx)
  if on and ctx == "ah" and ns.Queue and ns.Queue.Plan then
    local ok, steps = pcall(ns.Queue.Plan)
    if ok and steps and #steps > 0 then ns.Best.SetMode("queue") end
  end
  ns.Best.Toggle(on, false)
end

-- A host window opened or closed: dock to whichever is open now, and fold or unfold the
-- list for it. Called a frame after the change (from the events and the profession
-- window's OnShow), since at TRADE_SKILL_SHOW the window isn't shown yet: deciding then
-- treated it as "on its own", unfolded the list and left it unfolded on top of it.
function UI.Redock()
  if not (panel and panel:IsShown()) then return end
  UI.ApplyListState()
  place()
end

-- A host window just opened: dock to it, even if the window was dragged away from the
-- last one. (Dragging away from the auction house used to leave it undocked for the rest
-- of the session, so it then floated wherever it was, over the profession window.)
local function hostOpened()
  if panel then panel.undocked = false end
end

local function later(fn)
  if C_Timer and C_Timer.After then C_Timer.After(0, fn) else fn() end
end

-- Show, with the list folded or not for where it is, and the chart if it was showing.
local function open()
  -- opening while the profession window or auction house is up docks beside it, whatever
  -- was dragged before
  if hostOpen("prof") or hostOpen("ah") then panel.undocked = false end
  place()
  panel:Show()
  UI.SyncProfTab()
  if ns.Chart then ns.Chart.PanelShown() end
  UI.ApplyListState(true)
  UI.Refresh()
end

-- A host window closed: close with it, unless the other one is still open.
local function hostClosed(other)
  if panel and panel:IsShown() and not hostOpen(other) then
    panel.hostHide = true
    panel:Hide()
    panel.hostHide = nil
  end
end

local function selectRecipe(recipeID)
  if state.recipeID ~= recipeID then state.crafts = nil end
  state.recipeID = recipeID
  state.home = false
end

function UI.ShowRecipe(recipeID)
  if not panel then create() end
  selectRecipe(recipeID)
  if panel:IsShown() then place(); UI.Refresh() else open() end
  -- the profession window can add its side tabs a moment after it opens: measure again
  if C_Timer and C_Timer.After and not ns.db.profOffset then
    C_Timer.After(0.2, function() if UI.ProfDocked() then place() end end)
  end
end

-- A recipe picked in the profession window: follow it, but only open the panel
-- if it opens with the profession window.
function UI.FollowRecipe(recipeID)
  if not panel then create() end
  if panel:IsShown() or UI.AutoOpen("prof") then UI.ShowRecipe(recipeID) else selectRecipe(recipeID) end
end

-- With ForeverForge Training loaded, the panel waits for a profession window you can see
-- before opening with it: Training also opens professions out of sight (to read your
-- recipes for a trade or an alt), and those must not pop the panel up on its own.
local profOpenPending = false
function UI.OpenForProf()
  if not profOpenPending or not hostOpen("prof") then return end
  profOpenPending = false
  if not panel then create() end
  if not panel:IsShown() and UI.AutoOpen("prof") then open() end
end

-- Show or hide by hand (minimap button, addon menu, /tw).
function UI.Toggle()
  if not panel then create() end
  if panel:IsShown() then panel:Hide() else
    open()
    UI.RememberOpen(true)
  end
end

ns.On("REFRESH", function() UI.Refresh() end)
ns.On("AUCTION_HOUSE_CHANGED", function()
  if not panel then create() end
  if hostOpen("ah") then
    hostOpened()
    if panel:IsShown() then UI.Redock(); later(UI.Redock) elseif UI.AutoOpen("ah") then open() end
  else
    hostClosed("prof")
    UI.Redock(); later(UI.Redock)
  end
end)
ns.On("RECIPES_UPDATED", function() UI.Refresh() end)

-- Follow the recipe selected in the profession window.
ns.On("READY", function()
  UI.HookProfWindow() -- in case the profession UI was already loaded
  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("ProfessionsRecipeListMixin.Event.OnRecipeSelected", function(_, recipeInfo)
      if recipeInfo and recipeInfo.recipeID then UI.FollowRecipe(recipeInfo.recipeID) end
    end, UI)
  end
end)

local f = CreateFrame("Frame")
ns.SafeRegister(f, "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE")
ns.SafeRegister(f, "ITEM_DATA_LOAD_RESULT", "ADDON_LOADED")
f:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" then
    if name == "Blizzard_Professions" or name == "ForeverForge_Training" then UI.HookProfWindow() end
  elseif event == "TRADE_SKILL_CLOSE" then
    UI.ForgetFFRecipe()
    profOpenPending = false
    hostClosed("ah")
    -- a frame later, once the profession window is really gone
    later(UI.Redock)
  elseif event == "TRADE_SKILL_SHOW" then
    -- the selected recipe usually follows a moment later and fills the panel
    if not panel then create() end
    -- side tabs (the game's and other addons') can appear a moment after the window
    UI.ProfTab()
    if C_Timer and C_Timer.After then C_Timer.After(0.3, UI.ProfTab); C_Timer.After(1, UI.ProfTab) end
    hostOpened()
    if not panel:IsShown() and UI.AutoOpen("prof") then
      if ns.FFProfessionWindow() then
        profOpenPending = true
        later(UI.OpenForProf)
      else
        open()
      end
    end
    -- the window shows after this event: dock and fold once it has
    later(UI.Redock)
  else
    UI.Refresh()
  end
end)
