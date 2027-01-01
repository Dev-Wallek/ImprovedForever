-- The zone map for any window of ours: the client's art of a zone (its base
-- tiles, the areas explored) in a frame of its own, the zone of an area id,
-- the player's zone and the game's waypoint. Needs no module.
local _, IF = ...

local ZM = {}
IF.ZoneMap = ZM

local GD = IF.GameData

-- Zones: QuestieDB's are area ids; the map's are UiMap ids (its tables are
-- Lua source strings, the Forever overrides on top)
local areaToUi, uiToArea
local function ZoneMaps()
    if areaToUi then return end
    areaToUi, uiToArea = GD.ZoneTable("areaIdToUiMapId"), GD.ZoneTable("uiMapIdToAreaId")
    for area, ui in pairs(areaToUi) do
        if ui ~= 0 and not uiToArea[ui] then uiToArea[ui] = area end
    end
end

-- A zone's (an area id's) world map, or nil
function ZM.UiMap(area)
    ZoneMaps()
    local map = area and areaToUi[area]
    return map and map ~= 0 and map or nil
end

function ZM.ZoneName(area)
    local name = area and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area)
    return name or (area and area > 0 and ("zone " .. area)) or "Unknown zone"
end

-- The player's zone (an area id) and its map
function ZM.PlayerArea()
    ZoneMaps()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    return map and uiToArea[map], map
end

-- The game's waypoint at a spot { area, x, y } (map percent), on the spot's
-- map: the map's own pin, tracked. true when set
function ZM.Waypoint(spot)
    if not spot then return false end
    local map = ZM.UiMap(spot.area)
    local point = map and UiMapPoint and UiMapPoint.CreateFromCoordinates(map, spot.x / 100, spot.y / 100)
    if point and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(map) then
        C_Map.SetUserWaypoint(point)
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        return true
    end
    return false
end

---------------------------------------------------------------------------
-- A map of its own: its art frame (the caller places it), its textures
---------------------------------------------------------------------------
local Map = {}
Map.__index = Map

-- width: the art's width on screen; its height follows from the art (Draw)
function ZM.New(parent, width)
    return setmetatable({
        width = width,
        art = CreateFrame("Frame", nil, parent),
        tiles = {}, explored = {},
    }, Map)
end

local function Pool(self, list, i)
    local t = list[i]
    if not t then
        t = self.art:CreateTexture(nil, list == self.tiles and "BACKGROUND" or "BORDER")
        list[i] = t
    end
    return t
end

local function FileSize(pixels)
    local size = 16
    while size < pixels do size = size * 2 end
    return size
end

-- One file over x..x+w, y..y+h of the layer's pixels (fw by fh of them in the file)
local function Piece(self, list, n, file, x, y, w, h, fw, fh, scale)
    local t = Pool(self, list, n)
    t:SetTexture(file)
    t:SetTexCoord(0, w / fw, 0, h / fh)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", self.art, "TOPLEFT", x * scale, -y * scale)
    t:SetSize(w * scale, h * scale)
    t:Show()
end

local function AddArea(self, n, AW, AH, x, y, files, TW, TH, scale)
    local wide, tall = math.ceil(AW / TW), math.ceil(AH / TH)
    for j = 1, tall do
        local h = j < tall and TH or AH - (tall - 1) * TH
        local fh = j < tall and TH or FileSize(h)
        for k = 1, wide do
            local file = files[(j - 1) * wide + k]
            if file then
                local w = k < wide and TW or AW - (wide - 1) * TW
                n = n + 1
                Piece(self, self.explored, n, file, x + (k - 1) * TW, y + (j - 1) * TH, w, h, k < wide and TW or FileSize(w), fh, scale)
            end
        end
    end
    return n
end

-- The map's art of a UiMap ID in the art frame, -> false: the client has none for it
function Map:Draw(map)
    if not (C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return false end
    local layers = C_Map.GetMapArtLayers(map)
    local layer = layers and layers[1]
    local files = C_Map.GetMapArtLayerTextures(map, 1)
    if not (layer and layer.layerWidth and layer.layerWidth > 0 and files and #files > 0) then return false end
    local scale = self.width / layer.layerWidth
    self.art:SetSize(self.width, layer.layerHeight * scale)
    local TW, TH = layer.tileWidth, layer.tileHeight
    local cols, rows = math.ceil(layer.layerWidth / TW), math.ceil(layer.layerHeight / TH)
    local n = 0
    for row = 1, rows do
        for col = 1, cols do
            local file = files[(row - 1) * cols + col]
            if file then
                n = n + 1
                Piece(self, self.tiles, n, file, (col - 1) * TW, (row - 1) * TH, TW, TH, TW, TH, scale)
            end
        end
    end
    for i = n + 1, #self.tiles do self.tiles[i]:Hide() end
    local e = 0
    local Explored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures
    for _, area in ipairs(Explored and Explored(map) or {}) do
        local f, AW, AH = area.fileDataIDs, area.textureWidth, area.textureHeight
        if f and not area.isShownByMouseOver and AW and AW > 0 and AH and AH > 0 then
            e = AddArea(self, e, AW, AH, area.offsetX, area.offsetY, f, TW, TH, scale)
        end
    end
    for i = e + 1, #self.explored do self.explored[i]:Hide() end
    return true
end
