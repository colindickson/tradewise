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
-- noGap: skip the blank line above it (the short tooltip already has one).
function Tooltip.AddUsedByLine(tooltip, itemID, noGap)
  local list = Tooltip.UsedBy(itemID)
  if not list or #list == 0 then return end
  local mine = ns.CharTable("skill")
  local parts = {}
  for _, p in ipairs(list) do
    local name = professionName(p)
    local yours = mine[p.name] or mine[name]
    table.insert(parts, (yours and "|cff40bf40" or "|cffc8c8c8") .. name .. "|r")
  end
  if not noGap then tooltip:AddLine(" ") end
  tooltip:AddLine("|cffffd100Used by:|r " .. table.concat(parts, ", "), 1, 1, 1, true)
end

-- Full details when Shift is held, or always with the "full tooltips" option.
function Tooltip.WantFull()
  if ns.db and ns.db.tooltipFull then return true end
  return IsShiftKeyDown and IsShiftKeyDown() and true or false
end

-- The short version: a few lines that answer "what do I do with this?".
-- Returns true when it added anything.
function Tooltip.AddCompactLines(tooltip, itemID)
  local added = false
  local uses, enchants = ns.Recipes.BestUses(itemID)
  local recipeID = craftedBy(itemID)
  local res = recipeID and ns.Recipes.Evaluate(recipeID, 1, true)
  if res and res.recipe and res.recipe.isEnchant then res = nil end
  if #uses == 0 and enchants == 0 and not res then return false end

  tooltip:AddLine(" ")
  if #uses > 0 or enchants > 0 then
    local price = ns.Prices.Get(itemID)
    local each = price and math.floor(price * (1 - ns.db.cut) + 0.5)
    tooltip:AddDoubleLine("Tradewise: sell raw", each and (C.FormatMoney(each) .. " each") or "no price",
      1, 0.82, 0, each and 1 or GREY[1], each and 1 or GREY[2], each and 1 or GREY[3])
    local best = uses[1]
    if best then
      local left = "Best: " .. outputName(best.recipe)
      if best.canMake and best.canMake > 0 then left = left .. (" (can make %d)"):format(best.canMake) end
      local right, col = "no price", GREY
      if best.perUnit then
        right = signed(math.floor(best.perUnit + 0.5)) .. " each" .. (best.incomplete and " *" or "")
        col = best.perUnit >= 0 and GREEN or RED
      end
      tooltip:AddDoubleLine(left, right, LABEL[1], LABEL[2], LABEL[3], col[1], col[2], col[3])
    end
    added = true
  else
    tooltip:AddLine("Tradewise", 1, 0.82, 0)
  end
  if res and res.diff then
    if res.certain then
      local col = res.diff >= 0 and GREEN or RED
      tooltip:AddDoubleLine(res.diff >= 0 and "Crafting adds" or "Crafting loses",
        C.FormatMoney(math.abs(res.diff)) .. " each", LABEL[1], LABEL[2], LABEL[3], col[1], col[2], col[3])
    else
      tooltip:AddDoubleLine("Crafting adds", "at most " .. signed(res.diff), LABEL[1], LABEL[2], LABEL[3], 1, 0.64, 0.23)
    end
    added = true
  end
  if ns.db.trendTooltips and ns.Trends and ns.Trends.ForItem and ns.Trends.Short then
    local ok, a = pcall(ns.Trends.ForItem, itemID)
    if ok then
      local text, col = ns.Trends.Short(a, ns.Recipes.UsingReagent(itemID) and true or false)
      if text then tooltip:AddLine(text, col[1], col[2], col[3], true); added = true end
    end
  end
  return added
end

-- "Sell to a vendor" when a vendor pays at least what the auction house would after its cut.
-- Tooltip.VendorVsAH is defined with the bag markers below. gap: a blank line above it.
function Tooltip.AddVendorLine(tooltip, itemID, gap)
  if not Tooltip.VendorVsAH then return false end
  local sell, ah, quality = Tooltip.VendorVsAH(itemID)
  if quality == 0 or not (ah and sell and sell > 0 and sell >= ah) then return false end
  if gap then tooltip:AddLine(" ") end
  tooltip:AddDoubleLine("Sell to a vendor", ("%s each (auction house: %s after the cut)"):format(C.FormatMoney(sell), C.FormatMoney(ah)),
    0.75, 0.75, 0.75, 1, 1, 1)
  return true
end

local function onItemTooltip(tooltip, data)
  if not ns.db or not ns.db.tooltips then return end
  if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
  local itemID = data and data.id
  if not itemID or tooltip.__cosItem == itemID then return end
  tooltip.__cosItem = itemID
  -- ItemRefTooltip (a clicked link) stays open, so it always gets the full details.
  if tooltip == GameTooltip and not Tooltip.WantFull() then
    local any = Tooltip.AddCompactLines(tooltip, itemID)
    if ns.db.usedByTooltip ~= false then
      local list = Tooltip.UsedBy(itemID)
      if list and #list > 0 then Tooltip.AddUsedByLine(tooltip, itemID, any); any = true end
    end
    Tooltip.AddVendorLine(tooltip, itemID, not any)
    if any then tooltip:AddLine("Hold Shift for the full Tradewise details", GREY[1], GREY[2], GREY[3]) end
    return
  end
  Tooltip.AddVendorLine(tooltip, itemID, true)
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
-- Pressing or releasing Shift over an item redraws its tooltip with the other version.
local shiftWatch = CreateFrame("Frame")
ns.SafeRegister(shiftWatch, "MODIFIER_STATE_CHANGED")
shiftWatch:SetScript("OnEvent", function(_, _, key)
  if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
  if not (ns.db and ns.db.tooltips) or ns.db.tooltipFull then return end
  local tip = _G.GameTooltip
  if tip and tip.__cosItem and tip.IsShown and tip:IsShown() and tip.RefreshData then
    tip.__cosItem = nil
    tip:RefreshData()
  end
end)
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

-- Profit per craft on each recipe in the profession window's list ("+1g 20s"),
-- left of the GUIDE / NEXT badge. Orange when a reagent has no price.
local function elementInfo(button, node)
  local data = node and node.GetData and node:GetData()
  if not data and button.GetElementData then
    local ed = button:GetElementData()
    data = ed and ed.GetData and ed:GetData() or (ed and ed.data)
  end
  return data and data.recipeInfo
end

function Tooltip.ProfitText(recipeID)
  if not (ns.Recipes.Get(recipeID)) then return nil end
  local res = ns.Recipes.Evaluate(recipeID, 1, true)
  if not res or (res.recipe and res.recipe.isEnchant) then return nil end
  if not res.diff then return "no price", GREY end
  local text = signed(res.diff)
  if not res.certain then return text .. "?", { 1, 0.64, 0.23 } end
  return text, res.diff >= 0 and GREEN or RED
end

-- Where our text on a recipe row ends on the right: the row's right edge, or left of
-- the skill-up chance and profit that TrainerSpells puts there (button.tsSkillChance),
-- so the two don't print over each other.
function Tooltip.RowRightEdge(button)
  local ts = button and button.tsSkillChance
  if type(ts) == "table" and ts.IsShown and ts:IsShown() then return ts, "LEFT", -6, ts end
  return button, "RIGHT", -8, nil
end

-- Another addon can draw on a row after us in the same moment (TrainerSpells hooks the
-- same Init): look at the visible rows again a frame later.
local reflowPending = false
local function reflowLater()
  if reflowPending or not (C_Timer and C_Timer.After) then return end
  reflowPending = true
  C_Timer.After(0, function()
    reflowPending = false
    if Tooltip.RefreshRecipeProfits then Tooltip.RefreshRecipeProfits() end
  end)
end

function Tooltip.ProfitButton(button, node, fromInit)
  if not button then return end
  local label = type(button.Label) == "table" and button.Label or nil
  if fromInit and label and label.GetWidth then
    local ok, w = pcall(label.GetWidth, label)
    button.__twLabelW = ok and type(w) == "number" and w > 0 and w or nil
  end
  local info = elementInfo(button, node)
  local text, col
  if ns.db and ns.db.recipeProfit ~= false and info and info.recipeID then
    text, col = Tooltip.ProfitText(info.recipeID)
  end
  local fs = button.twProfit
  if fromInit then reflowLater() end
  if not text then
    if fs then fs:Hide() end
    if button.__twLabelW and label then pcall(label.SetWidth, label, button.__twLabelW) end
    return
  end
  if not fs then
    fs = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetJustifyH("RIGHT")
    button.twProfit = fs
  end
  fs:ClearAllPoints()
  local badge = button.twGuide
  local to, point, x, other = Tooltip.RowRightEdge(button)
  if badge and badge.IsShown and badge:IsShown() then
    badge:ClearAllPoints()
    badge:SetPoint("RIGHT", to, point, x, 0)
    fs:SetPoint("RIGHT", badge, "LEFT", -4, 0)
  else
    fs:SetPoint("RIGHT", to, point, x, 0)
  end
  fs:SetText(text)
  fs:SetTextColor(col[1], col[2], col[3])
  fs:Show()
  -- keep the recipe name clear of the number (and of the other addon's text)
  if button.__twLabelW and label then
    local tw = (fs.GetStringWidth and fs:GetStringWidth()) or 50
    local ow = other and other.GetStringWidth and (other:GetStringWidth() or 0) + 6 or 0
    local room = button.__twLabelW - tw - ow - ((badge and badge.IsShown and badge:IsShown()) and 50 or 4)
    if room > 60 then pcall(label.SetWidth, label, room) end
  end
end

function Tooltip.RefreshRecipeProfits()
  local pf = ProfessionsFrame
  local page = pf and pf.CraftingPage
  local list = type(page) == "table" and page.RecipeList
  local box = type(list) == "table" and list.ScrollBox
  if type(box) == "table" and box.ForEachFrame then
    pcall(box.ForEachFrame, box, function(frame) Tooltip.ProfitButton(frame) end)
  end
end
ns.On("REFRESH", function() Tooltip.RefreshRecipeProfits() end)

local hooked = false
function Tooltip.HookRecipeList()
  local mixin = ProfessionsRecipeListRecipeMixin
  if hooked or not mixin or not hooksecurefunc then return end
  hooked = true
  -- Buttons copy the mixin when they're created, so hook it before the list is built.
  if mixin.OnEnter then hooksecurefunc(mixin, "OnEnter", onRecipeEnter) end
  if mixin.OnLeave then hooksecurefunc(mixin, "OnLeave", onRecipeLeave) end
  -- leveling guide badges (GUIDE / NEXT) on the recipe buttons
  -- and the profit per craft left of them
  if mixin.Init then
    hooksecurefunc(mixin, "Init", function(button, node)
      if ns.Guides then ns.Guides.BadgeButton(button, node) end
      Tooltip.ProfitButton(button, node, true)
    end)
  end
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

-- Bag addons draw buttons of any size (ElvUI and Bagnon let you pick it), so the glow
-- follows the button's current width each time it's shown.
local function sizeGlow(g, button)
  local w = (button.GetWidth and button:GetWidth()) or 37
  if not w or w <= 0 then w = 37 end
  g:SetSize(w * 1.8, w * 1.8)
end

-- The glow is drawn by `owner` (the button itself, or a corner widget that the bag
-- addon shows and hides) and centred on the button.
local function glowFor(button, owner)
  local g = (owner or button):CreateTexture(nil, "OVERLAY")
  g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  g:SetBlendMode("ADD")
  g:SetVertexColor(0.35, 1, 0.5, 0.8)
  sizeGlow(g, button)
  g:SetPoint("CENTER", button, "CENTER", 0, 0)
  return g
end

local function iconPath(p) return "Interface\\Icons\\" .. (ICONS[p.skillLine] or "INV_Misc_QuestionMark") end

-- What to do with an item, for the "craft / sell / vendor" bag markers:
--   "craft"  one of your recipes earns more than selling it raw, and you can make it now
--   "vendor" a vendor pays at least what the auction house would after its cut
--   "ah"     a reagent you'd best sell on the auction house
-- Returns kind, icon path, border colour; or nil. Greys are left alone (the game marks junk).
local VERDICT_LOOK = {
  craft = { 0.24, 0.81, 0.42 },
  ah = { 1, 0.82, 0 },
  vendor = { 0.62, 0.62, 0.62 },
}
local COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local VENDOR_ICON = "Interface\\GossipFrame\\VendorGossipIcon"
local verdictCache = {}

local function profIcon(name)
  for _, p in ipairs((ns.ReagentUses and ns.ReagentUses.PROFS) or {}) do
    if p.name == name then return iconPath(p) end
  end
end

-- What a vendor pays for one, and what the auction house pays after its cut (nil when
-- there's no auction price), so the tooltip can say why.
function Tooltip.VendorVsAH(itemID)
  local _, _, quality, _, _, _, _, _, _, _, sell = C_Item.GetItemInfo(itemID)
  local price, source = ns.Prices.Get(itemID)
  local ah = (source == "ah" or source == "you") and price and math.floor(price * (1 - ns.db.cut) + 0.5) or nil
  return sell, ah, quality
end

function Tooltip.Verdict(itemID)
  if not itemID or not ns.db then return nil end
  local hit = verdictCache[itemID]
  if hit ~= nil then
    if hit == false then return nil end
    return hit[1], hit[2], hit[3]
  end
  local kind, icon
  local sell, ah, quality = Tooltip.VendorVsAH(itemID)
  if quality ~= 0 then
    local uses = ns.Recipes.BestUses(itemID)
    local best = uses[1]
    if best and best.perUnit and best.perUnit > 0 and not best.incomplete and (best.canMake or 0) > 0 then
      kind = "craft"
      local prof = best.recipe and (best.recipe.profession or ns.Recipes.ProfessionOf(best.recipeID))
      icon = (prof and profIcon(prof)) or (Tooltip.MyUse(itemID) and iconPath(Tooltip.MyUse(itemID))) or COIN_ICON
    elseif ah and sell and sell > 0 and sell >= ah then
      kind, icon = "vendor", VENDOR_ICON
    elseif ah and (best or Tooltip.MyUse(itemID)) then
      kind, icon = "ah", COIN_ICON
    end
  end
  verdictCache[itemID] = kind and { kind, icon, VERDICT_LOOK[kind] } or false
  if not kind then return nil end
  return kind, icon, VERDICT_LOOK[kind]
end
function Tooltip.ClearVerdicts() wipe(verdictCache) end
ns.On("REFRESH", function() wipe(verdictCache) end)

local function hideMark(m)
  if m then m.glow:Hide(); m.back:Hide(); m.icon:Hide() end
end

-- Mark (or unmark) any item button: a glow plus the profession icon in its top-left corner,
-- or with the craft / sell / vendor style, an icon with a coloured border.
local function mark(button, itemID)
  if not button or not button.CreateTexture then return end
  marked[button] = itemID or false
  local verdict = ns.db and ns.db.bagVerdict
  local p, kind, vIcon, vCol
  if itemID and ns.db and ns.db.bagMarks ~= false then
    if verdict then kind, vIcon, vCol = Tooltip.Verdict(itemID)
    else p = Tooltip.MyUse(itemID) end
  end
  local m = button.cosMark
  if not p and not kind then hideMark(m); return end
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
  if kind then
    m.back:SetColorTexture(vCol[1], vCol[2], vCol[3], 0.95)
    m.icon:SetTexture(vIcon)
    m.glow:Hide()
  else
    m.back:SetColorTexture(0, 0, 0, 0.85)
    m.icon:SetTexture(iconPath(p))
    sizeGlow(m.glow, button)
    m.glow:Show()
  end
  m.back:Show(); m.icon:Show()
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
-- Baganator shows and hides each corner widget itself: it hides them all before every
-- redraw and calls onUpdate only for slots holding an item, and only until one widget in
-- that corner shows. So the glow lives inside our widget (a small frame holding the icon
-- and the glow), and goes away with it on an empty slot or when you turn the widget off.
-- (v0.20 put the glow on the item button, where it stayed after the reagent left the slot.)
local function hookBaganator()
  if hooked.Baganator or not (Baganator and Baganator.API and Baganator.API.RegisterCornerWidget) then return end
  hooked.Baganator = true
  Baganator.API.RegisterCornerWidget("Tradewise: reagent for your profession", "tradewise_profession",
    function(widget, details)
      local p = details and details.itemID and ns.db and ns.db.bagMarks ~= false and not ns.db.bagVerdict
        and Tooltip.MyUse(details.itemID)
      if not p then return false end
      widget.icon:SetTexture(iconPath(p))
      if widget.button then sizeGlow(widget.glow, widget.button) end
      return true
    end,
    function(itemButton)
      local widget = CreateFrame("Frame", nil, itemButton)
      widget:SetSize(14, 14)
      widget.button = itemButton
      widget.icon = widget:CreateTexture(nil, "OVERLAY")
      widget.icon:SetAllPoints()
      widget.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      widget.glow = glowFor(itemButton, widget)
      widget:Hide()
      return widget
    end, { corner = "top_left", priority = 1 })
  -- the craft / sell / vendor style, when that option is on
  Baganator.API.RegisterCornerWidget("Tradewise: craft, sell or vendor", "tradewise_verdict",
    function(widget, details)
      if not (details and details.itemID and ns.db and ns.db.bagMarks ~= false and ns.db.bagVerdict) then return false end
      local kind, icon, col = Tooltip.Verdict(details.itemID)
      if not kind then return false end
      widget.border:SetColorTexture(col[1], col[2], col[3], 0.95)
      widget.icon:SetTexture(icon)
      return true
    end,
    function(itemButton)
      local widget = CreateFrame("Frame", nil, itemButton)
      widget:SetSize(15, 15)
      widget.border = widget:CreateTexture(nil, "OVERLAY", nil, 6)
      widget.border:SetAllPoints()
      widget.icon = widget:CreateTexture(nil, "OVERLAY", nil, 7)
      widget.icon:SetPoint("TOPLEFT", 1, -1); widget.icon:SetPoint("BOTTOMRIGHT", -1, 1)
      widget.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      widget:Hide()
      return widget
    end, { corner = "top_left", priority = 1 })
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
  -- a button going back to BetterBags' pool keeps its textures: clear ours
  events:RegisterMessage("item/Clearing", function(_, item, decoration)
    if item then mark(decoration or item.button, nil) end
  end)
end

-- Bagnon (and the other BagBrother bags): its Item class's Update. ContainerItem (bag and
-- bank slots) overrides Update but calls Item's through Super, which looks Item.Update up
-- at call time, so this one hook covers both.
local function hookBagnon()
  local A = _G.BagBrother
  if hooked.Bagnon or not (A and A.Item and A.Item.Update) then return end
  hooked.Bagnon = true
  hooksecurefunc(A.Item, "Update", function(self) mark(self, self.info and self.info.itemID) end)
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

-- ForeverForge Bags: its item buttons' Update, for the bag and bank windows. An empty
-- slot comes with no item, and a pooled button is updated again before it's reused.
-- Its upgrade arrow takes a top corner (top left unless the count is there), so our
-- icon goes in the other one.
local function ffCorner(button)
  local m = button.cosMark
  if not m then return end
  local corner = button.fgUpCorner == "TOPRIGHT" and "TOPLEFT" or "TOPRIGHT"
  if m.corner == corner then return end
  m.corner = corner
  m.back:ClearAllPoints()
  m.back:SetPoint(corner, button, corner, corner == "TOPLEFT" and 1 or -1, -1)
end
local function hookForeverForgeBags()
  local FB = _G.ForeverForgeBags
  local IB = type(FB) == "table" and FB.ItemButton
  if hooked.ForeverForgeBags or not (type(IB) == "table" and type(IB.Update) == "function") then return end
  hooked.ForeverForgeBags = true
  hooksecurefunc(IB, "Update", function(_, button, slotData)
    if not button then return end
    local id = type(slotData) == "table" and slotData.link and (slotData.itemId or itemIDFromLink(slotData.link)) or nil
    mark(button, id)
    ffCorner(button)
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
  for _, fn in ipairs({ hookBaganator, hookBetterBags, hookBagnon, hookAdiBags, hookArkInventory, hookElvUI, hookTukui,
    hookForeverForgeBags }) do pcall(fn) end
end
Tooltip.HookBagAddons = hookBagAddons
Tooltip.BagHooks = hooked

-- For /tw debug: each bag addon that's loaded, and whether its marks are hooked up.
-- name shown, addon folder, key in `hooked`
local BAG_ADDONS = {
  { "Baganator", "Baganator", "Baganator" }, { "Bagnon", "Bagnon", "Bagnon" },
  { "BetterBags", "BetterBags", "BetterBags" }, { "ArkInventory", "ArkInventory", "ArkInventory" },
  { "AdiBags", "AdiBags", "AdiBags" }, { "ElvUI bags", "ElvUI", "ElvUI" }, { "Tukui bags", "Tukui", "Tukui" },
  { "ForeverForge Bags", "ForeverForge_Bags", "ForeverForgeBags" },
}
function Tooltip.BagStatus()
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local out = {}
  for _, a in ipairs(BAG_ADDONS) do
    local isLoaded = loaded and loaded(a[2])
    if hooked[a[3]] then table.insert(out, a[1] .. " hooked")
    elseif isLoaded then table.insert(out, a[1] .. " loaded but NOT hooked") end
  end
  return #out > 0 and table.concat(out, ", ") or "none (default bags)"
end

-- Redraw every mark: after you learn a profession or change the option.
function Tooltip.RefreshAllMarks()
  mine = nil
  wipe(verdictCache)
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
  if event ~= "ADDON_LOADED" then wipe(verdictCache) end -- "can make" changes with your bags
  if event == "ADDON_LOADED" or event == "PLAYER_ENTERING_WORLD" then hookBagAddons() end
  if event == "SKILL_LINES_CHANGED" or event == "TRADE_SKILL_SHOW" then
    Tooltip.RefreshAllMarks()
  else
    later()
  end
end)
ns.On("READY", function() hookBags(); hookBagAddons() end)
