-- A price chart (the Sell tab's, the Buy window's): an item's lowest price a day
-- over the chart's days (a line and dots),
-- the lowest at the last scan (a bright dot on today), what it sold for a day (a
-- thick bright line: the scans' sales, A.SoldDays; the player's own as
-- big dots, A.OwnSoldDays) and a price of the panel's own (a dashed
-- line: the price asked, the price to pay). Auction.lua's data.
-- IF.AuctionChart.New(parent, label) -> chart (a frame: place and size it);
-- chart:Draw({ itemID, lowestNow, price, searching })
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction

local AC = {}
IF.AuctionChart = AC

local COLORS = {
    lowest = { 0.79, 0.64, 0.35 }, lowestNow = { 1, 0.82, 0.29 },
    price = { 0.4, 0.9, 0.4 }, grid = { 0.45, 0.38, 0.25 }, sold = { 0.3, 0.8, 1 }, mine = { 1, 0.5, 0.85 },
}
local function Hex(c)
    return format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

local function Color(tex, c, a)
    tex:SetColorTexture(c[1], c[2], c[3], a or 1)
end

-- Pools of drawn parts, reused each drawing
local function Pool(make)
    local pool = { used = 0 }
    function pool:Get()
        self.used = self.used + 1
        local part = self[self.used]
        if not part then
            part = make()
            self[self.used] = part
        end
        part:Show()
        return part
    end
    function pool:Reset()
        for i = 1, #self do self[i]:Hide() end
        self.used = 0
    end
    return pool
end

-- label: what the dashed line is called in the key ("Yours", "Pay")
function AC.New(parent, label)
    local chart = K.NewFrame("Frame", nil, parent, "BackdropTemplate")
    chart:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    chart:SetBackdropColor(0, 0, 0, 0.45)
    chart:SetBackdropBorderColor(0.45, 0.38, 0.25, 1)

    local plot = K.NewFrame("Frame", nil, chart)
    plot:SetPoint("TOPLEFT", 10, -22)
    plot:SetPoint("BOTTOMRIGHT", -10, 20)

    local hiText = K.ChatText(chart, 10, KC.help)
    hiText:SetPoint("TOPLEFT", 8, -6)
    local loText = K.ChatText(chart, 10, KC.help)
    loText:SetPoint("BOTTOMLEFT", 8, 5)
    local nowText = K.ChatText(chart, 10, KC.help)
    nowText:SetPoint("BOTTOMRIGHT", -8, 5)
    local narrow
    local keyText = K.ChatText(chart, 10, KC.help)
    keyText:SetPoint("TOPRIGHT", -8, -6)
    keyText:SetText(Hex(COLORS.lowest) .. "—|r Lowest  "
        .. Hex(COLORS.sold) .. "—|r Sold  " .. Hex(COLORS.mine) .. "•|r You sold  "
        .. Hex(COLORS.price) .. "- -|r " .. (label or "Yours"))
    local emptyText = K.ChatText(chart, 11, KC.grey)
    emptyText:SetPoint("LEFT", plot, "LEFT", 10, 0)
    emptyText:SetPoint("RIGHT", plot, "RIGHT", -10, 0)
    emptyText:SetJustifyH("CENTER")

    -- Gridlines: the top and bottom of the price range
    for _, point in ipairs({ "TOP", "BOTTOM" }) do
        local g = plot:CreateTexture(nil, "BACKGROUND")
        g:SetHeight(1)
        g:SetPoint(point .. "LEFT")
        g:SetPoint(point .. "RIGHT")
        Color(g, COLORS.grid, 0.5)
    end

    local lines = Pool(function()
        local l = plot:CreateLine(nil, "ARTWORK")
        l:SetThickness(2)
        return l
    end)
    local soldLines = Pool(function()
        local l = plot:CreateLine(nil, "OVERLAY")
        l:SetThickness(4)
        return l
    end)
    local dots = Pool(function() return plot:CreateTexture(nil, "OVERLAY", nil, 1) end)
    local dashes = Pool(function() return plot:CreateTexture(nil, "ARTWORK", nil, 1) end)

    local function Dot(x, y, size, c)
        local d = dots:Get()
        d:SetSize(size, size)
        d:ClearAllPoints()
        d:SetPoint("CENTER", plot, "BOTTOMLEFT", x, y)
        Color(d, c)
    end

    -- (a narrow chart, beside the offers: no key, a short days label)
    function chart:SetNarrow(on) narrow = on or nil end

    function chart:Draw(S)
        lines:Reset()
        soldLines:Reset()
        dots:Reset()
        dashes:Reset()
        local days = A.Settings().chartDays
        local history = A.History(S.itemID, days)
        local today = A.Today()
        local values = {}
        for _, d in ipairs(history) do
            values[#values + 1] = d.lowest
        end
        -- (what it sold for a day in the chart's days: { day, unit }, oldest first)
        local function Sales(byDay)
            local list = {}
            for day, s in pairs(byDay) do
                if day > today - days and s[1] > 0 then list[#list + 1] = { day, s[2] / s[1] } end
            end
            table.sort(list, function(a, b) return a[1] < b[1] end)
            for _, s in ipairs(list) do values[#values + 1] = s[2] end
            return list
        end
        local sold, mine = Sales(A.SoldDays(S.itemID)), Sales(A.OwnSoldDays(S.itemID))
        if S.lowestNow then values[#values + 1] = S.lowestNow end
        local hasData = #values > 0
        if S.price then values[#values + 1] = S.price end
        emptyText:SetShown(not hasData)
        emptyText:SetText(S.searching and "Searching..." or "No prices for it yet: the auction house is scanned as it opens.")
        hiText:SetShown(hasData)
        loText:SetShown(hasData)
        nowText:SetText(narrow and (days .. " d") or (days .. " days ago  ·  today"))
        keyText:SetShown(not narrow)
        if #values == 0 then return end
        local lo, hi = math.huge, 0
        for _, v in ipairs(values) do
            lo, hi = math.min(lo, v), math.max(hi, v)
        end
        -- A little room above and below; one price alone: a band round it
        local span = hi - lo
        if span <= 0 then span = math.max(hi * 0.2, 2) end
        lo, hi = math.max(0, lo - span * 0.12), hi + span * 0.12
        hiText:SetText(A.Money(hi))
        loText:SetText(A.Money(lo))
        local w, h = plot:GetWidth(), plot:GetHeight()
        if not w or w <= 0 then return end
        local function X(day)
            return (day - (today - days + 1)) / math.max(1, days - 1) * w
        end
        local function Y(v)
            return (v - lo) / (hi - lo) * h
        end
        -- The line of the lowest prices, the lowest dots
        local last
        for _, d in ipairs(history) do
            local x, y = X(d.day), Y(d.lowest)
            if last then
                local l = lines:Get()
                l:SetStartPoint("BOTTOMLEFT", plot, last[1], last[2])
                l:SetEndPoint("BOTTOMLEFT", plot, x, y)
                Color(l, COLORS.lowest)
            end
            Dot(x, y, 5, COLORS.lowest)
            last = { x, y }
        end
        -- What it sold for: the scans' sales a thick line, the player's own big dots
        last = nil
        for _, s in ipairs(sold) do
            local x, y = X(s[1]), Y(s[2])
            if last then
                local l = soldLines:Get()
                l:SetStartPoint("BOTTOMLEFT", plot, last[1], last[2])
                l:SetEndPoint("BOTTOMLEFT", plot, x, y)
                Color(l, COLORS.sold)
            end
            Dot(x, y, 7, COLORS.sold)
            last = { x, y }
        end
        for _, s in ipairs(mine) do Dot(X(s[1]), Y(s[2]), 9, COLORS.mine) end
        -- The lowest at the last scan
        if S.lowestNow then Dot(X(today), Y(S.lowestNow), 8, COLORS.lowestNow) end
        -- The panel's price: dashes across
        if S.price then
            local y, x = Y(S.price), 0
            while x < w do
                local dash = dashes:Get()
                dash:SetSize(math.min(6, w - x), 2)
                dash:ClearAllPoints()
                dash:SetPoint("LEFT", plot, "BOTTOMLEFT", x, y)
                Color(dash, COLORS.price)
                x = x + 10
            end
        end
    end

    return chart
end

-- The cheapest price steps as bars, one row each, cheapest on top
-- (IF.AuctionChart.Offers(parent) -> frame; place it, then
-- offers:Draw(A.OfferSteps(...), { left = units a buyer takes, mark = fn(unit) -> text, status = text }))
-- A status is text in a row of its own after the last step; offers:SetStatus(text) changes it alone.
local ROW_H, PAD, PRICE_W, COUNT_W = 13, 4, 84, 80
AC.OFFER_MAX = 10

-- The rows (steps, and one for the status) that fit in room px: steps shown
function AC.OffersFit(room, pad)
    return math.max(0, math.min(AC.OFFER_MAX, math.floor((room - 2 * (pad or PAD)) / ROW_H) - 1))
end

-- The height n steps and the status row take
function AC.OffersHeight(n, withStatus, pad)
    return (n + (withStatus and 1 or 0)) * ROW_H + 2 * (pad or PAD)
end

-- opts.pad: the space above the first row and under the last (default PAD)
function AC.Offers(parent, opts)
    local pad = opts and opts.pad or PAD
    local f = K.NewFrame("Frame", nil, parent)
    local prices = Pool(function() return K.ChatText(f, 11, KC.cream2) end)
    local counts = Pool(function() return K.ChatText(f, 11, KC.cream2) end)
    local bars = Pool(function() return f:CreateTexture(nil, "ARTWORK") end)
    local statusText = K.ChatText(f, 11, KC.help)

    function f:SetStatus(text) statusText:SetText(text) end

    function f:Height(n, withStatus) return AC.OffersHeight(n, withStatus, pad) end

    function f:Draw(steps, opts)
        opts = opts or {}
        prices:Reset() counts:Reset() bars:Reset()
        local widest = 0
        for _, st in ipairs(steps) do widest = math.max(widest, st.count) end
        local room = math.max(10, (f:GetWidth() or 200) - PRICE_W - COUNT_W - 8)
        local left, y = opts.left or math.huge, pad
        statusText:Hide()
        for _, st in ipairs(steps) do
            local buys = left > 0
            left = left - (st.count - st.own)
            local price = prices:Get()
            price:ClearAllPoints()
            price:SetPoint("LEFT", f, "TOPLEFT", 4, -(y + ROW_H / 2))
            price:SetText((buys and "|cffffffff" or "|cff9d917a") .. A.Money(st.unit) .. "|r")
            local w = math.max(2, room * st.count / widest)
            local mine = w * st.own / st.count
            for part = 1, 2 do
                local len = part == 1 and w - mine or mine
                if len > 0 then
                    local bar = bars:Get()
                    bar:ClearAllPoints()
                    bar:SetSize(len, ROW_H - 4)
                    bar:SetPoint("LEFT", f, "TOPLEFT", PRICE_W + (part == 1 and 0 or w - mine), -(y + ROW_H / 2))
                    Color(bar, part == 1 and (buys and COLORS.lowest or COLORS.grid) or COLORS.mine)
                end
            end
            local count = counts:Get()
            count:ClearAllPoints()
            count:SetPoint("LEFT", f, "TOPLEFT", PRICE_W + w + 4, -(y + ROW_H / 2))
            count:SetText((buys and "|cffffffff" or "|cff9d917a") .. st.count .. "|r" .. (opts.mark and opts.mark(st.unit) or ""))
            y = y + ROW_H
        end
        if opts.status then
            statusText:ClearAllPoints()
            statusText:SetPoint("LEFT", f, "TOPLEFT", 4, -(y + ROW_H / 2))
            statusText:SetText(opts.status)
            statusText:Show()
        end
    end
    return f
end

-- An item's lowest price over the last seconds (IF.AuctionChart.Trail(parent) ->
-- frame; place and size it, then trail:Draw(points, now, max)).
-- points: { { at, unit (nil: none up) } }, oldest first, one an answer: a
-- dot, its price held as a line till the next, TRAIL seconds at most.
-- max: the most to pay (nil: none), dashed; at it or less the line is green.
AC.TRAIL = 30

-- Points too old to show dropped: the one before the window's start stays, its price held into it
function AC.TrimTrail(points, now)
    while points[1] and (now - points[1][1] > 2 * AC.TRAIL or points[2] and now - points[2][1] > AC.TRAIL) do
        table.remove(points, 1)
    end
end

function AC.Trail(parent)
    local f = K.NewFrame("Frame", nil, parent)
    local parts = Pool(function() return f:CreateTexture(nil, "ARTWORK") end)
    local function Box(x, y, w, h, c)
        local t = parts:Get()
        t:ClearAllPoints()
        t:SetSize(w, h)
        t:SetPoint("LEFT", f, "BOTTOMLEFT", x, y)
        Color(t, c)
    end

    function f:Draw(points, now, max)
        parts:Reset()
        local lo, hi
        for _, p in ipairs(points) do
            if p[2] then lo, hi = math.min(lo or p[2], p[2]), math.max(hi or p[2], p[2]) end
        end
        if not lo then return end
        -- (a max far off the prices would flatten them: left out)
        local dashed = max and max >= lo / 2 and max <= hi * 2
        if dashed then lo, hi = math.min(lo, max), math.max(hi, max) end
        local w, h = f:GetWidth(), f:GetHeight() - 6
        local function X(at) return math.max(0, w * (1 - (now - at) / AC.TRAIL)) end
        local function Y(unit) return 3 + (hi > lo and h * (unit - lo) / (hi - lo) or h / 2) end
        if dashed then
            for x = 0, w - 10, 20 do Box(x, Y(max), 10, 1, COLORS.grid) end
        end
        for i, p in ipairs(points) do
            local after = points[i + 1]
            local c = max and p[2] and p[2] <= max and COLORS.price or COLORS.lowest
            local till = math.min(after and after[1] or now, p[1] + AC.TRAIL)
            if p[2] and now - till < AC.TRAIL then
                local x, y = X(p[1]), Y(p[2])
                Box(x, y, math.max(1, X(till) - x), 2, c)
                if now - p[1] <= AC.TRAIL then Box(math.min(x, w - 4), y, 4, 4, c) end
                if after and after[2] and till == after[1] and after[2] ~= p[2] then
                    local to = Y(after[2])
                    Box(math.min(X(till), w - 1), (y + to) / 2, 1, math.abs(to - y), c)
                end
            end
        end
    end
    return f
end
