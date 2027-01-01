-- The Wiki on a map: a creature, a node, a chest, a place (Cross on a zone,
-- Square on an entry) shows its zone's map in a window of ours, its areas drawn
-- (a soft blue fill: its spawns, near ones together), the game's own waypoint set
-- at the nearest spawn (the arrow in the world). The book it's shown from (the
-- Wiki's) steps aside while the map is up and comes back, on the
-- same page, once it's closed.
-- The game's own WorldMapFrame is never opened or touched: OpenWorldMap() from
-- addon code taints the gamepad UI (SetPreferredGamepadInteractTarget forbidden
-- when a window closes, #29). The zone's art comes from IF.ZoneMap (the core's).
local IF = ImprovedForever

local LB = IF.Wiki

local AREA = "Interface\\AddOns\\ImprovedForever\\textures\\ic_area"
local AREA_COLOR = { 0.35, 0.6, 1, 0.85 }
local NEAR = 7          -- spawns this close (map percent) are one area
local PAD = 3.5         -- an area reaches this far past its spawns (map percent)
local MIN_SIZE = 6      -- the smallest area (map percent)

---------------------------------------------------------------------------
-- The areas: spawns gathered into clusters, each its box (0-1 map
-- coordinates: centre x, y, width, height)
---------------------------------------------------------------------------
local function Clusters(points)
    local groups, of = {}, {}
    for i, p in ipairs(points) do
        local g = { p }
        groups[#groups + 1] = g
        of[i] = g
    end
    -- (single linkage: two near spawns' groups made one)
    for i = 1, #points do
        for j = i + 1, #points do
            local a, b = points[i], points[j]
            if of[i] ~= of[j] and math.abs(a[1] - b[1]) <= NEAR and math.abs(a[2] - b[2]) <= NEAR then
                local keep, gone = of[i], of[j]
                for _, p in ipairs(gone) do keep[#keep + 1] = p end
                for k = 1, #points do
                    if of[k] == gone then of[k] = keep end
                end
                wipe(gone)
            end
        end
    end
    local boxes = {}
    for _, g in ipairs(groups) do
        if #g > 0 then
            local x1, y1, x2, y2 = 100, 100, 0, 0
            for _, p in ipairs(g) do
                x1, y1 = math.min(x1, p[1]), math.min(y1, p[2])
                x2, y2 = math.max(x2, p[1]), math.max(y2, p[2])
            end
            local w = math.max(MIN_SIZE, x2 - x1 + 2 * PAD)
            local h = math.max(MIN_SIZE, y2 - y1 + 2 * PAD)
            boxes[#boxes + 1] = { (x1 + x2) / 200, (y1 + y2) / 200, w / 100, h / 100 }
        end
    end
    return boxes
end

---------------------------------------------------------------------------
-- The window: the zone's art (its base tiles, the areas explored), the areas over it
---------------------------------------------------------------------------
local ART_W = 760
local win, zone, art, areas, pin, catcher, escape
local boxTex = {}
local away                     -- the book stepped aside for the map

local function Build()
    if win then return end
    local K, UI = IF.ConfigKit, IF.UI
    win = UI.Window("ImprovedForeverWikiMap", ART_W + 24, 560, true)
    zone = IF.ZoneMap.New(win, ART_W)
    art = zone.art
    art:SetPoint("TOP", 0, -34)
    areas = CreateFrame("Frame", nil, art)
    areas:SetAllPoints(art)
    areas:SetFrameLevel(art:GetFrameLevel() + 3)
    pin = areas:CreateTexture(nil, "OVERLAY")
    pin:SetSize(22, 22)
    if not pcall(pin.SetAtlas, pin, "Waypoint-MapPin-Untracked") then pin:SetColorTexture(1, 0.82, 0, 1) end
    pin:Hide()
    local function Close() win:Hide() end
    win.onClose = Close
    IF.Focus.Dock(win)
    -- (the pad: B closes; the catcher is off until it is wanted)
    catcher = CreateFrame("Frame", nil, win)
    catcher:SetAllPoints(win)
    if catcher.EnableGamePadButton then
        catcher:SetScript("OnGamePadButtonDown", function(_, button)
            if button == "PAD2" or button == "PADBACK" then Close() end
        end)
        catcher:EnableGamePadButton(false)
    end
    -- (Esc: an override binding while shown, to a button of ours; never UISpecialFrames)
    escape = CreateFrame("Button", "ImprovedForeverWikiMapEscape")
    escape:RegisterForClicks("AnyUp")
    escape:SetScript("OnClick", Close)
    win:SetScript("OnShow", function()
        if IF.InCombat() then return win:Hide() end
        if catcher.EnableGamePadButton then catcher:EnableGamePadButton(true) end
        ClearOverrideBindings(win)
        SetOverrideBindingClick(win, true, "ESCAPE", escape:GetName())
        IF.Focus.Glow(win, true)
        IF.Focus.DimNative(win, true)
    end)
    win:SetScript("OnHide", function()
        if catcher.EnableGamePadButton and not IF.InCombat() then catcher:EnableGamePadButton(false) end
        if not IF.InCombat() then ClearOverrideBindings(win) end
        IF.Focus.Glow(win, false)
        IF.Focus.DimNative(win, false)
        local book = away
        away = nil
        if book then book:Resume() end
    end)
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_REGEN_DISABLED")
    watch:SetScript("OnEvent", function() if win:IsShown() then win:Hide() end end)
end

---------------------------------------------------------------------------
-- Showing a line on the map: its zone, its areas, the waypoint
---------------------------------------------------------------------------
local function Zone(line)
    local spot = line.spot
    local area = spot and spot.area or line.zone
    local points = {}
    for _, p in ipairs(line.spawns and line.spawns[area] or {}) do
        if p[1] and p[1] >= 0 then points[#points + 1] = p end
    end
    if #points == 0 and spot then points[1] = { spot.x, spot.y } end
    return area, points
end

-- book: the one it's shown from (nil: the Wiki's). -> true: shown (false:
-- nowhere to show it: an instance, a zone the map doesn't have)
function LB.ShowOnMap(line, book)
    if IF.InCombat() or not line then return false end
    local area, points = Zone(line)
    local map = IF.ZoneMap.UiMap(area)
    if not map or #points == 0 then
        IF.Print((line.plain or "it") .. ": nowhere on the map (inside an instance?)")
        return false
    end
    Build()
    if not zone:Draw(map) then
        IF.Print((line.plain or "it") .. ": the game has no map art for this zone")
        return false
    end
    local boxes = Clusters(points)
    local w, h = art:GetSize()
    for i, box in ipairs(boxes) do
        local t = boxTex[i]
        if not t then
            t = areas:CreateTexture(nil, "ARTWORK")
            t:SetTexture(AREA)
            t:SetVertexColor(AREA_COLOR[1], AREA_COLOR[2], AREA_COLOR[3], AREA_COLOR[4])
            boxTex[i] = t
        end
        t:ClearAllPoints()
        t:SetPoint("CENTER", art, "TOPLEFT", box[1] * w, -box[2] * h)
        t:SetSize(box[3] * w, box[4] * h)
        t:Show()
    end
    for i = #boxes + 1, #boxTex do boxTex[i]:Hide() end
    local spot = line.spot
    if spot then
        pin:ClearAllPoints()
        pin:SetPoint("BOTTOM", art, "TOPLEFT", spot.x / 100 * w, -spot.y / 100 * h)
        pin:Show()
    else
        pin:Hide()
    end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    win:SetTitle(info and info.name or "Map")
    win:SetHeight(h + 46)
    IF.ZoneMap.Waypoint(line.spot)
    away = book or LB.book
    if away then away:Suspend() end
    win:Show()
    return true
end

