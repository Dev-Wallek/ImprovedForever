-- The player's damage (the pets' with it): what the days' fights dealt and
-- where, told on the book's Damage page (Book/DamagePage.lua). Forever has
-- no combat log for addons; the fights are the game's own damage meter's
-- (C_DamageMeter, only while its CVar damageMeterEnabled is on), hidden
-- from addons in combat, so each is read once it is over. Kept in each day:
--   day.damage = { [zone] = { [sub or ""] = { s (seconds fought), d (damage),
--     n (fights), b (the best fight's damage a second), i = { [spell] =
--     damage } } } }, spell: its id, a pet's "id:name"
-- and beside the days (IF.charDB.journal.damage) the run going on and the
-- place now, each { s, d, n, b }. A fight counts where it was first read:
-- pulls one after another all where the last one ended.
local IF = ImprovedForever
local J = IF.Journal
local T = J.Tracker
local Secret = J.Internal.Secret

local D = {}
J.Damage = D

local RATE_FROM = 5            -- seconds fought before a damage a second says anything
local READ_AFTER = 1           -- a fight over: read this much later (seconds)

local function On() return J.On("fights") end

local function Counters() return { s = 0, d = 0, n = 0, b = 0 } end
local function PlaceCounters()
    local rec = Counters()
    rec.i = {}
    return rec
end

local Live, Restart = T.Runs("damage", Counters)
D.Restart = Restart

-- To a tenth
local function Round(v) return math.floor(v * 10 + 0.5) / 10 end

-- Damage a second, nil when fought too briefly
function D.Rate(r)
    if r.s < RATE_FROM then return nil end
    return r.d / r.s
end

---------------------------------------------------------------------------
-- The game's meter read
---------------------------------------------------------------------------
-- [the meter's session id] = the fight { s, d, i, run, here, rec (the records
-- it is in) } as counted; false: not to be counted (from before this login,
-- or while the setting was off)
local counted = {}

-- The player's part in a fight `s` seconds long, nil where it is hidden
local function Fight(id, s)
    local source = C_DamageMeter.GetCombatSessionSourceFromID(id, Enum.DamageMeterType.DamageDone, UnitGUID("player"))
    local fight = { s = s, d = 0, i = {} }
    for _, spell in ipairs(source.combatSpells) do
        local spellID, amount, pet = spell.spellID, spell.totalAmount, spell.creatureName
        if Secret(spellID) or Secret(amount) or Secret(pet) then return nil end
        local key = pet ~= "" and (spellID .. ":" .. pet) or spellID
        fight.i[key] = (fight.i[key] or 0) + amount
        fight.d = fight.d + amount
    end
    return fight
end

-- A fight counted: what it has more than `before` (a group's goes on after
-- the player's part was read), in the records that one is in
local function Count(fight, before)
    if before then
        fight.run, fight.here, fight.rec = before.run, before.here, before.rec
    else
        local day = J.Day()
        day.damage = day.damage or {}
        fight.rec = T.Place(day.damage, PlaceCounters)
        fight.run, fight.here = Live()
    end
    local rec, best = fight.rec, D.Rate(fight)
    for _, r in ipairs({ fight.run, fight.here, rec }) do
        r.s = Round(r.s + fight.s - (before and before.s or 0))
        r.d = r.d + fight.d - (before and before.d or 0)
        if not before then r.n = r.n + 1 end
        if best then r.b = math.max(r.b, Round(best)) end
    end
    for key, amount in pairs(fight.i) do
        rec.i[key] = (rec.i[key] or 0) + amount - (before and before.i[key] or 0)
    end
end

local function Read()
    -- (in another fight already: read with that one)
    if IF.InCombat() then return end
    local on = On()
    local now = {}
    for _, session in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do
        local id, s = session.sessionID, session.durationSeconds
        local before = counted[id]
        if before == nil and not on then before = false end
        now[id] = before
        if on and before ~= false and s and not Secret(s) and s > (before and before.s or 0) then
            local fight = Fight(id, s)
            -- (only its time grew: the others fight on without the player)
            if fight and fight.d > (before and before.d or 0) then
                Count(fight, before)
                now[id] = fight
            end
        end
    end
    counted = now
end

-- Whether the game's meter counts at all
function D.MeterOn() return C_CVar.GetCVarBool("damageMeterEnabled") end

-- The run kept going between fights (Journal.lua's step)
function D.Tick()
    if On() then Live() end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "DAMAGE_METER_RESET" then
        counted = {}
    else
        C_Timer.After(READ_AFTER, Read)
    end
end)

IF.OnLogin(function()
    -- (the meter keeps its fights over a /reload: counted before it)
    for _, session in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do counted[session.sessionID] = false end
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("DAMAGE_METER_RESET")
end)

---------------------------------------------------------------------------
-- Read back, for the page
---------------------------------------------------------------------------
local function Sums(zone, sub)
    local sums = Counters()
    sums.zone, sums.sub, sums.items = zone, sub ~= "" and sub or nil, {}
    return sums
end

local function Add(sums, r, items)
    sums.s, sums.d, sums.n, sums.b = sums.s + r.s, sums.d + r.d, sums.n + r.n, math.max(sums.b, r.b)
    for key, amount in pairs(items) do sums.items[key] = (sums.items[key] or 0) + amount end
end

-- The run going on and the place now
function D.Live()
    local run, here = Live()
    local place = Sums(here.zone, here.sub)
    Add(place, here, {})
    return run, place
end

local ByRate = T.ByRate(D.Rate)

-- A past day's sums: they no longer change
local settled = {}

-- A day's damage read back, or nil: its sums { s, d, n, b, items }, places = {
-- zone's sums, subs = { sub's sums } } (the most a second first). Shared:
-- read, never written.
function D.Day(key)
    local day = J.Day(key)
    if not (day and day.damage) then return nil end
    if settled[key] then return settled[key] end
    local out = Sums()
    out.places = {}
    for zone, subs in pairs(day.damage) do
        local z = Sums(zone)
        z.subs = {}
        for sub, rec in pairs(subs) do
            local p = Sums(zone, sub)
            Add(p, rec, rec.i)
            Add(z, rec, rec.i)
            z.subs[#z.subs + 1] = p
        end
        table.sort(z.subs, ByRate)
        Add(out, z, z.items)
        out.places[#out.places + 1] = z
    end
    table.sort(out.places, ByRate)
    if key ~= J.TodayKey() then settled[key] = out end
    return out
end

function D.Days() return T.Days("damage") end

-- Every place (zone and sub) over every day, summed, with days = { { key,
-- s, d } }
function D.Places()
    return T.Places(D, function(zone, sub)
        local p = Sums(zone, sub)
        p.days = {}
        return p
    end, function(p, one, key)
        Add(p, one, one.items)
        p.days[#p.days + 1] = { key = key, s = one.s, d = one.d }
    end)
end

-- Spells { [spell] = damage }, the most first, `max` of them: { { id (the
-- spell's key), spell, pet, d, share (of them all, 0-1) } }
function D.Top(_, items, max)
    local list, sum = {}, 0
    for key, amount in pairs(items) do
        local spell, pet = tostring(key):match("^(%-?%d+):?(.*)$")
        list[#list + 1] = { id = tostring(key), spell = tonumber(spell), pet = pet ~= "" and pet or nil, d = amount }
        sum = sum + amount
    end
    table.sort(list, function(a, b)
        if a.d ~= b.d then return a.d > b.d end
        return a.id < b.id
    end)
    for i = #list, max + 1, -1 do list[i] = nil end
    for _, e in ipairs(list) do e.share = e.d / sum end
    return list
end
