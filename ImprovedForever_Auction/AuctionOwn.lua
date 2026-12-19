-- The player's own auctions (Auction.lua's prices kept per house): how
-- many of an item were posted, sold, expired, cancelled, what the sales
-- asked, what those that didn't sell lost; A.Own(itemID),
-- A.OwnSoldDays(itemID, house), A.Sales(days); what was bought: A.Spend.
local IF = ImprovedForever

local A = IF.Auction
local AH = C_AuctionHouse
local Store, Today, AT_LEAST = A.Store, A.Today, A.AT_LEAST

---------------------------------------------------------------------------
-- The player's own auctions per house, in units, from their auctions as
-- the house lists them (asked as it opens): one seen up is posted; gone
-- after its end, expired; cancelled here, cancelled. Sold: what left the
-- auctions up before their end (fewer left, gone early, turned Sold) or
-- what came up as Sold, whichever is more: the server shows a part sold
-- as a Sold auction of its own, each counted once. One gone that comes
-- back (the list in parts) is taken back up, its count undone.
-- Kept: mine[auctionID] = "itemID:quantity:endsAt:state:unit(:how:goneAt)"
-- (state 0: up, 1: a Sold one, counted; g: gone, counted as how),
-- own[itemID] = "posted:sold:expired:cancelled:last" (last: the last
-- sale's unit price, 0: none known), mineSold[itemID][day] =
-- "units:copper" (what the sales asked, before the cut),
-- mineLost[itemID][day] = "expired:cancelled:copper" (units, the deposits
-- lost with them), mineBought[itemID][day] = "units:copper" (what was
-- paid for purchases here), deposits[auctionID] = copper a unit (posted this
-- session; others: not known, left out)
---------------------------------------------------------------------------
local SOLD = Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
local POSTED, BOUGHT, EXPIRED, CANCELLED, LAST = 1, 2, 3, 4, 5
local GONE_KEPT = 300   -- seconds a gone one is kept, in case it comes back

-- n more of what (negative: taken back; LAST: set to n)
local function Count(prices, itemID, what, n)
    prices.own = prices.own or {}
    local c = { strsplit(":", prices.own[itemID] or "0:0:0:0:0") }
    for i = 1, LAST do c[i] = tonumber(c[i]) or 0 end
    c[what] = what == LAST and n or math.max(0, c[what] + n)
    prices.own[itemID] = table.concat(c, ":")
end

-- units sold for copper (negative units: taken back), in the item's days too
local function Earn(prices, itemID, units, copper)
    Count(prices, itemID, BOUGHT, units)
    if copper <= 0 then return end
    if units > 0 then Count(prices, itemID, LAST, math.floor(copper / units)) end
    prices.mineSold = prices.mineSold or {}
    local days = prices.mineSold[itemID] or {}
    prices.mineSold[itemID] = days
    local u, cp = strsplit(":", days[Today()] or "0:0")
    u, cp = math.max(0, tonumber(u) + units), math.max(0, tonumber(cp) + (units < 0 and -copper or copper))
    days[Today()] = u > 0 and (u .. ":" .. cp) or nil
end

-- units bought for the copper paid, in the item's days
function A.Spend(itemID, units, copper)
    if not (units and copper) or units <= 0 then return end
    local prices = Store()
    prices.mineBought = prices.mineBought or {}
    local days = prices.mineBought[itemID] or {}
    prices.mineBought[itemID] = days
    local u, cp = strsplit(":", days[Today()] or "0:0")
    days[Today()] = (tonumber(u) + units) .. ":" .. (tonumber(cp) + copper)
end

-- units expired or cancelled (what; negative: taken back), each with its deposit lost, in the item's days too
local function Lose(prices, itemID, what, units, deposit)
    Count(prices, itemID, what, units)
    prices.mineLost = prices.mineLost or {}
    local days = prices.mineLost[itemID] or {}
    prices.mineLost[itemID] = days
    local d = { strsplit(":", days[Today()] or "0:0:0") }
    for i, more in ipairs({ what == EXPIRED and units or 0, what == CANCELLED and units or 0,
        math.floor(units * (deposit or 0) + 0.5) }) do
        d[i] = math.max(0, (tonumber(d[i]) or 0) + more)
    end
    days[Today()] = d[1] + d[2] > 0 and table.concat(d, ":") or nil
end

-- The last days' own auctions here (days nil: all), by the day they ended: the items ({
-- itemID, sold, copper (asked, before the cut), expired, cancelled, deposit, bought,
-- spent }), the same summed up, the copper asked a day ({ [day] = copper }) and
-- the copper spent a day
function A.Sales(days)
    local prices, from = Store(), days and Today() - days or 0
    local items, byItem, byDay, spentByDay = {}, {}, {}, {}
    local function New(itemID)
        return { itemID = itemID, sold = 0, copper = 0, expired = 0, cancelled = 0, deposit = 0, bought = 0, spent = 0 }
    end
    local total = New()
    local function Read(kept, keys)
        for itemID, list in pairs(kept or {}) do
            for day, s in pairs(list) do
                if day > from then
                    local e = byItem[itemID]
                    if not e then
                        e = New(itemID)
                        byItem[itemID], items[#items + 1] = e, e
                    end
                    local values = { strsplit(":", s) }
                    for i, key in ipairs(keys) do
                        local n = tonumber(values[i]) or 0
                        e[key], total[key] = e[key] + n, total[key] + n
                        if key == "copper" then byDay[day] = (byDay[day] or 0) + n end
                        if key == "spent" then spentByDay[day] = (spentByDay[day] or 0) + n end
                    end
                end
            end
        end
    end
    Read(prices.mineSold, { "sold", "copper" })
    Read(prices.mineLost, { "expired", "cancelled", "deposit" })
    Read(prices.mineBought, { "bought", "spent" })
    return items, total, byDay, spentByDay
end

-- Its auctions here: posted, sold, expired, cancelled (units), the last
-- sale's unit price (nil: not known); nil: none seen
function A.Own(itemID)
    local own = Store().own
    local s = own and own[itemID]
    if not s then return nil end
    local posted, sold, expired, cancelled, last = strsplit(":", s)
    last = tonumber(last)
    return tonumber(posted), tonumber(sold), tonumber(expired), tonumber(cancelled), last and last > 0 and last or nil
end

-- The player's own sales of the item a day here: { [day] = { units, copper } }
function A.OwnSoldDays(itemID, house)
    local list = {}
    local days = Store(house).mineSold
    for day, s in pairs(days and days[itemID] or {}) do
        local u, c = strsplit(":", s)
        list[day] = { tonumber(u), tonumber(c) }
    end
    return list
end

-- An owned auction's price, its buyout, else its bid, and whether it is a
-- unit's: a commodity up asks a unit's; one sold (some of it bought) and
-- an item's say the whole (seen: 3 sold at 74c came as 222). Whether: nil
-- while its info isn't in
local function Asked(a)
    local price = (a.buyoutAmount and a.buyoutAmount > 0) and a.buyoutAmount or a.bidAmount or 0
    local info = a.itemKey and AH.GetItemKeyInfo and AH.GetItemKeyInfo(a.itemKey)
    if AH.GetItemKeyInfo and not info then return price, nil end
    return price, info and info.isCommodity and a.status ~= SOLD or false
end

-- Its unit price (nil: its info not in yet, asked again next update)
function A.OwnedUnit(a)
    local price, perUnit = Asked(a)
    if perUnit == nil then return nil end
    return perUnit and price or math.floor(price / math.max(1, a.quantity or 1))
end

-- What it asks (or brought) as a whole (nil: its info not in yet)
function A.OwnedTotal(a)
    local price, perUnit = Asked(a)
    if perUnit == nil then return nil end
    return perUnit and price * math.max(1, a.quantity or 1) or price
end

-- Auctions asked to be cancelled this session, by any window: gone, they
-- count as cancelled whichever of the server's answers comes first
local cancelling = {}
if AH and AH.CancelAuction then
    hooksecurefunc(AH, "CancelAuction", function(auctionID) cancelling[auctionID] = true end)
end

-- What was posted this session: [itemID:quantity] = its deposit a unit (an auction's own as it is first listed)
local posted = {}
local function Posted(deposit)
    return function(loc, duration, qty)
        local ok, itemID, copper = pcall(function() return C_Item.GetItemID(loc), deposit(loc, duration, qty) end)
        if ok and itemID and copper then posted[itemID .. ":" .. qty] = copper / qty end
    end
end
if AH and AH.PostItem then
    hooksecurefunc(AH, "PostItem", Posted(function(...) return AH.CalculateItemDeposit(...) end))
    hooksecurefunc(AH, "PostCommodity", Posted(function(loc, duration, qty)
        return AH.CalculateCommodityDeposit(C_Item.GetItemID(loc), duration, qty)
    end))
end

local function Forget(prices, auctionID)
    prices.mine[auctionID] = nil
    if prices.deposits then prices.deposits[auctionID] = nil end
end

local function OwnedUpdated()
    if not (A.IsOpen() and AH.GetOwnedAuctions) then return end
    local prices, now = Store(), time()
    prices.mine, prices.deposits = prices.mine or {}, prices.deposits or {}
    local mine, seen = prices.mine, {}
    -- (per item: units come up Sold, units gone from those up early; each { units, copper })
    local cameSold, left = {}, {}
    local function Add(t, itemID, units, unit)
        local e = t[itemID] or { 0, 0 }
        t[itemID] = e
        e[1], e[2] = e[1] + units, e[2] + units * unit
    end
    for _, a in ipairs(AH.GetOwnedAuctions() or {}) do
        local id, itemID, qty = a.auctionID, a.itemKey and a.itemKey.itemID, a.quantity or 1
        if id and itemID then
            seen[id] = true
            local ends = now + (a.timeLeftSeconds or AT_LEAST[a.timeLeft] or 0)
            local kept = mine[id]
            local _, had, endsAt, state, unit, how = strsplit(":", kept or "")
            had, endsAt, unit, how = tonumber(had), tonumber(endsAt), tonumber(unit), tonumber(how)
            if state == "g" then
                -- (back: its count undone, up again)
                if how == BOUGHT then Earn(prices, itemID, -had, had * (unit or 0)) else Lose(prices, itemID, how, -had, prices.deposits[id]) end
                state = "0"
            end
            unit = (unit and unit > 0) and unit or A.OwnedUnit(a) or 0
            local sold = a.status == SOLD
            if not kept and not sold then
                Count(prices, itemID, POSTED, qty)
                prices.deposits[id] = posted[itemID .. ":" .. qty]
            end
            if sold and state ~= "1" then
                Add(cameSold, itemID, qty, unit)
                -- (one up turned Sold: gone from those up too)
                if state == "0" then Add(left, itemID, had, unit) end
                state = "1"
            elseif not sold and had and qty < had then
                Add(left, itemID, had - qty, unit)
            end
            mine[id] = itemID .. ":" .. qty .. ":" .. math.max(endsAt or 0, ends) .. ":" .. (state or "0") .. ":" .. unit
        end
    end
    for id, kept in pairs(mine) do
        if not seen[id] then
            local itemID, qty, endsAt, state, unit, _, goneAt = strsplit(":", kept)
            itemID, qty, endsAt, unit = tonumber(itemID), tonumber(qty), tonumber(endsAt), tonumber(unit) or 0
            if state == "g" then
                if now - tonumber(goneAt) > GONE_KEPT then Forget(prices, id) end
            elseif state == "1" then
                -- (a Sold one collected: counted as it came)
                Forget(prices, id)
            else
                local how = cancelling[id] and CANCELLED or now < endsAt and BOUGHT or EXPIRED
                if how == BOUGHT then Add(left, itemID, qty, unit) else Lose(prices, itemID, how, qty, prices.deposits[id]) end
                mine[id] = itemID .. ":" .. qty .. ":" .. endsAt .. ":g:" .. unit .. ":" .. how .. ":" .. now
            end
        end
    end
    for itemID in pairs(cameSold) do left[itemID] = left[itemID] or { 0, 0 } end
    for itemID, gone in pairs(left) do
        local came = cameSold[itemID] or { 0, 0 }
        local s = came[1] >= gone[1] and came or gone
        if s[1] > 0 then Earn(prices, itemID, s[1], s[2]) end
    end
end

local function Cancelled(auctionID)
    local prices = Store()
    local kept = prices.mine and prices.mine[auctionID]
    if not kept then return end
    local itemID, qty, _, state = strsplit(":", kept)
    -- (gone already: counted as cancelled then, its cancel asked here)
    if state == "g" then return end
    Lose(prices, tonumber(itemID), CANCELLED, tonumber(qty), prices.deposits and prices.deposits[auctionID])
    Forget(prices, auctionID)
end

-- Asked as the house opens (after the scan's request), in the background (A.Quiet)
local function AskOwned()
    if not (A.IsOpen() and AH.QueryOwnedAuctions) then return end
    if not A.Quiet() then return C_Timer.After(1, AskOwned) end
    AH.QueryOwnedAuctions({ { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false } })
    A.lastQuery = "owned"
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "OWNED_AUCTIONS_UPDATED", "AUCTION_CANCELED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, arg)
    if event == "AUCTION_HOUSE_SHOW" then
        C_Timer.After(2, AskOwned)
    elseif event == "OWNED_AUCTIONS_UPDATED" then
        OwnedUpdated()
    elseif event == "AUCTION_CANCELED" then
        Cancelled(arg)
    end
end)
