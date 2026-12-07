-- The auction window's item screen (AuctionBuyClassic.lua's window): one
-- item's chart, prices and auctions, and buying it. Beside the Buy tab's
-- list (a preview of the pick; Cross goes into it), or in another page
-- (the Tasks tab: DT.Into, DT.Home).
-- Goods sold by the unit (commodities): a quantity and its cost, its
-- cheapest price steps; the rest its auctions one by one (left / right,
-- Shift + click: how many at the same price, one press each (the game
-- refuses a bid without one: ADDON_ACTION_BLOCKED); a row can
-- hold several). Cross held buys (a "Hold to Buy" bar; full, letting go buys); a
-- tap buys with "Buy with one press", a batch's next one, or under a
-- vendor's pay ("Under vendor pay: one press"); "Under vendor pay: all of
-- it" starts the amount at all listed under it. A commodity dearer than
-- its listings said is never bought. A buy goes only once the house is
-- ready for it (BuyReady; "Getting ready..." till then).
-- In "Below vendor price" Cross on the list's row buys its amount from
-- its cheapest (DT.QuickBuy), and nothing at or over a vendor's pay is
-- bought there.
-- Its prices are searched again while it is up (A.Watch, kept off a buy: A.buying).
-- DT.OpenResult(result, qty) / DT.Open(itemID, qty), DT.Close(), DT.Get()
-- (the item: D below, nil: none), DT.Press(name, fast, stay), DT.Release(name),
-- DT.Hints(onBuy), DT.Render(), DT.Update(now) (each frame: its timers and
-- hold bar).
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction
local AH = C_AuctionHouse
local BY = IF.AuctionBuy

local DT = {}
IF.AuctionDetail = DT

local BUY_TIMEOUT = 10                -- a buy the server hasn't answered by then: given up
local DROP_WINDOW = 1                -- a dropped message this soon after a bid: the bid's
local INTENT = 1.5                   -- the house kept for buying this long after a press on the screen
local FRESH = 10                     -- an item's lookup this recent (and the last sent) taken by its screen
local CLIENT_WAIT = 0.6              -- an item bought: the client's own refresh of it awaited this long, then searched
local Log = A.Log
-- None up when looked at (bought, cancelled or run out since the list's browse)
local GONE = "None up any more"

local Glyph, Panel, FocusStroke, ItemIcon, ItemRow = BY.Glyph, BY.Panel, BY.FocusStroke, BY.ItemIcon, BY.ItemRow
local FocusColor, Mouse, KeyString = BY.FocusColor, BY.Mouse, BY.KeyString
local win, buyPage, content = BY.window, BY.buyPage, BY.content

local function S()
    return A.Settings()
end

---------------------------------------------------------------------------
-- The screen: a box over the Buy tab's content (beside the list there)
---------------------------------------------------------------------------
local detail = Panel(buyPage, 0.97)
DT.frame = detail
detail:SetFrameLevel(win:GetFrameLevel() + 20)
detail:SetAllPoints(content)
detail:Hide()

-- Gone into (beside the list): the rows' focus ring round it, faint
local dGlow = FocusStroke(detail)

local dIcon = ItemIcon(detail, 40)
dIcon:SetPoint("TOPLEFT", 16, -14)
local dUpgrade = IF.Upgrades.Arrow(detail, "BOTTOMRIGHT", dIcon, "BOTTOMRIGHT", 2, -2)
local dName = detail:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
dName:SetPoint("TOPLEFT", dIcon, "TOPRIGHT", 10, -2)
dName:SetPoint("RIGHT", detail, "RIGHT", -16, 0)
dName:SetJustifyH("LEFT")
dName:SetWordWrap(false)
local dSub = K.ChatText(detail, 11, KC.help)
dSub:SetPoint("BOTTOMLEFT", dIcon, "BOTTOMRIGHT", 10, 2)

-- One column, as the Sell tab's: the chart across, the lowest and usual
-- prices under it; then the quantity (commodities) or the auctions one by
-- one (items); "Hold to Buy" with what it costs. Every part spans the screen, so
-- it fits any width (the Buy tab's main area, the Tasks tab's column).
local dChart = IF.AuctionChart.New(detail, "Pay")
dChart:SetPoint("TOPLEFT", 10, -66)
dChart:SetPoint("TOPRIGHT", -10, -66)
dChart:SetHeight(140)
local dInfo = K.ChatText(detail, 12, KC.cream2)
dInfo:SetPoint("TOPLEFT", dChart, "BOTTOMLEFT", 0, -8)
dInfo:SetPoint("TOPRIGHT", dChart, "BOTTOMRIGHT", 0, -8)
dInfo:SetJustifyH("CENTER")

-- The middle: the auctions (items), or the quantity and its cost (commodities)
local AUCTION_ROWS = 8                 -- made; as many shown as fit
local AUCTION_H = 44
-- (a short screen, beside the list: a shorter chart, more auctions)
local function ChartHeight()
    return detail:GetHeight() >= 520 and 140 or 80
end
local ROW_NAME_W = 430 - 28 - 50 - 110
-- (as the browse list's rows: each auction its own name, stats' badges)
local dRows = {}
for i = 1, AUCTION_ROWS do
    local r = ItemRow(detail, 100, AUCTION_H - 4, ROW_NAME_W)
    -- (a line's room above the rows for the "more above" mark)
    r:SetPoint("TOPLEFT", dInfo, "BOTTOMLEFT", 4, -22 - (i - 1) * AUCTION_H)
    r:SetPoint("RIGHT", detail, "RIGHT", -14, 0)
    dRows[i] = r
end
-- More auctions above / below those shown: the game's expand arrow turned
-- up / down, above the first row / under the last, how many beside it
local function MoreMark()
    local m = K.NewFrame("Frame", nil, detail)
    m:SetSize(60, 16)
    m:SetFrameLevel(detail:GetFrameLevel() + 10)
    m.arrow = m:CreateTexture(nil, "OVERLAY")
    m.arrow:SetSize(16, 16)
    m.arrow:SetPoint("LEFT")
    m.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    m.arrow:SetVertexColor(1, 0.82, 0)
    m.text = K.ChatText(m, 11, KC.dimGold)
    m.text:SetPoint("LEFT", m.arrow, "RIGHT", 2, 0)
    m:Hide()
    return m
end
local dMoreUp, dMoreDown = MoreMark(), MoreMark()
local HoldPrice, Buying
dMoreUp.arrow:SetRotation(math.pi / 2)
dMoreDown.arrow:SetRotation(-math.pi / 2)

-- A commodity's quantity: big, centred up and down between the prices
-- and the hold box; its steps in the legend
local dQtyMid = K.NewFrame("Frame", nil, detail)
dQtyMid:SetPoint("TOPLEFT", dInfo, "BOTTOMLEFT", 0, 0)
dQtyMid:SetPoint("RIGHT", detail, "RIGHT", -10, 0)
local dQtyGroup = K.NewFrame("Frame", nil, dQtyMid)
dQtyGroup:SetPoint("LEFT")
dQtyGroup:SetPoint("RIGHT")
dQtyGroup:SetHeight(30)
local dQty = K.Text(dQtyGroup, 30, KC.title)
dQty:SetPoint("TOP", 0, 0)
local dQtyLeft = K.Text(dQtyGroup, 30, KC.focus)
dQtyLeft:SetPoint("RIGHT", dQty, "LEFT", -14, 0)
dQtyLeft:SetText("‹")
local dQtyRight = K.Text(dQtyGroup, 30, KC.focus)
dQtyRight:SetPoint("LEFT", dQty, "RIGHT", 14, 0)
dQtyRight:SetText("›")
local dQtyLabel = K.ChatText(dQtyGroup, 16, KC.dimGold)
dQtyLabel:SetPoint("TOP", dQty, "BOTTOM", 0, -8)
-- (its cheapest price steps under it)
local dTiers = K.ChatText(dQtyGroup, 12, KC.cream2)
dTiers:SetPoint("TOP", dQtyLabel, "BOTTOM", 0, -8)
dTiers:SetPoint("LEFT", detail, "LEFT", 14, 0)
dTiers:SetPoint("RIGHT", detail, "RIGHT", -14, 0)
dTiers:SetJustifyH("CENTER")

local dHold = BY.HoldBox(detail)
dHold:SetPoint("BOTTOMLEFT", detail, "BOTTOMLEFT", 14, 12)
dHold:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -14, 12)
local dStatus = K.ChatText(detail, 12, KC.warn)
dStatus:SetPoint("BOTTOMLEFT", detail, "BOTTOMLEFT", 14, 52)
dStatus:SetPoint("BOTTOMRIGHT", detail, "BOTTOMRIGHT", -14, 52)
dStatus:SetJustifyH("CENTER")
dQtyMid:SetPoint("BOTTOM", dHold, "TOP", 0, 24)
dQtyGroup:SetPoint("CENTER")

-- With the mouse: the arrows clicked, the quantity typed, the auctions
-- looked up again with a button
local D, DetailPress
local dQtyEdit = BY.NumberBox(dQtyGroup, 80, function(n)
    if not D then return end
    local avail = 0
    for _, l in ipairs(D.listings or {}) do avail = avail + l.count - (l.own or 0) end
    D.qty = math.max(1, math.min(math.max(1, avail), n))
    D.state, D.quote, D.message = nil, nil, nil
    BY.Render()
end)
dQtyEdit:SetPoint("CENTER", dQty, "CENTER", 0, 0)
local dQtyLeftButton = BY.ArrowButton(dQtyGroup, dQtyLeft, function(fast) DetailPress("LEFT", fast) end)
local dQtyRightButton = BY.ArrowButton(dQtyGroup, dQtyRight, function(fast) DetailPress("RIGHT", fast) end)
local dRefresh = BY.Button(detail, "Refresh", function() DT.Search() end, 80)
dRefresh:SetPoint("TOPRIGHT", -12, -12)
dRefresh:Hide()

---------------------------------------------------------------------------
-- An item: D = { result, info, itemID, commodity, listings, row, qty,
-- count (alike to buy), batch ({ unit, under, total }), awaitClient (an
-- item bought: since when its client's refresh is awaited), ready, searching, state (nil, "quote": waiting
-- for the price, "confirm": priced, its popup up, "buying"), quote (unit,
-- total), held (the auctionID a hold began on), message, watch }
---------------------------------------------------------------------------
-- (D: declared with the screen's frames, above)

function DT.Get()
    return D
end

-- A buy under way or about to be: no background messages (A.Quiet)
A.buying = function()
    return D ~= nil and (D.holdStart ~= nil or D.state ~= nil or D.batch ~= nil or D.afterBrowse ~= nil
        or D.awaitClient ~= nil or GetTime() - (D.input or 0) < INTENT)
end

-- What qty of a commodity costs from the listings, cheapest first (nil: not that many)
local function Cost(qty)
    local left, total = qty, 0
    for _, l in ipairs(D.listings or {}) do
        local take = math.min(left, l.count - (l.own or 0))
        if take > 0 then
            total = total + take * l.unit
            left = left - take
        end
        if left <= 0 then break end
    end
    return left <= 0 and total or nil
end

local function Available()
    local n = 0
    for _, l in ipairs(D.listings or {}) do n = n + l.count - (l.own or 0) end
    return n
end

-- A commodity's cheapest price steps ("12 × 1c  ·  40 × 1g 2s", up to
-- TIERS): those its quantity buys bright, a bargain against now marked
local TIERS = 6
local function Tiers()
    local parts, left = {}, D.qty
    for _, l in ipairs(D.listings or {}) do
        local n = l.count - (l.own or 0)
        if n > 0 then
            if #parts == TIERS then break end
            local ref, against = A.BargainAgainst(D.itemID, l.unit)
            parts[#parts + 1] = (left > 0 and "|cffffffff" or "|cff9d917a") .. n .. " × " .. A.Money(l.unit) .. "|r"
                .. (against == "now" and (" |cff5fd35f" .. math.floor((l.unit / ref - 1) * 100 + 0.5) .. "% now|r") or "")
            left = left - n
        end
    end
    return table.concat(parts, "   ·   ")
end

local function Auctions()
    local list = {}
    for _, l in ipairs(D.listings or {}) do
        if l.own < l.count then list[#list + 1] = l end
    end
    return list
end

local PresetAll

-- The item's listings in (a search's, or its live refresh's)
local function Listings(itemID, listings)
    if not D or D.itemID ~= itemID then return end
    local before = D.listings[1] and D.listings[1].unit
    local picked = not D.commodity and Auctions()[D.row]
    D.searching = false
    D.listings = listings or {}
    Log("listings", itemID, #D.listings)
    -- (the Buy list's row as its listings say: no browse needed for it)
    BY.SyncRow(D.result.itemKey, listings)
    -- (the pick kept on its auction, wherever it is now; gone, not by our buy: said)
    if picked and listings and not (D.bought and D.bought.auctionID == picked.auctionID) then
        local found
        for i, a in ipairs(Auctions()) do
            if a.auctionID == picked.auctionID then found = i end
        end
        if found then
            D.row = found
        elseif not D.batch and D.state == nil then
            D.row, D.count = 1, 1
            D.message = "The picked auction is gone"
        end
    end
    if not listings then D.message = "No answer from the auction house" end
    if not D.commodity then BY.KeepVersions(D.result.itemKey, D.listings) end
    -- (a commodity's quantity kept while its price is asked or held: the buy confirms that one)
    if D.state == nil then D.qty = math.max(1, math.min(D.qty or 1, Available())) end
    D.row = math.max(1, math.min(D.row, #Auctions()))
    if not D.preset and not D.wantQty and #D.listings > 0 then
        D.preset = true
        PresetAll()
    end
    -- (one of ours shown: its row from what is listed now, the pick kept
    -- on it; gone once none is cheap enough)
    local lowest = D.listings[1] and D.listings[1].unit
    -- (none up any more, the list's row from a browse before: gone from it too)
    if listings and #listings == 0 then D.message = GONE end
    if BY.OursShown() and lowest ~= (before or D.result.minPrice) then return BY.RemakeOurs() end
    BY.Render()
end

function DT.Search()
    if not D then return end
    D.searching, D.state, D.message = true, nil, nil
    local itemID = D.itemID
    A.Search(itemID, D.commodity, nil, function(listings) Listings(itemID, listings) end,
        not D.commodity and D.result.itemKey or nil)
    BY.Render()
end

-- The item's screen up: its prices kept live (A.Watch, in the background:
-- never near a buy), not while the list is asked for or the window is away
local function Watch()
    local d = D
    d.watch = A.Watch({ itemID = d.itemID, commodity = d.commodity, itemKey = not d.commodity and d.result.itemKey or nil,
        fn = function(listings) Listings(d.itemID, listings) end,
        paused = function()
            return D ~= d or d.searching or BY.searching or BY.queryWaiting or BY.sweeping
                or BY.typing or not win:IsShown() or IF.AuctionConfirm.IsShown()
        end })
end

-- result: a browse result ({ itemKey }); qty: where a commodity's quantity starts
local function Open(result, qty)
    local info = result and AH.GetItemKeyInfo(result.itemKey)
    if not result or not info then return false end
    D = {
        result = result, info = info, itemID = result.itemKey.itemID, commodity = info.isCommodity,
        row = 1, qty = math.max(1, qty or 1), listings = {}, wantQty = qty,
    }
    -- (the house kept for its search and a buy: A.buying)
    D.input = GetTime()
    detail:Show()
    -- (looked up a moment ago, nothing sent since: its auctions taken, ready at once)
    local fresh = A.Fresh(D.itemID, D.commodity, not D.commodity and result.itemKey or nil, FRESH)
    Log("open", D.itemID, fresh and "fresh" or "")
    if fresh then Listings(D.itemID, fresh) else DT.Search() end
    Watch()
    return true
end

-- An item opened before its data came: { result, qty }, opened once they come
local pendingOpen

-- The screen closed (an item waiting for its data too); quiet: not drawn
-- (the window between two tabs)
function DT.Close(quiet)
    pendingOpen = nil
    BY.detailFocus = false
    if D and D.state == "quote" or D and D.state == "confirm" then
        if AH.CancelCommoditiesPurchase then AH.CancelCommoditiesPurchase() end
    end
    if D then A.StopWatch(D.watch) end
    D = nil
    detail:Hide()
    if not quiet then BY.Render() end
end

-- The auction picked (an item's; nil: a commodity's, or none)
function DT.Picked()
    return D and not D.commodity and Auctions()[D.row] or nil
end

-- A buy sent the server dropped (its queue full)
local BUSY = "The auction house is busy: hold again in a moment"
-- The hold full, the house not ready for the buy (BuyReady): nothing sent
local NOT_READY = "Getting ready: press again"

-- The client takes a bid only on an auction of its last search: one
-- sent since (the list, another item) and the bid goes nowhere, unsaid
local function SearchedElsewhere()
    local q = A.lastQuery
    return type(q) ~= "table" or q.commodity or not q.itemKey or q.itemID ~= D.itemID
end

-- The house takes the buy now (A.Takes), and an item's own search the
-- last one sent and answered
local function BuyReady()
    return A.Takes() and (D.commodity or not (D.searching or SearchedElsewhere()))
end

-- After a buy: the list's refresh first, the item looked up again once it
-- has come (the item's search the last one sent)
function DT.AfterBrowse(force)
    if not (D and D.afterBrowse) then return end
    -- (the client's own refresh after a buy comes before our query is
    -- sent: an item search sent now would be overtaken by it, never answered)
    if not force and not BY.browseSent then return end
    D.afterBrowse = nil
    local message = D.message
    DT.Search()
    D.message = message
end

-- The dearest unit of qty of a commodity bought from the listings,
-- cheapest first (nil: not that many)
local function Dearest(qty)
    local left = qty
    for _, l in ipairs(D.listings or {}) do
        local take = math.min(left, l.count - (l.own or 0))
        if take > 0 then
            left = left - take
            if left <= 0 then return l.unit end
        end
    end
end

-- What a vendor pays for one (nil: not known yet)
local function VendorPay()
    return select(11, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(D.itemID))
end

-- The pick bought at under what a vendor pays, each unit of it (a
-- commodity's dearest of its quantity too)
local function UnderVendor()
    local sell = VendorPay()
    local unit
    if D.commodity then
        unit = Dearest(D.qty)
    else
        local a = Auctions()[D.row]
        unit = a and a.unit
    end
    return sell ~= nil and unit ~= nil and A.UnderVendor(unit, sell, S().belowPct)
end

-- An item's listings alike (not a commodity's): the rows at the picked
-- one's price, or ("Under vendor pay: all of it", the pick under it)
-- every one under a vendor's pay (of: a batch's { unit, under } instead
-- of the pick), the picked one first. A row holds count of the item at
-- its price, one bought a press (the server takes one bid a press, a
-- hardware event, and one message at a time); D.count of them in all
local function Alike(of)
    local auctions, rows = Auctions(), {}
    local pick = of or auctions[D.row]
    if not pick then return rows end
    local sell, pct = VendorPay(), S().belowPct
    local under
    if of then
        under = of.under and sell ~= nil
    else
        under = S().buyVendorAll and sell ~= nil and A.UnderVendor(pick.unit, sell, pct)
    end
    if not of then rows[1] = D.row end
    for i, a in ipairs(auctions) do
        if i ~= rows[1] and (under and A.UnderVendor(a.unit, sell, pct) or not under and a.unit == pick.unit) then
            rows[#rows + 1] = i
        end
    end
    return rows
end

-- How many the rows alike hold (not ours): the most D.count can be
local function Amount()
    local auctions, n = Auctions(), 0
    for _, i in ipairs(Alike()) do n = n + auctions[i].count - (auctions[i].own or 0) end
    return n
end

-- "Under vendor pay: all of it": the amount set to all listed under a
-- vendor's pay that the money buys (a commodity's units; an item's, from
-- its cheapest)
function PresetAll()
    local sell, pct = VendorPay(), S().belowPct
    if not (S().buyVendorAll and sell) then return end
    local money = GetMoney()
    if D.commodity then
        local qty = 0
        for _, l in ipairs(D.listings) do
            local up = l.count - (l.own or 0)
            if not A.UnderVendor(l.unit, sell, pct) then break end
            local n = math.min(up, math.floor(money / l.unit))
            qty, money = qty + n, money - n * l.unit
            if n < up then break end
        end
        if qty > 0 then D.qty = qty end
        return
    end
    local auctions = Auctions()
    if not (auctions[1] and A.UnderVendor(auctions[1].unit, sell, pct)) then return end
    D.row, D.batch = 1, nil
    local n = 0
    for _, i in ipairs(Alike()) do
        local a = auctions[i]
        local price = a.total or a.unit * a.count
        local take = math.min(a.count - (a.own or 0), math.floor(money / price))
        n, money = n + take, money - take * price
        if take < a.count - (a.own or 0) then break end
    end
    D.count = math.max(1, n)
end

-- The batch's rows: index -> true (those its D.count reach into)
local function BatchRows()
    local marked = {}
    if D.commodity then return marked end
    local auctions, left = Auctions(), D.count or 1
    for _, i in ipairs(Alike()) do
        if left <= 0 then break end
        marked[i] = true
        left = left - (auctions[i].count - (auctions[i].own or 0))
    end
    return marked
end

-- "Below vendor price" shown (its item's screen beside it)
local function BelowVendorShown()
    local ours = detail:GetParent() == buyPage and BY.OursShown()
    return ours and ours.list == A.BelowVendor or false
end
DT.BelowVendorShown = BelowVendorShown

-- A tap buys, no hold: why, as the screen says it (nil: a hold); a
-- batch's next ones (its first was held), the setting "Buy with one
-- press", or "Under vendor pay: one press" there (each unit of it)
local function TapBuys()
    if not D then return nil end
    if D.batch then return "One press: the batch's next" end
    if S().buyTap then return "One press: \"Buy with one press\" is on" end
    if S().buyVendorTap and UnderVendor() then return "One press: under a vendor's pay" end
end

-- A commodity's price asked of the server (a hardware event's: a press
-- or its release); dearer than D.plan, it isn't bought
local function AskPrice()
    D.state, D.quote = "quote", nil
    AH.StartCommoditiesPurchase(D.itemID, D.qty, math.ceil(D.plan / D.qty))
    Log("buy: price asked", D.itemID, D.qty, D.plan)
end

-- A commodity's price asked and not bought: let go
local function DropQuote()
    if D and (D.state == "quote" or D.state == "confirm") then
        if AH.CancelCommoditiesPurchase then AH.CancelCommoditiesPurchase() end
        D.state, D.quote, D.buyOnQuote = nil, nil, nil
    end
end

-- The quote bought; the house not taking it: once it does (DT.Update;
-- no hardware event needed)
local function ConfirmQuote()
    if not A.Takes() then
        D.buyOnQuote = true
        return
    end
    D.state, D.message, D.buyingAt, D.buyOnQuote = "buying", "Buying...", GetTime(), nil
    AH.ConfirmCommoditiesPurchase(D.itemID, D.qty)
    Log("buy: confirmed", D.itemID, D.qty)
    BY.HoldDone()
end

-- The hold full (or a tap): the buy sent if the house takes it now (true:
-- done with, sent or said why not; false: not ready, nothing sent)
local function Buy()
    if D.commodity then
        if D.state == "confirm" and D.quote then
            ConfirmQuote()
        elseif D.state == "quote" then
            D.buyOnQuote, D.message = true, "Buying..."
        elseif A.Takes() then
            AskPrice()
            D.buyOnQuote, D.message = true, "Buying..."
        else
            return false
        end
    else
        local auction = Auctions()[D.row]
        -- (only the auction the hold began on, at its price: a refresh
        -- landing mid-hold can move the pick)
        if not (auction and auction.auctionID == D.held) then
            D.message = "The picked auction is gone: not bought"
        elseif not BuyReady() then
            return false
        else
            local price = auction.total or auction.unit * auction.count
            D.state, D.message, D.buyingAt = "buying", "Buying...", GetTime()
            D.bought = auction
            if (D.count or 1) > 1 and not D.batch then
                D.batch = { unit = auction.unit, under = S().buyVendorAll and UnderVendor(), total = D.count }
            end
            AH.PlaceBid(auction.auctionID, price)
            Log("buy: bid", auction.auctionID, price)
            BY.HoldDone()
        end
    end
    D.holdStart = nil
    return true
end

-- Cross pressed: the hold starts (a commodity's price asked of the server
-- now if the house takes it, else on the release; an item's own search
-- sent if another was sent since); a tap bought at once if the house
-- takes it, else on the release; short of money or of that many: said,
-- no hold
local function BuyStart()
    if not D or D.state == "buying" or IF.InCombat() then return end
    D.input, D.quick = GetTime(), nil
    -- (nothing listed yet; a commodity's listings from before its last buy: their cost unknown)
    if D.searching and (D.commodity or #D.listings == 0) then
        Log("buy: press", D.itemID, "not in yet")
        D.message = "Getting ready..."
        return BY.Render()
    end
    -- (a batch going on: its next one, at the batch's price, else it ends)
    if D.batch then
        local at = Alike(D.batch)[1]
        if not at then
            D.batch, D.count = nil, 1
            D.message = "No more at that price"
            return BY.Render()
        end
        D.row = at
    end
    -- (in "Below vendor price" nothing short of the vendor return set)
    if BelowVendorShown() and not UnderVendor() then
        D.message = "Not worth it at a vendor: not bought here"
        return BY.Render()
    end
    if D.commodity then
        local total = Cost(D.qty)
        if not total then
            D.message = "Not that many for sale"
            return BY.Render()
        end
        if total > GetMoney() then
            D.message = "Not enough money"
            return BY.Render()
        end
        if D.state ~= "confirm" then
            D.plan, D.buyOnQuote = total, nil
            if A.Takes() then AskPrice() end
        end
    else
        local auction = Auctions()[D.row]
        if not auction then return end
        local price = auction.total or auction.unit * auction.count
        if price > GetMoney() then
            D.message = "Not enough money"
            return BY.Render()
        end
        if SearchedElsewhere() and not D.searching then DT.Search() end
        D.held = auction.auctionID
    end
    D.holdStart, D.message, D.tap = GetTime(), nil, TapBuys()
    Log("buy: press", D.itemID, D.tap and "tap" or "hold", BuyReady() and "ready" or "not ready")
    if D.tap then Buy() end
    BY.Render()
end

-- Cross let go (a hardware event): full (or a tap not bought on its
-- press), bought (a commodity: at the server's price, once it comes);
-- short of full, nothing
function DT.Release(name)
    if name ~= "A" or not (D and D.holdStart) then return end
    if D.quick then
        D.quick, D.holdStart = nil, nil
        if D.searching or #D.listings == 0 then
            D.message = NOT_READY
            Log("buy: not ready", D.itemID, "quick")
            return BY.Render()
        end
        return DT.QuickBuy(D.result, true)
    end
    local full = BY.HoldProgress(D.holdStart) >= 1 or D.tap
    if not full or IF.InCombat() then
        D.holdStart = nil
        DropQuote()
        return BY.Render()
    end
    if not Buy() then
        D.holdStart = nil
        DropQuote()
        D.message = NOT_READY
        Log("buy: not ready", D.itemID, A.Free() and "free" or "busy", D.searching and "searching" or "",
            not D.commodity and SearchedElsewhere() and "elsewhere" or "")
    end
    BY.Render()
end

-- In "Below vendor price", Cross on a row (a click with the mouse): its
-- amount (left / right, or all of it under a vendor's pay: "Under vendor
-- pay: all of it") bought from its cheapest, no screen to go into; its
-- screen not in yet: opened, the press held, its release buying once it
-- is in (with the mouse: clicked again). click: the mouse's, let go already
function DT.QuickBuy(result, click)
    if not (D and KeyString(D.result.itemKey) == KeyString(result.itemKey)) then
        if D then DT.Close() end
        Open(result)
        if not D then return BY.Render() end
    end
    -- (its auctions not in yet, opened now or its search under way: the
    -- pad's press held, its release buying once they are, DT.Release; the
    -- mouse's let go already)
    if D.searching and #D.listings == 0 then
        Log("buy: press", D.itemID, "held till in")
        if click then
            D.message = "Loading... press again"
        else
            D.holdStart, D.quick = GetTime(), true
        end
        return BY.Render()
    end
    if not D.batch then
        D.row = 1
        PresetAll()
    end
    if #D.listings == 0 and not D.searching then
        Log("buy: press", D.itemID, "none up")
        D.message = GONE
        return BY.Render()
    end
    if not UnderVendor() then
        Log("buy: press", D.itemID, "not under vendor", #D.listings, "listed")
        D.message = "No longer worth it at a vendor"
        return BY.Render()
    end
    BuyStart()
    if click and D and D.holdStart then DT.Release("A") end
end

-- paid, planned: a commodity's server price and the listings' (the chat
-- says when they differ)
local function Bought(what, paid, planned)
    PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
    local line = "bought " .. what
    if paid and planned and paid ~= planned then
        line = line .. " for " .. A.Money(paid) .. " (planned " .. A.Money(planned) .. ", "
            .. A.Money(math.abs(planned - paid)) .. (paid < planned and " less)" or " more)")
    end
    IF.Print(line .. ".")
    if D then
        -- (a commodity looked up again after the list's refresh, DT.AfterBrowse;
        -- an item from the client's own refresh of it, else searched, DT.Update)
        D.state, D.searching = nil, true
        if D.commodity then D.afterBrowse = GetTime() else D.awaitClient = GetTime() end
        D.message = "|cff5fd35fBought " .. what .. "|r"
        -- (an item bought: one fewer in its row now, the row gone with its
        -- last; the next of a batch picked from the rest while they are
        -- looked up again)
        if not D.commodity and D.bought then
            for i, l in ipairs(D.listings) do
                if l.auctionID == D.bought.auctionID then
                    if l.count > 1 then
                        l.count = l.count - 1
                    else
                        table.remove(D.listings, i)
                    end
                    break
                end
            end
            D.row = math.max(1, math.min(D.row, #Auctions()))
        end
        -- (a batch: one fewer to go, the next a press away)
        if D.batch then
            D.count = D.count - 1
            if D.count < 1 then
                D.batch, D.count = nil, 1
            else
                D.message = "|cff5fd35fBought " .. what .. ":|r " .. D.count .. " more, " .. Glyph("A") .. " buys the next"
            end
        end
    end
end

---------------------------------------------------------------------------
-- The mouse: the wheel over the screen (a commodity's quantity, else the
-- auction), an auction clicked or hovered (its tooltip), the hold box held
---------------------------------------------------------------------------
local screens = { detail }
for _, r in ipairs(dRows) do screens[#screens + 1] = r end
BY.Wheel(screens, function(dir)
    if not D then return end
    if D.commodity then
        DetailPress(dir < 0 and "RIGHT" or "LEFT", IsShiftKeyDown())
    else
        DetailPress(dir < 0 and "UP" or "DOWN")
    end
end)

for _, r in ipairs(dRows) do
    r:SetScript("OnClick", function(self)
        if not (D and self.index) or D.state == "buying" then return end
        if detail:GetParent() == buyPage then BY.detailFocus = true end
        DropQuote()
        -- (Shift + click on one alike: the batch reaches down to it, all of
        -- it, as the pad's left / right)
        if IsShiftKeyDown() and not D.commodity then
            local auctions, n = Auctions(), 0
            for _, i in ipairs(Alike()) do
                n = n + auctions[i].count - (auctions[i].own or 0)
                if i == self.index then
                    D.count, D.state, D.message = n, nil, nil
                    return BY.Render()
                end
            end
        end
        D.row, D.state, D.message, D.count, D.batch = self.index, nil, nil, 1, nil
        BY.Render()
    end)
    BY.Hover(r, function(self)
        local a = D and not D.commodity and self.index and Auctions()[self.index]
        if not (a and a.link) then return false end
        GameTooltip:SetHyperlink(a.link)
    end)
end

-- (held down on: as Cross held on the item's screen; the filters closed)
dHold.onDown = function()
    BY.CloseFilters()
    if detail:GetParent() == buyPage then BY.detailFocus = true end
    BY.MouseDown("A")
end
dHold.onUp = function() BY.MouseUp("A") end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

-- What it costs, for the hold box: the picked auction; a commodity's
-- quantity (the server's price once asked, else from the listings)
function HoldPrice()
    if not D then return nil end
    if D.commodity then
        local total = D.quote and D.quote.total or Cost(D.qty)
        return total and A.Money(total) or "not that many"
    end
    local a = Auctions()[D.row]
    if not a then return nil end
    local price = A.Money(a.total or a.unit * a.count)
    -- (all under a vendor's pay: their prices differ, the cheapest shown)
    local from = S().buyVendorAll and UnderVendor() and "from " or ""
    return (D.count or 1) > 1 and (D.count .. " × " .. from .. price) or price
end

-- A batch under way, for the hold box: the one bought now
function Buying()
    local b = D.batch
    if not b then return "Buying..." end
    return "Buying " .. (b.total - D.count + 1) .. " of " .. b.total .. "..."
end

-- The item's screen has the pad: gone into (beside the list), or in
-- another page (the Tasks tab)
local function DetailActive()
    return BY.detailFocus or detail:GetParent() ~= buyPage
end

local function RenderDetail()
    if not D then return end
    dChart:SetHeight(ChartHeight())
    -- (gone into on the Buy tab: the faint focus frame)
    dGlow:SetShown(BY.detailFocus and detail:GetParent() == buyPage)
    dGlow:SetVertexColor(FocusColor())
    dGlow:SetAlpha(0.5)
    local info = D.info
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
    dIcon:SetTexture(info.iconFileID or 134400)
    dIcon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
    dName:SetText(info.itemName)
    dUpgrade:SetShown(BY.GroupUpgrade(D.result.itemKey) and true or false)
    dName:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
    local available = Available()
    local bids = D.listings.bidOnly or 0
    dSub:SetText(D.searching and "Searching..." or (available .. " for sale"
        .. (bids > 0 and ("  |cff9d917a(" .. bids .. " with bids only)|r") or "")))
    local lowest = D.listings[1] and D.listings[1].unit
    local pay
    if D.commodity then
        local total = Cost(D.qty)
        pay = total and total / D.qty
    else
        local a = Auctions()[D.row]
        pay = a and a.unit
    end
    dChart:Draw({ itemID = D.itemID, lowestNow = lowest, price = pay, searching = D.searching })
    local usual = A.MarketPrice(D.itemID)
    local parts = {}
    if lowest then
        parts[#parts + 1] = "Lowest " .. A.Money(lowest)
        local plain = {}
        for i, l in ipairs(D.listings) do plain[i] = { l.unit, l.count } end
        local now, _, _, few = A.Market(plain)
        if few then
            parts[#parts + 1] = "few listed"
        elseif now ~= lowest then
            parts[#parts + 1] = "now " .. A.Money(now)
        end
    end
    if usual then parts[#parts + 1] = "usually " .. A.Money(usual) end
    -- (what a vendor sells one for, where one does: RecipeData.lua's buy, with the Professions data)
    local buy = IF.RecipeData.buy and IF.RecipeData.buy[D.itemID]
    if buy and IF.GameData.SoldByVendor(D.itemID) then parts[#parts + 1] = "a vendor sells it for " .. A.Money(buy) end
    local elsewhere = A.ElsewhereText(D.itemID)
    dInfo:SetText(table.concat(parts, "   ·   ") .. (elsewhere and ("|n" .. elsewhere) or ""))

    local fr, fg, fb = FocusColor()
    if D.commodity then
        for _, r in ipairs(dRows) do r:Hide() end
        dQtyMid:Show()
        dMoreUp:Hide()
        dMoreDown:Hide()
        dQty:SetText(D.qty .. "|cff9d917a/" .. available .. "|r")
        local fr, fg, fb = FocusColor()
        dQtyLeft:SetTextColor(fr, fg, fb)
        dQtyRight:SetTextColor(fr, fg, fb)
        dQtyLabel:SetText("")
        dTiers:SetText(Tiers())
        -- (with the mouse: typed, its arrows clicked)
        local mouse = Mouse()
        dQty:SetAlpha(mouse and 0 or 1)
        dQtyEdit:SetShown(mouse)
        if mouse then
            if not dQtyEdit:HasFocus() then dQtyEdit:SetText(D.qty) end
            dQtyLabel:SetText("of " .. available .. "  |cff9d917a(Shift: by 10)|r")
        end
        dQtyLeftButton:SetShown(mouse)
        dQtyRightButton:SetShown(mouse)
    else
        dQtyMid:Hide()
        dQtyEdit:Hide()
        local auctions = Auctions()
        D.row = math.max(1, math.min(D.row, math.max(1, #auctions)))
        local batch = BatchRows()
        -- (as many rows as fit between the prices and the hold box)
        -- (from under the prices' line, its "more above" line kept, down to
        -- the hold box, a message's line kept only when there is one, and
        -- the "more below" line)
        local bottom = 12 + 34 + 6 + (((D.message and D.message ~= "") or TapBuys() or Amount() > 1)
            and 16 or 0) + 16
        local infoBottom, detailBottom = dInfo:GetBottom(), detail:GetBottom()
        local room
        if infoBottom and detailBottom then
            room = infoBottom - 22 - detailBottom - bottom
        else
            room = detail:GetHeight() - (66 + ChartHeight() + 30) - bottom - 22
        end
        -- (the last row needs no gap under it)
        local fit = math.max(1, math.min(AUCTION_ROWS, math.floor((room + 4) / AUCTION_H)))
        local top = math.max(1, D.row - fit + 1)
        -- (more above / below: marked above the first row / under the last)
        local shownN = math.min(fit, #auctions - top + 1)
        dMoreUp:SetShown(top > 1)
        if top > 1 then
            dMoreUp:ClearAllPoints()
            dMoreUp:SetPoint("BOTTOM", dRows[1], "TOP", 0, 1)
            dMoreUp.text:SetText(top - 1 .. " more")
        end
        local below = #auctions - (top + shownN - 1)
        dMoreDown:SetShown(below > 0 and shownN > 0)
        if below > 0 and shownN > 0 then
            dMoreDown:ClearAllPoints()
            dMoreDown:SetPoint("TOP", dRows[shownN], "BOTTOM", 0, -2)
            dMoreDown.text:SetText(below .. " more")
        end
        for i, r in ipairs(dRows) do
            local a = i <= fit and auctions[top + i - 1]
            r:SetShown(a and true or false)
            r.index = a and top + i - 1 or nil
            if a then
                local on = top + i - 1 == D.row
                local upgrade = S().buyUpgrades ~= "off" and a.link and IF.Upgrades.IsUpgrade(a.link, nil, nil, true)
                    and true or false
                local gain, needLevel
                if upgrade then gain, needLevel = IF.Upgrades.Gain(a.link, nil, nil, true) end
                local gainText, gainColor
                if gain then gainText, gainColor = BY.GainBadge(upgrade, gain, needLevel) end
                local parts = {}
                if a.count > 1 then parts[#parts + 1] = a.count .. " ×  " .. A.Money(a.unit) .. " each" end
                local req = BY.ReqLevel(a.link or D.itemID)
                if req then parts[#parts + 1] = req end
                r:Fill({
                    icon = info.iconFileID, quality = info.quality,
                    -- (its own name: a random suffix's "of the Owl")
                    name = a.link and a.link:match("%[(.-)%]") or info.itemName,
                    line = table.concat(parts, "  ·  "), price = A.Money(a.total or a.unit * a.count),
                    upgrade = upgrade,
                    gain = gainText and { gainText, gainColor },
                })
                -- (beside the list, not gone into: no pick shown; with the
                -- mouse it's clicked, always shown; the batch's others dimmed)
                local inBatch = batch[top + i - 1]
                r.focus:SetShown((on or inBatch) and (DetailActive() or Mouse()) or false)
                r.focus:SetVertexColor(fr, fg, fb, on and 1 or 0.45)
            end
        end
    end
    -- (no message: an item's amount when more than one can be bought, and
    -- the house not ready for a buy under way, else why a tap buys)
    local parts = {}
    local amount = not D.commodity and Amount()
    if amount and amount > 1 then
        parts[1] = "|cffffffffAmount " .. (D.count or 1) .. "/" .. amount .. "|r"
            .. (Mouse() and " (Shift + click one)" or " (left / right)")
    end
    parts[#parts + 1] = D.waiting and "Getting ready..." or TapBuys()
    dStatus:SetText(D.message or ("|cff9d917a" .. table.concat(parts, "   ·   ") .. "|r"))
    dRefresh:SetShown(Mouse())
    local buying = D.state == "buying"
    dRefresh:SetText(buying and "Loading..." or "Refresh")
    dRefresh:SetEnabled(not buying)
    if buying then
        dHold:SetBusy(Buying())
    elseif D.waiting and not D.holdStart then
        dHold:SetBusy("Getting ready...")
    else
        dHold:SetHold(BY.HoldProgress(D.holdStart), "A", "Buy", HoldPrice(), TapBuys())
    end
end

-- The item's screen's buttons (no Circle: its page says what that does)
function DT.Hints(onBuy)
    if not D then return "" end
    -- (a commodity's quantity steps: 1, 5, 20; on the Buy tab the
    -- shoulders change the categories)
    local move = D.commodity
        and (Glyph("DPAD_LR") .. " 1   " .. Glyph("DPAD_UD") .. " 5   "
            .. (onBuy and "" or (Glyph("LT") .. " " .. Glyph("RT") .. " 20   ")))
        or (Glyph("DPAD_UD") .. " Auction   "
            .. (Amount() > 1 and (Glyph("DPAD_LR") .. " Amount " .. (D.count or 1) .. "/" .. Amount() .. "   ") or ""))
    local buying = D.state == "buying"
    return Glyph("A") .. (buying and " Buying...   " or TapBuys() and " Buy   " or " Hold to Buy   ") .. move
        .. Glyph("X") .. (buying and " Loading...   " or " Refresh   ")
end

---------------------------------------------------------------------------
-- Opening, closing; in another page (the Tasks tab): moved into a frame
-- there and back
---------------------------------------------------------------------------
DT.OpenResult = Open

function DT.Into(parent, left, top, right, bottom)
    detail:SetParent(parent)
    detail:ClearAllPoints()
    detail:SetPoint("TOPLEFT", parent, "TOPLEFT", left, top)
    detail:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", right, bottom)
    detail:SetFrameLevel(parent:GetFrameLevel() + 20)
end

function DT.Home()
    detail:SetParent(buyPage)
    detail:ClearAllPoints()
    detail:SetAllPoints(content)
    detail:SetFrameLevel(win:GetFrameLevel() + 20)
end

-- An item by its ID (qty: where a commodity's quantity starts), once its
-- data have come if not yet
function DT.Open(itemID, qty)
    if D then DT.Close() end
    local result = { itemKey = AH.MakeItemKey(itemID) }
    pendingOpen = nil
    if not Open(result, qty) then pendingOpen = { result = result, qty = qty } end
end

function DT.ItemID()
    return (D and D.itemID) or (pendingOpen and pendingOpen.result.itemKey.itemID)
end

function DT.Render()
    if D then RenderDetail() end
end

-- Each frame of the window's: a commodity's price held only a while, the
-- list's refresh after a buy not come, a buy never answered; the hold
-- bar. Its hold's progress (nil: none, false: buying)
function DT.Update(now)
    if not D then return nil end
    if D.state == "confirm" and not D.holdStart and AH.GetQuoteDurationRemaining
        and AH.GetQuoteDurationRemaining() == 0 then
        D.state, D.quote, D.message = nil, nil, D.buyOnQuote and "The price ran out: hold again" or nil
        D.buyOnQuote = nil
        BY.Render()
    end
    if D.state == "confirm" and D.buyOnQuote and A.Takes() then ConfirmQuote() end
    if D.afterBrowse and now - D.afterBrowse > 5 then DT.AfterBrowse(true) end
    local ready = BuyReady()
    if ready ~= D.ready then
        D.ready = ready
        if ready then Log("ready", D.itemID) end
    end
    if D.awaitClient and now - D.awaitClient > CLIENT_WAIT then
        D.awaitClient = nil
        Log("buy: no client refresh", D.itemID)
        local message = D.message
        DT.Search()
        D.message = message
    end
    -- (a hold or a batch's next waiting for the house: shown as it changes)
    local waiting = (D.holdStart ~= nil or D.batch ~= nil) and D.state ~= "buying" and not BuyReady()
    if waiting ~= (D.waiting or false) then
        D.waiting = waiting
        RenderDetail()
    end
    if D.state == "buying" and now - (D.buyingAt or now) > BUY_TIMEOUT then
        D.state = nil
        DT.Search()
        D.message = "No answer from the auction house: check your bags and try again"
    end
    if D.state == "buying" then
        dHold:SetBusy(Buying())
        return false
    end
    if not D.holdStart then return nil end
    local progress = BY.HoldProgress(D.holdStart)
    dHold:SetHold(progress, "A", "Buy", HoldPrice(), D.tap)
    return progress
end

-- The item's screen's presses (true: taken). stay: Circle not taken (a
-- page showing it all along: the Tasks tab)
function DetailPress(name, fast, stay)
    if not D then return false end
    D.input = GetTime()
    if name == "B" then
        if stay then return false end
        DT.Close()
        return true
    end
    if name == "A" then
        BuyStart()
        return true
    end
    -- (anything else pressed while holding: the hold dropped)
    if D.holdStart then
        D.holdStart = nil
        DropQuote()
    end
    if name == "X" then
        DT.Search()
        return true
    end
    if D.state == "buying" or D.state == "quote" then return true end
    if D.commodity and (name == "LEFT" or name == "RIGHT") then
        D.qty = math.max(1, math.min(math.max(1, Available()), D.qty + (name == "RIGHT" and 1 or -1) * (fast and 10 or 1)))
        D.state, D.quote, D.message = nil, nil, nil
    elseif D.commodity and (name == "UP" or name == "DOWN" or name == "LB" or name == "RB"
        or name == "LT" or name == "RT") then
        -- Up / down and L1 / R1: by 5, L2 / R2: by 20 (held: again), on
        -- their round numbers: 1 -> 5 -> 10..., 7 -> 10 up, 5 down; never
        -- under 1 (on the Buy tab the shoulders change the categories)
        local step = (name == "LT" or name == "RT") and 20 or 5
        local qty
        if name == "UP" or name == "RB" or name == "RT" then
            qty = (math.floor(D.qty / step) + 1) * step
        else
            qty = (math.ceil(D.qty / step) - 1) * step
        end
        D.qty = math.max(1, math.min(math.max(1, Available()), qty))
        D.state, D.quote, D.message = nil, nil, nil
    elseif not D.commodity and (name == "UP" or name == "DOWN") then
        D.row = D.row + (name == "UP" and -1 or 1)
        D.state, D.message, D.count, D.batch = nil, nil, 1, nil
    elseif not D.commodity and (name == "LEFT" or name == "RIGHT") then
        -- (how many alike to buy)
        D.count = math.max(1, math.min(Amount(), (D.count or 1) + (name == "RIGHT" and 1 or -1) * (fast and 5 or 1)))
        D.state, D.message = nil, nil
    else
        return false
    end
    BY.Render()
    return true
end
DT.Press = DetailPress

---------------------------------------------------------------------------
-- The server's answers: a commodity's price, a buy done or failed; an
-- item's data come (one opened before them)
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, event in ipairs({ "ITEM_KEY_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
    "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED",
    "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, ...)
    if not BY.IsShown() then return end
    if event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
        if pendingOpen and pendingOpen.result.itemKey.itemID == ... then
            local p = pendingOpen
            pendingOpen = nil
            Open(p.result, p.qty)
            BY.Render()
        end
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if D and (D.message == BUSY or D.message == NOT_READY) then
            D.message = nil
            BY.Render()
        end
    elseif event == "COMMODITY_PRICE_UPDATED" then
        if D and D.state == "quote" then
            local unit, total = ...
            if D.plan and total > D.plan then
                -- (dearer than planned: not bought; the listings looked up again, a new hold buys at them)
                local text = "The price went up by " .. A.Money(total - D.plan)
                IF.Print("not bought: " .. D.qty .. " × " .. (D.info.itemName or "item") .. " now cost "
                    .. A.Money(total) .. ", planned " .. A.Money(D.plan) .. ".")
                if AH.CancelCommoditiesPurchase then AH.CancelCommoditiesPurchase() end
                D.state, D.quote, D.holdStart, D.buyOnQuote = nil, nil, nil, nil
                DT.Search()
                D.message = "|cffff7a5c" .. text .. ": hold again to buy at the new price|r"
                return BY.Render()
            end
            D.state, D.quote, D.message = "confirm", { unit = unit, total = total }, nil
            if D.buyOnQuote then ConfirmQuote() end
            BY.Render()
        end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED" then
        if D then
            D.state, D.quote = nil, nil
            DT.Search()
            D.message = "Couldn't buy: the price changed or they're gone"
        end
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        if D then Bought(D.qty .. " × " .. (D.info.itemName or "item"), D.quote and D.quote.total, D.plan) end
        BY.Query(true)
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        local auctionID = ...
        if auctionID then A.MarkBought(auctionID) end
        if D and D.state == "buying" then Bought(D.info.itemName or "item") end
        -- (its row kept in step by its listings instead, Listings)
        if not (D and D.awaitClient) then BY.Query(true) end
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        -- (the server's queue full: what was sent never goes; said, hold again.
        -- The event doesn't say which message: a bid counts as dropped only
        -- right after it went, a later drop is another's, the bid's answer awaited)
        local justBid = D and D.state == "buying" and GetTime() - (D.buyingAt or 0) < DROP_WINDOW
        if D and (justBid or D.state == "quote") then
            Log("buy: dropped", D.itemID, D.state)
            D.state, D.quote, D.holdStart, D.buyOnQuote, D.message = nil, nil, nil, nil, BUSY
            BY.Render()
        end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        -- (the client's own refresh after a buy: read, no search sent;
        -- the bid's search stays the last one sent)
        local key = ...
        if D and D.awaitClient and key and key.itemID == D.itemID then
            local itemID = D.itemID
            if A.Reread(key, function(listings) Listings(itemID, listings) end) then
                Log("buy: client refresh", itemID)
                D.awaitClient = nil
            end
        end
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        if D and D.state == "buying" then
            D.state, D.message = nil, "Couldn't buy it"
            BY.Render()
        end
    end
end)
