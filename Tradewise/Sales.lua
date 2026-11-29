-- "Will it sell?": your own auction results, and a rough market sale rate.
--
-- Your log (per character, ns.db.sales[Name-Realm]):
--   posts  = { { t, itemID, qty, deposit, left } }   recorded when you post an auction
--   events = { { t, kind, itemID, qty, money, deposit } }  kind = "sold" | "expired" | "cancelled"
--   seen   = { { t, key } }                           mails already counted
-- Sales, expiries and cancellations are read from the auction house mail in your
-- inbox (each mail counted once). A deposit is lost when an auction expires or
-- you cancel it; it is refunded with the sale otherwise.
--
-- Market rate: Auctionator saves how many were on sale each day you scanned. When
-- that number drops from one scan day to the next, listings left the market (sold,
-- expired or cancelled), minus whatever was newly posted. It's a rough guide, so the
-- addon prefers your own sales once you have a few.
local _, ns = ...
local Sales = {}
ns.Sales = Sales

local DAY = 86400
local WINDOW = 14            -- days of history used for rates
local KEEP = 120             -- days of log kept
local MAIL_DAYS = 30         -- auction house mail lasts 30 days

local function log()
  local l = ns.CharTable("sales")
  l.posts = l.posts or {}
  l.events = l.events or {}
  l.seen = l.seen or {}
  return l
end
Sales.Log = log

---------------------------------------------------------------------------
-- pure calculations (tested outside the game)
---------------------------------------------------------------------------

-- Match an expiry/cancel against your oldest open postings of that item, so the
-- deposits paid on them are known. Returns the deposit that was lost.
function Sales.Resolve(posts, itemID, qty)
  local lost, need = 0, qty
  for _, p in ipairs(posts) do
    if need <= 0 then break end
    if p.itemID == itemID and (p.left or 0) > 0 then
      local take = math.min(p.left, need)
      lost = lost + (p.deposit or 0) * take / p.qty
      p.left = p.left - take
      need = need - take
    end
  end
  return lost, qty - need   -- deposit lost, units matched to a posting
end

-- Consume a sale against open postings (its deposit came back with the sale).
local function consume(posts, itemID, qty)
  local need = qty
  for _, p in ipairs(posts) do
    if need <= 0 then break end
    if p.itemID == itemID and (p.left or 0) > 0 then
      local take = math.min(p.left, need)
      p.left = p.left - take
      need = need - take
    end
  end
end
Sales.Consume = consume

-- Your results for one item over the last `days`.
--   sold, expired, cancelled: units
--   perDay: units sold per day; sellThrough: sold / (sold + expired + cancelled)
--   depositLost: copper lost to expiries and cancels; lossPerSale: that, per unit sold
--   gross: copper received from sales (after the cut)
function Sales.Stats(events, itemID, now, days)
  days = days or WINDOW
  local since = now - days * DAY
  local s = { sold = 0, expired = 0, cancelled = 0, depositLost = 0, gross = 0, first = nil }
  for _, e in ipairs(events) do
    if e.itemID == itemID and e.t >= since then
      if e.kind == "sold" then s.sold = s.sold + e.qty; s.gross = s.gross + (e.money or 0)
      elseif e.kind == "expired" then s.expired = s.expired + e.qty; s.depositLost = s.depositLost + (e.deposit or 0)
      elseif e.kind == "cancelled" then s.cancelled = s.cancelled + e.qty; s.depositLost = s.depositLost + (e.deposit or 0) end
      if not s.first or e.t < s.first then s.first = e.t end
    end
  end
  local outcomes = s.sold + s.expired + s.cancelled
  s.outcomes = outcomes
  s.sellThrough = outcomes > 0 and s.sold / outcomes or nil
  -- rate over the whole window, or since your first result if that's more recent
  -- (at least 1 day, so a single sale this morning isn't "100 a day")
  local span = s.first and math.max(1, math.min(days, (now - s.first) / DAY)) or days
  s.perDay = s.sold / span
  s.lossPerSale = s.sold > 0 and s.depositLost / s.sold or nil
  return s
end

-- Rough market rate from daily quantities on sale: { {day, qty}, ... } in any order.
-- Returns units leaving the market per day, and how many day-to-day steps it used.
function Sales.MarketRate(points, today, days)
  days = days or WINDOW
  table.sort(points, function(a, b) return a.day < b.day end)
  local gone, steps = 0, 0
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    if b.day > today - days and b.day - a.day <= 3 then -- skip long gaps between scans
      gone = gone + math.max(0, a.qty - b.qty) / (b.day - a.day)
      steps = steps + 1
    end
  end
  if steps < 4 then return nil, steps end
  return gone / steps, steps
end

-- Lua pattern from a game format string like "Auction expired: %s".
function Sales.PatternFrom(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end

---------------------------------------------------------------------------
-- in-game: rates for the panel and the Best crafts window
---------------------------------------------------------------------------
local SCAN_DAY_0 = time({ year = 2020, month = 1, day = 1, hour = 0 })

local function marketPoints(itemID)
  local db = Auctionator and Auctionator.Database
  if not (db and db.GetPriceHistory) then return {} end
  local ok, entries = pcall(db.GetPriceHistory, db, tostring(itemID))
  if not ok or type(entries) ~= "table" then return {} end
  local pts = {}
  for _, e in ipairs(entries) do
    local day, qty = tonumber(e.rawDay), tonumber(e.available)
    if day and qty then table.insert(pts, { day = day, qty = qty }) end
  end
  return pts
end

-- How fast an item sells, and what expiries cost you.
--   perDay, source ("you" | "market"), and your stats in .mine
function Sales.Rate(itemID)
  local now = time()
  local mine = Sales.Stats(log().events, itemID, now)
  local r = { mine = mine }
  if mine.sold >= 3 then
    r.perDay, r.source = mine.perDay, "you"
  else
    local today = math.floor((now - SCAN_DAY_0) / DAY)
    local rate = Sales.MarketRate(marketPoints(itemID), today)
    if rate then r.perDay, r.source = rate, "market" end
  end
  return r
end

-- Units of an item you have listed right now: from the auction house's list of your
-- auctions when you last had it open, otherwise from your open postings.
function Sales.Listed(itemID)
  local l = log()
  if l.owned and l.owned.t and time() - l.owned.t < 2 * DAY then
    return l.owned.items[itemID] or 0
  end
  local n = 0
  for _, p in ipairs(l.posts) do
    if p.itemID == itemID and (p.left or 0) > 0 and time() - p.t < 3 * DAY then n = n + p.left end
  end
  return n
end

---------------------------------------------------------------------------
-- in-game: recording
---------------------------------------------------------------------------
local function prune(l)
  local cut = time() - KEEP * DAY
  for _, list in ipairs({ l.posts, l.events }) do
    for i = #list, 1, -1 do if list[i].t < cut then table.remove(list, i) end end
  end
  local seenCut = time() - (MAIL_DAYS + 5) * DAY
  for i = #l.seen, 1, -1 do if l.seen[i].t < seenCut then table.remove(l.seen, i) end end
end

function Sales.RecordPost(itemID, qty, deposit)
  if not itemID or not qty or qty <= 0 then return end
  local l = log()
  table.insert(l.posts, { t = time(), itemID = itemID, qty = qty, left = qty, deposit = deposit or 0 })
  prune(l)
end

-- Item IDs by name, for sale mails (which only carry the item's name).
local function idByName(name)
  for _, r in pairs(ns.db.recipes) do
    if r.outItemID and C_Item.GetItemInfo(r.outItemID) == name then return r.outItemID end
    for _, rg in ipairs(r.reagents) do
      if C_Item.GetItemInfo(rg.itemID) == name then return rg.itemID end
    end
  end
  local l = log()
  for i = #l.posts, 1, -1 do
    if C_Item.GetItemInfo(l.posts[i].itemID) == name then return l.posts[i].itemID end
  end
  return nil
end

-- Was this mail counted on an earlier visit? Two identical mails (same item, same
-- money, sent close together) each need their own record, so a record can only
-- vouch for one mail per inbox read (`used`).
local function already(l, key, sent, used)
  for i, s in ipairs(l.seen) do
    if not used[i] and s.key == key and math.abs(s.t - sent) < 3 * 3600 then used[i] = true; return true end
  end
  return false
end

local patterns
local function mailPatterns()
  if patterns then return patterns end
  patterns = {
    sold = Sales.PatternFrom(AUCTION_SOLD_MAIL_SUBJECT or "Auction successful: %s"),
    expired = Sales.PatternFrom(AUCTION_EXPIRED_MAIL_SUBJECT or "Auction expired: %s"),
    cancelled = Sales.PatternFrom(AUCTION_REMOVED_MAIL_SUBJECT or "Auction cancelled: %s"),
  }
  return patterns
end

local function nameAndCount(s)
  local name, n = s:match("^(.-)%s*%((%d+)%)$")
  if name then return name, tonumber(n) end
  return s, nil
end

-- Read the inbox and record auction results not seen before.
function Sales.ScanInbox()
  if not (GetInboxNumItems and GetInboxHeaderInfo) then return 0 end
  local l = log()
  local pats = mailPatterns()
  local added, used = 0, {}
  for i = 1, GetInboxNumItems() do
    local _, _, sender, subject, money, _, daysLeft = GetInboxHeaderInfo(i)
    if subject and daysLeft then
      local sent = time() - (MAIL_DAYS - daysLeft) * DAY
      for kind, pat in pairs(pats) do
        local what = pat and subject:match(pat)
        if what then
          local name, n = nameAndCount(what)
          local key = kind .. "|" .. subject .. "|" .. tostring(money or 0)
          if not already(l, key, sent, used) then
            local qty, itemID = n or 1, nil
            if kind == "sold" then
              if GetInboxInvoiceInfo then
                local ok, invType, itemName, _, _, _, _, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
                if ok and invType == "seller" then
                  if itemName then name = itemName end
                  if count and count > 0 then qty = count end
                end
              end
              itemID = idByName(name)
            elseif GetInboxItem then
              local ok, iname, iid, _, count = pcall(GetInboxItem, i, 1)
              if ok then
                itemID = iid or idByName(iname or name)
                if count and count > 0 then qty = count end
              end
            end
            itemID = itemID or idByName(name)
            table.insert(l.seen, { t = sent, key = key })
            used[#l.seen] = true
            if itemID then
              local ev = { t = sent, kind = kind, itemID = itemID, qty = qty, money = (kind == "sold") and (money or 0) or nil }
              if kind == "sold" then consume(l.posts, itemID, qty)
              else ev.deposit = Sales.Resolve(l.posts, itemID, qty) end
              table.insert(l.events, ev)
              added = added + 1
            end
          end
          break
        end
      end
    end
  end
  if added > 0 then prune(l); ns.Fire("REFRESH") end
  return added
end

-- Your auctions as the auction house lists them.
function Sales.SnapshotOwned()
  local items, ok = {}, false
  if C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions then
    ok = pcall(function()
      for i = 1, C_AuctionHouse.GetNumOwnedAuctions() do
        local a = C_AuctionHouse.GetOwnedAuctionInfo(i)
        -- status 0 = still on sale (1 = sold, waiting for the mail)
        if a and a.itemKey and (a.status == nil or a.status == 0) then
          items[a.itemKey.itemID] = (items[a.itemKey.itemID] or 0) + (a.quantity or 1)
        end
      end
    end)
  elseif GetNumAuctionItems and GetAuctionItemInfo then
    ok = pcall(function()
      for i = 1, GetNumAuctionItems("owner") do
        local info = { GetAuctionItemInfo("owner", i) }
        local count, saleStatus, itemID = info[3], info[16], info[17]
        if itemID and saleStatus ~= 1 then items[itemID] = (items[itemID] or 0) + (count or 1) end
      end
    end)
  end
  if ok then log().owned = { t = time(), items = items } end
end

---------------------------------------------------------------------------
-- hooks and events
---------------------------------------------------------------------------
local function depositOf(fn, ...)
  if not fn then return 0 end
  local ok, d = pcall(fn, ...)
  return ok and tonumber(d) or 0
end

local function idFromLocation(item)
  if not (item and C_Item and C_Item.GetItemID) then return nil end
  local ok, id = pcall(C_Item.GetItemID, item)
  return ok and tonumber(id) or nil
end

local sellSlot -- older auction house: what's in the sell slot
local function hookPosting()
  local AH = C_AuctionHouse
  if AH and AH.PostItem and not Sales.hookedItem then
    Sales.hookedItem = true
    hooksecurefunc(AH, "PostItem", function(item, duration, quantity)
      quantity = quantity or 1
      Sales.RecordPost(idFromLocation(item), quantity, depositOf(AH.CalculateItemDeposit, item, duration, quantity))
    end)
  end
  if AH and AH.PostCommodity and not Sales.hookedCommodity then
    Sales.hookedCommodity = true
    hooksecurefunc(AH, "PostCommodity", function(item, duration, quantity)
      local itemID = idFromLocation(item)
      Sales.RecordPost(itemID, quantity or 1, depositOf(AH.CalculateCommodityDeposit, itemID, duration, quantity))
    end)
  end
  if PostAuction and not Sales.hookedLegacy then
    Sales.hookedLegacy = true
    hooksecurefunc("PostAuction", function(_, _, runTime, stackSize, numStacks)
      if not sellSlot then return end
      local qty = (stackSize or sellSlot.count or 1) * (numStacks or 1)
      Sales.RecordPost(sellSlot.itemID, qty, (sellSlot.deposit[runTime or 0] or 0) * qty)
    end)
  end
end

-- Older auction house: remember the item and its deposits while it sits in the sell slot.
local function readSellSlot()
  if not GetAuctionSellItemInfo then return end
  local r = { GetAuctionSellItemInfo() }
  if not r[1] then sellSlot = nil; return end
  sellSlot = { itemID = r[10], count = r[3], deposit = {} }
  local calc = CalculateAuctionDeposit or GetAuctionDeposit
  for _, rt in ipairs({ 1, 2, 3, 12, 24, 48, 720, 1440, 2880 }) do
    sellSlot.deposit[rt] = depositOf(calc, rt, r[3] or 1, 1) / math.max(1, r[3] or 1)
  end
end

local f = CreateFrame("Frame")
ns.SafeRegister(f, "MAIL_SHOW", "MAIL_INBOX_UPDATE", "OWNED_AUCTIONS_UPDATED", "AUCTION_OWNED_LIST_UPDATE",
  "AUCTION_HOUSE_SHOW", "NEW_AUCTION_UPDATE")
f:SetScript("OnEvent", function(_, event)
  if event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
    Sales.ScanInbox()
  elseif event == "NEW_AUCTION_UPDATE" then
    pcall(readSellSlot)
  elseif event == "AUCTION_HOUSE_SHOW" then
    hookPosting()
    if C_AuctionHouse and C_AuctionHouse.QueryOwnedAuctions then pcall(C_AuctionHouse.QueryOwnedAuctions, {}) end
  else
    Sales.SnapshotOwned()
  end
end)
ns.On("READY", hookPosting)
