-- The auction house's prices, kept over time, per realm and house, in
-- ImprovedForeverAuctionDB: a full scan of every auction
-- (C_AuctionHouse.ReplicateItems, as the auction house opens, at most once
-- in 15 minutes: the server's limit) and a search of one item (the
-- auction window's tabs). Another addon's full scan is read too, when
-- none was in 15 minutes. Each is kept as the day's latest numbers per item:
-- its lowest price a unit, "now" (A.Market: what the cheapest ask, the
-- odd one far under them left out), how many are up. A.Suggest prices an
-- item from them; the Auction tab (AuctionEditor.lua) sets how.
local IF = ImprovedForever

local A = {}
IF.Auction = A

local AH = C_AuctionHouse
local DAY = 86400
local REPLICATE_EVERY = 15 * 60   -- the server's own limit on full scans
local CHUNK = 2000                -- auctions read a frame (a scan can be many thousands)
-- The houses: Alliance, Horde, neutral (Booty Bay, Gadgetzan, Everlook),
-- each its own market; their cut of a sale
local CUTS = { A = 0.05, H = 0.05, N = 0.15 }
local SEARCH_TIMEOUT = 8

local DEFAULTS = {
    scan = true,           -- a full scan as the auction house opens
    undercut = "1",        -- under the lowest: copper ("1", "100") or a share ("1%", "5%")
    pricing = "undercut",  -- the price it starts at: undercut, match, market
    duration = 2,          -- 1 / 2 / 3: the game's three (A.Durations)
    quantity = "all",      -- the amount it starts at: one, stack, all
    vendorFloor = true,    -- never under what a vendor pays (after the cut)
    tooltip = true,        -- item tooltips show the usual price in each house, lately
    tooltipDetails = false, -- and each house's now, lowest and speed, the player's own sales (R3 in our window)
    buy = true,            -- our auction window (AuctionBuyClassic.lua); off: the game's
    buyUsable = false,     -- its filters: usable only, qualities (none ticked: any), up to my level, sort
    buyMyLevel = false,
    buyAffordable = false, -- only what the player's money buys (a listing's lowest)
    buyVendorAll = false,  -- under a vendor's pay "all" is all of it there, not only at the lowest price
    buySort = "price",
    tasksTracker = true,   -- tasks tracked in the objective tracker (Tasks.lua)
    buyUpgrades = "mark",  -- upgrades (Upgrades.lua) in it: off, mark (an arrow), only
    destroy = true,        -- junk (ItemValue.lua) is never what sells better here than to a vendor
    dealAmount = "all",    -- what a press in Buy's deal lists buys: all of the cheap ones, 1, 5, 20 or "own"
    dealOwn = 10,
    share = 25,            -- "sells better here": by this many percent over a vendor's pay
    minGain = 100,         -- and by at least this much (copper)
    bargainShare = 30,     -- Buy's Bargains: listed this many percent or more under now or the usual price
    belowMin = 0,          -- Buy's Below vendor price: gaining this much copper or more (A.VendorGain)
    belowPct = 0,          -- and each listing returning this many percent of its price or more (A.UnderVendor)
    keepDays = 30,         -- days of prices kept
    chartDays = 14,        -- days the charts show (and the usual price covers)
}
A.DEFAULTS = DEFAULTS

function A.Settings()
    local db = IF.db
    db.buyLog = nil   -- (a buying probe's, since removed)
    db.auction = db.auction or {}
    local settings = db.auction
    settings.bargainCut = nil
    for k, v in pairs(DEFAULTS) do
        if settings[k] == nil then settings[k] = v end
    end
    -- The qualities ticked ({ [quality] = true }); once a lowest one: it and up
    if not settings.buyQualities then
        settings.buyQualities = {}
        if (settings.buyQuality or 0) > 0 then
            for q = settings.buyQuality, 5 do settings.buyQualities[q] = true end
        end
        settings.buyQuality = nil
    end
    return settings
end

function A.Available()
    return AH ~= nil and AH.ReplicateItems ~= nil and AH.PostItem ~= nil
end

function A.IsOpen()
    local frame = _G.AuctionHouseFrame
    return A.open and frame ~= nil and frame:IsShown()
end

---------------------------------------------------------------------------
-- Money
---------------------------------------------------------------------------
-- 10350 -> "1 [gold] 3 [silver] 50 [copper]", with the game's coin icons
local COINS = {
    { 10000, "Interface\\MoneyFrame\\UI-GoldIcon" },
    { 100, "Interface\\MoneyFrame\\UI-SilverIcon" },
    { 1, "Interface\\MoneyFrame\\UI-CopperIcon" },
}
-- The auction durations' names, as the game's own Sell window shows them
-- (this client's: 2 / 8 / 24 hours; posting takes their index)
function A.Durations()
    return {
        _G.AUCTION_DURATION_ONE or "2 Hours",
        _G.AUCTION_DURATION_TWO or "8 Hours",
        _G.AUCTION_DURATION_THREE or "24 Hours",
    }
end

function A.Money(copper)
    copper = math.floor(copper or 0)
    local parts = {}
    for _, coin in ipairs(COINS) do
        local n = math.floor(copper / coin[1])
        copper = copper - n * coin[1]
        if n > 0 then parts[#parts + 1] = n .. " |T" .. coin[2] .. ":0:0:2:0|t" end
    end
    return #parts > 0 and table.concat(parts, " ") or ("0 |T" .. COINS[3][2] .. ":0:0:2:0|t")
end

-- Prices in whole silver where the auction house takes no copper
function A.Round(copper)
    copper = math.max(1, math.floor(copper + 0.5))
    if AH and AH.SupportsCopperValues and not AH.SupportsCopperValues() then
        return math.max(100, math.floor(copper / 100 + 0.5) * 100)
    end
    return copper
end

local FACTION_HOUSE = { Alliance = "A", Horde = "H" }
A.HOUSE_NAMES = { A = "Alliance", H = "Horde", N = "Neutral" }

-- The player's faction's house (nil until the game knows the faction)
local function PlayerHouse()
    return FACTION_HOUSE[UnitFactionGroup("player")]
end

---------------------------------------------------------------------------
-- The store: realms[realm].houses[house] holds a house's prices:
-- items[itemID][day] = "lowest:now:quantity" (":f": few listed), the
-- day's last whole view of it; scannedAt, myPrices, sold, watched (Sales);
-- image: the last full scan, { at, owners = { name }, items = { [itemID] =
-- "owner,count,minBid,buyout,band[,age];..." } } (owner: its index in owners, 0
-- none given; band: GetReplicateItemTimeLeft's, "" none; age: minutes the
-- auction has been seen up, only when it was in the scan before, within 24 h).
-- realms[realm].lastHouse: the house open last. The server's limit on full
-- scans is the account's: replicateAt at the top.
---------------------------------------------------------------------------
local function Today()
    return math.floor(time() / DAY)
end
A.Today = Today

local function DB()
    ImprovedForeverAuctionDB = ImprovedForeverAuctionDB or {}
    return ImprovedForeverAuctionDB
end

-- A day's sales (sold[itemID][day]): units, copper (nil: a day kept
-- before prices were, units only)
local function SoldDay(v)
    if type(v) == "number" then return v, nil end
    local u, c = strsplit(":", v)
    return tonumber(u), tonumber(c)
end

-- A house's prices into another's, a day both have taken from the one
-- scanned last.
local function Merge(from, to)
    to.items = to.items or {}
    local newer = (from.scannedAt or 0) > (to.scannedAt or 0)
    for itemID, days in pairs(from.items or {}) do
        local into = to.items[itemID]
        if not into then
            to.items[itemID] = days
        else
            for day, packed in pairs(days) do
                if newer or not into[day] then into[day] = packed end
            end
        end
    end
    for itemID, price in pairs(from.myPrices or {}) do
        to.myPrices = to.myPrices or {}
        if newer or not to.myPrices[itemID] then to.myPrices[itemID] = price end
    end
    to.scannedAt = math.max(to.scannedAt or 0, from.scannedAt or 0)
    -- (the scans' sales add up; the newer image stays)
    for itemID, days in pairs(from.sold or {}) do
        to.sold = to.sold or {}
        to.sold[itemID] = to.sold[itemID] or {}
        for day, v in pairs(days) do
            local u1, c1 = SoldDay(v)
            local u2, c2 = SoldDay(to.sold[itemID][day] or 0)
            to.sold[itemID][day] = (c1 or c2) and ((u1 + u2) .. ":" .. ((c1 or 0) + (c2 or 0))) or (u1 + u2)
        end
    end
    for day, s in pairs(from.watched or {}) do
        to.watched = to.watched or {}
        to.watched[day] = (to.watched[day] or 0) + s
    end
    -- (the player's own: the larger of the two, each count; both houses
    -- saw the same auctions while the realm's name came and went)
    for itemID, counts in pairs(from.own or {}) do
        to.own = to.own or {}
        local a, b = { strsplit(":", counts) }, { strsplit(":", to.own[itemID] or "0:0:0:0:0") }
        for i = 1, 5 do b[i] = math.max(tonumber(b[i]) or 0, tonumber(a[i]) or 0) end
        to.own[itemID] = table.concat(b, ":")
    end
    for itemID, days in pairs(from.mineSold or {}) do
        to.mineSold = to.mineSold or {}
        to.mineSold[itemID] = to.mineSold[itemID] or {}
        for day, s in pairs(days) do
            local had = to.mineSold[itemID][day]
            if not had or tonumber((strsplit(":", s))) > tonumber((strsplit(":", had))) then
                to.mineSold[itemID][day] = s
            end
        end
    end
    for itemID, days in pairs(from.mineBought or {}) do
        to.mineBought = to.mineBought or {}
        to.mineBought[itemID] = to.mineBought[itemID] or {}
        for day, s in pairs(days) do
            local had = to.mineBought[itemID][day]
            if not had or tonumber((strsplit(":", s))) > tonumber((strsplit(":", had))) then
                to.mineBought[itemID][day] = s
            end
        end
    end
    for itemID, days in pairs(from.mineLost or {}) do
        to.mineLost = to.mineLost or {}
        to.mineLost[itemID] = to.mineLost[itemID] or {}
        for day, s in pairs(days) do to.mineLost[itemID][day] = to.mineLost[itemID][day] or s end
    end
    for id, kept in pairs(from.mine or {}) do
        to.mine = to.mine or {}
        to.mine[id] = to.mine[id] or kept
    end
    if from.image and (not to.image or from.image.at > to.image.at) then to.image = from.image end
end

-- A realm kept before the houses were told apart (its prices beside
-- `houses`): into the player's faction's house, the scan limit to the top.
-- false: the faction not known yet
local function Migrate(realm)
    if realm.items == nil then return true end
    local house = PlayerHouse()
    if not house then return false end
    realm.houses = realm.houses or {}
    realm.houses[house] = realm.houses[house] or { items = {} }
    Merge(realm, realm.houses[house])
    local db = DB()
    db.replicateAt = math.max(db.replicateAt or 0, realm.replicateAt or 0)
    realm.items, realm.scannedAt, realm.myPrices, realm.bargains, realm.belowVendor, realm.replicateAt =
        nil, nil, nil, nil, nil, nil
    return true
end

-- Sales days counted before a gone auction dearer than the cheapest still
-- up stopped counting (SoldBetween): of goods that stack (the last scan
-- has one of more than one), a day whose sales averaged over twice its
-- lowest dropped, once a realm (realm.soldChecked)
local function Stacks(prices, itemID)
    local image = prices.image and prices.image.items and prices.image.items[itemID]
    for entry in (image or ""):gmatch("[^;]+") do
        local _, count = strsplit(",", entry)
        if (tonumber(count) or 0) > 1 then return true end
    end
    return false
end

local function DropUnsold(realm)
    if realm.soldChecked then return end
    realm.soldChecked = true
    for _, prices in pairs(realm.houses or {}) do
        for itemID, days in pairs(prices.sold or {}) do
            local stacks = Stacks(prices, itemID)
            for day, v in pairs(days) do
                local units, copper = SoldDay(v)
                local seen = prices.items and prices.items[itemID] and prices.items[itemID][day]
                local lowest = seen and tonumber((strsplit(":", seen)))
                if stacks and copper and units > 0 and lowest and copper / units > 2 * lowest then days[day] = nil end
            end
        end
    end
end

-- Realms kept under no name (the game named none): they join the realm's
-- once it has one, house by house. false: the faction not known yet
local UNNAMED = { "", "?" }
local function Adopt(realms, name)
    for _, old in ipairs(UNNAMED) do
        local from = realms[old]
        if from and old ~= name then
            local to = realms[name] or { houses = {} }
            if not (Migrate(from) and Migrate(to)) then return false end
            realms[name] = to
            to.houses = to.houses or {}
            for house, prices in pairs(from.houses or {}) do
                to.houses[house] = to.houses[house] or { items = {} }
                Merge(prices, to.houses[house])
            end
            to.lastHouse = to.lastHouse or from.lastHouse
            realms[old] = nil
        end
    end
    return true
end
A.Adopt = Adopt

-- When a realm was scanned last (any of its houses)
local function ScannedAt(realm)
    local at = realm.scannedAt or 0
    for _, prices in pairs(realm.houses or {}) do at = math.max(at, prices.scannedAt or 0) end
    return at
end

-- The realm scanned last, of those named
local function Newest(realms)
    local best, at
    for name, realm in pairs(realms) do
        if name ~= "" and name ~= "?" and ScannedAt(realm) >= (at or -1) then
            best, at = name, ScannedAt(realm)
        end
    end
    return best
end

-- The game's name for the realm can come back empty: then the one it last
-- gave (or the one scanned last) holds the prices, and the chat says so once
local realmName, adopted, warned
local swept = {}
local function Realm()
    local store = DB()
    store.realms = store.realms or {}
    if not realmName then
        local name = GetNormalizedRealmName and GetNormalizedRealmName() or ""
        if name ~= "" then realmName, store.lastRealm = name, name end
    end
    if realmName and not adopted then adopted = Adopt(store.realms, realmName) end
    local name = realmName
    if not name then
        name = store.lastRealm or Newest(store.realms) or "?"
        if not warned then
            warned = true
            IF.Print("auction: the game gives no realm name; prices are kept under " .. name .. ".")
        end
    end
    store.realms[name] = store.realms[name] or { houses = {} }
    local realm = store.realms[name]
    Migrate(realm)
    DropUnsold(realm)
    -- (Bargains and Below vendor price are made from the image: saved lists
    -- go, once a session)
    if not swept[realm] then
        swept[realm] = true
        for _, prices in pairs(realm.houses or {}) do prices.bargains, prices.belowVendor = nil, nil end
    end
    return realm
end

-- The house open now, else the one open last, else the player's
-- faction's: "A", "H" or "N"
function A.House()
    return A.house or Realm().lastHouse or PlayerHouse() or "N"
end

-- The house's cut of a sale
function A.Cut()
    return CUTS[A.House()]
end

-- The prices of a house (default: A.House()'s)
local function Store(house)
    local realm = Realm()
    house = house or A.House()
    realm.houses = realm.houses or {}
    realm.houses[house] = realm.houses[house] or { items = {} }
    return realm.houses[house]
end
A.Store = Store

-- What a search found this session, newer than the image: [house][itemID] = { { unit, count } }
local searched = { A = {}, H = {}, N = {} }
-- The whole house browsed since the image (A.BrowseHouse), kept with it
-- (a close or a reload between): [itemID] = its lowest now; the house's
-- browsedAll: all of it came
local function Browsed(house)
    local prices = Store(house)
    prices.browsed = prices.browsed or {}
    return prices.browsed
end

-- A day the item was searched for and none were up
local NONE = "-"

-- lowest, now, quantity, few (all nil: none listed). (Days kept before
-- "now" was hold the cheapest quarter's average in its place, and a
-- number where "f" is.)
local function Unpack(s)
    local lowest, now, qty, few = strsplit(":", s)
    return tonumber(lowest), tonumber(now), tonumber(qty), few == "f"
end

-- Its numbers as last seen today (nil: none listed); true: they changed
function A.Record(itemID, lowest, now, qty, few)
    local items = Store().items
    local days = items[itemID] or {}
    items[itemID] = days
    local packed = lowest and (lowest .. ":" .. now .. ":" .. qty .. (few and ":f" or "")) or NONE
    local changed = days[Today()] ~= packed
    days[Today()] = packed
    return changed
end

-- A browse result's lowest and how many are up (the list's, no "now"):
-- today's numbers kept, those two newer; never "none listed"
function A.Browsed(itemID, lowest, qty)
    if not (lowest and lowest > 0) then return false end
    local days = Store().items[itemID]
    local today = days and days[Today()]
    local now, few
    if today and today ~= NONE then
        local _, n, _, f = Unpack(today)
        now, few = n, f
    end
    return A.Record(itemID, lowest, now or lowest, qty or 1, few == nil and true or few)
end

-- None up now: searched for today and none found, or missing from today's
-- full scan and not found since (its prices stay: they are its estimate)
function A.NoneListed(itemID)
    local days = Store().items[itemID]
    if days == nil then return false end
    if days[Today()] == NONE then return true end
    local image = Store().image
    return image ~= nil and math.floor(image.at / DAY) == Today() and not image.items[itemID]
        and not searched[A.House()][itemID] and not Browsed()[itemID]
end

---------------------------------------------------------------------------
-- "Now": what the item sells for at the moment, from listings
-- { { unit, count } } sorted cheapest first, after TSM's AuctionDB market
-- value with a robust cut ahead of it. The auction house shows only what
-- is asked, so only the cheapest count:
-- 1. Units far under the rest (under the median of all units less 3 MADs,
--    a MAD at least 10% of the median: 30% under it at least) go, while together under 20% of the
--    units; more of them, and they are the market.
-- 2. Of the rest, the cheapest 30% of the units; once 15% are in, a step up
--    of 20% or more ends it.
-- 3. Units more than 1.5 standard deviations off those's mean go; the
--    rest's mean is it.
-- Under 3 listings or 10 units: the lowest, "few".
---------------------------------------------------------------------------
local CUT_MADS, CUT_SHARE, MAD_MIN = 3, 0.2, 0.1
local WINDOW, WINDOW_FROM, STEP = 0.3, 0.15, 1.2
local SPREAD = 1.5
local FEW_LISTINGS, FEW_UNITS = 3, 10

-- The k-th cheapest unit's price
local function UnitAt(list, k)
    for _, l in ipairs(list) do
        if k <= l[2] then return l[1] end
        k = k - l[2]
    end
end

local function Median(list, total)
    return (UnitAt(list, math.floor((total + 1) / 2)) + UnitAt(list, math.ceil((total + 1) / 2))) / 2
end

-- now, the first listing the cut keeps (its index), the units, few.
function A.Market(list)
    local total = 0
    for _, l in ipairs(list) do total = total + l[2] end
    if #list < FEW_LISTINGS or total < FEW_UNITS then return list[1][1], 1, total, true end
    -- 1.
    local median = Median(list, total)
    local off = {}
    for i, l in ipairs(list) do off[i] = { math.abs(l[1] - median), l[2] } end
    table.sort(off, function(a, b) return a[1] < b[1] end)
    local under = median - CUT_MADS * math.max(Median(off, total), median * MAD_MIN)
    local kept, cut = 1, 0
    while kept <= #list and list[kept][1] < under do
        cut, kept = cut + list[kept][2], kept + 1
    end
    if cut >= total * CUT_SHARE then kept, cut = 1, 0 end
    -- 2.
    local rest = total - cut
    local most = math.max(1, math.floor(rest * WINDOW))
    local window, got, prev = {}, 0, nil
    for i = kept, #list do
        local l = list[i]
        if got >= most or (prev and got >= rest * WINDOW_FROM and l[1] >= prev * STEP) then break end
        local take = math.min(l[2], most - got)
        window[#window + 1] = { l[1], take }
        got, prev = got + take, l[1]
    end
    -- 3.
    local sum = 0
    for _, w in ipairs(window) do sum = sum + w[1] * w[2] end
    local mean, spread = sum / got, 0
    for _, w in ipairs(window) do spread = spread + (w[1] - mean) ^ 2 * w[2] end
    spread = math.sqrt(spread / got)
    local n
    sum, n = 0, 0
    for _, w in ipairs(window) do
        if math.abs(w[1] - mean) <= SPREAD * spread then sum, n = sum + w[1] * w[2], n + w[2] end
    end
    return math.floor(sum / n + 0.5), kept, total, false
end

-- The day's numbers from listings { { unit, count } }: lowest, now, total, few
local function Summarize(list)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local now, _, total, few = A.Market(list)
    return list[1][1], now, total, few
end

-- The item's days over the last `days`, oldest first: { { day, lowest, now, qty } }
-- (house: default A.House(), as for the functions after it)
function A.History(itemID, days, house)
    local list = {}
    local item = Store(house).items[itemID]
    if not item then return list end
    local from = Today() - (days or A.Settings().chartDays)
    for day, packed in pairs(item) do
        if day > from then
            local lowest, now, qty = Unpack(packed)
            if lowest then list[#list + 1] = { day = day, lowest = lowest, now = now, qty = qty } end
        end
    end
    table.sort(list, function(a, b) return a.day < b.day end)
    return list
end

-- Its usual price: the median of "now" over its last `days` (default: the chart's) days with a price,
-- however far back they lie within the kept days; and how many that were
function A.MarketPrice(itemID, days, house)
    local values = {}
    -- ponytail: unpacks all kept days, uses the last few; if Bargains is slow on a full image, collect day -> packed, sort, unpack only the last N
    local history = A.History(itemID, A.Settings().keepDays, house)
    for i = math.max(1, #history - (days or A.Settings().chartDays) + 1), #history do values[#values + 1] = history[i].now end
    if #values == 0 then return nil end
    table.sort(values)
    local mid = (#values + 1) / 2
    return math.floor((values[math.floor(mid)] + values[math.ceil(mid)]) / 2 + 0.5), #values
end

-- Its latest day's "now" against the median of the days before it, over the chart's days:
-- "rising +12%" / "falling -8%" in its colour, "steady +2%" in grey within 5%; nil when known for under 4 days.
-- short: the percent alone, "+12%" green, "-8%" red, grey within 5%
local TREND_DAYS, TREND_MIN = 4, 5
function A.TrendText(itemID, short)
    local days = A.History(itemID)
    if #days < TREND_DAYS then return nil end
    local values = {}
    for i = 1, #days - 1 do values[i] = days[i].now end
    table.sort(values)
    local mid = (#values + 1) / 2
    local before = (values[math.floor(mid)] + values[math.ceil(mid)]) / 2
    if before <= 0 then return nil end
    local pct = math.floor((days[#days].now / before - 1) * 100 + 0.5)
    if short then
        local text = (pct >= 0 and "+" or "") .. pct .. "%"
        if math.abs(pct) < TREND_MIN then return "|cff9d917a" .. text .. "|r" end
        return (pct > 0 and "|cff5fd35f" or "|cffff5f5f") .. text .. "|r"
    end
    if math.abs(pct) < TREND_MIN then return "|cff9d917asteady " .. (pct >= 0 and "+" or "") .. pct .. "%|r" end
    return pct > 0 and ("|cffe0a050rising +" .. pct .. "%|r") or ("|cff7fb0e0falling " .. pct .. "%|r")
end

-- What it brings a unit here after the cut, at its usual price (nil: unknown)
function A.UnitNet(itemID)
    local market = A.MarketPrice(itemID)
    return market and market * (1 - A.Cut()) or nil
end

-- Its latest day with prices: day, lowest, now, quantity, few
-- (nil: never seen up)
function A.Latest(itemID, house)
    local item = Store(house).items[itemID]
    local last
    for day, packed in pairs(item or {}) do
        if packed ~= NONE and (not last or day > last) then last = day end
    end
    if not last then return nil end
    return last, Unpack(item[last])
end

-- The item in each house with prices, the house open (or open last) first:
-- { { house, usual, now, lowest, few, age (days since its latest day), cut } }
local HOUSES = { "A", "H", "N" }
local function AcrossHouses(itemID)
    local list, here = {}, A.House()
    for _, house in ipairs(HOUSES) do
        local day, lowest, now, _, few = A.Latest(itemID, house)
        if day then
            list[#list + 1] = { house = house, usual = A.MarketPrice(itemID, nil, house), now = now, lowest = lowest,
                few = few, age = Today() - day, cut = CUTS[house] }
        end
    end
    table.sort(list, function(a, b)
        if (a.house == here) ~= (b.house == here) then return a.house == here end
        return a.house < b.house
    end)
    return list
end
A.AcrossHouses = AcrossHouses

-- For other modules and addons (ImprovedForever.Auction.Price), a unit in
-- copper: "now" on its latest day, its usual price (A.MarketPrice) and the
-- days since that day. nil: never seen.
function A.Price(itemID)
    if type(itemID) ~= "number" or not IF.db then return nil end
    local day, _, now = A.Latest(itemID)
    if not day then return nil end
    return now, A.MarketPrice(itemID), Today() - day
end

-- Days older than kept go, and items left with none (the player's own
-- sales all stay)
function A.Prune()
    local from = Today() - A.Settings().keepDays
    for _, realm in pairs(DB().realms or {}) do
        -- (a realm not migrated yet: its prices beside the houses)
        for _, prices in pairs(realm.houses or { realm }) do
            for _, byItem in ipairs({ prices.items or {}, prices.sold or {} }) do
                for itemID, days in pairs(byItem) do
                    for day in pairs(days) do
                        if day <= from then days[day] = nil end
                    end
                    if next(days) == nil then byItem[itemID] = nil end
                end
            end
            for day in pairs(prices.watched or {}) do
                if day <= from then prices.watched[day] = nil end
            end
        end
    end
end

-- How many items the house has prices for, and when it was last scanned
function A.Stats()
    local prices = Store()
    local n = 0
    for _ in pairs(prices.items) do n = n + 1 end
    return n, prices.scannedAt
end

-- A time() as "5 min ago" ("never": nil)
function A.Ago(at)
    if not at then return "never" end
    local s = math.max(0, time() - at)
    if s < 3600 then return math.floor(s / 60) .. " min ago" end
    if s < 86400 then return math.floor(s / 3600) .. " h ago" end
    return math.floor(s / 86400) .. " days ago"
end

-- Where a view's prices come from: "live · ≤ 3 s" while it is being refreshed
-- (liveSince: the GetTime() of its oldest price), else the last full scan's age
-- (nil: never scanned, no badge)
A.LIVE_STALE = 5    -- an answer older than this (s): the refresh is not running
function A.AgeBadge(liveSince)
    if liveSince then
        return "|cff5fd35flive · ≤ " .. math.max(1, math.ceil(GetTime() - liveSince)) .. " s|r"
    end
    local at = Store().scannedAt
    return at and ("|cff9d917ascan " .. A.Ago(at) .. "|r") or nil
end

---------------------------------------------------------------------------
-- Listeners: told when prices change (a scan done, a search in)
---------------------------------------------------------------------------
local listeners = {}
function A.OnChange(fn)
    listeners[#listeners + 1] = fn
end

local function Changed()
    for _, fn in ipairs(listeners) do fn() end
    if IF.ItemValue then IF.ItemValue.Changed() end
end

-- The core's item verdict (ItemValue.lua) weighs these prices: what is
-- worth more here is never junk, the Sell tab's sections
if IF.ItemValue then
    IF.ItemValue.UseAuction({
        price = A.UnitNet,
        counts = function() return A.Settings().destroy end,
        share = function() return A.Settings().share end,
        minGain = function() return A.Settings().minGain end,
    })
end

---------------------------------------------------------------------------
-- The full scan: every auction, read a few thousand a frame
---------------------------------------------------------------------------
local scan = { state = "idle" }   -- idle, waiting (for the server), reading

-- When the server lets this account scan again (seconds from now; 0: now)
function A.ScanWait()
    local at = DB().replicateAt or 0
    -- (a clock gone back: never a wait longer than the limit)
    return math.max(0, math.min(REPLICATE_EVERY, at + REPLICATE_EVERY - time()))
end

function A.Scanning()
    return scan.state ~= "idle", scan.read, scan.total
end

function A.CanScan()
    if not A.Available() then return false, "not on this client" end
    if not A.IsOpen() then return false, "open the auction house first" end
    if scan.state ~= "idle" then return false, "already scanning" end
    local wait = A.ScanWait()
    if wait > 0 then return false, "the server allows one scan in 15 minutes: again in " .. math.ceil(wait / 60) .. " min" end
    return true
end

function A.Scan(quiet)
    local ok, why = A.CanScan()
    if not ok then
        if not quiet then IF.Print("scan: " .. why) end
        return false
    end
    scan.state, scan.started, scan.read, scan.total = "waiting", GetTime(), 0, nil
    DB().replicateAt = time()
    AH.ReplicateItems()
    if not quiet then IF.Print("scanning the auction house...") end
    Changed()
    return true
end

local reader = CreateFrame("Frame")
reader:Hide()

-- Stops a scan under way (waiting for the server, or being read). What was
-- read is dropped; the server's 15 minutes still count.
function A.StopScan(quiet)
    if scan.state == "idle" then return false end
    reader:Hide()
    scan.state, scan.byItem = "idle", nil
    if not quiet then IF.Print("auction scan stopped.") end
    Changed()
    return true
end

-- The scan's state as a line for a window ("" when none is under way)
function A.ScanText()
    if scan.state == "idle" then return "" end
    if scan.state == "waiting" or not scan.total or scan.total == 0 then
        return "Scanning: waiting for the server..."
    end
    return "Scanning: " .. scan.read .. " / " .. scan.total
        .. " (" .. math.floor(scan.read * 100 / scan.total) .. "%)"
end

-- An image's auctions of an item: { seller (false: none given), count, minBid, buyout, band, age (minutes up
-- before the scan; 0: new) }
local function Auctions(image, itemID)
    local list = {}
    for entry in (image.items[itemID] or ""):gmatch("[^;]+") do
        local o, count, minBid, buyout, band, age = strsplit(",", entry)
        list[#list + 1] = { o ~= "0" and image.owners[tonumber(o)] or false, tonumber(count), tonumber(minBid),
            tonumber(buyout), tonumber(band), tonumber(age) or 0 }
    end
    return list
end

-- The item's listings with a buyout, not the player's, { { unit, count } }:
-- its search's, else the house's image's (nil: neither has it)
-- (browsed since: the image's cheaper ones gone, one at its lowest now
-- at least; one the image hasn't, that one alone)
local function Listings(itemID)
    local found = searched[A.House()][itemID]
    if found then return found end
    local image = Store().image
    -- ponytail: the browse's lowest may be the player's own, the browse doesn't say whose; the item's search corrects it
    local lowest = Browsed()[itemID]
    -- (the whole house browsed, it not among them: none up now)
    if not lowest and Store().browsedAll then return nil end
    if not (image and image.items[itemID]) then return lowest and { { lowest, 1 } } or nil end
    local list, at, me = {}, false, UnitName("player")
    for _, a in ipairs(Auctions(image, itemID)) do
        local unit = a[4] > 0 and a[1] ~= me and a[4] / a[2]
        if unit and (not lowest or unit >= lowest) then
            list[#list + 1] = { unit, a[2] }
            at = at or unit == lowest
        end
    end
    if lowest and not at then list[#list + 1] = { lowest, 1 } end
    return list
end

-- The items of the house's image, its searches and its browse since
-- (the categories need a full scan or the whole house browsed)
local function ImageItems()
    local image = Store().image
    local ids = {}
    for itemID in pairs(image and image.items or {}) do ids[itemID] = true end
    for itemID in pairs(searched[A.House()]) do ids[itemID] = true end
    for itemID in pairs(Browsed()) do ids[itemID] = true end
    return ids
end

-- What of listings { { unit, count } } is under a vendor's pay: { units,
-- sell (a vendor's pay), under ({ unit, count } listings, the cheapest
-- first), stacks }; nil: none. Second: whether that is known (false: its
-- vendor price not known yet, asked again next time)
local function BelowVendor(itemID, list)
    local _, _, _, _, _, _, _, stack, _, _, sell = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(itemID)
    if not sell then return nil, false end
    if sell <= 0 then return nil, true end
    local units, under = 0, {}
    -- (none: gone since the image)
    for _, l in ipairs(list or {}) do
        local unit = math.ceil(l[1])
        if unit < sell then
            units = units + l[2]
            under[#under + 1] = { unit, l[2] }
        end
    end
    if #under == 0 then return nil, true end
    table.sort(under, function(a, b) return a[1] < b[1] end)
    return { units = units, sell = sell, under = under, stacks = stack > 1 }, true
end

-- A unit price under a vendor's pay, returning pct percent of it or more
-- (the setting "Below vendor: return at least", belowPct; 1: a copper per silver)
function A.UnderVendor(unit, sell, pct)
    return unit < sell and unit * (100 + pct) <= sell * 100
end

-- The dearest unit price a deal still buys at (nil: none): what returns the
-- setting's percent at a vendor, and what is a bargain (A.BargainLimit)
function A.VendorLimit(itemID)
    local sell = select(11, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(itemID))
    if not sell or sell <= 1 then return nil end
    return math.min(sell - 1, math.floor(sell * 100 / (100 + A.Settings().belowPct)))
end

-- A price's step: about 1-10 % of it, in a round coin
function A.PriceStep(price)
    local step = 1
    while step * 100 <= price do step = step * 10 end
    if AH.SupportsCopperValues and not AH.SupportsCopperValues() then step = math.max(step, 100) end
    return step
end

-- What one press on a deal buys of { { unit, count } }, the cheapest first:
-- at limit a unit or less, most units (nil: all), as many as money pays.
-- Units, what they cost, how many are up at the limit or less
function A.Cheap(list, limit, most, money)
    local units, cost, up = 0, 0, 0
    for _, l in ipairs(list) do
        if l[1] > limit then break end
        local n = math.min(l[2], (most or math.huge) - units, math.floor((money - cost) / l[1]))
        units, cost, up = units + n, cost + n * l[1], up + l[2]
    end
    return units, cost, up
end

-- What a "Below vendor price" row gains, and how many it buys for that: a
-- stackable item all its units under a vendor's pay, any other one item
-- (bought singly). With money: only what it pays for, the cheapest first
function A.VendorGain(r, money)
    if not r.stacks then
        if money and money < r.minPrice then return 0, 0 end
        return r.each, 1
    end
    local gain, units = 0, 0
    for _, l in ipairs(r.under) do
        local n = money and math.min(l[2], math.floor(money / l[1])) or l[2]
        if n <= 0 then break end
        gain, units = gain + (r.sell - l[1]) * n, units + n
        if money then money = money - n * l[1] end
    end
    return gain, units
end

-- Each item's BelowVendor, made once per image and search ([image][itemID]
-- = it or false; weak: a replaced image's go)
local belowMade = setmetatable({}, { __mode = "k" })

-- (none yet: the cache's key without an image)
local NO_IMAGE = {}

-- The Buy tab's "Below vendor price": the last full scan's, the house's
-- browse since and the items' searches, as browse results, those gaining
-- the setting's copper or more (A.VendorGain) from listings returning its
-- percent (A.UnderVendor), the most first
function A.BelowVendor()
    local list, least, pct = {}, A.Settings().belowMin, A.Settings().belowPct
    local image = Store().image or NO_IMAGE
    belowMade[image] = belowMade[image] or {}
    local made = belowMade[image]
    for itemID in pairs(ImageItems()) do
        local b = made[itemID]
        if b == nil then
            local known
            b, known = BelowVendor(itemID, Listings(itemID))
            if known then made[itemID] = b or false end
        end
        -- (the cache keeps all under a vendor's pay: the return's setting can change;
        -- the cheapest first, so the rest return less)
        local under, units = {}, 0
        for _, l in ipairs(b and b.under or {}) do
            if not A.UnderVendor(l[1], b.sell, pct) then break end
            under[#under + 1], units = l, units + l[2]
        end
        if #under > 0 then
            local lowest = under[1][1]
            local r = { itemKey = AH.MakeItemKey(itemID), totalQuantity = units, minPrice = lowest,
                each = b.sell - lowest, sell = b.sell, under = under, stacks = b.stacks }
            r.gain, r.units = A.VendorGain(r)
            if r.gain >= least then list[#list + 1] = r end
        end
    end
    table.sort(list, function(a, b) return a.gain > b.gain end)
    return list
end

-- Bargains: listings well under what the item sells for. Against "now":
-- the odd few A.Market leaves out, far under the rest (a first scan
-- shows them); against its usual price: any, once that is known for
-- BARGAIN_DAYS scan days. Never against more than the lowest of usual, now, today's
-- now (the standard cut) and trend (the line through a falling price's scan days before today), so a falling price is no bargain. Made from the image, the browse and searches, kept this session
-- (Bargained): { usual, trend (nil unless falling), now, today (now, the standard cut; nil when few), kept (the price the cut keeps from), listings
-- BARGAIN_KEEP or more under either }, so A.Bargains can take any of the
-- setting's shares. nil: none.
-- (BARGAIN_KEEP: the smallest share Bargains at offers, AuctionEditor.lua)
local BARGAIN_DAYS, BARGAIN_KEEP = 3, 0.2
local BARGAIN_NEXT = 5          -- the listings after a bargain the Bargains list shows beside it
A.BARGAIN_DAYS = BARGAIN_DAYS
local TREND_FIT_DAYS = 5

-- The middle of a list of numbers (sorted in place)
local function MedianOf(values)
    table.sort(values)
    local mid = (#values + 1) / 2
    return (values[math.floor(mid)] + values[math.ceil(mid)]) / 2
end

-- Where a falling price lies at its last scan day before today: the robust line (Theil-Sen: the median
-- slope of all pairs of days) through the chart's last such days' "now", in log space (a steady percent fall
-- is one line). Today is left out, so a listing recorded as today's price cannot move it.
-- nil: under TREND_FIT_DAYS such days, or not falling both by TREND_MIN percent along the line
-- and by the last two days' median under the first two's.
-- ponytail: all pairs, n <= chartDays (14 by default: 91); a single low day cannot pull the median slope
local function Trend(itemID)
    local today, days = Today(), {}
    for _, h in ipairs(A.History(itemID, A.Settings().keepDays)) do
        if h.day < today then days[#days + 1] = h end
    end
    local first = math.max(1, #days - A.Settings().chartDays + 1)
    local n = #days - first + 1
    if n < TREND_FIT_DAYS then return nil end
    local xs, ys, slopes = {}, {}, {}
    for i = first, #days do
        -- (days counted from the first, so the fit's last bit does not depend on the date)
        xs[#xs + 1], ys[#ys + 1] = days[i].day - days[first].day, math.log(math.max(days[i].now, 1))
    end
    for i = 1, n do
        for j = i + 1, n do slopes[#slopes + 1] = (ys[j] - ys[i]) / (xs[j] - xs[i]) end
    end
    local slope = MedianOf(slopes)
    if 1 - math.exp(slope * (xs[n] - xs[1])) < TREND_MIN / 100 then return nil end
    -- (falling only when both last days are under the first two: one low day is no fall)
    if math.max(days[#days].now, days[#days - 1].now) >= MedianOf({ days[first].now, days[first + 1].now }) then return nil end
    local offsets = {}
    for i = 1, n do offsets[i] = ys[i] - slope * xs[i] end
    return math.floor(math.exp(MedianOf(offsets) + slope * xs[n]) + 0.5)
end

-- Against the lowest of usual, now, today's now (the standard cut) and trend (a falling price's line): a falling price is no bargain.
-- Without a usual price only a listing the cut left out counts.
local function Ref(b)
    local ref = math.min(b.usual or math.huge, b.now or math.huge, b.today or math.huge, b.trend or math.huge)
    if ref < math.huge then return ref, ref == b.trend and "trend" or ref == b.usual and "usual" or "now" end
end

-- What a price is a bargain against, share or more under it: ref, "now" / "usual" / "trend"
local function Against(b, price, share)
    local ref, what = Ref(b)
    if ref and (b.usual or (b.now and price < b.kept)) and price <= ref * (1 - share) then return ref, what end
end

local function Bargain(itemID, list)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local usual, days = A.MarketPrice(itemID)
    if usual and days < BARGAIN_DAYS then usual = nil end
    local now, kept, _, few = A.Market(list)
    local today = not few and now or nil
    local b = { usual = usual, now = not few and kept > 1 and now or nil, today = today, kept = list[kept][1], listings = {} }
    -- (the line only lowers the reference: asked only where the cheapest is a bargain without it)
    if usual and list[1][1] <= Ref(b) * (1 - BARGAIN_KEEP) then b.trend = Trend(itemID) end
    for _, l in ipairs(list) do
        if Against(b, l[1], BARGAIN_KEEP) then b.listings[#b.listings + 1] = { math.ceil(l[1]), l[2] } end
    end
    return #b.listings > 0 and b or nil
end

-- The item's Bargain, made once per image and search ([image][itemID] =
-- bargain, false (listed, none a bargain) or NOT_LISTED; weak: a replaced image's go)
local NOT_LISTED = {}
local bargained = setmetatable({}, { __mode = "k" })
local function Bargained(itemID)
    local image = Store().image or NO_IMAGE
    bargained[image] = bargained[image] or {}
    local made = bargained[image]
    if made[itemID] == nil then
        local list = Listings(itemID)
        if list and #list > 0 then made[itemID] = Bargain(itemID, list) or false else made[itemID] = NOT_LISTED end
    end
    -- (2nd result: listed; listed with no bargain, nothing is one, whatever its usual price)
    local b = made[itemID]
    return b ~= NOT_LISTED and b or nil, b ~= NOT_LISTED
end

-- Every item's Bargain made again (after its prices changed)
function A.BargainsChanged()
    wipe(bargained)
end

-- The whole house browsed (the Buy tab's "Below vendor price" between full
-- scans, the server allowing one in 15 minutes): each item's lowest now
-- over the image's; all: every part of it came
-- Browse results by item: { [itemID] = { lowest, quantity } } (gear: an
-- item's versions each a result, its lowest the cheapest, their quantities
-- together)
local function ByItem(results)
    local items = {}
    for _, r in ipairs(results or {}) do
        local id = r.itemKey and r.itemKey.itemID
        if id and r.minPrice and r.minPrice > 0 then
            local had = items[id]
            items[id] = { math.min(had and had[1] or r.minPrice, r.minPrice), (had and had[2] or 0) + (r.totalQuantity or 0) }
        end
    end
    return items
end

function A.BrowseHouse(results, all)
    local house = A.House()
    local image = Store().image or NO_IMAGE
    local items = ByItem(results)
    for id, item in pairs(items) do
        local price = item[1]
        if Browsed(house)[id] ~= price then
            Browsed(house)[id] = price
            if belowMade[image] then belowMade[image][id] = nil end
            if bargained[image] then bargained[image][id] = nil end
        end
    end
    if all then
        -- (results: all of the browse's so far; complete, what a browse before
        -- kept and this one lacks is gone now)
        local kept = Browsed(house)
        for id in pairs(kept) do
            if not items[id] then kept[id] = nil end
        end
        Store(house).browsedAll = true
        belowMade[image], bargained[image] = nil, nil
    end
end

-- A price of the item against the last scan's bargains (else its usual
-- price): ref, "now" / "usual" / "trend"; nil: no bargain at the setting's share
function A.BargainAgainst(itemID, price)
    local share = A.Settings().bargainShare / 100
    local b, listed = Bargained(itemID)
    if b then return Against(b, price, share) end
    if listed then return end
    local usual, days = A.MarketPrice(itemID)
    if usual and days >= BARGAIN_DAYS then return Against({ usual = usual, trend = Trend(itemID) }, price, share) end
end

function A.BargainLimit(itemID)
    local keep = 1 - A.Settings().bargainShare / 100
    local b, listed = Bargained(itemID)
    local usual = b and b.usual
    if not b and not listed then
        local days
        usual, days = A.MarketPrice(itemID)
        if usual and days < BARGAIN_DAYS then usual = nil end
    end
    local ref = Ref({ usual = usual, now = b and b.now, today = b and b.today, trend = usual and Trend(itemID) or nil })
    local limit = ref and math.floor(ref * keep) or 0
    if not usual then limit = b and b.now and math.min(math.ceil(b.kept) - 1, limit) or 0 end
    return limit > 0 and limit or nil
end

-- The Buy tab's "Bargains": what is listed at least the setting's share
-- under now or its usual price, as browse results, the most saved first
function A.Bargains()
    local share = A.Settings().bargainShare / 100
    local list = {}
    for itemID in pairs(ImageItems()) do
        local b = Bargained(itemID)
        local units, saving, lowest, ref, against, under = 0, 0, nil, nil, nil, {}
        for _, l in ipairs(b and b.listings or {}) do
            local r, what = Against(b, l[1], share)
            if r then
                units, saving = units + l[2], saving + (r - l[1]) * l[2]
                under[#under + 1] = l
                if not lowest or l[1] < lowest then lowest, ref, against = l[1], r, what end
            end
        end
        if units > 0 then
            local stack = select(8, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(itemID))
            -- (the listings after the bargains, the cheapest first: real bargain or the others' nonsense?)
            local dearest, after = under[#under][1], {}
            for _, l in ipairs(Listings(itemID) or {}) do
                if l[1] > dearest then after[#after + 1] = { math.ceil(l[1]), l[2] } end
            end
            table.sort(after, function(a, b) return a[1] < b[1] end)
            for i = #after, BARGAIN_NEXT + 1, -1 do after[i] = nil end
            list[#list + 1] = { itemKey = AH.MakeItemKey(itemID), totalQuantity = units, minPrice = lowest,
                saving = math.floor(saving), ref = ref, against = against, under = under, after = after,
                stacks = (stack or 1) > 1 }
        end
    end
    table.sort(list, function(a, b) return a.saving > b.saving end)
    return list
end

---------------------------------------------------------------------------
-- Sales, from two full scans' images (as Auctioneer's Stat-Purchased): an
-- auction gone before its time could have run out was bought. Its time
-- left band says how long it had at least: the end of the band below
-- (auctions of 2, 8 and 24 hours; bands to 30 min, 2 h, 8 h, 24 h).
-- A seller's auction gone as the same seller lists the item cheaper is a
-- cancel; one come back with fewer at its price was partly bought. Of
-- goods that stack, one gone dearer than the cheapest still up wasn't
-- bought (the server sells a commodity cheapest first). Other
-- cancels count as sales: an upper bound, good for fast against slow.
-- Kept per house: sold[itemID][day] = units, watched[day] = seconds the
-- scans compared covered.
---------------------------------------------------------------------------
local AT_LEAST = { [0] = 0, [1] = 1800, [2] = 7200, [3] = 28800 }
A.AT_LEAST = AT_LEAST
local WATCH_MAX = AT_LEAST[3]

local function Key(a, seller)
    return tostring(seller) .. "," .. a[2] .. "," .. a[3] .. "," .. a[4]
end

-- The item's auctions in the new image, the old image's that are gone, how many of each new one's key
-- are not matched to an old one (up), and the old auction each new one (by index) matches (nil: none)
local function Match(old, new, itemID)
    -- (still up: by seller and the rest; whoever's, by the rest alone)
    local up, any, keys, slots, matched = {}, {}, {}, {}, {}
    local now = Auctions(new, itemID)
    for i, a in ipairs(now) do
        local k, loose = Key(a, a[1]), Key(a, false)
        up[k], any[loose] = (up[k] or 0) + 1, (any[loose] or 0) + 1
        keys[loose] = keys[loose] or {}
        table.insert(keys[loose], k)
        slots[k] = slots[k] or {}
        table.insert(slots[k], i)
    end
    local gone = {}
    for _, a in ipairs(Auctions(old, itemID)) do
        local k, loose = Key(a, a[1]), Key(a, false)
        if (up[k] or 0) > 0 then
            up[k], any[loose] = up[k] - 1, any[loose] - 1
            matched[table.remove(slots[k])] = a
        elseif a[1] and (up[loose] or 0) > 0 then
            -- (still up, its seller not given this time)
            up[loose], any[loose] = up[loose] - 1, any[loose] - 1
            matched[table.remove(slots[loose])] = a
        elseif not a[1] and (any[loose] or 0) > 0 then
            -- (its seller not given last time: anyone's like it)
            any[loose] = any[loose] - 1
            for _, other in ipairs(keys[loose]) do
                if up[other] > 0 then
                    up[other] = up[other] - 1
                    matched[table.remove(slots[other])] = a
                    break
                end
            end
        else
            gone[#gone + 1] = a
        end
    end
    return now, gone, up, matched
end

-- Units of the item bought between the images, elapsed seconds apart (now, gone, up: Match's)
local function SoldBetween(now, gone, up, elapsed)
    -- (listed since: by seller, to tell cancels and part buys)
    local fresh = {}
    for _, a in ipairs(now) do
        local k = Key(a, a[1])
        if a[1] and (up[k] or 0) > 0 then
            up[k] = up[k] - 1
            fresh[a[1]] = fresh[a[1]] or {}
            table.insert(fresh[a[1]], a)
        end
    end
    -- (goods that stack: gear's versions differ, a dearer one can be the one wanted)
    local cheapest, stacks = math.huge, false
    for _, a in ipairs(now) do
        if a[4] > 0 then cheapest = math.min(cheapest, a[4] / a[2]) end
        stacks = stacks or a[2] > 1
    end
    for _, a in ipairs(gone) do stacks = stacks or a[2] > 1 end
    if not stacks then cheapest = math.huge end
    local sold, copper = 0, 0
    for _, a in ipairs(gone) do
        -- (one without a buyout gone early: cancelled, a bid wins only at its end)
        local least = a[5] and AT_LEAST[a[5]]
        if a[4] > 0 and least and elapsed < least and a[4] / a[2] <= cheapest then
            local units, unit = a[2], a[4] / a[2]
            for _, f in ipairs(a[1] and fresh[a[1]] or {}) do
                local each = f[4] / f[2]
                if each < unit then units = 0 break end
                if each == unit and f[2] < a[2] then units = math.min(units, a[2] - f[2]) end
            end
            sold, copper = sold + units, copper + units * unit
        end
    end
    return sold, math.floor(copper)
end

-- The new image's entries of an item with the age of each auction that was up in the old image:
-- the old age plus the minutes between the scans, as a 6th field (none for a new one)
-- ponytail: whole minutes, up to 30 s of drift per scan; seconds (5 digits) if exactness ever matters
local function Aged(entries, matched, elapsed)
    local minutes, i, list = math.floor(elapsed / 60 + 0.5), 0, {}
    for entry in entries:gmatch("[^;]+") do
        i = i + 1
        local was = matched[i]
        local age = was and was[6] + minutes or 0
        list[i] = age > 0 and entry .. "," .. age or entry
    end
    return table.concat(list, ";")
end

-- Sales between the house's last image and this scan's, into its days;
-- the age of the auctions still up, into the new image
local AGE_MAX = 24 * 3600
local function CompareScans(prices, new)
    local old = prices.image
    local elapsed = old and old.at and new.at - old.at
    if not elapsed or elapsed <= 0 or elapsed > AGE_MAX then return end
    local watch = elapsed <= WATCH_MAX
    local day = Today()
    if watch then
        prices.watched = prices.watched or {}
        prices.watched[day] = (prices.watched[day] or 0) + elapsed
    end
    for itemID in pairs(old.items) do
        local now, gone, up, matched = Match(old, new, itemID)
        local n, copper = 0, 0
        if watch then n, copper = SoldBetween(now, gone, up, elapsed) end
        if new.items[itemID] then new.items[itemID] = Aged(new.items[itemID], matched, elapsed) end
        if n > 0 then
            prices.sold = prices.sold or {}
            local days = prices.sold[itemID] or {}
            prices.sold[itemID] = days
            local units, had = SoldDay(days[day] or 0)
            -- (a day's units kept without copper: priced as these)
            had = had or math.floor(copper / n * units)
            days[day] = (units + n) .. ":" .. (had + copper)
        end
    end
end

-- The item's sales a day here, from the scans: { [day] = { units, copper } }
-- (a day kept before prices were: none)
function A.SoldDays(itemID, house)
    local list = {}
    local prices = Store(house)
    for day, v in pairs(prices.sold and prices.sold[itemID] or {}) do
        local units, copper = SoldDay(v)
        if copper and units > 0 then list[day] = { units, copper } end
    end
    return list
end

-- Units sold over the last `days` (default the chart's) and the hours the
-- scans watched in them (nil: never watched); house: default A.House()
function A.Sold(itemID, days, house)
    local prices = Store(house)
    local from = Today() - (days or A.Settings().chartDays)
    local units, watched = 0, 0
    for day, s in pairs(prices.watched or {}) do
        if day > from then watched = watched + s end
    end
    if watched == 0 then return nil end
    for day, v in pairs(prices.sold and prices.sold[itemID] or {}) do
        if day > from then units = units + SoldDay(v) end
    end
    return units, watched / 3600
end

-- How fast it sells here: units a day and the hours the scans watched,
-- "≈ 40 sold a day · watched 6 h"; nil: watched under WATCH_MIN hours.
-- With at = { listings, price, qty }: the time until one more listed at the
-- lowest price goes (no qty) or until `qty` of the player's own go at `price`;
-- the units listed at that price or under it (own ones too) sell first
local WATCH_MIN = 2
local function Duration(hours)
    if hours < 1 then return "≈ " .. math.max(1, math.floor(hours * 60 + 0.5)) .. " min" end
    if hours < 48 then return "≈ " .. math.floor(hours + 0.5) .. " h" end
    return "≈ " .. math.floor(hours / 24 + 0.5) .. " days"
end
function A.SaleText(itemID, house, at)
    local units, hours = A.Sold(itemID, nil, house)
    if not units or hours < WATCH_MIN then return nil end
    local perHour = units / hours
    local perDay = perHour * 24
    local text
    if units == 0 then
        text = "none sold"
    elseif perDay < 1 then
        text = "< 1 sold a day"
    else
        text = "≈ " .. math.floor(perDay + 0.5) .. " sold a day"
    end
    text = text .. " · watched " .. math.floor(hours) .. " h"
    if units > 0 and at and at.listings and at.price then
        -- (goods that stack only, as SoldBetween: gear's sales count every
        -- version at any price, so they say nothing of a time at this one)
        local ahead, stacks = 0, false
        for _, l in ipairs(at.listings) do
            if l.unit <= at.price then ahead = ahead + l.count end
            stacks = stacks or l.count > 1
        end
        if not stacks then
            -- no time part
        elseif at.qty then
            text = text .. " · yours in " .. Duration((ahead + at.qty) / perHour) .. " at this price"
        else
            text = text .. " · one at the lowest price in " .. Duration((ahead + 1) / perHour)
        end
    end
    return "|cffd8ccb0" .. text .. "|r"
end

local function FinishScan()
    reader:Hide()
    local items = 0
    for itemID, list in pairs(scan.byItem or {}) do
        A.Record(itemID, Summarize(list))
        items = items + 1
    end
    local image = {}
    for itemID, list in pairs(scan.image) do image[itemID] = table.concat(list, ";") end
    local prices = Store()
    prices.scannedAt = time()
    -- (an empty scan is the server's failure, not an empty house)
    if scan.read > 0 then
        local new = { at = scan.at, owners = scan.owners, items = image }
        -- ponytail: every item compared in this one frame, in chunks like the reading if it stutters
        CompareScans(prices, new)
        prices.image = new
        wipe(searched[A.House()])
        prices.browsed, prices.browsedAll = nil, nil
    end
    IF.Print("auction scan done: " .. (scan.read or 0) .. " auctions, " .. items .. " items priced.")
    scan.state, scan.byItem, scan.image, scan.owners, scan.ownerOf = "idle", nil, nil, nil, nil
    Changed()
end

reader:SetScript("OnUpdate", function()
    local last = math.min(scan.total - 1, scan.read + CHUNK - 1)
    local byItem, image, owners, ownerOf = scan.byItem, scan.image, scan.owners, scan.ownerOf
    for i = scan.read, last do
        -- name, texture, count, quality, usable, level, levelType, minBid,
        -- minIncrement, buyout, bid, highBidder, bidderFull, owner,
        -- ownerFull, saleStatus, itemID
        local _, _, count, _, _, _, _, minBid, _, buyout, _, _, _, owner, _, _, itemID = AH.GetReplicateItemInfo(i)
        if itemID and count and count > 0 then
            if buyout and buyout > 0 then
                local list = byItem[itemID]
                if not list then
                    list = {}
                    byItem[itemID] = list
                end
                list[#list + 1] = { buyout / count, count }
            end
            -- (the image: every auction, its seller a number, 0: none given)
            local o = 0
            if owner and owner ~= "" then
                o = ownerOf[owner]
                if not o then
                    owners[#owners + 1] = owner
                    o = #owners
                    ownerOf[owner] = o
                end
            end
            local list = image[itemID]
            if not list then
                list = {}
                image[itemID] = list
            end
            list[#list + 1] = o .. "," .. count .. "," .. (minBid or 0) .. "," .. (buyout or 0) .. ","
                .. (AH.GetReplicateItemTimeLeft(i) or "")
        end
    end
    scan.read = last + 1
    if scan.read >= scan.total then FinishScan() end
end)

local function StartReading()
    scan.state, scan.read, scan.byItem, scan.at = "reading", 0, {}, time()
    scan.image, scan.owners, scan.ownerOf = {}, {}, {}
    scan.total = AH.GetNumReplicateItems() or 0
    if scan.total == 0 then return FinishScan() end
    reader:Show()
end

---------------------------------------------------------------------------
-- A search for one item: fn(listings) once its results are in (nil: no
-- answer); listings: { { unit, count, own, auctionID (, total, link,
-- itemLevel: an item's) }, bidOnly = how many are up with no buyout },
-- cheapest first. Its numbers are kept (A.Listed: for every view). One
-- at a time: one of the same item joins the search under way, another's
-- ends it unanswered. Auctions bought this visit are left out
-- (A.MarkBought).
-- The answer is the first results after it is sent, once the server has
-- sent them all; empty ones wait EMPTY_WAIT for more (the list cleared
-- first, its auctions after). No event in POLL_AFTER: its results read
-- (some clients send none, as Auctioneer found).
---------------------------------------------------------------------------
local EMPTY_WAIT, POLL_AFTER = 0.4, 1
local search
local bought = {}   -- auctionID -> true: the server lists them a moment longer
local listed = { A = {}, H = {}, N = {} }   -- [house][itemID] = its last search's listings

function A.MarkBought(auctionID)
    bought[auctionID] = true
end

-- The item's listings from its last search (nil: none this session; at: when);
-- itemLevel: gear's own, those of that level when there are any
function A.Listed(itemID, itemLevel)
    local all = listed[A.House()][itemID]
    if not (all and itemLevel) then return all end
    local same = { bidOnly = all.bidOnly, at = all.at }
    for _, l in ipairs(all) do
        if l.itemLevel == itemLevel then same[#same + 1] = l end
    end
    return #same > 0 and same or all
end

-- The house's market data gone (the player's own prices and sales stay)
function A.Clear()
    local prices = Store()
    prices.items, prices.scannedAt, prices.image, prices.sold, prices.watched = {}, nil, nil, nil, nil
    prices.browsed, prices.browsedAll = nil, nil
    wipe(searched[A.House()])
    wipe(listed[A.House()])
    belowMade[NO_IMAGE], bargained[NO_IMAGE] = nil, nil
end

local function KeyText(key)
    return key and (key.itemID .. ":" .. (key.itemLevel or 0) .. ":" .. (key.itemSuffix or 0)) or ""
end

local function Same(s, itemID, commodity, itemLevel, itemKey)
    return s.itemID == itemID and s.commodity == commodity and s.itemLevel == itemLevel
        and KeyText(s.itemKey) == KeyText(itemKey)
end

local poller = CreateFrame("Frame")
poller:Hide()

-- Its callers told (listings, or nil: no answer)
local function Finish(s, listings)
    for _, fn in ipairs(s.fns) do fn(listings) end
end

---------------------------------------------------------------------------
-- The house's messages, buying first. The client sends one about every
-- 0.7 s (A.Free: ready for the next); one sent before is queued and goes
-- then, but a second queued drops one of them. The client
-- takes a bid only on an auction of its last search (A.lastQuery: every
-- message that asks for a list sets it).
-- A buy goes once A.Takes(): free, or none queued (it waits its turn).
-- Messages in the background (live refreshes, the house's browse, the
-- player's own auctions) go only while A.Quiet(): free, no buy under
-- way or about to be (A.buying, the item screen's), no search waiting or
-- unanswered. So a buy goes first, then a search, then the background.
-- With an item's screen in front (A.focused) only its own refresh (live)
-- goes: the rest waits for the focus to move on. The live refresh goes on
-- while a press is only coming (A.buying(live)), and waits a second after
-- an answer with a new offer: the line is then the press's.
-- The server takes 100 searches a minute: the background stops at 90, the
-- last 10 are the player's, and none goes at 100. A buy is no search.
-- ponytail: only our own searches count (another addon's or the game's
-- window's don't); a hooksecurefunc on the two search calls would count them.
---------------------------------------------------------------------------
local SEARCH_LIMIT, SEARCH_RESERVE, SEARCH_MINUTE = 100, 10, 60
A.searchedAt = {}   -- the times of the searches sent, oldest first

local function SearchesInMinute()
    local t, now = A.searchedAt, GetTime()
    while t[1] and now - t[1] >= SEARCH_MINUTE do table.remove(t, 1) end
    return #t
end

local queued   -- a message waits in the client's queue

function A.Free()
    return not (AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady())
end

function A.Takes()
    return A.Free() or not queued
end

A.buying = function() return false end

A.focused = function() return false end

function A.Quiet(live)
    return A.IsOpen() and A.Free() and not A.buying(live) and not search and (live or not A.focused())
        and SearchesInMinute() < SEARCH_LIMIT - SEARCH_RESERVE
end

local function Send()
    if not search or search.sent then return end
    -- (sent once it is: the poller asks each frame)
    if not A.Free() or SearchesInMinute() >= SEARCH_LIMIT then return end
    local key = search.itemKey or AH.MakeItemKey(search.itemID)
    if search.commodity then
        AH.SendSearchQuery(key, { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }, false)
    elseif search.itemKey then
        -- (buying: that exact item, its auctions one by one)
        AH.SendSearchQuery(key, { { sortOrder = Enum.AuctionHouseSortOrder.Buyout, reverseSort = false } }, false)
    else
        AH.SendSellSearchQuery(key, { { sortOrder = Enum.AuctionHouseSortOrder.Buyout, reverseSort = false } }, false)
    end
    search.sent, search.sentAt = true, GetTime()
    A.searchedAt[#A.searchedAt + 1] = search.sentAt
    A.lastQuery = search
end

-- itemLevel: gear's own (results of that level preferred, when there are
-- any); itemKey: a browse result's (buying), searched as it is
function A.Search(itemID, commodity, itemLevel, fn, itemKey)
    local s = search
    if s and Same(s, itemID, commodity, itemLevel, itemKey) then
        s.fns[#s.fns + 1] = fn
        return
    end
    search = nil
    if s then Finish(s, nil) end
    search = { itemID = itemID, commodity = commodity, itemLevel = itemLevel, fns = { fn }, itemKey = itemKey,
        startedAt = GetTime() }
    Send()
    poller:Show()
end

-- The search's results as they are: all, shown (gear: its level's, when
-- any); nil: more asked for (a long list comes in parts)
local function Read(s)
    local all, same, bidOnly = {}, {}, 0
    if s.commodity then
        local id = s.itemID
        -- (more asked for only of a list begun: no event and none in, a gone
        -- item's, is empty; asked for, the server never sends it)
        if AH.HasFullCommoditySearchResults and not AH.HasFullCommoditySearchResults(id)
            and (s.heard or (AH.GetNumCommoditySearchResults(id) or 0) > 0) then
            AH.RequestMoreCommoditySearchResults(id)
            return nil
        end
        for i = 1, AH.GetNumCommoditySearchResults(id) or 0 do
            local r = AH.GetCommoditySearchResultInfo(id, i)
            if r and r.quantity > 0 and not bought[r.auctionID] then
                if r.unitPrice and r.unitPrice > 0 then
                    all[#all + 1] = { unit = r.unitPrice, count = r.quantity, own = (r.numOwnerItems or 0),
                        auctionID = r.auctionID }
                else
                    bidOnly = bidOnly + 1
                end
            end
        end
    else
        local key = s.heardKey or s.itemKey or AH.MakeItemKey(s.itemID)
        if AH.HasFullItemSearchResults and not AH.HasFullItemSearchResults(key)
            and (s.heard or (AH.GetNumItemSearchResults(key) or 0) > 0) then
            AH.RequestMoreItemSearchResults(key)
            return nil
        end
        for i = 1, AH.GetNumItemSearchResults(key) or 0 do
            local r = AH.GetItemSearchResultInfo(key, i)
            if r and r.quantity > 0 and not bought[r.auctionID] then
                if r.buyoutAmount and r.buyoutAmount > 0 then
                    -- (a search result's buyout is a unit's, quantity how many are
                    -- up at it, as the game's own sell window reads it; a buy costs it)
                    local l = { unit = r.buyoutAmount, total = r.buyoutAmount, count = r.quantity,
                        own = r.containsOwnerItem and r.quantity or 0, auctionID = r.auctionID, link = r.itemLink,
                        itemLevel = r.itemKey and r.itemKey.itemLevel }
                    all[#all + 1] = l
                    if s.itemLevel and l.itemLevel == s.itemLevel then same[#same + 1] = l end
                else
                    -- (a bid only: up, but no price to buy it at)
                    bidOnly = bidOnly + 1
                end
            end
        end
    end
    local shown = #same > 0 and same or all
    all.bidOnly, shown.bidOnly = bidOnly, bidOnly
    return all, shown
end

-- What others list of an item, as an answer or a buy of ours left it: the
-- deals made from it anew
local function Others(itemID, all)
    local others = {}
    for _, l in ipairs(all) do
        if l.count > l.own then others[#others + 1] = { l.unit, l.count - l.own } end
    end
    searched[A.House()][itemID] = others
    local image = Store().image or NO_IMAGE
    if bargained[image] then bargained[image][itemID] = nil end
    if belowMade[image] then belowMade[image][itemID] = nil end
end
A.Left = Others

-- all: every listing of the item, kept as the day's state (a key of gear
-- holds all its versions); shown: what the caller gets
local function Answer(s, all, shown)
    search = nil
    table.sort(all, function(a, b) return a.unit < b.unit end)
    if shown ~= all then table.sort(shown, function(a, b) return a.unit < b.unit end) end
    all.at = GetTime()
    listed[A.House()][s.itemID] = all
    local plain = {}
    for i, l in ipairs(all) do plain[i] = { l.unit, l.count } end
    Others(s.itemID, all)
    -- (only bids up: none to buy, but not "none listed")
    local changed
    if #plain > 0 then
        changed = A.Record(s.itemID, Summarize(plain))
    elseif all.bidOnly == 0 then
        changed = A.Record(s.itemID)
    end
    -- (the core's verdicts weigh it again only when its numbers moved:
    -- a live item is answered every second)
    if changed then Changed() end
    s.answeredAt, s.shown = GetTime(), shown
    Finish(s, shown)
end

-- An event for the search: its results read, answered once all there
-- (empty: after EMPTY_WAIT, unless more come)
local function Heard(s)
    s.heard = s.heard or GetTime()
    local all, shown = Read(s)
    if not all then return end
    if #all == 0 and all.bidOnly == 0 and not s.emptyAt then
        s.emptyAt = GetTime()
        return
    end
    Answer(s, all, shown)
end

-- The last search sent, if it is this one's and answered within the last
-- `within` seconds: its listings (a bid on them goes), else nil
function A.Fresh(itemID, commodity, itemKey, within)
    local q = A.lastQuery
    if type(q) == "table" and q.answeredAt and Same(q, itemID, commodity, nil, itemKey)
        and GetTime() - q.answeredAt < within then
        return q.shown
    end
end

-- The client's own results of an item, none asked for (a purchase's
-- refresh): read and kept as an answer, fn(listings); false: a search
-- under way (it answers), or not all there
function A.Reread(itemKey, fn)
    if search then return false end
    local s = { itemID = itemKey.itemID, itemKey = itemKey, heardKey = itemKey, fns = { fn }, sentAt = GetTime() }
    local all, shown = Read(s)
    if not all then return false end
    Answer(s, all, shown)
    return true
end

-- (results come before ours is sent too: the client's own, a purchase's
-- refresh, its auctions as they were; only an answer to ours is taken.
-- The server sends a long list in parts: the rest is asked for first.)
local function CommodityResults(itemID)
    local s = search
    if not (s and s.sent and s.commodity and s.itemID == itemID) then return end
    Heard(s)
end

local function ItemResults(itemKey)
    local s = search
    if not (s and s.sent and not s.commodity and itemKey and itemKey.itemID == s.itemID) then return end
    s.heardKey = itemKey
    Heard(s)
end

---------------------------------------------------------------------------
-- Live prices: the item in front (A.Watch{ itemID, commodity, itemLevel,
-- itemKey, fn(listings), paused() }, returned) searched again
-- REFRESH_EVERY seconds while the auction house is open and the server
-- takes it, in place of the one watched before; A.StopWatch(w) stops it
---------------------------------------------------------------------------
local REFRESH_EVERY = 0.66
local watch

function A.Watch(w)
    if watch and Same(watch, w.itemID, w.commodity, w.itemLevel, w.itemKey) then w.last = watch.last end
    watch = w
    poller:Show()
    return w
end

function A.StopWatch(w)
    if w and watch == w then watch = nil end
end

function A.Watching(w)
    return w ~= nil and watch == w
end

-- The item's answer time while watch w runs and its newest answer is young (else nil)
function A.LiveSince(w, listings)
    local at = listings and listings.at
    if at and A.Watching(w) and GetTime() - at < A.LIVE_STALE then return at end
end

-- A view's age badge for an item (itemLevel: gear's own)
function A.WatchBadge(w, itemID, itemLevel)
    return A.AgeBadge(A.LiveSince(w, A.Listed(itemID, itemLevel)))
end

local function WatchTick(now)
    local w = watch
    if not w or not A.Quiet(true) or (w.paused and w.paused()) then return end
    if now - (w.last or 0) < REFRESH_EVERY then return end
    w.last = now
    A.Search(w.itemID, w.commodity, w.itemLevel, function(listings)
        if listings and watch == w then w.fn(listings) end
    end, w.itemKey)
end

poller:SetScript("OnUpdate", function()
    local now, s = GetTime(), search
    if not s then
        if not watch then poller:Hide() end
        return WatchTick(now)
    end
    if not s.sent then Send() end
    if now - s.startedAt > SEARCH_TIMEOUT then
        search = nil
        return Finish(s, nil)
    end
    if not s.sent then return end
    -- (empty: the wait over, what there is; no event at all: read anyway,
    -- more asked for at most once a second)
    local late = not s.heard and now - s.sentAt >= POLL_AFTER
    if (s.emptyAt and now - s.emptyAt >= EMPTY_WAIT) or (late and now - (s.readAt or 0) >= 1) then
        s.readAt = now
        local all, shown = Read(s)
        if not all then return end
        if late and not s.emptyAt and #all == 0 and all.bidOnly == 0 then
            s.emptyAt = now
            return
        end
        Answer(s, all, shown)
    end
end)

-- The cheapest price steps of a search's listings, each price's units together:
-- { { unit, count, own } }, at most `most` (default OFFER_STEPS)
local OFFER_STEPS = 4
function A.OfferSteps(listings, most)
    local steps = {}
    for _, l in ipairs(listings or {}) do
        local last = steps[#steps]
        if last and last.unit == l.unit then
            last.count, last.own = last.count + l.count, last.own + (l.own or 0)
        elseif #steps < (most or OFFER_STEPS) then
            steps[#steps + 1] = { unit = l.unit, count = l.count, own = l.own or 0 }
        else
            break
        end
    end
    return steps
end

-- What is up of it, from a search's listings: "4 offers, 23 up"; nil: none up
function A.OffersText(listings)
    local bids = listings and listings.bidOnly or 0
    local bidText = bids > 0 and ("|cff9d917a" .. bids .. " with bids only|r") or nil
    if not listings or #listings == 0 then return bidText end
    local units = 0
    for _, l in ipairs(listings) do units = units + l.count end
    return #listings .. (#listings == 1 and " offer, " or " offers, ") .. units .. " up"
        .. (bidText and ("  ·  " .. bidText) or "")
end

-- The Buy list's results: each one's lowest and how many are up kept
function A.RecordBrowse(results)
    local changed = false
    for id, item in pairs(ByItem(results)) do
        if not A.Listed(id) then changed = A.Browsed(id, item[1], item[2]) or changed end
    end
    if changed then Changed() end
end

-- The price last set by hand for an item (a unit), per house: where its
-- next sale starts
function A.MyPrice(itemID)
    local mine = Store().myPrices
    return mine and mine[itemID]
end

function A.SetMyPrice(itemID, price)
    local prices = Store()
    prices.myPrices = prices.myPrices or {}
    prices.myPrices[itemID] = price
end

---------------------------------------------------------------------------
-- The price to ask a unit. listings: a search's (or nil); vendor: what a
-- vendor pays a unit. Returns the price, the presets ({ key, price }:
-- the last price set by hand first, A.MyPrice), a warning (or nil) and the
-- preset it is.
---------------------------------------------------------------------------
A.PRESETS = { "undercut", "match", "market" }

local function Undercut(price)
    local how = A.Settings().undercut
    local share = how:match("^(%d+)%%$")
    local cut = share and math.max(1, math.floor(price * tonumber(share) / 100)) or tonumber(how) or 1
    return math.max(1, price - cut)
end

function A.Floor(vendor)
    if not A.Settings().vendorFloor or not vendor or vendor <= 0 then return 0 end
    return math.ceil(vendor / (1 - A.Cut()))
end

function A.Suggest(itemID, listings, vendor)
    -- The lowest anyone else asks; the lowest of all (ours may be under it);
    -- the odd few far under the rest left out (A.Market's cut)
    listings = listings or {}
    local plain = {}
    for i, l in ipairs(listings) do plain[i] = { l.unit, l.count } end
    local kept = #plain > 0 and select(2, A.Market(plain)) or 1
    local others, lowest
    for i = kept, #listings do
        local l = listings[i]
        lowest = lowest or l.unit
        if not others and l.own < l.count then others = l.unit end
    end
    local market = A.MarketPrice(itemID)
    -- (rounded to the house's step, up where that would go under the vendor floor)
    local floor = A.Floor(vendor)
    local function Ask(price)
        local asked = A.Round(math.max(price, floor))
        if asked < floor then asked = asked + 100 end
        return asked
    end
    local prices = {
        -- (the lowest is ours: matched, never undercut)
        undercut = others and ((lowest < others) and lowest or Undercut(others)),
        match = lowest,
        market = market,
    }
    local presets = {}
    for _, key in ipairs(A.PRESETS) do
        if prices[key] then presets[#presets + 1] = { key = key, price = Ask(prices[key]) } end
    end
    -- The setting's, else the first there is: undercut, match, market;
    -- with nothing known, three times what a vendor pays
    local want = A.Settings().pricing
    -- The last price set by hand for it: first, and where it starts
    local mine = A.MyPrice(itemID)
    if mine then
        table.insert(presets, 1, { key = "mine", price = Ask(mine) })
        want = "mine"
    end
    local chosen
    for _, p in ipairs(presets) do
        if p.key == want then chosen = p end
    end
    chosen = chosen or presets[1]
    local price = chosen and chosen.price or Ask(math.max((vendor or 0) * 3, 1))
    local warn
    if others and market and others < market * 0.7 then
        warn = "Lowest is " .. math.floor((1 - others / market) * 100 + 0.5) .. "% under its usual price"
    elseif not lowest and not market then
        warn = "No prices known: none listed, none scanned"
    elseif kept > 1 then
        warn = "Left out " .. (kept - 1) .. " listed far under the rest (from " .. A.Money(listings[1].unit) .. ")"
    end
    return price, presets, warn, chosen and chosen.key
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
IF.OnLogin(A.Prune)

---------------------------------------------------------------------------
-- Item tooltips: its usual price in each house on one line, the house open
-- (or open last) first; there "now" and the latest lowest; a bag stack's
-- whole, a unit's in brackets after it
---------------------------------------------------------------------------
local MARKS = { A = { "AllianceSymbol", "|cff4a8ff0A|r" }, H = { "HordeSymbol", "|cffe04a3aH|r" },
    N = { nil, "|cffd8ccb0N|r" } }
local OLD_DAYS = 3   -- a house's price this many days old or more: dimmed

-- The house's mark: its faction's symbol, else its letter
local function HouseMark(house)
    local atlas, letter = MARKS[house][1], MARKS[house][2]
    if atlas and IF.HasAtlas and IF.HasAtlas(atlas) then return "|A:" .. atlas .. ":14:14|a" end
    return letter
end

-- Money short for a line of several: no copper beside gold
local function ShortMoney(copper)
    return A.Money(copper >= 10000 and math.floor(copper / 100 + 0.5) * 100 or copper)
end

-- "[A] 1g 20s   [H] 1g 5s 2d": each house's usual price (else its latest
-- "now") times count, its age in days after it, dimmed when old
function A.HousesText(itemID, count)
    local parts = {}
    for _, h in ipairs(AcrossHouses(itemID)) do
        local text = ShortMoney((h.usual or h.now) * (count or 1)) .. (h.age > 0 and (" " .. h.age .. "d") or "")
        if h.age >= OLD_DAYS then text = "|cff9d917a" .. text .. "|r" end
        parts[#parts + 1] = HouseMark(h.house) .. " " .. text
    end
    return #parts > 0 and table.concat(parts, "   ") or nil
end

-- The auction window's line on the other houses: "Elsewhere: [H] 1g 5s 2d (-12%)",
-- their usual price (else their latest "now") against this house's; selling:
-- what it brings after each house's cut, more there green; buying: less
-- there green. nil: no other house has it.
local DEAL_PCT = 5
function A.ElsewhereText(itemID, selling)
    local list = AcrossHouses(itemID)
    local here = list[1] and list[1].house == A.House() and list[1] or nil
    local function Value(h) return (h.usual or h.now) * (selling and (1 - h.cut) or 1) end
    local parts = {}
    for _, h in ipairs(list) do
        if h ~= here then
            local value = Value(h)
            local text = HouseMark(h.house) .. " " .. ShortMoney(value) .. (h.age > 0 and (" " .. h.age .. "d") or "")
            if here then
                local pct = math.floor((value / Value(here) - 1) * 100 + 0.5)
                local good = selling and pct >= DEAL_PCT or not selling and pct <= -DEAL_PCT
                local bad = selling and pct <= -DEAL_PCT or not selling and pct >= DEAL_PCT
                text = text .. " " .. (good and "|cff5fd35f" or bad and "|cffff7a5c" or "|cff9d917a")
                    .. "(" .. (pct > 0 and "+" or "") .. pct .. "%)|r"
            end
            parts[#parts + 1] = text
        end
    end
    if #parts == 0 then return nil end
    return "Elsewhere" .. (selling and " after the cut" or "") .. ": " .. table.concat(parts, "   ")
end

local function TooltipPrices(tooltip, data)
    if not (IF.db and A.Settings().tooltip) then return end
    if tooltip ~= GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
    local itemID = data and data.id
    if not itemID or IF.Secret(itemID) or type(itemID) ~= "number" then return end
    local day = A.Latest(itemID)
    local none = A.NoneListed(itemID)
    -- A bag stack: what it all brings, a unit's after it
    -- (a merchant's or loot item button has no bag: GetBagID gives nil, which the game errors on)
    local owner = tooltip:GetOwner()
    local bag = owner and owner.GetBagID and owner:GetBagID()
    local stack = type(bag) == "number" and owner.GetID and C_Container and C_Container.GetContainerItemInfo
        and C_Container.GetContainerItemInfo(bag, owner:GetID())
    local count = stack and stack.itemID == itemID and stack.stackCount or 1
    local function Price(unit)
        if count == 1 then return A.Money(unit) end
        return A.Money(unit * count) .. " |cff9d917a(" .. A.Money(unit) .. ")|r"
    end
    local r, g, b = 0.79, 0.64, 0.35
    local of = count > 1 and (" ×" .. count) or ""
    local houses = A.HousesText(itemID, count)
    if not houses and not none then return end
    if houses then tooltip:AddDoubleLine("Auction: usually" .. of, houses, r, g, b, 1, 1, 1) end
    -- (this house's: how it moved and sells)
    if day then
        local trend, sells = A.TrendText(itemID), A.SaleText(itemID)
        local lately = trend and sells and (trend .. " · " .. sells) or trend or sells
        if lately then tooltip:AddDoubleLine("Auction: lately", lately, r, g, b) end
    end
    if none then tooltip:AddDoubleLine("Auction: lowest", "none listed", r, g, b, 0.62, 0.57, 0.48) end
    if not A.Settings().tooltipDetails then return end
    -- Details: each house's now and lowest, how many sell a day there; the player's own sales here
    for _, h in ipairs(AcrossHouses(itemID)) do
        local when = h.age == 0 and "" or h.age == 1 and " (yesterday)" or (" (" .. h.age .. " days ago)")
        local parts = {}
        if h.now and not h.few and h.now ~= h.lowest then parts[#parts + 1] = "now " .. Price(h.now) end
        parts[#parts + 1] = "lowest " .. Price(h.lowest) .. (h.few and " (few)" or "")
        parts[#parts + 1] = A.SaleText(itemID, h.house)
        tooltip:AddDoubleLine("  " .. HouseMark(h.house) .. " " .. A.HOUSE_NAMES[h.house] .. of .. when,
            table.concat(parts, " · "), r, g, b, 1, 1, 1)
    end
    local posted, sold, expired, cancelled, last = A.Own(itemID)
    if posted then
        tooltip:AddDoubleLine("Auction: your auctions", posted .. " posted · " .. sold .. " sold · " .. expired
            .. " expired · " .. cancelled .. " cancelled", r, g, b, 1, 1, 1)
        -- (what the sales asked, the days kept: a unit's on average, the last one's)
        local units, copper = 0, 0
        for _, d in pairs(A.OwnSoldDays(itemID)) do units, copper = units + d[1], copper + d[2] end
        if units > 0 then
            tooltip:AddDoubleLine("Auction: you sold for", A.Money(math.floor(copper / units)) .. " each"
                .. (last and (", last " .. A.Money(last)) or ""), r, g, b, 1, 1, 1)
        end
    end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        pcall(TooltipPrices, tooltip, data)
    end)
end

-- Probe: when the game's realm name comes back empty (IF.db.realmLog, at most 100 lines)
local function ProbeRealm(at)
    local log = IF.db and IF.db.realmLog
    if not log or #log >= 100 then return end
    local normalized = GetNormalizedRealmName and GetNormalizedRealmName()
    log[#log + 1] = ("%s %.1f %s: normalized=%q realm=%q"):format(date("%H:%M:%S"), GetTime() % 1000, at,
        tostring(normalized), tostring(GetRealmName()))
end
IF.OnLogin(function()
    IF.db.realmLog = IF.db.realmLog or {}
    if #IF.db.realmLog < 100 then IF.db.realmLog[#IF.db.realmLog + 1] = date("%Y-%m-%d %H:%M:%S") .. " login" end
    ProbeRealm("login")
end)
local realmProbe = CreateFrame("Frame")
realmProbe:RegisterEvent("PLAYER_ENTERING_WORLD")
realmProbe:RegisterEvent("AUCTION_HOUSE_SHOW")
realmProbe:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
realmProbe:SetScript("OnEvent", function(_, event) ProbeRealm(event) end)

local events = CreateFrame("Frame")
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE",
    "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_ADDED",
    "ITEM_SEARCH_RESULTS_ADDED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "OWNED_AUCTIONS_UPDATED",
    "AUCTION_CANCELED", "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT", "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, arg)
    if event == "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED" then
        queued = true
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT" or event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        queued = false
    elseif event == "AUCTION_HOUSE_SHOW" then
        queued = false
        A.open = true
        A.house = IF.Ledger.HouseHere()
        Realm().lastHouse = A.house
        if A.Available() and A.Settings().scan and A.ScanWait() == 0 then
            -- (once the frame has settled)
            C_Timer.After(1, function() A.Scan(true) end)
        end
        Changed()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        A.open = false
        local s = search
        search, watch = nil, nil
        if s then Finish(s, nil) end
        wipe(bought)
        for _, byItem in pairs(listed) do wipe(byItem) end
        belowMade[NO_IMAGE], bargained[NO_IMAGE] = nil, nil
        -- A scan the server hasn't answered won't be now; one being read is finished
        if scan.state == "waiting" then scan.state = "idle" end
        Changed()
    elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
        if scan.state == "waiting" then
            StartReading()
        elseif scan.state == "idle" and A.ScanWait() == 0 and A.Settings().scan then
            -- (another addon's full scan: the server's 15 minutes count from it)
            DB().replicateAt = time()
            StartReading()
        end
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
        CommodityResults(arg)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
        ItemResults(arg)
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        Send()
    end
end)
