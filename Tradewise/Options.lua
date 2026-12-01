-- In-game options: Esc > Options > AddOns > Tradewise (or /tw options),
-- plus an entry in the addon menu by the minimap.
-- Uses the game's own settings list when the client has it, and a simple
-- panel of checkboxes and -/+ buttons when it doesn't.
local _, ns = ...
local Options = {}
ns.Options = Options

local TITLE = "Tradewise"

local function refresh() ns.Fire("REFRESH") end

-- Every option, in display order.
local SETTINGS = {
  { header = "Prices" },
  { key = "goblin", kind = "boolean", name = "Goblin auction house (15% cut)",
    tooltip = "Count the 15% cut of the neutral goblin auction houses instead of the 5% cut at your capital.",
    get = function() return ns.db.cut >= 0.1 end,
    set = function(v) ns.db.cut = v and 0.15 or 0.05; refresh() end, default = false },
  { key = "includeBank", kind = "boolean", name = "Count bank items",
    tooltip = "Count what was in your bank at your last visit as mats you have.",
    set = refresh, default = true },
  { key = "staleDays", kind = "number", name = "Flag prices older than (days)", min = 1, max = 14, step = 1,
    tooltip = "Auctionator prices older than this are shown in orange.", set = refresh, default = 2 },
  { key = "marketSharePct", kind = "number", name = "My share of market sales when I have none listed (%)", min = 5, max = 100, step = 5,
    tooltip = "Sales per day and gold per day from market data count only your share of the market's sales: your part of what's listed when you have some up, otherwise this. 25% is a fair share with four sellers.",
    get = function() return math.floor((ns.db.marketShare or 0.25) * 100 + 0.5) end,
    set = function(v) ns.db.marketShare = v / 100; refresh() end, default = 25 },
  { key = "realizedPrices", kind = "boolean", name = "Use what my sales actually fetched",
    tooltip = "Once you've sold an item 3 times, its \"sells for\" price is the auction price times what your sales really got compared with the auction price when you posted them (undercuts included).",
    set = refresh, default = true },
  { header = "Windows" },
  { key = "showAtProf", kind = "boolean", name = "Open with the profession window",
    tooltip = "Show the panel when you open a profession. Closing the panel while the profession window is open turns this off.",
    default = true },
  { key = "showAtAH", kind = "boolean", name = "Open with the auction house",
    tooltip = "Show the panel when you open the auction house. Closing the panel while the auction house is open turns this off.",
    default = true },
  { key = "profTab", kind = "boolean", name = "Show a tab on the profession window",
    tooltip = "A Tradewise button on the right edge of the profession window, under its other tabs, that shows or hides the panel.",
    set = function() ns.UI.ProfTab() end, default = true },
  { key = "minimapButton", kind = "boolean", name = "Show minimap button",
    tooltip = "Left-click shows or hides the panel, shift-click opens Best crafts, ctrl-click the gathering meter, right-click opens these options. Drag it around the minimap.",
    get = function() return not ns.db.minimap.hide end,
    set = function(v) ns.db.minimap.hide = not v; Options.UpdateMinimap() end, default = true },
  { key = "uiScale", kind = "number", name = "Window size (%)", min = 70, max = 130, step = 5,
    tooltip = "Makes the panel, Best crafts, the chart and the gathering meter bigger or smaller, without changing the rest of your UI.",
    set = function() if ns.UI and ns.UI.ApplyScale then ns.UI.ApplyScale() end end, default = 100 },
  { key = "compact", kind = "boolean", name = "Compact panel",
    tooltip = "One line per reagent and the verdict in the line under the title, without the bars, sparklines and notes. The - / + button beside ? in the panel switches too.",
    set = refresh, default = false },
  { key = "elvuiLook", kind = "boolean", name = "Match ElvUI's look (when ElvUI is loaded)",
    tooltip = "With ElvUI loaded, Tradewise's windows, buttons and boxes use ElvUI's flat dark style. Off keeps Tradewise's own look. Takes effect after a /reload.",
    set = function() ns.Print("the new look takes effect after a /reload.") end, default = true },
  { key = "queueBar", kind = "boolean", name = "Show my queue under the profession window",
    tooltip = "When you've queued crafts for the open profession, a bar under its window shows the next one, what you're short, and a Craft button. With the leveling guide on too, a link on the bar switches between them.",
    set = function() if ns.Guides.Coach then ns.Guides.Coach.Refresh() end end, default = true },
  { header = "Leveling guide" },
  { key = "coach", kind = "boolean", name = "Coach in the profession window",
    tooltip = "GUIDE and NEXT badges on the recipes the leveling guide uses, a bar under the profession window with your progress and a Create button, and a toast on each skill-up.",
    set = function() if ns.Guides.Coach then ns.Guides.Coach.Refresh() end end, default = true },
  { key = "coachSelect", kind = "boolean", name = "Select the guide's recipe when I open a profession",
    tooltip = "Picks the guide's current recipe in the profession window each time you open it.", default = true },
  { header = "Gathering meter" },
  { key = "gatherIdle", kind = "boolean", name = "Track gathering in the background",
    tooltip = "Count herbs, ore, leather and fish you gather all day, so the meter shows today's gold per hour even when you haven't pressed Start farming.",
    set = function() ns.Gather.Refresh() end, default = true },
  { key = "gatherAutoShow", kind = "boolean", name = "Show the meter when I gather",
    tooltip = "The meter pops up when you gather something. Closing it keeps it closed until you log in again (/tw gather opens it any time).",
    default = true },
  { key = "gatherLatest", kind = "boolean", name = "Value gathering at latest prices",
    tooltip = "Off: each item's long-term typical (median) auction price (steadier). On: its latest price. You can also click the prices line on the meter.",
    get = function() return ns.db.gatherPrice == "latest" end,
    set = function(v) ns.db.gatherPrice = v and "latest" or "avg"; ns.Gather.ClearCache(); ns.Gather.Refresh() end, default = false },
  { key = "gatherAvgDays", kind = "number", name = "Days in the long-term price", min = 7, max = 90, step = 1,
    tooltip = "How many days of price history the typical price covers. Auctionator keeps about 3 weeks; Tradewise logs the items you gather for up to 120 days.",
    set = function() ns.Gather.ClearCache(); ns.Gather.Refresh() end, default = 30 },
  { key = "gatherMobMats", kind = "boolean", name = "Also count cloth, meat and elementals from mobs",
    tooltip = "Count trade goods that drop from mobs, not just what you gather from nodes, skin or fish.", default = false },
  { header = "Tooltips" },
  { key = "tooltips", kind = "boolean", name = "Add Tradewise lines to item tooltips",
    tooltip = "Best uses for materials, and craft-vs-sell for crafted items and recipes.", default = true },
  { key = "tooltipFull", kind = "boolean", name = "Always show the full details",
    tooltip = "Off: item tooltips show a short summary (sell raw, the best recipe, the trend) and holding Shift shows everything. On: always show everything. Recipes in the profession window always show the full details.",
    default = false },
  { key = "usedByTooltip", kind = "boolean", name = "Show which professions use a reagent",
    tooltip = "A \"Used by\" line on crafting reagents, listing every profession with a recipe that needs it. Your own professions are green.",
    default = true },
  { key = "recipeProfit", kind = "boolean", name = "Show profit per craft in the profession window",
    tooltip = "Each recipe in the profession window's list shows what one craft earns over selling its mats. Orange with a ? means a reagent has no price, so it's at most that much.",
    set = function() if ns.Tooltip.RefreshRecipeProfits then ns.Tooltip.RefreshRecipeProfits() end end, default = true },
  { key = "bagMarks", kind = "boolean", name = "Mark reagents for your professions in your bags",
    tooltip = "A green glow and the profession's icon on bag items that one of this character's professions uses. Works with the default bags, BetterBags, Baganator, Bagnon, AdiBags, ArkInventory, ElvUI and Tukui.",
    set = function() if ns.Tooltip.RefreshAllMarks then ns.Tooltip.RefreshAllMarks() end end, default = true },
  { key = "bagVerdict", kind = "boolean", name = "Bag markers say what to do: craft, sell or vendor",
    tooltip = "Instead of marking reagents, mark what to do with each item. Profession icon, green border: one of your recipes earns more than selling it, and you can make it now. Coin, gold border: sell it on the auction house. Vendor icon, grey border: a vendor pays at least what the auction house would after its cut.",
    set = function() if ns.Tooltip.RefreshAllMarks then ns.Tooltip.RefreshAllMarks() end end, default = false },
  { key = "tooltipUses", kind = "number", name = "Recipes listed for a material", min = 1, max = 10, step = 1,
    tooltip = "How many of your recipes a material's tooltip ranks.", default = 5 },
  { key = "chainDepth", kind = "number", name = "Crafting chain depth", min = 1, max = 4, step = 1,
    tooltip = "How many crafts deep to follow chains. 1 means direct uses only; 2 adds Silk Cloth > Bolt > Hood.",
    default = 3 },
  { header = "Price trends" },
  { key = "trendTooltips", kind = "boolean", name = "Show price trends in tooltips",
    tooltip = "Today's price against the usual one, the weekly direction, and weekday patterns.", default = true },
  { key = "trendNotes", kind = "boolean", name = "Show \"good time to sell\" notes in the panel",
    tooltip = "A note when the crafted item is further above or below its usual price than its normal day-to-day swing.", set = refresh, default = true },
}

local function getValue(s)
  if s.get then return s.get() end
  return ns.db[s.key]
end

local function setValue(s, v)
  if s.kind == "number" then v = math.max(s.min, math.min(s.max, math.floor(v + 0.5))) end
  if s.get then s.set(v) else ns.db[s.key] = v; if s.set then s.set(v) end end
  if Options.panel and Options.panel.Sync then Options.panel.Sync() end
end
Options.Set = function(key, v) for _, s in ipairs(SETTINGS) do if s.key == key then setValue(s, v) end end end

---------------------------------------------------------------------------
-- 1) The game's own settings list (modern clients)
---------------------------------------------------------------------------
local function registerNative()
  if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting
    and Settings.CreateCheckbox and Settings.CreateSlider and Settings.RegisterAddOnCategory) then
    return nil
  end
  local category, layout = Settings.RegisterVerticalLayoutCategory(TITLE)
  for _, s in ipairs(SETTINGS) do
    if s.header then
      if layout and CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(s.header))
      end
    else
      local varType = s.kind == "boolean" and Settings.VarType.Boolean or Settings.VarType.Number
      local setting = Settings.RegisterProxySetting(category, "TRADEWISE_" .. s.key:upper(), varType, s.name, s.default,
        function() return getValue(s) end, function(v) setValue(s, v) end)
      if s.kind == "boolean" then
        Settings.CreateCheckbox(category, setting, s.tooltip)
      else
        local opts = Settings.CreateSliderOptions(s.min, s.max, s.step)
        if opts.SetLabelFormatter and MinimalSliderWithSteppersMixin then
          opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return tostring(math.floor(v + 0.5)) end)
        end
        Settings.CreateSlider(category, setting, opts, s.tooltip)
      end
    end
  end
  Settings.RegisterAddOnCategory(category)
  return category
end

---------------------------------------------------------------------------
-- 2) Fallback: a plain panel with checkboxes and -/+ buttons
---------------------------------------------------------------------------
local function buildPanel()
  local panel = CreateFrame("Frame")
  panel.name = TITLE
  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(TITLE .. "  |cff999999v" .. ns.Version() .. "|r")
  local y = -52
  local syncers = {}
  for _, s in ipairs(SETTINGS) do
    if s.header then
      y = y - 8
      local h = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
      h:SetPoint("TOPLEFT", 16, y); h:SetText(s.header)
      y = y - 22
    elseif s.kind == "boolean" then
      local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
      cb:SetPoint("TOPLEFT", 20, y)
      local own = (type(cb.Text) == "table" and cb.Text) or (type(cb.text) == "table" and cb.text)
      local label = own or panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
      if not own then label:SetPoint("LEFT", cb, "RIGHT", 4, 0) end
      label:SetText(s.name)
      cb:SetScript("OnClick", function(self) setValue(s, self:GetChecked() and true or false) end)
      cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(s.name, 1, 1, 1)
        GameTooltip:AddLine(s.tooltip, nil, nil, nil, true); GameTooltip:Show()
      end)
      cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
      table.insert(syncers, function() cb:SetChecked(getValue(s) and true or false) end)
      y = y - 28
    else
      local minus = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
      minus:SetSize(24, 22); minus:SetPoint("TOPLEFT", 24, y); minus:SetText("-")
      local value = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
      value:SetPoint("LEFT", minus, "RIGHT", 6, 0); value:SetWidth(24)
      local plus = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
      plus:SetSize(24, 22); plus:SetPoint("LEFT", value, "RIGHT", 6, 0); plus:SetText("+")
      local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
      label:SetPoint("LEFT", plus, "RIGHT", 10, 0); label:SetText(s.name)
      minus:SetScript("OnClick", function() setValue(s, getValue(s) - s.step) end)
      plus:SetScript("OnClick", function() setValue(s, getValue(s) + s.step) end)
      table.insert(syncers, function() value:SetText(tostring(getValue(s))) end)
      y = y - 30
    end
  end
  local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", 16, y - 12)
  hint:SetText("Changes apply right away. Type /tw options to open this page.")
  function panel.Sync() for _, fn in ipairs(syncers) do fn() end end
  panel:SetScript("OnShow", panel.Sync)
  return panel
end

local function registerPanel()
  local panel = buildPanel()
  Options.panel = panel
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
    Settings.RegisterAddOnCategory(category)
    return category
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
    return panel
  end
end

function Options.Register()
  if Options.category then return end
  local ok, category = pcall(registerNative)
  if ok and category then
    Options.category, Options.native = category, true
  else
    if not ok then ns.optionsError = category end
    local ok2, cat2 = pcall(registerPanel)
    Options.category = ok2 and cat2 or nil
    if not ok2 then ns.optionsError = (ns.optionsError and ns.optionsError .. "; " or "") .. tostring(cat2) end
  end
end

function Options.Open()
  if not Options.category then
    ns.Print("couldn't add the options page on this client" .. (ns.optionsError and (": " .. tostring(ns.optionsError)) or "") ..
      ". The commands still work: type /tw help.")
    return
  end
  if Settings and Settings.OpenToCategory then
    local id = Options.category.GetID and Options.category:GetID() or Options.category.ID or TITLE
    Settings.OpenToCategory(id)
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(Options.category)
    InterfaceOptionsFrame_OpenToCategory(Options.category) -- the old frame needs it twice
  end
end

ns.On("READY", Options.Register)

---------------------------------------------------------------------------
-- Addon menu by the minimap (the "addon compartment")
---------------------------------------------------------------------------
function Tradewise_OnAddonCompartmentClick(_, button)
  local mouse = type(button) == "table" and button.buttonName or button
  if mouse == "RightButton" then Options.Open()
  elseif IsControlKeyDown and IsControlKeyDown() and ns.Gather then ns.Gather.Toggle()
  elseif IsShiftKeyDown and IsShiftKeyDown() and ns.Best then ns.Best.Toggle()
  else ns.UI.Toggle() end
end

function Tradewise_OnAddonCompartmentEnter(_, frame)
  local owner = type(frame) == "table" and frame.GetObjectType and frame or nil
  if not owner then return end
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:SetText(TITLE)
  GameTooltip:AddLine("Left-click: show or hide the panel", 1, 1, 1)
  GameTooltip:AddLine("Shift-click: best crafts", 1, 1, 1)
  GameTooltip:AddLine("Ctrl-click: gathering meter", 1, 1, 1)
  GameTooltip:AddLine("Right-click: options", 1, 1, 1)
  if owner == Options.minimapButton then GameTooltip:AddLine("Drag: move this button", 0.6, 0.6, 0.6) end
  GameTooltip:Show()
end

function Tradewise_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end

---------------------------------------------------------------------------
-- Minimap button (drag it around the edge; /tw minimap or the options hide it)
---------------------------------------------------------------------------
-- Which quarters of the minimap are round, per GetMinimapShape() (the convention
-- LibDBIcon and minimap addons share). ElvUI's minimap is SQUARE unless set to circle:
-- on a square edge the button is pushed out to the corner instead of floating inside it.
-- Quarters: 1 bottom-right, 2 bottom-left, 3 top-right, 4 top-left.
local SHAPES = {
  ROUND = { true, true, true, true }, SQUARE = { false, false, false, false },
  ["CORNER-TOPLEFT"] = { false, false, false, true }, ["CORNER-TOPRIGHT"] = { false, false, true, false },
  ["CORNER-BOTTOMLEFT"] = { false, true, false, false }, ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
  ["SIDE-LEFT"] = { false, true, false, true }, ["SIDE-RIGHT"] = { true, false, true, false },
  ["SIDE-TOP"] = { false, false, true, true }, ["SIDE-BOTTOM"] = { true, true, false, false },
  ["TRICORNER-TOPLEFT"] = { false, true, true, true }, ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
  ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true }, ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

-- The button's offset from the minimap's centre at `angle` degrees.
function Options.MinimapOffset(angle, w, h, shape)
  local a = math.rad(angle)
  local x, y, q = math.cos(a), math.sin(a), 1
  if x < 0 then q = q + 1 end
  if y > 0 then q = q + 2 end
  local wr, hr = (w or 140) / 2 + 5, (h or w or 140) / 2 + 5
  if (SHAPES[shape or "ROUND"] or SHAPES.ROUND)[q] then return x * wr, y * hr end
  local dw, dh = math.sqrt(2 * wr * wr) - 10, math.sqrt(2 * hr * hr) - 10
  return math.max(-wr, math.min(x * dw, wr)), math.max(-hr, math.min(y * dh, hr))
end

local function placeMinimap(b)
  local shape = "ROUND"
  if GetMinimapShape then
    local ok, s = pcall(GetMinimapShape)
    if ok and type(s) == "string" then shape = s end
  end
  local w, h = Minimap:GetWidth(), Minimap:GetHeight()
  if not w or w <= 0 then w = 140 end
  if not h or h <= 0 then h = w end
  local x, y = Options.MinimapOffset(ns.db.minimap.angle or 205, w, h, shape)
  b:ClearAllPoints()
  b:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function Options.UpdateMinimap()
  local b = Options.minimapButton
  if b then b:SetShown(not ns.db.minimap.hide) end
  if Options.panel and Options.panel.Sync then Options.panel.Sync() end
end

function Options.CreateMinimapButton()
  if not Minimap or Options.minimapButton then return end
  local b = CreateFrame("Button", "TradewiseMinimapButton", Minimap)
  Options.minimapButton = b
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\Icons\\INV_Fabric_Silk_02")
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  icon:SetSize(17, 17); icon:SetPoint("TOPLEFT", 7, -6)
  b.icon = icon
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53); border:SetPoint("TOPLEFT")
  b:SetScript("OnClick", function(_, mouse) Tradewise_OnAddonCompartmentClick(nil, mouse) end)
  b:SetScript("OnEnter", function(self) Tradewise_OnAddonCompartmentEnter(nil, self) end)
  b:SetScript("OnLeave", Tradewise_OnAddonCompartmentLeave)
  b:SetScript("OnDragStart", function(self)
    GameTooltip:Hide()
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale()
      ns.db.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      placeMinimap(self)
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  placeMinimap(b)
  Options.UpdateMinimap()
end

ns.On("READY", Options.CreateMinimapButton)
