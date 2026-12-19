-- The money ledger, account-wide in IF.db.ledger: every booking of copper
-- gained or spent, summed per period, source, item and character.
--   chars = { "<realm>-<name>", ... }   each character once, bookings store its index
--   e = { "time;char;src;amount;item;qty", ... }   single bookings, oldest first
--   d = { "day;char;src;item;amount;qty", ... }    sums per day after 90 days
--   bal = { [char] = copper }           the purse as last reconciled
--   pend = { [char] = copper }          booked since then, kept so a reload inside the window loses nothing
-- What the purse shows but nothing booked is booked as "unknown", never dropped.
local IF = ImprovedForever

local L = {}
IF.Ledger = L

local KEEP = 90 * 86400
local DAY = "%Y-%m-%d"
-- Sources whose bookings of one day, character and item are one entry (coins from enemies, per zone)
L.DAILY = { coin = true }

local moneyToken = 0

local function Store()
    local db = IF.db.ledger
    if not db then
        db = { chars = {}, e = {}, d = {}, bal = {} }
        IF.db.ledger = db
    end
    db.pend = db.pend or {}
    return db
end

local function CharIndex(key)
    local chars = Store().chars
    for i, k in ipairs(chars) do
        if k == key then return i end
    end
    chars[#chars + 1] = key
    return #chars
end

local function Me()
    return CharIndex(IF.GameData.Key())
end

local function ParseEntry(s)
    local t, c, src, amount, item, qty = s:match("^(%d+);(%d+);([^;]*);(-?%d+);([^;]*);([^;]*)$")
    return tonumber(t), tonumber(c), src, tonumber(amount), tonumber(item), tonumber(qty)
end

local function ParseDay(s)
    local day, c, src, item, amount, qty = s:match("^([^;]+);(%d+);([^;]*);([^;]*);(-?%d+);([^;]*)$")
    return day, tonumber(c), src, tonumber(item), tonumber(amount), tonumber(qty)
end

local function DayStart(day)
    local y, m, d = day:match("^(%d+)-(%d+)-(%d+)$")
    return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0 })
end

-- (after the last change: a source booked a moment late still counts. J.Claim takes
-- a claim up to 3 s after the money, in whole seconds, so the wait is longer)
local WAIT = 4

local function Arm()
    moneyToken = moneyToken + 1
    local mine = moneyToken
    C_Timer.After(WAIT, function()
        if mine == moneyToken then L.Reconcile() end
    end)
end

function L.Book(src, amount, item, qty)
    local db = Store()
    local c, now = Me(), time()
    db.pend[c] = (db.pend[c] or 0) + amount
    Arm()
    if L.DAILY[src] then
        local today = date(DAY, now)
        for i = #db.e, 1, -1 do
            local t, lc, lsrc, lamount, litem, lqty = ParseEntry(db.e[i])
            if date(DAY, t) ~= today then break end
            if lc == c and lsrc == src and litem == item then
                local sum = (lqty or qty) and ((lqty or 0) + (qty or 0)) or ""
                db.e[i] = table.concat({ t, c, src, lamount + amount, item or "", sum }, ";")
                return
            end
        end
    end
    db.e[#db.e + 1] = table.concat({ now, c, src, amount, item or "", qty or "" }, ";")
end

-- Sum(from, to, filter, by): bookings in [from, to) as { [group] = { amount, qty } };
-- filter = { char = key, src = code, item = id }; by = "src", "item", "char", "day" or nil (key "all")
function L.Sum(from, to, filter, by)
    local db = Store()
    filter = filter or {}
    local want
    if filter.char then
        for i, k in ipairs(db.chars) do
            if k == filter.char then want = i end
        end
        if not want then return {} end
    end
    local out = {}
    local function Add(day, c, src, item, amount, qty)
        if (want and c ~= want) or (filter.src and src ~= filter.src) or (filter.item and item ~= filter.item) then return end
        local key = "all"
        if by == "src" then key = src
        elseif by == "item" then key = item or 0
        elseif by == "char" then key = db.chars[c]
        elseif by == "day" then key = day end
        local g = out[key]
        if not g then g = { amount = 0, qty = 0 }; out[key] = g end
        g.amount = g.amount + amount
        g.qty = g.qty + (qty or 0)
    end
    for _, s in ipairs(db.e) do
        local t, c, src, amount, item, qty = ParseEntry(s)
        if t >= from and t < to then Add(date(DAY, t), c, src, item, amount, qty) end
    end
    for _, s in ipairs(db.d) do
        local day, c, src, item, amount, qty = ParseDay(s)
        local t = DayStart(day)
        if t >= from and t < to then Add(day, c, src, item, amount, qty) end
    end
    return out
end

-- Bookings older than 90 days become sums per day, character, source and item
function L.Compact(now)
    local db = Store()
    local cutoff = now - KEEP
    local keep, sums, keys = {}, {}, {}
    local function Add(day, c, src, item, amount, qty)
        local key = table.concat({ day, c, src, item or "" }, ";")
        local g = sums[key]
        if not g then g = { amount = 0, qty = 0 }; sums[key] = g; keys[#keys + 1] = key end
        g.amount = g.amount + amount
        g.qty = g.qty + (qty or 0)
    end
    local moved
    for _, s in ipairs(db.e) do
        local t, c, src, amount, item, qty = ParseEntry(s)
        if t < cutoff then
            moved = true
            Add(date(DAY, t), c, src, item, amount, qty)
        else
            keep[#keep + 1] = s
        end
    end
    if not moved then return end
    for _, s in ipairs(db.d) do
        local day, c, src, item, amount, qty = ParseDay(s)
        Add(day, c, src, item, amount, qty)
    end
    table.sort(keys)
    local d = {}
    for i, key in ipairs(keys) do
        local g = sums[key]
        local day, c, src, item = key:match("^([^;]+);(%d+);([^;]*);([^;]*)$")
        d[i] = table.concat({ day, c, src, item, g.amount, g.qty > 0 and g.qty or "" }, ";")
    end
    db.e, db.d = keep, d
end

-- The purse against the balance last reconciled plus what was booked since
function L.Reconcile()
    if not IF.db then return end
    local db = Store()
    local c, money = Me(), GetMoney()
    if IF.Secret(money) then return end
    local was = db.bal[c]
    db.bal[c] = money
    local diff = was and money - (was + (db.pend[c] or 0)) or 0
    db.pend[c] = 0
    if diff ~= 0 then
        db.e[#db.e + 1] = table.concat({ time(), c, "unknown", diff, "", "" }, ";")
    end
end

IF.OnLogin(function()
    L.Compact(time())
    L.Reconcile()
end)

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_MONEY")
f:SetScript("OnEvent", Arm)
