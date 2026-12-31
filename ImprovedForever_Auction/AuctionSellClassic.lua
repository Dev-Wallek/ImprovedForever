-- The auction house window's Sell tab (AuctionBuyClassic.lua's window): down the
-- left everything in the bags that can be sold, sorted for profit:
--   Sell here: worth clearly more at the auction house (its latest lowest price,
--     after the cut) than a vendor pays;
--   No price yet: never seen at the auction house (no scan has priced it);
--   Sell to a vendor: worth no more here than a vendor pays (or too
--     little to bother), or can't be auctioned at all (bound);
--   Keep: what the core's verdict keeps (ItemValue.lua): marked "keep",
--     needed for a quest, an upgrade, a reagent or recipe for one of the
--     character's professions.
-- (the sections are the core's verdict: what the Junk module and the
-- Destroy panel read too)
-- Stacks of the same item are one line. On the right the picked one: its
-- price chart (AuctionChart.lua), then buttons: the price (those suggested,
-- Auction.lua, and one's own), the amount, the duration; what is left after
-- the cut, the deposit.
-- The D-pad: up / down picks (L2 the next section), left / right the price
-- button, Triangle one's own price (then left / right set it, held: faster);
-- L1 the amount, R1 the duration; Select searches the bags by name (the box
-- over the list); Square reads the page again; R2 held + Cross posts, Cross
-- alone never, once the item's prices are known (posting wants a hardware
-- event). A price under what a vendor pays, or one the server warns
-- about: asked in a popup (AuctionConfirm.lua).
-- (the framed window, its side tabs, dark panels and card rows)
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction
local AH = C_AuctionHouse
local BY = IF.AuctionBuy

local ST = { key = "sell", label = "Sell", icon = "Interface\\Icons\\INV_Misc_Coin_01" }
IF.AuctionSellTab = ST

local LEFT_W = 430
-- (the chart's and the offers' top under the item's icon; the chart narrow, a third, while the offers sit beside it)
local CHART_TOP = 60
local CHART_W = math.floor((LEFT_W - 20) / 3)
local ROW_H = 36
local POST_GAP = 0.5               -- seconds between two posts, at least
local SEARCH_AFTER = 0.35         -- resting on an item this long: its listings looked up
local DURATIONS = A.Durations()
-- The price buttons: A.Suggest's keys, and one's own
local PRICES = { { "undercut", "Undercut" }, { "match", "Match" }, { "mine", "Own price" } }
local MARGIN, GAP = 14, 6

local SECTIONS = {
    { key = "profit", label = "Sell here", color = "|cff5fd35f" },
    { key = "unknown", label = "No price yet", color = "|cffc9a25a" },
    { key = "vendor", label = "Sell to a vendor", color = "|cffd8ccb0" },
    { key = "keep", label = "Keep", color = "|cffff7a5c" },
}

local Glyph = function(key, size) return BY.Glyph(key, size) end

local function S()
    return A.Settings()
end

local function ItemInfo(id)
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(id) end
    return GetItemInfo(id)
end

---------------------------------------------------------------------------
-- The bags, sorted: entries { key, bag, slot, loc, itemID, link, name,
-- icon, quality, count, vendor (a unit), commodity, itemLevel, auction (can
-- be auctioned), section, why }
---------------------------------------------------------------------------
local entries, lines = {}, {}

-- The core's verdict (ItemValue.lua) as a section: kept, worth more here,
-- never priced here, or for a vendor (junk too)
local SECTION_OF = { keep = "keep", auction = "profit", unknown = "unknown", vendor = "vendor", junk = "vendor" }
local function Classify(e)
    local j = IF.ItemValue.Judge(e.bag, e.slot, { count = e.count, auction = true })
    if not j then return "unknown", "Not seen at the auction house yet" end
    return SECTION_OF[j.verdict] or "vendor", j.why
end

local function Scan()
    local byKey, list = {}, {}
    -- (the reagent bag too: the slot past the four bags)
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4) + (NUM_REAGENTBAG_SLOTS or 1))
    for bag = 0, last do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, n do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
                local auction = loc:IsValid() and AH.IsSellItemValid(loc, false) or false
                local name, _, quality, _, _, _, _, maxStack, _, _, vendor = ItemInfo(info.itemID)
                vendor = (not info.hasNoValue) and vendor or 0
                if auction or (vendor or 0) > 0 then
                    local status = auction and AH.GetItemCommodityStatus(loc)
                    local commodity = status == Enum.ItemCommodityStatus.Commodity
                    -- (gear one by one: each its own stats; the rest by item)
                    local key = commodity and ("c" .. info.itemID) or (info.stackCount or 1) > 1 and ("i" .. info.itemID)
                        or (bag .. ":" .. slot)
                    local e = byKey[key]
                    if e then
                        e.count = e.count + (info.stackCount or 1)
                    else
                        local itemLevel = (auction and not commodity and C_Item.GetCurrentItemLevel)
                            and C_Item.GetCurrentItemLevel(loc) or nil
                        e = {
                            key = key, bag = bag, slot = slot, loc = loc, itemID = info.itemID, link = info.hyperlink,
                            name = name or (info.hyperlink and info.hyperlink:match("%[(.-)%]")),
                            icon = info.iconFileID, quality = quality or info.quality, count = info.stackCount or 1,
                            stack = maxStack or info.stackCount or 1, vendor = vendor or 0, vendorUnknown = not name, auction = auction, commodity = commodity,
                            itemLevel = itemLevel,
                            -- (searched as the Buy tab's browse keys it: a sell search,
                            -- its level cleared, goes unanswered here)
                            itemKey = itemLevel and AH.MakeItemKey(info.itemID, itemLevel),
                        }
                        byKey[key] = e
                        list[#list + 1] = e
                    end
                end
            end
        end
    end
    -- (the search's: those whose name holds what's typed)
    local typed = ST.search and ST.search ~= "" and ST.search:lower()
    if typed then
        local found = {}
        for _, e in ipairs(list) do
            if (e.name or ""):lower():find(typed, 1, true) then found[#found + 1] = e end
        end
        list = found
    end
    for _, e in ipairs(list) do e.section, e.why = Classify(e) end
    -- By section, then the most worth first
    local order = {}
    for i, sec in ipairs(SECTIONS) do order[sec.key] = i end
    -- (worked out once an entry: a price reads its days)
    local worth = {}
    for _, e in ipairs(list) do
        worth[e] = math.max((A.UnitNet(e.itemID) or 0) * e.count, e.vendor * e.count)
    end
    table.sort(list, function(a, b)
        if a.section ~= b.section then return order[a.section] < order[b.section] end
        local wa, wb = worth[a], worth[b]
        if wa ~= wb then return wa > wb end
        return (a.name or "") < (b.name or "")
    end)
    entries = list
    -- The lines: each section's name, then its items
    lines = {}
    for _, sec in ipairs(SECTIONS) do
        local count, total = 0, 0
        for _, e in ipairs(list) do
            if e.section == sec.key then count, total = count + 1, total + worth[e] end
        end
        if count > 0 then
            lines[#lines + 1] = { header = sec, count = count, total = total }
            for _, e in ipairs(list) do
                if e.section == sec.key then lines[#lines + 1] = { entry = e } end
            end
        end
    end
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local f, rows, listBox, left
local sel = 1                 -- the line picked (an item's)
local top = 1
local P                       -- the picked item's sale: { entry, price, preset (a price button's key;
                              -- "mine": one's own), presets ({ [key] = price }), picked (chosen by hand),
                              -- touched (one's own price set), duration, amount ("one", "stack", "all"), qty,
                              -- listings, lowestNow, searching, searched, warn, pending, message }
local freeTop = false         -- the wheel scrolled the list (the pick out of view, kept)

-- A price still being typed: taken now (its box let go, ST.Typed)
local function TakeTyped()
    for _, b in ipairs(left.money.boxes) do b:ClearFocus() end
end

local function Entry()
    local line = lines[sel]
    return line and line.entry
end

local function VisibleRows()
    return math.floor((BY.H - 30 - 40) / ROW_H)
end

function ST.Build(parent)
    f = K.NewFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:Hide()

    -- Left: the list
    local listW = BY.W - 14 - 12 - LEFT_W - 16
    listBox = BY.Panel(f, 0.4)
    listBox:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -30)
    listBox:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 36)
    listBox:SetWidth(listW)
    rows = {}
    local width = listW - 12
    for i = 1, VisibleRows() do
        local r = K.NewFrame("Button", nil, listBox)
        r:SetSize(width, ROW_H - 4)
        r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW_H)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.focus = BY.FocusStroke(r)
        r.icon = BY.ItemIcon(r, 26)
        r.icon:SetPoint("LEFT", 6, 0)
        r.count = r:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 0, 0)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.name:SetPoint("RIGHT", r, "RIGHT", -110, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.value = K.ChatText(r, 11, KC.cream2)
        r.value:SetPoint("RIGHT", -8, 0)
        r.value:SetJustifyH("RIGHT")
        r.header = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.header:SetPoint("LEFT", 6, -4)
        r.headerInfo = K.ChatText(r, 11, KC.help)
        r.headerInfo:SetPoint("RIGHT", -8, -4)
        r.rule = r:CreateTexture(nil, "ARTWORK")
        r.rule:SetHeight(1)
        r.rule:SetPoint("BOTTOMLEFT", 0, 2)
        r.rule:SetPoint("BOTTOMRIGHT", 0, 2)
        r.rule:SetColorTexture(0.45, 0.38, 0.25, 0.8)
        r:SetScript("OnClick", function(self)
            if self.line and self.line.entry then
                sel = self.lineIndex
                ST.Pick()
            end
        end)
        BY.Hover(r, function(self)
            local e = self.line and self.line.entry
            if not e then return false end
            GameTooltip:SetBagItem(e.bag, e.slot)
        end)
        rows[i] = r
    end
    -- (the wheel scrolls the list, the pick left where it is)
    local wheel = { listBox }
    for _, r in ipairs(rows) do wheel[#wheel + 1] = r end
    BY.Wheel(wheel, function(dir)
        freeTop = true
        top = math.max(1, math.min(math.max(1, #lines - #rows + 1), top + dir))
        BY.Render()
    end)
    f.empty = K.ChatText(listBox, 13, KC.grey)
    f.empty:SetPoint("CENTER")
    -- The search, over the list: what's typed narrows it by name (Select)
    local ok, box = pcall(K.NewFrame, "EditBox", "ImprovedForeverAuctionSellSearch", f, "SearchBoxTemplate")
    if not ok then box = K.NewFrame("EditBox", "ImprovedForeverAuctionSellSearch", f, "InputBoxTemplate") end
    box:SetSize(listW - 8, 20)
    box:SetPoint("BOTTOMLEFT", listBox, "TOPLEFT", 6, 4)
    box:SetAutoFocus(false)
    box.apply = function(text)
        text = strtrim(text or "")
        if text == (ST.search or "") then return end
        ST.search = text
        ST.Refresh()
        BY.Render()
    end
    box:HookScript("OnTextChanged", function(self) self.apply(self:GetText()) end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.search = box

    -- Right: the picked item
    left = BY.Panel(f, 0.4)
    left:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -30)
    left:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 36)
    left:SetWidth(LEFT_W)
    left.icon = BY.ItemIcon(left, 40)
    left.icon:SetPoint("TOPLEFT", 14, -14)
    left.count = left:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    left.count:SetPoint("BOTTOMRIGHT", left.icon, "BOTTOMRIGHT", -1, 1)
    left.name = left:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    left.name:SetPoint("TOPLEFT", left.icon, "TOPRIGHT", 10, -2)
    left.name:SetPoint("RIGHT", left, "RIGHT", -14, 0)
    left.name:SetJustifyH("LEFT")
    left.name:SetWordWrap(false)
    left.why = K.ChatText(left, 11, KC.help)
    left.why:SetPoint("BOTTOMLEFT", left.icon, "BOTTOMRIGHT", 10, 2)
    left.why:SetPoint("RIGHT", left, "RIGHT", -14, 0)
    left.why:SetJustifyH("LEFT")
    left.chart = IF.AuctionChart.New(left, "Yours")
    left.chart:SetPoint("TOPLEFT", 10, -CHART_TOP)
    left.chart:SetPoint("TOPRIGHT", -10, -CHART_TOP)
    -- (from the bottom up: the box that posts, its margin, two lines of text, the amounts, the
    -- warning's two lines, the prices; the chart what is left)
    left.act = BY.ActBox(left)
    left.act:SetPoint("BOTTOMLEFT", MARGIN, 12)
    left.act:SetPoint("BOTTOMRIGHT", -MARGIN, 12)
    left.act.onDown = function() ST.Sell() end
    -- (what a sale brings)
    local receipt = K.NewFrame("Frame", nil, left)
    receipt:SetPoint("BOTTOMLEFT", left.act, "TOPLEFT", 4, 10)
    receipt:SetPoint("BOTTOMRIGHT", left.act, "TOPRIGHT", -4, 10)
    receipt:SetHeight(36)
    left.lines = {}
    for i = 1, 2 do
        local label = K.ChatText(receipt, 12, KC.help)
        label:SetPoint("TOPLEFT", 0, -(i - 1) * 18)
        local value = K.ChatText(receipt, 13, i == 1 and KC.title or KC.cream)
        value:SetPoint("TOPRIGHT", 0, -(i - 1) * 18)
        left.lines[i] = { label = label, value = value }
    end
    -- (a row of buttons under its name)
    local function Row(buttons, height, width, x, above)
        local row = K.NewFrame("Frame", nil, left)
        row:SetSize(width, height)
        row:SetPoint("BOTTOMLEFT", above, "TOPLEFT", x, 0)
        row.label = K.ChatText(left, 12, KC.help)
        row.label:SetPoint("BOTTOMLEFT", row, "TOPLEFT", 2, 4)
        row.buttons = {}
        for i, onClick in ipairs(buttons) do
            local b = BY.ChoiceButton(row, height)
            b:SetScript("OnClick", onClick)
            b:SetPoint("TOPLEFT", (i - 1) * ((width + GAP) / #buttons), 0)
            b:SetWidth((width + GAP) / #buttons - GAP)
            row.buttons[i] = b
        end
        -- n of them, over the row's whole width
        function row:Fit(n)
            local w = (width + GAP) / n - GAP
            for i, b in ipairs(self.buttons) do
                b:SetShown(i <= n)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", (i - 1) * (w + GAP), 0)
                b:SetWidth(w)
            end
        end
        return row
    end
    local inner = LEFT_W - 2 * MARGIN
    local half = (inner - 14) / 2
    local over = K.NewFrame("Frame", nil, left)
    over:SetSize(inner, 10)
    over:SetPoint("BOTTOMLEFT", receipt, "TOPLEFT", -4, 0)
    local amounts, durations, prices = {}, {}, {}
    for i = 1, 3 do amounts[i] = function(self) ST.SetAmount(self.amount) BY.Render() end end
    for i = 1, #DURATIONS do durations[i] = function() ST.SetDuration(i) BY.Render() end end
    for i, p in ipairs(PRICES) do
        prices[i] = function()
            TakeTyped()
            ST.SetPreset(p[1])
            BY.Render()
            -- (one's own: typed)
            if p[1] == "mine" then left.money.boxes[1]:SetFocus() end
        end
    end
    left.amounts = Row(amounts, 30, half, 0, over)
    left.amounts.label:SetText("Amount")
    left.durations = Row(durations, 30, half, half + 14, over)
    left.durations.label:SetText("Duration")
    left.warn = K.ChatText(left, 12, KC.warn)
    left.warn:SetPoint("BOTTOMLEFT", left.amounts, "TOPLEFT", 0, 24)
    left.warn:SetSize(inner, 30)
    left.warn:SetJustifyH("CENTER")
    left.warn:SetJustifyV("MIDDLE")
    left.warn:SetWordWrap(true)
    if left.warn.SetMaxLines then left.warn:SetMaxLines(2) end
    left.prices = Row(prices, 38, inner, 0, left.amounts)
    left.prices:ClearAllPoints()
    left.prices:SetPoint("BOTTOMLEFT", left.amounts, "TOPLEFT", 0, 24 + 30 + 4)
    left.prices.label:SetText("Price each")
    -- (the price itself, over its buttons: with the mouse typed, on the pad its arrows while it is one's own)
    left.rightArrow = K.Text(left, 20, KC.focus)
    left.rightArrow:SetPoint("BOTTOMRIGHT", left.prices, "TOPRIGHT", -2, 5)
    left.rightArrow:SetText("›")
    left.price = K.Text(left, 20, KC.title)
    left.price:SetPoint("RIGHT", left.rightArrow, "LEFT", -8, 0)
    left.leftArrow = K.Text(left, 20, KC.focus)
    left.leftArrow:SetPoint("RIGHT", left.price, "LEFT", -8, 0)
    left.leftArrow:SetText("‹")
    left.money = BY.MoneyBox(left, function(copper) ST.Typed(copper) end)
    left.money:SetPoint("BOTTOMRIGHT", left.prices, "TOPRIGHT", 0, 3)
    BY.Wheel({ left.prices }, function(dir) ST.StepPrice(-dir, IsShiftKeyDown()) BY.Render() end)
    -- (the lowest price, up to four lines, under the chart)
    left.info = K.ChatText(left, 12, KC.cream2)
    left.info:SetPoint("BOTTOMLEFT", left.prices, "TOPLEFT", 0, 34)
    left.info:SetSize(inner, 44)
    left.info:SetJustifyH("CENTER")
    left.info:SetJustifyV("MIDDLE")
    -- (the price steps as bars, right of the narrow chart: RenderLeft places both)
    left.offers = IF.AuctionChart.Offers(left, { pad = 0 })
    left.chart:SetPoint("BOTTOMLEFT", left.info, "TOPLEFT", -4, 4)
    left.vendorOnly = K.ChatText(left, 15, KC.cream)
    left.vendorOnly:SetPoint("TOP", left.chart, "BOTTOM", 0, -60)
    left.vendorOnly:SetWidth(LEFT_W - 40)
    left.vendorOnly:SetJustifyH("CENTER")
    left.sale = { left.act, receipt, left.amounts, left.amounts.label, left.durations, left.durations.label, left.warn,
        left.prices, left.prices.label, left.price, left.leftArrow, left.rightArrow, left.info, left.offers }
    return f
end

---------------------------------------------------------------------------
-- The picked item's sale
---------------------------------------------------------------------------
-- The prices suggested, the picked button's taken (one's own set by hand: kept)
local function Suggest()
    local price, presets, warn, key = A.Suggest(P.entry.itemID, P.listings, P.entry.vendor,
        A.VersionOf(P.entry.itemID, P.entry.link))
    P.warn, P.presets = warn, {}
    for _, p in ipairs(presets) do P.presets[p.key] = p.price end
    if P.picked == "mine" then return end
    local pick = P.picked and P.presets[P.picked] and P.picked or key
    -- (nothing known: a price to start one's own from)
    P.preset, P.price = pick or "mine", pick and P.presets[pick] or price
end

-- A price button picked: its price; one's own: the last one set for the item, else from here
function ST.SetPreset(key)
    local price = P.presets[key]
    if not price and key ~= "mine" then return end
    P.preset, P.picked, P.message = key, key, nil
    P.price = price or P.price
end

-- One's own price (kept: its next sale starts at it)
local function SetOwn(price)
    P.price = A.Round(math.max(price, 1))
    P.preset, P.picked, P.touched, P.message = "mine", "mine", true, nil
    P.presets.mine = P.price
    A.SetMyPrice(P.entry.itemID, P.price)
end

-- The amounts there are to pick: { { key, units } }, fewest first, each number once
local function Amounts()
    local e, list = P.entry, {}
    if e.count > 1 then list[1] = { "one", 1 } end
    if e.stack > 1 and e.stack < e.count then list[#list + 1] = { "stack", e.stack } end
    list[#list + 1] = { "all", e.count }
    return list
end

function ST.SetAmount(key)
    P.amount, P.message = key, nil
    P.qty = P.entry.count
    for _, a in ipairs(Amounts()) do
        if a[1] == key then P.qty = a[2] end
    end
end

-- (kept: the next sale starts at it)
function ST.SetDuration(i)
    P.duration, P.message = i, nil
    S().duration = i
end

-- One's own price a step up or down (dir 1 / -1)
function ST.StepPrice(dir, fast)
    if not (P and P.entry.auction) then return end
    local step = A.PriceStep(P.price) * (fast and 10 or 1)
    SetOwn(math.floor((P.price + dir * step) / step + 0.5) * step)
end

-- Still the item picked (the bags read again since: a new entry, the same key)
local function Picked(e)
    return P ~= nil and P.entry.key == e.key
end

-- What is listed of an entry, of gear kept by version its own (nil: not searched this session)
local function Listed(e)
    return A.Listed(e.itemID, e.itemLevel, A.VersionOf(e.itemID, e.link))
end

-- The picked item's listings in (its search's, or its live refresh's)
local function Listings(e, listings)
    if not Picked(e) then return end
    P.listings = listings and (Listed(e) or listings) or P.listings
    P.lowestNow = P.listings and P.listings[1] and P.listings[1].unit
    Suggest()
    BY.Render()
end

-- Its prices kept live once its first search is over (A.Watch), not while a post
-- is asked, the keyboard is up or the page is away
local function Watch(e)
    P.watch = A.Watch({ itemID = e.itemID, commodity = e.commodity, itemLevel = e.itemLevel, itemKey = e.itemKey,
        fn = function(listings) Listings(e, listings) end,
        paused = function()
            return not Picked(e) or P.pending ~= nil or BY.typing
                or not (f and f:IsVisible()) or IF.AuctionConfirm.IsShown()
        end })
end

local function Search(retried)
    local e = P.entry
    P.searching, P.pending, P.tried = true, nil, true
    A.Search(e.itemID, e.commodity, e.itemLevel, function(listings)
        if not Picked(e) then return end
        -- (no answer in time: asked once more before giving up on live prices)
        if not listings and not retried then return Search(true) end
        P.searching, P.searched = false, true
        -- (kept live even after no answer: the next one may come)
        Watch(e)
        Listings(e, listings)
        if not listings then
            P.warn = "No answer from the auction house: prices from history"
            BY.Render()
        end
    end, e.itemKey)
end

-- The picked item (R3 held: its Wiki page)
function ST.FocusedItem()
    local e = P and P.entry
    return e and (e.link or e.itemID)
end

-- A new item picked: its sale set up (looked up after a moment's rest)
function ST.Pick()
    TakeTyped()
    local e = Entry()
    if not e then
        P = nil
        return BY.Render()
    end
    if P and P.entry.key == e.key then
        P.entry = e
        return BY.Render()
    end
    P = {
        entry = e, duration = S().duration,
        listings = Listed(e), pickedAt = GetTime(),
    }
    P.lowestNow = P.listings and P.listings[1] and P.listings[1].unit
    P.searched = P.listings ~= nil
    ST.SetAmount(S().quantity)
    if e.auction then Suggest() end
    BY.Render()
end

-- The own price (each) under what a vendor pays each (0: no vendor buys it)
local function UnderVendor(e)
    return e.vendor > 0 and P.price < e.vendor
end

local postedAt = 0

local function Posted(e, duration, qty, price)
    IF.Print("posted " .. qty .. " × " .. (e.link or e.name or "item") .. " at " .. A.Money(price)
        .. " each (" .. DURATIONS[duration] .. ").")
    P.message = "|cff5fd35fPosted|r"
end

-- From a press (the server wants a hardware event for these)
-- The item still where it was (nothing moved in the bags meanwhile)
local function StillThere(e)
    return P and P.entry == e and e.loc:IsValid() and C_Item.GetItemID(e.loc) == e.itemID
end

-- The entry now in the list when a question is accepted (the bags may have been read again
-- meanwhile): the same stack as asked about, or nil
local function Current(e, qty)
    local now = P and P.entry
    if now and now.key == e.key and now.link == e.link and now.count >= qty and StillThere(now) then return now end
end

-- Sent; a price the server warns about: a popup, its Cross posts it
local function Send(e, duration, qty, price)
    local needsConfirm
    if e.commodity then
        needsConfirm = AH.PostCommodity(e.loc, duration, qty, price)
    else
        needsConfirm = AH.PostItem(e.loc, duration, qty, nil, price)
    end
    if not needsConfirm then return Posted(e, duration, qty, price) end
    P.pending = true
    IF.AuctionConfirm.Show({
        title = "Price warning", over = BY.window,
        icon = e.icon, count = qty, name = e.name or "item", quality = e.quality,
        sub = "|cffff7a5cThe auction house warns about this price|r",
        lines = { { "Price each", A.Money(price) }, { "Duration", DURATIONS[duration] } },
        total = { "Post it anyway?", A.Money(price * qty) },
        accept = "Post anyway",
        onAccept = function()
            if not P then return end
            P.pending = nil
            local now = Current(e, qty)
            if not now then
                P.message = "The item moved: press again"
                return BY.Render()
            end
            postedAt = GetTime()
            if now.commodity then
                AH.ConfirmPostCommodity(now.loc, duration, qty, price)
            else
                AH.ConfirmPostItem(now.loc, duration, qty, nil, price)
            end
            Posted(now, duration, qty, price)
            BY.Render()
        end,
        onCancel = function()
            if P then P.pending = nil end
            BY.Render()
        end,
    })
end

-- Under the vendor price: asked first, its Cross sends it (in that press: the server wants a hardware
-- event). P.pending stays unset: the window being up already holds the other presses, and a hide
-- (combat) doesn't call onCancel
local function DoPost(e)
    if not StillThere(e) or IF.InCombat() then return end
    local duration, qty, price = P.duration, P.qty, P.price
    if not UnderVendor(e) then return Send(e, duration, qty, price) end
    local question
    question = {
        title = "Below the vendor price", over = BY.window,
        icon = e.icon, count = qty, name = e.name or "item", quality = e.quality,
        sub = "|cffff7a5cA vendor pays " .. A.Money(e.vendor) .. " each for this|r",
        lines = { { "Price each", A.Money(price) }, { "Duration", DURATIONS[duration] } },
        total = { "Sell it for less than a vendor?", A.Money(price * qty) },
        accept = "Post anyway",
        onAccept = function()
            -- (a double press: the second tap comes before the question could be read, so the same question
            -- is shown again, with what the first press read: P may have changed since)
            if GetTime() - postedAt < POST_GAP then return IF.AuctionConfirm.Show(question) end
            local now = Current(e, qty)
            if now then
                postedAt = GetTime()
                Send(now, duration, qty, price)
            elseif P then
                P.message = "The item moved: press again"
            end
            BY.Render()
        end,
        onCancel = function() BY.Render() end,
    }
    IF.AuctionConfirm.Show(question)
end

-- R2 + Cross (or a click on the box): posted, at a price looked up or set by
-- hand; a press right after the last post isn't taken (the next item is picked by itself
-- then: a double press would sell it too)
local function Post()
    local e = P.entry
    if IF.InCombat() or not StillThere(e) or P.pending or GetTime() - postedAt < POST_GAP then return end
    if not (P.searched or P.touched) then
        P.message = "Looking up its price: press again"
        return
    end
    if e.vendorUnknown then
        -- (no item data when the bags were read: its vendor price decides the question)
        local vendor = select(11, ItemInfo(e.itemID))
        if not vendor then
            P.message = "Looking up the item: press again"
            return
        end
        e.vendor, e.vendorUnknown = vendor, nil
    end
    P.message = nil
    postedAt = GetTime()
    DoPost(e)
end

-- The mouse's click on the box: a price being typed is taken first
function ST.Sell()
    if not (P and P.entry.auction) or IF.AuctionConfirm.IsShown() then return end
    TakeTyped()
    Post()
    BY.Render()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function Deposit()
    local e = P.entry
    if not e.loc:IsValid() then return nil end
    if e.commodity then return AH.CalculateCommodityDeposit(e.itemID, P.duration, P.qty) end
    return AH.CalculateItemDeposit(e.loc, P.duration, P.qty)
end

local function RenderList()
    local shown = #rows
    sel = math.max(1, math.min(sel, #lines))
    if not freeTop then
        if sel < top then top = sel end
        if sel > top + shown - 1 then top = sel - shown + 1 end
        -- (a section's name kept in view above its first item)
        if top > 1 and lines[top - 1] and lines[top - 1].header and sel == top then top = top - 1 end
    end
    top = math.max(1, math.min(top, math.max(1, #lines - shown + 1)))
    f.empty:SetShown(#lines == 0)
    f.empty:SetText((ST.search or "") ~= "" and "Nothing in the bags by that name" or "Nothing in the bags to sell")
    local fr, fg, fb = BY.FocusColor()
    for i, r in ipairs(rows) do
        local index = top + i - 1
        local line = lines[index]
        r:SetShown(line ~= nil)
        if line then
            r.line, r.lineIndex = line, index
            local isHeader = line.header ~= nil
            r.header:SetShown(isHeader)
            r.headerInfo:SetShown(isHeader)
            r.rule:SetShown(isHeader)
            r.icon:SetShown(not isHeader)
            r.icon.border:SetShown(not isHeader)
            r.count:SetShown(not isHeader)
            r.name:SetShown(not isHeader)
            r.value:SetShown(not isHeader)
            if isHeader then
                r.bg:SetColorTexture(0, 0, 0, 0)
                r.focus:Hide()
                r.header:SetText(line.header.color .. line.header.label:upper() .. "|r")
                r.headerInfo:SetText(line.count .. (line.count == 1 and " item" or " items")
                    .. (line.header.key ~= "keep" and ("  ·  " .. A.Money(line.total)) or ""))
            else
                local e = line.entry
                local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
                r.bg:SetColorTexture(0, 0, 0, 0.35)
                r.icon:SetTexture(e.icon or 134400)
                r.icon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
                r.count:SetText(e.count > 1 and e.count or "")
                r.name:SetText(e.name or ("item " .. e.itemID))
                r.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
                local unit = A.UnitNet(e.itemID)
                if e.section == "profit" or (e.section == "keep" and unit) then
                    r.value:SetText("≈ " .. A.Money(unit * e.count))
                elseif e.section == "unknown" then
                    r.value:SetText("|cff9d917a?|r")
                else
                    r.value:SetText(e.vendor > 0 and ("vendor " .. A.Money(e.vendor * e.count)) or "")
                end
                local on = index == sel
                r.focus:SetShown(on)
                r.focus:SetVertexColor(fr, fg, fb)
            end
        end
    end
end

-- The age badge where RenderLeft put it (the bars' last row, else the front of
-- the info): alone when only it changed (ten times a second while live)
local function ShowBadge()
    P.badge = A.WatchBadge(P.watch, P.entry.itemID, P.entry.itemLevel)
    if left.offers:IsShown() then
        left.offers:SetStatus((P.badge or "") .. (P.searching and " |cff9d917a(checking...)|r" or ""))
    elseif P.infoLine then
        left.info:SetText(A.BadgeLine(P.badge, P.infoLine) .. P.infoRest)
    end
end

local function RenderLeft()
    local e = P and P.entry
    left:SetShown(e ~= nil)
    if not e then return end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
    left.icon:SetTexture(e.icon or 134400)
    left.icon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
    left.count:SetText(e.count > 1 and e.count or "")
    left.name:SetText(e.name or ("item " .. e.itemID))
    left.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
    local sec
    for _, s in ipairs(SECTIONS) do
        if s.key == e.section then sec = s end
    end
    left.why:SetText(sec.color .. sec.label .. "|r  ·  " .. e.why)
    -- (the chart full width, or narrow with the offers beside it; drawn once its width is known)
    local function DrawChart(narrow)
        left.chart:SetNarrow(narrow)
        left.chart:ClearAllPoints()
        left.chart:SetPoint("TOPLEFT", 10, -CHART_TOP)
        left.chart:SetPoint("BOTTOMLEFT", left.info, "TOPLEFT", -4, 4)
        if narrow then
            left.chart:SetWidth(CHART_W)
        else
            left.chart:SetPoint("TOPRIGHT", -10, -CHART_TOP)
        end
        left.chart:Draw({ itemID = e.itemID, lowestNow = P.lowestNow, price = e.auction and P.price or nil,
            searching = P.searching })
    end
    for _, part in ipairs(left.sale) do part:SetShown(e.auction) end
    left.vendorOnly:SetShown(not e.auction)
    if not e.auction then
        DrawChart(false)
        left.money:Hide()
        left.vendorOnly:SetText("Can't be auctioned (bound).|nA vendor pays " .. A.Money(e.vendor * e.count)
            .. (e.count > 1 and (" for all " .. e.count) or "") .. ".")
        return
    end
    local mouse, own = BY.Mouse(), P.preset == "mine"
    left.money:SetShown(mouse)
    if mouse then left.money:Set(P.price) end
    left.price:SetShown(not mouse)
    left.price:SetText(A.Money(P.price))
    local fr, fg, fb = BY.FocusColor()
    for _, arrow in ipairs({ left.leftArrow, left.rightArrow }) do
        arrow:SetShown(not mouse and own)
        arrow:SetTextColor(fr, fg, fb)
    end
    for i, p in ipairs(PRICES) do
        local b, price = left.prices.buttons[i], P.presets[p[1]]
        if p[1] == "mine" then price = own and P.price or price end
        b:Set(p[2], price and A.Money(price) or p[1] == "mine" and "set it" or "none", not price and p[1] ~= "mine")
        b:SetOn(P.preset == p[1])
    end
    local choices = Amounts()
    left.amounts:Fit(#choices)
    for i, a in ipairs(choices) do
        local b = left.amounts.buttons[i]
        b.amount = a[1]
        b:Set(a[1] == "all" and a[2] > 1 and "All " .. a[2] or tostring(a[2]))
        b:SetOn(P.qty == a[2])
    end
    for i, b in ipairs(left.durations.buttons) do
        local hours = DURATIONS[i]:match("^(%d+) ")
        b:Set(hours and hours .. " h" or DURATIONS[i])
        b:SetOn(P.duration == i)
    end
    P.badge = A.WatchBadge(P.watch, e.itemID, e.itemLevel)
    local sales = A.SaleText(e.itemID, nil, { listings = P.listings, price = P.price, qty = P.qty,
        version = A.VersionOf(e.itemID, e.link) })
    local elsewhere = A.ElsewhereText(e.itemID, true)
    -- (with price steps the bars say the lowest, the badge and the offers: the info keeps the rest)
    local bars = P.listings and #P.listings > 0
    local function SetInfo(withLine1)
        local text
        P.infoLine = nil
        if withLine1 then
            local parts = {}
            if P.lowestNow then
                parts[#parts + 1] = "Lowest " .. A.Money(P.lowestNow) .. (P.searching and " |cff9d917a(checking...)|r" or "")
            elseif P.searching then
                parts[#parts + 1] = "Checking the auction house..."
            elseif P.searched then
                parts[#parts + 1] = "None listed now"
            end
            local offers = A.OffersText(P.listings)
            P.infoLine = table.concat(parts, "   ·   ")
            P.infoRest = (offers and ("|n" .. offers) or "")
                .. (sales and ("|n" .. sales) or "") .. (elsewhere and ("|n" .. elsewhere) or "")
            text = A.BadgeLine(P.badge, P.infoLine) .. P.infoRest
        else
            text = (sales or "") .. (elsewhere and ((sales and "|n" or "") .. elsewhere) or "")
        end
        left.info:SetText(text)
        -- (a line of 12 px text takes 15 with its spacing, a wrapped line counted
        -- by the string's own height; the chart and offers above take what is left)
        left.info:SetHeight(math.max(15 * select(2, text:gsub("|n", "")) + (text == "" and 0 or 15),
            math.ceil(left.info:GetStringHeight())))
    end
    SetInfo(not bars)
    local top, infoTop = left:GetTop(), left.info:GetTop()
    local room = (top and infoTop) and (top - CHART_TOP - (infoTop + 4)) or 0
    local steps = bars and A.OfferSteps(P.listings, IF.AuctionChart.OffersFit(room, 0)) or {}
    steps = #steps > 0 and steps or nil
    -- (no room for bars: the info takes back the lowest, the badge and the offers)
    if bars and not steps then SetInfo(true) end
    DrawChart(steps ~= nil)
    left.offers:SetShown(steps ~= nil)
    if steps then
        left.offers:ClearAllPoints()
        left.offers:SetPoint("TOPLEFT", left.chart, "TOPRIGHT", 8, 0)
        left.offers:SetPoint("TOPRIGHT", left, "TOPRIGHT", -10, -CHART_TOP)
        local status = (P.badge or "") .. (P.searching and " |cff9d917a(checking...)|r" or "")
        status = status ~= "" and status or nil
        left.offers:SetHeight(left.offers:Height(#steps, status ~= nil))
        left.offers:Draw(steps, { status = status })
    end
    local below = UnderVendor(e) and ("|cffff7a5cBelow the vendor price: a vendor pays " .. A.Money(e.vendor) .. " each|r")
    left.warn:SetText(P.message or below or P.warn or "")
    local total = P.price * P.qty
    local deposit = Deposit()
    left.lines[1].label:SetText("After the " .. math.floor(A.Cut() * 100) .. "% cut")
    left.lines[1].value:SetText(A.Money(total * (1 - A.Cut())))
    left.lines[2].label:SetText("Deposit |cff9d917a(back if sold)|r")
    left.lines[2].value:SetText(deposit and A.Money(deposit) or "?")
    left.act:Set(BY.ActKeys() .. "Sell " .. P.qty, A.Money(total), BY.armed and not mouse)
end

local function RenderTip()
    if BY.Hovering() then return end
    local e = P and P.entry
    if not e or BY.TipsOff() then
        if GameTooltip:GetOwner() == BY.window then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(BY.window, "ANCHOR_NONE")
    BY.PlaceTip()
    GameTooltip:SetBagItem(e.bag, e.slot)
    GameTooltip:Show()
    BY.Compare()
end

function ST.Render()
    if not f then return end
    RenderList()
    RenderLeft()
    RenderTip()
end

function ST.Hints()
    local e = P and P.entry
    local parts = {}
    if e and e.auction then
        local own = P.preset == "mine"
        parts[#parts + 1] = Glyph("RT") .. " + " .. Glyph("A") .. " Sell"
        parts[#parts + 1] = Glyph("DPAD_LR") .. (own and " Set price" or " Price")
        parts[#parts + 1] = Glyph("Y") .. (own and " Suggested" or " Own price")
        parts[#parts + 1] = Glyph("LB") .. " Amount"
        parts[#parts + 1] = Glyph("RB") .. " Duration"
    end
    parts[#parts + 1] = Glyph("LT") .. " Section"
    parts[#parts + 1] = Glyph("BACK") .. " Search"
    parts[#parts + 1] = Glyph("X") .. " Refresh"
    parts[#parts + 1] = Glyph("B") .. " Close"
    return table.concat(parts, "   ")
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
-- The next item line up / down (headers skipped); by section: the first
-- item of the next one, round from the last
local function Move(dir)
    local i = sel
    repeat
        i = i + dir
    until i < 1 or i > #lines or lines[i].entry
    if lines[i] then sel = i end
end

local function NextSection()
    local i = sel
    repeat i = i % #lines + 1 until lines[i].header
    sel = i + 1
end

-- The price button to the left / right (dir -1 / 1) that has a price, one's own left out (Triangle's)
local function StepPreset(dir)
    local n, at = #PRICES - 1, 1
    for i = 1, n do
        if PRICES[i][1] == P.preset then at = i end
    end
    for i = 1, n do
        local key = PRICES[(at - 1 + dir * i) % n + 1][1]
        if P.presets[key] then return ST.SetPreset(key) end
    end
end

function ST.Press(name, fast)
    -- (the pad's moves: the pick in view again)
    if name == "UP" or name == "DOWN" or name == "LT" then freeTop = false end
    if name == "UP" or name == "DOWN" then
        Move(name == "UP" and -1 or 1)
        ST.Pick()
        return true
    elseif name == "LT" then
        if #lines > 0 then NextSection() end
        ST.Pick()
        return true
    elseif name == "RT" then
        -- (held for Cross: the box lit)
        BY.Render()
        return true
    elseif name == "BACK" then
        BY.TypeInto(f.search, ST.search)
        return true
    elseif name == "X" then
        -- (the page again: the bags read, the picked one's listings asked for)
        ST.Refresh()
        if P and P.entry.auction then P.tried = false end
        BY.Render()
        return true
    end
    local e = P and P.entry
    if not e or not e.auction then return name ~= "B" end
    if name == "LEFT" or name == "RIGHT" then
        local dir = name == "RIGHT" and 1 or -1
        if P.preset == "mine" then ST.StepPrice(dir, fast) else StepPreset(dir) end
    elseif name == "LB" then
        local choices, at = Amounts(), 0
        for i, a in ipairs(choices) do
            if a[2] == P.qty then at = i end
        end
        ST.SetAmount(choices[at % #choices + 1][1])
    elseif name == "RB" then
        ST.SetDuration(P.duration % #DURATIONS + 1)
    elseif name == "Y" then
        -- (one's own price, and back to the one to start at)
        if P.preset ~= "mine" then
            ST.SetPreset("mine")
        else
            local want = S().pricing
            if P.presets[want] then ST.SetPreset(want) else StepPreset(1) end
        end
    elseif name == "A" then
        if BY.armed then
            Post()
        else
            P.message = "Hold " .. Glyph("RT", 16) .. " and press " .. Glyph("A", 16) .. " to sell"
        end
    else
        return name ~= "B"
    end
    BY.Render()
    return true
end

-- R2 let go: the box no longer lit
function ST.Release(name)
    if name == "RT" then BY.Render() end
end

-- The mouse's buttons in the window's bottom band
function ST.MouseHints()
    return { { "Refresh", function() BY.Press("X") end } }
end

-- A price typed (the mouse's boxes): one's own
function ST.Typed(copper)
    local e = P and P.entry
    if not (e and e.auction) or copper <= 0 then return BY.Render() end
    if A.Round(copper) == P.price then return end
    SetOwn(copper)
    BY.Render()
end

-- A moment's rest on an item: its listings looked up, then kept live
function ST.Update(now)
    if not P or not P.entry.auction then return end
    -- (the age badge counts up, and falls back to the scan's when the answers stop)
    if A.WatchBadge(P.watch, P.entry.itemID, P.entry.itemLevel) ~= P.badge then ShowBadge() end
    if P.tried then return end
    if now - P.pickedAt >= SEARCH_AFTER then
        Search()
        BY.Render()
    end
end

function ST.Refresh()
    local key = P and P.entry.key
    Scan()
    -- The same item kept picked (or the line where it was)
    for i, line in ipairs(lines) do
        if line.entry and line.entry.key == key then sel = i end
    end
    if not Entry() then Move(1) end
    if not Entry() then Move(-1) end
    if P and Entry() and Entry().key == key then
        P.entry = Entry()
        -- (its count may have changed)
        local message = P.message
        ST.SetAmount(P.amount)
        P.message = message
    else
        P = nil
        ST.Pick()
    end
end

function ST.Show()
    f:Show()
    sel, top, freeTop = 1, 1, false
    ST.Refresh()
    if not Entry() then Move(1) end
    P = nil
    ST.Pick()
end

function ST.Hide()
    if f then f:Hide() end
    if P then A.StopWatch(P.watch) end
    if GameTooltip:GetOwner() == BY.window then GameTooltip:Hide() end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_POST_WARNING" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then
        P = nil
        return
    end
    if event == "AUCTION_HOUSE_POST_WARNING" then
        -- Ours to confirm (our popup), not the game's dialog (after its own
        -- handler); (the event comes during the post call itself)
        if f and f:IsShown() then
            C_Timer.After(0, function()
                if StaticPopup_Hide then StaticPopup_Hide("AUCTION_HOUSE_POST_WARNING") end
            end)
        end
        return
    end
    if f and f:IsShown() then
        ST.Refresh()
        BY.Render()
    end
end)

if IF.Upgrades then
    IF.Upgrades.OnChange(function()
        if f and f:IsShown() then
            ST.Refresh()
            BY.Render()
        end
    end)
end

-- Probe for the empty Sell tab: an error in the page, or a list without a line and what the
-- bags held then, into IF.db.sellLog (the last 40, one like the last left out)
local lastLog
local function Log(text)
    if not IF.db or text == lastLog then return end
    lastLog = text
    IF.db.sellLog = IF.db.sellLog or {}
    local log = IF.db.sellLog
    log[#log + 1] = date("%d.%m. %H:%M:%S ") .. text
    if #log > 40 then table.remove(log, 1) end
end
for _, name in ipairs({ "Build", "Refresh", "Render" }) do
    local run = ST[name]
    ST[name] = function(...)
        local ok, result = xpcall(run, function(err)
            Log(name .. ": " .. tostring(err) .. "\n" .. tostring(debugstack and debugstack(2)))
            return err
        end, ...)
        if not ok then error(result, 0) end
        if name == "Refresh" and #lines == 0 then
            local slots, items, valid, unnamed = 0, 0, 0, 0
            for bag = 0, NUM_BAG_SLOTS or 4 do
                for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                    slots = slots + 1
                    local info = C_Container.GetContainerItemInfo(bag, slot)
                    if info and info.itemID then
                        items = items + 1
                        local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
                        if loc:IsValid() and AH.IsSellItemValid(loc, false) then valid = valid + 1 end
                        if not ItemInfo(info.itemID) then unnamed = unnamed + 1 end
                    end
                end
            end
            Log(("empty: slots %d, items %d, valid %d, no data %d, search '%s'"):format(slots, items, valid, unnamed,
                tostring(ST.search)))
        end
        return result
    end
end

BY.AddPage(ST)
