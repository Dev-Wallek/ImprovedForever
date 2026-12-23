-- The flight map (TaxiFrame): a yellow "?" where each finished quest is handed in, and on a flight
-- point the quests handed in near it. Our own buttons on the map, the gamepad's cursor finds them
-- like the flight points; the game's frame is only read and hooked.
local IF = ImprovedForever

local GD = IF.GameData

local SIZE = 18                -- a "?", and how near two hand-ins share one
local GAP = 17                 -- centre to centre, beside a flight point (16 wide)
local NEAR = 400               -- yards from a flight point that its tooltip still counts

local marks = {}               -- our buttons
local spots = {}               -- the map's hand-ins: { id, title, npc, x, y }, 0..1 from the top left
local areaToUi

-- Where the quest's NPC stands on the flight map, one spot for each of its spawns there
local function AddSpots(quest, map)
    local id = GD.QuestFinisherNpc(quest.id)
    local npc = id and GD.Fields(GD.Q().Npc, id, { "name", "spawns" })
    for area, points in pairs(npc and npc.spawns or {}) do
        local zone = areaToUi[area]
        for _, point in ipairs(zone and zone ~= 0 and points or {}) do
            -- (an instance's: -1, -1)
            local continent, world
            if point[1] >= 0 then
                continent, world = C_Map.GetWorldPosFromMapPos(zone, CreateVector2D(point[1] / 100, point[2] / 100))
            end
            -- (nothing for another continent's)
            local _, pos
            if world then _, pos = C_Map.GetMapPosFromWorldPos(continent, world, map) end
            if pos and pos.x >= 0 and pos.x <= 1 and pos.y >= 0 and pos.y <= 1 then
                spots[#spots + 1] = { id = quest.id, title = quest.title, npc = npc.name or "?", x = pos.x, y = pos.y }
            end
        end
    end
end

-- Each quest of the list once
local function AddQuests(list)
    local seen = {}
    for _, s in ipairs(list) do
        if not seen[s.id] then
            seen[s.id] = true
            GameTooltip:AddDoubleLine(s.title, s.npc, 1, 0.82, 0, 1, 1, 1)
        end
    end
end

local function Mark(i)
    local b = marks[i]
    if b then return b end
    -- (a Button: what the gamepad's cursor looks for)
    b = CreateFrame("Button", nil, TaxiRouteMap)
    b:SetSize(SIZE, SIZE)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetAtlas("QuestTurnin")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Ready to hand in", 1, 1, 1)
        AddQuests(self.quests)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    marks[i] = b
    return b
end

-- The free place nearest to x, y (pixels from the map's bottom left): a "?" never covers a flight
-- point, the game keeps those apart the same way
local function FreePlace(x, y, taken, w, h)
    local half = SIZE / 2
    for r = 0, 60, 2 do
        for step = 0, r == 0 and 0 or 15 do
            local angle = step * math.pi / 8
            local px, py = x + r * math.sin(angle), y + r * math.cos(angle)
            local free = px >= half and py >= half and px <= w - half and py <= h - half
            for _, t in ipairs(free and taken or {}) do
                if math.abs(px - t[1]) < GAP and math.abs(py - t[2]) < GAP then
                    free = false
                    break
                end
            end
            if free then return px, py end
        end
    end
    return x, y
end

local function Draw()
    wipe(spots)
    for _, b in ipairs(marks) do b:Hide() end
    -- (the game closes it at once with nowhere to fly)
    if not (TaxiFrame:IsShown() and GD.Q()) then return end
    areaToUi = areaToUi or GD.ZoneTable("areaIdToUiMapId")
    local map = GetTaxiMapID()
    for _, quest in ipairs(GD.ReadyQuests()) do AddSpots(quest, map) end

    local inset = TaxiFrame.InsetBg
    local w, h = inset:GetWidth(), inset:GetHeight()
    local groups = {}
    for _, s in ipairs(spots) do
        local x, y = s.x * w, (1 - s.y) * h
        local group
        for _, g in ipairs(groups) do
            if (g.x - x) ^ 2 + (g.y - y) ^ 2 < SIZE * SIZE then group = g break end
        end
        if not group then
            group = { x = x, y = y, quests = {} }
            groups[#groups + 1] = group
        end
        table.insert(group.quests, s)
    end

    local taken = {}
    for i = 1, NumTaxiNodes() do
        if TaxiNodeGetType(i) ~= "NONE" then
            local _, _, _, x, y = _G["TaxiButton" .. i]:GetPoint(1)
            taken[#taken + 1] = { x, y }
        end
    end
    for i, g in ipairs(groups) do
        local x, y = FreePlace(g.x, g.y, taken, w, h)
        taken[#taken + 1] = { x, y }
        local b = Mark(i)
        b.quests = g.quests
        b:ClearAllPoints()
        b:SetPoint("CENTER", inset, "BOTTOMLEFT", x, y)
        b:Show()
    end
end

TaxiFrame:HookScript("OnShow", Draw)

hooksecurefunc("TaxiNodeOnButtonEnter", function(button)
    if #spots == 0 then return end
    local x, y = TaxiNodePosition(button:GetID())
    local w, h = C_Map.GetMapWorldSize(GetTaxiMapID())
    local near, seen, count = {}, {}, 0
    for _, s in ipairs(spots) do
        if ((s.x - x) * w) ^ 2 + ((s.y - y) * h) ^ 2 <= NEAR * NEAR then
            near[#near + 1] = s
            if not seen[s.id] then count = count + 1 end
            seen[s.id] = true
        end
    end
    if count == 0 then return end
    GameTooltip:AddLine(count == 1 and "1 quest to hand in nearby" or count .. " quests to hand in nearby", 1, 1, 1)
    AddQuests(near)
    GameTooltip:Show()
end)
