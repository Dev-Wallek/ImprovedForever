-- The auction house window: over the game's own as it opens (where it
-- is; the game's window hidden behind it), used with the pad. Its pages
-- are tabs down its right, as the character window's (the right stick
-- up / down):
-- Buy (this file), Sell (AuctionSellClassic.lua), Auctions (AuctionOwnedClassic.lua),
-- Tasks (AuctionTasksClassic.lua), Watchlist (AuctionWatchlist.lua), Settings (AuctionSettings.lua).
-- Buy: three levels of category (the game's own, AuctionCategories): the
-- main ones down the left (the left stick up / down), the second along
-- the top (L1 / R1), the third under it (L2, round and round), "All" first in each.
-- Under them what is listed, as a list (the D-pad moves), each
-- with its lowest price and how it compares to the next offer
-- (Auction.lua); the picked one's tooltip beside the window, with the
-- versions listed under it (gear with random stats: each one's stats and
-- lowest price). L3 opens the filters in the categories' place (usable only,
-- up to my level, affordable only, qualities, upgrades: marked with the
-- game's green arrow or only them, Upgrades.lua; sort); those in use stand
-- over the list. Beside the
-- list the picked item's screen (a moment after it is picked, by the pad
-- or a click; its prices searched again while it is up,
-- A.Watch; an item opened has the house to itself): its price chart (AuctionChart.lua), and for goods sold by
-- the unit (commodities) a button an amount with its cost, for the rest
-- its auctions one by one. Cross goes into it; there R2 held + Cross buys
-- (Cross alone never; with the mouse a click on the button);
-- the categories' buttons still change them. Bargains and Below vendor
-- price (OURS) are lists to buy from at once: their rows all across, only
-- what is cheap in them, no item's screen; R2 + Cross or a click buys up to
-- the amount over the list (left / right), never a unit that is no deal,
-- while the whole house is browsed again and again. Select
-- searches. Circle comes
-- back to the list, and from it closes the auction house. R3 (a click) shows / hides the tooltips (with what is
-- worn in the item's place beside them).
-- (the framed window, its side tabs, dark panels and card rows)
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction
local AH = C_AuctionHouse

local BY = {}
IF.AuctionBuy = BY

-- The item's screen (AuctionDetail.lua, loaded after this file) and its
-- item (nil: none open)
local function DT() return IF.AuctionDetail end
local function Item() return IF.AuctionDetail.Get() end

local W, H = 920, 600
local SIDE_W = 190
local MAIN_X = SIDE_W + 28            -- the main area's left
local MAIN_W = W - MAIN_X - 16
local CONTENT_TOP = -116
local CONTENT_H = H - 116 - 36
local LIST_H = 50                  -- a row: its name, a line of badges under it, inside the ring
local LIST_ROWS = math.floor(CONTENT_H / LIST_H)
local NAME_ROOM = MAIN_W - 50 - 200     -- a list row's name (the price on the right)
-- The list view: the item's screen beside the list (a preview of the
-- picked one; Cross goes into it), the list the rest
local PREVIEW_W = 360
local SIDE_LIST_W = MAIN_W - PREVIEW_W - 10
local PREVIEW_AFTER = 0.3          -- resting on an item this long: its screen beside the list
local DEAL_AFTER = 0.1             -- in a deal list, on a row: looked up (another may buy it first)
-- A deal list (Bargains, Below vendor price): one bar over it (the amount
-- a press buys) in place of the categories' two, its rows all across
local DEAL_UP = 38
local DEAL_ROWS = math.floor((CONTENT_H + DEAL_UP) / LIST_H)
local DEAL_BUY_W = 160             -- a row's buy button
local DEAL_GAIN_W = 76             -- what the press gains, before it
local VENDOR_W = 190               -- "Buy 3 › Vendor 5" before that
-- A bargain's price scale in its place: its width, the bars' height and step, the room between two texts
local SCALE_W, SCALE_H, SCALE_BAR, SCALE_GAP = 190, 14, 5, 6
local SCALE_BARS = SCALE_W / SCALE_BAR
local DEALS = { "all", 1, 5, 20, "own" }
local SIDE_ROWS = 16
local STICK_ON, STICK_OFF = 0.6, 0.3
local REPEAT_DELAY, REPEAT_EVERY, FAST_AFTER = 0.35, 0.1, 1.5
local QUERY_DELAY = 0.3               -- categories moved through quickly: one query at the end

local QUALITY_FILTERS = {             -- Enum.AuctionHouseFilter's names, from poor up
    [0] = "PoorQuality", [1] = "CommonQuality", [2] = "UncommonQuality", [3] = "RareQuality",
    [4] = "EpicQuality", [5] = "LegendaryQuality",
}
local QUALITY_NAMES = { [0] = "Poor", [1] = "Common", [2] = "Uncommon", [3] = "Rare", [4] = "Epic",
    [5] = "Legendary" }

-- A quality's name in its colour
local function QualityName(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    return c and format("|cff%02x%02x%02x%s|r", c.r * 255, c.g * 255, c.b * 255, QUALITY_NAMES[q]) or QUALITY_NAMES[q]
end

local function Atlas(tex, name)
    if IF.HasAtlas(name) then
        tex:SetAtlas(name)
        return true
    end
end

local function Glyph(key, size)
    return IF.GlyphText(key, size or 22)
end

local FocusColor = IF.UI.FocusColor

local function S()
    return A.Settings()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local win = IF.UI.Window("ImprovedForeverAuctionBuy", W, H)
-- (in the auction house's place: our side windows sit beside it, as
-- beside the game's panels: ImprovedForever's Focus.lua)
IF.Focus.AlongTop(win)
BY.window = win
local titleText = win.titleText

-- The pages, one at a time, picked with the tabs down the window's right
-- (the right stick up / down): Buy (this file's), Sell (AuctionSellClassic.lua), Auctions
-- (AuctionOwnedClassic.lua). A page of another file: BY.AddPage(page), page = {
-- key, label, icon, Build(parent) -> frame, Show(), Hide(), Render(),
-- Press(name, fast) -> handled (Circle unhandled: the auction house
-- closes), Hints() -> the legend's text }.
local buyPage = K.NewFrame("Frame", nil, win)
buyPage:SetAllPoints(win)
BY.tab = "buy"
BY.TABS = { { key = "buy", label = "Buy", icon = "Interface\\Icons\\INV_Misc_Bag_10" } }

function BY.AddPage(page)
    BY.TABS[#BY.TABS + 1] = page
end

---------------------------------------------------------------------------
-- The mouse (IF.Input: the look follows the input used last): no legend,
-- a row of the game's buttons in the window's bottom band instead (a
-- page's MouseHints() -> { { label, fn } }), each list scrolled with the
-- wheel, a row under the mouse its tooltip
---------------------------------------------------------------------------
local function Mouse()
    return not IF.Input.Pad()
end
BY.Mouse = Mouse

-- The wheel over frames: fn(dir), -1 up, 1 down
function BY.Wheel(frames, fn)
    for _, frame in ipairs(frames) do
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function(_, delta) fn(delta > 0 and -1 or 1) end)
    end
end

-- A row under the mouse: its tooltip (fn(row) sets GameTooltip; false:
-- none), the picked one's back as it leaves
function BY.Hover(row, fn)
    row:HookScript("OnEnter", function(self)
        if not Mouse() then return end
        BY.hover = self
        GameTooltip:SetOwner(BY.window, "ANCHOR_NONE")
        BY.PlaceTip()
        if fn(self) == false then return GameTooltip:Hide() end
        GameTooltip:Show()
        BY.Compare()
    end)
    row:HookScript("OnLeave", function(self)
        if BY.hover ~= self then return end
        BY.hover = nil
        if GameTooltip:GetOwner() == BY.window then GameTooltip:Hide() end
        BY.Render()
    end)
    -- (a modified click: its item's binding, as an item's anywhere else:
    -- Alt + click, the Wiki; Binds.lua)
    row:HookScript("OnClick", function(self, button)
        if not (Mouse() and BY.hover == self) then return end
        local _, link = GameTooltip:GetItem()
        if link then IF.Binds.RunClick(button, { link = link, owner = self }) end
    end)
end

-- A row's tooltip up (the picked one's waits)
function BY.Hovering()
    local row = BY.hover
    return row ~= nil and Mouse() and row:IsVisible() and row:IsMouseOver()
end

-- A small button of the game's (with the mouse): label, fn on a click
function BY.Button(parent, label, fn, width)
    local b = K.NewFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 90, 22)
    b:SetText(label)
    b:SetScript("OnClick", function() fn() end)
    return b
end

-- A ‹ or › over a text arrow, for the mouse: fn(fast) (Shift held: fast)
function BY.ArrowButton(parent, arrow, fn)
    local b = K.NewFrame("Button", nil, parent)
    b:SetSize(32, 36)
    b:SetPoint("CENTER", arrow, "CENTER", 0, 0)
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function() fn(IsShiftKeyDown()) end)
    return b
end

-- A number typed with the keyboard (with the mouse), in place of a big
-- one: onSet(n) as it's entered
function BY.NumberBox(parent, width, onSet)
    local e = K.NewFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width or 70, 30)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(6)
    e:SetJustifyH("CENTER")
    local function Set(self)
        local n = tonumber(self:GetText())
        if n then onSet(n) end
    end
    e:SetScript("OnEnterPressed", function(self)
        Set(self)
        self:ClearFocus()
    end)
    e:SetScript("OnEditFocusLost", Set)
    e:Hide()
    return e
end

-- A price typed with the keyboard (with the mouse): gold, silver and
-- copper boxes, each its coin after it: onTyped(copper), box:Set(copper)
local COINS = {
    { "Interface\\MoneyFrame\\UI-GoldIcon", 10000, 5 },
    { "Interface\\MoneyFrame\\UI-SilverIcon", 100, 2 },
    { "Interface\\MoneyFrame\\UI-CopperIcon", 1, 2 },
}

function BY.MoneyBox(parent, onTyped)
    local m = K.NewFrame("Frame", nil, parent)
    m:SetSize(220, 30)
    m.boxes = {}
    local x = 0
    for i, coin in ipairs(COINS) do
        local e = K.NewFrame("EditBox", nil, m, "InputBoxTemplate")
        local w = coin[3] == 5 and 56 or 30
        e:SetSize(w, 24)
        e:SetPoint("LEFT", m, "LEFT", x + 6, 0)
        e:SetAutoFocus(false)
        e:SetNumeric(true)
        e:SetMaxLetters(coin[3])
        e:SetJustifyH("RIGHT")
        local icon = m:CreateTexture(nil, "ARTWORK")
        icon:SetSize(14, 14)
        icon:SetTexture(coin[1])
        icon:SetPoint("LEFT", e, "RIGHT", 2, 0)
        x = x + 6 + w + 18
        local function Typed()
            local copper = 0
            for j, b in ipairs(m.boxes) do copper = copper + (tonumber(b:GetText()) or 0) * COINS[j][2] end
            onTyped(copper)
        end
        e:SetScript("OnEnterPressed", function(self)
            Typed()
            self:ClearFocus()
        end)
        e:SetScript("OnTabPressed", function()
            local nextBox = m.boxes[i % #COINS + 1]
            Typed()
            nextBox:SetFocus()
        end)
        e:SetScript("OnEditFocusLost", Typed)
        m.boxes[i] = e
    end
    m:SetWidth(x)
    function m:Set(copper)
        for _, b in ipairs(self.boxes) do
            if b:HasFocus() then return end
        end
        copper = math.max(0, math.floor(copper or 0))
        self.boxes[1]:SetText(math.floor(copper / 10000))
        self.boxes[2]:SetText(math.floor(copper / 100) % 100)
        self.boxes[3]:SetText(copper % 100)
    end
    m:Hide()
    return m
end

local Panel, FocusStroke = IF.UI.Panel, IF.UI.FocusStroke

-- A badge: a small rounded pill with a short text (a price against the
-- next offer, an upgrade's gain). badge:Set(text, color) (nil: hidden)
local BADGE_COLORS = {
    good = { 0.16, 0.48, 0.18 }, bad = { 0.58, 0.16, 0.1 }, plain = { 0.3, 0.26, 0.19 },
    upgrade = { 0.13, 0.33, 0.58 }, later = { 0.36, 0.22, 0.52 },
}
local function Badge(parent, size)
    local b = K.NewFrame("Frame", nil, parent)
    b:SetHeight((size or 11) + 6)
    b.box = K.Box(b, 4, nil, "ARTWORK")
    b.box:SetPoints(b)
    b.text = K.ChatText(b, size or 11, KC.white, "OVERLAY")
    b.text:SetPoint("CENTER", 0, 0)
    function b:Set(text, color)
        self:SetShown(text ~= nil)
        if not text then return end
        self.text:SetText(text)
        self.box:SetColors(BADGE_COLORS[color] or BADGE_COLORS.plain, 0.95)
        self:SetWidth(self.text:GetStringWidth() + 12)
    end
    b:Hide()
    return b
end

-- The badges' icons (tools/make_badge_icons.py): white, on the pill's colour
local BADGE_PRICE = "|T" .. K.TEX .. "ic_badge_price:0:0:0:0|t "
local BADGE_UP = "|T" .. K.TEX .. "ic_badge_up:0:0:0:0|t "

-- Listed under what a vendor pays (A.UnderVendor), an item's gain at the lowest price as a
-- badge; nil: none
local function VendorBadge(result)
    local sell = select(11, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(result.itemKey.itemID))
    local price = result.minPrice
    if not (sell and price and price > 0 and A.UnderVendor(price, sell, S().belowPct)) then return nil end
    return { BADGE_PRICE .. "+" .. A.Money(sell - price), "good" }
end

-- Well under what it sells for (the Bargains share or more), as a badge
-- naming the price it is measured by: "-40% next"; nil: not
local function BargainBadge(result)
    local price = result.minPrice
    if not (price and price > 0) then return nil end
    local ref, against = A.BargainAgainst(result.itemKey.itemID, price)
    if not ref then return nil end
    return { BADGE_PRICE .. math.floor((price / ref - 1) * 100 + 0.5) .. "% " .. against, "good" }
end

-- An upgrade's gain as a badge: the arrow and "+12%" (nothing worn: "New");
-- one of a higher level in purple
local function GainBadge(isUpgrade, gain, needLevel)
    if not isUpgrade then return nil end
    local text = BADGE_UP .. (gain and ("+" .. math.max(1, math.floor(gain + 0.5)) .. "%") or "New")
    return text, needLevel and "later" or "upgrade"
end

-- "requires level 40" (short: "lvl 40"), red when above the player's own (nil: none needed / not cached yet)
local function MinLevel(item)
    local info = item and (C_Item and C_Item.GetItemInfo or GetItemInfo)
    return info and select(5, info(item)) or nil
end

local function ReqLevel(item, short)
    local minLevel = MinLevel(item)
    if not minLevel or minLevel <= 1 then return nil end
    local text = (short and "lvl " or "requires level ") .. minLevel
    if minLevel > (UnitLevel("player") or 1) then text = "|cffff4d4d" .. text .. "|r" end
    return text
end

---------------------------------------------------------------------------
-- The main categories, down the left
---------------------------------------------------------------------------
local side = Panel(buyPage, 0.4)
side:SetPoint("TOPLEFT", 14, -30)
side:SetPoint("BOTTOMLEFT", 14, 36)
side:SetWidth(SIDE_W)
local sideTitle = K.ChatText(side, 12, KC.dimGold)
sideTitle:SetPoint("TOP", 0, -10)
local sideRows = {}
for i = 1, SIDE_ROWS do
    local r = K.NewFrame("Button", nil, side)
    r:SetSize(SIDE_W - 16, 28)
    r:SetPoint("TOPLEFT", 8, -30 - (i - 1) * 30)
    r.focus = FocusStroke(r)
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.text:SetPoint("LEFT", 10, 0)
    r.text:SetPoint("RIGHT", -6, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if self.index then BY.SetMain(self.index) end
    end)
    sideRows[i] = r
end

---------------------------------------------------------------------------
-- The second and third levels, along the top: a bar each, its bumper /
-- trigger glyphs at the ends, the chosen one lit and kept in view
---------------------------------------------------------------------------
local function TopBar(y, leftKey, rightKey, onClick)
    local bar = IF.UI.ChipBar(buyPage, leftKey, rightKey, onClick)
    bar:SetPoint("TOPLEFT", MAIN_X, y)
    bar:SetWidth(MAIN_W)
    return bar
end

local bar2 = TopBar(-30, "LB", "RB", function(i) BY.SetSub(i) end)
local bar3 = TopBar(-68, "LT", nil, function(i) BY.SetSubSub(i) end)
local dealBar
dealBar = IF.UI.ChipBar(buyPage, "DPAD_LR", nil, function(i)
    dealBar.own:ClearFocus()
    BY.SetDealAmount(i)
end)
dealBar:SetPoint("TOPLEFT", MAIN_X + 110, -30)
dealBar:SetWidth(MAIN_W - 110)
dealBar.label = K.ChatText(dealBar, 12, KC.dimGold)
dealBar.label:SetPoint("RIGHT", dealBar, "LEFT", -8, 0)
dealBar.label:SetText("Each press buys")
-- (one's own amount typed, with the mouse)
dealBar.own = BY.NumberBox(dealBar, 60, function(n)
    if S().dealAmount == "own" then BY.SetDealAmount(#DEALS, n) end
end)
dealBar.own:SetPoint("RIGHT", -14, 0)
dealBar.own:SetFrameLevel(dealBar:GetFrameLevel() + 10)
dealBar:Hide()

---------------------------------------------------------------------------
-- The status line, the content (the list), the legend
---------------------------------------------------------------------------
local status = K.ChatText(buyPage, 11, KC.help)
status:SetWordWrap(false)
status:SetJustifyH("LEFT")
-- (the prices' age in a place of its own at the line's right: no message covers it)
local age = K.ChatText(buyPage, 11, KC.help)
age:SetJustifyH("RIGHT")

-- The scan's progress: a bar along the window's bottom left (every
-- tab: the scan is the realm's), hidden while none is under way
local statusBase = ""
local scanBar = CreateFrame("StatusBar", nil, win)
scanBar:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 16, 10)
scanBar:SetSize(280, 16)
scanBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
scanBar:SetStatusBarColor(0.25, 0.55, 0.65, 0.9)
scanBar:SetMinMaxValues(0, 1)
scanBar.bg = scanBar:CreateTexture(nil, "BACKGROUND")
scanBar.bg:SetAllPoints()
scanBar.bg:SetColorTexture(0, 0, 0, 0.45)
scanBar.text = scanBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
scanBar.text:SetPoint("CENTER")
scanBar:Hide()

local SWEEP_LOST = 5                 -- a part not answered by then: the browse begun anew

-- The "ours" status shows its age badge, live while the browse's answers keep coming
-- (told every frame, so the seconds count up and a stalled browse falls back to the scan's)
local function ShowStatus()
    local ours = BY.OursShown()
    age:SetText(ours and A.AgeBadge(BY.passFrom
        and GetTime() - (BY.answerAt or 0) < A.LIVE_STALE and BY.passFrom or nil) or "")
    status:SetText(ours and DT().Said() or statusBase)
    local scanning, read, total = A.Scanning()
    scanBar:SetShown(scanning)
    if not scanning then return end
    scanBar:SetValue((total and total > 0) and read / total or 0)
    scanBar.text:SetText(A.ScanText())
end

-- Scan now / Stop (Y, or the mouse's button): the scan the auction
-- house allows once in 15 minutes
function BY.ToggleScan()
    if A.Scanning() then
        A.StopScan()
    else
        A.Scan()
    end
    ShowStatus()
    BY.Render()
end

local content = K.NewFrame("Frame", nil, buyPage)
content:SetWidth(MAIN_W)

local emptyText = K.ChatText(content, 13, KC.grey)
emptyText:SetPoint("CENTER")

local function ItemIcon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local border = parent:CreateTexture(nil, "OVERLAY")
    border:SetPoint("TOPLEFT", t, -1, 1)
    border:SetPoint("BOTTOMRIGHT", t, 1, -1)
    border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    border:SetBlendMode("ADD")
    border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
    t.border = border
    return t
end

-- A row of items (the browse list's, an item's auctions): the icon (the
-- upgrade arrow on it), the name, a second line (how many, item level) with
-- the badges after it, the price on the right. row:Fill({ icon, quality,
-- name, line (or parts: its texts, the last ones left out where there is no room), price, upgrade, gain = { text, color }, deal = { text, color } })
local function ItemRow(parent, width, height, nameW)
    local r = K.NewFrame("Button", nil, parent)
    r:SetSize(width, height)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    if not Atlas(r.bg, "Looting_ItemCard_BG") then r.bg:SetColorTexture(0.1, 0.1, 0.1, 0.8) end
    r.focus = FocusStroke(r)
    r.icon = ItemIcon(r, 34)
    r.icon:SetPoint("LEFT", 6, 0)
    r.upgrade = IF.Upgrades.Arrow(r, "BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -2)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 50, -7)
    r.name:SetWidth(nameW)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    -- (its line kept clear of the row's bottom: the badges on it stay inside the ring)
    r.qty = K.ChatText(r, 11, KC.help)
    r.qty:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 50, 10)
    r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.price:SetPoint("TOPRIGHT", -12, -7)
    r.gain = Badge(r, 11)
    r.deal = Badge(r, 11)
    function r:Fill(o)
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[o.quality or 1]
        self.icon:SetTexture(o.icon or 134400)
        self.icon.border:SetVertexColor(c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6, 0.9)
        self.name:SetText(o.name or "...")
        self.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
        self.price:SetText(o.price or "")
        -- (the name: all the room up to the price, however wide the row)
        local priceW = ((o.price and o.price ~= "") and (self.price:GetStringWidth() + 8) or 0) + (self.inset or 0)
        self.name:SetWidth(math.max(40, self:GetWidth() - 50 - 12 - priceW))
        self.upgrade:SetShown(o.upgrade and true or false)
        self.gain:Set(o.gain and o.gain[1], o.gain and o.gain[2])
        self.deal:Set(o.deal and o.deal[1], o.deal and o.deal[2])
        -- The badges after the second line's text (upgrade, price)
        local line, badges = o.line, 0
        for _, badge in ipairs({ self.gain, self.deal }) do
            if badge:IsShown() then badges = badges + badge:GetWidth() + 8 end
        end
        for n = #(o.parts or {}), 1, -1 do
            line = table.concat(o.parts, "  ·  ", 1, n)
            self.qty:SetText(line)
            if self.qty:GetStringWidth() + badges <= self.name:GetWidth() then break end
        end
        self.qty:SetText(line or "")
        local x = (line and line ~= "") and (self.qty:GetStringWidth() + 8) or 0
        for _, badge in ipairs({ self.gain, self.deal }) do
            if badge:IsShown() then
                badge:ClearAllPoints()
                badge:SetPoint("LEFT", self.qty, "LEFT", x, 0)
                x = x + badge:GetWidth() + 6
            end
        end
    end
    return r
end

-- A button's look: the game's footer slot, lit under the mouse
function BY.SlotArt(f)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    if not Atlas(f.bg, "gamepad-footer-slot-bg") then f.bg:SetColorTexture(0.05, 0.04, 0.03, 0.92) end
    f.border = f:CreateTexture(nil, "BORDER")
    f.border:SetAllPoints()
    Atlas(f.border, "gamepad-footer-slot-frameneutral")
    f.lit = f:CreateTexture(nil, "HIGHLIGHT")
    f.lit:SetAllPoints()
    f.lit:SetColorTexture(1, 0.9, 0.6, 0.08)
end

-- A deal's row: a button at its right says what a press buys, before it what
-- that gains over its return (a bargain: over its chance to sell, a bar
-- beside it; the press is the whole row's), before those a bargain's price
-- scale or a line of text. row:SetBuy(text, off, gain, percent, mid)
-- (text nil: none; mid: a bargain (A.Bargains) or a text)
local CHANCE_W, CHANCE_H = 36, 5
local DEAL_SIDE = 8 + DEAL_BUY_W + 8 + DEAL_GAIN_W + 8     -- the row's right end up to the middle
local function DealRow(r)
    r.buy = K.NewFrame("Frame", nil, r)
    r.buy:SetPoint("RIGHT", -8, 0)
    r.buy:SetSize(DEAL_BUY_W, 32)
    r.buy:EnableMouse(false)
    BY.SlotArt(r.buy)
    r.buy.text = r.buy:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.buy.text:SetPoint("CENTER")
    r.gainText = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.gainText:SetPoint("BOTTOMRIGHT", r, "RIGHT", -16 - DEAL_BUY_W, 1)
    r.percent = K.ChatText(r, 11, KC.help)
    r.percent:SetPoint("TOPRIGHT", r, "RIGHT", -16 - DEAL_BUY_W, -3)
    r.chance = {}
    for i, c in ipairs({ { 0.35, 0.29, 0.17 }, { 0.37, 0.83, 0.37 } }) do
        local t = r:CreateTexture(nil, "ARTWORK", nil, i)
        t:SetColorTexture(c[1], c[2], c[3], 1)
        t:SetPoint("TOPLEFT", r, "RIGHT", -16 - DEAL_BUY_W - CHANCE_W, -6)
        t:SetSize(CHANCE_W, CHANCE_H)
        r.chance[i] = t
    end
    r.mid = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.mid:SetPoint("RIGHT", -DEAL_SIDE, 0)
    -- (a text shrunk to the room it has)
    local function Fit(fs, text, room)
        fs:SetText(text)
        if not fs.SetTextScale then return end
        fs:SetTextScale(1)
        fs:SetTextScale(math.min(1, room / math.max(1, fs:GetStringWidth())))
    end
    function r:SetBuy(text, off, gain, percent, mid)
        local bargain = type(mid) == "table" and mid or nil
        for _, part in ipairs({ self.buy, self.gainText, self.percent }) do part:SetShown(text ~= nil) end
        self.mid:SetShown(text ~= nil and not bargain)
        self.scale:SetShown(bargain ~= nil)
        for _, t in ipairs(self.chance) do t:SetShown(bargain ~= nil) end
        self.inset = text and DEAL_SIDE + (bargain and SCALE_W or VENDOR_W) or 0
        if not text then return end
        Fit(self.buy.text, text, DEAL_BUY_W - 16)
        self.buy:SetAlpha(off and 0.5 or 1)
        Fit(self.gainText, gain, DEAL_GAIN_W)
        self.percent:SetText(percent)
        self.percent:SetPoint("TOPRIGHT", self, "RIGHT", -16 - DEAL_BUY_W - (bargain and CHANCE_W + 5 or 0), -3)
        if bargain then
            self.chance[2]:SetWidth(math.max(1, CHANCE_W * bargain.chance))
            self.scale:Set(bargain)
        else
            Fit(self.mid, mid, VENDOR_W)
        end
    end
end

-- A bargain's price scale, from 0 on the left: its listings and the ones
-- after them as bars (height by count), a line at each price with the
-- price over it and its name under it: what it costs, what it sells for
-- (the one that decides, gold) and, where there is room, the others

-- Its two largest coins: a scale's price
local function ShortMoney(copper)
    local step = copper >= 10000 and 100 or 1
    return A.Money(math.floor(copper / step + 0.5) * step)
end

-- The layout: { bars = { { x, h, good } }, marks = { { name, price, x, left, w } } } (left nil: no room for
-- its text; the first two always have theirs). Width(name, price): how wide a mark's texts are
function BY.Scale(r, Width)
    local hi = math.min(math.max(r.usual, r.sold), r.sells * 2)
    local function X(price) return math.floor(price / hi * (SCALE_W - 2) + 0.5) end
    local scale = { bars = {}, marks = { { name = "buy", price = r.minPrice }, { name = r.against, price = r.sells } } }
    for _, o in ipairs({ { "sold", r.sold }, { "usual low", r.usual }, { "next", r.next } }) do
        if o[2] and o[1] ~= r.against and o[2] <= hi then scale.marks[#scale.marks + 1] = { name = o[1], price = o[2] } end
    end
    local function Clear(m, upTo)
        for i = 1, upTo do
            local o = scale.marks[i]
            if o.left and m.left < o.left + o.w + SCALE_GAP and o.left < m.left + m.w + SCALE_GAP then return false end
        end
        return true
    end
    for i, m in ipairs(scale.marks) do
        m.x, m.w = X(m.price), Width(m.name, m.price)
        m.left = math.max(0, math.min(SCALE_W - m.w, m.x - m.w / 2))
        if i == 2 and not Clear(m, 1) then
            -- (too close: side by side, the pair kept inside)
            local buy = scale.marks[1]
            m.left = math.min(SCALE_W - m.w, buy.left + buy.w + SCALE_GAP)
            buy.left = math.max(0, math.min(buy.left, m.left - SCALE_GAP - buy.w))
        elseif i > 2 and not Clear(m, i - 1) then
            m.left = nil
        end
    end
    -- (listings close together share a bar)
    local at, top = {}, 1
    for _, list in ipairs({ r.under, r.after }) do
        for _, l in ipairs(list) do
            if l[1] <= hi then
                local i = math.min(SCALE_BARS, math.floor(X(l[1]) / SCALE_BAR) + 1)
                at[i] = at[i] or { count = 0, good = list == r.under }
                at[i].count = at[i].count + l[2]
                top = math.max(top, at[i].count)
            end
        end
    end
    for i = 1, SCALE_BARS do
        if at[i] then
            scale.bars[#scale.bars + 1] = { x = (i - 1) * SCALE_BAR, good = at[i].good,
                h = math.max(2, math.floor(at[i].count / top * SCALE_H + 0.5)) }
        end
    end
    return scale
end

local SCALE_COLORS = { { 0.44, 0.86, 0.44 }, { 1, 0.82, 0 }, { 0.54, 0.49, 0.38 } }     -- buy, sells, the others
local function ScaleFrame(r)
    local f = K.NewFrame("Frame", nil, r)
    f:SetSize(SCALE_W, SCALE_H + 24)
    f:SetPoint("RIGHT", -DEAL_SIDE, 0)
    f:EnableMouse(false)
    local function Line(x, y, w, h, color, layer)
        local t = f:CreateTexture(nil, layer or "ARTWORK")
        t:SetColorTexture(color[1], color[2], color[3], 1)
        t:SetPoint("BOTTOMLEFT", x, y)
        t:SetSize(w, h)
        return t
    end
    Line(0, 11, SCALE_W, 1, { 0.35, 0.29, 0.17 })
    f.bars, f.marks = {}, {}
    for i = 1, 4 do
        local color = SCALE_COLORS[math.min(i, 3)]
        f.marks[i] = { line = Line(0, 11, 2, SCALE_H + 1, color, "OVERLAY"),
            price = K.ChatText(f, 10, i > 2 and KC.help or color), name = K.ChatText(f, 9, i > 2 and KC.help or color) }
    end
    local function Width(name, price)
        local m = f.marks[1]
        m.price:SetText(ShortMoney(price))
        m.name:SetText(name)
        return math.ceil(math.max(m.price:GetStringWidth(), m.name:GetStringWidth()))
    end
    function f:Set(bargain)
        local scale = BY.Scale(bargain, Width)
        for i, b in ipairs(scale.bars) do
            local t = self.bars[i] or Line(0, 12, SCALE_BAR - 1, 2, SCALE_COLORS[1])
            self.bars[i] = t
            local c = SCALE_COLORS[b.good and 1 or 3]
            t:SetColorTexture(c[1], c[2], c[3], 1)
            t:SetPoint("BOTTOMLEFT", b.x, 12)
            t:SetHeight(b.h)
            t:Show()
        end
        for i = #scale.bars + 1, #self.bars do self.bars[i]:Hide() end
        for i, m in ipairs(self.marks) do
            local o = scale.marks[i]
            m.line:SetShown(o ~= nil)
            for _, fs in ipairs({ m.price, m.name }) do fs:SetShown(o ~= nil and o.left ~= nil) end
            if o then
                m.line:SetPoint("BOTTOMLEFT", o.x, 11)
                if o.left then
                    m.price:SetText(ShortMoney(o.price))
                    m.price:SetPoint("TOP", self, "TOPLEFT", o.left + o.w / 2, 0)
                    m.name:SetText(o.name)
                    m.name:SetPoint("BOTTOM", self, "BOTTOMLEFT", o.left + o.w / 2, 0)
                end
            end
        end
    end
    f:Hide()
    return f
end

-- The browse list's rows, under the line of the filters in use
local listTop = K.NewFrame("Frame", nil, content)
listTop:SetSize(SIDE_LIST_W, 1)
local listRows = {}
BY.listRows = listRows
for i = 1, DEAL_ROWS do
    local r = ItemRow(content, SIDE_LIST_W, LIST_H - 4, NAME_ROOM)
    DealRow(r)
    r.scale = ScaleFrame(r)
    r:SetPoint("TOPLEFT", listTop, "TOPLEFT", 0, -(i - 1) * LIST_H)
    r:SetScript("OnClick", function(self)
        local result = self.index and BY.results[self.index]
        if not result or BY.OursShown() then return end
        BY.index = self.index
        BY.OpenPicked()
    end)
    -- (a deal's press buys, its auctions looked up under the mouse already,
    -- Front; let go: what the house didn't take yet. With a key held it is
    -- another's: the Wiki's)
    r:SetScript("OnMouseDown", function(self, button)
        local result = self.index and BY.results[self.index]
        if button ~= "LeftButton" or not result or not BY.OursShown() or IsModifierKeyDown() then return end
        BY.index = self.index
        dealBar.own:ClearFocus()
        DT().DropPress()
        BY.BuyDeal(result)
    end)
    r:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and BY.OursShown() then BY.MouseUp() end
    end)
    r.listed = true
    listRows[i] = r
end

local legend = IF.UI.Legend(win)

---------------------------------------------------------------------------
-- The filters (L3, the mouse's Filters button): a drawer in the categories'
-- place, the list following each tick. The D-pad moves, Cross ticks, Square
-- resets, Circle / L3 close it.
---------------------------------------------------------------------------
local FILTER_ROW, FILTER_TITLE, FILTER_GAP, FILTER_TOP = 22, 20, 8, 30
local FILTER_FOOT = 24 + 10 + 8      -- its buttons, the room under and over them

local function Radio(text, key, value)
    return { kind = "radio", text = text,
        isSelected = function() return S()[key] == value end,
        onSelect = function() S()[key] = value end }
end
local function Check(text, key)
    return { kind = "checkbox", text = text,
        isSelected = function() return S()[key] end,
        onSelect = function() S()[key] = not S()[key] end }
end

local ENTRIES = {
    { kind = "title", text = "Show only" },
    Check("Usable by me", "buyUsable"),
    Check("Up to my level", "buyMyLevel"),
    Check("What I can afford", "buyAffordable"),
    { kind = "title", text = "Quality |cff9d917a(none: any)|r" },
}
for q = 0, 5 do
    ENTRIES[#ENTRIES + 1] = { kind = "checkbox", text = QualityName(q),
        isSelected = function() return S().buyQualities[q] end,
        onSelect = function() S().buyQualities[q] = not S().buyQualities[q] or nil end }
end
for _, e in ipairs({
    { kind = "title", text = "Upgrades" },
    Radio("Don't mark", "buyUpgrades", "off"),
    Radio("Mark with an arrow", "buyUpgrades", "mark"),
    Radio("Upgrades only", "buyUpgrades", "only"),
    { kind = "title", text = "Sort by" },
    Radio("Price", "buySort", "price"),
    Radio("Price, highest first", "buySort", "priceHigh"),
    Radio("Name", "buySort", "name"),
    Radio("Required level", "buySort", "level"),
}) do ENTRIES[#ENTRIES + 1] = e end

local function Selectable(entry)
    return entry and (entry.kind == "radio" or entry.kind == "checkbox")
end

local drawer = Panel(buyPage, 0.4)
drawer:SetAllPoints(side)
drawer:Hide()
drawer.title = K.ChatText(drawer, 12, KC.dimGold)
drawer.title:SetPoint("TOP", 0, -10)

local filterRows = {}
do
    local y = FILTER_TOP
    for i, entry in ipairs(ENTRIES) do
        local row = K.NewFrame("Button", nil, drawer)
        row.index, row.entry = i, entry
        local text = row:CreateFontString(nil, "ARTWORK", Selectable(entry) and "GameFontHighlight" or "GameFontNormal")
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        text:SetText(entry.text)
        if Selectable(entry) then
            row:SetHeight(FILTER_ROW)
            row.focus = FocusStroke(row)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            local radio = entry.kind == "radio"
            local tick = row:CreateTexture(nil, "ARTWORK")
            if not Atlas(tick, radio and "common-dropdown-tickradial" or "common-dropdown-ticksquare") then
                tick:SetColorTexture(0.3, 0.3, 0.3, 0.8)
            end
            tick:SetSize(16, 16)
            tick:SetPoint("LEFT", 6, 0)
            row.check = row:CreateTexture(nil, "OVERLAY")
            if not Atlas(row.check, radio and "common-dropdown-icon-radialtick-yellow"
                or "common-dropdown-icon-checkmark-yellow") then
                row.check:SetColorTexture(1, 0.82, 0, 1)
            end
            row.check:SetSize(radio and 16 or 14, radio and 16 or 14)
            row.check:SetPoint("CENTER", tick, "CENTER", radio and 0 or 1, radio and 0 or 1)
            text:SetPoint("LEFT", tick, "RIGHT", 6, 0)
            row:SetScript("OnClick", function(self)
                BY.filterRow = self.index
                BY.PickFilter()
            end)
        else
            if i > 1 then y = y + FILTER_GAP end
            row:SetHeight(FILTER_TITLE)
            row:EnableMouse(false)
            text:SetPoint("LEFT", 4, 0)
        end
        text:SetPoint("RIGHT", -4, 0)
        row:SetPoint("TOPLEFT", 8, -y)
        row:SetPoint("RIGHT", -8, 0)
        y = y + (Selectable(entry) and FILTER_ROW or FILTER_TITLE)
        filterRows[i] = row
    end
    BY.filtersNeed = y + FILTER_FOOT
end
-- (with the mouse: its buttons along its bottom)
local filterReset = BY.Button(drawer, "Reset", function() BY.ResetFilters() end, (SIDE_W - 16 - 6) / 2)
filterReset:SetHeight(24)
filterReset:SetPoint("BOTTOMLEFT", 8, 10)
local filterDone = BY.Button(drawer, "Done", function() drawer:Hide() end, (SIDE_W - 16 - 6) / 2)
filterDone:SetHeight(24)
filterDone:SetPoint("BOTTOMRIGHT", -8, 10)

-- The drawer has the pad (with the mouse it only stands open)
local function FiltersFocused()
    return drawer:IsShown() and not Mouse()
end

-- The filters in use, for the line over the list
local function ActiveFilters()
    local s, list = S(), {}
    if s.buyUsable then list[#list + 1] = "Usable" end
    if s.buyMyLevel then list[#list + 1] = "My level" end
    if s.buyAffordable then list[#list + 1] = "Affordable" end
    if s.buyUpgrades == "only" then list[#list + 1] = "Upgrades only" end
    local qualities = {}
    for q = 0, 5 do
        if s.buyQualities[q] then qualities[#qualities + 1] = QualityName(q) end
    end
    if #qualities > 0 then list[#list + 1] = table.concat(qualities, " / ") end
    return list
end

-- Drawn as badges over the list, on up to two lines, the rows moved under
-- them (two lines and all rows still fit: LIST_ROWS leaves that room)
local CHIP_LINE = 22
local chips = {}
local function RenderChips()
    local x, line = 0, 1
    local list = ActiveFilters()
    for i, name in ipairs(list) do
        local chip = chips[i] or Badge(content, 11)
        chips[i] = chip
        chip:Set(name, "plain")
        if x > 0 and x + chip:GetWidth() > (BY.OursShown() and MAIN_W or SIDE_LIST_W) and line < 2 then x, line = 0, line + 1 end
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", x, -(line - 1) * CHIP_LINE)
        x = x + chip:GetWidth() + 6
    end
    for i = #list + 1, #chips do chips[i]:Set(nil) end
    listTop:SetPoint("TOPLEFT", 0, #list > 0 and -line * CHIP_LINE or 0)
end

-- The next selectable entry up / down from the focused one (wrapping)
local function MoveFilterFocus(step)
    local n = #ENTRIES
    local i = BY.filterRow or 0
    for _ = 1, n do
        i = i + step
        if i < 1 then i = n elseif i > n then i = 1 end
        if Selectable(ENTRIES[i]) then
            BY.filterRow = i
            return
        end
    end
end

---------------------------------------------------------------------------
-- The pages' buttons: a choice (an amount, a price), and the box along a
-- panel's bottom that says what R2 + Cross or a click does
---------------------------------------------------------------------------
-- A choice's button. b:Set(text, price, off): one line, or the text over a
-- price, scaled to stay inside its frame; off: can't be had. b:SetOn(on): the
-- picked one, filled gold
function BY.ChoiceButton(parent, height)
    local b = K.NewFrame("Button", nil, parent)
    b:SetHeight(height)
    BY.SlotArt(b)
    b.on = b:CreateTexture(nil, "ARTWORK")
    b.on:SetPoint("TOPLEFT", 3, -3)
    b.on:SetPoint("BOTTOMRIGHT", -3, 3)
    b.on:SetColorTexture(1, 0.82, 0, 0.22)
    b.on:Hide()
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.price = K.ChatText(b, 11, KC.cream2)
    b.price:SetPoint("BOTTOM", 0, 6)
    function b:Set(text, price, off)
        self.text:SetText(text)
        self.price:SetText(price or "")
        self.text:ClearAllPoints()
        self.text:SetPoint(price and "TOP" or "CENTER", 0, price and -6 or 0)
        local room = math.max(30, self:GetWidth() - 10)
        for _, line in ipairs({ self.text, self.price }) do
            if line.SetTextScale then
                line:SetTextScale(1)
                line:SetTextScale(math.min(1, room / math.max(1, line:GetStringWidth())))
            end
        end
        self:SetAlpha(off and 0.45 or 1)
    end
    function b:SetOn(on) self.on:SetShown(on and true or false) end
    return b
end

-- What the pad presses to act, before a button's words (none with the mouse)
function BY.ActKeys()
    return Mouse() and "" or (Glyph("RT") .. " + " .. Glyph("A") .. "  ")
end

-- The box that acts: box:Set(verb, extra, on) ("Sell 5", what it costs,
-- filled while R2 is held), box:SetBusy(verb) (the answer awaited, a bar
-- sweeping); box.onDown / box.onUp: the mouse's press
function BY.ActBox(parent)
    local box = K.NewFrame("Frame", nil, parent)
    box:SetHeight(34)
    BY.SlotArt(box)
    box.on = box:CreateTexture(nil, "ARTWORK", nil, 3)
    box.on:SetPoint("TOPLEFT", 3, -3)
    box.on:SetPoint("BOTTOMRIGHT", -3, 3)
    box.on:SetColorTexture(1, 0.82, 0, 0.35)
    box.on:Hide()
    box.text = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    box.text:SetPoint("CENTER")
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and self.onDown then self.onDown() end
    end)
    box:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and self.onUp then self.onUp() end
    end)
    box.sweep = box:CreateTexture(nil, "ARTWORK", nil, 3)
    box.sweep:SetColorTexture(1, 0.82, 0, 0.35)
    box.sweep:Hide()
    box:SetScript("OnUpdate", function(self)
        if not self.busy then return end
        local room = self:GetWidth() - 6
        local w = room * 0.3
        local x = ((GetTime() * 0.8) % 1) * (room + w) - w
        local l, r = math.max(0, x), math.min(room, x + w)
        self.sweep:ClearAllPoints()
        self.sweep:SetPoint("TOP", self, "TOP", 0, -3)
        self.sweep:SetPoint("BOTTOM", self, "BOTTOM", 0, 3)
        self.sweep:SetPoint("LEFT", self, "LEFT", 3 + l, 0)
        self.sweep:SetWidth(math.max(1, r - l))
    end)
    function box:SetBusy(verb)
        self.busy = true
        self.on:Hide()
        self.sweep:Show()
        self.text:SetText(verb)
    end
    function box:Set(verb, extra, on)
        self.busy = false
        self.sweep:Hide()
        self.on:SetShown(on and true or false)
        self.text:SetText(verb .. (extra and ("  |cffd8ccb0·|r  " .. extra) or ""))
    end
    return box
end

---------------------------------------------------------------------------
-- Categories
---------------------------------------------------------------------------
BY.main, BY.sub, BY.subsub = 1, 1, 1   -- 1 in the top bars: "All"
BY.index, BY.top = 1, 1
BY.results = {}

-- Ours, last (one and two up from the first), from the last scan and the
-- house browsed since (BY.Sweep) rather than a query: what is listed well
-- under what it sells for (A.Bargains), what is listed under a vendor's pay
-- (A.BelowVendor)
-- limit: the dearest unit price it buys at; none: said when none is that cheap
local OURS = {
    { name = "Bargains", list = A.Bargains, limit = A.BargainLimit, none = "No bargain any more",
        empty = "Nothing well under what it sells for: needs 3 days of prices and 5 seen sold" },
    { name = "Below vendor price", list = A.BelowVendor, limit = A.VendorLimit,
        none = "Not under a vendor's pay any more",
        empty = "Nothing under a vendor's pay in the last scan or since" },
}

local function Mains()
    local list = {}
    for _, cat in ipairs(_G.AuctionCategories or {}) do
        -- (the WoW Token has its own window)
        if not (cat.HasFlag and cat:HasFlag("WOW_TOKEN_FLAG")) then list[#list + 1] = cat end
    end
    if #list > 0 then
        for _, cat in ipairs(OURS) do list[#list + 1] = cat end
    end
    return list
end

local function Subs(cat)
    return cat and cat.subCategories or {}
end

-- The chosen categories, deepest last
local function Chosen()
    local main = Mains()[BY.main]
    local sub = BY.sub > 1 and Subs(main)[BY.sub - 1] or nil
    local subsub = sub and BY.subsub > 1 and Subs(sub)[BY.subsub - 1] or nil
    return main, sub, subsub
end

-- The search view: a term typed, the whole house searched, no categories
-- (nor our lists)
local function Searching()
    return BY.search ~= nil and BY.search ~= ""
end

-- One of ours chosen (not searching): it (else nil)
local function OursShown()
    if Searching() then return nil end
    local main = Chosen()
    return main and main.list and main or nil
end

-- How many a press buys there (nil: all that are cheap)
local function DealMost()
    local s = S()
    if s.dealAmount == "all" then return nil end
    return s.dealAmount == "own" and s.dealOwn or s.dealAmount
end

-- A deal row's: what DT.OpenDeal and DT.BuyDeal take
local function DealOf(result)
    local ours = OursShown()
    return { limit = function() return ours.limit(result.itemKey.itemID, result.version) end, most = DealMost, none = ours.none }
end

function BY.BuyDeal(result)
    DT().BuyDeal(result, DealOf(result))
end

-- The amount a press buys: the bar's i-th, own: one's own, set too
function BY.SetDealAmount(i, own)
    local s = S()
    s.dealAmount = DEALS[math.max(1, math.min(#DEALS, i))]
    if own then s.dealOwn = math.max(1, math.min(9999, own)) end
    DT().AmountChanged()
    BY.Render()
end

local function DealIndex()
    for i, v in ipairs(DEALS) do
        if v == S().dealAmount then return i end
    end
    return 1
end

-- The search ended (Circle, the box emptied, a category chosen): the
-- categories again
local function EndSearch()
    BY.search = ""
    BY.searchBox:SetText("")
end

local function Names(cat)
    local names = { "All" }
    for _, c in ipairs(Subs(cat)) do names[#names + 1] = c.name end
    return names
end

---------------------------------------------------------------------------
-- Browsing
---------------------------------------------------------------------------
local queryToken = 0
local CheckOffer

-- New offers under a vendor's pay the house's browse found, looked up
-- before it goes on (CheckOffer): their auctions known, the gone ones
-- dropped before they are looked at
BY.toCheck = {}
local CHECK_MOST = 2                 -- ponytail: a page's first few only, the browse's pace kept
local CHECK_SHOWN = 5                -- the rows shown at the first browse's start looked up, the top ones

-- One of ours made again (a scan done, the house browsed: swept), the pick
-- kept on its item. While the house is browsed or the mouse is on a row the
-- rows stay where they are: the gone ones out, new ones at the end
function BY.RemakeOurs(swept)
    local ours = OursShown()
    if not ours then return end
    local picked = BY.results[BY.index]
    local key = picked and BY.RowKey(picked)
    local had = {}
    for _, r in ipairs(BY.allResults or {}) do had[BY.RowKey(r)] = true end
    local made = ours.list()
    -- (some still to be made: again as they are, A.OnDeals; a list just opened shows those there are)
    local pending = A.DealsPending()
    if pending and not BY.filling then return end
    BY.filling = pending
    BY.searching = pending and #made == 0
    if BY.sweeping or BY.Hovering() then
        local up, kept = {}, {}
        for _, r in ipairs(made) do up[BY.RowKey(r)] = r end
        for _, r in ipairs(BY.allResults or {}) do kept[#kept + 1] = up[BY.RowKey(r)] end
        for _, r in ipairs(made) do
            if not had[BY.RowKey(r)] then kept[#kept + 1] = r end
        end
        made = kept
    end
    BY.allResults = made
    local queued = 0
    for _, r in ipairs(BY.allResults) do
        if not had[BY.RowKey(r)] then
            if swept and queued < CHECK_MOST then
                queued = queued + 1
                BY.toCheck[#BY.toCheck + 1] = r
            end
        end
    end
    BY.FilterResults()
    for i, r in ipairs(BY.results) do
        if BY.RowKey(r) == key then BY.index = i end
    end
    BY.index = math.max(1, math.min(BY.index, #BY.results))
    BY.Render()
end

A.OnDeals(function() BY.RemakeOurs(BY.swept) end)

-- Every item up, browsed again and again while one of ours is shown: their
-- lowest prices over the last full scan's (the server allows one in 15
-- minutes), what has gone since left out (A.BrowseHouse)
function BY.Sweep()
    -- (the rows shown looked up first: those gone since the last visit
    -- leave before it is through)
    if not BY.swept then
        wipe(BY.toCheck)
        for i = 1, math.min(CHECK_SHOWN, #BY.results) do BY.toCheck[i] = BY.results[i] end
    end
    local filters = {}
    for q = 0, 5 do filters[#filters + 1] = Enum.AuctionHouseFilter[QUALITY_FILTERS[q]] end
    BY.swept, BY.sweeping, BY.sweepMore, BY.backAt = true, true, false, GetTime()
    BY.nextFrom = BY.backAt
    AH.SendBrowseQuery({ searchString = "", filters = filters, minLevel = 0, maxLevel = 0,
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } } })
    A.lastQuery = "browse"
end

-- A new offer looked up (its item's search, as its screen's): gone, out of
-- the list; up, its auctions known (its screen opened before another
-- message: ready at once, A.Fresh)
function CheckOffer(r)
    local info = AH.GetItemKeyInfo(r.itemKey)
    if not (info and OursShown()) then return end
    local itemID = r.itemKey.itemID
    -- (its screen up already: searched by it)
    if DT().ItemID() == itemID then return end
    A.Search(itemID, info.isCommodity, nil, function() BY.RemakeOurs() end, not info.isCommodity and r.itemKey or nil)
end

-- A part of the house's browse in: kept, the next asked for (once the
-- server takes it, the window's OnUpdate)
-- (added: the part alone, nil for the first one)
function BY.Swept(added)
    local full = not AH.HasFullBrowseResults or AH.HasFullBrowseResults()
    A.BrowseHouse(added or AH.GetBrowseResults() or {}, full, added ~= nil)
    BY.sweeping, BY.sweepMore = not full, not full
    BY.answerAt = GetTime()
    if full then BY.passFrom = BY.nextFrom end
    BY.RemakeOurs(true)
end

local function SendQuery()
    if not A.IsOpen() then return end
    -- (an item in front, or another tab, has the house: held till it moves on)
    if A.focused() or BY.tab ~= "buy" then
        BY.queryWaiting, BY.searching = true, false
        return
    end
    -- (ours ask the server nothing: made while it is busy, with the full scan for one;
    -- its filters don't narrow them, FilterResults applies them)
    if OursShown() then
        BY.queryWaiting, BY.filling, BY.allResults = false, true, {}
        return BY.RemakeOurs()
    end
    if AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady() then
        BY.queryWaiting = true
        return
    end
    BY.queryWaiting = false
    -- (a category's browse instead: the house's left unfinished, browsed again next time)
    if BY.sweeping or BY.sweepMore then BY.swept = false end
    BY.sweeping, BY.sweepMore = false, false
    local main, sub, subsub = Chosen()
    -- (a name search: usable, level and qualities are FilterResults', so each one counts there)
    local byName = Searching()
    if byName then main, sub, subsub = nil, nil, nil end
    local cat = subsub or sub or main
    local filters = {}
    if cat and cat.implicitFilter then filters[#filters + 1] = cat.implicitFilter end
    local s = S()
    if s.buyUsable and not byName then filters[#filters + 1] = Enum.AuctionHouseFilter.UsableOnly end
    -- (none ticked, or a name search: every quality, as the game's own window sends by default)
    local any = byName or next(s.buyQualities) == nil
    for q = 0, 5 do
        if any or s.buyQualities[q] then filters[#filters + 1] = Enum.AuctionHouseFilter[QUALITY_FILTERS[q]] end
    end
    local sorts = s.buySort == "name"
        and { { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false },
            { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
        or { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = s.buySort == "priceHigh" },
            { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false } }
    AH.SendBrowseQuery({
        searchString = BY.search or "", sorts = sorts, filters = filters,
        itemClassFilters = cat and cat.filters or nil,
        minLevel = 0, maxLevel = not byName and s.buyMyLevel and UnitLevel("player") or 0,
    })
    A.lastQuery = "browse"
    BY.searching = true
    BY.Render()
end

-- After the categories settle; keep: the same list again (after buying), its place kept
function BY.Query(keep)
    -- (a list asked for: the item's screen gives the house up)
    if not keep then BY.detailFocus = false end
    BY.queryWaiting, BY.filling = false, false
    if not keep and Item() and Item().deal then DT().Close(true) end
    if not keep then BY.results, BY.allResults, BY.index, BY.top = {}, {}, 1, 1 end
    BY.searching = true
    queryToken = queryToken + 1
    local token = queryToken
    C_Timer.After(QUERY_DELAY, function()
        if token == queryToken and win:IsShown() then SendQuery() end
    end)
    BY.Render()
end

function BY.SetMain(i)
    local n = #Mains()
    if n == 0 then return end
    if Searching() then EndSearch() end
    BY.main = (i - 1) % n + 1
    BY.sub, BY.subsub = 1, 1
    BY.Query()
end

function BY.SetSub(i)
    local names = Names((Chosen()))
    BY.sub = (i - 1) % #names + 1
    BY.subsub = 1
    BY.Query()
end

function BY.SetSubSub(i)
    local _, sub = Chosen()
    local names = Names(sub)
    if #names <= 1 then return end
    BY.subsub = (i - 1) % #names + 1
    BY.Query()
end

-- What is shown of what came: with "Upgrades only", the upgrades (those
-- not known yet join as their data come)
-- Our lists' items by the filters the server applies to its browse:
-- "Usable only", "Up to my level", the qualities ticked (one not known
-- yet stays). Usable: its tooltip read once a session
local usable = {}
local function OwnFiltered(all)
    local s = S()
    local any = next(s.buyQualities) == nil
    if not (s.buyUsable or s.buyMyLevel or not any) then return all end
    local level, info = UnitLevel("player") or 1, C_Item and C_Item.GetItemInfo or GetItemInfo
    local found = {}
    for _, result in ipairs(all) do
        local id = result.itemKey.itemID
        local _, _, quality, _, minLevel = info(id)
        local keep = not (s.buyMyLevel and minLevel and minLevel > level)
            and (any or quality == nil or s.buyQualities[quality])
        if keep and s.buyUsable and quality ~= nil then
            if usable[id] == nil then usable[id] = IF.Upgrades.Usable("item:" .. id) end
            keep = usable[id]
        end
        if keep then found[#found + 1] = result end
    end
    return found
end

function BY.FilterResults()
    local all = BY.allResults or {}
    local ours = OursShown()
    if ours or Searching() then all = OwnFiltered(all) end
    local below = ours and ours.list == A.BelowVendor
    local money = S().buyAffordable and GetMoney()
    if below then
        -- (the gains again: those of what the gold pays for with "Affordable only")
        for _, result in ipairs(all) do result.gain, result.units = A.VendorGain(result, money) end
    end
    if money then
        local found, least = {}, S().belowMin
        for _, result in ipairs(all) do
            local keep = (result.minPrice or 0) <= money
            if below then keep = result.gain > 0 and result.gain >= least end
            if keep then found[#found + 1] = result end
        end
        all = found
    end
    local list = all
    if S().buyUpgrades == "only" then
        list = {}
        for _, result in ipairs(all) do
            if BY.GroupUpgrade(result.itemKey) then list[#list + 1] = result end
        end
    end
    local Rank
    if S().buySort == "level" then
        -- (by the item's required level, the server's order kept within one; those
        -- not known yet last, sorted in as their data come)
        Rank = function(result) return MinLevel(result.itemKey.itemID) or 999 end
    elseif below and money and not (BY.sweeping or BY.Hovering()) then
        -- (A.BelowVendor's order is by the gains without the gold; RemakeOurs keeps the order)
        Rank = function(result) return -A.VendorRank(result) end
    end
    if Rank then
        -- (the picked one kept)
        local picked = BY.results and BY.results[BY.index]
        local rank, ordered = {}, {}
        for i, result in ipairs(list) do
            ordered[i] = result
            rank[result] = { Rank(result), i }
        end
        table.sort(ordered, function(a, b)
            local ra, rb = rank[a], rank[b]
            if ra[1] ~= rb[1] then return ra[1] < rb[1] end
            return ra[2] < rb[2]
        end)
        list = ordered
        if picked then
            for i, result in ipairs(list) do
                if result == picked then
                    BY.index = i
                    break
                end
            end
        end
    end
    BY.results = list
end

-- Only upgrades or a name's filters, and few among what came: the rest asked for
-- (also once item data has come and the filters have hidden more)
local function AskMoreIfShort()
    if (S().buyUpgrades == "only" or Searching()) and #BY.results < LIST_ROWS and AH.HasFullBrowseResults
        and not AH.HasFullBrowseResults() and not A.focused() then
        AH.RequestMoreBrowseResults()
        A.lastQuery = "browse"
    end
end

local function ResultsIn(added)
    if BY.sweeping then
        return BY.Swept(added)
    end
    -- (the client's own browse, a purchase's refresh: not this list's)
    if OursShown() then return end
    BY.allResults = AH.GetBrowseResults() or {}
    -- (each one's lowest kept: the tooltip and the Sell tab know it too)
    A.RecordBrowse(BY.allResults)
    BY.FilterResults()
    BY.searching = false
    AskMoreIfShort()
    BY.Render()
end

-- Near the end of what has come: the next part asked for (at: the row
-- reached, the pick's or the wheel's)
local function MoreIfNeeded(at)
    if (at or BY.index) > #BY.results - 10 and not OursShown() and AH.HasFullBrowseResults
        and not AH.HasFullBrowseResults() then
        -- (with only upgrades shown, few of what came may show)
        AH.RequestMoreBrowseResults()
        A.lastQuery = "browse"
    end
end

local function KeyInfo(result)
    return result and AH.GetItemKeyInfo(result.itemKey)
end


---------------------------------------------------------------------------
-- The versions listed: a group (one item key) can hold auctions of the
-- same item with different stats (random "of the ..." suffixes). Each
-- auction's own tooltip (its link) gives its lines that make it what it
-- is: + stats, Equip / Use / Chance on hit; auctions with the same
-- lines are one version, at its lowest price, with how many are up.
---------------------------------------------------------------------------
local MAX_VERSIONS = 6
local versionCache = {}   -- key string (KeyString) -> { versions, pending }

local function KeyString(key)
    return key.itemID .. ":" .. (key.itemLevel or 0) .. ":" .. (key.itemSuffix or 0)
end

-- A row's: a bargain's version of gear is a row of its own (A.Bargains)
function BY.RowKey(result)
    return KeyString(result.itemKey) .. ":" .. (result.version or "")
end

-- An item's row from its listings now (a search's, a buy's refresh): its
-- lowest and how many up, the row gone with none (ours: made again instead)
function BY.SyncRow(itemKey, listings)
    if OursShown() or not listings then return end
    local key = KeyString(itemKey)
    for i, r in ipairs(BY.allResults or {}) do
        if KeyString(r.itemKey) == key then
            if #listings == 0 then
                table.remove(BY.allResults, i)
                BY.FilterResults()
            else
                local n = 0
                for _, l in ipairs(listings) do n = n + l.count end
                r.minPrice, r.totalQuantity = listings[1].unit, n
            end
            return
        end
    end
end

local TRIGGERS = {}
for _, g in ipairs({ "ITEM_SPELL_TRIGGER_ONEQUIP", "ITEM_SPELL_TRIGGER_ONUSE", "ITEM_SPELL_TRIGGER_ONPROC" }) do
    if _G[g] then TRIGGERS[#TRIGGERS + 1] = _G[g] end
end

-- The lines that tell one version from another, or nil (not loaded yet)
local function VersionLines(link)
    local tips = C_TooltipInfo
    if not (tips and tips.GetHyperlink) then return nil end
    local ok, data = pcall(tips.GetHyperlink, link)
    if not ok or not data or not data.lines or #data.lines < 2 then return nil end
    local lines = {}
    for i = 2, #data.lines do
        local text = data.lines[i].leftText
        if text and text ~= "" then
            local keep = text:match("^[%+%-]%d")
            for _, trigger in ipairs(TRIGGERS) do
                if text:sub(1, #trigger) == trigger then keep = true end
            end
            if keep then lines[#lines + 1] = text end
        end
    end
    return lines
end

local function Versions(listings)
    local byLines, list, pending = {}, {}, false
    for _, l in ipairs(listings or {}) do
        local lines = l.link and VersionLines(l.link)
        if l.link and not lines then pending = true end
        if lines then
            local sig = table.concat(lines, "|")
            local v = byLines[sig]
            if not v then
                v = { lines = lines, price = math.huge, count = 0 }
                byLines[sig] = v
                list[#list + 1] = v
            end
            v.price = math.min(v.price, l.total or l.unit * l.count)
            v.count = v.count + l.count
        end
    end
    table.sort(list, function(a, b) return a.price < b.price end)
    return { versions = list, pending = pending }
end

local function AddVersions(key)
    local c = versionCache[KeyString(key)]
    if not c then return end
    local versions = c.versions
    if #versions == 0 then
        if c.pending then GameTooltip:AddLine("Loading the versions listed...", 0.6, 0.55, 0.45) end
        return
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(#versions == 1 and "Listed: 1 version" or ("Listed: " .. #versions .. " versions"), 0.79, 0.64, 0.35)
    for i, v in ipairs(versions) do
        if i > MAX_VERSIONS then
            GameTooltip:AddLine("and " .. (#versions - MAX_VERSIONS) .. " more", 0.6, 0.55, 0.45)
            break
        end
        GameTooltip:AddDoubleLine(" ", A.Money(v.price) .. (v.count > 1 and ("  |cff9d917a(" .. v.count .. ")|r") or ""),
            1, 1, 1, 1, 1, 1)
        if #v.lines == 0 then
            GameTooltip:AddLine("   no extra stats", 0.6, 0.55, 0.45)
        end
        for _, line in ipairs(v.lines) do
            GameTooltip:AddLine("   " .. line, 0.4, 0.9, 0.4, true)
        end
    end
end

local function KeepVersions(key, listings)
    local c = Versions(listings)
    c.listings = listings
    versionCache[KeyString(key)] = c
end

-- A group's upgrade: its best listed version (once its auctions were looked
-- up: gear with random stats, whose plain item has none), else its plain
-- item. Returns upgrade, gain, needLevel.
function BY.GroupUpgrade(itemKey)
    if S().buyUpgrades == "off" then return false end
    local UP = IF.Upgrades
    local c = versionCache[KeyString(itemKey)]
    local best, bestGain, bestNeed = false, nil, nil
    for _, l in ipairs(c and c.listings or {}) do
        if l.link and UP.IsUpgrade(l.link, nil, nil, true) then
            local gain, need = UP.Gain(l.link, nil, nil, true)
            if not best or (gain or 0) > (bestGain or 0) then best, bestGain, bestNeed = true, gain, need end
        end
    end
    if best then return true, bestGain, bestNeed end
    if UP.IsUpgradeKey(itemKey) then return true, UP.GainKey(itemKey) end
    return false
end

-- Why the picked one is an upgrade or not (/if upgrade): an item's
-- picked auction, else the group's plain item
function BY.Explain()
    if not win:IsShown() or BY.tab ~= "buy" then
        return IF.Print("open the auction house's Buy tab and pick an item first.")
    end
    local picked = DT().Picked()
    local link = picked and picked.link
    local result = BY.results[BY.index]
    if not link and result then link = select(2, (C_Item and C_Item.GetItemInfo or GetItemInfo)(result.itemKey.itemID)) end
    if not link then return IF.Print("no item picked (or its data not loaded yet).") end
    IF.Print("upgrade? " .. link)
    for _, line in ipairs(IF.Upgrades.Explain(link, true)) do IF.Print("  " .. line) end
end

-- Item data come in: the versions still loading worked out again
local function VersionsLoaded()
    local changed = false
    for k, c in pairs(versionCache) do
        if c.pending then
            local again = Versions(c.listings)
            again.listings = c.listings
            versionCache[k] = again
            changed = true
        end
    end
    if changed then BY.Tip() end
end

-- Where tooltips go: under the tabs down the window's right
local sideTabs                   -- (the tabs, made below)
function BY.PlaceTip()
    GameTooltip:ClearAllPoints()
    local last = sideTabs and sideTabs:Last(#BY.TABS)
    if last and last:IsShown() then
        GameTooltip:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 2, -12)
    else
        GameTooltip:SetPoint("TOPLEFT", win, "TOPRIGHT", 52, 0)
    end
end

-- Tooltips show as the bag window's do: the game's own setting (CVar
-- GamepadDisableTooltips), which R3 turns on and off here too
function BY.TipsOff()
    -- (with the mouse: always on, as the game's own)
    if Mouse() then return false end
    local get = C_CVar and C_CVar.GetCVarBool or GetCVarBool
    return get and get("GamepadDisableTooltips") or false
end

-- R3's round: no tooltip, short, details (the Auction tab's Tooltip details)
function BY.ToggleTips()
    local set, S = C_CVar and C_CVar.SetCVar or SetCVar, A.Settings()
    if BY.TipsOff() then
        if set then set("GamepadDisableTooltips", "0") end
        S.tooltipDetails = false
    elseif not S.tooltipDetails then
        S.tooltipDetails = true
    else
        S.tooltipDetails = false
        if set then set("GamepadDisableTooltips", "1") end
    end
end

-- A tooltip with no room right of the window (the game pushes it back over
-- the window): left of the window, if it fits there -> moved
local function FitTip()
    local left, edge, winLeft = GameTooltip:GetLeft(), win:GetRight(), win:GetLeft()
    if not (left and edge and winLeft) or left >= edge - 1 or winLeft < GameTooltip:GetWidth() + 8 then return false end
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPRIGHT", win, "TOPLEFT", -8, 0)
    return true
end

-- What is worn in its place, beside the tooltip (gear: the game's own
-- comparison), else no comparison left from before. The game puts it on
-- the side with more room (left: over the window): moved to the
-- tooltip's right, or under it when the screen ends first.
function BY.Compare()
    local moved = FitTip()
    local tips = {}
    for _, tip in ipairs({ _G.ShoppingTooltip1, _G.ShoppingTooltip2 }) do
        if tip then tips[#tips + 1] = tip end
    end
    if not (GameTooltip_ShowCompareItem and pcall(GameTooltip_ShowCompareItem, GameTooltip)) then
        for _, tip in ipairs(tips) do tip:Hide() end
        return
    end
    local shown, width = {}, 0
    -- (the game shows the second first, the first beside it: worn order)
    for _, tip in ipairs(tips) do
        if tip:IsShown() then
            shown[#shown + 1] = tip
            width = width + tip:GetWidth()
        end
    end
    if #shown == 0 then return end
    local right = GameTooltip:GetRight() or 0
    local fits = not moved and right + width <= GetScreenWidth()
    for i, tip in ipairs(shown) do
        tip:ClearAllPoints()
        if i == 1 then
            if fits then
                tip:SetPoint("TOPLEFT", GameTooltip, "TOPRIGHT", 2, 0)
            else
                tip:SetPoint("TOPLEFT", GameTooltip, "BOTTOMLEFT", 0, -2)
            end
        else
            tip:SetPoint("TOPLEFT", shown[i - 1], "TOPRIGHT", 2, 0)
        end
    end
end

-- The tooltip, beside the window: the picked group (its item key), or in an
-- item the auction picked (its own link: its exact stats)
local function ItemKeyTip(key)
    if GameTooltip.SetItemKey then
        local required = AH.GetItemKeyRequiredLevel and AH.GetItemKeyRequiredLevel(key)
        GameTooltip:SetItemKey(key.itemID, key.itemLevel, key.itemSuffix, required)
    else
        GameTooltip:SetItemByID(key.itemID)
    end
end

local function ChanceText(r) return math.min(99, math.floor(r.chance * 100 + 0.5)) .. "%" end

-- A row's: a version's own stats, else the group and its versions; a bargain's numbers, of all its cheap ones
local function RowTip(result)
    if result.version then
        GameTooltip:SetHyperlink(A.VersionLink(result.itemKey.itemID, result.version))
    else
        ItemKeyTip(result.itemKey)
        AddVersions(result.itemKey)
    end
    if not (OursShown() and result.chance) then return end
    local _, cost = A.Cheap(result.under, math.huge, math.huge, math.huge)
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Chance to sell in a day", ChanceText(result), 0.79, 0.64, 0.35, 1, 1, 1)
    GameTooltip:AddDoubleLine("Expected gain", A.Money(result.expected), 0.79, 0.64, 0.35, 1, 1, 1)
    GameTooltip:AddDoubleLine("Gain if all sell", ("%s (%+d%%)"):format(A.Money(result.gain), result.gain / cost * 100),
        0.79, 0.64, 0.35, 1, 1, 1)
    GameTooltip:AddDoubleLine("Cheap ones up", result.totalQuantity, 0.79, 0.64, 0.35, 1, 1, 1)
    GameTooltip:AddDoubleLine("Sold in 14 days", result.soldUnits, 0.79, 0.64, 0.35, 1, 1, 1)
end

function BY.Tip()
    if BY.Hovering() then return end
    local tipOwner = GameTooltip:GetOwner() == win
    local result = BY.results[BY.index]
    local D = Item()
    if not win:IsShown() or FiltersFocused() or (not D and not result) or BY.TipsOff() then
        if tipOwner then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(win, "ANCHOR_NONE")
    BY.PlaceTip()
    if D then
        local auction = DT().Picked()
        if auction and auction.link then
            GameTooltip:SetHyperlink(auction.link)
        elseif D.commodity then
            GameTooltip:SetItemByID(D.itemID)
        else
            ItemKeyTip(D.result.itemKey)
        end
    else
        RowTip(result)
    end
    GameTooltip:Show()
    BY.Compare()
end

-- Gear picked in the list for a moment: its auctions looked up quietly,
-- for its possible stats
local PREFETCH_AFTER = 0.6
local prefetched = {}

local function Prefetch(now)
    local result = not Item() and not BY.searching and BY.results[BY.index]
    if not result then
        BY.restingOn = nil
        return
    end
    local key = KeyString(result.itemKey)
    if BY.restingOn ~= key then
        BY.restingOn, BY.restingSince = key, now
        return
    end
    if prefetched[key] or now - BY.restingSince < PREFETCH_AFTER or not A.Quiet() then return end
    local info = KeyInfo(result)
    if not info or info.isCommodity or not info.isEquipment then return end
    prefetched[key] = true
    local itemKey = result.itemKey
    A.Search(itemKey.itemID, false, nil, function(listings)
        if listings then
            KeepVersions(itemKey, listings)
            -- (its badges from its versions now; its tooltip too)
            BY.FilterResults()
            BY.Render()
        else
            prefetched[key] = nil
        end
    end, itemKey)
end

-- A deal's row in front looked up without its screen and kept live, so a
-- press buys at once (DT.OpenDeal); result nil: none. deal(result): its limit
function BY.InFront(result, deal, now)
    local D = Item()
    if D and not D.deal then return DT().Close() end
    if DT().Busy() then return end
    if not result then
        BY.previewOn = nil
        if D then DT().Close() end
        return
    end
    local key = BY.RowKey(result)
    if D and BY.RowKey(D.result) == key then return end
    if BY.previewOn ~= key then BY.previewOn, BY.previewSince = key, now end
    if now - BY.previewSince < DEAL_AFTER then return end
    DT().OpenDeal(result, deal(result))
end

-- In a deal list: the mouse's row, the pad's pick; none with the mouse off
-- the rows (the house's browse goes at full pace)
local function Front(now)
    local row = BY.hover
    local result
    if not Mouse() then
        result = BY.results[BY.index]
    elseif BY.Hovering() and row.listed then
        result = BY.results[row.index]
    end
    BY.InFront(result, DealOf, now)
end

-- Where the item's screen goes on the Buy tab: beside the list
local function PlaceDetail()
    local detail = DT().frame
    if detail:GetParent() ~= buyPage then return end
    detail:ClearAllPoints()
    detail:SetPoint("TOPLEFT", content, "TOPLEFT", SIDE_LIST_W + 10, 0)
    detail:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT")
end

-- The list view: a moment's rest on an item, its screen beside the list
-- (searched); the one shown before closed
local function Preview(now)
    if BY.detailFocus then
        BY.previewOn = nil
        return
    end
    local result = BY.results[BY.index]
    local D = Item()
    if not result then
        -- (nothing listed now: the one shown before closed)
        BY.previewOn = nil
        if D and not BY.searching then DT().Close() end
        return
    end
    local key = KeyString(result.itemKey)
    if D and KeyString(D.result.itemKey) == key then return end
    if BY.previewOn ~= key then
        BY.previewOn, BY.previewSince = key, now
        return
    end
    if now - BY.previewSince < PREVIEW_AFTER then return end
    if D then DT().Close() end
    DT().OpenResult(result)
    BY.Render()
end


---------------------------------------------------------------------------
-- The mouse: the wheel over each list, the rows' tooltips, a search box
-- over the categories
---------------------------------------------------------------------------
do
    -- (the wheel scrolls the results, the pick left where it is)
    local function ScrollResults(dir)
        local n = #BY.results
        if n == 0 then return end
        BY.freeTop = true
        BY.top = math.max(1, math.min(math.max(1, n - (OursShown() and DEAL_ROWS or LIST_ROWS) + 1), BY.top + dir))
        MoreIfNeeded(BY.top + LIST_ROWS - 1)
        BY.Render()
    end
    local list = { content }
    for _, r in ipairs(listRows) do list[#list + 1] = r end
    BY.Wheel(list, ScrollResults)
    local sides = { side }
    for _, r in ipairs(sideRows) do sides[#sides + 1] = r end
    BY.Wheel(sides, function(dir) BY.SetMain(BY.main + dir) end)
    BY.Wheel({ bar2 }, function(dir) BY.SetSub(BY.sub + dir) end)
    BY.Wheel({ bar3 }, function(dir) BY.SetSubSub(BY.subsub + dir) end)

    for _, r in ipairs(listRows) do
        BY.Hover(r, function(self)
            local result = self.index and BY.results[self.index]
            if not result then return false end
            RowTip(result)
        end)
    end

    -- The search box, where the categories' title is: what's typed looked
    -- up (in the chosen category) a moment after
    local ok, box = pcall(K.NewFrame, "EditBox", "ImprovedForeverAuctionSearch", side, "SearchBoxTemplate")
    if not ok then box = K.NewFrame("EditBox", "ImprovedForeverAuctionSearch", side, "InputBoxTemplate") end
    box:SetSize(SIDE_W - 28, 20)
    box:SetPoint("TOP", 2, -6)
    box:SetAutoFocus(false)
    box.apply = function(text)
        text = strtrim(text or "")
        if text == (BY.search or "") then return end
        BY.search = text
        BY.Query()
    end
    box:HookScript("OnTextChanged", function(self) self.apply(self:GetText()) end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:Hide()
    BY.searchBox = box
end

BY.TypeInto = IF.UI.TypeInto

-- Select in the list: its search
function BY.Search()
    BY.TypeInto(BY.searchBox, BY.search)
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function RenderSide()
    local mains = Mains()
    -- (with the mouse, or the pad without the keyboard: the search box in its place)
    local box = Mouse() or not IF.UI.Keyboard()
    sideTitle:SetText(box and ""
        or Searching() and (Glyph("BACK", 18) .. " |cffd8ccb0\"" .. BY.search .. "\"|r")
        or (Glyph("LS", 18) .. " Category"))
    BY.searchBox:SetShown(box)
    local top = math.max(1, math.min(BY.main - math.floor(SIDE_ROWS / 2), #mains - SIDE_ROWS + 1))
    local fr, fg, fb = FocusColor()
    for i, r in ipairs(sideRows) do
        local index = top + i - 1
        local cat = mains[index]
        r:SetShown(cat ~= nil)
        if cat then
            r.index = index
            local on = index == BY.main and not Searching()
            r.text:SetText(cat.name)
            r.text:SetTextColor(on and 1 or 0.8, on and 0.95 or 0.74, on and 0.8 or 0.6)
            r.focus:SetShown(on)
            r.focus:SetVertexColor(fr, fg, fb)
        end
    end
end

local function RenderFilters()
    local pad = not Mouse()
    drawer.title:SetText((pad and (Glyph("LS", 18) .. " ") or "") .. "Filters")
    for i, row in ipairs(filterRows) do
        if Selectable(row.entry) then
            row.check:SetShown(row.entry.isSelected() and true or false)
            row.focus:Light(pad and i == BY.filterRow)
        end
    end
    filterReset:SetShown(not pad)
    filterDone:SetShown(not pad)
end

-- Those of its arguments that are a text
local function Texts(...)
    local list = {}
    for i = 1, select("#", ...) do
        local text = select(i, ...)
        if text then list[#list + 1] = text end
    end
    return list
end

-- The page laid out: a deal list, or the categories' with an item's screen beside it
local function PlaceList()
    local up = OursShown() and DEAL_UP or 0
    status:ClearAllPoints()
    status:SetPoint("TOPLEFT", buyPage, "TOPLEFT", MAIN_X + 4, -100 + up)
    age:ClearAllPoints()
    age:SetPoint("TOPRIGHT", buyPage, "TOPLEFT", MAIN_X + MAIN_W - 4, -100 + up)
    status:SetPoint("TOPRIGHT", age, "TOPLEFT", -12, 0)
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", buyPage, "TOPLEFT", MAIN_X, CONTENT_TOP + up)
    content:SetHeight(CONTENT_H + up)
    dealBar:SetShown(up > 0)
    if up == 0 then return end
    local s, names = S(), {}
    for i, v in ipairs(DEALS) do names[i] = v == "all" and "All cheap ones" or v == "own" and "Own: " .. s.dealOwn or tostring(v) end
    dealBar:Render(names, DealIndex())
    dealBar.own:SetShown(Mouse() and s.dealAmount == "own")
    if not dealBar.own:HasFocus() then dealBar.own:SetText(s.dealOwn) end
end

-- A search's text as the line over the list shows it: its first 40 characters
-- (whole UTF-8 ones), then "..."
local SEARCH_SHOWN = 40
local function ShortSearch(text)
    local chars = {}
    for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = char end
    if #chars <= SEARCH_SHOWN then return text end
    return table.concat(chars, "", 1, SEARCH_SHOWN) .. "..."
end

local function RenderResults()
    local results = BY.results
    local n = #results
    local ours = OursShown()
    local per = ours and DEAL_ROWS or LIST_ROWS
    -- (a name search whose filters hide some of what the server sent)
    local total = #(BY.allResults or {})
    local hidden = Searching() and n < total
    BY.index = math.max(1, math.min(BY.index, math.max(1, n)))
    -- Scrolled keeping the picked one in view (unless the wheel scrolled it)
    if not BY.freeTop then
        if BY.index < BY.top then BY.top = BY.index end
        if BY.index > BY.top + per - 1 then BY.top = BY.index - per + 1 end
    end
    BY.top = math.max(1, math.min(BY.top, math.max(1, n - per + 1)))
    emptyText:SetShown(n == 0)
    emptyText:SetText(BY.searching and "Searching..."
        or hidden and n == 0 and "Hidden by your filters"
        or ours and (A.Stats() == 0 and "Nothing scanned yet" or ours.empty)
        or "Nothing listed here")
    local fr, fg, fb = FocusColor()
    -- (a row shown again stays shown: hidden in between, its cursor's
    -- intro played anew at every redraw)
    local D = Item()
    local mine = ours and ours.list == A.Bargains and A.Mine()
    for i, f in ipairs(listRows) do
        local index = BY.top + i - 1
        local result = i <= per and results[index]
        if result then
            f.index = index
            f:SetWidth(ours and MAIN_W or SIDE_LIST_W)
            local info = KeyInfo(result)
            -- (a version: with its suffix, once the client has its data)
            local name = result.version and (C_Item.GetItemInfo(A.VersionLink(result.itemKey.itemID, result.version)))
                or info and info.itemName or "..."
            local price = result.minPrice
            local upgrade, gain, needLevel = BY.GroupUpgrade(result.itemKey)
            -- (no "New" badge: only a gain's percent)
            local gainText, gainColor
            if gain then gainText, gainColor = GainBadge(upgrade, gain, needLevel) end
            local level = ReqLevel(result.itemKey.itemID, true)
            local line
            if ours then
                -- (what a press buys: the units at its prices, A.Cheap; with too little money for one, all of them)
                local most = not result.stacks and 1 or DealMost()
                local units, cost = A.Cheap(result.under, math.huge, most, GetMoney())
                local poor = units == 0
                if poor then units, cost = A.Cheap(result.under, math.huge, most, math.huge) end
                local busy = D and D.deal and DT().Busy() and BY.RowKey(D.result) == BY.RowKey(result)
                local gain = result.sell and result.sell * units - cost or A.ExpectedGain(result, units, cost)
                f:SetBuy(busy and "Buying..." or poor and "Not enough money"
                    or "Buy " .. units .. "  |cffd8ccb0·|r  " .. A.Money(cost), poor,
                    (gain < 0 and "|cffff5f5f-" or "|cff5fd35f+") .. ShortMoney(math.abs(gain)) .. "|r",
                    result.sell and ("%+d%%"):format(gain / cost * 100) or ChanceText(result),
                    result.sell and "Buy " .. ShortMoney(price) .. "  ›  Vendor " .. ShortMoney(result.sell) or result)
                if result.sell then
                    line = Texts(result.totalQuantity .. " up", level)
                else
                    -- (the most important first: the last ones go where there is no room)
                    local most = A.ResaleGain(result, units, cost)
                    local id = result.itemKey.itemID
                    local have = mine and mine[result.version and id .. ":" .. result.version or id]
                    line = Texts(("max +%s (%+d%%)"):format(ShortMoney(most), most / cost * 100),
                        have and "|cffffd100you have " .. have .. "|r", result.soldUnits .. " sold")
                end
            else
                f:SetBuy(nil)
                line = Texts(result.totalQuantity .. " up", level, A.TrendText(result.itemKey.itemID, true))
            end
            f:Fill({
                icon = info and info.iconFileID, quality = info and info.quality,
                name = name, upgrade = upgrade,
                price = not ours and (price and price > 0 and A.Money(price) or "bid only") or nil,
                line = not ours and table.concat(line, "  ·  ") or nil, parts = ours and line or nil,
                gain = gainText and { gainText, gainColor },
                deal = not ours and (VendorBadge(result) or BargainBadge(result)) or nil,
            })
            -- (dimmed only under the filters: the item's screen gone into
            -- keeps its row bright)
            f.focus:SetShown(index == BY.index)
            f.focus:SetVertexColor(fr, fg, fb)
            f.focus:SetAlpha(FiltersFocused() and 0.4 or 1)
            f:Show()
        else
            f:Hide()
        end
    end
    local main, sub, subsub = Chosen()
    local path = (main and main.name or "") .. (sub and (" › " .. sub.name) or "") .. (subsub and (" › " .. subsub.name) or "")
    RenderChips()
    if Searching() then path = "Search |cffd8ccb0\"" .. ShortSearch(BY.search) .. "\"|r in all categories" end
    local count = n .. (BY.filling and " found so far" or " found")
    if hidden then
        count = n .. " of " .. total .. (AH.HasFullBrowseResults and not AH.HasFullBrowseResults() and "+" or "") .. " shown (filters)"
    end
    if ours and ours.list == A.BelowVendor then
        count = count .. (S().belowSort == "percent" and ", biggest return first" or ", biggest gain first")
    end
    statusBase = path .. "   ·   " .. (BY.searching and "searching..." or count)
        .. (ours and ("   ·   " .. (A.Scanning() and "scanning"
            or "|cffd8ccb0checking the whole house all the time|r")) or "")
    ShowStatus()
end


-- For the other pages: the window's parts and looks
BY.Glyph, BY.Panel, BY.FocusStroke, BY.ItemIcon, BY.FocusColor, BY.Atlas =
    Glyph, Panel, FocusStroke, ItemIcon, FocusColor, Atlas
BY.ItemRow = ItemRow
BY.W, BY.H = W, H
-- (for the item's screen, AuctionDetail.lua)
BY.buyPage, BY.content = buyPage, content
BY.KeepVersions, BY.OursShown, BY.GainBadge, BY.ReqLevel = KeepVersions, OursShown, GainBadge, ReqLevel
function BY.IsShown() return win:IsShown() end
function BY.Tab() return BY.tab end

---------------------------------------------------------------------------
-- The tabs down the window's right: the game's side tabs (as the
-- character window's), the right stick's glyph above them (up / down
-- moves through them)
---------------------------------------------------------------------------
local function CurrentPage()
    for _, t in ipairs(BY.TABS) do
        if t.key == BY.tab and t.key ~= "buy" then return t end
    end
end

sideTabs = IF.UI.SideTabs(win, function(key) BY.SetTab(key) end)

local function RenderTabs()
    sideTabs:Render(BY.TABS, BY.tab)
end

-- The legend: a page's buttons, then the right stick for the tabs (with
-- the mouse: no legend, as the game's mouse windows; the buttons, mouse,
-- in the window's bottom band instead, at its right; the Wiki by Alt +
-- click, as everywhere)
local mouseBar = K.NewFrame("Frame", nil, win)
mouseBar:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -16, 6)
mouseBar:SetSize(1, 26)
mouseBar.buttons = {}

local function SetMouseBar(list)
    local x = 0
    for i, def in ipairs(list) do
        local b = mouseBar.buttons[i]
        if not b then
            b = BY.Button(mouseBar, "", function() end)
            b:SetHeight(26)
            b:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
            mouseBar.buttons[i] = b
        end
        b.fn = def[2]
        b:SetText(def[1])
        b:SetWidth(math.max(96, b:GetFontString():GetStringWidth() + 28))
        b:ClearAllPoints()
        b:SetPoint("LEFT", mouseBar, "LEFT", x, 0)
        b:Show()
        x = x + b:GetWidth() + 8
    end
    for i = #list + 1, #mouseBar.buttons do mouseBar.buttons[i]:Hide() end
    mouseBar:SetWidth(math.max(1, x - 8))
end

local function SetHints(text, mouseList)
    local mouse = Mouse()
    legend:SetShown(not mouse)
    mouseBar:SetShown(mouse)
    local details = A.Settings().tooltipDetails
    if mouse then
        -- (the mouse's tooltips are always on: short or details)
        local list = { unpack(mouseList or {}) }
        list[#list + 1] = { details and "Short tooltip" or "Tooltip details", function()
            A.Settings().tooltipDetails = not details
            BY.Render()
        end }
        return SetMouseBar(list)
    end
    local nextTip = BY.TipsOff() and "Tooltip" or details and "No tooltip" or "Details"
    legend:SetText(text .. "   " .. Glyph("RS") .. " Tabs (tilt) / " .. nextTip .. " (click)"
        .. ((IF.Wiki and IF.Wiki.Settings().enabled) and " / Hold to Open Wiki" or ""))
end

function BY.SetTab(key)
    if key == BY.tab then return end
    local old = CurrentPage()
    if old then old.Hide() else buyPage:Hide() end
    if GameTooltip:GetOwner() == win then GameTooltip:Hide() end
    BY.tab, BY.held = key, nil
    -- (a list the watchlist's request cut short: loaded again, below)
    local again = key == "buy" and BY.stale
    if again then
        BY.stale, BY.swept, BY.sweeping, BY.sweepMore, BY.searching, BY.filling = false, false, false, false, false, false
    end
    -- (an item's screen open: closed, back home)
    DT().Close(true)
    DT().Home()
    local page = CurrentPage()
    -- (a page may want the window wider: the Tasks tab's three columns)
    win:SetWidth(page and page.width or W)
    if page then
        if not page.frame then page.frame = page.Build(win) end
        page.Show()
    else
        buyPage:Show()
    end
    PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
    BY.Render()
    if again then BY.Query() end
end

-- dir: 1 the tab below, -1 the one above (round from the ends)
function BY.StepTab(dir)
    local n = #BY.TABS
    for i, t in ipairs(BY.TABS) do
        if t.key == BY.tab then return BY.SetTab(BY.TABS[(i - 1 + dir) % n + 1].key) end
    end
end


-- The item in front (R3 held: its Wiki page, Wiki.lua): a page's own
-- (its FocusedItem), else the item's screen open, else the picked result
function BY.FocusedItem()
    local page = CurrentPage()
    local item = page and page.FocusedItem and page.FocusedItem()
    if item then return item end
    local id = DT().ItemID()
    if id or page then return id end
    local result = BY.results[BY.index]
    return result and result.itemKey and result.itemKey.itemID
end

function BY.Render()
    if not win:IsShown() then return end
    RenderTabs()
    local page = CurrentPage()
    if page then
        titleText:SetText("Auction House  ·  " .. page.label)
        page.Render()
        SetHints(page.Hints(), page.MouseHints and page.MouseHints() or {})
        return
    end
    titleText:SetText("Auction House  ·  Buy")
    RenderSide()
    local main, sub = Chosen()
    local ours = OursShown()
    bar2:SetShown(not Searching() and not ours)
    bar3:SetShown(not Searching() and not ours)
    PlaceList()
    bar2:Render(Names(main), BY.sub)
    local names3 = Names(sub)
    if not sub then names3 = { "—" } end
    bar3:Render(names3, sub and BY.subsub or 1)
    RenderResults()
    PlaceDetail()
    DT().Render()
    if drawer:IsShown() then RenderFilters() end
    local text
    local scanLabel = A.Scanning() and "Stop scan" or "Scan"
    local sortLabel = ours and ours.list == A.BelowVendor
        and (S().belowSort == "percent" and "Sort by gain" or "Sort by return") or nil
    if drawer:IsShown() then
        text = Glyph("DPAD_UD") .. " Move   " .. Glyph("A") .. " Tick   " .. Glyph("X") .. " Reset   "
            .. Glyph("LS") .. " / " .. Glyph("B") .. " Done"
    elseif Item() and BY.detailFocus then
        text = DT().Hints() .. Glyph("Y") .. " " .. scanLabel .. "   " .. Glyph("LB") .. " " .. Glyph("RB")
            .. " Category   " .. Glyph("B") .. " Back"
    elseif ours then
        text = Glyph("RT") .. " + " .. Glyph("A") .. " Buy   " .. Glyph("DPAD_UD") .. " Move   "
            .. Glyph("DPAD_LR") .. " Amount   "
            .. (S().dealAmount == "own" and Glyph("LB") .. " " .. Glyph("RB") .. " Own amount   " or "")
            .. Glyph("LS") .. " Filters   " .. Glyph("BACK") .. " Search   " .. Glyph("Y") .. " " .. scanLabel .. "   "
            .. Glyph("B") .. " Close"
        if sortLabel then text = Glyph("X") .. " " .. sortLabel .. "   " .. text end
    else
        text = Glyph("A") .. " Open   " .. Glyph("DPAD_UD") .. " Move   " .. Glyph("LS") .. " Filters   "
            .. Glyph("BACK") .. " Search   " .. Glyph("X") .. " Refresh   " .. Glyph("Y") .. " " .. scanLabel .. "   "
            .. Glyph("B") .. (Searching() and " End search" or " Close")
    end
    local buttons = { { "Filters", function() BY.ToggleFilters() end }, { scanLabel, function() BY.ToggleScan() end } }
    if not ours then table.insert(buttons, 2, { "Refresh", function() BY.Refresh() end }) end
    if sortLabel then table.insert(buttons, 2, { sortLabel, BY.SwitchSort }) end
    SetHints(text, buttons)
    BY.Tip()
end

---------------------------------------------------------------------------
-- The pad: buttons, and the left stick (main categories)
---------------------------------------------------------------------------
local KEYS = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT",
    PADLSTICK = "LS", PADRSTICK = "RS", PADBACK = "BACK",
}
local REPEATS = { UP = true, DOWN = true, LEFT = true, RIGHT = true, LB = true, RB = true, LT = true }

local function MoveResults(name, fast)
    local n = #BY.results
    if n == 0 then return end
    local d = ({ UP = -1, DOWN = 1 })[name]
    if not d then return end
    if fast and (name == "UP" or name == "DOWN") then d = d * 5 end
    BY.index = math.max(1, math.min(n, BY.index + d))
    BY.freeTop = false
    MoreIfNeeded()
end

-- "Below vendor price" sorted the other way (A.VendorRank), from its top
function BY.SwitchSort()
    S().belowSort = S().belowSort == "percent" and "gain" or "percent"
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    BY.Query()
end

-- The list asked for again
function BY.Refresh()
    BY.detailFocus = false
    BY.Query(true)
end

-- A filter changed: the list at once
local function FiltersChanged()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    BY.Query()
end

function BY.PickFilter()
    local entry = ENTRIES[BY.filterRow]
    if not Selectable(entry) then return end
    entry.onSelect()
    FiltersChanged()
end

function BY.ResetFilters()
    local s = S()
    s.buyUsable, s.buyMyLevel, s.buyAffordable, s.buyQualities = false, false, false, {}
    s.buyUpgrades, s.buySort = "mark", "price"
    FiltersChanged()
end

function BY.ToggleFilters()
    if not Selectable(ENTRIES[BY.filterRow]) then
        BY.filterRow = 0
        MoveFilterFocus(1)
    end
    BY.detailFocus = false
    drawer:SetShown(not drawer:IsShown())
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    BY.Render()
end

drawer:SetScript("OnShow", function() side:Hide() end)
drawer:SetScript("OnHide", function()
    side:Show()
    if buyPage:IsVisible() then BY.Render() end
end)
IF.Focus.EscapeClose(drawer)

-- The picked row's item screen opened (another's closed) and given the pad's
-- focus: the pad's Cross, the mouse's click
function BY.OpenPicked()
    local result = BY.results[BY.index]
    if not result then return end
    local D = Item()
    if not (D and KeyString(D.result.itemKey) == KeyString(result.itemKey)) then
        if D then DT().Close() end
        DT().OpenResult(result)
    end
    BY.detailFocus = Item() ~= nil
    BY.Render()
end

function BY.Press(name, fast)
    -- (the search's keyboard up: its presses, none ours)
    local CK = IF.ChatKeyboard
    if CK and CK.IsOpen() then return end
    -- (a popup up, AuctionConfirm.lua: its press)
    if IF.AuctionConfirm.Press(name) then return BY.Render() end
    -- (a press that waits for the house: dropped by any other button)
    if name ~= "A" and name ~= "RT" then DT().DropPress() end
    if name == "RS" then
        BY.ToggleTips()
        if BY.TipsOff() and GameTooltip:GetOwner() == win then GameTooltip:Hide() end
        return BY.Render()
    end
    local page = CurrentPage()
    if page then
        if page.Press(name, fast) then return end
        if name == "B" and AH.CloseAuctionHouse then AH.CloseAuctionHouse() end
        return
    end
    if drawer:IsShown() then
        if name == "UP" or name == "DOWN" then
            MoveFilterFocus(name == "UP" and -1 or 1)
        elseif name == "A" then
            return BY.PickFilter()
        elseif name == "X" then
            return BY.ResetFilters()
        elseif name == "LS" or name == "B" then
            return BY.ToggleFilters()
        end
        return BY.Render()
    end
    if name == "Y" then return BY.ToggleScan() end
    local D = Item()
    -- (R2, held for Cross to buy: drawn lit; a commodity's price asked ahead
    -- where the screen takes the press)
    if name == "RT" then
        if D and (BY.detailFocus or D.deal) then return DT().Press(name) end
        return DT().Render()
    end
    if D and BY.detailFocus then
        -- (Circle back to the list, the screen kept; the categories' buttons
        -- and the filters: the list's, the screen left)
        local toList = name == "LB" or name == "RB" or name == "LT" or name == "LS"
        if name == "B" or toList then
            BY.detailFocus = false
            if name == "B" then return BY.Render() end
        else
            DT().Press(name, fast)
            return
        end
    end
    -- (left / right: in a deal list the amount a press buys, L1 / R1 one's
    -- own; else nothing in the list)
    local ours = OursShown()
    if name == "LEFT" or name == "RIGHT" then
        if ours then BY.SetDealAmount(DealIndex() + (name == "RIGHT" and 1 or -1)) end
        return
    elseif ours and (name == "LB" or name == "RB") then
        local own = S().dealOwn
        if S().dealAmount == "own" then
            BY.SetDealAmount(#DEALS, fast and (name == "RB" and (math.floor(own / 10) + 1) * 10
                or (math.ceil(own / 10) - 1) * 10) or own + (name == "RB" and 1 or -1))
        end
        return
    elseif ours and (name == "LT" or name == "X") then
        if name == "X" and ours.list == A.BelowVendor then BY.SwitchSort() end
        return
    elseif name == "UP" or name == "DOWN" then
        MoveResults(name, fast)
    elseif name == "LB" or name == "RB" then
        if not Searching() then BY.SetSub(BY.sub + (name == "RB" and 1 or -1)) end
        return
    elseif name == "LT" then
        if not Searching() then BY.SetSubSub(BY.subsub + 1) end
        return
    elseif name == "A" then
        -- (the list view: into the screen beside it, opened now if not yet)
        local result = BY.results[BY.index]
        if not result then return end
        if not ours then return BY.OpenPicked() end
        if BY.armed then return BY.BuyDeal(result) end
        return DT().Say("Hold " .. Glyph("RT", 16) .. " and press " .. Glyph("A", 16) .. " to buy")
    elseif name == "BACK" then
        return BY.Search()
    elseif name == "X" then
        return BY.Refresh()
    elseif name == "LS" then
        return BY.ToggleFilters()
    elseif name == "B" then
        if Searching() then
            EndSearch()
            return BY.Query()
        end
        if AH.CloseAuctionHouse then AH.CloseAuctionHouse() end
        return
    end
    BY.Render()
end

-- The mouse let go on a button that buys: as the pad's Cross (what the
-- house didn't take on the press yet)
function BY.MouseUp()
    if IF.AuctionConfirm.IsShown() then return end
    if Item() and Item().holdStart then DT().Release("A") end
end

-- The close button: the auction house closed (ours goes with it)
win.onClose = function()
    if AH.CloseAuctionHouse then AH.CloseAuctionHouse() else win:Hide() end
end

IF.Input.OnChange(function()
    if win:IsShown() then BY.Render() end
end)

local catcher = K.NewFrame("Frame", nil, win)
catcher:SetAllPoints(win)

-- The left stick, up / down: the main category (held: again, steadily)
local stickY, stickNext = 0, nil
local stickX, sideHeld = 0, false
-- The right stick, up / down: the tab above / below (once a push)
local rightY, rightHeld = 0, false
local function Stick(now)
    if drawer:IsShown() then
        stickNext = nil
        return
    end
    local dir = stickY > STICK_ON and -1 or stickY < -STICK_ON and 1 or 0
    if dir == 0 then
        if math.abs(stickY) < STICK_OFF then stickNext = nil end
        return
    end
    if stickNext and now < stickNext then return end
    stickNext = now + (stickNext and REPEAT_EVERY * 2 or REPEAT_DELAY)
    BY.SetMain(BY.main + dir)
end

-- R3: a click turns the tooltip over (on its release), held the item in
-- front opens the Wiki (Wiki.lua)
local rsHold                   -- { start, item, done }
local wikiPress = {}        -- buttons pressed while the Wiki was up
local function WikiHold(now)
    if not rsHold or rsHold.done then return end
    local p = IF.Wiki.HoldProgress(rsHold.start)
    if not p then return end
    if p < 1 then return IF.Wiki.HoldShow(p, win) end
    rsHold.done = true
    IF.Wiki.HoldHide()
    IF.Wiki.Open(rsHold.item, "auction")
end

if catcher.EnableGamePadButton then
    catcher:SetScript("OnGamePadButtonDown", function(_, button)
        local name = KEYS[button]
        if name == "RT" then BY.armed = true end
        -- (the Wiki with the pad: the press is its, the release too; the
        -- Wiki up at all: L2 / R2 are its, the pad's way back to it)
        local wiki = IF.Wiki and IF.Wiki.HasFocus
        if wiki and (IF.Wiki.HasFocus()
            or IF.Wiki.IsShown() and (button == "PADLTRIGGER" or button == "PADRTRIGGER")) then
            wikiPress[button] = true
            return
        end
        -- Circle on its release: on the press the release reaches the game's
        -- own window, which closes
        if not name or name == "B" then return end
        if name == "RS" and IF.Wiki and IF.Wiki.Settings().enabled and not IF.AuctionConfirm.IsShown() then
            local item = BY.FocusedItem()
            rsHold = { start = GetTime(), item = item, done = item == nil }
            if item then return end
        end
        BY.Press(name)
        if REPEATS[name] then BY.held = { name = name, at = GetTime(), next = GetTime() + REPEAT_DELAY } end
    end)
    catcher:SetScript("OnGamePadButtonUp", function(_, button)
        local name = KEYS[button]
        if name == "RT" then
            BY.armed = false
            DT().Render()
        end
        if name == "RS" and rsHold then
            -- (let go before the Wiki: the click's)
            local short = not rsHold.done
            rsHold = nil
            if short then
                IF.Wiki.HoldHide()
                BY.Press("RS")
            end
            return
        end
        -- (a press the Wiki had: its release too, though it has closed)
        if wikiPress[button] or (IF.Wiki and IF.Wiki.HasFocus and IF.Wiki.HasFocus()) then
            wikiPress[button] = nil
            return
        end
        if name == "B" then return BY.Press("B") end
        if BY.held and BY.held.name == name then BY.held = nil end
        -- (a press let go: the item's screen's, or a page's)
        if not name or IF.AuctionConfirm.IsShown() then return end
        if Item() and Item().holdStart then return DT().Release(name) end
        local page = CurrentPage()
        if page and page.Release then page.Release(name) end
    end)
    -- (setting a gamepad handler switches the frame's input on by itself: off
    -- until it is wanted, else a frame on screen takes the pad from login)
    catcher:EnableGamePadButton(false)
end
if catcher.EnableGamePadStick then
    catcher:SetScript("OnGamePadStick", function(_, stick, x, y)
        if stick == "Left" or stick == "Movement" then stickY, stickX = y or 0, x or 0 end
        if stick == "Right" or stick == "Camera" then rightY = y or 0 end
    end)
end

local TakePad
win:SetScript("OnUpdate", function()
    local now = GetTime()
    -- (the Chat module's keyboard up, its search: the pad is its alone,
    -- ours back as it closes)
    local typing = IF.ChatKeyboard and IF.ChatKeyboard.IsOpen() or false
    if typing ~= BY.typing then
        BY.typing = typing
        BY.held, BY.armed = nil, false
        TakePad(not typing)
    end
    -- (its own focus glow while it has the pad, as the game's windows: not
    -- while the Wiki, the confirmation over it or the keyboard has it)
    local wiki = IF.Wiki and IF.Wiki.HasFocus and IF.Wiki.HasFocus()
    IF.Focus.Glow(win, not (wiki or typing or IF.AuctionConfirm.IsShown()))
    WikiHold(now)
    -- (the Wiki with the pad: its sticks too)
    if IF.Wiki and IF.Wiki.HasFocus and IF.Wiki.HasFocus() then return end
    if not rightHeld and math.abs(rightY) > STICK_ON then
        rightHeld = true
        BY.StepTab(rightY > 0 and -1 or 1)
    elseif rightHeld and math.abs(rightY) < STICK_OFF then
        rightHeld = false
    end
    if BY.tab == "buy" then
        Stick(now)
        if OursShown() then
            Front(now)
        else
            Prefetch(now)
            Preview(now)
        end
    else
        local page = CurrentPage()
        if page and page.Update then page.Update(now) end
        -- The left stick, left / right: a page's lists (its StickSide), once
        -- a tilt
        if page and page.StickSide and not IF.AuctionConfirm.IsShown() then
            local side = stickX > STICK_ON and 1 or stickX < -STICK_ON and -1 or 0
            if side ~= 0 and not sideHeld and math.abs(stickX) > math.abs(stickY) then
                sideHeld = true
                page.StickSide(side)
            elseif math.abs(stickX) < STICK_OFF then
                sideHeld = false
            end
        end
        -- The left stick, up / down: a page's own list (its StickStep)
        if page and page.StickStep and not IF.AuctionConfirm.IsShown() then
            local dir = math.abs(stickY) < math.abs(stickX) and 0
                or stickY > STICK_ON and -1 or stickY < -STICK_ON and 1 or 0
            if dir == 0 then
                if math.abs(stickY) < STICK_OFF then stickNext = nil end
            elseif not stickNext or now >= stickNext then
                stickNext = now + (stickNext and REPEAT_EVERY * 2 or REPEAT_DELAY)
                page.StickStep(dir)
            end
        end
    end
    -- (the scan's bar; the legend's label when one starts or ends)
    local scanning = A.Scanning()
    if scanning ~= BY.scanShown then
        BY.scanShown = scanning
        -- (a scan done: one of ours made from it)
        if not scanning then BY.RemakeOurs() end
        BY.Render()
    end
    -- (a new offer looked up before the browse goes on)
    if BY.toCheck[1] and BY.tab == "buy" and A.Quiet() then
        BY.backAt = now
        CheckOffer(table.remove(BY.toCheck, 1))
    end
    -- (the house's browse, in the background: its next part, from the start
    -- again once through or lost)
    if BY.sweeping and not BY.sweepMore and now - (BY.backAt or 0) > SWEEP_LOST then BY.sweeping = false end
    if BY.tab == "buy" and not BY.toCheck[1] and A.Quiet() then
        if BY.sweepMore then
            BY.sweepMore, BY.backAt = false, now
            AH.RequestMoreBrowseResults()
            A.lastQuery = "browse"
        elseif not BY.sweeping and not BY.searching and not BY.filling and OursShown() and not A.Scanning() then
            BY.Sweep()
        end
    end
    -- (a list search held: sent when the focus or the tab moves on)
    if BY.queryWaiting then SendQuery() end
    ShowStatus()
    local held = BY.held
    if held and now >= held.next then
        held.next = now + REPEAT_EVERY
        BY.Press(held.name, now - held.at > FAST_AFTER)
    end
    DT().Update(now)
end)

function TakePad(on)
    if IF.InCombat() then return end
    if catcher.EnableGamePadButton then catcher:EnableGamePadButton(on and true or false) end
    -- (both sticks: the camera and the character stay still)
    if catcher.EnableGamePadStick then catcher:EnableGamePadStick(on and true or false) end
end

---------------------------------------------------------------------------
-- Showing, hiding
---------------------------------------------------------------------------
-- The game's own window stays hidden (not closed: that would close the
-- auction house) while ours is up, its cursor too
local pointer
local function SyncNative()
    local ah = _G.AuctionHouseFrame
    -- (an animation of ours aimed at it, never SetAlpha: that taints the game's frame, and
    -- closing the auction house later got SetPreferredGamepadInteractTarget forbidden)
    if ah then IF.Focus.Fade(ah, win:IsShown() and A.IsOpen()) end
    local nav = _G.SmartNavigation
    if win:IsShown() then
        if nav and nav.Pointer and not pointer then
            pointer = nav.Pointer
            IF.Focus.Fade(pointer, true)
        end
    elseif pointer then
        IF.Focus.Fade(pointer, false)
        pointer = nil
    end
end

function BY.Show()
    if IF.InCombat() or not A.Available() or not A.IsOpen() then return end
    if #Mains() == 0 then return end
    -- Where the game's own window is
    local native = _G.AuctionHouseFrame
    win:ClearAllPoints()
    if native and native:GetLeft() then
        win:SetPoint("TOPLEFT", native, "TOPLEFT")
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
    win:SetWidth(CurrentPage() and CurrentPage().width or W)
    win:Show()
    TakePad(true)
    SyncNative()
    local page = CurrentPage()
    if page then
        if not page.frame then page.frame = page.Build(win) end
        page.Show()
    end
    if #BY.results == 0 and not BY.searching then BY.Query() end
    BY.Render()
end

function BY.Hide()
    win:Hide()
end

win:SetScript("OnHide", function()
    TakePad(false)
    BY.typing, BY.armed = false, false
    BY.held, stickY, stickNext, rightY, rightHeld = nil, 0, nil, 0, false
    stickX, sideHeld = 0, false
    drawer:Hide()
    if Item() then DT().Close() end
    local page = CurrentPage()
    if page and page.frame then page.Hide() end
    if GameTooltip:GetOwner() == win then GameTooltip:Hide() end
    IF.AuctionConfirm.Hide()
    SyncNative()
end)

IF.Upgrades.OnChange(function()
    if not win:IsShown() then return end
    BY.FilterResults()
    BY.Render()
end)

local events = CreateFrame("Frame")
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE", "ITEM_KEY_ITEM_INFO_RECEIVED",
    "GET_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "PLAYER_REGEN_DISABLED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "AUCTION_HOUSE_SHOW" then
        BY.results = {}
        -- (closed while searching: nothing of that visit is still to come)
        BY.searching, BY.queryWaiting, BY.filling = false, false, false
        BY.swept, BY.sweeping, BY.sweepMore, BY.passFrom, BY.answerAt = false, false, false, nil, nil
        -- (after the game's own window has settled, and its own first query)
        C_Timer.After(0.4, function()
            if IF.db and S().buy then BY.Show() end
        end)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        -- (listings change: looked up again next visit)
        wipe(prefetched)
        wipe(versionCache)
        IF.AuctionWatchlist.Closed()
        win:Hide()
        SyncNative()
    elseif not win:IsShown() then
        return
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" and IF.AuctionWatchlist.Answer() then
        -- (the watchlist's prices request: not this list's)
        return
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        ResultsIn((...))
    elseif event == "AUCTION_HOUSE_BROWSE_FAILURE" then
        BY.searching = false
        BY.Render()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        -- (many at once: worked out once, a moment later)
        if not BY.versionsQueued then
            BY.versionsQueued = true
            C_Timer.After(0.2, function()
                BY.versionsQueued = false
                VersionsLoaded()
                -- (a level sort, or a name's filters: the items' levels and qualities came)
                if (S().buySort == "level" or Searching()) and win:IsShown() and not BY.searching then
                    BY.FilterResults()
                    AskMoreIfShort()
                    BY.Render()
                end
            end)
        end
    elseif event == "ITEM_KEY_ITEM_INFO_RECEIVED" then
        BY.Render()
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if BY.queryWaiting then SendQuery() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        win:Hide()
    end
end)
