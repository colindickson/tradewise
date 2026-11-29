-- Run: lua5.1 tests/test_guides.lua (from the craft-or-sell folder)
local G = dofile("Tradewise/Guides.lua")
local fails = 0
local function ok(name, cond, extra)
  if cond then print("ok   " .. name) else fails = fails + 1; print("FAIL " .. name .. " " .. tostring(extra or "")) end
end

-- every route runs 1 to 300 with no gaps
local n = 0
for line, route in pairs(G.ROUTES) do
  n = n + 1
  local at = 1
  for i, s in ipairs(route.steps) do
    ok(route.name .. " step " .. i .. " starts where the last ended", s[1] == at, s[1] .. " vs " .. at)
    ok(route.name .. " step " .. i .. " goes up", s[2] > s[1])
    ok(route.name .. " step " .. i .. " says how to learn it", type(s[5]) == "string" and s[5] ~= "")
    at = s[2]
  end
  ok(route.name .. " ends at 300", at == 300, at)
end
ok("eight crafting professions", n == 8, n)

-- step lookup
local i, s = G.StepAt(197, 132)
ok("Tailoring 132 is Lesser Wizard's Robe", s and s[4] == "Lesser Wizard's Robe", s and s[4])
i, s = G.StepAt(197, 131)
ok("Tailoring 131 is Azure Silk Hood", s[4] == "Azure Silk Hood")
ok("300 is done", G.StepAt(197, 300) == nil)
ok("unknown profession", G.StepAt(999, 50) == nil)
-- repeated recipes pick the right block
i, s = G.StepAt(165, 140)
ok("Leatherworking 140: second Dark Leather Belt block", s[1] == 135 and s[4] == "Dark Leather Belt")

-- crafts left
ok("full step", G.CraftsLeft({ 100, 110, 10 }, 100) == 10)
ok("half done", G.CraftsLeft({ 100, 110, 10 }, 105) == 5)
ok("never zero", G.CraftsLeft({ 100, 110, 10 }, 109) == 1)
ok("no count", G.CraftsLeft({ 2, 20, nil }, 5) == nil)

-- tags
ok("now", G.Tag(197, 128, "Azure Silk Hood") == "now")
ok("matches the item name too, ignoring case and punctuation", G.Tag(197, 128, nil, "azure silk HOOD") == "now")
ok("next", G.Tag(197, 128, "Lesser Wizard's Robe") == "next")
ok("two steps ahead is next", G.Tag(197, 128, "Formal White Shirt") == "next")
ok("three ahead is nothing", G.Tag(197, 128, "Bolt of Mageweave") == nil)
ok("earlier steps are nothing", G.Tag(197, 128, "Woolen Cape") == nil)
ok("enchant names", G.Tag(333, 92, "Enchant Bracer - Minor Stamina") == "now")

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
