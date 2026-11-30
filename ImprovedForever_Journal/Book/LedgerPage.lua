-- The Ledger (ochre ribbon, the book's first page): what was earned and
-- where (Ledger.lua's sums), in three index tabs on the right edge.
--   Today: the run going on and the place now on the left page (looted,
--     at the auction house's worth and at a vendor's, sold, quests, spent,
--     and each an hour), today's places on the right (the most an hour
--     first), each a bar its loot.
--   History: the days down the left page; on the right the last fourteen
--     a stacked bar each (loot, quests, sales), the open day's sums and
--     its places.
--   Places: every place over every day on the left, sorted (loot at the
--     auction house's worth or a vendor's, per hour, time); the picked
--     one's sums, its days and what it gave most on the right.
-- A place's row opens on what it gave most. Loot worth a vendor's for now
-- (never priced at the auction house yet) is marked "~". The pad: BookPad.lua
-- hands this page its buttons (LP.Press) and asks its legend (LP.Hints).
local addonName, ns = ...
local IF = ImprovedForever
local Jn = IF.Journal
local L = Jn.Ledger

local Style = ns.Style
local FONT = Style.FONT
local J = ns.UI.Journal
local BOOK = J.BOOK
local LEFT_X, LEFT_W, RIGHT_X, RIGHT_W = BOOK.LEFT_X, BOOK.LEFT_W, BOOK.RIGHT_X, BOOK.RIGHT_W
local TOP, RIGHT_H, BOOK_H = BOOK.TOP, BOOK.RIGHT_H, BOOK.BOOK_H

local LP = {}
ns.LedgerPage = LP

-- The page and its legend drawn again, after a click (BookPad.lua's Render)
local function Redraw() ns.BookPages.RenderPad() end

-- The ribbon's cloth: ochre, an account book's
Style.RIBBONS.ochre = { cloth = { 0.55, 0.38, 0.10 }, edge = { 0.29, 0.19, 0.04 },
    drape = { 0, -0.8, -2.0, -3.4, -4.0 } }

-- The inks the sums are drawn in: loot brown, quests lapis, sales green
local LOOT, QUEST, SALES = Style.INK, Style.LAPIS, Style.TAG_COLORS.friend
local CHART_DAYS = 14
local ITEMS = 10               -- what a place gave most, shown
local REFRESH = 15             -- the open page's sums again (seconds)
local CONFIRM_FOR = 4          -- a new run asked for twice within this

local TABS = {
    { key = "today", tip = "Today", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    { key = "history", tip = "History", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
    { key = "places", tip = "Places", icon = "Interface\\Icons\\INV_Misc_Map_01" },
}
local SORTS = {
    { key = "best", label = "loot (auction)" },
    { key = "vendor", label = "loot (vendor)" },
    { key = "rate", label = "loot an hour" },
    { key = "s", label = "time" },
}

local state = { tab = "today", sel = { today = 1, history = 1, places = 1 }, pick = {}, day = nil, sort = 1, open = {} }
local page = {}

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------
-- 1234567 -> "123g 45s", 4567 -> "45s 67c", "~" before a rough one
local function Money(copper, rough)
    copper = math.floor(copper or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local text
    if g >= 100 then text = g .. "g"
    elseif g > 0 then text = g .. "g " .. s .. "s"
    elseif s > 0 then text = s .. "s " .. c .. "c"
    else text = c .. "c" end
    return (rough and "~" or "") .. text
end

local function Hour(value, seconds)
    local ph = L.PerHour(value, seconds)
    return ph and (Money(ph) .. "/h") or ""
end

local function PlaceName(p) return p.sub or p.zone end

---------------------------------------------------------------------------
-- A bar: a stroke of ink as long as its worth, the vendor's share of it
-- darker, on a faint track
---------------------------------------------------------------------------
local function Bar(parent, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(height)
    bar.track = bar:CreateTexture(nil, "BACKGROUND")
    bar.track:SetAllPoints()
    bar.track:SetColorTexture(LOOT[1], LOOT[2], LOOT[3], 0.07)
    bar.fill = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    bar.fill:SetPoint("TOPLEFT")
    bar.fill:SetPoint("BOTTOMLEFT")
    Style.Shade(bar.fill, "HORIZONTAL", LOOT[1], LOOT[2], LOOT[3], 0.55, 0.35)
    bar.part = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    bar.part:SetPoint("TOPLEFT")
    bar.part:SetPoint("BOTTOMLEFT")
    Style.Shade(bar.part, "HORIZONTAL", LOOT[1], LOOT[2], LOOT[3], 0.9, 0.7)
    -- whole, part: shares of the track (0-1)
    function bar:Set(whole, part)
        local w = self:GetWidth()
        self.fill:SetShown(whole > 0)
        self.part:SetShown(part > 0)
        self.fill:SetWidth(math.max(1, w * math.min(1, whole)))
        self.part:SetWidth(math.max(1, w * math.min(1, part)))
    end
    return bar
end

---------------------------------------------------------------------------
-- The places' rows (Today's, a day's): a zone, its areas under it, what
-- one gave most under it once opened
---------------------------------------------------------------------------
local ROW = { zone = 36, sub = 28, item = 18, gap = 8 }

local function Row(list)
    local row = CreateFrame("Button", nil, list)
    row.name = Style.Text(row, FONT.strong)
    row.name:SetWordWrap(false)
    row.value = Style.Text(row, FONT.strong)
    row.value:SetJustifyH("RIGHT")
    row.meta = Style.Text(row, FONT.small)
    row.meta:SetJustifyH("RIGHT")
    row.bar = Bar(row, 6)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetTexCoord(unpack(Style.ICON_CROP))
    row.hover = row:CreateTexture(nil, "HIGHLIGHT")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(LOOT[1], LOOT[2], LOOT[3], Style.HOVER_ALPHA)
    row.cursor = IF.Focus.Cursor(row)
    row:SetScript("OnClick", function(self)
        if not (self.item and self.item.onClick) then return end
        self.item.onClick()
        Redraw()
    end)
    row:SetScript("OnEnter", function(self)
        local it = self.item
        if not (it and it.id) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(it.id)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function ItemLook(id)
    local name, _, quality = L.ItemInfo(id)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or GetItemIcon(id)
    return name or ("item " .. id), quality, icon
end

local function UpdateRow(row, item)
    local width = row:GetWidth()
    local kind = item.kind
    local gap = kind == "gap"
    row:EnableMouse(not gap)
    row.name:SetShown(not gap)
    row.value:SetShown(not gap)
    if gap then
        row.icon:Hide()
        row.bar:Hide()
        row.meta:Hide()
        row.cursor:Hide()
        return
    end
    local indent = kind == "zone" and 0 or kind == "sub" and 14 or 28
    row.name:ClearAllPoints()
    row.value:ClearAllPoints()
    row.meta:ClearAllPoints()
    row.bar:ClearAllPoints()
    row.icon:SetShown(kind == "item")
    row.bar:SetShown(kind ~= "item")
    row.meta:SetShown(kind ~= "item")
    if kind == "item" then
        local name, quality, icon = ItemLook(item.id)
        row.icon:SetTexture(icon)
        row.icon:SetPoint("LEFT", indent, 0)
        row.name:SetFontObject(FONT.body)
        local ink = Style.QualityInk(quality) or Style.INK
        row.name:SetTextColor(ink[1], ink[2], ink[3])
        row.name:SetText(name .. "  |cff" .. Style.HEX.faded .. "x" .. item.n .. "|r")
        row.name:SetPoint("LEFT", indent + 20, 0)
        row.name:SetWidth(width - indent - 20 - 70)
        row.value:SetFontObject(FONT.small)
        row.value:SetText(Money(item.best))
        row.value:SetPoint("RIGHT", -4, 0)
    else
        local p = item.p
        local zone = kind == "zone"
        row.name:SetFontObject(zone and FONT.strong or FONT.body)
        local I = zone and Style.INK_STRONG or Style.INK
        row.name:SetTextColor(I[1], I[2], I[3])
        row.name:SetText((state.open[item.key] and "- " or "+ ") .. PlaceName(p))
        row.value:SetFontObject(zone and FONT.strong or FONT.body)
        local rate = L.Rate(p, item.today)
        row.value:SetText(rate and (Money(rate) .. "/h") or "-")
        row.value:SetPoint("TOPRIGHT", -4, -2)
        -- (worth at a vendor's to the auction house's)
        local worth = p.best > p.vendor and (Money(p.vendor) .. " \226\128\147 " .. Money(p.best, p.rough))
            or Money(p.vendor, p.rough)
        row.meta:SetText(worth .. " \194\183 " .. Jn.Played(p.s))
        row.meta:SetPoint("BOTTOMRIGHT", row.value, "BOTTOMLEFT", -12, 1)
        row.name:SetPoint("TOPLEFT", indent, -2)
        row.name:SetWidth(math.max(40, width - indent - 4 - row.value:GetStringWidth() - row.meta:GetStringWidth() - 24))
        row.bar:SetHeight(zone and 7 or 5)
        row.bar:SetPoint("TOPLEFT", indent, zone and -20 or -17)
        row.bar:SetWidth(width - indent - 4)
        local max = math.max(1, item.max)
        row.bar:Set(p.best / max, p.vendor / max)
    end
    if item.picked and LP.PadOn() then row.cursor:Point(row.name) else row.cursor:Hide() end
end

-- The rows for `places` (L.Day's), on `key`'s day. The picked row is kept by its key
-- (state.pick), as the places' order changes with their time.
local function PlaceItems(places, key)
    local items, max, n = {}, 0, 0
    local today = key == Jn.TodayKey()
    for _, z in ipairs(places) do max = math.max(max, z.best) end
    local function Add(item)
        n = n + 1
        item.n0 = n
        items[#items + 1] = item
    end
    local function Opens(rowKey)
        return function()
            state.pick[state.tab] = rowKey
            state.open[rowKey] = not state.open[rowKey] or nil
        end
    end
    local function AddItems(parent, list)
        for _, it in ipairs(L.TopItems(key, list, ITEMS)) do
            Add({ kind = "item", key = parent .. "#" .. it.id, id = it.id, n = it.n, best = it.best, height = ROW.item })
        end
    end
    for _, z in ipairs(places) do
        local zk = key .. ":" .. z.zone
        Add({ kind = "zone", p = z, key = zk, max = max, today = today, height = ROW.zone, onClick = Opens(zk) })
        if state.open[zk] then AddItems(zk, z.items) end
        if #z.subs > 1 or (z.subs[1] and z.subs[1].sub) then
            for _, s in ipairs(z.subs) do
                local sk = zk .. ":" .. (s.sub or "")
                Add({ kind = "sub", p = s, key = sk, max = max, today = today, height = ROW.sub, onClick = Opens(sk) })
                if state.open[sk] then AddItems(sk, s.items) end
            end
        end
        items[#items + 1] = { kind = "gap", height = ROW.gap }
    end
    local sel, want = state.sel[state.tab], state.pick[state.tab]
    for _, it in ipairs(items) do if want and it.key == want then sel = it.n0 end end
    for _, it in ipairs(items) do
        it.picked = it.n0 ~= nil and it.n0 == sel
        if it.picked then state.sel[state.tab], state.pick[state.tab] = sel, it.key end
    end
    return items
end

-- A list's rows set, the picked one kept in sight
local function Fill(list, items)
    list:SetData(items, true)
    local at
    for i, it in ipairs(items) do if it.picked then at = i end end
    if not at then return end
    local offset = list.offset or 0
    local used = 0
    for i = offset + 1, at do used = used + (items[i] and items[i].height or 18) end
    if at <= offset or used > list.numRows * 18 then list:SetOffset(math.max(0, at - 2)) end
end

-- The rows that can be picked (the pad's up / down)
local function Pickable(items)
    local n = 0
    for _, it in ipairs(items or {}) do if it.kind ~= "gap" then n = n + 1 end end
    return n
end

---------------------------------------------------------------------------
-- Today: the run and the place now (left), today's places (right)
---------------------------------------------------------------------------
local LIVE = { { "best", "Loot (auction)", true }, { "vendor", "Loot (vendor)", true }, { "sales", "Sales", true },
    { "quest", "Quests", true }, { "spent", "Spent", false } }

local function LiveBlock(parent, y)
    local b = { lines = {} }
    b.head = Style.Text(parent, FONT.headingRubric)
    b.head:SetPoint("TOPLEFT", LEFT_X, -y)
    b.time = Style.Text(parent, FONT.small)
    b.time:SetPoint("TOPRIGHT", parent, "TOPLEFT", LEFT_X + LEFT_W, -y)
    b.rule = parent:CreateTexture(nil, "ARTWORK")
    b.rule:SetHeight(1)
    b.rule:SetPoint("TOPLEFT", LEFT_X, -(y + 15))
    b.rule:SetWidth(LEFT_W)
    local R = Style.RUBRIC
    Style.Shade(b.rule, "HORIZONTAL", R[1], R[2], R[3], 0.6, 0)
    b.where = Style.Text(parent, FONT.faded)
    b.where:SetPoint("TOPLEFT", LEFT_X, -(y + 20))
    b.where:SetWidth(LEFT_W)
    b.where:SetWordWrap(false)
    for i, spec in ipairs(LIVE) do
        local ly = y + 40 + (i - 1) * 34
        local line = {}
        line.label = Style.Text(parent, FONT.body)
        line.label:SetPoint("TOPLEFT", LEFT_X, -ly)
        line.label:SetText(spec[2])
        line.value = Style.Text(parent, FONT.strong)
        line.value:SetPoint("TOPRIGHT", parent, "TOPLEFT", LEFT_X + LEFT_W, -ly)
        line.value:SetJustifyH("RIGHT")
        line.rate = Style.Text(parent, FONT.small)
        line.rate:SetPoint("TOPRIGHT", parent, "TOPLEFT", LEFT_X + LEFT_W, -(ly + 15))
        line.rate:SetJustifyH("RIGHT")
        line.bar = Bar(parent, 4)
        line.bar:SetPoint("TOPLEFT", LEFT_X, -(ly + 19))
        line.bar:SetWidth(LEFT_W - 70)
        b.lines[i] = line
    end
    return b
end

local function FillLive(b, sums, head, where)
    b.head:SetText(head)
    b.time:SetText(Jn.Played(sums.s))
    b.where:SetText(where or "")
    local max = math.max(1, sums.best, sums.sales, sums.quest, sums.spent)
    for i, spec in ipairs(LIVE) do
        local line, v = b.lines[i], sums[spec[1]]
        line.value:SetText(Money(v, spec[1] == "best" and sums.rough))
        line.rate:SetText(spec[3] and Hour(v, sums.s) or "")
        local share = v / max
        line.bar:Set(share, spec[1] == "best" and sums.vendor / max or share)
    end
end

local function DrawToday()
    local run, here = L.Live()
    FillLive(page.run, run, "THIS RUN", "since " .. date("%H:%M", run.from))
    FillLive(page.here, here, "HERE", here.sub and (here.sub .. ", " .. here.zone) or here.zone)
    local today = L.Day(Jn.TodayKey())
    local items = PlaceItems(today and today.places or {}, Jn.TodayKey())
    page.todayItems = items
    Fill(page.todayList, items)
    page.todayNone:SetShown(#items == 0)
    local confirm = state.confirm and GetTime() - state.confirm < CONFIRM_FOR
    page.restart:SetText(confirm and "Again for a new run" or "New run")
end

---------------------------------------------------------------------------
-- History: the days (left); the chart, the day's sums and places (right)
---------------------------------------------------------------------------
local DAY_ROW = 19

local function DayRow(list)
    local row = CreateFrame("Button", nil, list)
    row.text = Style.Text(row, FONT.body)
    row.text:SetPoint("LEFT", 13, 0)
    row.text:SetWordWrap(false)
    row.value = Style.Text(row, FONT.small)
    row.value:SetPoint("RIGHT", -4, 0)
    row.value:SetJustifyH("RIGHT")
    row.wash = row:CreateTexture(nil, "BACKGROUND")
    row.wash:SetAllPoints()
    row.hover = row:CreateTexture(nil, "HIGHLIGHT")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(LOOT[1], LOOT[2], LOOT[3], Style.HOVER_ALPHA)
    row.cursor = IF.Focus.Cursor(row)
    row:SetScript("OnClick", function(self)
        if not (self.item and self.item.onClick) then return end
        self.item.onClick()
        Redraw()
    end)
    return row
end

local function UpdateDayRow(row, item)
    local R = Style.RUBRIC
    row.wash:SetShown(item.open == true)
    if item.open then Style.Shade(row.wash, "HORIZONTAL", R[1], R[2], R[3], 0.13, 0) end
    row.text:SetFontObject(item.month and FONT.small or item.open and FONT.strong or FONT.body)
    row.text:SetText(item.text)
    row.value:SetText(item.value or "")
    if item.open and LP.PadOn() then row.cursor:Point(row.text) else row.cursor:Hide() end
end

local function DayItems(keys)
    local items, month = {}, nil
    for _, key in ipairs(keys) do
        local m = Jn.MonthTitle(key)
        if m ~= month then
            month = m
            items[#items + 1] = { month = true, text = m, height = DAY_ROW + (#items > 0 and 6 or 0) }
        end
        local d = L.Day(key)
        items[#items + 1] = { text = Jn.DayTitle(key), value = d and Money(d.best + d.sales + d.quest, d.rough),
            open = key == state.day, onClick = function() LP.OpenDay(key) end }
    end
    return items
end

local CHART = { x = 14, y = 34, w = RIGHT_W - 28, h = 130 }

local function BuildChart(parent)
    local c = { cols = {} }
    local slot = CHART.w / CHART_DAYS
    c.top = parent:CreateTexture(nil, "ARTWORK")
    c.top:SetHeight(1)
    c.top:SetPoint("TOPLEFT", CHART.x, -CHART.y)
    c.top:SetWidth(CHART.w)
    Style.Shade(c.top, "HORIZONTAL", LOOT[1], LOOT[2], LOOT[3], 0.2, 0.05)
    c.base = parent:CreateTexture(nil, "ARTWORK")
    c.base:SetHeight(1)
    c.base:SetPoint("TOPLEFT", CHART.x, -(CHART.y + CHART.h))
    c.base:SetWidth(CHART.w)
    c.base:SetColorTexture(LOOT[1], LOOT[2], LOOT[3], Style.HAIRLINE)
    c.max = Style.Text(parent, FONT.small)
    c.max:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", CHART.x, -(CHART.y - 2))
    -- (the key: what each ink is)
    local x = CHART.x + CHART.w
    for i = 3, 1, -1 do
        local spec = ({ { "Loot", LOOT }, { "Quests", QUEST }, { "Sales", SALES } })[i]
        local label = Style.Text(parent, FONT.small)
        label:SetText(spec[1])
        label:SetPoint("BOTTOMRIGHT", parent, "TOPLEFT", x, -(CHART.y - 2))
        x = x - (label:GetStringWidth() or 30) - 4
        local sw = parent:CreateTexture(nil, "ARTWORK")
        sw:SetSize(8, 8)
        sw:SetColorTexture(spec[2][1], spec[2][2], spec[2][3], 0.85)
        sw:SetPoint("BOTTOMRIGHT", parent, "TOPLEFT", x, -(CHART.y - 4))
        x = x - 8 - 10
    end
    for i = 1, CHART_DAYS do
        local col = CreateFrame("Button", nil, parent)
        col:SetSize(slot, CHART.h + 18)
        col:SetPoint("TOPLEFT", CHART.x + (i - 1) * slot, -CHART.y)
        col.parts = {}
        for k, ink in ipairs({ LOOT, QUEST, SALES }) do
            local t = col:CreateTexture(nil, "ARTWORK", nil, k)
            t:SetWidth(slot * 0.58)
            Style.Shade(t, "VERTICAL", ink[1], ink[2], ink[3], 0.9, 0.6)
            col.parts[k] = t
        end
        col.label = Style.Text(col, FONT.small)
        col.label:SetPoint("BOTTOM", col, "BOTTOM", 0, 0)
        col.mark = Style.Lozenge(col, "OVERLAY", 6, Style.RUBRIC)
        col.mark:SetPoint("TOP", col, "BOTTOM", 0, -2)
        col:SetScript("OnClick", function(self)
            LP.OpenDay(self.key)
            Redraw()
        end)
        Style.Tooltip(col, function(self)
            local d = self.key and L.Day(self.key)
            if not d then return nil end
            return { { Jn.DayTitle(self.key) }, { "Loot " .. Money(d.best, d.rough) .. " (vendor " .. Money(d.vendor) .. ")", 1, 1, 1 },
                { "Quests " .. Money(d.quest), 1, 1, 1 }, { "Sales " .. Money(d.sales), 1, 1, 1 },
                { "Spent " .. Money(d.spent), 1, 1, 1 }, { Jn.Played(d.s), 1, 1, 1 } }
        end)
        c.cols[i] = col
    end
    return c
end

-- The fourteen days round the open one, oldest left
local function DrawChart(keys)
    local c = page.chart
    local at = 1
    for i, key in ipairs(keys) do if key == state.day then at = i end end
    local first = math.max(1, math.min(at - math.floor(CHART_DAYS / 2), #keys - CHART_DAYS + 1))
    local shown, max = {}, 1
    for i = first + CHART_DAYS - 1, first, -1 do
        local key = keys[i]
        if key then
            local d = L.Day(key)
            shown[#shown + 1] = { key = key, d = d }
            max = math.max(max, d.best + d.quest + d.sales)
        end
    end
    c.max:SetText(Money(max))
    for i, col in ipairs(c.cols) do
        local s = shown[i]
        col:SetShown(s ~= nil)
        if s then
            col.key = s.key
            local y = 0
            for k, v in ipairs({ s.d.best, s.d.quest, s.d.sales }) do
                local t = col.parts[k]
                local h = CHART.h * v / max
                t:SetShown(h >= 1)
                t:ClearAllPoints()
                t:SetPoint("BOTTOM", col, "TOPLEFT", col:GetWidth() / 2, -(CHART.h - y))
                t:SetHeight(math.max(1, h))
                y = y + h
            end
            local open = s.key == state.day
            col.label:SetFontObject(open and FONT.strong or FONT.small)
            col.label:SetText(tonumber(s.key:sub(9, 10)))
            col.mark:SetShown(open)
            col:SetAlpha(open and 1 or 0.7)
        end
    end
end

local function DrawHistory()
    local keys = L.Days()
    page.historyKeys = keys
    if not state.day or not L.Day(state.day) then state.day = keys[1] end
    page.days:SetData(DayItems(keys), true)
    local d = state.day and L.Day(state.day)
    page.historyNone:SetShown(d == nil)
    page.chartFrame:SetShown(d ~= nil)
    if not d then
        page.historyList:SetData({})
        page.daySums:SetText("")
        return
    end
    DrawChart(keys)
    page.dayTitle:SetText(Jn.DayTitle(state.day))
    page.daySums:SetText(table.concat({ "Loot " .. Money(d.best, d.rough) .. " (vendor " .. Money(d.vendor) .. ")",
        "Quests " .. Money(d.quest), "Spent " .. Money(d.spent), Jn.Played(d.s) }, "  \194\183  "))
    page.daySales:SetText("Sold " .. Money(d.sales) .. ":  vendor " .. Money(d.sell) .. ",  auction " .. Money(d.sale)
        .. ",  trade " .. Money(d.trade) .. ",  mail " .. Money(d.mail))
    local items = PlaceItems(d.places, state.day)
    page.historyItems = items
    Fill(page.historyList, items)
end

---------------------------------------------------------------------------
-- Places: every place, sorted (left); the picked one (right)
---------------------------------------------------------------------------
local PLACE_ROW = 34

-- A place over every day: its per hour, today's time in it
local function PlaceRate(p)
    local today = false
    for _, d in ipairs(p.days) do today = today or d.key == Jn.TodayKey() end
    return L.Rate(p, today)
end

local function SortValue(p, key)
    if key == "rate" then return PlaceRate(p) or -1 end
    return p[key]
end

local function PlaceRow(list)
    local row = Row(list)
    row.zone = Style.Text(row, FONT.small)
    row.zone:SetWordWrap(false)
    return row
end

local function UpdatePlaceRow(row, item)
    local p, key = item.p, SORTS[state.sort].key
    local width = row:GetWidth()
    row.icon:Hide()
    row.meta:Hide()
    row.name:ClearAllPoints()
    row.name:SetFontObject(item.picked and FONT.strong or FONT.body)
    local I = Style.INK_STRONG
    row.name:SetTextColor(I[1], I[2], I[3])
    row.name:SetText(PlaceName(p))
    row.name:SetPoint("TOPLEFT", 2, -2)
    row.name:SetWidth(width - 76)
    row.value:ClearAllPoints()
    row.value:SetFontObject(FONT.body)
    local v = SortValue(p, key)
    row.value:SetText(key == "s" and Jn.Played(p.s) or key == "rate" and (v >= 0 and (Money(v) .. "/h") or "-")
        or Money(v, p.rough))
    row.value:SetPoint("TOPRIGHT", -2, -2)
    row.zone:ClearAllPoints()
    row.zone:SetPoint("TOPLEFT", 2, -17)
    row.zone:SetWidth(width - 4)
    row.zone:SetText(p.sub and p.zone or "")
    row.bar:Show()
    row.bar:ClearAllPoints()
    row.bar:SetHeight(3)
    row.bar:SetPoint("BOTTOMLEFT", 2, 2)
    row.bar:SetWidth(width - 4)
    local max = math.max(1, item.max)
    row.bar:Set(math.max(0, v) / max, key == "best" and p.vendor / max or math.max(0, v) / max)
    if item.picked and LP.PadOn() then row.cursor:Point(row.name) else row.cursor:Hide() end
end

local function DrawPlaces()
    local key = SORTS[state.sort].key
    local list = L.Places()
    table.sort(list, function(a, b)
        local va, vb = SortValue(a, key), SortValue(b, key)
        if va ~= vb then return va > vb end
        return PlaceName(a) < PlaceName(b)
    end)
    page.placeList = list
    state.sel.places = math.max(1, math.min(state.sel.places, #list))
    local max = 0
    for _, p in ipairs(list) do max = math.max(max, SortValue(p, key)) end
    local items = {}
    for i, p in ipairs(list) do
        items[i] = { p = p, max = max, picked = i == state.sel.places, height = PLACE_ROW,
            onClick = function() state.sel.places = i end }
    end
    page.sortLink:SetText("by " .. SORTS[state.sort].label)
    Fill(page.places, items)
    local p = list[state.sel.places]
    page.placeRight:SetShown(p ~= nil)
    page.placesNone:SetShown(p == nil)
    if not p then return end
    local r = page.placeRight
    r.title:SetText(PlaceName(p))
    r.zone:SetText(p.sub and p.zone or "")
    local stats = {
        { "Loot (auction)", Money(p.best, p.rough) }, { "Loot (vendor)", Money(p.vendor) },
        { "Coin", Money(p.coin) }, { "Time", Jn.Played(p.s) },
        { "An hour", PlaceRate(p) and (Money(PlaceRate(p)) .. "/h") or "-" }, { "Days", tostring(#p.days) },
    }
    for i, s in ipairs(stats) do
        r.stats[i].label:SetText(s[1])
        r.stats[i].value:SetText(s[2])
    end
    -- (its days, the latest fourteen, oldest left)
    table.sort(p.days, function(a, b) return a.key < b.key end)
    local first = math.max(1, #p.days - CHART_DAYS + 1)
    local most = 1
    for i = first, #p.days do most = math.max(most, p.days[i].best) end
    for i, col in ipairs(r.cols) do
        local d = p.days[first + i - 1]
        col:SetShown(d ~= nil)
        if d then
            col.key = d.key
            col.bar:SetHeight(math.max(1, 60 * d.best / most))
            col.label:SetText(tonumber(d.key:sub(9, 10)))
        end
    end
    -- (what it gave most, over every day)
    local top = {}
    for id, it in pairs(p.items) do top[#top + 1] = { id = id, n = it.n, best = it.best } end
    table.sort(top, function(a, b)
        if a.best ~= b.best then return a.best > b.best end
        return a.id < b.id
    end)
    for i, row in ipairs(r.items) do
        local it = top[i]
        row:SetShown(it ~= nil)
        if it then
            row.item = { kind = "item", id = it.id, n = it.n, best = it.best }
            UpdateRow(row, row.item)
        end
    end
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local function Heading(parent, text, x, y)
    local t = Style.Text(parent, FONT.headingRubric)
    t:SetPoint("TOPLEFT", x, -y)
    t:SetText(text)
    return t
end

local function Nothing(parent, x, y, w, text)
    local t = Style.Text(parent, FONT.faded)
    t:SetPoint("TOPLEFT", x, -y)
    t:SetWidth(w)
    t:SetText(text)
    return t
end

local function Build(container, panel)
    page.views = {}
    for _, tab in ipairs(TABS) do
        local view = CreateFrame("Frame", nil, container)
        view:SetAllPoints(container)
        page.views[tab.key] = view
    end
    -- (the heading on every tab: the page's and the tab's)
    local head = Style.Text(container, FONT.page)
    head:SetPoint("TOPLEFT", LEFT_X, -20)
    head:SetText("Ledger")
    page.sub = Style.Text(container, FONT.faded)
    page.sub:SetPoint("TOPLEFT", LEFT_X, -54)

    -- Today
    local v = page.views.today
    page.run = LiveBlock(v, 84)
    page.here = LiveBlock(v, 84 + 40 + #LIVE * 34 + 8)
    page.restart = Style.Link(v, FONT.body, function()
        LP.Restart()
        Redraw()
    end)
    page.restart:SetPoint("BOTTOMLEFT", LEFT_X, 34)
    Heading(v, "TODAY'S PLACES", RIGHT_X + 4, TOP + 6)
    page.todayList = J.List(v, 18, 40, Row, UpdateRow, RIGHT_W, "TOPLEFT", RIGHT_X, -(TOP + 26))
    page.todayList:SetNumRows(math.floor((RIGHT_H - 60) / 18))
    page.todayNone = Nothing(v, RIGHT_X + 4, TOP + 30, RIGHT_W - 20, "Nothing looted here today yet.")

    -- History
    v = page.views.history
    page.days = J.List(v, DAY_ROW, 30, DayRow, UpdateDayRow, LEFT_W, "TOPLEFT", LEFT_X, -84)
    page.days:SetNumRows(math.floor((BOOK_H - 84 - 34) / DAY_ROW))
    page.chartFrame = CreateFrame("Frame", nil, v)
    page.chartFrame:SetPoint("TOPLEFT", RIGHT_X, -TOP)
    page.chartFrame:SetSize(RIGHT_W, RIGHT_H)
    page.chart = BuildChart(page.chartFrame)
    page.dayTitle = Style.Text(page.chartFrame, FONT.noteWritten)
    page.dayTitle:SetPoint("TOPLEFT", CHART.x, -(CHART.y + CHART.h + 30))
    page.daySums = Style.Text(page.chartFrame, FONT.small)
    page.daySums:SetPoint("TOPLEFT", CHART.x, -(CHART.y + CHART.h + 52))
    page.daySums:SetWidth(RIGHT_W - 2 * CHART.x)
    page.daySales = Style.Text(page.chartFrame, FONT.small)
    page.daySales:SetPoint("TOPLEFT", CHART.x, -(CHART.y + CHART.h + 67))
    page.daySales:SetWidth(RIGHT_W - 2 * CHART.x)
    local listY = TOP + CHART.y + CHART.h + 88
    page.historyList = J.List(v, 18, 30, Row, UpdateRow, RIGHT_W, "TOPLEFT", RIGHT_X, -listY)
    page.historyList:SetNumRows(math.floor((TOP + RIGHT_H - listY - 30) / 18))
    page.historyNone = Nothing(v, RIGHT_X + 4, TOP + 30, RIGHT_W - 20, "No day in the ledger yet.")

    -- Places
    v = page.views.places
    page.sortLink = Style.Link(v, FONT.small, function()
        LP.Sort()
        Redraw()
    end)
    page.sortLink:SetPoint("TOPLEFT", LEFT_X, -70)
    page.places = J.List(v, 18, 30, PlaceRow, UpdatePlaceRow, LEFT_W, "TOPLEFT", LEFT_X, -92)
    page.places:SetNumRows(math.floor((BOOK_H - 92 - 34) / 18))
    page.placesNone = Nothing(v, RIGHT_X + 4, TOP + 30, RIGHT_W - 20, "No place in the ledger yet.")
    local r = CreateFrame("Frame", nil, v)
    r:SetPoint("TOPLEFT", RIGHT_X, -TOP)
    r:SetSize(RIGHT_W, RIGHT_H)
    page.placeRight = r
    r.title = Style.Text(r, FONT.titleSmall)
    r.title:SetPoint("TOPLEFT", 12, -6)
    r.title:SetWidth(RIGHT_W - 24)
    r.title:SetWordWrap(false)
    r.zone = Style.Text(r, FONT.faded)
    r.zone:SetPoint("TOPLEFT", 12, -34)
    r.stats = {}
    for i = 1, 6 do
        local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 12 + col * 226, 62 + line * 22
        local s = {}
        s.label = Style.Text(r, FONT.body)
        s.label:SetPoint("TOPLEFT", x, -y)
        s.value = Style.Text(r, FONT.strong)
        s.value:SetPoint("TOPRIGHT", r, "TOPLEFT", x + 210, -y)
        s.value:SetJustifyH("RIGHT")
        r.stats[i] = s
    end
    Heading(r, "BY DAY", 12, 138)
    r.cols = {}
    local slot = (RIGHT_W - 24) / CHART_DAYS
    for i = 1, CHART_DAYS do
        local col = CreateFrame("Button", nil, r)
        col:SetSize(slot, 78)
        col:SetPoint("TOPLEFT", 12 + (i - 1) * slot, -156)
        col.bar = col:CreateTexture(nil, "ARTWORK")
        col.bar:SetWidth(slot * 0.55)
        col.bar:SetPoint("BOTTOM", col, "BOTTOM", 0, 16)
        Style.Shade(col.bar, "VERTICAL", LOOT[1], LOOT[2], LOOT[3], 0.9, 0.6)
        col.label = Style.Text(col, FONT.small)
        col.label:SetPoint("BOTTOM", 0, 0)
        col:SetScript("OnClick", function(self)
            if not self.key then return end
            LP.SetTab("history")
            LP.OpenDay(self.key)
            Redraw()
        end)
        r.cols[i] = col
    end
    Heading(r, "GAVE MOST", 12, 252)
    r.items = {}
    for i = 1, ITEMS do
        local row = Row(r)
        row:SetHeight(ROW.item)
        row:SetPoint("TOPLEFT", 0, -(270 + (i - 1) * 22))
        row:SetWidth(RIGHT_W - 12)
        r.items[i] = row
    end

    -- The index tabs, down the right edge, over the window's focus glow
    page.tabs = {}
    local glow = panel.FrameGlow
    for i, tab in ipairs(TABS) do
        local t = Style.SideTab(container, "map", tab.tip, function()
            LP.SetTab(tab.key)
            Redraw()
        end)
        t.icon:SetTexture(tab.icon)
        if glow then t:SetFrameLevel(glow:GetFrameLevel() + 2) end
        t:SetPoint("TOPLEFT", container, "TOPRIGHT", 0, -(70 + (i - 1) * 44))
        page.tabs[tab.key] = t
    end
end

local SUB = { today = "Today, so far", history = "Day by day", places = "Every place" }

function LP.Draw()
    if not page.views then return end
    for key, view in pairs(page.views) do view:SetShown(key == state.tab) end
    for key, t in pairs(page.tabs) do t:SetSelected(key == state.tab) end
    page.sub:SetText(SUB[state.tab])
    if state.tab == "today" then DrawToday()
    elseif state.tab == "history" then DrawHistory()
    else DrawPlaces() end
end

-- Today's sums again now and then while they are open
local ticker
local function Tick()
    if not ns.UI.JournalShowing("ledger") then
        ticker:Cancel()
        ticker = nil
        return
    end
    if state.tab == "today" then LP.Draw() end
end

local function Refresh()
    LP.Draw()
    if not ticker then ticker = C_Timer.NewTicker(REFRESH, Tick) end
end

---------------------------------------------------------------------------
-- What the pad and the mouse do: each changes the state, then the book
-- draws the page and its legend once (BookPad.lua's Render)
---------------------------------------------------------------------------
function LP.PadOn() return ns.BookPages.PadOn and ns.BookPages.PadOn() end

-- The book opened: on Today
function LP.Opened() state.tab = "today" end

function LP.SetTab(key)
    if key == state.tab then return end
    state.tab = key
    Style.PlaySound("pageTurn")
end

function LP.OpenDay(key)
    if not key or key == state.day then return end
    state.day = key
    state.sel.history, state.pick.history = 1, nil
    Style.PlaySound("pageTurn")
end

function LP.Sort()
    state.sort = state.sort % #SORTS + 1
    state.sel.places = 1
end

function LP.Restart()
    if state.confirm and GetTime() - state.confirm < CONFIRM_FOR then
        state.confirm = nil
        L.Restart()
        Style.PlaySound("pageTurn")
    else
        state.confirm = GetTime()
        C_Timer.After(CONFIRM_FOR, function() if ns.UI.JournalShowing("ledger") then LP.Draw() end end)
    end
end

local function Move(step)
    if state.tab == "places" then
        local n = #(page.placeList or {})
        state.sel.places = math.max(1, math.min(n, state.sel.places + step))
        return
    end
    local items = state.tab == "today" and page.todayItems or page.historyItems
    local n = Pickable(items)
    state.sel[state.tab] = math.max(1, math.min(n, state.sel[state.tab] + step))
    state.pick[state.tab] = nil
end

local function Picked()
    if state.tab == "places" then return nil end
    local items = state.tab == "today" and page.todayItems or page.historyItems
    for _, it in ipairs(items or {}) do if it.picked then return it end end
end

local function Day(step)
    local keys = page.historyKeys or L.Days()
    for i, key in ipairs(keys) do
        -- (the newest first: left is older)
        if key == state.day then return LP.OpenDay(keys[i - step]) end
    end
end

-- A button on the page: true when it did something here
function LP.Press(name)
    if name == "UP" or name == "DOWN" then Move(name == "UP" and -1 or 1)
    elseif name == "LEFT" or name == "RIGHT" then
        if state.tab == "history" then Day(name == "LEFT" and -1 or 1) end
    elseif name == "A" then
        local it = Picked()
        if it and it.onClick then it.onClick() end
    elseif name == "X" then
        local nxt
        for i, tab in ipairs(TABS) do
            if tab.key == state.tab then nxt = TABS[i % #TABS + 1].key end
        end
        LP.SetTab(nxt)
    elseif name == "Y" then
        if state.tab == "today" then LP.Restart() elseif state.tab == "places" then LP.Sort() end
    else
        return false
    end
    return true
end

-- The legend's entries for this page, before the book's own
function LP.Hints(defs)
    defs[#defs + 1] = { { "PADDUP", "PADDDOWN" }, { "UP", "DOWN" }, "Pick", pad = true }
    if state.tab ~= "places" then defs[#defs + 1] = { "PAD1", "A", "Open", pad = true } end
    if state.tab == "history" then defs[#defs + 1] = { { "PADDLEFT", "PADDRIGHT" }, { "LEFT", "RIGHT" }, "Day", pad = true } end
    defs[#defs + 1] = { "PAD3", "X", "Next Tab", pad = true }
    if state.tab == "today" then defs[#defs + 1] = { "PAD4", "Y", "New Run", pad = true }
    elseif state.tab == "places" then defs[#defs + 1] = { "PAD4", "Y", "Sort", pad = true } end
end

J.RegisterPage("ledger", {
    order = 5, leaf = 1, buildOrder = 5,
    ribbon = { colour = "ochre", label = "Ledger" },
    build = Build,
    refresh = Refresh,
})
