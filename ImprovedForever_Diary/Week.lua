-- The numbers of a week, Monday to Sunday in local time, and of the week before:
-- gold, loot, damage per second, quests, deaths and levels, per day and in sum,
-- read from Finances, Loot, Damage and the diary. A day without data is nil, not 0.
-- A source whose data does not reach back to the start of the week before gives
-- no comparison: its fields there are nil.
local IF = ImprovedForever

local Wk = {}
IF.Week = Wk

local DAMAGE_KEEP = 30   -- days single fights are kept (Damage keeps them so)

-- Local midnight of the day `ago` days before t's day (negative: days after it)
local function Midnight(t, ago)
    local d = date("*t", t)
    return time({ year = d.year, month = d.month, day = d.day - ago, hour = 0 })
end

-- Days since Monday, 0 to 6
local function Back(t) return (date("*t", t).wday + 5) % 7 end

-- nil when the item's data is not cached
local function Quality(id)
    return select(3, (C_Item and C_Item.GetItemInfo or GetItemInfo)(id))
end

-- The level the diary had before the day `first`: the last level line before it
local function LevelBefore(first)
    local key = date("%Y-%m-%d", first)
    for _, k in ipairs(IF.Diary.Days()) do
        if k < key then
            local level
            for _, e in ipairs(IF.Diary.Day(k)) do
                if e.k == "level" then level = tonumber(e.a) or level end
            end
            if level then return level end
        end
    end
end

-- Whether the ledger holds a booking before `before` (this character's unless all)
local function FinanceReaches(before, all)
    local filter = { char = not all and IF.GameData.Key(nil, IF.GameData.FullName("player")) or nil }
    return #IF.Ledger.Entries(0, before, filter) > 0
end

-- Whether single fights or folded sums reach back before `before`
local function DamageReaches(before)
    if next((IF.charDB.damage or {}).s or {}) then return true end
    for _, f in ipairs(IF.Damage.Fights()) do
        if f.time < before then return true end
    end
    return false
end

-- The numbers of n days from `first` (a midnight): { days, sums }
local function Collect(first, n, all)
    local ref = Midnight(first, -(n - 1)) + 12 * 3600
    local stop = Midnight(first, -n)
    local days, s = {}, {}
    for i = 1, n do days[i] = { t = Midnight(first, -(i - 1)) } end

    if IF.Finances then
        local data = IF.Finances.Data(n, all, ref)
        local byDay = {}
        for _, d in ipairs(data.days) do byDay[d.t] = d end
        for _, day in ipairs(days) do
            local d = byDay[day.t]
            if d then day.earned, day.spent = d.earned, d.spent end
        end
        s.earned, s.spent, s.net = data.earned, data.spent, data.net
    end

    if IF.Loot then
        local data = IF.Loot.Data(n, "all", all, ref)
        for i, d in ipairs(data.days) do
            local v = d.m + d.g + d.f + d.o + d.coin
            if v > 0 then days[i].loot = v end
        end
        s.loot = data.value
        local byId, list = {}, {}
        for _, p in ipairs(data.places) do
            for _, it in ipairs(IF.Loot.Items(n, "all", all, p.zone, p.sub, ref)) do
                local e = byId[it.id]
                if not e then
                    e = { id = it.id, value = 0, quality = Quality(it.id) }
                    byId[it.id] = e
                    list[#list + 1] = e
                end
                e.value = e.value + it.value
            end
        end
        for _, e in ipairs(list) do
            local best = s.item
            if e.quality and (not best or e.quality > best.quality or (e.quality == best.quality and e.value > best.value)) then
                s.item = e
            end
        end
    end

    if IF.Damage then
        local sec, dmg, count, longest = 0, 0, 0, nil
        local daySec, dayDmg = {}, {}
        for _, f in ipairs(IF.Damage.Fights()) do
            if f.time >= days[1].t and f.time < stop then
                local i = n
                while days[i].t > f.time do i = i - 1 end
                daySec[i], dayDmg[i] = (daySec[i] or 0) + f.s, (dayDmg[i] or 0) + f.d
                sec, dmg, count = sec + f.s, dmg + f.d, count + 1
                longest = math.max(longest or 0, f.s)
            end
        end
        for i = 1, n do
            if daySec[i] and daySec[i] > 0 then days[i].damage = dayDmg[i] / daySec[i] end
        end
        if sec > 0 then s.damage = dmg / sec end
        s.fights, s.longest = count, longest
    end

    if IF.Diary then
        for _, day in ipairs(days) do
            for _, e in ipairs(IF.Diary.Day(date("%Y-%m-%d", day.t))) do
                if e.k == "quest" then
                    day.quests = (day.quests or 0) + 1
                elseif e.k == "death" then
                    day.deaths = (day.deaths or 0) + 1
                elseif e.k == "level" then
                    day.level = tonumber(e.a)
                    s.levelTo = day.level
                end
            end
            if day.quests then s.quests = (s.quests or 0) + day.quests end
            if day.deaths then s.deaths = (s.deaths or 0) + day.deaths end
        end
        s.levelFrom = LevelBefore(first)
        s.levelTo = s.levelTo or s.levelFrom
    end
    return days, s
end

-- The day with the highest value of a field, nil when no day has one
local function Best(days, field)
    local best
    for i, day in ipairs(days) do
        if day[field] and (not best or day[field] > days[best][field]) then best = i end
    end
    return best
end

-- The week of t, with the week before as `prev`. `now` decides whether the week is
-- running: then the week before is compared on the same weekdays, else as a whole.
function Wk.Numbers(t, all, now)
    now = now or time()
    local first = Midnight(t, Back(t))
    local running = first <= now and now < Midnight(first, -7)
    local n = running and Back(now) + 1 or 7
    local days, week = Collect(first, 7, all)
    week.start, week.days, week.running = first, days, running
    week.bestDay = Best(days, IF.Loot and "loot" or "earned")

    local before = Midnight(first, 7)
    local _, prev = Collect(before, n, all)
    local oldest = IF.Diary and IF.Diary.Days()
    oldest = oldest and oldest[#oldest]
    local lootOldest = IF.Loot and IF.Loot.Oldest(all)
    local function Drop(reaches, fields)
        if not reaches then
            for _, k in ipairs(fields) do prev[k] = nil end
        end
    end
    Drop(IF.Finances and FinanceReaches(before, all), { "earned", "spent", "net" })
    Drop(lootOldest and lootOldest <= date("%Y-%m-%d", before), { "loot", "item" })
    Drop(IF.Damage and before >= Midnight(now, DAMAGE_KEEP) and DamageReaches(before), { "damage", "fights", "longest" })
    Drop(oldest and oldest <= date("%Y-%m-%d", before), { "quests", "deaths", "levelFrom", "levelTo" })
    week.prev = prev
    return week
end
