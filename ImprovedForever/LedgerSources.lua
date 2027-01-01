-- Books every money movement of the player into IF.Ledger with its source.
-- The purse change (PLAYER_MONEY) is explained by, in order:
--   1. a hint: an event or hook that says what is about to move (sign, and the amount where known),
--   2. the open window (merchant, trainer, taxi, auction house, mailbox),
--   3. a claim: a hint that comes up to CLAIM seconds after the money.
-- A movement none of them explains is booked by the ledger's reconcile as "unknown".
local IF = ImprovedForever
local L = IF.Ledger

-- A hint lives HINT seconds; a movement waits CLAIM seconds for one (the ledger's WAIT is longer than that)
local HINT, CLAIM = 5, 3

local hints = {}
local unclaimed
local last
local open = {}
local trade

-- Number the game gave, or nil for a secret or missing one
local function Num(v)
    if type(v) == "number" and not IF.Secret(v) then return v end
end

local function ItemID(link)
    if type(link) == "string" and not IF.Secret(link) then return tonumber(link:match("item:(%d+)")) end
end

-- One of our other characters; the full name, or "<full name>-<realm>"
local function Ours(name)
    if type(name) ~= "string" or IF.Secret(name) then return false end
    local n, realm = name:match("^([^-]+)-(.+)$")
    realm = realm or GetRealmName()
    n = n or name
    -- (the key holds the first name only: the whole name has to be his)
    local first = n:match("^%S+")
    local c = IF.GameData.Character(realm, first)
    return c ~= nil and c.full == n and IF.GameData.Key(realm, first) ~= IF.GameData.Key()
end

local function Fits(h, delta)
    return (h.sign > 0) == (delta > 0) and (h.amount == nil or h.amount == delta)
end

local function Book(h, delta)
    if h.parts then
        for _, p in ipairs(h.parts) do
            if p.amount ~= 0 then L.Book(p.src, p.amount, p.item, p.qty, p.house) end
        end
    else
        L.Book(h.src, delta, h.item, h.qty, h.house)
    end
end

-- A hint for the next movement, or the claim of one that already happened
local function Offer(h)
    h.at = GetTime()
    if unclaimed and h.at - unclaimed.at <= CLAIM and Fits(h, unclaimed.amount) then
        local delta = unclaimed.amount
        unclaimed = nil
        return Book(h, delta)
    end
    hints[#hints + 1] = h
end

-- The oldest hint that fits: one with the exact amount first, else one without an amount
local function Take(delta)
    local now = GetTime()
    for i = #hints, 1, -1 do
        if now - hints[i].at > HINT then table.remove(hints, i) end
    end
    for _, exact in ipairs({ true, false }) do
        for i, h in ipairs(hints) do
            if (h.amount ~= nil) == exact and Fits(h, delta) then
                table.remove(hints, i)
                return h
            end
        end
    end
end

local function Window(delta)
    if open.auction then return "auction" end
    if open.trainer then return "training" end
    if open.merchant then
        if delta > 0 then return "sell" end
        return (InRepairMode and InRepairMode()) and "repair" or "buy"
    end
    if open.taxi then return "flight" end
    if open.mail then return "mail" end
end

local function OnMoney()
    local money = GetMoney()
    if IF.Secret(money) then last = nil return end
    local delta = last and money - last or 0
    last = money
    if delta == 0 then return end
    local h = Take(delta)
    if h then return Book(h, delta) end
    local src = Window(delta)
    if src then return L.Book(src, delta) end
    unclaimed = { amount = delta, at = GetTime() }
end

local function Zone()
    if C_Map and C_Map.GetBestMapForUnit then return C_Map.GetBestMapForUnit("player") end
end

local function TradeRead()
    if not trade then return end
    local mine, theirs = Num(GetPlayerTradeMoney()), Num(GetTargetTradeMoney())
    trade.net = (theirs or 0) - (mine or 0)
end

local WINDOWS = {
    MAIL_SHOW = { "mail", true }, MAIL_CLOSED = { "mail", false },
    MERCHANT_SHOW = { "merchant", true }, MERCHANT_CLOSED = { "merchant", false },
    AUCTION_HOUSE_SHOW = { "auction", true }, AUCTION_HOUSE_CLOSED = { "auction", false },
    TAXIMAP_OPENED = { "taxi", true }, TAXIMAP_CLOSED = { "taxi", false },
    TRAINER_SHOW = { "trainer", true }, TRAINER_CLOSED = { "trainer", false },
}

local EVENTS = {
    PLAYER_MONEY = OnMoney,
    CHAT_MSG_MONEY = function() Offer({ src = "coin", sign = 1, item = Zone() }) end,
    QUEST_TURNED_IN = function(_, _, money)
        money = Num(money)
        if money and money > 0 then Offer({ src = "quest", sign = 1, amount = money }) end
    end,
    TRADE_SHOW = function()
        local name = IF.GameData.FullName("NPC")
        trade = name and not IF.Secret(name) and { with = name, net = 0 } or nil
    end,
    TRADE_ACCEPT_UPDATE = TradeRead,
    TRADE_MONEY_CHANGED = TradeRead,
    UI_INFO_MESSAGE = function(_, msg)
        if not (trade and msg == _G.ERR_TRADE_COMPLETE) then return end
        TradeRead()
        local t = trade
        trade = nil
        if t.net ~= 0 then
            Offer({ src = Ours(t.with) and "transfer" or "trade", sign = t.net > 0 and 1 or -1, amount = t.net })
        end
    end,
}

local f = CreateFrame("Frame")
for event, w in pairs(WINDOWS) do
    EVENTS[event] = function() open[w[1]] = w[2] or nil end
end
for event in pairs(EVENTS) do pcall(f.RegisterEvent, f, event) end
f:SetScript("OnEvent", function(_, event, ...)
    if IF.db then EVENTS[event](...) end
end)

IF.OnLogin(function() last = GetMoney() end)

---------------------------------------------------------------------------
-- Hooks: what the player's own calls say about the coming money (runs after the call;
-- the server answers later, so the game's state still shows the item, letter or cost)
---------------------------------------------------------------------------
local function Hook(target, name, fn)
    if type(target) == "table" and type(rawget(target, name)) == "function" then
        -- (an error in a booking must not break the game's call: the movement ends as unknown)
        hooksecurefunc(target, name, function(...) pcall(fn, ...) end)
    end
end

local function SellPrice(id)
    local info = C_Item and C_Item.GetItemInfo or GetItemInfo
    return info and Num(select(11, info(id)))
end

Hook(C_Container, "UseContainerItem", function(bag, slot)
    if not open.merchant or (InRepairMode and InRepairMode()) then return end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info then return end
    local id, count = Num(info.itemID), Num(info.stackCount) or 1
    local price = id and SellPrice(id)
    -- (an item the vendor won't buy brings no money: no hint to take another's)
    if price == 0 then return end
    Offer({ src = "sell", sign = 1, amount = price and price * count or nil, item = id, qty = count })
end)

Hook(_G, "BuybackItem", function(slot)
    local _, _, price, quantity = GetBuybackItemInfo(slot)
    price, quantity = Num(price), Num(quantity) or 1
    if not price or price <= 0 then return end
    Offer({ src = "sell", sign = -1, amount = -price, item = ItemID(GetBuybackItemLink(slot)), qty = -quantity })
end)

-- (a purchase paid in honor or tokens has no copper price and moves no copper)
Hook(_G, "BuyMerchantItem", function(index, qty)
    qty = Num(qty) or 1
    local _, _, price, stack = GetMerchantItemInfo(index)
    price, stack = Num(price), Num(stack) or 1
    if not price or price <= 0 then return end
    Offer({ src = "buy", sign = -1, amount = -math.ceil(price * qty / stack), item = Num(GetMerchantItemID(index)), qty = qty })
end)

-- (a repair paid by the guild bank moves none of our money)
Hook(_G, "RepairAllItems", function(guildBank)
    local cost = not guildBank and Num(GetRepairAllCost())
    if cost and cost > 0 then Offer({ src = "repair", sign = -1, amount = -cost }) end
end)

Hook(_G, "TakeTaxiNode", function(i)
    local cost = Num(TaxiNodeCost(i))
    if cost and cost > 0 then Offer({ src = "flight", sign = -1, amount = -cost }) end
end)

Hook(_G, "DepositGuildBankMoney", function(m)
    m = Num(m)
    if m and m > 0 then Offer({ src = "guildbank", sign = -1, amount = -m }) end
end)

Hook(_G, "WithdrawGuildBankMoney", function(m)
    m = Num(m)
    if m and m > 0 then Offer({ src = "guildbank", sign = 1, amount = m }) end
end)

-- (the cost after applying may already read 0; the in-game test shows)
Hook(C_BarberShop, "ApplyCustomizationChoices", function()
    local cost = Num(C_BarberShop.GetCurrentCost())
    if cost and cost > 0 then Offer({ src = "barber", sign = -1, amount = -cost }) end
end)

-- Auction house ------------------------------------------------------------
-- A posted auction lives in L.Auctions() until its outcome: a seller's letter (sale, partial sales),
-- the owned list without it after its end (expired), or a cancel.
local AH = C_AuctionHouse
local SOLD = Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
local DURATION_HOURS = { 2, 8, 24 }
local MAIL_KEPT = 31 * 86400
local LETTER_LATE = 86400
local pending = {}
local cancelCost = {}
local lastTotal

local function On(event, fn)
    EVENTS[event] = fn
    pcall(f.RegisterEvent, f, event)
end

local function Get(id)
    local s = L.Auctions()[id]
    local c, house, item, qty, unit, deposit, ends, sold, name = (s or ""):match("^(%d+);([^;]*);(%d*);(%d+);(%d+);(%d+);(%d+);?(%d*);?(.*)$")
    if c then
        return { c = tonumber(c), house = house, item = tonumber(item), qty = tonumber(qty), unit = tonumber(unit),
            deposit = tonumber(deposit), ends = tonumber(ends), state = tonumber(sold), name = name ~= "" and name or nil }
    end
end

-- The auctions still up of all characters, parsed ({ c, house, item, qty, unit, deposit, ends, state, name })
function L.OpenAuctions()
    local out = {}
    for id in pairs(L.Auctions()) do out[#out + 1] = Get(id) end
    return out
end

local function Put(id, e)
    L.Auctions()[id] = table.concat({ e.c, e.house, e.item or "", e.qty, e.unit, e.deposit, e.ends, e.state or "", e.name or "" }, ";")
end

-- An auction's state: nil open, 1 sold (a letter or the list's Sold says so), 2 gone after its end (sold or expired: the mailbox tells).
-- Its name is the one it was posted under (a random suffix's too), as the seller's letter names it.
-- The open auction of this character that `count` of `name` at `bid` belongs to: the one at that price (of several, one known as sold), else the oldest that fits.
-- `claimed` holds ids already taken by another letter of the same pass.
local function Match(name, count, bid, claimed)
    if not name then return end
    local me, ids, first, priced = L.Me(), {}, nil, nil
    for id in pairs(L.Auctions()) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local e = Get(id)
        if e and e.c == me and not (claimed and claimed[id]) and (e.name or e.item and C_Item.GetItemNameByID(e.item)) == name and (not count or count <= e.qty) then
            if bid and e.unit * (count or e.qty) == bid then
                if e.state == 1 then return id, e end
                priced = priced or id
            end
            first = first or id
        end
    end
    local id = priced or first
    if id then return id, Get(id) end
end

local function Sale(money, inv)
    local name, bid, deposit, consignment, count = inv[2], Num(inv[4]), Num(inv[6]), Num(inv[7]), Num(inv[11])
    local id, e = Match(name, count, bid)
    local parts = { { src = "ahsale", amount = money } }
    local refunded = bid and deposit and consignment and bid + deposit - consignment == money
    if refunded then
        parts = { { src = "ahsale", amount = bid }, { src = "ahcut", amount = -consignment }, { src = "ahrefund", amount = deposit } }
    end
    for _, p in ipairs(parts) do
        if e then p.item, p.qty, p.house = e.item, count or e.qty, e.house end
    end
    if e then
        e.qty = e.qty - (count or e.qty)
        if e.qty > 0 then
            -- (the deposit the letter gave back is no longer up)
            if refunded then e.deposit = math.max(0, e.deposit - deposit) end
            -- (the rest is open again, or lapsed once its end has passed: the mailbox judges it then)
            e.state = time() >= e.ends and 2 or nil
            Put(id, e)
        else L.Auctions()[id] = nil end
    end
    Offer({ sign = 1, amount = money, parts = parts })
end

local function Posting(commodity)
    -- (PostCommodity's fourth argument is the unit price; PostItem's fifth is the buyout, a unit's too)
    return function(loc, duration, qty, bid, buyout)
        local ok, item, deposit, name = pcall(function()
            local id = C_Item.GetItemID(loc)
            local name = C_Item.GetItemName and C_Item.GetItemName(loc)
            if commodity then return id, AH.CalculateCommodityDeposit(id, duration, qty), name end
            return id, AH.CalculateItemDeposit(loc, duration, qty), name
        end)
        qty = Num(qty) or 1
        if not (ok and item) then return end
        deposit = Num(deposit)
        local unit = Num(commodity and bid or buyout) or 0
        name = type(name) == "string" and not IF.Secret(name) and name or nil
        local p = { item = item, name = name, qty = qty, unit = unit, deposit = deposit or 0, duration = duration, house = L.HouseHere(), at = GetTime() }
        -- (a confirm call replaces the post call it follows: its hint never paid anything)
        for i = #pending, 1, -1 do
            local q = pending[i]
            if q.item == item and q.qty == qty and q.unit == unit then
                for j, h in ipairs(hints) do
                    if h == q.hint then table.remove(hints, j) break end
                end
                table.remove(pending, i)
            end
        end
        p.hint = { src = "ahdeposit", sign = -1, amount = deposit and deposit > 0 and -deposit or nil, item = item, qty = qty, house = p.house }
        pending[#pending + 1] = p
        Offer(p.hint)
    end
end

Hook(AH, "PostItem", Posting(false))
Hook(AH, "ConfirmPostItem", Posting(false))
Hook(AH, "PostCommodity", Posting(true))
Hook(AH, "ConfirmPostCommodity", Posting(true))

On("AUCTION_HOUSE_AUCTION_CREATED", function(id)
    local now = GetTime()
    for i = #pending, 1, -1 do
        if now - pending[i].at > HINT then table.remove(pending, i) end
    end
    local p = table.remove(pending, 1)
    id = Num(id)
    if not (id and p) then return end
    Put(id, { c = L.Me(), house = p.house, item = p.item, name = p.name, qty = p.qty, unit = p.unit, deposit = p.deposit,
        ends = time() + (DURATION_HOURS[p.duration] or 24) * 3600 })
end)

-- (the cost is a hint at the call: at the auction house the open window books a movement at once)
Hook(AH, "CancelAuction", function(id)
    local cost = Num(AH.GetCancelCost(id)) or 0
    cancelCost[id] = cost
    local e = Get(id)
    if cost > 0 and e and e.c == L.Me() then
        Offer({ src = "ahcancel", sign = -1, amount = -cost, item = e.item, qty = e.qty, house = e.house })
    end
end)

-- The game fires this for a sale too: only after the player's own CancelAuction is it a cancel, else its letter books the sale.
-- The outcome of a free cancel is a booking over 0 copper
On("AUCTION_CANCELED", function(id)
    local e = Get(id)
    if not (e and e.c == L.Me()) then return end
    local cost = cancelCost[id]
    if not cost then
        e.state = 1
        Put(id, e)
        return
    end
    cancelCost[id] = nil
    L.Auctions()[id] = nil
    if cost == 0 then L.Book("ahcancel", 0, e.item, e.qty, e.house) end
end)

Hook(AH, "PlaceBid", function(id, bid)
    bid = Num(bid)
    if not bid or bid <= 0 then return end
    local ok, info = pcall(AH.GetAuctionInfoByID, id)
    info = ok and type(info) == "table" and info or {}
    Offer({ src = "ahbuy", sign = -1, amount = -bid, item = info.itemKey and Num(info.itemKey.itemID), qty = Num(info.quantity), house = L.HouseHere() })
end)

On("COMMODITY_PRICE_UPDATED", function(_, total) lastTotal = Num(total) end)

Hook(AH, "ConfirmCommoditiesPurchase", function(item, qty)
    local total = lastTotal
    lastTotal = nil
    Offer({ src = "ahbuy", sign = -1, amount = total and -total or nil, item = Num(item), qty = Num(qty), house = L.HouseHere() })
end)

-- The owned list is only taken while the auction house is open (it is empty before it has answered).
-- Gone before its end: no verdict (the list may omit one for a moment); its letter books a sale.
-- Gone after its end and no sale seen: lapsed, the mailbox decides.
On("OWNED_AUCTIONS_UPDATED", function()
    if not open.auction then return end
    local listed = {}
    for _, a in ipairs(AH.GetOwnedAuctions() or {}) do
        if a.auctionID then listed[a.auctionID] = a.status == SOLD end
    end
    local me, now = L.Me(), time()
    for id in pairs(L.Auctions()) do
        local e = Get(id)
        if not e then
            L.Auctions()[id] = nil
        elseif e.ends + MAIL_KEPT < now then
            -- (a sale whose letter never came: the mail is gone by now)
            L.Auctions()[id] = nil
        elseif e.c == me then
            if listed[id] ~= nil then
                -- (up again clears a sale guessed while the list briefly omitted it)
                local state = listed[id] and 1 or nil
                if e.state ~= state then e.state = state; Put(id, e) end
            elseif cancelCost[id] == nil and e.state == nil and now >= e.ends then
                -- (a sale nobody saw looks like an expiry: the mailbox decides, see MAIL_INBOX_UPDATE)
                e.state = 2
                Put(id, e)
            end
        end
    end
end)

-- A seller's letter in the inbox: that auction is sold, whatever the owned list says later.
-- With the mailbox open, a lapsed auction without such a letter has expired,
-- so has one marked as sold whose letter is not there LETTER_LATE seconds after its end.
On("MAIL_INBOX_UPDATE", function()
    local claimed = {}
    local shown, total = 0, 0
    if GetInboxNumItems and GetInboxInvoiceInfo then shown, total = GetInboxNumItems() end
    for i = 1, shown or 0 do
        local inv = { GetInboxInvoiceInfo(i) }
        local money = Num(select(5, GetInboxHeaderInfo(i))) or 0
        if inv[1] == "seller_temp_invoice" or (inv[1] == "seller" and money > 0) then
            local id, e = Match(inv[2], Num(inv[11]), Num(inv[4]), claimed)
            if e then
                claimed[id] = true
                if e.state ~= 1 then e.state = 1; Put(id, e) end
            end
        end
    end
    -- (letters not shown yet may be a seller's: no verdict until all are shown)
    if not open.mail or (total or 0) > (shown or 0) then return end
    local me, now = L.Me(), time()
    for id in pairs(L.Auctions()) do
        local e = Get(id)
        if e and e.c == me and (e.state == 2 or e.state == 1 and not claimed[id] and now >= e.ends + LETTER_LATE) then
            L.Auctions()[id] = nil
            L.Book("ahexpired", 0, e.item, e.qty, e.house)
        end
    end
end)

-- Mail ---------------------------------------------------------------------
local function LetterMoney(i)
    local _, _, sender, _, money = GetInboxHeaderInfo(i)
    money = Num(money)
    if not money or money <= 0 then return end
    local inv = GetInboxInvoiceInfo and { GetInboxInvoiceInfo(i) } or {}
    if inv[1] == "seller" then return Sale(money, inv) end
    Offer({ src = Ours(sender) and "transfer" or "mail", sign = 1, amount = money })
end

local function LetterCOD(i)
    local cod = Num(select(6, GetInboxHeaderInfo(i)))
    if not cod or cod <= 0 then return end
    local count = GetInboxItem and Num(select(4, GetInboxItem(i, 1)))
    Offer({ src = "mail", sign = -1, amount = -cod, item = ItemID(GetInboxItemLink(i, 1)), qty = count })
end

Hook(_G, "TakeInboxMoney", LetterMoney)
Hook(_G, "TakeInboxItem", LetterCOD)
Hook(_G, "AutoLootMailItem", function(i) LetterMoney(i) LetterCOD(i) end)

-- Postage and the gold sent in a letter: two parts of one movement
Hook(_G, "SendMail", function(to)
    local postage, gold = Num(GetSendMailPrice()) or 0, Num(GetSendMailMoney()) or 0
    if postage + gold <= 0 then return end
    Offer({ sign = -1, amount = -(postage + gold), parts = {
        { src = "mail", amount = -postage },
        { src = Ours(to) and "transfer" or "mail", amount = -gold },
    } })
end)
