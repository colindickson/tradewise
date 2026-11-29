-- Run: lua5.1 tests/test_gather.lua (from the craft-or-sell folder)
local G = dofile("Tradewise/Gather.lua")
local fails = 0
local function ok(name, cond, extra)
  if cond then print("ok   " .. name) else fails = fails + 1; print("FAIL " .. name .. " " .. tostring(extra or "")) end
end

-- loot lines, with the client's own format strings
local parse = G.LootParser("You receive loot: %s.", "You receive loot: %sx%d.")
local link = "|cffffffff|Hitem:2447::::::::20:::::|h[Peacebloom]|h|r"
local id, n = parse("You receive loot: " .. link .. "x3.")
ok("stack of 3", id == 2447 and n == 3, tostring(id) .. " " .. tostring(n))
id, n = parse("You receive loot: " .. link .. ".")
ok("single item", id == 2447 and n == 1)
ok("someone else's loot ignored", parse("Bob receives loot: " .. link .. ".") == nil)
local de = G.LootParser("Vous recevez le butin : %s.", "Vous recevez le butin : %sx%d.")
id, n = de("Vous recevez le butin : " .. link .. "x2.")
ok("other languages work from the client strings", id == 2447 and n == 2)

-- what counts
ok("cast decides", G.Classify(15, 0, "Fishing") == "Fishing")
ok("disenchant loot is not gathering", G.Classify(7, 12, false) == nil)
ok("herb without a cast", G.Classify(7, 9, nil) == "Herbalism")
ok("ore without a cast", G.Classify(7, 7, nil) == "Mining")
ok("leather without a cast", G.Classify(7, 6, nil) == "Skinning")
ok("cloth only with the mobs option", G.Classify(7, 5, nil) == nil and G.Classify(7, 5, nil, true) == "Mobs")
ok("gear is never gathering", G.Classify(4, 1, nil, true) == nil)

-- sessions: nodes and background active time
local s = G.NewSession(1000)
G.Add(s, 2447, 3, "Herbalism", true, 1000)
G.Add(s, 2452, 1, "Herbalism", false, 1001)   -- bonus herb, same node
G.Add(s, 2770, 2, "Mining", true, 1060)
G.Add(s, 2770, 1, "Mining", true, 2000)        -- after a 15 minute break
ok("three nodes", s.nodes == 3, s.nodes)
ok("per profession", s.byProf.Herbalism == 1 and s.byProf.Mining == 2)
ok("items add up", s.items[2770] == 3 and s.items[2447] == 3)
ok("active time skips the break", s.active == G.FIRST + 60 + G.FIRST, s.active)
ok("background elapsed is active time", G.Elapsed(s, 99999) == s.active)
local farm = G.NewSession(1000); farm.kind = "farm"; farm.paused = 300
ok("farming elapsed is wall clock minus pauses", G.Elapsed(farm, 4600) == 3300)
farm.pausedAt = 2000
ok("paused clock stands still", G.Elapsed(farm, 9999) == 700)

-- long-term average
local pts = {}
for d = 1, 30 do table.insert(pts, { day = d, price = 100 }) end
pts[15].price = 2000   -- one silly day
local avg, used = G.Average(pts, 30, 30)
ok("outlier day ignored", avg == 100 and used == 30, tostring(avg) .. " " .. tostring(used))
pts[3].price, pts[9].price, pts[21].price = 250, 250, 250 -- odd days at 2.5x, inside the old 3x filter
avg = G.Average(pts, 30, 30)
ok("odd days at 2.5x don't pull the typical price up", avg == 100, avg)
pts[3].price, pts[9].price, pts[21].price = 100, 100, 100
avg, used = G.Average(pts, 7, 30)
ok("window keeps the last 7 days", used == 7, used)
ok("no data", G.Average({}, 30, 30) == nil)

-- valuing: AH prices lose the cut, vendor prices don't
local total, rows = G.Value({ [1] = 10, [2] = 4, [3] = 2 }, function(i)
  if i == 1 then return 100, "avg", 21 elseif i == 2 then return 50, "vendorsell" end
end, 0.05)
ok("total after cut", math.abs(total - (950 + 200)) < 1e-9, total)
ok("sorted by value", rows[1].itemID == 1 and rows[2].itemID == 2 and rows[3].value == 0)
ok("per hour", G.PerHour(1000, 1800) == 2000 and G.PerHour(1000, 30) == nil)
ok("durations", G.Duration(3725) == "1h 02m" and G.Duration(125) == "2m 05s" and G.Duration(9) == "9s")

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
