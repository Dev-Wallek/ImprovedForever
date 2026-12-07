-- The Auction tab, a tab of settings (IF.SettingsPage, SettingsPage.lua):
-- the auction window on top (off: the game's own), the price
-- scans and what is kept of them, selling (the price it starts at, the
-- duration), what uses the prices. Auction.lua and AuctionBuyClassic.lua (and its
-- tabs) do the work.
local IF = ImprovedForever

local menu = IF.Menu
local A = IF.Auction
local Item, OnOff = IF.SettingsItem, IF.SettingsOnOff


local function S()
    return A.Settings()
end

-- A choice of values: { { value, name }... } on a setting's key; after: run once one is chosen
local function Choice(key, label, choices, after)
    local byValue = {}
    for _, c in ipairs(choices) do byValue[c[1]] = c end
    return {
        value = function() return tostring(S()[key]) end,
        text = function()
            local c = byValue[S()[key]]
            return c and c[2] or tostring(S()[key])
        end,
        options = function()
            local list = {}
            for _, c in ipairs(choices) do
                list[#list + 1] = { action = tostring(c[1]), name = c[2] }
            end
            return list
        end,
        choose = function(action)
            for _, c in ipairs(choices) do
                if tostring(c[1]) == action then
                    S()[key] = c[1]
                    menu.Toast(label .. ": " .. c[2])
                    if after then after() end
                end
            end
        end,
    }
end

local ITEMS = {
    Item({
        key = "buy", group = "auction", label = "Auction window",
        tip = "Opens over the auction house, used with the pad, its tabs down the right (the right stick up / down): Buy (the left"
            .. " stick picks the category, L1 / R1 and L2 / R2 the next two levels, L3 the filters), Sell (your"
            .. " bags sorted for profit), Auctions (yours, to cancel) and Tasks. Off: the game's own window; the"
            .. " scan and the prices keep working as set below.",
        mouseTip = "Opens over the auction house, its tabs down the right: Buy (categories on the left, a search box"
            .. " over them, Filters under the window; a click picks, the wheel scrolls), Sell (your bags sorted for"
            .. " profit: type the price, click the duration, hold the Hold to Sell bar), Auctions (yours: hold Hold to"
            .. " Cancel) and Tasks. Off: the game's own window; the scan and the prices keep working as set below.",
    }, OnOff(function() return S().buy end, function(on) S().buy = on end, "Auction window")),
    Item({
        key = "buyTap", group = "auction", label = "Buy with one press",
        tip = "In the auction window's item screen a press of {A} buys, no hold (also in its filters, L3)."
            .. " Off: hold {A} until the bar is full."
            .. " A commodity dearer than its listings said is never bought.",
        mouseTip = "In the auction window's item screen a click of Buy buys, no hold (also in its Filters)."
            .. " Off: hold it until the bar is full."
            .. " A commodity dearer than its listings said is never bought.",
    }, OnOff(function() return S().buyTap end, function(on) S().buyTap = on end, "Buy with one press")),
    Item({
        key = "buyVendorTap", group = "auction", label = "Under vendor pay: one press",
        tip = "What costs less than a vendor pays for it (each unit, by Below vendor: return at least) is bought"
            .. " with a press of {A}, no hold (also in the auction window's filters, L3).",
        mouseTip = "What costs less than a vendor pays for it (each unit, by Below vendor: return at least) is"
            .. " bought with a click, no hold (also in the auction window's Filters).",
    }, OnOff(function() return S().buyVendorTap end, function(on) S().buyVendorTap = on end,
        "Under vendor pay: one press")),
    Item({
        key = "buyVendorAll", group = "auction", label = "Under vendor pay: all of it",
        tip = "Under what a vendor pays (by Below vendor: return at least), the amount to buy starts at all that"
            .. " is listed under it and affordable:"
            .. " a commodity's units in one buy, an item's auctions one press each. Off: it starts at one;"
            .. " left / right set it.",
    }, OnOff(function() return S().buyVendorAll end, function(on) S().buyVendorAll = on end,
        "Under vendor pay: all of it")),
    Item({
        key = "scan", group = "scan", label = "Scan on open",
        tip = "Reads every auction as the auction house opens, and keeps each item's lowest and now price"
            .. " for the day. The server allows one full scan in 15 minutes; it takes a few seconds.",
    }, OnOff(function() return S().scan end, function(on) S().scan = on end, "Scan on open")),
    Item({
        key = "data", group = "scan", label = "Price data",
        tip = "Prices kept for this auction house (Alliance, Horde and Neutral each have their own),"
            .. " the one open or open last. Scan now needs the auction house open (also /if scan).",
        text = function()
            if not A.Available() then return "|cffff7a5cNo auction house on this client|r" end
            local n, at = A.Stats()
            local scanning, read, total = A.Scanning()
            return n .. " items priced (" .. A.HOUSE_NAMES[A.House()] .. ")|nLast scan: " .. A.Ago(at)
                .. (scanning and ("|n|cff9fd8e2Scanning" .. (total and (" " .. read .. " / " .. total) or "...") .. "|r") or "")
        end,
        value = function() end,
        options = function()
            return {
                { action = "scan", name = "Scan now" },
                { action = "clear", name = menu.IsArmed("auction:clear") and "|cffff7a5cAgain to clear|r"
                    or "Clear this house's prices" },
            }
        end,
        choose = function(action)
            if action == "scan" then
                local ok, why = A.CanScan()
                if ok then A.Scan() end
                menu.Toast(ok and "Scanning the auction house..." or ("Scan: " .. why), not ok, ok and 1.8 or 3)
            elseif menu.IsArmed("auction:clear") then
                menu.Disarm()
                A.Clear()
                menu.Toast("Prices cleared", true)
            else
                menu.Arm("auction:clear")
                menu.Toast("Choose it again to clear this house's prices", true, 4)
            end
        end,
    }),
    Item({
        key = "keepDays", group = "scan", label = "Keep prices",
        tip = "How long each day's prices are kept. Older ones go at login.",
    }, Choice("keepDays", "Keep prices", {
        { 14, "14 days" }, { 30, "30 days" }, { 60, "60 days" }, { 90, "90 days" },
    })),
    Item({
        key = "pricing", group = "sell", label = "Start at",
        tip = "The price the Sell tab suggests first; {Y} goes through the others. With none listed,"
            .. " the usual price; with nothing known, three times what a vendor pays. A price you set by"
            .. " hand for an item comes first next time (Your last price).",
        mouseTip = "The price the Sell tab suggests first; a click on its name goes through the others. With none"
            .. " listed, the usual price; with nothing known, three times what a vendor pays. A price you set by"
            .. " hand for an item comes first next time (Your last price).",
    }, Choice("pricing", "Start at", {
        { "undercut", "Undercut the lowest" }, { "match", "Match the lowest" },
        { "market", "Market price (its usual)" },
    })),
    Item({
        key = "undercut", group = "sell", label = "Undercut by",
        tip = "How far under the lowest price anyone else asks. Your own lowest is matched, never undercut."
            .. " A few listed far under all the rest are left out.",
    }, Choice("undercut", "Undercut by", {
        { "1", "1 copper" }, { "100", "1 silver" }, { "1%", "1%" }, { "5%", "5%" },
    })),
    Item({
        key = "vendorFloor", group = "sell", label = "Vendor floor",
        tip = "Never suggests less than a vendor pays for it, after the auction house's cut.",
    }, OnOff(function() return S().vendorFloor end, function(on) S().vendorFloor = on end, "Vendor floor")),
    Item({
        key = "duration", group = "sell", label = "Duration",
        tip = "How long auctions run: longer costs a bigger deposit. Changing it while selling sets it here too.",
    }, Choice("duration", "Duration", {
        { 1, IF.Auction.Durations()[1] }, { 2, IF.Auction.Durations()[2] }, { 3, IF.Auction.Durations()[3] },
    })),
    Item({
        key = "chartDays", group = "sell", label = "Chart",
        tip = "The days the price chart shows, and the usual price is taken over.",
    }, Choice("chartDays", "Chart", {
        { 7, "Last 7 days" }, { 14, "Last 14 days" }, { 30, "Last 30 days" },
    })),
}

ITEMS[#ITEMS + 1] = Item({
    key = "tooltip", group = "use", label = "Tooltips",
    tip = "Item tooltips show its auction prices; for a bag stack, the whole stack's, a single one's in brackets."
        .. " Usually: its \"now\" over the chart's days, the middle one, in each auction house (Alliance, Horde,"
        .. " Neutral), the one open or open last first; days old after it. Lately: how its price moved and how fast"
        .. " it sells there (from two full scans at most 8 hours apart: an auction gone before it could run out"
        .. " counts as bought, so cancels count too). None listed: no one offered it at the last look.",
}, OnOff(function() return S().tooltip end, function(on) S().tooltip = on end, "Tooltips"))
ITEMS[#ITEMS + 1] = Item({
    key = "tooltipDetails", group = "use", label = "Tooltip details",
    tip = "Also each house's now and lowest price and how fast it sells there, and your own auctions of the item"
        .. " in the house: how many sold, expired, cancelled. Now: what the cheapest ask on average at the last"
        .. " look, the odd few far under all the rest left out. Lowest: the cheapest one listed then. Few: too few"
        .. " to tell, only the lowest. In the auction window R3 switches: no tooltip, short, details (with the"
        .. " mouse: the button at the bottom); in the bag window X.",
}, OnOff(function() return S().tooltipDetails end, function(on) S().tooltipDetails = on end, "Tooltip details"))
ITEMS[#ITEMS + 1] = Item({
    key = "destroy", group = "use", label = "Junk",
    tip = "What sells for more at the auction house than to a vendor (Worth more by, Gain at least)"
        .. " is never marked junk, and the Destroy panel shows each item's auction worth.",
}, OnOff(function() return S().destroy end, function(on)
    S().destroy = on
    IF.ItemValue.Changed()
end, "Junk"))
ITEMS[#ITEMS + 1] = Item({
    key = "share", group = "use", label = "Worth more by",
    tip = "An item belongs at the auction house (the Sell tab's Auction, never junk) when it brings this much"
        .. " more there, after the cut, than a vendor pays.",
}, Choice("share", "Worth more by", {
    { 0, "Anything" }, { 10, "10%" }, { 25, "25%" }, { 50, "50%" }, { 100, "Twice as much" },
}, IF.ItemValue.Changed))
ITEMS[#ITEMS + 1] = Item({
    key = "minGain", group = "use", label = "Gain at least",
    tip = "And it brings at least this much more there than a vendor pays.",
}, Choice("minGain", "Gain at least", {
    { 0, "Any gain" }, { 10, "10 copper" }, { 50, "50 copper" }, { 100, "1 silver" },
    { 500, "5 silver" }, { 1000, "10 silver" },
}, IF.ItemValue.Changed))

ITEMS[#ITEMS + 1] = Item({
    key = "bargainShare", group = "use", label = "Bargains at",
    tip = "Buy's Bargains list, and the price badges in the other categories: what is listed this much or more"
        .. " under what the item sells for now (a few listed far under all the rest: \"now\") or usually"
        .. " (known for " .. A.BARGAIN_DAYS .. " days at least: \"usual\"). A badge \"-40% now\" or"
        .. " \"-40% usual\": that much under which of the two.",
}, Choice("bargainShare", "Bargains at", {
    { 20, "20% under" }, { 30, "30% under" }, { 40, "40% under" }, { 50, "50% under" }, { 60, "60% under" },
    { 70, "70% under" }, { 80, "80% under" }, { 90, "90% under" }, { 95, "95% under" },
}))

ITEMS[#ITEMS + 1] = Item({
    key = "bargainCut", group = "use", label = "Bargains: now without",
    tip = "What an item sells for \"now\" leaves out the odd few listed far under all the rest: those are"
        .. " the bargains against it. \"Statistical\": far under by the spread of all its prices; a share:"
        .. " that much or more under the middle price of all its listings (at most a fifth of its units).",
}, Choice("bargainCut", "Bargains: now without", {
    { 0, "Statistical" }, { 20, "20% under the rest" }, { 30, "30% under the rest" },
    { 50, "50% under the rest" }, { 70, "70% under the rest" }, { 90, "90% under the rest" },
    { 95, "95% under the rest" },
}, A.BargainsChanged))

ITEMS[#ITEMS + 1] = Item({
    key = "belowMin", group = "use", label = "Below vendor: at least",
    tip = "Buy's Below vendor price list: only what gains this much or more, bought and sold to a vendor."
        .. " Stackable items count every unit listed under a vendor's pay (with Affordable only, what your"
        .. " gold buys), other items one. Biggest gain first, unless sorted by level.",
}, Choice("belowMin", "Below vendor: at least", {
    { 0, "Any gain" }, { 10, "10 copper" }, { 100, "1 silver" }, { 500, "5 silver" },
    { 1000, "10 silver" }, { 10000, "1 gold" },
}))

ITEMS[#ITEMS + 1] = Item({
    key = "belowPct", group = "use", label = "Below vendor: return at least",
    tip = "Buy's Below vendor price list, its gain badges elsewhere and the Under vendor pay settings: only"
        .. " listings whose vendor pay returns this share of their price or more (1%: a copper per silver spent).",
}, Choice("belowPct", "Below vendor: return at least", {
    { 0, "Any return" }, { 1, "1%" }, { 5, "5%" }, { 10, "10%" }, { 25, "25%" }, { 50, "50%" },
    { 100, "100%" },
}))

ITEMS[#ITEMS + 1] = Item({
    key = "upgradeBags", group = "upgrades", label = "Bag arrows",
    tip = "A green arrow on a bag item better than what you wear in its slot: scored by its stats for"
        .. " your class and talents (else its item level), only what you can wear. The Buy window marks"
        .. " them too (its filters, L3). The Destroy panel never offers one.",
}, OnOff(function() return IF.Upgrades.Settings().bags end, function(on)
    IF.Upgrades.Settings().bags = on
    IF.Upgrades.Refresh()
end, "Bag arrows"))

ITEMS[#ITEMS + 1] = Item({
    key = "tasksTracker", group = "tasks", label = "Tasks panel",
    tip = "A Tasks panel on top of the quest tracker (the game stacks it there, the tracker made shorter), in its look: each task (a recipe's More options,"
        .. " {Y}, in a profession window: Add Task) with its reagents for all its crafts, had and needed,"
        .. " where from. With the tracker focused, L2 moves into it: {A} opens a recipe, {X} crafts."
        .. " The auction house's Tasks tab and a vendor's ({Y}) buy what is missing.",
    mouseTip = "A Tasks panel on top of the quest tracker, in its look: each task (Add Task, under a profession"
        .. " window) with its reagents for all its crafts, had and needed, where from. Click a task to craft it,"
        .. " right-click it to set its quantity or remove it. The auction house's Tasks tab and a vendor's (Tasks,"
        .. " under its window) buy what is missing.",
}, OnOff(function() return S().tasksTracker end, function(on)
    S().tasksTracker = on
    IF.Tasks.RenderTracker()
end, "Tasks panel"))

local GROUPS = {
    { key = "auction", label = "Auction house" },
    { key = "scan", label = "Prices" },
    { key = "sell", label = "Selling" },
    { key = "use", label = "Using prices" },
    { key = "upgrades", label = "Upgrades" },
    { key = "tasks", label = "Tasks" },
}

-- The tips for the input in hand (IF.Input): the mouse's where it has its own
local function Tips()
    local pad = IF.Input.Pad()
    for _, item in ipairs(ITEMS) do
        if item.mouseTip then
            item.padTip = item.padTip or item.tip
            item.tip = pad and item.padTip or item.mouseTip
        end
    end
    if menu.IsOpen() then menu.Render() end
end
IF.OnLogin(Tips)
IF.Input.OnChange(Tips)

IF.AuctionEditor = IF.SettingsPage({ key = "auction", label = "Auction", module = "auction", order = 60 }, GROUPS, ITEMS)
