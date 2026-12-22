-- The Damage window: your fights down the left, in groups by enemy, day, week
-- or level (D-pad left / right) or each fight on its own (a gold star on the
-- best fight against that enemy), each with the damage done, the damage taken
-- and the healing a second, a bar behind it for its damage done against the
-- list's highest. A opens a group's fights, B goes back, X picks the type of
-- enemy. The picked group or fight on the right, in sections of their own
-- colour (LB / RB jump between them): the damage done by spell, the damage
-- taken by attacker and spell, the healing by spell; below them a group's fights.
-- Y turns it to the journey: damage a second at each level from 1 to 60.
local IF = ImprovedForever
local D = IF.Damage
local UI = IF.UI

local SIDE_W, ROWS, GAP, MARGIN, TOP, PAD = 300, 12, 10, 16, 34, 14
local LIST_H = 38 + UI.COLUMNS_H + ROWS * 30
local W = 810
local H = TOP + LIST_H + MARGIN
local RIGHT_W = W - 2 * MARGIN - SIDE_W - GAP
local INNER_W = RIGHT_W - 2 * PAD
-- (the sections' rows, their number columns from the right; the level: a fight's only)
local ROW_Y, PICKED_ROWS, ROW_H, ICON = 60, 14, 24, 18
local SHARE_W, RATE_W, SUM_W, LEVEL_W = 46, 54, 70, 40
local NAME_W = INNER_W - SHARE_W - RATE_W - SUM_W - 8
local LEVELS, COL, COL_GAP = 60, 11, 1
local GOLD = "|cffffd100"
-- The three kinds: the bars' colour, the texts' lighter one
local DONE = { name = "Done", sum = "Damage", rate = "DPS", color = { 0.35, 0.6, 0.9 }, code = "|cff8cc8ff" }
local TAKEN = { name = "Taken", sum = "Taken", rate = "a sec.", color = { 0.9, 0.3, 0.25 }, code = "|cffff8c80" }
local HEALING = { name = "Healing", sum = "Healed", rate = "a sec.", color = { 0.3, 0.75, 0.35 }, code = "|cff8ce699" }
local FIGHTS = { color = { 0.8, 0.65, 0.2 }, code = GOLD }
local MAX_LEVEL_LABELS = { [1] = true, [10] = true, [20] = true, [30] = true, [40] = true, [50] = true, [60] = true }

local GROUPINGS = { "enemy", "day", "week", "level", "fight" }
local GROUPING_TITLES = { enemy = "By enemy", day = "By day", week = "By week", level = "By level", fight = "Each fight" }
local GROUPING_HEADS = { enemy = "Enemy", day = "Day", week = "Week", level = "Level", fight = "Fight" }
local ENEMY_TYPES = { "normal", "elite", "boss" }

-- (open: the key of the group whose fights are listed; enemyType: nil lists all.
-- The grouping is kept in IF.db.damageGroup)
local view = { journey = false, sel = 1, top = 1, focus = "ours" }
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

local function Groups() return D.Groups(Grouping(), view.enemyType) end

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
end, { 42, 42, 42 })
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
head:SetWidth(INNER_W)
local sub = Text(right, "GameFontHighlight", PAD, -36)
sub:SetWidth(INNER_W)

local function SpellName(e)
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(e.spell)
    if not name and GetSpellInfo then name = GetSpellInfo(e.spell) end
    return (name or ("Spell " .. tostring(e.spell))) .. (e.pet and (" (" .. e.pet .. ")") or "")
end

local function SpellIcon(e)
    local get = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
    return get and get(e.spell) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local rows = {}
for i = 1, PICKED_ROWS do
    local r = CreateFrame("Frame", nil, right)
    r:SetSize(INNER_W, ROW_H)
    r:SetPoint("TOPLEFT", PAD, -(ROW_Y + (i - 1) * ROW_H))
    r:EnableMouse(true)
    local function Column(x, width)
        local t = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetPoint("RIGHT", x, 0)
        t:SetWidth(width)
        t:SetJustifyH("RIGHT")
        t:SetWordWrap(false)
        return t
    end
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    -- (the texts of an entry's cells, in their order)
    r.cells = { r.name, Column(-SHARE_W - RATE_W, SUM_W), Column(-SHARE_W, RATE_W), Column(-4, SHARE_W - 4),
        Column(-SHARE_W - RATE_W - SUM_W, LEVEL_W) }
    r.line = UI.HeadLine(r, 0, -ROW_H + 2)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.bar = r:CreateTexture(nil, "BACKGROUND")
    r.bar:SetHeight(ICON)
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

-- The healing or the damage taken a second (`sum` over all the seconds of a
-- fight or a group), nil where there is none; D.Rate gives the damage done's
local function PerSecond(sum, f) return sum > 0 and f.s > 0 and sum / f.s or nil end

local function RateText(rate) return rate and Num(rate) or "-" end

local function Colored(kind, text) return kind.code .. text .. "|r" end

-- The three rates of a fight or a group, each in its colour
local function Rates(f)
    return Colored(DONE, RateText(D.Rate(f))), Colored(TAKEN, RateText(PerSecond(f.dt, f))),
        Colored(HEALING, RateText(PerSecond(f.ht, f)))
end

-- A gold star before the best fight against its enemy
local function Star(f)
    local best = D.Best(f.id)
    return best and best.line == f.line and (GOLD .. "*|r ") or ""
end

local function When(f) return date("%d %b %H:%M", f.time) end

local function Length(s) return s < 60 and ("%.1f s"):format(s) or Num(s / 60) .. " min" end

-- The picked one's rows, `items`: each { cells = { name, sum, rate, share, level } }
-- or { fight } (its cells made as it is shown), with head = true the head of a
-- section, spell (its icon, indent: moved in), kind (its colour), bar (0-1)
local function AddHead(items, kind, cells)
    for i, text in ipairs(cells) do cells[i] = Colored(kind, text) end
    items[#items + 1] = { head = true, kind = kind, bar = 1, cells = cells }
end

-- A kind's section, left out where it has no sum: its head, its total (note:
-- beside it), then lists { { name (nil: no heading), list, d } }: a heading
-- and its spells, a bar behind each against the section's largest
local function AddSection(items, kind, total, rate, lists, note)
    if total <= 0 then return end
    AddHead(items, kind, { kind.name:upper(), kind.sum, kind.rate, "%" })
    items[#items + 1] = { cells = { "Total" .. (note and "   " .. GOLD .. note .. "|r" or ""), Num(total), RateText(rate) } }
    local function Cells(name, d)
        return { name, Num(d), RateText(rate and rate * d / total), ("%d%%"):format(math.floor(d / total * 100 + 0.5)) }
    end
    local spells, largest = {}, 0
    for i, l in ipairs(lists) do
        spells[i] = D.Top(l.list, math.huge)
        if spells[i][1] then largest = math.max(largest, spells[i][1].d) end
    end
    for i, l in ipairs(lists) do
        if l.name then items[#items + 1] = { cells = Cells(Colored(kind, l.name), l.d) } end
        for _, e in ipairs(spells[i]) do
            items[#items + 1] = { spell = e.spell, indent = l.name and 14 or 0, kind = kind, bar = e.d / largest,
                cells = Cells(SpellName(e), e.d) }
        end
    end
end

local function AddKinds(items, f, note)
    AddSection(items, DONE, f.d, D.Rate(f), { { list = f.i } }, note)
    AddSection(items, TAKEN, f.dt, PerSecond(f.dt, f), D.Attackers(f))
    AddSection(items, HEALING, f.ht, PerSecond(f.ht, f), { { list = f.h } })
end

local function FightCells(f)
    -- (an enemy's fights all have its name)
    local name = Grouping() == "enemy" and "" or "   " .. D.EnemyName(f)
    local done, taken, healing = Rates(f)
    return { Star(f) .. When(f) .. name, done, taken, healing, tostring(f.level or 0) }
end

-- (the head of the section in view stays, as the first row)
local function ShowRows(items)
    view.scrolls = #items > PICKED_ROWS
    view.top = math.max(1, math.min(view.top, #items - PICKED_ROWS + 1))
    view.heads = {}
    local head = 1
    for i, e in ipairs(items) do
        if e.head then
            view.heads[#view.heads + 1] = i
            if i <= view.top then head = i end
        end
    end
    for i, r in ipairs(rows) do
        local e = items[i == 1 and head or view.top + i - 1]
        r:SetShown(e ~= nil)
        if e then
            local indent = e.indent or 0
            local left = e.spell and indent + ICON + 6 or e.head and 4 or 0
            local cells = e.cells or FightCells(e.fight)
            for c, t in ipairs(r.cells) do t:SetText(cells[c] or "") end
            r.spell = e.spell
            r.name:SetPoint("LEFT", left, 0)
            r.name:SetWidth(NAME_W - left - (cells[5] and LEVEL_W or 0))
            r.line:SetShown(e.head == true)
            r.icon:SetShown(e.spell ~= nil)
            if e.spell then
                r.icon:SetPoint("LEFT", indent, 0)
                r.icon:SetTexture(SpellIcon(e))
            end
            r.bar:SetShown(e.bar ~= nil)
            if e.bar then
                local from = e.spell and left - 3 or 0
                local c = e.kind.color
                r.bar:SetPoint("LEFT", from, 0)
                r.bar:SetWidth(math.max(1, (INNER_W - from) * e.bar))
                r.bar:SetColorTexture(c[1], c[2], c[3], e.head and 0.18 or 0.35)
            end
        end
    end
end

-- The list's rows: { label, cells, bar }
local function Entries(items, single)
    local entries, top = {}, 0
    for _, e in ipairs(items) do top = math.max(top, D.Rate(e) or 0) end
    -- (an enemy's fights all have its name: their time tells them apart)
    local byTime = single and Grouping() == "enemy"
    for i, e in ipairs(items) do
        entries[i] = {
            label = single and Star(e) .. (byTime and When(e) or D.EnemyName(e)) or e.label,
            cells = { Rates(e) },
            bar = top > 0 and (D.Rate(e) or 0) / top or 0,
        }
    end
    return entries
end

local function RenderList(items, single)
    local entries = Entries(items, single)
    if #entries == 0 then entries[1] = { header = view.enemyType and "No such fights" or "No fights yet" } end
    local pad = IF.Input.Pad()
    local title = view.open and OpenGroup().label or GROUPING_TITLES[Grouping()]
    if view.enemyType then title = title .. " - " .. view.enemyType end
    list:SetColumns((single and "Fight" or GROUPING_HEADS[Grouping()]) .. ", per second",
        { Colored(DONE, "Done"), Colored(TAKEN, "Taken"), Colored(HEALING, "Heal") })
    list:Render((pad and (IF.GlyphText("DPAD_LR", 18) .. " ") or "") .. title, entries, view.sel, view.focus ~= "window")
    for _, arrow in ipairs(arrows) do arrow:SetShown(not pad) end
end

local function RenderGroup(g)
    head:SetText(g.label)
    sub:SetText(("%s fight%s  -  %s"):format(Num(g.n), g.n == 1 and "" or "s", Length(g.s)))
    local items = {}
    AddKinds(items, g, g.best and g.n > 1 and ("best fight %s DPS"):format(Num(D.Rate(g.best))))
    if #g.fights > 0 then AddHead(items, FIGHTS, { "FIGHTS", "Done", "Taken", "Heal", "Level" }) end
    for _, f in ipairs(g.fights) do items[#items + 1] = { fight = f } end
    ShowRows(items)
end

local function RenderFight(f)
    head:SetText(("%s  (level %d)"):format(D.EnemyName(f), f.level or 0))
    sub:SetText(("%s  -  %s"):format(When(f), Length(f.s)))
    local best = D.Best(f.id)
    local items = {}
    AddKinds(items, f, best and (best.line == f.line and "your best fight" or ("best fight %s DPS"):format(Num(D.Rate(best)))))
    ShowRows(items)
end

local function RenderPicked(e, single)
    for _, r in ipairs(rows) do r:Hide() end
    if e then return (single and RenderFight or RenderGroup)(e) end
    head:SetText(view.enemyType and "No such fights" or "Nothing fought yet")
    sub:SetText(view.enemyType and "None against this type of enemy." or "Your fights show here once they are over.")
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
            if self.scrolls then
                defs[#defs + 1] = { "PADRSTICK", "RS", "Scroll" }
                defs[#defs + 1] = { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "Section" }
            end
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

-- To the next section's head (by 1) or the one before (-1)
local function Jump(by)
    if not view.scrolls then return end
    local to
    for _, at in ipairs(view.heads) do
        if by < 0 and at < view.top or by > 0 and at > view.top and not to then to = at end
    end
    if to then Scroll(to - view.top) end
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
    elseif name == "LB" then Jump(-1)
    elseif name == "RB" then Jump(1)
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
