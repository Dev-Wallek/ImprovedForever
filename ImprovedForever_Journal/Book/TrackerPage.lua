-- A tracker's page of the book: ns.TrackerPage(spec), what a tracker kept
-- by place and day (the Ledger's gold: LedgerPage.lua, the fights' damage:
-- DamagePage.lua), in three index tabs on the right edge.
--   Today: the run going on and the place now on the left page, today's
--     places on the right, each a bar.
--   History: the days down the left page; on the right fourteen of them a
--     bar each, the open day's sums and its places.
--   Places: every place over every day on the left, sorted; the picked
--     one's sums, its days and its entries on the right.
-- A place's row opens on its entries (what it gave, what was cast there).
-- The pad: BookPad.lua hands the page its buttons (page.Press) and asks its
-- legend (page.Hints).
--
-- spec = {
--   key, title, order, leaf, ribbon   the page (J.RegisterPage)
--   icon              Today's index tab
--   data              Live() -> run, here; Restart(); Day(key); Days(); Places();
--                     Top(key, items, max) -> entries
--   time(s)           seconds in words
--   live              the run's lines: { label, text(sums), rate(sums)?, bar(sums)? -> whole, part (0-1) }
--   worth(p)          a place's bar: whole, part
--   rate(p, today), meta(p)           a place's words, right and beside it
--   entry(e) -> name, ink, icon, value            an entry's row
--   tip(e)            fills GameTooltip for it
--   chart             the days' stacked bars: { label, ink, value(day) }; amount(v): its top in words
--   dayValue(day), dayTip(day), daySums(day) -> line, line    a day's words
--   sorts             { label, value(p), text(p), part(p)? }
--   stats(p)          six { label, text }
--   byDay(d)          a place's day's bar; placeTop(p, max) -> entries, the most first
--   top               the entries' heading
--   none              { today(), history, places }: said where nothing is kept
-- }
local addonName, ns = ...
local IF = ImprovedForever
local Jn = IF.Journal

local Style = ns.Style
local FONT = Style.FONT
local J = ns.UI.Journal
local BOOK = J.BOOK
local LEFT_X, LEFT_W, RIGHT_X, RIGHT_W = BOOK.LEFT_X, BOOK.LEFT_W, BOOK.RIGHT_X, BOOK.RIGHT_W
local TOP, RIGHT_H, BOOK_H = BOOK.TOP, BOOK.RIGHT_H, BOOK.BOOK_H

local INK = Style.INK
local CHART_DAYS = 14
local ENTRIES = 10             -- a place's entries shown
local REFRESH = 15             -- the open page's sums again (seconds)
local CONFIRM_FOR = 4          -- a new run asked for twice within this
local ROW = { zone = 36, sub = 28, item = 18, gap = 8 }
local DAY_ROW, PLACE_ROW = 19, 34
local CHART = { x = 14, y = 34, w = RIGHT_W - 28, h = 130 }
local SUB = { today = "Today, so far", history = "Day by day", places = "Every place" }

-- The page and its legend drawn again, after a click (BookPad.lua's Render)
local function Redraw() ns.BookPages.RenderPad() end

local function PadOn() return ns.BookPages.PadOn and ns.BookPages.PadOn() end

local function PlaceName(p) return p.sub or p.zone end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
-- A bar: a stroke of ink as long as its worth, a part of it darker, on a
-- faint track
local function Bar(parent, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(height)
    bar.track = bar:CreateTexture(nil, "BACKGROUND")
    bar.track:SetAllPoints()
    bar.track:SetColorTexture(INK[1], INK[2], INK[3], 0.07)
    bar.fill = bar:CreateTexture(nil, "ARTWORK", nil, 1)
    bar.fill:SetPoint("TOPLEFT")
    bar.fill:SetPoint("BOTTOMLEFT")
    Style.Shade(bar.fill, "HORIZONTAL", INK[1], INK[2], INK[3], 0.55, 0.35)
    bar.part = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    bar.part:SetPoint("TOPLEFT")
    bar.part:SetPoint("BOTTOMLEFT")
    Style.Shade(bar.part, "HORIZONTAL", INK[1], INK[2], INK[3], 0.9, 0.7)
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

-- A row's click (its item's own), its light under the mouse, its cursor
local function Clickable(row)
    row.hover = row:CreateTexture(nil, "HIGHLIGHT")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(INK[1], INK[2], INK[3], Style.HOVER_ALPHA)
    row.cursor = IF.Focus.Cursor(row)
    row:SetScript("OnClick", function(self)
        if not (self.item and self.item.onClick) then return end
        self.item.onClick()
        Redraw()
    end)
end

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
    Clickable(row)
    return row
end

local function UpdateDayRow(row, item)
    local R = Style.RUBRIC
    row.wash:SetShown(item.open == true)
    if item.open then Style.Shade(row.wash, "HORIZONTAL", R[1], R[2], R[3], 0.13, 0) end
    row.text:SetFontObject(item.month and FONT.small or item.open and FONT.strong or FONT.body)
    row.text:SetText(item.text)
    row.value:SetText(item.value or "")
    if item.open and PadOn() then row.cursor:Point(row.text) else row.cursor:Hide() end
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

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
function ns.TrackerPage(spec)
    local TP = {}
    local data = spec.data
    local TABS = {
        { key = "today", tip = "Today", icon = spec.icon },
        { key = "history", tip = "History", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
        { key = "places", tip = "Places", icon = "Interface\\Icons\\INV_Misc_Map_01" },
    }
    local state = { tab = "today", sel = { today = 1, history = 1, places = 1 }, pick = {}, day = nil, sort = 1, open = {} }
    local page = {}

    -----------------------------------------------------------------------
    -- The places' rows (Today's, a day's): a zone, its areas under it, the
    -- entries of one under it once opened
    -----------------------------------------------------------------------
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
        Clickable(row)
        row:SetScript("OnEnter", function(self)
            local it = self.item
            if not (it and it.entry) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            spec.tip(it.entry)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return row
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
            local name, ink, icon, value = spec.entry(item.entry)
            row.icon:SetTexture(icon)
            row.icon:SetPoint("LEFT", indent, 0)
            row.name:SetFontObject(FONT.body)
            row.name:SetTextColor(ink[1], ink[2], ink[3])
            row.name:SetText(name)
            row.name:SetPoint("LEFT", indent + 20, 0)
            row.name:SetWidth(width - indent - 20 - 70)
            row.value:SetFontObject(FONT.small)
            row.value:SetText(value)
            row.value:SetPoint("RIGHT", -4, 0)
        else
            local p = item.p
            local zone = kind == "zone"
            row.name:SetFontObject(zone and FONT.strong or FONT.body)
            local I = zone and Style.INK_STRONG or INK
            row.name:SetTextColor(I[1], I[2], I[3])
            row.name:SetText((state.open[item.key] and "- " or "+ ") .. PlaceName(p))
            row.value:SetFontObject(zone and FONT.strong or FONT.body)
            row.value:SetText(spec.rate(p, item.today))
            row.value:SetPoint("TOPRIGHT", -4, -2)
            row.meta:SetText(spec.meta(p))
            row.meta:SetPoint("BOTTOMRIGHT", row.value, "BOTTOMLEFT", -12, 1)
            row.name:SetPoint("TOPLEFT", indent, -2)
            row.name:SetWidth(math.max(40, width - indent - 4 - row.value:GetStringWidth() - row.meta:GetStringWidth() - 24))
            row.bar:SetHeight(zone and 7 or 5)
            row.bar:SetPoint("TOPLEFT", indent, zone and -20 or -17)
            row.bar:SetWidth(width - indent - 4)
            local max = math.max(1, item.max)
            local whole, part = spec.worth(p)
            row.bar:Set(whole / max, part / max)
        end
        if item.picked and PadOn() then row.cursor:Point(row.name) else row.cursor:Hide() end
    end

    -- The rows for `places` (data.Day's), on `key`'s day. The picked row is kept by its key
    -- (state.pick), as the places' order changes with their time.
    local function PlaceItems(places, key)
        local items, max, n = {}, 0, 0
        local today = key == Jn.TodayKey()
        for _, z in ipairs(places) do max = math.max(max, (spec.worth(z))) end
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
        local function AddEntries(parent, list)
            for _, e in ipairs(data.Top(key, list, ENTRIES)) do
                Add({ kind = "item", key = parent .. "#" .. e.id, entry = e, height = ROW.item })
            end
        end
        for _, z in ipairs(places) do
            local zk = key .. ":" .. z.zone
            Add({ kind = "zone", p = z, key = zk, max = max, today = today, height = ROW.zone, onClick = Opens(zk) })
            if state.open[zk] then AddEntries(zk, z.items) end
            if #z.subs > 1 or (z.subs[1] and z.subs[1].sub) then
                for _, s in ipairs(z.subs) do
                    local sk = zk .. ":" .. (s.sub or "")
                    Add({ kind = "sub", p = s, key = sk, max = max, today = today, height = ROW.sub, onClick = Opens(sk) })
                    if state.open[sk] then AddEntries(sk, s.items) end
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

    -----------------------------------------------------------------------
    -- Today: the run and the place now (left), today's places (right)
    -----------------------------------------------------------------------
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
        for i, def in ipairs(spec.live) do
            local ly = y + 40 + (i - 1) * 34
            local line = {}
            line.label = Style.Text(parent, FONT.body)
            line.label:SetPoint("TOPLEFT", LEFT_X, -ly)
            line.label:SetText(def.label)
            line.value = Style.Text(parent, FONT.strong)
            line.value:SetPoint("TOPRIGHT", parent, "TOPLEFT", LEFT_X + LEFT_W, -ly)
            line.value:SetJustifyH("RIGHT")
            line.rate = Style.Text(parent, FONT.small)
            line.rate:SetPoint("TOPRIGHT", parent, "TOPLEFT", LEFT_X + LEFT_W, -(ly + 15))
            line.rate:SetJustifyH("RIGHT")
            if def.bar then
                line.bar = Bar(parent, 4)
                line.bar:SetPoint("TOPLEFT", LEFT_X, -(ly + 19))
                line.bar:SetWidth(LEFT_W - 70)
            end
            b.lines[i] = line
        end
        return b
    end

    local function FillLive(b, sums, head, where)
        b.head:SetText(head)
        b.time:SetText(spec.time(sums.s))
        b.where:SetText(where or "")
        for i, def in ipairs(spec.live) do
            local line = b.lines[i]
            line.value:SetText(def.text(sums))
            line.rate:SetText(def.rate and def.rate(sums) or "")
            if def.bar then line.bar:Set(def.bar(sums)) end
        end
    end

    local function DrawToday()
        local run, here = data.Live()
        FillLive(page.run, run, "THIS RUN", "since " .. date("%H:%M", run.from))
        FillLive(page.here, here, "HERE", here.sub and (here.sub .. ", " .. here.zone) or here.zone)
        local today = data.Day(Jn.TodayKey())
        local items = PlaceItems(today and today.places or {}, Jn.TodayKey())
        page.todayItems = items
        Fill(page.todayList, items)
        page.todayNone:SetShown(#items == 0)
        page.todayNone:SetText(spec.none.today())
        local confirm = state.confirm and GetTime() - state.confirm < CONFIRM_FOR
        page.restart:SetText(confirm and "Again for a new run" or "New run")
    end

    -----------------------------------------------------------------------
    -- History: the days (left); the chart, the day's sums and places (right)
    -----------------------------------------------------------------------
    local function DayItems(keys)
        local items, month = {}, nil
        for _, key in ipairs(keys) do
            local m = Jn.MonthTitle(key)
            if m ~= month then
                month = m
                items[#items + 1] = { month = true, text = m, height = DAY_ROW + (#items > 0 and 6 or 0) }
            end
            local d = data.Day(key)
            items[#items + 1] = { text = Jn.DayTitle(key), value = d and spec.dayValue(d),
                open = key == state.day, onClick = function() TP.OpenDay(key) end }
        end
        return items
    end

    local function BuildChart(parent)
        local c = { cols = {} }
        local slot = CHART.w / CHART_DAYS
        c.top = parent:CreateTexture(nil, "ARTWORK")
        c.top:SetHeight(1)
        c.top:SetPoint("TOPLEFT", CHART.x, -CHART.y)
        c.top:SetWidth(CHART.w)
        Style.Shade(c.top, "HORIZONTAL", INK[1], INK[2], INK[3], 0.2, 0.05)
        c.base = parent:CreateTexture(nil, "ARTWORK")
        c.base:SetHeight(1)
        c.base:SetPoint("TOPLEFT", CHART.x, -(CHART.y + CHART.h))
        c.base:SetWidth(CHART.w)
        c.base:SetColorTexture(INK[1], INK[2], INK[3], Style.HAIRLINE)
        c.max = Style.Text(parent, FONT.small)
        c.max:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", CHART.x, -(CHART.y - 2))
        -- (the key: what each ink is)
        local x = CHART.x + CHART.w
        for i = #spec.chart, 1, -1 do
            local def = spec.chart[i]
            local label = Style.Text(parent, FONT.small)
            label:SetText(def.label)
            label:SetPoint("BOTTOMRIGHT", parent, "TOPLEFT", x, -(CHART.y - 2))
            x = x - (label:GetStringWidth() or 30) - 4
            local sw = parent:CreateTexture(nil, "ARTWORK")
            sw:SetSize(8, 8)
            sw:SetColorTexture(def.ink[1], def.ink[2], def.ink[3], 0.85)
            sw:SetPoint("BOTTOMRIGHT", parent, "TOPLEFT", x, -(CHART.y - 4))
            x = x - 8 - 10
        end
        for i = 1, CHART_DAYS do
            local col = CreateFrame("Button", nil, parent)
            col:SetSize(slot, CHART.h + 18)
            col:SetPoint("TOPLEFT", CHART.x + (i - 1) * slot, -CHART.y)
            col.parts = {}
            for k, def in ipairs(spec.chart) do
                local t = col:CreateTexture(nil, "ARTWORK", nil, k)
                t:SetWidth(slot * 0.58)
                Style.Shade(t, "VERTICAL", def.ink[1], def.ink[2], def.ink[3], 0.9, 0.6)
                col.parts[k] = t
            end
            col.label = Style.Text(col, FONT.small)
            col.label:SetPoint("BOTTOM", col, "BOTTOM", 0, 0)
            col.mark = Style.Lozenge(col, "OVERLAY", 6, Style.RUBRIC)
            col.mark:SetPoint("TOP", col, "BOTTOM", 0, -2)
            col:SetScript("OnClick", function(self)
                TP.OpenDay(self.key)
                Redraw()
            end)
            Style.Tooltip(col, function(self)
                local d = self.key and data.Day(self.key)
                if not d then return nil end
                local lines = { { Jn.DayTitle(self.key) } }
                for _, text in ipairs(spec.dayTip(d)) do lines[#lines + 1] = { text, 1, 1, 1 } end
                return lines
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
                local d = data.Day(key)
                shown[#shown + 1] = { key = key, d = d }
                local sum = 0
                for _, def in ipairs(spec.chart) do sum = sum + def.value(d) end
                max = math.max(max, sum)
            end
        end
        c.max:SetText(spec.amount(max))
        for i, col in ipairs(c.cols) do
            local s = shown[i]
            col:SetShown(s ~= nil)
            if s then
                col.key = s.key
                local y = 0
                for k, def in ipairs(spec.chart) do
                    local t = col.parts[k]
                    local h = CHART.h * def.value(s.d) / max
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
        local keys = data.Days()
        page.historyKeys = keys
        if not state.day or not data.Day(state.day) then state.day = keys[1] end
        page.days:SetData(DayItems(keys), true)
        local d = state.day and data.Day(state.day)
        page.historyNone:SetShown(d == nil)
        page.chartFrame:SetShown(d ~= nil)
        if not d then
            page.historyList:SetData({})
            return
        end
        DrawChart(keys)
        page.dayTitle:SetText(Jn.DayTitle(state.day))
        local first, second = spec.daySums(d)
        page.daySums:SetText(first)
        page.dayMore:SetText(second)
        local items = PlaceItems(d.places, state.day)
        page.historyItems = items
        Fill(page.historyList, items)
    end

    -----------------------------------------------------------------------
    -- Places: every place, sorted (left); the picked one (right)
    -----------------------------------------------------------------------
    local function PlaceRow(list)
        local row = Row(list)
        row.zone = Style.Text(row, FONT.small)
        row.zone:SetWordWrap(false)
        return row
    end

    local function UpdatePlaceRow(row, item)
        local p, sort = item.p, spec.sorts[state.sort]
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
        row.value:SetText(sort.text(p))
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
        local whole = math.max(0, sort.value(p))
        row.bar:Set(whole / max, (sort.part and sort.part(p) or whole) / max)
        if item.picked and PadOn() then row.cursor:Point(row.name) else row.cursor:Hide() end
    end

    local function DrawPlaces()
        local sort = spec.sorts[state.sort]
        local list = data.Places()
        table.sort(list, function(a, b)
            local va, vb = sort.value(a), sort.value(b)
            if va ~= vb then return va > vb end
            return PlaceName(a) < PlaceName(b)
        end)
        page.placeList = list
        state.sel.places = math.max(1, math.min(state.sel.places, #list))
        local max = 0
        for _, p in ipairs(list) do max = math.max(max, sort.value(p)) end
        local items = {}
        for i, p in ipairs(list) do
            items[i] = { p = p, max = max, picked = i == state.sel.places, height = PLACE_ROW,
                onClick = function() state.sel.places = i end }
        end
        page.sortLink:SetText("by " .. sort.label)
        Fill(page.places, items)
        local p = list[state.sel.places]
        page.placeRight:SetShown(p ~= nil)
        page.placesNone:SetShown(p == nil)
        if not p then return end
        local r = page.placeRight
        r.title:SetText(PlaceName(p))
        r.zone:SetText(p.sub and p.zone or "")
        for i, s in ipairs(spec.stats(p)) do
            r.stats[i].label:SetText(s[1])
            r.stats[i].value:SetText(s[2])
        end
        -- (its days, the latest fourteen, oldest left)
        table.sort(p.days, function(a, b) return a.key < b.key end)
        local first = math.max(1, #p.days - CHART_DAYS + 1)
        local most = 1
        for i = first, #p.days do most = math.max(most, spec.byDay(p.days[i])) end
        for i, col in ipairs(r.cols) do
            local d = p.days[first + i - 1]
            col:SetShown(d ~= nil)
            if d then
                col.key = d.key
                col.bar:SetHeight(math.max(1, 60 * spec.byDay(d) / most))
                col.label:SetText(tonumber(d.key:sub(9, 10)))
            end
        end
        -- (its entries, over every day)
        local top = spec.placeTop(p, ENTRIES)
        for i, row in ipairs(r.items) do
            local e = top[i]
            row:SetShown(e ~= nil)
            if e then
                row.item = { kind = "item", entry = e }
                UpdateRow(row, row.item)
            end
        end
    end

    -----------------------------------------------------------------------
    -- Built once, drawn as it changes
    -----------------------------------------------------------------------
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
        head:SetText(spec.title)
        page.sub = Style.Text(container, FONT.faded)
        page.sub:SetPoint("TOPLEFT", LEFT_X, -54)

        -- Today
        local v = page.views.today
        page.run = LiveBlock(v, 84)
        page.here = LiveBlock(v, 84 + 40 + #spec.live * 34 + 8)
        page.restart = Style.Link(v, FONT.body, function()
            TP.Restart()
            Redraw()
        end)
        page.restart:SetPoint("BOTTOMLEFT", LEFT_X, 34)
        Heading(v, "TODAY'S PLACES", RIGHT_X + 4, TOP + 6)
        page.todayList = J.List(v, 18, 40, Row, UpdateRow, RIGHT_W, "TOPLEFT", RIGHT_X, -(TOP + 26))
        page.todayList:SetNumRows(math.floor((RIGHT_H - 60) / 18))
        page.todayNone = Nothing(v, RIGHT_X + 4, TOP + 30, RIGHT_W - 20, "")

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
        page.dayMore = Style.Text(page.chartFrame, FONT.small)
        page.dayMore:SetPoint("TOPLEFT", CHART.x, -(CHART.y + CHART.h + 67))
        page.dayMore:SetWidth(RIGHT_W - 2 * CHART.x)
        local listY = TOP + CHART.y + CHART.h + 88
        page.historyList = J.List(v, 18, 30, Row, UpdateRow, RIGHT_W, "TOPLEFT", RIGHT_X, -listY)
        page.historyList:SetNumRows(math.floor((TOP + RIGHT_H - listY - 30) / 18))
        page.historyNone = Nothing(v, RIGHT_X + 4, TOP + 30, RIGHT_W - 20, spec.none.history)

        -- Places
        v = page.views.places
        page.sortLink = Style.Link(v, FONT.small, function()
            TP.Sort()
            Redraw()
        end)
        page.sortLink:SetPoint("TOPLEFT", LEFT_X, -70)
        page.places = J.List(v, 18, 30, PlaceRow, UpdatePlaceRow, LEFT_W, "TOPLEFT", LEFT_X, -92)
        page.places:SetNumRows(math.floor((BOOK_H - 92 - 34) / 18))
        page.placesNone = Nothing(v, RIGHT_X + 4, TOP + 30, RIGHT_W - 20, spec.none.places)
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
            Style.Shade(col.bar, "VERTICAL", INK[1], INK[2], INK[3], 0.9, 0.6)
            col.label = Style.Text(col, FONT.small)
            col.label:SetPoint("BOTTOM", 0, 0)
            col:SetScript("OnClick", function(self)
                if not self.key then return end
                TP.SetTab("history")
                TP.OpenDay(self.key)
                Redraw()
            end)
            r.cols[i] = col
        end
        Heading(r, spec.top, 12, 252)
        r.items = {}
        for i = 1, ENTRIES do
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
                TP.SetTab(tab.key)
                Redraw()
            end)
            t.icon:SetTexture(tab.icon)
            if glow then t:SetFrameLevel(glow:GetFrameLevel() + 2) end
            t:SetPoint("TOPLEFT", container, "TOPRIGHT", 0, -(70 + (i - 1) * 44))
            page.tabs[tab.key] = t
        end
    end

    function TP.Draw()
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
        if not ns.UI.JournalShowing(spec.key) then
            ticker:Cancel()
            ticker = nil
            return
        end
        if state.tab == "today" then TP.Draw() end
    end

    local function Refresh()
        TP.Draw()
        if not ticker then ticker = C_Timer.NewTicker(REFRESH, Tick) end
    end

    -----------------------------------------------------------------------
    -- What the pad and the mouse do: each changes the state, then the book
    -- draws the page and its legend once (BookPad.lua's Render)
    -----------------------------------------------------------------------
    -- The book opened: on Today
    function TP.Opened() state.tab = "today" end

    function TP.SetTab(key)
        if key == state.tab then return end
        state.tab = key
        Style.PlaySound("pageTurn")
    end

    function TP.OpenDay(key)
        if not key or key == state.day then return end
        state.day = key
        state.sel.history, state.pick.history = 1, nil
        Style.PlaySound("pageTurn")
    end

    function TP.Sort()
        state.sort = state.sort % #spec.sorts + 1
        state.sel.places = 1
    end

    function TP.Restart()
        if state.confirm and GetTime() - state.confirm < CONFIRM_FOR then
            state.confirm = nil
            data.Restart()
            Style.PlaySound("pageTurn")
        else
            state.confirm = GetTime()
            C_Timer.After(CONFIRM_FOR, function() if ns.UI.JournalShowing(spec.key) then TP.Draw() end end)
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
        local keys = page.historyKeys or data.Days()
        for i, key in ipairs(keys) do
            -- (the newest first: left is older)
            if key == state.day then return TP.OpenDay(keys[i - step]) end
        end
    end

    -- A button on the page: true when it did something here
    function TP.Press(name)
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
            TP.SetTab(nxt)
        elseif name == "Y" then
            if state.tab == "today" then TP.Restart() elseif state.tab == "places" then TP.Sort() end
        else
            return false
        end
        return true
    end

    -- The legend's entries for this page, before the book's own
    function TP.Hints(defs)
        defs[#defs + 1] = { { "PADDUP", "PADDDOWN" }, { "UP", "DOWN" }, "Pick", pad = true }
        if state.tab ~= "places" then defs[#defs + 1] = { "PAD1", "A", "Open", pad = true } end
        if state.tab == "history" then defs[#defs + 1] = { { "PADDLEFT", "PADDRIGHT" }, { "LEFT", "RIGHT" }, "Day", pad = true } end
        defs[#defs + 1] = { "PAD3", "X", "Next Tab", pad = true }
        if state.tab == "today" then defs[#defs + 1] = { "PAD4", "Y", "New Run", pad = true }
        elseif state.tab == "places" then defs[#defs + 1] = { "PAD4", "Y", "Sort", pad = true } end
    end

    J.RegisterPage(spec.key, {
        order = spec.order, leaf = spec.leaf, buildOrder = spec.order,
        ribbon = spec.ribbon,
        build = Build,
        refresh = Refresh,
    })
    return TP
end
