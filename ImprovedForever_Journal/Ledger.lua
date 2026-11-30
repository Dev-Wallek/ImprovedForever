-- The ledger: what the days earned and where, told on the book's Ledger
-- page (Book/LedgerPage.lua). Journal.lua hands it what it reads (L.Loot,
-- L.Money, L.Moved, L.Tick); it keeps, in each day of the journal:
--   day.ledger = { p = { [zone] = { [sub or ""] = { s (seconds), c (coin
--     looted), i = { [itemID] = count looted } } } },
--     u = { [itemID] = { best, vendor } } (a unit's worth, frozen the first
--     time it is known that day), sell, sale, trade, mail (money earned by
--     selling: a vendor, the auction house, a trade, a letter from someone
--     not ours), quest (quests' money), spent }
-- and beside the days (IF.charDB.journal.ledger) the run going on and the
-- place it is in now, each { from, last, s, c, i, sales, quest, spent }
-- (and the place's zone, sub). A unit's worth: `best` the auction house's
-- usual price (A.UnitNet, as the bag verdict weighs it; else its latest)
-- after its cut where that is more than a vendor pays, else
-- the vendor's; one never priced there yet is worth the vendor's for now,
-- frozen once the auction house has priced it or, at the latest, once its
-- day is over (the first time that day is read after). Loot is what is looted
-- (any quality, gathered and fished too), never quest rewards, purchases
-- or what comes by mail.
local IF = ImprovedForever
local J = IF.Journal

local L = {}
J.Ledger = L

local RUN_GAP = 300            -- away longer than this: a new run (as the journal's sessions)

local function On() return J.On("loot") end

local function ItemInfo(id)
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(id) end
    return GetItemInfo(id)
end
L.ItemInfo = ItemInfo

-- A unit's worth now: vendor, best, and whether that is final (frozen):
-- nil while the game hasn't sent the item's data
local function Worth(id)
    local _, _, quality, _, _, _, _, _, _, _, vendor, _, _, bind = ItemInfo(id)
    if vendor == nil then return nil end
    local A = IF.Auction
    -- (grey, bound on pickup, quest items: no auction house for them)
    if not A or quality == 0 or bind == 1 or bind == 4 then return vendor, vendor, true end
    local net = A.UnitNet(id)
    if not net then
        local _, _, now = A.Latest(id)
        net = now and now * (1 - A.Cut())
    end
    if not net then return vendor, vendor, false end
    return vendor, math.max(vendor, math.floor(net)), true
end

-- A day's ledger (today's made when asked)
local function Book(day)
    if not day.ledger then day.ledger = { p = {}, u = {} } end
    return day.ledger
end

-- A unit's worth on a day: best, vendor, rough (not final yet). A past
-- day's is frozen as it is now, the vendor's where the auction house never
-- priced it.
function L.Unit(day, id)
    local led = Book(day)
    local u = led.u[id]
    if u then return u[1], u[2], false end
    local vendor, best, final = Worth(id)
    if not vendor then return 0, 0, true end
    final = final or day ~= J.Day()
    if final then led.u[id] = { best, vendor } end
    return best, vendor, not final
end

local function Store()
    J.Day()
    local db = IF.charDB.journal
    db.ledger = db.ledger or {}
    return db.ledger
end

local function NewRun() return { from = time(), last = time(), s = 0, c = 0, i = {}, sales = 0, quest = 0, spent = 0 } end

-- The run going on and the place now (a new place when it changed, a
-- new run after a while away)
local function Live()
    local st = Store()
    local now = time()
    if not st.run or now - st.run.last > RUN_GAP then st.run, st.here = NewRun(), nil end
    st.run.last = now
    local zone, sub = J.Zone() or "?", J.Sub() or ""
    local here = st.here
    if not here or here.zone ~= zone or here.sub ~= sub or now - here.last > RUN_GAP then
        here = NewRun()
        here.zone, here.sub = zone, sub
        st.here = here
    end
    here.last = now
    return st.run, here
end

-- Where the player is today: its place's record
local function Place()
    local led = Book(J.Day())
    local zone, sub = J.Zone() or "?", J.Sub() or ""
    led.p[zone] = led.p[zone] or {}
    local rec = led.p[zone][sub]
    if not rec then
        rec = { s = 0, c = 0, i = {} }
        led.p[zone][sub] = rec
    end
    return rec
end

function L.Tick(seconds)
    if not On() then return end
    local run, here = Live()
    run.s, here.s = run.s + seconds, here.s + seconds
    local rec = Place()
    rec.s = rec.s + seconds
end

function L.Loot(id, count)
    local run, here = Live()
    local rec = Place()
    for _, t in ipairs({ run.i, here.i, rec.i }) do t[id] = (t[id] or 0) + count end
    -- (its worth frozen now, if known)
    L.Unit(J.Day(), id)
end

-- One of our own characters (the core's list of them, on this realm)
local function Ours(name)
    if type(name) ~= "string" then return false end
    name = name:match("^[^-]+")
    for _, c in ipairs(IF.GameData.AltSkills()) do
        if c.name == name then return true end
    end
    return false
end

local SALE = { sell = "sell", sale = "sale", trade = "trade", letter = "mail", mail = "mail" }

-- Money booked by where it came from (k = -1 takes it back)
local function Count(amount, src, who, k)
    local led = Book(J.Day())
    local run, here = Live()
    if amount < 0 then
        -- (gold sent to one of ours: not spent)
        if src == "postage" and Ours(who) then return end
        led.spent = (led.spent or 0) - amount * k
        run.spent, here.spent = run.spent - amount * k, here.spent - amount * k
    elseif src == "coin" then
        local rec = Place()
        rec.c = rec.c + amount * k
        run.c, here.c = run.c + amount * k, here.c + amount * k
    elseif src == "quest" then
        led.quest = (led.quest or 0) + amount * k
        run.quest, here.quest = run.quest + amount * k, here.quest + amount * k
    elseif SALE[src] and not ((src == "letter" or src == "mail") and Ours(who)) then
        local key = SALE[src]
        led[key] = (led[key] or 0) + amount * k
        run.sales, here.sales = run.sales + amount * k, here.sales + amount * k
    end
end

-- A change in money: amount (+ earned, - spent), its source (Journal.lua's
-- money sources) and who it was with (a letter's sender, a letter's addressee)
function L.Money(amount, src, who)
    Count(amount, src, who, 1)
end

-- What a change in money was for, said after it was booked
function L.Moved(amount, src, who, toSrc, toWho)
    if not On() then return end
    Count(amount, src, who, -1)
    Count(amount, toSrc, toWho, 1)
end

-- A new run, from now
function L.Restart()
    local st = Store()
    st.run, st.here = nil, nil
    Live()
end

---------------------------------------------------------------------------
-- Read back, for the page
---------------------------------------------------------------------------

-- Items { [id] = count } worth on `day`: best, vendor, rough
local function ItemsWorth(day, items)
    local best, vendor, rough = 0, 0, false
    for id, n in pairs(items) do
        local b, v, r = L.Unit(day, id)
        best, vendor, rough = best + b * n, vendor + v * n, rough or r
    end
    return best, vendor, rough
end

-- A run's sums (the run, or the place now): { s, from, coin, best, vendor
-- (each with the coin), sales, quest, spent, rough, zone, sub }
local function Sums(r)
    local best, vendor, rough = ItemsWorth(J.Day(), r.i)
    return { s = r.s, from = r.from, coin = r.c, best = best + r.c, vendor = vendor + r.c, sales = r.sales,
        quest = r.quest, spent = r.spent, rough = rough, zone = r.zone, sub = r.sub ~= "" and r.sub or nil }
end

-- The run going on and the place now, each Sums
function L.Live()
    local run, here = Live()
    return Sums(run), Sums(here)
end

-- Per hour, over `seconds` (nil under a minute)
function L.PerHour(value, seconds)
    if not seconds or seconds < 60 then return nil end
    return math.floor(value * 3600 / seconds)
end

-- A place's sums on a day, with each item's worth there: worth = { [id] = {
-- best, vendor } }
local function PlaceSums(day, zone, sub, rec)
    local out = { zone = zone, sub = sub ~= "" and sub or nil, s = rec.s, coin = rec.c, best = rec.c,
        vendor = rec.c, rough = false, items = rec.i, worth = {} }
    for id, n in pairs(rec.i) do
        local b, v, r = L.Unit(day, id)
        out.worth[id] = { b * n, v * n }
        out.best, out.vendor, out.rough = out.best + b * n, out.vendor + v * n, out.rough or r
    end
    return out
end

-- A place's loot an hour: from a minute there, but where the player is today from RATE_FROM, as
-- its first minutes swing it. `today`: p's time includes today's. p: a zone's sums (with subs)
-- or a sub's.
local RATE_FROM = 600
function L.Rate(p, today)
    if today and p.s < RATE_FROM and p.zone == (J.Zone() or "?")
        and (p.subs or (p.sub or "") == (J.Sub() or "")) then
        return nil
    end
    return L.PerHour(p.best, p.s)
end

local function ByRate(today)
    return function(a, b)
        local ra, rb = L.Rate(a, today) or -1, L.Rate(b, today) or -1
        if ra ~= rb then return ra > rb end
        return (a.sub or a.zone) < (b.sub or b.zone)
    end
end

-- A past day's sums once all its worth is frozen: they no longer change
local settled = {}

-- A day's ledger read back, or nil: { places = { zone's sums, subs = {
-- sub's sums } } (the most looted an hour first), best, vendor, coin, s, rough,
-- sell, sale, trade, mail, sales, quest, spent }. Shared: read, never written.
function L.Day(key)
    local day = J.Day(key)
    if not (day and day.ledger) then return nil end
    if settled[key] then return settled[key] end
    local led = day.ledger
    local out = { places = {}, best = 0, vendor = 0, coin = 0, s = 0, rough = false, sell = led.sell or 0,
        sale = led.sale or 0, trade = led.trade or 0, mail = led.mail or 0, quest = led.quest or 0,
        spent = led.spent or 0 }
    out.sales = out.sell + out.sale + out.trade + out.mail
    local byRate = ByRate(key == J.TodayKey())
    for zone, subs in pairs(led.p) do
        local z = { zone = zone, subs = {}, best = 0, vendor = 0, coin = 0, s = 0, rough = false, items = {} }
        for sub, rec in pairs(subs) do
            local p = PlaceSums(day, zone, sub, rec)
            z.subs[#z.subs + 1] = p
            z.best, z.vendor, z.coin, z.s = z.best + p.best, z.vendor + p.vendor, z.coin + p.coin, z.s + p.s
            z.rough = z.rough or p.rough
            for id, n in pairs(rec.i) do z.items[id] = (z.items[id] or 0) + n end
        end
        table.sort(z.subs, byRate)
        out.places[#out.places + 1] = z
        out.best, out.vendor, out.coin, out.s = out.best + z.best, out.vendor + z.vendor, out.coin + z.coin, out.s + z.s
        out.rough = out.rough or z.rough
    end
    table.sort(out.places, byRate)
    if key and key ~= J.TodayKey() and not out.rough then settled[key] = out end
    return out
end

-- The days with a ledger, the newest first
function L.Days()
    local keys = {}
    for _, key in ipairs(J.Days()) do
        if J.Day(key).ledger then keys[#keys + 1] = key end
    end
    return keys
end

-- Every place (zone and sub) over every day, summed: { zone, sub, s,
-- coin, best, vendor, rough, days, items = { [id] = { n, best, vendor } } }
function L.Places()
    local all = {}
    for _, key in ipairs(L.Days()) do
        for _, z in ipairs(L.Day(key).places) do
            for _, one in ipairs(z.subs) do
                local id = one.zone .. "\0" .. (one.sub or "")
                local p = all[id]
                if not p then
                    p = { zone = one.zone, sub = one.sub, s = 0, coin = 0, best = 0, vendor = 0, rough = false,
                        days = {}, items = {} }
                    all[id] = p
                end
                p.s, p.coin, p.best, p.vendor = p.s + one.s, p.coin + one.coin, p.best + one.best, p.vendor + one.vendor
                p.rough = p.rough or one.rough
                p.days[#p.days + 1] = { key = key, best = one.best, s = one.s }
                for item, n in pairs(one.items) do
                    local w = one.worth[item]
                    local it = p.items[item] or { n = 0, best = 0, vendor = 0 }
                    it.n, it.best, it.vendor = it.n + n, it.best + w[1], it.vendor + w[2]
                    p.items[item] = it
                end
            end
        end
    end
    local list = {}
    for _, p in pairs(all) do list[#list + 1] = p end
    return list
end

-- Items { [id] = count } on `key`'s day, the most worth first, `max` of
-- them: { { id, n, best, vendor } }
function L.TopItems(key, items, max)
    local day = J.Day(key)
    local list = {}
    for id, n in pairs(items) do
        local b, v = L.Unit(day, id)
        list[#list + 1] = { id = id, n = n, best = b * n, vendor = v * n }
    end
    table.sort(list, function(a, b)
        if a.best ~= b.best then return a.best > b.best end
        return a.id < b.id
    end)
    for i = #list, max + 1, -1 do list[i] = nil end
    return list
end
