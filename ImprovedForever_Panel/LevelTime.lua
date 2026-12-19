-- The panel's time to the next level: what is left of the level at the
-- pace this session's experience came in; gone before any was gained.
-- The session is kept per character (IF.charDB.xpSession, as the money's),
-- so a /reload doesn't start it again; it moves on experience events alone.
local IF = ImprovedForever

local function Session()
    local s = IF.charDB.xpSession
    if not s then
        s = { at = time(), gained = 0 }
        IF.charDB.xpSession = s
    end
    return s
end

-- The experience gained since the last one seen (a level up in between: the
-- rest of the old level, then what is in the new one)
local function Track(event, isInitialLogin)
    local s = Session()
    if event == "PLAYER_ENTERING_WORLD" and isInitialLogin then
        s.at, s.gained, s.cur, s.max = time(), 0, nil, nil
    end
    local level, cur, max = IF.Panel.XPValues()
    if not level then return end
    if event == "PLAYER_XP_UPDATE" and s.cur then
        s.gained = s.gained + (cur >= s.cur and cur - s.cur or (s.max - s.cur) + cur)
    end
    if event == "PLAYER_XP_UPDATE" or not s.cur then s.cur, s.max = cur, max end
end

-- Seconds to the next level, experience per hour; nil with nothing gained
local function Pace()
    local s = IF.charDB.xpSession
    local _, cur, max = IF.Panel.XPValues()
    if not (s and cur) or s.gained <= 0 then return nil end
    local elapsed = math.max(time() - s.at, 1)
    local perHour = s.gained / elapsed * 3600
    return (max - cur) / perHour * 3600, perHour, elapsed
end

local function Span(seconds)
    local minutes = math.ceil(seconds / 60)
    if minutes >= 60 then return ("%dh %dm"):format(math.floor(minutes / 60), minutes % 60) end
    return minutes .. "m"
end

IF.Panel.Add({
    key = "leveltime", label = "Time to level", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    events = { "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE" },
    text = function(event, isInitialLogin)
        Track(event, isInitialLogin)
        if not IF.Panel.Gaining() then return nil end
        local left = Pace()
        return left and Span(left) or nil
    end,
    tip = function(tip)
        tip:AddLine("Time to the next level")
        local _, perHour, elapsed = Pace()
        if not perHour then return end
        tip:AddDoubleLine("Experience per hour", BreakUpLargeNumbers(math.floor(perHour)), 1, 1, 1, 1, 1, 1)
        tip:AddDoubleLine("This session", Span(elapsed), 1, 1, 1, 1, 1, 1)
    end,
})
