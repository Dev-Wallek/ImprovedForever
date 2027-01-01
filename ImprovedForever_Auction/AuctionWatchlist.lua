-- The auction house window's Watchlist tab (AuctionBuyClassic.lua's window):
-- items the player picked (Watch on an item's screen, a name typed here,
-- Shift + click on an item), one row each: searched or not, its lowest
-- price, the most the player pays for one ("max buy-in"), how many are up
-- at that or less, and a button that buys them.
-- While the tab is up the items that are on are searched one after the
-- other, as fast as the house takes it (the one searched longest ago next).
-- One press buys one item: all at its max or less, as many as the money
-- pays, the cheapest first (AuctionDetail.lua's deals, DT.BuyDeal); gear an
-- auction a press. Without a max nothing is bought.
-- A press with nothing at the max yet buys nothing and draws nothing: it is
-- held (`waiting`), and let go once a price is there it buys. The game
-- takes a buy only from a press or a release, never from a button held.
-- With R2 held, or the mouse at work on a row's Buy field, that item alone
-- is searched.
-- Each row shows its lowest price over the last 30 s (AuctionChart.lua's
-- Trail), drawn every 0.1 s; its points are the answers, kept in memory only.
-- The list is the account's: ImprovedForeverAuctionDB.watchlist = { { id,
-- on, max (copper, nil: none) } }, in the order added.
-- L3, or a click on its icon or name, opens an item's screen over the list,
-- Circle goes back; the list's searches rest meanwhile.
-- WL.Has(itemID), WL.Toggle(itemID).
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction
local AH = C_AuctionHouse
local BY = IF.AuctionBuy
local DT = IF.AuctionDetail
local Glyph, Mouse = BY.Glyph, BY.Mouse

local WL = { key = "watch", label = "Watchlist", icon = "Interface\\Icons\\INV_Misc_Spyglass_03" }
IF.AuctionWatchlist = WL

local BOX_W = BY.W - 14 - 16
local ROW_W, ROW_H = BOX_W - 20, 68
local MID = 14                 -- a row's line of texts, over its middle: the price trail is under it
local ROWS_TOP = 84
local ROWS = math.floor((BY.H - 30 - 36 - ROWS_TOP - 8) / ROW_H)
-- A row's columns, each one's right edge from the row's right, and its width
local BUY_X, BUY_W = 8, 170
local UNITS_X, UNITS_W = BUY_X + BUY_W + 10, 64
local MAX_X, MAX_W = UNITS_X + UNITS_W + 8, 190
local LOWEST_X, LOWEST_W = MAX_X + MAX_W + 10, 100

local f, box, rows, search, money, emptyText, status, age
local sel, top = 1, 1
local struck = {}              -- [itemID] = its last search had something at its max buy-in or less
local lookedAt = {}            -- [itemID] = when its last search was sent
local BULK_MAX, BULK_WAIT, SEARCH_AGAIN = 100, 5, 10
local bulkAt, bulkIDs          -- the goods' request sent (its answer waited for), and the goods in it
local bulkNext = 1             -- the first good of the next request
local bulkLast               -- the goods' request was the last one sent: the gear's turn
local bulkSeen = {}            -- [itemID] = { price (nil: not listed there), qty, at } of the last answer
local bulkHot = {}             -- [itemID] = true: its price at its max or less changed, searched at once
local editing                  -- the entry whose max is being typed (with the mouse)
local waiting                  -- the entry a held press waits to buy
local clicked, clickedAt       -- the entry whose Buy field the mouse pressed last, and when
local CLICK_LASTS = 1          -- it alone is searched this long after a click (the next one comes)
local trails = {}              -- [itemID] = its price trail's points (AC.Trail), at = its last answer's time
local TRAIL_EVERY = 0.1
local trailedAt = 0

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
local function List()
    ImprovedForeverAuctionDB = ImprovedForeverAuctionDB or {}
    local db = ImprovedForeverAuctionDB
    db.watchlist = db.watchlist or {}
    return db.watchlist
end

local function Find(itemID)
    for i, e in ipairs(List()) do
        if e.id == itemID then return i end
    end
end

function WL.Has(itemID)
    return Find(itemID) ~= nil
end

local function Add(itemID)
    if not Find(itemID) then table.insert(List(), { id = itemID, on = true }) end
    sel = Find(itemID)
end

local function Remove(i)
    table.remove(List(), i)
    editing, waiting, clicked = nil, nil, nil
end

function WL.Toggle(itemID)
    local i = Find(itemID)
    if i then Remove(i) else Add(itemID) end
end

local function Entry()
    return List()[sel]
end

-- What the game knows of it (nil: not in yet, it comes with an event)
local function Info(e)
    return AH.GetItemKeyInfo(AH.MakeItemKey(e.id))
end

-- What others list of it, as last searched (nil: not yet): { { unit, count } }
local function Listed(e)
    local all = A.Listed(e.id)
    if not all then return nil end
    local list = {}
    for _, l in ipairs(all) do
        if l.count > l.own then list[#list + 1] = { l.unit, l.count - l.own } end
    end
    return list
end

-- The bulk answer of a good, when it is newer than its single search's (nil: the single one stands)
local function Bulk(e)
    local b, all = bulkSeen[e.id], A.Listed(e.id)
    if b and (not all or b.at > all.at) then return b end
end

-- What the house is seen to list of it, in Listed's form, and when: the bulk answer's lowest
-- price and count, or the single search's listings (nil: not seen yet)
local function Seen(e)
    local b = Bulk(e)
    if b then return b.price and { { b.price, b.qty } } or {}, b.at end
    local list, all = Listed(e), A.Listed(e.id)
    if list and all then return list, all.at end
end

-- What a press on it buys (A.Cheap): units, cost, how many are that cheap. A good the bulk
-- answer has above its max (or not listed) buys nothing, whatever the single search saw.
local function Cheap(e)
    local b = Bulk(e)
    if b and not (b.price and e.max and b.price <= e.max) then return 0, 0, 0 end
    local list, info = e.max and Listed(e), Info(e)
    if not (list and info) then return 0, 0, 0 end
    return A.Cheap(list, e.max, not info.isCommodity and 1 or nil, GetMoney())
end

local function Deal(result)
    local e = result.entry
    return { limit = function() return e.max end, most = function() end, none = "None at your max or less" }
end

local function Result(e)
    return { itemKey = AH.MakeItemKey(e.id), entry = e }
end

local function Hit(e)
    return e.on and select(3, Cheap(e)) > 0
end

-- Its search answered: a sound as something at its max comes up (a setting), once until that is gone
local function Searched(e)
    local hit = Hit(e)
    if hit and not struck[e.id] and A.Settings().watchSound and f and f:IsVisible() then
        PlaySound(SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 or 12889)
    end
    struck[e.id] = hit
    BY.Render()
end

-- A press on it: bought, or with nothing at its max yet held till it is let go
local function Buy(e)
    waiting = nil
    if not e.max then return DT.Say("Set a max buy-in first") end
    if not e.on then return DT.Say("Turn its search on first") end
    if not Hit(e) then
        waiting = e
        return
    end
    local result = Result(e)
    DT.BuyDeal(result, Deal(result))
end

-- The held press let go: bought if there is something at its max now
local function LetGo()
    local e = waiting
    waiting = nil
    if not (e and e.max and Hit(e)) then return end
    local result = Result(e)
    DT.BuyDeal(result, Deal(result), true)
end

-- The item whose screen is over the list (nil: none)
local function Opened()
    local D = DT.Get()
    return D and not D.deal and D.itemID or nil
end

-- (not while a buy is under way: its answer is still to come)
local function OpenItem(e)
    if DT.Busy() or not Info(e) then return end
    for _, b in ipairs(money.boxes) do b:ClearFocus() end
    editing, waiting, clicked = nil, nil, nil
    DT.Open(e.id)
    BY.Render()
end

---------------------------------------------------------------------------
-- Changing it
---------------------------------------------------------------------------
-- The max a step up or down; none yet: the lowest price now (else the
-- latest lowest price); under a step: none again
local function StepMax(e, dir, fast)
    if not e.max then
        local list = Seen(e)
        e.max = list and list[1] and list[1][1] or (A.Price(e.id)) or 100
        e.max = math.max(1, math.floor(e.max))
        return
    end
    local step = A.PriceStep(e.max) * (fast and 10 or 1)
    local max = math.floor((e.max + dir * step) / step + 0.5) * step
    e.max = max > 0 and max or nil
end

local function ToggleAll()
    local on = true
    for _, e in ipairs(List()) do
        if e.on then on = false end
    end
    for _, e in ipairs(List()) do e.on = on end
end

-- What is typed or linked: an item's link or ID joins the list, a name is
-- looked for in the Buy tab (its Watch adds it)
local function Typed(text)
    text = strtrim(text or "")
    if text == "" then return end
    search:SetText("")
    local id = tonumber(text:match("item:(%d+)") or text)
    if id then
        Add(id)
        return BY.Render()
    end
    BY.SetTab("buy")
    BY.searchBox:SetText(text)
    BY.searchBox.apply(text)
end

local function Edit(e)
    -- (another one's typed: taken first)
    for _, b in ipairs(money.boxes) do b:ClearFocus() end
    editing = e
    BY.Render()
    money.boxes[1]:SetFocus()
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local function Column(parent, x, width, size, color)
    local text = K.ChatText(parent, size, color)
    text:SetPoint("RIGHT", -x, MID)
    text:SetWidth(width)
    text:SetJustifyH("RIGHT")
    text:SetWordWrap(false)
    return text
end

local function MakeRow(box, i)
    local r = K.NewFrame("Button", nil, box)
    r:SetSize(ROW_W, ROW_H - 4)
    r:SetPoint("TOPLEFT", 10, -ROWS_TOP - (i - 1) * ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    if not BY.Atlas(r.bg, "Looting_ItemCard_BG") then r.bg:SetColorTexture(0.1, 0.1, 0.1, 0.8) end
    r.focus = BY.FocusStroke(r)
    r.tick = r:CreateTexture(nil, "ARTWORK")
    r.tick:SetSize(22, 22)
    r.tick:SetPoint("LEFT", 10, MID)
    r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    r.check = r:CreateTexture(nil, "OVERLAY")
    r.check:SetAllPoints(r.tick)
    r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.icon = BY.ItemIcon(r, 28)
    r.icon:SetPoint("LEFT", 40, MID)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.name:SetPoint("LEFT", 78, MID)
    r.name:SetPoint("RIGHT", -(LOWEST_X + LOWEST_W + 8), MID)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.lowest = Column(r, LOWEST_X, LOWEST_W, 13, KC.cream2)
    r.units = Column(r, UNITS_X, UNITS_W, 13, KC.cream2)
    -- (no mouse of their own: the row stays the one under it, its click asks which)
    for part, at in pairs({ max = { MAX_X, MAX_W }, buy = { BUY_X, BUY_W } }) do
        local b = K.NewFrame("Frame", nil, r)
        b:SetSize(at[2], 30)
        b:SetPoint("RIGHT", -at[1], MID)
        b:EnableMouse(false)
        BY.SlotArt(b)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.text:SetPoint("CENTER")
        r[part] = b
    end
    r.trail = IF.AuctionChart.Trail(r)
    r.trail:SetSize(ROW_W - 78 - 46, 20)
    r.trail:SetPoint("BOTTOMLEFT", 78, 6)
    r.span = K.ChatText(r, 10, KC.dimGold)
    r.span:SetPoint("LEFT", r.trail, "RIGHT", 8, 0)
    r.span:SetText(IF.AuctionChart.TRAIL .. " s")
    r:SetScript("OnMouseDown", function(self, button)
        local e = self.entry
        if button ~= "LeftButton" or not e or IsModifierKeyDown() then return end
        sel = self.index
        DT.DropPress()
        if self.buy:IsMouseOver() then
            clicked, clickedAt = e, GetTime()
            Buy(e)
            if waiting then return end
        elseif self.max:IsMouseOver() then
            return Edit(e)
        elseif self.tick:IsMouseOver() then
            e.on = not e.on
        elseif self.icon:IsMouseOver() or self.name:IsMouseOver() then
            return OpenItem(e)
        end
        BY.Render()
    end)
    r:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" then return end
        if waiting then
            clickedAt = GetTime()
            if not self.buy:IsMouseOver() then waiting = nil end
            return LetGo()
        end
        BY.MouseUp()
    end)
    BY.Hover(r, function(self)
        if not self.entry then return false end
        GameTooltip:SetItemByID(self.entry.id)
    end)
    r.watched = true
    return r
end

function WL.Build(parent)
    f = K.NewFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f:Hide()
    box = BY.Panel(f, 0.4)
    box:SetPoint("TOPLEFT", 14, -30)
    box:SetPoint("BOTTOMRIGHT", -16, 36)

    local label = K.ChatText(box, 12, KC.dimGold)
    label:SetPoint("TOPLEFT", 14, -15)
    label:SetText("Add an item")
    search = K.NewFrame("EditBox", nil, box, "InputBoxTemplate")
    search:SetSize(240, 22)
    search:SetPoint("LEFT", label, "RIGHT", 14, 0)
    search:SetAutoFocus(false)
    search.apply = Typed
    search:SetScript("OnEnterPressed", function(self)
        local text = self:GetText()
        self:ClearFocus()
        Typed(text)
    end)
    local how = K.ChatText(box, 11, KC.help)
    how:SetPoint("LEFT", search, "RIGHT", 12, 0)
    how:SetPoint("RIGHT", -14, 0)
    how:SetJustifyH("LEFT")
    how:SetWordWrap(false)
    how:SetText("A name opens the search in Buy: Watch there adds it. Shift + click an item adds it at once.")
    status = K.ChatText(box, 11, KC.help)
    status:SetPoint("TOPLEFT", 14, -42)
    -- (the prices' age in a place of its own: no message covers it)
    age = K.ChatText(box, 11, KC.help)
    age:SetPoint("TOPRIGHT", -14, -42)
    age:SetJustifyH("RIGHT")
    status:SetPoint("TOPRIGHT", age, "TOPLEFT", -12, 0)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(false)

    for _, head in ipairs({ { "Lowest", LOWEST_X, LOWEST_W }, { "Max buy-in, each", MAX_X, MAX_W },
        { "To buy", UNITS_X, UNITS_W } }) do
        local text = K.ChatText(box, 11, KC.dimGold)
        text:SetPoint("TOPRIGHT", -(10 + head[2]), -ROWS_TOP + 18)
        text:SetWidth(head[3])
        text:SetJustifyH("RIGHT")
        text:SetText(head[1])
    end
    emptyText = K.ChatText(box, 13, KC.grey)
    emptyText:SetPoint("CENTER")
    emptyText:SetText("Nothing watched yet")

    rows = {}
    for i = 1, ROWS do rows[i] = MakeRow(box, i) end
    money = BY.MoneyBox(box, function(copper)
        if editing then editing.max = copper > 0 and copper or nil end
        BY.Render()
    end)
    BY.Wheel({ box, unpack(rows) }, function(dir)
        top = math.max(1, math.min(math.max(1, #List() - ROWS + 1), top + dir))
        BY.Render()
    end)
    return f
end

function WL.Show()
    f:Show()
    DT.Into(f, 14, -30, -16, 36, true)
end

function WL.Hide()
    editing, waiting, clicked = nil, nil, nil
    f:Hide()
end

local function Select(i)
    waiting = nil
    sel = math.max(1, math.min(i, #List()))
    if sel < top then top = sel end
    if sel > top + ROWS - 1 then top = sel - ROWS + 1 end
end

local function RenderRow(r, e, i)
    local info = Info(e)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info and info.quality or 1]
    local list = Seen(e)
    local lowest = list and list[1] and list[1][1]
    local units, cost, up = Cheap(e)
    local D = DT.Get()
    local busy = D and D.deal and DT.Busy() and D.itemID == e.id
    r.check:SetShown(e.on and true or false)
    r.icon:SetTexture(info and info.iconFileID or 134400)
    r.icon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
    r.name:SetText(info and info.itemName or "...")
    r.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
    r.lowest:SetText(not e.on and "off" or not list and "..." or lowest and A.Money(lowest) or "none up")
    local color = e.on and lowest and e.max and lowest <= e.max and { 0.37, 0.83, 0.37 } or KC.cream2
    r.lowest:SetTextColor(color[1], color[2], color[3])
    r.max.text:SetText(e.max and A.Money(e.max) or "|cff9d917anone|r")
    r.max:SetShown(editing ~= e)
    if editing == e then
        money:ClearAllPoints()
        money:SetPoint("CENTER", r.max, "CENTER", 0, 0)
        money:SetFrameLevel(r:GetFrameLevel() + 5)
        money:Set(e.max)
        money:Show()
    end
    r.units:SetText(e.on and up > 0 and up or "")
    r.buy:SetShown(busy or e.on and e.max ~= nil)
    r.buy.text:SetText(busy and "Buying..." or up == 0 and "Waiting" or units == 0 and "Not enough money"
        or (waiting == e and "Let go to buy " or "Buy ") .. units .. "  |cffd8ccb0·|r  " .. A.Money(cost))
    if r.buy.text.SetTextScale then
        r.buy.text:SetTextScale(1)
        r.buy.text:SetTextScale(math.min(1, (BUY_W - 16) / math.max(1, r.buy.text:GetStringWidth())))
    end
    r.buy:SetAlpha((busy or units > 0) and 1 or 0.5)
    r:SetAlpha(e.on and 1 or 0.6)
    r.trail:SetShown(e.on and true or false)
    r.span:SetShown(e.on and true or false)
    local fr, fg, fb = BY.FocusColor()
    r.focus:SetShown(i == sel)
    r.focus:SetVertexColor(fr, fg, fb)
end

-- The pick's tooltip beside the window, with the pad
local function Tip()
    if Mouse() then return end
    local e = Entry()
    if not e or BY.TipsOff() then
        if GameTooltip:GetOwner() == BY.window then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(BY.window, "ANCHOR_NONE")
    BY.PlaceTip()
    GameTooltip:SetItemByID(e.id)
    GameTooltip:Show()
    BY.Compare()
end

local function RenderStatus()
    local on, oldest, newest = 0, nil, 0
    for _, e in ipairs(List()) do
        local at
        if e.on then at = select(2, Seen(e)) end
        if e.on then on = on + 1 end
        if at then
            oldest = math.min(oldest or at, at)
            newest = math.max(newest, at)
        end
    end
    local text = on .. " of " .. #List() .. " searched"
    -- (live while the round's newest answer is young)
    local live = oldest and GetTime() - newest < A.LIVE_STALE and oldest or nil
    local badge = A.AgeBadge(live) or ""
    if badge ~= age.shown then
        age.shown = badge
        age:SetText(badge)
    end
    text = DT.Said() or text
    if text ~= status.shown then
        status.shown = text
        status:SetText(text)
    end
end

-- The answers since the last look added to their items' trails, the rows' drawn
local function Trails(now)
    if now - trailedAt < TRAIL_EVERY then return end
    trailedAt = now
    for _, e in ipairs(List()) do
        local list, at
        if e.on then list, at = Seen(e) end
        local points = trails[e.id] or {}
        trails[e.id] = points
        if at and at ~= points.at then
            points.at = at
            points[#points + 1] = { at, list[1] and list[1][1] }
        end
        IF.AuctionChart.TrimTrail(points, now)
    end
    for _, r in ipairs(rows) do
        if r:IsShown() and r.entry.on then r.trail:Draw(trails[r.entry.id] or {}, now, r.entry.max) end
    end
end

function WL.Render()
    local opened = Opened()
    box:SetShown(not opened)
    if opened then
        DT.Render()
        return BY.Tip()
    end
    local list = List()
    sel = math.max(1, math.min(sel, #list))
    top = math.max(1, math.min(top, #list - ROWS + 1))
    emptyText:SetShown(#list == 0)
    if not (editing and Mouse()) then
        editing = nil
        money:Hide()
    end
    for i, r in ipairs(rows) do
        local index = top + i - 1
        local e = list[index]
        r.index, r.entry = index, e
        r:SetShown(e ~= nil)
        if e then RenderRow(r, e, index) end
    end
    RenderStatus()
    Tip()
end

function WL.FocusedItem()
    if Opened() then return Opened() end
    local e = Entry()
    return e and e.id
end

function WL.Hints()
    if Opened() then return DT.Hints() .. Glyph("B") .. " Back" end
    return Glyph("RT") .. " + " .. Glyph("A") .. " Buy   " .. Glyph("DPAD_UD") .. " Move   " .. Glyph("DPAD_LR")
        .. " Max   " .. Glyph("A") .. " On / off   " .. Glyph("LS") .. " Open   " .. Glyph("Y") .. " All   " .. Glyph("X") .. " Remove   "
        .. Glyph("BACK") .. " Add   " .. Glyph("B") .. " Close"
end

function WL.MouseHints()
    if Opened() then return {} end
    local e = Entry()
    return { { "All on / off", function() ToggleAll() BY.Render() end },
        e and { "Remove", function() Remove(sel) BY.Render() end } or nil }
end

function WL.StickStep(dir)
    if Opened() then return end
    Select(sel + dir)
    BY.Render()
end

function WL.Press(name, fast)
    if Opened() then
        DT.Press(name, fast)
        return true
    end
    if name ~= "A" and name ~= "RT" then waiting = nil end
    if name == "B" then return false end
    local e = Entry()
    if name == "BACK" then
        BY.TypeInto(search, "")
        return true
    end
    if not e then return true end
    if name == "UP" or name == "DOWN" then
        Select(sel + (name == "DOWN" and 1 or -1) * (fast and 5 or 1))
    elseif name == "LEFT" or name == "RIGHT" then
        StepMax(e, name == "RIGHT" and 1 or -1, fast)
    elseif name == "RT" then
        -- (held for Cross: the house kept free, a commodity's price asked ahead)
        if e.on and Cheap(e) > 0 and not DT.Busy() then
            local result = Result(e)
            DT.OpenDeal(result, Deal(result))
            DT.Press("RT")
        end
    elseif name == "A" and BY.armed then
        -- (drawn by the buy itself: a press too many costs nothing)
        Buy(e)
        return true
    elseif name == "A" then
        e.on = not e.on
    elseif name == "X" then
        Remove(sel)
    elseif name == "Y" then
        ToggleAll()
    elseif name == "LS" then
        OpenItem(e)
        return true
    end
    BY.Render()
    return true
end

-- A or R2 let go (whichever comes first: both mean the held press)
function WL.Release(name)
    if name == "A" or name == "RT" then LetGo() end
end

---------------------------------------------------------------------------
-- The searches: the row about to be bought from in front (the mouse on one
-- with something to buy, the pad's pick with R2 held), the others in turn;
-- an item being pressed for (Pressed) alone, the others wait
---------------------------------------------------------------------------
local function Pressed(now)
    local e
    if not Mouse() then
        e = BY.armed and Entry()
    elseif waiting or clicked and now - clickedAt < CLICK_LASTS then
        e = waiting or clicked
    end
    return e and e.on and e.max and Info(e) and e or nil
end

-- The gear on the list, in turn (the stackable goods come from the bulk request)
local function Next()
    local best
    for _, e in ipairs(List()) do
        if e.on and Info(e) and not Info(e).isCommodity
            and (not best or (lookedAt[e.id] or 0) < (lookedAt[best.id] or 0)) then
            best = e
        end
    end
    return best
end

-- The stackable goods on the list: their prices come in one request
local function Goods()
    local goods = {}
    for _, e in ipairs(List()) do
        local info = e.on and Info(e)
        if info and info.isCommodity then goods[#goods + 1] = e end
    end
    return goods
end

-- The goods' prices in one request (BULK_MAX at most; the rest in turn after) when the
-- house is quiet; the next one waits for this one's answer, or BULK_WAIT seconds
local function BulkTick(now)
    if bulkAt and now - bulkAt >= BULK_WAIT then bulkAt = nil end
    if bulkAt or BY.tab ~= "watch" or not A.Quiet(nil) then return end
    local goods = Goods()
    if #goods == 0 then return end
    if #goods <= BULK_MAX or bulkNext > #goods then bulkNext = 1 end
    local ids, keys = {}, {}
    for i = bulkNext, math.min(bulkNext + BULK_MAX - 1, #goods) do
        ids[#ids + 1] = goods[i].id
        keys[#keys + 1] = AH.MakeItemKey(goods[i].id)
    end
    if not A.SendBulk(keys) then return end
    bulkNext = bulkNext + #ids
    bulkIDs, bulkAt, bulkLast = ids, now, true
    -- (a Buy list still incomplete: loaded again when its tab is shown)
    if BY.sweeping or BY.sweepMore or BY.searching or AH.HasFullBrowseResults and not AH.HasFullBrowseResults() then
        BY.stale = true
    end
end

-- The house closed: no answer comes any more
function WL.Closed()
    bulkAt = nil
end

-- The house's browse answer to the goods' request: each one's lowest price and how many are
-- up, kept for this list only. A good not in it counts as not listed.
function WL.Answer()
    if not bulkAt then return false end
    bulkAt = nil
    local got = {}
    for _, r in ipairs(AH.GetBrowseResults() or {}) do
        if r.itemKey and r.minPrice then got[r.itemKey.itemID] = r end
    end
    local now = GetTime()
    for _, id in ipairs(bulkIDs) do
        local r, old = got[id], bulkSeen[id]
        local new = { price = r and r.minPrice, qty = r and r.totalQuantity, at = now }
        -- (a price or count changed: searched at once, and kept so until it is)
        if new.price and (not old or old.price ~= new.price or old.qty ~= new.qty) then bulkHot[id] = true end
        bulkSeen[id] = new
        local i = Find(id)
        local e = i and List()[i]
        if e and not (new.price and e.max and new.price <= e.max) then struck[id] = false end
    end
    return true
end

-- A good due a single search: its bulk price at its max or less, changed since the last
-- answer, or not searched for SEARCH_AGAIN seconds
local function Due(now)
    for _, e in ipairs(List()) do
        local b = e.on and bulkSeen[e.id]
        if b and b.price and e.max and b.price <= e.max and (bulkHot[e.id] or now - (lookedAt[e.id] or 0) >= SEARCH_AGAIN) then
            return e
        end
    end
end

function WL.Update(now)
    if Opened() then return end
    -- (the age badge counts up, and falls back to the scan's when the answers stop; text only)
    RenderStatus()
    Trails(now)
    -- (the pad taken away with R2 down, by the keyboard or the Wiki: no release comes)
    if waiting and not Mouse() and not BY.armed then waiting = nil end
    if editing then
        local typing = false
        for _, b in ipairs(money.boxes) do typing = typing or b:HasFocus() end
        if not typing then
            editing = nil
            BY.Render()
        end
    end
    local pressed = Pressed(now)
    local e = pressed
    if not Mouse() then
        e = BY.armed and Entry()
    elseif not e and BY.Hovering() and BY.hover.watched then
        e = BY.hover.entry
    end
    BY.InFront(e and e.on and Cheap(e) > 0 and Result(e) or nil, Deal, now)
    -- (at its max: the house is the press's, the deal in front keeps it fresh)
    if pressed and Cheap(pressed) > 0 then return end
    -- (a due search goes before the goods' request, the gear's in turn with it: one at a time in the throttle)
    local due = pressed or Due(now) or bulkLast and Next()
    if not due then BulkTick(now) end
    e = A.Quiet(nil, pressed ~= nil) and (due or Next())
    if not e then return end
    local commodity = Info(e).isCommodity
    lookedAt[e.id], BY.backAt, bulkHot[e.id], bulkLast = now, now, nil, nil
    A.Search(e.id, commodity, nil, function() Searched(e) end, not commodity and AH.MakeItemKey(e.id) or nil)
end

if HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link)
        local id = f and f:IsVisible() and IsShiftKeyDown() and type(link) == "string" and link:match("item:(%d+)")
        if not id then return end
        Add(tonumber(id))
        BY.Render()
    end)
end

BY.AddPage(WL)
