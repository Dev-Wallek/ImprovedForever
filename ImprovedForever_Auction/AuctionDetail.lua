-- The auction window's item screen (AuctionBuyClassic.lua's window): one
-- item's chart, prices and auctions, and buying it. Beside the Buy tab's
-- list (a preview of the pick; Cross goes into it), or in another page
-- (the Tasks and Watchlist tabs: DT.Into, DT.Home).
-- Goods sold by the unit (commodities): their cheapest price steps and a
-- button an amount, each with what it costs in all: all at the lowest
-- price ("Under vendor pay: all of it": all under that), 1, 5, 10, 20, an
-- amount of one's own. The rest its auctions one by one, those at the
-- picked one's price bought in a row, one press each (the game refuses a
-- bid without one: ADDON_ACTION_BLOCKED); a row can hold several.
-- R2 held + Cross buys (Cross alone never), with the mouse a click. A
-- price that went up in the half second before the press, or a commodity
-- dearer at the server than its listings said, is asked about first
-- (IF.AuctionConfirm), never bought unasked. A buy goes only once the
-- house is ready for it (BuyReady); a press that comes too early is kept
-- ("Buying...") and goes on a release, for a second at most. R2 asks a
-- commodity's price ahead (D.ahead).
-- A deal (the Buy tab's Bargains and Below vendor price, the watchlist) is
-- an item without its screen (D.deal): a press on its row buys the
-- cheapest up to a price (DT.BuyDeal), never a unit over it, and nothing is
-- asked: dearer at the server than listed, it isn't bought.
-- Its prices are searched again while it is up (A.Watch, kept off a buy and
-- for a second after an answer with a new offer: A.buying).
-- DT.OpenResult(result, qty) / DT.Open(itemID, qty), DT.Close(), DT.Get()
-- (the item: D below, nil: none), DT.Press(name, fast, stay), DT.Release(name),
-- DT.OpenDeal(result, deal), DT.BuyDeal(result, deal), DT.Busy(), DT.Said(),
-- DT.Hints(), DT.Render(), DT.Update(now) (each frame: its timers).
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
local INTENT = 1.5                   -- the background kept off this long after a press on the screen
local OFFER_HOLD = 1                 -- the live refresh waits this long after an answer with a new offer
local PRESS_LASTS = 1                -- a press let go too early is kept this long
local JUMP = 0.5                     -- a price that rose this soon before a press is asked about
local FRESH = 10                     -- an item's lookup this recent (and the last sent) taken by its screen
local DEAL_HOLD = 1                  -- a deal's row looked up: the house kept free for its press this long
local SAID_LASTS = 6                 -- what a deal's buy had to say, shown this long after its row
local CLIENT_WAIT = 0.6              -- an item bought: the client's own refresh of it awaited this long, then searched
-- None up when looked at (bought, cancelled or run out since the list's browse)
local GONE = "None up any more"

local Glyph, Panel, FocusStroke, ItemIcon, ItemRow = BY.Glyph, BY.Panel, BY.FocusStroke, BY.ItemIcon, BY.ItemRow
local FocusColor, Mouse = BY.FocusColor, BY.Mouse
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

-- One column, as the Sell tab's: the chart across, the lowest
-- price under it; then the price steps and the amounts' buttons
-- (commodities), or the auctions one by one and "Buy" with what it costs
-- (items). Every part spans the screen, so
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
dMoreUp.arrow:SetRotation(math.pi / 2)
dMoreDown.arrow:SetRotation(-math.pi / 2)

-- A commodity's cheapest price steps as bars, under the prices
local dOffers = IF.AuctionChart.Offers(detail)
dOffers:SetPoint("TOPLEFT", dInfo, "BOTTOMLEFT", 4, -10)
dOffers:SetPoint("TOPRIGHT", dInfo, "BOTTOMRIGHT", -4, -10)

local D, DetailPress

-- An item's: the press and what it costs, along the bottom
local MARGIN, GAP = 14, 6
local dHold = BY.ActBox(detail)
dHold:SetPoint("BOTTOMLEFT", MARGIN, 12)
dHold:SetPoint("BOTTOMRIGHT", -MARGIN, 12)

-- A commodity's: a button an amount, in rows up from the bottom: all at
-- the lowest price, the steps, one's own (set left of its button)
local STEPS = { 1, 5, 10, 20 }
local BUY_H = 38
local dBuy = K.NewFrame("Frame", nil, detail)
dBuy:SetPoint("BOTTOMLEFT", MARGIN, 12)
dBuy:SetPoint("BOTTOMRIGHT", -MARGIN, 12)
dBuy:SetHeight(3 * BUY_H + 2 * GAP)
local MouseBuy, StepOwn, SetPick
local dBuys = {}
local function BuyButton(pick)
    local b = BY.ChoiceButton(dBuy, BUY_H)
    b.focus = FocusStroke(b)
    b:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then MouseBuy(pick) end
    end)
    b:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" then BY.MouseUp() end
    end)
    dBuys[pick] = b
    return b
end
BuyButton("all"):SetPoint("TOPLEFT")
dBuys.all:SetPoint("TOPRIGHT")
for i, n in ipairs(STEPS) do
    BuyButton(n):SetPoint("TOPLEFT", i == 1 and dBuys.all or dBuys[STEPS[i - 1]], i == 1 and "BOTTOMLEFT" or "TOPRIGHT",
        i == 1 and 0 or GAP, i == 1 and -GAP or 0)
end
BuyButton("own"):SetPoint("BOTTOMRIGHT")

-- One's own amount: its arrows clicked, or typed
local dOwn = K.NewFrame("Frame", nil, dBuy)
dOwn:SetPoint("BOTTOMLEFT")
dOwn:SetPoint("TOPRIGHT", dBuys.own, "TOPLEFT", -GAP, 0)
local dQty = K.Text(dOwn, 20, KC.title)
dQty:SetPoint("CENTER")
local dQtyLeft = K.Text(dOwn, 24, KC.focus)
dQtyLeft:SetPoint("LEFT", 12, 0)
dQtyLeft:SetText("‹")
local dQtyRight = K.Text(dOwn, 24, KC.focus)
dQtyRight:SetPoint("RIGHT", -12, 0)
dQtyRight:SetText("›")
local dQtyEdit = BY.NumberBox(dOwn, 70, function(n)
    if D and not D.state and n ~= D.own then
        SetPick("own", n)
        BY.Render()
    end
end)
dQtyEdit:SetPoint("CENTER")
-- (its button's price follows what is typed)
dQtyEdit:HookScript("OnTextChanged", function(self, typed)
    local n = typed and tonumber(self:GetText())
    if n and D and not D.state then
        SetPick("own", n)
        BY.Render()
    end
end)
local dQtyLeftButton = BY.ArrowButton(dOwn, dQtyLeft, function(fast) StepOwn(-1, fast) BY.Render() end)
local dQtyRightButton = BY.ArrowButton(dOwn, dQtyRight, function(fast) StepOwn(1, fast) BY.Render() end)

local dStatus = K.ChatText(detail, 12, KC.warn)
dStatus:SetJustifyH("CENTER")
-- (with the mouse: a line of buttons over the item)
local TOOLS_H = 28
local returns                        -- in another page: closing it shows that page's list (DT.Into)
local dList = BY.Button(detail, "Return to list", function()
    if returns then return DT.Close() end
    BY.detailFocus = false
    BY.Render()
end, 120)
dList:SetPoint("TOPLEFT", 12, -10)
local dWatch = BY.Button(detail, "Watch", function() DT.Press("X", nil, true) end, 90)
dWatch:SetPoint("TOPRIGHT", -12, -10)

---------------------------------------------------------------------------
-- An item: D = { result, info, itemID, commodity, listings, row, pick (a
-- commodity's button: "all", a step or "own"), own (one's own amount), qty
-- (what the pick buys), batch (an item's being bought in a row: { unit,
-- under }), awaitClient (an
-- item bought: since when its client's refresh is awaited), ready, searching, state (nil, "quote": waiting
-- for the price, "confirm": priced, "ask": a price jump asked about, "buying"), quote (unit,
-- total), held, heldPrice (the auction a press agreed to, at its price),
-- heldRest (that auction, if it is what a buy left of its row),
-- holdStart (a press waiting), letGo (Cross let go while it waits), offerAt
-- (when an answer last showed a new offer), was (what was shown before the
-- last answer: { at, listings, price }), ahead (a commodity's price asked
-- ahead: { qty, total (nil till it comes), at }), asking (our popup is up),
-- answeredAt (its last listings), deal (no screen: { limit() the dearest
-- unit price, most() units at most (nil: all), none (said when none is
-- that cheap) }), message, watch }
---------------------------------------------------------------------------
-- (D: declared with the screen's frames, above)

function DT.Get()
    return D
end

-- A buy under way or about to be: no background messages (A.Quiet)
A.buying = function(live)
    return D ~= nil and (D.holdStart ~= nil or D.state ~= nil
        or D.deal ~= nil and not live and (BY.armed or GetTime() - (D.answeredAt or 0) < DEAL_HOLD)
        or D.awaitClient ~= nil or not live and GetTime() - (D.input or 0) < INTENT
        or D.offerAt ~= nil and GetTime() - D.offerAt < OFFER_HOLD)
end

-- A press done with or dropped
local function EndPress()
    D.holdStart, D.letGo = nil, nil
end

-- Our price question taken down (it calls no callback)
local function HideAsk()
    if D and D.asking then
        D.asking = nil
        IF.AuctionConfirm.Hide()
    end
end

-- What qty of a commodity costs from the listings (from: another's), cheapest first (nil: not that many)
local function Cost(qty, from)
    local left, total = qty, 0
    for _, l in ipairs(from or D.listings or {}) do
        local take = math.min(left, l.count - (l.own or 0))
        if take > 0 then
            total = total + take * l.unit
            left = left - take
        end
        if left <= 0 then break end
    end
    return left <= 0 and total or nil
end
DT.Cost = Cost

-- The item's listings; a row of one version of gear (BY.RowKey): that one's alone
local function Listed()
    local version = D.result.version
    if not version then return D.listings or {} end
    local list = { bidOnly = D.listings.bidOnly }
    for _, l in ipairs(D.listings) do
        if l.version == version then list[#list + 1] = l end
    end
    return list
end

local function Available(from)
    local n = 0
    for _, l in ipairs(from or Listed()) do n = n + l.count - (l.own or 0) end
    return n
end

local function Auctions()
    local list = {}
    for _, l in ipairs(Listed()) do
        if l.own < l.count then list[#list + 1] = l end
    end
    return list
end

-- What a deal's press buys (A.Cheap): units, cost, how many are that cheap
local function DealUnits()
    local limit = D.deal.limit()
    if not limit then return 0, 0, 0 end
    local list = {}
    for i, a in ipairs(Auctions()) do list[i] = { a.unit, a.count - a.own } end
    local most = 1
    if D.commodity then most = D.deal.most() end
    return A.Cheap(list, limit, most, GetMoney())
end

local SetQty, Alike

-- What is shown now kept, for a price jump just before a press (D.was):
-- kept while changes come within JUMP of each other, its time that of the
-- last one. changed: the listings are about to; price: the picked auction's
local function KeepWas(changed, price)
    local now = GetTime()
    if D.was and now - D.was.at < JUMP then
        if changed then D.was.at = now end
        return
    end
    local rows = {}
    for i, l in ipairs(D.listings) do rows[i] = { unit = l.unit, count = l.count, own = l.own } end
    D.was = { at = now, listings = rows, price = price }
end

-- The item's listings in (a search's, or its live refresh's)
local function Listings(itemID, listings)
    if not D or D.itemID ~= itemID then return end
    local before = D.listings[1] and D.listings[1].unit
    local picked = not D.commodity and not D.deal and Auctions()[D.row]
    local changed = false
    if listings then
        -- (a new offer or a lower lowest price: the live refresh waits a moment, A.buying)
        local old = {}
        for _, l in ipairs(D.listings) do old[l.auctionID] = true end
        local lowest = listings[1] and listings[1].unit
        local new = lowest ~= nil and before ~= nil and lowest < before
        for _, l in ipairs(listings) do
            if l.own < l.count and not old[l.auctionID] then new = true end
        end
        if new then D.offerAt = GetTime() end
        changed = #listings ~= #D.listings
        for i, l in ipairs(listings) do
            local o = D.listings[i]
            if not changed and not (o and o.unit == l.unit and o.count == l.count and o.own == l.own) then changed = true end
        end
        KeepWas(changed, picked and (picked.total or picked.unit * picked.count))
    end
    D.searching = false
    D.answeredAt = GetTime()
    D.listings = listings or {}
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
            D.row = 1
            D.message = "The picked auction is gone"
        end
    end
    if not listings then D.message = "No answer from the auction house" end
    if not D.commodity then BY.KeepVersions(D.result.itemKey, D.listings) end
    -- (a commodity's quantity kept while its price is asked or held: the buy confirms that one)
    if D.state == nil and not D.holdStart then SetQty() end
    -- (bought in a row: the next at that price; one cheaper come up since ends it, picked itself)
    local first = Auctions()[1]
    if D.batch and D.state == nil and before and first and first.unit < before then D.batch, D.row = nil, 1 end
    D.row = D.batch and Alike(D.batch)[1] or math.max(1, math.min(D.row, #Auctions()))
    -- (one of ours shown: its row from what is listed now, the pick kept
    -- on it; gone once none is cheap enough)
    local lowest = D.listings[1] and D.listings[1].unit
    -- (none up any more, the list's row from a browse before: gone from it too)
    if listings and #listings == 0 then D.message = GONE end
    if BY.OursShown() and (changed or lowest ~= (before or D.result.minPrice)) then return BY.RemakeOurs() end
    BY.Render()
end

function DT.Search()
    if not D then return end
    -- (a price asked and unanswered stays asked: its answer must not pass for the next one's)
    if D.state == "quote" then D.ahead, D.buyOnQuote = { qty = D.qty, at = GetTime() }, nil end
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
            if d.deal then
                -- (the background's turn first, after the hold: the house's browse, the watchlist's round)
                local first = (BY.backAt or 0) <= d.answeredAt and DEAL_HOLD + 1 or 0
                return D ~= d or d.searching or BY.sweeping and not BY.sweepMore or BY.typing
                    or not win:IsShown() or GetTime() - d.answeredAt < first
            end
            -- (the item in front has the house: the list's own waits don't hold it)
            return D ~= d or d.searching or (not A.focused() and (BY.searching or BY.queryWaiting or BY.sweeping))
                or BY.typing or not win:IsShown() or IF.AuctionConfirm.IsShown()
        end })
end

-- result: a browse result ({ itemKey }); qty: where a commodity's quantity
-- starts; deal: no screen (D.deal)
local function Open(result, qty, deal)
    local info = result and AH.GetItemKeyInfo(result.itemKey)
    if not result or not info then return false end
    D = {
        result = result, info = info, itemID = result.itemKey.itemID, commodity = info.isCommodity,
        row = 1, pick = qty and "own" or "all", own = qty or 1, qty = 1, listings = {}, deal = deal,
        answeredAt = 0,
    }
    if not deal then
        -- (the house kept for its search and a buy: A.buying)
        D.input = GetTime()
        detail:Show()
    end
    -- (looked up a moment ago, nothing sent since: its auctions taken, ready at once)
    local fresh = A.Fresh(D.itemID, D.commodity, not D.commodity and result.itemKey or nil, FRESH)
    if not fresh and deal and D.commodity then
        -- (goods by the unit need no search just before: the server names their price)
        local kept = A.Listed(D.itemID)
        fresh = kept and GetTime() - kept.at < FRESH and kept or nil
    end
    if fresh then Listings(D.itemID, fresh) else DT.Search() end
    Watch()
    return true
end

-- An item opened before its data came: { result, qty }, opened once they come
local pendingOpen

-- A deal's buy under way: one at a time, its item kept till it is through
function DT.Busy()
    return D ~= nil and (D.state ~= nil or D.holdStart ~= nil)
end

-- What a deal has to say, a moment longer than its row is in front
local said, saidAt
function DT.Said()
    if D and D.deal and D.message then return D.message end
    if said and GetTime() - saidAt < SAID_LASTS then return said end
end

-- Something to say to a deal list's press
function DT.Say(text)
    said, saidAt = text, GetTime()
    if D and D.deal then D.message = nil end
end

-- The amount a deal's press buys changed
function DT.AmountChanged()
    if D and D.deal and not DT.Busy() then SetQty() end
end

-- The screen closed (an item waiting for its data too); quiet: not drawn
-- (the window between two tabs)
function DT.Close(quiet)
    if D and D.deal and D.message then said, saidAt = D.message, GetTime() end
    pendingOpen = nil
    BY.detailFocus = false
    if D and (D.state == "quote" or D.state == "confirm" or D.ahead) then
        if AH.CancelCommoditiesPurchase then AH.CancelCommoditiesPurchase() end
    end
    HideAsk()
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
local BUSY = "The auction house is busy: press again in a moment"
-- Let go, the house still not ready for the buy (BuyReady): nothing sent
local NOT_READY = "Getting ready: press again"
local NOT_READY_CLICK = "Getting ready: click again"
local function NotReady()
    return Mouse() and NOT_READY_CLICK or NOT_READY
end

-- The client takes a bid only on an auction of its last search: one
-- sent since (the list, another item) and the bid goes nowhere, unsaid
local function SearchedElsewhere()
    local q = A.lastQuery
    return type(q) ~= "table" or q.commodity or not q.itemKey or q.itemID ~= D.itemID
end

-- An item a deal: its auctions looked up, no screen (its data not in yet:
-- nothing open)
function DT.OpenDeal(result, deal)
    if D then DT.Close(true) end
    Open(result, nil, deal)
end

-- The house takes the buy now (A.Takes), and an item's own search the
-- last one sent and answered (a bid sent before its answer is lost)
local function BuyReady()
    return A.Takes() and (D.commodity
        or not (D.searching or SearchedElsewhere()) and A.lastQuery.answeredAt ~= nil)
end

-- What a vendor pays for one (nil: not known yet)
local function VendorPay()
    return select(11, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(D.itemID))
end

-- The picked auction's price under what a vendor pays
local function UnderVendor()
    local sell, a = VendorPay(), Auctions()[D.row]
    return sell ~= nil and a ~= nil and A.UnderVendor(a.unit, sell, S().belowPct)
end

-- An item's listings alike (not a commodity's): the rows at the picked
-- one's price, or ("Under vendor pay: all of it", the pick under it)
-- every one under a vendor's pay (of: a batch's { unit, under } instead
-- of the pick), the picked one first. A row holds count of the item at
-- its price, one bought a press (the server takes one bid a press, a
-- hardware event, and one message at a time)
function Alike(of)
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

-- How many the rows alike hold (not ours)
local function Amount(of)
    local auctions, n = Auctions(), 0
    for _, i in ipairs(Alike(of)) do n = n + auctions[i].count - (auctions[i].own or 0) end
    return n
end

-- A commodity's "all": what is up at its lowest price, or ("Under vendor
-- pay: all of it") under a vendor's pay, as many as the money buys (none:
-- all the same, what they cost said); how many there are in all, under
local function AllQty()
    local sell, pct = VendorPay(), S().belowPct
    local money, affordable, total, lowest, under = GetMoney(), 0, 0, nil, nil
    for _, l in ipairs(D.listings) do
        local up = l.count - (l.own or 0)
        if up > 0 then
            if not lowest then
                lowest = l.unit
                under = S().buyVendorAll and sell ~= nil and A.UnderVendor(lowest, sell, pct)
            end
            if not (l.unit == lowest or under and A.UnderVendor(l.unit, sell, pct)) then break end
            local n = math.min(up, math.floor(money / l.unit))
            affordable, total, money = affordable + n, total + up, money - n * l.unit
        end
    end
    return affordable > 0 and affordable or total, total, under
end

-- How many a button buys (one's own: no more than are up)
local function QtyOf(pick)
    if pick == "all" then return math.max(1, (AllQty())) end
    if pick == "own" then return math.max(1, math.min(D.own, Available())) end
    return pick
end

function SetQty()
    if D.deal then
        D.qty = (DealUnits())
    elseif D.commodity then D.qty = QtyOf(D.pick) end
end

-- Another button picked (own: one's own amount, set too); not while a buy
-- is under way: it is of the amount pressed
function SetPick(pick, own)
    if D.state or D.holdStart then return end
    D.pick, D.own, D.message = pick, math.max(1, own or D.own), nil
    SetQty()
end

-- One more or fewer than picked, as one's own amount (fast: by 10, on
-- its round numbers)
function StepOwn(dir, fast)
    if not D or D.state then return end
    local qty = D.qty + dir
    if fast then qty = dir > 0 and (math.floor(D.qty / 10) + 1) * 10 or (math.ceil(D.qty / 10) - 1) * 10 end
    SetPick("own", math.min(qty, math.max(1, Available())))
end

-- A commodity's price asked of the server (a hardware event's: a press
-- or its release); dearer than D.plan, it isn't bought
local function AskPrice()
    D.state, D.quote, D.buyingAt = "quote", nil, GetTime()
    AH.StartCommoditiesPurchase(D.itemID, D.qty, math.ceil(D.plan / D.qty))
end

local function QuoteRanOut()
    return AH.GetQuoteDurationRemaining ~= nil and AH.GetQuoteDurationRemaining() == 0
end

-- A commodity's price asked ahead, on R2's press or a step of the amount
-- while R2 is held (a hardware event): nothing is bought by its answer.
-- Never two requests unanswered: an answer carries neither item nor amount.
local function AskAhead()
    local a = D.ahead
    if not (D.commodity and D.state == nil and not D.holdStart and #D.listings > 0 and A.Takes()) then return end
    if a and (a.total == nil or a.qty == D.qty and not QuoteRanOut()) then return end
    local total = D.qty > 0 and Cost(D.qty)
    if not total or total > GetMoney() then return end
    D.ahead = { qty = D.qty, at = GetTime() }
    AH.StartCommoditiesPurchase(D.itemID, D.qty, math.ceil(total / D.qty))
end

-- The price went up: asked before it is paid. before / now: what the same
-- units cost, total: what is bought; yes / no run if D is still this item
local function AskJump(before, now, total, yes, no)
    local d = D
    d.asking = true
    IF.AuctionConfirm.Show({
        title = "The price went up", over = BY.window,
        icon = d.info.iconFileID, count = d.commodity and d.qty or 1, name = d.info.itemName or "item",
        quality = d.info.quality,
        lines = { { "Before", A.Money(before) }, { "Now", A.Money(now) } },
        total = { "Total", A.Money(total) },
        accept = "Buy", cancel = "Don't buy",
        onAccept = function() if D == d then d.asking = nil yes() end end,
        onCancel = function() if D == d then d.asking = nil no() end end,
    })
end

-- A price asked ahead and not answered: forgotten, and cancelled, so no
-- late answer passes for the next request's
local function DropAhead()
    D.ahead = nil
    if AH.CancelCommoditiesPurchase then AH.CancelCommoditiesPurchase() end
end

-- A commodity's price asked and not bought: let go
local function DropQuote()
    if D and (D.state == "quote" or D.state == "confirm") then
        if AH.CancelCommoditiesPurchase then AH.CancelCommoditiesPurchase() end
        D.state, D.quote, D.buyOnQuote = nil, nil, nil
    end
end

-- A press that waits dropped: another button, another click
function DT.DropPress()
    if not (D and D.holdStart) then return end
    EndPress()
    DropQuote()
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
end

-- The buy sent if the house takes it now (true:
-- done with, sent or said why not; false: not ready, nothing sent)
local function Buy()
    if D.commodity then
        local a = D.ahead
        if D.state == "confirm" and D.quote then
            ConfirmQuote()
        elseif D.state == "quote" then
            D.buyOnQuote, D.message = true, "Buying..."
        elseif a and a.total == nil and a.qty ~= D.qty then
            return false
        elseif a and a.total == nil then
            -- (the price asked ahead for this amount is this buy's: its answer buys)
            D.state, D.quote, D.buyOnQuote, D.message, D.buyingAt = "quote", nil, true, "Buying...", a.at
        elseif a and a.total and a.qty == D.qty and not QuoteRanOut() and a.total <= D.plan then
            D.state, D.quote = "confirm", { unit = math.ceil(a.total / D.qty), total = a.total }
            ConfirmQuote()
        elseif A.Takes() then
            AskPrice()
            D.buyOnQuote, D.message = true, "Buying..."
        else
            return false
        end
        D.ahead = nil
    else
        -- (only the auction pressed on, at the price agreed: a refresh landing
        -- before the release can move the pick or the price)
        local auction
        for i, a in ipairs(Auctions()) do
            if a.auctionID == D.held and (a.total or a.unit * a.count) == D.heldPrice then
                auction, D.row = a, i
                break
            end
        end
        -- (the rest of a row just bought from can come back under another ID)
        if not auction and D.heldRest then
            for i, a in ipairs(Auctions()) do
                if a.link == D.heldRest.link and (a.total or a.unit * a.count) == D.heldPrice then
                    auction, D.row = a, i
                    break
                end
            end
        end
        if not auction then
            D.message = "The picked auction is gone: not bought"
        elseif not BuyReady() then
            return false
        else
            local price = auction.total or auction.unit * auction.count
            D.state, D.message, D.buyingAt = "buying", "Buying...", GetTime()
            D.bought = auction
            D.batch = D.batch or not D.deal and { unit = auction.unit, under = S().buyVendorAll and UnderVendor() } or nil
            AH.PlaceBid(auction.auctionID, price)
        end
    end
    EndPress()
    return true
end

-- A press that couldn't buy yet kept: it goes on the next release (with
-- the mouse there is none: another click)
local function KeepPress()
    if Mouse() then
        D.message = NOT_READY_CLICK
    else
        D.holdStart, D.letGo = GetTime(), nil
    end
end

-- Whether the price rose in the JUMP before this press, for what it buys:
-- what the same units cost before and now (nil: it didn't)
local function Jumped()
    local w = D.was
    if not w or GetTime() - w.at >= JUMP then return end
    if D.commodity then
        local n = math.min(D.qty, Available(w.listings))
        local before, now = n > 0 and Cost(n, w.listings), n > 0 and Cost(n)
        if before and now and before < now then return before, now end
    else
        local a = Auctions()[D.row]
        local price = a and (a.total or a.unit * a.count)
        if price and w.price and w.price < price then return w.price, price end
    end
end

-- The press that buys: bought at once if the house takes it, else on the
-- release (D.holdStart till then; an item's own search sent if another
-- was sent since); short of money or of that many: said, not bought
local function BuyStart()
    if not D or D.state == "buying" or D.state == "ask" or IF.InCombat() then return end
    -- (a press still waiting ends here, whatever becomes of this one: no
    -- release buys what it asked for; its amount is the one on the screen)
    local waited = D.holdStart ~= nil
    EndPress()
    D.input, D.quick = GetTime(), nil
    -- (nothing shown yet)
    if D.searching and #D.listings == 0 then
        D.message = "Loading... press again"
        return BY.Render()
    end
    -- (bought in a row: the next one at that price; none left: said, so a
    -- press too many never buys a dearer one)
    if D.batch then
        local at = Alike(D.batch)[1]
        if not at then
            D.batch = nil
            D.message = "No more at that price"
            return BY.Render()
        end
        D.row = at
    end
    -- (what its button shows: "all" follows the money)
    if not D.state and not waited then SetQty() end
    if D.deal and D.qty == 0 then
        local _, _, up = DealUnits()
        D.message = #Auctions() == 0 and GONE or up > 0 and "Not enough money" or D.deal.none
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
        -- (a price already asked keeps the plan it was asked with)
        if D.state == nil then D.plan = total end
    else
        local auction = Auctions()[D.row]
        if not auction then return end
        local price = auction.total or auction.unit * auction.count
        if price > GetMoney() then
            D.message = "Not enough money"
            return BY.Render()
        end
        if SearchedElsewhere() and not D.searching then DT.Search() end
        D.held, D.heldPrice = auction.auctionID, price
        D.heldRest = D.awaitClient and D.bought and D.bought.auctionID == auction.auctionID and auction or nil
    end
    -- (the price rose just before this press: asked, what was shown now kept for the answer)
    local before, now = nil, nil
    if D.state == nil and not D.deal then before, now = Jumped() end
    if before then
        local qty, plan, held, heldPrice = D.qty, D.plan, D.held, D.heldPrice
        D.state, D.message = "ask", nil
        AskJump(before, now, D.commodity and plan or heldPrice, function()
            D.state, D.was, D.qty, D.plan, D.held, D.heldPrice = nil, nil, qty, plan, held, heldPrice
            if not Buy() then KeepPress() end
            BY.Render()
        end, function()
            D.state, D.was = nil, nil
            BY.Render()
        end)
        return BY.Render()
    end
    D.holdStart, D.letGo, D.message = GetTime(), nil, nil
    Buy()
    BY.Render()
end

-- Cross or R2 let go (a hardware event too): what the press couldn't buy
-- yet, bought if the house takes it now. Cross let go first is kept while
-- R2 is held, for PRESS_LASTS from the press, R2's release the event
function DT.Release(name)
    if (name ~= "A" and name ~= "RT") or not (D and D.holdStart) then return end
    if D.quick then
        if name ~= "A" then return end
        D.quick = nil
        EndPress()
        if D.searching and #D.listings == 0 then
            D.message = NotReady()
            return BY.Render()
        end
        BuyStart()
        if not (D and D.holdStart) then return end
    end
    if IF.InCombat() then
        EndPress()
        DropQuote()
        return BY.Render()
    end
    if D.letGo and GetTime() - D.holdStart > PRESS_LASTS then
        EndPress()
        DropQuote()
        D.message = NotReady()
        return BY.Render()
    end
    if not Buy() then
        -- (the other button still to come: kept)
        if name == "A" and BY.armed then
            D.letGo = true
        elseif name == "RT" and not D.letGo then
            -- (Cross still down)
        else
            EndPress()
            DropQuote()
            D.message = NotReady()
        end
    end
    BY.Render()
end

-- A press on a deal's row (R2 + Cross, the mouse down): bought up to its
-- limit; its auctions not in yet: the press held, its release buying once
-- they are. released: the event is a held press let go, no release follows:
-- what the house doesn't take yet is kept for R2's (PRESS_LASTS), with the
-- mouse dropped
function DT.BuyDeal(result, deal, released)
    if IF.AuctionConfirm.IsShown() then return end
    if not (D and D.deal and BY.RowKey(D.result) == BY.RowKey(result)) then
        if D and D.deal and DT.Busy() then
            D.message = "Still buying " .. (D.info.itemName or "the one before")
            return BY.Render()
        end
        DT.OpenDeal(result, deal)
        if not D then return BY.Render() end
    end
    if D.searching and #D.listings == 0 then
        if released then D.message = NotReady() else D.holdStart, D.quick = GetTime(), true end
        return BY.Render()
    end
    if not DT.Busy() then D.row = 1 end
    BuyStart()
    if not (released and D and D.holdStart) then return end
    if Mouse() then
        EndPress()
        D.message = NotReady()
        BY.Render()
    else
        D.letGo = true
    end
end

-- n units bought out of the listings: an auction's, else the cheapest not our own
local function TakeOff(n, auctionID)
    for i = 1, #D.listings do
        local l = D.listings[i]
        local take = (not auctionID or l.auctionID == auctionID) and math.min(n, l.count - (l.own or 0)) or 0
        l.count, n = l.count - take, n - take
    end
    for i = #D.listings, 1, -1 do
        if D.listings[i].count <= 0 then table.remove(D.listings, i) end
    end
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
        -- (what was bought out of the listings at once, the next one ready
        -- for a press. A commodity's next price can be higher: KeepWas asks
        -- a press right after; its live refresh waits, the line the next
        -- buy's. An item's auctions come with the client's own refresh of
        -- it, else by a search, DT.Update)
        D.state, D.message = nil, "|cff5fd35fBought " .. what .. "|r"
        if D.commodity then
            KeepWas(true)
            TakeOff(D.qty)
            D.offerAt = GetTime()
            SetQty()
        else
            D.searching, D.awaitClient = true, GetTime()
        end
        if not D.commodity and D.bought then
            TakeOff(1, D.bought.auctionID)
            local left
            if D.deal then
                SetQty()
                D.row, left = 1, select(3, DealUnits())
            else
                left = Amount(D.batch)
                D.row = Alike(D.batch)[1] or math.max(1, math.min(D.row, #Auctions()))
            end
            if left > 0 then D.message = D.message .. " · " .. left .. " more" end
        end
        -- (the list in step without a search: ours made again, else its row)
        A.Left(D.itemID, D.listings)
        if BY.OursShown() then BY.RemakeOurs() else BY.SyncRow(D.result.itemKey, D.listings) end
        BY.Render()
    end
end

---------------------------------------------------------------------------
-- The mouse: the wheel over the screen (a commodity's own amount, else
-- the auction), an auction clicked or hovered (its tooltip), a press
---------------------------------------------------------------------------
local screens = { detail }
for _, r in ipairs(dRows) do screens[#screens + 1] = r end
BY.Wheel(screens, function(dir)
    if not D then return end
    if D.commodity then
        StepOwn(dir < 0 and 1 or -1, IsShiftKeyDown())
        BY.Render()
    else
        DetailPress(dir < 0 and "UP" or "DOWN")
    end
end)

for _, r in ipairs(dRows) do
    r:SetScript("OnClick", function(self)
        if not (D and self.index) or D.state == "buying" then return end
        if detail:GetParent() == buyPage then BY.detailFocus = true end
        DropQuote()
        D.row, D.state, D.message, D.batch, D.was = self.index, nil, nil, nil, nil
        BY.Render()
    end)
    BY.Hover(r, function(self)
        local a = D and not D.commodity and self.index and Auctions()[self.index]
        if not (a and a.link) then return false end
        GameTooltip:SetHyperlink(a.link)
    end)
end

-- A click that buys, on its press (let go: BY.MouseUp, what the house
-- didn't take yet); pick: a commodity's button
function MouseBuy(pick)
    if not D or IF.AuctionConfirm.IsShown() then return end
    -- (an amount being typed: taken)
    dQtyEdit:ClearFocus()
    if D.state then return end
    -- (a press waiting from the pad: this click is another)
    DT.DropPress()
    if detail:GetParent() == buyPage then BY.detailFocus = true end
    if pick then SetPick(pick) end
    BuyStart()
end
dHold.onDown = function() MouseBuy() end
dHold.onUp = BY.MouseUp

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

-- An item's press: which of those alike, what it costs
local function ShowBuy()
    local a = Auctions()[D.row]
    local keys = BY.ActKeys()
    if D.state == "buying" then
        dHold:SetBusy("Buying...")
    elseif D.waiting then
        dHold:SetBusy("Buying...")
    elseif D.batch and #Alike(D.batch) == 0 then
        dHold:Set("No more at that price")
    elseif not a then
        dHold:Set(keys .. "Buy")
    else
        local n = Amount(D.batch)
        dHold:Set(keys .. (n > 1 and "Buy 1 of " .. n or "Buy"), A.Money(a.total or a.unit * a.count),
            BY.armed and not Mouse())
    end
end

-- The item's screen has the pad: gone into (beside the list), or in
-- another page (the Tasks tab)
local function DetailActive()
    return BY.detailFocus or detail:GetParent() ~= buyPage
end
-- The item in front has the house (A.Quiet); not in our deal lists, where
-- the search for more goes on beside it
A.focused = function()
    return D ~= nil and not D.deal and DetailActive()
end

-- A commodity's buttons: each amount, what it costs in all; the pad's
-- pick lit
local function ShowAmounts()
    local width = detail:GetWidth() - 2 * MARGIN
    for _, n in ipairs(STEPS) do dBuys[n]:SetWidth((width - (#STEPS - 1) * GAP) / #STEPS) end
    dBuys.own:SetWidth((width - GAP) / 2)
    local mouse, money = Mouse(), GetMoney()
    local qty, total, under = AllQty()
    local texts = {
        all = (total == 0 and "All" or qty == total and "All " .. total or qty .. " of " .. total)
            .. (under and " under a vendor's pay" or " at the lowest price"),
        own = "Buy " .. QtyOf("own"),
    }
    for pick, b in pairs(dBuys) do
        local cost = #D.listings > 0 and Cost(QtyOf(pick))
        b:Set(texts[pick] or tostring(pick), cost and A.Money(cost) or D.searching and "..." or "not that many",
            not cost or cost > money or D.searching and D.state == nil)
        local on = pick == D.pick and not mouse
        b.focus:Light(on and DetailActive())
        b:SetOn(on and BY.armed or D.state ~= nil and pick == D.pick)
    end
    local r, g, b = FocusColor()
    dQtyLeft:SetTextColor(r, g, b)
    dQtyRight:SetTextColor(r, g, b)
    -- (with the mouse: typed, its arrows clicked)
    dQty:SetText(QtyOf("own"))
    dQty:SetShown(not mouse)
    dQtyEdit:SetShown(mouse)
    if mouse and not dQtyEdit:HasFocus() then dQtyEdit:SetText(QtyOf("own")) end
    dQtyLeftButton:SetShown(mouse)
    dQtyRightButton:SetShown(mouse)
end

-- The age badge at the front of the info: alone when only it changed
-- (ten times a second while live)
local function ShowBadge()
    D.badge = A.WatchBadge(D.watch, D.itemID)
    dInfo:SetText(A.BadgeLine(D.badge, D.infoLine) .. D.infoRest)
end

local function RenderDetail()
    if not D then return end
    if D.deal then return end
    local top = Mouse() and TOOLS_H or 0
    dList:SetShown(top > 0 and (returns or BY.detailFocus and detail:GetParent() == buyPage) or false)
    dWatch:SetShown(top > 0)
    dWatch:SetText(IF.AuctionWatchlist.Has(D.itemID) and "Unwatch" or "Watch")
    dIcon:SetPoint("TOPLEFT", 16, -14 - top)
    dChart:SetPoint("TOPLEFT", 10, -66 - top)
    dChart:SetPoint("TOPRIGHT", -10, -66 - top)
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
    local lowest = Listed()[1] and Listed()[1].unit
    local pay
    if D.commodity then
        local total = Cost(D.qty)
        pay = total and total / D.qty
    else
        local a = Auctions()[D.row]
        pay = a and a.unit
    end
    dChart:Draw({ itemID = D.itemID, lowestNow = lowest, price = pay, searching = D.searching })
    local parts = {}
    if lowest then
        parts[#parts + 1] = "Lowest " .. A.Money(lowest)
    end
    -- (what a vendor sells one for, where one does: RecipeData.lua's buy, with the Professions data)
    local buy = IF.RecipeData.buy and IF.RecipeData.buy[D.itemID]
    if buy and IF.GameData.SoldByVendor(D.itemID) then parts[#parts + 1] = "a vendor sells it for " .. A.Money(buy) end
    -- (gear kept by version: the picked auction's own sales, at its own lowest)
    local picked = DT.Picked()
    local at = { listings = D.listings, price = lowest, version = picked and A.VersionOf(D.itemID, picked.link) }
    for _, l in ipairs(at.version and D.listings or {}) do
        if l.version == at.version then
            at.price = l.unit
            break
        end
    end
    local sales = A.SaleText(D.itemID, nil, at)
    local elsewhere = A.ElsewhereText(D.itemID)
    D.infoLine = table.concat(parts, "   ·   ")
    D.infoRest = (sales and ("|n" .. sales) or "") .. (elsewhere and ("|n" .. elsewhere) or "")
    ShowBadge()

    local fr, fg, fb = FocusColor()
    dBuy:SetShown(D.commodity)
    dOffers:SetShown(D.commodity)
    dHold:SetShown(not D.commodity)
    dStatus:ClearAllPoints()
    dStatus:SetPoint("BOTTOMLEFT", D.commodity and dBuy or dHold, "TOPLEFT", 0, GAP)
    dStatus:SetPoint("BOTTOMRIGHT", D.commodity and dBuy or dHold, "TOPRIGHT", 0, GAP)
    if D.commodity then
        for _, r in ipairs(dRows) do r:Hide() end
        dMoreUp:Hide()
        dMoreDown:Hide()
        -- (as many steps as fit between the prices and the status line over the buy buttons)
        local infoBottom, detailBottom = dInfo:GetBottom(), detail:GetBottom()
        local room = (infoBottom and detailBottom) and (infoBottom - 10 - detailBottom - 12 - dBuy:GetHeight() - GAP - 16 - 4) or 0
        local steps = A.OfferSteps(D.listings, IF.AuctionChart.OffersFit(room))
        dOffers:SetHeight(dOffers:Height(#steps, false))
        dOffers:Draw(steps, { left = D.qty, mark = function(unit)
            local ref, against = A.BargainAgainst(D.itemID, unit)
            return ref and (" |cff5fd35f" .. math.floor((unit / ref - 1) * 100 + 0.5) .. "% " .. against .. "|r") or nil
        end })
        ShowAmounts()
    else
        local auctions = Auctions()
        D.row = math.max(1, math.min(D.row, math.max(1, #auctions)))
        local alike = {}
        for _, i in ipairs(Alike(D.batch)) do alike[i] = true end
        -- (as many rows as fit between the prices and the hold box)
        -- (from under the prices' line, its "more above" line kept, down to
        -- the hold box, a message's line kept only when there is one, and
        -- the "more below" line)
        local bottom = 12 + 34 + 6 + ((D.message and D.message ~= "") and 16 or 0) + 16
        local infoBottom, detailBottom = dInfo:GetBottom(), detail:GetBottom()
        local room
        if infoBottom and detailBottom then
            room = infoBottom - 22 - detailBottom - bottom
        else
            room = detail:GetHeight() - (66 + top + ChartHeight() + 30) - bottom - 22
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
                -- mouse it's clicked, always shown; the others at its price dimmed)
                r.focus:SetShown((on or alike[top + i - 1]) and (DetailActive() or Mouse()) or false)
                r.focus:SetVertexColor(fr, fg, fb, on and 1 or 0.45)
            end
        end
    end
    -- (no message: the mouse's way to bigger steps)
    dStatus:SetText(D.message or D.commodity and (D.waiting and "Buying..."
        or Mouse() and "|cff9d917aShift + arrow: by 10|r") or "")
    if not D.commodity then ShowBuy() end
end

-- The item's screen's buttons (no Circle: its page says what that does)
function DT.Hints()
    if not D then return "" end
    local buying = D.state == "buying"
    return Glyph("RT") .. " + " .. Glyph("A") .. (buying and " Buying...   " or " Buy   ")
        .. (D.commodity and (Glyph("DPAD") .. " Amount   ") or (Glyph("DPAD_UD") .. " Auction   "))
        .. Glyph("X") .. (IF.AuctionWatchlist.Has(D.itemID) and " Unwatch   " or " Watch   ")
end

---------------------------------------------------------------------------
-- Opening, closing; in another page (the Tasks tab): moved into a frame
-- there and back
---------------------------------------------------------------------------
DT.OpenResult = Open

-- toList: it covers the page's list, its "Return to list" (mouse) closes it
function DT.Into(parent, left, top, right, bottom, toList)
    returns = toList
    detail:SetParent(parent)
    detail:ClearAllPoints()
    detail:SetPoint("TOPLEFT", parent, "TOPLEFT", left, top)
    detail:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", right, bottom)
    detail:SetFrameLevel(parent:GetFrameLevel() + 20)
end

function DT.Home()
    returns = nil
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
-- client's refresh after a buy not come, a buy never answered
function DT.Update(now)
    if not D then return end
    -- (the age badge counts up, and falls back to the scan's when the answers stop)
    if D.infoLine and A.WatchBadge(D.watch, D.itemID) ~= D.badge then ShowBadge() end
    if D.state == "confirm" and not D.holdStart and AH.GetQuoteDurationRemaining
        and AH.GetQuoteDurationRemaining() == 0 then
        D.state, D.quote, D.message = nil, nil, D.buyOnQuote and "The price ran out: press again" or nil
        D.buyOnQuote = nil
        HideAsk()
        BY.Render()
    end
    -- (a press let go too early, not released again in time: dropped)
    if D.holdStart and D.letGo and now - D.holdStart > PRESS_LASTS then
        EndPress()
        DropQuote()
        D.message = NotReady()
        BY.Render()
    end
    if D.ahead and not D.ahead.total and now - D.ahead.at > BUY_TIMEOUT then DropAhead() end
    if D.state == "quote" and now - (D.buyingAt or now) > BUY_TIMEOUT then
        DropQuote()
        EndPress()
        D.message = "No answer from the auction house: press again"
    end
    if D.state == "confirm" and D.buyOnQuote and A.Takes() then ConfirmQuote() end
    local ready = BuyReady()
    D.ready = ready
    if D.awaitClient and now - D.awaitClient > CLIENT_WAIT then
        D.awaitClient = nil
        local message = D.message
        DT.Search()
        D.message = message
    end
    -- (a press waiting for the house: shown as it changes)
    local waiting = D.holdStart ~= nil and D.state ~= "buying" and not BuyReady()
    if waiting ~= (D.waiting or false) then
        D.waiting = waiting
        if D.deal then BY.Render() else RenderDetail() end
    end
    if D.state == "buying" and now - (D.buyingAt or now) > BUY_TIMEOUT then
        D.state = nil
        DT.Search()
        D.message = "No answer from the auction house: check your bags and try again"
    end
end

-- The D-pad over a commodity's buttons: up / down the rows, left / right
-- the steps; on the others one's own amount, one more or fewer
local ROWS = { all = 1, own = 3 }
local function MovePick(name, dir, fast)
    local row = ROWS[D.pick] or 2
    if name == "UP" or name == "DOWN" then
        local to = math.max(1, math.min(3, row + dir))
        SetPick(to == 1 and "all" or to == 3 and "own" or D.step or STEPS[1])
    elseif row ~= 2 then
        return StepOwn(dir, fast)
    else
        for i, n in ipairs(STEPS) do
            if n == D.pick then
                D.step = STEPS[math.max(1, math.min(#STEPS, i + dir))]
                return SetPick(D.step)
            end
        end
    end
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
        if BY.armed then
            BuyStart()
        else
            D.message = "Hold " .. Glyph("RT", 16) .. " and press " .. Glyph("A", 16) .. " to buy"
            BY.Render()
        end
        return true
    end
    -- (R2, held for Cross: drawn lit, BY.armed)
    if name == "RT" then
        AskAhead()
        RenderDetail()
        return true
    end
    -- (anything else pressed while a press waits: that one dropped)
    DT.DropPress()
    if name == "X" then
        IF.AuctionWatchlist.Toggle(D.itemID)
        BY.Render()
        return true
    end
    if D.state then return true end
    local dir = (name == "RIGHT" or name == "DOWN") and 1 or (name == "LEFT" or name == "UP") and -1
    if not dir then return false end
    if D.commodity then
        MovePick(name, dir, fast)
        if BY.armed then AskAhead() end
    elseif name == "UP" or name == "DOWN" then
        D.row = D.row + dir
        D.message, D.batch, D.was = nil, nil, nil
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
        if D and (D.message == BUSY or D.message == NOT_READY or D.message == NOT_READY_CLICK) then
            D.message = nil
            BY.Render()
        end
    elseif event == "COMMODITY_PRICE_UPDATED" then
        local unit, total = ...
        if D and (D.state == nil or D.state == "ask") and D.ahead and not D.ahead.total then
            D.ahead.total = total
        elseif D and D.state == "quote" then
            if D.plan and total > D.plan then
                -- (dearer than planned: not bought unless the player says so; a
                -- deal never: a unit of it may be over its limit)
                if D.deal or total > GetMoney() then
                    DropQuote()
                    EndPress()
                    if D.deal then DT.Search() end
                    D.message = D.deal and "The price went up: not bought" or "Not enough money"
                    return BY.Render()
                end
                D.state, D.quote, D.buyOnQuote = "confirm", { unit = unit, total = total }, nil
                local qty = D.qty
                AskJump(D.plan, total, total, function()
                    D.qty, D.plan = qty, total
                    ConfirmQuote()
                    BY.Render()
                end, function()
                    DropQuote()
                    BY.Render()
                end)
                return BY.Render()
            end
            D.state, D.quote, D.message = "confirm", { unit = unit, total = total }, nil
            if D.buyOnQuote then ConfirmQuote() end
            BY.Render()
        end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED" then
        if D and event == "COMMODITY_PRICE_UNAVAILABLE" and (D.state == nil or D.state == "ask") then
            -- (a price only asked ahead: nothing was being bought)
            D.ahead = nil
        elseif D then
            D.state, D.quote, D.ahead = nil, nil, nil
            HideAsk()
            DT.Search()
            D.message = "Couldn't buy: the price changed or they're gone"
        end
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        -- (another item up by then: not its units, the list asked for again)
        if D and D.commodity and D.state == "buying" then
            Bought(D.qty .. " × " .. (D.info.itemName or "item"), D.quote and D.quote.total, D.plan)
        else
            BY.Query(true)
        end
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        local auctionID = ...
        if auctionID then A.MarkBought(auctionID) end
        -- (a commodity's buy has its own event)
        if D and D.commodity then return end
        -- (a late answer to an earlier bid is not this one's buy)
        local mine = D and D.state == "buying" and not (auctionID and D.bought and D.bought.auctionID ~= auctionID)
        if mine then Bought(D.info.itemName or "item") else BY.Query(true) end
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        -- (the server's queue full: what was sent never goes; said, press again.
        -- The event doesn't say which message: a bid counts as dropped only
        -- right after it went, a later drop is another's, the bid's answer awaited)
        local justBid = D and D.state == "buying" and GetTime() - (D.buyingAt or 0) < DROP_WINDOW
        if D and (justBid or D.state == "quote") then
            -- (which message dropped is unsaid: a price request is cancelled, not left to answer the next)
            DropQuote()
            D.state, D.quote, D.buyOnQuote, D.message = nil, nil, nil, BUSY
            EndPress()
            BY.Render()
        elseif D and D.ahead and not D.ahead.total then
            DropAhead()
        end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        -- (the client's own refresh after a buy: read, no search sent;
        -- the bid's search stays the last one sent)
        local key = ...
        if D and D.awaitClient and key and key.itemID == D.itemID then
            local itemID = D.itemID
            if A.Reread(key, function(listings) Listings(itemID, listings) end) then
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
