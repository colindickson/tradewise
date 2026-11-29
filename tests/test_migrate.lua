-- Renamed from Craft or Sell: the old saved data moves to TradewiseDB once.
-- Run from the craft-or-sell folder: lua5.1 tests/test_migrate.lua
local handler
CreateFrame = function() return { RegisterEvent = function() end, UnregisterEvent = function() end,
  SetScript = function(_, _, fn) handler = fn end } end
SlashCmdList = {}
local printed = {}
print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
local function load(db, old)
  TradewiseDB, CraftOrSellDB = db, old
  local ns = {}
  assert(loadfile("Tradewise/Core.lua"))("Tradewise", ns)
  handler({ UnregisterEvent = function() end }, "ADDON_LOADED", "Tradewise")
  return ns
end
local ok = true
local function check(name, cond) io.write((cond and "ok   " or "FAIL ") .. name .. "\n"); ok = ok and cond end

local ns = load(nil, { cut = 0.15, overrides = { [4306] = 123 }, queue = { ["Me-Realm"] = { [1] = 2 } } })
check("old data taken over", TradewiseDB.cut == 0.15 and TradewiseDB.overrides[4306] == 123 and TradewiseDB.queue["Me-Realm"][1] == 2)
check("new defaults filled in", TradewiseDB.bagMarks == true and TradewiseDB.profTab == true)
check("says so once in chat", printed[#printed]:find("now Tradewise") ~= nil)
printed = {}
load({ cut = 0.05, recipes = {} }, { cut = 0.15 })
check("existing Tradewise data is never replaced", TradewiseDB.cut == 0.05 and #printed == 0)
load(nil, nil)
check("fresh install starts clean", TradewiseDB.cut == 0.05)
print = io.write
io.write(ok and "ALL PASSED\n" or "FAILED\n")
os.exit(ok and 0 or 1)
