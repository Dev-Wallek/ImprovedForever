-- The auction house's prices, kept over time, per realm and house, in
-- ImprovedForeverAuctionDB: a full scan of every auction
-- (C_AuctionHouse.ReplicateItems, as the auction house opens, at most once
-- in 15 minutes: the server's limit) and a search of one item (the
-- auction window's tabs). Another addon's full scan is read too, when
-- none was in 15 minutes. Each is kept as the day's latest numbers per item:
-- its lowest price a unit and how many are up, and when that was last seen.
-- A.Suggest prices an item from them; the Auction tab (AuctionEditor.lua) sets how.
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
    pricing = "undercut",  -- the price it starts at: undercut, match
    duration = 2,          -- 1 / 2 / 3: the game's three (A.Durations)
    quantity = "all",      -- the amount it starts at: one, stack, all
    vendorFloor = true,    -- never under what a vendor pays (after the cut)
    tooltip = true,        -- item tooltips show the lowest price in each house with its time, lately
    tooltipDetails = false, -- and each house's sales, the player's own sales (R3 in our window)
    buy = true,            -- our auction window (AuctionBuyClassic.lua); off: the game's
    buyUsable = false,     -- its filters: usable only, qualities (none ticked: any), up to my level, sort
    buyMyLevel = false,
    buyAffordable = false, -- only what the player's money buys (a listing's lowest)
    buyVendorAll = false,  -- under a vendor's pay "all" is all of it there, not only at the lowest price
    buySort = "price",
    buyUpgrades = "mark",  -- upgrades (Upgrades.lua) in it: off, mark (an arrow), only
    destroy = true,        -- junk (ItemValue.lua) is never what sells better here than to a vendor
    dealAmount = "all",    -- what a press in Buy's deal lists buys: all of the cheap ones, 1, 5, 20 or "own"
    dealOwn = 10,
    share = 25,            -- "sells better here": by this many percent over a vendor's pay
    minGain = 100,         -- and by at least this much (copper)
    bargainShare = 30,     -- Buy's Bargains: listed this many percent or more under what the item sells for
    belowMin = 0,          -- Buy's Below vendor price: gaining this much copper or more (A.VendorGain)
    belowPct = 0,          -- and each listing returning this many percent of its price or more (A.UnderVendor)
    belowSort = "gain",    -- its list by the whole gain, or "percent": by what it returns of its cost
    keepDays = 30,         -- days of prices kept
    chartDays = 14,        -- days the charts show
    watchSound = false,    -- a sound when an item of the Watchlist reaches its max buy-in
}
A.DEFAULTS = DEFAULTS

function A.Settings()
    local db = IF.db
    db.buyLog = nil   -- (a buying probe's, since removed)
    db.auction = db.auction or {}
    local settings = db.auction
    settings.bargainCut = nil
    settings.tasksTracker = nil
    for k, v in pairs(DEFAULTS) do
        if settings[k] == nil then settings[k] = v end
    end
    if settings.pricing == "market" then settings.pricing = "undercut" end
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
-- The auction durations' names, as the game's own Sell window shows them
-- (this client's: 2 / 8 / 24 hours; posting takes their index)
function A.Durations()
    return {
        _G.AUCTION_DURATION_ONE or "2 Hours",
        _G.AUCTION_DURATION_TWO or "8 Hours",
        _G.AUCTION_DURATION_THREE or "24 Hours",
    }
end

-- (the core's coins: ItemValue.lua)
A.Money = IF.ItemValue.Money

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
-- items[itemID][day] = "lowest:quantity", the day's last whole view of it;
-- seenAt[itemID]: the time() its lowest price was last seen; scannedAt, myPrices, sold, watched (Sales);
-- image: the last full scan, { at, lows = { [itemID] = its lowest, the player's own too }, owners = { name }, items = { [itemID] =
-- "owner,count,minBid,buyout,band[,age];..." } } (owner: its index in owners, 0
-- none given; band: GetReplicateItemTimeLeft's, "" none; age: minutes the
-- auction has been seen up, only when it was in the scan before, within 24 h;
-- gear of several versions: { [version] = such a string }, A.Version);
-- versions[itemID][version]: gear's days by version (PackSeries).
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
    for itemID, at in pairs(from.seenAt or {}) do
        to.seenAt = to.seenAt or {}
        to.seenAt[itemID] = math.max(to.seenAt[itemID] or 0, at)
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
    if from.image and (not to.image or from.image.at > to.image.at) then to.image = from.image end
    if from.versions and (newer or not to.versions) then to.versions = from.versions end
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

-- Sales counted while an auction listed again passed for a sold one, and the image of a scan that didn't tell
-- gear's versions apart: gone, once a realm (realm.relistRule)
local function DropOldSales(realm)
    if realm.relistRule then return end
    realm.relistRule, realm.soldChecked = true, nil
    for _, prices in pairs(realm.houses or {}) do
        prices.sold, prices.watched, prices.image, prices.browsed, prices.browsedAll = nil, nil, nil, nil, nil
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
            DropOldSales(from)
            DropOldSales(to)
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
    DropOldSales(realm)
    -- (Bargains and Below vendor price are made from the image: saved lists
    -- go, once a session; the own-auction counters of earlier versions are
    -- the ledger's now and go too)
    if not swept[realm] then
        swept[realm] = true
        for _, prices in pairs(realm.houses or {}) do
            prices.bargains, prices.belowVendor = nil, nil
            prices.own, prices.mine, prices.mineSold, prices.mineBought, prices.mineLost, prices.deposits = nil, nil, nil, nil, nil, nil
        end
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

---------------------------------------------------------------------------
-- Gear's versions: the same item with other random stats ("of the Monkey"),
-- each its own market
---------------------------------------------------------------------------
local PLAIN, UNKNOWN = "0", "?"
local VERSION_DAYS = 14         -- the days kept of each

-- An item link's version: its bonus IDs, "12754" (several: "12754.40"), PLAIN: none, UNKNOWN: no link
function A.Version(link)
    if not link then return UNKNOWN end
    -- (item: ID, enchant, 4 gems, suffix, unique, level, spec, modifiers, context, how many bonus IDs, the IDs)
    local n, rest = link:match("item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%d+):([%d:]*)")
    local ids = {}
    for id in (rest or ""):gmatch("%d+") do
        if #ids < tonumber(n) then ids[#ids + 1] = id end
    end
    return ids[1] and table.concat(ids, ".") or PLAIN
end

-- A version as a link: its own name and stats
function A.VersionLink(itemID, version)
    if version == PLAIN then return "item:" .. itemID end
    local ids, dots = version:gsub("%.", ":")
    return ("item:%d::::::::%d::::%d:%s"):format(itemID, UnitLevel("player") or 1, dots + 1, ids)
end

-- The version of a link of an item kept by version, nil: an item that isn't
function A.VersionOf(itemID, link)
    local versions = Store().versions
    return versions and versions[itemID] and A.Version(link) or nil
end

-- A version's days as a string: its first day, then each day's "lowest[:units:copper]" (its sales) from that one
-- on, "" for none: "20818;5000;;4800:1:4800". Read: { [day] = { lowest, units, copper } }
local function ReadSeries(series)
    local days, day = {}, nil
    for v in ((series or "") .. ";"):gmatch("([^;]*);") do
        if day then
            if v ~= "" then
                local lowest, units, copper = strsplit(":", v)
                days[day] = { tonumber(lowest), tonumber(units) or 0, tonumber(copper) or 0 }
            end
            day = day + 1
        else
            day = tonumber(v)
            if not day then break end
        end
    end
    return days
end

-- The days of the last VERSION_DAYS (nil: none)
local function PackSeries(days)
    local parts, last = {}, 0
    for day = Today() - VERSION_DAYS + 1, Today() do
        local d = days[day]
        if d and not parts[1] then parts[1] = day end
        if parts[1] then
            parts[#parts + 1] = d and (d[1] or "") .. (d[2] > 0 and ":" .. d[2] .. ":" .. d[3] or "") or ""
            if d then last = #parts end
        end
    end
    return parts[1] and table.concat(parts, ";", 1, last) or nil
end

-- Today's numbers of a version: its lowest (nil: as it was), units sold and copper more
local function RecordVersion(prices, itemID, version, lowest, units, copper)
    prices.versions = prices.versions or {}
    local versions = prices.versions[itemID] or {}
    prices.versions[itemID] = versions
    local days = ReadSeries(versions[version])
    local d = days[Today()] or { nil, 0, 0 }
    days[Today()] = { lowest and math.ceil(lowest) or d[1], d[2] + (units or 0), d[3] + (copper or 0) }
    versions[version] = PackSeries(days)
end

local function VersionDays(itemID, version, house)
    local versions = Store(house).versions
    return ReadSeries(versions and versions[itemID] and versions[itemID][version])
end

-- What a search found this session, newer than the image: [house][itemID] = { { unit, count, version (an item's) } }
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

-- lowest, quantity (both nil: none listed)
local function Unpack(s)
    local lowest, qty = strsplit(":", s)
    return tonumber(lowest), tonumber(qty)
end

-- Its numbers as last seen today (nil: none listed); true: they changed
function A.Record(itemID, lowest, qty)
    local prices = Store()
    local days = prices.items[itemID] or {}
    prices.items[itemID] = days
    local packed = lowest and (lowest .. ":" .. qty) or NONE
    local changed = days[Today()] ~= packed
    days[Today()] = packed
    if lowest then
        prices.seenAt = prices.seenAt or {}
        prices.seenAt[itemID] = time()
    end
    return changed
end

-- A browse result's lowest and how many are up; never "none listed"
function A.Browsed(itemID, lowest, qty)
    if not (lowest and lowest > 0) then return false end
    return A.Record(itemID, lowest, qty or 1)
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

-- The day's numbers from listings { { unit, count } }: lowest, total
local function Summarize(list)
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local total = 0
    for _, l in ipairs(list) do total = total + l[2] end
    return list[1][1], total
end

-- The item's days over the last `days`, oldest first: { { day, lowest, qty } }
-- (house: default A.House(), as for the functions after it; version: gear's own days alone)
function A.History(itemID, days, house, version)
    local list = {}
    local from = Today() - (days or A.Settings().chartDays)
    if version then
        local own = VersionDays(itemID, version, house)
        for day = from + 1, Today() do
            if own[day] and own[day][1] then list[#list + 1] = { day = day, lowest = own[day][1] } end
        end
        return list
    end
    local item = Store(house).items[itemID]
    if not item then return list end
    for day, packed in pairs(item) do
        if day > from then
            local lowest, qty = Unpack(packed)
            if lowest then list[#list + 1] = { day = day, lowest = lowest, qty = qty } end
        end
    end
    table.sort(list, function(a, b) return a.day < b.day end)
    return list
end

-- Its latest day's lowest against the median of the days before it, over the chart's days:
-- "rising +12%" / "falling -8%" in its colour, "steady +2%" in grey within 5%; nil when known for under 4 days.
-- short: the percent alone, "+12%" green, "-8%" red, grey within 5%
local TREND_DAYS, TREND_MIN = 4, 5
function A.TrendText(itemID, short)
    local days = A.History(itemID)
    if #days < TREND_DAYS then return nil end
    local values = {}
    for i = 1, #days - 1 do values[i] = days[i].lowest end
    table.sort(values)
    local mid = (#values + 1) / 2
    local before = (values[math.floor(mid)] + values[math.ceil(mid)]) / 2
    if before <= 0 then return nil end
    local pct = math.floor((days[#days].lowest / before - 1) * 100 + 0.5)
    if short then
        local text = (pct >= 0 and "+" or "") .. pct .. "%"
        if math.abs(pct) < TREND_MIN then return "|cff9d917a" .. text .. "|r" end
        return (pct > 0 and "|cff5fd35f" or "|cffff5f5f") .. text .. "|r"
    end
    if math.abs(pct) < TREND_MIN then return "|cff9d917asteady " .. (pct >= 0 and "+" or "") .. pct .. "%|r" end
    return pct > 0 and ("|cffe0a050rising +" .. pct .. "%|r") or ("|cff7fb0e0falling " .. pct .. "%|r")
end

-- What it brings a unit here after the cut, at its lowest price (nil: unknown)
function A.UnitNet(itemID)
    local lowest = A.Price(itemID)
    return lowest and lowest * (1 - A.Cut()) or nil
end

-- Its latest day with prices: day, lowest, quantity, when it was last seen
-- (time(); without one from that day: the start of that day)
-- (nil: never seen up, or not within keepDays, as Prune keeps them)
function A.Latest(itemID, house)
    local item = Store(house).items[itemID]
    local last, from = nil, Today() - A.Settings().keepDays
    for day, packed in pairs(item or {}) do
        if packed ~= NONE and day > from and (not last or day > last) then last = day end
    end
    if not last then return nil end
    local seenAt = Store(house).seenAt
    local lowest, quantity = Unpack(item[last])
    local at = seenAt and seenAt[itemID]
    if not at or math.floor(at / DAY) ~= last then at = last * DAY end
    return last, lowest, quantity, at
end

-- The item in each house with prices, the house open (or open last) first:
-- { { house, lowest, at (when it was last seen), age (days since its latest day), cut } }
local HOUSES = { "A", "H", "N" }
local function AcrossHouses(itemID)
    local list, here = {}, A.House()
    for _, house in ipairs(HOUSES) do
        local day, lowest, _, at = A.Latest(itemID, house)
        if day then
            list[#list + 1] = { house = house, lowest = lowest, at = at,
                age = Today() - day, cut = CUTS[house] }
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
-- copper: its lowest price on its latest day and when that was last seen
-- (time(); without one from that day: the start of that day). nil: never seen.
function A.Price(itemID)
    if type(itemID) ~= "number" or not IF.db then return nil end
    local day, lowest, _, at = A.Latest(itemID)
    if not day then return nil end
    return lowest, at
end

-- Days older than kept go, and items left with none (the player's own
-- sales all stay); once, the days kept as "lowest:now:quantity[:f]" become "lowest:quantity"
function A.Prune()
    local from = Today() - A.Settings().keepDays
    local shorten = not DB().lowestOnly
    for _, realm in pairs(DB().realms or {}) do
        -- (a realm not migrated yet: its prices beside the houses)
        for _, prices in pairs(realm.houses or { realm }) do
            for _, byItem in ipairs({ prices.items or {}, prices.sold or {} }) do
                for itemID, days in pairs(byItem) do
                    for day, packed in pairs(days) do
                        if day <= from then
                            days[day] = nil
                        elseif shorten and byItem == prices.items then
                            local lowest, _, qty = strsplit(":", packed)
                            if qty then days[day] = lowest .. ":" .. qty end
                        end
                    end
                    if next(days) == nil then
                        byItem[itemID] = nil
                        if byItem == prices.items and prices.seenAt then prices.seenAt[itemID] = nil end
                    end
                end
            end
            for itemID, versions in pairs(prices.versions or {}) do
                for version, series in pairs(versions) do versions[version] = PackSeries(ReadSeries(series)) end
                if next(versions) == nil then prices.versions[itemID] = nil end
            end
            for day in pairs(prices.watched or {}) do
                if day <= from then prices.watched[day] = nil end
            end
        end
    end
    DB().lowestOnly = true
end

-- How many items the house has prices for, and when it was last scanned
function A.Stats()
    local prices = Store()
    local n = 0
    for _ in pairs(prices.items) do n = n + 1 end
    return n, prices.scannedAt
end

-- A price's time: "18 min" under an hour, older "20.12. 18:40" (dimmed unless plain),
-- "20.12." when only its day is known (A.Latest gives the day's start then);
-- second result: whether it is an hour old or more
function A.PriceAge(at, plain)
    local s = math.max(0, time() - at)
    local dayOnly = at % DAY == 0
    if s < 3600 and not dayOnly then return math.floor(s / 60) .. " min", false end
    local text = date(dayOnly and "%d.%m." or "%d.%m. %H:%M", at)
    return plain and text or ("|cff9d917a" .. text .. "|r"), true
end

-- A time() as "5 min ago" ("never": nil)
function A.Ago(at)
    if not at then return "never" end
    local s = math.max(0, time() - at)
    if s < 3600 then return math.floor(s / 60) .. " min ago" end
    if s < 86400 then return math.floor(s / 3600) .. " h ago" end
    return math.floor(s / 86400) .. " days ago"
end

-- Where a view's prices come from: "live · ≤ 0.7 s" while it is being refreshed
-- (liveSince: the GetTime() of its oldest price), else the last full scan's age
-- (nil: never scanned, no badge)
A.LIVE_STALE = 5    -- an answer older than this (s): the refresh is not running
function A.AgeBadge(liveSince)
    if liveSince then
        return ("|cff5fd35flive · ≤ %.1f s|r"):format(math.max(1, math.ceil((GetTime() - liveSince) * 10)) / 10)
    end
    local at = Store().scannedAt
    return at and ("|cff9d917ascan " .. A.Ago(at) .. "|r") or nil
end

-- The badge (nil: none) before the rest of its line
function A.BadgeLine(badge, line)
    if not badge or line == "" then return badge or line end
    return badge .. "   ·   " .. line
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

-- An image's (or nil) auctions of an item by version: { [version] = "entry;..." }
local function ByVersion(image, itemID)
    local entries = image and image.items[itemID]
    return type(entries) == "table" and entries or { [PLAIN] = entries }
end

-- An image's auctions out of its entries: { seller (false: none given), count, minBid, buyout, band, age (minutes up
-- before the scan; 0: new) }
local function Auctions(image, entries)
    local list = {}
    for entry in (entries or ""):gmatch("[^;]+") do
        local o, count, minBid, buyout, band, age = strsplit(",", entry)
        list[#list + 1] = { o ~= "0" and image.owners[tonumber(o)] or false, tonumber(count), tonumber(minBid),
            tonumber(buyout), tonumber(band), tonumber(age) or 0 }
    end
    return list
end

-- An image's own seller number: the player's in its owners (nil: none of theirs in it)
local function OwnSeller(image)
    local me = UnitName("player")
    for i, name in pairs(image and image.owners or {}) do
        if name == me then return tostring(i) end
    end
end

-- The item's listings with a buyout, not the player's: their unit prices (whole copper, one of each,
-- the cheapest first) and { [price] = units }: its search's, else the house's image's (none: neither has it)
-- (browsed since: the image's cheaper ones gone, one at its lowest now
-- at least; one the image hasn't, that one alone)
-- own: the player's seller number in the image (OwnSeller); version: gear's, that one's alone (a lowest the browse
-- names and the image hasn't may be any version's: none's)
local function Listings(itemID, own, version)
    local prices, count = {}, {}
    local function Add(unit, n)
        unit = math.ceil(unit)
        if not count[unit] then prices[#prices + 1] = unit end
        count[unit] = (count[unit] or 0) + n
    end
    local found, image = searched[A.House()][itemID], Store().image
    if found then
        for _, l in ipairs(found) do
            if not version or l[3] == version then Add(l[1], l[2]) end
        end
    else
        -- ponytail: the browse's lowest may be the player's own, the browse doesn't say whose; the item's search corrects it
        local lowest = Browsed()[itemID]
        -- (the whole house browsed, it not among them: none up now)
        if lowest or not Store().browsedAll then
            -- (seller, count, minBid, buyout and what follows it, as Auctions)
            for v, entries in pairs(ByVersion(image, itemID)) do
                for o, n, buyout in (version and v ~= version and "" or entries):gmatch("([^,;]*),(%d+),[^,;]*,(%d+)[^;]*") do
                    n, buyout = tonumber(n), tonumber(buyout)
                    if buyout > 0 and o ~= own and (not lowest or buyout / n >= lowest) then Add(buyout / n, n) end
                end
            end
            if lowest and not version and not count[lowest] then Add(lowest, 1) end
        end
    end
    table.sort(prices)
    return prices, count
end

-- The versions listed of gear that has several, { [version] = true } (nil: an item that has none)
local function Versions(itemID)
    local prices, all = Store(), {}
    local found = searched[A.House()][itemID]
    if found then
        for _, l in ipairs(found) do all[l[3] or PLAIN] = true end
    else
        for version in pairs(ByVersion(prices.image, itemID)) do all[version] = true end
    end
    local several = prices.versions and prices.versions[itemID]
    for version in pairs(all) do several = several or version ~= PLAIN end
    return several and all or nil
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

-- What "Below vendor price" sorts by, the most first: a row's gain, or what it returns of its cost (belowSort)
function A.VendorRank(r)
    if A.Settings().belowSort ~= "percent" then return r.gain end
    return r.units > 0 and r.gain / (r.sell * r.units - r.gain) or 0
end

-- What an item usually goes for here, from the last DEAL_DAYS days in whole copper: the median of its days' lowest
-- prices (today's left out: it is what is judged) and its sales' average (A.SoldDays); the units sold. nil: too few known
-- (version: gear's own; the item's average never stands in for it)
local DEAL_DAYS, USUAL_MIN, SOLD_MIN = VERSION_DAYS, 3, 5
local function UsualLow(itemID, version)
    local today, lows = Today(), {}
    for _, d in ipairs(A.History(itemID, DEAL_DAYS, nil, version)) do
        if d.day < today then lows[#lows + 1] = d.lowest end
    end
    if #lows < USUAL_MIN then return nil end
    table.sort(lows)
    local mid = (#lows + 1) / 2
    return math.floor((lows[math.floor(mid)] + lows[math.ceil(mid)]) / 2)
end
local function SoldFor(itemID, version)
    local units, copper = 0, 0
    for day, s in pairs(A.SoldDays(itemID, nil, version)) do
        if day > Today() - DEAL_DAYS then units, copper = units + s[1], copper + s[2] end
    end
    if units < SOLD_MIN then return nil end
    return math.floor(copper / units), units
end

-- A bargain's chance to sell: its sales in 24 watched hours, by them and what is listed today
-- ponytail: an estimate, not measured; one not sold counts as worth nothing, though it can be listed again
local DEPOSIT = 0.2             -- of a vendor's pay, as the auction house took for the shortest duration
local function Chance(soldUnits, listed)
    local watched = 0
    for day, s in pairs(Store().watched or {}) do
        if day > Today() - DEAL_DAYS then watched = watched + s end
    end
    local aDay = watched > 0 and soldUnits * 86400 / watched or 0
    return aDay / (aDay + listed)
end

-- What units of a bargain bought for cost are expected to bring: sold with its chance, else the deposit lost
function A.ExpectedGain(r, units, cost)
    return math.floor(r.chance * r.sells * units * (1 - A.Cut()) - (1 - r.chance) * r.deposit * units - cost)
end

-- An item's bargain: its cheapest listings, each share percent or more under what it sells for then. That is the
-- lowest of its usual low, its sales' average and the next listing left (sells, against: which one); without the first
-- two there is none, nor with an expected loss (expected: of all of them, A.ExpectedGain). gain: all of them bought and sold
-- again, the house's cut off. limit: the dearest unit taken. version: gear's, by its own prices and sales alone.
-- sell: a vendor's pay (nil: not known yet)
local AFTER_MOST = 5            -- the prices after a bargain kept for its row's scale
local function FarUnder(price, ref, share) return price * 100 <= ref * (100 - share) end
local function Bargain(itemID, prices, count, share, sell, version)
    if not prices[1] then return nil end
    local function Under(price, ref) return FarUnder(price, ref, share) end
    local sold, soldUnits = SoldFor(itemID, version)
    if not sold or not Under(prices[1], sold) then return nil end
    local usual = UsualLow(itemID, version)
    if not usual then return nil end
    local sells, against = usual, "usual low"
    if sold < usual then sells, against = sold, "sold" end
    local take = 0
    for i, price in ipairs(prices) do
        if not Under(price, sells) then break end
        if not prices[i + 1] or Under(price, prices[i + 1]) then take = i end
    end
    if take == 0 then return nil end
    local after = prices[take + 1]
    if after and after < sells then sells, against = after, "next" end
    local r = { itemKey = AH.MakeItemKey(itemID), version = version, minPrice = prices[1], under = {}, after = {}, sells = sells, against = against,
        usual = usual, sold = sold, soldUnits = soldUnits, next = after, limit = math.floor(sells * (100 - share) / 100) }
    local units, cost = 0, 0
    for i = 1, take do
        local price = prices[i]
        r.under[i] = { price, count[price] }
        units, cost = units + count[price], cost + price * count[price]
    end
    for i = take + 1, math.min(#prices, take + AFTER_MOST) do r.after[i - take] = { prices[i], count[prices[i]] } end
    r.totalQuantity, r.gain = units, A.ResaleGain(r, units, cost)
    local listed = 0
    for _, price in ipairs(prices) do listed = listed + count[price] end
    r.chance, r.deposit = Chance(soldUnits, listed), (sell or 0) * DEPOSIT
    r.expected = A.ExpectedGain(r, units, cost)
    return r.expected > 0 and r or nil
end

-- What units of a bargain bought for cost bring sold again, the house's cut off
function A.ResaleGain(r, units, cost)
    return math.floor(r.sells * units * (1 - A.Cut()) - cost)
end

-- The deals of a house: { image, day, share (what they were made from), own (OwnSeller), made = { [itemID] =
-- { bargains (gear: one a version), below = { { unit, count } } (under a vendor's pay), sell, stacks } or false }, queue = { [itemID] = true }
-- (to make, or make again; what is made stays until then), unknown = { [itemID] = true } (its vendor price not in yet) }.
-- A list asked for makes DEAL_MS of the queue at once and the rest a slice a frame
local deals = {}
local DEAL_MS = 4
local dealWork = CreateFrame("Frame")
dealWork:Hide()

local function DealState()
    local house, image, day, share = A.House(), Store().image, Today(), A.Settings().bargainShare
    local d = deals[house]
    if not d or d.image ~= image or d.day ~= day or d.share ~= share then
        d = { image = image, day = day, share = share, own = OwnSeller(image), made = {}, unknown = {} }
        deals[house] = d
    end
    return d
end

-- No listing of the item is cheaper (0: not known, math.huge: none up), without reading its listings
local function LowestAtLeast(itemID)
    if searched[A.House()][itemID] then return 0 end
    local image, browsed = Store().image, Browsed()[itemID]
    if browsed then return browsed end
    if Store().browsedAll then return math.huge end
    return image and image.lows and (image.lows[itemID] or math.huge) or 0
end

-- (the listings are read, the slow part, only of what its lowest price can make a deal)
local function MakeDeal(d, itemID)
    if d.queue then d.queue[itemID] = nil end
    d.made[itemID] = false
    local _, _, _, _, _, _, _, stack, _, _, sell = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(itemID)
    d.unknown[itemID] = not sell or nil
    local low = LowestAtLeast(itemID)
    local function MayPay(version)
        local sold = SoldFor(itemID, version)
        if not sold or not FarUnder(low, sold, d.share) then return false end
        local usual = UsualLow(itemID, version)
        return usual and FarUnder(low, usual, d.share)
    end
    local bargains, below, versions = {}, nil, Versions(itemID)
    local prices, count = {}, {}
    if sell and low < sell or not versions and MayPay() then prices, count = Listings(itemID, d.own) end
    if not versions then bargains[1] = Bargain(itemID, prices, count, d.share, sell) end
    for version in pairs(versions or {}) do
        if version ~= UNKNOWN and MayPay(version) then
            local own, units = Listings(itemID, d.own, version)
            bargains[#bargains + 1] = Bargain(itemID, own, units, d.share, sell, version)
        end
    end
    if sell and prices[1] and prices[1] < sell then
        below = {}
        for i, price in ipairs(prices) do
            if price >= sell then break end
            below[i] = { price, count[price] }
        end
    end
    if not (bargains[1] or below) then return end
    local stacks = (stack or 1) > 1
    for _, b in ipairs(bargains) do b.stacks = stacks end
    d.made[itemID] = { bargains = bargains, below = below, sell = sell, stacks = stacks }
end

local function WorkDeals(d)
    local stop = debugprofilestop() + DEAL_MS
    for itemID in pairs(d.queue) do
        MakeDeal(d, itemID)
        if debugprofilestop() > stop then break end
    end
    dealWork:SetShown(next(d.queue) ~= nil)
end

-- Every item's deals, as far as they are made (A.DealsPending)
local function Deals()
    local d = DealState()
    if not d.queue then
        d.queue = ImageItems()
        for itemID in pairs(d.made) do d.queue[itemID] = nil end
    end
    WorkDeals(d)
    return d.made
end

-- Some still being made; A.OnDeals(fn): fn called every DEALS_TOLD s meanwhile, and once they all are
function A.DealsPending() return dealWork:IsShown() end
local DEALS_TOLD = 0.5
local dealsTold, toldAt
function A.OnDeals(fn) dealsTold = fn end
dealWork:SetScript("OnUpdate", IF.Prof("Auction.Deals", function()
    local d, now = DealState(), GetTime()
    if d.queue then WorkDeals(d) else dealWork:Hide() end
    toldAt = toldAt or now
    if dealWork:IsShown() and now - toldAt < DEALS_TOLD then return end
    toldAt = dealWork:IsShown() and now or nil
    if dealsTold then dealsTold() end
end))

-- An item's prices changed: its deals made again when next wanted
local function Stale(itemID)
    local d = deals[A.House()]
    if not d then return end
    if d.queue then d.queue[itemID] = true else d.made[itemID] = nil end
end

-- An item's vendor price came in: its deals made with it (many come at once: together, a moment later)
local PRICED_AFTER = 0.3
local pricedSoon
local function Priced(itemID)
    local d = deals[A.House()]
    if not (d and d.unknown[itemID]) then return end
    Stale(itemID)
    if pricedSoon or not d.queue then return end
    pricedSoon = true
    C_Timer.After(PRICED_AFTER, function()
        pricedSoon = false
        if A.open then dealWork:Show() end
    end)
end

-- One item's bargain, of gear that version's (nil: none)
local function BargainOf(itemID, version)
    local d = DealState()
    if d.made[itemID] == nil or d.queue and d.queue[itemID] then MakeDeal(d, itemID) end
    for _, b in ipairs(d.made[itemID] and d.made[itemID].bargains or {}) do
        if b.version == version then return b end
    end
end

-- The Buy tab's "Below vendor price": the last full scan's, the house's
-- browse since and the items' searches, as browse results, those gaining
-- the setting's copper or more (A.VendorGain) from listings returning its
-- percent (A.UnderVendor), sorted by A.VendorRank
function A.BelowVendor()
    local list, rank, least, pct = {}, {}, A.Settings().belowMin, A.Settings().belowPct
    for itemID, deal in pairs(Deals()) do
        -- (kept is all under a vendor's pay: the return's setting can change;
        -- the cheapest first, so the rest return less)
        local under, units = {}, 0
        for _, l in ipairs(deal and deal.below or {}) do
            if not A.UnderVendor(l[1], deal.sell, pct) then break end
            under[#under + 1], units = l, units + l[2]
        end
        if #under > 0 then
            local lowest = under[1][1]
            local r = { itemKey = AH.MakeItemKey(itemID), totalQuantity = units, minPrice = lowest,
                each = deal.sell - lowest, sell = deal.sell, under = under, stacks = deal.stacks }
            r.gain, r.units = A.VendorGain(r)
            if r.gain >= least then
                list[#list + 1] = r
                rank[r] = A.VendorRank(r)
            end
        end
    end
    table.sort(list, function(a, b) return rank[a] > rank[b] end)
    return list
end

-- The Buy tab's "Bargains" (Bargain), as browse results, the most expected first
function A.Bargains()
    local list = {}
    for _, deal in pairs(Deals()) do
        for _, b in ipairs(deal and deal.bargains or {}) do list[#list + 1] = b end
    end
    table.sort(list, function(a, b) return a.expected > b.expected end)
    return list
end

-- What the item sells for and which price that is, when price is a bargain (Bargain); nil: it is none
function A.BargainAgainst(itemID, price)
    local b = BargainOf(itemID)
    if b and price <= b.limit then return b.sells, b.against end
end

-- The highest price still a bargain (nil: none)
function A.BargainLimit(itemID, version)
    local b = BargainOf(itemID, version)
    return b and b.limit
end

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

-- The whole house browsed, part by part (the Buy tab's deal lists between
-- full scans, the server allowing one in 15 minutes): each item's lowest now
-- over the image's; more: results follow the parts before; all: the last part
local pass = {}                 -- [itemID] = its lowest in the browse under way
function A.BrowseHouse(results, all, more)
    if not more then pass = {} end
    local prices, kept = Store(), Browsed()
    for id, item in pairs(ByItem(results)) do
        local lowest = math.min(pass[id] or item[1], item[1])
        pass[id] = lowest
        if kept[id] ~= lowest then
            kept[id] = lowest
            Stale(id)
        end
    end
    if not all then return end
    -- (what a browse before kept and this one lacks is gone now, and what
    -- the image has alone)
    for id in pairs(prices.browsedAll and kept or ImageItems()) do
        if not pass[id] then
            kept[id] = nil
            Stale(id)
        end
    end
    prices.browsedAll = true
end

---------------------------------------------------------------------------
-- Sales, from two full scans' images (as Auctioneer's Stat-Purchased): an
-- auction gone before its time could have run out was bought. Its time
-- left band says how long it had at least: the end of the band below
-- (auctions of 2, 8 and 24 hours; bands to 30 min, 2 h, 8 h, 24 h).
-- A seller's auction gone as the same seller lists the item cheaper is a
-- cancel; one come back with fewer at its price was partly bought. Of
-- goods that stack, one gone dearer than the cheapest still up wasn't
-- bought (the server sells a commodity cheapest first). Where the scan
-- names no seller, a new auction of the same version and count covers one
-- gone: listed again, not sold (a sale is missed when someone else lists
-- the like just then). Other cancels count as sales.
-- Kept per house: sold[itemID][day] = units, watched[day] = seconds the
-- scans compared covered.
---------------------------------------------------------------------------
local AT_LEAST = { [0] = 0, [1] = 1800, [2] = 7200, [3] = 28800 }
local WATCH_MAX = AT_LEAST[3]

local function Key(a, seller)
    return tostring(seller) .. "," .. a[2] .. "," .. a[3] .. "," .. a[4]
end

-- Of an item's version (was, is: its entries in the old and new image): its auctions now, those gone, how many of each new one's key
-- are not matched to an old one (up), and the old auction each new one (by index) matches (nil: none)
local function Match(old, new, was, is)
    -- (still up: by seller and the rest; whoever's, by the rest alone)
    local up, any, keys, slots, matched = {}, {}, {}, {}, {}
    local now = Auctions(new, is)
    for i, a in ipairs(now) do
        local k, loose = Key(a, a[1]), Key(a, false)
        up[k], any[loose] = (up[k] or 0) + 1, (any[loose] or 0) + 1
        keys[loose] = keys[loose] or {}
        table.insert(keys[loose], k)
        slots[k] = slots[k] or {}
        table.insert(slots[k], i)
    end
    local gone = {}
    for _, a in ipairs(Auctions(old, was)) do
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
    -- (listed since: by seller, to tell cancels and part buys; with none given, how many of each count)
    local fresh, unnamed = {}, {}
    for _, a in ipairs(now) do
        local k = Key(a, a[1])
        if (up[k] or 0) > 0 then
            up[k] = up[k] - 1
            if a[1] then
                fresh[a[1]] = fresh[a[1]] or {}
                table.insert(fresh[a[1]], a)
            else
                unnamed[a[2]] = (unnamed[a[2]] or 0) + 1
            end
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
            if units == a[2] and (unnamed[units] or 0) > 0 then
                unnamed[units], units = unnamed[units] - 1, 0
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
        local was, is = ByVersion(old, itemID), ByVersion(new, itemID)
        local several = prices.versions and prices.versions[itemID]
        -- (an auction of an unknown version may be any of them: no sales told)
        local known = not (was[UNKNOWN] or is[UNKNOWN])
        local n, copper = 0, 0
        for version, entries in pairs(was) do
            local now, gone, up, matched = Match(old, new, entries, is[version])
            if watch and known then
                local units, brought = SoldBetween(now, gone, up, elapsed)
                n, copper = n + units, copper + brought
                if several and units > 0 then RecordVersion(prices, itemID, version, nil, units, brought) end
            end
            if is[version] then is[version] = Aged(is[version], matched, elapsed) end
        end
        if type(new.items[itemID]) == "string" then new.items[itemID] = is[PLAIN] end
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
-- (a day kept before prices were: none; version: gear's own)
function A.SoldDays(itemID, house, version)
    local list = {}
    if version then
        for day, d in pairs(VersionDays(itemID, version, house)) do
            if d[2] > 0 then list[day] = { d[2], d[3] } end
        end
        return list
    end
    local prices = Store(house)
    for day, v in pairs(prices.sold and prices.sold[itemID] or {}) do
        local units, copper = SoldDay(v)
        if copper and units > 0 then list[day] = { units, copper } end
    end
    return list
end

-- Units sold over the last `days` (default the chart's) and the hours the
-- scans watched in them (nil: never watched); house: default A.House();
-- version: gear's own (over VERSION_DAYS at most)
function A.Sold(itemID, days, house, version)
    local prices = Store(house)
    days = days or A.Settings().chartDays
    local from = Today() - (version and math.min(days, VERSION_DAYS) or days)
    local units, watched = 0, 0
    for day, s in pairs(prices.watched or {}) do
        if day > from then watched = watched + s end
    end
    if watched == 0 then return nil end
    if version then
        for day, s in pairs(A.SoldDays(itemID, house, version)) do
            if day > from then units = units + s[1] end
        end
        return units, watched / 3600
    end
    for day, v in pairs(prices.sold and prices.sold[itemID] or {}) do
        if day > from then units = units + SoldDay(v) end
    end
    return units, watched / 3600
end

-- How fast it sells here: units a day and the hours the scans watched,
-- "≈ 40 sold a day · watched 6 h"; nil: watched under WATCH_MIN hours (with at: says so).
-- With at = { listings, price, qty, version (gear's: its sales and listings alone) }: the time until one more listed at the
-- lowest price goes (no qty) or until `qty` of the player's own go at `price`;
-- the units listed at that price or under it (own ones too) sell first
local WATCH_MIN = 2
local function Duration(hours)
    if hours < 1 then return "≈ " .. math.max(1, math.floor(hours * 60 + 0.5)) .. " min" end
    if hours < 48 then return "≈ " .. math.floor(hours + 0.5) .. " h" end
    return "≈ " .. math.floor(hours / 24 + 0.5) .. " days"
end
function A.SaleText(itemID, house, at)
    local version = at and at.version
    local units, hours = A.Sold(itemID, nil, house, version)
    if not units or hours < WATCH_MIN then
        -- (a forecast asked for: why there is none yet; no scans, none to come)
        if not (at and A.Settings().scan) then return nil end
        return ("|cff9d917aSale forecast: still collecting, %.1f of %d h watched|r"):format(hours or 0, WATCH_MIN)
    end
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
        -- (goods that stack, or one version of gear: the sales of all its
        -- versions say nothing of a time at this price)
        local ahead, stacks = 0, version ~= nil
        for _, l in ipairs(at.listings) do
            if l.unit <= at.price and (not version or l.version == version) then ahead = ahead + l.count end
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
    local items, lowest = 0, {}
    for itemID, list in pairs(scan.byItem or {}) do
        local low, total = Summarize(list)
        A.Record(itemID, low, total)
        lowest[itemID] = math.ceil(low)
        items = items + 1
    end
    local image, prices = {}, Store()
    for itemID, versions in pairs(scan.image or {}) do
        local several, real = false, prices.versions and prices.versions[itemID] ~= nil
        for version, list in pairs(versions) do
            versions[version] = table.concat(list, ";")
            several = several or version ~= PLAIN
            real = real or version ~= PLAIN and version ~= UNKNOWN
        end
        image[itemID] = (several or real) and versions or versions[PLAIN]
        for version, lowest in pairs(real and scan.lows[itemID] or {}) do
            if version ~= UNKNOWN then RecordVersion(prices, itemID, version, lowest) end
        end
    end
    prices.scannedAt = time()
    -- (an empty scan is the server's failure, not an empty house)
    if scan.read > 0 then
        local new = { at = scan.at, owners = scan.owners, items = image, lows = lowest }
        -- ponytail: every item compared in this one frame, in chunks like the reading if it stutters
        CompareScans(prices, new)
        prices.image = new
        wipe(searched[A.House()])
        prices.browsed, prices.browsedAll = nil, nil
        Deals()
    end
    IF.Print("auction scan done: " .. (scan.read or 0) .. " auctions, " .. items .. " items priced"
        .. (scan.unknown > 0 and ", " .. scan.unknown .. " pieces of gear without their stats" or "") .. ".")
    scan.state, scan.byItem, scan.image, scan.owners, scan.ownerOf, scan.lows, scan.missing = "idle", nil, nil, nil, nil, nil, nil
    Changed()
end

-- Weapons and armour: what comes in versions
local gear = {}
local function IsGear(itemID)
    if gear[itemID] == nil then
        local class = select(6, C_Item.GetItemInfoInstant(itemID))
        gear[itemID] = class == 2 or class == 4
    end
    return gear[itemID]
end

-- One auction of the scan into its lists; false: gear whose link isn't in yet, left out (last: taken all the same)
local function ReadAuction(i, last)
    -- name, texture, count, quality, usable, level, levelType, minBid,
    -- minIncrement, buyout, bid, highBidder, bidderFull, owner,
    -- ownerFull, saleStatus, itemID
    local _, _, count, quality, _, _, _, minBid, _, buyout, _, _, _, owner, _, _, itemID = AH.GetReplicateItemInfo(i)
    if not (itemID and count and count > 0) then return true end
    local version = PLAIN
    if (quality or 0) >= 2 and IsGear(itemID) then
        version = A.Version(AH.GetReplicateItemLink(i))
        if version == UNKNOWN then
            if not last then return false end
            scan.unknown = scan.unknown + 1
        end
    end
    local versions, lows = scan.image[itemID], scan.lows[itemID]
    if not versions then
        versions, lows = {}, {}
        scan.image[itemID], scan.lows[itemID] = versions, lows
    end
    if buyout and buyout > 0 then
        local list = scan.byItem[itemID]
        if not list then
            list = {}
            scan.byItem[itemID] = list
        end
        list[#list + 1] = { buyout / count, count }
        lows[version] = math.min(lows[version] or math.huge, buyout / count)
    end
    -- (the image: every auction, its seller a number, 0: none given)
    local o = 0
    if owner and owner ~= "" then
        o = scan.ownerOf[owner]
        if not o then
            o = #scan.owners + 1
            scan.owners[o], scan.ownerOf[owner] = owner, o
        end
    end
    versions[version] = versions[version] or {}
    table.insert(versions[version], o .. "," .. count .. "," .. (minBid or 0) .. "," .. (buyout or 0) .. ","
        .. (AH.GetReplicateItemTimeLeft(i) or ""))
    return true
end

-- The auctions in order, then once more, after a moment, those whose link wasn't in
local LINK_WAIT = 2
reader:SetScript("OnUpdate", function()
    local missing = scan.missing
    if scan.read < scan.total then
        local last = math.min(scan.total - 1, scan.read + CHUNK - 1)
        for i = scan.read, last do
            if not ReadAuction(i) then missing[#missing + 1] = i end
        end
        scan.read, scan.againAt = last + 1, GetTime() + LINK_WAIT
    elseif GetTime() >= scan.againAt then
        for _ = 1, math.min(CHUNK, #missing) do ReadAuction(table.remove(missing), true) end
    end
    if scan.read >= scan.total and #missing == 0 then FinishScan() end
end)

local function StartReading()
    scan.state, scan.read, scan.byItem, scan.at = "reading", 0, {}, time()
    scan.image, scan.owners, scan.ownerOf, scan.lows, scan.missing, scan.unknown = {}, {}, {}, {}, {}, 0
    scan.total = AH.GetNumReplicateItems() or 0
    if scan.total == 0 then return FinishScan() end
    reader:Show()
end

---------------------------------------------------------------------------
-- A search for one item: fn(listings) once its results are in (nil: no
-- answer); listings: { { unit, count, own, auctionID (, total, link,
-- version, itemLevel: an item's) }, bidOnly = how many are up with no buyout },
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
-- version: gear's own, those of it alone (A.VersionOf); itemLevel: those of that level when there are any
function A.Listed(itemID, itemLevel, version)
    local all = listed[A.House()][itemID]
    if not (all and (itemLevel or version)) then return all end
    local same = { bidOnly = all.bidOnly, at = all.at }
    for _, l in ipairs(all) do
        if version and l.version == version or not version and l.itemLevel == itemLevel then same[#same + 1] = l end
    end
    return (version or #same > 0) and same or all
end

-- The house's market data gone (the player's own prices and sales stay)
function A.Clear()
    local prices = Store()
    prices.items, prices.scannedAt, prices.image, prices.sold, prices.watched, prices.versions = {}, nil, nil, nil, nil, nil
    prices.browsed, prices.browsedAll = nil, nil
    wipe(searched[A.House()])
    wipe(listed[A.House()])
    wipe(deals)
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
-- last 10 are the player's (own: a watched item a press is held for, else
-- it would go blind for seconds each minute), and none goes at 100. A buy is no search.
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

function A.Quiet(live, own)
    return A.IsOpen() and A.Free() and not A.buying(live) and not search and (live or not A.focused())
        and SearchesInMinute() < SEARCH_LIMIT - (own and 0 or SEARCH_RESERVE)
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

-- The prices of many goods in one request (its answer is read by the watchlist
-- alone); it is one of the minute's searches. false: none sent.
function A.SendBulk(itemKeys)
    if not A.Free() or SearchesInMinute() >= SEARCH_LIMIT then return false end
    AH.SearchForItemKeys(itemKeys, { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } })
    A.lastQuery = "browse"
    A.searchedAt[#A.searchedAt + 1] = GetTime()
    return true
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
                        version = A.Version(r.itemLink), itemLevel = r.itemKey and r.itemKey.itemLevel }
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
        if l.count > l.own then others[#others + 1] = { l.unit, l.count - l.own, l.version } end
    end
    searched[A.House()][itemID] = others
    Stale(itemID)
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
        -- (gear kept by version: each one's lowest, the cheapest first)
        local done = { [UNKNOWN] = true }
        for _, l in ipairs(Store().versions and Store().versions[s.itemID] and all or {}) do
            if not done[l.version] then
                done[l.version] = true
                RecordVersion(Store(), s.itemID, l.version, l.unit)
            end
        end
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
A.PRESETS = { "undercut", "match" }

local function Undercut(price)
    local how = A.Settings().undercut
    local share = how:match("^(%d+)%%$")
    local cut = share and math.max(1, math.floor(price * tonumber(share) / 100)) or tonumber(how) or 1
    return math.max(1, price - cut)
end

-- The price that undercuts (or matches, the setting's) another's brings less than a vendor pays: better left up
function A.BelowFloor(price, vendor)
    return A.Round(A.Settings().pricing == "match" and price or Undercut(price)) < A.Floor(vendor)
end

function A.Floor(vendor)
    if not A.Settings().vendorFloor or not vendor or vendor <= 0 then return 0 end
    return math.ceil(vendor / (1 - A.Cut()))
end

-- (version: gear's, A.VersionOf: its own last price)
function A.Suggest(itemID, listings, vendor, version)
    -- The lowest anyone else asks; the lowest of all (ours may be under it).
    listings = listings or {}
    local others, lowest
    for i = 1, #listings do
        local l = listings[i]
        lowest = lowest or l.unit
        if not others and l.own < l.count then others = l.unit end
    end
    local seen = version and A.History(itemID, VERSION_DAYS, nil, version) or {}
    local last = seen[1] and seen[#seen].lowest or (A.Price(itemID))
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
    }
    local presets = {}
    for _, key in ipairs(A.PRESETS) do
        if prices[key] then presets[#presets + 1] = { key = key, price = Ask(prices[key]) } end
    end
    -- The setting's, else the first there is: undercut, match;
    -- with none listed, the latest lowest price seen; with nothing known, three times what a vendor pays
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
    local price = chosen and chosen.price or last and Ask(last) or Ask(math.max((vendor or 0) * 3, 1))
    local warn
    if not lowest and not last then
        warn = "No prices known: none listed, none scanned"
    end
    return price, presets, warn, chosen and chosen.key
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
IF.OnLogin(A.Prune)

---------------------------------------------------------------------------
-- Item tooltips: its lowest price in each house with its time, the house open
-- (or open last) first; a bag stack's whole, a unit's in brackets after it
---------------------------------------------------------------------------
local MARKS = { A = { "AllianceSymbol", "|cff4a8ff0A|r" }, H = { "HordeSymbol", "|cffe04a3aH|r" },
    N = { nil, "|cffd8ccb0N|r" } }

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

-- The auction window's line on the other houses: "Elsewhere: [H] 1g 5s 2d (-12%)",
-- their latest lowest price against this house's; selling:
-- what it brings after each house's cut, more there green; buying: less
-- there green. nil: no other house has it.
local DEAL_PCT = 5
function A.ElsewhereText(itemID, selling)
    local list = AcrossHouses(itemID)
    local here = list[1] and list[1].house == A.House() and list[1] or nil
    local function Value(h) return h.lowest * (selling and (1 - h.cut) or 1) end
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
    local bag, slot = IF.BagSlot(owner)
    local stack = bag and C_Container and C_Container.GetContainerItemInfo
        and C_Container.GetContainerItemInfo(bag, slot)
    local count = stack and stack.itemID == itemID and stack.stackCount or 1
    local function Price(unit)
        if count == 1 then return A.Money(unit) end
        return A.Money(unit * count) .. " |cff9d917a(" .. A.Money(unit) .. ")|r"
    end
    local r, g, b = 0.79, 0.64, 0.35
    local of = count > 1 and (" ×" .. count) or ""
    local houses = AcrossHouses(itemID)
    if #houses == 0 and not none then return end
    tooltip:AddDoubleLine("Auction: lowest" .. of, "", r, g, b)
    -- (the open house's own line says when none is up there, with its last price if kept)
    local here = A.House()
    if none and not (houses[1] and houses[1].house == here) then
        tooltip:AddDoubleLine("  " .. HouseMark(here) .. " " .. A.HOUSE_NAMES[here], "|cff9d917anone listed|r", r, g, b, 1, 1, 1)
    end
    for _, h in ipairs(houses) do
        local text = Price(h.lowest) .. "  " .. A.PriceAge(h.at)
        if none and h.house == here then text = "|cff9d917anone listed · last|r " .. text end
        local sales = A.Settings().tooltipDetails and A.SaleText(itemID, h.house)
        if sales then text = text .. " · " .. sales end
        tooltip:AddDoubleLine("  " .. HouseMark(h.house) .. " " .. A.HOUSE_NAMES[h.house], text, r, g, b, 1, 1, 1)
    end
    -- (this house's: how it moved and sells)
    if day then
        local trend, sells = A.TrendText(itemID), A.SaleText(itemID)
        local lately = trend and sells and (trend .. " · " .. sells) or trend or sells
        if lately then tooltip:AddDoubleLine("Auction: lately", lately, r, g, b) end
    end
    if not A.Settings().tooltipDetails then return end
    -- Details (the houses' sales are on their lines): the player's own sales here
    local posted, sold, expired, cancelled, last, days = A.Own(itemID)
    if posted then
        tooltip:AddDoubleLine("Auction: your auctions", posted .. " posted · " .. sold .. " sold · " .. expired
            .. " expired · " .. cancelled .. " cancelled", r, g, b, 1, 1, 1)
        -- (what the sales asked, the days kept: a unit's on average, the last one's)
        local units, copper = 0, 0
        for _, d in pairs(days) do units, copper = units + d[1], copper + d[2] end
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
    "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "AUCTION_HOUSE_THROTTLED_MESSAGE_RESPONSE_RECEIVED",
    "GET_ITEM_INFO_RECEIVED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, arg, success)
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
        -- (made in the background, ready when a list is opened)
        Deals()
        Changed()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        A.open = false
        local s = search
        search, watch = nil, nil
        if s then Finish(s, nil) end
        wipe(bought)
        for _, byItem in pairs(listed) do wipe(byItem) end
        wipe(deals)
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
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        -- (one the server doesn't know would be asked for again and again)
        if success then Priced(arg) end
    end
end)
