-- The Damage window: your fights down the left (the enemy, your level, the
-- damage a second; a gold star on the best fight against that enemy), the
-- picked fight on the right, in two views: Done, your spells and your damage a
-- second against your best against the same enemy; Taken, the attackers, each
-- with its spells below it. Y turns it to the journey: damage a second at
-- each level from 1 to 60.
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

local view = { journey = false, sel = 1, top = 1, focus = "ours", tab = "done" }
D.Window = view

local function Num(n)
    n = math.floor(n + 0.5)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

local win = UI.Window("ImprovedForeverDamage", W, H, true)
win:SetTitle("Damage")

---------------------------------------------------------------------------
-- The fights, down the left
---------------------------------------------------------------------------
local list = UI.SideList(win, SIDE_W, ROWS, function(index)
    view.sel, view.top = index, 1
    view:Render()
end)
list:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
list:SetHeight(LIST_H)
list:EnableMouseWheel(true)

---------------------------------------------------------------------------
-- The picked fight, on the right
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

-- The fights a view lists: Done those that dealt damage, Taken those that took some
local function Visible(fights)
    local list = {}
    for _, f in ipairs(fights) do
        if view.tab == "taken" then
            if f.dt > 0 then list[#list + 1] = f end
        elseif f.d > 0 then
            list[#list + 1] = f
        end
    end
    return list
end

-- The views' tabs, top right of the panel: LB / RB (or a click) switch them;
-- the picked fight stays picked when it is in the other view too
local function SetTab(key)
    local picked = Visible(D.Fights())[view.sel]
    view.tab, view.top, view.sel = key, 1, 1
    for i, f in ipairs(Visible(D.Fights())) do
        if picked and f.line == picked.line then view.sel = i end
    end
    view:Render()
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

-- The fight's attackers and the damage each did, the most first: { { name, d } }
local function Attackers(f)
    local out = {}
    for name, list in pairs(f.t) do
        local sum = 0
        for _, amount in pairs(list) do sum = sum + amount end
        out[#out + 1] = { name = name ~= "" and name or "Unknown", list = list, d = sum }
    end
    table.sort(out, function(a, b)
        if a.d ~= b.d then return a.d > b.d end
        return a.name < b.name
    end)
    return out
end

-- The damage taken: a heading per attacker { attacker, d }, its spells below it
local function TakenRows(attackers, total)
    local out = {}
    for _, a in ipairs(attackers) do
        out[#out + 1] = { attacker = a.name, d = a.d }
        for _, e in ipairs(D.Top(a.list, math.huge)) do
            e.share, e.indent = e.d / total, 14
            out[#out + 1] = e
        end
    end
    return out
end

-- The enemy a fight is named after: the one that took most damage, else (none
-- dealt) the one that did most
local function EnemyName(f)
    if f.name ~= "" then return f.name end
    local first = Attackers(f)[1]
    return first and first.name or "Unknown"
end

local function ShowSpells(spells, what)
    view.scrolls = #spells > SPELL_ROWS
    view.top = math.max(1, math.min(view.top, #spells - SPELL_ROWS + 1))
    spellsTitle:SetText(#spells > SPELL_ROWS and ("%s %d-%d of %d"):format(what, view.top,
        math.min(#spells, view.top + SPELL_ROWS - 1), #spells) or what)
    for i, r in ipairs(rows) do
        local e = spells[view.top + i - 1]
        r:SetShown(e ~= nil)
        if e then
            -- (an attacker's heading: no bar, its name has the bar's room too)
            local indent = e.indent or 0
            r.spell = e.spell
            r.name:SetPoint("LEFT", indent, 0)
            r.name:SetWidth(e.attacker and 320 or 200 - indent)
            r.bar:SetShown(not e.attacker)
            if e.attacker then
                r.name:SetText(GOLD .. e.attacker .. "|r")
                r.value:SetText(GOLD .. Num(e.d) .. "|r")
            else
                r.name:SetText(SpellName(e))
                r.bar:SetWidth(math.max(1, 120 * e.share))
                r.value:SetText(("%s (%d%%)"):format(Num(e.d), math.floor(e.share * 100 + 0.5)))
            end
        end
    end
end

local function ShowTaken(f)
    local attackers = Attackers(f)
    vs:SetText(("Taken in total: %s from %d attacker%s"):format(Num(f.dt), #attackers, #attackers == 1 and "" or "s"))
    ShowSpells(TakenRows(attackers, f.dt), "Taken")
end

local function RenderFight(fights)
    local f = fights[view.sel]
    local entries = {}
    local taken = view.tab == "taken"
    for i, fight in ipairs(fights) do
        local rate, best = D.Rate(fight), D.Best(fight.id)
        if taken then rate = fight.s > 0 and fight.dt / fight.s or nil end
        entries[i] = { label = (not taken and best and best.line == fight.line and (GOLD .. "*|r ") or "") .. EnemyName(fight),
            right = ("L%d   %s"):format(fight.level or 0, rate and Num(rate) or "-") }
    end
    if #entries == 0 then entries[1] = { header = "No fights yet" } end
    list:Render("FIGHTS", entries, view.sel, view.focus ~= "window")
    for _, b in ipairs(bars) do b.bar:Hide() b.value:Hide() end
    mark:Hide()
    for _, r in ipairs(rows) do r:Hide() end
    if not f then
        head:SetText("Nothing fought yet")
        sub:SetText("Your fights show here once they are over.")
        vs:SetText("")
        spellsTitle:SetText("")
        return
    end
    head:SetText(("%s  (level %d)"):format(EnemyName(f), f.level or 0))
    if taken then
        sub:SetText(("%s  -  %.1f s  -  %s taken"):format(date("%d %b %H:%M", f.time), f.s, Num(f.dt)))
        return ShowTaken(f)
    end
    local rate = D.Rate(f)
    sub:SetText(("%s  -  %.1f s  -  %s damage"):format(date("%d %b %H:%M", f.time), f.s, Num(f.d)))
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
        local top, bestRate = math.max(rate, D.Rate(best)), D.Rate(best)
        vs:SetText("This fight against your best")
        SetBar(bars[1], rate, top, 0.35, 0.6, 0.9, Num(rate) .. " /s")
        SetBar(bars[2], bestRate, top, 1, 0.82, 0, Num(bestRate) .. " /s")
        mark:ClearAllPoints()
        mark:SetPoint("TOPLEFT", right, "TOPLEFT", PAD + BAR_W * bestRate / top, -62 - 8 - 18 + 2)
        mark:Show()
    end
    ShowSpells(D.Top(f.i, math.huge), "Spells")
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
    local fights = Visible(D.Fights())
    self.count = #fights
    self.sel = math.max(1, math.min(self.sel, #fights))
    self.scrolls = false
    if self.journey then RenderJourney() else RenderFight(fights) end
    self.Sticks(focused and pad and not self.journey and self.scrolls)
    if focused and pad then
        local defs = {}
        if not self.journey then
            defs[#defs + 1] = { glyph = "DPAD_UD", text = "Choose" }
            defs[#defs + 1] = { "PADRSTICK", "RS", "Scroll" }
            defs[#defs + 1] = { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "View" }
        end
        defs[#defs + 1] = { "PAD4", "Y", self.journey and "Fights" or "Journey" }
        local hint = switch and switch:Hint()
        if hint then defs[#defs + 1] = hint end
        defs[#defs + 1] = { "PAD2", "B", "Close" }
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
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PAD2 = "B", PAD4 = "Y", PADLSHOULDER = "LB",
    PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local function Press(name, down)
    -- (B on its release: closing on the press hands the release to the window under it)
    if name == "B" then
        if not down then win:Hide() end
        return
    end
    if not down then return end
    if name == "Y" then
        view.journey = not view.journey
        return view:Render()
    elseif name == "LT" or name == "RT" then return switch:Press(name)
    elseif view.journey then return
    elseif name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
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
    view.sel, view.top, view.focus = 1, 1, "ours"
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
