-- Two rows along the bottom, either side of the party cards, each icon as
-- the game's buff frame draws them (square, a debuff in its kind's border,
-- its time over it in the game's yellow):
-- * left: your buffs and debuffs, from after the minion card (else the
--   player frame) to the party's cards, a full line wrapping upward,
--   three lines at most, then the icons pushed together (overlapping) so all show:
--   the game's aura container (Blizzard_AuraContainer's
--   CustomAuraContainerTemplate), filled by the game itself, in a fight
--   too, when it hides auras from addons: which auras, their icons,
--   stacks, time left and tooltips, your own first, then by time left (the
--   soonest gone nearest the middle, debuffs nearest). Ours only styles each button and
--   places the row; it only counts the auras (out of a fight) to space them.
-- * right: the cooldowns of what's on your gamepad bar (every slot of the
--   crossbar's page shown) and your on-use trinkets, from the party
--   spells' diamond (PartyPad.lua) toward the spell diamonds; only while
--   cooling (the global cooldown left out), the soonest ready nearest the
--   middle, sliding along as their order changes, a green flash as each
--   comes ready, then gone. In a fight the game keeps their times secret:
--   each is timed from your cast, by the length it had out of one.
-- The cooldowns' end by the middle is marked with a short black line cut
-- into the power line. The middle is kept for the party cards (the
-- cooldowns: the cards shown, else a full party's row, then its spells'
-- diamond, MIDDLE_GAP, or the threat meter beside it; the buffs: the same
-- without the diamond).
-- The game's buffs, debuffs and Cooldown Manager are drawn at 0
-- (IF.Focus.Fade), the mouse they'd still get taken over where they are
-- (UnitFrames.lua's Cover).
local IF = ImprovedForever
local IN = IF.Interface
local UF = IN.UnitFrames

local BT = {}
IN.BuffTimeline = BT

local function Secret(v)
    return type(issecretvalue) == "function" and issecretvalue(v)
end

local LINE_H = IN.MP_H          -- (the power line, PlayerHealth.lua)
local START_GAP = 20            -- (after the minion card or the player frame)
local MIDDLE_GAP = 28           -- (kept clear by the party's row)
local DIAMOND_GAP = 40          -- (before the spell diamonds)
local LOOT_GAP = 16             -- (before the recent loot, RecentLoot.lua)
local SPACING = 10              -- (between two icons; a debuff's border a sixth out each side)
local ROW_GAP = 18              -- (between rows: the effect over each)
local SIZE_FALLBACK = 40        -- (the Cooldown Manager's icons can't be measured)
local SLIDE = 6                 -- (how fast an icon slides to its place)
local GCD_MAX = 1.6             -- (a cooldown this short is the global one)
local READY_FLASH = 1           -- (a cooldown come ready: shown this long, flashing)
-- (the icons as the game's buff frame's (BuffFrameTemplates.xml): square,
-- no frame, a debuff's border the game's (its kind's) BORDER_OUT of the
-- icon's size; the time in GameFontNormalSmall, the stacks in
-- NumberFontNormal at the bottom right)
local BORDER_OUT = 40 / 30
-- (each lane's end, by the middle, where its icons run out: a short black
-- line cut into the power line)
local END_W = 2

-- A time left, short: 2h, 5m, 45
local function Short(left)
    if left >= 3600 then return math.ceil(left / 3600) .. "h" end
    if left >= 60 then return math.ceil(left / 60) .. "m" end
    return tostring(math.ceil(left))
end

---------------------------------------------------------------------------
-- Times in a fight: the game's duration objects (an action's cooldown, an
-- aura's) read directly, else through a curve of ours that hands their
-- value back as it is (a result is secret only when its curve is, the
-- API's documentation says); nil when both come back secret
---------------------------------------------------------------------------
local identity
local function Identity()
    if identity ~= nil then return identity end
    identity = false
    if C_CurveUtil and C_CurveUtil.CreateCurve and Enum.LuaCurveType then
        local ok, curve = pcall(function()
            local c = C_CurveUtil.CreateCurve()
            c:SetType(Enum.LuaCurveType.Linear)
            c:AddPoint(0, 0)
            c:AddPoint(86400, 86400)
            return c
        end)
        if ok then identity = curve end
    end
    return identity
end

local function Read(duration, get, evaluate)
    if not duration then return nil end
    local ok, value = pcall(duration[get], duration)
    if ok and not Secret(value) and type(value) == "number" then return value end
    local curve = Identity()
    if curve and duration[evaluate] then
        ok, value = pcall(duration[evaluate], duration, curve)
        if ok and not Secret(value) and type(value) == "number" then return value end
    end
end

-- A duration object's time left and whole length (either nil: secret)
local function DurationTimes(duration)
    return Read(duration, "GetRemainingDuration", "EvaluateRemainingDuration"),
        Read(duration, "GetTotalDuration", "EvaluateTotalDuration")
end

-- The icons' size: three fifths of the Cooldown Manager's
-- (HudLayout.lua), else of SIZE_FALLBACK
local ICON_SCALE = 0.6
local function Size()
    local HL = IN.HudLayout
    local size = HL and HL.CooldownIconSize and HL.CooldownIconSize()
    return math.floor((size or SIZE_FALLBACK) * ICON_SCALE + 0.5)
end

-- (an icon coming: from RISE over its place, sliding down, fading in; one
-- going: sliding up RISE, fading out)
local RISE = 24

---------------------------------------------------------------------------
-- A row of ours: its icons, placed each LAYOUT_EVERY, slid each frame.
-- source.Read(now): its entries ({ key, texture, left (nil: untimed),
-- color, count, effect, flash (0 to 1), Tooltip(owner) }); source.Lane():
-- its near and far x (screen units, near the middle first).
---------------------------------------------------------------------------
local LAYOUT_EVERY = 0.2

local function Timeline(name, source)
    -- (its icons by their entry's key; spare ones for the next)
    local T = { byKey = {}, spare = {}, since = LAYOUT_EVERY, dirty = true }
    local holder = CreateFrame("Frame", name, UIParent)
    holder:SetFrameStrata("LOW")
    holder:SetAllPoints()
    holder:EnableMouse(false)
    holder:Hide()
    T.holder = holder

    -- (its end by the middle: a black mark over the power line, in a
    -- frame above it)
    local endFrame = CreateFrame("Frame", nil, holder)
    endFrame:SetFrameStrata("MEDIUM")
    endFrame:SetSize(END_W, LINE_H)
    local endMark = endFrame:CreateTexture(nil, "OVERLAY")
    endMark:SetAllPoints()
    endMark:SetColorTexture(0, 0, 0, 1)

    local function NewIcon()
        local b = CreateFrame("Frame", nil, holder)
        b:EnableMouse(true)
        -- (as the game's buff frame's: the icon square, a flash over it)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.flash = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.flash:SetAllPoints()
        b.flash:SetColorTexture(1, 1, 1, 1)
        b.flash:SetBlendMode("ADD")
        b.flash:SetAlpha(0)
        b.time = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.time:SetPoint("TOP", b, "BOTTOM")
        b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        b.count:SetPoint("BOTTOMRIGHT", -2, 2)
        b.effect = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.effect:SetPoint("BOTTOM", b, "TOP", 0, 2)
        b.effect:SetWordWrap(false)
        -- (a cooldown's icon as the action bar's round tiles (GamepadBar.lua, the round style): the
        -- game's round slot's ground under it, its border over it, the picture cut round; sized in Fill)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAtlas("gamepad-actionbar-circleslot-bg")
        b.bg:SetPoint("CENTER")
        b.round = b:CreateMaskTexture()
        b.round:SetPoint("CENTER")
        b.round:SetAtlas("CircleMask")
        b.icon:AddMaskTexture(b.round)
        b.flash:AddMaskTexture(b.round)
        b.rim = b:CreateTexture(nil, "OVERLAY")
        b.rim:SetAtlas("gamepad-actionbar-circleslot-border-normal")
        b.rim:SetPoint("CENTER")
        -- (a cooldown's ring, as the spell diamonds' tiles': running down, coloured by the share left,
        -- beating each second, flashing as it comes ready; GamepadBar.lua's)
        local GB = IN.GamepadBar
        if GB and GB.Ring then b.ring = GB.Ring.New(b, 20) end
        b:SetScript("OnEnter", function(self)
            if not self.Tooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            pcall(self.Tooltip, GameTooltip)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        return b
    end

    -- (an icon shown or hidden; its fade)
    local function Parts(b, on) b:SetShown(on) end
    local function Fade(b, alpha) b:SetAlpha(alpha) end

    -- (the entries in a row from the near end, the soonest first, a row
    -- up past the far end)
    local function Layout(entries)
        local near, far = source.Lane()
        local size = Size()
        endFrame:ClearAllPoints()
        endFrame:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", near, 0)
        -- (shown with the line it's cut into: it peeks, PlayerHealth.lua)
        local lines = IN.PlayerHealth and IN.PlayerHealth.holder
        endFrame:SetAlpha(lines and lines:IsVisible() and lines:GetAlpha() or 0)
        local sign = far >= near and 1 or -1
        local per = math.max(1, math.floor((math.abs(far - near) + SPACING) / (size + SPACING)))
        for i, entry in ipairs(entries) do entry.slot = i end
        table.sort(entries, function(a, b)
            local la, lb = a.left or math.huge, b.left or math.huge
            if la ~= lb then return la < lb end
            return a.slot < b.slot
        end)
        for i, entry in ipairs(entries) do
            local row, column = math.floor((i - 1) / per), (i - 1) % per
            entry.x = near + sign * (size / 2 + column * (size + SPACING))
            entry.y = IN.BOTTOM + row * (size + ROW_GAP)
        end
        return size
    end

    local function Fill(entries, size)
        local seen = {}
        for _, entry in ipairs(entries) do
            local key = entry.key
            seen[key] = true
            local b = T.byKey[key]
            if not b or b.leaving then
                if not b then
                    b = table.remove(T.spare) or NewIcon()
                    T.byKey[key] = b
                    -- (coming: from over its place, unseen)
                    b.x, b.y, b.alpha = entry.x, entry.y + RISE, 0
                end
                b.leaving = false
                b:EnableMouse(true)
                Parts(b, true)
            end
            b:SetSize(size, size)
            pcall(b.icon.SetTexture, b.icon, entry.texture)
            local c = entry.color
            b.flash:SetVertexColor(c[1], c[2], c[3], 1)
            b.flash:SetAlpha(entry.flash or 0)
            b.time:SetText(entry.left and entry.left > 0 and Short(entry.left) or "")
            -- (under the icon, or (a cooldown's: no effect there) over it)
            b.time:ClearAllPoints()
            if entry.whole then
                -- (a cooldown's: under its round tile, in white)
                b.time:SetFontObject("GameFontHighlight")
                b.time:SetPoint("TOP", b, "BOTTOM", 0, -(size * 0.2 + 2))
            else
                b.time:SetFontObject("GameFontNormalSmall")
                if entry.timeOver then
                    b.time:SetPoint("BOTTOM", b, "TOP", 0, 1)
                else
                    b.time:SetPoint("TOP", b, "BOTTOM", 0, -1)
                end
            end
            b.count:SetText(entry.count or "")
            b.effect:SetText(entry.effect or "")
            b.effect:SetWidth(size + 40)
            b.Tooltip = entry.Tooltip
            -- (a cooldown's: its length and its end, for the ring, drawn each frame below; just come
            -- ready, the ring flashing out)
            b.whole = entry.whole
            b.endsAt = entry.left and GetTime() + entry.left or nil
            b.readyFade = entry.whole and entry.flash and (entry.flash / 0.6) or nil
            -- (the tile's visible side is 1.2 of its size, as the action bar's; its picture 0.94 of that)
            local side = size * 1.2
            b.bg:SetSize(side, side)
            b.rim:SetSize(size * 64 / 46, size * 64 / 46)
            b.round:SetSize(side * 0.94, side * 0.94)
            b.icon:ClearAllPoints()
            b.icon:SetPoint("CENTER")
            b.icon:SetSize(side * 0.94, side * 0.94)
            b.flash:ClearAllPoints()
            b.flash:SetPoint("CENTER")
            b.flash:SetSize(side * 0.94, side * 0.94)
            if b.ring then b.ring.r = side / 2 * 0.96 end
            b.wantX, b.wantY, b.wantAlpha = entry.x, entry.y, 1
        end
        -- (gone: sliding up and out)
        for key, b in pairs(T.byKey) do
            if not seen[key] and not b.leaving then
                b.leaving = true
                b:EnableMouse(false)
                b.wantY, b.wantAlpha = b.y + RISE, 0
            end
        end
    end

    -- The ring on a cooldown's icon each frame: running down (coloured by the share left, the line
    -- and the icon beating on each whole second), or just ready: the whole ring, green, flashing out
    function T.DrawRing(b)
        local GB, ring = IN.GamepadBar, b.ring
        if not (GB and GB.Ring and ring) then return end
        local R = GB.Ring
        local now = GetTime()
        if b.whole and b.endsAt and b.endsAt > now and b.whole > 0 then
            local left = b.endsAt - now
            local share = math.min(1, left / b.whole)
            local color = R.Color(share)
            local since = 1 - (left - math.floor(left))
            local beat = math.max(0, 1 - since / R.BEAT)
            local wave = 0.5 + 0.5 * math.cos(2 * math.pi * since)
            R.Draw(ring, share, color, nil, R.CIRCLE)
            ring:SetAlpha(R.BEAT_LOW + (1 - R.BEAT_LOW) * wave)
            ring:Show()
            b.flash:SetVertexColor(color[1], color[2], color[3], 1)
            b.flash:SetAlpha(R.BEAT_FLASH * beat)
            -- (greyed while it cools, as the action bar's tiles)
            b.icon:SetVertexColor(0.4, 0.4, 0.4)
        elseif b.readyFade and b.readyFade > 0 then
            b.icon:SetVertexColor(1, 1, 1)
            local color = R.Color(0)
            R.Draw(ring, 1, color, b.readyFade, R.CIRCLE)
            ring:SetAlpha(b.readyFade)
            ring:Show()
        elseif ring:IsShown() then
            b.icon:SetVertexColor(1, 1, 1)
            ring:Hide()
        end
    end

    IN.Script(holder, "OnUpdate", "BuffTimeline row", function(_, elapsed)
        T.since = T.since + elapsed
        if T.dirty or T.since >= LAYOUT_EVERY then
            T.dirty, T.since = false, 0
            -- (one failure stops the redraw instead of flooding the error handler every tick)
            local ok, err = pcall(function()
                local entries = source.Read(GetTime())
                Fill(entries, Layout(entries))
            end)
            if not ok and not T.failed then
                T.failed = true
                print("|cffff8800Improved Forever Immersion:|r timeline layout error: " .. tostring(err))
            end
        end
        local k = math.min(1, elapsed * SLIDE)
        for key, b in pairs(T.byKey) do
            b.x = b.x + (b.wantX - b.x) * k
            b.y = b.y + (b.wantY - b.y) * k
            b.alpha = b.alpha + (b.wantAlpha - b.alpha) * k
            T.DrawRing(b)
            if b.leaving and b.alpha < 0.02 then
                Parts(b, false)
                T.byKey[key] = nil
                T.spare[#T.spare + 1] = b
            else
                Fade(b, b.alpha)
                b:ClearAllPoints()
                b:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", b.x, b.y)
            end
        end
    end)

    function T.SetShown(on)
        if holder:IsShown() ~= on then
            holder:SetShown(on)
            T.dirty = true
        end
    end

    function T.IsShown() return holder:IsShown() end

    return T
end

---------------------------------------------------------------------------
-- In a fight the game keeps cooldowns' times secret; only your own casts
-- stay readable (UNIT_SPELLCAST_SUCCEEDED). So lengths are learnt out of
-- it, kept per character, and a cast in a fight starts its slot's timer.
-- (As ForeverCDM, Cooldown Master.)
---------------------------------------------------------------------------
local cdLengths = {}    -- (slot key: seconds)

IF.OnLogin(function()
    local learnt = IF.charDB.timelineLengths or {}
    IF.charDB.timelineLengths = learnt
    learnt.cd, learnt.aura = learnt.cd or {}, nil
    cdLengths = learnt.cd
end)

local function SpellName(id)
    local get = C_Spell and C_Spell.GetSpellName or GetSpellInfo
    local ok, name = pcall(get, id)
    if ok and type(name) == "string" and not Secret(name) then return name end
end

---------------------------------------------------------------------------
-- Left: your buffs and debuffs, the game's aura container. Each button
-- styled as ours as it's made (initializeFrame, in the game's own code:
-- only regions of the button's own, handed to it to fill: its icon, its
-- time left, its stacks; a debuff's ring and line tinted by its kind,
-- by the game too)
---------------------------------------------------------------------------
local GROUP_GAP = 12            -- (between the buffs and the debuffs)
local LINES = 3                 -- (the row's lines at most, wrapping upward)
local MAX_OVERLAP = 2 / 3       -- (of an icon, hidden under its neighbour at most)
local TIME_ROOM = 24            -- (an icon step narrower than this: neighbouring times, "59m", would overlap)

-- (the buttons' time texts, shown while the icons have room for them)
local times, timesShown = {}, true

local function StyleButton(b, harmful, size)
    b:SetSize(size, size)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()

    local time = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    time:SetPoint("BOTTOM", b, "TOP", 0, 1)
    time:SetShown(timesShown)
    times[#times + 1] = time
    local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    count:SetPoint("BOTTOMRIGHT", -2, 2)

    -- (the time running out as a sweep over the icon: the game's own cooldown fed by the game from
    -- the aura's duration, secret in a fight too; the ring's colours and beat need the numbers, which
    -- an aura's are not in a fight)
    local sweep = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    sweep:SetAllPoints()
    sweep:SetHideCountdownNumbers(true)
    sweep:SetDrawEdge(true)
    sweep:SetDrawBling(false)
    sweep:SetReverse(true)
    sweep:SetSwipeColor(0, 0, 0, 0.55)
    pcall(b.SetDurationCooldown, b, sweep)
    pcall(b.SetIcon, b, icon)
    UF.DurationText(b, time)
    pcall(b.SetApplicationCount, b, count)
    -- (the game's tooltip for the aura, over the icon: the row sits at the bottom)
    pcall(b.SetTooltipAnchorPoint, b, "ANCHOR_TOP")
    if harmful then
        -- (the game's debuff border, its kind's)
        local styles = Enum.CustomAuraButtonDispelTypeTextureStyle
        local border = b:CreateTexture(nil, "OVERLAY")
        border:SetPoint("CENTER")
        border:SetSize(size * BORDER_OUT, size * BORDER_OUT)
        pcall(b.AddDispelTypeTexture, b, border, {
            style = styles and styles.Border or 0,
            showWhenHarmful = true, showWithoutDispelType = true,
        })
    end
end

-- (the buffs' lane: after the minion card, else after the player frame, to the shown party cards,
-- else to a full party's row around the middle)
local function BuffLane()
    local PC = IN.PartyCards
    local start = (PC.MinionRight() or UF.PlayerRight() or 140) + START_GAP
    local stop = PC.RowLeft() or (UIParent:GetWidth() / 2 + (IN.Settings().partyX or 0) - PC.ROW_HALF)
    return start, math.max(start + 1, stop - MIDDLE_GAP)
end

-- (your buffs or debuffs now; the last count kept while the game keeps them from addons: a fight)
local auraCounts = { HELPFUL = 0, HARMFUL = 0 }
local function AuraCount(filter)
    local ok, ids = pcall(C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs, "player", filter)
    if ok and type(ids) == "table" and not Secret(#ids) then auraCounts[filter] = #ids end
    return auraCounts[filter]
end

-- The space between two icons: the normal one while every aura fits in LINES lines of the lane,
-- else less, down to icons overlapping (one line also holding the gap between the groups). The
-- row never drops an aura for room.
local function Spacing(width, size)
    local buffs, debuffs = AuraCount("HELPFUL"), AuraCount("HARMFUL")
    if buffs > 0 and debuffs > 0 then width = width - GROUP_GAP end
    local perLine = math.ceil((buffs + debuffs) / LINES)
    if perLine < 2 then return SPACING end
    local fit = math.floor((width - perLine * size) / (perLine - 1))
    return math.max(-math.floor(size * MAX_OVERLAP), math.min(SPACING, fit))
end

local function GroupLayout(spacing, size)
    return { elementSpacing = spacing, lineSpacing = ROW_GAP, groupSpacing = GROUP_GAP,
        elementWidth = size, elementHeight = size }
end

-- The container, made the first time it's shown (nil: this client has
-- none); its row's start, its icons' size and their spacing, kept (its
-- buttons are styled once, by the game's code)
local container, placedAt, builtSize, builtSpacing
local function Container()
    if container ~= nil then return container or nil end
    container = false
    if not (AuraContainerSortMethod and AuraContainerSortDirection) then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", "ImprovedForeverBuffList", UIParent, "CustomAuraContainerTemplate")
    if not (ok and c) then return nil end
    -- (the game's buff frame's strata: over what lies on the row, so the mouse reaches the game's own
    -- buttons and their tooltips (at LOW something took it first), under windows such as the bags)
    c:SetFrameStrata("MEDIUM")
    local size = Size()
    builtSize, builtSpacing = size, SPACING
    pcall(c.SetUnit, c, "player")
    -- (the game's order: your own first, then the soonest gone, the permanent last; laid out right
    -- to left, so the soonest gone sit nearest the middle, a full line wrapping onto one over it;
    -- no cap: the game makes buttons for the auras on you only)
    pcall(c.SetFlowLayoutAnchorPoint, c, "BOTTOMRIGHT")
    pcall(c.SetFlowLayoutGrowthDirection, c, AnchorUtil.FlowDirection.Left, AnchorUtil.FlowDirection.Up)
    local function Group(key, filter, harmful)
        pcall(c.AddAuraGroup, c, key, filter, {
            sortMethod = AuraContainerSortMethod.Expiration,
            sortDirection = AuraContainerSortDirection.Normal,
            layout = GroupLayout(SPACING, size),
            initializeFrame = function(b) StyleButton(b, harmful, size) end,
        })
    end
    -- (the debuffs first: right to left, nearest the middle)
    Group("debuffs", "HARMFUL", true)
    Group("buffs", "HELPFUL", false)
    c:Hide()
    container = c
    return c
end

-- (shown or not; its row placed: its bottom left at the lane's start
-- on IN.BOTTOM; its line width and spacing following the lane and the
-- auras on you, the game's line setter doing nothing while unchanged)
local function ShowBuffs(on)
    local c = (on or container) and Container()
    if not c then return end
    if on then
        local start, stop = BuffLane()
        local at = math.floor(start + 0.5)
        if at ~= placedAt then
            placedAt = at
            c:ClearAllPoints()
            c:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at, IN.BOTTOM)
        end
        local width = math.floor(stop - start)
        pcall(c.SetFlowLayoutMaximumLineSize, c, width)
        local spacing = Spacing(width, builtSize)
        if spacing ~= builtSpacing then
            builtSpacing = spacing
            pcall(c.SetAuraGroupLayout, c, "debuffs", GroupLayout(spacing, builtSize))
            pcall(c.SetAuraGroupLayout, c, "buffs", GroupLayout(spacing, builtSize))
            -- (ponytail: all hidden at once while the icons are too close, not per overlapping neighbour)
            local shown = builtSize + spacing >= TIME_ROOM
            if shown ~= timesShown then
                timesShown = shown
                for _, t in ipairs(times) do t:SetShown(shown) end
            end
        end
    end
    if c:IsShown() ~= on then
        c:SetShown(on)
        pcall(c.SetEnabled, c, on)
    end
end

---------------------------------------------------------------------------
-- /if bufftest: made-up buffs and debuffs in the row's place, to try its look and its tooltips without a
-- real aura on you; and what the real buttons hold, said in the chat. Again, or 60 seconds: gone.
---------------------------------------------------------------------------
local DEMO = {
    { name = "Mark of the Wild", icon = "Interface\\Icons\\Spell_Nature_Regeneration", left = 1800,
        text = "Increases armor, and all stats. (a made-up buff)" },
    { name = "Power Word: Fortitude", icon = "Interface\\Icons\\Spell_Holy_WordFortitude", left = 1800,
        text = "Increases Stamina. (a made-up buff)" },
    { name = "Rend", icon = "Interface\\Icons\\Ability_Gouge", left = 12, harmful = true,
        text = "Bleeding for damage. (a made-up debuff)" },
    { name = "Curse of Weakness", icon = "Interface\\Icons\\Spell_Shadow_CurseOfMannoroth", left = 45, harmful = true,
        text = "Reduces Strength. (a made-up debuff)" },
}
local demoFrames, demoUntil = {}, nil

local function DemoHide()
    demoUntil = nil
    for _, f in ipairs(demoFrames) do f:Hide() end
end

local function DemoShow()
    local size = Size()
    local x = BuffLane()
    local y = IN.BOTTOM + size
    local debuffs = false
    for i, d in ipairs(DEMO) do
        local f = demoFrames[i]
        if not f then
            f = CreateFrame("Frame", nil, UIParent)
            f:SetFrameStrata("LOW")
            f.icon = f:CreateTexture(nil, "ARTWORK")
            f.icon:SetAllPoints()
            f.time = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            f.time:SetPoint("BOTTOM", f, "TOP", 0, 1)
            f.border = f:CreateTexture(nil, "OVERLAY")
            f.border:SetPoint("CENTER")
            f.border:SetColorTexture(0.8, 0.1, 0.1, 0.9)
            f.border:SetDrawLayer("BACKGROUND", -1)
            f.hit = CreateFrame("Frame", nil, f)
            f.hit:SetAllPoints(f)
            f.hit:SetFrameStrata("HIGH")
            f.hit:SetFrameLevel(200)
            f.hit:EnableMouse(true)
            f.hit:SetScript("OnEnter", function(self)
                local data = self:GetParent().data
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(data.name)
                GameTooltip:AddLine(data.text, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            f.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
            demoFrames[i] = f
        end
        f.data = d
        if d.harmful and not debuffs then
            debuffs = true
            x = x + GROUP_GAP
        end
        f:SetSize(size, size)
        f.icon:SetTexture(d.icon)
        f.border:SetSize(size * BORDER_OUT, size * BORDER_OUT)
        f.border:SetShown(d.harmful and true or false)
        f.time:SetText(d.left >= 60 and (math.ceil(d.left / 60) .. "m") or (d.left .. "s"))
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        f:Show()
        x = x + size + SPACING
    end
    demoUntil = GetTime() + 60
end

-- (what the real container and its buttons hold: for finding why a tooltip doesn't show)
local function RealReport()
    local log = { date("%H:%M:%S") .. " buff row report" }
    IF.db.buffReport = log      -- (saved on /reload; cleared by /if bufftest off)
    -- (a line made of secret values is itself secret and ends the saved list: said as hidden)
    local function Print(text)
        if Secret(text) then text = "<hidden>" end
        log[#log + 1] = text
        IF.Print(text)
    end
    local function Safe(fn, ...)
        local ok, v = pcall(fn, ...)
        if not ok or Secret(v) then return "<hidden>" end
        return tostring(v)
    end
    local c = container
    if not c then return Print("buff row: no container (this client has none, or it was never shown)") end
    Print("buff row: container " .. Safe(c.IsShown, c) .. ", buttons " .. Safe(c.GetNumChildren, c))
    local first
    for i = 1, select("#", c:GetChildren()) do
        local b = select(i, c:GetChildren())
        if i <= 3 then
            first = first or b
            local hit = b.GetNumChildren and b:GetNumChildren() > 0 and select(1, b:GetChildren())
            Print(string.format("  %d: tooltip frame %s, icon %s, protected %s", i, hit and "yes" or "NO",
                b.tipIcon and Safe(b.tipIcon.GetTexture, b.tipIcon) or "none",
                Safe(b.IsProtected, b)))
        end
    end
    if first then
        local names = {}
        for k in pairs(first) do names[#names + 1] = tostring(k) end
        local mt = getmetatable(first)
        local idx = mt and mt.__index
        if type(idx) == "table" then
            for k in pairs(idx) do names[#names + 1] = "m:" .. tostring(k) end
        end
        table.sort(names)
        for i = 1, #names, 12 do
            Print("  members: " .. table.concat(names, ", ", i, math.min(i + 11, #names)))
        end
    end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    for i = 1, 5 do
        local ok, d = pcall(get, "player", i, "HELPFUL")
        if not ok or type(d) ~= "table" then break end
        Print("  aura " .. i .. ": icon " .. Safe(function() return d.icon end))
    end
end

-- /if mousefocus: the frames under the mouse, top first, said in the chat after 3 seconds (rest the mouse
-- over what doesn't answer, then read what really has it)
IF.AddCommand("mousefocus", function()
    IF.Print("mouse focus: in 3 seconds, keep the mouse still")
    C_Timer.After(3, function()
        local list = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
        if #list == 0 then return IF.Print("mouse focus: none") end
        for i, f in ipairs(list) do
            local name = f.GetName and f:GetName() or "?"
            local parent = f.GetParent and f:GetParent()
            local pname = parent and parent.GetName and parent:GetName() or "?"
            IF.Print(string.format("  %d: %s (parent %s) strata %s level %s", i, tostring(name), tostring(pname),
                tostring(f.GetFrameStrata and f:GetFrameStrata()), tostring(f.GetFrameLevel and f:GetFrameLevel())))
        end
    end)
end, ": which frame has the mouse after 3 seconds")

IF.AddCommand("bufftest", function()
    if demoUntil then
        DemoHide()
        IF.db.buffReport = nil
        IF.Print("buff test: off")
        return
    end
    DemoShow()
    RealReport()
    IF.Print("buff test: made-up buffs and debuffs shown for 60 seconds (hover them for a tooltip); /if bufftest again hides them")
end, ": made-up buffs and debuffs in the buff row, and what its real buttons hold")

IN.Watcher("buff demo", 1, function()
    if demoUntil and GetTime() > demoUntil then DemoHide() end
end)

---------------------------------------------------------------------------
-- Right: the cooldowns of the gamepad bar's slots (the crossbar's page
-- shown, every bar) and your on-use trinkets, while cooling; each as it
-- comes ready kept READY_FLASH seconds, flashing
---------------------------------------------------------------------------
local SLOTS = 32
local TRINKETS = { 13, 14 }
local ready = {}       -- (key: when it came ready)
local cooling = {}     -- (key: its entry while cooling, for its flash)

-- Its colour by its share left, as the spell diamonds' rings (Module.lua)
local function CooldownColor(f)
    local level = IN.LEVEL_COLORS
    if f > 0.75 then return level[4] end
    if f > 0.5 then return level[3] end
    if f > 0.25 then return level[2] end
    return level[1]
end

-- (a cooldown read whole: start, duration as numbers past the global
-- one, else nil)
local function Timed(start, duration)
    if Secret(start) or Secret(duration) then return nil end
    if type(start) ~= "number" or type(duration) ~= "number" or start <= 0 or duration <= GCD_MAX then return nil end
    return start, duration
end

-- Each gamepad slot's action, once each (by what it is): { key, storage }
local function PadSlots()
    local util = _G.GamepadActionBarBindingUtil
    local main = _G.GamepadMainActionBarFrame
    local unit = main and main.PageUnit
    local keys = not (main and main:IsVisible()) and _G.MainActionBar and _G.MainActionBar:IsVisible()
    if not keys and not (util and unit and unit.GetCurrentPage) then return {} end
    local page = not keys and unit:GetCurrentPage()
    local list, seen = {}, {}
    -- (the keyboard and mouse bar's: the game's main bar's buttons' actions)
    for slot = 1, keys and 12 or SLOTS do
        local ok, storage
        if keys then
            local native = _G["ActionButton" .. slot]
            ok, storage = true, native and native.action
        else
            ok, storage = pcall(util.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID, page, slot)
        end
        if ok and type(storage) == "number" then
            local got, kind, id = pcall(GetActionInfo, storage)
            if got and not Secret(kind) and not Secret(id) and kind and id then
                local key = kind .. ":" .. tostring(id)
                if not seen[key] then
                    seen[key] = true
                    list[#list + 1] = { key = key, storage = storage }
                end
            end
        end
    end
    return list
end

-- A slot's cooldown: start, duration (secret in a fight), and whether
-- it's running and on the global cooldown (never secret)
local function ActionCooldown(storage)
    if C_ActionBar and C_ActionBar.GetActionCooldown then
        local ok, info = pcall(C_ActionBar.GetActionCooldown, storage)
        if ok and type(info) == "table" then return info.startTime, info.duration, info.isActive, info.isOnGCD end
    elseif GetActionCooldown then
        local ok, start, duration = pcall(GetActionCooldown, storage)
        if ok then return start, duration end
    end
end

-- In a fight the game keeps cooldowns' times secret: ours kept instead.
-- A time read whole is kept (known) and its length learnt (cdLengths);
-- secret, your cast of its spell starts our own timer, its length the
-- learnt one (else its tooltip's, else the spell's base cooldown); one
-- not seen cast (isActive, not the global cooldown, still running past
-- GCD_MAX) from the moment it's seen running. Seen running, then not
-- (isActive, never secret): done. A trinket has no isActive: its use
-- seen in your casts instead.
local known = {}        -- (key: { start, duration })
local activeSince = {}  -- (key: when it was first seen running, secret)

-- A slot's spell: its own, its macro's, its item's use
local function SpellOf(storage)
    local ok, kind, id, subType = pcall(GetActionInfo, storage)
    if not ok or Secret(kind) or Secret(id) or Secret(subType) then return nil end
    if kind == "macro" then
        -- (a macro that casts a spell: the game gives that spell's ID already, not the macro's index)
        if subType ~= "spell" then id = GetMacroSpell and GetMacroSpell(id) or nil end
    elseif kind == "item" then
        local get = C_Item and C_Item.GetItemSpell or GetItemSpell
        id = get and select(2, get(id)) or nil
    elseif kind ~= "spell" then
        return nil
    end
    return not Secret(id) and type(id) == "number" and id or nil
end

-- (for your reach, PlayerCast.lua: the target header's range)
BT.PadSlots, BT.SpellOf = PadSlots, SpellOf

-- A slot's length from its tooltip ("8 sec cooldown", an item's "(2 Min
-- Cooldown)"), read once out of a fight
local RECASTS = {
    { _G.SPELL_RECAST_TIME_SEC or "%.2g sec cooldown", 1, true },
    { _G.SPELL_RECAST_TIME_MIN or "%.2g min cooldown", 60, true },
    { _G.SPELL_RECAST_TIME_HOURS or "%.2g hour cooldown", 3600, true },
    { _G.ITEM_COOLDOWN_TOTAL_SEC or "(%d Sec Cooldown)", 1 },
    { _G.ITEM_COOLDOWN_TOTAL_MIN or "(%d Min Cooldown)", 60 },
}
local function Escape(text)
    return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end
for _, recast in ipairs(RECASTS) do
    local head, tail = recast[1]:match("^(.-)%%[%.%d]*[gdf](.*)$")
    recast.pattern = head and ((recast[3] and "^" or "") .. Escape(head) .. "([%d%.,]+)" .. Escape(tail) .. (recast[3] and "$" or ""))
end

local tipTried = {}     -- (key: its tooltip read)
local function TooltipLength(key, storage)
    if tipTried[key] or IF.InCombat() or not (C_TooltipInfo and C_TooltipInfo.GetAction) then return end
    tipTried[key] = true
    local ok, data = pcall(C_TooltipInfo.GetAction, storage)
    if not (ok and type(data) == "table" and type(data.lines) == "table") then return end
    for _, line in ipairs(data.lines) do
        for _, text in ipairs({ line.leftText, line.rightText }) do
            if type(text) == "string" and not Secret(text) then
                for _, recast in ipairs(RECASTS) do
                    local number = recast.pattern and text:match(recast.pattern)
                    number = number and tonumber((number:gsub(",", ".")))
                    if number and number * recast[2] > GCD_MAX then
                        cdLengths[key] = cdLengths[key] or number * recast[2]
                        return
                    end
                end
            end
        end
    end
end

local function BaseLength(storage)
    local id = SpellOf(storage)
    if not (id and GetSpellBaseCooldown) then return nil end
    local ok, ms = pcall(GetSpellBaseCooldown, id)
    if not ok or Secret(ms) or type(ms) ~= "number" or ms <= GCD_MAX * 1000 then return nil end
    return ms / 1000
end

-- (a lockout no longer than this (the wand's or a ranged weapon's swing,
-- which the game reports on every spell, not as the global cooldown) is
-- shown only on a slot whose spell has a cooldown of its own, and not
-- while shooting: Shooting)
local LOCKOUT_MAX = 3

-- A slot's own cooldown length, known: learnt, from its tooltip, or its
-- spell's base one; nil for a spell with none
local function RealLength(key, storage)
    return cdLengths[key] or BaseLength(storage)
end

-- (an auto-repeat shot (a wand's Shoot, Auto Shot) running, or stopped
-- under LOCKOUT_MAX ago: its lockout, between shots, shows on every slot
-- as running, a potion's and Cannibalize's too; none of them then counts
-- as a cooldown not seen cast)
local repeating, repeatEnded = false, nil
local repeats = CreateFrame("Frame")
repeats:RegisterEvent("START_AUTOREPEAT_SPELL")
repeats:RegisterEvent("STOP_AUTOREPEAT_SPELL")
IN.Script(repeats, "OnEvent", "BuffTimeline repeats", function(_, event)
    repeating = event == "START_AUTOREPEAT_SPELL"
    if not repeating then repeatEnded = GetTime() end
end)
local function Shooting(now)
    return repeating or (repeatEnded ~= nil and now - repeatEnded < LOCKOUT_MAX)
end

-- A slot's cooldown now: start, duration (duration nil: running,
-- untimed), or nil (not cooling)
local function SlotCooldown(key, storage, now)
    local start, duration, active, onGCD = ActionCooldown(storage)
    local whole = Timed(start, duration)
    if whole and duration <= LOCKOUT_MAX and (Shooting(now) or not RealLength(key, storage)) then
        known[key], activeSince[key] = nil, nil
        return nil
    end
    if whole then
        known[key], cdLengths[key], activeSince[key] = { start, duration }, duration, nil
        return start, duration
    end
    if not (Secret(start) or Secret(duration)) then
        -- (read whole and not cooling (or only the global cooldown))
        known[key], activeSince[key] = nil, nil
        return nil
    end
    -- (secret: its duration object (the global cooldown left out), else
    -- kept from before, else our own timer)
    if C_ActionBar and C_ActionBar.GetActionCooldownDuration then
        local ok, object = pcall(C_ActionBar.GetActionCooldownDuration, storage, true)
        local left, total = DurationTimes(ok and object or nil)
        if left then
            if left <= 0 or (total and total <= GCD_MAX)
                or (total and total <= LOCKOUT_MAX and (Shooting(now) or not RealLength(key, storage))) then
                known[key], activeSince[key] = nil, nil
                return nil
            end
            total = total or cdLengths[key] or left
            known[key] = { now - (total - left), total }
            return known[key][1], total
        end
    end
    local was = known[key]
    -- (not running any more, once seen running: done early, or reset)
    if was and active == true then was.seen = true end
    if was and was.seen and active == false then
        known[key], activeSince[key] = nil, nil
        return nil
    end
    if was and was[2] and was[1] + was[2] > now then return was[1], was[2] end
    if active ~= true or onGCD == true then
        known[key], activeSince[key] = nil, nil
        return nil
    end
    -- (running, its times secret, not seen cast: only a spell with a
    -- cooldown of its own, and not while shooting; any other is the swing
    -- lockout)
    local length = RealLength(key, storage)
    if not length or Shooting(now) then
        activeSince[key] = nil
        return nil
    end
    activeSince[key] = activeSince[key] or now
    if now - activeSince[key] < GCD_MAX then return nil end
    known[key] = { activeSince[key], length }
    return activeSince[key], length
end

-- (your casts, readable in a fight: each slot of that spell (or another
-- rank of it) starts its timer, its length learnt; a trinket's use too)
local casts = CreateFrame("Frame")
casts:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
IN.Script(casts, "OnEvent", "BuffTimeline casts", function(_, _, _, _, spellID)
    if Secret(spellID) or type(spellID) ~= "number" then return end
    local now = GetTime()
    local name = SpellName(spellID)
    for _, slot in ipairs(PadSlots()) do
        local id = SpellOf(slot.storage)
        if id and (id == spellID or (name and SpellName(id) == name)) then
            local length = cdLengths[slot.key] or BaseLength(slot.storage)
            if length and length > GCD_MAX then
                known[slot.key], activeSince[slot.key] = { now, length }, nil
            end
        end
    end
    for _, inv in ipairs(TRINKETS) do
        local item = GetInventoryItemID("player", inv)
        local get = C_Item and C_Item.GetItemSpell or GetItemSpell
        local _, useID = item and get and get(item)
        if useID and not Secret(useID) and useID == spellID then
            local key = "inv:" .. inv
            known[key] = { now, cdLengths[key] }
        end
    end
end)

-- (the cooldowns' far end: before the spell diamonds and the recent loot, RecentLoot.lua)
local function CooldownsFar()
    local GB = IN.GamepadBar
    local left = GB and GB.Rect and GB.Rect()
    local far = left and (left / UIParent:GetEffectiveScale() - DIAMOND_GAP) or (UIParent:GetWidth() - 420)
    local loot = IN.RecentLoot and IN.RecentLoot.Left and IN.RecentLoot.Left()
    if loot then far = math.min(far, loot - LOOT_GAP) end
    return far
end

local cooldowns = Timeline("ImprovedForeverCooldownTimeline", {
    Lane = function()
        local near = IN.PartyCards.RightOfParty() + MIDDLE_GAP
        -- (the threat meter beside the party, ImprovedForever_Threat)
        local meter = IF.ThreatMeter and IF.ThreatMeter.LowRight()
        if meter then near = math.max(near, meter + MIDDLE_GAP) end
        return near, math.max(near + 1, CooldownsFar())
    end,
    Read = function(now)
        local entries = {}
        local found = {}
        local function Add(key, texture, start, duration, Tooltip)
            local left = duration and math.max(0, start + duration - now) or nil
            found[key] = true
            ready[key] = nil
            local entry = {
                key = key, texture = texture, left = left, whole = duration,
                color = left and CooldownColor(left / duration) or CooldownColor(1),
                timeOver = true, Tooltip = Tooltip,
            }
            cooling[key] = entry
            entries[#entries + 1] = entry
        end
        for _, slot in ipairs(PadSlots()) do
            local storage = slot.storage
            if not cdLengths[slot.key] then TooltipLength(slot.key, storage) end
            local start, duration = SlotCooldown(slot.key, storage, now)
            if start then
                Add(slot.key, GetActionTexture(storage), start, duration, function(tip) tip:SetAction(storage) end)
            end
        end
        for _, inv in ipairs(TRINKETS) do
            local key = "inv:" .. inv
            local ok, start, duration, enable = pcall(GetInventoryItemCooldown, "player", inv)
            local whole = ok and Timed(start, duration)
            if whole and not Secret(enable) and enable ~= 0 then
                known[key], cdLengths[key] = { start, duration }, duration
            elseif ok and not (Secret(start) or Secret(duration)) then
                known[key] = nil
            end
            local was = known[key]
            if was and (not was[2] or was[1] + was[2] > now) then
                Add(key, GetInventoryItemTexture("player", inv), was[1], was[2],
                    function(tip) tip:SetInventoryItem("player", inv) end)
            end
        end
        -- (just come ready: kept READY_FLASH, at the near end, flashing
        -- green; then gone)
        for key, entry in pairs(cooling) do
            if not found[key] then
                ready[key] = ready[key] or now
                local since = now - ready[key]
                if since < READY_FLASH then
                    entry.left = 0
                    entry.color = CooldownColor(0)
                    entry.flash = 0.6 * (1 - since / READY_FLASH)
                    entries[#entries + 1] = entry
                else
                    cooling[key], ready[key] = nil, nil
                end
            end
        end
        return entries
    end,
})

---------------------------------------------------------------------------
-- On / off: the game's own drawn at 0 (and their mouse taken) while ours
-- show; in Edit Mode the game's, to be moved; the game's buffs too while
-- the pad views them (its menu's View Buffs), its cursor going to its own
---------------------------------------------------------------------------
local function Viewing()
    local m = IF.Focus.Manager()
    local focused = m and m.isUIFocused and m.focusedFrame
    return focused ~= nil and (focused == _G.BuffFrame or focused == _G.DebuffFrame)
end

local function Watch()
    if not IF.db then return end
    local settings = IN.Settings()
    local edit = UF.EditMode()
    local buffsOn = settings.buffTimeline and not edit and not Viewing()
    local cooldownsOn = settings.cooldownTimeline and not edit
    for _, native in ipairs({ _G.BuffFrame, _G.DebuffFrame }) do
        IF.Focus.Fade(native, buffsOn)
        UF.Cover(native, buffsOn)
    end
    for _, native in ipairs({ _G.EssentialCooldownViewer, _G.UtilityCooldownViewer }) do
        IF.Focus.Fade(native, cooldownsOn)
        UF.Cover(native, cooldownsOn)
    end
    ShowBuffs(buffsOn and true or false)
    cooldowns.SetShown(cooldownsOn)
end

IN.Watcher("timelines", 0.2, Watch)

-- /if tlprobe: what the game keeps secret for the cooldowns, 10 s (into
-- the saved variables: /reload, then read ImprovedForeverDB.timelineProbe)
function BT.Probe()
    local log = { date("%H:%M:%S") .. " timeline probe, combat=" .. tostring(IF.InCombat()) }
    IF.db.timelineProbe = log
    IF.Print("timeline probe: 10 s; be in a fight with a cooldown running")
    local n = 0
    local ticker
    local function S(v) return Secret(v) and "<secret>" or tostring(v) end
    ticker = C_Timer.NewTicker(1, function()
        n = n + 1
        local line = { ("%.1f combat=%s"):format(GetTime() % 1000, tostring(IF.InCombat())) }
        -- (each slot cooling: what can be read; ours: what the timeline
        -- shows for it)
        for _, slot in ipairs(PadSlots()) do
            local start, duration, active, onGCD = ActionCooldown(slot.storage)
            if active == true then
                local was = known[slot.key]
                line[#line + 1] = ("%s start=%s dur=%s gcd=%s known=%s,%s since=%s length=%s base=%s"):format(slot.key,
                    S(start), S(duration), S(onGCD), S(was and was[1]), S(was and was[2]), S(activeSince[slot.key]),
                    S(cdLengths[slot.key]), S(BaseLength(slot.storage)))
            end
        end
        log[#log + 1] = table.concat(line, " | ")
        if n >= 10 then
            ticker:Cancel()
            IF.Print("timeline probe done: " .. #log .. " lines; /reload to save them")
        end
    end)
end

function BT.Apply()
    cooldowns.dirty = true
    Watch()
end

-- The cooldowns' first row, for the threat meter (ImprovedForever_Threat):
-- its far end, an icon's width with the space after it, its top (the
-- effect over it included); nil while hidden
function BT.CooldownRow()
    if not cooldowns.IsShown() then return nil end
    local size = Size()
    return CooldownsFar(), size + SPACING, IN.BOTTOM + size + ROW_GAP
end
