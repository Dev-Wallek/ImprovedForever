-- The Ledger (ochre ribbon, the book's first page): what was earned and
-- where (Ledger.lua's sums), on a tracker's page (TrackerPage.lua). Loot is
-- told at the auction house's worth and at a vendor's (a bar's darker
-- part); loot worth a vendor's for now (never priced at the auction house
-- yet) is marked "~".
local addonName, ns = ...
local IF = ImprovedForever
local Jn = IF.Journal
local L = Jn.Ledger
local Style = ns.Style

-- The ribbon's cloth: ochre, an account book's
Style.RIBBONS.ochre = { cloth = { 0.55, 0.38, 0.10 }, edge = { 0.29, 0.19, 0.04 },
    drape = { 0, -0.8, -2.0, -3.4, -4.0 } }

-- 1234567 -> "123g 45s", 4567 -> "45s 67c", "~" before a rough one
local function Money(copper, rough)
    copper = math.floor(copper or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local text
    if g >= 100 then text = g .. "g"
    elseif g > 0 then text = g .. "g " .. s .. "s"
    elseif s > 0 then text = s .. "s " .. c .. "c"
    else text = c .. "c" end
    return (rough and "~" or "") .. text
end

local function RateText(rate) return rate and (Money(rate) .. "/h") or "-" end

-- A place over every day: its per hour, today's time in it
local function PlaceRate(p)
    local today = false
    for _, d in ipairs(p.days) do today = today or d.key == Jn.TodayKey() end
    return L.Rate(p, today)
end

-- A line of the run's: its sum, an hour's of it, its share of the largest
local function Line(key, label, hourly)
    return {
        label = label,
        text = function(sums) return Money(sums[key], key == "best" and sums.rough) end,
        rate = hourly and function(sums)
            local ph = L.PerHour(sums[key], sums.s)
            return ph and RateText(ph) or ""
        end,
        bar = function(sums)
            local max = math.max(1, sums.best, sums.sales, sums.quest, sums.spent)
            return sums[key] / max, (key == "best" and sums.vendor or sums[key]) / max
        end,
    }
end

ns.LedgerPage = ns.TrackerPage({
    key = "ledger", title = "Ledger", order = 5, leaf = 1,
    ribbon = { colour = "ochre", label = "Ledger" },
    icon = "Interface\\Icons\\INV_Misc_Coin_02",
    data = L,
    time = Jn.Played,
    live = { Line("best", "Loot (auction)", true), Line("vendor", "Loot (vendor)", true), Line("sales", "Sales", true),
        Line("quest", "Quests", true), Line("spent", "Spent", false) },

    worth = function(p) return p.best, p.vendor end,
    rate = function(p, today) return RateText(L.Rate(p, today)) end,
    -- (worth at a vendor's to the auction house's)
    meta = function(p)
        local worth = p.best > p.vendor and (Money(p.vendor) .. " \226\128\147 " .. Money(p.best, p.rough))
            or Money(p.vendor, p.rough)
        return worth .. " \194\183 " .. Jn.Played(p.s)
    end,
    entry = function(e)
        local name, _, quality = L.ItemInfo(e.id)
        local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id) or GetItemIcon(e.id)
        return (name or ("item " .. e.id)) .. "  |cff" .. Style.HEX.faded .. "x" .. e.n .. "|r",
            Style.QualityInk(quality) or Style.INK, icon, Money(e.best)
    end,
    tip = function(e) GameTooltip:SetItemByID(e.id) end,

    chart = {
        { label = "Loot", ink = Style.INK, value = function(d) return d.best end },
        { label = "Quests", ink = Style.LAPIS, value = function(d) return d.quest end },
        { label = "Sales", ink = Style.TAG_COLORS.friend, value = function(d) return d.sales end },
    },
    amount = Money,
    dayValue = function(d) return Money(d.best + d.sales + d.quest, d.rough) end,
    dayTip = function(d)
        return { "Loot " .. Money(d.best, d.rough) .. " (vendor " .. Money(d.vendor) .. ")", "Quests " .. Money(d.quest),
            "Sales " .. Money(d.sales), "Spent " .. Money(d.spent), Jn.Played(d.s) }
    end,
    daySums = function(d)
        return table.concat({ "Loot " .. Money(d.best, d.rough) .. " (vendor " .. Money(d.vendor) .. ")",
            "Quests " .. Money(d.quest), "Spent " .. Money(d.spent), Jn.Played(d.s) }, "  \194\183  "),
            "Sold " .. Money(d.sales) .. ":  vendor " .. Money(d.sell) .. ",  auction " .. Money(d.sale)
            .. ",  trade " .. Money(d.trade) .. ",  mail " .. Money(d.mail)
    end,

    sorts = {
        { label = "loot (auction)", value = function(p) return p.best end,
            text = function(p) return Money(p.best, p.rough) end, part = function(p) return p.vendor end },
        { label = "loot (vendor)", value = function(p) return p.vendor end,
            text = function(p) return Money(p.vendor, p.rough) end },
        { label = "loot an hour", value = function(p) return PlaceRate(p) or -1 end,
            text = function(p) return RateText(PlaceRate(p)) end },
        { label = "time", value = function(p) return p.s end, text = function(p) return Jn.Played(p.s) end },
    },
    stats = function(p)
        return {
            { "Loot (auction)", Money(p.best, p.rough) }, { "Loot (vendor)", Money(p.vendor) },
            { "Coin", Money(p.coin) }, { "Time", Jn.Played(p.s) },
            { "An hour", RateText(PlaceRate(p)) }, { "Days", tostring(#p.days) },
        }
    end,
    byDay = function(d) return d.best end,
    placeTop = function(p)
        local top = {}
        for id, it in pairs(p.items) do top[#top + 1] = { id = id, n = it.n, best = it.best } end
        table.sort(top, function(a, b)
            if a.best ~= b.best then return a.best > b.best end
            return a.id < b.id
        end)
        return top
    end,
    top = "GAVE MOST",
    none = {
        today = function() return "Nothing looted here today yet." end,
        history = "No day in the ledger yet.",
        places = "No place in the ledger yet.",
    },
})
