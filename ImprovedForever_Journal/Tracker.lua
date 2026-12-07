-- What the journal's trackers share (Ledger.lua, Damage.lua): the run going
-- on, the place now, a day's record of each place.
local IF = ImprovedForever
local J = IF.Journal

local T = {}
J.Tracker = T

local RUN_GAP = 300            -- away longer than this: a new run (as the journal's sessions)

-- A tracker's run, kept in IF.charDB.journal[name] = { run, here }, each
-- New()'s counters with from and last (and the place's zone, sub).
-- Returns Live() -> run, here (a new place when it changed, a new run after
-- a while away) and Restart() (a new run, from now).
function T.Runs(name, New)
    local function Store()
        J.Day()
        local db = IF.charDB.journal
        db[name] = db[name] or {}
        return db[name]
    end
    local function Start(now)
        local r = New()
        r.from, r.last = now, now
        return r
    end
    local function Live()
        local st = Store()
        local now = time()
        if not st.run or now - st.run.last > RUN_GAP then st.run, st.here = Start(now), nil end
        st.run.last = now
        local zone, sub = J.Zone() or "?", J.Sub() or ""
        local here = st.here
        if not here or here.zone ~= zone or here.sub ~= sub or now - here.last > RUN_GAP then
            here = Start(now)
            here.zone, here.sub = zone, sub
            st.here = here
        end
        here.last = now
        return st.run, here
    end
    local function Restart()
        local st = Store()
        st.run, st.here = nil, nil
        Live()
    end
    return Live, Restart
end

-- Where the player is now, its record in `places` ({ [zone] = { [sub or
-- ""] = record } }), New()'s when there is none yet
function T.Place(places, New)
    local zone, sub = J.Zone() or "?", J.Sub() or ""
    places[zone] = places[zone] or {}
    places[zone][sub] = places[zone][sub] or New()
    return places[zone][sub]
end

-- Sorts places' sums: the highest Rate(p) first, those without one last
function T.ByRate(Rate)
    return function(a, b)
        local ra, rb = Rate(a) or -1, Rate(b) or -1
        if ra ~= rb then return ra > rb end
        return (a.sub or a.zone) < (b.sub or b.zone)
    end
end

-- Every place (zone and sub) over every day of a tracker (its Days, Day):
-- New(zone, sub) makes a place's sums, Add(sums, one, key) adds a day's to them
function T.Places(tracker, New, Add)
    local all, list = {}, {}
    for _, key in ipairs(tracker.Days()) do
        for _, z in ipairs(tracker.Day(key).places) do
            for _, one in ipairs(z.subs) do
                local id = one.zone .. "\0" .. (one.sub or "")
                if not all[id] then
                    all[id] = New(one.zone, one.sub)
                    list[#list + 1] = all[id]
                end
                Add(all[id], one, key)
            end
        end
    end
    return list
end

-- The days that have day[name], the newest first
function T.Days(name)
    local keys = {}
    for _, key in ipairs(J.Days()) do
        if J.Day(key)[name] then keys[#keys + 1] = key end
    end
    return keys
end
