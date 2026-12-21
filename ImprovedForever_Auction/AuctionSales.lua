-- The Auctions tab's "My trades" (AuctionOwnedClassic.lua shows it): what the
-- player's own auctions brought and what was bought over the last 7 or 30 days
-- or in all (AuctionOwn.lua's A.Sales). A filter picks the view: All (earned,
-- spent, net; bars up and down), Sold (the sums, the earnings a day, the items
-- with how many sold) or Bought (units, spent, saved against the usual price,
-- the spending a day). The bars are a day each (in all: of weeks, once they
-- are too many for a bar each). The D-pad: up / down picks an item, left /
-- right the days, Y the filter, A its price chart in the days' place. With
-- the mouse a click on a chip filters, on a column sorts by it.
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

-- The filters: key, chip, the sort it starts with, the sum labels, the columns
-- right of the name (key, title, their right edge, width)
local FILTERS = {
    { "all", "All", "net", { "Earned after the cut", "Spent", "Net" }, {
        { "sold", "Sold", -420, 70 }, { "bought", "Bought", -310, 80 }, { "net", "Net", -110, 170 } } },
    { "sold", "Sold", "copper", { "Earned after the cut", "Sold", "Expired / cancelled", "Success", "Deposits lost" }, {
        { "sold", "Sold", -420, 70 }, { "unsold", "Not sold", -310, 80 }, { "copper", "Asked in all", -110, 170 },
        { "success", "Success", -12, 80 } } },
    { "bought", "Bought", "spent", { "Bought", "Spent", "Saved vs usual" }, {
        { "bought", "Bought", -420, 70 }, { "spent", "Spent", -290, 130 }, { "avg", "Avg each", -150, 130 },
        { "vsUsual", "vs usual", -12, 110 } } },
}
local MAX_COLUMNS = 4
local CHIP_W, ORANGE, GREEN, RED = 80, "|cffff9a3c", "|cff5fd35f", "|cffff7a5c"

local f
local filter = 1                   -- the index in FILTERS
local days, sort = DAYS[1], FILTERS[1][3]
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

local function SetFilter(n)
    filter, sort, sel, top, freeTop = n, FILTERS[n][3], 1, 1, false
    BY.Render()
end

-- parent: the Auctions tab's page; y: where its views begin; after: the last
-- of the page's buttons on the row above them, the filter goes right of it
function SA.Build(parent, y, after)
    f = K.NewFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", 14, y)
    f:SetPoint("BOTTOMRIGHT", -16, 36)
    f:Hide()
    local width, height = BY.W - 14 - 16, BY.H + y - 36
    f.width = width

    f.days = {}
    for i = 1, #DAYS do
        local b = BY.ChoiceButton(f, 26)
        b:SetWidth(90)
        b:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", (i - #DAYS) * 96, 6)
        b:SetScript("OnClick", function() SetDays(i) end)
        f.days[i] = b
    end

    f.chips = {}
    f.pad = K.ChatText(f, 12, KC.help)
    f.pad:SetPoint("LEFT", after, "RIGHT", 14, 0)
    f.pad:SetText(Glyph("Y"))
    for i, fl in ipairs(FILTERS) do
        local b = BY.ChoiceButton(f, 26)
        b:SetWidth(CHIP_W)
        b:SetPoint("LEFT", i == 1 and f.pad or f.chips[i - 1], "RIGHT", i == 1 and 8 or 6, 0)
        b:SetScript("OnClick", function() SetFilter(i) end)
        b:Set(fl[2])
        f.chips[i] = b
    end

    f.sums = {}
    for i = 1, 5 do
        local p = BY.Panel(f, 0.4)
        p:SetHeight(SUM_H)
        p.label = K.ChatText(p, 11, KC.help)
        p.label:SetPoint("TOPLEFT", 10, -8)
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
    f.bars.list, f.bars.down = {}, {}
    for i = 1, BARS do
        local bar = f.bars:CreateTexture(nil, "ARTWORK")
        bar.label = K.ChatText(f.bars, 10, KC.help)
        f.bars.list[i] = bar
        f.bars.down[i] = f.bars:CreateTexture(nil, "ARTWORK")
    end
    f.bars.mid = f.bars:CreateTexture(nil, "ARTWORK")
    f.bars.mid:SetColorTexture(1, 1, 1, 0.25)
    f.bars.mid:SetHeight(1)
    f.chart = IF.AuctionChart.New(f, "Yours")
    f.chart:SetAllPoints(f.bars)

    local box = BY.Panel(f, 0.4)
    local boxY = chartY - CHART_H - GAP
    box:SetPoint("TOPLEFT", 0, boxY)
    box:SetPoint("BOTTOMRIGHT")
    f.empty = K.ChatText(box, 13, KC.grey)
    f.empty:SetPoint("CENTER")
    f.heads = {}
    for i = 1, MAX_COLUMNS do
        local b = K.NewFrame("Button", nil, box)
        b:SetHeight(HEAD_H - 4)
        b.text = K.ChatText(b, 11, KC.help)
        b.text:SetPoint("RIGHT")
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        b:SetScript("OnClick", function()
            sort, sel, top, freeTop = FILTERS[filter][5][i][1], 1, 1, false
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
        for j = 1, MAX_COLUMNS do r.values[j] = K.ChatText(r, 12, KC.cream) end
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

-- Copper a day, oldest first: a bar a day; in all, from the first day on, as
-- many weeks a bar as make it fit. up: a bar up from the base, in the color;
-- down (all view): a bar down from the middle line. best: what the title of
-- the highest bar says ("Best", nil: none)
local function RenderBars(title, up, color, down, best)
    local today, uMax, dMax = A.Today(), 0, 0
    local count, per = days or BARS, 1
    if not days then
        local first = today
        for _, byDay in ipairs({ up, down or {} }) do
            for day in pairs(byDay) do first = math.min(first, day) end
        end
        local span = today - first + 1
        if span > BARS then
            per = math.ceil(span / BARS / 7) * 7
            count = math.ceil(span / per)
        end
    end
    local function Sums(byDay)     -- by how many bars ago, and the most
        local sums, most = {}, 0
        for day, copper in pairs(byDay) do
            local ago = math.floor((today - day) / per)
            sums[ago] = (sums[ago] or 0) + copper
            most = math.max(most, sums[ago])
        end
        return sums, most
    end
    local uSums, dSums
    uSums, uMax = Sums(up)
    dSums, dMax = Sums(down or {})
    local most = math.max(uMax, dMax)
    local unit = per == 1 and "day" or per == 7 and "week" or per / 7 .. " weeks"
    f.bars.title:SetText(title .. " per " .. unit)
    f.bars.best:SetText(best and uMax > 0 and best .. " " .. unit .. ": " .. A.Money(uMax) or "")
    local step = f.bars.width / count
    local room = CHART_H - 26 - 24
    local half = down and room / 2 or room
    local mid = 24 + (down and half or 0)
    f.bars.mid:SetShown(down ~= nil)
    f.bars.mid:SetWidth(f.bars.width)
    f.bars.mid:ClearAllPoints()
    f.bars.mid:SetPoint("BOTTOMLEFT", f.bars, "BOTTOMLEFT", 10, mid)
    for i, bar in ipairs(f.bars.list) do
        local low = f.bars.down[i]
        bar:SetShown(i <= count)
        low:SetShown(down ~= nil and i <= count)
        bar.label:SetShown(i <= count)
        if i <= count then
            local ago = count - i
            local x = 10 + (i - 1) * step
            local w = math.max(2, step - (count > 7 and 4 or 14))
            bar:SetColorTexture(unpack(color))
            bar:SetSize(w, math.max(1, most > 0 and (uSums[ago] or 0) / most * half or 1))
            bar:ClearAllPoints()
            bar:SetPoint("BOTTOM", f.bars, "BOTTOMLEFT", x + step / 2, mid)
            if down then
                low:SetColorTexture(1, 0.6, 0.24, 1)
                low:SetSize(w, math.max(1, most > 0 and (dSums[ago] or 0) / most * half or 1))
                low:ClearAllPoints()
                low:SetPoint("TOP", f.bars, "BOTTOMLEFT", x + step / 2, mid)
            end
            bar.label:ClearAllPoints()
            bar.label:SetPoint("BOTTOM", f.bars, "BOTTOMLEFT", x + step / 2, 8)
            local at = time() - ago * per * 86400
            bar.label:SetText(days == 7 and date("%a", at) or ago % 5 == 0 and date(per > 1 and "%d.%m.%y" or "%d.%m.", at) or "")
        end
    end
end

function SA.Render()
    local name, _, _, labels, columns = unpack(FILTERS[filter])
    local all, total, byDay, spentByDay = A.Sales(days or nil)
    local cut = 1 - A.Cut()
    items = {}
    local saved = 0
    for _, e in ipairs(all) do
        local usual = e.bought > 0 and A.MarketPrice(e.itemID)
        e.unsold, e.success = e.expired + e.cancelled, Success(e)
        e.net = e.copper * cut - e.spent
        e.avg = e.bought > 0 and e.spent / e.bought or 0
        -- (no usual price known: sorted last, left out of the savings)
        e.vsUsual = usual and e.avg / usual - 1 or -math.huge
        if usual then saved = saved + usual * e.bought - e.spent end
        if name == "all" or name == "sold" and e.sold + e.unsold > 0 or name == "bought" and e.bought > 0 then
            items[#items + 1] = e
        end
    end
    table.sort(items, function(a, b)
        if a[sort] ~= b[sort] then return a[sort] > b[sort] end
        return a.itemID < b.itemID
    end)
    for i, b in ipairs(f.days) do
        b:Set(DAYS[i] and DAYS[i] .. " days" or "All time")
        b:SetOn(days == DAYS[i])
    end
    for i, b in ipairs(f.chips) do b:SetOn(i == filter) end
    local unsold = total.expired + total.cancelled
    local known = #items > 0
    local netTotal = total.copper * cut - total.spent
    local sums = {
        all = { GREEN .. A.Money(total.copper * cut), ORANGE .. A.Money(total.spent),
            (netTotal < 0 and ORANGE .. "-" or GREEN .. "+") .. A.Money(math.abs(netTotal)) },
        sold = {
            A.Money(total.copper * cut), tostring(total.sold), total.expired .. " / " .. total.cancelled,
            known and math.floor(Success(total) * 100 + 0.5) .. "%" or "-",
            -- (deposit 0 with unsold units: no ahdeposit booked for them, e.g. posted before the ledger)
            unsold > 0 and total.deposit == 0 and "not known" or A.Money(total.deposit),
        },
        bought = { tostring(total.bought), A.Money(total.spent), (saved > 0 and GREEN or "") .. A.Money(math.max(0, saved)) },
    }
    -- (the panels shown fill the width)
    local sumW = (f.width + GAP) / #labels - GAP
    for i, p in ipairs(f.sums) do
        p:SetShown(i <= #labels)
        if i <= #labels then
            p:SetWidth(sumW)
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", (i - 1) * (sumW + GAP), 0)
            p.label:SetText(labels[i])
            p.value:SetText(sums[name][i])
        end
    end

    sel = math.max(1, math.min(sel, #items))
    local pick = items[sel]
    local chart = history and pick ~= nil
    f.bars:SetShown(not chart)
    f.chart:SetShown(chart)
    if chart then
        f.chart:Draw({ itemID = pick.itemID })
    else
        local earned = {}
        for day, copper in pairs(byDay) do earned[day] = copper * cut end
        if name == "all" then RenderBars("Earned / spent", earned, { 0.37, 0.83, 0.37, 1 }, spentByDay)
        elseif name == "sold" then RenderBars("Earned", earned, { 0.79, 0.59, 0.17, 1 }, nil, "Best")
        else RenderBars("Spent", spentByDay, { 1, 0.6, 0.24, 1 }, nil, "Most in a") end
    end

    for i, b in ipairs(f.heads) do
        local c = columns[i]
        b:SetShown(known and c ~= nil)
        if c then
            b:SetWidth(c[4])
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", c[3] - 6, -6)
            b.text:SetText((sort == c[1] and "|cffffd24a" or "") .. c[2])
        end
    end
    f.empty:SetShown(not known)
    f.empty:SetText((name == "bought" and "Nothing bought " or name == "sold" and "Nothing sold or run out "
        or "Nothing traded ") .. (days and "in the last " .. days .. " days" or "yet"))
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
            local itemName, _, quality, _, _, _, _, _, _, icon = ItemInfo(e.itemID)
            local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
            r.icon:SetTexture(icon or 134400)
            r.icon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
            r.name:SetText(itemName or "...")
            r.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
            local color = e.success >= 0.75 and GREEN or e.success < 0.5 and RED or ""
            local vs = e.vsUsual > -math.huge and (e.vsUsual <= 0 and GREEN or RED)
                .. (e.vsUsual > 0 and "+" or "") .. math.floor(e.vsUsual * 100 + 0.5) .. "%" or "-"
            local texts = {
                all = { e.sold, e.bought, (e.net < 0 and ORANGE .. "-" or "") .. A.Money(math.abs(e.net)) },
                sold = { e.sold, e.unsold, A.Money(e.copper), color .. math.floor(e.success * 100 + 0.5) .. "%" },
                bought = { e.bought, A.Money(e.spent), A.Money(e.avg), vs },
            }
            for j, v in ipairs(r.values) do
                local c = columns[j]
                v:SetShown(c ~= nil)
                if c then
                    v:ClearAllPoints()
                    v:SetPoint("RIGHT", c[3], 0)
                    v:SetText(texts[name][j])
                end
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
    return Glyph("DPAD_UD") .. " Item   " .. Glyph("DPAD_LR") .. " Days   " .. Glyph("Y") .. " Filter   "
        .. Glyph("A") .. (history and (" " .. (FILTERS[filter][1] == "bought" and "Spent" or "Earned") .. " per day") or " Its prices")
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
    elseif name == "Y" then
        SetFilter(filter % #FILTERS + 1)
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
