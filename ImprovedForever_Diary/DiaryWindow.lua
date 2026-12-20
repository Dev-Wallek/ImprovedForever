-- The Diary window: your days down the left (the date, the level reached,
-- quests and deaths), the picked day's timeline on the right in time order,
-- paged when the day is long.
local IF = ImprovedForever
local Dy = IF.Diary
local UI = IF.UI

local SIDE_W, ROWS, GAP, MARGIN, TOP, PAD = 330, 12, 10, 16, 34, 14
local LIST_H = 38 + ROWS * 30
local W = 860
local H = TOP + LIST_H + MARGIN
local RIGHT_W = W - 2 * MARGIN - SIDE_W - GAP
local LINES, LINE_Y, LINE_H = 13, 64, 24
local TIME_W, TAG_W = 44, 50

local view = { sel = 1, top = 1, focus = "ours", days = {}, infos = {} }
Dy.Window = view
-- (for the check: where the timeline's rows sit)
Dy.Layout = { rows = LINES, panelH = LIST_H, rowTop = function(i) return LINE_Y + (i - 1) * LINE_H end, rowH = LINE_H }

local TAGS = {
    level = { "Level", 1, 0.82, 0 }, quest = { "Quest", 0.4, 0.8, 1 }, zone = { "Zone", 0.6, 0.9, 0.5 },
    death = { "Died", 1, 0.3, 0.3 }, loot = { "Loot", 0.64, 0.21, 0.93 },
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

local legend = IF.InputLegend(win)
legend:SetPoint("TOP", win, "BOTTOM", 0, -4)
legend:SetFrameLevel(win:GetFrameLevel() + 5)
local switch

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
    local get = C_Item and C_Item.GetItemInfo or GetItemInfo
    local link = select(2, get(tonumber(e.a)))
    local count = tonumber(e.b) or 1
    return (link or ("Item " .. e.a)) .. (count > 1 and (" x" .. count) or "")
end

local function EntryText(e)
    if e.k == "level" then return "Level " .. e.a
    elseif e.k == "quest" then return e.b ~= "" and e.b or ("Quest " .. e.a)
    elseif e.k == "zone" then return e.a
    elseif e.k == "death" then return "Died in " .. ((e.a or "") ~= "" and e.a or "an unknown place")
    end
    return ItemText(e)
end

-- Reads the days again (on opening)
function view:Load()
    self.days = Dy.Days()
    self.infos = {}
    for i, key in ipairs(self.days) do self.infos[i] = DateText(key) .. "  " .. Info(Dy.Day(key)) end
end

function view:Render()
    if not win:IsShown() then return end
    local pad = IF.Input.Pad()
    local focused = self.focus ~= "window"
    IF.Focus.Glow(win, focused and pad)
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
    if focused and pad then
        local defs = {
            { glyph = "DPAD_UD", text = "Choose" },
            { { "PADLSHOULDER", "PADRSHOULDER" }, { "LB", "RB" }, "Page" },
        }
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
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PAD2 = "B", PADLSHOULDER = "LB",
    PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local function Press(name, down)
    -- (B on its release: closing on the press hands the release to the window under it)
    if name == "B" then
        if not down then win:Hide() end
        return
    end
    if not down then return end
    if name == "LT" or name == "RT" then return switch:Press(name)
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

---------------------------------------------------------------------------
-- Its hotkey: a button, or one held + one pressed, watched, not taken over.
-- And a keyboard key (Binds.lua).
---------------------------------------------------------------------------
function Dy.Key()
    return IF.db and IF.db.diaryKey or nil
end

IF.Binds.Watch({ name = "diary window", key = Dy.Key, when = IF.Binds.WorldWatch, run = Dy.Toggle })

local Binds = IF.Binds
Binds.Add({
    id = "diary", label = "Diary", group = "Other",
    icon = IF.TEX .. "ic_mod_journal", context = "world", order = 38,
    desc = "Opens / closes the Diary window",
    tip = "Opens / closes the Diary window: your days with their levels, quests, places, deaths and rare loot."
        .. " Watched only: the buttons keep their own actions too.",
    accepts = Binds.NotDouble,
    specs = function() return Binds.One(Dy.Key()) end,
    set = function(spec) IF.db.diaryKey = spec or false end,
    reset = function() IF.db.diaryKey = nil end,
    run = function(down) if down then Dy.Toggle() end end,
})
