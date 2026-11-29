-- Leveling planner: the cheapest recipes for your next skill points.
--
-- A recipe's colour (saved each time you open its profession window) sets the chance
-- of a skill point: orange always, yellow usually, green sometimes, grey never. The
-- chances below are the averages over each colour's range, so they're estimates.
-- Net cost of one craft = mats bought at today's auction price + vendor supplies,
-- minus what the result sells for after the cut (or disenchants for, if that's more).
-- A result with no price counts as worth nothing, which is the safe assumption.
local _, ns = ...
local Leveling = {}
ns.Leveling = Leveling

Leveling.CHANCE = { [0] = 1, [1] = 0.75, [2] = 0.25, [3] = 0 }
Leveling.COLOUR = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "grey" }
Leveling.HEX = { [0] = "ff8040", [1] = "ffff00", [2] = "40bf40", [3] = "808080" }

-- Pure: cost per expected skill point. matsCost and vendorCost in copper, value is what
-- the result is worth (nil = nothing), ups = points an orange craft gives.
function Leveling.CostPerPoint(diff, ups, matsCost, vendorCost, value)
  local chance = Leveling.CHANCE[diff] or 0
  local points = chance * math.max(1, ups or 1)
  local net = matsCost + vendorCost - (value or 0)
  if points <= 0 then return nil, net, 0 end
  return net / points, net, points
end

-- Every known recipe that can still give a point, with its numbers.
--   status: "ok" | "missing" (a reagent has no price: missingName) | "nodata" (colour unknown)
function Leveling.Rows()
  local known = ns.Recipes.KnownHere()
  local diffs = ns.CharTable("difficulty")
  local out = {}
  local skills = {}
  local function skillOf(prof)
    if skills[prof] == nil then skills[prof] = Leveling.Skill(prof) or false end
    return skills[prof] or nil
  end
  for id, r in pairs(ns.db.recipes) do
    if (not known or known[id]) then
      local d = diffs[id]
      if not d or d.d < 3 then
        local name = (r.outItemID and C_Item.GetItemInfo(r.outItemID)) or r.name or "?"
        local e = { recipeID = id, name = name, outItemID = r.outItemID, profession = r.profession or ns.Recipes.ProfessionOf(id) or "Other",
          diff = d and d.d, ups = d and d.ups or 1, status = "ok", isEnchant = r.isEnchant }
        e.canMake = ns.Queue and ns.Queue.CanCraftNow(id) or 0
        -- is this the recipe the leveling guide uses at your skill?
        local G = ns.Guides
        local sk = skillOf(e.profession)
        if G and G.SkillLineOf and sk then
          e.guide, e.guideStep = G.Tag(G.SkillLineOf(e.profession), sk.level, r.name, name)
          if e.guide == "now" then e.guideLeft = G.CraftsLeft(e.guideStep, sk.level) end
        end
        if not d then
          e.status = "nodata"
        else
          local one = ns.Recipes.EvaluateRecipe(r, 1, true)
          local mats = 0
          for _, row in ipairs(one.rows) do
            if not row.isVendor then
              if not row.price then e.status, e.missingName = "missing", (C_Item.GetItemInfo(row.itemID)) or "a reagent"
              else mats = mats + row.price * row.need end
            end
          end
          if e.status == "ok" then
            -- what the result is worth: the better of selling and disenchanting, after the cut
            local value = one.best and (one.best + one.vendorCost) or nil
            if value and value < 0 then value = 0 end
            e.perPoint, e.net, e.points = Leveling.CostPerPoint(d.d, d.ups, math.floor(mats + 0.5), one.vendorCost, value)
            e.matsCost = math.floor(mats + 0.5) + one.vendorCost
            e.value = value
          end
        end
        table.insert(out, e)
      end
    end
  end
  return out
end

-- Your level in a profession: saved when its window was open, else asked of the game.
function Leveling.Skill(profession)
  local saved = ns.CharTable("skill")[profession]
  if saved then return saved end
  if GetProfessions and GetProfessionInfo then
    local list = { GetProfessions() }
    for i = 1, select("#", GetProfessions()) do
      if list[i] then
        local ok, name, _, level, max = pcall(GetProfessionInfo, list[i])
        if ok and name == profession and level then return { level = level, max = max } end
      end
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
      if name == profession and not isHeader and rank then return { level = rank, max = maxRank } end
    end
  end
end
