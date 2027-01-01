-- The What now? window: the zone's round on the left, a station a row with
-- its quests under the picked one; the zone's map on the right with the
-- stations' numbers. The round: GameData's ZoneRound; map and waypoint:
-- IF.ZoneMap.
local IF = ImprovedForever
local UI = IF.UI
local GD = IF.GameData
local ZM = IF.ZoneMap

local SIDE_W, ROWS, GAP, MARGIN, TOP, PAD = 340, 14, 10, 16, 34, 14
local LIST_H = 58 + ROWS * 30
local RIGHT_W = 400
local W = MARGIN + SIDE_W + GAP + RIGHT_W + MARGIN
local H = TOP + LIST_H + MARGIN
local MAP_W = RIGHT_W - 2 * PAD
local CELL_W = 84
local LOAD_GAP = 1
local SIGN = { turnin = "?", pick = "!", objective = "·" }
local RANK = { turnin = 1, pick = 2, objective = 3 }
local STATE_KIND = { ready = "turnin", available = "pick", log = "objective" }
local NEED_DB = "What now? needs the QuestieDB addon: it isn't installed, or its version doesn't fit."
local NO_MAP = "The map doesn't know this place: there is no position of yours or no map of this zone."
local NO_QUESTS = "There are no quests here."

local view = { focus = "ours", stationRows = {}, gqrows = {}, marks = {} }
local lastRead = -math.huge
IF.WhatNow = { Window = view }

local win = UI.Window("ImprovedForeverWhatNow", W, H, true)
win:SetTitle("What now?")

local list = UI.SideList(win, SIDE_W, ROWS, function(index) view:Select(view:Rows()[index]) end, { CELL_W })
list:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
list:SetHeight(LIST_H)
list:EnableMouseWheel(true)

local mapPanel = UI.Panel(win, 0.4)
mapPanel:SetSize(RIGHT_W, LIST_H)
mapPanel:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP, 0)
local zoneMap = ZM.New(mapPanel, MAP_W)
zoneMap.art:SetPoint("TOPLEFT", mapPanel, "TOPLEFT", PAD, -PAD)

-- (what it says instead of the list: no QuestieDB, no map, no quests)
local note = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
note:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN + 18, -(TOP + 50))
note:SetWidth(W - 2 * (MARGIN + 18))
note:SetJustifyH("LEFT")

local legend = IF.InputLegend(win)
legend:SetPoint("TOP", win, "BOTTOM", 0, -4)
legend:SetFrameLevel(win:GetFrameLevel() + 5)
local switch, pad

IF.WhatNow.win, IF.WhatNow.list, IF.WhatNow.mapPanel, IF.WhatNow.note = win, list, mapPanel, note
IF.WhatNow.legend = legend
IF.WhatNow.Layout = { w = W, h = H, listH = LIST_H, listW = SIDE_W, gap = GAP, margin = MARGIN }

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
local function SpotKey(spot) return spot.area .. ":" .. spot.x .. ":" .. spot.y end

-- A quest's row: its sign (a turn-in, a pick-up or an objective), name and experience
local function QuestRow(key, open, q, kind, spot)
    return { key = key .. "#" .. q.id, open = open, quest = q, spot = spot,
        label = SIGN[kind] .. "  " .. (q.name or ""), cells = { q.xp and tostring(q.xp) or "" } }
end

-- A station's quest rows, each quest once: its sign the first of its steps by RANK
local function StationRows(st)
    local order, byQuest = {}, {}
    for _, s in ipairs(st.steps) do
        local q = byQuest[s.quest]
        if not q then
            q = { id = s.quest, name = s.name, xp = s.xp, kind = s.kind }
            byQuest[s.quest] = q
            order[#order + 1] = q
        elseif RANK[s.kind] < RANK[q.kind] then
            q.kind = s.kind
        end
    end
    local rows = {}
    for i, q in ipairs(order) do rows[i] = QuestRow(st.key, st.key, q, q.kind, st.spot) end
    return rows
end

-- A group or dungeon quest's row, at its first spot (the zone's area)
local function GroupRow(q, area)
    local p = q.spots and q.spots[1]
    local spot = p and { area = area, x = p.x, y = p.y } or nil
    return QuestRow("g", "g", q, STATE_KIND[q.state] or "objective", spot)
end

-- The quest a row stands for: a quest row's own, a station's first
function view:QuestOf(key)
    local i = self:Index(key)
    local r = i and self:Rows()[i]
    if not r then return nil end
    if r.quest then return r.quest.id end
    local q = r.qrows and r.qrows[1]
    return q and q.quest.id
end

-- The first station of the round that holds a quest
function view:StationHolding(id)
    for _, st in ipairs(self.stationRows) do
        for _, r in ipairs(st.qrows) do
            if r.quest.id == id then return st end
        end
    end
end

-- The list's rows: each station, the open one's quests under it; then the
-- group row, and the open group's quests under it
function view:Rows()
    local rows = {}
    for _, st in ipairs(self.stationRows) do
        rows[#rows + 1] = st
        if st.key == self.open then
            for _, r in ipairs(st.qrows) do rows[#rows + 1] = r end
        end
    end
    if self.groupRow then
        rows[#rows + 1] = self.groupRow
        if self.open == "g" then
            for _, r in ipairs(self.gqrows) do rows[#rows + 1] = r end
        end
    end
    if self.nextRow then rows[#rows + 1] = self.nextRow end
    return rows
end

function view:Index(key)
    for i, r in ipairs(self:Rows()) do
        if r.key == key then return i end
    end
end

function view:Picked()
    local i = self:Index(self.pick)
    return i and self:Rows()[i]
end

function view:Select(row)
    if not row then return end
    self.pick, self.open = row.key, row.open
    self:Render()
end

---------------------------------------------------------------------------
-- The round, read on opening and at most once a second after a change
---------------------------------------------------------------------------
-- The zone's round with its map drawn; else nil and what to say
local function Read()
    if not GD.Q() then return nil, NEED_DB end
    local area = ZM.PlayerArea()
    local round = area and GD.ZoneRound(area)
    local map = round and ZM.UiMap(area)
    if not (map and zoneMap:Draw(map)) then return nil, NO_MAP end
    if round.count < 3 then round.next = GD.NextZone(area) end
    local none = #round == 0 and #round.group == 0 and #round.dungeon == 0
    if none and not round.next then return nil, NO_QUESTS end
    return round, none and NO_QUESTS or nil, area
end

-- The numbers on the map, centred on the place: stations at one spot share a mark ("1·3")
local function Marks()
    local artH = zoneMap.art:GetHeight()
    local n, bySpot = 0, {}
    for i, st in ipairs(view.stationRows) do
        local key = SpotKey(st.spot)
        local m = bySpot[key]
        if m then
            m.text:SetText(m.text:GetText() .. "·" .. i)
        else
            n = n + 1
            m = view.marks[n]
            if not m then
                m = CreateFrame("Frame", nil, zoneMap.art)
                m:SetSize(24, 24)
                m.text = m:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
                m.text:SetPoint("CENTER")
                view.marks[n] = m
            end
            bySpot[key] = m
            m:SetPoint("CENTER", zoneMap.art, "TOPLEFT", st.spot.x / 100 * MAP_W, -st.spot.y / 100 * artH)
            m.text:SetText(tostring(i))
            m:Show()
        end
        st.mark = m
    end
    for i = n + 1, #view.marks do view.marks[i]:Hide() end
end

function view:Load()
    lastRead = GetTime()
    local openQ = self:QuestOf(self.open)
    local pickQ = self.pick ~= self.open and self:QuestOf(self.pick)
    local wasGroup, wasNext = self.open == "g", self.open == "n"
    local round, message, area = Read()
    self.round, self.message = round, message
    self.stationRows, self.groupRow, self.gqrows, self.nextRow = {}, nil, {}, nil
    win:SetTitle(round and ("What now? – " .. ZM.ZoneName(area)) or "What now?")
    if round then
        local best = 0
        for _, st in ipairs(round) do best = math.max(best, st.xp or 0) end
        local spots = {}
        for i, st in ipairs(round) do
            local base = "s" .. SpotKey(st.spot)
            spots[base] = (spots[base] or 0) + 1
            st.key = spots[base] > 1 and base .. "~" .. spots[base] or base
            st.open = st.key
            st.qrows = StationRows(st)
            st.label = i .. "  " .. (st.name or "")
            st.cells = { #st.qrows == 1 and "1 quest" or (#st.qrows .. " quests") }
            st.bar = best > 0 and (st.xp or 0) / best or 0
            self.stationRows[i] = st
        end
        for _, q in ipairs(round.group) do self.gqrows[#self.gqrows + 1] = GroupRow(q, area) end
        for _, q in ipairs(round.dungeon) do self.gqrows[#self.gqrows + 1] = GroupRow(q, area) end
        local extra = #round.group + #round.dungeon
        if extra > 0 then
            self.groupRow = { key = "g", open = "g", label = ("Group & dungeon (%d)"):format(extra), cells = {} }
        end
        if round.next then
            local nz = round.next
            self.nextRow = { key = "n", open = "n", label = "Next: " .. ZM.ZoneName(nz.area),
                cells = { nz.count .. " quests" }, spot = nz.spot }
        end
        Marks()
        -- (the picked station stays picked while its quests are in the round)
        local held = not wasGroup and openQ and self:StationHolding(openQ)
        self.open = (wasGroup and self.groupRow and "g") or (wasNext and self.nextRow and "n")
            or (held and held.key) or (self.stationRows[1] or self.groupRow or self.nextRow).key
        local row = pickQ and self.open .. "#" .. pickQ
        self.pick = row and self:Index(row) and row or self.open
    end
end

local waiting
local function Soon()
    if waiting or not win:IsShown() then return end
    local wait = LOAD_GAP - (GetTime() - lastRead)
    if wait <= 0 then
        view:Load()
        return view:Render()
    end
    waiting = true
    C_Timer.After(wait, function()
        waiting = nil
        if win:IsShown() then
            view:Load()
            view:Render()
        end
    end)
end

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------
function view:Render()
    if not win:IsShown() then return end
    local pad_ = IF.Input.Pad()
    local focused = self.focus ~= "window"
    IF.Focus.Glow(win, focused and pad_)
    local round = self.round
    list:SetShown(round ~= nil)
    mapPanel:SetShown(round ~= nil)
    note:SetShown(self.message ~= nil)
    note:SetText(self.message or "")
    -- (with a round, the message stands above the list; the list moves down for it)
    local above = round and self.message and 24 or 0
    list:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -(TOP + above))
    list:SetHeight(LIST_H - above)
    -- (the map keeps the window's top: it hangs from the list, lifted by the same)
    mapPanel:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP, above)
    if round then
        note:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
        note:SetWidth(SIDE_W)
    else
        note:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN + 18, -(TOP + 50))
        note:SetWidth(W - 2 * (MARGIN + 18))
    end
    if round then
        local rows = self:Rows()
        list:Render("", rows, self:Index(self.pick) or 1, focused)
        local lit
        for _, st in ipairs(self.stationRows) do
            st.mark.text:SetTextColor(0.85, 0.85, 0.85)
            if st.key == self.open then lit = st.mark end
        end
        if lit then lit.text:SetTextColor(1, 0.82, 0) end
    end
    -- (with the mouse its buttons, whichever window has the pad)
    if focused or not pad_ then
        local defs = {}
        if round then
            defs = {
                { glyph = "DPAD_UD", text = "Choose" },
                { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "Station" },
                { "PAD1", "A", "Waypoint" },
            }
            if IF.Wiki and IF.Wiki.OpenQuest then defs[#defs + 1] = { "PAD3", "X", "Wiki" } end
        end
        local hint = switch:Hint()
        if hint then defs[#defs + 1] = hint end
        defs[#defs + 1] = { "PAD2", "B", "Close" }
        legend:Set(defs)
    else
        legend:Set(nil)
    end
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

-- Up or down a row: the rows of the list, the station of the row picked then open
local function Step(by)
    local rows = view:Rows()
    local at = view:Index(view.pick) or 1
    view:Select(rows[math.max(1, math.min(#rows, at + by))])
end

-- The previous or next station (LB, RB); from the group or next row, the last station
local function Jump(by)
    local n = #view.stationRows
    if n == 0 then return end
    local at = (view.open == "g" or view.open == "n") and n + 1 or 1
    for i, st in ipairs(view.stationRows) do
        if st.key == view.open then at = i end
    end
    view:Select(view.stationRows[math.max(1, math.min(n, at + by))])
end

-- A: the waypoint at the picked row's spot, then the window closes; the group row has none
local function Act()
    local row = view:Picked()
    if not (row and row.spot) then return end
    if ZM.Waypoint(row.spot) then return win:Hide() end
    IF.Print("What now?: the waypoint can't be set here.")
end

-- X: the quest's page in the Wiki (a station: its first quest); then the window closes
local function WikiPage()
    local row = view:Picked()
    local first = row and (row.quest or (row.qrows and row.qrows[1] and row.qrows[1].quest))
    if first and IF.Wiki and IF.Wiki.OpenQuest and IF.Wiki.OpenQuest(first.id) then win:Hide() end
end

local function Press(name, down)
    -- (B on its release: closing on the press hands the release to the window under it)
    if name == "B" then
        if not down then win:Hide() end
        return
    end
    if not down then return end
    if name == "LT" or name == "RT" then return switch:Press(name) end
    if not view.round then return end
    if name == "UP" then Step(-1)
    elseif name == "DOWN" then Step(1)
    elseif name == "LB" then Jump(-1)
    elseif name == "RB" then Jump(1)
    elseif name == "A" then Act()
    elseif name == "X" then WikiPage()
    end
end
view.Press = Press

pad = UI.PadControls(win, KEYS, Press, function() win:Hide() end)
legend:SetPress(pad.catcher)
-- (with the mouse its buttons sit under the window, not over its content)
legend.row:ClearAllPoints()
legend.row:SetPoint("TOPRIGHT", win, "BOTTOMRIGHT", 0, -4)
IF.Focus.EscapeClose(win)
IF.Focus.Dock(win)

switch = IF.Focus.Switch(win, {
    onChange = function(focus)
        local ours = focus == "ours"
        view.focus = ours and "ours" or "window"
        pad:Set(ours)
        view:Render()
    end,
})

list:SetScript("OnMouseWheel", function(_, delta) Step(delta > 0 and -1 or 1) end)
win:SetScript("OnUpdate", function() switch:Update() end)
IF.Input.OnChange(function() view:Render() end)
win:SetScript("OnHide", function()
    view.focus = "ours"
    switch.focus = "ours"
    pad:Set(false)
    PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
end)
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED" }) do
    win:RegisterEvent(event)
end
win:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then return win:Hide() end
    Soon()
end)

local function Open()
    if IF.InCombat() then return IF.Print("Not in combat.") end
    view.focus, view.open, view.pick = "ours", nil, nil
    view:Load()
    switch:Take()
    if not win:IsShown() then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    win:Show()
    pad:Set(true)
    view:Render()
end

local function Toggle()
    if win:IsShown() then return win:Hide() end
    Open()
end

IF.WhatNow.Open, IF.WhatNow.Toggle = Open, Toggle
-- (its button: a wheel's slot, a key, /click: Actions.lua)
IF.Actions.PressButton("ImprovedForeverWhatNowToggle", function() Toggle() end)
