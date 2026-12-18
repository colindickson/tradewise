-- Leveling guides: Wowhead's WoW Forever 1-300 routes for each crafting profession,
-- built in, so the Leveling view can say which recipe the guide uses at your skill.
-- Source: wowhead.com/forever/profession-leveling-guides/<profession>, read 2026-11-27
-- (pages last updated Nov 3-23, 2026). Counts are the guide's average crafts per step.
-- The top half is plain data and logic, so the tests can load it.
local _, ns = ...
ns = ns or {}
local Guides = {}
ns.Guides = Guides

Guides.SOURCE = "Wowhead's WoW Forever guide"

-- skillLine = { name, steps = { { from, to, crafts, recipe name, how to learn it } } }
-- "how" is "Trainer", "Known", or where the pattern is sold.
Guides.ROUTES = {
  [197] = { name = "Tailoring", steps = {
    { 1, 43, 54, "Bolt of Linen Cloth", "Known" },
    { 43, 45, 2, "Brown Linen Vest", "Trainer" },
    { 45, 70, 33, "Linen Belt", "Trainer" },
    { 70, 75, 7, "Reinforced Linen Cape", "Trainer" },
    { 75, 81, 12, "Bolt of Woolen Cloth", "Trainer" },
    { 81, 100, 27, "Woolen Cape", "Trainer" },
    { 100, 110, 10, "Bolt of Silk Cloth", "Trainer" },
    { 110, 125, 19, "Double-stitched Woolen Shoulders", "Trainer" },
    { 125, 132, 7, "Azure Silk Hood", "Trainer" },
    { 132, 139, 8, "Lesser Wizard's Robe", "Trainer" },
    { 139, 140, 1, "Formal White Shirt", "Trainer" },
    { 140, 149, 11, "Bolt of Mageweave", "Trainer" },
    { 149, 160, 11, "Earthen Vest", "Trainer" },
    { 160, 170, 10, "Robe of Power", "Trainer" },
    { 170, 180, 10, "Black Mageweave Vest", "Trainer" },
    { 180, 190, 11, "Orange Mageweave Shirt", "Trainer" },
    { 190, 205, 17, "Black Mageweave Gloves", "Trainer" },
    { 205, 214, 11, "Bolt of Runecloth", "Trainer" },
    { 214, 234, 21, "Runecloth Belt", "Trainer" },
    { 234, 250, 18, "Runecloth Cloak", "Pattern from Darnall" },
    { 250, 260, 12, "Runecloth Boots", "Pattern from Darnall" },
    { 260, 280, 25, "Runecloth Cuffs", "Pattern from Pexmit" },
    { 280, 285, 8, "Wisdom of the Timbermaw", "Pattern from Meilosh" },
    { 285, 292, 7, "Venomspew Gloves", "Pattern from Mishta" },
    { 292, 299, 9, "Venomspew Cord", "Pattern from Mishta" },
    { 299, 300, 4, "Venomspew Footpads", "Pattern from Mishta" },
  } },
  [165] = { name = "Leatherworking", steps = {
    { 1, 30, 32, "Light Leather", "Known" },
    { 30, 45, 20, "Light Armor Kit", "Known" },
    { 45, 55, 10, "Cured Light Hide", "Trainer" },
    { 55, 85, 35, "Embossed Leather Gloves", "Trainer" },
    { 85, 100, 20, "Fine Leather Belt", "Trainer" },
    { 100, 115, 15, "Dark Leather Pants", "Trainer" },
    { 115, 118, 7, "Gray Leather Boots", "Trainer" },
    { 118, 125, 7, "Dark Leather Belt", "Trainer" },
    { 125, 135, 10, "Cured Heavy Hide", "Trainer" },
    { 135, 143, 18, "Dark Leather Belt", "Trainer" },
    { 143, 145, 12, "Cured Heavy Hide", "Trainer" },
    { 145, 155, 25, "Toughened Leather Gloves", "Trainer" },
    { 155, 160, 5, "Barbaric Shoulders", "Trainer" },
    { 160, 180, 20, "Gem-studded Leather Belt", "Pattern from Rikqiz" },
    { 180, 185, 12, "Barbaric Shoulders", "Trainer" },
    { 185, 190, 7, "Gem-studded Leather Belt", "Pattern from Rikqiz" },
    { 190, 200, 20, "Guardian Gloves", "Trainer" },
    { 200, 210, 20, "Thick Armor Kit", "Trainer" },
    { 210, 225, 15, "Nightscape Pants", "Trainer" },
    { 225, 230, 5, "Rugged Armor Kit", "Trainer" },
    { 230, 240, 20, "Nightscape Pants", "Trainer" },
    { 240, 255, 15, "Wicked Leather Gauntlets", "Pattern from Leonard Porter (Alliance) or Werg Thickblade (Horde)" },
    { 255, 260, 6, "Heavy Scorpid Bracers", "Pattern from Zannok Hidepiercer" },
    { 260, 270, 20, "Wicked Leather Gauntlets", "Pattern from Leonard Porter (Alliance) or Werg Thickblade (Horde)" },
    { 270, 300, 33, "Heavy Scorpid Helm", "Pattern from Zannok Hidepiercer" },
  } },
  [333] = { name = "Enchanting", steps = {
    { 1, 2, 1, "Runed Copper Rod", "Known. Keep the rod" },
    { 2, 20, nil, "Disenchant", "Disenchant green items: one point each, until 20" },
    { 20, 79, 59, "Lesser Magic Wand", "Trainer" },
    { 79, 90, 11, "Enchant Chest - Minor Absorption", "Trainer" },
    { 90, 100, 10, "Enchant Bracer - Minor Stamina", "Trainer" },
    { 100, 101, 1, "Runed Silver Rod", "Trainer. Keep the rod" },
    { 101, 110, 9, "Greater Magic Wand", "Trainer" },
    { 110, 135, 25, "Enchant Cloak - Minor Agility", "Formula from Dalria (Alliance) or Kulwia (Horde)" },
    { 135, 155, 20, "Enchant Bracer - Lesser Stamina", "Trainer" },
    { 155, 156, 1, "Runed Golden Rod", "Trainer. Keep the rod" },
    { 156, 185, 36, "Enchant Bracer - Lesser Strength", "Formula from Dalria (Alliance) or Kulwia (Horde)" },
    { 185, 200, 15, "Enchant Bracer - Strength", "Trainer" },
    { 200, 201, 1, "Runed Truesilver Rod", "Trainer. Keep the rod" },
    { 201, 220, 26, "Enchant Bracer - Strength", "Trainer" },
    { 220, 225, 5, "Enchant Cloak - Greater Defense", "Trainer" },
    { 225, 230, 5, "Enchant Gloves - Agility", "Trainer" },
    { 230, 235, 5, "Enchant Boots - Stamina", "Trainer" },
    { 235, 250, 16, "Enchant Chest - Superior Stamina", "Trainer" },
    { 250, 265, 15, "Lesser Mana Oil", "Formula from Lokhtos Darkbargainer" },
    { 265, 294, 30, "Enchant Shield - Greater Stamina", "Formula from Mythrin'dir (Alliance) or Daniel Bartlett (Horde)" },
    { 294, 295, 1, "Runed Arcanite Rod", "Formula from Lorelae Wintersong" },
    { 295, 300, 5, "Enchant Cloak - Superior Defense", "Formula from Lorelae Wintersong" },
  } },
  [171] = { name = "Alchemy", steps = {
    { 1, 12, 11, "Elixir of Minor Force", "Known" },
    { 12, 55, 43, "Elixir of Minor Defense", "Known" },
    { 55, 65, 10, "Minor Mana Potion", "Trainer" },
    { 65, 90, 26, "Elixir of Minor Fortitude", "Trainer" },
    { 90, 120, 30, "Elixir of Wisdom", "Trainer" },
    { 120, 160, 43, "Lesser Mana Potion", "Trainer" },
    { 160, 195, 38, "Mana Potion", "Trainer" },
    { 195, 205, 10, "Elixir of Agility", "Trainer" },
    { 205, 225, 20, "Greater Mana Potion", "Trainer" },
    { 225, 226, 1, "Philosopher's Stone", "Recipe from Alchemist Pestlezugg. Keep the stone" },
    { 226, 240, 20, "Greater Mana Potion", "Trainer" },
    { 240, 260, 23, "Draught of Detect Undead", "Trainer" },
    { 260, 270, 10, "Superior Mana Potion", "Recipe from Ulthir (Alliance) or Algernon (Horde)" },
    { 270, 300, 31, "Major Discolored Healing Potion", "Questline: the Odd Child in Westfall (Alliance) or Apothecary Renferrel, Silverpine (Horde)" },
  } },
  [164] = { name = "Blacksmithing", steps = {
    { 1, 30, 32, "Rough Sharpening Stone", "Known" },
    { 30, 65, 42, "Rough Grinding Stone", "Trainer" },
    { 65, 75, 10, "Copper Chain Belt", "Trainer" },
    { 75, 80, 5, "Silver Skeleton Key", "Trainer" },
    { 80, 90, 10, "Rough Bronze Leggings", "Trainer" },
    { 90, 100, 13, "Runed Copper Belt", "Trainer" },
    { 100, 105, 5, "Heavy Sharpening Stone", "Trainer" },
    { 105, 110, 10, "Runed Copper Belt", "Trainer" },
    { 110, 125, 15, "Rough Bronze Leggings", "Trainer" },
    { 125, 129, 6, "Iron Buckle", "Trainer" },
    { 129, 140, 11, "Bronze Warhammer", "Trainer" },
    { 140, 147, 17, "Patterned Bronze Bracers", "Trainer" },
    { 147, 155, 8, "Green Iron Bracers", "Trainer" },
    { 155, 165, 12, "Green Iron Leggings", "Trainer" },
    { 165, 183, 31, "Green Iron Bracers", "Trainer" },
    { 183, 190, 7, "Heavy Mithril Gauntlet", "Trainer" },
    { 190, 200, 16, "Golden Scale Bracers", "Trainer" },
    { 200, 205, 5, "Heavy Mithril Gauntlet", "Trainer" },
    { 205, 210, 5, "Mithril Plate Pants", "Trainer" },
    { 210, 215, 12, "Heavy Mithril Gauntlet", "Trainer" },
    { 215, 225, 10, "Heavy Mithril Breastplate", "Trainer" },
    { 225, 235, 15, "Dense Weightstone", "Trainer" },
    { 235, 240, 12, "Mithril Coif", "Trainer" },
    { 240, 246, 17, "Heavy Mithril Boots", "Trainer" },
    { 246, 250, 12, "Big Black Mace", "Trainer" },
    { 250, 257, 10, "Arcanite Skeleton Key", "Trainer" },
    { 257, 270, 20, "Ebon Shiv", "Plans from Magnus Frostwake" },
    { 270, 275, 5, "Bold Dirk", "Plans from Pexmit" },
    { 275, 279, 4, "Ornate Thorium Handaxe", "Plans from Magnus Frostwake" },
    { 279, 300, 24, "Bold Dirk", "Plans from Pexmit" },
  } },
  [202] = { name = "Engineering", steps = {
    { 1, 30, 32, "Rough Blasting Powder", "Known. The guide says make 60 and keep them" },
    { 30, 50, 20, "Handful of Copper Bolts", "Trainer. The guide says make 30 and keep them" },
    { 50, 51, 1, "Arclight Spanner", "Trainer. Keep it: later recipes need it" },
    { 51, 75, 29, "Rough Copper Bomb", "Trainer" },
    { 75, 90, 16, "Coarse Blasting Powder", "Trainer" },
    { 90, 100, 15, "Coarse Dynamite", "Trainer" },
    { 100, 105, 5, "Silver Contact", "Trainer" },
    { 105, 125, 25, "Bronze Tube", "Trainer" },
    { 125, 135, 10, "Standard Scope", "Trainer" },
    { 135, 150, 23, "Whirring Bronze Gizmo", "Trainer" },
    { 150, 160, 12, "Bronze Framework", "Trainer" },
    { 160, 175, 15, "Explosive Sheep", "Trainer" },
    { 175, 194, 51, "Solid Blasting Powder", "Trainer" },
    { 194, 195, 1, "Gyromatic Micro-Adjustor", "Trainer. Keep it: goggles and scopes need it" },
    { 195, 200, 5, "Mithril Tube", "Trainer" },
    { 200, 215, 18, "Unstable Trigger", "Trainer" },
    { 215, 238, 33, "Mithril Casing", "Trainer" },
    { 238, 250, 15, "Hi-Explosive Bomb", "Trainer" },
    { 250, 260, 27, "Dense Blasting Powder", "Trainer" },
    { 260, 285, 25, "Thorium Widget", "Schematic from Gearcutter Cogspinner (Alliance) or Sovik (Horde)" },
    { 285, 300, 15, "Thorium Tube", "Schematic from Xizzer Fizzbolt" },
  } },
  [185] = { name = "Cooking", steps = {
    { 1, 50, 49, "Brilliant Smallfish", "Known" },
    { 50, 100, 51, "Longjaw Mud Snapper", "Recipe from Tharynn Bouden (Alliance) or Naal Mistrunner (Horde)" },
    { 100, 175, 120, "Bristle Whisker Catfish", "Recipe from Kilxx" },
    { 175, 225, 51, "Mithril Head Trout", "Recipe from Kelsey Yance. Expert Cookbook from Shandrina or Wulan" },
    { 225, 275, 51, "Spotted Yellowtail", "Recipe from Gikkix. Artisan from the quest Clamlette Surprise" },
    { 275, 300, 25, "Mightfish Steak", "Recipe from Vivianna (Alliance) or Sheendra Tallgrass (Horde)" },
  } },
  [129] = { name = "First Aid", steps = {
    { 1, 40, 41, "Linen Bandage", "Known" },
    { 40, 80, 55, "Heavy Linen Bandage", "Trainer" },
    { 80, 115, 48, "Wool Bandage", "Trainer" },
    { 115, 150, 48, "Heavy Wool Bandage", "Trainer" },
    { 150, 180, 41, "Silk Bandage", "Trainer. Expert First Aid book from Deneb Walker (Alliance) or Balai Lok'Wein (Horde)" },
    { 180, 210, 41, "Heavy Silk Bandage", "Manual from Deneb Walker (Alliance) or Balai Lok'Wein (Horde)" },
    { 210, 240, 41, "Mageweave Bandage", "Manual from Deneb Walker (Alliance) or Balai Lok'Wein (Horde)" },
    { 240, 260, 24, "Heavy Mageweave Bandage", "Trainer: Doctor Gustaf VanHowzen, Theramore (Alliance) or Doctor Gregory Victor, Hammerfall (Horde). Artisan from the quest Triage" },
    { 260, 290, 40, "Runecloth Bandage", "Trainer: Doctor VanHowzen (Alliance) or Doctor Victor (Horde)" },
    { 290, 300, 11, "Heavy Runecloth Bandage", "Trainer: Doctor VanHowzen (Alliance) or Doctor Victor (Horde)" },
  } },
}

-- The guide's step for a skill level: index, step, and the steps after it.
function Guides.StepAt(skillLine, skill)
  local route = Guides.ROUTES[skillLine]
  if not route or not skill then return nil end
  for i, s in ipairs(route.steps) do
    if skill >= s[1] and skill < s[2] then return i, s end
  end
  return nil -- 300, or below 1
end

-- About how many crafts are left in a step from this skill (the guide's average,
-- scaled to the points still to go). nil when the guide gives no count.
function Guides.CraftsLeft(step, skill)
  local from, to, n = step[1], step[2], step[3]
  if not n then return nil end
  if skill <= from then return n end
  return math.max(1, math.ceil(n * (to - skill) / (to - from)))
end

local function norm(s) return (s or ""):lower():gsub("[%s%p]", "") end
Guides.Norm = norm

-- Does a recipe (its name, or the item it makes) match a guide step's recipe name?
function Guides.Matches(step, recipeName, itemName)
  local want = norm(step[4])
  return (recipeName and norm(recipeName) == want) or (itemName and norm(itemName) == want) or false
end

-- Guide tag for a recipe at this skill: "now" (the current step), "next" (one of the
-- next two steps), or nil.
function Guides.Tag(skillLine, skill, recipeName, itemName)
  local i = Guides.StepAt(skillLine, skill)
  if not i then return nil end
  local steps = Guides.ROUTES[skillLine].steps
  if Guides.Matches(steps[i], recipeName, itemName) then return "now", steps[i] end
  for k = i + 1, math.min(#steps, i + 2) do
    if Guides.Matches(steps[k], recipeName, itemName) then return "next", steps[k] end
  end
  return nil
end

if not CreateFrame then return Guides end -- loaded by the tests: stop before game code

---------------------------------------------------------------------------
-- In game: map profession names (as the recipes are tagged) to the routes
---------------------------------------------------------------------------
local byName
function Guides.SkillLineOf(profession)
  if not profession then return nil end
  if not byName then
    byName = {}
    for line, route in pairs(Guides.ROUTES) do
      byName[route.name] = line
      local n = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName and C_TradeSkillUI.GetTradeSkillDisplayName(line)
      if n and n ~= "" then byName[n] = line end
    end
  end
  return byName[profession]
end

-- The known recipe for a guide step, if this character has it.
function Guides.KnownRecipe(step)
  local known = ns.Recipes.KnownHere()
  for id, r in pairs(ns.db.recipes) do
    if not known or known[id] then
      local item = r.outItemID and C_Item.GetItemInfo(r.outItemID)
      if Guides.Matches(step, r.name, item) then return id end
    end
  end
end

-- One line for a profession: what the guide says to do at your skill.
--   returns text, step, crafts left, recipeID (known) or nil
function Guides.Advice(profession)
  local line = Guides.SkillLineOf(profession)
  local sk = ns.Leveling.Skill(profession)
  if not (line and sk) then return nil end
  local i, step = Guides.StepAt(line, sk.level)
  if not i then
    if sk.level >= 300 then return { profession = profession, skill = sk.level, done = true } end
    return nil
  end
  local left = Guides.CraftsLeft(step, sk.level)
  local id = Guides.KnownRecipe(step)
  return { profession = profession, skill = sk.level, step = step, index = i, left = left, recipeID = id,
    steps = Guides.ROUTES[line].steps }
end

---------------------------------------------------------------------------
-- The Coach: the guide inside the game's profession window.
--   GUIDE / NEXT badges in the recipe list, the guide's recipe selected when the
--   window opens, a bar under the window (progress, crafts left, Create), a toast on
--   each skill-up, and a line in recipe tooltips.
---------------------------------------------------------------------------
local UI = setmetatable({}, { __index = function(_, k) return ns.UI[k] end }) -- UI.lua loads after this file
local Coach = {}
Guides.Coach = Coach
local GOLD = "ffd100"

local function color(hex, s) return "|cff" .. hex .. s .. "|r" end

-- The profession open in the window right now, and its live skill.
function Guides.OpenProfession()
  if not C_TradeSkillUI then return nil end
  local name, level, max
  for _, fn in ipairs({ "GetChildProfessionInfo", "GetBaseProfessionInfo" }) do
    if C_TradeSkillUI[fn] then
      local ok, info = pcall(C_TradeSkillUI[fn])
      if ok and type(info) == "table" then
        name = name or info.parentProfessionName or info.professionName
        if not level and info.skillLevel and (info.maxSkillLevel or 0) > 0 then level, max = info.skillLevel, info.maxSkillLevel end
      end
    end
  end
  if name == "" then name = nil end
  if name and not level then
    local sk = ns.Leveling.Skill(name)
    if sk then level, max = sk.level, sk.max end
  end
  return name, level, max
end

-- The guide's advice for the open profession, using its live skill.
function Coach.Advice()
  local name, level = Guides.OpenProfession()
  if not (name and level) then return nil end
  local line = Guides.SkillLineOf(name)
  if not line then return nil end
  local i, step = Guides.StepAt(line, level)
  if not i then return { profession = name, skill = level, done = level >= 300, line = line } end
  return { profession = name, skill = level, line = line, index = i, step = step, steps = Guides.ROUTES[line].steps,
    left = Guides.CraftsLeft(step, level), recipeID = Guides.KnownRecipe(step) }
end

function Coach.Enabled() return ns.db and ns.db.coach ~= false end

-- Recipe tooltip line: where this recipe sits in its profession's guide.
function Guides.AddTooltipLine(tooltip, recipeID)
  local r = ns.db.recipes[recipeID]
  if not r then return end
  local prof = r.profession or ns.Recipes.ProfessionOf(recipeID)
  local line = Guides.SkillLineOf(prof)
  local sk = prof and ns.Leveling.Skill(prof)
  if not (line and sk) then return end
  local item = r.outItemID and C_Item.GetItemInfo(r.outItemID)
  local tag, st = Guides.Tag(line, sk.level, r.name, item)
  if not st then
    -- not current: the first step using it from your skill on, else the last one before
    for _, s in ipairs(Guides.ROUTES[line].steps) do
      if Guides.Matches(s, r.name, item) then
        if s[2] > sk.level then st = s; break end
        st = s
      end
    end
  end
  if not st then return end
  local when = tag == "now" and color(GOLD, "use it now") or (tag == "next" and "coming up" or (st[2] <= sk.level and "done" or "later"))
  tooltip:AddDoubleLine("Leveling guide", ("%d-%d, %s"):format(st[1], st[2], when), 1, 0.82, 0, 1, 1, 1)
end

-- GUIDE / NEXT badge on one recipe button in the profession window's list.
local open -- { line, skill } for the open profession, refreshed with the bar
function Guides.BadgeButton(button, node)
  if not button then return end
  local data = node and node.GetData and node:GetData()
  if not data and button.GetElementData then
    local ed = button:GetElementData()
    data = ed and ed.GetData and ed:GetData() or (ed and ed.data)
  end
  local info = data and data.recipeInfo
  local tag
  if Coach.Enabled() and info and open and open.line then
    tag = Guides.Tag(open.line, open.skill, info.name)
  end
  local b = button.twGuide
  if not tag then if b then b:Hide() end return end
  if not b then
    b = CreateFrame("Frame", nil, button)
    b:SetSize(46, 13)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", 0, 0)
    button.twGuide = b
  end
  -- at the row's right edge, or left of another addon's text there (TrainerSpells)
  local to, point, x = button, "RIGHT", -8
  if ns.Tooltip and ns.Tooltip.RowRightEdge then to, point, x = ns.Tooltip.RowRightEdge(button) end
  b:ClearAllPoints()
  b:SetPoint("RIGHT", to, point, x, 0)
  if tag == "now" then
    b.bg:SetColorTexture(1, 0.82, 0, 0.95); b.text:SetText("|cff1a1000GUIDE|r"); b:SetWidth(46)
  else
    b.bg:SetColorTexture(0.35, 0.27, 0.16, 0.95); b.text:SetText("|cffe8d9b0NEXT|r"); b:SetWidth(36)
  end
  b:Show()
end

local function recipeList()
  local pf = ProfessionsFrame
  local page = pf and pf.CraftingPage
  local list = type(page) == "table" and page.RecipeList
  return type(list) == "table" and list or nil
end

function Coach.Badges()
  local list = recipeList()
  local box = list and list.ScrollBox
  if type(box) == "table" and box.ForEachFrame then pcall(box.ForEachFrame, box, function(frame)
    Guides.BadgeButton(frame)
    if ns.Tooltip and ns.Tooltip.ProfitButton then ns.Tooltip.ProfitButton(frame) end
  end) end
end

-- Selects the guide's recipe in the profession window (once each time it opens).
function Coach.SelectGuideRecipe(adv)
  if not (adv and adv.recipeID) or ns.db.coachSelect == false then return end
  -- ForeverForge Training's window keeps its own selection
  local pw = ns.FFProfessionWindow()
  if pw and pw.frame and ns.ProfFrame() == pw.frame and type(pw.Refresh) == "function" then
    pw.selected, pw.tab = adv.recipeID, "recipe"
    pcall(pw.Refresh, pw)
    return
  end
  local list = recipeList()
  local info = C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetRecipeInfo(adv.recipeID)
  if list and list.SelectRecipe and info then
    if pcall(list.SelectRecipe, list, info, true) then return end
  end
  if C_TradeSkillUI.OpenRecipe then pcall(C_TradeSkillUI.OpenRecipe, adv.recipeID) end
end

-- The bar under the profession window.
local bar
-- Under whichever profession window is showing: Blizzard's or ForeverForge Training's.
local function anchorBar(pf)
  if bar.host == pf then return end
  bar.host = pf
  if bar.SetParent then bar:SetParent(pf) end
  if bar.SetFrameStrata and pf.GetFrameStrata then bar:SetFrameStrata(pf:GetFrameStrata() or "MEDIUM") end
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", pf, "BOTTOMLEFT", 0, -2)
  bar:SetPoint("TOPRIGHT", pf, "BOTTOMRIGHT", 0, -2)
end

local function createBar(pf)
  bar = CreateFrame("Frame", "TradewiseCoach", pf, "BackdropTemplate")
  bar:SetHeight(44)
  anchorBar(pf)
  bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  bar:SetBackdropColor(0.13, 0.1, 0.05, 0.96)
  bar:SetBackdropBorderColor(0.78, 0.62, 0.32, 1)
  UI.SkinFrame(bar)
  -- step progress
  bar.track = UI.Tex(bar, "ARTWORK", 0.23, 0.18, 0.11, 1)
  bar.track:SetSize(54, 8); bar.track:SetPoint("LEFT", 12, -6)
  bar.fill = UI.Tex(bar, "OVERLAY", 1, 0.82, 0, 1)
  bar.fill:SetHeight(8); bar.fill:SetPoint("LEFT", bar.track, "LEFT")
  bar.count = UI.Text(bar, "GameFontNormal", "CENTER", 54)
  bar.count:SetPoint("BOTTOM", bar.track, "TOP", 0, 3)
  bar.main = UI.Text(bar, "GameFontHighlight", "LEFT", 380)
  bar.main:SetPoint("TOPLEFT", 78, -8)
  bar.sub = UI.Text(bar, "GameFontDisableSmall", "LEFT", 420)
  bar.sub:SetPoint("TOPLEFT", 78, -25)
  bar.create = UI.Button(bar, "Create", 92, function(self)
    if self.queueProf then ns.Queue.CraftNext(self.queueProf); return end
    if self.recipeID and self.n and C_TradeSkillUI.CraftRecipe then pcall(C_TradeSkillUI.CraftRecipe, self.recipeID, self.n) end
  end, 24, "primary")
  bar.create:SetPoint("RIGHT", -10, 0)
  -- switch between the guide and your queue when there's both
  bar.modeBtn = UI.Button(bar, "Queue", 64, function()
    ns.db.coachMode = (bar.mode == "queue") and "guide" or "queue"
    Coach.Refresh()
  end, 20, "link")
  bar.modeBtn:SetPoint("RIGHT", bar.create, "LEFT", -6, 0)
  bar.modeBtn:Hide()
  bar:EnableMouse(true)
  bar:SetScript("OnEnter", function(self)
    if self.mode == "queue" then return Coach.QueueTooltip(self) end
    if not self.adv or not self.adv.steps then return end
    local adv = self.adv
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(adv.profession .. ": leveling guide")
    for k = adv.index, math.min(#adv.steps, adv.index + 5) do
      local st = adv.steps[k]
      local c = k == adv.index and 1 or 0.75
      GameTooltip:AddDoubleLine(("%d-%d  %s"):format(st[1], st[2], st[4]), st[3] and ("x" .. st[3]) or "", c, c * 0.82 + (1 - c) * 0.75, c == 1 and 0 or 0.75, 1, 1, 1)
    end
    GameTooltip:AddLine(Guides.SOURCE .. ". The Leveling view in Best crafts shows the whole route.", 0.65, 0.6, 0.5, true)
    GameTooltip:Show()
  end)
  bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- the skill-up toast
  bar.toast = CreateFrame("Frame", nil, bar, "BackdropTemplate")
  bar.toast:SetSize(220, 40)
  bar.toast:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", -8, 8)
  bar.toast:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  bar.toast:SetBackdropColor(0.08, 0.055, 0.025, 0.95)
  bar.toast:SetBackdropBorderColor(1, 0.82, 0, 1)
  UI.SkinFrame(bar.toast)
  bar.toast.title = UI.Text(bar.toast, "GameFontNormalLarge", "LEFT", 200)
  bar.toast.title:SetPoint("TOPLEFT", 10, -6)
  bar.toast.sub = UI.Text(bar.toast, "GameFontHighlightSmall", "LEFT", 200)
  bar.toast.sub:SetPoint("TOPLEFT", 10, -24)
  bar.toast:Hide()
  return bar
end
Coach.Bar = function() return bar end

local toastToken = 0
function Coach.Toast(title, sub)
  if not bar then return end
  local t = bar.toast
  t.title:SetText(title); t.sub:SetText(sub or "")
  t:SetAlpha(1); t:Show()
  toastToken = toastToken + 1
  local mine = toastToken
  C_Timer.After(3.5, function()
    if mine ~= toastToken then return end
    if UIFrameFadeOut then UIFrameFadeOut(t, 0.8, 1, 0); C_Timer.After(0.85, function() if mine == toastToken then t:Hide() end end)
    else t:Hide() end
  end)
end

local lastSkill = {}
local selectedThisOpen = false

local function itemName(id) return (C_Item.GetItemInfo(id)) or ("item " .. id) end
local function stepName(st)
  local r = ns.Recipes.Get(st.recipeID)
  return r and ((r.outItemID and C_Item.GetItemInfo(r.outItemID)) or r.name) or "?"
end

-- Queue view of the bar: your queued crafts for the open profession.
function Coach.QueueTooltip(owner)
  local steps = owner.qsteps or {}
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:AddLine((owner.qprof or "") .. ": your queue")
  for i, st in ipairs(steps) do
    if i > 8 then GameTooltip:AddLine(("+%d more"):format(#steps - 8), 0.6, 0.6, 0.6); break end
    local can = ns.Queue.CanCraftNow(st.recipeID)
    GameTooltip:AddDoubleLine(stepName(st) .. (st.intermediate and " (for a later craft)" or ""), ("x%d"):format(st.crafts),
      1, 1, 1, can >= st.crafts and 0.24 or 1, can >= st.crafts and 0.81 or 0.64, can >= st.crafts and 0.42 or 0.23)
  end
  GameTooltip:AddLine("Green: you have the mats in your bags. The Queue view in Best crafts has the shopping list.", 0.65, 0.6, 0.5, true)
  GameTooltip:Show()
end

local function fillQueue(steps, profession)
  bar.qsteps, bar.qprof = steps, profession
  local total = 0
  for _, st in ipairs(steps) do total = total + st.crafts end
  bar.track:Hide(); bar.fill:Hide()
  bar.count:SetText(("%d"):format(total))
  bar.count:ClearAllPoints(); bar.count:SetPoint("LEFT", 12, 6)
  bar.countSub = bar.countSub or UI.Text(bar, "GameFontDisableSmall", "CENTER", 54)
  bar.countSub:ClearAllPoints(); bar.countSub:SetPoint("TOP", bar.count, "BOTTOM", 0, -1)
  bar.countSub:SetText(total == 1 and "craft" or "crafts"); bar.countSub:Show()
  -- the next step you can make, else the first one
  local pick
  for _, st in ipairs(steps) do
    if ns.Queue.CanCraftNow(st.recipeID) > 0 then pick = st; break end
  end
  pick = pick or steps[1]
  local main = ("Next: %s x%d"):format(color(GOLD, stepName(pick)), pick.crafts)
  local short = ns.Queue.Shortfall(pick)
  if #short > 0 then
    local parts = {}
    for k, b in ipairs(short) do
      if k > 2 then parts[#parts] = parts[#parts] .. ", ..."; break end
      table.insert(parts, b.qty .. " " .. itemName(b.itemID))
    end
    main = main .. color("ff7a5c", "  short " .. table.concat(parts, ", "))
  end
  bar.main:SetText(main)
  local rest = {}
  for _, st in ipairs(steps) do
    if st ~= pick then
      if #rest == 2 then rest[#rest + 1] = ("+%d more"):format(#steps - 3); break end
      table.insert(rest, ("%s x%d"):format(stepName(st), st.crafts))
    end
  end
  local _, shop, cost, unpriced = ns.Queue.Plan()
  local buy = #shop > 0 and (("Buy %d item%s for the queue (%s%s)"):format(#shop, #shop == 1 and "" or "s",
    ns.Calc.FormatMoney(cost), unpriced > 0 and "+" or "")) or "You have every mat the queue needs"
  bar.sub:SetText((#rest > 0 and ("Then: " .. table.concat(rest, ", ") .. "  ·  ") or "") .. buy)
  local n = math.min(pick.crafts, ns.Queue.CanCraftNow(pick.recipeID))
  bar.create.queueProf = profession
  bar.create:SetText(n > 0 and ("Craft " .. n) or "No mats")
  bar.create:Show()
  if bar.create.SetEnabled then bar.create:SetEnabled(n > 0) end
end

local function guideLook()
  bar.track:Show(); bar.fill:Show()
  if bar.countSub then bar.countSub:Hide() end
  bar.count:ClearAllPoints(); bar.count:SetPoint("BOTTOM", bar.track, "TOP", 0, 3)
  bar.create.queueProf = nil
end

function Coach.Refresh()
  local pf = ns.ProfFrame()
  if not pf then return end
  local adv = Coach.Enabled() and Coach.Advice() or nil
  open = adv and { line = adv.line, skill = adv.skill } or nil
  Coach.Badges()
  -- your queued crafts for this profession (shown even with the guide off)
  local qsteps = {}
  local profName = adv and adv.profession or Guides.OpenProfession()
  if profName and ns.Queue and ns.Queue.StepsFor and ns.db.queueBar ~= false then qsteps = ns.Queue.StepsFor(profName) end
  if not adv and #qsteps == 0 then if bar then bar:Hide() end return end
  if not bar then createBar(pf) else anchorBar(pf) end
  bar.adv = adv
  local mode = (#qsteps > 0 and (not adv or ns.db.coachMode ~= "guide")) and "queue" or "guide"
  bar.mode = mode
  bar.modeBtn:SetShown(adv ~= nil and #qsteps > 0)
  bar.modeBtn:SetText(mode == "queue" and "Guide" or ("Queue (%d)"):format(#qsteps))

  -- skill-up toast
  if adv then
    local before = lastSkill[adv.profession]
    lastSkill[adv.profession] = adv.skill
    if before and adv.skill > before then
      local sub
      if adv.done then sub = "The guide is complete."
      elseif adv.step and adv.step[1] == adv.skill and adv.index > 1 then sub = "Next: " .. adv.step[4] .. (adv.recipeID and "" or " (learn it first)")
      elseif adv.step then sub = ("%s more %s to %d"):format(adv.left or "?", adv.step[4], adv.step[2]) end
      Coach.Toast(("%s %d!"):format(adv.profession, adv.skill), sub)
    end
  end

  if mode == "queue" then
    fillQueue(qsteps, profName)
    bar:Show()
    return
  end
  guideLook()

  if adv.done then
    bar.count:SetText(""); bar.fill:SetWidth(54)
    bar.main:SetText(adv.profession .. " " .. adv.skill .. ": the leveling guide is done.")
    bar.sub:SetText(""); bar.create:Hide(); bar:Show()
    return
  end
  local st = adv.step
  local total = st[3] or 0
  local left = adv.left or 0
  local done = math.max(0, total - left)
  if total > 0 then
    bar.count:SetText(("%d/%d"):format(done, total))
    bar.fill:SetWidth(math.max(1, 54 * done / total))
  else
    bar.count:SetText(""); bar.fill:SetWidth(1)
  end
  local nextStep = adv.steps[adv.index + 1]
  local thenText = nextStep and ("Then: " .. nextStep[4] .. (nextStep[3] and (" x" .. nextStep[3]) or "")
    .. ((nextStep[5]:find("^Trainer") and " (trainer)") or (nextStep[5]:find("^Known") and "") or " (" .. nextStep[5]:gsub("%..*$", "") .. ")")) or "Then: done at 300."
  if st[4] == "Disenchant" then
    bar.main:SetText(("Disenchant green items to reach %d"):format(st[2]))
  elseif adv.recipeID then
    bar.main:SetText(("%s more %s to reach %d"):format(adv.left and tostring(adv.left) or "Some", color(GOLD, st[4]), st[2]))
  else
    bar.main:SetText(("Learn %s next: %s"):format(color(GOLD, st[4]), st[5]))
  end
  bar.sub:SetText(thenText .. color("8f866f", "  ·  " .. Guides.SOURCE))
  -- Create N, up to what you can make now
  local can = adv.recipeID and ns.Queue and ns.Queue.CanCraftNow(adv.recipeID) or 0
  local n = math.min(adv.left or 1, can)
  bar.create.recipeID, bar.create.n = adv.recipeID, n
  bar.create:SetText(n > 0 and ("Create " .. n) or "No mats")
  bar.create:SetShown(adv.recipeID ~= nil)
  if bar.create.SetEnabled then bar.create:SetEnabled(n > 0) end
  bar:Show()

  if not selectedThisOpen then
    selectedThisOpen = true
    Coach.SelectGuideRecipe(adv)
  end
end

ns.On("RECIPES_UPDATED", function() Coach.Refresh() end)
ns.On("REFRESH", function() Coach.Refresh() end)
local cf = CreateFrame("Frame")
ns.SafeRegister(cf, "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "BAG_UPDATE_DELAYED")
cf:SetScript("OnEvent", function(_, event)
  if event == "BAG_UPDATE_DELAYED" then if bar and bar:IsShown() then Coach.Refresh() end
  elseif event == "TRADE_SKILL_CLOSE" then selectedThisOpen = false; if bar then bar:Hide() end
  else C_Timer.After(0.6, Coach.Refresh) end
end)
