-- The Wiki's page of the rare creatures in the player's zone (the core's
-- GameData.Rares), the lowest level first: Cross on one opens its page, Square
-- shows it on the map (WikiPage.lua's lines). Opened by a wheel's slot (its
-- button, Actions.lua) or /if wiki rares; never in combat.
-- In a dungeon or raid: all its creatures instead, also for a target the game
-- keeps from addons there (WikiPage.lua's OpenTarget).
local IF = ImprovedForever

local LB = IF.Wiki

local ICON = "Interface\\Icons\\Ability_Hunter_SniperShot"
local UP = 3                   -- parent maps tried when the player's own has none (a cave, a town)

-- A dungeon's or raid's area (the data's zone id) by its instance id, both the game's
-- (QuestieDB: support/Forever/Zones/instanceIdToAreaId.lua)
local AREAS = {
    [33] = 209, [34] = 717, [36] = 1581, [43] = 718, [47] = 491, [48] = 719, [70] = 1337, [90] = 721,
    [109] = 1477, [129] = 722, [189] = 796, [209] = 1176, [229] = 1583, [230] = 1584, [249] = 2159,
    [289] = 2057, [309] = 1977, [329] = 2017, [349] = 2100, [389] = 2437, [409] = 2717, [429] = 2557,
    [469] = 2677, [509] = 3429, [531] = 3428, [533] = 3456,
}

local Rares = setmetatable({}, { __index = LB.PageClass })
Rares.__index = Rares

-- The player's map with rares on it, and them (none found: the player's own map, no rares)
local function Here()
    local all = IF.GameData.Rares()
    local own = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local map = own
    for _ = 0, UP do
        if not map or all[map] then break end
        local info = C_Map.GetMapInfo(map)
        map = info and info.parentMapID
    end
    if map and all[map] then return map, all[map] end
    return own, {}
end

function Rares:heading()
    local info = self.map and C_Map.GetMapInfo(self.map)
    return { icon = ICON, round = false, title = info and info.name or "Here",
        kind = "Rare creatures", owned = #self.lines == 0 and "None known" or (#self.lines .. " known"),
        chapter = "Rares" }
end

function Rares:notes()
    if #self.lines == 0 then
        return { LB.NoData() or "No rare creature is known to roam this zone." }, nil, {}
    end
    return { "Rare creatures said to roam here, the weakest first; each keeps to a few places only." }, nil,
        self.lines
end

function Rares:about() return nil end

-- The dungeon's page: the same, of all that lives there
local Dungeon = setmetatable({}, { __index = Rares })
Dungeon.__index = Dungeon

function Dungeon:heading()
    return { icon = ICON, round = false, title = self.name, kind = "Creatures",
        owned = #self.lines == 0 and "None known" or (#self.lines .. " known"), chapter = "Dungeon" }
end

function Dungeon:notes()
    if #self.lines == 0 then return { LB.NoData() or "Little is written of what lives in here." }, nil, {} end
    return { "All that is said to live in here, the weakest first; each has its own page with what it drops." }, nil,
        self.lines
end

-- What lives in an area: { { id, name, lo } }
local function Dwellers(area)
    local Q = LB.Q()
    local list = {}
    if not (Q and area) then return list end
    IF.GameData.Each("Npc", { "zoneID", "spawns" }, function(id, n)
        if n.zoneID ~= area and not (n.spawns and n.spawns[area]) then return end
        local r = IF.GameData.Fields(Q.Npc, id, { "name", "minLevel" })
        if r and r.name then list[#list + 1] = { id = id, name = r.name, lo = r.minLevel } end
    end)
    return list
end

local function OpenCreatures(list, class, p)
    local sorted = { unpack(list) }
    table.sort(sorted, function(a, b)
        if (a.lo or 0) ~= (b.lo or 0) then return (a.lo or 0) < (b.lo or 0) end
        return a.name < b.name
    end)
    local lines = {}
    -- (one the Wiki can't show: none added, nil at the end)
    for _, r in ipairs(sorted) do lines[#lines + 1] = LB.Entry("npc", r.id) end
    p.tab, p.views, p.lines = "notes", {}, lines
    LB.origin = nil
    LB.book:Open(setmetatable(p, class), {})
end

-- In a dungeon or raid: its page opened, true
function LB.OpenDungeon()
    local inside, kind = IsInInstance()
    if not inside or (kind ~= "party" and kind ~= "raid") then return false end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    OpenCreatures(Dwellers(AREAS[id]), Dungeon, { name = name or "Here" })
    return true
end

function LB.OpenRares()
    if IF.InCombat() then return IF.Print("the Wiki opens after combat.") end
    if LB.OpenDungeon() then return end
    local map, list = Here()
    OpenCreatures(list, Rares, { map = map })
end

IF.Actions.PressButton("ImprovedForeverWikiRares", function() LB.OpenRares() end)
