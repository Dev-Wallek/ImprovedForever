-- The auction house window's Auctions tab (AuctionBuyClassic.lua's window): the
-- player's own auctions, each with what it asks, how long it has left and
-- whether it is still the lowest (Auction.lua's prices: "Undercut" when
-- someone asks less), sold ones first (their money waits in the mail).
-- The D-pad picks; Square asks for the list again; R2 held + Cross cancels
-- (Cross alone never; with the mouse the box under the list, which asks
-- first; the deposit is lost, the row says what cancelling costs).
-- L1 / R1: the list, or what was traded (AuctionSales.lua).
-- The picked one's tooltip beside the window.
-- (the framed window, its side tabs, dark panels and card rows)
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction
local AH = C_AuctionHouse
local BY = IF.AuctionBuy

local OW = { key = "auctions", label = "Auctions", icon = "Interface\\Icons\\INV_Scroll_03" }
IF.AuctionOwned = OW

local ROW_H = 44
local SOLD = Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
local BANDS = { [0] = "Short", [1] = "Medium", [2] = "Long", [3] = "Very long" }

local Glyph = function(key, size) return BY.Glyph(key, size) end

local TOP = -64                    -- the views, under their buttons
local f, page, rows, summary, message
local view = "list"                -- or "sales"
local auctions = {}
local cancelling = {}              -- the auction IDs cancelled here, until the game confirms
local sel, top = 1, 1
local loading = false
local freeTop = false              -- the wheel scrolled the list (the pick out of view, kept)

local function AuctionTip(a)
    if a.itemLink then
        GameTooltip:SetHyperlink(a.itemLink)
    elseif GameTooltip.SetItemKey then
        GameTooltip:SetItemKey(a.itemKey.itemID, a.itemKey.itemLevel, a.itemKey.itemSuffix)
    end
end

local function TimeLeft(a)
    local s = a.timeLeftSeconds
    if s and s > 0 then
        local h = math.floor(s / 3600)
        local m = math.floor((s % 3600) / 60)
        if h >= 1 then return h .. " h " .. (m > 0 and (m .. " min") or "") end
        return math.max(1, m) .. " min"
    end
    return a.timeLeft and BANDS[a.timeLeft] or ""
end

local Unit, Total = A.OwnedUnit, A.OwnedTotal

-- Someone asks less (the latest lowest seen today), or nil
local function Undercut(a)
    if a.status == SOLD then return nil end
    local unit = Unit(a)
    local itemID = a.itemKey.itemID
    local version = A.VersionOf(itemID, a.itemLink)
    local day, lowest = A.Latest(itemID)
    if version then
        local seen = A.History(itemID, 1, nil, version)[1]
        day, lowest = seen and seen.day, seen and seen.lowest
    end
    if unit and day == A.Today() and lowest and lowest < unit - 0.5 then return lowest end
end

-- Undercutting that one brings less than a vendor pays: better left up
local function Keep(a, lower)
    return A.BelowFloor(lower, (select(11, C_Item.GetItemInfo(a.itemLink or a.itemKey.itemID))))
end

function OW.Query()
    if not A.IsOpen() then return end
    loading = true
    AH.QueryOwnedAuctions({ { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false } })
    A.lastQuery = "owned"
end

local function Loaded()
    loading = false
    auctions = AH.GetOwnedAuctions() or {}
    -- Sold first (to collect), then by name
    table.sort(auctions, function(a, b)
        if (a.status == SOLD) ~= (b.status == SOLD) then return a.status == SOLD end
        local ia = AH.GetItemKeyInfo(a.itemKey)
        local ib = AH.GetItemKeyInfo(b.itemKey)
        return (ia and ia.itemName or "") < (ib and ib.itemName or "")
    end)
    sel = math.max(1, math.min(sel, #auctions))
end

function OW.Build(parent)
    page = K.NewFrame("Frame", nil, parent)
    page:SetAllPoints(parent)
    page:Hide()
    page.tabs = {}
    for i, v in ipairs({ { "list", "My auctions" }, { "sales", "My trades" } }) do
        local b = BY.ChoiceButton(page, 26)
        b:SetWidth(120)
        b:SetPoint("TOPLEFT", 14 + (i - 1) * 126, -32)
        b:SetScript("OnClick", function() OW.SetView(v[1]) end)
        b.view, b.label = v[1], v[2]
        page.tabs[i] = b
    end
    page.sales = IF.AuctionSales.Build(page, TOP, page.tabs[2])
    f = K.NewFrame("Frame", nil, page)
    f:SetAllPoints(page)
    summary = K.ChatText(f, 12, KC.cream2)
    summary:SetPoint("LEFT", page.tabs[2], "RIGHT", 14, 0)
    message = K.ChatText(f, 12, KC.warn)
    message:SetPoint("TOPRIGHT", -20, -38)
    message:SetJustifyH("RIGHT")
    local box = BY.Panel(f, 0.4)
    box:SetPoint("TOPLEFT", 14, TOP)
    box:SetPoint("BOTTOMRIGHT", -16, 36)
    f.empty = K.ChatText(box, 13, KC.grey)
    f.empty:SetPoint("CENTER")
    rows = {}
    local width = BY.W - 30 - 12
    -- (room under the rows for the box that cancels)
    for i = 1, math.floor((BY.H + TOP - 36 - 12 - 44) / ROW_H) do
        local r = K.NewFrame("Button", nil, box)
        r:SetSize(width, ROW_H - 4)
        r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW_H)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        if not BY.Atlas(r.bg, "Looting_ItemCard_BG") then r.bg:SetColorTexture(0.1, 0.1, 0.1, 0.8) end
        r.focus = BY.FocusStroke(r)
        r.icon = BY.ItemIcon(r, 34)
        r.icon:SetPoint("LEFT", 6, 0)
        r.count = r:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", -1, 1)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -2)
        r.name:SetWidth(330)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.sub = K.ChatText(r, 11, KC.help)
        r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 2)
        r.time = K.ChatText(r, 12, KC.cream2)
        r.time:SetPoint("LEFT", r, "LEFT", 400, 0)
        r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.price:SetPoint("TOPRIGHT", -12, -6)
        r.state = K.ChatText(r, 11, KC.help)
        r.state:SetPoint("BOTTOMRIGHT", -12, 5)
        r:SetScript("OnClick", function(self)
            if self.index then
                sel = self.index
                OW.message = nil
                BY.Render()
            end
        end)
        BY.Hover(r, function(self)
            local a = self.index and auctions[self.index]
            if not a then return false end
            AuctionTip(a)
        end)
        rows[i] = r
    end
    -- (the wheel scrolls the list, the pick left where it is)
    local wheel = { box }
    for _, r in ipairs(rows) do wheel[#wheel + 1] = r end
    BY.Wheel(wheel, function(dir)
        freeTop = true
        top = math.max(1, math.min(math.max(1, #auctions - #rows + 1), top + dir))
        BY.Render()
    end)
    f.act = BY.ActBox(box)
    f.act:SetPoint("BOTTOMLEFT", 8, 8)
    f.act:SetPoint("BOTTOMRIGHT", -8, 8)
    f.act.onDown = function() OW.AskCancel() end
    return page
end

function OW.SetView(v)
    view = v
    OW.message = nil
    BY.Render()
end

local RenderAct

function OW.Render()
    if not f then return end
    for _, b in ipairs(page.tabs) do
        b:Set(b.label)
        b:SetOn(b.view == view)
    end
    f:SetShown(view == "list")
    page.sales:SetShown(view == "sales")
    if view == "sales" then return IF.AuctionSales.Render() end
    local n = #auctions
    sel = math.max(1, math.min(sel, math.max(1, n)))
    local shown = #rows
    if not freeTop then
        if sel < top then top = sel end
        if sel > top + shown - 1 then top = sel - shown + 1 end
    end
    top = math.max(1, math.min(top, math.max(1, n - shown + 1)))
    local active, sold, worth, undercut = 0, 0, 0, 0
    for _, a in ipairs(auctions) do
        if a.status == SOLD then sold = sold + 1 else active = active + 1 end
        worth = worth + (Total(a) or 0)
        local lower = Undercut(a)
        if lower and not Keep(a, lower) then undercut = undercut + 1 end
    end
    summary:SetText(active .. " up  ·  " .. sold .. " sold" .. (sold > 0 and " |cff9d917a(money in the mail)|r" or "")
        .. "  ·  worth " .. A.Money(worth)
        .. (undercut > 0 and ("  ·  |cffff7a5c" .. undercut .. " undercut|r") or ""))
    message:SetText(OW.message or "")
    f.empty:SetShown(n == 0)
    f.empty:SetText(loading and "Loading..." or "No auctions of yours")
    local fr, fg, fb = BY.FocusColor()
    for i, r in ipairs(rows) do
        local index = top + i - 1
        local a = auctions[index]
        r:SetShown(a ~= nil)
        if a then
            r.index = index
            local info = AH.GetItemKeyInfo(a.itemKey)
            local c = info and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
            r.icon:SetTexture(info and info.iconFileID or 134400)
            r.icon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
            r.count:SetText(a.quantity > 1 and a.quantity or "")
            r.name:SetText(info and info.itemName or "...")
            r.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
            local unit = Unit(a)
            r.sub:SetText(a.quantity > 1 and unit and (A.Money(unit) .. " each") or "")
            local isSold = a.status == SOLD
            r.time:SetText(isSold and "" or TimeLeft(a))
            local total = Total(a)
            r.price:SetText(total and A.Money(total) or "...")
            local lower = Undercut(a)
            if isSold then
                r.state:SetText("|cff5fd35fSold|r")
            elseif lower and Keep(a, lower) then
                r.state:SetText("|cffffd100Keep: " .. A.Money(lower) .. " is under vendor|r")
            elseif lower then
                r.state:SetText("|cffff7a5cUndercut: " .. A.Money(lower) .. " each|r")
            else
                r.state:SetText("")
            end
            local on = index == sel
            r.focus:SetShown(on)
            r.focus:SetVertexColor(fr, fg, fb)
        end
    end
    RenderAct()
    -- The picked one's tooltip, under the tabs
    local a = not BY.TipsOff() and auctions[sel]
    if BY.Hovering() then
        return
    elseif a then
        GameTooltip:SetOwner(BY.window, "ANCHOR_NONE")
        BY.PlaceTip()
        AuctionTip(a)
        GameTooltip:Show()
        BY.Compare()
    elseif GameTooltip:GetOwner() == BY.window then
        GameTooltip:Hide()
    end
end

-- What a cancel costs (the house's fee; its deposit, lost too, isn't in it)
local function CancelCost(a)
    return AH.GetCancelCost and AH.GetCancelCost(a.auctionID) or 0
end

-- The box that cancels; with R2 held the picked row says what it costs
function RenderAct()
    local a = auctions[sel]
    local up = a ~= nil and a.status ~= SOLD
    local armed = BY.armed and not BY.Mouse()
    f.act:SetShown(up)
    if not up then return end
    f.act:Set(BY.ActKeys() .. "Cancel auction", nil, armed)
    for _, r in ipairs(rows) do
        if armed and r:IsShown() and r.index == sel then
            r.state:SetText("|cffff7a5cCancelling costs " .. A.Money(CancelCost(a)) .. " and the deposit|r")
        end
    end
end

-- The picked auction's item (R3 held: its Wiki page)
function OW.FocusedItem()
    if view == "sales" then return IF.AuctionSales.Item() end
    local a = auctions[sel]
    return a and (a.itemLink or (a.itemKey and a.itemKey.itemID))
end

function OW.Hints()
    local parts = {}
    local a = auctions[sel]
    if view == "sales" then
        parts[1] = IF.AuctionSales.Hints()
    else
        if a and a.status ~= SOLD then parts[1] = Glyph("RT") .. " + " .. Glyph("A") .. " Cancel auction" end
        parts[#parts + 1] = Glyph("DPAD_UD") .. " Move"
        parts[#parts + 1] = Glyph("X") .. " Refresh"
    end
    parts[#parts + 1] = Glyph("LB") .. " " .. Glyph("RB") .. " Auctions / Trades"
    parts[#parts + 1] = Glyph("B") .. " Close"
    return table.concat(parts, "   ")
end

local function Refresh()
    OW.message = nil
    OW.Query()
    BY.Render()
end

-- The mouse's buttons in the legend's place (the box under the list cancels)
function OW.MouseHints()
    return { { "Refresh", Refresh } }
end

-- The picked auction, if it can be cancelled now (else nil, said why)
local function Cancelable()
    local a = auctions[sel]
    if not a or a.status == SOLD or IF.InCombat() then return nil end
    if AH.CanCancelAuction and not AH.CanCancelAuction(a.auctionID) then
        OW.message = "That one can't be cancelled"
        return nil
    end
    return a
end

-- From a press (the server wants a hardware event)
local function Cancel(a)
    if IF.InCombat() then return end
    OW.message = "Cancelling..."
    cancelling[a.auctionID] = true
    AH.CancelAuction(a.auctionID)
end

-- The mouse's click on the box: asked first
function OW.AskCancel()
    local a = not IF.AuctionConfirm.IsShown() and Cancelable()
    if a then
        local info = AH.GetItemKeyInfo(a.itemKey) or {}
        local cost = CancelCost(a)
        IF.AuctionConfirm.Show({
            title = "Cancel this auction?", over = BY.window,
            icon = info.iconFileID, count = a.quantity, name = info.itemName or "item", quality = info.quality,
            text = a.quantity .. " × " .. (info.itemName or "item") .. (a.quantity > 1 and " come" or " comes")
                .. " back by mail. The deposit is lost.",
            lines = cost > 0 and { { "Cancelling costs", A.Money(cost) } } or nil,
            accept = "Cancel it", cancel = "Keep",
            onAccept = function()
                Cancel(a)
                BY.Render()
            end,
        })
    end
    BY.Render()
end

-- R2 let go: the box no longer lit
function OW.Release(name)
    if name == "RT" then BY.Render() end
end

function OW.Press(name, fast)
    if name == "LB" or name == "RB" then
        OW.SetView(name == "LB" and "list" or "sales")
        return true
    elseif view == "sales" then
        if not IF.AuctionSales.Press(name, fast) then return false end
    elseif name == "UP" or name == "DOWN" then
        freeTop = false
        sel = math.max(1, math.min(#auctions, sel + (name == "UP" and -1 or 1) * (fast and 5 or 1)))
        OW.message = nil
    elseif name == "X" then
        Refresh()
        return true
    elseif name == "A" then
        if BY.armed then
            local a = Cancelable()
            if a then Cancel(a) end
        elseif auctions[sel] and auctions[sel].status ~= SOLD then
            OW.message = "Hold " .. Glyph("RT", 16) .. " and press " .. Glyph("A", 16) .. " to cancel"
        end
    elseif name ~= "RT" then
        return name ~= "B"
    end
    BY.Render()
    return true
end

function OW.Show()
    page:Show()
    OW.message = nil
    OW.Query()
end

function OW.Hide()
    if page then page:Hide() end
    if GameTooltip:GetOwner() == BY.window then GameTooltip:Hide() end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "OWNED_AUCTIONS_UPDATED", "AUCTION_CANCELED", "AUCTION_HOUSE_AUCTION_CREATED",
    "ITEM_KEY_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_CLOSED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, id)
    if event == "AUCTION_HOUSE_CLOSED" then
        auctions, cancelling, OW.message = {}, {}, nil
        return
    end
    if not (page and page:IsShown()) then return end
    if event == "OWNED_AUCTIONS_UPDATED" then
        Loaded()
    elseif event == "AUCTION_CANCELED" then
        -- (fired for a sale too)
        if id and cancelling[id] then
            cancelling[id] = nil
            OW.message = "|cff5fd35fCancelled|r"
        end
        OW.Query()
    elseif event == "AUCTION_HOUSE_AUCTION_CREATED" then
        OW.Query()
    end
    BY.Render()
end)

BY.AddPage(OW)
