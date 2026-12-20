-- The Finances window, laid out as the auction window's "My trades": filter
-- chips (All, Earned, Spent), period chips, a head of sums, bars a day (earned
-- up, spent down), and a list by source. A on a source lists its bookings in
-- the period, B goes back. The pad: Up / Down a row, LB / RB a page, Left /
-- Right the period, Y the filter, X this or all characters.
local IF = ImprovedForever
local F = IF.Finances
local UI = IF.UI

local W, MARGIN, TOP, GAP, PAD = 780, 16, 34, 8, 10
local CW = W - 2 * MARGIN
local BAR_H, SUM_H, CHART_H = 34, 46, 126
local ROWS, ROW_H, ROWS_Y = 8, 28, 34
local LIST_H = ROWS_Y + ROWS * ROW_H + 8
local SUM_Y = TOP + BAR_H + GAP
local CHART_Y = SUM_Y + SUM_H + GAP
local LIST_Y = CHART_Y + CHART_H + GAP
local H = LIST_Y + LIST_H + MARGIN
local BARS, COL_W = 30, 130
local PERIODS = { 7, 30, false }
local PERIOD_NAMES = { "7 days", "30 days", "All time" }
local MODES = { "all", "earned", "spent" }
local MODE_NAMES = { "All", "Earned", "Spent" }
local GREEN, RED, DIM = "|cff5fd35f", "|cffff7a5c", "|cff9d917a"

local view = { mode = 1, period = 1, all = false, sel = 1, top = 1, focus = "ours" }
F.Window = view
-- (where its rows sit, for the check that the longest list stays inside)
F.Layout = { rows = ROWS, rowTop = function(i) return ROWS_Y + (i - 1) * ROW_H end, rowH = ROW_H, listH = LIST_H }

local win = UI.Window("ImprovedForeverFinances", W, H, true)

local function Text(parent, font, point, x, y)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetPoint(point, x, y)
    t:SetJustifyH(point:find("RIGHT") and "RIGHT" or "LEFT")
    t:SetWordWrap(false)
    return t
end

local function Money(copper, color)
    if copper == 0 then return DIM .. "-|r" end
    local text = (GetMoneyString or tostring)(math.abs(copper), true)
    local sign = copper > 0 and "+" or "-"
    return (color or (copper > 0 and GREEN or RED)) .. sign .. "|r" .. text
end

local function ItemText(id)
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    local _, link = info(id)
    return link or ("Item " .. id)
end

---------------------------------------------------------------------------
-- The chips, the sums, the bars
---------------------------------------------------------------------------
local modeBar = UI.ChipBar(win, nil, nil, function(i) view.mode, view.sel, view.top = i, 1, 1 view:Render() end)
modeBar:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
modeBar:SetWidth(300)
local periodBar = UI.ChipBar(win, nil, nil, function(i) view.period, view.sel, view.top = i, 1, 1 view:Render() end)
periodBar:SetPoint("TOPRIGHT", win, "TOPRIGHT", -MARGIN, -TOP)
periodBar:SetWidth(360)

local sums = {}
for i = 1, 3 do
    local p = UI.Panel(win, 0.4)
    p:SetHeight(SUM_H)
    p.label = Text(p, "GameFontHighlightSmall", "TOPLEFT", PAD, -8)
    p.value = Text(p, "GameFontHighlight", "BOTTOMLEFT", PAD, 8)
    sums[i] = p
end

local chart = UI.Panel(win, 0.4)
chart:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -CHART_Y)
chart:SetSize(CW, CHART_H)
local chartTitle = Text(chart, "GameFontHighlightSmall", "TOPLEFT", PAD, -8)
local mid = chart:CreateTexture(nil, "ARTWORK")
mid:SetColorTexture(1, 1, 1, 0.25)
mid:SetHeight(1)
mid:SetWidth(CW - 2 * PAD)
local up, down, labels = {}, {}, {}
for i = 1, BARS do
    up[i] = chart:CreateTexture(nil, "ARTWORK")
    down[i] = chart:CreateTexture(nil, "ARTWORK")
    labels[i] = Text(chart, "GameFontHighlightSmall", "BOTTOM", 0, 8)
end

local function RenderBars(data)
    local b = F.Bars(data, PERIODS[view.period])
    local most = 0
    for _, bar in ipairs(b.bars) do most = math.max(most, bar.earned, -bar.spent) end
    local unit = b.per == 1 and "day" or b.per == 7 and "week" or b.per / 7 .. " weeks"
    chartTitle:SetText("Earned and spent per " .. unit)
    local count = #b.bars
    local step = (CW - 2 * PAD) / count
    local room = CHART_H - 26 - 24
    local half = room / 2
    local base = 24 + half
    mid:ClearAllPoints()
    mid:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", PAD, base)
    for i = 1, BARS do
        local bar = b.bars[i]
        up[i]:SetShown(bar ~= nil)
        down[i]:SetShown(bar ~= nil)
        labels[i]:SetShown(bar ~= nil)
        if bar then
            local x = PAD + (i - 1) * step + step / 2
            local w = math.max(2, step - (count > 7 and 4 or 14))
            up[i]:SetColorTexture(0.37, 0.83, 0.37, 1)
            up[i]:SetSize(w, math.max(1, most > 0 and bar.earned / most * half or 1))
            up[i]:ClearAllPoints()
            up[i]:SetPoint("BOTTOM", chart, "BOTTOMLEFT", x, base)
            down[i]:SetColorTexture(1, 0.6, 0.24, 1)
            down[i]:SetSize(w, math.max(1, most > 0 and -bar.spent / most * half or 1))
            down[i]:ClearAllPoints()
            down[i]:SetPoint("TOP", chart, "BOTTOMLEFT", x, base)
            labels[i]:ClearAllPoints()
            labels[i]:SetPoint("BOTTOM", chart, "BOTTOMLEFT", x, 8)
            local at = F.Midnight(time()) - bar.ago * b.per * 86400
            labels[i]:SetText(count == 7 and date("%a", at) or bar.ago % 5 == 0 and date(b.per > 1 and "%d.%m.%y" or "%d.%m.", at) or "")
        end
    end
end

---------------------------------------------------------------------------
-- The list: the sources, or one source's bookings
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
heads[1]:SetWidth(300)

local rows = {}
for i = 1, ROWS do
    local r = CreateFrame("Button", nil, list)
    r:SetSize(CW - 2 * PAD, ROW_H - 2)
    r:SetPoint("TOPLEFT", PAD, -F.Layout.rowTop(i))
    r.focus = UI.FocusStroke(r)
    r.cols = {
        Text(r, "GameFontHighlight", "LEFT", 10, 0),
        Text(r, "GameFontHighlight", "RIGHT", -8 - 2 * COL_W - 8, 0),
        Text(r, "GameFontHighlight", "RIGHT", -8 - COL_W - 8, 0),
        Text(r, "GameFontHighlight", "RIGHT", -8, 0),
    }
    r.cols[1]:SetWidth(300)
    for c = 2, 4 do r.cols[c]:SetWidth(COL_W) end
    r:SetScript("OnClick", function(self)
        -- (the "nothing booked" placeholder has no row behind it)
        if not self.index then return end
        view.sel = self.index
        view:Render()
        if not view.detail then view:Open() end
    end)
    rows[i] = r
end

view.list, view.rows, view.sums = list, rows, sums

local legend = IF.InputLegend(win)
legend:SetPoint("TOP", win, "BOTTOM", 0, -4)
legend:SetFrameLevel(win:GetFrameLevel() + 5)
local switch

function view:Items(data)
    if self.detail then
        return F.Bookings(PERIODS[self.period], self.all, self.detail, MODES[self.mode])
    end
    return F.Rows(data, MODES[self.mode])
end

function view:Render()
    if not win:IsShown() then return end
    local pad = IF.Input.Pad()
    local focused = self.focus ~= "window"
    IF.Focus.Glow(win, focused and pad)
    local mode = MODES[self.mode]
    local data = F.Data(PERIODS[self.period], self.all)
    win:SetTitle("Finances: " .. (self.all and "All characters" or "This character"))
    modeBar:Render(MODE_NAMES, self.mode)
    periodBar:Render(PERIOD_NAMES, self.period)

    local shown = mode == "all" and { { "Earned", data.earned }, { "Spent", data.spent }, { "Net", data.net } }
        or mode == "earned" and { { "Earned", data.earned } } or { { "Spent", data.spent } }
    local w = (CW - (#shown - 1) * GAP) / #shown
    for i, p in ipairs(sums) do
        local s = shown[i]
        p:SetShown(s ~= nil)
        if s then
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN + (i - 1) * (w + GAP), -SUM_Y)
            p:SetWidth(w)
            p.label:SetText(s[1])
            p.value:SetText(Money(s[2]))
        end
    end
    RenderBars(data)

    local items = self:Items(data)
    self.count = #items
    self.sel = math.max(1, math.min(self.sel, math.max(1, #items)))
    self.top = math.max(1, math.min(self.top, #items - ROWS + 1))
    if self.sel < self.top then self.top = self.sel end
    if self.sel > self.top + ROWS - 1 then self.top = self.sel - ROWS + 1 end
    if self.detail then
        heads[1]:SetText(F.Label(self.detail))
        heads[2]:SetText("When")
        heads[3]:SetText("Quantity")
        heads[4]:SetText("Amount")
    else
        heads[1]:SetText(#items > ROWS and ("Sources %d-%d of %d"):format(self.top, math.min(#items, self.top + ROWS - 1), #items)
            or "Sources")
        heads[2]:SetText("Earned")
        heads[3]:SetText("Spent")
        heads[4]:SetText("Net")
    end
    for i, r in ipairs(rows) do
        local index = self.top + i - 1
        local e = items[index]
        r:SetShown(e ~= nil)
        if e then
            r.index = index
            if self.detail then
                r.cols[1]:SetText(DIM .. e.src .. "|r" .. (e.item and ("  " .. ItemText(e.item)) or ""))
                r.cols[2]:SetText(e.day and (date("%d %b", e.t) .. " (day)") or date("%d %b %H:%M", e.t))
                r.cols[3]:SetText(e.qty and tostring(e.qty) or "")
                r.cols[4]:SetText(Money(e.amount))
            else
                r.cols[1]:SetText(("%s  %s(%d)|r"):format(e.label, DIM, e.n))
                r.cols[2]:SetText(Money(e.earned))
                r.cols[3]:SetText(Money(e.spent))
                r.cols[4]:SetText(Money(e.net))
            end
            r.focus:Light(index == self.sel, not (focused and pad))
        end
    end
    if #items == 0 then
        rows[1]:Show()
        rows[1].index = false
        rows[1].cols[1]:SetText(DIM .. (self.detail and "No bookings." or "Nothing booked in this period.") .. "|r")
        for c = 2, 4 do rows[1].cols[c]:SetText("") end
        rows[1].focus:Hide()
    end

    if focused and pad then
        local defs = {
            { glyph = "DPAD_UD", text = "Choose" },
            { glyph = "DPAD_LR", text = "Period" },
            { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "Page" },
            { "PAD4", "Y", "Filter" },
            { "PAD3", "X", self.all and "This character" or "All characters" },
        }
        if not self.detail then defs[#defs + 1] = { "PAD1", "A", "Bookings" } end
        local hint = switch and switch:Hint()
        if hint then defs[#defs + 1] = hint end
        defs[#defs + 1] = { "PAD2", "B", self.detail and "Back" or "Close" }
        legend:Set(defs)
    else
        legend:Set(nil)
    end
end

function view:Open()
    local row = F.Rows(F.Data(PERIODS[self.period], self.all), MODES[self.mode])[self.sel]
    if not row then return end
    self.listSel, self.detail, self.sel, self.top = self.sel, row.key, 1, 1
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
    PAD3 = "X", PAD4 = "Y", PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local function Press(name, down)
    -- (B on its release: closing on the press hands the release to the window under it)
    if name == "B" then
        if down then return end
        if view.detail then return view:Back() end
        return win:Hide()
    end
    if not down then return end
    if name == "LT" or name == "RT" then return switch:Press(name)
    elseif name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
    elseif name == "LB" then Move(-ROWS)
    elseif name == "RB" then Move(ROWS)
    elseif name == "LEFT" or name == "RIGHT" then
        view.period = math.max(1, math.min(#PERIODS, view.period + (name == "LEFT" and -1 or 1)))
        view.sel, view.top = 1, 1
        view:Render()
    elseif name == "Y" then
        view.mode, view.sel, view.top = view.mode % #MODES + 1, 1, 1
        view:Render()
    elseif name == "X" then
        view.all, view.sel, view.top = not view.all, 1, 1
        view:Render()
    elseif name == "A" and not view.detail then view:Open()
    end
end
view.Press = Press

local pad = UI.PadControls(win, KEYS, Press, function() win:Hide() end)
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
    PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
end)
win:RegisterEvent("PLAYER_REGEN_DISABLED")
win:SetScript("OnEvent", function() win:Hide() end)

function F.Open()
    if IF.InCombat() then return IF.Print("Not in combat.") end
    view.sel, view.top, view.detail, view.focus = 1, 1, nil, "ours"
    switch:Take()
    if not win:IsShown() then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    win:Show()
    pad:Set(true)
    view:Render()
end

function F.Toggle()
    if win:IsShown() then return win:Hide() end
    F.Open()
end
-- (its button: a wheel's slot, a press, a corner opens it: Actions.lua)
IF.Actions.PressButton("ImprovedForeverFinancesToggle", function() F.Toggle() end)

---------------------------------------------------------------------------
-- Its hotkey: a button, or one held + one pressed, watched, not taken over.
-- And a keyboard key (Binds.lua).
---------------------------------------------------------------------------
function F.Key()
    return IF.db and IF.db.financesKey or nil
end

IF.Binds.Watch({ name = "finances window", key = F.Key, when = IF.Binds.WorldWatch, run = F.Toggle })

local Binds = IF.Binds
Binds.Add({
    id = "finances", label = "Finances", group = "Other",
    icon = IF.TEX .. "ic_mod_auction", context = "world", order = 39,
    desc = "Opens / closes the Finances window",
    tip = "Opens / closes the Finances window: your money in and out, by day and by source. Watched only: the buttons"
        .. " keep their own actions too.",
    accepts = Binds.NotDouble,
    specs = function() return Binds.One(F.Key()) end,
    set = function(spec) IF.db.financesKey = spec or false end,
    reset = function() IF.db.financesKey = nil end,
    run = function(down) if down then F.Toggle() end end,
})
