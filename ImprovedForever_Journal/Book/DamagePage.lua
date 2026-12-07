-- Damage (purple ribbon, after the Ledger): the damage a second of the
-- fights and where (Damage.lua's sums), on a tracker's page
-- (TrackerPage.lua). Times are the time fought.
local addonName, ns = ...
local IF = ImprovedForever
local D = IF.Journal.Damage
local Style = ns.Style

-- 987, 12.3k, 4.56m
local function Amount(v)
    if v >= 1e6 then return format("%.2fm", v / 1e6) end
    if v >= 1e4 then return format("%.1fk", v / 1e3) end
    return tostring(math.floor(v + 0.5))
end

-- A damage a second: 23.4, 187, "-" where there is none
local function Dps(v)
    if not v or v <= 0 then return "-" end
    return v < 100 and format("%.1f", v) or Amount(v)
end

local function RateText(r)
    local rate = D.Rate(r)
    return rate and (Dps(rate) .. " dps") or "-"
end

-- Time fought: 0:42, 12:05, 1:02:05
local function Clock(s)
    s = math.floor(s + 0.5)
    local h, m = math.floor(s / 3600), math.floor(s / 60) % 60
    if h > 0 then return format("%d:%02d:%02d", h, m, s % 60) end
    return format("%d:%02d", m, s % 60)
end

local function Share(v, sums)
    local share = v / math.max(1, sums.b, D.Rate(sums) or 0)
    return share, share
end

local function DayLines(d)
    return { "DPS " .. Dps(D.Rate(d)), "Best fight " .. Dps(d.b), "Damage " .. Amount(d.d),
        d.n .. (d.n == 1 and " fight" or " fights"), Clock(d.s) .. " fought" }
end

ns.DamagePage = ns.TrackerPage({
    key = "damage", title = "Damage", order = 7, leaf = 2,
    ribbon = { colour = "purple", label = "Damage" },
    icon = "Interface\\Icons\\INV_Sword_04",
    data = D,
    time = Clock,
    live = {
        { label = "DPS", text = function(r) return Dps(D.Rate(r)) end,
            bar = function(r) return Share(D.Rate(r) or 0, r) end },
        { label = "Best fight (DPS)", text = function(r) return Dps(r.b) end,
            bar = function(r) return Share(r.b, r) end },
        { label = "Damage", text = function(r) return Amount(r.d) end },
        { label = "Fights", text = function(r) return tostring(r.n) end },
    },

    worth = function(p) return p.d, p.d end,
    rate = RateText,
    meta = function(p) return Amount(p.d) .. " \194\183 " .. Clock(p.s) end,
    entry = function(e)
        local name = C_Spell.GetSpellName(e.spell) or ("spell " .. e.spell)
        if e.pet then name = name .. "  |cff" .. Style.HEX.faded .. e.pet .. "|r" end
        return name, Style.INK, C_Spell.GetSpellTexture(e.spell), format("%s  %d%%", Amount(e.d), e.share * 100 + 0.5)
    end,
    tip = function(e) GameTooltip:SetSpellByID(e.spell) end,

    chart = { { label = "DPS", ink = Style.INK, value = function(d) return D.Rate(d) or 0 end } },
    amount = Dps,
    dayValue = RateText,
    dayTip = DayLines,
    daySums = function(d) return table.concat(DayLines(d), "  \194\183  "), "" end,

    sorts = {
        { label = "DPS", value = function(p) return D.Rate(p) or -1 end, text = RateText },
        { label = "best fight", value = function(p) return p.b end, text = function(p) return Dps(p.b) end },
        { label = "damage", value = function(p) return p.d end, text = function(p) return Amount(p.d) end },
        { label = "time fought", value = function(p) return p.s end, text = function(p) return Clock(p.s) end },
    },
    stats = function(p)
        return {
            { "DPS", Dps(D.Rate(p)) }, { "Best fight (DPS)", Dps(p.b) },
            { "Damage", Amount(p.d) }, { "Fights", tostring(p.n) },
            { "Time fought", Clock(p.s) }, { "Days", tostring(#p.days) },
        }
    end,
    byDay = function(d) return D.Rate(d) or 0 end,
    placeTop = function(p, max) return D.Top(nil, p.items, max) end,
    top = "DEALT MOST",
    none = {
        today = function()
            if not IF.Journal.On("fights") then
                return "No fight is counted: turn on \"Fights and deaths\" in the Journal's settings."
            end
            if D.MeterOn() then return "No fight today yet." end
            return "The game's damage meter is off, so no fight is counted. Turn it on in the game's options: "
                .. ENABLE_DAMAGE_METER .. "."
        end,
        history = "No day with a fight yet.",
        places = "No place with a fight yet.",
    },
})
