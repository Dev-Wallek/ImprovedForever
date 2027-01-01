-- Game data every module may read, and the only reader of NpcData.lua:
-- drops, vendors, quests, names, zones and rares from QuestieDB (the Questie
-- team's data addon, read through its LibQuestieDB API); without it those
-- are left out. Creatures' portraits and the trainers come from NpcData.lua
-- (cMaNGOS's, made by tools/make_npc_data.py). Recipes from
-- RecipeData.lua (made by tools/make_library.py from the game's own tables)
-- and from the recipes seen whenever a profession window opens (the Wiki's
-- LB.Learn).
-- The Wiki shows it as pages; the item verdict (ItemValue.lua) asks it
-- what an item is for. Every read guarded (its Forever data is new).
local _, IF = ...

local GD = {}
IF.GameData = GD

-- Gathering casts (Herb Gathering, Mining, Skinning, every rank): their spell IDs, and the
-- profession's skill line
GD.GATHER_SPELLS = {
    [2366] = 182, [2368] = 182, [3570] = 182, [11993] = 182,    -- Herb Gathering
    [2575] = 186, [2576] = 186, [3564] = 186, [10248] = 186,    -- Mining
    [8613] = 393, [8617] = 393, [8618] = 393, [10768] = 393,    -- Skinning
}

---------------------------------------------------------------------------
-- QuestieDB (LibQuestieDB), looked for once needed
---------------------------------------------------------------------------
-- The installed library: through GetLibQuestieDB (QuestieDB 1.1), else
-- through the global of 1.0
local function Library()
    local get = _G.GetLibQuestieDB
    if get then
        local ok, lib = pcall(get, 6, "ImprovedForever")
        return ok and lib or nil
    end
    local lib = _G.LibQuestieDB
    if lib and lib.RequireContract then
        local ok, pass = pcall(lib.RequireContract, 1)
        if ok and pass then return lib end
    end
end

local qdb                      -- the library; false: none that fits
function GD.Q()
    if qdb == nil then qdb = Library() or false end
    return qdb or nil
end

-- QuestieDB gives 0 for a number and "" for a string an entity lacks:
-- both read as nil here
local function Blank(v)
    if v == 0 or v == "" then return nil end
    return v
end

function GD.Field(entity, id, key)
    local ok, v = pcall(entity.Get, id, key)
    return ok and Blank(v) or nil
end

function GD.Fields(entity, id, keys)
    local ok, v = pcall(entity.GetAll, id, keys)
    if not ok or not v then return nil end
    local out = {}
    for i, key in ipairs(keys) do out[key] = Blank(v[i]) end
    return out
end

-- fn(id, fields) for every "Item", "Npc", "Object" or "Quest", the lowest
-- id first; nothing without data
function GD.Each(kind, keys, fn)
    local Q = GD.Q()
    local entity = Q and Q[kind]
    local ok, ids = pcall(entity and entity.GetAllIds)
    if not (ok and ids) then return end
    for _, id in ipairs(ids) do
        local f = GD.Fields(entity, id, keys)
        if f then fn(id, f) end
    end
end

-- The links the items and NPCs lack in QuestieDB, from one pass over the
-- quests, built once: item -> quests that need it (objectives, source
-- items), NPC -> quests it starts, NPC -> quests it ends; each quest once
local links
local function Links()
    if links then return links end
    links = { item = {}, starts = {}, ends = {} }
    local function add(map, key, questID)
        if not key then return end
        local list = map[key]
        if not list then
            list = {}
            map[key] = list
        end
        if list[#list] ~= questID then list[#list + 1] = questID end
    end
    local function each(list, map, questID)
        for _, key in ipairs(type(list) == "table" and list or {}) do add(map, key, questID) end
    end
    GD.Each("Quest", { "objectives", "requiredSourceItems", "sourceItemId", "startedBy", "finishedBy" },
        function(id, q)
            -- (objectives[3]: { { itemID, text } })
            for _, o in ipairs(type(q.objectives) == "table" and q.objectives[3] or {}) do
                add(links.item, type(o) == "table" and o[1], id)
            end
            each(q.requiredSourceItems, links.item, id)
            add(links.item, q.sourceItemId, id)            each(q.startedBy and q.startedBy[1], links.starts, id)
            each(q.finishedBy and q.finishedBy[1], links.ends, id)
        end)
    return links
end

-- The quests of lists, each once
local function Union(...)
    local seen, all = {}, {}
    for _, list in ipairs({ ... }) do
        for _, q in ipairs(list) do
            if not seen[q] then
                seen[q] = true
                all[#all + 1] = q
            end
        end
    end
    return #all > 0 and all or nil
end

-- An item's quests: the one it starts, the ones it's needed for
-- (objectives, source items, QuestieDB's relatedQuests) -> startQuest,
-- { questID } or nil
function GD.ItemQuests(itemID)
    local Q = GD.Q()
    if not Q then return nil end
    return GD.Field(Q.Item, itemID, "startQuest"),
        Union(GD.Field(Q.Item, itemID, "relatedQuests") or {}, Links().item[itemID] or {})
end

-- Sold by a vendor somewhere
function GD.SoldByVendor(itemID)
    local Q = GD.Q()
    local vendors = Q and GD.Field(Q.Item, itemID, "vendors")
    return vendors ~= nil and #vendors > 0
end

local function QuestField(questID, key)
    local Q = GD.Q()
    return Q and GD.Field(Q.Quest, questID, key)
end

function GD.QuestName(questID)
    return QuestField(questID, "name")
end

local function FirstCreature(questID, key)
    local by = QuestField(questID, key)
    local creatures = type(by) == "table" and by[1]
    return type(creatures) == "table" and creatures[1] or nil
end

-- The NPC that gives the quest (the first creature in startedBy), nil when an object or item does
function GD.QuestGiverNpc(questID)
    return FirstCreature(questID, "startedBy")
end

-- The NPC the quest is handed in to, likewise
function GD.QuestFinisherNpc(questID)
    return FirstCreature(questID, "finishedBy")
end

-- A quest in the log whose objectives are all done (ready to hand in), or that has none
local function Ready(questID)
    local log = C_QuestLog
    if log.IsComplete(questID) or (log.ReadyForTurnIn and log.ReadyForTurnIn(questID)) then return true end
    local index = log.GetLogIndexForQuestID(questID)
    return index ~= nil and GetNumQuestLeaderBoards(index) == 0
end

-- The quests in the log that can be handed in: { { id, title } }
function GD.ReadyQuests()
    local log, list = C_QuestLog, {}
    for i = 1, log and log.GetNumQuestLogEntries() or 0 do
        local info = log.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and Ready(id) then
            list[#list + 1] = { id = id, title = info.title or "?" }
        end
    end
    return list
end

-- The quest's objective lines as the data has them ({ "Kill 10 Kobolds" }), nil when none
function GD.QuestObjectivesText(questID)
    local v = QuestField(questID, "objectivesText")
    if type(v) ~= "table" then return nil end
    -- (QuestieDB keeps the empty line between two paragraphs)
    local lines = {}
    for _, line in ipairs(v) do
        if line:find("%S") then lines[#lines + 1] = line end
    end
    return #lines > 0 and lines or nil
end

-- QuestieDB's race masks (its Enum.raceMaskById when installed): one bit a
-- race, the Skyborne past 32 bits (no 32-bit bit ops: plain arithmetic)
local RACE_MASK = { [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128,
    [9] = 256, [10] = 512, [11] = 1024, [22] = 2097152, [95] = 4294967296, [96] = 8589934592 }

local function HasBit(mask, bit)
    return mask and bit and math.floor(mask / bit) % 2 == 1 or false
end

local function RaceMask()
    local race = select(3, UnitRace("player"))
    local lib = GD.Q()
    local masks = lib and lib.Enum and lib.Enum.raceMaskById
    return (masks and race and masks[race]) or RACE_MASK[race or 0]
end

local function Completed(questID)
    local log = C_QuestLog
    return log and log.IsQuestFlaggedCompleted and log.IsQuestFlaggedCompleted(questID) or false
end
GD.Completed = Completed

-- A quest the character could still do: not done, its race and class,
-- and no quest it shuts out done already (one of a choice of two)
function GD.QuestOpen(questID)
    if Completed(questID) then return false end
    local races = QuestField(questID, "requiredRaces")
    local mine = RaceMask()
    if races and races > 0 and mine and not HasBit(races, mine) then return false end
    local classes = QuestField(questID, "requiredClasses")
    local class = select(3, UnitClass("player"))
    if classes and classes > 0 and class and not HasBit(classes, 2 ^ (class - 1)) then return false end
    for _, other in ipairs(QuestField(questID, "exclusiveTo") or {}) do
        if Completed(other) then return false end
    end
    -- (a quest QuestieDB doesn't know: unknown, not open)
    return QuestField(questID, "name") ~= nil
end

local function InLog(questID)
    local log = C_QuestLog
    if log and log.GetLogIndexForQuestID then return log.GetLogIndexForQuestID(questID) ~= nil end
    return log and log.IsOnQuest and log.IsOnQuest(questID) or false
end

local function OneDone(list)
    for _, id in ipairs(list) do
        if Completed(id) then return true end
    end
    return false
end

local function AllDone(list)
    for _, id in ipairs(list) do
        if not Completed(id) then return false end
    end
    return true
end

-- The skill of a requiredSkill { profession, value } is reached
local function SkillFits(skill)
    return (GD.PlayerSkills()[skill[1]] or 0) >= math.max(skill[2] or 0, 1)
end

-- A later quest (the next in the chain, the one a breadcrumb leads to) is taken or done:
-- the NPC offers this one no more
local function Overtaken(questID)
    for _, key in ipairs({ "nextQuestInChain", "breadcrumbForQuestId" }) do
        local later = QuestField(questID, key)
        if later and (InLog(later) or Completed(later)) then return true end
    end
    return false
end

-- A faction's standing, nil when the game does not say
local function Standing(faction)
    local rep = C_Reputation
    local ok, data = pcall(rep and rep.GetFactionDataByID, faction)
    return ok and data and data.currentStanding or nil
end

-- Quests that are never listed as available (one in the log stays): repeatable,
-- daily, weekly and monthly, and those of the holiday and event sorts
local REPEAT_FLAGS = { 4096, 32768, 65536 }
local HOLIDAY_SORTS = { [-21] = true, [-22] = true, [-41] = true, [-364] = true, [-365] = true, [-366] = true,
    [-368] = true, [-369] = true, [-370] = true, [-374] = true, [-375] = true, [-376] = true, [-378] = true,
    [-402] = true, [-404] = true }

local function Repeats(questID)
    if HasBit(QuestField(questID, "specialFlags") or 0, 1) then return true end
    local flags = QuestField(questID, "questFlags") or 0
    for _, bit in ipairs(REPEAT_FLAGS) do
        if HasBit(flags, bit) then return true end
    end
    return HOLIDAY_SORTS[QuestField(questID, "zoneOrSort")] or false
end

-- A quest the character can take now: open, not in the log, not repeatable,
-- its level and its requirements reached and the quests before it done
-- (QuestieDB keeps a group apart from a single: all of the group, one of the single)
local function Available(questID)
    if InLog(questID) or not GD.QuestOpen(questID) or Repeats(questID) or Overtaken(questID) then return false end
    local level = QuestField(questID, "requiredLevel")
    if level and level > (UnitLevel("player") or 0) then return false end
    local maxLevel = QuestField(questID, "requiredMaxLevel")
    if maxLevel and maxLevel < (UnitLevel("player") or 0) then return false end
    local skill = QuestField(questID, "requiredSkill")
    if type(skill) == "table" and not SkillFits(skill) then return false end
    local minRep = QuestField(questID, "requiredMinRep")
    if type(minRep) == "table" then
        local s = Standing(minRep[1])
        if not s or s < (minRep[2] or 0) then return false end
    end
    local maxRep = QuestField(questID, "requiredMaxRep")
    if type(maxRep) == "table" then
        local s = Standing(maxRep[1])
        if not s or s > (maxRep[2] or 0) then return false end
    end
    local single = QuestField(questID, "preQuestSingle")
    if type(single) == "table" and #single > 0 and not OneDone(single) then return false end
    local group = QuestField(questID, "preQuestGroup")
    if type(group) == "table" and not AllDone(group) then return false end
    return true
end

-- A quest left out: grey for the character's level (the trivial colour); a level
-- unknown or not above 0 is never grey
local function Grey(level)
    if not (level and level > 0 and GetQuestDifficultyColor and QuestDifficultyColors) then return false end
    return GetQuestDifficultyColor(level) == QuestDifficultyColors.trivial
end

-- A quest's experience from QuestieDB's QuestXP, nil when it has none (0 is none)
local function Experience(questID)
    local Q = GD.Q()
    local ok, xp = pcall(function() return Q.Support.Get("QuestXP").db[questID][2] end)
    return ok and xp and xp > 0 and xp or nil
end

-- A group quest: the game suggests a group of more than one, or tags it elite or group
local function GroupQuest(questID)
    local log = C_QuestLog
    local ok, size = pcall(log.GetSuggestedGroupSize, questID)
    if ok and (size or 0) > 1 then return true end
    local tagged, tag = pcall(log.GetQuestTagInfo, questID)
    return tagged and type(tag) == "table" and (tag.isElite or tag.tagID == 1) or false
end

-- The zone's dungeons and their alternative areas (ZoneDB's dungeons: entry[2] lists the alternatives), as a set
local dungeonAreas
local function DungeonAreas()
    if dungeonAreas then return dungeonAreas end
    dungeonAreas = {}
    for area, entry in pairs(GD.ZoneTable("dungeons")) do
        dungeonAreas[area] = true
        for _, alt in ipairs(type(entry) == "table" and type(entry[2]) == "table" and entry[2] or {}) do
            dungeonAreas[alt] = true
        end
    end
    return dungeonAreas
end

-- The spots (map percent) an NPC or object has in the zone, added to out
local function SpawnSpots(Q, kind, id, area, out)
    local e = GD.Fields(Q[kind], id, { "spawns" })
    for _, pt in ipairs(e and e.spawns and e.spawns[area] or {}) do
        if pt[1] and pt[1] >= 0 then out[#out + 1] = { x = pt[1], y = pt[2] } end
    end
end

-- The ids of a list of entries: an entry is an id, or { id, text }
local function Ids(list)
    local ids = {}
    for _, e in ipairs(type(list) == "table" and list or {}) do
        ids[#ids + 1] = type(e) == "table" and e[1] or e
    end
    return ids
end

-- Whether the n-th objective of one of the game's types (QuestieDB's order) is finished in the log
local function Finished(questID, kind, n)
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, questID)
    local count = 0
    for _, objective in ipairs(ok and list or {}) do
        if objective.type == kind then
            count = count + 1
            if count == n then return objective.finished == true end
        end
    end
    return false
end

-- The spots of a quest's starters or finishers: lists[1] the NPCs, lists[2] the objects
local function ListSpots(Q, lists, area)
    local spots = {}
    for i, kind in ipairs({ "Npc", "Object" }) do
        for _, id in ipairs(Ids(type(lists) == "table" and lists[i] or nil)) do SpawnSpots(Q, kind, id, area, spots) end
    end
    return spots
end

-- Where a quest is in the zone, as its steps in order, each { kind, spots }: its pick-up
-- (available), or its open objectives (the NPCs to kill, the objects, what drops the items,
-- the place to reach) and its turn-in (ready, or in the log with an objective here).
-- Steps without a spot in the zone are left out
local function QuestSteps(Q, questID, q, state, area)
    local steps = {}
    local function add(kind, spots)
        if #spots > 0 then steps[#steps + 1] = { kind = kind, spots = spots } end
    end
    if state == "available" then
        add("pick", ListSpots(Q, q.startedBy, area))
    elseif state == "ready" then
        add("turnin", ListSpots(Q, q.finishedBy, area))
    else
        local objectives = type(q.objectives) == "table" and q.objectives or {}
        -- (an open objective without a place here keeps the turn-in out)
        local unplaced = false
        local function open(kind, n, npcs, objects, spots)
            if Finished(questID, kind, n) then return end
            spots = spots or ListSpots(Q, { npcs, objects }, area)
            if #spots > 0 then add("objective", spots) else unplaced = true end
        end
        local npcs = Ids(objectives[1])
        for n, id in ipairs(npcs) do open("monster", n, { id }) end
        for n, id in ipairs(Ids(objectives[2])) do open("object", n, nil, { id }) end
        for n, id in ipairs(Ids(objectives[3])) do
            local from = GD.Fields(Q.Item, id, { "npcDrops", "objectDrops" }) or {}
            open("item", n, from.npcDrops, from.objectDrops)
        end
        -- (a kill credit: { the NPCs that count, ... }; the game lists it after the NPCs)
        for n, ids in ipairs(Ids(objectives[5])) do open("monster", #npcs + n, ids) end
        -- (a place to reach: { text, { [area] = spots } })
        local places = type(q.triggerEnd) == "table" and q.triggerEnd[2]
        if places then
            local spots = {}
            for _, pt in ipairs(places[area] or {}) do spots[#spots + 1] = { x = pt[1], y = pt[2] } end
            open("event", 1, nil, nil, spots)
        end
        -- (the turn-in only with an objective in the zone, and after all open ones)
        if #steps > 0 and not unplaced then add("turnin", ListSpots(Q, q.finishedBy, area)) end
    end
    return steps
end

local QUEST_KEYS = { "name", "questLevel", "zoneOrSort", "startedBy", "finishedBy", "objectives", "triggerEnd" }

-- The quests with a place in a zone (its area ID), by what the character can do with
-- them: { normal, group, dungeon } lists of { id, name, state ("log", "ready" or
-- "available"), level, xp (nil when unknown), steps (QuestSteps), spots = { { x, y } } (all
-- of the steps' spots); nil without QuestieDB
function GD.ZoneQuests(area)
    local Q = GD.Q()
    if not (Q and area) then return nil end
    local out = { normal = {}, group = {}, dungeon = {} }
    GD.Each("Quest", QUEST_KEYS, function(id, q)
        if not q.name or Grey(q.questLevel) then return end
        local state = "available"
        if InLog(id) then state = Ready(id) and "ready" or "log" end
        local steps = QuestSteps(Q, id, q, state, area)
        if #steps == 0 or (state == "available" and not Available(id)) then return end
        local spots = {}
        for _, step in ipairs(steps) do
            for _, spot in ipairs(step.spots) do spots[#spots + 1] = spot end
        end
        local list = out.normal
        if DungeonAreas()[q.zoneOrSort] then list = out.dungeon
        elseif GroupQuest(id) then list = out.group end
        list[#list + 1] = { id = id, name = q.name, state = state, level = q.questLevel,
            xp = Experience(id), steps = steps, spots = spots }
    end)
    return out
end

---------------------------------------------------------------------------
-- The round: stations from the player's place on, each a place or places
-- STATION_YARDS apart, in world yards
---------------------------------------------------------------------------
local STATION_YARDS, ROUND_STATIONS, SIMILAR_WAY = 50, 10, 1.25

-- A point of the zone's map (fractions) in world yards and its continent, nil when the game has none
local function Yards(map, x, y)
    local continent, pos = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y))
    if not pos then return nil end
    local wx, wy = pos:GetXY()
    return { x = wx, y = wy, continent = continent }
end

-- The player's place in world yards, nil when the game gives none
local function PlayerYards()
    local map = C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    return Yards(map, x, y)
end

local function Apart(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- The place of a step nearest to a point, and how far it is
local function Nearest(places, from)
    local best, bestD = nil, math.huge
    for _, p in ipairs(places) do
        local d = Apart(p, from)
        if d < bestD then best, bestD = p, d end
    end
    return best, bestD
end

-- The round's steps of the normal quests: { quest, name, state, level, xp, kind, places } in
-- world yards, each place with its spot (map percent) too; a step without a place left out
local function RoundSteps(normal, map, area)
    local steps = {}
    for _, q in ipairs(normal) do
        for _, step in ipairs(q.steps) do
            local places = {}
            for _, spot in ipairs(step.spots) do
                local place = Yards(map, spot.x / 100, spot.y / 100)
                if place then
                    place.spot = { area = area, x = spot.x, y = spot.y }
                    places[#places + 1] = place
                end
            end
            if #places > 0 then
                steps[#steps + 1] = { quest = q.id, name = q.name, state = q.state, level = q.level,
                    xp = q.xp, kind = step.kind, places = places }
            end
        end
    end
    return steps
end

-- The steps a station at center takes, and its experience (each quest once): the steps
-- with a place STATION_YARDS from it, a turn-in only when its quest's objectives are done
-- or in the station too. open: the objectives of each quest not done yet
local function Station(steps, center, open)
    local members, inStation, seen, xp = {}, {}, {}, 0
    for _, s in ipairs(steps) do
        if not s.done and s.kind ~= "turnin" and Apart(s.best, center) <= STATION_YARDS then
            members[#members + 1] = s
            if s.kind == "objective" then inStation[s.quest] = (inStation[s.quest] or 0) + 1 end
        end
    end
    for _, s in ipairs(steps) do
        if not s.done and s.kind == "turnin" and Apart(s.best, center) <= STATION_YARDS
                and (open[s.quest] == 0 or inStation[s.quest] == open[s.quest]) then
            members[#members + 1] = s
        end
    end
    for _, s in ipairs(members) do
        if not seen[s.quest] then
            seen[s.quest] = true
            xp = xp + (s.xp or 0)
        end
    end
    return members, xp
end

-- The round from the player's place: the next station is, among those that may come
-- next (a pick-up or objective, or a turn-in whose objectives are all placed), one of
-- the stations up to SIMILAR_WAY farther than the nearest one; the most experience,
-- at equal experience the nearer. Nil without QuestieDB, the zone's map or the player's place.
-- The zone's group and dungeon quests and the count of its normal ones come with the stations.
-- The name of the area the game gives for a spot (map percent), nil when it gives none
local function AreaName(spot, map)
    local ids = C_MapExplorationInfo.GetExploredAreaIDsAtPosition(map, CreateVector2D(spot.x / 100, spot.y / 100))
    local id = type(ids) == "table" and ids[1]
    return id and C_Map.GetAreaInfo(id) or nil
end

function GD.ZoneRound(area)
    local zone = GD.ZoneQuests(area)
    local map = GD.ZoneTable("areaIdToUiMapId")[area]
    local at = PlayerYards()
    if not (zone and at and type(map) == "number" and map ~= 0) then return nil end
    local steps = RoundSteps(zone.normal, map, area)
    local open = {}
    for _, s in ipairs(steps) do
        open[s.quest] = open[s.quest] or 0
        if s.kind == "objective" then open[s.quest] = open[s.quest] + 1 end
    end
    local stations = { group = zone.group, dungeon = zone.dungeon, count = #zone.normal }
    while #stations < ROUND_STATIONS do
        local nearest = math.huge
        for _, s in ipairs(steps) do
            if not s.done then
                s.best, s.d = Nearest(s.places, at)
                if (s.kind ~= "turnin" or open[s.quest] == 0) and s.d < nearest then nearest = s.d end
            end
        end
        if nearest == math.huge then break end
        local chosen
        for _, s in ipairs(steps) do
            if not s.done and (s.kind ~= "turnin" or open[s.quest] == 0) and s.d <= nearest * SIMILAR_WAY then
                local members, xp = Station(steps, s.best, open)
                if not chosen or xp > chosen.xp or (xp == chosen.xp and s.d < chosen.d) then
                    chosen = { center = s.best, members = members, xp = xp, d = s.d }
                end
            end
        end
        local station = { x = chosen.center.x, y = chosen.center.y, spot = chosen.center.spot, xp = chosen.xp, steps = {} }
        for _, s in ipairs(chosen.members) do
            s.done = true
            if s.kind == "objective" then open[s.quest] = open[s.quest] - 1 end
            station.steps[#station.steps + 1] = { quest = s.quest, name = s.name, kind = s.kind,
                state = s.state, level = s.level, xp = s.xp }
        end
        station.name = AreaName(station.spot, map) or station.steps[1].name
        stations[#stations + 1] = station
        at = chosen.center
    end
    return stations
end

---------------------------------------------------------------------------
-- The next zone: the nearest one on the player's continent with enough quests
---------------------------------------------------------------------------
local NEXT_ZONE_QUESTS = 5

-- The spots (area, map percent) where a quest's starters spawn, added to out
local function StarterSpots(Q, q, out)
    for i, kind in ipairs({ "Npc", "Object" }) do
        for _, id in ipairs(Ids(type(q.startedBy) == "table" and q.startedBy[i] or nil)) do
            local e = GD.Fields(Q[kind], id, { "spawns" })
            for area, pts in pairs(e and e.spawns or {}) do
                for _, pt in ipairs(pts) do
                    if pt[1] and pt[1] >= 0 then out[#out + 1] = { area = area, x = pt[1], y = pt[2] } end
                end
            end
        end
    end
    return out
end

-- The nearest zone of the player's continent, other than the player's, with at least
-- NEXT_ZONE_QUESTS normal quests the character can take now (counted by their starters'
-- spawns; dungeon areas and zones without a world map left out): { area, count, spot }
-- with the spot of its closest starter, nil when there is none
function GD.NextZone(area)
    local Q, at = GD.Q(), PlayerYards()
    if not (Q and at) then return nil end
    local maps, zones = GD.ZoneTable("areaIdToUiMapId"), {}
    GD.Each("Quest", QUEST_KEYS, function(id, q)
        if not q.name or Grey(q.questLevel) then return end
        if DungeonAreas()[q.zoneOrSort] or GroupQuest(id) or not Available(id) then return end
        local counted = {}
        for _, s in ipairs(StarterSpots(Q, q, {})) do
            local map = s.area ~= area and not DungeonAreas()[s.area] and maps[s.area]
            local place = type(map) == "number" and map ~= 0 and Yards(map, s.x / 100, s.y / 100)
            if place and place.continent == at.continent then
                local z = zones[s.area] or { area = s.area, count = 0, d = math.huge }
                zones[s.area] = z
                if not counted[s.area] then
                    counted[s.area] = true
                    z.count = z.count + 1
                end
                local d = Apart(place, at)
                if d < z.d then z.d, z.spot = d, { area = s.area, x = s.x, y = s.y } end
            end
        end
    end)
    local best
    for _, z in pairs(zones) do
        if z.count >= NEXT_ZONE_QUESTS and (not best or z.d < best.d) then best = z end
    end
    return best and { area = best.area, count = best.count, spot = best.spot } or nil
end

-- An NPC's ID by its name (a quest's objective gives only names): the first
-- of that name with a look (the portraits), else the first
function GD.NpcByName(name)
    local Q = GD.Q()
    local ok, ids = pcall(Q and Q.Npc.IdsByName, name)
    if not (ok and ids) then return nil end
    for _, id in ipairs(ids) do
        if GD.Display(id) then return id end
    end
    return ids[1]
end

-- A quest's items (the ones it needs: the items' related quests and the
-- links from the quests' objectives), indexed once first asked ->
-- { itemID } or nil
local questItems
function GD.QuestItems(questID)
    if not questItems then
        questItems = {}
        local done = {}
        local function add(itemID, related)
            done[itemID] = true
            for _, id in ipairs(Union(related or {}, Links().item[itemID] or {}) or {}) do
                questItems[id] = questItems[id] or {}
                table.insert(questItems[id], itemID)
            end
        end
        GD.Each("Item", { "relatedQuests" }, function(itemID, f) add(itemID, f.relatedQuests) end)
        for itemID in pairs(Links().item) do
            if not done[itemID] then add(itemID) end
        end
    end
    return questItems[questID]
end

-- The quests the NPCs of that name have in map ("starts" or "ends" of
-- Links), those that pass test, each once
local function NpcQuestsBy(name, map, test)
    local Q = GD.Q()
    local ok, npcs = pcall(Q and Q.Npc.IdsByName, name)
    local ids, seen = {}, {}
    for _, npc in ipairs(ok and npcs or {}) do
        for _, id in ipairs(Links()[map][npc] or {}) do
            if not seen[id] and test(id) then
                seen[id] = true
                ids[#ids + 1] = id
            end
        end
    end
    return ids
end

-- "end": an NPC a quest in the log is handed in to; "start": one with a
-- quest the character can take; nil: neither (or an NPC not known). And
-- those quests' IDs
function GD.QuestNpc(name)
    local ids = NpcQuestsBy(name, "ends", InLog)
    if #ids > 0 then return "end", ids end
    ids = NpcQuestsBy(name, "starts", Available)
    if #ids > 0 then return "start", ids end
    return nil
end

---------------------------------------------------------------------------
-- Zones, English names, portraits and trainers
---------------------------------------------------------------------------
-- One of the library's zone tables ("areaIdToUiMapId") with its override
-- on top; the library keeps them as Lua source strings
function GD.ZoneTable(name)
    local out = {}
    local Q = GD.Q()
    local ok, zdb = pcall(function() return Q and Q.Support.Get("ZoneDB") end)
    if not (ok and zdb and zdb.private) then return out end
    for _, key in ipairs({ name, name .. "Override" }) do
        local src = zdb.private[key]
        local loaded, t = pcall(function()
            if type(src) == "string" then return assert(loadstring(src))() end
            return src
        end)
        for k, v in pairs(loaded and type(t) == "table" and t or {}) do out[k] = v end
    end
    return out
end

-- An entity's name as the data has it in English (the shown one follows
-- the client's language)
function GD.EnglishName(entity, id)
    if entity.GetRaw then
        local ok, v = pcall(entity.GetRaw, id, "name")
        if ok and v and v ~= "" then return v end
    end
    return GD.Field(entity, id, "name")
end

-- A creature's display id for its portrait (NpcData.lua's, cMaNGOS's)
function GD.Display(npcID)
    return IF.NpcData.displays[npcID]
end

-- The NPCs that teach a recipe (a list of IDs), and true when the recipe
-- comes with its profession (skill: any of the profession's trainers)
function GD.Trainers(spell, skill)
    local data = IF.NpcData
    local set = data.trainers[spell]
    local starter = set == nil and data.starters[spell] ~= nil
    if starter then set = skill and data.professionTrainers[skill] end
    local ids = {}
    for id in (set and data.trainerSets[set] or ""):gmatch("%d+") do ids[#ids + 1] = tonumber(id) end
    return ids, starter
end

-- The spells (recipes) an NPC teaches, or nil: the ones it teaches itself and
-- the ones that come with its profession (starters)
local taught
function GD.TaughtBy(npcID)
    local data, recipes = IF.NpcData, IF.RecipeData and IF.RecipeData.recipes
    if not recipes then return nil end
    if not taught then
        taught = {}
        local inSet = {}
        for set, list in ipairs(data.trainerSets) do
            inSet[set] = {}
            for id in list:gmatch("%d+") do inSet[set][#inSet[set] + 1] = tonumber(id) end
        end
        local function add(set, spell)
            for _, npc in ipairs(inSet[set] or {}) do
                taught[npc] = taught[npc] or {}
                table.insert(taught[npc], spell)
            end
        end
        for spell, set in pairs(data.trainers) do add(set, spell) end
        for spell, row in pairs(recipes) do
            if data.starters[spell] and data.professionTrainers[row[1]] then
                add(data.professionTrainers[row[1]], spell)
            end
        end
    end
    return taught[npcID]
end

-- The skill rank and the level a trainer asks for a recipe; nil: not known
function GD.TrainerAsks(spell)
    local data = IF.NpcData
    return data.trainerSkill[spell], data.trainerLevel[spell]
end

-- The skill a recipe is learnt at: its trainer's, else its recipe item's; nil: not known
function GD.LearnRank(spell)
    local rank = GD.TrainerAsks(spell)
    local row = GD.Recipes().rows[spell]
    if not rank and row and (row[4] or 0) > 0 then rank = IF.RecipeData.learnRank[row[4]] end
    return rank
end

---------------------------------------------------------------------------
-- Recipes: the bundled index (RecipeData.lua), the ones seen in game on
-- top (IF.db.recipesSeen); a row: { skillLine, makesItemID, makesCount,
-- taughtByItemID, reagent, count, ... }
---------------------------------------------------------------------------
-- A profession's own skill line (RecipeData.lua's: Cooking 185...) for
-- one the game reports: Forever's are its own (Cooking 2939, Mining 2946),
-- with the profession as their parent, else named after it
local SKILL_ALIASES = { [2939] = 185, [2946] = 186 }
local baseSkill = {}
local function Known(skill)
    return skill and IF.RecipeData and IF.RecipeData.skills[skill] ~= nil
end

function GD.BaseSkill(skill, parent)
    if Known(skill) or not skill then return skill end
    if Known(parent) then return parent end
    if baseSkill[skill] == nil then
        local found = SKILL_ALIASES[skill]
        local ui = C_TradeSkillUI
        local ok, info = pcall(ui and ui.GetProfessionInfoBySkillLineID, skill)
        if not found and ok and info then
            if Known(info.parentProfessionID) then found = info.parentProfessionID end
            local name = info.parentProfessionName or info.professionName
            for id, english in pairs(not found and name and IF.RecipeData.skills or {}) do
                if name:find(english, 1, true) then found = id end
            end
        end
        baseSkill[skill] = found or false
    end
    return baseSkill[skill] or skill
end

-- The recipes seen in the profession windows: { [spellID] = row } (kept in
-- the Wiki's settings before 0.5.0: moved over)
function GD.SeenRecipes()
    local db = IF.db
    if not db then return {} end
    if not db.recipesSeen then
        local old = db.library and db.library.recipes
        db.recipesSeen = old or {}
        if old then db.library.recipes = nil end
    end
    return db.recipesSeen
end

-- { rows, makes = { [item] = { spell } }, uses = same, teaches = { [recipe item] = spell } }
local index
function GD.Recipes()
    if index then return index end
    index = { rows = {}, makes = {}, uses = {}, teaches = {} }
    local bundled = IF.RecipeData and IF.RecipeData.recipes or {}
    for spell, row in pairs(bundled) do index.rows[spell] = row end
    for spell, row in pairs(GD.SeenRecipes()) do
        -- (what the game says wins; the profession and the recipe item as
        -- the bundle has them)
        local old = index.rows[spell]
        row[1] = old and old[1] or GD.BaseSkill(row[1])
        if old and (row[4] or 0) == 0 then row[4] = old[4] end
        index.rows[spell] = row
    end
    local function push(map, item, spell)
        local list = map[item]
        if not list then
            list = {}
            map[item] = list
        end
        list[#list + 1] = spell
    end
    for spell, row in pairs(index.rows) do
        if (row[2] or 0) > 0 then push(index.makes, row[2], spell) end
        if (row[4] or 0) > 0 then index.teaches[row[4]] = spell end
        for i = 5, #row, 2 do push(index.uses, row[i], spell) end
    end
    return index
end

---------------------------------------------------------------------------
-- Rare creatures (rank 4 rare, 2 rare elite), by the map their spawns are on:
-- [uiMapID] = { { id, name, lo, hi, elite, points = { { x, y } } } }, built once
---------------------------------------------------------------------------
local rares
function GD.Rares()
    if rares then return rares end
    rares = {}
    local Q = GD.Q()
    if not Q then return rares end
    local toUi = GD.ZoneTable("areaIdToUiMapId")
    GD.Each("Npc", { "rank" }, function(id, r)
        if r.rank ~= 2 and r.rank ~= 4 then return end
        local n = GD.Fields(Q.Npc, id, { "name", "minLevel", "maxLevel", "spawns" })
        for area, points in pairs(n and n.spawns or {}) do
            local map = toUi[area]
            -- (instances: -1, -1)
            if type(map) == "number" and map ~= 0 and points[1] and points[1][1] >= 0 then
                rares[map] = rares[map] or {}
                table.insert(rares[map], { id = id, name = n.name, lo = n.minLevel, hi = n.maxLevel or n.minLevel,
                    elite = r.rank == 2, points = points })
            end
        end
    end)
    return rares
end

-- After a recipe seen is added: the index built again when next asked
function GD.ResetRecipes()
    index = nil
end

-- The professions the character has: { [skill line, RecipeData.lua's] = rank }
local skills
function GD.PlayerSkills()
    if skills then return skills end
    skills = {}
    local names = {}
    for id, english in pairs(IF.RecipeData and IF.RecipeData.skills or {}) do names[english:lower()] = id end
    local function add(skill, rank, name)
        local base = skill and GD.BaseSkill(skill)
        if not Known(base) and name then base = names[name:lower()] end
        if Known(base) then skills[base] = math.max(skills[base] or 0, rank or 1) end
    end
    -- (the game's profession list where it has one, else the skill lines)
    if GetProfessions and GetProfessionInfo then
        for _, i in ipairs({ GetProfessions() }) do
            local ok, name, _, rank, _, _, _, line = pcall(GetProfessionInfo, i)
            if ok then add(line, rank, name) end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() or 0 do
            local ok, name, header, _, rank = pcall(GetSkillLineInfo, i)
            if ok and name and not header then add(nil, rank, name) end
        end
    end
    return skills
end

-- Every character's professions, account-wide, for the item verdict:
-- IF.db.charSkills = { ["<realm>-<name>"] = { realm, faction, name,
-- full (FullName's), skills (PlayerSkills'), seen (time()), class (token), level, tree (the
-- talent tree with most points), worn ({ [slot] = link }: slots 1 to 19),
-- weapons ({ [Enum.ItemWeaponSubclass] = true }: the types he has learned),
-- dual (he can dual wield), quests (QuestItemNeeds, as of his last logout),
-- smallestBag (the slots of his smallest bag) } };
-- one not logged in for ALT_DAYS is dropped (a character deleted)
local ALT_DAYS = 90
local LAST_WORN = INVSLOT_LAST_EQUIPPED or 19

-- The items the open quests ask for: { [lowercased objective text] = quest title }
function GD.QuestItemNeeds()
    local needs, log = {}, C_QuestLog
    if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives) then return needs end
    for i = 1, log.GetNumQuestLogEntries() or 0 do
        local info = log.GetInfo(i)
        if info and not info.isHeader and info.questID then
            for _, objective in ipairs(log.GetQuestObjectives(info.questID) or {}) do
                if objective.type == "item" and objective.text then
                    needs[objective.text:lower()] = info.title or "a quest"
                end
            end
        end
    end
    return needs
end

-- The slots of the smallest bag worn (0: a bag slot empty)
local function SmallestBag()
    local smallest
    for bag = 1, 4 do
        local size = C_Container.GetContainerNumSlots(bag) or 0
        smallest = math.min(smallest or size, size)
    end
    return smallest
end

-- A skill line the character has: rank, its most, the bonus on it (a lure's,
-- a buff's), its name, or nil (not learnt). Forever's C_SkillInfo by the line's ID,
-- else by its name among those listed (name: the game's locale, optional).
function GD.SkillLine(id, name)
    local info = C_SkillInfo
    if not info then return end
    local function Of(skill)
        if type(skill) ~= "table" or skill.isHeader or type(skill.rank) ~= "number"
            or type(skill.maxRank) ~= "number" or skill.maxRank <= 0 then
            return nil
        end
        return skill.rank, skill.maxRank, (tonumber(skill.tempPoints) or 0) + (tonumber(skill.modifier) or 0),
            skill.skillName or skill.name
    end
    if info.GetSkillLineInfoByID then
        local ok, skill = pcall(info.GetSkillLineInfoByID, id)
        local rank, max, plus, label = Of(ok and skill)
        if rank then return rank, max, plus, label end
    end
    if not (info.GetNumSkillLines and info.GetSkillLineInfo) then return end
    for i = 1, tonumber(info.GetNumSkillLines()) or 0 do
        local ok, skill = pcall(info.GetSkillLineInfo, i)
        if ok and type(skill) == "table" and (skill.skillID == id or (name and skill.name == name)) then
            local rank, max, plus, label = Of(skill)
            if rank then return rank, max, plus, label end
        end
    end
end

-- The weapon types the character has learned
local function ReadWeapons()
    local known, weapons = IsPlayerSpell or IsSpellKnown, {}
    for subclass, spell in pairs(IF.Upgrades and IF.Upgrades.WEAPON_SPELLS or {}) do
        if known and known(spell) then weapons[subclass] = true end
    end
    return weapons
end

local function ReadWorn()
    local worn = {}
    for s = 1, LAST_WORN do worn[s] = GetInventoryItemLink("player", s) end
    return worn
end

-- A character's key "<realm>-<name>" (the current one by default)
function GD.Key(realm, name)
    return (realm or GetRealmName()) .. "-" .. (name or GD.FullName("player"))
end

-- A player's first name and surname, as mail and trade name him (UnitName gives the first name only)
function GD.FullName(unit)
    return GetUnitName and GetUnitName(unit, false) or UnitName(unit)
end

-- One character's entry (realm as GetRealmName gives it, his full name), or nil
function GD.Character(realm, name)
    return IF.db and IF.db.charSkills and IF.db.charSkills[GD.Key(realm, name)]
end

-- The player's entries under "<realm>-<UnitName>" move to "<realm>-<full name>", unless that one exists
function GD.Rename()
    local realm, first, full = GetRealmName() or "", UnitName("player"), GD.FullName("player")
    if not (first and full) or full == first or not IF.db then return end
    local old, new = realm .. "-" .. first, GD.Key(realm, full)
    local skills = IF.db.charSkills
    if skills and skills[old] and not skills[new] then
        skills[new], skills[old] = skills[old], nil
    end
    local chars = IF.db.ledger and IF.db.ledger.chars
    if chars then
        local taken = false
        for _, k in ipairs(chars) do taken = taken or k == new end
        if not taken then
            for i, k in ipairs(chars) do
                if k == old then chars[i] = new end
            end
        end
    end
end

-- (level: the one an event gives, the game's may lag behind it)
function GD.RecordSkills(level)
    if type(level) ~= "number" then level = nil end
    local db = IF.db
    if not db then return end
    db.charSkills = db.charSkills or {}
    local now = time()
    for key, c in pairs(db.charSkills) do
        if now - (c.seen or 0) > ALT_DAYS * 86400 then db.charSkills[key] = nil end
    end
    local realm, name = GetRealmName(), UnitName("player")
    if not (realm and name) then return end
    local full = GD.FullName("player")
    local worn = ReadWorn()
    local key = GD.Key(realm, full)
    local old = db.charSkills[key] or {}
    db.charSkills[key] = {
        realm = realm, faction = UnitFactionGroup("player"), name = name, full = full,
        skills = GD.PlayerSkills(), seen = now,
        class = select(2, UnitClass("player")), level = level or UnitLevel("player"),
        tree = IF.Upgrades and IF.Upgrades.MainTree(), worn = worn,
        weapons = ReadWeapons(), dual = CanDualWield and CanDualWield() or false,
        quests = GD.QuestItemNeeds(), smallestBag = SmallestBag(),
        learned = old.learned, opened = old.opened,
    }
end

-- The recipes the game lists as learned in the player's own profession window
-- (kept on the character, with the professions opened); linked or guild
-- professions don't count
function GD.RecordLearned()
    local ui, me = C_TradeSkillUI, GD.Character()
    if not (me and ui and ui.GetAllRecipeIDs and IF.Recipes.WindowUp()) then return end
    if (ui.IsTradeSkillLinked and ui.IsTradeSkillLinked()) or (ui.IsTradeSkillGuild and ui.IsTradeSkillGuild()) then return end
    local ok, ids = pcall(ui.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" then return end
    me.learned, me.opened = me.learned or {}, me.opened or {}
    for _, id in ipairs(ids) do
        local got, line, _, parent = pcall(ui.GetTradeSkillLineForRecipe, id)
        local skill = got and GD.BaseSkill(line, parent)
        local gotInfo, info = pcall(ui.GetRecipeInfo, id)
        if skill then me.opened[skill] = true end
        if skill and gotInfo and info and info.learned then me.learned[id] = skill end
    end
end

-- A recipe learned with the profession window closed (an unopened profession
-- is read whole when its window opens)
function GD.NoteLearned(spell)
    local me, row = GD.Character(), GD.Recipes().rows[spell]
    if me and me.opened and row and me.opened[row[1]] then me.learned[spell] = row[1] end
end

-- A profession's recipes the character has not learned, in three groups:
-- trainer (now, from a trainer), recipe (now, from a recipe item or of
-- unknown source), later. Before its window was opened on this character:
-- { opened = false }. A row: { spell, rank (nil: unknown), source ("trainer",
-- "recipe", nil: unknown) }; each group by rank, unknown source and rank last
function GD.LearnList(skill)
    local me = GD.Character()
    if not (me and me.opened and me.opened[skill]) then return { opened = false } end
    local learned, have = me.learned or {}, GD.PlayerSkills()[skill]
    local list = { opened = true, trainer = {}, recipe = {}, later = {} }
    for spell, row in pairs(GD.Recipes().rows) do
        if row[1] == skill and not learned[spell] then
            local rank = GD.LearnRank(spell)
            local source = (#GD.Trainers(spell, skill) > 0 and "trainer") or ((row[4] or 0) > 0 and "recipe") or nil
            local group = "later"
            if rank and have and have >= rank then group = source == "trainer" and "trainer" or "recipe" end
            table.insert(list[group], { spell = spell, rank = rank, source = source })
        end
    end
    local function before(a, b)
        if (a.source == nil) ~= (b.source == nil) then return b.source == nil end
        if (a.rank == nil) ~= (b.rank == nil) then return b.rank == nil end
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.spell < b.spell
    end
    for _, group in ipairs({ "trainer", "recipe", "later" }) do table.sort(list[group], before) end
    return list
end

-- The other characters an item can be mailed to (same realm and
-- faction): { { name, skills } }
function GD.AltSkills()
    local list = {}
    local realm, faction = GetRealmName(), UnitFactionGroup("player")
    local me = GD.Key(realm, GD.FullName("player"))
    for key, c in pairs(IF.db and IF.db.charSkills or {}) do
        if c.realm == realm and c.faction == faction and key ~= me then list[#list + 1] = c end
    end
    return list
end

local skillEvents = CreateFrame("Frame")
local SKILL_EVENTS = { SKILL_LINES_CHANGED = true, TRADE_SKILL_LIST_UPDATE = true, LEARNED_SPELL_IN_TAB = true }
for event in pairs(SKILL_EVENTS) do
    pcall(skillEvents.RegisterEvent, skillEvents, event)
end
-- (his quests and bags matter to the others once he is logged out)
pcall(skillEvents.RegisterEvent, skillEvents, "PLAYER_LOGOUT")
pcall(skillEvents.RegisterEvent, skillEvents, "NEW_RECIPE_LEARNED")
-- (what an upgrade for them is measured by)
for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE" }) do
    pcall(skillEvents.RegisterEvent, skillEvents, event)
end
-- (an enchant put on a worn item: only the worn links are read again)
skillEvents:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
-- (level: of PLAYER_LEVEL_UP; NEW_RECIPE_LEARNED gives the recipe there)
skillEvents:SetScript("OnEvent", function(_, event, level)
    if event == "UNIT_INVENTORY_CHANGED" then
        local me = GD.Character(GetRealmName() or "", GD.FullName("player") or "")
        if me then me.worn = ReadWorn() end
        return
    end
    if event == "NEW_RECIPE_LEARNED" then return GD.NoteLearned(level) end
    if SKILL_EVENTS[event] then skills = nil end
    GD.RecordSkills(event == "PLAYER_LEVEL_UP" and level or nil)
    if event == "TRADE_SKILL_LIST_UPDATE" then GD.RecordLearned() end
end)
IF.OnLogin(GD.Rename)
IF.OnLogin(GD.RecordSkills)
