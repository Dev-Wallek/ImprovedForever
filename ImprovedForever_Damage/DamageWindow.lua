-- The Damage window: your fights down the left, in groups by enemy, day, week
-- or level (D-pad left / right; how many fights, the damage a second) or each
-- fight on its own (the enemy, your level, the damage a second; a gold star on
-- the best fight against that enemy). A opens a group's fights, B goes back, X
-- picks the type of enemy. The picked group or fight on the right, in two
-- views: Done, your spells and your damage a second against the best one;
-- Taken, the attackers, each with its spells below it; a group's fights below
-- them. Y turns it to the journey: damage a second at each level from 1 to 60.
local IF = ImprovedForever
local D = IF.Damage
local UI = IF.UI

local SIDE_W, ROWS, GAP, MARGIN, TOP, PAD = 270, 12, 10, 16, 34, 14
local LIST_H = 38 + ROWS * 30
local W = 780
local H = TOP + LIST_H + MARGIN
local RIGHT_W = W - 2 * MARGIN - SIDE_W - GAP
local BAR_W = RIGHT_W - 2 * PAD - 90
local SPELL_ROWS, SPELL_H, SPELL_Y = 10, 24, 134
local TAB_W, TAB_GAP = 62, 4
local LEVELS, COL, COL_GAP = 60, 11, 1
local GOLD = "|cffffd100"
local MAX_LEVEL_LABELS = { [1] = true, [10] = true, [20] = true, [30] = true, [40] = true, [50] = true, [60] = true }

local GROUPINGS = { "enemy", "day", "week", "level", "fight" }
local GROUPING_TITLES = { enemy = "By enemy", day = "By day", week = "By week", level = "By level", fight = "Each fight" }
local ENEMY_TYPES = { "normal", "elite", "boss" }

-- (open: the key of the group whose fights are listed; enemyType: nil lists all.
-- The grouping is kept in IF.db.damageGroup)
local view = { journey = false, sel = 1, top = 1, focus = "ours", tab = "done" }
D.Window = view

local function Num(n)
    n = math.floor(n + 0.5)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

local win = UI.Window("ImprovedForeverDamage", W, H, true)
win:SetTitle("Damage")

---------------------------------------------------------------------------
-- What's listed: the groups, or single fights
---------------------------------------------------------------------------
local function Grouping() return IF.db.damageGroup or "enemy" end

local function Groups() return D.Groups(Grouping(), view.tab, view.enemyType) end

-- The group whose fights are listed (each fight on its own: the one with them all), or nil
local function OpenGroup()
    if Grouping() == "fight" then return Groups()[1] or { fights = {} } end
    for _, g in ipairs(Groups()) do
        -- (a level with only folded sums has no fights to list)
        if g.key == view.open and g.fights[1] then return g end
    end
end

local function Items()
    local g = OpenGroup()
    return g and g.fights or Groups(), g ~= nil
end

-- Changes what's listed: the picked group or fight stays picked where it is
-- still listed (or the one `fn` returns), a group no longer listed is left
local function Change(fn)
    local picked = Items()[view.sel]
    picked = picked and (picked.line or picked.key)
    picked = fn() or picked
    -- (left: the group itself is picked, where it is still listed)
    if view.open and not OpenGroup() then picked, view.open = view.open, nil end
    view.top, view.sel = 1, 1
    for i, e in ipairs((Items())) do
        if (e.line or e.key) == picked then view.sel = i end
    end
    view:Render()
end

local function StepGrouping(by)
    Change(function()
        local at = 1
        for i, key in ipairs(GROUPINGS) do if key == Grouping() then at = i end end
        view.open = nil
        IF.db.damageGroup = GROUPINGS[(at - 1 + by) % #GROUPINGS + 1]
    end)
end

local function StepType()
    Change(function()
        local at = 0
        for i, key in ipairs(ENEMY_TYPES) do if key == view.enemyType then at = i end end
        view.enemyType = ENEMY_TYPES[at + 1]
    end)
end

-- The picked group, when it has single fights to open
local function Openable()
    local items, single = Items()
    local g = not single and items[view.sel]
    return g and #g.fights > 0 and g or nil
end

local function Open()
    local g = Openable()
    if g then Change(function() view.open = g.key end) end
end

local function Close()
    Change(function()
        local key = view.open
        view.open = nil
        return key
    end)
end

---------------------------------------------------------------------------
-- The list, down the left
---------------------------------------------------------------------------
local list = UI.SideList(win, SIDE_W, ROWS, function(index)
    view.sel, view.top = index, 1
    view:Render()
end)
list:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
list:SetHeight(LIST_H)
list:EnableMouseWheel(true)
-- (its title between the two arrows)
list.title:SetWidth(SIDE_W - 2 * 32)
list.title:SetWordWrap(false)
-- The mouse's way through the groupings: an arrow at each end of the title
local arrows = {}
for i, by in ipairs({ -1, 1 }) do
    local arrow = CreateFrame("Button", nil, list)
    arrow:SetSize(24, 24)
    arrow:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", i == 1 and 6 or -6, -4)
    arrow.text = arrow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow.text:SetPoint("CENTER")
    arrow.text:SetText(i == 1 and "<" or ">")
    arrow:SetScript("OnClick", function() StepGrouping(by) end)
    arrows[i] = arrow
end

---------------------------------------------------------------------------
-- The picked group or fight, on the right
---------------------------------------------------------------------------
local right = UI.Panel(win, 0.4)
right:SetSize(RIGHT_W, LIST_H)
right:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP, 0)
right:EnableMouseWheel(true)

local function Text(parent, font, x, y)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetPoint("TOPLEFT", x, y)
    t:SetJustifyH("LEFT")
    t:SetWordWrap(false)
    return t
end

local head = Text(right, "GameFontNormalLarge", PAD, -12)
head:SetWidth(RIGHT_W - 2 * PAD - 2 * TAB_W - TAB_GAP - 8)
local sub = Text(right, "GameFontHighlight", PAD, -36)
sub:SetWidth(RIGHT_W - 2 * PAD)
local vs = Text(right, "GameFontNormal", PAD, -62)
vs:SetWidth(RIGHT_W - 2 * PAD)

local bars = {}
for i = 1, 2 do
    local bar = right:CreateTexture(nil, "ARTWORK")
    bar:SetHeight(12)
    bar:SetPoint("TOPLEFT", PAD, -62 - 8 - i * 18)
    local value = Text(right, "GameFontHighlightSmall", PAD + BAR_W + 8, -62 - 8 - i * 18)
    value:SetWidth(82)
    bars[i] = { bar = bar, value = value }
end
-- (the best one's place on the fight's own bar)
local mark = right:CreateTexture(nil, "OVERLAY")
mark:SetSize(2, 16)
mark:SetColorTexture(1, 0.82, 0, 1)

local spellsTitle = Text(right, "GameFontNormal", PAD, -116)
spellsTitle:SetWidth(RIGHT_W - 2 * PAD)

-- The views' tabs, top right of the panel: LB / RB (or a click) switch them
local function SetTab(key)
    Change(function() view.tab = key end)
end
local tabs = {}
for i, key in ipairs({ "done", "taken" }) do
    local tab = CreateFrame("Button", nil, right)
    tab:SetSize(TAB_W, 20)
    tab:SetPoint("TOPRIGHT", right, "TOPRIGHT", -PAD - (2 - i) * (TAB_W + TAB_GAP), -10)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tab.text:SetPoint("CENTER")
    tab.text:SetText(key == "done" and "Done" or "Taken")
    tab:SetScript("OnClick", function() SetTab(key) end)
    tabs[key] = tab
end

local function SpellName(e)
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(e.spell)
    if not name and GetSpellInfo then name = GetSpellInfo(e.spell) end
    return (name or ("Spell " .. tostring(e.spell))) .. (e.pet and (" (" .. e.pet .. ")") or "")
end

local rows = {}
for i = 1, SPELL_ROWS do
    local r = CreateFrame("Frame", nil, right)
    r:SetSize(RIGHT_W - 2 * PAD, SPELL_H)
    r:SetPoint("TOPLEFT", PAD, -(SPELL_Y + (i - 1) * SPELL_H))
    r:EnableMouse(true)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("LEFT")
    r.name:SetWidth(200)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.bar = r:CreateTexture(nil, "ARTWORK")
    r.bar:SetHeight(8)
    r.bar:SetPoint("LEFT", 206, 0)
    r.bar:SetColorTexture(0.35, 0.6, 0.9, 1)
    r.value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.value:SetPoint("RIGHT")
    r.value:SetJustifyH("RIGHT")
    r:SetScript("OnEnter", function(self)
        if not self.spell then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.spell) then GameTooltip:SetText(self.name:GetText()) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
end

---------------------------------------------------------------------------
-- The journey: damage a second by level
---------------------------------------------------------------------------
local chart = UI.Panel(win, 0.4)
chart:SetSize(W - 2 * MARGIN, LIST_H)
chart:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
chart:Hide()
local chartTitle = Text(chart, "GameFontNormal", PAD, -12)
chartTitle:SetWidth(W - 2 * MARGIN - 2 * PAD)
local BAR_AREA = LIST_H - 44 - 30
local CHART_X = (W - 2 * MARGIN - LEVELS * (COL + COL_GAP)) / 2
local cols = {}
for level = 1, LEVELS do
    local c = CreateFrame("Button", nil, chart)
    c:SetSize(COL, BAR_AREA)
    c:SetPoint("BOTTOMLEFT", CHART_X + (level - 1) * (COL + COL_GAP), 30)
    c.level = level
    c.bar = c:CreateTexture(nil, "ARTWORK")
    c.bar:SetPoint("BOTTOMLEFT")
    c.bar:SetWidth(COL)
    c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local rate = self.rate
        GameTooltip:SetText(("Level %d: %s"):format(self.level, rate and (Num(rate) .. " damage a second") or "no fights"))
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if MAX_LEVEL_LABELS[level] then
        local t = chart:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetPoint("BOTTOM", c, "BOTTOM", 0, -16)
        t:SetText(level)
    end
    cols[level] = c
end

---------------------------------------------------------------------------
-- What's shown
---------------------------------------------------------------------------
local legend = IF.InputLegend(win)
legend:SetPoint("TOP", win, "BOTTOM", 0, -4)
legend:SetFrameLevel(win:GetFrameLevel() + 5)
local switch

local function SetBar(b, rate, scale, r, g, bl, label)
    b.bar:SetColorTexture(r, g, bl, 1)
    b.bar:SetWidth(math.max(1, BAR_W * rate / scale))
    b.value:SetText(label)
    b.bar:Show()
    b.value:Show()
end

-- The damage taken: a heading per attacker { heading, d }, its spells below it
local function TakenRows(attackers, total)
    local out = {}
    for _, a in ipairs(attackers) do
        out[#out + 1] = { heading = a.name, d = a.d }
        for _, e in ipairs(D.Top(a.list, math.huge)) do
            e.share, e.indent = e.d / total, 14
            out[#out + 1] = e
        end
    end
    return out
end

-- The shown view's damage a second of a fight or a group, "-" where it says nothing
local function RateText(f)
    local rate
    if view.tab == "taken" then rate = f.s > 0 and f.dt / f.s or nil else rate = D.Rate(f) end
    return rate and Num(rate) or "-"
end

local function When(f) return date("%d %b %H:%M", f.time) end

local function Count(n, what) return ("%s %s%s"):format(Num(n), what, n == 1 and "" or "s") end

-- The rows of what's shown: spells (D.Top's), headings { heading, d } and a
-- group's fights { fight }
local function ShowRows(spells, what)
    view.scrolls = #spells > SPELL_ROWS
    view.top = math.max(1, math.min(view.top, #spells - SPELL_ROWS + 1))
    spellsTitle:SetText(#spells > SPELL_ROWS and ("%s %d-%d of %d"):format(what, view.top,
        math.min(#spells, view.top + SPELL_ROWS - 1), #spells) or what)
    for i, r in ipairs(rows) do
        local e = spells[view.top + i - 1]
        r:SetShown(e ~= nil)
        if e then
            -- (a heading and a fight: no bar, the name has the bar's room too)
            local indent = e.indent or 0
            r.spell = e.spell
            r.name:SetPoint("LEFT", indent, 0)
            r.name:SetWidth(e.spell and 200 - indent or 320 - indent)
            r.bar:SetShown(e.spell ~= nil)
            if e.heading then
                r.name:SetText(GOLD .. e.heading .. "|r")
                r.value:SetText(GOLD .. Num(e.d) .. "|r")
            elseif e.fight then
                r.name:SetText(When(e.fight) .. "   " .. D.EnemyName(e.fight))
                r.value:SetText(("L%d   %s"):format(e.fight.level or 0, RateText(e.fight)))
            else
                r.name:SetText(SpellName(e))
                r.bar:SetWidth(math.max(1, 120 * e.share))
                r.value:SetText(("%s (%d%%)"):format(Num(e.d), math.floor(e.share * 100 + 0.5)))
            end
        end
    end
end

-- A rate against the best one: a bar each, the best one's place marked on the first
local function Compare(rate, bestRate)
    local top = math.max(rate, bestRate)
    SetBar(bars[1], rate, top, 0.35, 0.6, 0.9, Num(rate) .. " /s")
    SetBar(bars[2], bestRate, top, 1, 0.82, 0, Num(bestRate) .. " /s")
    mark:ClearAllPoints()
    mark:SetPoint("TOPLEFT", right, "TOPLEFT", PAD + BAR_W * bestRate / top, -62 - 8 - 18 + 2)
    mark:Show()
end

-- The list's rows: { label, right }
local function Entries(items, single)
    local entries = {}
    -- (an enemy's fights all have its name: their time tells them apart)
    local byTime = single and Grouping() == "enemy"
    for i, e in ipairs(items) do
        if single then
            local best = view.tab == "done" and D.Best(e.id)
            entries[i] = { label = (best and best.line == e.line and (GOLD .. "*|r ") or "") .. (byTime and When(e) or D.EnemyName(e)),
                right = ("L%d   %s"):format(e.level or 0, RateText(e)) }
        else
            entries[i] = { label = e.label, right = ("%sx   %s"):format(Num(e.n), RateText(e)) }
        end
    end
    return entries
end

local function RenderList(items, single)
    local entries = Entries(items, single)
    if #entries == 0 then entries[1] = { header = view.enemyType and "No such fights" or "No fights yet" } end
    local pad = IF.Input.Pad()
    local title = view.open and OpenGroup().label or GROUPING_TITLES[Grouping()]
    if view.enemyType then title = title .. " - " .. view.enemyType end
    list:Render((pad and (IF.GlyphText("DPAD_LR", 18) .. " ") or "") .. title, entries, view.sel, view.focus ~= "window")
    for _, arrow in ipairs(arrows) do arrow:SetShown(not pad) end
end

local function RenderGroup(g)
    head:SetText(g.label)
    local taken, rate = view.tab == "taken", RateText(g)
    local length = g.s < 60 and ("%.1f s"):format(g.s) or Num(g.s / 60) .. " min"
    sub:SetText(("%s  -  %s  -  %s %s"):format(Count(g.n, "fight"), length, Num(taken and g.dt or g.d), taken and "taken" or "damage"))
    local shown
    if taken then
        vs:SetText(("Taken a second: %s"):format(rate))
        shown = TakenRows(D.Attackers(g), g.dt)
    else
        if g.best then
            vs:SetText("All of them together against the best fight")
            Compare(D.Rate(g), D.Rate(g.best))
        else
            -- (short fights together can have a rate with none of them a best one)
            vs:SetText(D.Rate(g) and ("Damage a second: %s"):format(rate) or "Too short for a damage a second.")
        end
        shown = D.Top(g.i, math.huge)
    end
    if #g.fights > 0 then shown[#shown + 1] = { heading = "Fights", d = #g.fights } end
    for _, f in ipairs(g.fights) do shown[#shown + 1] = { fight = f } end
    ShowRows(shown, taken and "Taken, fights" or "Spells, fights")
end

local function RenderFight(f)
    head:SetText(("%s  (level %d)"):format(D.EnemyName(f), f.level or 0))
    if view.tab == "taken" then
        local attackers = D.Attackers(f)
        sub:SetText(("%s  -  %.1f s  -  %s taken"):format(When(f), f.s, Num(f.dt)))
        vs:SetText(("Taken in total: %s from %s"):format(Num(f.dt), Count(#attackers, "attacker")))
        return ShowRows(TakenRows(attackers, f.dt), "Taken")
    end
    local rate = D.Rate(f)
    sub:SetText(("%s  -  %.1f s  -  %s damage"):format(When(f), f.s, Num(f.d)))
    local best = D.Best(f.id)
    if not rate then
        vs:SetText(f.d == 0 and "No damage dealt." or "Too short for a damage a second.")
    elseif not f.id then
        vs:SetText("Enemy unknown: no best fight to compare.")
        SetBar(bars[1], rate, rate, 0.35, 0.6, 0.9, Num(rate) .. " /s")
    elseif best.line == f.line then
        vs:SetText(GOLD .. "Your best fight against it|r")
        SetBar(bars[1], rate, rate, 1, 0.82, 0, Num(rate) .. " /s")
    else
        vs:SetText("This fight against your best")
        Compare(rate, D.Rate(best))
    end
    ShowRows(D.Top(f.i, math.huge), "Spells")
end

local function RenderPicked(e, single)
    for _, b in ipairs(bars) do b.bar:Hide() b.value:Hide() end
    mark:Hide()
    for _, r in ipairs(rows) do r:Hide() end
    if e then return (single and RenderFight or RenderGroup)(e) end
    head:SetText(view.enemyType and "No such fights" or "Nothing fought yet")
    sub:SetText(view.enemyType and "None against this type of enemy." or "Your fights show here once they are over.")
    vs:SetText("")
    spellsTitle:SetText("")
end

local function RenderJourney()
    local journey, top, n = D.Journey(), 0, 0
    for _, rates in pairs(journey) do
        if rates.d then
            top = math.max(top, rates.d)
            n = n + 1
        end
    end
    chartTitle:SetText(n > 0 and ("Damage a second by level (best %s)"):format(Num(top)) or "No fights yet")
    for level, c in ipairs(cols) do
        local rate = journey[level] and journey[level].d
        c.rate = rate
        c.bar:SetHeight(rate and math.max(2, BAR_AREA * rate / top) or 1)
        if rate then c.bar:SetColorTexture(0.35, 0.6, 0.9, 1) else c.bar:SetColorTexture(1, 1, 1, 0.2) end
    end
end

function view:Render()
    if not win:IsShown() then return end
    local pad = IF.Input.Pad()
    local focused = self.focus ~= "window"
    IF.Focus.Glow(win, focused and pad)
    list:SetShown(not self.journey)
    right:SetShown(not self.journey)
    chart:SetShown(self.journey)
    for key, tab in pairs(tabs) do
        local on = self.tab == key
        tab.text:SetTextColor(on and 1 or 0.6, on and 0.82 or 0.6, on and 0 or 0.6)
    end
    if self.open and not OpenGroup() then self.open = nil end
    local items, single = Items()
    self.count = #items
    self.sel = math.max(1, math.min(self.sel, #items))
    self.scrolls = false
    if self.journey then
        RenderJourney()
    else
        RenderList(items, single)
        RenderPicked(items[self.sel], single)
    end
    self.Sticks(focused and pad and not self.journey and self.scrolls)
    -- (with the mouse: its buttons, whichever window has the pad)
    if focused or not pad then
        local defs = {}
        if not self.journey then
            defs[#defs + 1] = { glyph = "DPAD_UD", text = "Choose" }
            if Openable() then defs[#defs + 1] = { "PAD1", "A", "Open" } end
            if self.scrolls then defs[#defs + 1] = { "PADRSTICK", "RS", "Scroll" } end
            defs[#defs + 1] = { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "View" }
            defs[#defs + 1] = { "PAD3", "X", "Enemy type" }
        end
        defs[#defs + 1] = { "PAD4", "Y", self.journey and "Fights" or "Journey" }
        local hint = switch and switch:Hint()
        if hint then defs[#defs + 1] = hint end
        defs[#defs + 1] = { "PAD2", "B", self.open and not self.journey and "Back" or "Close" }
        legend:Set(defs)
    else
        legend:Set(nil)
    end
end

local function Move(by)
    view.sel = math.max(1, math.min(view.count or 0, view.sel + by))
    view.top = 1
    view:Render()
end

local function Scroll(by)
    view.top = math.max(1, view.top + by)
    view:Render()
end

list:SetScript("OnMouseWheel", function(_, delta) Move(delta > 0 and -1 or 1) end)
right:SetScript("OnMouseWheel", function(_, delta) Scroll(delta > 0 and -1 or 1) end)

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT", PAD1 = "A", PAD2 = "B",
    PAD3 = "X", PAD4 = "Y", PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local function Press(name, down)
    -- (B on its release: closing on the press hands the release to the window under it)
    if name == "B" then
        if down then return end
        if view.open and not view.journey then return Close() end
        return win:Hide()
    end
    if not down then return end
    if name == "Y" then
        view.journey = not view.journey
        return view:Render()
    elseif name == "LT" or name == "RT" then return switch:Press(name)
    elseif view.journey then return
    elseif name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
    elseif name == "LEFT" then StepGrouping(-1)
    elseif name == "RIGHT" then StepGrouping(1)
    elseif name == "A" then Open()
    elseif name == "X" then StepType()
    elseif name == "LB" or name == "RB" then SetTab(view.tab == "done" and "taken" or "done")
    end
end

local pad = UI.PadControls(win, KEYS, Press, function() win:Hide() end)
legend:SetPress(pad.catcher)
-- (with the mouse its buttons sit under the window, not over its content)
legend.row:ClearAllPoints()
legend.row:SetPoint("TOPRIGHT", win, "BOTTOMRIGHT", 0, -4)
IF.Focus.EscapeClose(win)
IF.Focus.Dock(win)

-- The sticks are taken only while the window has the pad and has spells to scroll
-- (Render sets them): the right one scrolls, the character and camera stay still
view.Sticks = function(on)
    if pad.catcher.EnableGamePadStick then pad.catcher:EnableGamePadStick(on and true or false) end
end

-- The pad's enable: its buttons (the sticks go off with it; Render turns them on)
local function Pads(on)
    pad:Set(on)
    if not on then view.Sticks(false) end
end
pad.catcher:SetScript("OnGamePadStick", function(_, stick, _, y)
    if (stick ~= "Right" and stick ~= "Camera") or view.journey or not y or math.abs(y) < 0.5 then return end
    local now = GetTime()
    if now - (view.stickAt or 0) < 0.2 then return end
    view.stickAt = now
    Scroll(y > 0 and -1 or 1)
end)

switch = IF.Focus.Switch(win, {
    onChange = function(focus)
        local ours = focus == "ours"
        view.focus = ours and "ours" or "window"
        Pads(ours)
        view:Render()
    end,
})

win:SetScript("OnUpdate", function() switch:Update() end)
IF.Input.OnChange(function() view:Render() end)
win:SetScript("OnHide", function()
    view.focus = "ours"
    switch.focus = "ours"
    Pads(false)
    PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
end)
win:RegisterEvent("PLAYER_REGEN_DISABLED")
win:SetScript("OnEvent", function() win:Hide() end)

function D.Open()
    if IF.InCombat() then return IF.Print("Not in combat.") end
    view.sel, view.top, view.focus, view.open, view.enemyType = 1, 1, "ours", nil, nil
    switch:Take()
    if not win:IsShown() then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    win:Show()
    Pads(true)
    view:Render()
end

function D.Toggle()
    if win:IsShown() then return win:Hide() end
    D.Open()
end
-- (its button: a wheel's slot, a press, a corner opens it: Actions.lua)
IF.Actions.PressButton("ImprovedForeverDamageToggle", function() D.Toggle() end)

-- The hotkey it had goes on as its action at login (Override.lua)
IF.OnLogin(function()
    IF.Override.Adopt("damage", IF.db.damageKey, "damage")
    IF.db.damageKey = nil
end)
