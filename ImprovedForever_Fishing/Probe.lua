-- Temporary probe: does the soft interact target show a fish biting?
-- While Fishing channels, logs each change of the "softinteract" unit and
-- the soft interact events to IF.db.fishLog (a fresh log per login).
local IF = ImprovedForever

local FISHING = 7620
local EVERY = 0.05

local function S(v)
    if issecretvalue and issecretvalue(v) then return "<hidden>" end
    return tostring(v)
end

local started = false
local function Log(text)
    if not IF.db then return end
    if not started then
        started = true
        IF.db.fishLog = { date("%Y-%m-%d %H:%M:%S") }
        IF.Print("Fish probe: logging.")
    end
    local log = IF.db.fishLog
    log[#log + 1] = string.format("%.2f %s", GetTime() % 1000, text)
end

local function SoftState()
    local u = "softinteract"
    return table.concat({
        "exists=" .. S(UnitExists(u)),
        "guid=" .. S(UnitGUID(u)),
        "name=" .. S(UnitName(u)),
        "plate=" .. S(C_NamePlate and C_NamePlate.GetNamePlateForUnit(u) ~= nil),
    }, " ")
end

local fishing, last, since = false, nil, 0
local poll = CreateFrame("Frame")
poll:SetScript("OnUpdate", function(_, elapsed)
    if not fishing then return end
    since = since + elapsed
    if since < EVERY then return end
    since = 0
    local now = SoftState()
    if now ~= last then
        last = now
        Log("soft " .. now)
    end
end)

local events = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
    events:RegisterUnitEvent(e, "player")
end
for _, e in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED",
    "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UI_ERROR_MESSAGE", "LOOT_READY", "LOOT_OPENED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        local spellID = select(3, ...)
        if spellID ~= FISHING then return end
        fishing, last, since = true, nil, EVERY
        Log(string.format("cast start SoftTargetInteract=%s range=%s arc=%s", S(GetCVar("SoftTargetInteract")),
            S(GetCVar("SoftTargetInteractRange")), S(GetCVar("SoftTargetInteractArc"))))
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if not fishing then return end
        fishing = false
        Log("cast stop")
        IF.Print("Fish probe: cast logged, " .. #IF.db.fishLog .. " lines.")
    elseif fishing then
        local args = {}
        for i = 1, select("#", ...) do args[i] = S((select(i, ...))) end
        Log(event .. " " .. table.concat(args, " ") .. " | " .. SoftState())
    end
end)
