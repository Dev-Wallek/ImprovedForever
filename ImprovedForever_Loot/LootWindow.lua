-- The Loot window, built as the Finances window: chips for the source (All, Mobs,
-- Gather, Fishing, Other) and for this or all characters, the run's bar, a head of
-- sums, bars a day (stacked by source), and a list of places. A on a place lists its
-- items, worth most first, B goes back. The pad: Up / Down a row, LB / RB a page,
-- Left / Right the period, Y the source, X this or all characters, L3 the menu.
local IF = ImprovedForever
local Lo = IF.Loot
local UI = IF.UI

local W, MARGIN, TOP, GAP, PAD = 780, 16, 34, 8, 10
local CW = W - 2 * MARGIN
local BAR_H, RUN_H, SUM_H, CHART_H = 34, 34, 46, 150
local ROWS, ROW_H, ROWS_Y = 8, 28, 34
local LIST_H = ROWS_Y + ROWS * ROW_H + 8
local RUN_Y = TOP + BAR_H + GAP
local SUM_Y = RUN_Y + RUN_H + GAP
local CHART_Y = SUM_Y + SUM_H + GAP
local LIST_Y = CHART_Y + CHART_H + GAP
local H = LIST_Y + LIST_H + MARGIN
local BARS, COL_W = 90, 130
local PERIODS = { 7, 30, 90 }
local PERIOD_NAMES = { "7 days", "30 days", "90 days" }
local ORIGINS = { "all", "m", "g", "f", "o" }
local ORIGIN_NAMES = { "All", "Mobs", "Gather", "Fishing", "Other" }
local CHAR_NAMES = { "This character", "All characters" }
local DIM = "|cff9d917a"
-- (the parts of a bar, bottom up: colour, name)
local PARTS = {
    { "m", { 1, 0.45, 0.35 }, "Mobs" }, { "g", { 0.37, 0.83, 0.37 }, "Gather" },
    { "f", { 0.4, 0.7, 1 }, "Fishing" }, { "o", { 0.85, 0.75, 0.4 }, "Other" },
    { "coin", { 1, 0.82, 0.2 }, "Coins" },
}
local function Hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end

local view = { origin = 1, period = 1, all = false, sel = 1, top = 1, focus = "ours", parts = {} }
Lo.Window = view
-- (where its rows sit, for the check that the longest list stays inside)
Lo.Layout = { rows = ROWS, rowTop = function(i) return ROWS_Y + (i - 1) * ROW_H end, rowH = ROW_H, listH = LIST_H }

local win = UI.Window("ImprovedForeverLoot", W, H, true)

local function Text(parent, font, point, x, y)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetPoint(point, x, y)
    t:SetJustifyH(point:find("RIGHT") and "RIGHT" or "LEFT")
    t:SetWordWrap(false)
    return t
end

-- Coins, "~" before a rough one, a dim "-" for nothing
local function Money(copper, rough)
    if not copper or copper == 0 then return DIM .. "-|r" end
    return (rough and "~" or "") .. IF.ItemValue.Money(copper)
end

local function PlaceName(p) return p.sub == "" and p.zone or (p.zone .. ": " .. p.sub) end

local function Tip(frame, fill)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        fill(self)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

---------------------------------------------------------------------------
-- The chips, the run, the sums, the bars
---------------------------------------------------------------------------
local function Pick() view.sel, view.top = 1, 1 view:Render() end
local originBar = UI.ChipBar(win, nil, nil, function(i) view.origin = i Pick() end)
originBar:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
originBar:SetWidth(400)
local charBar = UI.ChipBar(win, nil, nil, function(i) view.all = i == 2 Pick() end)
charBar:SetPoint("TOPRIGHT", win, "TOPRIGHT", -MARGIN, -TOP)
charBar:SetWidth(CW - 400 - GAP)

local runBar = UI.Panel(win, 0.4)
runBar:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -RUN_Y)
runBar:SetSize(CW, RUN_H)
local runText = Text(runBar, "GameFontHighlight", "LEFT", PAD, 0)
runText:SetWidth(CW - 2 * PAD)
local runClick = CreateFrame("Button", nil, runBar)
runClick:SetAllPoints()
Tip(runClick, function()
    local run = Lo.Run()
    GameTooltip:AddLine("Run", 1, 0.82, 0)
    GameTooltip:AddLine("Vendor: " .. Money(run.vendor, run.rough), 1, 1, 1)
    GameTooltip:AddLine("Coins: " .. Money(run.coin), 1, 1, 1)
    GameTooltip:AddLine("Since " .. date("%d.%m. %H:%M", run.from), 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Click: menu", 0.6, 0.6, 0.6)
end)

local sums = {}
for i = 1, 5 do
    local p = UI.Panel(win, 0.4)
    p:SetHeight(SUM_H)
    p:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN + (i - 1) * ((CW - 4 * GAP) / 5 + GAP), -SUM_Y)
    p:SetWidth((CW - 4 * GAP) / 5)
    p.label = Text(p, "GameFontHighlightSmall", "TOPLEFT", PAD, -8)
    p.value = Text(p, "GameFontHighlight", "BOTTOMLEFT", PAD, 8)
    p.value:SetWidth((CW - 4 * GAP) / 5 - 2 * PAD)
    sums[i] = p
end

local chart = UI.Panel(win, 0.4)
chart:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -CHART_Y)
chart:SetSize(CW, CHART_H)
local chartTitle = Text(chart, "GameFontHighlightSmall", "TOPLEFT", PAD, -12)
local periodBar = UI.ChipBar(chart, nil, nil, function(i) view.period = i Pick() end)
periodBar:SetPoint("TOPRIGHT", chart, "TOPRIGHT", -4, -4)
periodBar:SetWidth(300)
local bars, labels = {}, {}
for i = 1, BARS do
    bars[i] = {}
    for p = 1, #PARTS do bars[i][p] = chart:CreateTexture(nil, "ARTWORK") end
    labels[i] = Text(chart, "GameFontHighlightSmall", "BOTTOM", 0, 8)
end
local LABEL_H, TOP_H = 24, 44
local ROOM = CHART_H - LABEL_H - TOP_H

local function RenderBars(data)
    local origin = ORIGINS[view.origin]
    local keys = {}
    for _, part in ipairs(PARTS) do
        -- (coins count into a worth only under All)
        if part[1] == origin or origin == "all" then keys[#keys + 1] = part end
    end
    local titles = {}
    for _, part in ipairs(keys) do titles[#titles + 1] = Hex(part[2]) .. part[3] .. "|r" end
    chartTitle:SetText(("Worth per day, last %d days   "):format(PERIODS[view.period]) .. table.concat(titles, "  "))

    local most = 0
    for i, d in ipairs(data.days) do
        local total = 0
        view.parts[i] = {}
        for p, part in ipairs(PARTS) do
            local v = (part[1] == origin or origin == "all") and d[part[1]] or 0
            view.parts[i][p] = v
            total = total + v
        end
        most = math.max(most, total)
    end
    local count = #data.days
    local step = (CW - 2 * PAD) / count
    for i = 1, BARS do
        local d = data.days[i]
        labels[i]:SetShown(d ~= nil)
        for p = 1, #PARTS do bars[i][p]:Hide() end
        if d then
            local x = PAD + (i - 1) * step + step / 2
            local w = math.max(2, step - 2)
            local y = LABEL_H
            for p, part in ipairs(PARTS) do
                local v = view.parts[i][p]
                local tex = bars[i][p]
                tex:SetShown(v > 0)
                if v > 0 then
                    local h = math.max(1, v / most * ROOM)
                    tex:SetColorTexture(part[2][1], part[2][2], part[2][3], 1)
                    tex:SetSize(w, h)
                    tex:ClearAllPoints()
                    tex:SetPoint("BOTTOM", chart, "BOTTOMLEFT", x, y)
                    y = y + h
                end
            end
            labels[i]:ClearAllPoints()
            labels[i]:SetPoint("BOTTOM", chart, "BOTTOMLEFT", x, 8)
            local year, month, day = d.key:match("^(%d+)-(%d+)-(%d+)$")
            local at = time({ year = year, month = month, day = day, hour = 12 })
            local ago = count - i
            labels[i]:SetText(count == 7 and date("%a", at) or ago % (count > 30 and 10 or 5) == 0 and date("%d.%m.", at) or "")
        end
    end
end

---------------------------------------------------------------------------
-- The list: the places, or one place's items
---------------------------------------------------------------------------
local list = UI.Panel(win, 0.4)
list:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -LIST_Y)
list:SetSize(CW, LIST_H)
list:EnableMouseWheel(true)
local heads = {
    Text(list, "GameFontNormal", "TOPLEFT", PAD + 10, -10),
    Text(list, "GameFontNormal", "TOPRIGHT", -8 - 2 * COL_W - 8, -10),
    Text(list, "GameFontNormal", "TOPRIGHT", -8 - COL_W - 8, -10),
    Text(list, "GameFontNormal", "TOPRIGHT", -8 - 8, -10),
}
for i = 2, 4 do heads[i]:SetWidth(COL_W) end
heads[1]:SetWidth(280)

local rows = {}
for i = 1, ROWS do
    local r = CreateFrame("Button", nil, list)
    r:SetSize(CW - 2 * PAD, ROW_H - 2)
    r:SetPoint("TOPLEFT", PAD, -Lo.Layout.rowTop(i))
    r.focus = UI.FocusStroke(r)
    r.cols = {
        Text(r, "GameFontHighlight", "LEFT", 10, 0),
        Text(r, "GameFontHighlight", "RIGHT", -8 - 2 * COL_W - 8, 0),
        Text(r, "GameFontHighlight", "RIGHT", -8 - COL_W - 8, 0),
        Text(r, "GameFontHighlight", "RIGHT", -8, 0),
    }
    r.cols[1]:SetWidth(280)
    for c = 2, 4 do r.cols[c]:SetWidth(COL_W) end
    r:SetScript("OnClick", function(self)
        -- (the "nothing looted" placeholder has no row behind it)
        if not self.index then return end
        view.sel = self.index
        view:Render()
        if not view.detail then view:Open() end
    end)
    Tip(r, function(self)
        local e = self.entry
        if not e then return end
        if view.detail then
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(e.id) end
            GameTooltip:AddLine("Worth: " .. Money(e.value, e.rough), 1, 1, 1)
            GameTooltip:AddLine("Vendor: " .. Money(e.vendor), 1, 1, 1)
        else
            GameTooltip:AddLine(PlaceName(e), 1, 0.82, 0)
            GameTooltip:AddLine("Time: " .. Lo.Duration(e.s), 1, 1, 1)
            GameTooltip:AddLine("Worth: " .. Money(e.value, e.rough), 1, 1, 1)
            GameTooltip:AddLine("Vendor: " .. Money(e.vendor), 1, 1, 1)
            GameTooltip:AddLine("Coins: " .. Money(e.coin), 1, 1, 1)
            GameTooltip:AddLine("Per hour: " .. Money(e.rate, e.rough), 1, 1, 1)
        end
    end)
    rows[i] = r
end

view.list, view.rows, view.sums, view.runText = list, rows, sums, runText

local legend = IF.InputLegend(win)
legend:SetPoint("TOP", win, "BOTTOM", 0, -4)
legend:SetFrameLevel(win:GetFrameLevel() + 5)
local switch

-- The menu: L3 with the pad, a click on the run's bar
local dropdown = IF.Dropdown(win, { maxHeight = 200 })
dropdown.frame:SetPoint("TOPRIGHT", runBar, "TOPRIGHT", -4, -4)
local function MenuEntries()
    return { { kind = "action", text = "Restart run", run = function() Lo.Restart() view:Render() end } }
end
function view:Menu()
    if dropdown:IsShown() then return dropdown:Close() end
    GameTooltip:Hide()
    dropdown:Open(MenuEntries, { onClose = function() view:Render() end })
    self:Render()
end
runClick:SetScript("OnClick", function() view:Menu() end)

local function Data() return Lo.Data(PERIODS[view.period], ORIGINS[view.origin], view.all) end

function view:Items(data)
    if self.detail then
        return Lo.Items(PERIODS[self.period], ORIGINS[self.origin], self.all, self.detail.zone, self.detail.sub)
    end
    return data.places
end

function view:Render()
    if not win:IsShown() then return end
    local pad = IF.Input.Pad()
    local focused = self.focus ~= "window"
    IF.Focus.Glow(win, focused and pad)
    local data = Data()
    win:SetTitle("Loot: " .. (self.all and CHAR_NAMES[2] or CHAR_NAMES[1]))
    originBar:Render(ORIGIN_NAMES, self.origin)
    charBar:Render(CHAR_NAMES, self.all and 2 or 1)
    periodBar:Render(PERIOD_NAMES, self.period)

    local run = Lo.Run()
    runText:SetText(("Run  %s   %s   %s/h   %s"):format(Lo.Duration(run.s), Money(run.value, run.rough),
        Money(run.rate, run.rough), DIM .. PlaceName(run) .. "|r"))

    local shown = {
        { "Value", Money(data.value, data.rough) }, { "Vendor", Money(data.vendor) }, { "Coins", Money(data.coin) },
        { "Time", Lo.Duration(data.s) }, { "Gold per hour", Money(data.rate, data.rough) },
    }
    for i, p in ipairs(sums) do
        p.label:SetText(shown[i][1])
        p.value:SetText(shown[i][2])
    end
    RenderBars(data)

    local items = self:Items(data)
    self.count = #items
    self.sel = math.max(1, math.min(self.sel, math.max(1, #items)))
    self.top = math.max(1, math.min(self.top, #items - ROWS + 1))
    if self.sel < self.top then self.top = self.sel end
    if self.sel > self.top + ROWS - 1 then self.top = self.sel - ROWS + 1 end
    if self.detail then
        heads[1]:SetText(PlaceName(self.detail))
        heads[2]:SetText("Count")
        heads[3]:SetText("Vendor")
        heads[4]:SetText("Value")
    else
        heads[1]:SetText(#items > ROWS and ("Places %d-%d of %d"):format(self.top, math.min(#items, self.top + ROWS - 1), #items)
            or "Places")
        heads[2]:SetText("Time")
        heads[3]:SetText("Value")
        heads[4]:SetText("Gold per hour")
    end
    for i, r in ipairs(rows) do
        local index = self.top + i - 1
        local e = items[index]
        r:SetShown(e ~= nil)
        r.entry = e
        if e then
            r.index = index
            if self.detail then
                r.cols[1]:SetText(IF.ItemLinkByID(e.id))
                r.cols[2]:SetText((e.value == 0 and DIM or "") .. e.n .. (e.value == 0 and "|r" or ""))
                r.cols[3]:SetText(Money(e.vendor))
                r.cols[4]:SetText(Money(e.value, e.rough))
            else
                r.cols[1]:SetText(PlaceName(e))
                r.cols[2]:SetText(Lo.Duration(e.s))
                r.cols[3]:SetText(Money(e.value, e.rough))
                r.cols[4]:SetText(Money(e.rate, e.rough))
            end
            r.focus:Light(index == self.sel, not (focused and pad))
        end
    end
    if #items == 0 then
        rows[1]:Show()
        rows[1].index = false
        rows[1].cols[1]:SetText(DIM .. (self.detail and "No items." or "Nothing looted in this period.") .. "|r")
        for c = 2, 4 do rows[1].cols[c]:SetText("") end
        rows[1].focus:Hide()
    end

    if focused and pad then
        local defs = {
            { glyph = "DPAD_UD", text = "Choose" },
            { glyph = "DPAD_LR", text = "Period" },
            { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "Page" },
            { "PAD4", "Y", "Source" },
            { "PAD3", "X", self.all and "This character" or "All characters" },
        }
        if not self.detail then defs[#defs + 1] = { "PAD1", "A", "Items" } end
        defs[#defs + 1] = { "PADLSTICK", "LS", "Menu" }
        local hint = switch and switch:Hint()
        if hint then defs[#defs + 1] = hint end
        defs[#defs + 1] = { "PAD2", "B", self.detail and "Back" or "Close" }
        legend:Set(defs)
    else
        legend:Set(nil)
    end
end

function view:Open()
    local place = Data().places[self.sel]
    if not place then return end
    self.listSel, self.detail, self.sel, self.top = self.sel, { zone = place.zone, sub = place.sub }, 1, 1
    self:Render()
end

function view:Back()
    self.detail, self.sel, self.top = nil, self.listSel or 1, 1
    self:Render()
end

local function Move(by)
    view.sel = math.max(1, math.min(view.count or 0, view.sel + by))
    view:Render()
end

list:SetScript("OnMouseWheel", function(_, delta)
    view.top = math.max(1, math.min(view.top - (delta > 0 and 1 or -1), (view.count or 0) - ROWS + 1))
    -- (the pick follows into view)
    view.sel = math.max(view.top, math.min(view.sel, view.top + ROWS - 1))
    view:Render()
end)

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT", PAD1 = "A", PAD2 = "B",
    PAD3 = "X", PAD4 = "Y", PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT",
    PADLSTICK = "LS" }

local function Press(name, down)
    -- (the menu up: its own, B on its release)
    if dropdown:IsShown() then
        if down == (name ~= "B") then dropdown:Press(name) end
        return view:Render()
    end
    -- (B on its release: closing on the press hands the release to the window under it)
    if name == "B" then
        if down then return end
        if view.detail then return view:Back() end
        return win:Hide()
    end
    if not down then return end
    if name == "LT" or name == "RT" then return switch:Press(name)
    elseif name == "LS" then view:Menu()
    elseif name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
    elseif name == "LB" then Move(-ROWS)
    elseif name == "RB" then Move(ROWS)
    elseif name == "LEFT" or name == "RIGHT" then
        view.period = math.max(1, math.min(#PERIODS, view.period + (name == "LEFT" and -1 or 1)))
        view.sel, view.top = 1, 1
        view:Render()
    elseif name == "Y" then
        view.origin, view.sel, view.top = view.origin % #ORIGINS + 1, 1, 1
        view:Render()
    elseif name == "X" then
        view.all, view.sel, view.top = not view.all, 1, 1
        view:Render()
    elseif name == "A" and not view.detail then view:Open()
    end
end
view.Press = Press

local pad = UI.PadControls(win, KEYS, Press, function()
    if dropdown:IsShown() then return dropdown:Close() end
    win:Hide()
end)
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

win:SetScript("OnUpdate", function() switch:Update() end)
IF.Input.OnChange(function() view:Render() end)
win:SetScript("OnHide", function()
    view.focus = "ours"
    switch.focus = "ours"
    pad:Set(false)
    if dropdown:IsShown() then dropdown:Close() end
    PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
end)
win:RegisterEvent("PLAYER_REGEN_DISABLED")
win:SetScript("OnEvent", function() win:Hide() end)

function Lo.Open()
    if IF.InCombat() then return IF.Print("Not in combat.") end
    view.sel, view.top, view.detail, view.focus = 1, 1, nil, "ours"
    switch:Take()
    if not win:IsShown() then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    win:Show()
    pad:Set(true)
    view:Render()
end

function Lo.Toggle()
    if win:IsShown() then return win:Hide() end
    Lo.Open()
end
-- (its button: a wheel's slot, a press, a corner opens it: Actions.lua)
IF.Actions.PressButton("ImprovedForeverLootToggle", function() Lo.Toggle() end)

---------------------------------------------------------------------------
-- Its hotkey: a button, or one held + one pressed, watched, not taken over.
-- And a keyboard key (Binds.lua).
---------------------------------------------------------------------------
function Lo.Key()
    return IF.db and IF.db.lootKey or nil
end

IF.Binds.Watch({ name = "loot window", key = Lo.Key, when = IF.Binds.WorldWatch, run = Lo.Toggle })

local Binds = IF.Binds
Binds.Add({
    id = "loot", label = "Loot", group = "Other",
    icon = IF.TEX .. "ic_mod_gather", context = "world", order = 43,
    desc = "Opens / closes the Loot window",
    tip = "Opens / closes the Loot window: what your looting is worth, by place, source and hour. Watched only: the buttons"
        .. " keep their own actions too.",
    accepts = Binds.NotDouble,
    specs = function() return Binds.One(Lo.Key()) end,
    set = function(spec) IF.db.lootKey = spec or false end,
    reset = function() IF.db.lootKey = nil end,
    run = function(down) if down then Lo.Toggle() end end,
})
