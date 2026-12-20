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

-- One of our other characters; "Name" or "Name-Realm"
local function Ours(name)
    if type(name) ~= "string" or IF.Secret(name) then return false end
    local n, realm = name:match("^([^-]+)-(.+)$")
    realm = realm or GetRealmName()
    n = n or name
    return IF.GameData.Key(realm, n) ~= IF.GameData.Key() and IF.GameData.Character(realm, n) ~= nil
end

local function Fits(h, delta)
    return (h.sign > 0) == (delta > 0) and (h.amount == nil or h.amount == delta)
end

local function Book(h, delta)
    if h.parts then
        for _, p in ipairs(h.parts) do
            if p.amount ~= 0 then L.Book(p.src, p.amount) end
        end
    else
        L.Book(h.src, delta, h.item, h.qty)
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
        local name = UnitName("NPC")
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

-- Mail ---------------------------------------------------------------------
local function LetterMoney(i)
    local _, _, sender, _, money = GetInboxHeaderInfo(i)
    money = Num(money)
    if not money or money <= 0 then return end
    local src = "mail"
    if GetInboxInvoiceInfo and GetInboxInvoiceInfo(i) then src = "auction"
    elseif Ours(sender) then src = "transfer" end
    Offer({ src = src, sign = 1, amount = money })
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
