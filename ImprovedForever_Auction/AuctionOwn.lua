-- The player's own auctions per house, read from the ledger's auction bookings
-- (all characters; the ledger books them from the post, offline sales too):
-- A.Own(itemID), A.OwnSoldDays(itemID, house), A.Sales(days); what an owned
-- auction asks: A.OwnedUnit, A.OwnedTotal.
local IF = ImprovedForever

local A = IF.Auction
local AH = C_AuctionHouse
local L = IF.Ledger
local Today = A.Today

local SOLD = Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
local DAY = 86400
local CODES = { ahsale = true, ahexpired = true, ahcancel = true, ahbuy = true, ahdeposit = true, ahrefund = true }

-- The auction bookings of the house from the time on (newest first), for every reader below
local function Bookings(from, house, item)
    return L.Entries(from, math.huge, { srcs = CODES, house = house or A.House(), item = item })
end

-- A booking's day in A.Today()'s numbering (a compacted day sum: t is its local midnight, so noon lands on it)
local function DayOf(e)
    return math.floor((e.day and e.t + DAY / 2 or e.t) / DAY)
end

-- The last days' own auctions here (days nil: all), by the day they ended: the items ({
-- itemID, sold, copper (asked, before the cut), expired, cancelled, deposit, bought,
-- spent }), the same summed up, the copper asked a day ({ [day] = copper }) and
-- the copper spent a day
function A.Sales(days)
    local items, byItem, byDay, spentByDay = {}, {}, {}, {}
    local function New(itemID)
        return { itemID = itemID, sold = 0, copper = 0, expired = 0, cancelled = 0, deposit = 0, bought = 0, spent = 0 }
    end
    -- (bookings with no item known (a letter or a buy matched to no auction): in the sums and days, not the list)
    local total, loose = New(), New()
    for _, e in ipairs(Bookings(days and (Today() - days + 1) * DAY or 0)) do
        local it = loose
        if e.item then
            it = byItem[e.item] or New(e.item)
            if not byItem[e.item] then byItem[e.item], items[#items + 1] = it, it end
        end
        local qty = e.qty or 0
        if e.src == "ahsale" then
            it.sold, it.copper = it.sold + qty, it.copper + e.amount
            byDay[DayOf(e)] = (byDay[DayOf(e)] or 0) + e.amount
        elseif e.src == "ahexpired" then it.expired = it.expired + qty
        elseif e.src == "ahcancel" then it.cancelled = it.cancelled + qty
        elseif e.src == "ahbuy" then
            it.bought, it.spent = it.bought + qty, it.spent - e.amount
            spentByDay[DayOf(e)] = (spentByDay[DayOf(e)] or 0) - e.amount
        else
            -- (deposits paid, and back with a sale: what is left is lost, unless the auction is still up)
            it.deposit = it.deposit - e.amount
        end
    end
    local up = {}
    for _, a in ipairs(L.OpenAuctions()) do
        if a.house == A.House() and a.item then up[a.item] = (up[a.item] or 0) + a.deposit end
    end
    for i = #items, 1, -1 do
        local it = items[i]
        it.deposit = math.max(0, it.deposit - (up[it.itemID] or 0))
        if it.sold + it.expired + it.cancelled + it.bought + it.deposit == 0 then
            table.remove(items, i)
        else
            for _, key in ipairs({ "sold", "copper", "expired", "cancelled", "deposit", "bought", "spent" }) do
                total[key] = total[key] + it[key]
            end
        end
    end
    for _, key in ipairs({ "sold", "copper", "expired", "cancelled", "bought", "spent" }) do
        total[key] = total[key] + loose[key]
    end
    return items, total, byDay, spentByDay
end

-- Adds a sale booking to a day list { [day] = { units, copper } }
local function AddSoldDay(list, e)
    local d = list[DayOf(e)] or { 0, 0 }
    list[DayOf(e)] = d
    d[1], d[2] = d[1] + (e.qty or 0), d[2] + e.amount
end

-- Its auctions here: posted, sold, expired, cancelled (units), the last
-- sale's unit price (nil: not known), its sales a day as A.OwnSoldDays
-- gives them (one pass of the ledger for both); nil: none seen
function A.Own(itemID)
    local sold, expired, cancelled, last, days = 0, 0, 0, nil, {}
    for _, e in ipairs(Bookings(0, nil, itemID)) do
        local qty = e.qty or 0
        if e.src == "ahsale" then
            sold = sold + qty
            AddSoldDay(days, e)
            -- (newest first: the first sale seen is the last one)
            if not last and qty > 0 then last = math.floor(e.amount / qty) end
        elseif e.src == "ahexpired" then expired = expired + qty
        elseif e.src == "ahcancel" then cancelled = cancelled + qty end
    end
    local up = 0
    for _, a in ipairs(L.OpenAuctions()) do
        if a.house == A.House() and a.item == itemID then up = up + a.qty end
    end
    local posted = sold + expired + cancelled + up
    if posted == 0 then return nil end
    return posted, sold, expired, cancelled, last, days
end

-- The player's own sales of the item a day here: { [day] = { units, copper } }
function A.OwnSoldDays(itemID, house)
    local list = {}
    for _, e in ipairs(Bookings(0, house, itemID)) do
        if e.src == "ahsale" then AddSoldDay(list, e) end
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

-- What the player has to sell, in the bags or listed (soulbound ones left out): { [itemID] = units,
-- ["itemID:version"] = units (A.Version) }
function A.Mine()
    local mine = {}
    local function Add(itemID, link, n)
        local key = itemID .. ":" .. A.Version(link)
        mine[itemID], mine[key] = (mine[itemID] or 0) + n, (mine[key] or 0) + n
    end
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not info.isBound then Add(info.itemID, info.hyperlink, info.stackCount or 1) end
        end
    end
    for _, a in ipairs(AH.GetOwnedAuctions and AH.GetOwnedAuctions() or {}) do
        if a.status ~= SOLD then Add(a.itemKey.itemID, a.itemLink, a.quantity or 1) end
    end
    return mine
end

-- Asked as the house opens (after the scan's request), in the background (A.Quiet);
-- the ledger's OWNED_AUCTIONS_UPDATED handler needs the list while the house is open
local function AskOwned()
    if not (A.IsOpen() and AH.QueryOwnedAuctions) then return end
    if not A.Quiet() then return C_Timer.After(1, AskOwned) end
    AH.QueryOwnedAuctions({ { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false } })
    A.lastQuery = "owned"
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "AUCTION_HOUSE_SHOW")
events:SetScript("OnEvent", function()
    C_Timer.After(2, AskOwned)
end)
