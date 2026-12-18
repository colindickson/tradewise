-- How many of each item you have: bags (live) plus a saved snapshot of your bank,
-- taken every time you visit the bank, so bank mats count from anywhere.
local _, ns = ...
local Inventory = {}
ns.Inventory = Inventory

local bankOpen = false

local function charKey()
  local name, realm = UnitName("player"), GetRealmName and GetRealmName() or ""
  return (name or "?") .. "-" .. (realm or "")
end

-- Container IDs that make up the bank. Uses every Enum.BagIndex entry with "Bank"
-- in its name (main bank, bank bags or tabs, reagent bank), skipping the account-wide
-- bank. If none of those has slots while the bank is open, Inventory.SnapshotBank
-- probes other container IDs and remembers the ones that work (ns.db.bankIDs).
local function bankContainers()
  local ids, seen = {}, {}
  local function add(id) if type(id) == "number" and not seen[id] then seen[id] = true; table.insert(ids, id) end end
  for _, id in ipairs(ns.db.bankIDs or {}) do add(id) end
  if Enum and Enum.BagIndex then
    for key, id in pairs(Enum.BagIndex) do
      if type(key) == "string" and key:lower():find("bank") and not key:lower():find("account") then add(id) end
    end
  end
  if #ids == 0 then
    -- Old numbering, only when the client has no bank entries in Enum.BagIndex.
    -- (In modern clients bag 5 is your reagent bag, which must not count as bank.)
    add(BANK_CONTAINER or -1)
    local first = (NUM_BAG_SLOTS or 4) + 1
    for id = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do add(id) end
  end
  return ids
end

-- Container IDs that are never the character bank: your own bags and the
-- account-wide bank tabs.
local function notBank()
  local skip = {}
  for id = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do skip[id] = true end
  if Enum and Enum.BagIndex then
    for key, id in pairs(Enum.BagIndex) do
      local k = type(key) == "string" and key:lower() or ""
      if type(id) == "number" and (k:find("account") or k:find("backpack") or k:find("reagentbag") or k:match("^bag_%d")) then
        skip[id] = true
      end
    end
  end
  return skip
end

local PROBE_MIN, PROBE_MAX = -10, 40

local function numSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function slotInfo(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if info then return info.itemID, info.stackCount end
    return nil
  end
end

ns.bankDebug = { lastEvent = nil, containers = {} }

-- Read the bank. Only saves when the bank actually has slots, so a read made while
-- the bank isn't loaded (or after it closes) never wipes your last good snapshot.
function Inventory.SnapshotBank(reason)
  local items, totalSlots, containers = {}, 0, {}
  for _, bag in ipairs(bankContainers()) do
    local ok, slots = pcall(numSlots, bag)
    slots = ok and slots or 0
    if slots > 0 then
      totalSlots = totalSlots + slots
      table.insert(containers, bag .. ":" .. slots)
      for slot = 1, slots do
        local okInfo, id, count = pcall(slotInfo, bag, slot)
        if okInfo and id then items[id] = (items[id] or 0) + (count or 1) end
      end
    end
  end
  -- Nothing found where the bank should be: try every other container ID while
  -- the bank window is open, and remember the ones that have slots.
  if totalSlots == 0 and Inventory.IsBankOpen() then
    local skip, tried, found = notBank(), {}, {}
    for _, id in ipairs(bankContainers()) do tried[id] = true end
    for bag = PROBE_MIN, PROBE_MAX do
      if not skip[bag] and not tried[bag] then
        local ok, slots = pcall(numSlots, bag)
        if ok and slots and slots > 0 then
          table.insert(found, bag)
          totalSlots = totalSlots + slots
          table.insert(containers, bag .. ":" .. slots .. "(probed)")
          for slot = 1, slots do
            local okInfo, id, count = pcall(slotInfo, bag, slot)
            if okInfo and id then items[id] = (items[id] or 0) + (count or 1) end
          end
        end
      end
    end
    if #found > 0 then ns.db.bankIDs = found end
  end
  ns.bankDebug.containers = containers
  ns.bankDebug.lastRead = reason
  ns.bankDebug.lastSlots = totalSlots
  if totalSlots == 0 then return false end
  ns.db.bank[charKey()] = { time = time(), items = items }
  return true
end

function Inventory.BankSnapshot()
  return ns.db.bank[charKey()]
end

function Inventory.BagCount(itemID)
  if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(itemID, false) or 0 end
  return GetItemCount(itemID, false) or 0
end

function Inventory.BankCount(itemID)
  local snap = Inventory.BankSnapshot()
  return snap and snap.items[itemID] or 0
end

-- What the addon counts as "have": bags, plus the bank snapshot when bank counting is on.
function Inventory.Count(itemID)
  local n = Inventory.BagCount(itemID)
  if ns.db.includeBank then n = n + Inventory.BankCount(itemID) end
  return n
end

-- "2h ago", "3d ago", or nil if you haven't visited the bank with the addon on.
function Inventory.BankAge()
  local snap = Inventory.BankSnapshot()
  if not snap then return nil end
  local secs = math.max(0, time() - snap.time)
  if bankOpen or secs < 60 then return "now" end
  if secs < 3600 then return math.floor(secs / 60) .. "m ago" end
  if secs < 86400 then return math.floor(secs / 3600) .. "h ago" end
  return math.floor(secs / 86400) .. "d ago"
end

local function isBankerInteraction(kind)
  return Enum and Enum.PlayerInteractionType and kind == Enum.PlayerInteractionType.Banker
end

function Inventory.IsBankOpen()
  return bankOpen or (BankFrame and BankFrame.IsShown and BankFrame:IsShown()) or false
end

local f = CreateFrame("Frame")
ns.SafeRegister(f,
  "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
  "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
  "PLAYERBANKSLOTS_CHANGED", "PLAYERREAGENTBANKSLOTS_CHANGED")
f:SetScript("OnEvent", function(_, event, arg1)
  local opening = event == "BANKFRAME_OPENED"
    or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and isBankerInteraction(arg1))
  local closing = event == "BANKFRAME_CLOSED"
    or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and isBankerInteraction(arg1))
  if opening or closing then ns.bankDebug.lastEvent = event end
  if opening then
    bankOpen = true
    Inventory.SnapshotBank(event)
    -- Bank contents can arrive a moment after the window opens; read again.
    C_Timer.After(1, function() if Inventory.IsBankOpen() then Inventory.SnapshotBank("after open") end end)
  elseif closing then
    bankOpen = false
  elseif Inventory.IsBankOpen() then
    Inventory.SnapshotBank(event)
  end
  ns.Fire("REFRESH")
end)

-- /tw debug: what the addon sees, so problems can be pinned down quickly.
function ns.Debug()
  local P = ns.Print
  local _, build, _, iface = GetBuildInfo()
  P(("Tradewise v%s, Auctionator buttons %s; client %s, interface %s"):format(ns.Version(),
    ns.Bridge and "loaded" or "MISSING (restart the game fully)", tostring(build), tostring(iface)))
  local failed = {}
  for ev, ok in pairs(ns.eventStatus) do if not ok then table.insert(failed, ev) end end
  table.sort(failed)
  P("events the client rejected: " .. (#failed > 0 and table.concat(failed, ", ") or "none"))
  P("bank window open: " .. tostring(Inventory.IsBankOpen()) .. ", last bank event: " .. tostring(ns.bankDebug.lastEvent))
  local bankKeys = {}
  if Enum and Enum.BagIndex then
    for key, id in pairs(Enum.BagIndex) do
      if type(key) == "string" and key:lower():find("bank") then table.insert(bankKeys, key .. "=" .. tostring(id)) end
    end
  end
  table.sort(bankKeys)
  P("bank entries in Enum.BagIndex: " .. (#bankKeys > 0 and table.concat(bankKeys, ", ") or "none"))
  local ids = {}
  for _, id in ipairs(bankContainers()) do
    local ok, slots = pcall(numSlots, id)
    table.insert(ids, id .. "=" .. (ok and tostring(slots) or "error"))
  end
  P("slots per bank container (id=slots): " .. table.concat(ids, ", "))
  if Inventory.IsBankOpen() then
    local hits, skip = {}, notBank()
    for bag = PROBE_MIN, PROBE_MAX do
      local ok, slots = pcall(numSlots, bag)
      if ok and slots and slots > 0 then table.insert(hits, bag .. "=" .. slots .. (skip[bag] and "(bags/account)" or "")) end
    end
    P(("every container with slots, %d to %d: %s"):format(PROBE_MIN, PROBE_MAX, #hits > 0 and table.concat(hits, ", ") or "none"))
  else
    P("open your bank and run /tw debug again to see which containers it uses")
  end
  if Inventory.IsBankOpen() then Inventory.SnapshotBank("debug") end
  P(("last bank read (%s): %s slots in %s"):format(tostring(ns.bankDebug.lastRead),
    tostring(ns.bankDebug.lastSlots), #ns.bankDebug.containers > 0 and table.concat(ns.bankDebug.containers, ", ") or "no containers with slots"))
  local snap = Inventory.BankSnapshot()
  if snap then
    local kinds, total = 0, 0
    for _, n in pairs(snap.items) do kinds = kinds + 1; total = total + n end
    P(("saved bank: %d items (%d kinds), %s"):format(total, kinds, Inventory.BankAge() or "?"))
  else
    P("saved bank: none for " .. charKey())
  end
  local recipes = 0
  for _ in pairs(ns.db.recipes) do recipes = recipes + 1 end
  P("recipes learned: " .. recipes .. ", Auctionator: " .. (ns.Prices.HasAuctionator() and "found" or "not found"))
  local O = ns.Options
  if ns.UI and ns.UI.panel and ns.ProfFrame() then
    local ok, o = pcall(ns.UI.ProfOverhang)
    P("profession window: side tabs stick out " .. (ok and math.floor(o + 0.5) or "?") .. "px" ..
      (ns.db.profOffset and (", you placed the panel at " .. math.floor(ns.db.profOffset.x) .. ", " .. math.floor(ns.db.profOffset.y)) or ""))
  end
  P("options page: " .. (not O and "MISSING (restart the game)" or O.category and (O.native and "game settings list" or "simple panel") or ("failed: " .. tostring(ns.optionsError))))
  P("profession window: " .. (ProfessionsFrame and "modern" or "not loaded / not found") ..
    ", recipe list hook: " .. (ProfessionsRecipeListRecipeMixin and "available" or "not found"))
  if ns.FFProfessionWindow() then
    local open = ns.ProfFrame()
    P("ForeverForge Training: loaded, showing " .. (not open and "no profession window" or
      (open == _G.ForeverForgeProfessionFrame and "its own profession window" or "Blizzard's profession window")))
  end
  if ns.Tooltip and ns.Tooltip.BagStatus then P("bag addons: " .. ns.Tooltip.BagStatus()) end
  if ElvUI then P("ElvUI: loaded, minimap shape " .. tostring(GetMinimapShape and GetMinimapShape() or "ROUND")) end
end
