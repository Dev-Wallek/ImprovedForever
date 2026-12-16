-- The order of the quest cards (QuestPeek.lua), as the player's settings say
-- (IN.QuestSettings: per character). Sorts a list of quest IDs; never writes
-- the game's watch list. The cards are worked out every 0.2 s, and the zone
-- headers need a walk over the whole quest log: the ranks are kept by quest
-- ID and worked out again only after an event that can change them, with the
-- sort by distance every 2 s too. While the pad is on the cards (hold), the
-- ranks stay as they were, so the rows do not move under its cursor.
local IF = ImprovedForever
local IN = IF.Interface

local S = {}
IN.QuestSort = S

local tsort = table.sort
local strlower = string.lower
local INTERVAL = 2

S.SORTS = {
    { id = "none",          text = "Off (the game's order)" },
    { id = "zone",          text = "by Zone" },
    { id = "level",         text = "by Level" },
    { id = "levelReversed", text = "by Level (reversed)" },
    { id = "title",         text = "by Title" },
    { id = "distance",      text = "by Distance" },
}

S.COMPLETED = {
    { id = "none",   text = "Keep in place" },
    { id = "top",    text = "Completed at top" },
    { id = "bottom", text = "Completed at bottom" },
}

local ranks, dirty, stamp = {}, true, 0

-- Squared distance to the quest's POI; quests off this continent or without one sort last
local function DistanceTo(questID)
    if not C_QuestLog.GetDistanceSqToQuest then return math.huge end
    local distanceSq, onContinent = C_QuestLog.GetDistanceSqToQuest(questID)
    if distanceSq and onContinent then return distanceSq end
    return math.huge
end

-- The quest log's zone headers, by quest ID
local function ZoneHeaders()
    local headers, current = {}, nil
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                current = info.title
            elseif info.questID then
                headers[info.questID] = { zone = current, info = info }
            end
        end
    end
    return headers
end

-- What the sort needs of a quest
local function Describe(questID, headers, playerZone, money, byDistance)
    local entry = headers[questID] or {}
    local info = entry.info
    local zone = entry.zone or ""
    local title = (info and info.title) or C_QuestLog.GetTitleForQuestID(questID) or ""
    local completed = C_QuestLog.IsComplete(questID) or C_QuestLog.ReadyForTurnIn(questID)
    -- (no objectives: ready to hand in, as the game's tracker counts it)
    local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
    if not completed and logIndex and GetNumQuestLeaderBoards(logIndex) == 0
            and money >= (C_QuestLog.GetRequiredMoney(questID) or 0)
            and not (info and info.startEvent) then
        completed = true
    end
    return {
        questID = questID,
        title = strlower(title),
        level = info and (info.level or info.difficultyLevel) or 0,
        zone = zone,
        inZone = (zone == playerZone) or (info and info.isOnMap) and true or false,
        distance = byDistance and DistanceTo(questID) or math.huge,
        completed = completed and true or false,
    }
end

local function ByTitle(a, b)
    if a.title ~= b.title then return a.title < b.title end
    return a.questID < b.questID
end

local COMPARATORS = {
    zone = function(a, b, db)
        if db.currentZoneFirst and a.inZone ~= b.inZone then return a.inZone end
        if a.zone ~= b.zone then return a.zone < b.zone end
        if a.level ~= b.level then return a.level < b.level end
        return ByTitle(a, b)
    end,
    level = function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return ByTitle(a, b)
    end,
    levelReversed = function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return ByTitle(a, b)
    end,
    title = ByTitle,
    distance = function(a, b)
        if a.distance ~= b.distance then return a.distance < b.distance end
        return ByTitle(a, b)
    end,
}

local function Work(ids, db)
    local headers, playerZone, money = ZoneHeaders(), GetRealZoneText() or "", GetMoney()
    local described = {}
    for i, id in ipairs(ids) do
        local d = Describe(id, headers, playerZone, money, db.sort == "distance")
        d.order = i
        described[i] = d
    end
    local cmp = COMPARATORS[db.sort]
    -- (ties keep the watch order)
    tsort(described, function(a, b)
        if db.sortCompleted ~= "none" and a.completed ~= b.completed then
            if db.sortCompleted == "top" then return a.completed end
            return b.completed
        end
        if cmp and cmp(a, b, db) ~= cmp(b, a, db) then return cmp(a, b, db) end
        return a.order < b.order
    end)
    ranks = {}
    for i, d in ipairs(described) do ranks[d.questID] = i end
    stamp = GetTime()
    dirty = false
end

local function Stale(ids, db)
    if dirty or (db.sort == "distance" and GetTime() - stamp >= INTERVAL) then return true end
    for _, id in ipairs(ids) do
        if not ranks[id] then return true end
    end
end

-- ids sorted in place (and returned). hold: the ranks as they were, a quest without one last
function S.Sort(ids, hold)
    local db = IN.QuestSettings()
    if db.sort == "none" and db.sortCompleted == "none" then return ids end
    if not hold and Stale(ids, db) then Work(ids, db) end
    local order = {}
    for i, id in ipairs(ids) do order[id] = i end
    tsort(ids, function(a, b)
        local ra, rb = ranks[a] or math.huge, ranks[b] or math.huge
        if ra ~= rb then return ra < rb end
        return order[a] < order[b]
    end)
    return ids
end

-- The next Sort works the order out again (a setting changed)
function S.Changed() dirty = true end

local watcher = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_MONEY" }) do
    watcher:RegisterEvent(event)
end
watcher:SetScript("OnEvent", S.Changed)
