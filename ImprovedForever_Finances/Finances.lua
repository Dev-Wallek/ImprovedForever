-- The Finances model, read from IF.Ledger: what came in and went out over a
-- period (7 days, 30 days, or false for all time), for this character or all,
-- by day and by source. Sources group as the window lists them: every auction
-- code (ah*, and the old "auction") is one row. Net is the ledger's own sum,
-- earned and spent come from its single bookings, so they add up to it.
local IF = ImprovedForever

local F = {}
IF.Finances = F

local L = IF.Ledger
local DAY, BARS = 86400, 30

F.LABELS = {
    auction = "Auction", coin = "Looted coins", quest = "Quests", sell = "Vendor sales", buy = "Vendor purchases",
    repair = "Repairs", training = "Training", flight = "Flights", mail = "Mail", trade = "Trade",
    transfer = "Own characters", guildbank = "Guild bank", barber = "Barber", unknown = "Unexplained",
}

function F.Group(src)
    return (src == "auction" or src:find("^ah")) and "auction" or src
end

function F.Label(key) return F.LABELS[key] or key end

function F.Midnight(t)
    local d = date("*t", t)
    return time({ year = d.year, month = d.month, day = d.day, hour = 0 })
end

-- [from, to) of the last `period` days, today included
function F.Range(period, now)
    local d = date("*t", now)
    local to = time({ year = d.year, month = d.month, day = d.day + 1, hour = 0 })
    local from = period and time({ year = d.year, month = d.month, day = d.day - period + 1, hour = 0 }) or 0
    return from, to
end

local function Base(all)
    return { char = not all and IF.GameData.Key(nil, IF.GameData.FullName("player")) or nil }
end

-- { earned, spent (negative), net, from, to, days = { { t = midnight, earned, spent } } oldest first,
--   sources = { { key, label, earned, spent, net, n } } }
function F.Data(period, all, now)
    now = now or time()
    local from, to = F.Range(period, now)
    local filter = Base(all)
    local data = { earned = 0, spent = 0, net = 0, from = from, to = to, days = {}, sources = {} }
    local byDay, byGroup = {}, {}
    for _, e in ipairs(L.Entries(from, to, filter)) do
        local key, t = F.Group(e.src), F.Midnight(e.t)
        local g, d = byGroup[key], byDay[t]
        if not g then
            g = { key = key, label = F.Label(key), earned = 0, spent = 0, net = 0, n = 0 }
            byGroup[key] = g
            data.sources[#data.sources + 1] = g
        end
        if not d then
            d = { t = t, earned = 0, spent = 0 }
            byDay[t] = d
            data.days[#data.days + 1] = d
        end
        -- (a booking of 0, an auction that expired, counts but adds to neither side)
        local side = e.amount > 0 and "earned" or e.amount < 0 and "spent"
        if side then
            g[side], d[side], data[side] = g[side] + e.amount, d[side] + e.amount, data[side] + e.amount
        end
        g.n = g.n + 1
    end
    table.sort(data.days, function(a, b) return a.t < b.t end)
    for src, s in pairs(L.Sum(from, to, filter, "src")) do
        byGroup[F.Group(src)].net = byGroup[F.Group(src)].net + s.amount
    end
    data.net = (L.Sum(from, to, filter).all or { amount = 0 }).amount
    return data
end

-- The rows a filter ("all", "earned", "spent") lists, the biggest first
function F.Rows(data, mode)
    local rows = {}
    for _, g in ipairs(data.sources) do
        if mode == "all" or (mode == "earned" and g.earned > 0) or (mode == "spent" and g.spent < 0) then
            rows[#rows + 1] = g
        end
    end
    local function Size(g)
        if mode == "earned" then return g.earned end
        if mode == "spent" then return -g.spent end
        return math.abs(g.net)
    end
    table.sort(rows, function(a, b)
        if Size(a) ~= Size(b) then return Size(a) > Size(b) end
        return a.key < b.key
    end)
    return rows
end

-- The bars: a day each; in all time weeks, once the days are more than 30.
-- { per = days a bar, bars = { { earned, spent, ago } } oldest first }
function F.Bars(data, period, now)
    local today = F.Midnight(now or time())
    local count, per = period or BARS, 1
    if not period then
        local first = today
        for _, d in ipairs(data.days) do first = math.min(first, d.t) end
        local span = math.floor((today - first) / DAY + 0.5) + 1
        if span > BARS then
            per = math.ceil(span / BARS / 7) * 7
            count = math.ceil(span / per)
        end
    end
    local bars = {}
    for i = 1, count do bars[i] = { earned = 0, spent = 0, ago = count - i } end
    for _, d in ipairs(data.days) do
        local ago = math.floor(math.floor((today - d.t) / DAY + 0.5) / per)
        local b = bars[count - ago]
        if b then
            b.earned, b.spent = b.earned + d.earned, b.spent + d.spent
        end
    end
    return { per = per, bars = bars }
end

-- A source row's bookings in the period, newest first (the filter's side only)
function F.Bookings(period, all, key, mode, now)
    local from, to = F.Range(period, now or time())
    local filter = Base(all)
    local srcs = {}
    for src in pairs(L.Sum(from, to, filter, "src")) do
        if F.Group(src) == key then srcs[src] = true end
    end
    filter.srcs = srcs
    local out = {}
    for _, e in ipairs(L.Entries(from, to, filter)) do
        if mode == "all" or (mode == "earned" and e.amount > 0) or (mode == "spent" and e.amount < 0) then
            out[#out + 1] = e
        end
    end
    return out
end
