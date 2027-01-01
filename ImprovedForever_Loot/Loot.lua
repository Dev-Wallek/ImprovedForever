-- What the player's looting is worth. Account-wide in IF.db.loot:
--   r = { [realm] = { [day "YYYY-MM-DD"] = {
--       u = { [itemID] = { best, vendor, rough? } }   what one item was worth that day, kept once known
--       c = { [character] = { [zone] = { [subzone or ""] = rec } } } } } }
--   rec = { s = seconds, c = copper, m = {[id]=n}, g = {...}, f = {...}, o = {...} }
--       m enemies, g gathering, f fishing, o other (chests, objects); a table only when used
-- The character's run (IF.charDB.loot.run) has the same fields, plus day and from.
-- Days older than 90 are deleted at login.
local IF = ImprovedForever
local GD, IV = IF.GameData, IF.ItemValue

local Lo = {}
IF.Loot = Lo

local DAY = "%Y-%m-%d"
local KEEP_DAYS = 90
local TICK = 10
local WINDOW = 2                 -- seconds a loot's lines still count for it after it closed
local KINDS = { "m", "g", "f", "o" }

local function Key(now, ago)
    local d = date("*t", now)
    return date(DAY, time({ year = d.year, month = d.month, day = d.day - (ago or 0), hour = 12 }))
end

local function Today() return Key(time()) end

local function Realm()
    local db = IF.db.loot or { v = 1, r = {} }
    IF.db.loot = db
    local name = GetRealmName()
    db.r[name] = db.r[name] or {}
    return db.r[name]
end

local function Me() return IF.GameData.FullName("player") end

-- (the character's place today, made when asked for)
local function DayRec(key)
    local realm = Realm()
    realm[key] = realm[key] or { u = {}, c = {} }
    return realm[key]
end

local function Place(key, zone, sub)
    local day = DayRec(key)
    local places = day.c[Me()] or {}
    day.c[Me()] = places
    local subs = places[zone] or {}
    places[zone] = subs
    subs[sub] = subs[sub] or { s = 0, c = 0 }
    return subs[sub]
end

local function Here()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    return zone ~= "" and zone or "?", GetSubZoneText and GetSubZoneText() or ""
end

local function NewRun() return { day = Today(), from = time(), s = 0, c = 0 } end

local function Run()
    local db = IF.charDB.loot or {}
    IF.charDB.loot = db
    db.run = db.run or NewRun()
    return db.run
end

---------------------------------------------------------------------------
-- Value: one item's worth on a day, kept once it is settled (or the day is over)
---------------------------------------------------------------------------
-- best, vendor, rough; a day before today is over (the readers' now may lie in the future)
local function Unit(key, id)
    local u = DayRec(key).u
    local kept = u[id]
    if kept then return kept[1], kept[2], kept[3] == 1 end
    local vendor, best, final = IV.Worth(id)
    if not vendor then return 0, 0, true end
    if final or key < Today() then u[id] = { best, vendor, (not final) and 1 or nil } end
    return best, vendor, not final
end

-- Adds the items of a record or run to into.best[kind] and into.vendor[kind] (their worth that day)
local function Add(into, key, items)
    for _, kind in ipairs(KINDS) do
        for id, n in pairs(items[kind] or {}) do
            local best, vendor, rough = Unit(key, id)
            into.best[kind] = into.best[kind] + best * n
            into.vendor[kind] = into.vendor[kind] + vendor * n
            into.rough = into.rough or rough
        end
    end
end

local function Sums() return { best = { m = 0, g = 0, f = 0, o = 0 }, vendor = { m = 0, g = 0, f = 0, o = 0 }, rough = false } end

local function Total(by, origin)
    local n = 0
    for _, kind in ipairs(KINDS) do
        if origin == "all" or origin == kind then n = n + by[kind] end
    end
    return n
end

---------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------
local src = { kind = "o", open = false, untilT = 0 }
local castAt

local function Secret(v) return IF.Secret(v) end

local function Origin(acquiredFromItem)
    if IsFishingLoot and IsFishingLoot() then return "f" end
    if castAt and GetTime() - castAt <= WINDOW then return "g" end
    if acquiredFromItem then return "o" end
    local guid = GetLootSourceInfo and GetLootSourceInfo(1)
    if type(guid) == "string" and not Secret(guid) then
        return (guid:find("^Creature") or guid:find("^Vehicle")) and "m" or "o"
    end
    if UnitExists("target") and UnitIsDead("target") and not UnitIsPlayer("target") then
        return "m"
    end
    return "o"
end

local LOOT_SELF = IF.ChatPatterns(true, _G.LOOT_ITEM_SELF)

local function Count(t, kind, id, n)
    t[kind] = t[kind] or {}
    t[kind][id] = (t[kind][id] or 0) + n
end

local function Looted(msg)
    if not IF.ChatMatch(msg, LOOT_SELF) then return end
    if _G.MailFrame and MailFrame:IsShown() then return end
    local id = tonumber(msg:match("|Hitem:(%d+)"))
    if not id then return end
    local n = tonumber(msg:match("|rx(%d+)")) or 1
    local kind = (src.open or GetTime() <= src.untilT) and src.kind or "o"
    local key = Today()
    Count(Run(), kind, id, n)
    Count(Place(key, Here()), kind, id, n)
    Unit(key, id)
end

local HANDLERS = {
    LOOT_OPENED = function(_, acquiredFromItem)
        src.kind, src.open = Origin(acquiredFromItem), true
    end,
    LOOT_CLOSED = function()
        src.open, src.untilT = false, GetTime() + WINDOW
    end,
    UNIT_SPELLCAST_SUCCEEDED = function(unit, _, spellID)
        if unit == "player" and not Secret(spellID) and GD.GATHER_SPELLS[spellID] then castAt = GetTime() end
    end,
    CHAT_MSG_LOOT = Looted,
    PLAYER_ENTERING_WORLD = function(isInitialLogin)
        local run = Run()
        if isInitialLogin and run.day ~= Today() then IF.charDB.loot.run = NewRun() end
    end,
}

function Lo.Handle(event, ...)
    local fn = IF.charDB and HANDLERS[event]
    if fn then fn(...) end
end

-- Coins from the ledger's own reading of enemies' purses
IF.Ledger.OnBook(function(source, amount)
    if source ~= "coin" or amount <= 0 then return end
    Run().c = Run().c + amount
    local rec = Place(Today(), Here())
    rec.c = rec.c + amount
end)

-- Time counts except in a rest area
function Lo.Tick()
    if IsResting() then return end
    Run().s = Run().s + TICK
    local rec = Place(Today(), Here())
    rec.s = rec.s + TICK
end

function Lo.Restart()
    IF.charDB.loot = IF.charDB.loot or {}
    IF.charDB.loot.run = NewRun()
end

-- The player's loot under his first name moves to his full name, day by day, unless that day has one
function Lo.Rename()
    local first, full = UnitName("player"), Me()
    if not (first and full) or full == first then return end
    for _, day in pairs(Realm()) do
        if day.c and day.c[first] and not day.c[full] then
            day.c[full], day.c[first] = day.c[first], nil
        end
    end
end

-- Days older than 90 are dropped, in every realm
function Lo.Prune(now)
    local cutoff = Key(now or time(), KEEP_DAYS)
    for _, days in pairs(IF.db.loot and IF.db.loot.r or {}) do
        for key in pairs(days) do
            if key < cutoff then days[key] = nil end
        end
    end
end

-- The oldest day with a record (this character's unless all), a day key; nil when none
function Lo.Oldest(all)
    local oldest
    for key, day in pairs(Realm()) do
        if (all or day.c[Me()]) and (not oldest or key < oldest) then oldest = key end
    end
    return oldest
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...) Lo.Handle(event, ...) end)
IF.OnLogin(function()
    Lo.Rename()
    Lo.Prune()
    for event in pairs(HANDLERS) do
        if event ~= "UNIT_SPELLCAST_SUCCEEDED" then events:RegisterEvent(event) end
    end
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    -- (wrapped: the game's ticker refuses a hooked function, and LootPanel.lua hooks Tick)
    C_Timer.NewTicker(TICK, function() Lo.Tick() end)
end)

---------------------------------------------------------------------------
-- Reading (origin: "all", "m", "g", "f" or "o"; period: days up to today; all: every
-- character of this realm)
---------------------------------------------------------------------------
-- 3900 -> "1h 05m", 720 -> "12m"
function Lo.Duration(seconds)
    local h, m = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
    return h > 0 and ("%dh %02dm"):format(h, m) or (m .. "m")
end

-- Coins, "~" before a rough one, a dim "-" for nothing
function Lo.Money(copper, rough)
    if not copper or copper == 0 then return "|cff9d917a-|r" end
    return (rough and "~" or "") .. IV.Money(copper)
end

function Lo.PlaceName(p) return p.sub == "" and p.zone or (p.zone .. ": " .. p.sub) end

function Lo.PerHour(value, seconds)
    if not seconds or seconds < 60 then return nil end
    return math.floor(value * 3600 / seconds)
end

-- Each place record of the period: fn(key, zone, sub, rec), the oldest day first
local function Each(period, all, now, fn)
    local realm = Realm()
    for ago = period - 1, 0, -1 do
        local key = Key(now, ago)
        local day = realm[key]
        for name, places in pairs(day and day.c or {}) do
            if all or name == Me() then
                for zone, subs in pairs(places) do
                    for sub, rec in pairs(subs) do fn(key, zone, sub, rec) end
                end
            end
        end
    end
end

function Lo.Data(period, origin, all, now)
    now = now or time()
    local out = { value = 0, vendor = 0, coin = 0, s = 0, rough = false, days = {}, places = {} }
    local byDay, byPlace = {}, {}
    for ago = period - 1, 0, -1 do
        local d = { key = Key(now, ago), m = 0, g = 0, f = 0, o = 0, coin = 0 }
        byDay[d.key] = d
        out.days[#out.days + 1] = d
    end
    Each(period, all, now, function(key, zone, sub, rec)
        local sums = Sums()
        Add(sums, key, rec)
        local d = byDay[key]
        for _, kind in ipairs(KINDS) do d[kind] = d[kind] + sums.best[kind] end
        d.coin = d.coin + rec.c
        local p = byPlace[zone .. "\0" .. sub]
        if not p then
            p = { zone = zone, sub = sub, s = 0, value = 0, vendor = 0, coin = 0, rough = false }
            byPlace[zone .. "\0" .. sub] = p
            out.places[#out.places + 1] = p
        end
        local coin = origin == "all" and rec.c or 0
        for _, t in ipairs({ p, out }) do
            t.s = t.s + rec.s
            t.value = t.value + Total(sums.best, origin) + coin
            t.vendor = t.vendor + Total(sums.vendor, origin) + coin
            t.coin = t.coin + rec.c
            t.rough = t.rough or sums.rough
        end
    end)
    out.rate = Lo.PerHour(out.value, out.s)
    for _, p in ipairs(out.places) do p.rate = Lo.PerHour(p.value, p.s) end
    table.sort(out.places, function(a, b)
        if (a.rate ~= nil) ~= (b.rate ~= nil) then return a.rate ~= nil end
        if a.rate ~= b.rate then return a.rate > b.rate end
        return a.zone .. a.sub < b.zone .. b.sub
    end)
    return out
end

-- The items of a place (zone, sub) over the period, worth most first, each at its own day's worth
function Lo.Items(period, origin, all, zone, sub, now)
    local byId, out = {}, {}
    now = now or time()
    Each(period, all, now, function(key, z, s, rec)
        if z ~= zone or s ~= sub then return end
        for _, kind in ipairs(KINDS) do
            if origin == "all" or origin == kind then
                for id, n in pairs(rec[kind] or {}) do
                    local best, vendor, rough = Unit(key, id)
                    local e = byId[id]
                    if not e then
                        e = { id = id, n = 0, value = 0, vendor = 0, rough = false }
                        byId[id] = e
                        out[#out + 1] = e
                    end
                    e.n, e.value, e.vendor = e.n + n, e.value + best * n, e.vendor + vendor * n
                    e.rough = e.rough or rough
                end
            end
        end
    end)
    table.sort(out, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.id < b.id
    end)
    return out
end

-- The run so far, worth at today's prices (it may have begun on an earlier day)
function Lo.Run()
    local run = Run()
    local sums = Sums()
    Add(sums, Today(), run)
    local value = Total(sums.best, "all") + run.c
    local zone, sub = Here()
    return { from = run.from, s = run.s, value = value, vendor = Total(sums.vendor, "all") + run.c, coin = run.c,
        rate = Lo.PerHour(value, run.s), rough = sums.rough, zone = zone, sub = sub }
end
