-- The player's fights (the pets' damage with them). Forever has no combat log
-- for addons; the fights are the game's own damage meter's (C_DamageMeter,
-- only while its CVar damageMeterEnabled is on), hidden from addons in
-- combat, so each is read once it is over. One meter session = one fight.
-- Kept per character in IF.charDB.damage = { f = { fight, ... }, s = { ... } }:
--   a fight is one string (a table per fight would cost far more space):
--     "time;level;seconds;creatureID;name;class;damage;spell=amount,spell=amount;taken;healing;targets"
--   the enemy that took most damage gives creatureID, name and class (its
--   classification); each is empty where the game hides it. A spell is its
--   id, a pet's "id:name" (";", ",", "=" and "@" stripped from names).
--   taken is the damage the player took, "spell@attacker=amount,..." (a
--   companion's spell "id:name"); empty when none or hidden.
--   healing is the player's healing per spell (HealingDone, and the absorbs
--   of the spells not in it), "spell=amount,..."; targets is the player's own
--   damage per enemy name, "name=amount,...". Both empty when none or hidden.
--   Older fights have no taken field (8 fields), or no healing and targets (9).
--   Fights older than 30 days are folded (Compact) into
--   s["level;class"] = { s (seconds), sd (seconds of the fights that dealt damage),
--   d (damage), n (fights), dt (damage taken),
--   ht (healing), b (the best fight's string, by damage a second), and the
--   lists i (damage per spell), h (healing per spell), t (damage taken per
--   spell), e (damage per enemy name), a (damage taken per attacker name),
--   each one string "key=amount/seconds/fights,..." (a table per entry would
--   cost about three times the space; read with D.Unpack) }.
--   Sums with class "" and no b, or with i as a table { [spell] = damage },
--   can exist in older data.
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
    return (tostring(v):gsub("[;,=@]", ""))
end

local function Line(f)
    local spells, taken, healing, targets = {}, {}, {}, {}
    for key, amount in pairs(f.i) do spells[#spells + 1] = key .. "=" .. amount end
    for attacker, list in pairs(f.t) do
        for key, amount in pairs(list) do taken[#taken + 1] = key .. "@" .. attacker .. "=" .. amount end
    end
    for key, amount in pairs(f.h) do healing[#healing + 1] = key .. "=" .. amount end
    for name, amount in pairs(f.e) do targets[#targets + 1] = name .. "=" .. amount end
    return table.concat({ f.time, f.level, f.s, f.id or "", f.name or "", f.class or "", f.d,
        table.concat(spells, ","), table.concat(taken, ","), table.concat(healing, ","), table.concat(targets, ",") }, ";")
end

function D.Parse(line)
    local p, from = {}, 1
    while true do
        local at = #p < 10 and line:find(";", from, true)
        if not at then
            p[#p + 1] = line:sub(from)
            break
        end
        p[#p + 1] = line:sub(from, at - 1)
        from = at + 1
    end
    local f = { time = tonumber(p[1]), level = tonumber(p[2]), s = tonumber(p[3]), id = tonumber(p[4]),
        name = p[5], class = p[6], d = tonumber(p[7]), i = {}, t = {}, dt = 0, h = {}, ht = 0, e = {}, line = line }
    for key, amount in p[8]:gmatch("([^,=]+)=([%d%.]+)") do f.i[key] = tonumber(amount) end
    -- (f.t[attacker][spell] = amount, f.dt their sum)
    for key, attacker, amount in (p[9] or ""):gmatch("([^,=@]+)@([^,=]*)=([%d%.]+)") do
        f.t[attacker] = f.t[attacker] or {}
        f.t[attacker][key] = tonumber(amount)
        f.dt = f.dt + tonumber(amount)
    end
    -- (f.h[spell] = amount, f.ht their sum; f.e[enemy] = the player's damage to it)
    for key, amount in (p[10] or ""):gmatch("([^,=]+)=([%d%.]+)") do
        f.h[key] = tonumber(amount)
        f.ht = f.ht + tonumber(amount)
    end
    for name, amount in (p[11] or ""):gmatch("([^,=]+)=([%d%.]+)") do f.e[name] = tonumber(amount) end
    return f
end

-- Damage a second, nil when fought too briefly or nothing dealt (a fight that
-- only took damage). A group's (D.Groups) counts its sd: the seconds of the
-- fights that dealt damage
function D.Rate(f)
    local s = f.sd or f.s
    if s < RATE_FROM or f.d == 0 then return nil end
    return f.d / s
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

-- The rates a second at each level that has fights, the single fights and the
-- folded sums together: { [level] = { d (damage dealt), t (damage taken),
-- h (healing) } }, each nil where it has no seconds
function D.Journey()
    local total = {}
    -- (ds: the seconds of the fights that dealt damage; a fight that only took damage
    -- or healed says nothing about the damage dealt)
    local function Add(level, s, d, dt, ht, ds)
        if not level then return end
        local t = total[level] or { s = 0, d = 0, all = 0, dt = 0, ht = 0 }
        t.s, t.d = t.s + ds, t.d + d
        t.all, t.dt, t.ht = t.all + s, t.dt + dt, t.ht + ht
        total[level] = t
    end
    for _, f in ipairs(D.Fights()) do Add(f.level, f.s, f.d, f.dt, f.ht, f.d > 0 and f.s or 0) end
    for key, sum in pairs(Store().s) do
        Add(tonumber(key:match("^(%d+);")), sum.s, sum.d, sum.dt or 0, sum.ht or 0, sum.sd or sum.s)
    end
    local out = {}
    for level, t in pairs(total) do
        out[level] = {
            d = t.s > 0 and t.d / Round(t.s) or nil,
            t = t.all > 0 and t.dt / Round(t.all) or nil,
            h = t.all > 0 and t.ht / Round(t.all) or nil,
        }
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

-- A fight's (or a group's) attackers and the damage each did, the most first:
-- { { name, list ({ [spell] = amount }), d } }
function D.Attackers(f)
    local out = {}
    for name, list in pairs(f.t) do
        local sum = 0
        for _, amount in pairs(list) do sum = sum + amount end
        out[#out + 1] = { name = name ~= "" and name or "Unknown", list = list, d = sum }
    end
    table.sort(out, function(a, b)
        if a.d ~= b.d then return a.d > b.d end
        return a.name < b.name
    end)
    return out
end

-- The enemy a fight is named after: the one that took most damage, else (none
-- dealt) the one that did most; a fight with only healing has none
function D.EnemyName(f)
    if f.name ~= "" then return f.name end
    if f.d == 0 and f.dt == 0 then return "Healing only" end
    local first = D.Attackers(f)[1]
    return first and first.name or "Unknown"
end

---------------------------------------------------------------------------
-- The fights in groups
---------------------------------------------------------------------------
-- An enemy's type by its classification, nil where the game hid it
local function EnemyType(class)
    if class == "" then return nil end
    if class == "worldboss" then return "boss" end
    return (class == "elite" or class == "rareelite") and "elite" or "normal"
end

-- [grouping] = a fight's group: its key and its label
local GROUPINGS = {
    enemy = function(f)
        local name = D.EnemyName(f)
        return name, name
    end,
    day = function(f) return date("%Y-%m-%d", f.time), date("%d %b", f.time) end,
    week = function(f)
        -- (from noon: a clock change in the week doesn't move its Monday)
        local t = date("*t", f.time)
        local monday = f.time + (12 - t.hour) * 3600 - (t.wday + 5) % 7 * 86400
        return date("%Y-%m-%d", monday), "Week of " .. date("%d %b", monday)
    end,
    level = function(f) return f.level or 0, "Level " .. (f.level or 0) end,
    fight = function() return "all", "" end,
}

local function Merge(into, amounts)
    for key, amount in pairs(amounts) do into[key] = (into[key] or 0) + amount end
end

-- The fights against a type of enemy ("normal", "elite", "boss"; nil: all), in
-- groups by "enemy", "day", "week" (the newest first), "level" (the highest
-- first) or "fight" (all in one group). A group reads like a fight, its values
-- the sums: { key, label, n (fights), s, sd (seconds of the fights that dealt
-- damage), d, dt, ht, i, t, h, best (its best fight by damage a second, or
-- nil), fights (the single ones, the newest first) }.
-- The folded sums have no name and no day, so only the levels take them in,
-- their damage taken under the attacker "Older fights".
function D.Groups(by, enemyType)
    local all = D.Fights()
    -- (kept with the parsed fights, dropped with them)
    all.groups = all.groups or {}
    local id = by .. ";" .. (enemyType or "")
    if all.groups[id] then return all.groups[id] end
    local list, at = {}, {}
    all.groups[id] = list
    local function Group(key, label)
        local g = at[key]
        if not g then
            g = { key = key, label = label, n = 0, s = 0, sd = 0, d = 0, dt = 0, ht = 0, i = {}, t = {}, h = {}, fights = {} }
            at[key], list[#list + 1] = g, g
        end
        return g
    end
    -- (from: a fight or a folded sum)
    local function Add(g, from, n, sd, best)
        g.n, g.s, g.sd = g.n + n, g.s + from.s, g.sd + sd
        g.d, g.dt, g.ht = g.d + from.d, g.dt + (from.dt or 0), g.ht + (from.ht or 0)
        if best and D.Rate(best) and (not g.best or D.Rate(best) > D.Rate(g.best)) then g.best = best end
    end
    local function Taken(g, attacker, amounts)
        g.t[attacker] = g.t[attacker] or {}
        Merge(g.t[attacker], amounts)
    end
    local function Wanted(class) return not enemyType or EnemyType(class) == enemyType end
    for _, f in ipairs(all) do
        if Wanted(f.class) then
            local g = Group(GROUPINGS[by](f))
            Add(g, f, 1, f.d > 0 and f.s or 0, f)
            g.fights[#g.fights + 1] = f
            Merge(g.i, f.i)
            Merge(g.h, f.h)
            for attacker, amounts in pairs(f.t) do Taken(g, attacker, amounts) end
        end
    end
    if by == "level" then
        for key, sum in pairs(Store().s) do
            local level, class = key:match("^(%d+);(.*)$")
            if level and Wanted(class) then
                local g = Group(tonumber(level), "Level " .. level)
                Add(g, sum, sum.n, sum.sd or sum.s, sum.b and D.Parse(sum.b))
                local function Amounts(packed)
                    local out = {}
                    for spell, e in pairs(D.Unpack(packed)) do out[tostring(spell)] = e.d end
                    return out
                end
                Merge(g.i, Amounts(sum.i))
                Merge(g.h, Amounts(sum.h))
                if (sum.dt or 0) > 0 then Taken(g, "Older fights", Amounts(sum.t)) end
            end
        end
        table.sort(list, function(a, b) return a.key > b.key end)
    end
    return list
end

---------------------------------------------------------------------------
-- Folding the old fights
---------------------------------------------------------------------------
-- Adds a fight's amount under `key` of a list of { d, s (seconds), n (fights) }
local function Credit(list, key, amount, s)
    local e = list[key] or { d = 0, s = 0, n = 0 }
    list[key] = e
    e.d, e.s, e.n = e.d + amount, e.s + s, e.n + 1
end

local LISTS = { "i", "h", "t", "e", "a" }

-- A sum's list as { [key] = { d, s (seconds), n (fights) } }
function D.Unpack(packed)
    local list = {}
    if type(packed) == "table" then
        -- (older data: the damage alone, its seconds and fights unknown)
        for key, d in pairs(packed) do list[key] = { d = d, s = 0, n = 0 } end
        return list
    end
    for key, d, s, n in (packed or ""):gmatch("([^,=]*)=([%d%.]+)/([%d%.]+)/(%d+)") do
        list[key] = { d = tonumber(d), s = tonumber(s), n = tonumber(n) }
    end
    return list
end

local function Pack(list)
    local parts = {}
    for key, e in pairs(list) do parts[#parts + 1] = key .. "=" .. e.d .. "/" .. Round(e.s) .. "/" .. e.n end
    return table.concat(parts, ",")
end

-- `open`: the lists of the sums folded into so far, unpacked { [the sum's key] = { i, h, t, e, a } }
local function Fold(sums, open, f)
    local key = f.level .. ";" .. f.class
    local sum = sums[key] or { s = 0, d = 0, n = 0 }
    sums[key] = sum
    local lists = open[key]
    if not lists then
        lists = {}
        for _, name in ipairs(LISTS) do lists[name] = D.Unpack(sum[name]) end
        open[key] = lists
    end
    sum.dt, sum.ht = (sum.dt or 0) + f.dt, (sum.ht or 0) + f.ht
    sum.sd = (sum.sd or sum.s) + (f.d > 0 and f.s or 0)
    sum.s, sum.d, sum.n = sum.s + f.s, sum.d + f.d, sum.n + 1
    for spell, amount in pairs(f.i) do Credit(lists.i, spell, amount, f.s) end
    for spell, amount in pairs(f.h) do Credit(lists.h, spell, amount, f.s) end
    for name, amount in pairs(f.e) do Credit(lists.e, name, amount, f.s) end
    -- (the taken damage per spell and per attacker name, each once in this fight)
    local spells, attackers = {}, {}
    for attacker, list in pairs(f.t) do
        for spell, amount in pairs(list) do
            spells[spell] = (spells[spell] or 0) + amount
            attackers[attacker] = (attackers[attacker] or 0) + amount
        end
    end
    for spell, amount in pairs(spells) do Credit(lists.t, spell, amount, f.s) end
    for attacker, amount in pairs(attackers) do Credit(lists.a, attacker, amount, f.s) end
    local rate = D.Rate(f)
    if rate and (not sum.b or rate > D.Rate(D.Parse(sum.b))) then sum.b = f.line end
end

-- Fights older than 30 days (at `now`) into the sums of their level and enemy class
function D.Compact(now)
    local store, keep, open = Store(), {}, {}
    for _, line in ipairs(store.f) do
        local f = D.Parse(line)
        if now - f.time > KEEP then Fold(store.s, open, f) else keep[#keep + 1] = line end
    end
    for key, lists in pairs(open) do
        for name, list in pairs(lists) do store.s[key][name] = Pack(list) end
    end
    if #keep ~= #store.f then
        store.f = keep
        Changed()
    end
end

---------------------------------------------------------------------------
-- The totals of a period
---------------------------------------------------------------------------
-- The sums of a kind over the last `days` at `now` (math.huge: all, the folded
-- sums too). Kinds: "done" (damage dealt), "taken" (damage taken), "healing"
-- (spells only). Each spell or name: { key, d (sum), share (of its list, 0-1),
-- rate (sum over the seconds of the fights it was in; nil: none), n (fights) }.
-- by: "sum" or "rate", the largest first. Returns { spells, names } (no names
-- for healing).
function D.Totals(now, days, kind, by)
    local since = now - days * 86400
    local spells, names = {}, {}
    local function Add(list, key, d, s, n)
        local e = list[key] or { d = 0, s = 0, n = 0 }
        list[key] = e
        e.d, e.s, e.n = e.d + d, e.s + s, e.n + n
    end
    local function Fight(f)
        local sp, nm = {}, {}
        if kind == "done" then
            sp, nm = f.i, f.e
        elseif kind == "taken" then
            for attacker, list in pairs(f.t) do
                for spell, amount in pairs(list) do
                    sp[spell] = (sp[spell] or 0) + amount
                    nm[attacker] = (nm[attacker] or 0) + amount
                end
            end
        else
            sp = f.h
        end
        for key, amount in pairs(sp) do Add(spells, key, amount, f.s, 1) end
        for key, amount in pairs(nm) do Add(names, key, amount, f.s, 1) end
    end
    local function Folded(sum)
        local sp, nm = sum.h, nil
        if kind == "done" then
            sp, nm = sum.i, sum.e
        elseif kind == "taken" then
            sp, nm = sum.t, sum.a
        end
        for key, e in pairs(D.Unpack(sp)) do Add(spells, key, e.d, e.s, e.n) end
        for key, e in pairs(D.Unpack(nm)) do Add(names, key, e.d, e.s, e.n) end
    end
    for _, f in ipairs(D.Fights()) do
        if f.time >= since then Fight(f) end
    end
    if days == math.huge then
        for _, sum in pairs(Store().s) do Folded(sum) end
    end
    local function List(map)
        local list, total = {}, 0
        for key, e in pairs(map) do
            total = total + e.d
            list[#list + 1] = { key = key, d = e.d, n = e.n, rate = e.s > 0 and e.d / e.s or nil }
        end
        for _, e in ipairs(list) do e.share = total > 0 and e.d / total or 0 end
        table.sort(list, function(a, b)
            local x, y = a.d, b.d
            if by == "rate" then x, y = a.rate or -math.huge, b.rate or -math.huge end
            if x ~= y then return x > y end
            return a.key < b.key
        end)
        return list
    end
    return { spells = List(spells), names = kind ~= "healing" and List(names) or nil }
end

---------------------------------------------------------------------------
-- The game's meter read
---------------------------------------------------------------------------
-- [the meter's session id] = its fight as stored (with .line, its string);
-- false: not to be counted (from before this login)
local counted = {}

-- The damage the player took in a session { [attacker] = { [spell] = amount } }
-- and its sum; nothing where any of it is hidden
local function Taken(id)
    local source = C_DamageMeter.GetCombatSessionSourceFromID(id, Enum.DamageMeterType.DamageTaken, UnitGUID("player"))
    local taken, sum = {}, 0
    for _, spell in ipairs(source and source.combatSpells or {}) do
        local spellID, pet = spell.spellID, spell.creatureName
        if Secret(spellID) or Secret(pet) then return {}, 0 end
        local key = pet ~= "" and (spellID .. ":" .. Plain(pet)) or spellID
        local attacker, amount = spell.combatSpellDetails.unitName, spell.totalAmount
        if Secret(attacker) or Secret(amount) then return {}, 0 end
        attacker = Plain(attacker)
        taken[attacker] = taken[attacker] or {}
        taken[attacker][key] = (taken[attacker][key] or 0) + amount
        sum = sum + amount
    end
    return taken, sum
end

-- The player's healing per spell { [spell] = amount } and its sum: HealingDone,
-- and the absorbs of the spells not in it; nothing where any of it is hidden
local function Healing(id)
    local heal, seen = {}, {}
    for _, kind in ipairs({ "HealingDone", "Absorbs" }) do
        local source = C_DamageMeter.GetCombatSessionSourceFromID(id, Enum.DamageMeterType[kind], UnitGUID("player"))
        local part = {}
        for _, spell in ipairs(source and source.combatSpells or {}) do
            local spellID, amount, pet = spell.spellID, spell.totalAmount, spell.creatureName
            if Secret(spellID) or Secret(amount) or Secret(pet) then return {}, 0 end
            local key = pet ~= "" and (spellID .. ":" .. Plain(pet)) or spellID
            if not seen[key] then part[key] = (part[key] or 0) + amount end
        end
        for key, amount in pairs(part) do
            heal[key] = amount
            seen[key] = true
        end
    end
    local sum = 0
    for _, amount in pairs(heal) do sum = sum + amount end
    return heal, sum
end

-- The player's own damage per enemy name { [name] = amount }: each enemy's spells
-- of damage taken, the attacker in combatSpellDetails.unitName, the player's
-- name from the meter's own source (isLocalPlayer); nothing where any of it is hidden
local function Targets(id)
    local session = C_DamageMeter.GetCombatSessionFromID(id, Enum.DamageMeterType.DamageDone)
    local me
    for _, src in ipairs(session and session.combatSources or {}) do
        if src.isLocalPlayer then me = src.name end
    end
    if not me or Secret(me) then return {} end
    me = Plain(me)
    if me == "" then return {} end
    local enemies = C_DamageMeter.GetCombatSessionFromID(id, Enum.DamageMeterType.EnemyDamageTaken)
    local targets = {}
    for _, e in ipairs(enemies and enemies.combatSources or {}) do
        local name, guid, creature = e.name, e.sourceGUID, e.sourceCreatureID
        if Secret(name) or Secret(guid) or Secret(creature) then return {} end
        local source = C_DamageMeter.GetCombatSessionSourceFromID(id, Enum.DamageMeterType.EnemyDamageTaken, guid, creature)
        for _, spell in ipairs(source and source.combatSpells or {}) do
            local attacker, amount = spell.combatSpellDetails.unitName, spell.totalAmount
            if Secret(attacker) or Secret(amount) then return {} end
            if Plain(attacker) == me then
                name = Plain(name)
                targets[name] = (targets[name] or 0) + amount
            end
        end
    end
    return targets
end

-- The player's part in a fight `s` seconds long, nil where it is hidden, and
-- the enemy that took most damage
local function Fight(id, s)
    local source = C_DamageMeter.GetCombatSessionSourceFromID(id, Enum.DamageMeterType.DamageDone, UnitGUID("player"))
    local fight = { s = s, d = 0, i = {} }
    fight.t, fight.dt = Taken(id)
    fight.h, fight.ht = Healing(id)
    fight.e = Targets(id)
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
            local known = before and before.d + before.dt + before.ht or 0
            if fight and fight.d + fight.dt + fight.ht > known then now[id] = Save(fight, before) end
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
    D.Compact(time())
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("DAMAGE_METER_RESET")
end)
