-- The Auctions tab's "My sales" (AuctionOwnedClassic.lua shows it): what the
-- player's own auctions brought over the last 7 or 30 days or in all
-- (AuctionOwn.lua's A.Sales): the sums, the earnings a day (in all: of weeks,
-- once they are too many for a bar each), the items with how many sold. The
-- D-pad: up / down picks an item, left / right the days; Cross its price
-- chart in the days' place. With the mouse a click on a column sorts by it.
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction
local BY = IF.AuctionBuy

local SA = {}
IF.AuctionSales = SA

local BARS = 30
local DAYS = { 7, BARS, false }    -- (false: all time)
local GAP = 8
local SUM_H, CHART_H, HEAD_H, ROW_H = 46, 126, 24, 28
local Glyph = function(key) return BY.Glyph(key) end

-- The columns right of the name: key, title, their right edge, width
local COLUMNS = {
    { "sold", "Sold", -420, 70 }, { "unsold", "Not sold", -310, 80 }, { "copper", "Asked in all", -110, 170 },
    { "success", "Success", -12, 80 },
}

local f
local days, sort = DAYS[1], "copper"
local items = {}
local sel, top = 1, 1
local history = false              -- the picked item's price chart in the days' place
local freeTop = false              -- the wheel scrolled the list (the pick out of view, kept)

local function ItemInfo(id)
    return ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(id)
end

local function Success(e)
    local all = e.sold + e.expired + e.cancelled
    return all > 0 and e.sold / all or 0
end

local function SetDays(n)
    days, sel, top, freeTop = DAYS[n], 1, 1, false
    BY.Render()
end

-- parent: the Auctions tab's page; y: where its views begin
function SA.Build(parent, y)
    f = K.NewFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", 14, y)
    f:SetPoint("BOTTOMRIGHT", -16, 36)
    f:Hide()
    local width, height = BY.W - 14 - 16, BY.H + y - 36

    f.days = {}
    for i = 1, #DAYS do
        local b = BY.ChoiceButton(f, 26)
        b:SetWidth(90)
        b:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", (i - #DAYS) * 96, 6)
        b:SetScript("OnClick", function() SetDays(i) end)
        f.days[i] = b
    end

    f.sums = {}
    local sumW = (width + GAP) / 5 - GAP
    for i, label in ipairs({ "Earned after the cut", "Sold", "Expired / cancelled", "Success", "Deposits lost" }) do
        local p = BY.Panel(f, 0.4)
        p:SetSize(sumW, SUM_H)
        p:SetPoint("TOPLEFT", (i - 1) * (sumW + GAP), 0)
        p.label = K.ChatText(p, 11, KC.help)
        p.label:SetPoint("TOPLEFT", 10, -8)
        p.label:SetText(label)
        p.value = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        p.value:SetPoint("BOTTOMLEFT", 10, 8)
        f.sums[i] = p
    end

    local chartY = -(SUM_H + GAP)
    f.bars = BY.Panel(f, 0.4)
    f.bars:SetPoint("TOPLEFT", 0, chartY)
    f.bars:SetPoint("TOPRIGHT", 0, chartY)
    f.bars:SetHeight(CHART_H)
    f.bars.title = K.ChatText(f.bars, 11, KC.help)
    f.bars.title:SetPoint("TOPLEFT", 10, -8)
    f.bars.best = K.ChatText(f.bars, 11, KC.help)
    f.bars.best:SetPoint("TOPRIGHT", -10, -8)
    f.bars.width = width - 20
    f.bars.list = {}
    for i = 1, BARS do
        local bar = f.bars:CreateTexture(nil, "ARTWORK")
        bar:SetColorTexture(0.79, 0.59, 0.17, 1)
        bar.label = K.ChatText(f.bars, 10, KC.help)
        f.bars.list[i] = bar
    end
    f.chart = IF.AuctionChart.New(f, "Yours")
    f.chart:SetAllPoints(f.bars)

    local box = BY.Panel(f, 0.4)
    local boxY = chartY - CHART_H - GAP
    box:SetPoint("TOPLEFT", 0, boxY)
    box:SetPoint("BOTTOMRIGHT")
    f.empty = K.ChatText(box, 13, KC.grey)
    f.empty:SetPoint("CENTER")
    f.heads = {}
    for i, c in ipairs(COLUMNS) do
        local b = K.NewFrame("Button", nil, box)
        b:SetSize(c[4], HEAD_H - 4)
        b:SetPoint("TOPRIGHT", c[3] - 6, -6)
        b.text = K.ChatText(b, 11, KC.help)
        b.text:SetPoint("RIGHT")
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        b:SetScript("OnClick", function()
            sort, sel, top, freeTop = c[1], 1, 1, false
            BY.Render()
        end)
        f.heads[i] = b
    end
    f.rows = {}
    for i = 1, math.floor((height + boxY - HEAD_H - 12) / ROW_H) do
        local r = K.NewFrame("Button", nil, box)
        r:SetSize(width - 12, ROW_H - 3)
        r:SetPoint("TOPLEFT", 6, -6 - HEAD_H - (i - 1) * ROW_H)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(0, 0, 0, 0.35)
        r.focus = BY.FocusStroke(r)
        r.icon = BY.ItemIcon(r, 20)
        r.icon:SetPoint("LEFT", 8, 0)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.name:SetPoint("RIGHT", r, "RIGHT", -500, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.values = {}
        for j, c in ipairs(COLUMNS) do
            r.values[j] = K.ChatText(r, 12, KC.cream)
            r.values[j]:SetPoint("RIGHT", c[3], 0)
        end
        r:SetScript("OnClick", function(self)
            if not self.index then return end
            history = self.index ~= sel or not history
            sel = self.index
            BY.Render()
        end)
        BY.Hover(r, function(self)
            local e = self.index and items[self.index]
            if not e then return false end
            GameTooltip:SetItemByID(e.itemID)
        end)
        f.rows[i] = r
    end
    local wheel = { box }
    for _, r in ipairs(f.rows) do wheel[#wheel + 1] = r end
    BY.Wheel(wheel, function(dir)
        freeTop = true
        top = math.max(1, math.min(math.max(1, #items - #f.rows + 1), top + dir))
        BY.Render()
    end)
    return f
end

-- The earnings (after the cut), oldest first: a bar a day; in all, from the
-- first sale on, as many weeks a bar as make it fit
local function RenderBars(byDay)
    local net, today, most = 1 - A.Cut(), A.Today(), 0
    local count, per = days or BARS, 1
    if not days then
        local first = today
        for day in pairs(byDay) do first = math.min(first, day) end
        local span = today - first + 1
        if span > BARS then
            per = math.ceil(span / BARS / 7) * 7
            count = math.ceil(span / per)
        end
    end
    local sums = {}                -- by how many bars ago
    for day, copper in pairs(byDay) do
        local ago = math.floor((today - day) / per)
        sums[ago] = (sums[ago] or 0) + copper
        most = math.max(most, sums[ago])
    end
    local unit = per == 1 and "day" or per == 7 and "week" or per / 7 .. " weeks"
    f.bars.title:SetText("Earned per " .. unit)
    f.bars.best:SetText(most > 0 and "Best " .. unit .. ": " .. A.Money(most * net) or "")
    local step = f.bars.width / count
    local room = CHART_H - 26 - 24
    for i, bar in ipairs(f.bars.list) do
        bar:SetShown(i <= count)
        bar.label:SetShown(i <= count)
        if i <= count then
            local ago = count - i
            local x = 10 + (i - 1) * step
            bar:SetSize(math.max(2, step - (count > 7 and 4 or 14)),
                math.max(1, most > 0 and (sums[ago] or 0) / most * room or 1))
            bar:ClearAllPoints()
            bar:SetPoint("BOTTOM", f.bars, "BOTTOMLEFT", x + step / 2, 24)
            bar.label:ClearAllPoints()
            bar.label:SetPoint("BOTTOM", f.bars, "BOTTOMLEFT", x + step / 2, 8)
            local at = time() - ago * per * 86400
            bar.label:SetText(days == 7 and date("%a", at) or ago % 5 == 0 and date(per > 1 and "%d.%m.%y" or "%d.%m.", at) or "")
        end
    end
end

function SA.Render()
    local total, byDay
    items, total, byDay = A.Sales(days or nil)
    for _, e in ipairs(items) do e.unsold, e.success = e.expired + e.cancelled, Success(e) end
    table.sort(items, function(a, b)
        if a[sort] ~= b[sort] then return a[sort] > b[sort] end
        return a.itemID < b.itemID
    end)
    for i, b in ipairs(f.days) do
        b:Set(DAYS[i] and DAYS[i] .. " days" or "All time")
        b:SetOn(days == DAYS[i])
    end
    local unsold = total.expired + total.cancelled
    local known = #items > 0
    for i, text in ipairs({
        A.Money(total.copper * (1 - A.Cut())), tostring(total.sold), total.expired .. " / " .. total.cancelled,
        known and math.floor(Success(total) * 100 + 0.5) .. "%" or "-",
        -- (an auction not posted from here this session: its deposit isn't known)
        unsold > 0 and total.deposit == 0 and "not known" or A.Money(total.deposit),
    }) do f.sums[i].value:SetText(text) end

    sel = math.max(1, math.min(sel, #items))
    local pick = items[sel]
    local chart = history and pick ~= nil
    f.bars:SetShown(not chart)
    f.chart:SetShown(chart)
    if chart then f.chart:Draw({ itemID = pick.itemID }) else RenderBars(byDay) end

    for i, b in ipairs(f.heads) do
        b.text:SetText((sort == COLUMNS[i][1] and "|cffffd24a" or "") .. COLUMNS[i][2])
        b:SetShown(known)
    end
    f.empty:SetShown(not known)
    f.empty:SetText("Nothing sold or run out " .. (days and "in the last " .. days .. " days" or "yet"))
    local shown = #f.rows
    if not freeTop then
        if sel < top then top = sel end
        if sel > top + shown - 1 then top = sel - shown + 1 end
    end
    top = math.max(1, math.min(top, math.max(1, #items - shown + 1)))
    for i, r in ipairs(f.rows) do
        local e = items[top + i - 1]
        r:SetShown(e ~= nil)
        if e then
            r.index = top + i - 1
            local name, _, quality, _, _, _, _, _, _, icon = ItemInfo(e.itemID)
            local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
            r.icon:SetTexture(icon or 134400)
            r.icon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
            r.name:SetText(name or "...")
            r.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
            local color = e.success >= 0.75 and "|cff5fd35f" or e.success < 0.5 and "|cffff7a5c" or ""
            for j, text in ipairs({ e.sold, e.unsold, A.Money(e.copper), color .. math.floor(e.success * 100 + 0.5) .. "%" }) do
                r.values[j]:SetText(text)
            end
            r.focus:Light(r.index == sel)
        end
    end
    if not BY.Hovering() and GameTooltip:GetOwner() == BY.window then GameTooltip:Hide() end
end

-- The picked item (R3 held: its Wiki page)
function SA.Item()
    return items[sel] and items[sel].itemID
end

function SA.Hints()
    return Glyph("DPAD_UD") .. " Item   " .. Glyph("DPAD_LR") .. " Days   "
        .. Glyph("A") .. (history and " Earned per day" or " Its prices")
end

-- The pad's presses (false: not taken, Circle closes)
function SA.Press(name, fast)
    if name == "UP" or name == "DOWN" then
        freeTop = false
        sel = math.max(1, math.min(#items, sel + (name == "UP" and -1 or 1) * (fast and 5 or 1)))
    elseif name == "LEFT" or name == "RIGHT" then
        for i, n in ipairs(DAYS) do
            if n == days then return SetDays(math.max(1, math.min(#DAYS, i + (name == "LEFT" and -1 or 1)))) end
        end
    elseif name == "A" then
        history = not history
    end
    return name ~= "B"
end

-- (names not loaded yet: drawn again as they come, once for many)
local queued = false
local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function()
    if queued or not (f and f:IsVisible()) then return end
    queued = true
    C_Timer.After(0.2, function()
        queued = false
        if f:IsVisible() then BY.Render() end
    end)
end)
