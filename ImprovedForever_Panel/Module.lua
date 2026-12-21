-- Improved Forever: Panel. A slim leather bar across the top of small
-- displays (experience, quest experience, time to the next level, weapon
-- skill, money, gear), each a block of its own (P.Add, a file each; its
-- tab: PanelEditor.lua) with an icon, a gold diamond between neighbours,
-- progress on the left, money and gear on the right, a golden line along
-- the bottom edge. Only frames of ours, nothing of the game's moved; a
-- block's text is set again on its own events alone, nothing runs on a timer
-- (a module may have its block set again at its own pace: P.Update).
local IF = ImprovedForever

IF.AddModule({ key = "panel", label = "Panel", icon = IF.TEX .. "ic_mod_panel", addon = ... })

local P = {}
IF.Panel = P

local DEFAULTS = {
    hidden = {},      -- block key -> true: not shown
    order = {},       -- block keys, first first (blocks added later after them)
    session = false,  -- money: this session's gain beside it
    xpNumbers = false, -- experience: the points and those to go, not the share
    restReminder = true, -- rested reminders in the chat (Rested.lua)
    restTips = false,  -- each with what to do
}

function P.Settings()
    IF.db.panel = IF.db.panel or {}
    local s = IF.db.panel
    for k, v in pairs(DEFAULTS) do
        if s[k] == nil then s[k] = type(v) == "table" and {} or v end
    end
    return s
end

-- Leather as a book's cover, darker, as a gradient (bottom, top)
local LEATHER_BOTTOM = { 0.16, 0.07, 0.035, 0.92 }
local LEATHER_TOP = { 0.25, 0.11, 0.055, 0.92 }
local LINE_ATLAS = "UI-World-Quest-golden-line"   -- (Forever's own legend trim)
local V_PAD, ICON_GAP, FALLBACK_LINE_H = 4, 4, 4

local bar = CreateFrame("Frame", nil, UIParent)
bar:SetFrameStrata("LOW")
bar:SetPoint("TOPLEFT")
bar:SetPoint("TOPRIGHT")
bar:Hide()
local bg = bar:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(1, 1, 1, 1)   -- (white, so the gradient's colours show as they are)
bg:SetGradient("VERTICAL", CreateColor(unpack(LEATHER_BOTTOM)), CreateColor(unpack(LEATHER_TOP)))
local line = bar:CreateTexture(nil, "ARTWORK")
line:SetPoint("BOTTOMLEFT")
line:SetPoint("BOTTOMRIGHT")
line:SetAtlas(LINE_ATLAS, true)

local blocks, byEvent = {}, {}
local events = CreateFrame("Frame")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")

-- def: { key, label, side = "left" (default) | "right", icon = a texture
-- path or a function returning one (or nil), events = { event... },
-- text = fn(event, ...) -> its line (the event's name and arguments, none
-- on a refresh; nil: nothing to show now, false: kept as it is),
-- tip = fn(tooltip), click = fn(button) (a mouse button's name) }
function P.Add(def)
    local b = CreateFrame("Frame", nil, bar)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("LEFT")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT")
    b.def = def
    b:EnableMouse(true)
    b:SetScript("OnEnter", function(self)
        if not def.tip then return end
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
        def.tip(GameTooltip)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("OnMouseUp", function(_, button)
        if def.click then def.click(button) end
    end)
    blocks[#blocks + 1] = b
    for _, event in ipairs(def.events) do
        if not byEvent[event] then
            byEvent[event] = {}
            events:RegisterEvent(event)
        end
        table.insert(byEvent[event], b)
    end
    return b
end

local function SideOf(b)
    return b.def.side or "left"
end

-- The blocks in the order set, those not in it after them (before login:
-- as added); only one side's when given
function P.Blocks(side)
    local list, seen = {}, {}
    local byKey = {}
    for _, b in ipairs(blocks) do byKey[b.def.key] = b end
    local function Put(b)
        if not side or SideOf(b) == side then list[#list + 1] = b end
    end
    for _, key in ipairs(IF.db and P.Settings().order or {}) do
        if byKey[key] and not seen[key] then
            Put(byKey[key])
            seen[key] = true
        end
    end
    for _, b in ipairs(blocks) do
        if not seen[b.def.key] then Put(b) end
    end
    return list
end

-- A block one place earlier (dir -1) or later (1) among those of its side
function P.Move(key, dir)
    local all = P.Blocks()
    for i, b in ipairs(all) do
        if b.def.key == key then
            local j = i + dir
            while all[j] and SideOf(all[j]) ~= SideOf(b) do j = j + dir end
            if all[j] then all[i], all[j] = all[j], all[i] end
            break
        end
    end
    local order = {}
    for i, b in ipairs(all) do order[i] = b.def.key end
    P.Settings().order = order
    P.Layout()
end

-- The text's size, and the icon's (a little over it)
local function Sizes(b)
    local size = select(2, b.text:GetFont()) or 10
    return size, size + 4
end

local function Refresh(b, ...)
    local value = b.def.text(...)
    if value == false then return end
    b.value, b.live = value, value ~= nil
    b.text:SetText(value or "")
    local _, icon = Sizes(b)
    local path = b.def.icon
    if type(path) == "function" then path = path() end
    b.text:ClearAllPoints()
    local width = b.text:GetStringWidth()
    if path then
        if type(path) == "string" and not path:find("[\\/]") then b.icon:SetAtlas(path) else b.icon:SetTexture(path) end
        b.icon:SetSize(icon, icon)
        b.icon:Show()
        b.text:SetPoint("LEFT", b.icon, "RIGHT", ICON_GAP, 0)
        width = width + icon + ICON_GAP
    else
        b.icon:Hide()
        b.text:SetPoint("LEFT")
    end
    b:SetWidth(math.max(1, width))
end

local diamonds = {}
P.diamonds = diamonds   -- (for the load check)
local function Diamond(n, size)
    local d = diamonds[n]
    if not d then
        d = bar:CreateTexture(nil, "ARTWORK")
        d:SetColorTexture(1, 0.82, 0)   -- (the game's gold, NORMAL_FONT_COLOR)
        d:SetRotation(math.pi / 4)
        diamonds[n] = d
    end
    d:SetSize(size, size)
    d:Show()
    return d
end

-- A group's width: its blocks and the separators between them
local function Width(list, sep)
    local w = 0
    for i, b in ipairs(list) do w = w + b:GetWidth() + (i > 1 and sep or 0) end
    return w
end

-- A group from its edge inward (side: "left" or "right"), a diamond between
-- neighbours; the list's first is the one nearest the left
local function Place(list, side, m, used)
    local x = m.margin
    local from, to, step = 1, #list, 1
    if side == "right" then from, to, step = #list, 1, -1 end
    local point, sign = side:upper(), side == "left" and 1 or -1
    for i = from, to, step do
        local b = list[i]
        b:ClearAllPoints()
        b:SetPoint(point, bar, point, sign * x, m.y)
        x = x + b:GetWidth()
        if i ~= to then
            used.n = used.n + 1
            Diamond(used.n, m.diamond):SetPoint("CENTER", bar, point, sign * (x + m.gap + m.diamond / 2), m.y)
            x = x + m.sep
        end
    end
end

function P.Layout()
    if not IF.db or #blocks == 0 then return end
    local s = P.Settings()
    local size, icon = Sizes(blocks[1])
    local m = { margin = 2 * size, gap = size, diamond = math.floor(size / 2) }
    m.sep = 2 * m.gap + m.diamond
    local lineH = line:GetHeight()
    if not lineH or lineH <= 0 then lineH = FALLBACK_LINE_H end
    local row = math.max(icon, size)
    m.y = lineH / 2   -- (the content's middle: above the golden line)

    local sides = { left = {}, right = {} }
    for _, b in ipairs(P.Blocks()) do
        local on = not s.hidden[b.def.key] and b.live
        b:SetShown(on)
        b:SetHeight(row)
        if on then table.insert(sides[SideOf(b)], b) end
    end
    -- (the left group gives way, from its end, to a gap before the right one)
    local room = UIParent:GetWidth() - 2 * m.margin - m.gap
    if #sides.right > 0 then room = room - Width(sides.right, m.sep) end
    while #sides.left > 0 and Width(sides.left, m.sep) > room do
        table.remove(sides.left):Hide()
    end

    for _, d in ipairs(diamonds) do d:Hide() end
    local used = { n = 0 }
    Place(sides.left, "left", m, used)
    Place(sides.right, "right", m, used)
    bar:SetHeight(row + 2 * V_PAD + lineH)
    bar:SetShown(#sides.left + #sides.right > 0)
end

-- Every block's line set again (a setting a block reads changed)
function P.Refresh()
    for _, b in ipairs(blocks) do Refresh(b) end
    P.Layout()
end

-- One block's line set again, by its key
function P.Update(key)
    if not IF.db then return end
    for _, b in ipairs(blocks) do
        if b.def.key == key then Refresh(b) end
    end
    P.Layout()
end

events:SetScript("OnEvent", function(_, event, ...)
    if not IF.db then return end
    for _, b in ipairs(byEvent[event] or {}) do Refresh(b, event, ...) end
    P.Layout()
end)

IF.OnLogin(P.Refresh)
