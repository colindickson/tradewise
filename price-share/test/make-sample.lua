-- Writes a fake Auctionator.lua the way WoW would: the current realm and others as
-- CBOR strings (packed with Auctionator's own LibCBOR), plus normal settings.
-- usage: lua5.1 make-sample.lua <LibCBOR.lua> <out file> <variant>
local libPath, out, variant = arg[1], arg[2], arg[3]
local LibCBOR = dofile(libPath)
local today = 2520 -- 2026-11-24 in Auctionator days
local function item(m, s, days, base)
  local it = { l = {}, h = {}, a = {}, m = m, s = s }
  for d = today - days + 1, today do
    it.h[tostring(d)] = base + (d % 7) * 100
    if d % 2 == 0 then it.l[tostring(d)] = base end
    it.a[tostring(d)] = 10 + d % 5
  end
  return it
end
local realmA, realmB
if variant == "colin" then
  realmA = { ["4306"] = item(3000, 1795500000, 10, 2800), ["4305"] = item(11500, 1795500000, 10, 11000), version = 2 }
  realmB = { ["2589"] = item(150, 1795400000, 5, 120), version = 2 }
else
  -- friend: older history for silk, a newer current price, and an item colin lacks
  local silk = item(2500, 1795600000, 20, 2000)
  realmA = { ["4306"] = silk, ["7048"] = item(39000, 1795600000, 14, 38000), version = 2 }
end
local f = assert(io.open(out, "wb"))
f:write('\nAUCTIONATOR_CONFIG = {\n["price_history_days"] = 21,\n["note"] = "keep me \\"quoted\\"",\n}\n')
f:write("AUCTIONATOR_PRICE_DATABASE = {\n[\"__dbversion\"] = 8,\n")
f:write("[\"Forever PvP Horde\"] = ", string.format("%q", LibCBOR:Serialize(realmA)), ",\n")
if realmB then f:write("[\"Forever PvE Alliance\"] = ", string.format("%q", LibCBOR:Serialize(realmB)), ",\n") end
f:write("}\nAUCTIONATOR_SHOPPING_LISTS = {\n{\n[\"name\"] = \"Mats\",\n[\"items\"] = {\n\"Silk Cloth\", -- [1]\n},\n}, -- [1]\n}\n")
f:close()
