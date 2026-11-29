-- Loads the merged file like WoW would and checks the result.
local LibCBOR = dofile(arg[1])
dofile(arg[2])
local db = AUCTIONATOR_PRICE_DATABASE
assert(db.__dbversion == 8)
assert(AUCTIONATOR_CONFIG.note == 'keep me "quoted"', "other variables untouched")
assert(AUCTIONATOR_SHOPPING_LISTS[1].items[1] == "Silk Cloth", "shopping lists untouched")
local pvp = db["Forever PvP Horde"]
assert(type(pvp) == "table", "merged realm is a plain table")
assert(pvp.version == 2)
local silk = pvp["4306"]
-- friend's silk scan (s=1795600000) is newer than colin's, so its current price wins
assert(silk.m == 2500 and silk.s == 1795600000, "newest current price wins, got " .. tostring(silk.m))
local n = 0; for _ in pairs(silk.h) do n = n + 1 end
assert(n == 20, "silk should have 20 days (friend 20, colin 10 overlapping), got " .. n)
-- day 2520: colin h = 2800 + 0*100 = 2800, l = 2800 (even day); friend h = 2000, l = 2000
assert(silk.h["2520"] == 2800, "highest low = max of both: " .. tostring(silk.h["2520"]))
assert(silk.l["2520"] == 2000, "lowest low = min of both: " .. tostring(silk.l["2520"]))
assert(pvp["4305"] and pvp["7048"], "items from both people")
assert(pvp["7048"].m == 39000)
-- the PvE Alliance realm was only colin's; still a table with his item
assert(db["Forever PvE Alliance"]["2589"].m == 150)
-- Auctionator's own GetPriceHistory logic on the result
local results = {}
for day in pairs(silk.h) do table.insert(results, { day = day, min = silk.l[day] or silk.h[day], max = silk.h[day] }) end
for _, e in ipairs(results) do assert(e.min <= e.max) end
-- Re-pack with LibCBOR like Auctionator does on logout, and unpack again
local packed = LibCBOR:Serialize(pvp)
local back = LibCBOR:Deserialize(packed)
assert(back["4306"].h["2520"] == 2800)
print("MERGED FILE CHECK PASSED")
