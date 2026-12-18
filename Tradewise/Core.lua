-- Tradewise: shared namespace, saved variables and slash commands.
local ADDON, ns = ...
ns.name = ADDON
ns.callerID = "Tradewise"

local defaults = {
  cut = 0.05,             -- 0.05 capital AH, 0.15 goblin AH
  includeBank = false,    -- count bank items as "have"
  tooltips = true,        -- add Tradewise lines to item tooltips
  usedByTooltip = true,   -- "Used by: <professions>" on crafting reagents
  tooltipFull = false,    -- false: short item tooltips, Shift shows the full details
  recipeProfit = true,    -- profit per craft on the profession window's recipe list
  queueBar = true,        -- queue view of the bar under the profession window
  uiScale = 100,          -- Tradewise windows' scale, % (70-130)
  compact = false,        -- compact panel: one line per reagent, verdict under the title
  elvuiLook = true,       -- with ElvUI loaded, Tradewise's windows take its look (after a /reload)
  bagMarks = true,        -- glow + profession icon on bag reagents your professions use
  bagVerdict = false,     -- bag markers say craft / sell on the AH / sell to a vendor instead
  staleDays = 2,          -- prices older than this are flagged
  chainDepth = 3,         -- how many crafts deep material tooltips follow chains (1 = no chains)
  tooltipUses = 5,        -- recipes listed in a material's tooltip
  trendTooltips = true,   -- price trend lines in tooltips
  trendNotes = true,      -- "good time to sell" notes in the panel
  marketShare = 0.25,     -- your assumed share of market sales when you have nothing listed
  realizedPrices = true,  -- "sells for" = auction price x what your sales actually fetched (after 3 sales)
  chartRange = 21,        -- chart window: days shown (7, 21, 90)
  chartMode = "candles",  -- chart window: "candles" or "line"
  chartShown = false,     -- the chart showing in place of the verdict when the window opens
  listOpen = {},          -- Best crafts list unfolded: { prof = bool, ah = bool, free = bool } (unset: only prof folded)
  recipes = {},           -- [recipeID] = cached schematic (see Recipes.lua)
  bank = {},              -- ["Name-Realm"] = { time, items = { [itemID] = count } }, saved at each bank visit
  vendorBuy = {},         -- [itemID] = copper, learned from merchant windows (any character, last seen)
  vendorBuyBy = {},       -- ["Name-Realm"] = { [itemID] = copper }: each character's cheapest vendor
  overrides = {},         -- [itemID] = copper, prices you typed in
  point = nil,            -- saved panel position when undocked
  sales = {},             -- ["Name-Realm"] = your auction log (see Sales.lua)
  queue = {},             -- ["Name-Realm"] = { [recipeID] = crafts queued }
  restock = {},           -- ["Name-Realm"] = { [recipeID] = how many to keep in bags + listed }
  skill = {},             -- ["Name-Realm"] = { [profession] = { level, max } }
  showAtProf = true,      -- open the panel with the profession window (off after you close it there)
  showAtAH = true,        -- open the panel with the auction house (same)
  profTab = true,         -- the Tradewise tab on the profession window's right edge
  minimap = {},           -- minimap button: { angle = degrees, hide = true/false }
  coach = true,           -- leveling guide in the profession window: badges, bar, toasts
  coachSelect = true,     -- select the guide's recipe when the profession window opens
}

function ns.CharKey()
  local name, realm = UnitName and UnitName("player"), GetRealmName and GetRealmName() or ""
  return (name or "?") .. "-" .. (realm or "")
end

-- A per-character table inside a db field, created on first use.
function ns.CharTable(field)
  ns.db[field] = ns.db[field] or {}
  local key = ns.CharKey()
  ns.db[field][key] = ns.db[field][key] or {}
  return ns.db[field][key]
end

local function applyDefaults(db, defs)
  for k, v in pairs(defs) do
    if db[k] == nil then
      if type(v) == "table" then db[k] = {} else db[k] = v end
    end
  end
end

function ns.Print(...)
  print("|cffd4af37Tradewise:|r", ...)
end

-- Register events without stopping the file if the client doesn't know one.
-- (Registering an unknown event is an error, which silently disabled the bank
-- snapshot in v0.4: Forever has no reagent bank event.)
ns.eventStatus = {}
function ns.SafeRegister(frame, ...)
  for i = 1, select("#", ...) do
    local event = select(i, ...)
    local ok = pcall(frame.RegisterEvent, frame, event)
    ns.eventStatus[event] = ok
  end
end

function ns.Version()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  return (get and get(ADDON, "Version")) or "?"
end

-- ForeverForge Training's profession window, or nil when that addon isn't loaded.
function ns.FFProfessionWindow()
  local T = _G.ForeverForgeTraining
  local pw = type(T) == "table" and T.ProfessionWindow
  return type(pw) == "table" and pw or nil
end

-- Is Blizzard's profession window "open" only because ForeverForge Training parked it?
-- While its own window is up, Training keeps Blizzard's shown (closing it would end the
-- trade skill) but see-through and moved far off screen.
function ns.ProfParked(pf)
  local T = _G.ForeverForgeTraining
  local swap = type(T) == "table" and T.Swap
  if not (swap and swap.IsHidden) then return false end
  local ok, hidden = pcall(swap.IsHidden, pf)
  return ok and hidden and true or false
end

-- The profession window the player is looking at: ForeverForge Training's own
-- (ForeverForgeProfessionFrame) or Blizzard's ProfessionsFrame. nil when neither is up.
function ns.ProfFrame()
  local ff = _G.ForeverForgeProfessionFrame
  -- in a fight Training can't hide its window and makes it see-through instead
  if ff and ff.IsShown and ff:IsShown() and not (ff.GetAlpha and ff:GetAlpha() == 0) then return ff end
  local pf = _G.ProfessionsFrame
  if pf and pf.IsShown and pf:IsShown() and not ns.ProfParked(pf) then return pf end
  return nil
end

local listeners = {}
function ns.On(event, fn)
  listeners[event] = listeners[event] or {}
  table.insert(listeners[event], fn)
end
function ns.Fire(event, ...)
  for _, fn in ipairs(listeners[event] or {}) do fn(...) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, name)
  if name ~= ADDON then return end
  TradewiseDB = TradewiseDB or {}
  applyDefaults(TradewiseDB, defaults)
  ns.db = TradewiseDB
  -- v0.4: bank contents are now remembered, so count them by default (once).
  if not ns.db.bankDefaultSet then ns.db.includeBank = true; ns.db.bankDefaultSet = true end
  -- v0.23: the gathering meter is gone; drop its settings and history.
  for _, k in ipairs({ "gatherIdle", "gatherAutoShow", "gatherPrice", "gatherAvgDays", "gatherMobMats",
    "gatherSeen", "gather", "gatherView", "gatherPoint", "gatherMini" }) do ns.db[k] = nil end
  self:UnregisterEvent("ADDON_LOADED")
  ns.Fire("READY")
end)

SLASH_TRADEWISE1 = "/tw"
SlashCmdList.TRADEWISE = function(msg)
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if cmd == "" then
    ns.UI.Toggle()
  elseif cmd == "tooltips" then
    ns.db.tooltips = not ns.db.tooltips
    ns.Print("tooltip lines " .. (ns.db.tooltips and "on" or "off"))
  elseif cmd == "goblin" then
    ns.db.cut = 0.15; ns.Fire("REFRESH"); ns.Print("using goblin auction house cut (15%)")
  elseif cmd == "capital" then
    ns.db.cut = 0.05; ns.Fire("REFRESH"); ns.Print("using capital auction house cut (5%)")
  elseif cmd == "bank" then
    ns.db.includeBank = not ns.db.includeBank; ns.Fire("REFRESH")
    local age = ns.Inventory.BankAge()
    ns.Print("bank items " .. (ns.db.includeBank and "counted" or "not counted") ..
      (age and (" (bank last seen " .. age .. ")") or " (visit your bank once so I can see it)"))
  elseif cmd == "find" and rest ~= "" then
    local id = ns.Recipes.FindByName(rest)
    if id then ns.UI.ShowRecipe(id) else ns.Print("no learned recipe matches \"" .. rest .. "\". Open your profession window once so I can learn your recipes.") end
  elseif cmd == "options" or cmd == "config" or cmd == "settings" then
    ns.Options.Open()
  elseif cmd == "version" then
    ns.Print("version " .. ns.Version() .. (ns.Bridge and "" or ". The Auctionator part didn't load: quit and restart the game (not just /reload)."))
  elseif cmd == "debug" then
    ns.Debug()
  elseif cmd == "best" or cmd == "queue" or cmd == "level" or cmd == "leveling" then
    if ns.Best then
      if cmd ~= "best" then ns.Best.SetMode(cmd == "queue" and "queue" or "level") end
      ns.Best.Toggle(true)
    end
  elseif cmd == "start" or cmd == "home" then
    ns.UI.state.home = true
    if not (ns.UI.panel and ns.UI.panel:IsShown()) then ns.UI.Toggle() else ns.UI.Refresh() end
  elseif cmd == "resetpos" or cmd == "reset" then
    ns.db.profOffset, ns.db.point = nil, nil
    if ns.UI.panel then ns.UI.panel.undocked = false; ns.UI.panel:ClearAllPoints(); ns.UI.Place() end
    ns.Print("panel position reset")
  elseif cmd == "minimap" then
    ns.db.minimap.hide = not ns.db.minimap.hide
    if ns.Options.UpdateMinimap then ns.Options.UpdateMinimap() end
    ns.Print("minimap button " .. (ns.db.minimap.hide and "hidden (/tw minimap brings it back)" or "shown"))
  else
    ns.Print("commands: /tw (show panel), /tw options, /tw best | queue | level, /tw start, /tw find <recipe>, /tw capital | goblin, /tw bank, /tw tooltips, /tw minimap, /tw clear, /tw resetpos, /tw version, /tw debug")
  end
end
