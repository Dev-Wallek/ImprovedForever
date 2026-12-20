-- The player's fights (the pets' damage with them). Forever has no combat log
-- for addons; the fights are the game's own damage meter's (C_DamageMeter,
-- only while its CVar damageMeterEnabled is on), hidden from addons in
-- combat, so each is read once it is over. One meter session = one fight.
-- Kept per character in IF.charDB.damage = { f = { fight, ... }, s = { ... } }:
--   a fight is one string (a table per fight would cost far more space):
--     "time;level;seconds;creatureID;name;class;damage;spell=amount,spell=amount"
--   the enemy that took most damage gives creatureID, name and class (its
--   classification); each is empty where the game hides it. A spell is its
--   id, a pet's "id:name" (";", "," and "=" stripped from names).
--   Fights older than 30 days are folded (Compact) into
--   s["level;class"] = { s (seconds), d (damage), n (fights), i = { [spell] =
--   damage }, b (the best fight's string, by damage a second) }.
--   D.Import folds the old Journal's days (IF.charDB.journal, never written)
--   into the sums once (damage.imported marks it done); those sums have
--   class "" and no b.
local IF = ImprovedForever
local Secret = IF.Secret

local D = {}
IF.Damage = D

local RATE_FROM = 5            -- seconds fought before a damage a second says anything
local READ_AFTER = 1           -- a fight over: read this much later (seconds)
local KEEP = 30 * 86400        -- single fights kept this long (seconds)

-- To a tenth
local function Round(v) return math.floor(v * 10 + 0.5) / 10 end

local function Store()
    local db = IF.charDB
    db.damage = db.damage or { f = {}, s = {} }
    return db.damage
end

---------------------------------------------------------------------------
-- A fight's string
---------------------------------------------------------------------------
local function Plain(v)
    if v == nil or Secret(v) then return "" end
    return (tostring(v):gsub("[;,=]", ""))
end

local function Line(f)
    local spells = {}
    for key, amount in pairs(f.i) do spells[#spells + 1] = key .. "=" .. amount end
    return table.concat({ f.time, f.level, f.s, f.id or "", f.name or "", f.class or "", f.d,
        table.concat(spells, ",") }, ";")
end

function D.Parse(line)
    local p, from = {}, 1
    while true do
        local at = #p < 7 and line:find(";", from, true)
        if not at then
            p[#p + 1] = line:sub(from)
            break
        end
        p[#p + 1] = line:sub(from, at - 1)
        from = at + 1
    end
    local f = { time = tonumber(p[1]), level = tonumber(p[2]), s = tonumber(p[3]), id = tonumber(p[4]),
        name = p[5], class = p[6], d = tonumber(p[7]), i = {}, line = line }
    for key, amount in p[8]:gmatch("([^,=]+)=([%d%.]+)") do f.i[key] = tonumber(amount) end
    return f
end

-- Damage a second, nil when fought too briefly
function D.Rate(f)
    if f.s < RATE_FROM then return nil end
    return f.d / f.s
end

---------------------------------------------------------------------------
-- Read back
---------------------------------------------------------------------------
local parsed, bests   -- (caches, dropped when the store changes)

local function Changed() parsed, bests = nil, nil end

-- The single fights, the newest first
function D.Fights()
    local lines = Store().f
    if not parsed or parsed.src ~= lines then
        parsed, bests = { src = lines }, nil
        for i = #lines, 1, -1 do parsed[#parsed + 1] = D.Parse(lines[i]) end
    end
    return parsed
end

-- The best fight (by damage a second) against each enemy, among the single
-- fights and the folded sums' best ones
local function Bests()
    local fights = D.Fights()
    if bests then return bests end
    bests = {}
    local function Offer(f)
        local rate = D.Rate(f)
        if f.id and rate and (not bests[f.id] or rate > D.Rate(bests[f.id])) then bests[f.id] = f end
    end
    for _, f in ipairs(fights) do Offer(f) end
    for _, sum in pairs(Store().s) do
        if sum.b then Offer(D.Parse(sum.b)) end
    end
    return bests
end

function D.Best(creatureID)
    return creatureID and Bests()[creatureID] or nil
end

-- Damage a second at each level that has fights { [level] = dps }, the
-- single fights and the folded sums together
function D.Journey()
    local total = {}
    local function Add(level, s, d)
        if not level then return end
        local t = total[level] or { s = 0, d = 0 }
        t.s, t.d = t.s + s, t.d + d
        total[level] = t
    end
    for _, f in ipairs(D.Fights()) do Add(f.level, f.s, f.d) end
    for key, sum in pairs(Store().s) do Add(tonumber(key:match("^(%d+);")), sum.s, sum.d) end
    local out = {}
    for level, t in pairs(total) do
        if t.s > 0 then out[level] = t.d / Round(t.s) end
    end
    return out
end

-- Spells { [spell] = damage }, the most first, `max` of them: { { id (the
-- spell's key), spell, pet, d, share (of them all, 0-1) } }
function D.Top(items, max)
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

---------------------------------------------------------------------------
-- Folding the old fights
---------------------------------------------------------------------------
local function Fold(sums, f)
    local key = f.level .. ";" .. f.class
    local sum = sums[key]
    if not sum then
        sum = { s = 0, d = 0, n = 0, i = {} }
        sums[key] = sum
    end
    sum.s, sum.d, sum.n = sum.s + f.s, sum.d + f.d, sum.n + 1
    for spell, amount in pairs(f.i) do sum.i[spell] = (sum.i[spell] or 0) + amount end
    local rate = D.Rate(f)
    if rate and (not sum.b or rate > D.Rate(D.Parse(sum.b))) then sum.b = f.line end
end

-- Fights older than 30 days (at `now`) into the sums of their level and enemy class
function D.Compact(now)
    local store, keep = Store(), {}
    for _, line in ipairs(store.f) do
        local f = D.Parse(line)
        if now - f.time > KEEP then Fold(store.s, f) else keep[#keep + 1] = line end
    end
    if #keep ~= #store.f then
        store.f = keep
        Changed()
    end
end

---------------------------------------------------------------------------
-- The old Journal's days
---------------------------------------------------------------------------
-- Once per character: the journal's days up to `today` ("YYYY-MM-DD") and before the first day of
-- the fights and sums kept here are folded into the sums of the level the day ended at (the journal
-- knows no class, no single fight, and its best is a rate without a fight string, so no `b`).
function D.Import(journal, today)
    local store = Store()
    if store.imported then return end
    store.imported = true
    if not (journal and journal.days) then return end
    local limit
    local function Seen(day)
        if not limit or day < limit then limit = day end
    end
    for _, line in ipairs(store.f) do Seen(date("%Y-%m-%d", D.Parse(line).time)) end
    for _, sum in pairs(store.s) do
        if sum.b then Seen(date("%Y-%m-%d", D.Parse(sum.b).time)) end
    end
    for key, old in pairs(journal.days) do
        local level = old.stats and old.stats.levelTo
        if old.damage and level and key <= today and not (limit and key >= limit) then
            local sum = store.s[level .. ";"]
            if not sum then
                sum = { s = 0, d = 0, n = 0, i = {} }
                store.s[level .. ";"] = sum
            end
            for _, places in pairs(old.damage) do
                for _, r in pairs(places) do
                    sum.s, sum.d, sum.n = sum.s + r.s, sum.d + r.d, sum.n + r.n
                    for spell, amount in pairs(r.i or {}) do sum.i[spell] = (sum.i[spell] or 0) + amount end
                end
            end
        end
    end
    Changed()
end

---------------------------------------------------------------------------
-- The game's meter read
---------------------------------------------------------------------------
-- [the meter's session id] = its fight as stored (with .line, its string);
-- false: not to be counted (from before this login)
local counted = {}

-- The player's part in a fight `s` seconds long, nil where it is hidden, and
-- the enemy that took most damage
local function Fight(id, s)
    local source = C_DamageMeter.GetCombatSessionSourceFromID(id, Enum.DamageMeterType.DamageDone, UnitGUID("player"))
    local fight = { s = s, d = 0, i = {} }
    for _, spell in ipairs(source.combatSpells) do
        local spellID, amount, pet = spell.spellID, spell.totalAmount, spell.creatureName
        if Secret(spellID) or Secret(amount) or Secret(pet) then return nil end
        local key = pet ~= "" and (spellID .. ":" .. Plain(pet)) or spellID
        fight.i[key] = (fight.i[key] or 0) + amount
        fight.d = fight.d + amount
    end
    local enemies = C_DamageMeter.GetCombatSessionFromID(id, Enum.DamageMeterType.EnemyDamageTaken)
    local top
    for _, e in ipairs(enemies and enemies.combatSources or {}) do
        local amount = e.totalAmount
        if amount and not Secret(amount) and (not top or amount > top.totalAmount) then top = e end
    end
    if top then
        fight.id, fight.name, fight.class = Plain(top.sourceCreatureID), Plain(top.name), Plain(top.classification)
    end
    return fight
end

-- A fight stored; `before` (a group's fight goes on after the player's part
-- was read) is replaced, never stored twice
local function Save(fight, before)
    local lines = Store().f
    fight.time = before and before.time or time()
    fight.level = before and before.level or UnitLevel("player")
    fight.line = Line(fight)
    if not before then
        lines[#lines + 1] = fight.line
    else
        -- (not found: folded since)
        for i = #lines, 1, -1 do
            if lines[i] == before.line then
                lines[i] = fight.line
                break
            end
        end
    end
    Changed()
    return fight
end

function D.Read()
    -- (in another fight already: read with that one)
    if IF.InCombat() then return end
    local now = {}
    for _, session in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do
        local id, s = session.sessionID, session.durationSeconds
        local before = counted[id]
        now[id] = before
        if before ~= false and s and not Secret(s) and s > (before and before.s or 0) then
            local fight = Fight(id, s)
            -- (only its time grew: the others fight on without the player)
            if fight and fight.d > (before and before.d or 0) then now[id] = Save(fight, before) end
        end
    end
    counted = now
    D.Compact(time())
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "DAMAGE_METER_RESET" then
        counted = {}
    else
        C_Timer.After(READ_AFTER, D.Read)
    end
end)

IF.OnLogin(function()
    -- (the meter keeps its fights over a /reload: counted before it)
    for _, session in ipairs(C_DamageMeter.GetAvailableCombatSessions()) do counted[session.sessionID] = false end
    D.Import(IF.charDB.journal, date("%Y-%m-%d", time()))
    D.Compact(time())
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("DAMAGE_METER_RESET")
end)
