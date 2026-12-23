-- Improved Forever's core: the namespace every module shares. The core
-- addon (this folder) holds what more than one feature needs: the pad's
-- glyphs, ConfigKit, the bindings (Binds.lua), the window (Window.lua) and
-- the configuration panel (Menu.lua). Each feature is its own addon
-- (ImprovedForever_Wheel, ImprovedForever_Auction...), loaded after this
-- one, reaching it through the global ImprovedForever:
--   local IF = ImprovedForever
-- A module says it is there with IF.AddModule; one asks after another with
-- IF.Has("Auction") (or by the table it leaves, IF.Auction) before using it.
local addonName, IF = ...

ImprovedForever = IF
IF.name = addonName
IF.TITLE = "Improved Forever"
IF.TEX = "Interface\\AddOns\\ImprovedForever\\textures\\"

-- The R3 combos: what the wheels open on (ImprovedForever_Wheel), and the
-- bindings' shape for "a shoulder / trigger held + R3" (Binds.lua)
IF.COMBOS = { "R3", "L1", "L2", "R1", "R2" }
IF.COMBO_LABELS = { R3 = "R3", L1 = "L1 + R3", L2 = "L2 + R3", R1 = "R1 + R3", R2 = "R2 + R3" }

-- ({A} and the like: the button named for the pad in use, IF.PadText)
function IF.Print(msg)
    msg = tostring(msg)
    if msg:find("{%u") then msg = IF.PadText(msg) end
    print("|cff33ccffImprovedForever|r: " .. msg)
end

function IF.InCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown()
end

-- Whether a CVAR_UPDATE's CVar changes the keys a press binds or when it
-- fires (which buttons are Shift / Ctrl / Alt; press or release), true when unnamed
function IF.KeysCVar(name)
    if type(name) ~= "string" then return true end
    name = name:lower():gsub("_", "")
    return name:find("^gamepademulate") ~= nil or name == "actionbuttonusekeydown"
end

-- A value the game keeps from addons: comparing it, indexing with it or
-- tostring on it errors; only widgets take it
function IF.Secret(v)
    return type(issecretvalue) == "function" and issecretvalue(v) or false
end

-- (an item slot's bag and slot, or nil: a merchant's or loot button has no bag)
function IF.BagSlot(f)
    if not (f and f.GetBagID) then return nil end
    local ok, bag = pcall(f.GetBagID, f)
    if not (ok and type(bag) == "number") then return nil end
    return bag, f:GetID()
end

-- A game text's format string (a chat message, a tooltip line) made a pattern,
-- so it reads in any language ("%s dies, you gain %d experience."); its values
-- come in the text's order. A plural (|4day:days;) is any one word. No %.3g.
-- open: the start only (a message that may go on: rested bonus...)
function IF.ChatPattern(fmt, open)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("%%%d?%$?([sd])", "\001%1"):gsub("|4[^;]*;", "\001p")
    p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    p = p:gsub("\001s", "(.-)"):gsub("\001d", "(%%d+)"):gsub("\001p", "%%S+")
    if open then return "^" .. p:gsub("%%%.$", "") end
    return "^" .. p .. "$"
end

function IF.ChatPatterns(open, ...)
    local out = {}
    for i = 1, select("#", ...) do
        local p = IF.ChatPattern(select(i, ...), open)
        if p then out[#out + 1] = p end
    end
    return out
end

function IF.ChatMatch(msg, patterns)
    if type(msg) ~= "string" or IF.Secret(msg) then return nil end
    for _, p in ipairs(patterns) do
        local a, b = msg:match(p)
        if a then return a, b end
    end
end

-- A function that runs once on the next frame however often it is called
-- before then (a burst of events)
function IF.Gathered(fn)
    local waiting
    return function()
        if waiting then return end
        waiting = true
        C_Timer.After(0, function()
            waiting = nil
            fn()
        end)
    end
end

-- Called after anything that changes what the rings hold (the Wheel
-- module answers it)
function IF.RefreshRings()
    if IF.QueueRingRebuild then
        IF.QueueRingRebuild()
    end
end

---------------------------------------------------------------------------
-- Modules: { key, label, icon, addon } in the order they loaded
---------------------------------------------------------------------------
IF.modules = {}
local byKey = {}

-- The Controller module is the core's since 0.8.0 (its tab: Bindings): an
-- old copy still installed is turned off for the next login, said once;
-- loaded meanwhile, its module and tab are left out (Menu.lua, Binds.lua)
local OLD_CONTROLLER = "ImprovedForever_Controller"
IF.OLD_CONTROLLER = OLD_CONTROLLER
local addons = _G.C_AddOns
if addons and addons.DoesAddOnExist and addons.DoesAddOnExist(OLD_CONTROLLER) and addons.DisableAddOn then
    pcall(addons.DisableAddOn, OLD_CONTROLLER)
    IF.oldController = true
end

-- Gather became Minimap in 0.7.0: an old Gather still installed beside it is
-- turned off for the next login, said once; loaded meanwhile, its module,
-- tab and binding are left out (Menu.lua, Binds.lua). (Without Minimap
-- installed, it's left alone, its settings too.)
local OLD_GATHER = "ImprovedForever_Gather"
if addons and addons.DoesAddOnExist and addons.DoesAddOnExist(OLD_GATHER)
    and addons.DoesAddOnExist("ImprovedForever_Minimap") and addons.DisableAddOn then
    pcall(addons.DisableAddOn, OLD_GATHER)
    IF.oldGather = true
end

function IF.AddModule(def)
    if def.addon == OLD_CONTROLLER or (IF.oldGather and def.addon == OLD_GATHER) then return def end
    if byKey[def.key] then return byKey[def.key] end
    IF.modules[#IF.modules + 1] = def
    byKey[def.key] = def
    return def
end

function IF.Has(key)
    return byKey[key] ~= nil
end

function IF.Module(key)
    return byKey[key]
end

---------------------------------------------------------------------------
-- Slash commands: /if <command> ...; a module adds its own
---------------------------------------------------------------------------
local commands, commandOrder = {}, {}

-- fn(args, msg): args the words after the command (lower case), msg the
-- whole line as typed (its links intact)
function IF.AddCommand(name, fn, help)
    if not commands[name] then commandOrder[#commandOrder + 1] = name end
    commands[name] = { fn = fn, help = help }
end

function IF.RunCommand(msg)
    local words = { strsplit(" ", strtrim(msg or ""):lower()) }
    local name = table.remove(words, 1)
    local command = commands[name or ""]
    if command then return command.fn(words, msg) end
    if name == "help" then
        for _, key in ipairs(commandOrder) do
            local help = commands[key].help
            if help then IF.Print("/if " .. key .. ((help == "" or help:sub(1, 1) == ":") and "" or " ") .. help) end
        end
        return
    end
    if IF.Menu then IF.Menu.Toggle() end
end

SLASH_IMPROVEDFOREVER1 = "/if"
SLASH_IMPROVEDFOREVER2 = "/improvedforever"
SLASH_IMPROVEDFOREVER3 = "/improvedcontroller" -- its name before 0.3.0
SlashCmdList.IMPROVEDFOREVER = IF.RunCommand

-- A protected call of ours the game blocked: which one, said in chat (the
-- game's own dialog doesn't). Any of our addons.
local blocked = CreateFrame("Frame")
blocked:RegisterEvent("ADDON_ACTION_BLOCKED")
blocked:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blocked:SetScript("OnEvent", function(_, event, addon, func)
    if type(addon) == "string" and addon:find("^ImprovedForever") then
        IF.Print((event == "ADDON_ACTION_FORBIDDEN" and "forbidden: " or "blocked: ") .. tostring(func)
            .. (addon ~= addonName and (" (" .. addon .. ")") or ""))
    end
end)

---------------------------------------------------------------------------
-- Saved variables: ImprovedForeverDB (account), ImprovedForeverCharDB (per
-- character); a module keeps its settings in a table of its own in them
---------------------------------------------------------------------------
local loginCallbacks = {}

-- Runs after saved variables are ready (every module has loaded by then).
function IF.OnLogin(fn)
    table.insert(loginCallbacks, fn)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    ImprovedForeverDB = ImprovedForeverDB or {}
    IF.db = ImprovedForeverDB
    ImprovedForeverCharDB = ImprovedForeverCharDB or {}
    IF.charDB = ImprovedForeverCharDB
    -- The Library module became the Wiki, and Gather the Minimap (when it's
    -- installed): their settings and key bindings, and the places a binding
    -- is kept (wheels, combos), move over
    local db = IF.db
    -- (probes' logs and the removed Vibration module's, What's new's and Mail to Bank's settings, cleared once)
    for _, key in ipairs({ "ahLog", "fishLog", "probe", "padProbe", "wheelFocusLog", "vibration", "whatsNew", "bankMail",
        "ringLog", "journal" }) do
        db[key] = nil
    end
    -- (the removed Journal's days, its money and damage takeover marks)
    IF.charDB.journal = nil
    if db.ledger then db.ledger.imported = nil end
    if IF.charDB.diary then IF.charDB.diary.imported = nil end
    if IF.charDB.damage then IF.charDB.damage.imported = nil end
    local renames = { library = "wiki" }
    local A = _G.C_AddOns
    if A and A.DoesAddOnExist and A.DoesAddOnExist("ImprovedForever_Minimap") then
        renames.gather = "minimap"
        -- (an old Gather loaded with it writes its own again: dropped next time)
        if db.gather ~= nil then
            if db.minimap == nil then db.minimap = db.gather end
            db.gather = nil
        end
    end
    if db.library ~= nil and db.wiki == nil then db.wiki, db.library = db.library, nil end
    local function Rename(t, seen)
        if type(t) ~= "table" or seen[t] then return end
        seen[t] = true
        for old, new in pairs(renames) do
            if t[old] ~= nil and t[new] == nil then t[new], t[old] = t[old], nil end
        end
        for k, v in pairs(t) do
            if type(v) == "string" and renames[v] then t[k] = renames[v] else Rename(v, seen) end
        end
    end
    IF.Override.TakeShared()
    IF.Touch.TakeShared()
    Rename(IF.charDB.keyBinds, {}); Rename(db.combos, {}); Rename(db.wheelKeys, {})
    Rename(IF.charDB.wheels, {}); Rename(IF.charDB.recent, {})
    -- The removed Journal's action opens the Diary: values only, so no key moves onto db.diary
    local function Retarget(t, seen)
        if type(t) ~= "table" or seen[t] then return end
        seen[t] = true
        for k, v in pairs(t) do
            if v == "journal" then t[k] = "diary" else Retarget(v, seen) end
        end
    end
    for _, t in ipairs({ IF.charDB.touch or {}, db.panelSlots or {}, IF.charDB.keyBinds or {}, db.combos or {}, db.wheelKeys or {},
        IF.charDB.wheels or {}, IF.charDB.recent or {} }) do
        Retarget(t, {})
    end
    -- The camera a removed module shifted for its logout scene: put back once
    local cam = IF.charDB.campCamSaved
    if cam then
        local set = C_CVar and C_CVar.SetCVar or SetCVar
        for name, value in pairs(cam.cvars or {}) do
            if set then pcall(set, name, tostring(value)) end
        end
        if cam.centered ~= nil and C_CVar and C_CVar.SetTempCVar then
            local ok, pad = pcall(C_CVar.GetCVarBool or GetCVarBool, "GamePadEnable")
            if ok and pad then pcall(C_CVar.SetTempCVar, "CameraKeepCharacterCentered", cam.centered)
            elseif C_CVar.RemoveTempCVar then pcall(C_CVar.RemoveTempCVar, "CameraKeepCharacterCentered") end
        end
        IF.charDB.campCamSaved = nil
    end
    for _, fn in ipairs(loginCallbacks) do
        fn()
    end
    if IF.oldController then
        IF.Print("Improved Forever: Controller is now part of the core (its tab: Bindings) and has been"
            .. " turned off; remove it from your AddOns folder.")
    end
    if IF.oldGather then
        IF.Print("Improved Forever: Gather is now Improved Forever: Minimap and has been turned off;"
            .. " remove it from your AddOns folder.")
    end
end)
