-- The Diary window: your days down the left (the date, the level reached,
-- quests and deaths), the picked day's timeline on the right in time order,
-- paged when the day is long. The Week view (Y, or its tab) sums the week
-- (Week.lua): its numbers, and a bar per day for gold, loot and damage.
local IF = ImprovedForever
local Dy = IF.Diary
local UI = IF.UI
local Money = IF.ItemValue.Money

local SIDE_W, ROWS, GAP, MARGIN, TOP, PAD = 330, 12, 10, 16, 34, 14
local LIST_H = 38 + ROWS * 30
local W = 860
local H = TOP + LIST_H + MARGIN
local RIGHT_W = W - 2 * MARGIN - SIDE_W - GAP
local LINES, LINE_Y, LINE_H = 13, 64, 24
local TIME_W, TAG_W = 44, 50
-- The week view: the panel's width, the label column, a column a day, and the
-- rows from the panel's top (the day names, then one bar row a category)
local WEEK_W = W - 2 * MARGIN
local LABEL_W = 96
local COL_W = (WEEK_W - 2 * PAD - LABEL_W) / 7
local HEAD_Y, STAT_Y, DAY_Y = 10, 44, 72
local GRID_Y = DAY_Y + 22
local ROW_H, BAR_H, BAR_W = 60, 36, 22

local view = { sel = 1, top = 1, focus = "ours", days = {}, infos = {}, mode = "days", ago = 0, wsel = 1, all = false }
Dy.Window = view
-- (for the check: where the timeline's rows sit)
Dy.Layout = { rows = LINES, panelH = LIST_H, rowTop = function(i) return LINE_Y + (i - 1) * LINE_H end, rowH = LINE_H }

local TAGS = {
    level = { "Level", 1, 0.82, 0 }, quest = { "Quest", 0.4, 0.8, 1 }, zone = { "Zone", 0.6, 0.9, 0.5 },
    death = { "Died", 1, 0.3, 0.3 }, loot = { "Loot", 0.64, 0.21, 0.93 },
}

-- The week's categories: the module that gives them, the day's field, its colour and its text
local CATS = {
    { label = "Gold", field = "earned", mod = "Finances", color = { 1, 0.82, 0 }, text = Money },
    { label = "Loot", field = "loot", mod = "Loot", color = { 0.64, 0.21, 0.93 }, text = Money },
    { label = "Damage/s", field = "damage", mod = "Damage", color = { 1, 0.3, 0.3 },
        text = function(v) return ("%d per second"):format(math.floor(v + 0.5)) end },
}

local win = UI.Window("ImprovedForeverDiary", W, H, true)
win:SetTitle("Diary")

local list = UI.SideList(win, SIDE_W, ROWS, function(index)
    view.sel, view.top = index, 1
    view:Render()
end)
list:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
list:SetHeight(LIST_H)
list:EnableMouseWheel(true)

local right = UI.Panel(win, 0.4)
right:SetSize(RIGHT_W, LIST_H)
right:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP, 0)
right:EnableMouseWheel(true)

local function Text(parent, font, x, y, w)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetPoint("TOPLEFT", x, y)
    t:SetJustifyH("LEFT")
    t:SetWordWrap(false)
    if w then t:SetWidth(w) end
    return t
end

local function TextButton(parent, label, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    return b
end

local function Tint(b, on)
    b.text:SetTextColor(on and 1 or 0.7, on and 0.85 or 0.65, on and 0.3 or 0.5)
end

local head = Text(right, "GameFontNormalLarge", PAD, -12, RIGHT_W - 2 * PAD)
local sub = Text(right, "GameFontHighlight", PAD, -36, RIGHT_W - 2 * PAD)

local rows = {}
for i = 1, LINES do
    local r = CreateFrame("Frame", nil, right)
    r:SetSize(RIGHT_W - 2 * PAD, LINE_H)
    r:SetPoint("TOPLEFT", PAD, -Dy.Layout.rowTop(i))
    r:EnableMouse(true)
    r.time = Text(r, "GameFontHighlightSmall", 0, -5, TIME_W)
    r.tag = Text(r, "GameFontHighlightSmall", TIME_W, -5, TAG_W)
    r.text = Text(r, "GameFontHighlightSmall", TIME_W + TAG_W, -5, RIGHT_W - 2 * PAD - TIME_W - TAG_W)
    r:SetScript("OnEnter", function(self)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetItemByID, GameTooltip, self.item) then GameTooltip:SetText(self.text:GetText()) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
end

view.rowFrames = rows

-- The week view's panel: its nav row, four figures, a column a day with its bars
local wk = UI.Panel(win, 0.4)
wk:SetWidth(WEEK_W)
wk:SetHeight(LIST_H)
wk:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -TOP)
wk:Hide()

local older = TextButton(wk, "<", 26, 24)
older:SetPoint("TOPLEFT", wk, "TOPLEFT", PAD, -HEAD_Y)
local newer = TextButton(wk, ">", 26, 24)
newer:SetPoint("TOPRIGHT", wk, "TOPRIGHT", -PAD, -HEAD_Y)
local allBtn = TextButton(wk, "All characters", 140, 24)
allBtn:SetPoint("RIGHT", newer, "LEFT", -8, 0)
local span = wk:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
span:SetPoint("TOP", wk, "TOP", 0, -HEAD_Y - 2)

local stats = {}
for i = 1, 4 do
    stats[i] = wk:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    stats[i]:SetJustifyH("LEFT")
    stats[i]:SetWordWrap(false)
end
local best = wk:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
best:SetJustifyH("LEFT")
best:SetWordWrap(false)

local labels = {}
for c, cat in ipairs(CATS) do
    labels[c] = wk:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    labels[c]:SetText(cat.label)
    labels[c]:SetTextColor(0.9, 0.8, 0.5)
end

local cols = {}
for i = 1, 7 do
    local col = CreateFrame("Button", nil, wk)
    col.ring = UI.FocusStroke(col)
    col.name = col:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    col.name:SetPoint("TOP", col, "TOP", 0, -2)
    col.bars = {}
    for c, cat in ipairs(CATS) do
        col.bars[c] = col:CreateTexture(nil, "ARTWORK")
        col.bars[c]:SetColorTexture(unpack(cat.color))
    end
    col:SetScript("OnEnter", function(self)
        local day = view.numbers and view.numbers.days[i]
        if not day then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(date("%A %d %b", day.t))
        for _, cat in ipairs(CATS) do
            if day[cat.field] ~= nil then GameTooltip:AddDoubleLine(cat.label, cat.text(day[cat.field]), 1, 1, 1, 1, 1, 1) end
        end
        GameTooltip:Show()
    end)
    col:SetScript("OnLeave", function() GameTooltip:Hide() end)
    col:SetScript("OnClick", function()
        view.wsel = i
        view:OpenDay(i)
    end)
    cols[i] = col
end

local legend = IF.InputLegend(win)
legend:SetPoint("TOP", win, "BOTTOM", 0, -4)
legend:SetFrameLevel(win:GetFrameLevel() + 5)
local switch
local tabDays, tabWeek

local function Plural(n, one, many)
    return ("%d %s"):format(n, n == 1 and one or many)
end

-- "Lv 12 · 4 quests · 1 death" of a day's entries
local function Info(entries)
    local level, quests, deaths = nil, 0, 0
    for _, e in ipairs(entries) do
        if e.k == "level" then level = math.max(level or 0, tonumber(e.a) or 0)
        elseif e.k == "quest" then quests = quests + 1
        elseif e.k == "death" then deaths = deaths + 1 end
    end
    local parts = {}
    if level then parts[#parts + 1] = "Lv " .. level end
    if quests > 0 then parts[#parts + 1] = Plural(quests, "quest", "quests") end
    if deaths > 0 then parts[#parts + 1] = Plural(deaths, "death", "deaths") end
    return #parts > 0 and table.concat(parts, " · ") or Plural(#entries, "entry", "entries")
end

local function DateText(key)
    local y, m, d = key:match("(%d+)-(%d+)-(%d+)")
    return date("%d %b %Y", time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }))
end

local function ItemText(e)
    local count = tonumber(e.b) or 1
    return IF.ItemLinkByID(tonumber(e.a)) .. (count > 1 and (" x" .. count) or "")
end

local function EntryText(e)
    if e.k == "level" then return "Level " .. e.a
    elseif e.k == "quest" then return e.b ~= "" and e.b or ("Quest " .. e.a)
    elseif e.k == "zone" then return e.a
    elseif e.k == "death" then return "Died in " .. ((e.a or "") ~= "" and e.a or "an unknown place")
    end
    return ItemText(e)
end

-- The week view's texts: "Level 21 to 23", "Quests 34 (+8)", "Gold +2g"
local function Level(from, to)
    if from and to and from ~= to then return ("Level %d to %d"):format(from, to) end
    return "Level " .. (to or from or "-")
end

local function Change(now, before)
    if before == nil then return "" end
    return ("  (%+d)"):format((now or 0) - before)
end

local function Signed(copper)
    return (copper < 0 and "-" or "+") .. Money(math.abs(copper))
end

-- 1:42
local function Clock(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), math.floor(seconds % 60))
end

-- Reads the days again (on opening)
function view:Load()
    self.days = Dy.Days()
    self.infos = {}
    for i, key in ipairs(self.days) do self.infos[i] = DateText(key) .. "  " .. Info(Dy.Day(key)) end
end

-- The week of the view's weeks back, read once until the week or the characters change
function view:Numbers()
    if not self.numbers then
        -- (by calendar day at noon: a week with a clock change is not 7 * 24 hours)
        local d = date("*t")
        local t = time({ year = d.year, month = d.month, day = d.day - self.ago * 7, hour = 12 })
        self.numbers = IF.Week.Numbers(t, self.all)
    end
    return self.numbers
end

function view:RenderDays(focused)
    local days = self.days
    self.count = #days
    self.sel = math.max(1, math.min(self.sel, #days))
    local entries = {}
    for i, text in ipairs(self.infos) do entries[i] = { label = text } end
    if #entries == 0 then entries[1] = { header = "No days yet" } end
    list:Render("DAYS", entries, self.sel, focused)
    for _, r in ipairs(rows) do r:Hide() end
    local key = days[self.sel]
    if not key then
        head:SetText("Nothing written yet")
        sub:SetText("Levels, quests, places, deaths and rare loot show here.")
        self.last = 0
    else
        local day = Dy.Day(key)
        self.last = #day
        self.top = math.max(1, math.min(self.top, #day - LINES + 1))
        head:SetText(DateText(key))
        sub:SetText(#day > LINES and ("%s  -  entries %d-%d of %d"):format(Info(day), self.top,
            math.min(#day, self.top + LINES - 1), #day) or Info(day))
        for i, r in ipairs(rows) do
            local index = self.top + i - 1
            local e = day[index]
            r:SetShown(e ~= nil)
            r.index = e and index or nil
            if e then
                local tag = TAGS[e.k]
                r.item = e.k == "loot" and tonumber(e.a) or nil
                r.time:SetText(("%02d:%02d"):format(math.floor(e.t / 60) % 24, e.t % 60))
                r.tag:SetText(tag[1])
                r.tag:SetTextColor(tag[2], tag[3], tag[4])
                r.text:SetText(EntryText(e))
            end
        end
    end
end

-- Returns the panel's height
function view:RenderWeek(focused)
    local s = self:Numbers()
    local days = s.days
    span:SetText(date("%d %b", days[1].t) .. "  -  " .. date("%d %b", days[7].t))
    newer:SetAlpha(self.ago > 0 and 1 or 0.3)
    Tint(allBtn, self.all)

    local cells = {}
    if IF.Diary then
        cells[#cells + 1] = Level(s.levelFrom, s.levelTo)
        cells[#cells + 1] = "Quests " .. (s.quests or 0) .. Change(s.quests, s.prev.quests)
        cells[#cells + 1] = "Deaths " .. (s.deaths or 0)
    end
    if IF.Finances then cells[#cells + 1] = "Gold " .. Signed(s.net or 0) end
    local cellW = (WEEK_W - 2 * PAD) / math.max(#cells, 1)
    for i, fs in ipairs(stats) do
        fs:SetShown(cells[i] ~= nil)
        if cells[i] then
            fs:SetText(cells[i])
            fs:SetWidth(cellW)
            fs:SetPoint("TOPLEFT", wk, "TOPLEFT", PAD + (i - 1) * cellW, -STAT_Y)
        end
    end

    -- The rows: only the categories whose module is here
    local rowOf, n = {}, 0
    for c, cat in ipairs(CATS) do
        if IF[cat.mod] then
            n = n + 1
            rowOf[c] = n
        end
        labels[c]:SetShown(rowOf[c] ~= nil)
        if rowOf[c] then
            labels[c]:SetPoint("TOPLEFT", wk, "TOPLEFT", PAD, -(GRID_Y + (rowOf[c] - 1) * ROW_H + BAR_H / 2 - 7))
        end
    end
    local peak = {}
    for c, cat in ipairs(CATS) do
        peak[c] = 0
        for _, d in ipairs(days) do peak[c] = math.max(peak[c], d[cat.field] or 0) end
    end
    local gridH = n * ROW_H
    for i, col in ipairs(cols) do
        local day = days[i]
        col:SetPoint("TOPLEFT", wk, "TOPLEFT", PAD + LABEL_W + (i - 1) * COL_W + 2, -DAY_Y)
        col:SetSize(COL_W - 4, GRID_Y - DAY_Y + gridH)
        col.name:SetText(date("%a %d", day.t))
        col.ring:Light(i == self.wsel, not focused)
        for c, cat in ipairs(CATS) do
            local bar, v = col.bars[c], day[cat.field]
            bar:SetShown(rowOf[c] ~= nil and v ~= nil)
            if bar:IsShown() then
                local h = peak[c] > 0 and math.max(2, v / peak[c] * BAR_H) or 2
                local top = (GRID_Y - DAY_Y) + (rowOf[c] - 1) * ROW_H + BAR_H - h
                bar:SetSize(BAR_W, h)
                bar:SetPoint("TOPLEFT", col, "TOPLEFT", (COL_W - 4 - BAR_W) / 2, -top)
            end
        end
    end

    local parts = {}
    if s.bestDay then parts[#parts + 1] = "Best: " .. date("%A", days[s.bestDay].t) end
    if s.item then parts[#parts + 1] = IF.ItemLinkByID(s.item.id) end
    if s.longest then parts[#parts + 1] = "longest fight " .. Clock(s.longest) end
    local bestY = GRID_Y + gridH + 12
    best:SetText(table.concat(parts, " · "))
    best:SetPoint("TOPLEFT", wk, "TOPLEFT", PAD, -bestY)
    local h = bestY + 28
    wk:SetHeight(h)
    return h
end

-- Opens the day of the week's i-th column in the day view (a day without entries stays here)
function view:OpenDay(i)
    local key = date("%Y-%m-%d", self:Numbers().days[i].t)
    for index, k in ipairs(self.days) do
        if k == key then
            self.sel, self.top, self.mode = index, 1, "days"
            return self:Render()
        end
    end
end

function view:Render()
    if not win:IsShown() then return end
    local pad = IF.Input.Pad()
    local focused = self.focus ~= "window"
    IF.Focus.Glow(win, focused and pad)
    local week = self.mode == "week"
    list:SetShown(not week)
    right:SetShown(not week)
    wk:SetShown(week)
    Tint(tabDays, not week)
    Tint(tabWeek, week)
    local h = LIST_H
    if week then h = self:RenderWeek(focused) else self:RenderDays(focused) end
    win:SetHeight(TOP + h + MARGIN)
    -- (with the mouse its buttons, whichever window has the pad)
    if focused or not pad then
        local hint = switch and switch:Hint()
        local defs
        if week then
            defs = {
                { glyph = "DPAD_LR", text = "Day" },
                { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "Week" },
                { "PAD1", "A", "Open" },
                { "PAD3", "X", self.all and "This character" or "All characters" },
            }
        else
            defs = {
                { glyph = "DPAD_UD", text = "Choose" },
                { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "Page" },
            }
        end
        if hint then defs[#defs + 1] = hint end
        defs[#defs + 1] = { "PAD4", "Y", week and "Days" or "Week" }
        defs[#defs + 1] = { "PAD2", "B", "Close" }
        legend:Set(defs)
    else
        legend:Set(nil)
    end
end

local function SetMode(mode)
    view.mode = mode
    view:Render()
end

-- Weeks back: older (LB) or newer (RB), never past this week
local function Shift(by)
    view.ago = math.max(0, view.ago + by)
    view.numbers = nil
    view:Render()
end

local function ToggleAll()
    view.all = not view.all
    view.numbers = nil
    view:Render()
end

local function Pick(by)
    view.wsel = math.max(1, math.min(7, view.wsel + by))
    view:Render()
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

older:SetScript("OnClick", function() Shift(1) end)
newer:SetScript("OnClick", function() Shift(-1) end)
allBtn:SetScript("OnClick", ToggleAll)

tabDays = TextButton(win, "Days", 60, 22)
tabDays:SetPoint("TOPLEFT", win, "TOPLEFT", MARGIN, -8)
tabDays:SetScript("OnClick", function() SetMode("days") end)
tabWeek = TextButton(win, "Week", 60, 22)
tabWeek:SetPoint("LEFT", tabDays, "RIGHT", 4, 0)
tabWeek:SetScript("OnClick", function() SetMode("week") end)

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local function Press(name, down)
    -- (B on its release: closing on the press hands the release to the window under it)
    if name == "B" then
        if not down then win:Hide() end
        return
    end
    if not down then return end
    if name == "LT" or name == "RT" then return switch:Press(name) end
    if name == "Y" then return SetMode(view.mode == "week" and "days" or "week") end
    if view.mode == "week" then
        if name == "LEFT" then return Pick(-1)
        elseif name == "RIGHT" then return Pick(1)
        elseif name == "LB" then return Shift(1)
        elseif name == "RB" then return Shift(-1)
        elseif name == "A" then return view:OpenDay(view.wsel)
        elseif name == "X" then return ToggleAll()
        end
    elseif name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
    elseif name == "LB" then Scroll(-LINES)
    elseif name == "RB" then Scroll(LINES)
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

function Dy.Open()
    if IF.InCombat() then return IF.Print("Not in combat.") end
    view.sel, view.top, view.focus = 1, 1, "ours"
    view.mode, view.ago, view.all, view.numbers = "days", 0, false, nil
    view.wsel = (date("*t").wday + 5) % 7 + 1
    view:Load()
    switch:Take()
    if not win:IsShown() then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    win:Show()
    pad:Set(true)
    view:Render()
end

function Dy.Toggle()
    if win:IsShown() then return win:Hide() end
    Dy.Open()
end
-- (its button: a wheel's slot, a press, a corner opens it: Actions.lua)
IF.Actions.PressButton("ImprovedForeverDiaryToggle", function() Dy.Toggle() end)

-- The hotkey it had goes on as its action at login (Override.lua)
IF.OnLogin(function()
    IF.Override.Adopt("diary", IF.db.diaryKey, "diary")
    IF.db.diaryKey = nil
end)
