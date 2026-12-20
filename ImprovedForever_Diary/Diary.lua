-- The player's days: levels, quests handed in, zones entered, deaths and
-- loot of quality rare or better. Kept per character in
-- IF.charDB.diary = { v = 1, d = { ["YYYY-MM-DD"] = { line, ... } } } (the
-- realm's calendar day), a line one string (a table per event would cost far
-- more space): "minutes;kind;fields", the minutes since the realm's midnight:
--   level;12   quest;questID;name   zone;name   death;zone;by
--   loot;itemID;count;quality
-- (";" stripped from names). Dy.Import takes the old Journal's days
-- (IF.charDB.journal, never written) over once, up to the first day kept
-- here; diary.imported marks it done.
local IF = ImprovedForever
local Secret = IF.Secret

local Dy = {}
IF.Diary = Dy

local MAX_LINES = 200          -- one day's lines, a farming day's bound
local MIN_QUALITY = 3        -- rare

local function Store()
    local db = IF.charDB.diary or { v = 1, d = {} }
    IF.charDB.diary = db
    return db
end

-- The realm's clock: today's key and the minutes past its midnight
function Dy.Realm()
    local c = C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime and C_DateAndTime.GetCurrentCalendarTime()
    if c and (c.year or 0) > 0 then
        return format("%04d-%02d-%02d", c.year, c.month, c.monthDay), c.hour * 60 + c.minute
    end
    local h, m = GetGameTime()
    return date("%Y-%m-%d"), (h or 0) * 60 + (m or 0)
end

local function Plain(v)
    if v == nil or Secret(v) then return "" end
    return (tostring(v):gsub(";", ""))
end

local function Split(line)
    local out = {}
    for field in (line .. ";"):gmatch("([^;]*);") do out[#out + 1] = field end
    return out
end

local function Add(kind, ...)
    local key, minutes = Dy.Realm()
    local d = Store().d
    local day = d[key] or {}
    d[key] = day
    if #day >= MAX_LINES then return end
    day[#day + 1] = table.concat({ minutes, kind, ... }, ";")
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
local function Quality(id, msg)
    if C_Item and C_Item.GetItemQualityByID then
        local q = C_Item.GetItemQualityByID(id)
        if q then return q end
    end
    local get = C_Item and C_Item.GetItemInfo or GetItemInfo
    return select(3, get(id)) or tonumber(msg:match("|cnIQ(%d)"))
end

local function QuestName(id)
    local name = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if (not name or name == "") and IF.GameData and IF.GameData.Q then
        local Q = IF.GameData.Q()
        name = Q and IF.GameData.Field(Q.Quest, id, "name")
    end
    return name
end

local function Zone()
    local zone = GetRealZoneText and GetRealZoneText() or GetZoneText()
    return zone ~= "" and zone or nil
end

local function ZoneChanged()
    local zone = Zone()
    if not zone then return end
    local day = Store().d[(Dy.Realm())]
    for i = day and #day or 0, 1, -1 do
        local f = Split(day[i])
        if f[2] == "zone" then
            if f[3] == zone then return end
            break
        end
    end
    Add("zone", Plain(zone))
end

local function Looted(msg)
    if Secret(msg) or type(msg) ~= "string" then return end
    -- (found or given to the player; not what others loot nor what was made; from a letter, the mail's)
    local pushed = IF.ChatMatch(msg, IF.ChatPatterns(true, _G.LOOT_ITEM_PUSHED_SELF))
    if not (pushed or IF.ChatMatch(msg, IF.ChatPatterns(true, _G.LOOT_ITEM_SELF))) then return end
    if pushed and _G.MailFrame and MailFrame:IsShown() then return end
    local id = tonumber(msg:match("|Hitem:(%d+)"))
    if not id then return end
    local quality = Quality(id, msg)
    if (quality or 0) < MIN_QUALITY then return end
    local count = tonumber(msg:match("|rx(%d+)")) or 1
    -- (the same item again today: counted on its line)
    local day = Store().d[(Dy.Realm())]
    for i = day and #day or 0, 1, -1 do
        local f = Split(day[i])
        if f[2] == "loot" and tonumber(f[3]) == id then
            f[4] = (tonumber(f[4]) or 1) + count
            day[i] = table.concat(f, ";")
            return
        end
    end
    Add("loot", id, count, quality)
end

local HANDLERS = {
    PLAYER_LEVEL_UP = function(level)
        if not Secret(level) and tonumber(level) then Add("level", tonumber(level)) end
    end,
    QUEST_TURNED_IN = function(id)
        if not Secret(id) and type(id) == "number" then Add("quest", id, Plain(QuestName(id))) end
    end,
    ZONE_CHANGED_NEW_AREA = ZoneChanged,
    PLAYER_ENTERING_WORLD = ZoneChanged,
    -- (who killed it: not told)
    PLAYER_DEAD = function() Add("death", Plain(Zone()), "") end,
    CHAT_MSG_LOOT = Looted,
}

function Dy.Handle(event, ...)
    local fn = IF.charDB and HANDLERS[event]
    if fn then fn(...) end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...) Dy.Handle(event, ...) end)
IF.OnLogin(function()
    Dy.Import(IF.charDB.journal, (Dy.Realm()))
    for event in pairs(HANDLERS) do events:RegisterEvent(event) end
end)

---------------------------------------------------------------------------
-- The old Journal's days
---------------------------------------------------------------------------
local FROM_JOURNAL = {
    level = function(e) return { e.level } end,
    quest = function(e) return { e.id, e.name } end,
    zone = function(e) return { e.name } end,
    death = function(e) return { e.zone, e.by } end,
    loot = function(e) return { e.item, e.count or 1, e.q or Quality(e.item, "") } end,
}

-- Once per character: the journal's days up to `today` and before the first day kept here
-- become days of lines, loot below rare left out.
function Dy.Import(journal, today)
    local db = Store()
    if db.imported then return end
    db.imported = true
    if not (journal and journal.days) then return end
    local limit
    for key in pairs(db.d) do
        if not limit or key < limit then limit = key end
    end
    for key, old in pairs(journal.days) do
        if key <= today and not (limit and key >= limit) then
            local day = {}
            for _, e in ipairs(old.events or {}) do
                local read = FROM_JOURNAL[e.k]
                local f = read and read(e)
                if f and (e.k ~= "loot" or (tonumber(f[3]) or 0) >= MIN_QUALITY) then
                    for i = 1, #f do f[i] = Plain(f[i]) end
                    table.insert(f, 1, e.k)
                    table.insert(f, 1, e.rm or 0)
                    day[#day + 1] = table.concat(f, ";")
                end
            end
            if #day > 0 then db.d[key] = day end
        end
    end
end

---------------------------------------------------------------------------
-- Reading: entries { t = minutes, k = kind, a, b, c } in time order
---------------------------------------------------------------------------
local function Entries(key)
    local out = {}
    for _, line in ipairs(Store().d[key] or {}) do
        local f = Split(line)
        out[#out + 1] = { t = tonumber(f[1]) or 0, k = f[2], a = f[3], b = f[4], c = f[5] }
    end
    for i, e in ipairs(out) do e.i = i end
    table.sort(out, function(x, y)
        if x.t ~= y.t then return x.t < y.t end
        return x.i < y.i
    end)
    return out
end

-- The day's entries in time order
function Dy.Day(key) return Entries(key) end

-- The days with entries, the newest first
function Dy.Days()
    local keys = {}
    for key, day in pairs(Store().d) do
        if #day > 0 then keys[#keys + 1] = key end
    end
    table.sort(keys, function(a, b) return a > b end)
    return keys
end
