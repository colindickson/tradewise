-- "Will it sell?": your own auction results, and a rough market sale rate.
--
-- Your log (per character, ns.db.sales[Name-Realm]):
--   posts  = { { t, itemID, qty, deposit, left, dur, ask, closed } }  recorded when you post
--            an auction; dur = seconds it runs, ask = the auction price per unit when you
--            posted, closed = when its last unit sold or came back
--   events = { { t, kind, itemID, qty, money, deposit, bid, ask } }  kind = "sold" | "expired" |
--            "cancelled"; bid = what the buyer paid (before the cut), ask = the auction price
--            per unit when you posted the units that sold
--   seen   = { { t, key } }                           mails already counted
-- Sales, expiries and cancellations are read from the auction house mail in your
-- inbox (each mail counted once). A deposit is lost when an auction expires or
-- you cancel it; it is refunded with the sale otherwise.
--
-- Market rate: Auctionator saves how many were on sale each day you scanned. When
-- that number drops from one scan day to the next, listings left the market (sold,
-- expired or cancelled), minus whatever was newly posted. New postings hide sales and
-- days the item sold out are missing, so it usually reads low; it's a rough guide, and
-- the addon prefers your own sales once you have a few. You only get part of the
-- market's sales: your share of what's listed (or an assumed share when you have
-- nothing listed, set in Options).
local _, ns = ...
local Sales = {}
ns.Sales = Sales

local DAY = 86400
local WINDOW = 14            -- days of history used for rates
local DEFAULT_DUR = 2 * DAY  -- how long a posting runs when we don't know (the longest)
local MIN_REALIZED = 3       -- sales needed before the realised price is used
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
-- deposits paid on them are known. t: when it happened (marks emptied postings closed).
-- Returns the deposit that was lost and the units matched to a posting.
function Sales.Resolve(posts, itemID, qty, t)
  local lost, need = 0, qty
  for _, p in ipairs(posts) do
    if need <= 0 then break end
    if p.itemID == itemID and (p.left or 0) > 0 then
      local take = math.min(p.left, need)
      lost = lost + (p.deposit or 0) * take / p.qty
      p.left = p.left - take
      if p.left <= 0 and t then p.closed = t end
      need = need - take
    end
  end
  return lost, qty - need   -- deposit lost, units matched to a posting
end

-- Consume a sale against open postings (its deposit came back with the sale).
-- Returns the average asking price per unit of the matched units (nil when any matched
-- posting has no recorded ask) and the units matched.
local function consume(posts, itemID, qty, t)
  local need, askSum, matched, allAsk = qty, 0, 0, true
  for _, p in ipairs(posts) do
    if need <= 0 then break end
    if p.itemID == itemID and (p.left or 0) > 0 then
      local take = math.min(p.left, need)
      p.left = p.left - take
      if p.left <= 0 and t then p.closed = t end
      if p.ask then askSum = askSum + p.ask * take else allAsk = false end
      matched = matched + take
      need = need - take
    end
  end
  return (matched > 0 and allAsk) and askSum / matched or nil, matched
end
Sales.Consume = consume

-- Days within the last `days` on which you had the item listed: the union of your
-- postings' running times (from posting until it ran out, sold out or came back).
function Sales.Exposure(posts, itemID, now, days)
  days = days or WINDOW
  local since = now - days * DAY
  local spans = {}
  for _, p in ipairs(posts or {}) do
    if p.itemID == itemID then
      local stop = math.min(p.closed or (p.t + (p.dur or DEFAULT_DUR)), p.t + (p.dur or DEFAULT_DUR), now)
      local start = math.max(p.t, since)
      if stop > start then table.insert(spans, { start, stop }) end
    end
  end
  table.sort(spans, function(a, b) return a[1] < b[1] end)
  local total, curA, curB = 0, nil, nil
  for _, sp in ipairs(spans) do
    if curB and sp[1] <= curB then curB = math.max(curB, sp[2])
    else
      if curB then total = total + (curB - curA) end
      curA, curB = sp[1], sp[2]
    end
  end
  if curB then total = total + (curB - curA) end
  return total / DAY
end

-- Your results for one item over the last `days`.
--   sold, expired, cancelled: units; outcomes: all three; ran: sold + expired
--   perDay: units sold per day you had it listed (per day of the window, or since your
--     first result, when your postings aren't known)
--   listedDays: days you had it listed (when posts are given)
--   sellThrough: sold / (sold + expired). A cancel isn't counted as a failed sale:
--     cancelling to repost under an undercut is normal play. Its deposit still counts.
--   depositLost: copper lost to expiries and cancels; lossPerSale: that, per unit sold
--   gross: copper received from sales (after the cut)
-- posts: your postings (optional), for the time listed.
function Sales.Stats(events, itemID, now, days, posts)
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
  s.outcomes = s.sold + s.expired + s.cancelled
  s.ran = s.sold + s.expired
  s.sellThrough = s.ran > 0 and s.sold / s.ran or nil
  -- Sales per day you had it listed: the wait before your first sale counts, days with
  -- nothing listed don't. Without postings, the whole window or since your first result
  -- if that's more recent. At least 1 day either way, so a single sale this morning
  -- isn't "100 a day".
  local listed = posts and Sales.Exposure(posts, itemID, now, days) or 0
  local span
  if listed > 0 then
    s.listedDays = listed
    span = math.max(1, listed)
  else
    span = s.first and math.max(1, math.min(days, (now - s.first) / DAY)) or days
  end
  s.perDay = s.sold / span
  s.lossPerSale = s.sold > 0 and s.depositLost / s.sold or nil
  return s
end

-- Expected deposit lost per unit sold, from your own auctions: what you actually lost per
-- sale once you've sold a few; otherwise, from a posting's deposit per unit and your
-- sell-through p, deposit x (1 - p) / p (each sale takes 1/p listings on average, and
-- the other (1 - p)/p expire and lose their deposit). nil when there's too little to go on.
function Sales.RelistCost(stats, depositPerUnit)
  if not stats then return nil end
  if stats.sold >= 3 and stats.lossPerSale then return stats.lossPerSale end
  local p = stats.sellThrough
  if depositPerUnit and p and p > 0 and stats.ran >= 3 then
    return depositPerUnit * math.min(10, (1 - p) / p)
  end
  return nil
end

-- What your sales actually fetched, as a share of the auction price when you posted
-- them (undercuts, and buyers who pay less than the cheapest listing you saw): the
-- median over sales that know both. Returns the ratio (kept within 0.5-1.5) and the
-- number of sales, or nil when there are fewer than MIN_REALIZED.
function Sales.Realization(events, itemID, now, days)
  local since = now - (days or 30) * DAY
  local ratios = {}
  for _, e in ipairs(events) do
    if e.itemID == itemID and e.kind == "sold" and e.t >= since and e.bid and e.ask and e.ask > 0 and (e.qty or 0) > 0 then
      table.insert(ratios, (e.bid / e.qty) / e.ask)
    end
  end
  if #ratios < MIN_REALIZED then return nil, #ratios end
  table.sort(ratios)
  local n = #ratios
  local med = n % 2 == 1 and ratios[(n + 1) / 2] or (ratios[n / 2] + ratios[n / 2 + 1]) / 2
  return math.max(0.5, math.min(1.5, med)), n
end

-- Your share of the market's sales: your units listed over everything listed.
-- Returns the share and whether it was assumed (nothing of yours listed, or no count).
function Sales.Share(listed, available, assumed)
  if listed and listed > 0 and available and available > 0 then
    return math.min(1, listed / math.max(available, listed)), false
  end
  return assumed or 0.25, true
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

-- How fast you can expect to sell an item, and what expiries cost you.
--   perDay, source ("you" | "market"), and your stats in .mine
--   market: marketPerDay (everyone's), share (yours of it), shareAssumed
--   relist: expected deposit lost per unit sold (Sales.RelistCost), or nil
function Sales.Rate(itemID)
  local now = time()
  local l = log()
  local mine = Sales.Stats(l.events, itemID, now, nil, l.posts)
  local r = { mine = mine }
  if mine.sold >= 3 then
    r.perDay, r.source = mine.perDay, "you"
  else
    local today = math.floor((now - SCAN_DAY_0) / DAY)
    local pts = marketPoints(itemID)
    local rate = Sales.MarketRate(pts, today)
    if rate then
      local available = pts[#pts] and pts[#pts].qty -- MarketRate sorted them by day
      r.share, r.shareAssumed = Sales.Share(Sales.Listed(itemID), available, ns.db and ns.db.marketShare)
      r.marketPerDay = rate
      r.perDay, r.source = rate * r.share, "market"
    end
  end
  -- deposit per unit on your most recent posting of it, for the relist cost estimate
  local dep
  for i = #l.posts, 1, -1 do
    local p = l.posts[i]
    if p.itemID == itemID and (p.qty or 0) > 0 then dep = (p.deposit or 0) / p.qty; break end
  end
  r.relist = Sales.RelistCost(mine, dep)
  return r
end

-- Your realised price ratio for an item (Sales.Realization over the last 30 days).
function Sales.Realized(itemID)
  return Sales.Realization(log().events, itemID, time(), 30)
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

-- dur: seconds the auction runs (optional). The auction price at posting time is saved
-- as the ask, to compare with what the sale actually fetched.
function Sales.RecordPost(itemID, qty, deposit, dur)
  if not itemID or not qty or qty <= 0 then return end
  local l = log()
  local ask
  if ns.Prices and ns.Prices.Get then
    local ok, price, source = pcall(ns.Prices.Get, itemID)
    if ok and source == "ah" then ask = price end
  end
  table.insert(l.posts, { t = time(), itemID = itemID, qty = qty, left = qty, deposit = deposit or 0, dur = dur, ask = ask })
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
    local _, _, _, subject, money, _, daysLeft = GetInboxHeaderInfo(i)
    if subject and daysLeft then
      local sent = time() - (MAIL_DAYS - daysLeft) * DAY
      for kind, pat in pairs(pats) do
        local what = pat and subject:match(pat)
        if what then
          local name, n = nameAndCount(what)
          local key = kind .. "|" .. subject .. "|" .. tostring(money or 0)
          if not already(l, key, sent, used) then
            local qty, itemID, bid = n or 1, nil, nil
            if kind == "sold" then
              if GetInboxInvoiceInfo then
                -- invoiceType, itemName, playerName, bid, buyout, deposit, consignment,
                -- moneyDelay, etaHour, etaMin, count
                local ok, invType, itemName, _, invBid, _, _, _, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
                if ok and invType == "seller" then
                  if itemName then name = itemName end
                  if count and count > 0 then qty = count end
                  if type(invBid) == "number" and invBid > 0 then bid = invBid end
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
              if kind == "sold" then ev.bid, ev.ask = bid, consume(l.posts, itemID, qty, sent)
              else ev.deposit = Sales.Resolve(l.posts, itemID, qty, sent) end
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

-- Seconds an auction runs, from the duration the game passed: the modern enum (1 = 12h,
-- 2 = 24h, 3 = 48h), hours (12, 24, 48) or minutes (720, 1440, 2880) from the older
-- auction house. nil when unknown.
local function durationOf(d)
  d = tonumber(d)
  if not d then return nil end
  if d >= 1 and d <= 3 then return ({ 12, 24, 48 })[d] * 3600 end
  if d == 12 or d == 24 or d == 48 then return d * 3600 end
  if d >= 60 then return d * 60 end
  return nil
end
Sales.DurationOf = durationOf

local sellSlot -- older auction house: what's in the sell slot
local function hookPosting()
  local AH = C_AuctionHouse
  if AH and AH.PostItem and not Sales.hookedItem then
    Sales.hookedItem = true
    hooksecurefunc(AH, "PostItem", function(item, duration, quantity)
      quantity = quantity or 1
      Sales.RecordPost(idFromLocation(item), quantity, depositOf(AH.CalculateItemDeposit, item, duration, quantity), durationOf(duration))
    end)
  end
  if AH and AH.PostCommodity and not Sales.hookedCommodity then
    Sales.hookedCommodity = true
    hooksecurefunc(AH, "PostCommodity", function(item, duration, quantity)
      local itemID = idFromLocation(item)
      Sales.RecordPost(itemID, quantity or 1, depositOf(AH.CalculateCommodityDeposit, itemID, duration, quantity), durationOf(duration))
    end)
  end
  if PostAuction and not Sales.hookedLegacy then
    Sales.hookedLegacy = true
    hooksecurefunc("PostAuction", function(_, _, runTime, stackSize, numStacks)
      if not sellSlot then return end
      local qty = (stackSize or sellSlot.count or 1) * (numStacks or 1)
      Sales.RecordPost(sellSlot.itemID, qty, (sellSlot.deposit[runTime or 0] or 0) * qty, durationOf(runTime))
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
