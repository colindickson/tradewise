-- Tooltip lines:
--  * materials (bags, bank, profession window reagent slots): your known recipes
--    ranked by the best use of that material, against selling it raw
--  * crafted items: what crafting one adds over selling its mats
--  * recipes in the profession window's recipe list: the same, plus how many you can make
local _, ns = ...
local C = ns.Calc
local Tooltip = {}
ns.Tooltip = Tooltip

local function maxUses() return (ns.db and ns.db.tooltipUses) or 5 end -- set in Options
local GREEN = { 0.24, 0.81, 0.42 }
local RED = { 0.94, 0.35, 0.31 }
local GREY = { 0.6, 0.6, 0.6 }
local LABEL = { 0.8, 0.8, 0.8 }

local function signed(copper)
  return (copper >= 0 and "+" or "") .. C.FormatMoney(copper)
end

local function header(tooltip, text)
  tooltip:AddLine(" ")
  tooltip:AddLine(text, 1, 0.82, 0)
end

local function outputName(recipe)
  return (recipe.outItemID and C_Item.GetItemInfo(recipe.outItemID)) or recipe.name or "?"
end

-- Materials: rank known recipes by gain per unit of this material.
function Tooltip.AddMaterialLines(tooltip, itemID)
  local uses, enchants = ns.Recipes.BestUses(itemID)
  if #uses == 0 and enchants == 0 then return end
  local have = ns.Inventory.Count(itemID)
  local price = ns.Prices.Get(itemID)
  local unitName = C_Item.GetItemInfo(itemID) or "unit"

  local haveText = ""
  if have > 0 then
    local inBank = ns.db.includeBank and ns.Inventory.BankCount(itemID) or 0
    if inBank > 0 then
      haveText = (" (you have %d: %d in bank, seen %s)"):format(have, inBank, ns.Inventory.BankAge() or "?")
    else
      haveText = (" (you have %d)"):format(have)
    end
  end
  header(tooltip, "Tradewise: best use" .. haveText)
  if price then
    local each = math.floor(price * (1 - ns.db.cut) + 0.5)
    local right = C.FormatMoney(each) .. " each"
    if have > 0 then right = right .. "  (" .. C.FormatMoney(each * have) .. ")" end
    tooltip:AddDoubleLine("Sell raw", right, LABEL[1], LABEL[2], LABEL[3], 1, 1, 1)
  else
    tooltip:AddDoubleLine("Sell raw", "no price", LABEL[1], LABEL[2], LABEL[3], GREY[1], GREY[2], GREY[3])
  end

  local shown, anyIncomplete = 0, false
  for i, use in ipairs(uses) do
    if shown >= maxUses() then break end
    shown = shown + 1
    local name = outputName(use.recipe)
    local left = ("%d. %s"):format(i, name)
    if use.via and #use.via > 0 then
      left = left .. " via " .. table.concat(use.via, " > ")
    end
    if use.canMake and use.canMake > 0 then
      left = left .. (" (can make %d)"):format(use.canMake)
    end
    local right, col
    if use.perUnit then
      right = signed(math.floor(use.perUnit + 0.5)) .. " per " .. unitName
      col = use.perUnit >= 0 and GREEN or RED
      if use.incomplete then right = right .. " *"; anyIncomplete = true end
    else
      right, col = "no price for " .. name, GREY
    end
    local lc = (use.canMake and use.canMake > 0) and LABEL or GREY
    tooltip:AddDoubleLine(left, right, lc[1], lc[2], lc[3], col[1], col[2], col[3])
  end
  if #uses > maxUses() then
    tooltip:AddLine(("+%d more recipes"):format(#uses - maxUses()), GREY[1], GREY[2], GREY[3])
  end
  if enchants > 0 then
    tooltip:AddLine(("Also used in %d enchant%s (no AH price)"):format(enchants, enchants == 1 and "" or "s"), GREY[1], GREY[2], GREY[3])
  end
  if anyIncomplete then
    tooltip:AddLine("* another reagent has no price, so this gain is too high", GREY[1], GREY[2], GREY[3], true)
  end
end

-- One recipe: what one craft adds over selling its mats, and how many you can make.
function Tooltip.AddRecipeLines(tooltip, recipeID)
  local res = ns.Recipes.Evaluate(recipeID, 1, true)
  if not res then return end
  local r = res.recipe
  header(tooltip, "Tradewise")
  if ns.Guides and ns.Guides.AddTooltipLine then ns.Guides.AddTooltipLine(tooltip, recipeID) end
  tooltip:AddDoubleLine("Mats would sell for", C.FormatMoney(res.sellMats), LABEL[1], LABEL[2], LABEL[3], 1, 1, 1)
  if r.isEnchant then
    tooltip:AddDoubleLine("Minimum tip", C.FormatMoney(res.minimumTip), LABEL[1], LABEL[2], LABEL[3], 1, 0.82, 0)
    return
  end
  if res.vendorCost > 0 then
    tooltip:AddDoubleLine("Vendor supplies", "-" .. C.FormatMoney(res.vendorCost), LABEL[1], LABEL[2], LABEL[3], 1, 1, 1)
  end
  local net = res.vendorCost > 0 and ", minus supplies" or ""
  if res.craft then
    tooltip:AddDoubleLine("Craft and sell" .. net, C.FormatMoney(res.craft), LABEL[1], LABEL[2], LABEL[3], 1, 1, 1)
  else
    tooltip:AddDoubleLine("Craft and sell", "no price", LABEL[1], LABEL[2], LABEL[3], GREY[1], GREY[2], GREY[3])
  end
  if res.disenchant then
    tooltip:AddDoubleLine("Craft and disenchant" .. net, C.FormatMoney(res.disenchant), LABEL[1], LABEL[2], LABEL[3], 1, 1, 1)
  end
  if res.diff and not res.certain then
    tooltip:AddDoubleLine("A reagent has no price", "at most " .. signed(res.diff), LABEL[1], LABEL[2], LABEL[3], 1, 0.64, 0.23)
  elseif res.diff then
    local col = res.diff >= 0 and GREEN or RED
    tooltip:AddDoubleLine(res.diff >= 0 and "Crafting adds" or "Crafting loses",
      C.FormatMoney(math.abs(res.diff)) .. " each", col[1], col[2], col[3], col[1], col[2], col[3])
    if res.max > 0 then
      tooltip:AddDoubleLine(("You can make %d now"):format(res.max), signed(res.diff * res.max) .. " total",
        LABEL[1], LABEL[2], LABEL[3], col[1], col[2], col[3])
    end
  end
end

local function craftedBy(itemID)
  for id, r in pairs(ns.db.recipes) do
    if r.outItemID == itemID and not r.isEnchant then return id end
  end
end

-- Professions that use a reagent at all (from ReagentUses.lua, the game's own recipe
-- data), whether or not you know any of the recipes. Returns a list of { skillLine, name }.
function Tooltip.UsedBy(itemID)
  local d = ns.ReagentUses
  local m = d and d.items[itemID]
  if not m then return nil end
  local out = {}
  for i, p in ipairs(d.PROFS) do
    if math.floor(m / 2 ^ (i - 1)) % 2 == 1 then table.insert(out, p) end
  end
  return out
end

local function professionName(p)
  if C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName then
    local ok, n = pcall(C_TradeSkillUI.GetTradeSkillDisplayName, p.skillLine)
    if ok and type(n) == "string" and n ~= "" then return n end
  end
  return p.name
end

-- "Used by: Leatherworking, Tailoring", with your own professions in green.
function Tooltip.AddUsedByLine(tooltip, itemID)
  local list = Tooltip.UsedBy(itemID)
  if not list or #list == 0 then return end
  local mine = ns.CharTable("skill")
  local parts = {}
  for _, p in ipairs(list) do
    local name = professionName(p)
    local yours = mine[p.name] or mine[name]
    table.insert(parts, (yours and "|cff40bf40" or "|cffc8c8c8") .. name .. "|r")
  end
  tooltip:AddLine(" ")
  tooltip:AddLine("|cffffd100Used by:|r " .. table.concat(parts, ", "), 1, 1, 1, true)
end

local function onItemTooltip(tooltip, data)
  if not ns.db or not ns.db.tooltips then return end
  if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
  local itemID = data and data.id
  if not itemID or tooltip.__cosItem == itemID then return end
  tooltip.__cosItem = itemID
  if ns.db.usedByTooltip ~= false then Tooltip.AddUsedByLine(tooltip, itemID) end
  Tooltip.AddMaterialLines(tooltip, itemID)
  local recipeID = craftedBy(itemID)
  if recipeID then Tooltip.AddRecipeLines(tooltip, recipeID) end
  if (recipeID or ns.Recipes.UsingReagent(itemID)) and ns.Trends and ns.Trends.ForItem and ns.db.trendTooltips then
    Tooltip.AddTrendLines(tooltip, itemID)
  end
end

function Tooltip.AddTrendLines(tooltip, itemID)
  local ok, analysis = pcall(ns.Trends.ForItem, itemID)
  if not ok then return end
  local lines = ns.Trends.Describe(analysis, ns.Recipes.UsingReagent(itemID) and true or false)
  if #lines == 0 then return end
  header(tooltip, "Tradewise: price trend")
  for _, l in ipairs(lines) do tooltip:AddLine(l[1], l[2], l[3], l[4], true) end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItemTooltip)
end
-- Forget the item when a tooltip is cleared, so lines are added once per showing.
for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
  if tip and tip.HookScript then
    tip:HookScript("OnTooltipCleared", function(self) self.__cosItem = nil end)
  end
end

-- Profession window recipe list: add lines when you hover a recipe.
local function onRecipeEnter(button)
  if not ns.db or not ns.db.tooltips then return end
  local elementData = button.GetElementData and button:GetElementData()
  local info = elementData and elementData.data and elementData.data.recipeInfo
  if not (info and info.recipeID) then return end
  if not ns.Recipes.Get(info.recipeID) then return end
  if GameTooltip:GetOwner() ~= button then
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(info.name or "")
    button.__cosOwnsTooltip = true
  end
  Tooltip.AddRecipeLines(GameTooltip, info.recipeID)
  GameTooltip:Show()
end

local function onRecipeLeave(button)
  if button.__cosOwnsTooltip then
    button.__cosOwnsTooltip = nil
    GameTooltip:Hide()
  end
end

local hooked = false
function Tooltip.HookRecipeList()
  local mixin = ProfessionsRecipeListRecipeMixin
  if hooked or not mixin or not hooksecurefunc then return end
  hooked = true
  -- Buttons copy the mixin when they're created, so hook it before the list is built.
  if mixin.OnEnter then hooksecurefunc(mixin, "OnEnter", onRecipeEnter) end
  if mixin.OnLeave then hooksecurefunc(mixin, "OnLeave", onRecipeLeave) end
  -- leveling guide badges (GUIDE / NEXT) on the recipe buttons
  if mixin.Init then hooksecurefunc(mixin, "Init", function(button, node) if ns.Guides then ns.Guides.BadgeButton(button, node) end end) end
end

local f = CreateFrame("Frame")
ns.SafeRegister(f, "ADDON_LOADED")
f:SetScript("OnEvent", function(_, _, name)
  if name == "Blizzard_Professions" then Tooltip.HookRecipeList() end
end)
ns.On("READY", Tooltip.HookRecipeList) -- in case the profession UI was already loaded

---------------------------------------------------------------------------
-- Bag markers: a reagent one of this character's professions uses gets a green
-- glow and that profession's icon in its corner (default bags only).
---------------------------------------------------------------------------
local ICONS = {
  [171] = "Trade_Alchemy", [164] = "Trade_BlackSmithing", [185] = "INV_Misc_Food_15",
  [333] = "Trade_Engraving", [202] = "Trade_Engineering", [129] = "Spell_Holy_SealOfSacrifice",
  [165] = "Trade_LeatherWorking", [186] = "Trade_Mining", [197] = "Trade_Tailoring", [40] = "Trade_BrewPoison",
}

local mine -- this character's professions, by skill line ID and by name
local function myProfessions()
  if mine then return mine end
  mine = {}
  if GetProfessions and GetProfessionInfo then
    local list = { GetProfessions() }
    for i = 1, select("#", GetProfessions()) do
      local idx = list[i]
      if idx then
        local ok, name, _, _, _, _, _, skillLine = pcall(GetProfessionInfo, idx)
        if ok and name then mine[name] = true end
        if ok and skillLine then mine[skillLine] = true end
      end
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, isHeader = GetSkillLineInfo(i)
      if name and not isHeader then mine[name] = true end
    end
  end
  for name in pairs(ns.CharTable("skill")) do mine[name] = true end
  return mine
end

-- The first of your professions that uses this reagent, or nil.
function Tooltip.MyUse(itemID)
  local list = Tooltip.UsedBy(itemID)
  if not list then return nil end
  local m = myProfessions()
  for _, p in ipairs(list) do
    if m[p.skillLine] or m[p.name] or m[professionName(p)] then return p end
  end
end

local marked = setmetatable({}, { __mode = "k" }) -- every button we've looked at -> its itemID

local function glowFor(button)
  local w = (button.GetWidth and button:GetWidth()) or 37
  if not w or w <= 0 then w = 37 end
  local g = button:CreateTexture(nil, "OVERLAY")
  g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  g:SetBlendMode("ADD")
  g:SetVertexColor(0.35, 1, 0.5, 0.8)
  g:SetSize(w * 1.8, w * 1.8)
  g:SetPoint("CENTER", button, "CENTER", 0, 0)
  return g
end

local function iconPath(p) return "Interface\\Icons\\" .. (ICONS[p.skillLine] or "INV_Misc_QuestionMark") end

-- Mark (or unmark) any item button: a glow plus the profession icon in its top-left corner.
local function mark(button, itemID)
  if not button or not button.CreateTexture then return end
  marked[button] = itemID or false
  local p = itemID and ns.db and ns.db.bagMarks ~= false and Tooltip.MyUse(itemID)
  local m = button.cosMark
  if not p then
    if m then m.glow:Hide(); m.back:Hide(); m.icon:Hide() end
    return
  end
  if not m then
    m = { glow = glowFor(button) }
    m.back = button:CreateTexture(nil, "OVERLAY", nil, 6)
    m.back:SetColorTexture(0, 0, 0, 0.85)
    m.back:SetSize(15, 15)
    m.back:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    m.icon = button:CreateTexture(nil, "OVERLAY", nil, 7)
    m.icon:SetSize(13, 13)
    m.icon:SetPoint("CENTER", m.back, "CENTER", 0, 0)
    m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button.cosMark = m
  end
  m.icon:SetTexture(iconPath(p))
  m.glow:Show(); m.back:Show(); m.icon:Show()
end
Tooltip.MarkButton = mark

local function buttonItem(b)
  local bag = (b.GetBagID and b:GetBagID()) or (b.GetParent and b:GetParent() and b:GetParent():GetID())
  local info = bag and C_Container.GetContainerItemInfo(bag, b:GetID())
  return info and info.itemID
end

local function eachButton(frame, fn)
  if frame.EnumerateValidItems then
    for _, b in frame:EnumerateValidItems() do fn(b) end
  elseif frame.GetName and frame:GetName() then
    for i = 1, 36 do
      local b = _G[frame:GetName() .. "Item" .. i]
      if b and b:IsShown() then fn(b) end
    end
  end
end

local function bagFrames()
  local out = {}
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do
    local f = _G["ContainerFrame" .. i]
    if f then table.insert(out, f) end
  end
  if ContainerFrameCombinedBags then table.insert(out, ContainerFrameCombinedBags) end
  return out
end

function Tooltip.UpdateBagMarks()
  if not ns.db or not C_Container then return end
  for _, f in ipairs(bagFrames()) do
    if f:IsShown() then
      eachButton(f, function(b)
        local ok, id = pcall(buttonItem, b)
        mark(b, ok and id or nil)
      end)
    end
  end
end

local pending = false
local function later()
  if pending then return end
  pending = true
  local run = function() pending = false; Tooltip.UpdateBagMarks() end
  if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end
Tooltip.QueueBagMarks = later

---------------------------------------------------------------------------
-- Bag addons. Each one draws its own item buttons, so each needs its own hook.
---------------------------------------------------------------------------
local hooked = {}

local function itemIDFromLink(link)
  if not link then return nil end
  if C_Item and C_Item.GetItemInfoInstant then
    local id = C_Item.GetItemInfoInstant(link)
    if id then return id end
  end
  return tonumber(tostring(link):match("item:(%d+)"))
end

-- Baganator: its corner-widget API (the icon goes in a corner you can pick in its settings).
local function hookBaganator()
  if hooked.Baganator or not (Baganator and Baganator.API and Baganator.API.RegisterCornerWidget) then return end
  hooked.Baganator = true
  Baganator.API.RegisterCornerWidget("Tradewise: reagent for your profession", "tradewise_profession",
    function(icon, details)
      local p = details and details.itemID and ns.db and ns.db.bagMarks ~= false and Tooltip.MyUse(details.itemID)
      icon.glow:SetShown(p and true or false)
      if not p then return false end
      icon:SetTexture(iconPath(p))
      return true
    end,
    function(itemButton)
      local icon = itemButton:CreateTexture(nil, "OVERLAY")
      icon:SetSize(14, 14)
      icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      icon.glow = glowFor(itemButton)
      icon.glow:Hide()
      return icon
    end, { corner = "top_left", priority = 1 }, true)
end

-- BetterBags: its item/NewButton and item/Updated messages.
local function hookBetterBags()
  local ace = LibStub and LibStub("AceAddon-3.0", true)
  local bb = ace and ace:GetAddon("BetterBags", true)
  if hooked.BetterBags or not bb then return end
  local ok, events = pcall(bb.GetModule, bb, "Events")
  if not ok or not events or not events.RegisterMessage then return end
  hooked.BetterBags = true
  local function update(_, item, decoration)
    if not item then return end
    local data = item.GetItemData and item:GetItemData()
    local id = not item.isFreeSlot and data and not data.isItemEmpty and data.itemInfo and data.itemInfo.itemID or nil
    mark(decoration or item.button, id)
  end
  events:RegisterMessage("item/NewButton", update)
  events:RegisterMessage("item/Updated", update)
end

-- Bagnon (and the other BagBrother bags): its Item class's Update.
local function hookBagnon()
  local A = _G.BagBrother
  if hooked.Bagnon or not (A and A.Item and A.Item.Update) then return end
  hooked.Bagnon = true
  local function update(self) mark(self, self.info and self.info.itemID) end
  hooksecurefunc(A.Item, "Update", update)
  if A.ContainerItem and rawget(A.ContainerItem, "Update") then hooksecurefunc(A.ContainerItem, "Update", update) end
end

-- AdiBags: its AdiBags_UpdateButton message.
local function hookAdiBags()
  local ace = LibStub and LibStub("AceAddon-3.0", true)
  local aceEvent = LibStub and LibStub("AceEvent-3.0", true)
  if hooked.AdiBags or not (ace and aceEvent and ace:GetAddon("AdiBags", true)) then return end
  hooked.AdiBags = true
  local listener = {}
  aceEvent:Embed(listener)
  listener:RegisterMessage("AdiBags_UpdateButton", function(_, button) mark(button, button and button.itemId) end)
end

-- ArkInventory: after it draws an item's overlays.
local function hookArkInventory()
  local ark = _G.ArkInventory
  if hooked.ArkInventory or not (ark and ark.Frame_Item_Update_Overlays and ark.Frame_Item_GetDB) then return end
  hooked.ArkInventory = true
  hooksecurefunc(ark, "Frame_Item_Update_Overlays", function(frame)
    local ok, i = pcall(ark.Frame_Item_GetDB, frame)
    mark(frame, ok and i and itemIDFromLink(i.h) or nil)
  end)
end

-- ElvUI: its bag module's UpdateSlot.
local function hookElvUI()
  local E = _G.ElvUI and _G.ElvUI[1]
  if hooked.ElvUI or not (E and E.GetModule) then return end
  local ok, B = pcall(E.GetModule, E, "Bags", true)
  if not ok or not B or not B.UpdateSlot then return end
  hooked.ElvUI = true
  hooksecurefunc(B, "UpdateSlot", function(_, frame, bagID, slotID)
    local bag = frame and frame.Bags and frame.Bags[bagID]
    local slot = bag and bag[slotID]
    if slot then mark(slot, slot.itemID) end
  end)
end

-- Tukui: its inventory's SlotUpdate.
local function hookTukui()
  local T = _G.Tukui and _G.Tukui[1]
  local bags = T and T.Inventory and T.Inventory.Bags
  if hooked.Tukui or not (bags and bags.SlotUpdate) then return end
  hooked.Tukui = true
  hooksecurefunc(bags, "SlotUpdate", function(_, id, button)
    if not button then return end
    local info = C_Container.GetContainerItemInfo(id, button:GetID())
    mark(button, info and info.itemID)
  end)
end

local function hookBagAddons()
  if not hooksecurefunc then return end
  for _, fn in ipairs({ hookBaganator, hookBetterBags, hookBagnon, hookAdiBags, hookArkInventory, hookElvUI, hookTukui }) do pcall(fn) end
end
Tooltip.HookBagAddons = hookBagAddons
Tooltip.BagHooks = hooked

-- Redraw every mark: after you learn a profession or change the option.
function Tooltip.RefreshAllMarks()
  mine = nil
  for b, id in pairs(marked) do mark(b, id or nil) end
  Tooltip.UpdateBagMarks()
  if hooked.Baganator and Baganator.API.RequestItemButtonsRefresh then pcall(Baganator.API.RequestItemButtonsRefresh) end
end

local function hookBags()
  if not hooksecurefunc then return end
  if ContainerFrame_Update then hooksecurefunc("ContainerFrame_Update", later) end
  for _, f in ipairs(bagFrames()) do
    if f.UpdateItems then hooksecurefunc(f, "UpdateItems", later) end
    if f.HookScript then f:HookScript("OnShow", later) end
  end
end

local bf = CreateFrame("Frame")
ns.SafeRegister(bf, "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "PLAYER_ENTERING_WORLD", "ADDON_LOADED")
bf:SetScript("OnEvent", function(_, event)
  if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then hookBagAddons() end
  if event == "SKILL_LINES_CHANGED" or event == "TRADE_SKILL_SHOW" then
    Tooltip.RefreshAllMarks()
  else
    later()
  end
end)
ns.On("READY", function() hookBags(); hookBagAddons() end)
