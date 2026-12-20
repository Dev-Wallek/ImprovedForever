-- The money ledger, account-wide in IF.db.ledger: every booking of copper
-- gained or spent, summed per period, source, item and character.
--   chars = { "<realm>-<name>", ... }   each character once, bookings store its index
--   e = { "time;char;src;amount;item;qty[;house]", ... }   single bookings, oldest first;
--       house (A/H/N) only on auction bookings
--   d = { "day;char;src;item;amount;qty[;house]", ... }    sums per day after 90 days
--   a = { [auctionID] = "char;house;item;qty;unitPrice;deposit;endsAt[;state]" }   auctions posted and not yet ended
--       (LedgerSources); state 1 marks one that is sold, its letter not taken yet, 2 one gone after its end, sold or expired
--   bal = { [char] = copper }           the purse as last reconciled
--   pend = { [char] = copper }          booked since then, kept so a reload inside the window loses nothing
--   imported = { [char] = true }        the character's old journal days were taken over (L.Import)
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
L.Me = Me

function L.Auctions()
    local db = Store()
    db.a = db.a or {}
    return db.a
end

-- The house of the auction house open now: the auctioneer's faction, else the player's; N when neither has one
local FACTION_HOUSE = { Alliance = "A", Horde = "H" }
function L.HouseHere()
    return FACTION_HOUSE[UnitFactionGroup(UnitExists("npc") and "npc" or "player")] or "N"
end

local function ParseEntry(s)
    local t, c, src, amount, item, qty, house = s:match("^(%d+);(%d+);([^;]*);(-?%d+);([^;]*);([^;]*);?([^;]*)$")
    return tonumber(t), tonumber(c), src, tonumber(amount), tonumber(item), tonumber(qty), house ~= "" and house or nil
end

local function ParseDay(s)
    local day, c, src, item, amount, qty, house = s:match("^([^;]+);(%d+);([^;]*);([^;]*);(-?%d+);([^;]*);?([^;]*)$")
    return day, tonumber(c), src, tonumber(item), tonumber(amount), tonumber(qty), house ~= "" and house or nil
end

local function DayStart(day)
    local y, m, d = day:match("^(%d+)-(%d+)-(%d+)$")
    return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0 })
end

-- (after the last change: a source booked a moment late still counts. A booking from
-- LedgerSources' claim lands up to its CLAIM seconds after the money and must still
-- come before the reconcile, so WAIT is longer than CLAIM)
local WAIT = 4

local function Arm()
    moneyToken = moneyToken + 1
    local mine = moneyToken
    C_Timer.After(WAIT, function()
        if mine == moneyToken then L.Reconcile() end
    end)
end

function L.Book(src, amount, item, qty, house)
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
    db.e[#db.e + 1] = table.concat({ now, c, src, amount, item or "", qty or "" }, ";") .. (house and ";" .. house or "")
end

-- (the filter's test, one for Sum and Entries; nil when its character was never booked)
local function Matcher(db, filter)
    local want
    if filter.char then
        for i, k in ipairs(db.chars) do
            if k == filter.char then want = i end
        end
        if not want then return nil end
    end
    return function(c, src, item, house)
        return not ((want and c ~= want) or (filter.src and src ~= filter.src)
            or (filter.srcs and not filter.srcs[src]) or (filter.item and item ~= filter.item)
            or (filter.house and house ~= filter.house))
    end
end

-- Entries(from, to, filter): the bookings Sum adds up (same window, same filter), newest first, as
-- { t, char = key, src, amount, item, qty, house, day }; day marks the sum of a whole day (t: its start)
function L.Entries(from, to, filter)
    local db = Store()
    local match = Matcher(db, filter or {})
    if not match then return {} end
    local out = {}
    local function Add(t, c, src, item, amount, qty, house, day)
        if t >= from and t < to and match(c, src, item, house) then
            out[#out + 1] = { t = t, char = db.chars[c], src = src, amount = amount, item = item, qty = qty,
                house = house, day = day, seq = #out }
        end
    end
    for _, s in ipairs(db.e) do
        local t, c, src, amount, item, qty, house = ParseEntry(s)
        Add(t, c, src, item, amount, qty, house)
    end
    for _, s in ipairs(db.d) do
        local day, c, src, item, amount, qty, house = ParseDay(s)
        Add(DayStart(day), c, src, item, amount, qty, house, true)
    end
    table.sort(out, function(a, b)
        if a.t ~= b.t then return a.t > b.t end
        return a.seq > b.seq
    end)
    for _, e in ipairs(out) do e.seq = nil end
    return out
end

-- Sum(from, to, filter, by): bookings in [from, to) as { [group] = { amount, qty } };
-- filter = { char = key, src = code, srcs = { [code] = true }, item = id, house = "A"/"H"/"N" };
-- by = "src", "item", "char", "day" or nil (key "all")
function L.Sum(from, to, filter, by)
    local db = Store()
    local match = Matcher(db, filter or {})
    if not match then return {} end
    local out = {}
    local function Add(day, c, src, item, amount, qty, house)
        if not match(c, src, item, house) then return end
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
        local t, c, src, amount, item, qty, house = ParseEntry(s)
        if t >= from and t < to then Add(date(DAY, t), c, src, item, amount, qty, house) end
    end
    for _, s in ipairs(db.d) do
        local day, c, src, item, amount, qty, house = ParseDay(s)
        local t = DayStart(day)
        if t >= from and t < to then Add(day, c, src, item, amount, qty, house) end
    end
    return out
end

-- Bookings older than 90 days become sums per day, character, source and item
function L.Compact(now)
    local db = Store()
    local cutoff = now - KEEP
    local keep, sums, keys = {}, {}, {}
    local function Add(day, c, src, item, amount, qty, house)
        local key = table.concat({ day, c, src, item or "", house or "" }, ";")
        local g = sums[key]
        if not g then g = { amount = 0, qty = 0 }; sums[key] = g; keys[#keys + 1] = key end
        g.amount = g.amount + amount
        g.qty = g.qty + (qty or 0)
    end
    local moved
    for _, s in ipairs(db.e) do
        local t, c, src, amount, item, qty, house = ParseEntry(s)
        if t < cutoff then
            moved = true
            Add(date(DAY, t), c, src, item, amount, qty, house)
        else
            keep[#keep + 1] = s
        end
    end
    if not moved then return end
    for _, s in ipairs(db.d) do
        local day, c, src, item, amount, qty, house = ParseDay(s)
        Add(day, c, src, item, amount, qty, house)
    end
    table.sort(keys)
    local d = {}
    for i, key in ipairs(keys) do
        local g = sums[key]
        local day, c, src, item, house = key:match("^([^;]+);(%d+);([^;]*);([^;]*);([^;]*)$")
        d[i] = table.concat({ day, c, src, item, g.amount, g.qty ~= 0 and g.qty or "" }, ";") .. (house ~= "" and ";" .. house or "")
    end
    db.e, db.d = keep, d
end

-- Journal money lines by source; "other" and anything else stays unexplained (ends in "unknown")
local JOURNAL_SRC = {
    sell = "sell", sale = "auction", refund = "auction", auction = "auction", letter = "mail", mail = "mail",
    postage = "mail", buy = "buy", repair = "repair", training = "training", flight = "flight", trade = "trade",
}

local function Total(t)
    local n = 0
    for _, v in pairs(t) do n = n + v end
    return n
end

-- One journal day as sums per source, "unknown" for what the journal's earned and spent say beyond them.
-- Reading A is the day's own ledger, reading B the money lines; the one explaining more copper wins.
local function JournalDay(d)
    local up, down, quest, hunt, legacy = {}, {}, 0, 0, 0
    for _, e in ipairs(d.events or {}) do
        if e.k == "money" and e.amount then
            local src = JOURNAL_SRC[e.src]
            if e.amount > 0 then
                -- a mail line without sender or item was a coin picked up with the mailbox wrongly open
                if e.src == "mail" and not e.from and not e.what then legacy = legacy + e.amount
                elseif src then up[src] = (up[src] or 0) + e.amount end
            elseif src then
                down[src] = (down[src] or 0) + e.amount
            end
        elseif e.k == "quest" then quest = quest + (e.money or 0)
        elseif e.k == "hunt" then hunt = hunt + (e.coin or 0) end
    end
    local pick = { quest = quest, coin = hunt + legacy }
    for src, v in pairs(up) do pick[src] = v end
    local led = d.ledger
    if led then
        local a = { coin = 0, sell = led.sell, auction = led.sale, trade = led.trade, mail = led.mail, quest = led.quest }
        for _, subs in pairs(led.p or {}) do
            for _, r in pairs(subs) do a.coin = a.coin + (r.c or 0) end
        end
        local moved = math.min(a.mail or 0, legacy)
        a.mail, a.coin = (a.mail or 0) - moved, a.coin + moved
        if Total(a) >= Total(pick) then pick = a end
    end
    for src, v in pairs(down) do pick[src] = (pick[src] or 0) + v end
    local m = d.stats and d.stats.money or {}
    pick.unknown = (m.earned or 0) - (m.spent or 0) - Total(pick)
    return pick
end

-- Once per character: the journal's days up to today and before the first day this ledger has booked become sums per day
-- and source in db.d, the rest of each day "unknown". The journal itself is left alone.
function L.Import(journal, today)
    local db = Store()
    local c = Me()
    db.imported = db.imported or {}
    if db.imported[c] then return end
    db.imported[c] = true
    if not (journal and journal.days) then return end
    -- (the first day this ledger has booked for the character; today counts while it has none)
    local limit
    for _, s in ipairs(db.e) do
        local t, lc = ParseEntry(s)
        if lc == c and not (limit and date(DAY, t) >= limit) then limit = date(DAY, t) end
    end
    for _, s in ipairs(db.d) do
        local day, lc = ParseDay(s)
        if lc == c and not (limit and day >= limit) then limit = day end
    end
    local days = {}
    for day in pairs(journal.days) do
        if day <= today and not (limit and day >= limit) then days[#days + 1] = day end
    end
    table.sort(days)
    for _, day in ipairs(days) do
        local sums = JournalDay(journal.days[day])
        local srcs = {}
        for src, v in pairs(sums) do
            if v ~= 0 then srcs[#srcs + 1] = src end
        end
        table.sort(srcs)
        for _, src in ipairs(srcs) do
            db.d[#db.d + 1] = table.concat({ day, c, src, "", sums[src], "" }, ";")
        end
    end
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
    L.Import(IF.charDB and IF.charDB.journal, date(DAY, time()))
    L.Compact(time())
    L.Reconcile()
end)

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_MONEY")
f:SetScript("OnEvent", Arm)
